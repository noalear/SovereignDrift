## SD2Unit -- every ship, platform and mothership in the sim.
##
## A unit is a Node3D with a def (SD2Defs), a team, an order queue and a
## steering model.  It has no physics body: the world steps it.  Modules
## add behaviour through SD2Orders handlers and keep their per-unit state
## in `extra` (saved with the game).
class_name SD2Unit
extends Node3D

enum Stance { PASSIVE, NEUTRAL, AGGRESSIVE }
const STANCE_NAMES := ["Passive", "Neutral", "Aggressive"]
## xp needed for each rank, as a multiple of the ship's own cost.
const RANK_AT := [1.0, 3.0, 7.0]
const RANK_NAMES := ["", "Veteran", "Elite", "Ace"]
const RANK_HP := 0.12          # hull per rank
const RANK_DAMAGE := 0.10      # damage per rank

var uid := 0
var def: Dictionary = {}
var def_id := ""
var klass := "fighter"
var team_id := 0
var world: SD2World

var hp := 1.0
var max_hp := 1.0
var armor := 0.0
var radius := 2.0
var max_speed := 50.0
var accel := 30.0
var turn_rate := 2.0
var sensor := 900.0
var is_strike := false

## Sim position (same as global_position, cached for speed).
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var heading := Vector3.FORWARD
var speed := 0.0
## Formation moves cap everyone to the slowest ship.
var speed_cap := INF

## orders[0] is the current order: {type, pos, target, ...}.
var orders: Array = []
var stance: int = Stance.AGGRESSIVE
var formation := 0
var weapons: Array = []          # runtime: {d: weapon def, cd: float}
var attack_range := 0.0
var target: SD2Unit = null       # what the guns are on right now
var build_queue: Array = []      # [{id, progress, time, cost}]
var rally := Vector3.INF
var group := -1
var selected := false
## Visible to the player's side (fog of war).
var seen := true
var alive := true
var kills := 0
## Veterancy: xp comes from the cost of what the ship destroys.
var xp := 0.0
var rank := 0
var last_hit_time := -100.0
var last_attacker: SD2Unit = null
## Module state, saved with the game (plain JSON values only).
var extra: Dictionary = {}
## The visual, built by Game.model_factory (fx module) or the fallback.
var model: Node3D
## Set by modules to switch the unit's own brain off (docked, captured...).
var frozen := false
## Damage multiplier modules may tune (tech upgrades).
var damage_mult := 1.0
## Per-ship multipliers on top of the def (run perks, story boons).  Set
## them with set_mult(); whoever rewrites max_hp, max_speed, accel,
## turn_rate or sensor from the def must multiply these back in.
var hp_mult := 1.0
var speed_mult := 1.0
var sensor_mult := 1.0
## Hidden from enemy guns, scans and eyes (docked, cloaked).  Module-owned.
var untargetable := false
## Between jump-out and jump-in: gone from the map, takes no orders.
var in_hyperspace := false

var _want_move := false
var _want_pos := Vector3.ZERO
var _want_top := 0.0
var _want_arrive := 0.0
var _want_face := Vector3.ZERO
var _think := 0.0
var _auto: SD2Unit = null        # nearest enemy found by the scan
var _run_phase := 0
var _break_point := Vector3.ZERO
var _sep := Vector3.ZERO
var _sep_tick := 0
var _alert_time := -100.0
var _bank := 0.0
## Where an idle ship was parked before it went after something.
var _post := Vector3.INF
## The way to point once parked (formation moves end facing the same way).
var _park_face := Vector3.ZERO


func setup(p_world: SD2World, p_def: Dictionary, p_team: int) -> void:
	world = p_world
	def = p_def
	def_id = def["id"]
	klass = def["class"]
	team_id = p_team
	max_hp = float(def["hp"])
	hp = max_hp
	armor = float(def["armor"])
	radius = float(def["radius"])
	max_speed = float(def["speed"])
	accel = float(def["accel"])
	turn_rate = float(def["turn"])
	sensor = float(def["sensor"])
	is_strike = bool(def["strike"])
	weapons.clear()
	attack_range = 0.0
	for w in def["weapons"]:
		weapons.append({"d": w, "cd": randf() * float(w.get("cooldown", 1.0))})
		attack_range = maxf(attack_range, float(w.get("range", 0.0)))
	_think = randf() * 0.5
	_sep_tick = randi() % 3
	if is_strike:
		# no two pilots fly alike: breaks the endless mirror-image circling
		turn_rate *= randf_range(0.88, 1.12)
		max_speed *= randf_range(0.96, 1.04)


