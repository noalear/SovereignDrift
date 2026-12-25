## SD2FleetScreen -- the fleet manager: every ship the player owns in one
## sortable list, with filters, and group actions for the ships ticked:
## select them in the world, jump to them, set tactics and formation, put
## them in a control group, retire them.
class_name SD2FleetScreen
extends SD2Screen

const FILTERS := [["all", "All ships"], ["war", "Warships"], ["strike", "Strike craft"], ["capital", "Capital"], ["civil", "Support"], ["hurt", "Damaged"], ["idle", "Idle"]]
const SORTS := [["type", "Type"], ["hull", "Hull"], ["group", "Group"], ["status", "Status"]]

var filter := "all"
var sort := "type"
var checked := {}          # unit id -> true
var _list: VBoxContainer
var _rows := {}
var _list_sig := ""
var _summary: HBoxContainer
var _filter_buttons := {}
var _sort_buttons := {}
var _actions: VBoxContainer
var _count_label: Label
var _action_buttons: Array = []
var _group_box: HFlowContainer
var _retire_armed := 0.0
var _retire_btn: Button


func _init(b: SD2UIBridge, _args: Dictionary = {}) -> void:
	super(b)
	title = "Fleet manager"
	icon = "fleet"
	window_size = Vector2(1560, 880)
	refresh_every = 0.25
	add_hint("LMB", "Tick a ship", true)
	add_hint("Double-click", "Jump to it", true)


func build() -> void:
	var col := SD2UI.vbox(12)
	content.add_child(col)
	var sp := SD2UI.panel("Well")
	_summary = SD2UI.hbox(26)
	sp.add_child(_summary)
	col.add_child(sp)
	var row := SD2UI.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)

	var left := SD2UI.vbox(4)
	left.custom_minimum_size.x = 190
	left.add_child(SD2UI.caption("Show"))
	for f in FILTERS:
		var fb := SD2UI.button(f[1], Callable(), "FlatButton")
		fb.toggle_mode = true
		fb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = f[0]
		fb.pressed.connect(func(): _set_filter(id))
		left.add_child(fb)
		_filter_buttons[id] = fb
	left.add_child(SD2UI.hsep())
	left.add_child(SD2UI.caption("Sort by"))
	for s in SORTS:
		var sb := SD2UI.button(s[1], Callable(), "FlatButton")
		sb.toggle_mode = true
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = s[0]
		sb.pressed.connect(func():
			sort = id
			_list_sig = ""
			refresh())
		left.add_child(sb)
		_sort_buttons[id] = sb
	row.add_child(left)
	row.add_child(VSeparator.new())

	var mid := SD2UI.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := SD2UI.hbox(10)
	var all := SD2UI.button("Tick all", func(): _tick_all(true), "FlatButton")
	head.add_child(all)
	head.add_child(SD2UI.button("Clear", func(): _tick_all(false), "FlatButton"))
	head.add_child(SD2UI.button("Tick the selection", func(): _tick_selection(), "FlatButton"))
	head.add_child(SD2UI.spacer())
	_count_label = SD2UI.number("", SD2UI.SIZE_BODY, SD2UI.DIM)
	head.add_child(_count_label)
	mid.add_child(head)
	_list = SD2UI.vbox(3)
	mid.add_child(SD2UI.scroll(_list))
	row.add_child(mid)
	row.add_child(VSeparator.new())

	var right := SD2UI.panel("Soft")
	right.custom_minimum_size.x = 330
	_actions = SD2UI.vbox(8)
	right.add_child(_actions)
	row.add_child(right)
	_build_actions()
	_tick_selection()


