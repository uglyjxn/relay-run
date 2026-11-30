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
var trail: Array[Vector2] = []
var bounced: bool = false        # Ricochet Dash: this dash already rebounded
var distance_moved: float = 0.0   # distance this frame, read by upgrades

var radius: float:
	get: return float(Balance.PLAYER["radius"])


func setup(g: Game) -> void:
	game = g
	max_hp = int(Balance.PLAYER["hp"])
	hp = max_hp
	position = Balance.CORE_POS + Vector2(0, 34)
	z_index = 3


## Re-read stats that augments change (extra hearts).
func refresh_stats() -> void:
	var want: int = int(Balance.PLAYER["hp"])
	if game.aug.has("second_wind"):
		want += int(game.aug.v("second_wind", "hearts"))
	if want != max_hp:
		hp += want - max_hp
		max_hp = want


func move_speed() -> float:
	return float(Balance.PLAYER["speed"]) * game.aug.set_value("stride", "speed_mult", 1.0)


func dash_cooldown() -> float:
	return float(Balance.PLAYER["dash_cooldown"]) * game.aug.set_value("stride", "dash_cd_mult", 1.0)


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
	hurt_flash = maxf(0.0, hurt_flash - delta)
	distance_moved = 0.0
	if ko_t > 0.0:
		ko_t -= delta
		if ko_t <= 0.0:
			position = Balance.CORE_POS + Vector2(0, 34)
			vel = Vector2.ZERO
			hp = max_hp
			iframe_t = 1.5
			game.fx.ring(position, 4.0, 30.0, 0.4, Color("3ec1d3"))
		queue_redraw()
		return

	var input: Vector2 = game.get_move_input()
	if input.length() > 1.0:
		input = input.normalized()
	if input.length() > 0.1:
		facing = input.normalized()

	if game.wants_dash() and dash_cd <= 0.0 and dash_t <= 0.0:
		dash_dir = facing if input.length() < 0.1 else input.normalized()
		dash_t = float(p["dash_time"])
		dash_cd = dash_cooldown()
		bounced = false
		Sfx.play("dash", randf_range(0.9, 1.1))
		game.fx.puff(position, Color(1, 1, 1, 0.6))
		game.aug.on_dash_start(position)

	var old_pos: Vector2 = position
	if dash_t > 0.0:
		dash_t -= delta
		vel = dash_dir * float(p["dash_speed"])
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
	if vel.length() > 10.0:
		step_anim += delta * 12.0
	queue_redraw()


## Pushes the player out of towers, the core and the arena edge. Returns true if anything blocked.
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
	iframe_t = float(Balance.PLAYER["iframes"])
	hurt_flash = 0.25
	var dir: Vector2 = (position - from).normalized()
	vel = dir * float(Balance.PLAYER["knockback"])
	game.on_player_hurt()
	if hp <= 0:
		ko_t = float(Balance.PLAYER["ko_time"])
		game.on_player_ko()


func _draw() -> void:
	if ko_t > 0.0:
		# ghost marker at the core showing the respawn countdown
		return
	for i in trail.size():
		var a: float = float(i + 1) / float(trail.size() + 1) * 0.4
		draw_circle(trail[i] - position, 4.0, Color(0.6, 0.95, 1.0, a))
	# shadow
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bob: float = -1.0 if fmod(step_anim, 2.0) > 1.0 else 0.0
	var blink: bool = iframe_t > 0.0 and fmod(iframe_t * 16.0, 2.0) > 1.0
	if blink:
		return
	Art.draw_sprite(self, "player", Vector2(0, bob * 2.0 - 6.0), hurt_flash > 0.15, facing.x < -0.1, Color.WHITE, Art.WORLD)
