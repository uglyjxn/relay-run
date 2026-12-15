class_name Aug34
extends RefCounted
## 0.34 (jan): the 24 augments for the newer towers (Prism Relay, Spore Still, Kite Winch, C.D.S.).
## Game calls the hooks; the per-wave state lives here. Numbers come from data/augments.tres.

var game: Game

# Burning Glass: scorched lines {a, b, t, life, dps, w, tw, hit: {uid: next time}}
var burn_lines: Array[Dictionary] = []
# Spore Pods: {pos, t}
var pods: Array[Dictionary] = []
# Carrier: uid -> {t, tw, tick}
var carriers: Dictionary = {}
# Spore Trail
var trail_until: float = -1.0
var trail_tower: Tower = null
var trail_last: Vector2 = Vector2.ZERO
var trail_left: int = 0
# Cutting Line: "<winch id>:<foe uid>" -> uids already cut
var cut_hits: Dictionary = {}
# Cage Fight: uids of held foes with a held partner close by (rebuilt every frame)
var paired: Dictionary = {}
# Zip Line
var zip_cd: float = 0.0
# Relay Chain: prisms that already fired in this cast
var prism_chain: Array[Tower] = []
var _kite_arc: bool = false


func has(id: String) -> bool:
	return game.has_upgrade(id)


func v(id: String, key: String) -> float:
	return game.aug.v(id, key)


func reset() -> void:
	burn_lines.clear()
	pods.clear()
	carriers.clear()
	trail_until = -1.0
	trail_tower = null
	trail_left = 0
	cut_hits.clear()
	paired.clear()
	zip_cd = 0.0
	prism_chain.clear()


# ================================================================ per frame
func update(dt: float) -> void:
	zip_cd = maxf(0.0, zip_cd - dt)
	_update_burn(dt)
	_update_pods(dt)
	_update_carriers(dt)
	_update_trail()
	_update_pairs()


func _update_burn(dt: float) -> void:
	for i in range(burn_lines.size() - 1, -1, -1):
		var bl: Dictionary = burn_lines[i]
		bl["t"] = float(bl["t"]) - dt
		if float(bl["t"]) <= 0.0:
			burn_lines.remove_at(i)
			continue
		var a: Vector2 = bl["a"]
		var b: Vector2 = bl["b"]
		var w: float = float(bl["w"])
		var hit: Dictionary = bl["hit"]
		var tw: Tower = bl["tw"] if is_instance_valid(bl["tw"]) else null
		for e: Enemy in game.enemies:
			if e.dead or e.is_flying() or e.is_phased():
				continue
			if Geometry2D.get_closest_point_to_segment(e.position, a, b).distance_to(e.position) > w + e.radius * 0.5:
				continue
			if float(hit.get(e.uid, -1.0)) > game.run_time:
				continue
			hit[e.uid] = game.run_time + 0.5
			game.damage_enemy(e, float(bl["dps"]) * 0.5, false, e.position, "tower", tw, Game.DMG_QUIET | Game.DMG_FROM_SPECIAL, "aug:burning_glass")


func _update_pods(dt: float) -> void:
	if pods.is_empty():
		return
	var p: Player = game.player
	var r: float = v("spore_pods", "radius")
	for i in range(pods.size() - 1, -1, -1):
		var pd: Dictionary = pods[i]
		pd["t"] = float(pd["t"]) - dt
		if float(pd["t"]) <= 0.0:
			pods.remove_at(i)
			continue
		if not p.is_active() or p.position.distance_to(pd["pos"]) > r + p.radius:
			continue
		pods.remove_at(i)
		var best: Tower = null
		var bd: float = INF
		for t: Tower in game.towers:
			if t.kind == "spore" and t.position.distance_to(pd["pos"]) < bd:
				bd = t.position.distance_to(pd["pos"])
				best = t
		game.fx.dust_ring(pd["pos"], 8.0, 6, Color(0.72, 0.83, 0.45, 0.7))
		Sfx.play("coin", 1.4, 0.05)
		if best != null:
			best.cooldown = maxf(0.0, best.cooldown - v("spore_pods", "cut"))
			game.fx.text(best.position + Vector2(0, -30), "POD -%ds" % int(v("spore_pods", "cut")), Color("b7d474"), 7, 0.8)


