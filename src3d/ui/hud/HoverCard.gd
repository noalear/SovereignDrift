## SD2HoverCard -- what the mouse is resting on in the world: the ship's
## name, whose it is and how hurt it is.  It waits a moment before it
## shows, follows the pointer, and stays out of the way of the panels.
class_name SD2HoverCard
extends PanelContainer

const WAIT := 0.35

var bridge: SD2UIBridge
var _id: Variant = null
var _rest := 0.0
var _name: Label
var _sub: Label
var _bar: SD2Bar
var _shield: SD2Bar
var _status: Label


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "HoverCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := SD2UI.glass(true, 5, 8.0)
	sb.border_color = SD2UI.EDGE_STRONG
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size.x = 190
	var col := SD2UI.vbox(3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = SD2UI.label("", SD2UI.SIZE_BODY, SD2UI.INK, "label")
	col.add_child(_name)
	_sub = SD2UI.caption("", SD2UI.MUTE, SD2UI.SIZE_TINY)
	col.add_child(_sub)
	_bar = SD2Bar.new(5.0)
	_bar.auto_health = true
	col.add_child(_bar)
	_shield = SD2Bar.new(3.0, SD2UI.CYAN)
	col.add_child(_shield)
	_status = SD2UI.label("", SD2UI.SIZE_SMALL, SD2UI.DIM)
	col.add_child(_status)
	add_child(col)
	visible = false
	modulate.a = 0.0


## Called every frame with the unit under the pointer (or null) and where
## the pointer is, in the HUD's own coordinates.
func track(id: Variant, at: Vector2, area: Vector2, delta: float) -> void:
	if id != _id:
		_id = id
		_rest = 0.0
	_rest += delta
	var u: Dictionary = bridge.unit(id) if id != null else {}
	var show := not u.is_empty() and _rest >= WAIT
	modulate.a = move_toward(modulate.a, 1.0 if show else 0.0, delta * 9.0)
	visible = modulate.a > 0.01
	if not show:
		return
	var rel := str(u.get("relation", "own"))
	var col := SD2Settings.relation_color(rel)
	_name.text = str(u.get("name", ""))
	_name.add_theme_color_override("font_color", col if rel != "own" else SD2UI.INK)
	var owner := str(u.get("owner_name", ""))
	var bits: Array[String] = []
	if rel != "own" and not owner.is_empty():
		bits.append(owner.to_upper())
	var klass := str(u.get("class", "")).to_upper()
	if not klass.is_empty() and klass != _name.text.to_upper():
		bits.append(klass)
	_sub.text = "  /  ".join(bits)
	_sub.visible = not bits.is_empty()
	_bar.value = float(u.get("hp", 0.0)) / maxf(float(u.get("hp_max", 1.0)), 1.0)
	var sh_max := float(u.get("shield_max", 0.0))
	_shield.visible = sh_max > 0.0
	if sh_max > 0.0:
		_shield.value = float(u.get("shield", 0.0)) / sh_max
	var status := str(u.get("status", ""))
	_status.visible = rel == "own" and not status.is_empty()
	_status.text = status
	size = Vector2.ZERO
	var p := at + Vector2(20, 24)
	if p.x + size.x > area.x - 8.0:
		p.x = at.x - size.x - 14.0
	if p.y + size.y > area.y - 8.0:
		p.y = at.y - size.y - 14.0
	position = p.round()
