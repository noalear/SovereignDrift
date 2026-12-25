## The HUD over the other modes (Endless Drift, Onslaught, a campaign
## mission), to see that their panels and ours do not collide.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       -- --sd2-tool=ui_modes_shots --out=/tmp/ui [--only=drift,onslaught,mission]
extends Node

var out_dir := "/tmp/ui"
var only: PackedStringArray = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	Game.autosave_every = 0.0
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func _want(n: String) -> bool:
	return only.is_empty() or n in only


func snap(shot_name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, shot_name])
	print("shot: %s/%s.png" % [out_dir, shot_name])


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	if _want("drift"):
		var d: SD2Drift = Game.drift
		d.new_run({"seed": 42})
		var n: Dictionary = d.choices()[0]
		d.run["at"] = int(n["id"])
		var w := Game.start("drift", {"node": int(n["id"]), "seed": 3})
		await frames(240)
		# over the hold cap, so the note warns
		w.team(Game.player_team_id).ru = 6200.0
		await frames(90)
		await snap("mode_drift")
		Game.stop()
		await frames(10)
	if _want("onslaught"):
		Game.start("onslaught", {"fleet": 1, "seed": 3})
		await frames(420)
		await snap("mode_onslaught")
		Game.stop()
		await frames(10)
	if _want("mission"):
		Game.start("m01_slipway", {"record": false, "seed": 3, "skip_intro": true})
		await frames(420)
		await snap("mode_mission")
		Game.stop()
		await frames(10)
