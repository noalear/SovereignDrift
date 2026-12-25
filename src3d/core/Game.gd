## Game -- the match manager (autoload "Game").
##
## Owns the current world and its view rig, loads the optional modules and
## holds the hooks they plug into.  See docs/SD2_ARCHITECTURE.md.
extends Node

## Each module is a Node script.  Missing files are skipped, so a thread's
## folder can be empty.  Loaded in this order; each gets sd2_register()
## once, right after all modules are created.
const MODULES := {
	"fleet": "res://src3d/fleet/FleetModule.gd",
	"fx": "res://src3d/fx/FxModule.gd",
	"audio": "res://src3d/audio/AudioModule.gd",
	"story": "res://src3d/story/StoryModule.gd",
	"ui": "res://src3d/ui/UIModule.gd",
}
const SAVE_DIR := "user://saves"
const SAVE_VERSION := 1

var world: SD2World
var camera: SD2Camera
var input: SD2Input
var overlay: SD2Overlay
var modules: Dictionary = {}
var player_team_id := 0
var speed := 1.0
var reveal_all := false
## One knob on every weapon hit, for time-to-kill tuning.
var damage_scale := 0.5
var last_result: Dictionary = {}
var test_mode := false
## Sim seconds between autosaves (slot "autosave"); 0 turns it off.
var autosave_every := 240.0
## Where the last thing worth looking at happened (Backspace jumps there).
var last_event_pos := Vector3.INF
var _autosave_t := 0.0

# -- hooks (set by modules in sd2_register) ---------------------------------
## func(unit: SD2Unit) -> Node3D.  The ship's visual; forward is -Z.
var model_factory: Callable
## func(resource: SD2Resource) -> Node3D.
var resource_model_factory: Callable
## func(world: SD2World) -> Node.  Sky, sun, nebula, post effects.
var environment_factory: Callable
## func(team: SD2Team, world: SD2World) -> Node.  The computer commander.
var ai_factory: Callable
## func() -> Node.  The title screen; it calls Game.start() itself.
var menu_factory: Callable
## Each: func(team, def_id, builder) -> String ("" = allowed, else reason).
var build_filters: Array = []
## Each: func(unit, dest) -> String ("" = may jump, else reason).
var jump_filters: Array = []
## Each: func(team, builder) -> float multiplier on build speed.
var build_speed_mods: Array = []
## scenario id -> script path (extends SD2Scenario).
var scenarios: Dictionary = {
	"skirmish": "res://src3d/core/scenarios/Skirmish.gd",
	"sandbox": "res://src3d/core/scenarios/Sandbox.gd",
	"onslaught": "res://src3d/core/scenarios/Onslaught.gd",
	"drift": "res://src3d/core/drift/DriftEncounter.gd",
}
## The Endless Drift run mode (SD2Drift).
var drift: SD2Drift
## Best scores and unlocks, kept across runs in user://sd2_records.json.
var records: Dictionary = {}

var _host: Node
var _view_root: Node
var _modules_loaded := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SD2Defs.ensure_base()
	SD2Hyperspace.install()
	SD2Orders.install()
	_load_records()
	drift = SD2Drift.new()
	drift.name = "Drift"
	add_child(drift)
	Bus.under_attack.connect(_on_under_attack)
	Bus.notify.connect(func(_t, _k, pos):
		if pos is Vector3:
			last_event_pos = pos)
	Bus.sim_tick.connect(_on_sim_tick)


func _exit_tree() -> void:
	# statics that hold callables or resources must be emptied before the
	# engine tears scripts down, or it crashes on the way out
	SD2Orders.handlers.clear()
	SD2Fallback._mats.clear()
	build_filters.clear()
	build_speed_mods.clear()
	jump_filters.clear()


func _on_under_attack(u, _attacker) -> void:
	if world == null or u.team_id != player_team_id:
		return
	last_event_pos = u.pos
	if u.klass == "mothership":
		Bus.notify.emit("The mothership is under attack", "bad", u.pos)
	elif u.klass == "utility":
		Bus.notify.emit("%s under attack" % u.display_name(), "warn", u.pos)
	elif u.klass != "fighter" and u.klass != "corvette":
		Bus.notify.emit("%s under attack" % u.display_name(), "warn", u.pos)


