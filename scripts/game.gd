class_name Game
extends Node2D
## Relay Run main controller: run state machine, waves, combat resolution,
## tower specials and upgrade effects. Numbers come from Balance (balance.gd).

enum State { TITLE, AUGMENT, BUILD, WAVE, DRAFT, VICTORY, DEFEAT }

static var skip_title: bool = false

var state: State = State.TITLE
var paused: bool = false
var wave_index: int = 0
var core_hp: float = 100.0
var core_flash: float = 0.0
var run_time: float = 0.0
var wave_time: float = 0.0
var end_t: float = 0.0

var player: Player
var arena: Arena
var hud: Hud
var fx: Fx
var aug: Augments
var augment_options: Array[String] = []
var forced_augment: String = "-"   # tests: "-" = normal pick, "" = none, or an augment id
var player_in_zone: bool = false
var world: Node2D
var towers: Array[Tower] = []
var enemies: Array[Enemy] = []
var bolts: Array[Bolt] = []
var shells: Array[Shell] = []
var spawn_queue: Array[Dictionary] = []

var upgrades: Array[String] = []
var draft_options: Array[String] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hunter_spawn_i: int = 0

var selected_kind: String = "ballista"
var hover_spot: int = -1
var drag_tower: Tower = null
var drag_start: Vector2 = Vector2.ZERO
var drag_moved: bool = false

var banner_text: String = ""
var banner_t: float = 0.0
var shake: float = 0.0
var core_sfx_t: float = 0.0

# upgrade trackers
var outside_time: float = 0.0
var dead_run_charged: bool = false
var haul_dist: float = 0.0
var trip_anchor: Tower = null
var trip_others: Array[Tower] = []

var stats: Dictionary = {"kills": 0, "specials": 0, "marks_cashed": 0, "ko": 0, "hits_taken": 0, "relays": 0, "core_damage_by_wave": [], "core_damage_by_source": {}, "player_damage": 0.0, "tower_damage": 0.0}

# autopilot / tests hook in here (see autopilot.gd)
var bot_active: bool = false
var bot_move: Vector2 = Vector2.ZERO
var bot_dash: bool = false

var _cam: Camera2D


func _ready() -> void:
	_setup_input()
	rng.randomize()
	core_hp = Balance.CORE_HP
	world = Node2D.new()
	add_child(world)
	arena = Arena.new()
	arena.game = self
	world.add_child(arena)
	player = Player.new()
	player.setup(self)
	world.add_child(player)
	aug = Augments.new()
	aug.game = self
	world.add_child(aug)
	fx = Fx.new()
	world.add_child(fx)
	_cam = Camera2D.new()
	_cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(_cam)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--autopilot") or a.begins_with("--test"):
			var ap: Node = load("res://scripts/autopilot.gd").new()
			ap.set("game", self)
			ap.set("arg", a)
			add_child(ap)
			bot_active = true
			if a.begins_with("--test"):
				forced_augment = ""
		if a.begins_with("--augment="):
			forced_augment = a.split("=")[1]
	if skip_title or (bot_active and not "--test=title" in args):
		_start_run()


func _setup_input() -> void:
	var map: Dictionary = {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"dash": [KEY_SPACE, KEY_SHIFT], "start": [KEY_ENTER, KEY_KP_ENTER],
		"restart": [KEY_R], "pause": [KEY_ESCAPE], "mute": [KEY_M],
		"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3], "slot_4": [KEY_4],
		"remove": [KEY_X],
	}
	for action: String in map.keys():
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in map[action]:
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


# ================================================================ helpers
static func distance_to_lanes(p: Vector2) -> float:
	var best: float = INF
	for lane: Array in Balance.LANES:
		for i in lane.size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1])
			best = minf(best, p.distance_to(q))
	return best


func has_upgrade(id: String) -> bool:
	return upgrades.has(id)


func tower_at_spot(i: int) -> Tower:
	for t: Tower in towers:
		if t.spot == i:
			return t
	return null


