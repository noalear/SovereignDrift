## SD2UIDemo -- a complete, made-up game for the interface to show.
##
## It is a provider for SD2UIBridge with a small fleet, an economy that
## ticks, build queues and research that make progress, and orders that
## change what the ships say they are doing.  The interface tests and the
## screenshot tool run against it, and it doubles as the reference for
## what a real provider should return.
class_name SD2UIDemo
extends RefCounted

var bridge: SD2UIBridge = null
var time := 0.0
var speed := 1.0
var paused := false
var res := {"ore": 1850.0, "gas": 640.0, "crystal": 120.0}
var rates := {"ore": 312.0, "gas": 96.0, "crystal": 14.0}      # per minute
var units := {}            # id -> unit Dictionary
var order: Array = []      # ids in creation order
var selected: Array = []
var groups := {}           # n -> Array of ids
var queues := {}           # producer id -> Array of jobs
var repeat := {}
var tech_state := {}       # id -> state
var tech_progress := {}
var research_active: Array = []
var research_queue: Array = []
var next_id := 1
var next_job := 1
var pending_order := ""
var sensors := false
var log: Array = []        # every command received, for the tests
var cam := Vector2(-120, 80)
var alert_clock := 6.0
var rng := RandomNumberGenerator.new()

const RES := [
	{"id": "ore", "name": "Ore", "icon": "ore", "color": Color(1.0, 0.78, 0.45), "desc": "Refined metal. Every hull is made of it. Harvesters bring it home from asteroid fields."},
	{"id": "gas", "name": "Gas", "icon": "gas", "color": Color(0.55, 0.9, 1.0), "desc": "Reactor fuel and coolant, skimmed from gas pockets. Capital ships and research drink it."},
	{"id": "crystal", "name": "Crystal", "icon": "crystal", "color": Color(0.78, 0.62, 1.0), "desc": "Rare lattice crystal. Needed for advanced weapons, shields and the last tiers of research."},
]

