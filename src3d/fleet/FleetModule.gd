## SD2FleetModule -- the fleet thread's plug into the core: the ship
## catalog, the tech tree, mining and the two resources, shields, support
## ships and the computer commander.  Game loads this file as
## `Game.modules["fleet"]`; docs/SD2_FLEET.md is the manual.
##
## The parts:
##   SD2FleetCatalog   ships, weapons, peoples (the balance table)
##   SD2FleetTech      the research tree (data)
##   economy           mining, drop-offs, Exotics, income      (FleetEconomy.gd)
##   research          labs, projects, the research queue      (FleetResearch.gd)
##   support           docking, repair, salvage, cloak, mines,
##                     drones, gravity wells                   (FleetSupport.gd)
##   SD2FleetAI        the computer commander                  (FleetAI.gd)
##
## Everything the interface needs is a method here that returns plain
## Dictionaries and Arrays (resources_info, build_options, research_info,
## fleet_info, unit_info) plus the order helpers at the bottom.
class_name SD2FleetModule
extends Node

## A side's Exotics bank changed.
signal exotics_changed(team_id: int, amount: float)
## Something on a side's research screen changed (started, finished,
## queued, cancelled).
signal research_changed(team_id: int)
## A shield soaked `absorbed` points of a hit on `unit`.
signal shield_hit(unit: SD2Unit, absorbed: float)
## A deflector turned a hit on `unit` aside.
signal shot_deflected(unit: SD2Unit)
## Point defence shot a torpedo down at `pos`.
signal torpedo_intercepted(pos: Vector3)
## A cloak or gravity well generator was switched ("cloak" / "gravwell").
signal ability_toggled(unit: SD2Unit, kind: String, on: bool)
## A mine went off.
signal mine_exploded(pos: Vector3, radius: float)
## Salvagers latched onto `target`: `latched` of `needed` are on.
signal capture_progress(target: SD2Unit, latched: int, needed: int)
## Something a side should hear about.  kind: "collectors_idle",
## "resources_low", "field_empty", "research_done", "capture", "lab_lost".
## For the player's side the same text also goes out on Bus.notify.
signal alert(team_id: int, kind: String, text: String, pos: Variant)

const SHIELD_DELAY := 4.0          # seconds after a hit before shields regrow
const HULL_DELAY := 6.0            # ... before living hulls heal

var world: SD2World
var economy: SD2FleetEconomy
var research: SD2FleetResearch
var support: SD2FleetSupport

var _mods: Dictionary = {}         # team id -> {stamp, harvest, build_speed, research_speed, flags}
var _regen_t := 0.0
var _alert_t: Dictionary = {}      # "team/kind" -> time of the last one


func sd2_register() -> void:
	SD2FleetCatalog.register_all()
	economy = SD2FleetEconomy.new(self)
	research = SD2FleetResearch.new(self)
	economy.register()
	support = SD2FleetSupport.new(self)
	support.register()
	Game.build_filters.append(_build_filter)
	Game.build_speed_mods.append(_build_speed)
	Game.jump_filters.append(_jump_filter)
	# Method callables only: a lambda kept in a hook or in the static order
	# table corrupts the heap when Godot shuts down.
	if ResourceLoader.exists("res://src3d/fleet/FleetAI.gd"):
		Game.ai_factory = _make_ai
	Bus.world_ready.connect(_on_world_ready)
	Bus.world_closing.connect(_on_world_closing)
	Bus.unit_spawned.connect(_on_unit_spawned)
	Bus.unit_damaged.connect(_on_unit_damaged)
	Bus.unit_destroyed.connect(_on_unit_destroyed)
	Bus.unit_captured.connect(_on_unit_captured)
	Bus.build_queued.connect(_on_build_queued)
	Bus.build_cancelled.connect(_on_build_cancelled)
	Bus.build_finished.connect(_on_build_finished)
	Bus.sim_tick.connect(_on_tick)
	Bus.saving.connect(_on_saving)
	if DisplayServer.get_name() != "headless":
		shield_hit.connect(_on_shield_fx)


func _make_ai(team: SD2Team, w: SD2World) -> Node:
	var ai: Node = load("res://src3d/fleet/FleetAI.gd").new()
	ai.setup(team, w, self)
	return ai


