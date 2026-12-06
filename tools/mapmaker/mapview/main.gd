extends Node2D
## Renders one map variant (floor + props + units) with Godot 2D lights.
## args: --scene=DIR --units=DIR --out=FILE.png [--night] [--nounits]

var T := 0.375
var night := false
var lights: Array = []          # [{pos, energy, radius}]
var casters: Array = []         # [{feet, tex, w, h, anchor}]
var frames := 0
var out := ""

func arg(name: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
		if a == "--" + name:
			return "1"
	return def

func img(path: String) -> ImageTexture:
	if not FileAccess.file_exists(path):
		return null
	return ImageTexture.create_from_image(Image.load_from_file(path))

func ctex(base: String) -> CanvasTexture:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = img(base + ".png")
	ct.normal_texture = img(base + "_n.png")
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return ct

func unshaded(add := false) -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	if add:
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

func radial(size: int, soft := 0.5) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(soft, Color(1, 1, 1, 0.5))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.0)
	gt.width = size; gt.height = size
	return gt

func add_sprite(base: String, feet: Vector2, anchor: float, hover: float, cast: bool, flip := false) -> void:
	var ct := ctex(base)
	if ct.diffuse_texture == null:
		push_warning("missing " + base); return
	var sz := ct.diffuse_texture.get_size()
	var s := Sprite2D.new()
	s.texture = ct; s.centered = false
	s.offset = Vector2(-sz.x * 0.5, -sz.y * anchor)
	s.position = feet - Vector2(0, hover)
	s.z_index = int(feet.y / 2.0)
	s.flip_h = flip
	add_child(s)
	var g := img(base + "_glow.png")
	if g != null:
		var gs := Sprite2D.new()
		gs.texture = g; gs.centered = false; gs.offset = s.offset
		gs.material = unshaded(true)
		gs.modulate = Color(1.1, 1.05, 1.0, 0.9) if night else Color(0.35, 0.35, 0.35, 1)
		s.add_child(gs)
	# contact shadow (soft dark ellipse at the feet) for everything
	var blob := Sprite2D.new()
	blob.texture = radial(64, 0.55)
	blob.material = unshaded()
	blob.modulate = Color(0.06, 0.04, 0.12, 0.55 if hover == 0.0 else 0.35)
	blob.scale = Vector2(sz.x * 0.55 / 64.0, sz.x * 0.2 / 64.0)
	blob.position = feet; blob.z_index = -3
	add_child(blob)
	if cast and hover == 0.0:
		casters.append({"feet": feet, "tex": ct.diffuse_texture, "sz": sz, "anchor": anchor})

func shadow(c: Dictionary, dirv: Vector2, stretch: float, alpha: float) -> void:
	var sh := Sprite2D.new()
	sh.texture = c["tex"]; sh.centered = false
	var sz: Vector2 = c["sz"]
	sh.offset = Vector2(-sz.x * 0.5, -sz.y * float(c["anchor"]))
	var yax := -dirv * stretch
	var xax := Vector2(-dirv.y, dirv.x)
	if xax.x < 0.0:
		xax = -xax
	sh.transform = Transform2D(xax, yax, c["feet"])
	sh.material = unshaded()
	sh.modulate = Color(0.05, 0.03, 0.12, alpha)
	sh.z_index = -4
	add_child(sh)

func _ready() -> void:
	night = arg("night") != ""
	out = arg("out", "/tmp/shot.png")
	var dir := arg("scene")
	var udir := arg("units", "/tmp/B/lit")
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/scene.json"))
	T = float(sc["T"])
	var fl := Sprite2D.new()
	fl.texture = ctex(dir + "/floor"); fl.centered = false; fl.z_index = -10
	add_child(fl)
	if not night and sc.has("shadow") and FileAccess.file_exists(dir + "/" + str(sc["shadow"])):
		var sh := Sprite2D.new()
		sh.texture = img(dir + "/" + str(sc["shadow"])); sh.centered = false; sh.z_index = -9
		var mm := CanvasItemMaterial.new()
		mm.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		mm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		sh.material = mm
		add_child(sh)
	var cm := CanvasModulate.new()
	var nt: Array = sc["night_tint"]
	cm.color = Color(nt[0], nt[1], nt[2]) if night else Color(0.84, 0.83, 0.82)
	add_child(cm)
	var sun: Array = sc["sun"]
	var dl := DirectionalLight2D.new()
	dl.color = Color(0.55, 0.65, 1.0) if night else Color(1.0, 0.9, 0.74)
	dl.energy = 0.22 if night else 0.42
	dl.height = 0.6
	dl.rotation = Vector2(-float(sun[0]), -float(sun[1])).angle() - PI / 2.0
	add_child(dl)
	for p in sc["props"]:
		add_sprite(dir + "/props/" + str(p["tex"]), Vector2(p["x"], p["y"]) / T, float(p["anchor"]), 0.0, true, bool(p.get("flip", false)))
	if arg("nounits") == "":
		for u in sc["units"]:
			var hov: float = float(u.get("hover", 0.0)) / T
			add_sprite(udir + "/" + str(u["k"]), Vector2(u["x"], u["y"]) / T, 0.92, hov, true)
			var k := str(u["k"])
			if night and (k.begins_with("chuddy") or k.begins_with("kestrel") or k.begins_with("warden") or k.begins_with("lamplighter")):
				var rl := PointLight2D.new()
				rl.texture = radial(256, 0.4); rl.texture_scale = 90.0 / T * 2.0 / 256.0
				rl.color = Color(1.0, 0.92, 0.8); rl.energy = 0.9; rl.height = 40.0
				rl.position = Vector2(u["x"], u["y"]) / T - Vector2(0, 30)
				add_child(rl)
	if night:
		for l in sc["lights"]:
			var pl := PointLight2D.new()
			pl.texture = radial(256, 0.4)
			var r: float = float(l["radius"]) / T
			pl.texture_scale = r * 2.0 / 256.0
			pl.color = Color(str(l["color"]))
			pl.energy = float(l["energy"])
			pl.height = float(l["height"])
			pl.position = Vector2(l["x"], l["y"]) / T
			add_child(pl)
			lights.append({"pos": pl.position + Vector2(0, 30), "energy": pl.energy, "radius": r})
	# projected shadows
	for c in casters:
		var feet: Vector2 = c["feet"]
		if not night:
			shadow(c, Vector2(-float(sun[0]), -float(sun[1])).normalized(), 0.5, 0.42)
		else:
			var near: Array = []
			for l in lights:
				var d: float = (feet - l["pos"]).length()
				if d > 6.0 and d < l["radius"] * 1.1:
					near.append([d, l])
			near.sort_custom(func(a, b): return a[0] < b[0])
			for i in mini(2, near.size()):
				var d: float = near[i][0]; var l: Dictionary = near[i][1]
				var fade := clampf(1.0 - d / (l["radius"] * 1.1), 0.0, 1.0)
				shadow(c, (feet - l["pos"]) / d, clampf(d / 260.0, 0.3, 1.0), 0.55 * fade)

func _process(_d: float) -> void:
	frames += 1
	if frames == 4:
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
