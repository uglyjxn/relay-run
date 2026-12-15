extends Node
## chud-run balance sheet (autoload "Balance").
## Every tunable number lives in the .tres tables in res://data/ (open them in the Godot
## inspector or a text editor). This script only loads them and exposes the values,
## so tuning never requires touching game logic.

const MAPS_TABLE := "res://data/maps.tres"
const TABLES := {
	"arena": "res://data/arena.tres",
	"towers": "res://data/towers.tres",
	"enemies": "res://data/enemies.tres",
	"waves": "res://data/waves.tres",
	"augments": "res://data/augments.tres",
	"characters": "res://data/characters.tres",
	"contracts": "res://data/contracts.tres",
}

# ---------------------------------------------------------------- maps (data/maps.tres)
var MAPS: Array = []               # [{id, name, desc, arena, waves}] in title-screen order (Normal maps only)
var STAND_MAPS: Array = []         # 0.39: Last Stand maps (mode "stand" in maps.tres), their own map select
var STAND_ONLY: bool = false       # 0.41 (jan): the build offers only Last Stand; maps.tres -> stand_only
var MAP_ID: String = ""            # the map whose arena and waves are loaded
var MODE: String = ""              # 0.39: "" = Normal, "stand" = Last Stand (from the loaded map)
var STAND: Dictionary = {}         # 0.39 Last Stand numbers (the arena table's "stand" dict)
var STAND_WAVES: Dictionary = {}   # 0.39 Last Stand spawner: budget ramp, formations, bosses (the wave table)
var _ALL_MAPS: Array = []

# ---------------------------------------------------------------- arena (data/arena.tres or the map's table)
var ARENA: Vector2 = Vector2(640, 360)
var PLAY_TOP: float = 24.0
var PLAY_BOTTOM: float = 340.0
var CORE_POS: Vector2 = Vector2(320, 188)
var CORE_RADIUS: float = 17.0
var CORE_HP: float = 150.0
var LANES: Array = []
var LANE_NAMES: Array = []
var HUNTER_SPAWNS: Array = []
var FLYER_SPAWNS: Array = []
var BUILD_SPOTS: Array = []   # 0.16: no longer shown; suggested positions for the autopilot and pre-0.16 saves
var TOWER_SPACING: float = 22.0   # 0.16 free placement: least distance between two tower centres
var LANE_CLEAR: float = 22.0      # ... between a tower centre and a lane's centre line
var CORE_CLEAR: float = 32.0      # ... between a tower centre and the core
var NEAR_CORE_DIST: float = 110.0
var LANE_SIDE_DIST: float = 58.0
var TIGHT_CIRCUIT_DIST: float = 150.0
var ZONE_RADIUS: float = 26.0
var TOWER_RADIUS: float = 10.0
var PLAYER: Dictionary = {}
var JUICE: Dictionary = {}
var AMBIENCE: Dictionary = {}       # 0.18 ground life (pigeons, leaves, bugs) and plain-ground details, see arena.tres
var WAYSTONES: Dictionary = {}     # 0.31 Waystone Divide: the linked pair of runner warp stones (arena table)
var FLOODWAY: Dictionary = {}      # 0.30 Tidemill Floodway: shelves, floors per flooded side, swap timing (arena table)
var SWITCHYARD: Dictionary = {}    # 0.30 Cinder Switchyard: signal levers, floors per signal, reserve bonus (arena table)
var FLOOR: String = ""            # "town" = Old Town Square art in art/floors/, "" = plain tiles
var DAY_NIGHT: Dictionary = {}     # day-to-night steps for the floor, see arena.tres
## 0.26: where towers may stand, painted by the map maker (art/floors/<floor>_build.png, 2 world units per
## texel, white = build ground). null = everywhere (the game still checks the lane, core, edges and spacing).
var BUILD_MASK: Image = null
## 0.27 cliff moves: where the runner climbs / hops (art/floors/<floor>_cliff.png from the map maker, 2 world units
## per texel): r = on a cliff face, g = height above the foot of the face (0..1), b = face height in world units / 64.
var CLIFF_MASK: Image = null
var VIEW: Rect2 = Rect2(0, 0, 640, 360)   # 0.44: the world rect the camera shows (Last Stand maps zoom out: arena "view")
var VIEW_ZOOM: float = 1.0                 # 0.44: camera zoom = 640 / VIEW width
var FLOOR_RECT: Rect2 = Rect2(0, 0, 640, 360)   # 0.44: where the floor art (and every map mask) lies in the world
var ROAD_MASK: Image = null                # 0.44 Last Stand pathfinding: roads foes prefer (<floor>_road.png)
var WALK_MASK: Image = null   # 0.42 Last Stand pathfinding: where ground foes can walk (<floor>_walk.png)