func get_move_input() -> Vector2:
	if bot_active:
		return bot_move
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func wants_dash() -> bool:
	if bot_active:
		var d: bool = bot_dash
		bot_dash = false
		return d
	return Input.is_action_just_pressed("dash")


func banner(s: String, dur: float = 2.0) -> void:
	banner_text = s
	banner_t = dur


func long_haul_bonus() -> float:
	if not has_upgrade("long_haul"):
		return 0.0
	var u: Dictionary = Balance.UPGRADES["long_haul"]
	return minf(float(u["max"]), float(u["per_100px"]) * haul_dist / 100.0)


# ================================================================ run flow
func _start_run() -> void:
	wave_index = 0
	if forced_augment != "-":
		aug.id = forced_augment
		state = State.BUILD
		banner("Place up to 3 towers, then press ENTER", 3.0)
		return
	# offer AUGMENT_CHOICES random starting augments
	var pool: Array[String] = []
	for id: String in Balance.AUGMENTS.keys():
		pool.append(id)
	augment_options.clear()
	for i in mini(Balance.AUGMENT_CHOICES, pool.size()):
		var j: int = rng.randi_range(0, pool.size() - 1)
		augment_options.append(pool[j])
		pool.remove_at(j)
	state = State.AUGMENT


func pick_augment(i: int) -> void:
	if state != State.AUGMENT or i < 0 or i >= augment_options.size():
		return
	aug.id = augment_options[i]
	augment_options.clear()
	Sfx.play("pick")
	state = State.BUILD
	banner("%s! Place up to 3 towers, then ENTER" % aug.display_name(), 3.0)


func start_wave() -> void:
	if state != State.BUILD:
		return
	if towers.is_empty():
		banner("Place at least one tower first", 1.5)
		Sfx.play("denied")
		return
	state = State.WAVE
	wave_time = 0.0
	spawn_queue.clear()
	var w: Dictionary = Balance.WAVES[wave_index]
	for g: Dictionary in w["groups"]:
		var lanes: Array[int] = []
		var lane_v: int = int(g["lane"])
		if lane_v == 2:
			lanes = [0, 1]
		else:
			lanes = [lane_v]
		for i in int(g["count"]):
			for l: int in lanes:
				spawn_queue.append({"t": float(g["t"]) + i * float(g["gap"]), "type": g["type"], "lane": l})
	spawn_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	for t: Tower in towers:
		t.cooldown = 0.0
		t.attack_timer = 0.5
		t.player_inside = player.position.distance_to(t.position) <= Balance.ZONE_RADIUS
	trip_anchor = null
	trip_others.clear()
	aug.reset_wave()
	outside_time = 0.0
	haul_dist = 0.0
	banner("WAVE %d  -  %s" % [wave_index + 1, w["name"]], 2.5)
	Sfx.play("wave_start")
	stats["core_damage_by_wave"].append(0.0)


func _wave_cleared() -> void:
	Sfx.play("wave_clear")
	bolts_clear()
	fx.clear()
	for t: Tower in towers:
		t.fire_flash = 0.0
		t.special_flash = 0.0
		t.denied_flash = 0.0
		t.cooldown = 0.0
	wave_index += 1
	player.hp = player.max_hp
	if wave_index >= Balance.WAVES.size():
		_end(true)
		return
	_roll_draft()
	state = State.DRAFT


func _roll_draft() -> void:
	var pool: Array[String] = []
	for id: String in Balance.UPGRADES.keys():
		if not upgrades.has(id):
			pool.append(id)
	draft_options.clear()
	for i in mini(Balance.DRAFT_SIZE, pool.size()):
		var j: int = rng.randi_range(0, pool.size() - 1)
		draft_options.append(pool[j])
		pool.remove_at(j)


func pick_upgrade(i: int) -> void:
	if state != State.DRAFT or i < 0 or i >= draft_options.size():
		return
	var id: String = draft_options[i]
	upgrades.append(id)
	Sfx.play("pick")
	draft_options.clear()
	state = State.BUILD
	banner("%s acquired! Rearrange towers, then ENTER" % Balance.UPGRADES[id]["name"], 3.0)


