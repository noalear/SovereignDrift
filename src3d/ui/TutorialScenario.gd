## The tutorial's map: your Mothership, a few ships, a field close by and
## nobody to bother you until the lesson calls for raiders.
class_name SD2TutorialScenario
extends SD2Scenario

var raider_team := -1
var raiders: Array = []


func setup(w: SD2World) -> void:
	w.bounds = 4200.0
	w.data["title"] = "First Flight"
	var p := w.add_team("Sovereign Fleet", "solborn", Color(0.25, 0.6, 1.0), {"is_player": true, "ru": 1400.0, "income": 6.0})
	Game.player_team_id = p.id
	var e := w.add_team("Skethra Raiders", "skethra", Color(1.0, 0.25, 0.2), {"ru": 0.0})
	raider_team = e.id
	var ms := w.spawn_unit("mothership", p.id, Vector3.ZERO, Vector3.FORWARD)
	ms.rally = Vector3(0, 0, -340)
	spawn_group("collector", p.id, 2, Vector3(230, 0, 40))
	spawn_group("interceptor", p.id, 5, Vector3(130, 0, -280))
	spawn_group("corvette", p.id, 2, Vector3(-160, 0, -260))
	spawn_group("scout", p.id, 1, Vector3(0, 40, -400))
	scatter_resources(Vector3(620, 20, -80), 11, 240.0, 1800.0)
	scatter_resources(Vector3(-700, -40, 260), 6, 200.0, 1400.0)


func resume(w: SD2World) -> void:
	for t in w.teams:
		if not t.is_player:
			raider_team = t.id
	raiders = w.units_of(raider_team)


## The lesson's fight: a small wing that comes straight for the Mothership.
func spawn_raiders() -> Array:
	if world == null or raider_team < 0:
		return []
	var ms := world.mothership(Game.player_team_id)
	var home := ms.pos if ms != null else Vector3.ZERO
	var from := home + Vector3(-300, 60, -1700)
	raiders = spawn_group("interceptor", raider_team, 4, from, (home - from).normalized())
	raiders.append_array(spawn_group("gunship", raider_team, 1, from + Vector3(80, 0, -120), (home - from).normalized()))
	SD2Orders.attack_move(raiders, home + Vector3(0, 0, -260), false)
	Bus.notify.emit("Raiders inbound", "bad", from)
	return raiders


func raiders_left() -> int:
	var n := 0
	for u in raiders:
		if SD2Unit.ok(u):
			n += 1
	return n


## Only losing the Mothership ends it; the tutorial itself calls the win.
func check_end() -> void:
	if world.mothership(Game.player_team_id) == null:
		Game.end_match(raider_team, "Your mothership was lost")


func save_state() -> Dictionary:
	return {"raider_team": raider_team}


func load_state(d: Dictionary) -> void:
	raider_team = int(d.get("raider_team", raider_team))
