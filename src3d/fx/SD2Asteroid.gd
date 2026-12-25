class_name SD2Asteroid
extends RefCounted
## Procedural asteroids: a handful of lumpy rock meshes (built once, shared), a rock material,
## and helpers for single resource rocks and big decorative fields.

const SHADER := "res://assets3d/shaders/asteroid.gdshader"
const VARIANTS := 6
## Seam colour per resource kind.
const GAS_SHADER := "res://assets3d/shaders/gas_cloud.gdshader"
const GAS_COLORS := {"nebula": Color(0.72, 0.32, 1.0), "gas": Color(0.4, 1.0, 0.5), "salvage": Color(1.0, 0.55, 0.15)}
const MOTE_COLORS := {"nebula": Color(0.3, 0.95, 0.9), "gas": Color(0.8, 1.0, 0.6), "salvage": Color(1.0, 0.6, 0.2)}
const ORE_COLORS := {
	"ore": Color(0.25, 0.85, 1.0),
	"crystal": Color(0.7, 0.4, 1.0),
	"gas": Color(0.4, 1.0, 0.5),
	"salvage": Color(1.0, 0.7, 0.3),
	"ice": Color(0.7, 0.9, 1.0),
}

static var _meshes: Array[ArrayMesh] = []
static var _gas_material: ShaderMaterial
static var _low: Array[ArrayMesh] = []
static var _material: ShaderMaterial


static func clear_cache() -> void:
	_gas_material = null
	_meshes.clear()
	_low.clear()
	_material = null


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SD2Inst.shader(SHADER)
	return _material


## Rock mesh number `variant` (radius about 1). low = the cheap version for fields.
static func mesh(variant: int, low := false) -> ArrayMesh:
	if _meshes.is_empty():
		for i in VARIANTS:
			_meshes.append(_build(i, 3))
			_low.append(_build(i, 1))
	var v := posmod(variant, VARIANTS)
	return _low[v] if low else _meshes[v]


static func _noise(seed_v: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.frequency = 0.55
	return n


static func _build(variant: int, subdiv: int) -> ArrayMesh:
	# icosphere
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for s in subdiv:
		var cache := {}
		var nf: Array = []
		for f: Array in faces:
			var mid: Array[int] = []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not cache.has(key):
					verts.append(((verts[a] + verts[b]) * 0.5).normalized())
					cache[key] = verts.size() - 1
				mid.append(cache[key])
			nf.append([f[0], mid[0], mid[2]])
			nf.append([f[1], mid[1], mid[0]])
			nf.append([f[2], mid[2], mid[1]])
			nf.append([mid[0], mid[1], mid[2]])
		faces = nf
	# lumps, facets and a few craters
	var n := _noise(1000 + variant * 77)
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + variant
	var stretch := Vector3(rng.randf_range(0.75, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.8, 1.35))
	var craters: Array = []
	for c in 5:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		craters.append([d, rng.randf_range(0.25, 0.55), rng.randf_range(0.06, 0.16)])
	for i in verts.size():
		var v := verts[i]
		var r := 1.0 + n.get_noise_3dv(v * 1.4) * 0.42 + n.get_noise_3dv(v * 4.0 + Vector3(9, 9, 9)) * 0.1
		for c: Array in craters:
			var ang := acos(clampf(v.dot(c[0]), -1.0, 1.0))
			var cr: float = c[1]
			if ang < cr:
				var k := ang / cr
				r -= float(c[2]) * (1.0 - k * k) - float(c[2]) * 0.35 * exp(-pow((k - 1.0) * 5.0, 2.0))
		verts[i] = v * r * stretch
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if subdiv >= 2 else -1)
	for f: Array in faces:
		for k in [0, 2, 1]:
			st.add_vertex(verts[f[k]])
	st.index()
	st.generate_normals()
	return st.commit()


## One rock for a resource node: radius in world units, glowing seams by kind and richness.
static func resource_rock(radius: float, kind := "ore", richness := 1.0, variant := -1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var v := variant if variant >= 0 else int(radius * 7.3) % VARIANTS
	mi.mesh = mesh(v)
	var own: Array = []
	if SD2Inst.own_materials():
		own.append(material().duplicate())
		mi.material_override = own[0]
	else:
		mi.material_override = material()
	mi.scale = Vector3.ONE * radius * 0.85
	SD2Inst.put(mi, own, "ore", clampf(richness, 0.0, 1.0))
	var oc: Color = ORE_COLORS.get(kind, ORE_COLORS["ore"])
	SD2Inst.put(mi, own, "ore_color", Color(oc.r, oc.g, oc.b))
	SD2Inst.put(mi, own, "seed", float(v) + radius * 0.37)
	return mi


## A field of plain rocks scattered in a box or disc: MultiMeshes, one per rock shape.
##   center, extent (half sizes), count, size range. Deterministic for a given seed.
static func field(center: Vector3, extent: Vector3, count: int, min_size := 2.0, max_size := 14.0,
		seed_v := 1, keep_clear: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "AsteroidField"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var per: Array = []
	for i in VARIANTS:
		per.append([])
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 6:
		tries += 1
		var p := center + Vector3(rng.randf_range(-1, 1) * extent.x, rng.randf_range(-1, 1) * extent.y, rng.randf_range(-1, 1) * extent.z)
		var blocked := false
		for kc: Array in keep_clear:
			if p.distance_to(kc[0]) < float(kc[1]):
				blocked = true
				break
		if blocked:
			continue
		# many small, few large
		var s := lerpf(min_size, max_size, pow(rng.randf(), 3.0))
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * s)
		(per[rng.randi() % VARIANTS] as Array).append(Transform3D(b, p))
		placed += 1
	for i in VARIANTS:
		var list: Array = per[i]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh(i, true)
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, list[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


## A pocket of glowing gas for a nebula resource: torn wisps round a bright heart, with drifting motes.
## With wisps = 0 it is only the motes (used as embers round a wreck).
static func gas_cloud(radius: float, kind := "nebula", variant := 0, wisps := 16, motes := 22) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + variant * 131
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = wisps + motes
	var tint: Color = GAS_COLORS.get(kind, GAS_COLORS["nebula"])
	for i in wisps + motes:
		var mote := i >= wisps
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.55, 0.55), rng.randf_range(-1, 1))
		if d.length() > 1.0:
			d = d.normalized() * rng.randf()
		var spread := 1.5 if mote else 1.0
		var size := radius * (rng.randf_range(0.1, 0.22) if mote else rng.randf_range(1.2, 2.1) * (1.0 - 0.3 * d.length()))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), d * radius * spread))
		var c := tint.lerp(Color(0.35, 0.5, 1.0), rng.randf() * 0.45)
		if mote:
			c = MOTE_COLORS.get(kind, MOTE_COLORS["nebula"])
		mm.set_instance_color(i, c)
		mm.set_instance_custom_data(i, Color(rng.randf(), 1.0 if mote else 0.0, rng.randf_range(-0.05, 0.05),
				rng.randf_range(0.35, 0.8) if mote else rng.randf_range(0.09, 0.15)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if _gas_material == null:
		_gas_material = ShaderMaterial.new()
		_gas_material.shader = load(GAS_SHADER)
	mi.material_override = _gas_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -radius * 3.0, Vector3.ONE * radius * 6.0)
	return mi
