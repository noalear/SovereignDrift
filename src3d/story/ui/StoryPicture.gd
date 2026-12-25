## SD2StoryPicture -- the storyboard pictures.
##
## Every shot of a storyboard (SD2Lines.ANIMATICS) names a scene, and this
## control paints it: flat shapes, a few colours, light from one side, in
## the manner of a production sketch.  Nothing is loaded from disk, so a
## new shot needs only a new `_scene_<name>` function here.
##
## The picture is painted once on a 1600 x 900 board and scaled to cover
## the control; SD2Animatic moves it slowly for the camera drift.
class_name SD2StoryPicture
extends Control

const W := 1600.0
const H := 900.0

const INK := Color(0.02, 0.025, 0.045)
const NIGHT := Color(0.035, 0.05, 0.1)
const STEEL := Color(0.55, 0.66, 0.8)
const GOLD := Color(1.0, 0.78, 0.36)
const FIRE := Color(1.0, 0.5, 0.18)
const WOUND := Color(0.36, 0.1, 0.5)
const TEAL := Color(0.3, 0.95, 0.85)
const SEA := Color(0.12, 0.42, 0.72)
const BLOOD := Color(0.9, 0.16, 0.2)
const BONE := Color(0.93, 0.9, 0.82)

var scene_name := "sovereign":
	set(v):
		scene_name = v
		queue_redraw()

var _rng := RandomNumberGenerator.new()


static func scenes() -> Array:
	return ["hammer_fall", "sun_wound", "earth_winter", "tide_ship", "slipway", "sovereign", "crowd", "arks", "wreck_field",
		"mercury", "drift", "corridor", "fragment", "tidewrack", "pearl", "web", "web_map", "web_fading", "broken_moon", "nebula",
		"ephyra", "anchor_star", "skethra_fleet", "aurelia", "sea_glow", "great_loom", "landing", "shore", "sovereign_orbit"]


func _ready() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var k: float = maxf(size.x / W, size.y / H)
	var off := (size - Vector2(W, H) * k) * 0.5
	draw_set_transform(off, 0.0, Vector2(k, k))
	_rng.seed = hash(scene_name)
	var fn := "_scene_" + scene_name
	if has_method(fn):
		call(fn)
	else:
		_sky(NIGHT, INK)
		_stars(220)
		_sovereign(Vector2(800, 450), 1.0, STEEL.darkened(0.5))
	_finish()


# ------------------------------------------------------------------ brushes

func _sky(top: Color, bottom: Color, mid := Color(0, 0, 0, 0), mid_at := 0.5) -> void:
	if mid.a <= 0.0:
		draw_polygon([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)], [top, top, bottom, bottom])
		return
	var y := H * mid_at
	draw_polygon([Vector2(0, 0), Vector2(W, 0), Vector2(W, y), Vector2(0, y)], [top, top, mid, mid])
	draw_polygon([Vector2(0, y), Vector2(W, y), Vector2(W, H), Vector2(0, H)], [mid, mid, bottom, bottom])


func _stars(n: int, color := Color(0.85, 0.9, 1.0), area := Rect2(0, 0, W, H)) -> void:
	for i in n:
		var p := Vector2(area.position.x + _rng.randf() * area.size.x, area.position.y + _rng.randf() * area.size.y)
		var b := pow(_rng.randf(), 3.0)
		var c := color
		c.a = 0.25 + 0.75 * b
		draw_circle(p, 0.7 + 1.6 * b, c)
		if b > 0.82:
			c.a = 0.35
			draw_line(p - Vector2(7, 0), p + Vector2(7, 0), c, 1.0)
			draw_line(p - Vector2(0, 7), p + Vector2(0, 7), c, 1.0)


## A soft light: three smooth fans, bright at the heart and gone at the rim.
func _glow(p: Vector2, r: float, color: Color, strength := 1.0, _steps := 0) -> void:
	var a := color.a * strength
	_soft(p, r, r, Color(color.r, color.g, color.b, minf(1.0, a * 0.22)))
	_soft(p, r * 0.55, r * 0.55, Color(color.r, color.g, color.b, minf(1.0, a * 0.36)))
	_soft(p, r * 0.25, r * 0.25, Color(color.r, color.g, color.b, minf(1.0, a * 0.5)))


## One smooth blot of colour: full at the centre, nothing at the edge.
func _soft(p: Vector2, rx: float, ry: float, color: Color) -> void:
	var n := 36
	var pts := PackedVector2Array([p])
	var cols := PackedColorArray([color])
	var idx := PackedInt32Array()
	var edge := Color(color.r, color.g, color.b, 0.0)
	for i in n:
		var ang := TAU * float(i) / float(n)
		pts.append(p + Vector2(cos(ang) * rx, sin(ang) * ry))
		cols.append(edge)
		idx.append(0)
		idx.append(1 + i)
		idx.append(1 + (i + 1) % n)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


## A bank of cloud: a few soft blots in a row.
func _cloud(p: Vector2, w: float, color: Color) -> void:
	for j in 5:
		var q := p + Vector2(w * (float(j) / 4.0 - 0.5), w * 0.05 * sin(float(j) * 1.7))
		_soft(q, w * (0.26 + 0.08 * _rng.randf()), w * (0.07 + 0.03 * _rng.randf()), color)


## A lit ball: dark disc, then the lit part as a polygon between the limb
## and the terminator.  `light` is the direction the light comes from;
## `phase` 1 is full, 0 is half, -1 is new.
func _ball(p: Vector2, r: float, lit: Color, dark: Color, light := Vector2(-1, -0.4), phase := 0.35) -> void:
	draw_circle(p, r, dark)
	var a0 := light.angle()
	var pts := PackedVector2Array()
	var n := 40
	for i in n + 1:
		var a := -PI * 0.5 + PI * float(i) / float(n)
		pts.append(p + Vector2(cos(a), sin(a)).rotated(a0) * r)
	for i in n + 1:
		var a := PI * 0.5 - PI * float(i) / float(n)
		pts.append(p + Vector2(-phase * cos(a), sin(a)).rotated(a0) * r)
	draw_colored_polygon(pts, lit)


## A band across a ball between two heights (-1 top .. 1 bottom), for ice
## caps, cloud belts and seas.
func _band(p: Vector2, r: float, y1: float, y2: float, color: Color, tilt := 0.0) -> void:
	var pts := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var y := lerpf(y1, y2, float(i) / float(n))
		pts.append(Vector2(sqrt(maxf(0.0, 1.0 - y * y)), y))
	for i in n + 1:
		var y := lerpf(y2, y1, float(i) / float(n))
		pts.append(Vector2(-sqrt(maxf(0.0, 1.0 - y * y)), y))
	for i in pts.size():
		pts[i] = p + pts[i].rotated(tilt) * r
	draw_colored_polygon(pts, color)


func _poly(points: Array, at: Vector2, scale_: float, color: Color, angle := 0.0, flip := false) -> void:
	var pts := PackedVector2Array()
	for q in points:
		var v: Vector2 = q
		if flip:
			v.x = -v.x
		pts.append(at + v.rotated(angle) * scale_)
	draw_colored_polygon(pts, color)


const SOVEREIGN_HULL := [Vector2(-300, 8), Vector2(-250, -22), Vector2(-120, -34), Vector2(-96, -70), Vector2(-40, -78), Vector2(-20, -40),
	Vector2(120, -36), Vector2(150, -58), Vector2(205, -58), Vector2(222, -30), Vector2(300, -18), Vector2(318, 6), Vector2(300, 30),
	Vector2(160, 44), Vector2(140, 74), Vector2(40, 80), Vector2(20, 46), Vector2(-180, 40), Vector2(-270, 28)]
const SOVEREIGN_KEEL := [Vector2(-270, 14), Vector2(290, 12), Vector2(300, 30), Vector2(160, 44), Vector2(140, 74), Vector2(40, 80),
	Vector2(20, 46), Vector2(-180, 40), Vector2(-270, 28)]


