## One sector of The Endless Drift.  The kind of sector (SD2Drift.KINDS)
## decides what is waiting; the rules around it are always the same:
##
##  - your carried-over fleet arrives with the mothership;
##  - the drift drive charges (CHARGE_TIME); once charged you may jump out
##    (Enter, or Game.drift.jump());
##  - the sector's objective is optional but pays (RU, sometimes a perk);
##  - stay too long and the Hunt arrives, in waves that keep growing;
##  - lose the mothership and the run is over.
class_name SD2DriftEncounter
extends SD2Scenario

const CHARGE_TIME := 75.0
const HUNT_GAP := 45.0
const LEAVE_TIME := 2.2
const CLAIM_TIME := 8.0
const RACE_COLORS := {"pirate": Color(1.0, 0.75, 0.2), "ephyri": Color(0.2, 0.95, 0.6),
	"skethra": Color(1.0, 0.25, 0.2), "solborn": Color(0.25, 0.6, 1.0)}

var kind := "battle"
var node_id := 0
var depth := 1
var budget := 500.0
var charge := 0.0
var hunt_in := 240.0
var hunt_wave := 0
var foe := -1
var neutral := -1
var objective_done := false
var objective_text := ""
var reward_ru := 0.0
var bounty_paid := 0.0
var reward_perks := 0
var leaving := -1.0
var ambush_in := -1.0
var raid_in := -1.0
var _said_ready := false
var _ais: Array = []
var _speed_mod: Callable


func _ready() -> void:
	Bus.unit_destroyed.connect(_on_destroyed)
	Bus.build_finished.connect(_on_built)
	Bus.unit_spawned.connect(_on_spawned)
	_speed_mod = func(team, _builder):
		return 1.0 + 0.25 * Game.drift.perk_count("yards") if team.id == Game.player_team_id else 1.0
	Game.build_speed_mods.append(_speed_mod)


func _exit_tree() -> void:
	Game.build_speed_mods.erase(_speed_mod)


func _drift() -> SD2Drift:
	return Game.drift


func _enemy_race() -> String:
	var d := depth + int(_drift().run.get("loop", 0)) * 2
	if kind == "boss" or d >= 8:
		return "skethra"
	if d >= 4:
		return "ephyri"
	return "pirate"


