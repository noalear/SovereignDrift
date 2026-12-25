## SD2FleetSupport -- everything in the fleet that is not a gun: docking
## and repair, salvage and capture, minelaying, drones, cloak fields,
## gravity wells, bulwark fields, webs, point-defence cover and probes.
##
## Orders registered here (give them with the helpers on SD2FleetModule,
## SD2Orders.custom, or Game.input.begin_mode):
##   dock      {target?, stay?}  fly into a dock, be repaired, launch again
##   retire    {}                dock and be scrapped for half the price
##   repair    {target}          mend a friendly hull
##   salvage   {target}          latch onto an enemy hull; enough salvagers
##                               seize it and tow it home as a prize
##   mines     {pos}             sow mines on the way to pos
##   kamikaze  {target}          strike craft ram the target
##
## Per-ship state is in unit.extra (saved with the game): docked (host
## uid), latched (target uid), towed/tow_from on a seized hull, energy and
## on for generators, cloaked, web_t/held_t/guard_t/cloak_t/reveal_t
## (world times), parent on drones and mines, life on mines.
class_name SD2FleetSupport
extends RefCounted

const DOCK_REPAIR := 0.10          # share of hull per second while docked
const RETIRE_REFUND := 0.5
const TOW_SPEED := 30.0
const AUTO_REPAIR_REACH := 450.0
const FIRE_CONTROL_RANGE := 600.0
const FIRE_CONTROL_BONUS := 1.1
const REVEAL_TIME := 3.0           # a cloaked ship that fires shows for this long
const KAMIKAZE_FACTOR := 2.5

var fleet: SD2FleetModule
var _fast_t := 0.0
var _slow_t := 0.0
var _docked: Array = []            # units inside a dock
var _towed: Array = []             # seized hulls on their way home
var _latched: Array = []           # salvagers holding a hull
var _mines: Array = []
var _wells: Array = []             # active gravity well generators
var _signals := false


func _init(module: SD2FleetModule) -> void:
	fleet = module


func register() -> void:
	SD2Orders.register("dock", {"label": "Dock", "tick": _tick_dock, "end": _end_dock,
		"valid": _valid_dock, "context": _context_dock})
	SD2Orders.register("retire", {"label": "Retire", "tick": _tick_retire, "valid": _valid_retire})
	SD2Orders.register("repair", {"label": "Repair", "tick": _tick_repair, "end": _end_work,
		"valid": _valid_repair, "context": _context_repair})
	SD2Orders.register("salvage", {"label": "Salvage", "tick": _tick_salvage, "end": _end_salvage,
		"valid": _valid_salvage, "context": _context_salvage})
	SD2Orders.register("mines", {"label": "Lay mines", "tick": _tick_mines, "valid": _valid_mines})
	SD2Orders.register("kamikaze", {"label": "Ram", "tick": _tick_kamikaze, "valid": _valid_kamikaze})
	if not _signals:
		_signals = true
		Bus.shot_fired.connect(_on_shot_fired)
		Bus.shot_hit.connect(_on_shot_hit)


func reset() -> void:
	_docked.clear()
	_towed.clear()
	_latched.clear()
	_mines.clear()
	_wells.clear()
	_fast_t = 0.0
	_slow_t = 0.0


func on_world_ready(w: SD2World) -> void:
	# rebuild the working lists from saved per-ship state
	reset()
	for u: SD2Unit in w.units:
		if u.extra.has("docked"):
			_docked.append(u)
			_show(u, false)
		if u.extra.has("towed"):
			_towed.append(u)
		if u.extra.has("latched"):
			_latched.append(u)
		if u.def_id == "mine":
			_mines.append(u)
		_init_energy(u)


func on_unit_spawned(u: SD2Unit) -> void:
	_init_energy(u)
	if u.has_ability("self_cloak"):
		u.extra["cloaked"] = true
		u.untargetable = true


func _init_energy(u: SD2Unit) -> void:
	if u.extra.has("energy"):
		return
	if u.has_ability("cloak_field"):
		u.extra["energy"] = float(SD2FleetCatalog.CLOAK["energy"])
	elif u.has_ability("gravwell"):
		u.extra["energy"] = float(SD2FleetCatalog.GRAVWELL["energy"])


