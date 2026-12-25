## Plays every campaign mission against the story simulation: no game
## world, just the mission data, the director and a solver that does what
## a winning player would.  Proves each mission's script is sound: every
## line is written, every tag is spawned, every objective is shown and
## resolved, each choice leads to a win, and no beat is left hanging.
extends SD2Test

const DT := 0.5
const LIMIT := 4000.0     # mission seconds before the solver gives up


func run() -> void:
	SD2Comms.instant = true
	var lines: Dictionary = SD2Lines.all()
	check(lines.size() > 500, "the script has %d lines" % lines.size())
	var speakers_ok := true
	for id in lines:
		if SD2Lines.speaker_info(lines[id]["speaker"]).is_empty():
			speakers_ok = false
			print("    line %s has unknown speaker %s" % [id, lines[id]["speaker"]])
	check(speakers_ok, "every line has a known speaker")
	# every way to lose a mission has its reason for the end screen
	var no_reason: Array = []
	for mid in SD2Campaign.MISSIONS:
		for b in SD2Campaign.load_mission(mid).beats():
			for a in b.get("do", []):
				if a[0] == "lose" and a.size() == 2 and not SD2Lines.LOSS_REASONS.has(a[1]):
					no_reason.append("%s %s" % [mid, a[1]])
	check(no_reason.is_empty(), "every lost mission says why %s" % str(no_reason))
	for aid in SD2Lines.ANIMATICS:
		check(not SD2Lines.ANIMATICS[aid]["shots"].is_empty(), "storyboard %s has shots" % aid)
	for mid in SD2Campaign.MISSIONS:
		var m := SD2Campaign.load_mission(mid)
		check(m != null, "%s loads" % mid)
		if m == null:
			continue
		var probs: Array = m.problems(lines)
		for p in probs:
			print("    ", p)
		check(probs.is_empty(), "%s data is sound" % mid)
		var anim: String = m.info().get("animatic", "")
		check(SD2Lines.ANIMATICS.has(anim), "%s has its storyboard %s" % [mid, anim])
		# play it once per branch of its choice (or once when it has none)
		var branches: Array = _choices(m)
		if branches.is_empty():
			branches = [{}]
		for br in branches:
			for flagset in _flag_sets(mid):
				var res: Dictionary = _play(m, br, flagset)
				check(res.won, "%s is won %s %s in %.0f s (%d lines said)" % [mid, str(br), str(flagset), res.time, res.said])
				if not res.won:
					print("    stuck with objectives: ", res.objectives, " unfired: ", res.unfired)
				check(res.open.is_empty(), "%s leaves no primary objective open %s" % [mid, str(res.open)])
	SD2Comms.instant = false


## The choice ids a mission offers, as one {id: option} per option.
func _choices(m: SD2Mission) -> Array:
	var out: Array = []
	for b in m.beats():
		for a in b.get("do", []):
			if a[0] == "choice":
				for opt in a[3]:
					out.append({a[1]: opt[0]})
	return out


## Earlier choices a late mission reads, so both sets of friends are tried.
func _flag_sets(mid: String) -> Array:
	if mid in ["m09_lantern_road", "m10_brood_war", "m12_cut_the_thread"]:
		return [{"unspun": "shelter", "corrigan": "deal", "loomship": "taken"}, {"unspun": "leave", "corrigan": "refuse"}]
	return [{}]


func _play(m: SD2Mission, choice: Dictionary, flags: Dictionary) -> Dictionary:
	var story := SD2Story.new()
	add_child(story)
	story.set_process(false)
	story.comms = SD2Comms.shared(self)
	var world := SD2StoryWorld.new()
	var f := flags.duplicate()
	f["_"] = 1
	story.begin(m, world, f)
	story.choice_offered.connect(func(id, _prompt, options):
		story.choose(choice.get(id, options[0][0])))
	var beats: Array = m.beats()
	var guard := 0
	while not story.over and story.time < LIMIT and guard < 20000:
		guard += 1
		story.advance(DT)
		if story.pending_choice != "":
			story.choose(choice.get(story.pending_choice, "x"))
		_solve(story, world, beats)
	var open: Array = []
	for oid in story.objectives:
		var o: Dictionary = story.objectives[oid]
		if o.state == "active" and o.kind == "primary":
			open.append(oid)
	var unfired: Array = []
	for b in beats:
		if not story.fired.has(b.get("id", "")) and not b.get("bad", false) and b.has("when"):
			unfired.append(b.get("id", ""))
	var res := {"won": story.won, "time": story.time, "said": story.comms.history.size(), "open": open if story.won else [],
		"objectives": story.objective_list(), "unfired": unfired}
	story.comms.history.clear()
	story.queue_free()
	return res


## Do what the player would: for each good beat still waiting, satisfy the
## parts of its condition that are the player's to satisfy, once the parts
## that are the story's (earlier beats, timers, flags) already hold.
func _solve(story: SD2Story, world: SD2StoryWorld, beats: Array) -> void:
	for b in beats:
		if b.get("bad", false) or not b.has("when") or story.fired.has(b.get("id", "")):
			continue
		if _story_side_holds(story, b["when"]):
			_satisfy(story, world, b["when"])


func _story_side_holds(story: SD2Story, w: Dictionary) -> bool:
	for k in w:
		if k in ["t", "after", "beat", "not_beat", "obj_done", "obj_failed", "obj_active", "flag", "not_flag", "timer_done", "said", "var_min"]:
			if k == "var_min":
				continue          # counters follow from what the solver does
			if not story._test_one(k, w[k]):
				return false
	return true


func _satisfy(story: SD2Story, world: SD2StoryWorld, w: Dictionary) -> void:
	for k in w:
		var v = w[k]
		match k:
			"dead":
				if world.was_spawned(v):
					world.sim_kill(v)
			"alive_max":
				if world.was_spawned(v[0]):
					world.sim_kill(v[0], world.alive(v[0]) - int(v[1]))
			"built":
				if world.built_count(v[0]) < int(v[1]):
					world.sim_build(v[0], int(v[1]) - world.built_count(v[0]))
			"researched":
				world.sim_research(v)
			"collected":
				if world.collected_total() < float(v):
					world.sim_collect(float(v) - world.collected_total())
			"banked":
				if world.banked() < float(v):
					world.sim_collect(float(v) - world.banked())
			"near", "docked":
				if world.alive(v[0]) > 0:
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


## Mission counters the solver knows how to push: structures to destroy.
func _drive_counter(story: SD2Story, world: SD2StoryWorld, counter: String) -> void:
	var groups := {"cut": ["spin_n", "spin_e", "spin_s", "spin_w"], "tethers": ["tether_a", "tether_b", "tether_c"],
		"pickets": ["picket_a", "picket_b", "picket_c"], "spires": ["spire_a", "spire_b", "spire_c", "spire_d"]}
	if groups.has(counter):
		# one structure at a time, a few seconds apart, as a fleet would
		if int(story.time) % 20 == 0:
			for tag in groups[counter]:
				if world.alive(tag) > 0:
					world.sim_kill(tag)
					return
	elif counter == "surveys":
		pass                  # probes are moved by the `near` conditions
	elif counter == "arks_settled":
		for i in range(1, 7):
			if world.alive("ark%d" % i) > 0:
				world.sim_move("ark%d" % i, "sovereign")
