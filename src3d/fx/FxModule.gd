extends Node
## The art thread's plug-in: ship models, asteroids, the space environment and all effects.
##
## Other threads:
##   var fx: SD2Fx = Game.modules["fx"].fx          # null when there is no view
##   Game.modules["fx"].shield_hit(unit, world_pos)
##   Game.modules["fx"].jump_out(unit) / jump_in(unit)   # hyperspace wipes
##   Game.modules["fx"].hold_beam(key, from, to, kind)   # "mining" | "repair" | "tractor", call each frame
##   Game.modules["fx"].model_names()               # every ship model name you can put in def.model

## Words in a unit def's model/id hint -> ship model. Longest match wins.
const ALIASES := {
	"mothership": "mothership", "carrier": "carrier", "scout": "scout", "interceptor": "interceptor",
	"fighter": "interceptor", "bomber": "bomber", "corvette": "corvette", "gunship": "corvette",
	"frigate": "frigate", "destroyer": "destroyer", "battlecruiser": "battlecruiser", "cruiser": "cruiser",
	"battleship": "battleship", "dreadnought": "dreadnought", "dreadnaught": "dreadnought",
	"collector": "collector", "harvester": "collector", "miner": "collector", "refinery": "refinery",
	"controller": "refinery", "research": "research", "science": "research", "repair": "repair",
	"support": "repair", "salvage": "salvager", "tug": "salvager", "freighter": "freighter",
	"cargo": "freighter", "trader": "freighter", "transport": "freighter", "constructor": "constructor",
	"builder": "constructor", "probe": "probe", "dropship": "dropship", "lander": "dropship",
	"turret": "turret_platform", "platform": "turret_platform", "defense": "turret_platform",
	"sensor": "sensor_array", "array": "sensor_array", "shipyard": "constructor",
}
const CLASS_DEFAULT := {
	"fighter": "interceptor", "corvette": "corvette", "frigate": "frigate", "capital": "destroyer",
	"mothership": "mothership", "utility": "collector", "platform": "turret_platform",
}
## Ships at or above this fraction of hull still have shields: hits flare the shield shell.
const SHIELD_UNTIL := 0.55
const SHIELDED_CLASSES := ["frigate", "capital", "mothership", "platform"]

## Area fields the fleet module's abilities throw: ability -> [SD2Fx field kind, catalog constant, default radius, tint].
const FIELDS := {
	"gravwell": [SD2Fx.FIELD_GRAVWELL, "GRAVWELL", 560.0, Color(0.6, 0.4, 1.0)],
	"cloak_field": [SD2Fx.FIELD_CLOAK, "CLOAK", 360.0, Color(0.45, 0.7, 0.8)],
	"guard_field": [SD2Fx.FIELD_GUARD, "GUARD_FIELD", 300.0, Color(0.6, 0.8, 1.0)],
}
const FLEET_CATALOG := "res://src3d/fleet/FleetCatalog.gd"

var fx: SD2Fx
## uid -> {"node": MeshInstance3D, "ability": String, "power": float}
var _fields: Dictionary = {}
## unit uid -> race of whoever last fired at it (colours the hits it takes)
var _fire_race: Dictionary = {}
## unit uid -> how many shots it has fired (walks its muzzle points in turn)
var _muzzle_turn: Dictionary = {}
var _field_radii: Dictionary = {}
var env: SD2SpaceEnv
var world: SD2World
## Set true (tests, galleries) to build real ship models even without a display.
var force_models := false
var _headless := false
var _cursor := 0
var _alias_keys: Array = []
var _shot_dir := ""
var _shot_times: Array = []
var _shot_t := 0.0
var _charging: Dictionary = {}


