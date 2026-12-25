## Plays a whole Endless Drift run headless with a computer commander as
## the player: clears each sector's objective if it can, jumps when the
## drive is ready, takes the first perk offered.  Prints one line a sector.
##   godot --headless --path . -- --sd2-tool=drift_soak [--seed=5] [--sectors=30] [--flee] [--basic]
extends Node


func _ready() -> void:
	var seed_v := 5
	var max_sectors := 30
	var flee := false
	var basic := false       # a weak player: the fallback commander, fighters only
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): seed_v = int(a.trim_prefix("--seed="))
		elif a.begins_with("--sectors="): max_sectors = int(a.trim_prefix("--sectors="))
		elif a == "--flee": flee = true
		elif a == "--basic": basic = true
	Game.test_mode = true
	var d: SD2Drift = Game.drift
	d.new_run({"seed": seed_v})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var played := 0
	while played < max_sectors and not bool(d.run.get("over", false)):
		while not d.pending_perks.is_empty():
			d.take_perk(d.pending_perks[0])
		var ch: Array = d.choices()
		if ch.is_empty():
			print("no way on from node %d" % int(d.run["at"]))
			break
		var n: Dictionary = ch[rng.randi() % ch.size()]
		var fleet_in: int = (d.run["fleet"] as Array).size()
		if not d.travel(int(n["id"])):
			print("travel refused to %s" % n)
			break
		if n["kind"] == "haven":
			print("depth %2d  haven    fleet %d repaired" % [int(n["depth"]), fleet_in])
			continue
		played += 1
		var w: SD2World = Game.world
		w.auto_step = false
		var pid := Game.player_team_id
		var pai: Node = null
		if basic:
			var b := SD2BasicAI.new()
			b.team = w.team(pid)
			b.world = w
			pai = b
			add_child(pai)
		elif Game.ai_factory.is_valid():
			pai = Game.ai_factory.call(w.team(pid), w)
			add_child(pai)
		var enc: Node = d.encounter()
		var worst := 0
		while not w.ended and w.time < (2400.0 if n["kind"] == "boss" else 1500.0):
			var s0 := Time.get_ticks_usec()
			if pai != null and pai.has_method("step"):
				pai.step(1.0 / 30.0)
			w.step(1.0 / 30.0)
			worst = maxi(worst, Time.get_ticks_usec() - s0)
			if enc.can_jump() and (enc.objective_done or enc.hunt_wave >= 2 or (flee and enc.hunt_wave >= 1) or w.time > 600.0):
				enc.jump()
		var t := w.team(pid)
		var ms := w.mothership(pid)
		print("depth %2d  %-8s %5.0f s  fleet %2d -> %2d  home %3d%%  ru %5d (bounty %d, budget %d)  kills %3d lost %3d  objective %s  hunt %d  loop %d  worst %.0f ms%s" % [
			int(n["depth"]), str(n["kind"]), w.time, fleet_in, w.units_of(pid).size(),
			int(ms.hp / ms.max_hp * 100.0) if ms != null else 0, int(t.ru), int(enc.bounty_paid), int(enc.budget),
			int(t.stats.get("kills", 0)), int(t.stats.get("lost", 0)),
			"done" if enc.objective_done else "left", enc.hunt_wave, int(d.run.get("loop", 0)), worst / 1000.0,
			"   RUN LOST" if bool(d.run.get("over", false)) else ""])
		if pai != null:
			pai.queue_free()
		Game.stop()
	print("END sectors %d  loop %d  over %s  perks %s" % [int(d.run.get("sectors", 0)), int(d.run.get("loop", 0)), d.run.get("over", false), d.run.get("perks", {})])
	get_tree().quit(0)
