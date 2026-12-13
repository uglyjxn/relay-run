class_name Ornate
extends RefCounted
## 0.14 (jan): ornate in-game UI. Frames with chamfered corners, metal trims, corner
## brackets, gems, ribbons and dividers, drawn with plain canvas calls so they stay crisp
## at 640x360. Two looks for the mock-up: "gilded" (warm wood + gold) and "arcane"
## (dark slate + glowing silver). The title screen is not touched yet.

static var style: String = "gilded"

const DARK := Color("120c10")


## Palette for the current look.
static func pal() -> Dictionary:
	if style == "arcane":
		return {
			"fill": Color("1a1b29"), "fill2": Color("232539"), "bar": Color("15161f"),
			"metal": Color("9aa6c8"), "metal_hi": Color("e4ecff"), "metal_lo": Color("4a5272"),
			"glow": Color("6fe3ff"), "gem": Color("6fe3ff"), "title": Color("dff6ff"),
		}
	if style == "iron":
		# 0.39 Last Stand: blackened iron + dried-blood red
		return {
			"fill": Color("1a1416"), "fill2": Color("231b1d"), "bar": Color("141012"),
			"metal": Color("8a8088"), "metal_hi": Color("cfc4c8"), "metal_lo": Color("3a3236"),
			"glow": Color("e0483a"), "gem": Color("b0261e"), "title": Color("f0d8cc"),
		}
	return {
		"fill": Color("2a1d1c"), "fill2": Color("36261f"), "bar": Color("221815"),
		"metal": Color("d69a48"), "metal_hi": Color("ffe39a"), "metal_lo": Color("6b4418"),
		"glow": Color("ffcf6a"), "gem": Color("e0503a"), "title": Color("ffe9b8"),
	}


## Metal colours for a rarity (cards): bronze / silver / gold.
static func rarity_metal(rarity: String) -> Array[Color]:
	match rarity:
		"rare":
			return [Color("b8c2e0"), Color("f2f5ff"), Color("4e5778")]
		"mythic":
			return [Color("f0b23c"), Color("fff0a8"), Color("7a4a10")]
	return [Color("b07a4a"), Color("e8c08a"), Color("5a3a1c")]


static func _metal(metal: Array[Color]) -> Array[Color]:
	if not metal.is_empty():
		return metal
	var P: Dictionary = pal()
	var out: Array[Color] = [P["metal"], P["metal_hi"], P["metal_lo"]]
	return out


static func _chamfer(r: Rect2, c: float) -> PackedVector2Array:
	var p: Vector2 = r.position
	var e: Vector2 = r.end
	return PackedVector2Array([
		Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c),
		Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), Vector2(p.x, p.y + c),
	])


static func _outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float = 1.0) -> void:
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, col, w)


## Small diamond gem with a highlight pixel.
static func gem(ci: CanvasItem, c: Vector2, col: Color, s: float = 3.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s - 1), c + Vector2(s + 1, 0), c + Vector2(0, s + 1), c + Vector2(-s - 1, 0)]), DARK)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c, c + Vector2(-s, 0)]), col.lightened(0.25))
	ci.draw_rect(Rect2(c + Vector2(-1, -s * 0.5 - 0.5), Vector2(1, 1)), Color(1, 1, 1, 0.9))


## Corner bracket (L of metal with a stud) for one corner; sx/sy = +1/-1 point inwards.
static func _corner(ci: CanvasItem, p: Vector2, sx: float, sy: float, m: Array[Color], big: bool) -> void:
	var L: float = 9.0 if big else 6.0
	ci.draw_rect(Rect2(p + Vector2(minf(0, sx * L), minf(0, sy * 2)), Vector2(L, 2)).abs(), m[2])
	ci.draw_rect(Rect2(p + Vector2(minf(0, sx * 2), minf(0, sy * L)), Vector2(2, L)).abs(), m[2])
	ci.draw_rect(Rect2(p + Vector2(minf(0, sx * (L - 1)), minf(0, sy * 1)), Vector2(L - 1, 1)).abs(), m[0])
	ci.draw_rect(Rect2(p + Vector2(minf(0, sx * 1), minf(0, sy * (L - 1))), Vector2(1, L - 1)).abs(), m[0])
	if big:
		# little scroll: two diagonal pixels and a curl
		for k in 3:
			ci.draw_rect(Rect2(p + Vector2(sx * (3 + k), sy * (3 + k)) - Vector2(0.5, 0.5), Vector2(1, 1)), m[1] if k == 0 else m[0])
		ci.draw_rect(Rect2(p + Vector2(sx * 6, sy * 4) - Vector2(0.5, 0.5), Vector2(1, 1)), m[0])
		ci.draw_rect(Rect2(p + Vector2(sx * 4, sy * 6) - Vector2(0.5, 0.5), Vector2(1, 1)), m[0])
	ci.draw_circle(p + Vector2(sx * 1.5, sy * 1.5), 1.6, m[1])


