class_name Paths36
extends RefCounted
## 0.36 (jan): the third upgrade path of every tower (path index 2). jan's picks from the workshop:
## Ballista Spotter, Bell Knell, Mortar Siege Gun, Coil Overvolt, C.D.S. Iron Cages, Prism Lattice,
## Spore Still Fairy Ring, Kite Winch Kite Corps. Game calls the hooks; numbers live in data/towers.tres
## (paths[2].tiers). Per-tower state sits in Tower.p36, per-foe state in Enemy (paint_t, melt_n, locked_once).

const P := 2   # the third path

var game: Game
var walls: Array[Dictionary] = []   # Prism Light Wall: {a, b, t, dps, slow, tw, tick}
var any_paint: bool = false          # a painted foe exists (Ballista Spotter): cheap early-out for targeting


func reset() -> void:
	walls.clear()
	any_paint = false
	for t: Tower in game.towers:
		t.p36 = {}


static func has(t: Tower, tier: int) -> bool:
	return t != null and is_instance_valid(t) and t.lvl(P) >= tier


static func n(t: Tower, tier: int, key: String) -> float:
	return t.tv(P, tier, key)


static func _big(e: Enemy) -> bool:
	return e.elite or e.is_boss() or e.kind == "heavy"


func _toughest(from: Vector2, r: float, ground_only: bool) -> Enemy:
	var best: Enemy = null
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or (ground_only and e.is_flying()) or e.position.distance_to(from) > r:
			continue
		if best == null or e.hp > best.hp:
			best = e
	return best


# ================================================================ rates and damage
## Multiplies the tower's basic attack interval (smaller = faster).
func rate_mult(t: Tower) -> float:
	var m: float = 1.0
	if t.kind == "ballista" and has(t, 1) and float(t.p36.get("quiver_until", -1.0)) > game.run_time:
		m /= n(t, 1, "quiver_rate")   # Fresh Quiver
	if t.kind == "winch" and has(t, 2) and float(t.p36.get("reel_until", -1.0)) > game.run_time:
		m /= n(t, 2, "reel_rate")     # Quick Reel
	return m


## Basic attack damage (Coil High Voltage, Mortar Heavy Shells).
func basic_mult(t: Tower) -> float:
	if t.kind == "coil" and has(t, 1):
		return n(t, 1, "shock_mult")
	if t.kind == "mortar" and has(t, 1):
		return n(t, 1, "shell_mult")
	return 1.0


func shell_aoe_mult(t: Tower) -> float:
	return n(t, 1, "aoe_mult") if t.kind == "mortar" and has(t, 1) else 1.0


## Tower damage multiplier against one foe (painted, Shaped Charge, Bear Traps).
func tower_mult(e: Enemy, tw: Tower) -> float:
	if tw == null or not is_instance_valid(tw) or tw.lvl(P) <= 0:
		return 1.0
	match tw.kind:
		"ballista":
			if has(tw, 2) and e.paint_t > 0.0:
				return n(tw, 2, "paint_mult")
		"mortar":
			if has(tw, 2) and _big(e):
				return n(tw, 2, "big_mult")
		"cds":
			if _big(e):
				return n(tw, 1, "big_mult")
	return 1.0


## Hits that ignore armour: Shaped Charge shells, Bear Traps.
func pierces(tw: Tower) -> bool:
	if tw == null or not is_instance_valid(tw):
		return false
	return (tw.kind == "mortar" and has(tw, 2)) or (tw.kind == "cds" and has(tw, 1))


## After every hit (Arc Welder: basic shocks melt armour).
func after_hit(e: Enemy, tw: Tower, special: bool, flags: int) -> void:
	if e.dead or tw == null or tw.kind != "coil" or not has(tw, 2) or special or (flags & Game.DMG_FROM_SPECIAL):
		return
	e.melt_n = mini(e.melt_n + 1, int(n(tw, 2, "melt_max")))
	e.melt_t = n(tw, 2, "melt_time")


