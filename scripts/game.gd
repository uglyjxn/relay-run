class_name Game
extends Node2D
## chud-run main controller: run state machine, economy, waves, combat resolution,
## tower specials, upgrade paths, menus and saving. Numbers come from Balance (data/*.tres).

enum State { TITLE, AUGMENT, BUILD, WAVE, DRAFT, VICTORY, DEFEAT }

## damage_enemy flags
const DMG_PIERCE_ARMOR := 1   # ignore armour (bleed, burn, fire)
const DMG_QUIET := 2          # no number, no hit sound (damage-over-time ticks)
const DRAFT_RARITY_ORDER := ["standard", "rare", "mythic"]
const DMG_FROM_SPECIAL := 4   # secondary damage from a special, without direct-hit effects

static var skip_title: bool = false

var state: State = State.TITLE
var paused: bool = false
var wave_index: int = 0
var core_hp: float = 100.0
var core_shield: float = 0.0
var core_flash: float = 0.0
var run_time: float = 0.0
var wave_time: float = 0.0
var end_t: float = 0.0
var gold: int = 0
var last_wave_bonus: int = 0
var endless: bool = false           # 0.19: the run went on past the Normal victory
var victory_offer: bool = false     # 0.19: Normal won, "Continue to Endless" or "End Run" on screen
var crown_seed: String = ""
var counter_tower: String = ""
var accepted_contract: String = ""
var contract_rewards: int = 0
var contract_speed: float = 1.0
var contract_bell_slow: bool = true
var wave_tower_damage: Dictionary = {}
var endless_seed: int = 0          # 0.19: seeds the generated Endless waves (saved with the run)
var endless_wave: Dictionary = {}  # 0.19: the generated wave for wave_index (saved, so a reload replays it)

var player: Player
var arena: Arena
var ambience: Ambience
var hud: Hud
var fx: Fx
var coins: Coins
var instant_coins: bool = false     # tests only: kill gold goes straight to the purse
var game_speed: int = 1             # x1 / x2 (alpha 0.6), toggled with G or the top-bar button
var aug: Augments
var kit: Kit                        # 0.13: the runner's character kit
var a34: Aug34                      # 0.34: augments for the newer towers (scripts/aug34.gd)
var p36: Paths36                    # 0.36: the third upgrade path of every tower (scripts/paths36.gd)
var stand: Stand                    # 0.39: Last Stand, the tower-survival mode (scripts/stand.gd)
var tf: TowerFun                    # 0.43: Last Stand tower fun (scripts/tower_fun.gd)
var tf_on: bool:
	get:
		return Balance.MODE == "stand"
var character: String = ""          # 0.13: id in data/characters.tres ("" = no kit, older tests)
var augment_options: Array[String] = []
var traps: Array[Dictionary] = []    # 0.17 C.D.S. cage traps on the lane
var wires: Array[Dictionary] = []    # 0.17 C.D.S. Tripwires
var triplines: Array[Dictionary] = []   # 0.28 Threadkeeper lines: {a, b, t, life, owner, uid}
var _trip_last: Vector2 = Vector2.INF
var hot_tower: Tower = null           # 0.17 Hot Spot: this wave's golden zone
var lure_still: float = 0.0           # 0.17 Lure: time the runner stood still outside zones
var lure_cd: float = 0.0
var ghost_trail: Array[Vector2] = []  # 0.17 Ghost Runner: runner positions, one per frame
var ghost_times: Array[float] = []
var ghost_pos: Vector2 = Vector2.INF  # where the ghost is now (INF: not out yet)
var last_spawn_t: float = 0.0         # 0.17 Speedrun: wave time of the last spawn
var _twinning: bool = false
var seen_augments: Array[String] = []   # 0.17 Fresh cards first: every card shown this run
var built_kinds: Array[String] = []     # 0.34 tower kinds placed this run: their tower augments join the drafts (saved)
var layaway_debt: int = 0          # 0.17 Layaway: gold still owed for towers bought on credit
var coupon_count: int = 0          # 0.17 Coupon: upgrades bought since taking it (every 3rd is free)
var scrap_discount: bool = false    # Scrapyard: a tower was sold, the next one is cheaper
var slot_rerolls: Array[int] = []   # rerolls left on each draft card (reset every draft)
var frozen_id: String = ""   # 0.20 Freeze: this draft card comes back in the next draft
var carried_frozen_id: String = ""
var draft_rarity: String = "standard"  # 0.14: every card of a draft (and its rerolls) shares this rarity
var forced_augment: String = "-"   # tests: "-" = normal pick, "" = none, or an augment id
var player_in_zone: bool = false
var world: Node2D
var towers: Array[Tower] = []
var enemies: Array[Enemy] = []
var bolts: Array[Bolt] = []
var shells: Array[Shell] = []
var spawn_queue: Array[Dictionary] = []
var wave_foes_total: int = 1   # 0.25: foes queued at wave start (wave progress bar)
var spawn_clock: float = 0.0
var wave_alive_cap: int = 0
var pending_summons: Array[Dictionary] = []
var _enemy_grid := EnemyGrid.new()
var ground: Array[Dictionary] = []      # burning ground and craters
var kegs: Array[Dictionary] = []        # 0.12: Sapper powder kegs burning next to towers
var timers: Array[Dictionary] = []      # delayed actions inside a wave (volley waves, carpet shells)
var boss: Enemy = null

# object pools: released nodes stay in the tree, hidden, and are reused
var pools: Dictionary = {"enemy": [], "bolt": [], "shell": []}
var pool_created: Dictionary = {"enemy": 0, "bolt": 0, "shell": 0}
var pool_reused: Dictionary = {"enemy": 0, "bolt": 0, "shell": 0}

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hunter_spawn_i: int = 0

var selected_kind: String = "ballista"
var selected_tower: Tower = null
## 0.16 free placement: where the next tower would go (mouse, or the runner when the mouse rests),
## the tower under that point, and why it cannot be built there ("" = it can).
var hover_on: bool = false
var hover_pos: Vector2 = Vector2.ZERO
var hover_tower: Tower = null
var hover_block: String = ""
var hover_by_mouse: bool = true
var mouse_idle: float = 99.0
var drag_tower: Tower = null
var drag_start: Vector2 = Vector2.ZERO
var drag_moved: bool = false
var sell_armed: Tower = null        # 0.7: selling an upgraded / older tower needs a second press
var sell_armed_t: float = 0.0
var confirm_id: String = ""         # 0.7: menu item waiting for a second press (restart, new run)
var confirm_t: float = 0.0

var banner_text: String = ""
var banner_t: float = 0.0
var banner_dur: float = 1.0          # 0.15: the ribbon slides in over the first moment of this
var heartbeat_t: float = 0.0         # 0.15: low-core heartbeat timer
var core_jolt: float = 0.0           # 0.15: the core shakes for a moment when hit
var warnings: Array[Dictionary] = [] # 0.15: edge warnings for flyers and elites {kind, elite, fly, pos, t}
var warned_t: Dictionary = {}        # kind -> run_time of its last warning (one per kind every few seconds)
var shake: float = 0.0
var hitstop_t: float = 0.0
var core_sfx_t: float = 0.0

# menus: a stack of screens ("title", "pause", "settings", "controls")
var menu_stack: Array[String] = []
var map_mode: String = ""           # 0.39: "stand" while the map select lists the Last Stand maps
var menu_index: int = 0
var rebinding: String = ""
var wave_snapshot: Dictionary = {}

# augment trackers
var outside_time: float = 0.0
var dead_run_charged: bool = false
# 0.14 augments: run-long state (saved) ...
var skill_issue_hearts: int = 0     # Skill Issue: extra hearts from knock-outs
var copium_used: bool = false       # Copium Tank: once per run
var held_bonus: int = 0             # Two More Weeks: wave bonus held back
# ... and per-wave state
var cope_t: float = 0.0
var grass_t: float = 0.0
var grass_used: bool = false
var based_kills: int = 0
var mald_stacks: int = 0
var saga_lines: int = 0
var ratio_best: int = -1
var detour_seen: Array[Tower] = []
var detour_stacks: int = 0
var detour_t: float = 0.0
var tour_fired: Array[Tower] = []
var tour_done: bool = false
var tour_t: float = 0.0
var haul_dist: float = 0.0
var trip_anchor: Tower = null
var trip_others: Array[Tower] = []
var encore_used: bool = false        # 0.15 Encore: the first special of the wave fired twice
var last_stand_used: bool = false    # 0.15 Last Stand: used this wave
var momentum_links: int = 0
var last_special_t: float = -99.0
var cloak_t: float = 0.0
var cloak_tick: float = 0.0
var cloak_tower: Tower = null
var trapper_until: Array[float] = []   # 0.20 Trapper's Stride: run_time each speed stack runs out
var _relaying: bool = false

var stats: Dictionary = {"kills": 0, "specials": 0, "marks_cashed": 0, "ko": 0, "hits_taken": 0, "relays": 0,
	"core_damage_by_wave": [], "core_damage_by_source": {}, "player_damage": 0.0, "tower_damage": 0.0,
	"gold_earned": 0, "gold_spent": 0, "elites": 0, "upgrades_bought": 0, "damage_by": {}}

# autopilot / tests hook in here (see autopilot.gd)
var bot_active: bool = false
var bot_move: Vector2 = Vector2.ZERO
var bot_dash: bool = false
var bot_jump: bool = false
var bot_jump_held: bool = false
var bot_classic_movement: bool = false

var _cam: Camera2D


## 0.44: world <-> HUD (640 x 360 screen) coordinates under the camera zoom. Identity on maps without a "view".
func w2h(p: Vector2) -> Vector2:
	return (p - Balance.VIEW.position) * Balance.VIEW_ZOOM


func h2w(q: Vector2) -> Vector2:
	return q / Balance.VIEW_ZOOM + Balance.VIEW.position


## 0.44: draw world-space things on a HUD canvas (placement view): set the camera mapping as the draw transform.
func world_xform(ci: CanvasItem) -> void:
	ci.draw_set_transform(-Balance.VIEW.position * Balance.VIEW_ZOOM, 0.0, Vector2.ONE * Balance.VIEW_ZOOM)


## 0.44: the world rect towers may stand in (inside the view, below the top bar, above the bottom bar).
func play_rect() -> Rect2:
	var a: Vector2 = h2w(Vector2(0.0, Balance.PLAY_TOP))
	var b: Vector2 = h2w(Vector2(640.0, Hud.BUILD_BAR_Y))
	return Rect2(a, b - a)


func _ready() -> void:
	rng.randomize()
	# map: --map=<id> for tests and bots (else the default map), the title selector's pick otherwise
	var map_id: String = Settings.map
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for a0: String in user_args:
		if a0.begins_with("--autopilot") or a0.begins_with("--test"):
			map_id = Balance.default_map()
		if a0.begins_with("--stand="):
			map_id = String(Balance.STAND_MAPS[0]["id"])   # 0.39: Last Stand bot / tests (scripts/stand_bot.gd)
	for a0: String in user_args:
		if a0.begins_with("--map="):
			map_id = a0.split("=")[1]
		if a0 == "--bench":
			Bench.pending = true   # 0.23: start the benchmark straight away (exe or headless)
	if Bench.pending:
		map_id = Balance.default_map()
	Balance.select_map(map_id)
	core_hp = Balance.CORE_HP
	world = Node2D.new()
	add_child(world)
	arena = Arena.new()
	arena.game = self
	world.add_child(arena)
	ambience = Ambience.new()
	ambience.game = self
	world.add_child(ambience)
	character = _pick_character()
	kit = Kit.new()
	kit.setup(self, character)
	world.add_child(kit)
	aug = Augments.new()
	aug.game = self
	a34 = Aug34.new()
	p36 = Paths36.new()
	a34.game = self
	p36.game = self
	tf = TowerFun.new()
	tf.game = self
	player = Player.new()
	player.setup(self)
	world.add_child(player)
	world.add_child(aug)
	fx = Fx.new()
	world.add_child(fx)
	coins = Coins.new()
	coins.game = self
	world.add_child(coins)
	stand = Stand.new()
	world.add_child(stand)
	stand.setup(self)
	_cam = Camera2D.new()
	_cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(_cam)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	var prof: Prof = Prof.new()   # 0.23: F9 profiler overlay, F10 report
	prof.game = self
	add_child(prof)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--autopilot") or a.begins_with("--test"):
			var ap: Node = load("res://scripts/autopilot.gd").new()
			ap.set("game", self)
			ap.set("arg", a)
			add_child(ap)
			bot_active = true
			bot_classic_movement = a.begins_with("--autopilot")
			if a.begins_with("--test"):
				forced_augment = ""
		if a.begins_with("--stand="):
			var sb: Node = load("res://scripts/stand_bot.gd").new()
			sb.set("game", self)
			sb.set("arg", a)
			add_child(sb)
			bot_active = true
		if a.begins_with("--augment="):
			forced_augment = a.split("=")[1]
	if not bot_active:
		game_speed = clampi(Settings.game_speed, 1, 2)
	get_tree().auto_accept_quit = true
	if Bench.pending:
		var bench: Bench = Bench.new()
		bench.game = self
		add_child(bench)
		bench.start()
		return
	if skip_title or (bot_active and not "--test=title" in args and not "--test=menus" in args and not "--test=qol" in args):
		_start_run()
	else:
		open_menu("title")


## 0.13: the runner for this run. Bots: --char=<id> (autopilot default Chuddy, tests no kit).
func _pick_character() -> String:
	if Bench.pending:
		return "chuddy"
	var id: String = Settings.character if Balance.CHARACTERS.has(Settings.character) else Balance.DEFAULT_CHARACTER
	for a0: String in OS.get_cmdline_user_args():
		if a0.begins_with("--test"):
			id = ""
		elif a0.begins_with("--autopilot") or a0.begins_with("--stand="):
			id = Balance.DEFAULT_CHARACTER
	for a1: String in OS.get_cmdline_user_args():
		if a1.begins_with("--char="):
			id = a1.split("=")[1]
	return id


## Switch the runner (character select, saves, tests).
func set_character(id: String) -> void:
	character = id if Balance.CHARACTERS.has(id) else ""
	kit.setup(self, character)
	player.apply_character()


## 0.39: true while a Last Stand map is loaded.
func stand_on() -> bool:
	return Balance.MODE == "stand"


## 0.39: what enters tower zones: the runner, or in Last Stand the centre of the lens.
func zone_probe() -> Vector2:
	return stand.cur if stand_on() else player.position


## Activation zone radius for this runner (Chuddy's zones are bigger).
func zone_radius() -> float:
	return Balance.ZONE_RADIUS * kit.zone_mult()


# ================================================================ helpers
static func lane_name(li: int) -> String:
	if li < Balance.LANE_NAMES.size():
		return String(Balance.LANE_NAMES[li])
	return "WEST" if li == 0 else "EAST"


static func distance_to_lanes(p: Vector2) -> float:
	var best: float = INF
	if Balance.MODE == "stand":
		return best   # 0.39 Last Stand: radial lanes cover the field; there is no road to keep clear
	for lane: Array in Balance.LANES:
		for i in lane.size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1])
			best = minf(best, p.distance_to(q))
	return best


static func lane_length(li: int) -> float:
	var lane: Array = Balance.LANES[li]
	var total: float = 0.0
	for i in lane.size() - 1:
		total += (lane[i] as Vector2).distance_to(lane[i + 1])
	return total


## Distance along a lane at the point nearest to an off-lane foe.
static func lane_progress_at(li: int, p: Vector2) -> float:
	var lane: Array = Balance.LANES[li]
	var total: float = 0.0
	var best: float = INF
	var progress: float = 0.0
	for i in lane.size() - 1:
		var a: Vector2 = lane[i]
		var b: Vector2 = lane[i + 1]
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
		var dist: float = p.distance_squared_to(q)
		if dist < best:
			best = dist
			progress = total + a.distance_to(q)
		total += a.distance_to(b)
	return progress


## Point at `dist` along lane li: [position, index of the next lane point].
static func lane_point(li: int, dist: float) -> Array:
	var lane: Array = Balance.LANES[li]
	var d: float = maxf(0.0, dist)
	for i in lane.size() - 1:
		var a: Vector2 = lane[i]
		var b: Vector2 = lane[i + 1]
		var l: float = a.distance_to(b)
		if d <= l:
			return [a.lerp(b, d / maxf(l, 0.001)), i + 1]
		d -= l
	return [lane[lane.size() - 1], lane.size()]


func has_upgrade(id: String) -> bool:
	return aug.has(id)


## The tower whose base covers point p (nearest within r), or null.
func tower_at(p: Vector2, r: float = 14.0) -> Tower:
	var best: Tower = null
	var bd: float = r
	for t: Tower in towers:
		var d: float = t.position.distance_to(p)
		if d <= bd:
			bd = d
			best = t
	return best


## Pre-0.16 helper (tests, autopilot): the tower standing on suggested position i.
func tower_at_spot(i: int) -> Tower:
	return tower_at(Balance.BUILD_SPOTS[i], 2.0)


## 0.16 free placement: why a tower cannot stand at p ("" = it can). `ignore` is the tower being moved.
func placement_block(p: Vector2, ignore: Tower = null) -> String:
	var pr: Rect2 = play_rect()   # 0.44: the camera's view (same as before on maps without a "view")
	if p.x < pr.position.x + 14.0 or p.x > pr.end.x - 14.0 or p.y < pr.position.y + 10.0 or p.y > pr.end.y - 14.0:
		return "too close to the edge"
	if p.distance_to(Balance.CORE_POS) < Balance.CORE_CLEAR:
		return "too close to the core"
	if distance_to_lanes(p) < Balance.LANE_CLEAR:
		return "on the lane"
	if lever_at(p) >= 0 or (is_switchyard() and lever_near(p, ignore)):
		return "signal lever"
	if on_flooded_shelf(p):
		return "flooded shelf"
	if waystone_at(p, Balance.TOWER_RADIUS + 4.0) >= 0:
		return "waystone"
	# 0.26: water, hedges, cliff faces, beds and big props (the map's build mask)
	if not Balance.build_ground(p):
		return "not build ground"
	# 0.25: lamp posts drawn into the floor art are not build ground
	var lc: float = float(Balance.AMBIENCE.get("lamp_clear", 0.0))
	for lp: Variant in Balance.AMBIENCE.get("lamps", []):
		if p.distance_to(lp as Vector2) < lc:
			return "on a lamp post"
	for t: Tower in towers:
		if t != ignore and t.position.distance_to(p) < Balance.TOWER_SPACING:
			return "too close to a tower"
	if stand_on():
		for w: Tower in stand.wrecks:
			if w.position.distance_to(p) < Balance.TOWER_SPACING:
				return "rubble (right-click: clear)"
		if StandWalls.on() and stand.walls.blocks_tower(p):
			return "on a wall"
	return ""


static func is_near_core(p: Vector2) -> bool:
	return p.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST


static func is_lane_side(p: Vector2) -> bool:
	return distance_to_lanes(p) <= Balance.LANE_SIDE_DIST


func get_move_input() -> Vector2:
	if bot_active:
		return bot_move
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func wants_dash() -> bool:
	if bot_active:
		var d: bool = bot_dash
		bot_dash = false
		return d
	return state == State.WAVE and Input.is_action_just_pressed("dash")


func wants_jump() -> bool:
	if bot_active:
		var pressed: bool = bot_jump
		bot_jump = false
		return pressed
	return state == State.WAVE and Input.is_action_just_pressed("jump")


func jump_held() -> bool:
	if bot_active:
		return bot_jump_held
	return state == State.WAVE and Input.is_action_pressed("jump")


func banner(s: String, dur: float = 2.0) -> void:
	if banner_t <= 0.0 or banner_text != s:
		banner_dur = dur   # a new banner slides in; repeating the same one just keeps it up
	banner_text = s
	banner_t = dur


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func hitstop(seconds: float) -> void:
	if Settings.hit_stop:
		hitstop_t = maxf(hitstop_t, seconds)


func juice(key: String) -> float:
	return float(Balance.JUICE[key])


func long_haul_bonus() -> float:
	if not has_upgrade("long_haul"):
		return 0.0
	return aug.v("long_haul", "per_100px") * haul_dist / 100.0


## Core max HP (Glass Engine lowers it).
func core_max() -> float:
	var m: float = Balance.CORE_HP - (aug.v("glass_engine", "core_hp_loss") if has_upgrade("glass_engine") else 0.0)
	if has_upgrade("doomer"):
		m -= aug.v("doomer", "core_hp_loss")
	if has_upgrade("crowned_core"):
		m += aug.v("crowned_core", "core_hp")
	if has_upgrade("ls_keep_walls"):
		m += aug.v("ls_keep_walls", "core_hp")   # 0.39 Last Stand
	return m


func later(delay: float, f: Callable) -> void:
	timers.append({"t": delay, "f": f})


# ================================================================ economy
func discount_mult() -> float:
	return 1.0 - (aug.v("contractor", "discount") if has_upgrade("contractor") else 0.0)


## 0.20 (jan): at most economy.max_per_kind towers of each type stand on the field.
func kind_cap(kind: String = "") -> int:
	var cap: int = int(Balance.ECONOMY.get("max_per_kind", 5))
	if kind != "" and has_upgrade("franchise"):
		# 0.20 Franchise (RISK): the runner's own tower type gets more room, every other type less
		cap = int(aug.v("franchise", "own_cap")) if kind == runner_tower() else int(aug.v("franchise", "other_cap"))
	return cap


## The tower type the chosen runner pairs with ("" without a runner).
func runner_tower() -> String:
	if character == "" or not Balance.CHARACTERS.has(character):
		return ""
	return String(Balance.CHARACTERS[character].get("tower", ""))


func kind_count(kind: String) -> int:
	var n: int = 0
	for t: Tower in towers:
		if t.kind == kind:
			n += 1
	return n


func kind_full(kind: String) -> bool:
	return kind_count(kind) >= kind_cap(kind)


## Both taxes are surcharges on the base price of the next tower.
func tower_tax(kind: String) -> float:
	var extra: int = maxi(0, towers.size() + 1 - int(Balance.econ("free_towers")))
	var extra_of_kind: int = maxi(0, kind_count(kind) + 1 - int(Balance.econ("free_towers_per_kind")))
	return Balance.econ("extra_tower_tax") * extra + Balance.econ("extra_kind_tax") * extra_of_kind


func tower_cost(kind: String) -> int:
	var base: float = float(Balance.TOWERS[kind]["cost"])
	var scrap: float = 1.0 - (aug.v("scrapyard", "discount") if scrap_discount and has_upgrade("scrapyard") else 0.0)
	var hoard: float = aug.v("hoarder", "cost_mult") if has_upgrade("hoarder") else 1.0
	return int(round(base * (1.0 + tower_tax(kind)) * discount_mult() * scrap * hoard))


## Gold needed for the next tier on `path`, or -1 when it cannot be bought.
func upgrade_cost(t: Tower, path: int) -> int:
	if upgrade_block_reason(t, path) != "":
		return -1
	var td: Dictionary = Balance.tier(t.kind, path, t.lvl(path) + 1)
	if coupon_free_next():
		return 0   # 0.17 Coupon: every 3rd upgrade is free
	return int(round(float(td["cost"]) * discount_mult()))


## 0.17 Coupon: the next upgrade bought is the free one.
func coupon_free_next() -> bool:
	return has_upgrade("coupon") and (coupon_count + 1) % int(aug.v("coupon", "every")) == 0


func upgrade_block_reason(t: Tower, path: int) -> String:
	var next: int = t.lvl(path) + 1
	if Balance.tier(t.kind, path, next).is_empty():
		return "MAX"
	var sec: int = int(Balance.econ("max_secondary_tier")) + (int(aug.v("cross_training", "tiers")) if has_upgrade("cross_training") else 0)
	var used: int = 0
	for q in t.levels.size():
		if q == path or t.lvl(q) <= 0:
			continue
		used += 1
		if next > sec and t.lvl(q) > sec:
			return "LOCKED"
	# 0.36: three paths per tower, at most max_paths (2) of them in use
	if t.lvl(path) == 0 and used >= int(Balance.ECONOMY.get("max_paths", 2)):
		return "LOCKED"
	return ""


## 0.36: why a path is locked, for the panel and the refusal banner.
func lock_text(t: Tower, path: int) -> String:
	if t.lvl(path) == 0:
		var used: int = 0
		for q in t.levels.size():
			if q != path and t.lvl(q) > 0:
				used += 1
		if used >= int(Balance.ECONOMY.get("max_paths", 2)):
			return "two other paths in use"
	return "another path is past tier %d" % int(Balance.econ("max_secondary_tier"))


## 0.25 Overcharge (late gold sink): once neither path can take another tier, the tower can be
## Overcharged during the build phase: each level adds damage, attack speed and special power;
## the price grows by economy.overcharge.growth per level. No cap (the 5-per-type cap is untouched).
func overcharge_block_reason(t: Tower) -> String:
	for p in t.levels.size():
		if upgrade_block_reason(t, p) == "":
			return "NOT DONE"
	return ""


## 0.36: the path that reached tier 3 (or the highest one), -1 if none was bought.
func max_path(t: Tower) -> int:
	var best: int = -1
	for p in t.levels.size():
		if t.lvl(p) > 0 and (best < 0 or t.lvl(p) > t.lvl(best)):
			best = p
	return best


func overcharge_cost(t: Tower) -> int:
	var oc: Dictionary = Balance.ECONOMY["overcharge"]
	return int(round(float(oc["base"]) * pow(float(oc["growth"]), t.overcharge) * discount_mult()))


func overcharge_mult(t: Tower, key: String) -> float:
	return 1.0 + float(Balance.ECONOMY["overcharge"][key]) * t.overcharge


func try_overcharge(t: Tower) -> bool:
	if t == null or state != State.BUILD or overcharge_block_reason(t) != "":
		return false
	var cost: int = overcharge_cost(t)
	if not spend(cost, "up:%d" % maxi(0, max_path(t))):
		return false
	t.overcharge += 1
	t.invested += cost
	t.fresh_spent += cost
	t.pop_t = Tower.POP_TIME
	stats["upgrades_bought"] = int(stats["upgrades_bought"]) + 1
	Sfx.play("upgrade", 1.4)
	fx.spark(t.position + Vector2(0, -10), Color("fff0a0"), 18, 90.0)
	fx.ring(t.position, 6.0, 34.0, 0.5, Color("ffd84a"), 2.0)
	fx.text(t.position + Vector2(0, -26.0 - 10.0 * mini(t.pop_stack, 4)), "OVERCHARGE %d" % t.overcharge, Color("ffd84a"), 8, 1.2)
	t.pop_stack += 1
	t.pop_stack_t = 1.2
	return true


func refund_rate() -> float:
	return aug.v("salvage_rights", "refund") if has_upgrade("salvage_rights") else Balance.econ("sell_refund")


func sell_value(t: Tower) -> int:
	return int(round(t.fresh_spent + (t.invested - t.fresh_spent) * refund_rate()))


func earn(amount: int, at: Vector2 = Vector2.INF, show: bool = true) -> int:
	if amount <= 0:
		return 0
	amount = int(round(amount * aug.set_value("wager", "gold_mult", 1.0) * (aug.v("average_enjoyer", "mult") if has_upgrade("average_enjoyer") else 1.0)))
	stats["gold_earned"] = int(stats["gold_earned"]) + amount
	if layaway_debt > 0:
		# 0.17 Layaway: gold pays the debt first
		var pay: int = mini(layaway_debt, amount)
		layaway_debt -= pay
		amount -= pay
		if layaway_debt == 0:
			banner("Layaway paid off", 1.5)
	gold += amount
	if show and at != Vector2.INF:
		fx.text(at + Vector2(0, -14), "+%d" % amount, Color("ffd84a"), 6, 0.6, 12.0)
	return amount


## Kill gold lands on the floor where the foe died; the runner walks over it to collect.
func drop_gold(at: Vector2, amount: int) -> void:
	if amount <= 0:
		return
	if instant_coins:
		earn(amount, at)   # tests of kill gold values skip the walk
		return
	coins.drop(at, amount)


## Pickup radius multiplier (Loose Change).
func pickup_mult() -> float:
	return aug.v("loose_change", "radius_mult") if has_upgrade("loose_change") else 1.0


## Coin lifetime multiplier (Loose Change).
func coin_life_mult() -> float:
	return aug.v("loose_change", "life_mult") if has_upgrade("loose_change") else 1.0


## 0.15: how fast a tower's special recharges (Beacon: a lantern in its zone).
func cooldown_rate(t: Tower) -> float:
	var r: float = 1.0
	if has_upgrade("beacon") and kit.lantern_in_zone(t):
		r *= aug.v("beacon", "rate")
	if is_underdog(t):
		r *= aug.v("overclock", "rate")
	if has_upgrade("choir_practice") and quickening_bell(t) != null:
		r *= aug.v("choir_practice", "rate")
	if has_upgrade("masterwork") and t.levels.max() >= 3:
		r *= aug.v("masterwork", "rate")
	return r


## 0.20: the Bell (Ward tier 1, Quickening) whose aura covers tower t, or null. Choir Practice widens it.
func quickening_bell(t: Tower) -> Tower:
	for b: Tower in towers:
		if b != t and b.kind == "bell" and b.lvl(1) >= 1 and b.position.distance_to(t.position) <= quickening_range(b):
			return b
	return null


func quickening_range(b: Tower) -> float:
	return b.tv(1, 1, "aura_range") * (aug.v("choir_practice", "range_mult") if has_upgrade("choir_practice") else 1.0)


## 0.17 Underdog (id overclock): this tower fired fewer specials this wave than the busiest one.
func is_underdog(t: Tower) -> bool:
	if not has_upgrade("overclock") or state != State.WAVE:
		return false
	var best: int = 0
	for o: Tower in towers:
		best = maxi(best, o.wave_specials)
	return t.wave_specials < best


## 0.15 Hard Hat: jams last shorter.
func jam_mult() -> float:
	return aug.v("hard_hat", "jam_mult") if has_upgrade("hard_hat") else 1.0


## 0.14: speed multiplier for a foe (Hourglass, Mogged).
func foe_speed_mult(e: Enemy) -> float:
	var m: float = aug.v("hourglass", "speed_mult") if has_upgrade("hourglass") else 1.0
	if has_upgrade("speedrun"):
		m *= aug.v("speedrun", "speed_mult")   # 0.17 Speedrun RISK
	if _mogging(e):
		m *= 1.0 - aug.v("mogged", "slow")
	return m


func _mogging(e: Enemy) -> bool:
	return has_upgrade("mogged") and (e.elite or e.is_boss()) and player.is_active() \
		and player.position.distance_to(e.position) <= aug.v("mogged", "radius") + e.radius


## 0.14: tower damage multipliers from the new augments.
func meme_tower_mult(e: Enemy, tw: Tower) -> float:
	var m: float = 1.0
	if has_upgrade("seethe") and e.position.distance_to(Balance.CORE_POS) <= aug.v("seethe", "radius"):
		m *= aug.v("seethe", "mult")
	if has_upgrade("average_enjoyer"):
		m *= aug.v("average_enjoyer", "mult")
	if _mogging(e):
		m *= aug.v("mogged", "mult")
	if has_upgrade("sigma_grindset"):
		m *= 1.0 + aug.v("sigma_grindset", "per") * aug.lone_count()
	if has_upgrade("fresh_paint") and tw != null and is_instance_valid(tw) and tw.fresh_paint:
		m *= aug.v("fresh_paint", "mult")
	if has_upgrade("grand_tour") and tour_t > 0.0:
		m *= aug.v("grand_tour", "mult")
	return m


## Gold lost on this foe's first arrival, using its baseline kill reward.
func charge_leak(e: Enemy) -> void:
	if e.leak_paid:
		return
	e.leak_paid = true
	var cost: int = rolled_kill_gold(enemy_gold_value(e))
	var lost: int = mini(cost, gold)
	gold -= lost
	if lost > 0:
		fx.text(e.position + Vector2(0, -14), "-%dg" % lost, Color("ff9a8b"), 7, 0.8)