## The Sovereign, bow to the left: a long spine, a tower, a yard block
## under the keel, engines aft.
func _sovereign(at: Vector2, s: float, color: Color, lamps := true, angle := 0.0, engines := true) -> void:
	if engines:
		_glow(at + Vector2(325, 6).rotated(angle) * s, 90.0 * s, Color(0.5, 0.8, 1.0), 1.2)
	_poly(SOVEREIGN_HULL, at, s, color, angle)
	_poly(SOVEREIGN_KEEL, at, s, color.darkened(0.45), angle)
	if lamps:
		for i in 26:
			var q := Vector2(-250.0 + 20.0 * i + _rng.randf() * 6.0, -8.0 + _rng.randf() * 30.0)
			draw_circle(at + q.rotated(angle) * s, maxf(1.0, 1.6 * s), Color(1.0, 0.9, 0.6, 0.85))
		draw_line(at + Vector2(-250, -2).rotated(angle) * s, at + Vector2(290, -6).rotated(angle) * s, color.lightened(0.35), maxf(1.0, 2.0 * s))


func _wedge(at: Vector2, s: float, color: Color, angle := 0.0) -> void:
	_poly([Vector2(-14, 0), Vector2(6, -5), Vector2(14, 0), Vector2(6, 5)], at, s, color, angle)


## An Ephyri ship: a bell, lit from inside, trailing threads of light.
func _bell(at: Vector2, s: float, color: Color, tendrils := 9) -> void:
	_glow(at + Vector2(0, -10) * s, 150.0 * s, color, 0.9)
	for i in tendrils:
		var x := (float(i) / float(tendrils - 1) - 0.5) * 150.0 * s
		var pts := PackedVector2Array()
		var ph := _rng.randf() * TAU
		for j in 26:
			var y := float(j) * 13.0 * s
			pts.append(at + Vector2(x * (1.0 - float(j) * 0.012) + sin(ph + float(j) * 0.45) * 9.0 * s, 10.0 * s + y))
		var c := color
		c.a = 0.55
		draw_polyline(pts, c, maxf(1.0, 2.2 * s))
	var dome := PackedVector2Array()
	for i in 33:
		var a := PI + PI * float(i) / 32.0
		dome.append(at + Vector2(cos(a) * 100.0, sin(a) * 86.0) * s)
	dome.append(at + Vector2(86, 14) * s)
	dome.append(at + Vector2(-86, 14) * s)
	draw_colored_polygon(dome, Color(color.r * 0.25, color.g * 0.35, color.b * 0.45, 0.95))
	var inner := PackedVector2Array()
	for i in 33:
		var a := PI + PI * float(i) / 32.0
		inner.append(at + Vector2(cos(a) * 62.0, sin(a) * 52.0 - 6.0) * s)
	draw_colored_polygon(inner, Color(color.r, color.g, color.b, 0.55))
	draw_arc(at, 100.0 * s, PI, TAU, 32, color.lightened(0.4), maxf(1.0, 2.5 * s))
	_glow(at + Vector2(0, -30) * s, 40.0 * s, Color(1, 1, 1), 1.4, 8)


## A Skethra ship: a low body and eight legs.
func _spider(at: Vector2, s: float, color: Color, eyes := true) -> void:
	for side in [-1.0, 1.0]:
		for i in 4:
			var a := deg_to_rad(-62.0 + 40.0 * i)
			var knee := at + Vector2(side * cos(a) * 36.0, sin(a) * 30.0 - 12.0) * s
			var foot := at + Vector2(side * cos(a) * 66.0, sin(a) * 52.0 + 16.0) * s
			draw_line(at, knee, color, maxf(1.0, 3.0 * s))
			draw_line(knee, foot, color, maxf(1.0, 2.2 * s))
	var body := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		body.append(at + Vector2(cos(a) * 22.0, sin(a) * 15.0) * s)
	draw_colored_polygon(body, color)
	draw_circle(at + Vector2(0, 16) * s, 12.0 * s, color)
	if eyes:
		for i in 4:
			draw_circle(at + Vector2(-9.0 + 6.0 * i, -3.0) * s, maxf(1.0, 1.8 * s), BLOOD)


