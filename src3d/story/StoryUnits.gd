## SD2StoryUnits -- the campaign's cast of hulls.
##
## Missions name hulls in story terms ("harvester", "ion_frigate",
## "anchor_spinner").  resolve() turns a story hull into a unit def id the
## game has: the fleet catalog's own ship when there is one, otherwise a
## stand-in registered here so the campaign always runs, even on core's
## base roster alone.  Story-only objects (arks, anchors, pearls, the
## Spindle) are always ours; their "model" hint tells the art module what
## to draw.
class_name SD2StoryUnits
extends RefCounted

## Story hull -> ids the fleet catalog might use for it, best first.
const ALIASES := {
	"mothership": ["mothership"],
	"harvester": ["harvester", "collector", "resource_collector"],
	"refinery": ["refinery", "resource_controller", "controller", "refinery_ship"],
	"research_ship": ["research_vessel", "research_ship", "science_ship", "lab_ship"],
	"probe": ["probe", "sensor_probe"],
	"scout": ["scout"],
	"interceptor": ["interceptor"],
	"bomber": ["bomber", "attack_bomber"],
	"corvette": ["corvette", "heavy_corvette", "light_corvette"],
	"salvager": ["salvager", "salvage_corvette", "salvage"],
	"repair_corvette": ["repair_corvette", "repair_ship", "repair"],
	"frigate": ["frigate", "assault_frigate"],
	"ion_frigate": ["lance_frigate", "ion_frigate", "ion_cannon_frigate"],
	"destroyer": ["destroyer"],
	"carrier": ["carrier"],
	"cruiser": ["battlecruiser", "cruiser", "heavy_cruiser"],
	"platform": ["gun_platform", "platform", "defense_platform"],
}

const _BEAM := {"id": "ephyri_lance", "kind": "beam", "damage": 34.0, "cooldown": 0.9, "range": 420.0, "arc": -1.0, "vs": {"fighter": 0.6, "corvette": 0.8}, "color": Color(0.4, 1.0, 0.8)}
const _SPARK := {"id": "ephyri_spark", "kind": "beam", "damage": 9.0, "cooldown": 0.5, "range": 200.0, "arc": 0.9, "color": Color(0.4, 1.0, 0.8)}
const _TURRET := {"id": "turret", "kind": "gun", "damage": 16.0, "cooldown": 0.5, "range": 300.0, "speed": 420.0, "arc": -1.0, "vs": {"fighter": 0.7}}
const _CANNON := {"id": "mass_driver", "kind": "gun", "damage": 46.0, "cooldown": 1.3, "range": 480.0, "speed": 380.0, "arc": -1.0, "vs": {"fighter": 0.3}}
const _FLAK := {"id": "flak", "kind": "flak", "damage": 9.0, "cooldown": 0.3, "range": 260.0, "speed": 600.0, "arc": -1.0, "vs": {"capital": 0.3, "mothership": 0.3}}
const _ION := {"id": "ion_beam", "kind": "ion", "damage": 300.0, "cooldown": 5.0, "range": 620.0, "arc": 0.96, "vs": {"fighter": 0.05, "corvette": 0.2}}
const _LANCE := {"id": "strand_lance", "kind": "ion", "damage": 1500.0, "cooldown": 9.0, "range": 1100.0, "arc": 0.9, "vs": {"fighter": 0.02, "corvette": 0.1}, "color": Color(1.0, 0.3, 0.2)}

