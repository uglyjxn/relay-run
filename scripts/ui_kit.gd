class_name UiKit
extends RefCounted
## 0.35 (jan): pixel-art menu UI. Frames, buttons, cards, the header ribbon, picture insets, key caps,
## difficulty gems, the menu backdrop and the hand-made "CHUD-RUN" logo are PNGs in art/ui/<skin>/,
## drawn pixel by pixel by tools/ui_art/make_ui.py (never hand-edit them). 1 art px = 1 base px.
## Frames are 9-slices (StyleBoxTexture, tiled edges and centre), so they stretch to any rect.

static var skin: String = "gilded"
static var _tex: Dictionary = {}
static var _boxes: Dictionary = {}

## name -> 9-slice margin (px); the banner only stretches sideways.
const MARGINS: Dictionary = {
	"panel": 12, "card": 8, "card_sel": 8, "button": 8, "button_sel": 8, "inset": 4, "plate": 4, "keycap": 4,
}


## Text colours per skin: on dark panels, on buttons (the trail buttons are cream boards), headings.
static func pal() -> Dictionary:
	match skin:
		"trail":
			return {"txt": Color("f4e6cc"), "dim": Color("b89c80"), "head": Color("ffd6a0"), "accent": Color("ff8a3c"),
				"btn": Color("4a2c1c"), "btn_sel": Color("3a1a0c"), "btn_dim": Color("6b4a32"), "banner": Color("fff4e0"),
				"value": Color("8a3a1c"), "plate_txt": Color("3a2418"), "shade": Color(0.12, 0.08, 0.05, 0.55)}
		"crystal":
			return {"txt": Color("e4ecff"), "dim": Color("8f9ac0"), "head": Color("b8f0ff"), "accent": Color("6fe3ff"),
				"btn": Color("aab4d4"), "btn_sel": Color("ffffff"), "btn_dim": Color("8f9ac0"), "banner": Color("e0fbff"),
				"value": Color("6fe3ff"), "plate_txt": Color("c8d4ee"), "shade": Color(0.03, 0.04, 0.09, 0.6)}
	return {"txt": Color("faece0"), "dim": Color("b09a94"), "head": Color("ffe9b8"), "accent": Color("3ec1d3"),
		"btn": Color("c8b0a0"), "btn_sel": Color("fff3c8"), "btn_dim": Color("b09a94"), "banner": Color("ffe9b8"),
		"value": Color("ffd84a"), "plate_txt": Color("ffe9b8"), "shade": Color(0.07, 0.04, 0.05, 0.55)}


static func set_skin(s: String) -> void:
	if s in ["gilded", "trail", "crystal"]:
		skin = s
		_tex.clear()
		_boxes.clear()


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var p: String = "res://art/ui/%s/%s.png" % [skin, name]
		_tex[name] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[name]


static func _box(name: String) -> StyleBoxTexture:
	if _boxes.has(name):
		return _boxes[name]
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex(name)
	var m: float = float(MARGINS.get(name, 4))
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_boxes[name] = sb
	return sb


