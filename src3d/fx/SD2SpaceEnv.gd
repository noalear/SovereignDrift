class_name SD2SpaceEnv
extends Node3D
## Lighting, sky and post-processing for a space scene: HDR bloom, filmic tonemap, a baked
## nebula panorama with procedural stars, a shadow-casting sun and a soft fill light.
##
##   var env := SD2SpaceEnv.new(); env.preset = "azure"; add_child(env)

const SKY_SHADER := "res://assets3d/shaders/space_sky.gdshader"
const NEBULA_DIR := "res://assets3d/env/"
## name -> [panorama file, sun colour, sun direction (pointing from the sun), fill colour, nebula energy]
const PRESETS := {
	"azure": ["nebula_azure.jpg", Color(1.0, 0.95, 0.86), Vector3(-0.85, -0.42, 0.25), Color(0.25, 0.45, 0.9), 0.2],
	"ember": ["nebula_ember.jpg", Color(1.0, 0.82, 0.66), Vector3(0.6, -0.35, -0.72), Color(0.9, 0.3, 0.2), 0.34],
	"verdant": ["nebula_verdant.jpg", Color(0.92, 1.0, 0.9), Vector3(-0.6, -0.5, 0.62), Color(0.2, 0.8, 0.6), 0.32],
	"violet": ["nebula_violet.jpg", Color(1.0, 0.9, 0.95), Vector3(0.75, -0.5, 0.3), Color(0.6, 0.3, 0.95), 0.42],
	"abyss": ["nebula_abyss.jpg", Color(0.9, 0.95, 1.0), Vector3(-0.4, -0.6, -0.7), Color(0.2, 0.3, 0.7), 0.6],
	"gold": ["nebula_gold.jpg", Color(1.0, 0.9, 0.72), Vector3(0.8, -0.45, 0.35), Color(0.7, 0.5, 0.25), 0.32],
	"void": ["", Color(1.0, 0.97, 0.92), Vector3(-0.5, -0.5, -0.7), Color(0.25, 0.3, 0.5), 0.0],
}
## The band normal each panorama was baked with (tools/sd2/fx_art/make_nebula.py). The sky is turned so
## the band lies across WORLD_BAND, which runs through the default camera's view.
const BAKED_BAND := {
	"azure": Vector3(0.55, 0.55, 0.6), "ember": Vector3(-0.6, 0.5, 0.55), "verdant": Vector3(0.6, 0.6, -0.5),
	"violet": Vector3(0.35, 0.5, -0.75), "abyss": Vector3(-0.65, 0.45, 0.6), "gold": Vector3(0.7, 0.55, 0.3),
}
const WORLD_BAND := Vector3(0.3, 0.6, -0.65)
## Worlds in the sky. dir: where it hangs; size: angular radius in radians; bands: 1 gas giant, 0 rocky.
const PLANETS := {
	"azure": {"dir": Vector3(0.1, -0.2, -0.97), "size": 0.085, "a": Color(0.85, 0.7, 0.5), "b": Color(0.5, 0.33, 0.24),
		"atmo": Color(0.9, 0.7, 0.5), "bands": 1.0, "axis": Vector3(0.35, 0.9, 0.25), "ring": Vector2(1.45, 2.35),
		"ring_color": Color(0.85, 0.76, 0.62), "moon": Vector3(-0.72, -0.2, -0.66), "moon_size": 0.022},
	"ember": {"dir": Vector3(-0.88, -0.2, -0.42), "size": 0.12, "a": Color(0.2, 0.1, 0.07), "b": Color(0.42, 0.12, 0.04),
		"atmo": Color(1.0, 0.4, 0.15), "bands": 0.0, "clouds": 0.0, "ice": 0.0, "night": Color(0.9, 0.2, 0.03), "axis": Vector3(0.1, 0.97, 0.2), "moon": Vector3(-0.25, -0.22, -0.94),
		"moon_size": 0.03, "moon_color": Color(0.55, 0.42, 0.36)},
	"verdant": {"dir": Vector3(0.05, -0.2, -0.98), "size": 0.13, "a": Color(0.3, 0.42, 0.2), "b": Color(0.03, 0.16, 0.4),
		"atmo": Color(0.35, 0.6, 1.0), "bands": 0.0, "light_bias": 1.0, "axis": Vector3(0.3, 0.92, -0.2), "moon": Vector3(-0.8, -0.16, -0.58),
		"moon_size": 0.028},
	"violet": {"dir": Vector3(-0.88, -0.18, -0.44), "size": 0.09, "a": Color(0.6, 0.66, 1.0), "b": Color(0.3, 0.26, 0.75),
		"atmo": Color(0.6, 0.5, 1.0), "bands": 1.0, "light_bias": 1.0, "axis": Vector3(0.75, 0.6, 0.25), "ring": Vector2(1.7, 2.0),
		"ring_color": Color(0.7, 0.72, 0.9)},
	"abyss": {"moon": Vector3(0.0, -0.2, -0.97), "moon_size": 0.05, "moon_color": Color(0.5, 0.55, 0.62)},
	"gold": {"dir": Vector3(0.08, -0.2, -0.97), "size": 0.12, "a": Color(0.85, 0.62, 0.36), "b": Color(0.5, 0.3, 0.16),
		"atmo": Color(1.0, 0.75, 0.45), "bands": 0.0, "clouds": 0.25, "ice": 0.4, "axis": Vector3(0.2, 0.95, 0.2), "moon": Vector3(-0.85, -0.3, -0.42),
		"moon_size": 0.035, "moon_color": Color(0.7, 0.62, 0.5)},
}
## Skies handed out to maps that do not ask for one (world.data["sky"]).
const ROTATION: Array[String] = ["azure", "ember", "violet", "verdant", "gold", "abyss"]

