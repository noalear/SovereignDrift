## SD2HelpScreen -- the field manual.  Three pages: how the game is
## played (short topics, with the player's own keys written in), every
## ship the fleet can field with what it is for, and the full list of
## controls.  Opens with the Help key and from the pause menu.
class_name SD2HelpScreen
extends SD2Screen

const PAGES := [["basics", "How to play"], ["ships", "Ships"], ["controls", "Controls"]]

## Each topic: icon, title, text.  {action} becomes the key bound to it.
const TOPICS := [
	["sensors", "The camera", "Right-drag turns the view, the wheel zooms, middle-drag or the arrow keys pan. {sd2_cam_focus} centres on what you have selected and {sd2_cam_home} on the Mothership. {sd2_sensors} pulls right back to the sensors view, where you can still select and give orders."],
	["focus", "Selecting", "Left click a ship or drag a box round several. Shift adds to the selection. Double-click takes every ship of that type in view, and {sd2_select_army} takes every warship. Ctrl + a number saves the selection as a group; the number calls it back, and twice looks at it."],
	["forward", "Orders", "Right click does the sensible thing: attack an enemy, guard a friend, mine a field, fly to open space. Hold Shift to line orders up one after another. {sd2_order_attack} is attack-move: ships fight whatever they meet on the way. {sd2_order_guard} guards, {sd2_order_stop} stops."],
	["up", "Moving in three dimensions", "{sd2_order_move} raises the movement disc. Move the mouse to choose where on the plane, hold Shift and move it to set the height, then click to send the ships. Coming at an enemy from above or below is often worth the trip."],
	["harvest", "Resources", "Collectors mine asteroid fields and carry each load home to the Mothership or a refinery. Resource Units pay for ships and research; the rarer exotics pay for the advanced ones. {sd2_order_harvest} sends the selected collectors to the nearest field, and {sd2_select_idle} finds a support ship with nothing to do. A collector left without orders goes back to mining by itself after a short wait."],
	["build", "Building", "{sd2_build} opens the build manager. The Mothership and carriers build ships, several at once if they have the slipways, and some designs need research first. Alt + right click sets the rally point where new ships gather. The fleet has a supply limit: the counter is beside your resources."],
	["science", "Research", "{sd2_research} opens the research tree. Pick a project and press Enter; you can line up several and they run in turn. Research unlocks new ships and improves the ones you have."],
	["guard", "Tactics and formations", "Tactics set how ships behave in a fight. {sd2_stance_aggressive}: chase anything in range. {sd2_stance_neutral}: return fire and keep formation. {sd2_stance_passive}: never fire, evade and keep to orders. {sd2_formation} changes the formation of the selected ships."],
	["dock", "Repair and support", "{sd2_order_dock} sends ships to the nearest carrier or the Mothership to be repaired. Repair corvettes mend hulls in the field. Salvage corvettes latch on to a crippled enemy ship and tow it home as yours."],
	["hyperspace", "Hyperspace", "{sd2_order_hyperspace}, then click a point: ships with a drive jump there. A jump costs Resource Units by distance and takes a moment to charge."],
	["eye", "Reading the battle", "Rest the mouse on any ship to see what it is, whose it is and how hurt it is. Hold {sd2_show_bars} to put a health bar on every ship in view. An alert about something out of sight puts an arrow at the edge of the screen: click it, or press {sd2_last_alert}, to fly there. The amber count in the top bar is support ships with nothing to do; click it to go to the next one."],
	["time", "The clock", "{sd2_pause} pauses. {sd2_speed_up} and {sd2_speed_down} change the speed of time. {sd2_quick_save} saves at once and {sd2_quick_load} brings that save back. {sd2_last_alert} jumps to the last alert, and {sd2_hide_hud} hides the interface for a clear view."],
]

const CLASS_HEADS := [["strike", "Strike craft"], ["frigate", "Frigates"], ["capital", "Capital ships"], ["support", "Support"], ["defence", "Platforms"]]

var page := "basics"
var _tab_buttons := {}
var _body: VBoxContainer
var _ship_detail: VBoxContainer
var _ship_buttons := {}
var _ship := ""


func _init(b: SD2UIBridge, args: Dictionary = {}) -> void:
	super(b)
	title = "Field manual"
	icon = "book"
	window_size = Vector2(1320, 820)
	pauses_game = true
	dim = 0.6
	page = str(args.get("page", "basics"))


func build() -> void:
	var col := SD2UI.vbox(10)
	content.add_child(col)
	var tabs := SD2UI.hbox(0)
	for p in PAGES:
		var tb := SD2UI.button(str(p[1]).to_upper(), Callable(), "TabButton")
		tb.toggle_mode = true
		var id: String = p[0]
		tb.pressed.connect(func(): show_page(id))
		tabs.add_child(tb)
		_tab_buttons[id] = tb
	col.add_child(tabs)
	_body = SD2UI.vbox(0)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	add_hint("Q / E", "Change page", true)
	show_page(page)


