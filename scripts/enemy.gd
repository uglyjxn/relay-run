class_name Enemy
extends Node2D
## All foes. Roles (from data/enemies.tres):
##   lane    - Grunt, Heavy, Mender: walk a fixed lane and attack the core
##   hunter  - chases the runner and lunges after a "!" warning
##   diver   - Darter: flies fast along the lane and bursts on the core
##   swooper - Harrier: flies along the lane, swoops through the runner when they come close,
##             then returns to the lane; at the core it pecks at it
## Since the map selector update flyers follow the lane on every map (they used to fly freely).
##   boss    - The Breaker: lane boss that jams towers and switches lanes
## Alpha 0.12 (jan's picks from the enemy mock-ups):
##   lane    - Broodsack bursts into Mites when it dies (Game._kill)
##   sapper  - walks the lane, runs to the first tower in reach, plants a powder keg next to it
##             (Game.plant_keg), then returns to the lane. The runner stamps the keg out by walking over it.
##   phaser  - Glimmer: flies the lane and fades out (cannot be hit) for a moment every few seconds,
##             unless the runner is close to it
## 0.28 (jan's go on the ChatGPT concepts):
##   lane    - Kilnback: at shell_at of its hp the shell cracks (short pause), then it runs open: no armour, fast
##           - Standardbearer: raises its flag (windup) and hastens up to rally_max foes ahead on its lane;
##             a stun or a hold during the windup cancels the rally
##           - Threadkeeper: stops now and then to string a tripline off the road (Game.triplines)
##   toll    - Tollwing: flies the lane and grabs dropped gold; drops it again when it dies
## Enemies are pooled: setup() must reset every field.

var game: Game
var kind: String = "grunt"
var def: Dictionary = {}
var role: String = "lane"
var elite: bool = false
var crown: Dictionary = {}
var crown_speed: float = 1.0
var hp: float = 1.0
var max_hp: float = 1.0
var lane: int = 0
var path: Array = []
var path_i: int = 1
var progress: float = 0.0     # distance walked along the lane, used for targeting
var at_core: bool = false
var vel: Vector2 = Vector2.ZERO
var slow_t: float = 0.0
var slow_amt: float = 0.0
var leak_paid: bool = false
var reached_core: bool = false     # 0.14 Doomer: paid once per foe
var core_reflect: float = 0.0      # 0.33b: core damage dealt and not yet reflected
var core_reflect_t: float = 0.0
var bump_t: float = 0.0            # 0.14 Gigachad: bulldoze cooldown on this foe
var mark_t: float = 0.0
var mark_mult: float = 1.0
var stun_t: float = 0.0
var flash_t: float = 0.0
var attack_anim: float = 0.0
var dead: bool = false
var anim: float = 0.0
var uid: int = 0
var trail_cd: float = 0.0     # Wake Trail tick cooldown
var line_cd: float = 0.0      # Drag Line tick cooldown
var fire_cd: float = 0.0      # Firebed tick cooldown
var lunge_state: int = 0      # 0 move, 1 windup, 2 lunging / swooping
var lunge_t: float = 0.0
var lunge_cd: float = 1.0
var lunge_dir: Vector2 = Vector2.ZERO
var orbit_a: float = 0.0
var armor_break_t: float = 0.0
var paint_t: float = 0.0       # 0.36 Ballista Spotter: painted by the runner's dash
var melt_n: int = 0            # 0.36 Coil Overvolt Arc Welder: armour melted away
var melt_t: float = 0.0
var locked_once: bool = false  # 0.36 C.D.S. Lockdown: already held by its first trap
var bleed_dps: float = 0.0
var bleed_t: float = 0.0
var bleed_tower: Tower = null
var bleed_from_special: bool = false
var bleed_credit: String = ""   # 0.19 damage breakdown rows of the bleed and the burn
var burn_dps: float = 0.0
var burn_t: float = 0.0
var burn_tower: Tower = null
var burn_credit: String = ""
var dot_cd: float = 0.0
var heal_t: float = 0.0       # Mender
var slam_t: float = 0.0       # Breaker
var switch_i: int = 0
var switch_t: float = 0.0     # > 0 while the Breaker winds up a lane switch
var scale_k: float = 1.0
var plant_state: int = 0      # Sapper: 0 lane, 1 to the tower, 2 planting, 3 back to the lane, 4 done
var plant_tower: Tower = null
var plant_t: float = 0.0
var back_progress: float = 0.0
var phase_t: float = 0.0      # Glimmer: time in its fade cycle
var spot_t: float = 0.0       # 0.13: spotted by the Warden's Shield Bash
var lure_state: int = 0       # 0.17 Lure: 0 none, 1 walking to the runner, 2 back to the lane
var lure_t: float = 0.0
var lure_back: float = 0.0    # lane distance to return to
var held_t: float = 0.0       # 0.17 C.D.S.: held in place by a net or wire (works on the boss too)
var held_mult: float = 1.0    # tower damage taken while held
var snared: Array = []        # 0.17 C.D.S.: traps / wires that already hit this foe
var trap_t: float = 0.0       # 0.20 Cage Fee: just hit by a trap or wire
var static_t: float = 0.0     # 0.20 Static Cling: shocked by a Coil
var glow_t: float = 0.0       # 0.20 Afterglow: a Glimmer kept visible
var shell_state: int = 0      # 0.28 Kilnback: 0 shelled, 1 cracking, 2 open
var shell_t: float = 0.0
var rally_cd: float = 0.0     # 0.28 Standardbearer: time to the next rally
var rally_wind: float = 0.0   # > 0 while the flag goes up
var haste_t: float = 0.0      # 0.28 rallied by a Standardbearer
var haste_mult: float = 1.0
var next_line: float = 0.0    # 0.28 Threadkeeper: lane distance of the next tripline
var line_wind: float = 0.0    # > 0 while it spins a line
var line_side: float = 1.0
var carried: int = 0          # 0.28 Tollwing: stolen gold
var spore_cd: float = 0.0     # 0.28 Spore Still cloud tick
var reserve: bool = false     # 0.30 Cinder Switchyard: part of the signalled reserve packet
var grounded_t: float = 0.0   # 0.28 Kite Winch Reel In: a flyer pulled down (not flying, takes more damage)
var grounded_mult: float = 1.0
var tether_by: Tower = null   # 0.28 Kite Winch holding this foe
var pickings: int = 0    # 0.32 Latch Easy Pickings: caught by a cage, the next tower hit(s) deal double
# 0.39 Last Stand: ground foes break the towers in their way first (Stand.foe_update)
var siege: Tower = null      # the tower it is going for / hitting
var rejoin: bool = false     # walking back onto its lane after a tower fell
var scan_t: float = 0.0      # time to the next look for towers in the way
var chief: bool = false      # part of the chapter's boss group (the chapter ends when all chiefs are down)
var ls: Dictionary = {}      # 0.42 Emberbrook foe rule state (EmberFoes), reset in setup
var path_off: float = 0.0   # 0.44 Last Stand: this foe's side of the road, -1..1 (loose pathing)
var tf_stag_t: float = 0.0   # 0.43 Last Stand: time until the next stagger may push it
var toll_t: float = 0.0      # 0.43 Last Stand: tolled by a Bell pulse (other towers' basic hits x1.5)
var tf_squash: float = 0.0   # 0.43: lens-hit squash (looks only)

