class_name Stand
extends Node2D
## 0.39 Last Stand (jan 2026-12-13): the tower-survival mode.
## A Black Keep stands in the middle of Hollow Hill with the runner on top. Foes walk in from every screen edge
## (Balance makes radial lanes), go for the towers in their way first and then for the keep. You fight with the
## cursor: a lens that follows the mouse and hits everything inside it on a fixed tick, and its centre fires a
## ready tower's special when it enters the zone. The runner shoots by itself (its own tower's attack) and adds one
## passive to the lens. A run is 12 minutes = 3 chapters of 4; each ends with a boss, and killing it opens the shop
## (towers, upgrades, lens levels, keep repair) after a draft. Then Endless.
## Every number lives in the arena table's "stand" dict (data/arena_stand.tres) and the wave table's "stand" dict
## (data/waves_stand.tres, budget ramp, formations, bosses). Approved concept:
## https://claude.ai/artifact/VNag5WQiQHspjULWqrTv1j

const STATS: Array[String] = ["damage", "radius", "rate", "crit"]
const STAT_NAMES: Dictionary = {"damage": "Damage", "radius": "Radius", "rate": "Tick rate", "crit": "Crit"}

var game: Game
var cur: Vector2 = Vector2(320, 120)     # the lens centre (world)
var cur_prev: Vector2 = Vector2(320, 120)
var cur_speed: float = 0.0               # px/s, smoothed
var tick_t: float = 0.0
var tick_n: int = 0
var pulse_t: float = 9.0                 # time since the last tick (the ring pulse)
var last_hits: int = 0
var lv: Dictionary = {"damage": 0, "radius": 0, "rate": 0, "crit": 0}
var offers: Array[String] = []
var wrecks: Array[Tower] = []
var turret: Tower = null                 # the runner's own shot (a hidden tower on the keep)
var repairs: int = 0                     # keep repairs bought this run (price grows)
var chiefs_spawned: bool = false         # this chapter's boss is out
var routed: bool = false
var filler_t: float = 0.0
var still_t: float = 0.0                 # Focus Lens: time the lens stood still
var hold_foe: Enemy = null               # Latch: the foe the lens rests on
var hold_t: float = 0.0
var vesper_cd: float = 0.0
var warden_t: float = 0.0
var bell_cd: float = 0.0
var slam_cd: float = 0.0
var ring_t: float = 0.0                  # Bulwark Ring
var tithe_t: float = 0.0
var special_t: float = -99.0             # run time of the last special (Sweeper, Tailwind Lens)
var iron_will_on: bool = false
var copium_used: bool = false
var pad_mode: bool = false
var embers: Array[Dictionary] = []       # Ember Trail: {pos, t}
var light_lines: Array[Dictionary] = []  # Vesper: burning light lines {a, b, t}
var trail_last: Vector2 = Vector2.INF
var chip_cd: Dictionary = {}             # Chalk Wake: foe uid -> run time it may be chipped again
var _chapters: Dictionary = {}           # chapter index -> generated queue (kept so a reload replays it)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var keep: KeepArt
var atmos: Atmos
# 0.40 (jan): levels from kills, the full-screen shop on every level-up, merging (scripts/stand_shop.gd)
var xp: float = 0.0
var level: int = 1                       # 0.43 waves mode: the wave number (shop odds and the runner's shot scale with it)
var trophies: int = 0                    # 0.43: waves won this run
var results: Array[int] = []             # 0.43: per wave fought, 1 won / 0 lost
var wave_lost: bool = false              # 0.43: the keep fell in this wave
var phase: String = ""                   # "" fighting / "push" foes thrown back / "shop" / "place"
var push_t: float = 0.0
var push_from: Dictionary = {}           # foe uid -> [start position, lane]
var shop: StandShop
var _sway_rng: RandomNumberGenerator = RandomNumberGenerator.new()   # 0.44: looks-only spread of foes over a road
var path: StandPath = null               # 0.42: flow field on maps with stand.pathfind
var walls: StandWalls
var ember: EmberFoes                     # 0.42 Emberbrook foe rules


func _init() -> void:
	z_index = 7


func setup(g: Game) -> void:
	game = g
	keep = KeepArt.new()
	keep.stand = self
	keep.z_index = 2
	g.world.add_child(keep)
	atmos = Atmos.new()
	atmos.stand = self
	atmos.z_index = 5
	g.world.add_child(atmos)
	shop = StandShop.new(self)
	walls = StandWalls.new(self)
	walls.game = g
	g.world.add_child(walls)
	ember = EmberFoes.new(self)
	ember.game = g
	g.world.add_child(ember)
	refresh_visible()


## The mode is on when a Last Stand map is loaded.
func on() -> bool:
	return Balance.MODE == "stand"


func refresh_visible() -> void:
	visible = on()
	if keep != null:
		keep.visible = on()
		atmos.visible = on()
		walls.visible = on()
		ember.visible = on()
	Ornate.style = "iron" if on() else "gilded"
	if game != null and game.kit != null:
		game.kit.visible = not on()   # the runner's Normal kit (chalk, route arrow) has no part in this mode


static func num(key: String, fallback: float = 0.0) -> float:
	return float(Balance.STAND.get(key, fallback))


static func sect(key: String) -> Dictionary:
	return Balance.STAND.get(key, {})


static func wnum(key: String, fallback: float = 0.0) -> float:
	return float(Balance.STAND_WAVES.get(key, fallback))


# ================================================================ run flow
func start_run() -> void:
	for s: String in STATS:
		lv[s] = 0
	for w: Tower in wrecks:
		w.queue_free()
	wrecks.clear()
	offers.clear()
	repairs = 0
	_chapters.clear()
	copium_used = false
	iron_will_on = false
	embers.clear()
	light_lines.clear()
	xp = 0.0
	level = 1
	trophies = 0
	results.clear()
	wave_lost = false
	phase = ""
	push_from.clear()
	shop.reset()
	make_path()
	walls.reset()
	ember.reset()
	make_turret()


## 0.42: the flow field for this map (null on maps without stand.pathfind: radial lanes as before).
func make_path() -> void:
	path = StandPath.new(sect("pathfind")) if Balance.STAND.has("pathfind") and on() else null
	if walls != null:
		walls._changed()


## 0.42: one step of a ground foe along the flow field (Enemy._advance on pathfinding maps).
func path_advance(e: Enemy, step: float, speed: float) -> void:
	if path.dirty:
		Prof.begin(&"stand path")
		path.rebuild(walls.cost_of)
		Prof.end(&"stand path")
	var s: Array = path.steer(e.position)
	if bool(s[2]):
		e.at_core = true
		e.vel = Vector2.ZERO
		if e.reserve:
			game.reserve_leaked = true
		game.charge_leak(e)
		return
	var target: Vector2 = s[0]
	if path.loose > 0.0 and int(s[1]) < 0:
		# 0.44 (jan: loose pathing, no rigid lines): each foe keeps to its own side of the road and sways a little,
		# fading out near the keep so they still arrive at its foot
		var dir: Vector2 = (target - e.position).normalized()
		var near: float = clampf((e.position.distance_to(Balance.CORE_POS) - 40.0) / 60.0, 0.0, 1.0)
		var off: float = (e.path_off + 0.25 * sin(game.run_time * 0.7 + e.path_off * 9.0)) * path.loose * near
		var t2: Vector2 = target + dir.orthogonal() * off
		if path.walkable(t2) and path._clear(e.position, t2):
			target = t2
	var to: Vector2 = target - e.position
	var l: float = to.length()
	if int(s[1]) >= 0 and ember.hop_wall(e, target):
		return   # a Bell Hare in mid-hop clears the wall
	if int(s[1]) >= 0:
		# a wall in the way and no cheaper way round: bash it
		e.vel = to.normalized() * 1.5
		if e.attack_anim <= 0.0:
			e.attack_anim = 0.5
		walls.hit(int(s[1]), e, step / maxf(1.0, speed))
		return
	if l < 0.01:
		return
	if not path.walkable(e.position + to / l * minf(step, l)) and path.walkable(e.position):
		# the smooth line would clip a bank: take the plain next cell instead
		to = path.next_centre(e.position) - e.position
		l = to.length()
		if l < 0.01:
			return
	e.vel = to / l * speed
	e.position += to / l * minf(step, l)
	e.progress = maxf(0.0, path.far - path.dist_at(e.position))


func deck_lift() -> float:
	return num("deck_lift", 37.6)


## Where the runner stands (top of the keep), in world space.
func deck_pos() -> Vector2:
	return Balance.CORE_POS - Vector2(0, deck_lift())


func runner_def() -> Dictionary:
	return (sect("runners") as Dictionary).get(game.character, {})


func rn(key: String, fallback: float = 0.0) -> float:
	return float(runner_def().get(key, fallback))


## The runner's shot: a hidden tower of its own kind on the keep (Bell rings round the keep's foot).
func make_turret() -> void:
	if turret != null and is_instance_valid(turret):
		turret.queue_free()
	turret = null
	var kind: String = game.runner_tower()
	if kind == "" or not Balance.TOWERS.has(kind):
		return
	turret = Tower.new()
	turret.turret = true
	turret.setup(game, kind, Balance.CORE_POS if kind == "bell" or kind == "cds" else deck_pos())
	turret.visible = false
	game.world.add_child(turret)


func turret_mult() -> float:
	return (1.0 + float(sect("levels").get("turret_per_level", 0.06)) * (level - 1)) * (aug_v("ls_mortar_holes", "dmg_mult", 1.0))


func turret_rate_mult() -> float:
	return 1.0 / aug_v("ls_mortar_holes", "rate_mult", 1.0) / maxf(0.1, num("turret_rate", 1.0))


func offered(_kind: String) -> bool:
	return true   # 0.40: the shop sells towers onto the bench (kept for old callers)


func tower_total() -> int:
	return game.towers.size() + wrecks.size()


func max_towers() -> int:
	return int(num("max_towers", 6))


## Why a new tower of `kind` can't be built now ("" = fine). 0.40: towers come from the bench; only the field cap.
func build_block(_kind: String) -> String:
	if tower_total() >= max_towers():
		return "%d towers max" % max_towers()
	return ""


# ================================================================ chapters (the wave machinery runs one chapter per "wave")
## 0.43 (jan): 10 short random waves, a trophy per won wave, a shop after every wave (won or lost), no levels.
func waves_mode() -> bool:
	return not sect("waves").is_empty()


func wv(key: String, fallback: float = 0.0) -> float:
	return float(sect("waves").get(key, fallback))


func is_boss_wave(i: int = -1) -> bool:
	return not boss_def(game.wave_index if i < 0 else i).is_empty()


func chapters() -> int:
	return int(num("chapters", 3))


func chapter_time() -> float:
	return wv("time", 45.0) if waves_mode() else num("chapter_time", 240.0)


func boss_at() -> float:
	return wv("boss_at", 30.0) if waves_mode() else num("boss_at", 210.0)


