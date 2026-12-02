extends SceneTree
## 0.18 Old Town Square floor touch-up (jan 2026-12-02): paves over the 14 old build-spot planters
## (free placement since 0.16 made them decoration only), takes their warm patches out of the lamp
## layer, and adds a little ground life: weeds and moss in the joints, fallen leaves, petals by the
## stalls, puddles, drain grates and a chalk drawing. Starts from the 0.17 layers in tools/floors/src-0.17/
## (the output of tools/hd/hd_floor.py at F = 4/3), so it can be run again and gives the same result.
##   godot --headless --path . --script tools/floors/floor_ground.gd -- <out_dir>
## Python is not needed (the PC has none); geometry is copied from hd_floor.py and data/arena.tres.

const W: int = 640
const H: int = 360
const TOP: int = 24
const BOT: int = 340
const LANE: Array = [Vector2(-16, 96), Vector2(120, 96), Vector2(120, 280), Vector2(440, 280), Vector2(440, 188), Vector2(340, 188)]
const SPOTS: Array = [Vector2(180, 230), Vector2(60, 170), Vector2(264, 140), Vector2(376, 232), Vector2(500, 230), Vector2(470, 150), Vector2(180, 150),
		Vector2(276, 236), Vector2(390, 140), Vector2(60, 250), Vector2(280, 320), Vector2(440, 320), Vector2(190, 70), Vector2(60, 40)]
const PIGEONS: Array = [Vector2(236, 62), Vector2(243, 66), Vector2(600, 290), Vector2(40, 300)]   # static ones: the game has live pigeons now
const CORE: Vector2 = Vector2(320, 188)
const LAMPS: Array = [Vector2(150, 40), Vector2(380, 98), Vector2(580, 250), Vector2(30, 210), Vector2(600, 330), Vector2(340, 330), Vector2(220, 330), Vector2(520, 190)]
const STALLS: Array = [Vector2(256, TOP), Vector2(520, TOP), Vector2(580, BOT - 14), Vector2(6, BOT - 26)]
const BARRELS: Array = [Vector2(600, 120), Vector2(30, 120), Vector2(560, 200)]
const CRATES: Array = [Vector2(306, TOP + 6), Vector2(570, TOP + 6), Vector2(568, BOT - 10), Vector2(56, BOT - 22)]

const PAVE: Array = ["b8a890", "b0a088", "c0b098", "b4a48c"]
const GROUT: String = "8e7e70"
const HI: String = "d4c8b0"
const LO: String = "9a8a76"
const MOSS: Array = ["6a8a4a", "7a9a52"]

var F: float = 4.0 / 3.0
var img: Image
var rnd: RandomNumberGenerator = RandomNumberGenerator.new()
var keep: Array[Rect2] = []   # world rects the repaint must not touch (props, road, rosette)


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "art/floors"
	var src: String = "res://tools/floors/src-0.17/"
	img = Image.load_from_file(ProjectSettings.globalize_path(src + "town_base.png"))
	img.convert(Image.FORMAT_RGBA8)
	rnd.seed = 1802
	_protect()
	for s: Vector2 in SPOTS:
		_repave(Rect2(s.x - 16, s.y - 13, 34, 28))
	for p: Vector2 in PIGEONS:
		_repave(Rect2(p.x - 3, p.y - 3, 7, 6))
	_ambience()
	img.save_png(out.path_join("town_base.png"))
	_lamps().save_png(out.path_join("town_lamps.png"))
	print("floor_ground ok ", img.get_size())
	quit()


# ---------------------------------------------------------------- geometry

func lane_rects(width: float) -> Array[Rect2]:
	var h: float = width / 2.0
	var out: Array[Rect2] = []
	for i in LANE.size() - 1:
		var a: Vector2 = LANE[i]
		var b: Vector2 = LANE[i + 1]
		var x0: float = minf(a.x, b.x)
		var y0: float = minf(a.y, b.y)
		out.append(Rect2(x0 - h, y0 - h, absf(a.x - b.x) + width, absf(a.y - b.y) + width))
	return out


