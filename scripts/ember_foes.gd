class_name EmberFoes
extends Node2D
## 0.42 (jan 2026-12-15): Last Stand rules for the 15 Emberbrook foes (ChatGPT's models; rules doc
## https://claude.ai/artifact/3miPeewN87n3geDcBw1JoX, jan: "make up new rules for the foes fitting Last Stand").
## Every foe with `ls_rule` in enemies.tres runs through here: update (movement tricks), on_hit (what a hit does),
## on_death, plus the tower side (Tea Sentinel steam, Pastepot glue, Abbess seals). State per foe lives in Enemy.ls
## (reset in Enemy.setup). Numbers are in each foe's enemies.tres entry. Last Stand only.

var stand: Stand
var game: Game
var clouds: Array[Dictionary] = []     # Tea Sentinel steam: {pos, t, r}
var glue: Dictionary = {}              # Tower -> passes the lens centre still needs
var seals: Dictionary = {}             # Tower -> true (no special until the Abbess's charm breaks)
var lines: Array[Dictionary] = []      # Hollow Stag tells: {a, b, t}
var rings: Array[Dictionary] = []      # Bell Below shock rings (looks): {pos, t, r}


func _init(s: Stand) -> void:
	stand = s
	z_index = 4


func reset() -> void:
	clouds.clear()
	glue.clear()
	seals.clear()
	lines.clear()
	rings.clear()


static func rule(e: Enemy) -> String:
	return String(e.def.get("ls_rule", ""))


static func f(e: Enemy, key: String, fallback: float) -> float:
	return float(e.def.get(key, fallback))


func _chapter_k() -> float:
	return 1.0 + 0.35 * game.stand.chapter_k()


# ================================================================ per frame (true = the foe's move is handled)
func update(e: Enemy, dt: float, speed: float) -> bool:
	var s: Dictionary = e.ls
	match rule(e):
		"hare":
			return _hare(e, dt, s)
		"stag":
			return _stag(e, dt, speed, s)
		"sentinel":
			s["cd"] = maxf(0.0, float(s.get("cd", 0.0)) - dt)
		"raincaller":
			return _raincaller(e, dt, s)
		"monk":
			_monk(e)
		"pastepot":
			_pastepot(e, dt, s)
		"needle":
			return _needle(e, dt, speed, s)
		"shrine":
			return _shrine(e, dt, s)
		"bell":
			_bell(e, dt, s)
		"abbess":
			_abbess(e, dt, s)
	return false


func tick(dt: float) -> void:
	for i in range(clouds.size() - 1, -1, -1):
		clouds[i]["t"] = float(clouds[i]["t"]) - dt
		if float(clouds[i]["t"]) <= 0.0:
			clouds.remove_at(i)
	for i2 in range(lines.size() - 1, -1, -1):
		lines[i2]["t"] = float(lines[i2]["t"]) - dt
		if float(lines[i2]["t"]) <= 0.0:
			lines.remove_at(i2)
	for i3 in range(rings.size() - 1, -1, -1):
		rings[i3]["t"] = float(rings[i3]["t"]) - dt
		if float(rings[i3]["t"]) <= 0.0:
			rings.remove_at(i3)
	for t: Variant in seals.keys():
		if not is_instance_valid(t) or not game.towers.has(t):
			seals.erase(t)
	for t2: Variant in glue.keys():
		if not is_instance_valid(t2) or not game.towers.has(t2):
			glue.erase(t2)
	queue_redraw()


# Bell Hare: short, short, long hop. In the air on the long one: lens ticks miss and it clears one wall.
func _hare(e: Enemy, dt: float, s: Dictionary) -> bool:
	var cyc: float = f(e, "hop_cycle", 1.8)
	s["ph"] = fmod(float(s.get("ph", randf() * cyc)) + dt, cyc)
	var air_from: float = cyc - f(e, "air_time", 0.5)
	var air: bool = float(s["ph"]) >= air_from
	s["air"] = air
	if air and float(s["ph"]) - dt < air_from:
		Sfx.play("hop", 1.3, 0.1)
	return false