# ================================================================ zones
func zone_enter(t: Tower) -> void:
	if t.lvl(P) <= 0:
		return
	match t.kind:
		"prism":
			if has(t, 2):   # Sun Shard
				t.beam_ramp = game.prism_ramp_max(t)
				game.fx.ring(t.position + Vector2(0, -20), 2.0, 16.0, 0.35, Color("ffd860"), 2.0)
				game.fx.text(t.position + Vector2(0, -40), "SUN SHARD", Color("ffd860"), 7, 0.8)
		"spore":
			if has(t, 2):   # Footprints
				t.p36["foot_until"] = game.run_time + n(t, 2, "foot_time")
				t.p36["foot_last"] = Vector2.INF
		"winch":
			if has(t, 2):   # Quick Reel
				t.p36["reel_until"] = game.run_time + n(t, 2, "reel_time")


func zone_exit(t: Tower) -> void:
	if t.kind == "ballista" and has(t, 1):   # Fresh Quiver
		t.p36["quiver_until"] = game.run_time + n(t, 1, "quiver_time")


# ================================================================ per frame
func update(dt: float) -> void:
	var p: Player = game.player
	var dashing: bool = p.is_active() and p.is_dashing()
	var paint_tw: Tower = null
	var trod: Array[Tower] = []
	var cutters: Array[Tower] = []
	for t: Tower in game.towers:
		if t.lvl(P) <= 0:
			continue
		match t.kind:
			"ballista":
				if has(t, 2) and paint_tw == null:
					paint_tw = t
			"spore":
				if has(t, 1):
					trod.append(t)
				if has(t, 2):
					_footprints(t)
			"winch":
				if has(t, 1):
					cutters.append(t)
				if has(t, 3):
					_update_swarm(t, dt)
			"cds":
				if has(t, 3):
					_update_maiden(t)
	any_paint = false
	for e: Enemy in game.enemies:
		if e.paint_t > 0.0:
			e.paint_t -= dt
			any_paint = any_paint or e.paint_t > 0.0
		if e.melt_n > 0:
			e.melt_t -= dt
			if e.melt_t <= 0.0:
				e.melt_n = 0
		# Tracer Run: the runner's dash paints the foes it passes through
		if paint_tw != null and dashing and not e.dead and not e.is_phased() \
				and e.position.distance_to(p.position) <= n(paint_tw, 2, "paint_reach") + e.radius:
			if e.paint_t <= 0.0:
				game.fx.ring(e.body(), 2.0, 10.0, 0.25, Color("ff6a5a"), 1.5)
			e.paint_t = n(paint_tw, 2, "paint_time")
			any_paint = true
	if not trod.is_empty() and p.is_active():
		_trodden(trod)
	if dashing and not cutters.is_empty():
		for t2: Tower in cutters:
			_line_cut(t2)
	_update_walls(dt)


# ---- Spore Still
func _trodden(stills: Array[Tower]) -> void:
	var p: Player = game.player
	for g: Dictionary in game.ground:
		if g["kind"] != "spore" or not stills.has(g["tw"]):
			continue
		var pos: Vector2 = g["pos"]
		if pos.distance_to(p.position) > float(g["r"]) + p.radius:
			continue
		if float(g.get("trod_at", -99.0)) > game.run_time:
			continue
		var t: Tower = g["tw"]
		g["trod_at"] = game.run_time + n(t, 1, "trod_cd")
		g["t"] = float(g["life"])   # it grows back at once
		for e: Enemy in game.enemies:
			if not e.dead and not e.is_flying() and e.position.distance_to(pos) <= float(g["r"]) + e.radius:
				game.damage_enemy(e, n(t, 1, "trod_damage") * game.basic_damage_mult(t), false, e.position, "tower", t)
		game.fx.ring(pos, 3.0, float(g["r"]) + 4.0, 0.3, Color("b08ae8"), 2.0)
		game.fx.dust_ring(pos, float(g["r"]) * 0.7, 6, Color(0.72, 0.83, 0.45, 0.7))
		Sfx.play("brood_pop", 1.4, 0.1)


