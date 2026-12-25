## Battle timer: pits two groups against each other headless and prints how
## long the fight took and what survived.  For balance work.
##   godot --headless --path . -- --sd2-tool=battle --a=interceptor:10 --b=corvette:3
extends Node


func _parse(spec: String) -> Array:
	var out: Array = []
	for part in spec.split(","):
		var kv := part.split(":")
		out.append([kv[0], int(kv[1]) if kv.size() > 1 else 1])
	return out


func _ready() -> void:
	var a := "interceptor:10"
	var b := "interceptor:10"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--a="): a = arg.trim_prefix("--a=")
		elif arg.begins_with("--b="): b = arg.trim_prefix("--b=")
	var w: SD2World = Game.start("sandbox", {"view": false, "seed": 3})
	w.auto_step = false
	for u in w.units.duplicate():
		u.die()
	var ga: Array = []
	var gb: Array = []
	for item in _parse(a):
		for i in item[1]:
			ga.append(w.spawn_unit(item[0], 0, Vector3(i * 14.0 - 60.0, 0, 500)))
	for item in _parse(b):
		for i in item[1]:
			gb.append(w.spawn_unit(item[0], 1, Vector3(i * 14.0 - 60.0, 0, -500), Vector3.BACK))
	SD2Orders.attack_move(ga, Vector3(0, 0, -500))
	SD2Orders.attack_move(gb, Vector3(0, 0, 500))
	var first_shot := -1.0
	var fired := [0, 0]
	var hit := [0, 0]
	Bus.shot_fired.connect(func(_w, from, _a, _t, _b): fired[from.team_id] += 1)
	Bus.shot_hit.connect(func(_w, _p, t): hit[1 - t.team_id] += 1)
	var t0 := Time.get_ticks_msec()
	while w.time < 600.0:
		w.step(1.0 / 30.0)
		if first_shot < 0.0 and (not w.shots.list.is_empty() or not w.shots.beams.is_empty()):
			first_shot = w.time
		if w.units_of(0).is_empty() or w.units_of(1).is_empty():
			break
	var hp_a := 0.0
	for u in w.units_of(0): hp_a += u.hp
	var hp_b := 0.0
	for u in w.units_of(1): hp_b += u.hp
	print("A %s -> %d left (%.0f hp)   B %s -> %d left (%.0f hp)   fight lasted %.1f s (sim %.1f s, wall %d ms)" % [
		a, w.units_of(0).size(), hp_a, b, w.units_of(1).size(), hp_b, w.time - maxf(first_shot, 0.0), w.time, Time.get_ticks_msec() - t0])
	print("  shots A %d (%d hit)   B %d (%d hit)" % [fired[0], hit[0], fired[1], hit[1]])
	Game.stop()
	get_tree().quit(0)