## A hare in the air jumps a wall it meets (Stand.path_advance asks).
func hop_wall(e: Enemy, toward: Vector2) -> bool:
	if rule(e) != "hare" or not bool(e.ls.get("air", false)) or bool(e.ls.get("jumped", false)) or stand.path == null:
		return false
	var d: Vector2 = (toward - e.position).normalized()
	for k in [22.0, 28.0, 34.0]:
		var p: Vector2 = e.position + d * k
		var i: int = stand.path.idx(p)
		if i >= 0 and stand.path.ground[i] == 1 and stand.path.wall[i] < 0:
			e.position = p
			e.ls["jumped"] = true
			game.fx.dust(p + Vector2(0, 4), 5, 5.0)
			game.enemy_relocated()
			return true
	return false


# Hollow Stag: marks the nearest tower with a line, then charges it for a heavy hit. A wall in the way stuns it.
func _stag(e: Enemy, dt: float, speed: float, s: Dictionary) -> bool:
	var st: int = int(s.get("st", 0))
	if st == 0:
		s["cd"] = float(s.get("cd", f(e, "charge_first", 3.0))) - dt
		if float(s["cd"]) > 0.0 or e.at_core:
			return false
		var best: Tower = null
		var bd: float = f(e, "charge_range", 150.0)
		for t: Tower in game.towers:
			if t.turret or t.wrecked:
				continue
			var d: float = t.position.distance_to(e.position)
			if d < bd and d > 30.0:
				bd = d
				best = t
		if best == null:
			s["cd"] = 0.5
			return false
		s["st"] = 1
		s["t"] = f(e, "charge_windup", 0.8)
		s["target"] = best
		lines.append({"a": e.position, "b": best.position, "t": f(e, "charge_windup", 0.8)})
		Sfx.play("boss_roar", 1.6, 0.05)
		return true
	var tgt: Variant = s.get("target")
	if not is_instance_valid(tgt) or not game.towers.has(tgt as Tower):
		s["st"] = 0
		s["cd"] = 1.0
		return false
	var tw: Tower = tgt
	e.vel = (tw.position - e.position).normalized() * 1.5
	if st == 1:
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:
			s["st"] = 2
		return true
	# charging
	var to: Vector2 = tw.position - e.position
	var stepv: float = speed * f(e, "charge_mult", 4.0) * dt
	var reach: float = Balance.TOWER_RADIUS + e.radius + 1.0
	if to.length() - reach <= stepv:
		e.position = tw.position - to.normalized() * reach
		stand.damage_tower(tw, f(e, "charge_hit", 45.0) * _chapter_k(), e)
		game.fx.ring(tw.position, 4.0, 26.0, 0.3, Color("e6d27a"), 2.0)
		Sfx.play("bash", 1.0)
		e.attack_anim = 0.5
		s["st"] = 0
		s["cd"] = f(e, "charge_cd", 7.0)
		e.siege = tw
		return true
	var np: Vector2 = e.position + to.normalized() * stepv
	if stand.path != null:
		var i: int = stand.path.idx(np)
		if i >= 0 and stand.path.wall[i] >= 0:
			# antlers into a wall: dazed, and easier to hurt while it shakes it off
			var key: int = stand.path.wall[i]
			if key < stand.path.wall_keys.size():
				stand.walls.damage(stand.path.wall_keys[key], f(e, "charge_hit", 45.0) * _chapter_k() * 0.5)
			e.stun(f(e, "daze_time", 2.0))
			s["daze"] = f(e, "daze_time", 2.0)
			s["st"] = 0
			s["cd"] = f(e, "charge_cd", 7.0)
			game.fx.text(e.position + Vector2(0, -22), "DAZED", Color("ffe14a"), 8, 0.9)
			Sfx.play("bash", 0.8)
			return true
		if i >= 0 and stand.path.ground[i] == 0:
			s["st"] = 0   # never charges into the river
			s["cd"] = 2.0
			return false
	e.vel = to.normalized() * speed * f(e, "charge_mult", 4.0)
	e.position = np
	game.enemy_relocated()
	return true


# Rain Caller: stops now and then and opens its parasol: allies close by take half from the lens.
func _raincaller(e: Enemy, dt: float, s: Dictionary) -> bool:
	s["t"] = float(s.get("t", f(e, "walk_time", 4.0))) - dt
	var planted: bool = bool(s.get("planted", false))
	if float(s["t"]) <= 0.0 and not e.at_core:
		planted = not planted
		s["planted"] = planted
		s["t"] = f(e, "plant_time", 3.0) if planted else f(e, "walk_time", 4.0)
	if planted and not e.at_core:
		e.vel = Vector2.ZERO
		return true
	s["planted"] = false
	return false


