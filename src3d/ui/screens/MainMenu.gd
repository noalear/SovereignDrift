## SD2MainMenu -- the title screen.  Key art with a slow drift, the logo,
## a column of rows on the left and one page of detail on the right:
## skirmish setup, saved games, the campaign.  Everything works from the
## mouse, the keyboard or a gamepad (up/down, left/right on a picker,
## accept, cancel goes back to the column).
##
## It calls Game.start() itself; the UI module frees it when a match starts.
class_name SD2MainMenu
extends Control

const KEYART := "res://assets/menu/keyart.jpg"
const LOGO := "res://assets/menu/logo.png"
const RU_CHOICES := [1000, 1500, 3000, 6000]
const RACE_COLORS := {"solborn": Color(0.35, 0.68, 1.0), "skethra": Color(1.0, 0.36, 0.3), "ephyri": Color(0.3, 0.95, 0.66)}

## Skirmish setup, remembered between visits.
var setup := {"map": "crossing", "enemies": 1, "difficulty": 1, "fleet": 1, "race": "solborn", "ru": 1500, "tech": 0}
## What each difficulty means, in the fleet module's own terms.
const DIFFICULTY_NOTES := [
	"Easy: the enemy builds slowly and attacks late. A good first game.",
	"Normal: a fair fight that an attentive new commander should win.",
	"Hard: the enemy mines as well as you do, and is richer. Expect to lose ships.",
]
const TECH_CHOICES := ["Nothing researched", "Tier 1 researched", "Tier 2 researched", "Tier 3 researched", "Everything researched"]
var page := ""
var bridge: SD2UIBridge
var _art: Texture2D
var _logo: Texture2D
var _t := 0.0
var _intro := 0.0
var _column: VBoxContainer
var _page_box: PanelContainer
var _page: VBoxContainer
var _rows := {}
var _hints: HBoxContainer
var _map_view: MapPreview
var _map_text: Label
var _race_text: Label
var _enemy_pick: Picker
var _settings: SD2SettingsScreen
var _mouse := Vector2(0.5, 0.5)


## One line of setup: a name and a value you step through.
class Picker:
	extends Button
	signal picked(index: int)
	var values: Array = []
	var index := 0
	var caption := ""

	func _init(cap: String, vals: Array, at: int) -> void:
		caption = cap
		values = vals
		index = clampi(at, 0, maxi(vals.size() - 1, 0))
		theme_type_variation = "FlatButton"
		custom_minimum_size = Vector2(0, 46)
		focus_mode = Control.FOCUS_ALL
		SD2UI.wire_sounds(self)

	func set_values(vals: Array, at: int) -> void:
		values = vals
		index = clampi(at, 0, maxi(vals.size() - 1, 0))
		queue_redraw()

	func step(dir: int) -> void:
		if values.size() < 2:
			return
		index = posmod(index + dir, values.size())
		SD2UI.sound("ui_tick", 0.5)
		picked.emit(index)
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			step(-1 if ev.position.x < size.x * 0.62 and ev.position.x > size.x * 0.4 else 1)
			accept_event()
		elif ev.is_action_pressed("ui_left", true):
			step(-1)
			accept_event()
		elif ev.is_action_pressed("ui_right", true) or ev.is_action_pressed("ui_accept"):
			step(1)
			accept_event()

	func _draw() -> void:
		var lit := has_focus() or is_hovered()
		var f := SD2UI.font("caps")
		draw_string(f, Vector2(16, size.y * 0.5 + 6), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.4, SD2UI.SIZE_SMALL + 1, SD2UI.INK if lit else SD2UI.MUTE)
		var x0 := size.x * 0.42
		var x1 := size.x - 14.0
		var mid := size.y * 0.5
		var arrow := SD2UI.CYAN if lit else SD2UI.FAINT
		if values.size() > 1:
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + 9, mid - 7), Vector2(x0, mid), Vector2(x0 + 9, mid + 7)]), arrow)
			draw_colored_polygon(PackedVector2Array([Vector2(x1 - 9, mid - 7), Vector2(x1, mid), Vector2(x1 - 9, mid + 7)]), arrow)
		var text := str(values[index]) if index < values.size() else ""
		draw_string(SD2UI.font("label"), Vector2(x0 + 16, mid + 7), text, HORIZONTAL_ALIGNMENT_CENTER, x1 - x0 - 32, SD2UI.SIZE_LABEL, SD2UI.INK)


