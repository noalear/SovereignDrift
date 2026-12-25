## SD2GameUI -- the whole in-game interface: the HUD, the screens that
## open over it (build, research, fleet, pause, settings), tooltips and
## the tutorial.  It reads the game only through an SD2UIBridge.
##
##     var ui := SD2GameUI.new(bridge)
##     world.add_child(ui)
##
## Keys: every HUD key is an SD2Keys action, so the player can rebind it.
## The HUD takes its keys in _unhandled_input, after any open screen and
## before the 3D view.
class_name SD2GameUI
extends CanvasLayer

signal screen_opened(which: String)
signal screen_closed(which: String)

const DESIGN := Vector2(1920, 1080)

var bridge: SD2UIBridge
var root: Control                 # scaled by the Interface size setting
var hud: Control
var screens: Control
var top: SD2TopBar
var minimap: SD2Minimap
var selection: SD2SelectionPanel
var commands: SD2CommandBar
var groups: SD2ControlGroups
var production: SD2ProductionStrip
var alerts: SD2Alerts
var objectives: SD2Objectives
var subtitles: SD2Subtitles
var tooltip: SD2Tooltip
var pad_cursor: SD2PadCursor
var hints: SD2Hints
var hover_card: SD2HoverCard
var edge_pings: SD2EdgePings
var _bars_held := false
var tutorial: Node = null         # SD2Tutorial, when one is running
var screen: SD2Screen = null      # the open screen, if any
var screen_id := ""
var hud_hidden := false
var _banner: Label
var _order_hint: PanelContainer
var _order_label: Label
var _scale := 1.0
var _was_paused_by_screen := false
var _sensors_frame: Control
var _hud_alpha := 1.0

## which -> Callable(bridge) -> SD2Screen.  Other threads may add screens.
static var screen_factories := {}


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "SD2GameUI"
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	SD2Keys.setup()
	SD2Settings.ensure()
	if bridge.get_parent() == null:
		add_child(bridge)
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = SD2UI.theme()
	add_child(root)
	hud = Control.new()
	hud.name = "HUD"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	_build_hud()
	hud.move_child(edge_pings, -1)          # danger is drawn over the panels, not under them
	screens = Control.new()
	screens.name = "Screens"
	screens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(screens)
	hover_card = SD2HoverCard.new(bridge)
	root.add_child(hover_card)
	hints = SD2Hints.new(bridge, self)
	root.add_child(hints)
	tooltip = SD2Tooltip.new(bridge)
	tooltip.anchor_above = commands
	tooltip.anchor_scope = commands
	root.add_child(tooltip)
	get_viewport().size_changed.connect(_fit)
	SD2Settings.hub().changed.connect(_on_setting)
	bridge.alert.connect(_on_alert)
	_fit()
	if bool(bridge._ask("ui_show_intro", false)):
		root.add_child(Intro.new(str(bridge._ask("ui_intro_title", ""))))


## A dark sheet over everything with one word on it, while the next world is
## being built ("LOADING", "RESTARTING").  It goes away with this world.
func show_busy(word: String) -> void:
	hide_busy()
	var veil := ColorRect.new()
	veil.name = "Busy"
	veil.color = Color(0.008, 0.016, 0.035)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	var text := SD2UI.heading(word, SD2UI.SIZE_TITLE, SD2UI.DIM)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	veil.add_child(text)


func hide_busy() -> void:
	var veil := get_node_or_null("Busy")
	if veil != null:
		remove_child(veil)
		veil.queue_free()


## The first seconds of a mission: up from black, with its name.
class Intro extends Control:
	var title := ""
	var _t := 0.0

	func _init(mission: String) -> void:
		title = mission
		name = "Intro"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(delta: float) -> void:
		_t += minf(delta, 0.05)
		queue_redraw()
		if _t > 4.4:
			queue_free()

	func _draw() -> void:
		var black := clampf(1.0 - _t / 0.8, 0.0, 1.0)
		if black > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, black))
		if title.is_empty():
			return
		var a := clampf((_t - 0.3) / 0.6, 0.0, 1.0) * clampf((4.2 - _t) / 0.9, 0.0, 1.0)
		var f := SD2UI.font("head")
		var text := title.to_upper()
		var fs := 44
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((size.x - w) * 0.5, size.y * 0.3)
		draw_string(f, at + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, a * 0.7))
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SD2UI.INK, a))
		var lw := (w + 80.0) * clampf((_t - 0.3) / 0.9, 0.0, 1.0)
		draw_rect(Rect2((size.x - lw) * 0.5, at.y + 16.0, lw, 2.0), Color(SD2UI.AMBER, a))


