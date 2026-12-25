## SD2BuildScreen -- the build manager.  Shipyards down the left, what the
## chosen yard can lay down in the middle (by class, with cost, time and
## what is still locked), and its queue on the right: progress, reorder,
## cancel, pause, repeat.
##
## Click a ship to queue one, Shift+click for five.  Right click takes the
## last one of that type back out of the queue.
class_name SD2BuildScreen
extends SD2Screen

const CLASS_ORDER := ["fighter", "corvette", "frigate", "capital", "carrier", "destroyer", "battleship", "utility", "harvester", "refinery",
	"research", "support", "probe", "sensor", "platform", "minelayer"]
const TABS := [["all", "All"], ["strike", "Strike craft"], ["frigate", "Frigates"], ["capital", "Capital ships"], ["support", "Support"], ["defence", "Platforms"]]

var producer_id: Variant = null
var tab := "all"
var hovered_type := ""
var _producers_box: VBoxContainer
var _producer_rows := {}
var _grid: HFlowContainer
var _tiles := {}             # type -> SD2IconButton
var _tile_sig := ""
var _detail: VBoxContainer
var _detail_type := "?"
var _queue_box: VBoxContainer
var _queue_sig := ""
var _queue_rows := {}
var _queue_title: Label
var _tab_buttons := {}
var _repeat: CheckButton
var _pause: Button
var _empty_note: Label


func _init(b: SD2UIBridge, args: Dictionary = {}) -> void:
	super(b)
	title = "Build manager"
	icon = "build"
	window_size = Vector2(1560, 880)
	producer_id = args.get("producer")
	add_hint("LMB", "Build one", true)
	add_hint("Shift+LMB", "Build five", true)
	add_hint("RMB", "Remove one", true)


func build() -> void:
	var row := SD2UI.hbox(16)
	content.add_child(row)

	# shipyards
	var left := SD2UI.vbox(8)
	left.custom_minimum_size.x = 270
	left.add_child(SD2UI.caption("Shipyards"))
	_producers_box = SD2UI.vbox(6)
	left.add_child(SD2UI.scroll(_producers_box))
	row.add_child(left)
	row.add_child(VSeparator.new())

	# what can be built
	var mid := SD2UI.vbox(10)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tabs := SD2UI.hbox(0)
	for t in TABS:
		var tb := SD2UI.button(t[1].to_upper(), Callable(), "TabButton")
		tb.toggle_mode = true
		tb.button_pressed = t[0] == tab
		var id: String = t[0]
		tb.pressed.connect(func(): _set_tab(id))
		tabs.add_child(tb)
		_tab_buttons[id] = tb
	mid.add_child(tabs)
	_grid = HFlowContainer.new()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	var sc := SD2UI.scroll(_grid)
	mid.add_child(sc)
	_empty_note = SD2UI.para("Nothing in this class can be built here.", SD2UI.SIZE_BODY, SD2UI.MUTE)
	_empty_note.visible = false
	mid.add_child(_empty_note)
	row.add_child(mid)
	row.add_child(VSeparator.new())

	# details and queue
	var right := SD2UI.vbox(10)
	right.custom_minimum_size.x = 400
	var dp := SD2UI.panel("Well")
	dp.custom_minimum_size.y = 330
	_detail = SD2UI.vbox(6)
	dp.add_child(_detail)
	right.add_child(dp)
	var qh := SD2UI.hbox(8)
	_queue_title = SD2UI.caption("Queue")
	_queue_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qh.add_child(_queue_title)
	_repeat = CheckButton.new()
	_repeat.text = "Repeat"
	_repeat.toggled.connect(func(on): bridge.send("build_repeat", {"producer": producer_id, "on": on}))
	SD2Tooltip.attach(_repeat, {"title": "Repeat", "body": "When a ship is finished, another of the same type joins the end of the queue."})
	qh.add_child(_repeat)
	_pause = SD2UI.button("Pause", func(): _toggle_pause(), "FlatButton")
	qh.add_child(_pause)
	right.add_child(qh)
	_queue_box = SD2UI.vbox(5)
	right.add_child(SD2UI.scroll(_queue_box))
	row.add_child(right)


func _set_tab(id: String) -> void:
	tab = id
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == id)
	_tile_sig = ""
	refresh()


