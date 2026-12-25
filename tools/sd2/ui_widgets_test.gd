## The interface on its own, over the stand-in data of SD2UIDemo: the HUD
## builds and follows the selection, every screen opens and closes, the
## command bar and the screens send the right commands, settings and key
## bindings change and reset.
extends SD2Test

var demo: SD2UIDemo
var bridge: SD2UIBridge
var ui: SD2GameUI


func _frames(n: int) -> void:
	for i in n:
		demo.tick(0.05)
		await get_tree().process_frame


func _sent(id: String) -> Array:
	return demo.log.filter(func(e): return e[0] == id)


func _key(code: int, ctrl := false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.ctrl_pressed = ctrl
	ev.pressed = true
	return ev


func run() -> void:
	SD2Keys.persist = false
	SD2Keys.setup()
	SD2Settings.ensure()
	demo = SD2UIDemo.new()
	bridge = SD2UIBridge.new(demo)
	demo.bridge = bridge
	add_child(bridge)
	ui = SD2GameUI.new(bridge)
	add_child(ui)
	await _frames(6)
	check(ui.top != null and ui.minimap != null and ui.commands != null and ui.selection != null, "the HUD builds all its panels")
	check(bridge.resources().size() == 3 and ui.top.resource_chip("ore") != null, "the top bar shows a chip per resource")

	# selection panel follows the selection
	var ids: Array = bridge.units()
	bridge.send("select", {"ids": [ids[0]]})
	await _frames(3)
	ui.selection.refresh()
	check(ui.selection._mode == "single", "one ship selected shows the single-ship panel")
	bridge.send("select", {"ids": ids.slice(0, 8)})
	await _frames(3)
	ui.selection.refresh()
	check(ui.selection._mode == "cards" and ui.selection.card(ids[1]) != null, "several ships show a wall of cards")
	bridge.send("select", {"ids": ids})
	await _frames(3)
	ui.selection.refresh()
	check(ids.size() > SD2SelectionPanel.MAX_CARDS and ui.selection._mode == "stacks", "a big selection stacks by type")
	check(ui.selection._card_size(40) < ui.selection._card_size(4), "cards shrink to fit a big selection")

	# command bar
	bridge.send("select", {"ids": ids.slice(0, 8)})
	await _frames(3)
	ui.commands.refresh()
	check(ui.commands.button("move") != null and ui.commands.button("stop") != null, "the command bar offers orders for the selection")
	demo.log.clear()
	ui.commands.press("stop")
	check(_sent("order").size() == 1 and _sent("order")[0][1].get("order") == "stop", "pressing a command sends the order")
	ui.commands.press("stance:passive")
	check(_sent("stance").size() == 1 and _sent("stance")[0][1].get("value") == "passive", "tactics buttons send the stance")
	demo.log.clear()
	ui._hud_key(_key(KEY_S))
	check(_sent("order").size() == 1, "the Stop key does what the button does")

	# groups
	demo.log.clear()
	ui._hud_key(_key(KEY_3, true))
	check(_sent("group_set").size() == 1 and int(_sent("group_set")[0][1].get("n", 0)) == 3, "Ctrl+3 sets control group 3")
	ui._hud_key(_key(KEY_3))
	check(_sent("group_select").size() == 1, "3 selects it")

	# screens
	for which: String in ["build", "research", "fleet", "pause", "settings", "help"]:
		var s := ui.open_screen(which)
		await _frames(5)
		check(s != null and ui.screen_id == which and ui.is_modal(), "the %s screen opens" % which)
		ui.close_screen()
		await _frames(12)
		check(ui.screen == null or not is_instance_valid(ui.screen) or ui.screen.is_closing(), "the %s screen closes" % which)
	await _frames(10)

	# build screen
	var build := ui.open_screen("build") as SD2BuildScreen
	await _frames(5)
	demo.log.clear()
	var producers := bridge.producers()
	var first: String = producers[0]["options"][0]
	for t: String in producers[0]["options"]:
		if bool(bridge.build_option(producers[0]["id"], t).get("ok", false)):
			first = t
			break
	build.queue(first, 2)
	check(_sent("build").size() == 1 and int(_sent("build")[0][1].get("count", 0)) == 2, "the build screen queues ships")
	ui.close_screen()
	await _frames(14)

	# research screen
	var research := ui.open_screen("research") as SD2ResearchScreen
	await _frames(5)
	demo.log.clear()
	var pick := ""
	for t: Dictionary in bridge.tech():
		if t["state"] == "available" and bridge.short_of(t.get("cost", {})).is_empty():
			pick = t["id"]
			break
	check(pick != "", "the demo tree has something to research")
	research.research(pick)
	check(_sent("research").size() == 1 and _sent("research")[0][1].get("id") == pick, "the research screen starts a project")
	ui.close_screen()
	await _frames(14)

	# Esc: back out of things in order, then the pause menu
	demo.log.clear()
	ui._hud_key(_key(KEY_ESCAPE))
	await _frames(4)
	check(ui.screen_id == "pause", "Esc with nothing to cancel opens the pause menu")
	check(_sent("pause").size() >= 1 and bool(_sent("pause")[0][1].get("on", false)), "the pause menu pauses the game")
	ui.close_screen()
	await _frames(14)

	# alerts and subtitles
	bridge.push_alert("under_attack", "Mothership under attack", "danger", Vector2(100, 50))
	await _frames(3)
	check(ui.alerts.count() >= 1, "an alert shows on the HUD")
	bridge.say("Fleet Command", "Hold the line.")
	await _frames(3)
	check(ui.subtitles.visible, "a line of dialogue shows as a subtitle")

	# settings
	var before: Variant = SD2Settings.get_value("ui_scale")
	SD2Settings.set_value("ui_scale", 1.25, false)
	await _frames(3)
	check(is_equal_approx(ui.root.scale.x, 1.25) or is_equal_approx(ui._scale, 1.25), "the interface size setting rescales the HUD")
	SD2Settings.set_value("ui_scale", before, false)

	# key bindings
	var taken := SD2Keys.assign("sd2_build", "kb0", _key(KEY_S))
	check(taken != "" and SD2Keys.binds("sd2_order_stop")["kb"][0] == null, "binding a taken key clears it from the other action")
	check(SD2Keys.pressed(_key(KEY_S), "sd2_build") and not SD2Keys.pressed(_key(KEY_S), "sd2_order_stop"), "the new binding is live")
	check(SD2Keys.hint("sd2_build") == "S", "key hints follow the binding")
	SD2Keys.reset("sd2_build")
	SD2Keys.reset("sd2_order_stop")
	check(SD2Keys.pressed(_key(KEY_B), "sd2_build") and SD2Keys.pressed(_key(KEY_S), "sd2_order_stop"), "reset puts the defaults back")
	check(not SD2Keys.pressed(_key(KEY_A), "sd2_select_army") and SD2Keys.pressed(_key(KEY_A, true), "sd2_select_army"), "modifiers must match exactly")

	ui.queue_free()
	bridge.queue_free()
	await get_tree().process_frame
	SD2UI.release()
