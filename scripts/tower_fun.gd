class_name TowerFun
extends RefCounted
## 0.43 (jan 2026-12-15): Last Stand towers that feel strong. jan's picks from the tower-fun page:
## A1 faster fire, A2 damage grows with the waves, A3 heavy shot rhythm, B1 stagger, B2 point blank,
## C1 special impact, C2 charge-up ticks, C3 shorter cooldowns, C4 L3 ultimate specials, D1 veteran ranks,
## D2 traits on L2/L3 shop towers, E1-E5 C.D.S. / Winch / Bell / Spore / Mortar fixes, F1-F3 lens feel.
## Everything here only runs in Last Stand (Game.stand_on()); Game, Tower and Stand call the hooks.
## Numbers: data/towers.tres -> last_stand (Balance.TOWER_FUN).

var game: Game
var combo: int = 0          # F3: lens ticks in a row that hit something


static func cfg(key: String) -> Dictionary:
	return Balance.TOWER_FUN.get(key, {})


static func num(key: String, fallback: float = 0.0) -> float:
	return float(Balance.TOWER_FUN.get(key, fallback))


func on() -> bool:
	return game != null and game.stand_on()


static func _field(t: Tower) -> bool:
	return t != null and is_instance_valid(t) and not t.turret


# ---------------------------------------------------------------- A1 / A2 / A3 / D1: rate and damage
## Attack interval multiplier (smaller = faster).
func rate_mult(t: Tower) -> float:
	var m: float = float(cfg("rate").get(t.kind, 1.0))
	m /= 1.0 + float(cfg("vet").get("rate", 0.0)) * vet_rank(t)
	m /= trait_v(t, "swift", "rate", 1.0)
	return m


## Per-shot damage multiplier for basic attacks (A1 smaller shots, A3 heavy shot, D1 ranks, Twin's half shot).
func shot_mult(t: Tower) -> float:
	var m: float = float(cfg("shot_dmg").get(t.kind, 1.0))
	m *= 1.0 + float(cfg("vet").get("damage", 0.0)) * vet_rank(t)
	if t.tf_heavy:
		m *= float(cfg("heavy").get("mult", 2.5))
	if t.tf_half:
		m *= trait_v(t, "twin", "mult", 0.5)
	return m


## A2: every tower hit grows with the run (wave index).
func clock_mult() -> float:
	return 1.0 + num("clock", 0.0) * game.stand.chapter_k()   # per old chapter (4 difficulty minutes)


## Every tower hit (basic or special) on a foe: clock, point blank, the Bell's toll, Keen crits.
func hit_mult(e: Enemy, tw: Tower, special: bool) -> float:
	if not _field(tw):
		return 1.0
	var m: float = clock_mult()
	if e.siege == tw:
		m *= num("point_blank", 1.0)   # B2: it fights back hardest when bitten
	if not special and e.toll_t > 0.0 and tw.kind != "bell":
		m *= float(cfg("bell").get("toll_mult", 1.5))   # E3
	if tw.trait_id == "keen" and game.rng.randf() < trait_v(tw, "keen", "chance", 0.15):
		m *= trait_v(tw, "keen", "mult", 2.5)
		game.fx.spark(e.body(), Color("ffe680"), 5, 80.0)
	return m


## Before a basic attack: is this the heavy one (A3)?
func before_attack(t: Tower) -> void:
	t.tf_heavy = false
	if not _field(t) or not (cfg("heavy").get("kinds", []) as Array).has(t.kind):
		return
	t.tf_heavy = (t.tf_shots + 1) % maxi(1, int(cfg("heavy").get("every", 4))) == 0