## The minute of the run (chapter starts + chapter clock). 0.43 waves mode: the difficulty minute of wave i
## (minute_per_wave), so 10 short waves climb the same ramp as the old 12-minute run.
func minute(t: float = -1.0) -> float:
	return minute_at(game.wave_index, game.wave_time if t < 0.0 else t)


## 0.43: how far along the run is in old chapters (4 difficulty minutes each); scales tower / wall / foe-rule health.
func chapter_k() -> float:
	return minute_at(game.wave_index, 0.0) / 4.0 if waves_mode() else float(game.wave_index)


func minute_at(i: int, t: float) -> float:
	if waves_mode():
		return (float(i) + minf(t, chapter_time()) / maxf(1.0, chapter_time())) * wv("minute_per_wave", 1.2)
	return (i * chapter_time() + t) / 60.0


static func _ramp(table: Array, m: float, growth: float) -> float:
	if table.is_empty():
		return 1.0
	var last: Array = table[table.size() - 1]
	if m >= float(last[0]):
		return float(last[1]) * pow(growth, m - float(last[0]))
	var prev: Array = table[0]
	for p: Array in table:
		if m <= float(p[0]):
			var span: float = maxf(0.001, float(p[0]) - float(prev[0]))
			return lerpf(float(prev[1]), float(p[1]), clampf((m - float(prev[0])) / span, 0.0, 1.0))
		prev = p
	return float(last[1])


func hp_mult_at(m: float) -> float:
	if packs_on():
		# 0.44 (jan): a gentle per-wave HP list; later waves get harder through new foe types instead
		var hl: Array = packs().get("hp", [])
		var wi: int = game.wave_index
		if hl.is_empty():
			return 1.0
		return float(hl[clampi(wi, 0, hl.size() - 1)]) * pow(float(packs().get("hp_after", 1.1)), maxi(0, wi - hl.size() + 1))
	return _ramp(Balance.STAND_WAVES.get("hp_ramp", []), m, wnum("hp_growth", 1.2))


func budget_at(m: float) -> float:
	return _ramp(Balance.STAND_WAVES.get("budget", []), m, wnum("budget_growth", 1.1))


func boss_def(ch: int) -> Dictionary:
	var bs: Array = Balance.STAND_WAVES.get("bosses", [])
	if bs.is_empty():
		return {}
	if waves_mode():
		var k: int = (sect("waves").get("boss_waves", []) as Array).find(ch)
		if k < 0:
			return {}
		var pick: Array = sect("waves").get("boss_pick", [])
		return bs[clampi(int(pick[k]) if k < pick.size() else k, 0, bs.size() - 1)]
	if ch < bs.size():
		return bs[ch]
	var loop: Array = Balance.STAND_WAVES.get("endless_bosses", bs)
	return loop[(ch - bs.size()) % loop.size()]


## The script of chapter i for the wave machinery (name, threat line, boss; no groups: Stand fills the queue).
func chapter_def(i: int) -> Dictionary:
	var b: Dictionary = boss_def(i)
	var name: String = String(b.get("chapter", "Chapter %d" % (i + 1)))
	if waves_mode():
		name = "Wave %d" % (i + 1)
	if i >= chapters():
		name = "Endless %d" % (i - chapters() + 1)
	return {"name": name, "threat": String(b.get("threat", "")), "groups": [], "hp_mult": 1.0, "boss_name": String(b.get("name", ""))}


## 0.44 (jan): waves come as packs of foes (stand -> packs in the waves table), each wave unlocking new foe types.
func packs() -> Dictionary:
	return Balance.STAND_WAVES.get("packs", {})


func packs_on() -> bool:
	return waves_mode() and not packs().is_empty()


func _pv(key: String, i: int, fallback: float) -> float:
	var a: Variant = packs().get(key, fallback)
	if a is Array:
		var arr: Array = a
		return fallback if arr.is_empty() else float(arr[clampi(i, 0, arr.size() - 1)])
	return float(a)


## Foe types open in wave i (all unlocks up to it) and the ones new this wave.
func pack_pool(i: int) -> Array:
	var ul: Array = packs().get("unlock", [])
	var all: Array[String] = []
	var fresh: Array[String] = []
	for w in mini(i + 1, ul.size()):
		for k: Variant in ul[w]:
			if not all.has(String(k)):
				all.append(String(k))
			if w == i:
				fresh.append(String(k))
	return [all, fresh]


func _pack_slots(kind: String) -> float:
	return clampf(cost_of(kind) / float(packs().get("slot_cost", 1.5)), 1.0, 4.0)


func _pack_queue(i: int, out: Array[Dictionary], end_t: float) -> void:
	var n: int = Balance.LANES.size()
	var pool: Array = pack_pool(i)
	var all: Array = pool[0]
	var fresh: Array = pool[1]
	if all.is_empty():
		return
	var t: float = float(packs().get("first", 1.5))
	var fw: float = float(packs().get("new_weight", 3.0))
	var crown_p: float = _pv("crown", i, 0.0)
	while t < end_t:
		var size: float = float(_rng.randi_range(int(_pv("size_lo", i, 4.0)), int(_pv("size_hi", i, 6.0))))
		var li: int = _rng.randi_range(0, n - 1)
		var li2: int = -1
		if _rng.randf() < _pv("two_sides", i, 0.0):
			li2 = (li + n / 4 + _rng.randi_range(0, n / 4) + n) % n
		# the pack's members: weighted picks from the open types (new types more often), heavy foes take more room
		if li2 >= 0:
			size *= 2.0   # 0.44: a split pack is two full packs, one from each side
		var kinds: Array[String] = []
		var left: float = size
		var guard: int = 0
		while left > 0.5 and guard < 40:
			guard += 1
			var tot: float = 0.0
			for k: String in all:
				tot += fw if fresh.has(k) else 1.0
			var roll: float = _rng.randf() * tot
			var pick: String = String(all[0])
			for k: String in all:
				roll -= fw if fresh.has(k) else 1.0
				if roll <= 0.0:
					pick = k
					break
			var sl: float = _pack_slots(pick)
			if sl > left + 0.5 and not kinds.is_empty():
				continue
			kinds.append(pick)
			left -= sl
		var crown: bool = _rng.randf() < crown_p
		var st: float = t
		var mg: float = float(packs().get("member_gap", 0.3))
		for k in kinds.size():
			var lane: int = li if li2 < 0 or k % 2 == 0 else li2
			lane = (lane + _rng.randi_range(-1, 1) + n) % n
			out.append({"t": st + (k / (2 if li2 >= 0 else 1)) * mg + _rng.randf() * 0.1, "type": kinds[k], "lane": lane,
				"elite": crown and k == 0})
		t += kinds.size() * mg / (2.0 if li2 >= 0 else 1.0) + _pv("gap", i, 5.0) + _rng.randf() * 1.5


func cost_of(kind: String) -> float:
	return float((Balance.STAND_WAVES.get("costs", {}) as Dictionary).get(kind, 1.0))


## Spawn entries for chapter i: formations bought from a growing threat budget until the boss comes, a closing
## ring before the boss, then the boss group. Seeded by the run, so a reload replays the same chapter.
func chapter_queue(i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _chapters.has(i):
		out.assign((_chapters[i] as Array).duplicate(true))
		return out
	_rng.seed = hash("%d:stand:%d" % [game.endless_seed, i])
	var n: int = Balance.LANES.size()
	var forms: Array = Balance.STAND_WAVES.get("formations", [])
	var bank: float = wnum("start_bank", 4.0)
	var t: float = wnum("first_spawn", 1.5)
	var end_t: float = boss_at() - wnum("quiet_before_boss", 6.0)
	var boss_wave: bool = not waves_mode() or is_boss_wave(i)
	if not boss_wave:
		end_t = chapter_time() - wv("quiet_end", 6.0)   # 0.43: a plain wave spawns almost to its end
	var next_cost: float = -1.0
	var next_form: Dictionary = {}
	if packs_on():
		_pack_queue(i, out, end_t)
		t = end_t   # the formation loop below is skipped
	while t < end_t:
		var m: float = minute_at(i, t)
		bank += budget_at(m) * (wv("budget_mult", 1.0) if waves_mode() else 1.0)
		if next_form.is_empty():
			next_form = _pick_form(forms, m)
			next_cost = _form_cost(next_form, m)
		if not next_form.is_empty() and bank >= next_cost:
			bank -= next_cost
			_emit_form(out, next_form, t, m, _rng.randi_range(0, n - 1))
			next_form = {}
		t += 1.0
	# the closing ring: foes from every side just before the boss
	var ring: Dictionary = Balance.STAND_WAVES.get("encircle", {})
	var ci: int = i if not waves_mode() else int(minute_at(i, 0.0) / 4.0)   # 0.43: the old chapter this wave matches
	if not ring.is_empty() and boss_wave and not packs_on():
		var rt: float = boss_at() - float(ring.get("before_boss", 24.0))
		var dirs: int = int(ring.get("dirs", 8))
		var base: int = _rng.randi_range(0, n - 1)
		for d in dirs:
			var li: int = (base + d * n / dirs) % n
			for k in int(ring.get("count", 2)) + int(float(ring.get("per_chapter", 1.0)) * ci):
				out.append({"t": rt + k * 0.5 + d * 0.15, "type": String(ring.get("type", "grunt")), "lane": li, "elite": false})
			if ci >= int(ring.get("heavy_from", 1)) and d % maxi(1, int(ring.get("heavy_every", 1))) == 0:
				out.append({"t": rt + 2.0 + d * 0.15, "type": String(ring.get("heavy_type", "heavy")), "lane": li, "elite": false})
	# the boss group: the chapter ends when all of its chiefs are down
	var b: Dictionary = boss_def(i)
	var bl: int = _rng.randi_range(0, n - 1)
	var bt: float = boss_at()
	for g: Dictionary in b.get("members", []):
		var cnt: int = int(g.get("count", 1))
		for k in cnt:
			var li2: int = bl
			if bool(g.get("spread", false)):
				li2 = (bl + k * n / maxi(1, cnt)) % n
			else:
				li2 = (bl + (k - cnt / 2) * 2 + n) % n
			out.append({"t": bt + float(g.get("t", 0.0)) + k * float(g.get("gap", 0.4)), "type": String(g["type"]), "lane": li2,
				"elite": bool(g.get("elite", false)), "chief": bool(g.get("chief", true)),
				"hp": float(g.get("hp_mult", 1.0)) * (float(packs().get("boss_hp", 1.0)) if packs_on() else 1.0)})
	out.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["t"]) < float(c["t"]))
	_chapters[i] = out.duplicate(true)
	return out


func _pick_form(forms: Array, m: float) -> Dictionary:
	var total: float = 0.0
	for f: Dictionary in forms:
		if m >= float(f.get("from", 0.0)) and m < float(f.get("until", 9999.0)):
			total += float(f.get("weight", 1.0))
	if total <= 0.0:
		return {}
	var roll: float = _rng.randf() * total
	for f: Dictionary in forms:
		if m >= float(f.get("from", 0.0)) and m < float(f.get("until", 9999.0)):
			roll -= float(f.get("weight", 1.0))
			if roll <= 0.0:
				return f
	return forms[0]