func _end(won: bool) -> void:
	state = State.VICTORY if won else State.DEFEAT
	end_t = 0.0
	Sfx.play("victory" if won else "defeat")
	shake = 6.0


func restart() -> void:
	Game.skip_title = true
	get_tree().reload_current_scene()


func bolts_clear() -> void:
	for b: Bolt in bolts:
		b.queue_free()
	bolts.clear()
	for s: Shell in shells:
		s.queue_free()
	shells.clear()


# ================================================================ build phase
func place_tower(kind: String, spot: int) -> bool:
	var existing: Tower = tower_at_spot(spot)
	if existing != null:
		if existing.kind != kind:
			existing.set_kind(kind)
			Sfx.play("place")
			fx.ring(existing.position, 4.0, 20.0, 0.3, existing.color())
			return true
		return false
	if towers.size() >= Balance.MAX_TOWERS:
		banner("Max %d towers - drag one to move it" % Balance.MAX_TOWERS, 1.5)
		Sfx.play("denied")
		return false
	var t: Tower = Tower.new()
	t.setup(self, kind, spot)
	world.add_child(t)
	towers.append(t)
	Sfx.play("place")
	fx.ring(t.position, 4.0, 20.0, 0.3, t.color())
	_unstick_player()
	return true


func remove_tower(t: Tower) -> void:
	towers.erase(t)
	t.queue_free()
	Sfx.play("remove")


func move_tower(t: Tower, spot: int) -> void:
	var other: Tower = tower_at_spot(spot)
	if other == t:
		return
	if other != null:
		other.move_to_spot(t.spot)
	t.move_to_spot(spot)
	Sfx.play("place")
	_unstick_player()


func _unstick_player() -> void:
	for t: Tower in towers:
		if player.position.distance_to(t.position) < Balance.TOWER_RADIUS + player.radius:
			player.position = t.position + Vector2(0, Balance.TOWER_RADIUS + player.radius + 2.0)


func _spot_at(p: Vector2, r: float = 14.0) -> int:
	for i in Balance.BUILD_SPOTS.size():
		if p.distance_to(Balance.BUILD_SPOTS[i]) <= r:
			return i
	return -1


# ================================================================ input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		Sfx.muted = not Sfx.muted
	match state:
		State.TITLE:
			if event.is_action_pressed("start") or event.is_action_pressed("dash") or (event is InputEventMouseButton and event.pressed):
				_start_run()
		State.VICTORY, State.DEFEAT:
			if end_t > 0.8 and (event.is_action_pressed("restart") or event.is_action_pressed("start")):
				restart()
		State.AUGMENT:
			for i in 3:
				if event.is_action_pressed("slot_%d" % (i + 1)):
					pick_augment(i)
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp0: Vector2 = get_global_mouse_position()
				for i in augment_options.size():
					if hud.draft_card_rect(i).has_point(mp0):
						pick_augment(i)
						break
		State.DRAFT:
			for i in 3:
				if event.is_action_pressed("slot_%d" % (i + 1)):
					pick_upgrade(i)
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var mp: Vector2 = get_global_mouse_position()
				for i in draft_options.size():
					if hud.draft_card_rect(i).has_point(mp):
						pick_upgrade(i)
						break
		State.BUILD, State.WAVE:
			if event.is_action_pressed("pause"):
				paused = not paused
				return
			if paused:
				if event.is_action_pressed("restart"):
					restart()
				return
			if state == State.BUILD:
				_build_input(event)


