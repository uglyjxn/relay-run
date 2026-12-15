class_name Hud
extends Control
## HUD and full-screen overlays (title and pause menus, settings, controls, augment
## draft, build panel, victory, defeat, debug overlay). Drawn in the 640x360 base resolution.

var game: Game
var anim: float = 0.0
# 0.44 (jan: smooth in-game transitions): a quick fade (from dark) and slide whenever the in-game screen changes
const TRANS_TIME: float = 0.25
var _scr_key: String = "title"
var _scr_prev: String = "title"
var _scr_t: float = 9.0
var card_focus: int = 0
var _last_gold: int = -1
var gold_pulse: float = 0.0        # 0.7: the purse flashes when coins come in
var gold_gain: int = 0             # gold gained in the last moment, shown as "+N" beside the purse
var gold_gain_t: float = 0.0
# 0.15 polish
const LOW_CORE := 0.3              # core share below which the screen edge pulses and the heart beats
const FLY_TIME := 0.5              # seconds a picked-up coin takes to reach the purse
var flyers: Array[Dictionary] = [] # coins flying to the purse {from, t, value, delay}
var tick_left: float = 0.0         # wave bonus still counting into the purse
var tick_rate: float = 0.0
var purse_pos: Vector2 = Vector2(260, 11)
var deny_key: String = ""          # "card:<kind>" or "up:<path>": that price shakes red
var deny_t: float = 0.0
var pip_path: int = -1             # the tier pip just bought flashes
var pip_t: float = 0.0
var flip_t: Array[float] = [0.0, 0.0, 0.0, 0.0]   # draft card flip after a reroll
var draft_t: float = 0.0           # time since the current draft opened (cards deal in)
var _draft_open: bool = false
var set_flash_tag: String = ""
var set_flash_t: float = 0.0
var _hover_id: String = ""         # for the soft hover tick on drawn buttons
var _end_counted: int = -1

const BG := Color(0.11, 0.09, 0.11, 0.92)
const PANEL := Color("2a2128")
const EDGE := Color("6e5856")
const TXT := Color("faece0")
const DIM := Color("b09a94")
const ACCENT := Color("3ec1d3")
const ICE := Color("8fd8ff")   # 0.20: frozen draft cards
const GOLD := Color("ffd84a")
const ENDLESS_COL := Color("ff9ae0")   # 0.19: Endless labels


# In-game UI font (jan, 0.14): Jersey 20. --ui-font=jersey | pixelify | default overrides it
# (default = Godot's built-in font). OFL fonts and licences in art/fonts.
static var _font: Font = null
static var font_scale: float = 1.0
static var font_live: bool = false   # true while drawing the in-game UI (not the title screen)


static func load_font(choice: String) -> void:
	var path: String = ""
	match choice:
		"jersey":
			path = "res://art/fonts/Jersey20-Regular.ttf"
			font_scale = 1.45
		"pixelify":
			path = "res://art/fonts/PixelifySans-Regular.ttf"
			font_scale = 1.15
	if path == "":
		_font = null
		font_scale = 1.0
		return
	var f: FontFile = load(path)
	# pixel fonts: no smoothing
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	_font = f


static func ui_font() -> Font:
	return _font if font_live and _font != null else ThemeDB.fallback_font


static func fs(size: int) -> int:
	return maxi(1, int(round(size * font_scale))) if font_live and _font != null else size


static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font: Font = ui_font()
	size = fs(size)
	var w: float = width
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_CENTER and width < 0.0:
		w = 640.0
		p.x -= 320.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and width < 0.0:
		w = 400.0
		p.x -= 400.0
	ci.draw_string(font, p, s, align, w, size, col)


static func text_width(s: String, size: int) -> float:
	return ui_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


func _ready() -> void:
	Hud.load_font("jersey")   # 0.14: jan picked Jersey 20 for the in-game UI (title screen keeps the default)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ui-style="):
			Ornate.style = a.get_slice("=", 1)
		if a.begins_with("--ui-skin="):
			UiKit.set_skin(a.get_slice("=", 1))
		if a.begins_with("--ui-font="):
			Hud.load_font(a.get_slice("=", 1))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


var _combat_redraw_t: float = 0.0
## 0.21: coins flying to the purse are drawn on their own layer at full frame rate, so they stay
## smooth while the rest of the combat HUD redraws at 30 fps.
var _fly_layer: Node2D = null


## True while the combat HUD redraws at the reduced rate (the fly layer then draws the coins).
func combat_throttled() -> bool:
	return game != null and game.state == Game.State.WAVE and not game.paused and not Settings.debug_overlay \
		and game.menu_stack.is_empty()


func _draw_fly_layer() -> void:
	if combat_throttled():
		_draw_flyers(_fly_layer)


func _process(delta: float) -> void:
	if _fly_layer == null:
		_fly_layer = Node2D.new()
		_fly_layer.draw.connect(_draw_fly_layer)
		add_child(_fly_layer)
	_fly_layer.queue_redraw()
	anim += delta
	_update_transition(delta)
	gold_pulse = maxf(0.0, gold_pulse - delta * 3.0)
	gold_gain_t = maxf(0.0, gold_gain_t - delta)
	deny_t = maxf(0.0, deny_t - delta)
	pip_t = maxf(0.0, pip_t - delta)
	set_flash_t = maxf(0.0, set_flash_t - delta)
	for i in flip_t.size():
		flip_t[i] = maxf(0.0, flip_t[i] - delta)
	if gold_gain_t <= 0.0:
		gold_gain = 0
	for i in range(flyers.size() - 1, -1, -1):
		flyers[i]["t"] = float(flyers[i]["t"]) + delta
		if float(flyers[i]["t"]) >= FLY_TIME + float(flyers[i]["delay"]):
			flyers.remove_at(i)
	if tick_left > 0.0:
		tick_left = maxf(0.0, tick_left - tick_rate * delta)
	if game != null:
		var shown: int = shown_gold()
		if _last_gold >= 0 and shown > _last_gold and (game.state == Game.State.WAVE or game.state == Game.State.DRAFT):
			gold_gain += shown - _last_gold
			gold_gain_t = 1.2
			gold_pulse = 1.0
		_last_gold = shown
		_track_draft(delta)
		_hover_tick()
	# The combat bar and text can reuse their canvas commands between refreshes.
	if combat_throttled():
		_combat_redraw_t += delta
		if _combat_redraw_t < 1.0 / 30.0:
			return
		_combat_redraw_t = fmod(_combat_redraw_t, 1.0 / 30.0)
	else:
		_combat_redraw_t = 0.0
	queue_redraw()


# ------------------------------------------------------------ 0.15 polish hooks
## Gold shown in the purse: coins still in flight and the bonus still counting are not in it yet.
func shown_gold() -> int:
	var inflight: int = 0
	for f: Dictionary in flyers:
		inflight += int(f["value"])
	return maxi(0, game.gold - inflight - int(ceil(tick_left)))


## A picked-up coin flies from its world spot to the purse.
func coin_fly(at: Vector2, value: int) -> void:
	if value <= 0:
		return
	flyers.append({"from": game.w2h(at), "t": 0.0, "value": value, "delay": randf_range(0.0, 0.08)})


## The wave bonus counts into the purse over about a second.
func tick_gold(amount: int) -> void:
	tick_left += float(amount)
	tick_rate = maxf(tick_left / 0.9, 1.0)


func deny(key: String) -> void:
	deny_key = key
	deny_t = 0.35


func pip_flash(path: int) -> void:
	pip_path = path
	pip_t = 0.6


func card_flip(i: int) -> void:
	if i >= 0 and i < flip_t.size():
		flip_t[i] = 0.28


func set_flash(tag: String) -> void:
	set_flash_tag = tag
	set_flash_t = 1.6


## Horizontal shake for a refused price.
func _deny_off(key: String) -> float:
	return sin(deny_t * 70.0) * 2.5 * (deny_t / 0.35) if deny_t > 0.0 and deny_key == key else 0.0


## Draft opened: cards deal in one by one; a Rare or Mythic draft plays its reveal.
func _track_draft(delta: float) -> void:
	var open: bool = game.state == Game.State.DRAFT or game.state == Game.State.AUGMENT
	if open and not _draft_open:
		draft_t = 0.0
		if game.draft_rarity == "mythic":
			Sfx.play("reveal_mythic")
		elif game.draft_rarity == "rare":
			Sfx.play("reveal_rare")
	if open:
		var before: float = draft_t
		draft_t += delta
		for i in game.augment_options.size():
			var at: float = 0.12 + i * 0.12
			if before < at and draft_t >= at:
				Sfx.play("card_deal", 1.0 + 0.06 * i, 0.0)
	_draft_open = open


## Soft tick when the mouse moves onto a drawn button, crisp click when one is pressed.
func _hover_tick() -> void:
	var id: String = _button_under_mouse()
	if id != "" and id != _hover_id:
		Sfx.play("ui_hover", 1.0, 0.05)
	_hover_id = id


func _button_under_mouse() -> String:
	var mp: Vector2 = get_local_mouse_position()
	match game.state:
		Game.State.DRAFT, Game.State.AUGMENT:
			if not game.menu_stack.is_empty():
				return ""
			for i in game.augment_options.size():
				if draft_card_rect(i).has_point(mp):
					return "card%d" % i
				if reroll_rect(i).has_point(mp):
					return "reroll%d" % i
				if freeze_rect(i).has_point(mp):
					return "freeze%d" % i
		Game.State.BUILD:
			if not game.menu_stack.is_empty():
				return ""
			if contract_rect().has_point(mp):
				return "contract"
			var ft: Tower = game.focus_tower()
			if ft != null:
				for p in ft.levels.size():
					if upgrade_rect(p).has_point(mp):
						return "up%d" % p
				if sell_rect().has_point(mp):
					return "sell"
				if target_rect().has_point(mp):
					return "target"
			else:
				for i in Balance.TOWER_ORDER.size():
					if build_card_rect(i).has_point(mp):
						return "build%d" % i
			if speed_rect().has_point(mp):
				return "speed"
		Game.State.WAVE:
			if speed_rect().has_point(mp) and game.menu_stack.is_empty():
				return "speed"
		Game.State.VICTORY, Game.State.DEFEAT:
			if end_button_rect(0).has_point(mp):
				return "end0"
			if end_button_rect(1).has_point(mp):
				return "end1"
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if game != null and _button_under_mouse() != "":
			Sfx.play("ui_click", 1.0, 0.02)


## 0.15: press feedback: a drawn button under a held mouse button sits 1 px lower.
func _pressed(r: Rect2) -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and r.has_point(get_local_mouse_position())


func _press_off(r: Rect2) -> Vector2:
	return Vector2(0, 1) if _pressed(r) else Vector2.ZERO


# ------------------------------------------------------------ layout helpers
## Top of the build bar. Since 0.7 it is 24 px tall (like the wave bar) so the two
## planters at the bottom of the square (y 320) stay visible and clickable.
const BUILD_BAR_Y := 336.0


func build_card_rect(i: int) -> Rect2:
	return Rect2(4 + i * 68, BUILD_BAR_Y + 2, 66, 21)   # 0.28: eight tower cards (0.17: five, 87 wide)


func tower_name_rect() -> Rect2:
	return Rect2(4, BUILD_BAR_Y + 2, 112, 21)


func upgrade_rect(i: int) -> Rect2:
	if _focus_targets():
		return Rect2(120 + i * 157, BUILD_BAR_Y + 2, 153, 21)   # 0.37: room for the target mode button
	return Rect2(120 + i * 173, BUILD_BAR_Y + 2, 169, 21)   # 0.36: three paths (was two, 255 wide)


## 0.37: the target mode button right of the upgrade cards (only for towers that pick a target).
func target_rect() -> Rect2:
	if not _focus_targets():
		return Rect2()
	return Rect2(591, BUILD_BAR_Y + 2, 45, 21)


func _focus_targets() -> bool:
	if game == null:
		return false
	var ft: Tower = game.focus_tower()
	return ft != null and ft.target_mode != ""


func sell_rect() -> Rect2:
	return Rect2(62, BUILD_BAR_Y + 4, 52, 17)


func draft_card_rect(i: int) -> Rect2:
	var n: int = maxi(3, game.augment_options.size())
	var step: float = minf(192.0, 600.0 / n)
	var x0: float = 320.0 - (n * step - 16.0) / 2.0
	return Rect2(x0 + i * step, 104, step - 16.0, 156)


## The reroll button under draft card i (0.20: left half; Freeze is the right half).
func reroll_rect(i: int) -> Rect2:
	var r: Rect2 = draft_card_rect(i)
	var w: float = (r.size.x - 20.0) * 0.5
	return Rect2(r.position.x + 8, 266, w, 16)


func freeze_rect(i: int) -> Rect2:
	var rr: Rect2 = reroll_rect(i)
	return Rect2(rr.end.x + 4, rr.position.y, rr.size.x, rr.size.y)


func menu_item_rect(i: int, n: int) -> Rect2:
	match game.menu_screen():
		"title":
			# 0.35: pixel buttons under the logo. With a save, "Continue run" is taller (save info under the label)
			var y: float = 128.0 + i * 27
			var slot: int = 1 if Balance.STAND_ONLY else 0   # 0.41: the Last Stand-only build shows the stand save
			if SaveGame.exists(slot):
				if i == 0:
					return Rect2(232, 120, 176, 32)
				y = 130.0 + i * 27
			if stand_button_look() != "":
				# the decorated Last Stand button needs air for its crenels above and chains / banner below
				var si: int = 2 if SaveGame.exists(slot) else 1
				if Balance.STAND_ONLY:
					si = 1 if SaveGame.exists(slot) else 0
				# 0.42: in the Last Stand-only build the seal button sits right under Continue's save line: more air
				var extra: float = 6.0 if Balance.STAND_ONLY and SaveGame.exists(slot) else 0.0
				if i == si:
					y += 6.0 + extra
				elif i > si:
					y += 16.0 + extra
			return Rect2(232, y, 176, 23)
		"pause":
			return Rect2(36, 104 + i * 19, 236, 16)
		"settings":
			return Rect2(160, 74 + i * 17, 320, 15)
		"controls":
			# 0.35: two columns (the single list ran off the bottom of the screen: Reset keys / Back were hidden)
			var half: int = (n + 1) / 2
			return Rect2(40 + (i / half) * 284, 50 + (i % half) * 15.0, 276, 14)
		"character":
			# 0.32: eight runners, two rows of four compact cards (the detail panel sits below)
			return Rect2(12 + (i % 4) * 155, 46 + (i / 4) * 72, 149, 68)
		"maps":
			# 0.32: map cards, four per row (the selected map's details sit below)
			return Rect2(12 + (i % 4) * 155, 38 + (i / 4) * 117, 149, 113)
	return Rect2(220, 120 + i * 18, 200, 16)


func _panel(r: Rect2, edge: Color = EDGE, level: int = 0) -> void:
	if not _ornate():
		draw_rect(r, PANEL)
		draw_rect(r, edge, false, 1.0)
		return
	Ornate.frame(self, r, Color(edge, 0.0) if edge == EDGE else edge, level, anim)


## 0.14: the ornate look covers the whole in-game UI, not the title screen yet (jan).
func _ornate() -> bool:
	return true   # 0.25: the title screen is Gilded too (jan's pick #16)


func _draw() -> void:
	Prof.begin(&"draw hud")
	_draw_body()
	_draw_transition()
	Prof.end(&"draw hud")


## 0.44: which in-game screen is up ("title" = the menus, which keep their own flow).
func _screen_key() -> String:
	if game == null or game.state == Game.State.TITLE:
		return "title"
	if game.state == Game.State.VICTORY or game.state == Game.State.DEFEAT:
		return "end"
	if not game.menu_stack.is_empty():
		return "pause"
	if game.state == Game.State.DRAFT or game.state == Game.State.AUGMENT:
		return "draft"
	if game.stand_on() and game.stand.phase == "shop":
		return "shop"
	if game.stand_on() and game.stand.phase == "place":
		return "place"
	return "field"


