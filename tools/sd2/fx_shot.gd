## Art screenshots.  Needs a real renderer (software Vulkan works):
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver vulkan \
##       -- --sd2-tool=fx_shot --out=/tmp/fx [--only=name,name] [--size=1920x1080]
## Shots: cloak, fields, resources, lineup_<faction>, spec_<faction> (specialist rows only), hero_<faction>, trails, battle, shields, explosion, asteroids, beams, jump
extends Node

const STEP := 1.0 / 30.0

var out_dir := "/tmp/fx"
var only: PackedStringArray = []
var size := Vector2i(1920, 1080)
var stage: Node3D
var cam: Camera3D
var env: SD2SpaceEnv
var fx: SD2Fx


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = size
	SD2Fx.fixed_delta = STEP
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func _want(n: String) -> bool:
	if only.is_empty():
		return true
	for o in only:
		if n == o or n.begins_with(o):
			return true
	return false


func snap(shot_name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, shot_name])
	print("shot: %s/%s.png" % [out_dir, shot_name])


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## A bare stage: environment, camera and an effects node, no sim.
func new_stage(preset := "azure") -> void:
	if stage != null:
		stage.queue_free()
		await get_tree().process_frame
	stage = Node3D.new()
	add_child(stage)
	env = SD2SpaceEnv.new()
	env.preset = preset
	if OS.get_cmdline_user_args().has("--noglow"):
		env.environment.glow_enabled = false
	stage.add_child(env)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 60000.0
	stage.add_child(cam)
	cam.make_current()
	fx = SD2Fx.new()
	stage.add_child(fx)


func look(from: Vector3, at: Vector3) -> void:
	cam.position = from
	cam.look_at(at, Vector3.UP)


func ship(faction: String, cls: String, at: Vector3, radius: float, yaw := 0.0, team := Color(0, 0, 0, 0)) -> SD2ShipModel:
	var m := SD2ShipModel.create(faction, cls, team, 2 if radius > 4.0 else 1)
	m.fit_radius(radius)
	m.position = at
	m.rotation.y = yaw
	m.thrust = 0.7
	stage.add_child(m)
	return m


func _run() -> void:
	for faction in ["solborn", "ephyri", "skethra", "pirate"]:
		if SD2ShipModel.classes(SD2ShipModel.mesh_faction(faction)).is_empty():
			continue
		if _want("lineup_" + faction):
			await _lineup(faction)
		elif _want("spec_" + faction):
			await _lineup(faction, true)
		if _want("hero_" + faction):
			await _hero(faction)
	if only.has("dbg"):
		await _dbg()
	for sky: String in SD2SpaceEnv.ROTATION:
		if _want("sky_" + sky):
			await _sky(sky)
	if _want("trails"):
		await _trails()
	if _want("explosion"):
		await _explosion()
	if _want("shields"):
		await _shields()
	if _want("beams"):
		await _beams()
	if _want("asteroids"):
		await _asteroids()
	if _want("jump"):
		await _jump()
	if _want("wreck"):
		await _wreck()
	if _want("cloak"):
		await _cloak()
	if _want("fields"):
		await _fields()
	if _want("resources"):
		await _resources()
	if _want("battle"):
		await _battle()
	if _want("play"):
		await _play()
	if _want("broadside"):
		await _broadside()
	if _want("mining"):
		await _mining()
	if _want("racefire"):
		await _battle("racefire", "ephyri", "skethra")


const LINE_SMALL := ["probe", "scout", "interceptor", "bomber", "corvette", "salvager", "dropship", "collector", "repair"]
const LINE_MID := ["frigate", "destroyer", "freighter", "constructor", "research", "refinery", "turret_platform", "sensor_array"]
const LINE_BIG := ["cruiser", "battlecruiser", "battleship", "carrier", "dreadnought", "mothership"]
const LINE_SPEC_SMALL := ["mine", "proximity_sensor", "drone", "mote", "bulwark", "lurker", "gunship", "minelayer"]
const LINE_SPEC_MID := ["flak_frigate", "lance_frigate", "support_frigate", "aegis_frigate", "drone_frigate", "web_frigate",
	"lance_platform", "cloak_generator", "gravwell_generator", "missile_destroyer"]
