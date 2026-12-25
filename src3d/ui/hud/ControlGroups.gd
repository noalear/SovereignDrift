## SD2ControlGroups -- the row of group tabs over the selection panel.
## Each shows its number, the biggest ship in it, how many and how hurt.
## Click selects, Shift+click adds, a second click jumps the camera there.
## The number keys are handled by SD2GameUI.
class_name SD2ControlGroups
extends HBoxContainer

const REFRESH := 0.25

var bridge: SD2UIBridge
var _t := 0.0
var _tabs := {}       # n -> Tab
var _last := {"n": -1, "t": 0.0}


class Tab extends Control:
	signal clicked(shift: bool)
	var n := 1
	var count := 0
	var icon := "frigate"
	var hp := 1.0
	var lit := 0.0
	var current := false

	func _init() -> void:
		custom_minimum_size = Vector2(64, 30)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			SD2UI.sound("ui_click", 0.5)
			clicked.emit(ev.shift_pressed)
			accept_event()

	func _process(delta: float) -> void:
		var over := get_global_rect().has_point(get_global_mouse_position()) and is_visible_in_tree()
		var want := 1.0 if over else 0.0
		if not is_equal_approx(lit, want):
			lit = move_toward(lit, want, delta * 9.0)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := SD2UI.GLASS.lerp(SD2UI.GLASS_LIT, lit)
		if current:
			bg = Color(0.1, 0.3, 0.5, 0.95)
		var shape := PackedVector2Array([Vector2(6, 0), Vector2(size.x - 6, 0), Vector2(size.x, size.y), Vector2(0, size.y)])
		draw_colored_polygon(shape, bg)
		shape.append(shape[0])
		draw_polyline(shape, SD2UI.CYAN if current else SD2UI.EDGE.lerp(SD2UI.EDGE_LIT, lit), 1.0, true)
		var f := SD2UI.font("num")
		draw_string(f, Vector2(9, 20), str(n % 10), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, SD2UI.AMBER)
		SD2Icons.draw(self, icon, Rect2(22, 4, 20, 20), SD2UI.INK if current else SD2UI.DIM, bg)
		draw_string(f, Vector2(44, 19), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SD2UI.INK)
		draw_rect(Rect2(4, size.y - 3, size.x - 8, 2), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(4, size.y - 3, (size.x - 8) * clampf(hp, 0.0, 1.0), 2), SD2Settings.health_color(hp))


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "ControlGroups"
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	refresh()


func refresh() -> void:
	var groups := bridge.groups()
	var seen := {}
	var sel := bridge.selection()
	for g in groups:
		var n := int(g.get("n", 0))
		seen[n] = true
		if not _tabs.has(n):
			var tab := Tab.new()
			tab.n = n
			tab.clicked.connect(_clicked.bind(n))
			SD2Tooltip.attach(tab, {"title": "Control group %d" % (n % 10), "body": "Click to select. Shift+click adds it to the selection. Click again to jump to it.\nCtrl+%d sets the group from the current selection." % (n % 10)})
			_tabs[n] = tab
			add_child(tab)
			_sort()
		var t: Tab = _tabs[n]
		t.count = int(g.get("count", 0))
		t.icon = str(g.get("icon", "frigate"))
		t.hp = float(g.get("hp", 1.0))
		t.current = bool(g.get("selected", false)) if g.has("selected") else (sel.size() == t.count and _all_in_group(sel, n))
		t.queue_redraw()
	for n in _tabs.keys():
		if not seen.has(n):
			_tabs[n].queue_free()
			_tabs.erase(n)


func _all_in_group(sel: Array, n: int) -> bool:
	if sel.is_empty():
		return false
	for id in sel:
		if int(bridge.unit(id).get("group", 0)) != n:
			return false
	return true


func _sort() -> void:
	var keys := _tabs.keys()
	keys.sort_custom(func(a, b): return (a if a != 0 else 10) < (b if b != 0 else 10))
	for i in keys.size():
		move_child(_tabs[keys[i]], i)


func _clicked(shift: bool, n: int) -> void:
	press(n, shift)


## Select group n; a second press within half a second jumps to it.
func press(n: int, add: bool = false) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	bridge.send("group_select", {"n": n, "add": add})
	if _last["n"] == n and now - float(_last["t"]) < 0.5:
		bridge.send("focus_selection")
	_last = {"n": n, "t": now}
	_t = 0.0


func tab(n: int) -> Control:
	return _tabs.get(n)
