## Sandbox: your fleet and some rocks, no enemy and no end.  For tests,
## screenshots and trying things out.
extends SD2Scenario


func setup(w: SD2World) -> void:
	var p := w.add_team("Sovereign Fleet", "solborn", Color(0.25, 0.6, 1.0),
		{"is_player": true, "ru": float(options.get("ru", 5000.0))})
	Game.player_team_id = p.id
	var e := w.add_team("Skethra Armada", "skethra", Color(1.0, 0.25, 0.2), {"is_ai": true})
	var ms := w.spawn_unit("mothership", p.id, Vector3.ZERO)
	ms.rally = Vector3(0, 0, -320)
	spawn_group("interceptor", p.id, 5, Vector3(140, 0, -260))
	spawn_group("frigate", p.id, 2, Vector3(-160, 0, -300))
	spawn_group("collector", p.id, 1, Vector3(220, 0, 0))
	scatter_resources(Vector3(560, 20, 120), 10, 240.0)
	if bool(options.get("targets", false)):
		spawn_group("frigate", e.id, 2, Vector3(0, 0, -1400), Vector3.BACK)
		spawn_group("interceptor", e.id, 4, Vector3(100, 20, -1300), Vector3.BACK)


func check_end() -> void:
	pass