func sd2_register() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_alias_keys = ALIASES.keys()
	_alias_keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	Game.model_factory = build_unit_model
	Game.resource_model_factory = build_resource_model
	Game.environment_factory = build_environment
	Bus.world_ready.connect(_on_world_ready)
	Bus.world_closing.connect(_on_world_closing)
	Bus.shot_fired.connect(_on_shot_fired)
	Bus.shot_hit.connect(_on_shot_hit)
	Bus.unit_destroyed.connect(_on_unit_destroyed)
	Bus.unit_damaged.connect(_on_unit_damaged)
	Bus.hyperspace_charge.connect(_on_hyper_charge)
	Bus.hyperspace_out.connect(_on_hyper_out)
	Bus.hyperspace_in.connect(_on_hyper_in)
	Bus.hyperspace_aborted.connect(_on_hyper_aborted)
	Bus.build_finished.connect(_on_build_finished)
	Bus.resource_depleted.connect(_on_resource_depleted)
	Bus.unit_promoted.connect(_on_unit_promoted)
	Bus.unit_captured.connect(_on_unit_captured)
	Bus.unit_launched.connect(_on_unit_launched)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sd2-fx-shots="):
			# --sd2-fx-shots=<dir>[:t1,t2,...]  save screenshots at those match times, then quit
			var v := a.get_slice("=", 1)
			_shot_dir = v.get_slice(":", 0)
			var times := v.get_slice(":", 1) if v.contains(":") else "4"
			for t in times.split(","):
				_shot_times.append(float(t))


func _exit_tree() -> void:
	SD2ShipModel.clear_cache()
	SD2Asteroid.clear_cache()
	SD2Shield.clear_cache()
	SD2Inst.clear_cache()


# ------------------------------------------------------------------ factories

## Every model name usable in a unit def's "model" key.
func model_names() -> Array[String]:
	return SD2ShipModel.classes("solborn")


## Which ship model a unit gets: [faction, class]. def_id (optional) is the unit type's id: a type that
## has a mesh of its own (flak_frigate, minelayer, mine...) gets it whatever its "model" hint says.
func model_for(race: String, hint: String, klass: String, def_id: String = "") -> Array:
	var own := def_id.to_lower()
	if own != "":
		var mf := SD2ShipModel.mesh_faction(race)
		if SD2ShipModel.has_ship(mf, own):
			return [race, own]
		# a race-only hull in another race's hands (captured, or a scripted fleet) keeps its shape
		for other: String in ["solborn", "ephyri", "skethra"]:
			if SD2ShipModel.has_ship(other, own):
				return [other, own]
	var cls := ""
	var h := hint.to_lower()
	if SD2ShipModel.has_ship("solborn", h):
		cls = h
	else:
		for key: String in _alias_keys:
			if h.contains(key):
				cls = ALIASES[key]
				break
	if cls == "":
		cls = CLASS_DEFAULT.get(klass, "interceptor")
	var faction := race
	if not SD2ShipModel.has_ship(SD2ShipModel.mesh_faction(faction), cls):
		faction = "solborn" if race != "pirate" else "pirate"
		if not SD2ShipModel.has_ship("solborn", cls):
			cls = CLASS_DEFAULT.get(klass, "interceptor")
	return [faction, cls]


## Portrait for a kind of ship, for build buttons and selection cards. race: the team's race;
## hint: the def's "model" or id; klass: its class; def_id: the unit type's id (pass it, so specialist
## types get their own portrait). Returns null when no portrait exists.
func icon_for(race: String, hint: String, klass: String, def_id: String = "") -> Texture2D:
	var pick := model_for(race, hint, klass, def_id)
	return SD2ShipModel.icon(pick[0], pick[1])


## Portrait for a unit type by its def (SD2Defs.unit(id)).
func icon_for_def(race: String, def: Dictionary) -> Texture2D:
	var id := str(def.get("id", ""))
	return icon_for(race, str(def.get("model", id)), str(def.get("klass", def.get("class", "fighter"))), id)


## Portrait for a live unit.
func icon_for_unit(unit: SD2Unit) -> Texture2D:
	if not SD2Unit.ok(unit):
		return null
	var team := unit.team()
	return icon_for(team.race if team != null else "solborn", str(unit.def.get("model", unit.def_id)), unit.klass, unit.def_id)


func build_unit_model(unit: SD2Unit) -> Node3D:
	if _headless and not force_models:
		var stub := Node3D.new()
		stub.name = "Model"
		return stub
	var team := unit.team()
	var race: String = team.race if team != null else "solborn"
	var color: Color = team.color if team != null else Color(0, 0, 0, 0)
	var hint: String = str(unit.def.get("model", unit.def_id))
	var pick := model_for(race, hint, unit.klass, unit.def_id)
	var level := 2
	if unit.klass == "fighter":
		level = 1
	elif unit.klass == "platform":
		level = 0
	var m := SD2ShipModel.create(pick[0], pick[1], color, level)
	m.name = "Model"
	m.fit_radius(unit.radius)
	return m