## Weapon reach of the selected warships, drawn under every panel.
class Rings extends Control:
	var ui: SD2GameUI
	var _shown := false

	func _init(game_ui: SD2GameUI) -> void:
		ui = game_ui
		name = "RangeRings"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		var on := bool(SD2Settings.get_value("show_ranges")) and not ui.is_modal()
		if on or _shown:
			queue_redraw()
		_shown = on

	func _draw() -> void:
		if not _shown:
			return
		for ring in ui.bridge.range_rings():
			var pts := PackedVector2Array()
			for p: Vector2 in ring["points"]:
				pts.append(p / ui._scale)
			draw_polyline(pts, Color(ring["color"], 0.38), 1.2, true)


func _build_hud() -> void:
	hud.add_child(Rings.new(self))
	edge_pings = SD2EdgePings.new(bridge)
	hud.add_child(edge_pings)
	top = SD2TopBar.new(bridge)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.screen_pressed.connect(_on_top_button)
	hud.add_child(top)

	objectives = SD2Objectives.new(bridge)
	objectives.set_anchors_preset(Control.PRESET_TOP_LEFT)
	objectives.position = Vector2(12, 62)
	hud.add_child(objectives)

	production = SD2ProductionStrip.new(bridge)
	production.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	production.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	production.offset_right = -12
	production.offset_left = -242
	production.offset_top = 62
	production.open_build.connect(func(pid): open_screen("build", {"producer": pid}))
	production.open_research.connect(func(): open_screen("research"))
	hud.add_child(production)

	minimap = SD2Minimap.new(bridge, 250.0)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	minimap.offset_left = 12
	minimap.offset_bottom = -12
	minimap.offset_top = -12 - minimap.custom_minimum_size.y
	minimap.offset_right = 12 + minimap.custom_minimum_size.x
	minimap.sensors_pressed.connect(func(): bridge.send("sensors", {}))
	hud.add_child(minimap)

	alerts = SD2Alerts.new(bridge)
	alerts.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	alerts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	alerts.offset_left = 12
	alerts.offset_right = 340
	alerts.offset_bottom = -12 - minimap.custom_minimum_size.y - 10
	alerts.offset_top = alerts.offset_bottom - 320
	hud.add_child(alerts)

	commands = SD2CommandBar.new(bridge)
	commands.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	commands.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	commands.grow_vertical = Control.GROW_DIRECTION_BEGIN
	commands.offset_right = -12
	commands.offset_bottom = -12
	hud.add_child(commands)

	var mid := SD2UI.vbox(0)
	mid.name = "Middle"
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	mid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mid.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mid.offset_bottom = -12
	mid.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(mid)
	subtitles = SD2Subtitles.new(bridge)
	subtitles.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(subtitles)
	mid.add_child(SD2UI.spacer(false, Vector2(0, 10)))
	_order_hint = SD2UI.panel()
	var osb := SD2UI.box(Color(0.1, 0.07, 0.0, 0.85), Color(SD2UI.AMBER, 0.7), 1, 5, 7.0)
	osb.content_margin_left = 16.0
	osb.content_margin_right = 16.0
	_order_hint.add_theme_stylebox_override("panel", osb)
	_order_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_order_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order_label = SD2UI.label("", SD2UI.SIZE_BODY, SD2UI.AMBER, "caps")
	_order_hint.add_child(_order_label)
	_order_hint.visible = false
	mid.add_child(_order_hint)
	mid.add_child(SD2UI.spacer(false, Vector2(0, 8)))
	groups = SD2ControlGroups.new(bridge)
	groups.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var gm := MarginContainer.new()
	gm.add_theme_constant_override("margin_left", 12)
	gm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gm.add_child(groups)
	mid.add_child(gm)
	selection = SD2SelectionPanel.new(bridge)
	mid.add_child(selection)

	_banner = SD2UI.heading("PAUSED", SD2UI.SIZE_TITLE, SD2UI.AMBER)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 120
	_banner.visible = false
	hud.add_child(_banner)

	_sensors_frame = SensorsFrame.new()
	_sensors_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sensors_frame.visible = false
	hud.add_child(_sensors_frame)
	pad_cursor = SD2PadCursor.new()
	hud.add_child(pad_cursor)
	hud.move_child(pad_cursor, 0)
	bridge.command.connect(_on_command_sent)
	hud.move_child(_sensors_frame, 0)


