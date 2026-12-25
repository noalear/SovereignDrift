## SD2FleetCatalog -- every ship of Sovereign Drift II and the numbers
## behind it.  This is the balance table: edit here, then run
## `tools/sd2/fleet_balance.gd` to print the matchup matrix.
##
## Ships are written once, by id, in SHIPS, in the core's def format (see
## src3d/core/SD2Defs.gd) plus the keys this module adds:
##   exotics   second cost, paid in Exotics (nebula gas)
##   limit     most a side may own (alive plus queued); 0 = no limit
##   race      only this people builds it
##   cargo     collectors: hold size
##   hold      docks: how many small craft fit inside
##   shield    extra hit points that regrow (most ships get these by race)
## and abilities that this module gives meaning: "harvest", "dropoff",
## "dock", "repair", "salvage", "mines", "research", "cloak_field",
## "gravwell", "self_cloak", "detector", "guard_field", "drones",
## "pd_escort", "one_way", "mine", "drone".  ("hyperspace" is the core's:
## every frigate and capital hull gets it here.)
##
## The three peoples share the roster but not the numbers: RACES holds
## each one's multipliers, shields and ship names, and each has a strike
## craft and a frigate of its own.  `team_def(team, id)` returns the row a
## given side really flies: race applied, research folded in.  The module
## puts that row on every unit as `unit.def`, so the core, the interface
## and the art all read race-true numbers and names.
class_name SD2FleetCatalog
extends RefCounted

const SOLBORN := "solborn"
const EPHYRI := "ephyri"
const SKETHRA := "skethra"
const PIRATE := "pirate"

# ---------------------------------------------------------------- weapons
# kind: gun, flak (kinetic) | beam, ion (beam) | missile.  arc -1 = turret.

const LIGHT_GUN := {"id": "light_gun", "name": "Light gun", "kind": "gun", "damage": 3.0, "cooldown": 0.3,
	"range": 150.0, "speed": 520.0, "arc": 0.94, "vs": {"capital": 0.4, "mothership": 0.3}}
const AUTOCANNON := {"id": "autocannon", "name": "Autocannon", "kind": "gun", "damage": 8.0, "cooldown": 0.22,
	"range": 200.0, "speed": 640.0, "arc": 0.88,
	"vs": {"fighter": 1.5, "frigate": 0.45, "capital": 0.4, "mothership": 0.4, "platform": 0.6}}
const GUN_TURRET := {"id": "gun_turret", "name": "Tracking turret", "kind": "gun", "damage": 8.0, "cooldown": 0.25,
	"range": 260.0, "speed": 760.0, "arc": -1.0, "spread": 0.006,
	"vs": {"corvette": 0.6, "frigate": 0.5, "capital": 0.3, "mothership": 0.3, "platform": 0.5}}
const TURRET := {"id": "turret", "name": "Cannon turret", "kind": "gun", "damage": 16.0, "cooldown": 0.5,
	"range": 300.0, "speed": 420.0, "arc": -1.0, "vs": {"fighter": 0.35}}
const CANNON := {"id": "cannon", "name": "Heavy cannon", "kind": "gun", "damage": 46.0, "cooldown": 1.3,
	"range": 480.0, "speed": 380.0, "arc": -1.0, "vs": {"fighter": 0.2, "corvette": 0.7}}
const MASS_DRIVER := {"id": "mass_driver", "name": "Mass driver", "kind": "gun", "damage": 150.0, "cooldown": 2.4,
	"range": 620.0, "speed": 560.0, "arc": -1.0, "vs": {"fighter": 0.1, "corvette": 0.4}}
const PDC := {"id": "pdc", "name": "Point defence", "kind": "gun", "damage": 5.0, "cooldown": 0.15,
	"range": 170.0, "speed": 820.0, "arc": -1.0, "spread": 0.005,
	"vs": {"corvette": 0.7, "frigate": 0.3, "capital": 0.15, "mothership": 0.15, "platform": 0.3}}
const FLAK := {"id": "flak", "name": "Flak battery", "kind": "flak", "damage": 10.0, "cooldown": 0.3,
	"range": 260.0, "speed": 600.0, "arc": -1.0, "blast": 7.0,
	"vs": {"frigate": 0.4, "capital": 0.3, "mothership": 0.3, "platform": 0.4}}
const LASER := {"id": "laser", "name": "Laser", "kind": "beam", "damage": 13.0, "cooldown": 0.6,
	"range": 260.0, "arc": -1.0, "beam_time": 0.2, "vs": {"capital": 0.6, "mothership": 0.5}}
const DRONE_LASER := {"id": "drone_laser", "name": "Drone laser", "kind": "beam", "damage": 5.0, "cooldown": 0.45,
	"range": 150.0, "arc": 0.8, "beam_time": 0.15, "vs": {"capital": 0.5, "mothership": 0.4}}
const LANCE := {"id": "lance", "name": "Lance", "kind": "ion", "damage": 300.0, "cooldown": 5.0,
	"range": 620.0, "arc": 0.96, "vs": {"fighter": 0.05, "corvette": 0.2}}
const HEAVY_LANCE := {"id": "heavy_lance", "name": "Heavy lance", "kind": "ion", "damage": 430.0, "cooldown": 5.0,
	"range": 700.0, "arc": 0.96, "vs": {"fighter": 0.05, "corvette": 0.2}}
## The lance frigate's whole armament.  It keeps the heavy lance's id so the
## sound and effects threads treat the two alike.
const FRIGATE_LANCE := {"id": "heavy_lance", "name": "Spinal lance", "kind": "ion", "damage": 720.0, "cooldown": 5.0,
	"range": 720.0, "arc": 0.95, "vs": {"fighter": 0.05, "corvette": 0.2}}
