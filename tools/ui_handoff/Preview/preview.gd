extends Node2D
## chud-run UI-Kit preview (jan 2026-12-15). Shows a UI pack (packs/<name>/manifest.json + PNGs) in mock-ups of the
## Last Stand shop and in-wave HUD, a kit sheet with every piece at real use sizes, and the transition masks.
## The PNGs are read straight from disk (no Godot import needed), drawn exactly like the game draws them:
## 9-slices = StyleBoxTexture with TILE_FIT, 3-slices = end caps + repeated middle, 1 art px = 1 screen px of 640x360.
##
## Keys:  1-4 / Left-Right  screen (Shop, HUD, Kit, Transitions)   P  next pack   V  next variant set
##        Space  play the transition (shop <-> HUD)   M  next wipe mask   S  save a picture of this screen
## Mouse: hover cards and buttons to see their hot state.
## Command line:  godot --path Preview -- --pack=example_vault --variant=ember --screen=2
##                godot --path Preview -- --shots   (every screen of the pack to packs/<pack>/_check/godot_*.png, then quit)

const W: int = 640
const H: int = 360
const SCREENS: Array[String] = ["Shop", "HUD", "Kit", "Transitions"]
const T_TXT: Color = Color("f0dcc8")
const T_DIM: Color = Color("a89488")
const T_GOLD: Color = Color("ffd66a")
const T_ICE: Color = Color("8fe4ff")

var kit_dir: String = ""
var slots: Dictionary = {}            # slot -> spec (slots.json)
var packs: Array[String] = []
var pack_i: int = 0
var pack_name: String = ""
var assets: Dictionary = {}           # slot -> Array[Dictionary] {entry, tex, img}
var variants: Array[String] = [""]
var variant_i: int = 0
var ref_cache: Dictionary = {}
var boxes: Dictionary = {}
var font: Font
var screen: int = 0
var t: float = 0.0
var mouse: Vector2 = Vector2(-99, -99)
var notes: Array[String] = []

# transition
var wipe: ColorRect
var wipe_mat: ShaderMaterial
var wipe_t: float = -1.0
var wipe_dur: float = 0.42
var wipe_to: int = 0
var mask_i: int = 0
var shots_dir: String = ""
var shot_mode: bool = false


func _ready() -> void:
	kit_dir = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var f: FontFile = FontFile.new()
	if f.load_dynamic_font("res://fonts/Jersey20-Regular.ttf") == OK:
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font = f
	else:
		font = ThemeDB.fallback_font
	_load_slots()
	_find_packs()
	var want: String = ""
	var want_var: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pack="):
			want = a.substr(7)
		elif a.begins_with("--variant="):
			want_var = a.substr(10)
		elif a.begins_with("--screen="):
			screen = clampi(int(a.substr(9)), 0, SCREENS.size() - 1)
		elif a == "--shots":
			shot_mode = true
	if want != "":
		var i: int = -1
		var wn: String = want.trim_suffix("/").trim_suffix("\\").get_file()
		for k in packs.size():
			if packs[k].get_file() == wn:
				i = k
		if i < 0 and DirAccess.dir_exists_absolute(want):
			packs.append(want)
			i = packs.size() - 1
		if i < 0 and DirAccess.dir_exists_absolute(kit_dir.path_join("packs").path_join(want)):
			packs.append(kit_dir.path_join("packs").path_join(want))
			i = packs.size() - 1
		pack_i = maxi(0, i)
	_load_pack()
	if want_var != "" and variants.has(want_var):
		variant_i = variants.find(want_var)
	# transition overlay
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	wipe = ColorRect.new()
	wipe.size = Vector2(W, H)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wipe_mat = ShaderMaterial.new()
	wipe_mat.shader = load("res://wipe.gdshader") as Shader
	wipe.material = wipe_mat
	wipe.visible = false
	layer.add_child(wipe)
	if shot_mode:
		_take_shots.call_deferred()


# ================================================================ data
func _load_slots() -> void:
	var p: String = kit_dir.path_join("slots.json")
	var txt: String = FileAccess.get_file_as_string(p)
	var d: Variant = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		notes.append("slots.json not found at " + p)
		return
	for s: Dictionary in (d as Dictionary).get("slots", []):
		slots[String(s["slot"])] = s


