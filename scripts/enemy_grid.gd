class_name EnemyGrid
extends RefCounted
## Broad phase used only during C.D.S. and bolt updates. The caller still tests the exact hit shape.

const CELL_SIZE: float = 32.0
const EDGE_PADDING: float = 0.01

var dirty: bool = true
var _active: bool = false
var _buckets: Dictionary[Vector2i, Array] = {}
var _radius: float = 0.0
var _candidates: Array[Enemy] = []


func begin() -> void:
	_active = true
	dirty = true


func end() -> void:
	_active = false
	_candidates.clear()


func spawned(foe: Enemy) -> void:
	if _active:
		# The original loop visits enemies appended during a hit (e.g. Broodsack mites).
		_candidates.append(foe)
		dirty = true


func query(foes: Array[Enemy], a: Vector2, b: Vector2, reach: float, radius_factor: float) -> Array[Enemy]:
	if not _active or foes.size() < 12:
		return foes
	if dirty:
		_rebuild(foes)
	var pad: Vector2 = Vector2.ONE * (reach + _radius * radius_factor + EDGE_PADDING)
	var lo: Vector2i = _cell(a.min(b) - pad)
	var hi: Vector2i = _cell(a.max(b) + pad)
	_candidates.clear()
	var occupied_cells: int = 0
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var cell: Vector2i = Vector2i(x, y)
			if _buckets.has(cell):
				_candidates.append_array(_buckets[cell])
				occupied_cells += 1
	# UIDs follow the append order of the live array, including pooled spawns.
	if occupied_cells > 1:
		_candidates.sort_custom(func(left: Enemy, right: Enemy) -> bool: return left.uid < right.uid)
	return _candidates


func _rebuild(foes: Array[Enemy]) -> void:
	_buckets.clear()
	_radius = 0.0
	for foe: Enemy in foes:
		if foe.dead:
			continue
		var cell: Vector2i = _cell(foe.position)
		if not _buckets.has(cell):
			_buckets[cell] = []
		_buckets[cell].append(foe)
		_radius = maxf(_radius, foe.radius)
	dirty = false


static func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
