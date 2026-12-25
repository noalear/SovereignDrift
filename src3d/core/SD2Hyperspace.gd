## Hyperspace jumps: big ships line up, charge, vanish and come out across
## the map.  An order type ("hyperspace") registered through SD2Orders, so
## it also shows how modules add their own orders.
##
## A unit can jump when its def lists the ability "hyperspace".  A jump
## costs RU (def "jump_cost", default 8% of the ship's cost, scaled by
## distance), needs MIN_DIST of travel and has a cooldown.  Modules can
## veto jumps (gravity wells, story locks) with Game.jump_filters:
##   func(unit, dest) -> String   ("" = allowed, else the reason)
##
## Signals for effects and sound: Bus.hyperspace_charge(unit, dest),
## Bus.hyperspace_out(unit, from_pos, dest), Bus.hyperspace_in(unit, pos),
## Bus.hyperspace_aborted(unit).
class_name SD2Hyperspace
extends RefCounted

const MIN_DIST := 700.0
const ALIGN_TIME := 6.0          # give up lining up after this
const CHARGE_TIME := 3.5
const TRANSIT_BASE := 2.0
const TRANSIT_PER_UNIT := 1.0 / 2500.0
const COOLDOWN := 30.0


static func install() -> void:
	SD2Orders.register("hyperspace", {
		"label": "Hyperspace",
		"valid": func(u, o): return can_jump(u, o.get("pos", u.pos)) == "",
		"tick": _tick,
		"end": _end,
	})


static func cost(u: SD2Unit, dest: Vector3) -> float:
	var base: float = u.def.get("jump_cost", float(u.def["cost"]) * 0.08 + 10.0)
	return ceilf(base * (0.6 + u.pos.distance_to(dest) / 4000.0))


static func cooldown_left(u: SD2Unit) -> float:
	return maxf(0.0, float(u.extra.get("jump_ready", 0.0)) - u.world.time)


## "" when the unit may jump there, else a short reason.
static func can_jump(u: SD2Unit, dest: Vector3) -> String:
	if not SD2Unit.ok(u) or not u.has_ability("hyperspace"):
		return "No hyperspace drive"
	if u.in_hyperspace:
		return "Already in hyperspace"
	if cooldown_left(u) > 0.0:
		return "Drive recharging (%d s)" % int(ceil(cooldown_left(u)))
	if u.pos.distance_to(dest) < MIN_DIST:
		return "Too close for a jump"
	if dest.length() > u.world.bounds * 1.25:
		return "Beyond the map"
	for f in Game.jump_filters:
		var why := str((f as Callable).call(u, dest))
		if why != "":
			return why
	return ""


## Order a group to jump; they arrive in formation.  Returns how many went.
static func jump(units: Array, dest: Vector3, queued := false) -> int:
	var can: Array = []
	var why := ""
	for u in units:
		if not SD2Unit.ok(u):
			continue
		var r := can_jump(u, dest)
		if r == "":
			can.append(u)
		elif why == "" or r != "No hyperspace drive":
			why = r
	if can.is_empty():
		if why != "" and not units.is_empty() and SD2Unit.ok(units[0]) and units[0].team_id == Game.player_team_id:
			Bus.notify.emit(why, "warn", null)
		return 0
	var us := SD2Formation.ordered(can)
	var c := SD2Orders.centroid(us)
	var flat := Vector3(dest.x - c.x, 0.0, dest.z - c.z)
	var offs := SD2Formation.offsets(int(us[0].formation), us, flat)
	for i in us.size():
		us[i].give_order({"type": "hyperspace", "pos": dest + offs[i], "phase": 0, "t": 0.0}, queued)
	Bus.order_issued.emit(us, {"type": "hyperspace", "pos": dest})
	return us.size()


static func _tick(u: SD2Unit, o: Dictionary, dt: float) -> bool:
	var dest: Vector3 = o["pos"]
	var phase := int(o.get("phase", 0))
	o["t"] = float(o.get("t", 0.0)) + dt
	match phase:
		0:
			# line up on the exit vector and come to rest
			var dir := (dest - u.pos).normalized()
			u.face(dir)
			if (u.heading.dot(dir) > 0.985 and u.speed < 6.0) or float(o["t"]) > ALIGN_TIME:
				var price := cost(u, dest)
				var t := u.team()
				if not t.can_afford(price):
					if u.team_id == Game.player_team_id:
						Bus.notify.emit("Not enough resources to jump (%d RU)" % int(price), "warn", null)
					return true
				t.add_ru(-price)
				o["paid"] = price
				o["phase"] = 1
				o["t"] = 0.0
				Bus.hyperspace_charge.emit(u, dest)
		1:
			u.face((dest - u.pos).normalized())
			if float(o["t"]) >= CHARGE_TIME:
				var from := u.pos
				o["from_pos"] = from
				o["phase"] = 2
				o["t"] = 0.0
				o["transit"] = TRANSIT_BASE + from.distance_to(dest) * TRANSIT_PER_UNIT
				u.in_hyperspace = true
				u.visible = false
				u.seen = false
				u.speed = 0.0
				u.vel = Vector3.ZERO
				u.pos = dest
				u.position = dest
				Bus.hyperspace_out.emit(u, from, dest)
		2:
			if float(o["t"]) >= float(o.get("transit", TRANSIT_BASE)):
				u.in_hyperspace = false
				u.extra["jump_ready"] = u.world.time + COOLDOWN
				o["phase"] = 3
				u.speed = minf(u.max_speed, 12.0)
				u.world._update_visibility()
				Bus.hyperspace_in.emit(u, u.pos)
				return true
	return false


static func _end(u: SD2Unit, o: Dictionary) -> void:
	var phase := int(o.get("phase", 0))
	if phase == 1:
		# cancelled while charging: money back
		u.team().add_ru(float(o.get("paid", 0.0)))
		Bus.hyperspace_aborted.emit(u)
	elif phase == 2:
		# cannot be recalled mid-jump: the order is put back by give_order's guard
		u.in_hyperspace = false
		u.extra["jump_ready"] = u.world.time + COOLDOWN
		Bus.hyperspace_in.emit(u, u.pos)
