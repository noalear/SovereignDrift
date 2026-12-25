## The Homeworld movement disc: a ring on the fleet's own level with a line
## out to the cursor and a stalk up or down to the chosen height.
class_name SD2MoveDisc
extends MeshInstance3D

var input: SD2Input
var _im: ImmediateMesh
var _mat: StandardMaterial3D


func _ready() -> void:
	_im = ImmediateMesh.new()
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-30000, -30000, -30000), Vector3(60000, 60000, 60000))
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.no_depth_test = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	_im.clear_surfaces()
	if input == null or input.mode != "move":
		return
	var c := input.disc_center
	var p := input.disc_point
	var t := input.disc_target()
	var rad := maxf(Vector2(p.x - c.x, p.z - c.z).length(), 1.0)
	var col := Color(0.35, 0.85, 1.0, 0.9)
	var dim := Color(0.35, 0.85, 1.0, 0.3)
	_im.surface_begin(Mesh.PRIMITIVE_LINES, _mat)
	var seg := 96
	for i in seg:
		var a0 := float(i) / seg * TAU
		var a1 := float(i + 1) / seg * TAU
		_im.surface_set_color(col)
		_im.surface_add_vertex(c + Vector3(cos(a0), 0, sin(a0)) * rad)
		_im.surface_set_color(col)
		_im.surface_add_vertex(c + Vector3(cos(a1), 0, sin(a1)) * rad)
	# spokes every 45 degrees, faint
	for i in 8:
		var a := float(i) / 8.0 * TAU
		_im.surface_set_color(dim)
		_im.surface_add_vertex(c)
		_im.surface_set_color(dim)
		_im.surface_add_vertex(c + Vector3(cos(a), 0, sin(a)) * rad)
	# centre to plane point, then the height stalk
	_im.surface_set_color(col)
	_im.surface_add_vertex(c)
	_im.surface_set_color(col)
	_im.surface_add_vertex(p)
	var hc := Color(1.0, 0.85, 0.3, 0.95) if absf(input.disc_height) > 0.5 else col
	_im.surface_set_color(hc)
	_im.surface_add_vertex(p)
	_im.surface_set_color(hc)
	_im.surface_add_vertex(t)
	# a marker at the destination
	var m := maxf(rad * 0.03, 3.0)
	for i in 16:
		var a0 := float(i) / 16.0 * TAU
		var a1 := float(i + 1) / 16.0 * TAU
		_im.surface_set_color(hc)
		_im.surface_add_vertex(t + Vector3(cos(a0), 0, sin(a0)) * m)
		_im.surface_set_color(hc)
		_im.surface_add_vertex(t + Vector3(cos(a1), 0, sin(a1)) * m)
	_im.surface_end()
