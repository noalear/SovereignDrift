## SD2Minimap -- the tactical map in the corner: every contact the fleet
## can see, the camera's footprint on the plane, and pings where alerts
## happened.  Left click or drag moves the camera; right click sends the
## selection there.
class_name SD2Minimap
extends Control

signal sensors_pressed()

const REFRESH := 0.1
const PING_TIME := 2.6

var bridge: SD2UIBridge
var map_size := 250.0
var _contacts: Array = []
var _info := {}
var _t := 0.0
var _pings: Array = []          # {pos, t, color}
var _dragging := false
var _time := 0.0
var _hover := false
var _filters := {"resource": true, "enemy": true, "own": true}
var _view: Control              # the square that draws


func _init(b: SD2UIBridge, size_px: float = 250.0) -> void:
	bridge = b
	map_size = size_px
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(size_px + 16.0, size_px + 50.0)
	bridge.alert.connect(_on_alert)


func _ready() -> void:
	var frame := SD2UI.panel()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", SD2UI.glass(false, 8, 7.0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var col := SD2UI.vbox(5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(col)
	var head := SD2UI.hbox(4)
	head.add_child(SD2IconRect.new("sensors", 16, SD2UI.CYAN))
	var cap := SD2UI.caption("Sensors", SD2UI.DIM, SD2UI.SIZE_TINY)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cap)
	for f in [["own", "fleet", "Show your ships"], ["enemy", "attack", "Show hostile contacts"], ["resource", "ore", "Show resource fields"]]:
		var fb := SD2IconButton.new(f[1], 24)
		fb.toggle_mode = true
		fb.button_pressed = true
		fb.focus_mode = Control.FOCUS_NONE
		fb.tint = SD2Settings.relation_color(f[0])
		var key: String = f[0]
		fb.toggled.connect(func(on): _filters[key] = on)
		SD2Tooltip.attach(fb, {"title": f[2]})
		head.add_child(fb)
	var big := SD2IconButton.new("focus", 24)
	big.focus_mode = Control.FOCUS_NONE
	big.pressed.connect(func(): sensors_pressed.emit())
	SD2Tooltip.attach(big, {"title": "Sensors manager", "key": "sd2_sensors", "body": "Pull back to see the whole battlefield and give orders across it."})
	head.add_child(big)
	col.add_child(head)
	_view = Control.new()
	_view.custom_minimum_size = Vector2(map_size, map_size)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_view.draw.connect(_draw_map)
	_view.gui_input.connect(_map_input)
	_view.mouse_entered.connect(func(): _hover = true)
	_view.mouse_exited.connect(func(): _hover = false)
	_view.clip_contents = true
	col.add_child(_view)


func view() -> Control:
	return _view


func _on_alert(data: Dictionary) -> void:
	var pos: Variant = data.get("pos")
	if pos is Vector2:
		var c := SD2UI.RED if data.get("severity", "") == "danger" else (SD2UI.AMBER if data.get("severity", "") == "warn" else SD2UI.CYAN)
		_pings.append({"pos": pos, "t": 0.0, "color": c})


func ping(pos: Vector2, color: Color = SD2UI.CYAN) -> void:
	_pings.append({"pos": pos, "t": 0.0, "color": color})


func _process(delta: float) -> void:
	_time += delta
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		_contacts = bridge.contacts()
		_info = bridge.map()
	for p in _pings:
		p["t"] += delta
	_pings = _pings.filter(func(p): return p["t"] < PING_TIME)
	_view.queue_redraw()


## How far the map is turned: the camera's heading when the player asked
## for a map that turns with the view, else nothing (north up).
func _turn() -> float:
	return float(_info.get("yaw", 0.0)) if bool(SD2Settings.get_value("minimap_rotate")) else 0.0


func to_map(world: Vector2) -> Vector2:
	var center: Vector2 = _info.get("center", Vector2.ZERO)
	var radius := maxf(float(_info.get("radius", 1000.0)), 1.0)
	var half := _view.size * 0.5
	return half + (world - center).rotated(_turn()) / radius * half


func to_world(local: Vector2) -> Vector2:
	var center: Vector2 = _info.get("center", Vector2.ZERO)
	var radius := maxf(float(_info.get("radius", 1000.0)), 1.0)
	var half := _view.size * 0.5
	return center + ((local - half) / half * radius).rotated(-_turn())


func _map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_dragging = ev.pressed
			if ev.pressed:
				bridge.send("camera_to", {"pos": to_world(ev.position)})
			_view.accept_event()
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			bridge.send("order_at", {"pos": to_world(ev.position), "queue": ev.shift_pressed})
			ping(to_world(ev.position), SD2UI.GREEN)
			_view.accept_event()
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_view.accept_event()
	elif ev is InputEventMouseMotion and _dragging:
		bridge.send("camera_to", {"pos": to_world(ev.position)})
		_view.accept_event()


