class_name Shell
extends Node2D
## Mortar shell (pooled): arcs from the tower and explodes at the landing point.
## Bombardment shells drop straight down; bomblets are small child shells; Afterimage
## ghosts reuse the same timer-then-explode logic.

var game: Game
var tw: Tower = null
var start: Vector2 = Vector2.ZERO
var target: Vector2 = Vector2.ZERO
var t: float = 0.0
var flight: float = 1.0
var damage: float = 10.0
var aoe: float = 30.0
var special: bool = false
var ghost: bool = false       # Afterimage: a player ghost that explodes in place
var drop: bool = false        # Lane Bombardment: falls straight down from the sky
var child: bool = false       # Cluster bomblet: never splits again
var small: bool = false
var source: String = "tower"
var dead: bool = false
var smoke_t: float = 0.0   # 0.16: smoke trail clock
var credit: String = ""   # 0.19 damage breakdown row


func setup(g: Game, owner_tower: Tower, from: Vector2, to: Vector2, flight_time: float, dmg: float, radius: float, is_special: bool) -> void:
	game = g
	tw = owner_tower
	start = from
	target = to
	t = 0.0
	flight = flight_time
	damage = dmg
	aoe = radius
	special = is_special
	ghost = false
	drop = false
	child = false
	small = false
	source = "tower"
	dead = false
	credit = Game.tower_credit(owner_tower)
	smoke_t = 0.0
	position = Vector2.ZERO
	z_index = 4
	queue_redraw()


## Ground point and height of the shell now.
func _pos() -> Vector3:
	var k: float = clampf(t / flight, 0.0, 1.0)
	if drop:
		return Vector3(target.x, target.y, (40.0 if small else 160.0) * (1.0 - k))
	var g: Vector2 = start.lerp(target, k)
	return Vector3(g.x, g.y, (80.0 if special else 40.0) * 4.0 * k * (1.0 - k))


func update(delta: float) -> void:
	t += delta
	smoke_t -= delta
	if smoke_t <= 0.0 and not ghost and t < flight:
		smoke_t = 0.07 if small else 0.035
		var p: Vector3 = _pos()
		game.fx.add_puff({"pos": Vector2(p.x + randf_range(-0.6, 0.6), p.y - p.z), "vel": Vector2(randf_range(-3, 3), randf_range(-6, -2)),
			"drag": 0.95, "t": 0.0, "dur": 0.45, "col": Color(0.78, 0.76, 0.8, 0.5), "size": 1.0 if small else 1.6})
	if t >= flight:
		dead = true
		game.explode_shell(self)
	queue_redraw()


func _draw() -> void:
	Prof.begin(&"draw shells")
	_draw_body()
	Prof.end(&"draw shells")


func _draw_body() -> void:
	var k: float = clampf(t / flight, 0.0, 1.0)
	var col: Color = Color("ff7a5a") if special else Color("e8665a")
	if ghost:
		col = Color("9ff0ff")
	# landing warning: a flat marker whose dashed edge turns and blinks faster as the shell comes down
	var blink: float = 0.5 + 0.5 * sin(t * (8.0 + 30.0 * k))
	draw_set_transform(target, 0.0, Vector2(1.0, 0.55))
	if not small:
		draw_circle(Vector2.ZERO, aoe, Color(col, 0.08 + 0.14 * k))
		var segs: int = 14
		for i in segs:
			var a0: float = i * TAU / segs + t * 2.0
			draw_arc(Vector2.ZERO, aoe, a0, a0 + TAU / segs * 0.55, 4, Color(col, 0.45 + 0.5 * blink * k), 2.0 if special else 1.5)
	draw_arc(Vector2.ZERO, aoe * (1.0 - k) + 2.0, 0.0, TAU, 32, Color(1.0, 0.82, 0.63, 0.5 * k + 0.1), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if ghost:
		Art.draw_sprite(self, "player", target + Vector2(0, -6), false, false, Color(0.6, 0.95, 1.0, 0.35 + 0.5 * k), Art.WORLD)
		return
	if special and flight > 0.6:
		Hud.text(self, target + Vector2(0, -aoe - 3), "%.1f" % maxf(0.0, flight - t), 8, col, HORIZONTAL_ALIGNMENT_CENTER)
	# shell on its arc (or straight down for a bombardment); its shadow grows as it falls
	var p3: Vector3 = _pos()
	var ground: Vector2 = Vector2(p3.x, p3.y)
	var sh: float = (0.8 if small else 1.2) + (1.6 if small else 2.6) * (1.0 - minf(1.0, p3.z / 160.0))
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, sh, Color(0.04, 0.02, 0.08, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pos: Vector2 = ground - Vector2(0, p3.z)
	var r: float = 3.6 if special else (1.8 if small else 3.0)
	draw_circle(pos, r + 0.8, Color("1a1424"))
	draw_circle(pos, r, Color("7a4a3a") if special else Color("4a4458"))
	draw_rect(Rect2(pos - Vector2(r, r) * 0.6, Vector2(1.2, 1.2)), Color("a9a3b8"))
	var fl: bool = sin(t * 50.0) > 0.0
	draw_rect(Rect2(pos + Vector2(-0.75 + (0.4 if fl else -0.4), -r - 1.6), Vector2(1.5, 1.5)), Color("ffd84a") if fl else Color("ff7a3c"))