const SIEGE_LANCE := {"id": "siege_lance", "name": "Siege lance", "kind": "ion", "damage": 2600.0, "cooldown": 11.0,
	"range": 950.0, "arc": 0.97, "beam_time": 0.9,
	"vs": {"fighter": 0.0, "corvette": 0.05, "frigate": 0.6, "mothership": 1.4}}
const BOMB := {"id": "plasma_bomb", "name": "Plasma bomb", "kind": "missile", "damage": 150.0, "cooldown": 3.2,
	"range": 240.0, "speed": 170.0, "arc": 0.9, "homing": 0.6, "vs": {"fighter": 0.15, "corvette": 0.35}}
const LIGHT_BOMB := {"id": "light_bomb", "name": "Venom bomb", "kind": "missile", "damage": 140.0, "cooldown": 3.0,
	"range": 220.0, "speed": 180.0, "arc": 0.9, "homing": 0.6, "vs": {"fighter": 0.15, "corvette": 0.35}}
const TORPEDO := {"id": "torpedo", "name": "Torpedo", "kind": "missile", "damage": 560.0, "cooldown": 6.0,
	"range": 800.0, "speed": 130.0, "arc": -1.0, "homing": 0.5, "vs": {"fighter": 0.05, "corvette": 0.2}}
const SEEKER := {"id": "seeker", "name": "Seeker missile", "kind": "missile", "damage": 38.0, "cooldown": 1.1,
	"range": 520.0, "speed": 300.0, "arc": -1.0, "homing": 3.0,
	"vs": {"frigate": 0.75, "capital": 0.5, "mothership": 0.3, "platform": 0.6}}
const WEB := {"id": "web", "name": "Web caster", "kind": "beam", "damage": 8.0, "cooldown": 1.0,
	"range": 420.0, "arc": -1.0, "beam_time": 0.5, "color": "d9c8ff",
	"vs": {"capital": 0.3, "mothership": 0.2}}

## Webs slow what they touch to this share of its speed, for this long.
const WEB_SLOW := 0.45
const WEB_TIME := 4.0
## Chance one point-defence mount near the target stops one torpedo, the
## reach of that cover and the most any amount of cover can stop.
const PD_INTERCEPT := 0.12
const PD_COVER := 260.0
const PD_INTERCEPT_MAX := 0.5
## Weapon kind -> which research and race multiplier applies.
const KIND_GROUP := {"gun": "kinetic", "flak": "kinetic", "beam": "beam", "ion": "beam", "missile": "missile"}

# ---------------------------------------------------------------- ships

