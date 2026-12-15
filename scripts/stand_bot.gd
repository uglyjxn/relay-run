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
var shot_wait: int = 0   # frames to hold still while a screenshot is taken
var shot_pending: String = ""   # screenshot to take once the hold ends (lets reroll flips and pops settle)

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
	Sfx.muted = not OS.get_cmdline_user_args().has("--sound")   # 0.44b: --sound runs every sound hook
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
	if mode == "queues":
		_dump_queues()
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
## 0.44: wait out the short "cleared" beat after a wave (headless frames are short, so count by phase, not time).
func _past_cleared(st: Stand) -> void:
	for i in 6000:
		if st.phase != "cleared":
			return
		await get_tree().process_frame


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
	var st0: Stand = game.stand
	if shot_wait > 0:
		shot_wait -= 1
		return
	if shot_pending != "":
		_shot(shot_pending)
		shot_pending = ""
		shot_wait = 6
		return
	if st0.phase == "push" or st0.phase == "cleared":
		return
	if st0.phase == "shop" or st0.phase == "place":
		if endless_target > 0 and game.wave_index - st0.chapters() >= endless_target:
			_end("ENDLESS TARGET")
			return
		if st0.phase == "shop":
			if shot_dir != "":
				for mark: int in [1, 5, 9]:
					if st0.level == mark and not shots_taken.has("shop_l%d" % mark) and shot_pending == "":
						shot_pending = "shop_l%d" % mark   # the shop as it opens, before the bot buys
						shot_wait = 45
						return
			_shop()
			st0.to_place()
			return
		_arrange()
		if shot_dir != "":
			for mark2: int in [5, 9]:
				if st0.level == mark2 and not shots_taken.has("place_l%d" % mark2) and shot_pending == "":
					shot_pending = "place_l%d" % mark2
					shot_wait = 45
					return
		st0.fight()
		return
	match game.state:
		Game.State.AUGMENT, Game.State.DRAFT:
			game.pick_augment(_pick_card())
		Game.State.BUILD:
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
	_log("    level %d, lens levels %s, augments %s" % [game.stand.level, str(game.stand.lv), str(game.aug.owned)])
	for tw: Tower in game.towers:
		_log("    %s L%d %s hp %d/%d fired %d specials, dealt %d" % [tw.kind, tw.mlv, str(tw.levels), int(tw.hp), int(tw.hp_max), tw.specials_fired, int(tw.total_damage)])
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


## 0.40 shop: rebuild, repair, towers that merge or fill the six slots, a card or two, the free reroll, then lens levels.
func _shop() -> void:
	var st: Stand = game.stand
	var sh: StandShop = st.shop
	for w: Tower in st.wrecks.duplicate():
		if st.rebuild_cost(w) <= game.gold:
			st.try_rebuild(w)
	for _r in 5:
		if game.core_hp < game.core_max() * 0.75 and st.repair_cost() <= game.gold:
			st.try_repair()
	for pass_i in 2:
		var bought: bool = false
		# towers: complete merges first, then kinds you already have, then fill the field
		for _g in 3:
			var best: int = -1
			var best_s: float = 0.0
			for i in sh.towers_offer.size():
				var o: Dictionary = sh.towers_offer[i]
				if bool(o["sold"]) or int(o["price"]) > game.gold:
					continue
				var kind: String = String(o["kind"])
				var have: int = sh.copies(kind, int(o["lv"]))
				var owned: int = _owned_towers()
				var sc: float = 0.0
				if have >= 2:
					sc = 10.0
				elif have == 1 and sh.bench.size() < 3:
					sc = 5.0
				elif owned < st.max_towers():
					sc = 3.0 - KIND_PREF.find(kind) * 0.2
				if kind == "bell" and have == 0 and owned >= 2:
					sc -= 2.0
				if int(o["lv"]) >= 2:
					sc += 3.0
				if sc > best_s:
					best_s = sc
					best = i
			if best < 0:
				break
			if sh.buy_tower(best):
				bought = true
		# a card when there is gold to spare (lens cards first)
		for i in sh.augs_offer.size():
			var a: Dictionary = sh.augs_offer[i]
			if bool(a["sold"]) or int(a["price"]) > game.gold - 30:
				continue
			var tag: String = String(Balance.AUGMENTS[String(a["id"])].get("tag", ""))
			if tag == "lens" or tag == "rampart" or rng.randf() < 0.5:
				sh.buy_aug(i)
		if pass_i == 0 and sh.reroll_cost() == 0:
			sh.reroll()   # the free reroll
		elif not bought:
			break
	# the rest: lens levels
	for _guard in 30:
		var stat: String = LENS_ORDER[lens_cycle % LENS_ORDER.size()]
		if st.level_cost(stat) > game.gold or not st.buy_level(stat):
			break
		lens_cycle += 1
	_log("  shop L%d ch %d: field %s, bench %s, lens %s, gold left %d" % [st.level, game.wave_index + 1,
		str(game.towers.map(func(x: Tower) -> String: return "%s%d" % [x.kind, x.mlv])),
		str(sh.bench.map(func(b: Dictionary) -> String: return "%s%d" % [b["kind"], b["lv"]])), str(st.lv), game.gold])


