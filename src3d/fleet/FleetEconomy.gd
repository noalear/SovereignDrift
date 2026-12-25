## SD2FleetEconomy -- mining and the two resources.
##
## RU come from asteroids (resource kind "ore") and from the wrecks of
## dead ships ("wreck"); Exotics come from nebula pockets ("nebula").
## Collectors fly to a node, latch on, fill their hold, haul it to the
## nearest drop-off (mothership, carrier or mobile refinery), unload and
## go again, by themselves, until the field is empty.  Each node only has
## room for a few collectors at once, so a big mining fleet spreads out.
##
## RU live on the core's team.ru; Exotics live in the side's fleet state
## (team.data["fleet"]["exotics"]).  Per-collector state is in unit.extra:
## cargo, ck (cargo kind), haul (state), res (uid of its node).
class_name SD2FleetEconomy
extends RefCounted

## Haul states (unit.extra["haul"]).
const SEEK := 0
const TO_NODE := 1
const MINING := 2
const TO_DROP := 3
const UNLOADING := 4
const WAITING := 5

const ORE := "ore"
const NEBULA := "nebula"
const WRECK := "wreck"

## Cargo per second while latched on.
const RATE := {ORE: 16.0, NEBULA: 8.0, WRECK: 20.0}
## Collectors that fit on one node.
const SLOTS := {ORE: 2, NEBULA: 3, WRECK: 2}
const UNLOAD_TIME := 2.0
const START_EXOTICS := 150.0
## Seconds an idle collector waits before it goes back to mining.
const AUTO_RESUME := 20.0
## RU a second every side with a mothership gets without mining.
const BASE_INCOME := 2.0
## Left to choose, one collector in this many siphons nebula gas (none
## until a side has at least NEBULA_MIN collectors).
const NEBULA_SHARE := 4
const NEBULA_MIN := 3
## Below this many Exotics in the bank, collectors left to themselves lean
## towards the nebulae.
const LOW_EXOTICS := 140.0
## A dead ship worth at least this much leaves a wreck holding this share
## of its RU price.
const WRECK_MIN_COST := 400.0
const WRECK_SHARE := 0.2

var fleet: SD2FleetModule
var _idle: Dictionary = {}         # collector uid -> seconds with no orders
var _idle_t := 0.0
var _income: Dictionary = {}       # team id -> {"ru": [6 buckets], "x": [6], "i": int, "t": float}


func _init(module: SD2FleetModule) -> void:
	fleet = module


func register() -> void:
	SD2Orders.register("harvest", {
		"label": "Harvest",
		"tick": _tick_harvest,
		"end": _end_harvest,
		"valid": _valid_harvest,
		"context": _context,
	})


func _valid_harvest(u: SD2Unit, _o: Dictionary) -> bool:
	return u.has_ability("harvest")


func reset() -> void:
	_income.clear()
	_idle.clear()


## A collector left with nothing to do goes back to mining by itself after
## AUTO_RESUME seconds (a scenario can switch this off with option
## fleet_no_auto_harvest).
func _resume_idle(w: SD2World, dt: float) -> void:
	if w.scenario != null and bool(w.scenario.options.get("fleet_no_auto_harvest", false)):
		return
	for u: SD2Unit in w.units:
		if not u.has_ability("harvest"):
			continue
		if not u.orders.is_empty() or u.frozen or u.extra.has("docked") or u.extra.has("towed"):
			_idle.erase(u.uid)
			continue
		var t: float = float(_idle.get(u.uid, 0.0)) + dt
		if t >= AUTO_RESUME:
			_idle.erase(u.uid)
			u.give_order({"type": "harvest"})
		else:
			_idle[u.uid] = t