const TYPES := {
	"mothership": {"name": "Mothership", "class": "Mothership", "role": "Command", "cost": {}, "time": 0, "supply": 0, "hp": 24000, "shield": 8000, "speed": 22, "dps": 120, "range": 900, "armor": "Super heavy", "limit": 1,
		"desc": "The fleet's home. Builds every ship, refines resources and carries the hyperspace core. If it dies, the war is over."},
	"carrier": {"name": "Carrier", "class": "Carrier", "role": "Mobile shipyard", "cost": {"ore": 1400, "gas": 500}, "time": 75, "supply": 12, "hp": 9000, "shield": 3000, "speed": 46, "dps": 60, "range": 700, "armor": "Heavy", "requires": ["capital_drives"], "limit": 3,
		"desc": "A second shipyard that moves with the fleet. Builds strike craft and frigates, docks and repairs them, and takes resource drops.", "strong": ["Fighter"], "weak": ["Destroyer", "Bomber"]},
	"interceptor": {"name": "Interceptor", "class": "Fighter", "role": "Air superiority", "cost": {"ore": 55}, "time": 8, "supply": 1, "hp": 220, "shield": 0, "speed": 320, "dps": 18, "range": 180, "armor": "Light",
		"desc": "Fast, cheap strike craft. Hunts bombers and other fighters. Flies in squadrons of five.", "strong": ["Bomber", "Fighter"], "weak": ["Corvette", "Platform"]},
	"bomber": {"name": "Bomber", "class": "Fighter", "role": "Anti-capital", "cost": {"ore": 85, "gas": 20}, "time": 12, "supply": 1, "hp": 260, "shield": 0, "speed": 240, "dps": 46, "range": 260, "armor": "Light", "requires": ["plasma_bombs"],
		"desc": "Slow strike craft with plasma bombs. Wrecks frigates and capital ship subsystems; helpless against interceptors.", "strong": ["Frigate", "Destroyer", "Carrier"], "weak": ["Interceptor", "Corvette"]},
	"corvette": {"name": "Gunship Corvette", "class": "Corvette", "role": "Anti-fighter", "cost": {"ore": 140, "gas": 30}, "time": 16, "supply": 2, "hp": 620, "shield": 150, "speed": 190, "dps": 34, "range": 240, "armor": "Medium", "requires": ["corvette_chassis"],
		"desc": "Turreted gunship. Its tracking guns shred strike craft that fighters cannot shake.", "strong": ["Fighter"], "weak": ["Frigate"]},
	"frigate": {"name": "Assault Frigate", "class": "Frigate", "role": "Line ship", "cost": {"ore": 420, "gas": 110}, "time": 32, "supply": 4, "hp": 2600, "shield": 800, "speed": 96, "dps": 88, "range": 520, "armor": "Heavy", "requires": ["frigate_chassis"],
		"desc": "The backbone of the battle line. Mass drivers and flak, good armour, no real weakness and no real specialty.", "strong": ["Corvette", "Frigate"], "weak": ["Bomber", "Destroyer"]},
	"ion_frigate": {"name": "Ion Cannon Frigate", "class": "Frigate", "role": "Capital killer", "cost": {"ore": 520, "gas": 220, "crystal": 20}, "time": 40, "supply": 4, "hp": 2100, "shield": 600, "speed": 84, "dps": 150, "range": 780, "armor": "Medium", "requires": ["ion_cannons"],
		"desc": "A frigate built round one ion cannon. Cuts capital ships apart from range; cannot track anything small.", "strong": ["Destroyer", "Carrier", "Mothership"], "weak": ["Fighter", "Corvette"]},
	"destroyer": {"name": "Destroyer", "class": "Destroyer", "role": "Heavy line ship", "cost": {"ore": 1250, "gas": 420, "crystal": 60}, "time": 70, "supply": 8, "hp": 8200, "shield": 2600, "speed": 62, "dps": 260, "range": 820, "armor": "Super heavy", "requires": ["capital_drives", "heavy_guns"],
		"desc": "Twin heavy turrets and torpedo tubes. Breaks frigate lines and trades blows with stations.", "strong": ["Frigate", "Platform"], "weak": ["Bomber", "Ion Frigate"]},
	"battlecruiser": {"name": "Battlecruiser", "class": "Battleship", "role": "Fleet flagship", "cost": {"ore": 3200, "gas": 1200, "crystal": 240}, "time": 150, "supply": 20, "hp": 26000, "shield": 9000, "speed": 40, "dps": 720, "range": 1100, "armor": "Super heavy", "requires": ["heavy_guns", "siege_lance"], "limit": 2,
		"desc": "The largest warship the yards can lay down. A spinal siege lance, a wall of turrets, and a price to match."},
	"harvester": {"name": "Harvester", "class": "Harvester", "role": "Resource collector", "cost": {"ore": 180}, "time": 14, "supply": 2, "hp": 900, "shield": 0, "speed": 120, "dps": 0, "range": 0, "armor": "Medium",
		"desc": "Mines ore, skims gas and cuts crystal, then hauls it to the nearest drop-off: the Mothership, a Carrier or a Refinery."},
	"refinery": {"name": "Mobile Refinery", "class": "Refinery", "role": "Resource drop-off", "cost": {"ore": 600, "gas": 80}, "time": 36, "supply": 4, "hp": 4200, "shield": 600, "speed": 70, "dps": 0, "range": 0, "armor": "Heavy", "requires": ["mobile_refining"],
		"desc": "Park it at a field and harvesters unload here instead of flying home. Shortens every trip."},
	"research_ship": {"name": "Research Vessel", "class": "Research", "role": "Science", "cost": {"ore": 500, "gas": 260}, "time": 40, "supply": 3, "hp": 1800, "shield": 400, "speed": 80, "dps": 0, "range": 0, "armor": "Light", "limit": 4,
		"desc": "A laboratory with engines. Each one adds a research slot, so two projects can run at once."},
	"support": {"name": "Support Frigate", "class": "Support", "role": "Repair and resupply", "cost": {"ore": 380, "gas": 140}, "time": 30, "supply": 3, "hp": 2000, "shield": 700, "speed": 100, "dps": 0, "range": 420, "armor": "Medium", "requires": ["repair_beams"],
		"desc": "Repair beams mend hulls in the field, and strike craft can dock to rearm. Keep it behind the line."},
	"probe": {"name": "Probe", "class": "Probe", "role": "Scout", "cost": {"ore": 40}, "time": 6, "supply": 0, "hp": 80, "shield": 0, "speed": 480, "dps": 0, "range": 0, "armor": "None",
		"desc": "One burn, one destination. A cheap pair of eyes with a wide sensor radius."},
	"sensor_array": {"name": "Sensor Array", "class": "Sensor", "role": "Detection", "cost": {"ore": 260, "gas": 120, "crystal": 10}, "time": 24, "supply": 1, "hp": 700, "shield": 0, "speed": 60, "dps": 0, "range": 0, "armor": "Light", "requires": ["deep_scan"],
		"desc": "Sees far across the map and unmasks cloaked ships near it."},
	"gun_platform": {"name": "Gun Platform", "class": "Platform", "role": "Static defence", "cost": {"ore": 160}, "time": 14, "supply": 1, "hp": 1100, "shield": 0, "speed": 30, "dps": 52, "range": 480, "armor": "Medium", "requires": ["platforms"],
		"desc": "Moves once, then anchors. Cheap firepower for holding a resource field.", "strong": ["Fighter", "Corvette"], "weak": ["Frigate"]},
	"minelayer": {"name": "Minelayer Corvette", "class": "Minelayer", "role": "Area denial", "cost": {"ore": 220, "gas": 90}, "time": 20, "supply": 2, "hp": 560, "shield": 100, "speed": 170, "dps": 0, "range": 0, "armor": "Medium", "requires": ["corvette_chassis", "proximity_mines"],
		"desc": "Sows proximity mines across a lane. Nothing closes a flank cheaper."},
}

const BRANCHES := [
	{"id": "hulls", "name": "Hulls", "icon": "tech_hulls"},
	{"id": "weapons", "name": "Weapons", "icon": "tech_weapons"},
	{"id": "defense", "name": "Defence", "icon": "tech_defense"},
	{"id": "propulsion", "name": "Drives", "icon": "tech_propulsion"},
	{"id": "industry", "name": "Industry", "icon": "tech_industry"},
	{"id": "sensors", "name": "Sensors", "icon": "tech_sensors"},
]

