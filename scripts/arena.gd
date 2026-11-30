class_name Arena
extends Node2D
## Static backdrop: floor, the two lanes, build spots and the core.

var game: Game
var anim: float = 0.0


func _ready() -> void:
	z_index = -10


func _process(delta: float) -> void:
	anim += delta
	queue_redraw()


func _draw() -> void:
	# floor tiles
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color("2e262c"))
	for x in range(0, int(Balance.ARENA.x), 16):
		for y in range(int(Balance.PLAY_TOP), int(Balance.PLAY_BOTTOM), 16):
			if (x / 16 + y / 16) % 2 == 0:
				draw_rect(Rect2(x, y, 16, 16), Color("322a30"))
	# a few pebbles so the floor is not flat
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		var p: Vector2 = Vector2(rng.randf_range(0, Balance.ARENA.x), rng.randf_range(Balance.PLAY_TOP, Balance.PLAY_BOTTOM))
		draw_rect(Rect2(p.floor(), Vector2(1, 1)), Color("40363a"))
	# lanes
	for li in Balance.LANES.size():
		var pts: PackedVector2Array = PackedVector2Array(Balance.LANES[li])
		draw_polyline(pts, Color("4a382e"), 22.0)
		draw_polyline(pts, Color("604a38"), 18.0)
		for p: Vector2 in pts:
			draw_circle(p, 9.0, Color("604a38"))
		# moving chevrons show direction of travel
		var total: float = 0.0
		for i in pts.size() - 1:
			total += pts[i].distance_to(pts[i + 1])
		var d: float = fmod(anim * 14.0, 24.0)
		while d < total:
			var info: Array = _point_on(pts, d)
			var pos: Vector2 = info[0]
			var dir: Vector2 = info[1]
			var n: Vector2 = dir.orthogonal()
			draw_line(pos - dir * 3.0 + n * 3.0, pos, Color("8a6c50"), 1.0)
			draw_line(pos - dir * 3.0 - n * 3.0, pos, Color("8a6c50"), 1.0)
			d += 24.0
		# lane entrance marker
		var start: Vector2 = pts[1]
		Hud.text(self, start + Vector2(0, -14), "WEST" if li == 0 else "EAST", 7, Color("b8987a"), HORIZONTAL_ALIGNMENT_CENTER)
	# burning ground (Firebed) and craters (Skyfall)
	for g: Dictionary in game.ground:
		var k: float = clampf(float(g["t"]) / float(g["life"]), 0.0, 1.0)
		var gp: Vector2 = g["pos"]
		var gr: float = float(g["r"])
		if g["kind"] == "fire":
			draw_circle(gp, gr, Color(1.0, 0.45, 0.15, 0.18 * k))
			for j in 5:
				var fp: Vector2 = gp + Vector2.from_angle(j * 1.3 + anim * 2.0) * gr * 0.6 * fmod(anim * 0.7 + j * 0.37, 1.0)
				draw_rect(Rect2(fp, Vector2(2, 2)), Color(1.0, 0.75, 0.3, k))
		else:
			draw_circle(gp, gr, Color(0.25, 0.2, 0.2, 0.35 * k))
			draw_arc(gp, gr, 0.0, TAU, 24, Color(0.75, 0.75, 1.0, 0.4 * k), 1.0)
	# build spots
	for i in Balance.BUILD_SPOTS.size():
		var p: Vector2 = Balance.BUILD_SPOTS[i]
		var occupied: bool = game.tower_at_spot(i) != null
		var building: bool = game.state == Game.State.BUILD
		var col: Color = Color("96786e") if not building else Color("d0b0a0")
		if building and game.hover_spot == i:
			col = Color("ffffff")
		var pts: PackedVector2Array = PackedVector2Array([p + Vector2(0, -11), p + Vector2(13, 0), p + Vector2(0, 11), p + Vector2(-13, 0), p + Vector2(0, -11)])
		draw_colored_polygon(pts, Color(0.16, 0.12, 0.15, 0.9))
		draw_polyline(pts, col, 1.0)
		if not occupied:
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
		if building:
			# tag hints: C = near core (Close Quarters), L = lane side (Lane Watch)
			var tag: String = ""
			if p.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST:
				tag += "C"
			if Game.distance_to_lanes(p) <= Balance.LANE_SIDE_DIST:
				tag += "L"
			if tag != "":
				Hud.text(self, p + Vector2(0, 20), tag, 7, Color("d0b0a0"), HORIZONTAL_ALIGNMENT_CENTER)
	# core
	var cp: Vector2 = Balance.CORE_POS
	draw_circle(cp, Balance.CORE_RADIUS + 3.0, Color(0.2, 0.6, 0.9, 0.12 + 0.05 * sin(anim * 3.0)))
	draw_set_transform(cp + Vector2(0, 9), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bob: float = sin(anim * 2.0) * 1.5
	Art.draw_sprite(self, "core", cp + Vector2(0, -6 + bob), game.core_flash > 0.0, false, Color.WHITE, Art.WORLD)
	var hpk: float = game.core_hp / Balance.CORE_HP
	draw_rect(Rect2(cp + Vector2(-14, 14), Vector2(28, 3)), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(cp + Vector2(-14, 14), Vector2(28 * hpk, 3)), Color("5ad2ff") if hpk > 0.35 else Color("ff5a5a"))


func _point_on(pts: PackedVector2Array, dist: float) -> Array:
	var d: float = dist
	for i in pts.size() - 1:
		var l: float = pts[i].distance_to(pts[i + 1])
		if d <= l:
			var dir: Vector2 = (pts[i + 1] - pts[i]).normalized()
			return [pts[i] + dir * d, dir]
		d -= l
	return [pts[pts.size() - 1], Vector2.RIGHT]
