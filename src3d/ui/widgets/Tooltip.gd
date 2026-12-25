## SD2Tooltip -- the rich tooltip every SD2 screen shares.
##
## Any Control can carry a tip: SD2Tooltip.attach(control, tip), where tip
## is a Dictionary or a Callable that returns one (asked each time the tip
## opens, so costs and reasons are current).  One SD2Tooltip node per
## screen layer watches the mouse (or, on a gamepad, the focused control)
## and shows the tip beside it.
##
## Tip fields, all optional:
##   title, subtitle, key (action name), body, cost {res: amount}, time (s),
##   supply, stats [[label, value]], notes [{text, color}], warn (text)
class_name SD2Tooltip
extends PanelContainer

const META := "sd2_tip"
const WIDTH := 360.0

var bridge: SD2UIBridge = null
var _target: Control = null
var _rest := 0.0
var _shown: Control = null
var _box: VBoxContainer
var anchor_above: Control = null     # when set, tips for children of `anchor_scope` sit above this control
var anchor_scope: Control = null


static func attach(c: Control, tip: Variant) -> void:
	c.set_meta(META, tip)
	c.tooltip_text = ""


func _init(b: SD2UIBridge = null) -> void:
	bridge = b
	theme_type_variation = "Solid"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0)
	_box = SD2UI.vbox(6)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", _style())


func _style() -> StyleBoxFlat:
	var sb := SD2UI.glass(true, 6, 12.0)
	sb.border_color = SD2UI.EDGE_STRONG
	sb.border_width_top = 2
	return sb


static func find_tip(c: Control) -> Control:
	var n: Node = c
	while n != null and n is Control:
		if n.has_meta(META):
			return n
		n = n.get_parent()
	return null


func _process(delta: float) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var over: Control = null
	if SD2KeyCap.pad_mode:
		over = vp.gui_get_focus_owner()
	else:
		over = vp.gui_get_hovered_control()
	var tipped := find_tip(over) if over != null else null
	if tipped != null and not tipped.is_visible_in_tree():
		tipped = null
	if tipped != _target:
		_target = tipped
		_rest = 0.0
		if tipped == null:
			_hide()
		elif _shown != null:
			_show(tipped)        # already open: follow the mouse to the next button at once
	elif tipped != null and _shown == null:
		_rest += delta
		if _rest >= float(SD2Settings.get_value("tooltip_delay")):
			_show(tipped)
	if _shown != null:
		if not is_instance_valid(_shown) or not _shown.is_visible_in_tree():
			_hide()
		else:
			_place()


func _hide() -> void:
	_shown = null
	visible = false


func _show(c: Control) -> void:
	var tip: Variant = c.get_meta(META)
	if tip is Callable:
		tip = tip.call() if tip.is_valid() else {}
	if not tip is Dictionary or tip.is_empty():
		_hide()
		return
	_shown = c
	fill(tip)
	visible = true
	reset_size()
	_place()