const SHIPS := {
	# ---- command
	"mothership": {"name": "Mothership", "class": "mothership", "role": "command",
		"desc": "Home.  Builds everything, researches, refines, and must not die.",
		"hp": 45000.0, "armor": 4.0, "speed": 9.0, "accel": 2.0, "turn": 0.08, "radius": 110.0,
		"cost": 0.0, "build_time": 0.0, "pop": 0, "sensor": 1600.0,
		"weapons": [TURRET, TURRET, FLAK, CANNON, CANNON, PDC, PDC],
		"abilities": ["build", "dock", "dropoff", "research", "detector", "hyperspace"], "hold": 40, "lanes": 3},
	# ---- strike craft
	"scout": {"name": "Scout", "class": "fighter", "role": "recon",
		"desc": "Fast eyes.  Sees far, hits like a pebble.",
		"hp": 70.0, "speed": 190.0, "accel": 170.0, "turn": 3.4, "radius": 2.2,
		"cost": 35.0, "build_time": 5.0, "sensor": 1700.0, "weapons": [LIGHT_GUN]},
	"interceptor": {"name": "Interceptor", "class": "fighter", "role": "strike",
		"desc": "Kills bombers and scouts.  Useless against big hulls.",
		"hp": 150.0, "speed": 150.0, "accel": 130.0, "turn": 3.0, "radius": 2.6,
		"cost": 55.0, "build_time": 7.0, "weapons": [AUTOCANNON]},
	"bomber": {"name": "Bomber", "class": "fighter", "role": "strike",
		"desc": "Cracks frigates and capital ships.  Needs an escort.",
		"hp": 300.0, "speed": 105.0, "accel": 80.0, "turn": 2.1, "radius": 3.2,
		"prefers": ["frigate", "capital", "mothership", "platform"],
		"cost": 85.0, "exotics": 10.0, "build_time": 10.0, "weapons": [BOMB],
		"requires": ["plasma_bombs"]},
	"bulwark": {"model": "interceptor", "name": "Escort Fighter", "class": "fighter", "role": "strike", "race": SOLBORN,
		"desc": "Its point defence shoots torpedoes off the ships it flies with.",
		"hp": 220.0, "speed": 122.0, "accel": 100.0, "turn": 2.6, "radius": 3.0,
		"cost": 80.0, "exotics": 10.0, "build_time": 9.0, "weapons": [PDC],
		"abilities": ["pd_escort"], "requires": ["signature_strike"]},
	"mote": {"model": "scout", "name": "Attack Mote", "class": "fighter", "role": "strike", "race": EPHYRI,
		"desc": "An unpiloted mote.  Cheap, fast, and never alone.",
		"hp": 48.0, "speed": 178.0, "accel": 170.0, "turn": 3.6, "radius": 1.6,
		"cost": 26.0, "exotics": 2.0, "build_time": 3.0, "weapons": [DRONE_LASER],
		"requires": ["signature_strike"]},
	"lurker": {"model": "interceptor", "name": "Cloaked Fighter", "class": "fighter", "role": "strike", "race": SKETHRA,
		"desc": "Unseen until it fires.  Made for ambushing collectors and frigates.",
		"hp": 180.0, "speed": 142.0, "accel": 120.0, "turn": 2.9, "radius": 2.8,
		"prefers": ["utility", "frigate", "capital", "platform"],
		"cost": 95.0, "exotics": 18.0, "build_time": 10.0, "weapons": [LIGHT_BOMB, LIGHT_GUN],
		"abilities": ["self_cloak"], "requires": ["signature_strike"]},
	# ---- corvettes
	"gunship": {"model": "corvette", "name": "Gunship Corvette", "class": "corvette", "role": "escort",
		"desc": "Three tracking turrets.  The answer to strike craft.",
		"hp": 480.0, "armor": 1.0, "speed": 95.0, "accel": 60.0, "turn": 1.9, "radius": 5.5,
		"prefers": ["fighter"],
		"cost": 130.0, "build_time": 13.0, "pop": 2, "weapons": [GUN_TURRET, GUN_TURRET, GUN_TURRET],
		"requires": ["corvette_chassis"]},
	"corvette": {"name": "Heavy Corvette", "class": "corvette", "role": "escort",
		"desc": "Twin cannons for corvettes and frigates.",
		"hp": 620.0, "armor": 1.0, "speed": 85.0, "accel": 50.0, "turn": 1.7, "radius": 6.0,
		"cost": 140.0, "exotics": 10.0, "build_time": 14.0, "pop": 2, "weapons": [TURRET, TURRET],
		"requires": ["heavy_corvette"]},
	"repair_corvette": {"model": "repair", "name": "Repair Corvette", "class": "corvette", "role": "support",
		"desc": "Mends hulls in the field.", "strike": false,
		"hp": 460.0, "armor": 1.0, "speed": 92.0, "accel": 55.0, "turn": 1.9, "radius": 5.5,
		"cost": 130.0, "exotics": 15.0, "build_time": 13.0, "pop": 2,
		"abilities": ["repair"], "repair_rate": 22.0, "repair_range": 110.0, "requires": ["field_repair"]},
	"salvager": {"model": "salvager", "name": "Salvage Corvette", "class": "corvette", "role": "support",
		"desc": "Latches onto enemy hulls and tows them home as prizes.", "strike": false,
		"hp": 640.0, "armor": 1.0, "speed": 90.0, "accel": 55.0, "turn": 1.9, "radius": 6.0,
		"cost": 140.0, "build_time": 14.0, "pop": 2, "abilities": ["salvage"], "requires": ["salvage"]},
	"minelayer": {"model": "corvette", "name": "Minelayer Corvette", "class": "corvette", "role": "support",
		"desc": "Sows proximity mines along the way you send it.", "strike": false,
		"hp": 500.0, "armor": 1.0, "speed": 85.0, "accel": 50.0, "turn": 1.8, "radius": 6.0,
		"cost": 150.0, "exotics": 30.0, "build_time": 15.0, "pop": 2,
		"abilities": ["mines"], "requires": ["minelaying"]},
	# ---- frigates
	"frigate": {"name": "Assault Frigate", "class": "frigate", "role": "line", "strike": false,
		"desc": "The line frigate.  Good against corvettes and other frigates.",
		"hp": 3600.0, "armor": 2.0, "speed": 42.0, "accel": 14.0, "turn": 0.55, "radius": 18.0,
		"cost": 420.0, "exotics": 30.0, "build_time": 30.0, "pop": 4,
		"weapons": [CANNON, CANNON, TURRET], "requires": ["frigate_chassis"]},
	"flak_frigate": {"model": "frigate", "name": "Flak Frigate", "class": "frigate", "role": "line", "strike": false,
		"desc": "Bursting shells that shred whole squadrons.",
		"hp": 3400.0, "armor": 2.0, "speed": 42.0, "accel": 14.0, "turn": 0.55, "radius": 18.0,
		"cost": 430.0, "exotics": 60.0, "build_time": 31.0, "pop": 4,
		"prefers": ["fighter", "corvette"],
		"weapons": [FLAK, FLAK, FLAK, FLAK], "requires": ["flak"]},
	"lance_frigate": {"model": "frigate", "name": "Lance Frigate", "class": "frigate", "role": "line", "strike": false,
		"desc": "One huge beam.  Kills frigates and capital ships from far off.",
		"hp": 3300.0, "armor": 2.0, "speed": 40.0, "accel": 13.0, "turn": 0.5, "radius": 19.0,
		"cost": 480.0, "exotics": 90.0, "build_time": 34.0, "pop": 4,
		"prefers": ["frigate", "capital", "mothership", "platform"],
		"weapons": [FRIGATE_LANCE], "requires": ["lance_weapons"]},
	"support_frigate": {"model": "frigate", "name": "Support Frigate", "class": "frigate", "role": "support", "strike": false,
		"desc": "Repairs the fleet and rearms strike craft far from home.",
		"hp": 3400.0, "armor": 2.0, "speed": 44.0, "accel": 15.0, "turn": 0.55, "radius": 18.0,
		"cost": 400.0, "exotics": 60.0, "build_time": 30.0, "pop": 4, "weapons": [GUN_TURRET],
		"abilities": ["repair", "dock"], "hold": 8, "repair_rate": 55.0, "repair_range": 170.0, "no_spawn": true,
		"requires": ["fleet_tenders"]},
	"aegis_frigate": {"model": "frigate", "name": "Bulwark Frigate", "class": "frigate", "role": "support", "strike": false, "race": SOLBORN,
		"desc": "Projects a field: friends inside it take a quarter less damage.",
		"hp": 4000.0, "armor": 3.0, "speed": 40.0, "accel": 13.0, "turn": 0.5, "radius": 19.0,
		"cost": 520.0, "exotics": 140.0, "build_time": 36.0, "pop": 4, "weapons": [PDC, PDC, PDC, PDC],
		"abilities": ["guard_field"], "requires": ["signature_frigate"]},
	"drone_frigate": {"model": "frigate", "name": "Drone Frigate", "class": "frigate", "role": "line", "strike": false, "race": EPHYRI,
		"desc": "Buds six attack drones and regrows the ones it loses.",
		"hp": 3000.0, "armor": 2.0, "speed": 41.0, "accel": 14.0, "turn": 0.55, "radius": 19.0,
		"cost": 520.0, "exotics": 140.0, "build_time": 36.0, "pop": 4, "weapons": [LASER, LASER],
		"abilities": ["drones"], "requires": ["signature_frigate"]},
	"web_frigate": {"model": "frigate", "name": "Web Frigate", "class": "frigate", "role": "support", "strike": false, "race": SKETHRA,
		"desc": "Casts webs that slow whatever they touch to a crawl.",
		"hp": 3000.0, "armor": 2.0, "speed": 43.0, "accel": 15.0, "turn": 0.55, "radius": 19.0,
		"cost": 520.0, "exotics": 140.0, "build_time": 36.0, "pop": 4, "weapons": [WEB, WEB, WEB],
		"requires": ["signature_frigate"]},
	# ---- capital ships
	"destroyer": {"name": "Destroyer", "class": "capital", "role": "line", "strike": false,
		"desc": "A lance and mass drivers that break frigates in a few salvos.",
		"hp": 11000.0, "armor": 4.0, "speed": 26.0, "accel": 7.0, "turn": 0.28, "radius": 38.0,
		"cost": 1250.0, "exotics": 250.0, "build_time": 70.0, "pop": 8,
		"weapons": [LANCE, MASS_DRIVER, MASS_DRIVER, TURRET, TURRET, FLAK],
		"requires": ["capital_chassis"]},
	"missile_destroyer": {"model": "destroyer", "name": "Missile Destroyer", "class": "capital", "role": "line", "strike": false,
		"desc": "Seekers for small craft, torpedoes for big ones.  Thin skinned.",
		"hp": 10500.0, "armor": 3.0, "speed": 28.0, "accel": 8.0, "turn": 0.3, "radius": 36.0,
		"cost": 1300.0, "exotics": 320.0, "build_time": 74.0, "pop": 8,
		"weapons": [SEEKER, SEEKER, SEEKER, SEEKER, TORPEDO, TORPEDO, TORPEDO], "requires": ["guided_missiles"]},
	"carrier": {"name": "Carrier", "class": "capital", "role": "command", "strike": false,
		"desc": "A forward base: it builds, docks and refines.",
		"hp": 20000.0, "armor": 4.0, "speed": 20.0, "accel": 5.0, "turn": 0.2, "radius": 60.0,
		"cost": 2200.0, "exotics": 400.0, "build_time": 100.0, "pop": 10, "limit": 3,
		"weapons": [PDC, PDC, PDC, CANNON], "abilities": ["build", "dock", "dropoff"], "hold": 30, "lanes": 2, "no_spawn": true,
		"requires": ["carrier_ops"]},
	"battlecruiser": {"name": "Battlecruiser", "class": "capital", "role": "line", "strike": false,
		"desc": "The heaviest ship of the line.",
		"hp": 30000.0, "armor": 6.0, "speed": 18.0, "accel": 4.5, "turn": 0.18, "radius": 70.0,
		"cost": 3000.0, "exotics": 800.0, "build_time": 130.0, "pop": 12, "limit": 3,
		"weapons": [MASS_DRIVER, MASS_DRIVER, MASS_DRIVER, MASS_DRIVER, MASS_DRIVER, HEAVY_LANCE, HEAVY_LANCE,
			CANNON, CANNON, CANNON, CANNON, PDC, PDC, PDC],
		"requires": ["battlecruiser"]},
	"dreadnought": {"name": "Dreadnought", "class": "capital", "role": "line", "strike": false,
		"desc": "One per fleet.  Its siege lance ends motherships.",
		"hp": 52000.0, "armor": 8.0, "speed": 14.0, "accel": 3.5, "turn": 0.14, "radius": 95.0,
		"cost": 4800.0, "exotics": 1600.0, "build_time": 180.0, "pop": 16, "limit": 1,
		"weapons": [SIEGE_LANCE, MASS_DRIVER, MASS_DRIVER, MASS_DRIVER, MASS_DRIVER, FLAK, FLAK, PDC, PDC, PDC, PDC],
		"requires": ["dreadnought"]},
	# ---- utility craft
	"collector": {"name": "Resource Collector", "class": "utility", "role": "harvest", "strike": false,
		"desc": "Mines asteroids and siphons nebulae, then hauls the load to a drop-off.",
		"hp": 900.0, "speed": 70.0, "accel": 40.0, "turn": 1.4, "radius": 8.0,
		"cost": 180.0, "build_time": 16.0, "pop": 2, "limit": 14, "cargo": 160.0,
		"abilities": ["harvest"]},
	"refinery": {"name": "Mobile Refinery", "class": "utility", "role": "harvest", "strike": false,
		"desc": "A drop-off you can park beside the rocks.",
		"hp": 5000.0, "armor": 2.0, "speed": 30.0, "accel": 10.0, "turn": 0.4, "radius": 22.0,
		"cost": 500.0, "exotics": 50.0, "build_time": 35.0, "pop": 4, "limit": 3,
		"weapons": [PDC], "abilities": ["dropoff"], "requires": ["mobile_refining"]},
	"research_vessel": {"model": "research", "name": "Research Vessel", "class": "utility", "role": "support", "strike": false,
		"desc": "A flying laboratory.  Each one runs another project and opens a deeper tier.",
		"hp": 1800.0, "speed": 35.0, "accel": 12.0, "turn": 0.6, "radius": 14.0,
		"cost": 350.0, "exotics": 40.0, "build_time": 28.0, "pop": 3, "limit": 2,
		"abilities": ["research"]},
	"probe": {"name": "Probe", "class": "utility", "role": "recon", "strike": false,
		"desc": "Flies once to where you send it, then watches from there.",
		"hp": 80.0, "speed": 320.0, "accel": 260.0, "turn": 4.0, "radius": 1.8,
		"cost": 30.0, "build_time": 4.0, "pop": 1, "sensor": 1900.0,
		"abilities": ["one_way"], "requires": ["sensors_1"]},
	"proximity_sensor": {"model": "probe", "name": "Proximity Sensor", "class": "utility", "role": "recon", "strike": false,
		"desc": "Reveals cloaked ships and mines around it.",
		"hp": 150.0, "speed": 100.0, "accel": 70.0, "turn": 2.0, "radius": 2.0,
		"cost": 60.0, "exotics": 15.0, "build_time": 6.0, "pop": 1, "sensor": 950.0,
		"abilities": ["detector"], "requires": ["proximity_detection"]},
	"sensor_array": {"name": "Sensor Array", "class": "utility", "role": "recon", "strike": false,
		"desc": "Sees most of the map from one spot.",
		"hp": 1500.0, "speed": 25.0, "accel": 8.0, "turn": 0.4, "radius": 14.0,
		"cost": 320.0, "exotics": 80.0, "build_time": 24.0, "pop": 2, "sensor": 3600.0, "limit": 2,
		"requires": ["sensor_array"]},
	"cloak_generator": {"model": "constructor", "name": "Cloak Generator", "class": "utility", "role": "support", "strike": false,
		"desc": "Hides every friendly ship near it while its cells last.",
		"hp": 1600.0, "speed": 42.0, "accel": 14.0, "turn": 0.6, "radius": 14.0,
		"cost": 500.0, "exotics": 260.0, "build_time": 32.0, "pop": 3, "limit": 2,
		"abilities": ["cloak_field"], "requires": ["cloak_field"]},
	"gravwell_generator": {"model": "constructor", "name": "Gravity Well Generator", "class": "utility", "role": "support", "strike": false,
		"desc": "Pins enemy strike craft and corvettes in place and blocks hyperspace jumps.",
		"hp": 1800.0, "speed": 40.0, "accel": 13.0, "turn": 0.6, "radius": 14.0,
		"cost": 500.0, "exotics": 260.0, "build_time": 32.0, "pop": 3, "limit": 2,
		"abilities": ["gravwell"], "requires": ["gravity_well"]},
	# ---- platforms
	"gun_platform": {"model": "turret_platform", "name": "Gun Platform", "class": "platform", "role": "defence", "strike": false,
		"desc": "A cheap turret for guarding rocks and docks.",
		"hp": 1500.0, "armor": 1.0, "speed": 20.0, "accel": 10.0, "turn": 1.0, "radius": 7.0,
		"cost": 120.0, "build_time": 12.0, "pop": 1, "limit": 12,
		"weapons": [GUN_TURRET, GUN_TURRET, SEEKER], "requires": ["platforms"]},
	"lance_platform": {"model": "turret_platform", "name": "Lance Platform", "class": "platform", "role": "defence", "strike": false,
		"desc": "A lance on a raft.  Keeps frigates off your home.",
		"hp": 1300.0, "armor": 1.0, "speed": 18.0, "accel": 9.0, "turn": 0.9, "radius": 7.0,
		"cost": 260.0, "exotics": 70.0, "build_time": 18.0, "pop": 2, "limit": 8,
		"weapons": [LANCE], "requires": ["platforms", "lance_weapons"]},
	# ---- never built from a queue
	"mine": {"model": "probe", "name": "Mine", "class": "utility", "role": "mine", "strike": false, "buildable": false,
		"desc": "Proximity mine.", "hp": 30.0, "speed": 0.0, "accel": 0.0, "turn": 0.0, "radius": 1.4,
		"cost": 0.0, "build_time": 0.0, "pop": 0, "sensor": 60.0, "abilities": ["mine"]},
	"drone": {"model": "scout", "name": "Drone", "class": "fighter", "role": "drone", "buildable": false,
		"desc": "Tender-controlled attack drone.",
		"hp": 55.0, "speed": 180.0, "accel": 170.0, "turn": 3.6, "radius": 1.5,
		"cost": 0.0, "build_time": 0.0, "pop": 0, "sensor": 400.0, "weapons": [DRONE_LASER],
		"abilities": ["drone"]},
}

