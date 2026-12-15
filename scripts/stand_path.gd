class_name StandPath
extends RefCounted
## 0.42 Last Stand pathfinding (jan 2026-12-15): ground foes walk a flow field to the keep instead of straight rays.
## The ground comes from the map's walk mask (art/floors/<floor>_walk.png: water and big props blocked, bridges open).
## Towers never block the path (foes stop to break them, as before: Stand._tower_in_way). Walls do: a wall cell costs
## `wall_cost` cells to cross, so a sealed keep makes the foes bash through the cheapest (weakest) wall.
## Flyers ignore all of it. Only maps with `stand.pathfind` use it; everything else keeps its radial lanes.

const INF_D: float = 1.0e9
const NB: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

var cell: float = 6.0
var pad: float = 24.0
var w: int = 0
var h: int = 0
var origin: Vector2 = Vector2.ZERO
var ground: PackedByteArray = PackedByteArray()   # 1 = walkable
var goal: PackedByteArray = PackedByteArray()     # 1 = at the keep's foot ring
var road: PackedByteArray = PackedByteArray()     # 0.44: 1 = on a road / the plaza (cheap to walk)
var offroad: float = 1.0                          # 0.44: cost of a step off the roads (jan: foes keep to the roads)
var loose: float = 0.0                            # 0.44: how far (world units) a foe drifts to its own side of the road
var wall: PackedInt32Array = PackedInt32Array()   # index into wall_keys, or -1
var wall_keys: Array[Vector2i] = []
var dist: PackedFloat32Array = PackedFloat32Array()
var nxt: PackedInt32Array = PackedInt32Array()    # the next cell toward the keep, or -1
var dirty: bool = true
var far: float = 900.0                            # progress = far - distance to the keep


func _init(cfg: Dictionary) -> void:
	cell = float(cfg.get("cell", 6.0))
	offroad = float(cfg.get("offroad", 1.0))
	loose = float(cfg.get("loose", 0.0))
	pad = float(cfg.get("pad", 24.0))
	origin = Balance.VIEW.position - Vector2(pad, pad)   # 0.44: the grid covers the camera's view
	w = int(ceil((Balance.VIEW.size.x + pad * 2.0) / cell))
	h = int(ceil((Balance.VIEW.size.y + pad * 2.0) / cell))
	ground.resize(w * h)
	goal.resize(w * h)
	road.resize(w * h)
	wall.resize(w * h)
	dist.resize(w * h)
	nxt.resize(w * h)
	var mask: Image = Balance.WALK_MASK
	var rx: float = float(Balance.STAND.get("bastion_rx", 30.0)) + 2.0
	var ry: float = float(Balance.STAND.get("bastion_ry", 16.0)) + 2.0
	for y in h:
		for x in w:
			var i: int = y * w + x
			var p: Vector2 = centre(i)
			var ok: bool = true
			if mask != null:
				ok = _open(mask, p)
			var q: Vector2 = (p - Balance.CORE_POS) / Vector2(rx, ry)
			goal[i] = 1 if q.length() <= 1.0 else 0
			ground[i] = 1 if ok or goal[i] == 1 else 0
			wall[i] = -1
			road[i] = 1 if goal[i] == 1 or _on_road(p) else 0


func _on_road(c: Vector2) -> bool:
	var m: Image = Balance.ROAD_MASK
	if m == null:
		return true
	var k: Vector2 = Vector2(m.get_width(), m.get_height()) / Balance.FLOOR_RECT.size
	var q: Vector2 = (c - Balance.FLOOR_RECT.position) * k
	var x: int = int(q.x)
	var y: int = int(q.y)
	if x < 0 or y < 0 or x >= m.get_width() or y >= m.get_height():
		return false
	return m.get_pixel(x, y).r > 0.5