func _build_actions() -> void:
	_actions.add_child(SD2UI.caption("With the ticked ships"))
	var sel := SD2UI.button("Select and close", func():
		bridge.send("select", {"ids": checked.keys()})
		close())
	_actions.add_child(sel)
	_action_buttons.append(sel)
	var foc := SD2UI.button("Jump to them", func():
		bridge.send("select", {"ids": checked.keys()})
		bridge.send("focus_selection")
		close())
	_actions.add_child(foc)
	_action_buttons.append(foc)
	_actions.add_child(SD2UI.hsep())
	_actions.add_child(SD2UI.caption("Tactics", SD2UI.MUTE, SD2UI.SIZE_TINY))
	var stances := SD2UI.hbox(6)
	for s in [["passive", "stance_passive", "Passive: never fire, keep to orders."], ["neutral", "stance_defensive", "Neutral: return fire, hold formation."], ["aggressive", "stance_aggressive", "Aggressive: chase anything in range."]]:
		var b := SD2IconButton.new(s[1], 52)
		var id: String = s[0]
		b.pressed.connect(func(): _with_checked("stance", {"value": id}))
		SD2Tooltip.attach(b, {"title": id.capitalize(), "body": s[2]})
		stances.add_child(b)
		_action_buttons.append(b)
	_actions.add_child(stances)
	_actions.add_child(SD2UI.caption("Formation", SD2UI.MUTE, SD2UI.SIZE_TINY))
	var forms := HFlowContainer.new()
	for f in [["delta", "form_delta"], ["wall", "form_wall"], ["broad", "form_line"], ["sphere", "form_sphere"], ["claw", "form_claw"], ["x", "form_x"]]:
		var b := SD2IconButton.new(f[1], 46)
		var id: String = f[0]
		b.pressed.connect(func(): _with_checked("formation", {"value": id}))
		SD2Tooltip.attach(b, {"title": id.capitalize() + " formation"})
		forms.add_child(b)
		_action_buttons.append(b)
	_actions.add_child(forms)
	_actions.add_child(SD2UI.caption("Control group", SD2UI.MUTE, SD2UI.SIZE_TINY))
	_group_box = HFlowContainer.new()
	for n in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]:
		var b := SD2UI.button(str(n), Callable(), "FlatButton")
		b.custom_minimum_size = Vector2(30, 30)
		b.pressed.connect(func(): _with_checked("group_set", {"n": n}))
		SD2Tooltip.attach(b, {"title": "Make the ticked ships control group %d" % n})
		_group_box.add_child(b)
		_action_buttons.append(b)
	_actions.add_child(_group_box)
	_actions.add_child(SD2UI.spacer())
	_retire_btn = SD2UI.button("Retire", _retire)
	_retire_btn.add_theme_color_override("font_color", SD2UI.RED)
	SD2Tooltip.attach(_retire_btn, {"title": "Retire", "body": "The ticked ships fly home and are broken up for part of their cost. Press twice."})
	_actions.add_child(_retire_btn)
	_action_buttons.append(_retire_btn)


## Give an order to the ticked ships: select them, send it, and put the
## old selection back, so the fleet screen never disturbs what the player
## had in hand.
func _with_checked(cmd: String, args: Dictionary) -> void:
	if checked.is_empty():
		return
	var before := bridge.selection()
	bridge.send("select", {"ids": checked.keys()})
	bridge.send(cmd, args)
	bridge.send("select", {"ids": before})
	_t = 0.0


func _retire() -> void:
	if checked.is_empty():
		return
	if _retire_armed <= 0.0:
		_retire_armed = 3.0
		_retire_btn.text = "Press again to retire %d" % checked.size()
		return
	bridge.send("retire", {"ids": checked.keys()})
	checked.clear()
	_retire_armed = 0.0
	_retire_btn.text = "Retire"
	_list_sig = ""
	_t = 0.0


func _process(delta: float) -> void:
	super(delta)
	if _retire_armed > 0.0:
		_retire_armed -= delta
		if _retire_armed <= 0.0 and _retire_btn != null:
			_retire_btn.text = "Retire"


func _set_filter(id: String) -> void:
	filter = id
	_list_sig = ""
	refresh()


func _tick_all(on: bool) -> void:
	checked.clear()
	if on:
		for id in _rows:
			checked[id] = true
	_t = 0.0


func _tick_selection() -> void:
	checked.clear()
	for id in bridge.selection():
		checked[id] = true
	_t = 0.0


func _passes(u: Dictionary) -> bool:
	var cls := str(u.get("klass", u.get("class", ""))).to_lower()
	var armed := float(u.get("dps", 0.0)) > 0.0
	match filter:
		"war": return armed and cls != "mothership"
		"strike": return cls in ["fighter", "corvette", "interceptor", "bomber"]
		"capital": return cls in ["capital", "carrier", "destroyer", "battleship", "cruiser", "mothership"]
		"civil": return not armed
		"hurt": return float(u.get("hp", 0.0)) < float(u.get("hp_max", 1.0)) * 0.98
		"idle": return str(u.get("status", "Idle")) == "Idle"
	return true


