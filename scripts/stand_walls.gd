class_name StandWalls
extends Node2D
## 0.42 Last Stand walls (jan 2026-12-15): cheap stone segments built in the placement view on maps with
## `stand.walls`. One segment = one post on a grid round the keep (24 art px = 18 world apart); neighbouring posts join
## with a span. Walls block the flow field (StandPath); when every way in is sealed, foes bash the weakest wall.
## A segment cracks at 50% and breaks at 15% (looks only) and turns to rubble at 0. Numbers: arena table stand.walls.
## Art: art/walls/ (ChatGPT's placeholder set, manifest.json; jan said a rework is coming, so the look is a setting).

const DIR: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const STATES: Array[String] = ["intact", "cracked", "broken"]
const TEXEL: float = 0.75          # one wall art px in world units (the floor's 854x480 art on the 640x360 world)

var stand: Stand
var game: Game
var posts: Dictionary = {}         # Vector2i -> {"hp": float, "max": float, "new": bool}
var built: int = 0                 # segments built in this shop
var rubble: Array[Dictionary] = [] # {"pos": Vector2, "t": float}
var meta: Dictionary = {}
var tex: Dictionary = {}
var hit_flash: Dictionary = {}     # Vector2i -> time left


func _init(s: Stand) -> void:
	stand = s
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func cfg() -> Dictionary:
	return Balance.STAND.get("walls", {})


static func on() -> bool:
	return Balance.MODE == "stand" and not cfg().is_empty()


func num(key: String, fallback: float) -> float:
	return float(cfg().get(key, fallback))


func step() -> float:
	return num("step", 18.0)


func world(p: Vector2i) -> Vector2:
	return Balance.CORE_POS + Vector2(p) * step()


func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - Balance.CORE_POS) / step()).round())


func reset() -> void:
	posts.clear()
	rubble.clear()
	hit_flash.clear()
	built = 0
	_changed()


# ================================================================ art
func _art(key: String) -> Texture2D:
	if tex.has(key):
		return tex[key]
	if meta.is_empty():
		var f: FileAccess = FileAccess.open("res://art/walls/manifest.json", FileAccess.READ)
		if f != null:
			meta = (JSON.parse_string(f.get_as_text()) as Dictionary).get("sprites", {})
	var t: Texture2D = null
	if meta.has(key) and ResourceLoader.exists("res://art/walls/%s.png" % key):
		t = load("res://art/walls/%s.png" % key) as Texture2D
	tex[key] = t
	return t


func _look() -> String:
	return String(cfg().get("look", "vesper"))


func _stamp(key: String, at: Vector2, mod: Color) -> void:
	var t: Texture2D = _art(key)
	if t == null:
		return
	var m: Dictionary = meta[key]
	var top_left: Vector2 = at - Vector2(float(m["fx"]), float(m["fy"])) * TEXEL
	var sz: Vector2 = Vector2(t.get_width(), t.get_height()) * TEXEL
	draw_texture_rect(t, Rect2(top_left + Vector2(0.75, 1.5), sz), false, Color(0.08, 0.04, 0.11, 0.45 * mod.a))
	draw_texture_rect(t, Rect2(top_left, sz), false, mod)


func _state(p: Vector2i) -> int:
	var d: Dictionary = posts[p]
	var k: float = float(d["hp"]) / maxf(1.0, float(d["max"]))
	return 0 if k > 0.5 else (1 if k > 0.15 else 2)


