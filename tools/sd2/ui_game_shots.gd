## Interface screenshots over the real game.  Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver vulkan \
##       -- --sd2-tool=ui_game_shots --out=/tmp/ui [--only=name,name] [--size=1920x1080]
## Shots: menu, menu_skirmish, menu_tutorial, hud, hud_selected, hud_harvesters, build, research, fleet, sensors, pause, settings, keys
extends Node

var out_dir := "/tmp/ui"
var only: PackedStringArray = []
var size := Vector2i(1920, 1080)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = size
	Game.autosave_every = 0.0
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func _want(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n == o or n.begins_with(o):
			return true
	return false


func snap(shot_name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, shot_name])
	print("shot: %s/%s.png" % [out_dir, shot_name])


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	var ui_mod: SD2UIModule = Game.modules["ui"]
	if _want("menu"):
		var menu: SD2MainMenu = Game.menu_factory.call()
		get_parent().add_child(menu)
		await frames(50)
		await snap("menu")
		menu._show_page("skirmish")
		await frames(10)
		await snap("menu_skirmish")
		# the campaign goes last: its screen (the story module's) covers the menu until it is closed
		for pg: String in ["drift", "onslaught", "campaign"]:
			menu._show_page(pg)
			await frames(10)
			await snap("menu_" + pg)
		menu._show_page("")
	var w := Game.start("skirmish", {"map": "crossing", "enemies": 1, "difficulty": 1, "fleet": 2, "ru": 3000.0, "seed": 7})
	await frames(90)
	var ui: SD2GameUI = ui_mod.game_ui
	if ui == null:
		push_error("ui_game_shots: no HUD over the world")
		return
	var me := Game.player_team_id
	if _want("hud"):
		await snap("hud")
		Game.input.select_all_combat()
		await frames(20)
		await snap("hud_selected")
		Game.input.select(w.units_of(me).filter(func(u): return u.has_ability("harvest")))
		await frames(20)
		await snap("hud_harvesters")
		Game.input.select([w.mothership(me)])
		await frames(20)
		await snap("hud_mothership")
	for s: String in ["build", "research", "fleet", "pause", "settings"]:
		if _want(s):
			ui.open_screen(s)
			await frames(30)
			await snap(s)
			if s == "build":
				# pointing at a ship that still needs research
				var bs := ui.screen as SD2BuildScreen
				for ty: String in bs._tiles:
					if not bs.research_needed(ui.bridge.build_option(w.mothership(me).uid, ty)).is_empty():
						bs.hovered_type = ty
						break
				await frames(20)
				await snap("build_locked")
			ui.close_screen()
			await frames(20)
	if _want("busy"):
		# a fleet at work: groups, a running queue, research, an order in the air
		var ms := w.mothership(me)
		Game.input.select(w.units_of(me).filter(func(u): return u.klass == "fighter"))
		Game.input.assign_group(1)
		Game.input.select(w.units_of(me).filter(func(u): return u.klass == "frigate"))
		Game.input.assign_group(2)
		Game.input.select(w.units_of(me).filter(func(u): return u.klass == "corvette"))
		Game.input.assign_group(3)
		var opts: Array = ui.bridge.producers().filter(func(pr): return pr["id"] == ms.uid)[0]["options"]
		var n := 0
		for ty: String in opts:
			if bool(ui.bridge.build_option(ms.uid, ty).get("ok", false)) and n < 5:
				ui.bridge.send("build", {"producer": ms.uid, "type": ty, "count": 1})
				n += 1
		for t: Dictionary in ui.bridge.tech():
			if str(t.get("state", "")) == "available":
				ui.bridge.send("research", {"id": t["id"]})
				break
		ui.bridge.push_alert("under_attack", "Vanguard under attack", "danger", Vector2(200, 100))
		ui.bridge.push_alert("build_done", "Sabre ready", "good", Vector2(0, 0))
		Bus.objectives_changed.emit([{"id": "a", "text": "Destroy the enemy Mothership", "state": "active", "kind": "primary"}, {"id": "b", "text": "Hold the crossing for five minutes", "state": "done", "kind": "primary"},
			{"id": "c", "text": "Lose no frigates", "state": "failed", "kind": "secondary"}, {"id": "d", "text": "Salvage a raider", "state": "active", "kind": "secondary"}])
		Game.input.select(Game.input.group_units(2))
		await frames(120)
		await snap("busy")
		# trouble off the screen, and the mouse resting on a ship
		ui.bridge.push_alert("under_attack", "Collector under attack", "danger", Vector2(-2500, 1800))
		ui.bridge.push_alert("under_attack", "Vanguard under attack", "danger", Vector2(3000, -600))
		Input.warp_mouse(Game.camera.unproject_position(ms.pos))
		await frames(4)
		Game.input.hover = ms
		await frames(14)
		await snap("hover")
		ui.open_screen("build")
		await frames(30)
		await snap("build_queue")
		ui.close_screen()
		await frames(20)
	if _want("help"):
		var help := ui.open_screen("help") as SD2HelpScreen
		await frames(30)
		await snap("help")
		help.show_page("ships")
		await frames(20)
		await snap("help_ships")
		help.show_page("controls")
		await frames(20)
		await snap("help_controls")
		ui.close_screen()
		await frames(20)
	if _want("hint"):
		SD2Settings.seen.clear()
		ui.hints.show_hint("groups")
		await frames(30)
		await snap("hint")
		ui.hints._age = SD2Hints.SHOW_TIME
		SD2Settings.set_value("show_ranges", true, false)
		Game.input.select_all_combat()
		Game.camera.dist = 900.0
		await frames(40)
		await snap("ranges")
		SD2Settings.set_value("show_ranges", false, false)
		Game.camera.dist = 420.0
		await frames(20)
	if _want("keys"):
		ui.open_screen("settings", {"tab": "Keys"})
		await frames(30)
		await snap("keys")
		ui.close_screen()
		await frames(20)
	if _want("pad"):
		SD2KeyCap.pad_mode = true
		SD2Keys.revision += 1
		Game.input.select_all_combat()
		await frames(30)
		await snap("pad")
		SD2KeyCap.pad_mode = false
		SD2Keys.revision += 1
	if _want("sensors"):
		Game.camera.set_sensors(true)
		await frames(50)
		await snap("sensors")
		Game.camera.set_sensors(false)
	if _want("end"):
		Game.end_match(me, "The enemy Mothership is destroyed.")
		await frames(60)
		await snap("end")
		# the same screen for a scored campaign win
		if ui.screen != null:
			ui.screen.close_now()
			await frames(4)
		Bus.objectives_changed.emit([{"id": "a", "text": "Build two resource collectors", "state": "done", "kind": "primary"},
			{"id": "b", "text": "Hold the slipway until the tugs are clear", "state": "done", "kind": "primary"},
			{"id": "c", "text": "Keep the yard tugs alive", "state": "done", "kind": "secondary"},
			{"id": "d", "text": "Lose no collectors", "state": "failed", "kind": "secondary"}])
		ui.open_screen("end", {"victory": true, "reason": "The slipway holds.", "stars": 1, "difficulty": "Captain", "can_continue": true})
		await frames(30)
		await snap("end_campaign")
		Game.stop()
		await frames(10)
		var story: Node = Game.modules.get("story")
		if story != null:
			SD2UIModule.show_menu()
			await frames(20)
			var menu2 := ui_mod.menu as SD2MainMenu
			if menu2 != null:
				menu2._show_page("campaign")
				await frames(5)
				menu2._show_mission(str(story.listing()[0]["id"]))
				await frames(20)
				await snap("menu_briefing")
	if _want("tutorial"):
		Game.start("tutorial", {"tutorial": true, "seed": 3})
		await frames(60)
		await snap("tutorial")
		var tut: SD2Tutorial = ui_mod.game_ui.tutorial
		if tut != null:
			tut.go_to(4)
			await frames(20)
			await snap("tutorial_select")
			tut.go_to(8)
			await frames(20)
			await snap("tutorial_build")
			ui_mod.game_ui.open_screen("build")
			await frames(30)
			await snap("tutorial_build_screen")