## A top-down sketch of a skirmish map: fields, your start, the enemy's.
class MapPreview:
	extends Control
	var map: Dictionary = {}
	var enemies := 1
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(250, 250)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_circle(c, r, Color(0.01, 0.03, 0.07, 0.85))
		for i in 3:
			draw_arc(c, r * (i + 1) / 3.0, 0, TAU, 64, Color(SD2UI.EDGE, 0.1 if i < 2 else 0.5), 1.0, true)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(SD2UI.EDGE, 0.08))
		draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(SD2UI.EDGE, 0.08))
		if map.is_empty():
			return
		var k := r / (float(map.get("bounds", 5000.0)) * 1.05)
		for f: Array in map.get("fields", []):
			var p := c + Vector2(f[0], f[2]) * k
			var rad := clampf(float(f[4]) * k, 4.0, 30.0)
			draw_circle(p, rad, Color(1.0, 0.75, 0.4, 0.12))
			var n := int(f[3])
			for j in n:
				var a := j * 2.399 + float(f[0])
				draw_circle(p + Vector2(cos(a), sin(a)) * rad * sqrt((j + 0.5) / n), 1.4, Color(1.0, 0.8, 0.5, 0.9))
		var home: Array = map.get("home", [0, 0, 0])
		_base(c + Vector2(home[0], home[2]) * k, SD2UI.GREEN, float(home[1]))
		var foes: Array = map.get("foes", [])
		for i in mini(enemies, foes.size()):
			_base(c + Vector2(foes[i][0], foes[i][2]) * k, SD2UI.RED, float(foes[i][1]))

	func _base(p: Vector2, col: Color, height: float) -> void:
		var pulse := 0.5 + 0.5 * sin(_t * 2.4)
		draw_arc(p, 9.0 + pulse * 4.0, 0, TAU, 24, Color(col, 0.5 - pulse * 0.35), 1.5, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(6, 0), p + Vector2(0, 7), p + Vector2(-6, 0)]), col)
		if absf(height) > 50.0:
			# a tick shows which way off the plane the start sits
			var up := height > 0.0
			draw_string(SD2UI.font("num"), p + Vector2(10, 5), ("+" if up else "-") + str(int(absf(height))), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.9))


func _init() -> void:
	name = "SD2MainMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	bridge = SD2UIBridge.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = SD2UI.theme()
	add_child(bridge)
	if ResourceLoader.exists(KEYART):
		_art = load(KEYART)
	if ResourceLoader.exists(LOGO):
		_logo = load(LOGO)
	_build()
	get_tree().paused = false
	get_viewport().size_changed.connect(_layout)
	_layout()
	_show_page("")
	_focus_first.call_deferred()


func _build() -> void:
	_column = SD2UI.vbox(2)
	add_child(_column)
	var saves := _saves()
	if not saves.is_empty():
		_add_row("continue", "Continue", "play", _continue)
	_add_row("campaign", "Campaign", "book", func(): _show_page("campaign"))
	if Game.get("drift") != null:
		_add_row("drift", "The Endless Drift", "hyperspace", func(): _show_page("drift"))
	_add_row("skirmish", "Skirmish", "attack", func(): _show_page("skirmish"))
	if Game.scenarios.has("onslaught"):
		_add_row("onslaught", "Onslaught", "warn", func(): _show_page("onslaught"))
	if SD2Tutorial.AVAILABLE:
		_add_row("tutorial", "Tutorial", "objective", func(): _show_page("tutorial"))
	_add_row("load", "Load game", "save", func(): _show_page("load"))
	_add_row("settings", "Settings", "gear", func(): _open_settings("Game"))
	_add_row("keys", "Controls", "keyboard", func(): _open_settings("Keys"))
	_add_row("quit", "Quit", "quit", func(): get_tree().quit())
	(_rows["load"] as Button).disabled = saves.is_empty()

	_page_box = SD2UI.panel()
	add_child(_page_box)
	_page = SD2UI.vbox(10)
	_page.custom_minimum_size.x = 730
	_page_box.add_child(_page)

	_hints = SD2UI.hbox(18)
	add_child(_hints)
	_fill_hints()


