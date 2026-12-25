class_name SD2ShipModel
extends Node3D
## The look of one ship: faction mesh, hull material, engine plumes, trails, shield, wipes.
##
##   var m := SD2ShipModel.create("solborn", "frigate", Color(0.2, 0.5, 1.0))
##   add_child(m); m.thrust = 1.0; m.shield_hit(world_point); m.hit_flash()
##
## Ships face -Z with +Y up, in metres. SD2ShipModel.info("solborn", "frigate") gives the
## manifest entry (length, width, height, radius, tris, hardpoints) without loading a mesh.

const SHIP_DIR := "res://assets3d/ships/"
const FACTIONS: Array[String] = ["solborn", "ephyri", "skethra"]
const TEAM_COLORS := {
	"solborn": Color(0.16, 0.45, 1.0),
	"ephyri": Color(0.15, 0.95, 0.55),
	"skethra": Color(1.0, 0.16, 0.12),
}
const ENGINE_COLORS := {
	"solborn": Color(0.45, 0.72, 1.0),
	"ephyri": Color(0.35, 1.0, 0.85),
	"skethra": Color(1.0, 0.38, 0.12),
}
const HULL_SHADERS := {
	"solborn": "res://assets3d/shaders/solborn_hull.gdshader",
	"ephyri": "res://assets3d/shaders/ephyri_hull.gdshader",
	"skethra": "res://assets3d/shaders/skethra_hull.gdshader",
}
const BELL_SHADER := "res://assets3d/shaders/ephyri_bell.gdshader"
const PLUME_SHADER := "res://assets3d/shaders/engine_plume.gdshader"
const FLARE_SHADER := "res://assets3d/shaders/flare.gdshader"
const GATE_SHADER := "res://assets3d/shaders/gate.gdshader"
## Ships shorter than this get ribbon trails behind their engines.
const TRAIL_MAX_LENGTH := 50.0

static var _manifest: Dictionary = {}
static var _scenes: Dictionary = {}
static var _materials: Dictionary = {}
static var _plume_mesh: Mesh
static var _flare_mesh: Mesh

