extends Node
## Original pixel art. World actors (towers, core, runner, enemies) use the "Warm & Soft"
## PNG sprites in res://art/sprites/ (24 px towers, 16 px runner and small foes).
## HUD icons (hearts) are text grids baked into textures at startup.
## Each sprite also gets a pure-white silhouette used for hit flashes.

const PALETTE := {
	"o": Color("1a1424"),  # outline
	"w": Color("f4f4f0"),  # white
	"k": Color("3a3448"),  # dark grey
	"g": Color("8a8a98"),  # grey
	"l": Color("c8c8d4"),  # light grey
	"c": Color("3ec1d3"),  # player teal
	"C": Color("1f7a8c"),  # player teal dark
	"s": Color("f2c99b"),  # skin
	"y": Color("ffd84a"),  # scarf / gold
	"Y": Color("b8901e"),  # dark gold
	"r": Color("d9534f"),  # red
	"R": Color("8c2a33"),  # dark red
	"n": Color("f08a3c"),  # orange
	"N": Color("a8501e"),  # dark orange
	"p": Color("8f6ad1"),  # purple
	"P": Color("4e3a80"),  # dark purple
	"v": Color("6fd36b"),  # hunter green
	"V": Color("2f7a3a"),  # hunter dark green
	"b": Color("c08a52"),  # wood
	"B": Color("6e4a2a"),  # dark wood
	"u": Color("5ad2ff"),  # electric blue
	"U": Color("2060a0"),  # dark blue
	"e": Color("ff3355"),  # eye red
	"m": Color("9ff0ff"),  # crystal light
	"M": Color("3aa0d0"),  # crystal mid
}

const SPRITES := {
	"player": [
		"...ooo...",
		"..osssso.",
		"..oswsw o",
		"..osssso.",
		".ooyyyyoo",
		"oyycccyyo",
		"o.occcco.",
		"..oCCCo..",
		"..oCoCo..",
		"..oo.oo..",
	],
	"grunt": [
		"..oooo...",
		".orrrro..",
		"orreerro.",
		"orrrrrro.",
		"oRrrrrRo.",
		".oRooRo..",
		".o.o.o.o.",
	],
	"swarm": [
		".ooo.",
		"onnno",
		"oneno",
		"oNnNo",
		"o.o.o",
	],
	"heavy": [
		"...oooooooo...",
		"..oppppppppo..",
		".opPPppppPPpo.",
		"opppppppppppo.",
		"oppeepppeeppo.",
		"opppppppppppo.",
		"oPpllllllllPpo",
		"oPplkkkkkklPpo",
		"oPpllllllllPpo",
		".oPPPPPPPPPPo.",
		".ooPo....oPoo.",
		"..ooo....ooo..",
	],
	"hunter": [
		"o.......o",
		"ovo...ovo",
		"ovvoooovo",
		"ovvvvvvvo",
		"ovevvvevo",
		"oVvvvvvVo",
		".oVwVwVo.",
		"..oVVVo..",
		".ovo.ovo.",
		".oo...oo.",
	],
	"ballista": [
		"......oo......",
		".....obbo.....",
		"oooooobbooooo.",
		"olllobbbbolllo",
		"o...obwwbo...o",
		".o..obbbbo..o.",
		"..o.obbbbo.o..",
		"...oobbbboo...",
		"....oBBBBo....",
		"...okkkkkko...",
		"..okggggggko..",
		"..okggggggko..",
		"..oookkkkooo..",
		"...oooooooo...",
	],
	"bell": [
		".....oooo.....",
		"....oYyyYo....",
		"....oyyyyo....",
		"...oyyyyyyo...",
		"...oyywyyyo...",
		"..oyyywyyyyo..",
		"..oyyyyyyyyo..",
		".oyyyyyyyyyyo.",
		".oYYYYYYYYYYo.",
		"..oooooooooo..",
		".....oyyo.....",
		"...okkkkkko...",
		"..okggggggko..",
		"..oookkkkooo..",
	],
	"mortar": [
		"..............",
		"....oooooo....",
		"...okkkkkko...",
		"...oRrrrrRo...",
		"...okrrrrko...",
		"...okrrrrko...",
		"..ookrrrrkoo..",
		".okkkrrrrkkko.",
		".okggggggggko.",
		".okglllllgggo.",
		".okggggggggko.",
		"..okkkkkkkko..",
		"..oookkkkooo..",
		"...oooooooo...",
	],
	"coil": [
		".....oooo.....",
		"....ouwwuo....",
		"....ouuuuo....",
		".....oUUo.....",
		"....okuuko....",
		"....oUUUUo....",
		"....okuuko....",
		"....oUUUUo....",
		"....okuuko....",
		"....oUUUUo....",
		"...okkkkkko...",
		"..okggggggko..",
		"..okggggggko..",
		"..oookkkkooo..",
	],
	"core": [
		"........oo........",
		".......omMo.......",
		"......ommMMo......",
		".....ommmMMMo.....",
		"....ommmwMMMMo....",
		"...ommmwmMMMMUo...",
		"..ommmmmmMMMMUUo..",
		".ommmmmmmMMMMUUUo.",
		"ommmmmmmmMMMMUUUUo",
		".oMMMMMMMUUUUUUUo.",
		"..oMMMMMMUUUUUUo..",
		"...oMMMMMUUUUUo...",
		"....oMMMMUUUUo....",
		".....oMMMUUUo.....",
		"......oMMUUo......",
		".......oMUo.......",
		"........oo........",
	],
	"heart": [
		".oo.oo.",
		"orrorro",
		"orrrrro",
		".orrro.",
		"..oro..",
		"...o...",
	],
	"heart_empty": [
		".oo.oo.",
		"okkokko",
		"okkkkko",
		".okkko.",
		"..oko..",
		"...o...",
	],
}