func _bucket(t: Dictionary) -> String:
	var c := str(t.get("klass", t.get("class", ""))).to_lower()
	if c in ["fighter", "corvette", "interceptor", "bomber"]:
		return "strike"
	if c in ["frigate"]:
		return "frigate"
	if c in ["capital", "carrier", "destroyer", "battleship", "cruiser", "mothership"]:
		return "capital"
	if c in ["platform", "minelayer", "turret"]:
		return "defence"
	return "support"


func _producer() -> Dictionary:
	var list := bridge.producers()
	for p in list:
		if p.get("id") == producer_id:
			return p
	if list.is_empty():
		return {}
	# default: a selected yard, else the first
	var sel := bridge.selection()
	for p in list:
		if sel.has(p.get("id")):
			producer_id = p.get("id")
			return p
	producer_id = list[0].get("id")
	return list[0]


func refresh() -> void:
	if _grid == null:
		return
	var p := _producer()
	_refresh_producers()
	_refresh_tiles(p)
	_refresh_queue(p)
	var show := hovered_type
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focus != null and focus.has_meta("sd2_type"):
		show = str(focus.get_meta("sd2_type"))
	if show.is_empty() and not p.is_empty() and not p.get("queue", []).is_empty():
		show = str(p["queue"][0].get("type", ""))
	_refresh_detail(show, p)


func _refresh_producers() -> void:
	var list := bridge.producers()
	var seen := {}
	for p in list:
		var id: Variant = p.get("id")
		seen[id] = true
		var r: Dictionary = _producer_rows.get(id, {})
		if r.is_empty():
			r = _make_producer_row(p)
			_producer_rows[id] = r
			_producers_box.add_child(r["root"])
		var q: Array = p.get("queue", [])
		(r["name"] as Label).text = str(p.get("name", ""))
		(r["icon"] as SD2IconRect).icon = str(p.get("icon", "mothership"))
		(r["root"] as Button).set_pressed_no_signal(id == producer_id)
		if q.is_empty():
			(r["sub"] as Label).text = "Idle"
			(r["sub"] as Label).add_theme_color_override("font_color", SD2UI.AMBER)
			(r["bar"] as SD2Bar).value = 0.0
		else:
			var t := bridge.unit_type(str(q[0].get("type", "")))
			(r["sub"] as Label).text = "%s%s" % [str(t.get("name", "")), ("  +%d" % (q.size() - 1)) if q.size() > 1 else ""]
			(r["sub"] as Label).add_theme_color_override("font_color", SD2UI.DIM)
			(r["bar"] as SD2Bar).value = float(q[0].get("progress", 0.0))
	for id in _producer_rows.keys():
		if not seen.has(id):
			_producer_rows[id]["root"].queue_free()
			_producer_rows.erase(id)
	if list.is_empty() and _producers_box.get_child_count() == 0:
		_producers_box.add_child(SD2UI.para("No shipyards. The Mothership and carriers build ships.", SD2UI.SIZE_SMALL + 1, SD2UI.MUTE))


func _make_producer_row(p: Dictionary) -> Dictionary:
	var b := SD2UI.button("")
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 66)
	var id: Variant = p.get("id")
	b.pressed.connect(func():
		producer_id = id
		_tile_sig = ""
		_queue_sig = ""
		refresh())
	var row := SD2UI.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := SD2UI.margin(8, row)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(m)
	var icon := SD2IconRect.new("mothership", 40, SD2UI.REL_OWN)
	row.add_child(icon)
	var col := SD2UI.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := SD2UI.label("", SD2UI.SIZE_BODY, SD2UI.INK, "label")
	name_l.clip_text = true
	col.add_child(name_l)
	var sub := SD2UI.label("", SD2UI.SIZE_SMALL, SD2UI.DIM)
	sub.clip_text = true
	col.add_child(sub)
	var bar := SD2Bar.new(4.0, SD2UI.CYAN)
	col.add_child(bar)
	row.add_child(col)
	return {"root": b, "icon": icon, "name": name_l, "sub": sub, "bar": bar}


