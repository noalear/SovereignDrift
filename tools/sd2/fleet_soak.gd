## Headless skirmish watcher for the fleet thread: computer commanders on
## every side (the player's too, unless --idle-player), one line a minute.
##   godot --headless --path . -- --sd2-tool=fleet_soak --minutes=20 --map=crossing --difficulty=1 --enemies=1
extends Node


func _ready() -> void:
	var minutes := 15.0
	var opts := {"view": false, "seed": 4242, "map": "crossing", "difficulty": 1, "enemies": 1}
	var idle := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = float(a.trim_prefix("--minutes="))
		elif a.begins_with("--map="):
			opts["map"] = a.trim_prefix("--map=")
		elif a.begins_with("--difficulty="):
			opts["difficulty"] = int(a.trim_prefix("--difficulty="))
		elif a.begins_with("--enemies="):
			opts["enemies"] = int(a.trim_prefix("--enemies="))
		elif a.begins_with("--seed="):
			opts["seed"] = int(a.trim_prefix("--seed="))
		elif a.begins_with("--race="):
			opts["race"] = a.trim_prefix("--race=")
		elif a == "--idle-player":
			idle = true
	var w: SD2World = Game.start("skirmish", opts)
	w.auto_step = false
	var fleet: SD2FleetModule = Game.modules["fleet"]
	var mine: SD2FleetAI = null
	if not idle:
		mine = SD2FleetAI.new()
		add_child(mine)
		mine.setup(w.team(Game.player_team_id), w, fleet)
	var dt := 1.0 / 30.0
	var worst := 0.0
	var next := 60.0
	while w.time < minutes * 60.0 and not w.ended:
		var t0 := Time.get_ticks_usec()
		w.step(dt)
		if mine != null:
			mine.step(dt)
		var ms_step := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms_step > 40.0:
			print("   slow step: %.0f ms at %.2f s" % [ms_step, w.time])
		worst = maxf(worst, ms_step)
		if w.time >= next:
			next += 60.0
			var line := "%2d min |" % int(w.time / 60.0)
			for t: SD2Team in w.teams:
				var by := {}
				for u: SD2Unit in w.units_of(t.id):
					var k := u.klass.substr(0, 3)
					by[k] = int(by.get(k, 0)) + 1
				var ai: Dictionary = t.data.get("fleet_ai", {})
				var ms := w.mothership(t.id)
				var inc := fleet.economy.income_per_minute(t)
				line += " [%s +%d/+%d ru %d x %d tech %d %s k%d l%d w%d %s ms %d%%]" % [t.race.substr(0, 3), int(inc["ru"]), int(inc["exotics"]), int(t.ru), int(fleet.exotics(t)),
					t.research.size(), str(by).replace("\"", "").replace(" ", ""), int(t.stats.get("kills", 0)), int(t.stats.get("lost", 0)),
					int(ai.get("wave", 0)), str(ai.get("phase", "-")).substr(0, 3), int(100.0 * ms.hp / ms.max_hp) if ms != null else 0]
			print(line + " worst %.0f ms" % worst)
			worst = 0.0
	print("ended=%s result=%s at %.1f min" % [w.ended, Game.last_result, w.time / 60.0])
	Game.stop()
	get_tree().quit(0)