func build_resource_model(res: SD2Resource) -> Node3D:
	if _headless and not force_models:
		var stub := Node3D.new()
		stub.name = "Rock"
		return stub
	# The core scales this node as the resource is mined out (SD2Resource.take sets model.scale),
	# so the visual sits inside a holder and keeps its own size.
	var holder := Node3D.new()
	holder.name = "Rock"
	var body: Node3D
	if res.kind == "nebula" or res.kind == "gas":
		body = SD2Asteroid.gas_cloud(res.radius, res.kind, res.uid)
	elif res.kind == "wreck":
		body = _wreck_model(res)
	else:
		var rich := clampf(res.max_amount / 1500.0, 0.35, 1.0)
		body = SD2Asteroid.resource_rock(res.radius, res.kind, rich, res.uid)
	body.name = "Body"
	holder.add_child(body)
	return holder


## A wreck is the hull that just died there, when we can find it; otherwise a hull that fits its size.
func _wreck_model(res: SD2Resource) -> Node3D:
	var faction: String = ["solborn", "ephyri", "skethra"][res.uid % 3]
	var cls := "corvette"
	if res.radius >= 26.0:
		cls = "battlecruiser"
	elif res.radius >= 18.0:
		cls = "destroyer"
	elif res.radius >= 11.0:
		cls = "frigate"
	if world != null:
		for u: SD2Unit in world.units:
			if is_instance_valid(u) and u.model is SD2ShipModel and u.pos.distance_squared_to(res.position) < 1.0:
				faction = (u.model as SD2ShipModel).faction
				cls = (u.model as SD2ShipModel).ship_class
				break
	var m := SD2ShipModel.wreck(faction, cls, res.uid)
	m.fit_radius(res.radius * 1.25)
	return m


func build_environment(w: Node) -> Node:
	env = SD2SpaceEnv.new()
	env.name = "Environment"
	var preset := "azure"
	if w != null:
		var sc: Variant = w.get("scenario")
		if sc != null and sc is Object:
			preset = SD2SpaceEnv.preset_for(str((sc as Object).get("scenario_id")))
		if w.get("data") is Dictionary:
			preset = str((w.data as Dictionary).get("sky", preset))
			# a map that draws its own worlds sets data["sky_bodies"] = false to drop the sky's planet and moon
			env.bodies = bool((w.data as Dictionary).get("sky_bodies", true))
	env.preset = preset
	return env


# ------------------------------------------------------------------ world hooks

func _on_world_ready(w: SD2World) -> void:
	world = w
	if is_instance_valid(fx):
		fx.queue_free()
	fx = SD2Fx.new()
	fx.name = "Fx"
	fx.world = w
	w.add_child(fx)
	if not _headless:
		w.shots.draw_default = false
		_scatter_rubble(w)
		fx.add_child(SD2SpaceEnv.make_dust())


func _on_world_closing(_w: Variant) -> void:
	_charging.clear()
	_fields.clear()
	_fire_race.clear()
	_muzzle_turn.clear()
	world = null
	fx = null
	env = null


## Which field ability a unit is projecting right now ("" for none).
func field_of(u: SD2Unit) -> String:
	var ab: Array = u.def.get("abilities", [])
	if ab.is_empty():
		return ""
	if ab.has("guard_field"):
		return "guard_field"
	if bool(u.extra.get("on", false)):
		if ab.has("gravwell"):
			return "gravwell"
		if ab.has("cloak_field"):
			return "cloak_field"
	return ""


func _field_radius(ability: String) -> float:
	if _field_radii.is_empty() and ResourceLoader.exists(FLEET_CATALOG):
		var consts: Dictionary = (load(FLEET_CATALOG) as Script).get_script_constant_map()
		for key: String in FIELDS:
			var c: Variant = consts.get(FIELDS[key][1])
			if c is Dictionary and (c as Dictionary).has("radius"):
				_field_radii[key] = float(c["radius"])
	return float(_field_radii.get(ability, FIELDS[ability][2]))