func _update_carriers(dt: float) -> void:
	if carriers.is_empty():
		return
	var r: float = v("carrier", "radius")
	for uid: int in carriers.keys():
		var c: Dictionary = carriers[uid]
		var e: Enemy = c["e"]
		c["t"] = float(c["t"]) - dt
		if not is_instance_valid(e) or e.dead or e.uid != uid or float(c["t"]) <= 0.0:
			carriers.erase(uid)
			continue
		c["tick"] = float(c["tick"]) - dt
		if float(c["tick"]) > 0.0:
			continue
		c["tick"] = 0.5
		var tw: Tower = c["tw"] if is_instance_valid(c["tw"]) else null
		var dps: float = game.spore_dps(tw) if tw != null else float(Balance.TOWERS["spore"]["cloud_dps"])
		game.fx.smoke(e.position, 2, Color(0.72, 0.83, 0.45, 0.45), r * 0.5, 6.0, 2.5, 0.6)
		for o: Enemy in game.enemies:
			if o == e or o.dead or o.is_flying() or o.is_phased() or o.position.distance_to(e.position) > r + o.radius:
				continue
			game.damage_enemy(o, dps * 0.5, false, o.position, "tower", tw, Game.DMG_QUIET, "")


func _update_trail() -> void:
	if trail_left <= 0 or game.run_time > trail_until or not is_instance_valid(trail_tower):
		trail_left = 0
		return
	var p: Player = game.player
	if not p.is_active() or p.position.distance_to(trail_last) < v("spore_trail", "gap"):
		return
	trail_last = p.position
	if game.lane_distance(p.position) > v("spore_trail", "lane_reach"):
		return
	trail_left -= 1
	var r: float = game.spore_radius(trail_tower) * v("spore_trail", "radius_mult")
	game.add_ground("spore", p.position, r, v("spore_trail", "life"), game.spore_dps(trail_tower), trail_tower)
	var g: Dictionary = game.ground[game.ground.size() - 1]
	g["trail"] = true
	g["acid"] = trail_tower.lvl(0) >= 1
	g["slow"] = (trail_tower.tv(1, 2, "slow") if trail_tower.lvl(1) >= 2 else 0.0) + (v("thick_fog", "slow") if has("thick_fog") else 0.0)
	game.fx.dust_ring(p.position, r * 0.7, 5, Color(0.72, 0.83, 0.45, 0.6))


func _update_pairs() -> void:
	paired.clear()
	if not has("cage_fight"):
		return
	var held: Array[Enemy] = []
	for e: Enemy in game.enemies:
		if not e.dead and e.held_t > 0.0:
			held.append(e)
	if held.size() < 2:
		return
	var r: float = v("cage_fight", "radius")
	for i in held.size():
		for j in range(i + 1, held.size()):
			if held[i].position.distance_to(held[j].position) <= r:
				paired[held[i].uid] = true
				paired[held[j].uid] = true


# ================================================================ damage
## Extra multiplier for a tower hit (Cage Fight, Kite in a Storm).
func tower_mult(e: Enemy, tw: Tower) -> float:
	var m: float = 1.0
	if not paired.is_empty() and paired.has(e.uid) and e.held_t > 0.0:
		m *= v("cage_fight", "mult")
	if tw != null and tw.kind == "coil" and has("kite_storm") and e.tether_by != null and is_instance_valid(e.tether_by):
		m *= v("kite_storm", "mult")
	return m


## After a hit: Kite in a Storm runs a Coil shock down the tether to the Winch's other foes.
func after_hit(e: Enemy, dealt: float, tw: Tower) -> void:
	if _kite_arc or tw == null or tw.kind != "coil" or not has("kite_storm"):
		return
	var w: Tower = e.tether_by if e.tether_by != null and is_instance_valid(e.tether_by) else null
	if w == null or dealt <= 0.0:
		return
	_kite_arc = true
	for o: Enemy in w.tethers:
		if o == e or not is_instance_valid(o) or o.dead:
			continue
		game.fx.lightning([e.body(), w.position + w.muzzle(), o.body()] as Array[Vector2], Color("9ff0ff"), 0.18)
		game.damage_enemy(o, dealt * v("kite_storm", "arc"), false, o.body(), "tower", tw, Game.DMG_QUIET)
	_kite_arc = false


# ================================================================ Prism Relay
func prism_range_mult(t: Tower) -> float:
	return v("polished_lens", "range_mult") if t.kind == "prism" and has("polished_lens") else 1.0


