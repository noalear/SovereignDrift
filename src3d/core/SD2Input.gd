## SD2Input -- the player's hands: selection, control groups, orders, the
## movement disc and camera control.  The UI calls the public methods here
## (select, begin_mode, order_*) instead of reaching into units.
##
## Mouse:  left click select (Shift adds, double click = all of that type
##         on screen), left drag box select, right click = smart order
##         (enemy attack, friend guard, space move; Shift queues),
##         right drag orbit, middle drag pan, wheel zoom.  Alt+left click
##         focuses a ship, Ctrl+drag attacks everything hostile in the box,
##         Alt+right click sets the rally point of selected builders.
## Keys:   M move disc (Shift = height, click to confirm), A attack-move,
##         G guard, J hyperspace jump, S stop, F focus, Home mothership, Space sensors view,
##         Tab formation, F2/F3/F4 stance, Ctrl+0-9 set group, 0-9 select
##         (twice = focus), Ctrl+A all warships, Backspace jump to the last
##         alert, F5 quick save, F9 quick load, P pause, arrows pan,
##         +/- game speed.
class_name SD2Input
extends Node

const DRAG_PX := 7.0

var world: SD2World
var camera: SD2Camera
var selection: Array = []
var groups: Dictionary = {}          # int -> Array of units
## "", "move", "attack_move", "guard", or a registered order type that
## wants a click (see begin_mode).
var mode := ""
var mode_params: Dictionary = {}
## Box select in progress (screen coords), for the overlay.
var box_active := false
var box_from := Vector2.ZERO
var box_to := Vector2.ZERO
## Movement disc state, for the overlay and the 3D disc.
var disc_center := Vector3.ZERO
var disc_point := Vector3.ZERO
var disc_height := 0.0
## Set by the UI while a menu is open: core ignores the mouse and keys.
var blocked := false
var hover: SD2Unit = null

var _l_down := false
var _l_from := Vector2.ZERO
var _r_down := false
var _r_from := Vector2.ZERO
var _r_drag := false
var _m_down := false
var _last_click_t := 0.0
var _last_click_unit: SD2Unit = null
var _last_group := -1
var _last_group_t := 0.0
var _disc: SD2MoveDisc


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_disc = SD2MoveDisc.new()
	_disc.input = self
	add_child(_disc)
	Bus.unit_destroyed.connect(_on_unit_destroyed)


func _on_unit_destroyed(u, _killer) -> void:
	if selection.has(u):
		selection.erase(u)
		Bus.selection_changed.emit(selection)


# -- public API (UI, tests, story) -------------------------------------------

func player_id() -> int:
	return Game.player_team_id


func select(units: Array, add := false) -> void:
	if not add:
		for u in selection:
			if SD2Unit.ok(u):
				u.selected = false
		selection = []
	for u in units:
		if SD2Unit.ok(u) and not selection.has(u):
			selection.append(u)
			u.selected = true
	Bus.selection_changed.emit(selection)


func deselect(u: SD2Unit) -> void:
	if selection.has(u):
		selection.erase(u)
		u.selected = false
		Bus.selection_changed.emit(selection)


func clear_selection() -> void:
	select([])


## Only the player's own ships take orders.
func commandable() -> Array:
	var out: Array = []
	for u in selection:
		if SD2Unit.ok(u) and u.team_id == player_id():
			out.append(u)
	return out


func select_all_of(def_id: String, on_screen := true) -> void:
	var out: Array = []
	for u in world.units_of(player_id()):
		if u.def_id == def_id and (not on_screen or _on_screen(u)):
			out.append(u)
	select(out)


func select_all_combat() -> void:
	var out: Array = []
	for u in world.units_of(player_id()):
		if not u.weapons.is_empty() and u.klass != "mothership":
			out.append(u)
	select(out)


func assign_group(i: int) -> void:
	var us := commandable()
	for u in world.units_of(player_id()):
		if u.group == i:
			u.group = -1
	for u in us:
		u.group = i
	groups[i] = us.duplicate()
	Bus.group_assigned.emit(i, us)


func group_units(i: int) -> Array:
	var out: Array = []
	for u in groups.get(i, []):
		if SD2Unit.ok(u):
			out.append(u)
	groups[i] = out
	return out


func select_group(i: int) -> void:
	var us := group_units(i)
	if us.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _last_group == i and now - _last_group_t < 0.45:
		camera.focus_units(us)
	_last_group = i
	_last_group_t = now
	select(us)


func focus_selection() -> void:
	if selection.is_empty():
		var ms := world.mothership(player_id())
		if ms != null:
			camera.focus_units([ms])
	else:
		camera.focus_units(selection)