func on_unit_destroyed(u: SD2Unit, _killer: Variant) -> void:
	var w := u.world
	if w == null:
		return
	# whatever was docked inside is thrown clear, hurt
	if u.has_ability("dock"):
		for d: SD2Unit in _docked.duplicate():
			if SD2Unit.ok(d) and int(d.extra.get("docked", -1)) == u.uid:
				_launch(d, u)
				d.clear_orders()
				d.take_damage(d.max_hp * 0.4, null)
	# drones die with their tender
	if u.has_ability("drones"):
		for d2: SD2Unit in w.units_of(u.team_id).duplicate():
			if SD2Unit.ok(d2) and d2.def_id == "drone" and int(d2.extra.get("parent", -1)) == u.uid:
				d2.die(null)
	if u.extra.has("latched"):
		_unlatch(u)
	_docked.erase(u)
	_towed.erase(u)
	_latched.erase(u)
	_mines.erase(u)
	_wells.erase(u)


# ====================================================================
# The tick
# ====================================================================

func tick(w: SD2World, dt: float) -> void:
	_tick_docked(w, dt)
	_tick_tow(w, dt)
	_fast_t += dt
	if _fast_t >= 0.25:
		_fast(w, _fast_t)
		_fast_t = 0.0
	_slow_t += dt
	if _slow_t >= 1.0:
		_slow(w, _slow_t)
		_slow_t = 0.0


## Four times a second: fields, stealth, snares, point-defence cover, mines.
func _fast(w: SD2World, dt: float) -> void:
	var now := w.time
	var horizon := now + 0.6
	var detectors: Array = []
	var cloaks: Array = []
	var guards: Array = []
	var controls: Array = []
	_wells.clear()
	for u: SD2Unit in w.units:
		var ab: Array = u.def["abilities"]
		if ab.is_empty():
			continue
		if ab.has("detector"):
			detectors.append(u)
		if ab.has("cloak_field") or ab.has("gravwell"):
			_tick_generator(u, dt)
			if bool(u.extra.get("on", false)):
				if ab.has("cloak_field"):
					cloaks.append(u)
				else:
					_wells.append(u)
		if ab.has("guard_field"):
			guards.append(u)
		if (u.klass == "mothership" or u.def_id == "carrier") and fleet.has_flag(u.team(), "fire_control"):
			controls.append(u)
	var cloak_r: float = SD2FleetCatalog.CLOAK["radius"]
	for g: SD2Unit in cloaks:
		for f: SD2Unit in w.units_of(g.team_id):
			if f.pos.distance_squared_to(g.pos) <= cloak_r * cloak_r:
				f.extra["cloak_t"] = horizon
	var well_r: float = SD2FleetCatalog.GRAVWELL["radius"]
	for g2: SD2Unit in _wells:
		for e: SD2Unit in w.enemies_of(g2.team_id):
			if (e.klass == "fighter" or e.klass == "corvette") and e.pos.distance_squared_to(g2.pos) <= well_r * well_r:
				e.extra["held_t"] = horizon
	var guard_r: float = SD2FleetCatalog.GUARD_FIELD["radius"]
	for g3: SD2Unit in guards:
		for f2: SD2Unit in w.units_of(g3.team_id):
			if f2.pos.distance_squared_to(g3.pos) <= guard_r * guard_r:
				f2.extra["guard_t"] = horizon
	for u: SD2Unit in w.units:
		var ex := u.extra
		# speed: webs and wells
		var base: float = u.def["speed"]
		if base > 0.0:
			var want := base * float(ex.get("jit", 1.0)) * speed_factor(u)
			if absf(u.max_speed - want) > 0.01:
				u.max_speed = want
		# fire control
		var fc := false
		for c: SD2Unit in controls:
			if c.team_id == u.team_id and c != u and c.pos.distance_squared_to(u.pos) <= FIRE_CONTROL_RANGE * FIRE_CONTROL_RANGE:
				fc = true
				break
		if fc != ex.has("fc"):
			if fc:
				ex["fc"] = true
				u.damage_mult *= FIRE_CONTROL_BONUS
			else:
				ex.erase("fc")
				u.damage_mult /= FIRE_CONTROL_BONUS
		# stealth
		var is_mine := u.def_id == "mine"
		var cloaked := (u.has_ability("self_cloak") or float(ex.get("cloak_t", -1.0)) > now) \
			and float(ex.get("reveal_t", -1.0)) <= now
		if cloaked != ex.has("cloaked"):
			if cloaked:
				ex["cloaked"] = true
			else:
				ex.erase("cloaked")
		var hidden := ex.has("docked")
		if not hidden and (cloaked or is_mine):
			hidden = true
			for d: SD2Unit in detectors:
				if not w.hostile(d.team_id, u.team_id):
					continue
				var r: float = SD2FleetCatalog.DETECT_RANGE.get(d.def_id, 300.0)
				if d.pos.distance_squared_to(u.pos) <= r * r:
					hidden = false
					break
		if u.untargetable != hidden:
			u.untargetable = hidden
	_intercept_torpedoes(w)
	_tick_mine_field(w)