func _build_input(event: InputEvent) -> void:
	if event.is_action_pressed("start"):
		start_wave()
		return
	for i in 4:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			selected_kind = Balance.TOWER_ORDER[i]
			# keyboard placement: stand on a spot and press 1-4
			var ps: int = _spot_at(player.position, 18.0)
			if ps >= 0:
				place_tower(selected_kind, ps)
	if event.is_action_pressed("remove"):
		var ps2: int = _spot_at(player.position, 18.0)
		if ps2 >= 0 and tower_at_spot(ps2) != null:
			remove_tower(tower_at_spot(ps2))
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var mp: Vector2 = get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			for i in 4:
				if hud.build_card_rect(i).has_point(mp):
					selected_kind = Balance.TOWER_ORDER[i]
					Sfx.play("place", 1.5)
					return
			var s: int = _spot_at(mp)
			if s >= 0:
				var t: Tower = tower_at_spot(s)
				if t != null:
					drag_tower = t
					drag_start = mp
					drag_moved = false
				else:
					place_tower(selected_kind, s)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and drag_tower != null:
			var s2: int = _spot_at(mp)
			if drag_moved:
				if s2 >= 0 and s2 != drag_tower.spot:
					move_tower(drag_tower, s2)
				else:
					drag_tower.move_to_spot(drag_tower.spot)
			else:
				place_tower(selected_kind, drag_tower.spot)
			drag_tower = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var s3: int = _spot_at(mp)
			if s3 >= 0 and tower_at_spot(s3) != null:
				remove_tower(tower_at_spot(s3))
	if event is InputEventMouseMotion and drag_tower != null:
		var mp2: Vector2 = get_global_mouse_position()
		if mp2.distance_to(drag_start) > 4.0:
			drag_moved = true
		drag_tower.position = mp2


# ================================================================ main loop
func _process(delta: float) -> void:
	var dt: float = minf(delta, 1.0 / 30.0)
	banner_t = maxf(0.0, banner_t - dt)
	core_flash = maxf(0.0, core_flash - dt)
	core_sfx_t = maxf(0.0, core_sfx_t - dt)
	shake = maxf(0.0, shake - dt * 20.0)
	_cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if shake > 0.0 else Vector2.ZERO
	if state == State.BUILD and not paused:
		hover_spot = _spot_at(get_global_mouse_position())
	else:
		hover_spot = -1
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
	if state == State.BUILD:
		player.update(dt)
		for t: Tower in towers:
			t.queue_redraw()
		fx.update(dt)
		return
	_update_wave(dt)


func _update_wave(dt: float) -> void:
	run_time += dt
	wave_time += dt
	while not spawn_queue.is_empty() and float(spawn_queue[0]["t"]) <= wave_time:
		var e: Dictionary = spawn_queue.pop_front()
		_spawn(String(e["type"]), int(e["lane"]))
	player.update(dt)
	_update_zones(dt)
	aug.update(dt, player_in_zone)
	for t: Tower in towers:
		t.update(dt)
	for e: Enemy in enemies:
		if not e.dead:
			e.update(dt)
	for b: Bolt in bolts:
		if not b.dead:
			b.update(dt)
	for s: Shell in shells:
		if not s.dead:
			s.update(dt)
	fx.update(dt)
	_cleanup()
	if core_hp <= 0.0:
		core_hp = 0.0
		_end(false)
		return
	if spawn_queue.is_empty() and enemies.is_empty():
		_wave_cleared()


func _cleanup() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].dead:
			enemies[i].queue_free()
			enemies.remove_at(i)
	for i in range(bolts.size() - 1, -1, -1):
		if bolts[i].dead:
			bolts[i].queue_free()
			bolts.remove_at(i)
	for i in range(shells.size() - 1, -1, -1):
		if shells[i].dead:
			shells[i].queue_free()
			shells.remove_at(i)


func _spawn(kind: String, lane: int) -> Enemy:
	var e: Enemy = Enemy.new()
	var sp: Vector2 = Balance.HUNTER_SPAWNS[hunter_spawn_i % Balance.HUNTER_SPAWNS.size()]
	if String(Balance.ENEMIES[kind]["role"]) == "hunter":
		hunter_spawn_i += 1
	e.setup(self, kind, lane, sp)
	if state == State.WAVE and wave_index < Balance.WAVES.size():
		e.max_hp *= float(Balance.WAVES[wave_index].get("hp_mult", 1.0))
		e.hp = e.max_hp
	world.add_child(e)
	enemies.append(e)
	return e