func _sync_field(u: SD2Unit) -> void:
	if fx == null or _fields.has(u.uid) or not u.seen:
		return
	var ability := field_of(u)
	if ability == "":
		return
	var spec: Array = FIELDS[ability]
	var team := u.team()
	var tint: Color = spec[3]
	if team != null:
		tint = tint.lerp(team.color, 0.45)
	var node := SD2Fx.make_field(spec[0], _field_radius(ability), tint)
	(node.material_override as ShaderMaterial).set_shader_parameter("power", 0.0)
	fx.add_child(node)
	node.global_position = u.pos
	_fields[u.uid] = {"node": node, "ability": ability, "power": 0.0}


func _step_fields(delta: float) -> void:
	if _fields.is_empty() or world == null:
		return
	for uid: int in _fields.keys():
		var f: Dictionary = _fields[uid]
		var node: MeshInstance3D = f["node"]
		if not is_instance_valid(node):
			_fields.erase(uid)
			continue
		var u: SD2Unit = world.unit(uid)
		var on: bool = SD2Unit.ok(u) and u.seen and field_of(u) == str(f["ability"])
		if on:
			node.global_position = u.pos
		f["power"] = move_toward(float(f["power"]), 1.0 if on else 0.0, delta * 1.5)
		(node.material_override as ShaderMaterial).set_shader_parameter("power", f["power"])
		if not on and float(f["power"]) <= 0.0:
			node.queue_free()
			_fields.erase(uid)


## Small uncollectable rocks around each resource cluster, so fields read as fields.
func _scatter_rubble(w: SD2World) -> void:
	var done := 0
	for res in w.resources:
		if done >= 16:
			break
		if int(res.uid) % 3 != 0:
			continue
		var f := SD2Asteroid.field(res.position, Vector3(260, 70, 260), 70, 0.8, 5.0, 100 + int(res.uid),
			[[res.position, res.radius * 1.6]])
		f.name = "Rubble%d" % done
		w.add_child(f)
		done += 1


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world) or _headless and not force_models:
		return
	# engine glow follows speed; a slice of the fleet each frame
	var units: Array = world.units
	var n := units.size()
	if n > 0:
		var todo := mini(n, 48)
		for i in todo:
			_cursor = (_cursor + 1) % n
			var u: SD2Unit = units[_cursor]
			if not SD2Unit.ok(u) or not (u.model is SD2ShipModel):
				continue
			var m: SD2ShipModel = u.model
			var want := clampf(u.speed / maxf(u.max_speed, 1.0), 0.0, 1.0)
			want = 0.12 + 0.88 * want
			if absf(want - m.thrust) > 0.04:
				m.thrust = lerpf(m.thrust, want, 0.5)
			_sync_field(u)
			# turrets follow whatever the guns are on, and swing home when there is nothing
			if m.has_turrets():
				if SD2Unit.ok(u.target):
					m.aim_at(u.target.pos)
				else:
					m.aim_rest()
			if u.seen and fx != null:
				# caught in a web: silk flickers over the hull; held by a gravity well: motes fall inward
				if float(u.extra.get("web_t", -1.0)) > world.time and randf() < 0.3:
					var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
					fx.spark(u.pos + d * u.radius, -d * u.radius * 1.6, 0.5, clampf(u.radius * 0.05, 0.15, 0.9), Color(1.3, 1.3, 1.45))
				elif float(u.extra.get("held_t", -1.0)) > world.time and randf() < 0.3:
					var d2 := Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1)).normalized()
					fx.spark(u.pos + d2 * u.radius * 2.2, -d2 * u.radius * 3.0, 0.55, clampf(u.radius * 0.05, 0.15, 0.9), Color(0.9, 0.55, 1.8))
			# cloaked ships (the fleet module's extra["cloaked"]) fade to a ghost and back
			var veil := 1.0 if u.extra.has("cloaked") else 0.0
			if m.cloak != veil:
				m.cloak = move_toward(m.cloak, veil, 0.34)
			# hurt ships trail smoke; the worse the damage the more of it
			if m.damage > 0.4 and u.seen and fx != null and randf() < m.damage * 0.5 * (48.0 / maxf(n, 48.0) + 0.5):
				fx.damage_smoke(u.pos, u.radius, u.vel, m.damage)
	_step_fields(delta)
	_step_charging()
	if _shot_dir != "" and not _shot_times.is_empty():
		_shot_t += delta
		if _shot_t >= float(_shot_times[0]):
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(_shot_dir)
			img.save_png("%s/game_%04.0f.png" % [_shot_dir, _shot_t * 10.0])
			_shot_times.pop_front()
			if _shot_times.is_empty():
				get_tree().quit()