func _strand(a: Vector2, b: Vector2, sag: float, color: Color, width := 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	draw_polyline(pts, color, width)


func _capsule(at: Vector2, w: float, h: float, color: Color, angle := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(Vector2(cos(a) * w * 0.5, sin(a) * w * 0.9 - h * 0.5))
	pts.append(Vector2(w * 0.5, h * 0.5))
	pts.append(Vector2(-w * 0.5, h * 0.5))
	for i in pts.size():
		pts[i] = at + pts[i].rotated(angle)
	draw_colored_polygon(pts, color)


func _person(at: Vector2, h: float, color: Color) -> void:
	draw_circle(at + Vector2(0, -h), h * 0.16, color)
	_poly([Vector2(-0.2, -0.82), Vector2(0.2, -0.82), Vector2(0.24, -0.3), Vector2(0.14, 0), Vector2(-0.14, 0), Vector2(-0.24, -0.3)], at, h, color)


func _chunk(at: Vector2, r: float, color: Color, sides := 6) -> void:
	var pts := PackedVector2Array()
	var a0 := _rng.randf() * TAU
	for i in sides:
		var a := a0 + TAU * float(i) / float(sides)
		pts.append(at + Vector2(cos(a), sin(a)) * r * (0.55 + 0.6 * _rng.randf()))
	draw_colored_polygon(pts, color)


## The paper: a vignette, grain, and a thin frame.
func _finish() -> void:
	var c0 := Color(0, 0, 0, 0)
	var c1 := Color(0, 0, 0, 0.6)
	draw_polygon([Vector2(0, 0), Vector2(W, 0), Vector2(W, 200), Vector2(0, 200)], [c1, c1, c0, c0])
	draw_polygon([Vector2(0, H - 200), Vector2(W, H - 200), Vector2(W, H), Vector2(0, H)], [c0, c0, c1, c1])
	draw_polygon([Vector2(0, 0), Vector2(260, 0), Vector2(260, H), Vector2(0, H)], [c1, c0, c0, c1])
	draw_polygon([Vector2(W - 260, 0), Vector2(W, 0), Vector2(W, H), Vector2(W - 260, H)], [c0, c1, c1, c0])
	_rng.seed = 7
	for i in 2600:
		var p := Vector2(_rng.randf() * W, _rng.randf() * H)
		var v := _rng.randf()
		draw_rect(Rect2(p, Vector2(2, 2)), Color(v, v, v, 0.05))


# ------------------------------------------------------------------- scenes

func _sun(p: Vector2, r: float, core := Color(1.0, 0.93, 0.7), halo := FIRE) -> void:
	_glow(p, r * 3.2, halo, 0.8, 22)
	_glow(p, r * 1.7, GOLD, 1.2, 16)
	draw_circle(p, r, core)
	draw_circle(p, r * 0.93, core.lightened(0.3))


func _scene_hammer_fall() -> void:
	_sky(Color(0.05, 0.02, 0.03), Color(0.3, 0.08, 0.02))
	_stars(120, Color(1, 0.9, 0.8), Rect2(0, 0, W, 420))
	_sun(Vector2(1150, 1500), 900.0)
	for i in 30:
		var a := -PI * 0.5 + (_rng.randf() - 0.5) * 1.3
		var p := Vector2(1150, 1500) + Vector2(cos(a), sin(a)) * 905.0
		draw_line(p, p + Vector2(cos(a), sin(a)) * (20.0 + 90.0 * _rng.randf()), Color(1, 0.7, 0.3, 0.5), 3.0)
	# the Hammer, falling stern first, burning
	var at := Vector2(620, 330)
	for i in 14:
		var t := float(i) / 14.0
		_glow(at + Vector2(-260, -190) * t, 70.0 * (1.0 - t) + 16.0, FIRE, 1.2 * (1.0 - t), 8)
	draw_line(at + Vector2(-420, -300), at, Color(1, 0.8, 0.5, 0.7), 5.0)
	_poly([Vector2(-150, -10), Vector2(-60, -44), Vector2(60, -40), Vector2(150, -16), Vector2(176, 10), Vector2(120, 38), Vector2(-20, 46), Vector2(-130, 30)],
		at, 1.0, Color(0.06, 0.02, 0.03), 0.62)
	for i in 4:
		draw_line(at + Vector2(-40.0 + 40.0 * i, -20).rotated(0.62), at + Vector2(-70.0 + 40.0 * i, -78).rotated(0.62), Color(0.06, 0.02, 0.03), 7.0)
	_glow(at + Vector2(110, 60), 50.0, GOLD, 1.5, 8)
	for i in 40:
		var p := at + Vector2(-_rng.randf() * 380.0, -_rng.randf() * 280.0) + Vector2(_rng.randf() * 60.0, _rng.randf() * 60.0)
		draw_circle(p, 1.0 + 2.5 * _rng.randf(), Color(1, 0.75, 0.4, 0.8))


func _scene_sun_wound() -> void:
	_sky(Color(0.04, 0.02, 0.05), Color(0.12, 0.03, 0.03))
	_stars(140, Color(1, 0.9, 0.85))
	var c := Vector2(800, 470)
	_sun(c, 250.0, Color(1.0, 0.85, 0.55), Color(0.9, 0.35, 0.15))
	# the Wound: a dark knot with threads leaving the disc
	var k := c + Vector2(60, 30)
	for i in 22:
		var a := TAU * float(i) / 22.0 + _rng.randf() * 0.2
		var far := k + Vector2(cos(a), sin(a)) * (330.0 + 420.0 * _rng.randf())
		var mid := k.lerp(far, 0.5) + Vector2(-sin(a), cos(a)) * (40.0 - 80.0 * _rng.randf())
		var pts := PackedVector2Array()
		for j in 17:
			var t := float(j) / 16.0
			pts.append(k.lerp(mid, t).lerp(mid.lerp(far, t), t))
		draw_polyline(pts, Color(0.1, 0.02, 0.14, 0.85), 3.0)
	for i in 9:
		_chunk(k + Vector2(_rng.randf() - 0.5, _rng.randf() - 0.5) * 70.0, 70.0 - 5.0 * i, Color(0.16, 0.03, 0.2).darkened(float(i) * 0.08), 9)
	_glow(k, 120.0, WOUND, 1.0, 10)
	draw_circle(k, 12.0, Color(0, 0, 0))


func _scene_earth_winter() -> void:
	_sky(INK, NIGHT)
	_stars(260)
	var c := Vector2(880, 520)
	_glow(c, 470.0, Color(0.5, 0.7, 1.0), 0.5, 12)
	draw_circle(c, 330.0, Color(0.05, 0.14, 0.3))
	for i in 9:
		_chunk(c + Vector2((_rng.randf() - 0.5) * 380.0, (_rng.randf() - 0.5) * 150.0), 55.0, Color(0.1, 0.24, 0.22), 8)
	_band(c, 330.0, -1.0, -0.36, Color(0.86, 0.92, 1.0))
	_band(c, 330.0, 0.42, 1.0, Color(0.86, 0.92, 1.0))
	_band(c, 330.0, -0.36, -0.26, Color(0.7, 0.8, 0.95, 0.6))
	_band(c, 330.0, 0.33, 0.42, Color(0.7, 0.8, 0.95, 0.6))
	# night side
	var a0 := Vector2(1, 0.3).angle()
	var pts := PackedVector2Array()
	for i in 41:
		var a := -PI * 0.5 + PI * float(i) / 40.0
		pts.append(c + Vector2(cos(a), sin(a)).rotated(a0) * 331.0)
	for i in 41:
		var a := PI * 0.5 - PI * float(i) / 40.0
		pts.append(c + Vector2(0.25 * cos(a), sin(a)).rotated(a0) * 331.0)
	draw_colored_polygon(pts, Color(0.0, 0.01, 0.04, 0.88))
	draw_arc(c, 332.0, PI * 0.62, PI * 1.5, 40, Color(0.7, 0.85, 1.0, 0.8), 3.0)
	# a weak, wrong coloured Sun
	_glow(Vector2(160, 170), 150.0, Color(0.8, 0.4, 0.5), 0.9)
	draw_circle(Vector2(160, 170), 18.0, Color(1.0, 0.8, 0.75))
	draw_circle(Vector2(166, 174), 6.0, Color(0.2, 0.05, 0.25))


func _scene_tide_ship() -> void:
	_sky(Color(0.01, 0.04, 0.08), Color(0.02, 0.1, 0.13))
	_stars(240, Color(0.8, 1.0, 0.95))
	_bell(Vector2(860, 330), 2.0, TEAL, 11)
	_sovereign(Vector2(360, 720), 0.42, STEEL.darkened(0.6))


func _gantry(x0: float, x1: float, y0: float, y1: float, color: Color) -> void:
	var step := 60.0
	var x := x0
	while x <= x1:
		draw_line(Vector2(x, y0), Vector2(x, y1), color, 3.0)
		if x + step <= x1:
			var y := y0
			var flip := false
			while y + step <= y1:
				if flip:
					draw_line(Vector2(x, y), Vector2(x + step, y + step), color, 1.5)
				else:
					draw_line(Vector2(x + step, y), Vector2(x, y + step), color, 1.5)
				flip = not flip
				y += step
		x += step
	draw_line(Vector2(x0, y0), Vector2(x1, y0), color, 4.0)
	draw_line(Vector2(x0, y1), Vector2(x1, y1), color, 4.0)


func _scene_slipway() -> void:
	_sky(INK, Color(0.07, 0.07, 0.1))
	_stars(200)
	# Ceres under the yards
	draw_circle(Vector2(500, 2300), 1600.0, Color(0.16, 0.15, 0.15))
	draw_arc(Vector2(500, 2300), 1600.0, PI * 1.2, PI * 1.8, 60, Color(0.6, 0.58, 0.55, 0.6), 3.0)
	var steel := Color(0.2, 0.24, 0.32)
	_gantry(240, 1380, 200, 260, steel)
	_gantry(240, 1380, 650, 710, steel)
	_gantry(240, 300, 260, 650, steel)
	_gantry(1320, 1380, 260, 650, steel)
	_sovereign(Vector2(800, 460), 1.55, Color(0.34, 0.4, 0.5), true, 0.0, false)
	# welders at work
	for i in 16:
		var p := Vector2(380.0 + 840.0 * _rng.randf(), 400.0 + 130.0 * _rng.randf())
		_glow(p, 26.0, Color(0.7, 0.85, 1.0), 1.6, 6)
		draw_circle(p, 2.5, Color(1, 1, 1))
	# gantries swinging clear
	draw_line(Vector2(420, 260), Vector2(300, 60), steel, 5.0)
	draw_line(Vector2(1180, 260), Vector2(1320, 50), steel, 5.0)


func _scene_sovereign() -> void:
	_sky(INK, NIGHT)
	_stars(420)
	_glow(Vector2(1320, 240), 320.0, Color(0.9, 0.5, 0.4), 0.5)
	_sovereign(Vector2(780, 470), 0.95, Color(0.3, 0.36, 0.46))
	for i in 5:
		_wedge(Vector2(470.0 + 26.0 * i, 610.0 + 10.0 * i), 0.8, STEEL.darkened(0.3), PI)


func _scene_crowd() -> void:
	_sky(Color(0.03, 0.04, 0.09), Color(0.16, 0.12, 0.14))
	_stars(80, Color(0.9, 0.9, 1.0), Rect2(0, 0, W, 300))
	# the launch tower and the ark on it
	var steel := Color(0.1, 0.11, 0.15)
	_gantry(1020, 1140, 60, 760, steel)
	_capsule(Vector2(880, 420), 150.0, 560.0, Color(0.06, 0.065, 0.09))
	draw_line(Vector2(953, 180), Vector2(953, 700), Color(1.0, 0.92, 0.75, 0.7), 3.0)
	_glow(Vector2(1080, 60), 420.0, Color(1.0, 0.9, 0.7), 1.2, 20)
	draw_circle(Vector2(1080, 60), 10.0, Color(1, 1, 1))
	draw_polygon([Vector2(1080, 60), Vector2(300, 900), Vector2(1500, 900)], [Color(1, 0.95, 0.8, 0.22), Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, 0.0)])
	# the crowd, lit from above
	for row in 5:
		var y := 700.0 + 44.0 * row
		var n := 46 - row * 5
		for i in n:
			var x := (float(i) + _rng.randf() * 0.7) * W / float(n)
			var h := (58.0 + 20.0 * _rng.randf()) * (1.0 + 0.18 * row)
			var shade := 0.05 + 0.03 * row
			_person(Vector2(x, y + 60.0), h, Color(shade, shade, shade + 0.02))
			if row < 3:
				draw_arc(Vector2(x, y + 60.0 - h), h * 0.16, PI * 1.1, PI * 1.9, 6, Color(1.0, 0.92, 0.75, 0.55), 2.0)


func _scene_arks() -> void:
	_sky(Color(0.03, 0.05, 0.12), Color(0.75, 0.42, 0.25), Color(0.2, 0.16, 0.3), 0.6)
	_stars(120, Color(1, 1, 1), Rect2(0, 0, W, 360))
	_glow(Vector2(800, 760), 520.0, Color(1.0, 0.6, 0.3), 0.8)
	draw_circle(Vector2(800, 3200), 2500.0, Color(0.04, 0.04, 0.07))
	draw_arc(Vector2(800, 3200), 2500.0, PI * 1.35, PI * 1.65, 60, Color(1.0, 0.75, 0.5, 0.8), 3.0)
	for i in 6:
		var x := 190.0 + 245.0 * i
		var y := 716.0 + absf(float(i) - 2.5) * 9.0
		var hh := 250.0 - absf(float(i) - 2.5) * 22.0
		_gantry(x + 44.0, x + 80.0, y - hh, y, Color(0.07, 0.07, 0.1))
		_capsule(Vector2(x, y - hh * 0.5), 62.0, hh, Color(0.09, 0.09, 0.13))
		draw_line(Vector2(x - 30.0, y - hh * 0.9), Vector2(x - 30.0, y), Color(1.0, 0.8, 0.6, 0.6), 2.0)
		draw_circle(Vector2(x, y - hh - 52.0), 3.0, Color(1, 0.3, 0.3))
	# one of them is already lifting
	var lift := Vector2(190.0 + 245.0 * 4, 330)
	draw_polygon([lift + Vector2(-26, 120), lift + Vector2(26, 120), lift + Vector2(0, 520)], [Color(1, 0.95, 0.8, 0.95), Color(1, 0.95, 0.8, 0.95), Color(1, 0.5, 0.2, 0.0)])
	_glow(lift + Vector2(0, 130), 90.0, GOLD, 1.5, 10)
	_capsule(lift, 56.0, 230.0, Color(0.1, 0.1, 0.14))


func _scene_wreck_field() -> void:
	_sky(INK, Color(0.03, 0.06, 0.12))
	_stars(260)
	draw_circle(Vector2(1500, 1500), 900.0, Color(0.06, 0.16, 0.32))
	draw_arc(Vector2(1500, 1500), 900.0, PI, PI * 1.5, 50, Color(0.6, 0.8, 1.0, 0.8), 4.0)
	_glow(Vector2(1500, 1500), 1050.0, Color(0.4, 0.6, 1.0), 0.4, 10)
	for i in 34:
		var p := Vector2(_rng.randf() * W, 120.0 + _rng.randf() * 620.0)
		var r := 14.0 + 80.0 * pow(_rng.randf(), 2.2)
		var shade := 0.05 + 0.1 * _rng.randf()
		_chunk(p, r, Color(shade, shade * 1.05, shade * 1.25), 5 + _rng.randi() % 4)
		if r > 40.0:
			draw_line(p + Vector2(-r, -r * 0.2), p + Vector2(r * 0.8, r * 0.3), Color(0.5, 0.6, 0.75, 0.35), 2.0)
	# a broken warship, and the lights of those who live in it
	_poly(SOVEREIGN_HULL, Vector2(560, 470), 0.9, Color(0.07, 0.08, 0.11), -0.35)
	_chunk(Vector2(700, 430), 90.0, INK, 7)
	for i in 9:
		draw_circle(Vector2(360.0 + 40.0 * i + 20.0 * _rng.randf(), 520.0 - 14.0 * i + 30.0 * _rng.randf()), 2.4, Color(1.0, 0.6, 0.3))
	for i in 4:
		_wedge(Vector2(980.0 + 50.0 * i, 300.0 + 24.0 * i), 0.9, Color(0.5, 0.3, 0.2), 0.3)


func _scene_mercury() -> void:
	_sky(Color(0.1, 0.03, 0.02), Color(0.03, 0.01, 0.02))
	var c := Vector2(900, 440)
	_glow(c, 1100.0, Color(1.0, 0.45, 0.15), 1.6)
	_glow(c, 620.0, GOLD, 2.2)
	for i in 40:
		var a := TAU * float(i) / 40.0 + _rng.randf() * 0.1
		draw_line(c + Vector2(cos(a), sin(a)) * 300.0, c + Vector2(cos(a), sin(a)) * (420.0 + 300.0 * _rng.randf()), Color(1, 0.8, 0.5, 0.28), 4.0)
	draw_circle(c, 318.0, Color(0.02, 0.01, 0.015))
	draw_arc(c, 318.0, 0.0, TAU, 80, Color(1.0, 0.85, 0.6, 0.9), 3.0)
	for i in 14:
		_chunk(c + Vector2((_rng.randf() - 0.5) * 420.0, (_rng.randf() - 0.5) * 420.0), 26.0, Color(0.05, 0.03, 0.03), 8)
	_sovereign(Vector2(640, 600), 0.32, Color(0.12, 0.1, 0.1), true)
	for i in 3:
		_wedge(Vector2(520.0 + 30.0 * i, 650.0 + 8.0 * i), 0.6, Color(0.14, 0.12, 0.12), PI)


func _scene_drift() -> void:
	_sky(Color(0.01, 0.02, 0.07), Color(0.04, 0.02, 0.1))
	var c := Vector2(1040, 400)
	for i in 420:
		var a := _rng.randf() * TAU
		var d := 30.0 + 1100.0 * pow(_rng.randf(), 0.8)
		var l := 6.0 + d * 0.22 * _rng.randf()
		var dir := Vector2(cos(a), sin(a))
		var col := Color(0.7 + 0.3 * _rng.randf(), 0.8, 1.0, 0.25 + 0.6 * _rng.randf())
		draw_line(c + dir * d, c + dir * (d + l), col, 1.0 + 1.5 * _rng.randf())
	_glow(c, 260.0, Color(0.6, 0.7, 1.0), 0.9)
	_sovereign(Vector2(600, 560), 0.62, Color(0.2, 0.25, 0.36), true, -0.12)
	_bell(Vector2(900, 470), 0.3, TEAL, 5)
	for i in 6:
		_wedge(Vector2(380.0 + 44.0 * i, 690.0 - 6.0 * i), 0.9, STEEL.darkened(0.35), PI - 0.12)


func _scene_corridor() -> void:
	_sky(Color(0.13, 0.11, 0.1), Color(0.2, 0.16, 0.12))
	var v := Vector2(800, 400)
	_glow(v, 700.0, Color(1.0, 0.8, 0.55), 0.9)
	for i in 7:
		var t := pow(0.66, float(i))
		var hw := 760.0 * t
		var hh := 430.0 * t
		var shade := 0.2 + 0.05 * i
		var col := Color(shade, shade * 0.9, shade * 0.78)
		draw_rect(Rect2(v.x - hw, v.y - hh, hw * 2.0, hh * 2.0), col, false, 10.0 * t + 2.0)
		draw_line(Vector2(v.x - hw * 0.5, v.y - hh), Vector2(v.x + hw * 0.5, v.y - hh), Color(1.0, 0.85, 0.6, 0.8), 8.0 * t + 1.0)
		_glow(Vector2(v.x, v.y - hh), 200.0 * t, Color(1.0, 0.8, 0.5), 0.6, 8)
	for corner in [Vector2(0, 0), Vector2(W, 0), Vector2(0, H), Vector2(W, H)]:
		draw_line(corner, v, Color(0.34, 0.3, 0.26), 3.0)
	# bunks down both walls, washing lines, people
	for i in 6:
		var t := pow(0.72, float(i))
		for side in [-1.0, 1.0]:
			var x: float = v.x + side * 700.0 * t
			draw_rect(Rect2(x - 40.0 * t, v.y - 80.0 * t, 80.0 * t, 60.0 * t), Color(0.07, 0.06, 0.06))
			draw_rect(Rect2(x - 40.0 * t, v.y + 40.0 * t, 80.0 * t, 60.0 * t), Color(0.07, 0.06, 0.06))
			_glow(Vector2(x, v.y - 50.0 * t), 50.0 * t, Color(1.0, 0.7, 0.4), 0.8, 6)
	for i in 3:
		_strand(Vector2(250.0 + 130.0 * i, 190.0 + 50.0 * i), Vector2(1350.0 - 130.0 * i, 190.0 + 50.0 * i), 50.0, Color(0.5, 0.48, 0.45, 0.7), 1.5)
		for j in 7:
			var x := 380.0 + 130.0 * i + j * (840.0 - 260.0 * i) / 7.0
			draw_rect(Rect2(x, 215.0 + 50.0 * i, 30.0, 44.0), Color(0.35 + 0.3 * _rng.randf(), 0.3, 0.3 + 0.2 * _rng.randf(), 0.8))
	for i in 15:
		var depth := _rng.randf()
		var s := lerpf(260.0, 60.0, depth)
		var x := v.x + (_rng.randf() - 0.5) * lerpf(1300.0, 260.0, depth)
		var y := v.y + lerpf(430.0, 100.0, depth)
		_person(Vector2(x, y), s, Color(0.03, 0.03, 0.035).lightened(depth * 0.1))
	# a child at a port, looking out
	draw_circle(Vector2(1380, 560), 70.0, Color(0.02, 0.04, 0.1))
	draw_arc(Vector2(1380, 560), 70.0, 0, TAU, 30, Color(0.3, 0.3, 0.32), 8.0)
	for i in 8:
		draw_circle(Vector2(1340.0 + 80.0 * _rng.randf(), 520.0 + 80.0 * _rng.randf()), 1.5, Color(1, 1, 1))
	_person(Vector2(1300, 800), 150.0, Color(0.02, 0.02, 0.025))


func _scene_fragment() -> void:
	_sky(Color(0.02, 0.02, 0.04), Color(0.05, 0.03, 0.08))
	var c := Vector2(800, 450)
	# the cold bay: ribs and a cradle
	for i in 9:
		var x := 100.0 + 175.0 * i
		draw_line(Vector2(x, 0), Vector2(x + (x - 800.0) * 0.25, H), Color(0.09, 0.1, 0.14), 14.0)
	draw_rect(Rect2(0, 760, W, 140), Color(0.05, 0.05, 0.08))
	_glow(c, 520.0, WOUND, 1.3, 22)
	for i in 3:
		draw_arc(c, 250.0 + 44.0 * i, 0.0, TAU, 80, Color(0.35, 0.5, 0.7, 0.5 - 0.12 * i), 3.0)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.3
		draw_line(c + Vector2(cos(a), sin(a)) * 250.0, c + Vector2(cos(a), sin(a)) * 420.0, Color(0.2, 0.25, 0.35), 8.0)
		draw_circle(c + Vector2(cos(a), sin(a)) * 250.0, 12.0, Color(0.5, 0.7, 0.9))
	# the fragment: black iron that is not quite still
	_poly([Vector2(-40, -170), Vector2(30, -120), Vector2(80, -20), Vector2(50, 90), Vector2(10, 170), Vector2(-50, 100), Vector2(-90, 10), Vector2(-70, -90)],
		c, 1.0, Color(0.02, 0.01, 0.03))
	_poly([Vector2(-40, -170), Vector2(30, -120), Vector2(10, -10), Vector2(-50, -40)], c, 1.0, Color(0.16, 0.06, 0.22))
	_poly([Vector2(10, -10), Vector2(80, -20), Vector2(50, 90), Vector2(-10, 60)], c, 1.0, Color(0.09, 0.03, 0.13))
	for i in 12:
		var a := _rng.randf() * TAU
		var p0 := c + Vector2(cos(a), sin(a)) * 60.0
		_strand(p0, p0 + Vector2(cos(a), sin(a)) * (80.0 + 120.0 * _rng.randf()), 30.0 - 60.0 * _rng.randf(), Color(0.6, 0.25, 0.8, 0.5), 1.5)
	draw_circle(c + Vector2(-8, -30), 5.0, Color(0.9, 0.6, 1.0))


func _scene_tidewrack() -> void:
	_sky(Color(0.55, 0.75, 0.8), Color(0.0, 0.03, 0.06), Color(0.03, 0.16, 0.2), 0.22)
	# the ice above, light falling through it
	for i in 12:
		var x := _rng.randf() * W
		draw_polygon([Vector2(x - 30, 0), Vector2(x + 30, 0), Vector2(x + 200, 900), Vector2(x - 60, 900)],
			[Color(0.7, 1.0, 0.95, 0.16), Color(0.7, 1.0, 0.95, 0.16), Color(0.7, 1, 0.95, 0), Color(0.7, 1, 0.95, 0)])
	for i in 14:
		_chunk(Vector2(_rng.randf() * W, 20.0 + 50.0 * _rng.randf()), 90.0, Color(0.75, 0.9, 0.95, 0.85), 7)
	# the drowned city: domes and spires, dark
	for layer in 3:
		var shade := 0.03 + 0.045 * (2 - layer)
		var col := Color(shade * 0.6, shade * 1.6, shade * 1.8)
		var base := 640.0 + 80.0 * layer
		for i in 9:
			var x := (float(i) + _rng.randf()) * W / 8.0 - 100.0
			var r := 70.0 + 120.0 * _rng.randf()
			var dome := PackedVector2Array()
			for j in 21:
				var a := PI + PI * float(j) / 20.0
				dome.append(Vector2(x + cos(a) * r, base + sin(a) * r * 1.25))
			draw_colored_polygon(dome, col)
			if _rng.randf() < 0.6:
				_poly([Vector2(-12, 0), Vector2(0, -260.0 - 200.0 * _rng.randf()), Vector2(12, 0)], Vector2(x + r * 0.6, base), 1.0, col)
			if layer == 0 and _rng.randf() < 0.5:
				draw_circle(Vector2(x, base - r * 0.6), 4.0, Color(0.4, 1.0, 0.9, 0.7))
		draw_rect(Rect2(0, base, W, H - base), col)
	for i in 120:
		draw_circle(Vector2(_rng.randf() * W, _rng.randf() * H), 1.0 + 2.0 * _rng.randf(), Color(0.7, 1.0, 0.95, 0.25))
	_bell(Vector2(420, 330), 0.5, TEAL, 7)


func _scene_pearl() -> void:
	_sky(Color(0.0, 0.03, 0.05), Color(0.01, 0.07, 0.09))
	var c := Vector2(800, 430)
	_glow(c, 620.0, TEAL, 1.0, 24)
	for i in 10:
		var a := PI * 0.15 + PI * 0.7 * float(i) / 9.0
		_strand(c + Vector2(cos(a) * 190.0, sin(a) * 190.0), Vector2(c.x + cos(a) * 500.0, 920.0), -60.0, Color(0.2, 0.6, 0.6, 0.8), 3.0)
	draw_circle(c, 200.0, Color(0.08, 0.2, 0.24))
	_glow(c, 200.0, Color(0.9, 1.0, 0.95), 1.6, 18)
	draw_circle(c, 196.0, Color(0.75, 0.95, 0.92, 0.35))
	for i in 5:
		draw_arc(c, 60.0 + 30.0 * i, _rng.randf() * TAU, _rng.randf() * TAU + PI, 40, Color(1, 1, 1, 0.35), 2.0)
	# the lights inside: every one a life
	for i in 150:
		var a := _rng.randf() * TAU
		var d := 180.0 * sqrt(_rng.randf())
		draw_circle(c + Vector2(cos(a), sin(a)) * d, 1.0 + 2.2 * _rng.randf(), Color(1.0, 1.0, 0.9, 0.9))
	draw_arc(c, 200.0, PI * 1.05, PI * 1.6, 30, Color(1, 1, 1, 0.9), 4.0)


func _scene_web() -> void:
	_sky(Color(0.05, 0.01, 0.04), Color(0.01, 0.01, 0.03))
	_stars(200, Color(1.0, 0.85, 0.85))
	var c := Vector2(800, 460)
	var corners := [Vector2(90, 80), Vector2(1510, 110), Vector2(1480, 820), Vector2(120, 800)]
	for k in corners.size():
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		for i in 6:
			var t := float(i + 1) / 7.0
			_strand(a.lerp(c, t), b.lerp(c, t), 40.0, Color(0.8, 0.75, 0.7, 0.35), 1.5)
		_strand(a, c, 30.0, Color(0.95, 0.9, 0.85, 0.85), 3.0)
		_glow(a, 120.0, BLOOD, 1.2, 10)
		_spider(a, 1.6, Color(0.08, 0.02, 0.03))
	_glow(c, 260.0, Color(0.5, 0.7, 1.0), 0.5)
	_sovereign(c, 0.7, Color(0.26, 0.3, 0.4), true, 0.08)
	for i in 5:
		var p := c + Vector2(-200.0 + 100.0 * i, -30.0 + 12.0 * (i % 2))
		_strand(p, p + Vector2(-60.0 + 30.0 * i, -330.0), -20.0, Color(0.95, 0.9, 0.85, 0.6), 2.0)


func _web_map(alive: float) -> void:
	_sky(Color(0.015, 0.02, 0.05), Color(0.03, 0.02, 0.05))
	for i in 9:
		draw_line(Vector2(0, 100.0 * i), Vector2(W, 100.0 * i), Color(0.3, 0.4, 0.6, 0.12), 1.0)
	for i in 16:
		draw_line(Vector2(100.0 * i, 0), Vector2(100.0 * i, H), Color(0.3, 0.4, 0.6, 0.12), 1.0)
	_stars(160, Color(0.8, 0.85, 1.0))
	var nest := Vector2(1180, 300)
	var suns: Array = []
	for i in 26:
		suns.append(Vector2(120.0 + 1360.0 * _rng.randf(), 90.0 + 720.0 * _rng.randf()))
	suns[0] = Vector2(300, 640)   # Sol
	suns[1] = Vector2(860, 560)   # Lantern
	for i in suns.size():
		var s: Vector2 = suns[i]
		var cut := _rng.randf() > alive
		var col := Color(0.9, 0.2, 0.25, 0.75)
		if cut:
			col = Color(0.4, 0.3, 0.35, 0.25)
		var mid := s.lerp(nest, 0.5) + Vector2(0, -60.0 + 120.0 * _rng.randf())
		var pts := PackedVector2Array()
		for j in 21:
			var t := float(j) / 20.0
			if cut and j % 4 == 3:
				if pts.size() > 1:
					draw_polyline(pts, col, 1.5)
				pts = PackedVector2Array()
				continue
			pts.append(s.lerp(mid, t).lerp(mid.lerp(nest, t), t))
		if pts.size() > 1:
			draw_polyline(pts, col, 2.0 if not cut else 1.5)
		if cut:
			_glow(s, 46.0, GOLD, 1.3, 8)
			draw_circle(s, 5.0, Color(1.0, 0.95, 0.8))
		else:
			_glow(s, 30.0, Color(0.8, 0.4, 0.3), 0.9, 6)
			draw_circle(s, 4.0, Color(0.8, 0.55, 0.45))
			draw_arc(s, 11.0, 0, TAU, 16, Color(0.05, 0.0, 0.02), 3.0)
	_glow(nest, 150.0 * (0.4 + 0.6 * alive), BLOOD, 1.4, 14)
	_spider(nest, 2.2, Color(0.1, 0.02, 0.04), alive > 0.5)
	draw_arc(suns[0], 22.0, 0, TAU, 24, Color(0.6, 0.8, 1.0, 0.9), 2.0)
	draw_line(suns[0] + Vector2(22, 0), suns[0] + Vector2(70, 0), Color(0.6, 0.8, 1.0, 0.9), 2.0)


func _scene_web_map() -> void:
	_web_map(1.0)


func _scene_web_fading() -> void:
	_web_map(0.22)


func _scene_broken_moon() -> void:
	_sky(INK, Color(0.06, 0.03, 0.05))
	_stars(260)
	var c := Vector2(900, 430)
	_glow(c, 420.0, Color(1.0, 0.5, 0.3), 0.7, 14)
	# three great pieces, and the hot core between them
	_glow(c + Vector2(-10, 20), 150.0, FIRE, 1.6, 12)
	var lit := Color(0.5, 0.47, 0.45)
	var dark := Color(0.1, 0.09, 0.1)
	_poly([Vector2(-20, -40), Vector2(-60, -250), Vector2(-200, -200), Vector2(-270, -60), Vector2(-250, 60), Vector2(-90, 30)], c + Vector2(-50, -20), 1.0, lit)
	_poly([Vector2(-90, 30), Vector2(-250, 60), Vector2(-200, 180), Vector2(-60, 250), Vector2(-10, 90)], c + Vector2(-60, 30), 1.0, dark.lightened(0.1))
	_poly([Vector2(20, -50), Vector2(40, -260), Vector2(190, -210), Vector2(270, -70), Vector2(120, -10)], c + Vector2(60, -40), 1.0, lit.darkened(0.25))
	_poly([Vector2(30, 30), Vector2(140, 10), Vector2(280, 50), Vector2(230, 190), Vector2(90, 260), Vector2(20, 130)], c + Vector2(70, 50), 1.0, dark)
	for i in 40:
		var a := _rng.randf() * TAU
		_chunk(c + Vector2(cos(a), sin(a)) * (300.0 + 300.0 * _rng.randf()), 6.0 + 22.0 * _rng.randf(), dark.lightened(0.2 * _rng.randf()), 5)
	# the hunt: brood ships running, hunters on them
	for i in 4:
		var p := Vector2(250.0 + 90.0 * i, 650.0 - 30.0 * i)
		_capsule(p, 34.0, 80.0, Color(0.16, 0.08, 0.1), PI * 0.5 + 0.3)
		draw_circle(p, 3.0, Color(1.0, 0.7, 0.4))
	for i in 7:
		var p := Vector2(120.0 + 60.0 * i + 40.0 * _rng.randf(), 780.0 - 20.0 * i + 50.0 * _rng.randf())
		_spider(p, 0.6, Color(0.05, 0.01, 0.02))
		draw_line(p, p + Vector2(140, -90), Color(1.0, 0.3, 0.3, 0.5), 1.5)
	for i in 5:
		_glow(Vector2(280.0 + 80.0 * i, 640.0 - 26.0 * i) + Vector2(_rng.randf() * 40.0, _rng.randf() * 40.0), 30.0, FIRE, 1.4, 6)


func _scene_nebula() -> void:
	_sky(Color(0.01, 0.06, 0.05), Color(0.0, 0.02, 0.03))
	for i in 46:
		var p := Vector2(_rng.randf() * W, _rng.randf() * H)
		var g := _rng.randf()
		_glow(p, 160.0 + 320.0 * _rng.randf(), Color(0.1 + 0.2 * g, 0.5 + 0.3 * g, 0.4 + 0.2 * (1.0 - g), 1.0), 0.35, 8)
	for i in 14:
		var p := Vector2(_rng.randf() * W, _rng.randf() * H)
		_glow(p, 120.0 + 200.0 * _rng.randf(), Color(0, 0.01, 0.02), 2.2, 8)
	# something very long, a long way off
	_poly([Vector2(-420, 0), Vector2(-360, -14), Vector2(300, -26), Vector2(420, -60), Vector2(440, 0), Vector2(420, 60), Vector2(300, 26), Vector2(-360, 14)],
		Vector2(1050, 260), 1.0, Color(0.0, 0.05, 0.05, 0.7), 0.12)
	_glow(Vector2(640, 212), 40.0, BLOOD, 1.2, 8)
	# the fleet, lamps lit, feeling its way
	_sovereign(Vector2(700, 600), 0.5, Color(0.03, 0.09, 0.09), true, 0.0, false)
	for i in 6:
		var p := Vector2(350.0 + 110.0 * i, 720.0 + 30.0 * sin(float(i)))
		_wedge(p, 1.0, Color(0.02, 0.07, 0.07), PI)
		draw_polygon([p, p + Vector2(-170, -34), p + Vector2(-170, 34)], [Color(1, 1, 0.8, 0.3), Color(1, 1, 0.8, 0), Color(1, 1, 0.8, 0)])


func _scene_ephyra() -> void:
	_sky(Color(0.03, 0.03, 0.05), Color(0.06, 0.05, 0.06))
	for i in 9:
		var x := 100.0 + 175.0 * i
		draw_line(Vector2(x, 0), Vector2(x + (x - 800.0) * 0.25, H), Color(0.1, 0.1, 0.13), 14.0)
	draw_rect(Rect2(0, 740, W, 160), Color(0.06, 0.06, 0.08))
	var c := Vector2(800, 470)
	# the cradle arms
	for side in [-1.0, 1.0]:
		draw_line(Vector2(c.x + side * 520.0, 900.0), Vector2(c.x + side * 300.0, 540.0), Color(0.2, 0.22, 0.28), 26.0)
		draw_line(Vector2(c.x + side * 300.0, 540.0), Vector2(c.x + side * 150.0, 560.0), Color(0.2, 0.22, 0.28), 18.0)
		draw_circle(Vector2(c.x + side * 300.0, 540.0), 22.0, Color(0.3, 0.33, 0.4))
	_glow(c, 420.0, TEAL, 0.9, 20)
	_bell(c, 0.95, TEAL, 5)
	draw_circle(c + Vector2(0, -28), 9.0, Color(1, 1, 1))
	# people, keeping their distance
	for i in 5:
		_person(Vector2(170.0 + 70.0 * i, 860.0), 150.0 + 20.0 * _rng.randf(), Color(0.02, 0.02, 0.03))
	_person(Vector2(1180, 870), 190.0, Color(0.02, 0.02, 0.03))


func _wheel(c: Vector2, r: float, color: Color, spokes := 12, width := 26.0) -> void:
	draw_arc(c, r, 0.0, TAU, 96, color, width)
	draw_arc(c, r * 0.42, 0.0, TAU, 64, color, width * 0.6)
	for i in spokes:
		var a := TAU * float(i) / float(spokes) + 0.13
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.42, c + Vector2(cos(a), sin(a)) * r, color, width * 0.35)
		draw_line(c + Vector2(cos(a), sin(a)) * r, c + Vector2(cos(a + 0.06), sin(a + 0.06)) * r * 1.16, color, width * 0.5)