# ====================================================================
# Life cycle
# ====================================================================

func _attach(w: SD2World) -> void:
	if world == w:
		return
	world = w
	_mods.clear()
	_alert_t.clear()
	SD2FleetCatalog.invalidate()
	economy.reset()
	if support != null:
		support.reset()


func _on_world_closing(_w: SD2World) -> void:
	world = null
	SD2FleetCatalog.invalidate()


func _on_world_ready(w: SD2World) -> void:
	_attach(w)
	# research set straight onto a side by a scenario counts from the start
	SD2FleetCatalog.invalidate()
	_mods.clear()
	for u: SD2Unit in w.units:
		apply_def(u, false)
	# build every side's ship tables now, not on the first frame that asks
	for t: SD2Team in w.teams:
		for id: String in SD2FleetCatalog.SHIPS.keys():
			SD2FleetCatalog.team_def(t, id)
		SD2FleetTech.tree(t.race)
	economy.on_world_ready(w)
	if support != null:
		support.on_world_ready(w)


func _on_unit_spawned(u: SD2Unit) -> void:
	_attach(u.world)
	apply_def(u, true)
	if support != null:
		support.on_unit_spawned(u)


func _on_unit_captured(u: SD2Unit, old_team: int) -> void:
	# a prize keeps the numbers of the people that built it
	if not u.extra.has("race") and old_team >= 0 and old_team < u.world.teams.size():
		u.extra["race"] = u.world.teams[old_team].race
	apply_def(u, false)


func _on_tick(w: SD2World, dt: float) -> void:
	if w != world:
		_attach(w)
	economy.tick(w, dt)
	research.tick(w, dt)
	_slipways(w, dt)
	if support != null:
		support.tick(w, dt)
	_regen_t += dt
	if _regen_t >= 0.5:
		_regen(w, _regen_t)
		_regen_t = 0.0


## Working beams (mining, repair, tow lines) for the art thread's effects
## module, which wants them re-sent every frame while they are on.
func _process(_delta: float) -> void:
	if world == null or DisplayServer.get_name() == "headless" or not is_instance_valid(world):
		return
	var fx: Variant = Game.modules.get("fx")
	if fx == null or not (fx as Node).has_method("hold_beam"):
		return
	for u: SD2Unit in world.units:
		if not u.extra.has("work") or not u.seen:
			continue
		var kind := "repair"
		var to := Vector3.INF
		match u.order_type():
			"harvest":
				kind = "mining"
				var r: Variant = u.current_order().get("resource")
				if r != null and is_instance_valid(r):
					to = (r as SD2Resource).position
			"salvage":
				kind = "tractor"
				var t := world.unit(int(u.extra["work"]))
				if t != null:
					to = t.pos
			_:
				var t2 := world.unit(int(u.extra["work"]))
				if t2 != null:
					to = t2.pos
		if to != Vector3.INF:
			(fx as Node).call("hold_beam", "fleet_%d" % u.uid, u.pos, to, kind)


func _on_shield_fx(u: SD2Unit, _absorbed: float) -> void:
	var fx: Variant = Game.modules.get("fx")
	if fx != null and (fx as Node).has_method("shield_hit") and u.seen:
		(fx as Node).call("shield_hit", u, u.pos)


func _on_saving(data: Dictionary) -> void:
	if not data.has("modules"):
		data["modules"] = {}
	data["modules"]["fleet"] = {"version": 1}


# ====================================================================
# Per-side state and research multipliers
# ====================================================================

## A side's saved fleet state (inside team.data): exotics, research under
## way, the research queue, income handicap and mining totals.
func state(team: SD2Team) -> Dictionary:
	if not team.data.has("fleet"):
		team.data["fleet"] = {}
	var st: Dictionary = team.data["fleet"]
	if not st.has("exotics"):
		st["exotics"] = 0.0
	if not st.has("research"):
		st["research"] = []
	if not st.has("rqueue"):
		st["rqueue"] = []
	if not st.has("income_mul"):
		st["income_mul"] = 1.0
	if not st.has("mined_ru"):
		st["mined_ru"] = 0.0
	if not st.has("mined_exotics"):
		st["mined_exotics"] = 0.0
	return st


