## Veterancy, carrying a fleet between missions, captured ships, hidden
## ships, every skirmish map, and a save that survives all of it.
extends SD2Test


func run() -> void:
	var w := start("sandbox", {"targets": true})
	var pid := Game.player_team_id
	var f: SD2Unit = w.first_of(pid, "frigate")
	var hp0 := f.max_hp
	var dm0 := f.damage_mult
	f.gain_xp(float(f.def["cost"]) * 3.5)
	check(f.rank == 2, "xp of 3.5x own cost gives rank 2 (got %d)" % f.rank)
	check(f.max_hp > hp0 and f.damage_mult > dm0, "rank raises hull and damage")

	# a kill gives xp
	var foe: SD2Unit = w.enemies_of(pid)[0]
	var i: SD2Unit = w.first_of(pid, "interceptor")
	foe.take_damage(1e9, i)
	check(i.kills == 1 and i.xp > 0.0, "a kill is credited with xp")

	# snapshot and respawn
	f.hp = f.max_hp * 0.5
	var snap := w.fleet_snapshot(pid)
	var n := w.units_of(pid).size()
	check(snap.size() == n, "snapshot holds every ship (%d)" % snap.size())
	var text := JSON.stringify(snap)
	check(text.length() > 10 and JSON.parse_string(text) is Array, "snapshot is plain JSON")
	var w2 := start("sandbox")
	for u in w2.units.duplicate():
		u.die()
	var back := w2.spawn_fleet(JSON.parse_string(text), Game.player_team_id, Vector3(100, 0, 100))
	check(back.size() == n, "the whole fleet comes back (%d)" % back.size())
	var f2: SD2Unit = null
	for u in back:
		if u.def_id == "frigate" and u.rank == 2:
			f2 = u
	check(f2 != null, "the veteran frigate kept its rank")
	if f2 != null:
		check(absf(f2.hp / f2.max_hp - 0.5) < 0.02, "and its damage")
		check(absf(f2.max_hp - hp0 * (1.0 + 2 * SD2Unit.RANK_HP)) < 1.0, "rank bonus applied once, not twice")
	advance(w2, 5.0)
	var overlap := 0
	for a in back:
		for b in back:
			if a != b and SD2Unit.ok(a) and SD2Unit.ok(b) and a.pos.distance_to(b.pos) < (a.radius + b.radius) * 0.6:
				overlap += 1
	check(overlap == 0, "respawned ships are not stacked on each other (%d overlaps)" % overlap)

	# capture and hide
	var w3 := start("sandbox", {"targets": true})
	pid = Game.player_team_id
	var prize: SD2Unit = w3.enemies_of(pid)[0]
	var foes := w3.enemies_of(pid).size()
	w3.set_unit_team(prize, pid)
	check(prize.team_id == pid and w3.units_of(pid).has(prize), "a captured ship changes side")
	check(w3.enemies_of(pid).size() == foes - 1, "and is no longer an enemy")
	var hidden: SD2Unit = w3.enemies_of(pid)[0]
	hidden.untargetable = true
	var seeker: SD2Unit = w3.first_of(pid, "interceptor")
	seeker.pos = hidden.pos + Vector3(30, 0, 0)
	var others: Array = w3.enemies_of(pid).duplicate()
	for o in others:
		if o != hidden:
			o.die()
	check(w3.nearest_enemy(seeker, 5000.0) == null, "an untargetable ship is not found by scans")
	SD2Orders.attack([seeker], hidden)
	advance(w3, 1.0)
	check(seeker.orders.is_empty(), "and an attack order on it lapses")

	# every map starts, runs and saves
	for map_id in SD2Skirmish.MAP_ORDER:
		var m: Dictionary = SD2Skirmish.MAPS[map_id]
		var wm := start("skirmish", {"map": map_id, "enemies": int(m["max_enemies"]), "fleet": 2, "difficulty": 2})
		var ok_bases := true
		for t in wm.teams:
			if wm.mothership(t.id) == null:
				ok_bases = false
		advance(wm, 20.0)
		check(ok_bases and wm.teams.size() == int(m["max_enemies"]) + 1 and not wm.ended and wm.resources.size() > 20,
			"map %s: %d sides, %d units, %d rocks" % [map_id, wm.teams.size(), wm.units.size(), wm.resources.size()])
	check(Game.save_game("test_carry", true), "a three-way skirmish saves")
	var wl := Game.load_game("test_carry")
	check(wl != null and wl.teams.size() == 4, "and loads with all four sides")
	if wl != null:
		wl.auto_step = false
		advance(wl, 5.0)
		check(wl.data.get("map", "") == "shoals", "the map id survives the save")
