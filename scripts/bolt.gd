class_name Bolt
extends Node2D
## Ballista bolt (pooled). Specials pierce everything and hit each foe once per volley.
## Upgrades add pierce, bleed, and the Harpoon (drags lane foes back).

var game: Game
var tw: Tower = null
var vel: Vector2 = Vector2.ZERO
var damage: float = 10.0
var pierce_left: int = 0
var special: bool = false
var life: float = 1.0
var dead: bool = false
var hit_ids: Array[int] = []
var bleed_dps: float = 0.0
var bleed_time: float = 0.0
var harpoon_pull: float = 0.0


func setup(g: Game, owner_tower: Tower, from: Vector2, dir: Vector2, speed: float, dmg: float, is_special: bool, range_px: float, shared_hits: Array[int] = []) -> void:
	game = g
	tw = owner_tower
	hit_ids = shared_hits if is_special else ([] as Array[int])   # one volley hits each foe once
	position = from
	vel = dir.normalized() * speed
	damage = dmg
	special = is_special
	pierce_left = 999 if is_special else 0
	life = range_px / speed
	rotation = vel.angle()
	z_index = 4
	dead = false
	bleed_dps = 0.0
	bleed_time = 0.0
	harpoon_pull = 0.0
	queue_redraw()


func update(delta: float) -> void:
	life -= delta
	position += vel * delta
	if life <= 0.0 or not Rect2(Vector2(-30, -30), Balance.ARENA + Vector2(60, 60)).has_point(position):
		dead = true
		return
	for e: Enemy in game.enemies:
		if e.dead or hit_ids.has(e.uid):
			continue
		var reach: float = e.radius + (4.0 if special else 2.0) + (4.0 if harpoon_pull > 0.0 else 0.0)
		if position.distance_to(e.position) <= reach:
			hit_ids.append(e.uid)
			if bleed_dps > 0.0:
				e.bleed_dps = bleed_dps
				e.bleed_t = bleed_time
				e.bleed_tower = tw
			game.damage_enemy(e, damage, special, position, "tower", tw if is_instance_valid(tw) else null)
			if harpoon_pull > 0.0 and not e.dead and e.on_lane():
				e.pull_back(harpoon_pull)
				game.fx.spark(e.position, Color("8ad0ff"), 4, 50.0)
			if pierce_left <= 0:
				dead = true
				return
			pierce_left -= 1
	queue_redraw()


func _draw() -> void:
	if harpoon_pull > 0.0:
		draw_line(Vector2(-26, 0), Vector2(0, 0), Color(0.55, 0.8, 1.0, 0.35), 5.0)
		draw_line(Vector2(-16, 0), Vector2(6, 0), Color("dfefff"), 2.0)
		draw_line(Vector2(6, 0), Vector2(1, -4), Color("dfefff"), 1.0)
		draw_line(Vector2(6, 0), Vector2(1, 4), Color("dfefff"), 1.0)
		return
	var len: float = 9.0 if special else 6.0
	var col: Color = Color("fff1b8") if special else Color("e8c08a")
	if bleed_dps > 0.0 and not special:
		col = Color("f0a0a0")
	if special:
		draw_line(Vector2(-len * 2.2, 0), Vector2(0, 0), Color(1, 0.9, 0.5, 0.35), 3.0)
	draw_line(Vector2(-len, 0), Vector2(len * 0.4, 0), col, 2.0 if special else 1.0)
	draw_rect(Rect2(len * 0.4 - 1, -1, 2, 2), Color.WHITE)