func _on_shot_fired(weapon: Dictionary, from_unit: Variant, from_pos: Vector3, _target: Variant, _target_pos: Vector3) -> void:
	if fx == null:
		return
	var size := 1.0
	var race := ""
	var kind := str(weapon.get("kind", "gun"))
	var at := from_pos
	if SD2Unit.ok(from_unit):
		size = clampf(float(from_unit.radius) * 0.12, 0.6, 3.0)
		var team: SD2Team = world.team(from_unit.team_id) if world != null else null
		race = team.race if team != null else ""
		# the hit signal does not say who fired, so remember whose fire each target is under
		if SD2Unit.ok(_target):
			_fire_race[_target.uid] = race
		at = _muzzle_point(from_unit, kind, from_pos)
		if at != from_pos:
			_move_shot_start(from_unit, kind, from_pos, at)
	fx.muzzle(at, kind, SD2Fx.shot_color(weapon, race), size)


## Where on the hull a shot leaves from: the hull's turrets, tubes or emitters, each in turn.
## The core fires every weapon from one point on the nose.
func _muzzle_point(u: SD2Unit, kind: String, fallback: Vector3) -> Vector3:
	if not (u.model is SD2ShipModel) or not u.model.is_inside_tree():
		return fallback
	var m: SD2ShipModel = u.model
	var pts: Array = m.muzzle_points(kind)
	if pts.is_empty():
		return fallback
	var turn: int = _muzzle_turn.get(u.uid, 0)
	_muzzle_turn[u.uid] = turn + 1
	return m.global_transform * (pts[turn % pts.size()] as Vector3)


## Tell the drawing of the shot just fired to start at `at`. Only the picture moves: a round
## is drawn offset from its true path and the offset dies away in flight; a beam is drawn from
## the emitter. The simulation is untouched.
func _move_shot_start(u: SD2Unit, kind: String, from_pos: Vector3, at: Vector3) -> void:
	if world == null or world.get("shots") == null:
		return
	if kind == "beam" or kind == "ion":
		var beams: Array = world.shots.beams
		if not beams.is_empty() and (beams[-1]["a"] as Vector3).is_equal_approx(from_pos):
			beams[-1]["fx_a"] = at
	else:
		var list: Array = world.shots.list
		if not list.is_empty() and list[-1].get("from") == u and not list[-1].has("fx_off"):
			list[-1]["fx_off"] = at - from_pos


func _on_shot_hit(weapon: Dictionary, pos: Vector3, target: Variant) -> void:
	if fx == null:
		return
	var kind := str(weapon.get("kind", "gun"))
	var shielded := false
	var normal := Vector3.ZERO
	if SD2Unit.ok(target):
		normal = (pos - target.pos).normalized()
		if target.model is SD2ShipModel:
			var m: SD2ShipModel = target.model
			shielded = target.klass in SHIELDED_CLASSES and target.hp > target.max_hp * SHIELD_UNTIL
			if shielded:
				var heavy := kind == "ion" or kind == "missile"
				m.shield_hit(pos, 1.6 if heavy else 0.8)
			else:
				m.hit_flash(0.5 if kind == "gun" else 1.0)
	var race := str(_fire_race.get(target.uid, "")) if SD2Unit.ok(target) else ""
	fx.impact(pos, kind, SD2Fx.shot_color(weapon, race), normal, shielded, 0.7 if SD2Fx.RACE_SHOT.has(race) else 0.0)
	if str(weapon.get("id", "")) == "web" and SD2Unit.ok(target) and target.seen:
		# the web lands: a ring of silk snaps shut round the hull
		var r: float = target.radius
		fx.ring(target.pos, r * 3.2, Color(1.1, 1.1, 1.25), 0.5, 0.7)
		for i in 8:
			var a := TAU * i / 8.0 + randf() * 0.4
			var d := Vector3(cos(a), randf_range(-0.3, 0.3), sin(a))
			fx.spark(target.pos + d * r * 2.4, -d * r * 4.0, 0.45, clampf(r * 0.06, 0.2, 1.0), Color(1.3, 1.3, 1.45))


