class_name Ambience
extends Node2D
## 0.18 ground life (jan 2026-12-02): pigeons that peck about and scatter when the runner or a foe
## comes close, leaves blowing across the square, butterflies by day and fireflies (and moths round
## the lamps) at night. Looks only: nothing here touches combat, and it all sits under towers and foes.
## Numbers per map in the arena table -> "ambience".

var game: Game
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var t: float = 0.0
var night: float = 0.0           # 0 = day, 1 = full night (follows the floor's lamp amount / day step)

## pigeon: pos, z (height), vel, state (0 ground, 1 flying off, 2 away, 3 landing), timer, face, peck, flap
var pigeons: Array[Dictionary] = []
var leaves: Array[Dictionary] = []
var bugs: Array[Dictionary] = []   # butterflies and fireflies: pos, goal, kind, phase, col, a
var _leaf_t: float = 1.0

const BUTTERFLY_COLS: Array = ["f4f0ff", "ffd84a", "f08ac0", "9ad0ff"]
const LEAF_COLS: Array = ["d08a3a", "c8662e", "e0b04a", "a8582a"]


func _ready() -> void:
	z_as_relative = false
	z_index = -4
	reset()


func cfg(key: String, def: Variant) -> Variant:
	return Balance.AMBIENCE.get(key, def)


## Fresh ambience for the current map (new run, map change).
func reset() -> void:
	rng.seed = 18
	pigeons.clear()
	leaves.clear()
	bugs.clear()
	var flock: int = maxi(1, int(cfg("flock", 3)))
	var n: int = int(cfg("pigeons", 0))
	var centre: Vector2 = Vector2.ZERO
	for i in n:
		if i % flock == 0:
			centre = _open_spot(Vector2(-999, -999))
		var p: Vector2 = centre + Vector2(rng.randf_range(-8, 8), rng.randf_range(-5, 5))
		pigeons.append({"pos": p, "z": 0.0, "vel": Vector2.ZERO, "state": 0, "timer": rng.randf_range(0.5, 2.0),
				"face": 1.0 if rng.randf() < 0.5 else -1.0, "peck": 0.0, "flap": rng.randf() * TAU, "home": centre})
	for i in int(cfg("butterflies", 0)):
		bugs.append(_bug("butterfly"))
	for i in int(cfg("fireflies", 0)):
		bugs.append(_bug("firefly"))
	if bool(cfg("moths", false)):
		for l: Vector2 in cfg("lamps", []):
			for k in 2:
				bugs.append({"kind": "moth", "pos": l + Vector2(0, -16), "lamp": l, "phase": rng.randf() * TAU, "a": 0.0, "goal": l, "col": Color("e8e0d0")})


func _bug(kind: String) -> Dictionary:
	var p: Vector2 = _open_spot(Vector2(-999, -999), 0.0)
	return {"kind": kind, "pos": p, "goal": p, "phase": rng.randf() * TAU, "a": 0.0,
			"col": Color(BUTTERFLY_COLS[rng.randi() % BUTTERFLY_COLS.size()]) if kind == "butterfly" else Color("e8ff8a")}


## A place on open ground: off the lane, the core and towers, away from `avoid`.
func _open_spot(avoid: Vector2, lane_pad: float = 18.0) -> Vector2:
	for i in 60:
		var p: Vector2 = Vector2(rng.randf_range(Balance.VIEW.position.x + 20, Balance.VIEW.end.x - 20), rng.randf_range(Balance.VIEW.position.y + Balance.PLAY_TOP + 16, Balance.VIEW.end.y - (360.0 - Hud.BUILD_BAR_Y) - 20))
		if lane_pad > 0.0 and Game.distance_to_lanes(p) < lane_pad:
			continue
		if p.distance_to(Balance.CORE_POS) < 40.0 or p.distance_to(avoid) < 70.0:
			continue
		var by_prop: bool = false
		for l: Vector2 in cfg("props", []):
			if l.distance_to(p) < 16.0:
				by_prop = true
		if by_prop:
			continue
		# 0.26: pigeons do not land on water, hedges or cliff faces
		if not Balance.build_ground(p):
			continue
		var ok: bool = true
		if game != null:
			for tw: Tower in game.towers:
				if tw.position.distance_to(p) < 16.0:
					ok = false
					break
		if ok:
			return p
	return Vector2(40, Balance.PLAY_TOP + 30)


