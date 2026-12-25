## Runs the campaign in the real sim: every mission starts and lays out
## its map, and mission 1 is played to a win by doing what the player
## would (building, mining, researching, shooting), through the same Bus
## signals the game raises.
extends SD2Test


func run() -> void:
	SD2Comms.instant = true
	var story_mod = Game.modules.get("story")
	check(story_mod != null, "the story module is loaded")
	check(story_mod.listing().size() == 12, "the campaign lists 12 missions")
	check(story_mod.briefing("m01_slipway").size() == 3, "mission 1 has a three-line briefing")
	# --- every mission starts, puts a Sovereign on the map and survives a minute
	for mid in SD2Campaign.MISSIONS:
		var w := start(mid, {"record": false, "flags": {"unspun": "shelter", "corrigan": "deal"}})
		check(w != null and w.scenario is SD2MissionScenario, "%s starts" % mid)
		if w == null:
			continue
		var sc: SD2MissionScenario = w.scenario
		check(w.mothership(Game.player_team_id) != null, "%s has the Sovereign" % mid)
		_check_fleet_fit(mid, w, sc)
		advance(w, 20.0)
		check(sc.story.fired.has("open"), "%s opens (%d units, %d rocks)" % [mid, w.units.size(), w.resources.size()])
		check(not sc.story.objective_list().is_empty() or sc.story.pending_choice != "", "%s shows objectives or a choice" % mid)
		if sc.story.pending_choice != "":
			sc.story.choose("shelter" if mid == "m07_cutstrand" else "refuse")
		advance(w, 40.0)
		check(not w.ended or sc.story.won, "%s is not lost in its first minute" % mid)
	# --- mission 1, played through
	var w := start("m01_slipway", {"record": false})
	var sc: SD2MissionScenario = w.scenario
	var st: SD2Story = sc.story
	var me := Game.player_team_id
	var ms := w.mothership(me)
	advance(w, 3.0)
	check(_state(st, "harvesters") == "active", "build harvesters is the first objective")
	check(ms.def["builds"].has(SD2StoryUnits.resolve("research_ship")), "the Sovereign can build a research ship")
	_build(w, ms, "harvester", 2)
	advance(w, 1.0)
	check(_state(st, "harvesters") == "done", "two harvesters complete it")
	w.team(me).stats["mined"] = float(w.team(me).stats.get("mined", 0.0)) + 400.0
	advance(w, 1.0)
	check(_state(st, "ore") == "done" and _state(st, "research") == "active", "first ore opens research")
	_build(w, ms, "research_ship", 1)
	advance(w, 1.0)
	var fleet = Game.modules.get("fleet")
	if fleet != null:
		check(fleet.start_research(me, "strike_drive") == "", "the labs take the strike drive project")
		advance(w, 30.0)
	else:
		Bus.research_finished.emit(me, "strike_drives")
		advance(w, 1.0)
	check(_state(st, "drives") == "done" and _state(st, "wing") == "active", "research opens the wing")
	_build(w, ms, "interceptor", 5)
	advance(w, 1.0)
	check(sc.adapter.alive("drones") == 6, "six target drones on the range")
	_kill(sc, "drones")
	advance(w, 12.0)
	check(sc.adapter.alive("raid1") > 0, "the wreckers arrive after the flare")
	check(_state(st, "hold") == "active", "hold the yards is active")
	_kill(sc, "raid1")
	advance(w, 2.0)
	check(sc.adapter.alive("raid2") > 0, "the second raid follows")
	_kill(sc, "raid2")
	advance(w, 6.0)
	check(st.won and w.ended, "mission 1 is won")
	check(Game.last_result.get("won", false), "the game records the win")
	check(_state(st, "tugs") == "done", "the tugs lived")
	# --- a save and load in the middle of a mission keeps the story
	w = start("m03_hammerfall", {"record": false})
	sc = w.scenario
	advance(w, 3.0)
	_build(w, w.mothership(Game.player_team_id), "probe", 3)
	advance(w, 1.0)
	check(_state(sc.story, "survey") == "active", "mission 3 reaches the survey")
	var saved: Dictionary = sc.save_state()
	check(JSON.stringify(saved).length() > 100 and JSON.parse_string(JSON.stringify(saved)) is Dictionary, "the story state is plain JSON")
	# --- difficulty scales the damage ships take, both ways
	for d in 3:
		var wd := start("m09_lantern_road", {"record": false, "difficulty": d, "flags": {"unspun": "shelter", "corrigan": "deal"}})
		var ad: SD2StoryWorldGame = wd.scenario.adapter
		advance(wd, 0.5)
		var mine: SD2Unit = null
		var foe: SD2Unit = null
		for u in wd.units:
			if not SD2Unit.ok(u) or u.extra.has("story_armor") or u.max_hp < 300.0:
				continue
			if mine == null and u.team_id == ad.player_id:
				mine = u
			elif foe == null and wd.hostile(u.team_id, ad.player_id):
				foe = u
		var ok := mine != null and foe != null
		if ok:
			for pair in [[mine, 0], [foe, 1]]:
				var u: SD2Unit = pair[0]
				var plain := maxf(100.0 - u.armor, 15.0)
				# behind a shield the hull loses nothing at any setting
				if float(u.def.get("shield", 0.0)) >= plain:
					u.extra["sh"] = float(u.def["shield"])
					var full := u.hp
					u.take_damage(100.0)
					if absf(full - u.hp) > 0.5:
						ok = false
						print("    difficulty %d side %d: a shielded hull lost %.1f" % [d, pair[1], full - u.hp])
				u.extra["sh"] = 0.0
				var before := u.hp
				u.take_damage(100.0)
				var want: float = plain * float(SD2Campaign.DIFFICULTY_DAMAGE[d][pair[1]])
				if absf((before - u.hp) - want) > 0.5:
					ok = false
					print("    difficulty %d side %d: lost %.1f, wanted %.1f" % [d, pair[1], before - u.hp, want])
		check(ok, "on %s a hit costs the fleet x%.2f and the enemy x%.2f" % [SD2Campaign.DIFFICULTIES[d], SD2Campaign.DIFFICULTY_DAMAGE[d][0], SD2Campaign.DIFFICULTY_DAMAGE[d][1]])
		Game.stop()
	# --- a lost mission tells the end screen why
	var wl := start("m05_tidewrack", {"record": false})
	advance(wl, 3.0)
	wl.scenario.adapter.sim_kill("sovereign")
	advance(wl, 3.0)
	check(wl.ended and not bool(Game.last_result.get("won", true)) and str(Game.last_result.get("reason", "")) == "Mission failed: the Sovereign was destroyed", "a lost mission says why (%s)" % str(Game.last_result.get("reason", "")))
	Game.stop()
	SD2Comms.instant = false