func _update_transition(delta: float) -> void:
	var key: String = _screen_key()
	if key != _scr_key:
		_scr_prev = _scr_key
		_scr_key = key
		_scr_t = 0.0 if key != "title" and _scr_prev != "title" else 9.0
	_scr_t += delta
	var k: float = clampf(_scr_t / TRANS_TIME, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - k, 3.0)
	# panels slide up into place; going back to the field only fades (the bars must not jump)
	var slide: float = 0.0 if _scr_key == "field" or _scr_prev == "pause" or _scr_prev == "draft" else 10.0
	position = Vector2(0.0, (1.0 - e) * slide)
	if k < 1.0:
		queue_redraw()


func _draw_transition() -> void:
	if _scr_t >= TRANS_TIME or _scr_key == "title":
		return
	var k: float = clampf(_scr_t / TRANS_TIME, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - k, 3.0)
	# big screen changes come up from dark; a pause or draft panel only dims a little
	var depth: float = 0.35 if _scr_key == "pause" or _scr_key == "draft" or _scr_prev == "pause" or _scr_prev == "draft" else 0.85
	draw_rect(Rect2(-20, -30, 680, 420), Color(0.02, 0.015, 0.025, depth * (1.0 - e)))


func _draw_body() -> void:
	Hud.font_live = true   # 0.25: the title screen uses Jersey 20 too
	match game.state:
		Game.State.TITLE:
			if game.menu_screen() == "title":
				_draw_title()
				return
			UiKit.scene(self, Balance.ARENA, anim, 0.66)   # 0.35: the menu scene, darkened, behind the selects and settings
			UiKit.vignette(self, Balance.ARENA)
			if game.menu_screen() == "character":
				_draw_character_select()
				return
			if game.menu_screen() == "maps":
				_draw_map_select()
				return
			_draw_menu()
			return
		Game.State.VICTORY, Game.State.DEFEAT:
			_draw_top_bar()
			_draw_end()
			return
	if game.stand_on() and game.stand.phase == "shop":
		# 0.40 Last Stand: the full-screen Iron Vault shop covers everything
		game.stand.shop.draw_shop(self)
		_draw_banner()
		if not game.menu_stack.is_empty():
			_draw_pause_backdrop()
			_draw_menu()
		return
	if game.player.ko_t > 0.0 and game.state == Game.State.WAVE:
		# 0.15: knocked out: the world goes grey-blue (the runner lies where they fell, see Player)
		draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0.32, 0.34, 0.42, 0.28))
	_draw_low_core()
	_draw_warnings()
	if _soft_hud():
		_draw_soft_hud()   # 0.45 Soft Arcade: Last Stand's fight HUD (panels in the corners, no bars)
	elif game.stand_on() and game.stand.waves_mode() and game.stand.phase == "place":
		pass   # 0.45: the placement view draws its own top row (no band to hide the fight bar under any more)
	else:
		_draw_top_bar()
		if game.state == Game.State.WAVE:
			if game.stand_on():
				game.stand.draw_clock(self)   # 0.39 Last Stand: the chapter clock with the boss mark
			else:
				_draw_wave_progress()
		_draw_speed_button()
	_draw_boss_bar()
	if game.stand_on() and game.stand.phase == "place":
		game.stand.shop.draw_place(self)   # 0.40 Last Stand: the field with the bench
	elif game.state == Game.State.BUILD:
		if not game.stand_on():
			_draw_build_bar()
	elif not _soft_hud():
		_draw_wave_bar()
	_draw_banner()
	if game.player.ko_t > 0.0 and game.state == Game.State.WAVE:
		var kr: Rect2 = Rect2(220, 27, 200, 15)
		draw_rect(kr, Color(0.08, 0.04, 0.06, 0.85))
		draw_rect(kr, Color("ff5a5a"), false, 1.0)
		text(self, Vector2(320, 38), "KNOCKED OUT  -  back in %.1fs" % game.player.ko_t, 8, Color("ffb0a8"), HORIZONTAL_ALIGNMENT_CENTER)
	if game.player.hurt_flash > 0.0:
		var a: float = game.player.hurt_flash * 1.2
		draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(1, 0, 0, a * 0.25))
	if not combat_throttled():
		_draw_flyers(self)
	if Settings.debug_overlay:
		_draw_debug()
	if game.state == Game.State.DRAFT or game.state == Game.State.AUGMENT:
		_draw_augment_pick()
	if not game.menu_stack.is_empty():
		_draw_pause_backdrop()
		_draw_menu()


# ------------------------------------------------------------ top bar
## Game speed toggle in the top-right corner of the top bar (alpha 0.6).
func speed_rect() -> Rect2:
	if _soft_hud():
		return Rect2(256, 332, 25, 10)   # 0.45 Soft Arcade: inside the lens panel (166, 314, 124, 34)
	return Rect2(604, 4, 32, 14)


## 0.45 Soft Arcade (jan 2026-12-15, round 2 of https://claude.ai/artifact/9Raz6LBWrE8qfqMCrP51LF): Last Stand's fight HUD
## is ChatGPT's "lower-corner wings": keep bottom-left, lens / gold / speed beside it, the wave chip top centre and
## the tower cards bottom-right. Panels from art/ui/soft (StandShop.soft). The shop and placement views draw their own.
func _soft_hud() -> bool:
	return game != null and game.stand_on() and game.stand.waves_mode() and game.stand.phase != "shop" and game.stand.phase != "place" \
		and game.state != Game.State.VICTORY and game.state != Game.State.DEFEAT


func _draw_soft_hud() -> void:
	var st: Stand = game.stand
	var txt_c: Color = Color("ece2d6")
	var mute: Color = StandShop.MUTE
	var lens_c: Color = Color("aad6e4")
	# wave chip: WAVE n/10, the clock, the trophy row and a hairline of the wave's time
	var r: Rect2 = Rect2(248, 6, 144, 26)
	StandShop.soft(self, "wave", r)
	var endless: bool = game.wave_index >= st.chapters()
	var ws: String = ("ENDLESS %d" % (game.wave_index + 1 - st.chapters())) if endless else "WAVE %d/%d" % [mini(game.wave_index + 1, st.chapters()), st.chapters()]
	StandShop.ft(self, r.position + Vector2(10, 13), ws, 9, StandShop.SOFT_GOLD)
	var tt: float = game.wave_time if game.state == Game.State.WAVE else 0.0
	StandShop.ft(self, r.position + Vector2(r.size.x - 10, 13), "%d:%02d" % [int(tt) / 60, int(tt) % 60], 9, txt_c, HORIZONTAL_ALIGNMENT_RIGHT)
	st.draw_trophies_soft(self, r.position + Vector2(16, 19), game.wave_index if game.state == Game.State.WAVE else -1, 7.0)
	if game.state == Game.State.WAVE:
		var pr: Rect2 = Rect2(r.position.x + 90, r.position.y + 18, 44, 2)
		draw_rect(pr, Color(0, 0, 0, 0.45))
		draw_rect(Rect2(pr.position, Vector2(pr.size.x * clampf(game.wave_time / st.chapter_time(), 0.0, 1.0), pr.size.y)), Color(0.8, 0.42, 0.3, 0.75))
		if st.is_boss_wave():
			var bx: float = pr.position.x + pr.size.x * clampf(st.boss_at() / st.chapter_time(), 0.0, 1.0)
			draw_rect(Rect2(bx - 0.5, pr.position.y - 1, 1, 4), Color(1, 0.55, 0.4, 0.9) if st.chiefs_spawned else Color(0.93, 0.85, 0.78, 0.8))
		if game.wave_time > st.chapter_time() and not st.routed:
			StandShop.ft(self, Vector2(320, 42), "OVERTIME", 7, Color("ff7a6a", 0.6 + 0.4 * sin(anim * 6.0)), HORIZONTAL_ALIGNMENT_CENTER)
	# keep (no XP bar)
	r = Rect2(10, 312, 150, 36)
	StandShop.soft(self, "keep", r)
	StandShop.soft_icon(self, "keep_icon", r.position + Vector2(15, 11))
	StandShop.ft(self, r.position + Vector2(25, 15), "KEEP", 8, txt_c)
	StandShop.ft(self, r.position + Vector2(r.size.x - 10, 15), "%d / %d" % [ceili(game.core_hp), int(game.core_max())], 8, txt_c, HORIZONTAL_ALIGNMENT_RIGHT)
	var k: float = clampf(game.core_hp / game.core_max(), 0.0, 1.0)
	var br: Rect2 = Rect2(r.position.x + 9, r.position.y + 21, r.size.x - 18, 5)
	draw_rect(br, Color(0.04, 0.03, 0.04, 0.8))
	var kc: Color = Color(0.36, 0.69, 0.75) if k > 0.35 else Color("e0605a")
	if game.core_flash > 0.0:
		kc = Color.WHITE
	draw_rect(Rect2(br.position + Vector2(1, 1), Vector2((br.size.x - 2) * k, 3)), kc)
	if game.core_shield > 0.0:
		draw_rect(Rect2(br.position + Vector2(1, 1), Vector2((br.size.x - 2) * clampf(game.core_shield / game.core_max(), 0.0, 1.0), 1)), Color("c8e8ff"))
	# lens / gold / speed
	r = Rect2(166, 314, 124, 34)
	StandShop.soft(self, "lens", r)
	StandShop.ft(self, r.position + Vector2(9, 14), st.lens_chip(), 8, lens_c)
	purse_pos = r.position + Vector2(13, 23)
	_coin(purse_pos - Vector2(0, roundf(gold_pulse * 1.5)))
	var gs: String = str(shown_gold())
	StandShop.ft(self, r.position + Vector2(19, 27), gs, 9, GOLD.lerp(Color.WHITE, gold_pulse * 0.8))
	var gx: float = r.position.x + 22 + StandShop.fw(gs, 9)
	if gold_gain > 0:
		StandShop.ft(self, Vector2(gx, r.position.y + 27), "+%d" % gold_gain, 7, Color(0.62, 0.84, 0.54, clampf(gold_gain_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, false)
	var loose: int = game.coins.value_on_field()
	if loose > 0:
		StandShop.ft(self, Vector2(r.position.x + 62, r.position.y + 27), "%d loose" % loose, 7, Color(GOLD, 0.6), HORIZONTAL_ALIGNMENT_LEFT, false)
	_draw_soft_speed()
	# set badges (top left) and live card states (top right)
	_draw_soft_sets(Vector2(8, 6), 236.0)
	# tower cards bottom-right: icon, cooldown pie, seconds or GO (ready first, then the soonest)
	_draw_soft_towers()


func _draw_soft_speed() -> void:
	var r: Rect2 = speed_rect()
	r.position += _press_off(r)
	var fast: bool = game.game_speed > 1
	var hover: bool = r.has_point(get_local_mouse_position())
	draw_rect(r, Color(0.07, 0.055, 0.07, 0.43) if not fast else Color(GOLD, 0.18))
	draw_rect(r, Color(0.43, 0.38, 0.42, 0.55) if not (fast or hover) else Color(StandShop.SOFT_GOLD, 0.7), false, 1.0)
	for i in 2:
		var x0: float = r.position.x + 4 + i * 4
		var col: Color = StandShop.MUTE if not fast else StandShop.SOFT_GOLD
		if i == 1 and not fast:
			col = Color(col, 0.6)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, r.position.y + 2.5), Vector2(x0 + 4, r.position.y + 5), Vector2(x0, r.position.y + 7.5)]), col)
	StandShop.ft(self, r.position + Vector2(14, 8), "x%d" % game.game_speed, 7, StandShop.SOFT_GOLD if fast else StandShop.MUTE, HORIZONTAL_ALIGNMENT_LEFT, false)


func _draw_soft_sets(p: Vector2, max_w: float) -> void:
	var x: float = p.x
	var hover_badge: String = ""
	var hover_rect: Rect2 = Rect2()
	for tag: String in Balance.SETS.keys():
		if game.aug.tag_count(tag) <= 0:
			continue
		var bw: float = _set_badge_width(tag, true)
		if x + bw > p.x + max_w:
			break
		var brr: Rect2 = Rect2(x, p.y, bw, 12)
		_draw_set_badge(tag, brr, true)
		if brr.has_point(get_local_mouse_position()):
			hover_badge = tag
			hover_rect = brr
		x += bw + 3
	var cx: float = 632.0
	for chip: Array in game.aug.status_chips():
		var s: String = chip[0]
		var w: float = StandShop.fw(s, 7) + 6.0
		if cx - w < 400.0:
			break
		cx -= w
		draw_rect(Rect2(cx, p.y, w, 12), Color(0.12, 0.1, 0.16, 0.6))
		StandShop.ft(self, Vector2(cx + 3, p.y + 9), s, 7, chip[1], HORIZONTAL_ALIGNMENT_LEFT, false)
		cx -= 3.0
	if hover_badge != "":
		var sd2: Dictionary = Balance.SETS[hover_badge]
		var parts2: Array[String] = []
		for td2: Dictionary in sd2["tiers"]:
			parts2.append("%d: %s" % [int(td2["count"]), String(td2["desc"])])
		_tooltip_below(hover_rect, "%s (%d owned).  %s" % [sd2["name"], game.aug.tag_count(hover_badge), "   ".join(parts2)])


func _draw_soft_towers() -> void:
	var order: Array[Tower] = []
	order.assign(game.towers)
	order.sort_custom(func(a: Tower, b: Tower) -> bool:
		var ar: bool = a.is_ready() and a.jam_t <= 0.0
		var br2: bool = b.is_ready() and b.jam_t <= 0.0
		if ar != br2:
			return ar
		return a.cooldown + a.jam_t < b.cooldown + b.jam_t)
	var nxt: Tower = game.next_ready_tower()
	var rows: int = maxi(1, ceili(order.size() / 3.0))
	var top: float = 325.0 - (rows - 1) * 25.0
	for i in order.size():
		var t: Tower = order[i]
		var r: Rect2 = Rect2(474 + (i % 3) * 52, top + (i / 3) * 25, 50, 23)
		var ready: bool = t.is_ready() and t.jam_t <= 0.0
		StandShop.soft(self, "tcard", r)
		var c: Color = t.color().lerp(Color(0.75, 0.72, 0.7), 0.3)
		Art.draw_sprite(self, t.kind, r.position + Vector2(11, 12), false, false, Color.WHITE if ready else Color(0.65, 0.65, 0.7), 0.4)
		var pc: Vector2 = r.position + Vector2(27, 11.5)
		if t.jam_t > 0.0:
			draw_circle(pc, 4.0, Color(0.6, 0.3, 0.1, 0.7))
			StandShop.ft(self, r.position + Vector2(34, 15), "J", 7, Color("ff9a5a"), HORIZONTAL_ALIGNMENT_LEFT, false)
		elif ready:
			draw_circle(pc, 4.0, Color(c, 0.85))
			StandShop.ft(self, r.position + Vector2(34, 15), "GO", 7, Color("ece2d6"), HORIZONTAL_ALIGNMENT_LEFT, false)
		else:
			var k: float = 1.0 - t.cooldown / maxf(0.01, t.cooldown_total)
			draw_circle(pc, 4.0, Color(0.08, 0.07, 0.08, 0.65))
			if k > 0.02:
				var pts: PackedVector2Array = PackedVector2Array([pc])
				for j in 17:
					pts.append(pc + Vector2.from_angle(-PI / 2.0 + TAU * k * j / 16.0) * 4.0)
				draw_colored_polygon(pts, Color(c, 0.65))
			draw_arc(pc, 4.0, 0.0, TAU, 16, Color(c, 0.55), 1.0)
			StandShop.ft(self, r.position + Vector2(35, 15), "%.0f" % ceilf(t.cooldown), 7, StandShop.MUTE, HORIZONTAL_ALIGNMENT_LEFT, false)
		if t == nxt and ready:
			draw_rect(r.grow(-1), Color(1, 1, 1, 0.25 + 0.2 * sin(anim * 6.0)), false, 1.0)
	StandShop.ft(self, Vector2(630, top - 6), "foes %d" % game.enemies.size(), 8, StandShop.MUTE, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_speed_button() -> void:
	var r: Rect2 = speed_rect()
	r.position += _press_off(r)
	var fast: bool = game.game_speed > 1
	var hover: bool = r.has_point(get_local_mouse_position())
	draw_rect(r, Color(GOLD, 0.3) if fast else Color(0, 0, 0, 0.6))
	draw_rect(r, GOLD if fast else (TXT if hover else DIM), false, 1.0)
	# two play triangles, the second one lit at x2
	for k in 2:
		var x0: float = r.position.x + 4 + k * 6
		var col: Color = (GOLD if fast else TXT) if (k == 0 or fast) else Color(DIM, 0.6)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, r.position.y + 3), Vector2(x0 + 5, r.position.y + 7), Vector2(x0, r.position.y + 11)]), col)
	text(self, Vector2(r.position.x + 18, r.position.y + 11), "x%d" % game.game_speed, 7, GOLD if fast else TXT)