## A cell is ground only when its whole square is walkable on the mask (so foes never clip a river bank).
func _open(mask: Image, c: Vector2) -> bool:
	var k: Vector2 = Vector2(mask.get_width(), mask.get_height()) / Balance.FLOOR_RECT.size
	var o: Vector2 = Balance.FLOOR_RECT.position
	var x0: int = int(floor((c.x - o.x - cell * 0.5) * k.x))
	var x1: int = int(ceil((c.x - o.x + cell * 0.5) * k.x)) - 1
	var y0: int = int(floor((c.y - o.y - cell * 0.5) * k.y))
	var y1: int = int(ceil((c.y - o.y + cell * 0.5) * k.y)) - 1
	for y in range(maxi(0, y0), mini(mask.get_height() - 1, y1) + 1):
		for x in range(maxi(0, x0), mini(mask.get_width() - 1, x1) + 1):
			if mask.get_pixel(x, y).r <= 0.5:
				return false
	return true


func idx(p: Vector2) -> int:
	var x: int = int(floor((p.x - origin.x) / cell))
	var y: int = int(floor((p.y - origin.y) / cell))
	if x < 0 or y < 0 or x >= w or y >= h:
		return -1
	return y * w + x


func centre(i: int) -> Vector2:
	return origin + Vector2((i % w) + 0.5, (i / w) + 0.5) * cell


func walkable(p: Vector2) -> bool:
	var i: int = idx(p)
	return i < 0 or ground[i] == 1


## Walls changed: lay them into the grid (posts + spans with a little thickness) and rebuild the field.
func set_walls(segs: Array, keys: Array[Vector2i]) -> void:
	wall_keys = keys
	for i in wall.size():
		wall[i] = -1
	# segs: [a, b, key index a, key index b] (a == b for a lone post)
	for s: Array in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n: int = maxi(1, int(ceil(a.distance_to(b) / 2.0)))
		for k in n + 1:
			var p: Vector2 = a.lerp(b, float(k) / n)
			var owner: int = int(s[2]) if k * 2 <= n else int(s[3])
			for oy in [-3.0, 0.0, 3.0]:
				for ox in [-3.0, 0.0, 3.0]:
					var i: int = idx(p + Vector2(ox, oy))
					if i >= 0 and goal[i] == 0:
						wall[i] = owner
	dirty = true


## Dijkstra from the keep's foot ring over 8 neighbours. No corner cutting past water or walls.
func rebuild(wall_cost: Callable) -> void:
	dirty = false
	var n: int = w * h
	var heap_i: PackedInt32Array = PackedInt32Array()
	var heap_d: PackedFloat32Array = PackedFloat32Array()
	for i in n:
		dist[i] = INF_D
		nxt[i] = -1
		if goal[i] == 1:
			dist[i] = 0.0
			_push(heap_i, heap_d, i, 0.0)
	var cost_of: Dictionary = {}
	for k in wall_keys.size():
		cost_of[k] = float(wall_cost.call(k))
	while heap_i.size() > 0:
		var i: int = heap_i[0]
		var d: float = heap_d[0]
		_pop(heap_i, heap_d)
		if d > dist[i]:
			continue
		var x: int = i % w
		var y: int = i / w
		for k in 8:
			var o: Vector2i = NB[k]
			var nx: int = x + o.x
			var ny: int = y + o.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j: int = ny * w + nx
			if ground[j] == 0:
				continue
			var step: float = 1.0 if k < 4 else 1.4142
			if road[j] == 0:
				step *= offroad
			if k >= 4:
				var a: int = y * w + nx
				var b: int = ny * w + x
				if ground[a] == 0 or ground[b] == 0 or wall[a] >= 0 or wall[b] >= 0:
					continue
			if wall[j] >= 0:
				step += float(cost_of.get(wall[j], 50.0))
			var nd: float = d + step
			if nd < dist[j] - 0.001:
				dist[j] = nd
				nxt[j] = i
				_push(heap_i, heap_d, j, nd)


func _push(hi: PackedInt32Array, hd: PackedFloat32Array, i: int, d: float) -> void:
	hi.append(i)
	hd.append(d)
	var c: int = hi.size() - 1
	while c > 0:
		var p: int = (c - 1) / 2
		if hd[p] <= hd[c]:
			break
		var ti: int = hi[p]
		hi[p] = hi[c]
		hi[c] = ti
		var td: float = hd[p]
		hd[p] = hd[c]
		hd[c] = td
		c = p


