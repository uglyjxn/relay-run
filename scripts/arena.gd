class_name Arena
extends Node2D
## Static backdrop: floor, the lane, build spots and the core.
## With floor art (arena.tres "floor"), the floor also turns from day to night: every
## day_night.waves_per_step waves it fades to the next step during the break between waves.

var game: Game
var anim: float = 0.0

var floor_tex: Texture2D = null
var lamps_tex: Texture2D = null
var lanterns_tex: Texture2D = null
## current look, blended toward the step of the wave being played / about to be played
var tint: Color = Color.WHITE
var lamps: float = 0.0
var lanterns: float = 0.0
var step: int = -1
var _from: Dictionary = {}
var _blend: float = 1.0


func _ready() -> void:
	z_index = -10
	load_floor()


## (Re)load the floor layers of the current map (also when the title's map selector changes).
func load_floor() -> void:
	floor_tex = null
	lamps_tex = null
	lanterns_tex = null
	step = -1
	_from = {}
	tint = Color.WHITE
	lamps = 0.0
	lanterns = 0.0
	if Balance.FLOOR != "":
		floor_tex = _tex("%s_base" % Balance.FLOOR)
		lamps_tex = _tex("%s_lamps" % Balance.FLOOR)
		lanterns_tex = _tex("%s_lanterns" % Balance.FLOOR)
	queue_redraw()


func _tex(key: String) -> Texture2D:
	# imported as plain Images (like the sprites) so this also works headless
	var img: Image = load("res://art/floors/%s.png" % key) as Image
	if img == null:
		push_warning("missing floor layer " + key)
		return null
	return ImageTexture.create_from_image(img)


## Index of the day/night step for a wave index (0-based).
static func step_for_wave(wi: int) -> int:
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	if steps.is_empty():
		return 0
	var per: int = maxi(1, int(Balance.DAY_NIGHT.get("waves_per_step", 2)))
	return clampi(wi / per, 0, steps.size() - 1)


func step_name() -> String:
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	return "" if steps.is_empty() else String(steps[maxi(step, 0)].get("name", ""))


func _update_day_night(delta: float) -> void:
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	if steps.is_empty() or floor_tex == null:
		return
	var target: int = step_for_wave(game.wave_index)
	if target != step:
		# a new run, a loaded save or a jump back: snap. One step forward: fade.
		var fade: bool = step >= 0 and target == step + 1
		_from = {"tint": tint, "lamps": lamps, "lanterns": lanterns}
		step = target
		_blend = 0.0 if fade else 1.0
	_blend = minf(1.0, _blend + delta / maxf(0.01, float(Balance.DAY_NIGHT.get("fade_time", 2.0))))
	var to: Dictionary = steps[step]
	var k: float = smoothstep(0.0, 1.0, _blend)
	var f: Dictionary = _from if not _from.is_empty() else to
	tint = (f["tint"] as Color).lerp(to["tint"] as Color, k)
	lamps = lerpf(float(f["lamps"]), float(to["lamps"]), k)
	lanterns = lerpf(float(f["lanterns"]), float(to["lanterns"]), k)


func _process(delta: float) -> void:
	anim += delta
	_update_day_night(delta)
	queue_redraw()


func _draw() -> void:
	if floor_tex != null:
		_draw_art_floor()
	else:
		_draw_tile_floor()
	_draw_lane_and_ground()
	_draw_spots_and_core()


func _draw_art_floor() -> void:
	draw_texture_rect(floor_tex, Rect2(Vector2.ZERO, floor_tex.get_size() * Art.HD_TEXEL), false, tint)
	if lamps > 0.01 and lamps_tex != null:
		var flicker: float = 0.96 + 0.04 * sin(anim * 7.0) * sin(anim * 2.3)
		draw_texture_rect(lamps_tex, Rect2(Vector2.ZERO, lamps_tex.get_size() * Art.HD_TEXEL), false, Color(1, 1, 1, lamps * flicker))
	if lanterns > 0.01 and lanterns_tex != null:
		draw_texture_rect(lanterns_tex, Rect2(Vector2.ZERO, lanterns_tex.get_size() * Art.HD_TEXEL), false, Color(1, 1, 1, lanterns))


## Maps without floor art (Switchback, for now): one plain colour, no background.
func _draw_tile_floor() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color("2e262c"))


