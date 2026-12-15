extends Node2D
## Hi-bit mock-up viewer (2026-12-14). Loads a scene built by tools/hibit/build_scene.py and lights it like the game
## would: normal-mapped sprites (CanvasTexture), sun DirectionalLight2D, PointLight2D lamps / windows with flicker,
## projected sprite shadows in a CanvasGroup, contact shadows, leaf dapple / light shafts / mist shaders, motes and
## a colour grade. Everything is drawn at 854x480 and scaled x2 with nearest filtering, so light stays on the pixel grid.
## Args (after --): --scene=DIR --mode=day|night

var dir := ""
var mode := "day"
var env := {}
var flick: Array[PointLight2D] = []
var flick_base: Array[float] = []
var t := 0.0
var world := Vector2(854, 480)
var view0 := Vector2.ZERO
var vsz := Vector2(854, 480)   # 0.44: --full renders the whole (padded) world at 1x
var clouds: Array[Sprite2D] = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="): dir = a.substr(8)
		elif a.begins_with("--mode="): mode = a.substr(7)
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/scene.json"))
	env = js["env"][mode]
	var gimg := Image.load_from_file(dir + "/ground.png")
	world = Vector2(gimg.get_width(), gimg.get_height())
	for a in OS.get_cmdline_user_args():
		if a == "--full":
			vsz = world
			get_window().content_scale_size = Vector2i(world)
			get_window().size = Vector2i(world)
	view0 = (world - vsz) * 0.5
	var cam := Camera2D.new(); cam.position = world * 0.5; add_child(cam); cam.make_current()
	var lamps_on: bool = env.get("lamps", mode == "night")
	var cm := CanvasModulate.new(); cm.color = Color(env["ambient"]); add_child(cm)
	# ground
	if env.has("sky"):
		var sr := ColorRect.new(); sr.size = vsz; sr.position = view0; sr.z_index = -4096
		var sm := ShaderMaterial.new(); sm.shader = load("res://sky.gdshader")
		var sc: Array = env["sky"]
		sm.set_shader_parameter("c0", Color(sc[0])); sm.set_shader_parameter("c1", Color(sc[1])); sm.set_shader_parameter("c2", Color(sc[2]))
		sr.material = sm; add_child(sr)
		for c in js.get("clouds", []):
			var cs := Sprite2D.new(); cs.texture = _tex(dir + "/spr/" + c["tex"] + ".png"); cs.position = Vector2(c["x"], c["y"])
			cs.z_index = -4080; cs.modulate = Color(1, 1, 1, 0.95) if mode == "day" else Color(0.45, 0.5, 0.8, 0.9)
			var um := CanvasItemMaterial.new(); um.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; cs.material = um
			add_child(cs); clouds.append(cs)
	# the ground is cut into 61x60 tiles: the canvas shader lights at most 16 lights per item
	var gt := _ctex(dir + "/ground.png", dir + "/ground_n.png")
	for ty in int(ceil(world.y / 60.0)):
		for tx in int(ceil(world.x / 61.0)):
			var g := Sprite2D.new(); g.centered = false; g.texture = gt; g.z_index = -4000
			g.region_enabled = true; g.region_rect = Rect2(tx * 61, ty * 60, 61, 60); g.position = Vector2(tx * 61, ty * 60)
			add_child(g)
	if FileAccess.file_exists(dir + "/ground_g.png"):     # glowing ember seams: unshaded, with a few warm lights
		var gg := Sprite2D.new(); gg.centered = false; gg.texture = _tex(dir + "/ground_g.png"); gg.z_index = -3995
		var um := CanvasItemMaterial.new(); um.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; gg.material = um
		add_child(gg)
		for p in js.get("ground_glow", []):
			_light(Vector2(p[0], p[1]), Color("#ff6a2a"), 0.8, 60.0, 12.0, true)
	# contact + cast shadows
	var shadows := CanvasGroup.new(); shadows.z_index = -3990; shadows.self_modulate = Color(0.16, 0.1, 0.24, env["shadow_alpha"])
	add_child(shadows)
	var blob := _blob_tex()
	var sk: Array = env["shadow_skew"]
	var sprites: Dictionary = js["sprites"]
	for it in js["items"]:
		var s: Dictionary = sprites[it["key"]]
		var x: float = it["x"]; var y: float = it["y"]
		var flip: bool = it["flip"]
		var ox: float = -(s["w"] - s["fx"]) if flip else -s["fx"]
		var sp := Sprite2D.new(); sp.centered = false; sp.flip_h = flip
		sp.texture = _ctex(dir + "/spr/" + it["key"] + ".png", dir + "/spr/" + it["key"] + "_n.png")
		sp.position = Vector2(x, y); sp.offset = Vector2(ox, -s["fy"]); sp.z_index = clampi(int(y) - 240 + int(it["z"]), -3900, 3900)
		add_child(sp)
		if s["emit"]:
			var gl := Sprite2D.new(); gl.centered = false; gl.flip_h = flip
			gl.texture = _tex(dir + "/spr/" + it["key"] + "_g.png"); gl.offset = sp.offset
			var mat := CanvasItemMaterial.new(); mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; gl.material = mat
			sp.add_child(gl)
			if lamps_on and env.get("windows", false):
				for p in s["glow"]:
					var px: float = (s["w"] - p[0]) if flip else p[0]
					_light(Vector2(x + ox + px, y - s["fy"] + p[1] + 3), Color("#ffb45a"), 0.75, 34.0 * float(js.get("zoom", 1.0)), 18.0, true)
		if it["shadow"]:
			var sh := Sprite2D.new(); sh.centered = false; sh.flip_h = flip; sh.texture = sp.texture.diffuse_texture
			sh.offset = sp.offset; sh.modulate = Color(0, 0, 0, 1)
			sh.transform = Transform2D(Vector2(1, 0), Vector2(sk[0], -sk[1]), Vector2(x, y))
			shadows.add_child(sh)
			var b := Sprite2D.new(); b.texture = blob; b.position = Vector2(x, y + 1)
			b.scale = Vector2(s["w"] / 64.0 * 0.9, minf(s["w"], 60.0) / 64.0 * 0.35); b.modulate = Color(0, 0, 0, 0.9)
			shadows.add_child(b)
		var L = it["light"]
		if L != null and (lamps_on or L.get("day", false)):
			_light(Vector2(x + (-L.get("dx", 0.0) if flip else L.get("dx", 0.0)), y + L.get("dy", 0.0)), Color(L["color"]), L["energy"], L["radius"], 30.0, true)
	# 0.41 floor bakes: free lights from the scene (the keep's glow without the keep sprite)
	for L in js.get("lights", []):
		_light(Vector2(L["x"], L["y"]), Color(L["color"]), L["energy"], L["radius"], 30.0, false)
	# sun / moon
	var sun := DirectionalLight2D.new(); sun.color = Color(env["sun"]); sun.energy = env["sun_energy"]; sun.height = env["height"]
	var d: Array = env["sun_dir"]; sun.rotation = Vector2(d[0], d[1]).angle() - PI / 2.0
	sun.blend_mode = Light2D.BLEND_MODE_ADD
	sun.range_z_min = -4096; sun.range_z_max = 4096
	add_child(sun)
	# overlays
	if env.get("dapple", false): _overlay("res://dapple.gdshader", 3950)
	if env.get("rays", mode == "day"): _overlay("res://rays.gdshader", 3960)
	if env.get("fog", mode == "night"): _overlay("res://fog.gdshader", 3955)
	_motes(Color(env["motes"]))
	var layer := CanvasLayer.new(); layer.layer = 10; add_child(layer)
	var gr := ColorRect.new(); gr.size = vsz; var gm := ShaderMaterial.new(); gm.shader = load("res://grade.gdshader")
	if mode == "night":
		gm.set_shader_parameter("lift", Vector3(0.02, 0.03, 0.08)); gm.set_shader_parameter("gain", Vector3(0.95, 1.0, 1.1)); gm.set_shader_parameter("vignette", 0.5)
	if env.has("grade_lift"):
		var gl_: Array = env["grade_lift"]; var gg: Array = env["grade_gain"]
		gm.set_shader_parameter("lift", Vector3(gl_[0], gl_[1], gl_[2])); gm.set_shader_parameter("gain", Vector3(gg[0], gg[1], gg[2]))
		gm.set_shader_parameter("sat", env.get("grade_sat", 1.0)); gm.set_shader_parameter("vignette", env.get("vignette", 0.4))
	gr.material = gm; layer.add_child(gr)

