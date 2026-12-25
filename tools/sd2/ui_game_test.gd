## The interface over the real game: the adapter turns a skirmish into the
## data the HUD shows (two resources, the people's own ship names and
## prices, the tech tree) and carries commands back (select, orders,
## build, research, tactics, groups).  Also builds the title screen.
extends SD2Test


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _state(bridge: SD2UIBridge, id: String) -> String:
	return str(bridge.tech_by_id(id).get("state", ""))


func run() -> void:
	SD2Keys.persist = false
	var mod: SD2UIModule = Game.modules.get("ui")
	check(mod != null and Game.menu_factory.is_valid(), "the interface module registers and gives the game its title screen")

	# the title screen
	var menu: SD2MainMenu = Game.menu_factory.call()
	add_child(menu)
	await _frames(3)
	check(menu._rows.has("skirmish") and menu._rows.has("campaign") and menu._rows.has("quit"), "the title screen has its rows")
	for pg: String in ["skirmish", "campaign", "load", "drift", "onslaught", ""]:
		menu._show_page(pg)
		await _frames(2)
	menu._show_page("skirmish")
	await _frames(2)
	check(menu._map_view != null and not menu._map_view.map.is_empty(), "the skirmish page shows the chosen map")
	var dnote := menu.find_child("DifficultyNote", true, false) as Label
	check(dnote != null and dnote.text.begins_with(SD2Skirmish.DIFFICULTIES[int(menu.setup["difficulty"])]), "the skirmish page says what the difficulty means")
	check(SD2MainMenu.DIFFICULTY_NOTES.size() == SD2Skirmish.DIFFICULTIES.size(), "every difficulty has its description")
	menu.setup["map"] = "belt"
	menu.setup["enemies"] = 3
	menu._sync_map()
	menu.setup["map"] = "crossing"
	menu._sync_map()
	check(int(menu.setup["enemies"]) == 2, "enemy count is held to what the map allows")
	# launching covers the menu first, then starts
	var ran := [0]
	menu._launch(func(): ran[0] += 1)
	menu._launch(func(): ran[0] += 1)          # a second press does nothing
	check(menu.find_child("Launching", true, false) != null and ran[0] == 0, "launching covers the menu before the match starts")
	await _frames(4)
	check(ran[0] == 1 and not menu._launching, "then starts once, and uncovers the menu if nothing started")
	menu.queue_free()
	mod.menu = null
	await _frames(2)

	# a real match with the HUD over it
	var w := start("skirmish", {"map": "crossing", "enemies": 1, "difficulty": 1, "fleet": 1, "ru": 3000.0})
	var ui := mod.attach(w)
	var bridge := mod.bridge
	await _frames(4)
	check(ui != null and bridge != null and ui.top != null, "the HUD attaches to a world")
	var me := Game.player_team_id
	var res := bridge.resources()
	check(res.size() == 2 and res[0]["id"] == "ru" and res[1]["id"] == "exotics", "the top bar reads RU and Exotics from the fleet module")
	check(is_equal_approx(float(res[0]["amount"]), floorf(w.team(me).ru)), "the RU chip shows the bank")
	check(int(bridge.supply()["cap"]) == w.team(me).pop_cap, "supply shows the fleet cap")
	check(bridge.units().size() == w.units_of(me).size(), "every ship the player owns is listed")

	var ms := w.mothership(me)
	var mu := bridge.unit(ms.uid)
	check(mu["name"] == ms.def["name"] and float(mu["hp_max"]) == ms.max_hp and mu["relation"] == "own", "a unit card carries the ship's name and hull")
	check(mu.has("shield_max") and mu.has("status") and mu["klass"] == "mothership", "and its shield, status and class from the fleet module")

	# ship types use the people's own names and both prices
	var col := bridge.unit_type("collector")
	check(not col.is_empty() and float(col["cost"].get("ru", 0.0)) > 0.0 and col["icon"] == "harvester", "a ship type has a price and an icon")
	var producers := bridge.producers()
	check(producers.size() >= 1 and producers[0]["id"] == ms.uid and (producers[0]["options"] as Array).has("collector"), "the mothership is a shipyard with a build menu")
	var opt := bridge.build_option(ms.uid, "collector")
	check(bool(opt["ok"]), "a collector can be built at once")
	var locked := bridge.build_option(ms.uid, "destroyer")
	check(not bool(locked["ok"]) and str(locked["reason"]).begins_with("Needs research"), "a destroyer says what research it needs")

	# build through the bridge
	var ru0 := w.team(me).ru
	bridge.send("build", {"producer": ms.uid, "type": "collector", "count": 2})
	check(ms.build_queue.size() == 2 and w.team(me).ru < ru0, "the build command queues ships and takes the price")
	check((bridge.producers()[0]["queue"] as Array).size() == 2, "the queue shows in the build manager")
	bridge.send("build_cancel", {"producer": ms.uid, "index": 1})
	check(ms.build_queue.size() == 1, "a queued ship can be cancelled")

	# research through the bridge
	var tech := bridge.tech()
	check(tech.size() >= 30 and _state(bridge, "strike_drive") == "available", "the tech tree comes from the fleet module")
	var rs := bridge.research()
	check(int(rs["slots"]) >= 1 and (rs["branches"] as Array).size() >= 6, "labs and branches are listed")
	bridge.send("research", {"id": "strike_drive"})
	check(_state(bridge, "strike_drive") == "active", "research starts from the interface")
	check((bridge.research()["active"] as Array).has("strike_drive"), "and shows as the lab's project")
	bridge.send("research", {"id": "corvette_chassis"})
	check(_state(bridge, "corvette_chassis") == "queued", "a second project waits for a free lab")
	bridge.send("research_cancel", {"id": "corvette_chassis"})
	check(_state(bridge, "corvette_chassis") == "available", "a queued project can be removed")
	advance(w, float(bridge.tech_by_id("strike_drive")["time"]) + 2.0)
	check(_state(bridge, "strike_drive") == "done", "the project finishes")

	# screens over real data
	for which: String in ["build", "research", "fleet"]:
		var s := ui.open_screen(which)
		await _frames(4)
		s.refresh()
		check(s != null and ui.screen_id == which, "the %s screen opens over the real game" % which)
		s.close_now()
		await _frames(2)

	# selection and orders need the input rig
	Game.stop()
	await _frames(2)
	w = Game.start("skirmish", {"map": "crossing", "enemies": 1, "fleet": 1, "seed": 5, "force_view": true})
	w.auto_step = false
	await _frames(3)
	ui = mod.game_ui
	bridge = mod.bridge
	check(ui != null and Game.input != null, "a world with a view gets the HUD by itself")
	if ui == null or Game.input == null:
		return
	me = Game.player_team_id
	var warships: Array = w.units_of(me).filter(func(u): return not u.weapons.is_empty() and u.klass != "mothership")
	var miners: Array = w.units_of(me).filter(func(u): return u.has_ability("harvest"))
	check(not warships.is_empty() and not miners.is_empty(), "the starter fleet has warships and collectors")
	bridge.send("select", {"ids": warships.map(func(u): return u.uid)})
	check(bridge.selection().size() == warships.size(), "selecting from the interface selects in the game")
	var ids: Array = bridge.commands().map(func(c): return c["id"])
	check(ids.has("move") and ids.has("attack") and ids.has("stop") and ids.has("stance:aggressive"), "warships get move, attack, stop and tactics")
	check(not ids.has("harvest"), "warships are not offered Harvest")
	bridge.send("stance", {"value": "passive"})
	check(warships[0].stance == SD2Unit.Stance.PASSIVE, "the tactics command sets the stance")
	bridge.send("order", {"order": "attack"})
	check(Game.input.mode == "attack_move", "Attack arms the click mode")
	bridge.send("order_cancel")
	check(Game.input.mode == "", "and cancels")
	bridge.send("order_at", {"pos": Vector2(300, 200)})
	check(warships[0].order_type() == "move", "a right click on the map sends the ships")
	bridge.send("group_set", {"n": 2})
	bridge.send("select", {"ids": [miners[0].uid]})
	check(bridge.groups().size() == 1 and int(bridge.groups()[0]["n"]) == 2 and int(bridge.groups()[0]["count"]) == warships.size(), "control groups show with their size")
	ids = bridge.commands().map(func(c): return c["id"])
	check(ids.has("harvest"), "a collector is offered Harvest")
	bridge.send("order", {"order": "stop"})
	bridge.send("order", {"order": "harvest"})
	check(miners[0].order_type() == "harvest", "Harvest sends it mining")
	bridge.send("group_select", {"n": 2})
	check(bridge.selection().size() == warships.size(), "the group key selects the group")
	check(bridge.contacts().size() >= w.units_of(me).size(), "the sensors map lists contacts")
	check((bridge.map()["radius"] as float) > 1000.0, "and knows the size of the map")

	# keys the core has wired in are swallowed by the HUD so rebinding works
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_S
	ev.keycode = KEY_S
	ev.pressed = true
	check(mod.adapter.ui_swallow_key(ev), "the HUD keeps the core's wired keys to itself")
	ui.commands.refresh()
	ui._hud_key(ev)
	check(warships[0].order_type() != "move", "S stops the selected ships through the HUD")

	# alerts from the game
	var n0 := ui.alerts.count()
	Bus.notify.emit("Collector under attack", "bad", miners[0].pos)
	await _frames(2)
	check(ui.alerts.count() == n0 + 1, "a game notice becomes a HUD alert")
	Bus.speech.emit("Fleet Command", "All ships, form on the Mothership.", "")
	await _frames(2)
	check(ui.subtitles.visible, "a spoken line shows as a subtitle")
	await _extra(mod, w)
	await _settings(mod, w)
	await _hud_extras(mod, w)
	Game.stop()
	await _frames(2)
	# a won campaign mission carries its stars to the end screen's figures
	var mw := Game.start("m01_slipway", {"record": false, "skip_intro": true, "force_view": true, "seed": 5})
	mw.auto_step = false
	await _frames(3)
	check(mw.scenario.get("result") is Dictionary and not mod.bridge.stats().has("stars"), "an unfinished mission has no stars yet")
	mw.scenario.set("result", {"stars": 2, "difficulty": 1, "bonus": 1, "bonus_of": 2, "time": 100.0})
	var st := mod.bridge.stats()
	var names := (st.get("lines", []) as Array).map(func(l): return "%s=%s" % [l["name"], l["value"]])
	check(int(st.get("stars", 0)) == 2 and str(st.get("difficulty", "")) == "Captain" and names.has("Bonus objectives=1 of 2"), "a scored mission reports stars, difficulty and bonus count: %s %s" % [str(st.get("stars")), str(st.get("difficulty"))])
	# restarting from inside a match covers the screen first, then builds the new world
	var old_ui := mod.game_ui
	mod.bridge.send("load", {"slot": "ui_test_no_such_slot"})
	check(old_ui.get_node_or_null("Busy") == null, "loading a slot that is not there covers nothing")
	mod.bridge.send("restart")
	mod.bridge.send("restart")          # a second press does nothing
	check(old_ui.get_node_or_null("Busy") != null and Game.world == mw, "restarting covers the screen before the new world is built")
	await _frames(5)
	check(Game.world != null and Game.world != mw and mod.game_ui != null and mod.game_ui != old_ui and mod.game_ui.get_node_or_null("Busy") == null, "then the mission starts again, uncovered")
	check(Game.world != null and Game.world.scenario != null and str(Game.world.scenario.scenario_id) == "m01_slipway", "and it is the same mission")
	Game.stop()
	await _frames(2)


