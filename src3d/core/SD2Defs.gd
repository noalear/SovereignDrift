## SD2Defs -- the registry of unit definitions (plain Dictionaries).
##
## Core registers a small base roster so the game always runs; the fleet
## module (src3d/fleet) registers the real catalog over it with
## register_unit().  Everything that needs a ship number reads it from here.
##
## Unit def keys (all optional except id):
##   id, name, desc
##   class     "fighter" | "corvette" | "frigate" | "capital" | "mothership"
##             | "utility" | "platform"
##   role      free text for UI grouping ("strike", "support", "harvest"...)
##   hp, armor (flat damage soak per hit)
##   speed, accel, turn (rad/s), radius (selection + hit size)
##   cost (RU), build_time (s), pop
##   sensor    sight range
##   strike    true = flies attack runs instead of holding at range
##   weapons   Array of weapon defs:
##               {id, kind: "gun"|"beam"|"missile"|"flak"|"ion",
##                damage, cooldown, range, speed (0/absent = instant beam),
##                arc (cos of half-angle off the bow; -1 = turret),
##                homing (rad/s), burst, vs: {class: multiplier}, color}
##   builds    Array of unit ids this unit can build
##   abilities Array of strings; modules give them meaning
##   requires  Array of tech ids (checked by build filters)
##   model     a hint for the fx module's model factory
##   hold      docking capacity (fleet module)
class_name SD2Defs
extends RefCounted

const RACES := ["solborn", "ephyri", "skethra", "pirate"]
const CLASSES := ["fighter", "corvette", "frigate", "capital", "mothership", "utility", "platform"]
## Bigger first, for formations and target priority.
const CLASS_RANK := {"mothership": 6, "capital": 5, "frigate": 4, "platform": 3,
	"corvette": 2, "utility": 1, "fighter": 0}

static var units: Dictionary = {}
static var _base_done := false


static func register_unit(def: Dictionary) -> void:
	assert(def.has("id"))
	units[def["id"]] = _filled(def)


static func unit(id: String) -> Dictionary:
	ensure_base()
	return units.get(id, {})


static func has_unit(id: String) -> bool:
	ensure_base()
	return units.has(id)


static func all_ids() -> Array:
	ensure_base()
	return units.keys()


## Defaults for every key core reads, so the sim never has to guess.
static func _filled(def: Dictionary) -> Dictionary:
	var d := def.duplicate(true)
	var klass: String = d.get("class", "fighter")
	d["class"] = klass
	if not d.has("name"):
		d["name"] = str(d["id"]).capitalize()
	var big: int = CLASS_RANK.get(klass, 0)
	if not d.has("hp"): d["hp"] = 100.0 * (1 + big * big)
	if not d.has("armor"): d["armor"] = 0.0
	if not d.has("speed"): d["speed"] = 100.0 / (1.0 + big)
	if not d.has("accel"): d["accel"] = float(d["speed"]) * 0.6
	if not d.has("turn"): d["turn"] = 3.0 / (1.0 + big)
	if not d.has("radius"): d["radius"] = 2.0 + big * big * 2.0
	if not d.has("cost"): d["cost"] = 50.0
	if not d.has("build_time"): d["build_time"] = 10.0
	if not d.has("pop"): d["pop"] = 1
	if not d.has("sensor"): d["sensor"] = 900.0
	if not d.has("strike"): d["strike"] = klass == "fighter" or klass == "corvette"
	if not d.has("weapons"): d["weapons"] = []
	if not d.has("builds"): d["builds"] = []
	if not d.has("abilities"): d["abilities"] = []
	if not d.has("requires"): d["requires"] = []
	if not d.has("role"): d["role"] = "combat"
	if not d.has("model"): d["model"] = str(d["id"])
	return d