## The last load comes out: a rock crumbles to gravel and dust, a gas pocket thins away, and a
## stripped wreck falls apart.
func _on_resource_depleted(res: Variant) -> void:
	if fx == null or res == null or not is_instance_valid(res):
		return
	var at: Vector3 = res.global_position
	var r: float = maxf(float(res.radius), 4.0)
	match str(res.kind):
		"nebula", "gas":
			fx.ring(at, r * 2.6, Color(0.75, 0.5, 1.2), 1.1, 0.5)
			for i in 8:
				var d := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
				fx.puff(SD2Fx.GLOW, at + d * r * 0.5, d * r * 0.9, randf_range(1.2, 2.0), r * 0.7, r * 1.6, Color(0.42, 0.28, 0.7), 0.5)
		"wreck":
			fx.debris(at, r * 0.8, 10, Vector3.ZERO, Color(1.0, 0.45, 0.12))
			for i in 10:
				var d2 := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
				fx.spark(at + d2 * r * 0.3, d2 * randf_range(20.0, 50.0), randf_range(0.4, 0.8), 0.35)
			fx.puff(SD2Fx.SMOKE, at, Vector3.ZERO, 2.2, r * 0.8, r * 2.2, Color(0.2, 0.19, 0.18), 0.5)
		_:
			fx.debris(at, r * 0.7, 12, Vector3.ZERO, Color(0.0, 0.0, 0.0))
			for i in 6:
				var d3 := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized()
				fx.puff(SD2Fx.SMOKE, at + d3 * r * 0.3, d3 * r * 0.5, randf_range(1.6, 2.6), r * 0.6, r * 1.8, Color(0.32, 0.27, 0.22), 0.45)


func _on_unit_damaged(unit: Variant, _amount: float, _attacker: Variant) -> void:
	if not SD2Unit.ok(unit) or not (unit.model is SD2ShipModel):
		return
	var frac: float = clampf(unit.hp / maxf(unit.max_hp, 1.0), 0.0, 1.0)
	var m: SD2ShipModel = unit.model
	var dmg := clampf((0.75 - frac) / 0.75, 0.0, 1.0)
	if absf(dmg - m.damage) > 0.03:
		m.damage = dmg


func _on_unit_destroyed(unit: Variant, _killer: Variant) -> void:
	if fx == null or unit == null or not is_instance_valid(unit):
		return
	_fire_race.erase(unit.uid)
	_muzzle_turn.erase(unit.uid)
	var team: SD2Team = unit.team()
	var blast: float = maxf(unit.radius, _view_dist(unit.pos) * 0.016)
	if str(unit.def_id) == "mine":
		# a mine is all warhead: its blast is far bigger than its case
		blast = maxf(blast, 9.0)
		fx.ring(unit.pos, blast * 5.0, Color(1.6, 0.9, 0.4), 0.6, 1.2)
	fx.explosion(unit.pos, blast, team.race if team != null else "solborn", unit.vel * 0.5)


# ------------------------------------------------------------------ fleet life

func _on_build_finished(_builder: Variant, unit: Variant) -> void:
	if not SD2Unit.ok(unit) or fx == null:
		return
	var u: SD2Unit = unit
	build_in(u, clampf(0.8 + u.radius * 0.04, 1.0, 4.0))
	fx.flash(u.pos, u.radius * 2.5, Color(1.0, 0.75, 0.3), 0.4, 0.5)


func _on_unit_promoted(unit: Variant, _rank: Variant) -> void:
	if not SD2Unit.ok(unit) or fx == null:
		return
	var u: SD2Unit = unit
	if not u.seen:
		return
	var team := u.team()
	fx.promotion(u.pos, maxf(u.radius, _view_dist(u.pos) * 0.008), team.color if team != null else Color(1, 0.9, 0.5))


func _on_unit_captured(unit: Variant, _old_team: Variant) -> void:
	if not SD2Unit.ok(unit):
		return
	var u: SD2Unit = unit
	var team := u.team()
	if team == null:
		return
	if u.model is SD2ShipModel:
		(u.model as SD2ShipModel).team_color = team.color
		(u.model as SD2ShipModel).hit_flash(1.0)
	if fx != null:
		fx.ring(u.pos, u.radius * 5.0, team.color, 0.8, 0.3)