## How many of each member a formation brings at minute m ({type: count}); counts grow with grow_per_min.
func _form_members(f: Dictionary, m: float) -> Array:
	var out: Array = []
	var grow: float = 1.0 + float(f.get("grow_per_min", 0.06)) * maxf(0.0, m - float(f.get("from", 0.0)))
	for g: Dictionary in f.get("members", []):
		if m < float(g.get("from", 0.0)):
			continue
		var c: int = maxi(1, int(round(float(g.get("count", 1)) * (grow if bool(g.get("grows", true)) else 1.0))))
		out.append([String(g["type"]), c, g])
	return out


func _form_cost(f: Dictionary, m: float) -> float:
	var c: float = 0.0
	for mem: Array in _form_members(f, m):
		c += cost_of(String(mem[0])) * int(mem[1])
	return maxf(1.0, c)


## Lay a formation out over lanes near `li`: shape "pack" (a clump on li +-1), "wedge" (a V led by the first
## member), "line" (side by side), "pincer" (two halves from opposite sides), "scatter" (any lanes).
func _emit_form(out: Array[Dictionary], f: Dictionary, t: float, m: float, li: int) -> void:
	var n: int = Balance.LANES.size()
	var shape: String = String(f.get("shape", "pack"))
	var opp: bool = bool(f.get("ambush", false))
	var crown_p: float = clampf((m - wnum("elite_from", 3.0)) * wnum("elite_per_min", 0.05), 0.0, wnum("elite_max", 0.45))
	var crown_lead: bool = _rng.randf() < crown_p
	var slot: int = 0
	for mem: Array in _form_members(f, m):
		var kind: String = mem[0]
		var cnt: int = mem[1]
		var g: Dictionary = mem[2]
		var dt: float = float(g.get("t", 0.0))
		for k in cnt:
			var lane: int = li
			var st: float = t + dt
			match shape:
				"wedge":
					var row: int = (slot + 1) / 2
					lane = (li + (row if slot % 2 == 1 else -row) + n) % n
					st += row * 0.45
				"line":
					lane = (li + slot - cnt / 2 + n) % n
					st += _rng.randf() * 0.2
				"pincer":
					lane = (li + (n / 2 if slot % 2 == 1 else 0) + _rng.randi_range(-1, 1) + n) % n
					st += (slot / 2) * 0.4
				"scatter":
					lane = _rng.randi_range(0, n - 1)
					st += slot * 0.35
				_:
					lane = (li + _rng.randi_range(-1, 1) + n) % n
					st += slot * float(f.get("gap", 0.35))
			var e: Dictionary = {"t": st, "type": kind, "lane": lane, "elite": crown_lead and slot == 0}
			if opp:
				e["opp"] = true
			out.append(e)
			slot += 1


## The lane opposite the lens (Ambush).
func lane_opposite_cursor() -> int:
	return Balance.stand_lane_at((Balance.CORE_POS - cur).angle())


func spawn_entry(q: Dictionary) -> Enemy:
	var lane: int = lane_opposite_cursor() if bool(q.get("opp", false)) else int(q["lane"])
	var e: Enemy = game._spawn(String(q["type"]), lane, bool(q.get("elite", false)), String(q.get("crown", "")))
	if e == null:
		return null
	e.path_off = _sway_rng.randf_range(-1.0, 1.0)   # 0.44: its own side of the road (loose pathing)
	if bool(q.get("chief", false)):
		e.chief = true
		chiefs_spawned = true
		if float(q.get("hp", 1.0)) != 1.0:
			e.max_hp *= float(q["hp"])
			e.hp = e.max_hp
	return e


func on_chapter_start() -> void:
	shop.free_removed()
	if waves_mode():
		level = game.wave_index + 1
		wave_lost = false
		game.core_hp = game.core_max()   # 0.43: the keep is whole again every wave
	chiefs_spawned = false
	routed = false
	filler_t = 0.0
	tick_t = 0.0
	still_t = 0.0
	hold_foe = null
	hold_t = 0.0
	ring_t = 0.0
	tithe_t = 0.0
	embers.clear()
	light_lines.clear()
	chip_cd.clear()
	trail_last = Vector2.INF
	if turret != null:
		turret.cooldown = 0.0
		turret.attack_timer = 0.6
	var b: Dictionary = boss_def(game.wave_index)
	if not b.is_empty():
		game.later(boss_at() - 6.0, func() -> void:
			game.banner("%s IN 6 SECONDS" % String(b.get("name", "THE BOSS")).to_upper(), 2.5))


## Boss gold paid when a chapter is won (the wave bonus in this mode).
func chapter_bonus() -> int:
	if waves_mode():
		# 0.43: a flat wave payout (bigger after a win), plus the boss purse on boss waves
		var g2: float = wv("gold_base", 40.0) + wv("gold_per_wave", 8.0) * game.wave_index
		if is_boss_wave():
			var bg: Array = Balance.STAND.get("boss_gold", [150])
			var k: int = (sect("waves").get("boss_waves", []) as Array).find(game.wave_index)
			g2 += float(bg[clampi(k, 0, bg.size() - 1)]) * game.aug.set_value("hoard", "boss_mult", 1.0) * aug_v("ls_bounty_board", "boss_mult", 1.0)
		if wave_lost:
			g2 *= wv("loss_mult", 0.5)
		return int(round(g2))
	var bonus: Array = Balance.STAND.get("boss_gold", [150])
	var g: float = float(bonus[mini(game.wave_index, bonus.size() - 1)])
	g *= game.aug.set_value("hoard", "boss_mult", 1.0) * aug_v("ls_bounty_board", "boss_mult", 1.0)
	return int(round(g))


## Chapter cleared: towers mend, wrecks stay (rebuild them in the shop), interest is paid, offers roll.
func on_chapter_cleared() -> void:
	for t: Tower in game.towers:
		refresh_tower_hp(t, true)
	if waves_mode():
		results.append(0 if wave_lost else 1)
		if not wave_lost:
			trophies += 1
			game.banner("TROPHY %d/%d" % [trophies, chapters()], 2.2)
			game.fx.spark(deck_pos() + Vector2(0, -20), Color("ffd84a"), 24, 120.0)
			Sfx.play("victory", 1.4, 0.2)
		else:
			game.banner("WAVE LOST", 2.2)
		return
	# the keep mends a little on its own (the rest is bought in the shop)
	var mend: float = minf(game.core_max() - game.core_hp, game.core_max() * num("keep_mend", 0.0))
	if mend > 0.5:
		game.core_hp += mend
		game.fx.text(deck_pos() + Vector2(0, -20), "+%d" % int(mend), Color("8cf06b"), 9, 1.4)



# ================================================================ 0.40 levels, the level-up push and the shop phases
func xp_need(at: int = -1) -> float:
	var L: Dictionary = sect("levels")
	var tab: Array = L.get("xp", [60])
	var i: int = (level if at < 0 else at) - 1
	if i < tab.size():
		return float(tab[i])
	return float(tab[tab.size() - 1]) * pow(float(L.get("xp_growth", 1.1)), i - tab.size() + 1)


## A kill: XP = the foe's threat cost (elites x elite_mult, boss chiefs + chief_xp). A full bar = a level-up.
func gain_xp(e: Enemy) -> void:
	if not on() or game.state != Game.State.WAVE or waves_mode():
		return   # 0.43: no levels in waves mode
	var L: Dictionary = sect("levels")
	var g: float = cost_of(e.kind) * (float(L.get("elite_mult", 3.0)) if e.elite else 1.0)
	if e.chief:
		g += float(L.get("chief_xp", 30.0))
	xp += g
	if xp >= xp_need() and phase == "" and game.core_hp > 0.0:
		level_up()


func level_up() -> void:
	xp -= xp_need()
	level += 1
	xp = clampf(xp, 0.0, xp_need() - 1.0)   # one level per shop
	phase = "push"
	push_t = 0.0
	push_from.clear()
	for e: Enemy in game.enemies:
		if e.dead:
			continue
		var li: int = Balance.stand_lane_at((e.position - Balance.CORE_POS).angle())
		push_from[e.uid] = [e.position, li]
	game.fx.ring(Balance.CORE_POS, 20.0, 340.0, 0.7, Color(1.0, 0.55, 0.3, 0.9), 6.0, 0.62)
	game.fx.ring(Balance.CORE_POS, 10.0, 300.0, 0.6, Color(0.9, 0.2, 0.1, 0.6), 3.0, 0.62)
	game.fx.spark(deck_pos(), Color("b49aff"), 24, 120.0)
	game.fx.text(deck_pos() + Vector2(0, -30), "LEVEL %d" % level, Color("d8ccff"), 12, 1.4)
	game.add_shake(7.0)
	Sfx.play("wave_clear", 1.1)
	Sfx.play("boom", 0.7)


## While the shop is open the chapter stands still (no clock, no spawns). Called instead of the wave update.
func update_intermission(dt: float) -> void:
	shop.update(dt)
	walls.update(dt)
	if phase == "cleared":
		push_t += dt
		if push_t >= wv("cleared_time", 1.3):
			open_shop()
		return
	if phase == "push":
		push_t += dt
		var dur: float = float(sect("levels").get("push_time", 0.75))
		var k: float = clampf(push_t / dur, 0.0, 1.0)
		var ez: float = 1.0 - pow(1.0 - k, 3.0)
		for e: Enemy in game.enemies:
			if e.dead or not push_from.has(e.uid):
				continue
			var pf: Array = push_from[e.uid]
			var lane: Array = Balance.LANES[int(pf[1])]
			e.position = (pf[0] as Vector2).lerp(lane[0] as Vector2, ez)
			e.queue_redraw()
		if k >= 1.0:
			for e2: Enemy in game.enemies:
				if e2.dead or not push_from.has(e2.uid):
					continue
				_reset_foe(e2, int((push_from[e2.uid] as Array)[1]))
			push_from.clear()
			open_shop()


func _reset_foe(e: Enemy, li: int) -> void:
	e.siege = null
	e.rejoin = false
	e.lure_state = 0
	e.held_t = 0.0
	if e.role == "sapper" and e.plant_state != 4:
		e.plant_state = 0
		e.plant_tower = null
	e.place_on_lane(li, 0.0)
	e.at_core = false


func open_shop() -> void:
	if waves_mode():
		repair_wrecks()
	phase = "shop"
	game.bolts_clear()   # bolts / shells in flight would hang in the air while the shop is open
	shop.open()
	walls.on_shop_open()
	shop.drag_from = -1
	shop.drag_tower = null
	Sfx.play("card_deal")


func to_place() -> void:
	if phase != "shop":
		return
	phase = "place"
	Sfx.play("ui_click")


func back_to_shop() -> void:
	if phase != "place":
		return
	if shop.drag_tower != null:
		shop.drag_tower.return_home()
	shop.drag_from = -1
	shop.drag_tower = null
	phase = "shop"
	Sfx.play("ui_click")