const PNG_SPRITES: Array[String] = ["ballista", "bell", "mortar", "coil", "cds", "core", "player", "grunt", "hunter", "heavy", "darter", "harrier", "mender", "breaker",
	"broodsack", "mite", "sapper", "glimmer", "keg", "kestrel", "lamplighter", "warden"]
## Upgrade-stage looks: <tower>_<path>_<stage>, stage 1 = tiers 1-2, stage 2 = tier 3 (28 px canvas).
const TOWER_KINDS: Array[String] = ["ballista", "bell", "mortar", "coil", "cds"]
## Frame animations (alpha 0.6): <key>@<frame>.png, 4 frames each (player_dash has 2).
const ANIMATED: Dictionary = {"player": 4, "player_dash": 2, "grunt": 4, "hunter": 4, "heavy": 4,
	"breaker": 4, "mender": 4, "darter": 4, "harrier": 4,
	"broodsack": 4, "mite": 4, "sapper": 4, "glimmer": 4,
	"kestrel": 4, "kestrel_dash": 2, "lamplighter": 4, "warden": 4, "warden_dash": 2,
	"cds": 4, "cds_0_1": 4, "cds_0_2": 4, "cds_1_1": 4, "cds_1_2": 4}   # 0.17 C.D.S. dispense

var combat_shapes := CombatShapes.new()
var tex := {}
var flash := {}
## 0.8 HD art: PNG sprites are drawn at 32 px per 24 world units, so one texel = 0.75 world units.
## Text-grid sprites (hearts) stay at 1. Callers keep passing their old scale; size is multiplied here.
const HD_TEXEL := 0.75
var tex_scale := {}
var src_img := {}   # 0.16: source Images of the PNG sprites (textures cannot be read back headless)


func _ready() -> void:
	combat_shapes.bake()
	for key in SPRITES.keys():
		var rows: Array = SPRITES[key]
		var w := 0
		for r in rows:
			w = maxi(w, (r as String).length())
		var h := rows.size()
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var wimg := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		wimg.fill(Color(0, 0, 0, 0))
		for y in h:
			var row: String = rows[y]
			for x in row.length():
				var ch := row[x]
				if PALETTE.has(ch):
					img.set_pixel(x, y, PALETTE[ch])
					wimg.set_pixel(x, y, Color(1, 1, 1, 1))
		tex[key] = ImageTexture.create_from_image(img)
		flash[key] = ImageTexture.create_from_image(wimg)
	# PNG sprites replace the text-grid versions of the same key.
	var keys: Array[String] = PNG_SPRITES.duplicate()
	for t: String in TOWER_KINDS:
		for p in 2:
			for st in [1, 2]:
				keys.append("%s_%d_%d" % [t, p, st])
	for a: String in ANIMATED.keys():
		for f in int(ANIMATED[a]):
			keys.append("%s@%d" % [a, f])
	for key: String in keys:
		# The PNGs are imported as plain Images (see the .import files) so this also works headless.
		var loaded: Image = load("res://art/sprites/%s.png" % key) as Image
		if loaded == null:
			push_warning("missing sprite " + key)
			continue
		var src: Image = loaded.duplicate() as Image
		src.convert(Image.FORMAT_RGBA8)
		var white: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
		white.fill(Color(0, 0, 0, 0))
		for y in src.get_height():
			for x in src.get_width():
				if src.get_pixel(x, y).a > 0.5:
					white.set_pixel(x, y, Color(1, 1, 1, 1))
		tex[key] = ImageTexture.create_from_image(src)
		src_img[key] = src
		flash[key] = ImageTexture.create_from_image(white)
		tex_scale[key] = HD_TEXEL
	_load_hd2()
	for key: String in HEAD_CUT:
		if hd2.has(key):
			continue
		var path: String = "res://art/tower_heads/%s.png" % key
		if ResourceLoader.exists(path):
			_head_atlases[key] = load(path) as Texture2D


