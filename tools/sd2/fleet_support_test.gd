## Fleet module: docking and repair, retiring, salvage and capture, mines,
## ramming, drones, cloak and detection, gravity wells, webs, bulwark
## fields and point defence against torpedoes.
extends SD2Test

var fleet: SD2FleetModule


func _clear(w: SD2World) -> void:
	for u: SD2Unit in w.units.duplicate():
		if u.klass != "mothership":
			u.extra["retired"] = true
			u.die(null)


func run() -> void:
	fleet = Game.modules.get("fleet")
	var w := start("sandbox")
	var pid := Game.player_team_id
	var eid := 1
	var team := w.team(pid)
	var ms := w.mothership(pid)
	_clear(w)
	team.ru = 50000.0
	fleet.economy.add_exotics(team, 20000.0)
	for tid: String in SD2FleetTech.TECHS.keys():
		if not SD2FleetTech.TECHS[tid].has("faction"):
			fleet.grant_tech(pid, tid)
			fleet.grant_tech(eid, tid)

	# ---- docking heals and launches
	var f := w.spawn_unit("interceptor", pid, ms.pos + Vector3(300, 0, 0))
	f.hp = f.max_hp * 0.3
	fleet.order_dock([f])
	advance(w, 8.0)
	check(f.extra.has("docked") or f.hp > f.max_hp * 0.9, "the fighter reached the dock")
	advance(w, 12.0)
	check(not f.extra.has("docked") and f.hp >= f.max_hp - 0.1, "it was repaired and launched (%.0f/%.0f)" % [f.hp, f.max_hp])
	check(not f.frozen and not f.untargetable, "and is back in the fight")
	# stay docked, then leave on a new order
	fleet.order_dock([f], ms, true)
	advance(w, 10.0)
	check(f.extra.has("docked") and f.untargetable, "ordered to stay, it stays inside")
	check(fleet.unit_info(ms)["hold_used"] == 1, "the dock counts it")
	SD2Orders.move([f], ms.pos + Vector3(400, 0, 0))
	advance(w, 1.0)
	check(not f.extra.has("docked") and not f.frozen, "a move order launches it")
	# retire
	var ru := team.ru
	SD2Orders.custom([f], "retire", {})
	advance(w, 15.0)
	check(not SD2Unit.ok(f) and team.ru > ru, "retiring scraps the ship for a refund")

	# ---- repair corvette, by order and on its own
	var hurt := w.spawn_unit("frigate", pid, ms.pos + Vector3(-400, 0, -300))
	hurt.hp = hurt.max_hp * 0.5
	var mender := w.spawn_unit("repair_corvette", pid, ms.pos + Vector3(-300, 0, -200))
	advance(w, 3.0)
	check(mender.order_type() == "repair", "an idle repair corvette finds work by itself")
	advance(w, 20.0)
	check(hurt.hp > hurt.max_hp * 0.55, "the frigate is being mended (%.0f%%)" % (100.0 * hurt.hp / hurt.max_hp))
	_clear(w)

	# ---- salvage: two corvettes seize a frigate and tow it home
	var prize := w.spawn_unit("frigate", eid, ms.pos + Vector3(900, 0, 0))
	prize.stance = SD2Unit.Stance.PASSIVE
	var s1 := w.spawn_unit("salvager", pid, ms.pos + Vector3(700, 0, 30))
	var s2 := w.spawn_unit("salvager", pid, ms.pos + Vector3(700, 0, -30))
	check(SD2FleetSupport.salvage_need(prize) == 2, "a frigate takes two salvagers")
	fleet.order_salvage([s1, s2], prize)
	advance(w, 12.0)
	check(prize.team_id == pid and prize.extra.has("towed"), "the frigate was seized and is under tow")
	check(prize.frozen, "a towed hull is helpless")
	advance(w, 60.0)
	check(prize.team_id == pid and not prize.extra.has("towed") and not prize.frozen, "the prize reached home and joined the fleet")
	check(prize.def["name"] == "Recluse", "it is still a Skethra Recluse")
	check(not s1.frozen and not s1.extra.has("latched"), "the salvagers let go")
	# a broken tow gives the hull back
	var prize2 := w.spawn_unit("frigate", eid, ms.pos + Vector3(1500, 0, 0))
	prize2.stance = SD2Unit.Stance.PASSIVE
	fleet.order_salvage([s1, s2], prize2)
	advance(w, 30.0)
	check(prize2.team_id == pid and prize2.extra.has("towed"), "a second frigate is seized")
	s1.take_damage(1e6, null)
	advance(w, 1.0)
	check(prize2.team_id == eid and not prize2.frozen, "killing a salvager frees it")
	_clear(w)

	# ---- mines
	var layer := w.spawn_unit("minelayer", pid, ms.pos + Vector3(600, 0, 0))
	fleet.order_mines([layer], ms.pos + Vector3(1200, 0, 0))
	advance(w, 12.0)
	var mines := w.count_of(pid, "mine")
	check(mines >= 2, "the minelayer sowed mines (%d)" % mines)
	var mine := w.first_of(pid, "mine")
	check(mine.untargetable, "mines are hidden")
	var victim := w.spawn_unit("interceptor", eid, mine.pos + Vector3(0, 30, 0))
	victim.stance = SD2Unit.Stance.PASSIVE
	advance(w, 1.0)
	check(not SD2Unit.ok(victim), "a fighter that flies into a mine dies")
	check(w.count_of(pid, "mine") < mines, "and the mine is spent")
	# a proximity sensor reveals them
	var mine2 := w.first_of(pid, "mine")
	if mine2 != null:
		var eye := w.spawn_unit("proximity_sensor", eid, mine2.pos + Vector3(0, 0, 400))
		eye.stance = SD2Unit.Stance.PASSIVE
		advance(w, 1.0)
		check(not mine2.untargetable, "a proximity sensor reveals a mine")
	_clear(w)

	# ---- ramming
	var ram := w.spawn_unit("interceptor", pid, ms.pos + Vector3(500, 0, 0))
	var hull := w.spawn_unit("frigate", eid, ms.pos + Vector3(900, 0, 0))
	hull.stance = SD2Unit.Stance.PASSIVE
	var hp0 := hull.hp + float(fleet.shield_of(hull)[0])
	fleet.order_kamikaze([ram], hull)
	# look the moment it hits: shields grow back
	for i in 100:
		advance(w, 0.1)
		if not SD2Unit.ok(ram):
			break
	check(not SD2Unit.ok(ram), "the rammer is gone")
	check(hull.hp + float(fleet.shield_of(hull)[0]) < hp0 - 100.0, "and the frigate felt it (%.0f of %.0f, rammer hull %.0f)" % [hull.hp + float(fleet.shield_of(hull)[0]), hp0, ram.max_hp if is_instance_valid(ram) else -1.0])
	_clear(w)

	# ---- drones
	var ep := w.add_team("Ephyri", "ephyri", Color.GREEN, {"ally_group": 0})
	var polyp := w.spawn_unit("drone_frigate", ep.id, ms.pos + Vector3(-900, 0, 0))
	advance(w, 16.0)
	check(w.count_of(ep.id, "drone") == 6, "the drone frigate budded six drones (%d)" % w.count_of(ep.id, "drone"))
	polyp.take_damage(1e6, null)
	advance(w, 1.5)
	check(w.count_of(ep.id, "drone") == 0, "drones die with their tender")

	# ---- cloak
	var lurk := w.spawn_unit("lurker", eid, ms.pos + Vector3(0, 0, -1500))
	lurk.stance = SD2Unit.Stance.PASSIVE
	advance(w, 0.5)
	check(lurk.untargetable and lurk.extra.has("cloaked"), "a Lurker is cloaked")
	var eye2 := w.spawn_unit("proximity_sensor", pid, lurk.pos + Vector3(300, 0, 0))
	advance(w, 0.5)
	check(not lurk.untargetable, "a proximity sensor finds it")
	eye2.die(null)
	advance(w, 0.5)
	check(lurk.untargetable, "and it fades again when the sensor is gone")
	var gen := w.spawn_unit("cloak_generator", pid, ms.pos + Vector3(0, 0, 900))
	var hidden := w.spawn_unit("frigate", pid, ms.pos + Vector3(60, 0, 900))
	fleet.set_ability([gen], true)
	advance(w, 0.6)
	check(hidden.untargetable and gen.untargetable, "a cloak generator hides the ships around it")
	check(float(gen.extra["energy"]) < 100.0, "and drains its cells")
	fleet.set_ability([gen], false)
	advance(w, 1.2)
	check(not hidden.untargetable, "switching it off shows them again")
	_clear(w)

	# ---- gravity well and web
	var well := w.spawn_unit("gravwell_generator", pid, ms.pos + Vector3(0, 0, -900))
	var fly := w.spawn_unit("interceptor", eid, ms.pos + Vector3(100, 0, -900))
	fly.stance = SD2Unit.Stance.PASSIVE
	var top := fly.max_speed
	fleet.set_ability([well], true)
	advance(w, 0.6)
	check(fly.max_speed < top * 0.2, "a gravity well pins strike craft (%.0f -> %.0f)" % [top, fly.max_speed])
	check(fleet.support.in_enemy_well(fly.pos, eid), "and the point reads as inside an enemy well")
	var jumper := w.spawn_unit("frigate", eid, ms.pos + Vector3(-100, 0, -900))
	jumper.stance = SD2Unit.Stance.PASSIVE
	check(SD2Hyperspace.can_jump(jumper, Vector3(3000, 0, 3000)) == "Held by a gravity well", "it also blocks hyperspace")
	fleet.set_ability([well], false)
	advance(w, 1.5)
	check(absf(fly.max_speed - top) < 0.5, "released, the fighter flies again")
	_clear(w)
	var weaver := w.spawn_unit("web_frigate", eid, ms.pos + Vector3(0, 0, -1300))
	var caught := w.spawn_unit("corvette", pid, ms.pos + Vector3(0, 0, -1000))
	caught.stance = SD2Unit.Stance.PASSIVE
	var top2 := caught.max_speed
	advance(w, 5.0)
	check(caught.max_speed < top2 * 0.6, "a web slows what it touches (%.0f -> %.0f)" % [top2, caught.max_speed])
	_clear(w)

	# ---- bulwark field
	var aegis := w.spawn_unit("aegis_frigate", pid, ms.pos + Vector3(0, 0, 1200))
	var ward := w.spawn_unit("frigate", pid, ms.pos + Vector3(80, 0, 1200))
	advance(w, 0.6)
	var before := ward.hp + float(fleet.shield_of(ward)[0])
	ward.take_damage(1000.0, null)
	var lost := before - ward.hp - float(fleet.shield_of(ward)[0])
	check(lost < 800.0 and lost > 600.0, "a bulwark field stops a quarter of a hit (lost %.0f)" % lost)
	_clear(w)

	# ---- point defence against torpedoes
	var stopped := [0]
	fleet.torpedo_intercepted.connect(func(_p: Vector3) -> void: stopped[0] += 1)
	var bc := w.spawn_unit("battlecruiser", pid, ms.pos + Vector3(0, 0, -1600))
	bc.stance = SD2Unit.Stance.PASSIVE
	var md := w.spawn_unit("missile_destroyer", eid, ms.pos + Vector3(0, 0, -2300))
	SD2Orders.attack([md], bc)
	advance(w, 60.0)
	check(stopped[0] > 0, "point defence shot torpedoes down (%d)" % stopped[0])
	_clear(w)

	# ---- save and load with a ship docked
	var f2 := w.spawn_unit("interceptor", pid, ms.pos + Vector3(250, 0, 0))
	fleet.order_dock([f2], ms, true)
	advance(w, 8.0)
	check(f2.extra.has("docked"), "a fighter is docked before the save")
	check(Game.save_game("test_fleet_support"), "saved")
	var w2 := Game.load_game("test_fleet_support")
	check(w2 != null, "loaded")
	if w2 != null:
		w2.auto_step = false
		var inside: SD2Unit = null
		for u: SD2Unit in w2.units_of(Game.player_team_id):
			if u.extra.has("docked"):
				inside = u
		check(inside != null and inside.frozen, "the docked fighter is still docked after a load")
		if inside != null:
			SD2Orders.move([inside], inside.pos + Vector3(300, 0, 0))
			advance(w2, 2.0)
			check(not inside.extra.has("docked") and not inside.frozen, "and launches on a new order")
