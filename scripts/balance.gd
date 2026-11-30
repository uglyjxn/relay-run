extends Node
## Relay Run balance sheet.
## Every tunable number for towers, enemies, waves and upgrades lives here,
## so tuning never requires touching game logic.

# ---------------------------------------------------------------- arena
const ARENA := Vector2(640, 360)
const PLAY_TOP := 24.0            # HUD bar height; player cannot walk above this
const PLAY_BOTTOM := 340.0        # bottom HUD strip
const CORE_POS := Vector2(320, 188)
const CORE_RADIUS := 17.0
const CORE_HP := 120.0

# Fixed enemy lanes (polylines, from spawn to the core).
const LANES := [
	[Vector2(-16, 70), Vector2(110, 70), Vector2(110, 284), Vector2(222, 284), Vector2(222, 188), Vector2(300, 188)],
	[Vector2(656, 300), Vector2(530, 300), Vector2(530, 96), Vector2(418, 96), Vector2(418, 188), Vector2(340, 188)],
]

# Hunters enter from these points (picked round-robin).
const HUNTER_SPAWNS := [Vector2(320, 14), Vector2(320, 350), Vector2(-12, 330), Vector2(652, 40)]

# Marked build spots. Tags (near core / lane side) are derived from distance.
const BUILD_SPOTS := [
	Vector2(166, 232),   # 0  west bend pocket
	Vector2(56, 168),    # 1  west outer flank
	Vector2(264, 148),   # 2  core north-west
	Vector2(376, 228),   # 3  core south-east
	Vector2(474, 148),   # 4  east bend pocket
	Vector2(588, 206),   # 5  east outer flank
	Vector2(320, 72),    # 6  top centre
	Vector2(320, 300),   # 7  bottom centre
]
const NEAR_CORE_DIST := 110.0     # Close Quarters range
const LANE_SIDE_DIST := 58.0      # Lane Watch range
const TIGHT_CIRCUIT_DIST := 150.0 # Tight Circuit neighbour range

# ---------------------------------------------------------------- player
const PLAYER := {
	"speed": 128.0,
	"accel": 1500.0,
	"friction": 1800.0,
	"radius": 6.0,
	"hp": 5,
	"iframes": 1.0,
	"knockback": 170.0,
	"dash_speed": 410.0,
	"dash_time": 0.14,
	"dash_cooldown": 0.8,
	"ko_time": 3.0,             # knocked out for this long when hearts run out
	"ko_core_damage": 12.0,     # ...and the core takes this much damage
}

# ---------------------------------------------------------------- towers
const MAX_TOWERS := 3
const ZONE_RADIUS := 26.0        # activation zone around every tower
const TOWER_RADIUS := 10.0       # solid body the player collides with
const TOWER_ORDER := ["ballista", "bell", "mortar", "coil"]

const TOWERS := {
	"ballista": {
		"name": "Ballista", "color": Color("e8a85a"),
		"blurb": "Shoots down the lane. Special: piercing volley.",
		"range": 230.0, "interval": 1.1, "damage": 12.0, "bolt_speed": 380.0,
		"special_cd": 9.0,
		"volley_count": 5, "volley_spread_deg": 7.0, "volley_damage": 30.0, "volley_speed": 460.0,
	},
	"bell": {
		"name": "Bell", "color": Color("f4d24a"),
		"blurb": "Pulses to slow nearby foes. Special: mark foes for bonus damage.",
		"pulse_interval": 2.6, "pulse_radius": 72.0, "slow": 0.45, "slow_time": 1.6,
		"special_cd": 10.0,
		"mark_radius": 120.0, "mark_mult": 2.5, "mark_time": 6.0,
		"mark_slow": 0.6, "mark_slow_time": 2.0,
	},
	"mortar": {
		"name": "Mortar", "color": Color("e8665a"),
		"blurb": "Lobs shells at groups. Special: Lane Bombardment.",
		"range": 270.0, "min_range": 40.0, "interval": 2.6, "damage": 16.0, "aoe": 32.0, "flight": 0.85,
		"special_cd": 12.0,
		# Lane Bombardment: shells drop almost instantly on the biggest enemy groups anywhere on the map
		"bombard_shells": 3, "bombard_fall": 0.25, "bombard_damage": 20.0, "bombard_aoe": 42.0,
	},
	"coil": {
		"name": "Coil", "color": Color("5ad2ff"),
		"blurb": "Shocks the nearest foe. Special: chain lightning around you.",
		"range": 96.0, "interval": 0.55, "damage": 8.0,
		"special_cd": 8.0,
		"chain_start_range": 110.0, "chain_jumps": 6, "chain_range": 75.0, "chain_damage": 26.0,
	},
}

