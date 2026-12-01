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

const PNG_SPRITES: Array[String] = ["ballista", "bell", "mortar", "coil", "core", "player", "grunt", "hunter", "heavy", "darter", "harrier", "mender", "breaker",
	"broodsack", "mite", "sapper", "glimmer", "keg", "kestrel", "lamplighter", "warden"]
## Upgrade-stage looks: <tower>_<path>_<stage>, stage 1 = tiers 1-2, stage 2 = tier 3 (28 px canvas).
const TOWER_KINDS: Array[String] = ["ballista", "bell", "mortar", "coil"]
## Frame animations (alpha 0.6): <key>@<frame>.png, 4 frames each (player_dash has 2).
const ANIMATED: Dictionary = {"player": 4, "player_dash": 2, "grunt": 4, "hunter": 4, "heavy": 4,
	"breaker": 4, "mender": 4, "darter": 4, "harrier": 4,
	"broodsack": 4, "mite": 4, "sapper": 4, "glimmer": 4,
	"kestrel": 4, "kestrel_dash": 2, "lamplighter": 4, "warden": 4, "warden_dash": 2}

var tex := {}
var flash := {}
## 0.8 HD art: PNG sprites are drawn at 32 px per 24 world units, so one texel = 0.75 world units.
## Text-grid sprites (hearts) stay at 1. Callers keep passing their old scale; size is multiplied here.
const HD_TEXEL := 0.75
var tex_scale := {}


func _ready() -> void:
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
		flash[key] = ImageTexture.create_from_image(white)
		tex_scale[key] = HD_TEXEL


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
	return (tex[key] as Texture2D).get_size().y * WORLD * float(tex_scale.get(key, 1.0))


## Draw a sprite centred on pos (feet slightly below centre reads better top-down).
func draw_sprite(ci: CanvasItem, key: String, pos: Vector2, flashing := false, flip := false, mod := Color.WHITE, scale: float = 1.0) -> void:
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
