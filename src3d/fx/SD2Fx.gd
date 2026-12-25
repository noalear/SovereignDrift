class_name SD2Fx
extends Node3D
## Every short-lived effect in a scene, drawn by three MultiMeshes (puffs, streaks, beams) so a
## big battle costs three draw calls: explosions, impacts, muzzle flashes, tracer rounds,
## missiles, beams, shockwaves, sparks and smoke.
##
## FxModule owns one per world and feeds it from Bus signals. Anyone may call it:
##   var fx: SD2Fx = Game.modules["fx"].fx
##   fx.explosion(pos, 18.0, "solborn")
##   fx.hold_beam(self, from, to, 2.0, Color(1, 0.6, 0.2), SD2Fx.BEAM_MINING)   # call every frame

const PUFF_SHADER := "res://assets3d/shaders/fx_puff.gdshader"
const STREAK_SHADER := "res://assets3d/shaders/fx_streak.gdshader"
const BEAM_SHADER := "res://assets3d/shaders/fx_beam.gdshader"
const DEBRIS_SHADER := "res://assets3d/shaders/debris.gdshader"
const FIELD_SHADER := "res://assets3d/shaders/field_disc.gdshader"
const FIELD_GRAVWELL := 0
const FIELD_CLOAK := 1
const FIELD_GUARD := 2

const MAX_PUFFS := 2600
const MAX_STREAKS := 4096
const MAX_BEAMS := 256
const MAX_LIGHTS := 6
const MAX_DEBRIS := 700

const FIRE := 0
const SMOKE := 1
const GLOW := 2
const RING := 3
const PLASMA := 4
const STAR := 5

const BEAM_LASER := 0
const BEAM_ION := 1
const BEAM_MINING := 2
const BEAM_REPAIR := 3
const BEAM_TRACTOR := 4

## What each race's ships burn like when they die: [burst kind, tint, spark colour]
const DEATH_LOOK := {
	"solborn": [FIRE, Color(1.0, 0.6, 0.25), Color(1.6, 1.0, 0.4)],
	"pirate": [FIRE, Color(1.0, 0.5, 0.2), Color(1.6, 0.85, 0.3)],
	"ephyri": [PLASMA, Color(0.2, 1.0, 0.8), Color(0.4, 1.6, 1.3)],
	"skethra": [PLASMA, Color(1.0, 0.22, 0.12), Color(1.7, 0.4, 0.2)],
}
## Weapon fire by race: each race's guns, missiles and beams have their own hue and shape, so a
## glance at the tracers says who is shooting. A weapon that names its own "color" keeps it (the
## fleet catalog gives every race's weapons one); these hues are for weapons that do not.
const RACE_SHOT := {
	"ephyri": {"gun": Color(0.45, 2.3, 2.9), "flak": Color(1.1, 2.6, 2.4), "missile": Color(2.2, 1.0, 3.0),
		"beam": Color(0.4, 2.7, 2.3), "ion": Color(1.7, 0.8, 3.5)},
	"skethra": {"gun": Color(1.5, 3.0, 0.4), "flak": Color(2.5, 2.8, 0.45), "missile": Color(3.0, 0.65, 0.9),
		"beam": Color(1.0, 3.0, 0.45), "ion": Color(3.3, 0.5, 1.3)},
	"pirate": {"gun": Color(3.0, 1.3, 0.45), "flak": Color(2.8, 1.6, 0.6), "missile": Color(3.0, 1.0, 0.3),
		"beam": Color(3.0, 1.0, 0.25), "ion": Color(1.2, 0.7, 3.2)},
}
## Streak shape by race, as (width, length) multipliers: Ephyri throw fat plasma bolts, Skethra
## spit long thin needles.
const RACE_STREAK := {"ephyri": Vector2(1.9, 0.55), "skethra": Vector2(0.75, 1.45)}

const AABB_ALL := AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))

## > 0 makes every effect advance by this much per frame (screenshot tools on slow renderers).
static var fixed_delta := -1.0

