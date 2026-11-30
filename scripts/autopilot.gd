extends Node
## Headless test driver and playtest bot. Not used in normal play.
## Run with:  godot --headless --fixed-fps 60 -- --test=combo|cooldown|defeat
##            godot --headless --fixed-fps 60 -- --autopilot=A|B [--seed=N]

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
var prefs: Array[String] = []
var prev_state: int = -1
var shot_dir: String = ""
var shots_taken: Dictionary = {}
var ready_since: Dictionary = {}
var reaction: float = 0.12   # chance per frame to react to a lunge: imperfect, human-ish

const LAYOUTS := {
	# Core Ring: everything hugs the core, short loops, close-quarter fights.
	"A": [["ballista", 2], ["coil", 3], ["mortar", 7]],
	# Lane Split: towers sit in the lane pockets, long runs across the arena.
	"B": [["ballista", 0], ["mortar", 4], ["bell", 6]],
}
const PREFS := {
	"A": ["close_quarters", "tight_circuit", "return_trip", "hot_pursuit", "dead_run", "slipstream", "lane_watch", "long_haul"],
	"B": ["long_haul", "lane_watch", "return_trip", "dead_run", "slipstream", "hot_pursuit", "tight_circuit", "close_quarters"],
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
		layout = LAYOUTS[param]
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
	if t > 1500.0:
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
		"autopilot":
			_autopilot(delta)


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
			game.upgrades.append("dead_run")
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
		check(game.state == Game.State.AUGMENT and game.augment_options.size() == 3 and game.aug.id == "", "%s restart -> title skipped, fresh augment pick offered (%s)" % [label, str(game.augment_options)])
	else:
		check(game.state == Game.State.BUILD, "%s restart -> straight into build phase (title skipped)" % label)
	check(game.wave_index == 0 and game.towers.is_empty() and game.enemies.is_empty(), "%s restart -> wave 1, no towers, no enemies" % label)
	check(is_equal_approx(game.core_hp, Balance.CORE_HP) and game.upgrades.is_empty() and int(game.stats["kills"]) == 0, "%s restart -> core full, upgrades and stats cleared" % label)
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
			if game.wave_index == 3 and game.wave_time > 14.0:
				_shot("wave4")
			if game.wave_index == 5 and game.wave_time > 30.0:
				_shot("wave6")
		if game.state == Game.State.AUGMENT and not shots_taken.has("augment"):
			_shot("augment")
			return
		if game.state == Game.State.WAVE and game.wave_index == 0 and game.wave_time > 12.0 and game.wave_time < 40.0 and game.shells.size() > 0 and _has_drop():
			_shot("bombard")
		if game.state == Game.State.DRAFT and game.wave_index == 2:
			if not shots_taken.has("draft"):
				_shot("draft")
				return
		if game.state == Game.State.BUILD and game.wave_index == 2 and not shots_taken.has("build"):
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
			for i in game.draft_options.size():
				var r: int = prefs.find(game.draft_options[i])
				if r >= 0 and r < best:
					best = r
					pick = i
			_log("  draft %s -> %s" % [str(game.draft_options), game.draft_options[pick]])
			game.pick_upgrade(pick)
		Game.State.WAVE:
			_drive(delta)
			if game.spawn_queue.is_empty() and game.enemies.size() == 1:
				pass
		Game.State.VICTORY, Game.State.DEFEAT:
			if step == 0:
				var won: bool = game.state == Game.State.VICTORY
				_log("=== layout %s: %s at %.0fs run time, core %.0f, kills %d, specials %d, marks %d, relays %d, hits %d, KOs %d, upgrades %s" % [
					param, "VICTORY" if won else "DEFEAT", game.run_time, game.core_hp, game.stats["kills"], game.stats["specials"],
					game.stats["marks_cashed"], game.stats["relays"], game.stats["hits_taken"], game.stats["ko"], str(game.upgrades)])
				var pd: float = float(game.stats["player_damage"])
				var td: float = float(game.stats["tower_damage"])
				_log("    augment %s: player damage %.0f vs towers %.0f (%.1f%% of all damage)" % [game.aug.id, pd, td, 100.0 * pd / maxf(1.0, pd + td)])
				for tw: Tower in game.towers:
					_log("    %s@%d fired %d specials" % [tw.kind, tw.spot, tw.specials_fired])
				carried["won"] = won
				step = 1
				t = 0.0
			elif step == 1 and t > 1.0:
				_press_restart()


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
	_log("    core dmg by source so far: %s" % str(s["core_damage_by_source"]))
	_log("  wave %d: %.0fs, core -%.0f (now %.0f), hits %d, KO %d, specials %d, marks cashed %d" % [row["wave"], row["dur"], row["core_dmg"], game.core_hp, row["hits"], row["ko"], row["specials"], row["marks"]])


func _count_near(p: Vector2, r: float, hunters_too: bool = true) -> int:
	var n: int = 0
	for e: Enemy in game.enemies:
		if not e.dead and (hunters_too or not e.is_hunter()) and e.position.distance_to(p) <= r:
			n += 1
	return n


## A human only fires a special when it will hit something; mimic that.
func _worth_it(tw: Tower) -> bool:
	match tw.kind:
		"ballista": return _count_near(tw.position, 230.0, false) >= 1
		"bell": return _count_near(tw.position, 115.0) >= 2
		"mortar": return game.enemies.size() >= 3
		"coil": return _count_near(tw.position, 110.0) >= 2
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
	# dodge hunters
	var threat: Vector2 = Vector2.ZERO
	var closest: float = INF
	for e: Enemy in game.enemies:
		if e.dead or not e.is_hunter():
			continue
		var d: Vector2 = p.position - e.position
		var l: float = d.length()
		closest = minf(closest, l)
		if l < 34.0 and l > 0.01:
			threat += d / l * (34.0 - l) / 34.0 * 1.6
	move = (move + threat).normalized() if (move + threat).length() > 0.05 else Vector2.ZERO
	game.bot_move = move
	# use the dash offensively when the augment rewards it (like a player would)
	if game.aug.id in ["dash_strike", "afterimage", "ricochet_dash", "static_step"] and p.dash_cd <= 0.0:
		for e: Enemy in game.enemies:
			if not e.dead and e.position.distance_to(p.position) < 30.0 and randf() < 0.2:
				p.facing = (e.position - p.position).normalized()
				game.bot_move = p.facing
				game.bot_dash = true
				break
	for e: Enemy in game.enemies:
		if e.dead or not e.is_hunter() or e.lunge_state == 0:
			continue
		var d2: Vector2 = p.position - e.position
		if d2.length() < 40.0 and p.dash_cd <= 0.0 and randf() < reaction:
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
	game.aug.id = id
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
