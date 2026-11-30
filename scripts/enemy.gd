class_name Enemy
extends Node2D
## Lane enemies (grunt, heavy) walk a fixed lane and attack the core.
## Hunters chase the player and fall back to the core while the player is knocked out.

var game: Game
var kind: String = "grunt"
var def: Dictionary = {}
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
var lunge_state: int = 0      # 0 chase, 1 windup, 2 lunging
var lunge_t: float = 0.0
var lunge_cd: float = 1.0
var lunge_dir: Vector2 = Vector2.ZERO

static var _next_uid: int = 1


func setup(g: Game, k: String, lane_index: int, spawn_pos: Vector2) -> void:
	game = g
	kind = k
	def = Balance.ENEMIES[k]
	max_hp = float(def["hp"])
	hp = max_hp
	lane = lane_index
	uid = _next_uid
	_next_uid += 1
	z_index = 2
	anim = randf() * 10.0
	if is_hunter():
		position = spawn_pos
	else:
		path = Balance.LANES[lane]
		position = path[0]
		path_i = 1


var radius: float:
	get: return float(def["radius"])


func is_hunter() -> bool:
	return String(def["role"]) == "hunter"


func is_marked() -> bool:
	return mark_t > 0.0


func update(delta: float) -> void:
	anim += delta
	flash_t = maxf(0.0, flash_t - delta)
	trail_cd = maxf(0.0, trail_cd - delta)
	line_cd = maxf(0.0, line_cd - delta)
	mark_t = maxf(0.0, mark_t - delta)
	attack_anim = maxf(0.0, attack_anim - delta)
	if slow_t > 0.0:
		slow_t -= delta
	else:
		slow_amt = 0.0
	if stun_t > 0.0:
		stun_t -= delta
		lunge_state = 0
		queue_redraw()
		return
	var speed: float = float(def["speed"]) * (1.0 - slow_amt)
	if is_hunter():
		_update_hunter(delta, speed)
	else:
		_update_lane(delta, speed)
	queue_redraw()


func _update_lane(delta: float, speed: float) -> void:
	if at_core:
		_attack_core(delta)
		return
	var step: float = speed * delta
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


func _update_hunter(delta: float, speed: float) -> void:
	var p: Player = game.player
	var target: Vector2 = p.position if p.is_active() else Balance.CORE_POS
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
		_hunter_contact(p)
		return
	if lunge_state == 2:
		lunge_t -= delta
		vel = lunge_dir * float(def["lunge_speed"]) * (1.0 - slow_amt * 0.5)
		position += vel * delta
		_hunter_push()
		_hunter_contact(p)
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
	_hunter_contact(p)


func _hunter_push() -> void:
	# hunters slide around towers and the core
	for t: Tower in game.towers:
		_push_out(t.position, Balance.TOWER_RADIUS + radius)
	_push_out(Balance.CORE_POS, Balance.CORE_RADIUS + radius)
	position.x = clampf(position.x, -20.0, Balance.ARENA.x + 20.0)
	position.y = clampf(position.y, 0.0, Balance.ARENA.y + 10.0)


func _hunter_contact(p: Player) -> void:
	if p.can_be_hit() and position.distance_to(p.position) < radius + p.radius + 1.0:
		if game.aug.try_shoulder_check(self):
			return
		p.hurt(int(def.get("touch", 1)), position)
		vel = (position - p.position).normalized() * 90.0
		if lunge_state == 2:
			lunge_state = 0
			lunge_cd = float(def["lunge_cd"])


func _push_out(center: Vector2, min_dist: float) -> void:
	var d: Vector2 = position - center
	var l: float = d.length()
	if l < min_dist and l > 0.01:
		position = center + d / l * min_dist


func _attack_core(delta: float) -> void:
	game.damage_core(float(def["core_dps"]) * delta, kind)
	if attack_anim <= 0.0:
		attack_anim = 0.5


func _draw() -> void:
	var r: float = radius
	draw_set_transform(Vector2(0, r * 0.7), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if mark_t > 0.0:
		# pulsing magenta reticle: "this one takes bonus damage from the next special"
		var pr: float = r + 4.0 + sin(anim * 10.0) * 1.0
		draw_arc(Vector2.ZERO, pr, 0.0, TAU, 16, Color("ff4fd8"), 1.5)
		for i in 4:
			var a: float = i * TAU / 4.0 + anim * 2.0
			draw_line(Vector2.from_angle(a) * (pr - 2.0), Vector2.from_angle(a) * (pr + 3.0), Color("ff4fd8"), 1.5)
	var off: Vector2 = Vector2.ZERO
	if attack_anim > 0.25:
		off = (Balance.CORE_POS - position).normalized() * 2.0
	var bob: float = -1.0 if fmod(anim * 6.0, 2.0) > 1.0 else 0.0
	var mod: Color = Color.WHITE
	if slow_amt > 0.0:
		mod = Color(0.75, 0.85, 1.25)
	if stun_t > 0.0:
		mod = Color(1.3, 1.3, 0.6)
	var flashing: bool = flash_t > 0.0
	if lunge_state == 1:
		flashing = fmod(lunge_t * 14.0, 2.0) > 1.0
		off += Vector2(randf_range(-1, 1), 0)
		Hud.text(self, Vector2(0, -Art.height(kind) * 0.5 - 6), "!", 12, Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER)
		var aim: Vector2 = (game.player.position - position).normalized()
		draw_line(aim * 8.0, aim * 30.0, Color(1, 0.3, 0.3, 0.5), 1.0)
	if lunge_state == 2:
		draw_line(Vector2.ZERO, -vel.normalized() * 10.0, Color(0.6, 1.0, 0.5, 0.5), 3.0)
	Art.draw_sprite(self, kind, off + Vector2(0, bob * 2.0 - 3.0), flashing, vel.x < -1.0, mod, Art.WORLD)
	if stun_t > 0.0:
		for i in 3:
			var a: float = anim * 6.0 + i * TAU / 3.0
			draw_rect(Rect2(Vector2(cos(a) * 6.0, -Art.height(kind) * 0.5 - 4.0 + sin(a) * 2.0) - Vector2(1, 1), Vector2(2, 2)), Color("ffe066"))
	if hp < max_hp:
		var w: float = maxf(10.0, r * 2.0)
		var y: float = -Art.height(kind) * 0.5 - 6.0
		draw_rect(Rect2(-w * 0.5, y, w, 2), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w * 0.5, y, w * hp / max_hp, 2), Color("ff5a5a") if not is_hunter() else Color("8cf06b"))
	if float(def["armor"]) > 0.0:
		pass  # armour reads from the sprite plates
