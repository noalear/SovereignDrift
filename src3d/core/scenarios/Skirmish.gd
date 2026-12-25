## Skirmish: your mothership and a starter fleet against one to three
## computer commanders.
##
## options: {map: id in MAPS, enemies: 1..3, difficulty: 0..2 (easy, normal,
##   hard), race, enemy_race, ru (starting resources), fleet: 0..2 (starter
##   fleet size), seed}
## The UI reads SD2Skirmish.MAPS, DIFFICULTIES and FLEETS for its setup screen.
class_name SD2Skirmish
extends SD2Scenario

const COLORS := {"solborn": Color(0.25, 0.6, 1.0), "skethra": Color(1.0, 0.25, 0.2),
	"ephyri": Color(0.2, 0.95, 0.6), "pirate": Color(1.0, 0.75, 0.2)}
const DIFFICULTIES := ["Easy", "Normal", "Hard"]
const FLEETS := ["Scouting party", "Battle group", "Armada"]
const MAP_ORDER := ["crossing", "belt", "deep", "triad", "shoals"]
## home is the player's start, foes the enemy starts (first N used), fields
## are [x, y, z, rocks, spread, amount each].
const MAPS := {
	"crossing": {"sky": "azure", "name": "The Crossing", "max_enemies": 2,
		"desc": "Two fleets, one rich field between them. A straight fight.",
		"bounds": 5200.0, "home": [0, 0, 1900],
		"foes": [[0, 0, -2600], [2600, 150, -700]],
		"fields": [[0, 60, -350, 14, 420, 2200], [-1500, -80, 300, 7, 260, 1800], [1500, 90, 200, 7, 260, 1800]]},
	"belt": {"sky": "ember", "name": "Kuiper Reach", "max_enemies": 3,
		"desc": "A thick belt of rock rings the map. Plenty to mine, nowhere to hide.",
		"bounds": 5600.0, "home": [0, 0, 2800],
		"foes": [[0, 0, -2800], [2800, 0, 0], [-2800, 0, 0]],
		"fields": [[1400, 0, 1400, 10, 380, 1800], [-1400, 0, 1400, 10, 380, 1800],
			[1400, 0, -1400, 10, 380, 1800], [-1400, 0, -1400, 10, 380, 1800], [0, 0, 0, 16, 520, 2600]]},
	"deep": {"sky": "violet", "name": "The Deep", "max_enemies": 2,
		"desc": "The enemy sits far below you. Use the height: come down on them.",
		"bounds": 5200.0, "home": [0, 900, 1700],
		"foes": [[0, -900, -1900], [-2400, -600, 400]],
		"fields": [[0, 0, 0, 12, 380, 2400], [900, 500, 900, 6, 220, 1600], [-900, -500, -900, 6, 220, 1600]]},
	"triad": {"sky": "verdant", "name": "Triad", "max_enemies": 2,
		"desc": "Three corners, one centre. Whoever holds the middle gets rich.",
		"bounds": 5400.0, "home": [0, 0, 2700],
		"foes": [[2340, 0, -1350], [-2340, 0, -1350]],
		"fields": [[0, 0, 0, 18, 480, 2600], [1300, 60, 800, 6, 240, 1500], [-1300, -60, 800, 6, 240, 1500], [0, 0, -1500, 6, 240, 1500]]},
	"shoals": {"sky": "ember", "name": "Ember Shoals", "max_enemies": 3,
		"desc": "Small poor fields everywhere. Expand early or starve.",
		"bounds": 5600.0, "home": [-2400, 0, 2400],
		"foes": [[2400, 0, -2400], [2400, 200, 2400], [-2400, -200, -2400]],
		"fields": [[0, 0, 0, 5, 200, 1200], [1200, 100, 0, 5, 200, 1200], [-1200, -100, 0, 5, 200, 1200],
			[0, 80, 1200, 5, 200, 1200], [0, -80, -1200, 5, 200, 1200], [1900, 0, 900, 4, 180, 1000],
			[-1900, 0, -900, 4, 180, 1000], [900, 0, -1900, 4, 180, 1000], [-900, 0, 1900, 4, 180, 1000]]},
}