func _draw_top_bar() -> void:
	if _ornate():
		Ornate.bar(self, Rect2(0, 0, 640, 23), true)
	else:
		draw_rect(Rect2(0, 0, 640, 22), BG)
		draw_line(Vector2(0, 22), Vector2(640, 22), EDGE)
	if game.stand_on():
		text(self, Vector2(5, 15), game.stand.top_label(), 9, Color("f0d8cc"))
	elif game.endless:
		# 0.19: Endless has no last wave; the count keeps going past the Normal cap
		text(self, Vector2(5, 15), "ENDLESS %d" % (game.wave_index + 1), 9, ENDLESS_COL)
	else:
		var w: int = mini(game.wave_index + 1, game.normal_waves())
		text(self, Vector2(5, 15), "WAVE %d/%d" % [w, game.normal_waves()], 9, TXT)
	# core hp (+ shield)
	text(self, Vector2(74, 15), "KEEP" if game.stand_on() else "CORE", 7, DIM)
	var k: float = clampf(game.core_hp / game.core_max(), 0.0, 1.0)
	draw_rect(Rect2(98, 7, 80, 9), Color(0, 0, 0, 0.8))
	if _ornate():
		draw_rect(Rect2(97, 6, 82, 11), Ornate.pal()["metal"], false, 1.0)
	var cc: Color = ACCENT if k > 0.35 else Color("ff5a5a")
	if game.core_flash > 0.0:
		cc = Color.WHITE
	draw_rect(Rect2(99, 8, 78 * k, 7), cc)
	if game.core_shield > 0.0:
		var sk: float = clampf(game.core_shield / Balance.CORE_HP, 0.0, 1.0)
		draw_rect(Rect2(99, 14, 78 * sk, 2), Color("c8e8ff"))
	text(self, Vector2(138, 15), str(ceili(game.core_hp)), 7, Color.BLACK if k > 0.5 else TXT, HORIZONTAL_ALIGNMENT_CENTER)
	# hearts
	var hx: float = 186.0
	if game.stand_on():
		# 0.39 Last Stand: the runner can't be hit and has no dash; the lens stats sit here instead
		var lc: String = game.stand.lens_chip()
		draw_rect(Rect2(hx - 2, 5, text_width(lc, 7) + 6, 12), Color(game.stand.color(), 0.25))
		text(self, Vector2(hx + 1, 14), lc, 7, game.stand.color().lightened(0.45))
		hx += text_width(lc, 7) + 10.0
	for i in (0 if game.stand_on() else game.player.max_hp):
		Art.draw_sprite(self, "heart" if i < game.player.hp else "heart_empty", Vector2(hx + i * 8, 11))
	hx += game.player.max_hp * 8 + 4
	# dash (0.13: or the runner's own action: lantern, bash)
	if not game.stand_on():
		var dk: float = 1.0 - game.player.dash_cd / maxf(0.01, game.player.dash_cooldown())
		if game.kit.action() == "lantern":
			dk = game.kit.lantern_charge()
		elif game.kit.action() == "throw":
			dk = game.kit.toss_charge()
		var al: String = game.kit.action_label()
		text(self, Vector2(hx, 15), al, 7, TXT if dk >= 1.0 else DIM)
		var aw: float = text_width(al, 7) + 3.0
		draw_rect(Rect2(hx + aw, 9, 18, 5), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(hx + aw, 9, 18 * clampf(dk, 0.0, 1.0), 5), ACCENT if dk >= 1.0 else DIM)
		hx += aw + 23
	# gold (pulses and shows "+N" while coins come in)
	purse_pos = Vector2(hx + 4, 11)
	_coin(Vector2(hx + 4, 11 - roundf(gold_pulse * 1.5)))
	var gs0: String = str(shown_gold())
	text(self, Vector2(hx + 10, 15), gs0, 9, GOLD.lerp(Color.WHITE, gold_pulse * 0.8))
	hx += 14 + text_width(gs0, 9) + 6
	if gold_gain > 0:
		var gs: String = "+%d" % gold_gain
		text(self, Vector2(hx - 2, 15), gs, 7, Color(GOLD, clampf(gold_gain_t * 2.0, 0.0, 1.0)))
		hx += text_width(gs, 7) + 4
	# synergy sets, then live augment states
	var x: float = hx
	# 0.15: set badges show the set's name and pips up to its top tier (hover: what each tier gives).
	# With many sets the names shrink back to three letters so everything still fits.
	var owned_sets: Array[String] = []
	for tag: String in Balance.SETS.keys():
		if game.aug.tag_count(tag) > 0:
			owned_sets.append(tag)
	var long_w: float = 0.0
	for tag: String in owned_sets:
		long_w += _set_badge_width(tag, false) + 3.0
	var short: bool = x + long_w > speed_rect().position.x - 60.0
	var hover_badge: String = ""
	var hover_rect: Rect2 = Rect2()
	for tag: String in owned_sets:
		var bw: float = _set_badge_width(tag, short)
		if x + bw > speed_rect().position.x - 3:
			break
		var br: Rect2 = Rect2(x, 5, bw, 12)
		_draw_set_badge(tag, br, short)
		if br.has_point(get_local_mouse_position()):
			hover_badge = tag
			hover_rect = br
		x += bw + 3
	x += 3
	for chip: Array in ([] if game.stand_on() else game.kit.chips()) + game.aug.status_chips():
		var s: String = chip[0]
		var tw2: float = text_width(s, 7)
		if x + tw2 + 6 > speed_rect().position.x - 3:
			break
		draw_rect(Rect2(x, 5, tw2 + 6, 12), Color(0.2, 0.16, 0.3, 0.8))
		text(self, Vector2(x + 3, 14), s, 7, chip[1])
		x += tw2 + 9
	if hover_badge != "":
		var sd2: Dictionary = Balance.SETS[hover_badge]
		var parts2: Array[String] = []
		for td2: Dictionary in sd2["tiers"]:
			parts2.append("%d: %s" % [int(td2["count"]), String(td2["desc"])])
		_tooltip_below(hover_rect, "%s (%d owned).  %s" % [sd2["name"], game.aug.tag_count(hover_badge), "   ".join(parts2)])


func _set_badge_width(tag: String, short: bool) -> float:
	var sd: Dictionary = Balance.SETS[tag]
	var nm: String = String(sd["name"]).substr(0, 3).to_upper() if short else String(sd["name"])
	return text_width(nm, 7) + 6.0 + _set_top(tag) * 4.0 + 3.0


func _set_top(tag: String) -> int:
	var top: int = 1
	for td: Dictionary in Balance.SETS[tag]["tiers"]:
		top = maxi(top, int(td["count"]))
	return top


## One set badge: name, then one pip per augment up to the top tier; tier steps are taller.
func _draw_set_badge(tag: String, r: Rect2, short: bool) -> void:
	var sd: Dictionary = Balance.SETS[tag]
	var col: Color = sd["color"]
	var n: int = game.aug.tag_count(tag)
	var tier: int = game.aug.set_tier(tag)
	var flash: float = set_flash_t if set_flash_tag == tag else 0.0
	if _ornate():
		Ornate.button(self, r, col, flash > 0.0, tier > 0)
	else:
		draw_rect(r, Color(col, 0.28 if tier > 0 else 0.1))
	if flash > 0.0:
		draw_rect(r.grow(1.0 + flash * 2.0), Color(col, flash * 0.5), false, 1.0)
	var nm: String = String(sd["name"]).substr(0, 3).to_upper() if short else String(sd["name"])
	text(self, Vector2(r.position.x + 3, 14), nm, 7, col if tier > 0 else DIM.lerp(col, 0.35))
	var px: float = r.position.x + 5.0 + text_width(nm, 7)
	var steps: Array[int] = []
	for td: Dictionary in sd["tiers"]:
		steps.append(int(td["count"]))
	for i in _set_top(tag):
		var step: bool = steps.has(i + 1)
		var pr: Rect2 = Rect2(px + i * 4.0, 8.0 if step else 9.0, 3.0, 6.0 if step else 4.0)
		draw_rect(pr, Color(0, 0, 0, 0.6))
		if i < n:
			draw_rect(pr.grow(-0.5), col.lightened(0.2) if step else col)


## A small text box hanging below `anchor` (top bar hovers).
func _tooltip_below(anchor: Rect2, s: String) -> void:
	var w: float = minf(320.0, text_width(s, 7) + 16.0)
	var lines: int = _count_lines(s, w - 10.0, 7)
	var h: float = 6.0 + lines * 10.0
	var x: float = clampf(anchor.position.x, 4.0, 636.0 - w)
	var r: Rect2 = Rect2(x, anchor.end.y + 6.0, w, h)
	if _ornate():
		Ornate.frame(self, r, Color(0, 0, 0, 0), 0, anim)
	else:
		draw_rect(r, Color(0.08, 0.06, 0.08, 0.94))
		draw_rect(r, EDGE, false, 1.0)
	_wrapped(r.position + Vector2(5, 10), s, w - 10.0, 7, TXT, 99, 10)


## Coins on their way to the purse: an arc from where they were picked up.
func _draw_flyers(ci: CanvasItem) -> void:
	for f: Dictionary in flyers:
		var k: float = (float(f["t"]) - float(f["delay"])) / FLY_TIME
		if k < 0.0:
			continue
		var a: Vector2 = f["from"]
		var b: Vector2 = purse_pos
		var c: Vector2 = (a + b) * 0.5 + Vector2(0, -50)
		var e: float = k * k * (3.0 - 2.0 * k)
		var p: Vector2 = a.lerp(c, e).lerp(c.lerp(b, e), e)
		_coin(p.round(), ci)


## Low core: the screen edge pulses red in time with the heartbeat.
func _draw_low_core() -> void:
	if game.state != Game.State.WAVE or game.core_hp <= 0.0:
		return
	var share: float = game.core_hp / game.core_max()
	if share >= LOW_CORE:
		return
	var beat: float = clampf((game.heartbeat_t - 0.75) / 0.4, 0.0, 1.0)
	var base: float = 0.10 + 0.25 * (1.0 - share / LOW_CORE)
	var a: float = base * (0.55 + 0.45 * beat)
	var W: float = 640.0   # HUD space (the world may be zoomed out, 0.44)
	var H: float = 360.0
	for i in 7:
		var t: float = 3.0
		var o: float = i * t
		var ca: Color = Color(0.9, 0.08, 0.1, a * (1.0 - i / 7.0))
		draw_rect(Rect2(o, o, W - o * 2.0, t), ca)
		draw_rect(Rect2(o, H - o - t, W - o * 2.0, t), ca)
		draw_rect(Rect2(o, o + t, t, H - o * 2.0 - t * 2.0), ca)
		draw_rect(Rect2(W - o - t, o + t, t, H - o * 2.0 - t * 2.0), ca)


## Flyers and elites coming in: a blinking arrow and icon where they enter.
func _draw_warnings() -> void:
	if game.state != Game.State.WAVE:
		return
	var box: Rect2 = Rect2(14, 34, 612, 290)
	for w: Dictionary in game.warnings:
		var t: float = float(w["t"])
		var a: float = 1.0 if t < 1.6 else 1.0 - (t - 1.6) / 0.6
		if fmod(t * 4.0, 1.0) > 0.7 and t < 1.2:
			a *= 0.35
		var src: Vector2 = game.w2h(w["pos"])
		var p: Vector2 = src.clamp(box.position, box.end)
		var inward: Vector2 = (game.w2h(Balance.CORE_POS) - p).normalized() if p.distance_to(src) < 1.0 else (p - src).normalized()
		var col: Color = GOLD if bool(w["elite"]) else Color("c8b8ff")
		var tip: Vector2 = p + inward * 9.0
		var side: Vector2 = inward.orthogonal() * 6.0
		draw_colored_polygon(PackedVector2Array([tip, p - side, p + side]), Color(col, a * 0.9))
		draw_polyline(PackedVector2Array([tip, p - side, p + side, tip]), Color(0, 0, 0, a * 0.7), 1.0)
		var icon_at: Vector2 = p + inward * 22.0
		draw_circle(icon_at, 9.0, Color(0.06, 0.04, 0.06, a * 0.75))
		draw_arc(icon_at, 9.0, 0.0, TAU, 20, Color(col, a), 1.0)
		Art.draw_sprite(self, String(w["kind"]), icon_at, false, false, Color(1, 1, 1, a), 0.55 if w["kind"] == "breaker" else 0.7)
		var lbl: String = ("ELITE " if bool(w["elite"]) else "") + ("FLYER" if bool(w["fly"]) else "")
		lbl = lbl.strip_edges()
		var lp: Vector2 = icon_at + Vector2(0, 19)
		Fx.outlined(self, lp, lbl, 7, col, a)


func _coin(c: Vector2, ci: CanvasItem = null) -> void:
	if ci == null:
		ci = self
	if Art.hd2.has("coin_0"):
		Art.draw_at_foot(ci, "coin_0@0", c + Vector2(0, 3))   # 0.38: the painted nugget (jan picked Nuggets and bars)
		return
	ci.draw_circle(c, 4.0, Color("1a1424"))
	ci.draw_circle(c, 3.0, Color("e0a420"))
	ci.draw_circle(c + Vector2(-0.5, -0.5), 2.0, GOLD)
	ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(1, 2)), Color("fff4c0"))