func _find_packs() -> void:
	packs.clear()
	var root: String = kit_dir.path_join("packs")
	var da: DirAccess = DirAccess.open(root)
	if da == null:
		return
	var names: Array[String] = []
	for n: String in da.get_directories():
		if FileAccess.file_exists(root.path_join(n).path_join("manifest.json")):
			names.append(n)
	names.sort()
	# newest delivery first, the example last
	names.sort_custom(func(a: String, b: String) -> bool:
		return _mtime(root.path_join(a)) > _mtime(root.path_join(b)))
	for n: String in names:
		packs.append(root.path_join(n))


func _mtime(dir: String) -> int:
	return FileAccess.get_modified_time(dir.path_join("manifest.json"))


func _load_pack() -> void:
	assets.clear()
	boxes.clear()
	variants = [""]
	variant_i = 0
	notes.clear()
	if packs.is_empty():
		pack_name = "(no pack: showing the game's current art)"
		return
	var dir: String = packs[pack_i]
	pack_name = dir.get_file()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("manifest.json")))
	if typeof(d) != TYPE_DICTIONARY:
		notes.append("manifest.json of %s is not valid JSON: run check_pack.py" % pack_name)
		return
	for e: Dictionary in (d as Dictionary).get("assets", []):
		var slot: String = String(e.get("slot", ""))
		var file: String = String(e.get("file", ""))
		if slot == "" or file == "":
			continue
		var img: Image = Image.load_from_file(dir.path_join(file))
		if img == null or img.is_empty():
			notes.append("cannot load " + file)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var v: String = String(e.get("variant", ""))
		if v != "" and not variants.has(v):
			variants.append(v)
		if not assets.has(slot):
			assets[slot] = []
		(assets[slot] as Array).append({"entry": e, "tex": ImageTexture.create_from_image(img), "img": img})


func _spec(slot: String) -> Dictionary:
	return slots.get(slot, {})


## The piece for a slot: the chosen variant, else the pack's first, else the game's current art (reference/), else null.
func piece(slot: String) -> Dictionary:
	if assets.has(slot):
		var lst: Array = assets[slot]
		var want: String = variants[variant_i]
		for p: Dictionary in lst:
			if String((p["entry"] as Dictionary).get("variant", "")) == want:
				return p
		return lst[0]
	if ref_cache.has(slot):
		return ref_cache[slot]
	var sp: Dictionary = _spec(slot)
	var out: Dictionary = {}
	if sp.has("files"):
		var frames: Array[Image] = []
		for i in int(sp.get("frames", 1)):
			var im: Image = Image.load_from_file(kit_dir.path_join("reference/vault").path_join((String(sp["files"]) % i) + ".png"))
			if im != null and not im.is_empty():
				im.convert(Image.FORMAT_RGBA8)
				frames.append(im)
		if not frames.is_empty():
			var fw: int = frames[0].get_width()
			var st: Image = Image.create_empty(fw * frames.size(), frames[0].get_height(), false, Image.FORMAT_RGBA8)
			for i in frames.size():
				st.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frames[i].get_size()), Vector2i(i * fw, 0))
			out = {"entry": {"slot": slot, "frames": frames.size()}, "tex": ImageTexture.create_from_image(st), "img": st, "ref": true}
	elif sp.has("ref"):
		var im2: Image = Image.load_from_file(kit_dir.path_join(String(sp["ref"])))
		if im2 != null and not im2.is_empty():
			im2.convert(Image.FORMAT_RGBA8)
			out = {"entry": {"slot": slot}, "tex": ImageTexture.create_from_image(im2), "img": im2, "ref": true}
	ref_cache[slot] = out
	return out


func _num(e: Dictionary, sp: Dictionary, key: String, def: Variant) -> Variant:
	return e.get(key, sp.get(key, def))