func _scene_anchor_star() -> void:
	_sky(Color(0.05, 0.03, 0.02), Color(0.02, 0.02, 0.04))
	_stars(200)
	var star := Vector2(1040, 420)
	_sun(star, 150.0)
	var a := Vector2(600, 470)
	# three tethers, drinking
	for i in 3:
		var from := star + Vector2(-120, -100.0 + 100.0 * i)
		var to := a + Vector2(cos(-0.6 + 0.6 * i), sin(-0.6 + 0.6 * i)) * 210.0
		_strand(from, to, 30.0, Color(1.0, 0.8, 0.45, 0.9), 5.0)
		_strand(from, to, 30.0, Color(1.0, 1.0, 0.9, 0.9), 1.5)
		_glow(to, 40.0, GOLD, 1.4, 8)
	_wheel(a, 210.0, Color(0.03, 0.025, 0.03))
	draw_arc(a, 222.0, -0.9, 0.9, 40, Color(1.0, 0.8, 0.5, 0.8), 3.0)
	draw_circle(a, 30.0, Color(0.03, 0.025, 0.03))
	_glow(a, 60.0, WOUND, 1.4, 8)
	# the strand running away into the dark
	_strand(a + Vector2(-210, 0), Vector2(-40, 240), 60.0, Color(0.7, 0.3, 0.9, 0.7), 4.0)
	_sovereign(Vector2(330, 760), 0.34, Color(0.16, 0.15, 0.16))
	for i in 5:
		_wedge(Vector2(470.0 + 40.0 * i, 720.0 - 24.0 * i), 0.8, Color(0.2, 0.18, 0.18), -0.5)


