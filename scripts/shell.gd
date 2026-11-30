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
	position = Vector2.ZERO
	z_index = 4
	queue_redraw()


func update(delta: float) -> void:
	t += delta
	if t >= flight:
		dead = true
		game.explode_shell(self)
	queue_redraw()


func _draw() -> void:
	var k: float = clampf(t / flight, 0.0, 1.0)
	var col: Color = Color("ff7a5a") if special else Color("e8665a")
	if ghost:
		col = Color("9ff0ff")
	# landing warning
	if not small:
		draw_circle(target, aoe, Color(col, 0.08 + 0.12 * k))
		draw_arc(target, aoe, 0.0, TAU, 32, Color(col, 0.5 + 0.4 * k), 1.5 if special else 1.0)
	draw_arc(target, aoe * k, 0.0, TAU, 32, Color(col, 0.6), 1.0)
	if ghost:
		Art.draw_sprite(self, "player", target + Vector2(0, -6), false, false, Color(0.6, 0.95, 1.0, 0.35 + 0.5 * k), Art.WORLD)
		return
	if special and flight > 0.6:
		Hud.text(self, target + Vector2(0, -aoe - 3), "%.1f" % maxf(0.0, flight - t), 8, col, HORIZONTAL_ALIGNMENT_CENTER)
	# shell on its arc (or straight down for a bombardment)
	var height: float = (80.0 if special else 40.0) * 4.0 * k * (1.0 - k)
	var ground: Vector2 = start.lerp(target, k)
	if drop:
		height = (40.0 if small else 160.0) * (1.0 - k)
		ground = target
	draw_circle(ground, 1.5 if small else 2.5, Color(0, 0, 0, 0.35))
	var pos: Vector2 = ground - Vector2(0, height)
	var big: float = 3.5 if special else (1.5 if small else 2.5)
	draw_circle(pos, big, Color("1a1424"))
	draw_circle(pos, big - 1.0, col)