func show_page(id: String) -> void:
	page = id
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == id)
	SD2UI.clear(_body)
	_ship_buttons.clear()
	_ship_detail = null
	match id:
		"ships": _build_ships()
		"controls": _build_controls()
		_: _build_basics()
	call_deferred("_grab_first")


func _build_basics() -> void:
	var grid := SD2UI.grid(2, 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in TOPICS:
		var card := SD2UI.panel("Soft")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := SD2UI.hbox(12)
		var ic := SD2IconRect.new(str(t[0]), 30, SD2UI.CYAN)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var text := SD2UI.vbox(3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(SD2UI.heading(str(t[1]).to_upper(), SD2UI.SIZE_BODY, SD2UI.INK))
		text.add_child(SD2UI.para(SD2Tutorial.fill_keys(str(t[2])), SD2UI.SIZE_SMALL + 2, SD2UI.DIM))
		row.add_child(text)
		card.add_child(row)
		grid.add_child(card)
	var sc := SD2UI.scroll(SD2UI.margin(4, grid))
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(sc)


## Every ship the player's yards can lay down, plus what is already flying.
func ship_types() -> Array:
	var seen := {}
	var out := []
	for id in bridge.units():
		var u: Dictionary = id if id is Dictionary else bridge.unit(id)
		var ty := str(u.get("type", ""))
		if not ty.is_empty() and not seen.has(ty) and str(u.get("relation", "own")) == "own":
			seen[ty] = true
			out.append(ty)
	for p in bridge.producers():
		for ty in p.get("options", []):
			if not seen.has(ty):
				seen[ty] = true
				out.append(str(ty))
	return out


func _bucket(t: Dictionary) -> String:
	var c := str(t.get("klass", t.get("class", ""))).to_lower()
	if c in ["fighter", "corvette", "interceptor", "bomber"]:
		return "strike"
	if c == "frigate":
		return "frigate"
	if c in ["capital", "carrier", "destroyer", "battleship", "cruiser", "mothership"]:
		return "capital"
	if c in ["platform", "minelayer", "turret"]:
		return "defence"
	return "support"


func _build_ships() -> void:
	var row := SD2UI.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(row)
	var list := SD2UI.vbox(3)
	list.custom_minimum_size.x = 330
	var by_bucket := {}
	for ty: String in ship_types():
		var t := bridge.unit_type(ty)
		if t.is_empty():
			continue
		var b := _bucket(t)
		if not by_bucket.has(b):
			by_bucket[b] = []
		by_bucket[b].append(ty)
	var first := ""
	for head in CLASS_HEADS:
		var types: Array = by_bucket.get(head[0], [])
		if types.is_empty():
			continue
		types.sort_custom(func(a, b): return float(bridge.unit_type(a).get("hp", 0)) < float(bridge.unit_type(b).get("hp", 0)))
		list.add_child(SD2UI.spacer(false, Vector2(0, 4)))
		list.add_child(SD2UI.caption(str(head[1]), SD2UI.CYAN))
		for ty: String in types:
			var t := bridge.unit_type(ty)
			var btn := SD2UI.button("        " + str(t.get("name", ty)), Callable(), "MenuRow")
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.toggle_mode = true
			btn.custom_minimum_size.y = 38
			btn.add_theme_font_size_override("font_size", SD2UI.SIZE_BODY + 1)
			var ic := SD2IconRect.new(str(t.get("icon", "frigate")), 24, SD2UI.REL_OWN)
			btn.add_child(ic)
			ic.position = Vector2(12, 7)
			ic.size = Vector2(24, 24)
			btn.pressed.connect(func(): show_ship(ty))
			btn.focus_entered.connect(func(): show_ship(ty))
			list.add_child(btn)
			_ship_buttons[ty] = btn
			if first.is_empty():
				first = ty
	if first.is_empty():
		list.add_child(SD2UI.para("No ships to show yet.", SD2UI.SIZE_BODY, SD2UI.MUTE))
	var sc := SD2UI.scroll(list)
	sc.custom_minimum_size.x = 350
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(sc)
	row.add_child(VSeparator.new())
	_ship_detail = SD2UI.vbox(10)
	_ship_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dsc := SD2UI.scroll(SD2UI.margin(6, _ship_detail))
	dsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(dsc)
	if not first.is_empty():
		show_ship(_ship if _ship_buttons.has(_ship) else first)
		first_focus(_ship_buttons[_ship])


func show_ship(ty: String) -> void:
	if _ship_detail == null:
		return
	_ship = ty
	for k in _ship_buttons:
		(_ship_buttons[k] as Button).set_pressed_no_signal(k == ty)
	SD2UI.clear(_ship_detail)
	var t := bridge.unit_type(ty)
	var tip := SD2Tooltip.type_tip(bridge, ty, {})
	var head := SD2UI.hbox(18)
	var well := SD2UI.panel("Well")
	well.custom_minimum_size = Vector2(120, 120)
	var big := SD2IconRect.new(str(t.get("icon", "frigate")), 84, SD2UI.REL_OWN)
	if t.get("portrait") is Texture2D:
		big.texture = t["portrait"]
		big.custom_minimum_size = Vector2(220, 170)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	well.add_child(big)
	head.add_child(well)
	var hc := SD2UI.vbox(4)
	hc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hc.add_child(SD2UI.heading(str(t.get("name", ty)), SD2UI.SIZE_HEAD))
	hc.add_child(SD2UI.caption(str(tip.get("subtitle", "")), SD2UI.CYAN))
	hc.add_child(SD2Tooltip.cost_row(bridge, t.get("cost", {}), float(t.get("time", 0)), int(t.get("supply", 0)), SD2UI.SIZE_BODY))
	head.add_child(hc)
	_ship_detail.add_child(head)
	_ship_detail.add_child(SD2UI.para(str(t.get("desc", "")), SD2UI.SIZE_BODY + 1, SD2UI.INK))
	var g := SD2UI.grid(4, 8)
	g.add_theme_constant_override("h_separation", 26)
	for s in tip.get("stats", []):
		g.add_child(SD2UI.label(str(s[0]), SD2UI.SIZE_BODY, SD2UI.MUTE))
		g.add_child(SD2UI.number(str(s[1]), SD2UI.SIZE_BODY, SD2UI.INK))
	_ship_detail.add_child(g)
	for n in tip.get("notes", []):
		_ship_detail.add_child(SD2UI.para(str(n.get("text", "")), SD2UI.SIZE_BODY, n.get("color", SD2UI.DIM)))
	var needs: Array = t.get("requires", [])
	if not needs.is_empty():
		var names := []
		for id in needs:
			names.append(str(bridge.tech_by_id(str(id)).get("name", str(id).capitalize())))
		_ship_detail.add_child(SD2UI.para("Needs research: " + ", ".join(names), SD2UI.SIZE_BODY, SD2UI.AMBER))


func _build_controls() -> void:
	var cols := SD2UI.hbox(30)
	var left := SD2UI.vbox(3)
	var right := SD2UI.vbox(3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	cols.add_child(right)
	var sections: Array = SD2Keys.sections()
	var total := 0
	for section in sections:
		total += SD2Keys.in_section(section).size() + 2
	var count := 0
	for section in sections:
		var into := left if count < total / 2.0 else right
		into.add_child(SD2UI.spacer(false, Vector2(0, 6)))
		into.add_child(SD2UI.heading(str(section).to_upper(), SD2UI.SIZE_BODY, SD2UI.CYAN))
		for def in SD2Keys.in_section(section):
			into.add_child(_key_row(SD2Keys.hint(def[0], SD2KeyCap.pad_mode), str(def[1])))
		count += SD2Keys.in_section(section).size() + 2
	right.add_child(SD2UI.spacer(false, Vector2(0, 6)))
	right.add_child(SD2UI.heading("MOUSE AND GROUPS", SD2UI.SIZE_BODY, SD2UI.CYAN))
	for f in SD2Keys.FIXED:
		right.add_child(_key_row(str(f[0]), str(f[1])))
	var sc := SD2UI.scroll(SD2UI.margin(4, cols))
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(sc)
	var foot := SD2UI.hbox(8)
	foot.add_child(SD2UI.spacer())
	var change := SD2UI.button("Change keys", _open_keys)
	change.custom_minimum_size.x = 200
	foot.add_child(change)
	_body.add_child(foot)
	first_focus(change)


func _key_row(key: String, what: String) -> Control:
	var row := SD2UI.hbox(10)
	var k := SD2UI.label(key if not key.is_empty() else "-", SD2UI.SIZE_BODY, SD2UI.AMBER, "label")
	k.custom_minimum_size.x = 190
	row.add_child(k)
	var w := SD2UI.label(what, SD2UI.SIZE_BODY, SD2UI.DIM)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.clip_text = true
	row.add_child(w)
	return row


func _open_keys() -> void:
	var s := SD2SettingsScreen.new(bridge, {"tab": "Keys"})
	get_parent().add_child(s)
	visible = false
	s.closed.connect(func():
		visible = true
		show_page("controls"))


func handle_key(ev: InputEvent) -> bool:
	var step := 0
	if ev is InputEventKey and ev.pressed and not ev.echo:
		step = 1 if ev.physical_keycode == KEY_E else (-1 if ev.physical_keycode == KEY_Q else 0)
	elif ev is InputEventJoypadButton and ev.pressed:
		step = 1 if ev.button_index == JOY_BUTTON_RIGHT_SHOULDER else (-1 if ev.button_index == JOY_BUTTON_LEFT_SHOULDER else 0)
	if step == 0:
		return false
	var ids := PAGES.map(func(p): return p[0])
	show_page(ids[posmod(ids.find(page) + step, ids.size())])
	SD2UI.sound("ui_tab", 0.5)
	return true
