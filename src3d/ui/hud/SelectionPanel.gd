## SD2SelectionPanel -- what is selected.  One ship gets a full readout:
## hull, shields, orders, numbers, cargo, what it is building.  Several get
## a wall of unit cards (stacked by type when there are too many), with a
## summary of the group.  Clicking a card narrows the selection.
class_name SD2SelectionPanel
extends PanelContainer

const REFRESH := 0.12
const CARD := 56.0
const MAX_CARDS := 30
const COLS := 10

var bridge: SD2UIBridge
var _t := 0.0
var _ids: Array = []
var _mode := ""                 # "", "single", "cards", "stacks"
var _body: Control
var _single := {}               # the single view's labels and bars
var _cards := {}                # id (or type) -> SD2UnitCard
var _summary := {}
var _last_click := {"id": null, "t": 0.0}


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "SelectionPanel"
	custom_minimum_size = Vector2(700, 176)
	add_theme_stylebox_override("panel", SD2UI.glass(false, 10, 12.0))
	mouse_filter = Control.MOUSE_FILTER_STOP
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	refresh()


func refresh() -> void:
	var ids := bridge.selection()
	var mode := ""
	if ids.size() == 1:
		mode = "single"
	elif ids.size() > MAX_CARDS:
		mode = "stacks"
	elif ids.size() > 1:
		mode = "cards"
	var stack_key := _stack_signature(ids) if mode == "stacks" else ""
	if mode != _mode or ids != _ids or (mode == "stacks" and stack_key != _summary.get("stack_key", "")):
		_ids = ids.duplicate()
		_mode = mode
		_rebuild()
		_summary["stack_key"] = stack_key
	visible = not mode.is_empty()
	match mode:
		"single": _update_single()
		"cards", "stacks": _update_cards()


func _stack_signature(ids: Array) -> String:
	var seen := {}
	for id in ids:
		seen[bridge.unit(id).get("type", "")] = true
	var keys := seen.keys()
	keys.sort()
	return ",".join(keys)


func _rebuild() -> void:
	SD2UI.clear(_body)
	_cards.clear()
	_single.clear()
	var keep_key: String = _summary.get("stack_key", "")
	_summary.clear()
	_summary["stack_key"] = keep_key
	match _mode:
		"single": _build_single()
		"cards", "stacks": _build_cards()


# ---------------------------------------------------------------------------
# One ship