func _add_row(id: String, text: String, icon_id: String, on_press: Callable) -> void:
	var b := SD2UI.button("      " + text.to_upper(), on_press, "MenuRow")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 50)
	b.add_theme_font_size_override("font_size", 24)
	var ic := SD2IconRect.new(icon_id, 24, SD2UI.CYAN)
	ic.position = Vector2(20, 13)
	ic.size = Vector2(24, 24)
	b.add_child(ic)
	_column.add_child(b)
	_rows[id] = b


func _fill_hints() -> void:
	SD2UI.clear(_hints)
	for h: Array in [["ui_up", "Up / Down", "Choose"], ["ui_accept", "Enter", "Select"], ["ui_cancel", "Esc", "Back"]]:
		var row := SD2UI.hbox(6)
		var cap := SD2KeyCap.new()
		cap.text = ["D-pad", "A", "B"][["ui_up", "ui_accept", "ui_cancel"].find(h[0])] if SD2KeyCap.pad_mode else str(h[1])
		row.add_child(cap)
		row.add_child(SD2UI.label(str(h[2]), SD2UI.SIZE_SMALL, SD2UI.MUTE))
		_hints.add_child(row)


func _layout() -> void:
	var s := size
	var k := clampf(s.y / 1080.0, 0.6, 2.0)
	_column.scale = Vector2(k, k)
	_column.position = Vector2(70.0 * k, s.y * 0.355)
	_page_box.scale = Vector2(k, k)
	_page_box.size = Vector2(760, 0)
	_page_box.position = Vector2(s.x - (760.0 + 80.0) * k, s.y * 0.17)
	_page_box.custom_minimum_size = Vector2(760, 0)
	_hints.scale = Vector2(k, k)
	_hints.position = Vector2(70.0 * k, s.y - 54.0 * k)


func _focus_first() -> void:
	for id: String in ["continue", "campaign"]:
		if _rows.has(id) and not (_rows[id] as Button).disabled:
			(_rows[id] as Button).grab_focus()
			return


func _process(delta: float) -> void:
	_t += delta
	_intro = minf(_intro + delta * 1.4, 1.0)
	var vp := get_viewport()
	if vp != null and size.x > 0.0:
		_mouse = _mouse.lerp(vp.get_mouse_position() / size, clampf(delta * 2.0, 0.0, 1.0))
	_column.modulate.a = _intro
	queue_redraw()