## Once a second: drones, auto-repair, probes.
func _slow(w: SD2World, dt: float) -> void:
	for u: SD2Unit in w.units.duplicate():
		if not SD2Unit.ok(u) or u.frozen:
			continue
		var ab: Array = u.def["abilities"]
		if ab.is_empty():
			continue
		if ab.has("drones"):
			_tick_drones(u, dt)
		elif ab.has("drone"):
			_tick_drone(u)
		if ab.has("repair") and u.orders.is_empty() and u.stance != SD2Unit.Stance.PASSIVE:
			_auto_repair(u)
		if ab.has("one_way"):
			if u.order_type() == "move":
				u.extra["moved"] = true
			elif u.extra.has("moved") and u.orders.is_empty() and not u.extra.has("spent"):
				u.extra["spent"] = true


## How much of its top speed a ship has right now.
func speed_factor(u: SD2Unit) -> float:
	var f := 1.0
	var now: float = u.world.time
	if float(u.extra.get("held_t", -1.0)) > now:
		f *= float(SD2FleetCatalog.GRAVWELL["hold"])
	if float(u.extra.get("web_t", -1.0)) > now:
		f *= SD2FleetCatalog.WEB_SLOW
	if u.extra.has("spent"):
		f = 0.0
	return f


func _show(u: SD2Unit, on: bool) -> void:
	if u.model != null and is_instance_valid(u.model):
		u.model.visible = on


# ====================================================================
# Docking and retiring
# ====================================================================

static func can_dock(u: SD2Unit) -> bool:
	if u.def_id == "drone" or u.def_id == "mine":
		return false
	return u.klass == "fighter" or u.klass == "corvette" or u.has_ability("harvest")


func docked_count(host: SD2Unit) -> int:
	var n := 0
	for d: SD2Unit in _docked:
		if SD2Unit.ok(d) and int(d.extra.get("docked", -1)) == host.uid:
			n += 1
	return n


## The nearest friendly dock with room.
func nearest_dock(u: SD2Unit) -> SD2Unit:
	var best: SD2Unit = null
	var bd := INF
	for h: SD2Unit in u.world.units_of(u.team_id):
		if h != u and h.alive and h.has_ability("dock") and not h.extra.has("towed") and not h.in_hyperspace:
			if docked_count(h) >= int(h.def.get("hold", 0)):
				continue
			var d := u.pos.distance_squared_to(h.pos)
			if d < bd:
				bd = d
				best = h
	return best


func order_dock(units: Array, host: SD2Unit, stay: bool) -> void:
	var params := {"stay": stay}
	if SD2Unit.ok(host):
		params["target"] = host
	SD2Orders.custom(units, "dock", params)


func _valid_dock(u: SD2Unit, _o: Dictionary) -> bool:
	return can_dock(u)


func _context_dock(units: Array, hit: Dictionary) -> bool:
	var tu: Variant = hit.get("unit")
	if tu == null or not SD2Unit.ok(tu):
		return false
	var host: SD2Unit = tu
	if not host.has_ability("dock"):
		return false
	var hurt: Array = []
	var rest: Array = []
	for u: SD2Unit in units:
		if u.team_id != host.team_id:
			return false
		if u != host and can_dock(u) and u.hp < u.max_hp * 0.98:
			hurt.append(u)
		elif u != host:
			rest.append(u)
	if hurt.is_empty():
		return false
	SD2Orders.custom(hurt, "dock", {"target": host}, bool(hit.get("queued", false)))
	if not rest.is_empty():
		SD2Orders.guard(rest, host, bool(hit.get("queued", false)))
	return true


func _dock_host(u: SD2Unit, o: Dictionary) -> SD2Unit:
	var h: Variant = o.get("target")
	if h != null and SD2Unit.ok(h) and (h as SD2Unit).has_ability("dock") \
			and not u.world.hostile(u.team_id, (h as SD2Unit).team_id):
		return h
	var found := nearest_dock(u)
	if found != null:
		o["target"] = found
	return found


func _tick_dock(u: SD2Unit, o: Dictionary, _dt: float) -> bool:
	var host := _dock_host(u, o)
	if host == null:
		return true
	if u.steer_to(host.pos, host.radius * 0.6 + u.radius + 5.0) or u.pos.distance_to(host.pos) < host.radius + u.radius + 6.0:
		if docked_count(host) < int(host.def.get("hold", 0)):
			_dock(u, host)
	return false