func _protect() -> void:
	keep.append_array(lane_rects(27))
	keep.append(Rect2(CORE.x - 37, CORE.y - 33, 74, 66))
	for l: Vector2 in LAMPS:
		keep.append(Rect2(l.x - 5, l.y - 22, 10, 26))
	for b: Vector2 in BARRELS:
		keep.append(Rect2(b.x - 7, b.y - 8, 14, 17))
	for c: Vector2 in CRATES:
		keep.append(Rect2(c.x - 2, c.y - 1, 14, 12))
	for s: Vector2 in STALLS:
		keep.append(Rect2(s.x - 3, s.y - 1, 52, 24))


func kept(x: float, y: float) -> bool:
	for r: Rect2 in keep:
		if r.has_point(Vector2(x, y)):
			return true
	return false


## world point is open floor: off the road, the rosette and props, inside the play band
func open(x: float, y: float, pad: float = 4.0) -> bool:
	if y < TOP + 6 or y > BOT - 4 or x < 4 or x > W - 4:
		return false
	for r: Rect2 in keep:
		if r.grow(pad).has_point(Vector2(x, y)):
			return false
	return true


# ---------------------------------------------------------------- pixel helpers (world units in, pixels out)

func p(v: float) -> int:
	return int(round(v * F))


func col(h: String) -> Color:
	return Color(h)


func shift(c: Color, d: int) -> Color:
	return Color(clampf(c.r + d / 255.0, 0, 1), clampf(c.g + d / 255.0, 0, 1), clampf(c.b + d / 255.0, 0, 1), c.a)


func px(ix: int, iy: int, c: Color, guard: bool = true) -> void:
	if ix < 0 or iy < 0 or ix >= img.get_width() or iy >= img.get_height():
		return
	if guard and kept((ix + 0.5) / F, (iy + 0.5) / F):
		return
	if c.a >= 1.0:
		img.set_pixel(ix, iy, c)
	else:
		var under: Color = img.get_pixel(ix, iy)
		img.set_pixel(ix, iy, Color(under.lerp(c, c.a), 1.0))


func rect(x0: float, y0: float, x1: float, y1: float, c: Color) -> void:
	for iy in range(p(y0), p(y1)):
		for ix in range(p(x0), p(x1)):
			px(ix, iy, c)


func hline(x0: float, x1: float, y: float, c: Color) -> void:
	for ix in range(p(x0), p(x1)):
		px(ix, p(y), c)


func vline(x: float, y0: float, y1: float, c: Color) -> void:
	for iy in range(p(y0), p(y1)):
		px(p(x), iy, c)


func pt(x: float, y: float, c: Color) -> void:
	px(p(x), p(y), c)