## The SD2World whose shots this draws (null when used on its own, e.g. in a gallery).
var world: Node
## Overall detail 0.25..1: scales particle counts.
var detail := 1.0

# puffs, struct-of-arrays
var _pp: PackedVector3Array = []
var _pv: PackedVector3Array = []
var _pa: PackedFloat32Array = []
var _pl: PackedFloat32Array = []
var _ps0: PackedFloat32Array = []
var _ps1: PackedFloat32Array = []
var _pc: PackedColorArray = []
var _pcd: PackedColorArray = []     # seed, kind, rotation, intensity
var _pdrag: PackedFloat32Array = []
# streak sparks
var _sp: PackedVector3Array = []
var _sv: PackedVector3Array = []
var _sa: PackedFloat32Array = []
var _sl: PackedFloat32Array = []
var _sw: PackedFloat32Array = []
var _sc: PackedColorArray = []
# own beams: {a, b, w, c, kind, life, max}
var _beams: Array = []
var _held: Dictionary = {}
# delayed bursts: {t, pos, r, race}
var _later: Array = []
var _lights: Array[OmniLight3D] = []
var _light_t: PackedFloat32Array = []
var _light_e: PackedFloat32Array = []

# hull debris: struct-of-arrays
var _dp: PackedVector3Array = []
var _dv: PackedVector3Array = []
var _dax: PackedVector3Array = []
var _dsp: PackedFloat32Array = []
var _da: PackedFloat32Array = []
var _dl: PackedFloat32Array = []
var _ds: PackedVector3Array = []
var _dc: PackedColorArray = []
var _debris_mm: MultiMesh

var _puff_mm: MultiMesh
var _streak_mm: MultiMesh
var _beam_mm: MultiMesh
var _headless := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_rng.seed = 20261225
	if _headless:
		return
	_puff_mm = _make_mm(PUFF_SHADER, MAX_PUFFS, true)
	_streak_mm = _make_mm(STREAK_SHADER, MAX_STREAKS, false)
	_beam_mm = _make_mm(BEAM_SHADER, MAX_BEAMS, true)
	_make_debris()
	for i in MAX_LIGHTS:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = 1.4
		add_child(l)
		_lights.append(l)
		_light_t.append(0.0)
		_light_e.append(0.0)


func _make_mm(shader_path: String, count: int, custom: bool) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path)
	mat.render_priority = 2
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB_ALL
	add_child(mmi)
	return mm