# ================================================================ 0.24 style-B art (jan's pick "B Painted")
## Units, towers and the core are rendered from 3D models (tools/art_b/) into atlases in res://art/hd2/,
## laid out as Hd2Meta.META says. One texel = HD2_TEXEL world units (one screen pixel at 1708x960).
## Registered keys: units "<kind>><dir>@<f>" (dirs s, se, e, ne, n; west = mirrored), dash "<kind>_dash><dir>@<f>";
## the old keys stay valid ("<kind>", "<kind>@<f>" = the se view). Towers: "<look>#<row>_<col>" plus "<look>".
const HD2_TEXEL := 0.375
var hd2: Dictionary = {}          # key -> meta (Hd2Meta.META) for keys drawn from the new atlases
var hd2_white: Dictionary = {}    # atlas key -> white atlas texture


func _load_hd2() -> void:
	for key: String in Hd2Meta.META:
		var m: Dictionary = Hd2Meta.META[key]
		var img: Image = load("res://art/hd2/%s.png" % key) as Image
		var wimg: Image = load("res://art/hd2/%s_w.png" % key) as Image
		if img == null or wimg == null:
			push_warning("missing hd2 atlas " + key)
			continue
		var atlas: ImageTexture = ImageTexture.create_from_image(img)
		var white: ImageTexture = ImageTexture.create_from_image(wimg)
		hd2[key] = m
		var w: int = int(m["w"])
		var h: int = int(m["h"])
		var tx: float = float(m.get("texel", HD2_TEXEL))   # 0.41: the hi-bit Last Stand atlases are 0.75 world per texel
		var cell := func(r: int, c: int, name: String) -> void:
			_hd2_cell(name, atlas, white, Rect2i(c * w, r * h, w, h), img, tx)
		match String(m["kind"]):
			"unit":
				var dirs: Array = m["dirs"]
				var nf: int = int(m["frames"])
				var nd: int = int(m["dash"])
				for r in dirs.size():
					for f in nf:
						cell.call(r, f, "%s>%s@%d" % [key, dirs[r], f])
					for f in nd:
						cell.call(r, nf + f, "%s_dash>%s@%d" % [key, dirs[r], f])
					for f in int(m.get("atk", 0)):   # 0.41: attack frames after the walk (+ dash) columns
						cell.call(r, nf + nd + f, "%s_atk>%s@%d" % [key, dirs[r], f])
				var se: int = maxi(0, dirs.find("se"))
				cell.call(se, 0, key)
				for f in nf:
					cell.call(se, f, "%s@%d" % [key, f])
				if nd > 0:
					var dm: Dictionary = m.duplicate()
					dm["frames"] = nd
					hd2[key + "_dash"] = dm
					cell.call(se, nf, key + "_dash")
					for f in nd:
						cell.call(se, nf + f, "%s_dash@%d" % [key, f])
			"aim", "swing":
				for r in int(m["rows"]):
					for c in int(m["cols"]):
						cell.call(r, c, "%s#%d_%d" % [key, r, c])
				# the still look points down (aim) / hangs straight (swing)
				cell.call(0, int(m["cols"]) / 4 if m["kind"] == "aim" else int(m["cols"]) / 2, key)
			"frames":
				for c in int(m["cols"]):
					cell.call(0, c, "%s@%d" % [key, c])
				cell.call(0, 0, key)
			_:
				cell.call(0, 0, key)


func _hd2_cell(name: String, atlas: Texture2D, white: Texture2D, r: Rect2i, img: Image, texel: float = HD2_TEXEL) -> void:
	var a := AtlasTexture.new()
	a.atlas = atlas
	a.region = Rect2(r)
	a.filter_clip = true
	var wa := AtlasTexture.new()
	wa.atlas = white
	wa.region = Rect2(r)
	wa.filter_clip = true
	tex[name] = a
	flash[name] = wa
	tex_scale[name] = texel
	if name.begins_with("coil") and not name.contains("#"):
		src_img[name] = img.get_region(r)


## 0.24: the view of `kind` for a facing (screen direction): [dir, flip]. Walkers have s, se, e, ne, n
## (west mirrored); flyers have s, se, n. dir is "" for sprites without directions.
const DIR_YAW: Dictionary = {"s": 0.0, "sse": 22.5, "se": 45.0, "ese": 67.5, "e": 90.0, "ene": 112.5, "ne": 135.0, "nne": 157.5, "n": 180.0}


func facing_dir(kind: String, v: Vector2) -> Array:
	var m: Dictionary = hd2.get(kind, {})
	if not m.has("dirs"):
		return ["", v.x < -0.1]
	var dirs: Array = m["dirs"]
	if v.length_squared() < 0.0001:
		v = Vector2(1, 1)
	# 0.38: the view whose yaw is nearest (s = 0, e = 90, n = 180); runners have 9 views, foes 5, flyers 3
	var yaw: float = 90.0 + rad_to_deg(atan2(-v.y, absf(v.x)))   # screen y is down: up = 180
	var d: String = "se"
	var best: float = INF
	for dn in dirs:
		var gap: float = absf(float(DIR_YAW.get(String(dn), 45.0)) - yaw)
		if gap < best - 0.001:
			best = gap
			d = String(dn)
	return [d, v.x < 0.0]