const TECH := [
	{"id": "corvette_chassis", "name": "Corvette Chassis", "branch": "hulls", "tier": 1, "cost": {"ore": 300}, "time": 25, "requires": [], "unlocks": ["Gunship Corvette"], "desc": "A hull big enough for turrets and small enough to dogfight."},
	{"id": "frigate_chassis", "name": "Frigate Chassis", "branch": "hulls", "tier": 2, "cost": {"ore": 600, "gas": 150}, "time": 40, "requires": ["corvette_chassis"], "unlocks": ["Assault Frigate"], "desc": "The first true warship frame: armour belts and a keel that can take recoil."},
	{"id": "capital_drives", "name": "Capital Ship Drives", "branch": "hulls", "tier": 3, "cost": {"ore": 1200, "gas": 500}, "time": 70, "requires": ["frigate_chassis", "fusion_drives"], "unlocks": ["Carrier", "Destroyer hull"], "desc": "Engines that can push a million tonnes."},
	{"id": "super_capital", "name": "Super-Capital Yards", "branch": "hulls", "tier": 4, "cost": {"ore": 2400, "gas": 1000, "crystal": 200}, "time": 120, "requires": ["capital_drives"], "unlocks": ["Battlecruiser hull"], "desc": "Slipways long enough for a battlecruiser's keel."},
	{"id": "plasma_bombs", "name": "Plasma Bombs", "branch": "weapons", "tier": 1, "cost": {"ore": 250, "gas": 100}, "time": 22, "requires": [], "unlocks": ["Bomber"], "desc": "Shaped plasma charges a strike craft can carry."},
	{"id": "ion_cannons", "name": "Ion Cannons", "branch": "weapons", "tier": 2, "cost": {"ore": 700, "gas": 350, "crystal": 30}, "time": 50, "requires": ["frigate_chassis"], "unlocks": ["Ion Cannon Frigate"], "desc": "A beam that walks through capital armour."},
	{"id": "heavy_guns", "name": "Heavy Turrets", "branch": "weapons", "tier": 3, "cost": {"ore": 1100, "gas": 300, "crystal": 60}, "time": 65, "requires": ["ion_cannons"], "unlocks": ["Destroyer", "+15% frigate gun damage"], "desc": "Twin-barrel mounts with capital-grade recoil dampers."},
	{"id": "siege_lance", "name": "Siege Lance", "branch": "weapons", "tier": 4, "cost": {"ore": 2000, "gas": 900, "crystal": 260}, "time": 110, "requires": ["heavy_guns", "super_capital"], "unlocks": ["Battlecruiser"], "desc": "A spinal weapon the ship is built around."},
	{"id": "proximity_mines", "name": "Proximity Mines", "branch": "weapons", "tier": 2, "cost": {"ore": 350, "gas": 120}, "time": 30, "requires": ["plasma_bombs"], "unlocks": ["Minelayer Corvette"], "desc": "Mines that wait, then chase."},
	{"id": "hull_plating", "name": "Composite Plating", "branch": "defense", "tier": 1, "cost": {"ore": 400}, "time": 30, "requires": [], "unlocks": ["+15% hull on all ships"], "desc": "Layered armour that sheds heat as well as slugs."},
	{"id": "shield_lattice", "name": "Shield Lattice", "branch": "defense", "tier": 2, "cost": {"ore": 500, "gas": 300, "crystal": 40}, "time": 45, "requires": ["hull_plating"], "unlocks": ["+25% shields", "Shields on corvettes"], "desc": "Crystal lattices hold a shield bubble with a fraction of the power."},
	{"id": "platforms", "name": "Defence Platforms", "branch": "defense", "tier": 2, "cost": {"ore": 350}, "time": 28, "requires": ["hull_plating"], "unlocks": ["Gun Platform"], "desc": "A gun, a reactor and a thruster. Nothing else."},
	{"id": "repair_beams", "name": "Repair Beams", "branch": "defense", "tier": 3, "cost": {"ore": 600, "gas": 250}, "time": 48, "requires": ["shield_lattice"], "unlocks": ["Support Frigate"], "desc": "Nanite streams that rebuild armour at range."},
	{"id": "fusion_drives", "name": "Fusion Drives", "branch": "propulsion", "tier": 1, "cost": {"ore": 300, "gas": 200}, "time": 26, "requires": [], "unlocks": ["+12% speed on all ships"], "desc": "Hotter exhaust, same fuel."},
	{"id": "afterburners", "name": "Afterburners", "branch": "propulsion", "tier": 2, "cost": {"ore": 350, "gas": 260}, "time": 34, "requires": ["fusion_drives"], "unlocks": ["Strike craft burst speed"], "desc": "A short, violent push for strike craft."},
	{"id": "hyperspace_2", "name": "Hyperspace Tuning", "branch": "propulsion", "tier": 3, "cost": {"ore": 900, "gas": 700, "crystal": 80}, "time": 80, "requires": ["afterburners"], "unlocks": ["Fleet jumps cost 40% less gas", "Shorter jump charge"], "desc": "A cleaner fold costs less to open."},
	{"id": "mobile_refining", "name": "Mobile Refining", "branch": "industry", "tier": 1, "cost": {"ore": 350}, "time": 24, "requires": [], "unlocks": ["Mobile Refinery"], "desc": "A refinery small enough to fly to the field."},
	{"id": "auto_mining", "name": "Mining Drones", "branch": "industry", "tier": 2, "cost": {"ore": 500, "gas": 150}, "time": 38, "requires": ["mobile_refining"], "unlocks": ["+20% harvest rate"], "desc": "Drones strip a rock while the harvester's own cutters work."},
	{"id": "fabrication", "name": "Rapid Fabrication", "branch": "industry", "tier": 3, "cost": {"ore": 900, "gas": 400, "crystal": 50}, "time": 60, "requires": ["auto_mining"], "unlocks": ["+25% build speed", "+2 build queue slots"], "desc": "Printed frames and pre-wired modules."},
	{"id": "deep_scan", "name": "Deep Scan", "branch": "sensors", "tier": 1, "cost": {"ore": 250, "gas": 150}, "time": 24, "requires": [], "unlocks": ["Sensor Array", "+25% sensor range"], "desc": "Longer baselines, quieter receivers."},
	{"id": "target_link", "name": "Target Link", "branch": "sensors", "tier": 2, "cost": {"ore": 450, "gas": 250, "crystal": 20}, "time": 40, "requires": ["deep_scan"], "unlocks": ["+10% weapon range", "Shared targeting"], "desc": "Every ship shoots with the whole fleet's eyes."},
	{"id": "cloak_detect", "name": "Gravitic Detection", "branch": "sensors", "tier": 3, "cost": {"ore": 700, "gas": 400, "crystal": 90}, "time": 62, "requires": ["target_link"], "unlocks": ["Reveal cloaked ships", "Hyperspace arrival warning"], "desc": "Nothing with mass can hide from this."},
]