## Stand-ins and story-only hulls.  Registered as "story_<hull>".
const DEFS := {
	# --- stand-ins for fleet ships the catalog may not have yet
	"harvester": {"name": "Harvester", "class": "utility", "role": "harvest", "hp": 900.0, "speed": 60.0, "radius": 8.0, "cost": 160.0, "build_time": 14.0, "pop": 2, "abilities": ["harvest"]},
	"refinery": {"name": "Refinery Ship", "class": "utility", "role": "support", "hp": 5000.0, "speed": 24.0, "radius": 24.0, "cost": 500.0, "build_time": 35.0, "pop": 4, "abilities": ["dropoff"]},
	"research_ship": {"name": "Research Ship", "class": "utility", "role": "support", "hp": 2400.0, "speed": 30.0, "radius": 16.0, "cost": 300.0, "build_time": 25.0, "pop": 3, "abilities": ["research"]},
	"probe": {"name": "Probe", "class": "utility", "role": "recon", "hp": 60.0, "speed": 260.0, "accel": 200.0, "radius": 2.0, "cost": 40.0, "build_time": 6.0, "sensor": 2400.0},
	"salvager": {"name": "Salvage Corvette", "class": "corvette", "role": "support", "hp": 500.0, "speed": 95.0, "radius": 6.0, "cost": 150.0, "build_time": 14.0, "pop": 2, "abilities": ["salvage", "capture"]},
	"repair_corvette": {"name": "Repair Corvette", "class": "corvette", "role": "support", "hp": 500.0, "speed": 90.0, "radius": 6.0, "cost": 160.0, "build_time": 14.0, "pop": 2, "abilities": ["repair"]},
	"ion_frigate": {"name": "Ion Cannon Frigate", "class": "frigate", "role": "line", "hp": 3000.0, "armor": 2.0, "speed": 38.0, "radius": 18.0, "cost": 520.0, "build_time": 36.0, "pop": 4, "strike": false, "weapons": [_ION]},
	"carrier": {"name": "Carrier", "class": "capital", "role": "support", "hp": 14000.0, "armor": 3.0, "speed": 22.0, "radius": 44.0, "cost": 1400.0, "build_time": 80.0, "pop": 8, "strike": false, "weapons": [_FLAK, _FLAK, _TURRET]},
	"cruiser": {"name": "Heavy Cruiser", "class": "capital", "role": "line", "hp": 22000.0, "armor": 5.0, "speed": 20.0, "radius": 52.0, "cost": 2400.0, "build_time": 110.0, "pop": 12, "strike": false, "weapons": [_CANNON, _CANNON, _CANNON, _CANNON, _ION, _FLAK]},
	"platform": {"name": "Gun Platform", "class": "platform", "hp": 1800.0, "armor": 2.0, "speed": 0.0, "radius": 9.0, "weapons": [_TURRET, _TURRET]},
	# --- Solborn civil hulls
	"ark": {"name": "Ark", "class": "capital", "role": "civil", "hp": 9000.0, "armor": 2.0, "speed": 24.0, "radius": 45.0, "strike": false},
	"tug": {"name": "Yard Tug", "class": "utility", "role": "civil", "hp": 300.0, "speed": 60.0, "radius": 5.0},
	"shipyard": {"name": "Ceres Yards", "class": "platform", "role": "civil", "hp": 20000.0, "armor": 3.0, "speed": 0.0, "radius": 90.0},
	"transport": {"name": "Barge", "class": "utility", "role": "civil", "hp": 1500.0, "speed": 45.0, "radius": 14.0},
	"drone": {"name": "Target Drone", "class": "fighter", "hp": 60.0, "speed": 80.0, "radius": 2.5, "strike": false},
	"station": {"name": "Station", "class": "platform", "hp": 26000.0, "armor": 4.0, "speed": 0.0, "radius": 70.0, "weapons": [_CANNON, _CANNON, _CANNON, _FLAK, _FLAK]},
	# --- Ephyri
	"tide_ship": {"name": "Tide Ship", "class": "capital", "hp": 14000.0, "armor": 3.0, "speed": 30.0, "radius": 40.0, "strike": false, "weapons": [_BEAM, _BEAM]},
	"bloom_ship": {"name": "Bloom Ship", "class": "capital", "hp": 16000.0, "armor": 3.0, "speed": 24.0, "radius": 48.0, "strike": false},
	"ephyra_pod": {"name": "Ephyra Pod", "class": "utility", "hp": 800.0, "speed": 50.0, "radius": 4.0},
	"sentinel": {"name": "Sentinel", "class": "fighter", "hp": 160.0, "speed": 140.0, "radius": 2.6, "weapons": [_SPARK]},
	"warden": {"name": "Warden", "class": "frigate", "hp": 5200.0, "armor": 4.0, "speed": 34.0, "radius": 20.0, "strike": false, "weapons": [_BEAM, _BEAM, _SPARK]},
	"memory_pearl": {"name": "Memory Pearl", "class": "platform", "hp": 6000.0, "speed": 0.0, "radius": 14.0, "abilities": ["story_cargo"]},
	# --- Skethra and the Loom
	"anchor_fragment": {"name": "Anchor Fragment", "class": "platform", "hp": 6000.0, "speed": 0.0, "radius": 12.0, "abilities": ["story_cargo"]},
	"data_core": {"name": "Data Core", "class": "platform", "hp": 3000.0, "speed": 0.0, "radius": 8.0, "abilities": ["story_cargo"]},
	"spinner": {"name": "Spinner", "class": "frigate", "hp": 2200.0, "speed": 50.0, "radius": 14.0, "strike": false, "sensor": 2600.0, "weapons": [_TURRET]},
	"anchor_spinner": {"name": "Anchor Spinner", "class": "platform", "hp": 16000.0, "armor": 3.0, "speed": 0.0, "radius": 46.0, "weapons": [_FLAK, _FLAK]},
	"reeler": {"name": "Reeler", "class": "corvette", "hp": 520.0, "speed": 110.0, "radius": 6.0, "abilities": ["story_reel"]},
	"brood_ship": {"name": "Brood Ship", "class": "capital", "hp": 12000.0, "armor": 2.0, "speed": 14.0, "radius": 50.0, "strike": false},
	"tether": {"name": "Tether", "class": "platform", "hp": 15000.0, "armor": 3.0, "speed": 0.0, "radius": 40.0, "weapons": [_FLAK, _TURRET]},
	"anchor": {"name": "Anchor", "class": "platform", "hp": 60000.0, "armor": 5.0, "speed": 0.0, "radius": 160.0},
	"spire": {"name": "Loom Spire", "class": "platform", "hp": 30000.0, "armor": 4.0, "speed": 0.0, "radius": 60.0, "weapons": [_CANNON, _CANNON, _FLAK, _FLAK]},
	"distaff": {"name": "The Distaff", "class": "capital", "hp": 42000.0, "armor": 6.0, "speed": 16.0, "radius": 90.0, "strike": false, "weapons": [_LANCE, _CANNON, _CANNON, _FLAK]},
	"heddle": {"name": "The Heddle", "class": "capital", "hp": 36000.0, "armor": 4.0, "speed": 14.0, "radius": 85.0, "strike": false, "weapons": [_FLAK, _FLAK, _FLAK, _TURRET]},
	"spindle": {"name": "The Spindle", "class": "capital", "hp": 80000.0, "armor": 8.0, "speed": 10.0, "radius": 130.0, "strike": false, "weapons": [_ION, _ION, _CANNON, _CANNON, _CANNON, _CANNON, _FLAK, _FLAK, _FLAK]},
}

