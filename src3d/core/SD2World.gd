## SD2World -- one match: teams, units, resources, shots and the sim clock.
##
## The world steps itself from _physics_process (30 Hz).  Tests set
## auto_step = false and call step(dt) themselves.
class_name SD2World
extends Node3D

const CELL := 80.0

var teams: Array = []                 # of SD2Team, index == id
var units: Array = []                 # of SD2Unit, alive only
var by_uid: Dictionary = {}
var resources: Array = []             # of SD2Resource
var time := 0.0
var auto_step := true
var paused := false
## Soft edge of the map (camera and AI stay inside).
var bounds := 5000.0
var scenario: SD2Scenario
var shots: SD2Shots
var units_root: Node3D
var resources_root: Node3D
var rng := RandomNumberGenerator.new()
var next_uid := 1
var ended := false
## Free space for modules; saved with the game.
var data: Dictionary = {}

var _grid: Dictionary = {}
var _big: Array = []                  # hulls worth steering around
var _by_team: Array = []              # team id -> Array of units
var _enemies: Array = []              # team id -> Array of hostile units
var _vis_t := 0.0
var _end_t := 0.0
var _income_t := 0.0


func _init() -> void:
	name = "World"
	units_root = Node3D.new()
	units_root.name = "Units"
	add_child(units_root)
	resources_root = Node3D.new()
	resources_root.name = "Resources"
	add_child(resources_root)
	shots = SD2Shots.new()
	shots.name = "Shots"
	shots.world = self
	add_child(shots)
	rng.randomize()


func _physics_process(delta: float) -> void:
	if auto_step and not paused and not ended:
		var sp: float = Game.speed
		var n := int(maxf(1.0, round(sp)))
		for i in n:
			step(delta * sp / float(n))


# -- teams ------------------------------------------------------------------

func add_team(p_name: String, race: String, color: Color, opts: Dictionary = {}) -> SD2Team:
	var t := SD2Team.new()
	t.id = teams.size()
	t.name = p_name
	t.race = race
	t.color = color
	t.ally_group = int(opts.get("ally_group", t.id))
	t.is_player = bool(opts.get("is_player", false))
	t.is_ai = bool(opts.get("is_ai", false))
	t.ru = float(opts.get("ru", 0.0))
	t.income = float(opts.get("income", 0.0))
	t.pop_cap = int(opts.get("pop_cap", 120))
	teams.append(t)
	_by_team.append([])
	_enemies.append([])
	return t


func team(id: int) -> SD2Team:
	return teams[id] if id >= 0 and id < teams.size() else null


func player_team() -> SD2Team:
	return team(Game.player_team_id)