## The build menu, in order.  A builder's `builds` is this list filtered
## by race and by what the builder may make (BUILDERS).
const BUILD_ORDER := [
	"scout", "interceptor", "bomber", "bulwark", "mote", "lurker",
	"gunship", "corvette", "repair_corvette", "salvager", "minelayer",
	"frigate", "flak_frigate", "lance_frigate", "support_frigate",
	"aegis_frigate", "drone_frigate", "web_frigate",
	"destroyer", "missile_destroyer", "carrier", "battlecruiser", "dreadnought",
	"collector", "refinery", "research_vessel", "probe", "proximity_sensor", "sensor_array",
	"cloak_generator", "gravwell_generator", "gun_platform", "lance_platform",
]
## What each builder makes, by class of the thing built ("*" = everything).
const BUILDERS := {
	"mothership": ["*"],
	"carrier": ["fighter", "corvette", "frigate", "utility", "platform"],
}
## A carrier does not build these even though their class is allowed.
const CARRIER_EXCLUDES := ["research_vessel", "refinery", "sensor_array"]

# ---------------------------------------------------------------- mines, drones, fields

const MINE := {"trigger": 55.0, "damage": 380.0, "blast": 75.0, "life": 240.0, "interval": 3.5, "max": 12}
const DRONES := {"max": 6, "regrow": 8.0, "leash": 520.0}
const CLOAK := {"radius": 360.0, "energy": 100.0, "drain": 1.6, "regen": 0.8}
const GRAVWELL := {"radius": 560.0, "energy": 100.0, "drain": 2.5, "regen": 0.6, "hold": 0.06}
const GUARD_FIELD := {"radius": 300.0, "taken": 0.75}
const DETECT_RANGE := {"proximity_sensor": 800.0, "mothership": 460.0, "probe": 300.0}

