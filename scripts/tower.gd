class_name Tower
extends Node2D
## A placed tower: automatic basic attack plus a special that fires when the player
## ENTERS its activation zone while it is ready. Staying inside never re-triggers.
## Each tower has two upgrade paths (3 tiers each) that change how it behaves.

var game: Game
var kind: String = "ballista"
var def: Dictionary = {}
var spot: int = -1
var levels: Array[int] = [0, 0]   # upgrade tier per path
var first_path: int = -1         # path upgraded first (breaks look ties)
var invested: int = 0             # gold spent on this tower (price + upgrades)
var fresh_spent: int = 0          # gold spent during the current build phase (refunded in full)
var attack_timer: float = 0.0
var cooldown: float = 0.0
var cooldown_total: float = 1.0
var ready_wait: float = 0.0   # seconds the special has been ready this wave (Battery Pack)
var jam_t: float = 0.0            # Breaker slam: basic attacks are off
var player_inside: bool = false
var near_core: bool = false
var lane_side: bool = false
var fire_flash: float = 0.0
var special_flash: float = 0.0
var denied_flash: float = 0.0
var ready_pop: float = 0.0
var specials_fired: int = 0
var shock_count: int = 0          # Coil Overload counter
var special_kills: int = 0        # 0.14 Ratio: foes killed by this tower's specials
var fresh_paint: bool = false     # 0.14 Fresh Paint: placed or moved this build phase
var anim: float = 0.0
var aim: Vector2 = Vector2.RIGHT
var total_damage: float = 0.0
var dmg_log: Array[Vector2] = []  # (time, damage) for the debug DPS overlay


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


func lvl(path: int) -> int:
	return levels[path]


func set_level(path: int, level: int) -> void:
	if first_path < 0 and level > 0:
		first_path = path
	levels[path] = level
	if level == 0 and levels[1 - path] == 0:
		first_path = -1
	queue_redraw()


## Value `key` from upgrade tier `level` of `path` (0.0 if missing).
func tv(path: int, level: int, key: String) -> float:
	return float(Balance.tier(kind, path, level).get(key, 0.0))


func attack_range() -> float:
	var r: float = float(def.get("range", 0.0))
	if kind == "ballista" and lvl(1) >= 1:
		r *= tv(1, 1, "range_mult")
	return r


## Sprite for the current upgrade stage: the higher path decides the look
## (tiers 1-2 = stage 1, tier 3 = stage 2); a tie keeps the path bought first.
func look_key() -> String:
	var p: int = 0
	if lvl(1) > lvl(0) or (lvl(1) == lvl(0) and first_path == 1):
		p = 1
	var l: int = lvl(p)
	if l <= 0:
		return kind
	var key: String = "%s_%d_%d" % [kind, p, 1 if l <= 2 else 2]
	return key if Art.tex.has(key) else kind


func move_to_spot(spot_index: int) -> void:
	spot = spot_index
	position = Balance.BUILD_SPOTS[spot_index]
	near_core = position.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST
	lane_side = Game.distance_to_lanes(position) <= Balance.LANE_SIDE_DIST


func is_ready() -> bool:
	return cooldown <= 0.0


func color() -> Color:
	return def["color"]


func log_damage(amount: float, t: float) -> void:
	total_damage += amount
	dmg_log.append(Vector2(t, amount))


## Damage per second over the last `window` seconds of wave time.
func dps(now: float, window: float = 5.0) -> float:
	while not dmg_log.is_empty() and dmg_log[0].x < now - window:
		dmg_log.pop_front()
	var s: float = 0.0
	for v: Vector2 in dmg_log:
		s += v.y
	return s / window


func update(delta: float) -> void:
	anim += delta
	fire_flash = maxf(0.0, fire_flash - delta)
	special_flash = maxf(0.0, special_flash - delta)
	denied_flash = maxf(0.0, denied_flash - delta)
	ready_pop = maxf(0.0, ready_pop - delta)
	jam_t = maxf(0.0, jam_t - delta)
	if cooldown <= 0.0 and game.state == Game.State.WAVE:
		ready_wait += delta
	if cooldown > 0.0:
		cooldown -= delta
		if cooldown <= 0.0:
			cooldown = 0.0
			ready_pop = 0.5
			Sfx.play("ready", 1.0 + 0.1 * Balance.TOWER_ORDER.find(kind), 0.1)
	attack_timer -= delta
	if attack_timer <= 0.0 and jam_t <= 0.0:
		var interval: float = float(def.get("interval", def.get("pulse_interval", 1.0)))
		interval *= game.attack_interval_mult(self)
		if game.tower_basic_attack(self):
			attack_timer = interval
			fire_flash = 0.12
		else:
			attack_timer = 0.15
	queue_redraw()


func _draw() -> void:
	var zr: float = game.zone_radius()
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
		if game.state == Game.State.BUILD and game.focus_tower() == self:
			draw_arc(Vector2.ZERO, zr + 3.0, 0.0, TAU, 40, Color(1, 1, 1, 0.7 + 0.3 * sin(anim * 6.0)), 1.0)
			if kind != "bell" and attack_range() > 0.0:
				draw_arc(Vector2.ZERO, attack_range(), 0.0, TAU, 64, Color(c, 0.25), 1.0)
	# ---- tier 3 crest: a coloured halo under the tower
	for p in 2:
		if lvl(p) >= 3:
			var pc: Color = Balance.path_color(kind, p)
			draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, Color(pc, 0.8), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ---- body
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var flip: bool = aim.x < -0.2 and kind == "ballista"
	var mod: Color = Color.WHITE if (is_ready() or not in_wave) else Color(0.7, 0.7, 0.78)
	if jam_t > 0.0:
		mod = Color(0.55, 0.5, 0.5)
	# ground shadow, cast down-right (light comes from the top-left)
	draw_set_transform(Vector2(1.5, 5.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 12.0, Color(0.04, 0.02, 0.08, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var key: String = look_key()
	# sprites sit on their base: bottom edge 4 px below the tower centre
	Art.draw_sprite(self, key, Vector2(0, 4.0 - Art.height(key) * 0.5), special_flash > 0.12 or fire_flash > 0.08, flip, mod, Art.WORLD)
	# ---- upgrade pips: left column path 1, right column path 2
	for p in 2:
		var pc2: Color = Balance.path_color(kind, p)
		for i in lvl(p):
			var x: float = -13.0 if p == 0 else 11.0
			draw_rect(Rect2(x, -4.0 - i * 4.0, 2, 3), Color(0.08, 0.06, 0.08))
			draw_rect(Rect2(x, -4.0 - i * 4.0, 2, 2), pc2)
	# ---- labels
	if jam_t > 0.0 and in_wave:
		Hud.text(self, Vector2(0, -26), "JAMMED %.0f" % ceilf(jam_t), 7, Color("ff9a5a"), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and not is_ready():
		Hud.text(self, Vector2(0, -26), str(ceili(cooldown)), 8, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and is_ready() and player_inside:
		Hud.text(self, Vector2(0, -26), "STEP OUT", 7, Color(c, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and is_ready():
		Hud.text(self, Vector2(0, -26), "READY", 7, c, HORIZONTAL_ALIGNMENT_CENTER)


func _dashed_circle(r: float, col: Color, segments: int) -> void:
	for i in segments:
		var a0: float = i * TAU / segments + anim * 0.6
		draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segments * 0.5, 4, col, 1.0)
