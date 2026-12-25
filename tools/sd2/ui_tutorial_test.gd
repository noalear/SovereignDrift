## The interactive tutorial, played by the test: each step must finish by
## itself when the player does what it asks, and not before.
extends SD2Test

var tut: SD2Tutorial


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until_step(id: String, max_frames := 240) -> bool:
	for i in max_frames:
		if tut == null or not is_instance_valid(tut):
			return false
		if str(tut.current().get("id", "")) == id:
			return true
		await get_tree().process_frame
	return false


func run() -> void:
	SD2Keys.persist = false
	var mod: SD2UIModule = Game.modules["ui"]
	check(Game.scenarios.has("tutorial"), "the tutorial scenario is registered")
	var w: SD2World = Game.start("tutorial", {"seed": 3, "force_view": true})
	w.auto_step = false
	await _frames(3)
	var ui := mod.game_ui
	check(ui != null and Game.input != null and Game.camera != null, "the tutorial map starts with a HUD and a view")
	if ui == null:
		return
	var me := Game.player_team_id
	check(w.mothership(me) != null and w.units_of(me).size() >= 8 and w.resources.size() >= 10, "it has a Mothership, a small fleet and a field")
	tut = mod.start_tutorial() as SD2Tutorial
	tut.done_delay = 0.02
	await _frames(3)
	check(ui.tutorial == tut and str(tut.current()["id"]) == "welcome", "the lesson opens on its first step")
	check(SD2Tutorial.fill_keys("Press {sd2_build} now") == "Press B now", "key names in the text follow the bindings")
	for s: Dictionary in SD2Tutorial.STEPS:
		check(SD2Tutorial.LINES.has(s["id"]) and not SD2Tutorial.fill_keys(str(s["text"])).contains("{"), "step %s has a line and clean text" % s["id"])

	tut.next_step()
	check(await _until_step("cam_pan"), "Continue moves on")
	await _frames(10)
	check(str(tut.current()["id"]) == "cam_pan", "a step waits until the player acts")
	var cam: SD2Camera = Game.camera
	cam.pan(900.0, 0.0)
	cam.pan(900.0, 0.0)
	check(await _until_step("cam_orbit"), "panning the view finishes the pan step")
	cam.rotate_by(200.0, 0.0)
	check(await _until_step("cam_zoom"), "orbiting finishes the orbit step")
	cam.zoom(4.0)
	check(await _until_step("select"), "zooming finishes the zoom step")
	Game.input.select_all_combat()
	check(await _until_step("move"), "selecting warships finishes the select step")
	Game.input.order_move(Vector3(200, 30, -600))
	check(await _until_step("group"), "a move order finishes the move step")
	ui.bridge.send("group_set", {"n": 1})
	check(await _until_step("harvest"), "making a control group finishes the group step")
	var miners: Array = w.units_of(me).filter(func(u): return u.has_ability("harvest"))
	Game.input.select(miners)
	ui.bridge.send("order", {"order": "harvest"})
	check(await _until_step("build"), "a harvest order finishes the harvest step")
	check(tut._find_target(tut.current()) == ui.top.button("build"), "the build step points at the Build button")
	var build := ui.open_screen("build") as SD2BuildScreen
	await _frames(4)
	check(tut._compact, "the card shrinks while a screen is open")
	build.queue("collector")
	check(await _until_step("research"), "queueing a ship finishes the build step")
	ui.close_screen()
	ui.bridge.send("research", {"id": "strike_drive"})
	check(await _until_step("sensors"), "starting research finishes the research step")
	ui.bridge.send("sensors", {"on": true})
	check(await _until_step("tactics"), "the sensors view finishes the sensors step")
	ui.bridge.send("sensors", {"on": false})
	Game.input.select_all_combat()
	ui.bridge.send("stance", {"value": "aggressive"})
	check(await _until_step("fight"), "setting tactics finishes the tactics step")
	var sc := w.scenario as SD2TutorialScenario
	check(sc.raiders_left() >= 4, "raiders arrive for the fight")
	await _frames(10)
	check(str(tut.current()["id"]) == "fight", "the fight waits for the raiders to die")
	for u: SD2Unit in sc.raiders.duplicate():
		if SD2Unit.ok(u):
			u.die(null)
	check(await _until_step("done"), "killing the raiders finishes the fight")
	var ended := [false]
	tut.finished.connect(func(completed): ended[0] = completed)
	tut.next_step()
	await _frames(3)
	check(ended[0] and ui.tutorial == null, "Finish ends the lesson")
	Game.stop()
	await _frames(2)