## Side-wide multipliers and rule flags from research:
## {harvest, build_speed, research_speed, flags}.
func mods(team: SD2Team) -> Dictionary:
	var m: Dictionary = _mods.get(team.id, {})
	if m.is_empty() or int(m["stamp"]) != team.research.size():
		m = {"stamp": team.research.size(), "harvest": 1.0, "build_speed": 1.0,
			"research_speed": 1.0, "flags": {}}
		for tid: String in team.research.keys():
			for e: Dictionary in SD2FleetTech.TECHS.get(tid, {}).get("effects", []):
				if e.has("flag"):
					m["flags"][e["flag"]] = true
				elif e.get("stat", "") in ["harvest", "build_speed", "research_speed"]:
					m[e["stat"]] = float(m[e["stat"]]) * float(e.get("mul", 1.0))
		_mods[team.id] = m
	return m


func has_flag(team: SD2Team, flag: String) -> bool:
	return (mods(team)["flags"] as Dictionary).has(flag)


## Called when a side's research set changed: every ship it owns takes
## the new numbers, keeping its damage.
func research_applied(team: SD2Team) -> void:
	SD2FleetCatalog.invalidate(team.id)
	_mods.erase(team.id)
	if world != null:
		for u: SD2Unit in world.units_of(team.id):
			apply_def(u, false)
	research_changed.emit(team.id)


# ====================================================================
# Ship numbers
# ====================================================================

## The people whose design a hull is (a prize keeps its builder's).
func race_of(u: SD2Unit) -> String:
	return u.extra.get("race", u.team().race)


## Puts the side's own row on a unit: race names and numbers with research
## folded in.  fresh = a new hull at full strength; otherwise damage and
## shield charge are kept in proportion.
func apply_def(u: SD2Unit, fresh: bool) -> void:
	if not SD2Unit.ok(u):
		return
	var team := u.team()
	var d := SD2FleetCatalog.team_def(team, u.def_id, u.extra.get("race", ""))
	if d.is_empty():
		return
	var frac := 1.0 if fresh else clampf(u.hp / maxf(1.0, u.max_hp), 0.0, 1.0)
	var old_shield: float = u.def.get("shield", 0.0)
	var sh_frac := 1.0
	if not fresh and old_shield > 0.0:
		sh_frac = clampf(float(u.extra.get("sh", old_shield)) / old_shield, 0.0, 1.0)
	# the core gives each pilot a slightly different top speed: keep it
	if not u.extra.has("jit"):
		var base_speed: float = u.def.get("speed", 0.0)
		u.extra["jit"] = snappedf(u.max_speed / base_speed, 0.001) if base_speed > 0.0 else 1.0
	u.def = d
	# veterancy (core) multiplies the hull: keep it on top of the row
	u.max_hp = float(d["hp"]) * (1.0 + SD2Unit.RANK_HP * u.rank) * u.hp_mult
	u.hp = maxf(1.0, u.max_hp * frac) if not fresh else u.max_hp
	u.armor = float(d["armor"])
	u.sensor = float(d["sensor"]) * u.sensor_mult
	u.accel = float(d["accel"]) * u.speed_mult
	u.max_speed = float(d["speed"]) * float(u.extra["jit"]) * speed_factor(u) * u.speed_mult
	var ws: Array = d["weapons"]
	var old: Array = u.weapons
	var fresh_ws: Array = []
	var reach := 0.0
	for i in ws.size():
		var cd: float = old[i]["cd"] if i < old.size() else randf() * float(ws[i].get("cooldown", 1.0))
		fresh_ws.append({"d": ws[i], "cd": cd})
		reach = maxf(reach, float(ws[i].get("range", 0.0)))
	u.weapons = fresh_ws
	u.attack_range = reach
	var shield: float = d.get("shield", 0.0)
	if shield > 0.0:
		u.extra["sh"] = snappedf(shield * sh_frac, 0.1)
	else:
		u.extra.erase("sh")


## How much of its top speed a ship has right now (webs, gravity wells).
func speed_factor(u: SD2Unit) -> float:
	if support == null:
		return 1.0
	return support.speed_factor(u)