func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.005, 0.01, 0.025))
	if _art != null:
		# cover-fit, a slow push in and a little parallax from the mouse
		var ts := _art.get_size()
		var zoom := maxf(s.x / ts.x, s.y / ts.y) * (1.06 + 0.02 * sin(_t * 0.05))
		var drift := Vector2(sin(_t * 0.031), cos(_t * 0.023)) * 10.0 + (_mouse - Vector2(0.5, 0.5)) * -18.0
		var dst := Rect2((s - ts * zoom) * 0.5 + drift, ts * zoom)
		draw_texture_rect(_art, dst, false, Color(1, 1, 1, _intro))
	# the left third goes dark for the column, the bottom for the hints
	var steps := 24
	for i in steps:
		var x := s.x * 0.62 * i / steps
		draw_rect(Rect2(x, 0, s.x * 0.62 / steps + 1.0, s.y), Color(0.0, 0.012, 0.03, 0.78 * pow(1.0 - float(i) / steps, 1.5)))
	for i in 12:
		draw_rect(Rect2(0, s.y - (12 - i) * 14.0, s.x, 14.0), Color(0, 0.01, 0.025, 0.07 * i))
	if not page.is_empty():
		draw_rect(Rect2(s.x * 0.5, 0, s.x * 0.5, s.y), Color(0.0, 0.01, 0.03, 0.35))
	var k := clampf(s.y / 1080.0, 0.6, 2.0)
	var at := Vector2(70.0 * k, s.y * 0.13)
	var f := SD2UI.font("head")
	if _logo != null:
		var ls := _logo.get_size()
		var w := 600.0 * k
		var h := w * ls.y / ls.x
		draw_texture_rect(_logo, Rect2(at, Vector2(w, h)), false, Color(1, 1, 1, _intro))
		# the numeral, struck in the same cold light as the logo
		var two := Vector2(at.x + w + 8.0 * k, at.y + h * 0.5 + 34.0 * k)
		draw_string(f, two + Vector2(2, 3) * k, "II", HORIZONTAL_ALIGNMENT_LEFT, -1, int(96 * k), Color(0, 0, 0, 0.7 * _intro))
		draw_string(f, two, "II", HORIZONTAL_ALIGNMENT_LEFT, -1, int(96 * k), Color(SD2UI.AMBER, _intro))
		draw_string(SD2UI.font("caps"), Vector2(at.x + 6.0 * k, at.y + h + 30.0 * k), "COMMAND THE FLEET.  HOLD THE DARK.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(18 * k), Color(SD2UI.DIM, 0.85 * _intro))
	else:
		draw_string(f, at + Vector2(0, 70 * k), "SOVEREIGN DRIFT II", HORIZONTAL_ALIGNMENT_LEFT, -1, int(64 * k), Color(SD2UI.INK, _intro))
	draw_string(SD2UI.font("body"), Vector2(s.x - 330.0 * k, s.y - 26.0 * k), "Sovereign Drift II  /  early build", HORIZONTAL_ALIGNMENT_RIGHT, 300.0 * k, int(14 * k), Color(SD2UI.MUTE, 0.8))


# ---------------------------------------------------------------------------
# Pages

func _show_page(which: String) -> void:
	page = which
	for id: String in _rows:
		(_rows[id] as Button).set_pressed_no_signal(false)
	SD2UI.clear(_page)
	_page_box.visible = not which.is_empty()
	_map_view = null
	match which:
		"skirmish":
			_page_skirmish()
		"campaign":
			_page_campaign()
		"tutorial":
			_page_tutorial()
		"drift":
			_page_drift()
		"onslaught":
			_page_onslaught()
		"load":
			_page_load()
	_fit_page.call_deferred()
	if not which.is_empty():
		_focus_page.call_deferred()


## Wrapped labels only know their height once they have a width.
func _fit_page() -> void:
	_page_box.size = Vector2(760, 0)
	await get_tree().process_frame
	if is_instance_valid(_page_box):
		_page_box.size = Vector2(760, 0)


func _focus_page() -> void:
	var c := SD2Screen.find_focusable(_page)
	if c != null:
		c.grab_focus()


func _title(text: String, sub: String) -> void:
	_page.add_child(SD2UI.heading(text.to_upper(), SD2UI.SIZE_TITLE - 4))
	if not sub.is_empty():
		_page.add_child(SD2UI.para(sub, SD2UI.SIZE_BODY, SD2UI.DIM))
	_page.add_child(SD2UI.hsep())


func _big_button(text: String, on_press: Callable) -> Button:
	var b := SD2UI.button(text.to_upper(), on_press)
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_font_override("font", SD2UI.font("caps"))
	return b


func _races() -> Array:
	var f: Node = Game.modules.get("fleet")
	if f != null and f.has_method("races_info"):
		return f.races_info()
	return [{"id": "solborn", "name": "Solborn", "blurb": "The people of Sol.", "passive": ""}]


func _page_skirmish() -> void:
	_title("Skirmish", "Your Mothership and a starter fleet against the computer. Mine, research, build, and break their Mothership before they break yours.")
	var cols := SD2UI.hbox(18)
	_page.add_child(cols)
	var left := SD2UI.vbox(4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)

	var map_ids: Array = SD2Skirmish.MAP_ORDER
	var map_names := map_ids.map(func(id): return str(SD2Skirmish.MAPS[id]["name"]))
	var mp := Picker.new("Map", map_names, map_ids.find(setup["map"]))
	mp.picked.connect(func(i):
		setup["map"] = map_ids[i]
		_sync_map())
	left.add_child(mp)

	_enemy_pick = Picker.new("Enemies", [], 0)
	_enemy_pick.picked.connect(func(i):
		setup["enemies"] = i + 1
		_sync_map())
	left.add_child(_enemy_pick)

	var dp := Picker.new("Difficulty", SD2Skirmish.DIFFICULTIES, int(setup["difficulty"]))
	left.add_child(dp)
	var dnote := SD2UI.para(_difficulty_note(int(setup["difficulty"])), SD2UI.SIZE_SMALL, SD2UI.MUTE)
	dnote.name = "DifficultyNote"
	var dwrap := MarginContainer.new()
	dwrap.add_theme_constant_override("margin_left", 16)
	dwrap.add_theme_constant_override("margin_bottom", 4)
	dwrap.add_child(dnote)
	left.add_child(dwrap)
	dp.picked.connect(func(i):
		setup["difficulty"] = i
		dnote.text = _difficulty_note(i))

	var races := _races()
	var race_ids := races.map(func(r): return str(r["id"]))
	var rp := Picker.new("Your people", races.map(func(r): return str(r["name"])), maxi(race_ids.find(setup["race"]), 0))
	rp.picked.connect(func(i):
		setup["race"] = race_ids[i]
		_sync_race())
	left.add_child(rp)

	var fp := Picker.new("Starting fleet", SD2Skirmish.FLEETS, int(setup["fleet"]))
	fp.picked.connect(func(i): setup["fleet"] = i)
	left.add_child(fp)

	var up := Picker.new("Resources", RU_CHOICES.map(func(v): return "%d RU" % v), maxi(RU_CHOICES.find(int(setup["ru"])), 0))
	up.picked.connect(func(i): setup["ru"] = RU_CHOICES[i])
	left.add_child(up)

	var tp := Picker.new("Technology", TECH_CHOICES, clampi(int(setup.get("tech", 0)), 0, TECH_CHOICES.size() - 1))
	tp.picked.connect(func(i): setup["tech"] = i)
	SD2Tooltip.attach(tp, {"title": "Technology", "body": "How much of the tree every side starts with. Start with nothing for a full game, or with everything to go straight to the big ships."})
	left.add_child(tp)

	_race_text = SD2UI.para("", SD2UI.SIZE_SMALL + 2, SD2UI.DIM)
	_race_text.custom_minimum_size = Vector2(0, 74)
	left.add_child(_race_text)

	var right := SD2UI.vbox(6)
	cols.add_child(right)
	_map_view = MapPreview.new()
	right.add_child(_map_view)
	_map_text = SD2UI.para("", SD2UI.SIZE_SMALL + 1, SD2UI.DIM)
	_map_text.custom_minimum_size = Vector2(250, 66)
	right.add_child(_map_text)

	var go := _big_button("Launch", _launch_skirmish)
	_page.add_child(go)
	_sync_map()
	_sync_race()


func _difficulty_note(i: int) -> String:
	return str(DIFFICULTY_NOTES[clampi(i, 0, DIFFICULTY_NOTES.size() - 1)])


func _sync_map() -> void:
	var map: Dictionary = SD2Skirmish.MAPS.get(setup["map"], {})
	var cap := int(map.get("max_enemies", 1))
	setup["enemies"] = clampi(int(setup["enemies"]), 1, cap)
	if _enemy_pick != null:
		var names := []
		for i in cap:
			names.append("%d commander%s" % [i + 1, "" if i == 0 else "s"])
		_enemy_pick.set_values(names, int(setup["enemies"]) - 1)
	if _map_view != null:
		_map_view.map = map
		_map_view.enemies = int(setup["enemies"])
	if _map_text != null:
		_map_text.text = str(map.get("desc", ""))


func _sync_race() -> void:
	if _race_text == null:
		return
	for r: Dictionary in _races():
		if str(r["id"]) == str(setup["race"]):
			var passive := str(r.get("passive", ""))
			_race_text.text = str(r.get("blurb", "")) + ("\n" + passive if not passive.is_empty() else "")
			_race_text.add_theme_color_override("font_color", (RACE_COLORS.get(r["id"], SD2UI.DIM) as Color).lerp(SD2UI.INK, 0.45))


func _launch_skirmish() -> void:
	SD2UI.sound("ui_confirm", 0.8)
	var opts := {"map": setup["map"], "enemies": int(setup["enemies"]), "difficulty": int(setup["difficulty"]), "fleet": int(setup["fleet"]),
		"race": setup["race"], "ru": float(setup["ru"])}
	if int(setup.get("tech", 0)) > 0:
		opts["fleet_tech"] = int(setup["tech"])
	_launch(func(): Game.start("skirmish", opts))


func _page_campaign() -> void:
	var story: Node = Game.modules.get("story")
	if story != null and story.has_method("has_campaign_screen") and bool(story.has_campaign_screen()):
		# the story thread's own campaign screen (briefings, storyboards) goes over the menu
		var scr: Node = story.open_campaign_screen()
		if scr != null:
			page = ""
			_page_box.visible = false
			if scr.get_parent() == null:
				add_child(scr)
			_column.visible = false
			scr.tree_exited.connect(_campaign_screen_gone, CONNECT_ONE_SHOT)
			return
	if story == null or not story.has_method("listing"):
		_title("Campaign", "The story of the Sovereign Fleet is being written. Until it lands, take a fleet into Skirmish.")
		_page.add_child(_big_button("Go to Skirmish", func(): _show_page("skirmish")))
		return
	var list: Array = story.listing()
	var won := 0
	for m: Dictionary in list:
		if bool(m.get("won", false)):
			won += 1
	var name_of := str(SD2Campaign.TITLE) if "TITLE" in SD2Campaign else "Campaign"
	_title(name_of, "A campaign in %d missions. Your fleet, your losses and your choices carry from each one to the next." % list.size())
	var next_id := str(story.next_id()) if story.has_method("next_id") else ""
	var go := _big_button("Begin the campaign" if won == 0 else ("Continue the campaign" if not next_id.is_empty() else "Play again from the start"), _campaign_next)
	_page.add_child(go)
	var rows := SD2UI.vbox(3)
	var act := -1
	for m: Dictionary in list:
		if int(m.get("act", 1)) != act:
			act = int(m.get("act", 1))
			rows.add_child(SD2UI.caption("Act %d   %s" % [act, str(m.get("act_title", ""))], SD2UI.AMBER, SD2UI.SIZE_SMALL))
		var mid := str(m.get("id", ""))
		var open := bool(m.get("unlocked", false))
		var done := bool(m.get("won", false))
		var b := SD2UI.button("", _show_mission.bind(mid), "FlatButton")
		b.custom_minimum_size = Vector2(0, 40)
		b.disabled = not open
		var row := SD2UI.hbox(10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mg := SD2UI.margin(8, row)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(mg)
		row.add_child(SD2IconRect.new("check" if done else ("objective" if open else "lock"), 20, SD2UI.GREEN if done else (SD2UI.CYAN if open else SD2UI.FAINT)))
		var num := SD2UI.number("%02d" % int(m.get("number", 0)), SD2UI.SIZE_SMALL + 1, SD2UI.MUTE)
		num.custom_minimum_size.x = 26
		row.add_child(num)
		var nm := SD2UI.label(str(m.get("title", mid)), SD2UI.SIZE_BODY, SD2UI.INK if open else SD2UI.MUTE, "label")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		row.add_child(nm)
		row.add_child(SD2UI.label(str(m.get("place", "")), SD2UI.SIZE_SMALL, SD2UI.MUTE))
		rows.add_child(b)
	var sc := SD2UI.scroll(rows)
	sc.custom_minimum_size = Vector2(0, 520)
	_page.add_child(sc)


func _campaign_screen_gone() -> void:
	if not is_inside_tree():
		return
	_column.visible = true
	if _rows.has("campaign"):
		(_rows["campaign"] as Button).grab_focus.call_deferred()


func _campaign_next() -> void:
	SD2UI.sound("ui_confirm", 0.8)
	var story: Node = Game.modules.get("story")
	if story != null:
		story.call_deferred("play_next")


## One mission's page: where, when, what, and the briefing.
func _show_mission(id: String) -> void:
	var story: Node = Game.modules.get("story")
	if story == null:
		return
	var info := {}
	for m: Dictionary in story.listing():
		if str(m.get("id", "")) == id:
			info = m
	page = "campaign"
	SD2UI.clear(_page)
	_page.add_child(SD2UI.caption("Mission %d   %s" % [int(info.get("number", 0)), str(info.get("act_title", ""))], SD2UI.AMBER, SD2UI.SIZE_SMALL))
	_title(str(info.get("title", id)), "   ".join([str(info.get("place", "")), str(info.get("date", ""))].filter(func(t): return not t.is_empty())))
	_page.add_child(SD2UI.para(str(info.get("summary", "")), SD2UI.SIZE_BODY, SD2UI.INK))
	var brief: Array = story.briefing(id) if story.has_method("briefing") else []
	if not brief.is_empty():
		var lines := SD2UI.vbox(8)
		var last_who := ""
		for l: Dictionary in brief:
			# the speaker is named once, however many lines they have
			var name_now := str(l.get("name", l.get("speaker", "")))
			if name_now != last_who:
				lines.add_child(SD2UI.caption(name_now, SD2UI.CYAN, SD2UI.SIZE_TINY))
				last_who = name_now
			lines.add_child(SD2UI.para(str(l.get("text", "")), SD2UI.SIZE_SMALL + 2, SD2UI.DIM))
		var sc := SD2UI.scroll(lines)
		sc.custom_minimum_size = Vector2(0, 300)
		_page.add_child(sc)
	var row := SD2UI.hbox(10)
	var back := _big_button("Back", func(): _show_page("campaign"))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.size_flags_stretch_ratio = 0.4
	row.add_child(back)
	var go := _big_button("Launch", func():
		SD2UI.sound("ui_confirm", 0.8)
		story.call_deferred("play", id))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	_page.add_child(row)
	_fit_page.call_deferred()
	go.grab_focus.call_deferred()


func _page_drift() -> void:
	var drift: Object = Game.get("drift")
	var running: bool = drift != null and drift.has_method("has_run") and bool(drift.has_run())
	_title("The Endless Drift", "One fleet, one long road. Jump from sector to sector, choose your fights, take what the dark offers. What you lose stays lost; what you learn you keep. Every run is different.")
	for line: String in ["A chart of branching jumps: battles, salvage, traders, storms", "Your surviving ships and research come with you", "Perks after each sector shape the fleet", "Reach the Gate and break through"]:
		var r := SD2UI.hbox(8)
		r.add_child(SD2IconRect.new("diamond", 14, SD2UI.AMBER))
		r.add_child(SD2UI.label(line, SD2UI.SIZE_BODY, SD2UI.INK))
		_page.add_child(r)
	_page.add_child(SD2UI.spacer(false, Vector2(0, 8)))
	_page.add_child(_big_button("Continue the run" if running else "Begin a run", _open_drift))


func _open_drift() -> void:
	var drift: Object = Game.get("drift")
	if drift == null:
		return
	SD2UI.sound("ui_confirm", 0.8)
	visible = false
	if not drift.is_connected("closed", _drift_closed):
		drift.connect("closed", _drift_closed)
	drift.open(get_parent())


func _drift_closed() -> void:
	visible = true
	_show_page("drift")


var _onslaught := {"difficulty": 1, "fleet": 1, "race": "solborn"}


func _page_onslaught() -> void:
	_title("Onslaught", "Raider waves that never stop growing. Every kill pays a bounty, so a good defence funds a bigger one. Hold as long as you can.")
	var best := int(Game.records.get("onslaught_best", 0)) if Game.get("records") != null else 0
	var br := SD2UI.hbox(10)
	br.add_child(SD2IconRect.new("star", 22, SD2UI.AMBER))
	br.add_child(SD2UI.label("Best: wave %d" % best if best > 0 else "No record yet", SD2UI.SIZE_LABEL, SD2UI.INK, "label"))
	_page.add_child(br)
	var dp := Picker.new("Difficulty", SD2Skirmish.DIFFICULTIES, int(_onslaught["difficulty"]))
	dp.picked.connect(func(i): _onslaught["difficulty"] = i)
	_page.add_child(dp)
	var races := _races()
	var race_ids := races.map(func(r): return str(r["id"]))
	var rp := Picker.new("Your people", races.map(func(r): return str(r["name"])), maxi(race_ids.find(_onslaught["race"]), 0))
	rp.picked.connect(func(i): _onslaught["race"] = race_ids[i])
	_page.add_child(rp)
	var fp := Picker.new("Starting fleet", SD2Skirmish.FLEETS, int(_onslaught["fleet"]))
	fp.picked.connect(func(i): _onslaught["fleet"] = i)
	_page.add_child(fp)
	_page.add_child(SD2UI.spacer(false, Vector2(0, 6)))
	_page.add_child(_big_button("Launch", func():
		SD2UI.sound("ui_confirm", 0.8)
		var pick := _onslaught.duplicate()
		_launch(func(): Game.start("onslaught", pick))))


func _page_tutorial() -> void:
	_title("Tutorial", "First flight: a quiet field, one raider wing, and a voice in your ear. Learn the camera, moving in three dimensions, mining, building, research and fighting. About ten minutes.")
	for line: String in ["Camera, selection and the movement disc", "Collectors, RU and Exotics", "Building ships and research", "Groups, formations and tactics", "Sensors, and winning a fight"]:
		var r := SD2UI.hbox(8)
		r.add_child(SD2IconRect.new("diamond", 14, SD2UI.AMBER))
		r.add_child(SD2UI.label(line, SD2UI.SIZE_BODY, SD2UI.INK))
		_page.add_child(r)
	_page.add_child(SD2UI.spacer(false, Vector2(0, 8)))
	_page.add_child(_big_button("Start the tutorial", _launch_tutorial))


var _launching := false


## Starting a match can take a moment (models, shaders).  Cover the menu and
## say so first, give that two frames to reach the screen, then start.  The
## match fades up from the same dark.
func _launch(go: Callable, word: String = "LAUNCHING") -> void:
	if _launching:
		return
	_launching = true
	var veil := ColorRect.new()
	veil.name = "Launching"
	veil.color = Color(0.008, 0.016, 0.035)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	var text := SD2UI.heading(word, SD2UI.SIZE_TITLE, SD2UI.DIM)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	veil.add_child(text)
	await get_tree().process_frame
	await get_tree().process_frame
	go.call()
	# a start that did not happen leaves the menu up: uncover it again
	if not is_queued_for_deletion():
		veil.queue_free()
		_launching = false


func _launch_tutorial() -> void:
	SD2UI.sound("ui_confirm", 0.8)
	if Game.scenarios.has("tutorial"):
		_launch(func(): Game.start("tutorial", {"tutorial": true}))
	else:
		_launch(func(): Game.start("skirmish", {"map": "crossing", "enemies": 1, "difficulty": 0, "fleet": 0, "race": "solborn", "ru": 1200.0, "tutorial": true}))


func _saves() -> Array:
	var out := []
	for slot: String in Game.list_saves():
		var nice := slot.replace("_", " ").capitalize()
		out.append({"slot": slot, "name": "Autosave" if slot == "autosave" else ("Quick save" if slot == "quick" else nice), "mission": "",
			"time": FileAccess.get_modified_time(Game.save_path(slot)), "played": 0, "auto": slot == "autosave"})
	out.sort_custom(func(a, b): return int(a["time"]) > int(b["time"]))
	return out


func _page_load() -> void:
	_title("Load game", "")
	var list := SD2UI.vbox(4)
	for s: Dictionary in _saves():
		list.add_child(SD2PauseMenu.save_row(bridge, s, _load))
	var sc := SD2UI.scroll(list)
	sc.custom_minimum_size = Vector2(0, 470)
	_page.add_child(sc)


func _load(slot: Variant) -> void:
	SD2UI.sound("ui_confirm", 0.8)
	_launch(func(): Game.load_game(str(slot)), "LOADING")


func _continue() -> void:
	var saves := _saves()
	if not saves.is_empty():
		_load(saves[0]["slot"])


func _open_settings(tab: String) -> void:
	if _settings != null and is_instance_valid(_settings):
		return
	_settings = SD2SettingsScreen.new(bridge, {"tab": tab})
	add_child(_settings)
	var back: Button = _rows["keys" if tab == "Keys" else "settings"]
	_settings.closed.connect(func():
		_settings = null
		back.grab_focus())


func _input(ev: InputEvent) -> void:
	if (ev is InputEventJoypadButton or ev is InputEventKey) and ev.is_pressed():
		var pad := ev is InputEventJoypadButton
		if pad != SD2KeyCap.pad_mode:
			SD2KeyCap.pad_mode = pad
			_fill_hints()


func _unhandled_input(ev: InputEvent) -> void:
	if _settings != null and is_instance_valid(_settings):
		return
	if ev.is_action_pressed("ui_cancel") and not page.is_empty():
		var was := page
		_show_page("")
		if _rows.has(was):
			(_rows[was] as Button).grab_focus()
		get_viewport().set_input_as_handled()
	elif (ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_up")) and get_viewport().gui_get_focus_owner() == null:
		_focus_first()
		get_viewport().set_input_as_handled()
