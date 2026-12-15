class_name Tower
extends Node2D
## A placed tower: automatic basic attack plus a special that fires when the player
## ENTERS its activation zone while it is ready. Staying inside never re-triggers.
## Each tower has two upgrade paths (3 tiers each) that change how it behaves.

var game: Game
var kind: String = "ballista"
var def: Dictionary = {}
var home: Vector2 = Vector2.ZERO   # 0.16: where the tower stands (free placement); a cancelled drag returns here
var levels: Array[int] = [0, 0, 0]   # upgrade tier per path (0.36: three paths, at most two used)
var first_path: int = -1         # path upgraded first (breaks look ties)
var target_mode: String = ""      # 0.37: "first" / "strong" / "group" (towers that pick a target; "" for Bell, C.D.S.)
var last_pick: Enemy = null       # 0.37: the foe the last basic attack picked (the head follows it in Grouped mode)
var invested: int = 0             # gold spent on this tower (price + upgrades)
var pop_stack: int = 0            # 0.25: upgrade name pop-ups in a row stack upwards instead of on top of each other
var pop_stack_t: float = 0.0
var overcharge: int = 0           # 0.25: Overcharge levels bought (late gold sink, once both paths are done)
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
var rest_t: float = 0.0           # 0.15 Rest Stop: time stood still in this zone
var rested: bool = false          # 0.15 Rest Stop: used this wave
var pop_t: float = 0.0            # 0.15: bought or upgraded: the sprite bounces
var mlv: int = 0                  # 0.40 Last Stand: merged level 1-3 (0 = Normal mode); its upgrade tiers come from the merge recipe
const POP_TIME := 0.35
var specials_fired: int = 0
var wave_specials: int = 0
var ghost_inside: bool = false     # 0.17 Ghost Runner
var unmoved_waves: int = 0         # 0.17 Rent Control: waves cleared since placed or moved        # 0.17 Underdog: specials fired this wave
var shock_count: int = 0          # Coil Overload counter
# 0.28 Prism Relay: the beam's target and charge (charge 1 = base damage, up to ramp_max)
var beam_target: Enemy = null
var beam2_target: Enemy = null
var beam_ramp: float = 1.0
var break_until: float = -1.0   # 0.34 Prism Break: extra beams until this run time
var beam_vis: float = 0.0          # looks only: how long the beam line still shows
var beam_uid: int = -1
var beam2_uid: int = -1
# 0.28 Kite Winch: tethered foes and their time left
var tethers: Array[Enemy] = []
var tether_left: Array[float] = []
var tether_uid: Array[int] = []
var tether_tick: float = 0.0
var p36: Dictionary = {}   # 0.36 third-path state (timers, swarm kites, Iron Maiden), cleared each wave by Paths36.reset
var flooded: bool = false          # 0.30 Tidemill Floodway: on the flooded shelf (no attacks, no specials)
var special_kills: int = 0        # 0.14 Ratio: foes killed by this tower's specials
var fresh_paint: bool = false     # 0.14 Fresh Paint: placed or moved this build phase
var keg_boost: bool = false       # 0.20 Keg Stand: a keg by this tower was stamped out
var anim: float = 0.0
var aim: Vector2 = Vector2.RIGHT
# 0.16 motion (looks only): head turn, tracked foe, recoil and swing clocks
var head_angle: float = -PI * 0.5
var aim_goal: float = -PI * 0.5
var scan_base: float = -PI * 0.5
var aim_dx: float = 0.0
var track: Enemy = null
var track_t: float = 0.0
var idle_t: float = 0.0
var fire_t: float = 9.0
var spec_t: float = 9.0
var swing_t: float = 9.0
var swing_a: float = 0.0
var glint_t: float = 0.0
var smoke_t: float = 0.0
var lane_sample_pos: Vector2 = Vector2.INF
var lane_sample_range: float = 0.0
var lane_samples: Array = []
var total_damage: float = 0.0
var _damage_window := DamageWindow.new()
# 0.39 Last Stand: towers have health; foes break them into wrecks (rebuilt in the shop). The runner's shot is a
# hidden `turret` tower on the keep (not in Game.towers).
var hp: float = 0.0
var hp_max: float = 0.0
var wrecked: bool = false
var turret: bool = false
var hurt_t: float = 0.0
# 0.43 Last Stand tower fun (TowerFun)
var tf_shots: int = 0              # basic attacks fired (every Nth is heavy)
var tf_heavy: bool = false         # the attack being fired now is the heavy one
var tf_half: bool = false          # Twin trait's second, weaker attack
var tf_zaps: int = 0               # Coil hits (every 3rd stuns)
var tf_kills: int = 0              # veteran kills (ranks), summed on merges
var tf_drag_t: float = 0.0         # Kite Winch drag-back timer
var tf_thorn: float = 0.0          # Thorned trait: bite damage waiting to be dealt back
var trait_id: String = ""             # D2 trait id from an L2/L3 shop tower ("" = none)


func setup(g: Game, k: String, at: Vector2) -> void:
	game = g
	z_index = 1
	glint_t = randf() * 2.2
	set_kind(k)
	move_to(at)


func set_kind(k: String) -> void:
	kind = k
	def = Balance.TOWERS[k]
	if not Balance.targets(k):
		target_mode = ""
	elif target_mode == "":
		target_mode = Balance.default_target_mode(k)
	attack_timer = 0.3
	queue_redraw()