func ell(x0: float, y0: float, x1: float, y1: float, c: Color) -> void:
	var cx: float = (p(x0) + p(x1)) / 2.0
	var cy: float = (p(y0) + p(y1)) / 2.0
	var rx: float = (p(x1) - p(x0)) / 2.0
	var ry: float = (p(y1) - p(y0)) / 2.0
	for iy in range(p(y0), p(y1)):
		for ix in range(p(x0), p(x1)):
			var dx: float = (ix + 0.5 - cx) / rx
			var dy: float = (iy + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				px(ix, iy, c)


# ---------------------------------------------------------------- paving over the planters

## Repaint every flagstone cell that touches `area` (whole cells, so no seams), as hd_floor.py paves.
func _repave(area: Rect2) -> void:
	var row: int = 0
	var y: int = TOP - 8
	while y < BOT + 8:
		var off: int = (row % 2) * 8
		var x: int = -16 + off
		while x < W + 16:
			var cell: Rect2 = Rect2(x, y, 16, 16)
			if cell.intersects(area):
				var r: float = rnd.randf()
				if r < 0.18:
					stone(x, y, x + 8, y + 16)
					stone(x + 8, y, x + 16, y + 16)
				elif r < 0.30:
					stone(x, y, x + 16, y + 8)
					stone(x, y + 8, x + 16, y + 16)
				else:
					stone(x, y, x + 16, y + 16)
			x += 16
		y += 16
		row += 1


func stone(x0: float, y0: float, x1: float, y1: float) -> void:
	var g: float = 1.0 / F
	rect(x0, y0, x1, y1, col(GROUT))
	var base: Color = shift(col(PAVE[rnd.randi() % PAVE.size()]), rnd.randi_range(-5, 5))
	rect(x0, y0, x1 - g, y1 - g, base)
	hline(x0, x1 - g, y0, col(HI))
	vline(x0, y0, y1 - g, base.lerp(col(HI), 0.5))
	hline(x0 + g, x1 - g, y1 - 2 * g, col(LO))
	vline(x1 - 2 * g, y0 + g, y1 - g, base.lerp(col(LO), 0.6))
	var w: float = x1 - x0
	var h: float = y1 - y0
	for i in int(w * h / 14.0):
		pt(x0 + 1 + rnd.randf() * (w - 2.5), y0 + 1 + rnd.randf() * (h - 2.5), shift(base, [-14, -9, 10][rnd.randi() % 3]))
	if rnd.randf() < 0.35:
		var cx: float = x0 + rnd.randf() * w * 0.6 + 2
		var cy: float = y0 + rnd.randf() * h * 0.6 + 2
		ell(cx, cy, cx + 4 + rnd.randf() * 3, cy + 2 + rnd.randf() * 2, shift(base, 6))
	if rnd.randf() < 0.08:
		var cx2: float = x0 + rnd.randf() * w
		var cy2: float = y0 + 1
		for i in 4:
			var nx: float = clampf(cx2 + rnd.randf_range(-2.5, 2.5), x0 + 1, x1 - 1.5)
			var ny: float = minf(y1 - 1.5, cy2 + rnd.randf_range(2, 4))
			_line(cx2, cy2, nx, ny, shift(base, -24))
			cx2 = nx
			cy2 = ny
	if rnd.randf() < 0.12:
		rect(x1 - 2.5, y1 - 2.5, x1, y1, col(GROUT))
	if rnd.randf() < 0.10:
		for i in 5:
			pt(x0 + rnd.randf() * w, y1 - g + rnd.randf_range(-0.5, 0.3), col(MOSS[rnd.randi() % 2]))


func _line(ax: float, ay: float, bx: float, by: float, c: Color) -> void:
	var n: int = maxi(1, int(maxf(absf(bx - ax), absf(by - ay)) * F))
	for i in n + 1:
		var t: float = float(i) / n
		pt(lerpf(ax, bx, t), lerpf(ay, by, t), c)


# ---------------------------------------------------------------- ambience

func _spot(pad: float = 4.0) -> Vector2:
	for i in 200:
		var v: Vector2 = Vector2(rnd.randf_range(8, W - 8), rnd.randf_range(TOP + 8, BOT - 6))
		if open(v.x, v.y, pad):
			return v
	return Vector2(-100, -100)


func _ambience() -> void:
	# weeds and moss in the joints (snapped to the bottom grout line of a flag row)
	for i in 70:
		var v: Vector2 = _spot(2)
		var jy: float = TOP - 8 + 16 * round((v.y - TOP + 8) / 16.0) - 0.6
		_weed(v.x, jy)
	for i in 40:
		var v: Vector2 = _spot(2)
		var jy: float = TOP - 8 + 16 * round((v.y - TOP + 8) / 16.0) - 0.7
		for k in 4 + rnd.randi() % 4:
			pt(v.x + rnd.randf_range(-3, 3), jy + rnd.randf_range(-0.4, 0.4), col(MOSS[rnd.randi() % 2]))
	# fallen leaves: loose drifts against the road kerb and the props, single ones elsewhere
	var leaf_cols: Array = ["d08a3a", "c8662e", "e0b04a", "a8582a", "b89040"]
	for i in 26:
		var c: Vector2 = _spot(6)
		for k in 2 + rnd.randi() % 4:
			_leaf(c.x + rnd.randf_range(-6, 6), c.y + rnd.randf_range(-3, 3), col(leaf_cols[rnd.randi() % leaf_cols.size()]))
	# petals under the flower and fruit stalls
	for s: Vector2 in STALLS:
		for k in 14:
			var v: Vector2 = Vector2(s.x + rnd.randf_range(-4, 50), s.y + rnd.randf_range(16, 26))
			if open(v.x, v.y, 0):
				pt(v.x, v.y, col(["f08ac0", "f4f0ff", "e8506a", "ffd84a"][rnd.randi() % 4]))
	# puddles in low corners of the square
	for v: Vector2 in [Vector2(232, 186), Vector2(538, 112), Vector2(84, 212), Vector2(372, 300)]:
		_puddle(v.x, v.y, rnd.randf_range(7, 10), rnd.randf_range(3.2, 4.4))
	# drain grates by the road
	for v: Vector2 in [Vector2(104, 200), Vector2(300, 300), Vector2(456, 230)]:
		_grate(v.x, v.y)
	# a chalk hopscotch someone left in the corner
	_chalk(536, 288)


func _weed(x: float, y: float) -> void:
	var greens: Array = ["4a8a40", "5a9a48", "6aaa52", "3e7a3a"]
	var n: int = 2 + rnd.randi() % 3
	for k in n:
		var bx: float = x + rnd.randf_range(-1.6, 1.6)
		var hgt: float = rnd.randf_range(1.2, 3.0)
		var lean: float = rnd.randf_range(-0.9, 0.9)
		_line(bx, y, bx + lean, y - hgt, col(greens[rnd.randi() % greens.size()]))
	if rnd.randf() < 0.25:
		pt(x + rnd.randf_range(-1, 1), y - 2.4, col(["f4f0ff", "ffd84a"][rnd.randi() % 2]))


## a leaf in screen pixels: two lit texels and a shaded one, in one of four turns, plus a soft shadow
func _leaf(x: float, y: float, c: Color) -> void:
	var shapes: Array = [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)],
			[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]]
	var s: Array = shapes[rnd.randi() % shapes.size()]
	var o: Vector2i = Vector2i(p(x), p(y))
	px(o.x + 1, o.y + 2, Color(col("5a4a3e"), 0.35))
	px(o.x + s[0].x, o.y + s[0].y, shift(c, 16))
	px(o.x + s[1].x, o.y + s[1].y, c)
	px(o.x + s[2].x, o.y + s[2].y, shift(c, -26))