var preset := "azure": set = set_preset
## False hides the sky's own planet, rings and moon (for maps that draw their own worlds). Set before the preset.
var bodies := true
var world_env: WorldEnvironment
var environment: Environment
var sun: DirectionalLight3D
var _compat := false
var fill: DirectionalLight3D
var sky_material: ShaderMaterial
## Shadow reach in metres; raise it for battles spread over a wide area.
var shadow_distance := 6000.0: set = set_shadow_distance


func _init() -> void:
	environment = Environment.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = load(SKY_SHADER)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = 1.6
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	# the Compatibility renderer (fallback without Vulkan) comes out about a stop darker
	_compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	environment.tonemap_exposure = 1.55 if _compat else 1.0
	environment.tonemap_white = 6.0
	# bloom: tight core plus a wide soft halo
	environment.glow_enabled = true
	environment.glow_normalized = false
	environment.glow_intensity = 0.34
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.04
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 1.0
	environment.glow_hdr_scale = 1.0
	environment.glow_hdr_luminance_cap = 6.0
	environment.set_glow_level(0, 0.0)
	environment.set_glow_level(1, 0.5)
	environment.set_glow_level(2, 0.5)
	environment.set_glow_level(3, 0.35)
	environment.set_glow_level(4, 0.2)
	environment.set_glow_level(5, 0.08)
	environment.set_glow_level(6, 0.0)
	# the Compatibility renderer has no SSAO and warns when asked for it
	environment.ssao_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	environment.ssao_radius = 6.0
	environment.ssao_intensity = 2.0
	environment.ssao_power = 1.4
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.08
	world_env = WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_energy = 2.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = shadow_distance
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.4
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	fill.light_specular = 0.3
	add_child(fill)
	set_preset(preset)


func set_shadow_distance(v: float) -> void:
	shadow_distance = v
	if sun:
		sun.directional_shadow_max_distance = v