## 0.37: next target mode (First -> Strongest -> Grouped -> First). Returns false for towers that do not target.
func cycle_target() -> bool:
	if not Balance.targets(kind):
		return false
	var modes: Array = Balance.TARGETING["modes"]
	target_mode = String(modes[(modes.find(target_mode) + 1) % modes.size()])
	return true


func lvl(path: int) -> int:
	return levels[path]


func set_level(path: int, level: int) -> void:
	if first_path < 0 and level > 0:
		first_path = path
	levels[path] = level
	if level == 0 and levels.max() == 0:
		first_path = -1
	queue_redraw()


## Value `key` from upgrade tier `level` of `path` (0.0 if missing).
func tv(path: int, level: int, key: String) -> float:
	return float(Balance.tier(kind, path, level).get(key, 0.0))


func attack_range() -> float:
	var r: float = float(def.get("range", 0.0))
	if kind == "ballista" and lvl(1) >= 1:
		r *= tv(1, 1, "range_mult")
	if kind == "prism" and lvl(1) >= 2:
		r *= tv(1, 2, "range_mult")
	if game != null:
		r *= game.range_mult(self)
	return r


## Sprite for the current upgrade stage: the higher path decides the look
## (tiers 1-2 = stage 1, tier 3 = stage 2); a tie keeps the path bought first.
func look_key() -> String:
	var p: int = 0
	for q in range(1, levels.size()):
		if lvl(q) > lvl(p) or (lvl(q) == lvl(p) and lvl(q) > 0 and first_path == q):
			p = q
	var l: int = lvl(p)
	var key: String = kind if l <= 0 else "%s_%d_%d" % [kind, p, 1 if l <= 2 else 2]
	if not Art.tex.has(key):
		key = kind
	# 0.39 Last Stand: the dark-fantasy look (art/hd2/<key>_dk) when the mode is on
	if Balance.MODE == "stand" and Art.hd2.has(key + "_dk"):
		return key + "_dk"
	return key


## 0.16: towers stand anywhere valid (Game.placement_block). Close Quarters and Lane Watch
## check the position: within NEAR_CORE_DIST of the core / LANE_SIDE_DIST of a lane.
func move_to(at: Vector2) -> void:
	home = at
	position = at
	near_core = Game.is_near_core(at)
	lane_side = Game.is_lane_side(at)
	flooded = game != null and game.on_flooded_shelf(at)


## A drag that ends nowhere valid puts the tower back where it stood.
func return_home() -> void:
	position = home


func is_ready() -> bool:
	return cooldown <= 0.0


func color() -> Color:
	return def["color"]


func log_damage(amount: float, t: float) -> void:
	total_damage += amount
	_damage_window.add(t, amount)


## Damage per second over the last `window` seconds of wave time.
func dps(now: float) -> float:
	return _damage_window.dps(now)


func update(delta: float) -> void:
	anim += delta
	motion(delta)
	fire_flash = maxf(0.0, fire_flash - delta)
	beam_vis = maxf(0.0, beam_vis - delta)
	special_flash = maxf(0.0, special_flash - delta)
	denied_flash = maxf(0.0, denied_flash - delta)
	ready_pop = maxf(0.0, ready_pop - delta)
	pop_t = maxf(0.0, pop_t - delta)
	pop_stack_t -= delta
	if pop_stack_t <= 0.0:
		pop_stack = 0
	hurt_t = maxf(0.0, hurt_t - delta)
	jam_t = maxf(0.0, jam_t - delta)
	if cooldown <= 0.0 and game.state == Game.State.WAVE:
		ready_wait += delta
	if cooldown > 0.0:
		var cd0: float = cooldown
		cooldown -= delta * game.cooldown_rate(self)
		if game.tf_on:
			game.tf.charge_tick(self, cd0, cooldown)
		if cooldown <= 0.0:
			cooldown = 0.0
			ready_pop = 0.5
			# 0.15: a little sparkle burst on the zone edge when it becomes ready
			for i in 10:
				var sa: float = i * TAU / 10.0
				game.fx.add_spark({"pos": position + Vector2.from_angle(sa) * game.zone_radius(), "vel": Vector2.from_angle(sa) * 30.0,
					"t": 0.0, "dur": 0.45, "col": color().lightened(0.5)})
			Sfx.play("ready", 1.0 + 0.1 * Balance.TOWER_ORDER.find(kind), 0.1)
	attack_timer -= delta
	if attack_timer <= 0.0 and jam_t <= 0.0 and not flooded:
		var interval: float = float(def.get("interval", def.get("pulse_interval", 1.0)))
		interval *= game.attack_interval_mult(self)
		if game.tf_on:
			game.tf.before_attack(self)
		var shot: bool = game.tower_basic_attack(self)
		if game.tf_on:
			game.tf.after_attack(self, shot)
		if shot:
			attack_timer = interval
			fired()
			if Sfx.has_sound("shot_" + kind):   # 0.44: Last Stand bank only
				Sfx.play("shot_" + kind, 1.0, 0.05)
		else:
			attack_timer = 0.15
	queue_redraw()


func _draw() -> void:
	Prof.begin(&"draw towers")
	_draw_body()
	Prof.end(&"draw towers")