func _make_debris() -> void:
	# one irregular shard, reused at different scales and spins
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a bent plate with some thickness: six corners, eight faces
	var pts := [Vector3(-0.5, -0.1, -0.32), Vector3(0.56, -0.14, -0.22), Vector3(0.12, -0.08, 0.52),
		Vector3(-0.42, 0.12, -0.24), Vector3(0.44, 0.2, -0.12), Vector3(0.06, 0.1, 0.4)]
	for f: Array in [[0, 2, 1], [3, 4, 5], [0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [2, 0, 3], [2, 3, 5]]:
		var a: Vector3 = pts[f[0]]
		var b: Vector3 = pts[f[1]]
		var c: Vector3 = pts[f[2]]
		var n := (b - a).cross(c - a).normalized()
		for v: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(DEBRIS_SHADER)
	mesh.surface_set_material(0, mat)
	_debris_mm = MultiMesh.new()
	_debris_mm.transform_format = MultiMesh.TRANSFORM_3D
	_debris_mm.use_colors = true
	_debris_mm.mesh = mesh
	_debris_mm.instance_count = MAX_DEBRIS
	_debris_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _debris_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB_ALL
	add_child(mmi)


## Tumbling shards of hull thrown out from a point.
func debris(pos: Vector3, radius: float, count: int, drift := Vector3.ZERO, glow := Color(1.0, 0.5, 0.15)) -> void:
	if _headless:
		return
	for i in count:
		if _dp.size() >= MAX_DEBRIS:
			return
		var d := _rand_dir()
		var size := radius * _rng.randf_range(0.04, 0.15)
		_dp.append(pos + d * radius * _rng.randf_range(0.1, 0.5))
		_dv.append(drift + d * radius * _rng.randf_range(0.5, 2.4))
		_dax.append(_rand_dir())
		_dsp.append(_rng.randf_range(1.0, 6.0))
		_da.append(0.0)
		_dl.append(_rng.randf_range(2.5, 6.0))
		_ds.append(Vector3(size * _rng.randf_range(0.7, 1.8), size * _rng.randf_range(0.4, 1.0), size * _rng.randf_range(0.7, 1.6)))
		_dc.append(glow)


func _step_debris(dt: float) -> void:
	var i := 0
	var n := _dp.size()
	while i < n:
		var age := _da[i] + dt
		if age >= _dl[i]:
			n -= 1
			_dp[i] = _dp[n]; _dv[i] = _dv[n]; _dax[i] = _dax[n]; _dsp[i] = _dsp[n]
			_da[i] = _da[n]; _dl[i] = _dl[n]; _ds[i] = _ds[n]; _dc[i] = _dc[n]
			continue
		_da[i] = age
		var p := _dp[i] + _dv[i] * dt
		_dp[i] = p
		var t := age / _dl[i]
		# shrink away over the last fifth of its life instead of popping
		var k := clampf((1.0 - t) * 5.0, 0.0, 1.0)
		var b := Basis(_dax[i], age * _dsp[i]).scaled_local(_ds[i] * k)
		_debris_mm.set_instance_transform(i, Transform3D(b, p))
		var c := _dc[i]
		c.a = clampf(1.0 - t * 1.6, 0.0, 1.0)
		_debris_mm.set_instance_color(i, c)
		i += 1
	_dp.resize(n); _dv.resize(n); _dax.resize(n); _dsp.resize(n)
	_da.resize(n); _dl.resize(n); _ds.resize(n); _dc.resize(n)
	_debris_mm.visible_instance_count = n


## A ship earned a rank: a quick crown of light in its colours.
func promotion(pos: Vector3, radius: float, color: Color) -> void:
	if _headless:
		return
	var c := Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0)).lerp(Color(1.0, 0.9, 0.5), 0.4)
	ring(pos, radius * 5.0, c, 0.7, 0.35)
	flash(pos, radius * 3.0, c, 0.3, 0.5)
	for i in int(8 * detail):
		var a := TAU * float(i) / 8.0
		var d := Vector3(cos(a), 0.9, sin(a)).normalized()
		puff(STAR, pos + d * radius * 0.6, d * radius * 2.2, 0.8, radius * 0.5, radius * 0.1, c, 0.9, 1.5)


## Trailing smoke and the odd lick of fire from a badly hurt hull.
func damage_smoke(pos: Vector3, radius: float, drift: Vector3, damage: float) -> void:
	if _headless:
		return
	var d := _rand_dir()
	var at := pos + d * radius * 0.45
	puff(SMOKE, at, drift * 0.3 + d * radius * 0.15, _rng.randf_range(1.2, 2.2), radius * 0.25, radius * 0.9,
		Color(0.1, 0.09, 0.08), 0.8, 0.5)
	if damage > 0.6 and _rng.randf() < damage:
		puff(FIRE, at, drift * 0.3 + d * radius * 0.3, _rng.randf_range(0.35, 0.7), radius * 0.15, radius * 0.45,
			Color(1.0, 0.6, 0.25), 0.8, 1.5)
		if _rng.randf() < 0.5:
			spark(at, d * radius * _rng.randf_range(2.0, 5.0), _rng.randf_range(0.3, 0.7), clampf(radius * 0.03, 0.2, 0.8))


# ------------------------------------------------------------------ building blocks

