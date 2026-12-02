class_name Augments
extends Node2D
## Augments: picked 1 of 3 at the start of a run and after every wave. Each has a rarity
## (Standard / Rare / Mythic) and a synergy tag (Stride / Circuit / Salvage / Bastion / Wager);
## owning enough of one tag unlocks set bonuses. Values live in data/augments.tres.
## This node also runs the runner-movement augments (dash damage, trails, cords).

var game: Game
var owned: Array[String] = []
var anim: float = 0.0
var last_unlock: String = ""        # set tag whose bonus the last add() unlocked
var last_unlock_desc: String = ""
var dmg_log: Array[Vector2] = []    # runner damage, for the debug overlay
var total_damage: float = 0.0

# Dash Strike / Ricochet Dash: foes already hit during the current dash
var dash_hits: Array[int] = []
# Wake Trail
var trail: Array[Dictionary] = []
var _last_trail_pos: Vector2 = Vector2.INF
# Static Step
var step_accum: float = 0.0
var steps: int = 0
var charges: int = 0
# Shoulder Check
var shoulder_cd: float = 0.0
# Drag Line
var line_tower: Tower = null


func _ready() -> void:
	z_index = 2


# ------------------------------------------------------------ ownership, values, sets
func has(id: String) -> bool:
	return owned.has(id)


func add(id: String) -> void:
	last_unlock = ""
	last_unlock_desc = ""
	if owned.has(id) or not Balance.AUGMENTS.has(id):
		return
	var tag: String = String(Balance.AUGMENTS[id].get("tag", ""))
	var before: int = set_tier(tag)
	owned.append(id)
	if tag != "" and set_tier(tag) > before:
		last_unlock = tag
		var tiers: Array = Balance.SETS[tag]["tiers"]
		last_unlock_desc = String(tiers[set_tier(tag) - 1]["desc"])
	if game != null and game.player != null:
		game.player.refresh_stats()


## 0.15: runner-only augments change kit numbers. Returns `base` with every owned augment's
## "kit" entry for `key` applied: {"add": x}, {"mult": x} or {"set": x}.
func kit_value(key: String, base: float) -> float:
	var val: float = base
	for id: String in owned:
		var k: Dictionary = Balance.AUGMENTS[id].get("kit", {})
		if not k.has(key):
			continue
		var m: Dictionary = k[key]
		if m.has("set"):
			val = float(m["set"])
		val += float(m.get("add", 0.0))
		val *= float(m.get("mult", 1.0))
	return val


func v(id: String, key: String) -> float:
	return float(Balance.AUGMENTS[id].get(key, 0.0))


func cfg(id: String) -> Dictionary:
	return Balance.AUGMENTS.get(id, {})


func display_name(id: String = "") -> String:
	if id == "":
		return ", ".join(owned.map(func(x: String) -> String: return String(cfg(x).get("name", x))))
	return String(cfg(id).get("name", id))


func tag_count(tag: String) -> int:
	var n: int = 0
	for id: String in owned:
		if String(Balance.AUGMENTS[id].get("tag", "")) == tag:
			n += 1
	return n


## 0.14 Sigma Grindset: owned augments whose set has no other owned member.
func lone_count() -> int:
	var n: int = 0
	for id: String in owned:
		var tag: String = String(Balance.AUGMENTS[id].get("tag", ""))
		if tag == "" or tag_count(tag) == 1:
			n += 1
	return n


## How many tiers of a synergy set are unlocked (0 = none).
func set_tier(tag: String) -> int:
	if tag == "" or not Balance.SETS.has(tag):
		return 0
	var n: int = tag_count(tag)
	var reached: int = 0
	var tiers: Array = Balance.SETS[tag]["tiers"]
	for i in tiers.size():
		if n >= int(tiers[i]["count"]):
			reached = i + 1
	return reached


## A set-bonus value if that tier is unlocked, otherwise `default`.
func set_value(tag: String, key: String, default: float) -> float:
	var tiers: Array = Balance.SETS[tag]["tiers"]
	var reached: int = set_tier(tag)
	for i in reached:
		if (tiers[i] as Dictionary).has(key):
			return float(tiers[i][key])
	return default


func log_damage(amount: float, t: float) -> void:
	total_damage += amount
	dmg_log.append(Vector2(t, amount))


func dps(now: float, window: float = 5.0) -> float:
	while not dmg_log.is_empty() and dmg_log[0].x < now - window:
		dmg_log.pop_front()
	var s: float = 0.0
	for d: Vector2 in dmg_log:
		s += d.y
	return s / window