func after_attack(t: Tower, ok: bool) -> void:
	if not ok:
		t.tf_heavy = false
		return
	t.tf_shots += 1
	if t.tf_heavy:
		t.tf_heavy = false
		var c: Color = t.color().lightened(0.35)
		game.fx.ring(t.position + Vector2(0, -10), 4.0, 22.0, 0.25, Color(c, 0.9), 2.0)
		game.fx.spark(t.position + t.muzzle(), c, 8, 110.0)
		game.add_shake(float(cfg("heavy").get("shake", 1.2)))
		Sfx.play("thump", 0.75, 0.05)
		t.pop_t = maxf(t.pop_t, 0.12)
	# D2 Twin: a second, weaker attack right after
	if t.trait_id == "twin" and not t.tf_half and not (trait_def("twin").get("not", []) as Array).has(t.kind):
		game.later(trait_v(t, "twin", "delay", 0.12), func() -> void:
			if is_instance_valid(t) and not t.wrecked and game.state == Game.State.WAVE and game.towers.has(t):
				t.tf_half = true
				game.tower_basic_attack(t)
				t.tf_half = false)


# ---------------------------------------------------------------- B1 stagger
## Push a ground foe back a little after a basic tower hit.
func after_hit(e: Enemy, tw: Tower, special: bool) -> void:
	if special or not _field(tw) or e.dead:
		return
	var s: Dictionary = cfg("stagger")
	if tw.kind == "coil":
		tw.tf_zaps += 1
		if tw.tf_zaps % maxi(1, int(s.get("coil_every", 3))) == 0:
			e.stun(float(s.get("coil_stun", 0.15)))
		return
	var px: float = float(s.get(tw.kind, 0.0))
	if px <= 0.0 or e.tf_stag_t > 0.0:
		return
	if tw.trait_id == "heavy":
		px *= trait_v(tw, "heavy", "stagger", 2.0)
	e.tf_stag_t = float(s.get("gap", 0.12))
	shove(e, tw.position, px)


## Move a ground foe `px` away from `from` (bosses never; heavies and elites half).
func shove(e: Enemy, from: Vector2, px: float) -> void:
	if e.dead or e.is_boss() or e.is_flying():
		return
	if e.elite or e.kind == "heavy" or e.kind == "kilnback" or e.kind == "ox":
		px *= float(cfg("stagger").get("big_mult", 0.5))
	if e.siege != null or e.rejoin or e.role == "hunter" or not e.on_lane() or e.path.is_empty():
		var away: Vector2 = e.position - from
		if away.length() < 0.5:
			away = e.position - Balance.CORE_POS
		e.position += away.normalized() * px
		game.enemy_relocated()
	else:
		e.pull_back(px)


# ---------------------------------------------------------------- B2 point blank: targets
## The foe biting this tower (nearest), if it is in reach.
func biter(t: Tower, r: float, min_r: float = 0.0) -> Enemy:
	if not _field(t):
		return null
	var best: Enemy = null
	var bd: float = INF
	for e: Enemy in game.enemies:
		if e.dead or e.siege != t or e.is_phased():
			continue
		var d: float = e.position.distance_to(t.position)
		if d <= r and d >= min_r and d < bd:
			bd = d
			best = e
	return best


# ---------------------------------------------------------------- C1 / C3 / C4 specials
func cd_mult(t: Tower) -> float:
	if not _field(t):
		return 1.0
	return num("special_cd_mult", 1.0) * trait_v(t, "restless", "cd", 1.0)


func on_special(t: Tower, power: float) -> void:
	if not _field(t):
		return
	var im: Dictionary = cfg("impact")
	game.hitstop(float(im.get("hitstop", 0.06)))
	game.add_shake(float(im.get("shake", 3.5)))
	var c: Color = t.color()
	game.fx.flash(t.position + Vector2(0, -8), float(im.get("flash", 70.0)), 0.18, Color(c.lightened(0.3), 0.55))
	game.fx.ring(t.position, 8.0, 64.0, 0.4, Color(c.lightened(0.4), 0.9), 3.0)
	game.fx.debris(t.position + Vector2(0, 4), 8, 70.0, [c, c.darkened(0.3), Color("d8c8b0")] as Array[Color])
	Sfx.play("boom", 0.6, 0.05)
	t.pop_t = maxf(t.pop_t, Tower.POP_TIME)
	if t.mlv >= 3:
		game.later(0.1, func() -> void:
			if is_instance_valid(t) and game.state == Game.State.WAVE:
				ultimate(t, power))