func _build_single() -> void:
	var row := SD2UI.hbox(16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(row)
	# the portrait
	var port := SD2UI.panel("Well")
	port.custom_minimum_size = Vector2(150, 150)
	var pv := SD2UI.vbox(2)
	var icon := SD2IconRect.new("frigate", 104, SD2UI.REL_OWN)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(icon)
	var vet := SD2UI.hbox(2)
	vet.alignment = BoxContainer.ALIGNMENT_CENTER
	vet.custom_minimum_size.y = 14
	pv.add_child(vet)
	port.add_child(pv)
	port.mouse_filter = Control.MOUSE_FILTER_STOP
	port.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	port.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not _ids.is_empty():
			bridge.send("focus", {"id": _ids[0]}))
	SD2Tooltip.attach(port, {"title": "Centre the camera on this ship", "key": "sd2_cam_focus"})
	row.add_child(port)
	# name, bars, status
	var mid := SD2UI.vbox(5)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_stretch_ratio = 1.5
	var title := SD2UI.heading("", SD2UI.SIZE_HEAD - 2)
	title.clip_text = true
	mid.add_child(title)
	var sub := SD2UI.caption("", SD2UI.CYAN, SD2UI.SIZE_TINY)
	mid.add_child(sub)
	var hull_row := _bar_row("hull", "Hull")
	mid.add_child(hull_row["row"])
	var shield_row := _bar_row("shield", "Shield")
	mid.add_child(shield_row["row"])
	var status_row := SD2UI.hbox(6)
	var status_icon := SD2IconRect.new("idle", 18, SD2UI.AMBER)
	status_row.add_child(status_icon)
	var status := SD2UI.label("", SD2UI.SIZE_BODY, SD2UI.INK, "label")
	status.clip_text = true
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(status)
	mid.add_child(status_row)
	var extra := SD2UI.hbox(8)      # cargo / docked / building
	extra.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(extra)
	row.add_child(mid)
	row.add_child(VSeparator.new())
	# numbers
	var right := SD2UI.vbox(4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stats := SD2UI.grid(2, 4)
	stats.add_theme_constant_override("h_separation", 14)
	right.add_child(stats)
	var desc := SD2UI.para("", SD2UI.SIZE_SMALL, SD2UI.MUTE)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.max_lines_visible = 2
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(desc)
	row.add_child(right)
	_single = {"icon": icon, "vet": vet, "title": title, "sub": sub, "hull": hull_row, "shield": shield_row, "status": status,
		"status_icon": status_icon, "extra": extra, "stats": stats, "desc": desc, "extra_key": "", "stats_key": ""}


func _bar_row(icon: String, tip: String) -> Dictionary:
	var row := SD2UI.hbox(8)
	row.add_child(SD2IconRect.new(icon, 16, SD2UI.MUTE))
	var bar := SD2Bar.new(10.0)
	bar.show_ghost = true
	bar.segments = 10
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var num := SD2UI.number("", SD2UI.SIZE_SMALL + 1, SD2UI.INK)
	num.custom_minimum_size.x = 104
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(num)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	SD2Tooltip.attach(row, {"title": tip})
	return {"row": row, "bar": bar, "num": num}


func _update_single() -> void:
	if _ids.is_empty() or _single.is_empty():
		return
	var u := bridge.unit(_ids[0])
	if u.is_empty():
		return
	var t := bridge.unit_type(str(u.get("type", "")))
	var rel := SD2Settings.relation_color(str(u.get("relation", "own")))
	(_single["icon"] as SD2IconRect).icon = str(u.get("icon", "frigate"))
	(_single["icon"] as SD2IconRect).color = Color(rel, 1.0)
	var pic: Variant = u.get("portrait")
	if (_single["icon"] as SD2IconRect).texture != pic:
		(_single["icon"] as SD2IconRect).texture = pic as Texture2D
		(_single["icon"] as SD2IconRect).custom_minimum_size = Vector2(142, 118) if pic is Texture2D else Vector2(104, 104)
	var type_name := str(t.get("name", u.get("class", "")))
	var unit_name := str(u.get("name", type_name))
	(_single["title"] as Label).text = unit_name
	# type, class and role under the name, each said once
	var bits: Array[String] = []
	for bit: String in [type_name if unit_name != type_name else "", str(u.get("class", "")), str(t.get("role", ""))]:
		var up := bit.to_upper()
		if not up.is_empty() and not bits.has(up) and up != unit_name.to_upper() and bits.size() < 2:
			bits.append(up)
	if int(u.get("group", 0)) > 0:
		bits.append("GROUP %d" % (int(u["group"]) % 10))
	(_single["sub"] as Label).text = "  /  ".join(bits)
	var hp := float(u.get("hp", 0.0))
	var hp_max := maxf(float(u.get("hp_max", 1.0)), 1.0)
	var hb := _single["hull"]["bar"] as SD2Bar
	hb.auto_health = true
	hb.value = hp / hp_max
	(_single["hull"]["num"] as Label).text = "%s / %s" % [SD2UI.amount(hp), SD2UI.amount(hp_max)]
	var sh_max := float(u.get("shield_max", 0.0))
	(_single["shield"]["row"] as Control).visible = sh_max > 0.0
	if sh_max > 0.0:
		var sbar := _single["shield"]["bar"] as SD2Bar
		sbar.color = SD2UI.CYAN
		sbar.value = float(u.get("shield", 0.0)) / sh_max
		(_single["shield"]["num"] as Label).text = "%s / %s" % [SD2UI.amount(float(u.get("shield", 0.0))), SD2UI.amount(sh_max)]
	var status := str(u.get("status", "Idle"))
	(_single["status"] as Label).text = status
	var idle := status == "Idle" or status.is_empty()
	var order := str(u.get("order", ""))
	var si := _single["status_icon"] as SD2IconRect
	si.icon = "idle" if idle else (order if SD2Icons.has(order) else "forward")
	si.color = SD2UI.AMBER if idle else (SD2UI.RED if status.to_lower().contains("attack") else SD2UI.GREEN)
	(_single["status"] as Label).add_theme_color_override("font_color", SD2UI.RED if status.to_lower().contains("under attack") else SD2UI.INK)
	# veterancy chevrons
	var vet := _single["vet"] as HBoxContainer
	var want := int(u.get("veterancy", 0))
	if vet.get_child_count() != want:
		SD2UI.clear(vet)
		for i in want:
			vet.add_child(SD2IconRect.new("chevron", 14, SD2UI.AMBER))
	# numbers
	var stats := []
	if float(u.get("dps", 0)) > 0:
		stats.append(["damage", "Damage", "%s /s" % SD2UI.amount(float(u["dps"]))])
	if float(u.get("range", 0)) > 0:
		stats.append(["range", "Range", SD2UI.amount(float(u["range"]))])
	if float(u.get("speed", 0)) > 0:
		stats.append(["speed", "Speed", SD2UI.amount(float(u["speed"]))])
	if not str(u.get("stance", "")).is_empty() and float(u.get("dps", 0)) > 0:
		stats.append(["stance_" + str(u["stance"]) if SD2Icons.has("stance_" + str(u["stance"])) else "guard", "Tactics", str(u["stance"]).capitalize()])
	if int(u.get("kills", 0)) > 0:
		stats.append(["attack", "Kills", str(int(u["kills"]))])
	var key := str(stats)
	if key != _single["stats_key"]:
		_single["stats_key"] = key
		var g := _single["stats"] as GridContainer
		SD2UI.clear(g)
		for s in stats:
			var k := SD2UI.hbox(5)
			k.add_child(SD2IconRect.new(s[0], 15, SD2UI.MUTE))
			k.add_child(SD2UI.label(s[1], SD2UI.SIZE_SMALL, SD2UI.MUTE))
			g.add_child(k)
			g.add_child(SD2UI.number(s[2], SD2UI.SIZE_SMALL + 1, SD2UI.INK))
	var desc := _single["desc"] as Label
	if desc.text != str(t.get("desc", "")):
		desc.text = str(t.get("desc", ""))
		SD2Tooltip.attach(desc, {"title": type_name if not type_name.is_empty() else unit_name, "body": desc.text})
	_update_extra(u)


func _update_extra(u: Dictionary) -> void:
	var extra := _single["extra"] as HBoxContainer
	var cargo: Dictionary = u.get("cargo", {})
	var cargo_max := float(u.get("cargo_max", 0.0))
	var building := str(u.get("building", ""))
	var docked := int(u.get("docked", 0))
	var dock_max := int(u.get("dock_max", 0))
	var kind := "cargo" if cargo_max > 0.0 else ("build" if not building.is_empty() else ("dock" if dock_max > 0 else ""))
	if dock_max > 0 and not building.is_empty():
		kind = "build+dock"
	if kind != _single["extra_key"]:
		_single["extra_key"] = kind
		SD2UI.clear(extra)
		_single.erase("cargo_bar")
		_single.erase("build_bar")
		if kind == "cargo":
			extra.add_child(SD2IconRect.new("harvest", 16, SD2UI.MUTE))
			var bar := SD2Bar.new(8.0, SD2UI.AMBER)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			extra.add_child(bar)
			var num := SD2UI.number("", SD2UI.SIZE_SMALL + 1, SD2UI.INK)
			num.custom_minimum_size.x = 104
			num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			extra.add_child(num)
			_single["cargo_bar"] = bar
			_single["cargo_num"] = num
		if kind.begins_with("build"):
			var bi := SD2IconRect.new("build", 16, SD2UI.CYAN)
			extra.add_child(bi)
			var bl := SD2UI.label("", SD2UI.SIZE_SMALL + 1, SD2UI.DIM, "label")
			extra.add_child(bl)
			var bar := SD2Bar.new(8.0, SD2UI.CYAN)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			extra.add_child(bar)
			_single["build_bar"] = bar
			_single["build_label"] = bl
		if kind.ends_with("dock"):
			extra.add_child(SD2IconRect.new("dock", 16, SD2UI.MUTE))
			var dl := SD2UI.number("", SD2UI.SIZE_SMALL + 1, SD2UI.INK)
			extra.add_child(dl)
			_single["dock_num"] = dl
	if _single.has("cargo_bar"):
		var total := 0.0
		for k in cargo:
			total += float(cargo[k])
		(_single["cargo_bar"] as SD2Bar).value = total / maxf(cargo_max, 1.0)
		(_single["cargo_num"] as Label).text = "%s / %s" % [SD2UI.amount(total), SD2UI.amount(cargo_max)]
	if _single.has("build_bar"):
		var frac := 0.0
		for p in bridge.producers():
			if p.get("id") == u.get("id") and not p.get("queue", []).is_empty():
				frac = float(p["queue"][0].get("progress", 0.0))
				var more := int(p["queue"].size()) - 1
				(_single["build_label"] as Label).text = str(bridge.unit_type(building).get("name", building)) + ("  +%d" % more if more > 0 else "")
		(_single["build_bar"] as SD2Bar).value = frac
	if _single.has("dock_num"):
		(_single["dock_num"] as Label).text = "%d / %d" % [docked, dock_max]


# ---------------------------------------------------------------------------
# Several ships

func _build_cards() -> void:
	var row := SD2UI.hbox(14)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(row)
	var left := SD2UI.vbox(4)
	left.custom_minimum_size.x = 150
	var count := SD2UI.heading("", SD2UI.SIZE_TITLE)
	left.add_child(count)
	var cap := SD2UI.caption("ships selected", SD2UI.MUTE, SD2UI.SIZE_TINY)
	left.add_child(cap)
	var hull := SD2Bar.new(8.0)
	hull.auto_health = true
	left.add_child(hull)
	var hull_num := SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.DIM)
	left.add_child(hull_num)
	# what the group is doing, when they are all doing the same thing
	var doing := SD2UI.label("", SD2UI.SIZE_SMALL, SD2UI.INK)
	doing.name = "Doing"
	doing.clip_text = true
	left.add_child(doing)
	_summary["doing"] = doing
	var breakdown := SD2UI.label("", SD2UI.SIZE_TINY + 1, SD2UI.MUTE)
	breakdown.clip_text = true
	breakdown.add_theme_constant_override("line_spacing", -3)
	left.add_child(breakdown)
	row.add_child(left)
	row.add_child(VSeparator.new())
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	_summary["count"] = count
	_summary["hull"] = hull
	_summary["hull_num"] = hull_num
	_summary["breakdown"] = breakdown
	var card_px := _card_size(_ids.size() if _mode == "cards" else _type_count())
	if _mode == "cards":
		for id in _ids:
			var card := SD2UnitCard.new(card_px)
			card.unit_id = id
			card.clicked.connect(_card_clicked.bind(id))
			SD2Tooltip.attach(card, _unit_tip.bind(id))
			flow.add_child(card)
			_cards[id] = card
	else:
		var seen := []
		for id in _ids:
			var type := str(bridge.unit(id).get("type", ""))
			if not seen.has(type):
				seen.append(type)
		for type in seen:
			var card := SD2UnitCard.new(card_px)
			card.stack_type = type
			card.clicked.connect(_stack_clicked.bind(type))
			var tname := str(bridge.unit_type(type).get("name", type))
			SD2Tooltip.attach(card, {"title": tname, "body": "Click to keep only these ships selected."})
			flow.add_child(card)
			_cards[type] = card


