class_name Fx
extends Node2D
## Lightweight visual effects: rings, floating text, sparks and lightning.

var rings: Array[Dictionary] = []
var texts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var bolts: Array[Dictionary] = []


func _ready() -> void:
	z_index = 6


func ring(pos: Vector2, r0: float, r1: float, dur: float, col: Color, width: float = 2.0) -> void:
	rings.append({"pos": pos, "r0": r0, "r1": r1, "t": 0.0, "dur": dur, "col": col, "w": width})


func text(pos: Vector2, s: String, col: Color, size: int = 8, dur: float = 0.7, rise: float = 24.0) -> void:
	texts.append({"pos": pos + Vector2(randf_range(-3, 3), 0), "s": s, "col": col, "size": size, "t": 0.0, "dur": dur, "rise": rise})


func spark(pos: Vector2, col: Color, count: int = 4, speed: float = 60.0) -> void:
	for i in count:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(speed * 0.4, speed)
		sparks.append({"pos": pos, "vel": v, "t": 0.0, "dur": randf_range(0.2, 0.4), "col": col})


func puff(pos: Vector2, col: Color) -> void:
	spark(pos, col, 5, 40.0)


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
	for arr: Array[Dictionary] in [rings, texts, sparks, bolts]:
		for i in range(arr.size() - 1, -1, -1):
			var d: Dictionary = arr[i]
			d["t"] = float(d["t"]) + delta
			if d.has("vel"):
				d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
				d["vel"] = (d["vel"] as Vector2) * 0.9
			if float(d["t"]) >= float(d["dur"]):
				arr.remove_at(i)
	queue_redraw()


func clear() -> void:
	rings.clear()
	texts.clear()
	sparks.clear()
	bolts.clear()


func _draw() -> void:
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
	for d: Dictionary in texts:
		var k: float = float(d["t"]) / float(d["dur"])
		var c: Color = d["col"]
		var pos: Vector2 = (d["pos"] as Vector2) - Vector2(0, float(d["rise"]) * (1.0 - pow(1.0 - k, 2.0)))
		var a: float = 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		Hud.text(self, pos + Vector2(1, 1), d["s"], d["size"], Color(0, 0, 0, a * 0.8), HORIZONTAL_ALIGNMENT_CENTER)
		Hud.text(self, pos, d["s"], d["size"], Color(c, a), HORIZONTAL_ALIGNMENT_CENTER)
