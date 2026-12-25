## Player input, driven with synthetic mouse and key events through a real
## camera: click select, box select, groups, right-click orders, the move
## disc with height, box attack, rally points and the sensors view.
extends SD2Test

var inp: SD2Input
var cam: SD2Camera


func _click(button: int, at: Vector2, shift := false, ctrl := false, alt := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = at
		ev.shift_pressed = shift
		ev.ctrl_pressed = ctrl
		ev.alt_pressed = alt
		inp._unhandled_input(ev)


func _drag(button: int, a: Vector2, b: Vector2, shift := false, ctrl := false) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = button
	down.pressed = true
	down.position = a
	down.ctrl_pressed = ctrl
	inp._unhandled_input(down)
	for i in 5:
		var mv := InputEventMouseMotion.new()
		mv.position = a.lerp(b, float(i + 1) / 5.0)
		mv.relative = (b - a) / 5.0
		mv.shift_pressed = shift
		mv.ctrl_pressed = ctrl
		inp._unhandled_input(mv)
	var up := InputEventMouseButton.new()
	up.button_index = button
	up.pressed = false
	up.position = b
	up.shift_pressed = shift
	up.ctrl_pressed = ctrl
	inp._unhandled_input(up)


func _key(code: int, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	inp._unhandled_input(ev)


func _move_mouse(at: Vector2, rel := Vector2.ZERO, shift := false) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.relative = rel
	mv.shift_pressed = shift
	inp._unhandled_input(mv)


func _scr(p: Vector3) -> Vector2:
	return cam.unproject_position(p)


func run() -> void:
	var w := start("sandbox", {"targets": true, "force_view": true})
	inp = Game.input
	cam = Game.camera
	check(inp != null and cam != null, "a view exists (camera and input)")
	if inp == null:
		return
	var pid := Game.player_team_id
	var ms := w.mothership(pid)
	var fighters: Array = []
	for u in w.units_of(pid):
		if u.def_id == "interceptor":
			fighters.append(u)
	cam.jump_to(SD2Orders.centroid(fighters), 400.0)
	await get_tree().process_frame
	var size := cam.get_viewport().get_visible_rect().size
	check(size.x > 10.0, "viewport has a size (%s)" % size)

	# click select
	var f0: SD2Unit = fighters[0]
	_click(MOUSE_BUTTON_LEFT, _scr(f0.pos))
	check(inp.selection.size() == 1 and inp.selection[0] == f0, "left click selects the ship under the cursor")
	_click(MOUSE_BUTTON_LEFT, _scr(fighters[1].pos), true)
	check(inp.selection.size() == 2, "shift click adds a ship")
	_click(MOUSE_BUTTON_LEFT, Vector2(3, 3))
	check(inp.selection.is_empty(), "clicking empty space clears the selection")

	# box select: everything on screen, the mothership left out
	_drag(MOUSE_BUTTON_LEFT, Vector2(0, 0), size)
	var has_ms := inp.selection.has(ms)
	check(inp.selection.size() >= fighters.size() and not has_ms, "box select takes the ships and leaves the mothership (%d)" % inp.selection.size())

	# groups
	inp.select(fighters)
	_key(KEY_1, true)
	inp.clear_selection()
	_key(KEY_1)
	check(inp.selection.size() == fighters.size(), "Ctrl+1 then 1 recalls the group")
	check(fighters[0].group == 1, "ships know their group")

	# right click on space: a move order on the fleet's level
	var c := SD2Orders.centroid(fighters)
	var want := c + Vector3(150, 0, -120)
	_click(MOUSE_BUTTON_RIGHT, _scr(want))
	check(fighters[0].order_type() == "move", "right click on space orders a move")
	advance(w, 12.0)
	var c2 := SD2Orders.centroid(fighters)
	check(c2.distance_to(want) < 60.0, "the group flew to the clicked point (off by %.0f)" % c2.distance_to(want))

	# shift right click queues waypoints
	cam.jump_to(c2, 500.0)
	await get_tree().process_frame
	_click(MOUSE_BUTTON_RIGHT, _scr(c2 + Vector3(100, 0, 0)))
	_click(MOUSE_BUTTON_RIGHT, _scr(c2 + Vector3(100, 0, 100)), true)
	check(fighters[0].orders.size() == 2, "shift right click queues a second waypoint")
	advance(w, 10.0)

	# move disc with height
	inp.select(fighters)
	_key(KEY_M)
	check(inp.mode == "move", "M opens the movement disc")
	var c3 := SD2Orders.centroid(fighters)
	cam.jump_to(c3, 600.0)
	await get_tree().process_frame
	_move_mouse(_scr(c3 + Vector3(-200, 0, -100)))
	_move_mouse(_scr(c3 + Vector3(-200, 0, -100)), Vector2(0, -90), true)
	check(inp.disc_height > 20.0, "Shift + mouse up raises the disc target (%.0f)" % inp.disc_height)
	var target := inp.disc_target()
	_click(MOUSE_BUTTON_LEFT, _scr(c3 + Vector3(-200, 0, -100)))
	check(inp.mode == "", "clicking confirms and closes the disc")
	advance(w, 14.0)
	var c4 := SD2Orders.centroid(fighters)
	check(c4.distance_to(target) < 60.0, "the group reached the disc point, height included (off by %.0f, y %.0f)" % [c4.distance_to(target), c4.y])

	# right click an enemy = attack; a friend = guard
	Game.reveal_all = true
	w._update_visibility()
	var foe: SD2Unit = w.enemies_of(pid)[0]
	cam.jump_to(foe.pos, 300.0)
	await get_tree().process_frame
	_click(MOUSE_BUTTON_RIGHT, _scr(foe.pos))
	check(fighters[0].order_type() == "attack" and fighters[0].orders[0]["target"] == foe, "right click an enemy orders an attack")
	# Ctrl+drag: attack everything in the box
	_drag(MOUSE_BUTTON_LEFT, Vector2(0, 0), size, false, true)
	check(fighters[0].orders.size() >= 2, "Ctrl+drag queues attacks on every enemy in the box (%d)" % fighters[0].orders.size())
	inp.order_stop()
	check(fighters[0].orders.is_empty(), "stop clears orders")
	cam.jump_to(ms.pos, 500.0)
	await get_tree().process_frame
	_click(MOUSE_BUTTON_RIGHT, _scr(ms.pos))
	check(fighters[0].order_type() == "guard", "right click a friend orders a guard")

	# rally point
	inp.select([ms])
	var rp := ms.pos + Vector3(300, 0, 0)
	_click(MOUSE_BUTTON_RIGHT, _scr(rp), false, false, true)
	check(ms.rally.distance_to(rp) < 30.0, "Alt+right click sets the rally point")

	# formations, stance, sensors
	inp.select(fighters)
	var f_before: int = fighters[0].formation
	_key(KEY_TAB)
	check(fighters[0].formation == (f_before + 1) % SD2Formation.COUNT, "Tab cycles the formation")
	_key(KEY_F2)
	check(fighters[0].stance == SD2Unit.Stance.PASSIVE, "F2 sets passive")
	_key(KEY_SPACE)
	check(cam.sensors, "Space opens the sensors view")
	_key(KEY_SPACE)
	check(not cam.sensors, "Space closes it")
	_key(KEY_P)
	check(Game.is_paused(), "P pauses")
	_key(KEY_P)
	check(not Game.is_paused(), "P resumes")