## Short live-state chips for the HUD: [text, colour]
func status_chips() -> Array:
	var out: Array = []
	if has("mald") and game.mald_stacks > 0:
		out.append(["Mald +%d%%" % int(v("mald", "per_heart") * game.mald_stacks * 100.0), Color("78cc4a")])
	if has("greentext_saga") and game.state == Game.State.WAVE:
		out.append([">saga %d/%d" % [mini(game.saga_lines, int(v("greentext_saga", "lines"))), int(v("greentext_saga", "lines"))], Color("78cc4a")])
	if has("two_more_weeks") and game.held_bonus > 0:
		out.append(["Held %dg" % game.held_bonus, Color("78cc4a")])
	if has("cope") and game.cope_t > 0.0:
		out.append(["Coping", Color("78cc4a")])
	if has("grand_tour") and game.state == Game.State.WAVE and not game.tour_done:
		out.append(["Tour %d/%d" % [game.tour_fired.size(), game.towers.size()], Color("9ff0ff")])
	if has("copium_tank") and not game.copium_used:
		out.append(["Copium", Color("78cc4a")])
	if has("static_step"):
		out.append(["Static %d" % charges, Color("9ff0ff")])
	if has("shoulder_check"):
		out.append(["Check " + ("READY" if shoulder_cd <= 0.0 else "%.0fs" % ceilf(shoulder_cd)), Color("9ff0ff")])
	if has("dead_run"):
		if game.dead_run_charged:
			out.append(["Dead Run READY", Color("ffd84a")])
		else:
			out.append(["Dead Run %d%%" % int(100.0 * game.outside_time / v("dead_run", "time")), Color("c8b8ff")])
	if has("long_haul"):
		out.append(["Haul +%d%%" % int(100.0 * game.long_haul_bonus()), Color("c8b8ff")])
	if has("return_trip") and game.trip_anchor != null:
		out.append(["Trip %d/2" % game.trip_others.size(), Color("8cf06b")])
	if has("momentum") and game.momentum_links > 0 and game.run_time - game.last_special_t <= v("momentum", "window"):
		out.append(["Momentum x%d" % game.momentum_links, Color("ffb050")])
	if has("overclock") and game.state == Game.State.WAVE:
		var n_ud: int = 0
		for t: Tower in game.towers:
			if game.is_underdog(t):
				n_ud += 1
		if n_ud > 0:
			out.append(["Underdog x%d" % n_ud, Color("ffb050")])
	if has("double_dash"):
		out.append(["Dash %d/%d" % [game.player.dash_charges, game.player.max_dash_charges()], Color("9ff0ff")])
	if has("tailwind") and game.player.tailwind_stacks > 0:
		out.append(["Tailwind x%d" % game.player.tailwind_stacks, Color("9ff0ff")])
	if has("blink_relay") and game.player.blink_ready:
		out.append(["Blink READY", Color("9ff0ff")])
	if has("coupon") and game.state == Game.State.BUILD:
		out.append(["Coupon FREE" if game.coupon_free_next() else "Coupon %d/%d" % [game.coupon_count % int(v("coupon", "every")), int(v("coupon", "every"))], Color("ffd84a")])
	if has("scrapyard") and game.scrap_discount and game.state == Game.State.BUILD:
		out.append(["Scrap -25%", Color("ffd84a")])
	if has("battery_pack") and game.state == Game.State.WAVE:
		var best: int = 0
		for t: Tower in game.towers:
			if t.kind == "coil" and t.is_ready():
				best = maxi(best, int(floor(t.ready_wait * v("battery_pack", "per_second"))))
		if best > 0:
			out.append(["Battery +%d" % best, Color("5ad2ff")])
	return out


func reset_wave() -> void:
	dash_hits.clear()
	trail.clear()
	_last_trail_pos = Vector2.INF
	line_tower = null
	shoulder_cd = 0.0


