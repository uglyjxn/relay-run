class_name Kit
extends Node2D
## The runner's character kit (0.13 character select). Numbers come from data/characters.tres.
##   chuddy      - Chalk Line (Ballista bolts crossing the trail split), Hot Hand-off, Grand Relay
##   kestrel     - Static bar, lightning rod for Coil shocks, Arc Dash, Thunder Run
##   lamplighter - Lanterns that fire zones when ready, Little Bells, Festival
##   warden      - Living Wall (blocks lane foes), Shield Bash spots foes, Siege Order
##   0.32 runner workshop (ChatGPT concepts, jan's fixes):
##   vesper  - Afterglow (Prism beams leave a burning line), Laser Jump (dash through a beam), Light Show
##   bracken - Popcorn (cloud deaths burst), Toadstool Toss (instead of dash), Backblast
##   rook    - hovers; Low Hook (+1 Winch line on a ground foe), Springboard, Bowling Drop
##   latch   - Easy Pickings (caged foes take x2 from the next tower hit), Repo Run, Return to Sender
## id "" = no kit (the older headless tests run without one).

var game: Game
var id: String = ""
var def: Dictionary = {}

# Chuddy
var chalk: Array[Vector2] = []
var chalk_age: Array[float] = []
const CHALK_CELL: float = 16.0
var _chalk_cells: Dictionary = {}          # 0.23: Vector2i cell -> chalk points in it (see chalk_crossed)
var _chalk_sig: Vector3i = Vector3i(-1, 0, 0)
var relay_count: int = 0
# Kestrel
var static_k: float = 0.0
var fills: int = 0
var thunder_t: float = 0.0
var arc_bonus: float = 0.0        # bar spent by the special being fired right now
# Lamplighter
var lanterns: Array[Dictionary] = []   # {pos, age}
var lantern_cd: float = 0.0
var lantern_shots: int = 0
var pulse_t: float = 0.0
var origin_override: Vector2 = Vector2.INF   # a lantern fires: Coil chains start at the lantern
var handoff_now: bool = false     # 0.15 Baton Pass: this special came from a Hot Hand-off
var chalk_dust_t: float = 0.0
var orbs: Array[Dictionary] = []   # 0.15 Ball Lightning {pos, t, tick, tw}
# Warden
var bash_hits: Array[int] = []
var block_t: float = 0.0
var blocking: int = 0
var siege_count: int = 0
var anim: float = 0.0
# 0.32 Vesper
var afterglow: Dictionary = {}          # Tower -> {a, b, t, tick}
var dash_from: Vector2 = Vector2.INF     # where the current dash started
var last_dash: Array = []                # [from, to, run_time] of the last finished dash
var jumped: Array[String] = []           # beams already burst during this dash
var _was_dashing: bool = false
var _dash_prev: Vector2 = Vector2.ZERO
# 0.32 Bracken
var toss_cd: float = 0.0
var tosses: Array[Dictionary] = []       # {from, to, t, total, tw, slow} mushrooms in the air
var pops: Array[Dictionary] = []         # Popcorn bursts waiting for the next frame {pos, cloud}
# 0.32 Rook
var spring_cd: float = 0.0
var mirror_cd: float = 0.0     # Vesper Mirror Step (augment) cooldown
var skids: Array[Dictionary] = []        # {e, left, tw, hit, dir}
# 0.32 Latch
var carry: Dictionary = {}               # a spent cage carried by Repo Run
var sent: Dictionary = {}                # enemy uid -> Tripwire cast that already sent it back


func setup(g: Game, char_id: String) -> void:
	game = g
	id = char_id if Balance.CHARACTERS.has(char_id) else ""
	def = Balance.character(id)
	z_index = 1
	reset_wave()


func n(key: String, fallback: float = 0.0) -> float:
	var base: float = float(def.get(key, fallback))
	if game != null and game.aug != null and not game.aug.owned.is_empty():
		return game.aug.kit_value(key, base)   # 0.15: runner-only augments
	return base


func is_char(c: String) -> bool:
	return id == c


func display_name() -> String:
	return String(def.get("name", "Runner"))


func action() -> String:
	return String(def.get("action", "dash"))


func zone_mult() -> float:
	return n("zone_mult", 1.0)


func reset_wave() -> void:
	orbs.clear()
	handoff_now = false
	chalk.clear()
	chalk_age.clear()
	static_k = 0.0
	fills = 0
	thunder_t = 0.0
	arc_bonus = 0.0
	lanterns.clear()
	lantern_cd = 0.0
	pulse_t = 0.0
	origin_override = Vector2.INF
	bash_hits.clear()
	block_t = 0.0
	blocking = 0
	afterglow.clear()
	dash_from = Vector2.INF
	last_dash.clear()
	jumped.clear()
	_was_dashing = false
	toss_cd = 0.0
	tosses.clear()
	pops.clear()
	spring_cd = 0.0
	mirror_cd = 0.0
	skids.clear()
	carry.clear()
	sent.clear()
	queue_redraw()


## Augments that do nothing for this runner are left out of drafts.
func allows_augment(aug_id: String) -> bool:
	var r: String = String(Balance.AUGMENTS.get(aug_id, {}).get("runner", ""))
	if r != "" and r != id:
		return false   # 0.15: runner-only augments are offered to that runner alone
	return not (def.get("no_augments", []) as Array).has(aug_id)