func _on_sim_tick(w, dt: float) -> void:
	if autosave_every <= 0.0 or test_mode or w != world or w.ended or not w.auto_step:
		return
	_autosave_t += dt
	if _autosave_t >= autosave_every:
		_autosave_t = 0.0
		save_game("autosave", true)


## Where worlds are added.  Main sets this; tests may leave it (root).
func set_host(n: Node) -> void:
	_host = n


func load_modules() -> void:
	if _modules_loaded:
		return
	_modules_loaded = true
	for key in MODULES:
		var path: String = MODULES[key]
		if not ResourceLoader.exists(path):
			continue
		var script = load(path)
		if script == null:
			push_error("SD2: module %s failed to load" % path)
			continue
		var node: Node = script.new()
		node.name = "Module_" + key
		add_child(node)
		modules[key] = node
	for key in modules:
		if modules[key].has_method("sd2_register"):
			modules[key].sd2_register()


func register_scenario(id: String, script_path: String) -> void:
	scenarios[id] = script_path


# -- hooks, with core fallbacks ---------------------------------------------

func make_model(u: SD2Unit) -> Node3D:
	if DisplayServer.get_name() == "headless" and not model_factory.is_valid():
		return null
	if model_factory.is_valid():
		var m = model_factory.call(u)
		if m != null:
			return m
	return SD2Fallback.unit_model(u)


func make_resource_model(r: SD2Resource) -> Node3D:
	if resource_model_factory.is_valid():
		var m = resource_model_factory.call(r)
		if m != null:
			return m
	if DisplayServer.get_name() == "headless":
		return null
	return SD2Fallback.resource_model(r)


func build_refusal(team: SD2Team, def_id: String, builder: SD2Unit) -> String:
	for f in build_filters:
		var why: String = str((f as Callable).call(team, def_id, builder))
		if why != "":
			return why
	return ""


func build_speed(team: SD2Team, builder: SD2Unit) -> float:
	var m := 1.0
	for f in build_speed_mods:
		m *= float((f as Callable).call(team, builder))
	return m


# -- match life cycle -------------------------------------------------------

## Start a scenario.  options: {seed, view (default true), ...scenario keys}.
func start(scenario_id: String, options: Dictionary = {}) -> SD2World:
	load_modules()
	stop()
	var path: String = scenarios.get(scenario_id, "")
	if path == "" or not ResourceLoader.exists(path):
		push_error("SD2: unknown scenario '%s'" % scenario_id)
		return null
	_make_world()
	_autosave_t = 0.0
	last_event_pos = Vector3.INF
	if options.has("seed"):
		world.rng.seed = int(options["seed"])
		seed(int(options["seed"]))
	var sc: SD2Scenario = load(path).new()
	sc.name = "Scenario"
	sc.scenario_id = scenario_id
	sc.world = world
	sc.options = options
	world.scenario = sc
	world.add_child(sc)
	sc.setup(world)
	_finish_start(options)
	return world


func _make_world() -> void:
	world = SD2World.new()
	last_result = {}
	speed = 1.0
	var host := _host if _host != null and is_instance_valid(_host) else get_tree().root
	host.add_child(world)


func _finish_start(options: Dictionary) -> void:
	world._rebuild_enemies()
	world._update_visibility()
	if bool(options.get("view", true)) and DisplayServer.get_name() != "headless" or bool(options.get("force_view", false)):
		_make_view()
	Bus.world_ready.emit(world)
	Bus.match_started.emit(world)
	if camera != null:
		var ms := world.mothership(player_team_id)
		if ms != null:
			camera.jump_to(ms.pos, 420.0)
	get_tree().paused = false


func _make_view() -> void:
	_view_root = Node.new()
	_view_root.name = "View"
	world.add_child(_view_root)
	var env: Node = null
	if environment_factory.is_valid():
		env = environment_factory.call(world)
	if env == null:
		env = SD2Fallback.environment()
	_view_root.add_child(env)
	camera = SD2Camera.new()
	camera.name = "Camera"
	_view_root.add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	layer.name = "OverlayLayer"
	layer.layer = 0
	_view_root.add_child(layer)
	overlay = SD2Overlay.new()
	overlay.name = "Overlay"
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	input = SD2Input.new()
	input.name = "Input"
	input.world = world
	input.camera = camera
	_view_root.add_child(input)
	overlay.input = input
	overlay.camera = camera
	overlay.world = world
	if not modules.has("ui"):
		var hud := SD2DebugHUD.new()
		hud.name = "DebugHUD"
		_view_root.add_child(hud)
	if world.scenario != null and world.scenario.scenario_id == "drift":
		var dh := SD2DriftHud.new()
		dh.name = "DriftHud"
		_view_root.add_child(dh)


