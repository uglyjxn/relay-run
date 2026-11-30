extends Node
## Tiny procedural sound bank: every effect is synthesised at startup, no audio files.

const RATE := 22050
const VOICES := 12

var streams := {}
var players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}
var muted := false


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)
	# name: [wave, f_start, f_end, duration, volume, noise_mix]
	_make("shoot", "square", 880, 520, 0.06, 0.18, 0.0)
	_make("hit", "noise", 300, 120, 0.05, 0.22, 1.0)
	_make("kill", "square", 420, 90, 0.12, 0.25, 0.4)
	_make("pulse", "sine", 330, 300, 0.25, 0.20, 0.0)
	_make("zap", "saw", 1400, 600, 0.07, 0.15, 0.3)
	_make("thump", "noise", 160, 60, 0.18, 0.35, 0.8)
	_make("lob", "sine", 240, 520, 0.15, 0.15, 0.0)
	_make("special_ballista", "square", 220, 880, 0.22, 0.30, 0.1)
	_make("special_bell", "bell", 660, 660, 0.7, 0.35, 0.0)
	_make("special_mortar", "square", 180, 360, 0.25, 0.30, 0.2)
	_make("special_coil", "saw", 2000, 300, 0.35, 0.28, 0.4)
	_make("boom", "noise", 120, 40, 0.45, 0.50, 0.9)
	_make("mark_pop", "square", 1200, 1500, 0.08, 0.22, 0.0)
	_make("denied", "square", 140, 110, 0.12, 0.18, 0.0)
	_make("ready", "sine", 990, 1320, 0.12, 0.16, 0.0)
	_make("dash", "noise", 900, 2000, 0.12, 0.16, 0.7)
	_make("hurt", "square", 300, 80, 0.25, 0.35, 0.3)
	_make("core_hit", "square", 110, 70, 0.15, 0.25, 0.5)
	_make("place", "square", 520, 780, 0.08, 0.22, 0.0)
	_make("remove", "square", 520, 260, 0.08, 0.20, 0.0)
	_make("pick", "sine", 660, 990, 0.2, 0.25, 0.0)
	_make("coin", "sine", 1320, 1760, 0.07, 0.16, 0.0)
	_make("wave_start", "square", 330, 660, 0.35, 0.25, 0.0)
	_make("wave_clear", "sine", 520, 1040, 0.45, 0.28, 0.0)
	_make("relay", "sine", 1320, 1980, 0.25, 0.25, 0.0)
	_make("victory", "square", 440, 1320, 0.9, 0.28, 0.0)
	_make("defeat", "saw", 300, 60, 1.0, 0.30, 0.2)
	_make("upgrade", "square", 440, 1100, 0.22, 0.24, 0.0)
	_make("sell", "sine", 990, 660, 0.18, 0.22, 0.0)
	_make("slam", "noise", 90, 30, 0.6, 0.55, 0.85)
	_make("heal", "sine", 660, 990, 0.25, 0.14, 0.0)
	_make("swoop", "noise", 1600, 500, 0.2, 0.16, 0.6)
	_make("elite_kill", "square", 660, 1320, 0.3, 0.26, 0.1)


func _make(sname: String, wave: String, f0: float, f1: float, dur: float, vol: float, noise_mix: float) -> void:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sname)
	var noise_hold := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += f / RATE
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"saw":
				s = fmod(phase, 1.0) * 2.0 - 1.0
			"sine":
				s = sin(phase * TAU)
			"bell":
				s = sin(phase * TAU) * 0.6 + sin(phase * TAU * 2.76) * 0.3 + sin(phase * TAU * 5.4) * 0.1
			"noise":
				s = 0.0
		if noise_mix > 0.0:
			# sample-and-hold noise pitched by f
			if fmod(phase, 1.0) < f / RATE or i == 0:
				noise_hold = rng.randf_range(-1.0, 1.0)
			s = lerpf(s, noise_hold, noise_mix)
		var env := minf(1.0, t * 40.0) * pow(1.0 - t, 1.6)
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = data
	streams[sname] = st


## Play a sound; `min_gap` throttles spammy sounds such as hits.
func play(sname: String, pitch := 1.0, min_gap := 0.03) -> void:
	if muted or not streams.has(sname):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _last_play.has(sname) and now - _last_play[sname] < min_gap:
		return
	_last_play[sname] = now
	var p := players[_next]
	_next = (_next + 1) % VOICES
	p.stream = streams[sname]
	p.pitch_scale = pitch
	p.play()