func hostile(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= teams.size() or b >= teams.size():
		return false
	return teams[a].ally_group != teams[b].ally_group


# -- units ------------------------------------------------------------------

func spawn_unit(def_id: String, team_id: int, at: Vector3, facing: Vector3 = Vector3.FORWARD) -> SD2Unit:
	var def := SD2Defs.unit(def_id)
	if def.is_empty():
		push_error("SD2World.spawn_unit: unknown unit '%s'" % def_id)
		return null
	var u := SD2Unit.new()
	u.uid = next_uid
	next_uid += 1
	u.name = "%s_%d" % [def_id, u.uid]
	u.setup(self, def, team_id)
	u.pos = at
	u.position = at
	if facing.length_squared() > 0.0001:
		u.heading = facing.normalized()
	u.basis = SD2Formation.facing_basis(u.heading)
	units_root.add_child(u)
	u.model = Game.make_model(u)
	if u.model != null:
		u.add_child(u.model)
	units.append(u)
	by_uid[u.uid] = u
	_by_team[team_id].append(u)
	u.seen = not hostile(team_id, Game.player_team_id)
	u.visible = u.seen
	Bus.unit_spawned.emit(u)
	return u


func remove_unit(u: SD2Unit) -> void:
	units.erase(u)
	by_uid.erase(u.uid)
	if u.team_id < _by_team.size():
		_by_team[u.team_id].erase(u)


## Hand a unit to another side (capture, defection).
func set_unit_team(u: SD2Unit, new_team: int) -> void:
	if not SD2Unit.ok(u) or new_team == u.team_id or new_team < 0 or new_team >= teams.size():
		return
	var old := u.team_id
	_by_team[old].erase(u)
	u.team_id = new_team
	_by_team[new_team].append(u)
	u.clear_orders()
	u.target = null
	u._auto = null
	for item in u.build_queue:
		teams[old].add_ru(float(item["cost"]))
	u.build_queue.clear()
	if u.selected and Game.input != null and new_team != Game.player_team_id:
		Game.input.deselect(u)
	_rebuild_enemies()
	_update_visibility()
	Bus.unit_captured.emit(u, old)


func unit(uid: int) -> SD2Unit:
	var u = by_uid.get(uid)
	return u if SD2Unit.ok(u) else null


func units_of(team_id: int) -> Array:
	return _by_team[team_id] if team_id >= 0 and team_id < _by_team.size() else []


func enemies_of(team_id: int) -> Array:
	return _enemies[team_id] if team_id >= 0 and team_id < _enemies.size() else []


func count_of(team_id: int, def_id := "") -> int:
	if def_id == "":
		return units_of(team_id).size()
	var n := 0
	for u in units_of(team_id):
		if u.def_id == def_id:
			n += 1
	return n


func pop_of(team_id: int) -> int:
	var n := 0
	for u in units_of(team_id):
		n += int(u.def["pop"])
	return n


func queued_pop(team_id: int) -> int:
	var n := 0
	for u in units_of(team_id):
		for item in u.build_queue:
			n += int(SD2Defs.unit(item["id"]).get("pop", 1))
	return n


func first_of(team_id: int, def_id: String) -> SD2Unit:
	for u in units_of(team_id):
		if u.def_id == def_id:
			return u
	return null


func mothership(team_id: int) -> SD2Unit:
	for u in units_of(team_id):
		if u.klass == "mothership":
			return u
	return null


## Nearest hostile within reach.  A unit def may list "prefers": classes
## it would rather shoot (they count as 45% closer).
func nearest_enemy(u: SD2Unit, reach: float) -> SD2Unit:
	var best: SD2Unit = null
	var best_d := reach * reach
	var p := u.pos
	var prefers: Array = u.def.get("prefers", [])
	var fussy := not prefers.is_empty()
	for e in _enemies[u.team_id]:
		if e.untargetable or e.in_hyperspace or not e.alive:
			continue
		var r: float = e.radius
		var d: float = p.distance_squared_to(e.pos) - r * r
		if d >= reach * reach:
			continue
		if fussy and prefers.has(e.klass):
			d *= 0.3
		if d < best_d:
			best_d = d
			best = e
	return best


## Bend a course around big hulls in the way.  dir is the wanted heading
## toward dest; returns the heading to fly.
func steer_around(u: SD2Unit, dir: Vector3, dest: Vector3) -> Vector3:
	if _big.is_empty():
		return dir
	var to_dest := u.pos.distance_to(dest)
	for b in _big:
		if b == u or b.radius <= u.radius * 1.5:
			continue
		var bpos: Vector3 = b.position
		var rel: Vector3 = bpos - u.pos
		var ahead := rel.dot(dir)
		var clear: float = b.radius * 0.85 + u.radius + 6.0
		if ahead < -clear or ahead > minf(to_dest, clear * 4.0 + u.speed * 2.0):
			continue
		# heading for a point inside the hull (docking, guarding): let it
		if dest.distance_to(bpos) < clear:
			continue
		var closest: Vector3 = u.pos + dir * maxf(ahead, 0.0)
		var miss: Vector3 = closest - bpos
		var md := miss.length()
		if md >= clear:
			continue
		if md < 0.5:
			miss = dir.cross(Vector3.UP)
			if miss.length_squared() < 0.01:
				miss = Vector3.RIGHT
			md = miss.length()
		# aim for the rim on the side we already lean to
		var rim: Vector3 = bpos + miss / md * (clear * 1.25)
		var out := (rim - u.pos)
		if out.length_squared() > 0.01:
			return out.normalized()
	return dir


func units_in_sphere(center: Vector3, r: float, team_id := -1) -> Array:
	var out: Array = []
	var src: Array = units if team_id < 0 else units_of(team_id)
	var r2 := r * r
	for u in src:
		if center.distance_squared_to(u.pos) <= r2:
			out.append(u)
	return out


## A gentle push away from overlapping neighbours.
func separation(u: SD2Unit) -> Vector3:
	var push := Vector3.ZERO
	if u.in_hyperspace:
		return push
	var c := Vector3i((u.pos / CELL).floor())
	var span := 1 if u.radius < CELL else int(ceil(u.radius / CELL))
	for dx in range(-span, span + 1):
		for dy in range(-span, span + 1):
			for dz in range(-span, span + 1):
				var cell = _grid.get(c + Vector3i(dx, dy, dz))
				if cell == null:
					continue
				for o in cell:
					if o == u or o.in_hyperspace:
						continue
					if o.radius * 4.0 < u.radius:
						# a collector unloading does not shove its mothership along
						continue
					var away: Vector3 = u.pos - o.pos
					var need: float = (u.radius + o.radius) * 1.15
					var d2 := away.length_squared()
					if d2 < need * need:
						var d := sqrt(d2)
						if d < 0.01:
							away = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5)
							d = 0.5
						# small ships give way to big ones
						var w: float = o.radius / (u.radius + o.radius)
						push += away / d * (need - d) * w * 2.5
	var cap := maxf(u.max_speed * 0.6, 6.0)
	if push.length() > cap:
		push = push.normalized() * cap
	return push


