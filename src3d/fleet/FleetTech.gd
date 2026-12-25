## SD2FleetTech -- the research tree of Sovereign Drift II.
##
## A technology is a row: name, branch, tier, cost [RU, Exotics], time in
## seconds, the technologies it needs first, how many labs it needs
## (a lab is the mothership or a research vessel; deeper tiers need more
## of them) and its effects.  What a technology unlocks is not written
## here: ships name the technologies they need in SD2FleetCatalog
## (`requires`), and `unlocks()` reads that back, so the two can not drift
## apart.
##
## Effects are small Dictionaries applied to every ship of the side that
## matches the filter:
##   {"stat": "hp", "mul": 1.15, "classes": ["frigate"]}   multiply a stat
##   {"stat": "armor", "add": 1.0}                          add to a stat
##   {"flag": "pd_tracking"}                                switch a rule on
## Stats on ships: hp, shield, shield_add (share of hull), shield_regen,
## hull_regen, speed, sensor, armor, cargo, repair, jump_cost, dmg and range (both
## take an optional "kind": kinetic, beam or missile).  Stats on the side:
## harvest, build_speed, research_speed.  Filters: "classes" and "ids"
## (either may be left out to mean every ship).
class_name SD2FleetTech
extends RefCounted

const BRANCHES := {
	"strike": "Strike craft", "corvette": "Corvettes", "frigate": "Frigates",
	"capital": "Capital ships", "economy": "Industry", "sensors": "Sensors and stealth",
	"weapons": "Weapons", "defense": "Hulls and shields",
}

