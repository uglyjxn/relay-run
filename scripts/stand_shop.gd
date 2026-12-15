class_name StandShop
extends RefCounted
## 0.40 Last Stand (jan 2026-12-13): the full-screen "Iron Vault" shop that opens on every level-up, the bench,
## the placement view and merging (3 alike = the next level). Art: art/ui/vault/ (tools/ui_art/make_vault.py).
## Numbers: arena_stand.tres -> stand -> shop / merge (tools/stand/make_tables.py --numbers).
## Coordinates are base screen pixels (640x360); the field uses the same space.

var stand: Stand
var game: Game

var towers_offer: Array[Dictionary] = []   # {kind, lv, price, sold}
var augs_offer: Array[Dictionary] = []     # {id, price, sold}
var rerolls: int = 0                       # rerolls in this shop (the price ramps, resets next shop)
var frozen: bool = false                   # the next shop opens with these offers
var freeze_wait: int = 0                   # shops until Freeze is ready again (0 = ready)
var shops: int = 0                         # shops opened this run (seeds the rolls)
var bench: Array[Dictionary] = []          # {kind, lv, paid}
var bench_scroll: int = 0

# placement view
var drag_from: int = -1                    # bench index being dragged, or -1
var drag_tower: Tower = null               # a field tower being dragged
var drag_pos: Vector2 = Vector2.ZERO
var press_pos: Vector2 = Vector2.ZERO
var sell_armed: Tower = null
var sell_armed_t: float = 0.0
var t: float = 0.0
var flash: Dictionary = {}                 # ui id -> time left (bought / merged pops)
var removed: Array[Tower] = []             # towers taken off the field this chapter (freed at the next chapter)
var wall_mode: bool = false                # 0.42: the placement view builds walls (W)
var wall_ghost: Vector2i = Vector2i(-999, -999)
var wall_drag: int = 0                     # 1 = building, 2 = taking down
var wall_last: Vector2i = Vector2i(-999, -999)

const VAULT_MARGINS: Dictionary = {"panel": 8, "card": 8, "card_hot": 8, "slot": 4, "button": 4, "button_red": 4, "button_hot": 4}
const TXT: Color = Color("f0dcc8")
const DIM: Color = Color("a89488")
const GOLD: Color = Color("ffd66a")
const RED: Color = Color("e0483a")
const ICE: Color = Color("8fe4ff")
const MUTE: Color = Color("a0928a")        # 0.45 Soft Arcade: quiet labels
const SOFT_GOLD: Color = Color("e6c882")   # 0.45 Soft Arcade: muted gold (trophies, merge sockets)
const RAR: Dictionary = {"standard": Color(0.62, 0.94, 1.0), "rare": Color(0.78, 0.63, 1.0), "mythic": Color(1.0, 0.69, 0.31)}
const LENS_ICON: Dictionary = {"damage": "sword", "radius": "ring", "rate": "hourglass", "crit": "crit"}

static var _tex: Dictionary = {}
static var _boxes: Dictionary = {}


func _init(s: Stand) -> void:
	stand = s
	game = s.game


static func num(key: String, fallback: float = 0.0) -> float:
	return float((Balance.STAND.get("shop", {}) as Dictionary).get(key, fallback))


static func shop_sect(key: String) -> Variant:
	return (Balance.STAND.get("shop", {}) as Dictionary).get(key, {})


static func merge_sect() -> Dictionary:
	return Balance.STAND.get("merge", {})


func reset() -> void:
	towers_offer.clear()
	augs_offer.clear()
	bench.clear()
	rerolls = 0
	frozen = false
	freeze_wait = 0
	shops = 0
	bench_scroll = 0
	drag_from = -1
	drag_tower = null
	sell_armed = null
	flash.clear()
	free_removed()


# ================================================================ the shop's offers
## A new shop opens (level-up, run start, Endless): frozen offers stay, sold slots refill.
func open() -> void:
	wall_mode = false
	wall_drag = 0
	shops += 1
	rerolls = 0
	if one_freeze():
		roll_all()   # 0.43: the frozen card (if any) stays, the rest rolls
	elif frozen and not (towers_offer.is_empty() and augs_offer.is_empty()):
		frozen = false
		freeze_wait = int(num("freeze_every", 3))
		_refill_sold()
	else:
		frozen = false
		if freeze_wait > 0:
			freeze_wait -= 1
		roll_all()
	if stand.has("ls_interest"):
		var add: int = int(floor(game.gold * stand.aug_v("ls_interest", "rate", 0.08)))
		if add > 0:
			game.earn(add, Vector2.INF, false)
			flash["interest"] = 1.6
			flash["interest_n"] = float(add)


func _rng(salt: String) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = hash("%d:shop:%d:%d:%s" % [game.endless_seed, shops, rerolls, salt])
	return r


func roll_all() -> void:
	# 0.43: a frozen card keeps its slot through rolls and shops
	var keep_t: Array[Dictionary] = []
	for o: Dictionary in towers_offer:
		keep_t.append(o if bool(o.get("frz", false)) and not bool(o["sold"]) else {})
	var keep_a: Array[Dictionary] = []
	for o2: Dictionary in augs_offer:
		keep_a.append(o2 if bool(o2.get("frz", false)) and not bool(o2["sold"]) else {})
	towers_offer.clear()
	augs_offer.clear()
	var r: RandomNumberGenerator = _rng("all")
	var first: bool = shops <= 1 and stand.level <= 1
	for i in int(num("towers", 3)):
		var o3: Dictionary = _roll_tower(r, first and i == 0)
		towers_offer.append(keep_t[i] if i < keep_t.size() and not keep_t[i].is_empty() else o3)
	var taken: Array[String] = []
	for k: Dictionary in keep_a:
		if not k.is_empty():
			taken.append(String(k["id"]))
	for i in int(num("augments", 3)):
		if i < keep_a.size() and not keep_a[i].is_empty():
			augs_offer.append(keep_a[i])
			continue
		var a: Dictionary = _roll_aug(r, taken)
		if not a.is_empty():
			taken.append(String(a["id"]))
			augs_offer.append(a)


func _refill_sold() -> void:
	var r: RandomNumberGenerator = _rng("refill")
	for i in towers_offer.size():
		if bool(towers_offer[i]["sold"]):
			towers_offer[i] = _roll_tower(r, false)
	var taken: Array[String] = []
	for a: Dictionary in augs_offer:
		taken.append(String(a["id"]))
	for i in augs_offer.size():
		if bool(augs_offer[i]["sold"]):
			var a2: Dictionary = _roll_aug(r, taken)
			if not a2.is_empty():
				taken.append(String(a2["id"]))
				augs_offer[i] = a2


func _roll_tower(r: RandomNumberGenerator, runner_own: bool) -> Dictionary:
	var kinds: Array = Balance.TOWER_ORDER
	var kind: String = String(kinds[r.randi_range(0, kinds.size() - 1)])
	if runner_own and Balance.TOWERS.has(game.runner_tower()):
		kind = game.runner_tower()
	var lv: int = 1
	var lvl_now: int = stand.level
	if lvl_now >= int(num("l2_from", 6)):
		var ch: float = minf(num("l2_max", 0.4), num("l2_chance", 0.12) + num("l2_per_level", 0.03) * (lvl_now - int(num("l2_from", 6))))
		if r.randf() < ch:
			lv = 2
	var tr: String = TowerFun.roll_trait(kind, r) if lv >= 2 and game.tf_on else ""   # 0.43: L2/L3 offers carry a trait
	return {"kind": kind, "lv": lv, "price": tower_price(lv), "sold": false, "tr": tr}


func tower_price(lv: int) -> int:
	var p: float = num("tower_price", 60.0)
	if lv >= 2:
		p *= num("l2_price_mult", 3.3)
	return int(round(p))


func _aug_pool() -> Array[String]:
	var out: Array[String] = []
	for id: String in Balance.AUGMENTS.keys():
		var a: Dictionary = Balance.AUGMENTS[id]
		if String(a.get("mode", "")) != "stand" or game.aug.has(id):
			continue
		if bool(a.get("endless", false)) and not game.endless:
			continue
		out.append(id)
	out.sort()
	return out


func _rarity_roll(r: RandomNumberGenerator) -> String:
	var tab: Dictionary = shop_sect("rarity")
	var w: Dictionary = {}
	var total: float = 0.0
	for rid: String in ["standard", "rare", "mythic"]:
		var ab: Array = tab.get(rid, [1.0, 0.0])
		var v: float = float(ab[0]) + float(ab[1]) * stand.level
		v = maxf(0.15 if rid == "standard" else 0.0, v)
		w[rid] = v
		total += v
	var roll: float = r.randf() * total
	for rid: String in ["standard", "rare", "mythic"]:
		roll -= float(w[rid])
		if roll <= 0.0:
			return rid
	return "standard"


