## SD2Drift -- "The Endless Drift", the run mode (Game.drift).
##
## One run: the mothership and whatever fleet survives jump from sector to
## sector along a branching chart toward the Anchorage.  Each sector is an
## encounter (see DriftEncounter.gd).  The fleet, bank, research and perks
## carry over; lose the mothership and the run is over.  Beat the last
## sector and the chart rolls over one threat level harder, forever.
##
## The run lives in user://sd2_drift.json and is saved at every jump.
##
## For the UI:  Game.drift.has_run(), new_run(), choices(), node(id),
##   travel(id), open(parent) (shows the chart screen), perks, PERKS,
##   pending_perks (a choice is waiting), take_perk(id), abandon(),
##   in-sector: jump_charge() 0..1, can_jump(), jump().
class_name SD2Drift
extends Node

signal run_changed
## The chart screen was closed without travelling (back to the menu).
signal closed

const PATH := "user://sd2_drift.json"
const DEPTHS := 10               # sectors before the final one
const HOLD := 5000.0             # RU the fleet carries across a jump in full
const KINDS := {
	"battle": {"name": "Hostile patrol", "icon": "X", "desc": "A war fleet holds this sector. Break it for salvage."},
	"field": {"name": "Rich field", "icon": "o", "desc": "Dense rock, few guards. Mine while you can: the Hunt is coming."},
	"ambush": {"name": "Dead signal", "icon": "?", "desc": "Something is wrong here. Expect company on all sides."},
	"outpost": {"name": "Enemy outpost", "icon": "#", "desc": "A base ship and its yard. Hard, but its stores are worth it."},
	"derelict": {"name": "Derelicts", "icon": "+", "desc": "Abandoned hulls. Hold a ship beside each one to bring it back to life."},
	"haven": {"name": "Haven", "icon": "H", "desc": "A free port. Repairs, and one improvement for the fleet."},
	"boss": {"name": "The Gate", "icon": "!", "desc": "The armada that hunts you waits at the last jump. End it."},
}
## Run improvements.  max = how many times one can be stacked.
const PERKS := {
	"hulls": {"name": "Reinforced hulls", "desc": "+12% hull on every ship.", "max": 3},
	"gunnery": {"name": "Gunnery drills", "desc": "+10% weapon damage.", "max": 3},
	"burners": {"name": "Tuned drives", "desc": "+10% speed and turn.", "max": 2},
	"charge": {"name": "Capacitor banks", "desc": "The drift drive charges 30% faster.", "max": 2},
	"salvage": {"name": "Salvage crews", "desc": "+6% of a kill's value as bounty.", "max": 3},
	"yards": {"name": "Shipwrights", "desc": "Build 25% faster.", "max": 2},
	"scanners": {"name": "Deep scanners", "desc": "+35% sensor range.", "max": 2},
	"crews": {"name": "Veteran crews", "desc": "New ships launch one rank up.", "max": 1},
	"chest": {"name": "War chest", "desc": "+900 RU, now.", "max": 99},
	"wing": {"name": "Escort wing", "desc": "Five interceptors join the fleet, now.", "max": 99},
	"line": {"name": "Ship of the line", "desc": "A frigate joins the fleet, now.", "max": 99},
}

var run: Dictionary = {}
## Perk ids on offer right now (pick one with take_perk), or empty.
var pending_perks: Array = []
var screen: Node = null
## The UI may turn core's in-sector drive readout off and draw its own.
var hud_enabled := true
var _screen_parent: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_run()


# -- the run -----------------------------------------------------------------

func has_run() -> bool:
	return not run.is_empty() and not bool(run.get("over", false))


func load_run() -> void:
	run = {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary and d.has("nodes"):
		run = d
		_normalize()
		pending_perks = run.get("pending_perks", [])


## JSON turns every number into a float; ids must be ints again.
func _normalize() -> void:
	for k in ["at", "depth", "loop", "threat", "sectors", "kills", "seed"]:
		run[k] = int(run.get(k, 0))
	for n in run.get("nodes", []):
		n["id"] = int(n["id"])
		n["depth"] = int(n["depth"])
		var links: Array = []
		for l in n.get("links", []):
			links.append(int(l))
		n["links"] = links


func save_run() -> void:
	if Game.test_mode:
		return
	run["pending_perks"] = pending_perks
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(run))