func prism_damage_mult() -> float:
	return v("polished_lens", "mult") if has("polished_lens") else 1.0


func runner_in_range(t: Tower) -> bool:
	return has("sun_dial") and game.player.is_active() and game.player.position.distance_to(t.position) <= t.attack_range()


## Charge step multiplier for a beam on foe e (Sun Dial, Focal Point).
func prism_step_mult(t: Tower, e: Enemy) -> float:
	var m: float = 1.0
	if runner_in_range(t):
		m *= v("sun_dial", "ramp_mult")
	if has("focal_point") and prism_shared(t, e):
		m *= v("focal_point", "ramp_mult")
	return m


func prism_shared(t: Tower, e: Enemy) -> bool:
	if e == null:
		return false
	for o: Tower in game.towers:
		if o != t and o.kind == "prism" and (o.beam_target == e or o.beam2_target == e):
			return true
	return false


## Prism Break: a kill by a full beam opens 3 beams for a while.
func prism_kill(t: Tower, e: Enemy) -> void:
	if has("prism_break") and e.dead and t.beam_ramp >= game.prism_ramp_max(t) - 0.001:
		if t.break_until < game.run_time:
			game.fx.text(t.position + Vector2(0, -30), "PRISM BREAK", Color("ffd4ed"), 8, 1.0)
		t.break_until = game.run_time + v("prism_break", "time")


## Relay Chain: other Prisms on a Refraction's line fire too.
func refraction_chain(t: Tower, segs: Array, power: float) -> void:
	if not has("relay_chain"):
		return
	var reach: float = v("relay_chain", "reach")
	var next: Array[Tower] = []
	for o: Tower in game.towers:
		if o.kind != "prism" or prism_chain.has(o) or o.flooded:
			continue
		for sg: Array in segs:
			if Geometry2D.get_closest_point_to_segment(o.position, sg[0], sg[1]).distance_to(o.position) <= reach + Balance.TOWER_RADIUS:
				next.append(o)
				break
	for o2: Tower in next:
		prism_chain.append(o2)
	for o3: Tower in next:
		game.fx.text(o3.position + Vector2(0, -30), "RELAY", Color("ffd4ed"), 7, 0.8)
		game._special_prism(o3, power * v("relay_chain", "power"))


func burn(t: Tower, segs: Array) -> void:
	if not has("burning_glass"):
		return
	var down: Vector2 = Vector2(0, -t.muzzle().y)   # the scorch lies on the ground under the beam
	for sg: Array in segs:
		burn_lines.append({"a": (sg[0] as Vector2) + down, "b": (sg[1] as Vector2) + down, "t": v("burning_glass", "time"), "life": v("burning_glass", "time"),
			"dps": v("burning_glass", "dps") * game.basic_damage_mult(t), "w": v("burning_glass", "width"), "tw": t, "hit": {}})


# ================================================================ Spore Still
func spore_max_add() -> int:
	return int(v("overgrowth", "clouds")) if has("overgrowth") else 0


func spore_life_mult() -> float:
	return v("overgrowth", "life_mult") if has("overgrowth") else 1.0


func after_bloom(t: Tower, survivors: Array[Enemy]) -> void:
	if has("spore_trail"):
		trail_until = game.run_time + v("spore_trail", "time")
		trail_tower = t
		trail_left = int(v("spore_trail", "count"))
		trail_last = game.player.position
	if has("carrier"):
		for e: Enemy in survivors:
			if not e.dead and not e.is_flying():
				carriers[e.uid] = {"e": e, "t": v("carrier", "time"), "tw": t, "tick": 0.0}


func spore_kill(e: Enemy) -> void:
	if not has("spore_pods") or e.is_flying():
		return
	for g: Dictionary in game.ground:
		if g["kind"] == "spore" and e.position.distance_to(g["pos"]) <= float(g["r"]) + e.radius:
			pods.append({"pos": e.position, "t": v("spore_pods", "life")})
			return


# ================================================================ Kite Winch
func tether_time(t: Tower) -> float:
	return float(t.def["tether_time"]) + (v("strong_twine", "time_add") if has("strong_twine") else 0.0)


func tether_mult() -> float:
	return v("strong_twine", "mult") if has("strong_twine") else 1.0