## [current, maximum] shield of a unit ([0, 0] when it has none).
func shield_of(u: SD2Unit) -> Array:
	var mx: float = u.def.get("shield", 0.0)
	return [float(u.extra.get("sh", 0.0)), mx]


## Set around a blow that is not a shot (a ram, a mine): deflectors do
## not turn those.
var raw_hit := false


func _on_unit_damaged(u: SD2Unit, amount: float, _attacker: Variant) -> void:
	# The core has already taken `amount` off the hull and will test for
	# death right after this signal: what shields and fields stop is given
	# back here.
	if amount <= 0.0 or not is_instance_valid(u) or not u.alive:
		return
	var back := 0.0
	var left := amount
	if u.extra.has("docked"):
		back = amount
		left = 0.0
	if left > 0.0 and float(u.extra.get("guard_t", -1.0)) > u.world.time:
		var saved := left * (1.0 - float(SD2FleetCatalog.GUARD_FIELD["taken"]))
		back += saved
		left -= saved
	var sh: float = u.extra.get("sh", 0.0)
	if left > 0.0 and sh > 0.0:
		var deflect: float = u.def.get("deflect", 0.0)
		# a deflector turns aside what it could have soaked, never a
		# blow more than twice the size of the shield
		if deflect > 0.0 and not raw_hit and left <= 2.0 * float(u.def.get("shield", 0.0)) and randf() < deflect:
			back += left
			left = 0.0
			shot_deflected.emit(u)
		else:
			var soak := minf(sh, left)
			sh -= soak
			u.extra["sh"] = snappedf(sh, 0.1)
			back += soak
			left -= soak
			shield_hit.emit(u, soak)
	if back > 0.0:
		u.hp = minf(u.max_hp, u.hp + back)


func _regen(w: SD2World, dt: float) -> void:
	for u: SD2Unit in w.units:
		var mx: float = u.def.get("shield", 0.0)
		var quiet: float = w.time - u.last_hit_time
		if mx > 0.0 and quiet > SHIELD_DELAY:
			var sh: float = u.extra.get("sh", 0.0)
			if sh < mx:
				u.extra["sh"] = snappedf(minf(mx, sh + float(u.def.get("shield_regen", 0.0)) * dt), 0.1)
		var hr: float = u.def.get("hull_regen", 0.0)
		if hr > 0.0 and quiet > HULL_DELAY and u.hp < u.max_hp:
			u.hp = minf(u.max_hp, u.hp + hr * dt)


func _on_unit_destroyed(u: SD2Unit, killer: Variant) -> void:
	economy.on_unit_destroyed(u, killer)
	if support != null:
		support.on_unit_destroyed(u, killer)
	if world != null and u.has_ability("research") and u.klass != "mothership":
		_alert(u.team_id, "lab_lost", "Research vessel lost", u.pos, 5.0)


# ====================================================================
# Building: who may build what, and the Exotics price
# ====================================================================

func _build_filter(team: SD2Team, def_id: String, builder: SD2Unit) -> String:
	var base := SD2Defs.unit(def_id)
	if base.is_empty():
		return ""
	var race: String = base.get("race", "")
	if race != "" and race != team.race:
		return "Not a %s design" % SD2FleetCatalog.race_row(team.race)["name"]
	for tid: String in base.get("requires", []):
		if not team.research.has(tid):
			return "Needs research: %s" % SD2FleetTech.TECHS.get(tid, {}).get("name", tid)
	var limit: int = base.get("limit", 0)
	if limit > 0 and owned_and_queued(team, def_id) >= limit:
		return "Limit reached (%d)" % limit
	var d := SD2FleetCatalog.team_def(team, def_id)
	if float(d.get("exotics", 0.0)) > exotics(team) + 0.001:
		return "Not enough Exotics"
	if builder != null and builder.extra.has("towed"):
		return "Builder is disabled"
	return ""


## Gravity wells hold ships out of hyperspace, at either end of the jump.
func _jump_filter(u: SD2Unit, dest: Vector3) -> String:
	if support != null and SD2Unit.ok(u):
		if support.in_enemy_well(u.pos, u.team_id) or support.in_enemy_well(dest, u.team_id):
			return "Held by a gravity well"
	return ""


## How many ships a builder works on at once (def key "lanes").
func build_lanes(builder: SD2Unit) -> int:
	return maxi(1, int(builder.def.get("lanes", 1))) if SD2Unit.ok(builder) else 1


