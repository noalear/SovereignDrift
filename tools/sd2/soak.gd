## Soak run: plays a scenario headless with a computer commander on every
## side (yours too) and prints a timeline, to catch stalls, runaway
## economies and script errors when all the modules run together.
##   godot --headless --path . -- --sd2-tool=soak --scenario=skirmish --minutes=20 --map=crossing
extends Node


func _ready() -> void:
	var scenario := "skirmish"
	var minutes := 20.0
	var opts := {"view": false, "seed": 11, "enemies": 1}
	var auto_player := true
	var every := 60.0
	var player_diff := -1    # skill of the commander playing your side (0..2), -1 = the scenario's
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scenario="): scenario = a.trim_prefix("--scenario=")
		elif a.begins_with("--minutes="): minutes = float(a.trim_prefix("--minutes="))
		elif a.begins_with("--map="): opts["map"] = a.trim_prefix("--map=")
		elif a.begins_with("--enemies="): opts["enemies"] = int(a.trim_prefix("--enemies="))
		elif a.begins_with("--difficulty="): opts["difficulty"] = int(a.trim_prefix("--difficulty="))
		elif a.begins_with("--seed="): opts["seed"] = int(a.trim_prefix("--seed="))
		elif a == "--idle-player": auto_player = false
		elif a.begins_with("--player-difficulty="): player_diff = int(a.trim_prefix("--player-difficulty="))
		elif a.begins_with("--every="): every = float(a.trim_prefix("--every="))
	Game.test_mode = true
	var w: SD2World = Game.start(scenario, opts)
	w.auto_step = false
	var pid := Game.player_team_id
	var pai: Node = null
	if auto_player:
		var pt := w.team(pid)
		if Game.ai_factory.is_valid():
			pai = Game.ai_factory.call(pt, w)
		if pai == null:
			var b := SD2BasicAI.new()
			b.team = pt
			b.world = w
			pai = b
		add_child(pai)
		if player_diff >= 0 and pai.has_method("set_difficulty"):
			pai.set_difficulty(player_diff)
	var t0 := Time.get_ticks_msec()
	var next_print := 0.0
	var worst := 0
	while w.time < minutes * 60.0 and not w.ended:
		var s0 := Time.get_ticks_usec()
		if pai != null and pai.has_method("step"):
			pai.step(1.0 / 30.0)
		w.step(1.0 / 30.0)
		var took := Time.get_ticks_usec() - s0
		if took > 30000:
			print("   slow step %.1f ms at %.2f s, %d units, %d shots" % [took / 1000.0, w.time, w.units.size(), w.shots.list.size()])
		worst = maxi(worst, took)
		if w.time >= next_print:
			next_print += every
			var line := "%2d:%02d " % [int(w.time) / 60, int(w.time) % 60]
			for t in w.teams:
				var by := {}
				for u in w.units_of(t.id):
					by[u.klass] = int(by.get(u.klass, 0)) + 1
				line += " | %s ru %d units %d %s tech %d k%d l%d" % [t.name.left(10), int(t.ru), w.units_of(t.id).size(),
					str(by).replace("\"", ""), t.research.size(), int(t.stats.get("kills", 0)), int(t.stats.get("lost", 0))]
			var pms := w.mothership(pid)
			line += " | home %d%%" % (int(pms.hp / pms.max_hp * 100.0) if pms != null else 0)
			line += " | rocks %d shots %d worst %.1f ms" % [w.resources.size(), w.shots.list.size(), worst / 1000.0]
			worst = 0
			print(line)
	print("END at %d:%02d  ended=%s  result=%s  wall %.1f s" % [int(w.time) / 60, int(w.time) % 60, w.ended, Game.last_result, (Time.get_ticks_msec() - t0) / 1000.0])
	Game.stop()
	get_tree().quit(0)