# ---------------------------------------------------------------- peoples

## Multipliers on every row; shield is a share of hull, shield_regen a
## share of the shield per second, deflect the chance a hit bounces while
## the shield is up.
const RACES := {
	SOLBORN: {
		"name": "Solborn",
		"blurb": "Armour and iron.  Tough hulls, point defence on every frigate, kinetics that hit hard.",
		"passive": "Citadel doctrine: every frigate and larger hull carries point defence, hulls are 8% thicker and armour soaks one more point.",
		"hp": 1.08, "speed": 0.97, "cost": 1.0, "time": 1.0, "armor": 1.0,
		"shield": 0.0, "shield_regen": 0.0, "hull_regen": 0.0, "deflect": 0.0,
		"kinetic": 1.08, "beam": 1.0, "missile": 1.0, "free_pdc": true,
		"shot_color": "ffd27a", "beam_color": "ff8a5c",
	},
	EPHYRI: {
		"name": "Ephyri",
		"blurb": "Living ships.  Thin hulls under strong shields that grow back, and the best beams.",
		"passive": "Living hulls: shields regrow quickly out of the line of fire and hulls slowly heal themselves.",
		"hp": 0.86, "speed": 1.03, "cost": 1.0, "time": 1.0, "armor": 0.0,
		"shield": 0.32, "shield_regen": 0.035, "hull_regen": 0.004, "deflect": 0.0,
		"kinetic": 1.0, "beam": 1.12, "missile": 1.0, "free_pdc": false,
		"shot_color": "7affd9", "beam_color": "58f0ff",
	},
	SKETHRA: {
		"name": "Skethra",
		"blurb": "The swarm.  Cheap, quick to hatch, fast, and wrapped in deflectors that turn shots aside.",
		"passive": "Deflectors: while a ship's shield holds, three hits in ten glance off.  Ships cost a tenth less and hatch 12% faster.",
		"hp": 0.90, "speed": 1.06, "cost": 0.90, "time": 0.88, "armor": 0.0,
		"shield": 0.16, "shield_regen": 0.02, "hull_regen": 0.0, "deflect": 0.30,
		"kinetic": 1.0, "beam": 1.0, "missile": 1.08, "free_pdc": false,
		"shot_color": "ff7a5c", "beam_color": "ff4fd0",
	},
	PIRATE: {
		"name": "Pirates",
		"blurb": "Stolen hulls, patched and overgunned.",
		"passive": "Raiders: fast and cheap, with nothing behind the armour.",
		"hp": 0.85, "speed": 1.08, "cost": 0.85, "time": 0.9, "armor": 0.0,
		"shield": 0.0, "shield_regen": 0.0, "hull_regen": 0.0, "deflect": 0.0,
		"kinetic": 1.05, "beam": 1.0, "missile": 1.0, "free_pdc": false,
		"shot_color": "ffc04d", "beam_color": "ffb040",
	},
}

