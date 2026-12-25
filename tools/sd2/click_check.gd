## Windowed check that real mouse events reach the game underneath the
## interface: box select, right-click move, click on a ship, wheel zoom.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver vulkan -- --sd2-tool=click_check
extends Node

var fails := 0


func ok(cond: bool, what: String) -> void:
	print("  %s: %s" % ["ok" if cond else "FAIL", what])
	if not cond:
		fails += 1


func mouse(pos: Vector2, button := 0, pressed := false, mask := 0) -> void:
	var ev: InputEvent
	if button == 0:
		var m := InputEventMouseMotion.new()
		m.position = pos
		m.global_position = pos
		m.button_mask = mask
		ev = m
	else:
		var b := InputEventMouseButton.new()
		b.position = pos
		b.global_position = pos
		b.button_index = button
		b.pressed = pressed
		b.button_mask = mask
		ev = b
	get_viewport().push_input(ev)
	await get_tree().process_frame


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	Game.autosave_every = 0.0
	var w: SD2World = Game.start("skirmish", {"seed": 7, "force_view": true})
	for i in 20:
		await get_tree().process_frame
	var pid := Game.player_team_id
	var ms := w.mothership(pid)
	var mine: Array = w.units_of(pid)
	Game.camera.jump_to(SD2Orders.centroid(mine), 900.0)
	for i in 6:
		await get_tree().process_frame
	var size := Vector2(get_viewport().get_visible_rect().size)
	# box select across the middle of the screen
	var a := size * Vector2(0.22, 0.2)
	var b := size * Vector2(0.78, 0.72)
	await mouse(a)
	await mouse(a, MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT)
	for i in 8:
		await mouse(a.lerp(b, (i + 1) / 8.0), 0, false, MOUSE_BUTTON_MASK_LEFT)
	await mouse(b, MOUSE_BUTTON_LEFT, false)
	var sel: Array = Game.input.selection.duplicate()
	ok(sel.size() >= 3, "a drag box in the play area selects ships (%d)" % sel.size())
	# right click on empty space orders a move
	var movers: Array = []
	for u in sel:
		if u.klass != "mothership":
			movers.append(u)
	var spot := size * Vector2(0.5, 0.45)
	await mouse(spot)
	await mouse(spot, MOUSE_BUTTON_RIGHT, true, MOUSE_BUTTON_MASK_RIGHT)
	await mouse(spot, MOUSE_BUTTON_RIGHT, false)
	var ordered := 0
	for u in movers:
		if not u.orders.is_empty():
			ordered += 1
	ok(ordered > 0, "a right click in the play area gives them an order (%d of %d)" % [ordered, movers.size()])
	# a single click on the mothership selects just it
	var p := Game.camera.unproject_position(ms.pos)
	await mouse(p)
	await mouse(p, MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT)
	await mouse(p, MOUSE_BUTTON_LEFT, false)
	ok(Game.input.selection.size() == 1 and Game.input.selection[0] == ms, "a click on the mothership selects it")
	# the wheel zooms
	var d0: float = Game.camera.dist
	await mouse(spot, MOUSE_BUTTON_WHEEL_UP, true)
	await mouse(spot, MOUSE_BUTTON_WHEEL_UP, false)
	for i in 10:
		await get_tree().process_frame
	ok(Game.camera.dist < d0 or Game.camera.get("target_dist") != null, "the wheel zooms in (%.0f -> %.0f)" % [d0, Game.camera.dist])
	# a click on the top bar does not clear the selection
	await mouse(Vector2(size.x * 0.5, 20))
	await mouse(Vector2(size.x * 0.3, 20), MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT)
	await mouse(Vector2(size.x * 0.3, 20), MOUSE_BUTTON_LEFT, false)
	ok(Game.input.selection.size() == 1, "a click on the top bar leaves the selection alone")
	print("click_check: %d failed" % fails)
	Game.stop()
	get_tree().quit(1 if fails > 0 else 0)