const ORDERS := {
	"move": {"name": "Move", "icon": "move", "key": "sd2_order_move", "targeted": true, "desc": "Go to a point. Hold Shift to queue waypoints; hold the height key to move up or down."},
	"attack": {"name": "Attack", "icon": "attack", "key": "sd2_order_attack", "targeted": true, "desc": "Attack a target. Aimed at open space, ships fight anything they meet on the way."},
	"guard": {"name": "Guard", "icon": "guard", "key": "sd2_order_guard", "targeted": true, "desc": "Escort a friendly ship and engage whatever attacks it."},
	"patrol": {"name": "Patrol", "icon": "patrol", "key": "sd2_order_patrol", "targeted": true, "desc": "Fly back and forth between here and a point, engaging on sight."},
	"stop": {"name": "Stop", "icon": "stop", "key": "sd2_order_stop", "targeted": false, "desc": "Drop every order and come to a halt."},
	"hold": {"name": "Hold position", "icon": "hold", "key": "", "targeted": false, "desc": "Stay put and fire only at what comes into range."},
	"harvest": {"name": "Harvest", "icon": "harvest", "key": "sd2_order_harvest", "targeted": true, "desc": "Mine a field and haul the load to the nearest drop-off. With no target, picks the nearest field."},
	"dock": {"name": "Dock", "icon": "dock", "key": "sd2_order_dock", "targeted": true, "desc": "Return to a carrier or the Mothership to repair and rearm."},
	"launch": {"name": "Launch all", "icon": "launch", "key": "", "targeted": false, "desc": "Launch every ship docked inside."},
	"repair": {"name": "Repair", "icon": "repair", "key": "sd2_order_repair", "targeted": true, "desc": "Mend a friendly ship's hull with repair beams."},
	"hyperspace": {"name": "Hyperspace jump", "icon": "hyperspace", "key": "sd2_order_hyperspace", "targeted": true, "desc": "Fold space to a point on the sensors map. Costs gas by the mass of the ships that go.", "cost": {"gas": 300}},
	"special": {"name": "Special", "icon": "special", "key": "sd2_order_special", "targeted": false, "desc": "The ship's own trick."},
	"rally": {"name": "Set rally point", "icon": "rally", "key": "", "targeted": true, "desc": "New ships fly here when they leave the yard."},
	"scuttle": {"name": "Scuttle", "icon": "scuttle", "key": "sd2_order_scuttle", "targeted": false, "desc": "Blow the reactors. Press twice to confirm. Returns nothing."},
	"retire": {"name": "Retire", "icon": "retire", "key": "", "targeted": false, "desc": "Fly home and be broken up for 60% of the ship's cost."},
}

const STANCES := [
	{"id": "passive", "name": "Passive", "icon": "stance_passive", "key": "sd2_stance_passive", "desc": "Never fire. Evade and keep to orders."},
	{"id": "neutral", "name": "Neutral", "icon": "stance_defensive", "key": "sd2_stance_neutral", "desc": "Return fire and hold formation."},
	{"id": "aggressive", "name": "Aggressive", "icon": "stance_aggressive", "key": "sd2_stance_aggressive", "desc": "Chase anything in sensor range and break formation to kill it."},
]

const FORMATIONS := [
	{"id": "delta", "name": "Delta", "icon": "form_delta", "desc": "A flat arrowhead. Good all-round firing arcs."},
	{"id": "wall", "name": "Wall", "icon": "form_wall", "desc": "A vertical wall. Every gun bears forward."},
	{"id": "line", "name": "Broadside", "icon": "form_line", "desc": "Line abreast, for ships with side batteries."},
	{"id": "sphere", "name": "Sphere", "icon": "form_sphere", "desc": "A ball round the leader. For escorts and for guarding."},
	{"id": "claw", "name": "Claw", "icon": "form_claw", "desc": "Horns forward to wrap round a target."},
	{"id": "x", "name": "X", "icon": "form_x", "desc": "Crossed lines. Hard to flank, hard to bomb."},
]


func _init() -> void:
	rng.seed = 20261225
	for t in TECH:
		tech_state[t["id"]] = "locked"
		tech_progress[t["id"]] = 0.0
	for done in ["corvette_chassis", "plasma_bombs", "fusion_drives", "mobile_refining", "hull_plating", "frigate_chassis"]:
		tech_state[done] = "done"
		tech_progress[done] = 1.0
	_refresh_tech()
	var ms := _spawn("mothership", Vector2(0, 0), "Dawn's Promise")
	var carrier := _spawn("carrier", Vector2(-160, 90), "Ardent")
	tech_state["capital_drives"] = "done"
	_refresh_tech()
	for i in 6:
		var h := _spawn("harvester", Vector2(240 + i * 22, -260 + (i % 2) * 30))
		units[h]["status"] = ["Harvesting ore", "Returning to Mothership", "Harvesting ore", "Skimming gas", "Unloading", "Harvesting ore"][i]
		units[h]["order"] = "harvest"
		units[h]["cargo"] = {"ore": [140, 200, 60, 0, 200, 95][i], "gas": [0, 0, 0, 120, 0, 0][i]}
	_spawn("refinery", Vector2(300, -300))
	var rs := _spawn("research_ship", Vector2(60, 110), "Lantern")
	units[rs]["status"] = "Researching"
	var wing := []
	for i in 10:
		wing.append(_spawn("interceptor", Vector2(-300 - (i % 5) * 16, 200 + (i / 5) * 18)))
	for i in 5:
		wing.append(_spawn("bomber", Vector2(-330 - i * 16, 250)))
	var screen := []
	for i in 4:
		screen.append(_spawn("corvette", Vector2(-240 + i * 30, 300)))
	var line := []
	for i in 5:
		line.append(_spawn("frigate", Vector2(-420 + i * 60, 380)))
	line.append(_spawn("ion_frigate", Vector2(-360, 440)))
	line.append(_spawn("ion_frigate", Vector2(-300, 440)))
	var dd := _spawn("destroyer", Vector2(-330, 500), "Hammer of Ceres")
	line.append(dd)
	_spawn("support", Vector2(-200, 430))
	_spawn("probe", Vector2(700, -500))
	units[line[1]]["hp"] = 1100.0
	units[line[2]]["hp"] = 640.0
	units[line[2]]["status"] = "Under attack"
	units[wing[3]]["hp"] = 90.0
	units[dd]["veterancy"] = 2
	units[dd]["kills"] = 14
	units[dd]["shield"] = 900.0
	units[ms]["docked"] = 5
	units[carrier]["docked"] = 8
	groups[1] = line.duplicate()
	groups[2] = wing.duplicate()
	groups[3] = screen.duplicate()
	groups[5] = [ms]
	for id in line:
		units[id]["group"] = 1
		units[id]["formation"] = "wall"
	for id in wing:
		units[id]["group"] = 2
		units[id]["formation"] = "claw"
		units[id]["stance"] = "aggressive"
	for id in screen:
		units[id]["group"] = 3
	units[ms]["group"] = 5
	queues[ms] = [_job("frigate", 0.62), _job("harvester"), _job("interceptor"), _job("interceptor")]
	queues[carrier] = [_job("bomber", 0.3), _job("corvette")]
	research_active = ["ion_cannons"]
	tech_state["ion_cannons"] = "active"
	tech_progress["ion_cannons"] = 0.41
	research_queue = ["shield_lattice", "deep_scan"]
	tech_state["shield_lattice"] = "queued"
	tech_state["deep_scan"] = "queued"
	selected = line.duplicate()