## Meshes modelled at another scale than the row they are shown in (in game every model is fitted to its unit's radius).
const LINE_SCALE := {"cloak_generator": 0.42, "gravwell_generator": 0.42, "lance_platform": 0.6}
const PRESET_OF := {"solborn": "azure", "ephyri": "verdant", "skethra": "ember", "pirate": "violet"}


func _row(faction: String, names: Array, gap: float) -> float:
	# ships side by side at true relative size; returns the row width
	var x := 0.0
	var have := SD2ShipModel.classes(SD2ShipModel.mesh_faction(faction))
	var placed: Array = []
	for n: String in names:
		if not have.has(n):
			continue
		var info := SD2ShipModel.info(SD2ShipModel.mesh_faction(faction), n)
		var k: float = LINE_SCALE.get(n, 1.0)
		var w: float = maxf(info.get("width", 10.0), info.get("height", 10.0) * 0.6) * k
		x += w * 0.5
		var m := SD2ShipModel.create(faction, n)
		m.scale = Vector3.ONE * k
		m.position = Vector3(x, 0, 0)
		m.thrust = 0.6
		stage.add_child(m)
		placed.append(m)
		x += w * 0.5 + gap
	for m: SD2ShipModel in placed:
		m.position.x -= x * 0.5
	return x


func _lineup(faction: String, spec_only := false) -> void:
	var rows := [[LINE_SMALL, 6.0, "small"], [LINE_MID, 30.0, "mid"], [LINE_BIG, 70.0, "big"],
		[LINE_SPEC_SMALL, 5.0, "spec_small"], [LINE_SPEC_MID, 22.0, "spec_mid"]]
	for r: Array in rows:
		if spec_only and not str(r[2]).begins_with("spec"):
			continue
		await new_stage(PRESET_OF.get(faction, "azure"))
		var width := _row(faction, r[0], r[1])
		var d := width * (0.84 if str(r[2]).begins_with("spec") else 0.62) + 20.0
		look(Vector3(d * 0.25, d * 0.62, -d * 0.72), Vector3(0, 0, width * 0.03))
		await snap("lineup_%s_%s" % [faction, r[2]])


func _hero(faction: String) -> void:
	var mf := SD2ShipModel.mesh_faction(faction)
	for cls: String in ["mothership", "frigate", "interceptor"]:
		if not SD2ShipModel.has_ship(mf, cls):
			continue
		await new_stage(PRESET_OF.get(faction, "azure"))
		var m := SD2ShipModel.create(faction, cls)
		m.thrust = 0.85
		stage.add_child(m)
		var c: Array = m.data.get("center", [0, 0, 0])
		var center := Vector3(c[0], c[1], c[2])
		var r: float = m.data.get("radius", 10.0)
		look(center + Vector3(0.78, 0.36, -0.62).normalized() * r * 1.9, center)
		await snap("hero_%s_%s" % [faction, cls])


func _trails() -> void:
	await new_stage("azure")
	var ships: Array = []
	for i in 5:
		var m := ship("solborn", "interceptor", Vector3(-60 + i * 9.0, i * 3.0 - 6.0, 30.0 + i * 12.0), 2.6, 0.0)
		m.thrust = 1.0
		ships.append(m)
	var big := ship("solborn", "corvette", Vector3(20, -6, 40), 6.0)
	big.thrust = 1.0
	look(Vector3(34, 14, -40), Vector3(-10, 0, -20))
	for f in 40:
		for k in ships.size():
			var m: SD2ShipModel = ships[k]
			var t := f * STEP
			# a banking turn to the right
			m.position += Vector3(sin(t * 0.9 + k * 0.1) * 0.6, 0.02 * k, -1.0).normalized() * 150.0 * STEP
			m.rotation.y = -sin(t * 0.9 + k * 0.1) * 0.5
			m.rotation.z = -0.5 * cos(t * 0.9)
		big.position += Vector3(0, 0, -80.0 * STEP)
		await get_tree().process_frame
	look(Vector3(40, 22, -190), ships[2].position + Vector3(0, 0, 30))
	await snap("trails")


