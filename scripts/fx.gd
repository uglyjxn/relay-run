class_name Fx
extends Node2D
## Lightweight visual effects: rings, floating text, sparks, lightning, dust and falling foes.
## 0.15 polish: outlined text, merged damage numbers, enemy death pops, dust puffs, and floating
## text that keeps clear of the banner band.

var rings: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var corpses: Array[Dictionary] = []   # 0.15: foes squash, tip over and fade instead of vanishing
var puffs: Array[Dictionary] = []     # 0.15: dust from feet, dashes and specials
var flashes: Array[Dictionary] = []   # 0.16: muzzle flashes and blast cores (filled, fading discs)
var waves: Array[Dictionary] = []     # 0.16: sound-wave arcs off a ringing Bell
var decals: Array[Dictionary] = []    # 0.16: scorch marks and stuck bolts, drawn under the actors
var beams: Array[Dictionary] = []     # 0.28: straight light beams (Prism Relay Refraction)
var _floor: Node2D = null
## 0.15: screen band (y from, y to) that floating text must avoid while a banner is up. ZERO = none.
var band: Vector2 = Vector2.ZERO

const MERGE_TIME := 0.3     # hits on one foe within this time add up into one number
const CORPSE_TIME := 0.34
const MAX_SPARKS: int = 180
const MAX_DUST: int = 48
var _damage_texts: Dictionary[int, Dictionary] = {}
var _ambient_time: float = 0.0


func _ready() -> void:
	z_index = 6
	_floor = Node2D.new()
	_floor.z_as_relative = false
	_floor.z_index = -5
	add_child(_floor)
	_floor.draw.connect(_draw_floor)


func ring(pos: Vector2, r0: float, r1: float, dur: float, col: Color, width: float = 2.0, flat: float = 1.0) -> void:
	rings.append({"pos": pos, "r0": r0, "r1": r1, "t": 0.0, "dur": dur, "col": col, "w": width, "flat": flat})


func text(pos: Vector2, s: String, col: Color, size: int = 8, dur: float = 0.7, rise: float = 24.0) -> void:
	texts.append({"pos": pos + Vector2(randf_range(-3, 3), 0), "s": s, "col": col, "size": size, "t": 0.0, "dur": dur, "rise": rise})


## 0.15: a damage number. Quick hits on the same foe merge into one rolling number that pops
## a little each time it grows, so "29 29 29" becomes one "87".
func damage(uid: int, pos: Vector2, amount: float, col: Color, size: int, dur: float) -> void:
	var d: Dictionary = _damage_texts.get(uid, {})
	if not d.is_empty() and float(d["t"]) < MERGE_TIME:
		d["val"] = float(d["val"]) + amount
		d["s"] = str(roundi(float(d["val"])))
		d["size"] = maxi(int(d["size"]), size)
		if size >= int(d["size"]):
			d["col"] = col
		d["t"] = 0.0
		d["pop"] = 0.12
		d["dur"] = maxf(float(d["dur"]), dur)
		return
	d = {"pos": pos + Vector2(randf_range(-3, 3), 0), "s": str(roundi(amount)), "col": col, "size": size,
		"t": 0.0, "dur": dur, "rise": 22.0, "uid": uid, "val": amount, "pop": 0.12}
	_damage_texts[uid] = d
	texts.append(d)


func spark(pos: Vector2, col: Color, count: int = 4, speed: float = 60.0) -> void:
	for i in count:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(speed * 0.4, speed)
		add_spark({"pos": pos, "vel": v, "t": 0.0, "dur": randf_range(0.2, 0.4), "col": col})


func add_spark(particle: Dictionary) -> void:
	if sparks.size() < MAX_SPARKS:
		sparks.append(particle)


func puff(pos: Vector2, col: Color) -> void:
	spark(pos, col, 5, 40.0)


