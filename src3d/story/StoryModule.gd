## The story module of Sovereign Drift II (Game.modules["story"]).
##
## Registers the twelve campaign missions as scenarios and is the one
## place the menus and the HUD ask about the campaign:
##
##   var story = Game.modules["story"]
##   story.listing()              # missions for a campaign screen
##   story.play("m03_hammerfall") # start one (carries fleet and choices)
##   story.play_next()            # continue the campaign
##   story.director()             # the running SD2Story, or null
##   story.choose("deal")         # answer a pending choice
##
## While a mission runs, the director's signals carry everything a HUD
## needs: objective_changed, timer_changed, choice_offered, choice_made,
## cinematic_changed, mission_ended.  Lines arrive on Bus.speech and the
## objective list on Bus.objectives_changed.
extends Node

signal mission_starting(id: String, info: Dictionary)
signal director_ready(story: SD2Story)

const SCENARIO := "res://src3d/story/MissionScenario.gd"


func sd2_register() -> void:
	for id in SD2Campaign.MISSIONS:
		Game.register_scenario(id, SCENARIO)
	Bus.world_ready.connect(_on_world_ready)


func _on_world_ready(w: SD2World) -> void:
	# the fleet catalog may have registered since a hull was last resolved
	if w.scenario is SD2MissionScenario:
		director_ready.emit(w.scenario.story)


## The running mission's director, or null in a skirmish.
func director() -> SD2Story:
	if Game.world != null and is_instance_valid(Game.world) and Game.world.scenario is SD2MissionScenario:
		return Game.world.scenario.story
	return null


func listing() -> Array:
	return SD2Campaign.listing()


func mission_info(id: String) -> Dictionary:
	var m := SD2Campaign.load_mission(id)
	return m.info() if m != null else {}


## The briefing as [{speaker, name, text, clip}], for a briefing screen.
func briefing(id: String) -> Array:
	var out: Array = []
	for line_id in mission_info(id).get("brief", []):
		var who := SD2Lines.speaker(line_id)
		out.append({"id": line_id, "speaker": who, "name": SD2Lines.speaker_info(who).get("name", who),
			"text": SD2Lines.text(line_id), "clip": SD2Lines.clip_path(line_id)})
	return out


## Start a mission.  The fleet and choices of the campaign so far come
## along when the mission before it is the one last won.
func play(id: String, extra: Dictionary = {}) -> SD2World:
	if not SD2Campaign.MISSIONS.has(id):
		push_error("SD2 story: no mission %s" % id)
		return null
	SD2StoryUnits.reset()
	var s := SD2Campaign.load_state()
	var opts := extra.duplicate()
	if not opts.has("flags"):
		opts["flags"] = s.get("flags", {}).duplicate()
	var order: Array = SD2Campaign.order()
	var i := order.find(id)
	if not opts.has("fleet") and i > 0 and s.get("last", "") == order[i - 1]:
		opts["fleet"] = s.get("fleet", [])
		opts["ru"] = s.get("ru", 0.0)
		opts["exotics"] = s.get("exotics", 0.0)
	if not opts.has("research"):
		opts["research"] = s.get("research", [])
	mission_starting.emit(id, mission_info(id))
	return Game.start(id, opts)


func play_next() -> SD2World:
	var id := SD2Campaign.next_id()
	if id == "":
		id = SD2Campaign.order()[0]
	return play(id)


func next_id() -> String:
	return SD2Campaign.next_id()


func choose(option: String) -> void:
	var d := director()
	if d != null:
		d.choose(option)


func reset_campaign() -> void:
	SD2Campaign.reset()