func _parasol_mult(e: Enemy) -> float:
	for o: Enemy in game.enemies:
		if o.dead or rule(o) != "raincaller" or not bool(o.ls.get("planted", false)):
			continue
		if o.position.distance_to(e.position) <= f(o, "aura", 40.0):
			return f(o, "lens_mult", 0.5)
	return 1.0


# Gourd Monk: once a life, when 3+ allies near it are slowed, stunned or held, it cleanses them.
func _monk(e: Enemy) -> void:
	if bool(e.ls.get("used", false)):
		return
	var r: float = f(e, "cleanse_radius", 50.0)
	var hit: Array[Enemy] = []
	for o: Enemy in game.enemies:
		if o.dead or o == e or o.position.distance_to(e.position) > r:
			continue
		if o.slow_t > 0.0 or o.stun_t > 0.0 or o.held_t > 0.0:
			hit.append(o)
	if hit.size() < int(f(e, "cleanse_need", 3.0)):
		return
	e.ls["used"] = true
	for o2: Enemy in hit:
		o2.slow_t = 0.0
		o2.slow_amt = 0.0
		o2.stun_t = 0.0
		o2.held_t = 0.0
	game.fx.ring(e.position, 6.0, r, 0.5, Color("8ff0c8"), 2.0)
	game.fx.text(e.position + Vector2(0, -22), "CLEANSE", Color("8ff0c8"), 8, 0.9)
	Sfx.play("heal", 1.2)


# Pastepot: glues the nearest READY zone; the lens centre then needs two passes to fire it.
func _pastepot(e: Enemy, dt: float, s: Dictionary) -> void:
	s["cd"] = float(s.get("cd", f(e, "glue_first", 2.0))) - dt
	if float(s["cd"]) > 0.0:
		return
	s["cd"] = f(e, "glue_cd", 6.0)
	var best: Tower = null
	var bd: float = f(e, "glue_reach", 90.0)
	for t: Tower in game.towers:
		if t.turret or t.wrecked or not t.is_ready() or glue.has(t):
			continue
		var d: float = t.position.distance_to(e.position)
		if d < bd:
			bd = d
			best = t
	if best == null:
		return
	glue[best] = 1
	game.fx.text(best.position + Vector2(0, -30), "GLUED", Color("b98cff"), 8, 0.9)
	game.fx.spark(best.position, Color("b98cff"), 8, 60.0)
	Sfx.play("lantern_plant", 0.8)


# Needlewing: hovers a second over a tower pecking it, then zips on (the lens can't touch it while it zips).
func _needle(e: Enemy, dt: float, speed: float, s: Dictionary) -> bool:
	var st: int = int(s.get("st", 0))
	s["cd"] = maxf(0.0, float(s.get("cd", 0.0)) - dt)
	if st == 0:
		if float(s["cd"]) > 0.0 or e.at_core:
			return false
		for t: Tower in game.towers:
			if not t.turret and not t.wrecked and t.position.distance_to(e.position) <= f(e, "peck_range", 34.0):
				s["st"] = 1
				s["t"] = f(e, "peck_time", 1.0)
				s["target"] = t
				return true
		return false
	if st == 1:
		var tgt: Variant = s.get("target")
		s["t"] = float(s["t"]) - dt
		if is_instance_valid(tgt) and game.towers.has(tgt as Tower):
			var tw: Tower = tgt
			var spot: Vector2 = tw.position + Vector2(0, -14)
			e._move_to(spot, speed, dt)
			e.vel = (tw.position - e.position).normalized() * 1.5
			if e.position.distance_to(spot) < 4.0:
				if e.attack_anim <= 0.0:
					e.attack_anim = 0.5
				stand.damage_tower(tw, f(e, "peck_dps", 10.0) * _chapter_k() * dt, e)
		if float(s["t"]) <= 0.0 or not is_instance_valid(tgt):
			s["st"] = 2
			s["t"] = f(e, "zip_time", 1.2)
			Sfx.play("swoop", 1.4, 0.1)
		return true
	# zipping: back to its lane fast, then on
	s["t"] = float(s["t"]) - dt
	if float(s["t"]) <= 0.0:
		s["st"] = 0
		s["cd"] = f(e, "peck_cd", 3.0)
		return false
	e._fly_lane(dt, speed * f(e, "zip_mult", 2.2))
	return true