func _owned_towers() -> int:
	return game.stand.tower_total() + game.stand.shop.bench.size()


## Placement: fill the six slots with the highest levels; swap a weaker field tower for a stronger bench one.
func _arrange() -> void:
	var st: Stand = game.stand
	var sh: StandShop = st.shop
	for _g in 12:
		if sh.bench.is_empty():
			break
		var bi: int = 0
		for i in sh.bench.size():
			if int(sh.bench[i]["lv"]) > int(sh.bench[bi]["lv"]):
				bi = i
		if st.tower_total() >= st.max_towers():
			var weakest: Tower = null
			for tw: Tower in game.towers:
				if weakest == null or tw.mlv < weakest.mlv:
					weakest = tw
			if weakest == null or weakest.mlv >= int(sh.bench[bi]["lv"]):
				break
			var spot: Vector2 = weakest.position
			sh.unplace(weakest)
			sh.place_from_bench(bi, spot)
			continue
		if not _place_bench(bi):
			break


func _place_bench(bi: int) -> bool:
	var n: int = game.towers.size() + game.stand.wrecks.size()
	for ring: float in [78.0, 96.0, 62.0, 116.0]:
		for k in 16:
			var ang: float = TAU * (float(n) / 6.0) + k * TAU / 16.0 * (1 if k % 2 == 0 else -1) * 0.5
			var p: Vector2 = Balance.CORE_POS + Vector2(cos(ang) * ring * 1.25, sin(ang) * ring * 0.8)
			if p.y > Hud.BUILD_BAR_Y - 14.0 or p.y < 40.0:
				continue
			if game.placement_block(p) != "":
				continue
			if game.stand.shop.place_from_bench(bi, p):
				return true
	return false


# ================================================================ tests
## 0.43 waves mode: a fallen keep loses the wave (shop, no trophy), the keep refills, wrecks stand again, a won wave pays a trophy.
func _waves_checks(st: Stand, victim: Tower) -> void:
	var w0: int = game.wave_index
	var t0: int = st.trophies
	var walker: Enemy = game._spawn("grunt", 12)
	walker.place_on_lane(12, 200.0)
	game.core_hp = 0.0
	await _wait(0.2)
	check(st.phase == "cleared", "the WAVE LOST banner gets a moment on the field before the shop (phase %s)" % st.phase)
	await _past_cleared(st)
	check(game.state == Game.State.BUILD and st.phase == "shop" and game.wave_index == w0 + 1, "a fallen keep loses the wave and opens the shop (state %d, phase %s, wave %d)" % [game.state, st.phase, game.wave_index])
	check(st.trophies == t0 and st.results.size() >= 1 and st.results[st.results.size() - 1] == 0, "a lost wave pays no trophy")
	check(walker.dead or not game.enemies.has(walker), "the foes leave when the wave is lost")
	check(not victim.wrecked and game.towers.has(victim) and victim.hp >= victim.hp_max - 0.5, "wrecks stand again, whole and free, in the shop")
	st.fight()
	await _wait(0.3)
	check(game.state == Game.State.WAVE and game.core_hp >= game.core_max() - 0.5, "the next wave starts with the keep whole (%d/%d)" % [int(game.core_hp), int(game.core_max())])
	game.spawn_queue.clear()
	game.pending_summons.clear()
	for e: Enemy in game.enemies:
		e.dead = true
	await _wait(0.3)
	await _past_cleared(st)
	check(st.trophies == t0 + 1 and st.phase == "shop", "a won wave pays a trophy (%d) and opens the shop" % st.trophies)
	st.fight()
	await _wait(0.2)