## 0.14: a foe started hitting the core (Doomer pays for it).
func on_foe_reached_core(e: Enemy) -> void:
	charge_leak(e)
	if has_upgrade("doomer"):
		earn(int(aug.v("doomer", "gold")), e.position)
		fx.text(e.position + Vector2(0, -22), "it's over", Color("78cc4a"), 7, 1.0)


func toggle_speed() -> void:
	game_speed = 2 if game_speed == 1 else 1
	Sfx.play("pick", 1.0 if game_speed == 1 else 1.3)
	if not bot_active:
		Settings.game_speed = game_speed   # remembered across runs (0.7)
		Settings.save_settings()


func spend(amount: int, what: String = "") -> bool:
	if amount > gold:
		Sfx.play("denied")
		banner("Not enough gold (%d needed)" % amount, 1.2)
		hud.deny(what)   # 0.15: the price shakes red
		return false
	gold -= amount
	stats["gold_spent"] = int(stats["gold_spent"]) + amount
	return true


func wave_bonus() -> int:
	if stand_on():
		return stand.chapter_bonus()   # 0.39 Last Stand: the boss pays out
	var b: float = Balance.econ("wave_bonus_base") + Balance.econ("wave_bonus_per_wave") * wave_index
	b *= aug.set_value("salvage", "wave_bonus_mult", 1.0)
	return int(round(b))


# ================================================================ run flow
func _start_run() -> void:
	menu_stack.clear()
	wave_index = 0
	endless = false   # 0.19: every new run starts in Normal
	set_signal(0, true)
	set_flood(0, true)
	reset_waystones()
	warp_count = 0
	victory_offer = false
	frozen_id = ""
	carried_frozen_id = ""
	built_kinds.clear()
	endless_wave = {}
	crown_seed = str(rng.seed)
	counter_tower = ""
	accepted_contract = ""
	contract_rewards = 0
	contract_speed = 1.0
	contract_bell_slow = true
	wave_tower_damage.clear()
	endless_seed = absi(hash("%d:%s" % [rng.seed, Balance.MAP_ID])) % 1000000007
	gold = int(Balance.econ("start_gold"))
	core_hp = Balance.CORE_HP
	stand.refresh_visible()
	if stand_on():
		gold = int(Stand.num("start_gold", 200.0))
		stand.start_run()
		if forced_augment == "-" or forced_augment == "":
			_enter_build("")
			stand.open_start_shop()   # 0.40 Last Stand: no draft, the shop opens at level 1
			return
	if forced_augment != "-":
		aug.owned.clear()
		if forced_augment != "":
			aug.add(forced_augment)
		_enter_build("Buy towers with gold, then press %s" % Settings.key_hint("start"))
		return
	_roll_augments(true)
	state = State.AUGMENT


func _roll_rarity() -> String:
	var weights: Dictionary = {}
	var total: float = 0.0
	for r: String in Balance.RARITIES.keys():
		var rd: Dictionary = Balance.RARITIES[r]
		var w: float = maxf(float(rd["min"]), float(rd["start"]) + float(rd["per_wave"]) * wave_index)
		weights[r] = w
		total += w
	var roll: float = rng.randf() * total
	for r: String in weights.keys():
		roll -= float(weights[r])
		if roll <= 0.0:
			return r
	return "standard"


func _roll_augments(start: bool) -> void:
	augment_options.clear()
	slot_rerolls.clear()
	var rolled: String = "standard" if start else _roll_rarity()
	var choices: int = draft_size()
	if not start and contract_rewards > 0:
		var upgraded: int = DRAFT_RARITY_ORDER.find(rolled) + contract_rewards * int(Balance.CONTRACTS["reward_rarity_steps"])
		rolled = DRAFT_RARITY_ORDER[mini(upgraded, DRAFT_RARITY_ORDER.size() - 1)]
		if upgraded >= DRAFT_RARITY_ORDER.size():
			choices = maxi(choices, int(Balance.CONTRACTS["mythic_choices"]))
		contract_rewards = 0
	carried_frozen_id = ""
	# 0.20 Freeze: last draft's frozen card takes the first slot (it may be another rarity)
	if frozen_id != "" and Balance.AUGMENTS.has(frozen_id) and not aug.has(frozen_id) and kit.allows_augment(frozen_id) and augment_unlocked(frozen_id):
		augment_options.append(frozen_id)
		carried_frozen_id = frozen_id
	frozen_id = ""
	# Newly rolled cards share a rarity. A carried card takes one of the slots.
	draft_rarity = _draft_rarity(rolled, choices - augment_options.size())
	var tries: int = 0
	while augment_options.size() < choices and tries < 40:
		tries += 1
		var id: String = _roll_one(start)
		if id == "":
			break
		augment_options.append(id)
		_mark_seen(id)
	var rr: int = Balance.REROLLS_PER_SLOT + (int(aug.v("bump", "rerolls")) if has_upgrade("bump") else 0)
	for i in augment_options.size():
		slot_rerolls.append(Balance.FROZEN_SLOT_REROLLS if augment_options[i] == carried_frozen_id else rr)


## 0.20: is there a draft after the wave just cleared (wave_index = waves cleared)?
func draft_due() -> bool:
	if stand_on():
		return true   # 0.39 Last Stand: a draft before every shop
	return (wave_index - 1) % Balance.DRAFT_EVERY == 0


## The wave whose clear brings the next draft.
func next_draft_wave() -> int:
	var w: int = wave_index + 1
	while (w - 1) % Balance.DRAFT_EVERY != 0:
		w += 1
	return w


## 0.20 Freeze: keep draft card i for the next draft (press again to unfreeze). One card at a time.
func toggle_freeze(i: int) -> void:
	if (state != State.AUGMENT and state != State.DRAFT) or i < 0 or i >= augment_options.size():
		return
	var id: String = augment_options[i]
	frozen_id = "" if frozen_id == id else id
	Sfx.play("pick", 1.6 if frozen_id != "" else 1.2)
	hud.card_flip(i)


func is_frozen(i: int) -> bool:
	return i >= 0 and i < augment_options.size() and frozen_id != "" and augment_options[i] == frozen_id


## Number of cards in a draft (Bounty Hunter adds one).
func draft_size() -> int:
	var n: int = Balance.AUGMENT_CHOICES
	if aug.has("all_in"):
		n = int(aug.v("all_in", "draft_size"))   # 0.17 All In: RISK, drafts show fewer cards
	return n + (int(aug.v("bounty_hunter", "extra_choices")) if aug.has("bounty_hunter") else 0)


## 0.34 (jan): a tower kind counts as built once one was placed this run (selling it does not undo that).
## The runner's own tower counts from the start, so the start draft can offer its cards.
func tower_unlocked(kind: String) -> bool:
	return built_kinds.has(kind) or (kit != null and String(kit.def.get("tower", "")) == kind)


## 0.34 (jan): tower augments only join drafts once their tower was built. `tower` = the card's tower,
## `needs` = every tower listed must be built (combo cards), `needs_any` = at least one of them.
func augment_unlocked(id: String) -> bool:
	var a: Dictionary = Balance.AUGMENTS.get(id, {})
	var tk: String = String(a.get("tower", ""))
	if tk != "" and not tower_unlocked(tk):
		return false
	for k: Variant in a.get("needs", []):
		if not tower_unlocked(String(k)):
			return false
	var anyk: Array = a.get("needs_any", [])
	if not anyk.is_empty():
		var ok: bool = false
		for k2: Variant in anyk:
			ok = ok or tower_unlocked(String(k2))
		if not ok:
			return false
	return true


## 0.34: remembers a newly built kind and says so when it brings new cards.
func _note_built(kind: String, announce: bool) -> void:
	if built_kinds.has(kind):
		return
	var was: bool = tower_unlocked(kind)
	built_kinds.append(kind)
	if announce and not was and fx != null:
		var n: int = 0
		for id: String in Balance.AUGMENTS.keys():
			if not aug.has(id) and kit.allows_augment(id) and augment_unlocked(id) and _gated_by(id, kind):
				n += 1
		if n > 0:
			var tname: String = String(Balance.TOWERS[kind].get("card_name", Balance.TOWERS[kind]["name"]))
			fx.text(Balance.CORE_POS + Vector2(0, -52), "%s AUGMENTS UNLOCKED (%d)" % [tname.to_upper(), n], Color("ffd84a"), 8, 1.8)


func _gated_by(id: String, kind: String) -> bool:
	var a: Dictionary = Balance.AUGMENTS[id]
	return String(a.get("tower", "")) == kind or (a.get("needs", []) as Array).has(kind) or (a.get("needs_any", []) as Array).has(kind)


## Augments of one rarity that could still be offered (not owned, allowed by the kit).
func _rarity_pool(rarity: String) -> Array[String]:
	var pool: Array[String] = []
	for id: String in Balance.AUGMENTS.keys():
		if aug.has(id) or augment_options.has(id) or not kit.allows_augment(id) or not augment_unlocked(id):
			continue
		if (String(Balance.AUGMENTS[id].get("mode", "")) == "stand") != stand_on():
			continue   # 0.39: Last Stand has its own card pool
		if bool(Balance.AUGMENTS[id].get("endless", false)) and not endless:
			continue   # 0.20: Endless cards only show up once the run goes on into Endless
		if String(Balance.AUGMENTS[id]["rarity"]) == rarity:
			pool.append(id)
	return pool


## The rolled rarity if it can fill a whole draft, otherwise the nearest one that can
## (rolled one first, then lower rarities, then higher). Late runs can empty a rarity.
func _draft_rarity(rolled: String, needed: int) -> String:
	var order: Array = DRAFT_RARITY_ORDER
	var i: int = maxi(0, order.find(rolled))
	var tries: Array[String] = [rolled]
	for k in range(i - 1, -1, -1):
		tries.append(order[k])
	for k2 in range(i + 1, order.size()):
		tries.append(order[k2])
	var best: String = rolled
	var best_n: int = -1
	for r: String in tries:
		var n: int = _rarity_pool(r).size()
		if n >= needed:
			return r
		if n > best_n:
			best = r
			best_n = n
	return best


## One random augment of the draft's rarity the player does not own and is not on offer
## ("" when that rarity has run dry: cards never mix rarities).
func _roll_one(_start: bool) -> String:
	var pool: Array[String] = _rarity_pool(draft_rarity)
	if pool.is_empty():
		return ""
	pool.sort()
	# 0.17 Fresh cards first: prefer cards not shown yet this run, fall back when they run dry
	var fresh: Array[String] = []
	for id: String in pool:
		if not seen_augments.has(id):
			fresh.append(id)
	if not fresh.is_empty():
		pool = fresh
	return pool[rng.randi_range(0, pool.size() - 1)]


func _mark_seen(id: String) -> void:
	if not seen_augments.has(id):
		seen_augments.append(id)


## Rerolls one card of the draft. Every card has its own rerolls (reset every draft).
func reroll_slot(i: int) -> void:
	if (state != State.AUGMENT and state != State.DRAFT) or i < 0 or i >= augment_options.size() \
			or i >= slot_rerolls.size() or slot_rerolls[i] <= 0:
		Sfx.play("denied")
		return
	var old: String = augment_options[i]
	var id: String = _roll_one(state == State.AUGMENT)
	if id != "" and old == frozen_id:
		frozen_id = ""   # a rerolled card cannot stay frozen
	if id == "":
		Sfx.play("denied")
		return
	augment_options[i] = id
	_mark_seen(id)
	slot_rerolls[i] -= 1
	if old == id:
		push_warning("reroll returned the same augment")
	Sfx.play("reroll")
	hud.card_flip(i)   # 0.15: the card flips over


## Old entry point: rerolls the focused card.
func reroll_augments() -> void:
	reroll_slot(hud.card_focus if hud != null else 0)


## Rerolls left on a card.
func rerolls_on(i: int) -> int:
	return slot_rerolls[i] if i >= 0 and i < slot_rerolls.size() else 0


func pick_augment(i: int) -> void:
	if (state != State.AUGMENT and state != State.DRAFT) or i < 0 or i >= augment_options.size():
		return
	var id: String = augment_options[i]
	var first: bool = state == State.AUGMENT
	if id == frozen_id:
		frozen_id = ""
	aug.add(id)
	if stand_on():
		stand.on_pick(id)
	if id == "crowned_core":
		core_hp += aug.v("crowned_core", "core_hp")
	core_hp = minf(core_hp, core_max())
	augment_options.clear()
	Sfx.play("pick")
	var msg: String = "%s! " % aug.display_name(id)
	var unlocked: String = aug.last_unlock
	if unlocked != "":
		msg = "%s set bonus: %s! " % [Balance.SETS[unlocked]["name"], aug.last_unlock_desc]
		Sfx.play("set_bonus")   # 0.15
		hud.set_flash(unlocked)
	if first:
		_enter_build(msg + "Buy towers, then %s" % Settings.key_hint("start"))
	else:
		_enter_build(msg + "Upgrade and rearrange, then %s" % Settings.key_hint("start"))


# kept for tests / old callers
func pick_upgrade(i: int) -> void:
	pick_augment(i)


func _enter_build(msg: String) -> void:
	state = State.BUILD
	selected_tower = null
	core_hp = minf(core_hp, core_max())
	for t: Tower in towers:
		t.fresh_spent = 0
	if msg != "":
		banner(msg, 3.0)
	SaveGame.write(SaveGame.snapshot(self))


## Elites, the boss and groups marked "exact" spawn as written; the rest use count_mult / gap_mult.
static func _scaled_group(g: Dictionary) -> bool:
	return not bool(g.get("elite", false)) and not bool(g.get("exact", false)) \
		and String(Balance.ENEMIES[String(g["type"])]["role"]) != "boss"


# ================================================================ Normal / Endless (0.19)
## Waves in the map's Normal run (the wave table). Endless waves come after these.
func normal_waves() -> int:
	if stand_on():
		return stand.chapters()   # 0.39 Last Stand: one "wave" per 4-minute chapter
	return Balance.WAVES.size()


func in_endless_wave(i: int = -1) -> bool:
	return (wave_index if i < 0 else i) >= normal_waves()


## The script of a wave: the table's wave in Normal, a generated one in Endless. The generated
## wave is kept (and saved) so a reload replays exactly the same wave.
func wave_def(i: int = -1) -> Dictionary:
	if i < 0:
		i = wave_index
	if stand_on():
		return stand.chapter_def(i)
	if i < normal_waves():
		return Balance.WAVES[i]
	if endless_wave.is_empty() or int(endless_wave.get("index", -1)) != i:
		endless_wave = Endless.generate(i, endless_seed)
	return endless_wave


## Normal victory -> "Continue to Endless": the same run goes on with generated waves.
func continue_to_endless() -> void:
	if state != State.VICTORY or not victory_offer:
		return
	endless = true
	victory_offer = false
	confirm_id = ""
	wave_def()   # roll the first Endless wave now, so the draft's save already holds it
	Sfx.play("pick")
	if stand_on():
		_enter_build("")
		stand.open_start_shop()   # 0.40 Last Stand: a shop before Endless instead of a draft
		return
	_roll_augments(false)
	state = State.DRAFT
	banner_t = 0.0
	SaveGame.write(SaveGame.snapshot(self))


## Normal victory -> "End Run": the run is over (the save goes), the usual end buttons come up.
func end_run_after_victory() -> void:
	if state != State.VICTORY or not victory_offer:
		return
	victory_offer = false
	confirm_id = ""
	end_t = 0.8
	SaveGame.erase()


## How many foes a wave-script group really spawns (0.6 count multiplier, "both lanes" groups).
func group_spawn_count(g: Dictionary) -> int:
	var cnt: int = int(g["count"])
	if _scaled_group(g):
		cnt = int(round(cnt * Balance.WAVE_COUNT_MULT))
	var lanes: int = maxi(2, Balance.LANES.size()) if int(g["lane"]) == 2 else 1
	return cnt * lanes


## One offer for this wave, repeatable on Continue without drawing from the combat RNG.
func contract_offer_id() -> String:
	if wave_index + 1 < int(Balance.CONTRACTS["from_wave"]):
		return ""
	var ids: Array = Balance.CONTRACTS["offers"].keys()
	var offer_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	offer_rng.seed = hash("contract:%s:%s:%d" % [crown_seed, Balance.MAP_ID, wave_index])
	return String(ids[offer_rng.randi_range(0, ids.size() - 1)])


func contract_offer() -> Dictionary:
	return Balance.CONTRACTS["offers"].get(contract_offer_id(), {})


func toggle_contract() -> void:
	if state != State.BUILD:
		return
	var id: String = contract_offer_id()
	if id == "":
		return
	accepted_contract = "" if accepted_contract == id else id
	Sfx.play("pick")
	SaveGame.write(SaveGame.snapshot(self))


## Groups shared by the preview and spawner, including any augment reinforcements.
func wave_groups() -> Array:
	var groups: Array = (wave_def()["groups"] as Array).duplicate()
	if has_upgrade("bounty_hunter") and wave_index + 1 >= int(aug.v("bounty_hunter", "from_wave")):
		var kind: String = "grunt"
		for group: Dictionary in groups:
			if String(Balance.ENEMIES[String(group["type"])]["role"]) == "lane":
				kind = String(group["type"])
				break
		groups.append({"t": 8.0, "gap": 5.0, "count": int(aug.v("bounty_hunter", "extra_elites")), "type": kind, "lane": 0, "elite": true})
	var contract: Dictionary = Balance.CONTRACTS["offers"].get(accepted_contract, {})
	if contract.has("reinforcements"):
		groups.append(contract["reinforcements"])
	return groups


## Roll without touching the combat RNG. The saved seed reproduces the preview on Continue.
func wave_crowns(groups: Array) -> Array[String]:
	var rolls: Array[String] = []
	var crown_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	crown_rng.seed = hash("%s:%s:%d" % [crown_seed, Balance.MAP_ID, wave_index])
	var ids: Array = Balance.CROWNS.keys()
	for group: Dictionary in groups:
		if bool(group.get("elite", false)):
			for i in group_spawn_count(group):
				rolls.append(String(ids[crown_rng.randi_range(0, ids.size() - 1)]))
	return rolls


func start_wave() -> void:
	if state != State.BUILD:
		return
	if towers.is_empty() and not stand_on():
		banner("Place at least one tower first", 1.5)
		Sfx.play("denied")
		return
	wave_snapshot = SaveGame.snapshot(self)
	SaveGame.write(wave_snapshot)
	state = State.WAVE
	reset_waystones()
	var contract: Dictionary = Balance.CONTRACTS["offers"].get(accepted_contract, {})
	contract_speed = float(contract.get("speed_mult", 1.0))
	contract_bell_slow = bool(contract.get("bell_slow", true))
	wave_tower_damage.clear()
	wave_time = 0.0
	spawn_queue.clear()
	reserve_total = 0
	reserve_leaked = false
	selected_tower = null
	drag_tower = null
	var w: Dictionary = wave_def()
	wave_alive_cap = int(w.get("max_alive", 0))
	spawn_clock = 0.0
	pending_summons.clear()
	var groups: Array = wave_groups()
	var crowns: Array[String] = wave_crowns(groups)
	var crown_index: int = 0
	for g: Dictionary in groups:
		# Wave scripts name lane 0, 1 or 2 (= both). With a single entrance every group walks
		# lane 0, and a "both" group still sends its foes twice, half a gap apart.
		var n_lanes: int = Balance.LANES.size()
		var lanes: Array[int] = []
		var lane_v: int = int(g["lane"])
		if lane_v == 2:
			for l0 in maxi(2, n_lanes):
				lanes.append(l0 % n_lanes)
		else:
			lanes = [mini(lane_v, n_lanes - 1)]
		var is_reserve: bool = bool(g.get("reserve", false)) and is_switchyard() and n_lanes > 1
		if is_reserve:
			lanes = [mini(signal_lane, n_lanes - 1)]   # 0.30: the reserve packet takes the signalled road
		# alpha 0.6: bigger waves; elites and the boss keep their counts
		var cnt: int = int(g["count"])
		var gap: float = float(g["gap"])
		if _scaled_group(g):
			cnt = int(round(cnt * Balance.WAVE_COUNT_MULT * (aug.v("hourglass", "count_mult") if has_upgrade("hourglass") else 1.0)))
			gap *= Balance.WAVE_GAP_MULT
		for i in cnt:
			for k in lanes.size():
				var offs: float = 0.0 if n_lanes > 1 else k * gap * 0.5
				var elite: bool = bool(g.get("elite", false))
				var crown: String = ""
				if elite:
					crown = crowns[crown_index]
					crown_index += 1
				spawn_queue.append({"t": float(g["t"]) + i * gap + offs, "type": g["type"], "lane": lanes[k], "elite": elite, "crown": crown, "reserve": is_reserve})
				if is_reserve:
					reserve_total += 1
	if stand_on():
		spawn_queue = stand.chapter_queue(wave_index)   # 0.39 Last Stand: formations from every edge, then the boss
	spawn_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	wave_foes_total = maxi(1, spawn_queue.size())
	_flood_wave_start()
	for t: Tower in towers:
		t.cooldown = 0.0
		t.ready_wait = 0.0
		t.attack_timer = 0.5
		t.jam_t = 0.0
		t.fresh_spent = 0
		t.player_inside = zone_probe().distance_to(t.position) <= zone_radius()
	trip_anchor = null
	trip_others.clear()
	for t5: Tower in towers:
		t5.wave_specials = 0
		t5.ghost_inside = false
	traps.clear()
	wires.clear()
	hot_tower = null
	if has_upgrade("hot_spot") and not towers.is_empty():
		hot_tower = towers[rng.randi_range(0, towers.size() - 1)]
		fx.text(hot_tower.position + Vector2(0, -34), "HOT SPOT", Color("ffd84a"), 8, 2.0)
	lure_still = 0.0
	lure_cd = 0.0
	ghost_trail.clear()
	ghost_times.clear()
	ghost_pos = Vector2.INF
	last_spawn_t = 0.0
	encore_used = false
	last_stand_used = false
	for t4: Tower in towers:
		t4.rest_t = 0.0
		t4.rested = false
	momentum_links = 0
	last_special_t = -99.0
	cloak_t = 0.0
	trapper_until.clear()
	ground.clear()
	kegs.clear()
	triplines.clear()
	_reset_towers28()
	timers.clear()
	aug.reset_wave()
	kit.reset_wave()
	player.reset_wave()
	outside_time = 0.0
	haul_dist = 0.0
	cope_t = 0.0
	grass_t = 0.0
	grass_used = false
	based_kills = 0
	mald_stacks = 0
	saga_lines = 0
	ratio_best = -1
	detour_seen.clear()
	detour_stacks = 0
	detour_t = 0.0
	tour_fired.clear()
	tour_done = false
	tour_t = 0.0
	core_shield = aug.v("bulwark_core", "shield") if has_upgrade("bulwark_core") else 0.0
	banner(("ENDLESS %d  -  %s" if in_endless_wave() else "WAVE %d  -  %s") % [wave_index + 1, w["name"]], 2.5)
	Sfx.play("wave_start")
	# 0.15: stingers for the last wave and for waves with elites (the boss has its own intro)
	var has_boss: bool = false
	var has_elite: bool = false
	for g3: Dictionary in groups:
		has_boss = has_boss or String(Balance.ENEMIES[String(g3["type"])]["role"]) == "boss"
		has_elite = has_elite or bool(g3.get("elite", false))
	if wave_index + 1 == normal_waves() and not has_boss:
		later(0.6, func() -> void: Sfx.play("sting_final"))
	elif has_elite and not has_boss:
		later(0.6, func() -> void: Sfx.play("sting_elite"))
	warnings.clear()
	warned_t.clear()
	heartbeat_t = 0.0
	stats["core_damage_by_wave"].append(0.0)
	if stand_on():
		stand.on_chapter_start()


func _wave_cleared() -> void:
	Sfx.play("wave_clear")
	coins.collect_all()
	bolts_clear()
	traps.clear()
	wires.clear()
	fx.clear()
	ground.clear()
	kegs.clear()
	triplines.clear()
	_reset_towers28()
	timers.clear()
	cloak_t = 0.0
	trapper_until.clear()
	core_shield = 0.0
	boss = null
	kit.reset_wave()
	for t: Tower in towers:
		t.fire_flash = 0.0
		t.special_flash = 0.0
		t.denied_flash = 0.0
		t.cooldown = 0.0
		t.jam_t = 0.0
	var bonus: int = wave_bonus()
	bonus += _reserve_bonus()
	if has_upgrade("double_or_nothing"):
		var cd_arr: Array = stats["core_damage_by_wave"]
		var clean: bool = cd_arr.is_empty() or float(cd_arr[cd_arr.size() - 1]) <= 0.0
		bonus = int(round(bonus * aug.v("double_or_nothing", "mult"))) if clean else 0
		banner("DOUBLE!" if clean else "NOTHING: the core was hit", 2.0)
	if has_upgrade("dividend"):
		for t: Tower in towers:
			bonus += int(aug.v("dividend", "per_tier")) * (t.lvl(0) + t.lvl(1) + t.lvl(2))
	if has_upgrade("savings_vault"):
		bonus += int(floor(gold * aug.v("savings_vault", "rate")))
	if has_upgrade("speedrun") and wave_time - last_spawn_t <= aug.v("speedrun", "window"):
		bonus = int(round(bonus * aug.v("speedrun", "bonus_mult")))
		banner("SPEEDRUN! %.1fs after the last spawn" % (wave_time - last_spawn_t), 2.0)
	for tr: Tower in towers:
		tr.unmoved_waves += 1
		if has_upgrade("rent_control") and tr.unmoved_waves >= int(aug.v("rent_control", "waves")):
			bonus += int(aug.v("rent_control", "gold"))
			fx.text(tr.position + Vector2(0, -30), "RENT +%d" % int(aug.v("rent_control", "gold")), Color("ffd84a"), 7, 1.2)
	if has_upgrade("two_more_weeks"):
		if wave_index % 2 == 0 and (endless or wave_index + 1 < normal_waves()):
			held_bonus += bonus
			bonus = 0
			banner(">two more weeks (bonus held)", 2.0)
		else:
			bonus = int(round((bonus + held_bonus) * aug.v("two_more_weeks", "mult")))
			held_bonus = 0
			banner(">trust the plan: the bonus is in", 2.0)
	if has_upgrade("crowned_core"):
		core_hp = minf(core_max(), core_hp + aug.v("crowned_core", "heal"))
	for t2: Tower in towers:
		t2.fresh_paint = false
	earn(bonus, Vector2.INF, false)
	last_wave_bonus = bonus
	if accepted_contract != "":
		contract_rewards += 1
	accepted_contract = ""
	contract_speed = 1.0
	contract_bell_slow = true
	hud.tick_gold(maxi(0, bonus))   # 0.15: the bonus counts into the purse during the draft
	wave_index += 1
	counter_tower = leading_wave_tower() if wave_index + 1 >= int(Balance.COUNTER_CROWN["from_wave"]) and not stand_on() else ""
	if stand_on():
		stand.on_chapter_cleared()
	player.hp = player.max_hp
	if wave_index >= normal_waves() and not endless:
		_end(stand.trophies >= normal_waves() if stand_on() and stand.waves_mode() else true)   # 0.43: 10/10 trophies = victory
		return
	if endless:
		wave_def()   # roll the next Endless wave now, so the draft save holds it
	if stand_on():
		stand.after_chapter()   # 0.40 Last Stand: no drafts; the next chapter (or the shop if a level is due)
		return
	if not draft_due():
		# 0.20 (jan): augments only every second wave
		_enter_build("Wave %d cleared (+%d gold). Next augment after wave %d. Press %s" % [wave_index, bonus, next_draft_wave(), Settings.key_hint("start")])
		return
	_roll_augments(false)
	state = State.DRAFT
	banner_t = 0.0
	# 0.7: save the cleared wave right away, with the draft on offer, so quitting
	# during the draft no longer replays the wave that was just won
	SaveGame.write(SaveGame.snapshot(self))


func _end(won: bool) -> void:
	state = State.VICTORY if won else State.DEFEAT
	_record_run(won)
	end_t = 0.0
	Sfx.play("victory" if won else "defeat")
	add_shake(6.0)
	if won and not endless and not (stand_on() and stand.waves_mode()):   # 0.43 waves mode: no Endless
		# 0.19: a Normal victory offers Endless; the save keeps the offer until "End Run"
		victory_offer = true
		SaveGame.write(SaveGame.snapshot(self))
		return
	victory_offer = false
	SaveGame.erase()


## 0.19: the Normal victory screen: Continue to Endless (button 1, Enter) or End Run (button 2, Esc,
## pressed twice because it throws the Endless run away).
func _victory_offer_input(event: InputEvent) -> void:
	if end_t <= 0.8:
		return
	var pick: int = -1
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var emp: Vector2 = hud.get_local_mouse_position()
		if hud.end_button_rect(0).has_point(emp):
			pick = 0
		elif hud.end_button_rect(1).has_point(emp):
			pick = 1
	elif event.is_action_pressed("start") or event.is_action_pressed("ui_accept"):
		pick = 0
	elif event.is_action_pressed("pause"):
		pick = 1
	if pick == 0:
		continue_to_endless()
	elif pick == 1 and _confirmed("end_run"):
		end_run_after_victory()


func restart() -> void:
	Game.skip_title = true
	get_tree().reload_current_scene()


## Write the save used by "Save and quit": mid-wave this is the snapshot from the wave's start.
func save_for_quit() -> void:
	if state == State.WAVE and not wave_snapshot.is_empty():
		SaveGame.write(wave_snapshot)
	elif state == State.BUILD or state == State.DRAFT:
		SaveGame.write(SaveGame.snapshot(self))


func quit_to_title(save: bool) -> void:
	if save:
		save_for_quit()
	Game.skip_title = false
	get_tree().reload_current_scene()


## Title map selector: load a map and make it the one new runs (and restarts) use.
func set_map(id: String) -> void:
	if not Balance.is_stand_map(id):
		Settings.map = id   # 0.39: the Normal map select remembers its pick; Last Stand has its own button
		Settings.save_settings()
	Balance.select_map(id)
	stand.refresh_visible()
	core_hp = Balance.CORE_HP
	arena.load_floor()
	player.position = Balance.CORE_POS + Vector2(0, 34)
	player.vel = Vector2.ZERO


func cycle_map(dir: int) -> void:
	if Balance.MAPS.is_empty():
		return
	var i: int = posmod(Balance.map_index(Balance.MAP_ID) + (dir if dir != 0 else 1), Balance.MAPS.size())
	set_map(String(Balance.MAPS[i]["id"]))


func continue_run(slot: int = 0) -> void:
	var data: Dictionary = SaveGame.read(slot)
	if data.is_empty():
		Sfx.play("denied")
		return
	menu_stack.clear()
	# the saved run's map (saves from before the map selector are on the Alpha Map)
	var sid: String = String(data.get("map", Balance.default_map()))
	if sid != Balance.MAP_ID or Settings.map != sid:
		set_map(sid)
	SaveGame.apply(self, data)
	Settings.character = character
	Settings.save_settings()
	if bool(data.get("victory_offer", false)):
		# 0.19: saved on the Normal victory screen: offer Endless again
		state = State.VICTORY
		victory_offer = true
		end_t = 0.0
		return
	var offered: Array = data.get("draft", [])
	if not offered.is_empty():
		# saved during an augment draft: offer the same cards again
		augment_options.clear()
		slot_rerolls.clear()
		var rr: Array = data.get("draft_rerolls", [])
		for i in offered.size():
			if Balance.AUGMENTS.has(String(offered[i])) and not aug.has(String(offered[i])):
				augment_options.append(String(offered[i]))
				slot_rerolls.append(int(rr[i]) if i < rr.size() else Balance.REROLLS_PER_SLOT)
		if not augment_options.is_empty():
			draft_rarity = String(data.get("draft_rarity", Balance.AUGMENTS[augment_options[-1]]["rarity"]))
			last_wave_bonus = int(data.get("last_wave_bonus", 0))
			state = State.DRAFT
			return
	_enter_build("Run continued: wave %d. Press %s when ready" % [wave_index + 1, Settings.key_hint("start")])


