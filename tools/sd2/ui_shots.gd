## Screenshots of the SD2 interface over the demo data.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 -s tools/sd2/ui_shots.gd -- [out_dir] [only]
extends SceneTree

var out := "/tmp/claude-0/sd2-shots"
var only := ""
var demo: SD2UIDemo
var bridge: SD2UIBridge
var ui: SD2GameUI
var frame := 0
var plan: Array = []
var step := -1
var wait := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		only = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1920, 1080)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = -5
	layer.add_child(Backdrop.new())
	root.add_child(layer)
	demo = SD2UIDemo.new()
	bridge = SD2UIBridge.new(demo)
	demo.bridge = bridge
	ui = SD2GameUI.new(bridge)
	root.add_child(ui)
	plan = [
		["hud", func(): pass],
		["hud_single", func(): bridge.send("select", {"ids": [1]})],
		["hud_harvester", func(): bridge.send("select", {"ids": [3]})],
		["hud_many", func(): bridge.send("select_all")],
		["hud_formation", func():
			bridge.send("select", {"ids": demo.groups[1]})
			ui.commands.press("formation")],
		["hud_order", func(): ui.commands.press("move")],
		["build", func():
			bridge.send("order_cancel")
			ui.open_screen("build")],
		["research", func(): ui.open_screen("research")],
		["fleet", func(): ui.open_screen("fleet")],
		["pause", func(): ui.open_screen("pause")],
		["settings", func(): ui.open_screen("settings")],
		["settings_keys", func(): ui.open_screen("settings", {"tab": "Keys"})],
		["end", func(): ui.open_screen("end", {"victory": true, "reason": "The raider outpost is destroyed."})],
	]


class Backdrop extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.045))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 500:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			draw_circle(p, rng.randf_range(0.5, 1.6), Color(1, 1, 1, rng.randf_range(0.2, 0.8)))
		draw_circle(Vector2(size.x * 0.68, size.y * 0.42), 260, Color(0.12, 0.2, 0.34, 0.5))
		draw_circle(Vector2(size.x * 0.68, size.y * 0.42), 180, Color(0.16, 0.28, 0.44, 0.5))


func _process(delta: float) -> bool:
	frame += 1
	demo.tick(delta)
	if frame < 20:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			var name: String = plan[step][0]
			var img := root.get_texture().get_image()
			img.save_png("%s/%s.png" % [out, name])
			print("shot ", name)
		return false
	step += 1
	while step < plan.size() and not only.is_empty() and not str(plan[step][0]).begins_with(only):
		step += 1
	if step >= plan.size():
		SD2UI.release()
		quit()
		return true
	plan[step][1].call()
	wait = 40
	return false