func _puddle(x: float, y: float, rx: float, ry: float) -> void:
	ell(x - rx - 0.8, y - ry - 0.6, x + rx + 0.8, y + ry + 0.8, Color(col("6a5e58"), 0.55))   # damp rim
	ell(x - rx, y - ry, x + rx, y + ry, col("7d8ea0"))
	ell(x - rx * 0.8, y - ry * 0.85, x + rx * 0.75, y + ry * 0.6, col("94a8bc"))
	hline(x - rx * 0.45, x + rx * 0.1, y - ry * 0.45, col("d4e4f0"))       # sky glint
	hline(x + rx * 0.2, x + rx * 0.45, y - ry * 0.1, col("c0d4e4"))
	ell(x + rx * 0.3 - 1.5, y + ry * 0.15 - 0.7, x + rx * 0.3 + 1.5, y + ry * 0.15 + 0.7, col("6c7e92"))  # a fallen leaf's shadow


func _grate(x: float, y: float) -> void:
	rect(x - 5, y - 3.5, x + 5, y + 3.5, col("5a5060"))
	rect(x - 4.4, y - 2.9, x + 4.4, y + 2.9, col("2a2630"))
	for k in 5:
		vline(x - 3.4 + k * 1.7, y - 2.9, y + 2.9, col("6a6474"))
	hline(x - 5, x + 5, y - 3.5, col("8a8094"))