## Catalog ships that count as a story hull when the player builds them
## ("build three corvettes" is met by gunships too).
const COUNTS_AS := {"gunship": "corvette", "flak_frigate": "frigate", "missile_destroyer": "destroyer", "dreadnought": "cruiser"}

static var _resolved := {}


## The unit def id to spawn for a story hull.
static func resolve(hull: String) -> String:
	if _resolved.has(hull):
		return _resolved[hull]
	var id := ""
	for cand in ALIASES.get(hull, []):
		if SD2Defs.has_unit(cand):
			id = cand
			break
	if id == "" and SD2Defs.has_unit(hull) and not DEFS.has(hull):
		id = hull
	if id == "":
		id = "story_" + hull
		if not SD2Defs.has_unit(id):
			var d: Dictionary = DEFS.get(hull, {"class": "utility"}).duplicate(true)
			d["id"] = id
			d["model"] = hull
			if not d.has("name"):
				d["name"] = hull.capitalize()
			SD2Defs.register_unit(d)
	_resolved[hull] = id
	return id


## Forget what was resolved (the fleet catalog registered after us).
static func reset() -> void:
	_resolved.clear()


## Is this def one of ours (never carried between missions)?
static func is_story_def(def_id: String) -> bool:
	return def_id.begins_with("story_") and not ALIASES.has(def_id.trim_prefix("story_"))