## C4: the big L3 version of every special, on top of the normal one.
func ultimate(t: Tower, power: float) -> void:
	var u: Dictionary = cfg("ultimate")
	var d: Dictionary = t.def
	var c: Color = t.color()
	game.fx.ring(t.position, 10.0, 150.0, 0.6, Color(c.lightened(0.5), 0.8), 4.0)
	Sfx.play("set_bonus", 0.8, 0.1)
	match t.kind:
		"ballista":
			var n: int = int(u.get("ballista_bolts", 24))
			var hits: Array[int] = []
			for i in n:
				var dir: Vector2 = Vector2.from_angle(TAU * i / n)
				var b: Bolt = game.new_bolt()
				b.setup(game, t, t.position + dir * 8.0, dir, float(d["volley_speed"]), float(d["volley_damage"]) * power * float(u.get("ballista_mult", 1.0)), true, 360.0, hits)
			Sfx.play("special_ballista", 0.8, 0.05)
		"bell":
			for e: Enemy in game.enemies:
				if not e.dead:
					e.stun(float(u.get("bell_stun", 1.5)))
			game.fx.ring(Balance.CORE_POS, 20.0, 420.0, 0.8, Color("f4d24a", 0.6), 3.0)
			Sfx.play("special_bell", 0.7, 0.05)
		"mortar":
			var to: Vector2 = game.stand.cur
			var dir2: Vector2 = (to - t.position).normalized() if to.distance_to(t.position) > 10.0 else Vector2.RIGHT
			var n2: int = int(u.get("mortar_shells", 12))
			for i in n2:
				var at: Vector2 = t.position + dir2 * (40.0 + 200.0 * i / maxf(1.0, n2 - 1)) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
				game.later(0.05 * i, func() -> void:
					if is_instance_valid(t) and game.state == Game.State.WAVE:
						var s: Shell = game.new_shell()
						s.setup(game, t, t.position + t.muzzle(), at, 0.45, float(d["bombard_damage"]) * power * float(u.get("mortar_mult", 1.0)), float(d["bombard_aoe"]), true))
			Sfx.play("special_mortar", 0.8, 0.05)
		"coil":
			var first: Enemy = game._nearest_enemy(t.position, 400.0, false)
			if first != null:
				var chain: Array[Enemy] = game._chain_from(first, int(u.get("coil_jumps", 20)), 400.0)
				var pts: Array[Vector2] = [t.position + t.muzzle()]
				for e: Enemy in chain:
					pts.append(e.body())
					game.damage_enemy(e, float(d["chain_damage"]) * power, true, e.body(), "tower", t)
				game.fx.lightning(pts, Color("c8f4ff"), 0.35)
			Sfx.play("special_coil", 0.8, 0.05)
		"cds":
			var n3: int = int(u.get("cds_traps", 8))
			for i in n3:
				var p: Vector2 = t.position + Vector2.from_angle(TAU * i / n3) * float(u.get("cds_ring", 34.0))
				game._add_trap(t, t.position + t.muzzle(), p, 0.3, 10.0)
		"prism":
			for k in 8:
				game.later(0.07 * k, func() -> void:
					if not is_instance_valid(t) or game.state != Game.State.WAVE:
						return
					var a0: float = TAU * k / 8.0
					var reach: float = float(u.get("prism_reach", 230.0))
					game.fx.beam(t.position + t.muzzle(), t.position + Vector2.from_angle(a0 + PI / 8.0) * reach, Color(c.lightened(0.5), 0.9), 5.0, 0.25)
					for e: Enemy in game.enemies:
						if e.dead or e.is_phased():
							continue
						var v: Vector2 = e.body() - t.position
						if v.length() > reach:
							continue
						var a: float = fposmod(v.angle() - a0, TAU)
						if a < TAU / 8.0:
							game.damage_enemy(e, float(d["refract_damage"]) * power * float(u.get("prism_mult", 1.0)), true, e.body(), "tower", t, Game.DMG_PIERCE_ARMOR))
		"spore":
			var seeds: int = int(u.get("spore_seeds", 4))
			var picks: Array[Enemy] = []
			for e: Enemy in game.enemies:
				if not e.dead and not e.is_flying() and e.position.distance_to(t.position) <= t.attack_range() * 1.5:
					picks.append(e)
			picks.shuffle()
			for i in mini(seeds, picks.size()):
				game._spore_seed(t, picks[i].position, true)
		"winch":
			for e: Enemy in game.enemies:
				if not e.dead and e.is_flying():
					e.grounded_t = maxf(e.grounded_t, float(u.get("winch_ground", 3.0)))
					e.grounded_mult = maxf(e.grounded_mult, float(d.get("ground_mult", 1.4)))
			var ground: Array[Enemy] = []
			for e: Enemy in game.enemies:
				if not e.dead and not e.is_flying() and not e.is_boss() and e.position.distance_to(t.position) <= t.attack_range():
					ground.append(e)
			ground.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.hp > b.hp)
			for i in mini(int(u.get("winch_count", 5)), ground.size()):
				game.fx.beam(t.position + t.muzzle(), ground[i].body(), Color(c, 0.8), 1.5, 0.3)
				shove(ground[i], Balance.CORE_POS, float(u.get("winch_pull", 60.0)))
			Sfx.play("swoop", 0.8, 0.05)