## Arm a click-to-target mode.  "move" shows the movement disc.
func begin_mode(m: String, params: Dictionary = {}) -> void:
	if commandable().is_empty() and m != "":
		return
	mode = m
	mode_params = params
	if m == "move":
		disc_center = SD2Orders.centroid(commandable())
		disc_height = 0.0
		disc_point = disc_center
	Bus.move_mode_changed.emit(m == "move")


func cancel_mode() -> void:
	if mode != "":
		mode = ""
		Bus.move_mode_changed.emit(false)


func order_move(dest: Vector3, queued := false) -> void:
	SD2Orders.move(commandable(), dest, queued)


func order_attack(t: SD2Unit, queued := false) -> void:
	SD2Orders.attack(commandable(), t, queued)


func order_attack_move(dest: Vector3, queued := false) -> void:
	SD2Orders.attack_move(commandable(), dest, queued)


func order_guard(t: SD2Unit, queued := false) -> void:
	SD2Orders.guard(commandable(), t, queued)


func order_stop() -> void:
	SD2Orders.stop(commandable())


func set_formation(kind: int) -> void:
	SD2Orders.set_formation(commandable(), kind)


func cycle_formation() -> void:
	var us := commandable()
	if us.is_empty():
		return
	var k: int = (int(us[0].formation) + 1) % SD2Formation.COUNT
	SD2Orders.set_formation(us, k)
	Bus.notify.emit("Formation: %s" % SD2Formation.NAMES[k], "info", null)


func set_stance(s: int) -> void:
	SD2Orders.set_stance(commandable(), s)
	Bus.notify.emit("Tactics: %s" % SD2Unit.STANCE_NAMES[s], "info", null)


func toggle_sensors() -> void:
	if camera.sensors:
		# leave the sensors view looking at whatever the cursor is on
		var at = camera.plane_point(camera.get_viewport().get_mouse_position(), 0.0)
		camera.set_sensors(false)
		if at != null and (at as Vector3).length() < world.bounds * 1.3:
			var near := world.units_in_sphere(at, 500.0, player_id())
			var p: Vector3 = at
			if not near.is_empty():
				p.y = SD2Orders.centroid(near).y
			camera.focus_on(p)
	else:
		camera.set_sensors(true)


## Where new ships gather after launch.
func set_rally(at: Vector3) -> void:
	var n := 0
	for u in commandable():
		if u.is_builder():
			u.rally = at
			n += 1
	if n > 0:
		Bus.notify.emit("Rally point set", "info", at)


func enemies_in_box(a: Vector2, b: Vector2) -> Array:
	var rect := Rect2(a, b - a).abs()
	var out: Array = []
	for u in world.enemies_of(player_id()):
		if u.seen and not camera.is_position_behind(u.pos) and rect.has_point(camera.unproject_position(u.pos)):
			out.append(u)
	return out


## Attack a list of targets one after another, nearest first.
func order_attack_all(targets: Array, queued := false) -> void:
	var us := commandable()
	if us.is_empty() or targets.is_empty():
		return
	var c := SD2Orders.centroid(us)
	var ts := targets.duplicate()
	ts.sort_custom(func(x, y): return c.distance_squared_to(x.pos) < c.distance_squared_to(y.pos))
	var first := not queued
	for t in ts:
		SD2Orders.attack(us, t, not first)
		first = false


# -- picking -----------------------------------------------------------------

func _screen_radius(world_r: float, at: Vector3) -> float:
	var d := camera.global_position.distance_to(at)
	var h := camera.get_viewport().get_visible_rect().size.y
	return world_r / maxf(d * tan(deg_to_rad(camera.fov) * 0.5), 0.001) * h * 0.5


func _on_screen(u: SD2Unit) -> bool:
	if camera.is_position_behind(u.pos):
		return false
	var p := camera.unproject_position(u.pos)
	return camera.get_viewport().get_visible_rect().has_point(p)


func pick_unit(screen: Vector2, own_only := false) -> SD2Unit:
	var best: SD2Unit = null
	var best_score := INF
	for u in world.units:
		if not u.seen or (own_only and u.team_id != player_id()):
			continue
		if camera.is_position_behind(u.pos):
			continue
		var p := camera.unproject_position(u.pos)
		var r := maxf(_screen_radius(u.radius, u.pos), 13.0)
		var d := p.distance_to(screen)
		if d <= r:
			# prefer the closest to the cursor, small ships over the hull behind them
			var score := d / r + r * 0.002
			if score < best_score:
				best_score = score
				best = u
	return best