func _draw_map() -> void:
	var v := _view
	var s := v.size
	var half := s * 0.5
	v.draw_rect(Rect2(Vector2.ZERO, s), Color(0.004, 0.012, 0.03, 0.96))
	# the play area: a disc, with range rings and spokes
	var ring := Color(SD2UI.EDGE, 0.16)
	for i in range(1, 4):
		v.draw_arc(half, half.x * i / 3.0, 0.0, TAU, 64, ring if i < 3 else Color(SD2UI.EDGE, 0.4), 1.0, true)
	for a in 8:
		var d := Vector2.from_angle(a * TAU / 8.0)
		v.draw_line(half + d * half.x * 0.08, half + d * half.x, Color(SD2UI.EDGE, 0.08), 1.0)
	# a slow sweep, for life
	if not bool(SD2Settings.get_value("reduce_motion")):
		var ang := fmod(_time * 0.5, TAU)
		for i in 14:
			var a0 := ang - i * 0.035
			v.draw_line(half, half + Vector2.from_angle(a0) * half.x, Color(SD2UI.CYAN, 0.07 * (1.0 - i / 14.0)), 2.0)
	# contacts: resources under ships under the selection
	for pass_kind in ["resource", "other", "selected"]:
		for c in _contacts:
			var rel: String = c.get("relation", "neutral")
			var kind: String = c.get("kind", "ship")
			var is_sel: bool = c.get("selected", false)
			var bucket := "resource" if kind == "resource" else ("selected" if is_sel else "other")
			if bucket != pass_kind:
				continue
			if kind == "resource" and not _filters["resource"]:
				continue
			if rel == "enemy" and not _filters["enemy"]:
				continue
			if (rel == "own" or rel == "ally") and not _filters["own"]:
				continue
			var p := to_map(c.get("pos", Vector2.ZERO))
			if p.x < -4 or p.y < -4 or p.x > s.x + 4 or p.y > s.y + 4:
				continue
			var col := SD2Settings.relation_color(rel)
			var sz := float(c.get("size", 1.0))
			match kind:
				"resource":
					v.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3) * sz, p + Vector2(3, 0) * sz, p + Vector2(0, 3) * sz, p + Vector2(-3, 0) * sz]), Color(col, 0.75))
				"capital":
					v.draw_rect(Rect2(p - Vector2(2.5, 2.5) * sz, Vector2(5, 5) * sz), col)
				"station":
					v.draw_rect(Rect2(p - Vector2(3, 3) * sz, Vector2(6, 6) * sz), col, false, 1.5)
				"objective":
					var pulse := 1.0 + 0.25 * sin(_time * 4.0)
					v.draw_arc(p, 6.0 * pulse, 0.0, TAU, 20, SD2UI.AMBER, 1.5, true)
					v.draw_circle(p, 2.0, SD2UI.AMBER)
				_:
					v.draw_circle(p, 1.6 * sz, col)
			if is_sel:
				v.draw_arc(p, 4.0 + sz * 1.5, 0.0, TAU, 16, Color(1, 1, 1, 0.9), 1.0, true)
	# the camera's footprint
	var cam: PackedVector2Array = _info.get("camera", PackedVector2Array())
	if cam.size() >= 3:
		var pts := PackedVector2Array()
		var inside := 0
		for q in cam:
			var mp := to_map(q)
			if Rect2(Vector2.ZERO, s).has_point(mp):
				inside += 1
			pts.append(mp)
		# pulled right back, the view holds the whole map: a frame says more
		# than stray edges cutting across it
		if inside == 0 and Geometry2D.is_point_in_polygon(half, pts):
			v.draw_rect(Rect2(Vector2(3, 3), s - Vector2(6, 6)), Color(1, 1, 1, 0.5), false, 1.0)
		else:
			pts.append(pts[0])
			v.draw_polyline(pts, Color(1, 1, 1, 0.85), 1.2, true)
	for p in _pings:
		var f: float = p["t"] / PING_TIME
		var mp := to_map(p["pos"])
		for k in 2:
			var ff := fmod(f * 2.0 + k * 0.5, 1.0)
			v.draw_arc(mp, 4.0 + ff * 26.0, 0.0, TAU, 28, Color(p["color"], (1.0 - ff) * (1.0 - f)), 2.0, true)
	v.draw_rect(Rect2(Vector2.ZERO, s), Color(SD2UI.EDGE_LIT if _hover else SD2UI.EDGE_STRONG, 0.7), false, 1.0)
	# corner ticks
	for corner in [Vector2(0, 0), Vector2(s.x, 0), Vector2(0, s.y), s]:
		var dx := 10.0 if corner.x == 0 else -10.0
		var dy := 10.0 if corner.y == 0 else -10.0
		v.draw_line(corner, corner + Vector2(dx, 0), SD2UI.CYAN, 2.0)
		v.draw_line(corner, corner + Vector2(0, dy), SD2UI.CYAN, 2.0)
