## The Endless Drift chart: pick the next sector, see the fleet, take perks.
## A plain, self-contained screen so the mode works without the UI module;
## the UI thread may restyle it or replace it (Game.drift.open is the only
## entry point).
class_name SD2DriftScreen
extends CanvasLayer

const KIND_COLORS := {"battle": Color(1.0, 0.45, 0.35), "field": Color(0.95, 0.8, 0.4),
	"ambush": Color(0.8, 0.5, 1.0), "outpost": Color(1.0, 0.3, 0.3), "derelict": Color(0.6, 0.85, 1.0),
	"haven": Color(0.4, 1.0, 0.65), "boss": Color(1.0, 0.2, 0.45), "start": Color(0.6, 0.7, 0.8)}

var drift: SD2Drift
var _root: Control
var _selected := -1
var _hover := -1
var _jump: Button
var _abandon: Button
var _back: Button
var _perk_box: VBoxContainer
var _title_font: Font
var _font: Font
var _t := 0.0
var _abandon_armed := false
var _stars: Array = []


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_title_font = load("res://assets/fonts/Orbitron.ttf") if ResourceLoader.exists("res://assets/fonts/Orbitron.ttf") else ThemeDB.fallback_font
	_font = load("res://assets/fonts/Rajdhani-SemiBold.ttf") if ResourceLoader.exists("res://assets/fonts/Rajdhani-SemiBold.ttf") else ThemeDB.fallback_font
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.draw.connect(_draw_chart)
	_root.gui_input.connect(_on_input)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 260:
		_stars.append([rng.randf(), rng.randf(), rng.randf_range(0.5, 1.8), rng.randf_range(0.25, 1.0)])
	_jump = _button("JUMP", Color(0.35, 0.9, 1.0))
	_jump.pressed.connect(_on_jump)
	_abandon = _button("Abandon run", Color(1.0, 0.5, 0.45))
	_abandon.pressed.connect(_on_abandon)
	_back = _button("Back", Color(0.8, 0.85, 0.9))
	_back.pressed.connect(func(): drift.close_screen())
	_perk_box = VBoxContainer.new()
	_perk_box.add_theme_constant_override("separation", 14)
	_root.add_child(_perk_box)
	drift.run_changed.connect(_refresh)
	_refresh()