## 0.15: soft dust puffs (feet, dash starts, special recoil). `count` puffs spread around pos.
func dust(pos: Vector2, count: int = 1, spread: float = 3.0, col: Color = Color(0.86, 0.8, 0.7, 0.55), size: float = 2.5, rng: RandomNumberGenerator = null) -> void:
	for i in count:
		var dir: Vector2 = Vector2.from_angle((rng.randf() if rng else randf()) * TAU)
		var offset: float = rng.randf_range(0.0, spread) if rng else randf_range(0.0, spread)
		var speed: float = rng.randf_range(6.0, 16.0) if rng else randf_range(6.0, 16.0)
		var duration: float = rng.randf_range(0.3, 0.5) if rng else randf_range(0.3, 0.5)
		var scale_factor: float = rng.randf_range(0.8, 1.2) if rng else randf_range(0.8, 1.2)
		add_puff({"pos": pos + dir * offset, "vel": dir * speed + Vector2(0, -6),
			"t": 0.0, "dur": duration, "col": col, "size": size * scale_factor})


## 0.15: a ring of dust around pos (special recoil at the tower base).
func dust_ring(pos: Vector2, radius: float, count: int, col: Color = Color(0.86, 0.8, 0.7, 0.6)) -> void:
	for i in count:
		var dir: Vector2 = Vector2.from_angle(i * TAU / count + randf_range(-0.2, 0.2))
		add_puff({"pos": pos + Vector2(dir.x, dir.y * 0.5) * radius, "vel": Vector2(dir.x, dir.y * 0.5) * randf_range(20.0, 34.0),
			"t": 0.0, "dur": randf_range(0.35, 0.55), "col": col, "size": randf_range(2.5, 3.5)})


## 0.15: a defeated foe: a white flash, a squash, then it tips over and fades.
## `feet` is the point the sprite stands on, `key` the frame it showed when it died.
func add_puff(particle: Dictionary) -> void:
	if puffs.size() < MAX_DUST:
		puffs.append(particle)


func corpse(key: String, feet: Vector2, lift: float, flip: bool, scale_k: float, tip_dir: float) -> void:
	if not Art.tex.has(key):
		return
	corpses.append({"key": key, "pos": feet, "lift": lift, "flip": flip, "scale": scale_k, "dir": tip_dir, "t": 0.0})


## 0.16: lightning keeps its control points and re-jags every 35 ms with two forks, drawn as a
## soft glow, a coloured arc and a white core.
func lightning(points: Array[Vector2], col: Color, dur: float = 0.22) -> void:
	if points.size() < 2:
		return
	var d: Dictionary = {"ctrl": points.duplicate(), "t": 0.0, "dur": dur, "col": col, "jt": 0.0}
	_jag(d)
	bolts.append(d)


func _jag(d: Dictionary) -> void:
	var points: Array[Vector2] = d["ctrl"]
	var jagged: Array[Vector2] = []
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n: Vector2 = (b - a).orthogonal().normalized()
		var segs: int = maxi(2, int(a.distance_to(b) / 7.0))
		for s in segs:
			var k: float = float(s) / segs
			var off: float = 0.0 if s == 0 else randf_range(-5.0, 5.0)
			jagged.append(a.lerp(b, k) + n * off)
	jagged.append(points[points.size() - 1])
	d["pts"] = jagged
	var forks: Array = []
	if jagged.size() > 2:
		for i in 2:
			var j: int = randi_range(1, jagged.size() - 2)
			var p: Vector2 = jagged[j]
			var ang: float = (jagged[j + 1] - p).angle() + randf_range(-1.1, 1.1)
			var l: float = randf_range(5.0, 10.0)
			forks.append(PackedVector2Array([p, p + Vector2.from_angle(ang) * l * 0.5 + Vector2(randf_range(-2, 2), randf_range(-2, 2)), p + Vector2.from_angle(ang) * l]))
	d["forks"] = forks


## 0.28: a straight beam from a to b that fades out (glow, colour core, white centre).
func beam(a: Vector2, b: Vector2, col: Color, width: float = 3.0, dur: float = 0.3) -> void:
	beams.append({"a": a, "b": b, "col": col, "w": width, "t": 0.0, "dur": dur})