var _ais: Array = []


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func setup(w: SD2World) -> void:
	var map_id: String = options.get("map", "crossing")
	if not MAPS.has(map_id):
		map_id = "crossing"
	var map: Dictionary = MAPS[map_id]
	var enemies: int = clampi(int(options.get("enemies", 1)), 1, int(map["max_enemies"]))
	var diff: int = clampi(int(options.get("difficulty", 1)), 0, 2)
	var fleet: int = clampi(int(options.get("fleet", 1)), 0, 2)
	var race: String = options.get("race", "solborn")
	var start_ru: float = options.get("ru", 1500.0)
	w.bounds = float(map["bounds"])
	w.data["map"] = map_id
	w.data["sky"] = options.get("sky", map.get("sky", "azure"))
	var p := w.add_team("Sovereign Fleet", race, COLORS.get(race, Color.CORNFLOWER_BLUE),
		{"is_player": true, "ru": start_ru, "income": 6.0})
	Game.player_team_id = p.id
	var foes := ["skethra", "ephyri", "pirate", "solborn"]
	foes.erase(race)
	var home := _v(map["home"])
	var centre := Vector3.ZERO
	_place_base(w, p.id, home, (centre - home).normalized(), fleet)
	for i in enemies:
		var er: String = options.get("enemy_race", foes[i % foes.size()])
		var e := w.add_team("%s Armada" % Names.RACE[["ephyri", "solborn", "skethra", "pirate"].find(er)] if er in ["ephyri", "solborn", "skethra", "pirate"] else er.capitalize(),
			er, COLORS.get(er, Color.RED),
			{"is_ai": true, "ru": start_ru * (0.7 + 0.3 * diff), "income": 4.0 + 4.0 * diff})
		# several enemies fight each other too unless told otherwise
		if bool(options.get("allied_enemies", true)):
			e.ally_group = 99
		var at := _v(map["foes"][i])
		_place_base(w, e.id, at, (home - at).normalized(), mini(fleet, diff + 0) if diff == 0 else fleet)
	for f in map["fields"]:
		scatter_resources(Vector3(f[0], f[1], f[2]), int(f[3]), float(f[4]), float(f[5]))
	_make_ais(w)


func resume(w: SD2World) -> void:
	_make_ais(w)


func _place_base(w: SD2World, team_id: int, at: Vector3, facing: Vector3, fleet: int) -> void:
	facing = Vector3(facing.x, 0.0, facing.z).normalized()
	var ms := w.spawn_unit("mothership", team_id, at, facing)
	var side := facing.cross(Vector3.UP).normalized()
	ms.rally = at + facing * 340.0
	# every base starts beside a field of its own
	scatter_resources(at + side * 560.0 + facing * 120.0 + Vector3.UP * 20.0, 9, 230.0)
	scatter_resources(at - side * 640.0 - facing * 200.0 - Vector3.UP * 40.0, 6, 200.0)
	spawn_group("collector", team_id, 2, at + side * 230.0, facing)
	spawn_group("scout", team_id, 1 + fleet, at + facing * 400.0 + Vector3.UP * 40.0, facing)
	spawn_group("interceptor", team_id, 3 + fleet * 2, at + facing * 280.0 + side * 130.0, facing)
	if fleet >= 1:
		spawn_group("corvette", team_id, 2, at + facing * 260.0 - side * 160.0, facing)
		spawn_group("frigate", team_id, fleet, at + facing * 360.0, facing)
	if fleet >= 2:
		spawn_group("bomber", team_id, 4, at + facing * 220.0 + Vector3.UP * 70.0, facing)
		spawn_group("destroyer", team_id, 1, at + facing * 480.0 - side * 60.0, facing)


func _make_ais(w: SD2World) -> void:
	for t in w.teams:
		if not t.is_ai:
			continue
		var ai: Node = null
		if Game.ai_factory.is_valid():
			ai = Game.ai_factory.call(t, w)
		if ai == null:
			var b := SD2BasicAI.new()
			b.team = t
			b.world = w
			b.difficulty = int(options.get("difficulty", 1))
			ai = b
		ai.name = "AI_%d" % t.id
		add_child(ai)
		_ais.append(ai)


func tick(dt: float) -> void:
	for ai in _ais:
		if ai.has_method("step"):
			ai.step(dt)
