## SD2Shots -- projectiles and beams.
##
## Projectiles are simulated here (cheap: each one only tests its own
## target).  Core draws a plain glowing default; the fx module may set
## draw_default = false and draw its own from Bus.shot_fired / shot_hit or
## by reading `list` and `beams`.
class_name SD2Shots
extends Node3D

const MAX_DRAWN := 2048

var world: SD2World
## Each: {p: pos, v: vel, life, dmg, t: target, w: weapon def, team, from}
var list: Array = []
## Each: {a, b, life, w, team}
var beams: Array = []
var draw_default := true

var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _beam_mesh: ImmediateMesh
var _beam_mi: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		draw_default = false
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.35, 0.35, 5.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1)
	mesh.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = mesh
	_mm.instance_count = MAX_DRAWN
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.custom_aabb = AABB(Vector3(-20000, -20000, -20000), Vector3(40000, 40000, 40000))
	add_child(_mmi)
	_beam_mesh = ImmediateMesh.new()
	_beam_mi = MeshInstance3D.new()
	_beam_mi.mesh = _beam_mesh
	_beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mi.custom_aabb = _mmi.custom_aabb
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.vertex_color_use_as_albedo = true
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	add_child(_beam_mi)


static func color_of(w: Dictionary) -> Color:
	if w.has("color"):
		var c = w["color"]
		return c if c is Color else Color.html(str(c))
	match w.get("kind", "gun"):
		"ion": return Color(0.5, 0.8, 3.5)
		"beam": return Color(3.0, 0.6, 0.4)
		"missile": return Color(3.0, 1.6, 0.5)
		"flak": return Color(2.5, 2.2, 1.0)
	return Color(3.0, 2.4, 1.2)


func launch(from: SD2Unit, w: Dictionary, muzzle: Vector3, target: SD2Unit) -> void:
	var sp: float = w.get("speed", 300.0)
	var to := target.pos - muzzle
	var dist := to.length()
	# lead the target
	var tt := dist / sp
	var aim := target.pos + target.vel * tt
	var dir := (aim - muzzle).normalized()
	if float(w.get("homing", 0.0)) <= 0.0:
		# a little scatter so not every round lands
		var spread: float = w.get("spread", 0.008)
		dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	list.append({"p": muzzle, "v": dir * sp, "life": float(w.get("range", 300.0)) / sp * 1.35 + 0.2,
		"dmg": float(w.get("damage", 1.0)) * from.damage_mult, "t": target, "w": w,
		"team": from.team_id, "from": from})


func beam(a: Vector3, b: Vector3, w: Dictionary, team_id: int) -> void:
	beams.append({"a": a, "b": b, "life": float(w.get("beam_time", 0.35)), "w": w, "team": team_id})


func step(dt: float) -> void:
	var i := list.size() - 1
	while i >= 0:
		var s: Dictionary = list[i]
		s["life"] -= dt
		var t = s["t"]
		var p: Vector3 = s["p"]
		var v: Vector3 = s["v"]
		var dead: bool = s["life"] <= 0.0
		if not dead and SD2Unit.ok(t):
			var w: Dictionary = s["w"]
			var homing: float = w.get("homing", 0.0)
			if homing > 0.0:
				var want: Vector3 = (t.pos - p).normalized()
				var cur := v.normalized()
				var ang := cur.angle_to(want)
				if ang > 0.001:
					cur = cur.slerp(want, minf(1.0, homing * dt / ang)).normalized()
					v = cur * v.length()
					s["v"] = v
			var np := p + v * dt
			# closest approach of this step's segment to the target centre
			var seg := np - p
			var tl := clampf((t.pos - p).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
			var close := p + seg * tl
			var hit_r: float = t.radius * 1.1 + 1.5 + float(w.get("blast", 0.0))
			if close.distance_squared_to(t.pos) <= hit_r * hit_r:
				var mult: float = (w.get("vs", {}) as Dictionary).get(t.klass, 1.0)
				var from = s["from"]
				Bus.shot_hit.emit(w, close, t)
				t.take_damage(float(s["dmg"]) * mult * Game.damage_scale, from if SD2Unit.ok(from) else null)
				dead = true
			s["p"] = np
		elif not dead:
			s["p"] = p + v * dt
		if dead:
			list[i] = list[list.size() - 1]
			list.pop_back()
		i -= 1
	i = beams.size() - 1
	while i >= 0:
		beams[i]["life"] -= dt
		if beams[i]["life"] <= 0.0:
			beams.remove_at(i)
		i -= 1


func _process(_delta: float) -> void:
	if _mm == null:
		return
	if not draw_default:
		_mm.visible_instance_count = 0
		_beam_mesh.clear_surfaces()
		return
	var n := mini(list.size(), MAX_DRAWN)
	for i in n:
		var s: Dictionary = list[i]
		var v: Vector3 = s["v"]
		var b := SD2Formation.facing_basis(v)
		var w: Dictionary = s["w"]
		var k := 1.0
		if w.get("kind", "gun") == "missile":
			k = 2.2
		elif float(w.get("damage", 1.0)) > 30.0:
			k = 1.8
		_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(k, k, k)), s["p"]))
		_mm.set_instance_color(i, color_of(w))
	_mm.visible_instance_count = n
	_beam_mesh.clear_surfaces()
	if beams.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	_beam_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _beam_mat)
	for bm in beams:
		var a: Vector3 = bm["a"]
		var c: Vector3 = bm["b"]
		var col := color_of(bm["w"])
		col.a = clampf(float(bm["life"]) / 0.35, 0.0, 1.0)
		col = Color(col.r * col.a, col.g * col.a, col.b * col.a, 1.0)
		var along := (c - a).normalized()
		var side := along.cross((cp - a).normalized()).normalized() * (1.2 if bm["w"].get("kind", "") == "ion" else 0.5)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(a - side)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(a + side)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(c + side)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(a - side)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(c + side)
		_beam_mesh.surface_set_color(col)
		_beam_mesh.surface_add_vertex(c - side)
	_beam_mesh.surface_end()
