## SD2Orders -- order types and the commands that hand them out.
##
## Built-in types (run inside SD2Unit): "move", "attack", "attack_move",
## "guard", "stop".  Modules add their own with register():
##
##   SD2Orders.register("harvest", {
##       "tick": func(unit, order, dt) -> bool,   # true = order finished
##       "end":  func(unit, order),               # optional clean-up
##       "label": "Harvest",                      # for the UI
##       "valid": func(unit, order) -> bool,      # optional: may this unit take it
##   })
##
## Everything that gives orders (player input, UI, AI, story scripts) goes
## through the static commands below so Bus.order_issued always fires.
class_name SD2Orders
extends RefCounted

static var handlers: Dictionary = {}


static func register(type: String, handler: Dictionary) -> void:
	handlers[type] = handler


static func _live(units: Array) -> Array:
	var out: Array = []
	for u in units:
		if SD2Unit.ok(u):
			out.append(u)
	return out


static func centroid(units: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for u in units:
		if SD2Unit.ok(u):
			c += u.pos
			n += 1
	return c / float(maxi(n, 1))


## Move a group; it keeps (or takes) a formation and flies at the pace of
## its slowest ship when in one.
static func move(units: Array, dest: Vector3, queued := false, formation := -1) -> void:
	var us := SD2Formation.ordered(_live(units))
	if us.is_empty():
		return
	var kind: int = formation if formation >= 0 else int(us[0].formation)
	var c := centroid(us)
	var dir := dest - c
	# formations stay level: only the compass direction of travel turns them
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 1.0:
		flat = Vector3(us[0].heading.x, 0.0, us[0].heading.z)
	var offs := SD2Formation.offsets(kind, us, flat)
	var cap := INF
	if kind != SD2Formation.NONE and us.size() > 1:
		for u in us:
			cap = minf(cap, u.max_speed)
	for i in us.size():
		var u: SD2Unit = us[i]
		if formation >= 0:
			u.formation = formation
		var o := {"type": "move", "pos": dest + offs[i]}
		if cap < INF:
			o["cap"] = cap
		if us.size() > 1 and flat.length_squared() > 1.0:
			o["face"] = flat.normalized()
		u.give_order(o, queued)
	Bus.order_issued.emit(us, {"type": "move", "pos": dest})


static func attack(units: Array, target: SD2Unit, queued := false) -> void:
	var us := _live(units)
	if us.is_empty() or not SD2Unit.ok(target):
		return
	for u in us:
		if u != target:
			u.give_order({"type": "attack", "target": target}, queued)
	Bus.order_issued.emit(us, {"type": "attack", "target": target})


static func attack_move(units: Array, dest: Vector3, queued := false) -> void:
	var us := SD2Formation.ordered(_live(units))
	if us.is_empty():
		return
	var offs := SD2Formation.offsets(int(us[0].formation), us, dest - centroid(us))
	for i in us.size():
		us[i].give_order({"type": "attack_move", "pos": dest + offs[i]}, queued)
	Bus.order_issued.emit(us, {"type": "attack_move", "pos": dest})


static func guard(units: Array, ward: SD2Unit, queued := false) -> void:
	var us := _live(units)
	if us.is_empty() or not SD2Unit.ok(ward):
		return
	for u in us:
		if u != ward:
			u.give_order({"type": "guard", "target": ward}, queued)
	Bus.order_issued.emit(us, {"type": "guard", "target": ward})


static func stop(units: Array) -> void:
	var us := _live(units)
	for u in us:
		u.clear_orders()
	Bus.order_issued.emit(us, {"type": "stop"})


## Any registered order type.  params are merged into the order.
static func custom(units: Array, type: String, params: Dictionary = {}, queued := false) -> void:
	var us := _live(units)
	var took: Array = []
	var h: Dictionary = handlers.get(type, {})
	for u in us:
		var o := params.duplicate()
		o["type"] = type
		if h.has("valid") and not bool((h["valid"] as Callable).call(u, o)):
			continue
		u.give_order(o, queued)
		took.append(u)
	if not took.is_empty():
		var shown := params.duplicate()
		shown["type"] = type
		Bus.order_issued.emit(took, shown)


static func set_stance(units: Array, stance: int) -> void:
	for u in _live(units):
		u.stance = stance


## Re-form in place around the group's centre.
static func set_formation(units: Array, kind: int) -> void:
	var us := _live(units)
	if us.is_empty():
		return
	var c := centroid(us)
	var dir := Vector3.ZERO
	for u in us:
		dir += u.heading
	move(us, c + dir.normalized() * 1.0, false, kind)