func _dock(u: SD2Unit, host: SD2Unit) -> void:
	u.extra["docked"] = host.uid
	u.frozen = true
	u.untargetable = true
	u.speed = 0.0
	u.vel = Vector3.ZERO
	u.target = null
	_show(u, false)
	if not _docked.has(u):
		_docked.append(u)
	Bus.unit_docked.emit(u, host)


func _launch(u: SD2Unit, host: SD2Unit) -> void:
	if not u.extra.has("docked"):
		return
	u.extra.erase("docked")
	u.frozen = false
	u.untargetable = false
	_docked.erase(u)
	_show(u, true)
	if host != null and is_instance_valid(host):
		var side := host.heading.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized() * (1.0 if u.uid % 2 == 0 else -1.0)
		u.pos = host.pos + side * (host.radius + u.radius * 2.0 + 4.0) + Vector3(0.0, randf_range(-8.0, 8.0), randf_range(-12.0, 12.0))
		u.position = u.pos
		u.heading = side
		u.speed = minf(u.max_speed, 30.0)
		Bus.unit_launched.emit(u, host)


func _end_dock(u: SD2Unit, _o: Dictionary) -> void:
	# any other order (or stop) launches a docked ship
	if u.extra.has("docked") and u.alive:
		_launch(u, u.world.unit(int(u.extra["docked"])))


func _tick_docked(w: SD2World, dt: float) -> void:
	if _docked.is_empty():
		return
	for u: SD2Unit in _docked.duplicate():
		if not SD2Unit.ok(u):
			_docked.erase(u)
			continue
		var host := w.unit(int(u.extra.get("docked", -1)))
		if host == null:
			_launch(u, null)
			u.clear_orders()
			continue
		u.pos = host.pos
		u.position = host.pos
		if u.hp < u.max_hp:
			u.heal(u.max_hp * DOCK_REPAIR * dt)
		var mx: float = u.def.get("shield", 0.0)
		if mx > 0.0:
			u.extra["sh"] = mx
		var o := u.current_order()
		if u.hp >= u.max_hp - 0.01 and not bool(o.get("stay", false)):
			_launch(u, host)
			u.finish_order()


func _valid_retire(u: SD2Unit, _o: Dictionary) -> bool:
	return u.klass != "mothership" and u.def_id != "mine" and u.def_id != "drone"


func _tick_retire(u: SD2Unit, o: Dictionary, _dt: float) -> bool:
	var host := _dock_host(u, o)
	if host == null:
		# no dock left: any builder will do
		host = u.world.mothership(u.team_id)
		if host == null:
			return true
	if u.steer_to(host.pos, host.radius * 0.7 + u.radius + 6.0) or u.pos.distance_to(host.pos) < host.radius + u.radius + 6.0:
		var team := u.team()
		team.add_ru(float(u.def["cost"]) * RETIRE_REFUND)
		fleet.economy.add_exotics(team, float(u.def.get("exotics", 0.0)) * RETIRE_REFUND)
		u.extra["retired"] = true
		u.die(null)
		team.stats["lost"] = maxi(0, int(team.stats.get("lost", 1)) - 1)
		return true
	return false


# ====================================================================
# Repair
# ====================================================================

func _valid_repair(u: SD2Unit, o: Dictionary) -> bool:
	return u.has_ability("repair") and float(u.def.get("repair_rate", 0.0)) > 0.0 and o.get("target") != u


func _context_repair(units: Array, hit: Dictionary) -> bool:
	var tu: Variant = hit.get("unit")
	if tu == null or not SD2Unit.ok(tu):
		return false
	var t: SD2Unit = tu
	if t.hp >= t.max_hp * 0.995:
		return false
	var menders: Array = []
	var rest: Array = []
	for u: SD2Unit in units:
		if u.world.hostile(u.team_id, t.team_id):
			return false
		if u != t and _valid_repair(u, {}):
			menders.append(u)
		elif u != t:
			rest.append(u)
	if menders.is_empty():
		return false
	var queued: bool = hit.get("queued", false)
	SD2Orders.custom(menders, "repair", {"target": t}, queued)
	if not rest.is_empty():
		SD2Orders.guard(rest, t, queued)
	return true


func _end_work(u: SD2Unit, _o: Dictionary) -> void:
	u.extra.erase("work")