func setup(w: SD2World) -> void:
	var drift := _drift()
	node_id = int(options.get("node", int(drift.run.get("at", 0))))
	var n := drift.node(node_id)
	kind = str(n.get("kind", "battle"))
	depth = int(n.get("depth", 1))
	budget = drift.threat_budget(n)
	w.bounds = 4600.0
	w.data["map"] = "drift_" + kind
	var race: String = drift.run.get("race", "solborn")
	var p := w.add_team("Sovereign Fleet", race, RACE_COLORS.get(race, Color.CORNFLOWER_BLUE),
		{"is_player": true, "ru": float(drift.run.get("ru", 1000.0)), "income": 3.0})
	Game.player_team_id = p.id
	for k in drift.run.get("research", []):
		p.research[str(k)] = true
	p.data = (drift.run.get("team_data", {}) as Dictionary).duplicate(true)
	var er := _enemy_race()
	w.data["sky"] = {"pirate": "ember", "ephyri": "verdant", "skethra": "violet"}.get(er, "azure") if kind != "field" else "azure"
	var names := {"pirate": "Raiders", "ephyri": "%s Wardens" % Names.ARCEAN, "skethra": "%s Hunt" % Names.DRENGIN}
	var e := w.add_team(names.get(er, "Hostiles"), er, RACE_COLORS.get(er, Color.RED), {"is_ai": true})
	foe = e.id
	var home := Vector3(0, 0, 1500)
	var fleet := w.spawn_fleet(drift.run.get("fleet", []), p.id, home, Vector3.FORWARD)
	for u in fleet:
		drift.apply_perks(u)
		if u.klass == "mothership":
			u.rally = home + Vector3(0, 0, -340)
		if u.radius >= 16.0:
			Bus.hyperspace_in.emit(u, u.pos)
	scatter_resources(home + Vector3(600, 20, 150), 7, 220.0, 1000.0)
	hunt_in = maxf(150.0, 250.0 - depth * 6.0)
	var cap := 160.0 + depth * 140.0
	var there := Vector3(0, 40, -1500)
	match kind:
		"field":
			hunt_in += 60.0
			scatter_resources(Vector3(-900, 40, 300), 12, 360.0, 1600.0)
			scatter_resources(Vector3(900, -40, -200), 12, 360.0, 1600.0)
			scatter_resources(Vector3(0, 80, -1100), 14, 420.0, 1800.0)
			SD2Spawn.group(w, SD2Spawn.pick(budget * 0.35, cap, w.rng), foe, there, Vector3.BACK)
			objective_text = "Clear the guards"
			reward_ru = budget * 0.25
		"ambush":
			ambush_in = 25.0
			objective_text = "Survive the ambush"
			reward_ru = budget * 0.7
			scatter_resources(Vector3(-700, 0, 900), 6, 200.0, 1500.0)
		"outpost":
			var ms := w.spawn_unit("mothership", foe, Vector3(0, 0, -2300), Vector3.BACK)
			ms.rally = Vector3(0, 0, -1900)
			SD2Spawn.group(w, SD2Spawn.pick(budget * 0.8, cap, w.rng), foe, Vector3(0, 20, -1900), Vector3.BACK, 320.0)
			e.ru = budget * 0.5
			e.income = 4.0 + depth
			scatter_resources(Vector3(-500, 30, -2000), 9, 240.0, 1800.0)
			scatter_resources(Vector3(0, 60, -400), 10, 380.0, 2000.0)
			objective_text = "Destroy the outpost's base ship"
			reward_ru = budget * 0.9
			reward_perks = 1
			hunt_in += 120.0
			_make_ais(w)
		"derelict":
			var nt := w.add_team("Derelicts", "pirate", Color(0.6, 0.6, 0.65), {"ally_group": p.ally_group})
			neutral = nt.id
			var ids := SD2Spawn.pick(budget * 0.6, cap * 1.3, w.rng, 4)
			if ids.is_empty():
				ids = ["corvette"]
			var i := 0
			for id in ids:
				var at := Vector3(-500.0 + 500.0 * i, 30.0 * (i % 2), -900.0 - 120.0 * i)
				var d := w.spawn_unit(id, neutral, at, Vector3(w.rng.randf_range(-1, 1), w.rng.randf_range(-0.3, 0.3), w.rng.randf_range(-1, 1)))
				if d != null:
					d.frozen = true
					d.stance = SD2Unit.Stance.PASSIVE
					d.hp = d.max_hp * 0.35
					d.extra["derelict"] = true
				i += 1
			raid_in = 70.0
			objective_text = "Recover the derelict ships (hold a ship beside each)"
			reward_ru = budget * 0.15
			scatter_resources(Vector3(300, 0, -700), 8, 260.0, 1500.0)
		"boss":
			var bm := w.spawn_unit("mothership", foe, Vector3(0, 0, -2400), Vector3.BACK)
			bm.rally = Vector3(0, 0, -2000)
			bm.max_hp *= 1.5
			bm.hp = bm.max_hp
			SD2Spawn.group(w, SD2Spawn.pick(budget * 1.6, cap * 1.5, w.rng, 80), foe, Vector3(0, 30, -1900), Vector3.BACK, 420.0)
			e.ru = budget
			e.income = 10.0 + depth
			scatter_resources(Vector3(0, 60, -400), 12, 420.0, 2200.0)
			objective_text = "Destroy the armada's base ship"
			hunt_in = 99999.0
			_make_ais(w)
		_:
			SD2Spawn.group(w, SD2Spawn.pick(budget, cap, w.rng), foe, there, Vector3.BACK, 300.0)
			scatter_resources(there + Vector3(-400, 20, -200), 10, 300.0, 2000.0)
			objective_text = "Destroy the patrol"
			reward_ru = budget * 0.55
	Bus.notify.emit("%s: %s" % [SD2Drift.KINDS[kind]["name"], SD2Drift.KINDS[kind]["desc"]], "info", null)
	var loop := mini(int(drift.run.get("loop", 0)), 6)
	if loop > 0:
		Bus.notify.emit("Loop %d: hostile ships have %d%% more hull and %d%% more firepower" % [loop + 1, 15 * loop, 10 * loop], "warn", null)
	_announce()


func resume(w: SD2World) -> void:
	if kind == "outpost" or kind == "boss":
		_make_ais(w)
	_announce()


func _make_ais(w: SD2World) -> void:
	var t := w.team(foe)
	var ai: Node = null
	if Game.ai_factory.is_valid():
		ai = Game.ai_factory.call(t, w)
	if ai == null:
		var b := SD2BasicAI.new()
		b.team = t
		b.world = w
		b.difficulty = 1 if kind == "outpost" else 2
		ai = b
	ai.name = "AI_%d" % t.id
	add_child(ai)
	_ais.append(ai)


func _on_destroyed(u, killer) -> void:
	if world == null or foe < 0 or u.team_id != foe or not SD2Unit.ok(killer):
		return
	if killer.team_id == Game.player_team_id:
		var share := 0.12 + 0.06 * _drift().perk_count("salvage")
		var pay := ceilf(float(u.def["cost"]) * share)
		bounty_paid += pay
		killer.team().add_ru(pay)


