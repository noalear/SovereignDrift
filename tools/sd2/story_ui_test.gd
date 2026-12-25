## The story's own screens: the storyboard and briefing before a mission,
## the campaign screen, the mission's clocks and choice card, and the
## worlds behind each mission.
extends SD2Test


func run() -> void:
	SD2Comms.instant = true
	var story = Game.modules.get("story")
	check(story != null, "the story module is loaded")
	_pictures()
	_scenery()
	await _intro()
	await _campaign(story)
	_hud(story)
	_chatter()


func _pictures() -> void:
	var scenes: Array = SD2StoryPicture.scenes()
	check(scenes.size() >= 29, "the storyboard has its pictures (%d)" % scenes.size())
	var missing := []
	var shots := 0
	for aid in SD2Lines.ANIMATICS:
		for shot in SD2Lines.ANIMATICS[aid]["shots"]:
			shots += 1
			if not scenes.has(shot[2]):
				missing.append("%s:%s" % [aid, shot[2]])
			if not SD2Lines.has(shot[0]):
				missing.append("%s has no line" % shot[0])
	check(missing.is_empty(), "every storyboard shot has a picture and a line (%d shots) %s" % [shots, str(missing)])
	for id in SD2Campaign.order():
		var info: Dictionary = SD2Campaign.load_mission(id).info()
		check(SD2Lines.ANIMATICS.has(str(info.get("animatic", ""))), "%s has a storyboard" % id)


func _scenery() -> void:
	for id in SD2Campaign.order():
		var list: Array = SD2StoryScenery.bodies_for(id)
		var good := not list.is_empty()
		var heroes := 0
		for b in list:
			if not (b.get("dir") is Vector3) or (b.dir as Vector3).length() < 0.5 or float(b.get("size", 0.0)) <= 0.0:
				good = false
			if not ["planet", "sun", "web"].has(str(b.get("kind", ""))):
				good = false
			if bool(b.get("hero", false)):
				heroes += 1
		check(good and heroes <= 1, "%s has worlds behind it (%d)" % [id, list.size()])
	var s := SD2StoryScenery.make("m07_cutstrand")
	add_child(s)
	check(s.has_body("moon") and s.hero() == "moon" and s.get_child_count() == 3, "the broken moon's scene builds")
	check(not is_nan(s.yaw_to("moon")) and is_nan(s.yaw_to("nothing")), "the camera can be turned to a world")
	s.queue_free()


func _intro() -> void:
	var intro := SD2MissionIntro.new()
	intro.instant = true
	add_child(intro)
	var done := [false]
	intro.finished.connect(func(): done[0] = true)
	intro.start("m03_hammerfall")
	check(intro.phase == "storyboard" and intro.shot == 0, "a mission opens on its storyboard")
	var guard := 0
	while intro.phase == "storyboard" and guard < 40:
		intro.advance()
		guard += 1
	check(intro.phase == "briefing", "the briefing follows the storyboard (after %d pictures)" % guard)
	guard = 0
	while intro.phase == "briefing" and guard < 40:
		intro.advance()
		guard += 1
	for i in 5:
		await get_tree().process_frame
	check(intro.phase == "done" and done[0], "the briefing ends in the launch")
	intro.queue_free()
	var intro2 := SD2MissionIntro.new()
	intro2.instant = true
	add_child(intro2)
	intro2.start("m07_cutstrand")
	intro2.skip()
	check(intro2.phase == "briefing", "skipping a storyboard lands on the briefing")
	intro2.skip()
	check(intro2.phase == "done", "skipping the briefing launches")
	check(SD2MissionIntro.storyboard_seconds("anim_01") > 20.0, "a storyboard knows how long it runs")
	intro2.queue_free()
	var epi := SD2MissionIntro.new()
	epi.instant = true
	add_child(epi)
	epi.start_storyboard("anim_13")
	check(epi.phase == "storyboard", "the epilogue plays as a storyboard")
	epi.queue_free()
	await get_tree().process_frame