const TECHS := {
	# ------------------------------------------------------------ tier 1
	"strike_drive": {"name": "Strike drives", "branch": "strike", "tier": 1, "cost": [130, 0], "time": 20.0,
		"req": [], "labs": 1, "effects": [{"stat": "speed", "mul": 1.06, "classes": ["fighter"]}],
		"desc": "Tuned drives: strike craft fly 6% faster.  The root of every strike craft project."},
	"corvette_chassis": {"name": "Corvette chassis", "branch": "corvette", "tier": 1, "cost": [210, 0], "time": 25.6,
		"req": [], "labs": 1, "effects": [],
		"desc": "A hull big enough for turrets and a crew of ten."},
	"refining_1": {"name": "Ore sifting", "branch": "economy", "tier": 1, "cost": [150, 0], "time": 24.0,
		"req": [], "labs": 1, "effects": [{"stat": "harvest", "mul": 1.15}],
		"desc": "Collectors fill their holds 15% faster."},
	"sensors_1": {"name": "Deep scan", "branch": "sensors", "tier": 1, "cost": [130, 20], "time": 20.0,
		"req": [], "labs": 1, "effects": [{"stat": "sensor", "mul": 1.2}],
		"desc": "Every ship sees 20% farther."},
	# ------------------------------------------------------------ tier 2
	"plasma_bombs": {"name": "Plasma bombs", "branch": "strike", "tier": 2, "cost": [210, 55], "time": 32.0,
		"req": ["strike_drive"], "labs": 1, "effects": [],
		"desc": "Anti-ship ordnance small enough for a strike craft."},
	"signature_strike": {"name": "Signature strike craft", "branch": "strike", "tier": 2, "cost": [210, 70], "time": 32.0,
		"req": ["strike_drive"], "labs": 1, "effects": [],
		"desc": "Your people's own strike craft."},
	"strike_engines": {"name": "Afterburners", "branch": "strike", "tier": 2, "cost": [170, 35], "time": 28.0,
		"req": ["strike_drive"], "labs": 1, "effects": [{"stat": "speed", "mul": 1.12, "classes": ["fighter"]}],
		"desc": "Strike craft fly 12% faster."},
	"hull_plating_1": {"name": "Composite plating", "branch": "defense", "tier": 2, "cost": [190, 20], "time": 28.0,
		"req": ["strike_drive"], "labs": 1, "effects": [{"stat": "hp", "mul": 1.2, "classes": ["fighter", "corvette"]}],
		"desc": "Strike craft and corvettes take 20% more punishment."},
	"heavy_corvette": {"name": "Heavy corvette frames", "branch": "corvette", "tier": 2, "cost": [190, 35], "time": 28.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "A corvette built around two cannons."},
	"field_repair": {"name": "Field repair", "branch": "corvette", "tier": 2, "cost": [130, 35], "time": 24.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "Repair rigs that work under fire."},
	"salvage": {"name": "Salvage grapples", "branch": "corvette", "tier": 2, "cost": [170, 0], "time": 24.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "Grapples that seize enemy hulls and strip wrecks."},
	"minelaying": {"name": "Minelaying", "branch": "corvette", "tier": 2, "cost": [170, 55], "time": 28.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "Proximity mines and a corvette to sow them."},
	"platforms": {"name": "Weapon platforms", "branch": "corvette", "tier": 2, "cost": [170, 20], "time": 24.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "Unmanned gun rafts for holding ground."},
	"frigate_chassis": {"name": "Frigate chassis", "branch": "frigate", "tier": 2, "cost": [340, 55], "time": 40.0,
		"req": ["corvette_chassis"], "labs": 1, "effects": [],
		"desc": "The first true warship hull."},
	"cargo_1": {"name": "Expanded holds", "branch": "economy", "tier": 2, "cost": [190, 0], "time": 28.0,
		"req": ["refining_1"], "labs": 1, "effects": [{"stat": "cargo", "mul": 1.34}],
		"desc": "Collectors carry a third more each trip."},
	"mobile_refining": {"name": "Mobile refining", "branch": "economy", "tier": 2, "cost": [210, 35], "time": 32.0,
		"req": ["refining_1"], "labs": 1, "effects": [],
		"desc": "A refinery that flies to the rocks."},
	"proximity_detection": {"name": "Proximity detection", "branch": "sensors", "tier": 2, "cost": [130, 35], "time": 24.0,
		"req": ["sensors_1"], "labs": 1, "effects": [],
		"desc": "Sensors that find cloaked ships and mines."},
	# ------------------------------------------------------------ tier 3
	"flak": {"name": "Flak batteries", "branch": "frigate", "tier": 3, "cost": [250, 70], "time": 36.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [],
		"desc": "Bursting shells against massed strike craft."},
	"lance_weapons": {"name": "Lance weapons", "branch": "frigate", "tier": 3, "cost": [340, 145], "time": 44.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [],
		"desc": "A beam that needs a whole frigate to carry it."},
	"fleet_tenders": {"name": "Fleet tenders", "branch": "frigate", "tier": 3, "cost": [210, 70], "time": 32.0,
		"req": ["frigate_chassis", "field_repair"], "labs": 2, "effects": [],
		"desc": "A frigate that repairs and rearms the fleet."},
	"signature_frigate": {"name": "Signature frigate", "branch": "frigate", "tier": 3, "cost": [340, 145], "time": 44.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [],
		"desc": "Your people's own frigate."},
	"frigate_armor": {"name": "Frigate bulkheads", "branch": "defense", "tier": 3, "cost": [290, 90], "time": 40.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"stat": "hp", "mul": 1.15, "classes": ["frigate"]}],
		"desc": "Frigates have 15% more hull."},
	"shields_1": {"name": "Shield lattice", "branch": "defense", "tier": 3, "cost": [340, 145], "time": 44.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"stat": "shield_add", "add": 0.1}, {"stat": "shield", "mul": 1.15}],
		"desc": "Every hull gains a shield worth a tenth of its hull, and existing shields grow 15%."},
	"kinetics_1": {"name": "Dense-core rounds", "branch": "weapons", "tier": 3, "cost": [290, 110], "time": 40.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"stat": "dmg", "kind": "kinetic", "mul": 1.1}],
		"desc": "Kinetic weapons hit 10% harder."},
	"beams_1": {"name": "Focused optics", "branch": "weapons", "tier": 3, "cost": [290, 110], "time": 40.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"stat": "dmg", "kind": "beam", "mul": 1.1}],
		"desc": "Beam weapons hit 10% harder."},
	"missiles_1": {"name": "Shaped warheads", "branch": "weapons", "tier": 3, "cost": [290, 110], "time": 40.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"stat": "dmg", "kind": "missile", "mul": 1.1}],
		"desc": "Bombs, torpedoes and seekers hit 10% harder."},
	"pd_tracking": {"name": "Point-defence tracking", "branch": "weapons", "tier": 3, "cost": [210, 90], "time": 32.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"flag": "pd_tracking"}],
		"desc": "Point defence stops half again as many torpedoes."},
	"fire_control": {"name": "Fire control", "branch": "weapons", "tier": 3, "cost": [290, 110], "time": 40.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [{"flag": "fire_control"}],
		"desc": "The mothership and carriers direct the guns of ships near them: 10% more damage."},
	"refining_2": {"name": "Plasma smelting", "branch": "economy", "tier": 3, "cost": [290, 70], "time": 40.0,
		"req": ["cargo_1"], "labs": 2, "effects": [{"stat": "harvest", "mul": 1.15}],
		"desc": "Collectors fill their holds another 15% faster."},
	"sensor_array": {"name": "Sensor arrays", "branch": "sensors", "tier": 3, "cost": [210, 70], "time": 32.0,
		"req": ["sensors_1"], "labs": 2, "effects": [],
		"desc": "A craft that watches most of the map."},
	"cloak_field": {"name": "Cloak fields", "branch": "sensors", "tier": 3, "cost": [380, 215], "time": 48.0,
		"req": ["proximity_detection"], "labs": 2, "effects": [],
		"desc": "A generator that hides the ships around it."},
	"gravity_well": {"name": "Gravity wells", "branch": "sensors", "tier": 3, "cost": [380, 215], "time": 48.0,
		"req": ["frigate_chassis", "sensors_1"], "labs": 2, "effects": [],
		"desc": "A generator that pins small craft and blocks hyperspace."},
	"capital_chassis": {"name": "Capital chassis", "branch": "capital", "tier": 3, "cost": [630, 180], "time": 60.0,
		"req": ["frigate_chassis"], "labs": 2, "effects": [],
		"desc": "Keels for destroyers and everything larger."},
	# ------------------------------------------------------------ tier 4
	"guided_missiles": {"name": "Guided missiles", "branch": "capital", "tier": 4, "cost": [500, 250], "time": 56.0,
		"req": ["capital_chassis"], "labs": 3, "effects": [],
		"desc": "Seekers and torpedoes for a missile destroyer."},
	"carrier_ops": {"name": "Carrier operations", "branch": "capital", "tier": 4, "cost": [630, 180], "time": 56.0,
		"req": ["capital_chassis"], "labs": 3, "effects": [],
		"desc": "A second home for the fleet."},
	"battlecruiser": {"name": "Battlecruiser keels", "branch": "capital", "tier": 4, "cost": [1050, 430], "time": 80.0,
		"req": ["capital_chassis", "kinetics_1"], "labs": 3, "effects": [],
		"desc": "The heaviest ship of the line."},
	"dreadnought": {"name": "Dreadnought project", "branch": "capital", "tier": 4, "cost": [1680, 900], "time": 112.0,
		"req": ["battlecruiser", "lance_weapons"], "labs": 3, "effects": [],
		"desc": "One ship to end the war."},
	"capital_armor": {"name": "Capital armour belts", "branch": "defense", "tier": 4, "cost": [630, 250], "time": 56.0,
		"req": ["capital_chassis"], "labs": 3, "effects": [{"stat": "hp", "mul": 1.15, "classes": ["capital", "mothership"]}],
		"desc": "Capital ships and the mothership have 15% more hull."},
	"hull_plating_2": {"name": "Reactive plating", "branch": "defense", "tier": 4, "cost": [340, 110], "time": 40.0,
		"req": ["hull_plating_1", "frigate_chassis"], "labs": 3, "effects": [{"stat": "hp", "mul": 1.2, "classes": ["fighter", "corvette"]}],
		"desc": "Strike craft and corvettes gain another 20% hull."},
	"shields_2": {"name": "Shield harmonics", "branch": "defense", "tier": 4, "cost": [590, 290], "time": 56.0,
		"req": ["shields_1", "capital_chassis"], "labs": 3, "effects": [{"stat": "shield", "mul": 1.25}, {"stat": "shield_regen", "mul": 1.5}],
		"desc": "Shields are a quarter stronger and regrow half again as fast."},
	"kinetics_2": {"name": "Rail acceleration", "branch": "weapons", "tier": 4, "cost": [590, 250], "time": 56.0,
		"req": ["kinetics_1", "capital_chassis"], "labs": 3, "effects": [{"stat": "dmg", "kind": "kinetic", "mul": 1.1}, {"stat": "range", "kind": "kinetic", "mul": 1.08}],
		"desc": "Kinetic weapons hit 10% harder and reach 8% farther."},
	"beams_2": {"name": "Phase-locked beams", "branch": "weapons", "tier": 4, "cost": [590, 250], "time": 56.0,
		"req": ["beams_1", "capital_chassis"], "labs": 3, "effects": [{"stat": "dmg", "kind": "beam", "mul": 1.1}, {"stat": "range", "kind": "beam", "mul": 1.08}],
		"desc": "Beam weapons hit 10% harder and reach 8% farther."},
	"missiles_2": {"name": "Fusion warheads", "branch": "weapons", "tier": 4, "cost": [590, 250], "time": 56.0,
		"req": ["missiles_1", "capital_chassis"], "labs": 3, "effects": [{"stat": "dmg", "kind": "missile", "mul": 1.12}],
		"desc": "Bombs, torpedoes and seekers hit 12% harder."},
	"capital_engines": {"name": "Capital drive tuning", "branch": "capital", "tier": 4, "cost": [380, 145], "time": 44.0,
		"req": ["capital_chassis"], "labs": 3, "effects": [{"stat": "speed", "mul": 1.15, "classes": ["frigate", "capital"]}],
		"desc": "Frigates and capital ships move 15% faster."},
	"rapid_assembly": {"name": "Rapid assembly", "branch": "economy", "tier": 4, "cost": [500, 180], "time": 52.0,
		"req": ["capital_chassis"], "labs": 3, "effects": [{"stat": "build_speed", "mul": 1.2}],
		"desc": "Every build line works 20% faster."},
	"hyperspace": {"name": "Efficient jump cores", "branch": "capital", "tier": 4, "cost": [630, 360], "time": 64.0,
		"req": ["capital_chassis", "sensors_1"], "labs": 3, "effects": [{"stat": "jump_cost", "mul": 0.5}],
		"desc": "Hyperspace jumps cost half as much."},
	# ------------------------------------------------------------ one per people
	"solborn_doctrine": {"name": "Bulwark doctrine", "branch": "defense", "tier": 4, "cost": [670, 290], "time": 64.0,
		"req": ["capital_chassis"], "labs": 3, "faction": "solborn",
		"effects": [{"stat": "armor", "add": 2.0, "classes": ["frigate", "capital", "mothership"]}, {"flag": "pd_tracking_2"}],
		"desc": "Solborn armour soaks two more points from every hit and their point defence gets deadlier."},
	"ephyri_regrowth": {"name": "Regrowth", "branch": "defense", "tier": 4, "cost": [670, 290], "time": 64.0,
		"req": ["capital_chassis"], "labs": 3, "faction": "ephyri",
		"effects": [{"stat": "hull_regen", "mul": 3.0}, {"stat": "shield_regen", "mul": 1.4}],
		"desc": "Ephyri hulls heal three times as fast and their shields return sooner."},
	"skethra_frenzy": {"name": "Brood frenzy", "branch": "strike", "tier": 4, "cost": [670, 290], "time": 64.0,
		"req": ["capital_chassis"], "labs": 3, "faction": "skethra",
		"effects": [{"stat": "speed", "mul": 1.1, "classes": ["fighter", "corvette"]},
			{"stat": "dmg", "mul": 1.1, "classes": ["fighter", "corvette"]}, {"stat": "build_speed", "mul": 1.12}],
		"desc": "Skethra small craft fly and bite 10% harder and every line hatches faster."},
}