func _button(text: String, c: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", c)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.14, 0.9)
	sb.border_color = Color(c.r, c.g, c.b, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", sb)
	var hv := sb.duplicate()
	hv.bg_color = Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.95)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	var ds := sb.duplicate()
	ds.border_color = Color(0.3, 0.3, 0.35, 0.5)
	b.add_theme_stylebox_override("disabled", ds)
	_root.add_child(b)
	return b


func _process(delta: float) -> void:
	_t += delta
	var sz := _root.size
	_jump.position = Vector2(sz.x * 0.5 - _jump.size.x * 0.5, sz.y - 110.0)
	_abandon.position = Vector2(sz.x - _abandon.size.x - 40.0, sz.y - 90.0)
	_back.position = Vector2(40.0, sz.y - 90.0)
	_perk_box.position = Vector2(sz.x * 0.5 - 330.0, sz.y * 0.5 - 150.0)
	_perk_box.custom_minimum_size = Vector2(660, 0)
	_root.queue_redraw()


func _refresh() -> void:
	if drift == null or not drift.has_run():
		return
	_selected = -1
	var ch := drift.choices()
	if ch.size() == 1:
		_selected = int(ch[0]["id"])
	for c in _perk_box.get_children():
		c.queue_free()
	for id in drift.pending_perks:
		var p: Dictionary = SD2Drift.PERKS[id]
		var b := _button("%s\n%s" % [p["name"], p["desc"]], Color(0.5, 1.0, 0.7))
		_root.remove_child(b)
		b.add_theme_font_size_override("font_size", 24)
		b.custom_minimum_size = Vector2(660, 84)
		b.pressed.connect(func(): drift.take_perk(id))
		_perk_box.add_child(b)
	_update_buttons()


func _update_buttons() -> void:
	var choosing := not drift.pending_perks.is_empty()
	_jump.visible = not choosing
	_jump.disabled = _selected < 0
	if _selected >= 0:
		var n := drift.node(_selected)
		_jump.text = ("RETURN TO SECTOR" if int(n["id"]) == int(drift.run["at"]) else "JUMP: %s" % SD2Drift.KINDS[n["kind"]]["name"].to_upper())
	else:
		_jump.text = "CHOOSE A SECTOR"
	_abandon.text = "Click again to abandon" if _abandon_armed else "Abandon run"


func _node_pos(n: Dictionary) -> Vector2:
	var sz := _root.size
	var depths := float(SD2Drift.DEPTHS + 1)
	var x := lerpf(sz.x * 0.21, sz.x * 0.95, float(n["depth"]) / depths)
	var y := sz.y * 0.45 + float(n["row"]) * 170.0 + sin(float(n["depth"]) * 1.7 + float(n["row"])) * 34.0
	return Vector2(x, y)


func _is_choice(id: int) -> bool:
	for c in drift.choices():
		if int(c["id"]) == id:
			return true
	return false


func _on_input(ev: InputEvent) -> void:
	if not drift.pending_perks.is_empty():
		return
	if ev is InputEventMouseMotion:
		_hover = _node_at(ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := _node_at(ev.position)
		_abandon_armed = false
		if id >= 0 and _is_choice(id):
			if _selected == id and ev.double_click:
				_on_jump()
				return
			_selected = id
		_update_buttons()


func _node_at(p: Vector2) -> int:
	for n in drift.run.get("nodes", []):
		if _node_pos(n).distance_to(p) < 36.0:
			return int(n["id"])
	return -1


func _on_jump() -> void:
	if _selected >= 0:
		drift.travel(_selected)


func _on_abandon() -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_update_buttons()
		return
	drift.abandon()
	drift.close_screen()


func _draw_chart() -> void:
	var c := _root
	var sz := c.size
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.012, 0.02, 0.045))
	for s in _stars:
		var tw: float = 0.7 + 0.3 * sin(_t * (0.5 + s[3]) + s[0] * 40.0)
		c.draw_circle(Vector2(s[0] * sz.x, s[1] * sz.y), s[2], Color(0.75, 0.85, 1.0, 0.55 * s[3] * tw))
	if drift == null or not drift.has_run():
		return
	var run := drift.run
	c.draw_string(_title_font, Vector2(48, 78), "THE ENDLESS DRIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(0.75, 0.92, 1.0))
	var cur := drift.current()
	var sub := "Sector %d of %d" % [int(cur["depth"]), SD2Drift.DEPTHS + 1]
	if int(run.get("loop", 0)) > 0:
		var lp := mini(int(run["loop"]), 6)
		sub += "   Loop %d (hostiles +%d%% hull, +%d%% guns)" % [int(run["loop"]) + 1, 15 * lp, 10 * lp]
	sub += "   Sectors cleared %d   Best %d" % [int(run.get("sectors", 0)), int(Game.records.get("drift_best", 0))]
	c.draw_string(_font, Vector2(50, 118), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.55, 0.7, 0.85))
	# links
	var nodes: Array = run["nodes"]
	var at := int(run["at"])
	for n in nodes:
		var a := _node_pos(n)
		for l in n["links"]:
			var m: Dictionary = nodes[int(l)]
			var b := _node_pos(m)
			var live := int(n["id"]) == at and bool(cur.get("done", true))
			var col := Color(0.25, 0.4, 0.55, 0.35)
			if live:
				col = Color(0.4, 0.9, 1.0, 0.55 + 0.25 * sin(_t * 3.0))
			elif bool(n.get("done", false)) and bool(m.get("done", false)):
				col = Color(0.4, 0.75, 0.6, 0.6)
			c.draw_line(a, b, col, 2.0 if live else 1.2, true)
	# nodes
	for n in nodes:
		var p := _node_pos(n)
		var id := int(n["id"])
		var kind: String = n["kind"]
		var col: Color = KIND_COLORS.get(kind, Color.WHITE)
		var choice := _is_choice(id)
		var done := bool(n.get("done", false))
		var r := 27.0
		if not choice and not done and id != at:
			col = Color(col.r, col.g, col.b, 0.45)
		c.draw_circle(p, r + 3.0, Color(0.02, 0.04, 0.08))
		c.draw_arc(p, r, 0, TAU, 40, col, 2.5, true)
		if done:
			c.draw_circle(p, r - 5.0, Color(col.r, col.g, col.b, 0.25))
		if choice:
			c.draw_arc(p, r + 7.0 + 3.0 * sin(_t * 4.0), 0, TAU, 40, Color(col.r, col.g, col.b, 0.5), 1.5, true)
		if id == _selected:
			c.draw_arc(p, r + 13.0, 0, TAU, 48, Color(1, 1, 1, 0.9), 2.0, true)
		if id == at:
			# your fleet marker
			var tri := PackedVector2Array([p + Vector2(0, -r - 20), p + Vector2(-9, -r - 34), p + Vector2(9, -r - 34)])
			c.draw_colored_polygon(tri, Color(0.4, 0.9, 1.0))
		var icon: String = SD2Drift.KINDS.get(kind, {"icon": ">"})["icon"]
		var isz := _title_font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		c.draw_string(_title_font, p + Vector2(-isz.x * 0.5, 9), icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
		if choice or id == at:
			var nm: String = "YOU ARE HERE" if id == at else str(SD2Drift.KINDS[kind]["name"])
			var ns := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
			c.draw_string(_font, p + Vector2(-ns.x * 0.5, r + 30.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(col.r, col.g, col.b, 0.95))
	_draw_legend(c, sz)
	# the sector under the cursor (or the chosen one)
	var show := _hover if _hover >= 0 else _selected
	if show >= 0 and nodes[show]["kind"] != "start":
		var n2: Dictionary = nodes[show]
		var k: Dictionary = SD2Drift.KINDS[n2["kind"]]
		var box := Rect2(sz.x * 0.5 - 430.0, sz.y - 270.0, 860.0, 132.0)
		c.draw_rect(box, Color(0.03, 0.06, 0.11, 0.92))
		c.draw_rect(box, Color(0.3, 0.55, 0.75, 0.6), false, 1.5)
		var kc: Color = KIND_COLORS.get(n2["kind"], Color.WHITE)
		c.draw_string(_title_font, box.position + Vector2(24, 42), str(k["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, kc)
		c.draw_string(_font, box.position + Vector2(24, 78), k["desc"], HORIZONTAL_ALIGNMENT_LEFT, 812, 25, Color(0.8, 0.88, 0.95))
		if n2["kind"] != "haven":
			var threat := int(clampf(drift.threat_budget(n2) / 1300.0, 1.0, 10.0))
			c.draw_string(_font, box.position + Vector2(24, 112), "Threat " + "|".repeat(threat), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.5, 0.4))
	# the fleet and the perks, down the left side
	var y := 190.0
	c.draw_string(_title_font, Vector2(50, y), "FLEET", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.5, 0.85, 1.0))
	y += 36.0
	var bank := "%d RU" % int(run.get("ru", 0.0))
	if float(run.get("ru", 0.0)) >= SD2Drift.HOLD:
		bank += "  (holds full)"
	c.draw_string(_font, Vector2(50, y), bank, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.95, 0.85, 0.5))
	y += 34.0
	var counts := {}
	var hurt := 0
	for item in run.get("fleet", []):
		var nm: String = drift.ship_name(str(item["def"]))
		counts[nm] = int(counts.get(nm, 0)) + 1
		if float(item.get("hp", 1.0)) < 0.6:
			hurt += 1
	for nm in counts:
		c.draw_string(_font, Vector2(50, y), "%d  %s" % [counts[nm], nm], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.88, 0.95))
		y += 28.0
	if hurt > 0:
		c.draw_string(_font, Vector2(50, y), "%d badly damaged" % hurt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.55, 0.4))
		y += 28.0
	var perks: Dictionary = run.get("perks", {})
	if not perks.is_empty():
		y += 16.0
		c.draw_string(_title_font, Vector2(50, y), "IMPROVEMENTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.5, 1.0, 0.7))
		y += 36.0
		for id in perks:
			var pn: String = SD2Drift.PERKS[id]["name"]
			var cnt := int(perks[id])
			c.draw_string(_font, Vector2(50, y), pn + ("  x%d" % cnt if cnt > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.8, 0.95, 0.85))
			y += 28.0
	if not drift.pending_perks.is_empty():
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0.01, 0.03, 0.72))
		var head := "CHOOSE AN IMPROVEMENT"
		var hs := _title_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
		c.draw_string(_title_font, Vector2(sz.x * 0.5 - hs.x * 0.5, sz.y * 0.5 - 190.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.6, 1.0, 0.75))


