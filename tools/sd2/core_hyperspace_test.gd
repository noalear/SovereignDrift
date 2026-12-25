## Hyperspace jumps: rules, cost, the trip itself, saving mid-jump.
extends SD2Test


func run() -> void:
	var w := start("sandbox", {"targets": true})
	var pid := Game.player_team_id
	var fr: SD2Unit = w.first_of(pid, "frigate")
	var fi: SD2Unit = w.first_of(pid, "interceptor")
	var dest := Vector3(1500, 200, -2000)
	check(SD2Hyperspace.can_jump(fi, dest) != "", "a fighter has no drive")
	check(SD2Hyperspace.can_jump(fr, fr.pos + Vector3(100, 0, 0)) != "", "too short a hop is refused")
	check(SD2Hyperspace.can_jump(fr, dest) == "", "a frigate may jump")
	Game.jump_filters.append(func(_u, _d): return "Gravity well")
	check(SD2Hyperspace.can_jump(fr, dest) == "Gravity well", "a jump filter can veto")
	Game.jump_filters.clear()

	var ru := w.team(pid).ru
	var outs := [0]
	var ins := [0]
	var o1 := func(_u, _f, _d): outs[0] += 1
	var i1 := func(_u, _p): ins[0] += 1
	Bus.hyperspace_out.connect(o1)
	Bus.hyperspace_in.connect(i1)
	var frigates: Array = []
	for u in w.units_of(pid):
		if u.def_id == "frigate":
			frigates.append(u)
	check(SD2Hyperspace.jump(frigates, dest) == frigates.size(), "both frigates take the order")
	var guard := 0
	while not fr.in_hyperspace and guard < 600:
		advance(w, 0.1)
		guard += 1
	check(fr.in_hyperspace, "after lining up and charging the ship is in hyperspace")
	check(w.team(pid).ru < ru, "the jump cost RU (%d)" % int(ru - w.team(pid).ru))
	check(outs[0] == frigates.size(), "hyperspace_out fired for each")
	var hp := fr.hp
	fr.take_damage(500.0, null)
	check(fr.hp == hp, "a ship in hyperspace cannot be hit")
	SD2Orders.stop([fr])
	check(fr.in_hyperspace and fr.order_type() == "hyperspace", "nor recalled")

	# save mid-jump, load, and it still arrives
	check(Game.save_game("test_jump", true), "saved mid-jump")
	var uid := fr.uid
	var w2 := Game.load_game("test_jump")
	w2.auto_step = false
	var fr2 := w2.unit(uid)
	check(fr2 != null and fr2.in_hyperspace and fr2.order_type() == "hyperspace", "the jump survives a save and load")
	advance(w2, 5.0)
	check(fr2 != null and not fr2.in_hyperspace, "the ship comes out")
	if fr2 != null:
		check(fr2.pos.distance_to(dest) < 200.0, "at the destination (off by %.0f)" % fr2.pos.distance_to(dest))
		check(fr2.orders.is_empty(), "with its order done")
		check(SD2Hyperspace.cooldown_left(fr2) > 20.0, "and the drive on cooldown")
		check(SD2Hyperspace.can_jump(fr2, Vector3.ZERO) != "", "so it cannot jump again at once")
	check(ins[0] >= 1, "hyperspace_in fired")
	Bus.hyperspace_out.disconnect(o1)
	Bus.hyperspace_in.disconnect(i1)

	# cancel while charging refunds
	var w3 := start("sandbox")
	pid = Game.player_team_id
	var f3: SD2Unit = w3.first_of(pid, "frigate")
	var ru3 := w3.team(pid).ru
	SD2Hyperspace.jump([f3], Vector3(0, 0, -3000))
	guard = 0
	while int(f3.current_order().get("phase", 0)) < 1 and guard < 600:
		advance(w3, 0.1)
		guard += 1
	advance(w3, 0.5)
	check(w3.team(pid).ru < ru3, "charging has been paid for")
	SD2Orders.stop([f3])
	check(absf(w3.team(pid).ru - ru3) < 0.5, "stopping during the charge refunds it")