## 0.24: animation frame `t` of `kind` seen from facing `v`: [key, flip]. Falls back to frame() for old sprites.
func dir_frame(kind: String, t: float, v: Vector2) -> Array:
	var fd: Array = facing_dir(kind, v)
	if String(fd[0]) == "":
		return [frame(kind, t), fd[1]]
	var m: Dictionary = hd2[kind]
	var n: int = int(m["frames"])
	t *= float(m.get("fps_k", 1.0))   # 0.41: 8-frame hi-bit walks play at the same stride speed as the old 4 frames
	return ["%s>%s@%d" % [kind, fd[0], posmod(int(floor(t)), n)], fd[1]]


## 0.41: the attack frame of `kind` at progress k (0..1) seen from facing `v`: [key, flip], or [] without attack frames.
func atk_frame(kind: String, k: float, v: Vector2) -> Array:
	var m: Dictionary = hd2.get(kind, {})
	var na: int = int(m.get("atk", 0))
	if na == 0:
		return []
	var fd: Array = facing_dir(kind, v)
	return ["%s_atk>%s@%d" % [kind, fd[0], clampi(int(k * na), 0, na - 1)], fd[1]]


## 0.24 towers: the cell of a look for an aim angle (radians, screen, 0 = right) and reload row.
func aim_key(look: String, ang: float, row: int = 0) -> String:
	var m: Dictionary = hd2.get(look, {})
	if m.is_empty():
		return look
	var n: int = int(m["cols"])
	var c: int = posmod(roundi(ang / TAU * n), n)
	return "%s#%d_%d" % [look, clampi(row, 0, int(m["rows"]) - 1), c]


## 0.24 bell: the cell of a look for a swing angle (radians, clockwise on screen).
func swing_key(look: String, ang: float) -> String:
	var m: Dictionary = hd2.get(look, {})
	if m.is_empty():
		return look
	var sw: Array = m["swing"]
	var best: int = 0
	for i in sw.size():
		if absf(float(sw[i]) - ang) < absf(float(sw[best]) - ang):
			best = i
	return "%s#0_%d" % [look, best]


## 0.24: a point of the look (meta "pivot", "muzzle", "foot") in world units relative to the tower base centre.
func hd2_point(look: String, what: String, idx: int = 0) -> Vector2:
	var m: Dictionary = hd2.get(look, {})
	if not m.has(what) or not m.has("foot"):
		return Vector2.ZERO
	var p: Array = m[what]
	if p.size() > 0 and p[0] is Array:
		p = p[posmod(idx, p.size())]
	var f: Array = m["foot"]
	return (Vector2(float(p[0]), float(p[1])) - Vector2(float(f[0]), float(f[1]))) * float(m.get("texel", HD2_TEXEL))


## 0.24: the atlas key a registered cell belongs to ("grunt>se@2" -> "grunt", "ballista_0_1#0_5" -> "ballista_0_1").
static func hd2_base(key: String) -> String:
	return key.get_slice(">", 0).get_slice("#", 0).get_slice("@", 0)


## 0.24: model origin (feet / tower base centre) of a new-art cell, from its top-left, in world units (unscaled).
func hd2_foot(key: String) -> Vector2:
	var m: Dictionary = hd2.get(hd2_base(key), {})
	if not m.has("foot"):
		var t: Texture2D = tex[key]
		return Vector2(t.get_size().x * 0.5, t.get_size().y) * float(tex_scale.get(key, 1.0))
	var f: Array = m["foot"]
	return Vector2(float(f[0]), float(f[1])) * float(m.get("texel", HD2_TEXEL))


## 0.24: draw a sprite with its model origin (feet / tower base centre) at `foot`, scaled by `s` about it.
func draw_at_foot(ci: CanvasItem, key: String, foot: Vector2, flashing := false, flip := false, mod := Color.WHITE, s: float = 1.0) -> void:
	var t: Texture2D = flash[key] if flashing else tex[key]
	var ts: float = float(tex_scale.get(key, 1.0))
	var size: Vector2 = t.get_size() * ts * s
	var f: Vector2 = hd2_foot(key) * s
	var tl: Vector2 = foot - f
	if flip:
		tl.x = foot.x - (size.x - f.x)
	var snap: float = ts * s
	tl = (tl / snap).round() * snap
	var r := Rect2(tl, size)
	if flip:
		r.size.x = -r.size.x
	ci.draw_texture_rect(t, r, false, mod)


## Key of animation frame `t` (in frames, any float) for `key`, or the still sprite.
func frame(key: String, t: float) -> String:
	var n: int = int(ANIMATED.get(key, 0))
	if n == 0:
		return key
	var k: String = "%s@%d" % [key, posmod(int(floor(t)), n)]
	if tex.has(k):
		return k
	return key if tex.has(key) else key.get_slice("_", 0)