func _rebuild_grid() -> void:
	_grid.clear()
	_big.clear()
	for r in resources:
		if r.radius >= 9.0:
			_big.append(r)
	for u in units:
		if u.radius >= 16.0:
			_big.append(u)
		var c := Vector3i((u.pos / CELL).floor())
		if u.radius > CELL * 0.5:
			var span := int(ceil(u.radius / CELL))
			for dx in range(-span, span + 1):
				for dz in range(-span, span + 1):
					var k := c + Vector3i(dx, 0, dz)
					if not _grid.has(k):
						_grid[k] = []
					_grid[k].append(u)
		else:
			if not _grid.has(c):
				_grid[c] = []
			_grid[c].append(u)


func _rebuild_enemies() -> void:
	for t in teams.size():
		var list: Array = _enemies[t]
		list.clear()
		for o in teams.size():
			if hostile(t, o):
				list.append_array(_by_team[o])


# -- carrying a fleet from one mission to the next ---------------------------

## Everything a side has, as plain data: [{def, hp (0..1), xp, rank, kills,
## extra}].  Keep it (it is JSON-safe) and hand it to spawn_fleet() in the
## next mission so the player's fleet persists, Homeworld style.
func fleet_snapshot(team_id: int) -> Array:
	var out: Array = []
	for u in units_of(team_id):
		out.append({"def": u.def_id, "hp": clampf(u.hp / u.max_hp, 0.05, 1.0), "xp": u.xp,
			"rank": u.rank, "kills": u.kills, "extra": u.extra.duplicate(true)})
	return out