func _roll_aug(r: RandomNumberGenerator, taken: Array[String]) -> Dictionary:
	var pool: Array[String] = _aug_pool()
	for id: String in taken:
		pool.erase(id)
	if pool.is_empty():
		return {}
	var rid: String = _rarity_roll(r)
	var same: Array[String] = []
	for id: String in pool:
		if String(Balance.AUGMENTS[id].get("rarity", "standard")) == rid:
			same.append(id)
	if same.is_empty():
		same = pool
	var pick: String = same[r.randi_range(0, same.size() - 1)]
	game._mark_seen(pick)
	return {"id": pick, "price": aug_price(pick), "sold": false}


func aug_price(id: String) -> int:
	var rid: String = String(Balance.AUGMENTS[id].get("rarity", "standard"))
	var owned: int = 0
	for o: String in game.aug.owned:
		if String(Balance.AUGMENTS.get(o, {}).get("mode", "")) == "stand":
			owned += 1
	# every card you own makes the next a little dearer (aug_step)
	return int(round(float((shop_sect("aug_price") as Dictionary).get(rid, 60)) * (1.0 + num("aug_step", 0.0) * owned)))


func reroll_cost() -> int:
	var flat: Dictionary = shop_sect("reroll_flat") if shop_sect("reroll_flat") is Dictionary else {}
	if not flat.is_empty():
		# 0.43 (jan: "like Oaken Tower"): a small flat price, rising only after many rerolls in one shop
		var c: int = int(flat.get("cost", 5))
		var after: int = int(flat.get("after", 15))
		return c + (maxi(0, rerolls - after + 1) * int(flat.get("step", 2)))
	var tab: Array = shop_sect("reroll") if shop_sect("reroll") is Array else [0, 10, 20]
	if rerolls < tab.size():
		return int(tab[rerolls])
	return int(round(float(tab[tab.size() - 1]) * pow(num("reroll_growth", 1.3), rerolls - tab.size() + 1)))


func reroll() -> bool:
	var c: int = reroll_cost()
	if c > 0 and not game.spend(c, "shop:reroll"):
		return false
	rerolls += 1
	if not one_freeze():
		frozen = false
	roll_all()
	Sfx.play("reroll")
	flash["reroll"] = 0.35
	for i in 6:
		flash["card%d" % i] = 0.28
	return true


## 0.43: one card at a time can be frozen, any time, for free (it stays until bought or thawed).
func one_freeze() -> bool:
	return shop_sect("freeze_one") == true


func toggle_card_freeze(right: bool, i: int) -> void:
	var arr: Array[Dictionary] = augs_offer if right else towers_offer
	if i < 0 or i >= arr.size() or bool(arr[i]["sold"]):
		return
	var on: bool = not bool(arr[i].get("frz", false))
	for o: Dictionary in towers_offer:
		o["frz"] = false
	for o2: Dictionary in augs_offer:
		o2["frz"] = false
	arr[i]["frz"] = on
	Sfx.play("pick" if on else "ui_click", 1.3)
	flash["freeze"] = 0.4


func lock_rect(r: Rect2) -> Rect2:
	# 0.45: the padlock sits left of the price
	return Rect2(r.end.x - 78, r.position.y + 6, 14, 14)


func freeze_ready() -> bool:
	return freeze_wait <= 0


func toggle_freeze() -> bool:
	if not freeze_ready():
		Sfx.play("denied")
		game.hud.deny("shop:freeze")
		return false
	frozen = not frozen
	Sfx.play("pick" if frozen else "ui_click", 1.3)
	flash["freeze"] = 0.4
	return true


func buy_tower(i: int) -> bool:
	if i < 0 or i >= towers_offer.size() or bool(towers_offer[i]["sold"]):
		return false
	var o: Dictionary = towers_offer[i]
	if not game.spend(int(o["price"]), "shop:t%d" % i):
		return false
	o["sold"] = true
	o["frz"] = false
	bench.append({"kind": String(o["kind"]), "lv": int(o["lv"]), "paid": int(o["price"]), "tr": String(o.get("tr", "")), "vk": 0})
	game._note_built(String(o["kind"]), false)
	Sfx.play("place", 1.2)
	flash["bench"] = 0.4
	merge_all()
	return true


func buy_aug(i: int) -> bool:
	if i < 0 or i >= augs_offer.size() or bool(augs_offer[i]["sold"]):
		return false
	var o: Dictionary = augs_offer[i]
	if not game.spend(int(o["price"]), "shop:a%d" % i):
		return false
	o["sold"] = true
	o["frz"] = false
	var id: String = String(o["id"])
	game.aug.add(id)
	stand.on_pick(id)
	game.core_hp = minf(game.core_hp, game.core_max())
	Sfx.play("pick")
	if game.aug.last_unlock != "":
		Sfx.play("set_bonus")
		game.banner("%s set bonus: %s!" % [Balance.SETS[game.aug.last_unlock]["name"], game.aug.last_unlock_desc], 2.0)
		game.hud.set_flash(game.aug.last_unlock)
	return true


# ================================================================ bench, field and merging
func field_count() -> int:
	return stand.tower_total()


func copies(kind: String, lv: int) -> int:
	var n: int = 0
	for b: Dictionary in bench:
		if String(b["kind"]) == kind and int(b["lv"]) == lv:
			n += 1
	for tw: Tower in game.towers:
		if not tw.turret and tw.kind == kind and tw.mlv == lv:
			n += 1
	return n


## 3 alike (bench + field) become one of the next level, where a field copy stands if there is one. Repeats (L3).
func merge_all() -> void:
	var again: bool = true
	while again:
		again = false
		for kind: String in Balance.TOWER_ORDER:
			for lv in [1, 2]:
				if copies(kind, lv) >= 3:
					_merge(kind, lv)
					again = true


func _merge(kind: String, lv: int) -> void:
	var paid: int = 0
	var kills: int = 0   # 0.43 veteran kills add up
	var trait_best: String = ""   # 0.43 the best trait of the three stays
	var target: Tower = null
	var left: int = 3
	var field: Array[Tower] = []
	for tw: Tower in game.towers:
		if not tw.turret and tw.kind == kind and tw.mlv == lv:
			field.append(tw)
	# field copies first (the merged tower keeps the first one's spot)
	for tw2: Tower in field:
		if left <= 0:
			break
		paid += tw2.invested
		kills += tw2.tf_kills
		trait_best = TowerFun.best_trait(trait_best, tw2.trait_id)
		left -= 1
		if target == null:
			target = tw2
		else:
			_remove_tower(tw2)
	var i: int = bench.size() - 1
	while i >= 0 and left > 0:
		if String(bench[i]["kind"]) == kind and int(bench[i]["lv"]) == lv:
			paid += int(bench[i]["paid"])
			kills += int(bench[i].get("vk", 0))
			trait_best = TowerFun.best_trait(trait_best, String(bench[i].get("tr", "")))
			bench.remove_at(i)
			left -= 1
		i -= 1
	if target != null:
		apply_level(target, lv + 1)
		target.invested = paid
		target.tf_kills = kills
		target.trait_id = trait_best
		stand.refresh_tower_hp(target, true)
		target.pop_t = Tower.POP_TIME
		game.fx.spark(target.position + Vector2(0, -12), Color("fff0a0"), 20, 90.0)
		game.fx.ring(target.position, 6.0, 40.0, 0.5, GOLD, 2.0)
		game.fx.text(target.position + Vector2(0, -34), merge_name(kind, lv + 1).to_upper(), GOLD, 9, 1.4)
	else:
		bench.append({"kind": kind, "lv": lv + 1, "paid": paid, "tr": trait_best, "vk": kills})
		flash["merge"] = 0.9
	flash["merge_kind"] = 1.0
	Sfx.play("set_bonus" if lv + 1 >= 3 else "upgrade", 1.1)
	game.add_shake(2.0)


## Off the field (merged away, sold, back to the bench). Mid-chapter traps, tethers and burns may still point at it,
## so the node is hidden now and freed when the next chapter starts (free_removed).
func _remove_tower(tw: Tower) -> void:
	game.towers.erase(tw)
	if game.selected_tower == tw:
		game.selected_tower = null
	if game.aug.line_tower == tw:
		game.aug.line_tower = null
	for e: Enemy in game.enemies:
		if e.siege == tw:
			e.siege = null
			e.rejoin = true
	tw.visible = false
	tw.set_process(false)
	removed.append(tw)