func _type_count() -> int:
	var seen := {}
	for id in _ids:
		seen[str(bridge.unit(id).get("type", ""))] = true
	return seen.size()


## The biggest card that still fits `n` of them in the wall.
func _card_size(n: int) -> float:
	var w := custom_minimum_size.x - 24.0 - 150.0 - 44.0
	var h := custom_minimum_size.y - 26.0
	var px := 70.0 if _mode == "stacks" else CARD
	while px > 28.0:
		var cols := int((w + 5.0) / (px + 5.0))
		var rows := int((h + 5.0) / (px + 5.0))
		if cols * rows >= n:
			break
		px -= 2.0
	return px


func _unit_tip(id: Variant) -> Dictionary:
	var u := bridge.unit(id)
	if u.is_empty():
		return {}
	var stats := [["Hull", "%s / %s" % [SD2UI.amount(float(u.get("hp", 0))), SD2UI.amount(float(u.get("hp_max", 0)))]]]
	if float(u.get("shield_max", 0)) > 0:
		stats.append(["Shield", "%s / %s" % [SD2UI.amount(float(u.get("shield", 0))), SD2UI.amount(float(u.get("shield_max", 0)))]])
	return {"title": u.get("name", ""), "subtitle": str(u.get("status", "")), "stats": stats,
		"notes": [{"text": "Click: select only this ship.  Shift+click: drop it from the selection.  Ctrl+click: keep all of its type.  Double-click: jump to it.", "color": SD2UI.MUTE}]}