func _draw_boss_bar() -> void:
	var b: Enemy = game.boss
	if b == null or b.dead or game.state != Game.State.WAVE:
		return
	var r: Rect2 = Rect2(170, 38 if _soft_hud() else 25, 300, 9)   # 0.45: under the Soft Arcade wave chip
	draw_rect(r.grow(1), Color(0, 0, 0, 0.85))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(b.hp / b.max_hp, 0.0, 1.0), r.size.y)), Color("c8502a"))
	for m: Variant in b.def["switch_at"]:
		draw_line(r.position + Vector2(r.size.x * float(m), 0), r.position + Vector2(r.size.x * float(m), r.size.y), Color(0, 0, 0, 0.8), 1.0)
	text(self, r.position + Vector2(0, 8), String(b.def["name"]).to_upper() + (("  -  SWITCHING LANES" if Balance.LANES.size() > 1 else "  -  LEAPING") if b.switch_t > 0.0 else ""), 7, Color("fff0d8"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


# ------------------------------------------------------------ build phase
func _draw_build_bar() -> void:
	var by: float = BUILD_BAR_Y
	if _ornate():
		Ornate.bar(self, Rect2(0, by, 640, 360 - by), false)
	else:
		draw_rect(Rect2(0, by, 640, 360 - by), BG)
		draw_line(Vector2(0, by), Vector2(640, by), EDGE)
	var ft: Tower = game.focus_tower()
	if ft != null:
		_draw_tower_panel(ft)
	else:
		var hovered: int = -1
		for i in Balance.TOWER_ORDER.size():
			var kind: String = Balance.TOWER_ORDER[i]
			var d: Dictionary = Balance.TOWERS[kind]
			var r: Rect2 = build_card_rect(i)
			r.position += _press_off(r)
			var sel: bool = game.selected_kind == kind
			var cost: int = game.tower_cost(kind)
			var full: bool = game.kind_full(kind) or game.stand.card_locked(kind)   # 0.20: 5 of this type already stand (0.39: or this shop doesn't sell it)
			var afford: bool = cost <= game.gold
			if r.has_point(get_global_mouse_position()):
				hovered = i
			_panel(r, d["color"] if sel else EDGE)
			if sel:
				draw_rect(r.grow(-1), Color(d["color"], 0.12))
			Art.draw_sprite(self, kind, r.position + Vector2(9, 12), false, false, Color.WHITE if afford and not full else Color(0.6, 0.6, 0.6), 0.6)
			text(self, r.position + Vector2(19, 9), "%d %s" % [i + 1, d.get("card_name", d["name"])], 7, d["color"])
			# 0.28: eight cards, so the price sits on the second line (the tooltip has the short text)
			var dx: float = _deny_off("card:" + kind)
			_coin(r.position + Vector2(22 + dx, 15))
			text(self, r.position + Vector2(28 + dx, 18), str(cost), 7, (GOLD if afford else Color("ff7a6a")).lerp(Color("ff3030"), clampf(absf(dx), 0.0, 1.0)))
			# 0.20: how many of this type stand, out of the cap; a full type greys out and says so
			var cnt: String = "%d/%d" % [game.kind_count(kind), game.kind_cap(kind)]
			if game.stand.card_locked(kind):
				draw_rect(r.grow(-1), Color(0, 0, 0, 0.55))
				text(self, r.position + Vector2(r.size.x - 3, 18), "-", 7, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
			elif full:
				draw_rect(r.grow(-1), Color(0, 0, 0, 0.4))
				text(self, r.position + Vector2(r.size.x - 3, 18), "FULL", 7, Color("ff7a6a"), HORIZONTAL_ALIGNMENT_RIGHT)
			else:
				# a small count badge on the icon, like a stack count
				var bw: float = text_width(cnt, 7) + 3.0
				draw_rect(Rect2(r.position + Vector2(2, 13), Vector2(bw, 7)), Color(0, 0, 0, 0.6))
				text(self, r.position + Vector2(3.5, 19), cnt, 7, TXT if game.kind_count(kind) > 0 else DIM)
		if hovered >= 0:
			var hk: String = Balance.TOWER_ORDER[hovered]
			var cap_note: String = ("  All %d built: sell one to build another." % game.kind_cap(hk)) if game.kind_full(hk) else ""
			_tooltip(build_card_rect(hovered), "%s (%dg, %d/%d built). %s%s  Click ground: buy, tower: select/drag, %s: sell." % [Balance.TOWERS[hk]["name"], game.tower_cost(hk), game.kind_count(hk), game.kind_cap(hk), _tower_blurb(hk), cap_note, Settings.key_hint("sell")])
		var info: Rect2 = Rect2(550, by + 2, 86, 21)
		_panel(info)
		var tax: int = roundi(game.tower_tax(game.selected_kind) * 100.0)
		text(self, info.position + Vector2(5, 9), "Towers %d" % game.towers.size(), 7, TXT)
		text(self, info.position + Vector2(5, 18), "next +%d%% price" % tax, 7, DIM)
	_draw_wave_preview()
	# 0.16: the label over the placement preview (or over the tower under the mouse)
	if game.hover_on and game.state == Game.State.BUILD and focus_free():
		var ht: Tower = game.hover_tower if game.drag_tower == null else null
		var p: Vector2 = game.w2h(ht.position if ht != null else game.hover_pos)
		var tags: Array[String] = []
		var col: Color = Color.WHITE
		if ht == null and game.hover_block != "":
			tags.append("can't build: " + game.hover_block)
			col = Color("ff9a8a")
		else:
			if Game.is_near_core(p):
				tags.append("Close Quarters" if game.has_upgrade("close_quarters") else "near core")
			if Game.is_lane_side(p):
				tags.append("Lane Watch" if game.has_upgrade("lane_watch") else "lane side")
			# 0.17: badges for the position augments the player owns
			var hk2: String = ht.kind if ht != null else (game.drag_tower.kind if game.drag_tower != null else game.selected_kind)
			var ignore: Tower = ht if ht != null else game.drag_tower
			if game.has_upgrade("far_flung"):
				tags.append("Far Flung +%d%%" % int(game.far_flung_bonus(p) * 100.0))
			if game.has_upgrade("hermit"):
				tags.append("Hermit" if game.hermit_free(p, ignore) else "no Hermit")
			if game.has_upgrade("twin_towers") and game.twin_partner_at(hk2, p, ignore) != null:
				tags.append("Twin Towers")
			if ht == null and game.drag_tower == null:
				tags.append("%s %dg" % [Balance.TOWERS[game.selected_kind].get("card_name", Balance.TOWERS[game.selected_kind]["name"]), game.tower_cost(game.selected_kind)])
		var label: String = ", ".join(tags)
		if label == "":
			return
		# keep the label on screen: above the preview, below it near the top bar, clamped at the sides
		var ly: float = p.y - 30.0 if p.y > 62.0 else p.y + 26.0
		var lw: float = text_width(label, 8)
		var lx: float = clampf(p.x, 4.0 + lw / 2.0, 636.0 - lw / 2.0)
		draw_rect(Rect2(lx - lw / 2.0 - 3.0, ly - 8.0, lw + 6.0, 11.0), Color(0, 0, 0, 0.55))
		text(self, Vector2(lx, ly), label, 8, col, HORIZONTAL_ALIGNMENT_CENTER)


## 0.16: the hover label shows unless a tower panel is open for a different tower (mouse idle).
func focus_free() -> bool:
	return game.hover_by_mouse or game.focus_tower() == null


## One-line explanation of a tower type for the build-card tooltip.
func _tower_blurb(kind: String) -> String:
	match kind:
		"ballista": return "Shoots the lane foe furthest along. Special: a piercing volley."
		"bell": return "Pulses slow foes nearby. Special: marks foes, so the next special hit on them deals much more."
		"mortar": return "Shells ground groups (not flyers). Special: bombards the biggest groups."
		"coil": return "Shocks the nearest foe. Special: chain lightning that starts at you."
		"cds": return "Throws cage traps onto the lane (3 hits each); run over a spent one to re-arm it. Special: Tripwire roots and hurts foes crossing the lane."
		"prism": return "Holds a beam on the foe furthest along; it charges to x3 damage the longer it stays on one foe. Hits flyers. Special: Refraction, a piercing beam down the busiest line."
		"spore": return "Seeds spore clouds under ground foes (up to 4) that hurt anything walking through. Special: Full Bloom bursts every cloud; older clouds hit harder."
		"winch": return "Tethers the nearest flyer (ground foes if none) and slows it. Special: Reel In pulls tethered flyers down for 3s: the Mortar can hit them and they take +40% damage."
	return String(Balance.TOWERS[kind].get("short", ""))


## Small text box just above the bottom bar, over `anchor`.
func _tooltip(anchor: Rect2, s: String) -> void:
	var w: float = minf(300.0, text_width(s, 7) + 16.0)
	var lines: int = _count_lines(s, w - 10.0, 7)
	var h: float = 6.0 + lines * 10.0
	var x: float = clampf(anchor.position.x, 4.0, 636.0 - w)
	var r: Rect2 = Rect2(x, anchor.position.y - h - 4.0, w, h)
	if _ornate():
		Ornate.frame(self, r, Color(0, 0, 0, 0), 0, anim)
	else:
		draw_rect(r, Color(0.08, 0.06, 0.08, 0.94))
		draw_rect(r, EDGE, false, 1.0)
	_wrapped(r.position + Vector2(5, 10), s, w - 10.0, 7, TXT, 99, 10)


func _count_lines(s: String, width: float, size: int) -> int:
	var font: Font = ui_font()
	var fsz: int = fs(size)
	var n: int = 1
	var line: String = ""
	for wd: String in s.split(" "):
		var trial: String = wd if line == "" else line + " " + wd
		if line != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > width:
			n += 1
			line = wd
		else:
			line = trial
	return n


func _preview_threat_height(threat: String) -> float:
	return 36.0 if threat == "" else 36.0 + 10.0 * mini(3, _count_lines(threat, 176, 6))


func contract_rect() -> Rect2:
	if game.state != Game.State.BUILD or game.contract_offer_id() == "":
		return Rect2()
	var bottom: float = _preview_threat_height(String(game.wave_def().get("threat", "")))
	for group: Dictionary in game.wave_groups():
		if bool(group.get("elite", false)):
			bottom += 12.0
			if game.counter_tower != "":
				bottom += 12.0
			break
	return Rect2(454, 27 + bottom + 22.0, 174, 14)


## Top-right card: how to start the next wave and which foes it brings (flyers, elites, boss).
func _draw_wave_preview() -> void:
	var w: Dictionary = game.wave_def()
	# 0.19: a third line names the wave's threat (advance warning to plan the route)
	var threat: String = String(w.get("threat", ""))
	var groups: Array = game.wave_groups()
	var crowns: Array[String] = game.wave_crowns(groups)
	var crown_y: float = _preview_threat_height(threat)
	var counter_y: float = crown_y + (12.0 if not crowns.is_empty() else 0.0)
	var show_counter: bool = not crowns.is_empty() and game.counter_tower != ""
	var details_end: float = counter_y + (12.0 if show_counter else 0.0)
	var offer: Dictionary = game.contract_offer()
	var r: Rect2 = Rect2(446, 27, 190, details_end + (41.0 if not offer.is_empty() else 0.0))
	if _ornate():
		Ornate.frame(self, r, Color(0, 0, 0, 0), 1, anim, [], 0.88)
	else:
		draw_rect(r, Color(BG, 0.85))
		draw_rect(r, EDGE, false, 1.0)
	var blink: float = 0.6 + 0.4 * sin(anim * 4.0)
	var start_col: Color = Color(ACCENT, blink) if not game.towers.is_empty() else DIM
	var label: String = ("start Endless %d  %s" if game.in_endless_wave() else "start wave %d  %s") % [game.wave_index + 1, w["name"]]
	text(self, r.position + Vector2(9, 11), "%s: %s" % [Settings.key_hint("start"), label], 7, start_col)
	if threat != "":
		_wrapped(r.position + Vector2(8, 44), threat, 176, 6, Color("ffc890"), 3, 10.0)
	var kinds: Array[String] = []
	var total: int = 0
	for g: Dictionary in groups:
		if not kinds.has(String(g["type"])):
			kinds.append(String(g["type"]))
		total += game.group_spawn_count(g)
	var ts: String = "%d foes" % total
	text(self, Vector2(r.end.x - 5 - text_width(ts, 7), r.position.y + 28), ts, 7, DIM)
	var x: float = r.position.x + 6.0
	for kd: String in kinds:
		Art.draw_sprite(self, kd, Vector2(x + 7, r.position.y + 24), false, false, Color.WHITE, 0.5 if kd == "breaker" or kd == "heavy" else 0.75)
		x += 17.0
	var crown_x: float = r.position.x + 8.0
	for id: String in Balance.CROWNS:
		var count: int = crowns.count(id)
		if count > 0:
			var crown: Dictionary = Balance.CROWNS[id]
			var label_c: String = "%s x%d" % [crown["name"], count]
			text(self, Vector2(crown_x, r.position.y + crown_y + 7.0), label_c, 7, Color(String(crown["color"])))
			crown_x += text_width(label_c, 7) + 7.0

	if show_counter:
		var tower_label: String = Game.damage_row_name("tower:" + game.counter_tower)
		var cut: int = roundi((1.0 - float(Balance.COUNTER_CROWN["damage_mult"])) * 100.0)
		text(self, r.position + Vector2(8, counter_y + 7.0), "Counter-crown: %s -%d%%" % [tower_label, cut], 7, GOLD)

	if not offer.is_empty():
		var top: Vector2 = r.position + Vector2(8, details_end)
		text(self, top + Vector2(0, 7), String(offer["label"]), 7, TXT)
		var reward: String = "Next draft +%d rarity or %d Mythic cards" % [Balance.CONTRACTS["reward_rarity_steps"], Balance.CONTRACTS["mythic_choices"]]
		text(self, top + Vector2(0, 17), reward, 6, GOLD)
		var button: Rect2 = Rect2(top + Vector2(0, 22), Vector2(174, 14))
		var accepted: bool = game.accepted_contract != ""
		var hot: bool = button.has_point(get_local_mouse_position())
		button.position += _press_off(button)
		Ornate.button(self, button, ACCENT if accepted else GOLD, hot or accepted)
		var action: String = "Contract accepted (undo)" if accepted else "Accept contract"
		text(self, button.position + Vector2(0, 10), "%s: %s" % [Settings.key_hint("contract"), action], 7, TXT, HORIZONTAL_ALIGNMENT_CENTER, button.size.x)


func _draw_tower_panel(t: Tower) -> void:
	var nr: Rect2 = tower_name_rect()
	_panel(nr, t.color())
	text(self, nr.position + Vector2(4, 9), String(t.def.get("card_name", t.def["name"])), 7, t.color())
	text(self, nr.position + Vector2(4, 18), "%d-%d-%d %dg" % [t.lvl(0), t.lvl(1), t.lvl(2), t.invested], 7, DIM)
	var sr: Rect2 = sell_rect()
	sr.position += _press_off(sr)
	var hov: bool = sr.has_point(get_global_mouse_position())
	var armed: bool = game.sell_armed == t and game.sell_armed_t > 0.0
	if _ornate():
		Ornate.button(self, sr, Color("ff9a5a") if armed else GOLD, hov, armed)
	else:
		draw_rect(sr, Color(0.6, 0.2, 0.12, 0.95) if armed else Color(0.35, 0.25, 0.12, 0.9 if hov else 0.6))
		if armed:
			draw_rect(sr, Color("ff9a5a"), false, 1.0)
	text(self, sr.position + Vector2(0, 7), ("again?" if armed else "%s sell" % Settings.key_hint("sell")), 7, Color.WHITE if armed else GOLD, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	text(self, sr.position + Vector2(0, 15), "+%dg" % game.sell_value(t), 7, GOLD, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	if t.target_mode != "":
		_draw_target_button(t)
	for p in t.levels.size():
		var r: Rect2 = upgrade_rect(p)
		r.position += _press_off(r)
		var pc: Color = Balance.path_color(t.kind, p)
		var next: int = t.lvl(p) + 1
		var block: String = game.upgrade_block_reason(t, p)
		var hover: bool = r.has_point(get_global_mouse_position())
		_panel(r, pc if hover and block == "" else EDGE)
		# tier pips
		for i in 3:
			var pr: Rect2 = Rect2(r.position + Vector2(r.size.x - 26 + i * 8, 3), Vector2(6, 4))
			draw_rect(pr, pc if i < t.lvl(p) else Color(0, 0, 0, 0.6))
			if pip_t > 0.0 and pip_path == p and i == t.lvl(p) - 1:
				# 0.15: the pip just bought flashes white and glows
				draw_rect(pr, Color(1, 1, 1, pip_t / 0.6))
				draw_rect(pr.grow(1.0 + (0.6 - pip_t) * 4.0), Color(pc, pip_t / 0.6 * 0.8), false, 1.0)
		var key: String = Settings.key_hint("upgrade_%d" % (p + 1))
		if block == "MAX" and game.overcharge_block_reason(t) == "":
			# 0.25 Overcharge: the maxed path's card sells the next Overcharge level
			var oc: Dictionary = Balance.ECONOMY["overcharge"]
			var occ: int = game.overcharge_cost(t)
			text(self, r.position + Vector2(4, 9), "%s  Overcharge %d" % [key, t.overcharge + 1], 7, GOLD)
			_wrapped(r.position + Vector2(4, 18), "+%d%% damage, speed, special (now +%d%%)" % [int(float(oc["damage"]) * 100.0), int(float(oc["damage"]) * 100.0 * t.overcharge)], r.size.x - 44, 7, TXT, 1)
			var dxo: float = _deny_off("up:%d" % p)
			_coin(r.position + Vector2(r.size.x - 36 + dxo, 15))
			text(self, r.position + Vector2(r.size.x - 30 + dxo, 18), str(occ), 7, (GOLD if occ <= game.gold else Color("ff7a6a")).lerp(Color("ff3030"), clampf(absf(dxo), 0.0, 1.0)))
			continue
		if block == "MAX":
			text(self, r.position + Vector2(4, 9), "%s  %s" % [key, Balance.path_name(t.kind, p)], 7, pc)
			var top: Dictionary = Balance.tier(t.kind, p, t.lvl(p))
			_wrapped(r.position + Vector2(4, 18), "MAXED: %s  -  %s" % [top["name"], top["desc"]], r.size.x - 8, 7, TXT, 1)
			continue
		var td: Dictionary = Balance.tier(t.kind, p, next)
		var cost: int = game.upgrade_cost(t, p)
		text(self, r.position + Vector2(4, 9), "%s  %s %d: %s" % [key, Balance.path_name(t.kind, p), next, td["name"]], 7, pc)
		if block == "LOCKED":
			text(self, r.position + Vector2(4, 18), "Locked: " + game.lock_text(t, p), 7, Color("ff7a6a"))
		else:
			_wrapped(r.position + Vector2(4, 18), String(td["desc"]), r.size.x - 44, 7, TXT, 1)
			var afford: bool = cost <= game.gold
			var dx: float = _deny_off("up:%d" % p)
			_coin(r.position + Vector2(r.size.x - 36 + dx, 15))
			text(self, r.position + Vector2(r.size.x - 30 + dx, 18), str(cost), 7, (GOLD if afford else Color("ff7a6a")).lerp(Color("ff3030"), clampf(absf(dx), 0.0, 1.0)))
			if hover and _count_lines(String(td["desc"]), r.size.x - 44, 7) > 1:
				_tooltip(r, String(td["desc"]))


## 0.37: the target mode button: key, mode name, three dots for First / Strongest / Grouped (lit = current).
func _draw_target_button(t: Tower) -> void:
	var r: Rect2 = target_rect()
	r.position += _press_off(r)
	var hover: bool = r.has_point(get_global_mouse_position())
	_panel(r, t.color() if hover else EDGE)
	text(self, r.position + Vector2(0, 9), "%s target" % Settings.key_hint("target"), 7, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text(self, r.position + Vector2(0, 18), Balance.target_mode_name(t.target_mode), 7, GOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if hover:
		var modes: Array = Balance.TARGETING["modes"]
		var desc: Dictionary = Balance.TARGETING.get("desc", {})
		var lines: PackedStringArray = []
		for m: String in modes:
			lines.append("%s%s: %s" % ["> " if m == t.target_mode else "", Balance.target_mode_name(m), desc.get(m, "")])
		_tooltip(r, "Target mode (click or %s to switch).  %s" % [Settings.key_hint("target"), "  ".join(lines)])


## 0.25: a thin bar under the top bar: how much of the wave is done, with a crown mark per crowned foe left.
func _draw_wave_progress() -> void:
	var remaining: int = game.enemies.size() + game.spawn_queue.size() + game.pending_summons.size()
	var k: float = clampf(1.0 - float(remaining) / maxf(float(remaining), float(game.wave_foes_total)), 0.0, 1.0)
	var r: Rect2 = Rect2(0, 23, 640, 3)
	draw_rect(r, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color(GOLD, 0.85))
	var crowns: int = 0
	for e: Enemy in game.enemies:
		if not e.dead and e.elite:
			crowns += 1
	for q: Dictionary in game.spawn_queue:
		if bool(q.get("elite", false)):
			crowns += 1
	for i in mini(crowns, 12):
		var x: float = 636.0 - i * 9.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, 31), Vector2(x - 3, 27), Vector2(x - 1.5, 29), Vector2(x, 27), Vector2(x + 1.5, 29), Vector2(x + 3, 27), Vector2(x + 3, 31)]), Color("ffd84a"))
		draw_polyline(PackedVector2Array([Vector2(x - 3, 31), Vector2(x - 3, 27), Vector2(x - 1.5, 29), Vector2(x, 27), Vector2(x + 1.5, 29), Vector2(x + 3, 27), Vector2(x + 3, 31), Vector2(x - 3, 31)]), Color(0, 0, 0, 0.8), 1.0)


## 0.25: the towers' special states in the bottom bar: icon + cooldown pie, ready ones first (then the
## soonest), the ready zone the arrow points at gets a white frame.
func _draw_wave_bar() -> void:
	if _ornate():
		Ornate.bar(self, Rect2(0, 339, 640, 21), false)
	else:
		draw_rect(Rect2(0, 340, 640, 20), BG)
		draw_line(Vector2(0, 340), Vector2(640, 340), EDGE)
	var order: Array[Tower] = []
	order.assign(game.towers)
	order.sort_custom(func(a: Tower, b: Tower) -> bool:
		var ar: bool = a.is_ready() and a.jam_t <= 0.0
		var br: bool = b.is_ready() and b.jam_t <= 0.0
		if ar != br:
			return ar
		return a.cooldown + a.jam_t < b.cooldown + b.jam_t)
	var nxt: Tower = game.next_ready_tower()
	var n: int = order.size()
	var cw: float = minf(64.0, (530.0 - 6.0) / maxf(1.0, n) - 3.0)
	var x: float = 6.0
	for t: Tower in order:
		var c: Color = t.color()
		var r: Rect2 = Rect2(x, 342, cw, 16)
		var ready: bool = t.is_ready() and t.jam_t <= 0.0
		draw_rect(r, Color(0, 0, 0, 0.6))
		if ready:
			draw_rect(r, Color(c, 0.3 + 0.15 * sin(anim * 5.0)))
		Art.draw_sprite(self, t.kind, r.position + Vector2(8, 8), false, false, Color.WHITE if ready else Color(0.6, 0.6, 0.66), 0.42)
		var pc: Vector2 = r.position + Vector2(minf(cw - 7.0, 24.0), 8)
		if t.jam_t > 0.0:
			draw_circle(pc, 5.0, Color(0.6, 0.3, 0.1, 0.8))
			text(self, pc + Vector2(-6, 3), "J", 7, Color("ff9a5a"), HORIZONTAL_ALIGNMENT_CENTER, 12)
		elif ready:
			draw_circle(pc, 5.0, c)
			draw_arc(pc, 5.0, 0.0, TAU, 16, Color.WHITE, 1.0)
		else:
			var k: float = 1.0 - t.cooldown / maxf(0.01, t.cooldown_total)
			draw_circle(pc, 5.0, Color(0.15, 0.15, 0.2, 0.9))
			var pts: PackedVector2Array = PackedVector2Array([pc])
			for i in 17:
				pts.append(pc + Vector2.from_angle(-PI / 2.0 + TAU * k * i / 16.0) * 5.0)
			if k > 0.02:
				draw_colored_polygon(pts, Color(c, 0.75))
			draw_arc(pc, 5.0, 0.0, TAU, 16, Color(0.5, 0.5, 0.58), 1.0)
		if cw >= 44.0:
			var lbl: String = "GO" if ready else ("%.0f" % ceilf(t.jam_t if t.jam_t > 0.0 else t.cooldown))
			text(self, r.position + Vector2(32, 12), lbl, 7, Color.WHITE if ready else DIM)
		draw_rect(r, Color(c, 0.8), false, 1.0)
		if t == nxt and ready:
			draw_rect(r.grow(1.0), Color(1, 1, 1, 0.6 + 0.4 * sin(anim * 6.0)), false, 1.0)
		x += cw + 3.0
	var remaining: int = game.enemies.size() + game.spawn_queue.size() + game.pending_summons.size()
	if game.stand_on():
		remaining = game.enemies.size()   # 0.39 Last Stand: the queue is the whole chapter, show what is on the field
	var loose: int = game.coins.value_on_field()
	var fs: String = "foes %d" % remaining
	text(self, Vector2(634, 353), fs, 8, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if loose > 0:
		# gold still lying on the floor (walk over it before it fades)
		var gx: float = 634.0 - text_width(fs, 8) - 8.0
		var gs: String = "%d" % loose
		text(self, Vector2(gx, 353), gs, 8, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		_coin(Vector2(gx - text_width(gs, 8) - 6.0, 349))


func _draw_banner() -> void:
	if game.banner_t <= 0.0:
		return
	if game.stand_on() and (game.stand.phase == "shop" or game.stand.phase == "place") and game.stand.waves_mode():
		return   # 0.43: the shop's trophy row pulses instead (the banner covered the cards)
	var a: float = clampf(game.banner_t, 0.0, 1.0)
	if _ornate():
		# 0.15: the ribbon sweeps in from the left and settles with a small overshoot
		var since: float = game.banner_dur - game.banner_t
		var k: float = clampf(since / 0.3, 0.0, 1.0)
		var ez: float = 1.0 + 2.2 * pow(k - 1.0, 3.0) + 1.2 * pow(k - 1.0, 2.0)
		var dx: float = (1.0 - ez) * -360.0
		var bw: float = clampf(text_width(game.banner_text, 13) + 60.0, 220.0, 600.0)
		Ornate.ribbon(self, Vector2(320 + dx, 89), bw, 24, ACCENT, a)
		Ornate.shadow_text(self, Vector2(320 + dx, 94), game.banner_text, 13, Color(Ornate.pal()["title"], a), HORIZONTAL_ALIGNMENT_CENTER)
		if since < 0.45:
			# a light glint runs along the ribbon as it lands
			var gx: float = 320.0 - bw * 0.5 + bw * clampf((since - 0.15) / 0.3, 0.0, 1.0)
			draw_line(Vector2(gx - 4, 80), Vector2(gx + 4, 98), Color(1, 1, 1, 0.45 * a), 3.0)
		return
	draw_rect(Rect2(0, 76, 640, 26), Color(0, 0, 0, 0.55 * a))
	text(self, Vector2(320, 94), game.banner_text, 13, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ augment draft
func _draw_augment_pick() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.72))
	var first: bool = game.state == Game.State.AUGMENT
	var dr: Dictionary = Balance.RARITIES.get(game.draft_rarity, Balance.RARITIES["standard"])
	Ornate.ribbon(self, Vector2(320, 57), 470, 22, dr["color"])
	Ornate.shadow_text(self, Vector2(320, 62), "CHOOSE A STARTING AUGMENT" if first else "WAVE %d CLEARED (+%d gold)  -  CHOOSE AN AUGMENT" % [game.wave_index, game.last_wave_bonus - int(ceil(tick_left))], 14, Color("9ff0ff") if first else ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	if not first:
		Ornate.shadow_text(self, Vector2(320, 43), "- %s DRAFT -" % String(dr["name"]).to_upper(), 8, dr["color"], HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 80), "Augments last the whole run. Collect matching tags for set bonuses.  (number keys, arrows + Enter, or click.  Esc: menu)", 7, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	card_focus = clampi(card_focus, 0, maxi(0, game.augment_options.size() - 1))
	for i in game.augment_options.size():
		# 0.15: cards deal in one by one (slide up), flip over on a reroll and lift when focused
		var deal: float = clampf((draft_t - 0.12 - i * 0.12) / 0.25, 0.0, 1.0)
		if deal <= 0.0:
			continue
		var id: String = game.augment_options[i]
		var a: Dictionary = Balance.AUGMENTS[id]
		var rar: Dictionary = Balance.RARITIES[String(a["rarity"])]
		var rc: Color = rar["color"]
		var tag: String = String(a.get("tag", ""))
		var sd: Dictionary = Balance.SETS.get(tag, {})
		var r0: Rect2 = draft_card_rect(i)
		var hover: bool = r0.has_point(get_global_mouse_position()) or i == card_focus
		var rid: String = String(a["rarity"])
		var lvl: int = {"standard": 1, "rare": 2, "mythic": 3}.get(rid, 1)
		var slide: float = (1.0 - (1.0 - pow(1.0 - deal, 3.0))) * 48.0
		var lift: float = -3.0 if hover else 0.0
		if _pressed(r0):
			lift = -1.0
		var sx: float = 1.0
		if flip_t[mini(i, flip_t.size() - 1)] > 0.0:
			sx = maxf(0.06, absf(cos((1.0 - flip_t[i] / 0.28) * PI)))
		var centre: Vector2 = r0.get_center() + Vector2(0, slide + lift)
		if hover:
			# soft shadow under the lifted card
			draw_rect(Rect2(r0.position + Vector2(3, 5), r0.size), Color(0, 0, 0, 0.3))
		draw_set_transform(centre, 0.0, Vector2(sx, 1.0))
		var r: Rect2 = Rect2(-r0.size * 0.5, r0.size)
		Ornate.frame(self, r, rc, lvl, anim + i * 0.7, Ornate.rarity_metal(rid))
		Ornate.header(self, Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, 12)), rc, Ornate.rarity_metal(rid))
		if not hover:
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(3, 0), Vector2(r.end.x - 3, r.position.y), Vector2(r.end.x, r.position.y + 3), Vector2(r.end.x, r.end.y - 3), Vector2(r.end.x - 3, r.end.y), Vector2(r.position.x + 3, r.end.y), Vector2(r.position.x, r.end.y - 3), Vector2(r.position.x, r.position.y + 3)]), Color(0, 0, 0, 0.18))
		var head: String = "%d  %s" % [i + 1, String(rar["name"]).to_upper()]
		if a.has("tower"):
			var atd: Dictionary = Balance.TOWERS[String(a["tower"])]
			head += "  " + String(atd.get("card_name", atd["name"])).to_upper()
		if a.has("runner"):
			head += "  " + String(Balance.character(String(a["runner"])).get("name", "")).to_upper()
		text(self, r.position + Vector2(12, 12), head, 7, rc)
		if not sd.is_empty():
			var have: int = game.aug.tag_count(tag)
			var lbl: String = "%s %d>%d" % [String(sd["name"]), have, have + 1]
			text(self, r.position + Vector2(r.size.x - 12 - text_width(lbl, 7), 12), lbl, 7, sd["color"])
		Ornate.shadow_text(self, r.position + Vector2(0, 36), String(a["name"]), 12, rc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		Ornate.divider(self, r.position + Vector2(r.size.x / 2.0, 44), r.size.x - 40, rc)
		_wrapped(r.position + Vector2(10, 58), String(a["desc"]), r.size.x - 20, 8, TXT)
		# 0.15: an emblem fills the empty middle: the set's colour (or the runner's), rarity gems around it
		if _count_lines(String(a["desc"]), r.size.x - 20, 8) <= 4:
			var ec: Color = sd.get("color", rc) if not a.has("runner") else Balance.character(String(a["runner"])).get("color", rc)
			var ep: Vector2 = Vector2(r.get_center().x, r.end.y - 40)
			draw_circle(ep, 11.0, Color(ec, 0.12))
			draw_arc(ep, 11.0, 0.0, TAU, 24, Color(ec, 0.45), 1.0)
			Ornate.gem(self, ep, Color(ec, 0.85), 5.0)
			for g in lvl:
				var ga: float = -PI / 2.0 + (g - (lvl - 1) * 0.5) * 0.5
				Ornate.gem(self, ep + Vector2.from_angle(ga + PI) * 16.0, Color(rc, 0.7), 1.5)
		# what the next set tier would give
		if not sd.is_empty():
			var have2: int = game.aug.tag_count(tag) + 1
			for td: Dictionary in sd["tiers"]:
				if int(td["count"]) >= have2:
					var col: Color = sd["color"] if int(td["count"]) == have2 else DIM
					_wrapped(r.position + Vector2(10, r.size.y - 22), "%s %d: %s" % [String(sd["name"]), int(td["count"]), String(td["desc"])], r.size.x - 20, 7, col)
					break
		# 0.15: Rare and Mythic cards get a light sweep across them now and then
		if lvl >= 2:
			var period: float = 2.6 if lvl == 2 else 1.8
			var ph: float = fmod(anim + i * 0.4, period) / period
			var bx: float = r.position.x - 40.0 + (r.size.x + 80.0) * ph
			for w in 3:
				var x0: float = bx + w * 4.0
				var top: Vector2 = Vector2(x0, r.position.y + 3.0)
				var bot: Vector2 = Vector2(x0 - 30.0, r.end.y - 3.0)
				if top.x < r.end.x - 3.0 and bot.x > r.position.x + 3.0 and top.x > r.position.x + 3.0 and bot.x < r.end.x - 3.0:
					draw_line(top, bot, Color(1, 1, 1, (0.16 if lvl == 3 else 0.1) * (1.0 - w * 0.3)), 2.0)
		if game.is_frozen(i):
			# 0.20 Freeze: an icy tint and a FROZEN tag; the card comes back next draft
			draw_rect(r.grow(-3), Color(ICE, 0.16))
			draw_rect(r.grow(-2), Color(ICE, 0.8), false, 1.0)
			var ft: String = "FROZEN: returns, 0 rerolls"
			var fw: float = text_width(ft, 7) + 10.0
			var tab: Rect2 = Rect2(r.get_center().x - fw / 2.0, r.end.y - 8.0, fw, 11.0)
			draw_rect(tab, Color("1a2a38"))
			draw_rect(tab, ICE, false, 1.0)
			text(self, tab.position + Vector2(0, 8.5), ft, 7, ICE.lightened(0.4), HORIZONTAL_ALIGNMENT_CENTER, tab.size.x)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in game.augment_options.size():
		if draft_t < 0.3 + i * 0.12:
			continue
		var rr: Rect2 = reroll_rect(i)
		var can: bool = game.rerolls_on(i) > 0
		var hot: bool = can and (rr.has_point(get_global_mouse_position()) or i == card_focus)
		rr.position += _press_off(rr)
		Ornate.button(self, rr, Balance.RARITIES[String(Balance.AUGMENTS[game.augment_options[i]]["rarity"])]["color"], hot)
		var lbl: String = "Reroll %d" % game.rerolls_on(i) if can else "0 rerolls"
		if can and i == card_focus:
			lbl = "%s: reroll %d" % [Settings.key_hint("reroll"), game.rerolls_on(i)]
		text(self, rr.position + Vector2(0, 11), lbl, 8, TXT if can else DIM, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
		# 0.20 Freeze: keep this card for the next draft
		var fr: Rect2 = freeze_rect(i)
		var frozen: bool = game.is_frozen(i)
		var fhot: bool = fr.has_point(get_global_mouse_position()) or (i == card_focus and not frozen)
		fr.position += _press_off(fr)
		Ornate.button(self, fr, ICE if frozen else Balance.RARITIES[String(Balance.AUGMENTS[game.augment_options[i]]["rarity"])]["color"], fhot or frozen)
		var flbl: String = "Frozen" if frozen else "Freeze"
		if i == card_focus:
			flbl = "%s: %s" % [Settings.key_hint("freeze"), "unfreeze" if frozen else "freeze"]
		text(self, fr.position + Vector2(0, 11), flbl, 8, ICE.lightened(0.4) if frozen else TXT, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x)
	_draw_owned_line(300)


func _draw_owned_line(y: float) -> void:
	if game.aug.owned.is_empty():
		text(self, Vector2(320, y), "Your lens does the killing. Augments bend the rules of the siege." if game.stand_on() else "Towers do the heavy lifting. Augments bend the rules around your route.", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var parts: Array[String] = []
	for tag: String in Balance.SETS.keys():
		var n: int = game.aug.tag_count(tag)
		if n > 0:
			parts.append("%s %d" % [Balance.SETS[tag]["name"], n])
	text(self, Vector2(320, y), "Owned: %d augments   Sets: %s" % [game.aug.owned.size(), ", ".join(parts)], 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _wrapped(pos: Vector2, s: String, width: float, size: int, col: Color, max_lines: int = 99, line_h: float = -1.0) -> void:
	var font: Font = ui_font()
	var fsz: int = fs(size)
	var words: PackedStringArray = s.split(" ")
	var line: String = ""
	var y: float = pos.y
	var lh: float = line_h if line_h > 0.0 else float(size + 4)
	var lines: int = 0
	for wd: String in words:
		var trial: String = wd if line == "" else line + " " + wd
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > width and line != "":
			lines += 1
			if lines >= max_lines:
				# out of room: cut the line and show that text is missing
				var cut: String = line + "..."
				while cut.length() > 4 and font.get_string_size(cut, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > width:
					cut = cut.substr(0, cut.length() - 4) + "..."
				text(self, Vector2(pos.x, y), cut, size, col)
				return
			text(self, Vector2(pos.x, y), line, size, col)
			y += lh
			line = wd
		else:
			line = trial
	if line != "":
		text(self, Vector2(pos.x, y), line, size, col)


# ------------------------------------------------------------ title, menus, pause
func _draw_title() -> void:
	# 0.35 (jan): pixel-art title. The map stays faintly visible behind a shade + dithered vignette,
	# the hand-made CHUD-RUN logo (art/ui/<skin>/logo.png) on top, pixel buttons, and the eight runners
	# idling on either side of the menu.
	var P: Dictionary = UiKit.pal()
	UiKit.scene(self, Balance.ARENA, anim)   # jan: an actual custom background, not the dimmed map
	UiKit.vignette(self, Balance.ARENA)   # 0.35b: darker edges (jan: too bright)
	var bob: float = round(sin(anim * 1.6) * 1.0)
	UiKit.logo(self, Vector2(320, 12 + bob))
	# runners: four left of the menu facing in, four right of it
	var order: Array = Balance.CHARACTER_ORDER
	for i in order.size():
		var cd: Dictionary = Balance.character(String(order[i]))
		var key: String = String(cd.get("sprite", "player"))
		var left: bool = i < 4
		var j: int = i % 4
		var x: float = (58.0 + j * 44.0) if left else (582.0 - j * 44.0)
		var y: float = 309.0 - j * 2.0   # on the foreground ledges
		draw_set_transform(Vector2(x, y + 1), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if Art.hd2.has(key):
			var df: Array = Art.dir_frame(key, anim * 6.0 + i * 1.7, Vector2(0.5 if left else -0.5, 1.0))
			Art.draw_at_foot(self, df[0], Vector2(x, y), false, df[1], Color.WHITE, 1.25 * float(cd.get("sprite_scale", 1.0)))
		else:
			Art.draw_sprite(self, key, Vector2(x, y - 12), false, not left, Color.WHITE, 1.5)
	# menu buttons
	var items: Array[Dictionary] = game.menu_items()
	for i in items.size():
		var r: Rect2 = menu_item_rect(i, items.size())
		var sel: bool = i == game.menu_index
		var it: Dictionary = items[i]
		var rr: Rect2 = r
		if sel:
			rr.position.y -= 1.0
			draw_rect(Rect2(r.position + Vector2(2, r.size.y - 1), Vector2(r.size.x - 4, 2)), Color(0, 0, 0, 0.45))
		if String(it["id"]) in ["stand", "stand_new"] and _draw_stand_button(rr, sel, String(it["label"]), String(it["value"])):
			continue
		UiKit.nine(self, "button_sel" if sel else "button", rr)
		var col: Color = P["btn_sel"] if sel else P["btn"]
		if String(it["id"]) in ["continue", "stand_continue"]:
			text(self, Vector2(rr.get_center().x, rr.position.y + 15), String(it["label"]), 10, col, HORIZONTAL_ALIGNMENT_CENTER, -1.0)
			text(self, Vector2(rr.get_center().x, rr.position.y + 26), String(it["value"]), 7, P["value"] if sel else Color(P["btn_dim"], 0.9), HORIZONTAL_ALIGNMENT_CENTER, -1.0)
		else:
			text(self, Vector2(rr.get_center().x, rr.position.y + 16), String(it["label"]), 10, col, HORIZONTAL_ALIGNMENT_CENTER, -1.0)
			if String(it["value"]) != "":
				text(self, Vector2(rr.get_center().x, rr.end.y + 9), String(it["value"]), 7, P["value"], HORIZONTAL_ALIGNMENT_CENTER, -1.0)
		if sel:
			_pixel_arrow(Vector2(rr.position.x - 7, rr.get_center().y), 1, P["accent"])
			_pixel_arrow(Vector2(rr.end.x + 6, rr.get_center().y), -1, P["accent"])
	UiKit.hint(self, Vector2(320, 346), ["[Up]", "[Down]", "choose", "  ", "[Enter]", "[A]", "confirm"] as Array[String])
	text(self, Vector2(634, 354), "alpha " + String(ProjectSettings.get_setting("application/config/version", "")), 7, Color(P["dim"], 0.8), HORIZONTAL_ALIGNMENT_RIGHT)


## Last Stand title button (jan picked look C "Blood Seal", 2026-12-13): pixel art from tools/ui_art/make_stand_button.py
## in art/ui/stand_btn/. `-- --ls-button=<look>` shows another look (only "seal" ships), `--ls-button=none` the plain button.
var _ls_look: String = "?"
var _ls_tex: Dictionary = {}
const LS_BUTTON_TEXT: Dictionary = {
	"iron": [Color("e8c8b0"), Color("fff2b8")], "gate": [Color("d8ccd8"), Color("ffe0b0")], "seal": [],
}


func stand_button_look() -> String:
	if _ls_look == "?":
		_ls_look = "seal"
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--ls-button="):
				_ls_look = a.get_slice("=", 1)
		if _ls_look == "none" or not ResourceLoader.exists("res://art/ui/stand_btn/%s_idle_0.png" % _ls_look):
			_ls_look = ""
	return _ls_look


func _draw_stand_button(rr: Rect2, sel: bool, label: String = "Last Stand", value: String = "") -> bool:
	var look: String = stand_button_look()
	if look == "":
		return false
	var key: String = "%s_%s_%d" % [look, "sel" if sel else "idle", int(anim * 6.0) % 4]
	if not _ls_tex.has(key):
		var p: String = "res://art/ui/stand_btn/%s.png" % key
		_ls_tex[key] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	var tx: Texture2D = _ls_tex[key]
	if tx == null:
		return false
	draw_texture(tx, (rr.position - Vector2(14, 14)).round())
	var P: Dictionary = UiKit.pal()
	var cols: Array = LS_BUTTON_TEXT.get(look, [])
	var col: Color = (cols[1] if sel else cols[0]) if cols.size() == 2 else (P["btn_sel"] if sel else P["btn"])
	text(self, Vector2(rr.get_center().x, rr.position.y + 16), label, 10, col, HORIZONTAL_ALIGNMENT_CENTER, -1.0)
	if value != "":
		text(self, Vector2(rr.get_center().x, rr.end.y + 20), value, 7, P["value"], HORIZONTAL_ALIGNMENT_CENTER, -1.0)
	if sel:
		var ax: float = 7.0 if look == "iron" else 20.0
		_pixel_arrow(Vector2(rr.position.x - ax, rr.get_center().y), 1, P["accent"])
		_pixel_arrow(Vector2(rr.end.x + ax - 1.0, rr.get_center().y), -1, P["accent"])
	return true


## Small pixel arrow (5 px tall) pointing towards dir (+1 right, -1 left), with a 1 px bob.
func _pixel_arrow(c: Vector2, dir: int, col: Color) -> void:
	var o: float = round(sin(anim * 6.0) * 1.0) * dir
	var p: Vector2 = (c + Vector2(o, 0)).round()
	for k in 4:
		var h: float = 7.0 - k * 2.0
		draw_rect(Rect2(p + Vector2(k * dir - (0 if dir > 0 else 0), -h * 0.5).round(), Vector2(1, h)), col)
	draw_rect(Rect2(p + Vector2(-dir, -4), Vector2(1, 9)), Color(0, 0, 0, 0.5))


## 0.13: character select. 0.32: eight runners in two rows of four compact cards (runner, tower, hearts,
## speed); the selected runner's kit lines fill the panel below. 0.35: pixel-art cards, portraits on a
## tinted stage, ribbon header, key-cap hints.
func _draw_character_select() -> void:
	var P: Dictionary = UiKit.pal()
	UiKit.banner(self, Vector2(320, 17), 250, "CHOOSE YOUR RUNNER", 14)
	text(self, Vector2(320, 40), Balance.map_name() + "  -  each runner pairs with one tower", 7, P["dim"], HORIZONTAL_ALIGNMENT_CENTER)
	var items: Array[Dictionary] = game.menu_items()
	for i in items.size():
		var cid: String = String(items[i]["id"]).trim_prefix("char:")
		var cd: Dictionary = Balance.character(cid)
		var r: Rect2 = menu_item_rect(i, items.size())
		var sel: bool = i == game.menu_index
		var col: Color = cd["color"]
		if sel:
			r.position.y -= 1.0
			draw_rect(Rect2(r.position + Vector2(3, r.size.y), Vector2(r.size.x - 6, 2)), Color(0, 0, 0, 0.5))
		UiKit.nine(self, "card_sel" if sel else "card", r)
		var pic: Rect2 = Rect2(r.position + Vector2(5, 5), Vector2(52, r.size.y - 10))
		var pt: Texture2D = UiKit.tex("portrait")
		var inner: Rect2 = pic.grow(-3)
		if pt != null:
			draw_texture_rect(pt, inner, false, col.darkened(0.15 if sel else 0.45))
		UiKit.nine(self, "inset", pic)
		var key: String = String(cd.get("sprite", "player"))
		if Art.hd2.has(key):
			var df: Array = Art.dir_frame(key, anim * 8.0 if sel else 0.0, Vector2(0.4, 1.0))
			Art.draw_at_foot(self, df[0], Vector2(inner.get_center().x, inner.end.y - 8), false, false, Color.WHITE if sel else Color(0.85, 0.85, 0.9), 1.2)
		else:
			Art.draw_sprite(self, key, inner.get_center(), false, false, Color.WHITE, 2.0)
		var tk: String = String(cd["tower"])
		var x: float = pic.end.x + 6.0
		Ornate.shadow_text(self, Vector2(x, r.position.y + 17), String(cd["name"]), 11, col if sel else col.lerp(P["dim"], 0.3))
		text(self, Vector2(x, r.position.y + 28), String(cd["role"]), 7, P["txt"] if sel else P["dim"], HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 6.0)
		Art.draw_sprite(self, tk, Vector2(x + 6, r.position.y + 40), false, false, Color.WHITE, 0.55)
		var tname: String = String(Balance.TOWERS[tk].get("card_name", Balance.TOWERS[tk]["name"])) if String(Balance.TOWERS[tk]["name"]).length() > 14 else String(Balance.TOWERS[tk]["name"])
		text(self, Vector2(x + 15, r.position.y + 43), tname, 7, P["dim"].lerp(P["txt"], 0.3), HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 20.0)
		if game.stand_on():
			# 0.39 Last Stand: the runner can't be hit there; a swatch of the lens colour instead of hearts
			var hue: Color = Color(String((Stand.sect("runners").get(cid, {}) as Dictionary).get("hue", "ffffff")))
			draw_arc(Vector2(x + 6, r.end.y - 12), 4.0, 0.0, TAU, 16, hue, 1.5)
			draw_circle(Vector2(x + 6, r.end.y - 12), 4.0, Color(hue, 0.3))
			text(self, Vector2(x + 14, r.end.y - 9), "lens", 7, P["dim"])
		else:
			for h in int(cd["hp"]):
				Art.draw_sprite(self, "heart", Vector2(x + 3 + h * 8, r.end.y - 11))
	# details of the selected runner
	var di: int = clampi(game.menu_index, 0, items.size() - 1)
	var cid_d: String = String(items[di]["id"]).trim_prefix("char:")
	var d: Dictionary = Balance.character(cid_d)
	var dc: Color = d["color"]
	var pr: Rect2 = Rect2(12, 192, 616, 138)
	UiKit.nine(self, "panel", pr)
	Ornate.shadow_text(self, pr.position + Vector2(14, 20), String(d["name"]).to_upper(), 13, dc)
	var dspd: float = float(d["speed_mult"])
	var dsp: String = "normal speed" if is_equal_approx(dspd, 1.0) else "%+d%% speed" % roundi((dspd - 1.0) * 100.0)
	var pair_note: String = "%s  -  pairs with the %s  -  %d hearts, %s" % [d["role"], Balance.TOWERS[String(d["tower"])]["name"], int(d["hp"]), dsp]
	if game.stand_on():
		pair_note = "%s  -  stands on the keep" % d["role"]
	text(self, pr.position + Vector2(pr.size.x - 14, 19), pair_note, 8, P["dim"], HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
	_kit_rule(Vector2(pr.position.x + 12, pr.position.y + 26), pr.size.x - 24, dc)
	var lines: Array = d["lines"]
	if game.stand_on():
		# 0.39 Last Stand: the runner's shot from the keep and its lens passive replace the Normal kit
		var rd: Dictionary = Stand.sect("runners").get(cid_d, {})
		var tn: String = String(Balance.TOWERS[String(d["tower"])]["name"])
		lines = ["On the keep: Shoots like a %s from the top of the keep, a little stronger every wave." % tn,
			"Lens: %s" % String(rd.get("text", "")),
			"Lens colour: The circle and its hits glow in %s's colour." % String(d["name"])]
	var ncol: int = maxi(1, lines.size())
	var colw: float = (pr.size.x - 28.0 - 12.0 * (ncol - 1)) / ncol
	for li in lines.size():
		var cx: float = pr.position.x + 14.0 + li * (colw + 12.0)
		var cy: float = pr.position.y + 30.0
		var ls: String = String(lines[li])
		var cut: int = ls.find(": ")
		if cut > 0:
			text(self, Vector2(cx, cy + 8), ls.substr(0, cut), 8, dc)
			ls = ls.substr(cut + 2)
		_wrapped_lines(Vector2(cx, cy + 10.0), ls, colw, 7, P["txt"])
	# 0.17: the runner's own augment cards (only drafted with this runner), name + effect
	var own: Array[String] = []
	for aid: String in Balance.AUGMENTS.keys():
		if String(Balance.AUGMENTS[aid].get("runner", "")) == cid_d:
			own.append(aid)
	if not own.is_empty() and not game.stand_on():
		var hy: float = pr.position.y + 78.0
		var lab: String = "OWN CARDS  -  only drafted with this runner"
		var lw: float = text_width(lab, 7) + 12.0
		_kit_rule(Vector2(pr.position.x + 12, hy + 5), pr.size.x - 24, dc)
		UiKit.nine(self, "plate", Rect2(pr.position.x + 14, hy, lw, 11))
		text(self, Vector2(pr.position.x + 20, hy + 8), lab, 7, P["plate_txt"])
		var cw: float = (pr.size.x - 28.0 - 12.0 * 3.0) / 4.0
		for ai in mini(own.size(), 4):
			var ad: Dictionary = Balance.AUGMENTS[own[ai]]
			var ax: float = pr.position.x + 14.0 + ai * (cw + 12.0)
			text(self, Vector2(ax, hy + 21), String(ad["name"]), 8, Balance.RARITIES[String(ad["rarity"])]["color"])
			_wrapped(Vector2(ax, hy + 31), String(ad["desc"]), cw, 7, P["dim"].lerp(P["txt"], 0.45), 3)
	UiKit.hint(self, Vector2(320, 346), ["[Arrows]", "choose", "  ", "[Enter]", "[A]", "start the run", "  ", "[Esc]", "[B]", "back to the maps"] as Array[String])


## A 1 px divider in the skin's metal with a small gem in the runner / map colour in the middle.
func _kit_rule(p: Vector2, w: float, col: Color) -> void:
	var P: Dictionary = UiKit.pal()
	draw_rect(Rect2(p.round(), Vector2(w, 1)), Color(P["dim"], 0.45))
	draw_rect(Rect2(p.round() + Vector2(0, 1), Vector2(w, 1)), Color(0, 0, 0, 0.35))
	var c: Vector2 = (p + Vector2(w * 0.5, 0)).round()
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), Color(0, 0, 0, 0.8))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(2, 0), c + Vector2(0, 2), c + Vector2(-2, 0)]), col)


## 0.32 (jan): map select. A grid of map cards (picture of the floor with its roads, name, difficulty,
## best wave reached and which runners have cleared it); the selected map's description sits below.
## 0.35: pixel-art cards, inset pictures, difficulty gems, ribbon header.
const TIER_COLORS: Dictionary = {"Beginner": Color("8cf06b"), "Intermediate": Color("ffd24a"), "Advanced": Color("ff9a3c"), "Expert": Color("ff5a5a")}
var _map_thumbs: Dictionary = {}   # map id -> {tex, lanes, core, arena}
const THUMB := Vector2(133, 75)


func _map_thumb(id: String) -> Dictionary:
	if _map_thumbs.has(id):
		return _map_thumbs[id]
	var info: Dictionary = Balance.map_info(id)
	var out: Dictionary = {"tex": null, "lanes": [], "core": Vector2(320, 188), "arena": Vector2(640, 360)}
	var tbl: BalanceTable = load(String(info.get("arena", ""))) as BalanceTable
	if tbl != null:
		var d: Dictionary = tbl.data
		out["lanes"] = d.get("lanes", [])
		out["core"] = d.get("core_pos", out["core"])
		out["arena"] = d.get("arena", out["arena"])
		var fl: String = String(d.get("floor", ""))
		if fl != "" and ResourceLoader.exists("res://art/floors/%s_base.png" % fl):
			var img: Image = load("res://art/floors/%s_base.png" % fl) as Image
			if img != null:
				var im2: Image = img.duplicate() as Image
				im2.resize(int(THUMB.x), int(THUMB.y), Image.INTERPOLATE_BILINEAR)
				out["tex"] = ImageTexture.create_from_image(im2)
	_map_thumbs[id] = out
	return out


func _draw_map_select() -> void:
	var P: Dictionary = UiKit.pal()
	UiKit.banner(self, Vector2(320, 17), 210, "LAST STAND" if game.map_mode == "stand" else "CHOOSE A MAP", 14)
	var items: Array[Dictionary] = game.menu_items()
	for i in items.size():
		var id: String = String(items[i]["id"]).trim_prefix("mapsel:")
		var info: Dictionary = Balance.map_info(id)
		var r: Rect2 = menu_item_rect(i, items.size())
		var sel: bool = i == game.menu_index
		var tier: String = String(info.get("tier", ""))
		if sel:
			r.position.y -= 1.0
			draw_rect(Rect2(r.position + Vector2(3, r.size.y), Vector2(r.size.x - 6, 2)), Color(0, 0, 0, 0.5))
		UiKit.nine(self, "card_sel" if sel else "card", r)
		var frame_r: Rect2 = Rect2(r.position + Vector2(5, 5), THUMB + Vector2(6, 6))
		var pic: Rect2 = Rect2(frame_r.position + Vector2(3, 3), THUMB)
		var th: Dictionary = _map_thumb(id)
		if th["tex"] != null:
			draw_texture_rect(th["tex"], pic, false, Color(1, 1, 1) if sel else Color(0.7, 0.7, 0.74))
		else:
			draw_rect(pic, Color("5a6a50"))
		var k: Vector2 = pic.size / (th["arena"] as Vector2)
		for lane: Array in ([] if String(info.get("mode", "")) == "stand" else th["lanes"]):
			var pts: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in lane:
				pts.append((pic.position + p.clamp(Vector2.ZERO, th["arena"]) * k).round())
			if pts.size() >= 2:
				draw_polyline(pts, Color(1.0, 0.85, 0.55, 0.55 if sel else 0.3), 1.0)
				draw_rect(Rect2(pts[0] - Vector2(2, 2), Vector2(4, 4)), Color("ff5a5a"))
		var cp: Vector2 = (pic.position + (th["core"] as Vector2) * k).round()
		draw_rect(Rect2(cp - Vector2(2, 3), Vector2(4, 6)), Color("0c0d16"))
		draw_rect(Rect2(cp - Vector2(1, 2), Vector2(2, 4)), Color("6fe3ff"))
		UiKit.nine(self, "inset", frame_r)
		# difficulty gems on a plate in the picture's corner
		UiKit.nine(self, "plate", Rect2(pic.end.x - 39, pic.position.y + 1, 40, 11))
		UiKit.tier_gems(self, Vector2(pic.end.x - 36, pic.position.y + 3), tier)
		var name_y: float = frame_r.end.y + 11.0
		Ornate.shadow_text(self, Vector2(r.position.x + 8, name_y), String(info.get("name", id)), 10, P["txt"] if sel else P["dim"].lerp(P["txt"], 0.5))
		var rec: Dictionary = Settings.records.get(id, {})
		var best: int = int(rec.get("best", 0))
		var won: Array = rec.get("won", [])
		text(self, Vector2(r.end.x - 8, name_y), ("best %d" % best) if best > 0 else "new", 7, P["value"] if best > 0 else Color(P["dim"], 0.8), HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
		# one pip per runner: lit in the runner's colour once they cleared Normal here
		for ci in Balance.CHARACTER_ORDER.size():
			var cid: String = String(Balance.CHARACTER_ORDER[ci])
			var cc: Color = Balance.character(cid)["color"]
			var pc: Vector2 = Vector2(r.position.x + 8 + ci * 8, r.end.y - 12)
			draw_rect(Rect2(pc, Vector2(5, 5)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(pc + Vector2(1, 1), Vector2(3, 3)), cc if won.has(cid) else Color(cc, 0.22))
	var di: int = clampi(game.menu_index, 0, items.size() - 1)
	var dinfo: Dictionary = Balance.map_info(String(items[di]["id"]).trim_prefix("mapsel:"))
	var dtier: String = String(dinfo.get("tier", ""))
	var pr: Rect2 = Rect2(12, 274, 616, 58)
	UiKit.nine(self, "panel", pr)
	Ornate.shadow_text(self, pr.position + Vector2(14, 19), String(dinfo.get("name", "")).to_upper(), 12, P["head"])
	var nx: float = pr.position.x + 22.0 + text_width(String(dinfo.get("name", "")).to_upper(), 12)
	UiKit.tier_gems(self, Vector2(nx, pr.position.y + 11), dtier)
	text(self, Vector2(nx + 36, pr.position.y + 18), dtier, 8, TIER_COLORS.get(dtier, P["dim"]))
	text(self, Vector2(pr.end.x - 14, pr.position.y + 18), "runner pips: who has cleared it", 7, P["dim"], HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
	_wrapped_lines(Vector2(pr.position.x + 14, pr.position.y + 21), String(dinfo.get("desc", "")), pr.size.x - 28, 8, P["txt"])
	UiKit.hint(self, Vector2(320, 346), ["[Arrows]", "choose", "  ", "[Enter]", "[A]", "pick the runner", "  ", "[Esc]", "[B]", "back"] as Array[String])


## Word-wrapped text; returns the baseline y after the last line.
func _wrapped_lines(pos: Vector2, s: String, width: float, size: int, col: Color) -> float:
	var y: float = pos.y + size
	var line: String = ""
	for wd: String in s.split(" "):
		var trial: String = wd if line == "" else line + " " + wd
		if line != "" and text_width(trial, size) > width:
			text(self, Vector2(pos.x, y), line, size, col)
			y += size + 2.0
			line = wd
		else:
			line = trial
	if line != "":
		text(self, Vector2(pos.x, y), line, size, col)
	return y


## Small picture of the selected map on the title: lane, entrance and core (0.16: no build spots, towers stand anywhere).
func _draw_map_preview(r: Rect2) -> void:
	_panel(r)
	var k: float = minf((r.size.x - 8.0) / Balance.ARENA.x, (r.size.y - 8.0) / Balance.ARENA.y)
	var o: Vector2 = r.position + (r.size - Balance.ARENA * k) * 0.5
	draw_rect(Rect2(o, Balance.ARENA * k), Color(0, 0, 0, 0.35))
	for lane: Array in Balance.LANES:
		var pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in lane:
			pts.append(o + p.clamp(Vector2.ZERO, Balance.ARENA) * k)
		draw_polyline(pts, Color("8a6c50"), 3.0)
		draw_circle(pts[0], 2.5, Color("ff5a5a"))
	draw_circle(o + Balance.CORE_POS * k, 3.5, Color("5ad2ff"))
	text(self, Vector2(r.get_center().x, r.end.y + 10), Balance.map_name(), 8, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_pause_backdrop() -> void:
	var scr: String = game.menu_screen()
	if scr == "title":
		draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0.09, 0.07, 0.09, 0.95))
		return
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.78))
	if scr == "pause":
		Ornate.ribbon(self, Vector2(154, 80), 170, 26, ACCENT)
		Ornate.shadow_text(self, Vector2(154, 87), "PAUSED", 18, Ornate.pal()["title"], HORIZONTAL_ALIGNMENT_CENTER)
		Ornate.frame(self, Rect2(28, 96, 252, 106), Color(0, 0, 0, 0), 1, anim, [], 0.7)
		_draw_run_info(Rect2(300, 60, 320, 270))
		_draw_damage(Rect2(28, 212, 252, 118), 8)


## 0.19: damage dealt this run by source, biggest first: each row's total and its share of all
## damage. Towers of one kind share a row; augments that deal damage themselves get their own.
## reveal = rows shown so far (the end screen deals them in and counts them up).
func _draw_damage(r: Rect2, max_rows: int, reveal: float = 999.0) -> void:
	_panel(r, EDGE, 2)
	Ornate.shadow_text(self, r.position + Vector2(8, 14), "DAMAGE DEALT", 9, ACCENT)
	var rows: Array[Dictionary] = game.damage_rows()
	var total: float = game.damage_total()
	text(self, r.position + Vector2(r.size.x - 8, 14), "%s total" % Hud.thousands(total), 7, DIM, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
	Ornate.divider(self, Vector2(r.get_center().x, r.position.y + 20), r.size.x - 30)
	var y: float = r.position.y + 31.0
	if rows.is_empty():
		text(self, Vector2(r.position.x + 8, y), "No damage dealt yet", 7, DIM)
		return
	var shown: int = rows.size() if rows.size() <= max_rows else max_rows - 1
	var x0: float = r.position.x + 8.0
	var bar_x: float = r.position.x + 84.0
	var bar_w: float = maxf(20.0, r.size.x - 84.0 - 82.0)
	var x_tot: float = r.end.x - 40.0
	var x_pct: float = r.end.x - 8.0
	for i in shown:
		if float(i) >= reveal:
			return
		var row: Dictionary = rows[i]
		var k: float = clampf(reveal - i, 0.0, 1.0)
		var col: Color = row["color"]
		var share: float = float(row["share"])
		text(self, Vector2(x0, y), String(row["name"]), 7, col.lerp(TXT, 0.25), HORIZONTAL_ALIGNMENT_LEFT, bar_x - x0 - 3.0)
		draw_rect(Rect2(bar_x, y - 6.0, bar_w, 5.0), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(bar_x, y - 6.0, maxf(1.0, bar_w * share * k), 5.0), Color(col, 0.85))
		text(self, Vector2(x_tot, y), Hud.thousands(float(row["damage"]) * k), 7, TXT, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
		text(self, Vector2(x_pct, y), "%.1f%%" % (share * 100.0), 7, GOLD.lerp(TXT, 0.3), HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
		y += 11.0
	if shown < rows.size() and float(shown) < reveal:
		var rest: float = 0.0
		for j in range(shown, rows.size()):
			rest += float(rows[j]["damage"])
		text(self, Vector2(x0, y), "+%d more" % (rows.size() - shown), 7, DIM)
		text(self, Vector2(x_tot, y), Hud.thousands(rest), 7, DIM, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
		text(self, Vector2(x_pct, y), "%.1f%%" % (100.0 * rest / maxf(1.0, total)), 7, DIM, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)


## 12345.6 -> "12,346"
static func thousands(v: float) -> String:
	var s: String = str(int(round(v)))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


func _draw_run_info(r: Rect2) -> void:
	_panel(r, EDGE, 2)
	Ornate.shadow_text(self, r.position + Vector2(8, 14), "THIS RUN", 9, ACCENT)
	Ornate.divider(self, Vector2(r.get_center().x, r.position.y + 20), r.size.x - 30)
	text(self, r.position + Vector2(r.size.x - 8, 14), "%s %d   %dg   core %d" % ["endless" if game.endless else "wave", game.wave_index + 1, game.gold, ceili(game.core_hp)], 7, DIM, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
	var y: float = r.position.y + 30.0
	for tag: String in Balance.SETS.keys():
		var sd: Dictionary = Balance.SETS[tag]
		var n: int = game.aug.tag_count(tag)
		var tier: int = game.aug.set_tier(tag)
		var line: String = "%s %d" % [sd["name"], n]
		for i in (sd["tiers"] as Array).size():
			var td: Dictionary = sd["tiers"][i]
			line += "   [%d] %s" % [int(td["count"]), td["desc"]]
		text(self, Vector2(r.position.x + 8, y), line, 7, sd["color"] if tier > 0 else DIM)
		y += 11.0
	y += 4.0
	for id: String in game.aug.owned:
		if y > r.end.y - 8:
			text(self, Vector2(r.position.x + 8, y), "...", 7, DIM)
			break
		var a: Dictionary = Balance.AUGMENTS[id]
		var rc: Color = Balance.RARITIES[String(a["rarity"])]["color"]
		text(self, Vector2(r.position.x + 8, y), String(a["name"]), 7, rc)
		_wrapped(Vector2(r.position.x + 92, y), String(a["desc"]), r.size.x - 100, 7, DIM, 1)
		y += 11.0


func _draw_menu() -> void:
	var scr: String = game.menu_screen()
	if scr == "":
		return
	if scr == "title":
		return   # 0.35: the title draws its own pixel buttons
	var items: Array[Dictionary] = game.menu_items()
	if scr == "settings" and game.state == Game.State.TITLE:
		# 0.35: from the title, settings sit on the Trail-sign panel under the ribbon like the other menus
		UiKit.nine(self, "panel", Rect2(144, 64, 352, items.size() * 17 + 18))
		UiKit.banner(self, Vector2(320, 50), 170, "SETTINGS", 14)
	elif scr == "controls" and game.state == Game.State.TITLE:
		UiKit.nine(self, "panel", Rect2(28, 26, 584, ((items.size() + 1) / 2) * 15.0 + 34))
		text(self, Vector2(320, 40), "CONTROLS  -  Enter: rebind (then press a key, Esc cancels).  Controller buttons are fixed.", 8, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	elif scr == "settings" and _ornate():
		Ornate.frame(self, Rect2(148, 66, 344, items.size() * 17 + 14), Color(0, 0, 0, 0), 2, anim, [], 0.85)
		Ornate.ribbon(self, Vector2(320, 52), 160, 22, ACCENT)
		Ornate.shadow_text(self, Vector2(320, 58), "SETTINGS", 16, Ornate.pal()["title"], HORIZONTAL_ALIGNMENT_CENTER)
	elif scr == "settings":
		text(self, Vector2(320, 58), "SETTINGS", 16, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	elif scr == "controls":
		text(self, Vector2(320, 40), "CONTROLS  -  Enter: rebind (then press a key, Esc cancels).  Controller buttons are fixed.", 8, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	for i in items.size():
		var r: Rect2 = menu_item_rect(i, items.size())
		var sel: bool = i == game.menu_index
		var it: Dictionary = items[i]
		if sel and _ornate():
			Ornate.button(self, r, ACCENT, true)
		elif sel:
			draw_rect(r, Color(ACCENT, 0.22))
			draw_rect(r, Color(ACCENT, 0.8), false, 1.0)
		var size: int = 7 if scr == "controls" else 9
		var ty: float = r.position.y + r.size.y - 4.0
		if scr == "title" and String(it["id"]) in ["continue", "stand_continue"]:
			# 0.19: the save info gets its own line under the label instead of overlapping it
			text(self, Vector2(r.position.x + 6, r.position.y + 12), String(it["label"]), size, TXT if sel else DIM)
			text(self, Vector2(r.position.x + 6, r.position.y + 23), String(it["value"]), 7, GOLD if sel else Color(DIM, 0.9))
			continue
		text(self, Vector2(r.position.x + 6, ty), String(it["label"]), size, TXT if sel else DIM)
		var val: String = String(it["value"])
		if val != "":
			var vc: Color = GOLD if sel else Color(DIM, 0.9)
			if scr == "settings" and (it["id"] in ["volume", "music_volume", "sfx_volume"]):
				val = "<  %s  >" % val
			text(self, Vector2(r.end.x - 6, ty), val, size - 1 if scr != "controls" else size, vc, HORIZONTAL_ALIGNMENT_RIGHT, -1.0)
	if scr == "controls":
		if Settings.rebind_note != "":
			text(self, Vector2(320, 336), Settings.rebind_note, 7, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		text(self, Vector2(320, 350), "Pad: stick/d-pad move, A jump/place, B/X/RT dash, X/Y/R3 upgrade, LT target, B sell, LB/RB towers, Back starts, Start pauses.", 7, DIM, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ end screen
## 0.15: the two end-screen buttons (run again, title). 0.19: on a Normal victory they are
## Continue to Endless and End Run.
func end_button_rect(i: int) -> Rect2:
	return Rect2(172 + i * 154, 300, 142, 18)


## 0.15: the run summary. Stats come in one by one and count up, augments show as chips in
## their set colours, and two buttons (also R / Enter and Esc).
## 0.19: the damage breakdown sits beside the stats; Endless runs show how far they got.
func _draw_end() -> void:
	var won: bool = game.state == Game.State.VICTORY
	var t: float = game.end_t
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.72 * clampf(t / 0.3, 0.0, 1.0)))
	var drop: float = (1.0 - (1.0 - pow(1.0 - clampf(t / 0.35, 0.0, 1.0), 3.0))) * -60.0
	var head_col: Color = Color("8cf06b") if won else Color("ff5a5a")
	Ornate.ribbon(self, Vector2(320, 44 + drop), 260, 34, head_col)
	var head: String = "VICTORY" if won else "DEFEAT"
	if game.stand_on() and game.stand.waves_mode() and not won and game.stand.results.size() >= game.normal_waves():
		head = "%d / %d" % [game.stand.trophies, game.normal_waves()]   # 0.43: a finished run shows its score
		head_col = Color("ffd84a")
	Ornate.shadow_text(self, Vector2(320, 56 + drop), head, 32, head_col, HORIZONTAL_ALIGNMENT_CENTER)
	var sub: String
	if won:
		sub = "The core held through all %d waves of %s." % [game.normal_waves(), Balance.map_name()]
	elif game.endless:
		var past: int = game.wave_index - game.normal_waves()
		sub = "The core fell in Endless wave %d. Highest wave cleared: %d (%d past Normal)." % [game.wave_index + 1, game.wave_index, past]
	else:
		sub = "The core has fallen in wave %d of %d." % [game.wave_index + 1, game.normal_waves()]
	if game.stand_on() and game.stand.waves_mode():
		# 0.43: the run ends after wave 10; the score is the trophy count
		sub = "%d of %d trophies on %s." % [game.stand.trophies, game.normal_waves(), Balance.map_name()]
		if won:
			sub = "All %d waves held on %s. Every trophy is yours." % [game.normal_waves(), Balance.map_name()]
		game.stand.draw_trophies(self, Vector2(320 - 6.0 * 1.6 * (game.normal_waves() - 1), 74 + drop), 1.6)
	text(self, Vector2(320, 84), sub, 9, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	var left: Rect2 = Rect2(24, 94, 300, 198)
	_panel(left, EDGE, 2)
	var s: Dictionary = game.stats
	# label, value, suffix ("time" = shown as m:ss)
	var rows: Array[Array] = [
		["Run time", int(game.run_time), "time"],
		["Core left", ceili(maxf(0.0, game.core_hp)), "/ %d" % int(game.core_max())],
		["Foes defeated", int(s["kills"]), "elites %d" % int(s["elites"])],
		["Specials fired", int(s["specials"]), "marks cashed %d" % int(s["marks_cashed"])],
		["Gold earned", int(s["gold_earned"]), "upgrades bought %d" % int(s["upgrades_bought"])],
		["Times knocked out", int(s["ko"]), ""],
	]
	if game.endless:
		rows.insert(0, ["Highest wave", game.wave_index, "cleared (Normal ends at %d)" % game.normal_waves()])
	var shown_rows: int = 0
	for i in rows.size():
		var start: float = 0.35 + i * 0.16
		if t < start:
			break
		shown_rows += 1
		var k: float = clampf((t - start) / 0.45, 0.0, 1.0)
		var v: int = int(round(float(rows[i][1]) * (1.0 - pow(1.0 - k, 2.0))))
		var vs: String = "%d:%02d" % [v / 60, v % 60] if String(rows[i][2]) == "time" else str(v)
		var extra: String = "" if String(rows[i][2]) == "time" else String(rows[i][2])
		var y: float = left.position.y + 16 + i * 13
		text(self, Vector2(130, y), String(rows[i][0]), 8, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		text(self, Vector2(138, y), vs, 8, TXT if k < 1.0 else GOLD.lerp(TXT, 0.4))
		if extra != "":
			text(self, Vector2(143 + text_width(vs, 8), y), extra, 7, DIM)
	if shown_rows > _end_counted:
		if _end_counted >= 0:
			Sfx.play("ui_click", 1.0 + shown_rows * 0.05, 0.0)
		_end_counted = shown_rows
	if t < 0.1:
		_end_counted = 0
	# augments as chips, coloured by set
	if t > 0.35 + rows.size() * 0.16:
		var x: float = left.position.x + 10.0
		var y2: float = left.position.y + 16 + rows.size() * 13.0 - 4.0
		var shown: int = 0
		for id: String in game.aug.owned:
			var a: Dictionary = Balance.AUGMENTS[id]
			var col: Color = Balance.SETS.get(String(a.get("tag", "")), {}).get("color", Balance.RARITIES[String(a["rarity"])]["color"])
			var nm: String = String(a["name"])
			var cw: float = text_width(nm, 7) + 8.0
			if x + cw > left.end.x - 8.0:
				x = left.position.x + 10.0
				y2 += 13.0
			if y2 > left.end.y - 22.0:
				text(self, Vector2(x, y2 + 9), "+%d more" % (game.aug.owned.size() - shown), 7, DIM)
				break
			var cr: Rect2 = Rect2(x, y2, cw, 11)
			draw_rect(cr, Color(col, 0.16))
			draw_rect(cr, Color(col, 0.75), false, 1.0)
			text(self, Vector2(x + 4, y2 + 9), nm, 7, col.lerp(TXT, 0.35))
			x += cw + 3.0
			shown += 1
		if game.aug.owned.is_empty():
			text(self, Vector2(left.get_center().x, y2 + 9), "No augments", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER, -1.0)
	# damage breakdown, rows dealt in one by one after the stats
	if t > 0.3:
		_draw_damage(Rect2(332, 94, 284, 198), 14, (t - 0.3) / 0.12)
	if t > 0.8:
		var labels: Array[String] = ["Run again  (R)", "Title  (Esc)"]
		if game.victory_offer:
			labels = ["Continue to Endless  (Enter)", "press again to end" if game.confirm_id == "end_run" else "End Run  (Esc)"]
			text(self, Vector2(320, 334), "Endless keeps your towers, upgrades, augments, gold and core. Waves never stop getting harder.", 7, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		for i in 2:
			var br: Rect2 = end_button_rect(i)
			var hot: bool = br.has_point(get_local_mouse_position())
			br.position += _press_off(br)
			Ornate.button(self, br, (ENDLESS_COL if game.victory_offer else ACCENT) if i == 0 else GOLD, hot, i == 0)
			text(self, br.position + Vector2(0, 13), labels[i], 9, Color.WHITE if hot or i == 0 else TXT, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)


# ------------------------------------------------------------ debug overlay (F3)
func _draw_debug() -> void:
	var r: Rect2 = Rect2(4, 50, 210, 22 + game.towers.size() * 10 + 40)
	draw_rect(r, Color(0, 0, 0, 0.7))
	var now: float = game.run_time
	text(self, r.position + Vector2(5, 10), "DEBUG  fps %d  foes %d  bolts %d  shells %d" % [Engine.get_frames_per_second(), game.enemies.size(), game.bolts.size(), game.shells.size()], 7, Color("9ff0ff"))
	var y: float = r.position.y + 21.0
	var total: float = 0.0
	for t: Tower in game.towers:
		var d: float = t.dps(now)
		total += d
		text(self, Vector2(r.position.x + 5, y), "%s@%d,%d %d-%d-%d" % [t.def["name"], int(t.home.x), int(t.home.y), t.lvl(0), t.lvl(1), t.lvl(2)], 7, t.color())
		text(self, Vector2(r.position.x + 110, y), "%5.1f dps  %6d total" % [d, int(t.total_damage)], 7, TXT)
		y += 10.0
	var pd: float = game.aug.dps(now)
	text(self, Vector2(r.position.x + 5, y), "Runner (augments)", 7, Color("9ff0ff"))
	text(self, Vector2(r.position.x + 110, y), "%5.1f dps  %6d total" % [pd, int(game.aug.total_damage)], 7, TXT)
	y += 10.0
	text(self, Vector2(r.position.x + 5, y), "All towers %.1f dps (last 5s)" % total, 7, GOLD)
	y += 10.0
	text(self, Vector2(r.position.x + 5, y), "pools: enemy %d new / %d reused, bolt %d / %d" % [int(game.pool_created["enemy"]), int(game.pool_reused["enemy"]), int(game.pool_created["bolt"]), int(game.pool_reused["bolt"])], 7, DIM)