## Cutting Line: ground foes crossing a held tether.
func cut_lines(t: Tower) -> void:
	if not has("cutting_line"):
		return
	var reach: float = v("cutting_line", "reach")
	var a: Vector2 = t.position   # the line's shadow on the ground, foot to foot
	for i in t.tethers.size():
		var te: Enemy = t.tethers[i]
		if not is_instance_valid(te) or te.dead:
			continue
		var key: String = "%d:%d" % [t.get_instance_id(), t.tether_uid[i]]
		var done: Array = cut_hits.get(key, [])
		cut_hits[key] = done
		var b: Vector2 = te.position
		for e: Enemy in game.enemies:
			if e == te or e.dead or e.is_flying() or e.is_phased() or done.has(e.uid):
				continue
			if Geometry2D.get_closest_point_to_segment(e.position, a, b).distance_to(e.position) > reach + e.radius * 0.5:
				continue
			done.append(e.uid)
			game.fx.spark(e.body(), Color("ffe6b0"), 3, 40.0)
			game.damage_enemy(e, v("cutting_line", "damage") * game.basic_damage_mult(t), false, e.body(), "tower", t)


func ground_time(base: float) -> float:
	return v("sky_anchor", "time") if has("sky_anchor") else base


func tether_kill(e: Enemy) -> void:
	if not has("spool_back") or e.tether_by == null or not is_instance_valid(e.tether_by):
		return
	var w: Tower = e.tether_by
	if w.kind == "winch" and not w.is_ready():
		w.cooldown = maxf(0.0, w.cooldown - v("spool_back", "cut"))
		game.fx.text(w.position + Vector2(0, -30), "SPOOL -%ds" % int(v("spool_back", "cut")), w.color().lightened(0.3), 7, 0.7)


## Zip Line: a dash into a Winch zone rides its line to the tethered foe.
func zone_enter(t: Tower) -> void:
	if t.kind != "winch" or not has("zip_line") or zip_cd > 0.0 or not game.player.is_dashing():
		return
	var target: Enemy = null
	for e: Enemy in t.tethers:
		if is_instance_valid(e) and not e.dead and (target == null or e.is_flying()):
			target = e
	if target == null:
		return
	zip_cd = v("zip_line", "cd")
	var from: Vector2 = game.player.position
	var to: Vector2 = target.position.clamp(Balance.VIEW.position + Vector2(8, 8), Balance.VIEW.end - Vector2(8, 8))
	game.fx.beam(from, to, Color("d9b574"), 3.0, 0.35)
	game.fx.beam(from, to, Color("fff2dc"), 1.0, 0.25)
	game.player.position = to
	game.fx.dust_ring(to, 10.0, 8)
	if target.is_flying() or bool(target.def.get("flying", false)):
		target.grounded_t = maxf(target.grounded_t, ground_time(float(t.def["ground_time"])))
		target.grounded_mult = maxf(target.grounded_mult, t.tv(1, 2, "ground_mult") if t.lvl(1) >= 2 else float(t.def["ground_mult"]))
	game.damage_enemy(target, v("zip_line", "damage"), false, target.body(), "player", null, 0, "aug:zip_line")
	game.fx.text(to + Vector2(0, -20), "ZIP LINE", Color("d9b574"), 8, 0.8)
	Sfx.play("swoop", 1.2)


# ================================================================ C.D.S.
func cds_trap_add() -> int:
	return int(v("bulk_order", "traps")) if has("bulk_order") else 0


func rearmed(tw: Tower, pos: Vector2) -> void:
	if not has("hair_trigger"):
		return
	var r: float = v("hair_trigger", "radius")
	var dmg: float = float(tw.def["trap_damage"]) * game.basic_damage_mult(tw) * v("hair_trigger", "mult")
	for e: Enemy in game.collision_candidates(pos, pos, r, 1.0):
		if e.dead or e.is_phased() or (e.is_flying() and tw.lvl(1) < 1) or e.position.distance_to(pos) > r + e.radius:
			continue
		game.damage_enemy(e, dmg, false, pos, "tower", tw)
	game.fx.ring(pos, 3.0, r, 0.25, Color("ffe6b0"), 2.0)


