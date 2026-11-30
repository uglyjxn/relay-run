class_name Hud
extends Control
## HUD and full-screen overlays (controls, draft, pause, victory, defeat).
## Everything is drawn in the 640x360 base resolution.

var game: Game
var anim: float = 0.0

const BG := Color(0.11, 0.09, 0.11, 0.92)
const PANEL := Color("2a2128")
const EDGE := Color("6e5856")
const TXT := Color("faece0")
const DIM := Color("b09a94")
const ACCENT := Color("3ec1d3")


static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font: Font = ThemeDB.fallback_font
	var w: float = width
	var p: Vector2 = pos
	if align == HORIZONTAL_ALIGNMENT_CENTER and width < 0.0:
		w = 640.0
		p.x -= 320.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and width < 0.0:
		w = 400.0
		p.x -= 400.0
	ci.draw_string(font, p, s, align, w, size, col)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	anim += delta
	queue_redraw()


# ------------------------------------------------------------ layout helpers
func build_card_rect(i: int) -> Rect2:
	return Rect2(8 + i * 112, 316, 106, 40)


func draft_card_rect(i: int) -> Rect2:
	return Rect2(40 + i * 192, 110, 176, 150)


func _panel(r: Rect2, edge: Color = EDGE) -> void:
	draw_rect(r, PANEL)
	draw_rect(r, edge, false, 1.0)


func _draw() -> void:
	match game.state:
		Game.State.TITLE:
			_draw_title()
			return
		Game.State.VICTORY, Game.State.DEFEAT:
			_draw_top_bar()
			_draw_end()
			return
	_draw_top_bar()
	if game.state == Game.State.BUILD:
		_draw_build_bar()
	else:
		_draw_wave_bar()
	_draw_banner()
	if game.player.ko_t > 0.0 and game.state == Game.State.WAVE:
		text(self, Vector2(320, 150), "KNOCKED OUT", 16, Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER)
		text(self, Vector2(320, 166), "back in %.1fs  (core took damage)" % game.player.ko_t, 8, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	if game.player.hurt_flash > 0.0:
		var a: float = game.player.hurt_flash * 1.2
		draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(1, 0, 0, a * 0.25))
	if game.state == Game.State.DRAFT:
		_draw_draft()
	if game.state == Game.State.AUGMENT:
		_draw_augment_pick()
	if game.paused:
		_draw_pause()


