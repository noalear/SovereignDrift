## The Endless Drift: chart generation, every sector kind, the drive, the Hunt,
## jumping out with the fleet, perks, havens, losing, and the Gate.
extends SD2Test


func _enter(kind: String, depth := 3) -> SD2World:
	var d: SD2Drift = Game.drift
	# rewrite one of the current choices to the kind under test
	var n: Dictionary = d.choices()[0]
	n["kind"] = kind
	n["depth"] = depth
	d.run["at"] = int(n["id"])
	d.run["depth"] = depth
	var w := start("drift", {"node": int(n["id"])})
	return w


func run() -> void:
	var d: SD2Drift = Game.drift
	d.new_run({"seed": 42})
	check(d.has_run(), "a run starts")
	var nodes: Array = d.run["nodes"]
	check(nodes.size() > SD2Drift.DEPTHS * 2, "the chart has sectors (%d)" % nodes.size())
	# every sector is reachable and the Gate is last
	var reach := {0: true}
	for n in nodes:
		if reach.has(int(n["id"])):
			for l in n["links"]:
				reach[int(l)] = true
	check(reach.size() == nodes.size(), "every sector can be reached (%d of %d)" % [reach.size(), nodes.size()])
	check(nodes[nodes.size() - 1]["kind"] == "boss", "the Gate is the last sector")
	var text := JSON.stringify(d.run)
	d.run = JSON.parse_string(text)
	d._normalize()
	check(d.choices().size() >= 2, "choices survive a JSON round trip (%d)" % d.choices().size())
	check(not d.travel(nodes.size() - 1), "cannot jump straight to the Gate")

	# a patrol sector: fleet arrives, drive charges, objective pays, jump keeps the fleet
	var ships := (d.run["fleet"] as Array).size()
	var w := _enter("battle")
	var sc: SD2DriftEncounter = w.scenario
	var pid := Game.player_team_id
	check(w.units_of(pid).size() == ships, "the carried fleet arrives (%d ships)" % ships)
	check(w.units_of(sc.foe).size() > 0, "a patrol is waiting (%d)" % w.units_of(sc.foe).size())
	check(not sc.can_jump(), "the drive is not charged on arrival")
	advance(w, SD2DriftEncounter.CHARGE_TIME + 2.0)
	check(sc.can_jump(), "the drive charges in time")
	var ru := w.team(pid).ru
	for u in w.units_of(sc.foe).duplicate():
		u.take_damage(1e9, w.mothership(pid))
	advance(w, 1.5)
	check(sc.objective_done and w.team(pid).ru > ru, "clearing the patrol completes the objective and pays")
	var veteran: SD2Unit = w.mothership(pid)
	check(veteran.kills > 0, "kills are credited")
	var bank := w.team(pid).ru
	sc.jump()
	advance(w, SD2DriftEncounter.LEAVE_TIME + 0.5)
	check(w.ended, "jumping ends the sector")
	check(bool(d.current()["done"]) and int(d.run["sectors"]) == 1, "the sector is marked done")
	check(absf(float(d.run["ru"]) - bank) < 30.0, "the bank carries over")
	check((d.run["fleet"] as Array).size() == ships, "the fleet carries over")

	# the Hunt arrives if you stay
	w = _enter("field")
	sc = w.scenario
	sc.hunt_in = 1.0
	advance(w, 2.0)
	check(sc.hunt_wave == 1 and w.units_of(sc.foe).size() > 0, "the Hunt arrives when the clock runs out")

	# ambush
	w = _enter("ambush")
	sc = w.scenario
	check(w.units_of(sc.foe).is_empty(), "an ambush sector looks empty")
	advance(w, 26.0)
	check(w.units_of(sc.foe).size() >= 3, "then they jump in (%d)" % w.units_of(sc.foe).size())

	# derelicts can be recovered
	w = _enter("derelict")
	sc = w.scenario
	pid = Game.player_team_id
	var wrecks: Array = w.units_of(sc.neutral).duplicate()
	check(wrecks.size() > 0, "derelicts are present (%d)" % wrecks.size())
	var wreck: SD2Unit = wrecks[0]
	check(not w.hostile(pid, sc.neutral), "derelicts are not hostile")
	var tug: SD2Unit = w.first_of(pid, "corvette")
	tug.pos = wreck.pos + Vector3(40, 0, 0)
	tug.position = tug.pos
	sc.raid_in = 9999.0
	advance(w, SD2DriftEncounter.CLAIM_TIME + 1.0)
	check(wreck.team_id == pid and not wreck.frozen, "holding a ship beside a derelict recovers it")

	# outpost gives a perk at the next jump
	w = _enter("outpost", 5)
	sc = w.scenario
	pid = Game.player_team_id
	check(w.mothership(sc.foe) != null, "an outpost has a base ship")
	w.mothership(sc.foe).take_damage(1e9, null)
	sc.charge = 1.0
	advance(w, 1.5)
	check(sc.objective_done, "destroying it completes the objective")
	sc.jump()
	advance(w, SD2DriftEncounter.LEAVE_TIME + 0.5)
	check(d.pending_perks.size() == 3, "three improvements are offered")
	check(not d.travel(int(d.choices()[0]["id"])), "no travel until one is taken")
	d.pending_perks = ["hulls", "chest", "wing"]
	var before := (d.run["fleet"] as Array).size()
	d.take_perk("hulls")
	check(d.perk_count("hulls") == 1 and d.pending_perks.is_empty(), "a perk is taken")
	d.pending_perks = ["wing"]
	d.take_perk("wing")
	check((d.run["fleet"] as Array).size() == before + 5, "the escort wing joins the fleet")
	w = _enter("battle")
	pid = Game.player_team_id
	var i: SD2Unit = w.first_of(pid, "interceptor")
	var plain := w.spawn_unit("interceptor", pid, Vector3(0, 500, 0))
	check(absf(i.max_hp / plain.max_hp - 1.12) < 0.01, "reinforced hulls apply to carried ships (x%.2f)" % (i.max_hp / plain.max_hp))

	# haven repairs and offers a perk without a battle
	var h: Dictionary = d.choices()[0]
	h["kind"] = "haven"
	d.run["fleet"][0]["hp"] = 0.2
	Game.stop()
	check(d.travel(int(h["id"])), "travel to a haven")
	check(Game.world == null and float(d.run["fleet"][0]["hp"]) == 1.0, "a haven repairs the fleet on the chart")
	check(d.pending_perks.size() == 3, "and offers an improvement")
	d.take_perk(d.pending_perks[0])

	# the Gate: winning rolls the chart over
	w = _enter("boss", SD2Drift.DEPTHS + 1)
	sc = w.scenario
	pid = Game.player_team_id
	check(w.mothership(sc.foe) != null, "the Gate has a base ship")
	w.mothership(sc.foe).take_damage(1e9, null)
	advance(w, 1.5)
	check(w.ended and bool(Game.last_result.get("won", false)), "destroying it wins")
	check(int(d.run["loop"]) == 1 and int(d.run["at"]) == 0, "and the chart rolls over to loop 2")
	check(d.threat_budget({"depth": 3}) > 520.0 + 330.0 * pow(3.0, 1.25), "the next loop is harder")
	d.pending_perks = []

	# losing the mothership ends the run
	w = _enter("battle")
	pid = Game.player_team_id
	w.mothership(pid).take_damage(1e12, null)
	advance(w, 1.5)
	check(w.ended and not bool(Game.last_result.get("won", true)), "losing the mothership loses")
	check(not d.has_run(), "and the run is over")
	d.abandon()