func _refresh_tiles(p: Dictionary) -> void:
	var options: Array = p.get("options", [])
	var shown := []
	for type in options:
		var t := bridge.unit_type(str(type))
		if t.is_empty():
			continue
		if tab == "all" or _bucket(t) == tab:
			shown.append(str(type))
	var sig := str(producer_id) + tab + ",".join(shown)
	if sig != _tile_sig:
		_tile_sig = sig
		SD2UI.clear(_grid)
		_tiles.clear()
		for type in shown:
			var tile := _make_tile(type)
			_grid.add_child(tile["root"])
			_tiles[type] = tile
		_empty_note.visible = shown.is_empty()
	var counts := {}
	for job in p.get("queue", []):
		counts[job.get("type", "")] = int(counts.get(job.get("type", ""), 0)) + int(job.get("count", 1))
	for type in _tiles:
		var tile: Dictionary = _tiles[type]
		var opt := bridge.build_option(producer_id, type)
		var t := bridge.unit_type(type)
		var b := tile["button"] as SD2IconButton
		var ok := bool(opt.get("ok", true))
		var short := bridge.short_of(t.get("cost", {}))
		b.locked = not opt.get("missing", []).is_empty()
		b.disabled = not ok
		b.warn = ok and not short.is_empty()
		b.badge = str(counts[type]) if counts.has(type) else ""
		b.tint = SD2UI.REL_OWN
		b.queue_redraw()
		(tile["name"] as Label).add_theme_color_override("font_color", SD2UI.INK if ok else SD2UI.MUTE)
		var sig2 := str(short) + str(ok)
		if tile["cost_sig"] != sig2:
			tile["cost_sig"] = sig2
			var holder := tile["cost"] as Control
			SD2UI.clear(holder)
			var cr := SD2Tooltip.cost_row(bridge, t.get("cost", {}), 0.0, 0, SD2UI.SIZE_TINY + 1)
			cr.add_theme_constant_override("separation", 7)
			cr.alignment = BoxContainer.ALIGNMENT_CENTER
			holder.add_child(cr)


func _make_tile(type: String) -> Dictionary:
	var t := bridge.unit_type(type)
	var root := SD2UI.vbox(3)
	root.custom_minimum_size = Vector2(132, 0)
	var b := SD2IconButton.new(str(t.get("icon", "frigate")), 132)
	b.custom_minimum_size = Vector2(132, 104)
	b.texture = t.get("portrait") as Texture2D
	b.set_meta("sd2_type", type)
	b.gui_input.connect(_tile_input.bind(type))
	b.pressed.connect(func(): queue(type, 5 if Input.is_key_pressed(KEY_SHIFT) else 1))
	b.mouse_entered.connect(func(): hovered_type = type)
	b.focus_entered.connect(func(): hovered_type = type)
	SD2Tooltip.attach(b, func(): return _short_tip(type))
	root.add_child(b)
	var name_l := SD2UI.label(str(t.get("name", type)), SD2UI.SIZE_SMALL, SD2UI.INK, "label")
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	root.add_child(name_l)
	var cost := CenterContainer.new()
	cost.custom_minimum_size.y = 18
	root.add_child(cost)
	return {"root": root, "button": b, "name": name_l, "cost": cost, "cost_sig": "?"}


## The build grid's own tip is short: the details pane beside it has the rest.
func _short_tip(type: String) -> Dictionary:
	var opt := bridge.build_option(producer_id, type)
	var t := bridge.unit_type(type)
	var tip := {"title": t.get("name", type), "cost": t.get("cost", {}), "time": float(t.get("time", 0)), "supply": int(t.get("supply", 0))}
	if not bool(opt.get("ok", true)):
		tip["warn"] = str(opt.get("reason", "Not available"))
	elif not bridge.short_of(t.get("cost", {})).is_empty():
		tip["warn"] = "Not enough resources: it will be refused until you can pay."
	return tip


func _tile_input(ev: InputEvent, type: String) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		unqueue(type)


## Ask the yard for `count` of a type.
func queue(type: String, count: int = 1) -> void:
	var opt := bridge.build_option(producer_id, type)
	if not bool(opt.get("ok", true)):
		SD2UI.sound("ui_deny", 0.6)
		return
	bridge.send("build", {"producer": producer_id, "type": type, "count": count})
	_t = 0.0


## Take the last queued ship of a type back out.
func unqueue(type: String) -> void:
	var q: Array = _producer().get("queue", [])
	for i in range(q.size() - 1, -1, -1):
		if str(q[i].get("type", "")) == type:
			bridge.send("build_cancel", {"producer": producer_id, "uid": q[i].get("uid"), "index": i})
			_t = 0.0
			return