## The core builds the head of a queue.  A builder with more slipways
## also works on the next ones, and a ship that is finished behind a
## slower one moves to the head so that it launches at once.
func _slipways(w: SD2World, dt: float) -> void:
	for b: SD2Unit in w.units:
		var q: Array = b.build_queue
		if q.size() < 2:
			continue
		var lanes := mini(build_lanes(b), q.size())
		if lanes < 2 or b.frozen or b.extra.has("towed"):
			continue
		var rate := dt * Game.build_speed(b.team(), b)
		for i in range(1, lanes):
			var item: Dictionary = q[i]
			item["progress"] = minf(float(item["time"]), float(item["progress"]) + rate)
			if float(item["progress"]) >= float(item["time"]) and float(q[0]["progress"]) < float(q[0]["time"]) - rate:
				q.remove_at(i)
				q.push_front(item)
				break


func _build_speed(team: SD2Team, _builder: SD2Unit) -> float:
	return float(mods(team)["build_speed"])


## Ships of an id a side has, counting the ones in its build queues.
func owned_and_queued(team: SD2Team, def_id: String) -> int:
	if world == null:
		return 0
	var n := 0
	for u: SD2Unit in world.units_of(team.id):
		if u.def_id == def_id:
			n += 1
		for item: Dictionary in u.build_queue:
			if item["id"] == def_id:
				n += 1
	return n


func _on_build_queued(builder: SD2Unit, def_id: String) -> void:
	if builder.build_queue.is_empty():
		return
	var item: Dictionary = builder.build_queue[builder.build_queue.size() - 1]
	if item["id"] != def_id or item.has("fleet"):
		return
	var team := builder.team()
	var d := SD2FleetCatalog.team_def(team, def_id)
	# the core charged the catalogue price: settle the people's own price
	var paid: float = item["cost"]
	var price: float = d["cost"]
	if absf(paid - price) > 0.01:
		team.ru = maxf(0.0, team.ru + paid - price)
		team.stats["spent"] = float(team.stats.get("spent", 0.0)) - (paid - price)
		Bus.resources_changed.emit(team.id, team.ru)
		item["cost"] = price
	item["time"] = maxf(0.1, float(d["build_time"]))
	item["exotics"] = float(d["exotics"])
	item["fleet"] = true
	if float(d["exotics"]) > 0.0:
		economy.add_exotics(team, -float(d["exotics"]))


func _on_build_cancelled(builder: SD2Unit, def_id: String) -> void:
	var team := builder.team()
	var d := SD2FleetCatalog.team_def(team, def_id)
	if float(d.get("exotics", 0.0)) > 0.0:
		economy.add_exotics(team, float(d["exotics"]))


func _on_build_finished(_builder: SD2Unit, u: SD2Unit) -> void:
	if not SD2Unit.ok(u):
		return
	if u.has_ability("harvest"):
		u.give_order({"type": "harvest"})


## Moves a queued build to another place in a builder's queue.  The ship
## under construction (index 0) stays put.
func move_build(builder: SD2Unit, from: int, to: int) -> bool:
	if not SD2Unit.ok(builder):
		return false
	var q: Array = builder.build_queue
	if from <= 0 or to <= 0 or from >= q.size() or to >= q.size() or from == to:
		return false
	var item: Dictionary = q[from]
	q.remove_at(from)
	q.insert(to, item)
	return true


# ====================================================================
# Alerts
# ====================================================================

func _alert(team_id: int, kind: String, text: String, pos: Variant, every: float = 20.0) -> void:
	if world == null:
		return
	var key := "%d/%s" % [team_id, kind]
	if world.time - float(_alert_t.get(key, -1000.0)) < every:
		return
	_alert_t[key] = world.time
	alert.emit(team_id, kind, text, pos)
	if team_id == Game.player_team_id:
		var tone := "warn"
		if kind in ["research_done", "capture"]:
			tone = "good"
		Bus.notify.emit(text, tone, pos)


# ====================================================================
# Information for the interface (plain Dictionaries and Arrays)
# ====================================================================

func exotics(team: SD2Team) -> float:
	return float(state(team)["exotics"])