func _tick_repair(u: SD2Unit, o: Dictionary, dt: float) -> bool:
	var tv: Variant = o.get("target")
	if tv == null or not SD2Unit.ok(tv):
		return true
	var t: SD2Unit = tv
	if u.world.hostile(u.team_id, t.team_id) or t.hp >= t.max_hp - 0.5 or t.extra.has("docked"):
		return true
	var reach: float = float(u.def.get("repair_range", 100.0)) + t.radius
	var d := u.pos.distance_to(t.pos)
	if d > reach:
		u.steer_to(t.pos, reach * 0.8)
		u.extra.erase("work")
	else:
		u.face(t.pos - u.pos)
		t.heal(float(u.def.get("repair_rate", 0.0)) * dt)
		u.extra["work"] = t.uid
	return false


func _auto_repair(u: SD2Unit) -> void:
	var best: SD2Unit = null
	var worst := 0.97
	for f: SD2Unit in u.world.units_of(u.team_id):
		if f == u or not f.alive or f.extra.has("docked") or f.in_hyperspace or f.def_id == "mine":
			continue
		var frac := f.hp / f.max_hp
		if frac < worst and u.pos.distance_squared_to(f.pos) <= AUTO_REPAIR_REACH * AUTO_REPAIR_REACH:
			worst = frac
			best = f
	if best != null:
		u.give_order({"type": "repair", "target": best})


# ====================================================================
# Salvage and capture
# ====================================================================

## Salvagers needed to seize a hull; 0 = it can not be taken.
static func salvage_need(t: SD2Unit) -> int:
	if t.in_hyperspace or t.extra.has("docked") or t.def_id == "mine":
		return 0
	match t.klass:
		"frigate":
			return 2
		"capital":
			if t.def_id == "dreadnought":
				return 5
			return 3 if float(t.def.get("cost", 0.0)) < 2000.0 else 4
		"platform":
			return 1
		"utility":
			return 1 if t.radius >= 6.0 else 0
	return 0


func _valid_salvage(u: SD2Unit, _o: Dictionary) -> bool:
	return u.has_ability("salvage")


func _context_salvage(units: Array, hit: Dictionary) -> bool:
	var tu: Variant = hit.get("unit")
	if tu == null or not SD2Unit.ok(tu):
		return false
	var t: SD2Unit = tu
	var takers: Array = []
	var rest: Array = []
	for u: SD2Unit in units:
		if not u.world.hostile(u.team_id, t.team_id):
			return false
		if u.has_ability("salvage"):
			takers.append(u)
		else:
			rest.append(u)
	if takers.is_empty() or salvage_need(t) <= 0:
		return false
	var queued: bool = hit.get("queued", false)
	SD2Orders.custom(takers, "salvage", {"target": t}, queued)
	if not rest.is_empty():
		SD2Orders.attack(rest, t, queued)
	return true


func _latchers(t: SD2Unit) -> Array:
	var out: Array = []
	for s: SD2Unit in _latched:
		if SD2Unit.ok(s) and int(s.extra.get("latched", -1)) == t.uid:
			out.append(s)
	return out


func _tick_salvage(u: SD2Unit, o: Dictionary, _dt: float) -> bool:
	var tv: Variant = o.get("target")
	if tv == null or not SD2Unit.ok(tv):
		return true
	var t: SD2Unit = tv
	if u.extra.has("latched"):
		return false
	if not u.world.hostile(u.team_id, t.team_id) or salvage_need(t) <= 0 or t.untargetable:
		return true
	if u.steer_to(t.pos, t.radius * 0.75 + u.radius + 2.0, u.max_speed):
		_latch(u, t)
	return false


func _latch(u: SD2Unit, t: SD2Unit) -> void:
	var off := u.pos - t.pos
	u.extra["latched"] = t.uid
	u.extra["lo"] = [snappedf(off.x, 0.1), snappedf(off.y, 0.1), snappedf(off.z, 0.1)]
	u.frozen = true
	u.speed = 0.0
	u.extra["work"] = t.uid
	if not _latched.has(u):
		_latched.append(u)
	var on := _latchers(t)
	var need := salvage_need(t)
	fleet.capture_progress.emit(t, on.size(), need)
	if on.size() >= need and not t.extra.has("towed"):
		_seize(t, u.team_id)


func _unlatch(u: SD2Unit) -> void:
	u.extra.erase("latched")
	u.extra.erase("lo")
	u.extra.erase("work")
	u.frozen = false
	_latched.erase(u)


func _end_salvage(u: SD2Unit, _o: Dictionary) -> void:
	if u.extra.has("latched"):
		_unlatch(u)


