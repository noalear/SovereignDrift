## SD2SettingsScreen -- every preference, built from SD2Settings.OPTIONS,
## and the Keys page where each action can be given two keyboard or mouse
## controls and one gamepad control.
##
## Everything works from the keyboard or a gamepad: Up and Down move,
## Left and Right change a value, LB and RB (or Q and E) change the tab.
class_name SD2SettingsScreen
extends SD2Screen

const KEYS_TAB := "Keys"

var tab := "Game"
var _tab_buttons := {}
var _body: VBoxContainer
var _desc: Label
var _rows := {}               # option id -> {control, value}
var _capture_action := ""
var _capture_slot := ""
var _capture_since := 0
var _capture_mod: InputEventKey = null
var _status: Label
var _slot_buttons := {}       # "action|slot" -> Button
var _keys_rev := -1


func _init(b: SD2UIBridge = null, args: Dictionary = {}) -> void:
	super(b)
	title = "Settings"
	icon = "gear"
	window_size = Vector2(1320, 880)
	tab = str(args.get("tab", "Game"))
	dim = 0.7
	add_hint("Q / E", "Change tab", true)


func build() -> void:
	SD2Keys.setup()
	var col := SD2UI.vbox(10)
	content.add_child(col)
	var tabs := SD2UI.hbox(0)
	for t in SD2Settings.SECTIONS + [KEYS_TAB]:
		var tb := SD2UI.button(str(t).to_upper(), Callable(), "TabButton")
		tb.toggle_mode = true
		var id: String = t
		tb.pressed.connect(func(): set_tab(id))
		tabs.add_child(tb)
		_tab_buttons[id] = tb
	col.add_child(tabs)
	_body = SD2UI.vbox(4)
	col.add_child(SD2UI.scroll(_body))
	var foot := SD2UI.panel("Well")
	foot.custom_minimum_size.y = 56
	var fr := SD2UI.hbox(12)
	foot.add_child(fr)
	_desc = SD2UI.para("", SD2UI.SIZE_SMALL + 2, SD2UI.DIM)
	fr.add_child(_desc)
	_status = SD2UI.label("", SD2UI.SIZE_SMALL + 2, SD2UI.AMBER, "label")
	fr.add_child(_status)
	fr.add_child(SD2UI.button("Reset this page", _reset_page, "FlatButton"))
	col.add_child(foot)
	SD2Settings.hub().changed.connect(_on_changed)
	set_tab(tab)


func _exit_tree() -> void:
	if SD2Settings.hub().changed.is_connected(_on_changed):
		SD2Settings.hub().changed.disconnect(_on_changed)


func _on_changed(id: String) -> void:
	if _rows.has(id):
		_show_value(id)


func set_tab(id: String) -> void:
	tab = id if _tab_buttons.has(id) else "Game"
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == tab)
	SD2UI.clear(_body)
	_rows.clear()
	_slot_buttons.clear()
	_capture_action = ""
	_status.text = ""
	_desc.text = ""
	if tab == KEYS_TAB:
		_build_keys()
	else:
		for opt in SD2Settings.in_section(tab):
			_body.add_child(_make_row(opt))
	call_deferred("_focus_first")


func _focus_first() -> void:
	if SD2KeyCap.pad_mode:
		var n := SD2Screen.find_focusable(_body)
		if n != null:
			n.grab_focus()


func _reset_page() -> void:
	if tab == KEYS_TAB:
		SD2Keys.reset_all()
		_status.text = "All keys are back to their defaults."
		_refresh_slots()
	else:
		SD2Settings.reset_section(tab)
		if tab == "Game":
			SD2Settings.reset_hints()
			_status.text = "First-time hints will show again."


# ---------------------------------------------------------------------------
# Option rows