## World actors are drawn at 1x world scale; HD PNGs get HD_TEXEL on top (see tex_scale).
const WORLD := 1.0


func height(key: String) -> float:
	if not tex.has(key):
		return 0.0  # hd2-only foes (0.42 Emberbrook) have no legacy sprite
	return (tex[key] as Texture2D).get_size().y * WORLD * float(tex_scale.get(key, 1.0))


## Draw a sprite centred on pos (feet slightly below centre reads better top-down).
func draw_sprite(ci: CanvasItem, key: String, pos: Vector2, flashing := false, flip := false, mod := Color.WHITE, scale: float = 1.0) -> void:
	if not tex.has(key):
		_draw_hd2_icon(ci, key, pos, flashing, flip, mod, scale)
		return
	var t: Texture2D = flash[key] if flashing else tex[key]
	var ts: float = float(tex_scale.get(key, 1.0))
	var size := t.get_size() * scale * ts
	var r := Rect2(pos - size * 0.5, size)
	# snap to the texel grid (0.75 world units for HD sprites) so pixels stay even
	var snap: float = ts * scale if ts < 1.0 else 1.0
	r.position = (r.position / snap).round() * snap
	if flip:
		r.size.x = -r.size.x   # Godot mirrors in place when the width is negative
	ci.draw_texture_rect(t, r, false, mod)



## 0.42: foes that only exist as hd2 atlases (Emberbrook) have no legacy sprite: HUD icons and
## corpses use the south-facing still, capped at 28 units tall so the x2 bosses fit an icon slot.
func _draw_hd2_icon(ci: CanvasItem, key: String, pos: Vector2, flashing: bool, flip: bool, mod: Color, scale: float) -> void:
	var k: String = key
	if not tex.has(k):
		var base: String = key + "_dk" if hd2.has(key + "_dk") else key
		if not hd2.has(base):
			return
		k = String(dir_frame(base, 0.0, Vector2(0, 1))[0])
		if not tex.has(k):
			return
		var hgt: float = (tex[k] as Texture2D).get_size().y * float(tex_scale.get(k, 1.0))
		if hgt * scale > 28.0:
			scale = 28.0 / hgt
	draw_sprite(ci, k, pos, flashing, flip, mod, scale)


# ================================================================ 0.16 tower motion
## Each tower look splits into a fixed base and a moving head (Coil: a glowing orb instead).
## "head": rects [x0, y0, x1, y1] (texels, inclusive) cut out of the sprite as the head;
## "pivot": where the head turns, in texels. Ballista heads are redrawn top-down (see _ballista_head).
const HEAD_CUT: Dictionary = {
	"ballista": {"head": [[0, 0, 99, 18]], "pivot": Vector2(16, 12)},
	"ballista_0_1": {"head": [[0, 0, 99, 21], [0, 22, 10, 29], [26, 22, 99, 29]], "pivot": Vector2(18.5, 16.5)},
	"ballista_1_1": {"head": [[0, 0, 99, 21], [0, 22, 10, 29], [26, 22, 99, 29]], "pivot": Vector2(18.5, 16.5)},
	"ballista_0_2": {"head": [[0, 0, 99, 21], [0, 22, 9, 23], [27, 22, 99, 23]], "pivot": Vector2(18.5, 16.5)},
	"ballista_1_2": {"head": [[0, 0, 99, 20], [0, 21, 4, 23], [27, 21, 99, 23]], "pivot": Vector2(18, 17)},
	"mortar": {"head": [[0, 0, 99, 12]], "pivot": Vector2(16, 12.5)},
	"mortar_0_1": {"head": [[9, 9, 24, 17]], "pivot": Vector2(17.5, 18)},
	"mortar_1_1": {"head": [[10, 9, 24, 15]], "pivot": Vector2(17.5, 16)},
	"mortar_0_2": {"head": [[11, 9, 26, 18]], "pivot": Vector2(18.5, 19)},
	"mortar_1_2": {"head": [[10, 0, 25, 15]], "pivot": Vector2(18, 16)},
	"bell": {"head": [[9, 8, 22, 18], [7, 19, 24, 20]], "pivot": Vector2(15.5, 7.5)},
	"bell_0_1": {"head": [[12, 13, 26, 23], [10, 24, 27, 25]], "pivot": Vector2(19.5, 12.5)},
	"bell_1_1": {"head": [[12, 13, 26, 23], [10, 24, 27, 25]], "pivot": Vector2(19.5, 12.5)},
	"bell_0_2": {"head": [[11, 14, 26, 25], [10, 26, 30, 28]], "pivot": Vector2(18.5, 13.5)},
	"bell_1_2": {"head": [[12, 13, 27, 25]], "pivot": Vector2(19.5, 12.5)},
	"coil": {"orb": Rect2i(10, 0, 12, 10)},
	"coil_0_1": {"orb": Rect2i(13, 5, 12, 11)},
	"coil_1_1": {"orb": Rect2i(13, 5, 12, 11)},
	"coil_0_2": {"orb": Rect2i(9, 8, 19, 13)},
	"coil_1_2": {"orb": Rect2i(15, 0, 8, 9)},
}
const ROT_STEPS := 64
var _parts: Dictionary = {}
var _head_atlases: Dictionary[String, Texture2D] = {}