## The frame drawn round the view while the sensors manager is up.
class SensorsFrame extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(SD2UI.CYAN, 0.5)
		var s := size
		var m := 28.0
		var top_y := 64.0
		for corner in [[Vector2(m, top_y), 1, 1], [Vector2(s.x - m, top_y), -1, 1], [Vector2(m, s.y - m), 1, -1], [Vector2(s.x - m, s.y - m), -1, -1]]:
			var p: Vector2 = corner[0]
			draw_line(p, p + Vector2(60.0 * corner[1], 0), c, 2.0)
			draw_line(p, p + Vector2(0, 60.0 * corner[2]), c, 2.0)
		var f := SD2UI.font("head")
		draw_string(f, Vector2(m + 14.0, top_y + 30.0), "SENSORS MANAGER", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(SD2UI.CYAN, 0.9))
		var hint := "Orders work here: select, right click to send. %s returns." % SD2Keys.hint("sd2_sensors")
		draw_string(SD2UI.font("label"), Vector2(m + 14.0, top_y + 52.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SD2UI.DIM)


## The interface is laid out for 1920x1080; the project's stretch mode
## scales that to the window, and the Interface size setting scales it
## again on top.
func _fit() -> void:
	if root == null:
		return
	_scale = float(SD2Settings.get_value("ui_scale"))
	var vp := get_viewport().get_visible_rect().size
	root.scale = Vector2(_scale, _scale)
	root.position = Vector2.ZERO
	root.size = vp / _scale


func _on_setting(id: String) -> void:
	if id == "ui_scale":
		_fit()
	elif id == "key_hints":
		SD2Keys.revision += 1


func _on_alert(data: Dictionary) -> void:
	if SD2KeyCap.pad_mode and str(data.get("severity", "")) == "danger" and bool(SD2Settings.get_value("pad_vibration")):
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, 0.35, 0.6, 0.25)
	if str(data.get("kind", "")) == "no_funds":
		var short := []
		for r in bridge.resources():
			short.append(r.get("id", ""))
		top.flash_short(data.get("short", short))


func _on_top_button(which: String) -> void:
	match which:
		"menu": open_screen("pause")
		"sensors": bridge.send("sensors", {})
		_: toggle_screen(which)


# ---------------------------------------------------------------------------
# Screens

func is_modal() -> bool:
	return screen != null and is_instance_valid(screen) and not screen.is_closing()


func toggle_screen(which: String, args: Dictionary = {}) -> void:
	if is_modal() and screen_id == which:
		screen.close()
	else:
		open_screen(which, args)


func open_screen(which: String, args: Dictionary = {}) -> SD2Screen:
	if is_modal() and screen_id == which:
		return screen
	if screen != null and is_instance_valid(screen):
		_drop_screen()      # also one that is still fading out
	var s: SD2Screen = make_screen(which, args)
	if s == null:
		return null
	screen = s
	screen_id = which
	screens.add_child(s)
	s.closed.connect(_on_screen_closed.bind(s, which))
	top.set_screen_lit(which, true)
	bridge.send("ui_modal", {"on": true, "screen": which})
	if s.pauses_game and not bool(bridge.clock().get("paused", false)):
		_was_paused_by_screen = true
		bridge.send("pause", {"on": true})
	SD2UI.sound("ui_open", 0.6)
	screen_opened.emit(which)
	bridge.emit_event("screen:" + which, {})
	return s