func _make_row(id: String) -> Control:
	var o: Dictionary = SD2Settings.OPTIONS[id]
	var root := SD2UI.panel("Soft")
	root.add_theme_stylebox_override("panel", SD2UI.box(Color(0.03, 0.07, 0.13, 0.4), Color(SD2UI.EDGE, 0.08), 1, 3, 7.0))
	var row := SD2UI.hbox(14)
	root.add_child(row)
	var nm := SD2UI.label(str(o["name"]), SD2UI.SIZE_LABEL, SD2UI.INK, "label")
	nm.custom_minimum_size.x = 460
	row.add_child(nm)
	var control: Control = null
	var value := SD2UI.number("", SD2UI.SIZE_BODY, SD2UI.CYAN)
	value.custom_minimum_size.x = 150
	match o["kind"]:
		"bool":
			var cb := CheckButton.new()
			cb.toggled.connect(func(on): SD2Settings.set_value(id, on))
			SD2UI.wire_sounds(cb)
			control = cb
		"slider":
			var sl := HSlider.new()
			sl.min_value = o["min"]
			sl.max_value = o["max"]
			sl.step = o["step"]
			sl.custom_minimum_size = Vector2(320, 24)
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.value_changed.connect(func(v): SD2Settings.set_value(id, v))
			control = sl
		"choice":
			# left and right arrows step through the choices, so a gamepad never has to open a list
			var hb := SD2UI.hbox(6)
			var prev := SD2IconButton.new("back", 30)
			prev.focus_mode = Control.FOCUS_NONE
			prev.pressed.connect(func(): _step_choice(id, -1))
			hb.add_child(prev)
			var cur := SD2UI.button("", Callable())
			cur.custom_minimum_size = Vector2(246, 0)
			cur.pressed.connect(func(): _step_choice(id, 1))
			cur.gui_input.connect(func(ev):
				if ev.is_action_pressed("ui_left"):
					_step_choice(id, -1)
					cur.accept_event()
				elif ev.is_action_pressed("ui_right"):
					_step_choice(id, 1)
					cur.accept_event())
			hb.add_child(cur)
			var next := SD2IconButton.new("forward", 30)
			next.focus_mode = Control.FOCUS_NONE
			next.pressed.connect(func(): _step_choice(id, 1))
			hb.add_child(next)
			control = hb
			value.free()
			value = null
			_rows[id] = {"control": cur, "value": null, "kind": "choice"}
	row.add_child(SD2UI.spacer())
	row.add_child(control)
	if value != null:
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 70
		row.add_child(value)
		_rows[id] = {"control": control, "value": value, "kind": o["kind"]}
	var focus_target: Control = _rows[id]["control"]
	focus_target.focus_entered.connect(func(): _describe(id))
	root.mouse_entered.connect(func(): _describe(id))
	_show_value(id)
	return root


func _describe(id: String) -> void:
	_desc.text = str(SD2Settings.OPTIONS[id].get("desc", ""))


func _step_choice(id: String, dir: int) -> void:
	var options: Array = SD2Settings.OPTIONS[id]["options"]
	var cur: Variant = SD2Settings.get_value(id)
	var i := 0
	for k in options.size():
		if options[k][0] == cur:
			i = k
	SD2Settings.set_value(id, options[posmod(i + dir, options.size())][0])
	SD2UI.sound("ui_click", 0.5)


func _show_value(id: String) -> void:
	var r: Dictionary = _rows.get(id, {})
	if r.is_empty():
		return
	var v: Variant = SD2Settings.get_value(id)
	match r["kind"]:
		"bool":
			(r["control"] as CheckButton).set_pressed_no_signal(bool(v))
			(r["value"] as Label).text = "On" if v else "Off"
			(r["value"] as Label).add_theme_color_override("font_color", SD2UI.CYAN if v else SD2UI.MUTE)
		"slider":
			(r["control"] as HSlider).set_value_no_signal(float(v))
			(r["value"] as Label).text = SD2Settings.describe(id)
		"choice":
			(r["control"] as Button).text = SD2Settings.describe(id)


# ---------------------------------------------------------------------------
# Keys

func _build_keys() -> void:
	var note := SD2UI.para("Click a slot, then press the key, mouse button or gamepad control for it. Esc cancels, Backspace or Delete clears the slot. A control taken from another action is cleared there.", SD2UI.SIZE_SMALL + 2, SD2UI.MUTE)
	_body.add_child(note)
	var head := SD2UI.hbox(8)
	var h0 := SD2UI.caption("Action")
	h0.custom_minimum_size.x = 420
	head.add_child(h0)
	for t in ["Key or mouse", "Second", "Gamepad"]:
		var h := SD2UI.caption(t)
		h.custom_minimum_size.x = 200
		head.add_child(h)
	_body.add_child(head)
	for section in SD2Keys.sections():
		var sh := SD2UI.heading(section.to_upper(), SD2UI.SIZE_BODY, SD2UI.CYAN)
		_body.add_child(SD2UI.spacer(false, Vector2(0, 6)))
		_body.add_child(sh)
		for def in SD2Keys.in_section(section):
			_body.add_child(_make_key_row(def[0], def[1]))
	_body.add_child(SD2UI.spacer(false, Vector2(0, 6)))
	_body.add_child(SD2UI.heading("MOUSE AND GROUPS (FIXED)", SD2UI.SIZE_BODY, SD2UI.CYAN))
	for f in SD2Keys.FIXED:
		var row := SD2UI.hbox(8)
		var k := SD2UI.label(f[0], SD2UI.SIZE_BODY, SD2UI.AMBER, "label")
		k.custom_minimum_size.x = 420
		row.add_child(k)
		row.add_child(SD2UI.label(f[1], SD2UI.SIZE_BODY, SD2UI.DIM))
		_body.add_child(row)
	_refresh_slots()