func _tests() -> void:
	await get_tree().process_frame
	var st: Stand = game.stand
	check(Balance.MODE == "stand" and st.on(), "the Last Stand map loads in Last Stand mode")
	var lok: Array = Balance.STAND.get("lane_ok", [])
	check(Balance.LANES.size() == (lok.size() if not lok.is_empty() else int(Stand.num("lanes", 64))), "radial lanes: %d" % Balance.LANES.size())
	var ends_ok: bool = true
	for lane: Array in Balance.LANES:
		var last: Vector2 = lane[lane.size() - 1]
		var d: Vector2 = last - Balance.CORE_POS
		var k: float = pow(d.x / Stand.num("bastion_rx", 30.0), 2.0) + pow(d.y / Stand.num("bastion_ry", 15.0), 2.0)
		if k > 1.3 or k < 0.7:
			ends_ok = false
	check(ends_ok, "every lane ends on the bastion's foot")
	# 0.40: the run opens in the shop (no draft): 3 towers (the runner's own first) and 3 Last Stand cards
	var sh: StandShop = st.shop
	check(game.state == Game.State.BUILD and st.phase == "shop", "the run starts in the shop (state %d, phase %s)" % [game.state, st.phase])
	check(sh.towers_offer.size() == 3 and String(sh.towers_offer[0]["kind"]) == game.runner_tower(), "the first shop sells 3 towers, the runner's own first")
	var only_ls: bool = sh.augs_offer.size() == 3
	for o: Dictionary in sh.augs_offer:
		if not String(o["id"]).begins_with("ls_"):
			only_ls = false
	check(only_ls, "the shop offers 3 Last Stand cards")
	var q1: Array[Dictionary] = st.chapter_queue(0)
	st._chapters.clear()
	var q2: Array[Dictionary] = st.chapter_queue(0)
	check(q1.size() > 10 and q1.size() == q2.size() and str(q1) == str(q2), "chapter 1 queue is seeded (%d foes)" % q1.size())
	var chief: bool = false
	for e: Dictionary in q1:
		chief = chief or bool(e.get("chief", false))
	if st.waves_mode():
		# 0.43: 10 short waves, bosses on 5 and 10 only
		var chief5: bool = false
		for e5: Dictionary in st.chapter_queue(4):
			chief5 = chief5 or bool(e5.get("chief", false))
		check(not chief and chief5 and st.chapters() == 10, "wave 1 has no boss, wave 5 ends with a boss group (%d waves)" % st.chapters())
		st._chapters.clear()
	else:
		check(chief, "chapter 1 ends with a boss group")
	# buying, rerolls, freeze
	game.gold = 5000
	var g0: int = game.gold
	check(sh.buy_tower(0) and sh.bench.size() == 1 and bool(sh.towers_offer[0]["sold"]) and game.gold == g0 - int(sh.towers_offer[0]["price"]), "buying a tower puts it on the bench")
	check(not sh.buy_tower(0), "a sold offer can't be bought again")
	g0 = game.gold
	if sh.one_freeze():
		# 0.43 (jan: like Oaken Tower): a small flat price that only rises after many rerolls in one shop
		var rc0: int = sh.reroll_cost()
		check(rc0 == 5 and sh.reroll() and game.gold == g0 - rc0 and sh.reroll_cost() == rc0, "rerolls cost a flat %d" % rc0)
		sh.rerolls = 15
		check(sh.reroll_cost() == rc0 + 2, "after 15 rerolls the price climbs (%d)" % sh.reroll_cost())
		sh.rerolls = 1
	else:
		check(sh.reroll_cost() == 0 and sh.reroll() and game.gold == g0, "the first reroll in a shop is free")
		var rc1: int = sh.reroll_cost()
		check(rc1 > 0 and sh.reroll() and game.gold == g0 - rc1 and sh.reroll_cost() > rc1, "then rerolls cost gold and ramp (%d, then %d)" % [rc1, sh.reroll_cost()])
	var a0: String = String(sh.augs_offer[0]["id"])
	check(sh.buy_aug(0) and game.aug.has(a0), "buying a card gives it at once (%s)" % a0)
	var before: String = str(sh.towers_offer.map(func(o: Dictionary) -> String: return String(o["kind"])))
	if sh.one_freeze():
		# 0.43: one card frozen at a time, free; it survives rerolls and the next shop
		var fo: Dictionary = sh.towers_offer[1]
		sh.toggle_card_freeze(false, 1)
		check(bool(fo.get("frz", false)), "a card can be frozen")
		sh.reroll()
		sh.open()
		check(sh.towers_offer[1] == fo, "the frozen card stays through a reroll and the next shop")
		sh.toggle_card_freeze(true, 0)
		check(not bool(fo.get("frz", false)) and bool(sh.augs_offer[0].get("frz", false)), "freezing another card thaws the first (one at a time)")
		sh.toggle_card_freeze(true, 0)
	else:
		check(sh.toggle_freeze() and sh.frozen, "freeze the shop")
		sh.open()
		check(str(sh.towers_offer.map(func(o: Dictionary) -> String: return String(o["kind"]))) == before and sh.reroll_cost() == 0, "a frozen shop opens with the same towers (and a free reroll)")
		check(not sh.toggle_freeze() and sh.freeze_wait == int(StandShop.num("freeze_every", 3)), "freeze then waits %d shops" % sh.freeze_wait)
		for _i in sh.freeze_wait:
			sh.open()
		check(sh.freeze_ready(), "freeze is ready again after %d shops" % int(StandShop.num("freeze_every", 3)))
	# merging: 3 alike on the bench -> level 2; with a copy on the field the field tower levels up in place
	sh.bench.clear()
	for _i in 2:
		sh.bench.append({"kind": "ballista", "lv": 1, "paid": 60})
	sh.towers_offer[0] = {"kind": "ballista", "lv": 1, "price": 60, "sold": false}
	check(sh.buy_tower(0) and sh.bench.size() == 1 and int(sh.bench[0]["lv"]) == 2 and int(sh.bench[0]["paid"]) == 180, "3 Ballistas on the bench merge into a level 2 (%s)" % str(sh.bench))
	sh.bench.clear()
	var spot: Vector2 = Balance.CORE_POS + Vector2(110, 0)
	sh.bench.append({"kind": "mortar", "lv": 1, "paid": 60})
	check(sh.place_from_bench(0, spot) and game.towers.size() == 1 and game.towers[0].mlv == 1, "a bench tower placed on the field")
	sh.bench.append({"kind": "mortar", "lv": 1, "paid": 60})
	sh.bench.append({"kind": "mortar", "lv": 1, "paid": 60})
	sh.merge_all()
	var mt: Tower = game.towers[0]
	check(sh.bench.is_empty() and mt.mlv == 2 and mt.position.is_equal_approx(spot) and mt.lvl(0) == 1 and mt.lvl(2) == 1, "the field Mortar becomes Cluster Shells in place (levels %s)" % str(mt.levels))
	check(mt.hp_max > st.tower_hp_max(Tower.new()) * 0.0 and is_equal_approx(mt.hp, mt.hp_max), "a merged tower is at full health (%d)" % int(mt.hp))
	for _i in 2:
		sh.bench.append({"kind": "mortar", "lv": 2, "paid": 180})
	sh.merge_all()
	check(mt.mlv == 3 and mt.lvl(0) == 3 and mt.look_key().contains("mortar_0_2"), "3 level 2s make Hellfire (L3, look %s)" % mt.look_key())
	var dm2: float = game.basic_damage_mult(mt)
	check(dm2 >= float((Stand.sect("merge")["dmg"] as Array)[2]) * 0.99, "a level 3 hits harder (x%.2f)" % dm2)
	# the field cap, selling
	for i in 7:
		sh.bench.append({"kind": Balance.TOWER_ORDER[i % 8], "lv": 1, "paid": 60})
	var placed: int = 1
	for i in 7:
		var ang: float = TAU * (i + 1) / 8.0
		if sh.place_from_bench(0, Balance.CORE_POS + Vector2(cos(ang) * 120.0, sin(ang) * 80.0)):
			placed += 1
	check(placed == st.max_towers() and game.towers.size() == st.max_towers(), "at most %d towers on the field (placed %d)" % [st.max_towers(), placed])
	g0 = game.gold
	var bp: int = int(sh.bench[0]["paid"])
	sh.sell_bench(0)
	check(game.gold == g0 + bp, "selling from the bench refunds in full")
	var sold_t: Tower = game.towers[game.towers.size() - 1]
	g0 = game.gold
	sh.sell_field(sold_t)
	check(game.gold == g0 + int(round(sold_t.invested * 0.5)) and not game.towers.has(sold_t), "selling from the field refunds half")
	sh.unplace(game.towers[game.towers.size() - 1])
	check(game.towers.size() == st.max_towers() - 2 and sh.bench.size() >= 1, "a field tower dragged back goes to the bench")
	var tw: Tower = game.towers[0]
	check(tw.hp > 0.0 and is_equal_approx(tw.hp, tw.hp_max), "towers start at full health (%d)" % int(tw.hp))
	# lens levels (bought in the shop)
	var d0: float = st.damage()
	g0 = game.gold
	var c0: int = st.level_cost("damage")
	check(st.buy_level("damage") and st.damage() > d0 and game.gold == g0 - c0, "lens damage level costs %dg and raises the damage (%.1f -> %.1f)" % [c0, d0, st.damage()])
	var r0: float = st.radius()
	st.buy_level("radius")
	check(st.radius() > r0, "lens radius level (%.0f -> %.0f)" % [r0, st.radius()])
	st.to_place()
	check(st.phase == "place", "leaving the shop opens the placement view")
	st.fight()
	await _wait(0.1)
	check(game.state == Game.State.WAVE and st.phase == "", "Fight starts the chapter")
	# a chapter: the lens ticks, hits are credited to the Lens row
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
	var total0: int = st.tower_total()
	st.damage_tower(victim, victim.hp + 1.0, null)
	check(victim.wrecked and st.wrecks.has(victim) and not game.towers.has(victim), "a tower at 0 health becomes a wreck")
	check(st.tower_total() == total0, "a wreck still takes a tower slot")
	# a foe walking past a tower stops to hit it
	var tg: Tower = game.towers[0]
	var hitter: Enemy = game._spawn("grunt", 0)
	hitter.position = tg.position + Vector2(10, 0)
	var thp: float = tg.hp
	await _wait(2.0)
	check(tg.hp < thp or hitter.siege == tg, "a ground foe next to a tower attacks it (hp %d -> %d)" % [int(thp), int(tg.hp)])
	if st.waves_mode():
		await _waves_checks(st, victim)
	else:
		# 0.40: a full level bar throws every foe off screen, stops the clock and opens the shop
		var walker: Enemy = game._spawn("grunt", 12)
		walker.place_on_lane(12, 200.0)
		var victim_xp: Enemy = game._spawn("grunt", 30)
		var lv0: int = st.level
		st.xp = st.xp_need() - 0.5
		game._kill(victim_xp, false, false, null)
		check(st.level == lv0 + 1 and st.phase == "push", "a kill that fills the bar levels up (%d -> %d)" % [lv0, st.level])
		var wt: float = game.wave_time
		for _k in 300:
			if st.phase != "push":
				break
			await get_tree().process_frame
		check(st.phase == "shop", "after the push the shop opens (phase %s, t %.2f, paused %s)" % [st.phase, st.push_t, str(game.paused)])
		var wp: Vector2 = walker.position
		var edge: float = minf(minf(wp.x, Balance.ARENA.x - wp.x), minf(wp.y, Balance.ARENA.y - wp.y))   # 0.41: the keep is off centre on the new maps
		check(edge < 40.0 and not walker.dead, "foes were thrown back to the edge (%.0f from the screen edge)" % edge)
		await _wait(0.5)
		check(is_equal_approx(game.wave_time, wt), "the chapter clock stands still in the shop")
		# rebuild a wreck for half its cost (in the shop)
		var g1: int = game.gold
		var rc: int = st.rebuild_cost(victim)
		check(rc == int(round(victim.invested * 0.5)) or game.has_upgrade("ls_rebuild"), "rebuild costs half the invested gold (%d of %d)" % [rc, victim.invested])
		check(st.try_rebuild(victim) and game.towers.has(victim) and game.gold == g1 - rc, "the wreck is rebuilt with its level")
		st.fight()
		for _k in 120:
			if game.wave_time > wt:
				break
			await get_tree().process_frame
		check(st.phase == "" and game.wave_time > wt, "Fight: the clock runs again")
	# the boss and the rout: the next chapter starts on its own
	var wnext: int = game.wave_index + 1
	game.spawn_queue.clear()
	var boss: Enemy = game._spawn("heavy", 20)
	boss.chief = true
	st.chiefs_spawned = true
	await _wait(0.1)
	game._kill(boss, false, false, null)
	await _wait(0.2)
	await _past_cleared(st)
	if st.phase != "":
		await _wait(1.0)
		st.fight()
	check(st.routed or game.wave_index == wnext, "killing the chapter boss routs the rest")
	for _k in 20:
		if game.wave_index >= wnext:
			break
		await _wait(0.5)
		await _past_cleared(st)
		if st.phase != "":
			st.fight()
	check(game.wave_index == wnext and (game.state == Game.State.WAVE or st.phase != ""), "then chapter 2 begins (state %d, phase %s)" % [game.state, st.phase])
	# save and continue
	var snap: Dictionary = SaveGame.snapshot(game)
	check(snap.has("stand") and int((snap["stand"] as Dictionary).get("lv", {}).get("damage", 0)) == int(st.lv["damage"]), "the run save holds the Last Stand state")
	var lvl_saved: int = st.level
	var bench_n: int = sh.bench.size()
	var ml_saved: int = mt.mlv
	st.lv["damage"] = 0
	st.level = 1
	sh.bench.clear()
	SaveGame.apply(game, snap)
	check(int(st.lv["damage"]) == 1 and st.level == lvl_saved and sh.bench.size() == bench_n, "loading the save restores lens levels, level and bench")
	var ml_ok: bool = false
	for t9: Tower in game.towers:
		if t9.kind == "mortar" and t9.mlv == ml_saved:
			ml_ok = true
	check(ml_ok, "merged levels survive a save")
	check(SaveGame.path(1) != SaveGame.path(0), "Last Stand saves to its own slot")
	if st.path != null:
		await _path_tests(st)
	finish()