## The top bar: both banks, what came in over the last minute, supply and
## how the collectors are doing.
func resources_info(team_id: int) -> Dictionary:
	if world == null or world.team(team_id) == null:
		return {}
	var team := world.team(team_id)
	var rates := economy.income_per_minute(team)
	var collectors := 0
	var idle := 0
	for u: SD2Unit in world.units_of(team_id):
		if u.has_ability("harvest"):
			collectors += 1
			if u.order_type() != "harvest" or int(u.extra.get("haul", 0)) == SD2FleetEconomy.WAITING:
				idle += 1
	return {
		"ru": floorf(team.ru), "exotics": floorf(exotics(team)),
		"ru_name": "RU", "exotics_name": "Exotics",
		"ru_rate": rates["ru"], "exotics_rate": rates["exotics"],
		"pop": world.pop_of(team_id) + world.queued_pop(team_id), "pop_cap": team.pop_cap,
		"collectors": collectors, "collectors_idle": idle,
		"mined_ru": state(team)["mined_ru"], "mined_exotics": state(team)["mined_exotics"],
	}


## The ship catalogue of a side's people (see SD2FleetCatalog.catalogue).
func catalogue(team_id: int) -> Array:
	var team := world.team(team_id) if world != null else null
	return SD2FleetCatalog.catalogue(team.race if team != null else SD2FleetCatalog.SOLBORN)


## What a builder can make right now: one entry per id on its menu, with
## the side's own name and price, whether it can be queued and why not.
func build_options(builder: SD2Unit) -> Array:
	var out: Array = []
	if not SD2Unit.ok(builder):
		return out
	var team := builder.team()
	var pop := world.pop_of(team.id) + world.queued_pop(team.id)
	for id: String in builder.def["builds"]:
		var d := SD2FleetCatalog.team_def(team, id)
		var why := Game.build_refusal(team, id, builder)
		var locked := why.begins_with("Needs research") or why.begins_with("Not a")
		if why == "" and not team.can_afford(float(SD2Defs.unit(id)["cost"])):
			why = "Not enough RU"
		if why == "" and pop + int(d["pop"]) > team.pop_cap:
			why = "Fleet capacity reached"
		var reach := 0.0
		for w: Dictionary in d["weapons"]:
			reach = maxf(reach, float(w["range"]))
		out.append({
			"id": id, "name": d["name"], "class_name": d["class_name"], "class": d["class"],
			"role": d["role"], "description": d.get("desc", ""),
			"cost": d["cost"], "exotics": d["exotics"], "build_time": d["build_time"],
			"pop": d["pop"], "limit": d.get("limit", 0), "owned": owned_and_queued(team, id),
			"requires": d["requires"], "ok": why == "", "reason": why, "locked": locked,
			"hp": d["hp"], "shield": d["shield"], "speed": d["speed"], "range": reach,
		})
	return out


## The research screen: the whole tree with each technology's state.
func research_info(team_id: int) -> Array:
	return research.info(world.team(team_id)) if world != null and world.team(team_id) != null else []


## Labs a side has (the mothership counts as one).
func labs(team_id: int) -> int:
	return research.labs(world.team(team_id)) if world != null else 0


## One entry per ship a side owns, for the fleet manager.
func fleet_info(team_id: int) -> Array:
	var out: Array = []
	if world == null:
		return out
	for u: SD2Unit in world.units_of(team_id):
		if u.def_id == "mine" or u.def_id == "drone":
			continue
		out.append(unit_info(u))
	return out


## Everything the interface shows about one ship.
func unit_info(u: SD2Unit) -> Dictionary:
	var sh := shield_of(u)
	var d := u.def
	var info := {
		"uid": u.uid, "id": u.def_id, "name": d["name"], "class_name": d.get("class_name", d["name"]),
		"class": u.klass, "role": d.get("role", ""), "team": u.team_id, "race": race_of(u),
		"hp": u.hp, "max_hp": u.max_hp, "shield": sh[0], "max_shield": sh[1],
		"status": status_text(u), "order": u.order_type(), "stance": u.stance,
		"formation": u.formation, "group": u.group, "kills": u.kills,
		"cargo": float(u.extra.get("cargo", 0.0)), "cargo_cap": float(d.get("cargo", 0.0)),
		"cargo_kind": u.extra.get("ck", ""), "abilities": d["abilities"],
		"docked": u.extra.has("docked"), "cloaked": bool(u.extra.get("cloaked", false)),
		"energy": float(u.extra.get("energy", -1.0)), "ability_on": bool(u.extra.get("on", false)),
		"hold": int(d.get("hold", 0)), "hold_used": support.docked_count(u) if support != null else 0,
	}
	return info


