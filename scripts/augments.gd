class_name Augments
extends Node2D
## Starting augments: small amounts of direct damage tied to how the runner moves.
## One augment is active per run (picked at the start). Values live in Balance.AUGMENTS.

var game: Game
var id: String = ""           # active augment, "" = none
var anim: float = 0.0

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


func cfg() -> Dictionary:
	return Balance.AUGMENTS.get(id, {})


func value(key: String) -> float:
	return float(cfg()[key])


func display_name() -> String:
	return String(cfg().get("name", "")) if id != "" else ""


func status_text() -> String:
	match id:
		"static_step":
			return "%d/%d" % [charges, int(value("max_charges"))]
		"shoulder_check":
			return "READY" if shoulder_cd <= 0.0 else "%.1fs" % shoulder_cd
	return ""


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
	match id:
		"afterimage":
			var s: Shell = Shell.new()
			s.setup(game, from, from, value("delay"), value("damage"), value("radius"), false)
			s.ghost = true
			s.source = "player"
			game.world.add_child(s)
			game.shells.append(s)
		"static_step":
			if charges > 0:
				var r: float = value("radius")
				var dmg: float = value("damage_per_charge") * charges
				for e: Enemy in game.enemies:
					if not e.dead and e.position.distance_to(from) <= r + e.radius:
						game.damage_enemy(e, dmg, false, e.position, "player")
				game.fx.ring(from, 6.0, r, 0.3, Color("9ff0ff"), 2.0)
				game.fx.spark(from, Color("9ff0ff"), 10, 90.0)
				Sfx.play("zap", 0.8)
				charges = 0
				steps = 0


## Called while dashing when the dash runs into a wall, tower or the core. Returns true to bounce.
func on_dash_blocked() -> bool:
	if id != "ricochet_dash" or game.player.bounced:
		return false
	dash_hits.clear()
	game.fx.ring(game.player.position, 3.0, 16.0, 0.25, Color("ffd84a"), 2.0)
	Sfx.play("shoot", 0.6)
	return true


## Hunter touched the player. Returns true when Shoulder Check handled it (no damage to the player).
func try_shoulder_check(e: Enemy) -> bool:
	if id != "shoulder_check" or shoulder_cd > 0.0 or not game.player.is_active():
		return false
	var dir: Vector2 = (e.position - game.player.position).normalized()
	e.position += dir * 14.0
	e.vel = dir * value("knockback")
	e.stun_t = value("stun")
	e.lunge_state = 0
	shoulder_cd = value("cooldown")
	game.damage_enemy(e, value("damage"), false, e.position, "player")
	game.fx.text(e.position + Vector2(0, -14), "CHECK!", Color("ffd84a"), 8, 0.8)
	game.shake = maxf(game.shake, 3.0)
	Sfx.play("thump", 1.3)
	return true


# ------------------------------------------------------------ per-frame (wave only)
func update(delta: float, player_in_zone: bool) -> void:
	anim += delta
	shoulder_cd = maxf(0.0, shoulder_cd - delta)
	var p: Player = game.player
	match id:
		"dash_strike":
			if p.is_dashing():
				_dash_contact(value("damage"), value("reach"))
		"ricochet_dash":
			if p.is_dashing() and p.bounced:
				_dash_contact(value("damage"), value("reach"))
		"static_step":
			if p.is_active() and not p.is_dashing():
				step_accum += p.distance_moved
				while step_accum >= value("step_px"):
					step_accum -= value("step_px")
					if charges < int(value("max_charges")):
						steps += 1
						if steps >= int(value("steps_per_charge")):
							steps = 0
							charges += 1
							game.fx.text(p.position + Vector2(0, -16), "CHARGE %d" % charges, Color("9ff0ff"), 7, 0.6)
		"wake_trail":
			_update_trail(delta, player_in_zone)
		"drag_line":
			_update_line()
	queue_redraw()


func _dash_contact(dmg: float, reach: float) -> void:
	var p: Player = game.player
	for e: Enemy in game.enemies:
		if e.dead or dash_hits.has(e.uid):
			continue
		if e.position.distance_to(p.position) <= e.radius + p.radius + reach:
			dash_hits.append(e.uid)
			game.damage_enemy(e, dmg, false, e.position, "player")


