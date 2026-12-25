## Fleet module: the computer commander.  A hard commander is left alone
## with an idle player for four and a half minutes and has to have built
## an economy, researched, raised a mixed fleet and launched an attack.
extends SD2Test


func run() -> void:
	var w := start("skirmish", {"map": "crossing", "enemies": 1, "difficulty": 2, "seed": 77})
	var fleet: SD2FleetModule = Game.modules["fleet"]
	check(Game.ai_factory.is_valid(), "the fleet module supplies the commander")
	var team: SD2Team = null
	for t: SD2Team in w.teams:
		if t.is_ai:
			team = t
	check(team != null, "there is a computer side")
	var ai: SD2FleetAI = null
	for n in w.scenario.get_children():
		if n is SD2FleetAI:
			ai = n
	check(ai != null and ai.team == team, "and it is run by SD2FleetAI")
	check(float(fleet.state(team)["income_mul"]) > 1.0, "a hard commander mines faster")
	check(SD2FleetAI.dps_through(SD2Defs.unit("interceptor"), "mothership") < SD2FleetAI.dps_through(SD2Defs.unit("interceptor"), "fighter") * 0.2,
		"it knows light guns do nothing to a mothership")

	advance(w, 150.0)
	var collectors := w.count_of(team.id, "collector")
	check(collectors >= 5, "it has grown its mining fleet (%d collectors)" % collectors)
	check(team.research.size() >= 3, "it has researched (%d projects)" % team.research.size())
	check(float(fleet.state(team)["mined_ru"]) > 800.0, "its collectors have brought RU home (%.0f)" % float(fleet.state(team)["mined_ru"]))
	check(float(fleet.state(team)["mined_exotics"]) > 0.0, "and Exotics")
	check(w.count_of(team.id, "research_vessel") >= 1 or fleet.owned_and_queued(team, "research_vessel") >= 1, "it has laid down a research vessel")

	advance(w, 120.0)
	var classes := {}
	var warships := 0
	for u: SD2Unit in w.units_of(team.id):
		if SD2FleetAI.is_warship(u):
			classes[u.klass] = true
			warships += 1
	check(int(team.stats.get("built", 0)) >= 12, "it has been building (%d ships)" % int(team.stats.get("built", 0)))
	check(classes.size() >= 2 or int(team.stats.get("lost", 0)) > 0, "its fleet is mixed (%s)" % str(classes.keys()))
	check(team.research.size() >= 6, "research has gone on (%d projects)" % team.research.size())
	var mem: Dictionary = ai.memory()
	check(int(mem["wave"]) >= 1, "it has launched an attack wave")
	var on_the_way := 0
	for u: SD2Unit in w.units_of(team.id):
		if str(u.extra.get("ai", "")) == "wave":
			on_the_way += 1
	check(on_the_way > 0 or int(team.stats.get("lost", 0)) > 0 or mem["phase"] == "build", "the wave has ships in it (%d)" % on_the_way)
	check(team.ru < 2500.0, "it spends what it mines (%.0f RU banked)" % team.ru)
	# three slipways: the mothership works on more than one ship at a time
	var ms := w.mothership(team.id)
	check(fleet.build_lanes(ms) == 3, "the mothership has three slipways")

	# Normal is meant to be beaten by a new player: poorer and slower to attack
	w = start("skirmish", {"map": "crossing", "enemies": 1, "difficulty": 1, "seed": 78})
	fleet = Game.modules["fleet"]
	team = null
	for t: SD2Team in w.teams:
		if t.is_ai:
			team = t
	ai = null
	for n in w.scenario.get_children():
		if n is SD2FleetAI:
			ai = n
	check(float(fleet.state(team)["income_mul"]) < 1.0, "a normal commander mines a little slower than the player")
	advance(w, 170.0)
	check(int(ai.memory()["wave"]) == 0, "and has not attacked in the first three minutes")
	var raiders := 0
	for u: SD2Unit in w.units_of(team.id):
		if SD2FleetAI.is_warship(u) and u.pos.distance_to(w.mothership(team.id).pos) > 2500.0:
			raiders += 1
	check(raiders == 0, "nor sent raiders (%d away from home)" % raiders)
	ai.set_difficulty(2)
	check(float(fleet.state(team)["income_mul"]) > 1.0, "set_difficulty changes a commander after setup")

	# two normal commanders on one side each run a smaller economy
	w = start("skirmish", {"map": "triad", "enemies": 2, "difficulty": 1, "seed": 79})
	fleet = Game.modules["fleet"]
	advance(w, 6.0)
	var shared := 0
	for t: SD2Team in w.teams:
		if t.is_ai and absf(float(fleet.state(t)["income_mul"]) - float(SD2FleetAI.INCOME[1]) * 0.78) < 0.01:
			shared += 1
	check(shared == 2, "two allied normal commanders each mine at 78%% of a lone one (%d of 2)" % shared)
