extends Node
## 0.39 Last Stand: headless bot, tests and screenshots. Not used in normal play (left out of the export).
##   godot --headless --fixed-fps 60 -- --stand=bot [--seed=N] [--char=id] [--endless=N] [--skill=0..1]
##   godot --headless --fixed-fps 60 -- --stand=test
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 -- --stand=shots --shots=DIR
## The bot aims the lens like a player: it reacts every few frames, moves the cursor at a capped speed with a
## little aim noise, sweeps through ready zones, and spends all its gold in each shop.

var game: Game
var arg: String = ""
var mode: String = "bot"
var t: float = 0.0
var fails: int = 0
var shot_dir: String = ""
var shots_taken: Dictionary = {}
var endless_target: int = 0
var skill: float = 0.7          # 0 = sloppy (slow, late), 1 = sharp
var aim: Vector2 = Vector2(320, 120)
var react_t: float = 0.0
var zone_goal: Tower = null
var lens_cycle: int = 0
var prev_state: int = -1
var chapter_log: Array[String] = []
var done: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var async_started: bool = false
var _last_half: int = -1

const LENS_ORDER: Array[String] = ["damage", "rate", "damage", "radius", "crit", "rate", "damage", "radius"]
const KIND_PREF: Array[String] = ["ballista", "coil", "mortar", "prism", "spore", "cds", "winch", "bell"]


func _ready() -> void:
	mode = arg.trim_prefix("--stand=")
	rng.seed = 7
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			game.rng.seed = int(a.split("=")[1])
			seed(int(a.split("=")[1]))
			rng.seed = int(a.split("=")[1]) * 31 + 7
		if a.begins_with("--shots="):
			shot_dir = a.split("=")[1]
		if a.begins_with("--endless="):
			endless_target = int(a.split("=")[1])
		if a.begins_with("--skill="):
			skill = clampf(float(a.split("=")[1]), 0.0, 1.0)
	Sfx.muted = true
	_log("mode=%s map=%s runner=%s seed=%d skill=%.2f" % [mode, Balance.MAP_ID, game.character, game.rng.seed, skill])


func _log(s: String) -> void:
	print("[stand] " + s)