func _explosion() -> void:
	await new_stage("ember")
	var a := ship("solborn", "frigate", Vector3(-45, 0, 0), 18.0, 0.5)
	a.damage = 0.8
	ship("solborn", "destroyer", Vector3(60, -10, 40), 38.0, -0.4)
	look(Vector3(-10, 26, -120), Vector3(-10, 0, 0))
	fx.explosion(Vector3(-30, 6, -20), 6.0, "solborn")
	fx.explosion(Vector3(0, 0, -10), 18.0, "solborn")
	await frames(10)
	await snap("explosion_early")
	await frames(24)
	fx.explosion(Vector3(34, 10, -30), 2.6, "ephyri")
	fx.explosion(Vector3(-52, -8, -34), 2.6, "skethra")
	await frames(8)
	await snap("explosion_late")


func _shields() -> void:
	await new_stage("azure")
	var a := ship("solborn", "destroyer", Vector3(0, 0, 0), 38.0, 0.9)
	look(Vector3(60, 24, -70), Vector3(0, 0, 0))
	await frames(2)
	a.shield_hit(a.global_position + Vector3(30, 12, -30), 1.5)
	await frames(5)
	a.shield_hit(a.global_position + Vector3(10, 20, -30), 1.0)
	a.shield_hit(a.global_position + Vector3(40, -5, 5), 1.0)
	fx.impact(a.global_position + Vector3(14, 8, -18), "missile", Color(3, 1.6, 0.5), Vector3.UP, true)
	await frames(5)
	await snap("shields")


func _resources() -> void:
	# what a collector can work: ore rock, nebula pocket, wrecks
	await new_stage("violet")
	var rock := SD2Asteroid.resource_rock(14.0, "ore", 1.0, 2)
	rock.position = Vector3(-62, 0, 0)
	stage.add_child(rock)
	var cloud := SD2Asteroid.gas_cloud(26.0, "nebula", 3)
	cloud.position = Vector3(0, 0, 14)
	stage.add_child(cloud)
	var wrecks := [["solborn", "frigate", 0, Vector3(58, 4, -4)], ["skethra", "destroyer", 1, Vector3(96, -6, 30)],
		["ephyri", "corvette", 2, Vector3(40, -8, -34)]]
	for wr: Array in wrecks:
		var hulk := SD2ShipModel.wreck(wr[0], wr[1], wr[2])
		hulk.fit_radius(16.0 if wr[1] != "corvette" else 8.0)
		hulk.position = wr[3]
		hulk.rotation = Vector3(0.4 * wr[2], 0.9 + wr[2], 0.3)
		stage.add_child(hulk)
	ship("solborn", "collector", Vector3(-16, 6, -30), 8.0, 0.4)
	look(Vector3(10, 62, -128), Vector3(14, 0, 0))
	await frames(4)
	await snap("resources")


func _fields() -> void:
	# the three area fields at a tenth of their game size round the ships that throw them
	await new_stage("azure")
	var specs := [["solborn", "gravwell_generator", SD2Fx.FIELD_GRAVWELL, Color(0.5, 0.42, 1.0), -110.0],
		["ephyri", "cloak_generator", SD2Fx.FIELD_CLOAK, Color(0.4, 0.9, 0.7), 0.0],
		["solborn", "aegis_frigate", SD2Fx.FIELD_GUARD, Color(0.4, 0.65, 1.0), 110.0]]
	for sp: Array in specs:
		var at := Vector3(sp[4], 0, 0)
		ship(sp[0], sp[1], at, 12.0, 0.6)
		var f := SD2Fx.make_field(sp[2], 50.0, sp[3])
		f.position = at
		stage.add_child(f)
		for k in 3:
			ship(sp[0], "interceptor", at + Vector3(-20 + k * 20, 3, -26 + (k % 2) * 8), 2.6, 0.6)
	look(Vector3(0, 150, -190), Vector3(0, 0, 0))
	await frames(4)
	await snap("fields")


func _cloak() -> void:
	# each pair: the same hull plain and cloaked
	await new_stage("violet")
	var rows := [["solborn", "frigate", 18.0, Color(0.16, 0.45, 1.0)], ["skethra", "lurker", 9.0, Color(1.0, 0.25, 0.2)],
		["ephyri", "frigate", 18.0, Color(0.2, 1.0, 0.6)]]
	for i in rows.size():
		var r: Array = rows[i]
		var x := (i - 1) * 44.0
		ship(r[0], r[1], Vector3(x, 0, 16), r[2], 0.9, r[3])
		var b := ship(r[0], r[1], Vector3(x, 0, -16), r[2], 0.9, r[3])
		b.cloak = 1.0
	var gen := ship("solborn", "cloak_generator", Vector3(0, 4, 62), 14.0, 0.9)
	gen.thrust = 0.3
	look(Vector3(0, 74, -104), Vector3(0, 0, 8))
	await frames(6)
	await snap("cloak")