## The base roster: enough for a skirmish.  The fleet module replaces and
## extends these ids; keep the ids stable ("mothership", "scout",
## "interceptor", "bomber", "corvette", "frigate", "destroyer", "collector").
static func ensure_base() -> void:
	if _base_done:
		return
	_base_done = true
	var gun := {"id": "autocannon", "kind": "gun", "damage": 7.0, "cooldown": 0.22,
		"range": 200.0, "speed": 640.0, "arc": 0.88, "vs": {"fighter": 1.5, "capital": 0.5, "mothership": 0.4}}
	var bomb := {"id": "plasma_bomb", "kind": "missile", "damage": 150.0, "cooldown": 3.2,
		"range": 240.0, "speed": 170.0, "arc": 0.9, "homing": 0.6,
		"vs": {"fighter": 0.15, "corvette": 0.35}}
	var turret := {"id": "turret", "kind": "gun", "damage": 16.0, "cooldown": 0.5,
		"range": 300.0, "speed": 420.0, "arc": -1.0, "vs": {"fighter": 0.55}}
	var cannon := {"id": "mass_driver", "kind": "gun", "damage": 46.0, "cooldown": 1.3,
		"range": 480.0, "speed": 380.0, "arc": -1.0, "vs": {"fighter": 0.3}}
	var ion := {"id": "ion_beam", "kind": "ion", "damage": 300.0, "cooldown": 5.0,
		"range": 620.0, "arc": 0.96, "vs": {"fighter": 0.05, "corvette": 0.2}}
	var flak := {"id": "flak", "kind": "flak", "damage": 9.0, "cooldown": 0.3,
		"range": 260.0, "speed": 600.0, "arc": -1.0, "vs": {"capital": 0.3, "mothership": 0.3}}
	var defs := [
		{"id": "mothership", "name": "Mothership", "class": "mothership", "role": "command",
			"hp": 30000.0, "armor": 4.0, "speed": 9.0, "accel": 2.0, "turn": 0.08,
			"radius": 110.0, "cost": 0.0, "build_time": 0.0, "pop": 0, "sensor": 1600.0,
			"weapons": [turret, turret, flak, flak, cannon],
			"builds": ["scout", "interceptor", "bomber", "corvette", "frigate", "destroyer", "collector"],
			"abilities": ["build", "dock", "dropoff", "research", "hyperspace"], "hold": 40},
		{"id": "scout", "name": "Scout", "class": "fighter", "role": "recon",
			"hp": 70.0, "speed": 190.0, "accel": 170.0, "turn": 3.4, "radius": 2.2,
			"cost": 35.0, "build_time": 5.0, "sensor": 1700.0,
			"weapons": [{"id": "light_gun", "kind": "gun", "damage": 3.0, "cooldown": 0.3,
				"range": 150.0, "speed": 520.0, "arc": 0.94}]},
		{"id": "interceptor", "name": "Interceptor", "class": "fighter", "role": "strike",
			"hp": 130.0, "speed": 150.0, "accel": 130.0, "turn": 3.0, "radius": 2.6,
			"cost": 55.0, "build_time": 7.0, "weapons": [gun]},
		{"id": "bomber", "name": "Bomber", "class": "fighter", "role": "strike",
			"hp": 300.0, "speed": 105.0, "accel": 80.0, "turn": 2.1, "radius": 3.2, "prefers": ["frigate", "capital", "mothership", "platform"],
			"cost": 85.0, "build_time": 10.0, "weapons": [bomb]},
		{"id": "corvette", "name": "Heavy Corvette", "class": "corvette", "role": "escort",
			"hp": 620.0, "armor": 1.0, "speed": 85.0, "accel": 50.0, "turn": 1.7, "radius": 6.0,
			"cost": 140.0, "build_time": 14.0, "pop": 2, "weapons": [turret, turret]},
		{"id": "frigate", "name": "Assault Frigate", "class": "frigate", "role": "line",
			"hp": 3600.0, "armor": 2.0, "speed": 42.0, "accel": 14.0, "turn": 0.55, "radius": 18.0,
			"cost": 420.0, "build_time": 30.0, "pop": 4, "strike": false,
			"abilities": ["hyperspace"],
			"weapons": [cannon, cannon, turret, turret]},
		{"id": "destroyer", "name": "Destroyer", "class": "capital", "role": "line",
			"hp": 11000.0, "armor": 4.0, "speed": 26.0, "accel": 7.0, "turn": 0.28, "radius": 38.0,
			"cost": 1250.0, "build_time": 70.0, "pop": 8, "strike": false,
			"abilities": ["hyperspace"],
			"weapons": [ion, cannon, cannon, turret, turret, flak]},
		{"id": "collector", "name": "Resource Collector", "class": "utility", "role": "harvest",
			"hp": 900.0, "speed": 55.0, "accel": 30.0, "turn": 1.2, "radius": 8.0,
			"cost": 180.0, "build_time": 16.0, "pop": 2, "strike": false,
			"abilities": ["harvest", "repair"]},
	]
	for d in defs:
		if not units.has(d["id"]):
			register_unit(d)