func bolts_clear() -> void:
	for b: Bolt in bolts:
		_release("bolt", b)
	bolts.clear()
	for s: Shell in shells:
		_release("shell", s)
	shells.clear()


# ================================================================ pools
func _acquire(kind: String, maker: Callable) -> Node2D:
	var free: Array = pools[kind]
	var n: Node2D
	if free.is_empty():
		n = maker.call()
		world.add_child(n)
		pool_created[kind] = int(pool_created[kind]) + 1
	else:
		n = free.pop_back()
		pool_reused[kind] = int(pool_reused[kind]) + 1
	n.visible = true
	return n


func _release(kind: String, n: Node2D) -> void:
	n.visible = false
	(pools[kind] as Array).append(n)


func new_bolt() -> Bolt:
	var b: Bolt = _acquire("bolt", func() -> Node2D: return Bolt.new()) as Bolt
	bolts.append(b)
	return b


func new_shell() -> Shell:
	var s: Shell = _acquire("shell", func() -> Node2D: return Shell.new()) as Shell
	shells.append(s)
	return s


# ================================================================ build phase
func _create_tower(kind: String, at: Vector2) -> Tower:
	var t: Tower = Tower.new()
	t.setup(self, kind, at)
	world.add_child(t)
	towers.append(t)
	_note_built(kind, false)   # 0.34: also covers loaded towers (older saves have no built list)
	if stand_on():
		stand.on_tower_placed(t)   # 0.39 Last Stand: full health
	return t


## 0.37: switch tower t to its next target mode (First -> Strongest -> Grouped), saved with the tower.
func cycle_target(t: Tower) -> void:
	if t == null or not t.cycle_target():
		return
	t.last_pick = null
	Sfx.play("ui_click", 1.3, 0.02)
	fx.text(t.position + Vector2(0, -30), "Target: " + Balance.target_mode_name(t.target_mode), t.color(), 7, 0.9)


## Pre-0.16 entry point (tests, autopilot): buy a tower on suggested position `spot`.
func place_tower(kind: String, spot: int) -> bool:
	return place_tower_at(kind, Balance.BUILD_SPOTS[spot])


## 0.16: buy a tower of `kind` at point p, if a tower may stand there. Returns true on success.
func place_tower_at(kind: String, p: Vector2) -> bool:
	if placement_block(p) != "":
		return false
	if stand_on() and stand.build_block(kind) != "":
		refuse_place(p, stand.build_block(kind))   # 0.39 Last Stand: only this shop's three kinds, 6 towers in all
		hud.deny("card:" + kind)
		return false
	if kind_full(kind):
		refuse_place(p, "max %d %s" % [kind_cap(kind), Balance.TOWERS[kind].get("card_name", Balance.TOWERS[kind]["name"])])
		hud.deny("card:" + kind)
		return false
	var cost: int = tower_cost(kind)
	if cost > gold and has_upgrade("layaway"):
		layaway_debt += cost - gold   # 0.17 Layaway: buy now, pay from later gold
		stats["gold_spent"] = int(stats["gold_spent"]) + gold
		fx.text(p + Vector2(0, -30), "ON LAYAWAY: %dg owed" % layaway_debt, Color("ff9a8a"), 7, 1.4)
		gold = 0
	elif not spend(cost, "card:" + kind):
		return false
	_note_built(kind, true)   # 0.34: first one of a kind unlocks its augments
	var t: Tower = _create_tower(kind, p)
	t.pop_t = Tower.POP_TIME   # 0.15: the new tower pops in with a sparkle
	fx.spark(t.position + Vector2(0, -8), t.color().lightened(0.4), 10, 70.0)
	fx.dust_ring(t.position + Vector2(0, 5), 10.0, 8)
	scrap_discount = false
	t.invested = cost
	t.fresh_spent = cost
	t.fresh_paint = true
	Sfx.play("place")
	fx.ring(t.position, 4.0, 20.0, 0.3, t.color())
	fx.text(t.position + Vector2(0, -20), "-%d" % cost, Color("ffd84a"), 7, 0.8)
	_unstick_player()
	return true


func try_upgrade(t: Tower, path: int) -> bool:
	if t == null or state != State.BUILD:
		return false
	var reason: String = upgrade_block_reason(t, path)
	if reason == "MAX" and overcharge_block_reason(t) == "":
		return try_overcharge(t)   # 0.25: the maxed path's button buys Overcharge
	if reason != "":
		banner("%s path is %s" % [Balance.path_name(t.kind, path), "maxed" if reason == "MAX" else "locked (%s)" % lock_text(t, path)], 1.5)
		Sfx.play("denied")
		return false
	var cost: int = upgrade_cost(t, path)
	if not spend(cost, "up:%d" % path):
		return false
	t.set_level(path, t.lvl(path) + 1)
	t.pop_t = Tower.POP_TIME   # 0.15: pop + sparkle, and the new tier pip flashes in the panel
	fx.spark(t.position + Vector2(0, -10), Balance.path_color(t.kind, path).lightened(0.3), 14, 80.0)
	hud.pip_flash(path)
	if has_upgrade("coupon"):
		if cost == 0:
			fx.text(t.position + Vector2(0, -36), "COUPON: FREE", Color("ffd84a"), 7, 1.0)
		coupon_count += 1
	t.invested += cost
	t.fresh_spent += cost
	stats["upgrades_bought"] = int(stats["upgrades_bought"]) + 1
	var td: Dictionary = Balance.tier(t.kind, path, t.lvl(path))
	Sfx.play("upgrade", 1.0 + 0.12 * t.lvl(path))
	fx.ring(t.position, 6.0, 30.0, 0.45, Balance.path_color(t.kind, path), 2.0)
	fx.text(t.position + Vector2(0, -26.0 - 10.0 * mini(t.pop_stack, 4)), String(td["name"]).to_upper(), Balance.path_color(t.kind, path), 8, 1.2)
	t.pop_stack += 1
	t.pop_stack_t = 1.2
	if stand_on():
		stand.refresh_tower_hp(t)
	return true


func sell_tower(t: Tower) -> void:
	if t == null or state != State.BUILD:
		return
	var v: int = sell_value(t)
	towers.erase(t)
	if selected_tower == t:
		selected_tower = null
	if aug.line_tower == t:
		aug.line_tower = null
	gold += v   # a refund, not income: gold_earned stays as it is
	if has_upgrade("scrapyard"):
		scrap_discount = true
	fx.text(t.position + Vector2(0, -14), "+%d" % v, Color("ffd84a"), 8, 0.8)
	fx.ring(t.position, 18.0, 4.0, 0.3, Color("ffd84a"))
	t.queue_free()
	Sfx.play("sell")


## Sell from player input (0.7). A tower bought in this build phase (full refund) sells at once;
## anything else needs a second press within a few seconds, so a stray right-click or X
## cannot throw away an upgraded tower.
func request_sell(t: Tower) -> void:
	if t == null or state != State.BUILD:
		return
	if t.fresh_spent >= t.invested or (sell_armed == t and sell_armed_t > 0.0):
		sell_armed = null
		sell_armed_t = 0.0
		sell_tower(t)
		return
	sell_armed = t
	sell_armed_t = 2.5
	selected_tower = t
	Sfx.play("denied", 1.4)
	banner("Sell %s %d-%d-%d for +%dg?  Press %s or right-click again" % [t.def["name"], t.lvl(0), t.lvl(1), t.lvl(2), sell_value(t), Settings.key_hint("sell")], 2.5)


## Old name kept for tests: removing a tower sells it.
func remove_tower(t: Tower) -> void:
	sell_tower(t)


## Pre-0.16 entry point: move (or swap) a tower onto suggested position `spot`.
func move_tower(t: Tower, spot: int) -> bool:
	return move_tower_to(t, Balance.BUILD_SPOTS[spot])


## 0.16: move a tower to point p between waves. Dropping it on another tower swaps the two;
## a point where it may not stand is refused and the tower goes back. Returns true if it moved.
func move_tower_to(t: Tower, p: Vector2) -> bool:
	var other: Tower = tower_at(p)
	if other == t:
		t.return_home()
		return false
	if other != null:
		var from: Vector2 = t.home
		t.move_to(other.home)
		other.move_to(from)
		other.fresh_paint = true
		other.unmoved_waves = 0
	else:
		var why: String = placement_block(p, t)
		if why != "":
			t.return_home()
			refuse_place(p, why)
			return false
		t.move_to(p)
	t.fresh_paint = true
	t.unmoved_waves = 0
	Sfx.play("place")
	_unstick_player()
	return true


## A refused build or move: a red X and the reason where it was tried.
func refuse_place(p: Vector2, why: String) -> void:
	Sfx.play("denied")
	fx.text(p + Vector2(0, -16), why.to_upper(), Color("ff7a6a"), 7, 0.9)
	fx.ring(p, 10.0, 4.0, 0.25, Color("ff5a5a"))


func _unstick_player() -> void:
	for t: Tower in towers:
		if player.position.distance_to(t.position) < Balance.TOWER_RADIUS + player.radius:
			player.position = t.position + Vector2(0, Balance.TOWER_RADIUS + player.radius + 2.0)


## 0.16: where the runner would build with the keyboard / controller: where they stand.
func runner_build_pos() -> Vector2:
	return player.position.round()


## 0.16: refresh the placement preview (called every frame in the build phase).
func _update_hover(dt: float) -> void:
	mouse_idle += dt
	if state != State.BUILD or paused:
		hover_on = false
		hover_tower = null
		return
	var mp: Vector2 = get_global_mouse_position()
	hover_by_mouse = mouse_idle < 2.5 or drag_tower != null
	hover_pos = mp.round() if hover_by_mouse else runner_build_pos()
	var vr: Rect2 = play_rect()
	hover_on = hover_pos.y < vr.end.y and hover_pos.y > Balance.VIEW.position.y and hover_pos.x >= vr.position.x and hover_pos.x <= vr.end.x
	hover_tower = tower_at(hover_pos) if hover_by_mouse else null
	if drag_tower != null:
		hover_block = "" if tower_at(hover_pos) not in [null, drag_tower] else placement_block(hover_pos, drag_tower)
	else:
		hover_block = placement_block(hover_pos)
		if hover_block == "" and hover_tower == null and kind_full(selected_kind):
			hover_block = "max %d %s" % [kind_cap(selected_kind), Balance.TOWERS[selected_kind].get("card_name", Balance.TOWERS[selected_kind]["name"])]


## The tower the build panel talks about: the clicked one, or the one the runner stands next to.
func focus_tower() -> Tower:
	if selected_tower != null and towers.has(selected_tower):
		return selected_tower
	var best: Tower = null
	var bd: float = Balance.ZONE_RADIUS
	for t: Tower in towers:
		var d: float = t.position.distance_to(player.position)
		if d <= bd:
			bd = d
			best = t
	return best


func _cycle_kind(dir: int) -> void:
	var i: int = Balance.TOWER_ORDER.find(selected_kind)
	selected_kind = Balance.TOWER_ORDER[posmod(i + dir, Balance.TOWER_ORDER.size())]
	Sfx.play("place", 1.5)


# ================================================================ input
func _unhandled_input(event: InputEvent) -> void:
	if not rebinding.is_empty():
		_rebind_input(event)
		return
	if event.is_action_pressed("mute"):
		Sfx.muted = not Sfx.muted
	if event.is_action_pressed("debug"):
		Settings.debug_overlay = not Settings.debug_overlay
		Settings.save_settings()
	if event.is_action_pressed("profiler"):
		Prof.overlay = not Prof.overlay
	if event.is_action_pressed("profiler_report"):
		var path: String = Prof.save_report("F10 in game (last 10 s)", Prof.frames_in(Prof.REPORT_MS))
		banner("Profiler report saved and copied", 2.0)
		print("profiler report: " + path)
	if not menu_stack.is_empty():
		_menu_input(event)
		return
	match state:
		State.VICTORY, State.DEFEAT:
			if victory_offer:
				_victory_offer_input(event)
				return
			if end_t > 0.8 and event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				var emp: Vector2 = hud.get_local_mouse_position()
				if hud.end_button_rect(0).has_point(emp):
					restart()
					return
				if hud.end_button_rect(1).has_point(emp):
					quit_to_title(false)
					return
			if end_t > 0.8 and (event.is_action_pressed("restart") or event.is_action_pressed("start") or event.is_action_pressed("ui_accept")):
				restart()
			elif end_t > 0.8 and event.is_action_pressed("pause"):
				quit_to_title(false)
		State.AUGMENT, State.DRAFT:
			if event.is_action_pressed("pause"):
				open_menu("pause")   # 0.7: settings, save and quit are reachable during a draft
				return
			for i in mini(5, augment_options.size()):
				if event.is_action_pressed("slot_%d" % (i + 1)):
					pick_augment(i)
					return
			if event.is_action_pressed("reroll"):
				reroll_augments()
				return
			if event.is_action_pressed("freeze"):
				toggle_freeze(hud.card_focus)
				return
			if event.is_action_pressed("ui_left"):
				hud.card_focus = posmod(hud.card_focus - 1, maxi(1, augment_options.size()))
			elif event.is_action_pressed("ui_right"):
				hud.card_focus = posmod(hud.card_focus + 1, maxi(1, augment_options.size()))
			elif event.is_action_pressed("ui_accept") and not (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_SPACE):
				pick_augment(hud.card_focus)
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp: Vector2 = get_global_mouse_position()
				for i in augment_options.size():
					if hud.draft_card_rect(i).has_point(mp):
						pick_augment(i)
						return
				for i in augment_options.size():
					if hud.reroll_rect(i).has_point(mp):
						reroll_slot(i)
						return
					if hud.freeze_rect(i).has_point(mp):
						toggle_freeze(i)
						return
		State.BUILD, State.WAVE:
			if event.is_action_pressed("pause"):
				if state == State.BUILD and (selected_tower != null or drag_tower != null):
					# first Esc closes the tower panel (0.7)
					if drag_tower != null:
						drag_tower.return_home()
						drag_tower = null
					selected_tower = null
					sell_armed = null
					Sfx.play("pick", 1.2)
					return
				open_menu("pause")
				return
			# 0.36: in the build phase the controller's right-stick click buys path 3 (it is also the speed button)
			if stand_on() and stand.phase != "":
				if stand.phase != "push" and stand.phase != "cleared":
					stand.shop.input(event)   # 0.40 Last Stand: the shop and the placement view take all input
				return
			if event.is_action_pressed("speed") and not (event is InputEventJoypadButton and state == State.BUILD and focus_tower() != null):
				toggle_speed()
				return
			if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				if hud.speed_rect().has_point(hud.get_local_mouse_position()):
					toggle_speed()
					get_viewport().set_input_as_handled()
					return
			if state == State.BUILD:
				_build_input(event)


