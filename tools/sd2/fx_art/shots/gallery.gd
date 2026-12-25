extends SceneTree
## Renders ships for review. Run under xvfb with the Vulkan renderer:
##   godot --path . -s tools/sd2/fx_art/shots/gallery.gd -- <out_dir> [faction] [class,class,...] [view]

var out_dir := "/tmp/sd2shots"
var faction := "solborn"
var only: PackedStringArray = []
var view := "hero"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		faction = args[1]
	if args.size() > 2 and args[2] != "all":
		only = args[2].split(",")
	if args.size() > 3:
		view = args[3]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var root3 := Node3D.new()
	root.add_child(root3)
	var env := SD2SpaceEnv.new()
	root3.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 38.0
	root3.add_child(cam)
	cam.current = true
	var classes := SD2ShipModel.classes(faction)
	for cls in classes:
		if only.size() > 0 and not only.has(cls):
			continue
		var m := SD2ShipModel.create(faction, cls)
		root3.add_child(m)
		m.thrust = 0.8
		var d := m.data
		var c: Array = d.get("center", [0, 0, 0])
		var center := Vector3(c[0], c[1], c[2])
		var r: float = d.get("radius", 10.0)
		cam.near = maxf(0.05, r * 0.01)
		cam.far = r * 60.0 + 20000.0
		var dirs := {"hero": Vector3(0.75, 0.42, -0.62), "rear": Vector3(-0.6, 0.3, 0.75), "top": Vector3(0.02, 1, 0.05),
				"side": Vector3(1, 0.05, 0.0), "under": Vector3(0.5, -0.6, -0.6)}
		var views: Array = [view] if view != "all" else ["hero", "rear", "top", "side"]
		for v: String in views:
			var dir: Vector3 = (dirs[v] as Vector3).normalized()
			cam.position = center + dir * r * 2.1
			cam.look_at(center, Vector3.UP if v != "top" else Vector3.FORWARD)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("%s/%s_%s_%s.png" % [out_dir, faction, cls, v])
		m.queue_free()
		await process_frame
	quit()