# ================================================================ per frame
func update(dt: float) -> void:
	anim += dt
	var p: Player = game.player
	match id:
		"chuddy":
			for i in range(chalk_age.size() - 1, -1, -1):
				chalk_age[i] += dt
			while not chalk_age.is_empty() and chalk_age[0] > n("chalk_life"):
				chalk.pop_front()
				chalk_age.pop_front()
			if p.is_active() and (chalk.is_empty() or chalk.back().distance_to(p.position) >= n("chalk_spacing")):
				chalk.append(p.position)
				chalk_age.append(0.0)
			# 0.15 Chalk Dust: foes on the chalk are slowed
			if game.aug.has("chalk_dust") and not chalk.is_empty():
				chalk_dust_t -= dt
				if chalk_dust_t <= 0.0:
					chalk_dust_t = 0.25
					var w: float = n("chalk_width", 3.5) + 3.0
					for e: Enemy in game.enemies:
						if e.dead or e.is_flying():
							continue
						for c: Vector2 in chalk:
							if c.distance_to(e.position) <= w + e.radius:
								e.slow_amt = maxf(e.slow_amt, game.aug.v("chalk_dust", "slow"))
								e.slow_t = maxf(e.slow_t, 0.35)
								break
		"kestrel":
			thunder_t = maxf(0.0, thunder_t - dt)
			_update_orbs(dt)
			if p.is_active() and p.vel.length() > 40.0:
				var before: float = static_k
				static_k = minf(1.0, static_k + dt / n("static_fill_time"))
				if before < 1.0 and static_k >= 1.0:
					fills += 1
					game.fx.ring(p.position, 4.0, 24.0, 0.35, Color("ffb060"), 2.0)
					Sfx.play("static_full", 1.0, 0.1)
					if fills >= int(n("thunder_fills")):
						fills = 0
						thunder_t = n("thunder_time")
						game.fx.text(p.position + Vector2(0, -16), "THUNDER RUN", Color("ffe066"), 9, 1.2)
						game.banner("THUNDER RUN: every zone fires", 1.5)
						Sfx.play("thunder_run")
			else:
				static_k = maxf(0.0, static_k - dt / n("static_drain_time"))
		"lamplighter":
			lantern_cd = maxf(0.0, lantern_cd - dt)
			for l: Dictionary in lanterns:
				l["age"] = float(l["age"]) + dt
			_update_lanterns(dt)
		"warden":
			_update_warden(dt)
		"vesper":
			_update_vesper(dt)
		"bracken":
			_update_bracken(dt)
		"rook":
			_update_rook(dt)
		"latch":
			_update_latch(dt)
	queue_redraw()


# ================================================================ zones and specials
## Zone entry for this runner: returns true when the special should fire even though the
## tower is still cooling down (Hot Hand-off, Thunder Run).
func zone_override(t: Tower) -> bool:
	var p: Player = game.player
	match id:
		"chuddy":
			if p.is_dashing() and t.cooldown <= t.cooldown_total * (1.0 - n("handoff_ready_frac")):
				game.fx.text(t.position + Vector2(0, -34), "HOT HAND-OFF", Color("76e4cc"), 7, 1.0)
				handoff_now = true
				return true
		"kestrel":
			if thunder_t > 0.0:
				return true
	return false


## Extra special power for the special the runner is firing (Kestrel's Arc Dash spends the bar).
func special_power(t: Tower, tags: Array[String]) -> float:
	arc_bonus = 0.0
	if handoff_now:
		handoff_now = false
		if game.aug.has("baton_pass"):
			tags.append("BATON PASS")
			return game.aug.v("baton_pass", "power")
	if id == "kestrel" and game.player.is_dashing() and origin_override == Vector2.INF:
		arc_bonus = static_k
		static_k = 0.0
		var p: Player = game.player
		p.dash_charges = mini(p.dash_charges + 1, p.max_dash_charges())
		if arc_bonus > 0.05:
			tags.append("ARC DASH +%d%%" % int(arc_bonus * n("arc_power") * 100.0))
		if game.aug.has("ball_lightning"):
			orbs.append({"pos": t.position + Vector2(0, -6), "t": game.aug.v("ball_lightning", "time"), "tick": 0.0, "tw": t})
		return arc_bonus * n("arc_power")
	return 0.0


## Extra Coil special chain jumps from Arc Dash.
func coil_extra_jumps() -> int:
	return int(round(arc_bonus * n("arc_extra_jumps"))) if id == "kestrel" else 0


## 0.25: a soft chevron at the runner's feet toward the nearest READY zone (Settings: route arrow).
func _draw_route_arrow() -> void:
	if not Settings.route_arrow or not game.player.is_active():
		return
	var t: Tower = game.next_ready_tower()
	if t == null:
		return
	var p: Vector2 = game.player.position
	var d: Vector2 = t.position - p
	if d.length() < game.zone_radius() + 8.0:
		return
	var u: Vector2 = d.normalized()
	var tip: Vector2 = p + Vector2(0, 2) + u * (18.0 + 2.0 * sin(anim * 6.0))
	var side: Vector2 = u.orthogonal() * 5.0
	var col: Color = t.color().lightened(0.3)
	var pts: PackedVector2Array = PackedVector2Array([tip, tip - u * 8.0 + side, tip - u * 5.0, tip - u * 8.0 - side])
	draw_colored_polygon(pts, Color(col, 0.85))
	pts.append(tip)
	draw_polyline(pts, Color(0.05, 0.03, 0.08, 0.7), 1.0)


## Where a Coil special starts its chain (the runner, or the lantern that fired it).
func special_origin() -> Vector2:
	if origin_override != Vector2.INF:
		return origin_override
	return game.zone_probe() if game.stand_on() else game.player.position   # 0.39 Last Stand: specials start at the lens


## After a special: Grand Relay, Festival count, Siege Order count.
func after_special(t: Tower, power: float, from_lantern: bool) -> void:
	match id:
		"chuddy":
			relay_count += 1
			if relay_count >= int(n("relay_every")):
				relay_count = 0
				var any: bool = false
				for b: Tower in game.towers:
					if b.kind == "ballista" and b != t:
						game._special_ballista(b, power)
						b.special_fired()
						any = true
				game.fx.text(t.position + Vector2(0, -34), "GRAND RELAY" if any else "RELAY (no Ballistas)", Color("76e4cc"), 8, 1.2)
				if game.aug.has("anchor_leg"):
					# 0.15 Anchor Leg: the relay hands your dash back
					game.player.dash_charges = game.player.max_dash_charges()
					game.player.dash_cd = 0.0
		"lamplighter":
			if from_lantern:
				lantern_shots += 1
				if lantern_shots >= int(n("festival_every")):
					lantern_shots = 0
					game.later(0.25, _festival)