## What each people calls its ships: id -> hull name.  The class line
## ("Interceptor", "Assault Frigate") stays in def["class_name"].
const NAMES := {
	SOLBORN: {
		"mothership": "Arkship", "scout": "Kestrel", "interceptor": "Sabre", "bomber": "Hammerhead",
		"bulwark": "Bulwark", "gunship": "Corsair", "corvette": "Halberd",
		"minelayer": "Sower", "salvager": "Wrecker", "repair_corvette": "Mender",
		"frigate": "Vanguard", "lance_frigate": "Longbow", "flak_frigate": "Tempest",
		"support_frigate": "Samaritan", "aegis_frigate": "Aegis",
		"destroyer": "Resolute", "missile_destroyer": "Arbalest", "carrier": "Citadel",
		"battlecruiser": "Sovereign", "dreadnought": "Dominion",
		"collector": "Prospector", "refinery": "Foundry", "research_vessel": "Archive",
		"probe": "Pathfinder", "proximity_sensor": "Watchman", "sensor_array": "Oracle",
		"cloak_generator": "Shroud", "gravwell_generator": "Anchor",
		"gun_platform": "Sentry", "lance_platform": "Bastion", "mine": "Mine", "drone": "Drone",
	},
	EPHYRI: {
		"mothership": "Great Bloom", "scout": "Glimmer", "interceptor": "Stinger", "bomber": "Nettle",
		"mote": "Mote", "gunship": "Ripple", "corvette": "Barb",
		"minelayer": "Spore", "salvager": "Clasp", "repair_corvette": "Balm",
		"frigate": "Tide", "lance_frigate": "Radiance", "flak_frigate": "Squall",
		"support_frigate": "Nurse", "drone_frigate": "Polyp",
		"destroyer": "Maelstrom", "missile_destroyer": "Cnida", "carrier": "Medusa",
		"battlecruiser": "Leviathan", "dreadnought": "Abyssal",
		"collector": "Sifter", "refinery": "Reef", "research_vessel": "Lumen",
		"probe": "Drifter", "proximity_sensor": "Feeler", "sensor_array": "Listener",
		"cloak_generator": "Veil", "gravwell_generator": "Undertow",
		"gun_platform": "Anemone", "lance_platform": "Coral Spire", "mine": "Spore Mine", "drone": "Budling",
	},
	SKETHRA: {
		"mothership": "Brood-Nest", "scout": "Skitter", "interceptor": "Fang", "bomber": "Venom",
		"lurker": "Lurker", "gunship": "Pouncer", "corvette": "Mandible",
		"minelayer": "Egg-Layer", "salvager": "Snatcher", "repair_corvette": "Spinner",
		"frigate": "Recluse", "lance_frigate": "Spitter", "flak_frigate": "Bristle",
		"support_frigate": "Silk-Tender", "web_frigate": "Weaver",
		"destroyer": "Tarantula", "missile_destroyer": "Huntsman", "carrier": "Hive",
		"battlecruiser": "Widow", "dreadnought": "Matriarch",
		"collector": "Gleaner", "refinery": "Larder", "research_vessel": "Loom",
		"probe": "Spiderling", "proximity_sensor": "Tripline", "sensor_array": "Web-Eye",
		"cloak_generator": "Shade", "gravwell_generator": "Snare",
		"gun_platform": "Trapdoor", "lance_platform": "Orb-Spire", "mine": "Egg Mine", "drone": "Drone",
	},
	PIRATE: {
		"mothership": "Haven", "scout": "Rat", "interceptor": "Cutlass", "bomber": "Powder Keg",
		"gunship": "Brigand", "corvette": "Marauder", "frigate": "Reaver", "destroyer": "Black Flag",
		"collector": "Scrapper", "carrier": "Smuggler's Den",
		# enough to play a whole skirmish: labs, a refinery, tenders and
		# the heavier hulls they have stolen plans for
		"research_vessel": "Fence", "refinery": "Chop Shop", "repair_corvette": "Tinker",
		"salvager": "Wrecker", "flak_frigate": "Scattergun", "lance_frigate": "Harpoon",
		"missile_destroyer": "Broadside", "battlecruiser": "Corsair King",
		"gun_platform": "Deadfall", "probe": "Spyglass",
	},
}

