## Renders a portrait of every ship for the interface (build buttons, selection cards).
## Needs a real renderer (software Vulkan works):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan \
##       -- --sd2-tool=fx_icons [--only=faction/class,...] [--size=256] [--out=dir]
## --only also takes a bare faction or a bare class name. --out writes somewhere else (for review sheets).
## Writes assets3d/icons/<faction>/<class>.png with a transparent background.
## Read them back with SD2ShipModel.icon(faction, class).
extends Node

const RENDER := 768

var only: PackedStringArray = []
var out_size := 256
var out_dir := "res://assets3d/icons"
var vp: SubViewport
var cam: Camera3D
var holder: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--size="): out_size = int(a.trim_prefix("--size="))
		elif a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
	vp = SubViewport.new()
	vp.size = Vector2i(RENDER, RENDER)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.58, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# key from above the bow, a cool fill and a rim from behind
	for cfg: Array in [[Vector3(-0.5, -0.75, 0.45), Color(1.0, 0.96, 0.9), 2.4], [Vector3(0.8, -0.1, 0.3), Color(0.5, 0.65, 1.0), 0.7],
			[Vector3(0.2, 0.35, -0.9), Color(1.0, 0.85, 0.7), 1.2]]:
		var l := DirectionalLight3D.new()
		l.light_color = cfg[1]
		l.light_energy = cfg[2]
		vp.add_child(l)
		l.look_at_from_position(Vector3.ZERO, cfg[0], Vector3.UP)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.1
	cam.far = 20000.0
	vp.add_child(cam)
	cam.make_current()
	holder = Node3D.new()
	vp.add_child(holder)
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func _run() -> void:
	var made := 0
	for faction: String in ["solborn", "ephyri", "skethra", "pirate"]:
		var mesh_f := SD2ShipModel.mesh_faction(faction)
		for cls: String in SD2ShipModel.classes(mesh_f):
			var key := "%s/%s" % [faction, cls]
			if not only.is_empty() and not only.has(key) and not only.has(faction) and not only.has(cls):
				continue
			await _portrait(faction, cls)
			made += 1
	print("icons: ", made)


func _portrait(faction: String, cls: String) -> void:
	for c in holder.get_children():
		c.free()
	var m := SD2ShipModel.create(faction, cls, SD2ShipModel.TEAM_COLORS.get(faction, Color(0.2, 0.5, 1.0)), 0)
	m.thrust = 0.6
	holder.add_child(m)
	var info := SD2ShipModel.info(SD2ShipModel.mesh_faction(faction), cls)
	var c: Array = info.get("center", [0, 0, 0])
	var centre := Vector3(c[0], c[1], c[2])
	var size := Vector3(info.get("width", 10.0), info.get("height", 10.0), info.get("length", 10.0))
	# three-quarter view from above the bow, nose toward the viewer
	var dir := Vector3(-0.62, 0.55, -0.56).normalized()
	cam.position = centre + dir * size.length() * 2.0
	cam.look_at(centre, Vector3.UP)
	# fit the box's silhouette: project its corners on the camera's right and up axes
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	var half := 0.0
	for sx in [-0.5, 0.5]:
		for sy in [-0.5, 0.5]:
			for sz in [-0.5, 0.5]:
				var p := Vector3(size.x * sx, size.y * sy, size.z * sz)
				half = maxf(half, maxf(absf(p.dot(right)), absf(p.dot(up))))
	cam.size = half * 2.0 * 1.06
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(out_size, out_size, Image.INTERPOLATE_LANCZOS)
	var dir_path := "%s/%s" % [out_dir, faction]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [dir_path, cls]))