## A 9-slice piece stretched over r (snapped to whole pixels so the art stays crisp).
static func nine(ci: CanvasItem, name: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	if tex(name) == null:
		return
	var sb: StyleBoxTexture = _box(name)
	sb.modulate_color = mod
	ci.draw_style_box(sb, Rect2(r.position.round(), r.size.round()))


## Header ribbon centred on c (its middle), w wide, with the caption on it.
static func banner(ci: CanvasItem, c: Vector2, w: float, caption: String, size: int = 14) -> void:
	var t: Texture2D = tex("banner")
	if t == null:
		return
	var th: float = t.get_height()
	var tw: float = t.get_width()
	var x0: float = round(c.x - w * 0.5)
	var y0: float = round(c.y - th * 0.5)
	var e: float = 22.0
	ci.draw_texture_rect_region(t, Rect2(x0, y0, e, th), Rect2(0, 0, e, th))
	ci.draw_texture_rect_region(t, Rect2(x0 + w - e, y0, e, th), Rect2(tw - e, 0, e, th))
	ci.draw_texture_rect_region(t, Rect2(x0 + e, y0, w - 2.0 * e, th), Rect2(e, 0, tw - 2.0 * e, th))
	var P: Dictionary = pal()
	Hud.text(ci, Vector2(c.x + 1, y0 + 16), caption, size, Color(0, 0, 0, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	Hud.text(ci, Vector2(c.x, y0 + 15), caption, size, P["banner"], HORIZONTAL_ALIGNMENT_CENTER)


## The pixel logo, top-centred on p, whole-number scale.
static func logo(ci: CanvasItem, p: Vector2, s: float = 1.0) -> Rect2:
	var t: Texture2D = tex("logo")
	if t == null:
		return Rect2(p, Vector2.ZERO)
	var sz: Vector2 = t.get_size() * s
	var r: Rect2 = Rect2((p - Vector2(sz.x * 0.5, 0)).round(), sz)
	ci.draw_texture_rect(t, r, false)
	return r


## Full-screen menu backdrop: tiled pattern + dithered vignette.
static func backdrop(ci: CanvasItem, size: Vector2, alpha: float = 1.0) -> void:
	var t: Texture2D = tex("backdrop")
	if t != null:
		ci.draw_texture_rect(t, Rect2(Vector2.ZERO, size), true, Color(1, 1, 1, alpha))
	vignette(ci, size)


static func vignette(ci: CanvasItem, size: Vector2) -> void:
	var v: Texture2D = tex("vignette")
	if v != null:
		ci.draw_texture_rect(v, Rect2(Vector2.ZERO, size), false)


## A key cap with a label (Enter, Esc, arrows, A / B). Returns its width.
static func keycap(ci: CanvasItem, p: Vector2, label: String) -> float:
	var w: float = maxf(12.0, Hud.text_width(label, 7) + 8.0)
	nine(ci, "keycap", Rect2(p, Vector2(w, 12)))
	Hud.text(ci, Vector2(p.x + w * 0.5 - 320.0, p.y + 8), label, 7, Color("2a2028"), HORIZONTAL_ALIGNMENT_CENTER, 640.0)
	return w


## Footer hint line: parts alternate between key caps ("[Enter]") and words, centred on x.
static func hint(ci: CanvasItem, c: Vector2, parts: Array[String]) -> void:
	var widths: Array[float] = []
	var total: float = 0.0
	for s: String in parts:
		var w: float = (maxf(12.0, Hud.text_width(s.substr(1, s.length() - 2), 7) + 8.0)) if s.begins_with("[") else Hud.text_width(s, 8)
		widths.append(w)
		total += w + 3.0
	var x: float = round(c.x - total * 0.5)
	var P: Dictionary = pal()
	for i in parts.size():
		var s: String = parts[i]
		if s.begins_with("["):
			keycap(ci, Vector2(x, c.y - 9), s.substr(1, s.length() - 2))
		else:
			Hud.text(ci, Vector2(x + 1, c.y + 1), s, 8, Color(0, 0, 0, 0.85))
			Hud.text(ci, Vector2(x, c.y), s, 8, P["txt"])
		x += widths[i] + 3.0


## Difficulty as 1-4 gems in the tier colour.
static func tier_gems(ci: CanvasItem, p: Vector2, tier: String) -> float:
	var n: int = {"Beginner": 1, "Intermediate": 2, "Advanced": 3, "Expert": 4}.get(tier, 0)
	var on: Texture2D = tex("pip_" + tier.to_lower())
	var off: Texture2D = tex("pip_off")
	for i in 4:
		var t: Texture2D = on if i < n else off
		if t != null:
			ci.draw_texture(t, (p + Vector2(i * 8, 0)).round())
	return 32.0


# ------------------------------------------------------------------ 0.35: the painted menu scene
## Spots in the scene from tools/ui_art/make_bg.py (it prints them): core foot, lamp heads, towers beside the lane.
const BG_CORE := Vector2(486, 186)
const BG_LAMPS: Array[Vector2] = [Vector2(205, 341), Vector2(231, 309), Vector2(206, 281), Vector2(120, 258), Vector2(232, 245), Vector2(315, 236), Vector2(403, 228), Vector2(434, 222), Vector2(473, 217)]
const BG_TOWERS: Array[Vector3] = [Vector3(260, 309, 0.78), Vector3(124, 264, 0.62), Vector3(302, 247, 0.56), Vector3(380, 236, 0.52), Vector3(455, 228, 0.5)]
const BG_TOWER_KEYS: Array[String] = ["ballista", "bell", "coil", "mortar", "prism"]


## The menu scene (sky, drifting clouds, valley with the lane, the core on its mesa, towers along the lane).
## shade > 0 darkens it for the map / runner select so the cards stay readable.
static func scene(ci: CanvasItem, size: Vector2, t: float, shade: float = 0.0) -> void:
	var sky: Texture2D = tex("bg_sky")
	if sky == null:
		backdrop(ci, size)
		return
	ci.draw_texture_rect(sky, Rect2(Vector2.ZERO, size), false)
	var cl: Texture2D = tex("bg_clouds")
	if cl != null:
		var off: float = fposmod(round(t * 3.0), cl.get_width())
		for k in 2:
			ci.draw_texture(cl, Vector2(off - cl.get_width() * k, 60))
	var night: bool = skin == "crystal"
	var land: Texture2D = tex("bg_land")
	if land != null:
		ci.draw_texture_rect(land, Rect2(Vector2.ZERO, size), false)
	# towers beside the lane (far ones a little hazy)
	for i in BG_TOWERS.size():
		var s: Vector3 = BG_TOWERS[i]
		var key: String = BG_TOWER_KEYS[i % BG_TOWER_KEYS.size()]
		if Art.tex.has(key):
			var hz: float = clampf((300.0 - s.y) / 90.0, 0.0, 1.0)
			var mod: Color = Color(1, 1, 1).lerp(Color(0.55, 0.6, 0.85) if night else Color(0.95, 0.8, 0.75), hz * 0.45)
			if night:
				mod = mod.darkened(0.35)
			var h: float = Art.tex[key].get_size().y * float(Art.tex_scale.get(key, 1.0)) * s.z
			Art.draw_sprite(ci, key, Vector2(s.x, s.y - h * 0.42), false, s.x > 320.0, mod, s.z)
	# the core crystal on its plinth, with a soft pulse of light
	var pulse: float = 0.5 + 0.5 * sin(t * 2.0)
	var glow: Color = Color("6fe3ff")
	for r in [14.0, 9.0, 5.0]:
		ci.draw_circle(BG_CORE + Vector2(0, -8), r + pulse, Color(glow, (0.10 if not night else 0.16) * (16.0 - r) / 11.0))
	if Art.tex.has("core"):
		Art.draw_sprite(ci, "core", BG_CORE + Vector2(0, -8 + round(sin(t * 1.5))), false, false, Color.WHITE, 0.62)
	if night:
		# a thin beam into the sky and glowing lamps
		ci.draw_rect(Rect2(BG_CORE.x - 1, 0, 2, BG_CORE.y - 14), Color(glow, 0.10 + 0.05 * pulse))
		for lp: Vector2 in BG_LAMPS:
			ci.draw_circle(lp, 3.0, Color(glow, 0.18))
			ci.draw_rect(Rect2(lp, Vector2(1, 1)), Color("e0fbff"))
	if shade > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(pal()["shade"], shade))
