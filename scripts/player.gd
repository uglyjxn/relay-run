class_name Player
extends Node2D
## The runner. Moves with WASD, dashes, and triggers tower specials by entering zones.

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
var bounced: bool = false        # Ricochet Dash: this dash already rebounded
var distance_moved: float = 0.0   # distance this frame, read by upgrades
var dash_charges: int = 1         # Double Dash: dashes stored
var slingshot_t: float = 0.0      # Slingshot: speed boost after a dash
var tailwind_t: float = 0.0       # Tailwind: speed boost after specials
var tailwind_stacks: int = 0
var wind_t: float = 0.0           # 0.17 Second Wind: speed boost after getting back up
var blink_ready: bool = false     # Blink Relay: the next dash goes further
var _was_dashing: bool = false
var ko_pos: Vector2 = Vector2.ZERO   # 0.15: where the runner went down
var dust_t: float = 0.0               # 0.15: footstep dust timer
const RESPAWN_OFFSET := Vector2(0, 34)
var sprite_key: String = "player"   # 0.13: the picked runner's sprite (kestrel, lamplighter, warden)

var radius: float:
	get: return float(Balance.PLAYER["radius"])


func setup(g: Game) -> void:
	game = g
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


func move_speed() -> float:
	var s: float = float(Balance.PLAYER["speed"]) * game.kit.n("speed_mult", 1.0) * game.aug.set_value("stride", "speed_mult", 1.0)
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
	slingshot_t = 0.0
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


func can_be_hit() -> bool:
	return is_active() and iframe_t <= 0.0 and dash_t <= 0.0


func update(delta: float) -> void:
	var p: Dictionary = Balance.PLAYER
	iframe_t = maxf(0.0, iframe_t - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	if dash_cd <= 0.0 and dash_charges < max_dash_charges():
		dash_charges += 1
		if dash_charges < max_dash_charges():
			dash_cd = dash_cooldown()
	slingshot_t = maxf(0.0, slingshot_t - delta)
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

	var act: String = game.kit.action()
	if act == "lantern":
		if game.wants_dash():
			game.kit.try_plant()   # 0.13 Lamplighter: the dash button plants a lantern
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
	if dash_t > 0.0:
		dash_t -= delta
		vel = dash_dir * dash_speed()
		trail.append(position)
		if trail.size() > 6:
			trail.pop_front()
	else:
		if not trail.is_empty():
			trail.pop_front()
		var target: Vector2 = input * move_speed()
		var rate: float = float(p["accel"]) if input.length() > 0.1 else float(p["friction"])
		vel = vel.move_toward(target, rate * delta)

	position += vel * delta
	var blocked: bool = _resolve_collisions()
	if blocked and dash_t > 0.0 and game.aug.on_dash_blocked():
		bounced = true
		dash_dir = -dash_dir
		dash_t = float(p["dash_time"]) * float(Balance.AUGMENTS["ricochet_dash"]["bounce_time_frac"])
		vel = dash_dir * float(p["dash_speed"])
	distance_moved = position.distance_to(old_pos)
	if _was_dashing and dash_t <= 0.0 and game.aug.has("slingshot"):
		slingshot_t = game.aug.v("slingshot", "time")
	_was_dashing = dash_t > 0.0
	moving = vel.length() > 10.0
	if moving:
		step_anim += delta * 12.0
		# 0.15: footstep puffs, a little more often while dashing
		dust_t -= delta
		if dust_t <= 0.0:
			dust_t = 0.06 if dash_t > 0.0 else 0.2
			game.fx.dust(position + Vector2(randf_range(-2, 2), 5), 1, 1.5, Color(0.86, 0.8, 0.7, 0.4 if dash_t <= 0.0 else 0.55), 2.0)
	queue_redraw()


## Pushes the player out of towers, the core and the arena edge. Returns true if anything blocked.
func dash_time() -> float:
	return game.kit.n("bash_time") if game.kit.action() == "bash" else float(Balance.PLAYER["dash_time"])


func dash_speed() -> float:
	return game.kit.n("bash_speed") if game.kit.action() == "bash" else float(Balance.PLAYER["dash_speed"])


func _resolve_collisions() -> bool:
	var r: float = radius
	var blocked: bool = false
	for t: Tower in game.towers:
		blocked = _push_out(t.position, Balance.TOWER_RADIUS + r) or blocked
	blocked = _push_out(Balance.CORE_POS, Balance.CORE_RADIUS + r) or blocked
	var before: Vector2 = position
	position.x = clampf(position.x, r + 2.0, Balance.ARENA.x - r - 2.0)
	position.y = clampf(position.y, Balance.PLAY_TOP + r, Balance.PLAY_BOTTOM - r)
	return blocked or before != position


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
	game.on_player_hurt()
	if hp <= 0:
		ko_t = float(Balance.PLAYER["ko_time"])
		game.on_player_ko()


func _draw() -> void:
	Prof.begin(&"draw runner")
	_draw_body()
	Prof.end(&"draw runner")


func _draw_body() -> void:
	if ko_t > 0.0:
		_draw_knocked_out()
		return
	for i in trail.size():
		var a: float = float(i + 1) / float(trail.size() + 1) * 0.4
		draw_circle(trail[i] - position, 4.0, Color(0.6, 0.95, 1.0, a))
	# shadow
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bob: float = 0.0
	# 0.6: run cycle while moving, dash lean while dashing, still frame when standing
	var pkey: String = sprite_key
	if dash_t > 0.0:
		pkey = Art.frame(sprite_key + "_dash", (1.0 - dash_t / maxf(0.01, dash_time())) * 2.0)
	elif moving:
		pkey = Art.frame(sprite_key, step_anim * 0.85)
	var blink: bool = iframe_t > 0.0 and fmod(iframe_t * 16.0, 2.0) > 1.0
	if blink:
		return
	var chad: float = game.aug.v("gigachad", "scale") if game.aug.has("gigachad") else 1.0
	if Art.hd2.has(sprite_key):
		# 0.24 style-B art: a view per facing, drawn by the feet (they stand on the shadow)
		var df: Array
		if dash_t > 0.0:
			df = Art.dir_frame(sprite_key + "_dash", (1.0 - dash_t / maxf(0.01, dash_time())) * 2.0, facing)
		elif moving:
			df = Art.dir_frame(sprite_key, step_anim * 0.85, facing)
		else:
			df = Art.dir_frame(sprite_key, 0.0, facing)
		Art.draw_at_foot(self, df[0], Vector2(0, 4), hurt_flash > 0.15, df[1], Color.WHITE, chad)
		return
	Art.draw_sprite(self, pkey, Vector2(0, (bob * 2.0 - 6.0) * chad), hurt_flash > 0.15, facing.x < -0.1, Color.WHITE, Art.WORLD * chad)


## 0.15: the runner lies where they fell (tipped over, greyed, small stars), and a countdown
## ring at the respawn spot by the core shows when they are back.
func _draw_knocked_out() -> void:
	var total: float = maxf(0.01, float(Balance.PLAYER["ko_time"]))
	var k: float = clampf(1.0 - ko_t / total, 0.0, 1.0)
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(0, 2), PI * 0.5 * (-1.0 if facing.x < 0.0 else 1.0), Vector2.ONE)
	Art.draw_sprite(self, sprite_key, Vector2(0, -2), false, facing.x < -0.1, Color(0.62, 0.6, 0.68, 0.85), Art.WORLD)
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
