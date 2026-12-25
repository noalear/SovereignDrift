## SD2KeyCap -- the key (or pad button) bound to an action, drawn as a
## small cap.  It follows rebinding and the keyboard / gamepad switch.
class_name SD2KeyCap
extends Control

var action := "": set = set_action
var text := ""                 # fixed text instead of an action's key
var font_size := 14
var dim := false
var _shown := ""
var _rev := -1
var _pad := false

static var pad_mode := false   # the player's last input came from a gamepad


func _init(a: String = "", size_px: int = 14) -> void:
	action = a
	font_size = size_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func set_action(a: String) -> void:
	action = a
	_rev = -1


func _process(_delta: float) -> void:
	if _rev != SD2Keys.revision or _pad != pad_mode:
		_rev = SD2Keys.revision
		_pad = pad_mode
		_shown = text if not text.is_empty() else SD2Keys.hint(action, pad_mode)
		var f := SD2UI.font("label")
		var w := f.get_string_size(_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		custom_minimum_size = Vector2(maxf(w + 10.0, font_size + 8.0), font_size + 6.0) if not _shown.is_empty() else Vector2.ZERO
		visible = not _shown.is_empty() and bool(SD2Settings.get_value("key_hints"))
		queue_redraw()


func _draw() -> void:
	if _shown.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	var a := 0.55 if dim else 1.0
	draw_rect(r, Color(0.0, 0.02, 0.05, 0.85 * a))
	draw_rect(r, Color(SD2UI.EDGE_STRONG, 0.7 * a), false, 1.0)
	draw_rect(Rect2(0, size.y - 2, size.x, 2), Color(SD2UI.EDGE_STRONG, 0.5 * a))
	var f := SD2UI.font("label")
	var w := f.get_string_size(_shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(f, Vector2((size.x - w) * 0.5, size.y * 0.5 + font_size * 0.34), _shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(SD2UI.INK, a))