## How dark it is: the floor's lamp amount on art maps, the day step's lamps on plain ones.
func _night() -> float:
	if game.arena.floor_tex != null:
		return game.arena.lamps
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	if steps.is_empty():
		return 0.0
	return float(steps[Arena.step_for_wave(game.wave_index)].get("lamps", 0.0))


func _process(delta: float) -> void:
	if game == null or game.paused:
		return
	update(minf(delta, 1.0 / 30.0))
	queue_redraw()


func update(dt: float) -> void:
	t += dt
	night = move_toward(night, _night(), dt * 0.5)
	_update_pigeons(dt)
	_update_leaves(dt)
	_update_bugs(dt)


# ---------------------------------------------------------------- pigeons

func _threat(p: Vector2) -> Vector2:
	var d: float = float(cfg("scare_dist", 30.0))
	if game.player.position.distance_to(p) < d:
		return game.player.position
	for e: Enemy in game.enemies:
		if not e.dead and e.position.distance_to(p) < d:
			return e.position
	return Vector2.INF


func scare(p: Dictionary, from: Vector2) -> void:
	if int(p["state"]) != 0 and int(p["state"]) != 3:
		return
	var away: Vector2 = (Vector2(p["pos"]) - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2.UP
	away = (away + Vector2(0, -0.6)).normalized().rotated(rng.randf_range(-0.4, 0.4))
	p["state"] = 1
	p["vel"] = away * rng.randf_range(70, 95)
	p["face"] = signf(away.x) if away.x != 0.0 else 1.0
	p["timer"] = 0.0
	# the rest of the flock goes too
	for q: Dictionary in pigeons:
		if q != p and int(q["state"]) == 0 and Vector2(q["pos"]).distance_to(p["pos"]) < 26.0:
			scare(q, from)


func _update_pigeons(dt: float) -> void:
	var ret: Array = cfg("pigeon_return", [8.0, 16.0])
	for p: Dictionary in pigeons:
		var st: int = int(p["state"])
		p["flap"] = float(p["flap"]) + dt * (26.0 if st == 1 or st == 3 else 0.0)
		match st:
			0:
				var th: Vector2 = _threat(p["pos"])
				if th != Vector2.INF:
					scare(p, th)
					continue
				p["peck"] = maxf(0.0, float(p["peck"]) - dt)
				p["timer"] = float(p["timer"]) - dt
				if float(p["timer"]) <= 0.0:
					p["timer"] = rng.randf_range(0.6, 2.2)
					if rng.randf() < 0.55:
						p["peck"] = 0.35
					else:
						# a little hop, staying near the flock
						var to_home: Vector2 = (Vector2(p["home"]) - Vector2(p["pos"])) * 0.3
						var hop: Vector2 = Vector2(rng.randf_range(-5, 5), rng.randf_range(-3, 3)) + to_home
						p["pos"] = Vector2(p["pos"]) + hop.limit_length(6.0)
						if hop.x != 0.0:
							p["face"] = signf(hop.x)
			1:
				p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * dt
				p["z"] = float(p["z"]) + dt * 34.0
				p["timer"] = float(p["timer"]) + dt
				var pos: Vector2 = p["pos"]
				if float(p["timer"]) > 2.5 or pos.x < Balance.VIEW.position.x - 20 or pos.x > Balance.VIEW.end.x + 20 or pos.y - float(p["z"]) < Balance.VIEW.position.y - 20:
					p["state"] = 2
					p["timer"] = rng.randf_range(float(ret[0]), float(ret[1]))
			2:
				p["timer"] = float(p["timer"]) - dt
				if float(p["timer"]) <= 0.0:
					# land somewhere quiet, away from the runner
					var spot: Vector2 = _open_spot(game.player.position)
					p["home"] = spot
					p["goal"] = spot + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 4))
					p["z"] = 60.0
					p["pos"] = Vector2(p["goal"]) + Vector2(-50.0 if rng.randf() < 0.5 else 50.0, 0)
					p["face"] = signf(Vector2(p["goal"]).x - Vector2(p["pos"]).x)
					p["state"] = 3
			3:
				var goal: Vector2 = p["goal"]
				p["pos"] = Vector2(p["pos"]).move_toward(goal, dt * 50.0)
				p["z"] = maxf(0.0, float(p["z"]) - dt * 60.0)
				if Vector2(p["pos"]).distance_to(goal) < 0.5 and float(p["z"]) <= 0.0:
					p["state"] = 0
					p["timer"] = rng.randf_range(0.5, 1.5)
				elif _threat(goal) != Vector2.INF:
					p["state"] = 2
					p["timer"] = rng.randf_range(2.0, 4.0)


