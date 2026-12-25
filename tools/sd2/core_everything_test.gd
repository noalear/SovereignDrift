## Every registered scenario, with every module loaded: starts, runs, saves,
## loads back to the same fleets, and runs on.  Catches one thread's change
## breaking another's save data.
extends SD2Test


func _snap(w: SD2World) -> Dictionary:
	var s := {"time": snappedf(w.time, 0.01), "units": {}, "ru": {}, "res": w.resources.size()}
	for t in w.teams:
		s["units"][t.id] = w.units_of(t.id).size()
		s["ru"][t.id] = int(t.ru)
	return s


func _one(id: String, options: Dictionary) -> void:
	var label := id + (" " + str(options.get("map", "")) if options.has("map") else "")
	var w := start(id, options)
	check(w != null and not w.units.is_empty(), "%s starts with ships" % label)
	if w == null:
		return
	advance(w, 40.0)
	var before := _snap(w)
	var slot := "test_everything"
	check(Game.save_game(slot, true), "%s saves" % label)
	Game.stop()
	var w2: SD2World = Game.load_game(slot)
	check(w2 != null, "%s loads" % label)
	if w2 == null:
		return
	w2.auto_step = false
	var after := _snap(w2)
	check(before == after, "%s comes back the same (%s vs %s)" % [label, before, after])
	advance(w2, 20.0)
	check(w2.time > float(before["time"]) + 19.0, "%s runs on after loading" % label)
	Game.stop()


func run() -> void:
	Game.test_mode = true
	for m in SD2Skirmish.MAP_ORDER:
		await _one("skirmish", {"map": m, "enemies": 2 if m == "triad" else 1})
	var ids: Array = Game.scenarios.keys()
	ids.sort()
	for id in ids:
		if id == "skirmish" or id == "drift":
			continue
		await _one(str(id), {})
	DirAccess.remove_absolute(Game.save_path("test_everything"))