func pick_resource(screen: Vector2) -> SD2Resource:
	var best: SD2Resource = null
	var bd := INF
	for r in world.resources:
		if camera.is_position_behind(r.position):
			continue
		var p := camera.unproject_position(r.position)
		var rr := maxf(_screen_radius(r.radius, r.position), 11.0)
		var d := p.distance_to(screen)
		if d <= rr and d < bd:
			bd = d
			best = r
	return best


func units_in_box(a: Vector2, b: Vector2) -> Array:
	var rect := Rect2(a, b - a).abs()
	var out: Array = []
	var combat := false
	for u in world.units_of(player_id()):
		if camera.is_position_behind(u.pos):
			continue
		if rect.has_point(camera.unproject_position(u.pos)):
			out.append(u)
			if u.klass != "mothership":
				combat = true
	# a box that catches ships leaves the mothership out
	if combat:
		out = out.filter(func(u): return u.klass != "mothership")
	return out


# -- input -------------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if blocked or world == null or world.ended and not (ev is InputEventMouse):
		return
	if ev is InputEventMouseButton:
		_mouse_button(ev)
	elif ev is InputEventMouseMotion:
		_mouse_motion(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


func _mouse_button(ev: InputEventMouseButton) -> void:
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			camera.zoom(1.0)
		MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom(-1.0)
		MOUSE_BUTTON_MIDDLE:
			_m_down = ev.pressed
		MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_l_down = true
				_l_from = ev.position
				box_from = ev.position
				box_to = ev.position
			elif _l_down:
				_l_down = false
				if box_active:
					box_active = false
					if ev.ctrl_pressed and not commandable().is_empty():
						order_attack_all(enemies_in_box(box_from, box_to), ev.shift_pressed)
					else:
						select(units_in_box(box_from, box_to), ev.shift_pressed)
				elif ev.alt_pressed:
					var fu := pick_unit(ev.position)
					if fu != null:
						camera.focus_units([fu])
				else:
					_left_click(ev.position, ev.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			if ev.pressed:
				_r_down = true
				_r_from = ev.position
				_r_drag = false
			elif _r_down:
				_r_down = false
				if not _r_drag:
					if ev.alt_pressed:
						var rp = _ground(ev.position)
						if rp != null:
							set_rally(rp)
					else:
						_right_click(ev.position, ev.shift_pressed)


func _mouse_motion(ev: InputEventMouseMotion) -> void:
	if _r_down:
		if not _r_drag and ev.position.distance_to(_r_from) > DRAG_PX:
			_r_drag = true
		if _r_drag:
			camera.rotate_by(ev.relative.x, ev.relative.y)
	if _m_down:
		if ev.shift_pressed:
			camera.raise(ev.relative.y * 2.0)
		else:
			camera.pan(-ev.relative.x * 2.0, ev.relative.y * 2.0)
	if _l_down and mode == "":
		if not box_active and ev.position.distance_to(_l_from) > DRAG_PX:
			box_active = true
		box_to = ev.position
	if mode == "move":
		_update_disc(ev.position, ev.shift_pressed, ev.relative)
	else:
		hover = pick_unit(ev.position)


func _update_disc(screen: Vector2, shift: bool, rel: Vector2) -> void:
	if shift:
		disc_height -= rel.y * camera.dist * 0.0022
	else:
		var p = camera.plane_point(screen, disc_center.y)
		if p != null:
			var flat: Vector3 = p
			var lim := world.bounds * 1.2
			if flat.length() > lim:
				flat = flat.normalized() * lim
			disc_point = flat


func disc_target() -> Vector3:
	return disc_point + Vector3.UP * disc_height


func _left_click(at: Vector2, shift: bool) -> void:
	if mode != "":
		_mode_click(at, shift)
		return
	var u := pick_unit(at)
	var now := Time.get_ticks_msec() / 1000.0
	if u == null:
		if not shift:
			clear_selection()
		return
	if u == _last_click_unit and now - _last_click_t < 0.35 and u.team_id == player_id():
		select_all_of(u.def_id, true)
	elif shift and u.team_id == player_id():
		if selection.has(u):
			deselect(u)
		else:
			# never mix an enemy into a command selection
			var keep := commandable()
			keep.append(u)
			select(keep)
	else:
		select([u])
	_last_click_unit = u
	_last_click_t = now


func _mode_click(at: Vector2, shift: bool) -> void:
	var us := commandable()
	match mode:
		"move":
			SD2Orders.move(us, disc_target(), shift)
		"attack_move":
			var t := pick_unit(at)
			if t != null and world.hostile(t.team_id, player_id()):
				SD2Orders.attack(us, t, shift)
			else:
				var p = _ground(at)
				if p != null:
					SD2Orders.attack_move(us, p, shift)
		"guard":
			var g := pick_unit(at)
			if g != null and not world.hostile(g.team_id, player_id()):
				SD2Orders.guard(us, g, shift)
		"hyperspace":
			var hp = _ground(at)
			if hp != null:
				SD2Hyperspace.jump(us, hp, shift)
		_:
			var params := mode_params.duplicate()
			var tu := pick_unit(at)
			var tr := pick_resource(at)
			if tu != null:
				params["target"] = tu
			if tr != null:
				params["resource"] = tr
			var gp = _ground(at)
			if gp != null:
				params["pos"] = gp
			SD2Orders.custom(us, mode, params, shift)
	if not shift:
		cancel_mode()


## The point under the cursor on the selection's own level.
func _ground(at: Vector2) -> Variant:
	var us := commandable()
	var y := SD2Orders.centroid(us).y if not us.is_empty() else camera.focus.y
	var p = camera.plane_point(at, y)
	if p == null:
		return null
	var v: Vector3 = p
	var lim := world.bounds * 1.2
	if v.length() > lim:
		v = v.normalized() * lim
	return v


func _right_click(at: Vector2, shift: bool) -> void:
	if mode != "":
		cancel_mode()
		return
	var us := commandable()
	if us.is_empty():
		return
	var tu := pick_unit(at)
	var tr := pick_resource(at) if tu == null else null
	var gp = _ground(at)
	# modules get first refusal (harvest a rock, dock, repair, salvage...)
	var hit := {"unit": tu, "resource": tr, "pos": gp, "queued": shift}
	for type in SD2Orders.handlers:
		var h: Dictionary = SD2Orders.handlers[type]
		if h.has("context") and bool((h["context"] as Callable).call(us, hit)):
			return
	if tu != null:
		if world.hostile(tu.team_id, player_id()):
			SD2Orders.attack(us, tu, shift)
		elif not us.has(tu) or us.size() > 1:
			SD2Orders.guard(us, tu, shift)
		return
	if gp != null:
		SD2Orders.move(us, gp, shift)


func _key(ev: InputEventKey) -> void:
	var k := ev.physical_keycode
	if k >= KEY_0 and k <= KEY_9:
		var i := k - KEY_0
		if ev.ctrl_pressed:
			assign_group(i)
		else:
			select_group(i)
		get_viewport().set_input_as_handled()
		return
	match k:
		KEY_M:
			begin_mode("" if mode == "move" else "move")
		KEY_A:
			if ev.ctrl_pressed:
				select_all_combat()
			else:
				begin_mode("attack_move")
		KEY_G:
			begin_mode("guard")
		KEY_J:
			begin_mode("hyperspace")
		KEY_S:
			order_stop()
		KEY_F:
			focus_selection()
		KEY_HOME:
			var ms := world.mothership(player_id())
			if ms != null:
				select([ms])
				camera.focus_units([ms])
		KEY_SPACE:
			toggle_sensors()
		KEY_TAB:
			cycle_formation()
		KEY_F2:
			set_stance(SD2Unit.Stance.PASSIVE)
		KEY_F3:
			set_stance(SD2Unit.Stance.NEUTRAL)
		KEY_F4:
			set_stance(SD2Unit.Stance.AGGRESSIVE)
		KEY_F5:
			Game.save_game("quick")
		KEY_F9:
			if Game.has_save("quick"):
				Game.call_deferred("load_game", "quick")
		KEY_BACKSPACE:
			if Game.last_event_pos != Vector3.INF:
				if camera.sensors:
					camera.set_sensors(false)
				camera.focus_on(Game.last_event_pos, 500.0)
		KEY_P, KEY_PAUSE:
			Game.set_paused(not Game.is_paused())
		KEY_EQUAL, KEY_KP_ADD:
			Game.set_speed(Game.speed * 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			Game.set_speed(Game.speed * 0.5)
		KEY_ESCAPE:
			if mode != "":
				cancel_mode()
			else:
				return
		_:
			return
	get_viewport().set_input_as_handled()


# -- save --------------------------------------------------------------------

func groups_to_dict() -> Dictionary:
	var out := {}
	for i in groups:
		var ids: Array = []
		for u in group_units(i):
			ids.append(u.uid)
		out[str(i)] = ids
	return out


func groups_from_dict(d: Dictionary) -> void:
	groups.clear()
	for k in d:
		var us: Array = []
		for id in d[k]:
			var u := world.unit(int(id))
			if u != null:
				us.append(u)
		groups[int(k)] = us