# ---------------------------------------------------------------- enemies
# lane enemies follow LANES and attack the core; hunters chase the player.
const ENEMIES := {
	"grunt":  {"hp": 34.0,  "speed": 30.0, "radius": 7.0,  "armor": 0.0, "core_dps": 3.0, "role": "lane"},
	"heavy":  {"hp": 170.0, "speed": 18.0, "radius": 12.0, "armor": 6.0, "core_dps": 5.0, "role": "lane"},
	"hunter": {"hp": 42.0,  "speed": 80.0, "radius": 7.0,  "armor": 0.0, "core_dps": 2.0, "role": "hunter", "touch": 1,
		# hunters telegraph (flash + "!") then lunge in a straight line: dash through or sidestep
		"lunge_range": 48.0, "lunge_windup": 0.45, "lunge_speed": 240.0, "lunge_time": 0.22, "lunge_cd": 2.0},
}

# ---------------------------------------------------------------- waves
# Each group: t = start time (s) in the wave, type, lane (0 west, 1 east, 2 both),
# count, gap = seconds between spawns. Hunters ignore lane.
# hp_mult scales the health of every enemy in that wave.
const WAVES := [
	{"name": "First Contact", "hp_mult": 1.0, "groups": [
		{"t": 0.0,  "type": "grunt",  "lane": 0, "count": 4, "gap": 2.4},
		{"t": 8.0,  "type": "grunt",  "lane": 1, "count": 4, "gap": 2.4},
		{"t": 14.0, "type": "hunter", "lane": 0, "count": 2, "gap": 6.0},
		{"t": 24.0, "type": "grunt",  "lane": 2, "count": 3, "gap": 2.0},
	]},
	{"name": "Swarm Season", "hp_mult": 1.05, "groups": [
		{"t": 0.0,  "type": "grunt",  "lane": 0, "count": 4, "gap": 0.9},
		{"t": 6.0,  "type": "grunt",  "lane": 1, "count": 5, "gap": 2.0},
		{"t": 10.0, "type": "hunter", "lane": 0, "count": 3, "gap": 5.0},
		{"t": 22.0, "type": "grunt",  "lane": 1, "count": 4, "gap": 0.9},
		{"t": 30.0, "type": "grunt",  "lane": 2, "count": 3, "gap": 2.0},
	]},
	{"name": "Iron Footsteps", "hp_mult": 1.1, "groups": [
		{"t": 0.0,  "type": "grunt",  "lane": 2, "count": 4, "gap": 2.0},
		{"t": 6.0,  "type": "heavy",  "lane": 0, "count": 1, "gap": 1.0},
		{"t": 10.0, "type": "hunter", "lane": 0, "count": 4, "gap": 4.0},
		{"t": 20.0, "type": "grunt",  "lane": 1, "count": 6, "gap": 0.9},
		{"t": 30.0, "type": "heavy",  "lane": 1, "count": 1, "gap": 1.0},
		{"t": 34.0, "type": "grunt",  "lane": 0, "count": 4, "gap": 1.6},
	]},
	{"name": "Pincer", "hp_mult": 1.2, "groups": [
		{"t": 0.0,  "type": "grunt",  "lane": 2, "count": 4, "gap": 0.9},
		{"t": 5.0,  "type": "hunter", "lane": 0, "count": 3, "gap": 2.0},
		{"t": 10.0, "type": "heavy",  "lane": 2, "count": 1, "gap": 1.0},
		{"t": 18.0, "type": "grunt",  "lane": 2, "count": 5, "gap": 1.6},
		{"t": 28.0, "type": "hunter", "lane": 0, "count": 3, "gap": 2.5},
		{"t": 36.0, "type": "grunt",  "lane": 0, "count": 6, "gap": 0.9},
	]},
	{"name": "Long Shadows", "hp_mult": 1.4, "groups": [
		{"t": 0.0,  "type": "heavy",  "lane": 0, "count": 2, "gap": 5.0},
		{"t": 3.0,  "type": "grunt",  "lane": 1, "count": 6, "gap": 1.5},
		{"t": 8.0,  "type": "hunter", "lane": 0, "count": 4, "gap": 2.0},
		{"t": 16.0, "type": "grunt",  "lane": 2, "count": 6, "gap": 0.9},
		{"t": 24.0, "type": "heavy",  "lane": 1, "count": 2, "gap": 5.0},
		{"t": 30.0, "type": "hunter", "lane": 0, "count": 3, "gap": 2.0},
		{"t": 38.0, "type": "grunt",  "lane": 0, "count": 6, "gap": 1.2},
	]},
	{"name": "Last Relay", "hp_mult": 1.5, "groups": [
		{"t": 0.0,  "type": "grunt",  "lane": 2, "count": 7, "gap": 0.9},
		{"t": 4.0,  "type": "hunter", "lane": 0, "count": 4, "gap": 1.5},
		{"t": 10.0, "type": "heavy",  "lane": 2, "count": 1, "gap": 1.0},
		{"t": 18.0, "type": "grunt",  "lane": 2, "count": 6, "gap": 1.3},
		{"t": 26.0, "type": "hunter", "lane": 0, "count": 4, "gap": 2.0},
		{"t": 34.0, "type": "grunt",  "lane": 2, "count": 6, "gap": 0.9},
		{"t": 42.0, "type": "heavy",  "lane": 2, "count": 1, "gap": 1.0},
		{"t": 46.0, "type": "grunt",  "lane": 2, "count": 4, "gap": 1.0},
	]},
]