## The main ornate frame. level 0 = simple trim + studs, 1 = double trim + brackets,
## 2 = filigree brackets + top gem, 3 = mythic: glow halo, shimmer sweep, sparkles.
static func frame(ci: CanvasItem, r: Rect2, accent: Color, level: int = 1, t: float = 0.0, metal: Array[Color] = [], fill_alpha: float = 0.96) -> void:
	var P: Dictionary = pal()
	var m: Array[Color] = _metal(metal)
	var c: float = 3.0 if level >= 1 else 2.0
	if level >= 3:
		# soft pulsing halo
		var g: float = 0.18 + 0.1 * sin(t * 3.0)
		for k in 3:
			_outline(ci, _chamfer(r.grow(2 + k * 2), c + 2 + k * 2), Color(m[1], g * (1.0 - k * 0.3)), 2.0)
	var pts: PackedVector2Array = _chamfer(r, c)
	var fill: Color = Color(P["fill"], fill_alpha)
	ci.draw_colored_polygon(pts, fill)
	# gentle top-down shading and an accent wash
	ci.draw_rect(Rect2(r.position + Vector2(c, 1), Vector2(r.size.x - c * 2, r.size.y * 0.45)), Color(P["fill2"], 0.55 * fill_alpha))
	ci.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 4), Vector2(r.size.x - 2, 3)), Color(0, 0, 0, 0.25 * fill_alpha))
	if accent.a > 0.0:
		ci.draw_rect(Rect2(r.position + Vector2(c, 1), Vector2(r.size.x - c * 2, r.size.y - 2)), Color(accent, 0.06))
	_outline(ci, _chamfer(r.grow(1), c + 1), DARK)
	_outline(ci, pts, m[0])
	if level >= 1:
		_outline(ci, _chamfer(r.grow(-2), maxf(1.0, c - 1)), Color(m[2], 0.9))
		_outline(ci, _chamfer(r.grow(-3), maxf(1.0, c - 1)), Color(accent if accent.a > 0.0 else m[0], 0.35))
	# top highlight line on the metal
	ci.draw_line(Vector2(r.position.x + c, r.position.y + 0.5), Vector2(r.end.x - c, r.position.y + 0.5), Color(m[1], 0.7))
	if level >= 1:
		_corner(ci, r.position + Vector2(1, 1), 1, 1, m, level >= 2)
		_corner(ci, Vector2(r.end.x - 1, r.position.y + 1), -1, 1, m, level >= 2)
		_corner(ci, Vector2(r.position.x + 1, r.end.y - 1), 1, -1, m, level >= 2)
		_corner(ci, r.end - Vector2(1, 1), -1, -1, m, level >= 2)
	else:
		for q: Vector2 in [r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2), Vector2(r.position.x + 2, r.end.y - 2), r.end - Vector2(2, 2)]:
			ci.draw_circle(q, 1.2, m[1])
	if level >= 2:
		# crest on the top edge: metal plate with a gem
		var cx: float = r.get_center().x
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 10, r.position.y), Vector2(cx - 5, r.position.y - 4), Vector2(cx + 5, r.position.y - 4), Vector2(cx + 10, r.position.y), Vector2(cx + 5, r.position.y + 3), Vector2(cx - 5, r.position.y + 3)]), m[2])
		_outline(ci, PackedVector2Array([Vector2(cx - 10, r.position.y), Vector2(cx - 5, r.position.y - 4), Vector2(cx + 5, r.position.y - 4), Vector2(cx + 10, r.position.y), Vector2(cx + 5, r.position.y + 3), Vector2(cx - 5, r.position.y + 3)]), m[0])
		gem(ci, Vector2(cx, r.position.y - 0.5), accent if accent.a > 0.0 else P["gem"], 2.5)
		# matching drop on the bottom edge
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, r.end.y), Vector2(cx, r.end.y + 4), Vector2(cx + 6, r.end.y), Vector2(cx, r.end.y - 3)]), m[2])
		_outline(ci, PackedVector2Array([Vector2(cx - 6, r.end.y), Vector2(cx, r.end.y + 4), Vector2(cx + 6, r.end.y), Vector2(cx, r.end.y - 3)]), m[0])
	if level >= 3:
		# wing flourishes beside the crest
		var cx2: float = r.get_center().x
		var y: float = r.position.y - 1
		for sgn: float in [-1.0, 1.0]:
			for k in 4:
				var x: float = cx2 + sgn * (12 + k * 3)
				ci.draw_rect(Rect2(Vector2(x - 1, y - 3 + k), Vector2(3, 1)), m[0] if k % 2 == 0 else m[1])
		# shimmer sweeping across the card every few seconds
		var ph: float = fmod(t * 0.45, 1.6)
		if ph < 1.0:
			var sx: float = r.position.x + (r.size.x + 40.0) * ph - 20.0
			for k2 in 6:
				var a: float = 0.08 * (1.0 - absf(k2 - 2.5) / 3.0)
				var x0: float = clampf(sx + k2 * 3.0, r.position.x + 3, r.end.x - 3)
				var x1: float = clampf(sx + k2 * 3.0 + 3.0, r.position.x + 3, r.end.x - 3)
				if x1 > x0:
					ci.draw_rect(Rect2(x0, r.position.y + 3, x1 - x0, r.size.y - 6), Color(1, 0.95, 0.75, a))
		# twinkles on the frame
		for k3 in 4:
			var u: float = fmod(t * 0.3 + k3 * 0.27, 1.0)
			var tw: float = maxf(0.0, sin(t * 4.0 + k3 * 2.1))
			var per: float = 2.0 * (r.size.x + r.size.y)
			var d: float = u * per
			var pt: Vector2
			if d < r.size.x:
				pt = r.position + Vector2(d, 0)
			elif d < r.size.x + r.size.y:
				pt = r.position + Vector2(r.size.x, d - r.size.x)
			elif d < 2 * r.size.x + r.size.y:
				pt = r.end - Vector2(d - r.size.x - r.size.y, 0)
			else:
				pt = r.position + Vector2(0, r.size.y - (d - 2 * r.size.x - r.size.y))
			ci.draw_rect(Rect2(pt - Vector2(0.5, 2.5), Vector2(1, 5)), Color(1, 1, 0.85, tw * 0.9))
			ci.draw_rect(Rect2(pt - Vector2(2.5, 0.5), Vector2(5, 1)), Color(1, 1, 0.85, tw * 0.9))