# ------------------------------------------------------------ hooks called by Player / Game / Enemy
func on_dash_start(from: Vector2) -> void:
	dash_hits.clear()
	if game.state != Game.State.WAVE:
		return
	if has("afterimage"):
		var s: Shell = game.new_shell()
		s.setup(game, null, from, from, v("afterimage", "delay"), v("afterimage", "damage"), v("afterimage", "radius"), false)
		s.ghost = true
		s.source = "player"
		s.credit = "aug:afterimage"
	if has("pickpocket"):
		game.coins.magnet(from, v("pickpocket", "radius"))   # 0.17 Magnet Dash
	if has("static_step") and charges > 0:
		var r: float = v("static_step", "radius")
		var dmg: float = v("static_step", "damage_per_charge") * charges
		for e: Enemy in game.enemies:
			if not e.dead and e.position.distance_to(from) <= r + e.radius:
				game.damage_enemy(e, dmg, false, e.position, "player", null, 0, "aug:static_step")
		game.fx.ring(from, 6.0, r, 0.3, Color("9ff0ff"), 2.0)
		game.fx.spark(from, Color("9ff0ff"), 10, 90.0)
		Sfx.play("zap", 0.8)
		charges = 0
		steps = 0
	if has("live_wire"):
		var cands: Array[Enemy] = []
		for e: Enemy in game.enemies:
			if not e.dead and e.position.distance_to(from) <= v("live_wire", "range"):
				cands.append(e)
		cands.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_to(from) < b.position.distance_to(from))
		for i in mini(int(v("live_wire", "targets")), cands.size()):
			var e2: Enemy = cands[i]
			game.fx.lightning([from, e2.position] as Array[Vector2], Color("9ff0ff"), 0.15)
			game.damage_enemy(e2, v("live_wire", "damage"), false, e2.position, "player", null, 0, "aug:live_wire")
		if not cands.is_empty():
			Sfx.play("zap", 1.3, 0.05)


## Called while dashing when the dash runs into a wall, tower or the core. Returns true to bounce.
func on_dash_blocked() -> bool:
	if not has("ricochet_dash") or game.player.bounced:
		return false
	dash_hits.clear()
	game.fx.ring(game.player.position, 3.0, 16.0, 0.25, Color("ffd84a"), 2.0)
	Sfx.play("shoot", 0.6)
	return true


## A Hunter or Harrier touched the player. Returns true when Shoulder Check handled it (no damage to the player).
func try_shoulder_check(e: Enemy) -> bool:
	if not has("shoulder_check") or shoulder_cd > 0.0 or not game.player.is_active():
		return false
	var dir: Vector2 = (e.position - game.player.position).normalized()
	e.position += dir * 14.0
	e.vel = dir * v("shoulder_check", "knockback")
	e.stun(v("shoulder_check", "stun"))
	e.lunge_state = 0
	shoulder_cd = v("shoulder_check", "cooldown")
	game.damage_enemy(e, v("shoulder_check", "damage"), false, e.position, "player", null, 0, "aug:shoulder_check")
	game.fx.text(e.position + Vector2(0, -14), "CHECK!", Color("ffd84a"), 8, 0.8)
	game.add_shake(3.0)
	Sfx.play("thump", 1.3)
	return true


# ------------------------------------------------------------ per-frame (wave only)
func update(delta: float, player_in_zone: bool) -> void:
	anim += delta
	shoulder_cd = maxf(0.0, shoulder_cd - delta)
	var p: Player = game.player
	if has("dash_strike") and p.is_dashing():
		_dash_contact(v("dash_strike", "damage"), v("dash_strike", "reach"), "aug:dash_strike")
	if has("ricochet_dash") and p.is_dashing() and p.bounced:
		_dash_contact(v("ricochet_dash", "damage"), v("ricochet_dash", "reach"), "aug:ricochet_dash")
	if has("static_step") and p.is_active() and not p.is_dashing():
		step_accum += p.distance_moved
		while step_accum >= v("static_step", "step_px"):
			step_accum -= v("static_step", "step_px")
			steps += 1
			if steps >= int(v("static_step", "steps_per_charge")):
				steps = 0
				charges += 1
				game.fx.text(p.position + Vector2(0, -16), "CHARGE %d" % charges, Color("9ff0ff"), 7, 0.6)
	if has("wake_trail"):
		_update_trail(delta, player_in_zone)
	if has("drag_line"):
		_update_line()
	queue_redraw()


func _dash_contact(dmg: float, reach: float, credit: String) -> void:
	var p: Player = game.player
	for e: Enemy in game.enemies:
		if e.dead or dash_hits.has(e.uid):
			continue
		if e.position.distance_to(p.position) <= e.radius + p.radius + reach:
			dash_hits.append(e.uid)
			game.damage_enemy(e, dmg, false, e.position, "player", null, 0, credit)


func _update_trail(delta: float, player_in_zone: bool) -> void:
	var p: Player = game.player
	for i in range(trail.size() - 1, -1, -1):
		trail[i]["t"] = float(trail[i]["t"]) - delta
		if float(trail[i]["t"]) <= 0.0:
			trail.remove_at(i)
	var fast: bool = p.vel.length() >= p.move_speed() * v("wake_trail", "min_speed_frac")
	if p.is_active() and fast and not player_in_zone:
		if _last_trail_pos == Vector2.INF or p.position.distance_to(_last_trail_pos) >= v("wake_trail", "spacing"):
			trail.append({"pos": p.position, "t": v("wake_trail", "life")})
			_last_trail_pos = p.position
	else:
		_last_trail_pos = Vector2.INF
	if trail.is_empty():
		return
	var r: float = v("wake_trail", "radius")
	for e: Enemy in game.enemies:
		if e.dead or e.trail_cd > 0.0:
			continue
		for n: Dictionary in trail:
			if e.position.distance_to(n["pos"]) <= r + e.radius:
				e.trail_cd = v("wake_trail", "tick")
				game.damage_enemy(e, v("wake_trail", "damage"), false, e.position, "player", null, 0, "aug:wake_trail")
				break