func _build_input(event: InputEvent) -> void:
	if event.is_action_pressed("contract"):
		toggle_contract()
		return
	if event.is_action_pressed("start"):
		start_wave()
		return
	for i in mini(8, Balance.TOWER_ORDER.size()):
		if event.is_action_pressed("slot_%d" % (i + 1)):
			selected_kind = Balance.TOWER_ORDER[i]
			# keyboard: 1-4 picks the tower type (0.16: build where you stand with Place)
			Sfx.play("place", 1.5)
	if event.is_action_pressed("prev_tower"):
		_cycle_kind(-1)
	if event.is_action_pressed("next_tower"):
		_cycle_kind(1)
	if event.is_action_pressed("place"):
		# 0.16: build where the runner stands (the runner steps off the new tower)
		var rp: Vector2 = runner_build_pos()
		var why0: String = placement_block(rp)
		if state == State.BUILD and lever_at(player.position) >= 0:
			set_signal(lever_at(player.position))
		elif why0 != "":
			refuse_place(rp, why0)
		else:
			place_tower_at(selected_kind, rp)
	if event.is_action_pressed("upgrade_1"):
		try_upgrade(focus_tower(), 0)
	if event.is_action_pressed("upgrade_2"):
		try_upgrade(focus_tower(), 1)
	if event.is_action_pressed("upgrade_3"):
		try_upgrade(focus_tower(), 2)
	if event.is_action_pressed("target"):
		cycle_target(focus_tower())
	if event.is_action_pressed("sell"):
		var ft: Tower = focus_tower()
		if ft != null:
			request_sell(ft)
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var mp: Vector2 = get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if hud.contract_rect().has_point(hud.get_local_mouse_position()):
				toggle_contract()
				return
			if stand_on() and mp.y < Hud.BUILD_BAR_Y and stand.wreck_at(mp) != null:
				stand.try_rebuild(stand.wreck_at(mp))
				return
			var ft2: Tower = focus_tower()
			if ft2 != null:
				for pi in ft2.levels.size():
					if hud.upgrade_rect(pi).has_point(mp):
						try_upgrade(ft2, pi)
						return
				if hud.sell_rect().has_point(mp):
					request_sell(ft2)
					return
				if hud.target_rect().has_point(mp):
					cycle_target(ft2)
					return
			else:
				for i in Balance.TOWER_ORDER.size():
					if hud.build_card_rect(i).has_point(mp):
						selected_kind = Balance.TOWER_ORDER[i]
						Sfx.play("place", 1.5)
						return
			if mp.y >= Hud.BUILD_BAR_Y:
				return
			mouse_idle = 0.0
			var t: Tower = tower_at(mp)
			if t != null:
				drag_tower = t
				drag_start = mp
				drag_moved = false
			elif selected_tower != null:
				selected_tower = null   # first click on open ground closes the tower panel
			elif lever_at(mp) >= 0:
				set_signal(lever_at(mp))
			else:
				var why: String = placement_block(mp.round())
				if why != "":
					refuse_place(mp.round(), why)
				else:
					place_tower_at(selected_kind, mp.round())
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and drag_tower != null:
			if drag_moved:
				move_tower_to(drag_tower, mp.round())
			else:
				selected_tower = drag_tower
				Sfx.play("place", 1.8)
			drag_tower = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var t3: Tower = tower_at(mp)
			if stand_on() and t3 == null and stand.wreck_at(mp) != null:
				stand.clear_wreck(stand.wreck_at(mp))
				return
			if t3 != null:
				request_sell(t3)
			else:
				selected_tower = null
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_cycle_kind(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	if event is InputEventMouseMotion:
		mouse_idle = 0.0
	if event is InputEventMouseMotion and drag_tower != null:
		var mp2: Vector2 = get_global_mouse_position()
		if mp2.distance_to(drag_start) > 4.0:
			drag_moved = true
		drag_tower.position = mp2


# ================================================================ menus
func open_menu(screen: String) -> void:
	menu_stack.append(screen)
	menu_index = 0   # the title lists Continue first when a save exists
	if screen == "title" and not SaveGame.exists():
		_select_menu_item("new")
	paused = state == State.BUILD or state == State.WAVE
	Sfx.play("pick", 1.6)


## 0.32 map select: the furthest wave and the runners that cleared Normal, per map (shown on the map cards).
func _record_run(won: bool) -> void:
	if Bench.running or Bench.pending:
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--autopilot") or a.begins_with("--test") or a.begins_with("--stand="):
			return
	var r: Dictionary = (Settings.records.get(Balance.MAP_ID, {}) as Dictionary).duplicate(true)
	r["best"] = maxi(int(r.get("best", 0)), wave_index + (0 if won else 1))
	var wl: Array = r.get("won", [])
	if won and not endless and not wl.has(character):
		wl.append(character)
	r["won"] = wl
	Settings.records[Balance.MAP_ID] = r
	Settings.save_settings()


## 0.32 (jan): New run opens the map select (a grid of map cards), then the character select.
func open_map_select() -> void:
	map_mode = ""
	open_menu("maps")
	menu_index = maxi(0, Balance.map_index(Balance.MAP_ID))


## 0.39 Last Stand: the title's button opens its own map select (then the runner select).
func open_stand_select() -> void:
	map_mode = "stand"
	open_menu("maps")
	menu_index = maxi(0, Balance.stand_map_index(Balance.MAP_ID))


func pick_map(id: String) -> void:
	if id != Balance.MAP_ID:
		set_map(id)
	open_character_select()


## 0.13: New run opens the character select; the last pick is pre-selected.
func open_character_select() -> void:
	open_menu("character")
	menu_index = maxi(0, Balance.CHARACTER_ORDER.find(Settings.character if Balance.CHARACTERS.has(Settings.character) else Balance.DEFAULT_CHARACTER))


func pick_character(id: String) -> void:
	if not Balance.CHARACTERS.has(id):
		return
	Settings.character = id
	Settings.save_settings()
	set_character(id)
	SaveGame.erase()
	menu_stack.clear()
	Sfx.play("pick", 1.6)
	_start_run()


func close_menu() -> void:
	if menu_stack.is_empty():
		return
	if menu_stack.back() == "title":
		return
	menu_stack.pop_back()
	menu_index = 0
	if menu_screen() == "maps":
		menu_index = maxi(0, Balance.map_index(Balance.MAP_ID))   # 0.32: back from the runner select
	if menu_stack.is_empty():
		paused = false
		drag_tower = null
	Sfx.play("pick", 1.2)


func menu_screen() -> String:
	return "" if menu_stack.is_empty() else String(menu_stack.back())


func _on_off(b: bool) -> String:
	return "ON" if b else "OFF"


## Items of the current menu screen: {id, label, value}
func menu_items() -> Array[Dictionary]:
	return menu_items_for(menu_screen())


func menu_items_for(screen: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	match screen:
		"title":
			if Balance.STAND_ONLY and not Balance.STAND_MAPS.is_empty():   # 0.41: Last Stand-only build (jan)
				var so: Dictionary = SaveGame.peek(1)
				if not so.is_empty():
					var son: String = String(Balance.character(String(so.get("character", ""))).get("name", ""))
					items.append({"id": "stand_continue", "label": "Continue", "value": "%s, %s %d, %d gold" % [son, "Endless" if bool(so.get("endless", false)) else "wave", int(so.get("wave_index", 0)) + 1, int(so.get("gold", 0))]})
				items.append({"id": "stand_new", "label": "New stand" if not so.is_empty() else "Last Stand", "value": "press again: the saved stand is lost" if confirm_id == "stand_new" and not so.is_empty() else ""})
				items.append({"id": "settings", "label": "Settings", "value": ""})
				items.append({"id": "quit", "label": "Quit", "value": ""})
				return items
			var sv: Dictionary = SaveGame.peek()
			if not sv.is_empty():
				var cname: String = String(Balance.character(String(sv.get("character", ""))).get("name", ""))
				items.append({"id": "continue", "label": "Continue run", "value": "%s%s, %s %d, %d gold" % [cname + ", " if cname != "" else "", Balance.map_name(String(sv.get("map", Balance.default_map()))), "Endless" if bool(sv.get("endless", false)) else "wave", int(sv.get("wave_index", 0)) + 1, int(sv.get("gold", 0))] if not bool(sv.get("victory_offer", false)) else "%s%s, victory: Endless waits" % [cname + ", " if cname != "" else "", Balance.map_name(String(sv.get("map", Balance.default_map())))]})
			items.append({"id": "new", "label": "New run", "value": "press again: the saved run is lost" if confirm_id == "new" and not sv.is_empty() else ""})
			if not Balance.STAND_MAPS.is_empty():
				items.append({"id": "stand", "label": "Last Stand", "value": ""})   # 0.39: the tower-survival mode
			items.append({"id": "settings", "label": "Settings", "value": ""})
			items.append({"id": "quit", "label": "Quit", "value": ""})
		"stand":
			var ss: Dictionary = SaveGame.peek(1)
			if not ss.is_empty():
				var cn: String = String(Balance.character(String(ss.get("character", ""))).get("name", ""))
				items.append({"id": "stand_continue", "label": "Continue", "value": "%s, %s %d, %d gold" % [cn, "Endless" if bool(ss.get("endless", false)) else "wave", int(ss.get("wave_index", 0)) + 1, int(ss.get("gold", 0))]})
			items.append({"id": "stand_new", "label": "New stand", "value": "press again: the saved stand is lost" if confirm_id == "stand_new" and not ss.is_empty() else ""})
			items.append({"id": "back", "label": "Back", "value": ""})
		"maps":
			for m: Variant in (Balance.STAND_MAPS if map_mode == "stand" else Balance.MAPS):
				items.append({"id": "mapsel:" + String((m as Dictionary)["id"]), "label": String((m as Dictionary)["name"]), "value": String((m as Dictionary).get("tier", ""))})
		"character":
			for cid: Variant in Balance.CHARACTER_ORDER:
				var cd: Dictionary = Balance.character(String(cid))
				items.append({"id": "char:" + String(cid), "label": String(cd["name"]), "value": String(cd["role"])})
		"pause":
			items.append({"id": "resume", "label": "Resume", "value": ""})
			items.append({"id": "settings", "label": "Settings", "value": ""})
			items.append({"id": "restart", "label": "Restart run", "value": "press again to restart" if confirm_id == "restart" else ""})
			items.append({"id": "save_quit", "label": "Save and quit to title", "value": "wave restarts" if state == State.WAVE else ""})
			items.append({"id": "quit", "label": "Quit game", "value": "saves first"})
		"settings":
			items.append({"id": "volume", "label": "Master volume", "value": "%d%%" % roundi(Settings.volume * 100.0)})
			items.append({"id": "music_volume", "label": "Music", "value": "%d%%" % roundi(Settings.music_volume * 100.0)})
			items.append({"id": "sfx_volume", "label": "Sound effects", "value": "%d%%" % roundi(Settings.sfx_volume * 100.0)})
			items.append({"id": "fullscreen", "label": "Fullscreen", "value": _on_off(Settings.fullscreen)})
			items.append({"id": "shake", "label": "Screen shake", "value": _on_off(Settings.screen_shake)})
			items.append({"id": "numbers", "label": "Damage numbers", "value": _on_off(Settings.damage_numbers)})
			items.append({"id": "hitstop", "label": "Hit-stop", "value": _on_off(Settings.hit_stop)})
			items.append({"id": "route_arrow", "label": "Arrow to the next ready zone", "value": _on_off(Settings.route_arrow)})
			items.append({"id": "debug", "label": "Debug overlay (DPS)", "value": _on_off(Settings.debug_overlay)})
			items.append({"id": "controls", "label": "Controls", "value": "rebind keys"})
			if state == State.TITLE:
				# 0.25: the Benchmark moved here from the title menu (a tool, not a game mode)
				items.append({"id": "bench", "label": "Advanced: Benchmark", "value": "40 s stress test"})
			items.append({"id": "defaults", "label": "Reset all settings", "value": ""})
			items.append({"id": "back", "label": "Back", "value": ""})
		"controls":
			for a: Dictionary in Settings.ACTIONS:
				var id: String = a["id"]
				items.append({"id": "bind:" + id, "label": String(a["label"]), "value": "press a key..." if rebinding == id else Settings.key_text(id)})
			items.append({"id": "reset_keys", "label": "Reset keys to defaults", "value": ""})
			items.append({"id": "back", "label": "Back", "value": ""})
	return items


func _menu_input(event: InputEvent) -> void:
	var items: Array[Dictionary] = menu_items()
	if items.is_empty():
		return
	var screen: String = menu_screen()
	var grid: bool = screen == "maps" or screen == "character"
	var front: bool = grid or screen == "title"
	var button: int = event.button_index if front and event is InputEventJoypadButton and event.pressed else -1
	var up: bool = event.is_action_pressed("ui_up") or button == JOY_BUTTON_DPAD_UP
	var down: bool = event.is_action_pressed("ui_down") or button == JOY_BUTTON_DPAD_DOWN
	if up or down:
		confirm_id = ""
	if up:
		menu_index = posmod(menu_index - (4 if grid else 1), items.size())
		Sfx.play("ui_hover", 1.0, 0.01)
	elif down:
		menu_index = posmod(menu_index + (4 if grid else 1), items.size())
		Sfx.play("ui_hover", 1.0, 0.01)
	elif event.is_action_pressed("ui_left") or button == JOY_BUTTON_DPAD_LEFT:
		menu_activate(String(items[menu_index]["id"]), -1)
	elif event.is_action_pressed("ui_right") or button == JOY_BUTTON_DPAD_RIGHT:
		menu_activate(String(items[menu_index]["id"]), 1)
	elif event.is_action_pressed("ui_accept") or button == JOY_BUTTON_A:
		menu_activate(String(items[menu_index]["id"]), 0)
	elif button == JOY_BUTTON_B or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if screen == "pause":
			close_menu()
		elif screen != "title":
			close_menu()
	elif menu_screen() == "pause" and event.is_action_pressed("restart"):
		_select_menu_item("restart")
		menu_activate("restart", 0)
	if event is InputEventMouseMotion:
		var mp: Vector2 = hud.get_global_transform_with_canvas().affine_inverse() * event.position
		for i in items.size():
			if hud.menu_item_rect(i, items.size()).has_point(mp):
				menu_index = i
	if event is InputEventMouseButton and event.pressed:
		var mp2: Vector2 = hud.get_global_transform_with_canvas().affine_inverse() * event.position
		for i in items.size():
			if hud.menu_item_rect(i, items.size()).has_point(mp2):
				menu_index = i
				var dir: int = 0
				if event.button_index == MOUSE_BUTTON_RIGHT:
					dir = -1
				menu_activate(String(items[i]["id"]), dir)
				return


func menu_activate(id: String, dir: int) -> void:
	if id.begins_with("mapsel:"):
		var items_m: Array[Dictionary] = menu_items()
		if dir != 0:
			menu_index = posmod(menu_index + dir, items_m.size())
			Sfx.play("ui_hover", 1.0, 0.01)
			return
		pick_map(id.trim_prefix("mapsel:"))
		return
	if id.begins_with("char:"):
		var items_c: Array[Dictionary] = menu_items()
		if dir != 0:
			menu_index = posmod(menu_index + dir, items_c.size())
			Sfx.play("ui_hover", 1.0, 0.01)
			return
		pick_character(id.trim_prefix("char:"))
		return
	if id.begins_with("bind:"):
		if dir == 0:
			rebinding = id.trim_prefix("bind:")
			Sfx.play("pick", 1.4)
		return
	match id:
		"continue":
			if dir == 0:
				continue_run()
		"stand":
			if dir == 0:
				if SaveGame.exists(1):
					open_menu("stand")
				else:
					open_stand_select()
		"stand_continue":
			if dir == 0:
				continue_run(1)
		"stand_new":
			if dir == 0:
				if SaveGame.exists(1) and not _confirmed("stand_new"):
					return
				open_stand_select()
		"map":
			cycle_map(dir)
		"new":
			if dir == 0:
				if SaveGame.exists() and not _confirmed("new"):
					return
				open_map_select()
		"settings":
			if dir == 0:
				open_menu("settings")
		"controls":
			if dir == 0:
				open_menu("controls")
		"bench":
			if dir == 0:
				Bench.pending = true
				Game.skip_title = true
				get_tree().reload_current_scene()
		"quit":
			if dir == 0:
				save_for_quit()
				get_tree().quit()
		"resume":
			if dir == 0:
				close_menu()
		"restart":
			if dir == 0:
				if not _confirmed("restart"):
					return
				restart()
		"save_quit":
			if dir == 0:
				quit_to_title(true)
		"back":
			if dir == 0:
				close_menu()
		"volume":
			var step: int = dir if dir != 0 else 1
			var v: float = Settings.volume + 0.1 * step
			if dir == 0 and v > 1.001:
				v = 0.0
			Settings.volume = clampf(snappedf(v, 0.1), 0.0, 1.0)
		"music_volume", "sfx_volume":
			var mstep: int = dir if dir != 0 else 1
			var cur: float = Settings.music_volume if id == "music_volume" else Settings.sfx_volume
			var nv: float = cur + 0.1 * mstep
			if dir == 0 and nv > 1.001:
				nv = 0.0
			nv = clampf(snappedf(nv, 0.1), 0.0, 1.0)
			if id == "music_volume":
				Settings.music_volume = nv
			else:
				Settings.sfx_volume = nv
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
		"shake":
			Settings.screen_shake = not Settings.screen_shake
		"numbers":
			Settings.damage_numbers = not Settings.damage_numbers
		"hitstop":
			Settings.hit_stop = not Settings.hit_stop
		"route_arrow":
			Settings.route_arrow = not Settings.route_arrow
		"debug":
			Settings.debug_overlay = not Settings.debug_overlay
		"defaults":
			if dir == 0:
				Settings.reset_to_defaults()
		"reset_keys":
			if dir == 0:
				Settings.reset_bindings()
	Settings.apply()
	Settings.save_settings()
	Sfx.play("pick", 1.5)


## Two-step confirmation for menu items that throw a run away. Returns true on the second press.
func _confirmed(id: String) -> bool:
	if confirm_id == id and confirm_t > 0.0:
		confirm_id = ""
		return true
	confirm_id = id
	confirm_t = 3.0
	Sfx.play("denied", 1.2)
	return false


func _select_menu_item(id: String) -> void:
	var items: Array[Dictionary] = menu_items()
	for i in items.size():
		if String(items[i]["id"]) == id:
			menu_index = i


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# 0.7: closing the window (X button, Alt+F4) keeps the run like "Save and quit"
		if not bot_active and state != State.TITLE and state != State.VICTORY and state != State.DEFEAT:
			save_for_quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# 0.7: alt-tabbing out of a wave pauses it
		if not bot_active and state == State.WAVE and menu_stack.is_empty():
			open_menu("pause")


func _rebind_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.physical_keycode == KEY_ESCAPE:
			rebinding = ""
			get_viewport().set_input_as_handled()
			return
		Settings.rebind(rebinding, int(k.physical_keycode))
		rebinding = ""
		Sfx.play("pick")
		get_viewport().set_input_as_handled()


# ================================================================ main loop
func _process(delta: float) -> void:
	var dt: float = minf(delta, 1.0 / 30.0)
	banner_t = maxf(0.0, banner_t - dt)
	core_flash = maxf(0.0, core_flash - dt)
	core_jolt = maxf(0.0, core_jolt - dt)
	for i in range(warnings.size() - 1, -1, -1):
		warnings[i]["t"] = float(warnings[i]["t"]) + dt
		if float(warnings[i]["t"]) > 2.2:
			warnings.remove_at(i)
	# 0.15: floating text slides out from under the banner ribbon
	fx.band = Vector2(72.0, 104.0) if banner_t > 0.0 and (state == State.BUILD or state == State.WAVE) else Vector2.ZERO
	core_sfx_t = maxf(0.0, core_sfx_t - dt)
	confirm_t = maxf(0.0, confirm_t - delta)
	if confirm_t <= 0.0:
		confirm_id = ""
	sell_armed_t = maxf(0.0, sell_armed_t - delta)
	if sell_armed_t <= 0.0:
		sell_armed = null
	shake = maxf(0.0, shake - dt * 20.0)
	_cam.zoom = Vector2.ONE * Balance.VIEW_ZOOM   # 0.44: Last Stand maps show more of the world (arena "view")
	_cam.position = Balance.VIEW.position
	if shake > 0.0 and Settings.screen_shake:
		_cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	else:
		_cam.offset = Vector2.ZERO
	_update_hover(delta)
	match state:
		State.VICTORY, State.DEFEAT:
			end_t += dt
			fx.update(dt)
			return
		State.TITLE, State.DRAFT, State.AUGMENT:
			fx.update(dt)
			return
	if paused:
		return
	if stand_on() and stand.phase != "":
		stand.update_intermission(dt)   # 0.40 Last Stand: level-up push, shop, placement (the chapter stands still)
		stand.pin_runner(dt)
		for t0: Tower in towers:
			t0.pop_t = maxf(0.0, t0.pop_t - dt)
			t0.hurt_t = maxf(0.0, t0.hurt_t - dt)       # hit flashes and beams fade instead of hanging in the shop
			t0.beam_vis = maxf(0.0, t0.beam_vis - dt)
			t0.motion(dt)
			t0.queue_redraw()
		fx.update(dt)
		return
	if state == State.BUILD:
		if stand_on():
			stand.pin_runner(dt)   # 0.39 Last Stand: the runner stays on the keep
		else:
			player.update(dt)
		for t: Tower in towers:
			t.pop_t = maxf(0.0, t.pop_t - dt)
			t.pop_stack_t -= dt
			if t.pop_stack_t <= 0.0:
				t.pop_stack = 0
			t.motion(dt)   # 0.16: idle heads sweep between waves too
			t.queue_redraw()
		fx.update(dt)
		return
	for _i in game_speed:
		if state != State.WAVE or paused:
			break
		if hitstop_t > 0.0:
			hitstop_t -= dt
			continue
		_update_wave(dt, game_speed > 1)
	if game_speed > 1:
		fx.flush_ambient()


func _update_wave(dt: float, defer_ambient: bool = false) -> void:
	Prof.begin(&"spawns + timers")
	run_time += dt
	wave_time += dt
	while not pending_summons.is_empty() and enemies.size() < wave_alive_cap:
		var summon: Dictionary = pending_summons.pop_front()
		spawn_on_lane(summon["type"], summon["lane"], summon["dist"], summon["stun"])
	if wave_alive_cap == 0 or enemies.size() < wave_alive_cap:
		spawn_clock += dt
		while not spawn_queue.is_empty() and float(spawn_queue[0]["t"]) <= spawn_clock:
			if wave_alive_cap > 0 and enemies.size() >= wave_alive_cap:
				break
			var e: Dictionary = spawn_queue.pop_front()
			var ne: Enemy = stand.spawn_entry(e) if stand_on() else _spawn(String(e["type"]), int(e["lane"]), bool(e.get("elite", false)), String(e.get("crown", "")))
			if ne != null and bool(e.get("reserve", false)):
				ne.reserve = true
			last_spawn_t = wave_time
	for i in range(timers.size() - 1, -1, -1):
		timers[i]["t"] = float(timers[i]["t"]) - dt
		if float(timers[i]["t"]) <= 0.0:
			var f: Callable = timers[i]["f"]
			timers.remove_at(i)
			f.call()
	Prof.end(&"spawns + timers")
	Prof.begin(&"runner + kit")
	if stand_on():
		stand.update(dt)   # 0.39 Last Stand: the lens, the runner's shot on the keep, the boss and the rout
	else:
		player.update(dt)
		_update_waystones(dt)
		kit.update(dt)
	Prof.end(&"runner + kit")
	Prof.begin(&"zones + augments")
	_update_zones(dt)
	aug.update(dt, player_in_zone)
	_update_memes(dt)
	_update_017(dt)
	Prof.end(&"zones + augments")
	Prof.begin(&"cds traps")
	_enemy_grid.begin()
	_update_cds(dt)
	_enemy_grid.end()
	Prof.end(&"cds traps")
	Prof.begin(&"towers")
	for t: Tower in towers:
		t.update(dt)
	_update_winch(dt)
	_update_flood()
	Prof.end(&"towers")
	Prof.begin(&"foes")
	for e: Enemy in enemies:
		if not e.dead:
			e.update(dt)
	_update_ground(dt)
	a34.update(dt)
	p36.update(dt)   # 0.36 third paths
	_update_kegs(dt)
	_update_triplines(dt)
	_update_cloak(dt)
	Prof.end(&"foes")
	Prof.begin(&"bolts")
	_enemy_grid.begin()
	for b: Bolt in bolts:
		if not b.dead:
			b.update(dt)
	_enemy_grid.end()
	Prof.end(&"bolts")
	Prof.begin(&"shells")
	for s: Shell in shells:
		if not s.dead:
			s.update(dt)
	Prof.end(&"shells")
	Prof.begin(&"coins + fx")
	coins.update(dt)
	fx.update(dt, defer_ambient)
	Prof.end(&"coins + fx")
	# 0.15: below the low-core line a heartbeat thumps (the HUD edge pulses with it)
	if core_hp > 0.0 and core_hp / core_max() < Hud.LOW_CORE:
		heartbeat_t -= dt
		if heartbeat_t <= 0.0:
			heartbeat_t = 1.15
			Sfx.play("heartbeat")
	Prof.begin(&"cleanup")
	_cleanup()
	Prof.end(&"cleanup")
	if core_hp <= 0.0 and has_upgrade("copium_tank") and not copium_used:
		_copium()
	if core_hp <= 0.0 and stand_on():
		stand.save_keep()
	if core_hp <= 0.0 and stand_on() and stand.waves_mode():
		stand.lose_wave()   # 0.43: a fallen keep loses the wave, not the run
		return
	if core_hp <= 0.0:
		core_hp = 0.0
		_end(false)
		return
	if spawn_queue.is_empty() and pending_summons.is_empty() and enemies.is_empty() and timers.is_empty():
		_wave_cleared()


func _cleanup() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].dead:
			if enemies[i] == boss:
				boss = null
			_release("enemy", enemies[i])
			enemies.remove_at(i)
	for i in range(bolts.size() - 1, -1, -1):
		if bolts[i].dead:
			_release("bolt", bolts[i])
			bolts.remove_at(i)
	for i in range(shells.size() - 1, -1, -1):
		if shells[i].dead:
			_release("shell", shells[i])
			shells.remove_at(i)


func _spawn(kind: String, lane: int, elite: bool = false, crown: String = "") -> Enemy:
	lane = clampi(lane, 0, Balance.LANES.size() - 1)
	var e: Enemy = _acquire("enemy", func() -> Node2D: return Enemy.new()) as Enemy
	var role: String = String(Balance.ENEMIES[kind]["role"])
	var sp: Vector2 = Vector2.ZERO
	if role == "hunter":
		sp = Balance.HUNTER_SPAWNS[hunter_spawn_i % Balance.HUNTER_SPAWNS.size()]
		hunter_spawn_i += 1
	if elite and crown == "":
		var crown_ids: Array = Balance.CROWNS.keys()
		crown = String(crown_ids[rng.randi_range(0, crown_ids.size() - 1)])
	e.setup(self, kind, lane, sp, elite, crown)
	if state == State.WAVE:
		var wd: Dictionary = wave_def()
		e.max_hp *= float(wd.get("hp_mult", 1.0)) * Balance.WAVE_HP_SCALE
		if elite:
			e.max_hp *= float(wd.get("elite_hp_mult", 1.0))   # 0.19: Endless crowns get tougher too
		if stand_on():
			e.max_hp *= stand.hp_mult_at(stand.minute())   # 0.39 Last Stand: foes toughen minute by minute
		e.hp = e.max_hp
	enemies.append(e)
	_enemy_grid.spawned(e)
	if role == "boss":
		boss = e
		banner(String(Balance.ENEMIES[kind]["name"]).to_upper() + " APPROACHES", 3.0)
		add_shake(6.0)
		hitstop(juice("hitstop_boss"))
		Sfx.play("boss_intro")
		later(1.8, func() -> void: Sfx.play("boss_roar"))
	elif elite:
		fx.text(e.position + Vector2(0, -16), String(e.crown["name"]).to_upper(), Color(String(e.crown["color"])), 8, 1.2)
	# 0.15: an edge warning where flyers and elites come in (one per kind every few seconds)
	if state == State.WAVE and (elite or e.is_flying()):
		var wk: String = kind + ("*" if elite else "")
		if run_time - float(warned_t.get(wk, -99.0)) > 4.0:
			warned_t[wk] = run_time
			warnings.append({"kind": kind, "elite": elite, "fly": e.is_flying(), "pos": e.position, "t": 0.0})
	return e


## Spawn a lane walker part-way down a lane (boss summons).
func spawn_on_lane(kind: String, lane: int, dist: float, stun: float = 0.0) -> Enemy:
	if wave_alive_cap > 0 and enemies.size() >= wave_alive_cap:
		var alive: int = 0
		for foe: Enemy in enemies:
			if not foe.dead:
				alive += 1
		if alive >= wave_alive_cap:
			pending_summons.append({"type": kind, "lane": lane, "dist": dist, "stun": stun})
			return null
	lane = clampi(lane, 0, Balance.LANES.size() - 1)
	var e: Enemy = _spawn(kind, lane)
	e.place_on_lane(lane, dist)
	e.stun_t = stun
	return e


func collision_candidates(a: Vector2, b: Vector2, reach: float, radius_factor: float = 1.0) -> Array[Enemy]:
	return _enemy_grid.query(enemies, a, b, reach, radius_factor)


func enemy_relocated() -> void:
	_enemy_grid.dirty = true


# ================================================================ Sapper kegs (0.12)
## The tower a Sapper goes for: the nearest one in reach that has no keg and no other Sapper on the way.
func sapper_target(e: Enemy) -> Tower:
	var best: Tower = null
	var bd: float = float(e.def["plant_range"])
	for t: Tower in towers:
		var dd: float = t.position.distance_to(e.position)
		if dd > bd:
			continue
		var taken: bool = false
		for k: Dictionary in kegs:
			if k["tower"] == t:
				taken = true
		for o: Enemy in enemies:
			if o != e and not o.dead and o.plant_tower == t:
				taken = true
		if not taken:
			bd = dd
			best = t
	return best


func plant_keg(e: Enemy, t: Tower) -> void:
	var fuse: float = float(e.def["fuse"])
	kegs.append({"pos": e.position, "t": fuse, "fuse": fuse, "tower": t,
		"jam": float(e.def["jam_time_elite"] if e.elite else e.def["jam_time"]), "r": float(e.def["stamp_radius"])})
	fx.text(e.position + Vector2(0, -16), "KEG!", Color("ffb050"), 8, 1.0)
	Sfx.play("place", 0.8, 0.1)
	Sfx.play("sapper_fuse", 1.0, 0.1)


func _update_kegs(dt: float) -> void:
	for i in range(kegs.size() - 1, -1, -1):
		var k: Dictionary = kegs[i]
		var kp: Vector2 = k["pos"]
		k["t"] = float(k["t"]) - dt
		var stamp: bool = player.can_stamp_keg() and player.position.distance_to(kp) <= float(k["r"]) + player.radius
		if stand_on():
			stamp = stand.cur.distance_to(kp) <= float(k["r"]) + 4.0   # 0.39 Last Stand: the lens centre stamps kegs out
		if stamp:
			kegs.remove_at(i)
			stats["kegs_stamped"] = int(stats.get("kegs_stamped", 0)) + 1
			var kt: Tower = k["tower"]
			if has_upgrade("keg_stand") and is_instance_valid(kt) and towers.has(kt) and not kt.keg_boost:
				kt.keg_boost = true   # 0.20 Keg Stand: that tower's next special is stronger
				fx.text(kt.position + Vector2(0, -28), "KEG STAND!", Color("78cc4a"), 8, 1.2)
			fx.text(kp + Vector2(0, -12), "STAMPED", Color("9ff0ff"), 8, 1.0)
			fx.spark(kp, Color("c8b89a"), 8, 60.0)
			Sfx.play("thump", 1.2, 0.05)
			continue
		if float(k["t"]) > 0.0:
			continue
		kegs.remove_at(i)
		stats["kegs_blown"] = int(stats.get("kegs_blown", 0)) + 1
		fx.ring(kp, 4.0, 26.0, 0.35, Color("ffb050"), 2.0)
		fx.spark(kp, Color("ff8a3a"), 14, 110.0)
		add_shake(2.5)
		Sfx.play("boom", 1.3, 0.05)
		var t: Tower = k["tower"]
		if is_instance_valid(t) and towers.has(t):
			t.jam_t = maxf(t.jam_t, float(k["jam"]) * jam_mult())
			fx.text(t.position + Vector2(0, -26), "JAMMED", Color("ff9a5a"), 8, 1.2)


# ================================================================ 0.28 foes (ChatGPT concepts, jan)
## Kilnback: the shell cracks off.
func on_shell_break(e: Enemy) -> void:
	fx.text(e.position + Vector2(0, -22), "SHELL BREAKS!", Color("ff9a5a"), 8, 1.0)
	fx.spark(e.position, Color("cf8061"), 14, 90.0)
	fx.ring(e.position, 4.0, 22.0, 0.3, Color("ffb070"), 2.0)
	add_shake(1.5)
	Sfx.play("thump", 0.8, 0.05)


## Standardbearer: the foes ahead of it on its lane that a rally reaches (nearest first, at most rally_max).
func rally_targets(b: Enemy) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var reach: float = float(b.def["rally_range"])
	for e: Enemy in enemies:
		if e == b or e.dead or e.is_hunter() or e.lane != b.lane or e.at_core or e.path.is_empty():
			continue
		var ahead: float = e.progress - b.progress
		if ahead > 0.0 and ahead <= reach:
			out.append(e)
	out.sort_custom(func(x: Enemy, y: Enemy) -> bool: return x.progress < y.progress)
	if out.size() > int(b.def["rally_max"]):
		out.resize(int(b.def["rally_max"]))
	return out


func rally(b: Enemy) -> void:
	var n: int = 0
	for e: Enemy in rally_targets(b):
		e.haste_t = maxf(e.haste_t, float(b.def["rally_time"]))
		e.haste_mult = float(b.def["rally_mult"])   # no stacking: the same mult, the longer time
		n += 1
	fx.ring(b.position, 6.0, float(b.def["rally_range"]), 0.4, Color("ffd070", 0.9), 1.5)
	fx.text(b.position + Vector2(0, -22), "RALLY!", Color("ffd070"), 8, 0.9)
	Sfx.play("zone_enter", 0.8, 0.1)


## Threadkeeper: where a tripline on `side` of the road would go, [a, b], or [] if there is no room.
func tripline_spot(e: Enemy, side: float) -> Array:
	if e.path.is_empty():
		return []
	var dir: Vector2 = _lane_dir(e.lane, e.progress)
	var out: Vector2 = dir.orthogonal() * side
	var a: Vector2 = e.position + out * (Balance.LANE_CLEAR * 0.5)
	var b: Vector2 = a + out * float(e.def["line_length"])
	for q: Vector2 in [a, b, (a + b) * 0.5]:
		var tr: Rect2 = play_rect()
		if q.x < tr.position.x + 12.0 or q.y < tr.position.y + 12.0 or q.x > tr.end.x - 12.0 or q.y > tr.end.y - 8.0:
			return []
		if q.distance_to(Balance.CORE_POS) < Balance.CORE_RADIUS + 26.0:
			return []
	if Geometry2D.segment_intersects_circle(a, b, Balance.CORE_POS, Balance.CORE_RADIUS + 26.0) >= 0.0:
		return []
	return [a, b]


func triplines_of(e: Enemy) -> int:
	var n: int = 0
	for l: Dictionary in triplines:
		if l["owner"] == e and int(l["uid"]) == e.uid:
			n += 1
	return n


func add_tripline(e: Enemy, side: float) -> void:
	var sp: Array = tripline_spot(e, side)
	if sp.is_empty():
		return
	var life: float = float(e.def["line_life"])
	triplines.append({"a": sp[0], "b": sp[1], "t": life, "life": life, "owner": e, "uid": e.uid,
		"slow": float(e.def["slow"]), "slow_time": float(e.def["slow_time"])})
	Sfx.play("place", 1.3, 0.1)


## Lines time out, vanish with their owner, and trip the runner who walks across one (a dash cuts it).
func _update_triplines(dt: float) -> void:
	var pp: Vector2 = player.position
	var last: Vector2 = _trip_last if _trip_last != Vector2.INF else pp
	_trip_last = pp
	for i in range(triplines.size() - 1, -1, -1):
		var l: Dictionary = triplines[i]
		var o: Enemy = l["owner"]
		l["t"] = float(l["t"]) - dt
		if float(l["t"]) <= 0.0 or not is_instance_valid(o) or o.dead or o.uid != int(l["uid"]):
			triplines.remove_at(i)
			continue
		if not player.is_active() or last == pp:
			continue
		if Geometry2D.segment_intersects_segment(last, pp, l["a"], l["b"]) == null:
			continue
		triplines.remove_at(i)
		var mid: Vector2 = ((l["a"] as Vector2) + (l["b"] as Vector2)) * 0.5
		if player.is_dashing():
			fx.text(mid + Vector2(0, -10), "CUT", Color("9ff0ff"), 8, 0.8)
			fx.spark(mid, Color("bff6f0"), 8, 70.0)
			stats["lines_cut"] = int(stats.get("lines_cut", 0)) + 1
		else:
			player.trip(float(l["slow"]), float(l["slow_time"]))
			fx.text(pp + Vector2(0, -16), "TRIPPED", Color("8af0e8"), 8, 0.9)
			stats["lines_tripped"] = int(stats.get("lines_tripped", 0)) + 1
			Sfx.play("thump", 1.4, 0.05)


## Tollwing at the core: its loot is gone.
func toll_escape(e: Enemy) -> void:
	fx.text(e.position + Vector2(0, -20), "-%dg STOLEN" % e.carried, Color("ff9a8b"), 8, 1.2)
	stats["gold_stolen"] = int(stats.get("gold_stolen", 0)) + e.carried
	e.carried = 0


# ================================================================ ground effects (Firebed, Skyfall craters)
func add_ground(kind: String, pos: Vector2, radius: float, life: float, value: float, tw: Tower, from_special: bool = false) -> void:
	ground.append({"kind": kind, "pos": pos, "r": radius, "t": life, "life": life, "v": value, "tw": tw, "credit": Game.tower_credit(tw), "from_special": from_special})


func _update_ground(dt: float) -> void:
	_spore_reseed_pending()
	for i in range(ground.size() - 1, -1, -1):
		var g: Dictionary = ground[i]
		g["t"] = float(g["t"]) - dt
		if float(g["t"]) <= 0.0:
			ground.remove_at(i)
			continue
		var pos: Vector2 = g["pos"]
		var r: float = float(g["r"])
		var hay: bool = g["kind"] == "spore" and has_upgrade("hay_fever")   # 0.34 Hay Fever: spores reach flyers
		for e: Enemy in enemies:
			if e.dead or (e.is_flying() and not hay) or e.position.distance_to(pos) > r + e.radius:
				continue
			if g["kind"] == "fire":
				if has_upgrade("napalm"):
					e.slow_amt = maxf(e.slow_amt, aug.v("napalm", "slow"))
					e.slow_t = maxf(e.slow_t, 0.2)
				if e.fire_cd <= 0.0:
					e.fire_cd = 0.5
					var tw: Tower = g["tw"] if is_instance_valid(g["tw"]) else null
					var flags: int = DMG_PIERCE_ARMOR | DMG_QUIET
					if bool(g.get("from_special", false)):
						flags |= DMG_FROM_SPECIAL
					damage_enemy(e, float(g["v"]) * 0.5, false, e.position, "tower", tw, flags, String(g.get("credit", "")))
			elif g["kind"] == "spore":
				_spore_touch(e, g)
			else:
				e.slow_amt = maxf(e.slow_amt, float(g["v"]))
				e.slow_t = maxf(e.slow_t, 0.2)


func _update_cloak(dt: float) -> void:
	if cloak_t <= 0.0:
		return
	cloak_t -= dt
	cloak_tick -= dt
	if cloak_tick > 0.0 or not player.is_active():
		return
	var tw: Tower = cloak_tower if is_instance_valid(cloak_tower) else null
	if tw == null:
		cloak_t = 0.0
		return
	cloak_tick = tw.tv(0, 3, "cloak_tick")
	var r: float = tw.tv(0, 3, "cloak_radius")
	var pts: Array[Vector2] = []
	for e: Enemy in enemies:
		if not e.dead and e.position.distance_to(player.position) <= r + e.radius:
			damage_enemy(e, tw.tv(0, 3, "cloak_damage"), false, e.position, "tower", tw, DMG_FROM_SPECIAL)
			pts = [player.position, e.position]
			fx.lightning(pts, Color("9ff0ff"), 0.1)


# ================================================================ zones & specials
func _update_zones(dt: float) -> void:
	var any_inside: bool = false
	var probe: Vector2 = zone_probe()
	for t: Tower in towers:
		var inside: bool = (player.is_active() or stand_on()) and probe.distance_to(t.position) <= zone_radius()
		if inside:
			any_inside = true
		if inside and not t.player_inside:
			_on_zone_enter(t)
			p36.zone_enter(t)   # 0.36: any visit counts, ready or not
		elif t.player_inside and not inside:
			p36.zone_exit(t)
		t.player_inside = inside
		# 0.15 Rest Stop: stand still in a recharging zone to cut its cooldown once per wave
		if has_upgrade("rest_stop") and inside and not t.rested and not t.is_ready() and player.vel.length() < 10.0:
			t.rest_t += dt
			if t.rest_t >= aug.v("rest_stop", "time"):
				t.rested = true
				t.cooldown = maxf(0.0, t.cooldown - aug.v("rest_stop", "cut"))
				fx.text(t.position + Vector2(0, -34), "REST STOP -%ds" % int(aug.v("rest_stop", "cut")), Color("9ff0ff"), 7, 1.0)
				fx.ring(t.position, 6.0, zone_radius(), 0.4, Color("9ff0ff"), 1.0)
		elif not inside:
			t.rest_t = 0.0
	player_in_zone = any_inside
	if player.is_active():
		haul_dist += player.distance_moved
	# Dead Run: time spent outside every activation zone charges the next special
	if has_upgrade("dead_run") and not dead_run_charged:
		if any_inside or not player.is_active():
			outside_time = 0.0
		else:
			outside_time += dt
			if outside_time >= aug.v("dead_run", "time"):
				dead_run_charged = true
				fx.text(player.position + Vector2(0, -12), "DEAD RUN READY", Color("ffd84a"), 8, 1.0)
				Sfx.play("ready", 0.8)


func _on_zone_enter(t: Tower) -> void:
	if has_upgrade("detour") and not detour_seen.has(t):
		detour_seen.append(t)
		detour_stacks += 1
		detour_t = aug.v("detour", "time")
		fx.text(player.position + Vector2(0, -14), "DETOUR x%d" % detour_stacks, Color("9ff0ff"), 7, 0.7)
	if t.flooded:
		t.denied_flash = 0.4   # 0.30 Tidemill: under water, no special until the shelf drains
		Sfx.play("denied", 1.0, 0.2)
		return
	if stand_on() and t.is_ready() and stand.ember.zone_block(t):
		return   # 0.42: an Abbess seal, or a Pastepot's glue (a second pass fires it)
	if t.is_ready() or kit.zone_override(t):
		# 0.15: stepping in should feel like a hit: a burst ring in the tower's colour
		fx.ring(t.position, zone_radius() * 0.5, zone_radius() + 8.0, 0.35, Color(t.color(), 0.9), 3.0)
		fx.dust(player.position + Vector2(0, 5), 4, 4.0)
		Sfx.play("zone_enter", randf_range(0.95, 1.08), 0.05)
		trigger_special(t)
	else:
		t.denied_flash = 0.4
		Sfx.play("denied", 1.0, 0.2)
	a34.zone_enter(t)   # 0.34 Zip Line: after the zone's own special


func special_cooldown_mult(t: Tower) -> float:
	var m: float = aug.set_value("circuit", "special_cd_mult", 1.0) * aug.set_value("wake", "special_cd_mult", 1.0)
	if has_upgrade("overdrive"):
		m *= aug.v("overdrive", "cd_mult")
	if has_upgrade("tight_circuit"):
		for o: Tower in towers:
			if o != t and o.position.distance_to(t.position) <= Balance.TIGHT_CIRCUIT_DIST:
				m *= aug.v("tight_circuit", "cd_mult")
				break
	if stand_on():
		m *= tf.cd_mult(t)   # 0.43: specials come sooner, Restless
	return m


func attack_interval_mult(t: Tower) -> float:
	var m: float = aug.set_value("bastion", "basic_rate_mult", 1.0)
	if has_upgrade("cope") and cope_t > 0.0:
		m *= aug.v("cope", "rate_mult")
	if has_upgrade("lane_watch") and t.lane_side:
		m *= aug.v("lane_watch", "rate_mult")
	# Bell Ward tier 1 (Quickening): nearby towers attack faster
	var qb: Tower = quickening_bell(t)
	if qb != null:
		m *= qb.tv(1, 1, "aura_rate")
	# 0.20 Full Roster: a type with all of its towers out attacks faster
	if has_upgrade("full_roster") and kind_count(t.kind) >= int(aug.v("full_roster", "count")):
		m *= aug.v("full_roster", "rate_mult")
	if t.overcharge > 0:
		m /= overcharge_mult(t, "rate")
	if stand_on():
		m *= stand.ember.rate_mult(t)   # 0.42 Tea Sentinel steam
	if t.turret:
		m *= stand.turret_rate_mult()   # 0.39 Last Stand: the runner's shot
	elif stand_on() and has_upgrade("ls_watchfire") and t.position.distance_to(Balance.CORE_POS) <= stand.aug_v("ls_watchfire", "reach", 90.0):
		m /= stand.aug_v("ls_watchfire", "rate_mult", 1.2)
	if stand_on() and not t.turret:
		m *= tf.rate_mult(t)   # 0.43: faster fire, ranks, Swift
	return m * p36.rate_mult(t)


func basic_damage_mult(t: Tower) -> float:
	var m: float = aug.set_value("bastion", "basic_damage_mult", 1.0)
	if is_hermit(t):
		m *= aug.v("hermit", "damage_mult")
	if t.kind == "ballista" and has_upgrade("sharpened_heads"):
		m *= aug.v("sharpened_heads", "mult")
	if has_upgrade("lane_watch") and t.lane_side:
		m *= aug.v("lane_watch", "dmg_mult")
	if t.overcharge > 0:
		m *= overcharge_mult(t, "damage")
	if t.turret:
		m *= stand.turret_mult()   # 0.39 Last Stand: the runner's shot grows with the level (0.40)
	elif stand.iron_will_on:
		m *= stand.aug_v("ls_iron_will", "mult", 1.4)
	if stand_on():
		m *= stand.merge_mult(t, "dmg")   # 0.40: merged towers hit harder
		if not t.turret:
			m *= tf.shot_mult(t)   # 0.43: smaller faster shots, heavy shot, ranks, Twin
	return m * p36.basic_mult(t)


func trigger_special(t: Tower, from_lantern: bool = false, mult: float = 1.0) -> void:
	var power: float = 1.0 + aug.set_value("circuit", "special_power", 0.0)
	var tags: Array[String] = []
	if t.overcharge > 0:
		power += float(Balance.ECONOMY["overcharge"]["special"]) * t.overcharge
	power += kit.special_power(t, tags)
	if has_upgrade("blood_pact"):
		power += aug.v("blood_pact", "power")
	power += aug.set_value("greentext", "special_power", 0.0)
	if stand_on():
		power += aug.set_value("wake", "special_power", 0.0) + stand.on_special(t)
		power *= stand.merge_mult(t, "special")   # 0.40: merged towers fire bigger specials
	if has_upgrade("gigachad"):
		power += aug.v("gigachad", "power")
	if has_upgrade("all_in"):
		power += aug.v("all_in", "power")
	if has_upgrade("mald") and mald_stacks > 0:
		var mb2: float = aug.v("mald", "per_heart") * mald_stacks
		power += mb2
		tags.append("MALD +%d%%" % int(mb2 * 100.0))
	if has_upgrade("greentext_saga"):
		saga_lines += 1
		var lines: Array[String] = [">be tower", ">fire special", ">foes everywhere", ">mfw", ">this one's for the core"]
		fx.text(t.position + Vector2(0, -44), lines[mini(saga_lines, lines.size()) - 1], Color("78cc4a"), 8, 1.4, 10.0)
		if saga_lines == int(aug.v("greentext_saga", "lines")):
			power += aug.v("greentext_saga", "power")
			tags.append("GREENTEXT +%d%%" % int(aug.v("greentext_saga", "power") * 100.0))
			banner(" ".join(lines), 3.0)
	var dashed: bool = player.is_dashing()
	if has_upgrade("mixed_bag"):
		var mbb: float = mixed_bag_bonus()
		power += mbb
		tags.append("MIXED BAG +%d%%" % int(mbb * 100.0))
	if t.keg_boost:
		t.keg_boost = false
		if has_upgrade("keg_stand"):
			power += aug.v("keg_stand", "power")
			tags.append("KEG STAND")
	if has_upgrade("close_quarters") and t.near_core:
		power += aug.v("close_quarters", "power")
		tags.append("CLOSE QUARTERS")
	if has_upgrade("far_flung"):
		var ff: float = far_flung_bonus(t.position)
		if ff >= 0.05:
			power += ff
			tags.append("FAR FLUNG +%d%%" % int(ff * 100.0))
	if has_upgrade("hot_spot") and t == hot_tower:
		power += aug.v("hot_spot", "power")
		tags.append("HOT SPOT")
		earn(int(aug.v("hot_spot", "gold")), t.position + Vector2(0, -16))
	var twin: Tower = twin_of(t) if not _twinning else null
	if twin != null:
		mult *= aug.v("twin_towers", "power")
		tags.append("TWIN TOWERS")
	if mult != 1.0:
		power *= mult
	if has_upgrade("dead_run") and dead_run_charged:
		power += aug.v("dead_run", "power")
		dead_run_charged = false
		tags.append("DEAD RUN")
	var haul: float = long_haul_bonus()
	if haul >= 0.05:
		power += haul
		tags.append("HAUL +%d%%" % int(haul * 100.0))
	if has_upgrade("slipstream") and dashed:
		power += aug.v("slipstream", "power")
		tags.append("SLIPSTREAM")
	if has_upgrade("momentum"):
		if run_time - last_special_t <= aug.v("momentum", "window"):
			momentum_links += 1
		else:
			momentum_links = 0
		var mb: float = aug.v("momentum", "per_link") * momentum_links
		if mb > 0.0:
			power += mb
			tags.append("MOMENTUM +%d%%" % int(mb * 100.0))
	last_special_t = run_time
	haul_dist = 0.0
	outside_time = 0.0

	_fire_special(t, power)
	if stand_on():
		tf.on_special(t, power)   # 0.43: impact + L3 ultimate
	if twin != null:
		# 0.17 Twin Towers: the partner fires too (its own cooldown starts as usual)
		_twinning = true
		fx.lightning([t.position + Vector2(0, -10), twin.position + Vector2(0, -10)] as Array[Vector2], t.color(), 0.25)
		trigger_special(twin, false, aug.v("twin_towers", "power"))
		_twinning = false
	if has_upgrade("encore") and not encore_used:
		encore_used = true   # 0.15 Encore: the first special of the wave goes off again
		later(aug.v("encore", "delay"), func() -> void:
			if is_instance_valid(t) and state == State.WAVE:
				_fire_special(t, power)
				fx.text(t.position + Vector2(0, -30), "ENCORE!", Color("c8b8ff"), 8, 1.0))
	if has_upgrade("second_volley"):
		later(aug.v("second_volley", "delay"), func() -> void:
			if is_instance_valid(t) and state == State.WAVE:
				_fire_special(t, power * aug.v("second_volley", "power"))
				fx.text(t.position + Vector2(0, -30), "AGAIN!", Color("c8b8ff"), 7, 0.8))
	if has_upgrade("ratio"):
		var k0: int = t.special_kills
		later(aug.v("ratio", "window"), func() -> void:
			if not is_instance_valid(t):
				return
			var n: int = t.special_kills - k0
			if n > ratio_best and ratio_best >= 0 and n > 0:
				t.cooldown *= 1.0 - aug.v("ratio", "refund")
				fx.text(t.position + Vector2(0, -30), "RATIO + L (%d > %d)" % [n, ratio_best], Color("78cc4a"), 8, 1.2)
			ratio_best = n)

	var cd: float = float(t.def["special_cd"]) * special_cooldown_mult(t)
	if has_upgrade("slipstream") and dashed:
		cd *= aug.v("slipstream", "cd_mult")
	t.cooldown = cd
	t.cooldown_total = maxf(cd, 0.01)
	t.ready_wait = 0.0
	t.special_fired()
	fx.dust_ring(t.position + Vector2(0, 5), 12.0, 10)   # 0.15: the special kicks up dust at the base
	player.on_special()
	if has_upgrade("overdrive"):
		damage_core(aug.v("overdrive", "core_cost"), "overdrive")
	t.specials_fired += 1
	t.wave_specials += 1
	aug.line_tower = t
	if has_upgrade("grand_tour") and not tour_done and towers.size() >= 2:
		if not tour_fired.has(t):
			tour_fired.append(t)
		if tour_fired.size() >= towers.size():
			tour_done = true
			tour_t = aug.v("grand_tour", "time")
			for o: Tower in towers:
				o.cooldown = 0.0
				o.ready_pop = 0.5
			banner("GRAND TOUR! Every special is ready", 2.0)
			Sfx.play("relay")
	stats["specials"] = int(stats["specials"]) + 1
	add_shake(juice("shake_special"))
	hitstop(juice("hitstop_special"))
	fx.ring(t.position, zone_radius(), zone_radius() + 14.0, 0.35, t.color(), 2.0)
	for i in tags.size():
		fx.text(t.position + Vector2(0, -26 - i * 9), tags[i], Color("c8b8ff"), 7, 1.1, 14.0)
	if has_upgrade("golden_route"):
		earn(int(aug.v("golden_route", "gold")), t.position + Vector2(0, -8))
	_return_trip(t)
	kit.after_special(t, power, from_lantern)
	# Coil Capacitor tier 3 (Relay Coil): any other special also fires a ready coil from the runner
	if t.kind != "coil" and not _relaying:
		for c: Tower in towers:
			if c.kind == "coil" and c.lvl(1) >= 3 and c.is_ready():
				_relaying = true
				_special_coil(c, power)
				var ccd: float = float(c.def["special_cd"]) * special_cooldown_mult(c)
				c.cooldown = ccd
				c.cooldown_total = ccd
				c.special_fired()
				fx.text(c.position + Vector2(0, -26), "RELAY!", Color("ffe066"), 8, 1.0)
				_relaying = false


func _fire_special(t: Tower, power: float) -> void:
	match t.kind:
		"cds": _special_cds(t, power)
		"ballista": _special_ballista(t, power)
		"bell":
			_special_bell(t, power)
			if has_upgrade("echo_chamber"):
				later(aug.v("echo_chamber", "delay"), func() -> void:
					if is_instance_valid(t) and state == State.WAVE:
						_special_bell(t, power * aug.v("echo_chamber", "power")))
		"mortar": _special_bombard(t, power)
		"coil": _special_coil(t, power)
		"prism": _special_prism(t, power)
		"spore": _special_spore(t, power)
		"winch": _special_winch(t, power)


func _return_trip(t: Tower) -> void:
	if not has_upgrade("return_trip"):
		return
	if trip_anchor == null or trip_anchor == t or not is_instance_valid(trip_anchor):
		trip_anchor = t
		trip_others.clear()
		return
	if trip_others.has(t):
		return
	trip_others.append(t)
	if trip_others.size() >= 2:
		trip_anchor.cooldown = 0.0
		trip_anchor.ready_pop = 0.5
		fx.text(trip_anchor.position + Vector2(0, -20), "RETURN TRIP!", Color("8cf06b"), 9, 1.2)
		fx.ring(trip_anchor.position, 4.0, 34.0, 0.5, Color("8cf06b"))
		Sfx.play("relay")
		stats["relays"] = int(stats["relays"]) + 1
		trip_anchor = null
		trip_others.clear()


func _volley_aim(t: Tower, reach: float, half_fan: float) -> Vector2:
	# aim where the fan hits the most foes; marked foes count triple so Bell -> Ballista combos land
	var dir: Vector2 = Vector2.ZERO
	var best_score: float = 0.0
	for c: Enemy in enemies:
		if c.dead or c.position.distance_to(t.position) > reach:
			continue
		var cdir: Vector2 = (c.position - t.position).normalized()
		var score: float = 0.0
		for e: Enemy in enemies:
			if e.dead or e.position.distance_to(t.position) > reach:
				continue
			var edir: Vector2 = (e.position - t.position).normalized()
			if absf(cdir.angle_to(edir)) <= half_fan:
				score += 3.0 if e.is_marked() else 1.0
		if score > best_score:
			best_score = score
			dir = cdir
	if dir == Vector2.ZERO:
		dir = _lane_direction(t.position)
	return dir


func _special_ballista(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var reach: float = t.attack_range() * 1.4
	var half_fan: float = deg_to_rad(float(d["volley_spread_deg"])) * (int(d["volley_count"]) - 1) * 0.5 + 0.08
	if t.lvl(1) >= 3:
		# Hawkeye tier 3: a single harpoon that crosses the map and drags lane foes back
		var hdir: Vector2 = _volley_aim(t, 900.0, 0.12)
		t.aim = hdir
		t.snap_aim()
		var hits: Array[int] = []
		var hb: Bolt = new_bolt()
		hb.setup(self, t, t.position + hdir * 8.0, hdir, t.tv(1, 3, "harpoon_speed"), t.tv(1, 3, "harpoon_damage") * power, true, 900.0, hits)
		hb.harpoon_pull = t.tv(1, 3, "harpoon_pull")
		hb.vis = t.position + t.muzzle() - hb.position
		hb.pierce_left = 999
		Sfx.play("special_ballista", 0.7)
		return
	p36.crossfire(t, power)   # 0.36 Crossfire
	var dir: Vector2 = _volley_aim(t, reach, half_fan)
	t.aim = dir
	t.snap_aim()
	var waves: int = 1
	var gap: float = 0.0
	if t.lvl(0) >= 3:
		waves = int(t.tv(0, 3, "volley_waves"))
		gap = t.tv(0, 3, "volley_wave_gap")
	_volley(t, dir, power)
	for w in range(1, waves):
		later(gap * w, func() -> void:
			if is_instance_valid(t) and state == State.WAVE:
				_volley(t, _volley_aim(t, reach, half_fan), power))
	Sfx.play("special_ballista")


func _volley(t: Tower, dir: Vector2, power: float) -> void:
	var d: Dictionary = t.def
	var n: int = int(d["volley_count"])
	var spread: float = deg_to_rad(float(d["volley_spread_deg"]))
	var volley_hits: Array[int] = []
	for i in n:
		var a: float = (i - (n - 1) * 0.5) * spread
		var b: Bolt = new_bolt()
		b.setup(self, t, t.position + dir * 8.0, dir.rotated(a), float(d["volley_speed"]), float(d["volley_damage"]) * power, true, 520.0, volley_hits)
		b.vis = t.position + t.muzzle() - b.position
		if t.lvl(1) >= 2:
			b.bleed_dps = t.tv(1, 2, "bleed_dps")
			b.bleed_time = t.tv(1, 2, "bleed_time")


func _special_bell(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var radius: float = float(d["mark_radius"]) * (1.0 + 0.25 * (power - 1.0))
	var mark_time: float = float(d["mark_time"])
	if has_upgrade("long_echo"):
		radius *= aug.v("long_echo", "radius_mult")
		mark_time *= aug.v("long_echo", "time_mult")
	var base_mult: float = t.tv(0, 3, "mark_mult") if t.lvl(0) >= 3 else float(d["mark_mult"])
	var mult: float = 1.0 + (base_mult - 1.0) * power
	var marked: int = 0
	for e: Enemy in enemies:
		if e.dead or e.position.distance_to(t.position) > radius:
			continue
		e.mark_t = mark_time
		e.mark_mult = mult
		apply_bell_slow(e, float(d["mark_slow"]), float(d["mark_slow_time"]))
		if t.lvl(0) >= 3:
			e.stun(t.tv(0, 3, "stun"))
		marked += 1
	kit.bell_echo(radius, mark_time, mult, d)
	p36.requiem(t, power, radius)   # 0.36 Requiem: strikes after the fresh marks
	fx.ring(t.position, 10.0, radius, 0.6, Color("ff4fd8"), 3.0)
	fx.ring(t.position, 6.0, radius * 0.7, 0.45, Color("f4d24a"), 2.0)
	fx.text(t.position + Vector2(0, -18), "MARKED x%d" % marked if marked > 0 else "no targets", Color("ff4fd8"), 8, 1.0)
	if t.lvl(1) >= 3:
		# Ward tier 3 (Sanctuary): ready the nearest other tower and mend the core
		var near: Tower = null
		var nd: float = INF
		for o: Tower in towers:
			if o != t and o.position.distance_to(t.position) < nd:
				nd = o.position.distance_to(t.position)
				near = o
		if near != null and not near.is_ready():
			near.cooldown = 0.0
			near.ready_pop = 0.5
			fx.lightning([t.position + Vector2(0, -10), near.position + Vector2(0, -10)] as Array[Vector2], Color("a0f0a0"), 0.4)
			fx.text(near.position + Vector2(0, -20), "SANCTUARY", Color("a0f0a0"), 8, 1.0)
		if has_upgrade("vigil") and near != null:
			# 0.20 Vigil: Sanctuary also readies the next nearest tower
			var near2: Tower = null
			var nd2: float = INF
			for o2: Tower in towers:
				if o2 != t and o2 != near and o2.position.distance_to(t.position) < nd2:
					nd2 = o2.position.distance_to(t.position)
					near2 = o2
			if near2 != null and not near2.is_ready():
				near2.cooldown = 0.0
				near2.ready_pop = 0.5
				fx.lightning([t.position + Vector2(0, -10), near2.position + Vector2(0, -10)] as Array[Vector2], Color("a0f0a0"), 0.4)
				fx.text(near2.position + Vector2(0, -20), "VIGIL", Color("a0f0a0"), 8, 1.0)
		core_hp = minf(core_max(), core_hp + t.tv(1, 3, "heal"))
	if has_upgrade("vigil"):
		core_hp = minf(core_max(), core_hp + aug.v("vigil", "heal"))
		fx.text(Balance.CORE_POS + Vector2(0, -30), "+%d" % int(aug.v("vigil", "heal")), Color("a0f0a0"), 8, 0.9)
	Sfx.play("special_bell")


## Lane Bombardment: near-instant shells on the biggest enemy groups anywhere on the map.
func _special_bombard(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var aoe: float = float(d["bombard_aoe"]) * (1.0 + 0.2 * (power - 1.0))
	var flyers: bool = mortar_flyers(t)
	p36.bunker_buster(t, power)   # 0.36 Bunker Buster
	if has_upgrade("danger_close"):
		_danger_close(t, power, aoe, flyers)
	# 0.13 Warden: Siege Order shells every spotted foe; spotted foes are bombarded first
	var spotted: Array[Enemy] = kit.spotted()
	if kit.siege_order(t):
		if spotted.is_empty():
			fx.text(t.position + Vector2(0, -30), "SIEGE ORDER (nothing spotted)", Color("a8c8f0"), 7, 1.0)
		else:
			for e: Enemy in spotted:
				if e.is_flying() and not flyers:
					continue
				var ss: Shell = new_shell()
				ss.setup(self, t, t.position, e.position, float(d["bombard_fall"]), float(d["bombard_damage"]) * power, aoe * 0.8, true)
				ss.drop = true
				e.stun(kit.n("siege_stun"))
			fx.text(t.position + Vector2(0, -30), "SIEGE ORDER x%d" % spotted.size(), Color("a8c8f0"), 9, 1.2)
			banner("SIEGE ORDER", 1.0)
			Sfx.play("special_mortar", 0.7)
			add_shake(4.0)
			return
	if t.lvl(0) >= 3:
		_carpet_bomb(t, power, aoe)
		return
	var centers: Array[Vector2] = []
	for e: Enemy in spotted:
		if centers.size() >= int(d["bombard_shells"]) or (e.is_flying() and not flyers):
			continue
		var far: bool = true
		for c0: Vector2 in centers:
			if c0.distance_to(e.position) < aoe:
				far = false
		if far:
			centers.append(e.position + (e.vel * 0.2 if not e.at_core else Vector2.ZERO))
	if centers.size() < int(d["bombard_shells"]):
		for c1: Vector2 in bombard_targets(int(d["bombard_shells"]), float(d["bombard_aoe"]), flyers):
			if centers.size() >= int(d["bombard_shells"]):
				break
			var far1: bool = true
			for c0: Vector2 in centers:
				if c0.distance_to(c1) < aoe:
					far1 = false
			if far1:
				centers.append(c1)
	if centers.is_empty():
		fx.text(t.position + Vector2(0, -18), "no targets", Color("e8665a"), 8, 1.0)
	for c: Vector2 in centers:
		var s: Shell = new_shell()
		s.setup(self, t, t.position, c, float(d["bombard_fall"]), float(d["bombard_damage"]) * power, aoe, true)
		s.drop = true
	fx.ring(t.position, 8.0, 40.0, 0.3, Color("e8665a"), 2.0)
	Sfx.play("special_mortar")


## Danger Close: extra bombardment shells on the foes nearest the runner.
func _danger_close(t: Tower, power: float, aoe: float, flyers: bool) -> void:
	var d: Dictionary = t.def
	var cands: Array[Enemy] = []
	for e: Enemy in enemies:
		if not e.dead and (flyers or not e.is_flying()):
			cands.append(e)
	var pp3: Vector2 = zone_probe()
	cands.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_to(pp3) < b.position.distance_to(pp3))
	var placed: Array[Vector2] = []
	for e: Enemy in cands:
		if placed.size() >= int(aug.v("danger_close", "shells")):
			break
		var far: bool = true
		for p: Vector2 in placed:
			if p.distance_to(e.position) < aoe * 0.8:
				far = false
		if not far:
			continue
		placed.append(e.position)
		var s: Shell = new_shell()
		s.setup(self, t, t.position, e.position, float(d["bombard_fall"]) * 0.8, float(d["bombard_damage"]) * power, aoe, true)
		s.drop = true
	if not placed.is_empty():
		fx.text(player.position + Vector2(0, -18), "DANGER CLOSE", Color("ff9a5a"), 7, 0.8)


## Barrage tier 3: a line of shells walking up the lane with the most ground foes.
func _carpet_bomb(t: Tower, power: float, aoe: float) -> void:
	var d: Dictionary = t.def
	var counts: Array[int] = []
	var lead: Array[float] = []
	counts.resize(maxi(2, Balance.LANES.size()))
	lead.resize(maxi(2, Balance.LANES.size()))
	for e: Enemy in enemies:
		if e.dead or not e.on_lane() or e.lane >= counts.size():
			continue
		counts[e.lane] += 1
		lead[e.lane] = maxf(lead[e.lane], e.progress)
	var li: int = 0
	for i in counts.size():
		if counts[i] > counts[li]:
			li = i   # 0.40: any number of lanes (Last Stand has 64); ties keep the lower lane like before
	var n: int = int(t.tv(0, 3, "carpet_shells"))
	var spacing: float = t.tv(0, 3, "carpet_spacing")
	var start: float = lead[li] + spacing
	if counts[li] == 0:
		start = lane_length(li) * 0.6
	for i in n:
		var p: Vector2 = lane_point(li, start - i * spacing)[0]
		var s: Shell = new_shell()
		s.setup(self, t, t.position, p, float(d["bombard_fall"]) + i * t.tv(0, 3, "carpet_gap"), float(d["bombard_damage"]) * power, aoe * 0.8, true)
		s.drop = true
	fx.text(t.position + Vector2(0, -18), "CARPET!", Color("ff9a5a"), 8, 1.0)
	Sfx.play("special_mortar", 0.8)


## Greedy pick of the densest enemy clusters, at least one blast radius apart.
func bombard_targets(count: int, aoe: float, flyers: bool = false) -> Array[Vector2]:
	var scored: Array[Array] = []
	var positions: PackedVector2Array = PackedVector2Array()
	var by_axis: Array[int] = []
	var low: Vector2 = Vector2.INF
	var high: Vector2 = -Vector2.INF
	for e: Enemy in enemies:
		if e.dead or (e.is_flying() and not flyers):
			continue
		by_axis.append(positions.size())
		positions.append(e.position)
		low = low.min(e.position)
		high = high.max(e.position)
		scored.append([0, e])

	# Score each nearby pair once. Sweep the wider axis to skip distant groups.
	# Keep the scored rows in enemy order so the existing sort resolves ties as before.
	var span: Vector2 = high - low
	var axis: int = 0 if span.x >= span.y else 1
	by_axis.sort_custom(func(a: int, b: int) -> bool: return positions[a][axis] < positions[b][axis])
	var scores: PackedInt32Array = PackedInt32Array()
	scores.resize(positions.size())
	scores.fill(int(aoe >= 0.0))  # Each eligible enemy counts itself.
	var broad_reach: float = aoe + EnemyGrid.EDGE_PADDING
	for i: int in by_axis.size():
		var a: int = by_axis[i]
		var point: Vector2 = positions[a]
		for j: int in range(i + 1, by_axis.size()):
			var b: int = by_axis[j]
			var other: Vector2 = positions[b]
			if other[axis] - point[axis] > broad_reach:
				break
			if point.distance_to(other) <= aoe:
				scores[a] += 1
				scores[b] += 1
	for i: int in scores.size():
		scored[i][0] = scores[i]
	scored.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var picked: Array[Vector2] = []
	for entry: Array in scored:
		if picked.size() >= count:
			break
		var e: Enemy = entry[1]
		var aim: Vector2 = e.position + (e.vel * 0.2 if not e.at_core else Vector2.ZERO)
		var far: bool = true
		for p: Vector2 in picked:
			if p.distance_to(aim) < aoe:
				far = false
				break
		if far:
			picked.append(aim)
	return picked


func _special_coil(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var start_range: float = float(d["chain_start_range"])
	var jumps: int = int(d["chain_jumps"]) + int((power - 1.0) * 3.0)
	if has_upgrade("battery_pack"):
		var extra_j: int = int(floor(t.ready_wait * aug.v("battery_pack", "per_second")))
		if extra_j > 0:
			jumps += extra_j
			fx.text(t.position + Vector2(0, -36), "BATTERY +%d" % extra_j, Color("5ad2ff"), 7, 1.0)
	if t.lvl(1) >= 1:
		start_range *= t.tv(1, 1, "start_range_mult")
		jumps += int(t.tv(1, 1, "jumps_add"))
	jumps += kit.coil_extra_jumps()
	p36.thunderhead(t, power)   # 0.36 Thunderhead
	var dmg: float = float(d["chain_damage"]) * power
	var origin: Vector2 = kit.special_origin()
	var first: Enemy = _nearest_enemy(origin, start_range, false)
	var pts: Array[Vector2] = [t.position + t.muzzle(), origin]
	if t.lvl(0) >= 3:
		cloak_t = t.tv(0, 3, "cloak_time") + (aug.v("faraday_suit", "time") if has_upgrade("faraday_suit") else 0.0)
		cloak_tick = 0.0
		cloak_tower = t
	if t.lvl(1) >= 2:
		# Capacitor tier 2 (Ground Rod): every other tower fires a basic attack at once
		for o: Tower in towers:
			if o != t:
				fx.lightning([t.position + t.muzzle(), o.position + o.muzzle()] as Array[Vector2], Color("ffe066"), 0.25)
				if tower_basic_attack(o):
					o.fired()
	if first == null:
		fx.ring(origin, 6.0, start_range, 0.4, Color("5ad2ff"), 1.0)
		fx.lightning(pts, Color("5ad2ff"))
		fx.text(origin + Vector2(0, -14), "no targets", Color("5ad2ff"), 7)
		Sfx.play("zap", 0.7)
		return
	var hit: Array[Enemy] = _chain_from(first, jumps, float(d["chain_range"]))
	if has_upgrade("lightning_rod"):
		var rod: Array = _rod_chain(t, first, jumps, float(d["chain_range"]))
		hit = rod[0]
		dmg *= float(rod[1])
	for e: Enemy in hit:
		pts.append(e.body())
		fx.spark(e.body(), Color("9ff0ff"), 8, 70.0)
	for e: Enemy in hit:
		damage_enemy(e, dmg, true, e.position, "tower", t)
	fx.lightning(pts, Color("5ad2ff"), 0.35)
	Sfx.play("special_coil")


func _chain_from(first: Enemy, jumps: int, chain_range: float) -> Array[Enemy]:
	var hit: Array[Enemy] = []
	var cur: Enemy = first
	while cur != null and hit.size() < jumps:
		hit.append(cur)
		var nxt: Enemy = null
		var best: float = chain_range
		for e: Enemy in enemies:
			if e.dead or e.is_phased() or hit.has(e):
				continue
			var dist: float = e.position.distance_to(cur.position)
			if dist <= best:
				best = dist
				nxt = e
		cur = nxt
	return hit


# ================================================================ basic attacks
func tower_basic_attack(t: Tower) -> bool:
	var d: Dictionary = t.def
	var dmg_mult: float = basic_damage_mult(t)
	match t.kind:
		"ballista":
			var rng_px: float = t.attack_range()
			var target: Enemy = ballista_target(t, rng_px)
			t.last_pick = target
			if target == null:
				return false
			var dir: Vector2 = (target.position + target.vel * 0.15 - t.position).normalized()
			t.aim = dir
			t.snap_aim()
			var muzzle: Vector2 = t.position + t.muzzle()
			var dmg: float = (float(d["damage"]) + (t.tv(0, 1, "damage_add") if t.lvl(0) >= 1 else 0.0)) * dmg_mult
			var shots: Array[float] = [0.0]
			if t.lvl(0) >= 2:
				var sp: float = deg_to_rad(t.tv(0, 2, "twin_spread_deg")) * 0.5
				shots = [-sp, sp]
			for si in shots.size():
				var a: float = shots[si]
				# 0.25: Twin Rack's second bolt hits for twin_mult of a normal bolt
				var bd2: float = dmg * (t.tv(0, 2, "twin_mult") if si > 0 else 1.0)
				var b: Bolt = new_bolt()
				b.setup(self, t, t.position + dir * 6.0, dir.rotated(a), float(d["bolt_speed"]), bd2, false, rng_px + 20.0)
				b.vis = muzzle - b.position
				if t.lvl(0) >= 1:
					b.pierce_left = int(t.tv(0, 1, "pierce"))
				if t.lvl(1) >= 2:
					b.bleed_dps = t.tv(1, 2, "bleed_dps")
					b.bleed_time = t.tv(1, 2, "bleed_time")
			if has_upgrade("hail_of_bolts"):
				# a second bolt at another foe in range
				var t2: Enemy = null
				var bd: float = rng_px
				for o: Enemy in enemies:
					if o == target or o.dead or o.is_phased():
						continue
					var od: float = o.position.distance_to(t.position)
					if od <= bd:
						bd = od
						t2 = o
				if t2 != null:
					var dir2: Vector2 = (t2.position + t2.vel * 0.15 - t.position).normalized()
					var b2: Bolt = new_bolt()
					b2.setup(self, t, t.position + dir2 * 6.0, dir2, float(d["bolt_speed"]), dmg, false, rng_px + 20.0)
					b2.vis = muzzle - b2.position
					if t.lvl(0) >= 1:
						b2.pierce_left = int(t.tv(0, 1, "pierce"))
			if not Sfx.has_sound("shot_ballista"):   # 0.44: Last Stand plays shot_<kind> from Tower
				Sfx.play("shoot", randf_range(0.95, 1.05), 0.06)
			return true
		"bell":
			var any: bool = false
			for e: Enemy in enemies:
				if not e.dead and not e.is_phased() and e.position.distance_to(t.position) <= bell_radius(t):
					apply_bell_slow(e, bell_slow(), float(d["slow_time"]))
					if t.lvl(0) >= 1 and (e.mark_t <= 0.0 or e.mark_mult <= t.tv(0, 1, "pulse_mark_mult")):
						e.mark_t = maxf(e.mark_t, t.tv(0, 1, "pulse_mark_time"))
						e.mark_mult = t.tv(0, 1, "pulse_mark_mult")
					if t.lvl(1) >= 2:
						e.armor_break_t = t.tv(1, 2, "shatter_time")
					if e.role == "phaser" and has_upgrade("afterglow"):
						e.glow_t = aug.v("afterglow", "time")
					p36.bell_pulse(t, e)   # 0.36 Knell
					if stand_on() and not t.turret:
						tf.bell_pulse(t, e)   # 0.43: pulses hurt and toll
					any = true
			if any:
				fx.ring(t.position, 6.0, bell_radius(t), 0.5, Color("f4d24a", 0.7), 1.0)
				if t.lvl(1) >= 2:
					fx.ring(t.position, 4.0, bell_radius(t) * 0.8, 0.4, Color("a0f0a0", 0.6), 1.0)
				if not Sfx.has_sound("shot_bell"):   # 0.44: Last Stand plays shot_<kind> from Tower
					Sfx.play("pulse", 1.0, 0.2)
			return any
		"mortar":
			if stand_on() and not t.turret and tf.mortar_stomp(t):
				return true   # 0.43: a foe at its feet gets a short shell
			var best: Enemy = mortar_target(t)
			t.last_pick = best
			if best == null:
				return false
			var lead: Vector2 = best.vel * float(d["flight"]) * 0.8 if not best.at_core else Vector2.ZERO
			var s: Shell = new_shell()
			var aoe_b: float = float(d["aoe"]) * (aug.v("big_payload", "aoe_mult") if has_upgrade("big_payload") else 1.0) * p36.shell_aoe_mult(t)
			s.setup(self, t, t.position + t.muzzle(), best.position + lead, float(d["flight"]), float(d["damage"]) * dmg_mult, aoe_b, false)
			if not Sfx.has_sound("shot_mortar"):   # 0.44: Last Stand plays shot_<kind> from Tower
				Sfx.play("lob", 1.0, 0.1)
			return true
		"cds":
			return _cds_throw(t)
		"coil":
			var target2: Enemy = mode_target(t, float(d["range"]) * range_mult(t))   # 0.37: target mode (was nearest)
			t.last_pick = target2
			if target2 == null:
				return false
			var cdmg: float = float(d["damage"]) * dmg_mult
			var hits: Array[Enemy] = [target2]
			var jumps: int = 1
			if t.lvl(0) >= 1:
				jumps += int(t.tv(0, 1, "fork"))
			if has_upgrade("arc_lattice"):
				jumps += int(aug.v("arc_lattice", "jumps"))
			t.shock_count += 1
			if t.lvl(0) >= 2 and t.shock_count % int(t.tv(0, 2, "overload_every")) == 0:
				jumps = int(t.tv(0, 2, "overload_jumps"))
				fx.text(target2.position + Vector2(0, -16), "OVERLOAD", Color("9ff0ff"), 7, 0.7)
			if jumps > 1:
				hits = _chain_from(target2, jumps, float(Balance.TOWERS["coil"]["chain_range"]))
			if has_upgrade("lightning_rod"):
				var rod: Array = _rod_chain(t, target2, jumps, float(Balance.TOWERS["coil"]["chain_range"]))
				hits = rod[0]
				cdmg *= float(rod[1])
			var pts: Array[Vector2] = [t.position + t.muzzle()]
			for e: Enemy in hits:
				pts.append(e.body())
				fx.spark(e.body(), Color("9ff0ff"), 6, 55.0)
				fx.ring(e.body(), 1.0, 7.0, 0.18, Color("c8f4ff"), 1.0)
			for e: Enemy in hits:
				damage_enemy(e, cdmg, false, e.position, "tower", t)
				if has_upgrade("grounded") and not e.dead:
					e.stun(aug.v("grounded", "stun_flyer") if e.is_flying() else aug.v("grounded", "stun"))
			fx.lightning(pts, Color("5ad2ff"), 0.12)
			kit.rod_arc(t, cdmg)
			if not Sfx.has_sound("shot_coil"):   # 0.44: Last Stand plays shot_<kind> from Tower
				Sfx.play("zap", randf_range(0.9, 1.2), 0.08)
			return true
		"prism":
			return _prism_tick(t, dmg_mult)
		"spore":
			return _spore_attack(t)
		"winch":
			return _winch_attack(t)
	return false


## 0.16: which foe a tower's head follows between shots (looks only; same picks as its attack).
func track_target(t: Tower) -> Enemy:
	if t.target_mode == "group" and t.kind in ["ballista", "mortar", "coil"]:
		# 0.37: Grouped picks cost a foe-by-foe count, too much every frame: follow the last pick instead
		var lp: Enemy = t.last_pick
		if lp != null and is_instance_valid(lp) and not lp.dead and not lp.is_phased() and lp.position.distance_to(t.position) <= t.attack_range() * 1.2:
			return lp
		return _nearest_enemy(t.position, t.attack_range(), false, false)
	match t.kind:
		"ballista":
			return ballista_target(t, t.attack_range())
		"mortar":
			return mortar_target(t)
		"coil":
			return mode_target(t, float(t.def["range"]) * range_mult(t))
	return null


## 0.37: the Ballista's pick: painted foes first (0.36 Tracer Run), flyers first with Hawkeye, then its target mode.
## "First" keeps the pre-0.37 order (furthest lane foe, else the nearest foe off the lane).
func ballista_target(t: Tower, r: float) -> Enemy:
	if t.turret and stand.turret_pick(t, r) != null:
		return stand.turret_pick(t, r)   # 0.39: Chuddy's bolts go where the lens is
	if stand_on():
		var bt: Enemy = tf.biter(t, r)   # 0.43 point blank
		if bt != null:
			return bt
	var e: Enemy = p36.painted_target(t, r)
	if e == null and t.lvl(1) >= 1:
		e = _nearest_enemy(t.position, r, false, true) if t.target_mode == "first" else mode_target(t, r, 0.0, true, true)
	if e != null:
		return e
	if t.target_mode == "first":
		e = _furthest_lane_enemy(t.position, r)
		if e == null:
			e = _nearest_enemy(t.position, r, false)
		return e
	return mode_target(t, r)


## 0.37: the Mortar's pick. "Grouped" is the pre-0.37 pick (most foes in one blast, lane groups preferred).
func mortar_target(t: Tower) -> Enemy:
	var d: Dictionary = t.def
	var flyers: bool = mortar_flyers(t)
	var r: float = float(d["range"]) * range_mult(t)
	if t.target_mode != "group":
		return mode_target(t, r, float(d["min_range"]), flyers)
	var best: Enemy = null
	var best_n: int = 0
	for e: Enemy in enemies:
		if e.dead or e.is_phased() or (e.is_flying() and not flyers):
			continue
		var dist: float = e.position.distance_to(t.position)
		if dist > r or dist < float(d["min_range"]):
			continue
		var n: int = 0
		for o: Enemy in enemies:
			if not o.dead and (flyers or not o.is_flying()) and o.position.distance_to(e.position) <= float(d["aoe"]):
				n += 1
		if e.on_lane():
			n += 1   # prefer lane groups: they stand still long enough to be hit
		if n > best_n:
			best_n = n
			best = e
	return best


## 0.25: the READY zone nearest the runner (not jammed, not the one the runner stands in); null if none.
func next_ready_tower() -> Tower:
	var best: Tower = null
	var bd: float = INF
	for t: Tower in towers:
		if not t.is_ready() or t.jam_t > 0.0 or t.player_inside or t.flooded:
			continue
		var d: float = t.position.distance_squared_to(player.position)
		if d < bd:
			bd = d
			best = t
	return best


## 0.37: how far along a foe is for "First": lane progress; flyers and chasers count by how close they are to
## the core; a foe at the core comes first of all.
func first_score(e: Enemy) -> float:
	if stand_on():
		return 2000.0 - e.position.distance_to(Balance.CORE_POS) + (10000.0 if e.at_core else 0.0)   # 0.39: nearest the keep
	var prog: float = e.progress if e.on_lane() else 2000.0 - e.position.distance_to(Balance.CORE_POS)
	return prog + (10000.0 if e.at_core else 0.0)


## 0.37: the foe tower t picks in its target mode (t.target_mode) among foes between min_r and r from it.
## flyers: may pick flyers; flyers_only: only flyers; group_r: how close others must stand to count for "Grouped"
## (0 = Balance.TARGETING.group_radius); skip: a foe to leave out; free_line: Kite Winch (no foe another line holds).
func mode_target(t: Tower, r: float, min_r: float = 0.0, flyers: bool = true, flyers_only: bool = false, group_r: float = 0.0, skip: Enemy = null, free_line: bool = false) -> Enemy:
	var mode: String = t.target_mode
	if stand_on() and skip == null and not flyers_only and not free_line and t.kind != "prism":
		var bt: Enemy = tf.biter(t, r, min_r)   # 0.43 point blank: a tower turns on the foe biting it
		if bt != null and (flyers or not bt.is_flying()):
			return bt
	if group_r <= 0.0:
		group_r = float(Balance.TARGETING.get("group_radius", 28.0))
	var best: Enemy = null
	var bs: float = -INF
	for e: Enemy in enemies:
		if e.dead or e.is_phased() or e == skip:
			continue
		var fly: bool = e.is_flying()
		if (fly and not flyers) or (flyers_only and not fly):
			continue
		if free_line and (t.tethers.has(e) or (e.tether_by != null and is_instance_valid(e.tether_by) and e.tether_by != t)):
			continue
		var dd: float = e.position.distance_to(t.position)
		if dd > r or dd < min_r:
			continue
		var score: float
		match mode:
			"strong":
				score = e.hp * 1000.0 + first_score(e) * 0.001
			"group":
				var n: int = 0
				for o: Enemy in enemies:
					if not o.dead and not o.is_phased() and (flyers or not o.is_flying()) and o.position.distance_to(e.position) <= group_r:
						n += 1
				score = float(n) * 100000.0 + first_score(e)
			_:
				score = first_score(e)
		if score > bs:
			bs = score
			best = e
	return best


func _nearest_enemy(p: Vector2, max_range: float, lane_only: bool, flyers_only: bool = false) -> Enemy:
	var best: Enemy = null
	var bd: float = max_range
	for e: Enemy in enemies:
		if e.dead or e.is_phased() or (lane_only and not e.on_lane()) or (flyers_only and not e.is_flying()):
			continue
		var dist: float = e.position.distance_to(p)
		if dist <= bd:
			bd = dist
			best = e
	return best


func _furthest_lane_enemy(p: Vector2, max_range: float) -> Enemy:
	var best: Enemy = null
	var bp: float = -1.0
	for e: Enemy in enemies:
		if e.dead or not e.on_lane():
			continue
		if e.position.distance_to(p) > max_range:
			continue
		var prog: float = e.progress + (10000.0 if e.at_core else 0.0)
		if prog > bp:
			bp = prog
			best = e
	return best


## 0.34: distance from p to the nearest lane.
func lane_distance(p: Vector2) -> float:
	var bd: float = INF
	for lane: Array in Balance.LANES:
		for i in lane.size() - 1:
			bd = minf(bd, p.distance_to(Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1])))
	return bd


func _lane_direction(p: Vector2) -> Vector2:
	# aim at the nearest lane point upstream so an idle volley still "fires down the lane"
	var best: Vector2 = Balance.CORE_POS
	var bd: float = INF
	for lane: Array in Balance.LANES:
		for i in lane.size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1])
			var dist: float = p.distance_to(q)
			if dist < bd:
				bd = dist
				best = (lane[i] as Vector2).lerp(q, 0.5)
	var dir: Vector2 = best - p
	return dir.normalized() if dir.length() > 1.0 else Vector2.LEFT