func _beams() -> void:
	await new_stage("violet")
	var a := ship("solborn", "destroyer", Vector3(-70, 0, 20), 38.0, -1.2)
	var b := ship("solborn", "frigate", Vector3(70, 10, -10), 18.0, 1.6, Color(1, 0.3, 0.2))
	var c := ship("solborn", "collector", Vector3(0, -24, -40), 8.0, 0.4)
	var rock := SD2Asteroid.resource_rock(12.0, "ore", 1.0, 2)
	rock.position = Vector3(26, -30, -60)
	stage.add_child(rock)
	var rep := ship("solborn", "repair", Vector3(-20, 24, 30), 9.0, -2.0)
	look(Vector3(0, 30, -150), Vector3(0, 0, 0))
	fx.beam(a.hardpoint_position("beam"), b.global_position, 5.0, Color(0.5, 0.8, 1.6), SD2Fx.BEAM_ION, 30.0)
	fx.beam(c.hardpoint_position("mine"), rock.position + Vector3(-6, 4, 6), 2.0, Color(1.3, 0.75, 0.3), SD2Fx.BEAM_MINING, 30.0)
	fx.beam(rep.hardpoint_position("repair"), a.global_position + Vector3(10, 6, 0), 2.0, Color(0.4, 1.0, 0.55), SD2Fx.BEAM_REPAIR, 30.0)
	fx.beam(b.hardpoint_position("turret"), a.global_position + Vector3(20, 0, -4), 1.6, Color(1.5, 0.4, 0.3), SD2Fx.BEAM_LASER, 30.0)
	await frames(6)
	b.shield_hit(b.global_position + Vector3(-16, 0, 2), 1.4)
	fx.impact(a.global_position + Vector3(20, 0, -4), "beam", Color(1.5, 0.4, 0.3), Vector3.RIGHT)
	fx.impact(rock.position + Vector3(-6, 4, 6), "gun", Color(1.3, 0.75, 0.3), Vector3.UP)
	await snap("beams")


func _asteroids() -> void:
	await new_stage("verdant")
	var field := SD2Asteroid.field(Vector3(0, 0, 60), Vector3(380, 60, 300), 420, 1.0, 16.0, 7)
	stage.add_child(field)
	for i in 7:
		var rock := SD2Asteroid.resource_rock(10.0 + i * 3.0, ["ore", "crystal", "ore", "gas", "ore", "salvage", "ice"][i], 1.0, i)
		rock.position = Vector3(-90 + i * 32.0, sin(i * 1.7) * 14.0, 10 + cos(i * 2.3) * 40.0)
		rock.rotation = Vector3(i * 0.7, i * 1.3, i * 0.4)
		stage.add_child(rock)
	ship("solborn", "collector", Vector3(-30, 12, -30), 8.0, 0.7)
	ship("solborn", "refinery", Vector3(70, 30, -40), 24.0, 2.4)
	look(Vector3(-20, 40, -150), Vector3(0, 0, 20))
	await snap("asteroids")


func _jump() -> void:
	await new_stage("azure")
	var a := ship("solborn", "cruiser", Vector3(0, 0, 0), 38.0, 0.8)
	look(Vector3(60, 22, -80), Vector3(0, 0, 0))
	a.play_wipe(1.6, true)
	fx.jump_flash(a.position + Vector3(-22, 0, -22), 10.0)
	await frames(22)
	await snap("jump")


