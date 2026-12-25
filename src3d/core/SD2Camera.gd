## SD2Camera -- a Homeworld-style orbit camera.
##
## It orbits a focus point: hold right mouse to rotate, wheel to zoom,
## middle mouse, arrow keys or the screen edge to pan.  focus_units() makes
## it follow ships.  In sensors view it pulls far out over the whole map.
class_name SD2Camera
extends Camera3D

const MIN_DIST := 18.0
const MAX_DIST := 3200.0
const SENSORS_DIST := 7500.0

## Player settings (the Settings screen sets these on every world start).
var pan_scale := 1.0
var rotate_scale := 1.0
var zoom_scale := 1.0
var invert_y := false
var focus := Vector3.ZERO
var yaw := 0.6
var pitch := 0.55
var dist := 420.0
var follow: Array = []            # units the focus tracks
var sensors := false
## Set by the UI to stop keyboard/edge panning (text entry, menus).
var locked := false
var edge_pan := true

var _focus := Vector3.ZERO
var _yaw := 0.6
var _pitch := 0.55
var _dist := 420.0
var _saved_dist := 420.0
var _saved_pitch := 0.55


func _ready() -> void:
	near = 1.0
	far = 40000.0
	fov = 55.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply()


func jump_to(p: Vector3, d := -1.0) -> void:
	focus = p
	_focus = p
	follow.clear()
	if d > 0.0:
		dist = d
		_dist = d
	_apply()


func focus_on(p: Vector3, d := -1.0) -> void:
	focus = p
	follow.clear()
	if d > 0.0:
		dist = clampf(d, MIN_DIST, MAX_DIST)


func focus_units(units: Array) -> void:
	follow.clear()
	var rad := 10.0
	for u in units:
		if SD2Unit.ok(u):
			follow.append(u)
			rad = maxf(rad, u.radius)
	if follow.is_empty():
		return
	var c := SD2Orders.centroid(follow)
	var spread := 0.0
	for u in follow:
		spread = maxf(spread, c.distance_to(u.pos) + u.radius)
	focus = c
	if not sensors:
		dist = clampf(maxf(spread * 2.4, rad * 4.0) + 30.0, MIN_DIST, MAX_DIST)


func set_sensors(on: bool) -> void:
	if on == sensors:
		return
	sensors = on
	if on:
		_saved_dist = dist
		_saved_pitch = pitch
		dist = SENSORS_DIST
		pitch = 1.05
	else:
		dist = _saved_dist
		pitch = _saved_pitch
	Bus.sensors_toggled.emit(on)


func zoom(steps: float) -> void:
	var lo := MIN_DIST
	var hi := SENSORS_DIST * 1.4 if sensors else MAX_DIST
	dist = clampf(dist * pow(0.86, steps * zoom_scale), lo, hi)


func rotate_by(dx: float, dy: float) -> void:
	yaw -= dx * 0.006 * rotate_scale
	pitch = clampf(pitch + dy * 0.006 * rotate_scale * (-1.0 if invert_y else 1.0), -1.45, 1.45)


## Pan along the camera's ground-plane axes (right, forward) by screen-ish units.
func pan(right: float, fwd: float) -> void:
	follow.clear()
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	focus += (r * right + f * fwd) * dist * 0.0016 * pan_scale


func raise(dy: float) -> void:
	follow.clear()
	focus.y += dy * dist * 0.0016 * pan_scale


## Where the mouse ray meets the horizontal plane at height y (or null).
func plane_point(screen: Vector2, y: float) -> Variant:
	var from := project_ray_origin(screen)
	var dir := project_ray_normal(screen)
	if absf(dir.y) < 0.0005:
		return null
	var t := (y - from.y) / dir.y
	if t < 0.0 or t > 60000.0:
		return null
	return from + dir * t


func _process(delta: float) -> void:
	if not locked and get_viewport().gui_get_focus_owner() == null:
		var px := 0.0
		var pz := 0.0
		if Input.is_physical_key_pressed(KEY_LEFT): px -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT): px += 1.0
		if Input.is_physical_key_pressed(KEY_UP): pz += 1.0
		if Input.is_physical_key_pressed(KEY_DOWN): pz -= 1.0
		if edge_pan and DisplayServer.window_is_focused() and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			var m := get_viewport().get_mouse_position()
			var sz := get_viewport().get_visible_rect().size
			if m.x <= 2.0: px -= 1.0
			elif m.x >= sz.x - 3.0: px += 1.0
			if m.y <= 2.0: pz += 1.0
			elif m.y >= sz.y - 3.0: pz -= 1.0
		if px != 0.0 or pz != 0.0:
			pan(px * 620.0 * delta, pz * 620.0 * delta)
	if not follow.is_empty():
		var live: Array = []
		for u in follow:
			if SD2Unit.ok(u):
				live.append(u)
		follow = live
		if not follow.is_empty():
			focus = SD2Orders.centroid(follow)
	# never let the lens sink into the hull it is following
	if not follow.is_empty() and not sensors:
		var hull := 0.0
		for u in follow:
			hull = maxf(hull, u.radius)
		if follow.size() == 1:
			dist = maxf(dist, hull * 1.25 + 6.0)
	var k := 1.0 - exp(-delta * 9.0)
	_focus = _focus.lerp(focus, k)
	_yaw = lerp_angle(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	_dist = lerpf(_dist, dist, 1.0 - exp(-delta * 7.0))
	_apply()


func _apply() -> void:
	var cp := cos(_pitch)
	var off := Vector3(sin(_yaw) * cp, sin(_pitch), cos(_yaw) * cp) * _dist
	position = _focus + off
	var up := Vector3.UP
	look_at(_focus, up)


## Swing to a new angle and range over time (story cameras).  Any of the
## three may be NAN to leave it alone.
func swing(to_yaw: float, to_pitch: float, to_dist: float) -> void:
	if not is_nan(to_yaw): yaw = to_yaw
	if not is_nan(to_pitch): pitch = clampf(to_pitch, -1.45, 1.45)
	if not is_nan(to_dist): dist = clampf(to_dist, MIN_DIST, SENSORS_DIST * 1.4)


## The four corners of the view on the plane y (for a minimap footprint);
## corners that miss the plane are left out.
func footprint(y := 0.0) -> Array:
	var out: Array = []
	var sz := get_viewport().get_visible_rect().size
	for c in [Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]:
		var p = plane_point(c, y)
		if p != null:
			out.append(p)
	return out


func to_dict() -> Dictionary:
	return {"focus": [focus.x, focus.y, focus.z], "yaw": yaw, "pitch": pitch, "dist": dist}


func from_dict(d: Dictionary) -> void:
	var f: Array = d.get("focus", [0, 0, 0])
	focus = Vector3(f[0], f[1], f[2])
	yaw = float(d.get("yaw", yaw))
	pitch = float(d.get("pitch", pitch))
	dist = float(d.get("dist", dist))
	_focus = focus
	_yaw = yaw
	_pitch = pitch
	_dist = dist
	_apply()