# ---------------------------------------------------------------- towers (data/towers.tres)
var TOWER_ORDER: Array = []
var TOWERS: Dictionary = {}
var ECONOMY: Dictionary = {}
var MOTION: Dictionary = {}   # 0.16 tower motion (looks only)
var TARGETING: Dictionary = {}   # 0.37 per-tower target modes (First / Strongest / Grouped)
var TOWER_FUN: Dictionary = {}   # 0.43 Last Stand tower fun (towers.tres -> last_stand, scripts/tower_fun.gd)

# ---------------------------------------------------------------- enemies & waves
var ENEMIES: Dictionary = {}
var ELITE: Dictionary = {}
var CROWNS: Dictionary = {}
var COUNTER_CROWN: Dictionary = {}
var CORE_REFLECT: Dictionary = {}   # 0.33b: a foe hitting the core takes that damage back
var CONTRACTS: Dictionary = {}
var WAVES: Array = []
var ENDLESS: Dictionary = {}   # 0.19: the map's Endless settings (its wave table, key "endless")

# ---------------------------------------------------------------- augments (data/augments.tres)
var AUGMENTS: Dictionary = {}
var AUGMENT_CHOICES: int = 3
var REROLLS_PER_SLOT: int = 1
var FROZEN_SLOT_REROLLS: int = 0
var RARITIES: Dictionary = {}
var SETS: Dictionary = {}
var WAVE_COUNT_MULT: float = 1.0
var WAVE_GAP_MULT: float = 1.0
var WAVE_HP_SCALE: float = 1.0

# ---------------------------------------------------------------- runners (data/characters.tres, 0.13)
var DRAFT_EVERY: int = 1   # 0.20: a draft after waves 1, 1 + n, 1 + 2n, ...
var CHARACTER_ORDER: Array = []
var CHARACTERS: Dictionary = {}
var DEFAULT_CHARACTER: String = "chuddy"


func _init() -> void:
	var m: BalanceTable = load(MAPS_TABLE) as BalanceTable
	if m != null:
		_ALL_MAPS = m.data.get("maps", [])
		STAND_ONLY = bool(m.data.get("stand_only", false))
		for mp: Dictionary in _ALL_MAPS:
			if String(mp.get("mode", "")) == "stand":
				STAND_MAPS.append(mp)
			else:
				MAPS.append(mp)
	var t: Dictionary = _table("towers")
	TOWER_ORDER = t["order"]
	TOWERS = t["towers"]
	ECONOMY = t["economy"]
	MOTION = t.get("motion", {})
	TARGETING = t.get("targeting", {})
	TOWER_FUN = t.get("last_stand", {})
	var e: Dictionary = _table("enemies")
	ENEMIES = e["enemies"]
	ELITE = e["elite"]
	CROWNS = e["crowns"]
	COUNTER_CROWN = e["counter_crown"]
	CORE_REFLECT = e.get("core_reflect", {"mult": 0.0, "every": 0.5})
	CONTRACTS = _table("contracts")
	var g: Dictionary = _table("augments")
	AUGMENTS = g["augments"]
	AUGMENT_CHOICES = int(g["choices"])
	REROLLS_PER_SLOT = int(g["rerolls_per_slot"])
	FROZEN_SLOT_REROLLS = int(g["frozen_slot_rerolls"])
	DRAFT_EVERY = maxi(1, int(g.get("draft_every", 1)))
	RARITIES = g["rarities"]
	SETS = g["sets"]
	var ch: Dictionary = _table("characters")
	CHARACTER_ORDER = ch["order"]
	CHARACTERS = ch["characters"]
	DEFAULT_CHARACTER = String(ch.get("default", "chuddy"))
	select_map(default_map())


