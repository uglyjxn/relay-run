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


## 0.24: world units per floor texel (the style-B floors are 1707 px wide, the old ones 853).
var floor_k: float = Art.HD_TEXEL
## 0.24: lit floors (day_night.light_add): the lamps layer is light, added on top of the tinted floor
## by its own child canvas item with an additive material, scaled by how dark the tint is.
var _light_node: Node2D = null
var _light_drawn: float = -1.0


func _ready() -> void:
	z_index = -10
	_light_node = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light_node.material = mat
	_light_node.draw.connect(_draw_lights)
	add_child(_light_node)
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
		if not light_add():
			lanterns_tex = _tex("%s_lanterns" % Balance.FLOOR)
		if floor_tex != null:
			floor_k = Balance.FLOOR_RECT.size.x / float(floor_tex.get_width())
	else:
		ground_tex = bake_ground(Balance.AMBIENCE.get("ground", {}))
	if game != null and game.ambience != null:
		game.ambience.reset()
	_light_drawn = -1.0
	if _light_node != null:
		_light_node.queue_redraw()
	queue_redraw()


func light_add() -> bool:
	return bool(Balance.DAY_NIGHT.get("light_add", false))


## 0.24: how strongly the lamp light shows: lamps (0..1) times how far the tint is towards night.
func light_amount() -> float:
	var lum: float = tint.r * 0.3 + tint.g * 0.59 + tint.b * 0.11
	var night: float = float(Balance.DAY_NIGHT.get("night_luma", 0.34))
	return lamps * clampf((1.0 - lum) / maxf(0.05, 1.0 - night), 0.0, 1.0)


func _draw_lights() -> void:
	if not light_add() or lamps_tex == null or floor_tex == null:
		return
	var a: float = light_amount()
	_light_drawn = a
	if a <= 0.01:
		return
	_light_node.draw_texture_rect(lamps_tex, Rect2(Balance.FLOOR_RECT.position, lamps_tex.get_size() * floor_k), false, Color(1, 1, 1, a))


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
	if light_add() and _light_node != null and absf(light_amount() - _light_drawn) > 0.004:
		_light_node.queue_redraw()


var _combat_redraw_t: float = 1.0 / 60.0


## 0.21: thrown C.D.S. cages and the Ghost Runner move fast, so they keep the arena at full rate.
func _moving_art() -> bool:
	if game.ghost_pos != Vector2.INF:
		return true
	for tr: Dictionary in game.traps:
		if float(tr["fly"]) > 0.0:
			return true
	return false


func _process(delta: float) -> void:
	anim += delta
	_update_day_night(delta)
	# Reuse canvas commands while the arena is calm. Keep the impact animation at full refresh.
	if game.state == Game.State.WAVE and not game.paused and game.core_jolt <= 0.0 and not _moving_art():
		_combat_redraw_t += delta
		if _combat_redraw_t < 1.0 / 30.0:
			return
		_combat_redraw_t = fmod(_combat_redraw_t, 1.0 / 30.0)
	else:
		_combat_redraw_t = 1.0 / 60.0
	queue_redraw()


func _draw() -> void:
	Prof.begin(&"draw arena")
	_draw_body()
	Prof.end(&"draw arena")


func _draw_body() -> void:
	if floor_tex != null:
		_draw_art_floor()
	else:
		_draw_tile_floor()
	_draw_lane_and_ground()
	_draw_spots_and_core()


func _draw_art_floor() -> void:
	draw_texture_rect(floor_tex, Rect2(Balance.FLOOR_RECT.position, floor_tex.get_size() * floor_k), false, tint)
	if light_add():
		return   # the light layer is drawn additively by _light_node
	if lamps > 0.01 and lamps_tex != null:
		var flicker: float = 0.96 + 0.04 * sin(anim * 7.0) * sin(anim * 2.3)
		draw_texture_rect(lamps_tex, Rect2(Balance.FLOOR_RECT.position, lamps_tex.get_size() * floor_k), false, Color(1, 1, 1, lamps * flicker))
	if lanterns > 0.01 and lanterns_tex != null:
		draw_texture_rect(lanterns_tex, Rect2(Balance.FLOOR_RECT.position, lanterns_tex.get_size() * floor_k), false, Color(1, 1, 1, lanterns))


## Maps without floor art (Switchback, for now): one plain colour, no background.
func _draw_tile_floor() -> void:
	if ground_tex != null:
		draw_texture_rect(ground_tex, Rect2(Vector2.ZERO, ground_tex.get_size() * Art.HD_TEXEL), false)
	else:
		draw_rect(Balance.VIEW, Color("2e262c"))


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


