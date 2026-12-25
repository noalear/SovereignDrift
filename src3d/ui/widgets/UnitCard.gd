## SD2UnitCard -- one ship (or one stack of a type) in the selection
## panel: its silhouette, hull and shield bars, group number and a pip
## when it is in trouble.
class_name SD2UnitCard
extends Control

signal clicked(shift: bool, ctrl: bool)

var unit_id: Variant = null
var stack_type := ""
var _icon := "frigate"
var _tex: Texture2D = null
var _hp := 1.0
var _shield := -1.0
var _group := 0
var _count := 0
var _rel := SD2UI.REL_OWN
var _alarm := false
var _vet := 0
var _lit := 0.0
var _time := 0.0


func _init(size_px: float = 56.0) -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	clip_contents = true


func show_unit(u: Dictionary) -> void:
	_icon = str(u.get("icon", "frigate"))
	_tex = u.get("portrait") as Texture2D
	_hp = float(u.get("hp", 0.0)) / maxf(float(u.get("hp_max", 1.0)), 1.0)
	_shield = float(u.get("shield", 0.0)) / float(u["shield_max"]) if float(u.get("shield_max", 0.0)) > 0.0 else -1.0
	_group = int(u.get("group", 0))
	_rel = SD2Settings.relation_color(str(u.get("relation", "own")))
	_alarm = str(u.get("status", "")).to_lower().contains("under attack")
	_vet = int(u.get("veterancy", 0))
	_count = 0
	queue_redraw()


func show_stack(u: Dictionary, count: int, hp: float) -> void:
	_icon = str(u.get("icon", "frigate"))
	_tex = u.get("portrait") as Texture2D
	_hp = hp
	_shield = -1.0
	_group = 0
	_count = count
	_rel = SD2Settings.relation_color(str(u.get("relation", "own")))
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		SD2UI.sound("ui_click", 0.5)
		clicked.emit(ev.shift_pressed, ev.ctrl_pressed)
		accept_event()
	elif ev.is_action_pressed("ui_accept"):
		clicked.emit(false, false)
		accept_event()


func _process(delta: float) -> void:
	_time += delta
	var over := get_global_rect().has_point(get_global_mouse_position()) and is_visible_in_tree()
	var want := 1.0 if over or has_focus() else 0.0
	if not is_equal_approx(_lit, want) or _alarm:
		_lit = move_toward(_lit, want, delta * 9.0)
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, SD2UI.WELL.lerp(SD2UI.GLASS_LIT, _lit * 0.7))
	var edge := SD2UI.EDGE.lerp(SD2UI.EDGE_LIT, _lit)
	if _alarm:
		edge = SD2UI.RED.lerp(SD2UI.EDGE, 0.5 + 0.5 * sin(_time * 8.0))
	draw_rect(r, edge, false, 1.0)
	var bars := 9.0 if _shield >= 0.0 else 6.0
	var pad := size.x * 0.14
	if _tex != null and size.x >= 40.0:
		# the ship's picture, with a line in its owner's colour under it
		var pr := Rect2(1, 1, size.x - 2, size.y - 2 - bars)
		var s := minf(pr.size.x / _tex.get_width(), pr.size.y / _tex.get_height()) * 1.2
		var ts := Vector2(_tex.get_size()) * s
		var v := lerpf(0.88, 1.0, _lit)
		draw_texture_rect(_tex, Rect2(pr.position + (pr.size - ts) * 0.5, ts), false, Color(v, v, v) if _hp > 0.3 else Color(1.0, 0.7, 0.7))
		draw_rect(Rect2(2, size.y - bars - 3.0, size.x - 4, 1), Color(_rel, 0.6))
	else:
		SD2Icons.draw(self, _icon, Rect2(pad, pad * 0.6, size.x - pad * 2.0, size.y - pad * 1.2 - bars), _rel if _hp > 0.3 else _rel.lerp(SD2UI.RED, 0.5), SD2UI.WELL)
	# hull along the foot, shields above it
	var hy := size.y - 5.0
	draw_rect(Rect2(2, hy, size.x - 4, 3), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(2, hy, (size.x - 4) * clampf(_hp, 0.0, 1.0), 3), SD2Settings.health_color(_hp))
	if _shield >= 0.0:
		draw_rect(Rect2(2, hy - 4, size.x - 4, 2), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(2, hy - 4, (size.x - 4) * clampf(_shield, 0.0, 1.0), 2), SD2UI.CYAN)
	var f := SD2UI.font("num")
	if _group > 0:
		draw_string(f, Vector2(3, 13), str(_group % 10), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SD2UI.AMBER)
	if _count > 0:
		var t := "x%d" % _count
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_rect(Rect2(size.x - w - 6, 0, w + 6, 18), Color(0, 0.02, 0.05, 0.9))
		draw_string(f, Vector2(size.x - w - 3, 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, SD2UI.INK)
	for i in _vet:
		SD2Icons.draw(self, "chevron", Rect2(size.x - 12 - i * 8, 1, 10, 10), SD2UI.AMBER)
	if has_focus():
		draw_rect(r, Color(1.0, 0.92, 0.7, 0.9), false, 2.0)
