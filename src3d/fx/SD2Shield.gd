class_name SD2Shield
extends MeshInstance3D
## A ship's energy shield. Invisible until hit(); then the lattice flares at the impact
## and a ripple runs round the shell.

const SHADER := "res://assets3d/shaders/shield.gdshader"
const MAX_HITS := 6
const COLORS := {
	"solborn": Color(0.3, 0.65, 1.0),
	"ephyri": Color(0.25, 1.0, 0.75),
	"skethra": Color(1.0, 0.25, 0.3),
}
const PATTERNS := {"solborn": 0, "ephyri": 1, "skethra": 2}

static var _sphere: SphereMesh

var _mat: ShaderMaterial
var _hits: Array[Vector4] = []
var _strength: PackedFloat32Array = []
var _next := 0
## Faint always-on shimmer, 0..1 (use for "shields up" or a selected ship).
var idle := 0.0: set = set_idle


static func clear_cache() -> void:
	_sphere = null


func _init() -> void:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 32
		_sphere.rings = 16
	mesh = _sphere
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	material_override = _mat
	for i in MAX_HITS:
		_hits.append(Vector4(0, 1, 0, -1))
		_strength.append(0.0)
	_push()
	visible = false
	set_process(false)


## Size the shell round a hull of the given size (x width, y height, z length).
func fit(size: Vector3, faction := "solborn") -> void:
	scale = Vector3(size.x * 0.62 + 1.0, size.y * 0.72 + 1.0, size.z * 0.58 + 1.0)
	_mat.set_shader_parameter("color", COLORS.get(faction, COLORS["solborn"]))
	_mat.set_shader_parameter("pattern", PATTERNS.get(faction, 0))
	var biggest := maxf(scale.x, maxf(scale.y, scale.z))
	_mat.set_shader_parameter("hex_scale", clampf(biggest * 0.35, 5.0, 26.0))


func set_idle(v: float) -> void:
	idle = v
	_mat.set_shader_parameter("idle", v)
	if v > 0.0:
		visible = true


func hit(world_pos: Vector3, strength := 1.0) -> void:
	var local := to_local(world_pos)
	if local.length_squared() < 1e-6:
		local = Vector3.UP
	var d := local.normalized()
	_hits[_next] = Vector4(d.x, d.y, d.z, 0.0)
	_strength[_next] = strength
	_next = (_next + 1) % MAX_HITS
	visible = true
	set_process(true)
	_push()


func _process(delta: float) -> void:
	if SD2Fx.fixed_delta > 0.0:
		delta = SD2Fx.fixed_delta
	var live := false
	for i in MAX_HITS:
		var h := _hits[i]
		if h.w >= 0.0:
			h.w += delta
			if h.w > 1.2:
				h.w = -1.0
			else:
				live = true
			_hits[i] = h
	_push()
	if not live:
		set_process(false)
		visible = idle > 0.0


func _push() -> void:
	_mat.set_shader_parameter("hits", _hits)
	_mat.set_shader_parameter("strength", _strength)
