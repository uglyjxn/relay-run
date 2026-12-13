extends Node
## Music director (autoload "Music"), alpha 0.8.
## Watches the running Game and cross-fades between seamless loops made by tools/audio/music.py:
##   title screen -> "menu"; every day-to-night step of the Old Town Square has its own loop
##   (the step's "music" key in arena.tres, else its name in snake_case: noon, golden_hour, dusk,
##   night, night_market, deepest_night); while the boss is alive -> "boss".
## Outside a wave (augment pick, build phase, draft) the Music bus is low-passed and a little quieter,
## so the square sounds "muffled" while you plan and opens up when the wave starts.

const DIR := "res://audio/music/"
const FADE := 2.5               # seconds for a track cross-fade
const FILTER_TIME := 0.8        # seconds for the build <-> wave filter sweep
const OPEN_HZ := 20000.0
const MUFFLED_HZ := 1100.0
const MUFFLED_DB := -4.0
const END_DB := -14.0           # music ducks under the victory/defeat stinger

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _current := ""
var _cache := {}
var _lp: AudioEffectLowPassFilter
var _cutoff := OPEN_HZ
var _duck := 0.0
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_buses()
	_a = _make_player()
	_b = _make_player()
	var bus := AudioServer.get_bus_index("Music")
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectLowPassFilter:
			_lp = AudioServer.get_bus_effect(bus, i) as AudioEffectLowPassFilter


func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	add_child(p)
	return p


func _stream(track: String) -> AudioStream:
	if _cache.has(track):
		return _cache[track]
	var path := DIR + track + ".ogg"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
	_cache[track] = s
	return s


## Cross-fade to `track` ("" = fade out). Does nothing if it is already playing.
func play(track: String, fade := FADE) -> void:
	if track == _current:
		return
	var s: AudioStream = _stream(track) if track != "" else null
	if track != "" and s == null:
		return
	_current = track
	var old := _a
	_a = _b
	_b = old
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	if s != null:
		_a.stream = s
		_a.volume_db = -40.0
		_a.play()
		_tween.tween_property(_a, "volume_db", 0.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _b.playing:
		_tween.tween_property(_b, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tween.chain().tween_callback(_b.stop)


func current() -> String:
	return _current


## Track for the day-to-night step that wave `wi` (0-based) belongs to.
func track_for_wave(wi: int) -> String:
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	if steps.is_empty():
		return "noon"
	var st: Dictionary = steps[Arena.step_for_wave(wi)]
	return String(st.get("music", String(st.get("name", "noon")).to_snake_case()))


func _process(delta: float) -> void:
	var g := _game()
	var want := ""
	var open := true
	var duck := 0.0
	if g == null:
		want = "menu"
	else:
		match g.state:
			Game.State.TITLE:
				want = "menu"
			Game.State.WAVE:
				want = "boss" if g.boss != null and not g.boss.dead else track_for_wave(g.wave_index)
			Game.State.VICTORY, Game.State.DEFEAT:
				want = _current
				duck = END_DB
			_:
				# augment pick, build phase, draft: the next wave's music, muffled
				want = track_for_wave(g.wave_index)
				open = false
		if g.state == Game.State.WAVE and _current == "boss" and g.boss == null:
			want = "boss"   # keep the boss theme until the wave is cleared
		if g.stand_on() and g.state != Game.State.TITLE:
			# 0.39 Last Stand: its own dark loop, the war drums from the boss warning until the rout
			want = _current if want == _current and (g.state == Game.State.VICTORY or g.state == Game.State.DEFEAT) else "stand"
			if g.state == Game.State.WAVE and not g.stand.routed and g.wave_time >= g.stand.boss_at() - 6.0:
				want = "stand_boss"
	play(want)
	# filter + duck follow smoothly (works while the game is paused or sped up)
	var target_hz := OPEN_HZ if open else MUFFLED_HZ
	var k := clampf(delta / FILTER_TIME * 4.0, 0.0, 1.0)
	_cutoff = exp(lerpf(log(_cutoff), log(target_hz), k))
	if _lp:
		_lp.cutoff_hz = _cutoff
	var target_db := duck + (0.0 if open else MUFFLED_DB)
	_duck = lerpf(_duck, target_db, k)
	var mi := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_volume_db(mi, Settings.bus_db("music") + _duck)
	# the Mute key (M) silences music too
	AudioServer.set_bus_mute(mi, Sfx.muted or Settings.music_volume <= 0.001)


func _game() -> Game:
	var s := get_tree().current_scene
	return s as Game if s is Game else null
