## SD2SettingsLive -- carries the player's settings into the running game.
##
## SD2Settings only stores values and looks after the window and the sound
## buses.  Everything that needs the 3D game (camera, overlay, lights,
## effects, autosave, comms) is done here, so the settings table can still
## be used by tools that run without the game's autoloads.
##
## A setting whose hook is missing in this build is put in
## SD2Settings.hidden, and the Settings screen leaves it out: nothing is
## offered that would do nothing.
class_name SD2SettingsLive
extends Node

## camera property -> setting
const CAMERA := {"pan_scale": "camera_speed", "rotate_scale": "camera_rotate_speed", "zoom_scale": "zoom_speed", "invert_y": "invert_orbit_y"}
const DETAIL := {"low": 0.45, "medium": 0.7, "high": 1.0}

var _paused_by_focus := false
var _muted_by_focus := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SD2Settings.hub().changed.connect(apply)
	_find_hooks()
	apply()


## Which settings have nothing to drive in this build.
func _find_hooks() -> void:
	var hidden: Array[String] = []
	var cam_props := _script_props(SD2Camera as Script)
	for prop: String in CAMERA:
		if not cam_props.has(prop):
			hidden.append(str(CAMERA[prop]))
	if not _script_props(SD2Overlay as Script).has("show_icons"):
		hidden.append("far_icons")
	var audio: Object = Game.modules.get("audio")
	if audio == null or not ("chatter_level" in audio):
		hidden.append("unit_chatter")
	if not Game.modules.has("fx"):
		hidden.append("effects")
	SD2Settings.hidden = hidden


func _script_props(s: Script) -> Array:
	var out := []
	for p in s.get_script_property_list():
		out.append(str(p["name"]))
	return out


## Apply one setting, or all of them when `id` is empty.  Safe to call at
## any time: whatever is not there yet is picked up on the next world.
func apply(id: String = "") -> void:
	var all := id.is_empty()
	if all:
		_find_hooks()
	if all or id == "autosave":
		Game.autosave_every = float(SD2Settings.get_value("autosave")) * 60.0
	var cam: SD2Camera = Game.camera
	if cam != null and is_instance_valid(cam):
		if all or id == "edge_pan":
			cam.edge_pan = bool(SD2Settings.get_value("edge_pan"))
		for prop: String in CAMERA:
			if (all or id == CAMERA[prop]) and prop in cam:
				cam.set(prop, SD2Settings.get_value(str(CAMERA[prop])))
	var over: SD2Overlay = Game.overlay
	if over != null and is_instance_valid(over):
		if all or id == "health_bars":
			over.show_all_bars = str(SD2Settings.get_value("health_bars")) == "always"
		if (all or id == "far_icons") and "show_icons" in over:
			over.set("show_icons", bool(SD2Settings.get_value("far_icons")))
	var audio: Object = Game.modules.get("audio")
	if audio != null and "chatter_level" in audio and (all or id == "unit_chatter"):
		audio.set("chatter_level", str(SD2Settings.get_value("unit_chatter")))
	if all or id == "effects":
		var fxm: Object = Game.modules.get("fx")
		var fx: Variant = fxm.get("fx") if fxm != null else null
		if fx is Object and is_instance_valid(fx) and "detail" in fx:
			fx.set("detail", float(DETAIL.get(str(SD2Settings.get_value("effects")), 1.0)))
	if DisplayServer.get_name() == "headless":
		return
	_apply_video(id)


func _apply_video(id: String) -> void:
	var all := id.is_empty()
	var vp := get_viewport()
	if vp == null:
		return
	var forward := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	if all or id == "antialias":
		var aa := str(SD2Settings.get_value("antialias"))
		vp.msaa_3d = Viewport.MSAA_4X if aa == "msaa4" else (Viewport.MSAA_2X if aa == "msaa2" else Viewport.MSAA_DISABLED)
		if forward:
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa in ["fxaa", "msaa4"] else Viewport.SCREEN_SPACE_AA_DISABLED
			vp.use_taa = aa == "taa"
	if all or id == "render_scale":
		vp.scaling_3d_scale = clampf(float(SD2Settings.get_value("render_scale")), 0.5, 1.0)
	if Game.world == null or not is_instance_valid(Game.world):
		return
	var root := get_tree().root
	if all or id == "bloom":
		for n in root.find_children("*", "WorldEnvironment", true, false):
			var env: Environment = (n as WorldEnvironment).environment
			if env != null:
				env.glow_enabled = bool(SD2Settings.get_value("bloom"))
	if all or id == "shadows":
		var sh := str(SD2Settings.get_value("shadows"))
		for n in root.find_children("*", "DirectionalLight3D", true, false):
			var light := n as DirectionalLight3D
			# only lights that were built to cast shadows get them back
			if not light.has_meta("sd2_shadow"):
				light.set_meta("sd2_shadow", light.shadow_enabled)
			light.shadow_enabled = bool(light.get_meta("sd2_shadow")) and sh != "off"
		if forward:
			RenderingServer.directional_shadow_atlas_set_size(2048 if sh == "low" else 4096, true)


## The window lost or got back the player's attention.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if bool(SD2Settings.get_value("mute_unfocused")):
			var i := AudioServer.get_bus_index("Master")
			if not AudioServer.is_bus_mute(i):
				AudioServer.set_bus_mute(i, true)
				_muted_by_focus = true
		if bool(SD2Settings.get_value("pause_on_focus_loss")) and not Game.test_mode and Game.world != null and is_instance_valid(Game.world) \
				and not Game.world.ended and not Game.is_paused():
			Game.set_paused(true)
			_paused_by_focus = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _muted_by_focus:
			_muted_by_focus = false
			SD2Settings.apply("master_volume")
		if _paused_by_focus:
			_paused_by_focus = false
			# a menu the player opened meanwhile keeps the game held
			var ui: SD2GameUI = SD2UIModule.instance.game_ui if SD2UIModule.instance != null else null
			if Game.world != null and is_instance_valid(Game.world) and (ui == null or not is_instance_valid(ui) or ui.screen == null):
				Game.set_paused(false)
