## SD2UIModule -- the interface's entry point (see docs/SD2_ARCHITECTURE.md).
## Game creates this node at boot and calls sd2_register() once.
##
## It gives the game its title screen, and puts the HUD over every world
## that starts.  Other threads reach the interface through this node:
##   Game.modules["ui"].game_ui      the SD2GameUI over the current world (or null)
##   Game.modules["ui"].bridge       its SD2UIBridge: say(), push_alert(), emit_event()
##   Game.modules["ui"].start_tutorial(steps)
class_name SD2UIModule
extends Node

var game_ui: SD2GameUI = null
var bridge: SD2UIBridge = null
var adapter: SD2GameAdapter = null
var menu: Node = null

static var instance: SD2UIModule = null
var live: SD2SettingsLive


func sd2_register() -> void:
	instance = self
	SD2Keys.setup()
	SD2Settings.ensure()
	SD2Settings.apply()
	Game.menu_factory = make_menu
	Game.register_scenario("tutorial", "res://src3d/ui/TutorialScenario.gd")
	live = SD2SettingsLive.new()
	live.name = "SettingsLive"
	add_child(live)
	Bus.world_ready.connect(_on_world_ready)
	Bus.world_closing.connect(_on_world_closing)
	Bus.match_started.connect(_on_match_started)
	var drift: Object = Game.get("drift")
	if drift != null and drift.has_signal("closed"):
		drift.connect("closed", _on_drift_closed)


func _exit_tree() -> void:
	if instance == self:
		instance = null
	Game.menu_factory = Callable()
	SD2UI.release()


func _on_match_started(_world: Variant) -> void:
	_close_menu()


## The player backed out of the Long Drift's chart between sectors.
func _on_drift_closed() -> void:
	if (Game.world == null or not is_instance_valid(Game.world)) and (menu == null or not is_instance_valid(menu)) and not Game.test_mode:
		show_menu.call_deferred()


func make_menu() -> Node:
	if menu != null and is_instance_valid(menu):
		return menu
	menu = SD2MainMenu.new()
	return menu


func _close_menu() -> void:
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	menu = null


## Leave the match and put the title screen back.
static func show_menu() -> void:
	if instance == null:
		return
	Game.stop()
	var m := instance.make_menu()
	if m.get_parent() == null:
		var host: Node = Game._host if Game._host != null and is_instance_valid(Game._host) else instance.get_tree().root
		host.add_child(m)


func _on_world_ready(world: SD2World) -> void:
	_close_menu()
	if DisplayServer.get_name() == "headless" and not Game.test_mode:
		return
	if Game.camera == null and not bool(world.data.get("ui_force", false)) and not _forced:
		return          # a world with no view (a headless sim) needs no HUD
	attach(world)
	live.apply.call_deferred()
	if world.scenario != null and bool(world.scenario.options.get("tutorial", false)) and not Game.test_mode:
		start_tutorial.call_deferred()


var _forced := false


## Put the HUD over `world`.  Tests call this for a world with no view.
func attach(world: SD2World) -> SD2GameUI:
	detach()
	bridge = SD2UIBridge.new()
	adapter = SD2GameAdapter.new(bridge, world)
	bridge.set_provider(adapter)
	game_ui = SD2GameUI.new(bridge)
	adapter.ui = game_ui
	world.add_child(game_ui)
	game_ui.add_child(adapter)
	return game_ui


func detach() -> void:
	if game_ui != null and is_instance_valid(game_ui):
		game_ui.queue_free()
	game_ui = null
	bridge = null
	adapter = null


func _on_world_closing(_world) -> void:
	game_ui = null
	bridge = null
	adapter = null


## A line of dialogue on the HUD (story and tutorial threads).
func say(speaker: String, text: String, seconds: float = 0.0) -> void:
	if bridge != null:
		bridge.say(speaker, text, seconds)


## Run a tutorial over the current HUD.  `steps` is a list of step
## Dictionaries (see SD2Tutorial); with none, the built-in first-flight
## tutorial runs.
func start_tutorial(steps: Array = []) -> Node:
	if game_ui == null or not is_instance_valid(game_ui):
		return null
	var t := SD2Tutorial.new(game_ui, steps)
	game_ui.root.add_child(t)
	game_ui.root.move_child(t, game_ui.tooltip.get_index())
	game_ui.tutorial = t
	return t
