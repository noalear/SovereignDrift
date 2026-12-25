## SD2PauseMenu -- the in-game menu: resume, save, load, settings,
## controls, restart, quit.  The game is paused while it is open.  Save
## and Load open a list of slots beside the column; anything that throws
## progress away asks first.
class_name SD2PauseMenu
extends SD2Screen

var ui: SD2GameUI
var _side: VBoxContainer
var _side_mode := ""
var _confirm: Dictionary = {}
var _name_edit: LineEdit
var _rows: VBoxContainer


func _init(b: SD2UIBridge, game_ui: SD2GameUI = null) -> void:
	super(b)
	ui = game_ui
	title = "Paused"
	icon = "pause"
	window_size = Vector2(980, 740)
	pauses_game = true
	dim = 0.65


func build() -> void:
	var row := SD2UI.hbox(18)
	content.add_child(row)
	_rows = SD2UI.vbox(4)
	_rows.custom_minimum_size.x = 340
	row.add_child(_rows)
	var clk := bridge.clock()
	if not str(clk.get("mission", "")).is_empty():
		_rows.add_child(SD2UI.caption(str(clk["mission"]) + "   " + SD2UI.clock(float(clk.get("time", 0.0))), SD2UI.MUTE))
		_rows.add_child(SD2UI.spacer(false, Vector2(0, 6)))
	var resume := _row("Resume", "play", close)
	first_focus(resume)
	_row("Save game", "save", func(): _show_side("save"))
	_row("Load game", "book", func(): _show_side("load"))
	_row("Settings", "gear", func(): _open_settings("Game"))
	_row("Controls and keys", "keyboard", func(): _open_settings("Keys"))
	_row("Field manual", "book", _open_manual)
	_row("Restart mission", "retire", func(): _ask("Restart the mission?", "Everything since the mission began will be lost.", "Restart", func(): _send_and_close("restart")))
	_row("Quit to main menu", "back", func(): _ask("Quit to the main menu?", "Progress since the last save will be lost.", "Quit", func(): _send_and_close("quit_to_menu")))
	_row("Quit to desktop", "quit", func(): _ask("Quit the game?", "Progress since the last save will be lost.", "Quit", func(): _send_and_close("quit")))
	row.add_child(VSeparator.new())
	_side = SD2UI.vbox(8)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_side)
	_show_side("objectives")


func _row(text: String, icon_id: String, on_press: Callable) -> Button:
	var b := SD2UI.button("      " + text.to_upper(), on_press, "MenuRow")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 21)
	var ic := SD2IconRect.new(icon_id, 22, SD2UI.CYAN)
	ic.position = Vector2(18, 13)
	ic.size = Vector2(22, 22)
	b.add_child(ic)
	_rows.add_child(b)
	return b


func _send_and_close(cmd: String) -> void:
	pauses_game = false
	bridge.send(cmd)
	close_now()


func _open_settings(tab: String) -> void:
	# settings open over the pause menu and come back to it
	var s := SD2SettingsScreen.new(bridge, {"tab": tab})
	get_parent().add_child(s)
	visible = false
	s.closed.connect(func():
		visible = true
		_grab_first())


func _open_manual() -> void:
	var s := SD2HelpScreen.new(bridge)
	get_parent().add_child(s)
	visible = false
	s.closed.connect(func():
		visible = true
		_grab_first())


func _show_side(mode: String) -> void:
	_side_mode = mode
	_confirm = {}
	SD2UI.clear(_side)
	match mode:
		"objectives":
			_side.add_child(SD2UI.caption("Objectives"))
			var list := bridge.objectives()
			if list.is_empty():
				_side.add_child(SD2UI.para("No objectives: destroy the enemy Mothership.", SD2UI.SIZE_BODY, SD2UI.MUTE))
			for o in list:
				var r := SD2UI.hbox(8)
				var done := bool(o.get("done", false))
				var failed := bool(o.get("failed", false))
				var optional := bool(o.get("optional", false))
				var ic := SD2IconRect.new("check" if done else ("cancel" if failed else "diamond"), 16, SD2UI.GREEN if done else (SD2UI.RED if failed else (SD2UI.MUTE if optional else SD2UI.AMBER)))
				ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				r.add_child(ic)
				r.add_child(SD2UI.para(("Bonus: " if optional else "") + str(o.get("text", "")), SD2UI.SIZE_BODY, SD2UI.MUTE if done or failed else SD2UI.INK))
				_side.add_child(r)
			# how the mission stands so far
			var st := bridge.stats()
			var lines: Array = st.get("lines", [])
			if not lines.is_empty():
				_side.add_child(SD2UI.spacer(false, Vector2(0, 10)))
				_side.add_child(SD2UI.caption("So far"))
				var grid := GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 28)
				grid.add_theme_constant_override("v_separation", 4)
				for ln in lines:
					grid.add_child(SD2UI.label(str(ln.get("name", "")), SD2UI.SIZE_BODY, SD2UI.DIM))
					grid.add_child(SD2UI.label(str(ln.get("value", "")), SD2UI.SIZE_BODY, SD2UI.INK, "label"))
				_side.add_child(grid)
			_side.add_child(SD2UI.spacer())
			_side.add_child(SD2UI.para("%s opens help and the full list of controls." % SD2Keys.hint("sd2_help"), SD2UI.SIZE_SMALL + 1, SD2UI.MUTE))
		"save":
			_side.add_child(SD2UI.caption("Save game"))
			var nr := SD2UI.hbox(8)
			_name_edit = LineEdit.new()
			_name_edit.placeholder_text = "Name this save"
			_name_edit.max_length = 32
			_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_name_edit.text_submitted.connect(func(_t): _save_new())
			nr.add_child(_name_edit)
			nr.add_child(SD2UI.button("Save", _save_new))
			_side.add_child(nr)
			_side.add_child(SD2UI.caption("Or overwrite", SD2UI.MUTE, SD2UI.SIZE_TINY))
			_side.add_child(SD2UI.scroll(_save_list(true)))
		"load":
			_side.add_child(SD2UI.caption("Load game"))
			_side.add_child(SD2UI.scroll(_save_list(false)))
		"confirm":
			pass


