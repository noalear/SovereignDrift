## Art checks: every ship in the manifest loads, has engines and stays inside its triangle budget;
## the model factory resolves every unit def; effects run without a display.
extends SD2Test

## Hulls only one race builds (the other races have their own in the same slot).
const RACE_ONLY := ["aegis_frigate", "bulwark", "drone_frigate", "mote", "web_frigate", "lurker"]
const TRI_BUDGET := {"fighter": 2500, "default": 20000, "mothership": 30000}


func run() -> void:
	var man := SD2ShipModel.manifest()
	check(man.size() >= 23, "manifest lists the ship meshes (%d)" % man.size())
	var solborn := SD2ShipModel.classes("solborn")
	for need in ["mothership", "scout", "interceptor", "bomber", "corvette", "frigate", "destroyer", "collector",
			"carrier", "cruiser", "battleship", "refinery", "research", "repair", "salvager", "probe"]:
		check(solborn.has(need), "solborn has a %s mesh" % need)
	# every faction that ships meshes at all ships the full roster, so no unit falls back to another race
	for faction in ["ephyri", "skethra"]:
		var have := SD2ShipModel.classes(faction)
		if have.is_empty():
			continue
		var missing := 0
		for need: String in solborn:
			if RACE_ONLY.has(need):
				continue
			if not have.has(need):
				missing += 1
				print("    missing: ", faction, "/", need)
		check(missing == 0, "%s has every ship class solborn has" % faction)
		check(ResourceLoader.exists(SD2ShipModel.HULL_SHADERS[faction]), "%s hull shader exists" % faction)
		var fm := SD2ShipModel.create(faction, "mothership", Color(0, 1, 0), 2)
		check(fm != null and fm.hardpoints("engine").size() > 0, "%s mothership builds with engines" % faction)
		if fm != null:
			fm.free()
	var no_icon := 0
	for key: String in man.keys():
		if SD2ShipModel.icon(key.get_slice("/", 0), key.get_slice("/", 1)) == null:
			no_icon += 1
			print("    no portrait: ", key)
	check(no_icon == 0, "every ship has an interface portrait")
	check(SD2ShipModel.icon("pirate", "frigate") != null, "pirates have their own portraits")
	var skies_missing := 0
	for sky: String in SD2SpaceEnv.PRESETS.keys():
		var file: String = SD2SpaceEnv.PRESETS[sky][0]
		if file != "" and not ResourceLoader.exists(SD2SpaceEnv.NEBULA_DIR + file):
			skies_missing += 1
			print("    missing sky: ", file)
	check(skies_missing == 0, "every sky preset has its nebula panorama")
	check(SD2SpaceEnv.preset_for("m01_slipway") == SD2SpaceEnv.preset_for("m01_slipway")
			and SD2SpaceEnv.PRESETS.has(SD2SpaceEnv.preset_for("skirmish")), "maps get a stable default sky")
	var bad_files := 0
	var no_engine := 0
	var fat := 0
	for key: String in man.keys():
		var e: Dictionary = man[key]
		if not ResourceLoader.exists(SD2ShipModel.SHIP_DIR + key + ".glb"):
			bad_files += 1
		var hp: Dictionary = e.get("hardpoints", {})
		if not hp.has("engine") and e.get("role", "") != "structure":
			no_engine += 1
			print("    no engine: ", key)
		var budget: int = TRI_BUDGET["fighter"] if e.get("role", "") == "strike" else TRI_BUDGET["default"]
		if String(key).ends_with("/mothership"):
			budget = TRI_BUDGET["mothership"]
		if int(e.get("tris", 0)) > budget:
			fat += 1
			print("    over budget: ", key, " ", e.get("tris"))
	check(bad_files == 0, "every manifest entry has its .glb")
	check(no_engine == 0, "every ship has engine hardpoints")
	check(fat == 0, "every ship is inside its triangle budget")

	# a real model, built without a display
	var m := SD2ShipModel.create("solborn", "frigate", Color(1, 0, 0), 2)
	add_child(m)
	check(m.mesh != null and m.mesh.mesh != null, "frigate mesh instantiates")
	check(m.hardpoints("engine").size() >= 2, "frigate has engine nodes")
	check(m.hardpoints("turret").size() >= 2, "frigate has turret nodes")
	m.fit_radius(18.0)
	var longest: float = maxf(m.data["length"], m.data["width"]) * m.scale.x
	check(absf(longest - 36.0) < 0.5, "fit_radius scales the hull to the unit's diameter")
	m.thrust = 1.0
	m.damage = 0.5
	m.hit_flash()
	m.shield_hit(Vector3(10, 0, 0))
	m.play_wipe(0.5, true)
	check(m.shield != null, "shield shell is created on the first hit")
	m.queue_free()

	var fxm: Node = Game.modules.get("fx")
	check(fxm != null, "fx module is loaded")
	if fxm == null:
		return
	check(fxm.model_for("solborn", "heavy_cruiser", "capital") == ["solborn", "cruiser"], "model hint 'heavy_cruiser' -> cruiser")
	check(fxm.model_for("solborn", "battlecruiser", "capital")[1] == "battlecruiser", "longest alias wins")
	check(fxm.model_for("solborn", "mystery", "frigate")[1] == "frigate", "unknown hint falls back by class")
	check(fxm.model_for("pirate", "bomber", "fighter") == ["pirate", "bomber"], "pirates reuse solborn hulls")
	check(fxm.icon_for("skethra", "heavy_cruiser", "capital") != null, "icon_for resolves a def to a portrait")
	var ghost := SD2ShipModel.create("skethra", "lurker", Color(1, 0, 0), 1)
	ghost.cloak = 1.0
	check(ghost.cloak == 1.0 and is_equal_approx(float(ghost.got("cloak")), 1.0),
			"a cloaked model hands its cloak to the hull shader")
	ghost.free()
	# unit types with a hull of their own get it, whatever their "model" hint says
	check(fxm.model_for("ephyri", "frigate", "frigate", "flak_frigate") == ["ephyri", "flak_frigate"], "flak frigate has its own hull")
	check(fxm.model_for("pirate", "corvette", "corvette", "minelayer") == ["pirate", "minelayer"], "pirates get the specialist hulls too")
	check(fxm.model_for("solborn", "interceptor", "fighter", "lurker") == ["skethra", "lurker"], "a race-only hull keeps its shape in other hands")
	check(fxm.model_for("solborn", "frigate", "frigate", "no_such_type")[1] == "frigate", "an unknown type falls back to its hint")
	SD2Defs.ensure_base()
	var shared := {}
	for id: String in SD2Defs.all_ids():
		var d := SD2Defs.unit(id)
		for race: String in ["solborn", "ephyri", "skethra"]:
			if str(d.get("race", "")) != "" and str(d["race"]) != race:
				continue
			var pick: Array = fxm.model_for(race, str(d.get("model", id)), str(d.get("class", "fighter")), id)
			var key := "%s/%s" % [pick[0], pick[1]]
			if shared.has(key) and shared[key] != id:
				print("    shares a hull: ", id, " and ", shared[key], " -> ", key)
			shared[key] = id
	check(fxm.icon_for_def("skethra", SD2Defs.unit("mine") if SD2Defs.has_unit("mine") else {"id": "mine"}) != null,
			"icon_for_def gives a specialist portrait")
	for race in ["ephyri", "skethra"]:
		var pick: Array = fxm.model_for(race, "mothership", "mothership")
		check(SD2ShipModel.has_ship(SD2ShipModel.mesh_faction(pick[0]), pick[1]), "%s mothership resolves to a mesh" % race)

	# real models in a headless world
	fxm.force_models = true
	var w := start("sandbox", {"targets": true})
	var built := 0
	for u in w.units:
		if u.model is SD2ShipModel and (u.model as SD2ShipModel).mesh != null:
			built += 1
	check(built == w.units.size() and built > 0, "every unit got a ship model (%d of %d)" % [built, w.units.size()])
	check(fxm.fx != null, "an effects node exists for the world")
	var rocks := 0
	for r in w.resources:
		if r.model != null and r.model.get_node_or_null("Body") is GeometryInstance3D or \
				(r.model != null and r.model.get_node_or_null("Body") is SD2ShipModel):
			rocks += 1
	check(rocks == w.resources.size() and rocks > 0, "every resource got a model of its kind")
	# effects are safe to call with no display
	fxm.fx.explosion(Vector3.ZERO, 20.0, "solborn")
	fxm.fx.impact(Vector3.ZERO, "missile", Color.WHITE)
	fxm.fx.beam(Vector3.ZERO, Vector3(10, 0, 0), 1.0, Color.WHITE)
	fxm.hold_beam("t", Vector3.ZERO, Vector3(5, 0, 0), "mining")
	var ms := w.mothership(Game.player_team_id)
	fxm.jump_out(ms)
	fxm.jump_in(ms)
	fxm.shield_hit(ms, ms.pos + Vector3(50, 0, 0))
	# fleet-life signals reach the module without a display
	Bus.build_finished.emit(ms, ms)
	Bus.unit_promoted.emit(ms, 2)
	Bus.unit_captured.emit(ms, 1)
	Bus.unit_launched.emit(ms, ms)
	fxm.fx.debris(Vector3.ZERO, 10.0, 8)
	fxm.fx.promotion(Vector3.ZERO, 10.0, Color.RED)
	fxm.fx.damage_smoke(Vector3.ZERO, 10.0, Vector3.ZERO, 0.9)
	# area fields: a guard field is always up, a generator's only while it is switched on
	var disc := SD2Fx.make_field(SD2Fx.FIELD_GRAVWELL, 50.0, Color(0.5, 0.4, 1.0))
	check(disc != null and disc.mesh is PlaneMesh, "a field disc builds")
	disc.free()
	check(fxm.field_of(ms) == "", "a ship without a field ability shows no field")
	var had_ab: Array = ms.def["abilities"]
	ms.def["abilities"] = ["gravwell"]
	check(fxm.field_of(ms) == "", "a generator that is off shows no field")
	ms.extra["on"] = true
	ms.seen = true
	check(fxm.field_of(ms) == "gravwell", "a generator that is on shows its field")
	fxm._sync_field(ms)
	check(fxm._fields.has(ms.uid), "the field disc follows the unit")
	ms.extra.erase("on")
	for i in 60:
		fxm._step_fields(0.05)
	check(not fxm._fields.has(ms.uid), "the disc fades out when the generator stops")
	ms.def["abilities"] = had_ab
	# resources: rock, nebula pocket, wreck; each keeps its size when the core scales the holder
	for kind: String in ["ore", "nebula", "wreck"]:
		var res := w.add_resource(Vector3(400, 0, 400), 900.0, 2.0, kind)
		var body: Node3D = res.model.get_node_or_null("Body") if res.model != null else null
		var ok := body != null
		if ok and kind == "nebula":
			ok = body is MultiMeshInstance3D
		elif ok and kind == "wreck":
			ok = body is SD2ShipModel and (body as SD2ShipModel).damage == 1.0 and (body as SD2ShipModel).plumes.is_empty()
		var before: Vector3 = body.scale if body != null else Vector3.ZERO
		res.take(300.0)
		check(ok and body.scale == before and res.model.scale.x < 1.0, "a %s resource has its own look and shrinks as it is mined" % kind)
		w.remove_resource(res)
	# shots leave from the hull's own turrets in turn, not from the single point the core fires from
	var gunner := w.spawn_unit("destroyer", Game.player_team_id, Vector3(900, 0, 900), Vector3.FORWARD)
	var mark := w.spawn_unit("frigate", 1, Vector3(900, 0, 500), Vector3.BACK)
	var gm: SD2ShipModel = gunner.model
	var gpts: Array = gm.muzzle_points("gun")
	var nose: Vector3 = gunner.pos + gunner.heading * gunner.radius * 0.6
	var first: Vector3 = fxm._muzzle_point(gunner, "gun", nose)
	var second: Vector3 = fxm._muzzle_point(gunner, "gun", nose)
	check(gpts.size() >= 2 and first != second and first.distance_to(gunner.pos) < gunner.radius * 1.6,
		"a destroyer's guns fire from its turrets in turn (%d muzzles)" % gpts.size())
	var gun := {"id": "t", "kind": "gun", "damage": 1.0, "speed": 300.0, "range": 600.0}
	w.shots.launch(gunner, gun, nose, mark)
	Bus.shot_fired.emit(gun, gunner, nose, mark, mark.pos)
	var last_shot: Dictionary = w.shots.list[-1]
	check(last_shot.has("fx_off") and (last_shot["p"] as Vector3).is_equal_approx(nose), "the round is drawn from the turret while its true path is untouched")
	w.shots.beam(nose, mark.pos, {"kind": "beam"}, gunner.team_id)
	Bus.shot_fired.emit({"kind": "beam"}, gunner, nose, mark, mark.pos)
	check(gm.muzzle_points("beam").is_empty() or (w.shots.beams[-1] as Dictionary).has("fx_a"), "a beam is drawn from its emitter")
	# working beams leave from the hull's own tool, not its centre
	var digger := w.spawn_unit("collector", Game.player_team_id, Vector3(1200, 0, 900), Vector3.FORWARD)
	var head: Vector3 = fxm._work_point("fleet_%d" % digger.uid, digger.pos, "mining")
	check(head != digger.pos and head.distance_to(digger.pos) < digger.radius * 1.6
		and fxm._work_point("other", digger.pos, "mining") == digger.pos
		and fxm._work_point("fleet_%d" % gunner.uid, gunner.pos, "mining") == gunner.pos,
		"a collector's mining beam starts at its mining head")
	# Solborn turrets turn toward the target: the mesh marks turret vertices with their pivot
	# and the model swings its aim round over a moment, then home again
	var uv2: PackedVector2Array = gm.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var marked := 0
	for v2 in uv2:
		if v2.x > 500.0:
			marked += 1
	check(gm.has_turrets() and marked > 0 and marked < uv2.size() / 2, "a destroyer's turret vertices carry a pivot (%d of %d)" % [marked, uv2.size()])
	gm.aim_at(gm.mesh.global_transform * Vector3(100, 0, 0))
	gm._process(0.1)
	var part_way := gm.aim_yaw
	for i in 60:
		gm._process(0.05)
	var aim_now: Vector2 = gm.got("aim")
	check(part_way > 0.05 and part_way < 0.5 and absf(gm.aim_yaw - PI / 2.0) < 0.02 and absf(aim_now.y - 1.0) < 0.01,
		"turrets swing round to a target on the beam, not snap")
	var hub: Vector3 = gm.muzzle_points("gun")[0]
	var tip_beam: Vector3 = gm.muzzle_tip("gun", 0)
	gm.aim_rest()
	for i in 60:
		gm._process(0.05)
	var tip_fwd: Vector3 = gm.muzzle_tip("gun", 0)
	check(tip_beam.distance_to(hub) > 0.5 and tip_beam.distance_to(tip_fwd) > 0.5
		and absf(tip_beam.distance_to(hub) - tip_fwd.distance_to(hub)) < 0.01,
		"shots leave from the barrel tips, which follow the turret's aim")
	check(absf(gm.aim_yaw) < 0.02, "turrets swing home when there is no target")
	# weapon fire: a race hue for weapons with no colour of their own, the fleet's colour kept but drawn hot
	var plain := {"kind": "gun"}
	check(SD2Fx.shot_color(plain, "ephyri") != SD2Fx.shot_color(plain, "skethra") and SD2Fx.shot_color(plain, "solborn") == SD2Shots.color_of(plain), "each race's plain guns fire their own colour")
	var named := SD2Fx.shot_color({"kind": "gun", "color": "7affd9"}, "skethra")
	check(named.g > 2.0 and named.g > named.r and absf(named.r / named.g - 0.478) < 0.02, "a weapon's own colour is kept and drawn hot")
	# the fallback renderer has room for only 256 meshes with per-mesh values: there every ship
	# and rock carries its own materials instead
	SD2Inst.force(true)
	SD2ShipModel.clear_cache()
	SD2Asteroid.clear_cache()
	var red := SD2ShipModel.create("ephyri", "frigate", Color(1, 0, 0))
	var green := SD2ShipModel.create("ephyri", "frigate", Color(0, 1, 0))
	red.damage = 0.5
	check(red._own.size() == 2 and (red.got("team_color") as Color).r > 0.9 and (green.got("team_color") as Color).g > 0.9
		and is_equal_approx(float(red.got("damage")), 0.5) and is_equal_approx(float(green.got("damage")), 0.0),
		"on the fallback renderer each ship keeps its own team colour and damage")
	var own_shader: Shader = (red._own[0] as ShaderMaterial).shader
	check(not own_shader.code.contains("instance uniform") and not own_shader.code.contains("#include") and own_shader.code.contains("uniform float cloak"),
		"the fallback hull shader carries its values as plain uniforms")
	var rock_a := SD2Asteroid.resource_rock(10.0, "ore", 1.0)
	var rock_b := SD2Asteroid.resource_rock(10.0, "ore", 0.2)
	check(rock_a.material_override != rock_b.material_override
		and is_equal_approx(float((rock_b.material_override as ShaderMaterial).get_shader_parameter("ore")), 0.2),
		"on the fallback renderer each rock keeps its own richness")
	red.free(); green.free(); rock_a.free(); rock_b.free()
	SD2Inst.force(false)
	SD2ShipModel.clear_cache()
	SD2Asteroid.clear_cache()
	var dust := SD2SpaceEnv.make_dust(32)
	check(dust.multimesh.instance_count == 32, "space dust builds its motes")
	dust.free()
	advance(w, 3.0)
	await get_tree().process_frame
	check(true, "effects calls survive headless")
	var field := SD2Asteroid.field(Vector3.ZERO, Vector3(100, 20, 100), 50, 1.0, 6.0, 3)
	var n := 0
	for c in field.get_children():
		n += (c as MultiMeshInstance3D).multimesh.instance_count
	check(n == 50, "asteroid field places every rock")
	field.free()
	fxm.force_models = false
