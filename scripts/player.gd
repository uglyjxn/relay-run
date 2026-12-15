class_name Player
extends Node2D
## The runner. Walks, hops and dashes through tower activation zones.

var game: Game
var vel: Vector2 = Vector2.ZERO
var facing: Vector2 = Vector2.RIGHT
var hp: int = 5
var max_hp: int = 5
var iframe_t: float = 0.0
var dash_t: float = 0.0
var dash_cd: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var ko_t: float = 0.0
var hurt_flash: float = 0.0
var step_anim: float = 0.0
var moving: bool = false
var trail: Array[Vector2] = []
var speed_trail: Array[Dictionary] = []
var air_t: float = 0.0
var land_t: float = INF
var landed_this_step: bool = false
var hop_buffered: bool = false
var hop_chain: int = 0
var look_ang: float = 0.0
var look_sector: int = 0
var look_flip: bool = false
var _hop_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var bounced: bool = false        # Ricochet Dash: this dash already rebounded
var distance_moved: float = 0.0   # distance this frame, read by upgrades
var dash_charges: int = 1         # Double Dash: dashes stored
var slingshot_t: float = 0.0      # Slingshot: speed boost after a dash
var tailwind_t: float = 0.0       # Tailwind: speed boost after specials
var tailwind_stacks: int = 0
var wind_t: float = 0.0           # 0.17 Second Wind: speed boost after getting back up
var blink_ready: bool = false     # Blink Relay: the next dash goes further
var _was_dashing: bool = false
var trip_t: float = 0.0       # 0.28 tripped by a Threadkeeper line
var trip_slow: float = 0.0
var ko_pos: Vector2 = Vector2.ZERO   # 0.15: where the runner went down
var dust_t: float = 0.0               # 0.15: footstep dust timer
const RESPAWN_OFFSET := Vector2(0, 34)
var hover_h: float = 0.0       # 0.32 Rook: how high she floats (world px), eased up and down
var sprite_key: String = "player"   # 0.13: the picked runner's sprite (kestrel, lamplighter, warden)
# 0.27 cliff moves (jan's picks): walking north up a cliff face = "climb" (jump and mantle, slower), south = "slide"
# (scree slide, faster), dashing north into it = "vault" (full dash speed, the dash lasts until the top).
var cliff_move: String = ""
var cliff_h: float = 0.0          # height above the foot of the face, 0..1
var cliff_fall: float = 0.0       # face height in world units
var cliff_after: String = ""      # "skid" (bottom of a slide) / "land" (top of a vault), shown for cliff_after_t
var cliff_after_t: float = 0.0
var cliff_anim: float = 0.0
var _cliff_dust_t: float = 0.0
var _vault_extra: float = 0.0     # how long a vault has kept the dash going past its normal end
# 0.37 (jan): a hop clears towers. In the air the runner passes over them; a hop that would come down on a roof
# glides on (at most hop_tower_hang s, drawn at hop_roof_lift) until it is clear.
var over_tower: bool = false
var _roof_t: float = 0.0
static var old_movement: bool = false   # 0.38: the 0.37 movement (8 views, no steering), only for --test=move360shots

var radius: float:
	get: return float(Balance.PLAYER["radius"])


func setup(g: Game) -> void:
	game = g
	_hop_rng.randomize()
	apply_character()
	hp = max_hp
	dash_charges = max_dash_charges()
	position = Balance.CORE_POS + Vector2(0, 34)
	z_index = 3


## 0.13: the runner's hearts, dash charges and look from data/characters.tres.
func apply_character() -> void:
	sprite_key = String(game.kit.def.get("sprite", "player"))
	if not Art.tex.has(sprite_key):
		sprite_key = "player"
	max_hp = base_hp()
	refresh_stats()
	hp = max_hp
	dash_charges = max_dash_charges()


func base_hp() -> int:
	return int(game.kit.def.get("hp", Balance.PLAYER["hp"]))


## Re-read stats that augments change (extra hearts).
func refresh_stats() -> void:
	var want: int = base_hp()
	if game.aug.has("iron_shins"):
		want += int(game.aug.v("iron_shins", "hearts"))
	want += game.skill_issue_hearts
	if game.aug.has("blood_pact"):
		want = int(game.aug.v("blood_pact", "hearts")) + game.skill_issue_hearts
	dash_charges = mini(maxi(dash_charges, 1), max_dash_charges())
	if want != max_hp:
		hp = clampi(hp + want - max_hp, 1, want)
		max_hp = want