# ---------------------------------------------------------------- leaves and bugs

func _update_leaves(dt: float) -> void:
	var wind: Vector2 = cfg("wind", Vector2(24, 5))
	var gust: float = 1.0 + 0.6 * maxf(0.0, sin(t * 0.37) * sin(t * 0.91))
	_leaf_t -= dt
	var every: Array = cfg("leaf_every", [2.5, 6.0])
	if _leaf_t <= 0.0 and leaves.size() < int(cfg("leaf_max", 6)):
		_leaf_t = rng.randf_range(float(every[0]), float(every[1]))
		var y0: float = rng.randf_range(Balance.PLAY_TOP + 10, Hud.BUILD_BAR_Y - 10)
		var x0: float = Balance.VIEW.position.x - 6.0 if wind.x >= 0.0 else Balance.VIEW.end.x + 6.0
		leaves.append({"pos": Vector2(x0, y0), "spin": rng.randf() * TAU, "rate": rng.randf_range(3, 7) * (1.0 if rng.randf() < 0.5 else -1.0),
				"col": Color(LEAF_COLS[rng.randi() % LEAF_COLS.size()]), "ph": rng.randf() * TAU, "sp": rng.randf_range(0.8, 1.3)})
	for i in range(leaves.size() - 1, -1, -1):
		var l: Dictionary = leaves[i]
		var v: Vector2 = wind * gust * float(l["sp"]) + Vector2(0, sin(t * 2.2 + float(l["ph"])) * 9.0)
		l["pos"] = Vector2(l["pos"]) + v * dt
		l["spin"] = float(l["spin"]) + float(l["rate"]) * dt * gust
		var p: Vector2 = l["pos"]
		if not Balance.VIEW.grow(12.0).has_point(p):
			leaves.remove_at(i)


func _update_bugs(dt: float) -> void:
	for b: Dictionary in bugs:
		var kind: String = b["kind"]
		var want: float = 0.0
		match kind:
			"butterfly": want = clampf(1.0 - night * 2.0, 0.0, 1.0)
			"firefly": want = clampf(night * 2.0 - 0.6, 0.0, 1.0)
			"moth": want = night
		b["a"] = move_toward(float(b["a"]), want, dt * 0.6)
		b["phase"] = float(b["phase"]) + dt
		if kind == "moth":
			var l: Vector2 = b["lamp"]
			var ph: float = float(b["phase"])
			b["pos"] = l + Vector2(cos(ph * 2.3) * 7.0, -17.0 + sin(ph * 3.1) * 4.0)
			continue
		var pos: Vector2 = b["pos"]
		var goal: Vector2 = b["goal"]
		var speed: float = 16.0 if kind == "butterfly" else 6.0
		if pos.distance_to(goal) < 3.0:
			b["goal"] = (pos + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 40))).clamp(
					Balance.VIEW.position + Vector2(10, Balance.PLAY_TOP + 10), Balance.VIEW.end - Vector2(10, 360.0 - Hud.BUILD_BAR_Y + 10))
		var wob: Vector2 = Vector2(0, sin(float(b["phase"]) * (9.0 if kind == "butterfly" else 2.0)) * (10.0 if kind == "butterfly" else 3.0))
		b["pos"] = pos + ((goal - pos).normalized() * speed + wob) * dt


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	Prof.begin(&"draw ambience")
	_draw_body()
	Prof.end(&"draw ambience")