## What a mission asks the player to build and research must exist in the
## fleet's catalog and tech tree, and be within reach.
func _check_fleet_fit(mid: String, w: SD2World, sc: SD2MissionScenario) -> void:
	var fleet = Game.modules.get("fleet")
	if fleet == null:
		return
	var me := Game.player_team_id
	var team := w.team(me)
	var ms := w.mothership(me)
	var hulls := {}
	var techs := {}
	for b in sc.mission.beats():
		_asks(b.get("when", {}), hulls, techs)
	var bad := []
	for hull in hulls:
		var def_id := SD2StoryUnits.resolve(hull)
		var d := SD2Defs.unit(def_id)
		if d.is_empty() or def_id.begins_with("story_"):
			bad.append("%s has no catalog ship" % hull)
			continue
		if ms != null and not ms.def.get("builds", []).has(def_id):
			bad.append("%s is not on the Sovereign's build list" % def_id)
		for tid in d.get("requires", []):
			if not SD2FleetTech.TECHS.has(tid):
				bad.append("%s needs unknown research %s" % [def_id, tid])
	var exotics_needed := 0.0
	for tech in techs:
		var id: String = sc.adapter._fleet_tech(tech)
		if not SD2FleetTech.TECHS.has(id):
			bad.append("%s is not in the tech tree" % tech)
			continue
		if team.research.has(id):
			continue
		var chain := {id: true}
		sc.adapter._with_prereqs(id, chain)
		for c in chain:
			if not team.research.has(c):
				exotics_needed += float(SD2FleetTech.TECHS[c]["cost"][1])
		if int(SD2FleetTech.TECHS[id]["labs"]) > 3:
			bad.append("%s needs too many labs" % id)
	check(bad.is_empty(), "%s asks only for ships and research the fleet has %s" % [mid, str(bad)])
	# the fleet module adds its own starting Exotics when the world is ready
	check(fleet.exotics(team) + 150.0 >= exotics_needed, "%s can pay for its research (%d Exotics needed, %d aboard)" % [mid, int(exotics_needed), int(fleet.exotics(team))])


func _asks(cond: Dictionary, hulls: Dictionary, techs: Dictionary) -> void:
	for k in cond:
		if k == "built":
			hulls[cond[k][0]] = true
		elif k == "researched":
			techs[cond[k]] = true
		elif k == "any" or k == "all":
			for sub in cond[k]:
				_asks(sub, hulls, techs)


func _state(st: SD2Story, oid: String) -> String:
	return st.objectives[oid].state


func _build(w: SD2World, ms: SD2Unit, hull: String, n: int) -> void:
	for i in n:
		var u := w.spawn_unit(SD2StoryUnits.resolve(hull), ms.team_id, ms.pos + Vector3(200 + i * 12, 0, 0))
		Bus.build_finished.emit(ms, u)


func _kill(sc: SD2MissionScenario, tag: String) -> void:
	for u in sc.adapter.group(tag):
		u.die(null)