## What each chart symbol means, in one row under the buttons.
func _draw_legend(c: Control, sz: Vector2) -> void:
	var total := 0.0
	var widths: Array = []
	for kind in SD2Drift.KINDS:
		var w := 34.0 + _font.get_string_size(str(SD2Drift.KINDS[kind]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30.0
		widths.append(w)
		total += w
	var k := clampf((sz.x - 420.0) / maxf(total, 1.0), 0.55, 1.0)
	var x := sz.x * 0.5 - total * k * 0.5
	var y := sz.y - 24.0
	var i := 0
	for kind in SD2Drift.KINDS:
		var col: Color = KIND_COLORS.get(kind, Color.WHITE)
		var dim := Color(col.r, col.g, col.b, 0.8)
		var at := Vector2(x + 12.0 * k, y - 6.0 * k)
		c.draw_arc(at, 11.0 * k, 0, TAU, 24, dim, 1.5, true)
		var icon: String = SD2Drift.KINDS[kind]["icon"]
		var fs := int(15.0 * k)
		var isz := _title_font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		c.draw_string(_title_font, at + Vector2(-isz.x * 0.5, 5.0 * k), icon, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dim)
		c.draw_string(_font, Vector2(x + 34.0 * k, y), str(SD2Drift.KINDS[kind]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * k), Color(0.6, 0.72, 0.84))
		x += widths[i] * k
		i += 1

