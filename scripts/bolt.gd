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
var splinter: bool = false   # Splinter Bolts: this bolt is a splinter and cannot split again
var chalked: bool = false    # 0.13 Chuddy: already split by the chalk trail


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
	splinter = false
	chalked = false
	queue_redraw()


func update(delta: float) -> void:
	life -= delta
	var before: Vector2 = position
	position += vel * delta
	if not chalked and harpoon_pull <= 0.0 and game.kit.chalk_crossed(before, position):
		game.kit.split_bolt(self)
	if life <= 0.0 or not Rect2(Vector2(-30, -30), Balance.ARENA + Vector2(60, 60)).has_point(position):
		dead = true
		return
	for e: Enemy in game.enemies:
		if e.dead or e.is_phased() or hit_ids.has(e.uid):
			continue
		var reach: float = e.radius + (4.0 if special else 2.0) + (4.0 if harpoon_pull > 0.0 else 0.0)
		if position.distance_to(e.position) <= reach:
			hit_ids.append(e.uid)
			if bleed_dps > 0.0:
				e.bleed_dps = bleed_dps
				e.bleed_t = bleed_time
				e.bleed_tower = tw
			game.damage_enemy(e, damage, special, position, "tower", tw if is_instance_valid(tw) else null)
			if special and not e.dead and game.has_upgrade("pinning_shot"):
				e.stun(game.aug.v("pinning_shot", "pin"))
			if not special and e.dead and not splinter and game.has_upgrade("splinter_bolts"):
				_split(e)
			if harpoon_pull > 0.0 and not e.dead and e.on_lane():
				e.pull_back(harpoon_pull)
				game.fx.spark(e.position, Color("8ad0ff"), 4, 50.0)
			if pierce_left <= 0:
				dead = true
				return
			pierce_left -= 1
	queue_redraw()


## Splinter Bolts: a killing basic bolt bursts into weaker bolts that fly on.
func _split(victim: Enemy) -> void:
	var n: int = int(game.aug.v("splinter_bolts", "count"))
	var spread: float = deg_to_rad(game.aug.v("splinter_bolts", "spread_deg"))
	var dir: Vector2 = vel.normalized()
	for i in n:
		var a: float = (i - (n - 1) * 0.5) * spread * (2.0 if n > 1 else 0.0) / maxf(1.0, n - 1)
		var b: Bolt = game.new_bolt()
		var shared: Array[int] = [victim.uid]
		b.setup(game, tw if is_instance_valid(tw) else null, position, dir.rotated(a), vel.length(), damage * game.aug.v("splinter_bolts", "dmg_frac"), false, 120.0)
		b.hit_ids = shared
		b.splinter = true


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
