extends Node
## Player settings (autoload "Settings"): volume, display, juice toggles and key bindings.
## Stored in user://settings.cfg. Also builds the whole InputMap (keyboard + controller).

const PATH := "user://settings.cfg"

var volume: float = 0.8           # 0..1, master bus
var music_volume: float = 0.7     # 0..1, "Music" bus (alpha 0.8)
var sfx_volume: float = 0.9       # 0..1, "SFX" bus (alpha 0.8)
var fullscreen: bool = false
var screen_shake: bool = true
var damage_numbers: bool = true
var hit_stop: bool = true
var route_arrow: bool = true     # 0.25: soft arrow at the runner's feet toward the nearest READY zone
var debug_overlay: bool = false
var game_speed: int = 1           # 0.7: x1 / x2 is remembered between runs
var map: String = ""              # last map picked on the title screen ("" = the default map)
var records: Dictionary = {}      # 0.32 map select: map id -> {"best": furthest wave, "won": [runner ids that cleared it]}
var character: String = ""        # 0.13: last runner picked on the character select ("" = the default)
var rebind_note: String = ""      # 0.7: shown on the Controls screen after a key moved between actions

## Rebindable actions, in the order the Controls screen lists them.
## keys = default keyboard keys, joy = controller buttons, axes = [axis, direction] stick bindings.
const ACTIONS := [
	{"id": "move_up", "label": "Move up", "keys": [KEY_W, KEY_UP], "joy": [JOY_BUTTON_DPAD_UP], "axes": [[JOY_AXIS_LEFT_Y, -1.0]]},
	{"id": "move_down", "label": "Move down", "keys": [KEY_S, KEY_DOWN], "joy": [JOY_BUTTON_DPAD_DOWN], "axes": [[JOY_AXIS_LEFT_Y, 1.0]]},
	{"id": "move_left", "label": "Move left", "keys": [KEY_A, KEY_LEFT], "joy": [JOY_BUTTON_DPAD_LEFT], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	{"id": "move_right", "label": "Move right", "keys": [KEY_D, KEY_RIGHT], "joy": [JOY_BUTTON_DPAD_RIGHT], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	{"id": "jump", "label": "Jump", "keys": [KEY_SPACE], "joy": [JOY_BUTTON_A], "axes": []},
	{"id": "dash", "label": "Dash", "keys": [KEY_SHIFT], "joy": [JOY_BUTTON_B, JOY_BUTTON_X], "axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"id": "start", "label": "Start wave", "keys": [KEY_ENTER, KEY_KP_ENTER], "joy": [JOY_BUTTON_BACK], "axes": []},
	{"id": "contract", "label": "Build: toggle contract", "keys": [KEY_V], "joy": [JOY_BUTTON_LEFT_STICK], "axes": []},
	{"id": "place", "label": "Build: place tower", "keys": [KEY_F], "joy": [JOY_BUTTON_A], "axes": []},
	{"id": "upgrade_1", "label": "Build: upgrade path 1", "keys": [KEY_Q], "joy": [JOY_BUTTON_X], "axes": []},
	{"id": "upgrade_2", "label": "Build: upgrade path 2", "keys": [KEY_E], "joy": [JOY_BUTTON_Y], "axes": []},
	{"id": "upgrade_3", "label": "Build: upgrade path 3", "keys": [KEY_T], "joy": [JOY_BUTTON_RIGHT_STICK], "axes": []},
	{"id": "target", "label": "Build: tower target mode", "keys": [KEY_B], "joy": [], "axes": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	{"id": "sell", "label": "Build: sell tower", "keys": [KEY_X], "joy": [JOY_BUTTON_B], "axes": []},
	{"id": "prev_tower", "label": "Build: previous tower type", "keys": [KEY_Z], "joy": [JOY_BUTTON_LEFT_SHOULDER], "axes": []},
	{"id": "next_tower", "label": "Build: next tower type", "keys": [KEY_C, KEY_TAB], "joy": [JOY_BUTTON_RIGHT_SHOULDER], "axes": []},
	{"id": "reroll", "label": "Augments: reroll", "keys": [KEY_R], "joy": [JOY_BUTTON_Y], "axes": []},
	{"id": "freeze", "label": "Augments: freeze card", "keys": [KEY_F], "joy": [JOY_BUTTON_X], "axes": []},
	{"id": "speed", "label": "Game speed x1 / x2", "keys": [KEY_G], "joy": [JOY_BUTTON_RIGHT_STICK], "axes": []},
	{"id": "pause", "label": "Pause / menu", "keys": [KEY_ESCAPE, KEY_P], "joy": [JOY_BUTTON_START], "axes": []},
	{"id": "show_ranges", "label": "Hold: show attack ranges", "keys": [KEY_ALT], "joy": [], "axes": []},
	{"id": "mute", "label": "Mute", "keys": [KEY_M], "joy": [], "axes": []},
	{"id": "debug", "label": "Debug overlay", "keys": [KEY_F3], "joy": [], "axes": []},
	{"id": "profiler", "label": "Profiler overlay", "keys": [KEY_F9], "joy": [], "axes": []},
	{"id": "profiler_report", "label": "Profiler: save report", "keys": [KEY_F10], "joy": [], "axes": []},
]
## Fixed (not rebindable) actions.
const FIXED := {
	"restart": [KEY_R],
	"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3], "slot_4": [KEY_4], "slot_5": [KEY_5],
	"slot_6": [KEY_6], "slot_7": [KEY_7], "slot_8": [KEY_8],
}

var bindings: Dictionary = {}     # action id -> Array of keycodes (keyboard only)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	reset_bindings()
	_migrate_old_user_dir()
	load_settings()
	apply()


func reset_bindings() -> void:
	rebind_note = ""
	bindings.clear()
	for a: Dictionary in ACTIONS:
		bindings[a["id"]] = (a["keys"] as Array).duplicate()


func action_label(id: String) -> String:
	for a: Dictionary in ACTIONS:
		if a["id"] == id:
			return String(a["label"])
	return id


func key_text(id: String) -> String:
	var parts: Array[String] = []
	for k: int in bindings.get(id, []):
		parts.append(OS.get_keycode_string(k))
	return " / ".join(parts) if not parts.is_empty() else "-"


## Primary key name, for on-screen hints ("Q", "Enter"...).
func key_hint(id: String) -> String:
	var arr: Array = bindings.get(id, FIXED.get(id, []))
	if arr.is_empty():
		return "?"
	return OS.get_keycode_string(int(arr[0]))


## Actions that are only read in one part of the game. Keys may be shared across contexts
## (R rerolls in a draft and nothing else uses it there), but not inside one.
static func _context(id: String) -> String:
	if id in ["place", "upgrade_1", "upgrade_2", "upgrade_3", "target", "sell", "prev_tower", "next_tower", "start", "contract"]:
		return "build"
	if id == "reroll" or id == "freeze":
		return "draft"
	if id == "jump" or id == "dash":
		return "wave"
	return "any"


func rebind(id: String, keycode: int) -> void:
	# 0.7: a key can only do one thing at a time. Take it off any other action that is
	# active in the same part of the game and say so on the Controls screen.
	rebind_note = ""
	var moved: Array[String] = []
	for other: String in bindings.keys():
		if other == id or not (bindings[other] as Array).has(keycode):
			continue
		var c1: String = _context(id)
		var c2: String = _context(other)
		if c1 == c2 or c1 == "any" or c2 == "any":
			(bindings[other] as Array).erase(keycode)
			moved.append(action_label(other))
	if not moved.is_empty():
		rebind_note = "%s moved here from: %s" % [OS.get_keycode_string(keycode), ", ".join(moved)]
	bindings[id] = [keycode]
	apply_input_map()
	save_settings()


var _window_checked := false


func apply() -> void:
	apply_input_map()
	if not _window_checked and DisplayServer.get_name() != "headless":
		_window_checked = true
		# 0.9: the default window is 1708x960 (HD art = exact 2x2 pixels). Smaller screens get 1280x720.
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		if usable.size.x < 1728 or usable.size.y < 1000:
			DisplayServer.window_set_size(Vector2i(1280, 720))
			DisplayServer.window_set_position(usable.position + (usable.size - Vector2i(1280, 720)) / 2)
	ensure_buses()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), bus_db("sfx"))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sfx_volume <= 0.001)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), music_volume <= 0.001)
	if DisplayServer.get_name() != "headless":
		var want: int = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


