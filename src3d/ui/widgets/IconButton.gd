## SD2IconButton -- a square HUD button drawn by hand: an icon, its key in
## the corner, a lit frame when its order is active, a sweep while it
## cools down, and a count badge.  Used by the command bar, the build
## grid and the toolbars.
class_name SD2IconButton
extends BaseButton

var icon := "diamond"
var texture: Texture2D = null
var key_action := ""          # shows this action's key in the corner
var key_text := ""            # or this fixed text
var active := false           # the order is the current one
var cooldown := 0.0           # 0..1 of the button is swept dark
var progress := -1.0          # 0..1 draws a progress strip at the foot
var badge := ""               # a count in the top-right corner
var caption := ""             # small text under the icon (inside the button)
var tint := SD2UI.INK
var accent := SD2UI.CYAN
var locked := false           # a padlock over the icon
var warn := false             # amber frame: cannot afford
var _lit := 0.0
var _rev := -1
var _key := ""


func _ready() -> void:
	clip_contents = true


func _init(icon_id: String = "diamond", size_px: float = 64.0) -> void:
	icon = icon_id
	custom_minimum_size = Vector2(size_px, size_px)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	SD2UI.wire_sounds(self)


func _process(delta: float) -> void:
	var want := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	if not is_equal_approx(_lit, want):
		_lit = move_toward(_lit, want, delta * 9.0)
		queue_redraw()
	if _rev != SD2Keys.revision:
		_rev = SD2Keys.revision
		_key = key_text if not key_text.is_empty() else SD2Keys.hint(key_action, SD2KeyCap.pad_mode)
		queue_redraw()


func refresh() -> void:
	_rev = -1
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var down := button_pressed or (is_pressed() and not disabled)
	var bg := SD2UI.WELL.lerp(SD2UI.GLASS_LIT, _lit * 0.8)
	if active:
		bg = Color(0.1, 0.32, 0.52, 0.95)
	if down:
		bg = Color(0.14, 0.4, 0.64, 0.98)
	if disabled:
		bg = Color(0.015, 0.025, 0.045, 0.8)
	var cut := minf(7.0, size.x * 0.14)
	var shape := PackedVector2Array([Vector2(cut, 0), Vector2(size.x, 0), Vector2(size.x, size.y - cut), Vector2(size.x - cut, size.y), Vector2(0, size.y), Vector2(0, cut)])
	draw_colored_polygon(shape, bg)
	var edge := SD2UI.EDGE.lerp(SD2UI.EDGE_LIT, _lit)
	if active:
		edge = accent
	if warn and not disabled:
		edge = edge.lerp(SD2UI.AMBER, 0.8)
	if disabled:
		edge = Color(SD2UI.EDGE, 0.1)
	var outline := shape.duplicate()
	outline.append(shape[0])
	draw_polyline(outline, edge, 2.0 if active else 1.0, true)
	if active:
		draw_rect(Rect2(cut, 0, size.x - cut, 3), accent)
	# the icon
	var has_caption := not caption.is_empty()
	var pad := size.x * 0.2
	var ir := Rect2(Vector2(pad, pad * (0.6 if has_caption else 1.0)), size - Vector2(pad, pad) * 2.0)
	var ic := tint
	if disabled:
		ic = SD2UI.FAINT
	elif not active:
		ic = tint.lerp(Color.WHITE, _lit * 0.4)
		ic.a = lerpf(0.82, 1.0, _lit)
	if texture != null:
		# a picture fills the button; the glyph it replaces needed the margin
		var pr := r.grow(-3.0)
		var s := minf(pr.size.x / texture.get_width(), pr.size.y / texture.get_height()) * 1.18
		var ts := Vector2(texture.get_size()) * s
		var v := 0.32 if disabled else lerpf(0.86, 1.0, _lit)
		draw_texture_rect(texture, Rect2(pr.position + (pr.size - ts) * 0.5, ts), false, Color(v, v, v, 0.75 if disabled else 1.0))
	else:
		SD2Icons.draw(self, icon, ir, ic, bg)
	if locked:
		var lr := Rect2(size * 0.5 - Vector2(11, 11), Vector2(22, 22))
		draw_rect(lr.grow(3), Color(0, 0, 0, 0.6))
		SD2Icons.draw(self, "lock", lr, SD2UI.MUTE, Color(0, 0, 0, 0.9))
	var f := SD2UI.font("label")
	if has_caption:
		var cs := 12 if size.x < 72 else 13
		var cw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
		draw_string(f, Vector2(maxf((size.x - cw) * 0.5, 3.0), size.y - 6.0), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 6.0, cs, SD2UI.FAINT if disabled else SD2UI.DIM)
	# the key in the top-left corner
	if not _key.is_empty() and bool(SD2Settings.get_value("key_hints")) and _key.length() <= 6:
		var ks := 12
		draw_string(f, Vector2(cut + 1.0, 13.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, ks, Color(SD2UI.AMBER, 0.35 if disabled else 0.95))
	if not badge.is_empty():
		var nf := SD2UI.font("num")
		var bw := nf.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_rect(Rect2(size.x - bw - 8.0, 1.0, bw + 7.0, 17.0), Color(0, 0.02, 0.05, 0.9))
		draw_string(nf, Vector2(size.x - bw - 4.0, 14.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SD2UI.INK)
	if cooldown > 0.0:
		var h := size.y * clampf(cooldown, 0.0, 1.0)
		draw_rect(Rect2(0, size.y - h, size.x, h), Color(0, 0, 0, 0.6))
	if progress >= 0.0:
		draw_rect(Rect2(2, size.y - 6, size.x - 4, 4), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(2, size.y - 6, (size.x - 4) * clampf(progress, 0.0, 1.0), 4), accent)
	if has_focus():
		draw_polyline(outline, Color(1.0, 0.92, 0.7, 0.9), 2.0, true)