func _chalk(x: float, y: float) -> void:
	var c: Color = Color(col("f8f4ec"), 0.7)
	var boxes: Array = [Vector2(0, 0), Vector2(0, -7), Vector2(-3.5, -14), Vector2(3.5, -14), Vector2(0, -21), Vector2(-3.5, -28), Vector2(3.5, -28)]
	for b: Vector2 in boxes:
		var bx: float = x + b.x
		var by: float = y + b.y
		hline(bx - 3.5, bx + 3.5, by - 3.5, c)
		hline(bx - 3.5, bx + 3.5, by + 3.5, c)
		vline(bx - 3.5, by - 3.5, by + 3.5, c)
		vline(bx + 3.5, by - 3.5, by + 3.5, c)
	for k in 7:
		var a: float = k / 7.0 * TAU
		pt(x + cos(a) * 3.2, y - 36 + sin(a) * 2.6, c)
	pt(x + 1.2, y - 1, Color(col("f08ac0"), 0.8))   # a pink chalk mark in the first box
	pt(x + 1.8, y - 0.4, Color(col("f08ac0"), 0.8))


# ---------------------------------------------------------------- lamp layer without the spot patches

## Same as hd_floor.py glow(): stepped light pools under the lamps, a warm lift on the road, lit bulbs.
## The 0.17 layer also put a warm patch on every build spot; that is gone with the planters.
func _lamps() -> Image:
	var L: Image = Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for l: Vector2 in LAMPS:
		for ra: Vector2 in [Vector2(40, 12), Vector2(34, 14), Vector2(28, 16), Vector2(22, 18), Vector2(16, 22), Vector2(10, 28)]:
			_over_ell(L, l.x - ra.x, l.y - 6 - ra.x * 0.7, l.x + ra.x, l.y - 6 + ra.x * 0.7, Color8(255, 190, 90, int(ra.y)))
	for r: Rect2 in lane_rects(20):
		for iy in range(p(r.position.y), p(r.end.y)):
			for ix in range(p(r.position.x), p(r.end.x)):
				_over(L, ix, iy, Color8(255, 190, 130, 46))
	for l: Vector2 in LAMPS:
		for iy in range(p(l.y - 18), p(l.y - 14)):
			for ix in range(p(l.x - 2.5), p(l.x + 2.5)):
				_put(L, ix, iy, Color8(255, 244, 192))
		for iy in range(p(l.y - 18), p(l.y - 16.5)):
			for ix in range(p(l.x - 2.5), p(l.x - 1)):
				_put(L, ix, iy, Color8(255, 255, 255))
		for iy in range(p(l.y - 18), p(l.y - 14)):
			_put(L, p(l.x), iy, Color8(42, 38, 48))
	return L


func _put(L: Image, ix: int, iy: int, c: Color) -> void:
	if ix >= 0 and iy >= 0 and ix < L.get_width() and iy < L.get_height():
		L.set_pixel(ix, iy, c)


## "over" compositing of a straight-alpha colour onto a straight-alpha pixel
func _over(L: Image, ix: int, iy: int, c: Color) -> void:
	if ix < 0 or iy < 0 or ix >= L.get_width() or iy >= L.get_height():
		return
	var d: Color = L.get_pixel(ix, iy)
	var oa: float = c.a + d.a * (1.0 - c.a)
	if oa <= 0.0:
		return
	var rgb: Color = (Color(c.r, c.g, c.b) * c.a + Color(d.r, d.g, d.b) * d.a * (1.0 - c.a)) / oa
	L.set_pixel(ix, iy, Color(rgb.r, rgb.g, rgb.b, oa))


func _over_ell(L: Image, x0: float, y0: float, x1: float, y1: float, c: Color) -> void:
	var cx: float = (p(x0) + p(x1)) / 2.0
	var cy: float = (p(y0) + p(y1)) / 2.0
	var rx: float = (p(x1) - p(x0)) / 2.0
	var ry: float = (p(y1) - p(y0)) / 2.0
	for iy in range(p(y0), p(y1)):
		for ix in range(p(x0), p(x1)):
			var dx: float = (ix + 0.5 - cx) / rx
			var dy: float = (iy + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_over(L, ix, iy, c)