static var _order: Array = []
static var _trees: Dictionary = {}             # race -> the rows of tree() (do not edit)

## Labs a side needs before it may start a technology of each tier.
const TIER_LABS := {1: 1, 2: 1, 3: 2, 4: 3}


## The row of one technology, {} if unknown.
static func tech(id: String) -> Dictionary:
	return TECHS.get(id, {})


## Every technology a people can research, sorted by tier then name.
static func for_race(race: String) -> Array:
	if _order.is_empty():
		_order = TECHS.keys()
		_order.sort_custom(func(a: String, b: String) -> bool:
			var ta: int = TECHS[a]["tier"]
			var tb: int = TECHS[b]["tier"]
			return ta < tb if ta != tb else String(TECHS[a]["name"]) < String(TECHS[b]["name"]))
	var out: Array = []
	for id: String in _order:
		var f: String = TECHS[id].get("faction", "")
		if f == "" or f == race:
			out.append(id)
	return out


## The ship ids a technology opens for a people.
static func unlocks(race: String, id: String) -> Array:
	var ships: Array = []
	for sid: String in SD2FleetCatalog.roster(race):
		if id in (SD2FleetCatalog.SHIPS[sid].get("requires", []) as Array):
			ships.append(sid)
	return ships


## The static tree for the research screen: one Dictionary per technology
## with id, name, branch, tier, costs, time, prerequisites, labs and what
## it unlocks (ids and player-facing names).
static func tree(race: String) -> Array:
	if _trees.has(race):
		return _trees[race]
	var out: Array = []
	for id: String in for_race(race):
		var t: Dictionary = TECHS[id]
		var ships := unlocks(race, id)
		var names: Array = []
		for sid: String in ships:
			var d := SD2FleetCatalog.race_def(race, sid)
			names.append("%s (%s)" % [d["name"], d["class_name"]])
		out.append({
			"id": id, "name": t["name"], "branch": t["branch"], "branch_name": BRANCHES[t["branch"]],
			"tier": t["tier"], "cost": t["cost"][0], "exotics": t["cost"][1],
			"time": t["time"], "prerequisites": t["req"], "labs": t["labs"],
			"description": t["desc"], "unlocks_ids": ships, "unlocks": names,
		})
	_trees[race] = out
	return out