# Walking Shrine: plants itself halfway in, then calls a Pilgrim every few seconds. Takes more while planted.
func _shrine(e: Enemy, dt: float, s: Dictionary) -> bool:
	if not bool(s.get("planted", false)):
		if stand.path == null:
			return false
		if not s.has("start"):
			s["start"] = stand.path.dist_at(e.position)
		var d: float = stand.path.dist_at(e.position)
		if float(s["start"]) < StandPath.INF_D * 0.5 and d <= float(s["start"]) * f(e, "plant_at", 0.5):
			s["planted"] = true
			s["t"] = 0.6
			game.fx.ring(e.position, 4.0, 30.0, 0.5, Color("ffd66a"), 2.0)
			game.fx.text(e.position + Vector2(0, -34), "THE SHRINE TAKES ROOT", Color("ffd66a"), 8, 1.2)
			Sfx.play("thump", 0.6)
		return false
	e.vel = Vector2.ZERO
	s["t"] = float(s["t"]) - dt
	if float(s["t"]) <= 0.0:
		s["t"] = f(e, "call_every", 4.0)
		var p: Enemy = game._spawn(String(e.def.get("call_type", "pilgrim")), e.lane)
		if p != null:
			p.position = e.position + Vector2(randf_range(-10, 10), 8)
			game.enemy_relocated()
			e.attack_anim = 0.5
			Sfx.play("lantern_fire", 1.3, 0.1)
	return true


# The Bell Below (chapter 2): a shock ring silences towers; a crack round its rim takes double from the lens.
func _bell(e: Enemy, dt: float, s: Dictionary) -> void:
	s["crack"] = fmod(float(s.get("crack", 0.0)) + dt * f(e, "crack_speed", 0.9), TAU)
	s["ring"] = float(s.get("ring", f(e, "ring_first", 4.0))) - dt
	if s.has("echo"):
		s["echo"] = float(s["echo"]) - dt
		if float(s["echo"]) <= 0.0:
			s.erase("echo")
			_shock(e)
	if float(s["ring"]) <= 0.0:
		s["ring"] = f(e, "ring_every", 8.0)
		_shock(e)
		e.attack_anim = 0.5
		if e.hp <= e.max_hp * 0.5:
			s["echo"] = f(e, "echo_after", 1.5)


func _shock(e: Enemy) -> void:
	var r: float = f(e, "ring_radius", 110.0)
	rings.append({"pos": e.position, "t": 0.6, "r": r})
	Sfx.play("special_bell", 0.6)
	game.add_shake(3.0)
	for t: Tower in game.towers:
		if not t.turret and t.position.distance_to(e.position) <= r:
			t.jam_t = maxf(t.jam_t, f(e, "silence", 2.0))


func _crack_hit(e: Enemy) -> bool:
	var a: float = (stand.cur - e.position).angle()
	return absf(angle_difference(a, float(e.ls.get("crack", 0.0)))) <= f(e, "crack_arc", 0.7)


# Abbess of the Veil (chapter 3): seals towers (no specials) every few seconds; the lens centre on her drifting
# charm breaks every seal.
func _abbess(e: Enemy, dt: float, s: Dictionary) -> void:
	var low: bool = e.hp <= e.max_hp * 0.5
	s["ang"] = fmod(float(s.get("ang", 0.0)) + dt * f(e, "charm_speed", 1.2) * (2.0 if low else 1.0), TAU)
	var charm: Vector2 = charm_pos(e)
	if not seals.is_empty() and stand.cur.distance_to(charm) <= f(e, "charm_hit", 10.0):
		seals.clear()
		game.fx.ring(charm, 2.0, 40.0, 0.5, Color("8fe4ff"), 2.0)
		game.fx.text(charm + Vector2(0, -12), "SEALS BROKEN", Color("8fe4ff"), 8, 1.0)
		Sfx.play("reveal_rare", 1.2)
	s["seal"] = float(s.get("seal", f(e, "seal_first", 5.0))) - dt
	if float(s["seal"]) > 0.0:
		return
	s["seal"] = f(e, "seal_every", 10.0)
	var free: Array[Tower] = []
	for t: Tower in game.towers:
		if not t.turret and not t.wrecked and not seals.has(t):
			free.append(t)
	free.sort_custom(func(a: Tower, b: Tower) -> bool: return a.position.distance_to(e.position) < b.position.distance_to(e.position))
	var n: int = int(f(e, "seals_low", 3.0) if low else f(e, "seals", 2.0))
	for i in mini(n, free.size()):
		seals[free[i]] = true
		game.fx.ring(free[i].position, 2.0, 22.0, 0.4, Color("c06cff"), 2.0)
	if n > 0 and not free.is_empty():
		e.attack_anim = 0.5
		Sfx.play("glimmer", 0.6)


