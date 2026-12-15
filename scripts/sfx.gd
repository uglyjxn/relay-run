extends Node
## Sound bank (autoload "Sfx"). Since alpha 0.8 every effect is an original WAV made by
## tools/audio/ (procedurally synthesised, no samples). Variants named <name>_2.wav, <name>_3.wav
## are picked at random, and every play gets a small random pitch so repeated sounds never feel stale.
## All effects play on the "SFX" bus (see Settings.ensure_buses).

const DIR := "res://audio/sfx/"
const VOICES := 32

## Every sound the game can play. Missing files are skipped silently.
const NAMES: Array[String] = [
	"hit", "kill", "elite_kill", "shoot", "pulse", "zap", "lob", "thump", "boom", "slam", "mark_pop", "swoop",
	"heal", "core_hit", "hurt", "dash", "hop", "hop_land", "coin", "pick", "ui_click", "ui_hover", "place", "remove", "sell",
	"upgrade", "denied", "ready", "relay", "special_ballista", "special_bell", "special_mortar", "special_coil",
	"wave_start", "wave_clear", "boss_intro", "boss_roar", "boss_kill", "victory", "defeat",
	# 0.15 polish
	"zone_enter", "lantern_plant", "lantern_fire", "bash", "static_full", "thunder_run", "chalk_split",
	"brood_pop", "sapper_fuse", "glimmer", "card_deal", "reroll", "reveal_rare", "reveal_mythic", "set_bonus",
	"heartbeat", "sting_elite", "sting_final",
]

## Per-sound mix trims in dB. Frequent sounds sit lower so big moments stand out.
const TRIM := {
	"shoot": -9.0, "zap": -9.0, "pulse": -7.0, "lob": -6.0, "hit": -5.0, "kill": -3.0, "mark_pop": -6.0,
	"coin": -5.0, "swoop": -6.0, "heal": -6.0, "ui_hover": -8.0, "ui_click": -3.0, "pick": -3.0, "thump": -4.0,
	"ready": -4.0, "dash": -3.0, "zone_enter": -6.0, "chalk_split": -8.0, "card_deal": -4.0, "glimmer": -6.0,
	"heartbeat": -2.0, "sapper_fuse": -4.0,
}

## Random pitch spread per play (1.0 = none). Repeating sounds get more.
const SPREAD := {
	"hit": 1.12, "kill": 1.08, "shoot": 1.08, "zap": 1.12, "thump": 1.08, "lob": 1.05, "mark_pop": 1.06,
	"swoop": 1.1, "place": 1.04, "ui_click": 1.03, "ui_hover": 1.03, "hurt": 1.05, "boom": 1.05,
}

## 0.44 Last Stand sound bank: recorded CC0 sounds cut and levelled by tools/audio/cc0/build_ls.py.
## While Last Stand runs, a name found in DIR_LS plays from there (levels baked in, no TRIM);
## everything else falls back to the old bank. LS_ONLY names exist only in the Last Stand bank.
const DIR_LS := "res://audio/sfx_ls/"
const LS_ONLY: Array[String] = [
	"shot_ballista", "shot_bell", "shot_mortar", "shot_coil", "shot_prism", "shot_spore", "shot_winch", "shot_cds",
	"lens_tick", "tower_hit", "tower_wreck",
]
const SPREAD_LS := {
	"hit": 1.1, "kill": 1.08, "elite_kill": 1.04, "coin": 1.04, "lens_tick": 1.05, "tower_hit": 1.08,
	"shot_ballista": 1.06, "shot_bell": 1.03, "shot_mortar": 1.05, "shot_coil": 1.08, "shot_prism": 1.05,
	"shot_spore": 1.08, "shot_winch": 1.06, "shot_cds": 1.06, "thump": 1.06, "swoop": 1.08, "zap": 1.08,
	"lob": 1.05, "boom": 1.04, "slam": 1.05, "bash": 1.06, "ui_click": 1.03, "ui_hover": 1.03, "place": 1.04,
}