func _on_unit_launched(unit: Variant, _carrier: Variant) -> void:
	if SD2Unit.ok(unit) and fx != null and (unit as SD2Unit).seen:
		fx.flash((unit as SD2Unit).pos, (unit as SD2Unit).radius * 3.0, Color(0.6, 0.8, 1.0), 0.25, 0.4)


## Distance from the camera to a point: far effects are drawn oversized so a fight still reads.
func _view_dist(pos: Vector3) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position.distance_to(pos) if cam != null else 0.0


# ------------------------------------------------------------------ hyperspace

const JUMP_COLOR := Color(0.45, 0.8, 1.0)


func _on_hyper_charge(unit: Variant, _dest: Variant) -> void:
	if SD2Unit.ok(unit):
		_charging[unit] = 0.0


func _on_hyper_aborted(unit: Variant) -> void:
	_charging.erase(unit)


## Motes of light rush in to the bow while the drive spools up.
func _step_charging() -> void:
	if _charging.is_empty() or fx == null:
		return
	for key: Variant in _charging.keys():
		if not SD2Unit.ok(key):
			_charging.erase(key)
			continue
		var cu: SD2Unit = key
		var r: float = cu.radius
		var bow: Vector3 = cu.pos + cu.heading * r * 1.1
		for i in 2:
			var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
			var from := bow + d * r * 1.4
			fx.puff(SD2Fx.STAR, from, (bow - from) / 0.45, 0.45, r * 0.22, r * 0.05, JUMP_COLOR, 0.8)
		if randf() < 0.25:
			fx.flash(bow, r * 1.2, JUMP_COLOR, 0.3, 0.5)


func _on_hyper_out(unit: Variant, from_pos: Vector3, _dest: Variant) -> void:
	_charging.erase(unit)
	if fx == null or not SD2Unit.ok(unit):
		return
	var u: SD2Unit = unit
	var r: float = u.radius
	var heading: Vector3 = u.heading
	# core has already hidden and moved the ship: wipe a stand-in away where it was
	if u.model is SD2ShipModel:
		var src: SD2ShipModel = u.model
		var ghost := SD2ShipModel.create(src.faction, src.ship_class, src.team_color, 0)
		ghost.fit_radius(r)
		world.add_child(ghost)
		ghost.global_transform = Transform3D(u.global_transform.basis.orthonormalized() * Basis.from_scale(ghost.scale), from_pos)
		ghost.play_wipe(0.7, false, JUMP_COLOR, false)
		get_tree().create_timer(0.9).timeout.connect(ghost.queue_free)
	fx.jump_flash(from_pos + heading * r, r * 0.7, JUMP_COLOR)
	# the ship stretches away along its course
	for i in 10:
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * r * 0.5
		fx.spark(from_pos + off, heading * r * randf_range(14.0, 30.0), randf_range(0.35, 0.7), clampf(r * 0.05, 0.3, 2.0),
			Color(0.6, 1.0, 1.7))


func _on_hyper_in(unit: Variant, pos: Vector3) -> void:
	_charging.erase(unit)
	if not SD2Unit.ok(unit):
		return
	var u: SD2Unit = unit
	if u.model is SD2ShipModel:
		(u.model as SD2ShipModel).play_wipe(0.8, true, JUMP_COLOR, true)
	if fx != null:
		fx.jump_flash(pos - u.heading * u.radius * 0.5, u.radius * 0.7, JUMP_COLOR)
		for i in 8:
			var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * u.radius * 0.5
			fx.spark(pos + off - u.heading * u.radius * 6.0, u.heading * u.radius * randf_range(8.0, 16.0),
				randf_range(0.3, 0.5), clampf(u.radius * 0.05, 0.3, 2.0), Color(0.6, 1.0, 1.7))


# ------------------------------------------------------------------ API for other threads

func shield_hit(unit: SD2Unit, world_pos: Vector3, strength := 1.0) -> void:
	if SD2Unit.ok(unit) and unit.model is SD2ShipModel:
		(unit.model as SD2ShipModel).shield_hit(world_pos, strength)


