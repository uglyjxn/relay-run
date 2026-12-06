extends Node
## Sound bank (autoload "Sfx"). Since alpha 0.8 every effect is an original WAV made by
## tools/audio/ (procedurally synthesised, no samples). Variants named <name>_2.wav, <name>_3.wav
## are picked at random, and every play gets a small random pitch so repeated sounds never feel stale.
## All effects play on the "SFX" bus (see Settings.ensure_buses).

const DIR := "res://audio/sfx/"
const VOICES := 24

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

## Coins collected close together climb in pitch (one scale step each, up to an octave).
const COIN_STEPS: Array[float] = [0.0, 2.0, 4.0, 5.0, 7.0, 9.0, 11.0, 12.0]
const COIN_CHAIN_GAP := 0.45

var streams := {}
var players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}
var _coin_chain := 0
var _coin_last := -10.0
var muted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_buses()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	for sname in NAMES:
		_load(sname)
	# Every button in every menu clicks; hovering a button ticks softly.
	get_tree().node_added.connect(_on_node_added)


func _load(sname: String) -> void:
	var variants: Array[AudioStream] = []
	for suffix: String in ["", "_2", "_3", "_4"]:
		var path := DIR + sname + suffix + ".wav"
		if ResourceLoader.exists(path):
			variants.append(load(path) as AudioStream)
	if variants.is_empty():
		return
	if variants.size() == 1 and not SPREAD.has(sname):
		streams[sname] = variants[0]
		return
	var r := AudioStreamRandomizer.new()
	r.random_pitch = float(SPREAD.get(sname, 1.0))
	r.random_volume_offset_db = 1.0 if SPREAD.has(sname) else 0.0
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS if variants.size() > 2 else AudioStreamRandomizer.PLAYBACK_RANDOM
	for v: AudioStream in variants:
		r.add_stream(-1, v)
	streams[sname] = r


func has_sound(sname: String) -> bool:
	return streams.has(sname)


## Play a sound; `min_gap` throttles spammy sounds such as hits.
func play(sname: String, pitch := 1.0, min_gap := 0.03) -> void:
	if muted or not streams.has(sname):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _last_play.has(sname) and now - _last_play[sname] < min_gap:
		return
	_last_play[sname] = now
	if sname == "coin":
		_coin_chain = _coin_chain + 1 if now - _coin_last < COIN_CHAIN_GAP else 0
		_coin_last = now
		pitch *= pow(2.0, COIN_STEPS[mini(_coin_chain, COIN_STEPS.size() - 1)] / 12.0)
	var p := players[_next]
	_next = (_next + 1) % VOICES
	p.stream = streams[sname]
	p.pitch_scale = pitch
	p.volume_db = float(TRIM.get(sname, 0.0))
	p.play()


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		b.pressed.connect(func() -> void: play("ui_click", 1.0, 0.02))
		b.mouse_entered.connect(func() -> void: play("ui_hover", 1.0, 0.04))