func default_map() -> String:
	var m: BalanceTable = load(MAPS_TABLE) as BalanceTable
	var id: String = String(m.data.get("default", "")) if m != null else ""
	if id == "" and not MAPS.is_empty():
		id = String(MAPS[0]["id"])
	return id


func has_map(id: String) -> bool:
	return _find_map(id) >= 0


func _find_map(id: String) -> int:
	for i in _ALL_MAPS.size():
		if String(_ALL_MAPS[i]["id"]) == id:
			return i
	return -1


## 0.39: true for a Last Stand map id.
func is_stand_map(id: String) -> bool:
	var i: int = _find_map(id)
	return i >= 0 and String(_ALL_MAPS[i].get("mode", "")) == "stand"


func stand_map_index(id: String) -> int:
	for i in STAND_MAPS.size():
		if String(STAND_MAPS[i]["id"]) == id:
			return i
	return -1


func map_index(id: String) -> int:
	for i in MAPS.size():
		if String(MAPS[i]["id"]) == id:
			return i
	return -1


func map_info(id: String = "") -> Dictionary:
	var i: int = _find_map(MAP_ID if id == "" else id)
	return _ALL_MAPS[i] if i >= 0 else {}


func map_name(id: String = "") -> String:
	return String(map_info(id).get("name", "?"))


## Load a map's arena and wave tables (title-screen map selector, saves, --map=).
## Unknown ids fall back to the default map. Everything reads these values live.
func select_map(id: String) -> void:
	if not has_map(id):
		id = default_map()
	MAP_ID = id
	var info: Dictionary = map_info(id)
	var a: Dictionary = _load(String(info.get("arena", TABLES["arena"])))
	ARENA = a["arena"]
	VIEW = Rect2(Vector2.ZERO, ARENA)
	FLOOR_RECT = VIEW
	if a.has("view"):
		var vv: Array = a["view"]
		VIEW = Rect2(float(vv[0]), float(vv[1]), float(vv[2]), float(vv[3]))
		FLOOR_RECT = VIEW
		if a.has("floor_rect"):
			var fv: Array = a["floor_rect"]
			FLOOR_RECT = Rect2(float(fv[0]), float(fv[1]), float(fv[2]), float(fv[3]))
	VIEW_ZOOM = ARENA.x / VIEW.size.x
	PLAY_TOP = float(a["play_top"])
	PLAY_BOTTOM = float(a["play_bottom"])
	CORE_POS = a["core_pos"]
	CORE_RADIUS = float(a["core_radius"])
	CORE_HP = float(a["core_hp"])
	LANES = a["lanes"]
	LANE_NAMES = a.get("lane_names", [])
	MODE = String(info.get("mode", ""))
	STAND = a.get("stand", {})
	if MODE == "stand":
		LANES = stand_lanes()
	HUNTER_SPAWNS = a["hunter_spawns"]
	FLYER_SPAWNS = a.get("flyer_spawns", [])
	BUILD_SPOTS = a["build_spots"]
	TOWER_SPACING = float(a.get("tower_spacing", 22.0))
	LANE_CLEAR = float(a.get("lane_clear", 22.0))
	CORE_CLEAR = float(a.get("core_clear", 32.0))
	NEAR_CORE_DIST = float(a["near_core_dist"])
	LANE_SIDE_DIST = float(a["lane_side_dist"])
	TIGHT_CIRCUIT_DIST = float(a["tight_circuit_dist"])
	ZONE_RADIUS = float(a["zone_radius"])
	TOWER_RADIUS = float(a["tower_radius"])
	PLAYER = a["player"]
	JUICE = a["juice"]
	FLOOR = String(a.get("floor", ""))
	SWITCHYARD = a.get("switchyard", {})
	FLOODWAY = a.get("floodway", {})
	WAYSTONES = a.get("waystones", {})
	DAY_NIGHT = a.get("day_night", {})
	AMBIENCE = a.get("ambience", {})
	BUILD_MASK = null
	if bool(a.get("build_mask", false)) and FLOOR != "":
		BUILD_MASK = load("res://art/floors/%s_build.png" % FLOOR) as Image
	WALK_MASK = null
	if (a.get("stand", {}) as Dictionary).has("pathfind") and FLOOR != "":
		WALK_MASK = load("res://art/floors/%s_walk.png" % FLOOR) as Image
	ROAD_MASK = null
	if (a.get("stand", {}) as Dictionary).has("pathfind") and FLOOR != "" and ResourceLoader.exists("res://art/floors/%s_road.png" % FLOOR):
		ROAD_MASK = load("res://art/floors/%s_road.png" % FLOOR) as Image
	CLIFF_MASK = null
	if bool(a.get("cliff_mask", false)) and FLOOR != "":
		CLIFF_MASK = load("res://art/floors/%s_cliff.png" % FLOOR) as Image
	var wv: Dictionary = _load(String(info.get("waves", TABLES["waves"])))
	WAVES = wv["waves"]
	ENDLESS = wv.get("endless", {})
	WAVE_COUNT_MULT = float(wv.get("count_mult", 1.0))
	WAVE_GAP_MULT = float(wv.get("gap_mult", 1.0))
	WAVE_HP_SCALE = float(wv.get("hp_scale", 1.0))
	STAND_WAVES = wv.get("stand", {})