func _draw_body() -> void:
	var dim: Color = game.arena.tint if game.arena.floor_tex != null else Color(1, 1, 1).lerp(Color(0.55, 0.58, 0.8), night)
	for l: Dictionary in leaves:
		var p: Vector2 = l["pos"]
		var d: Vector2 = Vector2.from_angle(float(l["spin"]))
		var c: Color = (l["col"] as Color) * dim
		draw_rect(Rect2((p - d).floor(), Vector2.ONE), c)
		draw_rect(Rect2(p.floor(), Vector2.ONE), c.lightened(0.15))
		if absf(d.y) > 0.4:
			draw_rect(Rect2((p + d).floor(), Vector2.ONE), c.darkened(0.25))
	for p: Dictionary in pigeons:
		if int(p["state"]) != 2:
			_draw_pigeon(p, dim)
	for b: Dictionary in bugs:
		var a: float = float(b["a"])
		if a <= 0.01:
			continue
		var pos: Vector2 = (b["pos"] as Vector2).floor()
		match String(b["kind"]):
			"butterfly":
				var open_w: bool = fmod(float(b["phase"]) * 9.0, 2.0) < 1.0
				var c: Color = (b["col"] as Color) * dim
				c.a = a
				draw_rect(Rect2(pos + Vector2(0, 8), Vector2(2, 1)), Color(0, 0, 0, 0.18 * a))   # shadow on the ground
				draw_rect(Rect2(pos, Vector2(1, 2)), Color(0.2, 0.15, 0.2, a))
				if open_w:
					draw_rect(Rect2(pos + Vector2(-2, -1), Vector2(2, 2)), c)
					draw_rect(Rect2(pos + Vector2(1, -1), Vector2(2, 2)), c)
				else:
					draw_rect(Rect2(pos + Vector2(-1, -1), Vector2(1, 2)), c)
					draw_rect(Rect2(pos + Vector2(1, -1), Vector2(1, 2)), c)
			"firefly":
				var blink: float = clampf(sin(float(b["phase"]) * 1.7 + pos.x) * 1.6 - 0.2, 0.0, 1.0) * a
				if blink > 0.02:
					draw_circle(pos + Vector2(0.5, 0.5), 3.0, Color(0.85, 1.0, 0.45, 0.16 * blink))
					draw_rect(Rect2(pos, Vector2.ONE), Color(0.95, 1.0, 0.6, blink))
			"moth":
				var flick: bool = fmod(float(b["phase"]) * 14.0, 2.0) < 1.0
				draw_rect(Rect2(pos, Vector2(2 if flick else 1, 1)), Color(0.95, 0.9, 0.8, 0.8 * a))


func _draw_pigeon(p: Dictionary, dim: Color) -> void:
	var pos: Vector2 = (p["pos"] as Vector2).floor()
	var z: float = float(p["z"])
	var f: float = float(p["face"])
	var st: int = int(p["state"])
	var body: Color = Color("8a8a9a") * dim
	var head: Color = Color("6a6a7c") * dim
	var wing: Color = Color("a6a6b6") * dim
	# shadow stays on the ground and shrinks as it climbs
	var sr: float = maxf(0.8, 2.5 - z * 0.03)
	draw_set_transform(pos + Vector2(0, 1.5), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, sr, Color(0.08, 0.05, 0.12, 0.3 * clampf(1.0 - z / 60.0, 0.2, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var b: Vector2 = pos - Vector2(0, roundf(z))
	if st == 0:
		var peck: bool = float(p["peck"]) > 0.0 and fmod(float(p["peck"]) * 12.0, 2.0) < 1.0
		draw_rect(Rect2(b + Vector2(-2, -1), Vector2(4, 2)), body)
		draw_rect(Rect2(b + Vector2(-2 if f > 0 else 1, -1), Vector2(1, 1)), wing)
		var hp: Vector2 = b + (Vector2(2, 0) if peck else Vector2(1, -2)) * Vector2(f, 1)
		if f < 0:
			hp.x -= 1
		draw_rect(Rect2(hp, Vector2(2 if not peck else 1, 1 if peck else 2)), head)
		draw_rect(Rect2(hp + Vector2(2 if f > 0 else -1, 1 if not peck else 0), Vector2(1, 1)), Color("e8a040") * dim)
	else:
		var up: bool = fmod(float(p["flap"]), TAU) < PI
		draw_rect(Rect2(b + Vector2(-2, -1), Vector2(4, 2)), body)
		draw_rect(Rect2(b + Vector2(2 if f > 0 else -3, -2), Vector2(1, 1)), head)
		if up:
			draw_rect(Rect2(b + Vector2(-3, -3), Vector2(2, 2)), wing)
			draw_rect(Rect2(b + Vector2(1, -3), Vector2(2, 2)), wing)
		else:
			draw_rect(Rect2(b + Vector2(-4, 0), Vector2(3, 1)), wing)
			draw_rect(Rect2(b + Vector2(1, 0), Vector2(3, 1)), wing)
