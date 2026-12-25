class_name SD2Trail
extends Node3D
## Glowing ribbon left behind a moving point (engine trails, missile trails).
## Add it as a child of whatever it should follow.

const SHADER := "res://assets3d/shaders/trail.gdshader"
const MAX_POINTS := 28

var width := 1.0: set = set_width
var color := Color(0.45, 0.72, 1.0): set = set_color
## Seconds a point stays visible.
var lifetime := 1.0
var emitting := true
## Minimum distance between recorded points, as a multiple of width.
var spacing := 0.6
## Set to free the node once the ribbon has faded after emitting stops.
var free_when_done := false

var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _mi: MeshInstance3D
var _im: ImmediateMesh
var _mat: ShaderMaterial
var _scale := 1.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_im = ImmediateMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _im
	_mi.top_level = true
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.extra_cull_margin = 16384.0
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_mat.set_shader_parameter("width", width)
	_mat.set_shader_parameter("color", color)
	_mi.material_override = _mat
	add_child(_mi)
	_mi.global_transform = Transform3D.IDENTITY


func set_width(v: float) -> void:
	width = v
	if _mat:
		_mat.set_shader_parameter("width", v * _scale)


func set_color(c: Color) -> void:
	color = c
	if _mat:
		_mat.set_shader_parameter("color", c)


## Forget the ribbon (after a teleport or hyperspace jump).
func clear() -> void:
	_points.clear()
	_ages.clear()
	if _im:
		_im.clear_surfaces()


func _process(delta: float) -> void:
	if SD2Fx.fixed_delta > 0.0:
		delta = SD2Fx.fixed_delta
	var here := global_position
	var gs := global_transform.basis.x.length()
	if absf(gs - _scale) > 0.001:
		_scale = gs
		_mat.set_shader_parameter("width", width * gs)
	for i in _ages.size():
		_ages[i] += delta
	while _ages.size() > 0 and _ages[0] > lifetime:
		_ages.remove_at(0)
		_points.remove_at(0)
	if emitting:
		var n := _points.size()
		if n == 0 or _points[n - 1].distance_to(here) > width * _scale * spacing:
			_points.append(here)
			_ages.append(0.0)
			if _points.size() > MAX_POINTS:
				_points.remove_at(0)
				_ages.remove_at(0)
	_mi.global_transform = Transform3D.IDENTITY
	_im.clear_surfaces()
	var count := _points.size()
	if count < 1 or (count < 2 and not emitting):
		if free_when_done and not emitting:
			queue_free()
		return
	# path = recorded points plus the live head
	var pts := _points.duplicate()
	var ages := _ages.duplicate()
	if emitting:
		pts.append(here)
		ages.append(0.0)
	if pts.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var dir: Vector3
		if i == 0:
			dir = pts[1] - pts[0]
		elif i == pts.size() - 1:
			dir = pts[i] - pts[i - 1]
		else:
			dir = pts[i + 1] - pts[i - 1]
		if dir.length_squared() < 1e-8:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		var age := clampf(ages[i] / lifetime, 0.0, 1.0)
		_im.surface_set_normal(dir)
		_im.surface_set_uv(Vector2(0.0, age))
		_im.surface_add_vertex(pts[i])
		_im.surface_set_normal(dir)
		_im.surface_set_uv(Vector2(1.0, age))
		_im.surface_add_vertex(pts[i])
	_im.surface_end()