# ================================================================ damage
## credit (0.19): the damage-breakdown row this hit counts for: "tower:<kind>", "aug:<id>",
## "runner" or "other". Left empty it is worked out from tw / source (a tower's own hits).
func damage_enemy(e: Enemy, amount: float, special: bool, at: Vector2, source: String = "tower", tw: Tower = null, flags: int = 0, credit: String = "") -> float:
	if e.dead or e.is_phased():
		return 0.0   # 0.12: a faded Glimmer cannot be hit
	var dmg: float = amount
	var cashed: bool = false
	var was_marked: bool = e.mark_t > 0.0
	if special and e.mark_t > 0.0:
		dmg *= e.mark_mult
		e.mark_t = 0.0
		cashed = true
		stats["marks_cashed"] = int(stats["marks_cashed"]) + 1
		Sfx.play("mark_pop", randf_range(0.95, 1.1), 0.05)
	if special and e.is_chaser() and has_upgrade("hot_pursuit"):
		dmg *= aug.v("hot_pursuit", "mult")
		e.stun(aug.v("hot_pursuit", "stun"))
	if source == "tower" and e.is_flying() and has_upgrade("skyhook"):
		dmg *= aug.v("skyhook", "mult")
	if (e.elite or e.is_boss() or e.kind == "heavy") and has_upgrade("giant_slayer"):
		dmg *= aug.v("giant_slayer", "mult")
	if source == "tower":
		dmg *= aug.set_value("wager", "tower_damage_mult", 1.0)
		if has_upgrade("hoarder"):
			dmg *= hoarder_mult()
		if e.held_t > 0.0:
			dmg *= e.held_mult   # 0.17 C.D.S. Snag Line / Gallows Net
		if tw != null and is_instance_valid(tw) and tw.kind == "mortar" and has_upgrade("heavy_charge"):
			dmg *= aug.v("heavy_charge", "mult")
		dmg *= kit.spotted_mult(e, tw)
		dmg *= meme_tower_mult(e, tw)
		if has_upgrade("glass_engine"):
			dmg *= aug.v("glass_engine", "mult")
		dmg *= aug_tower_mult(e, tw)
		dmg *= a34.tower_mult(e, tw)
		dmg *= p36.tower_mult(e, tw)   # 0.36 third paths
		dmg *= float(Balance.ECONOMY.get("tower_damage_mult", 1.0))   # 0.36 (jan): all towers +20%
	if e.grounded_t > 0.0:
		dmg *= e.grounded_mult   # 0.28 Kite Winch Reel In
	if e.pickings > 0 and source == "tower" and not (flags & DMG_QUIET):
		e.pickings -= 1          # 0.32 Latch Easy Pickings: doubled hit(s) after a cage (Open House: 2)
		var pm: float = kit.n("next_tower_hit_mult", 2.0)
		dmg *= pm
		fx.text(e.position + Vector2(0, -20), "x%s" % str(snappedf(pm, 0.1)).trim_suffix(".0"), Color("ffd27a"), 7, 0.5)
	if source == "tower" and has_upgrade("kite_fight") and e.tether_by != null and is_instance_valid(e.tether_by):
		dmg *= aug.v("kite_fight", "mult")
	if stand_on() and source == "tower" and tw != null and is_instance_valid(tw):
		dmg *= tf.hit_mult(e, tw, special)   # 0.43: clock, point blank, toll, Keen
	if stand_on() and e.def.has("ls_rule"):
		dmg = stand.ember.on_hit(e, dmg, special, source, tw, flags)   # 0.42 Emberbrook foe rules
		if dmg <= 0.0:
			return 0.0
	var armor: float = 0.0 if (flags & DMG_PIERCE_ARMOR) or (source == "tower" and p36.pierces(tw)) else e.armor()
	var raw: float = dmg
	dmg = maxf(1.0, dmg - armor)
	if e.elite and (special or (flags & DMG_FROM_SPECIAL) != 0):
		dmg *= float(e.crown.get("special_mult", 1.0))
	var row: String = credit_for(tw, source, credit)
	if e.elite and counter_tower != "" and row == "tower:" + counter_tower:
		dmg *= float(Balance.COUNTER_CROWN["damage_mult"])
	var dealt: float = minf(dmg, e.hp)
	e.hp -= dmg
	var key: String = "player_damage" if source == "player" else "tower_damage"
	stats[key] = float(stats[key]) + dealt
	credit_damage(row, dealt)
	if tw != null and is_instance_valid(tw):
		tw.log_damage(dealt, run_time)
		a34.after_hit(e, dealt, tw)
		p36.after_hit(e, tw, special, flags)
	elif source == "player":
		aug.log_damage(dealt, run_time)
	if not (flags & DMG_QUIET):
		e.flash_t = 0.06 if special else 0.04
		# 0.15: numbers take the tower's colour (lightened to read on stone) and outline in Fx
		var col: Color = Color.WHITE
		if tw != null and is_instance_valid(tw):
			col = tw.color().lerp(Color.WHITE, 0.45)
		var size: int = 7
		if special:
			col = Color("ffd84a") if tw == null or not is_instance_valid(tw) else tw.color().lerp(Color("ffe680"), 0.5)
			size = 9
		if cashed:
			col = Color("ff4fd8")
			size = 11
		if source == "player":
			col = Color("9ff0ff")
		elif source == "cursor":
			col = stand.color().lerp(Color.WHITE, 0.55)   # 0.39 Last Stand: lens hits in the runner's hue
		elif source == "core":
			col = Color("9fe8ff")   # 0.33b core reflect
		if armor > 0.0 and raw - dmg >= raw * 0.4:
			col = Color("8a90a8")   # armour soaked most of it: read as "use bursts here"
		if Settings.damage_numbers:
			fx.damage(e.uid, e.position + Vector2(0, -8), dmg, col, size, 0.6 if not special else 0.9)
		fx.spark(at, col if special else Color("fff1b8"), 6 if special else 3)
		if cashed:
			fx.ring(e.position, 3.0, 16.0, 0.3, Color("ff4fd8"), 2.0)
		if e.is_chaser():
			e.vel += (e.position - at).normalized() * (80.0 if special else 25.0)
		Sfx.play("hit", randf_range(0.85, 1.15), 0.04)
	if tw != null and is_instance_valid(tw) and tw.kind == "coil" and not e.dead:
		if has_upgrade("static_cling"):
			e.static_t = aug.v("static_cling", "time")
		if e.role == "phaser" and has_upgrade("afterglow"):
			e.glow_t = aug.v("afterglow", "time")
	# on-hit status from towers (basic hits only, so specials stay bursty)
	if not special and source == "tower" and has_upgrade("kindling") and not (flags & DMG_QUIET):
		e.burn_dps = aug.v("kindling", "dps")
		e.burn_t = aug.v("kindling", "time")
		e.burn_tower = tw
		e.burn_credit = "aug:kindling"
	if e.hp <= 0.0:
		_kill(e, special, was_marked, tw)
	else:
		e.check_shell()   # 0.28 Kilnback (a killing blow skips the crack)
		if stand_on() and source == "tower" and not (flags & DMG_QUIET):
			tf.after_hit(e, tw, special or (flags & DMG_FROM_SPECIAL) != 0)   # 0.43 stagger
	return dmg