func _draw() -> void:
	if not on():
		return
	var look: String = _look() + "_base_"
	for r: Dictionary in rubble:
		_stamp(look + "rubble", r["pos"], Color(1, 1, 1, clampf(float(r["t"]), 0.0, 1.0)))
	var order: Array = posts.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var ghost: Vector2i = stand.shop.wall_ghost if stand.shop != null else Vector2i(-999, -999)
	for p: Vector2i in order:
		for i in 2:
			var q: Vector2i = p + DIR[i]
			if posts.has(q):
				var st: int = maxi(_state(p), _state(q))
				var mod: Color = Color(1.4, 1.1, 1.0) if hit_flash.has(p) or hit_flash.has(q) else Color(1, 0.92, 0.88)
				_stamp(look + ("span0_" if i == 0 else "span90_") + STATES[st], (world(p) + world(q)) * 0.5, mod)
	for p2: Vector2i in order:
		var mod2: Color = Color(1.4, 1.1, 1.0) if hit_flash.has(p2) else Color(1, 0.92, 0.88)
		_stamp(look + "post_" + STATES[_state(p2)], world(p2), mod2)
	if ghost.x > -999 and stand.phase == "place" and stand.shop.wall_mode:
		var ok: bool = can_build(ghost) == ""
		_stamp(look + "post_intact", world(ghost), Color(0.62, 1, 0.81, 0.7) if ok else Color(1, 0.45, 0.4, 0.6))
	# health ticks on damaged segments while fighting
	if stand.phase == "":
		for p3: Vector2i in order:
			var d: Dictionary = posts[p3]
			var k: float = float(d["hp"]) / maxf(1.0, float(d["max"]))
			if k < 0.999:
				var at: Vector2 = world(p3) + Vector2(-6, 3)
				draw_rect(Rect2(at, Vector2(12, 2)), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(at, Vector2(12.0 * k, 2)), Color("8fe4ff") if k > 0.5 else Color("e0483a"))


# ================================================================ building
## "" when a segment may go on cell p, else the reason.
func can_build(p: Vector2i) -> String:
	if posts.has(p):
		return "taken"
	var at: Vector2 = world(p)
	var m: float = num("edge", 10.0)
	var pr: Rect2 = game.play_rect()
	if at.x < pr.position.x + m or at.y < pr.position.y + 20.0 or at.x > pr.end.x - m or at.y > pr.end.y - m:
		return "edge"
	var k: Vector2 = Vector2(p) / Vector2(num("keep_rx", 3.9), num("keep_ry", 2.1))
	if k.length() <= 1.0:
		return "keep"
	if stand.path != null and not stand.path.walkable(at):
		return "ground"
	for t: Tower in game.towers:
		if t.turret:
			continue
		if t.position.distance_to(at) < Balance.TOWER_RADIUS + num("tower_gap", 6.0):
			return "tower"
	for w: Tower in stand.wrecks:
		if w.position.distance_to(at) < Balance.TOWER_RADIUS + num("tower_gap", 6.0):
			return "tower"
	return ""


## Too close to a wall for a tower? (placement_block hook)
func blocks_tower(at: Vector2) -> bool:
	for p: Vector2i in posts:
		if world(p).distance_to(at) < Balance.TOWER_RADIUS + num("tower_gap", 6.0):
			return true
	return false


func price() -> int:
	return int(num("cost", 15.0))


func left() -> int:
	return int(num("per_shop", 12.0)) - built


func build(p: Vector2i) -> bool:
	if can_build(p) != "" or left() <= 0 or game.gold < price():
		return false
	game.gold -= price()
	var mx: float = num("hp", 160.0) * (1.0 + num("per_chapter", 0.35) * game.stand.chapter_k())
	posts[p] = {"hp": mx, "max": mx, "new": true}
	built += 1
	Sfx.play("place", 1.5)
	_changed()
	return true


func remove(p: Vector2i) -> bool:
	if not posts.has(p):
		return false
	var d: Dictionary = posts[p]
	var back: int = price() if bool(d["new"]) else int(round(price() * num("refund_old", 0.5) * float(d["hp"]) / maxf(1.0, float(d["max"]))))
	if bool(d["new"]):
		built -= 1
	game.earn(back, world(p) + Vector2(0, -12))
	posts.erase(p)
	Sfx.play("ui_click", 0.8)
	_changed()
	return true