## Enough salvagers are on: the hull changes hands and is towed home.  It
## stays helpless until it reaches a dock; kill the salvagers and it goes
## back to the side it was taken from.
func _seize(t: SD2Unit, team_id: int) -> void:
	var w := t.world
	var old := t.team_id
	var name: String = t.def["name"]
	t.extra["tow_from"] = old
	t.extra["towed"] = true
	t.extra["race"] = fleet.race_of(t)
	w.set_unit_team(t, team_id)
	t.frozen = true
	t.speed = 0.0
	if not _towed.has(t):
		_towed.append(t)
	fleet._alert(team_id, "capture", "%s seized: towing it home" % name, t.pos, 0.0)
	fleet._alert(old, "capture_lost", "%s has been boarded!" % name, t.pos, 0.0)


func _tick_tow(w: SD2World, dt: float) -> void:
	# salvagers ride the hull they hold
	for s: SD2Unit in _latched.duplicate():
		if not SD2Unit.ok(s):
			_latched.erase(s)
			continue
		var t := w.unit(int(s.extra.get("latched", -1)))
		if t == null or s.order_type() != "salvage":
			_unlatch(s)
			if s.order_type() == "salvage":
				s.finish_order()
			continue
		var lo: Array = s.extra.get("lo", [0.0, 0.0, 0.0])
		s.pos = t.pos + Vector3(lo[0], lo[1], lo[2])
		s.position = s.pos
	for t2: SD2Unit in _towed.duplicate():
		if not SD2Unit.ok(t2) or not t2.extra.has("towed"):
			_towed.erase(t2)
			continue
		var crew := _latchers(t2)
		if crew.size() < salvage_need(t2):
			_tow_broken(t2, crew)
			continue
		var home: SD2Unit = null
		var bd := INF
		for h: SD2Unit in w.units_of(t2.team_id):
			if h != t2 and h.alive and (h.has_ability("dock") or h.has_ability("dropoff")) and not h.extra.has("towed"):
				var d := t2.pos.distance_squared_to(h.pos)
				if d < bd:
					bd = d
					home = h
		if home == null:
			continue
		var to := home.pos - t2.pos
		var dist := to.length()
		if dist <= home.radius + t2.radius + 20.0:
			_prize_home(t2, crew, home)
			continue
		var dir := to / dist
		t2.pos += dir * TOW_SPEED * dt
		t2.position = t2.pos
		t2.heading = t2.heading.slerp(dir, minf(1.0, dt * 0.6)).normalized()
		t2.basis = SD2Formation.facing_basis(t2.heading)
		t2.vel = dir * TOW_SPEED


func _tow_broken(t: SD2Unit, crew: Array) -> void:
	var w := t.world
	var back: int = t.extra.get("tow_from", -1)
	t.extra.erase("towed")
	t.extra.erase("tow_from")
	_towed.erase(t)
	t.frozen = false
	t.vel = Vector3.ZERO
	for s: SD2Unit in crew:
		_unlatch(s)
		s.clear_orders()
	if back >= 0 and back < w.teams.size() and not w.teams[back].defeated:
		var mine := t.team_id
		w.set_unit_team(t, back)
		if w.teams[back].race == str(t.extra.get("race", "")):
			t.extra.erase("race")
			fleet.apply_def(t, false)
		fleet._alert(mine, "capture_lost", "Tow broken: the prize got away", t.pos, 0.0)


func _prize_home(t: SD2Unit, crew: Array, home: SD2Unit) -> void:
	t.extra.erase("towed")
	t.extra.erase("tow_from")
	_towed.erase(t)
	t.frozen = false
	t.vel = Vector3.ZERO
	for s: SD2Unit in crew:
		_unlatch(s)
		s.clear_orders()
	var team := t.team()
	team.stats["captured"] = int(team.stats.get("captured", 0)) + 1
	var out := home.pos + home.heading * (home.radius + t.radius + 60.0)
	t.give_order({"type": "move", "pos": out})
	if t.has_ability("harvest"):
		t.give_order({"type": "harvest"}, true)
	fleet._alert(t.team_id, "capture", "Prize secured: %s" % t.def["name"], t.pos, 0.0)


# ====================================================================
# Mines, ramming, drones
# ====================================================================

func _valid_mines(u: SD2Unit, _o: Dictionary) -> bool:
	return u.has_ability("mines")