func puff(kind: int, pos: Vector3, vel: Vector3, life: float, size0: float, size1: float,
		color := Color.WHITE, intensity := 1.0, drag := 0.0) -> void:
	if _headless or _pp.size() >= MAX_PUFFS:
		return
	_pp.append(pos)
	_pv.append(vel)
	_pa.append(0.0)
	_pl.append(maxf(life, 0.02))
	_ps0.append(size0)
	_ps1.append(size1)
	_pc.append(color)
	_pcd.append(Color(_rng.randf() * 50.0, float(kind), _rng.randf() * TAU, intensity))
	_pdrag.append(drag)


func spark(pos: Vector3, vel: Vector3, life: float, width: float, color := Color(1.6, 1.0, 0.4)) -> void:
	if _headless or _sp.size() >= 1500:
		return
	_sp.append(pos)
	_sv.append(vel)
	_sa.append(0.0)
	_sl.append(maxf(life, 0.02))
	_sw.append(width)
	_sc.append(color)


func flash(pos: Vector3, size: float, color := Color(1.0, 0.85, 0.6), life := 0.22, intensity := 3.0) -> void:
	puff(GLOW, pos, Vector3.ZERO, life, size, size * 1.6, color, intensity)


func ring(pos: Vector3, size: float, color := Color(1.0, 0.8, 0.55), life := 0.7, intensity := 1.5) -> void:
	puff(RING, pos, Vector3.ZERO, life, size, size, color, intensity)


## A beam that lasts `life` seconds and fades out.
func beam(a: Vector3, b: Vector3, width: float, color: Color, kind := BEAM_LASER, life := 0.3) -> void:
	if _headless:
		return
	_beams.append({"a": a, "b": b, "w": width, "c": color, "kind": kind, "life": life, "max": life})


## A beam that stays while you keep calling this every frame with the same key
## (mining cutters, repair streams, tractor beams).
func hold_beam(key: Variant, a: Vector3, b: Vector3, width: float, color: Color, kind := BEAM_MINING) -> void:
	if _headless:
		return
	_held[key] = {"a": a, "b": b, "w": width, "c": color, "kind": kind, "seen": 2}


func light(pos: Vector3, color: Color, energy: float, reach: float, life := 0.5) -> void:
	if _headless:
		return
	var best := 0
	for i in MAX_LIGHTS:
		if _light_t[i] <= 0.0:
			best = i
			break
		if _light_t[i] < _light_t[best]:
			best = i
	var l := _lights[best]
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.visible = true
	_light_t[best] = life
	_light_e[best] = energy / maxf(life, 0.01)


func _rand_dir() -> Vector3:
	var z := _rng.randf_range(-1.0, 1.0)
	var a := _rng.randf() * TAU
	var r := sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(r * cos(a), z, r * sin(a))


# ------------------------------------------------------------------ recipes

## A ship-killing blast sized to the ship's radius. Big ships break up in stages.
func explosion(pos: Vector3, radius: float, race := "solborn", drift := Vector3.ZERO) -> void:
	if _headless:
		return
	if radius >= 14.0:
		# secondaries along the hull, then the main blast
		var n := int(clampf(radius / 6.0, 3.0, 14.0))
		var span := clampf(0.5 + radius / 60.0, 0.7, 2.6)
		for i in n:
			_later.append({"t": _rng.randf() * span, "pos": pos + _rand_dir() * radius * _rng.randf_range(0.2, 0.75),
				"r": radius * _rng.randf_range(0.18, 0.35), "race": race, "drift": drift})
		_later.append({"t": span + 0.08, "pos": pos, "r": radius, "race": race, "drift": drift, "final": true})
		_burst(pos, radius * 0.4, race, drift, false)
	else:
		_burst(pos, radius, race, drift, true)