func check(cond: bool, label: String) -> void:
	_log(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func finish() -> void:
	_log("RESULT %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _process(delta: float) -> void:
	t += delta
	if t > 3600.0:
		_log("timeout")
		fails += 1
		finish()
		return
	if mode == "test" or mode == "menushots":
		if not async_started:
			async_started = true
			if mode == "test":
				_tests()
			else:
				_menu_shots()
		return
	if done:
		return
	_play(delta)


## Wait `sec` seconds of game time (60 frames per second with --fixed-fps 60).
func _wait(sec: float) -> void:
	for i in maxi(1, int(round(sec * 60.0))):
		await get_tree().process_frame


func _shot(name: String) -> void:
	if shot_dir == "" or shots_taken.has(name):
		return
	shots_taken[name] = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
	_log("shot " + name)


# ================================================================ the bot
func _play(delta: float) -> void:
	if prev_state == Game.State.WAVE and game.state != Game.State.WAVE:
		chapter_log.append("ch %d: keep %d/%d, towers %d, wrecks %d, gold %d, kills %d, t %.0fs" % [
			game.wave_index, int(game.core_hp), int(game.core_max()), game.towers.size(), game.stand.wrecks.size(), game.gold,
			int(game.stats["kills"]), game.run_time])
		_log("  " + chapter_log[chapter_log.size() - 1])
	prev_state = game.state
	match game.state:
		Game.State.AUGMENT, Game.State.DRAFT:
			if shot_dir != "" and not shots_taken.has("draft"):
				_shot("draft")
				return
			var pick: int = _pick_card()
			_log("  draft %s -> %s" % [str(game.augment_options), game.augment_options[pick]])
			game.pick_augment(pick)
		Game.State.BUILD:
			if endless_target > 0 and game.wave_index - game.stand.chapters() >= endless_target:
				_end("ENDLESS TARGET")
				return
			_shop()
			if shot_dir != "":
				game.selected_tower = null
				if game.wave_index == 0 and not shots_taken.has("shop1"):
					_shot("shop1")
					return
				if game.wave_index == 1 and not shots_taken.has("shop2"):
					_shot("shop2")
					return
			game.start_wave()
		Game.State.WAVE:
			_aim(delta)
			var half: int = int(game.wave_time / 30.0)
			if half != _last_half:
				_last_half = half
				var near: int = _foes_near(Balance.CORE_POS, 70.0)
				_log("    m%.1f keep %d, foes %d (near keep %d), towers %d, wrecks %d, gold %d" % [game.stand.minute(), int(game.core_hp), game.enemies.size(), near, game.towers.size(), game.stand.wrecks.size(), game.gold])
			if shot_dir != "":
				var m: float = game.stand.minute()
				for mark: float in [0.5, 1.5, 3.0, 3.6, 5.5, 7.6, 9.0, 11.5]:
					if m >= mark and m < mark + 0.05:
						_shot("wave_%02d" % int(mark * 10.0))
		Game.State.VICTORY:
			if game.victory_offer and endless_target > 0:
				_log("  continue to Endless")
				game.continue_to_endless()
				return
			_end("VICTORY")
		Game.State.DEFEAT:
			_end("DEFEAT")


func _pick_card() -> int:
	# a light preference: lens cards and economy first, otherwise random (seeded)
	var best: int = rng.randi_range(0, game.augment_options.size() - 1)
	for i in game.augment_options.size():
		var a: Dictionary = Balance.AUGMENTS[game.augment_options[i]]
		if String(a.get("tag", "")) == "lens" and rng.randf() < 0.6:
			best = i
	return best


func _end(what: String) -> void:
	done = true
	if shot_dir != "":
		await _shot("end")
	_log("=== %s: %s at minute %.1f (chapter %d), keep %d, kills %d (elites %d), specials %d, gold earned %d, run %.0fs" % [
		game.character, what, game.stand.minute(), game.wave_index + 1, int(game.core_hp), int(game.stats["kills"]),
		int(game.stats["elites"]), int(game.stats["specials"]), int(game.stats["gold_earned"]), game.run_time])
	_log("    lens levels %s, augments %s" % [str(game.stand.lv), str(game.aug.owned)])
	for tw: Tower in game.towers:
		_log("    %s %s hp %d/%d fired %d specials, dealt %d" % [tw.kind, str(tw.levels), int(tw.hp), int(tw.hp_max), tw.specials_fired, int(tw.total_damage)])
	for row: Dictionary in game.damage_rows():
		_log("    dmg %-18s %9d  %5.1f%%" % [row["name"], int(row["damage"]), 100.0 * float(row["share"])])
	var src: Dictionary = game.stats.get("core_damage_by_source", {})
	_log("    keep damage by source %s" % str(src))
	finish()


## Cursor AI: pick a goal every reaction step, then glide to it at a capped speed.
func _aim(delta: float) -> void:
	var st: Stand = game.stand
	react_t -= delta
	if react_t <= 0.0:
		react_t = lerpf(0.30, 0.12, skill) * rng.randf_range(0.8, 1.25)
		aim = _choose_goal()
		aim += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * lerpf(10.0, 3.0, skill)
	var speed: float = lerpf(500.0, 1100.0, skill)
	st.cur = st.cur.move_toward(aim, speed * delta)


func _choose_goal() -> Vector2:
	var st: Stand = game.stand
	# sweep through a ready zone that has foes near it (the special is worth a short detour)
	if zone_goal != null:
		if not is_instance_valid(zone_goal) or zone_goal.wrecked or not zone_goal.is_ready() or st.cur.distance_to(zone_goal.position) < 6.0:
			zone_goal = null
		else:
			return zone_goal.position
	for tw: Tower in game.towers:
		if tw.is_ready() and tw.jam_t <= 0.0 and _foes_near(tw.position, 90.0) >= 3 and rng.randf() < lerpf(0.3, 0.8, skill):
			zone_goal = tw
			return tw.position
	# else the best spot for the lens: many foes, weighted by how close they are to the keep or a tower
	var r: float = st.radius()
	var best: Vector2 = st.cur
	var best_s: float = 0.0
	for e: Enemy in game.enemies:
		if e.dead:
			continue
		var s: float = 0.0
		for o: Enemy in game.enemies:
			if not o.dead and o.body().distance_to(e.body()) <= r * 0.85:
				var d: float = o.position.distance_to(Balance.CORE_POS)
				var w: float = 1.0 + 2.0 * clampf(1.0 - d / 260.0, 0.0, 1.0)
				if o.siege != null:
					w += 2.0
				if o.is_boss() or o.chief:
					w += 1.5
				s += w
		# a little stickiness: staying put is cheaper than a long jump
		s -= e.body().distance_to(st.cur) * 0.004
		if s > best_s:
			best_s = s
			best = e.body()
	return best


func _foes_near(p: Vector2, r: float) -> int:
	var n: int = 0
	for e: Enemy in game.enemies:
		if not e.dead and e.position.distance_to(p) <= r:
			n += 1
	return n


## Spend everything: rebuild, repair, new towers in a ring round the keep, then lens levels / upgrades in turn.
func _shop() -> void:
	var st: Stand = game.stand
	for w: Tower in st.wrecks.duplicate():
		if st.rebuild_cost(w) <= game.gold:
			st.try_rebuild(w)
	for _r in 5:
		if game.core_hp < game.core_max() * 0.75 and st.repair_cost() <= game.gold:
			st.try_repair()
	# new towers while there is room (prefer the runner's own, then the list)
	var want: int = mini(st.max_towers(), 2 + 2 * game.wave_index)
	for _guard in 6:
		if st.tower_total() >= want:
			break
		var kind: String = ""
		var order: Array[String] = []
		if game.runner_tower() in ["ballista", "mortar", "coil", "prism", "spore"]:
			order.append(game.runner_tower())   # the runner's own tower first when it deals damage
		order.append_array(KIND_PREF)
		if game.towers.size() >= 2:
			order.erase("bell")   # one support tower is plenty
			order.append("bell")
		for k: String in order:
			if k != "" and st.offered(k) and not game.kind_full(k) and game.tower_cost(k) <= game.gold:
				kind = k
				break
		if kind == "" or game.gold - game.tower_cost(kind) < 0:
			break
		if not _place(kind):
			break
	# the rest: lens level and tower upgrades in turn, cheapest affordable first
	for _guard in 60:
		var bought: bool = false
		var stat: String = LENS_ORDER[lens_cycle % LENS_ORDER.size()]
		var up: Array = _best_upgrade()
		var lc: int = st.level_cost(stat)
		var lens_turn: bool = lens_cycle % 3 != 2 or up.is_empty()   # two lens levels per tower upgrade
		if lens_turn and lc <= game.gold:
			if st.buy_level(stat):
				lens_cycle += 1
				bought = true
		elif not up.is_empty() and int(up[2]) <= game.gold:
			if game.try_upgrade(up[0], int(up[1])):
				st.refresh_tower_hp(up[0])
				lens_cycle += 1
				bought = true
		elif lc <= game.gold and st.buy_level(stat):
			lens_cycle += 1
			bought = true
		if not bought:
			break
	_log("  shop ch %d: towers %s, lens %s, gold left %d" % [game.wave_index + 1, str(game.towers.map(func(x: Tower) -> String: return "%s%s" % [x.kind, str(x.levels)])), str(st.lv), game.gold])


func _best_upgrade() -> Array:
	var best: Array = []
	var best_c: int = 1 << 30
	for tw: Tower in game.towers:
		var main: int = maxi(0, game.max_path(tw))
		for p: int in [main, (main + 1) % tw.levels.size()]:
			if game.upgrade_block_reason(tw, p) != "":
				continue
			var c: int = game.upgrade_cost(tw, p)
			if c < best_c:
				best_c = c
				best = [tw, p, c]
			break
	return best


func _place(kind: String) -> bool:
	var n: int = game.towers.size() + game.stand.wrecks.size()
	for ring: float in [78.0, 96.0, 62.0, 116.0]:
		for k in 16:
			var ang: float = TAU * (float(n) / 6.0) + k * TAU / 16.0 * (1 if k % 2 == 0 else -1) * 0.5
			var p: Vector2 = Balance.CORE_POS + Vector2(cos(ang) * ring * 1.25, sin(ang) * ring * 0.8)
			if p.y > Hud.BUILD_BAR_Y - 14.0 or p.y < 40.0:
				continue
			if game.placement_block(p) != "":
				continue
			if game.place_tower_at(kind, p):
				return true
	return false


# ================================================================ tests
func _tests() -> void:
	await get_tree().process_frame
	var st: Stand = game.stand
	check(Balance.MODE == "stand" and st.on(), "Hollow Hill loads in Last Stand mode")
	check(Balance.LANES.size() == int(Stand.num("lanes", 64)), "radial lanes: %d" % Balance.LANES.size())
	var ends_ok: bool = true
	for lane: Array in Balance.LANES:
		var last: Vector2 = lane[lane.size() - 1]
		var d: Vector2 = last - Balance.CORE_POS
		var k: float = pow(d.x / Stand.num("bastion_rx", 30.0), 2.0) + pow(d.y / Stand.num("bastion_ry", 15.0), 2.0)
		if k > 1.3 or k < 0.7:
			ends_ok = false
	check(ends_ok, "every lane ends on the bastion's foot")
	# the start draft offers only Last Stand cards
	var only_ls: bool = not game.augment_options.is_empty()
	for id: String in game.augment_options:
		if not id.begins_with("ls_"):
			only_ls = false
	check(only_ls, "start draft offers only Last Stand cards %s" % str(game.augment_options))
	game.pick_augment(0)
	await _wait(0.1)
	check(game.state == Game.State.BUILD, "after the draft: the shop")
	check(st.offers.size() == 3 and st.offers.has(game.runner_tower()), "shop sells 3 kinds incl. the runner's own %s" % str(st.offers))
	var q1: Array[Dictionary] = st.chapter_queue(0)
	st._chapters.clear()
	var q2: Array[Dictionary] = st.chapter_queue(0)
	check(q1.size() > 30 and q1.size() == q2.size() and str(q1) == str(q2), "chapter 1 queue is seeded (%d foes)" % q1.size())
	var chief: bool = false
	var max_t: float = 0.0
	for e: Dictionary in q1:
		chief = chief or bool(e.get("chief", false))
		max_t = maxf(max_t, float(e["t"]))
	check(chief, "chapter 1 ends with a boss group")
	# shop rules
	game.gold = 5000
	var not_sold: String = ""
	for k: String in Balance.TOWER_ORDER:
		if not st.offered(k):
			not_sold = k
			break
	check(not game.place_tower_at(not_sold, Vector2(250, 180)), "a kind the shop doesn't sell is refused (%s)" % not_sold)
	var placed: int = 0
	for i in 8:
		var ang: float = TAU * i / 8.0
		if game.place_tower_at(st.offers[i % 3], Balance.CORE_POS + Vector2(cos(ang) * 110.0, sin(ang) * 70.0)):
			placed += 1
	check(placed == st.max_towers() and game.towers.size() == st.max_towers(), "at most %d towers (placed %d)" % [st.max_towers(), placed])
	var tw: Tower = game.towers[0]
	check(tw.hp > 0.0 and is_equal_approx(tw.hp, tw.hp_max), "towers start at full health (%d)" % int(tw.hp))
	# lens levels
	var d0: float = st.damage()
	var g0: int = game.gold
	var c0: int = st.level_cost("damage")
	check(st.buy_level("damage") and st.damage() > d0 and game.gold == g0 - c0, "lens damage level costs %dg and raises the damage (%.1f -> %.1f)" % [c0, d0, st.damage()])
	var r0: float = st.radius()
	st.buy_level("radius")
	check(st.radius() > r0, "lens radius level (%.0f -> %.0f)" % [r0, st.radius()])
	# the clicks in the shop panel
	var rr: Rect2 = st.shop_rects()["lv:rate"]
	var rate0: int = int(st.lv["rate"])
	check(st.shop_click(rr.get_center()) and int(st.lv["rate"]) == rate0 + 1, "clicking the Tick rate button buys a level")
	# a chapter: the lens ticks, hits are credited to the Lens row
	game.start_wave()
	game.spawn_queue.clear()
	var foe: Enemy = game._spawn("heavy", 5)
	foe.position = Vector2(140, 90)
	foe.stun_t = 999.0
	foe.max_hp = 99999.0
	foe.hp = foe.max_hp
	st.cur = foe.body()
	await _wait(1.05)
	var lens_dmg: float = float(game.stats["damage_by"].get("cursor", 0.0))
	check(lens_dmg > 0.0 and foe.hp < foe.max_hp, "the lens ticks foes inside it (%.0f damage, %d ticks)" % [lens_dmg, st.tick_n])
	var row_ok: bool = false
	for row: Dictionary in game.damage_rows():
		if String(row["name"]) == "Lens":
			row_ok = true
	check(row_ok, "damage breakdown has a Lens row")
	st.cur = Vector2(600, 330)
	await _wait(0.05)
	var lens1: float = float(game.stats["damage_by"].get("cursor", 0.0))
	await _wait(0.6)
	check(is_equal_approx(float(game.stats["damage_by"].get("cursor", 0.0)), lens1), "a foe outside the lens takes no lens damage")
	# a special fires when the lens centre enters a ready zone
	var ready: Tower = null
	for t2: Tower in game.towers:
		if t2.is_ready():
			ready = t2
			break
	var sp0: int = int(game.stats["specials"])
	if ready != null:
		st.cur = ready.position + Vector2(60, 0)
		await _wait(0.1)
		st.cur = ready.position
		await _wait(0.1)
	check(ready != null and int(game.stats["specials"]) > sp0, "the lens centre entering a ready zone fires the special")
	# towers take damage and become wrecks
	var victim: Tower = game.towers[game.towers.size() - 1]
	st.damage_tower(victim, victim.hp + 1.0, null)
	check(victim.wrecked and st.wrecks.has(victim) and not game.towers.has(victim), "a tower at 0 health becomes a wreck")
	check(st.tower_total() == st.max_towers(), "a wreck still takes a tower slot")
	# a foe walking past a tower stops to hit it
	var tg: Tower = game.towers[0]
	var hitter: Enemy = game._spawn("grunt", 0)
	hitter.position = tg.position + Vector2(10, 0)
	var thp: float = tg.hp
	await _wait(2.0)
	check(tg.hp < thp or hitter.siege == tg, "a ground foe next to a tower attacks it (hp %d -> %d)" % [int(thp), int(tg.hp)])
	# the boss and the rout
	game.spawn_queue.clear()
	var boss: Enemy = game._spawn("heavy", 20)
	boss.chief = true
	st.chiefs_spawned = true
	await _wait(0.1)
	game._kill(boss, false, false, null)
	await _wait(0.2)
	check(st.routed, "killing the chapter boss routs the rest")
	await _wait(3.0)
	check(game.state == Game.State.DRAFT, "after the rout: a draft (state %d)" % game.state)
	if game.state == Game.State.DRAFT:
		game.pick_augment(0)
		await _wait(0.1)
	check(game.state == Game.State.BUILD and game.wave_index == 1, "then the shop of chapter 2")
	# rebuild a wreck for half its cost
	var g1: int = game.gold
	var rc: int = st.rebuild_cost(victim)
	check(rc == int(round(victim.invested * 0.5)) or game.has_upgrade("ls_rebuild"), "rebuild costs half the invested gold (%d of %d)" % [rc, victim.invested])
	check(st.try_rebuild(victim) and game.towers.has(victim) and game.gold == g1 - rc, "the wreck is rebuilt with its upgrades")
	# save and continue
	var snap: Dictionary = SaveGame.snapshot(game)
	check(snap.has("stand") and int((snap["stand"] as Dictionary).get("lv", {}).get("damage", 0)) == int(st.lv["damage"]), "the run save holds the Last Stand state")
	st.lv["damage"] = 0
	SaveGame.apply(game, snap)
	check(int(st.lv["damage"]) == 1, "loading the save restores the lens levels")
	check(SaveGame.path(1) != SaveGame.path(0), "Last Stand saves to its own slot")
	finish()


## The Last Stand menus (under a display, --shots=DIR): its title page, its map select, the runner select.
func _menu_shots() -> void:
	await _wait(0.3)
	game.menu_stack.clear()
	game.state = Game.State.TITLE
	game.open_menu("title")
	game.open_menu("stand")
	await _wait(0.5)
	await _shot("menu_stand")
	game.open_stand_select()
	await _wait(0.5)
	await _shot("menu_stand_maps")
	game.pick_map(String(Balance.STAND_MAPS[0]["id"]))
	await _wait(0.5)
	await _shot("menu_stand_runner")
	finish()
