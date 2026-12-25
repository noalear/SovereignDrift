## SD2EdgePings -- trouble that is off the screen.  When an alert has a
## place and that place is out of view, an arrow at the edge of the screen
## points to it for a few seconds; a click on the arrow goes there.
class_name SD2EdgePings
extends Control

const LIFE := 7.0
const MARGIN := 46.0

var bridge: SD2UIBridge
var _pings: Array = []       # {pos: Vector2 (map), color, t, at: Vector2 (screen), shown}
## The part of the screen the arrows keep clear of (the top bar).
var top_inset := 56.0


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "EdgePings"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bridge.alert.connect(_on_alert)


func _on_alert(data: Dictionary) -> void:
	var sev := str(data.get("severity", ""))
	if not (data.get("pos") is Vector2) or not sev in ["danger", "bad", "warn"]:
		return
	var p: Vector2 = data["pos"]
	for old in _pings:
		if (old["pos"] as Vector2).distance_to(p) < 250.0:
			old["t"] = 0.0
			return
	_pings.append({"pos": p, "color": SD2UI.RED if sev != "warn" else SD2UI.AMBER, "t": 0.0, "at": Vector2.ZERO, "shown": false})
	while _pings.size() > 4:
		_pings.pop_front()


func count() -> int:
	return _pings.size()


func _process(delta: float) -> void:
	if _pings.is_empty():
		return
	for p in _pings:
		p["t"] += delta
	_pings = _pings.filter(func(p): return p["t"] < LIFE)
	queue_redraw()


## Where on the edge the arrow for a point sits, or null when the point is in view.
func edge_point(screen: Vector2, behind: bool) -> Variant:
	var inner := Rect2(Vector2(MARGIN, top_inset + MARGIN), size - Vector2(MARGIN * 2.0, top_inset + MARGIN * 2.0))
	if not behind and Rect2(Vector2(0, top_inset), size - Vector2(0, top_inset)).has_point(screen):
		return null
	var centre := inner.get_center()
	var dir := screen - centre
	if behind:
		dir = -dir
	if dir.length() < 1.0:
		dir = Vector2.DOWN
	# walk out from the centre to the inner frame
	var k := INF
	if absf(dir.x) > 0.001:
		k = minf(k, (inner.size.x * 0.5) / absf(dir.x))
	if absf(dir.y) > 0.001:
		k = minf(k, (inner.size.y * 0.5) / absf(dir.y))
	return centre + dir * k


func _draw() -> void:
	var scale_k: float = get_parent().get_parent().scale.x if get_parent() != null and get_parent().get_parent() is Control else 1.0
	for p in _pings:
		var at3 := Vector3(p["pos"].x, 0.0, p["pos"].y)
		var s := bridge.world_to_screen(at3)
		var e: Variant = edge_point((s["pos"] as Vector2) / maxf(scale_k, 0.01), not bool(s["visible"]))
		p["shown"] = e != null
		if e == null:
			continue
		p["at"] = e
		var fade := clampf(float(p["t"]) * 4.0, 0.0, 1.0) * clampf((LIFE - float(p["t"])) * 1.2, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(float(p["t"]) * 7.0)
		var col := Color(p["color"], fade * lerpf(0.65, 1.0, pulse))
		var dir := ((e as Vector2) - size * 0.5).normalized()
		var tip: Vector2 = (e as Vector2) + dir * 16.0
		var side := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 22.0 + side * 12.0, tip - dir * 15.0, tip - dir * 22.0 - side * 12.0]), col)
		draw_arc((e as Vector2) - dir * 14.0, 9.0 + pulse * 3.0, 0.0, TAU, 20, Color(col, col.a * 0.6), 1.5, true)


## A click near an arrow flies the camera to what it points at.
func click(at: Vector2) -> bool:
	for p in _pings:
		if bool(p["shown"]) and (p["at"] as Vector2).distance_to(at) < 30.0:
			bridge.send("camera_to", {"pos": p["pos"]})
			p["t"] = LIFE
			return true
	return false