# ================================================================ zones & specials
func _update_zones(dt: float) -> void:
	var any_inside: bool = false
	for t: Tower in towers:
		var inside: bool = player.is_active() and player.position.distance_to(t.position) <= Balance.ZONE_RADIUS
		if inside:
			any_inside = true
		if inside and not t.player_inside:
			_on_zone_enter(t)
		t.player_inside = inside
	player_in_zone = any_inside
	if player.is_active():
		haul_dist += player.distance_moved
	# Dead Run: time spent outside every activation zone charges the next special
	if has_upgrade("dead_run") and not dead_run_charged:
		if any_inside or not player.is_active():
			outside_time = 0.0
		else:
			outside_time += dt
			if outside_time >= float(Balance.UPGRADES["dead_run"]["time"]):
				dead_run_charged = true
				fx.text(player.position + Vector2(0, -12), "DEAD RUN READY", Color("ffd84a"), 8, 1.0)
				Sfx.play("ready", 0.8)


func _on_zone_enter(t: Tower) -> void:
	if t.is_ready():
		trigger_special(t)
	else:
		t.denied_flash = 0.4
		Sfx.play("denied", 1.0, 0.2)


func special_cooldown_mult(t: Tower) -> float:
	var m: float = 1.0
	if has_upgrade("tight_circuit"):
		for o: Tower in towers:
			if o != t and o.position.distance_to(t.position) <= Balance.TIGHT_CIRCUIT_DIST:
				m *= float(Balance.UPGRADES["tight_circuit"]["cd_mult"])
				break
	return m


func attack_interval_mult(t: Tower) -> float:
	if has_upgrade("lane_watch") and t.lane_side:
		return float(Balance.UPGRADES["lane_watch"]["rate_mult"])
	return 1.0


func trigger_special(t: Tower) -> void:
	var power: float = 1.0
	var tags: Array[String] = []
	var dashed: bool = player.is_dashing()
	if has_upgrade("close_quarters") and t.near_core:
		power += float(Balance.UPGRADES["close_quarters"]["power"])
		tags.append("CLOSE QUARTERS")
	if has_upgrade("dead_run") and dead_run_charged:
		power += float(Balance.UPGRADES["dead_run"]["power"])
		dead_run_charged = false
		tags.append("DEAD RUN")
	var haul: float = long_haul_bonus()
	if haul >= 0.05:
		power += haul
		tags.append("HAUL +%d%%" % int(haul * 100.0))
	if has_upgrade("slipstream") and dashed:
		power += float(Balance.UPGRADES["slipstream"]["power"])
		tags.append("SLIPSTREAM")
	haul_dist = 0.0
	outside_time = 0.0

	match t.kind:
		"ballista": _special_ballista(t, power)
		"bell": _special_bell(t, power)
		"mortar": _special_bombard(t, power)
		"coil": _special_coil(t, power)

	var cd: float = float(t.def["special_cd"]) * special_cooldown_mult(t)
	if has_upgrade("slipstream") and dashed:
		cd *= float(Balance.UPGRADES["slipstream"]["cd_mult"])
	t.cooldown = cd
	t.cooldown_total = cd
	t.special_flash = 0.25
	t.specials_fired += 1
	aug.line_tower = t
	stats["specials"] = int(stats["specials"]) + 1
	shake = maxf(shake, 2.5)
	fx.ring(t.position, Balance.ZONE_RADIUS, Balance.ZONE_RADIUS + 14.0, 0.35, t.color(), 2.0)
	for i in tags.size():
		fx.text(t.position + Vector2(0, -26 - i * 9), tags[i], Color("c8b8ff"), 7, 1.1, 14.0)
	_return_trip(t)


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