func refresh() -> void:
	if _list == null:
		return
	for k in _filter_buttons:
		(_filter_buttons[k] as Button).set_pressed_no_signal(k == filter)
	for k in _sort_buttons:
		(_sort_buttons[k] as Button).set_pressed_no_signal(k == sort)
	var all := []
	for id in bridge.units():
		var u := bridge.unit(id)
		if not u.is_empty():
			all.append(u)
	_refresh_summary(all)
	var shown := all.filter(_passes)
	match sort:
		"hull": shown.sort_custom(func(a, b): return float(a.get("hp", 0)) / maxf(float(a.get("hp_max", 1)), 1.0) < float(b.get("hp", 0)) / maxf(float(b.get("hp_max", 1)), 1.0))
		"group": shown.sort_custom(func(a, b): return _group_rank(a) < _group_rank(b))
		"status": shown.sort_custom(func(a, b): return str(a.get("status", "")) < str(b.get("status", "")))
		_: shown.sort_custom(func(a, b): return float(a.get("hp_max", 0)) > float(b.get("hp_max", 0)) if str(a.get("type", "")) != str(b.get("type", "")) else str(a.get("id", "")) < str(b.get("id", "")))
	var sig := ""
	for u in shown:
		sig += str(u.get("id", "")) + ","
	if sig != _list_sig:
		_list_sig = sig
		SD2UI.clear(_list)
		_rows.clear()
		for u in shown:
			var r := _make_row(u)
			_list.add_child(r["root"])
			_rows[u.get("id")] = r
		if shown.is_empty():
			_list.add_child(SD2UI.para("No ships match.", SD2UI.SIZE_BODY, SD2UI.MUTE))
	for id in checked.keys():
		if bridge.unit(id).is_empty():
			checked.erase(id)
	for u in shown:
		var r: Dictionary = _rows.get(u.get("id"), {})
		if r.is_empty():
			continue
		var frac := float(u.get("hp", 0.0)) / maxf(float(u.get("hp_max", 1.0)), 1.0)
		(r["bar"] as SD2Bar).value = frac
		(r["hp"] as Label).text = "%d%%" % int(round(frac * 100.0))
		var status := str(u.get("status", "Idle"))
		(r["status"] as Label).text = status
		(r["status"] as Label).add_theme_color_override("font_color", SD2UI.RED if status.to_lower().contains("attack") else (SD2UI.AMBER if status == "Idle" else SD2UI.DIM))
		(r["group"] as Label).text = str(int(u.get("group", 0)) % 10) if int(u.get("group", 0)) > 0 else ""
		(r["check"] as CheckBox).set_pressed_no_signal(checked.has(u.get("id")))
		(r["stance"] as SD2IconRect).visible = float(u.get("dps", 0.0)) > 0.0
		(r["stance"] as SD2IconRect).icon = {"passive": "stance_passive", "aggressive": "stance_aggressive"}.get(str(u.get("stance", "")), "stance_defensive")
	_count_label.text = "%d ticked  /  %d shown" % [checked.size(), shown.size()]
	for b in _action_buttons:
		b.disabled = checked.is_empty()


func _group_rank(u: Dictionary) -> int:
	var g := int(u.get("group", 0))
	return 99 if g <= 0 else (10 if g == 10 else g)