func free_removed() -> void:
	for tw: Tower in removed:
		if is_instance_valid(tw):
			tw.queue_free()
	removed.clear()


## Give a tower its merged level: the recipe's upgrade tiers (existing paths) + the look that goes with them.
func apply_level(tw: Tower, lv: int) -> void:
	tw.mlv = lv
	for p in tw.levels.size():
		tw.levels[p] = 0
	tw.first_path = -1
	var rec: Dictionary = (merge_sect().get("recipes", {}) as Dictionary).get(tw.kind, {})
	for pair: Variant in rec.get(str(lv), []):
		var pr: Array = pair
		tw.set_level(int(pr[0]), int(pr[1]))
	tw.queue_redraw()


static func merge_name(kind: String, lv: int) -> String:
	if lv <= 1:
		return String(Balance.TOWERS[kind].get("card_name", Balance.TOWERS[kind]["name"]))
	var rec: Dictionary = ((Balance.STAND.get("merge", {}) as Dictionary).get("recipes", {}) as Dictionary).get(kind, {})
	var names: Array = rec.get("names", [])
	return String(names[lv - 2]) if lv - 2 < names.size() else "%s L%d" % [kind, lv]


static func merge_text(kind: String, lv: int) -> String:
	var rec: Dictionary = ((Balance.STAND.get("merge", {}) as Dictionary).get("recipes", {}) as Dictionary).get(kind, {})
	var tx: Array = rec.get("text", [])
	return String(tx[lv - 2]) if lv >= 2 and lv - 2 < tx.size() else ""


func place_from_bench(i: int, p: Vector2) -> bool:
	if i < 0 or i >= bench.size():
		return false
	if field_count() >= stand.max_towers():
		game.refuse_place(p, "%d towers max" % stand.max_towers())
		return false
	var why: String = game.placement_block(p)
	if why != "":
		game.refuse_place(p, why)
		return false
	var b: Dictionary = bench[i]
	bench.remove_at(i)
	var tw: Tower = game._create_tower(String(b["kind"]), p)
	apply_level(tw, int(b["lv"]))
	tw.invested = int(b["paid"])
	tw.trait_id = String(b.get("tr", ""))
	tw.tf_kills = int(b.get("vk", 0))
	stand.refresh_tower_hp(tw, true)
	tw.pop_t = Tower.POP_TIME
	game.fx.dust_ring(tw.position + Vector2(0, 5), 10.0, 8)
	Sfx.play("place")
	return true


func unplace(tw: Tower) -> void:
	if not game.towers.has(tw) or tw.turret:
		return
	bench.append({"kind": tw.kind, "lv": maxi(1, tw.mlv), "paid": tw.invested, "tr": tw.trait_id, "vk": tw.tf_kills})
	_remove_tower(tw)
	Sfx.play("remove", 1.2)


func move_tower(tw: Tower, p: Vector2) -> bool:
	var why: String = game.placement_block(p, tw)
	if why != "":
		game.refuse_place(p, why)
		tw.return_home()
		return false
	tw.move_to(p)
	Sfx.play("place", 1.3)
	return true


func sell_bench(i: int) -> void:
	if i < 0 or i >= bench.size():
		return
	var v: int = int(bench[i]["paid"])
	bench.remove_at(i)
	game.earn(v, Vector2.INF, false)
	Sfx.play("sell")


func sell_field(tw: Tower) -> void:
	var v: int = int(round(tw.invested * num("sell_field", 0.5)))
	game.earn(v, tw.position)
	game.fx.text(tw.position + Vector2(0, -24), "+%d" % v, GOLD, 8, 1.0)
	game.fx.dust_ring(tw.position + Vector2(0, 5), 10.0, 8)
	_remove_tower(tw)
	Sfx.play("sell")


# ================================================================ layout
const BENCH_SHOP: Rect2 = Rect2(12, 248, 222, 104)   # 0.45 Soft Arcade bench dock (5 x 2 trays)
const BENCH_PLACE: Rect2 = Rect2(8, 300, 624, 58)


func card_rect(right: bool, i: int) -> Rect2:
	# 0.45 Soft Arcade (jan 2026-12-15): towers down the left, cards down the right, the field shows between
	return Rect2(456.0 if right else 12.0, 64.0 + i * 52.0, 172.0, 48.0)


func btn_rect(id: String) -> Rect2:
	var step: float = 24.0 if stand.waves_mode() else 22.0
	match id:
		"reroll":
			return Rect2(12, 222, 172, 21) if one_freeze() else Rect2(12, 222, 84, 21)
		"freeze":
			return Rect2(100, 222, 84, 21)
		"leave":
			return Rect2(250, 314, 180, 30)
		"mend":
			return Rect2(456, 242 + 4 * step, 172, 21)
		"shop":
			return Rect2(8, 7, 92, 22)
		"fight":
			return Rect2(540, 7, 92, 22)
		"walls":
			return Rect2(420, 7, 110, 22)
	if id.begins_with("lv:"):
		var i: int = Stand.STATS.find(id.substr(3))
		return Rect2(456, 242 + i * step, 172, 21)
	return Rect2()


func bench_rect() -> Rect2:
	return BENCH_SHOP if stand.phase == "shop" else BENCH_PLACE


func slot_w() -> float:
	return 40.0 if stand.phase == "shop" else 50.0


func bench_slots() -> int:
	if stand.phase == "shop":
		return 10   # 5 x 2 trays
	return int((bench_rect().size.x - 20.0) / slot_w())


func slot_rect(k: int) -> Rect2:
	var r: Rect2 = bench_rect()
	if stand.phase == "shop":
		return Rect2(r.position.x + 10 + (k % 5) * 40, r.position.y + 20 + (k / 5) * 37, 37, 34)
	return Rect2(r.position.x + 10 + k * slot_w(), r.position.y + 4, slot_w() - 6, r.size.y - 8)


## Bench index under p (-1 none).
func bench_at(p: Vector2) -> int:
	for k in bench_slots():
		if slot_rect(k).has_point(p):
			var i: int = k + bench_scroll
			return i if i < bench.size() else -1
	return -1


# ================================================================ input
func input(ev: InputEvent) -> void:
	var mp: Vector2 = game.hud.get_local_mouse_position()
	if stand.phase == "shop":
		_shop_input(ev, mp)
	elif stand.phase == "place":
		_place_input(ev, mp)


func _shop_input(ev: InputEvent, mp: Vector2) -> void:
	if ev.is_action_pressed("start"):
		stand.to_place()
		return
	if ev.is_action_pressed("reroll"):
		reroll()
		return
	if ev.is_action_pressed("freeze"):
		if one_freeze():
			for i in 3:
				if card_rect(false, i).has_point(mp):
					toggle_card_freeze(false, i)
				elif card_rect(true, i).has_point(mp):
					toggle_card_freeze(true, i)
		else:
			toggle_freeze()
		return
	for i in 6:
		if ev.is_action_pressed("slot_%d" % (i + 1)):
			if i < 3:
				buy_tower(i)
			else:
				buy_aug(i - 3)
			return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			var bi: int = bench_at(mp)
			if bi >= 0:
				sell_bench(bi)
			elif one_freeze():
				for i in 3:
					if card_rect(false, i).has_point(mp):
						toggle_card_freeze(false, i)
					elif card_rect(true, i).has_point(mp):
						toggle_card_freeze(true, i)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if one_freeze():
			for i in 3:
				if lock_rect(card_rect(false, i)).has_point(mp):
					toggle_card_freeze(false, i)
					return
				if lock_rect(card_rect(true, i)).has_point(mp):
					toggle_card_freeze(true, i)
					return
		for i in 3:
			if card_rect(false, i).has_point(mp):
				buy_tower(i)
				return
			if card_rect(true, i).has_point(mp):
				buy_aug(i)
				return
		if btn_rect("reroll").has_point(mp):
			reroll()
		elif btn_rect("freeze").has_point(mp) and not one_freeze():
			toggle_freeze()
		elif btn_rect("leave").has_point(mp):
			stand.to_place()
		elif btn_rect("mend").has_point(mp) and not stand.waves_mode():
			stand.try_repair()
		else:
			for st: String in Stand.STATS:
				if btn_rect("lv:" + st).has_point(mp):
					stand.buy_level(st)
					return


func _scroll(d: int) -> void:
	bench_scroll = clampi(bench_scroll + d, 0, maxi(0, bench.size() - bench_slots()))


