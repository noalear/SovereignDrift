## SD2ResearchScreen -- the technology tree.  Branches run across in rows,
## tiers in columns, with lines from each project to what it needs.  The
## pane on the right explains the chosen project and starts, queues or
## cancels it; the strip along the top shows the labs at work.
class_name SD2ResearchScreen
extends SD2Screen

const NODE := Vector2(214, 66)
const GAP := Vector2(54, 14)
const BRANCH_W := 0.0
const BRANCH_HEAD := 30.0
const BRANCH_GAP := 16.0

var selected := ""
var _canvas: Control
var _nodes := {}          # tech id -> TechNode
var _layout_sig := ""
var _tech: Array = []
var _state := {}
var _detail: VBoxContainer
var _detail_sig := ""
var _slots_box: HBoxContainer
var _slots_sig := ""
var _branch_labels: Array = []
var _action: Button
var _time := 0.0
var _slot_bars := {}
var _scroll: ScrollContainer
var _reveal := false       # opened on a given project: bring it into view once


## One project on the tree.
class TechNode extends BaseButton:
	var tech := {}
	var chosen := false
	var lit := 0.0
	var time := 0.0

	func _init() -> void:
		custom_minimum_size = NODE
		size = NODE
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		SD2UI.wire_sounds(self)

	func _process(delta: float) -> void:
		time += delta
		var want := 1.0 if is_hovered() or has_focus() else 0.0
		var state := str(tech.get("state", "locked"))
		if not is_equal_approx(lit, want) or state == "active":
			lit = move_toward(lit, want, delta * 9.0)
			queue_redraw()

	func _draw() -> void:
		var state := str(tech.get("state", "locked"))
		var accent := SD2ResearchScreen.state_color(state)
		var bg := Color(0.02, 0.05, 0.1, 0.96)
		match state:
			"done": bg = Color(0.03, 0.13, 0.1, 0.96)
			"active": bg = Color(0.09, 0.07, 0.16, 0.96)
			"queued": bg = Color(0.07, 0.06, 0.12, 0.96)
			"available": bg = Color(0.03, 0.1, 0.17, 0.96)
			"locked": bg = Color(0.02, 0.03, 0.05, 0.92)
		bg = bg.lerp(SD2UI.GLASS_LIT, lit * 0.5)
		var cut := 9.0
		var shape := PackedVector2Array([Vector2(cut, 0), Vector2(size.x, 0), Vector2(size.x, size.y - cut), Vector2(size.x - cut, size.y), Vector2(0, size.y), Vector2(0, cut)])
		draw_colored_polygon(shape, bg)
		var locked := state == "locked"
		var edge := Color(accent, 0.3 if locked else 0.75).lerp(SD2UI.EDGE_LIT, lit * 0.6)
		var outline := shape.duplicate()
		outline.append(shape[0])
		draw_polyline(outline, edge, 2.0 if chosen else 1.0, true)
		draw_rect(Rect2(0, cut, 4, size.y - cut), Color(accent, 0.35 if locked else 1.0))
		var ic := Color(accent, 0.45 if locked else 1.0)
		SD2Icons.draw(self, str(tech.get("icon", "science")), Rect2(13, 12, 34, 34), ic, bg)
		var f := SD2UI.font("label")
		var name_c := SD2UI.MUTE if locked else SD2UI.INK
		draw_string(f, Vector2(56, 25), str(tech.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 64, 17, name_c)
		var sub := ""
		match state:
			"done": sub = "Researched"
			"active": sub = "Researching  %d%%" % int(float(tech.get("progress", 0.0)) * 100.0)
			"queued": sub = "Queued"
			"available": sub = SD2UI.clock(float(tech.get("time", 0.0)))
			"locked": sub = "Locked"
		draw_string(SD2UI.font("body"), Vector2(56, 44), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 86, 14, Color(accent, 0.6 if locked else 0.95))
		if state == "done":
			SD2Icons.draw(self, "check", Rect2(size.x - 28, size.y - 28, 18, 18), SD2UI.GREEN)
		elif locked:
			SD2Icons.draw(self, "lock", Rect2(size.x - 27, size.y - 27, 16, 16), SD2UI.FAINT, bg)
		if state == "active":
			var p := clampf(float(tech.get("progress", 0.0)), 0.0, 1.0)
			draw_rect(Rect2(8, size.y - 8, size.x - 26, 4), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(8, size.y - 8, (size.x - 26) * p, 4), accent)
			var glow := 0.25 + 0.2 * sin(time * 4.0)
			draw_polyline(outline, Color(accent, glow), 4.0, true)
		if chosen:
			draw_polyline(outline, Color(1, 1, 1, 0.9), 2.0, true)
		elif has_focus():
			draw_polyline(outline, Color(1.0, 0.92, 0.7, 0.9), 2.0, true)


static func state_color(state: String) -> Color:
	match state:
		"done": return SD2UI.GREEN
		"active": return SD2UI.VIOLET
		"queued": return Color(0.6, 0.55, 0.85)
		"available": return SD2UI.CYAN
	return SD2UI.MUTE


func _init(b: SD2UIBridge, args: Dictionary = {}) -> void:
	super(b)
	title = "Research"
	icon = "science"
	window_size = Vector2(1680, 880)
	selected = str(args.get("tech", ""))
	_reveal = not selected.is_empty()
	add_hint("Enter", "Research or queue", true)
	add_hint("LMB", "Choose a project", true)
	refresh_every = 0.15


func build() -> void:
	var col := SD2UI.vbox(12)
	content.add_child(col)
	# the labs
	var labs := SD2UI.panel("Well")
	_slots_box = SD2UI.hbox(14)
	labs.add_child(_slots_box)
	col.add_child(labs)
	var row := SD2UI.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	# the tree
	_canvas = Control.new()
	_canvas.draw.connect(_draw_links)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	sc.add_child(_canvas)
	_scroll = sc
	var well := SD2UI.panel("Well")
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.add_child(sc)
	row.add_child(well)
	# the chosen project
	var right := SD2UI.panel("Soft")
	right.custom_minimum_size.x = 400
	var rc := SD2UI.vbox(8)
	right.add_child(rc)
	_detail = SD2UI.vbox(7)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rc.add_child(SD2UI.scroll(_detail))
	_action = SD2UI.button("Research", _act)
	_action.custom_minimum_size.y = 46
	rc.add_child(_action)
	row.add_child(right)
	bridge.changed.connect(_on_changed)


func _on_changed(what: String) -> void:
	if what == "tech" or what == "all":
		_t = 0.0


func refresh() -> void:
	if _canvas == null:
		return
	_tech = bridge.tech()
	_state = bridge.research()
	var sig := ""
	for t in _tech:
		sig += str(t.get("id", "")) + ","
	if sig != _layout_sig:
		_layout_sig = sig
		_build_tree()
	for t in _tech:
		var n: TechNode = _nodes.get(str(t.get("id", "")))
		if n != null:
			n.tech = t
			n.chosen = str(t.get("id", "")) == selected
			n.queue_redraw()
	if selected.is_empty() or not _nodes.has(selected):
		# start on what is being researched, else the first thing that can be
		for want in ["active", "available"]:
			for t in _tech:
				if str(t.get("state", "")) == want and (selected.is_empty() or not _nodes.has(selected)):
					selected = str(t.get("id", ""))
	_canvas.queue_redraw()
	_refresh_slots()
	_refresh_detail()
	if _reveal and _nodes.has(selected) and _scroll != null:
		_reveal = false
		_bring_into_view.call_deferred(selected)


func _bring_into_view(id: String) -> void:
	var n: Control = _nodes.get(id)
	if n != null and is_instance_valid(n) and _scroll != null:
		_scroll.ensure_control_visible(n)


func _build_tree() -> void:
	for n in _nodes.values():
		n.queue_free()
	_nodes.clear()
	for l in _branch_labels:
		l.queue_free()
	_branch_labels.clear()
	var branches: Array = _state.get("branches", [])
	var order := []
	for b in branches:
		order.append(str(b.get("id", "")))
	for t in _tech:
		if not order.has(str(t.get("branch", ""))):
			order.append(str(t.get("branch", "")))
	var max_tier := 1
	for t in _tech:
		max_tier = maxi(max_tier, int(t.get("tier", 1)))
	var y := 10.0
	for b in order:
		var by_tier := {}
		for t in _tech:
			if str(t.get("branch", "")) == b:
				var tier := int(t.get("tier", 1))
				if not by_tier.has(tier):
					by_tier[tier] = []
				by_tier[tier].append(t)
		if by_tier.is_empty():
			continue
		var rows := 1
		for tier in by_tier:
			rows = maxi(rows, by_tier[tier].size())
		var band_h := rows * NODE.y + (rows - 1) * GAP.y
		# the branch's name down the left
		var info := {}
		for bi in branches:
			if str(bi.get("id", "")) == b:
				info = bi
		var head := SD2UI.hbox(8)
		head.position = Vector2(16, y)
		head.size = Vector2(400, 26)
		y += BRANCH_HEAD
		head.add_child(SD2IconRect.new(str(info.get("icon", "science")), 24, SD2UI.CYAN))
		head.add_child(SD2UI.label(str(info.get("name", b.capitalize())).to_upper(), SD2UI.SIZE_SMALL + 1, SD2UI.DIM, "caps"))
		_canvas.add_child(head)
		_branch_labels.append(head)
		for tier in by_tier:
			var list: Array = by_tier[tier]
			var block := list.size() * NODE.y + (list.size() - 1) * GAP.y
			for i in list.size():
				var t: Dictionary = list[i]
				var n := TechNode.new()
				n.tech = t
				n.position = Vector2(BRANCH_W + 20.0 + (tier - 1) * (NODE.x + GAP.x), y + (band_h - block) * 0.5 + i * (NODE.y + GAP.y))
				var id := str(t.get("id", ""))
				n.pressed.connect(_node_pressed.bind(id))
				n.focus_entered.connect(func():
					selected = id
					_t = 0.0)
				SD2Tooltip.attach(n, func(): return {"title": bridge.tech_by_id(id).get("name", id), "cost": bridge.tech_by_id(id).get("cost", {}), "time": float(bridge.tech_by_id(id).get("time", 0.0))})
				_canvas.add_child(n)
				_nodes[id] = n
		y += band_h + BRANCH_GAP
		var sep := ColorRect.new()
		sep.color = Color(SD2UI.EDGE, 0.1)
		sep.position = Vector2(6, y - BRANCH_GAP * 0.5)
		sep.size = Vector2(BRANCH_W + 20.0 + max_tier * (NODE.x + GAP.x), 1)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas.add_child(sep)
		_branch_labels.append(sep)
	_canvas.custom_minimum_size = Vector2(BRANCH_W + 30.0 + max_tier * (NODE.x + GAP.x), y + 4.0)


func _draw_links() -> void:
	# tier headings
	var f := SD2UI.font("caps")
	for t in _tech:
		var n: TechNode = _nodes.get(str(t.get("id", "")))
		if n == null:
			continue
		for r in t.get("requires", []):
			var from: TechNode = _nodes.get(str(r))
			if from == null:
				continue
			var done := str(from.tech.get("state", "")) == "done"
			var c := Color(SD2UI.GREEN, 0.75) if done else Color(SD2UI.MUTE, 0.4)
			if str(t.get("id", "")) == selected or str(r) == selected:
				c = Color(1, 1, 1, 0.9)
			var a := from.position + Vector2(NODE.x, NODE.y * 0.5)
			var b := n.position + Vector2(0, NODE.y * 0.5)
			if b.x < a.x:          # a prerequisite in a later column: come in from above
				a = from.position + Vector2(NODE.x * 0.5, NODE.y if b.y > a.y else 0.0)
				b = n.position + Vector2(NODE.x * 0.5, 0.0 if b.y > a.y else NODE.y)
				_canvas.draw_polyline(PackedVector2Array([a, Vector2(a.x, (a.y + b.y) * 0.5), Vector2(b.x, (a.y + b.y) * 0.5), b]), c, 2.0, true)
			else:
				var mx := a.x + (b.x - a.x) * 0.5
				if absf(b.x - a.x) > NODE.x:      # skips a column: bend close to the target
					mx = b.x - GAP.x * 0.5
				_canvas.draw_polyline(PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, b.y), b]), c, 2.0, true)
			_canvas.draw_circle(b, 3.0, c)
	if f == null:
		return