## Trap Line: wires between neighbouring armed traps of this C.D.S. on one lane.
func trap_line(t: Tower, power: float, cast: int) -> void:
	if not has("trap_line"):
		return
	var armed: Array[Dictionary] = []
	for tr: Dictionary in game.traps:
		if tr["tower"] == t and int(tr["hits"]) > 0 and float(tr["fly"]) <= 0.0 and int(tr["lane"]) >= 0:
			armed.append(tr)
	armed.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return int(x["lane"]) < int(y["lane"]) or (int(x["lane"]) == int(y["lane"]) and float(x["dist"]) < float(y["dist"])))
	var d: Dictionary = t.def
	for i in armed.size() - 1:
		var p: Dictionary = armed[i]
		var q: Dictionary = armed[i + 1]
		if int(p["lane"]) != int(q["lane"]) or float(q["dist"]) - float(p["dist"]) > v("trap_line", "max_gap"):
			continue
		var a: Vector2 = p["pos"]
		var b: Vector2 = q["pos"]
		game.wires.append({"cast": cast, "pos": a.lerp(b, 0.5), "a": a, "b": b, "lane": int(p["lane"]), "dist": float(p["dist"]),
			"t": float(d["wire_time"]), "total": float(d["wire_time"]), "tower": t, "power": power, "uids": [], "drop_t": 0.0, "trap_line": true})


## Decoy Cage: the spent cage a hunter goes for, or null.
func decoy_for(e: Enemy) -> Variant:
	if not has("decoy_cage"):
		return null
	var best: Variant = null
	var bd: float = v("decoy_cage", "radius")
	for tr: Dictionary in game.traps:
		if int(tr["hits"]) > 0 or float(tr["fly"]) > 0.0 or float(tr["life"]) >= 0.0:
			continue
		var dd: float = e.position.distance_to(tr["pos"])
		if dd < bd:
			bd = dd
			best = tr["pos"]
	return best


## Shell Game: a Mortar shell re-arms spent cages under its blast.
func shell_landed(at: Vector2, aoe: float) -> void:
	if not has("shell_game"):
		return
	for tr: Dictionary in game.traps:
		var tw: Tower = tr["tower"]
		if int(tr["hits"]) > 0 or float(tr["fly"]) > 0.0 or not is_instance_valid(tw):
			continue
		if (tr["pos"] as Vector2).distance_to(at) <= aoe:
			tr["hits"] = game.cds_trap_hits(tw)
			(tr["uids"] as Array).clear()
			tr["pop"] = 0.25
			game.fx.text(tr["pos"] + Vector2(0, -10), "SHELL GAME", Color("ffb070"), 6, 0.6)


# ================================================================ drawing (Arena, under units)
func draw(c: CanvasItem, anim: float) -> void:
	for bl: Dictionary in burn_lines:
		var k: float = clampf(float(bl["t"]) / 0.8, 0.0, 1.0)
		var a: Vector2 = bl["a"]
		var b: Vector2 = bl["b"]
		c.draw_line(a, b, Color(1.0, 0.45, 0.2, 0.22 * k), float(bl["w"]) * 1.4)
		c.draw_line(a, b, Color(1.0, 0.75, 0.4, 0.5 * k), 1.5)
		var n: int = int(a.distance_to(b) / 18.0)
		for j in n:
			var ph: float = fmod(anim * 0.9 + j * 0.37, 1.0)
			var fp: Vector2 = a.lerp(b, (j + 0.5) / n) + Vector2(0, -ph * 5.0)
			c.draw_rect(Rect2(fp, Vector2(1.5, 1.5)), Color(1.0, 0.8, 0.4, k * (1.0 - ph)))
	for pd: Dictionary in pods:
		var pp: Vector2 = pd["pos"]
		var a2: float = clampf(float(pd["t"]) / 1.0, 0.0, 1.0)
		var bob: float = sin(anim * 4.0 + pp.x) * 1.0
		c.draw_circle(pp + Vector2(0, 2), 3.5, Color(0, 0, 0, 0.25 * a2))
		c.draw_circle(pp + Vector2(0, bob - 1), 3.0, Color(Color("b7d474"), a2))
		c.draw_circle(pp + Vector2(-1, bob - 2), 1.2, Color(Color("faf3af"), a2))
		c.draw_arc(pp, 6.0 + sin(anim * 5.0), 0.0, TAU, 14, Color(Color("b7d474"), 0.4 * a2), 1.0)
	for uid: int in carriers.keys():
		var e: Enemy = carriers[uid]["e"]
		if is_instance_valid(e) and not e.dead:
			c.draw_circle(e.position, v("carrier", "radius"), Color(0.72, 0.83, 0.45, 0.12))