func make_screen(which: String, args: Dictionary = {}) -> SD2Screen:
	if screen_factories.has(which):
		return screen_factories[which].call(bridge, args)
	match which:
		"build": return SD2BuildScreen.new(bridge, args)
		"research": return SD2ResearchScreen.new(bridge, args)
		"fleet": return SD2FleetScreen.new(bridge, args)
		"pause": return SD2PauseMenu.new(bridge, self)
		"settings": return SD2SettingsScreen.new(bridge, args)
		"help": return SD2HelpScreen.new(bridge, args)
		"end": return SD2EndScreen.new(bridge, args)
	push_warning("SD2GameUI: no screen '%s'" % which)
	return null


func _drop_screen() -> void:
	if screen != null and is_instance_valid(screen):
		var s := screen
		var id := screen_id
		s.closed.disconnect(_on_screen_closed)
		s.queue_free()
		_screen_gone(id)


func _on_screen_closed(s: SD2Screen, which: String) -> void:
	if s != screen:
		return          # an older screen finishing its fade under a newer one
	_screen_gone(which)


func _screen_gone(which: String) -> void:
	screen = null
	screen_id = ""
	top.set_screen_lit(which, false)
	if _was_paused_by_screen:
		_was_paused_by_screen = false
		bridge.send("pause", {"on": false})
	bridge.send("ui_modal", {"on": false, "screen": which})
	screen_closed.emit(which)
	bridge.emit_event("screen_closed:" + which, {})


func close_screen() -> void:
	if is_modal():
		screen.close()


# ---------------------------------------------------------------------------
# Frame by frame

func _process(delta: float) -> void:
	var clk := bridge.clock()
	var paused := bool(clk.get("paused", false))
	_banner.visible = paused and not is_modal()
	if _banner.visible:
		_banner.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() / 300.0)
	var pending := commands.pending_order() if commands.visible else ""
	_order_hint.visible = not pending.is_empty() and not is_modal()
	if _order_hint.visible:
		var c := commands._find(pending)
		_order_label.text = "%s   -   CLICK A TARGET   -   RIGHT CLICK OR %s CANCELS" % [str(c.get("name", pending)).to_upper(), SD2Keys.hint("sd2_menu").to_upper()]
	_camera_keys(delta)
	# what the pointer rests on in the world
	var over_world := not is_modal() and not hud_hidden and not mouse_over_ui() and not SD2KeyCap.pad_mode
	hover_card.track(bridge.hover() if over_world else null, root.get_local_mouse_position(), root.size, delta)
	# health bars on every ship while the key is held
	var held := not is_modal() and InputMap.has_action("sd2_show_bars") and Input.is_action_pressed("sd2_show_bars")
	if held != _bars_held:
		_bars_held = held
		if bridge.provider != null and bridge.provider.has_method("ui_hold_bars"):
			bridge.provider.call("ui_hold_bars", held)
	var want := 0.0 if hud_hidden else 1.0
	if not is_equal_approx(_hud_alpha, want):
		_hud_alpha = move_toward(_hud_alpha, want, delta * 6.0)
		hud.modulate.a = _hud_alpha
		hud.visible = _hud_alpha > 0.01