func charm_pos(e: Enemy) -> Vector2:
	var a: float = float(e.ls.get("ang", 0.0))
	return e.position + Vector2(cos(a), sin(a) * 0.55) * f(e, "charm_orbit", 46.0) + Vector2(0, -20)


# ================================================================ hits
## Rules that change a hit. Returns the damage left (0 = the hit is eaten).
func on_hit(e: Enemy, dmg: float, special: bool, source: String, tw: Tower, flags: int) -> float:
	var s: Dictionary = e.ls
	var lens: bool = source == "cursor"
	match rule(e):
		"hare":
			if lens and bool(s.get("air", false)):
				return 0.0
		"needle":
			if lens and int(s.get("st", 0)) == 2:
				return 0.0
		"sentinel":
			if lens and float(s.get("cd", 0.0)) <= 0.0:
				s["steam"] = int(s.get("steam", 0)) + 1
				if int(s["steam"]) >= int(f(e, "steam_ticks", 3.0)):
					s["steam"] = 0
					s["cd"] = f(e, "steam_cd", 8.0)
					clouds.append({"pos": e.position, "t": f(e, "cloud_time", 3.0), "r": f(e, "cloud_radius", 48.0)})
					game.fx.text(e.position + Vector2(0, -26), "STEAM", Color("e8e8f0"), 8, 0.9)
					Sfx.play("pulse", 0.7)
				return 0.0
		"ox":
			var big: bool = special or (flags & Game.DMG_FROM_SPECIAL) != 0 or dmg >= f(e, "big_hit", 60.0)
			if big and int(s.get("pans", int(f(e, "panniers", 2.0)))) > 0:
				s["pans"] = int(s.get("pans", int(f(e, "panniers", 2.0)))) - 1
				game.fx.text(e.position + Vector2(0, -26), "PANNIER", Color("ffd66a"), 8, 0.9)
				game.fx.spark(e.body(), Color("ffd66a"), 10, 80.0)
				Sfx.play("bash", 1.4)
				if int(s["pans"]) <= 0:
					s["open"] = true
					game.fx.text(e.position + Vector2(0, -36), "ENRAGED", Color("ff7a5a"), 8, 1.0)
				return 0.0
		"carp":
			if source == "tower" and tw != null and is_instance_valid(tw):
				var ate: Dictionary = s.get("ate", {})
				s["ate"] = ate
				var last: float = float(ate.get(tw.get_instance_id(), -99.0))
				if game.run_time - last >= f(e, "eat_every", 2.0):
					ate[tw.get_instance_id()] = game.run_time
					game.fx.text(e.position + Vector2(0, -20), "GULP", Color("ffb08a"), 7, 0.6)
					return 0.0
		"mirror":
			if lens:
				s["ticks"] = int(s.get("ticks", 0)) + 1
				if int(s["ticks"]) % int(f(e, "bounce_every", 4.0)) == 0:
					var best: Tower = null
					var bd: float = INF
					for t: Tower in game.towers:
						if t.turret or t.wrecked:
							continue
						var d: float = t.position.distance_to(e.position)
						if d < bd:
							bd = d
							best = t
					if best != null:
						stand.damage_tower(best, dmg * f(e, "bounce_mult", 3.0), e)
						var pts: Array[Vector2] = [e.body(), best.position + Vector2(0, -10)]
						game.fx.lightning(pts, Color("8ff0e0"), 0.15)
					return 0.0
		"shrine":
			if bool(s.get("planted", false)):
				dmg *= f(e, "planted_mult", 1.5)
		"bell":
			if lens and _crack_hit(e):
				dmg *= f(e, "crack_mult", 2.0)
				if game.rng.randf() < 0.3:
					game.fx.spark(e.body(), Color("8ff0c8"), 4, 60.0)
	if lens:
		dmg *= _parasol_mult(e)
	if float(s.get("daze", 0.0)) > 0.0 and e.stun_t > 0.0:
		dmg *= f(e, "daze_mult", 1.5)
	return dmg


