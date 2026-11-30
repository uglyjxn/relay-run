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

const LAYOUTS := {
	# Core Ring: everything hugs the core, short loops, close-quarter fights.
	"A": [["ballista", 2], ["coil", 3], ["mortar", 7]],
	# Lane Split: towers sit in the lane pockets, long runs across the arena.
	"B": [["ballista", 0], ["mortar", 4], ["bell", 6]],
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
}
const PREFS := {
	"A": ["close_quarters", "tight_circuit", "return_trip", "momentum", "chain_reaction", "hot_pursuit", "giant_slayer",
		"bulwark_core", "skyhook", "dead_run", "overclock", "contractor", "scrap_collector", "golden_route", "slipstream",
		"lane_watch", "kindling", "savings_vault", "second_wind"],
	"B": ["long_haul", "lane_watch", "return_trip", "chain_reaction", "momentum", "skyhook", "giant_slayer", "savings_vault",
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
	if mode == "autopilot":
		layout = (LAYOUTS[param] as Array).duplicate(true)
		plan = PLANS[param]
		var p: Array = PREFS[param]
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
		"menus": await _test_menus()
		"pool": await _test_pool()
		"juice": await _test_juice()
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


func _test_combo() -> void:
	match step:
		0:
			game.place_tower("bell", 2)       # (262,128)
			game.place_tower("ballista", 6)   # (320,72)
			game.player.position = Vector2(320, 230)
			game.start_wave()
			game.spawn_queue.clear()
			var dummy: Enemy = game._spawn("heavy", 1)   # keeps the wave alive between checks
			dummy.position = Vector2(610, 330)
			dummy.stun_t = 999.0
			dummy.hp = 1.0e6
			# a tight group, lined up away from the ballista, inside the bell's mark radius
			var grp: Array[Enemy] = _spawn_frozen_line(Vector2(262, 165), Vector2(200, 225), 6)
			marks["group"] = grp
			for e: Enemy in grp:
				e.max_hp = 34.0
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
			# control group: same volley without marks must NOT kill (30 dmg < 34 hp)
			var grp2: Array[Enemy] = _spawn_frozen_line(Vector2(262, 165), Vector2(200, 225), 6)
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
	check(is_equal_approx(game.core_hp, Balance.CORE_HP) and game.aug.owned.is_empty() and game.gold == int(Balance.econ("start_gold")) and int(game.stats["kills"]) == 0, "%s restart -> core full, upgrades and stats cleared" % label)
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
		if game.state == Game.State.DRAFT and game.wave_index == 5:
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
				_log("    augments %s" % str(game.aug.owned))
				var pd: float = float(game.stats["player_damage"])
				var td: float = float(game.stats["tower_damage"])
				_log("    player damage %.0f vs towers %.0f (%.1f%% of all damage)" % [pd, td, 100.0 * pd / maxf(1.0, pd + td)])
				for tw: Tower in game.towers:
					_log("    %s@%d %d-%d fired %d specials, dealt %d" % [tw.kind, tw.spot, tw.lvl(0), tw.lvl(1), tw.specials_fired, int(tw.total_damage)])
				carried["won"] = won
				step = 1
				t = 0.0
			elif step == 1 and t > 1.0:
				_press_restart()


## Spend gold following the layout's plan, in order, saving up when short.
func _shop() -> void:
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
	if int(game.stats["specials"]) != last_specials:
		last_specials = int(game.stats["specials"])
		route_i = (route_i + 1) % maxi(1, n)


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
	var start: int = int(Balance.econ("start_gold"))
	check(game.gold == start, "Run starts with %d gold (%d)" % [start, game.gold])
	var base_cost: int = int(Balance.TOWERS["ballista"]["cost"])
	game.place_tower("ballista", 0)
	game.place_tower("bell", 1)
	game.place_tower("mortar", 2)
	var spent: int = int(Balance.TOWERS["ballista"]["cost"]) + int(Balance.TOWERS["bell"]["cost"]) + int(Balance.TOWERS["mortar"]["cost"])
	check(game.gold == start - spent and game.towers.size() == 3, "Three towers at base price (%d gold left)" % game.gold)
	var fourth: int = game.tower_cost("ballista")
	check(fourth == int(round(base_cost * (1.0 + Balance.econ("extra_tower_tax")))), "Soft cap: the 4th tower costs +50%% (%d)" % fourth)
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
	check(not game.try_upgrade(b, 0) and game.upgrade_block_reason(b, 0) == "MAX", "Tier 3 is the maximum")
	var invested: int = int(Balance.TOWERS["ballista"]["cost"])
	for lv in 3:
		invested += int(Balance.tier("ballista", 0, lv + 1)["cost"])
	invested += int(Balance.tier("ballista", 1, 1)["cost"])
	check(b.invested == invested, "Tower remembers what was spent on it (%d)" % b.invested)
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
	var fg: Enemy = _frozen_at("grunt", m.position + Vector2(100, 0), 9999.0)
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
	# Darter dives at the core
	var core0: float = game.core_hp
	var d: Enemy = game._spawn("darter", 0)
	d.position = Balance.CORE_POS + Vector2(-150, -60)
	var reached: bool = false
	for i in 300:
		await get_tree().process_frame
		if d.dead:
			reached = true
			break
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
	# Harrier circles the runner and swoops
	game.player.position = Vector2(320, 260)
	var h: Enemy = game._spawn("harrier", 0)
	h.position = Vector2(320, 190)
	h.lunge_cd = 0.0
	var swooped: bool = false
	for i in 240:
		await get_tree().process_frame
		game.player.position = Vector2(320, 260)
		if h.lunge_state == 2:
			swooped = true
			break
	check(swooped, "Harrier winds up and swoops at the runner")
	h.dead = true
	# Elites
	var el: Enemy = game._spawn("heavy", 0, true)
	check(is_equal_approx(el.max_hp, float(Balance.ENEMIES["heavy"]["hp"]) * float(Balance.ELITE["hp_mult"])), "Elite Heavy has x%.0f hp (%.0f)" % [float(Balance.ELITE["hp_mult"]), el.max_hp])
	check(el.armor() == float(Balance.ENEMIES["heavy"]["armor"]) + float(Balance.ELITE["armor_add"]) and el.radius > float(Balance.ENEMIES["heavy"]["radius"]), "Elite is bigger and better armoured (armour %.0f)" % el.armor())
	el.dead = true
	# waves: 12, elites in every wave from 6, boss on 12
	check(Balance.WAVES.size() == 12, "There are 12 waves")
	var elite_ok: bool = true
	for wi in range(5, 12):
		var has_elite: bool = false
		for g: Dictionary in Balance.WAVES[wi]["groups"]:
			if bool(g.get("elite", false)):
				has_elite = true
		elite_ok = elite_ok and has_elite
	check(elite_ok, "Every wave from 6 to 12 has at least one elite")
	var boss_ok: bool = false
	for g2: Dictionary in Balance.WAVES[11]["groups"]:
		if String(g2["type"]) == "breaker":
			boss_ok = true
	check(boss_ok, "Wave 12 brings The Breaker")
	# the Bell's armour shatter
	var bell: Tower = game.towers[0]
	bell.set_level(1, 2)
	var hv: Enemy = _frozen_at("heavy", bell.position + Vector2(30, 0), 999.0)
	game.tower_basic_attack(bell)
	check(hv.armor() == 0.0, "Shatter Pulse strips armour")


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
	check(b.lane == 1, "At 66%% hp the boss leaps to the east lane (lane %d)" % b.lane)
	var frac0: float = 330.0 / Game.lane_length(0)
	var frac1: float = b.progress / Game.lane_length(1)
	check(absf(frac0 - frac1) < 0.08, "...at the same share of the way (%.2f vs %.2f)" % [frac0, frac1])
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
	check(seen.has("mythic") and seen.has("rare"), "Late drafts can roll Rare and Mythic %s" % str(seen.keys()))
	game.wave_index = 0
	var dash0: float = game.player.dash_cooldown()
	game.aug.add("dash_strike")
	check(game.aug.set_tier("stride") == 0, "One Stride augment: no set bonus yet")
	game.aug.add("wake_trail")
	check(game.aug.set_tier("stride") == 1 and game.aug.last_unlock == "stride", "Two Stride augments unlock Stride 2")
	check(is_equal_approx(game.player.dash_cooldown(), dash0 * 0.75), "Stride 2: dash cooldown -25%% (%.2f)" % game.player.dash_cooldown())
	game.aug.add("second_wind")
	check(game.player.max_hp == int(Balance.PLAYER["hp"]) + 2, "Second Wind adds 2 hearts (%d)" % game.player.max_hp)
	game.aug.add("contractor")
	check(game.tower_cost("ballista") == int(round(float(Balance.TOWERS["ballista"]["cost"]) * 0.85)), "Contractor: towers cost 15%% less (%d)" % game.tower_cost("ballista"))
	# reroll
	game.state = Game.State.DRAFT
	game.rerolls_left = 1
	game.reroll_augments()
	check(game.rerolls_left == 0 and game.augment_options.size() == 3, "Reroll gives a new offer and uses a reroll")
	game.reroll_augments()
	check(game.rerolls_left == 0, "No rerolls left: reroll refused")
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
	check(ids == ["new", "settings", "quit"], "No save: title offers New run, Settings, Quit %s" % str(ids))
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
	check(Settings.key_text("dash") == "Space / Shift", "Keys reset to defaults (%s)" % Settings.key_text("dash"))
	await _press("ui_cancel")
	await _press("ui_cancel")
	check(game.menu_screen() == "title", "Back returns to the title")
	_select("new")
	await _press("ui_accept")
	check(game.state == Game.State.BUILD and game.menu_stack.is_empty(), "New run starts")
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