## Each loop of the chart hardens everything that hunts you.
func _on_spawned(u) -> void:
	if world == null or foe < 0 or not SD2Unit.ok(u) or u.team_id != foe or u.world != world:
		return
	var loop := mini(int(_drift().run.get("loop", 0)), 6)
	if loop <= 0:
		return
	u.set_mult("hp", 1.0 + 0.15 * loop)
	var k := 1.0 + 0.10 * loop
	u.set_mult("damage", u.damage_mult / float(u.extra.get("loop_dmg", 1.0)) * k)
	u.extra["loop_dmg"] = k


func _on_built(builder, u) -> void:
	if world != null and SD2Unit.ok(u) and u.team_id == Game.player_team_id and builder.world == world:
		_drift().apply_perks(u, true)


func jump_charge() -> float:
	return clampf(charge, 0.0, 1.0)


func can_jump() -> bool:
	return kind != "boss" and charge >= 1.0 and leaving < 0.0 and not world.ended and world.mothership(Game.player_team_id) != null


func jump() -> void:
	if not can_jump():
		if kind == "boss":
			Bus.notify.emit("The Gate jams the drift drive. The only way out is through.", "warn", null)
		elif charge < 1.0:
			Bus.notify.emit("The drift drive is still charging (%d%%)" % int(charge * 100.0), "warn", null)
		return
	leaving = LEAVE_TIME
	Bus.notify.emit("All ships: jump", "good", null)
	var ms := world.mothership(Game.player_team_id)
	for u in world.units_of(Game.player_team_id):
		u.clear_orders()
		Bus.hyperspace_charge.emit(u, u.pos + (ms.heading if ms != null else Vector3.FORWARD) * 4000.0)


func tick(dt: float) -> void:
	for ai in _ais:
		if ai.has_method("step"):
			ai.step(dt)
	if leaving >= 0.0:
		leaving -= dt
		if leaving <= 0.0:
			_leave()
		return
	var rate := 1.0 + 0.3 * _drift().perk_count("charge")
	if kind == "boss":
		charge = 0.0
	elif charge < 1.0:
		charge = minf(1.0, charge + dt * rate / CHARGE_TIME)
	elif not _said_ready:
		_said_ready = true
		Bus.notify.emit("Drift drive charged. Press Enter to jump out.", "good", null)
	if ambush_in >= 0.0:
		ambush_in -= dt
		if ambush_in < 0.0:
			_spring_ambush()
	if raid_in >= 0.0:
		raid_in -= dt
		if raid_in < 0.0:
			_arrive(budget * 0.5, "Raiders have come for the derelicts")
	hunt_in -= dt
	if hunt_in <= 0.0:
		hunt_wave += 1
		hunt_in = HUNT_GAP
		_arrive(budget * 0.35 * (1.0 + 0.5 * hunt_wave), "The Hunt has found you" if hunt_wave == 1 else "More hunters are jumping in")
	if kind == "derelict":
		_claim_tick(dt)


func _centre() -> Vector3:
	var ms := world.mothership(Game.player_team_id)
	return ms.pos if ms != null else Vector3.ZERO


func _arrive(worth: float, text: String) -> void:
	var a := world.rng.randf() * TAU
	var from := _centre() + Vector3(cos(a), world.rng.randf_range(-0.15, 0.15), sin(a)) * 2300.0
	if from.length() > world.bounds:
		from = from.normalized() * world.bounds
	var g := SD2Spawn.group(world, SD2Spawn.pick(worth, 160.0 + depth * 140.0, world.rng), foe, from, (_centre() - from).normalized())
	for u in g:
		if u.radius >= 5.0:
			Bus.hyperspace_in.emit(u, u.pos)
	SD2Orders.attack_move(g, _centre())
	Bus.notify.emit(text, "bad", from)


func _spring_ambush() -> void:
	var c := _centre()
	var a0 := world.rng.randf() * TAU
	for i in 3:
		var a := a0 + TAU * i / 3.0
		var from := c + Vector3(cos(a), world.rng.randf_range(-0.3, 0.3), sin(a)) * 850.0
		var g := SD2Spawn.group(world, SD2Spawn.pick(budget * 0.42, 160.0 + depth * 140.0, world.rng), foe, from, (c - from).normalized(), 140.0)
		for u in g:
			Bus.hyperspace_in.emit(u, u.pos)
		SD2Orders.attack_move(g, c)
	Bus.notify.emit("Ambush! Contacts on all sides", "bad", c)


