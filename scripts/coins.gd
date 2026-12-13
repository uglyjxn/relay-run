class_name Coins
extends Node2D
## Gold that enemies drop where they die (alpha 0.6). The runner collects a coin by walking
## within `pickup_radius`; it then flies to the runner. Coins fade after `coin_life` seconds,
## and coins still lying around when a wave is cleared fly to the runner on their own.

var game: Game
var items: Array[Dictionary] = []   # {pos, value, t, fly, vel}
var anim: float = 0.0
## 0.23: colours parsed once (they were parsed from strings for every coin every frame)
const COIN_RIM: Color = Color("5a3a08")
const COIN_GOLD: Color = Color("ffd84a")
const COIN_SHINE: Color = Color("fff4b0")
const COIN_SHADOW: Color = Color(0.04, 0.02, 0.08, 0.35)
const COIN_FRAMES: int = 8
const COIN_FPS: float = 10.0


## 0.38: the look tier of a coin worth `value` gold (small / medium / big drop)
static func tier_of(value: int) -> int:
	return 0 if value < 4 else (1 if value < 10 else 2)


func _ready() -> void:
	z_index = 2


func drop(pos: Vector2, value: int) -> void:
	if value <= 0:
		return
	var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(20.0, 50.0)
	items.append({"pos": pos, "value": value, "t": 0.0, "fly": false, "vel": v})
	queue_redraw()


func value_on_field() -> int:
	var s: int = 0
	for c: Dictionary in items:
		s += int(c["value"])
	return s


func update(delta: float) -> void:
	anim += delta
	var p: Vector2 = game.player.position
	var auto: bool = Balance.MODE == "stand"   # 0.39 Last Stand: coins fly to the keep on their own
	if auto:
		p = game.stand.deck_pos()
	var reach: float = Balance.econ("pickup_radius") * game.pickup_mult()
	var life: float = Balance.econ("coin_life") * game.coin_life_mult()
	for i in range(items.size() - 1, -1, -1):
		var c: Dictionary = items[i]
		c["t"] = float(c["t"]) + delta
		var pos: Vector2 = c["pos"]
		if not bool(c["fly"]):
			# small hop out of the body, then rest
			var vel: Vector2 = c["vel"]
			pos += vel * delta
			c["vel"] = vel * maxf(0.0, 1.0 - 6.0 * delta)
			if (auto and float(c["t"]) >= 0.35) or (game.player.is_active() and pos.distance_to(p) <= reach):
				c["fly"] = true
			elif float(c["t"]) >= life:
				game.fx.puff(pos, Color("8a7a4a"))
				items.remove_at(i)
				continue
		if bool(c["fly"]):
			var to: Vector2 = p - pos
			var step: float = (260.0 + 400.0 * minf(1.0, float(c["t"]) * 0.5)) * delta
			if to.length() <= maxf(6.0, step):
				_collect(c, p)
				items.remove_at(i)
				continue
			pos += to.normalized() * step
		c["pos"] = pos
	queue_redraw()


## 0.17 Magnet Dash: every coin within `radius` of `at` flies to the runner.
func magnet(at: Vector2, radius: float) -> int:
	var n: int = 0
	for c: Dictionary in items:
		if not bool(c["fly"]) and (c["pos"] as Vector2).distance_to(at) <= radius:
			c["fly"] = true
			n += 1
	if n > 0:
		game.fx.ring(at, 6.0, radius, 0.3, Color("ffd84a"), 1.0)
	return n


## 0.28 Tollwing: lying coins within `radius` of `at` (not already flying to the runner), up to `room` gold.
## A coin is taken whole; the first one is always taken. Returns the gold taken.
func grab(at: Vector2, radius: float, room: int) -> int:
	var got: int = 0
	for i in range(items.size() - 1, -1, -1):
		var c: Dictionary = items[i]
		if bool(c["fly"]) or (c["pos"] as Vector2).distance_to(at) > radius:
			continue
		var v: int = int(c["value"])
		if got > 0 and got + v > room:
			continue
		got += v
		items.remove_at(i)
		if got >= room:
			break
	if got > 0:
		queue_redraw()
	return got


## Wave cleared: everything left on the field flies home and is counted.
func collect_all() -> void:
	for c: Dictionary in items:
		_collect(c, game.player.position)
	items.clear()
	queue_redraw()


func clear() -> void:
	items.clear()
	queue_redraw()


func _collect(c: Dictionary, at: Vector2) -> void:
	# 0.15: the coin flies on to the purse in the top bar (the HUD counts it in when it lands)
	var v: int = int(c["value"])
	if game.has_upgrade("hit_and_run") and game.player.is_dashing():
		v = int(round(v * game.aug.v("hit_and_run", "mult")))   # 0.17 Hit and Run
	var got: int = game.earn(v, at, false)
	if game.hud != null:
		game.hud.coin_fly(c["pos"], got)
	game.stats["coins"] = int(game.stats.get("coins", 0)) + 1
	Sfx.play("coin", randf_range(0.95, 1.1), 0.04)


func _draw() -> void:
	Prof.begin(&"draw coins")
	_draw_body()
	Prof.end(&"draw coins")


func _draw_body() -> void:
	var life: float = Balance.econ("coin_life") * game.coin_life_mult()
	for c: Dictionary in items:
		var t: float = float(c["t"])
		if not bool(c["fly"]) and t > life - 5.0 and fmod(t * 6.0, 1.0) < 0.35:
			continue   # blink before it fades
		var pos: Vector2 = (c["pos"] as Vector2).round()
		var v: int = int(c["value"])
		var tier: int = tier_of(v)
		var r: float = [3.0, 4.0, 5.0][tier]
		var bob: float = 0.0 if bool(c["fly"]) else roundf(sin(anim * 4.0 + pos.x) * 1.0)
		draw_set_transform(pos + Vector2(0, 3), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, r, COIN_SHADOW)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 0.38 (jan's pick): painted coins from art/hd2/coin_<tier>, 8 spin / sway frames
		var key: String = "coin_%d" % tier
		if Art.hd2.has(key):
			Art.draw_at_foot(self, "%s@%d" % [key, posmod(int(anim * COIN_FPS + pos.x * 0.37), COIN_FRAMES)], pos + Vector2(0, 3.5 + bob))
			continue
		var spin: float = absf(cos(anim * 3.0 + pos.y * 0.1))
		var w: float = maxf(1.0, r * spin)
		var cp: Vector2 = pos + Vector2(0, -2 + bob)
		draw_set_transform(cp, 0.0, Vector2(w / r, 1.0))
		draw_circle(Vector2.ZERO, r + 1.0, COIN_RIM)
		draw_circle(Vector2.ZERO, r, COIN_GOLD)
		draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.45, COIN_SHINE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
