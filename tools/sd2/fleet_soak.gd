## Headless skirmish watcher for the fleet thread: computer commanders on
## every side (the player's too, unless --idle-player), one line a minute.
##   godot --headless --path . -- --sd2-tool=fleet_soak --minutes=20 --map=crossing --difficulty=1 --enemies=1
##   [--race=ephyri] [--enemy-race=solborn] [--seed=7] [--idle-player] [--player-difficulty=2] [--player-income=1.0] [--quiet (only the last line)]
extends Node


func _ready() -> void:
	var minutes := 15.0
	var opts := {"view": false, "seed": 4242, "map": "crossing", "difficulty": 1, "enemies": 1}
	var idle := false
	var quiet := false
	var player_diff := -1
	var player_income := -1.0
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
		elif a.begins_with("--enemy-race="):
			opts["enemy_race"] = a.trim_prefix("--enemy-race=")
		elif a.begins_with("--player-difficulty="):
			player_diff = int(a.trim_prefix("--player-difficulty="))
		elif a.begins_with("--player-income="):
			player_income = float(a.trim_prefix("--player-income="))
		elif a == "--quiet":
			quiet = true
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
		if player_diff >= 0:
			mine.set_difficulty(player_diff)
		mine.income = player_income
	var dt := 1.0 / 30.0
	var worst := 0.0
	var next := 60.0
	while w.time < minutes * 60.0 and not w.ended:
		var t0 := Time.get_ticks_usec()
		w.step(dt)
		if mine != null:
			mine.step(dt)
		var ms_step := float(Time.get_ticks_usec() - t0) / 1000.0
		if ms_step > 40.0 and not quiet:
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
			if not quiet:
				print(line + " worst %.0f ms" % worst)
			worst = 0.0
	var summary := ""
	for t: SD2Team in w.teams:
		summary += " [%s tech %d built %d kills %d lost %d mined %d]" % [t.race.substr(0, 3), t.research.size(), int(t.stats.get("built", 0)),
			int(t.stats.get("kills", 0)), int(t.stats.get("lost", 0)), int(fleet.state(t)["mined_ru"])]
	print("%s seed %s: winner %s at %.1f min%s" % [opts["map"], opts["seed"], str(Game.last_result.get("winner", "none")), w.time / 60.0, summary])
	Game.stop()
	get_tree().quit(0)