func _scene_skethra_fleet() -> void:
	_sky(Color(0.08, 0.01, 0.03), Color(0.01, 0.0, 0.02))
	_stars(120, Color(1.0, 0.8, 0.8))
	_glow(Vector2(800, 200), 700.0, BLOOD, 0.5, 16)
	for row in 9:
		var t := float(row) / 8.0
		var s := lerpf(0.22, 1.9, t * t)
		var y := lerpf(170.0, 760.0, t * t)
		var n := int(lerpf(40.0, 5.0, t))
		for i in n:
			var x := (float(i) + 0.5 + (_rng.randf() - 0.5) * 0.5) * W / float(n)
			var shade := lerpf(0.16, 0.02, t)
			_spider(Vector2(x, y + (_rng.randf() - 0.5) * 30.0 * s), s, Color(shade, shade * 0.3, shade * 0.4), row > 3)
	# her carrier, behind them all
	_poly([Vector2(-330, 20), Vector2(-200, -50), Vector2(0, -80), Vector2(200, -50), Vector2(330, 20), Vector2(200, 60), Vector2(-200, 60)],
		Vector2(800, 120), 1.0, Color(0.14, 0.03, 0.05))
	for i in 8:
		draw_circle(Vector2(660.0 + 40.0 * i, 110.0), 4.0, BLOOD)