## Smart mixing (0.44, jan: "readable, no earrape"). The same sound stacked inside STACK_WINDOW gets
## quieter per extra copy, each name has a voice cap (the oldest copy is cut), and a BIG sound ducks the
## small ones for a moment so specials, boss and wave cues always cut through. A limiter sits on the SFX bus.
const STACK_WINDOW := 0.12
const STACK_DB := 2.5
const STACK_MIN_DB := -9.0
const MAX_SAME_DEFAULT := 4
const MAX_SAME := {"hit": 3, "kill": 4, "coin": 3, "lens_tick": 2, "tower_hit": 3, "ui_hover": 1}
const BIG: Array[String] = [
	"special_ballista", "special_bell", "special_mortar", "special_coil", "boss_intro", "boss_roar", "boss_kill",
	"wave_start", "wave_clear", "victory", "defeat", "set_bonus", "core_hit", "tower_wreck", "elite_kill",
	"sting_elite", "sting_final",
]
const DUCK_DB := -5.0
const DUCK_HOLD := 0.18
const DUCK_RELEASE := 0.35   # seconds back to 0 dB
const SMALL_BUS := "SFXSmall"

## Coins collected close together climb in pitch (one scale step each, up to an octave).
const COIN_STEPS: Array[float] = [0.0, 2.0, 4.0, 5.0, 7.0, 9.0, 11.0, 12.0]
const COIN_CHAIN_GAP := 0.45

var streams := {}
var streams_ls := {}
var players: Array[AudioStreamPlayer] = []
var _next := 0
var last_player: AudioStreamPlayer = null
var _voice_name: Array[String] = []
var _voice_t: Array[float] = []
var _stack := {}           # name -> [count, first time]
var _duck_until := -10.0
var _duck_db := 0.0
var _last_play := {}
var _coin_chain := 0
var _coin_last := -10.0
var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_buses()
	_ensure_mix_buses()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
		_voice_name.append("")
		_voice_t.append(-10.0)
	for sname in NAMES:
		_load(sname)
	for sname: String in NAMES + LS_ONLY:
		_load_ls(sname)
	# Every button in every menu clicks; hovering a button ticks softly.
	get_tree().node_added.connect(_on_node_added)


func _load(sname: String) -> void:
	var s: AudioStream = _bank_stream(DIR, sname, SPREAD)
	if s != null:
		streams[sname] = s


func _load_ls(sname: String) -> void:
	var s: AudioStream = _bank_stream(DIR_LS, sname, SPREAD_LS)
	if s != null:
		streams_ls[sname] = s


## Variants <name>.wav, <name>_2.wav ... <name>_6.wav become one randomizer.
func _bank_stream(dir: String, sname: String, spread: Dictionary) -> AudioStream:
	var variants: Array[AudioStream] = []
	for suffix: String in ["", "_2", "_3", "_4", "_5", "_6"]:
		var path := dir + sname + suffix + ".wav"
		if ResourceLoader.exists(path):
			variants.append(load(path) as AudioStream)
	if variants.is_empty():
		return null
	if variants.size() == 1 and not spread.has(sname):
		return variants[0]
	var r := AudioStreamRandomizer.new()
	r.random_pitch = float(spread.get(sname, 1.0))
	r.random_volume_offset_db = 1.0 if spread.has(sname) else 0.0
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS if variants.size() > 2 else AudioStreamRandomizer.PLAYBACK_RANDOM
	for v: AudioStream in variants:
		r.add_stream(-1, v)
	return r