func _footprints(t: Tower) -> void:
	if float(t.p36.get("foot_until", -1.0)) <= game.run_time:
		return
	var p: Player = game.player
	var last: Vector2 = t.p36.get("foot_last", Vector2.INF)
	if not p.is_active() or (last != Vector2.INF and p.position.distance_to(last) < n(t, 2, "foot_gap")):
		return
	if game.lane_distance(p.position) > n(t, 2, "lane_reach"):
		return
	t.p36["foot_last"] = p.position
	var r: float = game.spore_radius(t) * n(t, 2, "foot_radius_mult")
	game.add_ground("spore", p.position, r, n(t, 2, "foot_life"), game.spore_dps(t) * n(t, 2, "foot_dps_mult"), t)
	var g: Dictionary = game.ground[game.ground.size() - 1]
	g["trail"] = true   # does not count against the still's cloud cap
	g["acid"] = t.lvl(0) >= 1
	g["slow"] = t.tv(1, 2, "slow") if t.lvl(1) >= 2 else 0.0
	game.fx.dust_ring(p.position, r * 0.7, 4, Color(0.69, 0.54, 0.91, 0.55))


## Fairy Ring: Full Bloom also grows 6 clouds along the busiest lane stretch in range.
func fairy_ring(t: Tower) -> void:
	if t.kind != "spore" or not has(t, 3):
		return
	var pts: Array = game._lane_points_in_range(t)
	if pts.is_empty():
		return
	var rr: float = n(t, 3, "ring_radius")
	var best: Array = pts[0]
	var bn: int = -1
	for c: Array in pts:
		var cnt: int = 0
		for e: Enemy in game.enemies:
			if not e.dead and not e.is_flying() and e.position.distance_to(c[0]) <= rr:
				cnt += 1
		if cnt > bn:
			bn = cnt
			best = c
	var k: int = int(n(t, 3, "ring_clouds"))
	var step: float = game.spore_radius(t) * 1.6
	for i in k:
		var dd: float = float(best[2]) + (i - (k - 1) * 0.5) * step
		var q: Vector2 = Game.lane_point(int(best[1]), clampf(dd, 4.0, game._lane_length(int(best[1])) - 4.0))[0]
		game.add_ground("spore", q, game.spore_radius(t), game.spore_life(t), game.spore_dps(t), t, true)
		var g: Dictionary = game.ground[game.ground.size() - 1]
		g["trail"] = true
		g["acid"] = t.lvl(0) >= 1
		game.fx.dust_ring(q, 8.0, 5, Color(0.69, 0.54, 0.91, 0.7))
	game.fx.text(best[0] + Vector2(0, -22), "FAIRY RING", Color("b08ae8"), 8, 1.0)


# ---- Kite Winch
func _line_cut(t: Tower) -> void:
	var p: Player = game.player
	var from: Vector2 = t.position + t.muzzle()
	for i in range(t.tethers.size() - 1, -1, -1):
		var e: Enemy = t.tethers[i]
		if not is_instance_valid(e) or e.dead:
			continue
		var cp: Vector2 = Geometry2D.get_closest_point_to_segment(p.position, from, e.body())
		if cp.distance_to(p.position) > n(t, 1, "cut_reach") + p.radius:
			continue
		if e.tether_by == t:
			e.tether_by = null
		t.tethers.remove_at(i)
		t.tether_left.remove_at(i)
		t.tether_uid.remove_at(i)
		game.damage_enemy(e, n(t, 1, "cut_damage") * game.basic_damage_mult(t), false, e.body(), "tower", t)
		if not e.dead:
			e.stun(n(t, 1, "cut_stun"))
		t.attack_timer = 0.0   # the winch throws a fresh line at once
		game.fx.spark(cp, Color("ffa64a"), 10, 70.0)
		game.fx.text(cp + Vector2(0, -12), "SNAP", Color("ffa64a"), 7, 0.6)
		Sfx.play("hit", 0.7, 0.05)