static func ok(u) -> bool:
	return u != null and is_instance_valid(u) and u.alive


func team() -> SD2Team:
	return world.teams[team_id]


func is_builder() -> bool:
	return not (def["builds"] as Array).is_empty()


func has_ability(a: String) -> bool:
	return (def["abilities"] as Array).has(a)


func display_name() -> String:
	return def["name"]


# -- orders ----------------------------------------------------------------

func current_order() -> Dictionary:
	return orders[0] if not orders.is_empty() else {}


func order_type() -> String:
	return orders[0]["type"] if not orders.is_empty() else "idle"


func give_order(order: Dictionary, queued := false) -> void:
	if not alive or in_hyperspace:
		return
	_post = Vector3.INF
	_park_face = Vector3.ZERO
	if not queued:
		clear_orders()
	orders.append(order)


func clear_orders() -> void:
	if in_hyperspace:
		return
	for o in orders:
		_order_ended(o)
	orders.clear()
	speed_cap = INF
	_run_phase = 0


func finish_order() -> void:
	if not orders.is_empty():
		_order_ended(orders.pop_front())
	speed_cap = INF
	_run_phase = 0


func _order_ended(o: Dictionary) -> void:
	var h: Dictionary = SD2Orders.handlers.get(o.get("type", ""), {})
	if h.has("end"):
		(h["end"] as Callable).call(self, o)


# -- steering API (use these from order handlers) ---------------------------

## Fly toward p this tick.  Returns true once within `arrive` of it.
func steer_to(p: Vector3, arrive := -1.0, top := -1.0) -> bool:
	_want_move = true
	_want_pos = p
	_want_top = top if top > 0.0 else max_speed
	_want_arrive = arrive if arrive >= 0.0 else maxf(radius * 0.4, 2.0)
	return pos.distance_squared_to(p) <= _want_arrive * _want_arrive


## Turn toward a direction this tick without thrusting.
func face(dir: Vector3) -> void:
	if dir.length_squared() > 0.0001:
		_want_face = dir.normalized()


func forward() -> Vector3:
	return heading


# -- the tick ---------------------------------------------------------------

func step(dt: float) -> void:
	if not alive:
		return
	_think -= dt
	if _think <= 0.0:
		_think = 0.45
		_scan()
	if not frozen:
		_run_orders(dt)
		if not in_hyperspace:
			_integrate(dt)
	if not build_queue.is_empty():
		_build_tick(dt)


## Second pass of the tick, after every unit has moved, so both sides aim
## at where the other really is.
func step_fire(dt: float) -> void:
	if alive and not frozen and not in_hyperspace:
		_fire(dt)


func _scan() -> void:
	if weapons.is_empty() and stance == Stance.PASSIVE:
		_auto = null
		return
	var reach := maxf(attack_range, sensor * 0.75) if stance == Stance.AGGRESSIVE else attack_range
	_auto = world.nearest_enemy(self, reach)


func _run_orders(dt: float) -> void:
	if orders.is_empty():
		_idle(dt)
		return
	var o: Dictionary = orders[0]
	var done := false
	match o["type"]:
		"move":
			speed_cap = float(o.get("cap", INF))
			done = steer_to(o["pos"])
			if done and o.get("face") is Vector3 and orders.size() == 1:
				_park_face = o["face"]
			if not done and orders.size() > 1 and pos.distance_to(o["pos"]) < radius * 1.5 + 8.0:
				done = true    # waypoints: do not slow to a stop at each one
		"attack":
			var t: SD2Unit = o.get("target")
			if not ok(t) or t.untargetable or t.in_hyperspace or not world.hostile(team_id, t.team_id):
				done = true
			else:
				_engage(t)
		"attack_move":
			if ok(_auto):
				_engage(_auto)
			else:
				done = steer_to(o["pos"])
		"guard":
			var g: SD2Unit = o.get("target")
			if not ok(g):
				done = true
			else:
				_guard(g)
		"stop":
			done = true
		_:
			var h: Dictionary = SD2Orders.handlers.get(o["type"], {})
			if h.has("tick"):
				done = bool((h["tick"] as Callable).call(self, o, dt))
			else:
				done = true
	if done:
		finish_order()