## Warden: true when this Mortar special should become a Siege Order.
func siege_order(t: Tower) -> bool:
	if id != "warden" or t.kind != "mortar":
		return false
	siege_count += 1
	if siege_count >= int(n("siege_every")):
		siege_count = 0
		return true
	return false


# ================================================================ Chuddy: chalk
## A bolt moved from a to b this frame: did it cross the chalk trail?
## Does the segment a-b (a bolt's move this frame) pass within the chalk width of a chalk point?
## 0.23: only the chalk points in the grid cells around the segment are tested, and the width is
## read once (it was read per point, and with augments each read walks the owned list): same answer,
## a fraction of the work with many bolts.
func chalk_crossed(a: Vector2, b: Vector2) -> bool:
	if id != "chuddy" or chalk.is_empty():
		return false
	_chalk_grid()
	var w: float = n("chalk_width", 3.5)
	var lo: Vector2i = Vector2i(floori((minf(a.x, b.x) - w) / CHALK_CELL), floori((minf(a.y, b.y) - w) / CHALK_CELL))
	var hi: Vector2i = Vector2i(floori((maxf(a.x, b.x) + w) / CHALK_CELL), floori((maxf(a.y, b.y) + w) / CHALK_CELL))
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var cell: Variant = _chalk_cells.get(Vector2i(cx, cy))
			if cell == null:
				continue
			for c: Vector2 in (cell as PackedVector2Array):
				if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) <= w:
					return true
	return false


## Rebuild the chalk grid when the trail changed (new point, faded point, or a test editing it).
func _chalk_grid() -> void:
	var sig: Vector3i = Vector3i(chalk.size(), hash(chalk[0]), hash(chalk.back()))
	if sig == _chalk_sig:
		return
	_chalk_sig = sig
	_chalk_cells.clear()
	for c: Vector2 in chalk:
		var k: Vector2i = Vector2i(floori(c.x / CHALK_CELL), floori(c.y / CHALK_CELL))
		var cell: PackedVector2Array = _chalk_cells.get(k, PackedVector2Array())
		cell.append(c)
		_chalk_cells[k] = cell


func split_bolt(b: Bolt) -> void:
	b.chalked = true
	b.damage *= n("chalk_dmg_mult")
	var cnt: int = int(n("chalk_split_count"))
	var spread: float = deg_to_rad(n("chalk_split_deg"))
	var speed: float = b.vel.length()
	for i in cnt:
		var a: float = spread * (1 if i % 2 == 0 else -1) * (1 + i / 2)
		var nb: Bolt = game.new_bolt()
		var tw: Tower = b.tw if is_instance_valid(b.tw) else null
		nb.setup(game, tw, b.position, b.vel.normalized().rotated(a), speed, b.damage, b.special, maxf(10.0, b.life * speed))
		nb.hit_ids = b.hit_ids.duplicate()
		nb.pierce_left = b.pierce_left
		nb.bleed_dps = b.bleed_dps
		nb.bleed_time = b.bleed_time
		nb.chalked = true
		nb.credit = b.credit
	game.fx.spark(b.position, Color("f4fff8"), 3, 40.0)
	Sfx.play("chalk_split", randf_range(0.95, 1.1), 0.06)


# ================================================================ Kestrel: lightning rod
func static_full() -> bool:
	return id == "kestrel" and static_k >= 1.0 and game.player.is_active()


## A Coil basic shock: with a full bar it also arcs off Kestrel to the foe nearest her.
func rod_arc(t: Tower, dmg: float) -> void:
	if not static_full():
		return
	var p: Vector2 = game.player.position
	var e: Enemy = game._nearest_enemy(p, n("rod_range"), false)
	if e == null:
		return
	game.fx.lightning([t.position + Vector2(0, -9), p, e.position] as Array[Vector2], Color("ffb060"), 0.12)
	game.damage_enemy(e, dmg * n("rod_damage_mult"), false, e.position, "tower", t, 0, "runner")


# ================================================================ Lamplighter: lanterns
func try_plant() -> void:
	var p: Player = game.player
	if not p.is_active():
		return
	if lantern_cd > 0.0:
		Sfx.play("denied", 1.2, 0.1)
		return
	if lanterns.size() >= int(n("lantern_max")):
		lanterns.pop_front()
	lanterns.append({"pos": p.position, "age": 0.0})
	lantern_cd = n("lantern_cd")
	game.fx.ring(p.position, 3.0, 18.0, 0.3, Color("f4c840"), 2.0)
	Sfx.play("lantern_plant", randf_range(0.95, 1.05))


## 0.15 Beacon: is a lantern standing in this tower's zone?
func lantern_in_zone(t: Tower) -> bool:
	for l: Dictionary in lanterns:
		if (l["pos"] as Vector2).distance_to(t.position) <= game.zone_radius():
			return true
	return false


## 0.15 Ball Lightning: spark orbs left by Arc Dash shock foes near them for a few seconds.
func _update_orbs(dt: float) -> void:
	for i in range(orbs.size() - 1, -1, -1):
		var o: Dictionary = orbs[i]
		o["t"] = float(o["t"]) - dt
		if float(o["t"]) <= 0.0:
			orbs.remove_at(i)
			continue
		o["tick"] = float(o["tick"]) - dt
		if float(o["tick"]) > 0.0:
			continue
		o["tick"] = game.aug.v("ball_lightning", "interval")
		var pos: Vector2 = o["pos"]
		var e: Enemy = game._nearest_enemy(pos, game.aug.v("ball_lightning", "radius"), false)
		if e == null:
			continue
		var tw: Tower = o["tw"] if is_instance_valid(o["tw"]) else null
		game.fx.lightning([pos, e.position] as Array[Vector2], Color("ffe066"), 0.12)
		game.damage_enemy(e, game.aug.v("ball_lightning", "damage"), false, e.position, "tower", tw, 0, "aug:ball_lightning")


func lantern_charge() -> float:
	return 1.0 - lantern_cd / maxf(0.01, n("lantern_cd"))


func _lantern_tower(pos: Vector2) -> Tower:
	for t: Tower in game.towers:
		if pos.distance_to(t.position) <= game.zone_radius():
			return t
	return null