func _node_pressed(id: String) -> void:
	if selected == id:
		_act()        # a second click on the chosen project starts it
	else:
		selected = id
	_t = 0.0


## Start, queue or cancel the chosen project, whichever fits its state.
func _act() -> void:
	var t := bridge.tech_by_id(selected)
	match str(t.get("state", "")):
		"available":
			if not bridge.short_of(t.get("cost", {})).is_empty() and not bool(_state.get("queue_when_short", false)):
				SD2UI.sound("ui_deny", 0.6)
				bridge.push_alert("no_funds", "Not enough resources for %s" % str(t.get("name", "")), "warn")
				return
			bridge.send("research", {"id": selected})
		"active", "queued":
			bridge.send("research_cancel", {"id": selected})
		_:
			SD2UI.sound("ui_deny", 0.6)
	_t = 0.0


func research(id: String) -> void:
	selected = id
	_act()


func _refresh_slots() -> void:
	var active: Array = _state.get("active", [])
	var queue: Array = _state.get("queue", [])
	var slots := int(_state.get("slots", 1))
	var sig := str(active) + str(queue) + str(slots)
	if sig != _slots_sig:
		_slots_sig = sig
		SD2UI.clear(_slots_box)
		_slot_bars.clear()
		_slots_box.add_child(SD2UI.caption("Labs  %d / %d" % [active.size(), slots], SD2UI.DIM))
		for i in maxi(slots, active.size()):
			var chip := SD2UI.panel("Soft")
			chip.custom_minimum_size = Vector2(250, 0)
			var row := SD2UI.hbox(8)
			chip.add_child(row)
			if i < active.size():
				var t := bridge.tech_by_id(str(active[i]))
				row.add_child(SD2IconRect.new(str(t.get("icon", "science")), 26, SD2UI.VIOLET))
				var c := SD2UI.vbox(3)
				c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var nm := SD2UI.label(str(t.get("name", active[i])), SD2UI.SIZE_SMALL + 1, SD2UI.INK, "label")
				nm.clip_text = true
				c.add_child(nm)
				var bar := SD2Bar.new(5.0, SD2UI.VIOLET)
				c.add_child(bar)
				row.add_child(c)
				var time := SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.DIM)
				row.add_child(time)
				_slot_bars[str(active[i])] = [bar, time]
				var id := str(active[i])
				chip.mouse_filter = Control.MOUSE_FILTER_STOP
				chip.gui_input.connect(func(ev):
					if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
						selected = id
						_t = 0.0)
			else:
				row.add_child(SD2IconRect.new("science", 26, SD2UI.FAINT))
				row.add_child(SD2UI.label("Idle lab", SD2UI.SIZE_SMALL + 1, SD2UI.AMBER, "label"))
			_slots_box.add_child(chip)
		if not queue.is_empty():
			_slots_box.add_child(VSeparator.new())
			_slots_box.add_child(SD2UI.caption("Next", SD2UI.MUTE))
			for i in queue.size():
				var t := bridge.tech_by_id(str(queue[i]))
				var qb := SD2UI.button("%d  %s" % [i + 1, str(t.get("name", queue[i]))], Callable(), "FlatButton")
				var id := str(queue[i])
				qb.pressed.connect(func():
					selected = id
					_t = 0.0)
				SD2Tooltip.attach(qb, {"title": t.get("name", ""), "body": "Queued. Select it to cancel or move it."})
				_slots_box.add_child(qb)
		_slots_box.add_child(SD2UI.spacer())
		var done := 0
		for t in _tech:
			if str(t.get("state", "")) == "done":
				done += 1
		_slots_box.add_child(SD2UI.number("%d / %d researched" % [done, _tech.size()], SD2UI.SIZE_SMALL + 1, SD2UI.DIM))
	for id in _slot_bars:
		var t := bridge.tech_by_id(id)
		var p := float(t.get("progress", 0.0))
		(_slot_bars[id][0] as SD2Bar).value = p
		(_slot_bars[id][1] as Label).text = SD2UI.clock((1.0 - p) * float(t.get("time", 0.0)))


