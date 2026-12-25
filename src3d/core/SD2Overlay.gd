## SD2Overlay -- the tactical marks drawn over the 3D view: selection
## brackets, hull bars, the box-select rectangle, order lines, and in
## sensors view a blip for everything you can see.  Panels and buttons are
## the UI module's; this layer is only marks tied to things in space.
class_name SD2Overlay
extends Control

var input: SD2Input
var camera: SD2Camera
var world: SD2World
## The UI module may restyle these.
var color_select := Color(0.45, 1.0, 0.6)
var color_enemy := Color(1.0, 0.35, 0.3)
var show_order_lines := true
var show_all_bars := false
var show_pings := true
## Tactical glyphs on ships too small to see (the UI can switch them off).
var show_icons := true
## Each: {pos: Vector3, t: seconds left, color}
var pings: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	Bus.order_issued.connect(_on_order)
	Bus.notify.connect(_on_notify)
	Bus.hyperspace_out.connect(func(_u, from, _dest): ping(from, Color(0.6, 0.8, 1.0), 1.2))
	Bus.hyperspace_in.connect(func(u, at):
		if u.seen:
			ping(at, Color(0.6, 0.8, 1.0), 1.2))


func _on_order(units: Array, order: Dictionary) -> void:
	if units.is_empty() or not SD2Unit.ok(units[0]) or units[0].team_id != Game.player_team_id:
		return
	var pc := _order_point(order)
	if pc[0] != null:
		var c: Color = pc[1]
		c.a = 1.0
		ping(pc[0], c)


func _on_notify(_text, kind, pos) -> void:
	if pos is Vector3 and (kind == "bad" or kind == "warn"):
		ping(pos, Color(1.0, 0.3, 0.2), 2.5)


## A ring that closes on a point in space: "the order went here".
func ping(at: Vector3, c: Color, secs := 0.7) -> void:
	pings.append({"pos": at, "t": secs, "full": secs, "color": c})
	if pings.size() > 24:
		pings.pop_front()


func _process(delta: float) -> void:
	var i := pings.size() - 1
	while i >= 0:
		pings[i]["t"] -= delta
		if pings[i]["t"] <= 0.0:
			pings.remove_at(i)
		i -= 1
	queue_redraw()


func _px(world_r: float, at: Vector3) -> float:
	var d := camera.global_position.distance_to(at)
	return world_r / maxf(d * tan(deg_to_rad(camera.fov) * 0.5), 0.001) * size.y * 0.5