## Creates the "Music" and "SFX" buses (children of Master) once. Music gets a low-pass filter that
## the Music director sweeps between the build phase (muffled) and a wave (open).
func ensure_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Music")
		AudioServer.set_bus_send(i, "Master")
		var lpf: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, lpf)
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var j: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, "SFX")
		AudioServer.set_bus_send(j, "Master")


## Slider value (0..1) of "music" or "sfx" as bus gain in dB.
func bus_db(which: String) -> float:
	var v: float = music_volume if which == "music" else sfx_volume
	return linear_to_db(maxf(v, 0.0001))


func apply_input_map() -> void:
	for a: Dictionary in ACTIONS:
		var id: String = a["id"]
		if InputMap.has_action(id):
			InputMap.erase_action(id)
		InputMap.add_action(id, 0.35)
		for k: int in bindings.get(id, a["keys"]):
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(id, ev)
		for b: int in a["joy"]:
			var jb: InputEventJoypadButton = InputEventJoypadButton.new()
			jb.button_index = b as JoyButton
			InputMap.action_add_event(id, jb)
		for ax: Array in a["axes"]:
			var jm: InputEventJoypadMotion = InputEventJoypadMotion.new()
			jm.axis = int(ax[0]) as JoyAxis
			jm.axis_value = float(ax[1])
			InputMap.action_add_event(id, jm)
	for id: String in FIXED.keys():
		if InputMap.has_action(id):
			InputMap.erase_action(id)
		InputMap.add_action(id)
		for k: int in FIXED[id]:
			var ev2: InputEventKey = InputEventKey.new()
			ev2.physical_keycode = k as Key
			InputMap.action_add_event(id, ev2)