func _burst(pos: Vector3, r: float, race: String, drift: Vector3, final: bool) -> void:
	var look: Array = DEATH_LOOK.get(race, DEATH_LOOK["solborn"])
	var kind: int = look[0]
	var tint: Color = look[1]
	var spark_c: Color = look[2]
	var slow := sqrt(r)
	var n := int(clampf(3.0 + r * 0.55, 4.0, 26.0) * detail)
	# big blasts stack many puffs: dim each one so the core stays fire, not a white disc
	var dim := clampf(sqrt(4.0 / float(maxi(n, 1))), 0.4, 1.0)
	flash(pos, r * 3.0, tint.lerp(Color.WHITE, 0.3), 0.14 + slow * 0.03, 0.55 * dim)
	for i in n:
		var d := _rand_dir()
		var off := d * r * _rng.randf_range(0.0, 0.45)
		var life := _rng.randf_range(0.55, 1.1) * (0.6 + slow * 0.22)
		puff(kind, pos + off, drift + d * r * _rng.randf_range(0.25, 0.9) / life, life,
			r * _rng.randf_range(0.5, 0.9), r * _rng.randf_range(1.6, 2.6), tint, _rng.randf_range(0.7, 1.1) * dim, 1.6)
	var ns := int(clampf(6.0 + r * 1.6, 8.0, 70.0) * detail)
	for i in ns:
		var d2 := _rand_dir()
		var sp := r * _rng.randf_range(2.5, 8.0) / (0.5 + slow * 0.2)
		spark(pos + d2 * r * 0.2, drift + d2 * sp, _rng.randf_range(0.4, 1.1) * (0.6 + slow * 0.2),
			clampf(r * 0.07, 0.25, 1.6), spark_c)
	if final or r >= 5.0:
		if final and r >= 6.0:
			ring(pos, r * 8.0, tint.lerp(Color.WHITE, 0.3), 0.5 + slow * 0.08, 0.1)
		light(pos, tint, 2.0 + r * 0.06, r * 8.0 + 30.0, 0.5 + slow * 0.05)
	if final:
		debris(pos, r, int(clampf(r * 1.5, 6.0, 70.0) * detail), drift, spark_c)
		# lingering smoke and embers
		var m := int(clampf(r * 0.3, 2.0, 12.0) * detail)
		for i in m:
			var d3 := _rand_dir()
			puff(SMOKE, pos + d3 * r * 0.4, drift + d3 * r * 0.12, _rng.randf_range(2.0, 3.6),
				r * 1.0, r * 2.6, Color(0.12, 0.1, 0.09), 1.0, 0.4)
		for i in m:
			var d4 := _rand_dir()
			puff(GLOW, pos + d4 * r * 0.5, drift + d4 * r * 0.5, _rng.randf_range(0.8, 2.0),
				r * 0.3, r * 0.1, spark_c, 0.5, 0.8)


## A shot landing. `kind` is the weapon kind: gun, flak, missile, beam or ion.
func impact(pos: Vector3, kind: String, color: Color, normal := Vector3.ZERO, on_shield := false, tint := 0.0) -> void:
	if _headless:
		return
	var s := 1.0
	match kind:
		"missile":
			s = 3.4
		"ion":
			s = 3.0
		"beam":
			s = 1.6
		"flak":
			s = 2.0
	# hits seen from the far camera are drawn larger so they still register
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		s = maxf(s, cam.global_position.distance_to(pos) * 0.0032)
	var c := Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0))
	flash(pos, 3.0 * s, c, 0.14 + 0.03 * s, 0.7)
	if on_shield:
		return
	if kind == "missile" or kind == "flak":
		for i in int(3 * detail) + 1:
			var d := _rand_dir()
			puff(FIRE, pos + d * s * 0.3, d * s * 2.0, 0.45 + 0.1 * s, s * 1.2, s * 2.8, Color(1.0, 0.6, 0.25), 1.3, 2.0)
		ring(pos, s * 5.0, c, 0.35, 0.35)
	# sparks are hot metal (orange), leaning to the weapon's own colour for plasma and venom
	var spark_c := Color(1.6, 1.0, 0.45).lerp(Color(c.r * 1.7, c.g * 1.7, c.b * 1.7), tint)
	if kind == "ion":
		spark_c = Color(0.6, 1.0, 1.8).lerp(Color(c.r * 1.7, c.g * 1.7, c.b * 1.7), tint)
	var ns := int((2.0 + s * 2.0) * detail)
	for i in ns:
		var d2 := (_rand_dir() + normal * 0.8).normalized()
		spark(pos, d2 * _rng.randf_range(18.0, 60.0) * (0.6 + s * 0.3), _rng.randf_range(0.2, 0.5), 0.22 + s * 0.06,
			spark_c)


