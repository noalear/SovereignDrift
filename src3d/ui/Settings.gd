## SD2Settings -- the player's preferences for Sovereign Drift II, saved
## to user://sd2_settings.cfg.
##
## One table (OPTIONS) describes every setting: its section, kind, range
## and the words shown for it.  The Settings screen builds itself from
## that table, so a new option needs one row here and nothing else.
## Game code reads values with SD2Settings.get_value("camera_speed") and
## hears changes through SD2Settings.changed (an Object's signal, see hub()).
class_name SD2Settings
extends RefCounted

const PATH := "user://sd2_settings.cfg"

## id -> {section, name, kind ("bool" / "slider" / "choice"), default, and
## for a slider min, max, step, unit; for a choice options [[value, label]]; desc}
const OPTIONS := {
	# Game
	"autosave": {"section": "Game", "name": "Autosave", "kind": "choice", "default": 5, "options": [[0, "Off"], [3, "Every 3 minutes"], [5, "Every 5 minutes"], [10, "Every 10 minutes"]], "desc": "Saves the mission in the background."},
	"tutorial_hints": {"section": "Game", "name": "First-time hints", "kind": "bool", "default": true, "desc": "A short tip the first time something new comes up."},
	"pause_on_focus_loss": {"section": "Game", "name": "Pause when the window loses focus", "kind": "bool", "default": true, "desc": "Single player only."},
	"confirm_scuttle": {"section": "Game", "name": "Confirm scuttle and retire", "kind": "bool", "default": true, "desc": "Ask before a ship is destroyed or broken up on your order."},
	"subtitles": {"section": "Game", "name": "Subtitles", "kind": "bool", "default": true, "desc": "Show spoken lines as text."},
	# Camera and controls
	"camera_speed": {"section": "Controls", "name": "Camera pan speed", "kind": "slider", "default": 1.0, "min": 0.4, "max": 2.5, "step": 0.1, "unit": "x", "desc": "How fast the keys and the screen edge move the camera."},
	"camera_rotate_speed": {"section": "Controls", "name": "Camera rotate speed", "kind": "slider", "default": 1.0, "min": 0.4, "max": 2.5, "step": 0.1, "unit": "x", "desc": ""},
	"zoom_speed": {"section": "Controls", "name": "Zoom speed", "kind": "slider", "default": 1.0, "min": 0.4, "max": 2.5, "step": 0.1, "unit": "x", "desc": ""},
	"edge_pan": {"section": "Controls", "name": "Pan at the screen edge", "kind": "bool", "default": true, "desc": "Move the camera when the mouse touches the edge of the screen."},
	"invert_orbit_y": {"section": "Controls", "name": "Invert orbit up / down", "kind": "bool", "default": false, "desc": ""},
	"pad_cursor_speed": {"section": "Controls", "name": "Gamepad camera speed", "kind": "slider", "default": 1.0, "min": 0.4, "max": 2.5, "step": 0.1, "unit": "x", "desc": "How fast the sticks move, turn and zoom the view."},
	"pad_vibration": {"section": "Controls", "name": "Gamepad vibration", "kind": "bool", "default": true, "desc": "A short rumble when your ships come under attack or a ship is lost."},
	# Interface
	"ui_scale": {"section": "Interface", "name": "Interface size", "kind": "slider", "default": 1.0, "min": 0.75, "max": 1.5, "step": 0.05, "unit": "x", "desc": "Makes every panel and its text bigger or smaller."},
	"health_bars": {"section": "Interface", "name": "Health bars over ships", "kind": "choice", "default": "damaged", "options": [["damaged", "Hit or selected"], ["always", "Always"]], "desc": "Always: every ship in view carries its bar."},
	"show_ranges": {"section": "Interface", "name": "Weapon range rings on selection", "kind": "bool", "default": false, "desc": "Draws how far the selected warships can reach."},
	"far_icons": {"section": "Interface", "name": "Class markers on distant ships", "kind": "bool", "default": true, "desc": "Ships too far away to make out are drawn as a small marker for their class."},
	"minimap_rotate": {"section": "Interface", "name": "Minimap turns with the camera", "kind": "bool", "default": false, "desc": "Off: north is always up."},
	"key_hints": {"section": "Interface", "name": "Show keys on buttons", "kind": "bool", "default": true, "desc": ""},
	"tooltip_delay": {"section": "Interface", "name": "Tooltip delay", "kind": "slider", "default": 0.25, "min": 0.0, "max": 1.5, "step": 0.05, "unit": " s", "desc": "How long the mouse rests before a tooltip opens."},
	"alert_time": {"section": "Interface", "name": "Alerts stay for", "kind": "slider", "default": 8.0, "min": 3.0, "max": 20.0, "step": 1.0, "unit": " s", "desc": ""},
	"colorblind": {"section": "Interface", "name": "Colour vision", "kind": "choice", "default": "off", "options": [["off", "Standard"], ["deuter", "Red-green safe"], ["trit", "Blue-yellow safe"]], "desc": "Changes friend, foe and health colours to pairs that stay apart."},
	"reduce_motion": {"section": "Interface", "name": "Reduce motion", "kind": "bool", "default": false, "desc": "Fewer sliding and pulsing effects in the interface."},
	# Video
	"fullscreen": {"section": "Video", "name": "Full screen", "kind": "bool", "default": true, "desc": ""},
	"vsync": {"section": "Video", "name": "Vertical sync", "kind": "bool", "default": true, "desc": "Stops tearing; may add a little input delay."},
	"fps_cap": {"section": "Video", "name": "Frame rate limit", "kind": "choice", "default": 0, "options": [[0, "None"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [240, "240"]], "desc": ""},
	"quality": {"section": "Video", "name": "Graphics quality", "kind": "choice", "default": "high", "options": [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]], "desc": "Sets the options below as a group."},
	"render_scale": {"section": "Video", "name": "3D resolution", "kind": "slider", "default": 1.0, "min": 0.5, "max": 1.0, "step": 0.05, "unit": "x", "desc": "Draws the 3D scene smaller and scales it up. The interface stays sharp."},
	"antialias": {"section": "Video", "name": "Anti-aliasing", "kind": "choice", "default": "msaa4", "options": [["off", "Off"], ["fxaa", "FXAA"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x + FXAA"], ["taa", "TAA"]], "desc": "Smooths the stair-steps on hull edges."},
	"shadows": {"section": "Video", "name": "Shadows", "kind": "choice", "default": "high", "options": [["off", "Off"], ["low", "Low"], ["high", "High"]], "desc": ""},
	"bloom": {"section": "Video", "name": "Bloom", "kind": "bool", "default": true, "desc": "Glow round engines, beams and suns."},
	"effects": {"section": "Video", "name": "Effects detail", "kind": "choice", "default": "high", "options": [["low", "Low"], ["medium", "Medium"], ["high", "High"]], "desc": "Particles, debris and trails."},
	"show_fps": {"section": "Video", "name": "Show frame rate", "kind": "bool", "default": false, "desc": ""},
	# Audio
	"master_volume": {"section": "Audio", "name": "Master volume", "kind": "slider", "default": 0.9, "min": 0.0, "max": 1.0, "step": 0.05, "unit": "%", "desc": ""},
	"sfx_volume": {"section": "Audio", "name": "Effects", "kind": "slider", "default": 0.8, "min": 0.0, "max": 1.0, "step": 0.05, "unit": "%", "desc": ""},
	"voice_volume": {"section": "Audio", "name": "Voices", "kind": "slider", "default": 1.0, "min": 0.0, "max": 1.0, "step": 0.05, "unit": "%", "desc": ""},
	"music_volume": {"section": "Audio", "name": "Music", "kind": "slider", "default": 0.7, "min": 0.0, "max": 1.0, "step": 0.05, "unit": "%", "desc": ""},
	"ui_volume": {"section": "Audio", "name": "Interface sounds", "kind": "slider", "default": 0.7, "min": 0.0, "max": 1.0, "step": 0.05, "unit": "%", "desc": ""},
	"unit_chatter": {"section": "Audio", "name": "Ship chatter", "kind": "choice", "default": "normal", "options": [["off", "Off"], ["less", "Less"], ["normal", "Normal"]], "desc": "How often ships answer orders out loud."},
	"mute_unfocused": {"section": "Audio", "name": "Mute in the background", "kind": "bool", "default": true, "desc": ""},
}

const SECTIONS := ["Game", "Controls", "Interface", "Video", "Audio"]

## What the quality presets set.
const QUALITY := {
	"low": {"antialias": "off", "shadows": "off", "bloom": false, "effects": "low", "render_scale": 0.75},
	"medium": {"antialias": "fxaa", "shadows": "low", "bloom": true, "effects": "medium", "render_scale": 1.0},
	"high": {"antialias": "msaa4", "shadows": "high", "bloom": true, "effects": "high", "render_scale": 1.0},
	"ultra": {"antialias": "taa", "shadows": "high", "bloom": true, "effects": "high", "render_scale": 1.0},
}

static var values := {}
static var loaded := false
## Settings with nothing to drive in this build (SD2SettingsLive fills it);
## the Settings screen leaves them out.
static var hidden: Array[String] = []
## First-time hints the player has already been shown (id -> true).
static var seen := {}
static var _hub: Hub = null


## A tiny Object that carries the `changed(id)` signal, because a script
## with only static members cannot have signals of its own.
class Hub extends Object:
	signal changed(id: String)


static func hub() -> Hub:
	if _hub == null:
		_hub = Hub.new()
	return _hub


static func release() -> void:
	if _hub != null:
		_hub.free()
	_hub = null


static func ensure() -> void:
	if loaded:
		return
	loaded = true
	for id in OPTIONS:
		values[id] = OPTIONS[id]["default"]
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for id in OPTIONS:
		var v: Variant = cfg.get_value(OPTIONS[id]["section"], id, values[id])
		if typeof(v) == typeof(values[id]) or (v is float and values[id] is int) or (v is int and values[id] is float):
			values[id] = v
		# a choice that no longer exists falls back to the default
		if OPTIONS[id]["kind"] == "choice" and not OPTIONS[id]["options"].any(func(pair): return pair[0] == values[id]):
			values[id] = OPTIONS[id]["default"]
	if cfg.has_section("Seen"):
		for hid in cfg.get_section_keys("Seen"):
			seen[hid] = true


static func get_value(id: String) -> Variant:
	ensure()
	return values.get(id, OPTIONS.get(id, {}).get("default"))


static func set_value(id: String, v: Variant, write: bool = true) -> void:
	ensure()
	if not OPTIONS.has(id) or values.get(id) == v:
		return
	values[id] = v
	if id == "quality" and QUALITY.has(v):
		for k in QUALITY[v]:
			values[k] = QUALITY[v][k]
			hub().changed.emit(k)
	apply(id)
	hub().changed.emit(id)
	if write:
		save()


static func reset_section(section: String) -> void:
	ensure()
	for id in OPTIONS:
		if OPTIONS[id]["section"] == section:
			values[id] = OPTIONS[id]["default"]
			apply(id)
			hub().changed.emit(id)
	save()


static func save() -> void:
	if not SD2Keys.persist:
		return
	var cfg := ConfigFile.new()
	for id in OPTIONS:
		cfg.set_value(OPTIONS[id]["section"], id, values[id])
	for hid in seen:
		cfg.set_value("Seen", hid, true)
	cfg.save(PATH)


static func hint_seen(id: String) -> bool:
	ensure()
	return seen.has(id)


static func mark_hint(id: String) -> void:
	ensure()
	seen[id] = true
	save()


## Show every first-time hint again.
static func reset_hints() -> void:
	seen.clear()
	save()


static func in_section(section: String) -> Array:
	var out := []
	for id in OPTIONS:
		if OPTIONS[id]["section"] == section and not hidden.has(id):
			out.append(id)
	return out


## The words for a value, as the Settings screen shows them.
static func describe(id: String, v: Variant = null) -> String:
	var o: Dictionary = OPTIONS.get(id, {})
	if v == null:
		v = get_value(id)
	match o.get("kind", ""):
		"bool":
			return "On" if v else "Off"
		"choice":
			for pair in o["options"]:
				if pair[0] == v:
					return pair[1]
		"slider":
			if o.get("unit", "") == "%":
				return "%d%%" % int(round(float(v) * 100.0))
			if o.get("step", 1.0) >= 1.0:
				return "%d%s" % [int(v), o.get("unit", "")]
			return "%.2f%s" % [float(v), o.get("unit", "")]
	return str(v)


## Carry out the settings that need only the window and the sound buses.
## SD2SettingsLive does the rest (camera, overlay, lights, effects).
static func apply(id: String = "") -> void:
	ensure()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	if id.is_empty() or id == "fullscreen":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and not OS.has_feature("editor"):
			DisplayServer.window_set_mode(want)
	if id.is_empty() or id == "vsync":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
	if id.is_empty() or id == "fps_cap":
		Engine.max_fps = int(values["fps_cap"])
	if id.is_empty() or id.ends_with("_volume"):
		_bus("Master", float(values["master_volume"]))
		_bus("SFX", float(values["sfx_volume"]))
		_bus("Voice", float(values["voice_volume"]))
		_bus("Music", float(values["music_volume"]))
		_bus("UI", float(values["ui_volume"]))


static func _bus(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, linear <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.001)))


## Friend / foe / health colours for the chosen colour-vision mode.
static func relation_color(rel: String) -> Color:
	match get_value("colorblind"):
		"deuter":
			match rel:
				"own": return Color(0.35, 0.7, 1.0)
				"ally": return Color(0.95, 0.9, 0.4)
				"enemy": return Color(1.0, 0.55, 0.1)
		"trit":
			match rel:
				"own": return Color(0.3, 0.9, 0.9)
				"ally": return Color(0.9, 0.9, 0.9)
				"enemy": return Color(1.0, 0.3, 0.5)
	return SD2UI.relation_color(rel)


static func health_color(frac: float) -> Color:
	if get_value("colorblind") == "deuter":
		if frac < 0.3:
			return Color(1.0, 0.55, 0.1)
		if frac < 0.6:
			return Color(0.95, 0.9, 0.4)
		return Color(0.35, 0.7, 1.0)
	return SD2UI.health_color(frac)