static var _registered := false
## team id -> {def id -> row}.  Dropped when research changes.
static var _team_defs: Dictionary = {}
static var _race_defs: Dictionary = {}         # "race/id" -> row before research (do not edit)


## Registers the whole catalog with the core.  The registered rows are
## raceless (base numbers, class names); units get their side's own row.
static func register_all() -> void:
	if _registered:
		return
	_registered = true
	for id: String in SHIPS.keys():
		var d: Dictionary = (SHIPS[id] as Dictionary).duplicate(true)
		d["id"] = id
		d["class_name"] = d["name"]
		if not d.has("exotics"):
			d["exotics"] = 0.0
		if not d.has("limit"):
			d["limit"] = 0
		if not d.has("buildable"):
			d["buildable"] = true
		if not d.has("race"):
			d["race"] = ""
		if BUILDERS.has(id):
			d["builds"] = builds_for(id, "")
		if d["class"] in ["frigate", "capital"]:
			var ab: Array = d.get("abilities", [])
			if not ab.has("hyperspace"):
				ab.append("hyperspace")
			d["abilities"] = ab
		SD2Defs.register_unit(d)


## The ids a builder of this kind makes for a people ("" = every people's).
static func builds_for(builder_id: String, race: String) -> Array:
	var allowed: Array = BUILDERS.get(builder_id, [])
	var out: Array = []
	if allowed.is_empty():
		return out
	for id: String in BUILD_ORDER:
		var s: Dictionary = SHIPS[id]
		var srace: String = s.get("race", "")
		if race != "" and srace != "" and srace != race:
			continue
		if race == PIRATE and not NAMES[PIRATE].has(id):
			continue
		if allowed.has("*") or allowed.has(s["class"]):
			if builder_id == "carrier" and CARRIER_EXCLUDES.has(id):
				continue
			out.append(id)
	return out


## Every id a people can ever build, in menu order.
static func roster(race: String) -> Array:
	return builds_for("mothership", race)


static func race_row(race: String) -> Dictionary:
	return RACES.get(race, RACES[SOLBORN])


## The row a people flies before any research: race numbers and names.
static func race_def(race: String, id: String) -> Dictionary:
	var key := race + "/" + id
	if not _race_defs.has(key):
		_race_defs[key] = _build(race, id, {})
	return _race_defs[key]


## The row this side flies right now: race numbers and names with the
## side's research folded in.  `race` overrides the side's own people (a
## captured hull keeps the numbers of the people that built it).  Cached;
## do not edit the result.
static func team_def(team: SD2Team, id: String, race: String = "") -> Dictionary:
	if not _team_defs.has(team.id):
		_team_defs[team.id] = {}
	var cache: Dictionary = _team_defs[team.id]
	var r := race if race != "" else team.race
	var key := r + "/" + id
	if not cache.has(key):
		cache[key] = _build(r, id, team.research)
	return cache[key]


## Forget a side's cached rows (after research, or when a match starts).
static func invalidate(team_id: int = -1) -> void:
	if team_id < 0:
		_team_defs.clear()
	else:
		_team_defs.erase(team_id)