func muzzle(pos: Vector3, kind: String, color: Color, size := 1.0) -> void:
	if _headless:
		return
	var s := size
	match kind:
		"missile":
			s *= 1.6
		"ion":
			s *= 3.5
		"beam":
			s *= 1.6
	var c := Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0))
	flash(pos, 2.2 * s, c, 0.09 if kind == "gun" or kind == "flak" else 0.3, 0.9)


## Light, sparkle and a ring where a ship arrives from or leaves into hyperspace.
func jump_flash(pos: Vector3, radius: float, color := Color(0.5, 0.8, 1.0)) -> void:
	flash(pos, radius * 6.0, color, 0.5, 1.0)
	ring(pos, radius * 9.0, color, 0.8, 0.6)
	for i in int(14 * detail):
		var d := _rand_dir()
		puff(STAR, pos + d * radius, d * radius * 1.5, _rng.randf_range(0.5, 1.1), radius * 0.8, radius * 0.2, color, 0.9, 1.0)
	light(pos, color, 3.0, radius * 10.0 + 40.0, 0.6)


## Number of live particles (for tests and budgets).
func live_count() -> int:
	return _pp.size() + _sp.size() + _beams.size() + _later.size() + _dp.size()


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	if _headless:
		return
	var dt := delta if fixed_delta <= 0.0 else fixed_delta
	if world != null and world.get("paused") == true:
		dt = 0.0
	# delayed bursts
	var li := _later.size() - 1
	while li >= 0:
		var e: Dictionary = _later[li]
		e["t"] -= dt
		if e["t"] <= 0.0:
			_burst(e["pos"], e["r"], e["race"], e["drift"], e.has("final"))
			_later.remove_at(li)
		li -= 1
	_step_puffs(dt)
	_step_debris(dt)
	_step_streaks(dt)
	_step_beams(dt)
	for i in MAX_LIGHTS:
		if _light_t[i] > 0.0:
			_light_t[i] -= dt
			if _light_t[i] <= 0.0:
				_lights[i].visible = false
			else:
				_lights[i].light_energy = _light_e[i] * _light_t[i]


func _step_puffs(dt: float) -> void:
	var i := 0
	var n := _pp.size()
	while i < n:
		var age := _pa[i] + dt
		if age >= _pl[i]:
			n -= 1
			_pp[i] = _pp[n]; _pv[i] = _pv[n]; _pa[i] = _pa[n]; _pl[i] = _pl[n]
			_ps0[i] = _ps0[n]; _ps1[i] = _ps1[n]; _pc[i] = _pc[n]; _pcd[i] = _pcd[n]; _pdrag[i] = _pdrag[n]
			continue
		_pa[i] = age
		var v := _pv[i]
		if _pdrag[i] > 0.0:
			v *= maxf(0.0, 1.0 - _pdrag[i] * dt)
			_pv[i] = v
		var p := _pp[i] + v * dt
		_pp[i] = p
		var t := age / _pl[i]
		var s := lerpf(_ps0[i], _ps1[i], 1.0 - (1.0 - t) * (1.0 - t))
		_puff_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))
		var c := _pc[i]
		c.a = t
		_puff_mm.set_instance_color(i, c)
		_puff_mm.set_instance_custom_data(i, _pcd[i])
		i += 1
	if n != _pp.size():
		_pp.resize(n); _pv.resize(n); _pa.resize(n); _pl.resize(n)
		_ps0.resize(n); _ps1.resize(n); _pc.resize(n); _pcd.resize(n); _pdrag.resize(n)
	_puff_mm.visible_instance_count = n