# ================================================================ drawing pieces (same rules as the game)
func nine(slot: String, r: Rect2, mod: Color = Color.WHITE) -> bool:
	var p: Dictionary = piece(slot)
	if p.is_empty():
		return false
	var e: Dictionary = p["entry"]
	var key: String = "%s|%s" % [slot, str(e.get("variant", ""))] + ("|ref" if p.has("ref") else "")
	if not boxes.has(key):
		var m: Array = _num(e, _spec(slot), "margins", [4, 4, 4, 4])
		var sb: StyleBoxTexture = StyleBoxTexture.new()
		sb.texture = p["tex"]
		sb.texture_margin_left = float(m[0])
		sb.texture_margin_top = float(m[1])
		sb.texture_margin_right = float(m[2])
		sb.texture_margin_bottom = float(m[3])
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		boxes[key] = sb
	var box: StyleBoxTexture = boxes[key]
	box.modulate_color = mod
	draw_style_box(box, Rect2(r.position.round(), r.size.round()))
	return true


func icon(slot: String, c: Vector2, s: float = 1.0, mod: Color = Color.WHITE, frame: int = -1) -> Vector2:
	var p: Dictionary = piece(slot)
	if p.is_empty():
		return Vector2.ZERO
	var tex: Texture2D = p["tex"]
	var n: int = int(_num(p["entry"], _spec(slot), "frames", 1))
	var fw: float = tex.get_width() / float(maxi(1, n))
	var src: Rect2 = Rect2(fw * (maxi(frame, 0) % maxi(1, n)), 0, fw, tex.get_height())
	var sz: Vector2 = src.size * s
	draw_texture_rect_region(tex, Rect2((c - sz * 0.5).round(), sz), src, mod)
	return sz


func three_h(slot: String, c: Vector2, w: float) -> bool:
	var p: Dictionary = piece(slot)
	if p.is_empty():
		return false
	var tex: Texture2D = p["tex"]
	var cap: float = float(_num(p["entry"], _spec(slot), "cap", 4))
	var h: float = tex.get_height()
	var x0: float = round(c.x - w / 2.0)
	var y0: float = round(c.y - h / 2.0)
	draw_texture_rect_region(tex, Rect2(x0, y0, cap, h), Rect2(0, 0, cap, h))
	draw_texture_rect_region(tex, Rect2(x0 + w - cap, y0, cap, h), Rect2(tex.get_width() - cap, 0, cap, h))
	var mid: float = tex.get_width() - 2.0 * cap
	var x: float = x0 + cap
	while mid > 0.0 and x < x0 + w - cap:
		var seg: float = minf(mid, x0 + w - cap - x)
		draw_texture_rect_region(tex, Rect2(x, y0, seg, h), Rect2(cap, 0, seg, h))
		x += seg
	return true


func tile(slot: String, r: Rect2, mod: Color = Color.WHITE) -> bool:
	var p: Dictionary = piece(slot)
	if p.is_empty():
		return false
	var tex: Texture2D = p["tex"]
	var tw: float = tex.get_width()
	var th: float = tex.get_height()
	var y: float = r.position.y
	while y < r.end.y:
		var x: float = r.position.x
		var hh: float = minf(th, r.end.y - y)
		while x < r.end.x:
			var ww: float = minf(tw, r.end.x - x)
			draw_texture_rect_region(tex, Rect2(x, y, ww, hh), Rect2(0, 0, ww, hh), mod)
			x += tw
		y += th
	return true