# ---------------------------------------------------------------- C2 charge-up ticks
## Called each frame while a special cools down: soft ticks in the last second.
func charge_tick(t: Tower, before: float, after: float) -> void:
	if not _field(t) or game.state != Game.State.WAVE:
		return
	for m: Variant in cfg("charge").get("ticks", []):
		var at: float = float(m)
		if before > at and after <= at:
			Sfx.play("ui_click", 1.4 + (0.75 - at) * 0.6, 0.0)
			game.fx.ring(t.position, game.zone_radius() - 2.0, game.zone_radius() + 2.0, 0.15, Color(t.color().lightened(0.4), 0.7), 1.0)


# ---------------------------------------------------------------- D1 veteran ranks / D2 traits on kills
func vet_rank(t: Tower) -> int:
	var r: int = 0
	for k: Variant in cfg("vet").get("kills", []):
		if t.tf_kills >= int(k):
			r += 1
	return r


func on_kill(e: Enemy, tw: Tower) -> void:
	if not _field(tw):
		return
	var r0: int = vet_rank(tw)
	tw.tf_kills += 1
	if vet_rank(tw) > r0:
		game.fx.text(tw.position + Vector2(0, -36), "RANK %s" % ["I", "II", "III"][mini(2, vet_rank(tw) - 1)], Color("ffd84a"), 8, 1.2)
		game.fx.spark(tw.position + Vector2(0, -20), Color("ffd84a"), 12, 80.0)
		Sfx.play("upgrade", 1.3, 0.1)
	if tw.trait_id == "hungry" and not tw.wrecked:
		tw.hp = minf(game.stand.tower_hp_max(tw), tw.hp + game.stand.tower_hp_max(tw) * trait_v(tw, "hungry", "heal", 0.05))
	if tw.trait_id == "lucky":
		game.earn(int(trait_v(tw, "lucky", "gold", 1.0)), e.position)


## D2 Thorned: biters take part of their bite back.
func on_tower_hit(t: Tower, amount: float, from: Enemy) -> void:
	if t.trait_id != "thorned" or from == null or from.dead:
		return
	t.tf_thorn += amount * trait_v(t, "thorned", "back", 0.4)
	if t.tf_thorn >= 6.0:
		var dmg: float = t.tf_thorn
		t.tf_thorn = 0.0
		game.damage_enemy(from, dmg, false, from.position, "tower", t, Game.DMG_PIERCE_ARMOR | Game.DMG_QUIET)


static func trait_def(id: String) -> Dictionary:
	return (cfg("traits").get(id, {}) as Dictionary)


## The trait's number, or `neutral` when the tower doesn't have that trait.
static func trait_v(t: Tower, id: String, key: String, neutral: float) -> float:
	if t == null or t.trait_id != id:
		return neutral
	return float(trait_def(id).get(key, neutral))


