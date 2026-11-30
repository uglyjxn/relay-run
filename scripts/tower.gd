class_name Tower
extends Node2D
## A placed tower: automatic basic attack plus a special that fires when the player
## ENTERS its activation zone while it is ready. Staying inside never re-triggers.

var game: Game
var kind: String = "ballista"
var def: Dictionary = {}
var spot: int = -1
var attack_timer: float = 0.0
var cooldown: float = 0.0
var cooldown_total: float = 1.0
var player_inside: bool = false
var near_core: bool = false
var lane_side: bool = false
var fire_flash: float = 0.0
var special_flash: float = 0.0
var denied_flash: float = 0.0
var ready_pop: float = 0.0
var specials_fired: int = 0
var anim: float = 0.0
var aim: Vector2 = Vector2.RIGHT


func setup(g: Game, k: String, spot_index: int) -> void:
	game = g
	z_index = 1
	set_kind(k)
	move_to_spot(spot_index)


func set_kind(k: String) -> void:
	kind = k
	def = Balance.TOWERS[k]
	attack_timer = 0.3
	queue_redraw()


func move_to_spot(spot_index: int) -> void:
	spot = spot_index
	position = Balance.BUILD_SPOTS[spot_index]
	near_core = position.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST
	lane_side = Game.distance_to_lanes(position) <= Balance.LANE_SIDE_DIST


func is_ready() -> bool:
	return cooldown <= 0.0


func color() -> Color:
	return def["color"]


func update(delta: float) -> void:
	anim += delta
	fire_flash = maxf(0.0, fire_flash - delta)
	special_flash = maxf(0.0, special_flash - delta)
	denied_flash = maxf(0.0, denied_flash - delta)
	ready_pop = maxf(0.0, ready_pop - delta)
	if cooldown > 0.0:
		cooldown -= delta
		if cooldown <= 0.0:
			cooldown = 0.0
			ready_pop = 0.5
			Sfx.play("ready", 1.0 + 0.1 * Balance.TOWER_ORDER.find(kind), 0.1)
	attack_timer -= delta
	if attack_timer <= 0.0:
		var interval: float = float(def.get("interval", def.get("pulse_interval", 1.0)))
		interval *= game.attack_interval_mult(self)
		if game.tower_basic_attack(self):
			attack_timer = interval
			fire_flash = 0.12
		else:
			attack_timer = 0.15
	queue_redraw()


func _draw() -> void:
	var zr: float = Balance.ZONE_RADIUS
	var c: Color = color()
	var in_wave: bool = game.state == Game.State.WAVE
	# ---- activation zone
	if in_wave:
		if is_ready():
			var pulse: float = 0.5 + 0.5 * sin(anim * 5.0)
			if player_inside:
				# ready, but you are standing in it: you must step out and back in
				draw_circle(Vector2.ZERO, zr, Color(c, 0.06))
				_dashed_circle(zr, Color(c, 0.5 + 0.4 * pulse), 18)
			else:
				draw_circle(Vector2.ZERO, zr, Color(c, 0.14 + 0.08 * pulse))
				draw_arc(Vector2.ZERO, zr, 0.0, TAU, 40, Color(c, 0.9), 2.0)
				draw_arc(Vector2.ZERO, zr + 2.0 + 2.0 * pulse, 0.0, TAU, 40, Color(c, 0.35), 1.0)
			if ready_pop > 0.0:
				draw_arc(Vector2.ZERO, zr + (0.5 - ready_pop) * 30.0, 0.0, TAU, 40, Color(1, 1, 1, ready_pop * 2.0), 2.0)
		else:
			draw_circle(Vector2.ZERO, zr, Color(0.0, 0.0, 0.0, 0.25))
			draw_arc(Vector2.ZERO, zr, 0.0, TAU, 40, Color(0.5, 0.5, 0.58, 0.6), 1.0)
			var frac: float = 1.0 - cooldown / maxf(0.01, cooldown_total)
			draw_arc(Vector2.ZERO, zr, -PI / 2.0, -PI / 2.0 + TAU * frac, 40, Color(c, 0.85), 2.0)
		if denied_flash > 0.0:
			draw_arc(Vector2.ZERO, zr, 0.0, TAU, 40, Color(1, 0.2, 0.2, denied_flash * 2.0), 2.0)
	else:
		_dashed_circle(zr, Color(c, 0.45), 16)
	# ---- body
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var flip: bool = aim.x < -0.2 and kind == "ballista"
	var mod: Color = Color.WHITE if (is_ready() or not in_wave) else Color(0.7, 0.7, 0.78)
	Art.draw_sprite(self, kind, Vector2(0, -8), special_flash > 0.12 or fire_flash > 0.08, flip, mod, Art.WORLD)
	# ---- cooldown label
	if in_wave and not is_ready():
		var txt: String = str(ceili(cooldown))
		Hud.text(self, Vector2(0, -26), txt, 8, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and is_ready() and player_inside:
		Hud.text(self, Vector2(0, -26), "STEP OUT", 7, Color(c, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and is_ready():
		Hud.text(self, Vector2(0, -26), "READY", 7, c, HORIZONTAL_ALIGNMENT_CENTER)


func _dashed_circle(r: float, col: Color, segments: int) -> void:
	for i in segments:
		var a0: float = i * TAU / segments + anim * 0.6
		draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segments * 0.5, 4, col, 1.0)