func _refresh_summary(all: Array) -> void:
	SD2UI.clear(_summary)
	var by_bucket := {"Warships": 0, "Strike craft": 0, "Support": 0}
	var hp := 0.0
	var hp_max := 0.0
	var hurt := 0
	var idle := 0
	var power := 0.0
	for u in all:
		var cls := str(u.get("klass", u.get("class", ""))).to_lower()
		if cls in ["fighter", "corvette", "interceptor", "bomber"]:
			by_bucket["Strike craft"] += 1
		elif float(u.get("dps", 0.0)) > 0.0:
			by_bucket["Warships"] += 1
		else:
			by_bucket["Support"] += 1
		hp += float(u.get("hp", 0.0))
		hp_max += float(u.get("hp_max", 0.0))
		power += float(u.get("dps", 0.0))
		if float(u.get("hp", 0.0)) < float(u.get("hp_max", 1.0)) * 0.98:
			hurt += 1
		if str(u.get("status", "Idle")) == "Idle":
			idle += 1
	var s := bridge.supply()
	var cells := [["Ships", str(all.size()), SD2UI.INK], ["Warships", str(by_bucket["Warships"]), SD2UI.INK], ["Strike craft", str(by_bucket["Strike craft"]), SD2UI.INK],
		["Support", str(by_bucket["Support"]), SD2UI.INK], ["Fleet supply", "%d / %d" % [int(s.get("used", 0)), int(s.get("cap", 0))], SD2UI.INK],
		["Firepower", "%s /s" % SD2UI.amount(power), SD2UI.INK], ["Fleet hull", "%d%%" % int(round(hp / maxf(hp_max, 1.0) * 100.0)), SD2Settings.health_color(hp / maxf(hp_max, 1.0))],
		["Damaged", str(hurt), SD2UI.AMBER if hurt > 0 else SD2UI.INK], ["Idle", str(idle), SD2UI.AMBER if idle > 0 else SD2UI.INK]]
	for c in cells:
		var cell := SD2UI.vbox(0)
		cell.add_child(SD2UI.caption(c[0], SD2UI.MUTE, SD2UI.SIZE_TINY))
		cell.add_child(SD2UI.number(c[1], SD2UI.SIZE_HEAD - 2, c[2]))
		_summary.add_child(cell)


func _make_row(u: Dictionary) -> Dictionary:
	var id: Variant = u.get("id")
	var root := SD2UI.panel("Soft")
	root.add_theme_stylebox_override("panel", SD2UI.box(SD2UI.GLASS_SOFT, Color(SD2UI.EDGE, 0.12), 1, 3, 5.0))
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := SD2UI.hbox(10)
	root.add_child(row)
	var check := CheckBox.new()
	check.focus_mode = Control.FOCUS_ALL
	check.toggled.connect(func(on):
		if on:
			checked[id] = true
		else:
			checked.erase(id)
		_t = 0.0)
	row.add_child(check)
	var group := SD2UI.number("", SD2UI.SIZE_BODY, SD2UI.AMBER)
	group.custom_minimum_size.x = 14
	row.add_child(group)
	row.add_child(SD2IconRect.new(str(u.get("icon", "frigate")), 28, SD2UI.REL_OWN))
	var t := bridge.unit_type(str(u.get("type", "")))
	var nm := SD2UI.label(str(u.get("name", "")), SD2UI.SIZE_BODY, SD2UI.INK, "label")
	nm.custom_minimum_size.x = 230
	nm.clip_text = true
	row.add_child(nm)
	var cls := SD2UI.label(str(t.get("role", u.get("class", ""))), SD2UI.SIZE_SMALL, SD2UI.MUTE)
	cls.custom_minimum_size.x = 150
	cls.clip_text = true
	row.add_child(cls)
	var bar := SD2Bar.new(8.0)
	bar.auto_health = true
	bar.custom_minimum_size.x = 120
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var hp := SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.DIM)
	hp.custom_minimum_size.x = 44
	row.add_child(hp)
	var stance := SD2IconRect.new("stance_defensive", 16, SD2UI.MUTE)
	row.add_child(stance)
	var status := SD2UI.label("", SD2UI.SIZE_SMALL + 1, SD2UI.DIM, "label")
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	row.add_child(status)
	var go := SD2IconButton.new("focus", 28)
	go.pressed.connect(func():
		bridge.send("select", {"ids": [id]})
		bridge.send("focus", {"id": id})
		close())
	SD2Tooltip.attach(go, {"title": "Select this ship and jump to it"})
	row.add_child(go)
	root.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.double_click:
				bridge.send("select", {"ids": [id]})
				bridge.send("focus", {"id": id})
				close()
			else:
				check.button_pressed = not check.button_pressed)
	return {"root": root, "check": check, "bar": bar, "hp": hp, "status": status, "group": group, "stance": stance}


func handle_key(ev: InputEvent) -> bool:
	if SD2Keys.pressed(ev, "sd2_fleet"):
		close()
		return true
	return false