## 0.28 Threadkeeper tripline: slowed on foot for a moment.
func trip(slow: float, time: float) -> void:
	trip_slow = slow
	trip_t = maxf(trip_t, time)


func move_speed() -> float:
	var s: float = float(Balance.PLAYER["speed"]) * (1.0 - trip_slow if trip_t > 0.0 else 1.0) * game.kit.n("speed_mult", 1.0) * game.aug.set_value("stride", "speed_mult", 1.0)
	if slingshot_t > 0.0 and game.aug.has("slingshot"):
		s *= game.aug.v("slingshot", "speed_mult")
	if tailwind_t > 0.0 and tailwind_stacks > 0 and game.aug.has("tailwind"):
		s *= 1.0 + game.aug.v("tailwind", "per_stack") * tailwind_stacks
	if wind_t > 0.0 and game.aug.has("second_wind"):
		s *= game.aug.v("second_wind", "speed_mult")
	if game.aug.has("average_enjoyer"):
		s *= game.aug.v("average_enjoyer", "mult")
	if game.aug.has("gigachad"):
		s *= game.aug.v("gigachad", "speed_mult")
	if game.aug.has("detour") and game.detour_stacks > 0:
		s *= 1.0 + game.aug.v("detour", "per_stack") * game.detour_stacks
	if game.aug.has("capacitor") and game.kit.static_full():
		s *= game.aug.v("capacitor", "speed_mult")   # 0.15
	if game.aug.has("trappers_stride"):
		s *= 1.0 + game.aug.v("trappers_stride", "speed") * game.trapper_stacks()   # 0.20
	if game.aug.has("faraday_suit") and game.cloak_t > 0.0:
		s *= game.aug.v("faraday_suit", "speed_mult")   # 0.20
	return s


func dash_cooldown() -> float:
	var base: float = float(Balance.PLAYER["dash_cooldown"])
	match game.kit.action():
		"bash": base = game.kit.n("bash_cooldown")
		"lantern": return game.kit.n("lantern_cd") * game.aug.set_value("stride", "dash_cd_mult", 1.0)
		"throw": return game.kit.n("toss_cd") * game.aug.set_value("stride", "dash_cd_mult", 1.0)
	return base * game.aug.set_value("stride", "dash_cd_mult", 1.0)


func max_dash_charges() -> int:
	var c: int = int(game.kit.n("dash_charges", 1.0))
	if game.aug.has("double_dash"):
		c = maxi(c, int(game.aug.v("double_dash", "charges")))
	return c


## Tailwind: a special was fired.
func on_special() -> void:
	if game.aug.has("tailwind"):
		tailwind_stacks += 1
		tailwind_t = game.aug.v("tailwind", "time")
	if game.aug.has("blink_relay"):
		dash_charges = max_dash_charges()
		dash_cd = 0.0
		blink_ready = true


func reset_wave() -> void:
	if airborne() or land_t < INF:
		vel = vel.limit_length(move_speed())
	_reset_hop()
	slingshot_t = 0.0
	trip_t = 0.0
	tailwind_t = 0.0
	tailwind_stacks = 0
	wind_t = 0.0
	blink_ready = false
	dash_charges = max_dash_charges()
	dash_cd = 0.0


func is_active() -> bool:
	return ko_t <= 0.0


func is_dashing() -> bool:
	return dash_t > 0.0


func airborne() -> bool:
	return air_t > 0.0


func can_stamp_keg() -> bool:
	return is_active() and (not airborne() or landed_this_step)


func can_be_hit() -> bool:
	if Balance.MODE == "stand":
		return false   # 0.39 Last Stand: the runner stands on the keep, out of reach
	return is_active() and iframe_t <= 0.0 and dash_t <= 0.0


## 0.39 Last Stand: the runner stands still on the keep and turns to look at the lens.
func stand_face(v: Vector2, delta: float) -> void:
	vel = Vector2.ZERO
	moving = false
	dash_t = 0.0
	ko_t = 0.0
	if v.length_squared() > 4.0:
		facing = v.normalized()
	step_anim += delta * 2.0
	_update_look(delta, Balance.PLAYER)
	queue_redraw()