func load_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	volume = clampf(float(cf.get_value("audio", "volume", volume)), 0.0, 1.0)
	music_volume = clampf(float(cf.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cf.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	fullscreen = bool(cf.get_value("display", "fullscreen", fullscreen))
	screen_shake = bool(cf.get_value("juice", "screen_shake", screen_shake))
	damage_numbers = bool(cf.get_value("juice", "damage_numbers", damage_numbers))
	hit_stop = bool(cf.get_value("juice", "hit_stop", hit_stop))
	route_arrow = bool(cf.get_value("juice", "route_arrow", route_arrow))
	debug_overlay = bool(cf.get_value("debug", "overlay", debug_overlay))
	game_speed = clampi(int(cf.get_value("play", "game_speed", game_speed)), 1, 2)
	map = String(cf.get_value("play", "map", map))
	records = cf.get_value("play", "records", {}) as Dictionary
	character = String(cf.get_value("play", "character", character))
	for a: Dictionary in ACTIONS:
		var id: String = a["id"]
		if cf.has_section_key("keys", id):
			var arr: Array = cf.get_value("keys", id, [])
			bindings[id] = arr   # may be empty when its key was given to another action
	# Pre-hop saves could bind Space to Dash or to another wave action.
	if not cf.has_section_key("keys", "jump"):
		(bindings["dash"] as Array).erase(KEY_SPACE)
		for id: String in bindings:
			if id != "jump" and (_context(id) in ["any", "wave"]) and (bindings[id] as Array).has(KEY_SPACE):
				(bindings["jump"] as Array).clear()
				break


## The game was called "Relay Run" until the rename to chud-run, and Godot keeps user data in a
## folder named after the game. Copy the old settings and saved run over once so nothing is lost.
func _migrate_old_user_dir() -> void:
	var here: String = OS.get_user_data_dir()
	var old: String = here.get_base_dir().path_join("Relay Run")
	if here.get_file() == "Relay Run" or not DirAccess.dir_exists_absolute(old):
		return
	for f: String in ["settings.cfg", "run_save.json"]:
		var dst: String = here.path_join(f)
		if not FileAccess.file_exists(dst) and FileAccess.file_exists(old.path_join(f)):
			DirAccess.make_dir_recursive_absolute(here)
			DirAccess.copy_absolute(old.path_join(f), dst)


func save_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("audio", "volume", volume)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("display", "fullscreen", fullscreen)
	cf.set_value("juice", "screen_shake", screen_shake)
	cf.set_value("juice", "damage_numbers", damage_numbers)
	cf.set_value("juice", "hit_stop", hit_stop)
	cf.set_value("juice", "route_arrow", route_arrow)
	cf.set_value("debug", "overlay", debug_overlay)
	cf.set_value("play", "game_speed", game_speed)
	cf.set_value("play", "map", map)
	cf.set_value("play", "records", records)
	cf.set_value("play", "character", character)
	for id: String in bindings.keys():
		cf.set_value("keys", id, bindings[id])
	cf.save(PATH)


func reset_to_defaults() -> void:
	volume = 0.8
	music_volume = 0.7
	sfx_volume = 0.9
	fullscreen = false
	screen_shake = true
	damage_numbers = true
	hit_stop = true
	route_arrow = true
	debug_overlay = false
	game_speed = 1
	rebind_note = ""
	reset_bindings()
	apply()
	save_settings()
