## Per-mesh shader values that also work on the Compatibility renderer.
##
## Forward+ keeps "instance uniform" values in a global buffer with room for thousands of
## meshes. The Compatibility renderer (what Godot falls back to on a PC without Vulkan) has
## room for only 256, and past that a mesh silently gets the shader's defaults: an enemy ship
## in the default blue, with no thrust glow, damage or build wipe. A big battle with its rocks
## passes 256 easily. On that renderer each mesh gets its own copy of the material instead,
## and the same values are set on it as plain uniforms.
class_name SD2Inst
extends RefCounted

static var _mode := -1          # -1 not asked yet, 0 instance uniforms, 1 own materials
static var _shaders: Dictionary = {}


## True when meshes must carry their own material copies (Compatibility renderer).
static func own_materials() -> bool:
	if _mode < 0:
		# --sd2-own-materials tries the fallback path on any renderer
		var asked := OS.get_cmdline_user_args().has("--sd2-own-materials")
		_mode = 1 if asked or RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0
	return _mode == 1


## Force the mode (tests, and trying the fallback path on any renderer). Clears made shaders.
static func force(own: bool) -> void:
	_mode = 1 if own else 0
	_shaders.clear()


## The shader at `path`. In own-materials mode: a copy whose instance uniforms are plain ones.
static func shader(path: String) -> Shader:
	var src: Shader = load(path)
	if not own_materials() or src == null:
		return src
	if not _shaders.has(path):
		var code := src.code
		# the instance uniforms live in an include: paste it in, since a shader made from text
		# has no folder to find it in
		var re := RegEx.new()
		re.compile("#include\\s+\"([^\"]+)\"")
		for hit in re.search_all(code):
			var inc: ShaderInclude = load(path.get_base_dir().path_join(hit.get_string(1)))
			if inc != null:
				code = code.replace(hit.get_string(0), inc.code)
		var made := Shader.new()
		made.code = code.replace("instance uniform", "uniform")
		_shaders[path] = made
	return _shaders[path]


## Set a per-mesh value: on the mesh (instance uniform) or on its own materials.
static func put(mesh: GeometryInstance3D, own: Array, param: StringName, value: Variant) -> void:
	if own.is_empty():
		mesh.set_instance_shader_parameter(param, value)
	else:
		for m: ShaderMaterial in own:
			m.set_shader_parameter(param, value)


static func clear_cache() -> void:
	_shaders.clear()