static func trait_name(id: String) -> String:
	return String(trait_def(id).get("name", id.capitalize()))


static func trait_text(id: String) -> String:
	return String(trait_def(id).get("text", ""))


static func trait_color(id: String) -> Color:
	return trait_def(id).get("color", Color.WHITE)


## A random trait that fits the kind.
static func roll_trait(kind: String, r: RandomNumberGenerator) -> String:
	var ids: Array[String] = []
	for id: Variant in cfg("traits").get("order", []):
		if not (trait_def(String(id)).get("not", []) as Array).has(kind):
			ids.append(String(id))
	return ids[r.randi_range(0, ids.size() - 1)] if not ids.is_empty() else ""


## The better of two traits (earlier in `order` wins); "" loses to anything.
static func best_trait(a: String, b: String) -> String:
	if a == "":
		return b
	if b == "":
		return a
	var order: Array = cfg("traits").get("order", [])
	return a if order.find(a) <= order.find(b) else b


# ---------------------------------------------------------------- E1-E5 tower fixes
## E1: a spent C.D.S. trap under the lens is re-armed (the lens stands in for the runner's feet).
func lens_over(pos: Vector2, extra: float) -> bool:
	return on() and bool(cfg("cds").get("lens_rearm", true)) and game.state == Game.State.WAVE \
		and game.stand.cur.distance_to(pos) <= game.stand.radius() + extra


## E1: traps land in front of the tower (further from the keep than the tower).
func cds_front(t: Tower, q: Vector2) -> bool:
	return q.distance_to(Balance.CORE_POS) >= t.position.distance_to(Balance.CORE_POS) - float(cfg("cds").get("front", 4.0))


## E2: with no flyer in reach, the Winch hooks the strongest ground foe.
func winch_pick(t: Tower, r: float) -> Enemy:
	var best: Enemy = null
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or e.is_flying() or (e.tether_by != null and is_instance_valid(e.tether_by) and e.tether_by != t):
			continue
		if e.position.distance_to(t.position) > r or t.tethers.has(e):
			continue
		if best == null or e.hp > best.hp:
			best = e
	return best


## E2: the Winch drags its hooked ground foe back now and then.
func winch_drag(t: Tower, e: Enemy, dt: float) -> void:
	if e.is_flying() or e.is_boss():
		return
	t.tf_drag_t += dt
	if t.tf_drag_t >= float(cfg("winch").get("drag_every", 2.0)):
		t.tf_drag_t = 0.0
		game.fx.beam(t.position + t.muzzle(), e.body(), Color(t.color(), 0.9), 2.0, 0.2)
		shove(e, t.position if e.siege == t else Balance.CORE_POS, float(cfg("winch").get("drag", 30.0)))
		Sfx.play("swoop", 1.2, 0.1)


func winch_mult() -> float:
	return float(cfg("winch").get("tether_mult", 1.0))


## E3: every Bell pulse hurts (through armour) and tolls the foe: other towers' basic hits x1.5.
func bell_pulse(t: Tower, e: Enemy) -> void:
	var b: Dictionary = cfg("bell")
	e.toll_t = maxf(e.toll_t, float(b.get("toll_time", 2.0)))
	if t.lvl(2) >= 1:
		return   # Knell's Iron Clapper already deals pulse damage (Paths36)
	var dmg: float = float(b.get("pulse_damage", 10.0)) * game.basic_damage_mult(t)
	game.damage_enemy(e, dmg, false, e.body(), "tower", t, Game.DMG_PIERCE_ARMOR)


## E4: spore clouds count foes in front of the Still for more; clouds hit harder.
func spore_front(t: Tower, e: Enemy) -> float:
	return float(cfg("spore").get("front_bonus", 1.5)) if e.position.distance_to(Balance.CORE_POS) > t.position.distance_to(Balance.CORE_POS) else 1.0


func spore_mult() -> float:
	return float(cfg("spore").get("dps_mult", 1.0))