## Spawn a snapshot around a point: the mothership at the centre, the rest
## in rings by size.  Returns the units.
func spawn_fleet(snapshot: Array, team_id: int, at: Vector3, facing: Vector3 = Vector3.FORWARD) -> Array:
	var out: Array = []
	var basis := SD2Formation.facing_basis(facing)
	var items := snapshot.duplicate()
	items.sort_custom(func(a, b):
		var da := SD2Defs.unit(str(a["def"]))
		var db := SD2Defs.unit(str(b["def"]))
		return float(da.get("radius", 1.0)) > float(db.get("radius", 1.0)))
	var ring_r := 0.0
	var ang := 0.0
	var row := 0
	for item in items:
		var d := SD2Defs.unit(str(item["def"]))
		if d.is_empty():
			continue
		var r := float(d["radius"])
		var local := Vector3.ZERO
		if not out.is_empty():
			var step := (r * 2.8 + 10.0) / maxf(ring_r, 1.0)
			ang += step
			if ang > TAU or ring_r == 0.0:
				ang = 0.0
				row += 1
				ring_r += maxf(r * 3.0, 40.0) + (out[0].radius * 1.3 if row == 1 else 0.0)
			local = Vector3(cos(ang) * ring_r, sin(ang * 3.0) * ring_r * 0.08, sin(ang) * ring_r)
		var u := spawn_unit(str(item["def"]), team_id, at + basis * local, facing)
		if u == null:
			continue
		u.kills = int(item.get("kills", 0))
		u.xp = float(item.get("xp", 0.0))
		u.set_rank(int(item.get("rank", 0)))
		u.hp = u.max_hp * clampf(float(item.get("hp", 1.0)), 0.05, 1.0)
		u.extra = (item.get("extra", {}) as Dictionary).duplicate(true)
		out.append(u)
	return out


# -- resources ---------------------------------------------------------------

func add_resource(at: Vector3, amount: float, size := 1.0, kind := "ore") -> SD2Resource:
	var r := SD2Resource.new()
	r.uid = next_uid
	next_uid += 1
	r.kind = kind
	r.amount = amount
	r.max_amount = amount
	r.radius = 10.0 * size
	r.position = at
	r.spin = Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.05, 0.05))
	r.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	resources_root.add_child(r)
	r.model = Game.make_resource_model(r)
	if r.model != null:
		r.add_child(r.model)
	resources.append(r)
	return r


func remove_resource(r: SD2Resource) -> void:
	resources.erase(r)
	Bus.resource_depleted.emit(r)
	r.queue_free()


func nearest_resource(at: Vector3, max_dist := INF) -> SD2Resource:
	var best: SD2Resource = null
	var bd := max_dist * max_dist
	for r in resources:
		if r.amount <= 0.0:
			continue
		var d := at.distance_squared_to(r.position)
		if d < bd:
			bd = d
			best = r
	return best


# -- combat ------------------------------------------------------------------

## One weapon shot from a unit at a target (called by SD2Unit; modules may
## call it too, e.g. for scripted fire).
func fire(from: SD2Unit, w: Dictionary, target: SD2Unit) -> void:
	var muzzle := from.pos + from.heading * from.radius * 0.6
	if float(w.get("speed", 0.0)) > 0.0:
		shots.launch(from, w, muzzle, target)
	else:
		# instant beam
		var mult: float = (w.get("vs", {}) as Dictionary).get(target.klass, 1.0)
		var hit_at := target.pos - (target.pos - muzzle).normalized() * target.radius * 0.6
		shots.beam(muzzle, hit_at, w, from.team_id)
		Bus.shot_fired.emit(w, from, muzzle, target, hit_at)
		Bus.shot_hit.emit(w, hit_at, target)
		target.take_damage(float(w.get("damage", 1.0)) * mult * from.damage_mult * Game.damage_scale, from)
		return
	Bus.shot_fired.emit(w, from, muzzle, target, target.pos)


# -- the tick ----------------------------------------------------------------