func on_world_ready(w: SD2World) -> void:
	var first := not bool(w.data.get("fleet_setup", false))
	if first:
		w.data["fleet_setup"] = true
		var no_nebula := false
		if w.scenario != null:
			no_nebula = bool(w.scenario.options.get("fleet_no_nebula", false))
		for t: SD2Team in w.teams:
			var st := fleet.state(t)
			# mining replaces the core's stand-in income; the mothership's
			# own scoops keep a trickle coming so nobody is ever locked out
			t.income = BASE_INCOME if w.mothership(t.id) != null else 0.0
			if not st.has("started"):
				st["started"] = true
				var start_x := START_EXOTICS
				if w.scenario != null:
					start_x = float(w.scenario.options.get("fleet_exotics", START_EXOTICS))
				st["exotics"] = float(st["exotics"]) + start_x
		if not no_nebula:
			_seed_nebulae(w)
		# scenario option fleet_tech: start every side with the tree
		# researched up to that tier (1..4)
		var tier := 0
		if w.scenario != null:
			tier = clampi(int(w.scenario.options.get("fleet_tech", 0)), 0, 4)
		if tier > 0:
			for t2: SD2Team in w.teams:
				for id: String in SD2FleetTech.for_race(t2.race):
					if int(SD2FleetTech.TECHS[id]["tier"]) <= tier and not t2.research.has(id):
						fleet.research.grant(t2, id, false)
	for u: SD2Unit in w.units:
		if u.has_ability("harvest") and u.orders.is_empty() and (first or u.extra.has("res")):
			u.give_order({"type": "harvest"})


## Maps made by the core have rocks only: add nebula pockets beside every
## mothership and a rich cloud in the middle.
func _seed_nebulae(w: SD2World) -> void:
	for r: SD2Resource in w.resources:
		if r.kind == NEBULA:
			return
	var centre := Vector3.ZERO
	var bases := 0
	for t: SD2Team in w.teams:
		var ms := w.mothership(t.id)
		if ms == null:
			continue
		bases += 1
		centre += ms.pos
		var side := ms.heading.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var at := ms.pos - side * 620.0 + ms.heading * 260.0
		for i in 3:
			var off := Vector3(w.rng.randf_range(-170.0, 170.0), w.rng.randf_range(-50.0, 50.0), w.rng.randf_range(-170.0, 170.0))
			w.add_resource(at + off, 1500.0 * w.rng.randf_range(0.85, 1.15), 2.4, NEBULA)
	if bases >= 2:
		centre /= float(bases)
		for i in 4:
			var off2 := Vector3(w.rng.randf_range(-380.0, 380.0), w.rng.randf_range(-80.0, 80.0), w.rng.randf_range(-380.0, 380.0))
			w.add_resource(centre + Vector3(0.0, 140.0, 0.0) + off2, 2600.0 * w.rng.randf_range(0.85, 1.15), 3.0, NEBULA)


func on_unit_destroyed(u: SD2Unit, killer: Variant) -> void:
	_release(u)
	var w := u.world
	if w == null or w.ended or killer == null or u.extra.has("retired"):
		return
	var cost: float = u.def.get("cost", 0.0)
	if cost >= WRECK_MIN_COST and u.klass != "mothership":
		w.add_resource(u.pos, cost * WRECK_SHARE, clampf(u.radius / 14.0, 0.8, 3.0), WRECK)


# ====================================================================
# The bank
# ====================================================================

func add_exotics(team: SD2Team, amount: float) -> void:
	var st := fleet.state(team)
	st["exotics"] = maxf(0.0, float(st["exotics"]) + amount)
	fleet.exotics_changed.emit(team.id, float(st["exotics"]))


func _bank(team: SD2Team, kind: String, amount: float) -> void:
	var st := fleet.state(team)
	var got := amount * float(st["income_mul"])
	var b := _buckets(team)
	if kind == NEBULA:
		add_exotics(team, got)
		st["mined_exotics"] = float(st["mined_exotics"]) + got
		b["x"][b["i"]] += got
	else:
		team.add_ru(got)
		st["mined_ru"] = float(st["mined_ru"]) + got
		team.stats["mined"] = float(team.stats.get("mined", 0.0)) + got
		b["ru"][b["i"]] += got