func _update_lanterns(dt: float) -> void:
	# a lantern inside a ready tower's zone fires it, then burns out
	for i in range(lanterns.size() - 1, -1, -1):
		var pos: Vector2 = lanterns[i]["pos"]
		var t: Tower = _lantern_tower(pos)
		if t != null and t.is_ready() and game.state == Game.State.WAVE:
			lanterns.remove_at(i)
			_fire_from(t, pos)
	# Little Bells: lit lanterns slow and lightly mark foes near them
	pulse_t -= dt
	if pulse_t > 0.0:
		return
	pulse_t = n("lantern_pulse")
	var r: float = n("lantern_radius")
	for l: Dictionary in lanterns:
		var lp: Vector2 = l["pos"]
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or e.position.distance_to(lp) > r + e.radius:
				continue
			e.slow_amt = maxf(e.slow_amt, n("lantern_slow"))
			e.slow_t = maxf(e.slow_t, n("lantern_pulse") + 0.1)
			if e.mark_t <= 0.0 or e.mark_mult <= n("lantern_mark_mult"):
				e.mark_t = maxf(e.mark_t, n("lantern_mark_time"))
				e.mark_mult = n("lantern_mark_mult")


func _fire_from(t: Tower, pos: Vector2) -> void:
	origin_override = pos
	Sfx.play("lantern_fire", 1.0, 0.08)
	game.fx.lightning([pos + Vector2(0, -6), t.position + Vector2(0, -10)] as Array[Vector2], Color("f4c840"), 0.3)
	game.trigger_special(t, true)
	origin_override = Vector2.INF


## Festival: every lantern flares and fires the tower it stands in, cooldown or not.
func _festival() -> void:
	if game.state != Game.State.WAVE:
		return
	var fired: Array[Tower] = []
	for l: Dictionary in lanterns.duplicate():
		var pos: Vector2 = l["pos"]
		var t: Tower = _lantern_tower(pos)
		if t != null and not fired.has(t):
			fired.append(t)
			lanterns.erase(l)
			_fire_from(t, pos)
	game.banner("FESTIVAL!" if not fired.is_empty() else "FESTIVAL (no lanterns in zones)", 1.4)
	game.fx.ring(game.player.position, 6.0, 60.0, 0.5, Color("f4c840"), 2.0)


## Bell specials also ring from every lit lantern.
func bell_echo(radius: float, mark_time: float, mult: float, d: Dictionary) -> void:
	if id != "lamplighter":
		return
	var r: float = radius * n("bell_lantern_radius_mult")
	for l: Dictionary in lanterns:
		var lp: Vector2 = l["pos"]
		for e: Enemy in game.enemies:
			if e.dead or e.position.distance_to(lp) > r:
				continue
			e.mark_t = maxf(e.mark_t, mark_time)
			e.mark_mult = maxf(e.mark_mult, mult)
			game.apply_bell_slow(e, float(d["mark_slow"]), float(d["mark_slow_time"]))
		game.fx.ring(lp, 6.0, r, 0.5, Color("ff4fd8"), 2.0)


# ================================================================ Warden: wall, bash, spotting
func bash_start() -> void:
	bash_hits.clear()
	if game.aug.has("field_glasses"):
		# 0.15 Field Glasses: the bash spots every foe close by, hit or not
		var fr: float = game.aug.v("field_glasses", "radius")
		for e: Enemy in game.enemies:
			if not e.dead and not e.is_phased() and e.position.distance_to(game.player.position) <= fr:
				e.spot_t = maxf(e.spot_t, n("spot_time"))
		game.fx.ring(game.player.position, 6.0, fr, 0.35, Color("a8c8f0"), 1.0)
	Sfx.play("bash", randf_range(0.95, 1.05))


func _update_warden(dt: float) -> void:
	var p: Player = game.player
	if p.is_dashing():
		var reach: float = n("bash_reach")
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or bash_hits.has(e.uid):
				continue
			if e.position.distance_to(p.position) > p.radius + e.radius + reach:
				continue
			bash_hits.append(e.uid)
			e.spot_t = n("spot_time")
			if e.on_lane():
				e.pull_back(n("bash_knockback"))
			else:
				e.vel += (e.position - p.position).normalized() * 240.0
			e.stun(n("bash_stun"))
			game.damage_enemy(e, n("bash_damage"), false, e.position, "player")
			game.fx.spark(e.position, Color("c8dcf0"), 5, 60.0)
			game.add_shake(1.5)
	# Living Wall: blocked foes hit the Warden now and then
	if blocking > 0 and p.can_be_hit():
		block_t -= dt
		if block_t <= 0.0:
			block_t = n("block_hit_interval")
			p.hurt(1, p.position + Vector2(0, -1))
			p.vel = Vector2.ZERO
	elif blocking == 0:
		block_t = minf(block_t, n("block_hit_interval") * 0.5)
	blocking = 0


## Living Wall: lane foes touching the Warden stop walking (bosses push through).
func blocks(e: Enemy) -> bool:
	if id != "warden" or e.is_boss() or e.is_flying():
		return false
	var p: Player = game.player
	if not p.is_active() or p.is_dashing():
		return false
	if e.position.distance_to(p.position) <= p.radius + e.radius + 2.0:
		blocking += 1
		return true
	return false


## Damage taken multiplier for spotted foes.
func spotted_mult(e: Enemy, tw: Tower) -> float:
	if id != "warden" or e.spot_t <= 0.0:
		return 1.0
	if tw != null and is_instance_valid(tw) and tw.kind == "mortar":
		return n("mortar_spot_mult")
	return n("spot_mult")


func spotted() -> Array[Enemy]:
	var out: Array[Enemy] = []
	if id != "warden":
		return out
	for e: Enemy in game.enemies:
		if not e.dead and e.spot_t > 0.0:
			out.append(e)
	return out


