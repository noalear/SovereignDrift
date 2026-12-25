## SD2ProductionStrip -- what the yards and labs are doing, down the right
## edge: one row per busy shipyard (what it is building, how far along,
## how many more are queued) and one per research project.  Clicking a row
## opens the screen that manages it.
class_name SD2ProductionStrip
extends VBoxContainer

signal open_build(producer_id: Variant)
signal open_research()

const REFRESH := 0.2

var bridge: SD2UIBridge
var _t := 0.0
var _rows := {}      # key -> Row


class Row extends PanelContainer:
	signal clicked()
	var icon: SD2IconRect
	var title: Label
	var sub: Label
	var bar: SD2Bar
	var more: Label

	func _init(accent: Color) -> void:
		var sb := SD2UI.box(Color(0.016, 0.036, 0.075, 0.82), SD2UI.EDGE, 1, 5, 6.0)
		sb.border_width_left = 3
		sb.border_color = Color(accent, 0.7)
		add_theme_stylebox_override("panel", sb)
		custom_minimum_size = Vector2(230, 0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var row := SD2UI.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		icon = SD2IconRect.new("frigate", 30, accent)
		row.add_child(icon)
		var col := SD2UI.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := SD2UI.hbox(4)
		title = SD2UI.label("", SD2UI.SIZE_SMALL + 1, SD2UI.INK, "label")
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		top.add_child(title)
		more = SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.AMBER)
		top.add_child(more)
		col.add_child(top)
		bar = SD2Bar.new(5.0, accent)
		col.add_child(bar)
		sub = SD2UI.label("", SD2UI.SIZE_TINY, SD2UI.MUTE)
		sub.clip_text = true
		col.add_child(sub)
		row.add_child(col)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			SD2UI.sound("ui_click", 0.5)
			clicked.emit()
			accept_event()


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "ProductionStrip"
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	var seen := {}
	for p in bridge.producers():
		var q: Array = p.get("queue", [])
		if q.is_empty():
			continue
		var key := "b:%s" % str(p.get("id"))
		seen[key] = true
		var row: Row = _rows.get(key)
		if row == null:
			row = Row.new(SD2UI.CYAN)
			var pid: Variant = p.get("id")
			row.clicked.connect(func(): open_build.emit(pid))
			SD2Tooltip.attach(row, {"title": "Build queue", "key": "sd2_build", "body": "Click to open the build manager for this shipyard."})
			_rows[key] = row
			add_child(row)
		var job: Dictionary = q[0]
		var t := bridge.unit_type(str(job.get("type", "")))
		row.icon.icon = str(t.get("icon", "frigate"))
		row.title.text = str(t.get("name", job.get("type", "")))
		row.bar.value = float(job.get("progress", 0.0))
		row.bar.color = SD2UI.AMBER if bool(job.get("paused", false)) else SD2UI.CYAN
		row.more.text = "+%d" % (q.size() - 1) if q.size() > 1 else ""
		row.sub.text = "%s   %s" % [str(p.get("name", "")), "Paused" if bool(job.get("paused", false)) else SD2UI.clock(float(job.get("remaining", 0.0)))]
	var research := bridge.research()
	for id in research.get("active", []):
		var key := "r:%s" % str(id)
		seen[key] = true
		var row: Row = _rows.get(key)
		if row == null:
			row = Row.new(SD2UI.VIOLET)
			row.clicked.connect(func(): open_research.emit())
			SD2Tooltip.attach(row, {"title": "Research", "key": "sd2_research", "body": "Click to open the technology tree."})
			_rows[key] = row
			add_child(row)
		var t := bridge.tech_by_id(str(id))
		row.icon.icon = str(t.get("icon", "science"))
		row.title.text = str(t.get("name", id))
		var prog := float(t.get("progress", 0.0))
		row.bar.value = prog
		var queued: int = research.get("queue", []).size()
		row.more.text = "+%d" % queued if queued > 0 and id == research["active"][0] else ""
		row.sub.text = "Research   %s" % SD2UI.clock((1.0 - prog) * float(t.get("time", 0.0)))
	for key in _rows.keys():
		if not seen.has(key):
			_rows[key].queue_free()
			_rows.erase(key)
