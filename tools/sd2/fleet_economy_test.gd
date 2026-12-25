## Fleet module: the catalog reaches units, collectors mine and haul both
## resources, research runs through labs and changes ship numbers, and the
## build filter gates ships by technology, people, limit and Exotics.
extends SD2Test


func run() -> void:
	var fleet: SD2FleetModule = Game.modules.get("fleet")
	check(fleet != null, "fleet module is loaded")
	if fleet == null:
		return
	# ---- catalog
	for race: String in ["solborn", "ephyri", "skethra"]:
		var roster := SD2FleetCatalog.roster(race)
		check(roster.size() >= 27, "%s roster has %d ships" % [race, roster.size()])
		for id: String in roster:
			var d := SD2FleetCatalog.race_def(race, id)
			check(d.has("name") and float(d["hp"]) > 0.0, "%s %s has a row" % [race, id]) if d.is_empty() else null
	for id: String in ["mothership", "scout", "interceptor", "bomber", "corvette", "frigate", "destroyer", "collector"]:
		check(SD2Defs.has_unit(id), "core id %s is alive" % id)
	check(SD2FleetCatalog.race_def("ephyri", "frigate")["name"] == "Tide", "Ephyri assault frigate is a Tide")
	check(float(SD2FleetCatalog.race_def("ephyri", "frigate")["shield"]) > 500.0, "Ephyri frigates carry shields")
	check(float(SD2FleetCatalog.race_def("solborn", "frigate")["hp"]) > float(SD2FleetCatalog.race_def("skethra", "frigate")["hp"]), "Solborn hulls are thicker than Skethra")
	check(not SD2FleetCatalog.roster("solborn").has("lurker") and SD2FleetCatalog.roster("skethra").has("lurker"), "the Lurker is Skethra only")
	# every technology a ship needs exists, and every tech's needs exist
	var missing := 0
	for id: String in SD2FleetCatalog.SHIPS.keys():
		for tid: String in SD2FleetCatalog.SHIPS[id].get("requires", []):
			if not SD2FleetTech.TECHS.has(tid):
				missing += 1
				print("    missing tech ", tid, " for ", id)
	for tid: String in SD2FleetTech.TECHS.keys():
		for r: String in SD2FleetTech.TECHS[tid]["req"]:
			if not SD2FleetTech.TECHS.has(r):
				missing += 1
				print("    missing prerequisite ", r, " for ", tid)
			elif int(SD2FleetTech.TECHS[r]["tier"]) > int(SD2FleetTech.TECHS[tid]["tier"]):
				missing += 1
				print("    ", tid, " needs a later tier: ", r)
	check(missing == 0, "tech references are sound")
	check(SD2FleetTech.tree("solborn").size() >= 40, "tree has %d technologies" % SD2FleetTech.tree("solborn").size())

	# ---- a sandbox world
	var w := start("sandbox")
	var pid := Game.player_team_id
	var team := w.team(pid)
	var ms := w.mothership(pid)
	check(ms != null and ms.def["name"] == "Arkship", "the Solborn mothership is an Arkship")
	check(absf(ms.max_hp - float(SD2FleetCatalog.SHIPS["mothership"]["hp"]) * float(SD2FleetCatalog.RACES[team.race]["hp"])) < 1.0, "mothership hull follows the catalog (%.0f)" % ms.max_hp)
	check(team.income == SD2FleetEconomy.BASE_INCOME, "stand-in income is down to the mothership's trickle")
	check(fleet.exotics(team) == SD2FleetEconomy.START_EXOTICS, "starting Exotics are banked")
	var nebulae := 0
	for r: SD2Resource in w.resources:
		if r.kind == "nebula":
			nebulae += 1
	check(nebulae >= 3, "nebula pockets were added (%d)" % nebulae)

	# ---- mining
	var col := w.first_of(pid, "collector")
	check(col != null and col.order_type() == "harvest", "the collector starts mining on its own")
	var ru0 := team.ru
	advance(w, 90.0)
	check(team.ru > ru0 + 150.0, "RU came in from mining (%.0f -> %.0f)" % [ru0, team.ru])
	check(float(fleet.resources_info(pid)["ru_rate"]) > 0.0, "income rate is reported")
	# a second collector told to siphon the nebula
	var neb: SD2Resource = null
	for r: SD2Resource in w.resources:
		if r.kind == "nebula":
			neb = r
			break
	var col2 := w.spawn_unit("collector", pid, ms.pos + Vector3(-200, 0, 100))
	fleet.order_harvest([col2], neb)
	var x0 := fleet.exotics(team)
	advance(w, 120.0)
	check(fleet.exotics(team) > x0 + 50.0, "Exotics came in from the nebula (%.0f -> %.0f)" % [x0, fleet.exotics(team)])
	# node slots: a crowd spreads over several rocks
	var crowd: Array = []
	for i in 6:
		crowd.append(w.spawn_unit("collector", pid, ms.pos + Vector3(200 + i * 20, 0, 40)))
	fleet.order_harvest(crowd)
	advance(w, 40.0)
	var most := 0
	for r: SD2Resource in w.resources:
		most = maxi(most, fleet.economy.users_of(r, w))
	check(most <= 3, "no node is overcrowded (most %d)" % most)

	# ---- build filter
	check(ms.queue_build("frigate").begins_with("Needs research"), "frigates need research first")
	check(ms.queue_build("lurker") != "", "a Solborn yard will not build a Lurker")
	check(ms.queue_build("interceptor") == "", "interceptors need nothing")

	# ---- research
	team.ru = 20000.0
	fleet.economy.add_exotics(team, 5000.0)
	check(fleet.labs(pid) == 1, "the mothership is one lab")
	check(fleet.can_research(pid, "frigate_chassis").begins_with("Needs research"), "frigate chassis needs corvettes first")
	check(fleet.start_research(pid, "corvette_chassis") == "", "corvette chassis starts")
	check(fleet.start_research(pid, "frigate_chassis") == "", "frigate chassis queues behind it")
	var started_ru := team.ru
	check(started_ru < 20000.0, "the first project was paid for")
	var states := {}
	for e: Dictionary in fleet.research_info(pid):
		states[e["id"]] = e["state"]
	check(states["corvette_chassis"] == "researching" and states["frigate_chassis"] == "queued", "states read researching and queued")
	check(fleet.can_research(pid, "lance_weapons").find("labs") >= 0, "tier three needs a second lab")
	advance(w, 80.0)
	check(team.has_tech("corvette_chassis") and team.has_tech("frigate_chassis"), "both finished in order")
	check(ms.queue_build("frigate") == "", "frigates can be built now")
	# Exotics are paid and refunded
	var x1 := fleet.exotics(team)
	ms.cancel_build(ms.build_queue.size() - 1)
	check(fleet.exotics(team) > x1, "cancelling refunds the Exotics")
	# a research vessel is a second lab
	check(ms.queue_build("research_vessel") == "", "research vessel queued")
	advance(w, 60.0)
	check(fleet.labs(pid) == 2, "the research vessel is a second lab (%d)" % fleet.labs(pid))
	check(fleet.start_research(pid, "frigate_armor") == "", "tier three opens with two labs")
	check(fleet.start_research(pid, "kinetics_1") == "", "and a second project runs beside it")
	var active: Array = fleet.state(team)["research"]
	check(active.size() == 2, "two projects under way")
	check(fleet.cancel_research(pid, "kinetics_1"), "a project can be cancelled")
	# an upgrade reaches ships already in space
	var fr := w.first_of(pid, "frigate")
	var hp_before := fr.max_hp
	fr.hp = fr.max_hp * 0.5
	advance(w, 50.0)
	check(team.has_tech("frigate_armor"), "frigate bulkheads finished")
	check(fr.max_hp > hp_before * 1.1, "the frigate in space got its bulkheads (%.0f -> %.0f)" % [hp_before, fr.max_hp])
	check(absf(fr.hp / fr.max_hp - 0.5) < 0.05, "and kept its damage in proportion")
	# limits
	fleet.grant_tech(pid, "capital_chassis")
	fleet.grant_tech(pid, "kinetics_1")
	fleet.grant_tech(pid, "battlecruiser")
	fleet.grant_tech(pid, "lance_weapons")
	fleet.grant_tech(pid, "dreadnought")
	team.pop_cap = 400
	check(ms.queue_build("dreadnought") == "", "one dreadnought")
	check(ms.queue_build("dreadnought").begins_with("Limit"), "but not two")

	# ---- shields
	var ep := w.add_team("Ephyri", "ephyri", Color.GREEN, {"ally_group": 5})
	var tide := w.spawn_unit("frigate", ep.id, Vector3(3000, 0, 3000))
	var sh: Array = fleet.shield_of(tide)
	check(sh[1] > 500.0 and sh[0] == sh[1], "an Ephyri frigate spawns with a full shield (%.0f)" % sh[1])
	var hull := tide.hp
	tide.take_damage(300.0, null)
	check(tide.hp > hull - 1.0 and fleet.shield_of(tide)[0] < sh[1], "the shield took the hit, not the hull")
	tide.take_damage(1500.0, null)
	check(tide.alive and tide.hp < hull, "a big hit breaks through to the hull")
	advance(w, 30.0)
	check(fleet.shield_of(tide)[0] > sh[1] * 0.9, "the shield regrew out of combat")
	check(tide.hp > hull - 1500.0 + 300.0 + 10.0, "the living hull healed a little")

	# ---- save and load keep the fleet state
	var ex_before := fleet.exotics(team)
	var techs_before := team.research.size()
	check(Game.save_game("test_fleet_economy"), "saved")
	var w2 := Game.load_game("test_fleet_economy")
	check(w2 != null, "loaded")
	if w2 != null:
		w2.auto_step = false
		var t2 := w2.team(Game.player_team_id)
		check(absf(fleet.exotics(t2) - ex_before) < 0.01, "Exotics survive a load")
		check(t2.research.size() == techs_before, "research survives a load")
		var fr2 := w2.first_of(t2.id, "frigate")
		check(fr2 != null and fr2.max_hp > hp_before * 1.1, "upgraded hull survives a load")
		var ru2 := t2.ru
		advance(w2, 60.0)
		check(t2.ru > ru2, "collectors carry on mining after a load (%.0f -> %.0f)" % [ru2, t2.ru])

	# ---- slipways: the mothership works on three ships at once
	var w4 := start("sandbox", {"fleet_tech": 2, "fleet_exotics": 900.0})
	var t4 := w4.team(Game.player_team_id)
	var ms4 := w4.mothership(t4.id)
	check(t4.research.has("frigate_chassis") and not t4.research.has("capital_chassis"), "option fleet_tech starts a side with the early tree")
	check(absf(fleet.exotics(t4) - 900.0) < 0.5, "option fleet_exotics sets the starting bank")
	t4.ru = 9000.0
	check(fleet.build_lanes(ms4) == 3, "the mothership has three slipways")
	check(ms4.queue_build("frigate") == "", "a frigate is laid down")
	for i in 4:
		ms4.queue_build("interceptor")
	var built_before := int(t4.stats.get("built", 0))
	advance(w4, 3.0)
	var q: Array = ms4.build_queue
	check(q.size() == 5 and float(q[1]["progress"]) > 1.0 and float(q[2]["progress"]) > 1.0, "the second and third ships are being built too")
	check(float(q[3]["progress"]) <= 0.0, "the fourth waits for a slip")
	advance(w4, 6.0)
	check(int(t4.stats.get("built", 0)) > built_before, "a fighter finished behind the frigate launches without waiting for it")
	var still := false
	for item: Dictionary in ms4.build_queue:
		if item["id"] == "frigate":
			still = true
	check(still, "while the frigate is still on its slip")

	# ---- pirates can play a whole skirmish
	check(SD2FleetCatalog.roster("pirate").has("research_vessel") and SD2FleetCatalog.roster("pirate").has("collector"),
		"pirates can build labs and collectors")
	check(not SD2FleetCatalog.roster("pirate").has("dreadnought"), "but not everything")

	# ---- an idle collector goes back to work by itself
	var col4 := w4.first_of(t4.id, "collector")
	check(col4 != null, "the sandbox has a collector")
	if col4 != null:
		SD2Orders.stop([col4])
		advance(w4, 5.0)
		check(col4.order_type() != "harvest", "a stopped collector waits")
		advance(w4, 18.0)
		check(col4.order_type() == "harvest", "and goes back to mining after a while")
