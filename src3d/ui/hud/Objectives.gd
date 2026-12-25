## SD2Objectives -- the mission's goals in the corner: ticked when done,
## struck when failed, with a progress line where the game gives one.
## The header folds the list away.
class_name SD2Objectives
extends PanelContainer

const REFRESH := 0.4

var bridge: SD2UIBridge
var folded := false
var _t := 0.0
var _list: VBoxContainer
var _rows := {}
var _fold_icon: SD2IconRect
var _done_before := {}
var _head_label: Label


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "Objectives"
	custom_minimum_size = Vector2(300, 0)
	add_theme_stylebox_override("panel", SD2UI.box(Color(0.016, 0.036, 0.075, 0.74), Color(SD2UI.EDGE, 0.2), 1, 6, 10.0))
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col := SD2UI.vbox(6)
	add_child(col)
	var head := SD2UI.hbox(6)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	head.add_child(SD2IconRect.new("objective", 16, SD2UI.AMBER))
	_head_label = SD2UI.caption("Objectives", SD2UI.DIM, SD2UI.SIZE_TINY)
	_head_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_head_label)
	head.add_child(SD2KeyCap.new("sd2_objectives", 12))
	_fold_icon = SD2IconRect.new("up", 14, SD2UI.MUTE)
	head.add_child(_fold_icon)
	head.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			toggle())
	col.add_child(head)
	_list = SD2UI.vbox(6)
	col.add_child(_list)
	bridge.changed.connect(func(what): if what == "objectives" or what == "all": _t = 0.0)


func toggle() -> void:
	folded = not folded
	_list.visible = not folded
	_fold_icon.icon = "down" if folded else "up"


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	var list := bridge.objectives()
	visible = not list.is_empty()
	var seen := {}
	var open := 0
	for o in list:
		var id := str(o.get("id", o.get("text", "")))
		seen[id] = true
		var row: Dictionary = _rows.get(id, {})
		if row.is_empty():
			row = _make_row()
			_rows[id] = row
			_list.add_child(row["root"])
		var done := bool(o.get("done", false))
		var failed := bool(o.get("failed", false))
		var optional := bool(o.get("optional", false))
		var note := bool(o.get("note", false))
		if not done and not failed and not optional and not note:
			open += 1
		var how := look(o)
		(row["icon"] as SD2IconRect).icon = how["icon"]
		(row["icon"] as SD2IconRect).color = how["color"]
		var text := row["text"] as Label
		text.text = how["text"]
		text.add_theme_color_override("font_color", how["ink"])
		var prog := float(o.get("progress", -1.0))
		var bar := row["bar"] as SD2Bar
		bar.visible = prog >= 0.0 and not done and not failed
		bar.value = maxf(prog, 0.0)
		var detail := row["detail"] as Label
		detail.text = str(o.get("detail", ""))
		detail.visible = not detail.text.is_empty() and not done
		if done and not _done_before.get(id, false) and _done_before.has(id):
			SD2UI.sound("ui_good", 0.7)
			bridge.push_alert("objective", "Objective complete: %s" % str(o.get("text", "")), "good")
		_done_before[id] = done
	for id in _rows.keys():
		if not seen.has(id):
			_rows[id]["root"].queue_free()
			_rows.erase(id)
			_done_before.erase(id)
	_head_label.text = "OBJECTIVES" + ("  (%d)" % open if folded and open > 0 else "")


## How one objective row is drawn, the same in the corner list, the pause
## menu and the end screen: {icon, color, text, ink}.  A row marked "note"
## is a standing remark from the mode (the hunt, the holds), not a goal:
## it is never a "Bonus", and it turns amber while it warns.
static func look(o: Dictionary) -> Dictionary:
	var done := bool(o.get("done", false))
	var failed := bool(o.get("failed", false))
	var optional := bool(o.get("optional", false))
	var words := str(o.get("text", ""))
	if bool(o.get("note", false)) and not done and not failed:
		var warn := bool(o.get("warn", false))
		return {"icon": "warn" if warn else "info", "color": SD2UI.AMBER if warn else SD2UI.MUTE, "text": words,
			"ink": SD2UI.AMBER if warn else SD2UI.DIM}
	return {"icon": "check" if done else ("cancel" if failed else "diamond"),
		"color": SD2UI.GREEN if done else (SD2UI.RED if failed else (SD2UI.MUTE if optional else SD2UI.AMBER)),
		"text": ("Bonus: " if optional else "") + words,
		"ink": SD2UI.MUTE if done or failed else (SD2UI.DIM if optional else SD2UI.INK)}


func _make_row() -> Dictionary:
	var root := SD2UI.hbox(8)
	var icon := SD2IconRect.new("diamond", 14, SD2UI.AMBER)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.custom_minimum_size = Vector2(14, 20)
	root.add_child(icon)
	var col := SD2UI.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var text := SD2UI.label("", SD2UI.SIZE_SMALL + 2, SD2UI.INK, "label")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(text)
	var bar := SD2Bar.new(4.0, SD2UI.AMBER)
	col.add_child(bar)
	var detail := SD2UI.number("", SD2UI.SIZE_TINY, SD2UI.MUTE)
	col.add_child(detail)
	root.add_child(col)
	return {"root": root, "icon": icon, "text": text, "bar": bar, "detail": detail}


func row_count() -> int:
	return _rows.size()