func _idle(_dt: float) -> void:
	if weapons.is_empty() or not ok(_auto):
		# nothing to shoot: drift back to where we were parked
		if _post != Vector3.INF:
			if steer_to(_post, radius + 6.0):
				_post = Vector3.INF
		elif _park_face != Vector3.ZERO:
			face(_park_face)
			if heading.dot(_park_face) > 0.999:
				_park_face = Vector3.ZERO
		return
	if stance == Stance.AGGRESSIVE and klass != "mothership":
		if _post == Vector3.INF:
			_post = pos
		# a leash, so a parked fleet is not dragged across the map
		if _post.distance_to(_auto.pos) > sensor * 0.9 + 200.0:
			_auto = null
			return
		_engage(_auto)
	elif not is_strike:
		face(_auto.pos - pos)


func _engage(t: SD2Unit) -> void:
	target = t
	var to := t.pos - pos
	var d := to.length()
	if weapons.is_empty():
		return
	var reach := attack_range * 0.85
	if is_strike and t.is_strike:
		# dogfight: stay on the target, lead it, only jink to avoid a ram
		var lead := clampf(d / 640.0, 0.0, 0.6)
		if _run_phase == 0:
			steer_to(t.pos + t.vel * lead, 0.0)
			if d < radius + t.radius + 7.0:
				_run_phase = 1
				var side := heading.cross(Vector3.UP)
				if side.length_squared() < 0.01:
					side = Vector3.RIGHT
				var sgn := 1.0 if uid % 2 == 0 else -1.0
				_break_point = pos + (heading + side.normalized() * sgn * 0.9 + Vector3.UP * sgn * 0.35).normalized() * 60.0
		else:
			steer_to(_break_point, 0.0)
			if pos.distance_to(_break_point) < 18.0 or d > 70.0:
				_run_phase = 0
	elif is_strike:
		if _run_phase == 0:
			steer_to(t.pos + t.vel * 0.4, 0.0)
			if d < maxf(reach * 0.3, t.radius + radius + 14.0):
				_run_phase = 1
				var side := heading.cross(Vector3.UP)
				if side.length_squared() < 0.01:
					side = Vector3.RIGHT
				side = side.normalized()
				var up := Vector3.UP * randf_range(-0.6, 0.6)
				var lat := side * (1.0 if (uid + int(world.time)) % 2 == 0 else -1.0)
				_break_point = t.pos + (heading + lat * 0.8 + up).normalized() * (t.radius + reach * 1.1)
		else:
			steer_to(_break_point, 0.0)
			if pos.distance_to(_break_point) < 25.0 or d > reach * 1.5 + t.radius:
				_run_phase = 0
	else:
		var hold := reach + t.radius
		if d > hold:
			steer_to(t.pos - to / maxf(d, 0.01) * (hold * 0.85), radius)
		else:
			face(to)


func _guard(g: SD2Unit) -> void:
	# engage anything that comes near the ward, else keep station on it
	if ok(_auto) and not weapons.is_empty() and _auto.pos.distance_to(g.pos) < 420.0 + g.radius:
		_engage(_auto)
		return
	var ang := float(uid % 12) / 12.0 * TAU
	var ring := g.radius + radius * 2.0 + 14.0
	var slot := g.pos + Vector3(cos(ang) * ring, sin(ang * 2.0) * ring * 0.25, sin(ang) * ring)
	if not steer_to(slot, radius + 4.0, maxf(max_speed, 1.0)):
		pass
	else:
		face(g.heading)


