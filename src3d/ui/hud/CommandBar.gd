## SD2CommandBar -- the order card: every order the selected ships can
## take right now, as a grid of buttons with their keys.  Orders that need
## a target light up while the game waits for the click; a command with
## choices (formations) opens them in place.
class_name SD2CommandBar
extends PanelContainer

const REFRESH := 0.12
const COLS := 5
const ROWS := 3
const BTN := 58.0

var bridge: SD2UIBridge
var _t := 0.0
var _grid: GridContainer
var _title: Label
var _hint: Label
var _commands: Array = []
var _signature := ""
var _buttons := {}          # command id -> SD2IconButton
var _sub_of := ""           # the command whose choices are showing
var _armed := ""            # scuttle waits for a second press
var _armed_t := 0.0


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "CommandBar"
	add_theme_stylebox_override("panel", SD2UI.glass(false, 10, 10.0))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := SD2UI.vbox(6)
	add_child(col)
	var head := SD2UI.hbox(6)
	_title = SD2UI.caption("Orders", SD2UI.DIM, SD2UI.SIZE_TINY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_hint = SD2UI.label("", SD2UI.SIZE_TINY + 1, SD2UI.AMBER, "label")
	head.add_child(_hint)
	col.add_child(head)
	_grid = SD2UI.grid(COLS, 5)
	_grid.custom_minimum_size = Vector2(COLS * BTN + (COLS - 1) * 5.0, ROWS * BTN + (ROWS - 1) * 5.0)
	col.add_child(_grid)


func _process(delta: float) -> void:
	if not _armed.is_empty():
		_armed_t -= delta
		if _armed_t <= 0.0:
			_armed = ""
			_t = 0.0
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	refresh()


func refresh() -> void:
	_commands = bridge.commands()
	visible = not _commands.is_empty()
	var shown := _shown_commands()
	var sig := _sub_of + "|"
	for c in shown:
		sig += str(c.get("id", "")) + ","
	if sig != _signature:
		_signature = sig
		_rebuild(shown)
	var pending := ""
	for c in shown:
		var b: SD2IconButton = _buttons.get(str(c.get("id", "")))
		if b == null:
			continue
		var enabled := bool(c.get("enabled", true))
		b.disabled = not enabled
		b.active = bool(c.get("active", false)) or _armed == str(c.get("id", ""))
		b.cooldown = float(c.get("cooldown", 0.0))
		b.warn = enabled and not bridge.short_of(c.get("cost", {})).is_empty()
		b.accent = SD2UI.RED if str(c.get("id", "")) == "scuttle" else SD2UI.CYAN
		b.queue_redraw()
		if bool(c.get("active", false)) and bool(c.get("targeted", false)):
			pending = str(c.get("name", ""))
	if not _armed.is_empty():
		_hint.text = "PRESS AGAIN TO CONFIRM"
		_hint.add_theme_color_override("font_color", SD2UI.RED)
	elif not pending.is_empty():
		_hint.text = "%s: CHOOSE A TARGET" % pending.to_upper()
		_hint.add_theme_color_override("font_color", SD2UI.AMBER)
	else:
		_hint.text = ""
	_title.text = "ORDERS" if _sub_of.is_empty() else str(_find(_sub_of).get("name", "")).to_upper()


func _find(id: String) -> Dictionary:
	for c in _commands:
		if str(c.get("id", "")) == id:
			return c
		for s in c.get("sub", []):
			if str(s.get("id", "")) == id:
				return s
	return {}


func _shown_commands() -> Array:
	if not _sub_of.is_empty():
		var parent := _find(_sub_of)
		if parent.is_empty() or parent.get("sub", []).is_empty():
			_sub_of = ""
		else:
			return parent["sub"]
	return _commands


func _rebuild(shown: Array) -> void:
	SD2UI.clear(_grid)
	_buttons.clear()
	# orders fill from the top; the "stance" group sits on the last row
	var main := shown.filter(func(c): return str(c.get("group", "orders")) != "stance")
	var foot := shown.filter(func(c): return str(c.get("group", "orders")) == "stance")
	var slots := []
	slots.resize(COLS * ROWS)
	var room := COLS * ROWS - (foot.size() + (1 if not _sub_of.is_empty() else 0))
	for i in mini(main.size(), room):
		slots[i] = main[i]
	var start := COLS * ROWS - foot.size()
	if foot.size() <= COLS:
		start = COLS * (ROWS - 1)
	for i in foot.size():
		if start + i < slots.size():
			slots[start + i] = foot[i]
	for i in slots.size():
		var c: Variant = slots[i]
		if c == null:
			if not _sub_of.is_empty() and i == slots.size() - 1:
				var back := SD2IconButton.new("back", BTN)
				back.key_text = "Esc"
				back.pressed.connect(func(): close_sub())
				SD2Tooltip.attach(back, {"title": "Back"})
				_grid.add_child(back)
			else:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(BTN, BTN)
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_grid.add_child(gap)
			continue
		var id := str(c.get("id", ""))
		var b := SD2IconButton.new(str(c.get("icon", "diamond")), BTN)
		b.key_action = str(c.get("key", ""))
		b.pressed.connect(press.bind(id))
		SD2Tooltip.attach(b, _tip.bind(id))
		_grid.add_child(b)
		_buttons[id] = b


func _tip(id: String) -> Dictionary:
	var c := _find(id)
	if c.is_empty():
		return {}
	var tip := {"title": c.get("name", id), "key": c.get("key", ""), "body": c.get("desc", ""), "cost": c.get("cost", {})}
	if not bool(c.get("enabled", true)) and not str(c.get("reason", "")).is_empty():
		tip["warn"] = c["reason"]
	if bool(c.get("active", false)) and not bool(c.get("targeted", false)):
		tip["subtitle"] = "Current"
	return tip


## Carry out a command, as a click on its button would.
func press(id: String) -> void:
	var c := _find(id)
	if c.is_empty() or not bool(c.get("enabled", true)):
		SD2UI.sound("ui_deny", 0.5)
		return
	if not c.get("sub", []).is_empty():
		_sub_of = id
		_t = 0.0
		return
	if id == "scuttle" or id == "retire":
		if bool(SD2Settings.get_value("confirm_scuttle")) and _armed != id:
			_armed = id
			_armed_t = 3.0
			_t = 0.0
			return
		_armed = ""
	if id.begins_with("stance:"):
		bridge.send("stance", {"value": id.trim_prefix("stance:")})
	elif id.begins_with("formation:"):
		bridge.send("formation", {"value": id.trim_prefix("formation:")})
		_sub_of = ""
	elif id.begins_with("ability:"):
		bridge.send("ability", {"ability": id.trim_prefix("ability:")})
	else:
		bridge.send("order", {"order": id})
	_t = 0.0


func close_sub() -> bool:
	if _sub_of.is_empty():
		return false
	_sub_of = ""
	_t = 0.0
	return true


## A key went down: if it belongs to one of the commands (shown or inside
## a sub-menu), carry it out.
func try_hotkey(ev: InputEvent) -> bool:
	if not visible:
		return false
	for c in _commands:
		var all := [c]
		all.append_array(c.get("sub", []))
		for k in all:
			var action := str(k.get("key", ""))
			if not action.is_empty() and SD2Keys.pressed(ev, action):
				press(str(k.get("id", "")))
				return true
	return false


func button(id: String) -> Control:
	return _buttons.get(id)


func pending_order() -> String:
	for c in _commands:
		if bool(c.get("active", false)) and bool(c.get("targeted", false)):
			return str(c.get("id", ""))
	return ""
