## SD2FleetAI -- the computer commander of Sovereign Drift II.
##
## It plays the same game as the player, through the same calls: it mines
## with collectors, parks refineries beside rich rock, builds research
## vessels and works through the tech tree, reads what the enemy fields
## and builds the ships that beat it, defends its miners, raids yours,
## and attacks in waves that fall back when they are losing.
##
## One is made per computer side by the fleet module (Game.ai_factory);
## the scenario calls step(dt).  Nothing here is saved except a small
## plain record in team.data["fleet_ai"], so a loaded game carries on
## from the same wave.
##
## Difficulty (scenario option "difficulty", 0..2) changes how often it
## thinks, how big its economy grows, how early it attacks and how much
## its collectors bring in (easy 70%, normal 80%, hard 120%).  Normal is
## meant to lose to an attentive new player; hard plays level and a bit
## richer.  set_difficulty() changes it after setup.
class_name SD2FleetAI
extends Node

const THINK := [3.5, 2.5, 1.2]
const INCOME := [0.7, 0.8, 1.2]
const MAX_COLLECTORS := [5, 6, 10]
const FIRST_ATTACK := [420.0, 300.0, 170.0]
const WAVE_GAP := [300.0, 220.0, 150.0]
const HARASS_FROM := [330.0, 180.0, 90.0]
## Seconds between raiding parties (longer after each one that is cut down)
## and how many times its own worth in guards a party will stand near.
const RAID_GAP := [200.0, 120.0, 70.0]
const RAID_NERVE := [INF, 2.2, 1.0]
const HARASS_SIZE := [3, 4, 6]
const PLATFORMS := [0, 2, 4]
## How the three temperaments split a fleet's value between hull classes.
const MIX := {
	"swarm": {"fighter": 0.45, "corvette": 0.2, "frigate": 0.22, "capital": 0.13},
	"line": {"fighter": 0.2, "corvette": 0.14, "frigate": 0.38, "capital": 0.28},
	"balanced": {"fighter": 0.3, "corvette": 0.18, "frigate": 0.3, "capital": 0.22},
}
const TEMPER := {"skethra": "swarm", "solborn": "line", "ephyri": "balanced", "pirate": "swarm"}
## What it assumes the enemy has before it has seen anything.
const UNKNOWN_ENEMY := {"fighter": 0.32, "corvette": 0.14, "frigate": 0.28, "capital": 0.14, "mothership": 0.12}
## Research order.  Missing requirements are filled in on the way, and
## whatever is not named here follows, cheapest first.
const PLAN := {
	"balanced": ["refining_1", "strike_drive", "plasma_bombs", "corvette_chassis", "heavy_corvette",
		"frigate_chassis", "cargo_1", "hull_plating_1", "flak", "capital_chassis", "kinetics_1",
		"lance_weapons", "field_repair", "signature_strike", "mobile_refining", "shields_1",
		"signature_frigate", "refining_2", "fire_control", "frigate_armor", "pd_tracking",
		"guided_missiles", "carrier_ops", "beams_1", "battlecruiser", "capital_armor", "hull_plating_2",
		"missiles_1", "kinetics_2", "shields_2", "rapid_assembly", "platforms", "dreadnought"],
	"swarm": ["strike_drive", "refining_1", "plasma_bombs", "strike_engines", "signature_strike",
		"corvette_chassis", "heavy_corvette", "cargo_1", "hull_plating_1", "frigate_chassis",
		"field_repair", "flak", "kinetics_1", "skethra_frenzy", "capital_chassis", "refining_2",
		"mobile_refining", "lance_weapons", "signature_frigate", "missiles_1", "carrier_ops",
		"fire_control", "hull_plating_2", "shields_1", "guided_missiles", "kinetics_2", "battlecruiser",
		"rapid_assembly", "platforms", "dreadnought"],
	"line": ["refining_1", "strike_drive", "corvette_chassis", "frigate_chassis", "plasma_bombs",
		"hull_plating_1", "cargo_1", "heavy_corvette", "capital_chassis", "flak", "lance_weapons",
		"frigate_armor", "kinetics_1", "mobile_refining", "refining_2", "shields_1", "signature_frigate",
		"field_repair", "guided_missiles", "battlecruiser", "capital_armor", "fire_control", "beams_1",
		"pd_tracking", "carrier_ops", "kinetics_2", "shields_2", "solborn_doctrine", "hull_plating_2",
		"platforms", "rapid_assembly", "dreadnought"],
}
const WARSHIP_ROLES := ["strike", "escort", "line"]
## Support frigates that fly with the fleet although they are not line ships.
const FLEET_SUPPORT := ["web_frigate", "aegis_frigate", "support_frigate"]
const TYPICAL_ARMOR := {"fighter": 0.0, "corvette": 1.0, "frigate": 2.0, "capital": 4.0, "mothership": 4.0}

var team: SD2Team
var world: SD2World
var fleet: SD2FleetModule
var difficulty := 1
var temper := "balanced"
var _t := 1.0
var _beat := 0
var _plan: Array = []
var _rng := RandomNumberGenerator.new()
var _wait_t := 0.0
var _wait_beat := -1
var _need_miner := false
var _reserve_pop := 0