## Header strip inside a frame (darker band with a trim line under it).
static func header(ci: CanvasItem, r: Rect2, col: Color, metal: Array[Color] = []) -> void:
	var P: Dictionary = pal()
	var m: Array[Color] = _metal(metal)
	ci.draw_rect(r, Color(col, 0.18))
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(m[0], 0.8))
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y), Vector2(r.size.x, 1)), Color(DARK, 0.6))


## Horizontal divider: fading metal line with a gem in the middle.
static func divider(ci: CanvasItem, c: Vector2, w: float, col: Color = Color(0, 0, 0, 0)) -> void:
	var P: Dictionary = pal()
	var m: Color = P["metal"]
	for k in 8:
		var a: float = 0.9 * (1.0 - k / 8.0)
		var seg: float = w / 2.0 / 8.0
		ci.draw_rect(Rect2(c.x + 5 + k * seg, c.y, seg, 1), Color(m, a))
		ci.draw_rect(Rect2(c.x - 5 - (k + 1) * seg, c.y, seg, 1), Color(m, a))
	gem(ci, c + Vector2(0, 0.5), col if col.a > 0.0 else P["gem"], 2.0)


## Top / bottom HUD bar: dark plank with a metal trim on the edge facing the field,
## studs at the ends and small diamonds along the trim.
static func bar(ci: CanvasItem, r: Rect2, trim_at_bottom: bool) -> void:
	var P: Dictionary = pal()
	ci.draw_rect(r, Color(P["bar"], 0.96))
	# plank grain
	for y in range(int(r.position.y) + 3, int(r.end.y) - 1, 5):
		ci.draw_line(Vector2(r.position.x, y + 0.5), Vector2(r.end.x, y + 0.5), Color(P["fill2"], 0.35))
	var ty: float = r.end.y - 2.0 if trim_at_bottom else r.position.y
	ci.draw_rect(Rect2(r.position.x, ty, r.size.x, 2), P["metal_lo"])
	ci.draw_rect(Rect2(r.position.x, ty + (0.0 if trim_at_bottom else 1.0), r.size.x, 1), P["metal"])
	ci.draw_rect(Rect2(r.position.x, ty + (2.0 if trim_at_bottom else -1.0), r.size.x, 1), DARK)
	var x: float = r.position.x + 40.0
	while x < r.end.x - 20.0:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, ty - 1), Vector2(x + 2, ty + 1), Vector2(x, ty + 3), Vector2(x - 2, ty + 1)]), P["metal_hi"])
		x += 80.0