# ================================================================ damage breakdown (0.19)
## The row a hit counts for. Every tower of a kind shares one row (basic hits, specials,
## bleed, fire and traps); augments that deal damage themselves pass "aug:<id>".
static func credit_for(tw: Tower, source: String, credit: String = "") -> String:
	if credit != "":
		return credit
	if tw != null and is_instance_valid(tw):
		return "runner" if tw.turret else "tower:" + tw.kind
	return "runner" if source == "player" else "other"


## The row of a tower that may be gone by the time its bolt, shell or burn lands.
static func tower_credit(tw: Tower) -> String:
	if tw != null and is_instance_valid(tw) and tw.turret:
		return "runner"
	return "tower:" + tw.kind if tw != null and is_instance_valid(tw) else ""


func credit_damage(row: String, dealt: float) -> void:
	if dealt <= 0.0:
		return
	if not stats.has("damage_by"):
		stats["damage_by"] = {}
	var d: Dictionary = stats["damage_by"]
	d[row] = float(d.get(row, 0.0)) + dealt
	if state == State.WAVE and row.begins_with("tower:"):
		wave_tower_damage[row] = float(wave_tower_damage.get(row, 0.0)) + dealt


## Most HP removed by a tower type this wave. Ties use the build bar order.
func leading_wave_tower() -> String:
	var kind: String = ""
	var best: float = 0.0
	for candidate: String in Balance.TOWER_ORDER:
		var damage: float = float(wave_tower_damage.get("tower:" + candidate, 0.0))
		if damage > best:
			kind = candidate
			best = damage
	return kind


## [{id, name, damage, share, color}] sorted by damage, biggest first.
func damage_rows() -> Array[Dictionary]:
	var d: Dictionary = stats.get("damage_by", {})
	var total: float = 0.0
	for k: String in d.keys():
		total += float(d[k])
	var out: Array[Dictionary] = []
	for k: String in d.keys():
		var v: float = float(d[k])
		if v <= 0.0:
			continue
		out.append({"id": k, "name": damage_row_name(k), "damage": v, "share": v / maxf(1.0, total), "color": damage_row_color(k)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["damage"]) > float(b["damage"]))
	return out


func damage_total() -> float:
	var total: float = 0.0
	var d: Dictionary = stats.get("damage_by", {})
	for k: String in d.keys():
		total += float(d[k])
	return total


static func damage_row_name(row: String) -> String:
	if row.begins_with("tower:"):
		var kind: String = row.substr(6)
		var td: Dictionary = Balance.TOWERS.get(kind, {})
		if td.has("row_name"):
			return String(td["row_name"])   # 0.29: plural for the breakdown when "+s" reads wrong
		var n: String = String(td.get("card_name", td.get("name", kind.capitalize())))
		return n + ("s" if not n.ends_with(".") and not n.ends_with("s") else "")
	if row.begins_with("aug:"):
		var id: String = row.substr(4)
		return String(Balance.AUGMENTS.get(id, {}).get("name", id.capitalize()))
	match row:
		"runner": return "Runner"
		"core": return "Core"
		"cursor": return "Lens"   # 0.39 Last Stand
	return "Other"


static func damage_row_color(row: String) -> Color:
	if row.begins_with("tower:"):
		var td: Dictionary = Balance.TOWERS.get(row.substr(6), {})
		if td.has("color"):
			return Color(td["color"]).lerp(Color.WHITE, 0.35)
		return Color("e8d8b0")
	if row.begins_with("aug:"):
		var a: Dictionary = Balance.AUGMENTS.get(row.substr(4), {})
		var tag: String = String(a.get("tag", ""))
		if Balance.SETS.has(tag):
			return Balance.SETS[tag]["color"]
		return Balance.RARITIES.get(String(a.get("rarity", "standard")), {}).get("color", Color("c8c8c8"))
	if row == "runner":
		return Color("9ff0ff")
	if row == "core":
		return Color("9fe8ff")
	if row == "cursor":
		return Color("ff9a7a")
	return Color("a8a8a8")


## Baseline kill value before payout scaling and effects that only apply on a kill.
static func enemy_gold_value(e: Enemy) -> float:
	var value: float = float(e.def.get("gold", 0))
	return value * float(Balance.ELITE["gold_mult"]) if e.elite else value


func rolled_kill_gold(value: float) -> int:
	var scaled: float = value * (Stand.num("kill_gold_mult", 1.0) if stand_on() else Balance.econ("kill_gold_mult"))
	return int(floor(scaled)) + (1 if rng.randf() < scaled - floor(scaled) else 0)


func _kill(e: Enemy, by_special: bool = false, was_marked: bool = false, tw: Tower = null) -> void:
	e.dead = true
	_spore_on_kill(e)
	stats["kills"] = int(stats["kills"]) + 1
	if stand_on():
		if e.def.has("ls_rule"):
			stand.ember.on_death(e)
		stand.gain_xp(e)   # 0.40 Last Stand: every kill fills the level bar
		tf.on_kill(e, tw)   # 0.43 veteran ranks, Hungry, Lucky
	var g: float = enemy_gold_value(e) * aug.set_value("salvage", "kill_gold_mult", 1.0)
	if e.elite and has_upgrade("bounty_board"):
		g *= aug.v("bounty_board", "mult")
	if has_upgrade("scrap_collector"):
		g += aug.v("scrap_collector", "per_elite") if e.elite else aug.v("scrap_collector", "per_kill")
	if was_marked and has_upgrade("toll_for_gold"):
		g += aug.v("toll_for_gold", "gold")
	if has_upgrade("cage_fee") and (e.held_t > 0.0 or e.trap_t > 0.0):
		g += aug.v("cage_fee", "gold") / maxf(0.01, Balance.econ("kill_gold_mult"))   # paid in full, like Based
		fx.text(e.position + Vector2(0, -18), "CAGE FEE", Color("ffd84a"), 7, 0.9)
	g += aug.set_value("greentext", "kill_gold_add", 0.0)
	if stand_on():
		g *= aug.set_value("hoard", "kill_gold_mult", 1.0)
		g += stand.aug_v("ls_scavenger", "per_kill", 0.0)
		if e.elite:
			g += stand.aug_v("ls_bounty_board", "per_elite", 0.0)
	if by_special and has_upgrade("midas_touch"):
		g *= aug.v("midas_touch", "mult")
	if by_special and tw != null and is_instance_valid(tw):
		tw.special_kills += 1
	if has_upgrade("based"):
		based_kills += 1
		if based_kills % int(aug.v("based", "every")) == 0:
			g += aug.v("based", "gold") / maxf(0.01, Balance.econ("kill_gold_mult"))
			fx.text(e.position + Vector2(0, -16), "BASED", Color("78cc4a"), 12, 1.2, 18.0)
	if has_upgrade("gold_rush") and player.is_active() and player.position.distance_to(e.position) <= aug.v("gold_rush", "radius"):
		g *= aug.v("gold_rush", "mult")
	if has_upgrade("lucky_coin") and rng.randf() < aug.v("lucky_coin", "chance"):
		g *= aug.v("lucky_coin", "mult")
		fx.text(e.position + Vector2(0, -18), "LUCKY", Color("ffd84a"), 8, 0.9)
	# alpha 0.6: three times the foes, so each one is worth less (random rounding keeps the average)
	drop_gold(e.position, rolled_kill_gold(g))
	if e.carried > 0:
		drop_gold(e.position, e.carried)   # 0.28 Tollwing: the stolen gold comes back on top of its bounty
		fx.text(e.position + Vector2(0, -24), "LOOT BACK", Color("ffd84a"), 8, 1.0)
		e.carried = 0
	if e.def.has("split"):
		_split_brood(e)
	if e.crown.has("spawn_type"):
		var dist: float = e.progress if not e.is_hunter() else lane_progress_at(e.lane, e.position)
		var count: int = int(e.crown["spawn_count"])
		for i in count:
			var offset: float = (i - (count - 1) * 0.5) * float(e.crown["spawn_spacing"])
			spawn_on_lane(String(e.crown["spawn_type"]), e.lane, maxf(0.0, dist + offset))
	e.leave_corpse(fx)   # 0.15: squash, tip over, fade
	fx.spark(e.position, Color("ffffff"), 8, 80.0)
	fx.ring(e.position, 2.0, e.radius + 8.0, 0.25, Color(1, 1, 1, 0.8), 1.0)
	Sfx.play("kill", randf_range(0.9, 1.1), 0.05)
	if e.kind == "heavy":
		add_shake(juice("shake_heavy_kill"))
	if e.elite:
		stats["elites"] = int(stats["elites"]) + 1
		add_shake(juice("shake_heavy_kill") + 1.0)
		hitstop(juice("hitstop_elite_kill"))
		fx.ring(e.position, 4.0, 34.0, 0.5, Color("ffd84a"), 2.0)
		Sfx.play("elite_kill")
	if e.is_boss():
		add_shake(10.0)
		hitstop(juice("hitstop_boss") * 2.0)
		fx.ring(e.position, 6.0, 90.0, 0.9, Color("ff9a5a"), 3.0)
		fx.spark(e.position, Color("ffb070"), 40, 160.0)
		banner("THE BREAKER FALLS!" if e.role == "boss" else "%s FALLS!" % String(e.def.get("name", "THE BOSS")).to_upper(), 3.0)
		Sfx.play("boss_kill")
	# Bell Toll tier 2 (Resonance): a marked foe passes its mark on
	if was_marked:
		for b: Tower in towers:
			if b.kind == "bell" and b.lvl(0) >= 2:
				var nxt: Enemy = null
				var nd: float = b.tv(0, 2, "jump_range")
				for o: Enemy in enemies:
					if o.dead or o.mark_t > 0.0:
						continue
					var dd: float = o.position.distance_to(e.position)
					if dd <= nd:
						nd = dd
						nxt = o
				if nxt != null:
					nxt.mark_t = float(b.def["mark_time"])
					nxt.mark_mult = maxf(e.mark_mult, float(b.def["mark_mult"]))
					fx.lightning([e.position, nxt.position] as Array[Vector2], Color("ff4fd8"), 0.25)
				break
	# Chain Reaction: special kills explode (the blast is not a special, so it cannot chain forever)
	if by_special and has_upgrade("chain_reaction"):
		var r: float = aug.v("chain_reaction", "radius")
		fx.ring(e.position, 4.0, r, 0.3, Color("ffb050"), 2.0)
		for o: Enemy in enemies:
			if not o.dead and o.position.distance_to(e.position) <= r + o.radius:
				damage_enemy(o, aug.v("chain_reaction", "damage"), false, e.position, "tower", tw, 0, "aug:chain_reaction")


## 0.12: a Broodsack bursts into Mites spread along the lane around it.
func _split_brood(e: Enemy) -> void:
	var n: int = int(e.def["split_elite"] if e.elite else e.def["split"])
	var spread: float = float(e.def["split_spread"])
	for i in n:
		# A beat to read the burst before the mites scatter, even on a deferred spawn.
		spawn_on_lane(String(e.def["split_type"]), e.lane, maxf(0.0, e.progress + (i - (n - 1) * 0.5) * spread), 0.25)
	fx.ring(e.position, 4.0, e.radius + 14.0, 0.3, Color("f0b0cc"), 2.0)
	fx.spark(e.position, Color("ff9ae0"), 12, 90.0)
	Sfx.play("brood_pop", randf_range(0.95, 1.05), 0.05)


func explode_shell(s: Shell) -> void:
	var tw: Tower = s.tw if is_instance_valid(s.tw) else null
	var flyers: bool = s.ghost or (tw != null and mortar_flyers(tw))
	for e: Enemy in enemies:
		if e.dead or (e.is_flying() and not flyers):
			continue
		if e.position.distance_to(s.target) <= s.aoe + e.radius:
			var dmg: float = s.damage
			if s.special and tw != null and tw.lvl(1) >= 3 and (e.elite or e.is_boss()):
				dmg *= tw.tv(1, 3, "elite_mult")
			damage_enemy(e, dmg, s.special, s.target, s.source, tw, 0, s.credit)
			if s.special and tw != null and tw.kind == "mortar" and has_upgrade("shell_shock") and not e.dead:
				e.slow_amt = maxf(e.slow_amt, aug.v("shell_shock", "slow"))
				e.slow_t = maxf(e.slow_t, aug.v("shell_shock", "time"))
			if tw != null and tw.lvl(1) >= 2 and not e.dead:
				e.stun(tw.tv(1, 2, "stun"))
				if e.on_lane():
					e.pull_back(tw.tv(1, 2, "pushback"))
	fx.ring(s.target, 4.0, s.aoe, 0.35, Color("ff9a5a") if not s.ghost else Color("9ff0ff"), 3.0 if s.special else 2.0)
	if tw != null and tw.kind == "mortar" and not s.ghost:
		a34.shell_landed(s.target, s.aoe)   # 0.34 Shell Game
	if not s.ghost:
		# 0.16: white flash, fireball, flat shock ring, bouncing debris, smoke and a scorch mark
		var big: bool = not s.small
		fx.flash(s.target + Vector2(0, -3), s.aoe * 0.55, 0.09, Color("fff6e0"))
		fx.flash(s.target + Vector2(0, -4), s.aoe * 0.42, 0.22, Color("ff8a3c"))
		fx.ring(s.target, 4.0, s.aoe, 0.3, Color("ffd0a0"), 2.0, 0.55)
		fx.debris(s.target, 12 if big else 4, 75.0 if big else 45.0, [Color("6e4a2a"), Color("ffb070"), Color("6e4a2a")] as Array[Color])
		fx.smoke(s.target + Vector2(0, -2), 9 if big else 3, Color(0.47, 0.43, 0.47, 0.55), s.aoe * 0.4, 12.0, 4.0 if big else 2.5, 1.0)
		fx.scorch(s.target, s.aoe * (0.55 if big else 0.4), float(Balance.MOTION.get("scorch_time", 2.6)))
		if big and not s.special:
			add_shake(juice("shake_boom") * 0.25)
	fx.spark(s.target, Color("ff9a5a"), 14 if s.special else 6, 120.0 if s.special else 60.0)
	if tw != null and not s.child:
		if tw.lvl(0) >= 1 and not s.special:
			# Barrage tier 1 (Cluster Shells)
			var n: int = int(tw.tv(0, 1, "bomblets"))
			for i in n:
				var off: Vector2 = Vector2.from_angle(TAU * i / n + rng.randf() * 0.6) * tw.tv(0, 1, "bomblet_spread")
				var c: Shell = new_shell()
				c.setup(self, tw, s.target, s.target + off, 0.18 + 0.04 * i, s.damage * tw.tv(0, 1, "bomblet_frac"), tw.tv(0, 1, "bomblet_aoe"), false)
				c.child = true
				c.drop = true
				c.small = true
		if tw.lvl(0) >= 2:
			var flife: float = tw.tv(0, 2, "fire_time") * (aug.v("napalm", "life_mult") if has_upgrade("napalm") else 1.0)
			add_ground("fire", s.target, tw.tv(0, 2, "fire_radius"), flife, tw.tv(0, 2, "fire_dps"), tw, s.special)
		if s.special and tw.lvl(1) >= 3:
			add_ground("crater", s.target, tw.tv(1, 3, "crater_radius"), tw.tv(1, 3, "crater_time"), tw.tv(1, 3, "crater_slow"), tw)
	if s.special:
		add_shake(juice("shake_boom"))
		Sfx.play("boom")
	else:
		Sfx.play("thump", randf_range(0.9, 1.1), 0.08)


func damage_core(amount: float, source: String = "ko") -> void:
	var a: float = amount
	if stand_on():
		a *= stand.core_damage_mult()
	if core_shield > 0.0:
		var absorbed: float = minf(core_shield, a)
		core_shield -= absorbed
		a -= absorbed
	core_hp -= a
	if a > 0.0 and has_upgrade("cope"):
		cope_t = aug.v("cope", "time")
	if a > 0.0 and has_upgrade("last_stand") and not last_stand_used and state == State.WAVE and core_hp > 0.0 \
			and core_hp / core_max() < aug.v("last_stand", "share"):
		# 0.15 Last Stand: every zone is ready at once
		last_stand_used = true
		for t5: Tower in towers:
			t5.cooldown = 0.0
			t5.ready_pop = 0.5
		banner("LAST STAND: every zone is ready", 2.0)
		Sfx.play("set_bonus", 0.8)
	var by: Dictionary = stats["core_damage_by_source"]
	by[source] = float(by.get(source, 0.0)) + a
	var arr: Array = stats["core_damage_by_wave"]
	if not arr.is_empty():
		arr[arr.size() - 1] = float(arr[arr.size() - 1]) + a
	if a > 0.0:
		core_jolt = 0.22   # 0.15: the core shakes and throws shards
		if core_sfx_t <= 0.0:
			fx.spark(Balance.CORE_POS + Vector2(0, -8), Color("9fe8ff"), 8, 90.0)
			fx.spark(Balance.CORE_POS + Vector2(0, -8), Color("ffffff"), 4, 60.0)
			add_shake(1.5)
	if core_sfx_t <= 0.0:
		core_sfx_t = 0.45
		core_flash = 0.08
		Sfx.play("core_hit")


## A Darter reached the core: charge its leak and deal one burst of damage.
func diver_hit(e: Enemy) -> void:
	charge_leak(e)
	e.dead = true
	damage_core(float(e.def["core_hit"]) * (2.0 if e.elite else 1.0), e.kind)
	fx.spark(e.position, Color("ffb050"), 10, 90.0)
	fx.ring(Balance.CORE_POS, Balance.CORE_RADIUS, Balance.CORE_RADIUS + 10.0, 0.25, Color("ffb050"), 2.0)
	add_shake(2.0)