## Leave the shop: between chapters the next one starts, mid-chapter the foes walk back in.
func fight() -> void:
	if phase != "place" and phase != "shop":
		return
	if shop.drag_tower != null:
		shop.drag_tower.return_home()
	shop.drag_from = -1
	shop.drag_tower = null
	phase = ""
	for t: Tower in game.towers:
		t.home = t.position
	if game.state == Game.State.BUILD:
		game.start_wave()
	else:
		Sfx.play("wave_start", 1.1)
		if turret != null:
			turret.attack_timer = 0.4


## A chapter was won (and it was not the last): straight into the next one, or the shop if a level is due.
func after_chapter() -> void:
	game.state = Game.State.BUILD
	if waves_mode():
		# 0.43: a shop after every wave; 0.44: the trophy (or WAVE LOST) banner gets a moment on the field first
		phase = "cleared"
		push_t = 0.0
		return
	if xp >= xp_need():
		level_up()
		phase = "shop"
		push_from.clear()
		shop.open()
	else:
		phase = ""
		game.start_wave()


## The run starts (or Endless begins): the shop opens.
func open_start_shop() -> void:
	phase = "shop"
	game.bolts_clear()   # bolts / shells in flight would hang in the air while the shop is open
	shop.open()


## Merged towers: damage / health / special power by level (merge.dmg / hp / special).
func merge_mult(t: Tower, what: String) -> float:
	if not on() or t.turret:
		return 1.0
	var tab: Array = (sect("merge").get(what, [1.0]) as Array)
	var i: int = clampi(t.mlv - 1, 0, tab.size() - 1)
	return float(tab[i])


# ================================================================ per frame
func update(dt: float) -> void:
	walls.update(dt)
	ember.tick(dt)
	_update_cursor(dt)
	_update_ticks(dt)
	_update_turret(dt)
	_update_passives(dt)
	_update_trails(dt)
	_update_boss(dt)
	_update_stragglers()
	for e: Enemy in game.enemies:
		if e.dead:
			continue
		# foes behind the keep draw under it
		var behind: bool = not e.is_flying() and e.position.y < Balance.CORE_POS.y - 1.0 and absf(e.position.x - Balance.CORE_POS.x) < 56.0
		e.z_index = 1 if behind else (3 if e.is_flying() else 2)
	if has("ls_tithe"):
		tithe_t += dt
		if tithe_t >= aug_v("ls_tithe", "every", 30.0):
			tithe_t = 0.0
			game.earn(int(aug_v("ls_tithe", "gold", 12.0)), Balance.CORE_POS + Vector2(0, -50))
	queue_redraw()


## Mouse, or the right stick (capped speed, light pull toward foes).
func _update_cursor(dt: float) -> void:
	cur_prev = cur
	var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)) if Input.get_connected_joypads().size() > 0 else Vector2.ZERO
	if stick.length() > 0.2:
		pad_mode = true
	if game.bot_active:
		pass   # bots set cur themselves (StandBot)
	elif pad_mode:
		var c: Dictionary = sect("cursor")
		cur += stick * float(c.get("pad_speed", 360.0)) * dt
		var near: Enemy = null
		var nd: float = float(c.get("assist_reach", 22.0))
		for e: Enemy in game.enemies:
			if not e.dead and e.position.distance_to(cur) < nd:
				nd = e.position.distance_to(cur)
				near = e
		if near != null:
			cur = cur.lerp(near.body(), clampf(float(c.get("assist", 0.25)) * dt * 6.0, 0.0, 1.0))
	else:
		cur = get_global_mouse_position()
	cur.x = clampf(cur.x, Balance.VIEW.position.x, Balance.VIEW.end.x)
	cur.y = clampf(cur.y, Balance.VIEW.position.y, Balance.VIEW.end.y)
	var sp: float = cur.distance_to(cur_prev) / maxf(dt, 0.001)
	cur_speed = lerpf(cur_speed, sp, clampf(dt * 10.0, 0.0, 1.0))
	if cur_speed < 40.0:
		still_t += dt
	else:
		still_t = 0.0


func _input(event: InputEvent) -> void:
	if not on():
		return
	if event is InputEventMouseMotion:
		pad_mode = false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if game.state == Game.State.WAVE and not game.paused and has("ls_slam"):
			slam()


# ---------------------------------------------------------------- the lens
func radius() -> float:
	var c: Dictionary = sect("cursor")
	var r: float = float(c.get("radius", 30.0)) + float((c.get("levels", {}) as Dictionary).get("radius", {}).get("step", 4.0)) * int(lv["radius"])
	r *= game.aug.set_value("lens", "radius_mult", 1.0) * aug_v("ls_wide_lens", "radius_mult", 1.0)
	if has("ls_focus_lens") and still_t >= aug_v("ls_focus_lens", "after", 0.5):
		r *= aug_v("ls_focus_lens", "radius_mult", 0.7)
	return r


func damage() -> float:
	var c: Dictionary = sect("cursor")
	var d: float = float(c.get("damage", 12.0)) * (1.0 + _step("damage") * int(lv["damage"]))
	d *= game.aug.set_value("lens", "damage_mult", 1.0) * aug_v("ls_rapid_lens", "dmg_mult", 1.0)
	d *= rn("lens_mult", 1.0)   # runners whose own shot deals little (Bell, Winch, C.D.S.) hit harder with the lens
	if has("ls_focus_lens") and still_t >= aug_v("ls_focus_lens", "after", 0.5):
		d *= aug_v("ls_focus_lens", "dmg_mult", 2.0)
	if has("ls_mouse_enjoyer") and cur_speed > aug_v("ls_mouse_enjoyer", "speed", 200.0):
		d *= aug_v("ls_mouse_enjoyer", "mult", 1.15)
	if iron_will_on:
		d *= aug_v("ls_iron_will", "mult", 1.4)
	return d


func interval() -> float:
	var c: Dictionary = sect("cursor")
	var rate: float = 1.0 + _step("rate") * int(lv["rate"])
	rate *= aug_v("ls_rapid_lens", "rate_mult", 1.0)
	if has("ls_tailwind") and game.run_time - special_t <= aug_v("ls_tailwind", "time", 2.0):
		rate *= aug_v("ls_tailwind", "rate_mult", 1.5)
	if game.triplines.size() > 0 and _on_threads():
		rate *= float(c.get("thread_slow", 0.6))   # Threadkeeper lines slow the ticks while the lens sits on them
	return float(c.get("tick", 0.25)) / maxf(0.1, rate)


func crit_chance() -> float:
	return float(sect("cursor").get("crit_chance", 0.05)) + _step("crit") * int(lv["crit"]) + aug_v("ls_keen_lens", "chance", 0.0) + aug_v("ls_gamer_grip", "chance", 0.0)


func crit_mult() -> float:
	return float(sect("cursor").get("crit_mult", 2.5)) + aug_v("ls_keen_lens", "mult_add", 0.0)


func _step(stat: String) -> float:
	return float(((sect("cursor").get("levels", {}) as Dictionary).get(stat, {}) as Dictionary).get("step", 0.0))


func color() -> Color:
	var c: Color = Color(String(rn_s("hue", "e85c46")))
	if has("ls_frost_lens"):
		c = c.lerp(Color("8fd8ff"), 0.55)
	elif has("ls_ember_trail"):
		c = c.lerp(Color("ff8a3a"), 0.4)
	return c


func rn_s(key: String, fallback: String) -> String:
	return String(runner_def().get(key, fallback))


func _on_threads() -> bool:
	for l: Dictionary in game.triplines:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(cur, l["a"], l["b"])
		if q.distance_to(cur) < radius() * 0.5:
			return true
	return false


func _in_lens(e: Enemy, r: float, at: Vector2 = Vector2.INF) -> bool:
	var c: Vector2 = cur if at == Vector2.INF else at
	return e.body().distance_to(c) <= r + e.radius * 0.6


func _update_ticks(dt: float) -> void:
	pulse_t += dt
	slam_cd = maxf(0.0, slam_cd - dt)
	tick_t -= dt
	if tick_t > 0.0:
		return
	tick_t += interval()
	if tick_t < 0.0:
		tick_t = interval()
	tick_n += 1
	pulse_t = 0.0
	var r: float = radius()
	var d: float = damage()
	var hits: int = _tick_at(cur, r, d, true)
	if has("ls_twin_lens"):
		hits += _tick_at(_twin, r * aug_v("ls_twin_lens", "radius_mult", 0.6), d * aug_v("ls_twin_lens", "dmg_mult", 0.6), false)
	last_hits = hits
	var pitch: float = game.tf.lens_tick(hits)   # 0.43: ticks that keep hitting climb in pitch
	if hits > 0:
		if Sfx.has_sound("lens_tick"):   # 0.44 Last Stand bank
			Sfx.play("lens_tick", (1.0 + minf(hits, 10) * 0.03) * pitch, 0.03)
		else:
			Sfx.play("thump", (1.5 + minf(hits, 10) * 0.05) * pitch, 0.03)


var _twin: Vector2 = Vector2(320, 120)   # Twin Lens: a smaller lens that trails the cursor