## "SFXSmall" (everything that is not BIG) feeds "SFX"; "SFX" gets a limiter so stacks never clip.
func _ensure_mix_buses() -> void:
	var sfx_i: int = AudioServer.get_bus_index("SFX")
	if sfx_i != -1 and AudioServer.get_bus_effect_count(sfx_i) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		lim.pre_gain_db = 0.0
		AudioServer.add_bus_effect(sfx_i, lim)
	if AudioServer.get_bus_index(SMALL_BUS) == -1:
		AudioServer.add_bus()
		var k: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(k, SMALL_BUS)
		AudioServer.set_bus_send(k, "SFX")


## Last Stand plays from its own bank where it has the sound.
func _ls_on() -> bool:
	return Balance.MODE == "stand"


func _stream_for(sname: String) -> AudioStream:
	if _ls_on() and streams_ls.has(sname):
		return streams_ls[sname]
	return streams.get(sname, null)


func has_sound(sname: String) -> bool:
	return streams.has(sname) or (_ls_on() and streams_ls.has(sname))


## Play a sound; `min_gap` throttles spammy sounds such as hits.
func play(sname: String, pitch := 1.0, min_gap := 0.03) -> void:
	if muted:
		return
	var stream: AudioStream = _stream_for(sname)
	if stream == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _last_play.has(sname) and now - _last_play[sname] < min_gap:
		return
	_last_play[sname] = now
	if sname == "coin":
		_coin_chain = _coin_chain + 1 if now - _coin_last < COIN_CHAIN_GAP else 0
		_coin_last = now
		pitch *= pow(2.0, COIN_STEPS[mini(_coin_chain, COIN_STEPS.size() - 1)] / 12.0)
	var ls: bool = _ls_on() and streams_ls.has(sname)
	var gain: float = 0.0 if ls else float(TRIM.get(sname, 0.0))
	# Stacking: every extra copy inside the window is a little quieter.
	var st: Array = _stack.get(sname, [0, -10.0])
	if now - float(st[1]) > STACK_WINDOW:
		st = [0, now]
	st[0] = int(st[0]) + 1
	_stack[sname] = st
	gain += maxf(STACK_MIN_DB, -STACK_DB * float(int(st[0]) - 1))
	var big: bool = sname in BIG
	if big:
		_duck_until = now + DUCK_HOLD
	var i: int = _pick_voice(sname, now)
	var p := players[i]
	p.stop()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = gain
	p.bus = "SFX" if big else SMALL_BUS
	_voice_name[i] = sname
	_voice_t[i] = now
	last_player = p
	p.play()


## A free voice, else the oldest copy of this sound when it hit its cap, else the oldest small sound.
func _pick_voice(sname: String, now: float) -> int:
	var cap: int = int(MAX_SAME.get(sname, MAX_SAME_DEFAULT))
	var same := 0
	var oldest_same := -1
	for i in VOICES:
		if players[i].playing and _voice_name[i] == sname:
			same += 1
			if oldest_same == -1 or _voice_t[i] < _voice_t[oldest_same]:
				oldest_same = i
	if same >= cap and oldest_same != -1:
		return oldest_same
	for k in VOICES:
		var i: int = (_next + k) % VOICES
		if not players[i].playing:
			_next = (i + 1) % VOICES
			return i
	var oldest := -1
	for i in VOICES:
		if _voice_name[i] in BIG:
			continue
		if oldest == -1 or _voice_t[i] < _voice_t[oldest]:
			oldest = i
	if oldest == -1:
		oldest = _next
	_next = (oldest + 1) % VOICES
	return oldest


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var target: float = DUCK_DB if now < _duck_until else 0.0
	if target < _duck_db:
		_duck_db = target
	else:
		_duck_db = minf(0.0, _duck_db + absf(DUCK_DB) * delta / DUCK_RELEASE)
	var k: int = AudioServer.get_bus_index(SMALL_BUS)
	if k != -1:
		AudioServer.set_bus_volume_db(k, _duck_db)


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		b.pressed.connect(func() -> void: play("ui_click", 1.0, 0.02))
		b.mouse_entered.connect(func() -> void: play("ui_hover", 1.0, 0.04))