## Appended checks: gamepad reticle, held camera actions, objective rows.
func _extra(mod: SD2UIModule, w: SD2World) -> void:
	var ui := mod.game_ui
	var cam: SD2Camera = Game.camera
	var me := Game.player_team_id
	# objectives in both dialects
	Bus.objectives_changed.emit([{"id": "a", "text": "Hold", "done": true}, {"id": "b", "text": "Scout", "state": "failed", "kind": "secondary"}, {"id": "c", "text": "Win", "state": "active", "kind": "primary"}])
	var rows := mod.bridge.objectives()
	check(rows.size() == 3 and bool(rows[0]["done"]) and bool(rows[1]["failed"]) and bool(rows[1]["optional"]) and not bool(rows[2]["done"]), "objectives read the core's and the story's fields")
	# the reticle: aim the view at a ship, select it, then order a move
	var ship: SD2Unit = w.units_of(me).filter(func(u): return not u.weapons.is_empty() and u.klass != "mothership")[0]
	cam.jump_to(ship.pos, 120.0)
	await _frames(3)
	Game.input.clear_selection()
	var centre := get_viewport().get_visible_rect().size * 0.5
	mod.adapter.ui_pointer("left", centre)
	check(Game.input.selection.size() == 1 and Game.input.selection[0].team_id == me, "the gamepad reticle selects the ship under it")
	var picked: SD2Unit = Game.input.selection[0]
	cam.jump_to(picked.pos + Vector3(260, 0, -260), 200.0)
	await _frames(3)
	mod.adapter.ui_pointer("right", centre)
	check(picked.order_type() == "move", "and gives the smart order where it points")
	var f0 := cam.focus
	var y0 := cam.yaw
	var d0 := cam.dist
	mod.adapter.ui_camera_move(Vector2(1, 0), 0.0, 0.0, 0.2)
	mod.adapter.ui_camera_move(Vector2.ZERO, 1.0, 0.0, 0.2)
	mod.adapter.ui_camera_move(Vector2.ZERO, 0.0, 1.0, 0.2)
	check(cam.focus.distance_to(f0) > 1.0 and absf(cam.yaw - y0) > 0.05 and cam.dist < d0, "held camera actions pan, turn and zoom the view")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_Y
	b.pressed = true
	ui.commands.refresh()
	ui._hud_key(b)
	var owner := get_viewport().gui_get_focus_owner()
	check(owner != null and ui.commands.is_ancestor_of(owner), "the command bar takes focus for the gamepad")
	check(ui._leave_commands() and get_viewport().gui_get_focus_owner() == null, "and gives it back")