## One tick of the lens at `at`: every foe inside takes `d` (crits: a big yellow number and a tiny hitstop).
func _tick_at(at: Vector2, r: float, d: float, main: bool) -> int:
	var n: int = 0
	var crit_hit: bool = false
	var arc_src: Enemy = null
	var arc_d: float = INF
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or not _in_lens(e, r, at):
			continue
		var amt: float = d
		# armour counts only in part against the lens (cursor.armor_mult; Heavy Lens: not at all)
		var flags: int = Game.DMG_PIERCE_ARMOR
		var arm: float = 0.0 if has("ls_heavy_lens") else e.armor() * float(sect("cursor").get("armor_mult", 0.5))
		if has("ls_executioner") and e.hp <= e.max_hp * aug_v("ls_executioner", "below", 0.25):
			amt *= aug_v("ls_executioner", "mult", 3.0)
		var crit: bool = game.rng.randf() < crit_chance()
		if crit:
			amt *= crit_mult()
			crit_hit = true
		amt = maxf(1.0, amt - arm)
		# runner passives on the lens
		if game.character == "lamplighter":
			game.apply_bell_slow(e, rn("lens_slow", 0.3), rn("lens_slow_time", 0.4))
		if has("ls_frost_lens"):
			game.apply_bell_slow(e, aug_v("ls_frost_lens", "slow", 0.35), aug_v("ls_frost_lens", "time", 0.6))
		if game.character == "warden":
			e.spot_t = maxf(e.spot_t, rn("spot_time", 0.6))
		if game.character == "rook" and e.is_flying():
			e.grounded_t = maxf(e.grounded_t, rn("ground_time", 0.4))
			e.grounded_mult = maxf(e.grounded_mult, rn("ground_mult", 1.25))
		var was_alive: bool = not e.dead
		game.damage_enemy(e, amt, false, e.body(), "cursor", null, flags | (Game.DMG_QUIET if crit else 0), "cursor")
		if crit:
			game.fx.damage(e.uid + 900000, e.position + Vector2(0, -12), amt, Color("ffe14a"), 12, 0.8)
			game.fx.spark(e.body(), Color("ffe680"), 6, 90.0)
		e.flash_t = maxf(e.flash_t, 0.07)
		if main:
			if was_alive and e.dead:
				game.tf.lens_kill(e)   # 0.43 kill pop
			else:
				game.tf.lens_hit(e, at)   # 0.43 squash + sparks away from the centre
		if was_alive and e.dead and game.character == "bracken" and turret != null:
			game._spore_seed(turret, e.position)
		var dc: float = e.body().distance_to(at)
		if dc < arc_d and not e.dead:
			arc_d = dc
			arc_src = e
		if has("ls_undertow") and not e.dead and not e.is_boss() and e.on_lane() and main:
			e.position = e.position.move_toward(at, aug_v("ls_undertow", "pull", 18.0) * interval())
			game.enemy_relocated()
		n += 1
	if crit_hit and main and not has("ls_gamer_grip"):
		game.hitstop(float(sect("cursor").get("crit_hitstop", 0.03)))
		game.add_shake(1.0)
	# Kestrel: every 4th tick arcs to foes just outside the lens; Arc Lens: the centre foe arcs every tick
	var arcs: int = 0
	if game.character == "kestrel" and main and tick_n % maxi(1, int(rn("arc_every", 4))) == 0:
		arcs += int(rn("arc_count", 3))
	if has("ls_arc_lens") and main:
		arcs += int(aug_v("ls_arc_lens", "count", 2))
	if arcs > 0:
		_arc_out(at, r, d * (rn("arc_mult", 0.8) if game.character == "kestrel" else aug_v("ls_arc_lens", "mult", 0.5)), arcs, arc_src)
	if main and n > 0:
		game.fx.ring(at, r * 0.92, r + 3.0, 0.14, Color(color().lightened(0.4), 0.55), 1.0)
		game.fx.ring(at, r + 4.0, r * 0.7, 0.12, Color(color().lightened(0.6), 0.35 + 0.4 * game.tf.combo_glow()), 1.5)   # 0.43: snaps inward
	return n


func _arc_out(at: Vector2, r: float, d: float, count: int, src: Enemy) -> void:
	var pts: Array[Vector2] = [src.body() if src != null else at]
	var reach: float = r + float(sect("cursor").get("arc_reach", 34.0))
	var cands: Array[Enemy] = []
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased():
			continue
		var dd: float = e.body().distance_to(at)
		if dd > r and dd <= reach:
			cands.append(e)
	cands.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.body().distance_to(at) < b.body().distance_to(at))
	for i in mini(count, cands.size()):
		pts.append(cands[i].body())
		game.damage_enemy(cands[i], d, false, cands[i].body(), "cursor", null, 0, "cursor")
	if pts.size() > 1:
		game.fx.lightning(pts, Color("9ff0ff"), 0.15)
		Sfx.play("zap", randf_range(1.1, 1.3), 0.06)


## Slam (augment): a click hits 3x in a wider ring and knocks ground foes back.
func slam() -> void:
	if slam_cd > 0.0:
		return
	slam_cd = aug_v("ls_slam", "cd", 4.0)
	var r: float = radius() * aug_v("ls_slam", "radius_mult", 1.5)
	for e: Enemy in game.enemies:
		if e.dead or not _in_lens(e, r):
			continue
		game.damage_enemy(e, damage() * aug_v("ls_slam", "mult", 3.0), true, e.body(), "cursor", null, 0, "aug:ls_slam")
		if not e.dead and e.on_lane() and not e.is_boss():
			e.pull_back(aug_v("ls_slam", "push", 22.0))
	game.fx.ring(cur, 4.0, r + 6.0, 0.35, Color(color(), 0.9), 3.0)
	game.fx.dust_ring(cur, r * 0.7, 10)
	game.add_shake(4.0)
	game.hitstop(0.04)
	Sfx.play("slam", 1.3, 0.05)


# ---------------------------------------------------------------- the runner on the keep
func pin_runner(dt: float) -> void:
	game.player.position = Balance.CORE_POS + Vector2(0, 1)
	game.player.stand_face((cur if game.state == Game.State.WAVE else get_global_mouse_position()) - deck_pos(), dt)


func _update_turret(dt: float) -> void:
	pin_runner(dt)
	if turret == null:
		return
	turret.update(dt)


## The foe the runner's shot picks: Chuddy aims where the lens is; otherwise the tower's own pick.
func turret_pick(t: Tower, r: float) -> Enemy:
	if game.character == "chuddy" or game.character == "":
		var best: Enemy = null
		var bd: float = INF
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or e.position.distance_to(t.position) > r:
				continue
			var d: float = e.position.distance_to(cur)
			if d < bd:
				bd = d
				best = e
		return best
	return null


func _update_passives(dt: float) -> void:
	vesper_cd = maxf(0.0, vesper_cd - dt)
	bell_cd = maxf(0.0, bell_cd - dt)
	match game.character:
		"warden":
			warden_t += dt
			if warden_t >= rn("shell_every", 3.0):
				warden_t = 0.0
				var s: Shell = game.new_shell()
				var dmg: float = float(Balance.TOWERS["mortar"]["damage"]) * rn("shell_mult", 1.0) * turret_mult()
				s.setup(game, turret, deck_pos(), cur, float(Balance.TOWERS["mortar"]["flight"]), dmg, float(Balance.TOWERS["mortar"]["aoe"]), false)
				s.credit = "runner"
				Sfx.play("lob", 1.1, 0.1)
		"vesper":
			if cur_speed > rn("sweep_speed", 320.0) and vesper_cd <= 0.0 and cur_prev.distance_to(cur) > 2.0:
				light_lines.append({"a": cur_prev, "b": cur, "t": rn("line_time", 1.0)})
		"latch":
			var on_foe: Enemy = null
			for e: Enemy in game.enemies:
				if not e.dead and e.body().distance_to(cur) < 8.0 + e.radius:
					on_foe = e
					break
			if on_foe != null and on_foe == hold_foe:
				hold_t += dt
				if hold_t >= rn("hold_time", 1.0):
					on_foe.hold(rn("cage_time", 1.5), 1.0)
					on_foe.pickings = maxi(on_foe.pickings, 1)
					game.fx.text(on_foe.position + Vector2(0, -20), "CAGED", Color("c8a0fa"), 8, 0.9)
					game.fx.ring(on_foe.position, 4.0, 14.0, 0.3, Color("c8a0fa"), 2.0)
					Sfx.play("thump", 0.8, 0.1)
					hold_t = -rn("hold_cd", 1.0)
			else:
				hold_foe = on_foe
				hold_t = 0.0
	_twin = _twin.lerp(cur, clampf(dt * 5.0, 0.0, 1.0))
	if has("ls_bulwark_ring"):
		ring_t += dt
		if ring_t >= aug_v("ls_bulwark_ring", "every", 20.0):
			ring_t = 0.0
			var rr: float = aug_v("ls_bulwark_ring", "radius", 70.0)
			for e: Enemy in game.enemies:
				if not e.dead and not e.is_flying() and e.position.distance_to(Balance.CORE_POS) <= rr:
					e.pull_back(aug_v("ls_bulwark_ring", "push", 40.0))
					e.stun(aug_v("ls_bulwark_ring", "stun", 0.6))
			game.fx.ring(Balance.CORE_POS, 10.0, rr, 0.5, Color("c8b8a8"), 3.0)
			game.add_shake(3.0)
			Sfx.play("slam", 0.8)
	if has("ls_murder_holes"):
		for e: Enemy in game.enemies:
			if not e.dead and e.at_core:
				game.damage_enemy(e, aug_v("ls_murder_holes", "dps", 25.0) * dt, false, e.position, "core", null, Game.DMG_QUIET | Game.DMG_PIERCE_ARMOR, "aug:ls_murder_holes")
	iron_will_on = has("ls_iron_will") and game.core_hp < game.core_max() * aug_v("ls_iron_will", "below", 0.3)


## Ember Trail (augment) and Vesper's light lines: things the lens leaves behind.
func _update_trails(dt: float) -> void:
	if has("ls_ember_trail"):
		if trail_last == Vector2.INF or trail_last.distance_to(cur) >= aug_v("ls_ember_trail", "gap", 18.0):
			trail_last = cur
			embers.append({"pos": cur, "t": aug_v("ls_ember_trail", "time", 2.0)})
			if embers.size() > 40:
				embers.pop_front()
	for i in range(embers.size() - 1, -1, -1):
		embers[i]["t"] = float(embers[i]["t"]) - dt
		if float(embers[i]["t"]) <= 0.0:
			embers.remove_at(i)
	for i in range(light_lines.size() - 1, -1, -1):
		light_lines[i]["t"] = float(light_lines[i]["t"]) - dt
		if float(light_lines[i]["t"]) <= 0.0:
			light_lines.remove_at(i)
	if embers.is_empty() and light_lines.is_empty() and not has("ls_chalk_wake"):
		return
	var edps: float = aug_v("ls_ember_trail", "dps", 15.0)
	var ldps: float = rn("line_dps", 30.0) * turret_mult()
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased():
			continue
		for em: Dictionary in embers:
			if not e.is_flying() and (em["pos"] as Vector2).distance_to(e.position) < 9.0 + e.radius:
				game.damage_enemy(e, edps * dt, false, e.position, "cursor", null, Game.DMG_QUIET | Game.DMG_PIERCE_ARMOR, "aug:ls_ember_trail")
				break
		if e.dead:
			continue
		for ln: Dictionary in light_lines:
			if Geometry2D.get_closest_point_to_segment(e.body(), ln["a"], ln["b"]).distance_to(e.body()) < 5.0 + e.radius:
				game.damage_enemy(e, ldps * dt, false, e.position, "player", null, Game.DMG_QUIET, "runner")
				break
		if has("ls_chalk_wake") and not e.dead and cur_speed > aug_v("ls_chalk_wake", "speed", 250.0):
			if Geometry2D.get_closest_point_to_segment(e.body(), cur_prev, cur).distance_to(e.body()) < e.radius + 3.0 and game.run_time >= float(chip_cd.get(e.uid, 0.0)):
				chip_cd[e.uid] = game.run_time + 0.5
				game.damage_enemy(e, aug_v("ls_chalk_wake", "damage", 6.0) * (1.0 + _step("damage") * int(lv["damage"])), false, e.body(), "cursor", null, 0, "aug:ls_chalk_wake")


