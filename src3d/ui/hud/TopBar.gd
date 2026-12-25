## SD2TopBar -- the strip along the top of the HUD: resources with their
## income, fleet supply, the mission clock and game speed, and the buttons
## that open the build, research, fleet and sensors screens.
class_name SD2TopBar
extends PanelContainer

signal screen_pressed(which: String)     # "build", "research", "fleet", "sensors", "menu"

const REFRESH := 0.15

var bridge: SD2UIBridge
var _chips := {}          # resource id -> {amount: Label, rate: Label, icon: SD2IconRect, shown: float, flash: float}
var _res_box: HBoxContainer
var _supply_label: Label
var _supply_bar: SD2Bar
var _supply_chip: Control
var _idle_chip: Button
var _idle_label: Label
var _clock: Label
var _speed: Label
var _pause_btn: SD2IconButton
var _mission: Label
var _buttons := {}
var _t := 0.0
var _fps: Label


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "TopBar"
	var sb := SD2UI.box(Color(0.012, 0.03, 0.065, 0.9), Color(SD2UI.EDGE, 0.3), 0, 0, 6.0)
	sb.border_width_bottom = 1
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.shadow_color = SD2UI.SHADOW
	sb.shadow_size = 8
	add_theme_stylebox_override("panel", sb)
	var row := SD2UI.hbox(14)
	add_child(row)

	var menu := _tool_button("menu", "Menu", "sd2_menu", "Pause the game and open the menu: save, load, settings, quit.")
	menu.pressed.connect(func(): screen_pressed.emit("menu"))
	row.add_child(menu)
	_buttons["menu"] = menu
	row.add_child(VSeparator.new())

	_res_box = SD2UI.hbox(22)
	row.add_child(_res_box)
	row.add_child(VSeparator.new())
	_supply_chip = _make_supply()
	row.add_child(_supply_chip)
	_idle_chip = _make_idle()
	row.add_child(_idle_chip)

	row.add_child(SD2UI.spacer())

	# the clock and speed, in the middle
	var mid := SD2UI.hbox(8)
	_mission = SD2UI.caption("", SD2UI.MUTE, SD2UI.SIZE_SMALL)
	mid.add_child(_mission)
	var slow := _mini_button("slow", "Slower", "sd2_speed_down", func(): _nudge_speed(-1))
	mid.add_child(slow)
	_pause_btn = _mini_button("pause", "Pause", "sd2_pause", func(): bridge.send("pause", {"on": not bool(bridge.clock().get("paused", false))}))
	mid.add_child(_pause_btn)
	var fast := _mini_button("fast", "Faster", "sd2_speed_up", func(): _nudge_speed(1))
	mid.add_child(fast)
	_clock = SD2UI.number("0:00", SD2UI.SIZE_HEAD - 2, SD2UI.INK)
	_clock.custom_minimum_size.x = 76
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_clock)
	_speed = SD2UI.number("1x", SD2UI.SIZE_SMALL, SD2UI.MUTE)
	_speed.custom_minimum_size.x = 34
	mid.add_child(_speed)
	row.add_child(mid)

	row.add_child(SD2UI.spacer())

	_fps = SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.MUTE)
	row.add_child(_fps)
	for def in [["build", "build", "Build", "sd2_build", "Lay down ships at the Mothership and carriers, and manage their queues."],
			["research", "science", "Research", "sd2_research", "The technology tree: new hulls, weapons and upgrades."],
			["fleet", "fleet", "Fleet", "sd2_fleet", "Every ship you own: groups, stances, formations, repairs."],
			["sensors", "sensors", "Sensors", "sd2_sensors", "The sensors manager: the whole battlefield at a glance. Give orders across the map."]]:
		var btn := _screen_button(def[1], def[2], def[3], def[4])
		var which: String = def[0]
		btn.pressed.connect(func(): screen_pressed.emit(which))
		row.add_child(btn)
		_buttons[which] = btn


func button(which: String) -> Control:
	return _buttons.get(which)


func resource_chip(id: String) -> Control:
	return _chips.get(id, {}).get("root")


func supply_chip() -> Control:
	return _supply_chip