func _toggle_pause() -> void:
	var q: Array = _producer().get("queue", [])
	if q.is_empty():
		return
	bridge.send("build_pause", {"producer": producer_id, "on": not bool(q[0].get("paused", false))})
	_t = 0.0


func _refresh_detail(type: String, p: Dictionary) -> void:
	var opt: Dictionary = bridge.build_option(producer_id, type) if not type.is_empty() else {}
	var key := type + str(opt.get("ok", true)) + str(opt.get("reason", "")) + str(opt.get("count", 0))
	if key == _detail_type:
		return
	_detail_type = key
	SD2UI.clear(_detail)
	if type.is_empty():
		_detail.add_child(SD2UI.heading(str(p.get("name", "Build manager")), SD2UI.SIZE_HEAD - 2))
		_detail.add_child(SD2UI.para("Point at a ship to see what it does. Click to lay one down; the yard builds them in order and new ships fly to the rally point.", SD2UI.SIZE_BODY, SD2UI.DIM))
		return
	var t := bridge.unit_type(type)
	var tip := SD2Tooltip.type_tip(bridge, type, opt)
	var head := SD2UI.hbox(12)
	var pic := SD2IconRect.new(str(t.get("icon", "frigate")), 56, SD2UI.REL_OWN)
	if t.get("portrait") is Texture2D:
		pic.texture = t["portrait"]
		pic.custom_minimum_size = Vector2(110, 84)
	head.add_child(pic)
	var hc := SD2UI.vbox(2)
	hc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := SD2UI.heading(str(t.get("name", type)), SD2UI.SIZE_HEAD - 3)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hc.add_child(nm)
	hc.add_child(SD2UI.caption(str(tip.get("subtitle", "")), SD2UI.CYAN, SD2UI.SIZE_TINY))
	head.add_child(hc)
	_detail.add_child(head)
	_detail.add_child(SD2Tooltip.cost_row(bridge, t.get("cost", {}), float(t.get("time", 0)), int(t.get("supply", 0)), SD2UI.SIZE_BODY))
	_detail.add_child(SD2UI.para(str(t.get("desc", "")), SD2UI.SIZE_SMALL + 2, SD2UI.DIM))
	var g := SD2UI.grid(4, 6)
	for s in tip.get("stats", []):
		g.add_child(SD2UI.label(str(s[0]), SD2UI.SIZE_SMALL, SD2UI.MUTE))
		var v := SD2UI.number(str(s[1]), SD2UI.SIZE_SMALL + 1, SD2UI.INK)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(v)
	_detail.add_child(g)
	for n in tip.get("notes", []):
		_detail.add_child(SD2UI.para(str(n.get("text", "")), SD2UI.SIZE_SMALL, n.get("color", SD2UI.DIM)))
	if not bool(opt.get("ok", true)):
		var w := SD2UI.hbox(6)
		w.add_child(SD2IconRect.new("lock" if not opt.get("missing", []).is_empty() else "warn", 16, SD2UI.RED))
		w.add_child(SD2UI.para(str(opt.get("reason", "")), SD2UI.SIZE_SMALL + 1, SD2UI.RED))
		_detail.add_child(w)
		# straight to the project that unlocks it
		var need := research_needed(opt)
		if not need.is_empty():
			var go := SD2UI.button("Show in research", func(): _open_research(need), "FlatButton")
			go.name = "ShowInResearch"
			go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			_detail.add_child(go)


## The first missing project the research tree knows, or "".
func research_needed(opt: Dictionary) -> String:
	for r in opt.get("missing", []):
		if not bridge.tech_by_id(str(r)).is_empty():
			return str(r)
	return ""


func _open_research(tech: String) -> void:
	var n: Node = get_parent()
	while n != null and not (n is SD2GameUI):
		n = n.get_parent()
	if n != null:
		(n as SD2GameUI).open_screen("research", {"tech": tech})