# ---------------------------------------------------------------- bosses and the rout
func _update_boss(dt: float) -> void:
	if routed:
		return
	if not chiefs_spawned:
		return
	var alive: bool = false
	for e: Enemy in game.enemies:
		if not e.dead and e.chief:
			alive = true
			break
	if not alive and not _chief_queued():
		_rout()
		return
	# overtime: the clock keeps running while the boss lives, and the edges keep sending foes
	if game.wave_time > chapter_time() and game.spawn_queue.is_empty():
		filler_t -= dt
		if filler_t <= 0.0:
			filler_t = wnum("overtime_every", 2.5)
			var forms: Array = Balance.STAND_WAVES.get("formations", [])
			var f: Dictionary = _pick_form(forms, minute())
			if not f.is_empty():
				var q: Array[Dictionary] = []
				_emit_form(q, f, 0.0, minute(), game.rng.randi_range(0, Balance.LANES.size() - 1))
				for e2: Dictionary in q:
					e2["t"] = game.spawn_clock + float(e2["t"])
					game.spawn_queue.append(e2)
				game.spawn_queue.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["t"]) < float(c["t"]))


## 0.43: a plain wave can't drag on: past its time + overtime_cap the last foes flee (the wave is held).
func _update_stragglers() -> void:
	if not waves_mode() or is_boss_wave() or routed or not game.spawn_queue.is_empty():
		return
	if game.wave_time < chapter_time() + wv("overtime_cap", 15.0):
		return
	routed = true
	game.pending_summons.clear()
	for e: Enemy in game.enemies:
		if not e.dead:
			game.fx.smoke(e.position, 2, Color(0.2, 0.18, 0.22, 0.6), 6.0, 10.0, 4.0, 0.8)
			e.dead = true
	game.banner("THE REST FLEE", 1.8)


func _chief_queued() -> bool:
	for q: Dictionary in game.spawn_queue:
		if bool(q.get("chief", false)):
			return true
	return false


## The boss is down: the rest flee and break apart (their gold drops), the chapter is won.
func _rout() -> void:
	routed = true
	game.spawn_queue.clear()
	game.pending_summons.clear()
	game.timers.clear()
	for e: Enemy in game.enemies:
		if not e.dead:
			game._kill(e, false, false, null)
	game.banner("THE LINE BREAKS!", 2.5)
	game.add_shake(8.0)
	game.fx.ring(Balance.CORE_POS, 20.0, 360.0, 1.0, Color("ff7a4a"), 3.0)
	Sfx.play("boss_kill", 0.9)


# ================================================================ foes vs towers
## Ground foes go for the towers in their way (or near them) before the keep. True when it moved the foe.
func foe_update(e: Enemy, dt: float, speed: float) -> bool:
	if e.def.has("ls_rule") and ember.update(e, dt, speed):
		return true
	if e.is_flying() or e.role in ["diver", "swooper", "phaser", "toll", "sapper"]:
		return false
	var f: Dictionary = sect("foe")
	if e.role == "hunter":
		return _hunter(e, dt, speed, f)
	if e.siege != null:
		if not is_instance_valid(e.siege) or e.siege.wrecked or not game.towers.has(e.siege):
			e.siege = null
			e.rejoin = true
		else:
			_siege(e, dt, speed, f)
			return true
	if e.rejoin:
		if path != null:
			e.rejoin = false   # the flow field works from anywhere
			return false
		_rejoin(e, dt, speed)
		return true
	if e.at_core:
		return false
	e.scan_t -= dt
	if e.scan_t > 0.0:
		return false
	e.scan_t = 0.25
	var t: Tower = _tower_in_way(e, f)
	if t != null:
		e.siege = t
		_siege(e, dt, speed, f)
		return true
	return false


func _tower_in_way(e: Enemy, f: Dictionary) -> Tower:
	var aggro: float = float(f.get("aggro", 56.0)) * (float(f.get("heavy_aggro_mult", 1.4)) if e.kind == "heavy" or e.kind == "kilnback" or e.kind == "ox" else 1.0)
	var lane_w: float = float(f.get("block_dist", 14.0)) + e.radius
	var to_core: Vector2 = Balance.CORE_POS - e.position
	var dist_core: float = to_core.length()
	var dir: Vector2 = to_core / maxf(1.0, dist_core)
	var best: Tower = null
	var bd: float = INF
	for t: Tower in game.towers:
		var d: Vector2 = t.position - e.position
		var l: float = d.length()
		var ok: bool = l <= aggro
		if not ok:
			var along: float = d.dot(dir)
			ok = along > 0.0 and along < dist_core and absf(d.cross(dir)) < lane_w + Balance.TOWER_RADIUS
		if ok and l < bd:
			bd = l
			best = t
	return best


func _siege(e: Enemy, dt: float, speed: float, f: Dictionary) -> void:
	var t: Tower = e.siege
	var reach: float = Balance.TOWER_RADIUS + e.radius + 2.0
	var away: Vector2 = e.position - t.position
	if away.length() > reach + 1.0:
		var spot: Vector2 = t.position + away.normalized() * reach
		e._move_to(spot, speed, dt)
		return
	e.vel = Vector2.ZERO
	if e.attack_anim <= 0.0:
		e.attack_anim = 0.5
	var mult: float = float(f.get("tower_dps_mult", 1.0)) * (float(f.get("heavy_tower_mult", 2.0)) if e.kind == "heavy" or e.kind == "kilnback" or e.is_boss() else 1.0)
	var hit: float = e.base_stat("core_dps") * (1.5 if e.elite else 1.0) * mult * dt
	damage_tower(t, hit, e)


func _rejoin(e: Enemy, dt: float, speed: float) -> void:
	var li: int = Balance.stand_lane_at((e.position - Balance.CORE_POS).angle())
	var lane: Array = Balance.LANES[li]
	var start: Vector2 = lane[0]
	var end_p: Vector2 = lane[1]
	var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, start, end_p)
	if e._move_to(q, speed, dt):
		e.rejoin = false
		e.place_on_lane(li, start.distance_to(q))


func _hunter(e: Enemy, dt: float, speed: float, f: Dictionary) -> bool:
	if e.siege == null or not is_instance_valid(e.siege) or e.siege.wrecked or not game.towers.has(e.siege):
		e.siege = null
		var bd: float = float(f.get("hunter_aggro", 400.0))
		for t: Tower in game.towers:
			var d: float = t.position.distance_to(e.position)
			if d < bd:
				bd = d
				e.siege = t
	if e.siege != null:
		_siege(e, dt, speed, f)
		return true
	if path != null:
		if e.at_core:
			e.vel = Vector2.ZERO
			e._attack_core(dt)
		else:
			path_advance(e, speed * dt, speed)
		return true
	var to: Vector2 = Balance.CORE_POS - e.position
	var k: float = 1.0 / sqrt(pow(to.normalized().x / num("bastion_rx", 30.0), 2.0) + pow(to.normalized().y / num("bastion_ry", 16.0), 2.0))
	if to.length() <= k + 2.0:
		e.vel = Vector2.ZERO
		e._attack_core(dt)
	else:
		e._move_to(Balance.CORE_POS - to.normalized() * k, speed, dt)
	return true


func tower_hp_max(t: Tower) -> float:
	var th: Dictionary = sect("tower_hp")
	var h: float = float(th.get("base", 240.0)) * float(th.get(t.kind, 1.0)) * merge_mult(t, "hp")
	h *= 1.0 + float(th.get("per_chapter", 0.0)) * chapter_k()   # towers harden with the run, like the foes
	h *= game.aug.set_value("rampart", "tower_hp_mult", 1.0) * aug_v("ls_stone_skin", "hp_mult", 1.0)
	h *= TowerFun.trait_v(t, "stout", "hp", 1.0)   # 0.43 Stout
	return h


## Keep a tower's health share when its max changes (placed, upgraded, augment).
func refresh_tower_hp(t: Tower, full: bool = false) -> void:
	var k: float = 1.0 if full or t.hp_max <= 0.0 else clampf(t.hp / t.hp_max, 0.0, 1.0)
	t.hp_max = tower_hp_max(t)
	t.hp = t.hp_max * k


func on_tower_placed(t: Tower) -> void:
	refresh_tower_hp(t, true)


func damage_tower(t: Tower, amount: float, from: Enemy) -> void:
	if t.wrecked or amount <= 0.0:
		return
	t.hp -= amount
	t.hurt_t = 0.15
	Sfx.play("tower_hit", 1.0, 0.08)   # 0.44 (Last Stand bank only)
	game.tf.on_tower_hit(t, amount, from)   # 0.43 Thorned
	if has("ls_thornwall") and from != null and not from.dead:
		from.core_reflect += amount * aug_v("ls_thornwall", "mult", 0.5)
		from.core_reflect_t += 0.0
		if from.core_reflect >= 6.0:
			var r: float = from.core_reflect
			from.core_reflect = 0.0
			game.damage_enemy(from, r, false, from.position, "core", null, Game.DMG_PIERCE_ARMOR, "aug:ls_thornwall")
	if t.hp <= 0.0:
		wreck(t)


func wreck(t: Tower) -> void:
	t.hp = 0.0
	t.wrecked = true
	game.towers.erase(t)
	wrecks.append(t)
	if game.selected_tower == t:
		game.selected_tower = null
	for e: Enemy in game.enemies:
		if e.siege == t:
			e.siege = null
			e.rejoin = true
	game.fx.debris(t.position, 12, 90.0, [Color("4a4652"), Color("2e2a36"), t.color().darkened(0.4)])
	game.fx.smoke(t.position, 6, Color(0.2, 0.18, 0.22, 0.7), 10.0, 18.0, 5.0, 1.4)
	game.fx.text(t.position + Vector2(0, -26), "TOWER DOWN", Color("ff6a5a"), 8, 1.4)
	game.add_shake(5.0)
	if Sfx.has_sound("tower_wreck"):   # 0.44 Last Stand bank
		Sfx.play("tower_wreck")
	else:
		Sfx.play("boom", 0.8)
	t.queue_redraw()


func rebuild_cost(t: Tower) -> int:
	return int(round(t.invested * num("rebuild_mult", 0.5) * aug_v("ls_rebuild", "cost_mult", 1.0)))


func wreck_at(p: Vector2, r: float = 14.0) -> Tower:
	for w: Tower in wrecks:
		if w.position.distance_to(p) <= r:
			return w
	return null


func try_rebuild(t: Tower) -> bool:
	if phase == "" or not wrecks.has(t):
		return false
	var c: int = rebuild_cost(t)
	if not game.spend(c, "rebuild"):
		game.hud.deny("rebuild")
		game.fx.text(t.position + Vector2(0, -26), "need %dg" % c, Color("ff7a6a"), 7, 0.9)
		Sfx.play("denied")
		return false
	wrecks.erase(t)
	t.wrecked = false
	game.towers.append(t)
	refresh_tower_hp(t, true)
	t.hp *= aug_v("ls_rebuild", "hp_mult", 1.0)
	t.pop_t = Tower.POP_TIME
	game.fx.text(t.position + Vector2(0, -26), "REBUILT", Color("8cf06b"), 8, 1.0)
	Sfx.play("upgrade")
	return true


## 0.43: between waves every wreck stands again, whole and free.
func repair_wrecks() -> void:
	for w: Tower in wrecks.duplicate():
		wrecks.erase(w)
		w.wrecked = false
		game.towers.append(w)
		refresh_tower_hp(w, true)
		w.pop_t = Tower.POP_TIME
		w.queue_redraw()


