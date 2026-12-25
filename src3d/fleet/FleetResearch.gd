## SD2FleetResearch -- labs, projects and the research queue.
##
## A lab is any ship with the "research" ability: the mothership is one,
## and each research vessel is another.  A side runs one project per lab,
## and deeper tiers of the tree need more labs (SD2FleetTech.TIER_LABS).
## Starting a technology puts it on the side's queue; it begins as soon as
## a lab is free, its prerequisites are done and the bank covers it, and
## its price is taken then.  Finished technologies go on the core's
## team.research, which is what build filters and ship numbers read.
##
## State (saved inside team.data["fleet"]):
##   research: [{"id": tech, "progress": seconds}]   projects under way
##   rqueue:   [tech, ...]                             waiting, in order
class_name SD2FleetResearch
extends RefCounted

var fleet: SD2FleetModule
var _pump_t := 0.0


func _init(module: SD2FleetModule) -> void:
	fleet = module


## Labs a side has right now.
func labs(team: SD2Team) -> int:
	if fleet.world == null or team == null:
		return 0
	var n := 0
	for u: SD2Unit in fleet.world.units_of(team.id):
		if u.alive and u.has_ability("research") and not u.extra.has("towed"):
			n += 1
	return n


func is_active(team: SD2Team, id: String) -> bool:
	for r: Dictionary in fleet.state(team)["research"]:
		if r["id"] == id:
			return true
	return false


func is_queued(team: SD2Team, id: String) -> bool:
	return (fleet.state(team)["rqueue"] as Array).has(id)


## Why a technology can not be started ("" if it can).
func can_research(team: SD2Team, id: String) -> String:
	var t: Dictionary = SD2FleetTech.TECHS.get(id, {})
	if t.is_empty():
		return "Unknown technology"
	if t.has("faction") and t["faction"] != team.race:
		return "Not your people's science"
	if team.research.has(id):
		return "Already known"
	if is_active(team, id) or is_queued(team, id):
		return "Already under way"
	for r: String in t["req"]:
		if not team.research.has(r) and not is_active(team, r) and not is_queued(team, r):
			return "Needs research: %s" % SD2FleetTech.TECHS[r]["name"]
	var have := labs(team)
	if have <= 0:
		return "No laboratory"
	if have < int(t["labs"]):
		return "Needs %d labs (build research vessels)" % int(t["labs"])
	return ""


## Queues a technology.  It starts at once if a lab is free and the bank
## covers it.  Returns "" or the reason it was refused.
func start(team: SD2Team, id: String) -> String:
	var why := can_research(team, id)
	if why != "":
		return why
	(fleet.state(team)["rqueue"] as Array).append(id)
	_pump(team)
	fleet.research_changed.emit(team.id)
	return ""


## Stops or unqueues a technology; a started one is refunded in full.
func cancel(team: SD2Team, id: String) -> bool:
	var st := fleet.state(team)
	var q: Array = st["rqueue"]
	if q.has(id):
		q.erase(id)
		fleet.research_changed.emit(team.id)
		return true
	var active: Array = st["research"]
	for i in active.size():
		if active[i]["id"] == id:
			var cost: Array = SD2FleetTech.TECHS[id]["cost"]
			team.add_ru(float(cost[0]))
			fleet.economy.add_exotics(team, float(cost[1]))
			active.remove_at(i)
			_pump(team)
			fleet.research_changed.emit(team.id)
			return true
	return false


## Moves a queued technology to another place in the queue.
func move_queued(team: SD2Team, from: int, to: int) -> bool:
	var q: Array = fleet.state(team)["rqueue"]
	if from < 0 or to < 0 or from >= q.size() or to >= q.size() or from == to:
		return false
	var id: String = q[from]
	q.remove_at(from)
	q.insert(to, id)
	fleet.research_changed.emit(team.id)
	return true


func _startable(team: SD2Team, id: String, have: int) -> bool:
	var t: Dictionary = SD2FleetTech.TECHS[id]
	if have < int(t["labs"]):
		return false
	for r: String in t["req"]:
		if not team.research.has(r):
			return false
	return team.can_afford(float(t["cost"][0])) and fleet.exotics(team) + 0.001 >= float(t["cost"][1])