func _scene_aurelia() -> void:
	_sky(INK, Color(0.02, 0.04, 0.09))
	_stars(320)
	var c := Vector2(860, 480)
	_glow(c, 520.0, Color(0.4, 0.7, 1.0), 0.7, 16)
	draw_circle(c, 320.0, SEA)
	for i in 7:
		_chunk(c + Vector2(-230.0 + 300.0 * _rng.randf(), -200.0 + 400.0 * _rng.randf()), 40.0, Color(0.16, 0.5, 0.42), 8)
	for i in 9:
		var y := -0.8 + 1.6 * float(i) / 8.0
		_band(c, 320.0, y, y + 0.02 + 0.03 * _rng.randf(), Color(1, 1, 1, 0.22 + 0.2 * _rng.randf()), -0.12)
	# the night side
	var na := Vector2(1, 0.35).angle()
	var night := PackedVector2Array()
	for i in 41:
		var a2 := -PI * 0.5 + PI * float(i) / 40.0
		night.append(c + Vector2(cos(a2), sin(a2)).rotated(na) * 321.0)
	for i in 41:
		var a2 := PI * 0.5 - PI * float(i) / 40.0
		night.append(c + Vector2(0.45 * cos(a2), sin(a2)).rotated(na) * 321.0)
	draw_colored_polygon(night, Color(0.01, 0.03, 0.09, 0.93))
	_band(c, 320.0, -1.0, -0.86, Color(0.95, 0.98, 1.0, 0.9), 0.2)
	draw_arc(c, 322.0, PI * 0.7, PI * 1.55, 50, Color(0.7, 0.9, 1.0, 0.9), 3.0)
	# a thin ring, and the pickets on it
	var pts := PackedVector2Array()
	for i in 81:
		var a := TAU * float(i) / 80.0
		var q := Vector2(cos(a) * 560.0, sin(a) * 90.0).rotated(-0.22)
		if sin(a) < 0.0 and absf(cos(a)) < 0.56:
			if pts.size() > 1:
				draw_polyline(pts, Color(0.8, 0.85, 0.9, 0.6), 3.0)
			pts = PackedVector2Array()
			continue
		pts.append(c + q)
	if pts.size() > 1:
		draw_polyline(pts, Color(0.8, 0.85, 0.9, 0.6), 3.0)
	for a in [0.5, 2.3, 3.6]:
		var p := c + Vector2(cos(a) * 560.0, sin(a) * 90.0).rotated(-0.22)
		_glow(p, 30.0, BLOOD, 1.4, 6)
		_spider(p, 0.5, Color(0.06, 0.01, 0.02))
	_sun(Vector2(180, 150), 26.0, Color(1.0, 0.95, 0.85), Color(0.9, 0.75, 0.5))