## 0.43: the keep fell: the wave is lost. Foes leave (no gold), the wave counts as fought, the shop opens.
func lose_wave() -> void:
	wave_lost = true
	game.spawn_queue.clear()
	game.pending_summons.clear()
	game.timers.clear()
	for e: Enemy in game.enemies:
		if not e.dead:
			game.fx.smoke(e.position, 2, Color(0.2, 0.18, 0.22, 0.6), 6.0, 10.0, 4.0, 0.8)
			e.dead = true
	game.fx.ring(Balance.CORE_POS, 20.0, 340.0, 0.8, Color(0.9, 0.2, 0.1, 0.8), 5.0, 0.62)
	game.add_shake(8.0)
	Sfx.play("defeat", 1.2, 0.2)
	game.core_hp = 1.0
	game._cleanup()
	game._wave_cleared()


## 0.43: the trophy row (one cup per wave).
func draw_trophies(h: CanvasItem, p: Vector2, s: float) -> void:
	for i in chapters():
		var c: Vector2 = p + Vector2(i * 12.0 * s, 0)
		var col: Color = Color("3a3238")
		if i < results.size():
			col = Color("ffd84a") if results[i] == 1 else Color("5a2a26")
		var boss: bool = is_boss_wave(i)
		h.draw_rect(Rect2(c + Vector2(-3, -3) * s, Vector2(6, 4) * s), Color(0, 0, 0, 0.8))
		h.draw_rect(Rect2(c + Vector2(-2.5, -2.5) * s, Vector2(5, 3) * s), col)
		h.draw_rect(Rect2(c + Vector2(-0.5, 0) * s, Vector2(1, 2) * s), col)
		h.draw_rect(Rect2(c + Vector2(-2, 2) * s, Vector2(4, 1) * s), col)
		if boss:
			h.draw_rect(Rect2(c + Vector2(-0.5, -5) * s, Vector2(1, 1) * s), Color("ff5a3a"))
		if i == results.size() - 1 and phase == "shop" and game.banner_t > 0.0:
			var g: float = 0.5 + 0.5 * sin(game.banner_t * 12.0)
			h.draw_rect(Rect2(c + Vector2(-4.5, -4.5) * s, Vector2(9, 8) * s), Color(1, 0.85, 0.3, g), false, 1.0)
		if i == game.wave_index and game.state == Game.State.WAVE:
			h.draw_rect(Rect2(c + Vector2(-4, -4) * s, Vector2(8, 8) * s), Color(1, 1, 1, 0.5), false, 1.0)


## 0.45 Soft Arcade: the same trophy row, small and muted (gold = won, dark red = lost, dim = to come);
## `cur` gets a thin line under it, boss waves a small red dot.
func draw_trophies_soft(h: CanvasItem, p: Vector2, cur: int, step: float = 8.0) -> void:
	var s: float = 0.75
	for i in chapters():
		var c: Vector2 = p + Vector2(i * step, 0)
		var col: Color = Color(0.35, 0.31, 0.34, 0.67)
		if i < results.size():
			col = Color(StandShop.SOFT_GOLD, 0.86) if results[i] == 1 else Color(0.43, 0.24, 0.21, 0.8)
		h.draw_rect(Rect2(c + Vector2(-2.5, -2.5) * s, Vector2(5, 3) * s), col)
		h.draw_rect(Rect2(c + Vector2(-0.5, 0.5) * s, Vector2(1, 1.5) * s), col)
		h.draw_rect(Rect2(c + Vector2(-2, 2) * s, Vector2(4, 1) * s), col)
		if is_boss_wave(i):
			h.draw_rect(Rect2(c + Vector2(-0.5, -5) * s, Vector2(1, 1)), Color(0.78, 0.43, 0.35, 0.8))
		if i == results.size() - 1 and phase == "shop" and game.banner_t > 0.0:
			var g: float = 0.5 + 0.5 * sin(game.banner_t * 12.0)
			h.draw_rect(Rect2(c + Vector2(-3.5, -3.5), Vector2(7, 6)), Color(1, 0.85, 0.4, 0.6 * g), false, 1.0)
		if i == cur:
			h.draw_rect(Rect2(c + Vector2(-3, 3.5), Vector2(6, 0.5)), Color(0.93, 0.89, 0.84, 0.63))


## Right click on a wreck in the shop: clear the rubble (frees the slot; Scavenger pays a little back).
func clear_wreck(t: Tower) -> void:
	if not wrecks.has(t):
		return
	wrecks.erase(t)
	if has("ls_scavenger"):
		var back: int = int(round(t.invested * aug_v("ls_scavenger", "refund", 0.25)))
		game.earn(back, t.position)
	game.fx.dust(t.position, 6, 8.0)
	Sfx.play("remove")
	t.queue_free()


# ================================================================ shop: lens levels and keep repair
func level_cost(stat: String) -> int:
	var L: Dictionary = (sect("cursor").get("levels", {}) as Dictionary).get(stat, {})
	return int(round(float(L.get("cost", 60.0)) * pow(float(L.get("growth", 1.35)), int(lv[stat]))))


func buy_level(stat: String) -> bool:
	if phase == "":
		return false
	if not game.spend(level_cost(stat), "lens"):
		game.hud.deny("lens:" + stat)
		Sfx.play("denied")
		return false
	lv[stat] = int(lv[stat]) + 1
	Sfx.play("upgrade", 1.0 + 0.05 * int(lv[stat]))
	game.fx.ring(deck_pos(), 4.0, 30.0, 0.4, color(), 2.0)
	return true


func repair_amount() -> float:
	return float((sect("repair") as Dictionary).get("hp", 60.0))


func repair_cost() -> int:
	var R: Dictionary = sect("repair")
	return int(round(float(R.get("cost", 60.0)) * pow(float(R.get("growth", 1.25)), repairs)))


func try_repair() -> bool:
	if phase == "" or game.core_hp >= game.core_max() - 0.5:
		Sfx.play("denied")
		return false
	if not game.spend(repair_cost(), "repair"):
		game.hud.deny("repair")
		Sfx.play("denied")
		return false
	repairs += 1
	game.core_hp = minf(game.core_max(), game.core_hp + repair_amount())
	game.fx.text(deck_pos() + Vector2(0, -16), "+%d" % int(repair_amount()), Color("8cf06b"), 9, 1.0)
	Sfx.play("heal")
	return true


## Damage the keep takes (Rampart 4: less).
func core_damage_mult() -> float:
	return num("keep_damage_mult", 1.0) * game.aug.set_value("rampart", "core_damage_mult", 1.0)


# ================================================================ augments
func has(id: String) -> bool:
	return game.aug.has(id)


func aug_v(id: String, key: String, fallback: float) -> float:
	if not game.aug.has(id):
		return fallback
	var c: Dictionary = game.aug.cfg(id)
	return float(c.get(key, fallback))


## A special just fired (from the lens): Sweeper, Tailwind Lens, Afterimage, Lamplighter's echo.
func on_special(t: Tower) -> float:
	var power: float = 0.0
	if has("ls_sweeper") and game.run_time - special_t <= aug_v("ls_sweeper", "window", 2.0):
		power += aug_v("ls_sweeper", "power", 0.3)
		game.fx.text(t.position + Vector2(0, -40), "SWEEP +%d%%" % int(aug_v("ls_sweeper", "power", 0.3) * 100.0), Color("ffd84a"), 7, 0.8)
	special_t = game.run_time
	if has("ls_afterimage"):
		var r: float = aug_v("ls_afterimage", "radius", 50.0)
		for e: Enemy in game.enemies:
			if not e.dead and e.body().distance_to(cur) <= r + e.radius:
				game.damage_enemy(e, aug_v("ls_afterimage", "damage", 40.0) * turret_mult(), true, e.body(), "cursor", null, 0, "aug:ls_afterimage")
		game.fx.ring(cur, 6.0, r, 0.35, Color(color().lightened(0.5), 0.9), 2.0)
	if game.character == "lamplighter" and turret != null and bell_cd <= 0.0 and t != turret:
		bell_cd = rn("echo_cd", 8.0)
		game.later(0.15, func() -> void:
			if turret != null and game.state == Game.State.WAVE:
				game._special_bell(turret, rn("echo_power", 0.6)))
	return power


func on_pick(id: String) -> void:
	match id:
		"ls_war_chest":
			game.earn(int(aug_v(id, "gold", 120.0)), Vector2.INF, false)
		"ls_keep_walls":
			game.core_hp = minf(game.core_max(), game.core_hp + aug_v(id, "heal", 100.0))
	for t: Tower in game.towers:
		refresh_tower_hp(t)


## The keep would fall: Copium Wall keeps it at 1 once per run.
func save_keep() -> bool:
	if has("ls_copium_wall") and not copium_used:
		copium_used = true
		game.core_hp = 1.0
		game.banner(">it's over... >it's never over", 2.5)
		game.fx.ring(Balance.CORE_POS, 10.0, 120.0, 0.8, Color("78cc4a"), 3.0)
		return true
	return false


# ================================================================ save
func snapshot() -> Dictionary:
	var w: Array = []
	for t: Tower in wrecks:
		w.append({"kind": t.kind, "x": t.position.x, "y": t.position.y, "levels": Array(t.levels), "inv": t.invested, "fp": t.first_path, "oc": t.overcharge, "tm": t.target_mode, "ml": t.mlv})
	return {"lv": lv.duplicate(), "wrecks": w, "repairs": repairs, "copium": copium_used, "xp": xp, "level": level, "shop": shop.snapshot(),
		"trophies": trophies, "results": Array(results), "lost": wave_lost,
		"walls": walls.snapshot()}


func apply(d: Dictionary) -> void:
	var l: Dictionary = d.get("lv", {})
	for s: String in STATS:
		lv[s] = int(l.get(s, 0))
	xp = float(d.get("xp", 0.0))
	level = int(d.get("level", 1))
	trophies = int(d.get("trophies", 0))
	results.clear()
	for rv: Variant in d.get("results", []):
		results.append(int(rv))
	wave_lost = bool(d.get("lost", false))
	shop.apply(d.get("shop", {}))
	repairs = int(d.get("repairs", 0))
	copium_used = bool(d.get("copium", false))
	for t: Tower in wrecks:
		t.queue_free()
	wrecks.clear()
	for wd: Dictionary in d.get("wrecks", []):
		var t2: Tower = game._create_tower(String(wd["kind"]), Vector2(float(wd["x"]), float(wd["y"])))
		var lvls: Array = wd.get("levels", [0, 0, 0])
		for p in lvls.size():
			t2.levels[p] = int(lvls[p])
		t2.first_path = int(wd.get("fp", -1))
		t2.invested = int(wd.get("inv", 0))
		t2.overcharge = int(wd.get("oc", 0))
		t2.target_mode = String(wd.get("tm", t2.target_mode))
		t2.mlv = int(wd.get("ml", 1))
		game.towers.erase(t2)
		t2.wrecked = true
		t2.hp = 0.0
		wrecks.append(t2)
	for t3: Tower in game.towers:
		if t3.mlv <= 0:
			t3.mlv = 1   # 0.39 saves: towers count as level 1 (their upgrade tiers stay)
		refresh_tower_hp(t3, true)
	phase = ""
	make_path()
	walls.apply(d.get("walls", {}))
	make_turret()


