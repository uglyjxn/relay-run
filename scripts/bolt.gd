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
var vis: Vector2 = Vector2.ZERO   # 0.16: drawn offset from the tower's muzzle, fades out in the first 0.12 s
var age: float = 0.0
var banked: bool = false   # 0.17 Bank Shot: already bounced off a tower
var credit: String = ""   # 0.19 damage breakdown row (the tower kind, or an augment)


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
	vis = Vector2.ZERO
	age = 0.0
	banked = false
	credit = Game.tower_credit(owner_tower)
	queue_redraw()


func update(delta: float) -> void:
	life -= delta
	age += delta
	var before: Vector2 = position
	position += vel * delta
	if not chalked and harpoon_pull <= 0.0 and game.kit.chalk_crossed(before, position):
		game.kit.split_bolt(self)
	if life <= 0.0 or not Rect2(Vector2(-30, -30), Balance.ARENA + Vector2(60, 60)).has_point(position):
		dead = true
		if life <= 0.0 and not special and harpoon_pull <= 0.0 and Rect2(Vector2.ZERO, Balance.ARENA).has_point(position):
			# 0.16: a miss sticks in the ground for a moment
			game.fx.stuck_bolt(position, rotation, float(Balance.MOTION.get("stuck_bolt_time", 0.9)))
			game.fx.dust(position, 2, 1.0, Color(0.78, 0.75, 0.67, 0.5), 1.5)
		return
	if not banked and not special and harpoon_pull <= 0.0 and age > 0.05 and game.has_upgrade("bank_shot"):
		_bank()
	var reach: float = (4.0 if special else 2.0) + (4.0 if harpoon_pull > 0.0 else 0.0)
	for e: Enemy in game.collision_candidates(position, position, reach):
		if e.dead:
			continue
		if position.distance_to(e.position) <= e.radius + reach and not e.is_phased() and not hit_ids.has(e.uid):
			hit_ids.append(e.uid)
			if bleed_dps > 0.0:
				e.bleed_dps = bleed_dps
				e.bleed_t = bleed_time
				e.bleed_tower = tw
				e.bleed_credit = credit
				e.bleed_from_special = special
			var dmg: float = damage
			if harpoon_pull <= 0.0 and e.shield_blocks(vel):
				dmg *= float(e.def["shield_mult"])   # 0.25 Bulwark shield
				game.fx.spark_dir(position, Color("c8a0ff"), 4, 50.0, rotation + PI, 0.6)
			game.damage_enemy(e, dmg, special, position, "tower", tw if is_instance_valid(tw) else null, 0, credit)
			game.fx.spark_dir(position, Color("fff1b8") if special else Color("e8c08a"), 8 if special else 5, 70.0, rotation, 0.5)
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
	# 0.23: the drawing only changes while the bolt leaves the muzzle (first 0.12 s); after that the
	# node's own position / rotation move it, so its canvas commands are kept instead of re-recorded
	if age - delta < 0.12:
		queue_redraw()


## 0.17 Bank Shot: flying past another tower turns the bolt toward the nearest foe it can reach.
func _bank() -> void:
	for o: Tower in game.towers:
		if o == tw or position.distance_to(o.position) > game.aug.v("bank_shot", "reach"):
			continue
		var best: Enemy = null
		var bd: float = 9999.0
		var reach: float = vel.length() * maxf(life, 0.0) + 60.0
		for e: Enemy in game.enemies:
			if e.dead or e.is_phased() or hit_ids.has(e.uid):
				continue
			var dd: float = e.position.distance_to(position)
			if dd < bd and dd <= reach:
				bd = dd
				best = e
		if best == null:
			return
		banked = true
		vel = (best.position - position).normalized() * vel.length()
		rotation = vel.angle()
		life = maxf(life, bd / vel.length() + 0.1)
		game.fx.spark(position, Color("fff1b8"), 5, 60.0)
		Sfx.play("hit", 1.5, 0.06)
		return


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
		b.credit = "aug:splinter_bolts"


func _draw() -> void:
	Prof.begin(&"draw bolts")
	_draw_body()
	Prof.end(&"draw bolts")


func _draw_body() -> void:
	if harpoon_pull > 0.0:
		draw_line(Vector2(-26, 0), Vector2(0, 0), Color(0.55, 0.8, 1.0, 0.35), 5.0)
		draw_line(Vector2(-16, 0), Vector2(6, 0), Color("dfefff"), 2.0)
		draw_line(Vector2(6, 0), Vector2(1, -4), Color("dfefff"), 1.0)
		draw_line(Vector2(6, 0), Vector2(1, 4), Color("dfefff"), 1.0)
		return
	# 0.16: a real bolt (outline, shaft, tip, fletching) with a motion streak; it leaves the muzzle
	var k: float = maxf(0.0, 1.0 - age / 0.12)
	var off: Vector2 = (vis * k).rotated(-rotation)
	var tl: float = 34.0 if special else 16.0
	var head: Color = Color(1.0, 0.9, 0.55, 0.8) if special else Color(1.0, 0.94, 0.86, 0.45)
	if bleed_dps > 0.0 and not special:
		head = Color(1.0, 0.6, 0.6, 0.55)
	draw_polyline_colors(PackedVector2Array([off + Vector2(-tl, 0), off]), PackedColorArray([Color(head, 0.0), head]), 3.0 if special else 1.5)
	var sc: float = 1.15 if special else 1.0
	draw_set_transform(off, 0.0, Vector2(sc, sc))
	var frost: bool = is_instance_valid(tw) and tw != null and tw.kind == "ballista" and tw.lvl(1) >= 1
	Fx.bolt_shape(self, special, Color(1.0, 0.75, 0.75) if bleed_dps > 0.0 and not special else Color.WHITE, frost)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