func text(p: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var asc: float = font.get_ascent(size)
	draw_string(font, p + Vector2(1, 1 + asc * 0.5), s, align, width, size, Color(0, 0, 0, 0.7 * col.a))
	draw_string(font, p + Vector2(0, asc * 0.5), s, align, width, size, col)


func hot(r: Rect2) -> bool:
	return r.has_point(mouse)


# ================================================================ loop + input
func _process(dt: float) -> void:
	t += dt
	mouse = get_global_mouse_position()
	if wipe_t >= 0.0:
		wipe_t += dt
		var k: float = wipe_t / wipe_dur
		if k >= 1.0 and screen != wipe_to:
			screen = wipe_to
		var cover: float = k if k < 1.0 else 2.0 - k
		wipe_mat.set_shader_parameter("cover", clampf(cover, 0.0, 1.0))
		if k >= 2.0:
			wipe_t = -1.0
			wipe.visible = false
	queue_redraw()


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var k: Key = (ev as InputEventKey).keycode
	match k:
		KEY_1, KEY_2, KEY_3, KEY_4:
			screen = int(k - KEY_1)
		KEY_RIGHT:
			screen = (screen + 1) % SCREENS.size()
		KEY_LEFT:
			screen = (screen + SCREENS.size() - 1) % SCREENS.size()
		KEY_P:
			if not packs.is_empty():
				pack_i = (pack_i + 1) % packs.size()
				ref_cache.clear()
				_load_pack()
		KEY_V:
			variant_i = (variant_i + 1) % variants.size()
		KEY_M:
			mask_i += 1
		KEY_SPACE:
			start_wipe(1 if screen != 1 else 0)
		KEY_S:
			_save_shot(SCREENS[screen].to_lower())


func masks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if assets.has("wipe_mask"):
		for p: Dictionary in assets["wipe_mask"]:
			out.append(p)
	if out.is_empty():
		out.append({"entry": {"slot": "wipe_mask", "variant": "built-in diagonal"}, "tex": _builtin_mask()})
	return out


var _bmask: Texture2D = null


func _builtin_mask() -> Texture2D:
	if _bmask == null:
		var im: Image = Image.create_empty(160, 90, false, Image.FORMAT_RGBA8)
		for y in 90:
			for x in 160:
				var v: float = clampf((x + y * 0.8) / (160.0 + 72.0) + ((x * 7 + y * 13) % 5) * 0.012, 0.0, 1.0)
				im.set_pixel(x, y, Color(v, v, v))
		_bmask = ImageTexture.create_from_image(im)
	return _bmask


func start_wipe(to: int) -> void:
	var ms: Array[Dictionary] = masks()
	var m: Dictionary = ms[mask_i % ms.size()]
	wipe_mat.set_shader_parameter("mask", m["tex"])
	var fill: Dictionary = piece("wipe_tile")
	wipe_mat.set_shader_parameter("has_fill", not fill.is_empty())
	if not fill.is_empty():
		var ft: Texture2D = fill["tex"]
		wipe_mat.set_shader_parameter("fill_tex", ft)
		wipe_mat.set_shader_parameter("fill_scale", Vector2(W / float(ft.get_width()), H / float(ft.get_height())))
	var edge: Dictionary = piece("wipe_edge")
	wipe_mat.set_shader_parameter("has_edge", not edge.is_empty())
	if not edge.is_empty():
		wipe_mat.set_shader_parameter("edge_ramp", edge["tex"])
	wipe_mat.set_shader_parameter("cover", 0.0)
	wipe.visible = true
	wipe_t = 0.0
	wipe_to = to


# ================================================================ screens
func _draw() -> void:
	match screen:
		0:
			draw_shop()
		1:
			draw_hud()
		2:
			draw_kit()
		3:
			draw_transitions()
	# status line
	var v: String = variants[variant_i] if variants[variant_i] != "" else "default"
	var s: String = "%s  |  pack: %s  |  variant: %s  |  1-4 screen  P pack  V variant  Space wipe  M mask  S save" % [SCREENS[screen], pack_name, v]
	draw_rect(Rect2(0, H - 9, W, 9), Color(0, 0, 0, 0.75))
	draw_string(font, Vector2(3, H - 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.8))
	var y: float = H - 18
	for n: String in notes:
		draw_string(font, Vector2(3, y), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("ff7a6a"))
		y -= 9


func draw_shop() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("141012"))
	tile("bg_plate", Rect2(0, 0, W, H))
	# runes on the wall
	for k in 6:
		var a: float = 0.35 + 0.35 * sin(t * 1.3 + k * 1.7)
		icon("rune", Vector2(150 + k * 70, 191), 1.0, Color(1, 1, 1, a), k)
	var ch: Dictionary = piece("chain_v")
	if not ch.is_empty():
		var cw: float = (ch["tex"] as Texture2D).get_width()
		tile("chain_v", Rect2(4, 0, cw, H))
		tile("chain_v", Rect2(W - 4 - cw, 0, cw, H))
	three_h("plaque", Vector2(320, 18), 220)
	text(Vector2(320 - 110, 18), "THE IRON VAULT", 12, T_TXT, HORIZONTAL_ALIGNMENT_CENTER, 220)
	var fr: int = int(t * 8.0)
	icon("brazier", Vector2(190, 18), 1.0, Color.WHITE, fr)
	icon("brazier", Vector2(450, 18), 1.0, Color.WHITE, fr + 2)
	icon("xp", Vector2(20, 12))
	text(Vector2(28, 12), "LEVEL 5", 10, T_GOLD)
	icon("skull", Vector2(530, 24))
	icon("coin", Vector2(560, 12))
	text(Vector2(568, 12), "222", 10, T_GOLD)
	var towers: Array[String] = ["Mortar", "Bell", "Ballista"]
	var augs: Array[String] = ["Chalk Wake", "Focus Lens", "Scavenger"]
	var sets: Array[String] = ["set_wake", "set_lens", "set_hoard"]
	var gems: Array[String] = ["gem_standard", "gem_rare", "gem_mythic"]
	for i in 3:
		var y: float = 56 + i * 46
		var rl: Rect2 = Rect2(16, y, 297, 40)
		nine("card_hot" if hot(rl) else "card", rl)
		text(Vector2(70, y + 10), towers[i], 10, T_TXT)
		for k in 3:
			icon("pip_on" if k <= i else "pip_off", Vector2(132 + k * 6, y + 10))
		nine("slot", Rect2(250, y + 10, 52, 20))
		icon("coin", Vector2(262, y + 20))
		text(Vector2(270, y + 20), "60", 9, T_GOLD)
		var rr: Rect2 = Rect2(328, y, 297, 40)
		nine("card_hot" if hot(rr) else "card", rr)
		icon(sets[i], Vector2(350, y + 20))
		text(Vector2(366, y + 10), augs[i], 10, T_ICE)
		icon(gems[i], Vector2(366 + font.get_string_size(augs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8, y + 10))
		text(Vector2(366, y + 26), "A fast sweep through a foe chips it.", 7, T_DIM)
		nine("slot", Rect2(562, y + 10, 52, 20))
		icon("coin", Vector2(574, y + 20))
		text(Vector2(582, y + 20), "60", 9, T_GOLD)
	var btns: Array = [[Rect2(16, 199, 145, 20), "button", "dice", "Reroll"], [Rect2(172, 199, 148, 20), "button", "lock_open", "Freeze"], [Rect2(476, 199, 148, 20), "button_red", "fight", "To the field"]]
	for b: Array in btns:
		var r: Rect2 = b[0]
		nine("button_hot" if hot(r) and b[1] == "button" else String(b[1]), r)
		icon(String(b[2]), r.position + Vector2(12, 10))
		text(r.position + Vector2(26, 10), String(b[3]), 9, T_TXT)
	var lens: Array[String] = ["sword", "ring", "hourglass", "crit", "hammer"]
	var names: Array[String] = ["Damage", "Radius", "Tick rate", "Crit", "Mend"]
	for k in 5:
		var r2: Rect2 = Rect2(66 + k * 110, 229, 102, 32)
		nine("button_hot" if hot(r2) else "panel", r2)
		icon(lens[k], r2.position + Vector2(12, 10))
		text(r2.position + Vector2(24, 10), names[k], 8, T_TXT)
		text(r2.position + Vector2(6, 24), "12", 7, T_ICE)
	nine("panel", Rect2(16, 271, 608, 80))
	text(Vector2(22, 277), "BENCH", 8, T_TXT)
	for k in 10:
		var r3: Rect2 = Rect2(24 + k * 59, 285, 55, 60)
		nine("card_hot" if hot(r3) else "slot", r3)


func draw_hud() -> void:
	var bg: Dictionary = piece("_hud_bg")
	if bg.is_empty():
		var im: Image = Image.load_from_file(kit_dir.path_join("reference/shots/wave_30.png"))
		if im != null and not im.is_empty():
			im.resize(W, H, Image.INTERPOLATE_NEAREST)
			bg = {"tex": ImageTexture.create_from_image(im)}
			ref_cache["_hud_bg"] = bg
	if bg.is_empty():
		draw_rect(Rect2(0, 0, W, H), Color("1e2418"))
	else:
		draw_texture(bg["tex"], Vector2.ZERO)
	var any_new: bool = false
	for s: String in ["hud_topbar", "hud_bottombar", "hud_chip", "hud_tower_card", "bar_frame"]:
		any_new = any_new or assets.has(s)
	if not any_new:
		text(Vector2(320, 180), "This pack has no HUD pieces yet (hud_topbar, hud_bottombar, hud_chip, hud_tower_card, bar_frame ...)", 9, T_TXT, HORIZONTAL_ALIGNMENT_CENTER, -1)
		text(Vector2(140, 192), "The background is a real game picture: the HUD you see is the current one.", 8, T_DIM)
		return
	nine("hud_topbar", Rect2(0, 0, W, 22))
	nine("hud_bottombar", Rect2(0, 340, W, 20))
	text(Vector2(6, 11), "CH 1/3  2:59", 10, T_TXT)
	icon("keep_icon", Vector2(88, 11))
	nine("bar_frame", Rect2(96, 6, 84, 10))
	tile("bar_fill_keep", Rect2(98, 8, 80 * (0.6 + 0.4 * sin(t * 0.7) ** 2), 6))
	nine("bar_frame", Rect2(12, 26, 184, 6))
	tile("bar_fill_xp", Rect2(14, 28, 180 * fmod(t * 0.1, 1.0), 2))
	tile("bar_fill_chapter", Rect2(0, 23, W * fmod(t * 0.03, 1.0), 3))
	icon("boss_mark", Vector2(480, 28))
	for c: Array in [[184.0, 84.0, "LENS 24 r21 4.0/s"], [402.0, 46.0, "Lens 1"], [452.0, 46.0, "Wake 2"]]:
		nine("hud_chip", Rect2(float(c[0]), 5, float(c[1]), 13))
		text(Vector2(float(c[0]) + 4, 11), String(c[2]), 8, T_TXT)
	icon("coin", Vector2(314, 11))
	text(Vector2(322, 11), "76", 10, T_GOLD)
	icon("speed_button", Vector2(614, 11), 1.0, Color.WHITE, int(t / 2.0) % 3)
	var tint: Array[Color] = [Color("8fe4ff"), Color("8cf06b"), Color("ffc060"), Color("8fe4ff"), Color("b49aff"), Color("ffc060")]
	for k in 6:
		var r: Rect2 = Rect2(6 + k * 67, 342, 64, 17)
		nine("hud_tower_card", r, tint[k] if not hot(r) else Color.WHITE)
		var a: float = fmod(t * 0.4 + k * 0.17, 1.0)
		draw_arc(r.position + Vector2(14, 8.5), 4.0, -PI / 2, -PI / 2 + TAU * a, 16, Color(1, 1, 1, 0.8), 2.0)
		text(r.position + Vector2(24, 8), str(5 + k * 3), 8, T_TXT)
	text(Vector2(560, 350), "foes 8", 9, T_TXT)
	if hot(Rect2(0, 340, 402, 20)) or true:
		nine("tooltip", Rect2(360, 196, 160, 56))
		text(Vector2(368, 206), "Ballista  L2", 9, T_TXT)
		text(Vector2(368, 220), "Fires bolts at the first foe.", 7, T_DIM)
		text(Vector2(368, 232), "Special: Pierce volley", 7, T_GOLD)
	# a dialog with banner, divider and menu buttons (pause menu)
	nine("dialog", Rect2(40, 60, 170, 170))
	three_h("banner", Vector2(125, 62), 140)
	text(Vector2(55, 62), "PAUSED", 10, T_TXT, HORIZONTAL_ALIGNMENT_CENTER, 140)
	var states: Array[String] = ["menu_button", "menu_button_hot", "menu_button_down", "menu_button_off"]
	var labels: Array[String] = ["Resume", "Settings", "Save and quit", "Restart run"]
	for k in 4:
		var r4: Rect2 = Rect2(56, 84 + k * 24, 138, 18)
		var st: String = states[k]
		if k == 0:
			st = "menu_button_hot" if hot(r4) else "menu_button"
		nine(st, r4)
		text(r4.position + Vector2(0, 9), labels[k], 9, T_TXT if k < 3 else T_DIM, HORIZONTAL_ALIGNMENT_CENTER, 138)
	three_h("divider", Vector2(125, 186), 120)
	nine("keycap", Rect2(70, 198, 24, 12))
	text(Vector2(70, 204), "Esc", 7, T_TXT, HORIZONTAL_ALIGNMENT_CENTER, 24)
	text(Vector2(100, 204), "back", 8, T_DIM)
	var cur: Dictionary = piece("cursor")
	if not cur.is_empty():
		draw_texture(cur["tex"], mouse.round())


func draw_kit() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("231b1d"))
	text(Vector2(6, 6), "Every piece of the pack (pack + variant chosen); live pieces missing from the pack show the game's art, marked *", 8, T_DIM)
	var x: float = 6.0
	var y: float = 18.0
	var rowh: float = 0.0
	var order: Array[String] = []
	for s: String in slots.keys():
		order.append(s)
	for s: String in assets.keys():
		if not order.has(s):
			order.append(s)
	for slot: String in order:
		var p: Dictionary = piece(slot)
		if p.is_empty():
			continue
		var sp: Dictionary = _spec(slot)
		var e: Dictionary = p["entry"]
		var kind: String = String(e.get("kind", sp.get("kind", "icon")))
		var tex: Texture2D = p["tex"]
		var cell: Vector2
		match kind:
			"nine":
				cell = Vector2(96, 34)
			"three_h":
				cell = Vector2(130, tex.get_height() + 12)
			"tile":
				cell = Vector2(96, minf(40, maxf(tex.get_height(), 8)) + 12)
			"mask":
				cell = Vector2(84, 48 + 12)
			_:
				var n: int = int(_num(e, sp, "frames", 1))
				cell = Vector2(maxf(tex.get_width() / float(n) * 2.0, 56), tex.get_height() * 2.0 + 12)
		if x + cell.x > W - 4:
			x = 6.0
			y += rowh + 4
			rowh = 0.0
		if y + cell.y > H - 10:
			break
		var lbl: String = slot + ("*" if p.has("ref") else "")
		draw_string(font, Vector2(x, y + 7), lbl, HORIZONTAL_ALIGNMENT_LEFT, cell.x, 7, T_DIM if p.has("ref") else T_TXT)
		var o: Vector2 = Vector2(x, y + 10)
		match kind:
			"nine":
				nine(slot, Rect2(o, Vector2(28, 22)))
				nine(slot, Rect2(o + Vector2(32, 0), Vector2(62, 22)))
			"three_h":
				three_h(slot, o + Vector2(cell.x / 2.0, tex.get_height() / 2.0), cell.x - 4)
			"tile":
				tile(slot, Rect2(o, Vector2(cell.x - 4, cell.y - 12)))
			"mask":
				draw_texture_rect(tex, Rect2(o, Vector2(80, 45)), false)
			"strip":
				icon(slot, o + Vector2(tex.get_width() / float(int(_num(e, sp, "frames", 1))), tex.get_height()), 2.0, Color.WHITE, int(t * 6.0))
			_:
				icon(slot, o + tex.get_size(), 2.0)
		x += cell.x + 6
		rowh = maxf(rowh, cell.y)