func _job(type: String, progress: float = 0.0) -> Dictionary:
	next_job += 1
	return {"uid": next_job, "type": type, "progress": progress, "paused": false, "count": 1}


func _spawn(type: String, pos: Vector2, unit_name: String = "") -> int:
	var t: Dictionary = TYPES[type]
	var id := next_id
	next_id += 1
	units[id] = {"id": id, "type": type, "name": unit_name if not unit_name.is_empty() else t["name"], "class": t["class"], "icon": SD2Icons.for_class(type if SD2Icons.has(type) else t["class"]),
		"owner": 0, "relation": "own", "hp": float(t["hp"]), "hp_max": float(t["hp"]), "shield": float(t["shield"]), "shield_max": float(t["shield"]),
		"energy": 100.0, "energy_max": 100.0, "status": "Idle", "order": "", "group": 0, "stance": "neutral", "formation": "delta", "squad": "",
		"veterancy": 0, "kills": 0, "cargo": {}, "cargo_max": 200 if type == "harvester" else 0, "docked": 0, "dock_max": {"mothership": 40, "carrier": 20, "support": 6}.get(type, 0),
		"building": "", "speed": t["speed"], "dps": t["dps"], "range": t["range"], "abilities": [], "pos": Vector3(pos.x, 0, pos.y)}
	order.append(id)
	return id


func _refresh_tech() -> void:
	for t in TECH:
		var id: String = t["id"]
		if tech_state[id] in ["done", "active", "queued"]:
			continue
		var open := true
		for r in t["requires"]:
			if tech_state.get(r, "locked") != "done":
				open = false
		tech_state[id] = "available" if open else "locked"


## Run the pretend game forward.
func tick(delta: float) -> void:
	if paused:
		return
	var dt := delta * speed
	time += dt
	for k in res:
		res[k] += rates[k] / 60.0 * dt
	for pid in queues.keys():
		var q: Array = queues[pid]
		if not units.has(pid):
			continue
		if q.is_empty():
			units[pid]["building"] = ""
			continue
		var job: Dictionary = q[0]
		units[pid]["building"] = job["type"]
		if job["paused"]:
			continue
		job["progress"] += dt / maxf(float(TYPES[job["type"]]["time"]), 1.0)
		if job["progress"] >= 1.0:
			q.pop_front()
			var p: Vector3 = units[pid]["pos"]
			var nid := _spawn(job["type"], Vector2(p.x + rng.randf_range(-60, 60), p.z + rng.randf_range(40, 90)))
			if repeat.get(pid, false):
				q.append(_job(job["type"]))
			if bridge != null:
				bridge.push_alert("build_done", "%s ready" % TYPES[job["type"]]["name"], "good", Vector2(p.x, p.z), nid)
	for id in research_active.duplicate():
		var t := _tech(id)
		tech_progress[id] += dt / maxf(float(t["time"]), 1.0)
		if tech_progress[id] >= 1.0:
			tech_progress[id] = 1.0
			tech_state[id] = "done"
			research_active.erase(id)
			_refresh_tech()
			if bridge != null:
				bridge.push_alert("research_done", "Research complete: %s" % t["name"], "good")
				bridge.notify("tech")
	while research_active.size() < _slots() and not research_queue.is_empty():
		var nxt: String = research_queue.pop_front()
		research_active.append(nxt)
		tech_state[nxt] = "active"
	alert_clock -= dt
	if alert_clock <= 0.0 and bridge != null:
		alert_clock = rng.randf_range(14.0, 26.0)
		var which := rng.randi() % 3
		if which == 0:
			bridge.push_alert("under_attack", "Harvesters under attack", "danger", Vector2(260, -260))
		elif which == 1:
			bridge.push_alert("contact", "Unknown contacts on long-range sensors", "warn", Vector2(900, 620))
		else:
			bridge.push_alert("field_low", "Ore field nearly mined out", "info", Vector2(300, -300))


func _slots() -> int:
	var n := 1
	for id in order:
		if units.has(id) and units[id]["type"] == "research_ship":
			n += 1
	return n


func _tech(id: String) -> Dictionary:
	for t in TECH:
		if t["id"] == id:
			return t
	return {}


# ---------------------------------------------------------------------------
# Provider: what the interface reads