func _buckets(team: SD2Team) -> Dictionary:
	if not _income.has(team.id):
		_income[team.id] = {"ru": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "x": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "i": 0, "t": 0.0}
	return _income[team.id]


## What a side banked over the last minute: {"ru": n, "exotics": n}.
func income_per_minute(team: SD2Team) -> Dictionary:
	var b := _buckets(team)
	var ru := 0.0
	var x := 0.0
	for v: float in b["ru"]:
		ru += v
	for v: float in b["x"]:
		x += v
	return {"ru": ru, "exotics": x}


func tick(w: SD2World, dt: float) -> void:
	_idle_t += dt
	if _idle_t >= 1.0:
		_resume_idle(w, _idle_t)
		_idle_t = 0.0
	for id: int in _income.keys():
		var b: Dictionary = _income[id]
		b["t"] = float(b["t"]) + dt
		if float(b["t"]) >= 10.0:
			b["t"] = float(b["t"]) - 10.0
			b["i"] = (int(b["i"]) + 1) % 6
			b["ru"][b["i"]] = 0.0
			b["x"][b["i"]] = 0.0


# ====================================================================
# Nodes
# ====================================================================

func _users(r: SD2Resource) -> Array:
	if not r.extra.has("users"):
		r.extra["users"] = []
	return r.extra["users"]


## Collectors on a node right now (stale claims are dropped).
func users_of(r: SD2Resource, w: SD2World) -> int:
	var us := _users(r)
	var i := us.size() - 1
	while i >= 0:
		var u := w.unit(int(us[i]))
		if u == null or int(u.extra.get("res", -1)) != r.uid:
			us.remove_at(i)
		i -= 1
	return us.size()


func has_room(r: SD2Resource, w: SD2World) -> bool:
	return users_of(r, w) < int(SLOTS.get(r.kind, 2))


func _claim(u: SD2Unit, r: SD2Resource) -> void:
	_release(u)
	u.extra["res"] = r.uid
	var us := _users(r)
	if not us.has(u.uid):
		us.append(u.uid)


func _release(u: SD2Unit) -> void:
	if not u.extra.has("res"):
		return
	var uid := int(u.extra["res"])
	u.extra.erase("res")
	if u.world == null:
		return
	for r: SD2Resource in u.world.resources:
		if r.uid == uid:
			_users(r).erase(u.uid)
			return


func _find(w: SD2World, uid: int) -> SD2Resource:
	for r: SD2Resource in w.resources:
		if r.uid == uid:
			return r
	return null


## The nearest living drop-off of a unit's own side.
func nearest_dropoff(u: SD2Unit) -> SD2Unit:
	var best: SD2Unit = null
	var bd := INF
	for d: SD2Unit in u.world.units_of(u.team_id):
		if d.alive and d.has_ability("dropoff") and not d.extra.has("towed"):
			var dist := u.pos.distance_squared_to(d.pos)
			if dist < bd:
				bd = dist
				best = d
	return best


## The best node for a collector: close to it and close to a drop-off,
## with room on it.  kind "" = let the collector choose.
func pick_node(u: SD2Unit, kind: String = "") -> SD2Resource:
	var w := u.world
	var want := kind
	if want == "":
		want = _auto_kind(u)
	var drop := nearest_dropoff(u)
	var best: SD2Resource = null
	var best_score := INF
	var fallback: SD2Resource = null
	var fallback_score := INF
	for r: SD2Resource in w.resources:
		if r.amount <= 0.0:
			continue
		if int(u.extra.get("res", -1)) != r.uid and not has_room(r, w):
			continue
		var score := u.pos.distance_to(r.position)
		if drop != null:
			score += 0.8 * drop.pos.distance_to(r.position)
		var fits := r.kind == want or (want == ORE and r.kind == WRECK)
		if r.kind == WRECK:
			score *= 0.6
		if fits:
			if score < best_score:
				best_score = score
				best = r
		elif kind == "" and score < fallback_score:
			fallback_score = score
			fallback = r
	return best if best != null else fallback