func draw_transitions() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("231b1d"))
	text(Vector2(8, 10), "Transition masks. Space plays the selected one between the shop and the HUD; M picks the next.", 9, T_TXT)
	var ms: Array[Dictionary] = masks()
	for i in ms.size():
		var r: Rect2 = Rect2(8 + (i % 3) * 210, 26 + (i / 3) * 130, 200, 112)
		var m: Dictionary = ms[i]
		draw_texture_rect(m["tex"], r, false)
		if i == mask_i % ms.size():
			draw_rect(r.grow(2), T_GOLD, false, 2.0)
		var e: Dictionary = m["entry"]
		text(r.position + Vector2(0, r.size.y + 6), String(e.get("variant", "")) if String(e.get("variant", "")) != "" else "(default)", 8, T_DIM)


# ================================================================ pictures
func _save_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var dir: String = (packs[pack_i] if not packs.is_empty() else kit_dir).path_join("_check")
	DirAccess.make_dir_recursive_absolute(dir)
	var p: String = dir.path_join("godot_%s%s.png" % [name, ("_" + variants[variant_i]) if variants[variant_i] != "" else ""])
	img.save_png(p)
	print("saved ", p)


func _take_shots() -> void:
	for v in variants.size():
		variant_i = v
		for s in SCREENS.size():
			screen = s
			for i in 4:
				await get_tree().process_frame
			await _save_shot(SCREENS[s].to_lower())
	# a frame in the middle of the transition
	screen = 0
	variant_i = 0
	start_wipe(1)
	while wipe_t >= 0.0 and wipe_t < wipe_dur * 0.6:
		await get_tree().process_frame
	await _save_shot("wipe_mid")
	get_tree().quit()