## Kite Swarm: the special sends kites that tether more foes (ground ones too) for a while.
func kite_swarm(t: Tower, power: float) -> void:
	if t.kind != "winch" or not has(t, 3):
		return
	var swarm: Array = t.p36.get("swarm", [])
	var taken: Array[Enemy] = []
	for s: Dictionary in swarm:
		taken.append(s["e"])
	var r: float = t.attack_range()
	for k in int(n(t, 3, "swarm_kites")):
		var pick: Enemy = null
		var bd: float = r
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or taken.has(e) or t.tethers.has(e):
				continue
			var dd: float = e.position.distance_to(t.position)
			if dd <= bd:
				bd = dd
				pick = e
		if pick == null:
			break
		taken.append(pick)
		swarm.append({"e": pick, "uid": pick.uid, "left": n(t, 3, "swarm_time") * power, "tick": 0.0})
		game.fx.beam(t.position + t.muzzle(), pick.body(), Color("ffa64a"), 1.2, 0.3)
	t.p36["swarm"] = swarm


func _update_swarm(t: Tower, dt: float) -> void:
	var swarm: Array = t.p36.get("swarm", [])
	if swarm.is_empty():
		return
	var dps: float = float(t.def["tether_dps"]) * game.basic_damage_mult(t)
	for i in range(swarm.size() - 1, -1, -1):
		var s: Dictionary = swarm[i]
		var e: Enemy = s["e"]
		s["left"] = float(s["left"]) - dt
		if float(s["left"]) <= 0.0 or not is_instance_valid(e) or e.dead or e.uid != int(s["uid"]):
			swarm.remove_at(i)
			continue
		e.slow_amt = maxf(e.slow_amt, n(t, 3, "swarm_slow"))
		e.slow_t = maxf(e.slow_t, 0.2)
		s["tick"] = float(s["tick"]) - dt
		if float(s["tick"]) <= 0.0:
			s["tick"] = 0.5
			game.damage_enemy(e, dps * 0.5, false, e.body(), "tower", t, Game.DMG_QUIET)


# ---- Ballista
## Tracer Run: a painted foe in range, nearest first (every Ballista shoots them first).
func painted_target(t: Tower, r: float) -> Enemy:
	if not any_paint:
		return null
	var best: Enemy = null
	var bd: float = r
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or e.paint_t <= 0.0:
			continue
		var dd: float = e.position.distance_to(t.position)
		if dd <= bd:
			bd = dd
			best = e
	return best


## Crossfire: the special makes every other Ballista fire a small volley at painted foes (or its own target).
func crossfire(t: Tower, power: float) -> void:
	if t.kind != "ballista" or not has(t, 3):
		return
	var shots: int = int(n(t, 3, "cross_bolts"))
	for o: Tower in game.towers:
		if o == t or o.kind != "ballista" or o.flooded:
			continue
		var r: float = o.attack_range() * 1.3
		var e: Enemy = painted_target(o, r)
		if e == null:
			e = game.track_target(o)
		if e == null:
			continue
		var dir: Vector2 = (e.position + e.vel * 0.15 - o.position).normalized()
		o.aim = dir
		o.snap_aim()
		var hits: Array[int] = []
		for i in shots:
			var b: Bolt = game.new_bolt()
			b.setup(game, o, o.position + dir * 8.0, dir.rotated((i - (shots - 1) * 0.5) * 0.07), float(o.def["volley_speed"]), n(t, 3, "cross_damage") * power, true, r + 40.0, hits)
			b.vis = o.position + o.muzzle() - b.position
		o.fired()
		game.fx.lightning([t.position + t.muzzle(), o.position + o.muzzle()] as Array[Vector2], Color("ff6a5a"), 0.2)


# ---- Bell
## Iron Clapper / Death Knell: every pulse hits each foe in the ring.
func bell_pulse(t: Tower, e: Enemy) -> void:
	if t.kind != "bell" or not has(t, 1) or e.dead:
		return
	var flags: int = Game.DMG_PIERCE_ARMOR | Game.DMG_QUIET
	game.damage_enemy(e, n(t, 1, "pulse_damage") * game.basic_damage_mult(t), false, e.position, "tower", t, flags)
	if e.dead or not has(t, 2):
		return
	if e.is_boss() or e.elite:
		var pct: float = n(t, 2, "boss_pct") if e.is_boss() else n(t, 2, "elite_pct")
		game.damage_enemy(e, e.max_hp * pct, false, e.position, "tower", t, Game.DMG_PIERCE_ARMOR)
	elif e.hp <= e.max_hp * n(t, 2, "execute"):
		game.damage_enemy(e, e.hp + 1.0, false, e.position, "tower", t, Game.DMG_PIERCE_ARMOR | Game.DMG_QUIET)
		game.fx.text(e.position + Vector2(0, -16), "KNELL", Color("8a6ad8").lightened(0.3), 6, 0.6)