func _update_trail(delta: float, player_in_zone: bool) -> void:
	var p: Player = game.player
	for i in range(trail.size() - 1, -1, -1):
		trail[i]["t"] = float(trail[i]["t"]) - delta
		if float(trail[i]["t"]) <= 0.0:
			trail.remove_at(i)
	var fast: bool = p.vel.length() >= float(Balance.PLAYER["speed"]) * value("min_speed_frac")
	if p.is_active() and fast and not player_in_zone:
		if _last_trail_pos == Vector2.INF or p.position.distance_to(_last_trail_pos) >= value("spacing"):
			trail.append({"pos": p.position, "t": value("life")})
			_last_trail_pos = p.position
	else:
		_last_trail_pos = Vector2.INF
	if trail.is_empty():
		return
	var r: float = value("radius")
	for e: Enemy in game.enemies:
		if e.dead or e.trail_cd > 0.0:
			continue
		for n: Dictionary in trail:
			if e.position.distance_to(n["pos"]) <= r + e.radius:
				e.trail_cd = value("tick")
				game.damage_enemy(e, value("damage"), false, e.position, "player")
				break


func line_active() -> bool:
	return id == "drag_line" and line_tower != null and is_instance_valid(line_tower) \
		and game.player.is_active() and line_tower.position.distance_to(game.player.position) <= value("max_length")


func _update_line() -> void:
	if not line_active():
		return
	var a: Vector2 = line_tower.position + Vector2(0, -8)
	var b: Vector2 = game.player.position
	for e: Enemy in game.enemies:
		if e.dead or e.line_cd > 0.0:
			continue
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, a, b)
		if e.position.distance_to(q) <= value("width") + e.radius:
			e.line_cd = value("tick")
			game.damage_enemy(e, value("damage"), false, e.position, "player")
			game.fx.spark(e.position, Color("9ff0ff"), 3, 40.0)


# ------------------------------------------------------------ drawing
func _draw() -> void:
	if game.state != Game.State.WAVE:
		return
	match id:
		"wake_trail":
			for n: Dictionary in trail:
				var k: float = float(n["t"]) / value("life")
				var pos: Vector2 = n["pos"]
				draw_circle(pos + Vector2(0, 3), 3.0 + 2.0 * k, Color(1.0, 0.75, 0.3, 0.25 * k))
				if fmod(anim * 20.0 + pos.x, 3.0) < 1.5:
					draw_rect(Rect2(pos + Vector2(randf_range(-3, 3), randf_range(-1, 4)), Vector2(2, 2)), Color(1.0, 0.9, 0.5, k))
		"drag_line":
			if line_tower != null and is_instance_valid(line_tower) and game.player.is_active():
				var a: Vector2 = line_tower.position + Vector2(0, -8)
				var b: Vector2 = game.player.position
				if line_active():
					var pts: PackedVector2Array = PackedVector2Array()
					var segs: int = maxi(2, int(a.distance_to(b) / 12.0))
					var n: Vector2 = (b - a).orthogonal().normalized()
					for i in segs + 1:
						var k: float = float(i) / segs
						var off: float = 0.0 if i == 0 or i == segs else randf_range(-2.5, 2.5)
						pts.append(a.lerp(b, k) + n * off)
					draw_polyline(pts, Color(0.35, 0.8, 1.0, 0.35), 4.0)
					draw_polyline(pts, Color(0.85, 0.97, 1.0, 0.9), 1.0)
				else:
					# out of range: the cord shows as a faint broken line
					var segs2: int = int(a.distance_to(b) / 10.0)
					for i in segs2:
						if i % 2 == 0:
							draw_line(a.lerp(b, float(i) / segs2), a.lerp(b, float(i + 1) / segs2), Color(0.5, 0.7, 0.9, 0.25), 1.0)
		"static_step":
			if charges > 0 and game.player.is_active():
				for i in charges:
					var ang: float = anim * 4.0 + i * TAU / charges
					draw_circle(game.player.position + Vector2.from_angle(ang) * 11.0 + Vector2(0, -4), 1.5, Color("9ff0ff"))
		"shoulder_check":
			if shoulder_cd <= 0.0 and game.player.is_active():
				var fa: float = game.player.facing.angle()
				draw_arc(game.player.position + Vector2(0, -3), 11.0, fa - PI * 0.3, fa + PI * 0.3, 6, Color(1.0, 0.85, 0.3, 0.7), 1.5)