func _special_ballista(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	# aim where the fan hits the most foes; marked foes count triple so Bell -> Ballista combos land
	var dir: Vector2 = Vector2.ZERO
	var best_score: float = 0.0
	var reach: float = float(d["range"]) * 1.4
	var half_fan: float = deg_to_rad(float(d["volley_spread_deg"])) * (int(d["volley_count"]) - 1) * 0.5 + 0.08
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
	t.aim = dir
	var n: int = int(d["volley_count"])
	var spread: float = deg_to_rad(float(d["volley_spread_deg"]))
	var volley_hits: Array[int] = []
	for i in n:
		var a: float = (i - (n - 1) * 0.5) * spread
		var b: Bolt = Bolt.new()
		b.setup(self, t.position + dir * 8.0, dir.rotated(a), float(d["volley_speed"]), float(d["volley_damage"]) * power, true, 520.0, volley_hits)
		world.add_child(b)
		bolts.append(b)
	Sfx.play("special_ballista")


func _special_bell(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var radius: float = float(d["mark_radius"]) * (1.0 + 0.25 * (power - 1.0))
	var mult: float = 1.0 + (float(d["mark_mult"]) - 1.0) * power
	var marked: int = 0
	for e: Enemy in enemies:
		if e.dead or e.position.distance_to(t.position) > radius:
			continue
		e.mark_t = float(d["mark_time"])
		e.mark_mult = mult
		e.slow_amt = maxf(e.slow_amt, float(d["mark_slow"]))
		e.slow_t = maxf(e.slow_t, float(d["mark_slow_time"]))
		marked += 1
	fx.ring(t.position, 10.0, radius, 0.6, Color("ff4fd8"), 3.0)
	fx.ring(t.position, 6.0, radius * 0.7, 0.45, Color("f4d24a"), 2.0)
	fx.text(t.position + Vector2(0, -18), "MARKED x%d" % marked if marked > 0 else "no targets", Color("ff4fd8"), 8, 1.0)
	Sfx.play("special_bell")


## Lane Bombardment: near-instant shells on the biggest enemy groups anywhere on the map.
func _special_bombard(t: Tower, power: float) -> void:
	var d: Dictionary = t.def
	var aoe: float = float(d["bombard_aoe"]) * (1.0 + 0.2 * (power - 1.0))
	var centers: Array[Vector2] = bombard_targets(int(d["bombard_shells"]), float(d["bombard_aoe"]))
	if centers.is_empty():
		fx.text(t.position + Vector2(0, -18), "no targets", Color("e8665a"), 8, 1.0)
	for c: Vector2 in centers:
		var s: Shell = Shell.new()
		s.setup(self, t.position, c, float(d["bombard_fall"]), float(d["bombard_damage"]) * power, aoe, true)
		s.drop = true
		world.add_child(s)
		shells.append(s)
	fx.ring(t.position, 8.0, 40.0, 0.3, Color("e8665a"), 2.0)
	Sfx.play("special_mortar")


## Greedy pick of the densest enemy clusters, at least one blast radius apart.
func bombard_targets(count: int, aoe: float) -> Array[Vector2]:
	var scored: Array[Array] = []
	for e: Enemy in enemies:
		if e.dead:
			continue
		var n: int = 0
		for o: Enemy in enemies:
			if not o.dead and o.position.distance_to(e.position) <= aoe:
				n += 1
		scored.append([n, e])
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
	var jumps: int = int(d["chain_jumps"]) + int((power - 1.0) * 3.0)
	var dmg: float = float(d["chain_damage"]) * power
	var first: Enemy = _nearest_enemy(player.position, float(d["chain_start_range"]), false)
	var pts: Array[Vector2] = [t.position, player.position]
	if first == null:
		fx.ring(player.position, 6.0, float(d["chain_start_range"]), 0.4, Color("5ad2ff"), 1.0)
		fx.lightning(pts, Color("5ad2ff"))
		fx.text(player.position + Vector2(0, -14), "no targets", Color("5ad2ff"), 7)
		Sfx.play("zap", 0.7)
		return
	var hit: Array[Enemy] = []
	var cur: Enemy = first
	while cur != null and hit.size() < jumps:
		hit.append(cur)
		pts.append(cur.position)
		var nxt: Enemy = null
		var best: float = float(d["chain_range"])
		for e: Enemy in enemies:
			if e.dead or hit.has(e):
				continue
			var dist: float = e.position.distance_to(cur.position)
			if dist <= best:
				best = dist
				nxt = e
		cur = nxt
	for e: Enemy in hit:
		damage_enemy(e, dmg, true, e.position)
	fx.lightning(pts, Color("5ad2ff"), 0.35)
	Sfx.play("special_coil")


# ================================================================ basic attacks
func tower_basic_attack(t: Tower) -> bool:
	var d: Dictionary = t.def
	var dmg_mult: float = 1.0
	if has_upgrade("lane_watch") and t.lane_side:
		dmg_mult = float(Balance.UPGRADES["lane_watch"]["dmg_mult"])
	match t.kind:
		"ballista":
			var target: Enemy = _furthest_lane_enemy(t.position, float(d["range"]))
			if target == null:
				target = _nearest_enemy(t.position, float(d["range"]), false)
			if target == null:
				return false
			var dir: Vector2 = (target.position + target.vel * 0.15 - t.position).normalized()
			t.aim = dir
			var b: Bolt = Bolt.new()
			b.setup(self, t.position + dir * 6.0, dir, float(d["bolt_speed"]), float(d["damage"]) * dmg_mult, false, float(d["range"]) + 20.0)
			world.add_child(b)
			bolts.append(b)
			Sfx.play("shoot", randf_range(0.95, 1.05), 0.06)
			return true
		"bell":
			var any: bool = false
			for e: Enemy in enemies:
				if not e.dead and e.position.distance_to(t.position) <= float(d["pulse_radius"]):
					e.slow_amt = maxf(e.slow_amt, float(d["slow"]))
					e.slow_t = maxf(e.slow_t, float(d["slow_time"]))
					any = true
			if any:
				fx.ring(t.position, 6.0, float(d["pulse_radius"]), 0.5, Color("f4d24a", 0.7), 1.0)
				Sfx.play("pulse", 1.0, 0.2)
			return any
		"mortar":
			var best: Enemy = null
			var best_n: int = 0
			for e: Enemy in enemies:
				if e.dead:
					continue
				var dist: float = e.position.distance_to(t.position)
				if dist > float(d["range"]) or dist < float(d["min_range"]):
					continue
				var n: int = 0
				for o: Enemy in enemies:
					if not o.dead and o.position.distance_to(e.position) <= float(d["aoe"]):
						n += 1
				if not e.is_hunter():
					n += 1   # prefer lane groups: they stand still long enough to be hit
				if n > best_n:
					best_n = n
					best = e
			if best == null:
				return false
			var lead: Vector2 = best.vel * float(d["flight"]) * 0.8 if not best.at_core else Vector2.ZERO
			var s: Shell = Shell.new()
			s.setup(self, t.position, best.position + lead, float(d["flight"]), float(d["damage"]) * dmg_mult, float(d["aoe"]), false)
			world.add_child(s)
			shells.append(s)
			Sfx.play("lob", 1.0, 0.1)
			return true
		"coil":
			var target2: Enemy = _nearest_enemy(t.position, float(d["range"]), false)
			if target2 == null:
				return false
			damage_enemy(target2, float(d["damage"]) * dmg_mult, false, target2.position)
			var pts: Array[Vector2] = [t.position + Vector2(0, -9), target2.position]
			fx.lightning(pts, Color("5ad2ff"), 0.12)
			Sfx.play("zap", randf_range(0.9, 1.2), 0.08)
			return true
	return false


func _nearest_enemy(p: Vector2, max_range: float, lane_only: bool) -> Enemy:
	var best: Enemy = null
	var bd: float = max_range
	for e: Enemy in enemies:
		if e.dead or (lane_only and e.is_hunter()):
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
		if e.dead or e.is_hunter():
			continue
		if e.position.distance_to(p) > max_range:
			continue
		var prog: float = e.progress + (10000.0 if e.at_core else 0.0)
		if prog > bp:
			bp = prog
			best = e
	return best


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
func damage_enemy(e: Enemy, amount: float, special: bool, at: Vector2, source: String = "tower") -> float:
	if e.dead:
		return 0.0
	var dmg: float = amount
	var cashed: bool = false
	if special and e.mark_t > 0.0:
		dmg *= e.mark_mult
		e.mark_t = 0.0
		cashed = true
		stats["marks_cashed"] = int(stats["marks_cashed"]) + 1
		Sfx.play("mark_pop", randf_range(0.95, 1.1), 0.05)
	if special and e.is_hunter() and has_upgrade("hot_pursuit"):
		dmg *= float(Balance.UPGRADES["hot_pursuit"]["mult"])
		e.stun_t = float(Balance.UPGRADES["hot_pursuit"]["stun"])
	var armor: float = float(e.def["armor"])
	var raw: float = dmg
	dmg = maxf(1.0, dmg - armor)
	e.hp -= dmg
	var key: String = "player_damage" if source == "player" else "tower_damage"
	stats[key] = float(stats[key]) + minf(dmg, dmg + e.hp)
	e.flash_t = 0.06 if special else 0.04
	var col: Color = Color.WHITE
	var size: int = 7
	if special:
		col = Color("ffd84a")
		size = 9
	if cashed:
		col = Color("ff4fd8")
		size = 11
	if source == "player":
		col = Color("9ff0ff")
	if armor > 0.0 and raw - dmg >= raw * 0.4:
		col = Color("8a90a8")   # armour soaked most of it: read as "use bursts here"
	fx.text(e.position + Vector2(0, -8), str(roundi(dmg)), col, size, 0.6 if not special else 0.9)
	fx.spark(at, col if special else Color("fff1b8"), 6 if special else 3)
	if cashed:
		fx.ring(e.position, 3.0, 16.0, 0.3, Color("ff4fd8"), 2.0)
	if e.is_hunter():
		e.vel += (e.position - at).normalized() * (80.0 if special else 25.0)
	Sfx.play("hit", randf_range(0.85, 1.15), 0.04)
	if e.hp <= 0.0:
		_kill(e)
	return dmg


func _kill(e: Enemy) -> void:
	e.dead = true
	stats["kills"] = int(stats["kills"]) + 1
	fx.spark(e.position, Color("ffffff"), 8, 80.0)
	fx.ring(e.position, 2.0, e.radius + 8.0, 0.25, Color(1, 1, 1, 0.8), 1.0)
	Sfx.play("kill", randf_range(0.9, 1.1), 0.05)
	if e.kind == "heavy":
		shake = maxf(shake, 4.0)


func explode_shell(s: Shell) -> void:
	for e: Enemy in enemies:
		if not e.dead and e.position.distance_to(s.target) <= s.aoe + e.radius:
			damage_enemy(e, s.damage, s.special, s.target, s.source)
	fx.ring(s.target, 4.0, s.aoe, 0.35, Color("ff9a5a"), 3.0 if s.special else 2.0)
	fx.spark(s.target, Color("ff9a5a"), 14 if s.special else 6, 120.0 if s.special else 60.0)
	if s.special:
		shake = maxf(shake, 5.0)
		Sfx.play("boom")
	else:
		Sfx.play("thump", randf_range(0.9, 1.1), 0.08)


func damage_core(amount: float, source: String = "ko") -> void:
	core_hp -= amount
	var by: Dictionary = stats["core_damage_by_source"]
	by[source] = float(by.get(source, 0.0)) + amount
	var arr: Array = stats["core_damage_by_wave"]
	if not arr.is_empty():
		arr[arr.size() - 1] = float(arr[arr.size() - 1]) + amount
	if core_sfx_t <= 0.0:
		core_sfx_t = 0.45
		core_flash = 0.08
		Sfx.play("core_hit")


func on_player_hurt() -> void:
	stats["hits_taken"] = int(stats["hits_taken"]) + 1
	shake = maxf(shake, 4.0)
	Sfx.play("hurt")
	fx.spark(player.position, Color("ff5a5a"), 8, 80.0)


func on_player_ko() -> void:
	stats["ko"] = int(stats["ko"]) + 1
	damage_core(float(Balance.PLAYER["ko_core_damage"]))
	fx.text(player.position + Vector2(0, -12), "KNOCKED OUT", Color("ff5a5a"), 10, 1.4)
	fx.spark(player.position, Color("3ec1d3"), 16, 100.0)
	shake = 6.0
