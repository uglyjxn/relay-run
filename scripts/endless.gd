class_name Endless
extends RefCounted
## 0.19 Endless mode: after a Normal victory the run can go on with generated waves.
## Every number is in the map's wave table under "endless" (data/waves.tres,
## data/waves_switchback.tres); this script only puts the waves together.
##
## A generated wave looks like a table wave ({name, threat, hp_mult, groups}) plus:
##   index         the wave_index it was made for (Game keeps and saves it)
##   endless       1 for the first Endless wave, 2 for the next...
##   theme         the theme it was built from
##   elite_hp_mult extra hp for its crowned foes
##   max_alive     at this many foes on the field the rest of the wave waits
## Themes rotate in a shuffled order (never the same one twice in a row), so the best route
## changes from wave to wave; every few waves is a crown wave or a boss wave.


## The wave for wave_index i (i >= the Normal wave count). Same seed and i -> same wave.
static func generate(i: int, seed: int) -> Dictionary:
	var cfg: Dictionary = Balance.ENDLESS
	var k: int = maxi(1, i - Balance.WAVES.size() + 1)
	var themes: Array = cfg.get("themes", [])
	if themes.is_empty():
		return {"index": i, "endless": k, "name": "Endless", "hp_mult": 1.0, "groups": [{"count": 10, "gap": 1.0, "lane": 0, "t": 0.0, "type": "grunt"}]}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("endless:%d:%d" % [seed, k])
	var boss_every: int = int(cfg.get("boss_every", 0))
	var crown_every: int = int(cfg.get("crown_every", 0))
	var is_boss: bool = boss_every > 0 and k % boss_every == 0 and cfg.has("boss_theme")
	var is_crown: bool = not is_boss and crown_every > 0 and k % crown_every == 0
	var theme: Dictionary = cfg["boss_theme"] if is_boss else themes[theme_index(seed, k, themes.size())]
	# pressure grows every wave
	var hp_mult: float = float(cfg.get("hp_base", 1.0)) * pow(1.0 + float(cfg.get("hp_growth", 0.1)), k - 1)
	var count_scale: float = minf(float(cfg.get("count_cap", 2.0)), 1.0 + float(cfg.get("count_growth", 0.05)) * (k - 1))
	var gap_scale: float = maxf(float(cfg.get("gap_min", 0.5)), 1.0 - float(cfg.get("gap_shrink", 0.03)) * (k - 1))
	var groups: Array = []
	for gv: Variant in theme.get("groups", []):
		var g: Dictionary = (gv as Dictionary).duplicate()
		var role: String = String(Balance.ENEMIES[String(g["type"])]["role"])
		if role != "boss" and not bool(g.get("elite", false)):
			g["count"] = maxi(1, int(round(float(g["count"]) * count_scale)))
			g["gap"] = snappedf(float(g["gap"]) * gap_scale, 0.01)
		# a little jitter so two waves of the same theme never line up exactly
		if float(g["t"]) > 0.0:
			g["t"] = snappedf(maxf(0.0, float(g["t"]) * gap_scale + rng.randf_range(-1.5, 1.5)), 0.1)
		groups.append(g)
	# crowned foes: more of them as the run goes on, more again on a crown wave
	var elite_types: Array = theme.get("elite_types", cfg.get("elite_types", ["heavy"]))
	var n_elite: int = int(cfg.get("elite_base", 1)) + (k - 1) / maxi(1, int(cfg.get("elite_every", 3)))
	if is_crown:
		n_elite += int(cfg.get("crown_extra", 2))
	n_elite = mini(n_elite, int(cfg.get("elite_max", 6)))
	var spacing: float = float(cfg.get("elite_spacing", 7.0)) * gap_scale
	for j in n_elite:
		var et: String = String(elite_types[rng.randi_range(0, elite_types.size() - 1)])
		groups.append({"type": et, "count": 1, "elite": true, "gap": 1.0, "lane": 0, "t": snappedf(6.0 + j * spacing + rng.randf_range(0.0, 2.0), 0.1)})
	# a twist per wave: faster arrivals or a late surge of the theme's main foe
	var twist: String = ["", "rush", "surge"][rng.randi_range(0, 2)] if not is_boss else ""
	if twist == "rush":
		for g2: Dictionary in groups:
			g2["t"] = snappedf(float(g2["t"]) * 0.7, 0.1)
	elif twist == "surge" and not groups.is_empty():
		var last_t: float = 0.0
		for g3: Dictionary in groups:
			last_t = maxf(last_t, float(g3["t"]) + float(g3["count"]) * float(g3["gap"]) * Balance.WAVE_GAP_MULT)
		var main: Dictionary = (groups[0] as Dictionary).duplicate()
		main["t"] = snappedf(last_t + 2.0, 0.1)
		main.erase("elite")
		groups.append(main)
	# keep the field playable: past the spawn budget foes get tougher instead of more numerous
	var budget: float = float(cfg.get("spawn_budget", 160))
	var total: float = 0.0
	for g4: Dictionary in groups:
		total += _spawns(g4)
	if total > budget:
		var f: float = budget / total
		for g5: Dictionary in groups:
			if Game._scaled_group(g5):
				g5["count"] = maxi(1, int(floor(float(g5["count"]) * f)))
		hp_mult /= f
	var name: String = String(theme.get("name", "Endless"))
	if is_crown:
		name = "Crowned " + name
	var threat: String = String(theme.get("threat", ""))
	if is_crown:
		threat = "Crown wave: %d elites. %s" % [n_elite, threat]
	return {
		"index": i,
		"endless": k,
		"theme": String(theme.get("name", "")),
		"name": name,
		"threat": threat,
		"twist": twist,
		"hp_mult": snappedf(hp_mult, 0.01),
		"elite_hp_mult": snappedf(1.0 + float(cfg.get("elite_hp_growth", 0.0)) * (k - 1), 0.01),
		"max_alive": int(cfg.get("max_alive", 70)),
		"groups": groups,
	}


## Which theme Endless wave k uses: each run of len(themes) waves is a shuffled order, and the
## first of a new order is never the last of the one before.
static func theme_index(seed: int, k: int, n: int) -> int:
	if n <= 1:
		return 0
	var c: int = (k - 1) / n
	var order: Array[int] = _order(seed, c, n)
	if c > 0 and order[0] == _order(seed, c - 1, n)[n - 1]:
		var tmp: int = order[0]
		order[0] = order[1]
		order[1] = tmp
	return order[(k - 1) % n]


static func _order(seed: int, c: int, n: int) -> Array[int]:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = hash("endless-order:%d:%d" % [seed, c])
	var out: Array[int] = []
	for j in n:
		out.append(j)
	for j in range(n - 1, 0, -1):
		var s: int = r.randi_range(0, j)
		var tmp: int = out[j]
		out[j] = out[s]
		out[s] = tmp
	return out


## Foes a group sends (same rule as Game.group_spawn_count, which needs a Game).
static func _spawns(g: Dictionary) -> float:
	var cnt: float = float(g["count"])
	if Game._scaled_group(g):
		cnt = round(cnt * Balance.WAVE_COUNT_MULT)
	return cnt * (maxi(2, Balance.LANES.size()) if int(g.get("lane", 0)) == 2 else 1)