static var _next_uid: int = 1


func setup(g: Game, k: String, lane_index: int, spawn_pos: Vector2, is_elite: bool = false, crown_id: String = "") -> void:
	game = g
	ls = {}
	tf_stag_t = 0.0
	path_off = 0.0
	toll_t = 0.0
	tf_squash = 0.0
	reached_core = false
	core_reflect = 0.0
	core_reflect_t = 0.0
	leak_paid = false
	bump_t = 0.0
	kind = k
	def = Balance.ENEMIES[k]
	role = String(def["role"])
	elite = is_elite
	crown = Balance.CROWNS.get(crown_id, {}) if elite else {}
	crown_speed = float(crown.get("speed_mult", 1.0))
	max_hp = float(def["hp"]) * (float(Balance.ELITE["hp_mult"]) if elite else 1.0)
	hp = max_hp
	lane = lane_index
	uid = _next_uid
	_next_uid += 1
	z_index = 3 if is_flying() else 2
	anim = randf() * 10.0
	path = []
	path_i = 1
	progress = 0.0
	at_core = false
	vel = Vector2.ZERO
	slow_t = 0.0
	slow_amt = 0.0
	mark_t = 0.0
	mark_mult = 1.0
	stun_t = 0.0
	flash_t = 0.0
	attack_anim = 0.0
	dead = false
	trail_cd = 0.0
	line_cd = 0.0
	fire_cd = 0.0
	lunge_state = 0
	lunge_t = 0.0
	lunge_cd = 1.0
	lunge_dir = Vector2.ZERO
	orbit_a = randf() * TAU
	armor_break_t = 0.0
	paint_t = 0.0
	melt_n = 0
	melt_t = 0.0
	locked_once = false
	bleed_dps = 0.0
	bleed_t = 0.0
	bleed_tower = null
	bleed_credit = ""
	bleed_from_special = false
	burn_dps = 0.0
	burn_t = 0.0
	burn_tower = null
	burn_credit = ""
	dot_cd = 0.0
	heal_t = float(def.get("heal_interval", 0.0)) * 0.5
	slam_t = float(def.get("slam_interval", 0.0))
	switch_i = 0
	switch_t = 0.0
	scale_k = float(Balance.ELITE["scale"]) if elite else 1.0
	plant_state = 0
	plant_tower = null
	plant_t = 0.0
	back_progress = 0.0
	spot_t = 0.0
	lure_state = 0
	lure_t = 0.0
	lure_back = 0.0
	held_t = 0.0
	held_mult = 1.0
	snared = []
	trap_t = 0.0
	static_t = 0.0
	glow_t = 0.0
	shell_state = 0
	shell_t = 0.0
	rally_cd = float(def.get("rally_cd", 0.0)) * 0.5
	rally_wind = 0.0
	haste_t = 0.0
	haste_mult = 1.0
	next_line = float(def.get("line_first", 0.0))
	line_wind = 0.0
	line_side = 1.0 if (uid % 2) == 0 else -1.0
	carried = 0
	spore_cd = 0.0
	reserve = false
	grounded_t = 0.0
	grounded_mult = 1.0
	tether_by = null
	pickings = 0
	siege = null
	rejoin = false
	scan_t = 0.0
	chief = false
	phase_t = randf_range(0.0, maxf(0.0, float(def.get("phase_cycle", 0.0)) - float(def.get("phase_time", 0.0))))
	if role == "hunter":
		position = spawn_pos
	else:
		# lane walkers, the boss and (since the map update) flyers all start at the lane entrance
		path = Balance.LANES[lane]
		position = path[0]
		path_i = 1
	queue_redraw()


var radius: float:
	get: return float(def["radius"]) * (float(Balance.ELITE["radius_mult"]) if elite else 1.0)



## 0.25 Bulwark: its shield faces where it walks. A bolt flying into it from the front (within
## shield_arc degrees) deals shield_mult of its damage. No shield while stripped (Shatter Pulse), stopped
## (stunned, held, netted) or for the Harpoon.
func shield_blocks(dir: Vector2) -> bool:
	if not def.has("shield_mult") or armor_break_t > 0.0 or vel.length_squared() < 1.0 or stun_t > 0.0 or held_t > 0.0:
		return false
	return dir.normalized().dot(-vel.normalized()) > cos(deg_to_rad(float(def["shield_arc"])))

func is_hunter() -> bool:
	return role == "hunter"


## Hunters and Harriers: foes that go after the runner (Hot Pursuit, Shoulder Check).
func is_chaser() -> bool:
	return role == "hunter" or role == "swooper"


func is_flying() -> bool:
	return bool(def.get("flying", false)) and grounded_t <= 0.0


## 0.16: the middle of the sprite (where bolts, lightning and tower heads aim).
func body() -> Vector2:
	return position + Vector2(0, -3.0 - (7.0 if is_flying() else 0.0))


func is_boss() -> bool:
	return role == "boss" or bool(def.get("big", false))   # 0.42: the Emberbrook bosses walk like lane foes


func on_lane() -> bool:
	return role == "lane" or role == "boss" or role == "sapper"