func _integrate(dt: float) -> void:
	var desired := heading
	var target_speed := 0.0
	if _want_move:
		var to := _want_pos - pos
		var d := to.length()
		if d > _want_arrive:
			desired = to / d
			var top := minf(_want_top, speed_cap)
			target_speed = minf(top, sqrt(2.0 * accel * maxf(d - _want_arrive * 0.5, 0.0)) + 1.0)
		elif _want_face != Vector3.ZERO:
			desired = _want_face
	elif _want_face != Vector3.ZERO:
		desired = _want_face
	if not is_strike and target_speed <= 0.0:
		# big hulls keep an even keel: they turn to face, their turrets do
		# the elevating, and they level out again after a climb or dive
		if absf(desired.y) > 0.02:
			var flat := Vector3(desired.x, clampf(desired.y, -0.12, 0.12) if _want_face != Vector3.ZERO else 0.0, desired.z)
			if flat.length_squared() > 0.01:
				desired = flat.normalized()
	var lift := 0.0
	if target_speed > 0.0:
		desired = world.steer_around(self, desired, _want_pos)
		if not is_strike and absf(desired.y) > 0.34:
			# a steep trip for a big hull: stay level and rise or sink bodily,
			# rather than standing on its tail
			var dy := _want_pos.y - pos.y
			lift = signf(dy) * minf(absf(dy) / maxf(dt, 0.001), maxf(max_speed * 0.6, 4.0))
			var flat := Vector3(desired.x, 0.0, desired.z)
			var share := flat.length()
			target_speed *= share
			if share > 0.08:
				desired = flat / share
			else:
				var keep := Vector3(heading.x, 0.0, heading.z)
				desired = keep.normalized() if keep.length_squared() > 0.01 else Vector3.FORWARD
	# keep clear of neighbours (staggered; the push is reused between scans)
	_sep_tick += 1
	if _sep_tick >= 3:
		_sep_tick = 0
		_sep = world.separation(self)
	var ang := heading.angle_to(desired)
	if ang > 0.002:
		if ang > PI - 0.05:
			var side := heading.cross(Vector3.UP)
			if side.length_squared() < 0.01:
				side = Vector3.RIGHT
			desired = (desired + side.normalized() * 0.2).normalized()
			ang = heading.angle_to(desired)
		var t := minf(1.0, turn_rate * dt / ang)
		heading = heading.slerp(desired, t).normalized()
		_bank = lerpf(_bank, clampf(ang, 0.0, 1.0) * signf(heading.cross(desired).y), minf(1.0, dt * 3.0))
	else:
		_bank = lerpf(_bank, 0.0, minf(1.0, dt * 3.0))
	var align := heading.dot(desired)
	if is_strike:
		target_speed *= clampf(0.55 + 0.45 * align, 0.3, 1.0)
	else:
		target_speed *= clampf((align - 0.2) / 0.7, 0.0, 1.0)
	speed = move_toward(speed, target_speed, accel * dt)
	vel = heading * speed
	pos += vel * dt + _sep * dt
	if lift != 0.0:
		pos.y += lift * dt
	_want_move = false
	_want_face = Vector3.ZERO
	position = pos
	var up := Vector3.UP
	if absf(heading.dot(up)) > 0.985:
		up = Vector3.RIGHT
	basis = Basis.looking_at(heading, up)
	if model != null and is_strike:
		model.rotation.z = _bank * 0.9


func _fire(dt: float) -> void:
	if weapons.is_empty():
		return
	var ordered: SD2Unit = null
	if not orders.is_empty() and orders[0]["type"] == "attack":
		ordered = orders[0].get("target")
		if not ok(ordered):
			ordered = null
	for w in weapons:
		w["cd"] -= dt
		if w["cd"] > 0.0:
			continue
		var d: Dictionary = w["d"]
		var reach: float = d.get("range", 100.0)
		var t: SD2Unit = null
		if ordered != null and not ordered.in_hyperspace and _in_reach(ordered, reach, d):
			t = ordered
		elif stance != Stance.PASSIVE and ok(_auto) and not _auto.untargetable and not _auto.in_hyperspace and _in_reach(_auto, reach, d):
			t = _auto
		if t == null:
			w["cd"] = 0.12
			continue
		w["cd"] = float(d.get("cooldown", 1.0)) * randf_range(0.92, 1.08)
		target = t
		world.fire(self, d, t)


func _in_reach(t: SD2Unit, reach: float, d: Dictionary) -> bool:
	var to := t.pos - pos
	var dist := to.length()
	if dist - t.radius > reach:
		return false
	var arc: float = d.get("arc", -1.0)
	if arc > -1.0 and dist > 0.01:
		# big targets subtend more of the bow
		var slack := clampf(t.radius / dist, 0.0, 0.6)
		var aim := to / dist
		var bow := heading
		if not is_strike:
			# a big hull's guns elevate, so only the bearing counts
			var fa := Vector3(aim.x, 0.0, aim.z)
			var fb := Vector3(bow.x, 0.0, bow.z)
			if fa.length_squared() > 0.0004 and fb.length_squared() > 0.0004:
				aim = fa.normalized()
				bow = fb.normalized()
		if bow.dot(aim) < arc - slack:
			return false
	return true


