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
## 0.18: maps without floor art get a baked ground with a little life (arena table -> ambience -> ground)
var ground_tex: Texture2D = null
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
	ground_tex = null
	step = -1
	_from = {}
	tint = Color.WHITE
	lamps = 0.0
	lanterns = 0.0
	if Balance.FLOOR != "":
		floor_tex = _tex("%s_base" % Balance.FLOOR)
		lamps_tex = _tex("%s_lamps" % Balance.FLOOR)
		lanterns_tex = _tex("%s_lanterns" % Balance.FLOOR)
	else:
		ground_tex = bake_ground(Balance.AMBIENCE.get("ground", {}))
	if game != null and game.ambience != null:
		game.ambience.reset()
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
	if ground_tex != null:
		draw_texture_rect(ground_tex, Rect2(Vector2.ZERO, ground_tex.get_size() * Art.HD_TEXEL), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color("2e262c"))


## 0.18: plain ground with a little life, baked once per map at the HD texel size: soft lighter and
## darker patches, grit, pebbles, grass tufts at the edges of the patches, a few cracks and dry leaves.
## Kept dark and low-contrast so the lane, towers and foes still read first. Nothing goes on the lane.
static func bake_ground(g: Dictionary) -> Texture2D:
	var img: Image = bake_ground_image(g)
	return null if img == null else ImageTexture.create_from_image(img)


static func bake_ground_image(g: Dictionary) -> Image:
	if g.is_empty():
		return null
	var k: float = 1.0 / Art.HD_TEXEL
	var w: int = int(round(Balance.ARENA.x * k))
	var h: int = int(round(Balance.ARENA.y * k))
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base: Color = g.get("base", Color("2e262c"))
	img.fill(base)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(g.get("seed", 7))
	var lane_pad: float = float(g.get("lane_pad", 14.0))
	# soft patches: blobs of slightly lighter / darker ground
	for i in int(g.get("patches", 40)):
		var c: Vector2 = Vector2(rng.randf_range(0, w), rng.randf_range(0, h))
		var r: float = rng.randf_range(10, 34) * k
		var col: Color = base.lightened(0.035) if rng.randf() < 0.6 else base.darkened(0.07)
		for j in int(r * 1.4):
			var q: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * r * sqrt(rng.randf()) * Vector2(1.0, 0.45)
			_blob(img, q, rng.randf_range(1.5, 3.5) * k, col)
	# grit
	for i in int(g.get("grit", 2600)):
		var x: int = rng.randi() % w
		var y: int = rng.randi() % h
		var under: Color = img.get_pixel(x, y)
		img.set_pixel(x, y, under.lightened(0.1) if rng.randf() < 0.5 else under.darkened(0.18))
	# cracks
	for i in int(g.get("cracks", 14)):
		var p: Vector2 = _off_lane(rng, w, h, k, lane_pad)
		var a: float = rng.randf() * TAU
		for j in rng.randi_range(5, 11):
			a += rng.randf_range(-0.7, 0.7)
			var n: Vector2 = p + Vector2.from_angle(a) * 2.0
			_px(img, p, base.darkened(0.35))
			_px(img, p + Vector2(0, 1), base.lightened(0.05))
			p = n
	# pebbles: a dark side, a lit top
	for i in int(g.get("pebbles", 110)):
		var p: Vector2 = _off_lane(rng, w, h, k, lane_pad)
		var pc: Color = (g.get("pebble", Color("6a5e62")) as Color).lightened(rng.randf_range(-0.1, 0.12))
		var big: bool = rng.randf() < 0.3
		_px(img, p + Vector2(0, 1), base.darkened(0.35))
		_px(img, p, pc)
		if big:
			_px(img, p + Vector2(1, 0), pc.darkened(0.15))
			_px(img, p + Vector2(1, 1), base.darkened(0.35))
		_px(img, p + Vector2(0, -1) if big else p, pc.lightened(0.25))
	# grass tufts in small clumps
	var greens: Array = g.get("grass", [Color("3e5a36"), Color("4a6a3c"), Color("587a44")])
	for i in int(g.get("tufts", 70)):
		var c: Vector2 = _off_lane(rng, w, h, k, lane_pad)
		for j in rng.randi_range(1, 4):
			var b: Vector2 = c + Vector2(rng.randf_range(-6, 6), rng.randf_range(-3, 3))
			for s in rng.randi_range(3, 5):
				var lean: float = rng.randf_range(-1.2, 1.2)
				var hgt: int = rng.randi_range(2, 4)
				var gc: Color = greens[rng.randi() % greens.size()]
				for y in hgt:
					_px(img, b + Vector2(s - 2 + roundf(lean * y / hgt), -y), gc.lightened(0.08 * y))
			if rng.randf() < 0.15:
				_px(img, b + Vector2(0, -4), [Color("e8d8f0"), Color("e8c84a")][rng.randi() % 2])
	# dry leaves
	var leaf: Array = g.get("leaves", [Color("8a5a32"), Color("a0683a"), Color("7a4a2e")])
	for i in int(g.get("dry_leaves", 50)):
		var p: Vector2 = _off_lane(rng, w, h, k, lane_pad)
		var lc: Color = leaf[rng.randi() % leaf.size()]
		_px(img, p, lc)
		_px(img, p + Vector2(1, 0), lc.lightened(0.12))
		_px(img, p + Vector2(1, 1), base.darkened(0.25))
	return img