## Which resource a collector left to itself goes for: mostly rocks, with
## a share of the side's collectors kept on the nebulae.
func _auto_kind(u: SD2Unit) -> String:
	var total := 0
	var on_gas := 0
	for c: SD2Unit in u.world.units_of(u.team_id):
		if not c.has_ability("harvest"):
			continue
		total += 1
		if c != u and c.order_type() == "harvest" and str(c.extra.get("want", "")) == NEBULA:
			on_gas += 1
	var wanted := 0
	if total >= NEBULA_MIN:
		wanted = maxi(1, total / NEBULA_SHARE)
	# a side that is out of Exotics and sitting on RU sends more to the gas
	var team := u.team()
	var x := fleet.exotics(team)
	if x < LOW_EXOTICS and total >= 2:
		wanted = maxi(wanted, 1)
		if total >= 4 and team.ru > 600.0 + 4.0 * x:
			wanted = maxi(wanted, total / 2)
	return NEBULA if on_gas < wanted else ORE


func _has_kind(w: SD2World, kind: String) -> bool:
	for r: SD2Resource in w.resources:
		if is_instance_valid(r) and r.amount > 0.0 and _bank_kind(r.kind) == kind:
			return true
	return false


# ====================================================================
# The harvest order
# ====================================================================

func _context(units: Array, hit: Dictionary) -> bool:
	var res: Variant = hit.get("resource")
	var miners: Array = []
	var others: Array = []
	for u: SD2Unit in units:
		if u.has_ability("harvest"):
			miners.append(u)
		else:
			others.append(u)
	if miners.is_empty():
		return false
	var queued: bool = hit.get("queued", false)
	if res != null and is_instance_valid(res):
		var r: SD2Resource = res
		SD2Orders.custom(miners, "harvest", {"resource": r, "kind": r.kind}, queued)
		if not others.is_empty():
			SD2Orders.move(others, r.position, queued)
		return true
	# right click on your own drop-off: bring the load home, then carry on
	var tu: Variant = hit.get("unit")
	if tu != null and SD2Unit.ok(tu) and others.is_empty():
		var host: SD2Unit = tu
		if host.team_id == miners[0].team_id and host.has_ability("dropoff"):
			SD2Orders.custom(miners, "harvest", {"unload": true}, queued)
			return true
	return false


func _end_harvest(u: SD2Unit, _o: Dictionary) -> void:
	_release(u)
	u.extra.erase("work")
	u.extra.erase("want")
	if u.extra.has("haul"):
		u.extra["haul"] = SEEK