## Ribbon banner across the screen with folded tails.
static func ribbon(ci: CanvasItem, c: Vector2, w: float, h: float, col: Color, alpha: float = 1.0) -> void:
	var P: Dictionary = pal()
	var x0: float = c.x - w / 2.0
	var x1: float = c.x + w / 2.0
	var y0: float = c.y - h / 2.0
	var y1: float = c.y + h / 2.0
	var dk: Color = Color(col.darkened(0.55), alpha)
	for sgn: float in [-1.0, 1.0]:
		var xe: float = x0 if sgn < 0 else x1
		var tail: PackedVector2Array = PackedVector2Array([Vector2(xe - sgn * 4, y0 + 4), Vector2(xe + sgn * 16, y0 + 4), Vector2(xe + sgn * 10, c.y + 4), Vector2(xe + sgn * 16, y1 + 4), Vector2(xe - sgn * 4, y1 + 4)])
		ci.draw_colored_polygon(tail, dk)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(xe, y1), Vector2(xe - sgn * 4, y1 + 4), Vector2(xe - sgn * 4, y1)]), Color(DARK, alpha))
	ci.draw_rect(Rect2(x0, y0, w, h), Color(P["fill"], 0.94 * alpha))
	ci.draw_rect(Rect2(x0, y0, w, h), Color(col, 0.22 * alpha))
	ci.draw_rect(Rect2(x0, y0, w, 1), Color(P["metal_hi"], 0.8 * alpha))
	ci.draw_rect(Rect2(x0, y0 + 1, w, 1), Color(P["metal"], alpha))
	ci.draw_rect(Rect2(x0, y1 - 2, w, 1), Color(P["metal"], alpha))
	ci.draw_rect(Rect2(x0, y1 - 1, w, 1), Color(P["metal_lo"], alpha))
	for sgn2: float in [-1.0, 1.0]:
		gem(ci, Vector2(c.x + sgn2 * (w / 2.0 - 8.0), c.y), Color(col, alpha), 2.0)


## Bevelled button / chip. state: 0 idle, 1 hot, 2 armed/lit.
static func button(ci: CanvasItem, r: Rect2, col: Color, hot: bool, lit: bool = false) -> void:
	var P: Dictionary = pal()
	var base: Color = P["fill2"] if not lit else col.darkened(0.45)
	if hot:
		base = base.lightened(0.12)
	ci.draw_rect(r, Color(base, 0.95))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.16 if not hot else 0.3))
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(0, 0, 0, 0.45))
	ci.draw_rect(r.grow(1), DARK, false, 1.0)
	ci.draw_rect(r, Color(col if (hot or lit) else P["metal_lo"], 0.9), false, 1.0)
	if hot:
		for sgn: float in [-1.0, 1.0]:
			var x: float = r.position.x - 4 if sgn < 0 else r.end.x + 4
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x, r.get_center().y - 3), Vector2(x - sgn * 3, r.get_center().y), Vector2(x, r.get_center().y + 3)]), col)


## Text with a 1 px dark drop shadow (headers on ornate frames).
static func shadow_text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	Hud.text(ci, pos + Vector2(1, 1), s, size, Color(DARK, col.a * 0.9), align, width)
	Hud.text(ci, pos, s, size, col, align, width)
