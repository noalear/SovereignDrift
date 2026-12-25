## SD2MissionScenario -- one campaign mission as a match.  Every mission
## id in SD2Campaign.MISSIONS is registered against this script; it loads
## the mission's data, lays out the map through SD2StoryWorldGame and lets
## the director (SD2Story) run it on the sim clock.
##
## options: {fleet: Array (a core fleet snapshot to carry in), ru: float,
## research: Array of tech ids, exotics: float,
## flags: Dictionary (campaign choices so far), record: bool (write the
## campaign save on a win, default true)}
class_name SD2MissionScenario
extends SD2Scenario

var mission: SD2Mission = null
var story: SD2Story = null
var adapter: SD2StoryWorldGame = null
## the result of the win just recorded (see SD2Campaign.record_result)
var result: Dictionary = {}
var hud: SD2StoryHud = null
var _pending_state := {}


func setup(w: SD2World) -> void:
	_make(w)
	story.begin(mission, adapter, options.get("flags", {}))
	_push_objectives()


func resume(w: SD2World) -> void:
	_make(w)
	# lay the beats out without touching the world, then restore
	story.mission = mission
	story.world = adapter
	story.info = mission.info()
	story._beats = mission.beats()
	story.objectives = {}
	var defs: Dictionary = story.info.get("objectives", {})
	for oid in defs:
		story.objectives[oid] = {"text": defs[oid].get("text", oid), "kind": defs[oid].get("kind", "primary"), "state": "hidden"}
	adapter.info = story.info
	var pts: Dictionary = story.info.get("points", {})
	for k in pts:
		adapter.points[k] = pts[k] * SD2StoryWorldGame.SCALE
	adapter.from_dict(_pending_state.get("world", {}))
	story.from_dict(_pending_state.get("story", {}))
	_push_objectives()
	hud.sync()


func _make(w: SD2World) -> void:
	mission = SD2Campaign.load_mission(scenario_id)
	adapter = SD2StoryWorldGame.new()
	adapter.bind(w, self, options)
	story = SD2Story.new()
	story.name = "Story"
	story.set_process(false)          # ticked from the sim, so it pauses with the game
	add_child(story)
	story.comms = SD2Comms.shared(self)
	story.objective_changed.connect(func(_id, _state, _text, _kind): _push_objectives())
	story.choice_offered.connect(_on_choice_offered)
	story.choice_made.connect(_on_choice_made)
	story.mission_ended.connect(_on_mission_ended)
	hud = SD2StoryHud.new()
	add_child(hud)
	hud.bind(story)
	var audio = Game.modules.get("audio")
	if audio != null and audio.has_method("set_story_running"):
		audio.set_story_running(true)


func _exit_tree() -> void:
	if adapter != null:
		adapter.unbind()
	var audio = Game.modules.get("audio")
	if audio != null and is_instance_valid(audio) and audio.has_method("set_story_running"):
		audio.set_story_running(false)


func tick(dt: float) -> void:
	if story != null:
		story.advance(dt)


## The story decides when a mission ends, not the skirmish rule.
func check_end() -> void:
	pass


func save_state() -> Dictionary:
	return {"story": story.to_dict(), "world": adapter.to_dict()}


func load_state(d: Dictionary) -> void:
	_pending_state = d


func _push_objectives() -> void:
	Bus.objectives_changed.emit(story.objective_list())


func _on_choice_offered(_id: String, _prompt: String, _options: Array) -> void:
	# the world waits while the player decides
	if Game.camera != null:
		Game.set_paused(true)


func _on_choice_made(_id: String, _option: String) -> void:
	if Game.is_paused():
		Game.set_paused(false)


func _on_mission_ended(won: bool, id: String) -> void:
	if won and bool(options.get("record", true)):
		var snap: Array = world.fleet_snapshot(adapter.player_id)
		var team := world.team(adapter.player_id)
		SD2Campaign.record_win(id, story.flags, snap, team.ru, team.research.keys(), adapter.exotics())
		# the bonus objectives this play-through showed, and how many it met
		var bonus := 0
		var bonus_of := 0
		for oid in story.objectives:
			var o: Dictionary = story.objectives[oid]
			if o.kind == "secondary" and o.state != "hidden":
				bonus_of += 1
				if o.state == "done":
					bonus += 1
		result = SD2Campaign.record_result(id, int(options.get("difficulty", SD2Campaign.difficulty())), bonus, bonus_of, story.time)
