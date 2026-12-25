## SD2PadCursor -- the gamepad's pointer: a reticle fixed at the middle of
## the view.  The sticks move the camera under it; one button selects what
## it is on, another gives the smart order there.
class_name SD2PadCursor
extends Control

var active := false
var _t := 0.0
var _pulse := 0.0


func _init() -> void:
	name = "PadCursor"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Where the reticle points, in viewport pixels.
func point() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5


func pulse() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(_pulse - delta * 4.0, 0.0)
	if visible != active:
		visible = active
	if active:
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var col := Color(SD2UI.INK, 0.9)
	var r := 13.0 + _pulse * 8.0
	draw_arc(c, r, 0, TAU, 32, Color(0, 0, 0, 0.5), 4.0, true)
	draw_arc(c, r, 0, TAU, 32, col, 1.6, true)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * (r + 3.0), c + d * (r + 10.0), col, 1.6)
	draw_circle(c, 1.8, SD2UI.AMBER)
	var f := SD2UI.font("label")
	var y := c.y + r + 30.0
	var a := SD2Keys.hint("sd2_pad_select", true)
	var x := SD2Keys.hint("sd2_pad_order", true)
	var text := "%s select    %s order" % [a, x]
	draw_string(f, Vector2(c.x - 100.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 13, Color(SD2UI.DIM, 0.55 + 0.25 * sin(_t * 2.0)))