func _process(delta: float) -> void:
	t += delta
	for i in clouds.size():
		clouds[i].position.x += delta * (3.0 + (i % 3))
	for i in flick.size():
		var l := flick[i]
		l.energy = flick_base[i] * (0.9 + 0.07 * sin(t * 9.0 + i * 1.7) + 0.05 * sin(t * 23.0 + i))

func _tex(p: String) -> Texture2D:
	var img := Image.load_from_file(p)
	return ImageTexture.create_from_image(img)

func _ctex(d: String, n: String) -> CanvasTexture:
	var c := CanvasTexture.new(); c.diffuse_texture = _tex(d); c.normal_texture = _tex(n)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return c

func _blob_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for yy in 64:
		for xx in 64:
			var d := Vector2(xx - 31.5, yy - 31.5).length() / 32.0
			img.set_pixel(xx, yy, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) * 0.9))
	return ImageTexture.create_from_image(img)

var _ltex: Texture2D = null
func _light(p: Vector2, c: Color, e: float, r: float, h: float, fl: bool) -> void:
	if _ltex == null:   # radial falloff baked into an image (GradientTexture2D came out empty on the GL compatibility renderer)
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for yy in 128:
			for xx in 128:
				var d := Vector2(xx - 63.5, yy - 63.5).length() / 64.0
				var v := clampf(1.0 - d, 0.0, 1.0)
				v = v * v * (3.0 - 2.0 * v)
				img.set_pixel(xx, yy, Color(v, v, v, 1.0))
		_ltex = ImageTexture.create_from_image(img)
	var l := PointLight2D.new(); l.texture = _ltex; l.position = p; l.color = c; l.energy = e
	l.texture_scale = r / 64.0; l.height = h
	l.range_z_min = -4096; l.range_z_max = 4096
	add_child(l)
	if fl:
		flick.append(l); flick_base.append(e)

func _overlay(sh: String, z: int) -> void:
	var r := ColorRect.new(); r.size = vsz; r.position = view0; r.z_index = z
	var m := ShaderMaterial.new(); m.shader = load(sh); r.material = m
	add_child(r)

func _motes(c: Color) -> void:
	var p := CPUParticles2D.new(); p.position = world * 0.5; p.z_index = 3970
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; p.emission_rect_extents = vsz * 0.52
	p.amount = 70; p.lifetime = 6.0; p.preprocess = 6.0; p.gravity = Vector2(0, -2); p.initial_velocity_min = 2; p.initial_velocity_max = 6
	p.direction = Vector2(1, -0.3); p.spread = 60; p.color = c
	var cr := Gradient.new(); cr.set_color(0, Color(1, 1, 1, 0)); cr.set_color(1, Color(1, 1, 1, 0)); cr.add_point(0.3, Color(1, 1, 1, 0.9)); cr.add_point(0.7, Color(1, 1, 1, 0.9))
	p.color_ramp = cr
	var m := CanvasItemMaterial.new(); m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; p.material = m
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE); p.texture = ImageTexture.create_from_image(img)
	add_child(p)