func setup(p_team: SD2Team, p_world: SD2World, p_fleet: SD2FleetModule) -> void:
	team = p_team
	world = p_world
	fleet = p_fleet
	if world.scenario != null:
		difficulty = clampi(int(world.scenario.options.get("difficulty", 1)), 0, 2)
	_rng.seed = hash([team.id, team.race, int(world.rng.seed)])
	var st := memory()
	if not st.has("temper"):
		temper = TEMPER.get(team.race, "balanced")
		# one commander in three plays against type
		if _rng.randf() < 0.34:
			temper = ["swarm", "line", "balanced"][_rng.randi() % 3]
		st["temper"] = temper
	temper = str(st["temper"])
	fleet.state(team)["income_mul"] = INCOME[difficulty]
	_plan = (PLAN[temper] as Array).duplicate()
	var rest: Array = SD2FleetTech.for_race(team.race)
	rest.sort_custom(_cheaper)
	for id: String in rest:
		if not _plan.has(id):
			_plan.append(id)
	_t = 1.0 + 0.37 * float(team.id % 5)


## Mining rate to use instead of the difficulty's own (below 0: none).
## Tools use it to give a stand-in for the player a person's plain 100%.
var income := -1.0


func set_difficulty(d: int) -> void:
	difficulty = clampi(d, 0, 2)
	fleet.state(team)["income_mul"] = INCOME[difficulty]


func _cheaper(a: String, b: String) -> bool:
	var ta: Dictionary = SD2FleetTech.TECHS[a]
	var tb: Dictionary = SD2FleetTech.TECHS[b]
	if int(ta["tier"]) != int(tb["tier"]):
		return int(ta["tier"]) < int(tb["tier"])
	return float(ta["cost"][0]) < float(tb["cost"][0])


## The saved part of the commander's mind.
func memory() -> Dictionary:
	if not team.data.has("fleet_ai"):
		team.data["fleet_ai"] = {"phase": "build", "wave": 0, "t": 0.0, "launch": 0.0, "last": 0.0}
	return team.data["fleet_ai"]


func step(dt: float) -> void:
	if team == null or team.defeated or world == null or world.ended:
		return
	_t -= dt
	if _t > 0.0:
		return
	var every: float = THINK[difficulty]
	_t = every
	_beat += 1
	fleet.state(team)["income_mul"] = (float(INCOME[difficulty]) if income < 0.0 else income) * _shared()
	var home := world.mothership(team.id)
	if home == null:
		home = _any_builder()
	_economy(home)
	_research()
	_build(home)
	_defend(home)
	_war(home, every)
	if _beat % 3 == 0:
		_tend(home)
		_harass(home)
		_prizes(home)
	if _beat % 8 == 0:
		_trim(home)


# ====================================================================
# Counting
# ====================================================================

func _any_builder() -> SD2Unit:
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and u.is_builder() and not u.extra.has("towed"):
			return u
	return null


func _builders() -> Array:
	var out: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and u.is_builder() and not u.extra.has("towed"):
			out.append(u)
	return out


static func is_warship(u: SD2Unit) -> bool:
	return u.alive and not u.weapons.is_empty() and not u.extra.has("towed") \
		and (WARSHIP_ROLES.has(str(u.def.get("role", ""))) or FLEET_SUPPORT.has(u.def_id))


func _army() -> Array:
	var out: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if is_warship(u):
			out.append(u)
	return out


static func worth(u: SD2Unit) -> float:
	return SD2FleetCatalog.value(u.def) * clampf(u.hp / maxf(1.0, u.max_hp), 0.1, 1.0)


static func worth_of(units: Array) -> float:
	var v := 0.0
	for u: SD2Unit in units:
		if SD2Unit.ok(u):
			v += worth(u)
	return v


func _enemy_army() -> Array:
	var out: Array = []
	for e: SD2Unit in world.enemies_of(team.id):
		if is_warship(e):
			out.append(e)
	return out


## Share of the enemy's fighting value in each hull class.
func _enemy_mix() -> Dictionary:
	var mix := {"fighter": 0.0, "corvette": 0.0, "frigate": 0.0, "capital": 0.0, "mothership": 0.0}
	var total := 0.0
	for e: SD2Unit in world.enemies_of(team.id):
		if not is_warship(e) or not mix.has(e.klass):
			continue
		var v := worth(e)
		mix[e.klass] = float(mix[e.klass]) + v
		total += v
	if total < 300.0 and world.time < 240.0:
		return UNKNOWN_ENEMY
	# there is always a mothership to crack at the end, and the thinner
	# the fleet in front of it the more that matters
	var siege := clampf(0.12 + 0.5 * (1.0 - total / 1800.0), 0.12, 0.62)
	for k: String in mix.keys():
		mix[k] = float(mix[k]) / maxf(1.0, total) * (1.0 - siege)
	mix["mothership"] = siege
	return mix


