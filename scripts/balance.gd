extends Node
## Relay Run balance sheet (autoload "Balance").
## Every tunable number lives in the .tres tables in res://data/ (open them in the Godot
## inspector or a text editor). This script only loads them and exposes the values,
## so tuning never requires touching game logic.

const TABLES := {
	"arena": "res://data/arena.tres",
	"towers": "res://data/towers.tres",
	"enemies": "res://data/enemies.tres",
	"waves": "res://data/waves.tres",
	"augments": "res://data/augments.tres",
}

# ---------------------------------------------------------------- arena (data/arena.tres)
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
var BUILD_SPOTS: Array = []
var NEAR_CORE_DIST: float = 110.0
var LANE_SIDE_DIST: float = 58.0
var TIGHT_CIRCUIT_DIST: float = 150.0
var ZONE_RADIUS: float = 26.0
var TOWER_RADIUS: float = 10.0
var PLAYER: Dictionary = {}
var JUICE: Dictionary = {}
var FLOOR: String = ""            # "town" = Old Town Square art in art/floors/, "" = plain tiles
var DAY_NIGHT: Dictionary = {}     # day-to-night steps for the floor, see arena.tres

# ---------------------------------------------------------------- towers (data/towers.tres)
var TOWER_ORDER: Array = []
var TOWERS: Dictionary = {}
var ECONOMY: Dictionary = {}

# ---------------------------------------------------------------- enemies & waves
var ENEMIES: Dictionary = {}
var ELITE: Dictionary = {}
var WAVES: Array = []

# ---------------------------------------------------------------- augments (data/augments.tres)
var AUGMENTS: Dictionary = {}
var AUGMENT_CHOICES: int = 3
var REROLLS_PER_SLOT: int = 1
var RARITIES: Dictionary = {}
var SETS: Dictionary = {}
var WAVE_COUNT_MULT: float = 1.0
var WAVE_GAP_MULT: float = 1.0
var WAVE_HP_SCALE: float = 1.0


func _init() -> void:
	var a: Dictionary = _table("arena")
	ARENA = a["arena"]
	PLAY_TOP = float(a["play_top"])
	PLAY_BOTTOM = float(a["play_bottom"])
	CORE_POS = a["core_pos"]
	CORE_RADIUS = float(a["core_radius"])
	CORE_HP = float(a["core_hp"])
	LANES = a["lanes"]
	LANE_NAMES = a.get("lane_names", [])
	HUNTER_SPAWNS = a["hunter_spawns"]
	FLYER_SPAWNS = a["flyer_spawns"]
	BUILD_SPOTS = a["build_spots"]
	NEAR_CORE_DIST = float(a["near_core_dist"])
	LANE_SIDE_DIST = float(a["lane_side_dist"])
	TIGHT_CIRCUIT_DIST = float(a["tight_circuit_dist"])
	ZONE_RADIUS = float(a["zone_radius"])
	TOWER_RADIUS = float(a["tower_radius"])
	PLAYER = a["player"]
	JUICE = a["juice"]
	FLOOR = String(a.get("floor", ""))
	DAY_NIGHT = a.get("day_night", {})
	var t: Dictionary = _table("towers")
	TOWER_ORDER = t["order"]
	TOWERS = t["towers"]
	ECONOMY = t["economy"]
	var e: Dictionary = _table("enemies")
	ENEMIES = e["enemies"]
	ELITE = e["elite"]
	var wv: Dictionary = _table("waves")
	WAVES = wv["waves"]
	WAVE_COUNT_MULT = float(wv.get("count_mult", 1.0))
	WAVE_GAP_MULT = float(wv.get("gap_mult", 1.0))
	WAVE_HP_SCALE = float(wv.get("hp_scale", 1.0))
	var g: Dictionary = _table("augments")
	AUGMENTS = g["augments"]
	AUGMENT_CHOICES = int(g["choices"])
	REROLLS_PER_SLOT = int(g["rerolls_per_slot"])
	RARITIES = g["rarities"]
	SETS = g["sets"]


func _table(id: String) -> Dictionary:
	var res: BalanceTable = load(TABLES[id]) as BalanceTable
	if res == null:
		push_error("missing balance table " + id)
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
