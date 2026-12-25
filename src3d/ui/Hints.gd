## SD2Hints -- one short tip the first time something new comes up.
##
## Each hint is tied to something the player has just done or seen (a
## bridge event), is shown once ever, and comes up as a quiet line under
## the top bar, or under the window when a screen is open.  The list is short on purpose: the tutorial teaches,
## these only catch the things people miss.  Off in Settings > Game.
class_name SD2Hints
extends Control

const SHOW_TIME := 11.0

## id -> {on: bridge event (a trailing * matches any ending), text ({action} becomes its key), after: seconds to wait}
const HINTS := {
	"help": {"on": "start", "after": 6.0, "text": "{sd2_help} lists every control. {sd2_pause} pauses the game."},
	"groups": {"on": "selection_many", "after": 1.5, "text": "Ctrl + a number saves these ships as a group. The number alone calls them back; twice looks at them."},
	"move_height": {"on": "cmd:order_move", "text": "With the movement disc up, hold Shift and move the mouse to set height. Click to send."},
	"build": {"on": "screen:build", "text": "Shift + click queues five. Right click a ship takes one back out. The queue keeps running with this screen closed."},
	"research": {"on": "screen:research", "text": "Pick a project and press Enter. You can line up several: they run one after another."},
	"fleet": {"on": "screen:fleet", "text": "Tick ships here to select them. Double-click one to fly the camera to it."},
	"sensors": {"on": "sensors_on", "text": "You can select and give orders in the sensors view. {sd2_sensors} drops back to where you were."},
	"harvest": {"on": "built:collector", "text": "{sd2_order_harvest} sends collectors to the nearest field. The amber count in the top bar is support ships with nothing to do: click it, or press {sd2_select_idle}, to find them."},
	"attacked": {"on": "alert:under_attack", "text": "{sd2_last_alert} jumps the camera to the last alert. The arrow at the edge of the screen points at it: click it to fly there."},
	"stance": {"on": "order:attack", "after": 2.0, "text": "Tactics change how ships fight: {sd2_stance_aggressive} chases what it sees, {sd2_stance_neutral} returns fire and keeps formation, {sd2_stance_passive} never fires."},
}

var bridge: SD2UIBridge
var ui: SD2GameUI
var _waiting: Array = []          # [{id, left}]
var _quiet := 0.0                 # no two hints on top of each other
var _toast: PanelContainer
var _label: Label
var _age := 99.0
var current := ""                 # the hint on screen, if any


func _init(b: SD2UIBridge, game_ui: SD2GameUI) -> void:
	bridge = b
	ui = game_ui
	name = "Hints"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_toast = SD2UI.panel("Solid")
	var sb := SD2UI.glass(true, 6, 9.0)
	sb.border_color = Color(SD2UI.CYAN, 0.55)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 16.0
	_toast.add_theme_stylebox_override("panel", sb)
	_toast.mouse_filter = Control.MOUSE_FILTER_STOP
	_toast.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_toast.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_age = maxf(_age, SHOW_TIME - 0.3))
	var row := SD2UI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(SD2IconRect.new("info", 18, SD2UI.CYAN))
	row.add_child(SD2UI.caption("Tip", SD2UI.CYAN, SD2UI.SIZE_TINY))
	_label = SD2UI.label("", SD2UI.SIZE_SMALL + 2, SD2UI.INK)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 100
	row.add_child(_label)
	_toast.add_child(row)
	_toast.visible = false
	add_child(_toast)
	bridge.event.connect(_on_event)
	bridge.alert.connect(_on_alert)
	_on_event("start", {})


func _on_alert(data: Dictionary) -> void:
	_on_event("alert:" + str(data.get("kind", "")), {})


func _on_event(id: String, data: Dictionary) -> void:
	if id == "selection" and int(data.get("count", 0)) >= 4:
		id = "selection_many"
	elif id == "sensors" and bool(data.get("on", false)):
		id = "sensors_on"
	if id.begins_with("hint:"):
		return
	for hid: String in HINTS:
		var h: Dictionary = HINTS[hid]
		if str(h["on"]) != id or SD2Settings.hint_seen(hid):
			continue
		if _waiting.any(func(w): return w["id"] == hid):
			continue
		_waiting.append({"id": hid, "left": float(h.get("after", 0.6))})


func _process(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	_age += delta
	if _toast.visible:
		_toast.modulate.a = clampf(_age * 4.0, 0.0, 1.0) * clampf((SHOW_TIME - _age) * 2.0, 0.0, 1.0)
		if _age >= SHOW_TIME:
			_toast.visible = false
			current = ""
		else:
			# one line when it fits, else wrapped; centred under the top bar
			var wide := minf(_label.get_theme_font("font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label.get_theme_font_size("font_size")).x + 4.0, minf(size.x - 200.0, 1100.0))
			_label.custom_minimum_size.x = wide
			_toast.size = Vector2.ZERO
			_toast.position = Vector2((size.x - _toast.size.x) * 0.5, toast_y(_toast.get_combined_minimum_size().y)).round()
	if _waiting.is_empty():
		return
	if not bool(SD2Settings.get_value("tutorial_hints")) or (ui.tutorial != null and is_instance_valid(ui.tutorial)) or not bool(bridge._ask("ui_hints_allowed", true)):
		_waiting.clear()          # a lesson is running, or the player wants no tips
		return
	for w in _waiting:
		w["left"] -= delta
	if _quiet > 0.0 or ui.hud_hidden:
		return
	for i in _waiting.size():
		if float(_waiting[i]["left"]) <= 0.0:
			var hid: String = _waiting[i]["id"]
			_waiting.remove_at(i)
			show_hint(hid)
			return


## Where the tip sits: under the top bar, or under the open window when a
## screen is up, so it never lies across a window's title.
func toast_y(tall: float) -> float:
	if ui != null and ui.screen != null and is_instance_valid(ui.screen):
		return size.y - tall - 18.0
	return 54.0


func show_hint(hid: String) -> void:
	if not HINTS.has(hid) or SD2Settings.hint_seen(hid):
		return
	SD2Settings.mark_hint(hid)
	_quiet = SHOW_TIME + 3.0
	current = hid
	_label.text = SD2Tutorial.fill_keys(str(HINTS[hid]["text"]))
	_age = 0.0
	_toast.modulate.a = 0.0
	_toast.visible = true
	SD2UI.sound("ui_hover", 0.6)
	bridge.emit_event("hint:" + hid, {})