func _centroid(units: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for u: SD2Unit in units:
		if SD2Unit.ok(u):
			c += u.pos
			n += 1
	return c / float(maxi(1, n))


func _minutes() -> float:
	return world.time / 60.0


# ====================================================================
# Economy
# ====================================================================

func _ore_left() -> float:
	var total := 0.0
	for r: SD2Resource in world.resources:
		if is_instance_valid(r) and r.kind != "nebula":
			total += r.amount
	return total


func _economy(home: SD2Unit) -> void:
	if home == null:
		return
	# collectors first: nothing else happens without them
	var have := fleet.owned_and_queued(team, "collector")
	var want := clampi(4 + int(_minutes() / 2.0), 4, maxi(4, roundi(float(MAX_COLLECTORS[difficulty]) * _shared())))
	if _ore_left() < 400.0:
		want = mini(want, 2)
	_need_miner = false
	if have < want and _queued(home, "collector") < 2:
		if home.queue_build("collector") == "":
			# miners jump the queue
			fleet.move_build(home, home.build_queue.size() - 1, 1)
			return
		# broke and blind: every RU goes to the next collector
		_need_miner = have < 3
	# a second and third laboratory open the deeper tiers
	var labs := fleet.owned_and_queued(team, "research_vessel")
	var want_labs := 0
	if _minutes() > 1.2 and have >= 4:
		want_labs = 1
	if _minutes() > float([9.0, 6.0, 3.5][difficulty]) and team.research.size() >= 6:
		want_labs = 2
	if labs < want_labs:
		home.queue_build("research_vessel")
	# fleet capacity kept free for the working ships still to come
	_reserve_pop = 3 * maxi(0, 2 - labs) + 2 * maxi(0, want - have)
	# a refinery beside rock that is a long haul from home
	if team.research.has("mobile_refining") and _minutes() > 3.0:
		var refs := fleet.owned_and_queued(team, "refinery")
		var poor := _home_ore() < 2500.0
		if refs < (2 if poor or _minutes() > 12.0 else 1) and _far_field(home) != Vector3.INF and (team.ru > 700.0 or poor):
			home.queue_build("refinery")
	for u: SD2Unit in world.units_of(team.id):
		if u.def_id == "refinery" and u.alive and u.orders.is_empty():
			_park_refinery(u, home)
		elif u.has_ability("harvest") and u.orders.is_empty() and u.alive:
			u.give_order({"type": "harvest"})


## Rock left within an easy haul of our drop-offs.
func _home_ore() -> float:
	var drops: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and u.has_ability("dropoff"):
			drops.append(u.pos)
	var total := 0.0
	for r: SD2Resource in world.resources:
		if not is_instance_valid(r) or r.kind == "nebula" or r.amount <= 0.0:
			continue
		for p: Vector3 in drops:
			if p.distance_to(r.position) < 1000.0:
				total += r.amount
				break
	return total


func _queued(b: SD2Unit, id: String) -> int:
	var n := 0
	for item: Dictionary in b.build_queue:
		if item["id"] == id:
			n += 1
	return n


## The middle of the richest rock that no drop-off of ours is near, or
## Vector3.INF.
func _far_field(home: SD2Unit) -> Vector3:
	var drops: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and u.has_ability("dropoff"):
			drops.append(u.pos)
	var foes: Array = []
	for e: SD2Unit in world.enemies_of(team.id):
		if e.klass == "mothership":
			foes.append(e.pos)
	var best := Vector3.INF
	var best_score := 0.0
	for r: SD2Resource in world.resources:
		if not is_instance_valid(r) or r.kind != "ore" or r.amount < 300.0:
			continue
		var near := false
		for p: Vector3 in drops:
			if p.distance_to(r.position) < 750.0:
				near = true
				break
		if near:
			continue
		var risky := false
		for p2: Vector3 in foes:
			if p2.distance_to(r.position) < 1400.0:
				risky = true
				break
		if risky:
			continue
		var rich := 0.0
		for o: SD2Resource in world.resources:
			if is_instance_valid(o) and o.kind == "ore" and o.position.distance_to(r.position) < 450.0:
				rich += o.amount
		var score := rich / (1.0 + home.pos.distance_to(r.position) / 2500.0)
		if score > best_score:
			best_score = score
			best = r.position
	return best if best_score > 1800.0 else Vector3.INF


func _park_refinery(u: SD2Unit, home: SD2Unit) -> void:
	# stay while there is rock in reach
	for r: SD2Resource in world.resources:
		if is_instance_valid(r) and r.kind == "ore" and r.amount > 50.0 and r.position.distance_to(u.pos) < 520.0 \
				and u.pos.distance_to(home.pos) > 600.0:
			return
	var at := _far_field(home)
	if at == Vector3.INF:
		return
	var back := (home.pos - at).normalized()
	SD2Orders.move([u], at + back * 170.0)


# ====================================================================
# Research
# ====================================================================

func _research() -> void:
	var st := fleet.state(team)
	var busy: int = (st["research"] as Array).size() + (st["rqueue"] as Array).size()
	var labs := fleet.research.labs(team)
	if labs <= 0 or busy >= labs:
		return
	var id := _next_tech()
	if id == "" or _need_miner:
		return
	var t: Dictionary = SD2FleetTech.TECHS[id]
	# keep enough back to stay in production, and do not out-think a
	# fleet that is too small to live
	var known := team.research.size()
	var reserve := 60.0 if known < 3 else 160.0
	var reserve_x := 0.0 if known < 4 else 50.0
	if team.ru < float(t["cost"][0]) + reserve or fleet.exotics(team) < float(t["cost"][1]) + reserve_x:
		return
	if known >= 5 and worth_of(_army()) < 350.0 + 110.0 * _minutes() and team.ru < 1800.0:
		return
	fleet.research.start(team, id)


func _next_tech() -> String:
	# the rock at home is running out: refineries first
	if not team.research.has("mobile_refining") and world.time > 150.0 and _home_ore() < 5000.0:
		var urgent := _reachable("mobile_refining", 0)
		if urgent != "":
			return urgent
	for id: String in _plan:
		var pick := _reachable(id, 0)
		if pick != "":
			return pick
	return ""


## The technology to start now on the way to `id`: itself, or the first
## requirement still missing.  "" when it is known, under way or needs
## more labs than we have.
func _reachable(id: String, depth: int) -> String:
	if depth > 6 or team.research.has(id):
		return ""
	var t: Dictionary = SD2FleetTech.TECHS.get(id, {})
	if t.is_empty() or (t.has("faction") and t["faction"] != team.race):
		return ""
	if fleet.research.is_active(team, id) or fleet.research.is_queued(team, id):
		return ""
	for r: String in t["req"]:
		if not team.research.has(r):
			if fleet.research.is_active(team, r) or fleet.research.is_queued(team, r):
				return ""
			return _reachable(r, depth + 1)
	if fleet.research.can_research(team, id) != "":
		return ""
	return id


# ====================================================================
# Production
# ====================================================================

func _build(home: SD2Unit) -> void:
	if home == null or _need_miner:
		return
	var army := _army()
	var army_worth := worth_of(army)
	for b: SD2Unit in _builders():
		# a full bank buys a longer queue
		var lanes := fleet.build_lanes(b)
		var room := (lanes if team.ru < 1500.0 else lanes + 2) - b.build_queue.size()
		if room <= 0:
			continue
		if b == home and _support(b, army):
			continue
		for i in mini(room, 3):
			var pick := _pick_warship(b, army, army_worth)
			if pick == "" or b.queue_build(pick) != "":
				break


## Tenders, sentries and a carrier.  true when something was queued.
func _support(b: SD2Unit, army: Array) -> bool:
	var builds: Array = b.def["builds"]
	if builds.has("repair_corvette") and team.research.has("field_repair"):
		var want := clampi(army.size() / 9, 0, 3)
		if fleet.owned_and_queued(team, "repair_corvette") < want and b.queue_build("repair_corvette") == "":
			return true
	# the people's own support frigate and a tender, once there is a
	# line for them to stand in
	var heavy := 0
	for u: SD2Unit in army:
		if u.klass == "frigate" or u.klass == "capital":
			heavy += 1
	if heavy >= 3 and team.research.has("signature_frigate"):
		for sid: String in ["web_frigate", "aegis_frigate"]:
			if builds.has(sid) and fleet.owned_and_queued(team, sid) < clampi(heavy / 5, 1, 2):
				if b.queue_build(sid) == "":
					return true
	if heavy >= 5 and team.research.has("fleet_tenders") and builds.has("support_frigate"):
		if fleet.owned_and_queued(team, "support_frigate") < 1 and b.queue_build("support_frigate") == "":
			return true
	# prize crews: normal and hard commanders steal ships
	if builds.has("salvager") and team.research.has("salvage") and difficulty >= 1 and _minutes() > 5.0 and army.size() >= 10:
		if fleet.owned_and_queued(team, "salvager") < 1 + difficulty and b.queue_build("salvager") == "":
			return true
	if team.research.has("platforms") and team.ru > 900.0 and _minutes() > 6.0:
		if fleet.owned_and_queued(team, "gun_platform") < int(PLATFORMS[difficulty]) and b.queue_build("gun_platform") == "":
			return true
	if team.research.has("carrier_ops") and team.ru > 3200.0 and fleet.owned_and_queued(team, "carrier") < 1:
		if b.queue_build("carrier") == "":
			return true
	# someone out there is cloaked: buy eyes
	if _beat % 10 == 0 and team.research.has("proximity_detection") and fleet.owned_and_queued(team, "proximity_sensor") < 1:
		for e: SD2Unit in world.enemies_of(team.id):
			if e.has_ability("self_cloak") or e.def_id == "cloak_generator":
				return b.queue_build("proximity_sensor") == ""
	return false


## The warship this builder should lay down next.  The temperament says
## how the fleet's value should be split between hull classes; the class
## that is furthest behind is served first, and within it the ship that
## does the most to what the enemy has, per RU.  A class that is already
## well over its share is left alone, so a side with only fighters to
## build banks its RU for research instead of flooding the map.
## "" = wait.
func _pick_warship(b: SD2Unit, army: Array, army_worth: float) -> String:
	var foe := _enemy_mix()
	var mine := {"fighter": 0.0, "corvette": 0.0, "frigate": 0.0, "capital": 0.0}
	for u: SD2Unit in army:
		if mine.has(u.klass):
			mine[u.klass] = float(mine[u.klass]) + worth(u)
	# ships already on the slips count too
	for bb: SD2Unit in _builders():
		for item: Dictionary in bb.build_queue:
			var qd := SD2FleetCatalog.team_def(team, str(item["id"]))
			if mine.has(qd["class"]) and WARSHIP_ROLES.has(str(qd.get("role", ""))):
				mine[qd["class"]] = float(mine[qd["class"]]) + SD2FleetCatalog.value(qd)
	var mix: Dictionary = MIX[temper]
	# fleet capacity each class may fill, so that a rich side with only
	# small hulls to build does not use the whole cap on them
	var pop_of := {"fighter": 0, "corvette": 0, "frigate": 0, "capital": 0}
	for u: SD2Unit in army:
		if pop_of.has(u.klass):
			pop_of[u.klass] = int(pop_of[u.klass]) + int(u.def.get("pop", 1))
	for bb2: SD2Unit in _builders():
		for item2: Dictionary in bb2.build_queue:
			var qd2 := SD2FleetCatalog.team_def(team, str(item2["id"]))
			if pop_of.has(qd2["class"]) and WARSHIP_ROLES.has(str(qd2.get("role", ""))):
				pop_of[qd2["class"]] = int(pop_of[qd2["class"]]) + int(qd2.get("pop", 1))
	var war_pop := float(team.pop_cap - 26)
	var st := memory()
	var danger := st.has("alarm") or army_worth < 250.0 + 50.0 * _minutes()
	var rich := team.ru > 1300.0
	# nothing left in front of their mothership: build what cracks it
	var siege: bool = float(foe.get("mothership", 0.0)) > 0.45 and world.time > 300.0
	var goal := maxf(army_worth, (1300.0 + 520.0 * _minutes()) * float([0.6, 0.85, 1.25][difficulty]))
	var pop := world.pop_of(team.id) + world.queued_pop(team.id)
	var inc := fleet.economy.income_per_minute(team)
	var ru_s := maxf(1.0, float(inc["ru"]) / 60.0 + team.income)
	var x_s := maxf(0.2, float(inc["exotics"]) / 60.0)
	var have_x := fleet.exotics(team)
	var options: Array = []        # [score, id, seconds until we can pay]
	for id: String in b.def["builds"]:
		var d := SD2FleetCatalog.team_def(team, id)
		if not WARSHIP_ROLES.has(str(d.get("role", ""))) or (d["weapons"] as Array).is_empty():
			continue
		var why := Game.build_refusal(team, id, b)
		if why != "" and why != "Not enough Exotics":
			continue
		if pop + int(d["pop"]) > team.pop_cap - _reserve_pop:
			continue
		var klass: String = d["class"]
		var share: float = float(mix.get(klass, 0.2))
		if not siege and float(int(pop_of.get(klass, 0)) + int(d["pop"])) > war_pop * share * 1.4:
			continue
		var have: float = float(mine.get(klass, 0.0))
		if have >= share * goal * 1.3 and not rich and not danger and not siege:
			continue
		var eff := 0.0
		for k: String in foe.keys():
			eff += float(foe[k]) * dps_through(d, k)
		var tough: float = (float(d["hp"]) + float(d.get("shield", 0.0))) * (1.0 + 0.2 * float(d.get("armor", 0.0)))
		var price := maxf(30.0, SD2FleetCatalog.value(d))
		var score := sqrt(eff * tough) / price
		# how far behind its share this class is: 0 = on it, 1 = none at all
		var behind := clampf(1.0 - have / maxf(1.0, share * goal), -0.5, 1.0)
		score *= 1.0 + 2.2 * behind * share / 0.3
		score *= _rng.randf_range(0.88, 1.12)
		var wait := maxf(0.0, (float(d["cost"]) - team.ru) / ru_s)
		wait = maxf(wait, (float(d.get("exotics", 0.0)) - have_x) / x_s)
		options.append([score, id, wait])
	if options.is_empty():
		return ""
	options.sort_custom(_better)
	# The best ship is the one we want.  Save for it for a while; in
	# danger, or when the wait has dragged on, take what can be paid for.
	var top: Array = options[0]
	if float(top[2]) <= 0.0:
		_wait_t = 0.0
		return top[1]
	if not danger and _wait_t < 70.0 and float(top[2]) < 150.0:
		if _wait_beat != _beat:
			_wait_beat = _beat
			_wait_t += float(THINK[difficulty])
		return ""
	for o: Array in options:
		if float(o[2]) <= 0.0:
			_wait_t = 0.0
			return o[1]
	return ""


## Damage a second a design does to a hull class once that class's usual
## plating has taken its cut (the core's rule: armour comes off every hit,
## but a hit always does 15%).
static func dps_through(d: Dictionary, klass: String) -> float:
	var plate: float = TYPICAL_ARMOR.get(klass, 0.0)
	var total := 0.0
	for w: Dictionary in d.get("weapons", []):
		var hit: float = float(w["damage"]) * float((w.get("vs", {}) as Dictionary).get(klass, 1.0))
		total += maxf(hit - plate, hit * 0.15) / maxf(0.05, float(w["cooldown"]))
	return total


func _better(a: Array, b: Array) -> bool:
	return float(a[0]) > float(b[0])


# ====================================================================
# Defence
# ====================================================================

## Enemy warships near the mothership or our working ships.
func _threat(home: SD2Unit) -> Array:
	var out: Array = []
	if home == null:
		return out
	var wards: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and (u.klass == "utility" or u.is_builder()) and u.def_id != "mine":
			wards.append(u)
	for e: SD2Unit in world.enemies_of(team.id):
		if e.weapons.is_empty() or not e.alive or e.in_hyperspace:
			continue
		if e.pos.distance_to(home.pos) < 1100.0:
			out.append(e)
			continue
		for w: SD2Unit in wards:
			if e.pos.distance_squared_to(w.pos) < 420.0 * 420.0:
				out.append(e)
				break
	return out


func _defend(home: SD2Unit) -> void:
	var threat := _threat(home)
	var st := memory()
	if threat.is_empty():
		st.erase("alarm")
		return
	var at := _centroid(threat)
	st["alarm"] = true
	var guards: Array = []
	for u: SD2Unit in _army():
		var role := str(u.extra.get("ai", ""))
		if role == "wave" or role == "harass":
			continue
		if u.extra.has("docked"):
			if u.hp > u.max_hp * 0.6:
				guards.append(u)
			continue
		var o := u.current_order()
		if o.is_empty() or o.get("type", "") != "attack_move" or (o.get("pos", at) as Vector3).distance_to(at) > 350.0:
			guards.append(u)
	if not guards.is_empty():
		SD2Orders.attack_move(guards, at)
	# the home is going down: bring the fleet back
	if st["phase"] in ["stage", "attack"] and home != null and worth_of(threat) > worth_of(guards) * 1.5 \
			and (home.hp < home.max_hp * 0.7 or worth_of(threat) > 1500.0):
		_recall(home, "defend")


# ====================================================================
# War
# ====================================================================

func _wave_units() -> Array:
	var out: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and str(u.extra.get("ai", "")) == "wave":
			out.append(u)
	return out


## Where to hit: the nearest enemy that builds, else anything left.
func _target(from: Vector3) -> SD2Unit:
	var best: SD2Unit = null
	var bd := INF
	for e: SD2Unit in world.enemies_of(team.id):
		if not e.alive or e.extra.has("towed"):
			continue
		var d := from.distance_to(e.pos)
		if e.klass == "mothership":
			d *= 0.6
		elif e.is_builder() or e.def_id == "refinery":
			d *= 0.8
		else:
			d = d * 1.6 + 1500.0
		if d < bd:
			bd = d
			best = e
	return best


func _war(home: SD2Unit, every: float) -> void:
	var st := memory()
	st["t"] = float(st["t"]) + every
	var phase: String = st["phase"]
	match phase:
		"build":
			_maybe_launch(home, st)
		"stage":
			var wave := _wave_units()
			if wave.is_empty():
				_end_wave(st)
				return
			var at := _vec(st.get("stage", [0, 0, 0]))
			var there := 0
			for u: SD2Unit in wave:
				if u.pos.distance_to(at) < 420.0:
					there += 1
			if there >= int(ceil(wave.size() * 0.75)) or float(st["t"]) > 45.0:
				st["phase"] = "attack"
				st["t"] = 0.0
				st["launch"] = worth_of(wave)
		"attack":
			_press(home, st)
		"retreat":
			# home and patched up, or enough time has passed
			if float(st["t"]) > 35.0:
				_end_wave(st)


func _allied_commanders() -> int:
	var n := 0
	for t: SD2Team in world.teams:
		if t.is_ai and not t.defeated and t.ally_group == team.ally_group:
			n += 1
	return maxi(1, n)


## Easy and normal commanders that share a side each run a smaller economy
## (65% with one ally, 55% with more), so two enemies are a hard fight and
## not twice the fleet.  A hard commander gives nothing away.
func _shared() -> float:
	if difficulty >= 2:
		return 1.0
	var allies := _allied_commanders()
	return 1.0 if allies <= 1 else (0.65 if allies == 2 else 0.55)


func _maybe_launch(home: SD2Unit, st: Dictionary) -> void:
	if home == null or st.has("alarm"):
		return
	var ready: Array = []
	for u: SD2Unit in _army():
		if str(u.extra.get("ai", "")) == "" and not u.extra.has("docked") and u.hp > u.max_hp * 0.5:
			ready.append(u)
	if ready.is_empty():
		return
	var mine := worth_of(ready)
	var wave: int = st["wave"]
	var since: float = world.time - float(st["last"])
	# several commanders on one side each hold back, so that together
	# they are a hard fight and not a wall
	var allies := _allied_commanders()
	var first: float = float(FIRST_ATTACK[difficulty]) * (1.0 + 0.3 * float(allies - 1))
	var need: float = (500.0 + 420.0 * wave) * float([0.8, 1.0, 1.15][difficulty])
	var target := _target(home.pos)
	if target == null:
		return
	# size up the side we would attack, not every enemy on the map
	var foe := 0.0
	for e: SD2Unit in _enemy_army():
		if e.team_id == target.team_id:
			foe += worth(e)
	# its mothership's guns fight too
	if world.mothership(target.team_id) != null:
		foe += 600.0
	var go := false
	if world.time >= first and mine >= need and since >= float(WAVE_GAP[difficulty]) * 0.5:
		# do not walk into a fleet twice our size, unless waiting has stopped helping
		go = mine >= foe * float([0.45, 0.6, 0.95][difficulty]) or since > float(WAVE_GAP[difficulty]) * 2.0
	if world.time >= first and since > float(WAVE_GAP[difficulty]) * 1.6 and mine >= 350.0:
		go = true
	if world.pop_of(team.id) >= team.pop_cap - 6:
		go = true
	if not go:
		return
	# the first waves leave a few ships to mind the miners
	# and the early ones are probes, not the whole fleet
	var send: Array = []
	var budget: float = need * float([1.6, 2.2, 3.2][difficulty]) / float(allies) if wave < 2 + allies else INF
	var sent := 0.0
	for i in ready.size():
		if (wave >= 3 or i % 4 != 3) and sent < budget:
			send.append(ready[i])
			sent += worth(ready[i])
	for u: SD2Unit in send:
		u.extra["ai"] = "wave"
	var dir := (target.pos - home.pos)
	var dist := dir.length()
	var stage := home.pos + dir.normalized() * minf(700.0, dist * 0.35)
	st["phase"] = "stage"
	st["t"] = 0.0
	st["wave"] = wave + 1
	st["stage"] = [stage.x, stage.y, stage.z]
	st["launch"] = worth_of(send)
	SD2Orders.attack_move(send, stage)


func _press(home: SD2Unit, st: Dictionary) -> void:
	var wave := _wave_units()
	if wave.is_empty():
		_end_wave(st)
		return
	var c := _centroid(wave)
	var target := _target(c)
	if target == null:
		return
	var mine := worth_of(wave)
	var local := 0.0
	for e: SD2Unit in world.enemies_of(team.id):
		if is_warship(e) and e.pos.distance_to(c) < 1000.0:
			local += worth(e)
		elif e.klass == "mothership" and e.pos.distance_to(c) < 700.0:
			local += 500.0
	# cut to pieces and still facing guns: go home and rebuild
	var floor_share: float = [0.2, 0.3, 0.55][difficulty]
	if mine < float(st["launch"]) * floor_share and local > mine * 0.8 and home != null:
		_recall(home, "retreat")
		return
	var idle: Array = []
	var bombers: Array = []
	for u: SD2Unit in wave:
		if u.orders.is_empty():
			if u.def_id == "bomber" or u.def_id == "lance_frigate":
				bombers.append(u)
			else:
				idle.append(u)
	# siege ships go for the big hull itself, the rest clear the way
	if not bombers.is_empty():
		var big := _big_target(c, target)
		if big != null:
			SD2Orders.attack(bombers, big)
		else:
			idle.append_array(bombers)
	if not idle.is_empty():
		var at := target.pos + (c - target.pos).normalized() * minf(220.0, target.radius + 120.0)
		SD2Orders.attack_move(idle, at)
	# an early wave is a probe: it hits, stays a while and goes home
	var probe: bool = int(st["wave"]) < 2 + _allied_commanders()
	if probe and float(st["t"]) > 75.0 and home != null:
		_recall(home, "retreat")
		return
	# ships built since a real wave left follow it while the fight is not
	# lost; once nothing is left in front of us, everything goes
	if not probe and float(st["t"]) > 35.0 and home != null and not st.has("alarm") and local < mine * 1.6:
		var more: Array = []
		for u: SD2Unit in _army():
			if str(u.extra.get("ai", "")) == "" and not u.extra.has("docked") and u.hp > u.max_hp * 0.5:
				more.append(u)
		if more.size() >= (3 if local < 300.0 else 6):
			for u: SD2Unit in more:
				u.extra["ai"] = "wave"
			SD2Orders.attack_move(more, c)
			st["launch"] = maxf(float(st["launch"]), mine + worth_of(more))
			st["t"] = 0.0


func _big_target(c: Vector3, fallback: SD2Unit) -> SD2Unit:
	var best: SD2Unit = null
	var bd := INF
	for e: SD2Unit in world.enemies_of(team.id):
		if e.alive and (e.klass == "capital" or e.klass == "frigate" or e.klass == "mothership") and not e.untargetable:
			var d := c.distance_to(e.pos)
			if d < 1300.0 and d < bd:
				bd = d
				best = e
	if best == null and fallback != null and fallback.klass in ["mothership", "capital", "frigate", "utility"]:
		best = fallback
	return best


func _recall(home: SD2Unit, why: String) -> void:
	var st := memory()
	var wave := _wave_units()
	for u: SD2Unit in wave:
		u.extra.erase("ai")
	if not wave.is_empty():
		var side := home.heading.cross(Vector3.UP).normalized()
		SD2Orders.move(wave, home.pos + home.heading * 300.0 + side * 100.0)
	st["phase"] = "retreat" if why == "retreat" else "build"
	st["t"] = 0.0
	st["last"] = world.time


func _end_wave(st: Dictionary) -> void:
	for u: SD2Unit in _wave_units():
		u.extra.erase("ai")
	st["phase"] = "build"
	st["t"] = 0.0
	st["last"] = world.time


static func _vec(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


# ====================================================================
# Small jobs
# ====================================================================

## Hurt strike craft at home go inside for repairs.
func _tend(home: SD2Unit) -> void:
	if home == null:
		return
	var hurt: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if not is_warship(u) or not u.is_strike or u.extra.has("docked") or u.extra.has("ai"):
			continue
		if u.hp < u.max_hp * 0.5 and world.time - u.last_hit_time > 6.0 and u.order_type() != "dock" \
				and u.pos.distance_to(home.pos) < 1600.0:
			hurt.append(u)
	if not hurt.is_empty():
		fleet.order_dock(hurt)


## Idle salvage corvettes go for the best hull they can take: one that has
## come to us, or (hard) one in front of our attack.
func _prizes(home: SD2Unit) -> void:
	if home == null:
		return
	var crews: Array = []
	for u: SD2Unit in world.units_of(team.id):
		if u.alive and u.has_ability("salvage") and u.orders.is_empty() and not u.extra.has("latched"):
			crews.append(u)
	if crews.is_empty():
		return
	var spots: Array = [home.pos]
	var wave := _wave_units()
	if difficulty >= 2 and memory()["phase"] == "attack" and not wave.is_empty():
		spots.append(_centroid(wave))
	var best: SD2Unit = null
	var best_score := 0.0
	for e: SD2Unit in world.enemies_of(team.id):
		if not e.alive or e.untargetable or e.extra.has("towed") or e.klass == "mothership":
			continue
		var need := SD2FleetSupport.salvage_need(e)
		if need <= 0 or need > crews.size():
			continue
		var near := false
		for p: Vector3 in spots:
			if e.pos.distance_to(p) < 1300.0:
				near = true
				break
		if not near:
			continue
		var score := SD2FleetCatalog.value(e.def) / float(need)
		if score > best_score:
			best_score = score
			best = e
	if best != null:
		crews.resize(SD2FleetSupport.salvage_need(best))
		fleet.order_salvage(crews, best)


## At the fleet cap with RU to spare: scrap the cheapest ships of the class
## that is furthest over its share, to make room for better ones.
func _trim(home: SD2Unit) -> void:
	if home == null or team.ru < 1200.0 or memory().has("alarm"):
		return
	if world.pop_of(team.id) + world.queued_pop(team.id) < team.pop_cap - 5:
		return
	var army := _army()
	var total := maxf(1.0, worth_of(army))
	var mix: Dictionary = MIX[temper]
	var worst := ""
	var over := 0.0
	var by := {}
	for u: SD2Unit in army:
		by[u.klass] = float(by.get(u.klass, 0.0)) + worth(u)
	for k: String in ["fighter", "corvette"]:
		var o: float = float(by.get(k, 0.0)) / total - float(mix[k])
		if o > over:
			over = o
			worst = k
	if worst == "":
		worst = "fighter"
	var out: Array = []
	for u: SD2Unit in army:
		if u.klass == worst and str(u.extra.get("ai", "")) == "" and u.order_type() != "retire" \
				and not u.extra.has("docked") and u.def_id != "bomber" and u.pos.distance_to(home.pos) < 1500.0:
			out.append(u)
	out.sort_custom(_cheaper_unit)
	if out.size() > 4:
		out.resize(4)
	if not out.is_empty():
		fleet.order_retire(out)


func _cheaper_unit(a: SD2Unit, b: SD2Unit) -> bool:
	return worth(a) < worth(b)


## A handful of fast fighters that go after collectors.
func _harass(home: SD2Unit) -> void:
	var size: int = HARASS_SIZE[difficulty]
	if size <= 0 or world.time < float(HARASS_FROM[difficulty]):
		return
	var squad: Array = []
	var spare: Array = []
	for u: SD2Unit in world.units_of(team.id):
		# scouts are not warships to the rest of this file, but they raid
		if not u.alive or u.klass != "fighter" or u.weapons.is_empty() or u.def_id == "drone":
			continue
		var role := str(u.extra.get("ai", ""))
		if role == "harass":
			squad.append(u)
		elif role == "" and not u.extra.has("docked") and u.hp > u.max_hp * 0.7 and u.def_id != "bomber":
			spare.append(u)
	var st := memory()
	var fails := int(st.get("raid_fail", 0))
	if squad.size() < 2:
		# too few left to matter: fold them back in and raise a new squad
		for u: SD2Unit in squad:
			u.extra.erase("ai")
		squad.clear()
		if st.get("raid_live", false):
			# a party that lasted two minutes was worth sending
			st["raid_live"] = false
			fails = 0 if world.time - float(st.get("raid_from", 0.0)) > 120.0 else mini(fails + 1, 4)
			st["raid_fail"] = fails
			st["raid_end"] = world.time
		if spare.size() < size + 2 or st.has("alarm"):
			return
		# allied easy and normal commanders take turns, so that together
		# they raid about as often as one would
		var turns := 1 if difficulty >= 2 else _allied_commanders()
		if st.has("raid_end") and world.time - float(st["raid_end"]) < float(RAID_GAP[difficulty]) * float(1 + fails) * float(turns):
			return
		for i in size:
			spare[i].extra["ai"] = "harass"
			squad.append(spare[i])
		st["raid_live"] = true
		st["raid_from"] = world.time
	var c := _centroid(squad)
	var prey := _prey(c)
	if prey == null:
		return
	# too many guns around the party or its prey: come home, try later
	var nerve: float = RAID_NERVE[difficulty]
	if nerve < INF and home != null:
		var near := 0.0
		for g: SD2Unit in _enemy_army():
			if g.pos.distance_squared_to(c) < 450.0 * 450.0 or g.pos.distance_squared_to(prey.pos) < 450.0 * 450.0:
				near += worth(g)
		var ems := world.mothership(prey.team_id)
		if ems != null and ems.pos.distance_to(prey.pos) < 420.0:
			near += 500.0
		if near > worth_of(squad) * nerve:
			for u: SD2Unit in squad:
				u.extra.erase("ai")
			SD2Orders.move(squad, home.pos + home.heading * 260.0)
			st["raid_live"] = false
			st["raid_fail"] = mini(fails + 1, 4)
			st["raid_end"] = world.time
			return
	var idle: Array = []
	for u: SD2Unit in squad:
		var o := u.current_order()
		if o.is_empty() or not SD2Unit.ok(o.get("target")):
			idle.append(u)
	if not idle.is_empty():
		SD2Orders.attack(idle, prey)


## An enemy miner with the fewest guns near it.
func _prey(from: Vector3) -> SD2Unit:
	var best: SD2Unit = null
	var bs := INF
	var foes := _enemy_army()
	for e: SD2Unit in world.enemies_of(team.id):
		if not e.alive or not (e.has_ability("harvest") or e.def_id == "research_vessel"):
			continue
		var guard := 0.0
		for g: SD2Unit in foes:
			if g.pos.distance_squared_to(e.pos) < 500.0 * 500.0:
				guard += worth(g)
		var score := guard * 2.0 + from.distance_to(e.pos) * 0.3
		# the mothership's own guns cover miners that hug it
		var ms := world.mothership(e.team_id)
		if ms != null and ms.pos.distance_to(e.pos) < 420.0:
			score += 900.0
		if score < bs:
			bs = score
			best = e
	return best