func _place_input(ev: InputEvent, mp: Vector2) -> void:
	if ev.is_action_pressed("start"):
		stand.fight()
		return
	if ev.is_action_pressed("reroll") or ev.is_action_pressed("contract"):
		stand.back_to_shop()
		return
	if StandWalls.on() and _wall_input(ev, mp):
		return
	if ev is InputEventMouseMotion:
		drag_pos = mp
		return
	if not ev is InputEventMouseButton:
		return
	var mb: InputEventMouseButton = ev
	if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP):
		_scroll(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		var bi: int = bench_at(mp)
		if bi >= 0:
			sell_bench(bi)
			return
		var w: Tower = stand.wreck_at(game.h2w(mp))
		if w != null:
			stand.clear_wreck(w)
			return
		var tw: Tower = _tower_at(game.h2w(mp))
		if tw != null:
			if sell_armed == tw and sell_armed_t > 0.0:
				sell_field(tw)
				sell_armed = null
			else:
				sell_armed = tw
				sell_armed_t = 2.5
				game.fx.text(tw.position + Vector2(0, -30), "SELL +%d?" % int(round(tw.invested * num("sell_field", 0.5))), Color("ffb08a"), 8, 1.2)
				Sfx.play("ui_click", 0.8)
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		drag_pos = mp
		press_pos = mp
		if btn_rect("fight").has_point(mp):
			stand.fight()
			return
		if btn_rect("shop").has_point(mp):
			stand.back_to_shop()
			return
		var bi2: int = bench_at(mp)
		if bi2 >= 0:
			drag_from = bi2
			Sfx.play("ui_click", 1.2)
			return
		var w2: Tower = stand.wreck_at(game.h2w(mp))
		if w2 != null:
			stand.try_rebuild(w2)
			return
		var tw2: Tower = _tower_at(game.h2w(mp))
		if tw2 != null:
			drag_tower = tw2
			Sfx.play("ui_click", 1.2)
		return
	# released
	if drag_from >= 0:
		if not bench_rect().has_point(mp):
			place_from_bench(drag_from, game.h2w(mp))
		drag_from = -1
	elif drag_tower != null:
		if bench_rect().has_point(mp):
			unplace(drag_tower)
		elif mp.distance_to(press_pos) > 3.0:
			move_tower(drag_tower, game.h2w(mp))
		drag_tower = null


## 0.42 walls: W (or the wall button) switches the placement view to walls; drag to build a line, right-drag to take
## segments down (this shop's segments refund in full). Returns true when the event was used.
func _wall_input(ev: InputEvent, mp: Vector2) -> bool:
	var w: StandWalls = stand.walls
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo and (ev as InputEventKey).keycode == KEY_W:
		wall_mode = not wall_mode
		wall_drag = 0
		Sfx.play("ui_click", 1.1)
		return true
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and btn_rect("walls").has_point(mp):
		wall_mode = not wall_mode
		wall_drag = 0
		Sfx.play("ui_click", 1.1)
		return true
	if not wall_mode:
		return false
	var c: Vector2i = w.cell_at(game.h2w(mp))
	if ev is InputEventMouseMotion:
		drag_pos = mp
		wall_ghost = c
		if wall_drag != 0:
			_wall_stroke(wall_last, c)
			wall_last = c
		return true
	if not ev is InputEventMouseButton:
		return false
	var mb: InputEventMouseButton = ev
	if mp.y < 36.0 or bench_rect().has_point(mp):
		return false   # the top band and the bench keep their buttons
	if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			wall_drag = 1 if mb.button_index == MOUSE_BUTTON_LEFT else 2
			wall_last = c
			_wall_paint(c)
		else:
			wall_drag = 0
		return true
	return false


func _wall_paint(c: Vector2i) -> void:
	var w: StandWalls = stand.walls
	if wall_drag == 1:
		if not w.build(c) and w.can_build(c) == "" and (w.left() <= 0 or game.gold < w.price()):
			Sfx.play("denied")
	elif wall_drag == 2:
		w.remove(c)


## Fill every cell between two drag points (a staircase, so fast drags leave no holes).
func _wall_stroke(a: Vector2i, b: Vector2i) -> void:
	var p: Vector2i = a
	var n: int = 0
	while p != b and n < 64:
		var d: Vector2i = b - p
		if absi(d.x) >= absi(d.y):
			p.x += signi(d.x)
		else:
			p.y += signi(d.y)
		_wall_paint(p)
		n += 1


func _tower_at(p: Vector2) -> Tower:
	for tw: Tower in game.towers:
		if not tw.turret and tw.position.distance_to(p + Vector2(0, 6)) <= 16.0:
			return tw
	return null


func update(dt: float) -> void:
	t += dt
	sell_armed_t = maxf(0.0, sell_armed_t - dt)
	for k: String in flash.keys():
		if not k.ends_with("_n"):
			flash[k] = float(flash[k]) - dt
			if float(flash[k]) <= 0.0:
				flash.erase(k)


# ================================================================ pixel kit
static func vt(name: String) -> Texture2D:
	if not _tex.has(name):
		var p: String = "res://art/ui/vault/%s.png" % name
		_tex[name] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _tex[name]


static func nine(ci: CanvasItem, name: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	if vt(name) == null:
		ci.draw_rect(r, Color(0.1, 0.08, 0.09))
		return
	if not _boxes.has(name):
		var sb: StyleBoxTexture = StyleBoxTexture.new()
		sb.texture = vt(name)
		var m: float = float(VAULT_MARGINS.get(name, 4))
		sb.texture_margin_left = m
		sb.texture_margin_right = m
		sb.texture_margin_top = m
		sb.texture_margin_bottom = m
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		_boxes[name] = sb
	var box: StyleBoxTexture = _boxes[name]
	box.modulate_color = mod
	ci.draw_style_box(box, Rect2(r.position.round(), r.size.round()))


## 0.45 Soft Arcade: ChatGPT's painted panels (art/ui/soft, tools/ui_art/make_soft_ui.py), stored at 2x and drawn into
## their game-size rect (on a 2x window one art pixel is one screen pixel).
static func soft(ci: CanvasItem, name: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var key: String = "soft:" + name
	if not _tex.has(key):
		var p: String = "res://art/ui/soft/%s.png" % name
		_tex[key] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	var tx: Texture2D = _tex[key]
	if tx == null:
		ci.draw_rect(r, Color(0.12, 0.1, 0.13, 0.85))
		return
	ci.draw_texture_rect(tx, Rect2(r.position.round(), r.size), false, mod)


## 0.45: text at an exact size (no font scale), with the usual 1 px shadow. The Soft Arcade layout sizes its text
## by hand: a step smaller than the old vault (jan: smaller, but readable). The glyphs are rasterised at twice the size
## and drawn at half scale, so on a 2x window small text stays as sharp as in the mock-up (a 7 px raster is not).
static func ft(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, shadow: bool = true) -> void:
	var font: Font = Hud.ui_font()
	var w: float = -1.0
	var at: Vector2 = p
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		w = 1280.0
		at.x -= 320.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		w = 800.0
		at.x -= 400.0
	ci.draw_set_transform(at, 0.0, Vector2(0.5, 0.5))
	if shadow:
		ci.draw_string(font, Vector2(2, 2), s, align, w, size * 2, Color(0.04, 0.02, 0.03, col.a * 0.8))
	ci.draw_string(font, Vector2.ZERO, s, align, w, size * 2, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func fw(s: String, size: int) -> float:
	return Hud.ui_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size * 2).x * 0.5


static func fwrap(ci: CanvasItem, p: Vector2, s: String, w: float, size: int, col: Color, lh: float, max_lines: int = 3) -> void:
	var line: String = ""
	var y: float = p.y
	var n: int = 0
	for word: String in s.split(" "):
		var tryl: String = word if line == "" else line + " " + word
		if fw(tryl, size) > w and line != "":
			ft(ci, Vector2(p.x, y), line, size, col, HORIZONTAL_ALIGNMENT_LEFT, false)
			n += 1
			if n >= max_lines:
				return
			y += lh
			line = word
		else:
			line = tryl
	if line != "":
		ft(ci, Vector2(p.x, y), line, size, col, HORIZONTAL_ALIGNMENT_LEFT, false)


## 0.45: a quiet key hint (thin box, muted letters).
static func soft_key(ci: CanvasItem, p: Vector2, s: String) -> float:
	var w: float = maxf(10.0, fw(s, 7) + 7.0)
	ci.draw_rect(Rect2(p, Vector2(w, 10)), Color(0.07, 0.055, 0.07, 0.47))
	ci.draw_rect(Rect2(p, Vector2(w, 10)), Color(0.43, 0.38, 0.42, 0.55), false, 1.0)
	ft(ci, Vector2(p.x + w / 2.0, p.y + 8), s, 7, MUTE, HORIZONTAL_ALIGNMENT_CENTER, false)
	return w


static func icon(ci: CanvasItem, name: String, c: Vector2, s: float = 1.0, mod: Color = Color.WHITE) -> void:
	var tx: Texture2D = vt(name)
	if tx == null:
		return
	var sz: Vector2 = tx.get_size() * s
	ci.draw_texture_rect(tx, Rect2((c - sz * 0.5).round(), sz), false, mod)


static func plaque(ci: CanvasItem, c: Vector2, w: float) -> void:
	var tx: Texture2D = vt("plaque")
	if tx == null:
		return
	var h: float = tx.get_size().y
	var cap: float = 14.0
	var x0: float = round(c.x - w / 2.0)
	var y0: float = round(c.y - h / 2.0)
	ci.draw_texture_rect_region(tx, Rect2(x0, y0, cap, h), Rect2(0, 0, cap, h))
	ci.draw_texture_rect_region(tx, Rect2(x0 + w - cap, y0, cap, h), Rect2(tx.get_size().x - cap, 0, cap, h))
	var mid_w: float = tx.get_size().x - 2.0 * cap
	var x: float = x0 + cap
	while x < x0 + w - cap:
		var seg: float = minf(mid_w, x0 + w - cap - x)
		ci.draw_texture_rect_region(tx, Rect2(x, y0, seg, h), Rect2(cap, 0, seg, h))
		x += seg


static func txt(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	Ornate.shadow_text(ci, p, s, size, col, align, w)


static func wrap_text(ci: CanvasItem, p: Vector2, s: String, w: float, size: int, col: Color, lh: float, max_lines: int = 3) -> void:
	var line: String = ""
	var y: float = p.y
	var n: int = 0
	for word: String in s.split(" "):
		var tryl: String = word if line == "" else line + " " + word
		if Hud.text_width(tryl, size) > w and line != "":
			txt(ci, Vector2(p.x, y), line, size, col)
			n += 1
			if n >= max_lines:
				return
			y += lh
			line = word
		else:
			line = tryl
	if line != "":
		txt(ci, Vector2(p.x, y), line, size, col)


func pips(ci: CanvasItem, c: Vector2, lv: int) -> void:
	for i in 3:
		icon(ci, "pip_on" if i < lv else "pip_off", c + Vector2((i - 1) * 6.0, 0))


func price(ci: CanvasItem, r: Rect2, n: int, deny_key: String, free_ok: bool = false) -> void:
	# 0.45 Soft Arcade: coin + number, right-aligned to r's right edge on its text baseline (red when you can't pay)
	var dx: float = game.hud._deny_off(deny_key)
	var x: float = r.end.x + dx
	var y: float = r.position.y + r.size.y - 4.0
	if n <= 0 and free_ok:
		ft(ci, Vector2(x, y), "FREE", 9, Color("9ed88a"), HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var s: String = str(n)
	ft(ci, Vector2(x, y), s, 9, GOLD if n <= game.gold else Color("ff7a6a"), HORIZONTAL_ALIGNMENT_RIGHT)
	icon(ci, "coin", Vector2(x - fw(s, 9) - 6.0, y - 3.5))


func tower_draw(ci: CanvasItem, foot: Vector2, kind: String, lv: int, s: float = 1.0, mod: Color = Color.WHITE) -> void:
	var p: int = 0
	var rec: Dictionary = (merge_sect().get("recipes", {}) as Dictionary).get(kind, {})
	var lst: Array = rec.get(str(lv), [])
	var best: int = 0
	for pair: Variant in lst:
		if int((pair as Array)[1]) > best:
			best = int((pair as Array)[1])
			p = int((pair as Array)[0])
	var key: String = kind if lv <= 1 else "%s_%d_%d" % [kind, p, 1 if best <= 2 else 2]
	if Art.hd2.has(key + "_dk"):
		key += "_dk"
	elif not Art.tex.has(key):
		key = kind + "_dk" if Art.hd2.has(kind + "_dk") else kind
	ci.draw_set_transform(foot + Vector2(0, -1), 0.0, Vector2(1.0, 0.35))
	ci.draw_circle(Vector2.ZERO, 12.0 * s, Color(0, 0, 0, 0.35))
	if lv >= 2:
		ci.draw_arc(Vector2.ZERO, 15.0 * s, 0, TAU, 32, Color("c8d0e8", 0.5) if lv == 2 else Color("ff5a2a", 0.8), 2.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.draw_at_foot(ci, key, foot, false, false, mod, s)


# ================================================================ drawing: the shop
func draw_shop(h: Hud) -> void:
	var mp: Vector2 = h.get_local_mouse_position()
	# 0.45 Soft Arcade (jan's pick): the field stays visible under a light scrim
	h.draw_rect(Rect2(-20, -30, 680, 420), Color(0.03, 0.024, 0.04, 0.12))
	_draw_header(h)
	ft(h, Vector2(15, 59), "TOWERS", 7, MUTE)
	ft(h, Vector2(459, 59), "CARDS", 7, MUTE)
	for i in 3:
		if i < towers_offer.size():
			_tower_card(h, card_rect(false, i), towers_offer[i], i, card_rect(false, i).has_point(mp))
		if i < augs_offer.size():
			_aug_card(h, card_rect(true, i), augs_offer[i], i, card_rect(true, i).has_point(mp))
	_draw_buttons(h, mp)
	_draw_lens_row(h, mp)
	_draw_bench(h, mp)
	if flash.has("interest"):
		ft(h, Vector2(320, 84), "INTEREST +%d" % int(flash.get("interest_n", 0.0)), 9, Color(GOLD, minf(1.0, float(flash["interest"]))), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_header(h: Hud) -> void:
	soft(h, "title", Rect2(188, 8, 264, 26))
	ft(h, Vector2(320, 26), "THE IRON VAULT", 12, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	# gold | keep
	var r: Rect2 = Rect2(262, 38, 116, 18)
	soft(h, "chip", r)
	icon(h, "coin", r.position + Vector2(13, 9.5))
	ft(h, r.position + Vector2(20, 13), str(game.gold), 9, GOLD)
	soft_icon(h, "keep_icon", r.position + Vector2(66, 9))
	ft(h, r.position + Vector2(73, 13), "%d/%d" % [int(game.core_hp), int(game.core_max())], 8, TXT if game.core_hp >= game.core_max() - 0.5 else Color("ff9a7a"))
	_level_block(h, Vector2(274, 57))


static func soft_icon(ci: CanvasItem, name: String, c: Vector2, mod: Color = Color.WHITE) -> void:
	var key: String = "soft:" + name
	if not _tex.has(key):
		var p: String = "res://art/ui/soft/%s.png" % name
		_tex[key] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	var tx: Texture2D = _tex[key]
	if tx != null:
		ci.draw_texture(tx, (c - tx.get_size() * 0.5).round(), mod)


func _level_block(h: CanvasItem, p: Vector2) -> void:
	if stand.waves_mode():
		# 0.43: the wave just fought and a quiet trophy row (gold = won, dark = lost, dim = to come)
		var ws: String = "WAVE %d/%d" % [mini(game.wave_index + 1, stand.chapters()), stand.chapters()]
		ft(h, p + Vector2(0, 9), ws, 8, SOFT_GOLD)
		stand.draw_trophies_soft(h, p + Vector2(fw(ws, 8) + 10, 6), -1)
		return
	icon(h, "xp", p + Vector2(4, 5))
	ft(h, p + Vector2(12, 9), "LEVEL %d" % stand.level, 8, SOFT_GOLD)
	var xr: Rect2 = Rect2(p.x + 56, p.y + 4, 40, 3)
	h.draw_rect(xr.grow(1), Color(0, 0, 0, 0.5))
	h.draw_rect(Rect2(xr.position, Vector2(xr.size.x * clampf(stand.xp / maxf(1.0, stand.xp_need()), 0.0, 1.0), xr.size.y)), Color("8c6aff", 0.8))


func _flip(i: int) -> float:
	return clampf(float(flash.get("card%d" % i, 0.0)) / 0.28, 0.0, 1.0)


## A reroll flips the cards: the frame squashes shut and opens again (contents hidden while it turns).
func _flipping(h: Hud, r: Rect2, i: int) -> bool:
	var flip: float = _flip(i)
	if flip <= 0.0:
		return false
	var k: float = absf(cos(flip * PI))
	var rr: Rect2 = Rect2(r.position.x, r.get_center().y - r.size.y * k * 0.5, r.size.x, maxf(4.0, r.size.y * k))
	soft(h, "offer", rr)
	return true


func _tower_card(h: Hud, r: Rect2, o: Dictionary, i: int, hot: bool) -> void:
	if bool(o["sold"]):
		_sold(h, r)
		return
	var kind: String = String(o["kind"])
	var lv: int = int(o["lv"])
	var have: int = copies(kind, lv)
	var completes: bool = have >= 2
	if _flipping(h, r, i):
		return
	if completes:
		var k: float = 0.5 + 0.5 * sin(t * 5.0)
		h.draw_rect(r.grow(1), Color(SOFT_GOLD, 0.18 + 0.2 * k), false, 1.0)
	soft(h, "offer_hot" if hot else "offer", r)
	tower_draw(h, r.position + Vector2(23, r.size.y - 7), kind, lv, 1.25)
	var name: String = merge_name(kind, lv)
	ft(h, r.position + Vector2(48, 16), name, 10, TXT)
	pips(h, r.position + Vector2(54 + fw(name, 10) + 6, 12), lv)
	# merge sockets: copies you own of this kind + level; the offer would fill the next one
	for s in 3:
		var sr: Rect2 = Rect2(r.position.x + 48 + s * 7, r.position.y + 25, 5, 5)
		h.draw_rect(sr, Color(0.08, 0.06, 0.08, 0.6))
		if s < have:
			h.draw_rect(sr.grow(-1), Color(SOFT_GOLD, 0.82))
		elif s == have and completes:
			h.draw_rect(sr.grow(-1), Color(SOFT_GOLD, 0.2 + 0.2 * sin(t * 6.0)))
		h.draw_rect(sr, Color(0.4, 0.35, 0.38, 0.65), false, 1.0)
	var tr: String = String(o.get("tr", ""))
	if tr != "":
		# 0.43: an L2/L3 offer's trait: its gem + name (the effect shows while hovered)
		trait_gem(h, r.position + Vector2(74, 28), tr)
		ft(h, r.position + Vector2(80, 31), TowerFun.trait_name(tr) if not hot else TowerFun.trait_text(tr), 7, TowerFun.trait_color(tr).lerp(MUTE, 0.25), HORIZONTAL_ALIGNMENT_LEFT, false)
	elif lv < 3:
		ft(h, r.position + Vector2(72, 31), "> " + merge_name(kind, lv + 1), 7, SOFT_GOLD if completes else MUTE, HORIZONTAL_ALIGNMENT_LEFT, false)
	price(h, Rect2(r.end.x - 60, r.position.y + 8, 48, 14), int(o["price"]), "shop:t%d" % i)
	_lock(h, r, o, hot)
	ft(h, r.position + Vector2(r.size.x - 20, r.size.y - 7), str(i + 1), 7, Color(MUTE, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, false)


func _aug_card(h: Hud, r: Rect2, o: Dictionary, i: int, hot: bool) -> void:
	if bool(o["sold"]):
		_sold(h, r)
		return
	var id: String = String(o["id"])
	var a: Dictionary = Balance.AUGMENTS.get(id, {})
	var rid: String = String(a.get("rarity", "standard"))
	var rc: Color = Color(RAR.get(rid, Color.WHITE)).lerp(Color("dcd2c8"), 0.25)
	if _flipping(h, r, i + 3):
		return
	soft(h, "offer_hot" if hot else "offer", r)
	var c: Vector2 = r.position + Vector2(23, 24)
	h.draw_circle(c, 15.0, Color(0, 0, 0, 0.35))
	h.draw_arc(c, 15.0, 0, TAU, 32, Color(rc, 0.32), 1.0)
	var set_icon: String = "set_" + String(a.get("tag", ""))
	if card_icon(h, id, c):
		pass   # 0.42: the card's own icon (ChatGPT's Last Stand set)
	elif vt(set_icon) != null:
		icon(h, set_icon, c, 1.5)
	else:
		icon(h, "gem_" + rid, c, 2.0)
	var nm: String = game.aug.display_name(id)
	ft(h, r.position + Vector2(46, 15), nm, 10, rc)
	var gx: float = r.position.x + 49 + fw(nm, 10)
	h.draw_colored_polygon(PackedVector2Array([Vector2(gx + 2, r.position.y + 8), Vector2(gx + 4, r.position.y + 10), Vector2(gx + 2, r.position.y + 12), Vector2(gx, r.position.y + 10)]), Color(rc, 0.67))
	fwrap(h, r.position + Vector2(46, 24), String(a.get("desc", "")), r.size.x - 60, 7, Color("ccc0b8"), 7, 3)
	price(h, Rect2(r.end.x - 60, r.position.y + 5, 48, 14), int(o["price"]), "shop:a%d" % i)
	ft(h, r.position + Vector2(r.size.x - 18, r.size.y - 4), str(i + 4), 7, Color(MUTE, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, false)
	_lock(h, r, o, hot)


## 0.43: the little padlock on a card (click: freeze this card); a frozen card gets a frost rim.
func _lock(h: Hud, r: Rect2, o: Dictionary, hot: bool) -> void:
	if not one_freeze():
		return
	var on: bool = bool(o.get("frz", false))
	if on:
		h.draw_rect(r.grow(1), Color(ICE, 0.5 + 0.15 * sin(t * 4.0)), false, 1.0)
		h.draw_rect(r.grow(-4), Color(ICE, 0.06))
	if on or hot:
		var lr: Rect2 = lock_rect(r)
		var lh: bool = lr.has_point(h.get_local_mouse_position())
		icon(h, "lock" if on else "lock_open", lr.get_center(), 1.0, ICE if on or lh else Color(1, 1, 1, 0.5))


## 0.43: a trait gem (a small diamond in the trait's colour).
static func trait_gem(ci: CanvasItem, c: Vector2, tr: String) -> void:
	var col: Color = TowerFun.trait_color(tr)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), Color(0, 0, 0, 0.85))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), col)
	ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(1, 1)), Color(1, 1, 1, 0.8))


static var _icons: Dictionary = {}
static var _icon_tex: Texture2D = null


## 0.42: a Last Stand card's own 24 px icon from art/ui/ls_icons (false when it has none: the set icon is used).
static func card_icon(ci: CanvasItem, id: String, c: Vector2) -> bool:
	if _icons.is_empty():
		var f: FileAccess = FileAccess.open("res://art/ui/ls_icons/icons.json", FileAccess.READ)
		if f == null:
			_icons = {"": []}
			return false
		_icons = (JSON.parse_string(f.get_as_text()) as Dictionary).get("icons", {"": []})
		_icon_tex = load("res://art/ui/ls_icons/atlas.png") as Texture2D
	if not _icons.has(id) or _icon_tex == null:
		return false
	var cr: Array = _icons[id]
	ci.draw_texture_rect_region(_icon_tex, Rect2((c - Vector2(12, 12)).round(), Vector2(24, 24)),
		Rect2(float(cr[0]) * 24.0, float(cr[1]) * 24.0, 24.0, 24.0))
	return true


func _sold(h: Hud, r: Rect2) -> void:
	soft(h, "offer", r, Color(0.55, 0.52, 0.55, 0.6))
	ft(h, r.get_center() + Vector2(0, 3), "SOLD", 8, Color(MUTE, 0.6), HORIZONTAL_ALIGNMENT_CENTER, false)


func _btn(h: Hud, r: Rect2, frame: String, hot: bool) -> Rect2:
	var rr: Rect2 = r
	rr.position += h._press_off(r)
	nine(h, "button_hot" if hot and frame == "button" else frame, rr, Color(1.15, 1.1, 1.1) if hot and frame != "button" else Color.WHITE)
	return rr


func _keycap(h: Hud, p: Vector2, s: String) -> void:
	var w: float = Hud.text_width(s, 7) + 6.0
	h.draw_rect(Rect2(p, Vector2(w, 11)), Color("0c080a"))
	h.draw_rect(Rect2(p + Vector2(1, 1), Vector2(w - 2, 9)), Color("3a3439"))
	h.draw_rect(Rect2(p + Vector2(1, 1), Vector2(w - 2, 1)), Color("8e868c"))
	Hud.text(h, p + Vector2(3, 9), s, 7, TXT)


func _draw_buttons(h: Hud, mp: Vector2) -> void:
	# reroll: a die + the price (the first one each shop is free)
	var rb: Rect2 = btn_rect("reroll")
	var r: Rect2 = Rect2(rb.position + h._press_off(rb), rb.size)
	soft(h, "row", r, Color(1.12, 1.1, 1.1) if rb.has_point(mp) else Color.WHITE)
	var spin: float = float(flash.get("reroll", 0.0))
	h.draw_set_transform(r.position + Vector2(13, 10.5), spin * 18.0, Vector2.ONE)
	icon(h, "dice", Vector2.ZERO)
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ft(h, r.position + Vector2(25, 14), "Reroll", 9, TXT)
	price(h, Rect2(r.end.x - 60, r.position.y + 4, 48, 14), reroll_cost(), "shop:reroll", true)
	# old chapter mode: the Freeze button (waves mode has a padlock on each card instead)
	if not one_freeze():
		var fb: Rect2 = btn_rect("freeze")
		var f: Rect2 = Rect2(fb.position + h._press_off(fb), fb.size)
		soft(h, "row", f, Color(1.12, 1.1, 1.1) if fb.has_point(mp) else Color.WHITE)
		if frozen:
			h.draw_rect(f.grow(1), Color(ICE, 0.6), false, 1.0)
		var dx: float = h._deny_off("shop:freeze")
		icon(h, "lock" if frozen else "lock_open", f.position + Vector2(13 + dx, 10.5), 1.0, ICE if frozen else Color.WHITE)
		ft(h, f.position + Vector2(25 + dx, 14), "Frozen" if frozen else "Freeze", 9, ICE if frozen else (TXT if freeze_ready() else MUTE))
		if frozen:
			for i in 3:
				h.draw_rect(card_rect(false, i).grow(1), Color(ICE, 0.4), false, 1.0)
				h.draw_rect(card_rect(true, i).grow(1), Color(ICE, 0.4), false, 1.0)
	_draw_leave(h, mp)


func _draw_leave(h: Hud, mp: Vector2) -> void:
	# leave -> the field
	var lb: Rect2 = btn_rect("leave")
	var l: Rect2 = Rect2(lb.position + h._press_off(lb), lb.size)
	soft(h, "leave", l, Color(1.12, 1.1, 1.1) if lb.has_point(mp) else Color.WHITE)
	icon(h, "fight", l.position + Vector2(22, 15))
	ft(h, l.position + Vector2(36, 19), "To the field", 10, TXT)
	soft_key(h, Vector2(l.end.x - 40, l.position.y + 10), "Space")


func _draw_lens_row(h: Hud, mp: Vector2) -> void:
	var r0: Rect2 = btn_rect("lv:" + Stand.STATS[0])
	ft(h, r0.position + Vector2(3, -5), "LENS", 7, MUTE)
	var lc: Color = Color("aad6e4")
	for st: String in Stand.STATS:
		var br: Rect2 = btn_rect("lv:" + st)
		var r: Rect2 = Rect2(br.position + h._press_off(br), br.size)
		soft(h, "row", r, Color(1.12, 1.1, 1.1) if br.has_point(mp) else Color.WHITE)
		icon(h, String(LENS_ICON[st]), r.position + Vector2(12, 10.5))
		ft(h, r.position + Vector2(24, 14), "%s" % Stand.STAT_NAMES[st], 8, TXT)
		ft(h, r.position + Vector2(84, 14), stand._stat_now(st), 8, lc)
		pips_n(h, r.position + Vector2(24, 16), int(stand.lv[st]))
		price(h, Rect2(r.end.x - 60, r.position.y + 4, 48, 14), stand.level_cost(st), "lens:" + st)
	if stand.waves_mode():
		return   # 0.43: the keep is whole again every wave
	var mr: Rect2 = btn_rect("mend")
	var full: bool = game.core_hp >= game.core_max() - 0.5
	soft(h, "row", mr, Color(1.12, 1.1, 1.1) if mr.has_point(mp) and not full else Color.WHITE)
	icon(h, "hammer", mr.position + Vector2(12, 10.5), 1.0, Color.WHITE if not full else Color(1, 1, 1, 0.4))
	ft(h, mr.position + Vector2(24, 14), "Mend", 8, TXT if not full else MUTE)
	ft(h, mr.position + Vector2(84, 14), "+%d" % int(stand.repair_amount()), 8, Color("9ed88a") if not full else MUTE)
	if not full:
		price(h, Rect2(mr.end.x - 60, mr.position.y + 4, 48, 14), stand.repair_cost(), "repair")


## Small level ticks under a lens stat (one per level bought, up to 10 shown).
func pips_n(h: CanvasItem, p: Vector2, n: int) -> void:
	for i in mini(n, 10):
		h.draw_rect(Rect2(p + Vector2(i * 4, 0), Vector2(3, 1)), Color(stand.color().lightened(0.3), 0.65))


func _draw_bench(h: Hud, mp: Vector2) -> void:
	var r: Rect2 = bench_rect()
	var in_shop: bool = stand.phase == "shop"
	var fc: String = "%d/%d" % [field_count(), stand.max_towers()]
	if in_shop:
		# 0.45 Soft Arcade: the bench dock with 5 x 2 trays; the field count sits by the label
		soft(h, "bench", r)
		ft(h, r.position + Vector2(10, 15), "BENCH", 8, TXT)
		var bx: float = r.position.x + 18 + fw("BENCH", 8)
		Art.draw_at_foot(h, "ballista_dk" if Art.hd2.has("ballista_dk") else "ballista", Vector2(bx, r.position.y + 15), false, false, Color(1, 1, 1, 0.7), 0.4)
		ft(h, Vector2(bx + 7, r.position.y + 14), fc, 7, MUTE if field_count() < stand.max_towers() else Color("e8a08a"), HORIZONTAL_ALIGNMENT_LEFT, false)
	else:
		soft(h, "dock", r)
	var merging: bool = flash.has("merge")
	for k in bench_slots():
		var sr: Rect2 = slot_rect(k)
		var i: int = k + bench_scroll
		soft(h, "tray" if in_shop else "slot", sr)
		if i >= bench.size():
			continue
		if i == drag_from:
			h.draw_rect(sr.grow(-2), Color(GOLD, 0.15))
			continue
		var b: Dictionary = bench[i]
		var hot: bool = sr.has_point(mp)
		var have: int = copies(String(b["kind"]), int(b["lv"]))
		if have >= 2 and int(b["lv"]) < 3:
			h.draw_rect(sr.grow(-1), Color(SOFT_GOLD, 0.3 + 0.2 * sin(t * 5.0)), false, 1.0)
		if hot:
			h.draw_rect(sr.grow(-3), Color(1, 1, 1, 0.06))
		var s: float = 1.2 if in_shop else 1.1
		tower_draw(h, Vector2(sr.get_center().x, sr.end.y - 8), String(b["kind"]), int(b["lv"]), s)
		pips(h, Vector2(sr.get_center().x, sr.end.y - 4), int(b["lv"]))
		if String(b.get("tr", "")) != "":
			trait_gem(h, sr.position + Vector2(sr.size.x - 7, 7), String(b["tr"]))
			if hot and in_shop:
				ft(h, Vector2(sr.get_center().x, sr.position.y - 3), TowerFun.trait_name(String(b["tr"])) + ": " + TowerFun.trait_text(String(b["tr"])), 7, TowerFun.trait_color(String(b["tr"])), HORIZONTAL_ALIGNMENT_CENTER)
		if merging and i == bench.size() - 1:
			h.draw_rect(sr.grow(1), Color(SOFT_GOLD, float(flash["merge"])), false, 1.0)
		if hot and in_shop:
			ft(h, Vector2(sr.get_center().x, sr.position.y + 10), "+%d" % int(b["paid"]), 7, Color(GOLD, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	if bench.size() > bench_slots():
		var more: bool = bench_scroll + bench_slots() < bench.size()
		txt(h, Vector2(r.end.x - 4, r.get_center().y + 10), ">" if more else "", 12, TXT, HORIZONTAL_ALIGNMENT_RIGHT)
		txt(h, Vector2(r.position.x + 3, r.get_center().y + 10), "<" if bench_scroll > 0 else "", 12, TXT)
	if flash.has("bench"):
		h.draw_rect(r.grow(1), Color(SOFT_GOLD, float(flash["bench"])), false, 1.0)


# ================================================================ drawing: the placement view
func draw_place(h: Hud) -> void:
	var mp: Vector2 = h.get_local_mouse_position()
	# 0.45 Soft Arcade (jan: "make the ui for placing towers match"): no band; Shop top-left, the wave chip (wave,
	# trophies, gold) top centre, Walls and Fight top-right, the bench in a strip at the bottom
	var sb: Rect2 = btn_rect("shop")
	var sr: Rect2 = Rect2(sb.position + h._press_off(sb), sb.size)
	soft(h, "button", sr, Color(1.12, 1.1, 1.1) if sb.has_point(mp) else Color.WHITE)
	icon(h, "coin", sr.position + Vector2(13, 11), 1.5)
	ft(h, sr.position + Vector2(24, 15), "Shop", 9, TXT)
	soft_key(h, Vector2(sr.end.x - 20, sr.position.y + 6), "R")
	var wr: Rect2 = Rect2(248, 6, 144, 26)
	soft(h, "wave", wr)
	if stand.waves_mode():
		ft(h, wr.position + Vector2(10, 13), "WAVE %d/%d" % [mini(game.wave_index + 1, stand.chapters()), stand.chapters()], 9, SOFT_GOLD)
		stand.draw_trophies_soft(h, wr.position + Vector2(16, 19), -1, 7.0)
	else:
		ft(h, wr.position + Vector2(10, 13), "LEVEL %d" % stand.level, 9, SOFT_GOLD)
	var gs: String = str(game.gold)
	ft(h, wr.position + Vector2(wr.size.x - 10, 14), gs, 10, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	icon(h, "coin", wr.position + Vector2(wr.size.x - 16 - fw(gs, 10), 10.5))
	var fb: Rect2 = btn_rect("fight")
	var fr: Rect2 = Rect2(fb.position + h._press_off(fb), fb.size)
	soft(h, "button", fr, Color(1.12, 1.1, 1.1) if fb.has_point(mp) else Color.WHITE)
	icon(h, "fight", fr.position + Vector2(13, 11))
	ft(h, fr.position + Vector2(24, 15), "Fight", 9, TXT)
	soft_key(h, Vector2(fr.end.x - 38, fr.position.y + 6), "Space")
	if StandWalls.on():
		_draw_wall_button(h, mp)
	# foes wait beyond the edges (red chevrons)
	var n: int = 0
	for e: Enemy in game.enemies:
		if not e.dead:
			n += 1
	for i in mini(n, 16):
		var a: float = TAU * i / maxf(1.0, minf(n, 16)) + 0.2
		var d: Vector2 = Vector2(cos(a), sin(a))
		var p: Vector2 = game.w2h(Balance.CORE_POS) + Vector2(d.x * 330.0, d.y * 200.0)
		p.x = clampf(p.x, 8.0, 632.0)
		p.y = clampf(p.y, 40.0, 292.0)
		var k: float = 0.5 + 0.5 * sin(t * 4.0 + i)
		var side: Vector2 = Vector2(d.y, -d.x)
		h.draw_colored_polygon(PackedVector2Array([p - d * 6, p + side * 5, p - side * 5]), Color(RED, 0.45 + 0.4 * k))
	# merged towers on the field show their level (world space: drawn under the camera mapping, 0.44)
	game.world_xform(h)
	for tw: Tower in game.towers:
		if not tw.turret and tw.mlv >= 1:
			pips(h, tw.position + Vector2(0, 10), tw.mlv)
		if tw == sell_armed and sell_armed_t > 0.0:
			h.draw_arc(tw.position + Vector2(0, -6), 18.0, 0, TAU, 32, Color("ff9a7a", 0.8), 1.0)
	# wrecks: rebuild price
	for w: Tower in stand.wrecks:
		var rc: int = stand.rebuild_cost(w)
		h.draw_arc(w.position + Vector2(0, -4), 14.0, 0, TAU, 24, Color(GOLD, 0.35 + 0.2 * sin(t * 4.0)), 1.0)
		icon(h, "hammer", w.position + Vector2(-8, -24))
		txt(h, w.position + Vector2(2, -19), str(rc), 7, GOLD if rc <= game.gold else Color("ff7a6a"))
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_bench(h, mp)
	# the dragged tower
	if drag_from >= 0 and drag_from < bench.size():
		var b: Dictionary = bench[drag_from]
		_ghost(h, mp, String(b["kind"]), int(b["lv"]), null)
	elif drag_tower != null and mp.distance_to(press_pos) > 3.0:
		_ghost(h, mp, drag_tower.kind, drag_tower.mlv, drag_tower)


## 0.42: the wall button: a segment, how many are left this shop and the price. Lit while wall mode is on.
func _draw_wall_button(h: Hud, mp: Vector2) -> void:
	var w: StandWalls = stand.walls
	var wb: Rect2 = btn_rect("walls")
	var r: Rect2 = Rect2(wb.position + h._press_off(wb), wb.size)
	soft(h, "button_w", r, Color(1.12, 1.1, 1.1) if wb.has_point(mp) else Color.WHITE)
	if wall_mode:
		h.draw_rect(r.grow(-2), Color(SOFT_GOLD, 0.12))
		h.draw_rect(r.grow(-1), Color(SOFT_GOLD, 0.6), false, 1.0)
	var key: String = w._look() + "_base_post_intact"
	var t: Texture2D = w._art(key)
	if t != null:
		h.draw_texture_rect(t, Rect2(r.position + Vector2(7, 3), Vector2(t.get_width(), t.get_height()) * 0.9), false)
	ft(h, r.position + Vector2(21, 15), "x%d" % maxi(0, w.left()), 9, TXT if w.left() > 0 else Color("ff7a6a"))
	icon(h, "coin", r.position + Vector2(50, 11))
	ft(h, r.position + Vector2(56, 15), str(w.price()), 9, GOLD if game.gold >= w.price() else Color("ff7a6a"))
	soft_key(h, Vector2(r.end.x - 20, r.position.y + 6), "W")
	if wall_mode:
		# the wall grid round the keep: faint where a segment may go
		game.world_xform(h)
		for y in range(-9, 10):
			for x in range(-17, 18):
				var c: Vector2i = Vector2i(x, y)
				if w.can_build(c) == "":
					var at: Vector2 = w.world(c)
					h.draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.88, 0.62, 0.35))
		h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ghost(h: Hud, p: Vector2, kind: String, lv: int, ignore: Tower) -> void:
	var on_bench: bool = bench_rect().has_point(p)
	var wp: Vector2 = game.h2w(p)   # 0.44: the field is zoomed out; the ghost is drawn at field scale
	var ok: bool = on_bench or (game.placement_block(wp, ignore) == "" and (ignore != null or field_count() < stand.max_towers()))
	if on_bench:
		tower_draw(h, p + Vector2(0, 8), kind, lv, 1.0, Color(1, 1, 1, 0.75))
		return
	game.world_xform(h)
	h.draw_arc(wp, game.zone_radius(), 0, TAU, 40, Color(0.6, 1.0, 0.6, 0.45) if ok else Color(1.0, 0.4, 0.35, 0.6), 1.0)
	tower_draw(h, wp + Vector2(0, 8), kind, lv, 1.0, Color(1, 1, 1, 0.75) if ok else Color(1, 0.5, 0.45, 0.7))
	h.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ================================================================ save
func snapshot() -> Dictionary:
	return {"towers": towers_offer.duplicate(true), "augs": augs_offer.duplicate(true), "rerolls": rerolls, "frozen": frozen,
		"freeze_wait": freeze_wait, "shops": shops, "bench": bench.duplicate(true)}


func apply(d: Dictionary) -> void:
	towers_offer.clear()
	for o: Variant in d.get("towers", []):
		var od: Dictionary = o
		towers_offer.append({"kind": String(od["kind"]), "lv": int(od["lv"]), "price": int(od["price"]), "sold": bool(od["sold"]),
			"tr": String(od.get("tr", "")), "frz": bool(od.get("frz", false))})
	augs_offer.clear()
	for o2: Variant in d.get("augs", []):
		var ad: Dictionary = o2
		if Balance.AUGMENTS.has(String(ad["id"])):
			augs_offer.append({"id": String(ad["id"]), "price": int(ad["price"]), "sold": bool(ad["sold"]), "frz": bool(ad.get("frz", false))})
	rerolls = int(d.get("rerolls", 0))
	frozen = bool(d.get("frozen", false))
	freeze_wait = int(d.get("freeze_wait", 0))
	shops = int(d.get("shops", 0))
	bench.clear()
	for b: Variant in d.get("bench", []):
		var bd: Dictionary = b
		bench.append({"kind": String(bd["kind"]), "lv": int(bd["lv"]), "paid": int(bd["paid"]), "tr": String(bd.get("tr", "")), "vk": int(bd.get("vk", 0))})