static func _off_lane(rng: RandomNumberGenerator, w: int, h: int, k: float, pad: float) -> Vector2:
	for i in 40:
		var p: Vector2 = Vector2(rng.randi_range(2, w - 3), rng.randi_range(2, h - 3))
		if Game.distance_to_lanes(p / k) > pad and (p / k).distance_to(Balance.CORE_POS) > Balance.CORE_RADIUS + 10.0:
			return p
	return Vector2(-10, -10)


static func _px(img: Image, p: Vector2, c: Color) -> void:
	var x: int = int(p.x)
	var y: int = int(p.y)
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _blob(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				_px(img, Vector2(x, y), col)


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
	_draw_cds()
	_draw_ghost()


## 0.17 C.D.S.: cage traps on the lane (spent ones say "run over me") and Tripwires.
func _draw_cds() -> void:
	for w: Dictionary in game.wires:
		var k: float = clampf(float(w["t"]) / 0.6, 0.0, 1.0)
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		var col: Color = Color(0.9, 0.86, 0.95, 0.9 * k)
		draw_line(a + Vector2(0, 1), b + Vector2(0, 1), Color(0, 0, 0, 0.35 * k), 1.0)
		draw_line(a, b, col, 1.0)
		var g: float = fmod(anim * 0.8, 1.0)
		draw_rect(Rect2(a.lerp(b, g) - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.8 * k))
		for e: Vector2 in [a, b]:
			draw_rect(Rect2(e + Vector2(-1.5, -4), Vector2(3, 5)), Color(0.18, 0.12, 0.1, k))
			draw_rect(Rect2(e + Vector2(-1.5, -4), Vector2(3, 1)), Color(0.78, 0.63, 0.98, k))
	for tr: Dictionary in game.traps:
		var tw: Tower = tr["tower"]
		if not is_instance_valid(tw):
			continue
		var pos: Vector2 = tr["pos"]
		var alpha: float = 1.0
		if float(tr["life"]) >= 0.0:
			alpha = clampf(float(tr["life"]) / 0.8, 0.0, 1.0)
		var fly: float = float(tr["fly"])
		if fly > 0.0:
			var k2: float = 1.0 - fly / float(tr["fly_total"])
			var at: Vector2 = (tr["from"] as Vector2).lerp(pos, k2) + Vector2(0, -sin(k2 * PI) * 18.0)
			draw_set_transform(pos.lerp(tr["from"], 1.0 - k2) + Vector2(0, 3), 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_cage(at, tw, true, 1.0, k2 * 6.0)
			continue
		var armed: bool = int(tr["hits"]) > 0
		if not armed:
			# pulsing "stamp me" ring in the runner's colour, like a Sapper keg
			var pr: float = float(tw.def["rearm_radius"]) + sin(anim * 6.0 + pos.x) * 1.2
			draw_arc(pos, pr, 0.0, TAU, 20, Color(0.62, 0.94, 1.0, 0.55 * alpha), 1.0)
		var pk: float = float(tr["pop"])
		_cage(pos + Vector2(0, -pk * 8.0), tw, armed, alpha, 0.0)
		if armed:
			for h in int(tr["hits"]):
				draw_rect(Rect2(pos + Vector2(-0.5 * int(tr["hits"]) * 2.0 + h * 2.0, 4.5), Vector2(1, 1)), Color(tw.color().lightened(0.4), alpha))


## A small padlocked cage: armed it stands up with spikes, spent it lies flat and dull.
func _cage(c: Vector2, tw: Tower, armed: bool, alpha: float, spin: float) -> void:
	var dark: Color = Color(0.12, 0.08, 0.1, alpha)
	if armed:
		draw_set_transform(c, spin, Vector2(1.25, 1.25))
		draw_rect(Rect2(-4.5, -4.0, 9, 7), dark)
		draw_rect(Rect2(-3.5, -3.0, 7, 5), Color(0.29, 0.24, 0.32, alpha))
		for x in [-2.5, -0.5, 1.5]:
			draw_rect(Rect2(x, -3.0, 1, 5), Color(0.9, 0.86, 0.92, alpha))
		draw_rect(Rect2(-3.5, -3.0, 7, 1), Color(0.78, 0.63, 0.98, alpha))
		var spikes: bool = tw.lvl(0) >= 1
		for x2 in [-3.0, 0.0, 3.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(x2 - 1.0, -4.0), Vector2(x2, -6.5 if spikes else -5.5), Vector2(x2 + 1.0, -4.0)]),
				Color(1.0, 0.5, 0.38, alpha) if spikes else Color(0.85, 0.85, 0.9, alpha))
		draw_rect(Rect2(2.0, 0.0, 2, 2), Color(1.0, 0.85, 0.3, alpha))
		if tw.lvl(1) >= 1:
			draw_line(Vector2(-4, 3), Vector2(4, -4), Color(0.89, 0.79, 0.54, 0.8 * alpha), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# spent: the cage lies squashed flat, door open
		draw_rect(Rect2(c + Vector2(-6, -1.5), Vector2(12, 5)), Color(dark, 0.75 * alpha))
		draw_rect(Rect2(c + Vector2(-5, -0.5), Vector2(10, 3)), Color(0.45, 0.42, 0.48, alpha))
		for x3 in [-4, -2, 0, 2, 4]:
			draw_rect(Rect2(c + Vector2(x3, -0.5), Vector2(1, 3)), Color(0.62, 0.6, 0.66, alpha))
		draw_line(c + Vector2(5, -1), c + Vector2(8, -4), Color(0.62, 0.6, 0.66, alpha), 1.0)


## 0.17 Ghost Runner: a see-through copy of the runner, 3 s behind.
func _draw_ghost() -> void:
	if game.state != Game.State.WAVE or game.ghost_pos == Vector2.INF:
		return
	var key: String = game.character if Art.tex.has(game.character) else "player"
	var bob: float = sin(anim * 6.0) * 1.0
	Art.draw_sprite(self, key, game.ghost_pos + Vector2(0, -6 + bob), false, false, Color(0.7, 0.85, 1.0, 0.38), Art.WORLD)


func _draw_spots_and_core() -> void:
	# 0.16: no fixed build spots; in the build phase the placement preview is drawn instead
	if game.state == Game.State.BUILD:
		_draw_placement()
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


## 0.16 free placement preview: the areas Close Quarters / Lane Watch reward (when owned), the
## spacing rings of nearby towers, and a ghost of the next tower with its zone (red = can't build).
func _draw_placement() -> void:
	# 0.17: the zones that position augments care about, brighter while the preview is inside them
	var hp: Vector2 = game.hover_pos
	var hov: bool = game.hover_on and game.hover_tower == null or game.drag_tower != null
	if game.has_upgrade("far_flung"):
		# Far Flung: shading grows with distance from the core (one band per 50 px)
		for k in range(1, 9):
			draw_arc(Balance.CORE_POS, 50.0 * k, 0.0, TAU, 72, Color(1.0, 0.82, 0.35, 0.03 + 0.025 * k), 1.0)
	if game.has_upgrade("close_quarters"):
		var inside_c: bool = hov and Game.is_near_core(hp)
		if inside_c:
			draw_circle(Balance.CORE_POS, Balance.NEAR_CORE_DIST, Color(0.35, 0.82, 1.0, 0.08))
		_dashed_ring(Balance.CORE_POS, Balance.NEAR_CORE_DIST, Color(0.35, 0.82, 1.0, 0.85 if inside_c else 0.45), 40)
	if game.has_upgrade("lane_watch"):
		var inside_l: bool = hov and Game.is_lane_side(hp)
		for lane: Array in Balance.LANES:
			draw_polyline(PackedVector2Array(lane), Color(0.88, 0.48, 0.35, 0.16 if inside_l else 0.07), Balance.LANE_SIDE_DIST * 2.0)
	if not game.hover_on:
		return
	var p: Vector2 = game.hover_pos
	var moving: Tower = game.drag_tower
	var over: Tower = game.hover_tower if moving == null else null
	if over != null:
		# pointing at a tower: it is the one a click selects or drags
		draw_arc(over.position, Balance.TOWER_RADIUS + 5.0, 0.0, TAU, 28, Color(1, 1, 1, 0.8), 1.0)
		return
	var ok: bool = game.hover_block == ""
	var kind: String = moving.kind if moving != null else game.selected_kind
	var c: Color = Color(Balance.TOWERS[kind]["color"]) if ok else Color("ff5a5a")
	# spacing rings of the towers around the preview
	for t: Tower in game.towers:
		if t == moving:
			continue
		var d: float = t.home.distance_to(p)
		if d < Balance.TOWER_SPACING * 2.2:
			var close: bool = d < Balance.TOWER_SPACING
			draw_arc(t.home, Balance.TOWER_SPACING, 0.0, TAU, 32, Color(1, 0.35, 0.35, 0.8) if close else Color(1, 1, 1, 0.22), 1.0)
	draw_circle(p, Balance.ZONE_RADIUS, Color(c, 0.1))
	_dashed_ring(p, Balance.ZONE_RADIUS, Color(c, 0.85), 18)
	if moving == null:
		var rng: float = float(Balance.TOWERS[kind].get("range", 0.0))
		if ok and kind != "bell" and rng > 0.0:
			draw_arc(p, rng, 0.0, TAU, 64, Color(c, 0.18), 1.0)
		var key: String = kind
		Art.draw_sprite(self, key, p + Vector2(0, 4.0 - Art.height(key) * 0.5), false, false, Color(1, 1, 1, 0.5) if ok else Color(1, 0.45, 0.45, 0.45), Art.WORLD)
	if not ok:
		draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), Color("ff5a5a"), 2.0)
		draw_line(p + Vector2(-4, 4), p + Vector2(4, -4), Color("ff5a5a"), 2.0)
		return
	# 0.17 Hermit: its 120 px ring, red while another tower stands inside
	if game.has_upgrade("hermit"):
		var lonely: bool = game.hermit_free(p, moving)
		_dashed_ring(p, game.aug.v("hermit", "radius"), Color(0.47, 0.8, 0.29, 0.7) if lonely else Color(1, 0.35, 0.35, 0.7), 36)
		if not lonely:
			for t2: Tower in game.towers:
				if t2 != moving and t2.position.distance_to(p) <= game.aug.v("hermit", "radius"):
					draw_arc(t2.position, Balance.TOWER_RADIUS + 3.0, 0.0, TAU, 20, Color(1, 0.35, 0.35, 0.8), 1.0)
	# 0.17 Twin Towers: a link to the same-type partner within reach
	if game.has_upgrade("twin_towers"):
		var mate: Tower = game.twin_partner_at(kind, p, moving)
		draw_arc(p, game.aug.v("twin_towers", "radius"), 0.0, TAU, 48, Color(c, 0.2), 1.0)
		if mate != null:
			var mid: Vector2 = (p + mate.position) * 0.5
			for i in 10:
				var a: Vector2 = p.lerp(mate.position, i / 10.0)
				var b: Vector2 = p.lerp(mate.position, (i + 0.5) / 10.0)
				draw_line(a, b, Color(c.lightened(0.3), 0.9), 2.0)
			draw_circle(mid, 2.5, Color(c.lightened(0.5)))
	# a core gem = near core (Close Quarters), a lane chevron = lane side (Lane Watch)
	var icons: Array[String] = []
	if Game.is_near_core(p):
		icons.append("core")
	if Game.is_lane_side(p):
		icons.append("lane")
	var ix: float = p.x - (icons.size() - 1) * 5.0
	for ic: String in icons:
		_spot_icon(Vector2(ix, p.y + 18.0), ic)
		ix += 10.0


func _dashed_ring(c: Vector2, r: float, col: Color, segments: int) -> void:
	for i in segments:
		var a0: float = i * TAU / segments + anim * 0.6
		draw_arc(c, r, a0, a0 + TAU / segments * 0.5, 4, col, 1.0)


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