func flash(pos: Vector2, r: float, dur: float, col: Color) -> void:
	flashes.append({"pos": pos, "r": r, "t": 0.0, "dur": dur, "col": col})


## Sparks flying out along `dir` (within +-cone). z_up > 0 throws them up so they bounce (debris).
func spark_dir(pos: Vector2, col: Color, count: int, speed: float, dir: float, cone: float, dur: float = 0.35, size: float = 1.5) -> void:
	for i in count:
		var v: Vector2 = Vector2.from_angle(dir + randf_range(-cone, cone)) * randf_range(speed * 0.4, speed)
		add_spark({"pos": pos, "vel": v, "t": 0.0, "dur": dur * randf_range(0.7, 1.2), "col": col, "size": size})


## Blast debris: chunks thrown up that fall and bounce on the floor.
func debris(pos: Vector2, count: int, speed: float, cols: Array[Color]) -> void:
	for i in count:
		var a: float = randf() * TAU
		var v: float = randf_range(speed * 0.4, speed)
		add_spark({"pos": pos, "vel": Vector2(cos(a) * v, sin(a) * v * 0.5), "drag": 0.97, "z": 1.0, "vz": randf_range(60.0, 120.0),
			"t": 0.0, "dur": randf_range(0.5, 0.8), "col": cols[i % cols.size()], "size": 1.5})


## Rising smoke (slow, soft puffs).
func smoke(pos: Vector2, count: int, col: Color, spread: float, rise: float, size: float, dur: float) -> void:
	for i in count:
		var a: float = randf() * TAU
		add_puff({"pos": pos + Vector2(cos(a), sin(a) * 0.6) * randf_range(0.0, spread),
			"vel": Vector2(cos(a) * randf_range(4.0, 14.0), sin(a) * randf_range(2.0, 8.0) - rise), "drag": 0.94,
			"t": 0.0, "dur": dur * randf_range(0.8, 1.25), "col": col, "size": size * randf_range(0.8, 1.3)})


func sound_waves(pos: Vector2, dur: float, col: Color) -> void:
	waves.append({"pos": pos, "t": 0.0, "dur": dur, "col": col})


## Floor marks: a scorch where a shell landed, a bolt stuck in the ground after a miss.
func scorch(pos: Vector2, r: float, dur: float) -> void:
	decals.append({"kind": "scorch", "pos": pos, "r": r, "t": 0.0, "dur": dur})


func stuck_bolt(pos: Vector2, ang: float, dur: float) -> void:
	decals.append({"kind": "stuck", "pos": pos, "a": ang, "t": 0.0, "dur": dur})


func update(delta: float, defer_ambient: bool = false) -> void:
	_ambient_time += delta
	for arr: Array[Dictionary] in [rings, texts, bolts, flashes, waves, decals, beams]:
		for i in range(arr.size() - 1, -1, -1):
			var d: Dictionary = arr[i]
			d["t"] = float(d["t"]) + delta
			if d.has("ctrl") and float(d["t"]) - float(d["jt"]) > 0.035:
				d["jt"] = d["t"]
				_jag(d)
			if d.has("pop"):
				d["pop"] = maxf(0.0, float(d["pop"]) - delta)
			if float(d["t"]) >= float(d["dur"]):
				if d.has("uid") and is_same(_damage_texts.get(int(d["uid"])), d):
					_damage_texts.erase(int(d["uid"]))
				arr.remove_at(i)
	for i in range(corpses.size() - 1, -1, -1):
		corpses[i]["t"] = float(corpses[i]["t"]) + delta
		if float(corpses[i]["t"]) >= CORPSE_TIME:
			corpses.remove_at(i)
	if not defer_ambient:
		flush_ambient()
	queue_redraw()
	_floor.queue_redraw()