## Base / head / orb pieces of a tower look, built on first use.
## Keys: w, h (texels), full; base, pivot, heads (Array of head dicts) or orb, dark. Empty = no split.
func tower_parts(key: String) -> Dictionary:
	if _parts.has(key):
		return _parts[key]
	var P: Dictionary = {}
	if hd2.has(key):
		if (hd2[key] as Dictionary).has("orb") and src_img.has(key):
			P = _build_parts(key)
	elif HEAD_CUT.has(key) and src_img.has(key):
		P = _build_parts(key)
	_parts[key] = P
	return P


func _build_parts(key: String) -> Dictionary:
	var img: Image = (src_img[key] as Image).duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var src: PackedInt32Array = img.get_data().to_int32_array()
	for i in src.size():
		if (src[i] >> 24) & 255 < 128:
			src[i] = 0
	var cut: Dictionary = HEAD_CUT.get(key, {})
	if hd2.has(key):
		var o: Array = hd2[key]["orb"]
		cut = {"orb": Rect2i(int(o[0]), int(o[1]), int(o[2]), int(o[3]))}
	var P: Dictionary = {"w": w, "h": h, "full": tex[key], "texel": float(tex_scale.get(key, HD_TEXEL))}
	if hd2.has(key):
		var f: Array = hd2[key]["foot"]
		P["foot"] = Vector2(float(f[0]), float(f[1]))
	if cut.has("head"):
		var head: PackedInt32Array = PackedInt32Array()
		head.resize(w * h)
		var base: PackedInt32Array = src.duplicate()
		for r: Array in cut["head"]:
			for y in range(int(r[1]), mini(int(r[3]), h - 1) + 1):
				for x in range(int(r[0]), mini(int(r[2]), w - 1) + 1):
					var i: int = y * w + x
					head[i] = src[i]
					base[i] = 0
		P["base"] = _tex_from(w, h, base)
		P["pivot"] = cut["pivot"]
		var heads: Array = []
		if key.begins_with("ballista"):
			var v: String = "" if key == "ballista" else key.substr(9)
			for f in 3:
				heads.append(_ballista_head(v, f))
		else:
			heads.append({"w": w, "h": h, "data": head, "pivot": cut["pivot"]})
		P["heads"] = heads
	if cut.has("orb"):
		var o: Rect2i = cut["orb"]
		var dark: PackedInt32Array = src.duplicate()
		for y in range(o.position.y, mini(o.end.y, h)):
			for x in range(o.position.x, mini(o.end.x, w)):
				var i2: int = y * w + x
				var p: int = src[i2]
				if p == 0:
					continue
				if ((p >> 16) & 255) > (p & 255) + 30:   # blue-ish pixels are the lit orb
					dark[i2] = _shade(p, 0.42, 30)
		P["orb"] = o
		P["dark"] = _tex_from(w, h, dark)
	return P


func _tex_from(w: int, h: int, data: PackedInt32Array) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data.to_byte_array()))


## Half-desaturate, scale by k and add blue (a cooled-down, unlit look).
static func _shade(p: int, k: float, cool: int) -> int:
	var r: float = p & 255
	var g: float = (p >> 8) & 255
	var b: float = (p >> 16) & 255
	var a: int = (p >> 24) & 255
	var l: float = (r + g + b) / 3.0
	var rr: int = mini(255, int((r * 0.5 + l * 0.5) * k))
	var gg: int = mini(255, int((g * 0.5 + l * 0.5) * k))
	var bb: int = mini(255, int((b * 0.5 + l * 0.5) * k + cool))
	return (a << 24) | (bb << 16) | (gg << 8) | rr


## The head of a tower look turned by `ang` radians (clockwise), from a cache of ROT_STEPS steps.
## Returns {"tex": Texture2D, "n": size in texels}; the head pivot is the texture's centre.
## Pixel-art-safe rotation: Scale2x three times, rotate, sample back down ("RotSprite").
func head_tex(key: String, ang: float, frame: int = 0) -> Dictionary:
	var P: Dictionary = tower_parts(key)
	var heads: Array = P.get("heads", [])
	if heads.is_empty():
		return {}
	frame = clampi(frame, 0, heads.size() - 1)
	var H: Dictionary = heads[frame]
	var step: int = posmod(roundi(ang / TAU * ROT_STEPS), ROT_STEPS)
	if not H.has("rot"):
		H["rot"] = {}
	var cache: Dictionary = H["rot"]
	if cache.has(step):
		return cache[step]
	var n: int = head_frame_size(H)
	var atlas: Texture2D = _head_atlases.get(key)
	var texture: Texture2D
	if atlas != null:
		var region := AtlasTexture.new()
		region.atlas = atlas
		region.region = head_region(n, step, frame)
		region.filter_clip = true
		texture = region
	else:
		texture = ImageTexture.create_from_image(make_head_image(H, step))
	var res: Dictionary = {"tex": texture, "n": n}
	cache[step] = res
	return res