## Requiem: after the special's marks, it strikes every foe in the ring (the fresh marks count).
func requiem(t: Tower, power: float, radius: float) -> void:
	if t.kind != "bell" or not has(t, 3):
		return
	var hit: Array[Enemy] = []
	for e: Enemy in game.enemies:
		if not e.dead and not e.is_phased() and e.position.distance_to(t.position) <= radius:
			hit.append(e)
	for e2: Enemy in hit:
		game.damage_enemy(e2, n(t, 3, "requiem_damage") * power, true, e2.position, "tower", t)
	game.fx.ring(t.position, 8.0, radius, 0.5, Color("8a6ad8"), 3.0)
	game.fx.text(t.position + Vector2(0, -30), "REQUIEM", Color("b89af0"), 8, 1.0)


# ---- Mortar
## Bunker Buster: before the bombardment, one heavy shell on the toughest foe on the field.
func bunker_buster(t: Tower, power: float) -> void:
	if t.kind != "mortar" or not has(t, 3):
		return
	var e: Enemy = _toughest(t.position, 9999.0, not game.mortar_flyers(t))
	if e == null:
		return
	var at: Vector2 = e.position
	game.fx.ring(at, 26.0, 6.0, 0.25, Color("ff5a3a"), 2.0)
	game.later(0.25, func() -> void:
		if not is_instance_valid(e) or e.dead or game.state != Game.State.WAVE:
			return
		var dmg: float = n(t, 3, "buster_damage") * power * (n(t, 3, "elite_mult") if (e.elite or e.is_boss()) else 1.0)
		game.damage_enemy(e, dmg, true, e.position, "tower", t if is_instance_valid(t) else null)
		if not e.dead:
			e.stun(n(t, 3, "stun"))   # the Breaker shrugs stuns off (Enemy.stun)
		game.fx.flash(e.position, 22.0, 0.15, Color("ffd8a0"))
		game.fx.ring(e.position, 4.0, 30.0, 0.35, Color("ff7a3a"), 3.0)
		game.fx.text(e.position + Vector2(0, -24), "BUNKER BUSTER", Color("ff9a5a"), 8, 1.0)
		game.add_shake(game.juice("shake_special") * 0.6)
		Sfx.play("boom", 0.7))


# ---- Coil
## Thunderhead: before the chain, a strike on the toughest foe in reach for a share of its max HP.
func thunderhead(t: Tower, power: float) -> void:
	if t.kind != "coil" or not has(t, 3):
		return
	var e: Enemy = _toughest(t.position, n(t, 3, "strike_range"), false)
	if e == null:
		return
	var pct: float = n(t, 3, "boss_pct") if e.is_boss() else n(t, 3, "strike_pct")
	game.fx.lightning([t.position + t.muzzle() + Vector2(0, -30), t.position + t.muzzle(), e.body()] as Array[Vector2], Color("b48aff"), 0.3)
	game.damage_enemy(e, e.max_hp * pct * power, false, e.body(), "tower", t, Game.DMG_PIERCE_ARMOR | Game.DMG_FROM_SPECIAL)
	game.fx.text(e.position + Vector2(0, -24), "THUNDERHEAD", Color("d4b8ff"), 8, 1.0)


# ---- C.D.S.
## Lockdown: the first trap an elite (or the boss) steps on holds it.
func trap_hit(t: Tower, e: Enemy) -> void:
	if t.kind != "cds" or not has(t, 2) or e.dead or e.locked_once or not (e.elite or e.is_boss()):
		return
	e.locked_once = true
	e.hold(n(t, 2, "boss_lock") if e.is_boss() else n(t, 2, "lock_time"), game._cds_hold_mult(t))
	game.fx.text(e.position + Vector2(0, -20), "LOCKDOWN", Color("c8d0e8"), 7, 0.8)