## options: {seed, race, threat}
func new_run(options: Dictionary = {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(options.get("seed", randi()))
	run = {
		"seed": rng.seed, "threat": int(options.get("threat", 0)), "loop": 0,
		"race": str(options.get("race", "solborn")),
		"at": 0, "depth": 0, "ru": 1200.0, "perks": {}, "research": [], "team_data": {},
		"fleet": _starting_fleet(), "sectors": 0, "kills": 0, "over": false,
		"nodes": _make_chart(rng),
	}
	pending_perks = []
	save_run()
	run_changed.emit()


func _starting_fleet() -> Array:
	var out: Array = [{"def": "mothership", "hp": 1.0}]
	for i in 2: out.append({"def": "collector", "hp": 1.0})
	for i in 6: out.append({"def": "interceptor", "hp": 1.0})
	for i in 2: out.append({"def": "corvette", "hp": 1.0})
	out.append({"def": "frigate", "hp": 1.0})
	out.append({"def": "scout", "hp": 1.0})
	return out


## A layered chart: node 0 is the start, each depth has 2-3 sectors, each
## linked to one or two in the next depth, and one Gate at the end.
func _make_chart(rng: RandomNumberGenerator) -> Array:
	var nodes: Array = [{"id": 0, "depth": 0, "row": 0.0, "kind": "start", "links": [], "done": true}]
	var prev: Array = [0]
	var bag := ["battle", "battle", "field", "field", "ambush", "outpost", "derelict", "battle", "ambush", "field"]
	for depth in range(1, DEPTHS + 1):
		var count := 2 + (rng.randi() % 2)
		var cur: Array = []
		for i in count:
			var kind: String = bag[rng.randi() % bag.size()]
			if depth == 1:
				kind = ["battle", "field", "derelict"][i % 3]
			if (depth == 4 or depth == 8) and i == 0:
				kind = "haven"
			elif depth >= 6 and kind == "battle" and rng.randf() < 0.35:
				kind = "outpost"
			var id := nodes.size()
			nodes.append({"id": id, "depth": depth, "row": float(i) - float(count - 1) * 0.5,
				"kind": kind, "links": [], "done": false})
			cur.append(id)
		# links: every previous node reaches at least one, every current is reached
		for j in prev.size():
			var a: int = cur[mini(int(round(float(j) / maxf(prev.size() - 1, 1) * (cur.size() - 1))), cur.size() - 1)]
			nodes[prev[j]]["links"].append(a)
			if rng.randf() < 0.55:
				var b: int = cur[rng.randi() % cur.size()]
				if not nodes[prev[j]]["links"].has(b):
					nodes[prev[j]]["links"].append(b)
		for c in cur:
			var reached := false
			for p in prev:
				if nodes[p]["links"].has(c):
					reached = true
			if not reached:
				nodes[prev[rng.randi() % prev.size()]]["links"].append(c)
		prev = cur
	var gate := nodes.size()
	nodes.append({"id": gate, "depth": DEPTHS + 1, "row": 0.0, "kind": "boss", "links": [], "done": false})
	for p in prev:
		nodes[p]["links"].append(gate)
	return nodes


func node(id: int) -> Dictionary:
	var ns: Array = run.get("nodes", [])
	return ns[id] if id >= 0 and id < ns.size() else {}


func current() -> Dictionary:
	return node(int(run.get("at", 0)))


## The sectors you can jump to from here.  A sector you entered but did
## not finish (quit mid-fight) must be re-entered first.
func choices() -> Array:
	var out: Array = []
	if not bool(current().get("done", true)):
		return [current()]
	for id in current().get("links", []):
		out.append(node(int(id)))
	return out


## What the fleet's warships would cost to build again, in RU.
func fleet_worth() -> float:
	var sum := 0.0
	for item in run.get("fleet", []):
		var id := str(item.get("def", ""))
		if not SD2Defs.has_unit(id):
			continue
		var d := SD2Defs.unit(id)
		if d["class"] in ["mothership", "utility"] or (d["weapons"] as Array).is_empty():
			continue
		sum += float(d["cost"]) * clampf(float(item.get("hp", 1.0)), 0.3, 1.0)
	return sum


## How dangerous a sector is, as enemy RU.  It climbs with depth and with
## each loop, and it never falls far behind the fleet you bring: a strong
## fleet draws a strong answer.
func threat_budget(n: Dictionary) -> float:
	var depth := float(n.get("depth", 1))
	var loop := float(run.get("loop", 0)) + float(run.get("threat", 0)) * 0.5
	var base := (520.0 + 330.0 * pow(depth, 1.25)) * (1.0 + 0.45 * loop)
	return maxf(base, fleet_worth() * (0.55 + 0.2 * loop))


## What the player's people call a hull (the fleet module renames them by race).
func ship_name(def_id: String) -> String:
	var path := "res://src3d/fleet/FleetCatalog.gd"
	if Game.modules.has("fleet") and ResourceLoader.exists(path):
		var cat = load(path)
		if cat != null and cat.has_method("race_def"):
			var d: Dictionary = cat.race_def(str(run.get("race", "solborn")), def_id)
			if d.has("name"):
				return str(d["name"])
	return str(SD2Defs.unit(def_id).get("name", def_id))


func perk_count(id: String) -> int:
	return int((run.get("perks", {}) as Dictionary).get(id, 0))


# -- travelling --------------------------------------------------------------

## Jump to a linked sector.  Havens resolve on the chart; the rest start an
## encounter.  Returns false if the sector is not reachable.
func travel(id: int) -> bool:
	if not has_run() or not pending_perks.is_empty():
		return false
	var ok := false
	for c in choices():
		if int(c["id"]) == id:
			ok = true
	if not ok:
		return false
	var n := node(id)
	run["at"] = id
	run["depth"] = int(n["depth"])
	if n["kind"] == "haven":
		for item in run["fleet"]:
			item["hp"] = 1.0
		n["done"] = true
		run["sectors"] = int(run.get("sectors", 0)) + 1
		offer_perks(3)
		save_run()
		run_changed.emit()
		return true
	save_run()
	_hide_screen()
	Game.start("drift", {"node": id})
	return true


## Called by the encounter when the fleet jumps out alive.
func sector_cleared(world: SD2World, reward: Dictionary) -> void:
	var pid := Game.player_team_id
	var t := world.team(pid)
	run["fleet"] = world.fleet_snapshot(pid)
	# the holds only take so much across a jump: the rest mostly stays behind
	var ru := t.ru + float(reward.get("ru", 0.0))
	if ru > HOLD:
		ru = HOLD + (ru - HOLD) * 0.1
	run["ru"] = floorf(ru)
	run["research"] = t.research.keys()
	run["team_data"] = t.data
	run["sectors"] = int(run.get("sectors", 0)) + 1
	run["kills"] = int(run.get("kills", 0)) + int(t.stats.get("kills", 0))
	current()["done"] = true
	if int(reward.get("perks", 0)) > 0:
		offer_perks(3)
	var best := int(Game.records.get("drift_best", 0))
	if int(run["sectors"]) > best:
		Game.set_record("drift_best", int(run["sectors"]))
	save_run()
	run_changed.emit()


## The Gate fell: the chart rolls over, one loop harder.
func gate_cleared(world: SD2World) -> void:
	sector_cleared(world, {"ru": 1500.0, "perks": 1})
	run["loop"] = int(run.get("loop", 0)) + 1
	Game.set_record("drift_wins", int(Game.records.get("drift_wins", 0)) + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run["seed"]) + int(run["loop"]) * 7919
	run["nodes"] = _make_chart(rng)
	run["at"] = 0
	run["depth"] = 0
	save_run()
	run_changed.emit()


func run_lost() -> void:
	run["over"] = true
	var best := int(Game.records.get("drift_best", 0))
	if int(run.get("sectors", 0)) > best:
		Game.set_record("drift_best", int(run["sectors"]))
	save_run()
	run_changed.emit()


func abandon() -> void:
	run = {}
	pending_perks = []
	if not Game.test_mode:
		DirAccess.remove_absolute(PATH)
	run_changed.emit()


# -- perks -------------------------------------------------------------------

func offer_perks(n: int) -> void:
	var pool: Array = []
	for id in PERKS:
		if perk_count(id) < int(PERKS[id]["max"]):
			pool.append(id)
	pool.shuffle()
	pending_perks = pool.slice(0, n)
	run_changed.emit()


func take_perk(id: String) -> void:
	if not pending_perks.has(id):
		return
	pending_perks = []
	var perks: Dictionary = run.get("perks", {})
	match id:
		"chest":
			run["ru"] = float(run.get("ru", 0.0)) + 900.0
		"wing":
			for i in 5:
				run["fleet"].append({"def": "interceptor", "hp": 1.0})
		"line":
			run["fleet"].append({"def": "frigate", "hp": 1.0})
		_:
			perks[id] = int(perks.get(id, 0)) + 1
	run["perks"] = perks
	save_run()
	run_changed.emit()


## Apply the run's perks to a freshly spawned player ship.
func apply_perks(u: SD2Unit, fresh_build := false) -> void:
	u.set_mult("hp", 1.0 + 0.12 * perk_count("hulls"))
	u.set_mult("damage", u.damage_mult / float(u.extra.get("perk_dmg", 1.0)) * (1.0 + 0.10 * perk_count("gunnery")))
	u.extra["perk_dmg"] = 1.0 + 0.10 * perk_count("gunnery")
	u.set_mult("speed", 1.0 + 0.10 * perk_count("burners"))
	u.set_mult("sensor", 1.0 + 0.35 * perk_count("scanners"))
	if fresh_build and perk_count("crews") > 0 and u.rank < 1:
		u.set_rank(1)


# -- in-sector helpers (the encounter scenario answers these) ------------------

func encounter() -> Node:
	if Game.world != null and Game.world.scenario != null and Game.world.scenario.scenario_id == "drift":
		return Game.world.scenario
	return null


func jump_charge() -> float:
	var e := encounter()
	return e.jump_charge() if e != null else 0.0


func can_jump() -> bool:
	var e := encounter()
	return e != null and e.can_jump()


func jump() -> void:
	var e := encounter()
	if e != null:
		e.jump()


# -- the chart screen ---------------------------------------------------------

## Show the chart (creating a run if there is none).  parent defaults to
## the scene root.
func open(parent: Node = null) -> void:
	if not has_run():
		new_run()
	_screen_parent = parent if parent != null else get_tree().root
	if screen == null or not is_instance_valid(screen):
		screen = SD2DriftScreen.new()
		screen.drift = self
		_screen_parent.add_child(screen)
	screen.visible = true


func _hide_screen() -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
	screen = null


func close_screen() -> void:
	_hide_screen()
	closed.emit()
