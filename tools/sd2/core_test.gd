## Core smoke test: spawn, move, formation, fight, build, save/load, win.
extends SD2Test


func run() -> void:
	var w := start("sandbox", {"targets": true})
	var pid := Game.player_team_id
	check(w.units.size() >= 15, "sandbox spawned units (%d)" % w.units.size())
	var ms := w.mothership(pid)
	check(ms != null, "player has a mothership")

	# move in formation
	var fighters: Array = []
	for u in w.units_of(pid):
		if u.def_id == "interceptor":
			fighters.append(u)
	var dest := Vector3(600, 80, -500)
	SD2Orders.move(fighters, dest, false, SD2Formation.DELTA)
	advance(w, 20.0)
	var c := SD2Orders.centroid(fighters)
	check(c.distance_to(dest) < 80.0, "fighters reached the move point (off by %.0f)" % c.distance_to(dest))
	check(absf(c.y - 80.0) < 30.0, "they climbed to the ordered height (y %.0f)" % c.y)
	check(fighters[0].orders.is_empty(), "move order finished")

	# build a ship
	var before := w.count_of(pid, "interceptor")
	var ru := w.team(pid).ru
	check(ms.queue_build("interceptor") == "", "mothership accepts a build")
	check(w.team(pid).ru < ru, "build cost was paid")
	advance(w, 9.0)
	check(w.count_of(pid, "interceptor") == before + 1, "the interceptor launched")
	check(ms.queue_build("nonsense") != "", "unknown build refused")

	# fight: send everything at the targets
	var army: Array = []
	for u in w.units_of(pid):
		if not u.weapons.is_empty() and u.klass != "mothership":
			army.append(u)
	var foes := w.enemies_of(pid).size()
	check(foes > 0, "there are enemies (%d)" % foes)
	SD2Orders.attack_move(army, Vector3(0, 0, -1350))
	advance(w, 90.0)
	check(w.enemies_of(pid).size() < foes, "some enemies died (%d -> %d)" % [foes, w.enemies_of(pid).size()])

	# save and load
	var units_before := w.units.size()
	var t_before := w.time
	var ru_before := w.team(pid).ru
	check(Game.save_game("test_core"), "saved")
	var w2 := Game.load_game("test_core")
	check(w2 != null and w2 != w, "loaded a new world")
	if w2 != null:
		w2.auto_step = false
		check(w2.units.size() == units_before, "same unit count after load (%d vs %d)" % [w2.units.size(), units_before])
		check(absf(w2.time - t_before) < 0.01, "same clock after load")
		check(absf(w2.team(Game.player_team_id).ru - ru_before) < 0.01, "same bank after load")
		advance(w2, 2.0)
		check(w2.mothership(Game.player_team_id) != null, "mothership survives a load")

	# skirmish runs and can be won
	var w3 := start("skirmish", {"enemies": 1})
	check(w3.teams.size() == 2, "skirmish has two sides")
	advance(w3, 30.0)
	check(not w3.ended, "skirmish still running after 30 s")
	var ems := w3.mothership(1)
	check(ems != null, "enemy has a mothership")
	if ems != null:
		ems.take_damage(1e9, null)
		advance(w3, 2.0)
		check(w3.ended and bool(Game.last_result.get("won", false)), "killing the enemy mothership wins")

	# patrol: out, back, and it survives a save
	var w4 := start("sandbox", {"targets": 0})
	var scout: SD2Unit = null
	for u in w4.units_of(Game.player_team_id):
		if u.klass == "fighter":
			scout = u
			break
	check(scout != null and SD2Orders.handlers.has("patrol"), "patrol is a registered order")
	if scout != null:
		var p0 := scout.pos
		var far := p0 + Vector3(260, 0, 0)
		SD2Orders.custom([scout], "patrol", {"pos": far})
		check(scout.order_type() == "patrol", "a fighter takes a patrol order")
		var reached := false
		var back := false
		for i in 900:
			w4.step(1.0 / 30.0)
			if scout.pos.distance_to(far) < 60.0:
				reached = true
			if reached and scout.pos.distance_to(p0) < 60.0:
				back = true
				break
		check(reached and back, "it flies to the far end and comes back")
		check(scout.order_type() == "patrol", "and keeps patrolling")
		Game.save_game("test_core", true)
		var w5 := Game.load_game("test_core")
		var again: SD2Unit = w5.unit(scout.uid) if w5 != null else null
		check(again != null and again.order_type() == "patrol" and again.orders[0].get("from_pos") is Vector3, "the patrol survives a save and load")
	DirAccess.remove_absolute(Game.save_path("test_core"))

	# a big hull sent steeply up stays level and still arrives
	var w6 := start("sandbox", {"targets": 0})
	var big := w6.mothership(Game.player_team_id)
	check(big != null, "sandbox has a mothership")
	if big != null:
		var top := big.pos + Vector3(40, 260, 0)
		SD2Orders.move([big], top)
		var worst := 0.0
		for i in 2400:
			w6.step(1.0 / 30.0)
			worst = maxf(worst, absf(big.heading.y))
		check(worst < 0.4, "a mothership climbing steeply keeps its deck level (worst tilt %.2f)" % worst)
		check(big.order_type() == "idle" and big.pos.y > 190.0, "and still arrives above where it started")
		var rest := big.pos
		for i in 900:
			w6.step(1.0 / 30.0)
		check(big.pos.distance_to(rest) < 3.0, "collectors unloading do not push it off station (moved %.1f)" % big.pos.distance_to(rest))
