class_name Prof
extends Node
## 0.23 in-game profiler. F9 shows the overlay (FPS, frame-time graph, 1% lows, counts and the
## time each game system takes per frame), F10 saves a text report to user://profiler/ and copies it
## to the clipboard. Title menu -> Benchmark runs the scripted stress test in scripts/bench.gd.
## Timing always runs (a few microseconds a frame), so F10 can also report a slowdown that just happened.
##
## Code marks a system with   Prof.begin(&"bolts") ... Prof.end(&"bolts").
## One node of this class runs first every frame (process_priority) and closes the previous frame.

const HIST: int = 4096           # frames kept for the overlay and the report (about 10 s at 400 fps)
const REPORT_MS: float = 10000.0 # F10 reports the last 10 s
const GRAPH: int = 240           # frames in the overlay graph

static var on: bool = true       # time sections (always: the cost is tiny, and F10 can report the lag that just happened)
static var overlay: bool = false
static var inst: Prof = null

static var _open: Dictionary = {}          # section -> start usec
static var _acc: Dictionary = {}           # section -> usec this frame
## History rings (ms, plain Arrays so they are shared, not copied): "frame" plus every section seen.
static var hist: Dictionary = {}
static var counts: Dictionary = {}         # name -> ring of object counts
static var _i: int = 0
static var filled: int = 0
static var _last_us: int = 0
static var order: Array[StringName] = []   # sections in first-seen order


static func _ring() -> Array:
	var a: Array = []
	a.resize(HIST)
	a.fill(0.0)
	return a


static func begin(k: StringName) -> void:
	if on:
		_open[k] = Time.get_ticks_usec()


static func end(k: StringName) -> void:
	if on:
		_acc[k] = int(_acc.get(k, 0)) + Time.get_ticks_usec() - int(_open.get(k, Time.get_ticks_usec()))


var game: Game = null
var _canvas: CanvasLayer = null
var _view: Control = null


func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000   # first node to process: the frame before has fully ended (draw included)
	_canvas = CanvasLayer.new()
	_canvas.layer = 30
	add_child(_canvas)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_overlay)
	_canvas.add_child(_view)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last_us = Time.get_ticks_usec()
	reset()


static func reset() -> void:
	hist.clear()
	counts.clear()
	_acc.clear()
	_open.clear()
	_i = 0
	filled = 0
	order.clear()
	hist[&"frame"] = _ring()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var frame_ms: float = (now - _last_us) / 1000.0
	_last_us = now
	if on:
		_close_frame(frame_ms)
	_acc.clear()
	if overlay:
		_view.queue_redraw()


func _close_frame(frame_ms: float) -> void:
	(hist[&"frame"] as Array)[_i] = frame_ms
	var vp: RID = get_viewport().get_viewport_rid()
	_acc[&"render cpu"] = int((RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()) * 1000.0)
	for k: StringName in _acc:
		if not hist.has(k):
			hist[k] = _ring()
			order.append(k)
	for k: StringName in hist:
		if k != &"frame":
			(hist[k] as Array)[_i] = int(_acc.get(k, 0)) / 1000.0
	var c: Dictionary = current_counts()
	for k: String in c:
		if not counts.has(k):
			counts[k] = _ring()
		(counts[k] as Array)[_i] = float(c[k])
	_i = (_i + 1) % HIST
	filled = mini(filled + 1, HIST)