## Glimmer inside the fade part of its cycle (whether or not the runner holds it).
func in_fade_window() -> bool:
	if role != "phaser":
		return false
	var cyc: float = float(def["phase_cycle"])
	return fmod(phase_t, cyc) >= cyc - float(def["phase_time"])


## The runner keeps a Glimmer solid while close to it.
func held_by_runner() -> bool:
	if Balance.MODE == "stand":
		return game.stand.cur.distance_to(position) <= float(def.get("anchor_radius", 0.0)) + game.stand.radius()   # 0.39: the lens holds it
	var p: Player = game.player
	return p != null and p.is_active() and p.position.distance_to(position) <= float(def.get("anchor_radius", 0.0))


## Faded out: towers cannot target or hit it.
func is_phased() -> bool:
	return not dead and in_fade_window() and not held_by_runner() and glow_t <= 0.0


func is_marked() -> bool:
	return mark_t > 0.0


## 0.28 Kilnback: the open state replaces its base numbers (before elites, crowns and modifiers).
func base_stat(key: String) -> float:
	if (shell_state == 2 or bool(ls.get("open", false))) and def.has("open_" + key):
		return float(def["open_" + key])
	return float(def[key])


## 0.28: the atlas this foe draws from (Kilnback cracking / open, Standardbearer and Threadkeeper casting,
## a loaded Tollwing).
func look() -> String:
	var k: String = _look_base()
	# 0.39 Last Stand: the dark-fantasy look (art/hd2/<key>_dk) when the mode is on
	if Balance.MODE == "stand" and Art.hd2.has(k + "_dk"):
		return k + "_dk"
	return k


func _look_base() -> String:
	match kind:
		"kilnback":
			return "kilnback_tell" if shell_state == 1 else ("kilnback_open" if shell_state == 2 else kind)
		"standardbearer":
			return "standardbearer_tell" if rally_wind > 0.0 else kind
		"threadkeeper":
			return "threadkeeper_tell" if line_wind > 0.0 else kind
		"tollwing":
			return "tollwing_loaded" if carried > 0 else kind
	return kind


## 0.28 Kilnback: called by Game.damage_enemy after a hit that it survives.
func check_shell() -> void:
	if shell_state != 0 or dead or not def.has("shell_at") or hp > max_hp * float(def["shell_at"]):
		return
	shell_state = 1
	shell_t = float(def["break_time"])
	vel = Vector2.ZERO
	game.on_shell_break(self)


func armor() -> float:
	if armor_break_t > 0.0:
		return 0.0
	var a: float = base_stat("armor") + (float(Balance.ELITE["armor_add"]) if elite else 0.0) + float(crown.get("armor_add", 0.0))
	return maxf(0.0, a - melt_n) if melt_n > 0 else a


func stun(t: float) -> void:
	if is_boss():
		return
	stun_t = maxf(stun_t, t)


## Put a lane walker at `dist` along lane li.
func place_on_lane(li: int, dist: float) -> void:
	lane = li
	path = Balance.LANES[li]
	var info: Array = Game.lane_point(li, dist)
	position = info[0]
	path_i = int(info[1])
	progress = maxf(0.0, dist)
	at_core = path_i >= path.size()
	game.enemy_relocated()


## Push a lane walker back down its lane (Harpoon, Concussion).
func pull_back(dist: float) -> void:
	if not on_lane() or path.is_empty():
		return
	if Balance.MODE == "stand" and game.stand.path != null and not is_flying():
		position = game.stand.path.back_from(position, dist)   # 0.42: back up the flow field, never into water
		at_core = false
		game.enemy_relocated()
		return
	if role == "sapper" and plant_state != 0 and plant_state != 4:
		# knocked back mid-errand: back on the lane; it keeps its keg if it had not planted yet
		place_on_lane(lane, back_progress - dist)
		plant_state = 4 if plant_state == 3 else 0
		plant_tower = null
		return
	place_on_lane(lane, progress - dist)