static func _build(race: String, id: String, research: Dictionary) -> Dictionary:
	register_all()
	var base := SD2Defs.unit(id)
	if base.is_empty():
		return {}
	var r := race_row(race)
	var d: Dictionary = base.duplicate(true)
	d["race_id"] = race
	d["name"] = NAMES.get(race, {}).get(id, base["name"])
	d["class_name"] = base.get("class_name", base["name"])
	var klass: String = d["class"]
	var hp := float(base["hp"]) * float(r["hp"])
	var speed := float(base["speed"]) * float(r["speed"])
	var sensor := float(base["sensor"])
	var armor := float(base["armor"])
	if klass in ["frigate", "capital", "mothership"]:
		armor += float(r["armor"])
	var shield := float(base.get("shield", 0.0)) + float(base["hp"]) * float(r["hp"]) * float(r["shield"])
	var shield_regen_mul := 1.0
	var hull_regen := float(r["hull_regen"])
	var cargo := float(base.get("cargo", 0.0))
	var dmg := {"kinetic": float(r["kinetic"]), "beam": float(r["beam"]), "missile": float(r["missile"])}
	var reach := {"kinetic": 1.0, "beam": 1.0, "missile": 1.0}
	var repair := 1.0
	var shield_add := 0.0
	var dmg_all := 1.0
	var jump_cost := 1.0
	for tid: String in research.keys():
		var t: Dictionary = SD2FleetTech.TECHS.get(tid, {})
		for e: Dictionary in t.get("effects", []):
			if not e.has("stat"):
				continue
			if e.has("classes") and not (klass in (e["classes"] as Array)):
				continue
			if e.has("ids") and not (id in (e["ids"] as Array)):
				continue
			var mul: float = e.get("mul", 1.0)
			match e["stat"]:
				"hp": hp *= mul
				"shield": shield *= mul
				"shield_add": shield_add += float(e.get("add", 0.0))
				"shield_regen": shield_regen_mul *= mul
				"hull_regen": hull_regen *= mul
				"speed": speed *= mul
				"sensor": sensor *= mul
				"armor": armor += float(e.get("add", 0.0))
				"cargo": cargo *= mul
				"repair": repair *= mul
				"jump_cost": jump_cost *= mul
				"dmg":
					if e.has("kind"):
						dmg[e["kind"]] = float(dmg[e["kind"]]) * mul
					else:
						dmg_all *= mul
				"range":
					if e.has("kind"):
						reach[e["kind"]] = float(reach[e["kind"]]) * mul
					else:
						for k: String in reach.keys():
							reach[k] = float(reach[k]) * mul
	if id == "mine" or id == "drone":
		shield = 0.0
	else:
		shield += float(base["hp"]) * shield_add
	d["hp"] = roundf(hp)
	d["speed"] = speed
	d["accel"] = float(base["accel"]) * speed / maxf(1.0, float(base["speed"]))
	d["sensor"] = sensor
	d["armor"] = armor
	d["shield"] = roundf(shield)
	var regen := float(r["shield_regen"])
	if regen <= 0.0:
		regen = 0.02
	d["shield_regen"] = shield * regen * shield_regen_mul
	d["hull_regen"] = hp * hull_regen
	d["deflect"] = float(r["deflect"]) if shield > 0.0 else 0.0
	d["cargo"] = cargo
	d["repair_rate"] = float(base.get("repair_rate", 0.0)) * repair
	d["cost"] = roundf(float(base["cost"]) * float(r["cost"]) / 5.0) * 5.0
	d["exotics"] = roundf(float(base.get("exotics", 0.0)) * float(r["cost"]) / 5.0) * 5.0
	d["build_time"] = float(base["build_time"]) * float(r["time"])
	# weapons: race and research multipliers, race shot colours, Solborn point defence
	var weapons: Array = []
	for w0: Dictionary in base["weapons"]:
		weapons.append(_weapon(w0, r, dmg, reach, dmg_all))
	if bool(r["free_pdc"]) and klass in ["frigate", "capital"]:
		var has_pdc := false
		for w: Dictionary in weapons:
			if w["id"] == "pdc":
				has_pdc = true
		if not has_pdc:
			weapons.append(_weapon(PDC, r, dmg, reach, dmg_all))
	d["weapons"] = weapons
	# frigates and larger hulls carry a jump drive (the core flies the jump)
	var abilities: Array = d["abilities"]
	if klass in ["frigate", "capital"] and not abilities.has("hyperspace"):
		abilities.append("hyperspace")
	d["jump_cost"] = (float(d["cost"]) * 0.08 + 10.0) * jump_cost
	if BUILDERS.has(id):
		d["builds"] = builds_for(id, race)
	return d


static func _weapon(w0: Dictionary, r: Dictionary, dmg: Dictionary, reach: Dictionary, dmg_all: float) -> Dictionary:
	var w := w0.duplicate(true)
	var group: String = KIND_GROUP.get(w.get("kind", "gun"), "kinetic")
	w["damage"] = float(w["damage"]) * float(dmg[group]) * dmg_all
	w["range"] = float(w["range"]) * float(reach[group])
	if not w.has("color"):
		w["color"] = r["beam_color"] if group == "beam" else r["shot_color"]
	return w


## Damage per second one hull of this row deals to a class of target.
static func dps_vs(def: Dictionary, klass: String) -> float:
	var total := 0.0
	for w: Dictionary in def.get("weapons", []):
		var mult: float = (w.get("vs", {}) as Dictionary).get(klass, 1.0)
		total += float(w["damage"]) / maxf(0.05, float(w["cooldown"])) * mult
	return total


## What a ship is worth to the AI and the score screen.
static func value(def: Dictionary) -> float:
	return float(def.get("cost", 0.0)) + 1.5 * float(def.get("exotics", 0.0))


## The catalogue for the build and fleet screens: one entry per id a
## people can build, with names, costs, stats and what it needs.
static func catalogue(race: String) -> Array:
	var out: Array = []
	for id: String in roster(race):
		var d := race_def(race, id)
		var ws: Array = []
		for w: Dictionary in d["weapons"]:
			ws.append({"id": w["id"], "name": w.get("name", w["id"]), "kind": w["kind"],
				"damage": w["damage"], "cooldown": w["cooldown"], "range": w["range"]})
		var reach := 0.0
		for w: Dictionary in d["weapons"]:
			reach = maxf(reach, float(w["range"]))
		out.append({
			"id": id, "name": d["name"], "class_name": d["class_name"], "class": d["class"],
			"role": d["role"], "description": d.get("desc", ""),
			"cost": d["cost"], "exotics": d["exotics"], "build_time": d["build_time"],
			"pop": d["pop"], "limit": d.get("limit", 0), "requires": d["requires"],
			"hp": d["hp"], "shield": d["shield"], "armor": d["armor"], "speed": d["speed"],
			"sensor": d["sensor"], "range": reach, "abilities": d["abilities"],
			"dps": {"fighter": dps_vs(d, "fighter"), "corvette": dps_vs(d, "corvette"),
				"frigate": dps_vs(d, "frigate"), "capital": dps_vs(d, "capital")},
			"weapons": ws,
		})
	return out