## E5: a foe too close for a normal lob gets a shell at its feet (never hurts the tower).
func mortar_stomp(t: Tower) -> bool:
	var m: Dictionary = cfg("mortar")
	var e: Enemy = null
	var bd: float = float(m.get("stomp_range", 40.0))
	for o: Enemy in game.enemies:
		if o.dead or o.is_phased() or (o.is_flying() and not game.mortar_flyers(t)):
			continue
		var d: float = o.position.distance_to(t.position)
		if d < bd or (o.siege == t and d < bd + 10.0):
			bd = d
			e = o
	if e == null:
		return false
	var s: Shell = game.new_shell()
	s.setup(game, t, t.position + t.muzzle(), e.position, float(m.get("stomp_flight", 0.3)), float(t.def["damage"]) * game.basic_damage_mult(t), float(t.def["aoe"]) * 0.8, false)
	Sfx.play("lob", 0.8, 0.1)
	return true


# ---------------------------------------------------------------- F1-F3 lens feel
## F1: a foe hit by a lens tick squashes, flashes and throws sparks away from the centre.
func lens_hit(e: Enemy, at: Vector2) -> void:
	e.flash_t = maxf(e.flash_t, 0.09)
	e.tf_squash = 0.12
	var away: Vector2 = e.body() - at
	var ang: float = away.angle() if away.length() > 0.5 else randf() * TAU
	game.fx.spark_dir(e.body(), game.stand.color().lightened(0.5), 3, 90.0, ang, 0.7, 0.25, 1.5)


## F2: a lens kill bursts.
func lens_kill(e: Enemy) -> void:
	var big: bool = e.elite or e.is_boss() or e.kind == "heavy"
	var c: Color = game.stand.color().lightened(0.3)
	game.fx.debris(e.body(), 10 if big else 5, 110.0 if big else 80.0, [c, Color("fff1b8"), Color("6a5a5a")] as Array[Color])
	game.fx.ring(e.body(), 2.0, 16.0 if big else 10.0, 0.2, Color(c, 0.9), 2.0)
	Sfx.play("kill", clampf(1.4 - e.radius * 0.04, 0.7, 1.4), 0.02)
	if big:
		game.hitstop(float(cfg("lens").get("kill_hitstop", 0.03)))


## F3: a tick that hits climbs the combo (pitch + rim); one that hits nothing resets it. Returns the pitch.
func lens_tick(hits: int) -> float:
	if hits <= 0:
		combo = 0
		return 1.0
	combo = mini(combo + 1, int(cfg("lens").get("combo_max", 8)))
	return 1.0 + combo * float(cfg("lens").get("combo_pitch", 0.07))


func combo_glow() -> float:
	return float(combo) / maxf(1.0, float(cfg("lens").get("combo_max", 8)))


# ---------------------------------------------------------------- badges on the tower (D1 chevrons, D2 gem)
func draw_badges(t: Tower) -> void:
	if not _field(t) or t.wrecked:
		return
	var rk: int = vet_rank(t)
	for i in rk:
		var y: float = 14.0 - i * 3.0
		var col: Color = [Color("c88a4a"), Color("d8dce8"), Color("ffd84a")][mini(2, rk - 1)]
		var ch: PackedVector2Array = PackedVector2Array([Vector2(-18, y - 2), Vector2(-14, y + 1), Vector2(-10, y - 2)])
		t.draw_polyline(ch, Color(0, 0, 0, 0.8), 2.5)
		t.draw_polyline(ch, col, 1.2)
	if t.trait_id != "":
		var gc: Color = trait_color(t.trait_id)
		var g: Vector2 = Vector2(15, 12)
		var pts: PackedVector2Array = PackedVector2Array([g + Vector2(0, -3), g + Vector2(3, 0), g + Vector2(0, 3), g + Vector2(-3, 0)])
		t.draw_colored_polygon(pts, Color(0, 0, 0, 0.8))
		var inner: PackedVector2Array = PackedVector2Array([g + Vector2(0, -2), g + Vector2(2, 0), g + Vector2(0, 2), g + Vector2(-2, 0)])
		t.draw_colored_polygon(inner, gc)
