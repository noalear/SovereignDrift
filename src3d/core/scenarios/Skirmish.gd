## Skirmish: your mothership and a starter fleet against one or more
## computer commanders.  options: {enemies: 1..3, difficulty: 0..2,
## race, enemy_race, ru}.
extends SD2Scenario

const COLORS := {"solborn": Color(0.25, 0.6, 1.0), "skethra": Color(1.0, 0.25, 0.2),
	"ephyri": Color(0.2, 0.95, 0.6), "pirate": Color(1.0, 0.75, 0.2)}

var _ais: Array = []


func setup(w: SD2World) -> void:
	var enemies: int = clampi(int(options.get("enemies", 1)), 1, 3)
	var diff: int = clampi(int(options.get("difficulty", 1)), 0, 2)
	var race: String = options.get("race", "solborn")
	var start_ru: float = options.get("ru", 1500.0)
	w.bounds = 5200.0
	var p := w.add_team("Sovereign Fleet", race, COLORS.get(race, Color.CORNFLOWER_BLUE),
		{"is_player": true, "ru": start_ru, "income": 6.0})
	Game.player_team_id = p.id
	var foes := ["skethra", "ephyri", "pirate"]
	foes.erase(race)
	var spots := [Vector3(0, 0, -2600), Vector3(2500, 120, -900), Vector3(-2500, -120, -900)]
	var home := Vector3(0, 0, 1400)
	_place_base(w, p.id, home, Vector3.FORWARD)
	scatter_resources(home + Vector3(520, 20, 160), 9, 230.0)
	scatter_resources(home + Vector3(-640, -40, -260), 7, 200.0)
	for i in enemies:
		var er: String = options.get("enemy_race", foes[i % foes.size()])
		var e := w.add_team("%s Armada" % er.capitalize(), er, COLORS.get(er, Color.RED),
			{"is_ai": true, "ru": start_ru * (0.8 + 0.3 * diff), "income": 6.0 + 5.0 * diff})
		var at: Vector3 = spots[i]
		_place_base(w, e.id, at, (home - at).normalized())
		scatter_resources(at + Vector3(-480, 30, 200), 8, 220.0)
	# contested fields in the middle
	scatter_resources(Vector3(0, 60, -600), 12, 420.0, 2200.0)
	scatter_resources(Vector3(-1400, -80, 300), 6, 260.0, 1800.0)
	scatter_resources(Vector3(1400, 90, 200), 6, 260.0, 1800.0)
	_make_ais(w)


func resume(w: SD2World) -> void:
	_make_ais(w)


func _place_base(w: SD2World, team_id: int, at: Vector3, facing: Vector3) -> void:
	var ms := w.spawn_unit("mothership", team_id, at, facing)
	var side := facing.cross(Vector3.UP).normalized()
	ms.rally = at + facing * 320.0
	spawn_group("interceptor", team_id, 5, at + facing * 260.0 + side * 120.0, facing)
	spawn_group("corvette", team_id, 2, at + facing * 240.0 - side * 150.0, facing)
	spawn_group("frigate", team_id, 1, at + facing * 330.0, facing)
	spawn_group("collector", team_id, 2, at + side * 220.0, facing)
	spawn_group("scout", team_id, 1, at + facing * 380.0 + Vector3.UP * 40.0, facing)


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
