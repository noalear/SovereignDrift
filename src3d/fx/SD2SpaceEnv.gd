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
	"azure": ["nebula_azure.jpg", Color(1.0, 0.95, 0.86), Vector3(-0.55, -0.45, -0.7), Color(0.25, 0.45, 0.9), 1.0],
	"ember": ["nebula_ember.jpg", Color(1.0, 0.82, 0.66), Vector3(0.6, -0.35, -0.72), Color(0.9, 0.3, 0.2), 1.0],
	"verdant": ["nebula_verdant.jpg", Color(0.92, 1.0, 0.9), Vector3(-0.3, -0.6, 0.74), Color(0.2, 0.8, 0.6), 1.0],
	"violet": ["nebula_violet.jpg", Color(1.0, 0.9, 0.95), Vector3(0.7, -0.5, 0.5), Color(0.6, 0.3, 0.95), 1.0],
	"void": ["", Color(1.0, 0.97, 0.92), Vector3(-0.5, -0.5, -0.7), Color(0.25, 0.3, 0.5), 0.0],
}

var preset := "azure": set = set_preset
var world_env: WorldEnvironment
var environment: Environment
var sun: DirectionalLight3D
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
	environment.tonemap_exposure = 1.0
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
	environment.ssao_enabled = true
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
	sky_material.set_shader_parameter("nebula_energy", cfg[4])
	sun.light_color = cfg[1]
	var dir: Vector3 = (cfg[2] as Vector3).normalized()
	sun.look_at_from_position(Vector3.ZERO, dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	fill.light_color = cfg[3]
	var fdir := (-dir + Vector3(0.3, 0.5, 0.2)).normalized()
	fill.look_at_from_position(Vector3.ZERO, fdir, Vector3.UP if absf(fdir.y) < 0.95 else Vector3.RIGHT)


## Direction the sunlight travels (world space).
func sun_direction() -> Vector3:
	return -sun.global_transform.basis.z
