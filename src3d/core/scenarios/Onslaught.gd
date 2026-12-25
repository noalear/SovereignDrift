## Onslaught: hold out against raider waves that never stop growing.
## You lose when the mothership dies; the score is the waves you survived.
## Kills pay a bounty, so a good defence funds a bigger one.
##
## options: {difficulty: 0..2, fleet: 0..2, race, ru}
## Reads: wave, next_in (seconds), score, best (Game.records["onslaught_best"]).
class_name SD2Onslaught
extends SD2Scenario

const FIRST_WAVE := 50.0
const GAP := 75.0
const BOUNTY := 0.35

var wave := 0
var next_in := FIRST_WAVE
var score := 0
var raiders := -1
var _diff := 1
var _shown_sec := -1


func setup(w: SD2World) -> void:
	_diff = clampi(int(options.get("difficulty", 1)), 0, 2)
	var fleet: int = clampi(int(options.get("fleet", 1)), 0, 2)
	var race: String = options.get("race", "solborn")
	w.bounds = 4200.0
	w.data["map"] = "onslaught"
	w.data["sky"] = "ember"
	var p := w.add_team("Sovereign Fleet", race, SD2Skirmish.COLORS.get(race, Color.CORNFLOWER_BLUE),
		{"is_player": true, "ru": float(options.get("ru", 2000.0)), "income": 8.0})
	Game.player_team_id = p.id
	var r := w.add_team("Raiders", "pirate", SD2Skirmish.COLORS["pirate"], {"is_ai": true})
	raiders = r.id
	var ms := w.spawn_unit("mothership", p.id, Vector3.ZERO, Vector3.FORWARD)
	ms.rally = Vector3(0, 0, -340)
	spawn_group("collector", p.id, 2, Vector3(230, 0, 0))
	spawn_group("scout", p.id, 1, Vector3(0, 40, -400))
	spawn_group("interceptor", p.id, 4 + fleet * 2, Vector3(130, 0, -280))
	spawn_group("corvette", p.id, 1 + fleet, Vector3(-160, 0, -260))
	if fleet >= 1:
		spawn_group("frigate", p.id, fleet, Vector3(0, 0, -360))
	scatter_resources(Vector3(620, 20, 120), 10, 240.0, 1800.0)
	scatter_resources(Vector3(-680, -40, -200), 8, 220.0, 1800.0)
	scatter_resources(Vector3(100, 60, 760), 8, 220.0, 1800.0)
	_announce()


func resume(_w: SD2World) -> void:
	for t in world.teams:
		if t.is_ai:
			raiders = t.id
	_announce()


func _ready() -> void:
	Bus.unit_destroyed.connect(_on_destroyed)


func _on_destroyed(u, killer) -> void:
	if world == null or u.team_id != raiders or not SD2Unit.ok(killer):
		return
	if world.hostile(killer.team_id, raiders):
		killer.team().add_ru(ceilf(float(u.def["cost"]) * BOUNTY))
		score += 1


func tick(dt: float) -> void:
	next_in -= dt
	if next_in <= 0.0:
		wave += 1
		next_in = GAP + minf(wave * 2.0, 30.0)
		_spawn_wave()
		_announce()
	elif int(next_in) != _shown_sec:
		_announce()


func _announce() -> void:
	_shown_sec = int(next_in)
	var left := 0
	if world != null:
		left = world.units_of(raiders).size()
	var secs := maxi(_shown_sec, 0)
	var rows: Array = [
		{"id": "survive", "text": "Protect the mothership", "done": false},
		{"id": "wave", "text": "Waves survived: %d. Best: %d" % [maxi(wave - 1, 0), int(Game.records.get("onslaught_best", 0))], "done": false},
		{"id": "next", "text": "Wave %d arrives in %d:%02d" % [wave + 1, secs / 60, secs % 60], "done": false, "warn": secs <= 15},
	]
	if left > 0:
		rows.append({"id": "left", "text": "Raiders in the field: %d" % left, "done": false})
	Bus.objectives_changed.emit(rows)


## What a wave may bring: every armed, mobile ship in the catalog, cheap
## ones first, dearer hulls unlocking as the waves climb.
func _roster() -> Array:
	var out: Array = []
	for id in SD2Defs.all_ids():
		var d := SD2Defs.unit(id)
		if (d["weapons"] as Array).is_empty() or float(d["cost"]) <= 0.0:
			continue
		if d["class"] in ["mothership", "platform", "utility"] or d.get("role", "") == "recon":
			continue
		out.append(d)
	out.sort_custom(func(a, b): return float(a["cost"]) < float(b["cost"]))
	return out


func _spawn_wave() -> void:
	var budget := (260.0 + 190.0 * pow(float(wave), 1.3)) * (0.75 + 0.25 * _diff)
	var roster := _roster()
	if roster.is_empty():
		return
	var cap := 100.0 + (wave - 1) * 80.0      # dearest hull allowed: strike craft first, frigates by wave 5
	var ang := world.rng.randf() * TAU
	var from := Vector3(cos(ang), world.rng.randf_range(-0.2, 0.2), sin(ang)) * 2700.0
	var facing := -from.normalized()
	var ms := world.mothership(Game.player_team_id)
	var aim: Vector3 = ms.pos if ms != null else Vector3.ZERO
	var group: Array = []
	var tries := 0
	while budget > 0.0 and tries < 200 and group.size() < 70:
		tries += 1
		var pick: Dictionary = roster[world.rng.randi() % roster.size()]
		var c := float(pick["cost"])
		if c > cap or c > budget + 40.0:
			continue
		budget -= c
		var off := Vector3(world.rng.randf_range(-260, 260), world.rng.randf_range(-90, 90), world.rng.randf_range(-260, 260))
		var u := world.spawn_unit(pick["id"], raiders, from + off, facing)
		if u != null:
			group.append(u)
			if u.radius >= 16.0:
				Bus.hyperspace_in.emit(u, u.pos)
	# every fifth wave splits and comes from two sides
	if wave % 5 == 0 and group.size() > 6:
		var half := group.size() / 2
		var other := Vector3(cos(ang + 2.2), 0.1, sin(ang + 2.2)) * 2700.0
		for i in half:
			var u: SD2Unit = group[i]
			u.pos = other + (u.pos - from)
			u.position = u.pos
			u.heading = -other.normalized()
		Bus.notify.emit("Wave %d: raiders on two fronts" % wave, "bad", other)
	Bus.notify.emit("Wave %d inbound: %d ships" % [wave, group.size()], "warn", from)
	SD2Orders.attack_move(group, aim)
	# stragglers from older waves get a fresh order so nobody loiters
	var old: Array = []
	for u in world.units_of(raiders):
		if u.orders.is_empty() and not group.has(u):
			old.append(u)
	SD2Orders.attack_move(old, aim)


func check_end() -> void:
	if world.mothership(Game.player_team_id) == null:
		var survived := maxi(wave - 1, 0)
		var best := int(Game.records.get("onslaught_best", 0))
		if survived > best:
			Game.set_record("onslaught_best", survived)
		Game.end_match(raiders, "The mothership fell on wave %d. Waves survived: %d%s" % [
			wave, survived, "  (new best)" if survived > best else ""])


func save_state() -> Dictionary:
	return {"wave": wave, "next_in": next_in, "score": score, "diff": _diff}


func load_state(d: Dictionary) -> void:
	wave = int(d.get("wave", 0))
	next_in = float(d.get("next_in", GAP))
	score = int(d.get("score", 0))
	_diff = int(d.get("diff", 1))