## The opening of a real skirmish as each of the other two peoples, on two more maps: the
## mothership close up, then the whole base from the default camera.
func _play() -> void:
	if stage != null:
		stage.queue_free()
		stage = null
	for pick: Array in [["ephyri", "belt"], ["skethra", "deep"], ["solborn", "triad"]]:
		var w := Game.start("skirmish", {"seed": 7, "force_view": true, "race": pick[0], "map": pick[1]})
		w.auto_step = false
		Game.reveal_all = false
		for i in int(8.0 / STEP):
			w.step(STEP)
		var ms := w.mothership(Game.player_team_id)
		var c := Game.camera
		c.jump_to(ms.pos, 240.0)
		c.yaw = 0.9
		c.pitch = 0.35
		c.from_dict(c.to_dict())
		# the interface fades the view in over real time, not game time: wait it out
		await get_tree().create_timer(3.0).timeout
		await frames(3)
		await snap("play_%s_close" % pick[0])
		for i in int(50.0 / STEP):
			w.step(STEP)
		c.jump_to(ms.pos, 620.0)
		c.yaw = 0.6
		c.pitch = 0.55
		c.from_dict(c.to_dict())
		await frames(3)
		await snap("play_%s_wide" % pick[0])


## A collector at work in a real skirmish, filmed close: the beam should leave its mining head.
func _mining() -> void:
	if stage != null:
		stage.queue_free()
		stage = null
	for race: String in ["solborn", "ephyri", "skethra"]:
		var w := Game.start("skirmish", {"seed": 7, "force_view": true, "race": race, "map": "belt"})
		w.auto_step = false
		Game.reveal_all = false
		var digger: SD2Unit = null
		for i in int(90.0 / STEP):
			w.step(STEP)
			if i % 20 == 0:
				for u: SD2Unit in w.units:
					if u.team_id == Game.player_team_id and u.extra.has("work") and u.order_type() == "harvest":
						digger = u
				if digger != null:
					break
		if digger == null:
			print("fx_shot mining: no collector at work for ", race)
			continue
		var c := Game.camera
		c.jump_to(digger.pos, maxf(digger.radius * 5.0, 45.0))
		c.yaw = 0.9
		c.pitch = 0.3
		c.from_dict(c.to_dict())
		await get_tree().create_timer(3.0).timeout
		await frames(4)
		await snap("mining_%s" % race)


## Capital ships trading fire at close range, filmed close: shots should leave from the turrets
## along the hull and beams from the emitters.
func _broadside() -> void:
	if stage != null:
		stage.queue_free()
		stage = null
	var w := Game.start("sandbox", {"seed": 5, "force_view": true})
	w.auto_step = false
	Game.reveal_all = true
	var pid := Game.player_team_id
	var at := Vector3(0, 40, -900)
	var mine: Array = []
	mine.append(w.spawn_unit("battlecruiser", pid, at, Vector3.RIGHT))
	mine.append(w.spawn_unit("destroyer", pid, at + Vector3(-90, 10, 60), Vector3.RIGHT))
	mine.append(w.spawn_unit("flak_frigate", pid, at + Vector3(80, -10, 70), Vector3.RIGHT))
	w.spawn_unit("battlecruiser", 1, at + Vector3(40, 0, -260), Vector3.LEFT)
	w.spawn_unit("destroyer", 1, at + Vector3(-120, 20, -240), Vector3.LEFT)
	for i in 4:
		w.spawn_unit("interceptor", 1, at + Vector3(-40 + i * 30, 30, -200), Vector3.BACK)
	SD2Orders.attack_move(mine, at + Vector3(0, 0, -120))
	for i in int(5.0 / STEP):
		w.step(STEP)
	var c := Game.camera
	for shot in 3:
		for i in 22:
			w.step(STEP)
			if i == 16:
				c.jump_to((mine[0] as SD2Unit).pos if SD2Unit.ok(mine[0]) else at, [150.0, 240.0, 110.0][shot])
				c.yaw = [0.9, 2.6, -0.4][shot]
				c.pitch = [0.3, 0.45, 0.2][shot]
				c.from_dict(c.to_dict())
			await get_tree().process_frame
		await snap("broadside_%d" % shot)