## Appended checks: settings reach the game, hints, turning minimap, range rings, slipways.
func _settings(mod: SD2UIModule, w: SD2World) -> void:
	var ui := mod.game_ui
	var me := Game.player_team_id
	check(mod.live != null, "the settings are wired to the game")
	SD2Settings.set_value("edge_pan", false, false)
	check(not Game.camera.edge_pan, "edge panning follows its setting")
	SD2Settings.set_value("edge_pan", true, false)
	SD2Settings.set_value("autosave", 10, false)
	check(is_equal_approx(Game.autosave_every, 600.0), "the autosave setting sets the game's timer")
	SD2Settings.set_value("autosave", 5, false)
	SD2Settings.set_value("health_bars", "always", false)
	check(Game.overlay.show_all_bars, "health bars: always")
	SD2Settings.set_value("health_bars", "damaged", false)
	check(not Game.overlay.show_all_bars, "health bars: hit or selected")
	for id: String in SD2Settings.hidden:
		check(not SD2Settings.in_section(str(SD2Settings.OPTIONS[id]["section"])).has(id), "a setting with no hook (%s) is not offered" % id)
	for section: String in SD2Settings.SECTIONS:
		check(not SD2Settings.in_section(section).is_empty(), "the %s page has settings" % section)
	# range rings
	Game.input.select(w.units_of(me).filter(func(u): return u.attack_range > 1.0).slice(0, 3))
	Game.camera.jump_to(Game.input.selection[0].pos, 900.0)
	await _frames(3)
	check(mod.bridge.range_rings().size() >= 1, "the selected warships have range rings to draw")
	# the minimap can turn with the view and still map clicks back
	SD2Settings.set_value("minimap_rotate", true, false)
	Game.camera.yaw = 1.1
	Game.camera._yaw = 1.1
	ui.minimap._info = mod.bridge.map()
	var p := Vector2(320, -140)
	check(ui.minimap.to_world(ui.minimap.to_map(p)).distance_to(p) < 0.5, "a turned minimap maps points there and back")
	var fwd := Vector2(-sin(1.1), -cos(1.1)) * 400.0
	var on_map := ui.minimap.to_map(fwd) - ui.minimap.to_map(Vector2.ZERO)
	check(absf(on_map.x) < 0.5 and on_map.y < 0.0, "and what is ahead of the camera is up")
	SD2Settings.set_value("minimap_rotate", false, false)
	# hints: once each, as a quiet alert
	SD2Settings.seen.clear()
	var hints: SD2Hints = ui.hints
	hints.show_hint("build")
	check(hints.current == "build" and hints._toast.visible and SD2Settings.hint_seen("build"), "a hint shows under the top bar")
	check(is_equal_approx(hints.toast_y(40.0), 54.0), "a hint sits under the top bar")
	ui.open_screen("research")
	await _frames(3)
	check(hints.toast_y(40.0) > hints.size.y * 0.8 and hints._toast.position.y > hints.size.y * 0.8, "and under the window when a screen is open")
	ui.close_screen()
	await _frames(12)
	hints._age = SD2Hints.SHOW_TIME
	await _frames(2)
	hints.show_hint("build")
	check(hints.current == "" and not hints._toast.visible, "and only once")
	for hid: String in SD2Hints.HINTS:
		check(not SD2Tutorial.fill_keys(str(SD2Hints.HINTS[hid]["text"])).contains("(unbound)"), "the %s hint names real keys" % hid)
	SD2Settings.seen.clear()
	# slipways
	var ms := w.mothership(me)
	var prods := mod.bridge.producers().filter(func(pr): return pr["id"] == ms.uid)
	check(prods.size() == 1 and int(prods[0].get("lanes", 0)) >= 1, "a shipyard says how many slipways it has")