func _draw() -> void:
	if world == null or camera == null or input == null or not is_instance_valid(world):
		return
	var pid := Game.player_team_id
	var sensors := camera.sensors
	if sensors:
		_draw_sensors(pid)
	for u in world.units:
		if not u.seen or camera.is_position_behind(u.pos):
			continue
		var p := camera.unproject_position(u.pos)
		if p.x < -50 or p.y < -50 or p.x > size.x + 50 or p.y > size.y + 50:
			continue
		var true_r := _px(u.radius, u.pos)
		var r := maxf(true_r, 9.0)
		var hostile := world.hostile(u.team_id, pid)
		if show_icons and not sensors and true_r < 6.0 and not u.in_hyperspace:
			var ic: Color = world.teams[u.team_id].color
			ic.a = clampf((6.0 - true_r) / 2.5, 0.0, 0.85)
			_glyph(p, u.klass, ic, 0.85)
		if u.selected:
			_brackets(p, r + 4.0, color_enemy if hostile else color_select)
		elif u == input.hover:
			_brackets(p, r + 4.0, Color(1, 1, 1, 0.45))
		if u.selected or show_all_bars or (u.hp < u.max_hp and world.time - u.last_hit_time < 6.0 and r > 5.0):
			var w := clampf(r * 2.0, 22.0, 120.0)
			var f := clampf(u.hp / u.max_hp, 0.0, 1.0)
			var at := p + Vector2(-w * 0.5, -r - 11.0)
			draw_rect(Rect2(at, Vector2(w, 3.0)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(at, Vector2(w * f, 3.0)), Color(1.0 - f, 0.25 + f * 0.75, 0.2))
			if not u.build_queue.is_empty():
				draw_rect(Rect2(at + Vector2(0, 5), Vector2(w * u.build_fraction(), 2.0)), Color(0.4, 0.8, 1.0))
		if u.rank > 0 and r > 6.0 and (u.selected or not hostile):
			for i in u.rank:
				var pp := p + Vector2(-r + i * 6.0, r + 5.0)
				draw_colored_polygon(PackedVector2Array([pp + Vector2(0, 4), pp + Vector2(2.5, 0), pp + Vector2(5, 4)]), Color(1.0, 0.85, 0.3))
		if u.selected and u.group >= 0 and r > 4.0:
			draw_string(ThemeDB.fallback_font, p + Vector2(r + 6.0, -r), str(u.group), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color_select)
		if show_order_lines and u.selected and not hostile and not u.orders.is_empty():
			_order_line(u, p)
	if show_pings:
		for pg in pings:
			if camera.is_position_behind(pg["pos"]):
				continue
			var q := camera.unproject_position(pg["pos"])
			var f: float = clampf(float(pg["t"]) / float(pg["full"]), 0.0, 1.0)
			var pc: Color = pg["color"]
			pc.a = f
			draw_arc(q, 6.0 + 26.0 * f, 0, TAU, 28, pc, 2.0)
			draw_arc(q, 3.0, 0, TAU, 12, pc, 2.0)
	_draw_hint(pid)
	if input.box_active:
		var rect := Rect2(input.box_from, input.box_to - input.box_from).abs()
		draw_rect(rect, Color(0.4, 1.0, 0.6, 0.08))
		draw_rect(rect, Color(0.4, 1.0, 0.6, 0.9), false, 1.5)
	if input.mode != "" and input.mode != "move":
		var m := get_local_mouse_position()
		var c := Color(1.0, 0.4, 0.3) if input.mode == "attack_move" else Color(0.5, 0.8, 1.0)
		draw_arc(m, 14.0, 0, TAU, 24, c, 1.5)
		draw_line(m - Vector2(20, 0), m + Vector2(20, 0), c, 1.0)
		draw_line(m - Vector2(0, 20), m + Vector2(0, 20), c, 1.0)
	if input.mode == "move":
		var t := input.disc_target()
		if not camera.is_position_behind(t):
			var tp := camera.unproject_position(t)
			var dist := input.disc_center.distance_to(t)
			var txt := "%d m" % int(dist * 10.0)
			if absf(input.disc_height) > 0.5:
				txt += "   %s%d m" % ["+" if input.disc_height > 0 else "-", int(absf(input.disc_height) * 10.0)]
			draw_string(ThemeDB.fallback_font, tp + Vector2(14, -8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 0.95, 1.0))


## What a right click would do, shown on the thing under the cursor.
func _draw_hint(pid: int) -> void:
	if input.mode != "" or input.box_active or input.blocked:
		return
	var h := input.hover
	if not SD2Unit.ok(h) or not h.seen or camera.is_position_behind(h.pos):
		return
	if input.commandable().is_empty():
		return
	var p := camera.unproject_position(h.pos)
	var r := maxf(_px(h.radius, h.pos), 9.0) + 9.0
	if world.hostile(h.team_id, pid):
		var c := Color(1.0, 0.3, 0.25, 0.9)
		draw_arc(p, r, 0, TAU, 32, c, 1.5)
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var d := Vector2(cos(a), sin(a))
			draw_line(p + d * (r - 5.0), p + d * (r + 6.0), c, 2.0)
	elif not h.selected:
		draw_arc(p, r, 0, TAU, 32, Color(0.4, 1.0, 0.6, 0.6), 1.5)


func _brackets(p: Vector2, r: float, c: Color) -> void:
	var l := maxf(r * 0.35, 4.0)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := p + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * l, 0), c, 1.5)
			draw_line(corner, corner - Vector2(0, sy * l), c, 1.5)


func _order_point(o: Dictionary) -> Array:
	# [world point or null, colour]
	var dest = null
	var c := Color(0.4, 0.9, 1.0, 0.35)
	match o["type"]:
		"move":
			dest = o["pos"]
		"attack_move":
			dest = o["pos"]
			c = Color(1.0, 0.5, 0.3, 0.4)
		"attack":
			if SD2Unit.ok(o.get("target")) and o["target"].seen:
				dest = o["target"].pos
				c = Color(1.0, 0.3, 0.25, 0.45)
		"guard":
			if SD2Unit.ok(o.get("target")):
				dest = o["target"].pos
				c = Color(0.4, 1.0, 0.6, 0.35)
		_:
			if o.get("pos") is Vector3:
				dest = o["pos"]
				c = Color(1.0, 0.85, 0.4, 0.35)
			elif o.get("target") is Node3D and is_instance_valid(o["target"]):
				dest = (o["target"] as Node3D).global_position
				c = Color(1.0, 0.85, 0.4, 0.35)
			elif o.get("resource") is Node3D and is_instance_valid(o["resource"]):
				dest = (o["resource"] as Node3D).global_position
				c = Color(1.0, 0.85, 0.4, 0.35)
	return [dest, c]