# ================================================================ 0.32 Vesper: Afterglow, Laser Jump, Light Show
func _update_vesper(dt: float) -> void:
	var p: Player = game.player
	mirror_cd = maxf(0.0, mirror_cd - dt)
	var dashing: bool = p.is_dashing()
	if dashing and not _was_dashing:
		dash_from = p.position
		jumped.clear()
		_dash_prev = p.position
	if dashing:
		_laser_jump(_dash_prev, p.position)
		_dash_prev = p.position
	elif _was_dashing and dash_from != Vector2.INF:
		if dash_from.distance_to(p.position) > 8.0:
			last_dash = [dash_from, p.position, game.run_time]
		dash_from = Vector2.INF
	_was_dashing = dashing
	# Afterglow: the abandoned beam burns for a while
	for tw: Variant in afterglow.keys():
		var g: Dictionary = afterglow[tw]
		g["t"] = float(g["t"]) - dt
		if float(g["t"]) <= 0.0 or not is_instance_valid(tw):
			afterglow.erase(tw)
			continue
		g["tick"] = float(g["tick"]) - dt
		if float(g["tick"]) > 0.0:
			continue
		g["tick"] = n("afterglow_tick")
		var t: Tower = tw
		var a: Vector2 = g["a"]
		var b: Vector2 = g["b"]
		var dmg: float = float(t.def["damage"]) * n("afterglow_tick_power") * game.basic_damage_mult(t)
		for e: Enemy in game.collision_candidates(a, b, 6.0, 1.0):
			if e.dead or e.is_phased():
				continue
			if Geometry2D.get_closest_point_to_segment(e.position, a, b).distance_to(e.position) <= 4.0 + e.radius:
				game.damage_enemy(e, dmg, false, e.position, "tower", t, Game.DMG_QUIET)


## Prism switched targets: the old beam leaves a burning line (one per Prism, the newest).
func prism_retarget(t: Tower, old_pos: Vector2) -> void:
	if id != "vesper" or game.state != Game.State.WAVE:
		return
	afterglow[t] = {"a": t.position + t.muzzle(), "b": old_pos, "t": n("afterglow_life_s"), "tick": 0.0}