func _step_streaks(dt: float) -> void:
	var k := 0
	# projectiles from the sim
	if world != null and is_instance_valid(world) and world.get("shots") != null:
		var shots: Node = world.shots
		var list: Array = shots.list
		var count := mini(list.size(), MAX_STREAKS - 1600)
		for j in count:
			var s: Dictionary = list[j]
			var v: Vector3 = s["v"]
			var p: Vector3 = s["p"]
			var w: Dictionary = s["w"]
			if not s.has("fx_race"):
				s["fx_race"] = _race_of_team(int(s.get("team", -1)))
			var race: String = s["fx_race"]
			var col: Color = shot_color(w, race) * 0.5
			var kind: String = w.get("kind", "gun")
			# a round drawn from a turret starts off its true path and settles onto it in flight
			if s.has("fx_off"):
				var off: Vector3 = s["fx_off"]
				p += off
				v -= off * 3.0
				off *= maxf(0.0, 1.0 - 3.0 * dt)
				if off.length_squared() < 0.04:
					s.erase("fx_off")
				else:
					s["fx_off"] = off
			var sp := v.length()
			var dir := v / maxf(sp, 0.001)
			var width := 0.9
			var length := clampf(sp * 0.04, 6.0, 26.0)
			if kind == "missile":
				width = 1.7
				length = 9.0
				# exhaust glow trail
				var ft: float = s.get("fx_t", 0.0) - dt
				if ft <= 0.0:
					ft = 0.045
					puff(GLOW, p - dir * 3.0, -dir * 6.0, 0.55, 2.6, 0.6, Color(col.r * 0.5, col.g * 0.5, col.b * 0.5), 0.9)
				s["fx_t"] = ft
			elif kind == "flak":
				width = 0.7
				length = 7.0
			elif float(w.get("damage", 1.0)) > 30.0:
				width = 1.5
				length = clampf(sp * 0.05, 10.0, 30.0)
			if kind != "missile" and RACE_STREAK.has(race):
				var shape: Vector2 = RACE_STREAK[race]
				width *= shape.x
				length *= shape.y
			# head at p, tail behind: the quad is centred, so shift back half a length
			var basis := Basis(Vector3(width, 0, 0), Vector3(0, 1, 0), dir * length)
			_streak_mm.set_instance_transform(k, Transform3D(basis, p - dir * length * 0.5))
			col.a = 1.0
			_streak_mm.set_instance_color(k, col)
			k += 1
	# sparks
	var i := 0
	var n := _sp.size()
	while i < n:
		var age := _sa[i] + dt
		if age >= _sl[i]:
			n -= 1
			_sp[i] = _sp[n]; _sv[i] = _sv[n]; _sa[i] = _sa[n]; _sl[i] = _sl[n]; _sw[i] = _sw[n]; _sc[i] = _sc[n]
			continue
		_sa[i] = age
		var v2 := _sv[i] * maxf(0.0, 1.0 - 1.1 * dt)
		_sv[i] = v2
		var p2 := _sp[i] + v2 * dt
		_sp[i] = p2
		var sp2 := v2.length()
		var dir2 := v2 / maxf(sp2, 0.001)
		var len2 := maxf(sp2 * 0.07, _sw[i] * 1.5)
		var b2 := Basis(Vector3(_sw[i], 0, 0), Vector3(0, 1, 0), dir2 * len2)
		_streak_mm.set_instance_transform(k, Transform3D(b2, p2 - dir2 * len2 * 0.5))
		var c := _sc[i]
		var f := 1.0 - age / _sl[i]
		c.a = f * f
		_streak_mm.set_instance_color(k, c)
		k += 1
		i += 1
	if n != _sp.size():
		_sp.resize(n); _sv.resize(n); _sa.resize(n); _sl.resize(n); _sw.resize(n); _sc.resize(n)
	_streak_mm.visible_instance_count = k