## Appended checks: hover card, edge arrows, idle chip, held health bars, manual, end screen.
func _hud_extras(mod: SD2UIModule, w: SD2World) -> void:
	var ui := mod.game_ui
	var me := Game.player_team_id
	# idle support ships
	var idle := int(mod.bridge.supply().get("idle", -1))
	ui.top._t = 0.0
	ui.top._process(0.01)
	check(idle >= 0 and ui.top.idle_chip().visible == (idle > 0), "the top bar counts idle support ships")
	# the hover card
	var ship: SD2Unit = w.units_of(me)[0]
	Game.input.hover = ship
	Game.input.blocked = false
	check(mod.bridge.hover() == ship.uid, "the ship under the mouse is known")
	ui.hover_card.track(ship.uid, Vector2(400, 300), ui.root.size, 0.2)
	ui.hover_card.track(ship.uid, Vector2(400, 300), ui.root.size, 0.4)
	check(ui.hover_card.visible and ui.hover_card._name.text == ship.display_name(), "and gets a card with its name after a moment")
	ui.hover_card.track(null, Vector2(400, 300), ui.root.size, 1.0)
	check(not ui.hover_card.visible, "which goes when the mouse moves off")
	Game.input.hover = null
	# arrows for trouble off the screen
	var n0 := ui.edge_pings.count()
	mod.bridge.push_alert("under_attack", "Collector under attack", "danger", Vector2(4000, -3000))
	mod.bridge.push_alert("build_done", "Sabre ready", "good", Vector2(100, 100))
	check(ui.edge_pings.count() == n0 + 1, "an alert with a place and a danger gets an edge arrow, good news does not")
	ui.edge_pings.size = Vector2(1920, 1080)
	check(ui.edge_pings.edge_point(Vector2(900, 500), false) == null, "nothing is drawn for a place in view")
	var e: Variant = ui.edge_pings.edge_point(Vector2(-800, 560), false)
	check(e is Vector2 and (e as Vector2).x < 60.0, "a place off to the left gets its arrow on the left edge")
	var eb: Variant = ui.edge_pings.edge_point(Vector2(300, 560), true)
	check(eb is Vector2 and (eb as Vector2).x > 1800.0, "a place behind the camera is pointed at the other way")
	# held health bars
	mod.adapter.ui_hold_bars(true)
	check(Game.overlay.show_all_bars, "holding the key shows every health bar")
	mod.adapter.ui_hold_bars(false)
	check(not Game.overlay.show_all_bars, "and letting go puts them back")
	# the field manual
	var help := ui.open_screen("help") as SD2HelpScreen
	await _frames(3)
	check(help != null and help.ship_types().size() >= 5, "the field manual lists the fleet's ships")
	for pg: String in ["ships", "controls", "basics"]:
		help.show_page(pg)
		await _frames(2)
		check(help.page == pg and help._body.get_child_count() > 0, "the manual's %s page builds" % pg)
	for t: Array in SD2HelpScreen.TOPICS:
		check(not SD2Tutorial.fill_keys(str(t[2])).contains("(unbound)"), "manual topic '%s' names real keys" % str(t[1]))
	ui.close_screen()
	await _frames(12)
	# the verdict
	Bus.objectives_changed.emit([{"id": "a", "text": "Win", "state": "done", "kind": "primary"}, {"id": "b", "text": "Lose nothing", "state": "failed", "kind": "secondary"}])
	var end := ui.open_screen("end", {"victory": true, "reason": "Done."})
	await _frames(3)
	check(end != null and end.title != "Victory" and not end.show_close, "the end screen opens with the mission's name and cannot be backed out of")
	end.close_now()
	await _frames(3)
	# a locked ship points at the research that unlocks it
	var bs := ui.open_screen("build") as SD2BuildScreen
	await _frames(4)
	bs.refresh()
	var yard: Variant = (mod.bridge.producers()[0] as Dictionary).get("id")
	var locked_type := ""
	var need := ""
	for t in bs._tiles:
		var o := mod.bridge.build_option(yard, str(t))
		if not bs.research_needed(o).is_empty():
			locked_type = str(t)
			need = bs.research_needed(o)
			break
	check(not locked_type.is_empty(), "some ship in the yard is locked behind research the tree knows")
	if not locked_type.is_empty():
		bs.hovered_type = locked_type
		bs.refresh()
		await _frames(3)
		var go := bs.find_child("ShowInResearch", true, false) as Button
		check(go != null, "a locked ship offers to show its research")
		if go != null:
			go.pressed.emit()
			await _frames(4)
			check(ui.screen_id == "research" and (ui.screen as SD2ResearchScreen).selected == need, "and the research screen opens on that project")
	ui.close_screen()
	await _frames(12)
	# the sensors frame's title and the objectives do not share a corner
	ui.set_sensors(true)
	check(ui.objectives.position.y >= 120.0, "objectives move under the sensors title")
	ui.set_sensors(false)
	check(is_equal_approx(ui.objectives.position.y, 62.0), "and back when the view returns")
	# what a group is doing
	check(SD2SelectionPanel.group_status({"Mining": 3}) == "Mining" and SD2SelectionPanel.group_status({"Mining": 2, "Idle": 1}) == "Mixed orders"
		and SD2SelectionPanel.group_status({"Idle": 4, "Under attack": 1}) == "Under attack" and SD2SelectionPanel.group_status({}) == "", "a group's status line: shared order, mixed, or trouble first")
	# a campaign win shows its stars
	check(not mod.bridge.stats().has("stars"), "a skirmish is not scored in stars")
	var scored := ui.open_screen("end", {"victory": true, "reason": "Done.", "stars": 2, "difficulty": "Captain"})
	await _frames(3)
	var srow := scored.find_child("Stars", true, false)
	check(srow != null and (srow.get_node("Star1") as SD2IconRect).color == SD2UI.AMBER and (srow.get_node("Star2") as SD2IconRect).color == SD2UI.FAINT, "the end screen lights the stars a campaign win earned")
	scored.close_now()
	await _frames(3)
	var lost := ui.open_screen("end", {"victory": false, "stars": 2})
	await _frames(3)
	check(lost.find_child("Stars", true, false) == null, "and shows none for a defeat")
	lost.close_now()
	await _frames(3)
	# pictures are drawn by their used part, so a ship fills its tile
	var pic: Variant = mod.bridge.unit(ship.uid).get("portrait")
	if pic is Texture2D:
		var used := SD2UI.used_rect(pic)
		check(used.size.x >= 4.0 and used.size.y >= 4.0 and Rect2(Vector2.ZERO, (pic as Texture2D).get_size()).grow(0.5).encloses(used), "a portrait's used part lies inside the picture")
		check(SD2UI.used_rect(pic) == used, "and is found once")
	# a punctuation key is named in a sentence
	var said := SD2Tutorial.fill_keys("{sd2_select_idle} finds one, and so does {sd2_select_idle}.")
	check(said == "The period key finds one, and so does the period key.", "punctuation keys are named in prose: " + said)
	check(SD2Tutorial.fill_keys("{sd2_last_alert} jumps.") == "Backspace jumps.", "short key names are written out in prose: " + SD2Tutorial.fill_keys("{sd2_last_alert} jumps."))
	# standing notes from a mode (the hunt, the holds) are not goals
	Bus.objectives_changed.emit([{"id": "drive", "text": "Drift drive 40%", "done": false},
		{"id": "hold", "text": "Holds carry 5000 RU", "done": false, "optional": true, "warn": true},
		{"id": "hunt", "text": "The hunt is far behind", "done": false, "warn": false}])
	var rows := mod.bridge.objectives()
	check(rows.size() == 3 and not bool(rows[0].get("note", false)) and bool(rows[1]["note"]) and bool(rows[1]["warn"]) and bool(rows[2]["note"]) and not bool(rows[2]["warn"]), "rows that carry a warning flag are notes")
	var hold_look := SD2Objectives.look(rows[1])
	check(str(hold_look["icon"]) == "warn" and not str(hold_look["text"]).begins_with("Bonus") and hold_look["color"] == SD2UI.AMBER, "a warning note is amber and is not called a bonus")
	check(str(SD2Objectives.look(rows[2])["icon"]) == "info" and str(SD2Objectives.look(rows[0])["icon"]) == "diamond", "a quiet note and a goal look different")
	check(str(SD2Objectives.look({"text": "Scout", "optional": true})["text"]) == "Bonus: Scout", "a real bonus goal still says so")