func _scene_sea_glow() -> void:
	_sky(INK, Color(0.02, 0.1, 0.14))
	_stars(200, Color(0.85, 1.0, 0.95), Rect2(0, 0, W, 420))
	var c := Vector2(800, 2700)
	_glow(Vector2(800, 760), 900.0, TEAL, 0.7, 18)
	draw_circle(c, 2100.0, Color(0.02, 0.1, 0.16))
	draw_arc(c, 2100.0, PI * 1.3, PI * 1.7, 80, Color(0.6, 1.0, 0.95, 0.9), 4.0)
	for i in 36:
		var p := Vector2(_rng.randf() * W, 640.0 + 260.0 * _rng.randf())
		_glow(p, 60.0 + 150.0 * _rng.randf(), TEAL, 0.9, 8)
	for i in 14:
		_cloud(Vector2(_rng.randf() * W, 680.0 + 200.0 * _rng.randf()), 260.0 + 200.0 * _rng.randf(), Color(0.9, 1.0, 1.0, 0.22))
	# the shoal, rising
	for i in 28:
		var x := 80.0 + 1440.0 * _rng.randf()
		var y := 150.0 + 520.0 * _rng.randf()
		var s := 0.1 + 0.3 * pow((y - 150.0) / 520.0, 1.5)
		draw_polygon([Vector2(x - 6.0 * s * 10.0, y), Vector2(x + 6.0 * s * 10.0, y), Vector2(x, 820.0)],
			[Color(0.6, 1.0, 0.95, 0.35), Color(0.6, 1.0, 0.95, 0.35), Color(0.6, 1.0, 0.95, 0.0)])
		_bell(Vector2(x, y), s, TEAL, 4)
	_sovereign(Vector2(300, 150), 0.26, Color(0.1, 0.14, 0.2))