## Held camera actions (keys the player bound, and the gamepad's sticks),
## and the gamepad reticle.
func _camera_keys(delta: float) -> void:
	var free := not is_modal() and get_viewport().gui_get_focus_owner() == null
	if pad_cursor != null:
		pad_cursor.active = SD2KeyCap.pad_mode and free and not hud_hidden
	var p: Object = bridge.provider
	if not free or p == null:
		return
	var pan := Vector2(Input.get_action_strength("sd2_cam_right") - Input.get_action_strength("sd2_cam_left"),
		Input.get_action_strength("sd2_cam_forward") - Input.get_action_strength("sd2_cam_back"))
	var rot := Input.get_action_strength("sd2_cam_rotate_right") - Input.get_action_strength("sd2_cam_rotate_left")
	var zoom := Input.get_action_strength("sd2_cam_zoom_in") - Input.get_action_strength("sd2_cam_zoom_out")
	if SD2KeyCap.pad_mode:
		var k := float(SD2Settings.get_value("pad_cursor_speed"))
		pan *= k
		rot *= k
		zoom *= k
	if (pan != Vector2.ZERO or rot != 0.0 or zoom != 0.0) and p.has_method("ui_camera_move"):
		p.call("ui_camera_move", pan, rot, zoom, delta)
	if pad_cursor != null and pad_cursor.active and p.has_method("ui_pointer"):
		# keep the hover and the movement disc under the reticle as the view moves
		p.call("ui_pointer", "move", pad_cursor.point(), false)


func set_sensors(on: bool) -> void:
	_sensors_frame.visible = on
	_sensors_frame.queue_redraw()
	# the frame's title sits where the objectives do: move them under it
	if objectives != null:
		objectives.position.y = 126.0 if on else 62.0
	top.set_screen_lit("sensors", on)


## True when the mouse is over a panel, so the 3D view should not treat a
## click as its own.
func mouse_over_ui() -> bool:
	var c := get_viewport().gui_get_hovered_control()
	return c != null and (root.is_ancestor_of(c))


# ---------------------------------------------------------------------------
# Keys

func _input(ev: InputEvent) -> void:
	# which glyphs to show: follow the last device the player touched
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.5):
		if not SD2KeyCap.pad_mode:
			SD2KeyCap.pad_mode = true
			SD2Keys.revision += 1
	elif ev is InputEventKey or ev is InputEventMouseButton:
		if SD2KeyCap.pad_mode:
			SD2KeyCap.pad_mode = false
			SD2Keys.revision += 1
	# an arrow at the screen edge takes the click that lands on it
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not is_modal() and not hud_hidden \
			and edge_pings != null and edge_pings.click(ev.position / _scale):
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if is_modal():
		return          # the open screen has the keyboard
	if not (ev is InputEventKey or ev is InputEventJoypadButton):
		return
	if not ev.is_pressed() or ev.is_echo():
		return
	if ev is InputEventJoypadButton and _pad_button(ev):
		get_viewport().set_input_as_handled()
		return
	if tutorial != null and is_instance_valid(tutorial) and tutorial.has_method("handle_key") and tutorial.handle_key(ev):
		get_viewport().set_input_as_handled()
		return
	if _hud_key(ev):
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and bridge.provider != null and bridge.provider.has_method("ui_swallow_key") and bridge.provider.ui_swallow_key(ev):
		# a key the 3D view has hard-wired, which the player has bound to
		# something else (or to nothing): do not let it through
		get_viewport().set_input_as_handled()


## The gamepad's own buttons: select and order at the reticle, step into
## the command bar, back out.
func _pad_button(ev: InputEventJoypadButton) -> bool:
	var p: Object = bridge.provider
	if p == null or pad_cursor == null:
		return false
	if SD2Keys.pressed(ev, "sd2_pad_select") and p.has_method("ui_pointer"):
		p.call("ui_pointer", "left", pad_cursor.point(), false)
		pad_cursor.pulse()
		return true
	if SD2Keys.pressed(ev, "sd2_pad_order") and p.has_method("ui_pointer"):
		p.call("ui_pointer", "right", pad_cursor.point(), false)
		pad_cursor.pulse()
		SD2UI.sound("ui_click", 0.5)
		return true
	if ev.button_index == JOY_BUTTON_B and ev.pressed:
		if _leave_commands():
			return true
		bridge.send("order_cancel")
		return true
	return false


## Give the keyboard or gamepad focus back to the view.
func _leave_commands() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and hud.is_ancestor_of(f):
		f.release_focus()
		return true
	return false


func _on_command_sent(id: String, _args: Dictionary) -> void:
	# an order chosen from the command bar by focus: hand control back
	if id in ["order", "stance", "formation", "ability"]:
		var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if f != null and commands.is_ancestor_of(f):
			f.release_focus()