## Build the tooltip's contents from a tip.
func fill(tip: Dictionary) -> void:
	SD2UI.clear(_box)
	var head := SD2UI.hbox(8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := SD2UI.label(str(tip.get("title", "")), SD2UI.SIZE_LABEL, SD2UI.INK, "label")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(title)
	if not str(tip.get("key", "")).is_empty():
		head.add_child(SD2KeyCap.new(str(tip["key"]), 14))
	_box.add_child(head)
	if not str(tip.get("subtitle", "")).is_empty():
		_box.add_child(SD2UI.caption(str(tip["subtitle"]), SD2UI.CYAN, SD2UI.SIZE_TINY))
	var cost: Dictionary = tip.get("cost", {})
	if not cost.is_empty() or tip.has("time") or tip.has("supply"):
		_box.add_child(cost_row(bridge, cost, float(tip.get("time", 0.0)), int(tip.get("supply", 0))))
	if not str(tip.get("body", "")).is_empty():
		_box.add_child(SD2UI.para(str(tip["body"]), SD2UI.SIZE_SMALL + 1, SD2UI.DIM))
	var stats: Array = tip.get("stats", [])
	if not stats.is_empty():
		var g := SD2UI.grid(4, 6)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for s in stats:
			g.add_child(SD2UI.label(str(s[0]), SD2UI.SIZE_SMALL, SD2UI.MUTE))
			var v := SD2UI.number(str(s[1]), SD2UI.SIZE_SMALL + 1, SD2UI.INK)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(v)
		_box.add_child(g)
	for n in tip.get("notes", []):
		_box.add_child(SD2UI.para(str(n.get("text", "")), SD2UI.SIZE_SMALL, n.get("color", SD2UI.DIM)))
	if not str(tip.get("warn", "")).is_empty():
		var w := SD2UI.hbox(6)
		w.add_child(SD2IconRect.new("warn", 16, SD2UI.RED))
		w.add_child(SD2UI.para(str(tip["warn"]), SD2UI.SIZE_SMALL + 1, SD2UI.RED))
		_box.add_child(w)


## A row of cost chips: each resource with its icon, red when short, then
## build time and supply.
static func cost_row(b: SD2UIBridge, cost: Dictionary, time: float = 0.0, supply: int = 0, size_px: int = SD2UI.SIZE_SMALL + 1) -> HBoxContainer:
	var row := SD2UI.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var short: Array = b.short_of(cost) if b != null else []
	for k in cost:
		if float(cost[k]) <= 0.0:
			continue
		var info: Dictionary = b.resource_info(k) if b != null else {"icon": k, "color": SD2UI.INK}
		var chip := SD2UI.hbox(4)
		chip.add_child(SD2IconRect.new(str(info.get("icon", k)), size_px + 2, info.get("color", SD2UI.INK)))
		chip.add_child(SD2UI.number(SD2UI.amount(float(cost[k])), size_px, SD2UI.RED if short.has(k) else SD2UI.INK))
		row.add_child(chip)
	if time > 0.0:
		var chip := SD2UI.hbox(4)
		chip.add_child(SD2IconRect.new("time", size_px + 2, SD2UI.MUTE))
		chip.add_child(SD2UI.number(SD2UI.clock(time), size_px, SD2UI.DIM))
		row.add_child(chip)
	if supply > 0:
		var chip := SD2UI.hbox(4)
		chip.add_child(SD2IconRect.new("supply", size_px + 2, SD2UI.MUTE))
		chip.add_child(SD2UI.number(str(supply), size_px, SD2UI.DIM))
		row.add_child(chip)
	return row


func _place() -> void:
	var vp := get_viewport_rect().size
	var parent := get_parent() as Control
	var s := 1.0
	if parent != null:
		vp = parent.size
		s = parent.get_global_transform().get_scale().x
	var r := _shown.get_global_rect()
	r.position /= s
	r.size /= s
	var sz := size
	var pos := Vector2.ZERO
	if anchor_above != null and anchor_scope != null and anchor_scope.is_ancestor_of(_shown):
		var a := anchor_above.get_global_rect()
		pos = Vector2(a.position.x / s + a.size.x / s - sz.x, a.position.y / s - sz.y - 10.0)
	elif r.position.y - sz.y - 10.0 >= 4.0 and r.get_center().y > vp.y * 0.55:
		pos = Vector2(r.get_center().x - sz.x * 0.5, r.position.y - sz.y - 10.0)     # above
	elif r.end.y + sz.y + 10.0 <= vp.y - 4.0 and r.size.x < vp.x * 0.5:
		pos = Vector2(r.get_center().x - sz.x * 0.5, r.end.y + 10.0)                 # below
	elif r.end.x + sz.x + 12.0 <= vp.x:
		pos = Vector2(r.end.x + 12.0, r.position.y)                                  # right
	else:
		pos = Vector2(r.position.x - sz.x - 12.0, r.position.y)                      # left
	pos.x = clampf(pos.x, 6.0, maxf(vp.x - sz.x - 6.0, 6.0))
	pos.y = clampf(pos.y, 6.0, maxf(vp.y - sz.y - 6.0, 6.0))
	position = pos.round()


## The tip for a ship type: what the build grid and the codex show.
static func type_tip(b: SD2UIBridge, type: String, option: Dictionary = {}) -> Dictionary:
	var t := b.unit_type(type)
	if t.is_empty():
		return {}
	var stats := []
	if float(t.get("hp", 0)) > 0:
		stats.append(["Hull", SD2UI.amount(float(t["hp"]))])
	if float(t.get("shield", 0)) > 0:
		stats.append(["Shield", SD2UI.amount(float(t["shield"]))])
	if float(t.get("dps", 0)) > 0:
		stats.append(["Damage", "%s /s" % SD2UI.amount(float(t["dps"]))])
	if float(t.get("range", 0)) > 0:
		stats.append(["Range", SD2UI.amount(float(t["range"]))])
	if float(t.get("speed", 0)) > 0:
		stats.append(["Speed", SD2UI.amount(float(t["speed"]))])
	if not str(t.get("armor", "")).is_empty():
		stats.append(["Armour", str(t["armor"])])
	var notes := []
	if not t.get("strong", []).is_empty():
		notes.append({"text": "Strong against: " + ", ".join(t["strong"]), "color": SD2UI.GREEN})
	if not t.get("weak", []).is_empty():
		notes.append({"text": "Weak against: " + ", ".join(t["weak"]), "color": SD2UI.AMBER})
	var limit := int(option.get("limit", t.get("limit", 0)))
	if limit > 0:
		notes.append({"text": "Fleet limit: %d of %d" % [int(option.get("count", 0)), limit], "color": SD2UI.MUTE})
	var warn := ""
	if not option.is_empty() and not option.get("ok", true):
		warn = str(option.get("reason", "Not available"))
	elif not b.short_of(t.get("cost", {})).is_empty():
		warn = "Not enough " + ", ".join(b.short_of(t.get("cost", {})).map(func(k): return str(b.resource_info(k).get("name", k)).to_lower()))
	return {"title": t.get("name", type), "subtitle": "%s  /  %s" % [t.get("class", ""), t.get("role", "")], "body": t.get("desc", ""),
		"cost": t.get("cost", {}), "time": float(t.get("time", 0)), "supply": int(t.get("supply", 0)), "stats": stats, "notes": notes, "warn": warn}