## A running fight filmed from four angles. With races given, the two sides are re-raced first,
## to show each race's own weapon fire.
func _battle(tag := "battle", my_race := "", foe_race := "") -> void:
	if stage != null:
		stage.queue_free()
		stage = null
	var w := Game.start("sandbox", {"seed": 11, "force_view": true})
	w.auto_step = false
	Game.reveal_all = true
	var pid := Game.player_team_id
	var foe := 1
	if my_race != "":
		w.team(pid).race = my_race
		w.team(foe).race = foe_race
	var at := Vector3(0, 30, -700)
	for i in 6:
		w.spawn_unit("interceptor", foe, at + Vector3(i * 14 - 40, 10, -150), Vector3.BACK)
	w.spawn_unit("frigate", foe, at + Vector3(-60, 0, -190), Vector3.BACK)
	w.spawn_unit("frigate", foe, at + Vector3(60, 20, -200), Vector3.BACK)
	w.spawn_unit("destroyer", foe, at + Vector3(0, -30, -260), Vector3.BACK)
	w.spawn_unit("destroyer", pid, at + Vector3(0, 0, 160), Vector3.FORWARD)
	w.spawn_unit("frigate", pid, at + Vector3(90, 10, 140), Vector3.FORWARD)
	for i in 5:
		w.spawn_unit("bomber", pid, at + Vector3(-90 + i * 10, 20, 120), Vector3.FORWARD)
	var army: Array = []
	for u in w.units_of(pid):
		if not u.weapons.is_empty() and u.klass != "mothership":
			army.append(u)
			u.pos += Vector3(0, 0, -420) if u.pos.z > -200 else Vector3.ZERO
	SD2Orders.attack_move(army, at + Vector3(0, 0, -200))
	# run the fight without drawing, then film the last stretch frame by frame
	for i in int(9.0 / STEP):
		w.step(STEP)
	var c := Game.camera
	for shot in 4:
		for i in 26:
			w.step(STEP)
			if i == 20:
				var mid := Vector3.ZERO
				var n := 0
				for u in w.units:
					if u.klass != "mothership" and u.pos.z < -300:
						mid += u.pos
						n += 1
				if n > 0:
					c.jump_to(mid / n, [260.0, 150.0, 420.0, 800.0][shot])
					c.yaw = [0.5, 2.4, -0.9, 0.6][shot]
					c.pitch = [0.32, 0.2, 0.5, 0.55][shot]
					c.from_dict(c.to_dict())
			await get_tree().process_frame
		await snap("%s_%d" % [tag, shot])


func _dbg() -> void:
	for mode in 4:
		await new_stage("void")
		var m := SD2ShipModel.create("solborn", "collector")
		m.thrust = 0.7
		stage.add_child(m)
		if mode == 1:
			for f in m.flares: f.visible = false
		if mode == 2:
			for p in m.plumes: p.visible = false
		if mode == 3:
			for f in m.flares: f.visible = false
			for p in m.plumes: p.visible = false
		look(Vector3(40, 30, 110), Vector3(0, 0, 0))
		await snap("dbg_%d" % mode)


## A small fleet seen from the game camera's default angle, to judge each sky as a backdrop.
func _sky(preset: String) -> void:
	await new_stage(preset)
	cam.fov = 55.0
	var faction: String = {"ember": "skethra", "verdant": "ephyri", "violet": "ephyri", "abyss": "skethra"}.get(preset, "solborn")
	ship(faction, "mothership", Vector3(0, 0, 0), 110.0, 0.5)
	for i in 4:
		ship(faction, "frigate", Vector3(-150 + i * 60, 10, 160 + (i % 2) * 40), 18.0, 0.5)
	for i in 3:
		ship(faction, "destroyer", Vector3(160 + i * 70, -10, -60 + i * 50), 30.0, 0.5)
	var off := Vector3(sin(0.6) * cos(0.55), sin(0.55), cos(0.6) * cos(0.55)) * 640.0
	look(off, Vector3.ZERO)
	await frames(4)
	await snap("sky_" + preset)


## Debris from a kill, smoke from a hurt hull, a promotion flourish and dust motes.
func _wreck() -> void:
	await new_stage("gold")
	stage.add_child(SD2SpaceEnv.make_dust())
	var hurt := ship("solborn", "destroyer", Vector3(-40, 0, 10), 34.0, 0.9)
	hurt.damage = 0.85
	var proud := ship("solborn", "frigate", Vector3(52, 6, -30), 18.0, 0.9)
	look(Vector3(30, 40, -150), Vector3(0, 0, 0))
	fx.explosion(Vector3(10, 14, 40), 18.0, "skethra", Vector3(4, 0, 0))
	for i in 50:
		if i % 2 == 0:
			fx.damage_smoke(hurt.position, 34.0, Vector3(-6, 0, -8), 0.85)
		if i == 38:
			fx.promotion(proud.position, 18.0, Color(0.16, 0.45, 1.0))
		await get_tree().process_frame
	await snap("wreck")