func flush_ambient() -> void:
	if _ambient_time <= 0.0:
		return
	var dt: float = _ambient_time
	_ambient_time = 0.0
	for arr: Array[Dictionary] in [sparks, puffs]:
		for i: int in range(arr.size() - 1, -1, -1):
			var d: Dictionary = arr[i]
			d["t"] = float(d["t"]) + dt
			if float(d["t"]) >= float(d["dur"]):
				arr.remove_at(i)
				continue
			var velocity: Vector2 = d["vel"]
			d["pos"] = (d["pos"] as Vector2) + velocity * dt
			d["vel"] = velocity * pow(float(d.get("drag", 0.9)), dt * 60.0)
			if d.has("vz"):
				d["z"] = float(d["z"]) + float(d["vz"]) * dt
				d["vz"] = float(d["vz"]) - 260.0 * dt
				if float(d["z"]) < 0.0:
					d["z"] = 0.0
					d["vz"] = float(d["vz"]) * -0.35
					d["vel"] = (d["vel"] as Vector2) * 0.6


func clear() -> void:
	_ambient_time = 0.0
	_damage_texts.clear()
	rings.clear()
	texts.clear()
	sparks.clear()
	bolts.clear()
	corpses.clear()
	puffs.clear()
	flashes.clear()
	waves.clear()
	decals.clear()
	beams.clear()


## Text with a 1 px dark outline so it reads on the light stone floor and at night alike.
static func outlined(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, a: float) -> void:
	var dark: Color = Color(0.08, 0.05, 0.08, a * 0.9)
	var font: Font = Hud.ui_font()
	var font_size: int = Hud.fs(size)
	var origin: Vector2 = pos - Vector2(320, 0)
	ci.draw_string_outline(font, origin, s, HORIZONTAL_ALIGNMENT_CENTER, 640.0, font_size, 1, dark)
	ci.draw_string(font, origin, s, HORIZONTAL_ALIGNMENT_CENTER, 640.0, font_size, Color(col, a))


func _draw() -> void:
	Prof.begin(&"draw fx")
	_draw_body()
	Prof.end(&"draw fx")