# ================================================================ drawing (the lens)
func _draw() -> void:
	if not on() or game.state != Game.State.WAVE or phase != "":
		return
	var c: Color = color()
	var r: float = radius()
	var k: float = clampf(1.0 - pulse_t / 0.18, 0.0, 1.0)   # tick pulse
	# Vesper's light lines and the ember trail
	for ln: Dictionary in light_lines:
		var a: float = clampf(float(ln["t"]) / rn("line_time", 1.0), 0.0, 1.0)
		draw_line(ln["a"], ln["b"], Color(1.0, 0.9, 0.6, 0.35 * a), 5.0)
		draw_line(ln["a"], ln["b"], Color(1.0, 0.98, 0.85, 0.8 * a), 1.5)
	for em: Dictionary in embers:
		var ea: float = clampf(float(em["t"]) / aug_v("ls_ember_trail", "time", 2.0), 0.0, 1.0)
		draw_circle(em["pos"], 5.0 * ea + 1.0, Color(1.0, 0.45, 0.15, 0.35 * ea))
		draw_circle(em["pos"], 1.5, Color(1.0, 0.8, 0.4, 0.8 * ea))
	if has("ls_twin_lens"):
		var tr: float = r * aug_v("ls_twin_lens", "radius_mult", 0.6)
		draw_circle(_twin, tr, Color(c, 0.07))
		draw_arc(_twin, tr, 0.0, TAU, 40, Color(c, 0.45), 1.0)
	draw_circle(cur, r, Color(c, 0.10 + 0.08 * k))
	draw_circle(cur, r * (0.55 + 0.1 * k), Color(c.lightened(0.3), 0.05 + 0.05 * k))
	draw_arc(cur, r, 0.0, TAU, 56, Color(c.lightened(0.2), 0.75 + 0.25 * k), 1.5 + k)
	var cg: float = game.tf.combo_glow()   # 0.43: the rim brightens with the hit combo
	if cg > 0.0:
		draw_arc(cur, r + 1.5, 0.0, TAU, 56, Color(c.lightened(0.6), 0.25 + 0.5 * cg), 1.0 + 1.5 * cg)
	# the pulse ring runs out from the centre on every tick
	var pr: float = r * clampf(pulse_t / 0.18, 0.0, 1.0)
	if pulse_t < 0.18:
		draw_arc(cur, pr, 0.0, TAU, 40, Color(1, 1, 1, 0.35 * (1.0 - pulse_t / 0.18)), 1.0)
	# four tick marks that spin a little with each tick
	var rot: float = tick_n * 0.35
	for i in 4:
		var d: Vector2 = Vector2.from_angle(rot + i * TAU / 4.0)
		draw_line(cur + d * (r - 4.0), cur + d * (r + 2.0), Color(c.lightened(0.5), 0.9), 1.5)
	# centre: what fires the specials
	draw_rect(Rect2(cur - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 0.9))
	if has("ls_focus_lens") and still_t >= aug_v("ls_focus_lens", "after", 0.5):
		draw_arc(cur, r + 4.0, 0.0, TAU, 40, Color("ffe14a", 0.6), 1.0)
	if game.character == "latch" and hold_foe != null and hold_t > 0.0:
		draw_arc(hold_foe.body(), 10.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(hold_t / rn("hold_time", 1.0), 0.0, 1.0), 24, Color("c8a0fa"), 2.0)


# ================================================================ HUD (drawn by Hud when the mode is on)
const SHOP_X: float = 446.0
const SHOP_W: float = 190.0


## Top-left label: chapter and clock, or the Endless count.
func top_label() -> String:
	var ch: int = game.wave_index + 1
	var t: float = game.wave_time if game.state == Game.State.WAVE else 0.0
	var clock: String = "%d:%02d" % [int(t) / 60, int(t) % 60]
	if game.wave_index >= chapters():
		return "ENDLESS %d  %s" % [ch - chapters(), clock]
	if waves_mode():
		return clock   # 0.43: the wave count sits next to the trophy row under the bar
	return "CH %d/%d  %s" % [mini(ch, chapters()), chapters(), clock]


## Short lens stats for the top bar.
func lens_chip() -> String:
	return "LENS %d  r%d  %.1f/s" % [roundi(damage()), roundi(radius()), 1.0 / maxf(0.01, interval())]


## The chapter clock under the top bar: the boss mark, then overtime in red.
func draw_clock(h: Hud) -> void:
	if waves_mode():
		draw_trophies(h, Vector2(14, 31), 1.0)
		Hud.text(h, Vector2(140, 34), "WAVE %d/%d" % [mini(game.wave_index + 1, chapters()), chapters()], 8, Color("f0d8cc"))
	else:
		_draw_level_bar(h)
	var r: Rect2 = Rect2(0, 23, 640, 3)
	var k: float = clampf(game.wave_time / chapter_time(), 0.0, 1.0)
	h.draw_rect(r, Color(0, 0, 0, 0.6))
	h.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color("b0261e").lerp(Color("ff7a4a"), 0.3))
	if waves_mode() and not is_boss_wave():
		return
	var bx: float = 640.0 * boss_at() / chapter_time()
	h.draw_rect(Rect2(bx - 1, 23, 2, 5), Color("f0d8cc"))
	# a small skull over the boss mark
	h.draw_circle(Vector2(bx, 31), 3.0, Color("f0d8cc") if not chiefs_spawned else Color("ff5a3a"))
	h.draw_rect(Rect2(bx - 2, 32, 1, 1), Color.BLACK)
	h.draw_rect(Rect2(bx + 1, 32, 1, 1), Color.BLACK)
	if game.wave_time > chapter_time() and not routed:
		Hud.text(h, Vector2(634, 36), "OVERTIME", 7, Color("ff7a6a", 0.6 + 0.4 * sin(h.anim * 6.0)), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_level_bar(h: Hud) -> void:
	# 0.40: the level bar under the clock (a gem with the level, purple fill)
	var xr: Rect2 = Rect2(14, 28, 180, 4)
	h.draw_rect(xr.grow(1), Color(0, 0, 0, 0.7))
	var xk: float = clampf(xp / maxf(1.0, xp_need()), 0.0, 1.0)
	h.draw_rect(Rect2(xr.position, Vector2(xr.size.x * xk, xr.size.y)), Color("8c6aff"))
	h.draw_rect(Rect2(xr.position, Vector2(xr.size.x * xk, 1)), Color("d8ccff"))
	StandShop.icon(h, "xp", Vector2(8, 30))
	Hud.text(h, Vector2(198, 34), str(level), 8, Color("d8ccff"))


func _stat_now(st: String) -> String:
	match st:
		"damage": return "%d" % roundi(damage())
		"radius": return "%d" % roundi(radius())
		"rate": return "%.1f/s" % (1.0 / maxf(0.01, interval()))
		"crit": return "%d%%" % roundi(crit_chance() * 100.0)
	return ""


## A build card in the build bar: greyed and locked when this shop does not sell it.
func card_locked(_kind: String) -> bool:
	return false   # 0.40: no build bar in Last Stand (towers come from the bench)


## The keep (drawn under the runner and over the foes in front of it, see the z order in update()).
class KeepArt extends Node2D:
	var stand: Stand

	func _process(_dt: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		if stand == null or not stand.on():
			return
		var g: Game = stand.game
		var p: Vector2 = Balance.CORE_POS
		var jolt: Vector2 = Vector2.ZERO
		if g.core_jolt > 0.0:
			jolt = Vector2(sin(g.run_time * 90.0), cos(g.run_time * 70.0)) * (g.core_jolt / 0.22) * 1.2
		# soft contact shadow under the platform
		draw_set_transform(p + Vector2(0, 4), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 54.0, Color(0.02, 0.01, 0.04, 0.32))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var hurt: float = 1.0 - clampf(g.core_hp / maxf(1.0, g.core_max()), 0.0, 1.0)
		var mod: Color = Color(1.0, 1.0 - hurt * 0.25, 1.0 - hurt * 0.3)
		if Art.hd2.has("keep"):
			Art.draw_at_foot(self, "keep", p + jolt, g.core_flash > 0.0, false, mod)
		else:
			draw_circle(p, 24.0, Color("4c4856"))
		# the door ember breathes; lower health = it gutters
		var fl: float = 0.6 + 0.4 * sin(g.run_time * 3.0 + sin(g.run_time * 7.0))
		draw_circle(p + Vector2(0, -10), 6.0 + 2.0 * fl, Color(1.0, 0.45, 0.15, 0.10 * fl))


## Dusk atmosphere over the floor: drifting fog banks and rising embers (looks only, own RNG).
class Atmos extends Node2D:
	var stand: Stand
	var motes: Array[Dictionary] = []
	var t: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	func _ready() -> void:
		rng.seed = 7

	func _process(dt: float) -> void:
		if not visible:
			return
		t += dt
		if motes.size() < 26 and rng.randf() < dt * 6.0:
			var src: Array[Vector2] = [Vector2(250, 128), Vector2(390, 128), Vector2(250, 240), Vector2(390, 240), Balance.CORE_POS + Vector2(0, -40)]
			var s: Vector2 = src[rng.randi_range(0, src.size() - 1)] if rng.randf() < 0.6 else Vector2(rng.randf() * 640.0, 360.0 + 4.0)
			motes.append({"p": s + Vector2(rng.randf_range(-6, 6), 0), "v": Vector2(rng.randf_range(-6, 10), rng.randf_range(-26, -12)), "t": 0.0, "life": rng.randf_range(2.0, 5.0)})
		for i in range(motes.size() - 1, -1, -1):
			var m: Dictionary = motes[i]
			m["t"] = float(m["t"]) + dt
			m["p"] = (m["p"] as Vector2) + (m["v"] as Vector2) * dt + Vector2(sin(t * 2.0 + i) * 4.0 * dt, 0)
			if float(m["t"]) >= float(m["life"]):
				motes.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		# fog banks: wide soft ellipses that drift across slowly
		for i in 4:
			var y: float = 70.0 + i * 78.0
			var x: float = fmod(t * (6.0 + i * 2.0) + i * 170.0, 900.0) - 130.0
			draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0, 0.28))
			draw_circle(Vector2.ZERO, 120.0, Color(0.55, 0.5, 0.62, 0.05))
			draw_circle(Vector2.ZERO, 70.0, Color(0.6, 0.55, 0.68, 0.04))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for m: Dictionary in motes:
			var k: float = float(m["t"]) / float(m["life"])
			var a: float = sin(k * PI)
			draw_rect(Rect2((m["p"] as Vector2) - Vector2(0.5, 0.5), Vector2(1, 1)), Color(1.0, 0.62, 0.3, 0.85 * a))
			draw_rect(Rect2((m["p"] as Vector2) - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.45, 0.2, 0.18 * a))