func _pop(hi: PackedInt32Array, hd: PackedFloat32Array) -> void:
	var last: int = hi.size() - 1
	hi[0] = hi[last]
	hd[0] = hd[last]
	hi.resize(last)
	hd.resize(last)
	var c: int = 0
	while true:
		var l: int = c * 2 + 1
		if l >= last:
			break
		var m: int = l
		if l + 1 < last and hd[l + 1] < hd[l]:
			m = l + 1
		if hd[c] <= hd[m]:
			break
		var ti: int = hi[m]
		hi[m] = hi[c]
		hi[c] = ti
		var td: float = hd[m]
		hd[m] = hd[c]
		hd[c] = td
		c = m


## Distance to the keep (world units) from p, INF off the field.
func dist_at(p: Vector2) -> float:
	var i: int = idx(p)
	if i < 0:
		return INF_D
	return dist[i] * cell


## Where a foe at p should head next (a few cells ahead, for smooth lines). Returns [point, wall key index or -1, at goal].
func steer(p: Vector2) -> Array:
	var i: int = idx(p)
	if i < 0:
		# off the grid (beyond the pad): walk straight in
		return [p.move_toward(Balance.CORE_POS, 12.0), -1, false]
	if goal[i] == 1:
		return [p, -1, true]
	if dist[i] >= INF_D:
		return [_nearest_open(i), -1, false]
	var j: int = i
	var target: Vector2 = p
	for k in 3:
		var n2: int = nxt[j]
		if n2 < 0:
			break
		if wall[n2] >= 0:
			if k == 0:
				return [centre(n2), wall[n2], false]
			break
		# look a few cells ahead for smooth lines, but only while the straight line stays on open ground
		if k > 0 and not _clear(p, centre(n2)):
			break
		j = n2
		target = centre(j)
		if goal[j] == 1:
			break
	return [target, -1, false]


## The centre of the next cell toward the keep (a safe short step), or of p's own cell.
func next_centre(p: Vector2) -> Vector2:
	var i: int = idx(p)
	if i < 0:
		return p
	return centre(nxt[i]) if nxt[i] >= 0 else centre(i)


func _clear(a: Vector2, b: Vector2) -> bool:
	var n: int = maxi(1, int(a.distance_to(b) / 2.0))
	for k in range(1, n + 1):
		var i: int = idx(a.lerp(b, float(k) / n))
		if i >= 0 and (ground[i] == 0 or wall[i] >= 0):
			return false
	return true


## A foe on blocked ground (pushed into the river): the closest cell that has a path.
func _nearest_open(i: int) -> Vector2:
	var x0: int = i % w
	var y0: int = i / w
	for r in range(1, 12):
		var best: int = -1
		var bd: float = INF_D
		for y in range(y0 - r, y0 + r + 1):
			for x in range(x0 - r, x0 + r + 1):
				if x < 0 or y < 0 or x >= w or y >= h:
					continue
				var j: int = y * w + x
				if dist[j] < bd:
					bd = dist[j]
					best = j
		if best >= 0:
			return centre(best)
	return Balance.CORE_POS


## A point `d` world units back up the field from p (pull-backs, pushes), never onto water.
func back_from(p: Vector2, d: float) -> Vector2:
	var q: Vector2 = p
	var left: float = d
	while left > 0.0:
		var i: int = idx(q)
		if i < 0:
			break
		var best: int = -1
		var bd: float = dist[i]
		var x: int = i % w
		var y: int = i / w
		for k in 8:
			var nx: int = x + NB[k].x
			var ny: int = y + NB[k].y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j: int = ny * w + nx
			if ground[j] == 1 and wall[j] < 0 and dist[j] < INF_D and dist[j] > bd:
				bd = dist[j]
				best = j
		if best < 0:
			break
		var c: Vector2 = centre(best)
		left -= q.distance_to(c)
		q = c
	return q