## 0.42 pathfinding maps (Emberbrook): foes go round water, walls block them, a sealed keep makes them bash a wall.
func _path_tests(st: Stand) -> void:
	var pf: StandPath = st.path
	var w: StandWalls = st.walls
	var sh: StandShop = st.shop
	await _past_cleared(st)
	if st.phase != "":
		st.fight()
	game.spawn_queue.clear()
	for e0: Enemy in game.enemies.duplicate():
		if not e0.dead:
			game._kill(e0, false, false, null)
	for tw: Tower in game.towers.duplicate():
		sh.unplace(tw)
	w.reset()
	if pf.dirty:
		pf.rebuild(w.cost_of)
	var reach: bool = true
	for lane: Array in Balance.LANES:
		if pf.dist_at(lane[0] as Vector2) >= StandPath.INF_D * 0.5:
			reach = false
	check(reach, "pathfinding: every spawn point has a way to the keep")
	if Balance.MAP_ID != "ember" or not StandWalls.on():
		return   # 0.44: every Last Stand map pathfinds; the river, bridge and wall checks are Emberbrook's
	check(Balance.WALK_MASK != null and not pf.walkable(Vector2(80, 264)) and pf.walkable(Vector2(150, 160)), "the river is not walkable, the bridge is")
	# a foe from the west crosses the river by the bridge, never through water
	var west: int = Balance.stand_lane_at(PI)
	var e: Enemy = game._spawn("grunt", west)
	e.max_hp = 1.0e6
	e.hp = e.max_hp
	var wet: int = 0
	var landed: bool = false   # the spawn point may sit in the edge trees; count from the first open step
	for _k in 60 * 40:
		await get_tree().process_frame
		if pf.walkable(e.position):
			landed = true
		elif landed:
			wet += 1
		if e.at_core or e.dead:
			break
	check(e.at_core and wet == 0, "a west foe walks round the water to the keep (at keep %s, frames on water %d)" % [e.at_core, wet])
	game._kill(e, false, false, null)
	# building: 15 gold a segment, 12 a shop, refunds
	game.gold = 1000
	w.on_shop_open()
	var c0: Vector2i = Vector2i(-6, 0)
	var g0: int = game.gold
	check(w.can_build(Vector2i(0, 0)) == "keep", "no wall on the keep")
	check(w.build(c0) and game.gold == g0 - w.price() and w.posts.has(c0), "a wall segment costs %d gold" % w.price())
	var n: int = 1
	for y in range(-8, 9):
		for x in range(-16, -5):
			if w.left() <= 0:
				break
			if w.build(Vector2i(x, y)):
				n += 1
	check(w.left() == 0 and not w.build(Vector2i(8, 6)), "at most %d segments a shop (%d built)" % [int(StandWalls.cfg().get("per_shop", 12)), n])
	var g1: int = game.gold
	check(w.remove(c0) and game.gold == g1 + w.price() and w.left() == 1, "taking down a segment from this shop refunds it in full")
	check(game.placement_block(w.world(w.posts.keys()[0] as Vector2i)) == "on a wall", "towers can't go on a wall")
	# save and load keeps the walls
	var snap: Dictionary = SaveGame.snapshot(game)
	var count: int = w.posts.size()
	w.posts.clear()
	SaveGame.apply(game, snap)
	check(st.walls.posts.size() == count, "walls survive a save (%d)" % st.walls.posts.size())
	w = st.walls
	pf = st.path
	# seal the keep: a ring of segments; a foe then bashes through
	w.reset()
	for x in range(-4, 5):
		for y in [-3, 3]:
			w.posts[Vector2i(x, y)] = {"hp": 60.0, "max": 60.0, "new": false}
	for y2 in range(-2, 3):
		for x2 in [-4, 4]:
			w.posts[Vector2i(x2, y2)] = {"hp": 60.0, "max": 60.0, "new": false}
	w._changed()
	pf.rebuild(w.cost_of)
	var box: Rect2 = Rect2(w.world(Vector2i(-4, -3)), w.world(Vector2i(4, 3)) - w.world(Vector2i(-4, -3)))
	var e2: Enemy = game._spawn("grunt", Balance.stand_lane_at(0.0))
	e2.max_hp = 1.0e6
	e2.hp = e2.max_hp
	var inside_early: bool = false
	var hurt: bool = false
	for _k2 in 60 * 120:   # 0.44: the spawn edge is further out (zoomed-out view)
		await get_tree().process_frame
		var full: int = 0
		for p: Vector2i in w.posts:
			if float(w.posts[p]["hp"]) >= 60.0:
				full += 1
		hurt = full < 28 or w.posts.size() < 28
		if not hurt and box.grow(-4.0).has_point(e2.position):
			inside_early = true
		if e2.at_core:
			break
	check(hurt and not inside_early, "a sealed keep: the foe bashes a wall instead of walking through (walls hit %s)" % hurt)
	check(e2.at_core and w.posts.size() < 28, "and breaks through to the keep (%d of 28 left)" % w.posts.size())
	game._kill(e2, false, false, null)
	w.reset()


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



## 0.44: print every wave's queue (count, HP mass = sum of base HP x the wave's HP mult) to tune pack numbers.
func _dump_queues() -> void:
	var st: Stand = game.stand
	var total: float = 0.0
	for i in st.chapters():
		game.wave_index = i
		var q: Array[Dictionary] = st.chapter_queue(i)
		var mass: float = 0.0
		var kinds: Dictionary = {}
		for e: Dictionary in q:
			var k: String = String(e["type"])
			mass += float(Balance.ENEMIES[k].get("hp", 10.0)) * float(e.get("hp", 1.0))
			kinds[k] = int(kinds.get(k, 0)) + 1
		mass *= st.hp_mult_at(st.minute_at(i, st.chapter_time() * 0.5)) * Balance.WAVE_HP_SCALE
		total += mass
		_log("wave %d: %d foes, hp mass %.0f  %s" % [i + 1, q.size(), mass, str(kinds)])
	_log("total hp mass %.0f" % total)
	get_tree().quit(0)