func _draw_body() -> void:
	for d: Dictionary in puffs:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		draw_circle(d["pos"], float(d["size"]) * (0.6 + k * 0.8), Color(c, c.a * (1.0 - k)))
	for d: Dictionary in corpses:
		_draw_corpse(d)
	for d: Dictionary in rings:
		var k: float = float(d["t"]) / float(d["dur"])
		var r: float = lerpf(float(d["r0"]), float(d["r1"]), 1.0 - pow(1.0 - k, 2.0))
		var c: Color = d["col"]
		var flat: float = float(d.get("flat", 1.0))
		if flat < 1.0:
			draw_set_transform(d["pos"], 0.0, Vector2(1.0, flat))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(c, c.a * (1.0 - k)), float(d["w"]) * (1.0 - k * 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_arc(d["pos"], r, 0.0, TAU, 40, Color(c, c.a * (1.0 - k)), float(d["w"]))
	for d: Dictionary in flashes:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		draw_circle(d["pos"], float(d["r"]) * (0.7 + 0.5 * k), Color(c, c.a * (1.0 - k)))
	for d: Dictionary in waves:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		for side in [-1.0, 1.0]:
			for i in 2:
				var wr: float = 8.0 + k * 16.0 + i * 5.0
				var a0: float = PI - 0.6 if side < 0.0 else -0.6
				draw_arc(d["pos"], wr, a0, a0 + 1.2, 8, Color(c, 0.8 * (1.0 - k)), 1.2)
	for d: Dictionary in beams:
		var kb: float = float(d["t"]) / float(d["dur"])
		var cb: Color = d["col"]
		var wb: float = float(d["w"]) * (1.0 - kb * 0.6)
		draw_line(d["a"], d["b"], Color(cb, 0.25 * (1.0 - kb)), wb * 2.6)
		draw_line(d["a"], d["b"], Color(cb, 0.9 * (1.0 - kb)), wb)
		draw_line(d["a"], d["b"], Color(1, 1, 1, 1.0 - kb), maxf(0.8, wb * 0.35))
	for d: Dictionary in sparks:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		var sz: float = float(d.get("size", 2.0))
		draw_rect(Rect2((d["pos"] as Vector2) - Vector2(sz, sz) * 0.5 - Vector2(0, float(d.get("z", 0.0))), Vector2(sz, sz)), Color(c, 1.0 - k * (0.6 if d.has("size") else 1.0)))
	for d: Dictionary in bolts:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		var pts: PackedVector2Array = PackedVector2Array(d["pts"] as Array[Vector2])
		var al: float = 1.0 if k < 0.6 else (1.0 - k) / 0.4
		if pts.size() >= 2:
			draw_polyline(pts, Color(c, 0.22 * al), 6.0)
			for f: PackedVector2Array in d.get("forks", []):
				draw_polyline(f, Color(c, 0.22 * al), 4.0)
				draw_polyline(f, Color(c, 0.95 * al), 1.2)
			draw_polyline(pts, Color(c, 0.95 * al), 2.2)
			draw_polyline(pts, Color(1, 1, 1, al), 0.9)
	var pushed: int = 0
	for d: Dictionary in texts:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		var pos: Vector2 = (d["pos"] as Vector2) - Vector2(0, float(d["rise"]) * (1.0 - pow(1.0 - k, 2.0)))
		if band != Vector2.ZERO and pos.y > band.x and pos.y < band.y + 8.0:
			pos.y = band.y + 10.0 + pushed * 11.0   # 0.15: slide out from under the banner, stacked
			pushed += 1
		var a: float = 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		var size: int = int(d["size"])
		if float(d.get("pop", 0.0)) > 0.0:
			size += 2   # a merged hit pops the number for a moment
		Fx.outlined(self, pos, d["s"], size, c, a)


func _draw_floor() -> void:
	for d: Dictionary in decals:
		var k: float = float(d["t"]) / float(d["dur"])
		var a: float = (1.0 - k) * (k / 0.1 if k < 0.1 else 1.0)
		if d["kind"] == "scorch":
			_floor.draw_set_transform(d["pos"], 0.0, Vector2(1.0, 0.55))
			_floor.draw_circle(Vector2.ZERO, float(d["r"]), Color(0.08, 0.05, 0.07, 0.45 * a))
			_floor.draw_circle(Vector2.ZERO, float(d["r"]) * 0.55, Color(0.24, 0.12, 0.08, 0.35 * a))
		else:
			_floor.draw_set_transform(d["pos"], float(d["a"]), Vector2(0.7, 0.7))
			Fx.bolt_shape(_floor, false, Color(1, 1, 1, a))
	_floor.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 0.16: a Ballista bolt pointing along +x (outline, shaft, steel tip, fletching), in world units.
static func bolt_shape(ci: CanvasItem, glow: bool, mod: Color = Color.WHITE, frost: bool = false) -> void:
	var i: int = 2 if glow else (1 if frost else 0)
	ci.draw_texture_rect(Art.combat_shapes.bolts[i], CombatShapes.BOLT_RECT, false, mod)


func _draw_corpse(d: Dictionary) -> void:
	var k: float = float(d["t"]) / CORPSE_TIME
	var sk: float = float(d["scale"])
	var key: String = d["key"]
	var h: float = Art.height(key) * sk
	var sx: float = 1.0
	var sy: float = 1.0
	var rot: float = 0.0
	if k < 0.3:
		var q: float = sin(k / 0.3 * PI)
		sx = 1.0 + 0.35 * q
		sy = 1.0 - 0.35 * q
	else:
		var q2: float = (k - 0.3) / 0.7
		rot = float(d["dir"]) * q2 * q2 * PI * 0.5
		sy = 1.0 - 0.15 * q2
	var feet: Vector2 = (d["pos"] as Vector2) - Vector2(0, float(d["lift"]) * (1.0 - k))
	var a: float = 1.0 if k < 0.5 else 1.0 - (k - 0.5) / 0.5
	draw_set_transform(feet, rot, Vector2(sx, sy))
	Art.draw_sprite(self, key, Vector2(0, -h * 0.5), k < 0.18, bool(d["flip"]), Color(1, 1, 1, a), Art.WORLD * sk)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