func _campaign(story) -> void:
	check(story.has_campaign_screen(), "the story offers a campaign screen")
	var scr := SD2CampaignScreen.new()
	add_child(scr)
	await get_tree().process_frame
	var got := [""]
	scr.launch.connect(func(id: String): got[0] = id)
	scr.select("m07_cutstrand")
	check(scr.selected == "m07_cutstrand", "a mission can be picked")
	scr._launch("m01_slipway")
	check(got[0] == "m01_slipway", "the screen asks for a launch")
	var watched := [""]
	scr.watch.connect(func(a: String): watched[0] = a)
	scr._watch("anim_02")
	check(watched[0] == "anim_02", "the screen asks for a storyboard replay")
	# stars: the win, every bonus objective, and that on the hardest setting
	check(SD2Campaign.stars_for(1, 1, 2) == 1 and SD2Campaign.stars_for(0, 2, 2) == 2 and SD2Campaign.stars_for(2, 2, 2) == 3 and SD2Campaign.stars_for(2, 1, 2) == 1 and SD2Campaign.stars_for(1, 0, 0) == 2, "stars count the win, the bonus objectives and the hardest setting")
	var keep: Dictionary = SD2Campaign.load_state().duplicate(true)
	SD2Campaign.state["won"]["m01_slipway"] = true
	SD2Campaign.state["record"] = {}
	SD2Campaign.record_result("m01_slipway", 1, 2, 2, 300.0)
	SD2Campaign.record_result("m01_slipway", 1, 1, 2, 100.0)
	check(int(SD2Campaign.result("m01_slipway").get("stars", 0)) == 2 and float(SD2Campaign.result("m01_slipway").get("time", 0.0)) == 300.0, "a worse result does not replace the best")
	scr.select("m01_slipway")
	check(not scr.shown_bonus.is_empty() and scr.shown_bonus == SD2CampaignScreen.bonus_objectives(SD2Campaign.load_mission("m01_slipway").info()), "a won mission short of three stars lists its bonus objectives %s" % str(scr.shown_bonus))
	scr.select("m02_last_convoy")
	check(scr.shown_bonus.is_empty(), "a mission not yet won does not")
	SD2Campaign.record_result("m01_slipway", 1, 2, 2, 250.0)
	SD2Campaign.record_result("m01_slipway", 2, 2, 2, 400.0)
	check(int(SD2Campaign.result("m01_slipway").get("stars", 0)) == 3 and int(SD2Campaign.result("m01_slipway").get("difficulty", 0)) == 2, "a better result does")
	scr._fill_list()
	scr.select("m01_slipway")
	await get_tree().process_frame
	check(scr._stars.has("m01_slipway") and scr._stars["m01_slipway"].count == 3 and SD2CampaignScreen.best_text(SD2Campaign.result("m01_slipway")) == "WON ON ADMIRAL   -   BONUS 2 OF 2   -   6:40", "the screen shows a won mission's stars and best result")
	check(SD2Campaign.stars_total() == 3 and scr.progress_text().ends_with("3 of 36 stars") and scr._progress.text == scr.progress_text().to_upper(), "the screen counts the stars held (%s)" % scr.progress_text())
	SD2Campaign.state = keep
	SD2Campaign.save_state()
	# difficulty: three settings, kept in the save, and a reset keeps it
	var was := SD2Campaign.difficulty()
	check(scr._diff_buttons.size() == 3 and scr._diff_buttons[was].button_pressed, "the screen shows the three difficulties")
	scr.set_difficulty(2)
	check(SD2Campaign.difficulty() == 2 and scr._diff_buttons[2].button_pressed and not scr._diff_buttons[was if was != 2 else 0].button_pressed and scr._diff_note.text == SD2Campaign.DIFFICULTY_NOTES[2], "a difficulty can be picked and is kept")
	scr.set_difficulty(was)
	check(SD2Campaign.level_of({"difficulty": 7}) == 2 and SD2Campaign.level_of({"difficulty": -1}) == 0 and SD2Campaign.level_of({}) == was, "a mission's difficulty option is kept in range")
	scr.close()
	await get_tree().process_frame
	check(not is_instance_valid(scr) or scr.is_queued_for_deletion(), "the screen closes")


func _hud(story) -> void:
	SD2StoryHud.clock(0.0)
	check(SD2StoryHud.clock(125.0) == "2:05" and SD2StoryHud.clock(0.4) == "0:01", "clocks read in minutes and seconds")
	var w: SD2World = story.start_mission("m02_last_convoy", {"view": false, "seed": 7, "record": false})
	w.auto_step = false
	var sc: SD2MissionScenario = w.scenario
	check(sc.hud != null and sc.hud.story == sc.story, "a mission has its story layer")
	var guard := 0
	while sc.story.timers.is_empty() and guard < 3000:
		w.step(1.0 / 30.0)
		guard += 1
	check(not sc.hud.timers.is_empty(), "a mission clock appears on screen")
	# a mission that ends clears the stage for the end screen
	sc.hud.show_title(sc.mission.info())
	sc.story._end(false)
	check(not sc.hud._timer_row.visible and not sc.hud.cinematic and sc.hud._title_t >= SD2StoryHud.TITLE_HOLD + 1.0, "the clocks and the title card clear when the mission ends")
	Game.stop()
	w = story.start_mission("m07_cutstrand", {"view": false, "seed": 7, "record": false})
	w.auto_step = false
	sc = w.scenario
	guard = 0
	while sc.story.pending_choice == "" and guard < 6000:
		w.step(1.0 / 30.0)
		guard += 1
	check(sc.hud.choice_id == sc.story.pending_choice and sc.hud.choice_id != "", "the choice card is up (%s)" % sc.hud.choice_id)
	check(sc.hud._choice_buttons.size() == 2, "it offers both answers")
	if sc.hud._choice_options.is_empty():
		Game.stop()
		return
	sc.hud.choose(str(sc.hud._choice_options[0][0]))
	check(sc.story.pending_choice == "" and sc.hud.choice_id == "", "an answer clears the card")
	check(not sc.story.flags.is_empty(), "and is remembered (%s)" % str(sc.story.flags))
	Game.stop()


func _chatter() -> void:
	var mod = Game.modules.get("audio")
	check(mod != null and mod.get("chatter_level") == "normal", "the audio module has a chatter setting")
	if mod == null:
		return
	var comms: SD2Comms = SD2Comms.shared(null)
	if comms == null:
		return
	var was := SD2Comms.instant
	SD2Comms.instant = false
	comms.clear()
	mod.chatter_level = "off"
	comms.chatter("cmd_under_attack_1")
	check(comms._pending_chatter == "", "chatter off drops barks")
	mod.chatter_level = "less"
	var heard := 0
	for i in 10:
		comms._pending_chatter = ""
		comms.chatter("cmd_under_attack_1")
		if comms._pending_chatter != "":
			heard += 1
	check(heard == 5, "less chatter drops half (%d of 10)" % heard)
	mod.chatter_level = "normal"
	comms.clear()
	SD2Comms.instant = was