func _put_beam(k: int, a: Vector3, b: Vector3, width: float, col: Color, fade: float, kind: int, seed_v: float) -> void:
	var axis := b - a
	if axis.length_squared() < 0.0001:
		axis = Vector3(0, 0, 0.01)
	_beam_mm.set_instance_transform(k, Transform3D(Basis(Vector3(width, 0, 0), Vector3(0, 1, 0), axis), a))
	col.a = fade
	_beam_mm.set_instance_color(k, col)
	_beam_mm.set_instance_custom_data(k, Color(seed_v, float(kind), 0, 0))


func _step_beams(dt: float) -> void:
	var k := 0
	if world != null and is_instance_valid(world) and world.get("shots") != null:
		for bm: Dictionary in world.shots.beams:
			if k >= MAX_BEAMS:
				break
			var w: Dictionary = bm["w"]
			var ion: bool = w.get("kind", "beam") == "ion"
			var total: float = w.get("beam_time", 0.35)
			var fade := clampf(float(bm["life"]) / maxf(total, 0.01), 0.0, 1.0)
			var col: Color = shot_color(w, _race_of_team(int(bm.get("team", -1))))
			col = Color(minf(col.r, 1.2), minf(col.g, 1.2), minf(col.b, 1.5))
			var a: Vector3 = bm.get("fx_a", bm["a"])
			var b: Vector3 = bm["b"]
			_put_beam(k, a, b, 9.0 if ion else 3.2, col, sqrt(fade), BEAM_ION if ion else BEAM_LASER, a.x * 0.13 + a.z * 0.07)
			k += 1
	var i := _beams.size() - 1
	while i >= 0:
		var e: Dictionary = _beams[i]
		e["life"] -= dt
		if e["life"] <= 0.0:
			_beams.remove_at(i)
		elif k < MAX_BEAMS:
			_put_beam(k, e["a"], e["b"], e["w"], e["c"], sqrt(float(e["life"]) / float(e["max"])), e["kind"], float(i) * 1.7)
			k += 1
		i -= 1
	for key: Variant in _held.keys():
		var h: Dictionary = _held[key]
		h["seen"] -= 1
		if h["seen"] <= 0:
			_held.erase(key)
		elif k < MAX_BEAMS:
			_put_beam(k, h["a"], h["b"], h["w"], h["c"], 1.0, h["kind"], float(hash(key) % 100))
			k += 1
	_beam_mm.visible_instance_count = k


## The colour of a weapon's fire in the hands of a race (see RACE_SHOT).
static func shot_color(w: Dictionary, race: String) -> Color:
	if not w.has("color") and RACE_SHOT.has(race):
		var by_kind: Dictionary = RACE_SHOT[race]
		var kind := str(w.get("kind", "gun"))
		if by_kind.has(kind):
			return by_kind[kind]
	var c := SD2Shots.color_of(w)
	# the fleet names plain screen colours; fire is drawn hot (about three times over white) so
	# that tracers bloom
	var top := maxf(c.r, maxf(c.g, c.b))
	if top <= 1.0 and top > 0.01:
		var gain := 2.8 / top
		c = Color(c.r * gain, c.g * gain, c.b * gain, c.a)
	return c


func _race_of_team(team_id: int) -> String:
	var t: SD2Team = world.team(team_id) if world != null and is_instance_valid(world) else null
	return t.race if t != null else ""


## A disc on the play plane marking an area-effect field (FIELD_GRAVWELL, FIELD_CLOAK, FIELD_GUARD).
## The caller parents and moves it; fade it with the material's "power".
static func make_field(kind: int, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load(FIELD_SHADER)
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("color", Color(color.r, color.g, color.b))
	mat.set_shader_parameter("power", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = radius
	return mi