func _draw_top_bar() -> void:
	draw_rect(Rect2(0, 0, 640, 22), BG)
	draw_line(Vector2(0, 22), Vector2(640, 22), EDGE)
	var w: int = mini(game.wave_index + 1, Balance.WAVES.size())
	text(self, Vector2(6, 15), "WAVE %d/%d" % [w, Balance.WAVES.size()], 10, TXT)
	# core hp
	text(self, Vector2(84, 15), "CORE", 8, DIM)
	var k: float = clampf(game.core_hp / Balance.CORE_HP, 0.0, 1.0)
	draw_rect(Rect2(110, 7, 90, 9), Color(0, 0, 0, 0.8))
	var cc: Color = ACCENT if k > 0.35 else Color("ff5a5a")
	if game.core_flash > 0.0:
		cc = Color.WHITE
	draw_rect(Rect2(111, 8, 88 * k, 7), cc)
	text(self, Vector2(155, 15), str(ceili(game.core_hp)), 7, Color.BLACK if k > 0.5 else TXT, HORIZONTAL_ALIGNMENT_CENTER)
	# hearts
	for i in game.player.max_hp:
		Art.draw_sprite(self, "heart" if i < game.player.hp else "heart_empty", Vector2(214 + i * 9, 11))
	# dash
	var dk: float = 1.0 - game.player.dash_cd / float(Balance.PLAYER["dash_cooldown"])
	text(self, Vector2(262, 15), "DASH", 7, TXT if dk >= 1.0 else DIM)
	draw_rect(Rect2(284, 9, 24, 5), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(284, 9, 24 * dk, 5), ACCENT if dk >= 1.0 else DIM)
	# augment, upgrades and their live state
	var x: float = 316.0
	if game.aug.id != "":
		var al: String = game.aug.display_name()
		var st: String = game.aug.status_text()
		if st != "":
			al += " " + st
		var aw: float = ThemeDB.fallback_font.get_string_size(al, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		draw_rect(Rect2(x, 5, aw + 6, 12), Color(0.1, 0.3, 0.35, 0.9))
		text(self, Vector2(x + 3, 14), al, 7, Color("9ff0ff"))
		x += aw + 10
	for id: String in game.upgrades:
		var u: Dictionary = Balance.UPGRADES[id]
		var label: String = String(u["name"])
		var col: Color = Color("c8b8ff")
		match id:
			"dead_run":
				if game.dead_run_charged:
					label += " READY"
					col = Color("ffd84a")
				else:
					label += " %d%%" % int(100.0 * game.outside_time / float(u["time"]))
			"long_haul":
				label += " +%d%%" % int(100.0 * game.long_haul_bonus())
			"return_trip":
				if game.trip_anchor != null:
					label += " %d/2" % game.trip_others.size()
		var tw: float = ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		if x + tw + 6 > 636:
			text(self, Vector2(x, 15), "...", 7, DIM)
			break
		draw_rect(Rect2(x, 5, tw + 6, 12), Color(0.2, 0.16, 0.3, 0.8))
		text(self, Vector2(x + 3, 14), label, 7, col)
		x += tw + 10


func _draw_build_bar() -> void:
	draw_rect(Rect2(0, 312, 640, 48), BG)
	draw_line(Vector2(0, 312), Vector2(640, 312), EDGE)
	for i in Balance.TOWER_ORDER.size():
		var kind: String = Balance.TOWER_ORDER[i]
		var d: Dictionary = Balance.TOWERS[kind]
		var r: Rect2 = build_card_rect(i)
		var sel: bool = game.selected_kind == kind
		_panel(r, d["color"] if sel else EDGE)
		if sel:
			draw_rect(r.grow(-1), Color(d["color"], 0.12))
		Art.draw_sprite(self, kind, r.position + Vector2(12, 20), false, false, Color.WHITE, 1.0)
		text(self, r.position + Vector2(26, 11), "%d %s" % [i + 1, d["name"]], 8, d["color"])
		text(self, r.position + Vector2(26, 21), "special cd %ds" % int(d["special_cd"]), 7, DIM)
		text(self, r.position + Vector2(26, 31), _short_blurb(kind), 7, DIM)
	var info: Rect2 = Rect2(458, 316, 176, 40)
	_panel(info)
	text(self, info.position + Vector2(6, 11), "Towers %d/%d" % [game.towers.size(), Balance.MAX_TOWERS], 8, TXT)
	text(self, info.position + Vector2(6, 22), "L-click spot: place / drag to move", 7, DIM)
	text(self, info.position + Vector2(6, 31), "R-click: remove", 7, DIM)
	var blink: float = 0.6 + 0.4 * sin(anim * 4.0)
	var start_col: Color = Color(ACCENT, blink) if not game.towers.is_empty() else DIM
	text(self, Vector2(320, 37), "BUILD PHASE  -  press ENTER to start wave %d: %s" % [game.wave_index + 1, Balance.WAVES[game.wave_index]["name"]], 9, start_col, HORIZONTAL_ALIGNMENT_CENTER)
	if game.hover_spot >= 0:
		var p: Vector2 = Balance.BUILD_SPOTS[game.hover_spot]
		var tags: Array[String] = []
		if p.distance_to(Balance.CORE_POS) <= Balance.NEAR_CORE_DIST:
			tags.append("near core")
		if Game.distance_to_lanes(p) <= Balance.LANE_SIDE_DIST:
			tags.append("lane side")
		if not tags.is_empty():
			text(self, p + Vector2(0, -16), ", ".join(tags), 8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)


func _short_blurb(kind: String) -> String:
	match kind:
		"ballista": return "volley: pierce"
		"bell": return "mark: x2.5 hit"
		"mortar": return "bombard 3 groups"
		"coil": return "chain near you"
	return ""


func _draw_wave_bar() -> void:
	draw_rect(Rect2(0, 340, 640, 20), BG)
	draw_line(Vector2(0, 340), Vector2(640, 340), EDGE)
	var x: float = 6.0
	for t: Tower in game.towers:
		var c: Color = t.color()
		var r: Rect2 = Rect2(x, 343, 120, 14)
		draw_rect(r, Color(0, 0, 0, 0.6))
		if t.is_ready():
			draw_rect(r, Color(c, 0.35 + 0.15 * sin(anim * 5.0)))
			text(self, r.position + Vector2(4, 10), "%s  READY" % t.def["name"], 7, Color.WHITE)
		else:
			var k: float = 1.0 - t.cooldown / maxf(0.01, t.cooldown_total)
			draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color(c, 0.3))
			text(self, r.position + Vector2(4, 10), "%s  %.1fs" % [t.def["name"], t.cooldown], 7, DIM)
		draw_rect(r, Color(c, 0.8), false, 1.0)
		x += 126.0
	var remaining: int = game.enemies.size() + game.spawn_queue.size()
	text(self, Vector2(634, 353), "foes left %d" % remaining, 8, DIM, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_banner() -> void:
	if game.banner_t <= 0.0:
		return
	var a: float = clampf(game.banner_t, 0.0, 1.0)
	draw_rect(Rect2(0, 52, 640, 30), Color(0, 0, 0, 0.55 * a))
	text(self, Vector2(320, 72), game.banner_text, 16, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_augment_pick() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.7))
	text(self, Vector2(320, 70), "CHOOSE A STARTING AUGMENT", 16, Color("9ff0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 92), "It lasts the whole run  (1 / 2 / 3 or click)", 9, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	for i in game.augment_options.size():
		var a: Dictionary = Balance.AUGMENTS[game.augment_options[i]]
		var r: Rect2 = draft_card_rect(i)
		var hover: bool = r.has_point(game.get_global_mouse_position())
		_panel(r, Color("9ff0ff") if hover else EDGE)
		text(self, r.position + Vector2(8, 16), str(i + 1), 10, DIM)
		text(self, r.position + Vector2(r.size.x * 0.5, 34), String(a["name"]), 12, Color("9ff0ff"), HORIZONTAL_ALIGNMENT_CENTER)
		_wrapped(r.position + Vector2(10, 56), String(a["desc"]), r.size.x - 20, 8, TXT)
	text(self, Vector2(320, 290), "Augments add a little damage of your own. Towers still do the heavy lifting.", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_draft() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.65))
	text(self, Vector2(320, 70), "WAVE %d CLEARED" % game.wave_index, 16, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 92), "Pick one upgrade  (1 / 2 / 3 or click)", 9, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	for i in game.draft_options.size():
		var id: String = game.draft_options[i]
		var u: Dictionary = Balance.UPGRADES[id]
		var r: Rect2 = draft_card_rect(i)
		var hover: bool = r.has_point(game.get_global_mouse_position())
		_panel(r, Color("c8b8ff") if hover else EDGE)
		text(self, r.position + Vector2(8, 16), str(i + 1), 10, DIM)
		text(self, r.position + Vector2(r.size.x * 0.5, 34), String(u["name"]), 12, Color("c8b8ff"), HORIZONTAL_ALIGNMENT_CENTER)
		_wrapped(r.position + Vector2(10, 56), String(u["desc"]), r.size.x - 20, 8, TXT)
	text(self, Vector2(320, 290), "You can rearrange all towers after picking.", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _wrapped(pos: Vector2, s: String, width: float, size: int, col: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var words: PackedStringArray = s.split(" ")
	var line: String = ""
	var y: float = pos.y
	for wd: String in words:
		var trial: String = wd if line == "" else line + " " + wd
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			text(self, Vector2(pos.x, y), line, size, col)
			y += size + 4
			line = wd
		else:
			line = trial
	if line != "":
		text(self, Vector2(pos.x, y), line, size, col)


func _controls_block(top: float) -> void:
	var rows: Array = [
		["WASD / Arrows", "move"],
		["Space / Shift", "dash (brief invulnerability)"],
		["Walk INTO a zone", "fire that tower's special (if READY)"],
		["Stay inside", "nothing - step out and back in to fire again"],
		["Build: 1-4 / L-click", "choose tower, place on a marked spot"],
		["Build: drag / R-click", "move or remove a tower (max 3)"],
		["Enter", "start the next wave"],
		["Esc", "pause (R restarts from pause)    M: mute"],
	]
	for i in rows.size():
		text(self, Vector2(300, top + i * 13), rows[i][0], 8, ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
		text(self, Vector2(312, top + i * 13), rows[i][1], 8, TXT)


func _draw_title() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0.09, 0.07, 0.09, 0.82))
	text(self, Vector2(320, 62), "RELAY RUN", 32, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 82), "Place towers, plan a route, run it under pressure.", 9, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var title_art: Array[String] = ["player", "ballista", "bell", "mortar", "coil", "hunter"]
	for i in title_art.size():
		var key: String = title_art[i]
		Art.draw_sprite(self, key, Vector2(180 + i * 56, 114), false, key == "hunter", Color.WHITE, 2.0)
	_controls_block(146)
	text(self, Vector2(320, 262), "Defend the core for six waves. Lane foes attack the core, Hunters chase you,", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 274), "armoured Heavies shrug off basic shots: hit them with specials (marked = x2.5).", 8, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var blink: float = 0.55 + 0.45 * sin(anim * 4.0)
	text(self, Vector2(320, 310), "press ENTER or click to begin", 11, Color(1, 1, 1, blink), HORIZONTAL_ALIGNMENT_CENTER)


func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.75))
	text(self, Vector2(320, 110), "PAUSED", 20, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	_controls_block(140)
	text(self, Vector2(320, 260), "Esc: resume     R: restart run", 9, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_end() -> void:
	var won: bool = game.state == Game.State.VICTORY
	draw_rect(Rect2(Vector2.ZERO, Balance.ARENA), Color(0, 0, 0, 0.72))
	text(self, Vector2(320, 100), "VICTORY" if won else "DEFEAT", 32, Color("8cf06b") if won else Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER)
	text(self, Vector2(320, 120), "The core held through all six waves." if won else "The core has fallen in wave %d." % (game.wave_index + 1), 9, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	var s: Dictionary = game.stats
	var mins: int = int(game.run_time) / 60
	var secs: int = int(game.run_time) % 60
	var lines: Array[String] = [
		"Run time  %d:%02d" % [mins, secs],
		"Core left  %d / %d" % [ceili(maxf(0.0, game.core_hp)), int(Balance.CORE_HP)],
		"Foes defeated  %d" % int(s["kills"]),
		"Specials fired  %d    marks cashed  %d" % [int(s["specials"]), int(s["marks_cashed"])],
		"Times knocked out  %d" % int(s["ko"]),
	]
	var ups: Array[String] = []
	for id: String in game.upgrades:
		ups.append(String(Balance.UPGRADES[id]["name"]))
	lines.append("Upgrades: " + (", ".join(ups) if not ups.is_empty() else "none"))
	for i in lines.size():
		text(self, Vector2(320, 150 + i * 14), lines[i], 9, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if game.end_t > 0.8:
		var blink: float = 0.55 + 0.45 * sin(anim * 4.0)
		text(self, Vector2(320, 270), "press R or ENTER to run again", 11, Color(1, 1, 1, blink), HORIZONTAL_ALIGNMENT_CENTER)