## 0.30 Tidemill Floodway: between waves each shelf says what it will do; once the swap is warned, the shelf
## about to flood pulses.
func _draw_floodway() -> void:
	if not game.is_floodway():
		return
	var build: bool = game.state == Game.State.BUILD
	var warned: bool = game.state == Game.State.WAVE and game.flood_warned and game.flood_swap_t >= 0.0
	for i in 2:
		var poly: PackedVector2Array = game.flood_shelf(i)
		var c: Vector2 = Vector2.ZERO
		for q: Vector2 in poly:
			c += q
		c /= float(poly.size())
		var wet: bool = i == game.flood_side
		if warned and not wet:
			var pulse: float = 0.5 + 0.5 * sin(anim * 8.0)
			var closed: PackedVector2Array = poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, Color(0.56, 0.76, 0.84, 0.4 + 0.5 * pulse), 2.0)
			Fx.outlined(self, c, "FLOODING!", 8, Color("8fc3d6"), 0.6 + 0.4 * pulse)
		elif build:
			Fx.outlined(self, c, "FLOODED: drains mid-wave" if wet else "floods mid-wave", 7, Color("8fc3d6") if wet else Color("f4e0c0"), 0.85)


## 0.31 Waystone Divide: a flat ring round each stone. Ready = pulsing turquoise, cooling = a filling arc,
## the stone the runner just arrived at stays dim until the runner leaves it. Between waves a hint says how it works.
func _draw_waystones() -> void:
	if not game.is_waystone():
		return
	var col: Color = Color("80e1d7")
	var r: float = game.waystone_radius()
	var cd: float = float(Balance.WAYSTONES.get("cooldown", 6.0))
	var wave: bool = game.state == Game.State.WAVE
	for i in 2:
		var p: Vector2 = game.waystone(i)
		draw_set_transform(p + Vector2(0, 4), 0.0, Vector2(1.0, 0.5))
		if wave and game.warp_cd > 0.0:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(col, 0.18), 1.5)
			var k: float = 1.0 - game.warp_cd / maxf(cd, 0.01)
			draw_arc(Vector2.ZERO, r, -PI / 2.0, -PI / 2.0 + TAU * k, 32, Color(col, 0.7), 2.0)
		elif wave and i == game.warp_block:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(col, 0.25), 1.5)
		else:
			var pulse: float = 0.5 + 0.5 * sin(anim * 4.0 + float(i) * 1.7)
			draw_arc(Vector2.ZERO, r + pulse * 2.0, 0.0, TAU, 32, Color(col, 0.45 + 0.35 * pulse), 2.0 if wave else 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not wave:
			var other: String = String((Balance.WAYSTONES.get("names", ["WEST STONE", "EAST STONE"]) as Array)[1 - i])
			Fx.outlined(self, p + Vector2(0, -r - 16.0), "dash in: warp to %s" % other, 7, col, 0.85)
		if game.warp_flash > 0.0:
			var a: float = game.warp_flash / maxf(float(Balance.WAYSTONES.get("warp_time", 0.18)), 0.01)
			draw_circle(p, r * 0.8, Color(col, 0.35 * a))


## 0.30 Cinder Switchyard: the signal levers. Between waves the active one pulses and both say what a click does.
func _draw_switchyard() -> void:
	if not game.is_switchyard():
		return
	var levers: Array = Balance.SWITCHYARD.get("levers", [])
	var build: bool = game.state == Game.State.BUILD
	for i in levers.size():
		var lv: Vector2 = levers[i]
		var on: bool = i == game.signal_lane
		var c: Color = Color("ffad67")
		if on:
			var pulse: float = 0.5 + 0.5 * sin(anim * 3.0)
			draw_set_transform(lv + Vector2(0, 3), 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, 12.0 + pulse * 2.0, 0.0, TAU, 24, Color(c, 0.55 + 0.3 * pulse), 1.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif build:
			draw_set_transform(lv + Vector2(0, 3), 0.0, Vector2(1.0, 0.5))
			draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if build:
			var label: String = ("RESERVE: %s" % Game.lane_name(i)) if on else ("click: send reserve %s" % Game.lane_name(i).to_lower())
			var offs: Array = Balance.SWITCHYARD.get("label_offsets", [])
			var lo: Vector2 = offs[i] if i < offs.size() else Vector2(0, -20)
			Fx.outlined(self, lv + lo, label, 7, c if on else Color("f4e0c0"), 0.95 if on else 0.7)


func _draw_lane_and_ground() -> void:
	var art: bool = floor_tex != null
	var chev: Color = Color("f4e0c0").lerp(Color("ffe8b0"), lamps) if art else Color("8a6c50")
	# lanes (the floor art already has the brick road)
	for li in Balance.LANES.size():
		if Balance.MODE == "stand":
			break   # 0.39 Last Stand: no roads, foes come straight in from every edge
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
		var lines: PackedVector2Array = PackedVector2Array()
		var d: float = fmod(anim * 14.0, 24.0)
		while d < total:
			var info: Array = _point_on(pts, d)
			var pos: Vector2 = info[0]
			var dir: Vector2 = info[1]
			var n: Vector2 = dir.orthogonal()
			lines.append(pos - dir * 3.0 + n * 3.0)
			lines.append(pos)
			lines.append(pos - dir * 3.0 - n * 3.0)
			lines.append(pos)
			d += 24.0
		draw_multiline(lines, chev, 1.0)
		# lane entrance marker, just inside the arena where the lane comes in
		var in_dir: Vector2 = (pts[1] - pts[0]).normalized()
		var start: Vector2 = pts[0].clamp(Vector2.ZERO, Balance.ARENA) + in_dir * 26.0
		Hud.text(self, start + Vector2(0, -14), Game.lane_name(li), 7, Color("f4e0c0") if art else Color("b8987a"), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_switchyard()
	_draw_floodway()
	_draw_waystones()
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
		elif g["kind"] == "spore":
			# 0.28 Spore Still: a soft cloud with drifting motes; acid clouds (Corrosion) read yellower
			var age: float = float(g["life"]) - float(g["t"])
			var a: float = clampf(age / 0.35, 0.0, 1.0) * clampf(float(g["t"]) / 0.8, 0.0, 1.0)
			var sc: Color = Color("b7d474") if not bool(g.get("acid", false)) else Color("d8e84a")
			draw_circle(gp, gr, Color(sc, 0.2 * a))
			draw_arc(gp, gr, 0.0, TAU, 24, Color(sc, 0.35 * a), 1.0)
			draw_circle(gp + Vector2(-gr * 0.3, -gr * 0.15), gr * 0.62, Color(sc, 0.12 * a))
			draw_circle(gp + Vector2(gr * 0.32, gr * 0.1), gr * 0.55, Color(sc, 0.12 * a))
			for j in 6:
				var ph: float = fmod(anim * 0.45 + j * 0.173, 1.0)
				var mp: Vector2 = gp + Vector2.from_angle(j * 1.05 + anim * 0.6) * gr * 0.75 * (0.3 + 0.7 * fmod(j * 0.61, 1.0)) + Vector2(0, -ph * 6.0)
				draw_rect(Rect2(mp, Vector2(1.5, 1.5)), Color(Color("faf3af"), a * (1.0 - ph)))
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
	# 0.28 Threadkeeper triplines: a pale thread with two bright end pips (go round them or dash through)
	for tl: Dictionary in game.triplines:
		var ta: Vector2 = tl["a"]
		var tb: Vector2 = tl["b"]
		var fade: float = clampf(float(tl["t"]) / 0.6, 0.0, 1.0)
		draw_line(ta + Vector2(0, 1), tb + Vector2(0, 1), Color(0, 0, 0, 0.35 * fade), 1.0)
		draw_line(ta, tb, Color(0.75, 0.97, 0.94, 0.9 * fade), 1.0)
		var pulse: float = 2.0 + sin(anim * 8.0) * 0.6
		for ep: Vector2 in [ta, tb]:
			draw_circle(ep, pulse, Color(0.54, 0.94, 0.91, fade))
			draw_circle(ep, 1.0, Color(1, 1, 1, fade))
	game.a34.draw(self, anim)   # 0.34 Burning Glass lines, Spore Pods, Carriers
	game.p36.draw(self, anim)   # 0.36 Light Walls, painted / melted foes, Iron Maidens, swarm kites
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
	if armed:
		var i: int = int(tw.lvl(0) >= 1) + 2 * int(tw.lvl(1) >= 1)
		draw_set_transform(c, spin, Vector2(1.25, 1.25))
		draw_texture_rect(Art.combat_shapes.cages[i], CombatShapes.CAGE_RECT, false, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var rect: Rect2 = CombatShapes.CAGE_RECT
		rect.position += c
		draw_texture_rect(Art.combat_shapes.cages[4], rect, false, Color(1, 1, 1, alpha))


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
	if Balance.MODE == "stand":
		return   # 0.39 Last Stand: the keep is drawn by Stand.KeepArt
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