func _make_key_row(action: String, label: String) -> Control:
	var row := SD2UI.hbox(8)
	var nm := SD2UI.label(label, SD2UI.SIZE_BODY + 1, SD2UI.INK, "label")
	nm.custom_minimum_size.x = 420
	row.add_child(nm)
	for slot in ["kb0", "kb1", "pad"]:
		var b := SD2UI.button("", Callable())
		b.custom_minimum_size = Vector2(200, 34)
		b.add_theme_font_size_override("font_size", SD2UI.SIZE_BODY)
		b.pressed.connect(_begin_capture.bind(action, slot))
		b.focus_entered.connect(func(): _desc.text = "%s: press Enter (or A) to change this slot." % label)
		row.add_child(b)
		_slot_buttons["%s|%s" % [action, slot]] = b
	var reset := SD2IconButton.new("retire", 30)
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func():
		SD2Keys.reset(action)
		_refresh_slots())
	SD2Tooltip.attach(reset, {"title": "Back to the default"})
	row.add_child(reset)
	return row


func _refresh_slots() -> void:
	_keys_rev = SD2Keys.revision
	for key in _slot_buttons:
		var parts: PackedStringArray = key.split("|")
		var b: Button = _slot_buttons[key]
		var waiting := _capture_action == parts[0] and _capture_slot == parts[1]
		var text := SD2Keys.slot_text(parts[0], parts[1])
		b.text = "Press a control..." if waiting else (text if not text.is_empty() else "-")
		b.add_theme_color_override("font_color", SD2UI.AMBER if waiting else (SD2UI.INK if not text.is_empty() else SD2UI.FAINT))


func _begin_capture(action: String, slot: String) -> void:
	_capture_action = action
	_capture_slot = slot
	_capture_since = Time.get_ticks_msec()
	_capture_mod = null
	_status.text = "%s: waiting..." % SD2Keys.label(action)
	_refresh_slots()


func is_capturing() -> bool:
	return not _capture_action.is_empty()


## While a slot waits, the next key, mouse button or pad control goes into
## it before anything else sees it.  Shift, Ctrl and Alt wait to see what
## comes with them: with another key they make a combination; let go alone
## they are bound by themselves.
func _input(ev: InputEvent) -> void:
	if _capture_action.is_empty():
		return
	if ev is InputEventMouseMotion:
		return
	if Time.get_ticks_msec() - _capture_since < 180:
		get_viewport().set_input_as_handled()
		return
	var pressed := false
	if ev is InputEventKey:
		pressed = ev.pressed and not ev.echo
	elif ev is InputEventMouseButton or ev is InputEventJoypadButton:
		pressed = ev.pressed
	elif ev is InputEventJoypadMotion:
		pressed = absf(ev.axis_value) > 0.6
	else:
		return
	var mod_key: bool = ev is InputEventKey and ev.physical_keycode in SD2Keys.MOD_KEYS
	if mod_key and pressed:
		if _capture_mod == null:
			_capture_mod = ev
		get_viewport().set_input_as_handled()
		return
	if mod_key and not ev.pressed and _capture_mod != null and ev.physical_keycode == _capture_mod.physical_keycode:
		ev = _capture_mod
		pressed = true
	get_viewport().set_input_as_handled()
	if not pressed:
		return
	capture(ev)


## Put an event in the waiting slot (the tests call this directly).
func capture(ev: InputEvent) -> void:
	var action := _capture_action
	var slot := _capture_slot
	var label := SD2Keys.label(action)
	_capture_mod = null
	_capture_action = ""
	_capture_slot = ""
	if ev is InputEventKey and ev.physical_keycode == KEY_ESCAPE and action != "sd2_menu":
		_status.text = "Cancelled."
	elif ev is InputEventKey and ev.physical_keycode in [KEY_BACKSPACE, KEY_DELETE] and action != "sd2_order_scuttle" and action != "sd2_cam_home":
		SD2Keys.clear(action, slot)
		_status.text = "%s: slot cleared." % label
	else:
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			slot = "pad"
		elif slot == "pad":
			slot = "kb0"
		var taken := SD2Keys.assign(action, slot, ev)
		_status.text = "%s: %s.%s" % [label, SD2Keys.slot_text(action, slot), ("  (taken from %s)" % taken) if not taken.is_empty() else ""]
		SD2UI.sound("ui_click", 0.6)
	_refresh_slots()


func refresh() -> void:
	if tab == KEYS_TAB and _keys_rev != SD2Keys.revision:
		_refresh_slots()


func handle_key(ev: InputEvent) -> bool:
	if is_capturing():
		return true
	var step := 0
	if ev is InputEventKey and not ev.echo:
		if ev.physical_keycode == KEY_Q:
			step = -1
		elif ev.physical_keycode == KEY_E:
			step = 1
	elif ev is InputEventJoypadButton:
		if ev.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif ev.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	if step != 0:
		var order: Array = SD2Settings.SECTIONS + [KEYS_TAB]
		set_tab(order[posmod(order.find(tab) + step, order.size())])
		return true
	return false