## Iron Maiden: the special stands one on the lane (nearest the core in range); the first elite or boss
## to reach it takes a big hit. One per C.D.S. at a time.
func iron_maiden(t: Tower) -> void:
	if t.kind != "cds" or not has(t, 3):
		return
	var pts: Array = game._lane_points_in_range(t)
	if pts.is_empty():
		return
	var best: Array = pts[0]
	for c: Array in pts:
		if (c[0] as Vector2).distance_to(Balance.CORE_POS) < (best[0] as Vector2).distance_to(Balance.CORE_POS):
			best = c
	t.p36["maiden"] = {"pos": best[0], "pop": 0.3}
	game.fx.dust(best[0], 6, 6.0)
	game.fx.text(best[0] + Vector2(0, -22), "IRON MAIDEN", Color("c8d0e8"), 7, 1.0)


func _update_maiden(t: Tower) -> void:
	var m: Dictionary = t.p36.get("maiden", {})
	if m.is_empty():
		return
	var pos: Vector2 = m["pos"]
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or e.is_flying() or not (e.elite or e.is_boss()):
			continue
		if e.position.distance_to(pos) > n(t, 3, "maiden_radius") + e.radius:
			continue
		t.p36.erase("maiden")
		var dmg: float = n(t, 3, "maiden_damage") * game.basic_damage_mult(t) + e.max_hp * n(t, 3, "maiden_pct")
		game.damage_enemy(e, dmg, false, e.position, "tower", t, Game.DMG_PIERCE_ARMOR | Game.DMG_FROM_SPECIAL)
		if not e.dead:
			e.hold(0.8 if not e.is_boss() else 0.3, 1.0)
		game.fx.flash(pos, 18.0, 0.15, Color("e8e0f0"))
		game.fx.ring(pos, 4.0, 26.0, 0.35, Color("9aa4c0"), 3.0)
		game.fx.text(pos + Vector2(0, -26), "IRON MAIDEN", Color("e8e0f0"), 9, 1.2)
		game.add_shake(game.juice("shake_special") * 0.5)
		Sfx.play("slam", 1.1)
		return


# ---- Prism Relay
## Linked Lenses: Prisms close together share the highest charge.
func link_charge(t: Tower) -> void:
	if t.kind != "prism" or not has(t, 1):
		return
	var r: float = n(t, 1, "link_range")
	var top: float = t.beam_ramp
	for o: Tower in game.towers:
		if o != t and o.kind == "prism" and o.position.distance_to(t.position) <= r:
			top = maxf(top, o.beam_ramp)
	t.beam_ramp = minf(game.prism_ramp_max(t), top)


## Light Wall: the special also lays a wall across the lane in front of the leading foe.
func light_wall(t: Tower, power: float) -> void:
	if t.kind != "prism" or not has(t, 3):
		return
	var lead: Enemy = null
	for e: Enemy in game.enemies:
		if e.dead or not e.on_lane() or e.position.distance_to(t.position) > t.attack_range() * 1.5:
			continue
		if lead == null or e.progress > lead.progress:
			lead = e
	var li: int = 0
	var dist: float = 0.0
	if lead != null:
		li = lead.lane
		dist = lead.progress + 24.0
	else:
		var pts: Array = game._lane_points_in_range(t)
		if pts.is_empty():
			return
		li = int(pts[0][1])
		dist = float(pts[0][2])
	dist = clampf(dist, 8.0, game._lane_length(li) - 8.0)
	var q: Vector2 = Game.lane_point(li, dist)[0]
	var nrm: Vector2 = game._lane_dir(li, dist).orthogonal()
	var half: float = n(t, 3, "wall_half")
	walls.append({"a": q + nrm * half, "b": q - nrm * half, "t": n(t, 3, "wall_time"), "life": n(t, 3, "wall_time"),
		"dps": n(t, 3, "wall_dps") * power, "slow": n(t, 3, "wall_slow"), "tw": t, "tick": 0.0})
	game.fx.beam(t.position + t.muzzle(), q, Color("ffd860"), 1.5, 0.3)