## Show a working beam this frame. kind: "mining", "repair", "tractor", "laser", "ion".
func hold_beam(key: Variant, from: Vector3, to: Vector3, kind := "mining", width := 2.0) -> void:
	if fx == null:
		return
	var centre := from
	from = _work_point(key, from, kind)
	match kind:
		"repair":
			fx.hold_beam(key, from, to, width, Color(0.4, 1.0, 0.55), SD2Fx.BEAM_REPAIR)
		"tractor":
			fx.hold_beam(key, from, to, width, Color(0.6, 0.7, 1.0), SD2Fx.BEAM_TRACTOR)
		"laser":
			fx.hold_beam(key, from, to, width, Color(1.4, 0.4, 0.3), SD2Fx.BEAM_LASER)
		"ion":
			fx.hold_beam(key, from, to, width, Color(0.5, 0.8, 1.6), SD2Fx.BEAM_ION)
		_:
			# cut at the rock's face, not its centre, so the beam's end and its sparks can be seen
			var cut := _rock_face(from, to)
			fx.hold_beam(key, from, cut, width, Color(1.3, 0.75, 0.3), SD2Fx.BEAM_MINING)
			if randf() < 0.45:
				var away := (centre - to).normalized() if centre.distance_squared_to(to) > 0.01 else Vector3.UP
				var wild := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
				var spot := cut
				var face := _rock_face(centre, to)
				var depth := face.distance_to(to)
				if from.distance_to(to) < depth + 0.5:
					# the mining head is buried in the rock: throw the sparks where the hull meets the face
					spot = face + wild * depth * 0.18
				fx.spark(spot, (away * 0.9 + wild).normalized() * randf_range(14.0, 34.0), 0.4, 0.3)


## Where a mining beam aimed at a resource's centre meets the body's face. Gas pockets have
## no face, so the beam runs to their middle.
func _rock_face(from: Vector3, to: Vector3) -> Vector3:
	if world == null:
		return to
	for r: Variant in world.resources:
		if r == null or not is_instance_valid(r):
			continue
		var res: SD2Resource = r
		if res.position.distance_squared_to(to) > 1.0:
			continue
		if res.kind == "nebula":
			return to
		var shrink: float = res.model.scale.x if res.model != null and is_instance_valid(res.model) else 1.0
		var reach := res.radius * 0.7 * shrink
		var dist := from.distance_to(to)
		if dist <= 0.5:
			return to
		return to + (from - to) / dist * minf(reach, dist - 0.4)
	return to


## The fleet module keys its working beams "fleet_<uid>" and starts them at the ship's centre.
## Start them at the hull's own mining head, repair arm or tractor instead, when it has one.
func _work_point(key: Variant, from: Vector3, kind: String) -> Vector3:
	if not (key is String) or not (key as String).begins_with("fleet_") or world == null:
		return from
	var u := world.unit(int((key as String).substr(6)))
	if not SD2Unit.ok(u) or not (u.model is SD2ShipModel):
		return from
	var m: SD2ShipModel = u.model
	var pts: Array = m.muzzle_points(kind)
	if pts.is_empty():
		return from
	return m.global_transform * (pts[0] as Vector3)


## Hyperspace departure: the ship is wiped away bow to stern over `seconds`.
func jump_out(unit: SD2Unit, seconds := 1.6) -> void:
	_wipe(unit, seconds, false)


## Hyperspace arrival: the ship is drawn in bow first over `seconds`.
func jump_in(unit: SD2Unit, seconds := 1.6) -> void:
	_wipe(unit, seconds, true)


## Construction: the ship materialises stern to bow in the builder's colour.
func build_in(unit: SD2Unit, seconds := 2.5) -> void:
	if SD2Unit.ok(unit) and unit.model is SD2ShipModel:
		(unit.model as SD2ShipModel).play_wipe(seconds, true, Color(1.0, 0.75, 0.3), false)


func _wipe(unit: SD2Unit, seconds: float, arriving: bool) -> void:
	if not SD2Unit.ok(unit) or not (unit.model is SD2ShipModel):
		return
	var m: SD2ShipModel = unit.model
	m.play_wipe(seconds, arriving, Color(0.45, 0.8, 1.0), true)
	if fx != null:
		fx.jump_flash(unit.pos, unit.radius)
