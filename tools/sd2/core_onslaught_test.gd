## Onslaught: waves arrive, grow, pay bounties, and losing the mothership
## ends the run with a score.
extends SD2Test


func run() -> void:
	var w := start("onslaught", {"fleet": 2})
	var sc: SD2Onslaught = w.scenario
	var pid := Game.player_team_id
	check(w.enemies_of(pid).is_empty(), "no raiders at the start")
	var rows: Array = []
	var keep := func(list): rows.assign(list)
	Bus.objectives_changed.connect(keep)
	advance(w, 3.0)
	var clock := ""
	for r in rows:
		if r.get("id", "") == "next":
			clock = r["text"]
	check(clock.begins_with("Wave 1 arrives in 0:4"), "the objectives count down to the first wave (%s)" % clock)
	advance(w, SD2Onslaught.FIRST_WAVE - 2.0)
	var seen := false
	for r in rows:
		if r.get("id", "") == "left":
			seen = true
	Bus.objectives_changed.disconnect(keep)
	check(seen, "and say how many raiders are in the field once a wave is in")
	var first := w.units_of(sc.raiders).size()
	check(sc.wave == 1 and first > 0, "wave 1 arrived (%d ships)" % first)
	var raider: SD2Unit = w.units_of(sc.raiders)[0]
	check(raider.order_type() == "attack_move", "raiders head for the mothership")
	var ru := w.team(pid).ru
	raider.take_damage(1e9, w.first_of(pid, "interceptor"))
	check(w.team(pid).ru > ru, "a kill pays a bounty")
	# make the player's fleet unkillable so waves pile up and we can compare sizes
	for u in w.units_of(pid):
		u.max_hp = 1e12
		u.hp = 1e12
	for u in w.units_of(sc.raiders).duplicate():
		u.die()
	sc.wave = 7
	sc.next_in = 0.1
	advance(w, 1.0)
	var later := w.units_of(sc.raiders).size()
	check(sc.wave == 8 and later > first, "wave 8 is bigger than wave 1 (%d vs %d)" % [later, first])
	check(Game.save_game("test_onslaught", true), "saves")
	var w2 := Game.load_game("test_onslaught")
	w2.auto_step = false
	var sc2: SD2Onslaught = w2.scenario
	check(sc2.wave == 8 and sc2.raiders == sc.raiders, "the wave count survives a load")
	var ms := w2.mothership(Game.player_team_id)
	ms.max_hp = 10.0
	ms.hp = 10.0
	ms.take_damage(1e9, null)
	advance(w2, 2.0)
	check(w2.ended and not bool(Game.last_result.get("won", true)), "losing the mothership ends the run")
	check(int(Game.records.get("onslaught_best", 0)) >= 7, "the best score is recorded")