func _tick_mines(u: SD2Unit, o: Dictionary, dt: float) -> bool:
	var dest: Vector3 = o.get("pos", u.pos)
	var t: float = float(u.extra.get("mine_t", 0.0)) - dt
	if t <= 0.0:
		t = float(SD2FleetCatalog.MINE["interval"])
		var live := 0
		for m: SD2Unit in _mines:
			if SD2Unit.ok(m) and int(m.extra.get("parent", -1)) == u.uid:
				live += 1
		if live < int(SD2FleetCatalog.MINE["max"]):
			var m2 := u.world.spawn_unit("mine", u.team_id, u.pos - u.heading * (u.radius + 3.0), u.heading)
			if m2 != null:
				m2.extra["parent"] = u.uid
				m2.extra["life"] = snappedf(u.world.time + float(SD2FleetCatalog.MINE["life"]), 0.1)
				m2.untargetable = true
				m2.stance = SD2Unit.Stance.PASSIVE
				_mines.append(m2)
	u.extra["mine_t"] = snappedf(t, 0.01)
	return u.steer_to(dest)


func _tick_mine_field(w: SD2World) -> void:
	if _mines.is_empty():
		return
	var trig: float = SD2FleetCatalog.MINE["trigger"]
	var blast: float = SD2FleetCatalog.MINE["blast"]
	var dmg: float = SD2FleetCatalog.MINE["damage"]
	for m: SD2Unit in _mines.duplicate():
		if not SD2Unit.ok(m):
			_mines.erase(m)
			continue
		if w.time > float(m.extra.get("life", INF)):
			m.extra["retired"] = true
			_mines.erase(m)
			m.die(null)
			continue
		var tripped := false
		for e: SD2Unit in w.enemies_of(m.team_id):
			if e.in_hyperspace or e.extra.has("docked") or e.def_id == "mine":
				continue
			var r := trig + e.radius
			if m.pos.distance_squared_to(e.pos) <= r * r:
				tripped = true
				break
		if not tripped:
			continue
		var at := m.pos
		var team := m.team_id
		_mines.erase(m)
		m.extra["retired"] = true
		m.die(null)
		fleet.mine_exploded.emit(at, blast)
		for e2: SD2Unit in w.enemies_of(team).duplicate():
			if not SD2Unit.ok(e2) or e2.in_hyperspace or e2.extra.has("docked"):
				continue
			var d := at.distance_to(e2.pos) - e2.radius
			if d <= blast:
				fleet.raw_hit = true
				e2.take_damage(dmg * (1.0 - 0.5 * clampf(d / blast, 0.0, 1.0)), null)
				fleet.raw_hit = false


func _valid_kamikaze(u: SD2Unit, _o: Dictionary) -> bool:
	return (u.klass == "fighter" or u.klass == "corvette") and u.def_id != "drone"


func _tick_kamikaze(u: SD2Unit, o: Dictionary, _dt: float) -> bool:
	var tv: Variant = o.get("target")
	if tv == null or not SD2Unit.ok(tv):
		return true
	var t: SD2Unit = tv
	if t.untargetable or t.in_hyperspace:
		return true
	u.steer_to(t.pos + t.vel * 0.2, 0.0, u.max_speed)
	if u.pos.distance_to(t.pos) <= t.radius * 0.8 + u.radius + 3.0:
		fleet.raw_hit = true
		t.take_damage(u.max_hp * KAMIKAZE_FACTOR + 40.0, u)
		fleet.raw_hit = false
		u.die(null)
		return true
	return false


func _tick_drones(host: SD2Unit, dt: float) -> void:
	var w := host.world
	var live := 0
	for d: SD2Unit in w.units_of(host.team_id):
		if d.def_id == "drone" and int(d.extra.get("parent", -1)) == host.uid:
			live += 1
	var cfg: Dictionary = SD2FleetCatalog.DRONES
	if live >= int(cfg["max"]):
		host.extra["drone_t"] = 0.0
		return
	var made := int(host.extra.get("drones_made", 0))
	var wait: float = 2.0 if made < int(cfg["max"]) else float(cfg["regrow"])
	var t: float = float(host.extra.get("drone_t", 0.0)) + dt
	if t >= wait:
		t = 0.0
		var a := randf() * TAU
		var at := host.pos + Vector3(cos(a), 0.3, sin(a)) * (host.radius + 6.0)
		var dr := w.spawn_unit("drone", host.team_id, at, host.heading)
		if dr != null:
			dr.extra["parent"] = host.uid
			dr.give_order({"type": "guard", "target": host})
			host.extra["drones_made"] = made + 1
	host.extra["drone_t"] = snappedf(t, 0.01)