func ui_resources() -> Array:
	var out := []
	for r in RES:
		var d: Dictionary = r.duplicate()
		d["amount"] = res[r["id"]]
		d["rate"] = rates[r["id"]]
		d["cap"] = 0
		out.append(d)
	return out


func ui_supply() -> Dictionary:
	var used := 0
	for id in order:
		if units.has(id):
			used += int(TYPES[units[id]["type"]]["supply"])
	var queued := 0
	for pid in queues:
		for job in queues[pid]:
			queued += int(TYPES[job["type"]]["supply"])
	return {"used": used, "cap": 120, "queued": queued}


func ui_clock() -> Dictionary:
	return {"time": time + 754.0, "speed": speed, "paused": paused, "mission": "The Long Dark"}


func ui_player() -> Dictionary:
	return {"name": "Commander", "faction": "Solborn", "color": SD2UI.REL_OWN}


func ui_selection() -> Array:
	return selected.filter(func(id): return units.has(id))


func ui_unit(id: Variant) -> Dictionary:
	return units.get(id, {})


func ui_units() -> Array:
	return order.filter(func(id): return units.has(id))


func ui_unit_types() -> Array:
	return TYPES.keys()


func ui_unit_type(type: String) -> Dictionary:
	if not TYPES.has(type):
		return {}
	var d: Dictionary = TYPES[type].duplicate()
	d["id"] = type
	d["icon"] = SD2Icons.for_class(type if SD2Icons.has(type) else d["class"])
	for k in ["requires", "strong", "weak"]:
		if not d.has(k):
			d[k] = []
	if not d.has("limit"):
		d["limit"] = 0
	return d


func ui_commands() -> Array:
	var sel := ui_selection()
	if sel.is_empty():
		return []
	var has := {}
	for id in sel:
		has[units[id]["type"]] = true
	var only_civil := true
	for type in has:
		if int(TYPES[type]["dps"]) > 0:
			only_civil = false
	var ids := ["move"]
	if not only_civil:
		ids += ["attack", "guard", "patrol"]
	ids += ["stop", "hold"]
	if has.has("harvester"):
		ids.append("harvest")
	if has.has("support"):
		ids.append("repair")
	if not (has.has("mothership") and has.size() == 1):
		ids.append("dock")
	if has.has("mothership") or has.has("carrier"):
		ids += ["launch", "rally"]
	ids.append("hyperspace")
	ids.append("scuttle")
	var out := []
	for id in ids:
		var c: Dictionary = ORDERS[id].duplicate()
		c["id"] = id
		c["enabled"] = true
		c["active"] = pending_order == id
		c["group"] = "orders"
		if id == "hyperspace" and res["gas"] < 300.0:
			c["enabled"] = false
			c["reason"] = "Not enough gas"
		if id == "scuttle" and has.has("mothership"):
			c["enabled"] = false
			c["reason"] = "The Mothership cannot be scuttled"
		out.append(c)
	if not only_civil:
		var stance: String = units[sel[0]]["stance"]
		for s in STANCES:
			var c: Dictionary = s.duplicate()
			c["id"] = "stance:" + s["id"]
			c["enabled"] = true
			c["active"] = stance == s["id"]
			c["group"] = "stance"
			c["targeted"] = false
			out.append(c)
		if sel.size() > 1:
			var subs := []
			var form: String = units[sel[0]]["formation"]
			for f in FORMATIONS:
				var c: Dictionary = f.duplicate()
				c["id"] = "formation:" + f["id"]
				c["enabled"] = true
				c["active"] = form == f["id"]
				c["targeted"] = false
				subs.append(c)
			out.append({"id": "formation", "name": "Formation", "icon": "formation", "key": "sd2_formation", "desc": "Choose how the group flies together.", "enabled": true, "active": false, "targeted": false, "group": "stance", "sub": subs})
	return out


func ui_producers() -> Array:
	var out := []
	for id in order:
		if not units.has(id):
			continue
		var type: String = units[id]["type"]
		if type != "mothership" and type != "carrier":
			continue
		var options := ["harvester", "probe", "interceptor", "bomber", "corvette", "minelayer", "frigate", "ion_frigate", "support", "gun_platform"]
		if type == "mothership":
			options += ["refinery", "research_ship", "sensor_array", "carrier", "destroyer", "battlecruiser"]
		var q := []
		for job in queues.get(id, []):
			var j: Dictionary = job.duplicate()
			j["remaining"] = (1.0 - float(job["progress"])) * float(TYPES[job["type"]]["time"])
			q.append(j)
		out.append({"id": id, "name": units[id]["name"], "type": type, "icon": units[id]["icon"], "options": options, "queue": q,
			"queue_max": 8 if type == "mothership" else 5, "repeat": repeat.get(id, false), "rally": null})
	return out


func ui_build_option(producer_id: Variant, type: String) -> Dictionary:
	var t: Dictionary = TYPES.get(type, {})
	var missing := []
	for r in t.get("requires", []):
		if tech_state.get(r, "locked") != "done":
			missing.append(r)
	var count := 0
	for id in order:
		if units.has(id) and units[id]["type"] == type:
			count += 1
	var limit := int(t.get("limit", 0))
	var out := {"ok": true, "reason": "", "missing": missing, "count": count, "limit": limit}
	if not missing.is_empty():
		out["ok"] = false
		out["reason"] = "Needs research: " + ", ".join(missing.map(func(m): return _tech(m).get("name", m)))
	elif limit > 0 and count >= limit:
		out["ok"] = false
		out["reason"] = "Limit reached (%d)" % limit
	elif queues.get(producer_id, []).size() >= (8 if units.get(producer_id, {}).get("type", "") == "mothership" else 5):
		out["ok"] = false
		out["reason"] = "Build queue is full"
	else:
		var sup := ui_supply()
		if int(sup["used"]) + int(sup["queued"]) + int(t.get("supply", 0)) > int(sup["cap"]):
			out["ok"] = false
			out["reason"] = "Not enough fleet supply"
	return out