func update(delta: float) -> void:
	var p: Dictionary = Balance.PLAYER
	landed_this_step = false
	iframe_t = maxf(0.0, iframe_t - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	if dash_cd <= 0.0 and dash_charges < max_dash_charges():
		dash_charges += 1
		if dash_charges < max_dash_charges():
			dash_cd = dash_cooldown()
	slingshot_t = maxf(0.0, slingshot_t - delta)
	trip_t = maxf(0.0, trip_t - delta)
	tailwind_t = maxf(0.0, tailwind_t - delta)
	wind_t = maxf(0.0, wind_t - delta)
	if tailwind_t <= 0.0:
		tailwind_stacks = 0
	hurt_flash = maxf(0.0, hurt_flash - delta)
	distance_moved = 0.0
	if ko_t > 0.0:
		ko_t -= delta
		if ko_t <= 0.0:
			position = Balance.CORE_POS + RESPAWN_OFFSET
			vel = Vector2.ZERO
			hp = max_hp
			iframe_t = 1.5
			if game.aug.has("second_wind"):
				dash_charges = max_dash_charges()   # 0.17 Second Wind
				dash_cd = 0.0
				wind_t = game.aug.v("second_wind", "time")
				game.fx.text(position + Vector2(0, -18), "SECOND WIND", Color("9ff0ff"), 8, 1.0)
			game.fx.ring(position, 4.0, 30.0, 0.4, Color("3ec1d3"))
		queue_redraw()
		return

	var input: Vector2 = game.get_move_input()
	if input.length() > 1.0:
		input = input.normalized()
	if input.length() > 0.1:
		facing = input.normalized()

	var fresh: bool = game.wants_jump()
	var held: bool = game.jump_held()
	# Keep the seeded route simulations on their established movement model.
	var classic: bool = game.bot_active and (game.bot_classic_movement or Bench.running) and not (fresh or held or airborne() or land_t < INF)
	if not classic:
		land_t += delta
		if fresh and airborne() and air_t <= float(p["timing_window"]):
			hop_buffered = true

	var act: String = game.kit.action()
	if act == "lantern":
		if game.wants_dash():
			game.kit.try_plant()   # 0.13 Lamplighter: the dash button plants a lantern
	elif act == "throw":
		if game.wants_dash():
			game.kit.try_toss()    # 0.32 Bracken: the dash button lobs a bouncing toadstool
	elif game.wants_dash() and dash_charges > 0 and dash_t <= 0.0:
		dash_dir = facing if input.length() < 0.1 else input.normalized()
		dash_t = dash_time()
		if act == "bash":
			game.kit.bash_start()
		if blink_ready:
			dash_t *= game.aug.v("blink_relay", "dash_mult")
			blink_ready = false
		dash_charges -= 1
		if dash_cd <= 0.0:
			dash_cd = dash_cooldown()
		bounced = false
		Sfx.play("dash", randf_range(0.9, 1.1))
		game.fx.puff(position, Color(1, 1, 1, 0.6))
		game.fx.dust(position + Vector2(0, 5), 5, 4.0)   # 0.15: dash kicks up dust
		game.aug.on_dash_start(position)

	var old_pos: Vector2 = position
	var walk: float = move_speed()
	var window: float = float(p["timing_window"])
	var was_in_air: bool = airborne()
	var dash_cancelled: bool = fresh and dash_t > 0.0 and not was_in_air
	if dash_cancelled:
		walk = _finish_dash(p)
		_start_hop(input, walk, p, 0.0)
	var dash_frame: bool = dash_t > 0.0
	if dash_frame:
		dash_t -= delta
		vel = dash_dir * dash_speed()
		trail.append(position)
		if trail.size() > 6:
			trail.pop_front()
	else:
		if not trail.is_empty():
			trail.pop_front()
		if was_in_air:
			_air_control(delta, input, walk, p)
		elif not dash_cancelled:
			if classic or land_t > window:
				hop_chain = 0
				hop_buffered = false
				var rate: float = float(p["accel"]) if input.length() > 0.1 else float(p["friction"])
				if not classic and land_t < INF and vel.length() > walk + 1.0:
					rate = float(p["ground_slow"])
				_ground_move(delta, input, walk, p, rate, classic)
			if fresh:
				_start_hop(input, walk, p, float(p["hop_bonus"]), land_t > window)
		if not classic:
			vel = vel.limit_length(walk * float(p["speed_cap"]))

	var step: Vector2 = vel * delta
	_cliff_state(delta, dash_frame)
	if cliff_move == "climb":
		step *= float(p.get("cliff_climb_mult", 1.0))
	elif cliff_move == "slide":
		step *= float(p.get("cliff_hop_mult", 1.0))
	position += step
	var blocked: bool = _resolve_collisions(airborne())
	over_tower = airborne() and _on_tower()
	# 0.27: a vault reaches the top at dash speed even when the dash runs out on the face (at most one face height
	# longer, and never when something like a tower by the ledge stops the runner)
	if dash_frame and cliff_move == "vault" and dash_t <= 0.0 and not blocked and _vault_extra < cliff_fall / maxf(1.0, dash_speed()):
		_vault_extra += delta
		dash_t = 0.0001
	elif cliff_move != "vault":
		_vault_extra = 0.0
	if blocked and dash_t > 0.0 and game.aug.on_dash_blocked():
		bounced = true
		dash_dir = -dash_dir
		dash_t = float(p["dash_time"]) * float(Balance.AUGMENTS["ricochet_dash"]["bounce_time_frac"])
		vel = dash_dir * float(p["dash_speed"])
	elif not classic and blocked:
		dash_t = 0.0
		vel = vel.limit_length(walk * float(p["bump_keep"]))
		hop_chain = 0
	elif not classic and dash_frame and dash_t <= 0.0:
		walk = _finish_dash(p)
	if was_in_air:
		air_t = maxf(0.0, air_t - delta)
		if air_t <= 0.0 and over_tower and _roof_t < float(p.get("hop_tower_hang", 0.0)):
			_roof_t += delta
			air_t = 0.0001   # 0.37: still over a roof: glide on until clear
		elif air_t <= 0.0:
			over_tower = false
			_roof_t = 0.0
			landed_this_step = true
			land_t = 0.0
			Sfx.play("hop_land", _hop_rng.randf_range(float(p["hop_pitch_min"]), float(p["hop_pitch_max"])))
			game.fx.dust(position + Vector2(0, 4), int(p["hop_dust_count"]), 3.0, Color(0.86, 0.8, 0.7, 0.4), 2.0, _hop_rng)
	if not classic and dash_t <= 0.0 and not airborne() and land_t <= window:
		if hop_buffered or (fresh and dash_frame):
			_start_hop(input, walk, p, float(p["hop_bonus"]))
		elif held and bool(p["auto_hop"]) and land_t == 0.0:
			_start_hop(input, walk, p, float(p["auto_bonus"]))
	distance_moved = position.distance_to(old_pos)
	if dash_t <= 0.0 and (_was_dashing if classic else dash_frame and blocked):
		_start_slingshot()
	_was_dashing = dash_t > 0.0
	moving = vel.length() > 10.0
	var hv: float = float(game.kit.def.get("hover_height", 0.0))
	if hv > 0.0:
		var want: float = hv if (moving or dash_t > 0.0) and cliff_move == "" else 0.0
		hover_h = move_toward(hover_h, want, float(game.kit.def.get("hover_rate", 20.0)) * delta)
	if moving:
		step_anim += delta * 12.0
		# 0.15: footstep puffs, a little more often while dashing
		dust_t -= delta
		if dust_t <= 0.0 and not airborne() and not landed_this_step:
			dust_t = 0.06 if dash_t > 0.0 else 0.2
			game.fx.dust(position + Vector2(randf_range(-2, 2), 5), 1, 1.5, Color(0.86, 0.8, 0.7, 0.4 if dash_t <= 0.0 else 0.55), 2.0)
	_update_look(delta, p)
	_update_speed_trail(walk, p, classic)
	queue_redraw()


func _reset_hop() -> void:
	air_t = 0.0
	_roof_t = 0.0
	over_tower = false
	land_t = INF
	hop_buffered = false
	hop_chain = 0
	landed_this_step = false
	speed_trail.clear()


func _finish_dash(p: Dictionary) -> float:
	dash_t = 0.0
	_start_slingshot()
	var walk: float = move_speed()
	vel = dash_dir * walk * minf(float(p["dash_carry"]), float(p["speed_cap"]))
	if not airborne():
		land_t = 0.0
	return walk


func _start_slingshot() -> void:
	if game.aug.has("slingshot"):
		slingshot_t = game.aug.v("slingshot", "time")


func _start_hop(input: Vector2, walk: float, p: Dictionary, bonus: float, late: bool = false) -> void:
	var speed: float = vel.length()
	var has_input: bool = input.length() > 0.1
	var direction: Vector2 = vel.normalized() if speed > 1.0 else facing
	var cap: float = walk * float(p["speed_cap"])
	if late or land_t > float(p["timing_window"]) or speed <= 1.0:
		hop_chain = 0
		speed = walk if has_input else minf(speed, walk)
		if has_input:
			direction = input.normalized()
	else:
		hop_chain += 1
		var soft: float = walk * float(p["soft_cap"])
		if speed > soft:
			bonus *= clampf((cap - speed) / maxf(1.0, cap - soft), 0.0, 1.0)
		speed *= 1.0 + bonus
	vel = direction * minf(speed, cap)
	air_t = float(p["hop_time"])
	_roof_t = 0.0
	land_t = INF
	hop_buffered = false
	Sfx.play("hop", _hop_rng.randf_range(float(p["hop_pitch_min"]), float(p["hop_pitch_max"])))


func _air_control(delta: float, input: Vector2, walk: float, p: Dictionary) -> void:
	if input.length() < 0.1:
		return
	var speed: float = vel.length()
	if speed < walk * 0.98:
		vel = vel.move_toward(input.normalized() * walk, float(p["air_accel"]) * delta)
		return
	var angle: float = vel.angle()
	var diff: float = wrapf(input.angle() - angle, -PI, PI)
	if absf(diff) > deg_to_rad(float(p["air_brake_angle"])):
		vel = vel.normalized() * maxf(walk, speed - float(p["air_brake"]) * delta)
		return
	var max_turn: float = float(p["air_turn"]) * delta
	var turn: float = clampf(diff, -max_turn, max_turn)
	speed *= maxf(0.0, 1.0 - float(p["turn_cost"]) * absf(turn))
	vel = Vector2.from_angle(angle + turn) * maxf(speed, walk)


## 0.38 smooth 360 movement (jan): on the ground the runner steers round instead of cutting the corner. The heading
## turns toward the stick / keys at steer_turn rad/s while the speed eases to the target, so a keyboard turn is a short
## curve with no speed dip; a sharp reversal (past steer_reverse_angle) still plants and pushes off. Seeded bot runs
## keep the old model (classic).
func _ground_move(delta: float, input: Vector2, walk: float, p: Dictionary, rate: float, classic: bool) -> void:
	var want: Vector2 = input * walk
	var speed: float = vel.length()
	if classic or old_movement or not bool(p.get("smooth_move", false)) or input.length() <= 0.1 or speed < float(p["steer_min_speed"]):
		vel = vel.move_toward(want, rate * delta)
		return
	var diff: float = wrapf(want.angle() - vel.angle(), -PI, PI)
	if absf(diff) > deg_to_rad(float(p["steer_reverse_angle"])):
		vel = vel.move_toward(want, rate * delta)
		return
	var max_turn: float = float(p["steer_turn"]) * delta
	speed = move_toward(speed, want.length(), rate * delta)
	vel = Vector2.from_angle(vel.angle() + clampf(diff, -max_turn, max_turn)) * speed


func _hop_height() -> float:
	if not airborne():
		return 0.0
	var progress: float = 1.0 - air_t / float(Balance.PLAYER["hop_time"])
	var h: float = 4.0 * progress * (1.0 - progress) * float(Balance.PLAYER["hop_height"])
	if over_tower:
		h = maxf(h, float(Balance.PLAYER.get("hop_roof_lift", 0.0)))   # 0.37: skims the roof, never sinks into it
	return h


func _update_look(delta: float, p: Dictionary) -> void:
	var threshold: float = float(p["look_move_min"])
	var target: float = (vel if vel.length_squared() > threshold * threshold else facing).angle()
	var turn: float = float(p["look_turn"]) * delta
	if is_dashing():
		turn *= float(p["look_dash_mult"])
	var diff: float = wrapf(target - look_ang, -PI, PI)
	look_ang = wrapf(look_ang + clampf(diff, -turn, turn), -PI, PI)
	# 0.38: 16 views (sector 0 = right, clockwise; the runner atlases hold 9, the west half is mirrored)
	var n: int = look_sectors()
	var sector_width: float = TAU / float(n)
	var sticky: float = sector_width * 0.5 + deg_to_rad(float(p["look_sticky"]))
	if absf(wrapf(look_ang - float(look_sector) * sector_width, -PI, PI)) > sticky:
		look_sector = posmod(roundi(look_ang / sector_width), n)
	var lx: float = cos(float(look_sector) * sector_width)
	if absf(lx) > 0.01:
		look_flip = lx < 0.0


func look_sectors() -> int:
	return 8 if old_movement else int(Balance.PLAYER.get("look_sectors", 8))


func _look_frame(kind: String, frame: float) -> String:
	var sector_direction: Vector2 = Vector2.from_angle(float(look_sector) * TAU / float(look_sectors()))
	return String(Art.dir_frame(kind, frame, sector_direction)[0])


func _update_speed_trail(walk: float, p: Dictionary, classic: bool) -> void:
	if not classic and vel.length() > walk * float(p["hop_trail_threshold"]):
		speed_trail.append({"pos": position + Vector2(0, 4.0 - hover_h - _hop_height()), "key": _runner_frame(), "flip": look_flip})
		if speed_trail.size() > int(p["hop_trail_frames"]):
			speed_trail.pop_front()
	elif not speed_trail.is_empty():
		speed_trail.pop_front()


## 0.27: which cliff move the runner is doing at its position (none off the faces), with the dust when one starts or
## ends. The speed change itself is applied by update() (Balance.PLAYER cliff_climb_mult / cliff_hop_mult).
func _cliff_state(delta: float, dashing: bool) -> void:
	var c: Vector2 = Balance.cliff_at(position)
	var prev: String = cliff_move
	cliff_after_t = maxf(0.0, cliff_after_t - delta)
	cliff_move = ""
	if c.x >= 0.0:
		cliff_h = c.x
		cliff_fall = c.y
		if dashing:
			if dash_dir.y < -0.35:
				cliff_move = "vault"
		elif vel.y < -10.0 and -vel.y >= absf(vel.x) * 0.5:
			cliff_move = "vault" if airborne() else "climb"
		elif vel.y > 10.0 and vel.y >= absf(vel.x) * 0.5:
			cliff_move = "slide"
		elif vel.length() < 10.0 and (prev == "climb" or prev == "slide"):
			cliff_move = prev        # stopped on the face: keep hanging / sliding pose
	if cliff_move == prev:
		cliff_anim += delta
		if cliff_move == "slide":
			_cliff_dust_t -= delta
			if _cliff_dust_t <= 0.0:
				_cliff_dust_t = 0.03
				game.fx.dust(position + Vector2(randf_range(-3, 3), 3), 1, 2.0, Color(0.86, 0.8, 0.7, 0.6), 3.0)
		return
	cliff_anim = 0.0
	if prev == "" and cliff_move == "climb":
		game.fx.dust(position + Vector2(0, 4), 3, 4.0)      # the jump off the ground
	elif prev == "climb" and cliff_move == "" and c.x < 0.0:
		game.fx.dust(position + Vector2(0, 3), 4, 5.0)      # over the lip
	elif prev == "slide" and cliff_move == "" and c.x < 0.0 and vel.y > 0.0:
		cliff_after = "skid"
		cliff_after_t = float(Balance.PLAYER.get("cliff_skid_time", 0.09))
		game.fx.dust_ring(position + Vector2(0, 4), 5.0, 6)
	elif prev == "vault" and cliff_move == "" and c.x < 0.0:
		cliff_after = "land"
		cliff_after_t = 0.06
		game.fx.dust(position + Vector2(0, 3), 4, 5.0)


## 0.27: jump-and-mantle timing: how high the runner looks for a real height h (0..1) on the face. Looks only.
static func mantle_look(h: float) -> float:
	if h < 0.1:
		return 0.0
	if h < 0.32:
		return 0.6 * sin((h - 0.1) / 0.22 * PI * 0.5)
	if h < 0.5:
		return 0.6 + 0.04 * (h - 0.32) / 0.18
	if h < 0.68:
		return 0.64 + 0.22 * (h - 0.5) / 0.18
	return minf(1.0, 0.86 + 0.14 * (h - 0.68) / 0.22)


## 0.27: the cliff-move frame (key in the <runner>_cliff strip) and the feet offset, or "" when walking normally.
func _cliff_frame() -> Array:
	var ck: String = sprite_key + "_cliff"
	if not Art.hd2.has(ck):
		return ["", Vector2.ZERO]
	match cliff_move:
		"climb":
			var f: int = 0
			for i in [0.1, 0.32, 0.5, 0.68, 0.84]:
				if cliff_h >= float(i):
					f += 1
			return ["%s@%d" % [ck, f], Vector2(0, -(mantle_look(cliff_h) - cliff_h) * cliff_fall)]
		"slide":
			return ["%s@%d" % [ck, 6 + int(cliff_anim / 0.04) % 2], Vector2.ZERO]
		"vault":
			return ["%s@%d" % [ck, 9 if cliff_h < 0.5 else 10], Vector2.ZERO]
	if cliff_after_t > 0.0 and not (cliff_after == "skid" and dash_t > 0.0):
		return ["%s@%d" % [ck, 8 if cliff_after == "skid" else 11], Vector2.ZERO]
	return ["", Vector2.ZERO]


## Pushes the player out of towers, the core and the arena edge. Returns true if anything blocked.
func dash_time() -> float:
	return game.kit.n("bash_time") if game.kit.action() == "bash" else float(Balance.PLAYER["dash_time"])


func dash_speed() -> float:
	return game.kit.n("bash_speed") if game.kit.action() == "bash" else float(Balance.PLAYER["dash_speed"])


## 0.37 (jan): in the air (a hop) towers do not block; the core and the arena edge still do.
func _resolve_collisions(skip_towers: bool = false) -> bool:
	var r: float = radius
	var blocked: bool = false
	if not skip_towers:
		for t: Tower in game.towers:
			blocked = _push_out(t.position, Balance.TOWER_RADIUS + r) or blocked
	blocked = _push_out(Balance.CORE_POS, Balance.CORE_RADIUS + r) or blocked
	var before: Vector2 = position
	position.x = clampf(position.x, r + 2.0, Balance.ARENA.x - r - 2.0)
	position.y = clampf(position.y, Balance.PLAY_TOP + r, Balance.PLAY_BOTTOM - r)
	return blocked or before != position


## 0.37: the runner's body overlaps a tower (it would be pushed out on the ground).
func _on_tower() -> bool:
	var md: float = Balance.TOWER_RADIUS + radius
	for t: Tower in game.towers:
		if position.distance_squared_to(t.position) < md * md:
			return true
	return false


func _push_out(center: Vector2, min_dist: float) -> bool:
	var d: Vector2 = position - center
	var l: float = d.length()
	if l >= min_dist:
		return false
	if l < min_dist:
		if l < 0.01:
			d = Vector2.DOWN
			l = 0.01
		position = center + d / l * min_dist
		# kill velocity into the obstacle so sliding feels clean
		var n: Vector2 = d / l
		var into: float = vel.dot(n)
		if into < 0.0:
			vel -= n * into
	return true


func hurt(amount: int, from: Vector2) -> void:
	if not can_be_hit():
		return
	hp -= amount
	iframe_t = float(Balance.PLAYER["iframes"]) + (game.aug.v("iron_shins", "iframes_add") if game.aug.has("iron_shins") else 0.0)
	hurt_flash = 0.25
	var dir: Vector2 = (position - from).normalized()
	vel = dir * float(Balance.PLAYER["knockback"])
	hop_chain = 0
	hop_buffered = false
	land_t = INF
	game.on_player_hurt()
	if hp <= 0:
		_reset_hop()
		ko_t = float(Balance.PLAYER["ko_time"])
		game.on_player_ko()


func _draw() -> void:
	Prof.begin(&"draw runner")
	_draw_body()
	Prof.end(&"draw runner")


func _runner_frame() -> String:
	if Balance.MODE == "stand" and Art.hd2.has(sprite_key + "_ls"):
		# 0.41 Last Stand: the hi-bit runner on the keep: a still pose, the attack when its shot fires
		var ls: String = sprite_key + "_ls"
		var dirv: Vector2 = Vector2.from_angle(float(look_sector) * TAU / float(look_sectors()))
		var tu: Tower = game.stand.turret if game.stand != null else null
		if tu != null:
			var ft: float = minf(tu.fire_t, tu.swing_t)
			if ft < 0.45:
				var af: Array = Art.atk_frame(ls, 0.45 + ft / 0.45 * 0.55, dirv)
				if not af.is_empty():
					return String(af[0])
		return String(Art.dir_frame(ls, 0.0, dirv)[0])
	if is_dashing():
		return _look_frame(sprite_key + "_dash", (1.0 - dash_t / maxf(0.01, dash_time())) * 2.0)
	if airborne():
		return _look_frame(sprite_key, 1.0)
	if moving:
		return _look_frame(sprite_key, step_anim * 0.85)
	if hover_h < 0.6 and Art.hd2.has(sprite_key + "_idle"):
		return _look_frame(sprite_key + "_idle", 0.0)
	return _look_frame(sprite_key, 0.0)


func _draw_body() -> void:
	if ko_t > 0.0:
		_draw_knocked_out()
		return
	var p: Dictionary = Balance.PLAYER
	var chad: float = game.aug.v("gigachad", "scale") if game.aug.has("gigachad") else 1.0
	for i in speed_trail.size():
		var ghost: Dictionary = speed_trail[i]
		var alpha: float = float(i + 1) / float(speed_trail.size() + 1) * float(p["hop_trail_alpha"])
		Art.draw_at_foot(self, String(ghost["key"]), (ghost["pos"] as Vector2) - position, false, bool(ghost["flip"]), Color(0.72, 0.94, 1.0, alpha), chad)
	if speed_trail.is_empty():
		for i in trail.size():
			var a: float = float(i + 1) / float(trail.size() + 1) * 0.4
			draw_circle(trail[i] - position, 4.0, Color(0.6, 0.95, 1.0, a))
	var hop_lift: float = _hop_height()
	if Balance.MODE == "stand" and game.stand != null:
		hop_lift += game.stand.deck_lift()   # 0.39 Last Stand: on top of the keep (no ground shadow)
	# shadow (none on a cliff face: the runner is up against the rock)
	if Balance.MODE != "stand" and (cliff_move == "" or airborne()):
		var shadow_scale: float = 1.0 - float(p["hop_shadow_shrink"]) * hop_lift / float(p["hop_height"])
		draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45) * shadow_scale)
		draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var blink: bool = iframe_t > 0.0 and fmod(iframe_t * 16.0, 2.0) > 1.0
	if blink:
		return
	# 0.32 Rook hovers while she moves or dashes and lands when she stands still
	var lift: float = hop_lift + hover_h + (sin(step_anim * 0.9) * float(game.kit.def.get("hover_bob", 0.0)) if hover_h > 0.5 else 0.0)
	if not airborne():
		var cf: Array = _cliff_frame()
		if String(cf[0]) != "":
			Art.draw_at_foot(self, String(cf[0]), Vector2(0, 4) + (cf[1] as Vector2), hurt_flash > 0.15, false, Color.WHITE, chad)
			return
	var frame: String = _runner_frame()
	if Art.hd2.has(sprite_key):
		Art.draw_at_foot(self, frame, Vector2(0, 4 - lift), hurt_flash > 0.15, look_flip, Color.WHITE, chad)
		return
	Art.draw_sprite(self, frame, Vector2(0, -6.0 * chad - lift), hurt_flash > 0.15, look_flip, Color.WHITE, Art.WORLD * chad)