# ================================================================ deaths
func on_death(e: Enemy) -> void:
	match rule(e):
		"burrling":
			# the last of a trio speeds up and drops its bark
			var near: Array[Enemy] = []
			for o: Enemy in game.enemies:
				if not o.dead and o != e and rule(o) == "burrling" and o.position.distance_to(e.position) <= f(e, "trio_reach", 44.0):
					near.append(o)
			if near.size() == 1 and not bool(near[0].ls.get("open", false)):
				near[0].ls["open"] = true
				game.fx.text(near[0].position + Vector2(0, -18), "ALONE!", Color("ff9a5a"), 7, 0.8)
		"pilgrim":
			if e.position.distance_to(Balance.CORE_POS) > f(e, "plaza", 100.0):
				game.earn(int(f(e, "bonus", 1.0)), e.position)


# ================================================================ towers
## Tea Sentinel steam: towers inside a cloud attack this much slower (attack interval multiplier).
func rate_mult(t: Tower) -> float:
	for c: Dictionary in clouds:
		if t.position.distance_to(c["pos"] as Vector2) <= float(c["r"]):
			return 1.0 / 0.6
	return 1.0


## True when the lens centre's pass must not fire this READY zone (a glued pass, or an Abbess seal).
func zone_block(t: Tower) -> bool:
	if seals.has(t):
		t.denied_flash = 0.4
		Sfx.play("denied", 0.8, 0.2)
		return true
	if glue.has(t):
		glue[t] = int(glue[t]) - 1
		if int(glue[t]) <= 0:
			glue.erase(t)
		t.denied_flash = 0.3
		game.fx.text(t.position + Vector2(0, -30), "UNSTUCK", Color("b98cff"), 7, 0.7)
		Sfx.play("lantern_plant", 1.2)
		return true
	return false


# ================================================================ drawing
func _draw() -> void:
	if not stand.on() or game.state != Game.State.WAVE:
		return
	for c: Dictionary in clouds:
		var k: float = clampf(float(c["t"]), 0.0, 1.0)
		draw_circle(c["pos"], float(c["r"]), Color(0.9, 0.9, 0.95, 0.16 * k))
		draw_arc(c["pos"], float(c["r"]), 0, TAU, 40, Color(0.95, 0.95, 1.0, 0.35 * k), 1.0)
	for l: Dictionary in lines:
		draw_line(l["a"], l["b"], Color(1.0, 0.35, 0.25, 0.7), 1.5)
	for r: Dictionary in rings:
		var u: float = 1.0 - float(r["t"]) / 0.6
		draw_arc(r["pos"], float(r["r"]) * u, 0, TAU, 48, Color(0.55, 1.0, 0.8, 0.8 * (1.0 - u)), 2.0)
	for t: Variant in seals:
		var tw: Tower = t
		draw_arc(tw.position + Vector2(0, -10), 12.0, 0, TAU, 20, Color("c06cff", 0.8), 1.5)
		draw_line(tw.position + Vector2(-7, -17), tw.position + Vector2(7, -3), Color("c06cff", 0.8), 1.5)
	for t2: Variant in glue:
		var tw2: Tower = t2
		draw_circle(tw2.position + Vector2(0, 4), 9.0, Color(0.72, 0.55, 1.0, 0.35))
	for e: Enemy in game.enemies:
		if e.dead:
			continue
		match rule(e):
			"raincaller":
				if bool(e.ls.get("planted", false)):
					draw_arc(e.position, f(e, "aura", 40.0), 0, TAU, 36, Color(0.56, 0.9, 1.0, 0.45), 1.0)
			"bell":
				var a: float = float(e.ls.get("crack", 0.0))
				var arc: float = f(e, "crack_arc", 0.7)
				draw_arc(e.position + Vector2(0, -6), 34.0, a - arc, a + arc, 12, Color(0.55, 1.0, 0.8, 0.85), 3.0)
			"abbess":
				var cp: Vector2 = charm_pos(e)
				var pulse: float = 0.6 + 0.4 * sin(game.run_time * 6.0)
				draw_circle(cp, 4.0, Color(0.56, 0.9, 1.0, pulse))
				draw_arc(cp, 7.0, 0, TAU, 16, Color(0.56, 0.9, 1.0, 0.5), 1.0)
			"shrine":
				if bool(e.ls.get("planted", false)):
					draw_arc(e.position, 18.0, 0, TAU, 24, Color(1.0, 0.84, 0.42, 0.4), 1.0)