func _laser_jump(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.01:
		return
	for t: Tower in game.towers:
		if t.kind != "prism" or t.flooded:
			continue
		var from: Vector2 = t.position + t.muzzle()
		var k: int = 0
		for tg: Variant in [t.beam_target, t.beam2_target]:
			k += 1
			if tg == null or not is_instance_valid(tg) or (tg as Enemy).dead:
				continue
			var key: String = "%d:%d" % [t.get_instance_id(), k]
			if jumped.has(key):
				continue
			var x: Variant = Geometry2D.segment_intersects_segment(a, b, from, (tg as Enemy).position)
			if x == null:
				continue
			jumped.append(key)
			var at: Vector2 = x
			var r: float = n("jump_ring_radius_px")
			var dmg: float = float(t.def["damage"]) * n("jump_ring_base_tick_mult") * game.basic_damage_mult(t)
			for e: Enemy in game.enemies:
				if not e.dead and not e.is_phased() and e.position.distance_to(at) <= r + e.radius:
					game.damage_enemy(e, dmg, false, e.position, "tower", t)
			game.fx.ring(at, 3.0, r, 0.35, Color("ffd4ed"), 2.0)
			game.fx.flash(at, 10.0, 0.12, Color("fff2dc"))
			game.fx.text(at + Vector2(0, -12), "LASER JUMP", Color("e3b8ff"), 7, 0.7)
			Sfx.play("zap", 1.2, 0.05)
			if n("laser_jump_refund") > 0.0 and mirror_cd <= 0.0:
				# Mirror Step (augment): a Laser Jump gives the dash back
				mirror_cd = n("laser_refund_cd_s", 2.0)
				game.player.dash_charges = mini(game.player.dash_charges + 1, game.player.max_dash_charges())


## Light Show: Refraction also fires along Vesper's last dash (from where it started, its direction).
func light_show_line(reach: float) -> Array:
	if id != "vesper" or last_dash.is_empty() or game.run_time - float(last_dash[2]) > n("light_show_window"):
		return []
	var a: Vector2 = last_dash[0]
	var dir: Vector2 = ((last_dash[1] as Vector2) - a).normalized()
	return [a, a + dir * reach]


# ================================================================ 0.32 Bracken: Popcorn, Toadstool Toss, Backblast
func toss_charge() -> float:
	return 1.0 - toss_cd / maxf(0.01, game.player.dash_cooldown())


func try_toss() -> void:
	var p: Player = game.player
	if not p.is_active():
		return
	if toss_cd > 0.0:
		Sfx.play("denied", 1.2, 0.1)
		return
	var aim: Vector2 = p.position + p.facing.normalized() * n("toss_aim_px")
	# the nearest lane point to where he aims; the bounces then run up that lane toward the entrance
	var best: Array = []
	var bd: float = INF
	for li in Balance.LANES.size():
		var d: float = 0.0
		var total: float = game._lane_length(li)
		while d < total:
			var q: Vector2 = Game.lane_point(li, d)[0]
			var dd: float = q.distance_to(aim)
			if dd < bd:
				bd = dd
				best = [li, d]
			d += 6.0
	if best.is_empty():
		return
	toss_cd = p.dash_cooldown()
	var li2: int = int(best[0])
	var start: float = float(best[1])
	var from: Vector2 = p.position + Vector2(0, -6)
	for i in int(n("toss_bounces")):
		var dist: float = maxf(0.0, start - i * n("toss_spacing_px"))
		var at: Vector2 = Game.lane_point(li2, dist)[0]
		var tw: Tower = _still_for(at)
		var fly: float = 0.3 + 0.22 * i
		tosses.append({"from": from, "to": at, "t": fly, "total": fly, "tw": tw})
		from = at
	Sfx.play("lob", 1.3, 0.1)


## The nearest Spore Still that can reach a point owns the toss cloud there (null: no Still covers it).
func _still_for(at: Vector2) -> Tower:
	var best: Tower = null
	var bd: float = INF
	for t: Tower in game.towers:
		if t.kind != "spore" or t.flooded:
			continue
		var d: float = t.position.distance_to(at)
		if d <= t.attack_range() and d < bd:
			bd = d
			best = t
	return best


func _update_bracken(dt: float) -> void:
	toss_cd = maxf(0.0, toss_cd - dt)
	for i in range(tosses.size() - 1, -1, -1):
		var ts: Dictionary = tosses[i]
		ts["t"] = float(ts["t"]) - dt
		if float(ts["t"]) > 0.0:
			continue
		tosses.remove_at(i)
		var at: Vector2 = ts["to"]
		var tw: Tower = ts["tw"] if is_instance_valid(ts["tw"]) else null
		game.fx.dust_ring(at, 8.0, 6)
		if tw != null:
			game._spore_seed(tw, at)
		else:
			# no Still in reach (jan's fix): the bounce slows foes instead, no damage
			var r: float = n("toss_slow_radius")
			for e: Enemy in game.enemies:
				if not e.dead and not e.is_flying() and e.position.distance_to(at) <= r + e.radius:
					e.slow_amt = maxf(e.slow_amt, n("toss_slow"))
					e.slow_t = maxf(e.slow_t, n("toss_slow_time"))
			game.fx.ring(at, 3.0, r, 0.3, Color(0.72, 0.83, 0.45, 0.8), 1.5)
		Sfx.play("hit", 0.8, 0.05)
	# Popcorn bursts queued by deaths last frame (a capped number per frame)
	var done: int = 0
	while not pops.is_empty() and done < int(n("pop_per_frame")):
		var pp: Dictionary = pops.pop_front()
		done += 1
		var pos: Vector2 = pp["pos"]
		var c: Dictionary = pp["cloud"]
		var tw2: Tower = c["tw"] if is_instance_valid(c["tw"]) else null
		var dmg: float = float(c["v"]) * n("pop_cloud_dps_mult")
		var r2: float = n("pop_radius_px")
		for e2: Enemy in game.enemies:
			if not e2.dead and not e2.is_phased() and not e2.is_flying() and e2.position.distance_to(pos) <= r2 + e2.radius:
				game.damage_enemy(e2, dmg, false, e2.position, "tower", tw2, 0, String(c.get("credit", "")))
		game.fx.ring(pos, 2.0, r2, 0.25, Color(0.85, 0.9, 0.5, 0.9), 2.0)
		game.fx.smoke(pos, 4, Color(0.72, 0.83, 0.45, 0.5), 6.0, 14.0, 2.0, 0.5)


## Popcorn: a ground foe that dies in a cloud bursts (strongest overlapping cloud; bursts can chain).
func popcorn(e: Enemy) -> void:
	if id != "bracken":
		return
	var best: Dictionary = {}
	for g: Dictionary in game.ground:
		if g["kind"] != "spore":
			continue
		if e.position.distance_to(g["pos"]) <= float(g["r"]) + e.radius and (best.is_empty() or float(g["v"]) > float(best["v"])):
			best = g
	if not best.is_empty():
		pops.append({"pos": e.position, "cloud": best})


## Backblast: Full Bloom blows the surviving ground foes back up their lane (the Breaker half as far).
func backblast(targets: Array[Enemy], pushed: Array[int]) -> void:
	if id != "bracken":
		return
	for e: Enemy in targets:
		if e.dead or e.is_flying() or not e.on_lane() or pushed.has(e.uid):
			continue
		pushed.append(e.uid)
		e.pull_back(n("bloom_knockback_px") * (0.5 if e.is_boss() else 1.0))
		if n("bloom_stun_s") > 0.0 and not e.is_boss():
			e.stun(n("bloom_stun_s"))   # Gale Bloom (augment)
		game.fx.dust(e.position, 3, 4.0)


# ================================================================ 0.32 Rook: hover, Springboard, Bowling Drop
func _update_rook(dt: float) -> void:
	spring_cd = maxf(0.0, spring_cd - dt)
	var p: Player = game.player
	# Springboard: dash into a foe, bounce over it and get the dash back (shared cooldown)
	if p.is_dashing() and spring_cd <= 0.0:
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or e.is_flying():
				continue
			if e.position.distance_to(p.position) <= p.radius + e.radius + 2.0:
				spring_cd = n("springboard_cd_s")
				p.dash_t += n("springboard_travel_px") / maxf(1.0, p.dash_speed())
				p.dash_charges = mini(p.dash_charges + 1, p.max_dash_charges())
				game.fx.dust_ring(e.position, 8.0, 6)
				game.fx.text(p.position + Vector2(0, -18), "SPRINGBOARD", Color("7fd0c8"), 7, 0.7)
				Sfx.play("dash", 1.3, 0.05)
				break
	# Bowling Drop skids
	var speed: float = n("roll_speed")
	for i in range(skids.size() - 1, -1, -1):
		var sk: Dictionary = skids[i]
		var e2: Enemy = sk["e"]
		if not is_instance_valid(e2) or e2.dead or float(sk["left"]) <= 0.0:
			skids.remove_at(i)
			continue
		var step: float = minf(float(sk["left"]), speed * dt)
		sk["left"] = float(sk["left"]) - step
		if e2.on_lane():
			e2.pull_back(step)
		else:
			e2.position += (sk["dir"] as Vector2) * step
		if randf() < 0.5:
			game.fx.dust(e2.position + Vector2(0, 3), 1, 2.0)
		var hit: Array = sk["hit"]
		var tw: Tower = sk["tw"] if is_instance_valid(sk["tw"]) else null
		for o: Enemy in game.enemies:
			if o == e2 or o.dead or o.is_phased() or o.is_flying() or hit.has(o.uid):
				continue
			if o.position.distance_to(e2.position) <= o.radius + e2.radius + 2.0:
				hit.append(o.uid)
				o.stun(n("roll_stun_s"))
				game.damage_enemy(o, n("collision_damage") * float(sk["power"]), false, o.position, "tower", tw)
				game.fx.text(o.position + Vector2(0, -16), "STRIKE", Color("7fd0c8"), 6, 0.5)


## Low Hook is in Game._winch_attack. Bowling Drop: Reel In skids its targets back down the lane.
func bowling_drop(t: Tower, targets: Array[Enemy], power: float) -> void:
	if id != "rook":
		return
	for e: Enemy in targets:
		if e.dead or e.is_boss():
			continue
		var dir: Vector2 = (e.position - Balance.CORE_POS).normalized()
		skids.append({"e": e, "left": n("roll_reach_px"), "tw": t, "hit": [e.uid], "dir": dir, "power": power})
	if not targets.is_empty():
		game.fx.text(t.position + Vector2(0, -34), "BOWLING DROP", Color("7fd0c8"), 8, 1.0)


# ================================================================ 0.32 Latch: Easy Pickings, Repo Run, Return to Sender
func _update_latch(_dt: float) -> void:
	var p: Player = game.player
	if p.is_dashing() and carry.is_empty():
		for tr: Dictionary in game.traps:
			if int(tr["hits"]) > 0 or float(tr["fly"]) > 0.0 or float(tr["life"]) >= 0.0:
				continue
			var tw: Tower = tr["tower"]
			if not is_instance_valid(tw):
				continue
			if (tr["pos"] as Vector2).distance_to(p.position) <= float(tw.def["trap_radius"]) + p.radius + 3.0:
				carry = tr
				game.traps.erase(tr)
				game.fx.text(p.position + Vector2(0, -18), "REPO RUN", Color("ffd27a"), 7, 0.7)
				Sfx.play("ready", 1.4, 0.05)
				break
	elif not p.is_dashing() and not carry.is_empty():
		_drop_cage()


func _drop_cage() -> void:
	var tr: Dictionary = carry
	carry = {}
	var tw: Tower = tr["tower"]
	if not is_instance_valid(tw) or not game.towers.has(tw):
		return
	var p: Player = game.player
	var gap: float = float(tw.def["trap_gap"])
	var best: Array = []
	var bd: float = n("pickup_snap_px")
	for c: Array in game._lane_points_in_range(tw):
		var q: Vector2 = c[0]
		var dd: float = q.distance_to(p.position)
		if dd > bd:
			continue
		var free: bool = true
		for o: Dictionary in game.traps:
			if int(o["hits"]) > 0 and (o["pos"] as Vector2).distance_to(q) < gap:
				free = false
				break
		if free:
			bd = dd
			best = c
	tr["hits"] = game.cds_trap_hits(tw)
	(tr["uids"] as Array).clear()
	tr["pop"] = 0.25
	if not best.is_empty():
		tr["from"] = p.position + Vector2(0, -8)
		tr["pos"] = best[0]
		tr["lane"] = int(best[1])
		tr["dist"] = float(best[2])
		tr["fly"] = 0.15
		tr["fly_total"] = 0.15
	game.traps.append(tr)
	game.fx.ring(tr["pos"], 2.0, 14.0, 0.25, tw.color().lightened(0.3), 1.5)
	game.fx.text((tr["pos"] as Vector2) + Vector2(0, -10), "RE-ARMED", tw.color().lightened(0.3), 6, 0.6)


## Return to Sender: a foe caught by a Tripwire goes back to the last armed cage it passed (same lane, in reach).
func return_to_sender(e: Enemy, cast: int) -> void:
	if id != "latch" or e.dead or e.is_boss() or not e.on_lane() or int(sent.get(e.uid, -1)) == cast:
		return
	var best: Dictionary = {}
	for tr: Dictionary in game.traps:
		if int(tr["hits"]) <= 0 or float(tr["fly"]) > 0.0 or int(tr.get("lane", -1)) != e.lane:
			continue
		var d: float = float(tr.get("dist", -1.0))
		if d < 0.0 or d >= e.progress or e.progress - d > n("return_reach_px"):
			continue
		if best.is_empty() or d > float(best["dist"]):
			best = tr
	if best.is_empty():
		return
	sent[e.uid] = cast
	var from: Vector2 = e.position
	e.pull_back(e.progress - float(best["dist"]))
	game.fx.beam(from, e.position, Color("ffd27a"), 1.5, 0.3)
	game.fx.text(e.position + Vector2(0, -16), "RETURN TO SENDER", Color("ffd27a"), 6, 0.8)


# ================================================================ HUD
func action_label() -> String:
	match action():
		"lantern": return "LAMP %d/%d" % [lanterns.size(), int(n("lantern_max"))]
		"bash": return "BASH"
		"throw": return "TOSS"
	return "DASH"


func chips() -> Array:
	var out: Array = []
	match id:
		"chuddy":
			out.append(["Relay %d/%d" % [relay_count, int(n("relay_every"))], Color("76e4cc")])
		"kestrel":
			if thunder_t > 0.0:
				out.append(["THUNDER %.0fs" % ceilf(thunder_t), Color("ffe066")])
			else:
				out.append(["Static %d%%  %d/%d" % [int(static_k * 100.0), fills, int(n("thunder_fills"))], Color("ffb060") if static_k >= 1.0 else Color("d8c0a0")])
		"lamplighter":
			out.append(["Festival %d/%d" % [lantern_shots, int(n("festival_every"))], Color("f4c840")])
		"warden":
			out.append(["Siege %d/%d" % [siege_count, int(n("siege_every"))], Color("a8c8f0")])
		"vesper":
			if not last_dash.is_empty() and game.run_time - float(last_dash[2]) <= n("light_show_window"):
				out.append(["Light Show %.0fs" % ceilf(n("light_show_window") - (game.run_time - float(last_dash[2]))), Color("e3b8ff")])
		"rook":
			out.append(["Springboard" if spring_cd <= 0.0 else "Springboard %.0fs" % ceilf(spring_cd), Color("7fd0c8") if spring_cd <= 0.0 else Color("8aa8a4")])
		"latch":
			if not carry.is_empty():
				out.append(["Carrying a cage", Color("ffd27a")])
	return out


func _draw() -> void:
	Prof.begin(&"draw kit")
	_draw_body()
	Prof.end(&"draw kit")


func _draw_body() -> void:
	if game == null or game.state != Game.State.WAVE:
		return
	_draw_route_arrow()
	match id:
		"chuddy":
			var life: float = n("chalk_life")
			for i in range(1, chalk.size()):
				if chalk[i].distance_to(chalk[i - 1]) > 20.0:
					continue
				var a: float = clampf(1.0 - chalk_age[i] / life, 0.0, 1.0)
				draw_line(chalk[i - 1], chalk[i], Color(0.95, 1.0, 0.97, 0.55 * a), 2.0)
		"kestrel":
			for o: Dictionary in orbs:
				var op: Vector2 = o["pos"]
				var fl: float = 0.7 + 0.3 * sin(anim * 20.0 + op.x)
				draw_circle(op, 6.0, Color(1.0, 0.88, 0.4, 0.25 * fl))
				draw_circle(op, 3.0, Color(1.0, 0.95, 0.7, fl))
				draw_arc(op, game.aug.v("ball_lightning", "radius"), 0.0, TAU, 32, Color(1.0, 0.88, 0.4, 0.15), 1.0)
			# 0.25: the static bar as a small arc under her feet, and the Coil chain's reach while she
			# stands in a Coil zone (the chain starts from her)
			var pk: Vector2 = game.player.position
			if game.player.is_active():
				draw_arc(pk + Vector2(0, 2), 9.0, PI * 0.15, PI * 0.85, 12, Color(0, 0, 0, 0.5), 3.0)
				if static_k > 0.01:
					draw_arc(pk + Vector2(0, 2), 9.0, PI * 0.85 - PI * 0.7 * clampf(static_k, 0.0, 1.0), PI * 0.85, 12, Color("ffe066"), 2.0)
				for ct: Tower in game.towers:
					if ct.kind == "coil" and ct.player_inside:
						var sr: float = float(ct.def["chain_start_range"]) * (ct.tv(1, 1, "start_range_mult") if ct.lvl(1) >= 1 else 1.0)
						var ca: float = 0.35 if ct.is_ready() else 0.15
						for si in 24:
							var a0: float = si * TAU / 24.0 + anim * 0.8
							draw_arc(pk, sr, a0, a0 + TAU / 48.0, 3, Color(0.35, 0.82, 1.0, ca), 1.0)
						break
			if static_full():
				var p: Vector2 = game.player.position
				for k in 3:
					var ang: float = anim * 9.0 + k * TAU / 3.0
					draw_line(p + Vector2.from_angle(ang) * 6.0, p + Vector2.from_angle(ang + 0.6) * 11.0, Color("ffe066"), 1.0)
		"lamplighter":
			var r: float = n("lantern_radius")
			for l: Dictionary in lanterns:
				var lp: Vector2 = l["pos"]
				var flick: float = 0.75 + 0.25 * sin(anim * 9.0 + float(l["age"]) * 3.0)
				draw_circle(lp, r, Color(0.96, 0.78, 0.25, 0.07))
				draw_arc(lp, r, 0.0, TAU, 32, Color(0.96, 0.78, 0.25, 0.35), 1.0)
				var in_zone: bool = _lantern_tower(lp) != null
				draw_circle(lp + Vector2(0, -4), 6.0, Color(1.0, 0.85, 0.4, 0.25 * flick))
				draw_rect(Rect2(lp + Vector2(-3, -8), Vector2(6, 8)), Color("3a2e24"))
				draw_rect(Rect2(lp + Vector2(-2, -7), Vector2(4, 6)), Color(1.0, 0.88, 0.4, flick))
				draw_rect(Rect2(lp + Vector2(-2, -10), Vector2(4, 2)), Color("6a5a48"))
				if in_zone:
					draw_arc(lp + Vector2(0, -4), 8.0, 0.0, TAU, 12, Color(1, 1, 1, 0.5 * flick), 1.0)
		"vesper":
			for tw: Variant in afterglow.keys():
				var g: Dictionary = afterglow[tw]
				var al: float = clampf(float(g["t"]) / maxf(0.01, n("afterglow_life_s")), 0.0, 1.0)
				draw_line(g["a"], g["b"], Color(1.0, 0.55, 0.85, 0.35 * al), 4.0)
				draw_line(g["a"], g["b"], Color(1.0, 0.9, 0.95, 0.7 * al), 1.5)
			if not last_dash.is_empty() and game.run_time - float(last_dash[2]) <= n("light_show_window"):
				var da: Vector2 = last_dash[0]
				var db: Vector2 = last_dash[1]
				for di in 6:
					var f0: float = float(di) / 6.0
					draw_line(da.lerp(db, f0), da.lerp(db, f0 + 0.08), Color(0.89, 0.72, 1.0, 0.35), 1.0)
		"bracken":
			for ts: Dictionary in tosses:
				var k: float = 1.0 - float(ts["t"]) / maxf(0.01, float(ts["total"]))
				var at: Vector2 = (ts["from"] as Vector2).lerp(ts["to"], k) + Vector2(0, -sin(k * PI) * 14.0)
				draw_circle(at + Vector2(0, 2), 3.0, Color("e4d2ae"))
				draw_circle(at, 4.0, Color("c97a5e"))
				draw_circle(at + Vector2(-1, -1), 1.0, Color("f0d0b0"))
		"latch":
			if not carry.is_empty():
				var cp: Vector2 = game.player.position + Vector2(0, -28)
				draw_rect(Rect2(cp + Vector2(-4, -4), Vector2(8, 8)), Color("ffd27a"), false, 1.0)
				for bx in 3:
					draw_line(cp + Vector2(-2 + bx * 2, -4), cp + Vector2(-2 + bx * 2, 4), Color("e8e0f0"), 1.0)
		"warden":
			for e: Enemy in game.enemies:
				if e.dead or e.spot_t <= 0.0:
					continue
				var top: Vector2 = e.position + Vector2(0, -e.radius - 9.0)
				var bob: float = sin(anim * 6.0 + e.uid) * 1.0
				draw_colored_polygon(PackedVector2Array([top + Vector2(-4, bob), top + Vector2(4, bob), top + Vector2(0, 5 + bob)]), Color("ff6a3a"))
				draw_arc(e.position, e.radius + 3.0, 0.0, TAU, 16, Color(1.0, 0.42, 0.23, 0.6), 1.0)