func set_preset(p: String) -> void:
	if not PRESETS.has(p):
		p = "azure"
	preset = p
	if sun == null:
		return
	var cfg: Array = PRESETS[p]
	var file: String = cfg[0]
	var has := file != "" and ResourceLoader.exists(NEBULA_DIR + file)
	sky_material.set_shader_parameter("has_nebula", has)
	if has:
		sky_material.set_shader_parameter("nebula", load(NEBULA_DIR + file))
	sky_material.set_shader_parameter("nebula_energy", float(cfg[4]) * (1.8 if _compat else 1.0))
	if BAKED_BAND.has(p):
		var q := Quaternion((WORLD_BAND as Vector3).normalized(), (BAKED_BAND[p] as Vector3).normalized())
		sky_material.set_shader_parameter("nebula_basis", Basis(q))
	var pl: Dictionary = PLANETS.get(p, {}) if bodies else {}
	sky_material.set_shader_parameter("planet_size", float(pl.get("size", 0.0)))
	if pl.has("dir"):
		sky_material.set_shader_parameter("planet_dir", (pl["dir"] as Vector3).normalized())
		sky_material.set_shader_parameter("planet_a", pl["a"])
		sky_material.set_shader_parameter("planet_b", pl["b"])
		sky_material.set_shader_parameter("planet_atmo", pl["atmo"])
		sky_material.set_shader_parameter("planet_bands", pl["bands"])
		sky_material.set_shader_parameter("planet_clouds", float(pl.get("clouds", 0.7)))
		sky_material.set_shader_parameter("planet_ice", float(pl.get("ice", 1.0)))
		sky_material.set_shader_parameter("planet_night", pl.get("night", Color(0, 0, 0)))
		sky_material.set_shader_parameter("planet_light_bias", float(pl.get("light_bias", 0.0)))
		sky_material.set_shader_parameter("planet_axis", (pl["axis"] as Vector3).normalized())
	var ring: Vector2 = pl.get("ring", Vector2.ZERO)
	sky_material.set_shader_parameter("ring_inner", ring.x)
	sky_material.set_shader_parameter("ring_outer", ring.y)
	sky_material.set_shader_parameter("ring_color", pl.get("ring_color", Color(0.8, 0.72, 0.6)))
	sky_material.set_shader_parameter("moon_size", float(pl.get("moon_size", 0.0)))
	if pl.has("moon"):
		sky_material.set_shader_parameter("moon_dir", (pl["moon"] as Vector3).normalized())
		sky_material.set_shader_parameter("moon_color", pl.get("moon_color", Color(0.6, 0.6, 0.62)))
	sun.light_color = cfg[1]
	var dir: Vector3 = (cfg[2] as Vector3).normalized()
	sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	fill.light_color = cfg[3]
	# a floor of ambient light in the fill colour: a hull face turned from both the sun and the
	# fill light must still show its shape, not go black
	var fc: Color = cfg[3]
	environment.ambient_light_color = Color(fc.r * 0.5, fc.g * 0.5, fc.b * 0.5)
	environment.ambient_light_sky_contribution = 0.55
	var fdir := (-dir + Vector3(0.3, 0.5, 0.2)).normalized()
	fill.look_at_from_position(Vector3.ZERO, fdir, Vector3.UP if absf(fdir.y) < 0.95 else Vector3.RIGHT)


## Direction the sunlight travels (world space).
func sun_direction() -> Vector3:
	return -sun.global_transform.basis.z


## A sky for a map that did not pick one: the same map id always gets the same sky.
static func preset_for(key: String) -> String:
	if key == "":
		return "azure"
	return ROTATION[absi(hash(key)) % ROTATION.size()]


## Dust motes that wrap round the camera: gives panning and zooming something near to slide past.
static func make_dust(count := 520, box := 1400.0, color := Color(0.6, 0.75, 1.0)) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets3d/shaders/space_dust.gdshader")
	mat.set_shader_parameter("box", box)
	mat.set_shader_parameter("color", color)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY,
			Vector3(rng.randf() * box, rng.randf() * box, rng.randf() * box)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Dust"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))
	return mmi