func line_active() -> bool:
	return has("drag_line") and line_tower != null and is_instance_valid(line_tower) \
		and game.player.is_active() and line_tower.position.distance_to(game.player.position) <= v("drag_line", "max_length")


func _update_line() -> void:
	if not line_active():
		return
	var a: Vector2 = line_tower.position + Vector2(0, -8)
	var b: Vector2 = game.player.position
	for e: Enemy in game.enemies:
		if e.dead or e.line_cd > 0.0:
			continue
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, a, b)
		if e.position.distance_to(q) <= v("drag_line", "width") + e.radius:
			e.line_cd = v("drag_line", "tick")
			game.damage_enemy(e, v("drag_line", "damage"), false, e.position, "player", null, 0, "aug:drag_line")
			game.fx.spark(e.position, Color("9ff0ff"), 3, 40.0)


# ------------------------------------------------------------ drawing
func _draw() -> void:
	if game.state != Game.State.WAVE:
		return
	if has("wake_trail"):
		for n: Dictionary in trail:
			var k: float = float(n["t"]) / v("wake_trail", "life")
			var pos: Vector2 = n["pos"]
			draw_circle(pos + Vector2(0, 3), 3.0 + 2.0 * k, Color(1.0, 0.75, 0.3, 0.25 * k))
			if fmod(anim * 20.0 + pos.x, 3.0) < 1.5:
				draw_rect(Rect2(pos + Vector2(randf_range(-3, 3), randf_range(-1, 4)), Vector2(2, 2)), Color(1.0, 0.9, 0.5, k))
	if has("drag_line") and line_tower != null and is_instance_valid(line_tower) and game.player.is_active():
		var a: Vector2 = line_tower.position + Vector2(0, -8)
		var b: Vector2 = game.player.position
		if line_active():
			var pts: PackedVector2Array = PackedVector2Array()
			var segs: int = maxi(2, int(a.distance_to(b) / 12.0))
			var nrm: Vector2 = (b - a).orthogonal().normalized()
			for i in segs + 1:
				var k2: float = float(i) / segs
				var off: float = 0.0 if i == 0 or i == segs else randf_range(-2.5, 2.5)
				pts.append(a.lerp(b, k2) + nrm * off)
			draw_polyline(pts, Color(0.35, 0.8, 1.0, 0.35), 4.0)
			draw_polyline(pts, Color(0.85, 0.97, 1.0, 0.9), 1.0)
		else:
			# out of range: the cord shows as a faint broken line
			var segs2: int = int(a.distance_to(b) / 10.0)
			for i in segs2:
				if i % 2 == 0:
					draw_line(a.lerp(b, float(i) / segs2), a.lerp(b, float(i + 1) / segs2), Color(0.5, 0.7, 0.9, 0.25), 1.0)
	if has("static_step") and charges > 0 and game.player.is_active():
		for i in charges:
			var ang: float = anim * 4.0 + i * TAU / charges
			draw_circle(game.player.position + Vector2.from_angle(ang) * 11.0 + Vector2(0, -4), 1.5, Color("9ff0ff"))
	if has("shoulder_check") and shoulder_cd <= 0.0 and game.player.is_active():
		var fa: float = game.player.facing.angle()
		draw_arc(game.player.position + Vector2(0, -3), 11.0, fa - PI * 0.3, fa + PI * 0.3, 6, Color(1.0, 0.85, 0.3, 0.7), 1.5)
	if game.cloak_t > 0.0 and game.player.is_active() and is_instance_valid(game.cloak_tower):
		var cr: float = game.cloak_tower.tv(0, 3, "cloak_radius")
		draw_arc(game.player.position + Vector2(0, -3), cr, anim * 3.0, anim * 3.0 + TAU * 0.8, 20, Color(0.6, 0.95, 1.0, 0.6), 1.0)
		draw_arc(game.player.position + Vector2(0, -3), cr - 3.0, -anim * 4.0, -anim * 4.0 + TAU * 0.6, 20, Color(0.6, 0.95, 1.0, 0.35), 1.0)