static func head_frame_size(head: Dictionary) -> int:
	return int(ceil(maxf(float(head["w"]), float(head["h"])) * 2.0)) + 2


static func head_region(n: int, step: int, frame: int) -> Rect2i:
	return Rect2i((step % 8) * n, (step / 8 + frame * 8) * n, n, n)


func make_head_image(H: Dictionary, step: int) -> Image:
	if not H.has("big"):
		var d: PackedInt32Array = H["data"]
		var bw: int = int(H["w"])
		var bh: int = int(H["h"])
		for i in 3:
			d = _scale2x(bw, bh, d)
			bw *= 2
			bh *= 2
		H["big"] = d
	var big: PackedInt32Array = H["big"]
	var BW: int = int(H["w"]) * 8
	var BH: int = int(H["h"]) * 8
	var a: float = float(step) / ROT_STEPS * TAU
	var ca: float = cos(a)
	var sa: float = sin(a)
	var pv: Vector2 = H["pivot"]
	var n: int = head_frame_size(H)
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(n * n)
	var half: float = n * 0.5
	for oy in n:
		var dy: float = oy + 0.5 - half
		for ox in n:
			var dx: float = ox + 0.5 - half
			var ix: int = int(floor((dx * ca + dy * sa + pv.x) * 8.0))
			var iy: int = int(floor((-dx * sa + dy * ca + pv.y) * 8.0))
			if ix >= 0 and iy >= 0 and ix < BW and iy < BH:
				out[oy * n + ox] = big[iy * BW + ix]
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, out.to_byte_array())


static func _scale2x(w: int, h: int, s: PackedInt32Array) -> PackedInt32Array:
	var W: int = w * 2
	var o: PackedInt32Array = PackedInt32Array()
	o.resize(W * h * 2)
	for y in h:
		for x in w:
			var P: int = s[y * w + x]
			var A: int = s[(y - 1) * w + x] if y > 0 else P
			var B: int = s[y * w + x + 1] if x < w - 1 else P
			var C: int = s[y * w + x - 1] if x > 0 else P
			var D: int = s[(y + 1) * w + x] if y < h - 1 else P
			o[2 * y * W + 2 * x] = A if (C == A and C != D and A != B) else P
			o[2 * y * W + 2 * x + 1] = B if (A == B and A != C and B != D) else P
			o[(2 * y + 1) * W + 2 * x] = C if (D == C and D != B and C != A) else P
			o[(2 * y + 1) * W + 2 * x + 1] = D if (B == D and B != A and D != C) else P
	return o


## Redrawn Ballista head: a top-down crossbow pointing up (29 x 29 texels).
## frame 0 = just fired (string straight, no bolt), 1 = string half drawn, 2 = drawn and loaded.
## v: "" base look, "0_1"/"0_2" Siege Rack (2 / 3 bolts, heavier prod), "1_1"/"1_2" Hawkeye (frost tips).
const HPAL: Dictionary = {"o": 0x2f1e19, "W": 0xf2ecee, "s": 0xab9db6, "S": 0x71637c, "y": 0xffe4b3, "b": 0xdca966,
	"B": 0x92572d, "d": 0x603830, "t": 0xfff2c9, "f": 0xfbad60, "F": 0xc06831, "i": 0xb1e2fa, "I": 0x69b5ed,
	"J": 0x3a61a0, "w": 0xf0f7fa}
const HN := 29