func _save_new() -> void:
	var nm := _name_edit.text.strip_edges()
	if nm.is_empty():
		nm = "Save %s" % Time.get_datetime_string_from_system().replace("T", " ").substr(5, 11)
	var slot := nm.to_lower().validate_filename().replace(" ", "_")
	bridge.send("save", {"slot": slot, "name": nm})
	bridge.notify("saves")
	_show_side("save")


func _save_list(saving: bool) -> VBoxContainer:
	var box := SD2UI.vbox(5)
	var saves := bridge.saves()
	if saves.is_empty():
		box.add_child(SD2UI.para("No saved games yet.", SD2UI.SIZE_BODY, SD2UI.MUTE))
	for s in saves:
		if saving and bool(s.get("auto", false)):
			continue
		box.add_child(save_row(bridge, s, func(slot):
			if saving:
				_ask("Overwrite this save?", str(s.get("name", slot)), "Overwrite", func():
					bridge.send("save", {"slot": slot, "name": s.get("name", slot)})
					_show_side("save"))
			else:
				_ask("Load this save?", "Progress since the last save will be lost.", "Load", func():
					pauses_game = false
					bridge.send("load", {"slot": slot})
					close_now())))
	return box


## One saved game as a button: name, mission, when, how long played.
static func save_row(b: SD2UIBridge, s: Dictionary, on_press: Callable) -> Button:
	var btn := SD2UI.button("", Callable())
	btn.custom_minimum_size = Vector2(0, 62)
	var slot: Variant = s.get("slot")
	btn.pressed.connect(func(): on_press.call(slot))
	var row := SD2UI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := SD2UI.margin(8, row)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(m)
	row.add_child(SD2IconRect.new("time" if bool(s.get("auto", false)) else "save", 26, SD2UI.CYAN))
	var col := SD2UI.vbox(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := SD2UI.label(str(s.get("name", slot)), SD2UI.SIZE_BODY + 1, SD2UI.INK, "label")
	nm.clip_text = true
	col.add_child(nm)
	var when := ""
	if float(s.get("time", 0)) > 0:
		when = Time.get_datetime_string_from_unix_time(int(s["time"]), true).substr(0, 16)
	elif not str(s.get("saved_at", "")).is_empty():
		when = str(s["saved_at"]).replace("T", " ").substr(0, 16)
	var parts := []
	if not str(s.get("mission", "")).is_empty():
		parts.append(str(s["mission"]))
	if float(s.get("played", 0)) > 0:
		parts.append(SD2UI.clock(float(s["played"])))
	if not when.is_empty():
		parts.append(when)
	col.add_child(SD2UI.label("   ".join(parts), SD2UI.SIZE_SMALL, SD2UI.MUTE))
	row.add_child(col)
	return btn


## Ask before doing something that cannot be undone.
func _ask(question: String, detail: String, yes: String, on_yes: Callable) -> void:
	_side_mode = "confirm"
	_confirm = {"yes": on_yes}
	SD2UI.clear(_side)
	_side.add_child(SD2UI.spacer())
	_side.add_child(SD2UI.heading(question, SD2UI.SIZE_HEAD - 2))
	_side.add_child(SD2UI.para(detail, SD2UI.SIZE_BODY, SD2UI.DIM))
	var row := SD2UI.hbox(10)
	var no := SD2UI.button("Cancel", func(): _show_side("objectives"))
	no.custom_minimum_size.x = 150
	row.add_child(no)
	var ok := SD2UI.button(yes, func(): on_yes.call())
	ok.custom_minimum_size.x = 150
	ok.add_theme_color_override("font_color", SD2UI.AMBER)
	row.add_child(ok)
	_side.add_child(row)
	_side.add_child(SD2UI.spacer())
	no.call_deferred("grab_focus")


func confirm_yes() -> void:
	if _confirm.has("yes"):
		_confirm["yes"].call()


func handle_key(ev: InputEvent) -> bool:
	if _side_mode in ["confirm", "save", "load"] and (ev.is_action_pressed("ui_cancel") or SD2Keys.pressed(ev, "sd2_menu")):
		if _name_edit != null and is_instance_valid(_name_edit) and _name_edit.has_focus():
			_name_edit.release_focus()
		_show_side("objectives")
		_grab_first()
		return true
	return false