func _order_line(u: SD2Unit, p: Vector2) -> void:
	var from := p
	var n := 0
	for o in u.orders:
		var pc := _order_point(o)
		if pc[0] == null or camera.is_position_behind(pc[0]):
			break
		var q := camera.unproject_position(pc[0])
		var c: Color = pc[1]
		draw_line(from, q, c, 1.0)
		draw_arc(q, 4.0 if n == 0 else 3.0, 0, TAU, 12, c, 1.0)
		from = q
		n += 1
		if n >= 6:
			break
	if u.is_builder() and u.rally != Vector3.INF and not camera.is_position_behind(u.rally):
		var r := camera.unproject_position(u.rally)
		var rc := Color(0.5, 1.0, 0.7, 0.6)
		draw_dashed_line(p, r, rc, 1.0, 8.0)
		draw_line(r, r + Vector2(0, -16), rc, 1.5)
		draw_colored_polygon(PackedVector2Array([r + Vector2(0, -16), r + Vector2(11, -12), r + Vector2(0, -8)]), rc)


func _ring(center: Vector3, radius: float, c: Color, seg := 72, width := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in seg + 1:
		var a := float(i) / seg * TAU
		var wp := center + Vector3(cos(a), 0, sin(a)) * radius
		if camera.is_position_behind(wp):
			if pts.size() > 1:
				draw_polyline(pts, c, width)
			pts = PackedVector2Array()
			continue
		pts.append(camera.unproject_position(wp))
	if pts.size() > 1:
		draw_polyline(pts, c, width)


func _draw_sensors(pid: int) -> void:
	# a dim veil, range rings on the map's level plane, then blips; the 3D
	# ships are specks at this range
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.04, 0.08, 0.35))
	var k := 1000.0
	while k < world.bounds:
		_ring(Vector3.ZERO, k, Color(0.3, 0.6, 0.8, 0.13))
		k += 1000.0
	_ring(Vector3.ZERO, world.bounds, Color(0.4, 0.75, 1.0, 0.4), 120, 1.5)
	for i in 12:
		var a := float(i) / 12.0 * TAU
		var e := Vector3(cos(a), 0, sin(a)) * world.bounds
		if not camera.is_position_behind(e) and not camera.is_position_behind(Vector3.ZERO):
			draw_line(camera.unproject_position(Vector3.ZERO), camera.unproject_position(e), Color(0.3, 0.6, 0.8, 0.07), 1.0)
	# what your big sensors cover
	for u in world.units_of(pid):
		if u.sensor >= 1200.0:
			_ring(u.pos, u.sensor, Color(0.4, 1.0, 0.7, 0.16), 48)
	for r in world.resources:
		if camera.is_position_behind(r.position):
			continue
		var rp := camera.unproject_position(r.position)
		draw_circle(rp, 2.0, Color(0.75, 0.65, 0.45, 0.8))
	for u in world.units:
		if not u.seen or camera.is_position_behind(u.pos):
			continue
		var p := camera.unproject_position(u.pos)
		var c: Color = world.teams[u.team_id].color
		_glyph(p, u.klass, c, 1.0)
		# a drop line to the map's level plane, Homeworld style
		var foot := Vector3(u.pos.x, 0.0, u.pos.z)
		if absf(u.pos.y) > 40.0 and not camera.is_position_behind(foot):
			draw_line(p, camera.unproject_position(foot), Color(c.r, c.g, c.b, 0.25), 1.0)


## One ship as a flat map mark: dot for strike craft, diamond for corvettes
## and utility hulls, block for frigates and capitals, boxed block for a
## mothership.
func _glyph(p: Vector2, klass: String, c: Color, k: float) -> void:
	if k < 0.05 or not (is_finite(p.x) and is_finite(p.y)):
		return      # nothing to draw, and a flat polygon makes Godot complain
	var big: int = SD2Defs.CLASS_RANK.get(klass, 0)
	if big >= 6:
		draw_rect(Rect2(p - Vector2(7, 7) * k, Vector2(14, 14) * k), c, false, 2.0)
		draw_rect(Rect2(p - Vector2(3, 3) * k, Vector2(6, 6) * k), c)
	elif big >= 3:
		draw_rect(Rect2(p - Vector2(4, 4) * k, Vector2(8, 8) * k), c)
	elif big >= 1:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5) * k, p + Vector2(5, 0) * k, p + Vector2(0, 5) * k, p + Vector2(-5, 0) * k]), c)
	else:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4) * k, p + Vector2(3.5, 3) * k, p + Vector2(-3.5, 3) * k]), c)