## Live object counts (the things that grow with many projectiles).
func current_counts() -> Dictionary:
	var c: Dictionary = {}
	c["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	c["draw calls"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if game == null:
		return c
	c["foes"] = game.enemies.size()
	c["bolts"] = game.bolts.size()
	c["shells"] = game.shells.size()
	c["sparks"] = game.fx.sparks.size()
	c["dust"] = game.fx.puffs.size()
	c["texts"] = game.fx.texts.size()
	c["decals"] = game.fx.decals.size()
	c["chalk"] = game.kit.chalk.size()
	c["coins"] = game.coins.items.size()
	return c


# ------------------------------------------------------------ statistics over the last `n` frames
## Values of a ring, oldest first, last n frames.
static func series(key: StringName, n: int = HIST) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not hist.has(key):
		return out
	var arr: Array = hist[key]
	n = mini(n, filled)
	for j in n:
		out.append(arr[posmod(_i - n + j, HIST)])
	return out


## How many of the latest frames add up to `ms` milliseconds (at most HIST).
static func frames_in(ms: float) -> int:
	var arr: Array = hist[&"frame"]
	var total: float = 0.0
	var n: int = 0
	while n < filled and total < ms:
		total += float(arr[posmod(_i - 1 - n, HIST)])
		n += 1
	return n


static func stats_of(v: PackedFloat32Array) -> Dictionary:
	if v.is_empty():
		return {"avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s: PackedFloat32Array = v.duplicate()
	s.sort()
	var total: float = 0.0
	for x: float in s:
		total += x
	return {"avg": total / s.size(), "p50": s[int(s.size() * 0.5)], "p95": s[mini(s.size() - 1, int(s.size() * 0.95))],
		"p99": s[mini(s.size() - 1, int(s.size() * 0.99))], "max": s[s.size() - 1]}


## FPS figures from frame times: average fps and the "1% low" (fps of the slowest 1% of frames).
static func fps_stats(frames: PackedFloat32Array) -> Dictionary:
	var st: Dictionary = stats_of(frames)
	var s: PackedFloat32Array = frames.duplicate()
	s.sort()
	var worst: float = 0.0
	var nw: int = maxi(1, s.size() / 100)
	for j in nw:
		worst += s[s.size() - 1 - j] if s.size() > 0 else 0.0
	worst /= nw
	return {"fps": 1000.0 / maxf(0.001, float(st["avg"])), "low1": 1000.0 / maxf(0.001, worst), "ms": st}


static func count_peak(key: String, n: int = HIST) -> int:
	if not counts.has(key):
		return 0
	var arr: Array = counts[key]
	var best: int = 0
	n = mini(n, filled)
	for j in n:
		best = maxi(best, int(arr[posmod(_i - 1 - j, HIST)]))
	return best


static func count_now(key: String) -> int:
	if not counts.has(key) or filled == 0:
		return 0
	return int((counts[key] as Array)[posmod(_i - 1, HIST)])


## Sections sorted by average ms over the last n frames: [{name, avg, p95, max}].
static func section_rows(n: int = HIST) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for k: StringName in order:
		var st: Dictionary = stats_of(series(k, n))
		rows.append({"name": String(k), "avg": st["avg"], "p95": st["p95"], "max": st["max"]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["avg"]) > float(b["avg"]))
	return rows


# ------------------------------------------------------------ report
static func report(title: String, n: int = HIST, extra: String = "") -> String:
	var g: Game = inst.game if inst != null else null
	var lines: PackedStringArray = []
	lines.append("chud-run profiler report: %s" % title)
	lines.append("time %s   version %s   Godot %s" % [Time.get_datetime_string_from_system(), ProjectSettings.get_setting("application/config/version", "?"), Engine.get_version_info()["string"]])
	lines.append("OS %s   GPU %s   CPU %s (%d threads)" % [OS.get_name(), RenderingServer.get_video_adapter_name(), OS.get_processor_name(), OS.get_processor_count()])
	var win: Vector2i = DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	lines.append("window %dx%d   fullscreen %s   vsync %s   numbers %s   shake %s   hit-stop %s" % [win.x, win.y, Settings.fullscreen,
		DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED if DisplayServer.get_name() != "headless" else false,
		Settings.damage_numbers, Settings.screen_shake, Settings.hit_stop])
	if g != null:
		var tw: PackedStringArray = []
		for t: Tower in g.towers:
			tw.append("%s %d-%d-%d" % [t.kind, t.lvl(0), t.lvl(1), t.lvl(2)])
		lines.append("map %s   runner %s   wave %d%s   speed x%d" % [Balance.MAP_ID, g.character, g.wave_index + 1, " (Endless)" if g.endless else "", g.game_speed])
		lines.append("towers: %s" % ", ".join(tw))
		lines.append("augments: %s" % ", ".join(PackedStringArray(g.aug.owned)))
	var frames: PackedFloat32Array = series(&"frame", n)
	var fs: Dictionary = fps_stats(frames)
	var ms: Dictionary = fs["ms"]
	lines.append("")
	lines.append("frames %d   avg %.1f fps   1%% low %.1f fps" % [frames.size(), float(fs["fps"]), float(fs["low1"])])
	lines.append("frame ms   avg %.2f   median %.2f   p95 %.2f   p99 %.2f   worst %.2f" % [ms["avg"], ms["p50"], ms["p95"], ms["p99"], ms["max"]])
	lines.append("")
	lines.append("%-16s %8s %8s %8s" % ["system", "avg ms", "p95 ms", "max ms"])
	for r: Dictionary in section_rows(n):
		lines.append("%-16s %8.2f %8.2f %8.2f" % [r["name"], r["avg"], r["p95"], r["max"]])
	lines.append("")
	var cl: PackedStringArray = []
	for k: String in counts:
		cl.append("%s %d (peak %d)" % [k, count_now(k), count_peak(k, n)])
	lines.append("counts: " + ", ".join(cl))
	if extra != "":
		lines.append("")
		lines.append(extra)
	return "\n".join(lines) + "\n"


## Save a report to user://profiler/ and copy it to the clipboard. Returns the file's OS path.
static func save_report(title: String, n: int = HIST, extra: String = "", file_tag: String = "report") -> String:
	var txt: String = report(title, n, extra)
	DirAccess.make_dir_recursive_absolute("user://profiler")
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = "user://profiler/%s_%s.txt" % [file_tag, stamp]
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(txt)
	print(txt)
	return ProjectSettings.globalize_path(path)


# ------------------------------------------------------------ overlay (F9)
func _draw_overlay() -> void:
	if not overlay:
		return
	var ci: Control = _view
	var r: Rect2 = Rect2(400, 44, 236, 196)
	ci.draw_rect(r, Color(0.03, 0.03, 0.06, 0.82))
	ci.draw_rect(r, Color("9ff0ff"), false, 1.0)
	var x: float = r.position.x + 5.0
	var y: float = r.position.y + 10.0
	var fr: PackedFloat32Array = series(&"frame", 120)
	var fs: Dictionary = fps_stats(fr)
	var ms: Dictionary = fs["ms"]
	Hud.text(ci, Vector2(x, y), "PROFILER  %d fps  1%% low %d  avg %.1f ms  p95 %.1f  worst %.1f" % [roundi(float(fs["fps"])), roundi(float(fs["low1"])), ms["avg"], ms["p95"], ms["max"]], 7, Color("9ff0ff"))
	# frame-time graph: one bar per frame, lines at 16.7 ms (60 fps) and 33.3 ms (30 fps)
	var gr: Rect2 = Rect2(x, y + 4.0, 226.0, 40.0)
	ci.draw_rect(gr, Color(0, 0, 0, 0.5))
	var g: PackedFloat32Array = series(&"frame", GRAPH)
	var scale_ms: float = 50.0
	var bw: float = gr.size.x / GRAPH
	for j in g.size():
		var v: float = g[j]
		var h: float = minf(gr.size.y, v / scale_ms * gr.size.y)
		var col: Color = Color("7ee08a") if v <= 17.5 else (Color("ffd35a") if v <= 34.0 else Color("ff6060"))
		ci.draw_rect(Rect2(gr.position.x + (GRAPH - g.size() + j) * bw, gr.end.y - h, maxf(1.0, bw), h), col)
	for line_ms: float in [16.7, 33.3]:
		var ly: float = gr.end.y - line_ms / scale_ms * gr.size.y
		ci.draw_line(Vector2(gr.position.x, ly), Vector2(gr.end.x, ly), Color(1, 1, 1, 0.3), 1.0)
	Hud.text(ci, Vector2(gr.end.x - 30, gr.position.y + 8), "50 ms", 6, Color(1, 1, 1, 0.5))
	y = gr.end.y + 10.0
	# counts
	var keys: Array[String] = ["foes", "bolts", "shells", "sparks", "dust", "texts", "decals", "chalk", "nodes", "draw calls"]
	var line: String = ""
	var col_i: int = 0
	for k: String in keys:
		if not counts.has(k):
			continue
		line += "%s %d  " % [k, count_now(k)]
		col_i += 1
		if col_i == 5:
			Hud.text(ci, Vector2(x, y), line, 7, Color("e8e0d0"))
			y += 9.0
			line = ""
			col_i = 0
	if line != "":
		Hud.text(ci, Vector2(x, y), line, 7, Color("e8e0d0"))
		y += 9.0
	y += 2.0
	Hud.text(ci, Vector2(x, y), "system (last 2 s)", 7, Color("9ff0ff"))
	Hud.text(ci, Vector2(x + 120, y), "avg ms   max ms", 7, Color("9ff0ff"))
	y += 9.0
	var rows: Array[Dictionary] = section_rows(120)
	for j in mini(rows.size(), 9):
		var rr: Dictionary = rows[j]
		var c: Color = Color("e8e0d0") if float(rr["avg"]) < 2.0 else (Color("ffd35a") if float(rr["avg"]) < 5.0 else Color("ff8070"))
		Hud.text(ci, Vector2(x, y), String(rr["name"]), 7, c)
		Hud.text(ci, Vector2(x + 120, y), "%6.2f   %6.2f" % [rr["avg"], rr["max"]], 7, c)
		y += 9.0
	Hud.text(ci, Vector2(x, r.end.y - 4), "F9 hide   F10 save report (copied to clipboard)", 6, Color(1, 1, 1, 0.55))