## Mender pulse: heal nearby foes.
func mender_heal(m: Enemy) -> void:
	var r: float = float(m.def["heal_radius"])
	var amt: float = float(m.def["heal"]) * (2.0 if m.elite else 1.0)
	var n: int = 0
	for e: Enemy in enemies:
		if e.dead or e.position.distance_to(m.position) > r or e.hp >= e.max_hp:
			continue
		e.hp = minf(e.max_hp, e.hp + amt)
		n += 1
		if Settings.damage_numbers:
			fx.text(e.position + Vector2(0, -10), "+%d" % roundi(amt), Color("8cf06b"), 7, 0.6)
	fx.ring(m.position, 6.0, r, 0.5, Color("8cf06b", 0.8), 1.0)
	if n > 0:
		Sfx.play("heal", 1.0, 0.2)


## Breaker slam: jams the basic attacks of nearby towers.
func boss_slam(b: Enemy) -> void:
	var r: float = float(b.def["slam_radius"])
	var jammed: int = 0
	for t: Tower in towers:
		if t.position.distance_to(b.position) <= r:
			t.jam_t = float(b.def["jam_time"]) * jam_mult()
			jammed += 1
			fx.text(t.position + Vector2(0, -26), "JAMMED", Color("ff9a5a"), 8, 1.2)
	fx.ring(b.position, 8.0, r, 0.5, Color("ff9a5a"), 3.0)
	fx.spark(b.position, Color("c8a888"), 18, 120.0)
	add_shake(5.0)
	Sfx.play("slam")
	if player.is_active() and player.position.distance_to(b.position) < r * 0.6:
		player.hurt(1, b.position)


## Breaker leap: with two lanes it leaps to the other lane at the same share of the way;
## with a single entrance it leaps back up the lane. Either way it summons escorts.
func boss_switch(b: Enemy) -> void:
	var frac: float = b.progress / maxf(1.0, lane_length(b.lane))
	var new_lane: int = (b.lane + 1) % Balance.LANES.size()
	var from: Vector2 = b.position
	if stand_on():
		new_lane = b.lane   # 0.39 Last Stand: it leaps back out along its own line
		b.siege = null
		b.rejoin = false
		b.place_on_lane(b.lane, maxf(0.0, b.progress - float(b.def.get("leap_back", 0.35)) * lane_length(b.lane)))
	elif Balance.LANES.size() > 1:
		b.place_on_lane(new_lane, frac * lane_length(new_lane))
	else:
		b.place_on_lane(0, maxf(0.0, b.progress - float(b.def.get("leap_back", 0.35)) * lane_length(0)))
	fx.ring(from, 30.0, 4.0, 0.4, Color("ff9a5a"), 3.0)
	fx.ring(b.position, 4.0, 60.0, 0.6, Color("ff9a5a"), 3.0)
	if Balance.LANES.size() > 1 and not stand_on():
		banner("THE BREAKER SWITCHES TO THE %s LANE" % lane_name(new_lane), 2.5)
	else:
		banner("THE BREAKER LEAPS BACK UP THE LANE", 2.5)
	add_shake(7.0)
	hitstop(juice("hitstop_boss"))
	Sfx.play("slam", 0.7)
	for i in int(b.def["summon"]):
		spawn_on_lane(String(b.def["summon_type"]), new_lane, maxf(0.0, b.progress - 20.0 - i * 16.0))


func on_player_hurt() -> void:
	stats["hits_taken"] = int(stats["hits_taken"]) + 1
	if has_upgrade("mald"):
		mald_stacks += 1
	add_shake(juice("shake_hurt"))
	Sfx.play("hurt")
	fx.spark(player.position, Color("ff5a5a"), 8, 80.0)


func on_player_ko() -> void:
	stats["ko"] = int(stats["ko"]) + 1
	if has_upgrade("skill_issue"):
		skill_issue_hearts += 1
		player.refresh_stats()
		fx.text(player.position + Vector2(0, -24), "skill issue (+1 heart)", Color("78cc4a"), 8, 1.4)
	damage_core(float(Balance.PLAYER["ko_core_damage"]))
	player.ko_pos = player.position   # 0.15: the runner lies here until the respawn
	fx.spark(player.position, Color("3ec1d3"), 16, 100.0)
	fx.dust(player.position + Vector2(0, 5), 6, 6.0)
	add_shake(6.0)


# ================================================================ 0.14 augments
func _update_memes(dt: float) -> void:
	cope_t = maxf(0.0, cope_t - dt)
	tour_t = maxf(0.0, tour_t - dt)
	detour_t = maxf(0.0, detour_t - dt)
	if detour_t <= 0.0:
		detour_stacks = 0
	# Touch Grass: time outside every zone and away from the lane heals a heart once a wave
	if has_upgrade("touch_grass") and not grass_used:
		var p: Vector2 = player.position
		if player.is_active() and not player_in_zone and Game.distance_to_lanes(p) > aug.v("touch_grass", "lane_dist") \
				and player.hp < player.max_hp:
			grass_t += dt
			if grass_t >= aug.v("touch_grass", "time"):
				grass_used = true
				player.hp = mini(player.max_hp, player.hp + int(aug.v("touch_grass", "hearts")))
				fx.text(p + Vector2(0, -16), "touched grass (+1 heart)", Color("78cc4a"), 8, 1.4)
				Sfx.play("heal")
		else:
			grass_t = 0.0
	# Gigachad: the runner bulldozes foes it runs into
	if has_upgrade("gigachad") and player.is_active():
		var reach: float = player.radius * aug.v("gigachad", "scale")
		for e: Enemy in enemies:
			if e.dead or e.is_flying() or e.bump_t > 0.0 or e.is_phased():
				continue
			if e.position.distance_to(player.position) <= reach + e.radius:
				e.bump_t = aug.v("gigachad", "hit_cd")
				damage_enemy(e, aug.v("gigachad", "damage"), false, e.position, "player", null, 0, "aug:gigachad")
				if not e.dead and not e.is_boss():
					e.vel += (e.position - player.position).normalized() * aug.v("gigachad", "knockback")
					if e.on_lane():
						e.pull_back(12.0)


## Copium Tank: the core holds at 1 HP once per run and every tower fires its special.
func _copium() -> void:
	copium_used = true
	core_hp = 1.0
	banner(">just one more wave bro  (COPIUM TANK)", 3.0)
	add_shake(6.0)
	Sfx.play("relay")
	for t: Tower in towers:
		_fire_special(t, 1.0)
		t.special_fired()
		fx.ring(t.position, zone_radius(), zone_radius() + 14.0, 0.35, t.color(), 2.0)


# ================================================================ 0.17 augments
## Far Flung: special bonus for a tower standing at `p`.
func far_flung_bonus(p: Vector2) -> float:
	return aug.v("far_flung", "per_50px") * p.distance_to(Balance.CORE_POS) / 50.0


## Hermit: no other tower within the radius.
func is_hermit(t: Tower) -> bool:
	return has_upgrade("hermit") and hermit_free(t.position, t)


func hermit_free(p: Vector2, ignore: Tower = null) -> bool:
	for o: Tower in towers:
		if o != ignore and o.position.distance_to(p) <= aug.v("hermit", "radius"):
			return false
	return true


## Attack range multiplier for a tower (Hermit, Copper Coil).
## 0.20 Flak Screen: Mortar shells can hit flyers without Airburst.
func mortar_flyers(t: Tower) -> bool:
	return t.lvl(1) >= 1 or has_upgrade("flak_screen")


## 0.20 Trapper's Stride stacks still running.
func trapper_stacks() -> int:
	var n: int = 0
	for u: float in trapper_until:
		if u > run_time:
			n += 1
	return n


## 0.20: tower damage multipliers from the Workshop 2 augments (inside damage_enemy, tower hits only).
func aug_tower_mult(e: Enemy, tw: Tower) -> float:
	var m: float = 1.0
	var has_tw: bool = tw != null and is_instance_valid(tw)
	if has_upgrade("bare_steel") and e.armor_break_t > 0.0:
		m *= aug.v("bare_steel", "mult")
	if has_upgrade("kick_em") and (e.stun_t > 0.0 or e.held_t > 0.0):
		m *= aug.v("kick_em", "mult")
	if has_tw and has_upgrade("static_cling") and tw.kind == "ballista" and e.static_t > 0.0:
		m *= aug.v("static_cling", "mult")
	if has_tw and has_upgrade("proving_ground") and tw.lvl(0) == 0 and tw.lvl(1) == 0:
		m *= aug.v("proving_ground", "mult")
	if has_tw and tw.kind == "mortar" and e.is_flying() and has_upgrade("flak_screen"):
		m *= aug.v("flak_screen", "air_mult") if tw.lvl(1) >= 1 else aug.v("flak_screen", "plain_mult")
	if has_upgrade("overtime"):
		m *= 1.0 + aug.v("overtime", "per_wave") * overtime_waves()
	return m


## 0.20 Mixed Bag: special power for each tower type on the field.
func mixed_bag_bonus() -> float:
	var kinds: int = 0
	for k: String in Balance.TOWER_ORDER:
		if kind_count(k) > 0:
			kinds += 1
	return aug.v("mixed_bag", "per_type") * kinds


## 0.20 Overtime: Endless waves cleared so far.
func overtime_waves() -> int:
	return maxi(0, wave_index - normal_waves()) if endless else 0


func range_mult(t: Tower) -> float:
	var m: float = 1.0
	if is_hermit(t):
		m *= aug.v("hermit", "range_mult")
	if t.kind == "coil" and has_upgrade("copper_coil"):
		m *= aug.v("copper_coil", "range_mult")
	if t.kind == "winch" and has_upgrade("long_line"):
		m *= aug.v("long_line", "range_mult")
	m *= a34.prism_range_mult(t)
	if stand_on():
		m *= TowerFun.trait_v(t, "far", "range", 1.0)   # 0.43 Far-sighted
	return m


func bell_radius(t: Tower) -> float:
	var r: float = float(t.def["pulse_radius"]) * range_mult(t)
	if has_upgrade("brass_tongue"):
		r *= aug.v("brass_tongue", "radius_mult")
	return r


func apply_bell_slow(e: Enemy, amount: float, duration: float) -> void:
	if contract_bell_slow:
		e.slow_amt = maxf(e.slow_amt, amount)
		e.slow_t = maxf(e.slow_t, duration)


func bell_slow() -> float:
	var s: float = float(Balance.TOWERS["bell"]["slow"])
	if has_upgrade("brass_tongue"):
		s += aug.v("brass_tongue", "slow_add")
	return minf(0.9, s)


## Twin Towers: a ready tower of the same type close enough to fire along.
func twin_of(t: Tower) -> Tower:
	if not has_upgrade("twin_towers"):
		return null
	var best: Tower = null
	var bd: float = aug.v("twin_towers", "radius")
	for o: Tower in towers:
		if o != t and o.kind == t.kind and o.is_ready():
			var dd: float = o.position.distance_to(t.position)
			if dd <= bd:
				bd = dd
				best = o
	return best


## Same-type tower within the Twin Towers radius of `p` (placement marker).
func twin_partner_at(kind: String, p: Vector2, ignore: Tower = null) -> Tower:
	for o: Tower in towers:
		if o != ignore and o.kind == kind and o.position.distance_to(p) <= aug.v("twin_towers", "radius"):
			return o
	return null


## Hoarder: +1% tower damage per 10 unspent gold.
func hoarder_mult() -> float:
	return 1.0 + aug.v("hoarder", "per_10_gold") * floorf(float(gold) / 10.0)


## Lightning Rod: towers near the chain add jumps and damage. Returns [hits, damage mult].
func _rod_chain(src: Tower, first: Enemy, jumps: int, chain_range: float) -> Array:
	var hits: Array[Enemy] = _chain_from(first, jumps, chain_range)
	var rods: Array[Tower] = []
	for o: Tower in towers:
		if o == src:
			continue
		for e: Enemy in hits:
			if e.position.distance_to(o.position) <= chain_range:
				rods.append(o)
				break
	if rods.is_empty():
		return [hits, 1.0]
	var n: int = rods.size()
	hits = _chain_from(first, jumps + n * int(aug.v("lightning_rod", "jumps_per_tower")), chain_range)
	for o: Tower in rods:
		fx.lightning([o.position + Vector2(0, -14), first.body()] as Array[Vector2], Color("ffe066"), 0.15)
	return [hits, 1.0 + aug.v("lightning_rod", "damage_per_tower") * n]


func _update_017(dt: float) -> void:
	lure_cd = maxf(0.0, lure_cd - dt)
	# Lure: stand still outside every zone to pull lane foes off the lane
	if has_upgrade("lure"):
		if player.is_active() and not player_in_zone and player.vel.length() < 10.0 and not player.is_dashing():
			lure_still += dt
			if lure_still >= aug.v("lure", "still_time") and lure_cd <= 0.0:
				var n: int = 0
				for e: Enemy in enemies:
					if not e.dead and e.role == "lane" and e.lure_state == 0 and e.position.distance_to(player.position) <= aug.v("lure", "radius"):
						e.lure(aug.v("lure", "time"))
						n += 1
				if n > 0:
					fx.ring(player.position, 6.0, aug.v("lure", "radius"), 0.5, Color("ff9ad8"), 2.0)
					fx.text(player.position + Vector2(0, -18), "LURE x%d" % n, Color("ff9ad8"), 8, 1.0)
					lure_cd = aug.v("lure", "cooldown")
					lure_still = 0.0
		else:
			lure_still = 0.0
	# Ghost Runner: a ghost replays the runner's path a few seconds behind
	if has_upgrade("ghost_runner"):
		ghost_trail.append(player.position)
		ghost_times.append(run_time)
		var delay: float = aug.v("ghost_runner", "delay")
		ghost_pos = Vector2.INF
		while ghost_times.size() > 1 and run_time - ghost_times[1] >= delay:
			ghost_times.pop_front()
			ghost_trail.pop_front()
		if not ghost_times.is_empty() and run_time - ghost_times[0] >= delay:
			ghost_pos = ghost_trail[0]
		for t: Tower in towers:
			var inside: bool = ghost_pos != Vector2.INF and ghost_pos.distance_to(t.position) <= zone_radius()
			if inside and not t.ghost_inside and t.is_ready():
				fx.ring(t.position, zone_radius() * 0.5, zone_radius() + 6.0, 0.35, Color(0.8, 0.9, 1.0, 0.7), 2.0)
				fx.text(t.position + Vector2(0, -40), "GHOST", Color("c8d8ff"), 7, 0.9)
				trigger_special(t, false, aug.v("ghost_runner", "power"))
			t.ghost_inside = inside


# ================================================================ 0.17 Cockcage Distribution System
## Traps: {pos, from, fly, fly_total, hits, uids, tower, life (< 0 = stays), spent_t}.
## Wires: {pos, a, b, lane, dist, t, tower, power, uids, drop_t}.

func cds_max_traps(t: Tower) -> int:
	return (int(t.tv(0, 2, "max_traps")) if t.lvl(0) >= 2 else int(t.def["max_traps"])) + a34.cds_trap_add()   # 0.34 Bulk Order


func cds_trap_hits(t: Tower) -> int:
	var n: int = int(t.tv(0, 1, "trap_hits")) if t.lvl(0) >= 1 else int(t.def["trap_hits"])
	return n + (int(aug.v("spring_steel", "hits")) if has_upgrade("spring_steel") else 0)


## 0.20 Spring Cleaning: re-arm every trap on the field; each one's next hit is stronger.
func spring_clean() -> int:
	var n: int = 0
	for tr: Dictionary in traps:
		var tw: Tower = tr["tower"]
		if not is_instance_valid(tw) or float(tr["fly"]) > 0.0:
			continue
		if int(tr["hits"]) < cds_trap_hits(tw):
			n += 1
		tr["hits"] = cds_trap_hits(tw)
		(tr["uids"] as Array).clear()
		tr["boost"] = aug.v("spring_cleaning", "mult")
		tr["pop"] = 0.25
		fx.ring(tr["pos"], 2.0, 14.0, 0.25, Color("ffe680"), 1.5)
	return n


func _lane_length(li: int) -> float:
	var path: Array = Balance.LANES[li]
	var l: float = 0.0
	for i in path.size() - 1:
		l += (path[i] as Vector2).distance_to(path[i + 1])
	return l


func _lane_dir(li: int, dist: float) -> Vector2:
	var a: Vector2 = Game.lane_point(li, maxf(0.0, dist - 3.0))[0]
	var b: Vector2 = Game.lane_point(li, dist + 3.0)[0]
	return (b - a).normalized() if a.distance_to(b) > 0.1 else Vector2.RIGHT


## Lane points in range of the tower: [[pos, lane, dist], ...], sampled every `step` px.
func _lane_points_in_range(t: Tower) -> Array:
	var r: float = t.attack_range()
	if t.lane_sample_pos == t.position and t.lane_sample_range == r:
		return t.lane_samples
	var out: Array = []
	for li in Balance.LANES.size():
		var total: float = _lane_length(li)
		var d: float = 12.0
		while d < total - 14.0:
			var q: Vector2 = Game.lane_point(li, d)[0]
			if q.distance_to(t.position) <= r:
				out.append([q, li, d])
			d += 6.0
	t.lane_sample_pos = t.position
	t.lane_sample_range = r
	t.lane_samples = out
	return out


## Basic attack: throw a cage onto the nearest free lane spot in range.
func _cds_throw(t: Tower) -> bool:
	var count: int = 0
	var oldest: Dictionary = {}
	for tr: Dictionary in traps:
		if tr["tower"] == t and float(tr["life"]) < 0.0:
			count += 1
			if oldest.is_empty() and int(tr["hits"]) <= 0:
				oldest = tr
	var full: bool = count >= cds_max_traps(t)
	if full and oldest.is_empty():
		return false
	var gap: float = float(t.def["trap_gap"])
	var best: Vector2 = Vector2.INF
	var best_c: Array = []
	var bd: float = INF
	var front: bool = stand_on() and not t.turret
	for c: Array in _lane_points_in_range(t):
		var q: Vector2 = c[0]
		var dd: float = q.distance_to(t.position)
		if dd >= bd:
			continue
		if front and not tf.cds_front(t, q):
			continue   # 0.43: traps land on the foes' way to the tower
		var free: bool = true
		for tr2: Dictionary in traps:
			if int(tr2["hits"]) > 0 and (tr2["pos"] as Vector2).distance_to(q) < gap:
				free = false
				break
		if free:
			bd = dd
			best = q
			best_c = c
	if best == Vector2.INF:
		return false
	if full:
		traps.erase(oldest)
	_add_trap(t, t.position + t.muzzle(), best, float(t.def["throw_time"]), -1.0, int(best_c[1]), float(best_c[2]))
	Sfx.play("lob", 1.5, 0.1)
	return true


func _add_trap(t: Tower, from: Vector2, to: Vector2, fly: float, life: float, lane: int = -1, dist: float = -1.0) -> void:
	traps.append({"pos": to, "from": from, "fly": fly, "fly_total": maxf(fly, 0.01), "hits": cds_trap_hits(t),
		"uids": [], "tower": t, "life": life, "spent_t": 0.0, "pop": 0.0, "boost": 1.0, "lane": lane, "dist": dist})


## Tripwire: a wire across the lane at the point nearest the tower (Killing Floor: every stretch in range).
var cds_cast: int = 0    # 0.32: counts Tripwire casts (Latch's Return to Sender moves a foe once per cast)


func _special_cds(t: Tower, power: float) -> void:
	cds_cast += 1
	var d: Dictionary = t.def
	var spots: Array = []
	if t.lvl(0) >= 3:
		var gap: float = t.tv(0, 3, "wire_gap")
		for c: Array in _lane_points_in_range(t):
			var ok: bool = true
			for s0: Array in spots:
				if int(s0[1]) == int(c[1]) and absf(float(s0[2]) - float(c[2])) < gap:
					ok = false
					break
			if ok:
				spots.append(c)
	if spots.is_empty():
		var best: Array = []
		var bd: float = INF
		for li in Balance.LANES.size():
			var total: float = _lane_length(li)
			var dd: float = 12.0
			while dd < total - 14.0:
				var q: Vector2 = Game.lane_point(li, dd)[0]
				if q.distance_to(t.position) < bd:
					bd = q.distance_to(t.position)
					best = [q, li, dd]
				dd += 4.0
		if not best.is_empty():
			spots.append(best)
	if has_upgrade("spring_cleaning"):
		var nre: int = spring_clean()
		fx.text(t.position + Vector2(0, -34), "SPRING CLEANING (%d)" % nre, Color("ffe680"), 7, 1.1)
	var half: float = float(d["wire_half"])
	for sp: Array in spots:
		var q2: Vector2 = sp[0]
		var dir: Vector2 = _lane_dir(int(sp[1]), float(sp[2]))
		var n: Vector2 = dir.orthogonal()
		wires.append({"cast": cds_cast, "pos": q2, "a": q2 + n * half, "b": q2 - n * half, "lane": int(sp[1]), "dist": float(sp[2]),
			"t": float(d["wire_time"]), "total": float(d["wire_time"]), "tower": t, "power": power, "uids": [],
			"drop_t": t.tv(0, 3, "drop_every") if t.lvl(0) >= 3 else 0.0})
		fx.lightning([t.position + t.muzzle(), q2] as Array[Vector2], t.color().lightened(0.3), 0.2)
		fx.dust(q2, 4, 6.0)
	a34.trap_line(t, power, cds_cast)   # 0.34 Trap Line
	p36.iron_maiden(t)   # 0.36 Iron Maiden
	# Gallows Net: the biggest foe on the map (the boss too) is netted
	if t.lvl(1) >= 3:
		var big: Enemy = null
		for e: Enemy in enemies:
			if not e.dead and not e.is_phased() and (big == null or e.hp > big.hp):
				big = e
		if big != null:
			big.hold(t.tv(1, 3, "net_time"), t.tv(1, 3, "net_mult"))
			fx.ring(big.position, big.radius + 14.0, big.radius + 2.0, 0.35, Balance.path_color("cds", 1), 2.0)
			fx.text(big.position + Vector2(0, -22), "NETTED", Balance.path_color("cds", 1).lightened(0.3), 8, 1.2)
	Sfx.play("bash", 0.8)


func _cds_hold_mult(t: Tower) -> float:
	return t.tv(1, 2, "held_mult") if t.lvl(1) >= 2 else 1.0


func _update_cds(dt: float) -> void:
	if traps.is_empty() and wires.is_empty():
		return
	var p: Player = player
	for i in range(traps.size() - 1, -1, -1):
		var tr: Dictionary = traps[i]
		var tw: Tower = tr["tower"]
		if not is_instance_valid(tw) or not towers.has(tw):
			traps.remove_at(i)
			continue
		tr["pop"] = maxf(0.0, float(tr["pop"]) - dt)
		if float(tr["fly"]) > 0.0:
			tr["fly"] = float(tr["fly"]) - dt
			if float(tr["fly"]) <= 0.0:
				fx.dust(tr["pos"], 3, 4.0)
				tr["pop"] = 0.2
			continue
		if float(tr["life"]) >= 0.0:
			tr["life"] = float(tr["life"]) - dt
			if float(tr["life"]) <= 0.0:
				traps.remove_at(i)
				continue
		var pos: Vector2 = tr["pos"]
		if int(tr["hits"]) > 0:
			var uids: Array = tr["uids"]
			var skyhook: bool = tw.lvl(1) >= 1
			var reach: float = float(tw.def["trap_radius"])
			for e: Enemy in collision_candidates(pos, pos, reach, 0.5):
				if e.dead or e.position.distance_to(pos) > reach + e.radius * 0.5 or e.is_phased() or uids.has(e.uid) or (e.is_flying() and not skyhook):
					continue
				uids.append(e.uid)
				tr["hits"] = int(tr["hits"]) - 1
				tr["pop"] = 0.15
				if tw.lvl(0) >= 1:
					e.bleed_dps = tw.tv(0, 1, "bleed_dps")
					e.bleed_t = tw.tv(0, 1, "bleed_time")
					e.bleed_tower = tw
					e.bleed_credit = Game.tower_credit(tw)
					e.bleed_from_special = false
				if e.is_flying():
					e.hold(tw.tv(1, 1, "flyer_hold"), _cds_hold_mult(tw))
				e.trap_t = aug.v("cage_fee", "window") if has_upgrade("cage_fee") else 0.0
				if has_upgrade("snare_drum") and (e.mark_t <= 0.0 or e.mark_mult <= aug.v("snare_drum", "mark_mult")):
					e.mark_t = maxf(e.mark_t, aug.v("snare_drum", "time"))
					e.mark_mult = aug.v("snare_drum", "mark_mult")
				var boost: float = float(tr.get("boost", 1.0))
				tr["boost"] = 1.0
				damage_enemy(e, float(tw.def["trap_damage"]) * basic_damage_mult(tw) * boost, false, pos, "tower", tw)
				p36.trap_hit(tw, e)   # 0.36 Lockdown
				if kit.is_char("latch") and not e.dead:
					e.pickings = int(kit.n("pickings_hits", 1.0))
				fx.spark(pos, Color("e8e0f0"), 4, 50.0)
				Sfx.play("hit", 1.3, 0.05)
				if int(tr["hits"]) <= 0:
					tr["spent_t"] = 0.0
					if tw.lvl(0) >= 2:
						var r: float = tw.tv(0, 2, "blast_radius")
						for e2: Enemy in enemies:
							if not e2.dead and not e2.is_phased() and (not e2.is_flying() or skyhook) and e2.position.distance_to(pos) <= r + e2.radius:
								damage_enemy(e2, tw.tv(0, 2, "blast_damage") * basic_damage_mult(tw), false, pos, "tower", tw)
						fx.ring(pos, 4.0, r, 0.3, Balance.path_color("cds", 0), 2.0)
						fx.flash(pos, 8.0, 0.1, Color("ffd8a0"))
						Sfx.play("boom", 1.3, 0.05)
					if float(tr["life"]) >= 0.0:
						traps.remove_at(i)   # Killing Floor drops are gone once spent
					break
		else:
			tr["spent_t"] = float(tr["spent_t"]) + dt
			# the runner stamps a spent trap back into shape
			var rr: float = float(tw.def["rearm_radius"]) * (aug.v("long_reach", "radius_mult") if has_upgrade("long_reach") else 1.0)
			if (p.is_active() and p.position.distance_to(pos) <= rr + p.radius) or (stand_on() and tf.lens_over(pos, rr)):
				tr["hits"] = cds_trap_hits(tw)
				(tr["uids"] as Array).clear()
				tr["pop"] = 0.25
				fx.ring(pos, 2.0, 14.0, 0.25, tw.color().lightened(0.3), 1.5)
				fx.text(pos + Vector2(0, -10), "RE-ARMED", tw.color().lightened(0.3), 6, 0.6)
				Sfx.play("ready", 1.6, 0.05)
				stats["traps_rearmed"] = int(stats.get("traps_rearmed", 0)) + 1
				a34.rearmed(tw, pos)   # 0.34 Hair Trigger
				if has_upgrade("trappers_stride"):
					trapper_until.append(run_time + aug.v("trappers_stride", "time"))
	for j in range(wires.size() - 1, -1, -1):
		var w: Dictionary = wires[j]
		var tw2: Tower = w["tower"]
		w["t"] = float(w["t"]) - dt
		if float(w["t"]) <= 0.0 or not is_instance_valid(tw2) or not towers.has(tw2):
			wires.remove_at(j)
			continue
		var wu: Array = w["uids"]
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		var reach: float = float(tw2.def["wire_reach"])
		for e3: Enemy in collision_candidates(a, b, reach, 0.5):
			if e3.dead or e3.is_flying():
				continue
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(e3.position, a, b)
			if cp.distance_to(e3.position) > reach + e3.radius * 0.5 or e3.is_phased() or wu.has(e3.uid):
				continue
			wu.append(e3.uid)
			e3.trap_t = aug.v("cage_fee", "window") if has_upgrade("cage_fee") else 0.0
			damage_enemy(e3, float(tw2.def["wire_damage"]) * float(w["power"]), true, e3.position, "tower", tw2)
			if not e3.dead and not e3.is_boss() and (not e3.elite or tw2.lvl(1) >= 2):
				e3.hold(float(tw2.def["wire_root"]), _cds_hold_mult(tw2))
				fx.text(e3.position + Vector2(0, -16), "SNARED", tw2.color().lightened(0.3), 6, 0.6)
				kit.return_to_sender(e3, int(w.get("cast", 0)))
		# Killing Floor: each wire drops a short-lived trap every second
		if tw2.lvl(0) >= 3:
			w["drop_t"] = float(w["drop_t"]) - dt
			if float(w["drop_t"]) <= 0.0:
				w["drop_t"] = tw2.tv(0, 3, "drop_every")
				var ad: float = maxf(8.0, float(w["dist"]) - randf_range(10.0, 40.0))
				var at: Vector2 = Game.lane_point(int(w["lane"]), ad)[0]
				_add_trap(tw2, w["pos"], at, 0.25, tw2.tv(0, 3, "drop_life"), int(w["lane"]), ad)


# ================================================================ 0.28 towers from the ChatGPT pack (jan)
## Prism Relay: a beam on one foe that charges up the longer it holds (ticks every `interval`).
## Spore Still: clouds on the ground that hurt ground foes; Full Bloom bursts them.
## Kite Winch: tethers (flyers first) that slow; Reel In grounds flyers so every tower can hit them.

var _spore_pending: Array[Dictionary] = []


func _reset_towers28() -> void:
	_spore_pending.clear()
	if a34 != null:
		a34.reset()
	if p36 != null:
		p36.reset()
	for t: Tower in towers:
		t.beam_target = null
		t.beam2_target = null
		t.beam_ramp = 1.0
		t.beam_vis = 0.0
		t.tethers.clear()
		t.tether_left.clear()
		t.tether_uid.clear()


func _beam_ok(t: Tower, e: Enemy, uid: int, r: float) -> bool:
	return e != null and is_instance_valid(e) and not e.dead and e.uid == uid and not e.is_phased() \
		and e.position.distance_to(t.position) <= r


func prism_ramp_max(t: Tower) -> float:
	return t.tv(0, 2, "ramp_max") if t.lvl(0) >= 2 else float(t.def["ramp_max"])


## 0.0 at a fresh beam, 1.0 at full charge.
func prism_charge(t: Tower) -> float:
	var rmax: float = prism_ramp_max(t)
	return clampf((t.beam_ramp - 1.0) / maxf(0.01, rmax - 1.0), 0.0, 1.0)


func _prism_pick(t: Tower, r: float, other: Enemy) -> Enemy:
	if t.target_mode != "first":
		return mode_target(t, r, 0.0, true, false, 0.0, other)   # 0.37 target modes ("First" = the pick below)
	var best: Enemy = null
	var bp: float = -1.0
	for e: Enemy in enemies:
		if e.dead or e.is_phased() or e == other or e.position.distance_to(t.position) > r:
			continue
		# the foe furthest along its lane (flyers and chasers count by how close they are to the core)
		var prog: float = e.progress if e.on_lane() else 2000.0 - e.position.distance_to(Balance.CORE_POS)
		if e.at_core:
			prog += 10000.0
		if prog > bp:
			bp = prog
			best = e
	return best