func _tick_drone(d: SD2Unit) -> void:
	var host := d.world.unit(int(d.extra.get("parent", -1)))
	if host == null:
		d.die(null)
		return
	var leash: float = SD2FleetCatalog.DRONES["leash"]
	if d.orders.is_empty() or d.pos.distance_to(host.pos) > leash:
		d.give_order({"type": "guard", "target": host})


# ====================================================================
# Generators: cloak fields and gravity wells
# ====================================================================

## Switches cloak and gravity well generators on or off.
func set_ability(units: Array, on: bool) -> void:
	for u: SD2Unit in units:
		if not SD2Unit.ok(u):
			continue
		var kind := ""
		if u.has_ability("cloak_field"):
			kind = "cloak"
		elif u.has_ability("gravwell"):
			kind = "gravwell"
		if kind == "":
			continue
		var want := on and float(u.extra.get("energy", 0.0)) > 10.0
		if want != bool(u.extra.get("on", false)):
			u.extra["on"] = want
			fleet.ability_toggled.emit(u, kind, want)


func _tick_generator(u: SD2Unit, dt: float) -> void:
	var cfg: Dictionary = SD2FleetCatalog.CLOAK if u.has_ability("cloak_field") else SD2FleetCatalog.GRAVWELL
	var e: float = u.extra.get("energy", float(cfg["energy"]))
	if bool(u.extra.get("on", false)):
		e -= float(cfg["drain"]) * dt
		if e <= 0.0:
			e = 0.0
			u.extra["on"] = false
			fleet.ability_toggled.emit(u, "cloak" if u.has_ability("cloak_field") else "gravwell", false)
	else:
		e = minf(float(cfg["energy"]), e + float(cfg["regen"]) * dt)
	u.extra["energy"] = snappedf(e, 0.01)


## True when a point lies inside a working gravity well hostile to a side.
func in_enemy_well(pos: Vector3, team_id: int) -> bool:
	var r: float = SD2FleetCatalog.GRAVWELL["radius"]
	for g: SD2Unit in _wells:
		if SD2Unit.ok(g) and g.world.hostile(g.team_id, team_id) and g.pos.distance_squared_to(pos) <= r * r:
			return true
	return false


# ====================================================================
# Shots: cloak reveal, webs, point defence
# ====================================================================

func _on_shot_fired(_weapon: Dictionary, from: Variant, _a: Vector3, _t: Variant, _b: Vector3) -> void:
	if from != null and SD2Unit.ok(from) and (from as SD2Unit).extra.has("cloaked"):
		(from as SD2Unit).extra["reveal_t"] = snappedf((from as SD2Unit).world.time + REVEAL_TIME, 0.01)


func _on_shot_hit(weapon: Dictionary, _pos: Vector3, target: Variant) -> void:
	if weapon.get("id", "") != "web" or target == null or not SD2Unit.ok(target):
		return
	var t: SD2Unit = target
	if t.klass in ["fighter", "corvette", "frigate", "utility", "platform"]:
		t.extra["web_t"] = snappedf(t.world.time + SD2FleetCatalog.WEB_TIME, 0.01)


func _intercept_torpedoes(w: SD2World) -> void:
	var cover: float = SD2FleetCatalog.PD_COVER
	for s: Dictionary in w.shots.list:
		var wd: Dictionary = s["w"]
		if wd.get("id", "") != "torpedo" or s.has("pd"):
			continue
		var tv: Variant = s["t"]
		if tv == null or not SD2Unit.ok(tv):
			continue
		var t: SD2Unit = tv
		var p: Vector3 = s["p"]
		if p.distance_to(t.pos) > cover + t.radius:
			continue
		s["pd"] = true
		var mounts := 0
		var each: float = SD2FleetCatalog.PD_INTERCEPT
		var team := w.team(t.team_id)
		if fleet.has_flag(team, "pd_tracking"):
			each *= 1.5
		if fleet.has_flag(team, "pd_tracking_2"):
			each *= 1.25
		for d: SD2Unit in w.units_of(t.team_id):
			if d.frozen or d.pos.distance_squared_to(t.pos) > (cover + t.radius) * (cover + t.radius):
				continue
			for wm: Dictionary in d.weapons:
				if wm["d"].get("id", "") == "pdc":
					mounts += 1
		if mounts <= 0:
			continue
		var chance := minf(SD2FleetCatalog.PD_INTERCEPT_MAX, 1.0 - pow(1.0 - minf(each, 0.9), float(mounts)))
		if randf() < chance:
			s["life"] = 0.0
			fleet.torpedo_intercepted.emit(p)
