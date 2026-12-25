## SD2Alerts -- the event feed: build finished, research done, ships under
## attack.  Each alert slides in, stays a few seconds and fades.  Clicking
## one (or pressing the "last alert" key) jumps the camera to where it
## happened.
class_name SD2Alerts
extends VBoxContainer

const MAX := 6
const COLORS := {"info": SD2UI.CYAN, "good": SD2UI.GREEN, "warn": SD2UI.AMBER, "danger": SD2UI.RED, "bad": SD2UI.RED}
const ICONS := {"build_done": "build", "research_done": "science", "under_attack": "warn", "contact": "sensors", "no_funds": "ore",
	"field_low": "harvest", "unit_lost": "wreck", "objective": "objective", "saved": "save", "hyperspace": "hyperspace"}

var bridge: SD2UIBridge
var _items: Array = []       # {node, age, life, data}
var _last: Dictionary = {}
var _recent := {}            # text -> time, so a burst of the same alert shows once


class Item extends PanelContainer:
	signal clicked()
	var color := SD2UI.CYAN

	func _init(data: Dictionary, c: Color, icon: String) -> void:
		color = c
		var sb := SD2UI.box(Color(0.016, 0.036, 0.075, 0.86), Color(c, 0.35), 1, 4, 7.0)
		sb.border_width_left = 4
		sb.border_color = c
		add_theme_stylebox_override("panel", sb)
		custom_minimum_size = Vector2(300, 0)
		var has_place: bool = data.get("pos") != null or data.get("unit") != null
		mouse_filter = Control.MOUSE_FILTER_STOP if has_place else Control.MOUSE_FILTER_IGNORE
		if has_place:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var row := SD2UI.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(SD2IconRect.new(icon, 20, c))
		var text := SD2UI.label(str(data.get("text", "")), SD2UI.SIZE_SMALL + 2, SD2UI.INK, "label")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		if has_place:
			row.add_child(SD2IconRect.new("focus", 14, SD2UI.MUTE))
		add_child(row)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "Alerts"
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	bridge.alert.connect(push)


func push(data: Dictionary) -> void:
	var text := str(data.get("text", ""))
	if text.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _recent.has(text) and now - float(_recent[text]) < 4.0:
		return
	_recent[text] = now
	var sev := str(data.get("severity", "info"))
	var color: Color = COLORS.get(sev, SD2UI.CYAN)
	var icon: String = ICONS.get(str(data.get("kind", "")), "warn" if sev in ["danger", "bad", "warn"] else "info")
	var item := Item.new(data, color, icon)
	item.clicked.connect(jump.bind(data))
	add_child(item)
	item.modulate.a = 0.0
	_items.append({"node": item, "age": 0.0, "life": float(SD2Settings.get_value("alert_time")) * (1.5 if sev in ["danger", "bad"] else 1.0), "data": data})
	if data.get("pos") != null or data.get("unit") != null:
		_last = data
	while _items.size() > MAX:
		var old: Dictionary = _items.pop_front()
		old["node"].queue_free()
	match sev:
		"danger", "bad": SD2UI.sound("ui_alert", 0.8)
		"good": SD2UI.sound("ui_good", 0.6)
		_: SD2UI.sound("ui_notify", 0.5)


func jump(data: Dictionary) -> void:
	if data.get("unit") != null and not bridge.unit(data["unit"]).is_empty():
		bridge.send("focus", {"id": data["unit"]})
	elif data.get("pos") is Vector2:
		bridge.send("camera_to", {"pos": data["pos"]})


func jump_to_last() -> bool:
	if _last.is_empty():
		return false
	jump(_last)
	return true


func count() -> int:
	return _items.size()


func _process(delta: float) -> void:
	var keep := []
	for it in _items:
		it["age"] += delta
		var node: Control = it["node"]
		var a := clampf(it["age"] * 5.0, 0.0, 1.0) * clampf((it["life"] - it["age"]) * 1.5, 0.0, 1.0)
		node.modulate.a = a
		if it["age"] >= it["life"]:
			node.queue_free()
		else:
			keep.append(it)
	_items = keep