func _refresh_detail() -> void:
	var t := bridge.tech_by_id(selected)
	var state := str(t.get("state", ""))
	var short: Array = bridge.short_of(t.get("cost", {}))
	var sig := selected + state + str(short) + str(t.get("reason", ""))
	for r in t.get("requires", []):
		sig += str(bridge.tech_by_id(str(r)).get("state", ""))
	if sig != _detail_sig:
		_detail_sig = sig
		SD2UI.clear(_detail)
		if t.is_empty():
			_detail.add_child(SD2UI.para("Choose a project on the tree.", SD2UI.SIZE_BODY, SD2UI.MUTE))
		else:
			var head := SD2UI.hbox(12)
			head.add_child(SD2IconRect.new(str(t.get("icon", "science")), 48, state_color(state)))
			var hc := SD2UI.vbox(2)
			hc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nm := SD2UI.heading(str(t.get("name", "")), SD2UI.SIZE_HEAD - 3)
			nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hc.add_child(nm)
			var branch := str(t.get("branch", "")).capitalize()
			for b in _state.get("branches", []):
				if str(b.get("id", "")) == str(t.get("branch", "")):
					branch = str(b.get("name", branch))
			hc.add_child(SD2UI.caption("%s  /  Tier %d" % [branch, int(t.get("tier", 1))], SD2UI.CYAN, SD2UI.SIZE_TINY))
			head.add_child(hc)
			_detail.add_child(head)
			_detail.add_child(SD2Tooltip.cost_row(bridge, t.get("cost", {}), float(t.get("time", 0.0)), 0, SD2UI.SIZE_BODY))
			_detail.add_child(SD2UI.para(str(t.get("desc", "")), SD2UI.SIZE_SMALL + 2, SD2UI.DIM))
			if not t.get("unlocks", []).is_empty():
				_detail.add_child(SD2UI.caption("Unlocks", SD2UI.MUTE, SD2UI.SIZE_TINY))
				for u in t["unlocks"]:
					var r := SD2UI.hbox(6)
					r.add_child(SD2IconRect.new("forward", 14, SD2UI.GREEN))
					r.add_child(SD2UI.para(str(u), SD2UI.SIZE_SMALL + 2, SD2UI.INK))
					_detail.add_child(r)
			if not t.get("requires", []).is_empty():
				_detail.add_child(SD2UI.caption("Requires", SD2UI.MUTE, SD2UI.SIZE_TINY))
				for req in t["requires"]:
					var rt := bridge.tech_by_id(str(req))
					var ok := str(rt.get("state", "")) == "done"
					var rb := SD2UI.button(str(rt.get("name", req)), Callable(), "FlatButton")
					rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
					rb.icon = null
					rb.add_theme_color_override("font_color", SD2UI.GREEN if ok else SD2UI.AMBER)
					var rid := str(req)
					rb.pressed.connect(func():
						selected = rid
						_t = 0.0)
					var r := SD2UI.hbox(6)
					r.add_child(SD2IconRect.new("check" if ok else "lock", 14, SD2UI.GREEN if ok else SD2UI.AMBER))
					r.add_child(rb)
					_detail.add_child(r)
			if state == "available" and not short.is_empty():
				var names := short.map(func(k): return str(bridge.resource_info(k).get("name", k)).to_lower())
				var w := SD2UI.hbox(6)
				w.add_child(SD2IconRect.new("warn", 16, SD2UI.RED))
				var waits := bool(_state.get("queue_when_short", false))
				w.add_child(SD2UI.para("Not enough %s%s" % [", ".join(names), ". It starts when the bank covers it." if waits else ""], SD2UI.SIZE_SMALL + 1, SD2UI.AMBER if waits else SD2UI.RED))
				_detail.add_child(w)
			if state == "locked" and not str(t.get("reason", "")).is_empty():
				var w := SD2UI.hbox(6)
				w.add_child(SD2IconRect.new("lock", 16, SD2UI.AMBER))
				w.add_child(SD2UI.para(str(t["reason"]), SD2UI.SIZE_SMALL + 1, SD2UI.AMBER))
				_detail.add_child(w)
	match state:
		"available":
			var free: bool = _state.get("active", []).size() < int(_state.get("slots", 1))
			_action.text = "RESEARCH" if free else "ADD TO QUEUE"
			_action.disabled = false
		"active":
			_action.text = "CANCEL RESEARCH"
			_action.disabled = false
		"queued":
			_action.text = "REMOVE FROM QUEUE"
			_action.disabled = false
		"done":
			_action.text = "RESEARCHED"
			_action.disabled = true
		_:
			_action.text = "LOCKED"
			_action.disabled = true


func handle_key(ev: InputEvent) -> bool:
	if SD2Keys.pressed(ev, "sd2_research"):
		close()
		return true
	return false


func find_target(id: String) -> Control:
	if id.begins_with("tech:"):
		return _nodes.get(id.trim_prefix("tech:"))
	match id:
		"action": return _action
		"labs": return _slots_box
		"tree": return _canvas
	return null
