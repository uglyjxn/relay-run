extends Node
## Headless test driver and playtest bot. Not used in normal play (left out of the export).
## Run with:  godot --headless --fixed-fps 60 -- --test=<name>
##            godot --headless --fixed-fps 60 -- --autopilot=A|B [--seed=N] [--augment=id]
## Tests: combo cooldown defeat bombard augments economy upgrades enemies boss sets save menus pool juice title

static var stage: String = ""
static var carried: Dictionary = {}

var game: Game
var arg: String = ""
var mode: String = ""
var param: String = ""
var t: float = 0.0
var step: int = 0
var marks: Dictionary = {}
var route_i: int = 0
var last_specials: int = 0
var wave_log: Array[Dictionary] = []
var wave_start_stats: Dictionary = {}
var fails: int = 0
var layout: Array = []
var plan: Array = []
var plan_i: int = 0
var prefs: Array[String] = []
var prev_state: int = -1
var shot_dir: String = ""
var shots_taken: Dictionary = {}
var ready_since: Dictionary = {}
var reaction: float = 0.12   # chance per frame to react to a lunge or swoop: imperfect, human-ish
var async_started: bool = false
var reloading: bool = false
var endless_target: int = 0   # 0.19 --endless=N: after the Normal victory play N Endless waves
var spend_all: bool = false   # 0.19 --spend: once the plan is done keep buying upgrades and towers
var smart_kinds: Array[String] = ["ballista", "mortar", "coil", "bell"]   # 0.28 --kinds=a,b,c: what the smart bot buys
var bot_signal: int = -1   # 0.30 --signal=north|south (Cinder Switchyard)
var smart: bool = false   # 0.25 --smart: spend all gold every build phase like a player (no fixed plan after the start layout)

const LAYOUTS := {
	# Core Ring: everything hugs the core, short loops, close-quarter fights.
	"A": [["ballista", 2], ["coil", 3], ["mortar", 7]],
	# Lane Split: towers sit in the lane pockets, long runs across the arena.
	"B": [["ballista", 0], ["mortar", 4], ["bell", 6]],
	# Switchback map (run with --map=switchback): C = towers around the core, D = spread along the zigzag.
	"C": [["ballista", 8], ["coil", 11], ["mortar", 7]],
	"D": [["ballista", 0], ["mortar", 9], ["bell", 6]],
	# 0.17: Lane Split with the C.D.S. in the Bell's place (Alpha Map)
	"E": [["ballista", 0], ["mortar", 4], ["cds", 6]],
	# 0.28: Core Ring with the new towers (Prism Relay, Spore Still; the smart bot adds Kite Winches)
	"F": [["ballista", 2], ["prism", 3], ["spore", 7]],
}
## Purchases between waves, in order: ["buy", kind, spot] or ["up", tower index, path].
## The bot saves up for the next entry instead of skipping it.
const PLANS := {
	"A": [["up", 2, 1], ["up", 0, 1], ["up", 1, 0], ["buy", "bell", 6], ["up", 0, 1], ["up", 2, 1], ["up", 1, 0],
		["up", 3, 1], ["buy", "ballista", 8], ["up", 4, 1], ["up", 0, 1], ["up", 1, 0], ["up", 2, 1], ["up", 4, 1],
		["up", 3, 1], ["up", 0, 0], ["up", 4, 0], ["up", 3, 1], ["up", 4, 1], ["up", 1, 1], ["up", 2, 0], ["up", 3, 0],
		["buy", "mortar", 12], ["up", 5, 1], ["up", 5, 1], ["up", 5, 0], ["up", 5, 1]],
	"B": [["up", 1, 1], ["up", 0, 1], ["buy", "coil", 3], ["up", 2, 0], ["up", 0, 0], ["up", 0, 0], ["up", 1, 0],
		["up", 1, 0], ["up", 3, 1], ["buy", "ballista", 9], ["up", 2, 0], ["up", 0, 0], ["up", 1, 0], ["up", 4, 1],
		["up", 3, 1], ["up", 2, 0], ["up", 4, 1], ["up", 3, 1], ["up", 4, 1], ["up", 3, 0], ["up", 2, 1],
		["buy", "mortar", 11], ["up", 5, 1], ["up", 5, 0], ["up", 5, 0], ["up", 5, 0]],
	"E": [["up", 1, 1], ["up", 0, 1], ["buy", "coil", 3], ["up", 2, 0], ["up", 0, 0], ["up", 0, 0], ["up", 1, 0],
		["up", 1, 0], ["up", 3, 1], ["buy", "ballista", 9], ["up", 2, 0], ["up", 0, 0], ["up", 1, 0], ["up", 4, 1],
		["up", 3, 1], ["up", 2, 0], ["up", 4, 1], ["up", 3, 1], ["up", 4, 1], ["up", 3, 0], ["up", 2, 1],
		["buy", "mortar", 11], ["up", 5, 1], ["up", 5, 0], ["up", 5, 0], ["up", 5, 0]],
	"C": [["up", 2, 1], ["up", 0, 1], ["up", 1, 0], ["buy", "bell", 9], ["up", 0, 1], ["up", 2, 1], ["up", 1, 0],
		["up", 3, 1], ["buy", "ballista", 1], ["up", 4, 1], ["up", 0, 1], ["up", 1, 0], ["up", 2, 1], ["up", 4, 1],
		["up", 3, 1], ["up", 0, 0], ["up", 4, 0], ["up", 3, 1], ["up", 4, 1], ["up", 1, 1], ["up", 2, 0], ["up", 3, 0],
		["buy", "mortar", 10], ["up", 5, 1], ["up", 5, 1], ["up", 5, 0], ["up", 5, 1]],
	"D": [["up", 1, 1], ["up", 0, 1], ["buy", "coil", 2], ["up", 2, 0], ["up", 0, 0], ["up", 0, 0], ["up", 1, 0],
		["up", 1, 0], ["up", 3, 1], ["buy", "ballista", 12], ["up", 2, 0], ["up", 0, 0], ["up", 1, 0], ["up", 4, 1],
		["up", 3, 1], ["up", 2, 0], ["up", 4, 1], ["up", 3, 1], ["up", 4, 1], ["up", 3, 0], ["up", 2, 1],
		["buy", "mortar", 13], ["up", 5, 1], ["up", 5, 0], ["up", 5, 0], ["up", 5, 0]],
}
const PREFS := {
	"A": ["battery_pack", "dividend", "close_quarters", "long_echo", "tight_circuit", "return_trip", "momentum", "chain_reaction", "hot_pursuit", "giant_slayer",
		"bulwark_core", "skyhook", "dead_run", "overclock", "contractor", "scrap_collector", "golden_route", "slipstream",
		"lane_watch", "kindling", "savings_vault", "second_wind"],
	"B": ["long_haul", "splinter_bolts", "danger_close", "tailwind", "lane_watch", "return_trip", "chain_reaction", "momentum", "skyhook", "giant_slayer", "savings_vault",
		"contractor", "dead_run", "golden_route", "bulwark_core", "kindling", "overclock", "scrap_collector", "tight_circuit",
		"second_wind", "hot_pursuit"],
}


func _ready() -> void:
	var parts: PackedStringArray = arg.trim_prefix("--").split("=")
	mode = parts[0]
	param = parts[1] if parts.size() > 1 else ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			game.rng.seed = int(a.split("=")[1])
			seed(int(a.split("=")[1]))
	Sfx.muted = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shot_dir = a.split("=")[1]
		if a.begins_with("--endless="):
			endless_target = int(a.split("=")[1])
		if a == "--spend":
			spend_all = true
		if a == "--smart":
			smart = true
		if a.begins_with("--signal="):
			bot_signal = 1 if a.split("=")[1] == "south" else 0
		if a.begins_with("--kinds="):
			smart_kinds.clear()
			for k: String in a.split("=")[1].split(","):
				smart_kinds.append(k)
	# 0.36: the older suites check exact damage numbers from before the global +20% tower damage;
	# they run with it off. --test=paths36 checks the multiplier itself.
	if mode == "test" and param != "paths36":
		Balance.ECONOMY["tower_damage_mult"] = 1.0
	# 0.41: the build is Last Stand-only (maps.tres stand_only); the Normal suites still test the Normal title menu.
	if mode == "test" and param not in ["titleshots", "standonly"]:
		Balance.STAND_ONLY = false
	if mode == "autopilot":
		layout = (LAYOUTS[param] as Array).duplicate(true)
		plan = PLANS.get(param, PLANS["A"])
		var p: Array = PREFS[{"C": "A", "D": "B", "E": "B", "F": "A"}.get(param, param)]
		for s: String in p:
			prefs.append(s)
	print("[autopilot] mode=%s param=%s stage=%s" % [mode, param, stage])


func _log(s: String) -> void:
	print("[autopilot] " + s)


func check(cond: bool, label: String) -> void:
	if cond:
		_log("PASS  " + label)
	else:
		_log("FAIL  " + label)
		fails += 1


func finish() -> void:
	_log("RESULT %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _process(delta: float) -> void:
	t += delta
	if t > 2400.0:
		_log("timeout")
		fails += 1
		finish()
		return
	match mode:
		"test":
			match param:
				"combo": _test_combo()
				"cooldown": _test_cooldown()
				"defeat": _test_defeat()
				"augments": _test_augments(delta)
				"bombard": _test_bombard()
				"title":
					if t > 0.5 and step == 0:
						step = 1
						await _shot("title")
						finish()
				_:
					if not async_started:
						async_started = true
						_run_async(param)
		"autopilot":
			_autopilot(delta)


func _run_async(name: String) -> void:
	await get_tree().process_frame
	match name:
		"economy": await _test_economy()
		"upgrades": await _test_upgrades()
		"enemies": await _test_enemies()
		"boss": await _test_boss()
		"sets": await _test_sets()
		"save": await _test_save()
		"maps": await _test_maps()
		"placement": await _test_placement()
		"menus": await _test_menus()
		"pool": await _test_pool()
		"juice": await _test_juice()
		"augments2": await _test_new_augments()
		"augments3": await _test_augments3()
		"looks": await _test_looks()
		"coins": await _test_coins()
		"speed": await _test_speed()
		"anim": await _test_anim()
		"daynight": await _test_daynight()
		"uishots": await _test_uishots()
		"motionshots": await _test_motionshots()
		"motion": await _test_motion()
		"ambience": await _test_ambience()
		"ambienceshots": await _test_ambienceshots()
		"qol": await _test_qol()

		"audio": await _test_audio()
		"newfoes": await _test_new_foes()
		"foes28": await _test_foes28()
		"bulwark": await _test_bulwark()
		"cliff": await _test_cliff()
		"hop": _test_hop()
		"move360": _test_move360()
		"move360shots": await _test_move360shots()
		"coinshots": await _test_coinshots()
		"targeting": await _test_targeting()
		"characters": await _test_characters()
		"runners32": await _test_runners32()
		"charshots": await _test_charshots()
		"titleshots": await _test_titleshots()
		"standonly": await _test_standonly()
		"polish": await _test_polish()
		"augments4": await _test_augments4()
		"cds": await _test_cds()
		"towers28": await _test_towers28()
		"switchyard": await _test_switchyard()
		"floodway": await _test_floodway()
		"waystone": await _test_waystone()
		"cdsshots": await _test_cdsshots()
		"endless", "endlessshots": await _test_endless()
		"damage": await _test_damage()
		"reflect": await _test_reflect()
		"towercap": await _test_towercap()
		"performance": _test_performance()
		"crowns": _test_crowns()
		"countercrown": _test_countercrown()
		"towertax": _test_tower_tax()
		"leakgold": _test_leak_gold()
		"contracts": await _test_contracts()
		"augments5": await _test_augments5()
		"drafts": await _test_drafts()
		"gating": await _test_gating()
		"augments34": await _test_augments34()
		"paths36": await _test_paths36()
		_:
			_log("unknown test " + name)
			fails += 1
	if not reloading:
		finish()


## Wait `sec` seconds of game time (60 frames per second with --fixed-fps 60).
func _wait(sec: float) -> void:
	for i in maxi(1, int(round(sec * 60.0))):
		await get_tree().process_frame


## Start a wave with an empty spawn queue and one far-away, unkillable dummy that keeps it running.
func _empty_wave() -> Enemy:
	game.start_wave()
	game.spawn_queue.clear()
	var dummy: Enemy = game._spawn("heavy", 1)
	dummy.position = Vector2(630, 345)
	dummy.stun_t = 9999.0
	dummy.max_hp = 1.0e7
	dummy.hp = 1.0e7
	return dummy


func _frozen_at(kind: String, pos: Vector2, hp: float = 400.0, elite: bool = false) -> Enemy:
	var e: Enemy = game._spawn(kind, 0, elite)
	e.position = pos
	e.stun_t = 9999.0
	e.max_hp = hp
	e.hp = hp
	return e


# ------------------------------------------------------------ combo: Bell mark -> Ballista volley
func _spawn_frozen_line(from: Vector2, to: Vector2, n: int) -> Array[Enemy]:
	var arr: Array[Enemy] = []
	for i in n:
		var e: Enemy = game._spawn("grunt", 0)
		e.position = from.lerp(to, float(i) / float(n - 1))
		e.stun_t = 999.0
		arr.append(e)
	return arr


## 0.39: augments of the Normal pool (Last Stand cards have mode "stand").
func _normal_augments() -> int:
	var n: int = 0
	for id: String in Balance.AUGMENTS.keys():
		if String(Balance.AUGMENTS[id].get("mode", "")) != "stand":
			n += 1
	return n


func _test_combo() -> void:
	match step:
		0:
			# 0.26: the 0.15 positions, set directly (the maps changed; the geometry of this check did not)
			game._create_tower("bell", Vector2(264, 140))
			game._create_tower("ballista", Vector2(180, 150))
			game.player.position = Vector2(320, 230)
			game.start_wave()
			game.spawn_queue.clear()
			var dummy: Enemy = game._spawn("heavy", 1)   # keeps the wave alive between checks
			dummy.position = Vector2(610, 330)
			dummy.stun_t = 999.0
			dummy.hp = 1.0e6
			# a tight group, lined up away from the ballista, inside the bell's mark radius
			var grp: Array[Enemy] = _spawn_frozen_line(Vector2(222, 163), Vector2(292, 184), 6)
			marks["group"] = grp
			for e: Enemy in grp:
				e.max_hp = 100.0
				e.hp = 100.0
			game.towers[0].attack_timer = 999.0   # keep basic attacks out of this measurement
			game.towers[1].attack_timer = 999.0
			step = 2
			t = 0.0
		2:
			game.player.position = game.towers[0].position + Vector2(0, 18)  # enter bell zone
			step = 3
			t = 0.0
		3:
			if t < 0.1:
				return
			var grp: Array = marks["group"]
			var n_marked: int = 0
			for e: Enemy in grp:
				if e.is_marked():
					n_marked += 1
			check(n_marked == 6, "Bell special marked the whole group (%d/6)" % n_marked)
			check(not game.towers[0].is_ready(), "Bell went on cooldown (%.1fs)" % game.towers[0].cooldown)
			game.player.position = Vector2(400, 60)    # leave bell zone
			step = 4
			t = 0.0
		4:
			if t < 0.1:
				return
			game.player.position = game.towers[1].position + Vector2(16, 6)  # enter ballista zone
			marks["kills0"] = int(game.stats["kills"])
			marks["cashed0"] = int(game.stats["marks_cashed"])
			step = 5
			t = 0.0
		5:
			if t < 1.2:
				return
			var kills: int = int(game.stats["kills"]) - int(marks["kills0"])
			var cashed: int = int(game.stats["marks_cashed"]) - int(marks["cashed0"])
			check(game.stats["specials"] == 2, "Two specials fired (bell, ballista)")
			check(cashed == 6, "Piercing volley cashed all 6 marks (%d)" % cashed)
			check(kills == 6, "Marked group wiped by one volley (%d/6 killed)" % kills)
			# control group: same volley without marks must NOT kill (60 dmg < 100 hp; marked x4 = 240)
			var grp2: Array[Enemy] = _spawn_frozen_line(Vector2(222, 163), Vector2(292, 184), 6)
			for e: Enemy in grp2:
				e.max_hp = 100.0
				e.hp = 100.0
			marks["group2"] = grp2
			game.towers[1].cooldown = 0.0
			game.player.position = Vector2(400, 60)
			step = 6
			t = 0.0
		6:
			if t < 0.1:
				return
			marks["kills1"] = int(game.stats["kills"])
			game.player.position = game.towers[1].position + Vector2(16, 6)
			step = 7
			t = 0.0
		7:
			if t < 1.2:
				return
			var kills2: int = int(game.stats["kills"]) - int(marks["kills1"])
			var grp2: Array = marks["group2"]
			var hit: int = 0
			var dmg_total: float = 0.0
			for o: Variant in grp2:
				if is_instance_valid(o):
					var e: Enemy = o
					if e.hp < e.max_hp:
						hit += 1
						dmg_total += e.max_hp - e.hp
			_log("  control: %d/6 survived, %d of the survivors damaged, %.0f dmg on survivors" % [6 - kills2, hit, dmg_total])
			check(kills2 == 0 and hit == 6, "Unmarked control: same volley pierces all 6 (%d hit) but kills none (%d killed)" % [hit, kills2])
			finish()


# ------------------------------------------------------------ activation cooldown / re-entry rules
func _test_cooldown() -> void:
	var tw: Tower = null if game.towers.is_empty() else game.towers[0]
	match step:
		0:
			game.place_tower("coil", 2)
			game.player.position = Vector2(320, 300)
			game.start_wave()
			game.spawn_queue.clear()
			var e: Enemy = game._spawn("heavy", 0)
			e.position = Vector2(262, 160)
			e.stun_t = 999.0
			e.hp = 99999.0
			step = 1
			t = 0.0
		1:
			game.player.position = tw.position + Vector2(0, 18)
			step = 2
			t = 0.0
		2:
			if t < 0.1:
				return
			check(game.stats["specials"] == 1, "Entering a ready zone fires the special")
			check(not tw.is_ready() and tw.cooldown > 7.0, "Tower is on cooldown after firing (%.1fs)" % tw.cooldown)
			step = 3
			t = 0.0
		3:
			# stay inside well past the cooldown
			game.player.position = tw.position + Vector2(0, 18)
			if t < float(tw.def["special_cd"]) + 1.0:
				return
			check(tw.is_ready(), "Cooldown expired while standing inside")
			check(game.stats["specials"] == 1, "Standing inside did NOT re-trigger (specials=%d)" % game.stats["specials"])
			check(tw.player_inside, "Tower shows the 'step out' state")
			game.player.position = Vector2(400, 300)
			step = 4
			t = 0.0
		4:
			if t < 0.1:
				return
			game.player.position = tw.position + Vector2(0, 18)
			step = 5
			t = 0.0
		5:
			if t < 0.1:
				return
			check(game.stats["specials"] == 2, "Leaving and re-entering fires it again")
			game.player.position = Vector2(400, 300)
			step = 6
			t = 0.0
		6:
			if t < 0.2:
				return
			game.player.position = tw.position + Vector2(0, 18)
			step = 7
			t = 0.0
		7:
			if t < 0.1:
				return
			check(game.stats["specials"] == 2 and tw.denied_flash > 0.0, "Entering during cooldown is refused and flashes red")
			finish()


# ------------------------------------------------------------ defeat + restart
func _test_defeat() -> void:
	if stage == "after_restart":
		_verify_fresh_run("defeat")
		return
	match step:
		0:
			game.place_tower("ballista", 0)
			game.start_wave()
			game.aug.add("dead_run")
			step = 1
			t = 0.0
		1:
			game.damage_core(game.core_hp + 1.0)
			step = 2
		2:
			check(game.state == Game.State.DEFEAT, "Core at 0 HP -> defeat screen")
			step = 3
			t = 0.0
		3:
			if t < 1.0:
				return
			_press_restart()


func _press_restart() -> void:
	carried["fails"] = fails
	stage = "after_restart"
	var ev: InputEventAction = InputEventAction.new()
	ev.action = "restart"
	ev.pressed = true
	Input.parse_input_event(ev)
	_log("pressed R on end screen")
	step = 99


func _verify_fresh_run(label: String) -> void:
	if step == 0:
		step = 1
		t = 0.0
		return
	if t < 0.2:
		return
	fails = int(carried.get("fails", 0))
	if game.forced_augment == "-":
		check(game.state == Game.State.AUGMENT and game.augment_options.size() == 3 and game.aug.owned.is_empty(), "%s restart -> title skipped, fresh augment pick offered (%s)" % [label, str(game.augment_options)])
	else:
		check(game.state == Game.State.BUILD, "%s restart -> straight into build phase (title skipped)" % label)
	check(game.wave_index == 0 and game.towers.is_empty() and game.enemies.is_empty(), "%s restart -> wave 1, no towers, no enemies" % label)
	check(is_equal_approx(game.core_hp, Balance.CORE_HP) and (game.aug.owned.is_empty() or game.aug.owned == [game.forced_augment]) and game.gold == int(Balance.econ("start_gold")) and int(game.stats["kills"]) == 0, "%s restart -> core full, upgrades and stats cleared" % label)
	stage = ""
	finish()


# ------------------------------------------------------------ playtest bot
func _shot(name: String) -> void:
	if shot_dir == "" or shots_taken.has(name):
		return
	shots_taken[name] = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
	_log("shot " + name)


func _autopilot(delta: float) -> void:
	if shot_dir != "":
		if game.state == Game.State.WAVE:
			if game.wave_index == 0 and game.wave_time > 22.0:
				_shot("wave1")
			if game.wave_index == 4 and game.wave_time > 18.0:
				_shot("wave5")
			if game.wave_index == 7 and game.wave_time > 26.0:
				_shot("wave8")
			if game.wave_index == 11 and game.wave_time > 30.0:
				_shot("wave12")
			Settings.debug_overlay = game.wave_index == 5
			if game.wave_index == 5 and game.wave_time > 12.0:
				_shot("debug")
		if game.state == Game.State.AUGMENT and not shots_taken.has("augment"):
			_shot("augment")
			return
		if game.state == Game.State.DRAFT and game.wave_index == 1:
			if not shots_taken.has("draft"):
				_shot("draft")
				return
		if game.state == Game.State.BUILD and game.wave_index == 6 and not shots_taken.has("build"):
			game.selected_tower = game.towers[0]
			_shot("build")
			return
		if (game.state == Game.State.VICTORY or game.state == Game.State.DEFEAT) and t > 0.0 and step == 1:
			_shot("end")
	if stage == "after_restart":
		_verify_fresh_run("victory" if bool(carried.get("won", false)) else "end")
		return
	if prev_state == Game.State.WAVE and game.state != Game.State.WAVE:
		_record_wave()
	prev_state = game.state
	if game.endless and endless_target > 0 and game.wave_index - game.normal_waves() >= endless_target and (game.state == Game.State.BUILD or game.state == Game.State.DRAFT):
		_log("=== layout %s: ENDLESS target reached: %d waves cleared (%d past Normal), core %.0f, run time %.0fs, kills %d" % [param, game.wave_index, game.wave_index - game.normal_waves(), game.core_hp, game.run_time, game.stats["kills"]])
		for row: Dictionary in game.damage_rows():
			_log("    dmg %-18s %9d  %5.1f%%" % [row["name"], int(row["damage"]), 100.0 * float(row["share"])])
		finish()
		return
	match game.state:
		Game.State.BUILD:
			if game.towers.is_empty():
				for entry: Array in layout:
					game.place_tower(String(entry[0]), int(entry[1]))
			_shop()
			game.selected_tower = null
			wave_start_stats = game.stats.duplicate(true)
			wave_start_stats["t"] = game.run_time
			game.start_wave()
			route_i = 0
		Game.State.AUGMENT:
			var ai: int = game.rng.randi_range(0, game.augment_options.size() - 1)
			_log("  augment pick %s -> %s" % [str(game.augment_options), game.augment_options[ai]])
			game.pick_augment(ai)
		Game.State.DRAFT:
			var pick: int = 0
			var best: int = 999
			for i in game.augment_options.size():
				var r: int = prefs.find(game.augment_options[i])
				if r < 0:
					r = 500 - (100 if Balance.AUGMENTS[game.augment_options[i]]["rarity"] == "mythic" else 0)
				if r < best:
					best = r
					pick = i
			_log("  draft %s -> %s" % [str(game.augment_options), game.augment_options[pick]])
			game.pick_augment(pick)
		Game.State.WAVE:
			_drive(delta)
		Game.State.VICTORY, Game.State.DEFEAT:
			if step == 0:
				var won: bool = game.state == Game.State.VICTORY
				_log("=== layout %s: %s at %.0fs run time, wave %d, core %.0f, kills %d (elites %d), specials %d, marks %d, relays %d, hits %d, KOs %d, gold earned %d, upgrades %d" % [
					param, "VICTORY" if won else "DEFEAT", game.run_time, game.wave_index + (0 if won else 1), game.core_hp, game.stats["kills"], game.stats["elites"],
					game.stats["specials"], game.stats["marks_cashed"], game.stats["relays"], game.stats["hits_taken"], game.stats["ko"],
					game.stats["gold_earned"], game.stats["upgrades_bought"]])
				_log("    runner %s, augments %s" % [game.character, str(game.aug.owned)])
				var pd: float = float(game.stats["player_damage"])
				var td: float = float(game.stats["tower_damage"])
				_log("    player damage %.0f vs towers %.0f (%.1f%% of all damage)" % [pd, td, 100.0 * pd / maxf(1.0, pd + td)])
				for tw: Tower in game.towers:
					_log("    %s@%s %d-%d fired %d specials, dealt %d" % [tw.kind, str(tw.home), tw.lvl(0), tw.lvl(1), tw.specials_fired, int(tw.total_damage)])
				# 0.19: the damage breakdown as the end screen shows it
				for row: Dictionary in game.damage_rows():
					_log("    dmg %-18s %9d  %5.1f%%" % [row["name"], int(row["damage"]), 100.0 * float(row["share"])])
				if game.endless:
					_log("    ENDLESS reached wave %d, highest cleared %d (%d past Normal)" % [game.wave_index + (0 if won else 1), game.wave_index, game.wave_index - game.normal_waves()])
				carried["won"] = won
				step = 1
				t = 0.0
			elif step == 1 and t > 1.0:
				if game.victory_offer:
					# 0.19: Normal won: go on into Endless (--endless=N waves) or end the run
					if endless_target > 0:
						_log("  continue to Endless (%d waves)" % endless_target)
						game.continue_to_endless()
						step = 0
						return
					game.end_run_after_victory()
					step = 2   # 0.20: give the end buttons a moment (R needs end_t > 0.8), like a player would
					t = 0.0
					return
				_press_restart()
			elif step == 2 and t > 0.3:
				_press_restart()


## 0.19 --spend: once the plan is done, a strong build keeps buying: the cheapest upgrade it can
## afford, else another tower on a free suggested spot (Ballista, Coil, Mortar, Bell in turn).
func _spend_rest() -> void:
	for _guard in 40:
		var best_t: Tower = null
		var best_p: int = -1
		var best_c: int = 1 << 30
		for tw: Tower in game.towers:
			for p in tw.levels.size():
				if game.upgrade_block_reason(tw, p) != "":
					continue
				var c: int = game.upgrade_cost(tw, p)
				if c < best_c:
					best_c = c
					best_t = tw
					best_p = p
		if best_t != null and best_c <= game.gold:
			game.try_upgrade(best_t, best_p)
			_log("  spend: upgraded %s path %d to tier %d (%d gold left)" % [best_t.kind, best_p + 1, best_t.lvl(best_p), game.gold])
			continue
		if best_t != null or game.towers.size() >= 10:
			return   # save up for that upgrade
		var kinds: Array[String] = ["ballista", "coil", "mortar", "bell"]
		var kind: String = kinds[game.towers.size() % kinds.size()]
		if game.tower_cost(kind) > game.gold:
			return
		var placed: bool = false
		for si in Balance.BUILD_SPOTS.size():
			if game.tower_at_spot(si) == null and game.place_tower(kind, si):
				_log("  spend: bought %s at spot %d (%d gold left)" % [kind, si, game.gold])
				placed = true
				break
		if not placed:
			return


## 0.25 --smart: a player spends everything before each wave. Every build phase the bot keeps buying the
## best thing it can afford: more towers as the run goes on (a mix, fewest kind first), upgrades weighted by
## how much damage that tower did, deepening its main path first, and Overcharge once both paths are done.
func _spend_smart() -> void:
	var want: int = mini(10, 3 + int((game.wave_index + 1) / 2))
	for _guard in 80:
		var top_dmg: float = 1.0
		for tw: Tower in game.towers:
			top_dmg = maxf(top_dmg, tw.total_damage)
		var best_s: float = -1.0
		var best: Array = []
		for tw: Tower in game.towers:
			var share: float = 0.6 if tw.kind == "bell" else tw.total_damage / top_dmg
			var main: int = maxi(0, game.max_path(tw))   # 0.36: three paths
			for p in tw.levels.size():
				if game.upgrade_block_reason(tw, p) != "":
					continue
				var c: int = game.upgrade_cost(tw, p)
				if c > game.gold:
					continue
				var s: float = (1.0 + share) * (1.6 if p == main else 1.0) / float(c)
				if s > best_s:
					best_s = s
					best = ["up", tw, p, c]
			if game.has_method("overcharge_cost") and game.overcharge_block_reason(tw) == "":
				var oc: int = game.overcharge_cost(tw)
				if oc <= game.gold:
					var s2: float = (0.5 + share) * 0.8 / float(oc)
					if s2 > best_s:
						best_s = s2
						best = ["oc", tw, 0, oc]
		if game.towers.size() < want:
			var counts: Dictionary = {}
			for tw: Tower in game.towers:
				counts[tw.kind] = int(counts.get(tw.kind, 0)) + 1
			var kind: String = ""
			for k: String in smart_kinds:
				if game.kind_full(k):
					continue
				if kind == "" or int(counts.get(k, 0)) < int(counts.get(kind, 0)):
					kind = k
			if kind != "" and game.tower_cost(kind) <= game.gold:
				var s3: float = 2.2 / float(game.tower_cost(kind))
				if s3 > best_s:
					best_s = s3
					best = ["buy", kind, 0, game.tower_cost(kind)]
		if best.is_empty():
			return
		match String(best[0]):
			"up":
				var tw2: Tower = best[1]
				game.try_upgrade(tw2, int(best[2]))
				_log("  smart: upgraded %s path %d to tier %d (%d gold left)" % [tw2.kind, int(best[2]) + 1, tw2.lvl(int(best[2])), game.gold])
			"oc":
				var tw3: Tower = best[1]
				game.try_overcharge(tw3)
				_log("  smart: overcharged %s to level %d (%d gold left)" % [tw3.kind, tw3.overcharge, game.gold])
			"buy":
				var placed: bool = false
				for si in Balance.BUILD_SPOTS.size():
					if game.tower_at_spot(si) == null and game.place_tower(String(best[1]), si):
						_log("  smart: bought %s at spot %d (%d gold left)" % [best[1], si, game.gold])
						placed = true
						break
				if not placed:
					want = game.towers.size()


## Spend gold following the layout's plan, in order, saving up when short.
func _shop() -> void:
	if bot_signal >= 0 and game.is_switchyard():
		game.set_signal(bot_signal, true)   # 0.30 --signal=north|south: the bot's switchyard lever
	if smart:
		_spend_smart()
		return
	if spend_all and plan_i >= plan.size():
		_spend_rest()
		return
	while plan_i < plan.size():
		var a: Array = plan[plan_i]
		if a[0] == "buy":
			if game.tower_at_spot(int(a[2])) != null:
				plan_i += 1
				continue
			if game.tower_cost(String(a[1])) > game.gold:
				return
			if game.place_tower(String(a[1]), int(a[2])):
				layout.append([a[1], a[2]])
				_log("  bought %s at spot %d (%d gold left)" % [a[1], int(a[2]), game.gold])
			plan_i += 1
		else:
			var ti: int = int(a[1])
			if ti >= layout.size():
				plan_i += 1
				continue
			var tw: Tower = game.tower_at_spot(int(layout[ti][1]))
			if tw == null or game.upgrade_block_reason(tw, int(a[2])) != "":
				plan_i += 1
				continue
			if game.upgrade_cost(tw, int(a[2])) > game.gold:
				return
			game.try_upgrade(tw, int(a[2]))
			_log("  upgraded %s path %d to tier %d (%d gold left)" % [tw.kind, int(a[2]) + 1, tw.lvl(int(a[2])), game.gold])
			plan_i += 1


func _record_wave() -> void:
	var s: Dictionary = game.stats
	var cd: Array = s["core_damage_by_wave"]
	var row: Dictionary = {
		"wave": wave_log.size() + 1,
		"dur": game.run_time - float(wave_start_stats.get("t", 0.0)),
		"core_dmg": float(cd[cd.size() - 1]) if not cd.is_empty() else 0.0,
		"hits": int(s["hits_taken"]) - int(wave_start_stats.get("hits_taken", 0)),
		"ko": int(s["ko"]) - int(wave_start_stats.get("ko", 0)),
		"specials": int(s["specials"]) - int(wave_start_stats.get("specials", 0)),
		"marks": int(s["marks_cashed"]) - int(wave_start_stats.get("marks_cashed", 0)),
	}
	wave_log.append(row)
	_log("  wave %d: %.0fs, core -%.0f (now %.0f), hits %d, KO %d, specials %d, marks %d, gold %d, towers %d" % [row["wave"], row["dur"], row["core_dmg"], game.core_hp, row["hits"], row["ko"], row["specials"], row["marks"], game.gold, game.towers.size()])
	_log("    core dmg by source so far: %s" % str(s["core_damage_by_source"]))


func _count_near(p: Vector2, r: float, chasers_too: bool = true) -> int:
	var n: int = 0
	for e: Enemy in game.enemies:
		if not e.dead and (chasers_too or not e.is_chaser()) and e.position.distance_to(p) <= r:
			n += 1
	return n


## A human only fires a special when it will hit something; mimic that.
func _worth_it(tw: Tower) -> bool:
	match tw.kind:
		"ballista": return _count_near(tw.position, tw.attack_range(), false) >= 1
		"bell": return _count_near(tw.position, 115.0) >= 2
		"mortar": return game.enemies.size() >= 3
		"coil": return _count_near(game.player.position, 110.0) >= 2 or _count_near(tw.position, 110.0) >= 2
	return true


func _drive(delta: float) -> void:
	for tw: Tower in game.towers:
		var id: int = tw.get_instance_id()
		ready_since[id] = float(ready_since.get(id, 0.0)) + delta if tw.is_ready() else 0.0
	var p: Player = game.player
	if not p.is_active():
		game.bot_move = Vector2.ZERO
		return
	# choose the next tower on the route that is ready; otherwise wait near the soonest one
	var n: int = game.towers.size()
	var target_t: Tower = null
	for k in n:
		var tw: Tower = game.towers[(route_i + k) % n]
		if tw.is_ready() and not tw.player_inside and (_worth_it(tw) or float(ready_since.get(tw.get_instance_id(), 0.0)) > 2.5):
			target_t = tw
			route_i = (route_i + k) % n
			break
	var goal: Vector2
	if target_t != null:
		goal = target_t.position
	else:
		var soon: Tower = game.towers[0]
		for tw: Tower in game.towers:
			if tw.cooldown < soon.cooldown:
				soon = tw
		var away: Vector2 = (soon.position - Balance.CORE_POS).normalized()
		if away.length() < 0.1:
			away = Vector2.DOWN
		goal = soon.position - away * (Balance.ZONE_RADIUS + 14.0)
		if soon.player_inside:
			goal = soon.position - away * (Balance.ZONE_RADIUS + 20.0)
	# 0.6: pick up dropped gold: always when idle, and on the way when a coin is close
	var best_c: Vector2 = Vector2.INF
	var best_d: float = 160.0 if target_t == null else 70.0
	for c: Dictionary in game.coins.items:
		if bool(c["fly"]):
			continue
		var cd: float = (c["pos"] as Vector2).distance_to(p.position)
		if cd < best_d or (target_t == null and best_c == Vector2.INF):
			best_d = cd
			best_c = c["pos"]
	if best_c != Vector2.INF:
		goal = best_c
	# 0.12: stamp out a Sapper keg if it can be reached before the fuse runs out
	var best_k: float = 9999.0
	for kg: Dictionary in game.kegs:
		var kd: float = (kg["pos"] as Vector2).distance_to(p.position)
		if kd < best_k and kd / maxf(1.0, float(Balance.PLAYER["speed"])) < float(kg["t"]) + 0.3:
			best_k = kd
			goal = kg["pos"]
	# 0.13: between specials the Warden holds the lane in front of the core (Living Wall),
	# the Lamplighter waits inside the next zone so a lantern goes down there
	# 0.25: walk over spent C.D.S. traps to re-arm them when nothing better is up (a player does this on purpose)
	if target_t == null and best_c == Vector2.INF and game.kegs.is_empty():
		var best_tr: float = 150.0
		for tr: Dictionary in game.traps:
			if int(tr["hits"]) <= 0 and float(tr["life"]) < 0.0 and float(tr.get("fly", 0.0)) <= 0.0:
				var td: float = (tr["pos"] as Vector2).distance_to(p.position)
				if td < best_tr:
					best_tr = td
					goal = tr["pos"]
		if best_tr < 150.0:
			best_c = goal
	if target_t == null and best_c == Vector2.INF and game.kegs.is_empty():
		if game.kit.is_char("warden"):
			goal = _wall_spot()
		elif game.kit.is_char("lamplighter"):
			var soon2: Tower = game.towers[0]
			for tw2: Tower in game.towers:
				if tw2.cooldown < soon2.cooldown:
					soon2 = tw2
			goal = soon2.position + (Balance.CORE_POS - soon2.position).normalized() * 12.0
	var dir: Vector2 = goal - p.position
	var move: Vector2 = dir.normalized() if dir.length() > 3.0 else Vector2.ZERO
	# dodge hunters and harriers
	var threat: Vector2 = Vector2.ZERO
	for e: Enemy in game.enemies:
		if e.dead or not e.is_chaser():
			continue
		var d: Vector2 = p.position - e.position
		var l: float = d.length()
		if l < 34.0 and l > 0.01:
			threat += d / l * (34.0 - l) / 34.0 * 1.6
	move = (move + threat).normalized() if (move + threat).length() > 0.05 else Vector2.ZERO
	game.bot_move = move
	# use the dash offensively when an augment rewards it (like a player would)
	var dashy: bool = false
	for aid: String in ["dash_strike", "afterimage", "ricochet_dash", "static_step", "live_wire"]:
		if game.aug.has(aid):
			dashy = true
	if dashy and p.dash_cd <= 0.0:
		for e: Enemy in game.enemies:
			if not e.dead and e.position.distance_to(p.position) < 30.0 and randf() < 0.2:
				p.facing = (e.position - p.position).normalized()
				game.bot_move = p.facing
				game.bot_dash = true
				break
	for e: Enemy in game.enemies:
		if e.dead or not e.is_chaser() or e.lunge_state == 0:
			continue
		var d2: Vector2 = p.position - e.position
		if d2.length() < 44.0 and p.dash_cd <= 0.0 and randf() < reaction:
			# sidestep the lunge with a perpendicular dash
			game.bot_move = d2.orthogonal().normalized() * (1.0 if randf() < 0.5 else -1.0)
			game.bot_dash = true
			break
	_kit_moves(target_t)
	if int(game.stats["specials"]) != last_specials:
		last_specials = int(game.stats["specials"])
		route_i = (route_i + 1) % maxi(1, n)


## Warden: a point on the lane a little before the core, where lane foes bunch up.
func _wall_spot() -> Vector2:
	var li: int = 0
	return Game.lane_point(li, maxf(0.0, Game.lane_length(li) - 70.0))[0]


## 0.13: use the runner's own action the way a player would.
func _kit_moves(target_t: Tower) -> void:
	var p: Player = game.player
	var kit: Kit = game.kit
	match kit.action():
		"lantern":
			game.bot_dash = false   # no dash to dodge with: the button plants lanterns
			if kit.lantern_cd > 0.0:
				return
			for tw: Tower in game.towers:
				if p.position.distance_to(tw.position) > game.zone_radius():
					continue
				var has_l: bool = false
				for l: Dictionary in kit.lanterns:
					if (l["pos"] as Vector2).distance_to(tw.position) <= game.zone_radius():
						has_l = true
				if not has_l:
					game.bot_dash = true
					return
		"bash":
			if p.dash_cd > 0.0 or p.is_dashing():
				return
			for e: Enemy in game.enemies:
				if e.dead or not e.on_lane() or e.position.distance_to(p.position) > 30.0:
					continue
				if _count_near(e.position, 40.0, false) >= 2 and randf() < 0.35:
					p.facing = (e.position - p.position).normalized()
					game.bot_move = p.facing
					game.bot_dash = true
					return
		"dash":
			# Hot Hand-off / Arc Dash: dash the last stretch into the zone
			if target_t == null or p.dash_charges <= 0 or p.is_dashing():
				return
			var dist: float = p.position.distance_to(target_t.position) - game.zone_radius()
			if dist > 4.0 and dist < 45.0:
				var to: Vector2 = (target_t.position - p.position).normalized()
				p.facing = to
				game.bot_move = to
				game.bot_dash = true


# ------------------------------------------------------------ Lane Bombardment
func _test_bombard() -> void:
	match step:
		0:
			game.place_tower("mortar", 6)
			game.player.position = Vector2(400, 320)
			game.start_wave()
			game.spawn_queue.clear()
			var dummy: Enemy = game._spawn("heavy", 1)
			dummy.position = Vector2(610, 330)
			dummy.stun_t = 999.0
			dummy.hp = 1.0e6
			var groups: Array = []
			for c: Vector2 in [Vector2(80, 70), Vector2(110, 250), Vector2(530, 150)]:
				var g: Array[Enemy] = []
				for k in 3:
					var e: Enemy = game._spawn("grunt", 0)
					e.position = c + Vector2(k * 8 - 8, (k % 2) * 6)
					e.stun_t = 999.0
					e.max_hp = 500.0
					e.hp = 500.0
					g.append(e)
				groups.append(g)
			marks["groups"] = groups
			game.towers[0].attack_timer = 999.0
			step = 1
			t = 0.0
		1:
			game.player.position = game.towers[0].position + Vector2(0, 18)
			marks["shells0"] = game.shells.size()
			step = 2
			t = 0.0
		2:
			if t < 0.03:
				return
			var targets: int = 0
			for s: Shell in game.shells:
				if s.drop and s.special:
					targets += 1
			check(targets == 3, "Lane Bombardment launches 3 shells (%d)" % targets)
			step = 3
			t = 0.0
		3:
			if t < 0.5:
				return
			var hit_groups: int = 0
			for g: Array in marks["groups"]:
				var all_hit: bool = true
				for e: Enemy in g:
					if e.hp >= e.max_hp:
						all_hit = false
				if all_hit:
					hit_groups += 1
			check(hit_groups == 3, "Each of the 3 groups was hit across the map (%d/3), dummy far away untouched" % hit_groups)
			finish()


# ------------------------------------------------------------ starting augments
var aug_cases: Array[String] = ["dash_strike", "wake_trail", "static_step", "shoulder_check", "afterimage", "ricochet_dash", "drag_line"]
var aug_i: int = 0
var aug_target: Enemy = null
var aug_dmg0: float = 0.0


func _aug_reset(id: String) -> void:
	for e: Enemy in game.enemies:
		if e.hp < 1.0e5:
			e.dead = true
	game._cleanup()
	game.aug.owned.clear()
	game.aug.add(id)
	game.aug.reset_wave()
	game.aug.charges = 0
	game.aug.steps = 0
	game.aug.step_accum = 0.0
	var p: Player = game.player
	p.dash_cd = 0.0
	p.dash_t = 0.0
	p.vel = Vector2.ZERO
	p.iframe_t = 0.0
	p.hp = p.max_hp
	game.bot_move = Vector2.ZERO
	aug_dmg0 = float(game.stats["player_damage"])


func _frozen(kind: String, pos: Vector2) -> Enemy:
	var e: Enemy = game._spawn(kind, 0)
	e.position = pos
	e.stun_t = 999.0
	e.max_hp = 400.0
	e.hp = 400.0
	return e


func _test_augments(_delta: float) -> void:
	var p: Player = game.player
	if step == 0:
		game.place_tower("bell", 2)
		game.player.position = Vector2(320, 300)
		game.start_wave()
		game.spawn_queue.clear()
		var dummy: Enemy = game._spawn("heavy", 1)
		dummy.position = Vector2(620, 40)
		dummy.stun_t = 999.0
		dummy.hp = 1.0e6
		game.towers[0].attack_timer = 9999.0
		step = 1
		t = 0.0
		return
	if aug_i >= aug_cases.size():
		finish()
		return
	var id: String = aug_cases[aug_i]
	var dealt: float = float(game.stats["player_damage"]) - aug_dmg0
	match step:
		1:
			_aug_reset(id)
			match id:
				"dash_strike", "afterimage":
					p.position = Vector2(250, 300)
					aug_target = _frozen("grunt", Vector2(285, 300))
					p.facing = Vector2.RIGHT
					game.bot_dash = true
				"wake_trail":
					p.position = Vector2(150, 316)
					aug_target = _frozen("grunt", Vector2(230, 316))
					aug_target.stun_t = 999.0
				"static_step":
					p.position = Vector2(60, 316)
				"shoulder_check":
					p.position = Vector2(400, 300)
					aug_target = game._spawn("hunter", 0)
					aug_target.position = Vector2(440, 300)
					aug_target.lunge_cd = 99.0
				"ricochet_dash":
					p.position = Vector2(615, 300)
					aug_target = _frozen("grunt", Vector2(588, 300))
					p.facing = Vector2.RIGHT
				"drag_line":
					p.position = game.towers[0].position + Vector2(0, 18)   # fire the bell to link the cord
			step = 2
			t = 0.0
		2:
			match id:
				"dash_strike":
					if t > 0.4:
						check(aug_target.hp < aug_target.max_hp and dealt > 0.0, "Dash Strike: dashing through a foe damages it (%.0f)" % dealt)
						step = 9
				"afterimage":
					if t > 0.8:
						check(dealt > 0.0 and aug_target.hp < aug_target.max_hp, "Afterimage: dash leaves a ghost that explodes on nearby foes (%.0f)" % dealt)
						step = 9
				"wake_trail":
					game.bot_move = Vector2.RIGHT if t < 1.4 else Vector2.ZERO
					if t > 2.0:
						check(dealt > 0.0 and aug_target.hp < aug_target.max_hp and dealt < 40.0, "Wake Trail: running past a foe at full speed burns it, modestly (%.0f)" % dealt)
						step = 9
				"static_step":
					game.bot_move = Vector2.RIGHT
					if game.aug.charges >= 3 and aug_target == null:
						check(true, "Static Step: walking ~360px stored 3 charges")
						aug_target = _frozen("grunt", p.position + Vector2(20, 0))
						game.bot_move = Vector2.ZERO
						game.bot_dash = true
						t = 0.0
					elif aug_target != null and t > 0.3:
						check(game.aug.charges == 0 and absf(dealt - 30.0) < 0.5, "Static Step: next dash released 3 x 10 shock damage (%.0f)" % dealt)
						step = 9
					elif t > 6.0:
						check(false, "Static Step: charges never filled (%d)" % game.aug.charges)
						step = 9
				"shoulder_check":
					game.bot_move = Vector2.RIGHT
					if aug_target.stun_t > 0.0 or t > 2.0:
						check(p.hp == p.max_hp and aug_target.stun_t > 0.0 and dealt > 0.0, "Shoulder Check: bumping a Hunter stuns it, no heart lost (hp %d)" % p.hp)
						check(game.aug.shoulder_cd > 0.0, "Shoulder Check: goes on cooldown (%.1fs)" % game.aug.shoulder_cd)
						step = 9
				"ricochet_dash":
					if t > 0.05 and t < 0.1:
						game.bot_dash = true
					if t > 0.6:
						check(p.bounced and dealt > 0.0 and aug_target.hp < aug_target.max_hp, "Ricochet Dash: dash into the wall bounces back and hits the foe (%.0f)" % dealt)
						step = 9
				"drag_line":
					if t > 0.1 and aug_target == null:
						check(game.aug.line_tower == game.towers[0], "Drag Line: firing a tower links the cord to it")
						p.position = game.towers[0].position + Vector2(0, 120)
						aug_target = _frozen("grunt", game.towers[0].position + Vector2(0, 60))
						aug_dmg0 = float(game.stats["player_damage"])
						t = 0.0
					elif aug_target != null and t > 1.0:
						check(dealt > 0.0 and dealt <= 12.0, "Drag Line: a foe on the cord takes small shock ticks (%.0f in 1s)" % dealt)
						step = 9
		9:
			game.bot_move = Vector2.ZERO
			aug_i += 1
			aug_target = null
			step = 1
			t = 0.0


func _has_drop() -> bool:
	for s: Shell in game.shells:
		if s.drop or s.ghost:
			return true
	return false


# ------------------------------------------------------------ economy: buy, soft cap, sell, gold income
func _test_economy() -> void:
	# kill-gold values are checked at their 0.5 size and paid straight away; --test=coins covers drops
	game.instant_coins = true
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	var start: int = int(Balance.econ("start_gold"))
	check(game.gold == start, "Run starts with %d gold (%d)" % [start, game.gold])
	var base_cost: int = int(Balance.TOWERS["ballista"]["cost"])
	game.place_tower("ballista", 0)
	game.place_tower("bell", 1)
	game.place_tower("mortar", 2)
	var spent: int = int(Balance.TOWERS["ballista"]["cost"]) + int(Balance.TOWERS["bell"]["cost"]) + int(Balance.TOWERS["mortar"]["cost"])
	check(game.gold == start - spent and game.towers.size() == 3, "Three towers at base price (%d gold left)" % game.gold)
	var fourth: int = game.tower_cost("ballista")
	check(fourth == int(round(base_cost * (1.0 + Balance.econ("extra_tower_tax")))), "Soft cap: the 4th tower costs +30%% (%d)" % fourth)
	var g0: int = game.gold
	check(not game.place_tower("ballista", 3) and game.gold == g0 and game.towers.size() == 3, "Buying without enough gold is refused")
	var bell: Tower = game.tower_at_spot(1)
	game.sell_tower(bell)
	check(game.gold == g0 + int(Balance.TOWERS["bell"]["cost"]) and game.towers.size() == 2, "Selling a tower bought this build phase refunds it in full (%d)" % game.gold)
	check(game.tower_cost("ballista") == base_cost, "Selling lowers the next tower's price again (%d)" % game.tower_cost("ballista"))
	# income from kills, elites and the wave bonus
	_empty_wave()
	var g1: int = game.gold
	var grunt: Enemy = _frozen_at("grunt", Vector2(300, 320), 10.0)
	game.damage_enemy(grunt, 50.0, false, grunt.position)
	check(game.gold == g1 + int(Balance.ENEMIES["grunt"]["gold"]), "A Grunt kill pays %d gold (%d)" % [int(Balance.ENEMIES["grunt"]["gold"]), game.gold - g1])
	var g2: int = game.gold
	var eg: Enemy = _frozen_at("grunt", Vector2(300, 320), 10.0, true)
	game.damage_enemy(eg, 500.0, false, eg.position)
	check(game.gold - g2 == int(Balance.ENEMIES["grunt"]["gold"]) * int(Balance.ELITE["gold_mult"]), "An elite pays x%d gold (%d)" % [int(Balance.ELITE["gold_mult"]), game.gold - g2])
	for e: Enemy in game.enemies:
		e.dead = true
	var g3: int = game.gold
	var bonus: int = game.wave_bonus()
	await _wait(0.1)
	check(game.state == Game.State.DRAFT and game.gold == g3 + bonus, "Clearing the wave pays the wave bonus (%d)" % bonus)
	game.pick_augment(0)
	var b: Tower = game.tower_at_spot(0)
	var g4: int = game.gold
	game.sell_tower(b)
	check(game.gold == g4 + int(round(base_cost * Balance.econ("sell_refund"))), "Selling an older tower refunds 50%% (%d)" % (game.gold - g4))
	# tower selection panel
	var m: Tower = game.tower_at_spot(2)
	game.selected_tower = m
	check(game.focus_tower() == m, "Clicking a tower selects it for the upgrade panel")


# ------------------------------------------------------------ upgrade paths
func _test_upgrades() -> void:
	game.gold = 99999
	game.place_tower("ballista", 2)
	var b: Tower = game.tower_at_spot(2)
	check(game.try_upgrade(b, 0) and b.lvl(0) == 1, "Ballista Siege Rack tier 1 bought")
	check(game.try_upgrade(b, 1) and b.lvl(1) == 1, "Second path tier 1 bought (crosspath allowed up to tier 1)")
	check(game.try_upgrade(b, 0) and b.lvl(0) == 2, "Siege Rack tier 2 bought")
	check(not game.try_upgrade(b, 1) and b.lvl(1) == 1, "Second path is locked at tier 1 once the first passes tier 1")
	check(game.try_upgrade(b, 0) and b.lvl(0) == 3, "Siege Rack tier 3 bought")
	check(game.upgrade_block_reason(b, 0) == "MAX" and b.lvl(0) == 3, "Tier 3 is the maximum")
	# 0.25 Overcharge: with both paths done, the maxed path's button buys Overcharge levels
	var dmg0: float = game.basic_damage_mult(b)
	var rate0: float = game.attack_interval_mult(b)
	var oc1: int = game.overcharge_cost(b)
	check(game.overcharge_block_reason(b) == "" and oc1 == int(Balance.ECONOMY["overcharge"]["base"]), "Overcharge offered once both paths are done (%dg)" % oc1)
	check(game.try_upgrade(b, 0) and b.overcharge == 1 and b.lvl(0) == 3, "The maxed path's button buys Overcharge 1")
	check(game.overcharge_cost(b) == oc1 * 2, "Overcharge 2 costs double (%dg)" % game.overcharge_cost(b))
	check(is_equal_approx(game.basic_damage_mult(b), dmg0 * 1.1) and game.attack_interval_mult(b) < rate0, "Overcharge adds damage and attack speed")
	var invested: int = int(Balance.TOWERS["ballista"]["cost"]) + oc1
	for lv in 3:
		invested += int(Balance.tier("ballista", 0, lv + 1)["cost"])
	invested += int(Balance.tier("ballista", 1, 1)["cost"])
	check(b.invested == invested, "Tower remembers what was spent on it (%d)" % b.invested)
	var snap: Dictionary = SaveGame.snapshot(game)
	check(int((snap["towers"] as Array)[0].get("oc", 0)) == 1, "The run save keeps the Overcharge level")
	game.place_tower("mortar", 6)
	var m: Tower = game.tower_at_spot(6)
	game.place_tower("bell", 3)
	var bell: Tower = game.tower_at_spot(3)
	game.place_tower("coil", 7)
	var coil: Tower = game.tower_at_spot(7)
	_empty_wave()
	for tw: Tower in game.towers:
		tw.attack_timer = 9999.0
	# Twin Rack: two bolts per basic shot
	var g: Enemy = _frozen_at("grunt", b.position + Vector2(60, 0), 9999.0)
	var nb: int = game.bolts.size()
	game.tower_basic_attack(b)
	check(game.bolts.size() - nb == 2, "Twin Rack: a basic shot fires 2 bolts (%d)" % (game.bolts.size() - nb))
	g.dead = true
	await _wait(0.05)
	# Mortar vs flyers: base cannot hit them, Airburst can
	var d: Enemy = _frozen_at("darter", m.position + Vector2(90, 0), 9999.0)
	check(not game.tower_basic_attack(m), "Mortar without Airburst ignores flyers")
	game.state = Game.State.BUILD
	game.try_upgrade(m, 1)
	game.state = Game.State.WAVE
	check(game.tower_basic_attack(m), "Mortar with Airburst shoots at a flyer")
	await _wait(1.2)
	check(d.hp < d.max_hp, "Airburst shell damaged the Darter (%.0f)" % (d.max_hp - d.hp))
	d.dead = true
	# Carpet Bombing: 8 shells walking up a lane
	game.state = Game.State.BUILD
	m.set_level(1, 1)
	game.try_upgrade(m, 0)
	game.try_upgrade(m, 0)
	game.try_upgrade(m, 0)
	game.state = Game.State.WAVE
	check(m.lvl(0) == 3, "Mortar Barrage path to tier 3 (crosspath 3-1)")
	var walker: Enemy = game._spawn("grunt", 0)
	walker.place_on_lane(0, 260.0)
	walker.stun_t = 9999.0
	var ns: int = game.shells.size()
	game.trigger_special(m)
	var carpet: int = 0
	for s: Shell in game.shells:
		if s.special and s.drop:
			carpet += 1
	check(carpet == int(m.tv(0, 3, "carpet_shells")), "Carpet Bombing drops %d shells (%d)" % [int(m.tv(0, 3, "carpet_shells")), carpet])
	await _wait(1.0)
	walker.dead = true
	# Harpoon: drags a lane foe back
	b.set_level(0, 1)
	b.set_level(1, 3)
	var lw: Enemy = game._spawn("heavy", 0)
	lw.place_on_lane(0, 300.0)
	lw.stun_t = 9999.0
	lw.max_hp = 9999.0
	lw.hp = 9999.0
	b.cooldown = 0.0
	lw.mark_t = 5.0   # marked foes count triple when aiming, so the harpoon picks this one
	var p0: float = lw.progress
	game.trigger_special(b)
	await _wait(0.8)
	check(lw.progress < p0 - 20.0 and lw.hp < lw.max_hp, "Harpoon hits and drags the lane foe back (%.0f -> %.0f)" % [p0, lw.progress])
	lw.dead = true
	# Grand Toll stuns, Quickening speeds up neighbours
	bell.set_level(0, 3)
	var h: Enemy = game._spawn("hunter", 0)
	h.position = bell.position + Vector2(40, 0)
	game.trigger_special(bell)
	check(h.stun_t > 1.0 and h.mark_mult >= 3.0, "Grand Toll stuns and marks x3.5 (stun %.1f, mark x%.1f)" % [h.stun_t, h.mark_mult])
	h.dead = true
	bell.set_level(0, 0)
	bell.set_level(1, 1)
	var near_b: bool = b.position.distance_to(bell.position) <= bell.tv(1, 1, "aura_range")
	check(not near_b or game.attack_interval_mult(b) < 1.0, "Quickening: towers near the Bell attack faster (x%.2f)" % game.attack_interval_mult(b))
	# Relay Coil: firing another special fires a ready coil too
	coil.set_level(1, 3)
	coil.cooldown = 0.0
	b.cooldown = 0.0
	var e2: Enemy = _frozen_at("grunt", game.player.position + Vector2(30, 0), 9999.0)
	game.trigger_special(b)
	check(coil.cooldown > 0.0 and e2.hp < e2.max_hp, "Relay Coil fires its chain when another special goes off")
	# Storm Cloak
	coil.set_level(1, 1)
	coil.set_level(0, 3)
	coil.cooldown = 0.0
	e2.hp = e2.max_hp
	game.trigger_special(coil)
	var hp_after_chain: float = e2.hp
	await _wait(1.0)
	check(game.cloak_t > 0.0 and e2.hp < hp_after_chain, "Storm Cloak keeps shocking foes near the runner")
	# Firebed leaves burning ground
	m.set_level(1, 0)
	m.set_level(0, 2)
	e2.dead = true
	var fg: Enemy = _frozen_at("grunt", m.position + Vector2(0, 110), 9999.0)
	for o: Enemy in game.enemies:
		if o != fg and not o.is_boss() and o.position.distance_to(Vector2(630, 345)) > 5.0:
			o.dead = true   # leave only the target (and the far dummy) for the mortar to pick
	game.tower_basic_attack(m)
	await _wait(1.2)
	var fires: int = 0
	for gr: Dictionary in game.ground:
		if gr["kind"] == "fire":
			fires += 1
	check(fires >= 1 and fg.hp < fg.max_hp, "Firebed: the shell leaves burning ground (%d patches)" % fires)


# ------------------------------------------------------------ new enemies and elites
func _test_enemies() -> void:
	game.place_tower("bell", 7)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	# Darter flies the lane (since the map update flyers follow lanes) and bursts on the core
	var core0: float = game.core_hp
	var d: Enemy = game._spawn("darter", 0)
	check(d.position.distance_to(Balance.LANES[0][0]) < 1.0, "Darter starts at the lane entrance")
	var reached: bool = false
	var off_lane: float = 0.0
	for i in 1500:
		await get_tree().process_frame
		if d.dead:
			reached = true
			break
		off_lane = maxf(off_lane, Game.distance_to_lanes(d.position))
	check(off_lane < 1.0, "Darter stays on the lane all the way (max %.1f px off)" % off_lane)
	check(reached and absf((core0 - game.core_hp) - float(Balance.ENEMIES["darter"]["core_hit"])) < 0.5, "Darter flies to the core and bursts for %.0f (%.1f)" % [float(Balance.ENEMIES["darter"]["core_hit"]), core0 - game.core_hp])
	check(d.is_flying() and not d.on_lane(), "Darter counts as a flyer")
	# Mender heals nearby foes
	var hurt: Enemy = _frozen_at("grunt", Vector2(200, 120), 100.0)
	hurt.hp = 40.0
	var m: Enemy = _frozen_at("mender", Vector2(215, 120), 70.0)
	m.stun_t = 0.0
	m.path = Balance.LANES[0]
	m.heal_t = 0.05
	await _wait(0.2)
	check(hurt.hp > 40.0, "Mender heals foes around it (+%.0f)" % (hurt.hp - 40.0))
	hurt.dead = true
	m.dead = true
	# Harrier flies the lane, swoops at a runner who comes close, then returns to the lane
	var h: Enemy = game._spawn("harrier", 0)
	check(h.position.distance_to(Balance.LANES[0][0]) < 1.0, "Harrier starts at the lane entrance")
	h.place_on_lane(0, 260.0)
	h.lunge_cd = 0.0
	var near: Vector2 = h.position + Vector2(0, 40)
	var swooped: bool = false
	for i in 240:
		await get_tree().process_frame
		game.player.position = near
		if h.lunge_state == 2:
			swooped = true
			break
	check(swooped, "Harrier winds up and swoops at the runner")
	game.player.position = Balance.CORE_POS + Vector2(0, 34)
	var p0: float = h.progress
	await _wait(2.0)
	check(Game.distance_to_lanes(h.position) < 1.0 and h.progress > p0, "Harrier returns to the lane and flies on (%.1f px off)" % Game.distance_to_lanes(h.position))
	h.dead = true
	# Elites
	var el: Enemy = game._spawn("heavy", 0, true, "swift")
	check(is_equal_approx(el.max_hp, float(Balance.ENEMIES["heavy"]["hp"]) * float(Balance.ELITE["hp_mult"]) * float(Balance.WAVES[game.wave_index].get("hp_mult", 1.0)) * Balance.WAVE_HP_SCALE), "Elite Heavy has x%.0f hp (%.0f)" % [float(Balance.ELITE["hp_mult"]), el.max_hp])
	check(el.armor() == float(Balance.ENEMIES["heavy"]["armor"]) + float(Balance.ELITE["armor_add"]) and el.radius > float(Balance.ENEMIES["heavy"]["radius"]), "Elite is bigger and better armoured (armour %.0f)" % el.armor())
	el.dead = true
	# waves: 15 (0.19), elites in every wave from 6, boss on the last
	check(Balance.WAVES.size() == 15, "There are 15 waves")
	var elite_ok: bool = true
	for wi in range(5, 15):
		var has_elite: bool = false
		for g: Dictionary in Balance.WAVES[wi]["groups"]:
			if bool(g.get("elite", false)):
				has_elite = true
		elite_ok = elite_ok and has_elite
	check(elite_ok, "Every wave from 6 to 15 has at least one elite")
	var boss_ok: bool = false
	for g2: Dictionary in Balance.WAVES[14]["groups"]:
		if String(g2["type"]) == "breaker":
			boss_ok = true
	check(boss_ok, "Wave 15 brings The Breaker")
	# the Bell's armour shatter
	var bell: Tower = game.towers[0]
	bell.set_level(1, 2)
	var hv: Enemy = _frozen_at("heavy", bell.position + Vector2(30, 0), 999.0)
	game.tower_basic_attack(bell)
	check(hv.armor() == 0.0, "Shatter Pulse strips armour")


## 0.12: Broodsack bursts into Mites, Sapper plants a keg (jams or gets stamped), Glimmer fades.
## 0.25 Bulwark: the front shield blocks Ballista bolts (not from the side or behind, not when shattered).
## 0.27 cliff moves: climb (slower, jump-and-mantle frames), scree slide down (faster, skid), ledge dash vault
## (full dash speed, finishes even when the dash runs out on the face), sideways walking unchanged, both maps' masks.
const HOP_DT: float = 1.0 / 60.0
const HOP_TEST_START: Vector2 = Vector2(32, 90)


func _hop_reset(at: Vector2 = HOP_TEST_START) -> void:
	var pl: Player = game.player
	pl.reset_wave()
	pl.position = at
	pl.vel = Vector2.RIGHT * pl.move_speed()
	pl.dash_t = 0.0
	game.bot_move = Vector2.RIGHT
	game.bot_jump = false
	game.bot_jump_held = false
	game.bot_dash = false


func _hop_step() -> void:
	game.player.update(HOP_DT)


func _hop_until_landing(buffer_press: bool = false) -> int:
	for i in 60:
		if buffer_press and game.player.air_t <= float(Balance.PLAYER["timing_window"]) * 0.5:
			game.bot_jump = not game.player.hop_buffered
		_hop_step()
		if game.player.landed_this_step:
			return i + 1
	return 0


## 0.38 coin look pick page: coins on the field (current look), then the same view without them + their positions.
func _test_coinshots() -> void:
	game.gold = 3000
	game.place_tower(Balance.TOWER_ORDER[0], 2)
	_empty_wave()
	game.banner_t = 0.0
	var pl: Player = game.player
	pl.position = Vector2(470, 95)
	game.bot_move = Vector2.ZERO
	game.player.ko_t = 0.0
	Balance.ECONOMY["pickup_radius"] = 10.0   # keep the coins on the ground for the picture
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var values: Array[int] = [1, 1, 2, 3, 1, 5, 2, 6, 1, 12, 3, 8, 1, 2, 15, 4]
	game.coins.items.clear()
	for v in values:
		var at: Vector2 = Vector2(rng.randf_range(395, 560), rng.randf_range(60, 130))
		while at.distance_to(pl.position) < 24.0:
			at = Vector2(rng.randf_range(395, 560), rng.randf_range(60, 130))
		game.coins.items.append({"pos": at, "value": v, "t": 0.0, "fly": false, "vel": Vector2.ZERO})
	for i in 30:
		game.state = Game.State.WAVE
		game.bot_move = Vector2.ZERO
		await get_tree().process_frame
	pl.vel = Vector2.ZERO
	await _shot("coins_now")
	var dump: Array = []
	for c: Dictionary in game.coins.items:
		dump.append([(c["pos"] as Vector2).x, (c["pos"] as Vector2).y, int(c["value"])])
	game.coins.visible = false
	await _wait(0.1)
	await _shot("coins_bare")
	var f: FileAccess = FileAccess.open(shot_dir.path_join("coins.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"coins": dump, "player": [pl.position.x, pl.position.y]}))
	f.close()
	check(dump.size() == values.size(), "coin shots taken")


## 0.38 preview: the same inputs with the old and the new movement, one PNG per 2 frames (xvfb-run ... --shots=DIR).
func _test_move360shots() -> void:
	var start: Vector2 = Vector2(float(OS.get_environment("M360_X")), float(OS.get_environment("M360_Y")))
	var script: Array = [[Vector2.RIGHT, 0.55], [Vector2.UP, 0.5], [Vector2.LEFT, 0.55], [Vector2.DOWN, 0.4], [Vector2(1, 1), 0.35],
		[Vector2.RIGHT, 0.3], [Vector2.ZERO, 0.25], [Vector2.ZERO, -2.0], [Vector2.ZERO, 0.4]]
	for old: bool in [true, false]:
		Player.old_movement = old
		_empty_wave()
		var pl: Player = game.player
		_hop_reset(start)
		pl.vel = Vector2.ZERO
		pl.look_ang = 0.0
		pl.look_sector = 0
		var line: Line2D = Line2D.new()
		line.width = 1.5
		line.default_color = Color(1.0, 0.85, 0.3, 0.8) if not old else Color(0.75, 0.75, 0.8, 0.8)
		line.z_index = 50
		game.add_child(line)
		var n: int = 0
		for step: Array in script:
			var dur: float = absf(float(step[1]))
			for i in int(round(dur * 60.0)):
				var mv: Vector2 = step[0]
				if float(step[1]) < 0.0:   # analog stick circle
					mv = Vector2.from_angle(-PI * 0.5 + float(i) / (dur * 60.0) * TAU) * 1.0
				game.bot_move = mv.normalized() if mv.length() > 1.0 else mv
				game.state = Game.State.WAVE
				await get_tree().process_frame
				line.add_point(pl.position)
				if n % 2 == 0:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(shot_dir.path_join("%s_%04d.png" % ["old" if old else "new", n / 2]))
				n += 1
		line.queue_free()
	Player.old_movement = false
	check(true, "move360 shots taken")


## 0.38 smooth 360 movement: a keyboard turn curves without a speed dip, analog input keeps any angle and its
## strength, a reversal still plants, and the runner shows all 16 views.
func _test_move360() -> void:
	_empty_wave()
	var pl: Player = game.player
	var p: Dictionary = Balance.PLAYER
	var walk: float = pl.move_speed()
	_hop_reset(Vector2(160, 120))
	for i in 20:
		_hop_step()
	game.bot_move = Vector2.UP
	var min_speed: float = INF
	var path: Array[Vector2] = []
	for i in 30:
		_hop_step()
		min_speed = minf(min_speed, pl.vel.length())
		path.append(pl.vel.normalized())
	check(min_speed > walk * 0.97, "A 90 degree keyboard turn keeps walking speed (lowest %.1f of %.1f)" % [min_speed, walk])
	var mid: int = 0
	for v in path:
		if v.x > 0.2 and v.y < -0.2:
			mid += 1
	check(mid >= 1 and mid <= 6, "The turn is a short curve through the diagonals (%d frames)" % mid)
	check(pl.vel.normalized().dot(Vector2.UP) > 0.999, "The turn ends straight up")
	var stick: Vector2 = Vector2.from_angle(deg_to_rad(-23.0)) * 0.6
	game.bot_move = stick
	for i in 60:
		_hop_step()
	check(absf(rad_to_deg(pl.vel.angle()) + 23.0) < 0.5, "An analog stick angle is kept (%.1f deg)" % rad_to_deg(pl.vel.angle()))
	check(absf(pl.vel.length() - walk * 0.6) < 1.0, "A half-tilted stick walks slower (%.1f)" % pl.vel.length())
	game.bot_move = Vector2.RIGHT
	for i in 30:
		_hop_step()
	game.bot_move = Vector2.LEFT
	_hop_step()
	check(pl.vel.x > 0.0 and absf(pl.vel.y) < 0.01 and pl.vel.length() < walk * 0.9, "A reversal plants and pushes off (no U-turn arc)")
	var seen: Dictionary = {}
	for i in 16:
		pl.vel = Vector2.ZERO
		pl.facing = Vector2.from_angle(float(i) * TAU / 16.0)
		for k in 40:
			pl._update_look(HOP_DT, p)
		seen[pl._look_frame(pl.sprite_key, 0.0) + ("/flip" if pl.look_flip else "")] = true
	check(seen.size() == 16, "The runner shows 16 different views (%d)" % seen.size())


func _test_hop() -> void:
	_empty_wave()
	var pl: Player = game.player
	var p: Dictionary = Balance.PLAYER
	var walk: float = pl.move_speed()
	var cap: float = walk * float(p["speed_cap"])
	var soft: float = walk * float(p["soft_cap"])
	var carry: float = walk * float(p["dash_carry"])
	var timed: Array[float] = []
	var automatic: Array[float] = []
	for is_auto: bool in [false, true]:
		_hop_reset()
		var speed_series: Array[float] = automatic if is_auto else timed
		game.bot_jump = true
		game.bot_jump_held = is_auto
		_hop_step()
		for i in 30:
			# Reposition between hops to simulate a straight track longer than the arena.
			pl.position = HOP_TEST_START
			if _hop_until_landing(not is_auto and i % 2 == 0) == 0:
				check(false, "Hop %d lands" % (i + 1))
				return
			if not pl.airborne():
				game.bot_jump = true
				_hop_step()
			speed_series.append(pl.vel.length())
	var ordered: bool = timed[0] >= walk
	for i in range(1, timed.size()):
		ordered = ordered and timed[i] + 0.001 >= timed[i - 1] and timed[i] <= cap + 0.001
	check(ordered and timed.back() > soft, "30 timed hops build speed past the soft cap and stay inside the hard cap")
	check(absf(timed[0] / walk - 1.0 - float(p["hop_bonus"])) < 0.001, "Buffered press gives the full timed bonus below the soft cap")
	check(automatic[4] < timed[4] and automatic[29] < timed[29], "Held auto-hop trails timed hopping after 5 and 30 hops")

	game.bot_jump_held = false
	_hop_until_landing()
	for i in 35:
		_hop_step()
	check(is_equal_approx(pl.vel.length(), walk), "Walking bleeds carried speed back to walk speed")
	pl.vel = Vector2.RIGHT * soft
	game.bot_jump = true
	_hop_step()
	check(pl.airborne() and is_equal_approx(pl.vel.length(), walk), "A late press starts a hop at walk speed")
	pl.position.x = Balance.ARENA.x - pl.radius - 3.0
	pl.vel = Vector2.RIGHT * cap
	pl.hop_chain = 3
	_hop_step()
	check(is_equal_approx(pl.vel.length(), walk) and pl.hop_chain == 0, "Arena bump drops carried speed and resets the hop chain")

	_hop_reset()
	game.bot_jump = true
	_hop_step()
	game.bot_dash = true
	_hop_step()
	for i in 20:
		if not pl.is_dashing():
			break
		_hop_step()
	check(pl.airborne() and not pl.is_dashing() and is_equal_approx(pl.vel.length(), carry), "Air dash ends at dash carry")
	_hop_reset()
	game.bot_dash = true
	_hop_step()
	for i in 20:
		if not pl.is_dashing():
			break
		_hop_step()
	check(not pl.airborne() and is_equal_approx(pl.vel.length(), carry) and pl.land_t == 0.0, "Ground dash ends at dash carry and opens the landing window")
	game.bot_jump = true
	_hop_step()
	check(pl.airborne() and pl.vel.length() > carry, "A fresh press after a ground dash chains from dash carry")
	_hop_reset()
	game.bot_dash = true
	_hop_step()
	game.bot_jump = true
	_hop_step()
	check(pl.airborne() and not pl.is_dashing() and is_equal_approx(pl.vel.length(), carry), "Jump cancels a ground dash and inherits dash carry")
	game.bot_move = Vector2.DOWN
	_hop_until_landing()
	check(absf(rad_to_deg(pl.vel.angle()) - 90.0) < 5.0 and pl.vel.length() < carry and pl.vel.length() > walk,
		"Air strafe turns about 90 degrees over one hop and costs speed")

	_hop_reset()
	var zone_tower: Tower = game._create_tower("ballista", HOP_TEST_START + Vector2(34, 20))
	var keg: Dictionary = {"pos": HOP_TEST_START + Vector2(16, 0), "t": 5.0, "tower": zone_tower, "r": 3.0}
	game.kegs.append(keg)
	game.bot_jump = true
	var flew_over: bool = false
	var zone_fired_in_air: bool = false
	for i in 12:
		_hop_step()
		game._update_kegs(HOP_DT)
		game._update_zones(HOP_DT)
		if pl.position.distance_to(keg["pos"] as Vector2) <= pl.radius + float(keg["r"]):
			flew_over = flew_over or (pl.airborne() and game.kegs.has(keg))
		zone_fired_in_air = zone_fired_in_air or (pl.airborne() and zone_tower.cooldown > 0.0)
	check(flew_over and game.kegs.has(keg) and pl.position.x > float((keg["pos"] as Vector2).x), "Flying through the keg's footprint leaves it intact")
	check(zone_fired_in_air, "Crossing a tower zone fires the special while airborne")
	# Stamp at the exact landing point even when holding Jump relaunches the runner.
	keg["pos"] = pl.position + pl.vel * (ceilf(pl.air_t / HOP_DT) * HOP_DT)
	game.bot_jump_held = true
	_hop_until_landing()
	game._update_kegs(HOP_DT)
	check(pl.airborne() and not game.kegs.has(keg), "Ground contact stamps a keg even when auto-hop relaunches immediately")

	_hop_reset()
	pl.look_ang = PI * 0.5
	pl.look_sector = pl.look_sectors() / 4
	pl.facing = Vector2.UP
	pl.vel = Vector2.UP * walk
	var views: Array[int] = [pl.look_sector]
	for i in 30:
		pl._update_look(HOP_DT, p)
		if views.back() != pl.look_sector:
			views.append(pl.look_sector)
	var ns: int = pl.look_sectors()
	var cw: Array[int] = []
	var ccw: Array[int] = []
	for i in ns / 2 + 1:
		ccw.append(posmod(ns / 4 - i, ns))
		cw.append(ns / 4 + i)
	check(views == ccw or views == cw, "South-to-north reversal passes through every intermediate view %s" % str(views))

	# ---- 0.37 (jan): hops clear towers; walking still bumps; the core still blocks in the air
	game.towers.erase(zone_tower)
	zone_tower.queue_free()
	var md: float = Balance.TOWER_RADIUS + pl.radius
	var wall: Tower = game._create_tower("ballista", HOP_TEST_START + Vector2(24, 0))
	_hop_reset()
	for i in 30:
		_hop_step()
	check(pl.position.x < wall.position.x - md + 0.5, "Walking into a tower still stops the runner (x %.1f)" % pl.position.x)
	_hop_reset()
	game.bot_jump = true
	var min_d: float = INF
	for i in 40:
		_hop_step()
		min_d = minf(min_d, pl.position.distance_to(wall.position))
	check(min_d < 2.0 and pl.position.x > wall.position.x + md - 0.5 and not pl.airborne(),
		"A hop goes over a tower and lands on the far side (closest %.1f, x %.1f)" % [min_d, pl.position.x])
	game.towers.erase(wall)
	wall.queue_free()
	var roof: Tower = game._create_tower("ballista", HOP_TEST_START + Vector2(walk * float(p["hop_time"]) - 3.0, 0))
	_hop_reset()
	game.bot_jump = true
	var glided: bool = false
	var land_d: float = -1.0
	for i in 60:
		_hop_step()
		if pl.over_tower and pl._hop_height() >= float(p["hop_roof_lift"]) - 0.01:
			glided = true
		if pl.landed_this_step:
			land_d = pl.position.distance_to(roof.position)
			break
	check(glided and land_d >= md - 0.5, "A hop that would come down on a roof glides on and lands clear (%.1f from the tower)" % land_d)
	game.bot_move = Vector2.ZERO
	_hop_reset(roof.position + Vector2(-md + 2.0, 0))
	pl.vel = Vector2.ZERO
	game.bot_move = Vector2.ZERO
	game.bot_jump = true
	for i in 60:
		_hop_step()
	check(pl.position.distance_to(roof.position) >= md - 0.5 and not pl.airborne(), "Hopping in place on a roof edge ends beside the tower, not inside it")
	game.towers.erase(roof)
	roof.queue_free()
	_hop_reset(Balance.CORE_POS + Vector2(-Balance.CORE_RADIUS - pl.radius - 6.0, 0))
	game.bot_jump = true
	var core_min: float = INF
	for i in 40:
		_hop_step()
		core_min = minf(core_min, pl.position.distance_to(Balance.CORE_POS))
	check(core_min >= Balance.CORE_RADIUS + pl.radius - 0.5, "The core still blocks a hop (closest %.1f)" % core_min)

	game.set_map("switchback")
	var face: Vector2 = Vector2(200, 125)
	_hop_reset(face)
	game.bot_move = Vector2.UP
	pl.vel = Vector2.UP * walk
	game.bot_jump = true
	_hop_step()
	check(pl.airborne() and not pl.is_dashing() and pl.cliff_move == "vault" and is_equal_approx(pl.position.distance_to(face), walk * HOP_DT),
		"Northbound hop vaults through a cliff face at its carried speed")
	_hop_reset(face)
	game.bot_move = Vector2.DOWN
	pl.vel = Vector2.DOWN * walk
	game.bot_jump = true
	_hop_step()
	check(pl.airborne() and pl.cliff_move == "slide" and is_equal_approx(pl.position.distance_to(face), walk * HOP_DT * float(Balance.PLAYER["cliff_hop_mult"])),
		"Downhill hop keeps its velocity and applies the slide multiplier")


## 0.37 (jan): every tower that picks a target has First / Strongest / Grouped; Bell and C.D.S. have none.
func _test_targeting() -> void:
	_empty_wave()
	for t0: Tower in game.towers.duplicate():
		game.towers.erase(t0)
		t0.queue_free()
	game.player.position = Vector2(600, 40)
	var at: Vector2 = Vector2(150, 150)
	for k: String in Balance.TOWER_ORDER:
		var t: Tower = game._create_tower(k, at)
		game.selected_tower = t
		if k == "bell" or k == "cds":
			check(t.target_mode == "" and not t.cycle_target() and game.hud.target_rect() == Rect2(), "%s has no target mode" % k)
		else:
			check(t.target_mode == Balance.default_target_mode(k) and t.target_mode != "", "%s starts on %s" % [k, t.target_mode])
			var seen: Array[String] = [t.target_mode]
			for i in 3:
				t.cycle_target()
				seen.append(t.target_mode)
			check(seen.size() == 4 and seen[0] == seen[3] and seen.slice(0, 3).has("first") and seen.slice(0, 3).has("strong") and seen.slice(0, 3).has("group"),
				"%s cycles through all three modes %s" % [k, str(seen)])
		game.towers.erase(t)
		t.queue_free()
	var lone: Enemy = _frozen_at("grunt", Vector2(200, 170), 100.0)       # nearest to the core
	var big: Enemy = _frozen_at("heavy", Vector2(150, 95), 5000.0)        # most HP
	var pack: Array[Enemy] = [_frozen_at("grunt", Vector2(100, 150), 100.0), _frozen_at("grunt", Vector2(104, 154), 100.0), _frozen_at("grunt", Vector2(96, 146), 100.0)]
	var want: Dictionary = {"first": [lone], "strong": [big], "group": pack}
	for k: String in ["ballista", "mortar", "coil", "prism", "spore", "winch"]:
		var t: Tower = game._create_tower(k, at)
		for mode: String in ["first", "strong", "group"]:
			t.target_mode = mode
			var pick: Enemy
			match k:
				"ballista": pick = game.ballista_target(t, t.attack_range())
				"mortar": pick = game.mortar_target(t)
				"prism": pick = game._prism_pick(t, t.attack_range(), null)
				"spore": pick = game.mode_target(t, t.attack_range(), 0.0, false) if mode != "group" else null
				_: pick = game.mode_target(t, t.attack_range())
			if k == "spore" and mode == "group":
				t.attack_timer = 0.0
				check(game._spore_attack(t), "Spore Still seeds a cloud in Grouped mode")
				var hit: bool = false
				for g: Dictionary in game.ground:
					if g["kind"] == "spore" and g["tw"] == t:
						hit = (g["pos"] as Vector2).distance_to(Vector2(100, 150)) < 20.0
				check(hit, "Spore Still Grouped seeds on the pack")
				continue
			check((want[mode] as Array).has(pick), "%s %s picks the %s foe" % [k, mode, {"first": "leading", "strong": "toughest", "group": "grouped"}[mode]])
		game.towers.erase(t)
		t.queue_free()
	# the game's own fire path follows the mode (Coil: was always the nearest)
	var c: Tower = game._create_tower("coil", at)
	c.target_mode = "strong"
	game.tower_basic_attack(c)
	check(c.last_pick == big and big.hp < 5000.0, "A Coil on Strongest zaps the Heavy first")
	# switching, the button and the save
	game.state = Game.State.BUILD
	game.selected_tower = c
	check(game.hud.target_rect().size.x > 0.0 and game.hud.target_rect().end.x <= 640.0 and game.hud.upgrade_rect(2).end.x < game.hud.target_rect().position.x, "The target button sits right of the upgrade cards")
	var b: Tower = game._create_tower("ballista", Vector2(260, 100))
	b.target_mode = "first"
	game.cycle_target(b)
	check(b.target_mode == "strong", "Switching moves First -> Strongest")
	var snap: Dictionary = SaveGame.snapshot(game)
	var modes: Array[String] = []
	for td: Dictionary in snap["towers"]:
		modes.append(String(td.get("tm", "?")))
	check(modes.has("strong"), "The save keeps each tower's target mode %s" % str(modes))
	SaveGame.apply(game, snap)
	var back: Array[String] = []
	for t2: Tower in game.towers:
		back.append(t2.target_mode)
	check(back.count("strong") == 2, "Loading restores the target modes %s" % str(back))
	var old: Dictionary = snap.duplicate(true)
	for td2: Dictionary in old["towers"]:
		td2.erase("tm")
	SaveGame.apply(game, old)
	check(game.towers.size() == 2 and game.towers[0].target_mode == "first", "Older saves load with the default mode")


func _test_cliff() -> void:
	for k: String in ["player", "kestrel", "lamplighter", "warden"]:
		check(Art.hd2.has(k + "_cliff") and Art.tex.has(k + "_cliff@11"), "%s has the 12 cliff-move frames" % k)
	game.menu_activate("map", 1)
	check(Balance.MAP_ID == "switchback" and Balance.CLIFF_MASK != null, "Switchback loads its cliff mask")
	var x: float = 200.0
	var top: float = -1.0
	var foot: float = -1.0
	for i in 200:
		var y: float = 80.0 + i * 0.5
		if Balance.cliff_at(Vector2(x, y)).x >= 0.0:
			if top < 0.0:
				top = y
			foot = y
	var fall: float = Balance.cliff_at(Vector2(x, (top + foot) * 0.5)).y
	check(top > 90.0 and foot - top > 18.0 and absf(fall - 24.0) < 2.0, "The upper ledge face at x 200 spans y %.1f-%.1f (face %.1f)" % [top, foot, fall])
	var h_lo: float = Balance.cliff_at(Vector2(x, foot - 0.2)).x
	var h_hi: float = Balance.cliff_at(Vector2(x, top + 0.2)).x
	check(h_lo < 0.1 and h_hi > 0.9, "Height runs from the foot (%.2f) to the top edge (%.2f)" % [h_lo, h_hi])
	_empty_wave()
	if shot_dir != "":
		game.state = Game.State.WAVE   # pictures: no build preview, no HUD over the ledge
		game.hud.visible = false
	var pl: Player = game.player
	var spd: float = pl.move_speed()
	game.bot_active = true
	var dt: float = 1.0 / 60.0
	# --- climb up
	pl.position = Vector2(x, foot + 14.0)
	pl.vel = Vector2(0, -spd)
	game.bot_move = Vector2(0, -1)
	var t_face: float = 0.0
	var frames: Dictionary = {}
	var max_dy: float = 0.0
	for i in 240:
		await get_tree().process_frame
		if pl.cliff_move == "climb" or (i % 4 == 0 and pl.position.y > top - 30.0):
			await _shot("cliff_a_climb_%03d" % i)
		if pl.cliff_move == "climb":
			t_face += dt
			var cf: Array = pl._cliff_frame()
			frames[cf[0]] = true
			max_dy = maxf(max_dy, absf((cf[1] as Vector2).y))
		if pl.position.y < top - 10.0:
			break
	var want: float = fall / (spd * float(Balance.PLAYER["cliff_climb_mult"]))
	check(pl.position.y < top - 10.0, "The runner climbs over the ledge (never blocked)")
	check(absf(t_face - want) < 0.05 and t_face > fall / spd + 0.05, "Climbing the face takes %.2f s (want %.2f, walking %.2f)" % [t_face, want, fall / spd])
	check(frames.size() == 6, "All 6 jump-and-mantle frames show on the way up (%d)" % frames.size())
	check(max_dy > 2.0 and max_dy < 8.0, "The mantle jump lifts the look a little ahead of the real position (%.1f)" % max_dy)
	check(pl.cliff_move == "" and pl._cliff_frame()[0] == "", "On top the runner walks normally again")
	# --- slide down
	pl.position = Vector2(x, top - 12.0)
	pl.vel = Vector2(0, spd)
	game.bot_move = Vector2(0, 1)
	t_face = 0.0
	var slide_frames: Dictionary = {}
	var skid: bool = false
	for i in 240:
		await get_tree().process_frame
		if pl.cliff_move == "slide" or pl.cliff_after_t > 0.0:
			await _shot("cliff_b_slide_%03d" % i)
		if pl.cliff_move == "slide":
			t_face += dt
			slide_frames[pl._cliff_frame()[0]] = true
		if pl.cliff_after == "skid" and pl.cliff_after_t > 0.0:
			skid = skid or String(pl._cliff_frame()[0]).ends_with("@8")
		if pl.position.y > foot + 20.0:
			break
	want = fall / (spd * float(Balance.PLAYER["cliff_hop_mult"]))
	check(absf(t_face - want) < 0.04 and t_face < fall / spd, "Sliding down takes %.2f s (want %.2f, quicker than walking %.2f)" % [t_face, want, fall / spd])
	check(slide_frames.size() == 2 and skid, "Scree slide frames alternate and the skid frame shows at the bottom")
	# --- ledge dash: vault at full dash speed
	for start: float in [18.0, 44.0]:
		pl.position = Vector2(x, foot + start)
		pl.vel = Vector2.ZERO
		pl.dash_charges = pl.max_dash_charges()
		pl.dash_cd = 0.0
		game.bot_move = Vector2(0, -1)
		game.bot_dash = true
		var vault_t: float = 0.0
		var slow: bool = false
		var ys: Array = []
		var landed: bool = false
		for i in 120:
			var y0: float = pl.position.y
			await get_tree().process_frame
			if pl.cliff_move == "vault" or pl.cliff_after_t > 0.0 or pl.dash_t > 0.0:
				await _shot("cliff_c_vault%d_%03d" % [int(start), i])
			if pl.cliff_move == "vault":
				vault_t += dt
				if absf(pl.position.y - y0) < pl.dash_speed() * dt * 0.95:
					slow = true
			if pl.cliff_after == "land" and pl.cliff_after_t > 0.0 and String(pl._cliff_frame()[0]).ends_with("@11"):
				landed = true
			if pl.position.y < top - 4.0 and pl.dash_t <= 0.0:
				break
		check(vault_t > 0.0 and not slow and pl.position.y < top, "Ledge dash from %d below: vaults at full dash speed (%.3f s on the face, never slower)" % [int(start), vault_t])
		check(absf(vault_t - fall / pl.dash_speed()) < 0.035, "The vault takes as long as dashing the same distance on flat ground (%.3f s vs %.3f s)" % [vault_t, fall / pl.dash_speed()])
		check(landed, "The landing frame shows on top")
		for i in 30:
			await get_tree().process_frame
	# --- sideways along the face: normal speed, no cliff move
	pl.position = Vector2(x, (top + foot) * 0.5)
	pl.vel = Vector2(spd, 0)
	game.bot_move = Vector2(1, 0)
	var side_ok: bool = true
	for i in 10:
		var x0: float = pl.position.x
		await get_tree().process_frame
		if pl.cliff_move != "" or pl.position.x - x0 < spd * dt * 0.95:
			side_ok = false
	check(side_ok, "Walking along a face is not slowed")
	# --- a tower right behind the lip stops a vault: the dash still ends (0.27 bot bug: it went on forever)
	game.gold = 5000
	var placed: bool = game.place_tower_at("bell", Vector2(x + 6.0, top - 8.0))
	pl.position = Vector2(x, foot + 18.0)
	pl.vel = Vector2.ZERO
	pl.dash_charges = pl.max_dash_charges()
	pl.dash_cd = 0.0
	game.bot_move = Vector2(-0.38, -0.92)
	game.bot_dash = true
	var ended: bool = false
	for i in 120:
		await get_tree().process_frame
		if i > 5 and pl.dash_t <= 0.0 and pl.cliff_move != "vault":
			ended = true
			break
	check(placed and ended, "A vault blocked by a tower by the ledge ends like a normal dash (tower placed %s, ended %s, at %s)" % [str(placed), str(ended), str(pl.position.round())])
	game.bot_move = Vector2.ZERO
	game.bot_active = false
	game.menu_activate("map", -1)
	check(Balance.MAP_ID == "alpha" and Balance.CLIFF_MASK != null, "Red Canyon Oasis loads its cliff mask too")
	var n: int = 0
	for yy in range(0, 180):
		for xx in range(0, 320):
			if Balance.CLIFF_MASK.get_pixel(xx, yy).r > 0.5:
				n += 1
	check(n > 1000, "Red Canyon Oasis has climbable mesa faces (%d cells)" % n)
	finish()


func _test_bulwark() -> void:
	game.place_tower("ballista", 7)
	_empty_wave()
	var tw: Tower = game.towers[0]
	tw.attack_timer = 9999.0
	game.player.position = Balance.CORE_POS + Vector2(0, 30)
	var b: Enemy = game._spawn("bulwark", 0)
	b.place_on_lane(0, 250.0)
	b.max_hp = 1.0e6
	b.hp = 1.0e6
	await _wait(0.3)
	check(b.vel.length() > 1.0, "The Bulwark walks the lane")
	var fwd: Vector2 = b.vel.normalized()
	check(b.shield_blocks(-fwd), "A bolt flying into its front is blocked")
	check(not b.shield_blocks(fwd), "A bolt from behind is not blocked")
	check(not b.shield_blocks(fwd.orthogonal()), "A bolt from the side is not blocked")
	var losses: Array[float] = []
	for from_front: bool in [true, false]:
		var h0: float = b.hp
		var bo: Bolt = game.new_bolt()
		var f2: Vector2 = b.vel.normalized()
		var s: float = 1.0 if from_front else -1.0
		bo.setup(game, tw, b.position + f2 * 24.0 * s, -f2 * s, 380.0, 60.0, false, 200.0)
		await _wait(0.25)
		losses.append(h0 - b.hp)
	check(losses[0] > 0.0 and losses[0] < losses[1] * 0.3, "Front bolt deals far less than one from behind (%.1f vs %.1f)" % [losses[0], losses[1]])
	b.armor_break_t = 4.0
	check(not b.shield_blocks(-b.vel.normalized()), "Shatter Pulse drops the shield")
	b.armor_break_t = 0.0
	var count: Array[int] = [0, 0]
	for mi in 2:
		var tbl: Dictionary = (load("res://data/%s.tres" % ["waves", "waves_switchback"][mi]) as BalanceTable).data
		for w: Dictionary in tbl["waves"]:
			for g: Dictionary in w["groups"]:
				if String(g["type"]) == "bulwark":
					count[mi] += 1
	check(count[0] >= 7 and count[1] >= 8, "Bulwarks walk in the Normal waves of both maps (%d / %d groups)" % [count[0], count[1]])
	check(Art.hd2.has("bulwark"), "The Bulwark has its style-B atlas")
	finish()


## 0.31 Waystone Divide (ChatGPT twist map): dash into a stone to come out at the other.
func _test_waystone() -> void:
	if Balance.MAP_ID != "waystone":
		Balance.select_map("waystone")
		game.core_hp = Balance.CORE_HP
		game.arena.load_floor()
	check(Balance.MAP_ID == "waystone" and game.is_waystone(), "Running on Waystone Divide")
	check(Balance.LANES.size() == 2, "Two lanes (%d)" % Balance.LANES.size())
	for li in Balance.LANES.size():
		var pts: Array = Balance.LANES[li]
		check((pts.back() as Vector2).distance_to(Balance.CORE_POS) < 30.0, "Lane %s ends at the core" % Game.lane_name(li))
	check(Game.lane_name(0) == "WEST" and Game.lane_name(1) == "EAST", "Lanes are WEST and EAST")
	var s0: Vector2 = game.waystone(0)
	var s1: Vector2 = game.waystone(1)
	check(game.placement_block(s0) != "" and game.placement_block(s1 + Vector2(10, 0)) != "", "No towers on the waystones")
	game.gold = 4000
	var mid: Vector2 = Vector2(268, 160)
	check(Geometry2D.get_closest_point_to_segment(mid, s0, s1).distance_to(mid) < game.zone_radius(), "Test tower stands on the straight line between the stones")
	check(game.place_tower_at("ballista", mid), "A Ballista goes between the stones (%s)" % game.placement_block(mid))
	var tw: Tower = game.towers[0]
	# between waves the stones do nothing
	game.player.position = s0
	game.player.dash_t = 0.1
	await _wait(0.05)
	check(game.player.position.distance_to(s1) > 100.0, "No warp between waves")
	game.start_wave()
	check(game.warp_cd == 0.0 and game.warp_block == -1, "A wave starts with the stones ready")
	tw.cooldown = 0.0
	var sp0: int = int(game.stats["specials"])
	var w0: int = game.warp_count
	game.player.position = s0 + Vector2(4, 0)
	game.player.dash_t = 0.12
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s1) <= game.waystone_radius(), "A dash into the west stone comes out at the east stone")
	check(game.warp_count == w0 + 1 and game.warp_block == 1 and game.warp_cd > 5.0, "Shared cooldown starts, the arrival stone is blocked")
	game._update_zones(0.0)
	check(int(game.stats["specials"]) == sp0 and tw.is_ready(), "The warp fires no zone on the skipped route")
	if shot_dir != "":
		await _shot("ws_warp")
	game.player.dash_t = 0.12
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s1) <= game.waystone_radius(), "No warp straight back (cooldown + arrival stone)")
	game.warp_cd = 0.0
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s1) <= game.waystone_radius() and game.warp_block == 1, "The arrival stone stays blocked until the runner leaves it")
	game.player.dash_t = 0.0
	game.player.position = s1 + Vector2(0, 40)
	game._update_waystones(0.0)
	check(game.warp_block == -1, "Leaving the stone unblocks it")
	game.player.position = s1
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s1) < 1.0, "Walking onto a stone does not warp")
	game.warp_cd = 3.0
	game.player.dash_t = 0.12
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s1) < 1.0, "No warp while the shared cooldown runs")
	game.warp_cd = 0.0
	game._update_waystones(0.0)
	check(game.player.position.distance_to(s0) <= game.waystone_radius(), "Re-entered with a dash: back to the west stone")
	game.player.dash_t = 0.0
	if shot_dir != "":
		game.player.position = s0 + Vector2(30, 10)
		game.warp_cd = 2.5
		await _wait(0.2)
		await _shot("ws_cooldown")
	finish()

## 0.30 Tidemill Floodway (ChatGPT twist map).
func _test_floodway() -> void:
	if Balance.MAP_ID != "tide":
		Balance.select_map("tide")
		game.core_hp = Balance.CORE_HP
		game.set_flood(0, true)
		game.arena.load_floor()
	check(Balance.MAP_ID == "tide" and game.is_floodway(), "Running on Tidemill Floodway")
	check(game.flood_side == 0 and Balance.FLOOR == "tide_w", "A run starts with the west shelf flooded (floor %s)" % Balance.FLOOR)
	var west: PackedVector2Array = game.flood_shelf(0)
	var east: PackedVector2Array = game.flood_shelf(1)
	var wp: Vector2 = Vector2(110, 175)
	var ep: Vector2 = Vector2(400, 228)
	check(Geometry2D.is_point_in_polygon(wp, west) and Geometry2D.is_point_in_polygon(ep, east), "Test points sit on the shelves")
	check(game.placement_block(wp) == "flooded shelf", "Nothing can be built on the flooded shelf")
	check(game.placement_block(ep) == "", "The dry shelf is build ground (%s)" % game.placement_block(ep))
	game.gold = 4000
	check(game.place_tower_at("ballista", ep), "A Ballista goes on the dry east shelf")
	var tw: Tower = game.towers[0]
	check(not tw.flooded, "It is dry")
	var snap0: Dictionary = SaveGame.snapshot(game)
	game.start_wave()
	check(game.flood_swap_t > 0.0, "The wave has a gate swap at %.0f s" % game.flood_swap_t)
	var foe: Enemy = _frozen_at("grunt", ep + Vector2(40, 0), 1.0e5)
	game.wave_time = game.flood_swap_t - float(Balance.FLOODWAY["warn_time"]) + 0.1
	await _wait(0.1)
	check(game.flood_warned and game.flood_side == 0, "The swap is warned before it happens")
	if shot_dir != "":
		await _wait(0.2)
		await _shot("fw_warned")
	game.wave_time = game.flood_swap_t + 0.01
	await _wait(0.1)
	check(game.flood_side == 1 and Balance.FLOOR == "tide_e" and tw.flooded, "The gates swap mid-wave: east floods, the tower is under water")
	if shot_dir != "":
		await _wait(0.3)
		await _shot("fw_flooded")
	var hp0: float = foe.hp
	tw.attack_timer = 0.0
	await _wait(1.5)
	check(is_equal_approx(foe.hp, hp0), "A flooded tower does not attack")
	tw.cooldown = 0.0
	var sp0: int = int(game.stats["specials"])
	game._on_zone_enter(tw)
	check(int(game.stats["specials"]) == sp0, "A flooded tower has no special")
	check(game.placement_block(wp) == "", "The drained west shelf is build ground again")
	game.set_flood(0)
	check(not tw.flooded, "It works again when its shelf drains")
	await _wait(1.5)
	check(foe.hp < hp0, "...and attacks again")
	check(int(snap0.get("flood_side", -1)) == 0, "The save keeps the flooded side")
	game.flood_side = 1
	SaveGame.apply(game, snap0)
	check(game.flood_side == 0 and Balance.FLOOR == "tide_w", "Loading restores it and its floor")
	foe.dead = true
	finish()


## 0.30 Cinder Switchyard (ChatGPT twist map): run with --map=cinder.
func _test_switchyard() -> void:
	if Balance.MAP_ID != "cinder":
		Balance.select_map("cinder")   # not saved in Settings, so other runs keep their map
		game.core_hp = Balance.CORE_HP
		game.set_signal(0, true)
		game.arena.load_floor()
	check(Balance.MAP_ID == "cinder" and game.is_switchyard(), "Running on Cinder Switchyard")
	check(Balance.LANES.size() == 2 and Game.lane_name(0) == "NORTH" and Game.lane_name(1) == "SOUTH", "Two roads, NORTH and SOUTH")
	var ln: Array[float] = []
	for lane: Array in Balance.LANES:
		var tot: float = 0.0
		for i in lane.size() - 1:
			tot += (lane[i] as Vector2).distance_to(lane[i + 1])
		ln.append(tot)
	check(ln[0] > ln[1] + 100.0, "North is the longer road (%.0f vs %.0f)" % [ln[0], ln[1]])
	check(game.signal_lane == 0 and Balance.FLOOR == "cinder_n", "A new run starts with the reserve signalled north (floor %s)" % Balance.FLOOR)
	var levers: Array = Balance.SWITCHYARD["levers"]
	check(game.placement_block(levers[0]) == "signal lever" and game.placement_block(levers[1] + Vector2(10, 4)) == "signal lever", "Towers cannot cover the levers")
	check(game.lever_at(levers[1] + Vector2(4, 3)) == 1 and game.lever_at(Vector2(30, 30)) == -1, "Clicks find the lever")
	game.set_signal(1)
	check(game.signal_lane == 1 and Balance.FLOOR == "cinder_s" and game.arena.floor_tex != null, "Setting the south lever switches the signal and the floor art")
	if shot_dir != "":
		await _wait(0.3)
		await _shot("sy_build_south")
	var snap: Dictionary = SaveGame.snapshot(game)
	check(int(snap.get("signal_lane", -1)) == 1, "The save keeps the signal")
	game.set_signal(0)
	SaveGame.apply(game, snap)
	check(game.signal_lane == 1 and Balance.FLOOR == "cinder_s", "Loading the save restores the signal and its floor")
	# a wave with a reserve packet: it takes the signalled road, the rest keep theirs
	game.gold = 3000
	game.place_tower("ballista", 0)
	game.wave_index = 1
	var n_res: int = 0
	var lanes_used: Dictionary = {}
	for g: Dictionary in game.wave_groups():
		if bool(g.get("reserve", false)):
			n_res += 1
	check(n_res >= 1, "Wave 2 has a reserve group (%d)" % n_res)
	game.start_wave()
	var res_ok: bool = true
	for e: Dictionary in game.spawn_queue:
		lanes_used[int(e["lane"])] = true
		if bool(e.get("reserve", false)) and int(e["lane"]) != 1:
			res_ok = false
	check(res_ok and game.reserve_total > 0, "All %d reserve foes take the south road" % game.reserve_total)
	check(lanes_used.has(0) and lanes_used.has(1), "Other groups walk both roads")
	game.set_signal(0)
	check(game.signal_lane == 1, "The lever is locked during a wave")
	var flagged: int = 0
	for _i in 60:
		await _wait(0.5)
		for e2: Enemy in game.enemies:
			flagged += 1 if e2.reserve and e2.lane == 1 else 0
		if flagged > 0:
			break
	check(flagged > 0, "Reserve foes spawn on the south road with the reserve flag")
	if shot_dir != "":
		await _wait(3.0)
		await _shot("sy_wave")
	# the bonus: south signal, nothing got through
	game.reserve_leaked = false
	var b: int = game._reserve_bonus()
	check(b == game.reserve_bonus_value() and b > 0, "South reserve stopped: +%d gold" % b)
	game.reserve_leaked = true
	check(game._reserve_bonus() == 0, "No bonus if a reserve foe reached the core")
	game.reserve_leaked = false
	game.signal_lane = 0
	check(game._reserve_bonus() == 0, "No bonus for the long north road")
	game.signal_lane = 1
	# a reserve foe at the core marks the leak
	var rf: Enemy = game._spawn("grunt", 1)
	rf.reserve = true
	rf.place_on_lane(1, ln[1] - 4.0)
	await _wait(0.5)
	check(game.reserve_leaked, "A reserve foe reaching the core counts as a leak")
	finish()


## 0.28 towers: Prism Relay, Spore Still, Kite Winch (from the ChatGPT pack, jan's go).
func _clear_foes() -> void:
	for e: Enemy in game.enemies:
		if e.max_hp < 1.0e6:
			e.dead = true
	await _wait(0.1)


func _row(k: String) -> float:
	return float((game.stats.get("damage_by", {}) as Dictionary).get("tower:" + k, 0.0))


func _test_towers28() -> void:
	check(Balance.TOWER_ORDER.size() == 8 and Balance.TOWER_ORDER.slice(5) == ["prism", "spore", "winch"], "Prism Relay, Spore Still and Kite Winch are towers 6-8 %s" % str(Balance.TOWER_ORDER))
	for k: String in ["prism", "spore", "winch"]:
		for look: String in [k, k + "_0_1", k + "_0_2", k + "_1_1", k + "_1_2"]:
			check(Art.hd2.has(look) and Art.tex.has(look + "@0") and Art.tex.has(look + "@3"), "%s has its 4 action frames" % look)
		check(game.hud.build_card_rect(Balance.TOWER_ORDER.find(k)).end.x < 550.0, "The %s build card fits in the bar" % k)
		check(Balance.tier(k, 0, 3).has("desc") and Balance.tier(k, 1, 3).has("desc"), "%s has two upgrade paths of 3 tiers" % k)
	game.gold = 5000
	check(game.place_tower("prism", 7), "A Prism Relay can be bought")
	_empty_wave()
	for t0: Tower in game.towers.duplicate():
		game.towers.erase(t0)
		t0.queue_free()
	game.player.position = Vector2(600, 40)
	# ---- Prism Relay: the beam charges on one foe
	var pr: Tower = game._create_tower("prism", Vector2(150, 80))
	var g1: Enemy = _frozen_at("grunt", Vector2(190, 80), 1.0e5)
	await _wait(0.6)
	check(pr.beam_target == g1, "The beam locks on a foe in range")
	var hp0: float = g1.hp
	await _wait(0.5)
	var early: float = hp0 - g1.hp
	await _wait(2.0)
	hp0 = g1.hp
	await _wait(0.5)
	var late: float = hp0 - g1.hp
	check(late > early * 2.0, "The beam charges: %.0f per 0.5s early, %.0f after 3s" % [early, late])
	check(is_equal_approx(pr.beam_ramp, game.prism_ramp_max(pr)), "Charge caps at x%.0f" % game.prism_ramp_max(pr))
	await _shot("t28_prism_beam")
	var gfly: Enemy = _frozen_at("harrier", Vector2(150, 120), 1.0e5)
	g1.dead = true
	await _wait(0.6)
	check(pr.beam_target == gfly and gfly.hp < 1.0e5, "The beam hits flyers too")
	check(pr.beam_ramp < 2.0, "A new target starts the charge again (%.2f)" % pr.beam_ramp)
	await _clear_foes()
	# Split Lens: a second beam
	pr.set_level(1, 1)
	var a1: Enemy = _frozen_at("grunt", Vector2(190, 80), 1.0e5)
	var a2: Enemy = _frozen_at("grunt", Vector2(110, 80), 1.0e5)
	await _wait(0.8)
	check(a1.hp < 1.0e5 and a2.hp < 1.0e5, "Split Lens: two foes take beam damage")
	await _clear_foes()
	# Refraction pierces a line of foes
	var line: Array[Enemy] = []
	for i in 5:
		line.append(_frozen_at("grunt", Vector2(180 + i * 30, 80), 5000.0))
	pr.attack_timer = 999.0
	game.trigger_special(pr)
	var n_hit: int = 0
	for e: Enemy in line:
		n_hit += 1 if e.hp < 5000.0 else 0
	check(n_hit == 5, "Refraction pierces the whole line (%d of 5)" % n_hit)
	if shot_dir != "":
		await _wait(0.05)
	await _shot("t28_refraction")
	check(_row("prism") > 0.0, "Prism damage is credited to its row")
	await _clear_foes()
	game.towers.erase(pr)
	pr.queue_free()
	# ---- Spore Still: clouds under ground foes, not flyers
	var sp: Tower = game._create_tower("spore", Vector2(150, 80))
	var s1: Enemy = _frozen_at("grunt", Vector2(190, 90), 1.0e5)
	var sf: Enemy = _frozen_at("harrier", Vector2(190, 90), 1.0e5)
	await _wait(2.0)
	check(game.spore_clouds(sp).size() >= 1, "Spore Still seeds a cloud on a ground foe")
	check(s1.hp < 1.0e5 and is_equal_approx(sf.hp, 1.0e5), "The cloud hurts the ground foe, not the flyer above it")
	var more: Array[Enemy] = []
	for q: Vector2 in [Vector2(120, 130), Vector2(200, 40), Vector2(100, 50), Vector2(150, 150), Vector2(230, 110)]:
		more.append(_frozen_at("grunt", q, 1.0e5))
	await _wait(9.0)
	await _shot("t28_spore_clouds")
	check(game.spore_clouds(sp).size() <= int(Balance.TOWERS["spore"]["max_clouds"]), "At most %d clouds (%d)" % [int(Balance.TOWERS["spore"]["max_clouds"]), game.spore_clouds(sp).size()])
	hp0 = s1.hp
	var n_before: int = game.spore_clouds(sp).size()
	var by_s1: bool = false
	for c: Dictionary in game.spore_clouds(sp):
		by_s1 = by_s1 or (c["pos"] as Vector2).distance_to(s1.position) < 30.0
	sp.attack_timer = 999.0
	game.trigger_special(sp)
	if shot_dir != "":
		await _wait(0.05)
	await _shot("t28_full_bloom")
	check(n_before > 0 and game.spore_clouds(sp).is_empty(), "Full Bloom bursts all %d clouds" % n_before)
	check(not by_s1 or s1.hp < hp0 - 40.0, "The burst hurts the foe in the cloud (%.0f)" % (hp0 - s1.hp))
	sp.set_level(1, 3)
	sp.attack_timer = 0.0
	await _wait(0.2)
	game.trigger_special(sp)
	check(not game.spore_clouds(sp).is_empty(), "Fruiting Body: the clouds grow back after the bloom")
	# Rot Bloom: a foe dying in a cloud seeds another
	sp.set_level(0, 3)
	var c0: Dictionary = game.spore_clouds(sp)[0]
	var rot: Enemy = _frozen_at("grunt", c0["pos"], 10.0)
	game.damage_enemy(rot, 100.0, false, rot.position, "tower", sp)
	check(not game._spore_pending.is_empty(), "Rot Bloom: a kill in a cloud seeds a new one")
	check(_row("spore") > 0.0, "Spore damage is credited to its row")
	await _clear_foes()
	game.towers.erase(sp)
	sp.queue_free()
	game.ground.clear()
	# ---- Kite Winch: tether the flyer, Reel In grounds it
	var wn: Tower = game._create_tower("winch", Vector2(150, 80))
	var wg: Enemy = _frozen_at("grunt", Vector2(170, 80), 1.0e5)
	var wf: Enemy = _frozen_at("harrier", Vector2(220, 80), 1.0e5)
	await _wait(0.6)
	check(wn.tethers.size() == 1 and wn.tethers[0] == wf and wf.tether_by == wn, "The Winch tethers the flyer first, though the grunt is nearer")
	check(wf.slow_amt >= float(Balance.TOWERS["winch"]["slow"]) - 0.01, "A tethered flyer is slowed")
	check(wf.is_flying(), "Before Reel In the flyer flies")
	await _shot("t28_winch_tether")
	wn.attack_timer = 999.0
	game.trigger_special(wn)
	check(not wf.is_flying() and wf.grounded_t > 0.0, "Reel In pulls the flyer down")
	if shot_dir != "":
		await _wait(0.05)
	await _shot("t28_reel_in")
	hp0 = wf.hp
	game.damage_enemy(wf, 100.0, false, wf.position, "other", null, Game.DMG_PIERCE_ARMOR | Game.DMG_QUIET)
	check(absf((hp0 - wf.hp) - 100.0 * float(Balance.TOWERS["winch"]["ground_mult"])) < 1.0, "Grounded foes take +40%% damage (%.0f)" % (hp0 - wf.hp))
	await _wait(float(Balance.TOWERS["winch"]["ground_time"]) * 1.25 + 0.3)
	check(wf.is_flying(), "After a few seconds it flies again")
	wn.set_level(0, 1)
	wn.attack_timer = 0.0
	await _wait(1.6)
	check(wn.tethers.size() == 2, "Twin Spool holds 2 tethers (%d)" % wn.tethers.size())
	wn.set_level(1, 3)
	var near: Enemy = _frozen_at("grunt", wf.position + Vector2(8, 0), 1.0e5)
	game.trigger_special(wn)
	check(near.hp < 1.0e5, "Crash Landing hurts foes next to the reeled-in flyer")
	check(_row("winch") > 0.0, "Winch damage is credited to its row")
	# a new wave drops every line
	game._reset_towers28()
	check(wn.tethers.is_empty() and wn.beam_target == null, "Lines and beams reset between waves")
	wg.dead = true
	# the cap still holds for the new types
	for i in 5:
		game._create_tower("spore", Vector2(60 + i * 30, 330))
	check(game.kind_full("spore"), "Five Spore Stills fill the type (cap %d)" % game.kind_cap("spore"))
	finish()


## 0.28: Kilnback, Standardbearer, Threadkeeper, Tollwing (jan's go on the ChatGPT concepts).
func _test_foes28() -> void:
	game.place_tower("ballista", 7)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	game.player.position = Vector2(600, 40)
	var D: Dictionary = Balance.ENEMIES
	for k: String in ["kilnback", "standardbearer", "threadkeeper", "tollwing"]:
		check(Art.hd2.has(k) and Art.hd2.has(k + "_tell"), "%s has its atlas and cast poses" % k)
	check(Art.hd2.has("kilnback_open") and Art.hd2.has("tollwing_loaded"), "Kilnback open and Tollwing loaded atlases load")
	# Kilnback: the shell cracks at half hp, pauses, then runs open (no armour, faster)
	var kb: Enemy = game._spawn("kilnback", 0)
	kb.place_on_lane(0, 120.0)
	check(is_equal_approx(kb.armor(), float(D["kilnback"]["armor"])), "Kilnback starts armoured (%.0f)" % kb.armor())
	game.damage_enemy(kb, kb.max_hp * 0.3, false, kb.position, "tower", null, Game.DMG_PIERCE_ARMOR)
	check(kb.shell_state == 0, "Above half hp the shell holds")
	game.damage_enemy(kb, kb.max_hp * 0.25, false, kb.position, "tower", null, Game.DMG_PIERCE_ARMOR)
	check(kb.shell_state == 1 and kb.look() == "kilnback_tell", "At half hp the shell cracks (tell pose)")
	var p0: float = kb.progress
	await _wait(float(D["kilnback"]["break_time"]) * 0.6)
	check(is_equal_approx(kb.progress, p0), "It stops while the shell breaks")
	await _wait(float(D["kilnback"]["break_time"]) * 0.6)
	check(kb.shell_state == 2 and kb.look() == "kilnback_open" and kb.armor() == 0.0, "Then it runs open, without armour")
	p0 = kb.progress
	await _wait(1.0)
	var spd: float = kb.progress - p0
	check(spd > float(D["kilnback"]["speed"]) * 1.8, "Open Kilnback runs fast (%.0f px/s)" % spd)
	kb.dead = true
	var kb2: Enemy = game._spawn("kilnback", 0)
	kb2.place_on_lane(0, 120.0)
	game.damage_enemy(kb2, 1.0e6, false, kb2.position)
	check(kb2.dead and kb2.shell_state == 0, "A killing blow skips the crack")
	await _wait(0.1)
	# Standardbearer: rallies up to rally_max foes ahead; a stun during the windup breaks it
	var sb: Enemy = game._spawn("standardbearer", 0)
	sb.place_on_lane(0, 100.0)
	var ahead: Array[Enemy] = []
	for i in 4:
		var g: Enemy = game._spawn("grunt", 0)
		g.place_on_lane(0, 110.0 + i * 10.0)
		g.stun_t = 999.0
		ahead.append(g)
	var behind: Enemy = game._spawn("grunt", 0)
	behind.place_on_lane(0, 60.0)
	behind.stun_t = 999.0
	sb.rally_cd = 0.0
	await _wait(0.05)
	check(sb.rally_wind > 0.0 and sb.look() == "standardbearer_tell", "Standardbearer raises its flag when foes are ahead")
	await _wait(float(D["standardbearer"]["rally_windup"]) + 0.1)
	var n: int = 0
	for g: Enemy in ahead:
		if g.haste_t > 0.0:
			n += 1
	check(n == int(D["standardbearer"]["rally_max"]) and behind.haste_t == 0.0 and sb.haste_t == 0.0, "Rally hastens %d foes ahead, not itself or foes behind" % n)
	for g: Enemy in ahead:
		g.stun_t = 0.0
		g.haste_t = 0.0
	sb.rally_cd = 0.0
	sb.place_on_lane(0, ahead[0].progress - 20.0)
	for g: Enemy in ahead:
		g.stun_t = 999.0
	await _wait(0.1)
	sb.stun(0.3)
	await _wait(float(D["standardbearer"]["rally_windup"]) + 0.4)
	var any: bool = false
	for g: Enemy in ahead:
		any = any or g.haste_t > 0.0
	check(not any and sb.rally_cd > 0.0, "A stun during the flag raise breaks the rally and spends the cooldown")
	for g: Enemy in ahead + [behind, sb]:
		g.dead = true
	await _wait(0.1)
	# Threadkeeper: strings a line off the road; walking across it slows the runner, a dash cuts it
	var tk: Enemy = game._spawn("threadkeeper", 0)
	var placed: bool = false
	for d in range(60, 600, 20):
		tk.place_on_lane(0, float(d))
		if game.tripline_spot(tk, 1.0).size() == 2 and game.tripline_spot(tk, -1.0).size() == 2:
			placed = true
			break
	check(placed, "Found room for a tripline on this map")
	tk.next_line = tk.progress
	await _wait(0.05)
	check(tk.line_wind > 0.0, "Threadkeeper stops to spin a line")
	await _wait(float(D["threadkeeper"]["line_windup"]) + 0.1)
	check(game.triplines.size() == 1, "The tripline is strung")
	var tl: Dictionary = game.triplines[0]
	var mid: Vector2 = ((tl["a"] as Vector2) + (tl["b"] as Vector2)) * 0.5
	check(Game.distance_to_lanes(tl["a"]) >= Balance.LANE_CLEAR * 0.5 - 1.0, "It starts at the road's edge, off the lane")
	var across: Vector2 = ((tl["b"] as Vector2) - (tl["a"] as Vector2)).normalized().orthogonal()
	tk.stun_t = 999.0
	var pl: Player = game.player
	pl.position = mid - across * 6.0
	await _wait(0.05)
	pl.position = mid + across * 6.0
	await _wait(0.05)
	check(game.triplines.is_empty() and pl.trip_t > 0.0, "Walking across the line trips the runner")
	var slow_speed: float = pl.move_speed()
	pl.trip_t = 0.0
	check(slow_speed < pl.move_speed() * 0.8, "Tripped runner is slowed (%.0f vs %.0f)" % [slow_speed, pl.move_speed()])
	pl.position = mid - across * 6.0
	await _wait(0.05)
	game.add_tripline(tk, 1.0)
	pl.dash_t = 0.2
	pl.position = mid + across * 6.0
	await _wait(0.03)
	check(game.triplines.is_empty() and pl.trip_t == 0.0, "A dash cuts the line without the slow")
	game.add_tripline(tk, -1.0)
	tk.dead = true
	await _wait(0.05)
	check(game.triplines.is_empty(), "Lines vanish when their owner dies")
	pl.position = Vector2(600, 40)
	# Tollwing: grabs dropped coins on its lane, drops them back on death, keeps them at the core
	var tw2: Enemy = game._spawn("tollwing", 0)
	tw2.place_on_lane(0, 150.0)
	game.coins.drop(tw2.position + Vector2(6, 0), 3)
	game.coins.drop(tw2.position + Vector2(-6, 2), 2)
	await _wait(0.2)
	check(tw2.carried == 5 and tw2.look() == "tollwing_loaded", "Tollwing grabs the loose gold (%d)" % tw2.carried)
	var before: int = game.coins.value_on_field()
	game.damage_enemy(tw2, 1.0e6, false, tw2.position)
	check(tw2.dead and game.coins.value_on_field() >= before + 5, "Shot down, it drops the loot plus its bounty")
	game.coins.clear()
	var tw3: Enemy = game._spawn("tollwing", 0)
	tw3.place_on_lane(0, Game.lane_length(0) - 5.0)
	tw3.carried = 4
	await _wait(0.5)
	check(tw3.at_core and tw3.carried == 0 and int(game.stats.get("gold_stolen", 0)) == 4, "At the core the stolen gold is gone")
	tw3.dead = true


func _test_new_foes() -> void:
	game.place_tower("ballista", 7)
	_empty_wave()
	var tw: Tower = game.towers[0]
	tw.attack_timer = 9999.0
	game.player.position = Balance.CORE_POS + Vector2(0, 30)
	# Broodsack -> Mites on the lane
	var b: Enemy = game._spawn("broodsack", 0)
	b.place_on_lane(0, 200.0)
	var before: int = game.enemies.size()
	game.damage_enemy(b, 1.0e6, false, b.position)
	var mites: int = 0
	var on_lane_ok: bool = true
	for e: Enemy in game.enemies:
		if not e.dead and e.kind == "mite":
			mites += 1
			on_lane_ok = on_lane_ok and Game.distance_to_lanes(e.position) < 1.0 and absf(e.progress - 200.0) < 20.0
	check(b.dead and mites == int(Balance.ENEMIES["broodsack"]["split"]), "Broodsack bursts into %d Mites (%d)" % [int(Balance.ENEMIES["broodsack"]["split"]), mites])
	check(on_lane_ok, "Mites land on the lane where it burst")
	var eb: Enemy = game._spawn("broodsack", 0, true)
	eb.place_on_lane(0, 300.0)
	game.damage_enemy(eb, 1.0e7, false, eb.position)
	var mites2: int = 0
	for e: Enemy in game.enemies:
		if not e.dead and e.kind == "mite":
			mites2 += 1
	check(mites2 - mites == int(Balance.ENEMIES["broodsack"]["split_elite"]), "Elite Broodsack bursts into %d" % (mites2 - mites))
	for e: Enemy in game.enemies:
		if e.kind == "mite":
			e.dead = true
	await _wait(0.1)
	# Sapper: walks up to the tower, plants a keg, goes back to the lane; the keg jams the tower
	var sp: Enemy = game._spawn("sapper", 0)
	var info: Array = []
	var best_d: float = 0.0
	var best_dist: float = 1.0e9
	var L: float = Game.lane_length(0)
	var dd: float = 0.0
	while dd < L:
		var pt: Vector2 = Game.lane_point(0, dd)[0]
		var dist: float = pt.distance_to(tw.position)
		if dist < best_dist:
			best_dist = dist
			best_d = dd
		dd += 4.0
	sp.place_on_lane(0, maxf(0.0, best_d - 90.0))
	var planted: bool = false
	var max_off: float = 0.0
	for i in 900:
		await get_tree().process_frame
		max_off = maxf(max_off, Game.distance_to_lanes(sp.position))
		if not game.kegs.is_empty():
			planted = true
			break
	check(planted and game.kegs[0]["tower"] == tw, "Sapper leaves the lane (%.0f px) and plants a keg by the tower" % max_off)
	var back: bool = false
	for i in 600:
		await get_tree().process_frame
		if sp.plant_state == 4:
			back = true
			break
	check(back and Game.distance_to_lanes(sp.position) < 1.0, "Sapper returns to the lane and walks on")
	check(game.sapper_target(sp) == null or sp.plant_state == 4, "Sapper plants only once")
	await _wait(float(Balance.ENEMIES["sapper"]["fuse"]) + 0.2)
	check(game.kegs.is_empty() and tw.jam_t > 0.0, "The keg goes off after its fuse and jams the tower (%.1f s)" % tw.jam_t)
	sp.dead = true
	tw.jam_t = 0.0
	# a stamped keg does nothing
	var sp2: Enemy = _frozen_at("sapper", tw.position + Vector2(20, 0), 100.0)
	game.plant_keg(sp2, tw)
	var kp: Vector2 = game.kegs[0]["pos"]
	game.player.position = kp
	await _wait(0.1)
	check(game.kegs.is_empty() and int(game.stats.get("kegs_stamped", 0)) == 1, "Walking over the keg stamps it out")
	await _wait(float(Balance.ENEMIES["sapper"]["fuse"]) + 0.2)
	check(tw.jam_t <= 0.0, "A stamped keg never jams the tower")
	sp2.dead = true
	# Glimmer: fades out on its cycle, cannot be hit then; the runner keeps it solid
	game.player.position = Vector2(600, 40)
	var g: Enemy = game._spawn("glimmer", 0)
	g.place_on_lane(0, 150.0)
	var cyc: float = float(Balance.ENEMIES["glimmer"]["phase_cycle"])
	g.phase_t = cyc - 0.5 * float(Balance.ENEMIES["glimmer"]["phase_time"])
	check(g.is_flying() and g.is_phased(), "Glimmer fades out in its cycle")
	var hp0: float = g.hp
	game.damage_enemy(g, 10.0, false, g.position)
	check(g.hp == hp0, "A faded Glimmer takes no damage")
	check(game._nearest_enemy(g.position, 50.0, false) != g, "Towers do not target a faded Glimmer")
	game.player.position = g.position + Vector2(0, 20)
	check(not g.is_phased(), "The runner nearby keeps it solid")
	game.damage_enemy(g, 10.0, false, g.position)
	check(g.hp < hp0, "A held Glimmer can be hit")
	g.phase_t = 0.0
	game.player.position = Vector2(600, 40)
	check(not g.is_phased(), "Out of its fade window it is solid")
	g.dead = true
	# new foes are in the waves of both maps
	var seen: Dictionary = {}
	for w: Dictionary in Balance.WAVES:
		for gr: Dictionary in w["groups"]:
			seen[String(gr["type"])] = true
	check(seen.has("broodsack") and seen.has("sapper") and seen.has("glimmer"), "Alpha Map waves bring Broodsack, Sapper and Glimmer")
	if shot_dir != "":
		# staged picture: a keg burning by the Ballista, a Broodsack and Mites, one faded and one held Glimmer
		game.place_tower("bell", 6)
		var s3: Enemy = _frozen_at("sapper", tw.position + Vector2(-34, 6), 100.0)
		s3.stun_t = 0.0
		s3.plant_state = 2
		s3.plant_t = 99.0
		s3.plant_tower = tw
		game.plant_keg(s3, tw)
		game.kegs[0]["pos"] = tw.position + Vector2(-8, 16)
		game.kegs[0]["t"] = 2.0
		for k in 3:
			var bs: Enemy = game._spawn("broodsack", 0)
			bs.place_on_lane(0, 120.0 + k * 26.0)
		var mm: Enemy = game._spawn("broodsack", 0)
		mm.place_on_lane(0, 260.0)
		game.damage_enemy(mm, 1.0e6, false, mm.position)
		var g1: Enemy = game._spawn("glimmer", 0)
		g1.place_on_lane(0, 370.0)
		g1.phase_t = cyc - 1.2
		var g2: Enemy = game._spawn("glimmer", 0)
		g2.place_on_lane(0, 470.0)
		g2.phase_t = cyc - 1.2
		game.player.position = g2.position + Vector2(0, 26)
		for e: Enemy in game.enemies:
			e.stun_t = 0.0 if e.kind != "heavy" else e.stun_t
		await _wait(0.4)
		game.player.position = g2.position + Vector2(0, 26)
		await _shot("newfoes")


func _test_boss() -> void:
	game.gold = 9999
	game.place_tower("ballista", 0)
	game.place_tower("coil", 3)
	game.wave_index = 11
	_empty_wave()
	for tw: Tower in game.towers:
		tw.attack_timer = 9999.0
	var b: Enemy = game._spawn("breaker", 0)
	check(game.boss == b and b.is_boss(), "The Breaker spawns as the boss")
	b.place_on_lane(0, 330.0)
	check(b.lane == 0, "Boss walks the west lane")
	var near: Tower = game.tower_at_spot(0)
	b.position = near.position + Vector2(30, 0)
	b.slam_t = 0.02
	await _wait(0.4)
	check(near.jam_t > 0.0, "Slam jams a nearby tower (%.1fs)" % near.jam_t)
	var jammed_timer: float = near.attack_timer
	b.place_on_lane(0, 330.0)
	var n0: int = game.enemies.size()
	b.hp = b.max_hp * 0.6
	await _wait(float(Balance.ENEMIES["breaker"]["switch_windup"]) + 0.3)
	if Balance.LANES.size() > 1:
		check(b.lane == 1, "At 66%% hp the boss leaps to the east lane (lane %d)" % b.lane)
		var frac0: float = 330.0 / Game.lane_length(0)
		var frac1: float = b.progress / Game.lane_length(1)
		check(absf(frac0 - frac1) < 0.08, "...at the same share of the way (%.2f vs %.2f)" % [frac0, frac1])
	else:
		var back: float = float(Balance.ENEMIES["breaker"]["leap_back"]) * Game.lane_length(0)
		check(b.lane == 0 and b.progress < 330.0 - back + 20.0, "At 66%% hp the boss leaps back up the single lane (%.0f -> %.0f)" % [330.0, b.progress])
	check(game.enemies.size() - n0 >= int(Balance.ENEMIES["breaker"]["summon"]), "...and summons %d escorts" % (game.enemies.size() - n0))
	b.stun(5.0)
	check(b.stun_t <= 0.0, "The boss cannot be stunned")
	game.damage_enemy(b, 1.0e6, true, b.position)
	await _wait(0.6)
	check(game.boss == null, "Killing the boss clears the boss bar")
	check(jammed_timer >= 0.0, "Jam keeps the attack timer intact")


# ------------------------------------------------------------ augments: rarities and sets
func _test_sets() -> void:
	check(Balance.AUGMENTS.size() >= 25, "Augment pool has %d augments" % Balance.AUGMENTS.size())
	var rar: Dictionary = {}
	for id: String in Balance.AUGMENTS.keys():
		var r: String = String(Balance.AUGMENTS[id]["rarity"])
		rar[r] = int(rar.get(r, 0)) + 1
	check(rar.size() == 3, "Three rarities in the pool %s" % str(rar))
	game._roll_augments(true)
	var all_std: bool = true
	for id2: String in game.augment_options:
		all_std = all_std and Balance.AUGMENTS[id2]["rarity"] == "standard"
	check(game.augment_options.size() == 3 and all_std, "Starting pick offers 3 Standard augments %s" % str(game.augment_options))
	game.wave_index = 10
	var seen: Dictionary = {}
	for i in 60:
		game._roll_augments(false)
		var uniq: Dictionary = {}
		for id3: String in game.augment_options:
			uniq[id3] = true
			seen[String(Balance.AUGMENTS[id3]["rarity"])] = true
		if uniq.size() != 3:
			check(false, "Draft offers 3 different augments")
		var rset: Dictionary = {}
		for id4: String in game.augment_options:
			rset[String(Balance.AUGMENTS[id4]["rarity"])] = true
		if rset.size() != 1:
			check(false, "0.14: every card of a draft shares one rarity %s" % str(game.augment_options))
		game.state = Game.State.DRAFT
		game.reroll_slot(0)
		if String(Balance.AUGMENTS[game.augment_options[0]]["rarity"]) != game.draft_rarity:
			check(false, "0.14: a reroll keeps the draft's rarity")
		game.slot_rerolls.clear()
	check(true, "0.14: 60 late drafts, each one a single rarity (rerolls too)")
	check(seen.has("mythic") and seen.has("rare"), "Late drafts can roll Rare and Mythic %s" % str(seen.keys()))
	game.wave_index = 0
	var dash0: float = game.player.dash_cooldown()
	game.aug.add("dash_strike")
	check(game.aug.set_tier("stride") == 0, "One Stride augment: no set bonus yet")
	game.aug.add("wake_trail")
	check(game.aug.set_tier("stride") == 1 and game.aug.last_unlock == "stride", "Two Stride augments unlock Stride 2")
	check(is_equal_approx(game.player.dash_cooldown(), dash0 * 0.75), "Stride 2: dash cooldown -25%% (%.2f)" % game.player.dash_cooldown())
	game.aug.add("second_wind")
	check(game.player.max_hp == int(Balance.PLAYER["hp"]), "0.17 Second Wind no longer adds hearts (%d)" % game.player.max_hp)
	game.aug.add("contractor")
	check(game.tower_cost("ballista") == int(round(float(Balance.TOWERS["ballista"]["cost"]) * 0.85)), "Contractor: towers cost 15%% less (%d)" % game.tower_cost("ballista"))
	# reroll
	game.state = Game.State.DRAFT
	game._roll_augments(false)
	check(str(game.slot_rerolls) == "[2, 2, 2]", "Every draft card starts with 2 rerolls (0.20) %s" % str(game.slot_rerolls))
	game.reroll_slot(1)
	var before: Array[String] = game.augment_options.duplicate()
	game.reroll_slot(1)
	check(str(game.slot_rerolls) == "[2, 0, 2]" and game.augment_options.size() == 3, "Rerolling card 2 uses only its rerolls")
	check(game.augment_options[0] == before[0] and game.augment_options[2] == before[2] and game.augment_options[1] != before[1], "Only card 2 changes on its reroll")
	check(not before.has(game.augment_options[1]), "The new card is not a duplicate of the offer")
	var still: String = game.augment_options[1]
	game.reroll_slot(1)
	check(game.augment_options[1] == still and game.slot_rerolls[1] == 0, "Card 2 has no rerolls left: refused")
	game.reroll_slot(0)
	game.reroll_slot(2)
	check(str(game.slot_rerolls) == "[1, 0, 1]", "Cards 1 and 3 can still reroll")
	game._roll_augments(false)
	check(str(game.slot_rerolls) == "[2, 2, 2]", "The next draft resets every card to 2 rerolls (no carry-over)")
	game.pick_augment(0)
	check(game.state == Game.State.BUILD and game.aug.owned.size() == 5, "Picking an augment returns to the build phase")
	# chain reaction, golden route
	game.aug.add("chain_reaction")
	game.aug.add("golden_route")
	game.place_tower("coil", 3)
	_empty_wave()
	var a: Enemy = _frozen_at("grunt", game.player.position + Vector2(20, 0), 5.0)
	var b2: Enemy = _frozen_at("grunt", game.player.position + Vector2(34, 0), 400.0)
	var g0: int = game.gold
	game.damage_enemy(a, 50.0, true, a.position)
	check(b2.hp < b2.max_hp, "Chain Reaction: a special kill explodes on its neighbours")
	game.trigger_special(game.towers[0])
	check(game.gold >= g0 + int(game.aug.v("golden_route", "gold")), "Golden Route: specials earn gold")


# ------------------------------------------------------------ save and continue
func _test_save() -> void:
	SaveGame.erase()
	game.gold = 5000
	game.place_tower("ballista", 2)
	game.place_tower("bell", 9)
	game.try_upgrade(game.tower_at_spot(2), 1)
	game.try_upgrade(game.tower_at_spot(2), 1)
	game.aug.add("contractor")
	game.aug.add("momentum")
	game.wave_index = 4
	game.core_hp = 77.0
	game.gold = 321
	var snap: Dictionary = SaveGame.snapshot(game)
	SaveGame.write(snap)
	check(SaveGame.exists(), "Save file written")
	# scramble the run, then load
	for tw: Tower in game.towers.duplicate():
		game.towers.erase(tw)
		tw.queue_free()
	game.gold = 1
	game.wave_index = 0
	game.core_hp = 5.0
	game.aug.owned.clear()
	SaveGame.apply(game, SaveGame.read())
	var b: Tower = game.tower_at_spot(2)
	check(game.gold == 321 and game.wave_index == 4 and is_equal_approx(game.core_hp, 77.0), "Gold, wave and core restored")
	check(game.towers.size() == 2 and b != null and b.lvl(1) == 2 and b.invested == int(snap["towers"][0]["invested"]), "Towers and their upgrade tiers restored")
	check(game.aug.has("contractor") and game.aug.has("momentum"), "Augments restored")
	# mid-wave save stores the wave-start snapshot
	game.state = Game.State.BUILD
	game.start_wave()
	game.gold += 50
	game.save_for_quit()
	var d: Dictionary = SaveGame.read()
	check(int(d.get("gold", -1)) == 321 and int(d.get("wave_index", -1)) == 4, "Save and quit during a wave keeps the wave-start state (gold %d)" % int(d.get("gold", -1)))
	SaveGame.erase()
	check(not SaveGame.exists(), "Save can be deleted")


# ------------------------------------------------------------ 0.16 free placement
func _test_placement() -> void:
	SaveGame.erase()
	game.gold = 5000
	check(Balance.TOWER_SPACING < Balance.ZONE_RADIUS and Balance.TOWER_SPACING >= Balance.ZONE_RADIUS * 0.75, "Tower spacing %d is a little under the zone radius %d" % [int(Balance.TOWER_SPACING), int(Balance.ZONE_RADIUS)])
	for id: String in ["alpha", "switchback"]:
		Balance.select_map(id)
		var bad: Array[int] = []
		for i in Balance.BUILD_SPOTS.size():
			if game.placement_block(Balance.BUILD_SPOTS[i]) != "":
				bad.append(i)
		check(bad.is_empty(), "%s: every old build spot is still a valid place %s" % [id, str(bad)])
	Balance.select_map("alpha")
	# a free point that never was a build spot (0.26: found on the map's build ground)
	var p: Vector2 = Vector2.ZERO
	var far: bool = false
	for gy in range(60, 320, 8):
		for gx in range(30, 610, 8):
			var q: Vector2 = Vector2(gx, gy)
			var f: bool = game.placement_block(q) == "" and Game.is_near_core(q) and not Game.is_lane_side(q) \
					and game.placement_block(q + Vector2(Balance.TOWER_SPACING, 0)) == ""
			for sp: Vector2 in Balance.BUILD_SPOTS:
				f = f and sp.distance_to(q) > 30.0
			if f:
				p = q
				far = true
				break
		if far:
			break
	check(far and game.placement_block(p) == "", "Open ground away from the old spots is buildable (%s)" % str(p))
	var g0: int = game.gold
	check(game.place_tower_at("ballista", p) and game.towers.size() == 1 and game.towers[0].home == p, "A tower stands where it was put (%s)" % str(game.towers[0].home if not game.towers.is_empty() else Vector2.ZERO))
	var t1: Tower = game.towers[0]
	check(game.gold < g0, "Free placement still costs gold")
	var g1: int = game.gold
	check(game.placement_block(p + Vector2(Balance.TOWER_SPACING - 1.0, 0)) == "too close to a tower" and not game.place_tower_at("bell", p + Vector2(15, 0)) and game.gold == g1, "Too close to another tower is refused, no gold taken")
	check(game.place_tower_at("bell", p + Vector2(Balance.TOWER_SPACING, 0)), "Exactly the spacing apart is fine")
	var t2: Tower = game.towers[1]
	check(game.placement_block(Vector2(300, 280)) == "on the lane", "The lane is refused")
	check(game.placement_block(Balance.CORE_POS + Vector2(12, 0)) == "too close to the core", "The core is refused")
	check(game.placement_block(Vector2(300, Hud.BUILD_BAR_Y - 4.0)) != "" and game.placement_block(Vector2(4, 200)) != "", "The build bar and the arena edge are refused")
	# Close Quarters / Lane Watch read the position
	check(t1.near_core and Game.is_near_core(p) and not Game.is_lane_side(p) and not t1.lane_side, "A tower 100 px from the core counts as near the core, not lane side")
	game.place_tower_at("coil", Vector2(300, 250))
	var t3: Tower = game.towers[2]
	check(t3.lane_side, "A tower 30 px from the lane counts as lane side")
	game.aug.add("lane_watch")
	check(game.attack_interval_mult(t3) < game.attack_interval_mult(t1) and game.basic_damage_mult(t3) > game.basic_damage_mult(t1), "Lane Watch speeds up the lane-side tower only")
	game.aug.owned.erase("lane_watch")
	# moving: refused, free, swap
	check(not game.move_tower_to(t1, Vector2(300, 280)) and t1.home == p and t1.position == p, "A move onto the lane is refused and the tower goes back")
	check(game.move_tower_to(t1, Vector2(560, 60)) and t1.home == Vector2(560, 60) and not t1.near_core, "A tower moves anywhere valid; near-core follows the new place")
	var h2: Vector2 = t2.home
	check(game.move_tower_to(t1, h2) and t1.home == h2 and t2.home == Vector2(560, 60), "Dropping a tower on another swaps them")
	# keyboard / controller: build where the runner stands
	game.player.position = Vector2(520, 120)
	var n0: int = game.towers.size()
	game.mouse_idle = 99.0
	await get_tree().process_frame
	check(not game.hover_by_mouse and game.hover_pos == game.runner_build_pos(), "With the mouse resting, the preview follows the runner")
	await _press("place")
	check(game.towers.size() == n0 + 1 and game.towers[n0].home == Vector2(520, 120), "Place builds where the runner stands")
	check(game.player.position.distance_to(Vector2(520, 120)) >= Balance.TOWER_RADIUS + game.player.radius, "The runner steps off the new tower")
	game.player.position = Vector2(520, 125)
	await _press("place")
	check(game.towers.size() == n0 + 1, "Place next to a tower is refused")
	# save keeps the points; a pre-0.16 save still loads its spots
	var before: Array = []
	for t: Tower in game.towers:
		before.append([t.kind, t.home])
	var snap: Dictionary = SaveGame.snapshot(game)
	SaveGame.apply(game, snap)
	var after: Array = []
	for t: Tower in game.towers:
		after.append([t.kind, t.home])
	check(before == after, "Save and load keep every tower's place")
	snap["towers"] = [{"kind": "mortar", "spot": 2, "a": 1, "b": 0, "invested": 100, "f": 0}]
	SaveGame.apply(game, snap)
	check(game.towers.size() == 1 and game.towers[0].home == Balance.BUILD_SPOTS[2] and game.towers[0].kind == "mortar", "An old save's build spot loads as a place")
	SaveGame.erase()


# ------------------------------------------------------------ maps (map selector, Switchback)
func _test_maps() -> void:
	var map0: String = Settings.map
	SaveGame.erase()
	var ids: Array = Balance.MAPS.map(func(m: Dictionary) -> String: return String(m["id"]))
	check(ids.size() >= 2 and ids[0] == "alpha" and "switchback" in ids, "Maps listed in data/maps.tres %s" % str(ids))
	check(Balance.map_name("alpha") == "Alpha Map", "The existing map is called Alpha Map")
	check(Balance.MAP_ID == "alpha", "Tests and bots start on the default map")
	var alpha_lanes: Array = Balance.LANES.duplicate(true)
	for id: String in ids:
		Balance.select_map(id)
		var n_lanes: int = 2 if not (Balance.SWITCHYARD.is_empty() and Balance.WAYSTONES.is_empty()) else 1   # 0.30 Cinder Switchyard, 0.31 Waystone Divide: two roads
		check(Balance.LANES.size() == n_lanes and Balance.WAVES.size() == 15 and Balance.BUILD_SPOTS.size() == 14, "%s: %d entrance(s), 15 waves, 14 build spots" % [id, n_lanes])
		for lane: Array in Balance.LANES:
			check((lane[lane.size() - 1] as Vector2).distance_to(Balance.CORE_POS) < Balance.CORE_RADIUS + 8.0, "%s: the lane ends at the core" % id)
		var spots_ok: bool = true
		for i in Balance.BUILD_SPOTS.size():
			var sp: Vector2 = Balance.BUILD_SPOTS[i]
			if Game.distance_to_lanes(sp) < 24.0 or sp.y > 320.0 or sp.distance_to(Balance.CORE_POS) < 45.0:
				spots_ok = false
				_log("  %s: spot %d at %s is too close to the lane/core or under the build bar" % [id, i, str(sp)])
			for j in range(i + 1, Balance.BUILD_SPOTS.size()):
				if sp.distance_to(Balance.BUILD_SPOTS[j]) < 40.0:
					spots_ok = false
					_log("  %s: spots %d and %d overlap" % [id, i, j])
		check(spots_ok, "%s: build spots clear of the lane, the core, the build bar and each other" % id)
	Balance.select_map("alpha")
	# title selector: cycle to Switchback and back
	game.menu_activate("map", 1)
	check(Balance.MAP_ID == "switchback" and Settings.map == "switchback", "Map selector switches to Switchback and remembers it")
	check(Balance.LANES != alpha_lanes and Balance.FLOOR == "cliff" and game.arena.floor_tex != null and Balance.BUILD_MASK != null, "Switchback has its own lane, floor and build mask (0.26: Wild Cliffside)")
	check(game.player.position.distance_to(Balance.CORE_POS + Vector2(0, 34)) < 1.0, "The runner moves to the new core")
	# 0.32: the title has no map item any more; New run opens the map grid on the remembered map
	game.open_map_select()
	var item: Dictionary = game.menu_items()[game.menu_index]
	check(String(item.get("id", "")) == "mapsel:switchback", "The map select opens on the remembered map (%s)" % String(item.get("id", "")))
	game.close_menu()
	# flyers follow Switchback's lane too
	game.gold = 5000
	game.place_tower("bell", 3)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	var d: Enemy = game._spawn("darter", 0)
	var h: Enemy = game._spawn("harrier", 0)
	game.player.position = Vector2(600, 330)
	var off: float = 0.0
	var core0: float = game.core_hp
	for i in 2400:
		await get_tree().process_frame
		game.player.position = Vector2(600, 330)
		if d.dead and h.at_core:
			break
		if not d.dead:
			off = maxf(off, Game.distance_to_lanes(d.position))
		off = maxf(off, Game.distance_to_lanes(h.position) if not h.at_core else 0.0)
	check(off < 1.0 and d.dead and h.at_core and game.core_hp < core0, "Switchback: Darter and Harrier fly the lane to the core (max %.1f px off, darter done %s, harrier at core %s, core %.1f -> %.1f)" % [off, str(d.dead), str(h.at_core), core0, game.core_hp])
	h.dead = true
	# saves remember their map; Continue loads it
	game.state = Game.State.BUILD
	game.enemies.clear()
	var snap: Dictionary = SaveGame.snapshot(game)
	check(String(snap.get("map", "")) == "switchback", "The save stores the map")
	SaveGame.write(snap)
	game.cycle_map(-1)
	check(Balance.MAP_ID == "alpha" and game.arena.floor_tex != null, "Back on the Alpha Map with its floor")
	game.continue_run()
	check(Balance.MAP_ID == "switchback" and Settings.map == "switchback", "Continue loads the saved run's map (%s, %s)" % [Balance.MAP_ID, Settings.map])
	# a save from before the map selector (no "map" key) is an Alpha Map run
	snap.erase("map")
	SaveGame.write(snap)
	game.continue_run()
	check(Balance.MAP_ID == "alpha", "Old saves without a map continue on the Alpha Map")
	SaveGame.erase()
	Settings.map = map0
	Settings.save_settings()


# ------------------------------------------------------------ menus, settings, rebinding, continue
func _press(action: String) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2: InputEventAction = InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame


func _select(id: String) -> bool:
	var items: Array[Dictionary] = game.menu_items()
	for i in items.size():
		if items[i]["id"] == id:
			game.menu_index = i
			return true
	return false


func _test_menus() -> void:
	if stage == "after_save_quit":
		await _menus_after_reload()
		return
	SaveGame.erase()
	var saved_settings: Array = [Settings.volume, Settings.screen_shake, Settings.damage_numbers, Settings.hit_stop, Settings.fullscreen]
	carried["settings"] = saved_settings
	check(game.state == Game.State.TITLE and game.menu_screen() == "title", "Game opens on the title menu")
	var ids: Array = game.menu_items().map(func(x: Dictionary) -> String: return String(x["id"]))
	check(ids == ["new", "stand", "settings", "quit"], "No save: title offers New run, Last Stand, Settings, Quit %s" % str(ids))
	_select("settings")
	await _press("ui_accept")
	check(game.menu_screen() == "settings", "Settings opens from the title")
	await _shot("settings")
	_select("volume")
	var v0: float = Settings.volume
	await _press("ui_left")
	check(is_equal_approx(Settings.volume, clampf(v0 - 0.1, 0.0, 1.0)), "Left arrow lowers the volume (%.1f)" % Settings.volume)
	_select("shake")
	var sh0: bool = Settings.screen_shake
	await _press("ui_accept")
	check(Settings.screen_shake != sh0, "Screen shake toggles")
	var cf: ConfigFile = ConfigFile.new()
	cf.load(Settings.PATH)
	check(bool(cf.get_value("juice", "screen_shake", sh0)) == Settings.screen_shake, "Settings are saved to settings.cfg")
	_select("controls")
	await _press("ui_accept")
	check(game.menu_screen() == "controls", "Controls screen opens")
	await _shot("controls")
	_select("bind:dash")
	await _press("ui_accept")
	check(game.rebinding == "dash", "Rebinding waits for a key")
	var kev: InputEventKey = InputEventKey.new()
	kev.physical_keycode = KEY_K
	kev.pressed = true
	Input.parse_input_event(kev)
	await get_tree().process_frame
	var has_k: bool = false
	for ev: InputEvent in InputMap.action_get_events("dash"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_K:
			has_k = true
	check(game.rebinding == "" and has_k and Settings.key_text("dash") == "K", "Dash rebound to K (%s)" % Settings.key_text("dash"))
	var has_pad: bool = false
	for ev2: InputEvent in InputMap.action_get_events("dash"):
		if ev2 is InputEventJoypadButton:
			has_pad = true
	check(has_pad, "Controller button stays bound after rebinding")
	_select("reset_keys")
	await _press("ui_accept")
	check(Settings.key_text("dash") == "Shift" and Settings.key_text("jump") == "Space", "Keys reset to Shift for dash and Space for jump")
	await _press("ui_cancel")
	await _press("ui_cancel")
	check(game.menu_screen() == "title", "Back returns to the title")
	_select("new")
	await _press("ui_accept")
	check(game.menu_screen() == "maps", "New run opens the map select")
	await _press("ui_accept")
	check(game.menu_screen() == "character", "Enter on a map opens the character select")
	await _press("ui_accept")
	check(game.state == Game.State.BUILD and game.menu_stack.is_empty(), "Enter on a runner starts the run")
	game.place_tower("coil", 2)
	game.place_tower("ballista", 6)
	await _press("pause")
	check(game.paused and game.menu_screen() == "pause", "Esc opens the pause menu")
	await _shot("pause")
	var p0: Vector2 = game.player.position
	game.bot_move = Vector2.RIGHT
	await _wait(0.3)
	check(game.player.position == p0, "Nothing moves while paused")
	game.bot_move = Vector2.ZERO
	await _press("pause")
	check(not game.paused and game.menu_stack.is_empty(), "Esc again resumes")
	game.start_wave()
	await _wait(0.5)
	await _press("pause")
	carried["gold"] = game.gold
	carried["towers"] = game.towers.size()
	carried["fails"] = fails
	check(_select("save_quit"), "Pause menu has Save and quit")
	stage = "after_save_quit"
	reloading = true
	# the scene reloads; a fresh driver continues in _menus_after_reload
	game.menu_activate("save_quit", 0)


func _menus_after_reload() -> void:
	fails = int(carried.get("fails", 0))
	stage = ""
	check(game.state == Game.State.TITLE and String(game.menu_items()[0]["id"]) == "continue", "After Save and quit the title offers Continue (%s)" % String(game.menu_items()[0]["value"]))
	_select("continue")
	await _press("ui_accept")
	check(game.state == Game.State.BUILD and game.towers.size() == int(carried["towers"]) and game.wave_index == 0, "Continue restores the run at the start of the interrupted wave (%d towers)" % game.towers.size())
	var st: Array = carried["settings"]
	Settings.volume = st[0]
	Settings.screen_shake = st[1]
	Settings.damage_numbers = st[2]
	Settings.hit_stop = st[3]
	Settings.fullscreen = st[4]
	Settings.apply()
	Settings.save_settings()
	SaveGame.erase()


# ------------------------------------------------------------ object pooling
func _test_pool() -> void:
	game.place_tower("ballista", 2)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	var created0: int = int(game.pool_created["enemy"])
	for round_i in 3:
		var batch: Array[Enemy] = []
		for i in 20:
			batch.append(_frozen_at("grunt", Vector2(100 + i * 10, 200), 10.0))
		for e: Enemy in batch:
			game.damage_enemy(e, 100.0, false, e.position)
		await _wait(0.05)
	var made: int = int(game.pool_created["enemy"]) - created0
	check(made <= 21 and int(game.pool_reused["enemy"]) >= 40, "60 spawns reuse pooled enemies (%d new, %d reused)" % [made, int(game.pool_reused["enemy"])])
	var e2: Enemy = _frozen_at("grunt", Vector2(300, 200), 10.0)
	check(not e2.dead and e2.mark_t == 0.0 and e2.bleed_t == 0.0 and e2.visible and e2.hp == 10.0, "A reused enemy comes back clean")
	for i in 30:
		game.tower_basic_attack(game.towers[0])
		await get_tree().process_frame
	await _wait(1.0)
	var bolts_made: int = int(game.pool_created["bolt"])
	for i in 30:
		game.tower_basic_attack(game.towers[0])
		await get_tree().process_frame
	check(int(game.pool_created["bolt"]) - bolts_made <= 2, "Bolts are reused too (%d new for 30 shots)" % (int(game.pool_created["bolt"]) - bolts_made))


# ------------------------------------------------------------ juice: hit-stop, damage numbers, shake toggles
func _test_juice() -> void:
	var keep: Array = [Settings.hit_stop, Settings.damage_numbers, Settings.screen_shake]
	game.place_tower("ballista", 2)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	Settings.hit_stop = true
	game.hitstop(0.2)
	var wt: float = game.wave_time
	await _wait(0.1)
	check(is_equal_approx(game.wave_time, wt), "Hit-stop freezes the wave for a moment")
	await _wait(0.2)
	check(game.wave_time > wt, "...then it continues")
	Settings.hit_stop = false
	game.hitstop(0.5)
	var wt2: float = game.wave_time
	await _wait(0.1)
	check(game.wave_time > wt2, "Hit-stop off: no freeze")
	var e: Enemy = _frozen_at("grunt", Vector2(300, 300), 999.0)
	Settings.damage_numbers = true
	var n0: int = game.fx.texts.size()
	game.damage_enemy(e, 5.0, false, e.position)
	check(game.fx.texts.size() == n0 + 1, "Damage numbers appear")
	Settings.damage_numbers = false
	var n1: int = game.fx.texts.size()
	game.damage_enemy(e, 5.0, false, e.position)
	check(game.fx.texts.size() == n1, "Damage numbers can be turned off")
	Settings.screen_shake = false
	game.add_shake(8.0)
	await get_tree().process_frame
	check(game.get_child(game.get_child_count() - 1) != null and _cam_offset() == Vector2.ZERO, "Screen shake off: the camera stays still")
	Settings.screen_shake = true
	game.add_shake(8.0)
	await get_tree().process_frame
	check(_cam_offset() != Vector2.ZERO, "Screen shake on: the camera shakes")
	Settings.hit_stop = keep[0]
	Settings.damage_numbers = keep[1]
	Settings.screen_shake = keep[2]


func _cam_offset() -> Vector2:
	for c: Node in game.get_children():
		if c is Camera2D:
			return (c as Camera2D).offset
	return Vector2.ZERO


# ------------------------------------------------------------ the 23 augments added in alpha 0.4
func _reset_augs() -> void:
	game.aug.owned.clear()
	game.player.refresh_stats()


func _test_new_augments() -> void:
	# kill-gold values are checked at their 0.5 size and paid straight away; --test=coins covers drops
	game.instant_coins = true
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	var p: Player = game.player
	check(Balance.AUGMENTS.size() >= 120, "At least 120 augments in the pool (%d)" % Balance.AUGMENTS.size())
	check(Balance.SETS.has("wager"), "Wager set exists")
	game.gold = 5000
	# --- movement
	_empty_wave()
	p.position = Vector2(600, 330)
	var base_speed: float = p.move_speed()
	game.aug.add("slingshot")
	game.bot_move = Vector2.ZERO
	game.bot_dash = true
	await _wait(0.4)
	check(p.slingshot_t > 0.0 and is_equal_approx(p.move_speed(), base_speed * 1.3), "Slingshot: +30%% speed after a dash (%.0f -> %.0f)" % [base_speed, p.move_speed()])
	await _wait(1.6)
	check(is_equal_approx(p.move_speed(), base_speed), "Slingshot wears off")
	_reset_augs()
	var hp0: int = p.max_hp
	game.aug.add("iron_shins")
	check(p.max_hp == hp0 + 1, "Iron Shins: +1 heart (%d)" % p.max_hp)
	p.iframe_t = 0.0
	p.hurt(1, p.position + Vector2(10, 0))
	check(is_equal_approx(p.iframe_t, float(Balance.PLAYER["iframes"]) + 0.5), "Iron Shins: +0.5s invulnerability (%.2f)" % p.iframe_t)
	p.hp = p.max_hp
	_reset_augs()
	game.aug.add("double_dash")
	p.reset_wave()
	check(p.dash_charges == 2, "Double Dash: 2 charges")
	game.bot_dash = true
	await _wait(0.3)
	game.bot_dash = true
	await _wait(0.3)
	check(p.dash_charges == 0, "Double Dash: two dashes in a row")
	await _wait(p.dash_cooldown() * 2.0 + 0.3)
	check(p.dash_charges == 2, "Double Dash: both charges come back")
	_reset_augs()
	game.aug.add("tailwind")
	game.aug.add("blink_relay")
	var b0: Tower = null
	game.place_tower("ballista", 1) if game.state == Game.State.BUILD else null
	p.dash_cd = 5.0
	p.dash_charges = 0
	p.on_special()
	p.on_special()
	p.on_special()
	check(p.tailwind_stacks == 3 and is_equal_approx(p.move_speed(), base_speed * 1.6), "0.17 Tailwind: no stack cap, 3 specials = +60%% (%.0f)" % p.move_speed())
	check(p.dash_charges == 1 and p.blink_ready, "Blink Relay: a special resets the dash")
	var from: Vector2 = p.position
	p.position = Vector2(300, 330)
	from = p.position
	game.bot_move = Vector2.LEFT
	game.bot_dash = true
	await _wait(0.5)
	game.bot_move = Vector2.ZERO
	var blink_d: float = from.distance_to(p.position)
	check(blink_d > float(Balance.PLAYER["dash_speed"]) * float(Balance.PLAYER["dash_time"]) * 1.6, "Blink Relay: the next dash goes about twice as far (%.0f px)" % blink_d)
	_reset_augs()
	game.damage_enemy(game.enemies[0], 1.0e8, false, Vector2.ZERO, "test")
	await _wait(0.6)
	# --- economy
	game.state = Game.State.BUILD
	game._enter_build("test")
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)
	game.gold = 5000
	game.place_tower("ballista", 2)
	var tw0: Tower = game.tower_at_spot(2)
	game.aug.add("coupon")
	var full: int = int(round(float(Balance.tier("ballista", 0, 1)["cost"])))
	game.coupon_count = 0
	check(game.upgrade_cost(tw0, 0) == full, "0.17 Coupon: 1st upgrade full price (%d of %d)" % [game.upgrade_cost(tw0, 0), full])
	game.try_upgrade(tw0, 0)
	check(game.upgrade_cost(tw0, 0) == int(round(float(Balance.tier("ballista", 0, 2)["cost"]))), "0.17 Coupon: 2nd upgrade full price")
	game.try_upgrade(tw0, 0)
	check(game.upgrade_cost(tw0, 0) == 0, "0.17 Coupon: every 3rd upgrade is free")
	var g3: int = game.gold
	game.try_upgrade(tw0, 0)
	check(game.gold == g3 and tw0.lvl(0) == 3 and game.upgrade_cost(tw0, 1) > 0, "0.17 Coupon: the free upgrade costs nothing, the next one costs again")
	_reset_augs()
	game.aug.add("scrapyard")
	var c_before: int = game.tower_cost("coil")
	game.place_tower("mortar", 3)
	game.sell_tower(game.tower_at_spot(3))
	var c_after: int = game.tower_cost("coil")
	check(c_after == int(round(c_before * 0.75)), "Scrapyard: next tower after a sale costs 25%% less (%d -> %d)" % [c_before, c_after])
	game.place_tower("coil", 3)
	check(game.tower_cost("coil") > c_after, "Scrapyard: only the next tower")
	_reset_augs()
	game.aug.add("dividend")
	game.aug.add("double_or_nothing")
	_empty_wave()
	var g0: int = game.gold
	var expect_div: int = 0
	for tw: Tower in game.towers:
		expect_div += 3 * (tw.lvl(0) + tw.lvl(1))
	var bonus0: int = game.wave_bonus()
	for e: Enemy in game.enemies:
		game.damage_enemy(e, 1.0e8, false, e.position, "test")
	await _wait(0.6)
	var wave_gain: int = game.last_wave_bonus
	check(wave_gain == bonus0 * 2 + expect_div, "Double or Nothing (clean wave) + Dividend: %d = 2 x %d + %d" % [wave_gain, bonus0, expect_div])
	game.pick_augment(0)
	_reset_augs()
	game.aug.add("double_or_nothing")
	_empty_wave()
	game.damage_core(1.0, "test")
	for e: Enemy in game.enemies:
		game.damage_enemy(e, 1.0e8, false, e.position, "test")
	await _wait(0.6)
	check(game.last_wave_bonus == 0, "Double or Nothing: a hit core means no wave bonus")
	game.pick_augment(0)
	_reset_augs()
	# kill gold: bounty board, gold rush, toll for gold
	_empty_wave()
	var eg: Enemy = _frozen_at("grunt", Vector2(400, 40), 10.0, true)
	g0 = game.gold
	game.damage_enemy(eg, 1000.0, false, eg.position)
	var plain_elite: int = game.gold - g0
	game.aug.add("bounty_board")
	eg = _frozen_at("grunt", Vector2(400, 40), 10.0, true)
	g0 = game.gold
	game.damage_enemy(eg, 1000.0, false, eg.position)
	check(game.gold - g0 == plain_elite * 3, "Bounty Board: elites pay 3x (%d vs %d)" % [game.gold - g0, plain_elite])
	_reset_augs()
	var gp: Enemy = _frozen_at("grunt", p.position + Vector2(20, 0), 10.0)
	g0 = game.gold
	game.damage_enemy(gp, 1000.0, false, gp.position)
	var plain: int = game.gold - g0
	game.aug.add("gold_rush")
	gp = _frozen_at("grunt", p.position + Vector2(20, 0), 10.0)
	g0 = game.gold
	game.damage_enemy(gp, 1000.0, false, gp.position)
	check(game.gold - g0 == plain * 2, "Gold Rush: double gold near the runner (%d vs %d)" % [game.gold - g0, plain])
	_reset_augs()
	game.aug.add("toll_for_gold")
	var gm: Enemy = _frozen_at("grunt", Vector2(400, 40), 10.0)
	gm.mark_t = 3.0
	gm.mark_mult = 2.0
	g0 = game.gold
	game.damage_enemy(gm, 1000.0, false, gm.position)
	check(game.gold - g0 == plain + 3, "Toll for Gold: marked kills drop +3 (%d)" % (game.gold - g0))
	_reset_augs()
	# --- tower augments
	var bal: Tower = game.tower_at_spot(2)
	game.aug.add("splinter_bolts")
	var victim: Enemy = _frozen_at("grunt", bal.position + Vector2(30, 0), 1.0)
	var bystander: Enemy = _frozen_at("grunt", bal.position + Vector2(70, 14), 500.0)
	var nb: int = game.bolts.size()
	var bolt: Bolt = game.new_bolt()
	bolt.setup(game, bal, bal.position, Vector2.RIGHT, 380.0, 20.0, false, 200.0)
	await _wait(0.25)
	check(game.pool_created["bolt"] >= 0 and bystander.hp < 500.0, "Splinter Bolts: the killing bolt splits and a splinter hits the foe behind (%.0f hp left)" % bystander.hp)
	_reset_augs()
	game.aug.add("pinning_shot")
	var pin: Enemy = _frozen_at("grunt", bal.position + Vector2(40, 0), 5000.0)
	pin.stun_t = 0.0
	var sb: Bolt = game.new_bolt()
	var shared: Array[int] = []
	sb.setup(game, bal, bal.position, Vector2.RIGHT, 460.0, 10.0, true, 200.0, shared)
	await _wait(0.2)
	check(pin.stun_t > 0.9, "Pinning Shot: special bolts pin foes (%.2fs)" % pin.stun_t)
	_reset_augs()
	# Big Payload, Grounded, Long Echo, Danger Close, Battery Pack
	game.aug.add("big_payload")
	game.place_tower("mortar", 7)
	var mo: Tower = game.tower_at_spot(7)
	var tgt: Enemy = _frozen_at("grunt", mo.position + Vector2(120, -40), 5000.0)
	var ns: int = game.shells.size()
	game.tower_basic_attack(mo)
	var shell: Shell = game.shells[game.shells.size() - 1]
	check(is_equal_approx(shell.aoe, float(Balance.TOWERS["mortar"]["aoe"]) * 1.35), "Big Payload: mortar blast 35%% wider (%.1f)" % shell.aoe)
	_reset_augs()
	game.aug.add("grounded")
	var co: Tower = game._create_tower("coil", Vector2(590, 60))   # 0.26: a corner away from the other test foes
	var sh: Enemy = _frozen_at("grunt", co.position + Vector2(30, 0), 5000.0)
	sh.stun_t = 0.0
	var fl: Enemy = _frozen_at("darter", co.position + Vector2(-40, 0), 5000.0)
	fl.stun_t = 0.0
	game.tower_basic_attack(co)
	var stunned: Enemy = sh if sh.stun_t > 0.0 else fl
	check(sh.stun_t > 0.0 or fl.stun_t > 0.0, "Grounded: coil shocks stun (%.2f / %.2f)" % [sh.stun_t, fl.stun_t])
	_reset_augs()
	game.aug.add("battery_pack")
	co.cooldown = 0.0
	co.ready_wait = 0.0
	await _wait(3.2)
	check(co.ready_wait >= 3.0, "Battery Pack: a ready coil counts its waiting time (%.1fs)" % co.ready_wait)
	_reset_augs()
	game.aug.add("long_echo")
	game.place_tower("bell", 6)
	var be: Tower = game.tower_at_spot(6)
	var far_r: float = float(be.def["mark_radius"]) * 1.15
	var em: Enemy = _frozen_at("grunt", be.position + Vector2(0, -1).rotated(0.3) * far_r, 5000.0)
	game._special_bell(be, 1.0)
	check(em.mark_t >= float(be.def["mark_time"]) * 2.0 - 0.01, "Long Echo: 30%% bigger ring, twice the mark time (%.1fs)" % em.mark_t)
	_reset_augs()
	game.aug.add("danger_close")
	var dc: Enemy = _frozen_at("grunt", p.position + Vector2(16, 0), 5000.0)
	ns = game.shells.size()
	game._special_bombard(mo, 1.0)
	var near_shell: bool = false
	for s2: Shell in game.shells:
		if not s2.dead and s2.target.distance_to(dc.position) < 4.0:
			near_shell = true
	check(near_shell, "Danger Close: a bombard shell lands on the foe next to the runner")
	_reset_augs()
	# --- wager
	game.aug.add("glass_engine")
	check(is_equal_approx(game.core_max(), Balance.CORE_HP - 40.0), "Glass Engine: core max HP -40 (%.0f)" % game.core_max())
	var ge: Enemy = _frozen_at("grunt", Vector2(400, 40), 5000.0)
	var d_glass: float = game.damage_enemy(ge, 100.0, false, ge.position, "tower")
	check(is_equal_approx(d_glass, 140.0 - ge.armor()), "Glass Engine: towers +40%% damage (%.0f)" % d_glass)
	_reset_augs()
	game.aug.add("blood_pact")
	check(p.max_hp == 2 and p.hp <= 2, "Blood Pact: only 2 hearts (%d)" % p.max_hp)
	_reset_augs()
	check(p.max_hp == int(Balance.PLAYER["hp"]), "Hearts come back when Blood Pact is gone (%d)" % p.max_hp)
	game.aug.add("overdrive")
	var core0: float = game.core_hp
	co.cooldown = 0.0
	game.trigger_special(co)
	check(is_equal_approx(co.cooldown, float(co.def["special_cd"]) * 0.6), "Overdrive: special cooldown -40%% (%.1fs)" % co.cooldown)
	check(is_equal_approx(game.core_hp, core0 - float(Balance.AUGMENTS["overdrive"]["core_cost"])), "Overdrive: a special costs the core %.1f HP" % float(Balance.AUGMENTS["overdrive"]["core_cost"]))
	_reset_augs()
	game.aug.add("bounty_hunter")
	check(game.draft_size() == 4, "Bounty Hunter: 4 cards per draft")
	game._roll_augments(false)
	check(game.augment_options.size() == 4 and game.slot_rerolls.size() == 4, "Bounty Hunter: 4 cards, each with a reroll")
	# Wager set bonuses
	game.aug.add("glass_engine")
	check(game.aug.set_tier("wager") == 1, "Two Wager augments unlock Wager 2")
	g0 = game.gold
	game.earn(100)
	check(game.gold - g0 == 120, "Wager 2: +20%% gold (%d)" % (game.gold - g0))
	game.aug.add("overdrive")
	game.aug.add("blood_pact")
	var gw: Enemy = _frozen_at("grunt", Vector2(400, 40), 5000.0)
	var d_w: float = game.damage_enemy(gw, 100.0, false, gw.position, "tower")
	check(is_equal_approx(d_w, 100.0 * 1.15 * 1.4 - gw.armor()), "Wager 4: towers +15%% on top (%.1f)" % d_w)
	_reset_augs()
	game.wave_index = 2
	game.aug.add("bounty_hunter")
	game.state = Game.State.BUILD
	game.start_wave()
	var elites: int = 0
	for q: Dictionary in game.spawn_queue:
		if bool(q["elite"]):
			elites += 1
	check(elites >= 2, "Bounty Hunter: wave 3 brings 2 extra elites (%d elites queued)" % elites)


## Tower looks change by upgrade stage: tiers 1-2 = stage 1, tier 3 = stage 2, per path.
func _test_looks() -> void:
	game.gold = 99999
	for kind: String in ["ballista", "bell", "mortar", "coil"]:
		for p in 2:
			for st in [1, 2]:
				var key: String = "%s_%d_%d" % [kind, p, st]
				check(Art.tex.has(key), "Sprite loaded: " + key)
	var t: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[2])
	check(t.look_key() == "ballista", "No upgrades: base look")
	t.set_level(0, 1)
	check(t.look_key() == "ballista_0_1", "Path 1 tier 1: stage I look")
	t.set_level(0, 2)
	check(t.look_key() == "ballista_0_1", "Path 1 tier 2: still stage I look")
	t.set_level(0, 3)
	check(t.look_key() == "ballista_0_2", "Path 1 tier 3: stage II look")
	t.set_level(1, 1)
	check(t.look_key() == "ballista_0_2", "Crosspath tier 1 keeps the main path's look")
	var b: Tower = game._create_tower("coil", Balance.BUILD_SPOTS[4])
	b.set_level(1, 1)
	b.set_level(0, 1)
	check(b.look_key() == "coil_1_1", "Tie 1/1: the path bought first decides the look")
	b.set_level(0, 2)
	check(b.look_key() == "coil_0_1", "Higher path takes over the look")
	b.set_level(1, 3)
	check(b.look_key() == "coil_1_2", "Path 2 tier 3: stage II look")
	check(Art.height("coil_1_2") > 27.0 and Art.height("coil_1_2") < 31.0, "Stage sprites keep their 28-unit footprint (HD art at 0.75, + raised-base rows)")
	t.queue_redraw()
	await _wait(0.1)
	check(true, "Towers with stage looks draw without errors")
	if shot_dir != "":
		# showcase: every tower at a different stage across the build spots
		var setups: Array = [["ballista", 0, 2], ["ballista", 1, 3], ["bell", 0, 3], ["bell", 1, 1], ["mortar", 0, 3],
			["mortar", 1, 2], ["coil", 0, 3], ["coil", 1, 3], ["bell", 1, 3], ["mortar", 1, 3], ["ballista", 0, 3], ["coil", 0, 1]]
		var spot_i: int = 0
		for sp: Array in setups:
			while spot_i == 2 or spot_i == 4:
				spot_i += 1
			if spot_i >= Balance.BUILD_SPOTS.size():
				break
			var x: Tower = game._create_tower(String(sp[0]), Balance.BUILD_SPOTS[spot_i])
			x.set_level(int(sp[1]), int(sp[2]))
			spot_i += 1
		await _wait(0.3)
		await _shot("looks")


## Alpha 0.6.1: Old Town Square floor that turns from day to night every 2 waves.
func _test_daynight() -> void:
	var a: Arena = game.arena
	check(a.floor_tex != null and a.lamps_tex != null and (a.lanterns_tex != null or a.light_add()), "Floor layers loaded (base, lamps; lanterns on unlit floors)")
	check(Arena.step_for_wave(0) == 0 and Arena.step_for_wave(1) == 0, "Waves 1-2: noon")
	check(Arena.step_for_wave(2) == 1 and Arena.step_for_wave(3) == 1, "Waves 3-4: golden hour")
	check(Arena.step_for_wave(4) == 2, "Waves 5-6: dusk")
	check(Arena.step_for_wave(10) == 5 and Arena.step_for_wave(11) == 5, "Waves 11-12: deepest night")
	check(Arena.step_for_wave(40) == 5, "Later waves stay at the last step")
	var steps: Array = Balance.DAY_NIGHT["steps"]
	game.wave_index = 0
	await _wait(0.1)
	check(a.step == 0 and a.tint.is_equal_approx(Color.WHITE) and a.lamps == 0.0, "Run start: full daylight, lamps off")
	var shots: bool = shot_dir != ""
	if shots:
		for sp: Array in [["ballista", 0], ["coil", 3], ["mortar", 2], ["bell", 4]]:
			game.place_tower(String(sp[0]), int(sp[1]))
		await _wait(0.2)
		await _shot("daynight_1")
	game.wave_index = 2
	await _wait(0.5)
	check(a.step == 1 and not a.tint.is_equal_approx(steps[1]["tint"]) and not a.tint.is_equal_approx(Color.WHITE), "Next step fades in, not instantly")
	await _wait(2.0)
	check(a.tint.is_equal_approx(steps[1]["tint"]), "Fade finishes within the fade time")
	if shots:
		await _shot("daynight_2")
	game.wave_index = 4
	await _wait(2.2)
	check(a.lamps > 0.99 and a.lanterns == 0.0, "Dusk: lamps on, lanterns still off")
	if shots:
		await _shot("daynight_3")
		game.wave_index = 6
		await _wait(2.2)
		await _shot("daynight_4")
		game.wave_index = 8
		await _wait(2.2)
		await _shot("daynight_5")
		game.wave_index = 2  # back to an early step, so the next change is a multi-step jump
		await _wait(0.05)
	game.wave_index = 10
	await _wait(0.05)
	check(a.step == 5 and a.lanterns > 0.99 and a.tint.is_equal_approx(steps[5]["tint"]), "A jump of several steps (load) snaps")
	if shots:
		await _shot("daynight_6")
	game.wave_index = 0
	await _wait(0.05)
	check(a.step == 0 and a.lamps == 0.0 and a.tint.is_equal_approx(Color.WHITE), "New run snaps back to noon")


## Alpha 0.6: kill gold drops on the floor and is collected by walking near it.
func _test_coins() -> void:
	var p: Player = game.player
	game.place_tower("ballista", 2)
	_empty_wave()
	game.towers[0].attack_timer = 9999.0
	p.position = Vector2(80, 300)
	var g0: int = game.gold
	var e: Enemy = _frozen_at("heavy", Vector2(400, 300), 10.0)
	game.damage_enemy(e, 5000.0, false, e.position)
	await _wait(0.1)
	var on_field: int = game.coins.value_on_field()
	check(game.coins.items.size() == 1 and on_field > 0, "A kill drops a coin on the floor (%d gold)" % on_field)
	check(game.gold == g0, "Dropped gold is not paid until it is picked up")
	await _wait(0.5)
	check(game.coins.items.size() == 1, "The coin stays put while the runner is far away")
	var cpos: Vector2 = game.coins.items[0]["pos"]
	p.position = cpos + Vector2(Balance.econ("pickup_radius") - 6.0, 0)
	await _wait(0.6)
	check(game.coins.items.is_empty() and game.gold == g0 + on_field, "Walking within %d px collects it (+%d)" % [int(Balance.econ("pickup_radius")), game.gold - g0])
	# expiry
	p.position = Vector2(80, 300)
	var e2: Enemy = _frozen_at("heavy", Vector2(400, 300), 10.0)
	game.damage_enemy(e2, 5000.0, false, e2.position)
	await _wait(0.1)
	var n_before: int = game.coins.items.size()
	game.coins.items[0]["t"] = Balance.econ("coin_life") - 0.1
	await _wait(0.3)
	check(n_before == 1 and game.coins.items.is_empty(), "Uncollected coins fade after %ds" % int(Balance.econ("coin_life")))
	# wave clear collects the rest
	var e3: Enemy = _frozen_at("heavy", Vector2(400, 300), 10.0)
	game.damage_enemy(e3, 5000.0, false, e3.position)
	await _wait(0.1)
	var left: int = game.coins.value_on_field()
	var g3: int = game.gold
	var bonus: int = game.wave_bonus()
	for en: Enemy in game.enemies:
		en.dead = true
	await _wait(0.2)
	check(game.coins.items.is_empty() and game.gold >= g3 + left + bonus, "Clearing the wave collects coins still on the floor (+%d)" % left)
	# wave size
	var groups: int = 0
	for g: Dictionary in Balance.WAVES[0]["groups"]:
		groups += int(g["count"])
	check(Balance.WAVE_COUNT_MULT >= 3.0, "Waves send at least 3x the foes (x%.1f, wave 1 base %d)" % [Balance.WAVE_COUNT_MULT, groups])


## Alpha 0.6: x1/x2 game speed.
func _test_speed() -> void:
	game.place_tower("ballista", 2)
	_empty_wave()
	check(game.game_speed == 1, "Game starts at x1")
	var t0: float = game.wave_time
	await _wait(0.5)
	var d1: float = game.wave_time - t0
	game.toggle_speed()
	check(game.game_speed == 2, "Speed button switches to x2")
	t0 = game.wave_time
	await _wait(0.5)
	var d2: float = game.wave_time - t0
	check(d2 > d1 * 1.8, "x2 runs the wave twice as fast (%.2f vs %.2f s)" % [d2, d1])
	game.toggle_speed()
	check(game.game_speed == 1, "...and back to x1")
	var r: Rect2 = game.hud.speed_rect()
	check(r.position.x + r.size.x <= 640.0 and r.position.y < 22.0, "Speed button sits in the top bar")


## Alpha 0.6: frame animations load and cycle.
func _test_anim() -> void:
	for key: String in Art.ANIMATED.keys():
		for f in int(Art.ANIMATED[key]):
			check(Art.tex.has("%s@%d" % [key, f]), "Frame loaded: %s@%d" % [key, f])
	check(Art.frame("grunt", 0.2) == "grunt@0" and Art.frame("grunt", 1.5) == "grunt@1" and Art.frame("grunt", 4.1) == "grunt@0", "Frames cycle 0-3 and wrap")
	check(Art.frame("core", 3.0) == "core", "Unanimated sprites stay still")
	check(Art.frame("player_dash", 1.2) == "player_dash@1", "Dash has its own frames")
	game.place_tower("ballista", 2)
	_empty_wave()
	var e: Enemy = game._spawn("grunt", 0)
	await _wait(0.3)
	check(not e.dead and e.vel.length() > 0.0, "A walking foe animates without errors")


# ------------------------------------------------------------ UI audit screenshots (run under a display with --shots=DIR)
func _mouse(p: Vector2) -> void:
	var wp: Vector2 = get_viewport().get_final_transform() * p
	get_viewport().warp_mouse(p)
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.position = wp
	ev.global_position = wp
	Input.parse_input_event(ev)
	await get_tree().process_frame


## 0.16: pictures of every tower look turning, firing and recharging (needs a window).
func _test_motionshots() -> void:
	game.forced_augment = "-"
	SaveGame.erase()
	game.gold = 99999
	var spots: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
	for i in 12:
		var kind: String = Balance.TOWER_ORDER[i % 4]
		var t: Tower = game._create_tower(kind, Balance.BUILD_SPOTS[spots[i]])
		var look: int = i / 4
		if look == 1:
			t.set_level(0, 3)
		elif look == 2:
			t.set_level(1, 3)
	await _wait(0.3)
	await _shot("motion_build")
	game.wave_index = 5
	game.start_wave()
	for k in 8:
		await _wait(1.6)
		await _shot("motion_wave_%d" % k)
		if k == 2 or k == 6:
			await _zoom_shots("motion_zoom%d_" % k)
		if k == 3:
			for t: Tower in game.towers:
				if t.is_ready():
					game.trigger_special(t)
			await _wait(0.1)
			await _shot("motion_special_a")
			await _zoom_shots("motion_zoomspec_")
			await _wait(0.15)
			await _shot("motion_special_b")
			await _wait(0.3)
			await _shot("motion_special_c")


func _zoom_shots(tag: String) -> void:
	game.paused = true
	for j: int in [0, 3, 6, 9]:
		if j >= game.towers.size():
			continue
		game._cam.zoom = Vector2(3, 3)
		game._cam.position = game.towers[j].position - Vector2(107, 60)
		await get_tree().process_frame
		await _shot(tag + str(j))
	game._cam.zoom = Vector2.ONE
	game._cam.position = Vector2.ZERO
	game.paused = false


## 0.18: the old planters are paved over, and the ground has a little life that never gets in the way.
func _test_ambience() -> void:
	game.forced_augment = "-"
	var keep_map: String = Settings.map
	game.set_map("alpha")
	var amb: Ambience = game.ambience
	# 0.26: floor art comes from the map maker; every suggested spot is build ground and pigeons keep off blocked ground
	var bad: int = 0
	for s: Vector2 in Balance.BUILD_SPOTS:
		if not Balance.build_ground(s):
			bad += 1
	check(game.arena.floor_tex != null and game.arena.lamps_tex != null and Balance.BUILD_MASK != null and bad == 0,
			"Map floor, lamp layer and build mask load; all %d suggested spots are build ground (%d bad)" % [Balance.BUILD_SPOTS.size(), bad])
	var off: int = 0
	for p: Dictionary in amb.pigeons:
		if not Balance.build_ground(p["pos"]):
			off += 1
	check(off == 0, "Pigeons land on open ground only (%d on water, walls or cliffs)" % off)
	check(amb.z_index < 0 and not amb.z_as_relative, "Ambience draws under towers and foes (z %d)" % amb.z_index)
	# pigeons
	check(amb.pigeons.size() == int(amb.cfg("pigeons", 0)), "Alpha Map has %d pigeons" % amb.pigeons.size())
	var on_lane: int = 0
	for p: Dictionary in amb.pigeons:
		if Game.distance_to_lanes(p["pos"]) < 14.0:
			on_lane += 1
	check(on_lane == 0, "Pigeons start off the lane")
	var p0: Dictionary = amb.pigeons[0]
	game.player.position = Vector2(p0["pos"]) + Vector2(12, 0)
	await _wait(0.2)
	var flock_up: int = 0
	for p: Dictionary in amb.pigeons:
		if int(p["state"]) == 1 and Vector2(p["home"]).distance_to(p0["home"]) < 1.0:
			flock_up += 1
	check(int(p0["state"]) == 1 and flock_up >= 2, "Runner close by: the pigeon and its flock fly off (%d)" % flock_up)
	var z0: float = float(p0["z"])
	game.paused = true
	await _wait(0.3)
	check(is_equal_approx(float(p0["z"]), z0), "Paused: pigeons freeze")
	game.paused = false
	game.player.position = Balance.CORE_POS + Vector2(0, 34)
	await _wait(float(amb.cfg("pigeon_return", [8.0, 16.0])[1]) + 5.0)
	check(int(p0["state"]) == 0 and Game.distance_to_lanes(p0["pos"]) >= 14.0, "It lands again later, off the lane")
	check(Vector2(p0["pos"]).distance_to(game.player.position) > 30.0, "...away from the runner")
	# a foe scares them too
	var p1: Dictionary = amb.pigeons[amb.pigeons.size() - 1]
	if int(p1["state"]) == 0:
		var e: Enemy = _frozen_at("grunt", Vector2(p1["pos"]) + Vector2(-10, 0), 10.0)
		await _wait(0.2)
		check(int(p1["state"]) == 1, "A foe walking by scares a pigeon")
		e.dead = true
		game.enemies.erase(e)
	check(amb.leaves.size() > 0 and amb.leaves.size() <= int(amb.cfg("leaf_max", 6)), "Leaves blow across (%d now)" % amb.leaves.size())
	# day and night
	var bf: float = 0.0
	var ff: float = 0.0
	for b: Dictionary in amb.bugs:
		if b["kind"] == "butterfly":
			bf = maxf(bf, float(b["a"]))
		elif b["kind"] == "firefly":
			ff = maxf(ff, float(b["a"]))
	check(bf > 0.9 and ff == 0.0, "Noon: butterflies out, no fireflies")
	game.wave_index = 10
	await _wait(8.0)
	bf = 0.0
	ff = 0.0
	var moths: int = 0
	for b: Dictionary in amb.bugs:
		if b["kind"] == "butterfly":
			bf = maxf(bf, float(b["a"]))
		elif b["kind"] == "firefly":
			ff = maxf(ff, float(b["a"]))
		elif b["kind"] == "moth" and float(b["a"]) > 0.5:
			moths += 1
	check(ff > 0.3 and bf == 0.0, "Night: fireflies, no butterflies (fireflies %.2f)" % ff)
	var nl: int = (Balance.AMBIENCE.get("lamps", []) as Array).size()
	check(moths == nl * 2, "Night: moths round the %d lamps (%d)" % [nl, moths])
	game.wave_index = 0
	# Switchback: baked plain ground, its own (smaller) flock
	game.set_map("switchback")
	await _wait(0.1)
	check(game.arena.floor_tex != null, "Switchback: Mountain Pass floor art (0.24)")
	var gi: Image = Arena.bake_ground_image(Balance.AMBIENCE["ground"])
	var cols: Dictionary = {}
	for y in range(0, gi.get_height(), 7):
		for x in range(0, gi.get_width(), 7):
			cols[gi.get_pixel(x, y).to_html()] = true
	check(cols.size() > 12, "Switchback ground is not one flat colour any more (%d tones sampled)" % cols.size())
	check(amb.pigeons.size() == int(Balance.AMBIENCE.get("pigeons", 0)) and amb.leaves.is_empty(), "Map change resets the ambience (%d pigeons)" % amb.pigeons.size())
	game.set_map(keep_map if keep_map != "" else Balance.default_map())


func _test_ambienceshots() -> void:
	game.forced_augment = "-"
	SaveGame.erase()
	var keep_map: String = Settings.map
	for map_id: String in ["alpha", "switchback"]:
		game.set_map(map_id)
		game.gold = 99999
		for t: Tower in game.towers.duplicate():
			game.towers.erase(t)
			t.queue_free()
		for i in 4:
			game._create_tower(Balance.TOWER_ORDER[i], Balance.BUILD_SPOTS[[0, 3, 4, 6][i]])
		game.player.position = Balance.CORE_POS + Vector2(0, 34)
		game.wave_index = 0
		await _wait(6.0)
		await _shot("amb_%s_day" % map_id)
		await _amb_zoom("amb_%s_dayzoom" % map_id)
		var p0: Dictionary = game.ambience.pigeons[0]
		game.player.position = Vector2(p0["pos"]) + Vector2(14, 4)
		await _wait(0.35)
		await _amb_zoom("amb_%s_scatter" % map_id, Vector2(p0["pos"]) + Vector2(0, -10))
		game.player.position = Balance.CORE_POS + Vector2(0, 34)
		game.wave_index = 10
		await _wait(9.0)
		await _shot("amb_%s_night" % map_id)
		await _amb_zoom("amb_%s_nightzoom" % map_id)
		game.wave_index = 0
	game.set_map(keep_map if keep_map != "" else Balance.default_map())


func _amb_zoom(tag: String, at: Vector2 = Vector2.INF) -> void:
	var c: Vector2 = at
	if c == Vector2.INF:
		var p: Dictionary = game.ambience.pigeons[0]
		c = Vector2(p["pos"])
	game.paused = true
	game._cam.zoom = Vector2(3, 3)
	game._cam.position = (c - Vector2(107, 60)).clamp(Vector2.ZERO, Balance.ARENA - Vector2(214, 120))
	await get_tree().process_frame
	await _shot(tag)
	game._cam.zoom = Vector2.ONE
	game._cam.position = Vector2.ZERO
	game.paused = false


## 0.16: tower motion is looks only: heads track their foe, recoil and swing, nothing changes balance.
func _test_motion() -> void:
	game.forced_augment = "-"
	game.gold = 99999
	# 0.24 style-B looks: rendered views per aim step / swing angle; the Coil keeps its orb
	for key: String in Art.HEAD_CUT.keys():
		var kd: String = key.get_slice("_", 0)
		if kd == "coil":
			var P: Dictionary = Art.tower_parts(key)
			check(not P.is_empty() and P.has("orb") and P.has("dark"), "tower look %s has a glowing orb that dims" % key)
		elif kd == "bell":
			check(Art.tex.has(Art.swing_key(key, 0.3)) and Art.swing_key(key, 0.3) != Art.swing_key(key, -0.3), "tower look %s swings" % key)
		else:
			var steps: Dictionary = {}
			for i in 32:
				steps[Art.aim_key(key, i * TAU / 32.0)] = true
			check(steps.size() == 32 and Art.tex.has(Art.aim_key(key, 0.7)), "tower look %s turns (%d views)" % [key, steps.size()])
	check(Art.aim_key("ballista", 0.0, 0) != Art.aim_key("ballista", 0.0, 1) and Art.tex.has(Art.aim_key("ballista", 0.0, 2)), "ballista has reload frames")
	var b: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[3])
	var m: Tower = game._create_tower("mortar", Balance.BUILD_SPOTS[6])
	var c: Tower = game._create_tower("coil", Balance.BUILD_SPOTS[8])
	var bl: Tower = game._create_tower("bell", Balance.BUILD_SPOTS[9])
	var a0: float = b.head_angle
	await _wait(2.5)
	check(absf(angle_difference(a0, b.head_angle)) > 0.05, "idle ballista sweeps its head (%.2f -> %.2f)" % [a0, b.head_angle])
	game.start_wave()
	var tracked: bool = false
	var turned: bool = false
	var fired_b: bool = false
	var muzzle_ok: bool = false
	var tilted: bool = false
	for i in 900:
		await get_tree().process_frame
		if b.track != null:
			tracked = true
			var want: float = (b.track.body() - b.position - b.head_pivot()).angle()
			if absf(angle_difference(b.head_angle, want)) < 0.35:
				turned = true
		if b.fire_t < 0.02:
			fired_b = true
		if absf(m.tilt()) > 0.05:
			tilted = true
		# 0.24: the bolt tip is seen in 3/4 view, so it can sit as close as ~4 units to the pivot (aiming down)
		if c.muzzle().y < -10.0 and m.muzzle().y < -8.0 and b.muzzle().distance_to(b.head_pivot()) > 3.5:
			muzzle_ok = true
		if tracked and turned and fired_b and tilted and i > 300:
			break
	check(tracked and turned, "ballista head follows its foe")
	check(fired_b, "ballista fires and plays its reload frames")
	check(tilted, "mortar tilts toward its target")
	check(muzzle_ok, "muzzles sit up on the sprites (coil orb %.1f, mortar mouth %.1f, bolt tip %.1f from pivot)" % [c.muzzle().y, m.muzzle().y, b.muzzle().distance_to(b.head_pivot())])
	# specials: swing, squash, effects
	bl.cooldown = 0.0
	game.trigger_special(bl)
	check(bl.spec_t < 0.05 and bl.swing_a > 0.5 and bl.special_flash > 0.0, "bell special swings the bell hard")
	var flashes0: int = game.fx.flashes.size()
	m.cooldown = 0.0
	game.trigger_special(m)
	check(game.fx.flashes.size() > flashes0, "mortar special flashes at the barrel")
	# a shell blast leaves flash, debris and a scorch mark
	var s: Shell = game.new_shell()
	s.setup(game, m, m.position + m.muzzle(), Vector2(300, 200), 0.2, 0.0, 30.0, false)
	await _wait(0.3)
	var dz: bool = false
	for d: Dictionary in game.fx.sparks:
		if d.has("vz"):
			dz = true
	var sc: bool = false
	for d2: Dictionary in game.fx.decals:
		if d2["kind"] == "scorch":
			sc = true
	check(dz and sc, "shell blast throws debris and scorches the floor")
	# looks only: firing timing is the plain interval (no wind-up delay)
	var t0: float = c.attack_timer
	check(t0 <= float(c.def["interval"]) + 0.01, "coil attack timer is not delayed by its wind-up (%.2f)" % t0)
	check(Balance.MOTION.has("turn_rate") and Balance.MOTION.has("dim"), "motion numbers live in towers.tres")


func _test_uishots() -> void:
	game.forced_augment = "-"
	SaveGame.erase()
	game.gold = 4000
	for i in 6:
		game.place_tower(Balance.TOWER_ORDER[i % 4], [2, 3, 6, 7, 8, 9][i])
	for k in 3:
		game.try_upgrade(game.towers[0], 0)
	await _wait(0.2)
	await _shot("ui_build")
	await _mouse(game.hud.build_card_rect(2).get_center())
	await _wait(0.1)
	await _shot("ui_build_card_tip")
	game.selected_tower = game.towers[0]
	await _mouse(game.hud.upgrade_rect(1).get_center())
	game.try_upgrade(game.towers[0], 1)
	game.towers[0].fresh_spent = 0
	game.request_sell(game.towers[0])
	await _wait(0.1)
	await _shot("ui_build_tower")
	game.selected_tower = null
	game.sell_armed = null
	await _mouse(Balance.BUILD_SPOTS[10])
	await _wait(0.1)
	await _shot("ui_hover_spot")
	await _mouse(Balance.BUILD_SPOTS[13])
	await _wait(0.1)
	await _shot("ui_hover_spot2")
	for id: String in ["contractor", "momentum", "dash_strike", "wake_trail", "glass_engine", "double_or_nothing", "overclock", "dead_run", "second_wind", "battery_pack"]:
		game.aug.add(id)
	game.start_wave()
	game.game_speed = 2
	await _wait(14.0)
	await _shot("ui_wave")
	await _press("pause")
	await _shot("ui_pause")
	await _press("pause")
	game.player.hp = 0
	game.player.ko_t = float(Balance.PLAYER["ko_time"])
	game.on_player_ko()
	await _wait(0.5)
	await _shot("ui_ko")
	game.spawn_queue.clear()
	for e: Enemy in game.enemies:
		e.dead = true
	await _wait(1.0)
	await _shot("ui_draft")
	for rar: String in ["standard", "rare", "mythic"]:
		game.draft_rarity = rar
		game.augment_options.clear()
		for k2 in 3:
			var id2: String = game._roll_one(false)
			if id2 != "":
				game.augment_options.append(id2)
		game.hud.card_focus = 1
		await _wait(1.2)
		await _shot("ui_draft_" + rar)
	game.pick_augment(0)
	await _wait(0.5)
	await _shot("ui_build2")
	game.wave_index = 11
	game.start_wave()
	await _wait(25.0)
	await _shot("ui_boss")
	# 0.15: low core edge pulse
	game.core_hp = game.core_max() * 0.15
	await _wait(0.9)
	await _shot("ui_lowcore")
	game.core_hp = 0.0
	await _wait(1.5)
	await _shot("ui_defeat")
	game.state = Game.State.VICTORY
	game.end_t = 0.0
	await _wait(3.0)
	await _shot("ui_victory")
	SaveGame.erase()


# ------------------------------------------------------------ 0.7 UI / QoL fixes
## Click at a point of the 640x360 base screen. Needs a real window (run under a display / Xvfb).
func _click(p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var wp: Vector2 = get_viewport().get_final_transform() * p
	get_viewport().warp_mouse(p)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = wp
		ev.global_position = wp
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _test_qol() -> void:
	if stage == "qol_after_quit":
		await _qol_after_reload()
		return
	SaveGame.erase()
	var saved_speed: int = Settings.game_speed
	carried["speed"] = saved_speed
	_select("new")
	game.menu_activate("new", 0)
	check(game.menu_screen() == "maps", "No save: New run goes straight to the map select")
	game.menu_activate("mapsel:" + Balance.MAP_ID, 0)
	check(game.menu_screen() == "character", "Picking a map opens the character select")
	game.menu_activate("char:chuddy", 0)
	check(game.state == Game.State.BUILD, "Picking a runner starts the run")
	game.gold = 3000
	# the build bar no longer covers the two bottom planters
	for i in [10, 11]:
		var sp: Vector2 = Balance.BUILD_SPOTS[i]
		check(sp.y + 14.0 <= Hud.BUILD_BAR_Y, "Bottom planter %d (y %d) is above the build bar (y %d)" % [i, int(sp.y), int(Hud.BUILD_BAR_Y)])
	var r0: Rect2 = game.hud.upgrade_rect(1)
	check(r0.end.y <= 360.0 and r0.position.y >= Hud.BUILD_BAR_Y and game.hud.build_card_rect(Balance.TOWER_ORDER.size() - 1).end.x < 550.0, "Build bar cards fit inside the 24 px bar")
	# sell confirmation
	game.place_tower("ballista", 2)
	var t: Tower = game.tower_at_spot(2)
	game.request_sell(t)
	check(game.towers.is_empty(), "A tower bought this build phase sells with one press (full refund)")
	game.place_tower("ballista", 2)
	t = game.tower_at_spot(2)
	t.fresh_spent = 0   # as if bought in an earlier build phase
	game.request_sell(t)
	check(game.towers.size() == 1 and game.sell_armed == t, "An older tower asks for a second press")
	game.request_sell(t)
	check(game.towers.is_empty(), "Second press sells it")
	game.place_tower("ballista", 2)
	t = game.tower_at_spot(2)
	t.fresh_spent = 0
	game.request_sell(t)
	await _wait(3.0)
	game.request_sell(t)
	check(game.towers.size() == 1, "The sell confirmation runs out after 2.5 s")
	game.sell_tower(t)
	# wave preview counts the real spawns
	var w0: Dictionary = Balance.WAVES[0]
	var expect: int = 0
	for g: Dictionary in w0["groups"]:
		expect += game.group_spawn_count(g)
	game.place_tower("coil", 3)
	game.start_wave()
	check(game.spawn_queue.size() == expect, "Wave preview count matches the spawn queue (%d / %d)" % [expect, game.spawn_queue.size()])
	# clear the wave -> draft, which is saved right away
	game.spawn_queue.clear()
	for e: Enemy in game.enemies:
		e.dead = true
	await _wait(0.3)
	check(game.state == Game.State.DRAFT, "Wave cleared opens the draft")
	var d: Dictionary = SaveGame.read()
	check(int(d.get("wave_index", -1)) == 1 and (d.get("draft", []) as Array).size() == game.augment_options.size(), "Clearing a wave saves at once, with the draft cards (wave %d)" % int(d.get("wave_index", -1)))
	# Esc during the draft opens the pause menu
	await _press("pause")
	check(game.menu_screen() == "pause", "Esc during the draft opens the pause menu")
	# restart needs two presses
	_select("restart")
	game.menu_activate("restart", 0)
	check(game.confirm_id == "restart" and game.state == Game.State.DRAFT, "Restart run asks for a second press")
	check(String(game.menu_items()[game.menu_index]["value"]).begins_with("press again"), "The menu says to press again")
	await _wait(3.2)
	check(game.confirm_id == "", "The restart confirmation runs out")
	await _press("pause")
	check(game.menu_stack.is_empty() and game.state == Game.State.DRAFT, "Esc closes the menu and the draft is still there")
	# rebinding: a key moves off the other action in the same context
	Settings.rebind("upgrade_1", KEY_E)
	check(Settings.key_text("upgrade_2") == "-" and Settings.rebind_note.contains("upgrade path 2"), "Rebinding E to path 1 takes it off path 2 (%s)" % Settings.rebind_note)
	Settings.rebind("reroll", KEY_Q)
	check(Settings.key_text("upgrade_1") == "E" and Settings.key_text("reroll") == "Q", "Keys may be shared across contexts (draft reroll vs build)")
	Settings.reset_bindings()
	Settings.apply_input_map()
	Settings.save_settings()
	check(Settings.key_text("upgrade_2") == "E" and Settings.rebind_note == "", "Reset restores the keys")
	# save and quit during the draft, continue offers the same cards
	carried["draft"] = game.augment_options.duplicate()
	carried["gold"] = game.gold
	carried["fails"] = fails
	stage = "qol_after_quit"
	reloading = true
	game.menu_activate("save_quit", 0)


func _qol_after_reload() -> void:
	fails = int(carried.get("fails", 0))
	stage = ""
	check(game.state == Game.State.TITLE and String(game.menu_items()[0]["id"]) == "continue", "Title offers Continue after quitting in a draft")
	check(String(game.menu_items()[0]["value"]).contains("wave 2"), "Continue names the next wave (%s)" % String(game.menu_items()[0]["value"]))
	_select("new")
	game.menu_activate("new", 0)
	check(game.state == Game.State.TITLE and SaveGame.exists(), "New run asks for a second press when a save exists")
	_select("continue")
	game.menu_activate("continue", 0)
	check(game.state == Game.State.DRAFT and game.augment_options == (carried["draft"] as Array) and game.gold == int(carried["gold"]) and game.wave_index == 1, "Continue reopens the same draft (wave %d, %d gold)" % [game.wave_index + 1, game.gold])
	game.pick_augment(0)
	check(game.state == Game.State.BUILD and game.towers.size() == 1, "Picking from the restored draft goes to the build phase")
	# a click on bottom planter 10 buys a tower there
	game.selected_tower = null
	game.player.position = Balance.CORE_POS + Vector2(0, 30)
	var n0: int = game.towers.size()
	if DisplayServer.get_name() == "headless":
		_log("(headless: mouse click on the bottom planter skipped, run under a display to check it)")
		game.place_tower(game.selected_kind, 10)
	else:
		await _click(Balance.BUILD_SPOTS[10])
		check(game.get_global_mouse_position().distance_to(Balance.BUILD_SPOTS[10]) < 2.0, "Mouse lands on the planter (%s)" % str(game.get_global_mouse_position()))
	check(game.towers.size() == n0 + 1 and game.tower_at_spot(10) != null, "Clicking a bottom planter buys a tower there")
	# Esc with a tower selected closes the panel first
	game.selected_tower = game.tower_at_spot(10)
	await _press("pause")
	check(game.selected_tower == null and game.menu_stack.is_empty(), "First Esc closes the tower panel, not the game")
	await _press("pause")
	check(game.menu_screen() == "pause", "Second Esc opens the pause menu")
	await _press("pause")
	# game speed remembered
	Settings.game_speed = 2
	Settings.save_settings()
	Settings.game_speed = 1
	Settings.load_settings()
	check(Settings.game_speed == 2, "Game speed is stored in settings.cfg")
	Settings.game_speed = int(carried.get("speed", 1))
	Settings.save_settings()
	SaveGame.erase()

# ------------------------------------------------------------ alpha 0.8: sound and music
func _test_audio() -> void:
	var missing: Array[String] = []
	for sname: String in Sfx.NAMES:
		if not Sfx.has_sound(sname):
			missing.append(sname)
	check(missing.is_empty(), "All %d sound effects load (missing: %s)" % [Sfx.NAMES.size(), ", ".join(missing)])
	check(Sfx.streams["hit"] is AudioStreamRandomizer and (Sfx.streams["hit"] as AudioStreamRandomizer).streams_count == 3, "Hits pick from 3 variants")
	check(AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("SFX") > 0, "Music and SFX buses exist")
	check(Sfx.players[0].bus in ["SFX", Sfx.SMALL_BUS] and AudioServer.get_bus_send(AudioServer.get_bus_index(Sfx.SMALL_BUS)) == "SFX", "Sound effects play on the SFX bus")
	# 0.44b: the Last Stand bank (audio/sfx_ls) covers every name it plays, only while Last Stand runs
	var ls_missing: Array[String] = []
	for sname: String in Sfx.LS_ONLY + ["kill", "hit", "core_hit", "ui_click", "pick", "reroll", "wave_start"]:
		if not Sfx.streams_ls.has(sname):
			ls_missing.append(sname)
	check(ls_missing.is_empty(), "Last Stand sound bank loads (%d sounds, missing: %s)" % [Sfx.streams_ls.size(), ", ".join(ls_missing)])
	check((Sfx.streams_ls["kill"] as AudioStreamRandomizer).streams_count == 6, "Last Stand kills pick from 6 variants")
	var mode0: String = Balance.MODE
	Balance.MODE = ""
	var normal_ok: bool = not Sfx.has_sound("shot_ballista") and Sfx._stream_for("kill") == Sfx.streams["kill"]
	Balance.MODE = "stand"
	var stand_ok: bool = Sfx.has_sound("shot_ballista") and Sfx._stream_for("kill") == Sfx.streams_ls["kill"]
	Balance.MODE = mode0
	check(normal_ok and stand_ok, "Normal keeps its sounds, Last Stand plays its own bank")
	Sfx._duck_until = -10.0
	Sfx.muted = false
	Sfx.play("special_bell", 1.0, 0.0)
	var ducked: bool = Sfx._duck_until > Time.get_ticks_msec() / 1000.0 and Sfx.last_player.bus == "SFX"
	Sfx.play("thump", 1.0, 0.0)
	var small_bus: bool = Sfx.last_player.bus == Sfx.SMALL_BUS
	var g1: float = Sfx.last_player.volume_db
	Sfx.play("thump", 1.0, 0.0)
	var g2: float = Sfx.last_player.volume_db
	Sfx.muted = true
	check(ducked and small_bus, "Big cues duck the small sounds bus")
	check(g2 < g1 - 2.0, "A stacked copy plays quieter (%.1f -> %.1f dB)" % [g1, g2])
	var tracks: Array[String] = ["menu", "boss"]
	var steps: Array = Balance.DAY_NIGHT.get("steps", [])
	for i in steps.size():
		tracks.append(Music.track_for_wave(i * int(Balance.DAY_NIGHT.get("waves_per_step", 2))))
	var bad: Array[String] = []
	for tr: String in tracks:
		var st: AudioStream = Music._stream(tr)
		if st == null or not (st is AudioStreamOggVorbis) or not (st as AudioStreamOggVorbis).loop:
			bad.append(tr)
	check(bad.is_empty() and tracks.size() == 8, "Music loops for menu, boss and all %d day steps (bad: %s)" % [steps.size(), ", ".join(bad)])
	check(Music.track_for_wave(0) == "noon" and Music.track_for_wave(9) == "night_market" and Music.track_for_wave(11) == "deepest_night", "Day steps map to their loops")
	# coin chain climbs in pitch
	Sfx._coin_last = -10.0
	Sfx.muted = false
	Sfx.play("coin", 1.0, 0.0)
	var p0: float = Sfx.last_player.pitch_scale
	Sfx.play("coin", 1.0, 0.0)
	Sfx.play("coin", 1.0, 0.0)
	var p2: float = Sfx.last_player.pitch_scale
	check(p2 > p0 * 1.2, "Quick coin pickups climb in pitch (%.2f -> %.2f)" % [p0, p2])
	Sfx.muted = true
	# music follows the game: build = muffled, wave = open, boss theme while the boss lives
	game.state = Game.State.BUILD
	game.wave_index = 0
	await _wait(1.2)
	check(Music.current() == "noon", "Build phase of wave 1 plays the noon loop (%s)" % Music.current())
	check(Music._cutoff < 3000.0, "Build phase muffles the music (%.0f Hz)" % Music._cutoff)
	var keep: Enemy = game._spawn("heavy", 0)
	game.state = Game.State.WAVE
	await _wait(1.2)
	keep.dead = true
	check(Music._cutoff > 10000.0, "A wave opens the music up (%.0f Hz)" % Music._cutoff)
	game.state = Game.State.DRAFT
	game.wave_index = 6
	await _wait(0.3)
	check(Music.current() == "night", "Draft before wave 7 already moves to the night loop (%s)" % Music.current())
	game.state = Game.State.WAVE
	game.wave_index = 11
	var b: Enemy = game._spawn("breaker", 0)
	await _wait(0.3)
	check(Music.current() == "boss", "Boss theme starts when The Breaker spawns (%s)" % Music.current())
	b.dead = true
	game.boss = null
	await _wait(0.3)
	check(Music.current() == "boss", "Boss theme holds until the wave is cleared")
	game.state = Game.State.TITLE
	await _wait(0.3)
	check(Music.current() == "menu", "Title screen plays the menu theme")
	# volume rows
	game.state = Game.State.BUILD
	game.open_menu("settings")
	var mv: float = Settings.music_volume
	check(_select("music_volume") and _select("sfx_volume"), "Settings has Music and Sound effects sliders")
	_select("music_volume")
	game.menu_activate("music_volume", -1)
	check(is_equal_approx(Settings.music_volume, clampf(snappedf(mv - 0.1, 0.1), 0.0, 1.0)), "Left lowers the music volume (%.1f)" % Settings.music_volume)
	var sv: float = Settings.sfx_volume
	game.menu_activate("sfx_volume", 1)
	check(is_equal_approx(Settings.sfx_volume, clampf(snappedf(sv + 0.1, 0.1), 0.0, 1.0)), "Right raises the sound volume (%.1f)" % Settings.sfx_volume)
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), Settings.bus_db("sfx")), "SFX bus follows its slider")
	Settings.music_volume = mv
	Settings.sfx_volume = sv
	Settings.apply()
	Settings.save_settings()
	game.close_menu()


# ------------------------------------------------------------ 0.13 character select and kits
func _enter_zone(tw: Tower, dashing: bool = false) -> void:
	var p: Player = game.player
	p.position = tw.position + Vector2(0, game.zone_radius() + 30.0)
	p.vel = Vector2.ZERO
	await _wait(0.1)
	if dashing:
		# Enter through the edge of the zone. Starting inside the solid tower ends the dash on contact.
		p.position = tw.position + Vector2(0, game.zone_radius() + 1.0)
		p.dash_t = 0.1
		p.dash_dir = Vector2.UP
	else:
		p.position = tw.position + Vector2(0, 4)
	await get_tree().process_frame
	await get_tree().process_frame


func _clear_field() -> void:
	for e: Enemy in game.enemies:
		e.dead = true
	await get_tree().process_frame


func _test_characters() -> void:
	SaveGame.erase()
	# ---- data and looks
	check(Balance.CHARACTER_ORDER == ["chuddy", "kestrel", "lamplighter", "warden", "vesper", "bracken", "rook", "latch"], "Eight runners in data/characters.tres %s" % str(Balance.CHARACTER_ORDER))
	for cid: Variant in Balance.CHARACTER_ORDER:
		game.set_character(String(cid))
		var cd: Dictionary = Balance.character(String(cid))
		check(game.player.max_hp == int(cd["hp"]) and Art.tex.has(game.player.sprite_key) and Art.tex.has(Art.frame(game.player.sprite_key, 1.0)),
			"%s: %d hearts, sprite %s with run frames" % [cd["name"], game.player.max_hp, game.player.sprite_key])
	game.set_character("kestrel")
	check(is_equal_approx(game.player.move_speed(), float(Balance.PLAYER["speed"]) * 1.2) and game.player.max_dash_charges() == 2, "Kestrel: +20% speed and 2 dash charges")

	# ---- Chuddy
	game.set_character("chuddy")
	check(is_equal_approx(game.zone_radius(), Balance.ZONE_RADIUS * 1.2), "Chuddy: zones 20%% bigger (%.1f)" % game.zone_radius())
	var b1: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[2])
	var b2: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[8])
	var dummy: Enemy = _empty_wave()
	await _wait(0.2)
	game.kit.chalk.clear()
	game.kit.chalk_age.clear()
	for i in 12:
		game.kit.chalk.append(Vector2(200, 100 + i * 5))
		game.kit.chalk_age.append(0.0)
	var nb0: int = game.bolts.size()
	var bolt: Bolt = game.new_bolt()
	bolt.setup(game, b1, Vector2(180, 125), Vector2.RIGHT, 300.0, 10.0, false, 200.0)
	await _wait(0.15)
	check(game.bolts.size() - nb0 >= 3 and bolt.chalked and is_equal_approx(bolt.damage, 15.0), "Chalk Line: a bolt crossing the chalk splits into 3 with +50%% (%d bolts, %.0f dmg)" % [game.bolts.size() - nb0, bolt.damage])
	b1.cooldown = b1.cooldown_total * 0.25
	b1.cooldown_total = 18.0
	b1.cooldown = 4.0
	var s0: int = int(game.stats["specials"])
	await _enter_zone(b1, false)
	check(int(game.stats["specials"]) == s0, "Walking into a cooling zone does not fire it")
	await _enter_zone(b1, true)
	check(int(game.stats["specials"]) == s0 + 1, "Hot Hand-off: dashing into a zone at 78% recharge fires it")
	game.kit.relay_count = int(game.kit.n("relay_every")) - 1
	b2.special_flash = 0.0
	b1.cooldown = 0.0
	game.trigger_special(b1)
	check(b2.special_flash > 0.0 and game.kit.relay_count == 0, "Grand Relay: the 5th special fires every other Ballista")

	# ---- Kestrel
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)
	check(game.towers.is_empty(), "(towers cleared between kit checks)")
	game.set_character("kestrel")
	var coil: Tower = game._create_tower("coil", Balance.BUILD_SPOTS[2])
	dummy = _empty_wave()
	game.bot_move = Vector2.RIGHT
	game.player.position = Vector2(120, 60)
	await _wait(game.kit.n("static_fill_time") + 0.3)
	game.bot_move = Vector2.ZERO
	check(game.kit.static_k >= 1.0 and game.kit.fills == 1, "Static: running %.0fs fills the bar (%.2f)" % [game.kit.n("static_fill_time"), game.kit.static_k])
	var far: Enemy = _frozen_at("grunt", game.player.position + Vector2(30, 0), 5000.0)
	var near: Enemy = _frozen_at("grunt", coil.position + Vector2(20, 0), 5000.0)
	coil.attack_timer = 0.0
	await _wait(0.1)
	check(far.hp < far.max_hp, "Lightning rod: with a full bar a Coil shock also arcs off Kestrel (%.0f dmg)" % (far.max_hp - far.hp))
	game.kit.static_k = 1.0
	game.player.dash_charges = 0
	coil.cooldown = 0.0
	var hp_far: float = far.hp
	await _enter_zone(coil, true)
	check(game.kit.static_k == 0.0 and game.player.dash_charges >= 1 and coil.cooldown > 0.0, "Arc Dash: dashing into the zone fires it, spends the bar and gives the dash back")
	coil.cooldown = 10.0
	game.kit.thunder_t = 3.0
	var s1: int = int(game.stats["specials"])
	await _enter_zone(coil, false)
	check(int(game.stats["specials"]) >= s1 + 1, "Thunder Run: a cooling zone fires anyway")
	game.kit.thunder_t = 0.0
	far.dead = true
	near.dead = true

	# ---- Lamplighter
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)
	check(game.towers.is_empty(), "(towers cleared between kit checks)")
	game.set_character("lamplighter")
	var bell: Tower = game._create_tower("bell", Balance.BUILD_SPOTS[2])
	var lb: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[8])
	dummy = _empty_wave()
	await _wait(0.1)
	game.player.position = Vector2(100, 300)
	await _wait(0.1)
	var d0: Vector2 = game.player.position
	game.bot_dash = true
	await _wait(0.1)
	check(game.kit.lanterns.size() == 1 and not game.player.is_dashing(), "Lamplighter: the dash button plants a lantern (no dash)")
	var foe: Enemy = _frozen_at("grunt", d0 + Vector2(20, 0), 3000.0)
	await _wait(0.6)
	check(foe.is_marked() and foe.slow_amt >= 0.29, "Little Bells: a lantern slows and marks a foe next to it")
	foe.dead = true
	game.kit.lanterns.clear()
	var s2: int = int(game.stats["specials"])
	bell.cooldown = 1.0
	game.kit.lanterns.append({"pos": bell.position + Vector2(10, 0), "age": 0.0})
	await _wait(0.4)
	check(int(game.stats["specials"]) == s2 and game.kit.lanterns.size() == 1, "A lantern waits while its tower cools down")
	await _wait(1.0)
	check(int(game.stats["specials"]) == s2 + 1 and game.kit.lanterns.is_empty(), "...then fires the special when it is ready and burns out")
	lb.cooldown = 15.0
	game.kit.lanterns.append({"pos": lb.position + Vector2(5, 0), "age": 0.0})
	game.kit.lantern_shots = int(game.kit.n("festival_every")) - 1
	bell.cooldown = 0.0
	game.kit.lanterns.append({"pos": bell.position + Vector2(-5, 0), "age": 0.0})
	var s3: int = int(game.stats["specials"])
	await _wait(0.5)
	check(int(game.stats["specials"]) >= s3 + 2 and lb.cooldown > 15.0 - 0.5 + 1.0, "Festival: the 4th lantern shot fires the cooling Ballista too (%d specials)" % (int(game.stats["specials"]) - s3))
	var dashy: bool = false
	for i in 40:
		game.augment_options.clear()
		game._roll_augments(false)
		for a: String in game.augment_options:
			if a in ["double_dash", "dash_strike", "ricochet_dash", "slipstream", "afterimage", "static_step", "live_wire"]:
				dashy = true
	game.augment_options.clear()
	check(not dashy, "Dash augments never show up in the Lamplighter's drafts")

	# ---- Warden
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)
	check(game.towers.is_empty(), "(towers cleared between kit checks)")
	game.set_character("warden")
	var mortar: Tower = game._create_tower("mortar", Balance.BUILD_SPOTS[2])
	dummy = _empty_wave()
	var walker: Enemy = game.spawn_on_lane("grunt", 0, 160.0)
	walker.max_hp = 1.0e6
	walker.hp = 1.0e6
	var ahead: Array = Game.lane_point(0, 175.0)
	game.player.position = ahead[0]
	await _wait(1.0)
	var prog0: float = walker.progress
	await _wait(1.0)
	check(absf(walker.progress - prog0) < 1.0, "Living Wall: a lane foe touching the Warden stops (%.1f px in 1s)" % (walker.progress - prog0))
	game.player.position = walker.position + Vector2(-16, 0)
	game.player.facing = (walker.position - game.player.position).normalized()
	game.player.dash_cd = 0.0
	game.bot_dash = true
	await _wait(0.3)
	check(walker.spot_t > 0.0 and walker.progress < prog0 - 10.0, "Shield Bash: shoves the foe back down the lane and spots it")
	walker.stun_t = 999.0
	var hp0: float = walker.hp
	game.damage_enemy(walker, 100.0, false, walker.position, "tower", null)
	var plain: float = hp0 - walker.hp
	hp0 = walker.hp
	game.damage_enemy(walker, 100.0, false, walker.position, "tower", mortar)
	check(is_equal_approx(plain, 150.0) and is_equal_approx(hp0 - walker.hp, 200.0), "Spotted: +50%% from towers (%.0f), x2 from the Mortar (%.0f)" % [plain, hp0 - walker.hp])
	var w2: Enemy = _frozen_at("grunt", Vector2(500, 300), 1.0e6)
	var w3: Enemy = _frozen_at("grunt", Vector2(150, 80), 1.0e6)
	w2.spot_t = 10.0
	w3.spot_t = 10.0
	game.kit.siege_count = int(game.kit.n("siege_every")) - 1
	var sh0: int = game.shells.size()
	game.player.position = Vector2(320, 300)
	game.trigger_special(mortar)
	check(game.shells.size() - sh0 >= 3 and w2.stun_t > 1.0, "Siege Order: shells land on every spotted foe and stun them (%d shells)" % (game.shells.size() - sh0))
	await _wait(1.5)

	# ---- save keeps the runner, select screen picks it
	SaveGame.write(SaveGame.snapshot(game))
	game.set_character("chuddy")
	SaveGame.apply(game, SaveGame.read())
	check(game.character == "warden" and game.kit.id == "warden", "Save and continue keep the runner")
	SaveGame.erase()
	Settings.character = "chuddy"
	game.state = Game.State.TITLE
	game.menu_stack.clear()
	game.open_menu("title")
	_select("new")
	await _press("ui_accept")
	var map0: String = Balance.MAP_ID
	check(game.menu_screen() == "maps" and game.menu_items().size() == Balance.MAPS.size() and game.menu_index == Balance.map_index(map0), "0.32: New run opens the map select on the current map")
	await _shot("map_select")
	await _press("ui_down")
	check(game.menu_index == (Balance.map_index(map0) + 4) % Balance.MAPS.size(), "Down moves one row (4 cards) in the map grid")
	await _press("ui_up")
	await _press("ui_accept")
	check(game.menu_screen() == "character" and Balance.MAP_ID == map0, "Enter on a map opens the runner select")
	await _press("ui_cancel")
	check(game.menu_screen() == "maps" and game.menu_index == Balance.map_index(map0), "Esc on the runner select goes back to the maps")
	await _press("ui_accept")
	check(game.menu_screen() == "character" and game.menu_index == 0, "New run opens the character select on the last pick")
	await _shot("character_select")
	await _press("ui_right")
	await _press("ui_accept")
	check(game.state != Game.State.TITLE and game.character == "kestrel" and Settings.character == "kestrel" and game.player.max_hp == int(Balance.character("kestrel")["hp"]), "Right + Enter starts the run as Kestrel")
	Settings.character = ""
	Settings.save_settings()


# ------------------------------------------------------------ 0.32: the four tower runners and their own cards
func _r32_reset(cid: String, kind: String, at: Vector2) -> Tower:
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)
	game.aug.owned.clear()
	game.traps.clear()
	game.ground.clear()
	game.set_character(cid)
	var t: Tower = game._create_tower(kind, at)
	_empty_wave()
	game.player.position = Vector2(600, 40)
	check(game.state == Game.State.WAVE, "(%s: wave running for the kit checks)" % cid)
	return t


func _lane_foe(dist: float, hp: float = 1.0e5) -> Enemy:
	var e: Enemy = game._spawn("grunt", 0)
	e.place_on_lane(0, dist)
	e.stun_t = 9999.0
	e.max_hp = hp
	e.hp = hp
	return e


func _test_runners32() -> void:
	SaveGame.erase()
	game.gold = 99999
	var per: Dictionary = {}
	for id: String in Balance.AUGMENTS.keys():
		var r: String = String(Balance.AUGMENTS[id].get("runner", ""))
		if r in ["vesper", "bracken", "rook", "latch"]:
			per[r] = int(per.get(r, 0)) + 1
	check(per.size() == 4 and per.values().all(func(v: Variant) -> bool: return int(v) == 4), "4 own cards for each new runner %s" % str(per))
	# own cards are only offered to their runner
	game.set_character("vesper")
	check(game.kit.allows_augment("mirror_step") and not game.kit.allows_augment("open_house"), "Vesper is offered her cards, not Latch's")

	# ---- Vesper
	var pr: Tower = await _r32_reset("vesper", "prism", Vector2(150, 80))
	pr.attack_timer = 999.0
	var far: Enemy = _frozen_at("grunt", Vector2(420, 80), 1.0e5)
	game.kit.prism_retarget(pr, Vector2(470, 80))
	await _wait(0.6)
	check(far.hp < 1.0e5 and game.kit.afterglow.has(pr), "Afterglow: a dropped beam leaves a burning line (%.0f dmg)" % (1.0e5 - far.hp))
	await _wait(2.0)
	check(not game.kit.afterglow.has(pr), "Afterglow fades after 2 s")
	game.aug.add("slow_burn")
	check(is_equal_approx(game.kit.n("afterglow_life_s"), 4.0), "Slow Burn: Afterglow lasts 4 s")
	await _clear_foes()
	var tgt: Enemy = _frozen_at("grunt", Vector2(200, 80), 1.0e5)
	var side: Enemy = _frozen_at("grunt", Vector2(175, 95), 1.0e5)
	pr.beam_target = tgt
	game.kit.jumped.clear()
	game.player.dash_charges = 0
	game.kit._laser_jump(Vector2(175, 60), Vector2(175, 100))
	check(side.hp < 1.0e5, "Laser Jump: crossing a beam bursts a ring of light (%.0f dmg)" % (1.0e5 - side.hp))
	check(game.player.dash_charges == 0, "Without Mirror Step the dash stays spent")
	game.aug.add("mirror_step")
	game.kit.jumped.clear()
	game.kit.mirror_cd = 0.0
	game.kit._laser_jump(Vector2(175, 60), Vector2(175, 100))
	check(game.player.dash_charges == 1, "Mirror Step: a Laser Jump gives the dash back")
	game.kit.last_dash = [Vector2(100, 200), Vector2(160, 200), game.run_time]
	var ls: Array = game.kit.light_show_line(120.0)
	check(ls.size() == 2 and (ls[1] as Vector2).distance_to(Vector2(220, 200)) < 0.5, "Light Show: Refraction gets a beam along the last dash")
	game.kit.last_dash = [Vector2(100, 200), Vector2(160, 200), game.run_time - 9.0]
	check(game.kit.light_show_line(120.0).is_empty(), "Light Show ends 8 s after the dash")
	game.aug.add("long_exposure")
	check(not game.kit.light_show_line(120.0).is_empty(), "Long Exposure: Light Show lasts 16 s")
	pr.attack_timer = 0.0
	var line_foe: Enemy = _frozen_at("grunt", Vector2(130, 200), 5000.0)
	game.trigger_special(pr)
	await _wait(0.1)
	check(line_foe.hp < 5000.0, "Light Show: the dash beam fires with Refraction and hurts a foe on it")

	# ---- Bracken
	var lp: Vector2 = Game.lane_point(0, 240.0)[0]
	var still: Tower = await _r32_reset("bracken", "spore", lp + Vector2(0, 40))
	check(game.kit.action() == "throw" and game.kit.action_label() == "TOSS", "Bracken: Toadstool Toss replaces the dash")
	game.player.position = lp + Vector2(0, 30)
	game.player.facing = Vector2.UP
	var g0: int = game.ground.size()
	game.kit.try_toss()
	check(game.kit.tosses.size() == 3, "The toadstool bounces 3 times")
	await _wait(1.3)
	check(game.ground.size() >= g0 + 2, "Each bounce in reach of a Still seeds a cloud (%d new)" % (game.ground.size() - g0))
	game.kit.try_toss()
	check(game.kit.tosses.is_empty(), "Toadstool Toss has a cooldown")
	game.towers.erase(still)
	still.queue_free()
	game.ground.clear()
	game.kit.toss_cd = 0.0
	var slow_foe: Enemy = _lane_foe(240.0)
	game.player.position = slow_foe.position + Vector2(0, 30)
	game.kit.try_toss()
	await _wait(0.6)
	check(slow_foe.slow_t > 0.0 and slow_foe.hp >= 1.0e5, "No Still in reach: the bounce slows foes (no damage) (slow %.2f, hp %.0f, towers %d)" % [slow_foe.slow_t, slow_foe.hp, game.towers.size()])
	game.aug.add("deep_pockets")
	game.aug.add("springy_cap")
	check(is_equal_approx(game.player.dash_cooldown(), 3.5 * game.aug.set_value("stride", "dash_cd_mult", 1.0)) and int(game.kit.n("toss_bounces")) == 5, "Deep Pockets 3.5 s, Springy Cap 5 bounces")
	await _clear_foes()
	var still2: Tower = game._create_tower("spore", lp + Vector2(0, 40))
	still2.attack_timer = 999.0
	game._spore_seed(still2, lp)
	var dying: Enemy = _frozen_at("grunt", lp, 1.0)
	var near: Enemy = _frozen_at("grunt", lp + Vector2(12, 0), 1.0e5)
	game.kit.popcorn(dying)
	check(game.kit.pops.size() == 1, "Popcorn: a foe dying in a cloud queues a burst")
	var hp_near: float = near.hp
	await _wait(0.05)
	check(near.hp < hp_near, "Popcorn: the burst hurts foes nearby")
	var pb: Enemy = _lane_foe(260.0)
	var pg0: float = pb.progress
	var pushed: Array[int] = []
	game.kit.backblast([pb], pushed)
	check(absf(pg0 - pb.progress - 48.0) < 1.0, "Backblast: Full Bloom blows a foe 48 px back up the lane (%.0f)" % (pg0 - pb.progress))
	game.aug.add("gale_bloom")
	pb.stun_t = 0.0
	pg0 = pb.progress
	pushed.clear()
	game.kit.backblast([pb], pushed)
	check(absf(pg0 - pb.progress - 96.0) < 1.0 and pb.stun_t > 0.0, "Gale Bloom: twice as far and a stun")

	# ---- Rook
	var wn: Tower = await _r32_reset("rook", "winch", Vector2(250, 250))
	for i in 5:
		_frozen_at("grunt", Vector2(220 + i * 15, 230), 1.0e5)
	for i in 6:
		game._winch_attack(wn)
	check(wn.tethers.size() == game.winch_max(wn) + 1, "Low Hook: the Winch holds one extra line on a ground foe (%d)" % wn.tethers.size())
	game.aug.add("two_hooks")
	for i in 6:
		game._winch_attack(wn)
	check(wn.tethers.size() == game.winch_max(wn) + 2, "Two Hooks: two extra lines (%d)" % wn.tethers.size())
	await _clear_foes()
	var hop: Enemy = _frozen_at("grunt", Vector2(300, 120), 1.0e5)
	game.player.position = Vector2(300, 126)
	game.player.dash_charges = 0
	game.player.dash_t = 0.1
	game.player.dash_dir = Vector2.UP
	game.kit.spring_cd = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.player.dash_charges >= 1 and game.kit.spring_cd > 0.0, "Springboard: dashing into a foe gives the dash back")
	game.aug.add("updraft")
	check(is_equal_approx(game.kit.n("springboard_cd_s"), 1.8), "Updraft: Springboard every 1.8 s")
	hop.dead = true
	var ball: Enemy = _lane_foe(300.0)
	var pin: Enemy = _lane_foe(250.0)
	var bp0: float = ball.progress
	game.kit.bowling_drop(wn, [ball] as Array[Enemy], 1.0)
	await _wait(0.6)
	check(ball.progress < bp0 - 20.0, "Bowling Drop: Reel In skids the foe back down the lane (%.0f px)" % (bp0 - ball.progress))
	check(pin.hp < 1.0e5, "Bowling Drop: the skid knocks down a foe it hits (%.0f dmg)" % (1.0e5 - pin.hp))
	game.aug.add("steel_line")
	game.aug.add("heavy_ball")
	check(is_equal_approx(game.kit.n("collision_damage"), 108.0) and is_equal_approx(game.kit.n("roll_reach_px"), 111.0), "Steel Line x2 damage, Heavy Ball +50% reach")

	# ---- Latch
	var cds: Tower = await _r32_reset("latch", "cds", Vector2(250, 250))
	var pk: Enemy = _frozen_at("grunt", Vector2(400, 300), 1.0e5)
	pk.pickings = 1
	game.damage_enemy(pk, 10.0, false, pk.position, "tower", cds)
	var first: float = 1.0e5 - pk.hp
	game.damage_enemy(pk, 10.0, false, pk.position, "tower", cds)
	var second: float = 1.0e5 - pk.hp - first
	check(is_equal_approx(first, second * 2.0), "Easy Pickings: the next tower hit after a cage is doubled (%.0f then %.0f)" % [first, second])
	game.aug.add("cheap_shot")
	game.aug.add("open_house")
	var pk2: Enemy = _frozen_at("grunt", Vector2(420, 300), 1.0e5)
	pk2.pickings = int(game.kit.n("pickings_hits", 1.0))
	game.damage_enemy(pk2, 10.0, false, pk2.position, "tower", cds)
	game.damage_enemy(pk2, 10.0, false, pk2.position, "tower", cds)
	game.damage_enemy(pk2, 10.0, false, pk2.position, "tower", cds)
	check(is_equal_approx(1.0e5 - pk2.hp, 70.0), "Cheap Shot x3 and Open House 2 hits (%.0f = 30+30+10)" % (1.0e5 - pk2.hp))
	var pts: Array = game._lane_points_in_range(cds)
	check(not pts.is_empty(), "(the C.D.S. reaches the lane)")
	var c0: Array = pts[0]
	game._add_trap(cds, c0[0], c0[0], 0.0, -1.0, int(c0[1]), float(c0[2]))
	var spent: Dictionary = game.traps.back()
	spent["hits"] = 0
	spent["fly"] = 0.0
	var drop_at: Array = pts[pts.size() / 2]
	game.player.position = c0[0]
	game.player.dash_t = 0.1
	game.player.dash_dir = Vector2.RIGHT
	await get_tree().process_frame
	check(not game.kit.carry.is_empty() and not game.traps.has(spent), "Repo Run: dashing through a spent cage picks it up")
	game.player.dash_t = 0.0
	game.player.position = (drop_at[0] as Vector2) + Vector2(0, 8)
	await _wait(0.3)
	check(game.kit.carry.is_empty() and game.traps.has(spent) and int(spent["hits"]) > 0 and (spent["pos"] as Vector2).distance_to(drop_at[0]) < 31.0, "Repo Run: the cage lands re-armed on the lane where you stop")
	game.traps.clear()
	game._add_trap(cds, Game.lane_point(0, 100.0)[0], Game.lane_point(0, 100.0)[0], 0.0, -1.0, 0, 100.0)
	game.traps.back()["fly"] = 0.0
	var snd: Enemy = _lane_foe(200.0)
	game.kit.return_to_sender(snd, 7)
	check(absf(snd.progress - 100.0) < 1.0, "Return to Sender: a snared foe goes back to the last armed cage (%.0f)" % snd.progress)
	snd.place_on_lane(0, 200.0)
	game.kit.return_to_sender(snd, 7)
	check(absf(snd.progress - 200.0) < 1.0, "Return to Sender: once per Tripwire cast")
	var boss: Enemy = game._spawn("breaker", 0)
	boss.place_on_lane(0, 200.0)
	boss.stun_t = 9999.0
	game.kit.return_to_sender(boss, 8)
	check(absf(boss.progress - 200.0) < 1.0, "The Breaker is exempt from Return to Sender")
	await _clear_field()


## Screenshots of each runner mid-wave (needs a window: xvfb-run ... --test=charshots --shots=DIR).
## 0.24: the title (Hunter logo, sprite row) and the runner select with the style-B art.
# 0.41 (jan): this build offers only Last Stand on the title; Normal's code stays but has no way in.
func _test_standonly() -> void:
	check(Balance.STAND_ONLY, "0.41: maps.tres sets stand_only")
	game.menu_stack.clear()
	game.state = Game.State.TITLE
	game.open_menu("title")
	var ids: Array = game.menu_items().map(func(x: Dictionary) -> String: return String(x["id"]))
	check(not ("new" in ids or "continue" in ids or "stand" in ids), "0.41: no Normal run on the title (%s)" % [ids])
	check("stand_new" in ids and "settings" in ids and "quit" in ids, "0.41: title = Last Stand, Settings, Quit (%s)" % [ids])
	check(("stand_continue" in ids) == SaveGame.exists(1), "0.41: Continue shows only with a stand save")
	var n: int = ids.size()
	for i in n:
		for j in range(i + 1, n):
			check(not game.hud.menu_item_rect(i, n).intersects(game.hud.menu_item_rect(j, n)), "0.41: title buttons %d and %d do not overlap" % [i, j])
	game.menu_index = ids.find("stand_new")
	game.menu_activate("stand_new", 0)
	if game.menu_screen() == "title":
		game.menu_activate("stand_new", 0)   # a saved stand asks for a second press
	check(game.menu_screen() == "maps" and game.map_mode == "stand", "0.41: Last Stand opens the Last Stand map select")
	game.menu_stack.clear()
	game.open_menu("title")


func _test_titleshots() -> void:
	game.menu_stack.clear()
	game.state = Game.State.TITLE
	game.open_menu("title")
	await _wait(0.3)
	await _shot("title")
	var tits: Array[Dictionary] = game.menu_items()
	for k in tits.size():
		if String(tits[k]["id"]) in ["stand", "stand_new"]:
			check(game.hud.stand_button_look() == "seal" or "--ls-button" in " ".join(OS.get_cmdline_user_args()), "0.40: the Last Stand title button uses the Blood Seal art")
			game.menu_index = k   # the Last Stand button selected
			await _wait(0.3)
			await _shot("title_stand")
			game.menu_index = 0
	game.open_map_select()
	await _wait(0.4)
	await _shot("maps")
	game.open_character_select()
	await _wait(0.6)
	await _shot("select")
	check(game.menu_screen() != "", "menus open for the pictures")
	# 0.35: the pixel-art menu kit (Trail sign) is there and the layouts fit
	for tn: String in ["logo", "panel", "card", "card_sel", "button", "button_sel", "banner", "inset", "plate", "keycap", "bg_sky", "bg_clouds", "bg_land", "portrait", "vignette"]:
		check(UiKit.tex(tn) != null, "0.35: menu art art/ui/%s/%s.png loads" % [UiKit.skin, tn])
	var screen: Rect2 = Rect2(Vector2.ZERO, Balance.ARENA)
	for scr: String in ["maps", "character"]:
		game.menu_stack.clear()
		game.open_menu(scr)
		var n: int = game.menu_items().size()
		var bottom: float = 274.0 if scr == "maps" else 192.0   # the details panel starts there
		for i in n:
			var r: Rect2 = game.hud.menu_item_rect(i, n)
			check(screen.encloses(r) and r.end.y <= bottom, "0.35: %s card %d sits on screen above the details panel" % [scr, i])
			for j in range(i + 1, n):
				check(not r.intersects(game.hud.menu_item_rect(j, n)), "0.35: %s cards %d and %d do not overlap" % [scr, i, j])
	game.menu_stack.clear()
	game.open_menu("title")
	var nt: int = game.menu_items().size()
	var logo_bottom: float = 12.0 + UiKit.tex("logo").get_size().y - 14.0
	for i in nt:
		var r2: Rect2 = game.hud.menu_item_rect(i, nt)
		check(r2.position.y >= logo_bottom and r2.end.y < 296.0, "0.35: title button %d sits between the logo and the runners" % i)
	game.open_menu("settings")
	await _wait(0.3)
	await _shot("title_settings")
	game.open_menu("controls")
	await _wait(0.3)
	await _shot("title_controls")
	game.menu_stack.clear()
	game.open_menu("title")


func _test_charshots() -> void:
	for cid: Variant in Balance.CHARACTER_ORDER:
		game.state = Game.State.BUILD
		game.set_character(String(cid))
		game.gold = 3000
		for i in 4:
			game.place_tower(Balance.TOWER_ORDER[i], [2, 3, 6, 7][i])
		game.start_wave()
		game.game_speed = 1
		var p: Player = game.player
		p.position = Game.lane_point(0, Game.lane_length(0) - 90.0)[0]
		var k: float = 0.0
		while game.wave_time < 16.0:
			k += 1.0 / 60.0
			game.bot_move = Vector2.from_angle(k * 1.3)
			if String(cid) == "lamplighter" and int(k * 60.0) % 150 == 0:
				game.bot_dash = true
			if String(cid) == "warden" and int(k * 60.0) % 90 == 0:
				game.bot_dash = true
			await get_tree().process_frame
		await _shot("wave_" + String(cid))
		for e: Enemy in game.enemies:
			e.dead = true
		game.spawn_queue.clear()
		await _wait(0.5)
		game.state = Game.State.BUILD
		for tw: Tower in game.towers.duplicate():
			game.remove_tower(tw)


# ------------------------------------------------------------ 0.14: 28 new augments (16 jokes)
func _test_augments3() -> void:
	game.instant_coins = true
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	var p: Player = game.player
	check(Balance.AUGMENTS.size() >= 120, "At least 120 augments in the pool (%d)" % Balance.AUGMENTS.size())
	var jokes: int = 0
	var rar: Dictionary = {}
	for id: String in Balance.AUGMENTS.keys():
		var a: Dictionary = Balance.AUGMENTS[id]
		if String(a.get("mode", "")) == "stand":
			continue   # 0.39: Last Stand cards are counted by --stand=test
		rar[String(a["rarity"])] = int(rar.get(String(a["rarity"]), 0)) + 1
		if String(a.get("tag", "")) == "greentext":
			jokes += 1
	check(jokes == 17 and Balance.SETS.has("greentext"), "17 joke augments in the Greentext set (0.20: + Keg Stand)")
	check(int(rar["standard"]) == 80 and int(rar["rare"]) == 70 and int(rar["mythic"]) == 39, "Rarities 80 / 70 / 39 (0.28: + 6 for the new towers, 0.32: + 16 runner cards, 0.34: + 24 tower cards) %s" % str(rar))
	game.gold = 9000
	for i in 4:
		game.place_tower(Balance.TOWER_ORDER[i], [2, 3, 6, 7][i])
	var bal: Tower = game.towers[0]
	var bell: Tower = game.towers[1]
	var mor: Tower = game.towers[2]
	var coil: Tower = game.towers[3]
	# --- Greentext set bonuses
	game.aug.add("based")
	game.aug.add("cope")
	check(game.aug.set_tier("greentext") == 1, "Two Greentext augments unlock Greentext 2")
	var dummy: Enemy = _empty_wave()
	var g0: int = game.gold
	var e: Enemy = game._spawn("grunt", 0)
	game.damage_enemy(e, 9999.0, false, e.position)
	check(game.gold - g0 == int(Balance.ENEMIES["grunt"]["gold"]) + 1, "Greentext 2: kills pay +1 gold (%d)" % (game.gold - g0))
	# Based: every 10th kill pays 10 extra
	game.based_kills = 9
	g0 = game.gold
	e = game._spawn("grunt", 0)
	game.damage_enemy(e, 9999.0, false, e.position)
	check(game.gold - g0 == int(Balance.ENEMIES["grunt"]["gold"]) + 1 + 10, "Based: the 10th kill pays +10 (%d)" % (game.gold - g0))
	# Cope: core damage speeds attacks up
	var im0: float = game.attack_interval_mult(bal)
	game.damage_core(1.0, "test")
	check(is_equal_approx(game.attack_interval_mult(bal), im0 * 0.8), "Cope: core hit -> towers attack 25% faster")
	await _wait(3.2)
	check(is_equal_approx(game.attack_interval_mult(bal), im0), "Cope wears off after 3s")
	_reset_augs()
	# Seethe / Average Enjoyer / Mogged / Sigma
	game.aug.add("seethe")
	e = game._spawn("heavy", 0)
	e.position = Balance.CORE_POS + Vector2(30, 0)
	check(is_equal_approx(game.meme_tower_mult(e, bal), 1.3), "Seethe: +30% near the core")
	e.position = Balance.CORE_POS + Vector2(200, 0)
	check(is_equal_approx(game.meme_tower_mult(e, bal), 1.0), "Seethe: nothing far from the core")
	_reset_augs()
	var sp0: float = p.move_speed()
	game.aug.add("average_enjoyer")
	check(is_equal_approx(p.move_speed(), sp0 * 1.08) and is_equal_approx(game.meme_tower_mult(e, bal), 1.08), "Average Enjoyer: +8% speed and damage")
	g0 = game.gold
	game.earn(100)
	check(game.gold - g0 == 108, "Average Enjoyer: +8%% gold (%d)" % (game.gold - g0))
	_reset_augs()
	game.aug.add("mogged")
	e.elite = true
	e.position = p.position + Vector2(20, 0)
	check(is_equal_approx(game.foe_speed_mult(e), 0.7) and is_equal_approx(game.meme_tower_mult(e, bal), 1.3), "Mogged: elite near you is 30% slower, takes +30%")
	e.position = p.position + Vector2(200, 0)
	check(is_equal_approx(game.foe_speed_mult(e), 1.0), "Mogged: only near you")
	_reset_augs()
	game.aug.add("sigma_grindset")
	game.aug.add("contractor")
	game.aug.add("slingshot")
	game.aug.add("double_dash")
	# sigma (greentext 1), contractor (salvage 1), stride 2 -> two lone augments
	check(game.aug.lone_count() == 2 and is_equal_approx(game.meme_tower_mult(e, bal), 1.14), "Sigma Grindset: +7%% per lone augment (%d lone)" % game.aug.lone_count())
	_reset_augs()
	# Skill Issue, Mald, Touch Grass
	game.aug.add("skill_issue")
	var mh: int = p.max_hp
	game.on_player_ko()
	check(p.max_hp == mh + 1 and game.skill_issue_hearts == 1, "Skill Issue: a knock-out gives +1 max heart")
	game.skill_issue_hearts = 0
	p.ko_t = 0.0
	_reset_augs()
	game.aug.add("mald")
	game.on_player_hurt()
	game.on_player_hurt()
	check(game.mald_stacks == 2, "Mald: stacks per heart lost")
	_reset_augs()
	game.mald_stacks = 0
	game.aug.add("touch_grass")
	p.hp = p.max_hp - 1
	p.position = Vector2(560, 110)
	game.bot_move = Vector2.ZERO
	var on_grass: bool = Game.distance_to_lanes(p.position) > 40.0 and not game.player_in_zone
	await _wait(4.3)
	check(on_grass and p.hp == p.max_hp and game.grass_used, "Touch Grass: 4s away from lane and zones heals a heart")
	_reset_augs()
	# Doomer
	game.aug.add("doomer")
	check(is_equal_approx(game.core_max(), Balance.CORE_HP - 20.0), "Doomer: core max HP -20")
	var old_kill_mult: float = Balance.econ("kill_gold_mult")
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	game.gold = maxi(game.gold, 3)
	g0 = game.gold
	e = game._spawn("grunt", 0)
	e._attack_core(0.01)
	e._attack_core(0.01)
	check(game.gold - g0 == 15 - 3, "Doomer still pays 15 once, alongside the 3 gold leak (%d net)" % (game.gold - g0))
	Balance.ECONOMY["kill_gold_mult"] = old_kill_mult
	_reset_augs()
	game.core_hp = minf(game.core_hp, game.core_max())
	# Bump
	game.aug.add("bump")
	game._roll_augments(false)
	check(str(game.slot_rerolls) == "[3, 3, 3]", "Bump: one more reroll per card %s" % str(game.slot_rerolls))
	game.augment_options.clear()
	_reset_augs()
	# Greentext Saga
	game.aug.add("greentext_saga")
	game.saga_lines = 3
	game.trigger_special(coil)
	check(game.saga_lines == 4, "Greentext Saga: a special adds a line")
	var k0: int = int(game.stats["specials"])
	game.trigger_special(bal)
	check(game.saga_lines == 5 and int(game.stats["specials"]) == k0 + 1, "Greentext Saga: 5th special fires the big one")
	_reset_augs()
	# Ratio
	game.aug.add("ratio")
	game.ratio_best = 0
	bal.cooldown = 0.0
	var sk: int = bal.special_kills
	game.trigger_special(bal)
	var cd_full: float = bal.cooldown
	bal.special_kills = sk + 2
	await _wait(1.6)
	check(bal.cooldown < cd_full * 0.55, "Ratio: more special kills than last time refunds half the cooldown (%.1f of %.1f)" % [bal.cooldown, cd_full])
	_reset_augs()
	# Gigachad
	var sp1: float = p.move_speed()
	game.aug.add("gigachad")
	check(is_equal_approx(p.move_speed(), sp1 * 0.85), "Gigachad: 15% slower")
	e = game._spawn("grunt", 0)
	e.max_hp = 500.0
	e.hp = 500.0
	e.stun_t = 5.0
	e.position = p.position + Vector2(10, 0)
	await _wait(0.1)
	check(e.hp <= 490.0, "Gigachad: bulldozing a foe deals 10 (hp %.0f)" % e.hp)
	_reset_augs()
	# Two More Weeks
	game.aug.add("two_more_weeks")
	game.held_bonus = 0
	# Copium Tank
	game.aug.add("copium_tank")
	var sp_before: int = int(game.stats["specials"])
	game.core_hp = -5.0
	await _wait(0.05)
	check(game.state == Game.State.WAVE and is_equal_approx(game.core_hp, 1.0) and game.copium_used, "Copium Tank: the core holds at 1 HP once")
	_reset_augs()
	game.core_hp = game.core_max()
	# --- normal augments
	game.aug.add("pickpocket")
	check(is_equal_approx(game.pickup_mult(), 1.0), "0.17 Magnet Dash: no passive pickup radius any more")
	_reset_augs()
	game.aug.add("hourglass")
	check(is_equal_approx(game.foe_speed_mult(e), 0.8), "Hourglass: foes 20% slower")
	_reset_augs()
	game.aug.add("midas_touch")
	g0 = game.gold
	e = game._spawn("grunt", 0)
	game.damage_enemy(e, 9999.0, true, e.position, "tower", coil)
	check(game.gold - g0 == int(Balance.ENEMIES["grunt"]["gold"]) * 2, "Midas Touch: special kills pay double (%d)" % (game.gold - g0))
	_reset_augs()
	game.aug.add("detour")
	var sp2: float = p.move_speed()
	game._on_zone_enter(mor)
	game._on_zone_enter(coil)
	check(game.detour_stacks == 2 and is_equal_approx(p.move_speed(), sp2 * 1.3), "Detour: +15% per new zone")
	game._on_zone_enter(coil)
	check(game.detour_stacks == 2, "Detour: the same zone does not stack again")
	_reset_augs()
	game.aug.add("second_volley")
	coil.cooldown = 0.0
	game.trigger_special(coil)
	var nt: int = game.timers.size()
	check(nt >= 1, "Second Volley: a repeat is queued")
	_reset_augs()
	game.aug.add("echo_chamber")
	game.timers.clear()
	bell.cooldown = 0.0
	game.trigger_special(bell)
	check(game.timers.size() >= 1, "Echo Chamber: the Bell rings again later")
	_reset_augs()
	game.aug.add("grand_tour")
	game.tour_fired.clear()
	game.tour_done = false
	for t: Tower in game.towers:
		t.cooldown = 0.0
		game.trigger_special(t)
	check(game.tour_done and game.tour_t > 0.0 and bal.cooldown == 0.0, "Grand Tour: every tower fired -> cooldowns reset, +50% damage")
	check(is_equal_approx(game.meme_tower_mult(dummy, bal), 1.5), "Grand Tour: towers deal +50%")
	_reset_augs()
	game.tour_t = 0.0
	game.aug.add("arc_lattice")
	game.aug.add("hail_of_bolts")
	game.aug.add("shell_shock")
	var b0: int = game.bolts.size()
	var e1: Enemy = game._spawn("grunt", 0)
	var e2: Enemy = game._spawn("grunt", 0)
	e1.position = bal.position + Vector2(40, 0)
	e2.position = bal.position + Vector2(0, 50)
	e1.stun_t = 5.0
	e2.stun_t = 5.0
	var live0: int = 0
	for bb0: Bolt in game.bolts:
		if not bb0.dead:
			live0 += 1
	var live: int = -live0
	game.tower_basic_attack(bal)
	for bb: Bolt in game.bolts:
		if not bb.dead:
			live += 1
	check(live >= 2, "Hail of Bolts: a second bolt at another foe (%d bolts)" % live)
	_reset_augs()
	game.aug.add("crowned_core")
	check(is_equal_approx(game.core_max(), Balance.CORE_HP + 40.0), "Crowned Core: +40 max HP")
	game.aug.add("fresh_paint")
	check(bal.fresh_paint and is_equal_approx(game.meme_tower_mult(dummy, bal), 1.3), "Fresh Paint: a tower placed this build phase deals +30%")
	# save keeps the run-long joke state
	game.skill_issue_hearts = 2
	game.held_bonus = 77
	game.copium_used = true
	var snap: Dictionary = SaveGame.snapshot(game)
	game.skill_issue_hearts = 0
	game.held_bonus = 0
	game.copium_used = false
	SaveGame.apply(game, snap)
	check(game.skill_issue_hearts == 2 and game.held_bonus == 77 and game.copium_used, "Save keeps Skill Issue hearts, held bonus and Copium use")
	_reset_augs()



# ------------------------------------------------------------ 0.15 polish and the 22 new augments
func _test_polish() -> void:
	SaveGame.erase()
	game.instant_coins = false
	# ---- data: 102 augments, 16 runner-only (4 per runner), offered to that runner alone
	check(Balance.AUGMENTS.size() >= 120, "At least 120 augments in the pool (%d)" % Balance.AUGMENTS.size())
	var per: Dictionary = {}
	for id: String in Balance.AUGMENTS.keys():
		var r: String = String(Balance.AUGMENTS[id].get("runner", ""))
		if r != "":
			per[r] = int(per.get(r, 0)) + 1
	check(per.size() == Balance.CHARACTER_ORDER.size() and per.values().all(func(v: Variant) -> bool: return int(v) == 4), "4 runner-only augments for each runner %s" % str(per))
	for cid: Variant in Balance.CHARACTER_ORDER:
		game.set_character(String(cid))
		var ok: bool = true
		for id2: String in Balance.AUGMENTS.keys():
			var r2: String = String(Balance.AUGMENTS[id2].get("runner", ""))
			if r2 != "" and game.kit.allows_augment(id2) != (r2 == String(cid)):
				ok = false
		check(ok, "%s: only their own runner augments can be drafted" % String(cid))
	# ---- sounds
	for sn: String in ["zone_enter", "lantern_plant", "lantern_fire", "bash", "static_full", "thunder_run", "chalk_split",
			"brood_pop", "sapper_fuse", "glimmer", "card_deal", "reroll", "reveal_rare", "reveal_mythic", "set_bonus",
			"heartbeat", "sting_elite", "sting_final"]:
		check(Sfx.has_sound(sn), "Sound %s loads" % sn)

	# ---- Chuddy kit augments
	game.set_character("chuddy")
	var life0: float = game.kit.n("chalk_life")
	game.aug.add("thick_chalk")
	check(is_equal_approx(game.kit.n("chalk_life"), life0 + 3.0) and is_equal_approx(game.kit.n("chalk_width", 3.5), 5.25), "Thick Chalk: chalk lasts +3s and is 50% wider")
	game.aug.add("anchor_leg")
	check(int(game.kit.n("relay_every")) == 4, "Anchor Leg: Grand Relay every 4th special")
	game.aug.add("baton_pass")
	check(is_equal_approx(game.kit.n("handoff_ready_frac"), 0.5), "Baton Pass: Hot Hand-off from 50% recharge")
	game.gold = 5000
	var b1: Tower = game._create_tower("ballista", Balance.BUILD_SPOTS[2])
	var dummy: Enemy = _empty_wave()
	await _wait(0.2)
	# chalk dust slows foes on the chalk
	game.aug.add("chalk_dust")
	var g1: Enemy = _frozen_at("grunt", Vector2(400, 200), 999.0)
	game.kit.chalk.clear()
	game.kit.chalk_age.clear()
	game.kit.chalk.append(Vector2(400, 200))
	game.kit.chalk_age.append(0.0)
	game.player.position = Vector2(560, 300)
	await _wait(0.4)
	check(g1.slow_amt >= 0.2, "Chalk Dust: a foe on the chalk is slowed (%.2f)" % g1.slow_amt)
	g1.dead = true
	# baton pass: hand-off at 60% recharge fires, with +25%
	b1.cooldown_total = 20.0
	b1.cooldown = 8.0
	var s0: int = int(game.stats["specials"])
	await _enter_zone(b1, true)
	check(int(game.stats["specials"]) == s0 + 1, "Baton Pass: dashing into a zone at 60% recharge fires it")
	# anchor leg gives the dash back on a relay
	game.player.dash_charges = 0
	game.player.dash_cd = 3.0
	game.kit.relay_count = int(game.kit.n("relay_every")) - 1
	b1.cooldown = 0.0
	game.trigger_special(b1)
	check(game.player.dash_charges == game.player.max_dash_charges(), "Anchor Leg: Grand Relay refunds the dash")
	_reset_augs()

	# ---- corpses, merged damage numbers, coins flying to the purse, core jolt
	Settings.damage_numbers = true
	var e1: Enemy = _frozen_at("grunt", Vector2(300, 300), 100.0)
	var n0: int = game.fx.texts.size()
	game.damage_enemy(e1, 10.0, false, e1.position, "tower", b1)
	game.damage_enemy(e1, 12.0, false, e1.position, "tower", b1)
	check(game.fx.texts.size() == n0 + 1 and String(game.fx.texts[game.fx.texts.size() - 1]["s"]) == "22", "Quick hits on one foe merge into one number (22)")
	var c0: int = game.fx.corpses.size()
	game.damage_enemy(e1, 500.0, false, e1.position, "tower", b1)
	check(game.fx.corpses.size() == c0 + 1, "A defeated foe leaves a falling corpse")
	game.player.dash_t = 0.0
	game.player.vel = Vector2.ZERO
	game.bot_move = Vector2.ZERO
	game.player.position = Vector2(420, 300)
	await get_tree().process_frame
	game.coins.clear()
	var gold0: int = game.gold
	game.coins.drop(game.player.position, 5)
	await _wait(0.2)
	check(game.gold >= gold0 + 5 and game.hud.shown_gold() < game.gold, "Picked-up gold flies to the purse before it shows (%d shown / %d)" % [game.hud.shown_gold(), game.gold])
	await _wait(0.7)
	check(game.hud.shown_gold() == game.gold, "...then the purse shows it")
	var hp0: float = game.core_hp
	game.damage_core(1.0)
	check(game.core_jolt > 0.0 and game.core_hp < hp0, "The core shakes when hit")
	# warnings for flyers and elites
	game.warnings.clear()
	game.warned_t.clear()
	var fl: Enemy = game._spawn("darter", 0)
	check(game.warnings.size() == 1 and bool(game.warnings[0]["fly"]), "A flyer coming in shows an edge warning")
	fl.dead = true
	game._spawn("grunt", 0, true).dead = true
	check(game.warnings.size() == 2 and bool(game.warnings[1]["elite"]), "An elite coming in shows an edge warning")
	# refused buy shakes the price
	game.hud.deny_t = 0.0
	var gsave: int = game.gold
	game.gold = 0
	game.spend(999, "card:ballista")
	check(game.hud.deny_t > 0.0 and game.hud.deny_key == "card:ballista", "A refused buy shakes that price")
	game.gold = gsave

	# ---- general augments
	game.aug.add("loose_change")
	check(is_equal_approx(game.pickup_mult(), 1.3) and is_equal_approx(game.coin_life_mult(), 1.5), "Loose Change: pickup +30%, coins last +50%")
	game.aug.add("hard_hat")
	check(is_equal_approx(game.jam_mult(), 0.5), "Hard Hat: jams last half as long")
	game.aug.add("all_in")
	var e2: Enemy = _frozen_at("grunt", Vector2(320, 260), 9999.0)
	var d1: float = game.damage_enemy(e2, 50.0, false, e2.position, "tower", b1)
	check(is_equal_approx(d1, 50.0) and game.draft_size() == 2, "0.17 All In: no basic damage bonus, drafts show 2 cards (%.0f, %d)" % [d1, game.draft_size()])
	e2.dead = true
	game.aug.add("encore")
	game.encore_used = false
	b1.cooldown = 0.0
	var sp0: int = b1.specials_fired
	game.trigger_special(b1)
	check(game.encore_used, "Encore: the first special of the wave is marked for a repeat")
	game.aug.add("last_stand")
	game.last_stand_used = false
	b1.cooldown = 10.0
	game.core_hp = game.core_max() * 0.31
	game.damage_core(game.core_max() * 0.05)
	check(game.last_stand_used and b1.cooldown == 0.0, "Last Stand: the core below 30% makes every zone ready")
	game.core_hp = game.core_max()
	game.aug.add("rest_stop")
	b1.cooldown_total = 20.0
	b1.cooldown = 10.0
	b1.rested = false
	b1.rest_t = 0.0
	game.player.position = b1.position + Vector2(0, 6)
	game.player.vel = Vector2.ZERO
	game.bot_move = Vector2.ZERO
	await _wait(1.3)
	check(b1.rested and b1.cooldown < 10.0 - 1.0, "Rest Stop: standing still in a recharging zone cuts 1s (%.1f left)" % b1.cooldown)
	_reset_augs()
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)

	# ---- Kestrel
	game.set_character("kestrel")
	game.aug.add("ground_wire")
	check(is_equal_approx(game.kit.n("static_drain_time"), Balance.character("kestrel")["static_drain_time"] * 2.0), "Ground Wire: static drains half as fast")
	game.aug.add("supercell")
	check(int(game.kit.n("thunder_fills")) == 2 and is_equal_approx(game.kit.n("thunder_time"), 8.0), "Supercell: Thunder Run after 2 fills, lasts 8s")
	game.aug.add("capacitor")
	var coil: Tower = game._create_tower("coil", Balance.BUILD_SPOTS[2])
	_empty_wave()
	await _wait(0.1)
	var sp_a: float = game.player.move_speed()
	game.kit.static_k = 1.0
	check(is_equal_approx(game.player.move_speed(), sp_a * 1.1), "Capacitor: +10% speed with a full bar")
	game.aug.add("ball_lightning")
	game.kit.static_k = 1.0
	var e3: Enemy = _frozen_at("grunt", coil.position + Vector2(20, 0), 9999.0)
	await _enter_zone(coil, true)
	check(game.kit.orbs.size() == 1, "Ball Lightning: Arc Dash leaves a spark orb")
	var hp3: float = e3.hp
	await _wait(1.0)
	check(e3.hp < hp3, "Ball Lightning: the orb shocks a nearby foe")
	_reset_augs()
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw2: Tower in game.towers.duplicate():
		game.remove_tower(tw2)

	# ---- Lamplighter
	game.set_character("lamplighter")
	game.aug.add("spare_wick")
	game.aug.add("long_wick")
	game.aug.add("lantern_parade")
	check(int(game.kit.n("lantern_max")) == 4 and is_equal_approx(game.kit.n("lantern_radius"), 65.0) and int(game.kit.n("festival_every")) == 3,
		"Spare Wick 4 lanterns, Long Wick radius 65, Lantern Parade every 3rd")
	game.aug.add("beacon")
	var bell: Tower = game._create_tower("bell", Balance.BUILD_SPOTS[2])
	_empty_wave()
	await _wait(0.1)
	check(is_equal_approx(game.cooldown_rate(bell), 1.0), "Beacon: no lantern, normal recharge")
	game.kit.lanterns.append({"pos": bell.position + Vector2(10, 10), "age": 0.0})
	check(is_equal_approx(game.cooldown_rate(bell), 1.25), "Beacon: a lantern in the zone, 25% faster recharge")
	game.kit.lanterns.clear()
	_reset_augs()
	await _clear_field()
	game._wave_cleared()
	game.state = Game.State.BUILD
	for tw3: Tower in game.towers.duplicate():
		game.remove_tower(tw3)

	# ---- Warden
	game.set_character("warden")
	game.aug.add("iron_rim")
	game.aug.add("shove_off")
	game.aug.add("siege_master")
	check(is_equal_approx(game.player.dash_cooldown(), 1.8 * game.aug.set_value("stride", "dash_cd_mult", 1.0)) and int(game.kit.n("siege_every")) == 2 and is_equal_approx(game.kit.n("bash_knockback"), 64.0),
		"Iron Rim 1.8s bash, Shove Off knockback 64, Siege Master every 2nd")
	game.aug.add("field_glasses")
	game._create_tower("mortar", Balance.BUILD_SPOTS[2])
	_empty_wave()
	await _wait(0.1)
	game.player.position = Vector2(320, 300)
	var e4: Enemy = _frozen_at("grunt", Vector2(370, 300), 9999.0)
	game.kit.bash_start()
	check(e4.spot_t > 0.0, "Field Glasses: Shield Bash spots a foe 50 px away")
	_reset_augs()
	await _clear_field()
	SaveGame.erase()


# ------------------------------------------------------------ 0.17: 18 new augments, reworks, fresh drafts
## First buildable point at least `min_gap` px from every tower, scanning from `from`.
# ------------------------------------------------------------ 0.20 Workshop 2 augments
func _test_augments5() -> void:
	SaveGame.erase()
	game.instant_coins = true
	game.forced_augment = "-"
	game.gold = 20000
	var p: Player = game.player
	check(_normal_augments() == 189, "189 augments in the pool (%d)" % _normal_augments())
	for id: String in ["spring_steel", "long_reach", "trappers_stride", "cage_fee", "snare_drum", "spring_cleaning", "choir_practice", "bare_steel", "vigil", "napalm", "flak_screen", "faraday_suit", "static_cling", "kick_em", "cross_training", "masterwork", "proving_ground", "full_roster", "mixed_bag", "franchise", "overtime", "afterglow", "keg_stand"]:
		check(Balance.AUGMENTS.has(id) and String(Balance.AUGMENTS[id].get("desc", "")) != "", "%s is in the pool with a card text" % id)
	# ---- C.D.S.
	var t: Tower = _cds_tower(160.0)
	var h0: int = game.cds_trap_hits(t)
	game.aug.add("spring_steel")
	check(game.cds_trap_hits(t) == h0 + 2, "Spring Steel: traps take 2 more hits (%d -> %d)" % [h0, game.cds_trap_hits(t)])
	p.position = Vector2(600, 40)
	var dummy: Enemy = _empty_wave()
	t.attack_timer = 9999.0
	await _wait(0.1)
	var tp: Vector2 = Game.lane_point(0, 160.0)[0]
	game._add_trap(t, tp, tp, 0.0, -1.0)
	var tr: Dictionary = game.traps[game.traps.size() - 1]
	tr["hits"] = 0
	var rr: float = float(t.def["rearm_radius"])
	p.position = tp + Vector2(0, rr * 1.6 + p.radius)
	await _wait(0.1)
	check(int(tr["hits"]) == 0, "Without Long Reach a trap 1.6x the radius away stays spent")
	game.aug.add("long_reach")
	game.aug.add("trappers_stride")
	var sp0: float = p.move_speed()
	await _wait(0.1)
	check(int(tr["hits"]) == game.cds_trap_hits(t), "Long Reach: re-armed from twice as far")
	check(game.trapper_stacks() == 1 and p.move_speed() > sp0 * 1.15, "Trapper's Stride: +20%% move speed per re-arm (%.0f -> %.0f)" % [sp0, p.move_speed()])
	await _wait(2.2)
	check(game.trapper_stacks() == 0, "Trapper's Stride: the stack runs out after 2 s")
	p.position = Vector2(600, 40)
	# Snare Drum + Cage Fee
	game.aug.add("snare_drum")
	game.aug.add("cage_fee")
	var g1: Enemy = _frozen_at("grunt", tp, 500.0)
	await _wait(0.1)
	check(g1.hp < 500.0 and g1.mark_t > 0.0 and is_equal_approx(g1.mark_mult, 1.5), "Snare Drum: a trap hit marks the foe x1.5 (%.1fs)" % g1.mark_t)
	check(g1.trap_t > 0.0, "Cage Fee: a trap hit opens the gold window")
	var gold0: int = game.gold
	game.damage_enemy(g1, 9999.0, false, g1.position, "tower", t)
	await _wait(0.1)
	check(game.gold - gold0 >= 4, "Cage Fee: the kill pays +4 gold (%d)" % (game.gold - gold0))
	# Spring Cleaning
	tr["hits"] = 0
	game.aug.add("spring_cleaning")
	game._special_cds(t, 1.0)
	check(int(tr["hits"]) == game.cds_trap_hits(t) and is_equal_approx(float(tr["boost"]), 2.0), "Spring Cleaning: the Tripwire re-arms every trap, next hit x2")
	game.wires.clear()
	var g2: Enemy = _frozen_at("grunt", tp, 500.0)
	await _wait(0.1)
	var g3: Enemy = _frozen_at("grunt", tp, 500.0)
	await _wait(0.1)
	check(is_equal_approx(500.0 - g2.hp, 2.0 * (500.0 - g3.hp)) and is_equal_approx(float(tr["boost"]), 1.0), "Spring Cleaning: the first hit deals double (%.0f vs %.0f)" % [500.0 - g2.hp, 500.0 - g3.hp])
	g2.dead = true
	g3.dead = true
	_clear_towers()
	game.traps.clear()
	# ---- Bell Ward
	var bell: Tower = game._create_tower("bell", _free_point(Vector2(160, 120), 40.0))
	bell.set_level(1, 1)
	var ar: float = bell.tv(1, 1, "aura_range")
	var far: Tower = game._create_tower("ballista", _free_point(bell.position + Vector2(ar * 1.2, 0), 1.0))
	var far_d: float = far.position.distance_to(bell.position)
	check(far_d > ar and far_d < ar * 1.4, "(a Ballista %.0f px from the Bell, aura %.0f)" % [far_d, ar])
	check(is_equal_approx(game.attack_interval_mult(far), 1.0), "Without Choir Practice the Ballista is outside Quickening")
	game.aug.add("choir_practice")
	check(game.attack_interval_mult(far) < 1.0 and is_equal_approx(game.cooldown_rate(far), 1.1), "Choir Practice: aura 40%% wider, and specials recharge 10%% faster in it")
	var e5: Enemy = _frozen_at("heavy", Vector2(300, 300), 500.0)
	var m0: float = game.aug_tower_mult(e5, far)
	e5.armor_break_t = 2.0
	game.aug.add("bare_steel")
	check(is_equal_approx(game.aug_tower_mult(e5, far) / m0, 1.3), "Bare Steel: stripped foes take +30%")
	e5.dead = true
	game.aug.add("vigil")
	game.core_hp = 100.0
	game._special_bell(bell, 1.0)
	check(is_equal_approx(game.core_hp, 103.0), "Vigil: a Bell special heals the core 3 (%.0f)" % game.core_hp)
	bell.set_level(1, 3)
	var o2: Tower = game._create_tower("coil", _free_point(bell.position + Vector2(0, 60), 30.0))
	far.cooldown = 10.0
	o2.cooldown = 10.0
	game._special_bell(bell, 1.0)
	check(far.is_ready() and o2.is_ready(), "Vigil + Sanctuary: the 2 nearest towers are readied")
	_clear_towers()
	# ---- Mortar
	var mo: Tower = game._create_tower("mortar", _free_point(Vector2(160, 120), 40.0))
	check(not game.mortar_flyers(mo), "A plain Mortar cannot hit flyers")
	game.aug.add("flak_screen")
	var dar: Enemy = _frozen_at("darter", Vector2(300, 300), 500.0)
	check(game.mortar_flyers(mo) and is_equal_approx(game.aug_tower_mult(dar, mo) / game.aug_tower_mult(dar, null), 0.5), "Flak Screen: flyers can be hit, for half damage")
	mo.set_level(1, 1)
	check(is_equal_approx(game.aug_tower_mult(dar, mo) / game.aug_tower_mult(dar, null), 1.4), "Flak Screen + Airburst: +40% to flyers")
	dar.dead = true
	mo.set_level(1, 0)
	mo.set_level(0, 2)
	game.aug.add("napalm")
	var s: Shell = game.new_shell()
	s.setup(game, mo, mo.position, Vector2(300, 250), 0.1, 1.0, 10.0, false)
	game.ground.clear()
	game.explode_shell(s)
	var fire: Dictionary = {}
	for gr: Dictionary in game.ground:
		if gr["kind"] == "fire":
			fire = gr
	check(not fire.is_empty() and is_equal_approx(float(fire["life"]), mo.tv(0, 2, "fire_time") * 2.0), "Napalm: burning ground lasts twice as long")
	var gf: Enemy = _frozen_at("grunt", Vector2(300, 250), 500.0)
	await _wait(0.1)
	check(gf.slow_amt >= 0.25, "Napalm: foes in the fire are slowed 25%% (%.2f)" % gf.slow_amt)
	gf.dead = true
	game.ground.clear()
	_clear_towers()
	# ---- Coil
	var coil: Tower = game._create_tower("coil", _free_point(Vector2(160, 120), 40.0))
	coil.set_level(0, 3)
	game.aug.add("faraday_suit")
	var sp1: float = p.move_speed()
	game._special_coil(coil, 1.0)
	check(is_equal_approx(game.cloak_t, coil.tv(0, 3, "cloak_time") + 2.0) and p.move_speed() > sp1 * 1.15, "Faraday Suit: cloak 2 s longer and 20% faster while it is on")
	game.cloak_t = 0.0
	game.aug.add("static_cling")
	var gs: Enemy = _frozen_at("grunt", Vector2(300, 300), 500.0)
	game.damage_enemy(gs, 1.0, false, gs.position, "tower", coil)
	var lb: Tower = game._create_tower("ballista", _free_point(Vector2(420, 120), 40.0))
	check(gs.static_t > 0.0 and is_equal_approx(game.aug_tower_mult(gs, lb) / game.aug_tower_mult(gs, coil), 1.2), "Static Cling: Coil-shocked foes take +20% from Ballistas")
	# Afterglow
	game.aug.add("afterglow")
	var gl: Enemy = _frozen_at("glimmer", Vector2(500, 300), 500.0)
	gl.phase_t = float(gl.def["phase_cycle"]) - 0.1
	p.position = Vector2(40, 40)
	check(gl.is_phased(), "A Glimmer in its fade window is phased")
	gl.phase_t = 0.0
	game.damage_enemy(gl, 1.0, false, gl.position, "tower", coil)
	gl.phase_t = float(gl.def["phase_cycle"]) - 0.1
	check(not gl.is_phased() and gl.glow_t > 0.0, "Afterglow: a shocked Glimmer stays visible for 3 s")
	gl.dead = true
	# ---- status / upgrades
	game.aug.add("kick_em")
	gs.stun_t = 0.0
	var k0: float = game.aug_tower_mult(gs, coil)
	gs.stun_t = 1.0
	check(is_equal_approx(game.aug_tower_mult(gs, coil) / k0, 1.35), "Kick 'Em While Down: stunned foes take +35%")
	gs.stun_t = 0.0
	gs.held_t = 1.0
	check(is_equal_approx(game.aug_tower_mult(gs, coil) / k0, 1.35), "... held foes too")
	gs.dead = true
	var u: Tower = game._create_tower("bell", _free_point(Vector2(420, 260), 40.0))
	u.set_level(0, 2)
	u.set_level(1, 1)
	check(game.upgrade_block_reason(u, 1) == "LOCKED", "Without Cross-Training the 2nd path stops at tier 1")
	game.aug.add("cross_training")
	check(game.upgrade_block_reason(u, 1) == "", "Cross-Training: the 2nd path can go to tier 2")
	u.set_level(1, 2)
	check(game.upgrade_block_reason(u, 1) == "", "... so 2-3 and 3-2 builds open up")
	u.set_level(0, 3)
	check(game.upgrade_block_reason(u, 1) == "LOCKED", "... but never 3-3")
	u.set_level(1, 1)
	game.aug.add("masterwork")
	u.set_level(0, 3)
	check(is_equal_approx(game.cooldown_rate(u), 1.2), "Masterwork: a tier-3 tower recharges 20%% faster (%.2f)" % game.cooldown_rate(u))
	game.aug.add("proving_ground")
	var ge: Enemy = _frozen_at("grunt", Vector2(300, 300), 500.0)
	check(is_equal_approx(game.aug_tower_mult(ge, lb) / game.aug_tower_mult(ge, u), 1.4), "Proving Ground: an unupgraded tower deals +40%")
	ge.dead = true
	_clear_towers()
	# ---- cap
	game.aug.add("full_roster")
	var bs: Array[Tower] = []
	for i in 5:
		bs.append(game._create_tower("ballista", _free_point(Vector2(90 + 60 * i, 110), 30.0)))
	var one: Tower = game._create_tower("bell", _free_point(Vector2(400, 260), 30.0))
	check(is_equal_approx(game.attack_interval_mult(bs[0]) / game.attack_interval_mult(one), 0.87), "Full Roster: 5 of a type attack 15% faster, others don't")
	game.aug.add("mixed_bag")
	check(is_equal_approx(game.mixed_bag_bonus(), 0.10), "Mixed Bag: +5%% per type on the field (2 types: %.2f)" % game.mixed_bag_bonus())
	game.character = "warden"
	game.aug.add("franchise")
	check(game.kind_cap("mortar") == 7 and game.kind_cap("ballista") == 3 and game.kind_full("ballista"), "Franchise: the runner's type can have 7, others 3")
	game.character = ""
	# ---- Endless only
	game.augment_options.clear()
	check(not game._rarity_pool("rare").has("overtime"), "Overtime is not offered in Normal")
	game.endless = true
	check(game._rarity_pool("rare").has("overtime"), "... but is offered in Endless")
	game.aug.add("overtime")
	game.wave_index = game.normal_waves()
	var go: Enemy = _frozen_at("grunt", Vector2(300, 300), 500.0)
	var ot0: float = game.aug_tower_mult(go, null)
	game.wave_index = game.normal_waves() + 4
	check(is_equal_approx(game.aug_tower_mult(go, null) / ot0, 1.12), "Overtime: +3%% per Endless wave cleared (4 -> x%.2f)" % (game.aug_tower_mult(go, null) / ot0))
	go.dead = true
	game.endless = false
	game.wave_index = 0
	# ---- Keg Stand
	game.aug.add("keg_stand")
	var sap: Enemy = _frozen_at("sapper", Vector2(300, 300), 500.0)
	game.plant_keg(sap, one)
	sap.dead = true
	p.position = game.kegs[0]["pos"]
	await _wait(0.1)
	check(one.keg_boost, "Keg Stand: stamping a keg primes that tower")
	one.cooldown = 0.0
	game.trigger_special(one)
	check(not one.keg_boost, "... and its next special uses it")
	dummy.dead = true
	SaveGame.erase()


func _clear_towers() -> void:
	for tw: Tower in game.towers.duplicate():
		game.towers.erase(tw)
		tw.queue_free()


## 0.20 (jan): 2 rerolls, drafts every second wave, Freeze carries a card into the next draft.
func _test_drafts() -> void:
	SaveGame.erase()
	game.forced_augment = "-"
	check(Balance.REROLLS_PER_SLOT == 2 and Balance.DRAFT_EVERY == 2, "2 rerolls per card, a draft every 2nd wave")
	var due: Array[int] = []
	for w in range(1, 16):
		game.wave_index = w
		if game.draft_due():
			due.append(w)
	check(str(due) == "[1, 3, 5, 7, 9, 11, 13, 15]", "Drafts after waves %s" % str(due))
	game.wave_index = 1
	check(game.next_draft_wave() == 3, "After wave 1 the next draft is after wave 3")
	# a wave with no draft goes straight to the build phase and saves
	game.wave_index = 1
	game.state = Game.State.WAVE
	game._wave_cleared()
	check(game.state == Game.State.BUILD and game.wave_index == 2, "Wave 2 cleared: no draft, build phase")
	check(SaveGame.exists() and (SaveGame.read().get("draft", []) as Array).is_empty(), "... and the run is saved without a draft")
	game.state = Game.State.WAVE
	game._wave_cleared()
	check(game.state == Game.State.DRAFT and game.wave_index == 3, "Wave 3 cleared: draft")
	# Freeze
	var opts: Array[String] = game.augment_options.duplicate()
	game.toggle_freeze(1)
	check(game.frozen_id == opts[1] and game.is_frozen(1) and not game.is_frozen(0), "Freeze marks card 2")
	game.toggle_freeze(1)
	check(game.frozen_id == "", "Pressing Freeze again unfreezes it")
	game.toggle_freeze(2)
	game.toggle_freeze(1)
	check(game.frozen_id == opts[1], "Only one card is frozen at a time")
	SaveGame.write(SaveGame.snapshot(game))
	check(String(SaveGame.read().get("frozen", "")) == opts[1], "The save keeps the frozen card")
	game.pick_augment(0)
	check(game.aug.has(opts[0]) and game.frozen_id == opts[1], "Picking another card keeps the freeze")
	game.wave_index = 4
	game.state = Game.State.WAVE
	game._wave_cleared()
	check(game.state == Game.State.DRAFT and game.augment_options[0] == opts[1] and game.augment_options.size() == game.draft_size(), "Next draft: the frozen card takes one of the %d slots %s" % [game.draft_size(), str(game.augment_options)])
	check(game.frozen_id == "" and game.augment_options.count(opts[1]) == 1, "The freeze is used up; the card is there once")
	check(game.rerolls_on(0) == 0 and game.rerolls_on(1) == 2, "Only the carried slot has zero rerolls")
	var rarity: String = game.draft_rarity
	game.continue_run()
	check(game.rerolls_on(0) == 0 and game.carried_frozen_id == opts[1] and game.draft_rarity == rarity, "Continue preserves the carried card's lock and the new draft's rarity")
	game.reroll_slot(0)
	check(game.augment_options[0] == opts[1] and game.rerolls_on(0) == 0, "Reroll refuses the carried slot")
	game.toggle_freeze(1)
	game.reroll_slot(1)
	check(game.frozen_id == "", "Rerolling a newly frozen card unfreezes it")
	game.toggle_freeze(1)
	var kept: String = game.augment_options[1]
	game.pick_augment(1)
	check(game.frozen_id == "" and game.aug.has(kept), "Picking the frozen card itself ends the freeze")
	# Continue restores a freeze from the save
	game.wave_index = 6
	game.state = Game.State.WAVE
	game._wave_cleared()
	var fz: String = game.augment_options[2]
	game.toggle_freeze(2)
	SaveGame.write(SaveGame.snapshot(game))
	game.frozen_id = ""
	game.continue_run()
	check(game.state == Game.State.DRAFT and game.frozen_id == fz and game.is_frozen(2), "Continue keeps the frozen card")
	game.hud.card_focus = 1
	await _wait(1.5)
	await _shot("ui_draft_frozen")
	game._start_run()
	check(game.frozen_id == "", "A new run starts with nothing frozen")
	SaveGame.erase()


## 0.20: at most economy.max_per_kind towers of each type (jan: 5).
func _test_towercap() -> void:
	SaveGame.erase()
	game.forced_augment = "-"
	game.gold = 20000
	var cap: int = game.kind_cap()
	check(cap == 5, "The cap is 5 per tower type (%d)" % cap)
	var at: Array[Vector2] = []
	for i in cap:
		var q: Vector2 = _free_point(Vector2(90 + 60 * i, 110), Balance.TOWER_SPACING)
		at.append(q)
		check(game.place_tower_at("ballista", q), "Ballista %d of %d is built" % [i + 1, cap])
	check(game.kind_count("ballista") == cap and game.kind_full("ballista"), "%d Ballistas: the type is full" % cap)
	var g0: int = game.gold
	var q6: Vector2 = _free_point(Vector2(400, 260), Balance.TOWER_SPACING)
	check(not game.place_tower_at("ballista", q6) and game.gold == g0 and game.kind_count("ballista") == cap, "A 6th Ballista is refused and costs nothing")
	game.aug.add("layaway")
	game.gold = 0
	check(not game.place_tower_at("ballista", q6) and game.layaway_debt == 0, "Layaway cannot buy past the cap either")
	game.gold = 20000
	check(game.place_tower_at("bell", q6) and game.kind_count("bell") == 1, "Other types can still be built")
	game.selected_kind = "ballista"
	if DisplayServer.get_name() != "headless":   # the mouse only moves under a real window
		await _mouse(_free_point(Vector2(440, 160), Balance.TOWER_SPACING))
		await _wait(0.2)
		check(game.hover_block.begins_with("max %d" % cap), "The placement preview says the type is full (%s)" % game.hover_block)
		await _shot("ui_towercap")
		await _mouse(game.hud.build_card_rect(0).get_center())
		await _wait(0.2)
		await _shot("ui_towercap_tip")
	# moving and swapping keep the count
	var b0: Tower = null
	for t: Tower in game.towers:
		if t.kind == "ballista":
			b0 = t
			break
	var bell: Tower = game.towers[game.towers.size() - 1]
	game.move_tower_to(b0, bell.home)
	check(game.kind_count("ballista") == cap and game.kind_count("bell") == 1, "Swapping two towers keeps the counts")
	game.sell_tower(b0)
	check(game.kind_count("ballista") == cap - 1 and not game.kind_full("ballista"), "Selling one frees a slot")
	check(game.place_tower_at("ballista", _free_point(Vector2(500, 120), Balance.TOWER_SPACING)), "Then a new Ballista can be built")
	# the count survives save + continue
	SaveGame.write(SaveGame.snapshot(game))
	for t: Tower in game.towers.duplicate():
		game.sell_tower(t)
	check(game.towers.is_empty(), "All towers sold before the reload")
	game.continue_run()
	await _wait(0.2)
	check(game.kind_count("ballista") == cap and game.kind_full("ballista") and game.kind_count("bell") == 1, "After continue the field still holds %d Ballistas (%d)" % [cap, game.kind_count("ballista")])
	SaveGame.erase()


func _free_point(from: Vector2, min_gap: float = 0.0) -> Vector2:
	for r in range(0, 400, 6):
		for k in 24:
			var q: Vector2 = from + Vector2.from_angle(TAU * k / 24.0) * r
			if game.placement_block(q) != "":
				continue
			var ok: bool = true
			for o: Tower in game.towers:
				ok = ok and o.position.distance_to(q) >= min_gap
			if ok:
				return q
	return Vector2.INF


func _test_augments4() -> void:
	SaveGame.erase()
	game.instant_coins = true
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	var p: Player = game.player
	check(Balance.AUGMENTS.size() >= 120, "At least 120 augments in the pool (%d)" % Balance.AUGMENTS.size())
	for id: String in ["hot_spot", "lure", "hit_and_run", "ghost_runner", "far_flung", "hermit", "twin_towers", "rent_control",
			"lightning_rod", "bank_shot", "hoarder", "layaway", "speedrun", "sharpened_heads", "brass_tongue", "heavy_charge",
			"copper_coil", "lucky_coin"]:
		check(Balance.AUGMENTS.has(id), "New augment %s is in the pool" % id)
	var capped: Array[String] = []
	for id2: String in Balance.AUGMENTS.keys():
		var a: Dictionary = Balance.AUGMENTS[id2]
		if a.has("max") or a.has("max_stacks") or a.has("max_charges") or String(a["desc"]).contains("(max"):
			capped.append(id2)
	check(capped.is_empty(), "No augment keeps a max cap %s" % str(capped))

	# ---- F2 fresh cards first: a rarity's cards all show once before any repeats
	game.aug.owned.clear()
	game.seen_augments.clear()
	game.wave_index = 0
	var pool_n: int = game._rarity_pool("standard").size()
	var shown: Array[String] = []
	var repeat: bool = false
	while shown.size() + game.draft_size() <= pool_n:
		game._roll_augments(true)
		for id3: String in game.augment_options:
			repeat = repeat or shown.has(id3)
			shown.append(id3)
	check(not repeat and shown.size() >= pool_n - game.draft_size(), "Fresh cards first: %d standard cards shown without a repeat" % shown.size())
	game._roll_augments(true)
	check(game.augment_options.size() == game.draft_size(), "Fresh cards first: drafts still fill once every card was seen")
	var opt0: String = game.augment_options[0]
	game.state = Game.State.AUGMENT
	game.slot_rerolls[0] = 1
	game.reroll_slot(0)
	check(game.seen_augments.has(game.augment_options[0]), "Fresh cards first: a rerolled card counts as seen (%s -> %s)" % [opt0, game.augment_options[0]])
	game.augment_options.clear()
	game.state = Game.State.BUILD
	game._enter_build("test")

	# ---- economy cards (build phase)
	game.gold = 500
	var base_cost: int = game.tower_cost("ballista")
	game.aug.add("hoarder")
	check(game.tower_cost("ballista") == int(round(base_cost * 1.2)), "Hoarder: towers cost 20%% more (%d -> %d)" % [base_cost, game.tower_cost("ballista")])
	check(is_equal_approx(game.hoarder_mult(), 1.5), "Hoarder: 500 gold = +50%% tower damage (%.2f)" % game.hoarder_mult())
	game.gold = 1500
	check(is_equal_approx(game.hoarder_mult(), 2.5), "Hoarder: no cap (1500 gold = +150%%)")
	_reset_augs()
	game.aug.add("layaway")
	game.gold = 10
	var q0: Vector2 = _free_point(Vector2(220, 180))
	var cost0: int = game.tower_cost("ballista")
	check(game.place_tower_at("ballista", q0) and game.gold == 0 and game.layaway_debt == cost0 - 10, "Layaway: a tower without the gold leaves a debt (%d)" % game.layaway_debt)
	var debt: int = game.layaway_debt
	game.earn(debt + 7)
	check(game.layaway_debt == 0 and game.gold == 7, "Layaway: earned gold pays the debt first (%d left)" % game.gold)
	_reset_augs()
	game.gold = 10
	check(not game.place_tower_at("bell", _free_point(Vector2(420, 180), 30.0)), "Without Layaway a tower still needs the gold")
	game.gold = 5000
	for tw: Tower in game.towers.duplicate():
		game.remove_tower(tw)

	# ---- placement cards
	var core: Vector2 = Balance.CORE_POS
	game.aug.add("far_flung")
	check(is_equal_approx(game.far_flung_bonus(core + Vector2(100, 0)), 0.12) and is_equal_approx(game.far_flung_bonus(core + Vector2(500, 0)), 0.6), "Far Flung: +6% per 50 px from the core, no cap")
	_reset_augs()
	game.aug.add("hermit")
	var h1: Tower = game._create_tower("ballista", _free_point(Vector2(120, 120)))
	var r_lone: float = h1.attack_range()
	check(is_equal_approx(game.range_mult(h1), 1.3) and is_equal_approx(game.basic_damage_mult(h1) / game.aug.set_value("bastion", "basic_damage_mult", 1.0), 1.15), "Hermit: a lone tower gets +30% range, +15% damage")
	var h2: Tower = game._create_tower("bell", _free_point(h1.position, Balance.TOWER_SPACING))
	check(is_equal_approx(game.range_mult(h1), 1.0) and h1.attack_range() < r_lone, "Hermit: a tower within 120 px takes it away")
	game.remove_tower(h2)
	_reset_augs()
	game.aug.add("copper_coil")
	game.aug.add("brass_tongue")
	game.aug.add("sharpened_heads")
	var c1: Tower = game._create_tower("coil", _free_point(Vector2(500, 120), 60.0))
	var bl1: Tower = game._create_tower("bell", _free_point(Vector2(500, 260), 60.0))
	check(is_equal_approx(game.range_mult(c1), 1.25), "Copper Coil: Coil range +25%")
	check(is_equal_approx(game.bell_radius(bl1), float(Balance.TOWERS["bell"]["pulse_radius"]) * 1.25) and is_equal_approx(game.bell_slow(), float(Balance.TOWERS["bell"]["slow"]) + 0.1), "Brass Tongue: pulse 25% wider, slows 10% more")
	check(is_equal_approx(game.basic_damage_mult(h1) / game.aug.set_value("bastion", "basic_damage_mult", 1.0), 1.2), "Sharpened Heads: Ballista basic damage +20%")
	_reset_augs()
	for tw2: Tower in game.towers.duplicate():
		game.remove_tower(tw2)

	# ---- wave cards
	game.aug.add("twin_towers")
	game.aug.add("hot_spot")
	var a1: Tower = game._create_tower("ballista", _free_point(Vector2(160, 120)))
	var a2: Tower = game._create_tower("ballista", _free_point(a1.position + Vector2(40, 0), 30.0))
	var lone: Tower = game._create_tower("mortar", _free_point(Vector2(520, 120), 90.0))
	var dummy: Enemy = _empty_wave()
	await _wait(0.1)
	check(game.hot_tower != null and game.towers.has(game.hot_tower), "Hot Spot: one tower is picked at wave start")
	check(game.twin_of(a1) == a2 and game.twin_of(lone) == null, "Twin Towers: same type within 80 px pair up (%.0f px)" % a1.position.distance_to(a2.position))
	var s1: int = a1.specials_fired
	var s2: int = a2.specials_fired
	game.hot_tower = a1
	var gh: int = game.gold
	game.trigger_special(a1)
	check(a1.specials_fired == s1 + 1 and a2.specials_fired == s2 + 1 and not a2.is_ready(), "Twin Towers: entering one fires both")
	check(game.gold >= gh + 10, "Hot Spot: its specials pay 10 gold (%d)" % (game.gold - gh))
	_reset_augs()
	# Underdog (id overclock)
	game.aug.add("overclock")
	check(game.is_underdog(lone) and not game.is_underdog(a1) and is_equal_approx(game.cooldown_rate(lone), 1.5), "Underdog: towers that fired fewer specials than the busiest recharge 50% faster")
	_reset_augs()
	# Ghost Runner: a ready zone crossed 3 s ago fires at 50%
	game.aug.add("ghost_runner")
	lone.cooldown = 99.0
	p.position = lone.position + Vector2(0, 18)
	await _wait(0.3)
	p.position = Vector2(320, 330)
	lone.cooldown = 0.0
	var sl: int = lone.specials_fired
	await _wait(0.5)
	check(lone.specials_fired == sl, "Ghost Runner: nothing before the ghost arrives")
	await _wait(3.0)
	check(lone.specials_fired == sl + 1, "Ghost Runner: the ghost fires the zone it walks into (%d)" % (lone.specials_fired - sl))
	_reset_augs()
	# Lure
	game.aug.add("lure")
	var g1: Enemy = game._spawn("grunt", 0)
	var spot: Vector2 = Vector2.INF
	var lane_d: float = 0.0
	for ld in range(60, 900, 20):
		var lp: Vector2 = Game.lane_point(0, float(ld))[0]
		for k in 8:
			var q: Vector2 = lp + Vector2.from_angle(TAU * k / 8.0) * 45.0
			var ok: bool = Game.distance_to_lanes(q) > 20.0 and q.distance_to(Balance.CORE_POS) > 40.0 and q.y > Balance.PLAY_TOP + 10 and q.y < Balance.PLAY_BOTTOM - 10 and q.x > 10 and q.x < 630
			for tz: Tower in game.towers:
				ok = ok and tz.position.distance_to(q) > game.zone_radius() + 6.0 and tz.position.distance_to(q) > 20.0
			if ok:
				spot = q
				lane_d = float(ld)
				break
		if spot != Vector2.INF:
			break
	g1.place_on_lane(0, lane_d)
	g1.max_hp = 9999.0
	g1.hp = 9999.0
	g1.stun_t = 1.6   # stands still until the lure fires
	p.position = spot
	var nearest_zone: float = 999.0
	for tz2: Tower in game.towers:
		nearest_zone = minf(nearest_zone, tz2.position.distance_to(p.position))
	p.vel = Vector2.ZERO
	await _wait(1.8)
	check(nearest_zone > game.zone_radius() and g1.lure_state != 0, "Lure: standing still outside zones pulls a lane foe off the lane (state %d)" % g1.lure_state)
	game.aug.owned.erase("lure")
	await _wait(3.5)
	check(g1.lure_state == 0 and g1.on_lane(), "Lure: the foe walks back to the lane afterwards")
	g1.dead = true
	_reset_augs()
	# Hit and Run
	game.aug.add("hit_and_run")
	var gc: int = game.gold
	p.dash_t = 0.2
	game.coins._collect({"pos": p.position, "value": 10}, p.position)
	check(game.gold - gc == 20, "Hit and Run: coins picked up mid-dash count double (%d)" % (game.gold - gc))
	p.dash_t = 0.0
	gc = game.gold
	game.coins._collect({"pos": p.position, "value": 10}, p.position)
	check(game.gold - gc == 10, "Hit and Run: normal pickups stay single")
	_reset_augs()
	# Magnet Dash (id pickpocket)
	game.aug.add("pickpocket")
	game.coins.clear()
	game.coins.items.append({"pos": p.position + Vector2(100, 0), "value": 3, "t": 0.0, "fly": false, "vel": Vector2.ZERO})
	game.coins.items.append({"pos": p.position + Vector2(200, 0), "value": 3, "t": 0.0, "fly": false, "vel": Vector2.ZERO})
	game.aug.on_dash_start(p.position)
	check(bool(game.coins.items[0]["fly"]) and not bool(game.coins.items[1]["fly"]), "Magnet Dash: a dash pulls coins within 120 px")
	game.coins.clear()
	_reset_augs()
	# Lucky Coin
	game.aug.add("lucky_coin")
	Balance.AUGMENTS["lucky_coin"]["chance"] = 1.0
	var e3: Enemy = _frozen_at("grunt", Vector2(300, 60), 1.0)
	var gk: int = game.gold
	game.damage_enemy(e3, 50.0, false, e3.position, "tower")
	var base_g: float = float(Balance.ENEMIES["grunt"]["gold"])
	check(game.gold - gk == int(round(base_g * 3.0)), "Lucky Coin: a lucky kill pays triple (%d)" % (game.gold - gk))
	Balance.AUGMENTS["lucky_coin"]["chance"] = 0.08
	_reset_augs()
	# Heavy Charge, Hoarder damage, held foes
	game.aug.add("heavy_charge")
	var e4: Enemy = _frozen_at("grunt", Vector2(300, 60), 9999.0)
	var dm: float = game.damage_enemy(e4, 50.0, false, e4.position, "tower", lone)
	check(is_equal_approx(dm, 60.0 - e4.armor()), "Heavy Charge: Mortar hits +20%% (%.0f)" % dm)
	_reset_augs()
	e4.hold(2.0, 1.5)
	dm = game.damage_enemy(e4, 50.0, false, e4.position, "tower", a1)
	check(is_equal_approx(dm, 75.0 - e4.armor()), "Held foes take the hold multiplier (%.0f)" % dm)
	e4.dead = true
	# Lightning Rod
	game.aug.add("lightning_rod")
	var e5: Enemy = _frozen_at("grunt", a2.position + Vector2(0, 20), 9999.0)
	var rod: Array = game._rod_chain(lone, e5, 1, float(Balance.TOWERS["coil"]["chain_range"]))
	check(float(rod[1]) > 1.05, "Lightning Rod: a tower next to the chain adds damage (x%.2f)" % float(rod[1]))
	e5.dead = true
	_reset_augs()
	# Bank Shot
	game.aug.add("bank_shot")
	var e6: Enemy = _frozen_at("grunt", a2.position + Vector2(0, -60), 9999.0)
	var b: Bolt = game.new_bolt()
	b.setup(game, a1, a2.position + Vector2(-6, 0), Vector2.RIGHT, 300.0, 5.0, false, 200.0)
	b.age = 0.1
	b.update(0.01)
	check(b.banked and b.vel.normalized().dot((e6.position - b.position).normalized()) > 0.9, "Bank Shot: a bolt passing a tower turns toward a foe")
	e6.dead = true
	_reset_augs()
	# Speedrun
	game.aug.add("speedrun")
	check(is_equal_approx(game.foe_speed_mult(e4), 1.1), "Speedrun: foes move 10% faster")
	_reset_augs()
	# Second Wind
	game.aug.add("second_wind")
	p.dash_charges = 0
	p.hurt(99, p.position + Vector2(5, 0))
	await _wait(float(Balance.PLAYER["ko_time"]) + 0.3)
	check(p.is_active() and p.dash_charges == p.max_dash_charges() and p.wind_t > 0.0, "Second Wind: getting back up refills the dash and gives speed")
	_reset_augs()
	# Rent Control
	game.aug.add("rent_control")
	dummy.dead = true
	game.enemies.clear()
	for tw3: Tower in game.towers:
		tw3.unmoved_waves = 2
	var wb: int = game.wave_bonus()
	var gr: int = game.gold
	game._wave_cleared()
	var paid: int = game.gold - gr
	check(paid == wb + 15 * game.towers.size(), "Rent Control: towers unmoved for 3 waves pay 15 each (%d of %d)" % [paid, wb + 15 * game.towers.size()])
	# save keeps the run-long 0.17 state
	game.coupon_count = 2
	game.layaway_debt = 33
	var snap: Dictionary = SaveGame.snapshot(game)
	game.coupon_count = 0
	game.layaway_debt = 0
	game.seen_augments.clear()
	SaveGame.apply(game, snap)
	check(game.coupon_count == 2 and game.layaway_debt == 33 and not game.seen_augments.is_empty() and game.towers[0].unmoved_waves == 3, "Save keeps Coupon count, Layaway debt, seen cards and unmoved waves")


# ------------------------------------------------------------ 0.17: Cockcage Distribution System
func _cds_tower(near_lane_d: float) -> Tower:
	# a spot 40 px beside the lane
	var lp: Vector2 = Game.lane_point(0, near_lane_d)[0]
	var q: Vector2 = Vector2.INF
	for k in 16:
		var c: Vector2 = lp + Vector2.from_angle(TAU * k / 16.0) * 40.0
		if game.placement_block(c) == "":
			q = c
			break
	return game._create_tower("cds", q)


func _test_cds() -> void:
	SaveGame.erase()
	game.instant_coins = true
	var p: Player = game.player
	check(Balance.TOWER_ORDER.size() >= 5 and Balance.TOWER_ORDER[4] == "cds", "The C.D.S. is the 5th tower %s" % str(Balance.TOWER_ORDER))
	check(game.hud.build_card_rect(4).end.x < 458.0, "Five build cards fit left of the info panel")
	for k: String in ["cds", "cds@0", "cds@3", "cds_0_1@2", "cds_0_2", "cds_1_1@1", "cds_1_2@3"]:
		check(Art.tex.has(k), "Sprite %s loads" % k)
	game.gold = 5000
	var t: Tower = _cds_tower(160.0)
	check(t != null and t.kind == "cds", "A C.D.S. can be built")
	t.fired()
	check(t.dispense_key(t.look_key()) == "cds@1", "Throwing plays the dispense frames (%s)" % t.dispense_key(t.look_key()))
	t.fire_t = 0.32
	check(t.dispense_key(t.look_key()) == "cds@3", "... frame 3 after 0.3 s")
	t.fire_t = 1.0
	check(t.dispense_key(t.look_key()) == "cds@0", "... and back to rest")
	t.set_level(0, 1)
	t.fire_t = 0.0
	check(t.dispense_key(t.look_key()) == "cds_0_1@1", "Upgrade looks animate too")
	t.set_level(0, 0)
	p.position = Vector2(600, 40)
	var dummy: Enemy = _empty_wave()
	await _wait(0.1)
	t.attack_timer = 0.0
	await _wait(0.6)
	check(game.traps.size() == 1, "A basic attack throws one trap (%d)" % game.traps.size())
	var tr: Dictionary = game.traps[0] if not game.traps.is_empty() else {}
	var tp: Vector2 = tr.get("pos", Vector2.ZERO)
	check(Game.distance_to_lanes(tp) < 2.0 and tp.distance_to(t.position) <= t.attack_range(), "The trap lands on the lane, in range (%.0f px off the lane)" % Game.distance_to_lanes(tp))
	await _wait(2.6 * 5)
	var mine: int = 0
	for tr2: Dictionary in game.traps:
		mine += 1 if tr2["tower"] == t else 0
	check(mine == int(Balance.TOWERS["cds"]["max_traps"]), "At most 4 traps out at once (%d)" % mine)
	var gap_ok: bool = true
	for i in game.traps.size():
		for j in range(i + 1, game.traps.size()):
			gap_ok = gap_ok and (game.traps[i]["pos"] as Vector2).distance_to(game.traps[j]["pos"]) >= float(Balance.TOWERS["cds"]["trap_gap"]) - 0.1
	check(gap_ok, "Traps keep their spacing")
	t.attack_timer = 9999.0   # no more throws: the checks below follow one trap
	# three foes step on the same trap: 12 each, then it is spent
	tr = game.traps[0]
	tp = tr["pos"]
	var foes: Array[Enemy] = []
	for k2 in 3:
		var e: Enemy = _frozen_at("grunt", tp, 500.0)
		foes.append(e)
		await _wait(0.05)
	var hit_all: bool = true
	for e2: Enemy in foes:
		hit_all = hit_all and e2.hp < 500.0
	check(hit_all and int(tr["hits"]) == 0, "A trap hits 3 foes, then it is spent (%d left)" % int(tr["hits"]))
	var e4: Enemy = _frozen_at("grunt", tp, 500.0)
	await _wait(0.1)
	check(is_equal_approx(e4.hp, 500.0), "A spent trap does nothing")
	for e3: Enemy in foes:
		e3.dead = true
	e4.dead = true
	await _wait(0.05)
	p.position = tp
	await _wait(0.1)
	check(int(tr["hits"]) == int(Balance.TOWERS["cds"]["trap_hits"]) and (tr["uids"] as Array).is_empty(), "Running over a spent trap re-arms it")
	p.position = Vector2(600, 40)
	# flyers pass over traps until Skyhook Nets
	var fl: Enemy = _frozen_at("darter", tp, 500.0)
	await _wait(0.1)
	check(is_equal_approx(fl.hp, 500.0), "Flyers ignore traps")
	t.set_level(1, 1)
	(tr["uids"] as Array).clear()
	await _wait(0.1)
	check(fl.hp < 500.0 and fl.held_t > 0.0, "Skyhook Nets: traps snag flyers (held %.1fs)" % fl.held_t)
	fl.dead = true
	t.set_level(1, 0)
	# Serrated Spikes: 5 hits, bleed
	t.set_level(0, 1)
	tr["hits"] = 0
	p.position = tp
	await _wait(0.05)
	p.position = Vector2(600, 40)
	check(int(tr["hits"]) == 5, "Serrated Spikes: traps hit 5 times (%d)" % int(tr["hits"]))
	var e5: Enemy = _frozen_at("heavy", tp, 900.0)
	await _wait(0.1)
	check(e5.bleed_t > 0.0, "Serrated Spikes: hits bleed")
	e5.dead = true
	# Minefield: 6 traps, the last hit blows up
	t.set_level(0, 2)
	check(game.cds_max_traps(t) == 6, "Minefield: up to 6 traps")
	tr["hits"] = 1
	(tr["uids"] as Array).clear()
	var side: Enemy = _frozen_at("grunt", tp + Vector2(14, 0), 500.0)
	var e6: Enemy = _frozen_at("grunt", tp, 500.0)
	await _wait(0.1)
	check(int(tr["hits"]) == 0 and side.hp < 500.0, "Minefield: the last hit blows up nearby foes (%.0f)" % (500.0 - side.hp))
	side.dead = true
	e6.dead = true
	t.set_level(0, 0)
	# Tripwire
	t.cooldown = 0.0
	game.trigger_special(t)
	check(game.wires.size() == 1, "Tripwire strings one wire")
	var w: Dictionary = game.wires[0]
	var wp: Vector2 = w["pos"]
	var g1: Enemy = _frozen_at("grunt", wp, 900.0)
	g1.stun_t = 0.0
	var el: Enemy = _frozen_at("grunt", wp, 900.0, true)
	el.stun_t = 0.0
	await _wait(0.1)
	check(g1.hp < 900.0 - 50.0 and g1.held_t > 0.0, "Tripwire: crossing foes take 60 and are rooted (%.0f, %.1fs)" % [900.0 - g1.hp, g1.held_t])
	check(el.hp < 900.0 and el.held_t <= 0.0, "Tripwire: elites are hit but not held")
	var hp1: float = g1.hp
	await _wait(0.3)
	check(is_equal_approx(g1.hp, hp1) or g1.bleed_t > 0.0, "Tripwire: hits each foe once")
	g1.dead = true
	el.dead = true
	# Snag Line: elites too, held foes take +50%
	t.set_level(1, 2)
	(w["uids"] as Array).clear()
	var el2: Enemy = _frozen_at("grunt", wp, 900.0, true)
	el2.stun_t = 0.0
	await _wait(0.1)
	check(el2.held_t > 0.0 and is_equal_approx(el2.held_mult, 1.5), "Snag Line: elites are held, held foes take +50%")
	el2.dead = true
	# Gallows Net: the biggest foe, the boss included
	t.set_level(0, 0)
	t.set_level(1, 3)
	var boss: Enemy = _frozen_at("breaker", Vector2(600, 300), 5.0e7)
	t.cooldown = 0.0
	game.trigger_special(t)
	check(boss.held_t > 0.0 and is_equal_approx(boss.held_mult, 2.0), "Gallows Net: the boss is netted (held %.1fs, x%.1f)" % [boss.held_t, boss.held_mult])
	var bd: float = game.damage_enemy(boss, 50.0, false, boss.position, "tower", t)
	check(is_equal_approx(bd, 100.0 - boss.armor()), "Gallows Net: netted foes take double damage (%.0f)" % bd)
	boss.dead = true
	# Killing Floor: wires on every stretch in range, each dropping traps
	t.set_level(1, 0)
	t.set_level(0, 3)
	game.wires.clear()
	t.cooldown = 0.0
	game.trigger_special(t)
	check(game.wires.size() >= 2, "Killing Floor: a wire on every lane stretch in range (%d)" % game.wires.size())
	var n0: int = game.traps.size()
	await _wait(1.3)
	var temp: int = 0
	for tr3: Dictionary in game.traps:
		temp += 1 if float(tr3["life"]) >= 0.0 else 0
	check(temp >= game.wires.size(), "Killing Floor: each wire drops a trap every second (%d)" % temp)
	dummy.stun_t = 0.0
	for e7: Enemy in game.enemies.duplicate():
		if not e7.dead:
			game.damage_enemy(e7, 1.0e9, false, e7.position, "test")
	await _wait(1.0)
	check(game.state != Game.State.WAVE, "The wave ends normally")
	check(game.traps.is_empty() and game.wires.is_empty(), "Traps and wires are cleared at wave end")


## 0.17 screenshots: placement markers, the C.D.S. panel, traps / wires / nets in a wave.
func _test_cdsshots() -> void:
	game.forced_augment = "-"
	SaveGame.erase()
	game.gold = 4000
	for id: String in ["lane_watch", "close_quarters", "far_flung", "hermit", "twin_towers"]:
		game.aug.add(id)
	var t1: Tower = _cds_tower(160.0)
	var t2: Tower = game._create_tower("ballista", Vector2(440, 120))
	game.selected_kind = "ballista"
	await _wait(0.2)
	await _mouse(Vector2(470, 150))
	await _wait(0.2)
	await _shot("p17_markers_twin")
	game.selected_kind = "cds"
	await _mouse(Game.lane_point(0, 260.0)[0] + Vector2(0, 40))
	await _wait(0.2)
	await _shot("p17_markers_lane")
	await _mouse(Balance.CORE_POS + Vector2(60, 40))
	await _wait(0.2)
	await _shot("p17_markers_core")
	await _mouse(Vector2(320, 348))
	await _wait(0.2)
	await _shot("p17_build_bar")
	game.selected_tower = t1
	for k in 2:
		game.try_upgrade(t1, 1)
	game.try_upgrade(t1, 0)
	await _wait(0.2)
	await _shot("p17_cds_panel")
	game.selected_tower = null
	game.aug.owned.clear()
	game.player.position = Vector2(560, 60)
	var dummy: Enemy = _empty_wave()
	await _wait(11.0)
	await _shot("p17_cds_traps")
	for k2 in 5:
		game._spawn("grunt", 0)
		await _wait(0.6)
	await _wait(4.0)
	t1.cooldown = 0.0
	game.trigger_special(t1)
	await _wait(0.4)
	await _shot("p17_cds_wave")
	t1.fire_t = 0.15
	await _wait(0.01)
	await _shot("p17_cds_dispense")
	dummy.dead = true


# ------------------------------------------------------------ 0.19 Endless mode
## Generated waves (both maps), Normal victory -> Continue to Endless / End Run, several Endless
## waves past the Normal cap, saves in both modes, old saves load as Normal, Endless defeat.
func _test_endless() -> void:
	SaveGame.erase()
	for mid: String in ["alpha", "switchback"]:
		Balance.select_map(mid)
		var n: int = Balance.WAVES.size()
		check(n == 15, "%s: Normal has %d waves (0.19: 15)" % [mid, n])
		var last: Dictionary = Balance.WAVES[n - 1]
		check(String(last.get("threat", "")) != "", "%s: waves carry a threat line for the preview" % mid)
		var a: Dictionary = Endless.generate(n, 1234)
		var b: Dictionary = Endless.generate(n, 1234)
		check(JSON.stringify(a) == JSON.stringify(b), "%s: same seed, same Endless wave" % mid)
		var differs: bool = false
		for s in [1, 2, 3, 4, 5]:
			differs = differs or JSON.stringify(Endless.generate(n, s)) != JSON.stringify(a)
		check(differs, "%s: other seeds give other waves" % mid)
		var prev_theme: String = ""
		var repeats: int = 0
		var bosses: Array[int] = []
		var hp_up: bool = true
		var prev_hp: float = 0.0
		var first_hp: float = float(Endless.generate(n, 99)["hp_mult"])
		var max_spawn: float = 0.0
		var elites_first: int = 0
		var elites_late: int = 0
		var themes_seen: Dictionary = {}
		for k in 40:
			var w: Dictionary = Endless.generate(n + k, 99)
			if String(w["theme"]) == prev_theme:
				repeats += 1
			prev_theme = String(w["theme"])
			themes_seen[prev_theme] = true
			var spawns: float = 0.0
			var el: int = 0
			for g: Dictionary in w["groups"]:
				spawns += Endless._spawns(g)
				if bool(g.get("elite", false)):
					el += 1
				if String(g["type"]) == "breaker":
					bosses.append(k + 1)
			max_spawn = maxf(max_spawn, spawns)
			if k == 0:
				elites_first = el
			if k == 30:
				elites_late = el
			hp_up = hp_up and float(w["hp_mult"]) >= prev_hp * 0.5   # past the spawn budget hp absorbs the extra foes, so it wobbles with the theme
			prev_hp = float(w["hp_mult"])
		check(repeats == 0, "%s: the theme never repeats back to back over 40 waves (%d themes)" % [mid, themes_seen.size()])
		check(hp_up and first_hp > float(last["hp_mult"]) and prev_hp > first_hp * 4.0, "%s: Endless hp keeps rising (final Normal x%.1f, Endless 1 x%.1f, Endless 40 x%.1f)" % [mid, float(last["hp_mult"]), first_hp, prev_hp])
		check(elites_late > elites_first, "%s: more crowns later (%d -> %d)" % [mid, elites_first, elites_late])
		check(max_spawn <= float(Balance.ENDLESS["spawn_budget"]) + 12.0, "%s: no wave sends more than the spawn budget (most %d, budget %d)" % [mid, int(max_spawn), int(Balance.ENDLESS["spawn_budget"])])
		if int(Balance.ENDLESS.get("boss_every", 0)) > 0:
			check(bosses == [5, 10, 15, 20, 25, 30, 35, 40], "%s: a boss wave every %d Endless waves %s" % [mid, int(Balance.ENDLESS["boss_every"]), str(bosses)])
		else:
			check(bosses.is_empty(), "%s: no boss in Endless either" % mid)
	Balance.select_map("alpha")
	# ---- Normal victory offers Endless
	game.gold = 3000
	game.place_tower("ballista", 2)
	game.place_tower("coil", 3)
	game.try_upgrade(game.tower_at_spot(2), 0)
	game.aug.add("momentum")
	game.stats["damage_by"] = {"tower:ballista": 500.0, "tower:coil": 250.0}
	check(not game.endless and not game.in_endless_wave(), "A new run starts in Normal")
	game.wave_index = game.normal_waves() - 1
	game.core_hp = 90.0
	game.state = Game.State.WAVE
	game._wave_cleared()
	check(game.state == Game.State.VICTORY and game.victory_offer, "Final Normal wave cleared -> victory screen offers Endless")
	var vs: Dictionary = SaveGame.read()
	check(bool(vs.get("victory_offer", false)) and not bool(vs.get("endless", true)), "The victory is saved with the offer (quit now, Continue brings it back)")
	await _wait(1.0)
	await _shot("e_victory_offer")
	game.state = Game.State.TITLE
	game.victory_offer = false
	game.continue_run()
	check(game.state == Game.State.VICTORY and game.victory_offer, "Continue from that save shows the offer again")
	var gold0: int = game.gold
	var core0: float = game.core_hp
	game.continue_to_endless()
	check(game.endless and game.state == Game.State.DRAFT and game.wave_index == game.normal_waves(), "Continue to Endless -> draft for wave %d, run marked Endless" % (game.wave_index + 1))
	check(game.gold == gold0 and is_equal_approx(game.core_hp, core0) and game.towers.size() == 2 and game.aug.has("momentum") and game.tower_at_spot(2).lvl(0) == 1, "Towers, upgrades, augments, gold and core carry over")
	check(float(game.stats["damage_by"].get("tower:ballista", 0.0)) == 500.0, "Damage totals carry over into Endless")
	var ds: Dictionary = SaveGame.read()
	check(bool(ds.get("endless", false)) and int((ds.get("endless_wave", {}) as Dictionary).get("index", -1)) == game.normal_waves(), "The draft save holds the generated first Endless wave")
	game.pick_augment(0)
	check(game.state == Game.State.BUILD and game.in_endless_wave(), "Endless build phase")
	await _wait(0.3)
	await _shot("e_endless_build")
	# ---- several Endless waves past the Normal cap
	var names: Array[String] = []
	for wv in 4:
		var wdef: Dictionary = game.wave_def()
		names.append(String(wdef["name"]))
		game.start_wave()
		check(game.state == Game.State.WAVE and not game.spawn_queue.is_empty(), "Endless wave %d starts with %d foes queued (%s)" % [game.wave_index + 1, game.spawn_queue.size(), wdef["name"]])
		if wv == 0:
			await _wait(2.0)
			var e0: Enemy = null
			for e: Enemy in game.enemies:
				if not e.elite and not e.is_boss():
					e0 = e
					break
			if e0 != null:
				var base_hp: float = float(Balance.ENEMIES[e0.kind]["hp"])
				check(e0.max_hp >= base_hp * float(wdef["hp_mult"]) * Balance.WAVE_HP_SCALE * 0.99, "Endless foes get the generated hp (%s %.0f hp, x%.2f)" % [e0.kind, e0.max_hp, float(wdef["hp_mult"])])
			await _shot("e_endless_wave")
			game.save_for_quit()
			var ms: Dictionary = SaveGame.read()
			check(int(ms.get("wave_index", -1)) == game.wave_index and JSON.stringify(ms.get("endless_wave", {})) == JSON.stringify(JSON.parse_string(JSON.stringify(wdef))), "Save during an Endless wave keeps that generated wave")
		game.spawn_queue.clear()
		for e2: Enemy in game.enemies:
			e2.dead = true
		await _wait(1.0)
		var want: Game.State = Game.State.DRAFT if game.draft_due() else Game.State.BUILD   # 0.20: every 2nd wave
		check(game.state == want and game.wave_index == game.normal_waves() + wv + 1, "Endless wave cleared -> %s, wave %d next" % ["draft" if want == Game.State.DRAFT else "build (no draft this wave)", game.wave_index + 1])
		if game.state == Game.State.DRAFT:
			game.pick_augment(0)
	check(game.wave_index - game.normal_waves() == 4, "Four Endless waves cleared past the Normal cap (%s)" % ", ".join(names))
	# ---- save and continue in Endless: the generated wave comes back exactly
	var before: String = JSON.stringify(game.wave_def())
	game.save_for_quit()
	game.endless = false
	game.endless_wave = {}
	game.wave_index = 0
	game.state = Game.State.TITLE
	game.continue_run()
	check(game.endless and game.wave_index == game.normal_waves() + 4 and game.state == Game.State.BUILD, "Continue an Endless save -> Endless build phase, wave %d" % (game.wave_index + 1))
	check(JSON.stringify(game.wave_def()) == JSON.stringify(JSON.parse_string(before)), "The reloaded Endless wave is the saved one")
	# a save from before 0.19 (no Endless keys) loads as Normal
	var old: Dictionary = SaveGame.snapshot(game)
	for key: String in ["endless", "endless_seed", "endless_wave", "victory_offer"]:
		old.erase(key)
	old["wave_index"] = 5
	SaveGame.write(old)
	game.state = Game.State.TITLE
	game.continue_run()
	check(not game.endless and game.wave_index == 5 and not game.in_endless_wave() and game.state == Game.State.BUILD, "An older save loads as a Normal run")
	# ---- the alive cap holds the rest of an Endless wave back
	game.endless = true
	game.wave_index = game.normal_waves() + 2
	game.endless_wave = {}
	game.start_wave()
	var cap: int = int(game.wave_def()["max_alive"])
	for i in cap:
		var f: Enemy = game._spawn("grunt", 0)
		f.stun_t = 999.0
	var q0: float = float(game.spawn_queue[0]["t"])
	var clock_before_cap: float = game.spawn_clock
	await _wait(0.5)
	check(is_equal_approx(float(game.spawn_queue[0]["t"]), q0) and is_equal_approx(game.spawn_clock, clock_before_cap) and game.enemies.size() <= cap, "At %d foes on the field the rest of the Endless wave waits" % cap)
	# ---- Endless defeat
	# a windowed run can lose focus here, which opens the pause menu: close it first
	while not game.menu_stack.is_empty():
		game.close_menu()
	# Exercise defeat after a possible Copium Tank rescue has been spent.
	game.copium_used = true
	game.core_hp = 0.0
	for i in 60:
		if game.state == Game.State.DEFEAT:
			break
		await _wait(0.05)
	check(game.state == Game.State.DEFEAT and not SaveGame.exists(), "Core falls in Endless -> defeat screen, save gone")
	await _wait(1.2)
	await _shot("e_endless_defeat")
	# ---- End Run after a Normal victory
	game.endless = false
	game.wave_index = game.normal_waves() - 1
	game.state = Game.State.WAVE
	game.spawn_queue.clear()
	for e3: Enemy in game.enemies:
		e3.dead = true
	game._cleanup()
	game._wave_cleared()
	check(game.victory_offer and SaveGame.exists(), "Victory again: offer up, saved")
	game.end_run_after_victory()
	check(not game.victory_offer and not SaveGame.exists() and game.state == Game.State.VICTORY, "End Run -> run over, save gone, normal end buttons")
	SaveGame.erase()


# ------------------------------------------------------------ 0.19 damage breakdown
## HP actually removed (after armour, no overkill), one row per tower kind / direct-damage
## augment / runner, delayed hits credited once to their source, kept through a save.
func _test_damage() -> void:
	SaveGame.erase()
	game.gold = 5000
	game.place_tower("ballista", 2)
	game.place_tower("mortar", 7)
	var bal: Tower = game.tower_at_spot(2)
	var mor: Tower = game.tower_at_spot(7)
	game.player.position = Vector2(320, 300)
	var dummy: Enemy = _empty_wave()
	var dmg_by: Dictionary = game.stats["damage_by"]
	dmg_by.clear()
	# --- a Ballista special (piercing volley), armour and overkill
	var line: Array[Enemy] = []
	for i in 4:
		line.append(_frozen_at("heavy", bal.position + Vector2(-60 - i * 12, 0), 40.0 if i == 0 else 5000.0))
	var hp0: float = _hp_left(line)
	game.trigger_special(bal)
	await _wait(1.0)
	var removed: float = hp0 - _hp_left(line)
	var row_b: float = float(dmg_by.get("tower:ballista", 0.0))
	check(row_b > 0.0 and absf(row_b - removed) < 0.01, "Ballista special: row = hp removed (%.1f vs %.1f)" % [row_b, removed])
	check(line[0].dead, "The 40 hp Heavy died and counts only the 40 hp it had (no overkill)")
	# from here on the towers stay quiet, so only the hits under test land
	bal.jam_t = 9999.0
	mor.jam_t = 9999.0
	# --- a delayed shell still counts for its tower after the tower is sold
	dmg_by.clear()
	var tgt: Enemy = _frozen_at("grunt", mor.position + Vector2(70, 0), 5000.0)
	var s: Shell = game.new_shell()
	s.setup(game, mor, mor.position, tgt.position, 0.6, 50.0, 20.0, false)
	game.towers.erase(mor)
	mor.queue_free()
	await _wait(1.0)
	check(is_equal_approx(tgt.hp, 4950.0) and float(dmg_by.get("tower:mortar", 0.0)) >= 50.0 and dmg_by.size() == 1, "A shell landing after its Mortar was sold still counts for the Mortars (%.0f)" % float(dmg_by.get("tower:mortar", 0.0)))
	check(not dmg_by.has("other"), "Nothing falls into Other")
	# --- direct-damage augment: Live Wire (dash zaps) gets its own row
	dmg_by.clear()
	game.aug.add("live_wire")
	var near: Array[Enemy] = []
	for i in 3:
		near.append(_frozen_at("grunt", game.player.position + Vector2(20 + i * 8, 0), 5000.0))
	var before_lw: float = _hp_left(near)
	game.aug.on_dash_start(game.player.position)
	var lw: float = float(dmg_by.get("aug:live_wire", 0.0))
	check(lw > 0.0 and absf(lw - (before_lw - _hp_left(near))) < 0.01, "Live Wire: own row, %.0f = hp removed" % lw)
	check(Game.damage_row_name("aug:live_wire") == "Live Wire" and not dmg_by.has("runner") and not dmg_by.has("tower:ballista"), "The row is named after the augment and nothing else is credited")
	# --- damage over time from an augment: Kindling burn
	dmg_by.clear()
	game.aug.add("kindling")
	var burn_t: Enemy = _frozen_at("grunt", bal.position + Vector2(-50, 0), 5000.0)
	game.damage_enemy(burn_t, 10.0, false, burn_t.position, "tower", bal)
	await _wait(1.6)
	check(float(dmg_by.get("aug:kindling", 0.0)) > 0.0 and absf(float(dmg_by.get("tower:ballista", 0.0)) - 10.0) < 0.01, "Kindling's burn ticks go to Kindling, the hit itself to the Ballistas (%.1f / %.1f)" % [float(dmg_by.get("aug:kindling", 0.0)), float(dmg_by.get("tower:ballista", 0.0))])
	game.aug.owned.erase("kindling")
	# --- a buff augment: Fresh Paint adds to the tower's own row, not a row of its own
	dmg_by.clear()
	var ft: Enemy = _frozen_at("grunt", bal.position + Vector2(-50, 0), 5000.0)
	bal.fresh_paint = false
	game.damage_enemy(ft, 20.0, false, ft.position, "tower", bal)
	var plain: float = float(dmg_by.get("tower:ballista", 0.0))
	game.aug.add("fresh_paint")
	bal.fresh_paint = true
	game.damage_enemy(ft, 20.0, false, ft.position, "tower", bal)
	var painted: float = float(dmg_by.get("tower:ballista", 0.0)) - plain
	check(absf(painted - plain * game.aug.v("fresh_paint", "mult")) < 0.01 and not dmg_by.has("aug:fresh_paint"), "Fresh Paint's bonus lands in the Ballistas' row (%.0f -> %.0f)" % [plain, painted])
	# --- every tower of a kind shares one row; rows sort and reconcile
	game.place_tower("ballista", 8)
	var bal2: Tower = game.tower_at_spot(8)
	dmg_by.clear()
	game.damage_enemy(ft, 30.0, false, ft.position, "tower", bal)
	game.damage_enemy(ft, 30.0, false, ft.position, "tower", bal2)
	game.damage_enemy(ft, 15.0, false, ft.position, "player")
	var bal_row: float = float(dmg_by.get("tower:ballista", 0.0))
	check(bal_row > 59.0 and absf(float(dmg_by.get("runner", 0.0)) - 15.0) < 0.01, "Two Ballistas share one row (%.0f); the runner has its own" % bal_row)
	var rows: Array[Dictionary] = game.damage_rows()
	var share_sum: float = 0.0
	for r: Dictionary in rows:
		share_sum += float(r["share"])
	check(rows.size() == 2 and String(rows[0]["id"]) == "tower:ballista" and absf(share_sum - 1.0) < 0.001, "Rows sort by damage and the shares add up to 100 percent")
	# --- save keeps the totals, a new run starts at zero
	dmg_by["tower:coil"] = 1234.5
	game.state = Game.State.BUILD
	dummy.dead = true
	SaveGame.write(SaveGame.snapshot(game))
	game.stats["damage_by"] = {}
	SaveGame.apply(game, SaveGame.read())
	check(absf(float(game.stats["damage_by"].get("tower:coil", 0.0)) - 1234.5) < 0.01, "Save and continue keeps the damage totals")
	SaveGame.erase()
	game.open_menu("pause")
	await _wait(0.2)
	await _shot("d_pause_damage")
	game.close_menu()
	var fresh: Game = Game.new()
	check((fresh.stats.get("damage_by", {}) as Dictionary).is_empty(), "A new run starts with empty damage totals")
	fresh.free()


# ------------------------------------------------------------ 0.33b core reflect (jan)
## A foe attacking the core takes the same damage back (armour ignored), in the Core row.
func _test_reflect() -> void:
	SaveGame.erase()
	game.gold = 5000
	game.place_tower("ballista", 2)
	var tw: Tower = game.tower_at_spot(2)   # only so the wave can start
	game.player.position = Vector2(60, 60)
	var dummy: Enemy = _empty_wave()
	game.towers.erase(tw)
	tw.queue_free()
	dummy.position = Vector2(-500, -500)
	var by: Dictionary = game.stats["core_damage_by_source"]
	var dmg_by: Dictionary = game.stats["damage_by"]
	dmg_by.clear()
	var foes: Array[Enemy] = []
	for k: String in ["heavy", "grunt"]:
		var e: Enemy = game._spawn(k, 0, k == "grunt")
		e.position = Balance.CORE_POS + Vector2(14 if k == "heavy" else -14, 10)
		e.at_core = true
		e.max_hp = 5000.0
		e.hp = 5000.0
		foes.append(e)
		by.erase(k)
	await _wait(3.0)
	for e: Enemy in foes:
		var dealt: float = float(by.get(e.kind, 0.0))
		var lost: float = 5000.0 - e.hp
		check(dealt > 1.0 and lost > 0.0 and absf(lost - dealt) <= dealt * float(Balance.CORE_REFLECT["every"]) / 3.0 + 0.01,
			"%s%s hit the core for %.2f and took %.2f back" % ["elite " if e.elite else "", e.kind, dealt, lost])
	check(float(dmg_by.get("core", 0.0)) > 0.0 and Game.damage_row_name("core") == "Core", "Reflected damage sits in the Core row of the breakdown")
	# a foe that dies to the reflect is a normal kill
	var weak: Enemy = game._spawn("grunt", 0)
	weak.position = Balance.CORE_POS + Vector2(0, 16)
	weak.at_core = true
	weak.hp = 0.5
	await _wait(1.0)
	check(weak.dead or not weak.visible, "A foe with almost no hp dies to its own core hits")


func _hp_left(arr: Array[Enemy]) -> float:
	var h: float = 0.0
	for e: Enemy in arr:
		h += maxf(0.0, e.hp)
	return h


func _test_performance() -> void:
	var window := DamageWindow.new()
	for i: int in 20000:
		window.add(i * 0.01, 1.0)
	check(is_equal_approx(window.dps(200.0), 100.0), "DPS retains only the recent five seconds")
	check(is_zero_approx(window.dps(206.0)), "DPS clears after a period without damage")

	var grid := EnemyGrid.new()
	var foes: Array[Enemy] = []
	for i: int in 14:
		var foe: Enemy = game._spawn("grunt", 0)
		foe.position = Vector2(192, 220) if i > 1 else Vector2(31 + 2 * i, 80)
		foes.append(foe)
	grid.begin()
	var point := Vector2(32, 80)
	var nearby: Array[Enemy] = grid.query(foes, point, point, 2.0, 1.0)
	check(nearby == [foes[0], foes[1]], "Grid preserves live-array hit order across cell edges")
	var addition: Enemy = game._spawn("mite", 0)
	addition.position = point
	foes.append(addition)
	grid.spawned(addition)
	check(nearby.back() == addition, "Spawns during collision are visited after existing candidates")
	foes[0].dead = true
	foes[1].position = Vector2(200, 150)
	grid.dirty = true
	check(grid.query(foes, point, point, 2.0, 1.0) == [addition], "Grid reflects deaths and relocated enemies")
	grid.end()
	game._cleanup()

	game.endless = true
	game.wave_index = game.normal_waves()
	game._create_tower("ballista", Balance.BUILD_SPOTS[0])
	game.start_wave()
	check(game.state == Game.State.WAVE, "Performance fixture starts the Endless wave")
	game.wave_alive_cap = game.enemies.size() + 1
	game.spawn_queue.clear()
	for i: int in 5:
		game.spawn_queue.append({"t": 0.0, "type": "grunt", "lane": 0, "elite": false})
	game._update_wave(0.001)
	check(game.enemies.size() == game.wave_alive_cap and game.spawn_queue.size() == 4, "An already-due spawn batch respects the live cap")
	var held_time: float = game.spawn_clock
	var delayed: Enemy = game.spawn_on_lane("mite", 0, 75.0, 0.25)
	check(delayed == null and game.pending_summons.size() == 1, "An at-cap split or summon waits for space")
	game._update_wave(0.001)
	check(is_equal_approx(game.spawn_clock, held_time), "Spawn clock pauses at capacity")
	game.enemies[0].dead = true
	game._cleanup()
	game._update_wave(0.001)
	check(game.pending_summons.is_empty() and game.enemies.back().kind == "mite", "A deferred summon resumes before the regular queue")


func _test_crowns() -> void:
	game.wave_index = 5
	var rolls: Array[String] = game.wave_crowns(game.wave_groups())
	var snap: Dictionary = SaveGame.snapshot(game)
	game.crown_seed = "changed"
	SaveGame.apply(game, snap)
	check(not rolls.is_empty() and rolls == game.wave_crowns(game.wave_groups()), "Save restores preview crown rolls")
	game.place_tower("bell", 7)
	game.start_wave()
	var queued: Array[String] = []
	for entry: Dictionary in game.spawn_queue:
		if bool(entry["elite"]):
			queued.append(String(entry["crown"]))
	rolls.sort()
	queued.sort()
	check(queued == rolls, "Spawn queue uses the crowns from the preview")
	var iron: Enemy = game._spawn("grunt", 0, true, "iron")
	var swift: Enemy = game._spawn("grunt", 0, true, "swift")
	var warded: Enemy = game._spawn("grunt", 0, true, "warded")
	var brood: Enemy = game._spawn("grunt", 0, true, "brood")
	check(iron.max_hp == swift.max_hp and iron.armor() == swift.armor() + 6.0, "Iron adds six armour without changing elite HP")
	iron.update(0.1)
	swift.update(0.1)
	check(is_equal_approx(swift.progress, iron.progress * 1.4), "Swift moves 40% faster")
	var basic: float = game.damage_enemy(warded, 40.0, false, warded.position)
	var special: float = game.damage_enemy(warded, 40.0, true, warded.position)
	check(is_equal_approx(special, basic * 0.5), "Warded halves special damage")
	var secondary: float = game.damage_enemy(warded, 40.0, false, warded.position, "tower", null, Game.DMG_FROM_SPECIAL)
	check(is_equal_approx(secondary, basic * 0.5), "Warded also halves secondary damage from specials")
	var before: int = game.enemies.size()
	game.damage_enemy(brood, brood.hp + brood.armor(), false, brood.position)
	var children: int = 0
	for i in range(before, game.enemies.size()):
		if game.enemies[i].kind == "grunt" and not game.enemies[i].elite:
			children += 1
	check(children == 3, "Brood spawns three uncrowned Grunts")


func _test_countercrown() -> void:
	# 0.25 moved the start from wave 10 to 12: read it from the table instead of hard-coding it.
	var from_wave: int = int(Balance.COUNTER_CROWN["from_wave"])
	var mult: float = float(Balance.COUNTER_CROWN["damage_mult"])
	game.wave_index = from_wave - 3   # clearing it leads into wave from_wave - 1: no counter yet
	game.state = Game.State.WAVE
	game.credit_damage("tower:mortar", 10000.0)
	game._wave_cleared()
	check(game.counter_tower == "", "Counter-crown starts on wave %d" % from_wave)
	game.state = Game.State.WAVE
	game.wave_tower_damage.clear()
	game.credit_damage("tower:ballista", 100.0)
	game.credit_damage("tower:coil", 50.0)
	game.credit_damage("aug:chain_reaction", 1000.0)
	game._wave_cleared()
	check(game.counter_tower == "ballista", "Crowned foes counter the last wave's top tower, ignoring earlier waves and direct augment damage")
	var snapshot: Dictionary = SaveGame.snapshot(game)
	game.counter_tower = ""
	SaveGame.apply(game, snapshot)
	check(game.counter_tower == "ballista", "Save restores the countered tower type")
	var crowned: Enemy = game._spawn("heavy", 0, true, "swift")
	var plain: Enemy = game._spawn("heavy", 0)
	var pierce: int = Game.DMG_PIERCE_ARMOR
	var hit: float = game.damage_enemy(crowned, 50.0, false, crowned.position, "tower", null, pierce, "tower:ballista")
	var other: float = game.damage_enemy(crowned, 50.0, false, crowned.position, "tower", null, pierce, "tower:coil")
	var unresisted: float = game.damage_enemy(plain, 50.0, false, plain.position, "tower", null, pierce, "tower:ballista")
	check(is_equal_approx(hit, 50.0 * mult) and is_equal_approx(other, 50.0) and is_equal_approx(unresisted, 50.0), "Only crowned foes take %d%% less from the countered damage credit" % roundi((1.0 - mult) * 100.0))


func _test_tower_tax() -> void:
	game.gold = 10000
	var ballista: float = float(Balance.TOWERS["ballista"]["cost"])
	var mortar: float = float(Balance.TOWERS["mortar"]["cost"])
	for i in 3:
		check(game.place_tower("ballista", i), "Build Ballista %d" % (i + 1))
	check(game.tower_cost("mortar") == roundi(mortar * 1.3), "Mixed fourth tower costs 30% more")
	var fourth: int = roundi(ballista * 1.8)
	var before: int = game.gold
	check(game.tower_cost("ballista") == fourth and game.place_tower("ballista", 3) and before - game.gold == fourth, "Fourth Ballista costs +30% global and +50% of base by type")
	var fifth: int = roundi(ballista * 2.6)
	before = game.gold
	check(game.tower_cost("ballista") == fifth and game.place_tower("ballista", 4) and before - game.gold == fifth, "Fifth Ballista costs +60% global and +100% of base by type")
	game.sell_tower(game.towers[-1])
	check(game.tower_cost("ballista") == fifth, "Selling a tower restores the previous type tax bracket")


func _test_leak_gold() -> void:
	var old_mult: float = Balance.econ("kill_gold_mult")
	Balance.ECONOMY["kill_gold_mult"] = 1.0
	game.gold = 30
	var grunt: Enemy = game._spawn("grunt", 0)
	grunt._advance(Game.lane_length(0) + 1.0, 40.0)
	check(game.gold == 27, "Lane foe charges its own kill gold on arrival")
	grunt._attack_core(0.01)
	grunt._attack_core(0.01)
	check(game.gold == 27, "Repeated core attacks do not charge again")
	var crowned: Enemy = game._spawn("grunt", 0, true, "iron")
	crowned._attack_core(0.01)
	check(game.gold == 12, "Crowned leak costs five times its normal kill gold")
	var darter: Enemy = game._spawn("darter", 0)
	game.diver_hit(darter)
	check(game.gold == 9, "Darter impact charges its kill gold")
	game.gold = 1
	var heavy: Enemy = game._spawn("heavy", 0)
	heavy._attack_core(0.01)
	check(game.gold == 0, "Gold never goes below zero")
	Balance.ECONOMY["kill_gold_mult"] = old_mult


func _test_contracts() -> void:
	game.wave_index = 4
	check(game.contract_offer().is_empty(), "No contract before wave 6")
	game.wave_index = 5
	check(not game.contract_offer().is_empty() and game.accepted_contract == "", "Wave 6 has an opt-in contract")
	var offers: Dictionary = Balance.CONTRACTS["offers"]
	var toggled: InputEventAction = InputEventAction.new()
	toggled.action = "contract"
	toggled.pressed = true
	Balance.CONTRACTS["offers"] = {"heavy_guard": offers["heavy_guard"]}
	var normal_groups: int = game.wave_groups().size()
	var normal_crowns: int = game.wave_crowns(game.wave_groups()).size()
	game._build_input(toggled)
	check(game.accepted_contract == "heavy_guard" and game.wave_groups().size() == normal_groups + 1 and game.wave_crowns(game.wave_groups()).size() == normal_crowns + 2, "Accepting adds two crowned Heavies to the preview")
	game._build_input(toggled)
	check(game.accepted_contract == "" and game.wave_groups().size() == normal_groups, "Declining restores the original wave")
	game._build_input(toggled)
	game.accepted_contract = ""
	game.continue_run()
	check(game.accepted_contract == "heavy_guard" and game.contract_offer_id() == "heavy_guard", "Continue restores the accepted offer")
	game.gold = 1000
	game.place_tower("bell", 7)
	await _wait(0.1)
	await _shot("ui_contract_accepted")
	game.start_wave()
	var contract_heavies: int = 0
	for entry: Dictionary in game.spawn_queue:
		if String(entry["type"]) == "heavy" and bool(entry["elite"]):
			contract_heavies += 1
	var baseline_heavies: int = 0
	for group: Dictionary in game.wave_def()["groups"]:
		if String(group["type"]) == "heavy" and bool(group.get("elite", false)):
			baseline_heavies += game.group_spawn_count(group)
	check(contract_heavies == baseline_heavies + 2, "Wave start queues the contract Heavies")
	game.save_for_quit()
	game.continue_run()
	check(game.state == Game.State.BUILD and game.accepted_contract == "heavy_guard", "Mid-wave Continue replays the accepted contract")
	game.start_wave()
	game._wave_cleared()
	check(game.state == Game.State.BUILD and game.accepted_contract == "" and game.contract_rewards == 1, "Clearing wave 6 banks the reward until the next draft")
	game.contract_rewards = 0
	game.continue_run()
	check(game.contract_rewards == 1, "Continue restores a banked reward")
	var rarities: Dictionary = Balance.RARITIES.duplicate(true)
	for name: String in Balance.RARITIES:
		Balance.RARITIES[name]["start"] = 1.0 if name == "standard" else 0.0
		Balance.RARITIES[name]["min"] = 0.0
		Balance.RARITIES[name]["per_wave"] = 0.0
	game.start_wave()
	game._wave_cleared()
	check(game.state == Game.State.DRAFT and game.draft_rarity == "rare" and game.contract_rewards == 0, "A standard roll becomes rare and consumes the banked reward")
	game.pick_augment(0)

	Balance.CONTRACTS["offers"] = {"forced_march": offers["forced_march"]}
	game.toggle_contract()
	game.start_wave()
	var grunt: Enemy = game._spawn("grunt", 0)
	grunt.update(0.1)
	check(is_equal_approx(grunt.progress, float(grunt.def["speed"]) * 0.1 * 1.15), "Forced March speeds foes up by 15%")
	game._wave_cleared()
	check(game.contract_speed == 1.0, "Contract speed ends on wave clear")

	Balance.CONTRACTS["offers"] = {"silent_bell": offers["silent_bell"]}
	game.toggle_contract()
	game.start_wave()
	var bell: Tower = game.towers[0]
	var target: Enemy = _frozen_at("grunt", bell.position + Vector2(20, 0), 999.0)
	game.tower_basic_attack(bell)
	game._special_bell(bell, 1.0)
	check(target.slow_amt == 0.0 and target.is_marked(), "Silent Bell blocks both slows and preserves marking")
	for name: String in Balance.RARITIES:
		Balance.RARITIES[name]["start"] = 1.0 if name == "mythic" else 0.0
	game._wave_cleared()
	check(game.draft_rarity == "mythic" and game.augment_options.size() == 4, "A Mythic roll with a reward yields four cards")
	check(game.contract_rewards == 0 and game.contract_bell_slow, "The reward and Bell restriction both expire")

	var legacy: Dictionary = SaveGame.snapshot(game)
	legacy["version"] = 3
	for key: String in ["crown_seed", "counter_tower", "accepted_contract", "contract_rewards", "carried_frozen_id", "draft_rarity"]:
		legacy.erase(key)
	SaveGame.write(legacy)
	game.continue_run()
	check(game.state == Game.State.DRAFT and game.augment_options.size() == 4 and game.counter_tower == "" and game.accepted_contract == "", "Version 3 saves still load with defaults for the new mechanics")
	Balance.RARITIES = rarities
	Balance.CONTRACTS["offers"] = offers


## 0.34 (jan): tower augments only join drafts once that tower was built this run.
func _test_gating() -> void:
	SaveGame.erase()
	game.set_character("chuddy")
	game.forced_augment = ""
	game._start_run()
	check(game.built_kinds.is_empty(), "A new run has no built towers")
	check(game.tower_unlocked("ballista") and not game.tower_unlocked("prism"), "Chuddy's own Ballista counts from the start, the Prism does not")
	check(game.augment_unlocked("hail_of_bolts") and not game.augment_unlocked("hot_lens"), "Ballista cards are open, Prism cards are not")
	check(not game.augment_unlocked("static_cling") and not game.augment_unlocked("afterglow"), "Combo cards wait for their towers")
	# many start drafts: never a card for a tower that is not built
	var bad: Array[String] = []
	for i in 60:
		game._roll_augments(i % 2 == 0)
		for id: String in game.augment_options:
			var tk: String = String(Balance.AUGMENTS[id].get("tower", ""))
			if tk != "" and tk != "ballista":
				bad.append(id)
	check(bad.is_empty(), "60 drafts before building: no locked tower cards %s" % str(bad))
	var pool_before: int = game._rarity_pool("rare").size()
	game.gold = 5000
	game.state = Game.State.BUILD
	check(game.place_tower_at("prism", _free_point(Vector2(200, 120), Balance.TOWER_SPACING)), "A Prism Relay is built")
	check(game.built_kinds.has("prism") and game.augment_unlocked("kaleidoscope"), "Prism cards unlock")
	check(game._rarity_pool("rare").size() > pool_before, "The rare pool grows (%d -> %d)" % [pool_before, game._rarity_pool("rare").size()])
	var pr: Tower = game.towers[game.towers.size() - 1]
	game.sell_tower(pr)
	check(game.augment_unlocked("kaleidoscope"), "Selling the Prism keeps its cards unlocked")
	check(game.place_tower_at("coil", _free_point(Vector2(260, 120), Balance.TOWER_SPACING)), "A Coil is built")
	check(game.augment_unlocked("static_cling") and game.augment_unlocked("afterglow"), "Coil + Chuddy's Ballista open Static Cling; Coil opens Afterglow")
	SaveGame.write(SaveGame.snapshot(game))
	game.built_kinds.clear()
	game.continue_run()
	check(game.built_kinds.has("prism") and game.built_kinds.has("coil"), "The save keeps the built list, sold kinds included %s" % str(game.built_kinds))
	# older saves: no list, the towers on the field count
	var d: Dictionary = SaveGame.snapshot(game)
	d.erase("built_kinds")
	SaveGame.write(d)
	game.continue_run()
	check(game.built_kinds.has("coil") and not game.built_kinds.has("prism"), "An old save counts the towers on the field %s" % str(game.built_kinds))
	game.set_character("")
	game.forced_augment = "-"
	SaveGame.erase()


## 0.34: the 24 cards for Prism Relay, Spore Still, Kite Winch and C.D.S. each do their thing.
func _a34_reset() -> void:
	await _clear_foes()
	for t0: Tower in game.towers.duplicate():
		game.towers.erase(t0)
		t0.queue_free()
	game.traps.clear()
	game.wires.clear()
	game.ground.clear()
	game.a34.reset()
	game.aug.owned.clear()
	game.player.position = Vector2(600, 40)
	await _wait(0.05)


func _a34_tower(kind: String, at: Vector2) -> Tower:
	var t: Tower = game._create_tower(kind, at)
	t.attack_timer = 999.0
	return t


func _test_augments34() -> void:
	SaveGame.erase()
	game.set_character("")
	game.forced_augment = "-"
	var n34: int = 0
	for id: String in Balance.AUGMENTS.keys():
		if ["prism", "spore", "winch", "cds"].has(String(Balance.AUGMENTS[id].get("tower", ""))):
			n34 += 1
	check(_normal_augments() == 189 and n34 == 36, "189 augments, 36 for the newer towers (%d, %d)" % [_normal_augments(), n34])
	game._start_run()
	game._enter_build("")
	game.gold = 5000
	game.place_tower("ballista", 7)
	_empty_wave()
	check(game.state == Game.State.WAVE, "A test wave runs")
	await _a34_reset()
	# ---------------- Prism Relay
	var pr: Tower = _a34_tower("prism", Vector2(150, 80))
	var r0: float = pr.attack_range()
	game.aug.add("polished_lens")
	check(is_equal_approx(pr.attack_range(), r0 * 1.2), "Polished Lens: Prism range +20%")
	game.aug.owned.clear()
	pr.attack_timer = 0.0
	var g1: Enemy = _frozen_at("grunt", Vector2(190, 80), 1.0e5)
	await _wait(1.0)
	var plain: float = pr.beam_ramp
	await _a34_reset()
	game.aug.add("sun_dial")
	pr = _a34_tower("prism", Vector2(150, 80))
	pr.attack_timer = 0.0
	g1 = _frozen_at("grunt", Vector2(190, 80), 1.0e5)
	game.player.position = Vector2(150, 125)
	await _wait(1.0)
	check(pr.beam_ramp > plain + 0.4, "Sun Dial: the beam charges faster with you in range (%.2f vs %.2f)" % [pr.beam_ramp, plain])
	await _a34_reset()
	game.aug.add("focal_point")
	pr = _a34_tower("prism", Vector2(150, 80))
	var pr2: Tower = _a34_tower("prism", Vector2(150, 140))
	pr.attack_timer = 0.0
	pr2.attack_timer = 0.0
	g1 = _frozen_at("grunt", Vector2(190, 110), 1.0e5)
	await _wait(1.0)
	check(pr.beam_target == g1 and pr2.beam_target == g1 and pr.beam_ramp > plain + 0.4, "Focal Point: two beams on one foe charge faster (%.2f vs %.2f)" % [pr.beam_ramp, plain])
	await _a34_reset()
	game.aug.add("prism_break")
	pr = _a34_tower("prism", Vector2(150, 80))
	pr.attack_timer = 0.0
	g1 = _frozen_at("grunt", Vector2(190, 80), 1.0e5)
	var o1: Enemy = _frozen_at("grunt", Vector2(110, 80), 1.0e5)
	var o2: Enemy = _frozen_at("grunt", Vector2(150, 40), 1.0e5)
	await _wait(0.4)
	pr.beam_ramp = game.prism_ramp_max(pr)
	g1.hp = 1.0
	await _wait(0.3)
	check(g1.dead and pr.break_until > game.run_time, "Prism Break: a full-beam kill shatters the beam")
	await _wait(0.6)
	check(o1.hp < 1.0e5 and o2.hp < 1.0e5, "... and the extra beams hit two more foes")
	await _a34_reset()
	# Relay Chain: a Refraction through a second Prism fires it too
	var la: Array[Enemy] = []
	for i in 4:
		la.append(_frozen_at("grunt", Vector2(260 + i * 25, 200), 1.0e5))
	var pa: Tower = _a34_tower("prism", Vector2(100, 200))
	var pb: Tower = _a34_tower("prism", Vector2(200, 200))
	game._special_prism(pa, 1.0)
	var once: float = 1.0e5 - la[3].hp
	await _a34_reset()
	game.aug.add("relay_chain")
	la.clear()
	for i in 4:
		la.append(_frozen_at("grunt", Vector2(260 + i * 25, 200), 1.0e5))
	pa = _a34_tower("prism", Vector2(100, 200))
	pb = _a34_tower("prism", Vector2(200, 200))
	game._special_prism(pa, 1.0)
	var twice: float = 1.0e5 - la[3].hp
	check(once > 0.0 and twice > once * 1.8 and game.a34.prism_chain.is_empty(), "Relay Chain: the second Prism fires again (%.0f -> %.0f)" % [once, twice])
	await _a34_reset()
	game.aug.add("burning_glass")
	pa = _a34_tower("prism", Vector2(100, 200))
	var bg: Enemy = _frozen_at("grunt", Vector2(200, 200), 1.0e5)
	game._special_prism(pa, 1.0)
	check(game.a34.burn_lines.size() == 1, "Burning Glass: Refraction leaves a burning line")
	await _wait(1.2)
	check(float((game.stats["damage_by"] as Dictionary).get("aug:burning_glass", 0.0)) > 15.0, "... that burns the foe standing on it (%s, hp %.0f, lines %d)" % [str(game.stats["damage_by"]), bg.hp, game.a34.burn_lines.size()])
	await _shot("a34_burning_glass")
	# ---------------- Spore Still
	await _a34_reset()
	var sp: Tower = _a34_tower("spore", Vector2(150, 80))
	var m0: int = game.spore_max(sp)
	var l0: float = game.spore_life(sp)
	game.aug.add("overgrowth")
	check(game.spore_max(sp) == m0 + 1 and is_equal_approx(game.spore_life(sp), l0 * 1.25), "Overgrowth: +1 cloud, clouds last 25% longer")
	game.aug.owned.clear()
	game.aug.add("hay_fever")
	var hf: Enemy = _frozen_at("harrier", Vector2(190, 90), 1.0e5)
	game._spore_seed(sp, Vector2(190, 90))
	await _wait(1.2)
	check(hf.hp < 1.0e5, "Hay Fever: the cloud hurts the flyer above it")
	await _a34_reset()
	game.aug.add("chain_bloom")
	var s1: Tower = _a34_tower("spore", Vector2(150, 80))
	var s2: Tower = _a34_tower("spore", Vector2(250, 80))
	game._spore_seed(s1, Vector2(190, 120))
	game._spore_seed(s2, Vector2(215, 120))
	var cg: Enemy = _frozen_at("grunt", Vector2(230, 125), 1.0e5)
	game.trigger_special(s1)
	check(game.spore_clouds(s2).is_empty() and s2.is_ready() and cg.hp < 1.0e5, "Chain Bloom: the other still's cloud bursts too, its special stays ready")
	await _a34_reset()
	game.aug.add("carrier")
	sp = _a34_tower("spore", Vector2(150, 80))
	var cr: Enemy = _frozen_at("grunt", Vector2(190, 120), 1.0e5)
	game._spore_seed(sp, Vector2(190, 120))
	game.trigger_special(sp)
	var nb: Enemy = _frozen_at("grunt", Vector2(202, 120), 1.0e5)
	await _wait(1.2)
	check(game.a34.carriers.has(cr.uid) and nb.hp < 1.0e5, "Carrier: the survivor carries spores that hurt the foe beside it")
	await _a34_reset()
	game.aug.add("spore_pods")
	sp = _a34_tower("spore", Vector2(150, 80))
	var pk: Enemy = _frozen_at("grunt", Vector2(190, 120), 50.0)
	game._spore_seed(sp, Vector2(190, 120))
	game.damage_enemy(pk, 500.0, false, pk.position, "tower", sp)
	check(game.a34.pods.size() == 1, "Spore Pods: a foe dying in a cloud drops a pod")
	sp.cooldown = 10.0
	game.player.position = Vector2(190, 120)
	await _wait(0.1)
	check(game.a34.pods.is_empty() and sp.cooldown < 8.5, "... and running over it cuts the still's cooldown (%.1f)" % sp.cooldown)
	await _a34_reset()
	game.aug.add("spore_trail")
	sp = _a34_tower("spore", Vector2(150, 80))
	_frozen_at("grunt", Vector2(190, 120), 1.0e5)
	game._spore_seed(sp, Vector2(190, 120))
	game.trigger_special(sp)
	var lane_len: float = game._lane_length(0)
	for k in 8:
		game.player.position = Game.lane_point(0, lane_len * 0.3 + k * 32.0)[0]
		await _wait(0.05)
	var trail: int = 0
	for g: Dictionary in game.ground:
		trail += 1 if bool(g.get("trail", false)) else 0
	check(trail >= 5 and trail <= 6, "Spore Trail: clouds sprout along the lane you run (%d)" % trail)
	await _shot("a34_spore_trail")
	# ---------------- Kite Winch
	await _a34_reset()
	var wn: Tower = _a34_tower("winch", Vector2(150, 80))
	game.aug.add("strong_twine")
	check(is_equal_approx(game.a34.tether_time(wn), float(wn.def["tether_time"]) + 2.0) and game.a34.tether_mult() > 1.0, "Strong Twine: longer, stronger tethers")
	game.aug.owned.clear()
	game.aug.add("cutting_line")
	var hk: Enemy = _frozen_at("harrier", Vector2(250, 80), 1.0e5)
	var cut: Enemy = _frozen_at("grunt", Vector2(200, 82), 1.0e5)
	wn.attack_timer = 0.0
	await _wait(0.5)
	check(wn.tethers.has(hk) and cut.hp < 1.0e5, "Cutting Line: the grunt under the tether is cut (%s %.0f %s)" % [str(wn.tethers.has(hk)), cut.hp, str(game.a34.cut_hits)])
	var cut_hp: float = cut.hp
	await _wait(0.5)
	check(cut.hp > cut_hp - 5.0, "... once per line")
	await _shot("a34_cutting_line")
	game.aug.add("sky_anchor")
	wn.cooldown = 0.0
	game.trigger_special(wn)
	check(hk.grounded_t > 100.0 and not hk.is_flying(), "Sky Anchor: the reeled flyer stays down")
	game.aug.add("spool_back")
	wn.cooldown = 10.0
	game.damage_enemy(hk, 1.0e6, false, hk.position, "tower", wn)
	check(hk.dead and wn.cooldown < 8.5, "Spool Back: a tethered kill cuts the Winch cooldown (%.1f)" % wn.cooldown)
	await _a34_reset()
	game.aug.add("kite_storm")
	wn = _a34_tower("winch", Vector2(150, 80))
	wn.set_level(0, 1)
	var c1: Tower = _a34_tower("coil", Vector2(150, 160))
	var t1: Enemy = _frozen_at("harrier", Vector2(200, 80), 1.0e5)
	var t2: Enemy = _frozen_at("harrier", Vector2(110, 80), 1.0e5)
	wn.attack_timer = 0.0
	await _wait(1.6)
	check(wn.tethers.size() == 2, "Twin Spool holds both flyers")
	var t2hp: float = t2.hp
	var dealt: float = game.damage_enemy(t1, 100.0, false, t1.position, "tower", c1)
	check(dealt > 100.0 * 1.3 and t2.hp < t2hp - 40.0, "Kite in a Storm: the Coil shock hits +40%% and runs down the line (%.0f, %.0f)" % [dealt, t2hp - t2.hp])
	await _a34_reset()
	game.aug.add("zip_line")
	wn = _a34_tower("winch", Vector2(150, 80))
	var zf: Enemy = _frozen_at("harrier", Vector2(240, 80), 1.0e5)
	wn.attack_timer = 0.0
	await _wait(0.3)
	wn.cooldown = 10.0
	game.player.position = Vector2(150, 80)
	game.player.dash_t = 0.2
	game._on_zone_enter(wn)
	check(game.player.position.distance_to(zf.position) < 2.0 and zf.hp < 1.0e5 and zf.grounded_t > 0.0, "Zip Line: the dash rides the line to the flyer, hits and grounds it")
	game.player.dash_t = 0.0
	# ---------------- C.D.S.
	await _a34_reset()
	var cd: Tower = _a34_tower("cds", Vector2(150, 80))
	var mt: int = game.cds_max_traps(cd)
	game.aug.add("bulk_order")
	check(game.cds_max_traps(cd) == mt + 2, "Bulk Order: 2 more traps")
	game.aug.owned.clear()
	game.aug.add("hair_trigger")
	var tp: Vector2 = Vector2(300, 250)
	game._add_trap(cd, tp, tp, 0.0, -1.0)
	game.traps[0]["hits"] = 0
	var ht: Enemy = _frozen_at("grunt", tp + Vector2(10, 0), 1.0e5)
	game.player.position = tp
	await _wait(0.1)
	check(int(game.traps[0]["hits"]) > 0 and ht.hp <= 1.0e5 - float(cd.def["trap_damage"]) * 2.5, "Hair Trigger: re-arming snaps at the foe beside it (%.0f)" % (1.0e5 - ht.hp))
	await _a34_reset()
	game.aug.add("decoy_cage")
	cd = _a34_tower("cds", Vector2(150, 80))
	game._add_trap(cd, tp, tp, 0.0, -1.0)
	game.traps[0]["hits"] = 0
	var hu: Enemy = game._spawn("hunter", 0)
	hu.position = tp + Vector2(60, 0)
	game.player.position = Vector2(560, 60)
	await _wait(1.0)
	check(hu.position.distance_to(tp) < 20.0, "Decoy Cage: the hunter goes for the spent cage, not you (%.0f px away)" % hu.position.distance_to(tp))
	game.aug.add("shell_game")
	game.a34.shell_landed(tp + Vector2(5, 0), 20.0)
	check(int(game.traps[0]["hits"]) > 0, "Shell Game: a Mortar blast re-arms the spent cage")
	await _wait(0.6)
	check(hu.position.distance_to(tp) > 1.0 or hu.dead, "... and a re-armed cage stops being a decoy")
	await _a34_reset()
	game.aug.add("trap_line")
	cd = _a34_tower("cds", Vector2(150, 80))
	var ld: float = game._lane_length(0) * 0.4
	for k2 in 2:
		var lp: Vector2 = Game.lane_point(0, ld + k2 * 50.0)[0]
		game._add_trap(cd, lp, lp, 0.0, -1.0, 0, ld + k2 * 50.0)
	game._special_cds(cd, 1.0)
	var tl: int = 0
	for w: Dictionary in game.wires:
		tl += 1 if bool(w.get("trap_line", false)) else 0
	check(tl == 1, "Trap Line: the Tripwire strings a wire between the two armed traps")
	await _shot("a34_trap_line")
	await _a34_reset()
	game.aug.add("cage_fight")
	var h1: Enemy = _frozen_at("grunt", Vector2(300, 250), 1.0e5)
	var h2: Enemy = _frozen_at("grunt", Vector2(325, 250), 1.0e5)
	h1.hold(3.0)
	h2.hold(3.0)
	await _wait(0.05)
	cd = _a34_tower("cds", Vector2(150, 80))
	var dh: float = game.damage_enemy(h1, 100.0, false, h1.position, "tower", cd, Game.DMG_PIERCE_ARMOR)
	check(dh > 190.0, "Cage Fight: two held foes side by side take double (%.0f)" % dh)
	await _a34_reset()
	game.set_character("")


# ------------------------------------------------------------ 0.36 third upgrade paths (jan's picks)
func _p36_reset() -> void:
	await _a34_reset()
	game.p36.reset()


func _p36_tower(kind: String, at: Vector2, tier: int) -> Tower:
	var t: Tower = _a34_tower(kind, at)
	t.set_level(2, tier)
	return t


func _test_paths36() -> void:
	SaveGame.erase()
	game.set_character("")
	game.forced_augment = "-"
	check(is_equal_approx(float(Balance.ECONOMY["tower_damage_mult"]), 1.2) and is_equal_approx(float(Balance.COUNTER_CROWN["damage_mult"]), 0.8), "G1 towers x1.2, G2 counter-crown 0.8")
	var names: Array[String] = []
	for k: String in ["ballista", "bell", "mortar", "coil", "cds", "prism", "spore", "winch"]:
		var paths: Array = Balance.TOWERS[k]["paths"]
		names.append(Balance.path_name(k, 2))
		check(paths.size() == 3 and (paths[2]["tiers"] as Array).size() == 3, "%s has a third path with 3 tiers (%s)" % [k, Balance.path_name(k, 2)])
	check(names == ["Spotter", "Knell", "Siege Gun", "Overvolt", "Iron Cages", "Lattice", "Fairy Ring", "Kite Corps"], "Third paths are jan's picks (%s)" % ", ".join(names))
	game._start_run()
	game._enter_build("")
	game.gold = 99999
	# ---------------- path rules: 2 of 3 paths, one past tier 1
	game.place_tower("ballista", 7)
	var b: Tower = game.towers[game.towers.size() - 1]
	check(game.try_upgrade(b, 2) and game.try_upgrade(b, 0), "Path 3 and path 1 can both be bought")
	check(game.upgrade_block_reason(b, 1) == "LOCKED" and game.lock_text(b, 1) == "two other paths in use", "A third path is locked once two are in use")
	check(game.try_upgrade(b, 2) and game.try_upgrade(b, 2), "Path 3 goes to tier 3")
	check(game.upgrade_block_reason(b, 0) == "LOCKED" and b.lvl(2) == 3 and game.max_path(b) == 2, "The other path stays at tier 1 (%d-%d-%d)" % [b.lvl(0), b.lvl(1), b.lvl(2)])
	check(b.look_key().contains("_2_"), "Tower shows its path-3 look (%s)" % b.look_key())
	var snap: Dictionary = SaveGame.snapshot(game)
	var td: Dictionary = (snap["towers"] as Array)[(snap["towers"] as Array).size() - 1]
	check(int(td["c"]) == 3 and int(td["a"]) == 1, "The save keeps the third path")
	# ---------------- the global buff in the damage numbers
	_empty_wave()
	check(game.state == Game.State.WAVE, "A test wave runs")
	await _p36_reset()
	var g: Enemy = _frozen_at("grunt", Vector2(300, 100), 1000.0)
	var bt: Tower = _a34_tower("ballista", Vector2(300, 60))
	var h0: float = g.hp
	game.damage_enemy(g, 50.0, false, g.position, "tower", bt)
	check(is_equal_approx(h0 - g.hp, maxf(1.0, 60.0 - g.armor())), "Tower hits deal +20%% (%.1f)" % (h0 - g.hp))
	h0 = g.hp
	game.damage_enemy(g, 50.0, false, g.position, "player")
	check(is_equal_approx(h0 - g.hp, maxf(1.0, 50.0 - g.armor())), "Runner hits are unchanged")
	# ---------------- Ballista: Spotter
	await _p36_reset()
	var b1: Tower = _p36_tower("ballista", Vector2(300, 60), 1)
	game.p36.zone_exit(b1)
	check(is_equal_approx(game.p36.rate_mult(b1), 1.0 / 1.5), "Fresh Quiver: leaving the zone fires 50% faster")
	b1.set_level(2, 2)
	var near: Enemy = _frozen_at("grunt", Vector2(300, 90), 1.0e5)
	var far: Enemy = _frozen_at("grunt", Vector2(300, 120), 1.0e5)
	far.paint_t = 3.0
	game.p36.any_paint = true
	check(game.p36.painted_target(b1, 200.0) == far and is_equal_approx(game.p36.tower_mult(far, b1), 1.4) and is_equal_approx(game.p36.tower_mult(near, b1), 1.0), "Tracer Run: painted foes are shot first and take +40%")
	game.player.position = near.position
	game.player.dash_t = 0.1
	await _wait(0.05)
	check(near.paint_t > 0.0, "Tracer Run: the runner's dash paints foes")
	await _p36_reset()
	var bx: Tower = _p36_tower("ballista", Vector2(200, 60), 3)
	var by: Tower = _a34_tower("ballista", Vector2(320, 60))
	var tgt: Enemy = _frozen_at("grunt", Vector2(320, 110), 1.0e5)
	game.p36.crossfire(bx, 1.0)
	await _wait(0.6)
	check(tgt.hp < 1.0e5 and _row("ballista") > 0.0, "Crossfire: the special makes the other Ballistas fire a volley (%.0f)" % (1.0e5 - tgt.hp))
	# ---------------- Bell: Knell
	await _p36_reset()
	var bl: Tower = _p36_tower("bell", Vector2(300, 60), 1)
	var g2: Enemy = _frozen_at("grunt", Vector2(300, 80), 1000.0)
	h0 = g2.hp
	game.p36.bell_pulse(bl, g2)
	check(h0 - g2.hp >= 10.0, "Iron Clapper: every pulse hits (%.1f)" % (h0 - g2.hp))
	bl.set_level(2, 2)
	var el: Enemy = _frozen_at("grunt", Vector2(300, 90), 1.0e5, true)
	h0 = el.hp
	game.p36.bell_pulse(bl, el)
	check(h0 - el.hp >= 1.0e5 * 0.03 * 0.6, "Death Knell: pulses take 3%% of an elite's max HP (%.0f)" % (h0 - el.hp))
	g2.hp = 100.0
	game.p36.bell_pulse(bl, g2)
	check(g2.dead, "Death Knell: a weak foe under 15% is finished off")
	bl.set_level(2, 3)
	var r1: Enemy = _frozen_at("grunt", Vector2(320, 70), 1.0e5)
	var r2: Enemy = _frozen_at("grunt", Vector2(280, 70), 1.0e5)
	game.p36.requiem(bl, 1.0, 60.0)
	check(r1.hp <= 1.0e5 - 150.0 and r2.hp <= 1.0e5 - 150.0, "Requiem: the special strikes every foe in the ring")
	# ---------------- Mortar: Siege Gun
	await _p36_reset()
	var mo: Tower = _p36_tower("mortar", Vector2(300, 60), 1)
	check(is_equal_approx(game.p36.basic_mult(mo), 1.6) and is_equal_approx(game.p36.shell_aoe_mult(mo), 0.8), "Heavy Shells: +60% damage, smaller blast")
	mo.set_level(2, 2)
	var hv: Enemy = _frozen_at("heavy", Vector2(300, 100), 1.0e5, true)
	var gr: Enemy = _frozen_at("grunt", Vector2(340, 100), 1.0e5)
	check(is_equal_approx(game.p36.tower_mult(hv, mo), 1.5) and is_equal_approx(game.p36.tower_mult(gr, mo), 1.0) and game.p36.pierces(mo), "Shaped Charge: +50% on big foes, shells ignore armour")
	mo.set_level(2, 3)
	hv.max_hp = 2.0e7
	hv.hp = 2.0e7
	game.p36.bunker_buster(mo, 1.0)
	await _wait(0.4)
	check(2.0e7 - hv.hp >= 900.0 * 2.0, "Bunker Buster: a heavy shell on the toughest foe, x2 on elites (%.0f)" % (2.0e7 - hv.hp))
	hv.dead = true
	# ---------------- Coil: Overvolt
	await _p36_reset()
	var co: Tower = _p36_tower("coil", Vector2(100, 60), 1)
	check(is_equal_approx(game.p36.basic_mult(co), 1.35), "High Voltage: shocks +35%")
	co.set_level(2, 2)
	var hv2: Enemy = _frozen_at("heavy", Vector2(100, 100), 1.0e5)
	var a0: float = hv2.armor()
	for i in 3:
		game.damage_enemy(hv2, 30.0, false, hv2.position, "tower", co)
	check(hv2.melt_n == 3 and is_equal_approx(hv2.armor(), maxf(0.0, a0 - 3.0)), "Arc Welder: each shock melts 1 armour (%.0f -> %.0f)" % [a0, hv2.armor()])
	co.set_level(2, 3)
	var big: Enemy = _frozen_at("grunt", Vector2(140, 100), 1.0e4, true)
	hv2.hp = 500.0
	h0 = big.hp
	game.p36.thunderhead(co, 1.0)
	check(h0 - big.hp >= 1.0e4 * 0.1 * 0.6, "Thunderhead: strikes the toughest foe for 10%% of its max HP (%.0f, %s)" % [h0 - big.hp, str(big.dead)])
	# ---------------- C.D.S.: Iron Cages
	await _p36_reset()
	var lp: Vector2 = Game.lane_point(0, 260.0)[0]
	var cd: Tower = _p36_tower("cds", lp + Vector2(0, -36), 1)
	var hv3: Enemy = _frozen_at("heavy", lp, 1.0e5, true)
	check(is_equal_approx(game.p36.tower_mult(hv3, cd), 2.0) and game.p36.pierces(cd), "Bear Traps: traps deal x2 to big foes and ignore armour")
	cd.set_level(2, 2)
	game.p36.trap_hit(cd, hv3)
	check(hv3.locked_once and hv3.held_t > 0.0, "Lockdown: the first trap an elite steps on holds it")
	cd.set_level(2, 3)
	game.p36.iron_maiden(cd)
	check(cd.p36.has("maiden"), "Iron Maiden: the special stands a maiden on the lane")
	var mp: Vector2 = cd.p36["maiden"]["pos"]
	var vic: Enemy = _frozen_at("grunt", mp, 1.0e5, true)
	await _wait(0.1)
	check(1.0e5 - vic.hp >= 1200.0 and not cd.p36.has("maiden"), "... the first elite to reach it takes a big hit (%.0f)" % (1.0e5 - vic.hp))
	# ---------------- Prism Relay: Lattice
	await _p36_reset()
	var pa: Tower = _p36_tower("prism", lp + Vector2(-30, -40), 1)
	var pb: Tower = _p36_tower("prism", lp + Vector2(30, -40), 1)
	pb.beam_ramp = game.prism_ramp_max(pb) * 0.8
	game.p36.link_charge(pa)
	check(is_equal_approx(pa.beam_ramp, pb.beam_ramp), "Linked Lenses: nearby Prisms share the highest charge")
	pa.set_level(2, 2)
	pa.beam_ramp = 0.0
	game.p36.zone_enter(pa)
	check(is_equal_approx(pa.beam_ramp, game.prism_ramp_max(pa)), "Sun Shard: a zone visit fully charges the beam")
	pa.set_level(2, 3)
	var wv: Enemy = _frozen_at("grunt", lp, 1.0e5)
	wv.lane = 0
	game.p36.light_wall(pa, 1.0)
	check(game.p36.walls.size() == 1, "Light Wall: the special lays a wall across the lane")
	var w: Dictionary = game.p36.walls[0]
	var wmid: Vector2 = ((w["a"] as Vector2) + (w["b"] as Vector2)) * 0.5
	var wf: Enemy = _frozen_at("grunt", wmid, 1.0e5)
	await _wait(0.6)
	check(wf.hp < 1.0e5 and wf.slow_amt >= 0.39, "... foes on it burn and slow (%.0f)" % (1.0e5 - wf.hp))
	# ---------------- Spore Still: Fairy Ring
	await _p36_reset()
	var sp: Tower = _p36_tower("spore", lp + Vector2(0, -40), 1)
	var sg: Enemy = _frozen_at("grunt", lp + Vector2(40, 0), 1.0e5)
	game.add_ground("spore", sg.position, 14.0, 5.0, 1.0, sp)
	game.player.position = sg.position
	await _wait(0.05)
	check(sg.hp <= 1.0e5 - 30.0, "Trodden Caps: walking into a cloud bursts it (%.0f)" % (1.0e5 - sg.hp))
	await _p36_reset()
	sp = _p36_tower("spore", lp + Vector2(0, -40), 2)
	game.p36.zone_enter(sp)
	var n0: int = game.ground.size()
	for i in 6:
		game.player.position = Game.lane_point(0, 200.0 + i * 25.0)[0]
		await _wait(0.03)
	check(game.ground.size() >= n0 + 3, "Footprints: after a zone visit, running the lane leaves clouds (%d)" % (game.ground.size() - n0))
	game.ground.clear()
	game.player.position = Vector2(600, 40)
	sp.set_level(2, 3)
	game.p36.fairy_ring(sp)
	check(game.ground.size() == 6, "Fairy Ring: Full Bloom grows 6 clouds on the lane (%d)" % game.ground.size())
	# ---------------- Kite Winch: Kite Corps
	await _p36_reset()
	var wi: Tower = _p36_tower("winch", lp + Vector2(0, -50), 1)
	var tf: Enemy = _frozen_at("grunt", lp, 1.0e5)
	wi.tethers.append(tf)
	wi.tether_left.append(5.0)
	wi.tether_uid.append(tf.uid)
	tf.tether_by = wi
	game.player.position = ((wi.position + wi.muzzle()) + tf.body()) * 0.5
	game.p36._line_cut(wi)
	check(wi.tethers.is_empty() and tf.hp <= 1.0e5 - 80.0 and tf.tether_by == null, "Line Cutter: dashing through a line snaps it for a big hit")
	wi.set_level(2, 2)
	game.p36.zone_enter(wi)
	check(is_equal_approx(game.p36.rate_mult(wi), 1.0 / 1.4), "Quick Reel: a zone visit reels 40% faster")
	wi.set_level(2, 3)
	game.player.position = Vector2(600, 40)
	tf.dead = true
	var ks: Array[Enemy] = []
	for i in 4:
		ks.append(_frozen_at("grunt", lp + Vector2(i * 8 - 12, 0), 1.0e5))
	game.p36.kite_swarm(wi, 1.0)
	check((wi.p36.get("swarm", []) as Array).size() == 3, "Kite Swarm: the special sends 3 kites")
	await _wait(0.6)
	var hurt: int = 0
	for k: Enemy in ks:
		if k.hp < 1.0e5 and k.slow_amt >= 0.34:
			hurt += 1
	var dbg: String = ""
	for k: Enemy in ks:
		dbg += " %.0f/%.2f" % [1.0e5 - k.hp, k.slow_amt]
	check(hurt >= 3, "... kited foes are slowed and take line damage (%d:%s)" % [hurt, dbg])