func _refresh_queue(p: Dictionary) -> void:
	var q: Array = p.get("queue", [])
	var qmax := int(p.get("queue_max", 0))
	var lanes := int(p.get("lanes", 1))
	_queue_title.text = "QUEUE  %d%s%s" % [q.size(), (" / %d" % qmax) if qmax > 0 else "", ("     %d SLIPWAYS" % lanes) if lanes > 1 else ""]
	_repeat.set_pressed_no_signal(bool(p.get("repeat", false)))
	_repeat.visible = p.has("repeat")
	_pause.text = "Resume" if not q.is_empty() and bool(q[0].get("paused", false)) else "Pause"
	_pause.disabled = q.is_empty()
	var sig := ""
	for job in q:
		sig += str(job.get("uid", "")) + ":" + str(job.get("type", "")) + ","
	if sig != _queue_sig:
		_queue_sig = sig
		SD2UI.clear(_queue_box)
		_queue_rows.clear()
		if q.is_empty():
			_queue_box.add_child(SD2UI.para("The queue is empty.", SD2UI.SIZE_BODY, SD2UI.MUTE))
		for i in q.size():
			var row := _make_queue_row(q[i], i, q.size())
			_queue_box.add_child(row["root"])
			_queue_rows[i] = row
	for i in q.size():
		var row: Dictionary = _queue_rows.get(i, {})
		if row.is_empty():
			continue
		var job: Dictionary = q[i]
		(row["bar"] as SD2Bar).value = float(job.get("progress", 0.0))
		(row["bar"] as SD2Bar).color = SD2UI.AMBER if bool(job.get("paused", false)) else SD2UI.CYAN
		var t := bridge.unit_type(str(job.get("type", "")))
		var remaining := float(job.get("remaining", (1.0 - float(job.get("progress", 0.0))) * float(t.get("time", 0))))
		# a yard with several slipways works on the first few at once
		var active := bool(job.get("active", i == 0))
		(row["bar"] as SD2Bar).visible = active
		(row["icon"] as SD2IconRect).color = SD2UI.REL_OWN if active else SD2UI.DIM
		(row["time"] as Label).text = ("Paused" if bool(job.get("paused", false)) else SD2UI.clock(remaining)) if active else SD2UI.clock(float(t.get("time", 0)))


func _make_queue_row(job: Dictionary, index: int, total: int) -> Dictionary:
	var t := bridge.unit_type(str(job.get("type", "")))
	var root := SD2UI.panel("Soft")
	var row := SD2UI.hbox(8)
	root.add_child(row)
	row.add_child(SD2UI.number(str(index + 1), SD2UI.SIZE_SMALL, SD2UI.MUTE))
	var ship_icon := SD2IconRect.new(str(t.get("icon", "frigate")), 30, SD2UI.REL_OWN if index == 0 else SD2UI.DIM)
	row.add_child(ship_icon)
	var col := SD2UI.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := SD2UI.hbox(4)
	var nm := SD2UI.label(str(t.get("name", job.get("type", ""))), SD2UI.SIZE_SMALL + 2, SD2UI.INK, "label")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top_row.add_child(nm)
	var time := SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.DIM)
	top_row.add_child(time)
	col.add_child(top_row)
	var bar := SD2Bar.new(5.0, SD2UI.CYAN)
	bar.visible = index == 0
	col.add_child(bar)
	row.add_child(col)
	var uid: Variant = job.get("uid")
	if index > 0:
		var up := SD2IconButton.new("up", 28)
		up.pressed.connect(func():
			bridge.send("build_move", {"producer": producer_id, "uid": uid, "index": index, "to": index - 1})
			_t = 0.0)
		SD2Tooltip.attach(up, {"title": "Move up the queue"})
		row.add_child(up)
	var x := SD2IconButton.new("cancel", 28)
	x.tint = SD2UI.RED
	x.pressed.connect(func():
		bridge.send("build_cancel", {"producer": producer_id, "uid": uid, "index": index})
		_t = 0.0)
	SD2Tooltip.attach(x, {"title": "Cancel", "body": "Takes it out of the queue and returns what it cost."})
	row.add_child(x)
	return {"root": root, "bar": bar, "time": time, "icon": ship_icon}


func handle_key(ev: InputEvent) -> bool:
	if SD2Keys.pressed(ev, "sd2_build"):
		close()
		return true
	return false


func find_target(id: String) -> Control:
	if id.begins_with("type:"):
		return _tiles.get(id.trim_prefix("type:"), {}).get("button")
	match id:
		"queue": return _queue_box
		"producers": return _producers_box
		"detail": return _detail
	return null