func _tool_button(icon: String, title: String, action: String, body: String) -> Button:
	var b := SD2UI.button("", Callable(), "FlatButton")
	b.custom_minimum_size = Vector2(40, 36)
	var ic := SD2IconRect.new(icon, 22, SD2UI.DIM)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	ic.position = Vector2(9, 7)
	ic.size = Vector2(22, 22)
	SD2Tooltip.attach(b, {"title": title, "key": action, "body": body})
	return b


func _mini_button(icon: String, title: String, action: String, on_press: Callable) -> SD2IconButton:
	var b := SD2IconButton.new(icon, 30)
	b.pressed.connect(on_press)
	b.focus_mode = Control.FOCUS_NONE
	SD2Tooltip.attach(b, {"title": title, "key": action})
	return b


func _screen_button(icon: String, title: String, action: String, body: String) -> Button:
	var b := SD2UI.button("", Callable(), "FlatButton")
	b.focus_mode = Control.FOCUS_NONE
	var row := SD2UI.hbox(7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(SD2IconRect.new(icon, 20, SD2UI.CYAN))
	row.add_child(SD2UI.label(title.to_upper(), SD2UI.SIZE_SMALL + 1, SD2UI.INK, "caps"))
	row.add_child(SD2KeyCap.new(action, 13))
	var m := SD2UI.margin(0, row)
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(m)
	b.custom_minimum_size = Vector2(0, 36)
	# the button has no text of its own, so it takes its width from the row
	row.minimum_size_changed.connect(func(): b.custom_minimum_size.x = row.get_combined_minimum_size().x + 20.0)
	b.custom_minimum_size.x = row.get_combined_minimum_size().x + 20.0
	SD2Tooltip.attach(b, {"title": title, "key": action, "body": body})
	return b


## Support ships with nothing to do: shown only while there are some.
func _make_idle() -> Button:
	var b := SD2UI.button("", func(): bridge.send("select_idle", {"kind": "harvester"}), "FlatButton")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(66, 34)
	var row := SD2UI.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(SD2IconRect.new("idle", 18, SD2UI.AMBER))
	_idle_label = SD2UI.number("0", SD2UI.SIZE_BODY, SD2UI.AMBER)
	row.add_child(_idle_label)
	var m := SD2UI.margin(0, row)
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.visible = false
	SD2Tooltip.attach(b, {"title": "Idle support ships", "key": "sd2_select_idle", "body": "Collectors and other support ships with nothing to do. Click to go to the next one."})
	return b


func idle_chip() -> Control:
	return _idle_chip


func _make_supply() -> Control:
	var chip := SD2UI.hbox(7)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.add_child(SD2IconRect.new("supply", 20, SD2UI.DIM))
	var col := SD2UI.vbox(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_supply_label = SD2UI.number("0 / 0", SD2UI.SIZE_BODY, SD2UI.INK)
	col.add_child(_supply_label)
	_supply_bar = SD2Bar.new(3.0, SD2UI.CYAN)
	_supply_bar.custom_minimum_size.x = 70
	col.add_child(_supply_bar)
	chip.add_child(col)
	SD2Tooltip.attach(chip, func():
		var s := bridge.supply()
		return {"title": "Fleet supply", "body": "Every ship takes supply. The fleet cannot grow past the cap; research and support modules raise it.",
			"stats": [["In use", str(int(s.get("used", 0)))], ["Cap", str(int(s.get("cap", 0)))], ["Queued", str(int(s.get("queued", 0)))]]})
	return chip


func _make_chip(r: Dictionary) -> Dictionary:
	var id: String = r.get("id", "")
	var root := SD2UI.hbox(7)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	var icon := SD2IconRect.new(str(r.get("icon", id)), 22, r.get("color", SD2UI.INK))
	root.add_child(icon)
	var amount := SD2UI.number("0", SD2UI.SIZE_HEAD - 2, SD2UI.INK)
	amount.custom_minimum_size.x = 58
	root.add_child(amount)
	var rate := SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.GREEN)
	rate.custom_minimum_size.x = 38
	root.add_child(rate)
	SD2Tooltip.attach(root, func():
		var info := bridge.resource_info(id)
		return {"title": info.get("name", id), "body": info.get("desc", ""),
			"stats": [["Stock", SD2UI.amount(float(info.get("amount", 0)))], ["Per minute", SD2UI.rate(float(info.get("rate", 0)))]]})
	_res_box.add_child(root)
	return {"root": root, "amount": amount, "rate": rate, "icon": icon, "shown": float(r.get("amount", 0.0)), "flash": 0.0}


## Flash the resources a failed purchase was short of.
func flash_short(ids: Array) -> void:
	for id in ids:
		if _chips.has(id):
			_chips[id]["flash"] = 1.0


func _nudge_speed(dir: int) -> void:
	var steps := [0.5, 1.0, 2.0, 4.0]
	var cur := float(bridge.clock().get("speed", 1.0))
	var i := 1
	for k in steps.size():
		if absf(steps[k] - cur) < 0.01:
			i = k
	bridge.send("speed", {"value": steps[clampi(i + dir, 0, steps.size() - 1)]})


func set_screen_lit(which: String, on: bool) -> void:
	for k in _buttons:
		var b: Button = _buttons[k]
		if b.toggle_mode or k == which:
			b.toggle_mode = true
			b.set_pressed_no_signal(on and k == which)


func _process(delta: float) -> void:
	# counters roll towards the true amount, and a short resource flashes
	for id in _chips:
		var c: Dictionary = _chips[id]
		if c["flash"] > 0.0:
			c["flash"] = maxf(c["flash"] - delta * 1.2, 0.0)
			var f: float = c["flash"]
			(c["amount"] as Label).add_theme_color_override("font_color", SD2UI.INK.lerp(SD2UI.RED, absf(sin(f * 12.0)) * minf(f * 2.0, 1.0)))
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	var seen := {}
	for r in bridge.resources():
		var id: String = r.get("id", "")
		seen[id] = true
		if not _chips.has(id):
			_chips[id] = _make_chip(r)
		var c: Dictionary = _chips[id]
		var target := float(r.get("amount", 0.0))
		c["shown"] = target if absf(target - c["shown"]) < 1.0 else lerpf(c["shown"], target, 0.45)
		var cap := float(r.get("cap", 0.0))
		var text := SD2UI.amount(c["shown"])
		(c["amount"] as Label).text = text
		var rate := float(r.get("rate", 0.0))
		var rl := c["rate"] as Label
		rl.text = SD2UI.rate(rate)
		rl.add_theme_color_override("font_color", SD2UI.GREEN if rate > 0.05 else (SD2UI.RED if rate < -0.05 else SD2UI.MUTE))
		if cap > 0.0 and target >= cap and c["flash"] <= 0.0:
			(c["amount"] as Label).add_theme_color_override("font_color", SD2UI.AMBER)
	for id in _chips.keys():
		if not seen.has(id):
			_chips[id]["root"].queue_free()
			_chips.erase(id)
	var s := bridge.supply()
	var used := int(s.get("used", 0))
	var cap := int(s.get("cap", 0))
	_supply_chip.visible = cap > 0
	_supply_label.text = "%d / %d" % [used, cap]
	var frac := float(used) / maxf(cap, 1.0)
	_supply_label.add_theme_color_override("font_color", SD2UI.RED if frac >= 1.0 else (SD2UI.AMBER if frac >= 0.9 else SD2UI.INK))
	_supply_bar.value = frac
	_supply_bar.color = SD2UI.RED if frac >= 1.0 else (SD2UI.AMBER if frac >= 0.9 else SD2UI.CYAN)
	var idle := int(s.get("idle", 0))
	_idle_chip.visible = idle > 0
	_idle_label.text = str(idle)
	var clk := bridge.clock()
	_clock.text = SD2UI.clock(float(clk.get("time", 0.0)))
	var paused := bool(clk.get("paused", false))
	var sp := float(clk.get("speed", 1.0))
	_speed.text = "PAUSED" if paused else ("%sx" % (str(int(sp)) if is_equal_approx(sp, roundf(sp)) else "%.1f" % sp))
	_speed.add_theme_color_override("font_color", SD2UI.AMBER if paused or not is_equal_approx(sp, 1.0) else SD2UI.MUTE)
	_clock.add_theme_color_override("font_color", SD2UI.AMBER if paused else SD2UI.INK)
	if _pause_btn.icon != ("play" if paused else "pause"):
		_pause_btn.icon = "play" if paused else "pause"
		_pause_btn.queue_redraw()
	_pause_btn.active = paused
	_mission.text = str(clk.get("mission", "")).to_upper()
	_fps.text = ("%d FPS" % Engine.get_frames_per_second()) if bool(SD2Settings.get_value("show_fps")) else ""