func _ballista_head(v: String, frame: int) -> Dictionary:
	var g: PackedStringArray = PackedStringArray()
	g.resize(HN * HN)
	var thin: Dictionary = {}
	var cx: int = 14
	var heavy: bool = v == "0_2"
	var frost: bool = v.begins_with("1")
	var big_frost: bool = v == "1_2"
	# stock and butt
	for y in range(9, 24):
		_hs(g, thin, cx - 1, y, "y")
		_hs(g, thin, cx, y, "b")
		_hs(g, thin, cx + 1, y, "B")
	for y in range(20, 25):
		_hs(g, thin, cx - 2, y, "b")
		_hs(g, thin, cx - 1, y, "y")
		_hs(g, thin, cx, y, "b")
		_hs(g, thin, cx + 1, y, "B")
		_hs(g, thin, cx + 2, y, "d")
	_hs(g, thin, cx, 22, "d")
	_hs(g, thin, cx, 21, "B")
	# bow arc (prod)
	var half: int = 13 if heavy else 11
	var th: int = 3 if heavy else 2
	for x in range(cx - half, cx + half + 1):
		var y0: int = roundi(_yb(x, cx, half))
		var edge: bool = absi(x - cx) >= half - 1
		for k in th:
			var c: String = "y" if k == 0 else ("B" if k == th - 1 else "b")
			if edge:
				c = ("i" if k == 0 else "I") if frost else ("W" if k == 0 else "S")
			if heavy and absi(x - cx) == 6:
				c = "f" if k == 0 else "F"
			_hs(g, thin, x, y0 + k, c)
	if heavy:
		_hs(g, thin, cx - 1, 11, "S")
		_hs(g, thin, cx, 11, "W")
		_hs(g, thin, cx + 1, 11, "S")
	# string
	var tip_y: int = roundi(_yb(cx - half, cx, half)) + th - 1
	var nut_y: int = [tip_y + 1, tip_y + 4, 18][frame]
	_hline(g, thin, cx - half, tip_y + 1, cx, nut_y)
	_hline(g, thin, cx + half, tip_y + 1, cx, nut_y)
	# bolts (only once loaded)
	if frame == 2:
		if v == "0_1":
			_hbolt(g, thin, cx - 2, 3, 18, false)
			_hbolt(g, thin, cx + 2, 3, 18, false)
		elif v == "0_2":
			_hbolt(g, thin, cx - 4, 4, 17, false)
			_hbolt(g, thin, cx, 1, 18, false)
			_hbolt(g, thin, cx + 4, 4, 17, false)
		else:
			_hbolt(g, thin, cx, 2 if v == "" else 1, 18, frost)
		if big_frost:
			_hs(g, thin, cx, 0, "w")
			_hs(g, thin, cx - 2, 2, "I")
			_hs(g, thin, cx + 2, 2, "J")
			_hs(g, thin, cx - 1, 1, "i")
			_hs(g, thin, cx + 1, 1, "I")
	elif frost:
		_hs(g, thin, cx, 16, "I")
	if big_frost:
		_hs(g, thin, cx, 14, "i")
		_hs(g, thin, cx, 15, "J")
	# outline every empty texel that touches a solid one (the string stays thin)
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(HN * HN)
	for y in HN:
		for x in HN:
			var i: int = y * HN + x
			if g[i] != "":
				out[i] = _abgr(int(HPAL[g[i]]))
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + o.x
				var yy: int = y + o.y
				var j: int = yy * HN + xx
				if xx >= 0 and yy >= 0 and xx < HN and yy < HN and g[j] != "" and not thin.has(j):
					out[i] = _abgr(int(HPAL["o"]))
					break
	return {"w": HN, "h": HN, "data": out, "pivot": Vector2(cx + 0.5, 13.5)}


static func _yb(x: int, cx: int, half: int) -> float:
	return 10.0 + pow(float(x - cx) / half, 2.0) * 4.0


static func _abgr(hx: int) -> int:
	return (255 << 24) | ((hx & 255) << 16) | (hx & 0xff00) | ((hx >> 16) & 255)


static func _hs(g: PackedStringArray, thin: Dictionary, xf: float, yf: float, c: String, is_thin: bool = false) -> void:
	var x: int = roundi(xf)
	var y: int = roundi(yf)
	if x < 0 or y < 0 or x >= HN or y >= HN:
		return
	g[y * HN + x] = c
	if is_thin:
		thin[y * HN + x] = true
	else:
		thin.erase(y * HN + x)


static func _hline(g: PackedStringArray, thin: Dictionary, x0: int, y0: int, x1: int, y1: int) -> void:
	var n: int = maxi(absi(x1 - x0), absi(y1 - y0))
	for i in n + 1:
		var k: float = float(i) / maxf(1.0, n)
		_hs(g, thin, lerpf(x0, x1, k), lerpf(y0, y1, k), "t", true)


static func _hbolt(g: PackedStringArray, thin: Dictionary, bx: int, top: int, bottom: int, ice: bool) -> void:
	for y in range(top + 3, bottom + 1):
		_hs(g, thin, bx, y, "y")
	if ice:
		_hs(g, thin, bx, top, "w")
		_hs(g, thin, bx - 1, top + 1, "i")
		_hs(g, thin, bx, top + 1, "w")
		_hs(g, thin, bx + 1, top + 1, "I")
		_hs(g, thin, bx - 1, top + 2, "I")
		_hs(g, thin, bx, top + 2, "i")
		_hs(g, thin, bx + 1, top + 2, "J")
		_hs(g, thin, bx, top + 3, "J")
	else:
		_hs(g, thin, bx, top, "W")
		_hs(g, thin, bx - 1, top + 1, "W")
		_hs(g, thin, bx, top + 1, "W")
		_hs(g, thin, bx + 1, top + 1, "s")
		_hs(g, thin, bx, top + 2, "S")
	_hs(g, thin, bx - 1, bottom - 1, "f")
	_hs(g, thin, bx + 1, bottom - 1, "F")
	_hs(g, thin, bx - 1, bottom, "f")
	_hs(g, thin, bx + 1, bottom, "F")