func _draw_lane_and_ground() -> void:
	var art: bool = floor_tex != null
	var chev: Color = Color("f4e0c0").lerp(Color("ffe8b0"), lamps) if art else Color("8a6c50")
	# lanes (the floor art already has the brick road)
	for li in Balance.LANES.size():
		var pts: PackedVector2Array = PackedVector2Array(Balance.LANES[li])
		if not art:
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
			draw_line(pos - dir * 3.0 + n * 3.0, pos, chev, 1.0)
			draw_line(pos - dir * 3.0 - n * 3.0, pos, chev, 1.0)
			d += 24.0
		# lane entrance marker, just inside the arena where the lane comes in
		var in_dir: Vector2 = (pts[1] - pts[0]).normalized()
		var start: Vector2 = pts[0].clamp(Vector2.ZERO, Balance.ARENA) + in_dir * 26.0
		Hud.text(self, start + Vector2(0, -14), Game.lane_name(li), 7, Color("f4e0c0") if art else Color("b8987a"), HORIZONTAL_ALIGNMENT_CENTER)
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
	# 0.12: Sapper kegs. A dashed fuse line to the tower it will jam, a burning-down ring, and a
	# pulsing stamp circle that says "walk over me".
	for kg: Dictionary in game.kegs:
		var kp: Vector2 = kg["pos"]
		var left: float = clampf(float(kg["t"]) / float(kg["fuse"]), 0.0, 1.0)
		var tw: Tower = kg["tower"]
		if is_instance_valid(tw):
			var dl: Vector2 = tw.position - kp
			var n: int = int(dl.length() / 5.0)
			for j in n:
				if j % 2 == 0:
					draw_line(kp + dl * (float(j) / n), kp + dl * (float(j + 1) / n), Color(1.0, 0.6, 0.25, 0.7), 1.0)
		var urgent: bool = left < 0.35
		var pr: float = float(kg["r"]) + sin(anim * (14.0 if urgent else 7.0)) * 1.5
		draw_arc(kp, pr, 0.0, TAU, 20, Color("9ff0ff", 0.55), 1.0)
		draw_arc(kp, 8.0, -PI * 0.5, -PI * 0.5 + TAU * left, 20, Color("ff5a3a") if urgent else Color("ffb050"), 2.0)
		Art.draw_sprite(self, "keg", kp)
		if fmod(anim * 12.0, 2.0) > 1.0:
			draw_rect(Rect2(kp + Vector2(1, -10), Vector2(2, 2)), Color("fff0a0"))


func _draw_spots_and_core() -> void:
	var art: bool = floor_tex != null
	# build spots (with floor art the planters are in the art; only build-mode outlines are drawn)
	for i in Balance.BUILD_SPOTS.size():
		var p: Vector2 = Balance.BUILD_SPOTS[i]
		var occupied: bool = game.tower_at_spot(i) != null
		var building: bool = game.state == Game.State.BUILD
		var col: Color = Color("96786e") if not building else Color("d0b0a0")
		if building and game.hover_spot == i:
			col = Color("ffffff")
		if art:
			if building:
				var w: float = 2.0 if game.hover_spot == i else 1.0
				draw_set_transform(p + Vector2(0, -1), 0.0, Vector2(1.0, 0.72))
				draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 32, Color(col, 0.9), w)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var pts: PackedVector2Array = PackedVector2Array([p + Vector2(0, -11), p + Vector2(13, 0), p + Vector2(0, 11), p + Vector2(-13, 0), p + Vector2(0, -11)])
			draw_colored_polygon(pts, Color(0.16, 0.12, 0.15, 0.9))
			draw_polyline(pts, col, 1.0)
			if not occupied:
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
		if building:
			# 0.15: spot hints as small icons under the spot (hover names them):
			# a core gem = near core (Close Quarters), a lane chevron = lane side (Lane Watch)
			var icons: Array[String] = []
			if p.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST:
				icons.append("core")
			if Game.distance_to_lanes(p) <= Balance.LANE_SIDE_DIST:
				icons.append("lane")
			var ix: float = p.x - (icons.size() - 1) * 5.0
			for ic: String in icons:
				_spot_icon(Vector2(ix, p.y + 18.0), ic)
				ix += 10.0
	# core
	var cp: Vector2 = Balance.CORE_POS
	draw_circle(cp, Balance.CORE_RADIUS + 3.0, Color(0.2, 0.6, 0.9, 0.12 + 0.05 * sin(anim * 3.0)))
	draw_set_transform(cp + Vector2(0, 9), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bob: float = sin(anim * 2.0) * 1.5
	var jolt: Vector2 = Vector2.ZERO
	if game.core_jolt > 0.0:
		jolt = Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0)) * (game.core_jolt / 0.22) * 1.5   # 0.15
	Art.draw_sprite(self, "core", cp + Vector2(0, -6 + bob) + jolt.round(), game.core_flash > 0.0, false, Color.WHITE, Art.WORLD)
	var hpk: float = game.core_hp / game.core_max()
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


## 0.15: tiny build-spot hint icons (dark backing so they read on stone and at night).
func _spot_icon(c: Vector2, kind: String) -> void:
	draw_circle(c, 4.5, Color(0.1, 0.07, 0.09, 0.75))
	if kind == "core":
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(2.5, 0), c + Vector2(0, 3), c + Vector2(-2.5, 0)]), Color("5ad2ff"))
		draw_rect(Rect2(c + Vector2(-0.5, -2), Vector2(1, 1)), Color(1, 1, 1, 0.9))
	else:
		var col: Color = Color("e07a5a")
		draw_polyline(PackedVector2Array([c + Vector2(-2, -2.5), c + Vector2(1, 0), c + Vector2(-2, 2.5)]), col, 1.5)
		draw_polyline(PackedVector2Array([c + Vector2(1, -2.5), c + Vector2(4, 0), c + Vector2(1, 2.5)]), Color(col, 0.6), 1.0)
