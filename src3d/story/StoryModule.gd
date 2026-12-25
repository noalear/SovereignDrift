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
##   story.open_campaign_screen() # the campaign page (a Control)
##   story.launch("m03_...")      # storyboard, briefing, then the mission
##
## play() and play_next() run the storyboard and the briefing first when
## there is a screen to show them on; pass {"skip_intro": true} to go
## straight in.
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
## along when the mission before it is the one last won.  With a window
## to show it in, the storyboard and briefing play first and this returns
## null; the mission starts when they end.
func play(id: String, extra: Dictionary = {}) -> SD2World:
	if not SD2Campaign.MISSIONS.has(id):
		push_error("SD2 story: no mission %s" % id)
		return null
	if _wants_intro(extra):
		launch(id, extra)
		return null
	return start_mission(id, extra)


func _wants_intro(extra: Dictionary) -> bool:
	if bool(extra.get("skip_intro", false)) or Game.test_mode:
		return false
	return DisplayServer.get_name() != "headless"


## Straight into the mission, no storyboard.
func start_mission(id: String, extra: Dictionary = {}) -> SD2World:
	SD2StoryUnits.reset()
	var s := SD2Campaign.load_state()
	var opts := extra.duplicate()
	opts.erase("skip_intro")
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


# ------------------------------------------------------------- the screens

func has_campaign_screen() -> bool:
	return true


## The campaign page.  Add it over a menu; it frees itself on Back and
## when a mission is launched from it.
func open_campaign_screen() -> Control:
	var scr := SD2CampaignScreen.new()
	scr.launch.connect(func(id: String):
		launch(id)
		scr.queue_free())
	scr.watch.connect(func(anim_id: String): show_storyboard(anim_id))
	return scr


## Storyboard, briefing, then the mission.
func launch(id: String, extra: Dictionary = {}) -> SD2MissionIntro:
	_drop_intro()
	if Game.world != null and is_instance_valid(Game.world):
		Game.stop()
	var intro := _make_intro()
	intro.finished.connect(func():
		_drop_intro()
		var opts := extra.duplicate()
		opts["skip_intro"] = true
		start_mission(id, opts))
	intro.start(id)
	return intro


## Only the pictures (a replay from the campaign page, or the epilogue).
func show_storyboard(anim_id: String, then: Callable = Callable()) -> SD2MissionIntro:
	_drop_intro()
	var intro := _make_intro()
	intro.finished.connect(func():
		_drop_intro()
		if then.is_valid():
			then.call())
	intro.start_storyboard(anim_id)
	return intro


var _intro_layer: CanvasLayer = null


func _make_intro() -> SD2MissionIntro:
	_intro_layer = CanvasLayer.new()
	_intro_layer.layer = 60          # over menus and the HUD
	_intro_layer.name = "StoryIntro"
	get_tree().root.add_child(_intro_layer)
	var intro := SD2MissionIntro.new()
	_intro_layer.add_child(intro)
	return intro


func _drop_intro() -> void:
	if _intro_layer != null and is_instance_valid(_intro_layer):
		_intro_layer.queue_free()
	_intro_layer = null


func intro_showing() -> bool:
	return _intro_layer != null and is_instance_valid(_intro_layer)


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
