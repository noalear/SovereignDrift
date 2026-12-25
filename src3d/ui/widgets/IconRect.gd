## SD2IconRect -- one interface icon in a box: a vector icon by id, or a
## texture when the game supplies art for it.
class_name SD2IconRect
extends Control

var icon := "diamond": set = set_icon
var color := SD2UI.INK: set = set_color
var texture: Texture2D = null: set = set_texture
var pad := 0.0


func _init(id: String = "diamond", size_px: float = 24.0, c: Color = SD2UI.INK) -> void:
	icon = id
	color = c
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func set_icon(v: String) -> void:
	if icon != v:
		icon = v
		queue_redraw()


func set_color(v: Color) -> void:
	if color != v:
		color = v
		queue_redraw()


func set_texture(v: Texture2D) -> void:
	texture = v
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	if texture != null:
		var s := minf(r.size.x / texture.get_width(), r.size.y / texture.get_height())
		var ts := Vector2(texture.get_size()) * s
		draw_texture_rect(texture, Rect2(r.position + (r.size - ts) * 0.5, ts), false, Color(1, 1, 1, color.a))
	else:
		SD2Icons.draw(self, icon, r, color)