# -- damage -----------------------------------------------------------------

func take_damage(amount: float, attacker: SD2Unit = null) -> void:
	if not alive or in_hyperspace:
		return
	var dealt := maxf(amount - armor, amount * 0.15)
	hp -= dealt
	last_hit_time = world.time
	if ok(attacker):
		last_attacker = attacker
	Bus.unit_damaged.emit(self, dealt, attacker)
	if world.time - _alert_time > 8.0:
		_alert_time = world.time
		Bus.under_attack.emit(self, attacker)
	# shot at while idle: answer back
	if ok(attacker) and orders.is_empty() and stance != Stance.PASSIVE and not ok(_auto):
		_auto = attacker
	if hp <= 0.0:
		die(attacker)


func gain_xp(amount: float) -> void:
	xp += amount
	var base := maxf(float(def["cost"]), 60.0)
	while rank < RANK_AT.size() and xp >= base * float(RANK_AT[rank]):
		set_rank(rank + 1)
		if team_id == Game.player_team_id:
			Bus.notify.emit("%s promoted: %s" % [display_name(), RANK_NAMES[rank]], "good", pos)
		Bus.unit_promoted.emit(self, rank)


## Apply a rank's bonuses (also used when a saved or carried-over ship
## comes back).
func set_rank(r: int) -> void:
	r = clampi(r, 0, RANK_AT.size())
	var frac := hp / max_hp
	max_hp = max_hp / (1.0 + RANK_HP * rank) * (1.0 + RANK_HP * r)
	damage_mult = damage_mult / (1.0 + RANK_DAMAGE * rank) * (1.0 + RANK_DAMAGE * r)
	hp = max_hp * frac
	rank = r


## Change one of the per-ship multipliers ("hp", "speed", "sensor",
## "damage") and rescale the live numbers to match.
func set_mult(kind: String, value: float) -> void:
	value = maxf(value, 0.01)
	match kind:
		"hp":
			var f := hp / max_hp
			max_hp = max_hp / hp_mult * value
			hp = max_hp * f
			hp_mult = value
		"speed":
			var k := value / speed_mult
			max_speed *= k
			accel *= k
			turn_rate *= k
			speed_mult = value
		"sensor":
			sensor = sensor / sensor_mult * value
			sensor_mult = value
		"damage":
			damage_mult = value


func heal(amount: float) -> void:
	if alive:
		hp = minf(max_hp, hp + amount)


func die(killer: SD2Unit = null) -> void:
	if not alive:
		return
	alive = false
	hp = 0.0
	for item in build_queue:
		team().add_ru(float(item["cost"]) * 0.5)
	build_queue.clear()
	if ok(killer):
		killer.kills += 1
		killer.gain_xp(maxf(float(def["cost"]), 40.0))
		var kt := killer.team()
		kt.stats["kills"] = int(kt.stats.get("kills", 0)) + 1
	var mt := team()
	mt.stats["lost"] = int(mt.stats.get("lost", 0)) + 1
	world.remove_unit(self)
	Bus.unit_destroyed.emit(self, killer)
	queue_free()


# -- building ---------------------------------------------------------------

## "" when queued, else a short player-facing reason.
func queue_build(id: String) -> String:
	if not alive:
		return "Builder lost"
	if not (def["builds"] as Array).has(id) or not SD2Defs.has_unit(id):
		return "Cannot build that here"
	var d := SD2Defs.unit(id)
	var why := Game.build_refusal(team(), id, self)
	if why != "":
		Bus.build_refused.emit(self, id, why)
		return why
	var t := team()
	var cost := float(d["cost"])
	if not t.can_afford(cost):
		Bus.build_refused.emit(self, id, "Not enough resources")
		return "Not enough resources"
	if world.pop_of(team_id) + world.queued_pop(team_id) + int(d["pop"]) > t.pop_cap:
		Bus.build_refused.emit(self, id, "Fleet capacity reached")
		return "Fleet capacity reached"
	t.add_ru(-cost)
	build_queue.append({"id": id, "progress": 0.0, "time": maxf(0.1, float(d["build_time"])), "cost": cost})
	Bus.build_queued.emit(self, id)
	return ""