func _pump(team: SD2Team) -> void:
	var st := fleet.state(team)
	var q: Array = st["rqueue"]
	var active: Array = st["research"]
	var have := labs(team)
	var started := false
	while active.size() < have and not q.is_empty():
		var pick := -1
		for i in q.size():
			if _startable(team, q[i], have):
				pick = i
				break
		if pick < 0:
			break
		var id: String = q[pick]
		q.remove_at(pick)
		var t: Dictionary = SD2FleetTech.TECHS[id]
		team.add_ru(-float(t["cost"][0]))
		fleet.economy.add_exotics(team, -float(t["cost"][1]))
		active.append({"id": id, "progress": 0.0})
		started = true
		Bus.research_started.emit(team.id, id)
	if started:
		fleet.research_changed.emit(team.id)


func tick(w: SD2World, dt: float) -> void:
	_pump_t += dt
	var pump := _pump_t >= 0.5
	if pump:
		_pump_t = 0.0
	for team: SD2Team in w.teams:
		if team.defeated:
			continue
		var st: Dictionary = team.data.get("fleet", {})
		if st.is_empty():
			continue
		var active: Array = st.get("research", [])
		if active.is_empty():
			if pump and not (st.get("rqueue", []) as Array).is_empty():
				_pump(team)
			continue
		var have := labs(team)
		var speed: float = fleet.mods(team)["research_speed"]
		var done: Array = []
		for i in active.size():
			if i >= have:
				break    # a lab was lost: the extra project waits
			var r: Dictionary = active[i]
			r["progress"] = float(r["progress"]) + dt * speed
			if float(r["progress"]) >= float(SD2FleetTech.TECHS[r["id"]]["time"]):
				done.append(r["id"])
		for id: String in done:
			for i in active.size():
				if active[i]["id"] == id:
					active.remove_at(i)
					break
			grant(team, id, true)
		if pump or not done.is_empty():
			_pump(team)


## Gives a side a technology now.  Research finishes through here.
func grant(team: SD2Team, id: String, announce: bool = true) -> void:
	if team == null or team.research.has(id) or not SD2FleetTech.TECHS.has(id):
		return
	team.research[id] = true
	var st := fleet.state(team)
	(st["rqueue"] as Array).erase(id)
	fleet.research_applied(team)
	Bus.research_finished.emit(team.id, id)
	if announce:
		fleet._alert(team.id, "research_done", "Research complete: %s" % SD2FleetTech.TECHS[id]["name"], null, 0.0)


## The whole tree for a side, each technology with its state: "done",
## "researching" (with progress 0..1 and time_left), "queued" (with
## queue_index), "available" or "locked" (with the reason).
func info(team: SD2Team) -> Array:
	var out: Array = []
	var st := fleet.state(team)
	var speed: float = fleet.mods(team)["research_speed"]
	var ex := fleet.exotics(team)
	for row: Dictionary in SD2FleetTech.tree(team.race):
		var id: String = row["id"]
		var e := row.duplicate()
		e["progress"] = 0.0
		e["time_left"] = 0.0
		e["reason"] = ""
		e["queue_index"] = -1
		if team.research.has(id):
			e["state"] = "done"
			e["progress"] = 1.0
		elif is_active(team, id):
			e["state"] = "researching"
			for r: Dictionary in st["research"]:
				if r["id"] == id:
					e["progress"] = clampf(float(r["progress"]) / float(row["time"]), 0.0, 1.0)
					e["time_left"] = maxf(0.0, float(row["time"]) - float(r["progress"])) / maxf(0.01, speed)
		elif is_queued(team, id):
			e["state"] = "queued"
			e["queue_index"] = (st["rqueue"] as Array).find(id)
		else:
			var why := can_research(team, id)
			e["state"] = "available" if why == "" else "locked"
			e["reason"] = why
		e["affordable"] = team.can_afford(float(row["cost"])) and ex + 0.001 >= float(row["exotics"])
		out.append(e)
	return out
