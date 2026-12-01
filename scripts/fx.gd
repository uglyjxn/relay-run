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
## 0.15: screen band (y from, y to) that floating text must avoid while a banner is up. ZERO = none.
var band: Vector2 = Vector2.ZERO

const MERGE_TIME := 0.3     # hits on one foe within this time add up into one number
const CORPSE_TIME := 0.34


func _ready() -> void:
	z_index = 6


func ring(pos: Vector2, r0: float, r1: float, dur: float, col: Color, width: float = 2.0) -> void:
	rings.append({"pos": pos, "r0": r0, "r1": r1, "t": 0.0, "dur": dur, "col": col, "w": width})


func text(pos: Vector2, s: String, col: Color, size: int = 8, dur: float = 0.7, rise: float = 24.0) -> void:
	texts.append({"pos": pos + Vector2(randf_range(-3, 3), 0), "s": s, "col": col, "size": size, "t": 0.0, "dur": dur, "rise": rise})


## 0.15: a damage number. Quick hits on the same foe merge into one rolling number that pops
## a little each time it grows, so "29 29 29" becomes one "87".
func damage(uid: int, pos: Vector2, amount: float, col: Color, size: int, dur: float) -> void:
	for d: Dictionary in texts:
		if int(d.get("uid", -1)) == uid and float(d["t"]) < MERGE_TIME:
			d["val"] = float(d["val"]) + amount
			d["s"] = str(roundi(float(d["val"])))
			d["size"] = maxi(int(d["size"]), size)
			if size >= int(d["size"]):
				d["col"] = col
			d["t"] = 0.0
			d["pop"] = 0.12
			d["dur"] = maxf(float(d["dur"]), dur)
			return
	texts.append({"pos": pos + Vector2(randf_range(-3, 3), 0), "s": str(roundi(amount)), "col": col, "size": size,
		"t": 0.0, "dur": dur, "rise": 22.0, "uid": uid, "val": amount, "pop": 0.12})


func spark(pos: Vector2, col: Color, count: int = 4, speed: float = 60.0) -> void:
	for i in count:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(speed * 0.4, speed)
		sparks.append({"pos": pos, "vel": v, "t": 0.0, "dur": randf_range(0.2, 0.4), "col": col})


func puff(pos: Vector2, col: Color) -> void:
	spark(pos, col, 5, 40.0)


## 0.15: soft dust puffs (feet, dash starts, special recoil). `count` puffs spread around pos.
func dust(pos: Vector2, count: int = 1, spread: float = 3.0, col: Color = Color(0.86, 0.8, 0.7, 0.55), size: float = 2.5) -> void:
	for i in count:
		var dir: Vector2 = Vector2.from_angle(randf() * TAU)
		puffs.append({"pos": pos + dir * randf_range(0.0, spread), "vel": dir * randf_range(6.0, 16.0) + Vector2(0, -6),
			"t": 0.0, "dur": randf_range(0.3, 0.5), "col": col, "size": size * randf_range(0.8, 1.2)})


## 0.15: a ring of dust around pos (special recoil at the tower base).
func dust_ring(pos: Vector2, radius: float, count: int, col: Color = Color(0.86, 0.8, 0.7, 0.6)) -> void:
	for i in count:
		var dir: Vector2 = Vector2.from_angle(i * TAU / count + randf_range(-0.2, 0.2))
		puffs.append({"pos": pos + Vector2(dir.x, dir.y * 0.5) * radius, "vel": Vector2(dir.x, dir.y * 0.5) * randf_range(20.0, 34.0),
			"t": 0.0, "dur": randf_range(0.35, 0.55), "col": col, "size": randf_range(2.5, 3.5)})


## 0.15: a defeated foe: a white flash, a squash, then it tips over and fades.
## `feet` is the point the sprite stands on, `key` the frame it showed when it died.
func corpse(key: String, feet: Vector2, lift: float, flip: bool, scale_k: float, tip_dir: float) -> void:
	if not Art.tex.has(key):
		return
	corpses.append({"key": key, "pos": feet, "lift": lift, "flip": flip, "scale": scale_k, "dir": tip_dir, "t": 0.0})


func lightning(points: Array[Vector2], col: Color, dur: float = 0.22) -> void:
	var jagged: Array[Vector2] = []
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n: Vector2 = (b - a).orthogonal().normalized()
		var segs: int = maxi(2, int(a.distance_to(b) / 10.0))
		for s in segs:
			var k: float = float(s) / segs
			var off: float = 0.0 if s == 0 else randf_range(-4.0, 4.0)
			jagged.append(a.lerp(b, k) + n * off)
	if not points.is_empty():
		jagged.append(points[points.size() - 1])
	bolts.append({"pts": jagged, "t": 0.0, "dur": dur, "col": col})


func update(delta: float) -> void:
	for arr: Array[Dictionary] in [rings, texts, sparks, bolts, puffs]:
		for i in range(arr.size() - 1, -1, -1):
			var d: Dictionary = arr[i]
			d["t"] = float(d["t"]) + delta
			if d.has("vel"):
				d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
				d["vel"] = (d["vel"] as Vector2) * 0.9
			if d.has("pop"):
				d["pop"] = maxf(0.0, float(d["pop"]) - delta)
			if float(d["t"]) >= float(d["dur"]):
				arr.remove_at(i)
	for i in range(corpses.size() - 1, -1, -1):
		corpses[i]["t"] = float(corpses[i]["t"]) + delta
		if float(corpses[i]["t"]) >= CORPSE_TIME:
			corpses.remove_at(i)
	queue_redraw()


func clear() -> void:
	rings.clear()
	texts.clear()
	sparks.clear()
	bolts.clear()
	corpses.clear()
	puffs.clear()


## Text with a 1 px dark outline so it reads on the light stone floor and at night alike.
static func outlined(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, a: float) -> void:
	var dark: Color = Color(0.08, 0.05, 0.08, a * 0.9)
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		Hud.text(ci, pos + o, s, size, dark, HORIZONTAL_ALIGNMENT_CENTER)
	Hud.text(ci, pos, s, size, Color(col, a), HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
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
		draw_arc(d["pos"], r, 0.0, TAU, 40, Color(c, c.a * (1.0 - k)), float(d["w"]))
	for d: Dictionary in sparks:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		draw_rect(Rect2((d["pos"] as Vector2) - Vector2(1, 1), Vector2(2, 2)), Color(c, 1.0 - k))
	for d: Dictionary in bolts:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		var pts: PackedVector2Array = PackedVector2Array(d["pts"] as Array[Vector2])
		if pts.size() >= 2:
			draw_polyline(pts, Color(c, 0.35 * (1.0 - k)), 4.0)
			draw_polyline(pts, Color(1, 1, 1, 1.0 - k), 1.0)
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
