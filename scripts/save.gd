class_name SaveGame
extends RefCounted
## Save and continue. The run is saved at the start of every build phase, every wave and
## (since 0.7) right after a wave is cleared, together with the augment draft on offer.
## "Save and quit" during a wave stores the snapshot from the start of that wave, so
## continuing replays the wave. The save is deleted when a run ends.

const PATH := "user://run_save.json"
const STAND_PATH := "user://stand_save.json"   # 0.39: Last Stand keeps its own run (slot 1)
const VERSION := 4
const MIN_VERSION := 3

static var disabled: bool = false   # 0.23: the benchmark never touches the run save
static var _cache: Dictionary = {}   # slot -> peeked save


## 0.39: slot 0 = the Normal run, 1 = the Last Stand run, -1 = the mode of the loaded map.
static func path(slot: int = -1) -> String:
	if slot < 0:
		slot = 1 if Balance.MODE == "stand" else 0
	return STAND_PATH if slot == 1 else PATH


static func snapshot(g: Game) -> Dictionary:
	var towers: Array = []
	var unmoved: Array = []
	for t: Tower in g.towers:
		unmoved.append(t.unmoved_waves)
		towers.append({"kind": t.kind, "x": t.home.x, "y": t.home.y, "a": t.lvl(0), "b": t.lvl(1), "c": t.lvl(2), "invested": t.invested, "f": t.first_path, "oc": t.overcharge, "tm": t.target_mode, "ml": t.mlv, "tr": t.trait_id, "vk": t.tf_kills})
	return {
		"version": VERSION,
		"map": Balance.MAP_ID,   # map selector; older saves without it are Alpha Map runs
		"character": g.character,   # 0.13 character select
		"wave_index": g.wave_index,
		"core_hp": g.core_hp,
		"gold": g.gold,
		"run_time": g.run_time,
		"augments": g.aug.owned.duplicate(),
		"towers": towers,
		"selected_kind": g.selected_kind,
		"stats": g.stats.duplicate(true),
		"rng_state": str(g.rng.state),
		"saved_at": Time.get_datetime_string_from_system(),
		# 0.7: saved during an augment draft -> Continue offers the same cards again
		"draft": g.augment_options.duplicate() if g.state == Game.State.DRAFT else [],
		"draft_rerolls": g.slot_rerolls.duplicate() if g.state == Game.State.DRAFT else [],
		"last_wave_bonus": g.last_wave_bonus,
		"frozen": g.frozen_id,
		"carried_frozen_id": g.carried_frozen_id if g.state == Game.State.DRAFT else "",
		"draft_rarity": g.draft_rarity if g.state == Game.State.DRAFT else "",
		# 0.14 augments that keep state for the whole run
		"skill_issue_hearts": g.skill_issue_hearts,
		"copium_used": g.copium_used,
		"held_bonus": g.held_bonus,
		# 0.17
		"coupon_count": g.coupon_count,
		"seen_augments": g.seen_augments.duplicate(),
		"built_kinds": g.built_kinds.duplicate(),
		"layaway_debt": g.layaway_debt,
		"unmoved": unmoved,
		# 0.19 Endless: older saves have none of these and load as Normal runs
		"endless": g.endless,
		"endless_seed": g.endless_seed,
		"signal_lane": g.signal_lane,   # 0.30 Cinder Switchyard
		"flood_side": g.flood_side,     # 0.30 Tidemill Floodway
		"crown_seed": g.crown_seed,
		"counter_tower": g.counter_tower,
		"accepted_contract": g.accepted_contract,
		"contract_rewards": g.contract_rewards,
		"endless_wave": g.endless_wave.duplicate(true) if g.in_endless_wave() else {},
		"victory_offer": g.victory_offer,
		"stand": g.stand.snapshot() if g.stand_on() else {},   # 0.39 Last Stand: lens levels, offers, wrecks
	}