func _claim_tick(dt: float) -> void:
	var pid := Game.player_team_id
	for d in world.units_of(neutral).duplicate():
		var near := false
		for u in world.units_of(pid):
			if u.pos.distance_squared_to(d.pos) < pow(d.radius + u.radius + 130.0, 2):
				near = true
				break
		var c := float(d.extra.get("claim", 0.0))
		c = c + dt if near else maxf(0.0, c - dt * 0.5)
		d.extra["claim"] = c
		if c >= CLAIM_TIME:
			d.extra.erase("claim")
			d.extra.erase("derelict")
			d.frozen = false
			d.stance = SD2Unit.Stance.AGGRESSIVE
			world.set_unit_team(d, pid)
			_drift().apply_perks(d)
			Bus.notify.emit("%s recovered" % d.display_name(), "good", d.pos)


func check_end() -> void:
	var pid := Game.player_team_id
	if leaving < 0.0 and world.mothership(pid) == null:
		var n := int(_drift().run.get("sectors", 0))
		_drift().run_lost()
		Game.end_match(foe, "The mothership is lost. The drift ends after %d sector%s." % [n, "" if n == 1 else "s"])
		return
	if not objective_done:
		var done := false
		match kind:
			"outpost", "boss":
				done = world.mothership(foe) == null
			"derelict":
				done = world.units_of(neutral).is_empty()
			"ambush":
				done = ambush_in < 0.0 and world.units_of(foe).is_empty()
			_:
				done = world.units_of(foe).is_empty() and hunt_wave == 0
		if done:
			objective_done = true
			if kind == "boss":
				_drift().gate_cleared(world)
				Game.end_match(pid, "The Gate has fallen. The way on is open, and the drift goes on.")
				return
			if reward_ru > 0.0:
				world.team(pid).add_ru(ceilf(reward_ru))
			Bus.notify.emit("Objective complete: +%d RU%s" % [int(reward_ru), "  and a fleet improvement at the next jump" if reward_perks > 0 else ""], "good", null)
	_announce()


func _announce() -> void:
	var hunt := "The Hunt arrives in %d:%02d" % [int(maxf(hunt_in, 0.0)) / 60, int(maxf(hunt_in, 0.0)) % 60]
	if hunt_wave > 0:
		hunt = "The Hunt is here: wave %d, next in %d s" % [hunt_wave, int(maxf(hunt_in, 0.0))]
	var drive := {"id": "drive", "text": "Drift drive %d%%" % int(charge * 100.0) if charge < 1.0 else "Drift drive ready: press Enter to jump", "done": charge >= 1.0}
	if kind == "boss":
		drive = {"id": "drive", "text": "The Gate jams the drift drive: the only way out is through", "done": false, "warn": true}
	var list := [
		drive,
		{"id": "objective", "text": objective_text, "done": objective_done, "optional": kind != "boss"},
	]
	var banked := world.team(Game.player_team_id).ru
	if banked > SD2Drift.HOLD * 0.7:
		list.append({"id": "hold", "text": "Holds carry %d RU across a jump. Spend the rest here." % int(SD2Drift.HOLD), "done": false, "optional": true, "warn": banked > SD2Drift.HOLD})
	if kind != "boss":
		list.append({"id": "hunt", "text": hunt, "done": false, "warn": hunt_wave > 0})
	Bus.objectives_changed.emit(list)


func _leave() -> void:
	var pid := Game.player_team_id
	for u in world.units_of(pid):
		Bus.hyperspace_out.emit(u, u.pos, u.pos + u.heading * 4000.0)
	_drift().sector_cleared(world, {"ru": 0.0, "perks": reward_perks if objective_done else 0})
	# hand back to the chart; the world goes away without a win/lose screen
	if Game.test_mode:
		world.ended = true
		return
	Game.call_deferred("stop")
	_drift().call_deferred("open")


func save_state() -> Dictionary:
	return {"kind": kind, "node": node_id, "depth": depth, "budget": budget, "charge": charge,
		"hunt_in": hunt_in, "hunt_wave": hunt_wave, "foe": foe, "neutral": neutral,
		"objective_done": objective_done, "objective_text": objective_text, "reward_ru": reward_ru,
		"reward_perks": reward_perks, "ambush_in": ambush_in, "raid_in": raid_in}


func load_state(d: Dictionary) -> void:
	kind = str(d.get("kind", kind))
	node_id = int(d.get("node", 0))
	depth = int(d.get("depth", 1))
	budget = float(d.get("budget", 500.0))
	charge = float(d.get("charge", 0.0))
	hunt_in = float(d.get("hunt_in", 240.0))
	hunt_wave = int(d.get("hunt_wave", 0))
	foe = int(d.get("foe", -1))
	neutral = int(d.get("neutral", -1))
	objective_done = bool(d.get("objective_done", false))
	objective_text = str(d.get("objective_text", ""))
	reward_ru = float(d.get("reward_ru", 0.0))
	reward_perks = int(d.get("reward_perks", 0))
	ambush_in = float(d.get("ambush_in", -1.0))
	raid_in = float(d.get("raid_in", -1.0))