func _prism_tick(t: Tower, dmg_mult: float) -> bool:
	var d: Dictionary = t.def
	var r: float = t.attack_range()
	if not _beam_ok(t, t.beam_target, t.beam_uid, r):
		var nt: Enemy = _prism_pick(t, r, null)
		if nt == null:
			t.beam_target = null
			t.beam2_target = null
			t.beam_ramp = 1.0
			return false
		if t.beam_target != null and is_instance_valid(t.beam_target):
			kit.prism_retarget(t, t.beam_target.position)
		var carry: float = t.tv(0, 1, "beam_carry") if t.lvl(0) >= 1 else float(d["beam_carry"])
		if a34.runner_in_range(t):
			carry = 1.0   # 0.34 Sun Dial
		t.beam_ramp = 1.0 + (t.beam_ramp - 1.0) * carry
		t.beam_target = nt
		t.beam_uid = nt.uid
		Sfx.play("zap", 1.7, 0.2)
	else:
		var step: float = float(d["ramp_per_tick"]) * (aug.v("hot_lens", "ramp_mult") if has_upgrade("hot_lens") else 1.0)
		step *= a34.prism_step_mult(t, t.beam_target)   # 0.34 Sun Dial, Focal Point
		t.beam_ramp = minf(prism_ramp_max(t), t.beam_ramp + step)
	p36.link_charge(t)   # 0.36 Linked Lenses
	var flags: int = DMG_QUIET
	if t.lvl(0) >= 2 and t.beam_ramp >= prism_ramp_max(t) - 0.001:
		flags |= DMG_PIERCE_ARMOR
	var e: Enemy = t.beam_target
	dmg_mult *= a34.prism_damage_mult()   # 0.34 Polished Lens
	var b2: Enemy = t.beam2_target
	_beam_hit(t, e, float(d["damage"]) * t.beam_ramp * dmg_mult, flags)
	t.beam_vis = 0.32
	t.aim = (e.position - t.position).normalized()
	# Split Lens: a second beam on another foe, sharing the charge
	if t.lvl(1) >= 1:
		if not _beam_ok(t, t.beam2_target, t.beam2_uid, r) or t.beam2_target == e:
			t.beam2_target = _prism_pick(t, r, e)
			t.beam2_uid = t.beam2_target.uid if t.beam2_target != null else -1
		if t.beam2_target != null:
			var sm: float = t.tv(1, 2, "split_mult") if t.lvl(1) >= 2 else t.tv(1, 1, "split_mult")
			_beam_hit(t, t.beam2_target, float(d["damage"]) * t.beam_ramp * dmg_mult * sm, flags)
	else:
		t.beam2_target = null
	# 0.34 Prism Break: extra full-charge beams for a while after a full-beam kill
	if t.break_until > run_time:
		var skip: Array[Enemy] = [e, t.beam2_target, b2]
		for k in int(aug.v("prism_break", "beams")):
			var xe: Enemy = null
			var xd: float = INF
			for o: Enemy in enemies:
				if o.dead or o.is_phased() or skip.has(o) or o.position.distance_to(t.position) > r:
					continue
				if o.position.distance_to(t.position) < xd:
					xd = o.position.distance_to(t.position)
					xe = o
			if xe == null:
				break
			skip.append(xe)
			fx.beam(t.position + t.muzzle(), xe.body(), t.color(), 1.5, 0.3)
			_beam_hit(t, xe, float(d["damage"]) * prism_ramp_max(t) * dmg_mult, flags | DMG_PIERCE_ARMOR)
	return true


func _beam_hit(t: Tower, e: Enemy, amount: float, flags: int) -> void:
	if has_upgrade("focal_point") and a34.prism_shared(t, e):
		amount *= aug.v("focal_point", "mult")   # 0.34 Focal Point
	var dealt: float = damage_enemy(e, amount, false, e.body(), "tower", t, flags)
	a34.prism_kill(t, e)
	if dealt > 0.0 and Settings.damage_numbers:
		fx.damage(e.uid, e.position + Vector2(0, -8), dealt, t.color().lerp(Color.WHITE, 0.45), 7, 0.6)
	if randf() < 0.35:
		fx.spark(e.body(), t.color().lightened(0.3), 1, 30.0)


## Refraction: a piercing beam along the line that hits the most foes (Rainbow Fan: 5 beams).
func _special_prism(t: Tower, power: float) -> void:
	var top: bool = a34.prism_chain.is_empty()   # 0.34 Relay Chain: the first Prism of a cast
	if top:
		a34.prism_chain.append(t)
	var d: Dictionary = t.def
	var reach: float = float(d["refract_length"])
	var dir: Vector2 = _volley_aim(t, reach, 0.12)
	var mult: float = power
	var flags: int = 0
	if t.lvl(0) >= 3:
		mult *= 1.0 + t.tv(0, 3, "lance_mult") * prism_charge(t)
		flags |= DMG_PIERCE_ARMOR
	var dirs: Array[Vector2] = [dir]
	var per: float = 1.0
	if t.lvl(1) >= 3:
		var n: int = int(t.tv(1, 3, "fan_beams"))
		var step: float = deg_to_rad(t.tv(1, 3, "fan_deg"))
		dirs.clear()
		for i in n:
			dirs.append(dir.rotated((i - (n - 1) * 0.5) * step))
		per = t.tv(1, 3, "fan_mult")
	var from0: Vector2 = t.position + t.muzzle()
	var width: float = float(d["refract_width"])
	var hit: Array[Enemy] = []
	var segs: Array = []
	for bd: Vector2 in dirs:
		segs.append([from0, from0 + bd * reach])
	var ls: Array = kit.light_show_line(reach)   # 0.32 Vesper Light Show: a second beam along her last dash
	if not ls.is_empty():
		segs.append(ls)
	for sg: Array in segs:
		var from: Vector2 = sg[0]
		var to: Vector2 = sg[1]
		for e: Enemy in enemies:
			if e.dead or e.is_phased() or hit.has(e):
				continue
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, from, to)
			if q.distance_to(e.position) <= width + e.radius:
				hit.append(e)
		fx.beam(from, to, t.color(), 4.0, 0.45)
		fx.beam(from, to, Color("fff2dc"), 1.5, 0.3)
	for e: Enemy in hit:
		if has_upgrade("kaleidoscope") and not e.dead:
			e.mark_t = maxf(e.mark_t, aug.v("kaleidoscope", "mark_time"))
			e.mark_mult = maxf(e.mark_mult, aug.v("kaleidoscope", "mark_mult"))
		damage_enemy(e, float(d["refract_damage"]) * mult * per, true, e.body(), "tower", t, flags)
		fx.spark(e.body(), Color("ffd4ed"), 5, 60.0)
	fx.flash(from0, 8.0, 0.15, Color("ffd4ed"))
	Sfx.play("special_coil", 1.35)
	a34.burn(t, segs)                         # 0.34 Burning Glass
	p36.light_wall(t, power)                  # 0.36 Light Wall
	a34.refraction_chain(t, segs, power)      # 0.34 Relay Chain
	if top:
		a34.prism_chain.clear()


# ---- Spore Still
func spore_max(t: Tower) -> int:
	var add: int = a34.spore_max_add()   # 0.34 Overgrowth
	if t.lvl(1) >= 2:
		return int(t.tv(1, 2, "max_clouds")) + add
	if t.lvl(1) >= 1:
		return int(t.tv(1, 1, "max_clouds")) + add
	return int(t.def["max_clouds"]) + add


func spore_radius(t: Tower) -> float:
	return float(t.def["cloud_radius"]) * (t.tv(1, 2, "radius_mult") if t.lvl(1) >= 2 else 1.0)


func spore_life(t: Tower) -> float:
	return (float(t.def["cloud_life"]) + (t.tv(1, 1, "life_add") if t.lvl(1) >= 1 else 0.0)) * a34.spore_life_mult()


func spore_dps(t: Tower) -> float:
	return float(t.def["cloud_dps"]) * basic_damage_mult(t) * (t.tv(0, 3, "dps_mult") if t.lvl(0) >= 3 else 1.0) \
		* (tf.spore_mult() if stand_on() and not t.turret else 1.0)   # 0.43: clouds hit harder


func spore_clouds(t: Tower) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Dictionary in ground:
		if g["kind"] == "spore" and g["tw"] == t:
			out.append(g)
	return out


## Seeds a cloud (or refreshes one already there). The oldest cloud makes room past the cap.
func _spore_seed(t: Tower, pos: Vector2, from_special: bool = false) -> void:
	var r: float = spore_radius(t)
	var life: float = spore_life(t)
	var clouds: Array[Dictionary] = []
	for c0: Dictionary in spore_clouds(t):
		if not bool(c0.get("trail", false)):
			clouds.append(c0)   # 0.34 Spore Trail clouds do not count against the still's cap
	for c: Dictionary in clouds:
		if (c["pos"] as Vector2).distance_to(pos) < r * 0.8:
			c["t"] = life
			c["life"] = life
			c["v"] = spore_dps(t)
			return
	if clouds.size() >= spore_max(t):
		var oldest: Dictionary = clouds[0]
		for c2: Dictionary in clouds:
			if float(c2["t"]) < float(oldest["t"]):
				oldest = c2
		ground.erase(oldest)
	add_ground("spore", pos, r, life, spore_dps(t), t, from_special)
	var g: Dictionary = ground[ground.size() - 1]
	g["acid"] = t.lvl(0) >= 1
	g["slow"] = (t.tv(1, 2, "slow") if t.lvl(1) >= 2 else 0.0) + (aug.v("thick_fog", "slow") if has_upgrade("thick_fog") else 0.0)
	fx.dust_ring(pos, r * 0.7, 6, Color(0.72, 0.83, 0.45, 0.6))


func _spore_attack(t: Tower) -> bool:
	var r: float = t.attack_range()
	var cr: float = spore_radius(t)
	var best: Enemy = null
	var best_n: float = 0.0
	if t.target_mode != "group":
		best = mode_target(t, r, 0.0, false)   # 0.37 target modes ("Grouped" = the pick below)
	if t.target_mode == "group":
		for e: Enemy in enemies:
			if e.dead or e.is_phased() or e.is_flying() or e.position.distance_to(t.position) > r:
				continue
			var n: float = 0.0
			for o: Enemy in enemies:
				if not o.dead and not o.is_flying() and o.position.distance_to(e.position) <= cr * 1.4:
					n += 1.0
			# spread out: a foe already standing in one of this still's clouds is worth much less
			for c: Dictionary in ground:
				if c["kind"] == "spore" and c["tw"] == t and (c["pos"] as Vector2).distance_to(e.position) < float(c["r"]):
					n *= 0.25
					break
			if stand_on() and not t.turret:
				n *= tf.spore_front(t, e)   # 0.43: clouds go in front of the Still
			if n > best_n:
				best_n = n
				best = e
	if best == null:
		return false
	var lead: Vector2 = best.vel * 0.5 if not best.at_core else Vector2.ZERO
	var at: Vector2 = best.position + lead
	if at.distance_to(t.position) > r:
		at = best.position
	fx.beam(t.position + t.muzzle(), at, Color(0.72, 0.83, 0.45, 0.5), 1.5, 0.2)
	_spore_seed(t, at)
	Sfx.play("lob", 1.6, 0.1)
	return true


func _spore_touch(e: Enemy, g: Dictionary) -> void:
	if bool(g.get("acid", false)):
		e.armor_break_t = maxf(e.armor_break_t, 0.3)
	var sl: float = float(g.get("slow", 0.0))
	if sl > 0.0:
		e.slow_amt = maxf(e.slow_amt, sl)
		e.slow_t = maxf(e.slow_t, 0.2)
	if e.spore_cd <= 0.0:
		e.spore_cd = 0.5
		var tw: Tower = g["tw"] if is_instance_valid(g["tw"]) else null
		var flags: int = DMG_PIERCE_ARMOR | DMG_QUIET if bool(g.get("acid", false)) else DMG_QUIET
		var fm: float = aug.v("hay_fever", "mult") if e.is_flying() else 1.0
		damage_enemy(e, float(g["v"]) * 0.5 * fm, false, e.position, "tower", tw, flags, String(g.get("credit", "")))
		if stand_on():
			fx.puff(e.body(), Color(0.72, 0.85, 0.42, 0.7))   # 0.43: each spore tick pops


## Rot Bloom: a foe that dies in a cloud seeds a new one (seeded on the next frame, outside the ground loop).
func _spore_on_kill(e: Enemy) -> void:
	a34.spore_kill(e)        # 0.34 Spore Pods
	a34.tether_kill(e)       # 0.34 Spool Back
	if e.is_flying():
		return
	kit.popcorn(e)
	for g: Dictionary in ground:
		if g["kind"] != "spore" or not is_instance_valid(g["tw"]):
			continue
		var tw: Tower = g["tw"]
		if tw.lvl(0) >= 3 and e.position.distance_to(g["pos"]) <= float(g["r"]) + e.radius:
			_spore_pending.append({"tw": tw, "pos": e.position})
			return


func _spore_reseed_pending() -> void:
	if _spore_pending.is_empty():
		return
	var todo: Array[Dictionary] = _spore_pending.duplicate()
	_spore_pending.clear()
	for p: Dictionary in todo:
		if is_instance_valid(p["tw"]):
			_spore_seed(p["tw"], p["pos"])


## Full Bloom: every cloud of this still bursts; older clouds hit harder. Fruiting Body: they grow back.
func _special_spore(t: Tower, power: float) -> void:
	var clouds: Array[Dictionary] = spore_clouds(t)
	if clouds.is_empty() and _spore_attack(t):
		clouds = spore_clouds(t)
		clouds[0]["t"] = float(clouds[0]["life"]) * 0.5   # a fresh emergency cloud counts as half grown
	if clouds.is_empty():
		fx.text(t.position + Vector2(0, -30), "no clouds", t.color(), 7)
		p36.fairy_ring(t)
		return
	var pushed: Array[int] = []
	var hit: Array[Enemy] = []
	var bursts: Array[Dictionary] = []   # [pos, radius] of every burst (Chain Bloom)
	for c: Dictionary in clouds:
		_spore_burst(t, c, power, pushed, hit, bursts)
	# 0.34 Chain Bloom: other stills' clouds touched by a burst go off too (one step, their cooldown stays)
	if has_upgrade("chain_bloom"):
		var more: Array[Dictionary] = []
		for g: Dictionary in ground:
			if g["kind"] != "spore" or g["tw"] == t or not is_instance_valid(g["tw"]):
				continue
			for b: Dictionary in bursts:
				if (g["pos"] as Vector2).distance_to(b["pos"]) <= float(b["r"]) + float(g["r"]):
					more.append(g)
					break
		for g2: Dictionary in more:
			if ground.has(g2):
				fx.lightning([t.position + t.muzzle(), g2["pos"]] as Array[Vector2], Color("b7d474"), 0.2)
				_spore_burst(g2["tw"], g2, power * aug.v("chain_bloom", "power"), pushed, hit, bursts)
	if t.lvl(1) >= 3:
		fx.text(t.position + Vector2(0, -36), "REGROW", t.color().lightened(0.3), 7, 0.9)
	var survivors: Array[Enemy] = []
	for e3: Enemy in hit:
		if not e3.dead and not survivors.has(e3):
			survivors.append(e3)
	a34.after_bloom(t, survivors)   # 0.34 Spore Trail, Carrier
	p36.fairy_ring(t)   # 0.36 Fairy Ring
	Sfx.play("brood_pop", 0.8)


## One cloud of still `t` bursts; older clouds hit harder. Fruiting Body: it grows back.
func _spore_burst(t: Tower, c: Dictionary, power: float, pushed: Array[int], hit: Array[Enemy], bursts: Array[Dictionary]) -> void:
	var d: Dictionary = t.def
	var mult: float = power * (t.tv(0, 2, "bloom_mult") if t.lvl(0) >= 2 else 1.0)
	if has_upgrade("bloom_season"):
		mult *= aug.v("bloom_season", "mult")
	var flags: int = DMG_PIERCE_ARMOR if t.lvl(0) >= 2 else 0
	var age: float = 1.0 - clampf(float(c["t"]) / maxf(0.01, float(c["life"])), 0.0, 1.0)
	var dmg: float = float(d["bloom_damage"]) * mult * (1.0 + float(d["bloom_age_mult"]) * age)
	var pos: Vector2 = c["pos"]
	var rr: float = float(c["r"]) * float(d["bloom_radius_mult"])
	bursts.append({"pos": pos, "r": rr})
	var targets: Array[Enemy] = []
	for e: Enemy in enemies:
		if not e.dead and not e.is_phased() and e.position.distance_to(pos) <= rr + e.radius:
			targets.append(e)
	for e2: Enemy in targets:
		damage_enemy(e2, dmg, true, e2.position, "tower", t, flags)
		hit.append(e2)
	kit.backblast(targets, pushed)   # 0.32 Bracken: survivors are blown back up the lane
	fx.ring(pos, float(c["r"]) * 0.5, rr, 0.4, t.color(), 2.0)
	fx.smoke(pos, 8, Color(0.72, 0.83, 0.45, 0.5), rr * 0.5, 18.0, 3.0, 0.8)
	if t.lvl(1) >= 3 and not bool(c.get("trail", false)):
		c["t"] = float(c["life"])
	else:
		ground.erase(c)


# ---- Kite Winch
func winch_max(t: Tower) -> int:
	return int(t.tv(0, 1, "max_tethers")) if t.lvl(0) >= 1 else int(t.def["max_tethers"])


func _winch_attack(t: Tower) -> bool:
	var r: float = t.attack_range()
	# 0.32 Rook Low Hook: extra line(s) (1, Two Hooks: 2), always on a ground foe
	var extra: int = 0
	if kit.is_char("rook"):
		var want: int = int(kit.n("low_hook_lines", 1.0))
		var g: int = 0
		var hooked: bool = false
		for te: Enemy in t.tethers:
			if is_instance_valid(te) and not te.dead and not te.is_flying():
				g += 1
		while g < want:
			var gp: Enemy = null
			var gd: float = r
			for ge: Enemy in enemies:
				if ge.dead or ge.is_phased() or ge.is_flying() or t.tethers.has(ge) or (ge.tether_by != null and is_instance_valid(ge.tether_by) and ge.tether_by != t):
					continue
				var dg: float = ge.position.distance_to(t.position)
				if dg <= gd:
					gd = dg
					gp = ge
			if gp == null:
				break
			t.tethers.append(gp)
			t.tether_left.append(a34.tether_time(t))
			t.tether_uid.append(gp.uid)
			gp.tether_by = t
			t.aim = (gp.position - t.position).normalized()
			Sfx.play("swoop", 1.5, 0.15)
			g += 1
			hooked = true
		extra = mini(g, want)
		if hooked:
			return true   # throwing a line is this attack
	if t.tethers.size() - extra >= winch_max(t):
		# full: re-wind the lines it already holds
		for i in t.tether_left.size():
			t.tether_left[i] = a34.tether_time(t)
		return true
	# flyers first (the Winch grounds them), then anyone; 0.37: in the tower's target mode (was the nearest)
	var pick: Enemy = mode_target(t, r, 0.0, true, true, 0.0, null, true)
	if pick == null and stand_on() and not t.turret:
		pick = tf.winch_pick(t, r)   # 0.43: no flyer: hook the strongest ground foe
	if pick == null:
		pick = mode_target(t, r, 0.0, true, false, 0.0, null, true)
	if pick == null:
		return false
	t.tethers.append(pick)
	t.tether_left.append(a34.tether_time(t))
	t.tether_uid.append(pick.uid)
	pick.tether_by = t
	t.aim = (pick.position - t.position).normalized()
	Sfx.play("swoop", 1.5, 0.15)
	return true


func _update_winch(dt: float) -> void:
	for t: Tower in towers:
		if t.kind != "winch" or t.tethers.is_empty():
			continue
		var r: float = t.attack_range() * 1.4
		t.tether_tick -= dt
		var tick: bool = t.tether_tick <= 0.0
		if tick:
			t.tether_tick = 0.5
		var dps: float = float(t.def["tether_dps"]) * basic_damage_mult(t) * (t.tv(0, 2, "tether_mult") if t.lvl(0) >= 2 else 1.0) * a34.tether_mult()
		if stand_on() and not t.turret:
			dps *= tf.winch_mult()   # 0.43
		for i in range(t.tethers.size() - 1, -1, -1):
			var e: Enemy = t.tethers[i]
			t.tether_left[i] -= dt
			var ok: bool = is_instance_valid(e) and not e.dead and e.uid == t.tether_uid[i] and t.tether_left[i] > 0.0 \
				and e.position.distance_to(t.position) <= r
			if not ok:
				if is_instance_valid(e) and e.tether_by == t:
					e.tether_by = null
				t.tethers.remove_at(i)
				t.tether_left.remove_at(i)
				t.tether_uid.remove_at(i)
				continue
			var fly: bool = bool(e.def.get("flying", false))
			var sl: float = (t.tv(0, 2, "slow") if t.lvl(0) >= 2 else float(t.def["slow"])) if fly else float(t.def["ground_slow"])
			e.slow_amt = maxf(e.slow_amt, sl)
			e.slow_t = maxf(e.slow_t, 0.2)
			if tick:
				damage_enemy(e, dps * 0.5, false, e.body(), "tower", t, DMG_QUIET)
			if stand_on() and not t.turret:
				tf.winch_drag(t, e, dt)   # 0.43: drags a hooked ground foe back
		a34.cut_lines(t)   # 0.34 Cutting Line


## Reel In: tethered foes (Storm Reel: every flyer in range) are pulled down. Grounded foes are
## not flyers for a while (the Mortar and spore clouds reach them) and take extra damage.
func _special_winch(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	p36.kite_swarm(t, power)   # 0.36 Kite Swarm (before the reel, so the kites take untethered foes)
	var r: float = t.attack_range()
	var targets: Array[Enemy] = []
	for e: Enemy in t.tethers:
		if is_instance_valid(e) and not e.dead:
			targets.append(e)
	if t.lvl(0) >= 3:
		for e2: Enemy in enemies:
			if not e2.dead and not e2.is_phased() and e2.is_flying() and e2.position.distance_to(t.position) <= r and not targets.has(e2):
				targets.append(e2)
	if targets.is_empty():
		var f: Enemy = _nearest_enemy(t.position, r * 1.2, false, true)
		if f == null:
			f = _nearest_enemy(t.position, r, false)
		if f != null:
			targets.append(f)
	if targets.is_empty():
		fx.text(t.position + Vector2(0, -30), "nothing to reel", t.color(), 7)
		return
	var gt: float = a34.ground_time((t.tv(1, 1, "ground_time") if t.lvl(1) >= 1 else float(d["ground_time"])) * power)   # 0.34 Sky Anchor
	var gm: float = t.tv(1, 2, "ground_mult") if t.lvl(1) >= 2 else float(d["ground_mult"])
	var st: float = t.tv(0, 3, "stun") if t.lvl(0) >= 3 else float(d["reel_stun"])
	var from: Vector2 = t.position + t.muzzle()
	var grounded: int = 0
	for e3: Enemy in targets:
		fx.beam(from, e3.body(), Color("cfaf7b"), 1.5, 0.35)
		if bool(e3.def.get("flying", false)):
			e3.grounded_t = maxf(e3.grounded_t, gt)
			e3.grounded_mult = gm
			grounded += 1
			fx.text(e3.position + Vector2(0, -18), "REELED IN", t.color().lightened(0.3), 7, 0.9)
		e3.stun(st)
		fx.dust_ring(e3.position, 10.0, 8)
		if t.lvl(1) >= 3:
			var ir: float = t.tv(1, 3, "impact_radius")
			fx.ring(e3.position, 4.0, ir, 0.35, Color("d9b574"), 2.0)
			var near: Array[Enemy] = []
			for o: Enemy in enemies:
				if not o.dead and not o.is_phased() and o.position.distance_to(e3.position) <= ir + o.radius:
					near.append(o)
			for o2: Enemy in near:
				damage_enemy(o2, t.tv(1, 3, "impact_damage") * power, true, o2.position, "tower", t)
	kit.bowling_drop(t, targets, power)   # 0.32 Rook: the reeled foes skid back down the lane
	stats["reeled"] = int(stats.get("reeled", 0)) + grounded
	add_shake(juice("shake_special") * 0.5)
	Sfx.play("slam", 1.3)


# ================================================================ 0.30 Cinder Switchyard (ChatGPT twist map, jan's go)
## Two roads merge before the core. Between waves the player sets the signal lever (click a lever, or stand on
## it and press Place): wave groups marked `reserve` take that road. North is longer; on the south road,
## stopping the whole reserve packet before any of it reaches the core pays a bonus at the wave clear.

var signal_lane: int = 0
var reserve_total: int = 0
var reserve_leaked: bool = false


func is_switchyard() -> bool:
	return not Balance.SWITCHYARD.is_empty() and Balance.LANES.size() > 1


## The lever (0 north, 1 south) at point p, or -1.
func lever_at(p: Vector2) -> int:
	if not is_switchyard():
		return -1
	var levers: Array = Balance.SWITCHYARD.get("levers", [])
	for i in levers.size():
		if p.distance_to(levers[i]) <= float(Balance.SWITCHYARD.get("lever_radius", 16.0)):
			return i
	return -1


## Sets the signal (only between waves). quiet = no sound / text (new run, loading a save).
func set_signal(lane: int, quiet: bool = false) -> void:
	if not is_switchyard():
		signal_lane = 0
		return
	if not quiet and state != State.BUILD:
		return
	var changed: bool = lane != signal_lane
	signal_lane = clampi(lane, 0, Balance.LANES.size() - 1)
	var floors: Array = Balance.SWITCHYARD.get("floors", [])
	if signal_lane < floors.size() and Balance.FLOOR != String(floors[signal_lane]):
		Balance.FLOOR = String(floors[signal_lane])
		if arena != null:
			arena.load_floor()
	if not quiet:
		var lv: Vector2 = Balance.SWITCHYARD["levers"][signal_lane]
		fx.dust_ring(lv, 10.0, 6)
		Sfx.play("place" if changed else "denied", 0.8)


func reserve_bonus_value() -> int:
	var sy: Dictionary = Balance.SWITCHYARD
	return int(sy.get("bonus_base", 0)) + int(sy.get("bonus_per_wave", 0)) * wave_index


func _reserve_bonus() -> int:
	if not is_switchyard() or reserve_total <= 0 or signal_lane != 1:
		return 0
	if reserve_leaked:
		fx.text(Balance.CORE_POS + Vector2(0, -40), "RESERVE GOT THROUGH", Color("ff9a8a"), 8, 1.6)
		return 0
	var b: int = reserve_bonus_value()
	stats["reserve_bonus"] = int(stats.get("reserve_bonus", 0)) + b
	banner("RESERVE STOPPED +%d gold" % b, 2.0)
	return b


## A tower may not stand so close to a lever that its body would cover it.
func lever_near(p: Vector2, _ignore: Tower = null) -> bool:
	for lv: Vector2 in Balance.SWITCHYARD.get("levers", []):
		if p.distance_to(lv) < float(Balance.SWITCHYARD.get("lever_radius", 16.0)) + Balance.TOWER_RADIUS:
			return true
	return false


# ================================================================ 0.30 Tidemill Floodway (ChatGPT twist map, jan's go)
## Two low shelves take turns flooding. Halfway through every wave (swap_at x the last spawn time) the gates
## swap, warned warn_time seconds ahead. Towers on the flooded shelf pause (no basic attacks, no specials) until
## it drains; nothing can be built on it. The runner can always cross.

var flood_side: int = 0          # which shelf is under water (0 west, 1 east)
var flood_swap_t: float = -1.0   # wave time of this wave's swap (-1: none / done)
var flood_warned: bool = false


func is_floodway() -> bool:
	return not Balance.FLOODWAY.is_empty()


func flood_shelf(i: int) -> PackedVector2Array:
	return PackedVector2Array(Balance.FLOODWAY["shelves"][i])


func on_flooded_shelf(p: Vector2) -> bool:
	return is_floodway() and Geometry2D.is_point_in_polygon(p, flood_shelf(flood_side))


func shelf_name(i: int) -> String:
	return String((Balance.FLOODWAY.get("names", ["WEST SHELF", "EAST SHELF"]) as Array)[i])


func set_flood(side: int, quiet: bool = false) -> void:
	if not is_floodway():
		flood_side = 0
		return
	flood_side = clampi(side, 0, 1)
	var floors: Array = Balance.FLOODWAY.get("floors", [])
	if flood_side < floors.size() and Balance.FLOOR != String(floors[flood_side]):
		Balance.FLOOR = String(floors[flood_side])
		if arena != null:
			arena.load_floor()
	for t: Tower in towers:
		var was: bool = t.flooded
		t.flooded = on_flooded_shelf(t.position)
		if not quiet and t.flooded and not was:
			fx.ring(t.position, 4.0, 22.0, 0.5, Color("8fc3d6"), 2.0)
	if not quiet:
		banner("The gates swap: %s floods, %s drains" % [shelf_name(flood_side), shelf_name(1 - flood_side)], 2.5)
		add_shake(2.0)
		Sfx.play("boom", 0.6)


func _flood_wave_start() -> void:
	flood_warned = false
	flood_swap_t = -1.0
	if not is_floodway() or spawn_queue.is_empty():
		return
	var last: float = float(spawn_queue[spawn_queue.size() - 1]["t"])
	flood_swap_t = maxf(8.0, last * float(Balance.FLOODWAY.get("swap_at", 0.5)))


func _update_flood() -> void:
	if flood_swap_t < 0.0:
		return
	var warn: float = float(Balance.FLOODWAY.get("warn_time", 6.0))
	if not flood_warned and wave_time >= flood_swap_t - warn:
		flood_warned = true
		banner("%s floods in %d s! Towers there will stop." % [shelf_name(1 - flood_side), int(warn)], 2.5)
		Sfx.play("sting_elite", 0.8)
	if wave_time >= flood_swap_t:
		flood_swap_t = -1.0
		set_flood(1 - flood_side)


# ================================================================ 0.31 Waystone Divide
# A linked pair of stones (arena table `waystones`): during a wave, dashing into one carries the runner to the
# other. The pair shares a cooldown, and the arrival stone must be left and entered again before it warps back.
# The warp is a jump in position after the runner's move, so no zone along the skipped route fires.
var warp_cd: float = 0.0        # shared cooldown left
var warp_block: int = -1         # the stone the runner arrived at (no warp from it until the runner leaves it)
var warp_count: int = 0          # warps this run (stats / tests)
var warp_flash: float = 0.0      # looks: the blink after a warp


func is_waystone() -> bool:
	return not Balance.WAYSTONES.is_empty()


func waystone(i: int) -> Vector2:
	return Balance.WAYSTONES["points"][i]


func waystone_radius() -> float:
	return float(Balance.WAYSTONES.get("radius", 16.0))


func waystone_at(p: Vector2, pad: float = 0.0) -> int:
	if not is_waystone():
		return -1
	for i in 2:
		if p.distance_to(waystone(i)) <= waystone_radius() + pad:
			return i
	return -1


func reset_waystones() -> void:
	warp_cd = 0.0
	warp_block = -1
	warp_flash = 0.0


func _update_waystones(dt: float) -> void:
	if not is_waystone():
		return
	warp_cd = maxf(0.0, warp_cd - dt)
	warp_flash = maxf(0.0, warp_flash - dt)
	if not player.is_active():
		return
	var here: int = waystone_at(player.position)
	if warp_block >= 0 and here != warp_block:
		warp_block = -1
	if here < 0 or here == warp_block or warp_cd > 0.0 or not player.is_dashing():
		return
	warp_runner(here)


## Carry the runner from stone `from` to the other one (the dash keeps going out of the arrival stone).
func warp_runner(from: int) -> void:
	var to: int = 1 - from
	var a: Vector2 = player.position
	var off: Vector2 = player.position - waystone(from)
	player.position = waystone(to) + off.limit_length(waystone_radius() * 0.5)
	player.trail.clear()
	player.cliff_move = ""
	player.cliff_h = 0.0
	player._vault_extra = 0.0
	warp_cd = float(Balance.WAYSTONES.get("cooldown", 6.0))
	warp_block = to
	warp_count += 1
	warp_flash = float(Balance.WAYSTONES.get("warp_time", 0.18))
	var col: Color = Color("80e1d7")
	fx.ring(a, 4.0, 26.0, 0.35, col, 2.0)
	fx.ring(player.position, 26.0, 4.0, 0.35, col, 2.0)
	fx.dust_ring(player.position, 12.0, 8, Color(0.5, 0.88, 0.84, 0.6))
	Sfx.play("relay", 0.9)
