## SD2Bar -- a thin value bar: hull, shields, progress.  It can be cut
## into segments, show a ghost of a recent loss, and pulse when low.
class_name SD2Bar
extends Control

var value := 1.0: set = set_value          # 0..1
var color := SD2UI.GREEN: set = set_color
var back := Color(0.0, 0.01, 0.03, 0.85)
var segments := 0                            # 0 = one piece
var auto_health := false                     # colour follows the value: green, amber, red
var ghost := 1.0                             # trails behind a falling value
var show_ghost := false
var skew := 0.0                              # slants the ends, in pixels


func _init(height: float = 6.0, c: Color = SD2UI.GREEN) -> void:
	color = c
	custom_minimum_size = Vector2(20, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if not is_equal_approx(v, value):
		if v > ghost:
			ghost = v
		value = v
		queue_redraw()
		if show_ghost:
			set_process(true)


func set_color(c: Color) -> void:
	if c != color:
		color = c
		queue_redraw()


func _ready() -> void:
	set_process(show_ghost)


func _process(delta: float) -> void:
	if ghost > value:
		ghost = maxf(value, ghost - delta * 0.35)
		queue_redraw()
	else:
		set_process(false)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), back)
	var c := SD2Settings.health_color(value) if auto_health else color
	if show_ghost and ghost > value:
		draw_rect(Rect2(w * value, 0, w * (ghost - value), h), Color(1, 1, 1, 0.55))
	if value > 0.0:
		draw_rect(Rect2(0, 0, w * value, h), c)
		draw_rect(Rect2(0, 0, w * value, maxf(h * 0.35, 1.0)), Color(1, 1, 1, 0.16))
	if segments > 1:
		for i in range(1, segments):
			var x := roundf(w * i / segments)
			draw_rect(Rect2(x, 0, 1, h), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(0, 0, w, h), Color(c, 0.35), false, 1.0)