func _update_walls(dt: float) -> void:
	for i in range(walls.size() - 1, -1, -1):
		var w: Dictionary = walls[i]
		w["t"] = float(w["t"]) - dt
		var tw: Tower = w["tw"] if is_instance_valid(w["tw"]) else null
		if float(w["t"]) <= 0.0 or tw == null:
			walls.remove_at(i)
			continue
		w["tick"] = float(w["tick"]) - dt
		var tick: bool = float(w["tick"]) <= 0.0
		if tick:
			w["tick"] = 0.25
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		for e: Enemy in game.enemies:
			if e.dead or e.is_flying() or e.is_phased():
				continue
			if Geometry2D.get_closest_point_to_segment(e.position, a, b).distance_to(e.position) > 6.0 + e.radius:
				continue
			e.slow_amt = maxf(e.slow_amt, float(w["slow"]))
			e.slow_t = maxf(e.slow_t, 0.2)
			if tick:
				game.damage_enemy(e, float(w["dps"]) * 0.25, false, e.position, "tower", tw, Game.DMG_QUIET | Game.DMG_FROM_SPECIAL)


# ================================================================ drawing (arena layer, under units)
func draw(c: CanvasItem, anim: float) -> void:
	for w: Dictionary in walls:
		var k: float = clampf(float(w["t"]) / 0.6, 0.0, 1.0)
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		c.draw_line(a, b, Color(1.0, 0.85, 0.35, 0.25 * k), 9.0)
		c.draw_line(a, b, Color(1.0, 0.92, 0.6, 0.75 * k), 2.5)
		c.draw_line(a, b, Color(1, 1, 1, (0.6 + 0.3 * sin(anim * 9.0)) * k), 1.0)
	for e: Enemy in game.enemies:
		if e.dead:
			continue
		if e.paint_t > 0.0:
			var al: float = clampf(e.paint_t / 0.8, 0.0, 1.0)
			c.draw_arc(e.position + Vector2(0, 2), e.radius + 3.0, 0.0, TAU, 18, Color(1.0, 0.42, 0.35, 0.8 * al), 1.5)
		if e.melt_n > 0:
			c.draw_arc(e.position + Vector2(0, 2), e.radius + 1.5, -PI * 0.5, -PI * 0.5 + TAU * e.melt_n / 10.0, 14, Color(0.83, 0.72, 1.0, 0.8), 1.0)
	for t: Tower in game.towers:
		if t.p36.is_empty():
			continue
		var m: Dictionary = t.p36.get("maiden", {})
		if not m.is_empty():
			var pos: Vector2 = m["pos"]
			c.draw_rect(Rect2(pos + Vector2(-4, -12), Vector2(8, 13)), Color("4a4f62"))
			c.draw_rect(Rect2(pos + Vector2(-4, -12), Vector2(8, 13)), Color("2a2d3a"), false, 1.0)
			c.draw_circle(pos + Vector2(0, -13), 3.5, Color("4a4f62"))
			for y in [-9, -5, -1]:
				c.draw_rect(Rect2(pos + Vector2(-3, y), Vector2(1, 1)), Color("c8ccd6"))
				c.draw_rect(Rect2(pos + Vector2(2, y), Vector2(1, 1)), Color("c8ccd6"))
		var swarm: Array = t.p36.get("swarm", [])
		var from: Vector2 = t.position + t.muzzle() - Vector2(0, 4)
		for s: Dictionary in swarm:
			var e2: Enemy = s["e"]
			if not is_instance_valid(e2) or e2.dead:
				continue
			var to: Vector2 = e2.body()
			var mid: Vector2 = from.lerp(to, 0.5) + Vector2(0, -14.0 + sin(anim * 4.0 + float(s["uid"])) * 3.0)
			c.draw_polyline(PackedVector2Array([from, mid, to]), Color("cfaf7b"), 1.0)
			c.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -4), mid + Vector2(3, 0), mid + Vector2(0, 4), mid + Vector2(-3, 0)]), Color("e0a040"))