func _tick_harvest(u: SD2Unit, o: Dictionary, dt: float) -> bool:
	var cap: float = u.def.get("cargo", 0.0)
	if cap <= 0.0:
		return true
	var w := u.world
	var state := int(u.extra.get("haul", SEEK))
	var cargo: float = u.extra.get("cargo", 0.0)
	if o.get("unload", false):
		o.erase("unload")
		if cargo > 0.0:
			state = TO_DROP
	match state:
		SEEK, WAITING:
			if cargo >= cap:
				state = TO_DROP
			else:
				var t: float = u.extra.get("ht", 0.0)
				t -= dt
				if state == SEEK or t <= 0.0:
					var r := _wanted(u, o)
					if r != null:
						_claim(u, r)
						o["resource"] = r
						u.extra["want"] = _bank_kind(r.kind)
						state = TO_NODE
					elif cargo > 0.0:
						state = TO_DROP
					else:
						if state == SEEK:
							fleet._alert(u.team_id, "collectors_idle", "Collectors idle: no resources in reach", u.pos, 45.0)
						state = WAITING
						t = 2.0
				u.extra["ht"] = snappedf(t, 0.01)
		TO_NODE:
			var r2 := _current(u, o)
			if r2 == null:
				state = SEEK
			# the drawn hull is longer than its radius: stand off far enough
			# that the bow is clear of the rock and the mining beam shows
			elif u.steer_to(r2.position, r2.radius + u.radius * (1.0 if r2.kind == NEBULA else 2.0) + 6.0):
				state = MINING
				u.extra["ck"] = r2.kind
		MINING:
			var r3 := _current(u, o)
			if r3 == null:
				state = TO_DROP if cargo >= cap * 0.5 else SEEK
				u.extra.erase("work")
			else:
				# a hold carries one kind at a time
				if cargo > 0.0 and _bank_kind(str(u.extra.get("ck", ORE))) != _bank_kind(r3.kind):
					state = TO_DROP
				else:
					u.extra["ck"] = r3.kind
					u.extra["work"] = r3.uid
					u.face(r3.position - u.pos)
					var rate: float = float(RATE.get(r3.kind, 10.0)) * float(fleet.mods(u.team())["harvest"])
					var got := r3.take(minf(rate * dt, cap - cargo))
					cargo += got
					if cargo >= cap - 0.001:
						cargo = cap
						state = TO_DROP
						u.extra.erase("work")
					elif not is_instance_valid(r3) or r3.amount <= 0.0 or r3.is_queued_for_deletion():
						o.erase("resource")
						_release(u)
						u.extra.erase("work")
						fleet._alert(u.team_id, "field_empty", "A resource node is mined out", u.pos, 30.0)
						state = SEEK
		TO_DROP:
			var d := nearest_dropoff(u)
			if d == null:
				state = WAITING
				u.extra["ht"] = 2.0
			elif u.steer_to(d.pos, d.radius * 0.75 + u.radius + 6.0):
				state = UNLOADING
				u.extra["ht"] = UNLOAD_TIME
		UNLOADING:
			var t2: float = float(u.extra.get("ht", 0.0)) - dt
			u.extra["ht"] = snappedf(t2, 0.01)
			var d2 := nearest_dropoff(u)
			if d2 == null or u.pos.distance_to(d2.pos) > d2.radius + u.radius + 40.0:
				state = TO_DROP
			elif t2 <= 0.0:
				if cargo > 0.0:
					_bank(u.team(), str(u.extra.get("ck", ORE)), cargo)
				cargo = 0.0
				state = SEEK
	u.extra["cargo"] = snappedf(cargo, 0.01)
	u.extra["haul"] = state
	return false


static func _bank_kind(kind: String) -> String:
	return NEBULA if kind == NEBULA else ORE


## The node the order names if it is still good, else a fresh pick.
func _wanted(u: SD2Unit, o: Dictionary) -> SD2Resource:
	var r := _current(u, o)
	# a collector left to itself changes between rock and gas with the
	# side's needs, each time it comes back empty
	if r != null and not o.has("kind") and float(u.extra.get("cargo", 0.0)) <= 0.0:
		var want := _auto_kind(u)
		if _bank_kind(r.kind) != want and _has_kind(u.world, want):
			_release(u)
			o.erase("resource")
			r = null
	if r != null and (int(u.extra.get("res", -1)) == r.uid or has_room(r, u.world)):
		return r
	return pick_node(u, str(o.get("kind", "")))


func _current(u: SD2Unit, o: Dictionary) -> SD2Resource:
	var r: Variant = o.get("resource")
	if r != null and is_instance_valid(r) and not (r as SD2Resource).is_queued_for_deletion() and (r as SD2Resource).amount > 0.0:
		return r
	o.erase("resource")
	# after a load the order has lost its node: find it again by uid
	if u.extra.has("res"):
		var found := _find(u.world, int(u.extra["res"]))
		if found != null and found.amount > 0.0:
			o["resource"] = found
			return found
		_release(u)
	return null