func step(dt: float) -> void:
	if ended:
		return
	time += dt
	_rebuild_grid()
	_rebuild_enemies()
	# iterate over a copy: units die and spawn during the tick
	var all := units.duplicate()
	for u in all:
		if u.alive:
			u.step(dt)
	shots.step(dt)
	for u in all:
		if u.alive and not u.weapons.is_empty():
			u.step_fire(dt)
	for r in resources:
		r.rotation += r.spin * dt
	_income_t += dt
	if _income_t >= 1.0:
		_income_t -= 1.0
		for t in teams:
			if t.income > 0.0 and not t.defeated:
				t.add_ru(t.income)
	_vis_t -= dt
	if _vis_t <= 0.0:
		_vis_t = 0.25
		_update_visibility()
	if scenario != null:
		scenario.tick(dt)
		_end_t -= dt
		if _end_t <= 0.0:
			_end_t = 1.0
			scenario.check_end()
	Bus.sim_tick.emit(self, dt)


func _update_visibility() -> void:
	var mine: Array = []
	var pid := Game.player_team_id
	for t in teams.size():
		if not hostile(t, pid):
			mine.append_array(_by_team[t])
	var reveal: bool = Game.reveal_all
	for u in units:
		if u.in_hyperspace:
			u.seen = false
		elif not hostile(u.team_id, pid):
			u.seen = true
		elif u.untargetable:
			u.seen = false
		elif reveal:
			u.seen = true
		else:
			var s := false
			for m in mine:
				var rr: float = m.sensor + u.radius
				if m.pos.distance_squared_to(u.pos) < rr * rr:
					s = true
					break
			u.seen = s
		if u.visible != u.seen:
			u.visible = u.seen


# -- save / load -------------------------------------------------------------

func to_dict() -> Dictionary:
	var us: Array = []
	for u in units:
		us.append(u.to_dict())
	var rs: Array = []
	for r in resources:
		rs.append({"uid": r.uid, "pos": [r.position.x, r.position.y, r.position.z],
			"amount": r.amount, "max": r.max_amount, "size": r.radius / 10.0, "kind": r.kind})
	var ts: Array = []
	for t in teams:
		ts.append(t.to_dict())
	return {"time": time, "bounds": bounds, "next_uid": next_uid, "teams": ts,
		"units": us, "resources": rs, "data": data}


func from_dict(d: Dictionary) -> void:
	time = float(d.get("time", 0.0))
	bounds = float(d.get("bounds", bounds))
	data = d.get("data", {})
	for td in d.get("teams", []):
		var t := SD2Team.from_dict(td)
		t.id = teams.size()
		teams.append(t)
		_by_team.append([])
		_enemies.append([])
	for rd in d.get("resources", []):
		var p: Array = rd["pos"]
		var r := add_resource(Vector3(p[0], p[1], p[2]), float(rd.get("max", rd["amount"])), float(rd.get("size", 1.0)), str(rd.get("kind", "ore")))
		r.amount = float(rd["amount"])
		r.uid = int(rd.get("uid", r.uid))
	for ud in d.get("units", []):
		var p2: Array = ud["pos"]
		var h: Array = ud.get("heading", [0, 0, -1])
		var u := spawn_unit(str(ud["def"]), int(ud["team"]), Vector3(p2[0], p2[1], p2[2]), Vector3(h[0], h[1], h[2]))
		if u == null:
			continue
		by_uid.erase(u.uid)
		u.uid = int(ud["uid"])
		by_uid[u.uid] = u
		u.from_dict(ud)
	# second pass: orders can point at units
	for u in units:
		var saved: Array = u.get_meta("saved_orders", [])
		u.remove_meta("saved_orders")
		for od in saved:
			var o := {}
			var good := true
			for k in od:
				var v = od[k]
				if v is Array and v.size() == 3 and (k == "pos" or k.ends_with("_pos")):
					o[k] = Vector3(v[0], v[1], v[2])
				elif v is Dictionary and v.has("uid") and v.size() == 1:
					var tu := unit(int(v["uid"]))
					if tu == null:
						good = false
					o[k] = tu
				elif v == null and k == "target":
					good = false
				else:
					o[k] = v
			if good and o.has("type"):
				u.orders.append(o)
	next_uid = maxi(next_uid, int(d.get("next_uid", next_uid)))