func _draw_body() -> void:
	if wrecked:
		_draw_wreck()
		return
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
				# 0.15: a ready zone breathes and glows (no READY label over the sprite any more)
				var breath: float = 0.5 + 0.5 * sin(anim * 3.2)
				draw_circle(Vector2.ZERO, zr, Color(c, 0.12 + 0.1 * breath))
				draw_circle(Vector2.ZERO, zr * (0.55 + 0.1 * breath), Color(c.lightened(0.3), 0.06 + 0.05 * breath))
				draw_arc(Vector2.ZERO, zr, 0.0, TAU, 48, Color(c.lightened(0.25 * breath), 0.95), 2.0)
				draw_arc(Vector2.ZERO, zr + 2.0 + 3.0 * breath, 0.0, TAU, 48, Color(c, 0.25 + 0.2 * (1.0 - breath)), 1.0)
				for i in 3:
					var sa2: float = anim * 1.4 + i * TAU / 3.0
					var sp: Vector2 = Vector2.from_angle(sa2) * zr
					draw_rect(Rect2(sp - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1, 1, 1, 0.85))
					draw_rect(Rect2(sp - Vector2(0.5, 2.5), Vector2(1, 5)), Color(c.lightened(0.5), 0.8))
			if ready_pop > 0.0:
				draw_arc(Vector2.ZERO, zr + (0.5 - ready_pop) * 30.0, 0.0, TAU, 40, Color(1, 1, 1, ready_pop * 2.0), 2.0)
		else:
			# 0.25: a cooling zone is grey with a filling pie in the tower colour (reads at a glance)
			draw_circle(Vector2.ZERO, zr, Color(0.0, 0.0, 0.0, 0.25))
			draw_arc(Vector2.ZERO, zr, 0.0, TAU, 40, Color(0.5, 0.5, 0.58, 0.6), 1.0)
			var frac: float = 1.0 - cooldown / maxf(0.01, cooldown_total)
			if frac > 0.01:
				var pie: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
				var segs: int = maxi(2, int(32.0 * frac))
				for i in segs + 1:
					pie.append(Vector2.from_angle(-PI / 2.0 + TAU * frac * i / segs) * (zr - 1.0))
				draw_colored_polygon(pie, Color(c, 0.1))
			draw_arc(Vector2.ZERO, zr, -PI / 2.0, -PI / 2.0 + TAU * frac, 40, Color(c, 0.85), 2.0)
		if denied_flash > 0.0:
			draw_arc(Vector2.ZERO, zr, 0.0, TAU, 40, Color(1, 0.2, 0.2, denied_flash * 2.0), 2.0)
	else:
		_dashed_circle(zr, Color(c, 0.45), 16)
		if game.state == Game.State.BUILD and game.focus_tower() == self:
			draw_arc(Vector2.ZERO, zr + 3.0, 0.0, TAU, 40, Color(1, 1, 1, 0.7 + 0.3 * sin(anim * 6.0)), 1.0)
			if kind != "bell" and attack_range() > 0.0:
				draw_arc(Vector2.ZERO, attack_range(), 0.0, TAU, 64, Color(c, 0.25), 1.0)
	# 0.25: hold Alt (show_ranges) to see every tower's attack range, in a wave too
	if kind != "bell" and attack_range() > 0.0 and InputMap.has_action("show_ranges") and Input.is_action_pressed("show_ranges"):
		draw_arc(Vector2.ZERO, attack_range(), 0.0, TAU, 64, Color(c, 0.45), 1.0)
	# ---- tier 3 crest: a coloured halo under the tower
	for p in levels.size():
		if lvl(p) >= 3:
			var pc: Color = Balance.path_color(kind, p)
			draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, Color(pc, 0.8), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ---- body
	var hd: bool = Art.hd2.has(look_key())
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 10.0 if hd else 12.0, Color(0, 0, 0, 0.3 if hd else 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var dim: bool = in_wave and not is_ready()
	var mod: Color = Color.WHITE
	if dim:
		mod = Balance.MOTION.get("dim", Color(0.82, 0.83, 0.92))
	if jam_t > 0.0:
		mod = Color(0.55, 0.5, 0.5)
	if flooded:
		mod = Color(0.55, 0.7, 0.85)
	if special_flash > 0.15:
		mod = Color(1.7, 1.7, 1.7)   # a bright blink as the special goes off
	if hurt_t > 0.0:
		mod = Color(1.6, 0.7, 0.6)   # 0.39 Last Stand: hit by a foe
	# ground shadow, cast down-right (light comes from the top-left)
	draw_set_transform(Vector2(1.5, 5.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 10.5 if hd else 12.0, Color(0.04, 0.02, 0.08, 0.3 if hd else 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var look: String = look_key()
	var key: String = look
	if kind == "cds":
		key = dispense_key(key)
	elif kind == "prism" or kind == "spore" or kind == "winch":
		key = frame_key28(key)
	var P: Dictionary = Art.tower_parts(key)
	# 0.16: firing squashes the tower on its base (the Mortar squashes hard and springs back);
	# a special squashes harder. Buying or upgrading makes it bounce (pop_t).
	var kick: float = clampf(1.0 - fire_t / 0.14, 0.0, 1.0)
	var sk: float = clampf(1.0 - spec_t / 0.3, 0.0, 1.0)
	var sq: Vector2 = Vector2(1.0 + 0.03 * kick + 0.07 * sk, 1.0 - 0.04 * kick - 0.1 * sk)
	if kind == "mortar":
		var k2: float = maxf(kick, sk * 1.3)
		var q: float = clampf(fire_t / 0.35, 0.0, 1.0)
		var spring: float = sin(q * TAU) * (1.0 - q)
		sq = Vector2(1.0 + 0.08 * k2 - 0.04 * spring, 1.0 - 0.12 * k2 + 0.06 * spring)
	if pop_t > 0.0:
		var pk: float = 1.0 - pop_t / POP_TIME
		var b: float = sin(pk * PI * 2.0) * (1.0 - pk) * 0.25
		sq = Vector2(1.0 - b * 0.6, 1.0 + b)
	# sprites sit on their base: bottom edge 4 px below the tower centre; (0, 0) is that base here
	draw_set_transform(Vector2(0, 4.0), 0.0, sq)
	if Art.hd2.has(look) and kind != "coil":
		_draw_hd2(look, key, mod, kick, sk)
	elif P.is_empty():
		Art.draw_sprite(self, key, Vector2(0, -Art.height(key) * 0.5), special_flash > 0.12 or fire_flash > 0.08, false, mod, Art.WORLD)
	elif P.has("orb"):
		_draw_coil(P, mod)
	else:
		_draw_head(P, key, mod, kick, sk)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ---- upgrade pips: one column per path in use (left = the lower path, right = the higher one)
	var col_i: int = 0
	for p in levels.size():
		if lvl(p) <= 0:
			continue
		var pc2: Color = Balance.path_color(kind, p)
		var x: float = -13.0 if col_i == 0 else 11.0
		col_i += 1
		for i in lvl(p):
			draw_rect(Rect2(x, -4.0 - i * 4.0, 2, 3), Color(0.08, 0.06, 0.08))
			draw_rect(Rect2(x, -4.0 - i * 4.0, 2, 2), pc2)
	# 0.25: Overcharge levels as gold studs under the base
	for i in mini(overcharge, 6):
		var ox: float = (i - (mini(overcharge, 6) - 1) * 0.5) * 4.0
		draw_rect(Rect2(ox - 1.5, 8.0, 3, 3), Color(0.1, 0.07, 0.02))
		draw_rect(Rect2(ox - 1.0, 8.0, 2, 2), Color("ffd84a"))
	# 0.39 Last Stand: a health bar once the tower has been hit
	if hp_max > 0.0 and hp < hp_max - 0.5:
		var hk: float = clampf(hp / hp_max, 0.0, 1.0)
		draw_rect(Rect2(-10, 11, 20, 3), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-9.5, 11.5, 19.0 * hk, 2), Color("8cf06b") if hk > 0.5 else (Color("ffd84a") if hk > 0.25 else Color("ff5a4a")))
	if game.tf_on:
		game.tf.draw_badges(self)   # 0.43: veteran chevrons + trait gem
	# ---- labels
	if flooded and in_wave:
		Hud.text(self, Vector2(0, -26), "FLOODED", 7, Color("8fc3d6"), HORIZONTAL_ALIGNMENT_CENTER)
	elif jam_t > 0.0 and in_wave:
		Hud.text(self, Vector2(0, -26), "JAMMED %.0f" % ceilf(jam_t), 7, Color("ff9a5a"), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and not is_ready():
		Hud.text(self, Vector2(0, -26), str(ceili(cooldown)), 8, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	elif in_wave and is_ready() and player_inside:
		Fx.outlined(self, Vector2(0, -28), "STEP OUT", 7, c.lightened(0.3), 0.95)


## 0.39 Last Stand: a broken tower: its sprite squashed low and darkened, rubble and a wisp of smoke.
## In the shop the HUD offers the rebuild.
func _draw_wreck() -> void:
	draw_set_transform(Vector2(1.5, 5.0), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 11.0, Color(0.04, 0.02, 0.08, 0.35))
	draw_set_transform(Vector2(0, 4.0), 0.0, Vector2(1.08, 0.45))
	var look: String = look_key()
	if Art.hd2.has(look) and kind != "coil" and kind != "ballista" and kind != "mortar" and kind != "bell":
		Art.draw_at_foot(self, frame_key28(look) if kind in ["prism", "spore", "winch"] else (dispense_key(look) if kind == "cds" else look), Vector2.ZERO, false, false, Color(0.38, 0.34, 0.4))
	elif Art.hd2.has(look) and kind != "coil":
		var k2: String = Art.aim_key(look, -PI * 0.5) if kind != "bell" else Art.swing_key(look, 0.3)
		Art.draw_at_foot(self, k2, Vector2.ZERO, false, false, Color(0.38, 0.34, 0.4))
	else:
		Art.draw_sprite(self, look, Vector2(0, -Art.height(look) * 0.5), false, false, Color(0.38, 0.34, 0.4), Art.WORLD)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rocks: Array[Vector2] = [Vector2(-8, 4), Vector2(7, 5), Vector2(-3, 7), Vector2(4, 1), Vector2(-6, -1)]
	for i in rocks.size():
		draw_rect(Rect2(rocks[i] - Vector2(1.5, 1), Vector2(3 + i % 2, 2)), Color("2e2a36"))
		draw_rect(Rect2(rocks[i] - Vector2(1.5, 1), Vector2(2, 1)), Color("5a5662"))
	var st: float = fmod(anim_wreck(), 2.0)
	draw_circle(Vector2(sin(st * 3.0) * 2.0, -6.0 - st * 8.0), 2.0 + st, Color(0.3, 0.28, 0.32, 0.35 * (1.0 - st / 2.0)))
	if game.state == Game.State.BUILD and game.stand != null and game.stand.on():
		Fx.outlined(self, Vector2(0, -16), "REBUILD %dg" % game.stand.rebuild_cost(self), 7, Color("ffd84a"), 0.95)


func anim_wreck() -> float:
	return float(Time.get_ticks_msec()) / 1000.0 + position.x * 0.01


## 0.28: the 4 action frames of the Prism Relay (charge glow), Spore Still (puff) and Kite Winch
## (spool turning). Looks only.
func frame_key28(key: String) -> String:
	var f: int = 0
	match kind:
		"prism":
			if spec_t < 0.35:
				f = 3
			elif beam_vis > 0.0:
				f = 1 + mini(1, int(game.prism_charge(self) * 2.0))
		"spore":
			if spec_t < 0.4:
				f = 3
			elif fire_t < 0.45:
				f = 1 + int(fire_t / 0.15) % 3
		"winch":
			if spec_t < 0.4 or not tethers.is_empty():
				f = int(anim * (12.0 if spec_t < 0.4 else 5.0)) % 4
	var k: String = "%s@%d" % [key, f]
	return k if Art.tex.has(k) else key


## 0.28: the Prism beam(s) and Kite Winch tethers, drawn from the tower (looks only).
func _draw_lines28() -> void:
	if game.state != Game.State.WAVE:
		return
	var m: Vector2 = muzzle() - Vector2(0, 4)
	if kind == "prism" and beam_vis > 0.0:
		var ch: float = game.prism_charge(self)
		var a: float = clampf(beam_vis / 0.32, 0.0, 1.0)
		for bt: Enemy in [beam_target, beam2_target]:
			if bt == null or not is_instance_valid(bt) or bt.dead:
				continue
			var to: Vector2 = bt.body() - position - Vector2(0, 4)
			var w: float = 1.2 + ch * 1.8
			draw_line(m, to, Color(color(), 0.25 * a), w * 3.0)
			draw_line(m, to, Color(color().lerp(Color("ffd4ed"), ch), 0.9 * a), w)
			draw_line(m, to, Color(1, 1, 1, 0.8 * a), maxf(0.6, w * 0.35))
			draw_circle(to, 1.5 + ch * 2.0, Color(1, 0.95, 1, 0.7 * a))
	elif kind == "winch":
		for e: Enemy in tethers:
			if not is_instance_valid(e) or e.dead:
				continue
			var to2: Vector2 = e.body() - position - Vector2(0, 4)
			var mid: Vector2 = (m + to2) * 0.5 + Vector2(0, 6.0 + sin(anim * 3.0) * 1.5)   # a little sag
			var pts: PackedVector2Array = PackedVector2Array([m, m.lerp(mid, 0.5) + Vector2(0, 1.5), mid, mid.lerp(to2, 0.5) + Vector2(0, 1.5), to2])
			draw_polyline(pts, Color(0.1, 0.07, 0.05, 0.5), 2.0)
			draw_polyline(pts, Color("cfaf7b"), 1.0)


## 0.17 C.D.S.: the 4-frame dispense (cage drops out, a new one slides in) after each throw.
func dispense_key(key: String) -> String:
	var step: float = float(Balance.MOTION.get("cds_frame", 0.15))
	var f: int = 0
	if fire_t < step * 3.0:
		f = 1 + int(fire_t / step)
	var k: String = "%s@%d" % [key, f]
	return k if Art.tex.has(k) else key


func _dashed_circle(r: float, col: Color, segments: int) -> void:
	for i in segments:
		var a0: float = i * TAU / segments + anim * 0.6
		draw_arc(Vector2.ZERO, r, a0, a0 + TAU / segments * 0.5, 4, col, 1.0)


# ================================================================ 0.16 tower motion
## Looks only: none of this changes when or where a tower attacks (see Balance.MOTION).

func _mv(k: String, d: float) -> float:
	return float(Balance.MOTION.get(k, d))


## Top-left of the look's sprite with the base at (0, 0), snapped to the texel grid.
func _tl0(P: Dictionary) -> Vector2:
	var T: float = float(P.get("texel", Art.HD_TEXEL))
	if P.has("foot"):
		return (-(P["foot"] as Vector2) * T / T).round() * T
	return (Vector2(-float(P["w"]) * T * 0.5, -float(P["h"]) * T) / T).round() * T


## 0.24 style-B towers: one rendered view per aim step (Ballista, Mortar), per swing angle (Bell) or
## dispense frame (C.D.S.). Looks only: the attack never waits for the picture.
func _draw_hd2(look: String, key: String, mod: Color, kick: float, sk: float) -> void:
	var flashing: bool = special_flash > 0.12 or fire_flash > 0.08
	var in_wave: bool = game.state == Game.State.WAVE
	var off: Vector2 = Vector2.ZERO
	match kind:
		"ballista":
			var row: int = 0
			if fire_t < 0.28:
				row = 1   # empty right after the shot
			elif fire_t < 0.5:
				row = 2   # the next bolt slides in
			key = Art.aim_key(look, head_angle, row)
			off = -Vector2.from_angle(head_angle) * (kick * 1.2 + sk * 1.6)
		"mortar":
			key = Art.aim_key(look, head_angle)
		"bell":
			var ang: float = swing_a * sin(swing_t * 16.0) * exp(-swing_t * 3.5)
			if in_wave and is_ready():
				ang += sin(anim * 1.3 + position.x) * 0.04
			key = Art.swing_key(look, ang)
	Art.draw_at_foot(self, key, off, flashing, false, mod)
	_draw_lines28()
	if not in_wave or not is_ready() or jam_t > 0.0:
		return
	# a glint at the muzzle while the special is ready
	var m: Vector2 = muzzle() - Vector2(0, 4)
	var g: float = fmod(glint_t, 2.2)
	if g < 0.25:
		var s: float = sin(g / 0.25 * PI) * 3.0
		draw_rect(Rect2(m.x - s, m.y - 0.4, s * 2.0, 0.8), Color(1, 1, 1, 0.95))
		draw_rect(Rect2(m.x - 0.4, m.y - s, 0.8, s * 2.0), Color(1, 1, 1, 0.95))


## Where the head turns, relative to the tower centre.
func head_pivot() -> Vector2:
	var hl: String = look_key()
	if Art.hd2.has(hl):
		return Vector2(0, 4) + Art.hd2_point(hl, "pivot")
	var P: Dictionary = Art.tower_parts(hl)
	if P.has("pivot"):
		return Vector2(0, 4) + _tl0(P) + (P["pivot"] as Vector2) * Art.HD_TEXEL
	return Vector2(0, -12)


## Where shots leave the tower (bolt tip, mortar mouth, coil orb), relative to the tower centre.
func muzzle() -> Vector2:
	var ml: String = look_key()
	if Art.hd2.has(ml):
		var idx: int = 0
		if kind == "ballista" or kind == "mortar":
			idx = posmod(roundi(head_angle / TAU * 32.0), 32)
		return Vector2(0, 4) + Art.hd2_point(ml, "muzzle", idx)
	var P: Dictionary = Art.tower_parts(ml)
	if P.has("orb"):
		var o: Rect2i = P["orb"]
		return Vector2(0, 4) + _tl0(P) + (Vector2(o.position) + Vector2(o.size) * 0.5) * Art.HD_TEXEL
	match kind:
		"ballista":
			return head_pivot() + Vector2.from_angle(head_angle) * 10.0
		"mortar":
			var tl: float = tilt()
			return head_pivot() + Vector2(sin(tl), -cos(tl)) * 7.0
	return head_pivot()


func tilt() -> float:
	return clampf(aim_dx / _mv("mortar_tilt_dx", 140.0), -1.0, 1.0) * _mv("mortar_tilt", 0.32)


## The Ballista head jumps onto the aim the moment it shoots (shots are never held back for it).
func snap_aim() -> void:
	if aim == Vector2.ZERO:
		return
	head_angle = aim.angle()
	aim_goal = head_angle
	scan_base = head_angle
	idle_t = 0.0


## A basic attack went off: recoil, flash and smoke (Bell: it swings and rings).
func fired() -> void:
	if kind == "prism":
		return   # 0.28: the beam ticks four times a second; it shows as the beam, not as shots
	fire_flash = 0.12
	fire_t = 0.0
	var fx: Fx = game.fx
	var m: Vector2 = position + muzzle()
	match kind:
		"ballista":
			fx.flash(m, 2.2, 0.07, Color("fff6d8"))
			fx.spark_dir(m, Color("ffe2a8"), 3, 30.0, head_angle, 0.5, 0.25, 1.0)
		"mortar":
			fx.flash(m + Vector2(0, -1), 4.0, 0.08, Color("fff2d0"))
			fx.smoke(m + Vector2(0, -1), 7, Color(0.75, 0.72, 0.76, 0.55), 2.5, 14.0, 2.2, 0.7)
			fx.dust(position + Vector2(0, 4), 5, 10.0)
		"coil":
			fx.flash(m, 3.5, 0.08, Color("e0fbff"))
		"cds":
			fx.dust(position + Vector2(0, 4), 3, 6.0)
		"bell":
			swing_t = 0.0
			swing_a = _mv("bell_swing", 0.32)
			fx.ring(position, 2.0, float(def.get("pulse_radius", 72.0)) * 0.78, 0.62, Color("fff1b8", 0.8), 1.0, 0.85)
			fx.sound_waves(position + Vector2(0, -12), 0.5, Color("f4d24a"))


## The special went off: a bigger kick plus each tower's own burst.
func special_fired() -> void:
	special_flash = 0.25
	spec_t = 0.0
	fire_t = 0.0
	var fx: Fx = game.fx
	if kind == "ballista":
		snap_aim()
	var m: Vector2 = position + muzzle()
	match kind:
		"ballista":
			fx.flash(m, 5.0, 0.12, Color("fff6d8"))
			fx.spark_dir(m, Color("fff1b8"), 6, 50.0, head_angle, 0.6)
		"mortar":
			fx.flash(m, 6.0, 0.12, Color("fff2d0"))
			fx.smoke(m, 12, Color(0.75, 0.72, 0.76, 0.55), 3.0, 22.0, 2.6, 0.9)
		"coil":
			fx.flash(m, 9.0, 0.18, Color("e0fbff"))
			fx.ring(m, 2.0, 16.0, 0.3, Color("9ff0ff"), 1.5)
		"cds":
			fx.dust(position + Vector2(0, 4), 6, 10.0)
			fx.spark(m, color().lightened(0.4), 6, 50.0)
		"prism":
			fx.flash(m, 9.0, 0.18, Color("ffd4ed"))
			fx.ring(m, 2.0, 18.0, 0.3, color(), 1.5)
		"spore":
			fx.smoke(m, 10, Color(0.72, 0.83, 0.45, 0.6), 3.0, 18.0, 2.6, 0.8)
		"winch":
			fx.dust(position + Vector2(0, 4), 6, 10.0)
			fx.spark(m, Color("cfaf7b"), 5, 40.0)
		"bell":
			swing_t = 0.0
			swing_a = _mv("bell_swing_special", 0.55)
			fx.ring(position, 4.0, 70.0, 0.75, Color("fff1b8"), 1.5, 0.85)
			fx.flash(position + Vector2(0, -10), 16.0, 0.15, Color("fff6c8", 0.8))
			fx.sound_waves(position + Vector2(0, -12), 0.6, Color("ffd84a"))
			for i in 10:
				var a: float = randf() * TAU
				fx.add_spark({"pos": position + Vector2(cos(a) * 20.0, sin(a) * 14.0 - 6.0), "vel": Vector2(cos(a) * 26.0, sin(a) * 18.0 - 14.0),
					"drag": 0.94, "t": 0.0, "dur": 0.8, "col": Color("ffd84a") if i % 2 == 1 else Color.WHITE, "size": 1.5})


func motion(delta: float) -> void:
	fire_t += delta
	spec_t += delta
	swing_t += delta
	glint_t += delta
	track_t -= delta
	if track_t <= 0.0:
		track_t = 0.1
		track = game.track_target(self)
	if track != null and (not is_instance_valid(track) or track.dead):
		track = null
	if track != null:
		var lead: float = 0.15 if kind == "ballista" else 0.6
		var tp: Vector2 = track.body() + track.vel * lead
		aim_goal = (tp - position - head_pivot()).angle()
		aim_dx = tp.x - position.x
		idle_t = 0.0
		scan_base = aim_goal
	else:
		idle_t += delta
		var idle_delay: float = _mv("idle_delay", 0.8)
		if kind == "ballista" and idle_t > idle_delay:
			aim_goal = scan_base + sin((idle_t - idle_delay) * 0.9) * _mv("idle_sweep", 0.6)
		if kind == "mortar":
			aim_dx = lerpf(aim_dx, 0.0, minf(1.0, delta * 2.0))
	if kind == "ballista" or (kind == "mortar" and Art.hd2.has(look_key())):
		var turn: float = _mv("turn_rate", 9.0) * delta * (1.0 if kind == "ballista" else 0.5)
		head_angle = wrapf(head_angle + clampf(angle_difference(head_angle, aim_goal), -turn, turn), -PI, PI)
	if game.state != Game.State.WAVE:
		return
	smoke_t -= delta
	if smoke_t > 0.0:
		return
	var m: Vector2 = position + muzzle()
	if kind == "mortar" and not is_ready():
		smoke_t = 0.18
		game.fx.add_puff({"pos": m + Vector2(randf_range(-1, 1), 0), "vel": Vector2(randf_range(-2, 2), -10), "drag": 0.98,
			"t": 0.0, "dur": 1.0, "col": Color(0.59, 0.57, 0.63, 0.5), "size": 1.4})
	elif kind == "coil":
		smoke_t = randf_range(0.06, 0.16) if is_ready() else randf_range(0.3, 0.6)
		var a: float = randf() * TAU
		game.fx.add_spark({"pos": m + Vector2.from_angle(a) * 4.0, "vel": Vector2.from_angle(a) * 8.0 + Vector2(0, -4),
			"t": 0.0, "dur": 0.25, "col": Color("c8f4ff") if is_ready() else Color("5a8aa0"), "size": 1.0})


func _draw_head(P: Dictionary, key: String, mod: Color, kick: float, sk: float) -> void:
	var T: float = Art.HD_TEXEL
	var tl: Vector2 = _tl0(P)
	var size: Vector2 = Vector2(float(P["w"]), float(P["h"])) * T
	draw_texture_rect(P["base"], Rect2(tl, size), false, mod)
	var in_wave: bool = game.state == Game.State.WAVE
	var ang: float = 0.0
	var off: Vector2 = Vector2.ZERO
	var frame: int = 0
	match kind:
		"ballista":
			ang = head_angle + PI * 0.5
			off = -Vector2.from_angle(head_angle) * (kick * 1.6 + sk * 2.2)
			frame = 0 if fire_t < 0.28 else (1 if fire_t < 0.5 else 2)
		"mortar":
			ang = tilt()
			off = Vector2(0, kick * 1.5 + sk * 2.0)
		"bell":
			ang = swing_a * sin(swing_t * 16.0) * exp(-swing_t * 3.5)
			if in_wave and is_ready():
				ang += sin(anim * 1.3 + position.x) * 0.04
	var R: Dictionary = Art.head_tex(key, ang, frame)
	if R.is_empty():
		return
	var hp: Vector2 = tl + (P["pivot"] as Vector2) * T + off
	var sz: float = float(R["n"]) * T
	var at: Vector2 = ((hp - Vector2(sz, sz) * 0.5) / T).round() * T
	if kind == "ballista":
		draw_texture_rect(R["tex"], Rect2(at + Vector2(1.5, 2.25), Vector2(sz, sz)), false, Color(0.08, 0.04, 0.1, 0.4))
	draw_texture_rect(R["tex"], Rect2(at, Vector2(sz, sz)), false, mod)
	var m: Vector2 = hp
	if kind == "ballista":
		m = hp + Vector2.from_angle(head_angle) * 10.0
		if spec_t < 0.18:
			draw_circle(m, 4.0 + spec_t * 14.0, Color(1.0, 0.93, 0.63, 0.4 + 0.4 * sin(spec_t * 80.0)))
	elif kind == "mortar":
		m = hp + Vector2(sin(ang), -cos(ang)) * 7.0
	else:
		m = hp + Vector2(-3, 6)
	if not in_wave or not is_ready() or jam_t > 0.0:
		return
	var g: float = fmod(glint_t, 2.2)
	if g < 0.25:
		var s: float = sin(g / 0.25 * PI) * 3.0
		draw_rect(Rect2(m.x - s, m.y - 0.4, s * 2.0, 0.8), Color(1, 1, 1, 0.95))
		draw_rect(Rect2(m.x - 0.4, m.y - s, 0.8, s * 2.0), Color(1, 1, 1, 0.95))
	if kind == "mortar":
		var fl: bool = sin(anim * 40.0) > 0.0
		draw_rect(Rect2(m.x + 3.0, m.y - 2.0 + (0.0 if fl else 0.75), 1.5, 1.5), Color("ffd84a") if fl else Color("ff7a3c"))


func _draw_coil(P: Dictionary, mod: Color) -> void:
	var T: float = float(P.get("texel", Art.HD_TEXEL))
	var tl: Vector2 = _tl0(P)
	var size: Vector2 = Vector2(float(P["w"]), float(P["h"])) * T
	var o: Rect2i = P["orb"]
	var in_wave: bool = game.state == Game.State.WAVE
	var lit: bool = is_ready() or not in_wave
	draw_texture_rect(P["full"] if lit else P["dark"], Rect2(tl, size), false, mod)
	var orect: Rect2 = Rect2(tl + Vector2(o.position) * T, Vector2(o.size) * T)
	if not lit:
		# the orb fills up from the bottom as the special recharges
		var fr: float = clampf(1.0 - cooldown / maxf(0.01, cooldown_total), 0.0, 1.0)
		var rows: int = roundi(o.size.y * fr)
		if rows > 0:
			draw_texture_rect_region(P["full"], Rect2(orect.position.x, orect.end.y - rows * T, orect.size.x, rows * T),
				Rect2(o.position.x, o.end.y - rows, o.size.x, rows), mod)
		draw_rect(Rect2(orect.position.x + 0.75, orect.end.y - rows * T - 0.3, orect.size.x - 1.5, 0.6), Color(0.78, 0.96, 1.0, 0.8))
	var m: Vector2 = orect.get_center()
	var wind: float = -1.0
	var wt: float = _mv("coil_wind", 0.12)
	if in_wave and track != null and jam_t <= 0.0 and attack_timer <= wt:
		wind = clampf(1.0 - attack_timer / wt, 0.0, 1.0)
	var glow: float = (0.22 + 0.08 * sin(anim * 5.0)) if lit else 0.08
	if wind >= 0.0:
		glow += 0.4
	draw_circle(m, orect.size.x * 0.9, Color(0.59, 0.92, 1.0, glow * 0.45))
	draw_circle(m, orect.size.x * 0.55, Color(0.59, 0.92, 1.0, glow * 0.55))
	if wind >= 0.0:
		# a charge light climbs the column, then the orb flashes and the bolt goes
		var yy: float = lerpf(-6.0, m.y + orect.size.y * 0.4, wind)
		draw_rect(Rect2(m.x - 2.5, yy - 0.6, 5.0, 1.2), Color(0.86, 0.98, 1.0, 0.9))
		draw_rect(Rect2(m.x - 3.5, yy + 1.5, 7.0, 0.8), Color(0.63, 0.92, 1.0, 0.5))
		draw_circle(m, orect.size.x * 0.35 * wind, Color(1, 1, 1, 0.7))
	if in_wave and is_ready():
		for i in 3:
			var a: float = anim * 3.0 + i * TAU / 3.0
			draw_rect(Rect2(m.x + cos(a) * orect.size.x * 0.62 - 0.6, m.y + sin(a) * orect.size.y * 0.5 - 0.6, 1.2, 1.2), Color("e0fbff"))
	if in_wave and track != null and is_instance_valid(track) and randf() < 0.5:
		var ta: float = (track.body() - position - Vector2(0, 4) - m).angle()
		var p0: Vector2 = m + Vector2.from_angle(ta) * orect.size.x * 0.5
		draw_line(p0, p0 + Vector2.from_angle(ta + randf_range(-0.6, 0.6)) * 4.0, Color(0.78, 0.96, 1.0, 0.8), 0.8)