var faction := "solborn"
var ship_class := "frigate"
var data: Dictionary = {}
var mesh: MeshInstance3D
## This ship's own material copies, where the renderer has no room for per-mesh values (SD2Inst).
var _own: Array = []
var _muzzles: Dictionary = {}
var _muzzle_reach: Dictionary = {}
## Turret yaw in radians (0 = forward, positive = to starboard). Only Solborn-built hulls have
## turrets that turn; the hull shader moves them.
var aim_yaw := 0.0
var _aim_want := 0.0
const AIM_RATE := 1.6
var team_color := Color(0.16, 0.45, 1.0): set = set_team_color
## 0 = drifting, 1 = full burn. Drives nozzle glow, plume length and radiators.
var thrust := 0.35: set = set_thrust
## 0 = pristine, 1 = wrecked. Adds scorch marks and glowing cracks.
var damage := 0.0: set = set_damage
## 0 = plain, 1 = cloaked: the hull becomes a stippled ghost and the drives go dark.
var cloak := 0.0: set = set_cloak
var plumes: Array[MeshInstance3D] = []
var flares: Array[MeshInstance3D] = []
## The hyperspace window shown during a wipe; turn off for build-in sweeps.
var show_gate := true
var _gate: MeshInstance3D
var trails: Array[Node3D] = []
var shield: SD2Shield
var _flash := 0.0
var _wiping := false
var _wipe_t := 0.0
var _wipe_len := 1.0
var _wipe_in := true
var _wipe_bow := true
var _wipe_glow := Color(0.4, 0.8, 1.0)
var _plume_color := Color.WHITE


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		var f := FileAccess.open(SHIP_DIR + "manifest.json", FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_manifest = parsed
	return _manifest


## Manifest entry for a ship, or {} if there is no such ship.
static func info(p_faction: String, p_class: String) -> Dictionary:
	return manifest().get(p_faction + "/" + p_class, {})


static func classes(p_faction: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in manifest().keys():
		if key.begins_with(p_faction + "/"):
			out.append(key.get_slice("/", 1))
	out.sort()
	return out


static func has_ship(p_faction: String, p_class: String) -> bool:
	return manifest().has(p_faction + "/" + p_class)


## fx_level: 0 = mesh only, 1 = light (engine flares and one trail, for swarms of fighters),
## 2 = full (plumes, flares, trails).
## Drop cached scenes and materials (called on exit: statics holding Resources crash Godot).
static func clear_cache() -> void:
	_scenes.clear()
	_materials.clear()
	_plume_mesh = null
	_flare_mesh = null
	_manifest = {}


## Set a per-ship shader value (team colour, thrust, damage...), whichever way this renderer
## carries them. See SD2Inst.
func put(param: StringName, value: Variant) -> void:
	if mesh != null:
		SD2Inst.put(mesh, _own, param, value)


## Read back a per-ship shader value.
func got(param: StringName) -> Variant:
	if mesh == null:
		return null
	if _own.is_empty():
		return mesh.get_instance_shader_parameter(param)
	return (_own[0] as ShaderMaterial).get_shader_parameter(param)


static func create(p_faction: String, p_class: String, p_team := Color(0, 0, 0, 0), fx_level := 2) -> SD2ShipModel:
	var m := SD2ShipModel.new()
	m.setup(p_faction, p_class, p_team, fx_level)
	return m


## A dead hull for a wreck resource: burnt through, dark, and broken off along a slanted tear.
static func wreck(p_faction: String, p_class: String, variant := 0) -> SD2ShipModel:
	var m := SD2ShipModel.new()
	m.setup(p_faction, p_class, Color(0.12, 0.12, 0.12), 0)
	for p in m.plumes:
		p.free()
	for f in m.flares:
		f.free()
	m.plumes.clear()
	m.flares.clear()
	m.thrust = 0.0
	m.damage = 1.0
	if m.shield != null:
		m.shield.visible = false
	if m.mesh:
		var c: Array = m.data.get("center", [0, 0, 0])
		var length: float = m.data.get("length", 50.0)
		var side := 1.0 if variant % 2 == 0 else -1.0
		var n := Vector3(0.38 * (1.0 if variant % 3 == 0 else -1.0), 0.22, side).normalized()
		var at := Vector3(c[0], c[1], c[2] + side * length * (0.08 + 0.05 * float(variant % 4)))
		m.put("clip_plane", Vector4(n.x, n.y, n.z, n.dot(at)))
		m.put("clip_glow", Color(0.3, 0.09, 0.02))
		# embers still drifting off the hulk, so a wreck can be spotted against the dark
		var embers := SD2Asteroid.gas_cloud(length * 0.3, "salvage", variant, 0, 9)
		embers.position = Vector3(c[0], c[1], c[2])
		m.add_child(embers)
	return m


## A rendered portrait of a ship for the interface (256 px, transparent), or null if there is none.
## Made by tools/sd2/fx_icons.gd.
static func icon(p_faction: String, p_class: String) -> Texture2D:
	var path := "res://assets3d/icons/%s/%s.png" % [p_faction, p_class]
	if not ResourceLoader.exists(path):
		path = "res://assets3d/icons/%s/%s.png" % [mesh_faction(p_faction), p_class]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Pirates fly captured Solborn hulls under their own paint.
static func mesh_faction(p_faction: String) -> String:
	return "solborn" if p_faction == "pirate" else p_faction


static func hull_material(p_faction: String, bell := false) -> ShaderMaterial:
	var key := p_faction + ("/bell" if bell else "")
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = SD2Inst.shader(BELL_SHADER if bell else HULL_SHADERS.get(mesh_faction(p_faction), HULL_SHADERS["solborn"]))
		if p_faction == "pirate":
			# rusted, patched plating and furnace-orange drives
			mat.set_shader_parameter("hull_color", Color(0.5, 0.37, 0.28))
			mat.set_shader_parameter("trim_color", Color(0.3, 0.26, 0.23))
			mat.set_shader_parameter("glow_color", Color(1.0, 0.55, 0.15))
			mat.set_shader_parameter("engine_color", Color(1.0, 0.5, 0.15))
			mat.set_shader_parameter("window_color", Color(1.0, 0.45, 0.2))
			mat.set_shader_parameter("rim_color", Color(0.7, 0.4, 0.2))
			mat.set_shader_parameter("rust", 1.0)
		if not bell and RenderingServer.get_current_rendering_method() == "gl_compatibility":
			# the fallback renderer gives almost no ambient light: hulls carry more of their own
			mat.set_shader_parameter("self_light", 0.22)
		_materials[key] = mat
	return _materials[key]


func setup(p_faction: String, p_class: String, p_team := Color(0, 0, 0, 0), fx_level := 2) -> void:
	faction = p_faction
	ship_class = p_class
	data = info(mesh_faction(faction), ship_class)
	name = "%s_%s" % [faction, ship_class]
	var key := mesh_faction(faction) + "/" + ship_class
	if not _scenes.has(key):
		_scenes[key] = load(SHIP_DIR + key + ".glb")
	var scene: PackedScene = _scenes[key]
	if scene == null:
		push_error("SD2ShipModel: no mesh for " + key)
		return
	var root := scene.instantiate()
	add_child(root)
	mesh = _find_mesh(root)
	if mesh == null:
		return
	var own := {}
	for i in mesh.mesh.get_surface_count():
		var mat_name := ""
		var src := mesh.mesh.surface_get_material(i)
		if src:
			mat_name = src.resource_name
		var bell := mat_name == "bell"
		var mat := hull_material(faction, bell)
		if SD2Inst.own_materials():
			# no room for per-mesh values on this renderer: this ship gets its own materials
			if not own.has(bell):
				own[bell] = mat.duplicate()
			mat = own[bell]
		mesh.set_surface_override_material(i, mat)
	_own = own.values()
	var length: float = data.get("length", 50.0)
	put("ship_len", length)
	put("seed", float(hash(key) % 97) * 0.37)
	# far ships can drop out of the shadow pass
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if length > 25.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plume_color = ENGINE_COLORS.get(faction, Color.WHITE)
	team_color = p_team if p_team.a > 0.0 else TEAM_COLORS.get(faction, Color.WHITE)
	if fx_level > 0:
		_build_engines(fx_level)
	thrust = thrust
	damage = damage


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


## Hardpoint nodes of one kind: "engine", "turret", "beam", "bay", "dock", "gun", "torpedo",
## "mine", "repair", "tractor", "build", "light". Each looks along -Z and its scale is its size.
func hardpoints(kind: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if mesh == null:
		return out
	for c in mesh.get_children():
		if c is Node3D and c.name.begins_with(kind + "_"):
			out.append(c)
	return out


## Where each kind of weapon leaves the hull: hardpoint kinds to try, in order.
const MUZZLE_KINDS := {
	"gun": ["turret", "gun"], "flak": ["turret", "gun"], "missile": ["torpedo", "bay", "turret"],
	"beam": ["beam", "turret", "gun"], "ion": ["beam", "special", "turret"],
	# working beams leave from the tool that makes them
	"mining": ["mine"], "repair": ["repair"], "tractor": ["tractor"]}


## Muzzle positions for a weapon kind (gun, flak, missile, beam, ion), in this model's own
## space. Empty when the hull has no fitting hardpoint.
func muzzle_points(kind: String) -> Array:
	if not _muzzles.has(kind):
		var pts: Array = []
		var reach: Array = []
		for hp_kind: String in MUZZLE_KINDS.get(kind, ["turret"]):
			for n in hardpoints(hp_kind):
				var t := Transform3D.IDENTITY
				var x: Node3D = n
				while x != null and x != self:
					t = x.transform * t
					x = x.get_parent() as Node3D
				pts.append(t.origin)
				# a turning turret's barrels end about one and a half turret sizes from its pivot
				reach.append(t.basis.get_scale().x * 1.5 if hp_kind == "turret" and has_turrets() else 0.0)
			if not pts.is_empty():
				break
		_muzzles[kind] = pts
		_muzzle_reach[kind] = reach
	return _muzzles[kind]


## Where shot number `index` of this kind leaves the hull, in this model's space: the barrel
## tips of a turning turret (they follow the aim), otherwise the hardpoint itself.
func muzzle_tip(kind: String, index: int) -> Vector3:
	var pts := muzzle_points(kind)
	if pts.is_empty():
		return Vector3.ZERO
	var i := index % pts.size()
	var at: Vector3 = pts[i]
	var reach: float = (_muzzle_reach[kind] as Array)[i]
	if reach > 0.0 and mesh != null:
		var to_model := Transform3D.IDENTITY
		var x: Node3D = mesh
		while x != null and x != self:
			to_model = x.transform * to_model
			x = x.get_parent() as Node3D
		at += (to_model.basis * Vector3(sin(aim_yaw), 0.0, -cos(aim_yaw))).normalized() * reach
	return at


## World position of a hardpoint, or the ship's own position if it has none.
func hardpoint_position(kind: String, index := 0) -> Vector3:
	var hp := hardpoints(kind)
	if hp.is_empty():
		return global_position
	return hp[index % hp.size()].global_position


## Scale the model so its longest side spans a sim unit of this radius.
func fit_radius(radius: float) -> void:
	var longest: float = maxf(data.get("length", 1.0), maxf(data.get("width", 1.0), data.get("height", 1.0)))
	scale = Vector3.ONE * (radius * 2.0 / maxf(longest, 0.01))


func _build_engines(fx_level := 2) -> void:
	if _plume_mesh == null:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.06
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 12
		cone.rings = 4
		cone.cap_top = false
		cone.cap_bottom = false
		_plume_mesh = cone
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_flare_mesh = q
	var length: float = data.get("length", 50.0)
	var engines := hardpoints("engine")
	if fx_level == 1 and not engines.is_empty():
		# swarm craft: one shared trail from the midpoint of the engines, flares only
		var mid := Vector3.ZERO
		for hp in engines:
			mid += hp.position
		mid /= float(engines.size())
		var holder := Node3D.new()
		holder.position = mid
		mesh.add_child(holder)
		var tr := SD2Trail.new()
		tr.width = engines[0].scale.x * (1.2 + 0.7 * engines.size())
		tr.color = _plume_color
		tr.lifetime = 0.9
		holder.add_child(tr)
		trails.append(tr)
	for hp in engines:
		var r: float = hp.scale.x
		var flare := MeshInstance3D.new()
		flare.mesh = _flare_mesh
		var fm := ShaderMaterial.new()
		fm.shader = load(FLARE_SHADER)
		fm.set_shader_parameter("color", _plume_color)
		flare.material_override = fm
		flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hp.add_child(flare)
		flares.append(flare)
		if fx_level < 2:
			continue
		var plume := MeshInstance3D.new()
		plume.mesh = _plume_mesh
		var pm := ShaderMaterial.new()
		pm.shader = load(PLUME_SHADER)
		pm.set_shader_parameter("color", _plume_color)
		plume.material_override = pm
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# the hardpoint looks along -Z (aft); the cone's axis is Y, so tip it over
		hp.add_child(plume)
		plume.rotation_degrees = Vector3(-90, 0, 0)
		plume.set_meta("r", 1.0)
		plumes.append(plume)
		if length <= TRAIL_MAX_LENGTH:
			var t := SD2Trail.new()
			t.width = r * 1.3
			t.color = _plume_color
			t.lifetime = 1.1
			hp.add_child(t)
			trails.append(t)


func set_team_color(c: Color) -> void:
	team_color = c
	if mesh:
		put("team_color", Color(c.r, c.g, c.b))


func set_thrust(v: float) -> void:
	thrust = clampf(v, 0.0, 1.0)
	if mesh:
		put("thrust", thrust)
	var lit := 1.0 - cloak * 0.9
	for p in plumes:
		var l := lerpf(1.5, 6.5, thrust)
		p.scale = Vector3(0.85, l, 0.85)
		p.position = Vector3(0, 0, -l * 0.5 + 0.05)
		(p.material_override as ShaderMaterial).set_shader_parameter("power", lerpf(0.25, 1.0, thrust) * lit)
	for f in flares:
		f.scale = Vector3.ONE * lerpf(2.4, 4.4, thrust)
		(f.material_override as ShaderMaterial).set_shader_parameter("power", lerpf(0.15, 0.8, thrust) * lit)
	for t in trails:
		t.emitting = thrust > 0.15 and cloak < 0.5


func set_cloak(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if is_equal_approx(v, cloak):
		return
	cloak = v
	if mesh:
		put("cloak", cloak)
	set_thrust(thrust)


func set_damage(v: float) -> void:
	damage = clampf(v, 0.0, 1.0)
	if mesh:
		put("damage", damage)


## White flash when a shot lands on the hull.
func hit_flash(strength := 1.0) -> void:
	_flash = maxf(_flash, strength)
	set_process(true)


## Shows the shield flaring where a shot hit it (world position).
func shield_hit(world_pos: Vector3, strength := 1.0) -> void:
	if shield == null:
		shield = SD2Shield.new()
		add_child(shield)
		var c: Array = data.get("center", [0, 0, 0])
		shield.position = Vector3(c[0], c[1], c[2])
		shield.fit(Vector3(data.get("width", 10.0), data.get("height", 10.0), data.get("length", 10.0)), faction)
	shield.hit(world_pos, strength)


## Hide everything past a plane sweeping along the ship: t = 0 nothing shown, 1 all shown.
## from_bow = true reveals from the bow backwards (hyperspace exit); false from the stern.
func set_wipe(t: float, glow := Color(0.4, 0.8, 1.0), from_bow := true) -> void:
	if mesh == null:
		return
	if t >= 1.0:
		put("clip_plane", Vector4(0, 0, -1, 1000000.0))
		if _gate != null:
			_gate.visible = false
		return
	var c: Array = data.get("center", [0, 0, 0])
	var half: float = data.get("length", 10.0) * 0.5 + 1.0
	var cz: float = c[2]
	var edge_z := 0.0
	if from_bow:
		# bow is -Z: show z < edge, cut z > edge
		edge_z = lerpf(cz - half, cz + half, t)
		put("clip_plane", Vector4(0, 0, 1, edge_z))
	else:
		edge_z = lerpf(cz + half, cz - half, t)
		put("clip_plane", Vector4(0, 0, -1, -edge_z))
	_place_gate(Vector3(c[0], c[1], edge_z), t, glow)
	put("clip_glow", Color(glow.r, glow.g, glow.b))
	for p in plumes:
		p.visible = t > 0.98
	for f in flares:
		f.visible = t > 0.98
	if shield:
		shield.visible = shield.visible and t > 0.98


## The glowing window that travels along the hull with the wipe.
func _place_gate(at: Vector3, t: float, glow: Color) -> void:
	if not show_gate or DisplayServer.get_name() == "headless":
		return
	if _gate == null:
		_gate = MeshInstance3D.new()
		var q := QuadMesh.new()
		var w: float = data.get("width", 10.0) * 1.3
		var h: float = data.get("height", 10.0) * 1.3
		# very flat or very thin ships still get a window with some body
		w = maxf(w, h * 0.5)
		h = maxf(h, w * 0.35)
		q.size = Vector2(w, h)
		_gate.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = load(GATE_SHADER)
		gm.set_shader_parameter("aspect", Vector2(w, h))
		_gate.material_override = gm
		_gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_child(_gate)
	_gate.visible = true
	_gate.position = at
	var gm2 := _gate.material_override as ShaderMaterial
	gm2.set_shader_parameter("color", Color(glow.r, glow.g, glow.b))
	# opens quickly, holds, and closes as the last of the hull passes
	gm2.set_shader_parameter("amount", clampf(minf(t, 1.0 - t) * 8.0, 0.0, 1.0))


## Animate the wipe. arriving = true draws the ship in, false wipes it away.
## from_bow picks which end leads. The model stays hidden after a departure.
func play_wipe(seconds: float, arriving: bool, glow := Color(0.4, 0.8, 1.0), from_bow := true) -> void:
	_wipe_len = maxf(seconds, 0.05)
	_wipe_t = 0.0
	_wipe_in = arriving
	_wipe_glow = glow
	_wipe_bow = from_bow
	show_gate = from_bow
	_wiping = true
	visible = true
	set_wipe(0.0 if arriving else 1.0, glow, from_bow)
	for t in trails:
		(t as SD2Trail).clear()
	set_process(true)


## True when this hull has turrets that can turn.
func has_turrets() -> bool:
	return mesh != null and mesh_faction(faction) == "solborn" and (data.get("hardpoints", {}) as Dictionary).has("turret")


## Turns the turrets toward a world point (they swing round over a moment).
func aim_at(world_point: Vector3) -> void:
	if mesh == null:
		return
	var l := mesh.global_transform.affine_inverse() * world_point
	if Vector2(l.x, l.z).length_squared() < 0.0001:
		return
	_aim(atan2(l.x, -l.z))


## Turrets swing back to face forward.
func aim_rest() -> void:
	_aim(0.0)


func _aim(yaw: float) -> void:
	_aim_want = yaw
	if absf(angle_difference(aim_yaw, _aim_want)) > 0.004:
		set_process(true)


func _process(delta: float) -> void:
	if SD2Fx.fixed_delta > 0.0:
		delta = SD2Fx.fixed_delta
	var busy := false
	var off := angle_difference(aim_yaw, _aim_want)
	if absf(off) > 0.004:
		aim_yaw = wrapf(aim_yaw + clampf(off, -AIM_RATE * delta, AIM_RATE * delta), -PI, PI)
		if mesh:
			put("aim", Vector2(cos(aim_yaw), sin(aim_yaw)))
		busy = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
		if mesh:
			put("flash", _flash)
		busy = true
	if _wiping:
		_wipe_t += delta
		var k := clampf(_wipe_t / _wipe_len, 0.0, 1.0)
		set_wipe(k if _wipe_in else 1.0 - k, _wipe_glow, _wipe_bow)
		if k >= 1.0:
			_wiping = false
			if _gate != null:
				_gate.visible = false
			if not _wipe_in:
				visible = false
				set_wipe(1.0)
		busy = true
	if not busy:
		set_process(false)