func stop() -> void:
	if world != null and is_instance_valid(world):
		Bus.world_closing.emit(world)
		world.get_parent().remove_child(world)
		world.queue_free()
	world = null
	camera = null
	input = null
	overlay = null
	get_tree().paused = false


## Called by scenarios (or anything) to finish the match.
func end_match(winner_team_id: int, reason: String) -> void:
	if world == null or world.ended:
		return
	world.ended = true
	last_result = {"winner": winner_team_id, "reason": reason, "time": world.time,
		"won": winner_team_id >= 0 and not world.hostile(winner_team_id, player_team_id)}
	Bus.match_ended.emit(winner_team_id, reason)


func set_paused(p: bool) -> void:
	if world == null:
		return
	world.paused = p
	Bus.paused_changed.emit(p)


func is_paused() -> bool:
	return world != null and world.paused


func set_speed(s: float) -> void:
	speed = clampf(s, 0.25, 8.0)
	Bus.speed_changed.emit(speed)


# -- records ----------------------------------------------------------------

const RECORDS_PATH := "user://sd2_records.json"


func _load_records() -> void:
	var f := FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		records = d


func set_record(key: String, value) -> void:
	records[key] = value
	if test_mode:
		return
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(records))


# -- save / load ------------------------------------------------------------

func save_path(slot: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot]


func save_game(slot := "quick", quiet := false) -> bool:
	if world == null:
		return false
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var data := {
		"version": SAVE_VERSION, "saved_at": Time.get_datetime_string_from_system(),
		"scenario": world.scenario.scenario_id if world.scenario != null else "",
		"scenario_state": world.scenario.save_state() if world.scenario != null else {},
		"options": _plain(world.scenario.options) if world.scenario != null else {},
		"player_team": player_team_id, "world": world.to_dict(), "modules": {},
	}
	if camera != null:
		data["camera"] = camera.to_dict()
	if input != null:
		data["groups"] = input.groups_to_dict()
	Bus.saving.emit(data)
	var f := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	if not quiet:
		Bus.notify.emit("Game saved", "info", null)
	return true


func has_save(slot := "quick") -> bool:
	return FileAccess.file_exists(save_path(slot))


func list_saves() -> Array:
	var out: Array = []
	var d := DirAccess.open(SAVE_DIR)
	if d == null:
		return out
	for fn in d.get_files():
		if fn.ends_with(".json"):
			out.append(fn.trim_suffix(".json"))
	return out


func load_game(slot := "quick") -> SD2World:
	var f := FileAccess.open(save_path(slot), FileAccess.READ)
	if f == null:
		return null
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if not (data is Dictionary):
		return null
	load_modules()
	stop()
	_make_world()
	player_team_id = int(data.get("player_team", 0))
	var options: Dictionary = data.get("options", {})
	var sid: String = str(data.get("scenario", ""))
	var path: String = scenarios.get(sid, "")
	var sc: SD2Scenario = null
	if path != "" and ResourceLoader.exists(path):
		sc = load(path).new()
		sc.name = "Scenario"
		sc.scenario_id = sid
		sc.world = world
		sc.options = options
		world.scenario = sc
		world.add_child(sc)
	world.from_dict(data.get("world", {}))
	if sc != null:
		sc.load_state(data.get("scenario_state", {}))
		sc.resume(world)
	_finish_start(options)
	if camera != null and data.has("camera"):
		camera.from_dict(data["camera"])
	if input != null and data.has("groups"):
		input.groups_from_dict(data["groups"])
	Bus.loaded.emit(data)
	Bus.notify.emit("Game loaded", "info", null)
	return world


func _plain(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var v = d[k]
		if v is String or v is int or v is float or v is bool:
			out[k] = v
	return out