func ui_tech() -> Array:
	var out := []
	for t in TECH:
		var d: Dictionary = t.duplicate()
		d["state"] = tech_state[t["id"]]
		d["progress"] = tech_progress[t["id"]]
		d["icon"] = "tech_" + str(t["branch"]) if SD2Icons.has("tech_" + str(t["branch"])) else "science"
		out.append(d)
	return out


func ui_research() -> Dictionary:
	return {"active": research_active.duplicate(), "queue": research_queue.duplicate(), "slots": _slots(), "branches": BRANCHES}


func ui_groups() -> Array:
	var out := []
	for n in groups:
		var ids: Array = groups[n].filter(func(id): return units.has(id))
		if ids.is_empty():
			continue
		var hp := 0.0
		var top := ""
		var top_hp := -1.0
		for id in ids:
			hp += units[id]["hp"] / units[id]["hp_max"]
			if units[id]["hp_max"] > top_hp:
				top_hp = units[id]["hp_max"]
				top = units[id]["icon"]
		out.append({"n": n, "count": ids.size(), "icon": top, "hp": hp / ids.size(), "busy": false})
	out.sort_custom(func(a, b): return a["n"] < b["n"])
	return out


func ui_contacts() -> Array:
	var out := []
	for id in order:
		if not units.has(id):
			continue
		var u: Dictionary = units[id]
		var big: bool = u["hp_max"] >= 2000.0
		out.append({"id": id, "pos": Vector2(u["pos"].x, u["pos"].z), "kind": "capital" if big else "ship", "relation": "own", "size": 2.2 if u["type"] == "mothership" else (1.4 if big else 1.0), "selected": selected.has(id)})
	var foes := [Vector2(900, 620), Vector2(940, 660), Vector2(980, 600), Vector2(1010, 700), Vector2(860, 690), Vector2(1100, 640)]
	for i in foes.size():
		out.append({"id": -1 - i, "pos": foes[i] + Vector2(sin(time * 0.3 + i), cos(time * 0.2 + i)) * 12.0, "kind": "capital" if i == 5 else "ship", "relation": "enemy", "size": 1.6 if i == 5 else 1.0, "selected": false})
	for f in [Vector2(280, -280), Vector2(-700, -520), Vector2(620, 480), Vector2(-960, 300), Vector2(1250, -260)]:
		out.append({"id": 0, "pos": f, "kind": "resource", "relation": "resource", "size": 1.5, "selected": false})
	out.append({"id": 0, "pos": Vector2(-1100, -900), "kind": "station", "relation": "neutral", "size": 1.8, "selected": false})
	out.append({"id": 0, "pos": Vector2(1150, 760), "kind": "objective", "relation": "enemy", "size": 1.6, "selected": false})
	return out


func ui_map() -> Dictionary:
	var c := cam
	var foot := PackedVector2Array([c + Vector2(-340, -210), c + Vector2(340, -210), c + Vector2(240, 190), c + Vector2(-240, 190)])
	return {"center": Vector2.ZERO, "radius": 1500.0, "camera": foot, "fog": true}


func ui_objectives() -> Array:
	return [
		{"id": "gather", "text": "Stockpile 3,000 ore", "done": res["ore"] >= 3000.0, "failed": false, "optional": false, "progress": clampf(res["ore"] / 3000.0, 0.0, 1.0), "detail": "%s / 3,000" % SD2UI.amount(res["ore"])},
		{"id": "research", "text": "Research Ion Cannons", "done": tech_state["ion_cannons"] == "done", "failed": false, "optional": false, "progress": tech_progress["ion_cannons"], "detail": ""},
		{"id": "destroy", "text": "Destroy the raider outpost", "done": false, "failed": false, "optional": false, "progress": -1.0, "detail": ""},
		{"id": "harv", "text": "Lose no harvesters", "done": false, "failed": false, "optional": true, "progress": -1.0, "detail": ""},
	]


func ui_world_to_screen(pos: Vector3) -> Dictionary:
	return {"pos": Vector2(960 + (pos.x - cam.x) * 1.2, 540 + (pos.z - cam.y) * 1.2), "visible": true}


func ui_saves() -> Array:
	return [
		{"slot": "auto", "name": "Autosave", "mission": "The Long Dark", "time": 1798190000, "played": 5120, "auto": true},
		{"slot": "1", "name": "Before the outpost", "mission": "The Long Dark", "time": 1798180000, "played": 4310, "auto": false},
		{"slot": "2", "name": "First jump", "mission": "Cold Start", "time": 1798100000, "played": 1260, "auto": false},
	]


func ui_stats() -> Dictionary:
	return {"title": "The Long Dark", "victory": true, "lines": [
		{"name": "Mission time", "value": SD2UI.clock(time + 754.0)}, {"name": "Ships built", "value": "47"}, {"name": "Ships lost", "value": "9"},
		{"name": "Enemy ships destroyed", "value": "63"}, {"name": "Ore harvested", "value": "18,420"}, {"name": "Research completed", "value": "11 of 22"}]}


# ---------------------------------------------------------------------------
# Provider: what the interface asks for