func _scene_great_loom() -> void:
	_sky(Color(0.04, 0.01, 0.03), Color(0.07, 0.02, 0.02))
	_stars(160, Color(1.0, 0.85, 0.8))
	var c := Vector2(800, 450)
	_glow(c, 620.0, Color(0.8, 0.25, 0.1), 0.9, 20)
	draw_circle(c, 180.0, Color(0.75, 0.32, 0.12))
	draw_circle(c, 165.0, Color(0.9, 0.5, 0.2))
	for i in 5:
		_chunk(c + Vector2((_rng.randf() - 0.5) * 200.0, (_rng.randf() - 0.5) * 200.0), 50.0, Color(0.3, 0.08, 0.05, 0.8), 8)
	var iron := Color(0.03, 0.015, 0.02)
	_wheel(c, 360.0, iron, 16, 30.0)
	draw_arc(c, 260.0, 0.0, TAU, 96, iron, 10.0)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var p := c + Vector2(cos(a), sin(a)) * 360.0
		_poly([Vector2(-26, 0), Vector2(0, -190), Vector2(26, 0), Vector2(0, 40)], p, 1.0, iron, a + PI * 0.5)
		_glow(p + Vector2(cos(a), sin(a)) * 170.0, 40.0, BLOOD, 1.5, 8)
	for i in 30:
		var a := TAU * float(i) / 30.0
		_strand(c + Vector2(cos(a), sin(a)) * 375.0, c + Vector2(cos(a), sin(a)) * 1200.0, 30.0, Color(0.8, 0.3, 0.3, 0.3), 1.5)
	draw_circle(c, 46.0, iron)
	_glow(c, 70.0, WOUND, 1.6, 8)
	_sovereign(Vector2(230, 800), 0.24, Color(0.12, 0.1, 0.12))


func _scene_landing() -> void:
	_sky(Color(0.05, 0.12, 0.3), Color(0.85, 0.92, 0.95), Color(0.3, 0.55, 0.8), 0.55)
	_stars(60, Color(1, 1, 1), Rect2(0, 0, W, 200))
	_glow(Vector2(1250, 250), 520.0, Color(1.0, 1.0, 0.95), 1.0, 18)
	draw_circle(Vector2(1250, 250), 42.0, Color(1, 1, 1))
	# the sea and its islands
	draw_polygon([Vector2(0, 700), Vector2(W, 700), Vector2(W, H), Vector2(0, H)],
		[Color(0.55, 0.8, 0.85), Color(0.55, 0.8, 0.85), Color(0.08, 0.35, 0.5), Color(0.08, 0.35, 0.5)])
	for i in 7:
		var x := 100.0 + 220.0 * i + 80.0 * _rng.randf()
		var r := 50.0 + 90.0 * _rng.randf()
		var isle := PackedVector2Array()
		for j in 13:
			var a := PI + PI * float(j) / 12.0
			isle.append(Vector2(x + cos(a) * r, 712.0 + 20.0 * (i % 3) + sin(a) * r * 0.25))
		draw_colored_polygon(isle, Color(0.16, 0.3, 0.26))
	for i in 16:
		_cloud(Vector2(_rng.randf() * W, 400.0 + 260.0 * _rng.randf()), 280.0 + 260.0 * _rng.randf(), Color(1, 1, 1, 0.4))
	# arks coming down on their fire
	for i in 5:
		var p := Vector2(260.0 + 230.0 * i, 190.0 + 90.0 * i)
		draw_polygon([p + Vector2(-16, -30), p + Vector2(16, -30), p + Vector2(180, -520)],
			[Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0)])
		_capsule(p, 46.0, 150.0, Color(0.14, 0.15, 0.2), 0.32 + PI)
		_glow(p + Vector2(-26, 76), 50.0, GOLD, 1.5, 8)


func _scene_shore() -> void:
	_sky(Color(0.45, 0.6, 0.75), Color(0.95, 0.95, 0.9), Color(0.75, 0.82, 0.88), 0.5)
	_glow(Vector2(800, 330), 700.0, Color(1, 1, 1), 1.2, 22)
	draw_circle(Vector2(800, 330), 60.0, Color(1, 1, 1))
	draw_polygon([Vector2(0, 560), Vector2(W, 560), Vector2(W, 760), Vector2(0, 760)],
		[Color(0.7, 0.88, 0.9), Color(0.7, 0.88, 0.9), Color(0.2, 0.5, 0.6), Color(0.2, 0.5, 0.6)])
	draw_polygon([Vector2(700, 560), Vector2(900, 560), Vector2(1000, 760), Vector2(600, 760)],
		[Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.1)])
	# the shore
	var sand := PackedVector2Array([Vector2(0, 900), Vector2(0, 740)])
	for i in 17:
		sand.append(Vector2(100.0 * i, 730.0 + 18.0 * sin(float(i) * 0.9)))
	sand.append(Vector2(W, 900))
	draw_colored_polygon(sand, Color(0.2, 0.19, 0.17))
	# rain, in a bright sky
	for i in 160:
		var p := Vector2(_rng.randf() * W, _rng.randf() * 700.0)
		draw_line(p, p + Vector2(-8, 34), Color(1, 1, 1, 0.35), 1.5)
	# a million people, and the first of them
	for i in 60:
		var x := _rng.randf() * W
		_person(Vector2(x, 770.0 + 18.0 * sin(x * 0.01)), 34.0 + 14.0 * _rng.randf(), Color(0.06, 0.06, 0.07))
	_person(Vector2(520, 885), 230.0, Color(0.03, 0.03, 0.04))
	_person(Vector2(640, 890), 120.0, Color(0.03, 0.03, 0.04))
	# a child's hand in hers, and the other held up to the rain
	draw_line(Vector2(566, 760), Vector2(618, 812), Color(0.03, 0.03, 0.04), 12.0)
	draw_line(Vector2(662, 812), Vector2(700, 740), Color(0.03, 0.03, 0.04), 9.0)
	# and one light that is not a star
	draw_circle(Vector2(1180, 120), 4.0, Color(1, 1, 1))
	draw_line(Vector2(1160, 120), Vector2(1200, 120), Color(1, 1, 1, 0.8), 1.5)
	draw_line(Vector2(1180, 100), Vector2(1180, 140), Color(1, 1, 1, 0.8), 1.5)


func _scene_sovereign_orbit() -> void:
	_sky(INK, Color(0.02, 0.05, 0.1))
	_stars(420)
	var c := Vector2(800, 2500)
	_glow(Vector2(800, 880), 900.0, Color(0.4, 0.7, 1.0), 0.6, 16)
	draw_circle(c, 1800.0, SEA.darkened(0.2))
	for i in 18:
		_cloud(Vector2(_rng.randf() * W, 760.0 + 140.0 * _rng.randf()), 300.0 + 260.0 * _rng.randf(), Color(1, 1, 1, 0.3))
	draw_arc(c, 1800.0, PI * 1.3, PI * 1.7, 80, Color(0.75, 0.92, 1.0, 0.95), 5.0)
	_sun(Vector2(1330, 200), 34.0, Color(1, 1, 1), Color(0.9, 0.9, 1.0))
	_sovereign(Vector2(700, 400), 1.1, Color(0.2, 0.25, 0.34), true, 0.0, false)
	for i in 40:
		var q := Vector2(-270.0 + 560.0 * _rng.randf(), -40.0 + 80.0 * _rng.randf())
		_glow(Vector2(700, 400) + q * 1.1, 10.0, Color(1.0, 0.9, 0.6), 1.5, 4)
	for i in 3:
		_bell(Vector2(1100.0 + 120.0 * i, 560.0 - 40.0 * i), 0.16, TEAL, 4)