func _card_clicked(shift: bool, ctrl: bool, id: Variant) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _last_click["id"] == id and now - float(_last_click["t"]) < 0.35:
		bridge.send("focus", {"id": id})
	elif ctrl:
		bridge.send("select_type", {"type": bridge.unit(id).get("type", "")})
	elif shift:
		bridge.send("select", {"ids": [id], "toggle": true})
	else:
		bridge.send("select", {"ids": [id]})
	_last_click = {"id": id, "t": now}
	_t = 0.0


func _stack_clicked(shift: bool, _ctrl: bool, type: String) -> void:
	if shift:
		var drop := _ids.filter(func(id): return str(bridge.unit(id).get("type", "")) == type)
		bridge.send("select", {"ids": drop, "toggle": true})
	else:
		bridge.send("select_type", {"type": type})
	_t = 0.0


func _update_cards() -> void:
	var hp := 0.0
	var hp_max := 0.0
	var by_type := {}
	var stacks := {}
	var doing := {}
	for id in _ids:
		var u := bridge.unit(id)
		if u.is_empty():
			continue
		hp += float(u.get("hp", 0.0))
		hp_max += float(u.get("hp_max", 0.0))
		var type := str(u.get("type", ""))
		by_type[type] = int(by_type.get(type, 0)) + 1
		var st := str(u.get("status", ""))
		doing[st] = int(doing.get(st, 0)) + 1
		if _mode == "cards":
			var card: SD2UnitCard = _cards.get(id)
			if card != null:
				card.show_unit(u)
		else:
			if not stacks.has(type):
				stacks[type] = {"n": 0, "hp": 0.0, "max": 0.0, "u": u}
			stacks[type]["n"] += 1
			stacks[type]["hp"] += float(u.get("hp", 0.0))
			stacks[type]["max"] += float(u.get("hp_max", 0.0))
	if _mode == "stacks":
		for type in stacks:
			var card: SD2UnitCard = _cards.get(type)
			if card != null:
				card.show_stack(stacks[type]["u"], stacks[type]["n"], stacks[type]["hp"] / maxf(stacks[type]["max"], 1.0))
	if _summary.has("count"):
		(_summary["count"] as Label).text = str(_ids.size())
		(_summary["hull"] as SD2Bar).value = hp / maxf(hp_max, 1.0)
		(_summary["hull_num"] as Label).text = "Hull %d%%" % int(round(hp / maxf(hp_max, 1.0) * 100.0))
		var parts := []
		for type in by_type:
			parts.append("%d %s" % [by_type[type], str(bridge.unit_type(type).get("name", type))])
		# two short lines at most: the biggest groups, then how many more
		var lines := []
		for i in mini(parts.size(), 2):
			lines.append(str(parts[i]))
		if parts.size() > 2:
			lines[1] = "%s  +%d more" % [lines[1], parts.size() - 2]
		var what := group_status(doing)
		var dl := _summary["doing"] as Label
		dl.text = what
		dl.add_theme_color_override("font_color", SD2UI.RED if what == "Under attack" else SD2UI.INK)
		(_summary["breakdown"] as Label).text = "\n".join(lines)


## One line for what several ships are doing: trouble first, then the
## shared order, else that they are split.  `counts` is status -> ships.
static func group_status(counts: Dictionary) -> String:
	var names := counts.keys().filter(func(k): return not str(k).is_empty())
	if names.is_empty():
		return ""
	for k in names:
		if str(k).to_lower().contains("under attack"):
			return "Under attack"
	if names.size() == 1:
		return str(names[0])
	return "Mixed orders"


func card(id: Variant) -> Control:
	return _cards.get(id)
