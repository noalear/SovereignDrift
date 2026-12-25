## Plays campaign missions to a win in the real game: the live world, the
## real fleet, research and capture rules, with a solver that does each
## thing the story is waiting for the way a player would have (ships built
## at the Sovereign, research granted, crews put alongside a prize).  It
## proves the winning path of a mission holds together in the real game,
## not that the mission is well balanced.  Part-way through, each mission
## is saved and loaded, and has to be won from the loaded game.
##
## Three missions by default, to keep the suite quick.  All twelve:
##   godot --headless --path . -- --sd2-test=story_playthrough --all
## One:  ... --sd2-test=story_playthrough --mission=m07
extends SD2Test

const LIMIT := 3200.0
const QUICK := ["m02_last_convoy", "m05_tidewrack", "m07_cutstrand"]


func run() -> void:
	SD2Comms.instant = true
	var picks: Array = QUICK
	for a in OS.get_cmdline_user_args():
		if a == "--all":
			picks = SD2Campaign.order()
		elif a.begins_with("--mission="):
			picks = []
			for id in SD2Campaign.order():
				if str(id).begins_with(a.trim_prefix("--mission=")):
					picks.append(id)
	for mid in picks:
		var t0 := Time.get_ticks_msec()
		var res := _play(mid)
		check(res.won, "%s is won in the real game (%.0f s of play, %d s to run) open %s, waiting on %s" % [
			mid, res.time, (Time.get_ticks_msec() - t0) / 1000, str(res.open), str(res.unfired)])
		check(res.errors.is_empty(), "%s leaves no primary objective hanging %s" % [mid, str(res.errors)])
		check(res.reload == "same", "%s picks up where it was after a save and load part-way (%s)" % [mid, res.reload if res.reload != "" else "never saved"])


func _play(mid: String) -> Dictionary:
	var w := start(mid, {"record": false, "flags": {"unspun": "shelter", "corrigan": "deal"}})
	var sc: SD2MissionScenario = w.scenario
	var story: SD2Story = sc.story
	var world: SD2StoryWorldGame = sc.adapter
	var beats: Array = sc.mission.beats()
	# the test is of the path, not of the player's defence
	world.invulnerable("sovereign", true)
	var guard := 0
	var reload := ""
	var part := maxi(2, int(_good_beats(beats) * 0.3))
	while not story.over and not w.ended and story.time < LIMIT and guard < 4000:
		guard += 1
		advance(w, 1.0)
		if story.pending_choice != "":
			for b in beats:
				for a in b.get("do", []):
					if a[0] == "choice" and a[1] == story.pending_choice:
						story.choose(str(a[3][0][0]))
		if not world.cinematic and story.time > 4.0:
			_solve(story, world, beats)
		# part-way through, save the game and load it, then carry on in the
		# loaded world: the story has to pick up exactly where it was
		if reload == "" and story.pending_choice == "" and not story.over and not world.cinematic and story.fired.size() >= part:
			var before: Dictionary = _snapshot(story, w)
			Game.save_game("test_story", true)
			w = Game.load_game("test_story")
			DirAccess.remove_absolute(Game.save_path("test_story"))
			w.auto_step = false
			sc = w.scenario
			story = sc.story
			world = sc.adapter
			world.invulnerable("sovereign", true)
			var after: Dictionary = _snapshot(story, w)
			reload = "same"
			if before != after:
				reload = ""
				for k in before:
					if str(before[k]) != str(after[k]):
						reload += "%s: %s -> %s; " % [k, str(before[k]), str(after[k])]
	var open: Array = []
	var errors: Array = []
	for oid in story.objectives:
		var o: Dictionary = story.objectives[oid]
		if o.state == "active":
			open.append(oid)
			if story.won and o.kind == "primary":
				errors.append(oid)
	var unfired: Array = []
	for b in beats:
		if not story.fired.has(b.get("id", "")) and not b.get("bad", false) and b.has("when"):
			unfired.append(b.get("id", ""))
	if story.won and str(Game.last_result.get("reason", "")) != "Mission complete":
		errors.append("wrong line on the end screen: %s" % str(Game.last_result.get("reason", "")))
	print("  path %s: %s" % [mid, " ".join(story.fired.keys())])
	var res := {"won": story.won, "time": story.time, "open": open, "unfired": [] if story.won else unfired, "errors": errors, "reload": reload}
	Game.stop()
	return res