func ui_command(id: String, args: Dictionary) -> void:
	log.append([id, args.duplicate()])
	match id:
		"select":
			var ids: Array = args.get("ids", [])
			if args.get("toggle", false):
				for i in ids:
					if selected.has(i):
						selected.erase(i)
					else:
						selected.append(i)
			elif args.get("add", false):
				for i in ids:
					if not selected.has(i):
						selected.append(i)
			else:
				selected = ids.duplicate()
			pending_order = ""
		"select_type":
			selected = selected.filter(func(i): return units.has(i) and units[i]["type"] == args.get("type", ""))
		"select_all":
			selected = order.filter(func(i): return units.has(i))
		"select_army":
			selected = order.filter(func(i): return units.has(i) and int(TYPES[units[i]["type"]]["dps"]) > 0 and units[i]["type"] != "mothership")
		"select_idle":
			selected = order.filter(func(i): return units.has(i) and units[i]["status"] == "Idle" and units[i]["type"] == "harvester")
		"focus":
			if units.has(args.get("id")):
				var p: Vector3 = units[args["id"]]["pos"]
				cam = Vector2(p.x, p.z)
		"camera_to":
			cam = args.get("pos", cam)
		"camera_home":
			cam = Vector2.ZERO
		"order":
			var o: String = args.get("order", "")
			if ORDERS.get(o, {}).get("targeted", false):
				pending_order = o
			else:
				pending_order = ""
				_apply_order(o)
		"order_at":
			if not pending_order.is_empty():
				_apply_order(pending_order)
				pending_order = ""
		"order_cancel":
			pending_order = ""
		"stance":
			for i in ui_selection():
				units[i]["stance"] = args.get("value", "neutral")
		"formation":
			for i in ui_selection():
				units[i]["formation"] = args.get("value", "delta")
		"build":
			var pid: Variant = args.get("producer")
			var type: String = args.get("type", "")
			for n in int(args.get("count", 1)):
				if not ui_build_option(pid, type)["ok"]:
					break
				var cost: Dictionary = TYPES[type]["cost"]
				var can := true
				for k in cost:
					if res[k] < float(cost[k]):
						can = false
				if not can:
					if bridge != null:
						bridge.push_alert("no_funds", "Not enough resources for %s" % TYPES[type]["name"], "warn")
					break
				for k in cost:
					res[k] -= float(cost[k])
				if not queues.has(pid):
					queues[pid] = []
				queues[pid].append(_job(type))
		"build_cancel":
			var q: Array = queues.get(args.get("producer"), [])
			for i in q.size():
				if q[i]["uid"] == args.get("uid"):
					var cost: Dictionary = TYPES[q[i]["type"]]["cost"]
					for k in cost:
						res[k] += float(cost[k])
					q.remove_at(i)
					break
		"build_move":
			var q: Array = queues.get(args.get("producer"), [])
			for i in q.size():
				if q[i]["uid"] == args.get("uid"):
					var job: Dictionary = q[i]
					q.remove_at(i)
					q.insert(clampi(int(args.get("to", 0)), 0, q.size()), job)
					break
		"build_pause":
			var q: Array = queues.get(args.get("producer"), [])
			if not q.is_empty():
				q[0]["paused"] = args.get("on", true)
		"build_repeat":
			repeat[args.get("producer")] = args.get("on", true)
		"research":
			var tid: String = args.get("id", "")
			if tech_state.get(tid, "") == "available":
				var t := _tech(tid)
				for k in t["cost"]:
					if res[k] < float(t["cost"][k]):
						if bridge != null:
							bridge.push_alert("no_funds", "Not enough resources for %s" % t["name"], "warn")
						return
				for k in t["cost"]:
					res[k] -= float(t["cost"][k])
				if research_active.size() < _slots():
					research_active.append(tid)
					tech_state[tid] = "active"
				else:
					research_queue.append(tid)
					tech_state[tid] = "queued"
				if bridge != null:
					bridge.notify("tech")
		"research_cancel":
			var tid: String = args.get("id", "")
			if tech_state.get(tid, "") in ["active", "queued"]:
				research_active.erase(tid)
				research_queue.erase(tid)
				var t := _tech(tid)
				for k in t["cost"]:
					res[k] += float(t["cost"][k])
				tech_progress[tid] = 0.0
				tech_state[tid] = "available"
				if bridge != null:
					bridge.notify("tech")
		"research_move":
			var tid: String = args.get("id", "")
			if research_queue.has(tid):
				research_queue.erase(tid)
				research_queue.insert(clampi(int(args.get("to", 0)), 0, research_queue.size()), tid)
		"group_select":
			var ids: Array = groups.get(int(args.get("n", 0)), []).filter(func(i): return units.has(i))
			if args.get("add", false):
				for i in ids:
					if not selected.has(i):
						selected.append(i)
			elif not ids.is_empty():
				selected = ids
		"group_set":
			var n := int(args.get("n", 0))
			for i in order:
				if units.has(i) and units[i]["group"] == n:
					units[i]["group"] = 0
			groups[n] = ui_selection()
			for i in groups[n]:
				units[i]["group"] = n
		"group_add":
			var n := int(args.get("n", 0))
			if not groups.has(n):
				groups[n] = []
			for i in ui_selection():
				if not groups[n].has(i):
					groups[n].append(i)
					units[i]["group"] = n
		"pause":
			paused = args.get("on", not paused)
		"speed":
			speed = clampf(float(args.get("value", 1.0)), 0.25, 8.0)
		"sensors":
			sensors = args.get("on", not sensors)
		"rename":
			if units.has(args.get("id")):
				units[args["id"]]["name"] = str(args.get("name", ""))
		"retire":
			for i in args.get("ids", []):
				if units.has(i) and units[i]["type"] != "mothership":
					units.erase(i)
					selected.erase(i)


func _apply_order(o: String) -> void:
	var text: String = {"move": "Moving", "attack": "Attacking", "guard": "Guarding", "patrol": "Patrolling", "stop": "Idle", "hold": "Holding position",
		"harvest": "Harvesting ore", "dock": "Docking", "launch": "Launching", "repair": "Repairing", "hyperspace": "Charging jump", "rally": "", "scuttle": "Scuttling"}.get(o, "")
	if o == "hyperspace":
		res["gas"] -= 300.0
	for i in ui_selection():
		if not text.is_empty():
			units[i]["status"] = text
		units[i]["order"] = "" if o == "stop" else o
