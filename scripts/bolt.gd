class_name Bolt
extends Node2D
## Ballista bolt. Specials pierce and hit each enemy once.

var game: Game
var vel: Vector2 = Vector2.ZERO
var damage: float = 10.0
var pierce: bool = false
var special: bool = false
var life: float = 1.0
var dead: bool = false
var hit_ids: Array[int] = []


func setup(g: Game, from: Vector2, dir: Vector2, speed: float, dmg: float, is_special: bool, range_px: float, shared_hits: Array[int] = []) -> void:
	game = g
	if is_special:
		hit_ids = shared_hits   # one volley hits each foe once
	position = from
	vel = dir.normalized() * speed
	damage = dmg
	special = is_special
	pierce = is_special
	life = range_px / speed
	rotation = vel.angle()
	z_index = 4


func update(delta: float) -> void:
	life -= delta
	position += vel * delta
	if life <= 0.0 or not Rect2(Vector2(-30, -30), Balance.ARENA + Vector2(60, 60)).has_point(position):
		dead = true
		return
	for e: Enemy in game.enemies:
		if e.dead or hit_ids.has(e.uid):
			continue
		if position.distance_to(e.position) <= e.radius + (4.0 if special else 2.0):
			hit_ids.append(e.uid)
			game.damage_enemy(e, damage, special, position)
			if not pierce:
				dead = true
				return
	queue_redraw()


func _draw() -> void:
	var len: float = 9.0 if special else 6.0
	var col: Color = Color("fff1b8") if special else Color("e8c08a")
	if special:
		draw_line(Vector2(-len * 2.2, 0), Vector2(0, 0), Color(1, 0.9, 0.5, 0.35), 3.0)
	draw_line(Vector2(-len, 0), Vector2(len * 0.4, 0), col, 2.0 if special else 1.0)
	draw_rect(Rect2(len * 0.4 - 1, -1, 2, 2), Color.WHITE)