## For each good beat still waiting, satisfy the parts of its condition
## that are the player's, once the story's own parts already hold.
func _solve(story: SD2Story, world: SD2StoryWorld, beats: Array) -> void:
	for b in beats:
		if b.get("bad", false) or not b.has("when") or story.fired.has(b.get("id", "")):
			continue
		if _story_side_holds(story, b["when"]):
			_satisfy(story, world, b["when"])


func _story_side_holds(story: SD2Story, w: Dictionary) -> bool:
	for k in w:
		if k in ["t", "after", "beat", "not_beat", "obj_done", "obj_failed", "obj_active", "flag", "not_flag", "timer_done", "said"]:
			if not story._test_one(k, w[k]):
				return false
	return true


func _satisfy(story: SD2Story, world: SD2StoryWorld, w: Dictionary) -> void:
	for k in w:
		var v = w[k]
		match k:
			"dead":
				if world.was_spawned(v) and world.alive(v) > 0:
					world.sim_kill(v)
			"alive_max":
				if world.was_spawned(v[0]) and world.alive(v[0]) > int(v[1]):
					world.sim_kill(v[0], world.alive(v[0]) - int(v[1]))
			"built":
				if world.built_count(v[0]) < int(v[1]):
					world.sim_build(v[0], int(v[1]) - world.built_count(v[0]))
			"researched":
				if not world.researched(v):
					world.sim_research(v)
			"collected":
				if world.collected_total() < float(v):
					world.sim_collect(float(v) - world.collected_total())
			"banked":
				if world.banked() < float(v):
					world.sim_collect(float(v) - world.banked())
			"near", "docked":
				if world.alive(v[0]) > 0 and world.near(v[0], v[1], float(v[2])) == 0:
					world.sim_move(v[0], v[1])
			"captured":
				if world.alive(v) > 0:
					world.sim_capture(v)
			"hp_below":
				if world.alive(v[0]) > 0:
					world.sim_damage(v[0], float(v[1]) * 0.5)
			"var_min":
				_drive_counter(story, world, v[0])
			"any":
				_satisfy(story, world, v[0])
			"all":
				for sub in v:
					_satisfy(story, world, sub)


func _drive_counter(story: SD2Story, world: SD2StoryWorld, counter: String) -> void:
	var groups := {"cut": ["spin_n", "spin_e", "spin_s", "spin_w"], "tethers": ["tether_a", "tether_b", "tether_c"],
		"pickets": ["picket_a", "picket_b", "picket_c"], "spires": ["spire_a", "spire_b", "spire_c", "spire_d"]}
	if groups.has(counter):
		if int(story.time) % 20 == 0:
			for tag in groups[counter]:
				if world.alive(tag) > 0:
					world.sim_kill(tag)
					return
	elif counter == "arks_settled":
		for i in range(1, 7):
			if world.alive("ark%d" % i) > 0 and world.near("ark%d" % i, "sovereign", 4.0) == 0:
				world.sim_move("ark%d" % i, "sovereign")


func _good_beats(beats: Array) -> int:
	var n := 0
	for b in beats:
		if not b.get("bad", false):
			n += 1
	return n


## What a save has to bring back: the clock, the beats fired, the
## objectives, the clocks on screen, the flags and the ships.
func _snapshot(story: SD2Story, w: SD2World) -> Dictionary:
	var fired: Array = story.fired.keys()
	fired.sort()
	return {"time": snappedf(story.time, 0.01), "fired": fired, "objectives": story.objective_list(), "timers": story.timers.keys(), "flags": story.flags.duplicate(), "units": w.units.size()}