func cancel_build(index: int) -> void:
	if index < 0 or index >= build_queue.size():
		return
	var item: Dictionary = build_queue[index]
	build_queue.remove_at(index)
	team().add_ru(float(item["cost"]))
	Bus.build_cancelled.emit(self, item["id"])


func build_fraction() -> float:
	if build_queue.is_empty():
		return 0.0
	return clampf(float(build_queue[0]["progress"]) / float(build_queue[0]["time"]), 0.0, 1.0)


func _build_tick(dt: float) -> void:
	var item: Dictionary = build_queue[0]
	item["progress"] = float(item["progress"]) + dt * Game.build_speed(team(), self)
	if float(item["progress"]) < float(item["time"]):
		return
	build_queue.pop_front()
	var d := SD2Defs.unit(item["id"])
	# launch from the bow-side bay, clear of the hull
	var side := heading.cross(Vector3.UP).normalized()
	var out := pos + side * (radius + float(d["radius"]) * 1.5 + 6.0) + heading * randf_range(-0.3, 0.3) * radius
	var u := world.spawn_unit(item["id"], team_id, out, side)
	u.speed = minf(u.max_speed, 30.0)
	var t := team()
	t.stats["built"] = int(t.stats.get("built", 0)) + 1
	var to := rally if rally != Vector3.INF else out + side * (60.0 + radius * 0.5) + Vector3(randf_range(-30, 30), randf_range(-12, 12), randf_range(-30, 30))
	u.give_order({"type": "move", "pos": to})
	Bus.build_finished.emit(self, u)


# -- save / load ------------------------------------------------------------

func to_dict() -> Dictionary:
	var os: Array = []
	for o in orders:
		var od := {}
		for k in o:
			var v = o[k]
			if v is Vector3:
				od[k] = [v.x, v.y, v.z]
			elif v is SD2Unit:
				od[k] = {"uid": v.uid} if ok(v) else null
			elif v is Object:
				continue
			else:
				od[k] = v
		os.append(od)
	return {
		"uid": uid, "def": def_id, "team": team_id, "hp": hp,
		"pos": [pos.x, pos.y, pos.z], "heading": [heading.x, heading.y, heading.z],
		"speed": speed, "orders": os, "stance": stance, "formation": formation,
		"queue": build_queue.duplicate(true), "group": group, "kills": kills, "xp": xp, "rank": rank,
		"rally": [rally.x, rally.y, rally.z] if rally != Vector3.INF else null,
		"extra": extra, "frozen": frozen, "damage_mult": damage_mult, "untargetable": untargetable, "in_hyperspace": in_hyperspace,
		"hp_mult": hp_mult, "speed_mult": speed_mult, "sensor_mult": sensor_mult,
		"turn_rate": turn_rate, "accel": accel, "sensor": sensor,
		"max_hp": max_hp, "max_speed": max_speed,
	}


func from_dict(d: Dictionary) -> void:
	hp = float(d.get("hp", hp))
	max_hp = float(d.get("max_hp", max_hp))
	max_speed = float(d.get("max_speed", max_speed))
	speed = float(d.get("speed", 0.0))
	stance = int(d.get("stance", stance))
	formation = int(d.get("formation", 0))
	group = int(d.get("group", -1))
	kills = int(d.get("kills", 0))
	xp = float(d.get("xp", 0.0))
	rank = int(d.get("rank", 0))
	frozen = bool(d.get("frozen", false))
	damage_mult = float(d.get("damage_mult", 1.0))
	untargetable = bool(d.get("untargetable", false))
	hp_mult = float(d.get("hp_mult", 1.0))
	speed_mult = float(d.get("speed_mult", 1.0))
	sensor_mult = float(d.get("sensor_mult", 1.0))
	turn_rate = float(d.get("turn_rate", turn_rate))
	accel = float(d.get("accel", accel))
	sensor = float(d.get("sensor", sensor))
	extra = d.get("extra", {})
	build_queue = d.get("queue", [])
	var r = d.get("rally")
	if r is Array and r.size() == 3:
		rally = Vector3(r[0], r[1], r[2])
	in_hyperspace = bool(d.get("in_hyperspace", false))
	# orders are resolved by the world once every unit exists
	set_meta("saved_orders", d.get("orders", []))