func update(delta: float) -> void:
	anim += delta
	flash_t = maxf(0.0, flash_t - delta)
	trail_cd = maxf(0.0, trail_cd - delta)
	line_cd = maxf(0.0, line_cd - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	mark_t = maxf(0.0, mark_t - delta)
	spot_t = maxf(0.0, spot_t - delta)
	tf_stag_t = maxf(0.0, tf_stag_t - delta)
	toll_t = maxf(0.0, toll_t - delta)
	tf_squash = maxf(0.0, tf_squash - delta)
	bump_t = maxf(0.0, bump_t - delta)
	attack_anim = maxf(0.0, attack_anim - delta)
	armor_break_t = maxf(0.0, armor_break_t - delta)
	trap_t = maxf(0.0, trap_t - delta)
	static_t = maxf(0.0, static_t - delta)
	glow_t = maxf(0.0, glow_t - delta)
	haste_t = maxf(0.0, haste_t - delta)
	spore_cd = maxf(0.0, spore_cd - delta)
	grounded_t = maxf(0.0, grounded_t - delta)
	_update_dots(delta)
	if dead:
		return
	if slow_t > 0.0:
		slow_t -= delta
	else:
		slow_amt = 0.0
	if (held_t > 0.0 or stun_t > 0.0) and rally_wind > 0.0:
		rally_wind = 0.0   # 0.28: a hold or stun breaks the rally; the cooldown is spent
		game.fx.text(position + Vector2(0, -20), "RALLY BROKEN", Color("9ff0ff"), 7, 0.9)
	if held_t > 0.0:
		held_t -= delta   # 0.17 C.D.S. nets and wires hold any foe, the boss included
		vel = Vector2.ZERO
		lunge_state = 0
		queue_redraw()
		return
	if stun_t > 0.0:
		stun_t -= delta
		lunge_state = 0
		queue_redraw()
		return
	if shell_state == 1:
		shell_t -= delta   # 0.28 Kilnback: the shell cracks off
		if shell_t <= 0.0:
			shell_state = 2
		queue_redraw()
		return
	var speed: float = base_stat("speed") * (haste_mult if haste_t > 0.0 else 1.0) * (1.0 - slow_amt) * (float(Balance.ELITE["speed_mult"]) if elite else 1.0) * crown_speed * game.contract_speed * game.foe_speed_mult(self)
	if lure_state != 0:
		_update_lure(delta, speed)
		queue_redraw()
		return
	if Balance.MODE == "stand" and game.stand.foe_update(self, delta, speed):
		queue_redraw()
		return
	match role:
		"hunter": _update_hunter(delta, speed)
		"diver": _update_diver(delta, speed)
		"swooper": _update_swooper(delta, speed)
		"boss": _update_boss(delta, speed)
		"sapper": _update_sapper(delta, speed)
		"phaser": _update_phaser(delta, speed)
		"toll": _update_toll(delta, speed)
		_:
			if kind == "standardbearer" and _update_rally(delta):
				queue_redraw()
				return
			if kind == "threadkeeper" and _update_spin(delta):
				queue_redraw()
				return
			_update_lane(delta, speed)
			if kind == "mender":
				heal_t -= delta
				if heal_t <= 0.0:
					heal_t = float(def["heal_interval"])
					game.mender_heal(self)
	queue_redraw()


func _update_dots(delta: float) -> void:
	if bleed_t <= 0.0 and burn_t <= 0.0:
		return
	bleed_t = maxf(0.0, bleed_t - delta)
	burn_t = maxf(0.0, burn_t - delta)
	dot_cd -= delta
	if dot_cd > 0.0:
		return
	dot_cd = 0.5
	var flags: int = Game.DMG_PIERCE_ARMOR | Game.DMG_QUIET
	if bleed_t > 0.0:
		game.damage_enemy(self, bleed_dps * 0.5, false, position, "tower", bleed_tower if is_instance_valid(bleed_tower) else null, flags | (Game.DMG_FROM_SPECIAL if bleed_from_special else 0), bleed_credit)
	if burn_t > 0.0 and not dead:
		game.damage_enemy(self, burn_dps * 0.5, false, position, "tower", burn_tower if is_instance_valid(burn_tower) else null, flags, burn_credit)


func _update_lane(delta: float, speed: float) -> void:
	if at_core:
		_attack_core(delta)
		return
	if game.kit.blocks(self):
		vel = Vector2.ZERO   # 0.13 Warden: Living Wall
		return
	_advance(speed * delta, speed)


## Move `step` along the lane, corner by corner. Sets at_core at the lane's end.
func _advance(step: float, speed: float) -> void:
	if Balance.MODE == "stand" and game.stand.path != null and not is_flying():
		game.stand.path_advance(self, step, speed)   # 0.42: walk the flow field (water, bridges, walls)
		return
	while step > 0.0 and path_i < path.size():
		var target: Vector2 = path[path_i]
		var to: Vector2 = target - position
		var l: float = to.length()
		if l <= step:
			position = target
			step -= l
			progress += l
			path_i += 1
		else:
			vel = to / l * speed
			position += to / l * step
			progress += step
			step = 0.0
	if path_i >= path.size():
		at_core = true
		if reserve:
			game.reserve_leaked = true
		if role != "diver":
			game.charge_leak(self)


## Closest point on the lane segment the flyer is on, and the lane distance there: [point, dist].
func _lane_anchor() -> Array:
	var i: int = clampi(path_i, 1, path.size() - 1)
	var a: Vector2 = path[i - 1]
	var b: Vector2 = path[i]
	var q: Vector2 = Geometry2D.get_closest_point_to_segment(position, a, b)
	var d: float = 0.0
	for k in i - 1:
		d += (path[k] as Vector2).distance_to(path[k + 1])
	return [q, d + a.distance_to(q)]


## Flyers off the lane (after a swoop or a push) fly back to it, then follow it again.
func _fly_lane(delta: float, speed: float) -> void:
	if at_core:
		return
	var info: Array = _lane_anchor()
	var q: Vector2 = info[0]
	if position.distance_to(q) > 3.0:
		var i: int = clampi(path_i, 1, path.size() - 1)
		var ahead: Vector2 = q + ((path[i] as Vector2) - q).limit_length(10.0)
		var desired: Vector2 = (ahead - position).normalized() * speed
		vel = vel.move_toward(desired, 600.0 * delta)
		position += vel * delta
		progress = float(info[1])
		return
	position = q
	progress = float(info[1])
	_advance(speed * delta, speed)


func _update_sapper(delta: float, speed: float) -> void:
	var run: float = speed * float(def["run_speed"]) / maxf(1.0, float(def["speed"]))
	match plant_state:
		0:
			_update_lane(delta, speed)
			if not at_core:
				var t: Tower = game.sapper_target(self)
				if t != null:
					plant_tower = t
					back_progress = progress
					plant_state = 1
		1:
			if not is_instance_valid(plant_tower) or not game.towers.has(plant_tower):
				plant_state = 3
				return
			var away: Vector2 = position - plant_tower.position
			if away.length() < 0.5:
				away = Vector2.DOWN
			var spot: Vector2 = plant_tower.position + away.normalized() * (Balance.TOWER_RADIUS + 8.0)
			if _move_to(spot, run, delta):
				plant_state = 2
				plant_t = float(def["plant_time"])
				vel = Vector2.ZERO
		2:
			plant_t -= delta
			if plant_t <= 0.0:
				if is_instance_valid(plant_tower) and game.towers.has(plant_tower):
					game.plant_keg(self, plant_tower)
				plant_tower = null
				plant_state = 3
		3:
			var back: Vector2 = Game.lane_point(lane, back_progress)[0]
			if _move_to(back, run, delta):
				place_on_lane(lane, back_progress)
				plant_state = 4
		_:
			_update_lane(delta, speed)


## 0.17 Lure: lane foes near a still runner step off the lane toward them, then walk back.
func lure(time: float) -> void:
	if role != "lane" or at_core or lure_state != 0:
		return
	lure_state = 1
	lure_t = time
	lure_back = progress


func _update_lure(delta: float, speed: float) -> void:
	if lure_state == 1:
		lure_t -= delta
		var p: Player = game.player
		if lure_t <= 0.0 or p == null or not p.is_active():
			lure_state = 2
		elif position.distance_to(p.position) > radius + 8.0:
			_move_to(p.position, speed, delta)
		return
	var back: Vector2 = Game.lane_point(lane, lure_back)[0]
	if _move_to(back, speed, delta):
		place_on_lane(lane, lure_back)
		lure_state = 0


## Hold in place for `t` seconds (0.17 C.D.S.); towers deal `mult` x damage meanwhile.
func hold(t: float, mult: float = 1.0) -> void:
	if t >= held_t:
		held_mult = mult
	held_t = maxf(held_t, t)


## Walk straight to `to`; true once there.
func _move_to(to: Vector2, spd: float, delta: float) -> bool:
	var d: Vector2 = to - position
	var l: float = d.length()
	if l <= spd * delta or l < 0.5:
		position = to
		return true
	vel = d / l * spd
	position += vel * delta
	return false


## 0.28 Standardbearer: true while the flag goes up (it stands still).
func _update_rally(delta: float) -> bool:
	if rally_wind > 0.0:
		rally_wind -= delta
		vel = Vector2.ZERO
		if rally_wind <= 0.0:
			game.rally(self)
		return true
	rally_cd -= delta
	if rally_cd <= 0.0 and not at_core and lure_state == 0 and game.rally_targets(self).size() > 0:
		rally_cd = float(def["rally_cd"])
		rally_wind = float(def["rally_windup"])
		vel = Vector2.ZERO
		return true
	return false


## 0.28 Threadkeeper: true while it spins a tripline (it stands still).
func _update_spin(delta: float) -> bool:
	if line_wind > 0.0:
		line_wind -= delta
		vel = Vector2.ZERO
		if line_wind <= 0.0:
			game.add_tripline(self, line_side)
			line_side = -line_side
		return true
	if not at_core and progress >= next_line:
		next_line = progress + float(def["line_gap"])
		if game.tripline_spot(self, line_side).size() > 0 and game.triplines_of(self) < int(def["line_max"]):
			line_wind = float(def["line_windup"])
			vel = Vector2.ZERO
			return true
	return false


## 0.28 Tollwing: flies the lane picking up dropped coins; at the core the loot is gone.
func _update_toll(delta: float, speed: float) -> void:
	if at_core:
		if carried > 0:
			game.toll_escape(self)
		_attack_core(delta)
		return
	_fly_lane(delta, speed)
	if carried < int(def["carry_cap"]):
		var got: int = game.coins.grab(position, float(def["grab_radius"]), int(def["carry_cap"]) - carried)
		if got > 0:
			carried += got
			attack_anim = 0.3
			game.fx.text(position + Vector2(0, -18), "+%dg" % got, Color("ffb050"), 7, 0.6)
			Sfx.play("coin", 0.7, 0.05)


func _update_phaser(delta: float, speed: float) -> void:
	var was_fading: bool = in_fade_window()
	phase_t += delta
	if not was_fading and in_fade_window() and not held_by_runner():
		Sfx.play("glimmer", randf_range(0.95, 1.08), 0.25)   # 0.15: it shimmers away
	if at_core:
		_attack_core(delta)
		return
	_fly_lane(delta, speed)


func _update_boss(delta: float, speed: float) -> void:
	# lane switch at hp thresholds: wind up (telegraphed), then leap
	var marks: Array = def["switch_at"]
	if switch_t > 0.0:
		switch_t -= delta
		if switch_t <= 0.0:
			game.boss_switch(self)
		return
	if switch_i < marks.size() and hp / max_hp <= float(marks[switch_i]):
		switch_i += 1
		switch_t = float(def["switch_windup"])
		game.fx.text(position + Vector2(0, -30), "!", Color("ff5a5a"), 16, float(def["switch_windup"]))
		Sfx.play("slam", 1.4)
		return
	slam_t -= delta
	if slam_t <= 0.0:
		slam_t = float(def["slam_interval"])
		attack_anim = 0.5
		game.boss_slam(self)
	_update_lane(delta, speed)


func _update_diver(delta: float, speed: float) -> void:
	# fly the lane, then dive into the core from the lane's end
	if not at_core:
		_advance(speed * delta, speed)
		if not at_core:
			return
	var to: Vector2 = Balance.CORE_POS - position
	var dist: float = to.length()
	if dist < Balance.CORE_RADIUS + radius + 2.0:
		game.diver_hit(self)
		return
	vel = to / maxf(dist, 0.01) * speed
	position += vel * delta


func _update_swooper(delta: float, speed: float) -> void:
	var p: Player = game.player
	if at_core:
		# end of the lane: peck at the core (still swoops if the runner comes close)
		_attack_core(delta)
		vel = vel.move_toward(Vector2.ZERO, 400.0 * delta)
	lunge_cd = maxf(0.0, lunge_cd - delta)
	var to: Vector2 = p.position - position
	var dist: float = to.length()
	if lunge_state == 1:
		lunge_t -= delta
		vel = vel.move_toward(Vector2.ZERO, 500.0 * delta)
		position += vel * delta
		if lunge_t <= 0.0:
			lunge_state = 2
			lunge_t = float(def["swoop_time"])
			lunge_dir = to.normalized() if dist > 0.5 else Vector2.RIGHT
			Sfx.play("swoop", randf_range(0.9, 1.1), 0.1)
		return
	if lunge_state == 2:
		lunge_t -= delta
		vel = lunge_dir * float(def["swoop_speed"]) * crown_speed * game.contract_speed * (1.0 - slow_amt * 0.5)
		position += vel * delta
		_chaser_contact(p)
		if lunge_t <= 0.0:
			lunge_state = 0
			lunge_cd = float(def["swoop_cd"])
			vel *= 0.4
			if at_core and position.distance_to(path[path.size() - 1]) > 4.0:
				at_core = false   # knocked off the lane's end: fly back to it first
				path_i = path.size() - 1
		position.x = clampf(position.x, Balance.VIEW.position.x - 20.0, Balance.VIEW.end.x + 20.0)
		position.y = clampf(position.y, Balance.VIEW.position.y, Balance.VIEW.end.y + 10.0)
		return
	# the runner comes close to the lane: wind up a swoop through them
	if p.is_active() and lunge_cd <= 0.0 and dist < float(def["orbit"]) + 22.0:
		lunge_state = 1
		lunge_t = float(def["swoop_windup"])
		return
	_fly_lane(delta, speed)


func _update_hunter(delta: float, speed: float) -> void:
	var p: Player = game.player
	var target: Vector2 = p.position if p.is_active() else Balance.CORE_POS
	# 0.34 Decoy Cage: a spent C.D.S. cage nearby draws the hunter off the runner
	var decoy: Variant = game.a34.decoy_for(self) if p.is_active() else null
	if decoy != null:
		var dv: Vector2 = (decoy as Vector2) - position
		lunge_state = 0
		vel = vel.move_toward(dv.normalized() * speed if dv.length() > 4.0 else Vector2.ZERO, 420.0 * delta)
		position += vel * delta
		_hunter_push()
		_chaser_contact(p)
		return
	var to: Vector2 = target - position
	var dist: float = to.length()
	if not p.is_active() and dist < Balance.CORE_RADIUS + radius + 2.0:
		vel = Vector2.ZERO
		_attack_core(delta)
		return
	lunge_cd = maxf(0.0, lunge_cd - delta)
	if lunge_state == 1:
		# windup: stand still, telegraph, then commit to a straight line
		lunge_t -= delta
		vel = vel.move_toward(Vector2.ZERO, 600.0 * delta)
		position += vel * delta
		if lunge_t <= 0.0:
			lunge_state = 2
			lunge_t = float(def["lunge_time"])
			lunge_dir = to.normalized() if dist > 0.5 else Vector2.RIGHT
		_chaser_contact(p)
		return
	if lunge_state == 2:
		lunge_t -= delta
		vel = lunge_dir * float(def["lunge_speed"]) * crown_speed * game.contract_speed * (1.0 - slow_amt * 0.5)
		position += vel * delta
		_hunter_push()
		_chaser_contact(p)
		if lunge_t <= 0.0:
			lunge_state = 0
			lunge_cd = float(def["lunge_cd"])
			vel *= 0.3
		return
	if p.is_active() and lunge_cd <= 0.0 and dist < float(def["lunge_range"]) and dist > 14.0:
		lunge_state = 1
		lunge_t = float(def["lunge_windup"])
		return
	var desired: Vector2 = to.normalized() * speed if dist > 0.5 else Vector2.ZERO
	# separation so hunters spread out instead of stacking into one blob
	for o: Enemy in game.enemies:
		if o == self or not o.is_hunter() or o.dead:
			continue
		var d: Vector2 = position - o.position
		var l: float = d.length()
		if l < 14.0 and l > 0.01:
			desired += d / l * (14.0 - l) * 6.0
	vel = vel.move_toward(desired, 420.0 * delta)
	position += vel * delta
	_hunter_push()
	_chaser_contact(p)


func _hunter_push() -> void:
	# hunters slide around towers and the core
	for t: Tower in game.towers:
		_push_out(t.position, Balance.TOWER_RADIUS + radius)
	_push_out(Balance.CORE_POS, Balance.CORE_RADIUS + radius)
	position.x = clampf(position.x, Balance.VIEW.position.x - 20.0, Balance.VIEW.end.x + 20.0)
	position.y = clampf(position.y, Balance.VIEW.position.y, Balance.VIEW.end.y + 10.0)


func _chaser_contact(p: Player) -> void:
	if p.can_be_hit() and position.distance_to(p.position) < radius + p.radius + 1.0:
		if game.aug.try_shoulder_check(self):
			return
		p.hurt(int(def.get("touch", 1)), position)
		vel = (position - p.position).normalized() * 90.0
		if lunge_state == 2:
			lunge_state = 0
			lunge_cd = float(def.get("lunge_cd", def.get("swoop_cd", 2.0)))


func _push_out(center: Vector2, min_dist: float) -> void:
	var d: Vector2 = position - center
	var l: float = d.length()
	if l < min_dist and l > 0.01:
		position = center + d / l * min_dist


func _attack_core(delta: float) -> void:
	if not reached_core:
		reached_core = true
		game.on_foe_reached_core(self)
	var hit: float = base_stat("core_dps") * (1.5 if elite else 1.0) * delta
	game.damage_core(hit, kind)
	if attack_anim <= 0.0:
		attack_anim = 0.5
	# 0.33b (jan): every hit on the core hurts the foe by the same amount, paid out as one
	# armour-piercing hit per `every` s so the 1-damage floor never applies per frame.
	var rf: Dictionary = Balance.CORE_REFLECT
	core_reflect += hit * float(rf.get("mult", 0.0))
	core_reflect_t += delta
	if core_reflect_t >= float(rf.get("every", 0.5)) and core_reflect > 0.0:
		var r: float = core_reflect
		core_reflect = 0.0
		core_reflect_t = 0.0
		game.damage_enemy(self, r, false, position, "core", null, Game.DMG_PIERCE_ARMOR, "core")


## 0.15: hand the last frame this foe showed to Fx, which squashes, tips and fades it.
func leave_corpse(fx: Fx) -> void:
	var fly: bool = is_flying()
	var fps: float = 12.0 if fly else 8.0
	var lk: String = look()
	var key: String = Art.frame(lk, anim * fps)
	var h: float = Art.height(key) * scale_k
	var lift: float = (7.0 + sin(anim * 5.0) * 1.5) if fly else 0.0
	if Art.hd2.has(lk):
		var df: Array = Art.dir_frame(lk, anim * fps, vel if vel.length_squared() > 1.0 else (Balance.CORE_POS - position))
		# the corpse is drawn centred on its feet minus half its height: line the cell's foot up with ours
		var fk: String = df[0]
		var fh: float = Art.height(fk) * scale_k
		var footy: float = Art.hd2_foot(fk).y * scale_k
		var feet: Vector2 = Vector2(0, radius * (0.7 + 4.0 / maxf(1.0, radius)) if fly else radius * 0.6)
		fx.corpse(fk, position + feet + Vector2(0, fh - footy), 0.0, df[1], scale_k, -1.0 if vel.x < 0.0 else 1.0)
		return
	fx.corpse(key, position + Vector2(0, -3.0 + h * 0.5), lift, vel.x < -1.0, scale_k, -1.0 if vel.x < 0.0 else 1.0)


func _draw() -> void:
	Prof.begin(&"draw foes")
	_draw_body()
	Prof.end(&"draw foes")


func _draw_body() -> void:
	var r: float = radius
	var fly: bool = is_flying()
	var lift: float = 0.0
	if fly:
		lift = 7.0 + sin(anim * 5.0) * 1.5
	# 0.25 crowds: lane walkers are drawn up to 3 px to either side of their path (looks only, by uid),
	# so a packed lane reads as a column of foes instead of one blob
	var spread: Vector2 = Vector2.ZERO
	if role == "lane" and vel.length_squared() > 1.0:
		spread = vel.orthogonal().normalized() * (float(uid % 5) - 2.0) * 1.5
	# shadow (flyers cast a small one further down); 0.25: walkers get a dark contact core under the feet
	draw_set_transform(spread + Vector2(0, r * 0.7 + (4.0 if fly else 0.0)), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r * (0.7 if fly else 1.0), Color(0, 0, 0, 0.25 if fly else 0.35))
	if not fly:
		draw_circle(Vector2.ZERO, r * 0.6, Color(0.03, 0.01, 0.06, 0.35))
	if slow_amt > 0.0 and slow_t > 0.0:
		# 0.16: a frost ring turns under slowed foes
		draw_arc(Vector2.ZERO, r * (0.7 if fly else 1.0) + 2.0, anim * 4.0, anim * 4.0 + 4.5, 16, Color(0.6, 0.87, 1.0, 0.85), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if elite:
		# 0.25: the glow takes the crown's colour, so Iron / Swift / Warded / Brood read apart in a pack
		var ccol: Color = Color(String(crown.get("color", "ffd84a")))
		var ga: float = 0.18 + 0.08 * sin(anim * 4.0)
		draw_circle(spread + Vector2(0, -3 - lift), r + 4.0, Color(ccol, ga))
		draw_arc(spread + Vector2(0, -3 - lift), r + 4.0, 0.0, TAU, 24, Color(ccol, 0.75), 1.0)
	if mark_t > 0.0:
		# pulsing magenta reticle: "this one takes bonus damage from the next special"
		var pr: float = r + 4.0 + sin(anim * 10.0) * 1.0
		var mc: Color = Color("ff4fd8") if mark_mult > 1.6 else Color("ff4fd8", 0.5)
		draw_arc(Vector2(0, -lift), pr, 0.0, TAU, 16, mc, 1.5)
		for i in 4:
			var a: float = i * TAU / 4.0 + anim * 2.0
			draw_line(Vector2.from_angle(a) * (pr - 2.0) - Vector2(0, lift), Vector2.from_angle(a) * (pr + 3.0) - Vector2(0, lift), mc, 1.5)
	var off: Vector2 = Vector2(0, -lift) + spread
	if attack_anim > 0.25:
		off += (Balance.CORE_POS - position).normalized() * 2.0
	# 0.6: real frame cycles replace the old 1 px bob (walk ~8 fps, wings ~12 fps)
	var bob: float = 0.0
	var fps: float = 12.0 if fly else 8.0 * clampf(vel.length() / maxf(1.0, base_stat("speed")), 0.5, 1.5)
	var lk: String = look()
	if lk != kind and (shell_state == 1 or rally_wind > 0.0 or line_wind > 0.0):
		fps = 3.0   # 0.28: the two cast poses
	var fkey: String = Art.frame(lk, anim * fps)
	# 0.24 style-B art: a view per facing (s / se / e / ne / n, west mirrored), drawn by the feet
	var hd: bool = Art.hd2.has(lk)
	var hd_flip: bool = false
	var feet: Vector2 = Vector2(0, r * 0.6)
	if hd:
		var face: Vector2 = vel if vel.length_squared() > 1.0 else (Balance.CORE_POS - position)
		var df: Array = Art.dir_frame(lk, anim * fps, face)
		if attack_anim > 0.0:
			var af: Array = Art.atk_frame(lk, 1.0 - attack_anim / 0.5, face)   # 0.41: hi-bit attack frames
			if not af.is_empty():
				df = af
		fkey = df[0]
		hd_flip = df[1]
		if fly:
			feet = Vector2(0, r * 0.7 + 4.0 - sin(anim * 5.0) * 1.5)
	var mod: Color = Color.WHITE
	if slow_amt > 0.0:
		mod = Color(0.75, 0.85, 1.25)
	if armor_break_t > 0.0 and armor() <= 0.0 and base_stat("armor") > 0.0:
		mod = Color(1.25, 0.9, 0.8)
	if stun_t > 0.0:
		mod = Color(1.3, 1.3, 0.6)
	var phased: bool = is_phased()
	if role == "phaser":
		var cyc: float = float(def["phase_cycle"])
		var to_fade: float = cyc - float(def["phase_time"]) - fmod(phase_t, cyc)
		if phased:
			mod.a = 0.28
		elif in_fade_window():
			# the runner holds it: a teal tether ring shows why it stays solid
			draw_arc(Vector2(0, -lift), r + 5.0, 0.0, TAU, 20, Color("8af0e8", 0.8), 1.0)
		elif to_fade < 0.4 and fmod(to_fade * 16.0, 2.0) > 1.0:
			mod.a = 0.6   # flicker just before it fades
	var flashing: bool = flash_t > 0.0
	var h: float = Art.height(kind) * scale_k
	if hd:
		# h is used as "twice the height of the sprite top above the foe" by the labels and the crown
		h = 2.0 * maxf(4.0, Art.hd2_foot(fkey).y * scale_k - feet.y - lift)
	if lunge_state == 1 or switch_t > 0.0:
		flashing = fmod((lunge_t if lunge_state == 1 else switch_t) * 14.0, 2.0) > 1.0
		off += Vector2(randf_range(-1, 1), 0)
		if lunge_state == 1:
			Hud.text(self, Vector2(0, -h * 0.5 - 6 - lift), "!", 12, Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER)
			var aim: Vector2 = (game.player.position - position).normalized()
			draw_line(aim * 8.0, aim * 30.0, Color(1, 0.3, 0.3, 0.5), 1.0)
	if lunge_state == 2:
		draw_line(Vector2(0, -lift), -vel.normalized() * 10.0 - Vector2(0, lift), Color(0.6, 1.0, 0.5, 0.5) if not fly else Color(0.8, 0.6, 1.0, 0.5), 3.0)
	var flip: bool = vel.x < -1.0
	if role == "diver":
		flip = vel.x < 0.0
	if role == "sapper" and plant_state == 2:
		off += Vector2(0, 1.5)   # crouched over the keg
		if fmod(plant_t * 10.0, 2.0) > 1.0:
			draw_rect(Rect2(Vector2(randf_range(-4, 4), -h * 0.5 - 2.0), Vector2(2, 2)), Color("ffd070"))
	if tf_squash > 0.0:
		var sqk: float = tf_squash / 0.12 * 0.16   # 0.43 Last Stand: a lens hit squashes the foe on its feet
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0 + sqk, 1.0 - sqk))
	if hd:
		Art.draw_at_foot(self, fkey, off + Vector2(0, lift) + feet, flashing, hd_flip, mod, scale_k)
	else:
		Art.draw_sprite(self, fkey, off + Vector2(0, bob * 2.0 - 3.0), flashing, flip, mod, Art.WORLD * scale_k)
	if tf_squash > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if reserve:
		# 0.30 Cinder Switchyard: the reserve packet carries a small orange pennant
		var py: float = -h * 0.5 - 6.0 - lift + bob * 2.0 - (7.0 if elite else 0.0)
		var px: float = spread.x + 4.0
		draw_line(Vector2(px, py + 6.0), Vector2(px, py - 2.0), Color("3a2a20"), 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(px, py - 2.0), Vector2(px + 5.0, py), Vector2(px, py + 2.0)]), Color("ffad67"))
	if elite:
		# crown pip
		var crown_color: Color = Color(String(crown.get("color", "ffd84a")))
		# 0.25: a bigger outlined crown over every crowned foe
		var cy: float = -h * 0.5 - 7.0 - lift + bob * 2.0
		var cx: float = spread.x
		var cpts: PackedVector2Array = PackedVector2Array([Vector2(cx - 5, cy + 3), Vector2(cx - 5, cy - 3), Vector2(cx - 2.5, cy - 0.5), Vector2(cx, cy - 4), Vector2(cx + 2.5, cy - 0.5), Vector2(cx + 5, cy - 3), Vector2(cx + 5, cy + 3)])
		draw_colored_polygon(cpts, crown_color)
		cpts.append(cpts[0])
		draw_polyline(cpts, Color("1a1424"), 1.0)
	if held_t > 0.0:
		# 0.17 C.D.S.: a rope net thrown over the foe (corner weights hang down)
		var nr: float = h * 0.5 + 1.0
		var nc: Vector2 = off + Vector2(0, -3.0)
		var rope: Color = Color(0.89, 0.79, 0.54, 0.9)
		for i2 in 3:
			var o: float = (i2 - 1) * nr * 0.6
			draw_line(nc + Vector2(-nr, o - nr * 0.4), nc + Vector2(nr, o + nr * 0.4), rope, 1.0)
			draw_line(nc + Vector2(-nr, o + nr * 0.4), nc + Vector2(nr, o - nr * 0.4), rope, 1.0)
		for sx in [-1.0, 1.0]:
			draw_rect(Rect2(nc + Vector2(sx * nr - 1.0, nr * 0.6), Vector2(2, 2)), Color(0.35, 0.3, 0.3))
		if held_mult > 1.0:
			draw_arc(nc, nr + 2.0, 0.0, TAU, 20, Color(0.89, 0.79, 0.54, 0.5 + 0.3 * sin(anim * 8.0)), 1.0)
	if haste_t > 0.0:
		# 0.28 rallied: little gold chevrons trail behind it
		var back: Vector2 = -vel.normalized() if vel.length_squared() > 1.0 else Vector2.LEFT
		for i3 in 2:
			var cp: Vector2 = back * (r + 2.0 + i3 * 4.0 + fmod(anim * 12.0, 4.0)) + Vector2(0, -3)
			var sd: Vector2 = back.orthogonal() * 2.5
			draw_polyline(PackedVector2Array([cp + sd - back * 2.0, cp, cp - sd - back * 2.0]), Color("ffd070", 0.85), 1.0)
	if rally_wind > 0.0:
		var rr: float = float(def["rally_range"]) * (1.0 - rally_wind / maxf(0.01, float(def["rally_windup"])))
		draw_arc(Vector2(0, -3), maxf(4.0, rr), 0.0, TAU, 28, Color("ffd070", 0.8), 1.0)
		Hud.text(self, Vector2(0, -h * 0.5 - 8), "!", 12, Color("ffd070"), HORIZONTAL_ALIGNMENT_CENTER)
	if line_wind > 0.0:
		var spot: Array = game.tripline_spot(self, line_side)
		if spot.size() == 2:
			var k2: float = 1.0 - line_wind / maxf(0.01, float(def["line_windup"]))
			var a2: Vector2 = (spot[0] as Vector2) - position
			var b2: Vector2 = (spot[1] as Vector2) - position
			draw_line(a2, a2.lerp(b2, k2), Color("bff6f0", 0.6), 1.0)
			for ep: Vector2 in [a2, b2]:
				draw_circle(ep, 2.0, Color("8af0e8", 0.9))
	if carried > 0:
		Hud.text(self, Vector2(0, -h * 0.5 - 8 - lift), "%d" % carried, 9, Color("ffd84a"), HORIZONTAL_ALIGNMENT_CENTER)
	if kind == "mender" and heal_t < 0.4:
		draw_arc(Vector2(0, -3), r + 3.0 + (0.4 - heal_t) * 10.0, 0.0, TAU, 16, Color(0.55, 0.95, 0.45, heal_t * 2.0), 1.0)
	if stun_t > 0.0:
		for i in 3:
			var a2: float = anim * 6.0 + i * TAU / 3.0
			draw_rect(Rect2(Vector2(cos(a2) * 6.0, -h * 0.5 - 4.0 - lift + sin(a2) * 2.0) - Vector2(1, 1), Vector2(2, 2)), Color("ffe066"))
	if bleed_t > 0.0 or burn_t > 0.0:
		if fmod(anim * 10.0, 2.0) < 1.0:
			draw_rect(Rect2(Vector2(randf_range(-r, r), randf_range(-r, 0) - lift), Vector2(1, 2)), Color("ff6a3a") if burn_t > 0.0 else Color("d04040"))
	if hp < max_hp and not is_boss() and not phased:
		var w: float = maxf(10.0, r * 2.0)
		var y: float = -h * 0.5 - 6.0 - lift - (5.0 if elite else 0.0)
		draw_rect(Rect2(spread.x - w * 0.5, y, w, 2), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(spread.x - w * 0.5, y, w * hp / max_hp, 2), Color("8cf06b") if is_chaser() else (Color("ffb050") if fly else Color("ff5a5a")))