# ---------------------------------------------------------------- upgrades
const DRAFT_SIZE := 3
const UPGRADES := {
	"return_trip": {
		"name": "Return Trip",
		"desc": "After you fire a special, firing two OTHER towers refreshes the first one.",
	},
	"close_quarters": {
		"name": "Close Quarters",
		"desc": "Specials from towers near the core hit +80% harder.",
		"power": 0.8,
	},
	"dead_run": {
		"name": "Dead Run",
		"desc": "Spend 3s outside every zone: your next special is +100% stronger.",
		"time": 3.0, "power": 1.0,
	},
	"long_haul": {
		"name": "Long Haul",
		"desc": "Specials gain +15% per 100px you ran since your last special (max +90%).",
		"per_100px": 0.15, "max": 0.9,
	},
	"tight_circuit": {
		"name": "Tight Circuit",
		"desc": "Towers with a neighbour close by recharge specials 30% faster.",
		"cd_mult": 0.7,
	},
	"slipstream": {
		"name": "Slipstream",
		"desc": "Dash into a zone: special +25% and its cooldown is 40% shorter.",
		"power": 0.25, "cd_mult": 0.6,
	},
	"hot_pursuit": {
		"name": "Hot Pursuit",
		"desc": "Specials deal +60% to Hunters and stun them for 1.5s.",
		"mult": 1.6, "stun": 1.5,
	},
	"lane_watch": {
		"name": "Lane Watch",
		"desc": "Towers beside a lane attack 40% faster and deal +25% basic damage.",
		"rate_mult": 0.72, "dmg_mult": 1.25,
	},
}

# ---------------------------------------------------------------- starting augments
# At the start of a run the player picks 1 of AUGMENT_CHOICES random augments.
# Augments give the runner a little direct damage tied to movement. Keep it modest:
# towers must stay the main damage source. Augment damage is "basic" damage
# (armour applies, marks are not cashed).
const AUGMENT_CHOICES := 3
const AUGMENTS := {
	"dash_strike": {
		"name": "Dash Strike",
		"desc": "Your dash damages every foe you pass through.",
		"damage": 10.0, "reach": 7.0,
	},
	"wake_trail": {
		"name": "Wake Trail",
		"desc": "Running at full speed outside all zones leaves a sparking trail that hurts foes.",
		"damage": 4.0, "tick": 0.45, "life": 1.4, "spacing": 9.0, "radius": 7.0, "min_speed_frac": 0.85,
	},
	"static_step": {
		"name": "Static Step",
		"desc": "Every 10 steps stores a charge (max 3). Your next dash releases them as a shock.",
		"step_px": 12.0, "steps_per_charge": 10, "max_charges": 3, "damage_per_charge": 10.0, "radius": 46.0,
	},
	"shoulder_check": {
		"name": "Shoulder Check",
		"desc": "Running into a Hunter knocks it back and stuns it instead of hurting you.",
		"damage": 6.0, "knockback": 220.0, "stun": 1.0, "cooldown": 3.0,
	},
	"afterimage": {
		"name": "Afterimage",
		"desc": "Each dash leaves a ghost that explodes after 0.5s.",
		"delay": 0.5, "damage": 14.0, "radius": 32.0,
	},
	"ricochet_dash": {
		"name": "Ricochet Dash",
		"desc": "Dash into a wall or tower to bounce back, damaging foes on the rebound.",
		"damage": 14.0, "reach": 8.0, "bounce_time_frac": 0.9,
	},
	"drag_line": {
		"name": "Drag Line",
		"desc": "A lightning cord links you to the last tower you fired. Foes crossing it get shocked.",
		"damage": 3.0, "tick": 0.4, "width": 6.0, "max_length": 220.0,
	},
}
