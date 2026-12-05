class_name Bench
extends Node
## 0.23 benchmark (title menu -> Benchmark, or `chud-run.exe -- --bench`). A fixed, seeded stress
## test of the case that lagged: Chuddy laying chalk while running a loop through five maxed
## Ballistas (Storm Volley 3 + Frost 1) against a steady stream of tough foes.
##   phase 1  (20 s): towers + Chalk Line only
##   phase 2  (20 s): + Splinter Bolts, Hail of Bolts and Thick Chalk (even more bolts)
## The last 10 s of each phase are measured. The result is shown on screen, saved to
## user://profiler/benchmark_<time>.txt and copied to the clipboard. The run save is never touched.
## V-sync is off while it runs, so the numbers show what a frame costs (not the monitor cap).
## Command-line extras: --bench-quit (quit when done), --bench-log (print a state checksum every
## second and mute the sound; with --fixed-fps 60 two runs of the same build print the same lines).

static var pending: bool = false   # start the benchmark when the game scene loads
static var running: bool = false

const SEED: int = 2312
const PHASE_TIME: float = 20.0
const SPOTS: Array[Vector2] = [Vector2(180, 230), Vector2(264, 140), Vector2(376, 232), Vector2(470, 150), Vector2(180, 150)]
const ROUTE: Array[int] = [0, 4, 1, 3, 2]   # tower visiting order: long crossings over the lane
const FOES: Array[String] = ["grunt", "grunt", "heavy", "darter", "grunt", "mender", "harrier", "grunt"]
const HP_MULT: float = 6.0
const SPAWN_EVERY: float = 1.0 / 6.0   # seconds between spawns (time-based, so any frame rate gets the same fight)
const MAX_FOES: int = 90

var game: Game
var frame: int = 0
var phase: int = 0
var t: float = 0.0
var route_i: int = 0
var leg_t: float = 0.0
var spawn_t: float = 0.0
var measure_from: int = -1
var spawn_i: int = 0
var results: Array[String] = []
var summary: Array[Dictionary] = []   # per phase {fps, low1, avg, p95, worst}
var checks: PackedStringArray = []
var done: bool = false
var report_path: String = ""
var quit_when_done: bool = false
var log_states: bool = false
var _canvas: CanvasLayer
var _vsync: int = -1
var _view: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a == "--bench-quit":
			quit_when_done = true
		if a == "--bench-log":
			log_states = true
			Sfx.muted = true   # sound variants draw from the global RNG at wall-clock-throttled times
	_canvas = CanvasLayer.new()
	_canvas.layer = 31
	add_child(_canvas)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_view)
	_canvas.add_child(_view)


func start() -> void:
	pending = false
	running = true
	SaveGame.disabled = true
	if DisplayServer.get_name() != "headless":
		_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # measure real frame cost, not the 60 Hz cap
	game.rng.seed = SEED
	seed(SEED)
	game.game_speed = 1
	game.forced_augment = ""
	game._start_run()
	for p: Vector2 in SPOTS:
		var tw: Tower = game._create_tower("ballista", p)
		tw.set_level(0, 3)
		tw.set_level(1, 1)
	game.player.position = SPOTS[ROUTE[0]] + Vector2(0, 20)
	game.bot_active = true
	game.start_wave()
	game.spawn_queue.clear()
	game.wave_alive_cap = 0
	var dummy: Enemy = game._spawn("heavy", 0)   # keeps the wave running: far away, frozen, unkillable
	dummy.position = Vector2(630, 345)
	dummy.stun_t = 1.0e6
	dummy.max_hp = 1.0e9
	dummy.hp = 1.0e9
	Prof.reset()


func _process(delta: float) -> void:
	if not running:
		_view.queue_redraw()
		return
	if game.state != Game.State.WAVE:
		_finish("the wave ended early (state %d)" % game.state)
		return
	frame += 1
	var dt: float = minf(delta, 1.0 / 30.0)
	t += dt
	game.core_hp = game.core_max()
	game.player.hp = game.player.max_hp
	# the runner loops through the towers' zones, laying chalk across the bolts' paths
	# (a point just below each tower: inside its zone, clear of its body; a blocked leg is skipped after 1.5 s)
	var target: Vector2 = SPOTS[ROUTE[route_i]] + Vector2(0, 16)
	leg_t += dt
	if game.player.position.distance_to(target) < 6.0 or leg_t > 1.5:
		route_i = (route_i + 1) % ROUTE.size()
		leg_t = 0.0
		target = SPOTS[ROUTE[route_i]] + Vector2(0, 16)
	game.bot_move = (target - game.player.position).normalized()
	spawn_t += dt
	while spawn_t >= SPAWN_EVERY:
		spawn_t -= SPAWN_EVERY
		if game.enemies.size() >= MAX_FOES:
			continue
		var e: Enemy = game._spawn(FOES[spawn_i % FOES.size()], 0)
		spawn_i += 1
		e.max_hp *= HP_MULT
		e.hp = e.max_hp
	if log_states and frame % 60 == 0:
		var line: String = state_line()
		checks.append(line)
		print("[bench] " + line)
	if measure_from < 0 and t >= PHASE_TIME * (phase + 0.5):
		measure_from = frame   # the second half of each phase is measured
	if t >= PHASE_TIME * (phase + 1):
		_end_phase()
		measure_from = -1
	_view.queue_redraw()