## A few words on what a ship is doing.
func status_text(u: SD2Unit) -> String:
	if u.extra.has("docked"):
		return "Docked"
	if u.extra.has("towed"):
		return "Under tow"
	if u.in_hyperspace:
		return "In hyperspace"
	if u.extra.has("latched"):
		return "Latched on"
	match u.order_type():
		"idle":
			return "Engaging" if SD2Unit.ok(u.target) and not u.weapons.is_empty() and u.world.time - u.last_hit_time < 3.0 else "Idle"
		"move":
			return "Moving"
		"attack", "attack_move", "kamikaze":
			return "Attacking"
		"guard":
			return "Guarding"
		"harvest":
			match int(u.extra.get("haul", 0)):
				SD2FleetEconomy.MINING:
					return "Mining" if u.extra.get("ck", "") != "nebula" else "Siphoning"
				SD2FleetEconomy.TO_DROP, SD2FleetEconomy.UNLOADING:
					return "Hauling"
				SD2FleetEconomy.WAITING:
					return "No resources"
			return "To the field"
		"dock":
			return "Docking"
		"repair":
			return "Repairing"
		"salvage":
			return "Salvaging"
		"mines":
			return "Laying mines"
		"retire":
			return "Retiring"
		"hyperspace":
			return "Charging jump"
	return u.order_type().capitalize()


## The peoples, for a faction picker: id, name, blurb, passive.
func races_info() -> Array:
	var out: Array = []
	for id: String in [SD2FleetCatalog.SOLBORN, SD2FleetCatalog.EPHYRI, SD2FleetCatalog.SKETHRA]:
		var r: Dictionary = SD2FleetCatalog.RACES[id]
		out.append({"id": id, "name": r["name"], "blurb": r["blurb"], "passive": r["passive"]})
	return out


# ====================================================================
# Orders (the interface, the AI and story scripts all call these)
# ====================================================================

func start_research(team_id: int, tech_id: String) -> String:
	return research.start(world.team(team_id), tech_id)


func cancel_research(team_id: int, tech_id: String) -> bool:
	return research.cancel(world.team(team_id), tech_id)


func can_research(team_id: int, tech_id: String) -> String:
	return research.can_research(world.team(team_id), tech_id)


## Gives a side a technology at once (story rewards, tests, cheats).
func grant_tech(team_id: int, tech_id: String) -> void:
	research.grant(world.team(team_id), tech_id, false)


## Sends collectors to mine.  resource = null lets each pick its own.
func order_harvest(units: Array, resource: SD2Resource = null, queued: bool = false) -> void:
	var params := {}
	if resource != null and is_instance_valid(resource):
		params = {"resource": resource, "kind": resource.kind}
	SD2Orders.custom(units, "harvest", params, queued)


func order_dock(units: Array, host: SD2Unit = null, stay: bool = false) -> void:
	if support != null:
		support.order_dock(units, host, stay)


func order_repair(units: Array, target: SD2Unit) -> void:
	if support != null:
		SD2Orders.custom(units, "repair", {"target": target})


func order_salvage(units: Array, target: SD2Unit) -> void:
	if support != null:
		SD2Orders.custom(units, "salvage", {"target": target})


func order_mines(units: Array, pos: Vector3) -> void:
	if support != null:
		SD2Orders.custom(units, "mines", {"pos": pos})


func order_retire(units: Array) -> void:
	if support != null:
		SD2Orders.custom(units, "retire", {})


func order_kamikaze(units: Array, target: SD2Unit) -> void:
	if support != null:
		SD2Orders.custom(units, "kamikaze", {"target": target})


## Switches cloak and gravity well generators on or off.
func set_ability(units: Array, on: bool) -> void:
	if support != null:
		support.set_ability(units, on)
