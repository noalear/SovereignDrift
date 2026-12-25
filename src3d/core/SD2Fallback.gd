## Plain stand-in visuals, used only until the fx module provides the real
## ones through Game.model_factory / environment_factory.
class_name SD2Fallback
extends RefCounted

static var _mats: Dictionary = {}


static func _mat(color: Color, emit := 0.0) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(), emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.6
	m.roughness = 0.45
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	mi.material_override = mat
	parent.add_child(mi)


static func unit_model(u: SD2Unit) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var r := u.radius
	var tc: Color = u.team().color
	var hull := _mat(Color(0.42, 0.45, 0.5))
	var trim := _mat(tc, 0.6)
	var glow := _mat(Color(0.5, 0.8, 1.0), 4.0)
	match u.klass:
		"mothership":
			# a tall slab, Homeworld style
			_box(root, Vector3(r * 0.5, r * 1.9, r * 0.9), Vector3.ZERO, hull)
			_box(root, Vector3(r * 0.56, r * 0.25, r * 0.6), Vector3(0, r * 0.5, 0), trim)
			_box(root, Vector3(r * 0.3, r * 0.5, r * 0.5), Vector3(0, -r * 0.3, -r * 0.6), hull)
			_box(root, Vector3(r * 0.3, r * 0.9, r * 0.08), Vector3(0, 0, r * 0.47), glow)
		"capital", "frigate", "platform":
			_box(root, Vector3(r * 0.5, r * 0.4, r * 1.9), Vector3.ZERO, hull)
			_box(root, Vector3(r * 0.7, r * 0.18, r * 0.8), Vector3(0, 0, r * 0.3), trim)
			_box(root, Vector3(r * 0.25, r * 0.3, r * 0.4), Vector3(0, r * 0.3, r * 0.4), hull)
			_box(root, Vector3(r * 0.4, r * 0.3, r * 0.06), Vector3(0, 0, r * 0.96), glow)
		"utility":
			_box(root, Vector3(r * 0.9, r * 0.6, r * 1.4), Vector3.ZERO, hull)
			_box(root, Vector3(r * 1.1, r * 0.2, r * 0.5), Vector3(0, 0, -r * 0.3), trim)
			_box(root, Vector3(r * 0.5, r * 0.3, r * 0.06), Vector3(0, 0, r * 0.72), glow)
		_:
			var mi := MeshInstance3D.new()
			var p := PrismMesh.new()
			p.size = Vector3(r * 1.5, r * 2.2, r * 0.35)
			mi.mesh = p
			mi.rotation = Vector3(-PI / 2.0, 0, 0)
			mi.material_override = hull
			root.add_child(mi)
			_box(root, Vector3(r * 0.5, r * 0.25, r * 1.0), Vector3(0, r * 0.12, 0), trim)
			_box(root, Vector3(r * 0.4, r * 0.2, r * 0.1), Vector3(0, 0, r * 1.1), glow)
	return root


static func resource_model(r: SD2Resource) -> Node3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r.radius
	s.height = r.radius * 1.7
	s.radial_segments = 9
	s.rings = 5
	mi.mesh = s
	mi.material_override = _mat(Color(0.36, 0.31, 0.27))
	return mi


static func environment() -> Node:
	var root := Node3D.new()
	root.name = "Environment"
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type sky;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 g = floor(d * 220.0);
	float h = hash(g);
	float star = step(0.9965, h) * (0.4 + 0.6 * hash(g + 3.1));
	vec3 neb = vec3(0.02, 0.03, 0.07) * (0.6 + 0.4 * sin(d.x * 3.0 + d.y * 2.0)) + vec3(0.05, 0.015, 0.04) * max(0.0, d.y * 0.6 + sin(d.z * 2.5) * 0.4);
	COLOR = neb + vec3(star);
}
"""
	sm.shader = sh
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.42)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 140, 0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.95, 0.85)
	root.add_child(sun)
	return root