## A short fingerprint of the simulation (seeded replays must match it exactly).
func state_line() -> String:
	var hp: float = 0.0
	var pos: Vector2 = Vector2.ZERO
	for e: Enemy in game.enemies:
		hp += e.hp if e.hp < 1.0e8 else 0.0
		pos += e.position
	# randi() probes the global RNG (log mode only): any change in how many random numbers were drawn shows up
	return "f%d foes %d bolts %d dmg %.2f kills %d hp %.2f pos %.2f,%.2f runner %.2f,%.2f gold %d sparks %d rng %d/%d" % [frame, game.enemies.size(), game.bolts.size(),
		game.damage_total(), int(game.stats["kills"]), hp, pos.x, pos.y, game.player.position.x, game.player.position.y, game.gold,
		game.fx.sparks.size(), game.rng.state, randi()]


func _end_phase() -> void:
	var n: int = mini(frame - measure_from, Prof.HIST)
	var title: String = ["phase 1: 5 maxed Ballistas + Chalk Line", "phase 2: + Splinter Bolts, Hail of Bolts, Thick Chalk"][phase]
	results.append(Prof.report(title + " (last %.0f s, %d frames)" % [PHASE_TIME * 0.5, n], n))
	var fs: Dictionary = Prof.fps_stats(Prof.series(&"frame", n))
	var ms: Dictionary = fs["ms"]
	summary.append({"name": title, "fps": fs["fps"], "low1": fs["low1"], "avg": ms["avg"], "p95": ms["p95"], "worst": ms["max"],
		"bolts": Prof.count_peak("bolts", n), "foes": Prof.count_peak("foes", n)})
	phase += 1
	if phase == 1:
		for id: String in ["splinter_bolts", "hail_of_bolts", "thick_chalk"]:
			game.aug.add(id)
	if phase >= 2:
		_finish("")


func _finish(problem: String) -> void:
	running = false
	done = true
	game.bot_active = false
	game.bot_move = Vector2.ZERO
	game.paused = true
	var extra: String = "\n".join(PackedStringArray(results))
	if problem != "":
		extra = "PROBLEM: " + problem + "\n" + extra
	if not checks.is_empty():
		extra += "\nstate checksum %d over %d lines\n" % [hash("\n".join(checks)), checks.size()]
	var head: PackedStringArray = ["BENCHMARK SUMMARY"]
	for s: Dictionary in summary:
		head.append("%s: avg %.1f fps, 1%% low %.1f fps, frame avg %.2f ms, p95 %.2f ms, worst %.2f ms, peak %d bolts / %d foes" % [s["name"], s["fps"], s["low1"], s["avg"], s["p95"], s["worst"], s["bolts"], s["foes"]])
	report_path = Prof.save_report("benchmark", mini(frame - measure_from, Prof.HIST), "\n".join(head) + "\n\n" + extra, "benchmark")
	if _vsync >= 0:   # after the report, so it says v-sync was off for the measurement
		DisplayServer.window_set_vsync_mode(_vsync as DisplayServer.VSyncMode)
	if quit_when_done:
		get_tree().quit(0 if problem == "" else 1)


func _input(event: InputEvent) -> void:
	if not (running or done):
		return
	var leave: bool = false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k: Key = (event as InputEventKey).keycode
		if k == KEY_F9 or k == KEY_F10:
			return
		leave = done or k == KEY_ESCAPE
	elif done and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		leave = true
	elif done and event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		leave = true
	if leave:
		get_viewport().set_input_as_handled()
		if running and _vsync >= 0:
			DisplayServer.window_set_vsync_mode(_vsync as DisplayServer.VSyncMode)
		running = false
		SaveGame.disabled = false
		game.quit_to_title(false)
	elif running:
		get_viewport().set_input_as_handled()   # the runner is scripted: no player input during the test


func _draw_view() -> void:
	if done:
		var r: Rect2 = Rect2(60, 70, 520, 150)
		_view.draw_rect(r, Color(0.04, 0.03, 0.06, 0.92))
		_view.draw_rect(r, Color("ffd35a"), false, 1.0)
		Hud.text(_view, r.position + Vector2(10, 16), "BENCHMARK DONE", 10, Color("ffd35a"))
		var y: float = r.position.y + 34.0
		for s: Dictionary in summary:
			Hud.text(_view, Vector2(r.position.x + 10, y), String(s["name"]), 8, Color("9ff0ff"))
			y += 11.0
			Hud.text(_view, Vector2(r.position.x + 18, y), "%.0f fps avg   %.0f fps 1%% low   frame %.1f ms avg / %.1f p95 / %.1f worst   peak %d bolts, %d foes" % [s["fps"], s["low1"], s["avg"], s["p95"], s["worst"], s["bolts"], s["foes"]], 8, Color("e8e0d0"))
			y += 15.0
		Hud.text(_view, Vector2(r.position.x + 10, y + 4), "Report copied to the clipboard and saved to:", 7, Color(1, 1, 1, 0.7))
		Hud.text(_view, Vector2(r.position.x + 10, y + 14), report_path, 7, Color(1, 1, 1, 0.7))
		Hud.text(_view, Vector2(r.position.x + 10, r.end.y - 8), "Press any key to return to the title", 7, Color("ffd35a"))
		return
	if running:
		var label: String = "BENCHMARK  phase %d/2  %.0f / %.0f s   Esc stops   F9 profiler" % [phase + 1, t, PHASE_TIME * 2.0]
		_view.draw_rect(Rect2(170, 30, 300, 13), Color(0, 0, 0, 0.6))
		Hud.text(_view, Vector2(320, 40), label, 7, Color("ffd35a"), HORIZONTAL_ALIGNMENT_CENTER, -1.0)