## 0.15: the runner lies where they fell (tipped over, greyed, small stars), and a countdown
## ring at the respawn spot by the core shows when they are back.
func _draw_knocked_out() -> void:
	var total: float = maxf(0.01, float(Balance.PLAYER["ko_time"]))
	var k: float = clampf(1.0 - ko_t / total, 0.0, 1.0)
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(0, 2), PI * 0.5 * (-1.0 if look_flip else 1.0), Vector2.ONE)
	Art.draw_sprite(self, _look_frame(sprite_key, 0.0), Vector2(0, -2), false, look_flip, Color(0.62, 0.6, 0.68, 0.85), Art.WORLD)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var anim: float = float(Time.get_ticks_msec()) / 1000.0
	for i in 3:
		var a: float = anim * 4.0 + i * TAU / 3.0
		draw_rect(Rect2(Vector2(cos(a) * 7.0, -10.0 + sin(a) * 2.0) - Vector2(1, 1), Vector2(2, 2)), Color("ffe066"))
	# respawn ring
	var rp: Vector2 = Balance.CORE_POS + RESPAWN_OFFSET - position
	draw_circle(rp, 10.0, Color(0.05, 0.03, 0.06, 0.55))
	draw_arc(rp, 10.0, 0.0, TAU, 32, Color(0.24, 0.76, 0.83, 0.35), 2.0)
	draw_arc(rp, 10.0, -PI / 2.0, -PI / 2.0 + TAU * k, 32, Color("3ec1d3"), 2.0)
	Fx.outlined(self, rp + Vector2(0, 4), "%d" % ceili(ko_t), 9, Color("9ff0ff"), 1.0)