## A new shop: this shop's segments become old ones, the cap resets.
func on_shop_open() -> void:
	built = 0
	for p: Vector2i in posts:
		(posts[p] as Dictionary)["new"] = false


# ================================================================ fighting
## The cost (in field cells) of breaking through segment k: weak walls are the cheap way in.
func cost_of(k: int) -> float:
	var keys: Array[Vector2i] = stand.path.wall_keys
	if k < 0 or k >= keys.size() or not posts.has(keys[k]):
		return 0.0
	var d: Dictionary = posts[keys[k]]
	return num("break_base", 25.0) + num("break_hp", 40.0) * float(d["hp"]) / maxf(1.0, float(d["max"]))


func hit(k: int, e: Enemy, dt: float) -> void:
	var keys: Array[Vector2i] = stand.path.wall_keys
	if k < 0 or k >= keys.size() or not posts.has(keys[k]):
		stand.path.dirty = true
		return
	var p: Vector2i = keys[k]
	var f: Dictionary = Stand.sect("foe")
	var mult: float = float(f.get("tower_dps_mult", 1.0)) * (float(f.get("heavy_tower_mult", 2.0)) if e.kind == "heavy" or e.is_boss() else 1.0)
	mult *= float(e.def.get("wall_mult", 1.0))
	var dmg: float = e.base_stat("core_dps") * (1.5 if e.elite else 1.0) * mult * dt
	damage(p, dmg)


func damage(p: Vector2i, dmg: float) -> void:
	if not posts.has(p):
		return
	var d: Dictionary = posts[p]
	var before: int = _state(p)
	d["hp"] = float(d["hp"]) - dmg
	hit_flash[p] = 0.08
	if float(d["hp"]) <= 0.0:
		posts.erase(p)
		rubble.append({"pos": world(p), "t": 6.0})
		game.fx.text(world(p) + Vector2(0, -16), "BREACH", Color("ff9a7a"), 8, 0.9)
		Sfx.play("bash", 1.1)
		_changed()
	elif _state(p) != before:
		Sfx.play("thump", 0.9)
		stand.path.dirty = true   # weaker wall = cheaper way in


func update(dt: float) -> void:
	for p: Variant in hit_flash.keys():
		hit_flash[p] = float(hit_flash[p]) - dt
		if float(hit_flash[p]) <= 0.0:
			hit_flash.erase(p)
	for i in range(rubble.size() - 1, -1, -1):
		rubble[i]["t"] = float(rubble[i]["t"]) - dt * 0.05
		if float(rubble[i]["t"]) <= 0.0:
			rubble.remove_at(i)
	queue_redraw()


## Lay the walls into the flow field: each post, plus a span to each right / down neighbour.
func _changed() -> void:
	queue_redraw()
	if stand.path == null:
		return
	var keys: Array[Vector2i] = []
	var at: Dictionary = {}
	for p: Vector2i in posts:
		at[p] = keys.size()
		keys.append(p)
	var segs: Array = []
	for p2: Vector2i in posts:
		segs.append([world(p2), world(p2), at[p2], at[p2]])
		for i in 2:
			var q: Vector2i = p2 + DIR[i]
			if posts.has(q):
				segs.append([world(p2), world(q), at[p2], at[q]])
	stand.path.set_walls(segs, keys)


# ================================================================ save
func snapshot() -> Dictionary:
	var out: Array = []
	for p: Vector2i in posts:
		var d: Dictionary = posts[p]
		out.append([p.x, p.y, float(d["hp"]), float(d["max"]), bool(d["new"])])
	return {"posts": out, "built": built}


func apply(d: Dictionary) -> void:
	posts.clear()
	for v: Variant in d.get("posts", []):
		var a: Array = v
		posts[Vector2i(int(a[0]), int(a[1]))] = {"hp": float(a[2]), "max": float(a[3]), "new": bool(a[4])}
	built = int(d.get("built", 0))
	_changed()