## 0.39 Last Stand: no roads. Foes walk straight in from every screen edge, so the mode makes `lanes` radial
## lanes (lane 0 starts east, then clockwise), each from just outside the screen to the bastion's foot ring
## (an ellipse, rx x ry). The lane systems (progress, First targeting, pull-backs, C.D.S. throws) keep working.
func stand_lanes() -> Array:
	var out: Array = []
	var n: int = int(STAND.get("lanes", 64))
	var margin: float = float(STAND.get("spawn_margin", 14.0))
	var rx: float = float(STAND.get("bastion_rx", 30.0))
	var ry: float = float(STAND.get("bastion_ry", 16.0))
	var c: Vector2 = CORE_POS
	var ok: Array = STAND.get("lane_ok", [])   # 0.41: maps with baked props only send foes down the clear rays
	for i in n:
		if not ok.is_empty() and not ok.has(i):
			continue
		var d: Vector2 = Vector2.from_angle(TAU * i / n)
		# where the ray leaves the screen rectangle (+ margin)
		var v0: Vector2 = VIEW.position   # 0.44: rays leave the camera's view, not the old 640 x 360 screen
		var v1: Vector2 = VIEW.end
		var tx: float = INF if absf(d.x) < 0.0001 else ((v1.x + margin - c.x) / d.x if d.x > 0.0 else (v0.x - margin - c.x) / d.x)
		var ty: float = INF if absf(d.y) < 0.0001 else ((v1.y + margin - c.y) / d.y if d.y > 0.0 else (v0.y - margin - c.y) / d.y)
		var start: Vector2 = c + d * minf(tx, ty)
		var k: float = 1.0 / sqrt(pow(d.x / rx, 2.0) + pow(d.y / ry, 2.0))
		out.append([start, c + d * k])
	return out


## 0.41: the Last Stand lane nearest to a direction from the keep (radians). Maps with `lane_ok` leave gaps, so the
## lanes are no longer evenly spread round the circle.
func stand_lane_at(a: float) -> int:
	var n: int = LANES.size()
	if (STAND.get("lane_ok", []) as Array).is_empty():
		return posmod(roundi(a / TAU * n), n)
	var best: int = 0
	var gap: float = INF
	for i in n:
		var la: float = ((LANES[i] as Array)[0] as Vector2 - CORE_POS).angle()
		var g: float = absf(angle_difference(a, la))
		if g < gap:
			gap = g
			best = i
	return best


