extends SceneTree
## Regenerate the pixel-aligned tower animation atlases after changing HEAD_CUT or its source art.
## godot --headless --audio-driver Dummy --path . --script res://tools/bake_tower_heads.gd

func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var art: Node = root.get_node("Art")
	var constants: Dictionary = art.get_script().get_script_constant_map()
	var cuts: Dictionary = constants["HEAD_CUT"]
	var steps: int = constants["ROT_STEPS"]
	var dir: String = ProjectSettings.globalize_path("res://art/tower_heads")
	var err: Error = DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		push_error("Cannot create tower atlas directory")
		quit(1)
		return
	for key: String in cuts:
		var parts: Dictionary = art.tower_parts(key)
		var frames: Array = parts.get("heads", [])
		if frames.is_empty():
			continue
		var cell: int = art.head_frame_size(frames[0])
		var atlas: Image = Image.create(cell * 8, cell * (steps / 8) * frames.size(), false, Image.FORMAT_RGBA8)
		for frame: int in frames.size():
			for step: int in steps:
				var region: Rect2i = art.head_region(cell, step, frame)
				var image: Image = art.make_head_image(frames[frame], step)
				atlas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), region.position)
		err = atlas.save_png(dir.path_join(key + ".png"))
		if err != OK:
			push_error("Cannot save tower atlas " + key)
			quit(1)
			return
		print("Baked ", key)
	quit()