func _hud_key(ev: InputEvent) -> bool:
	if SD2Keys.pressed(ev, "sd2_command_wheel"):
		var first := SD2Screen.find_focusable(commands) if commands.visible else null
		if first != null:
			first.grab_focus()
			SD2UI.sound("ui_open", 0.5)
		return true
	# control groups: the number row
	if ev is InputEventKey and ev.physical_keycode >= KEY_0 and ev.physical_keycode <= KEY_9 and not ev.alt_pressed:
		var n: int = ev.physical_keycode - KEY_0
		if ev.ctrl_pressed:
			bridge.send("group_set", {"n": n})
			SD2UI.sound("ui_click", 0.6)
		elif ev.shift_pressed:
			groups.press(n, true)
		else:
			groups.press(n, false)
		return true
	if SD2Keys.pressed(ev, "sd2_menu"):
		if not commands.pending_order().is_empty():
			bridge.send("order_cancel")
		elif commands.close_sub():
			pass
		elif _sensors_frame.visible:
			bridge.send("sensors", {"on": false})
		else:
			open_screen("pause")
		return true
	if SD2Keys.pressed(ev, "sd2_hide_hud"):
		hud_hidden = not hud_hidden
		return true
	for pair in [["sd2_build", "build"], ["sd2_research", "research"], ["sd2_fleet", "fleet"], ["sd2_help", "help"]]:
		if SD2Keys.pressed(ev, pair[0]):
			toggle_screen(pair[1])
			return true
	if commands.try_hotkey(ev):
		return true
	if SD2Keys.pressed(ev, "sd2_sensors"):
		bridge.send("sensors", {})
	elif SD2Keys.pressed(ev, "sd2_objectives"):
		objectives.toggle()
	elif SD2Keys.pressed(ev, "sd2_pause"):
		bridge.send("pause", {"on": not bool(bridge.clock().get("paused", false))})
	elif SD2Keys.pressed(ev, "sd2_speed_up"):
		top._nudge_speed(1)
	elif SD2Keys.pressed(ev, "sd2_speed_down"):
		top._nudge_speed(-1)
	elif SD2Keys.pressed(ev, "sd2_quick_save"):
		bridge.send("save", {"slot": "quick"})
	elif SD2Keys.pressed(ev, "sd2_quick_load"):
		bridge.send("load", {"slot": "quick"})
	elif SD2Keys.pressed(ev, "sd2_last_alert"):
		alerts.jump_to_last()
	elif SD2Keys.pressed(ev, "sd2_select_army"):
		bridge.send("select_army")
	elif SD2Keys.pressed(ev, "sd2_select_idle"):
		bridge.send("select_idle", {"kind": "harvester"})
	elif SD2Keys.pressed(ev, "sd2_cam_focus"):
		bridge.send("focus_selection")
	elif SD2Keys.pressed(ev, "sd2_cam_home"):
		bridge.send("camera_home")
	elif SD2Keys.pressed(ev, "sd2_fullscreen"):
		SD2Settings.set_value("fullscreen", not bool(SD2Settings.get_value("fullscreen")))
	else:
		return false
	return true


## A named piece of the HUD, for the tutorial's pointer:
## "top", "resources", "res:<id>", "supply", "build", "research", "fleet",
## "sensors", "minimap", "selection", "commands", "cmd:<id>", "groups",
## "objectives", "production".
func find_target(id: String) -> Control:
	if id.begins_with("res:"):
		return top.resource_chip(id.trim_prefix("res:"))
	if id.begins_with("cmd:"):
		return commands.button(id.trim_prefix("cmd:"))
	match id:
		"top": return top
		"resources": return top._res_box
		"supply": return top.supply_chip()
		"build", "research", "fleet", "sensors", "menu": return top.button(id)
		"minimap": return minimap
		"selection": return selection
		"commands": return commands
		"groups": return groups
		"objectives": return objectives
		"production": return production
		"alerts": return alerts
		"screen": return screen._win if is_modal() else null
	if is_modal() and screen.has_method("find_target"):
		return screen.find_target(id)
	return null