static func apply(g: Game, d: Dictionary) -> void:
	for t: Tower in g.towers:
		t.queue_free()
	g.towers.clear()
	g.set_character(String(d.get("character", Balance.DEFAULT_CHARACTER)))
	g.wave_index = int(d.get("wave_index", 0))
	g.core_hp = float(d.get("core_hp", Balance.CORE_HP))
	g.gold = int(d.get("gold", 0))
	g.run_time = float(d.get("run_time", 0.0))
	g.selected_kind = String(d.get("selected_kind", "ballista"))
	g.skill_issue_hearts = int(d.get("skill_issue_hearts", 0))
	g.copium_used = bool(d.get("copium_used", false))
	g.held_bonus = int(d.get("held_bonus", 0))
	g.coupon_count = int(d.get("coupon_count", 0))
	g.layaway_debt = int(d.get("layaway_debt", 0))
	g.endless = bool(d.get("endless", false))
	g.endless_seed = int(d.get("endless_seed", 0))
	g.set_signal(int(d.get("signal_lane", 0)), true)
	g.set_flood(int(d.get("flood_side", 0)), true)
	g.crown_seed = String(d.get("crown_seed", str(g.endless_seed)))
	g.counter_tower = String(d.get("counter_tower", ""))
	g.accepted_contract = String(d.get("accepted_contract", ""))
	g.contract_rewards = int(d.get("contract_rewards", 0))
	g.contract_speed = 1.0
	g.contract_bell_slow = true
	g.frozen_id = String(d.get("frozen", ""))
	g.carried_frozen_id = String(d.get("carried_frozen_id", ""))
	g.wave_tower_damage.clear()
	g.endless_wave = d.get("endless_wave", {})
	g.victory_offer = false   # continue_run brings the offer back from the save
	g.seen_augments.clear()
	for sid: Variant in d.get("seen_augments", []):
		g.seen_augments.append(String(sid))
	g.built_kinds.clear()   # 0.34; towers created below add their kinds too (older saves)
	for bk: Variant in d.get("built_kinds", []):
		g.built_kinds.append(String(bk))
	var unmoved: Array = d.get("unmoved", [])
	var ti: int = 0
	g.aug.owned.clear()
	for id: Variant in d.get("augments", []):
		g.aug.add(String(id))
	for td: Variant in d.get("towers", []):
		var tdict: Dictionary = td
		# 0.16 saves keep the point; older saves name a build spot
		var at: Vector2 = Vector2(float(tdict.get("x", 0.0)), float(tdict.get("y", 0.0)))
		if not tdict.has("x"):
			at = Balance.BUILD_SPOTS[clampi(int(tdict.get("spot", 0)), 0, Balance.BUILD_SPOTS.size() - 1)]
		var t: Tower = g._create_tower(String(tdict["kind"]), at)
		t.set_level(0, int(tdict.get("a", 0)))
		t.set_level(1, int(tdict.get("b", 0)))
		t.set_level(2, int(tdict.get("c", 0)))   # 0.36 third path (older saves: 0)
		t.first_path = int(tdict.get("f", t.first_path))
		if t.target_mode != "" and String(tdict.get("tm", "")) in (Balance.TARGETING["modes"] as Array):
			t.target_mode = String(tdict["tm"])   # 0.37 (older saves: the kind's default)
		t.invested = int(tdict.get("invested", 0))
		t.overcharge = int(tdict.get("oc", 0))
		t.mlv = int(tdict.get("ml", 0))   # 0.40 Last Stand merged level
		t.trait_id = String(tdict.get("tr", ""))   # 0.43 Last Stand trait + veteran kills
		t.tf_kills = int(tdict.get("vk", 0))
		t.unmoved_waves = int(unmoved[ti]) if ti < unmoved.size() else 0
		ti += 1
	if g.stand_on():
		g.stand.apply(d.get("stand", {}))
	var st: Dictionary = d.get("stats", {})
	for k: String in st.keys():
		g.stats[k] = st[k]
	if d.has("rng_state"):
		g.rng.state = int(String(d["rng_state"]))
	g.player.refresh_stats()
	g.player.hp = g.player.max_hp


static func write(d: Dictionary) -> void:
	if disabled:
		return
	var f: FileAccess = FileAccess.open(path(), FileAccess.WRITE)
	if f == null:
		push_warning("could not write save")
		return
	f.store_string(JSON.stringify(d))
	f.close()
	_cache.clear()


static func read(slot: int = -1) -> Dictionary:
	if not FileAccess.file_exists(path(slot)):
		return {}
	var txt: String = FileAccess.get_file_as_string(path(slot))
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var version: int = int((parsed as Dictionary).get("version", 0))
		if version >= MIN_VERSION and version <= VERSION:
			return parsed
	return {}


## Cached read for the title menu, which asks every frame.
static func peek(slot: int = 0) -> Dictionary:
	if not _cache.has(slot):
		_cache[slot] = read(slot)
	return _cache[slot]


## The title's Continue asks about the Normal run (slot 0); Last Stand asks about slot 1.
static func exists(slot: int = 0) -> bool:
	return not peek(slot).is_empty()


static func erase() -> void:
	if disabled:
		return
	if FileAccess.file_exists(path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path()))
	_cache.clear()
