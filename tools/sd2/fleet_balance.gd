## Balance report for the fleet thread: every warship against every other
## at equal value, headless.  Prints who wins and how much of the winner
## is left, then a league table.
##   godot --headless --path . -- --sd2-tool=fleet_balance [--budget=2400] [--race=solborn] [--only=bomber,frigate]
##   godot --headless --path . -- --sd2-tool=fleet_balance --peoples     the same mixed fleet, people against people
## A cell reads from the row's side: "+62" the row won with 62% of its
## value left, "-40" the column won with 40% left, "=" nobody could finish.
extends Node

const TIME_LIMIT := 200.0


func _ready() -> void:
	var budget := 2400.0
	var race := "solborn"
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--budget="):
			budget = float(a.trim_prefix("--budget="))
		elif a.begins_with("--race="):
			race = a.trim_prefix("--race=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	var w: SD2World = Game.start("sandbox", {"view": false, "seed": 3})
	w.auto_step = false
	if OS.get_cmdline_user_args().has("--peoples"):
		_peoples(w)
		Game.stop()
		get_tree().quit(0)
		return
	for t: SD2Team in w.teams:
		t.race = race
	SD2FleetCatalog.invalidate()
	var ids: Array = []
	for id: String in SD2FleetCatalog.roster(race):
		var d := SD2FleetCatalog.race_def(race, id)
		if SD2FleetAI.WARSHIP_ROLES.has(str(d.get("role", ""))) and not (d["weapons"] as Array).is_empty():
			if only.is_empty() or only.has(id):
				ids.append(id)
	var score := {}
	for id: String in ids:
		score[id] = [0, 0, 0]          # wins, losses, draws
	var head := "%-18s" % ""
	for id: String in ids:
		head += "%6s" % id.substr(0, 5)
	print(head)
	for a: String in ids:
		var line := "%-18s" % a
		for b: String in ids:
			if a == b:
				line += "%6s" % "."
				continue
			var r := _fight(w, a, b, budget)
			if r > 0.03:
				score[a][0] += 1
				line += "%6s" % ("+%d" % int(r * 100.0))
			elif r < -0.03:
				score[a][1] += 1
				line += "%6s" % ("%d" % int(r * 100.0))
			else:
				score[a][2] += 1
				line += "%6s" % "="
		print(line)
	print("")
	print("%-18s %5s %5s %5s   value  count at %d" % ["ship", "won", "lost", "draw", int(budget)])
	for id: String in ids:
		var d := SD2FleetCatalog.race_def(race, id)
		var v := SD2FleetCatalog.value(d)
		print("%-18s %5d %5d %5d   %5d  %d" % [id, score[id][0], score[id][1], score[id][2], int(v), maxi(1, int(round(budget / v)))])
	Game.stop()
	get_tree().quit(0)


## Share of its value the winner keeps: positive when `a` wins.
func _fight(w: SD2World, a: String, b: String, budget: float) -> float:
	for u: SD2Unit in w.units.duplicate():
		u.die()
	w.step(1.0 / 30.0)
	var race: String = w.team(0).race
	var va := SD2FleetCatalog.value(SD2FleetCatalog.race_def(race, a))
	var vb := SD2FleetCatalog.value(SD2FleetCatalog.race_def(race, b))
	var na := maxi(1, int(round(budget / va)))
	var nb := maxi(1, int(round(budget / vb)))
	var ga: Array = []
	var gb: Array = []
	for i in na:
		ga.append(w.spawn_unit(a, 0, Vector3((i % 12) * 16.0 - 90.0, (i / 12) * 14.0, 550), Vector3.FORWARD))
	for i in nb:
		gb.append(w.spawn_unit(b, 1, Vector3((i % 12) * 16.0 - 90.0, (i / 12) * 14.0, -550), Vector3.BACK))
	var start_a := SD2FleetAI.worth_of(ga)
	var start_b := SD2FleetAI.worth_of(gb)
	SD2Orders.attack_move(ga, Vector3(0, 0, -550))
	SD2Orders.attack_move(gb, Vector3(0, 0, 550))
	var t0 := w.time
	while w.time - t0 < TIME_LIMIT:
		w.step(1.0 / 30.0)
		if _alive(ga) == 0 or _alive(gb) == 0:
			break
		# whoever finished the trip turns round for the survivors
		if int((w.time - t0) * 30.0) % 300 == 299:
			var ca := _centre(ga)
			var cb := _centre(gb)
			SD2Orders.attack_move(_live(ga), cb)
			SD2Orders.attack_move(_live(gb), ca)
	var left_a := SD2FleetAI.worth_of(_live(ga)) / maxf(1.0, start_a)
	var left_b := SD2FleetAI.worth_of(_live(gb)) / maxf(1.0, start_b)
	if _alive(gb) == 0 and _alive(ga) > 0:
		return left_a
	if _alive(ga) == 0 and _alive(gb) > 0:
		return -left_b
	# time ran out: call it for a side only if it is far ahead
	if left_a > left_b + 0.35:
		return left_a - left_b
	if left_b > left_a + 0.35:
		return -(left_b - left_a)
	return 0.0


func _live(g: Array) -> Array:
	var out: Array = []
	for u in g:
		if SD2Unit.ok(u):
			out.append(u)
	return out


func _alive(g: Array) -> int:
	return _live(g).size()


func _centre(g: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for u in g:
		if SD2Unit.ok(u):
			c += (u as SD2Unit).pos
			n += 1
	return c / float(maxi(1, n))


## The same mixed fleets flown by each people against each other people.
const MIXED := [
	{"interceptor": 12, "bomber": 6, "corvette": 4, "gunship": 2},
	{"interceptor": 8, "bomber": 8, "corvette": 4, "frigate": 3, "flak_frigate": 1},
	{"interceptor": 10, "bomber": 6, "gunship": 3, "frigate": 3, "lance_frigate": 2, "destroyer": 2},
]


func _peoples(w: SD2World) -> void:
	var races := [SD2FleetCatalog.SOLBORN, SD2FleetCatalog.EPHYRI, SD2FleetCatalog.SKETHRA]
	for fi in MIXED.size():
		print("fleet %d: %s" % [fi + 1, str(MIXED[fi])])
		for a: String in races:
			var line := "  %-8s" % a
			for b: String in races:
				if a == b:
					line += "%10s" % "."
					continue
				var r := _mixed_fight(w, a, b, MIXED[fi])
				line += "%10s" % ("%+d vs %s" % [int(r * 100.0), b.substr(0, 3)])
			print(line)


func _mixed_fight(w: SD2World, ra: String, rb: String, fleet_row: Dictionary) -> float:
	for u: SD2Unit in w.units.duplicate():
		u.die()
	w.step(1.0 / 30.0)
	w.team(0).race = ra
	w.team(1).race = rb
	SD2FleetCatalog.invalidate()
	var ga: Array = []
	var gb: Array = []
	var n := 0
	for id: String in fleet_row.keys():
		for i in int(fleet_row[id]):
			var x := (n % 10) * 22.0 - 100.0
			var y := (n / 10) * 20.0
			ga.append(w.spawn_unit(id, 0, Vector3(x, y, 600), Vector3.FORWARD))
			gb.append(w.spawn_unit(id, 1, Vector3(x, y, -600), Vector3.BACK))
			n += 1
	var start_a := SD2FleetAI.worth_of(ga)
	var start_b := SD2FleetAI.worth_of(gb)
	SD2Orders.attack_move(ga, Vector3(0, 0, -600))
	SD2Orders.attack_move(gb, Vector3(0, 0, 600))
	var t0 := w.time
	while w.time - t0 < 300.0:
		w.step(1.0 / 30.0)
		if _alive(ga) == 0 or _alive(gb) == 0:
			break
		if int((w.time - t0) * 30.0) % 300 == 299:
			var ca := _centre(ga)
			var cb := _centre(gb)
			SD2Orders.attack_move(_live(ga), cb)
			SD2Orders.attack_move(_live(gb), ca)
	return SD2FleetAI.worth_of(_live(ga)) / maxf(1.0, start_a) - SD2FleetAI.worth_of(_live(gb)) / maxf(1.0, start_b)
