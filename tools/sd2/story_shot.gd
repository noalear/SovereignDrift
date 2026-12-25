## Screenshots of the story screens, for checking them by eye.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . \
##       --rendering-driver vulkan -- --sd2-tool=story_shot --out=/tmp/story_shots [--only=pictures|hud|campaign|scenery] [--mission=m07]
extends Node

var out_dir := "/tmp/story_shots"
var only := ""
var only_mission := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=")
		elif a.begins_with("--mission="): only_mission = a.trim_prefix("--mission=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1600, 900)
	await get_tree().process_frame
	if only == "" or only == "pictures":
		await _pictures()
	if (only == "" or only == "campaign") and has_method("_campaign"):
		await call("_campaign")
	if (only == "" or only == "hud") and has_method("_hud"):
		await call("_hud")
	if only == "" or only == "scenery":
		await _scenery()
	get_tree().quit(0)


func snap(shot_name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, shot_name])
	print("shot: %s/%s.png" % [out_dir, shot_name])


func _pictures() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var pic := SD2StoryPicture.new()
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pic)
	for s in SD2StoryPicture.scenes():
		pic.scene_name = s
		await snap("pic_" + s)
	layer.queue_free()


func _campaign() -> void:
	var story = Game.modules["story"]
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var scr: Control = story.open_campaign_screen()
	layer.add_child(scr)
	await snap("campaign_start")
	scr.select("m07_cutstrand")
	await snap("campaign_m07")
	# part-way through, with results on the missions won (the save is put back)
	var keep: Dictionary = SD2Campaign.load_state().duplicate(true)
	var marks := [[1, 2, 2, 412.0], [1, 1, 2, 903.0], [2, 2, 2, 655.0], [1, 2, 3, 1180.0]]
	SD2Campaign.state["record"] = {}
	for i in marks.size():
		var mid: String = SD2Campaign.order()[i]
		SD2Campaign.state["won"][mid] = true
		SD2Campaign.state["record"][mid] = {"stars": SD2Campaign.stars_for(marks[i][0], marks[i][1], marks[i][2]), "difficulty": marks[i][0], "bonus": marks[i][1], "bonus_of": marks[i][2], "time": marks[i][3]}
	scr._fill_list()
	scr.select(SD2Campaign.order()[2])
	await snap("campaign_stars")
	scr.select(SD2Campaign.order()[1])
	await snap("campaign_bonus")
	SD2Campaign.state = keep
	layer.queue_free()
	# the run-up to a mission
	var intro: SD2MissionIntro = story.launch("m03_hammerfall")
	for i in 80:
		await get_tree().process_frame
	await snap("intro_storyboard")
	intro.skip()
	for i in 80:
		await get_tree().process_frame
	await snap("intro_briefing")
	intro.advance()
	intro.advance()
	for i in 40:
		await get_tree().process_frame
	await snap("intro_briefing_end")
	story._drop_intro()
	await get_tree().process_frame


func _hud() -> void:
	var story = Game.modules["story"]
	SD2Comms.instant = false
	var w: SD2World = story.start_mission("m02_last_convoy", {"record": false})
	for i in 90:
		w.step(1.0 / 30.0)
		await get_tree().process_frame
	await snap("hud_title_letterbox")
	var sc: SD2MissionScenario = w.scenario
	for i in 1500:
		w.step(1.0 / 30.0)
		sc.story.comms.clear()
		if i % 30 == 0:
			await get_tree().process_frame
		if not sc.story.timers.is_empty() and not sc.adapter.cinematic:
			break
	for i in 40:
		w.step(1.0 / 30.0)
		await get_tree().process_frame
	await snap("hud_timer")
	Game.stop()
	await get_tree().process_frame
	w = story.start_mission("m07_cutstrand", {"record": false})
	sc = w.scenario
	sc.story.comms.clear()
	for i in 200:
		w.step(1.0 / 30.0)
		sc.story.comms.clear()
		if i % 20 == 0:
			await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	await snap("hud_choice")
	Game.stop()
	await get_tree().process_frame


## The opening shot of every mission: the world behind it and the fleet.
func _scenery() -> void:
	var story = Game.modules["story"]
	SD2Comms.instant = false
	for id in SD2Campaign.order():
		if only_mission != "" and not str(id).begins_with(only_mission):
			continue
		var w: SD2World = story.start_mission(id, {"record": false})
		for i in 12:
			w.step(1.0 / 30.0)
		for i in 60:
			w.step(1.0 / 30.0)
			await get_tree().process_frame
		await snap("scene_%s_open" % str(id).substr(0, 3))
		var sc: SD2MissionScenario = w.scenario
		for i in 2400:
			w.step(1.0 / 30.0)
			sc.story.comms.clear()
			if i % 40 == 0:
				await get_tree().process_frame
			if not sc.adapter.cinematic and i > 60:
				break
		for i in 50:
			w.step(1.0 / 30.0)
			await get_tree().process_frame
		await snap("scene_%s_play" % str(id).substr(0, 3))
		Game.stop()
		await get_tree().process_frame