## 0.39: Last Stand value (arena table "stand" dict), with a fallback.
func stand(key: String, fallback: Variant = 0.0) -> Variant:
	return STAND.get(key, fallback)


## 0.26: false on water, hedges, cliff faces, flower beds and big props (the map's build mask).
func build_ground(p: Vector2) -> bool:
	if BUILD_MASK == null:
		return true
	var k: Vector2 = Vector2(BUILD_MASK.get_width(), BUILD_MASK.get_height()) / FLOOR_RECT.size
	var q: Vector2 = p - FLOOR_RECT.position
	var x: int = clampi(int(q.x * k.x), 0, BUILD_MASK.get_width() - 1)
	var y: int = clampi(int(q.y * k.y), 0, BUILD_MASK.get_height() - 1)
	return BUILD_MASK.get_pixel(x, y).r > 0.5


## 0.27: the cliff face under `p`: Vector2(height above its foot 0..1, face height in world units), or
## Vector2(-1, 0) off the faces (and on maps without a cliff mask).
func cliff_at(p: Vector2) -> Vector2:
	if CLIFF_MASK == null:
		return Vector2(-1.0, 0.0)
	var k: Vector2 = Vector2(CLIFF_MASK.get_width(), CLIFF_MASK.get_height()) / FLOOR_RECT.size
	var x: int = int(floor((p.x - FLOOR_RECT.position.x) * k.x))
	var y: int = int(floor((p.y - FLOOR_RECT.position.y) * k.y))
	if x < 0 or y < 0 or x >= CLIFF_MASK.get_width() or y >= CLIFF_MASK.get_height():
		return Vector2(-1.0, 0.0)
	var c: Color = CLIFF_MASK.get_pixel(x, y)
	if c.r < 0.5:
		return Vector2(-1.0, 0.0)
	var fall: float = maxf(1.0, c.b * 255.0 / 4.0)
	# the mask stores the height at the cell centre: add the rest inside the cell so it changes smoothly
	return Vector2(clampf(c.g + ((float(y) + 0.5) / k.y + FLOOR_RECT.position.y - p.y) / fall, 0.0, 1.0), fall)


func _table(id: String) -> Dictionary:
	return _load(TABLES[id])


func _load(path: String) -> Dictionary:
	var res: BalanceTable = load(path) as BalanceTable
	if res == null:
		push_error("missing balance table " + path)
		return {}
	return res.data


## Upgrade tier data: path 0 or 1, tier 1..3. Returns {} if it does not exist.
func tier(kind: String, path: int, level: int) -> Dictionary:
	var paths: Array = TOWERS[kind]["paths"]
	if path < 0 or path >= paths.size() or level < 1:
		return {}
	var tiers: Array = paths[path]["tiers"]
	if level > tiers.size():
		return {}
	return tiers[level - 1]


func path_name(kind: String, path: int) -> String:
	return String(TOWERS[kind]["paths"][path]["name"])


func path_color(kind: String, path: int) -> Color:
	return TOWERS[kind]["paths"][path]["color"]


func econ(key: String) -> float:
	return float(ECONOMY[key])


## A runner's kit table ({} for "" = no kit, used by the older headless tests).
func character(id: String) -> Dictionary:
	return CHARACTERS.get(id, {})


## 0.37: true if towers of this kind pick a target (and so get a First / Strongest / Grouped toggle).
func targets(kind: String) -> bool:
	return (TARGETING.get("default", {}) as Dictionary).has(kind)


## 0.37: the target mode a new tower of this kind starts with ("" for towers that do not target).
func default_target_mode(kind: String) -> String:
	return String((TARGETING.get("default", {}) as Dictionary).get(kind, ""))


func target_mode_name(mode: String) -> String:
	return String((TARGETING.get("names", {}) as Dictionary).get(mode, mode.capitalize()))
