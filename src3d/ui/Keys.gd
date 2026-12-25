## SD2Keys -- Sovereign Drift II's controls: every action the commander
## can rebind, its default keys, and the player's own choices.
##
## Each action has two keyboard-or-mouse slots and one gamepad slot.  The
## actions are added to the InputMap when the game starts (SD2Keys.setup()),
## so nothing here needs project.godot.  Only what the player changed is
## saved, to user://sd2_keybinds.cfg.
##
## Game code reads the actions the usual way: Input.is_action_pressed("sd2_cam_left").
class_name SD2Keys
extends RefCounted

const PATH := "user://sd2_keybinds.cfg"
const KB_SLOTS := 2
const SHIFT := 1
const CTRL := 2
const ALT := 4

## [action, label, section, kb0, kb1, pad].  A key is a keycode, or
## [keycode, mods]; a mouse button is "m<index>"; a pad control is
## "b<button>" or "a<axis><+|->".
const ACTIONS := [
	["sd2_cam_forward", "Pan forward", "Camera", KEY_UP, null, "a1-"],
	["sd2_cam_back", "Pan back", "Camera", KEY_DOWN, null, "a1+"],
	["sd2_cam_left", "Pan left", "Camera", KEY_LEFT, null, "a0-"],
	["sd2_cam_right", "Pan right", "Camera", KEY_RIGHT, null, "a0+"],
	["sd2_cam_rotate_left", "Rotate left", "Camera", KEY_Q, null, "a2-"],
	["sd2_cam_rotate_right", "Rotate right", "Camera", KEY_E, null, "a2+"],
	["sd2_cam_zoom_in", "Zoom in", "Camera", KEY_PAGEUP, null, "a3-"],
	["sd2_cam_zoom_out", "Zoom out", "Camera", KEY_PAGEDOWN, null, "a3+"],
	["sd2_cam_focus", "Focus on selection", "Camera", KEY_F, null, "b9"],
	["sd2_cam_home", "Jump to the Mothership", "Camera", KEY_HOME, null, "b8"],

	["sd2_select_army", "Select all warships", "Selection", [KEY_A, CTRL], null, "b10"],
	["sd2_pad_select", "Select at the reticle (gamepad)", "Selection", null, null, "b0"],
	["sd2_pad_order", "Order at the reticle (gamepad)", "Selection", null, null, "b2"],
	["sd2_select_idle", "Next idle support ship", "Selection", KEY_PERIOD, null, "b7"],

	["sd2_order_move", "Move (movement disc)", "Orders", KEY_M, null, null],
	["sd2_order_attack", "Attack / attack-move", "Orders", KEY_A, null, null],
	["sd2_order_guard", "Guard", "Orders", KEY_G, null, null],
	["sd2_order_stop", "Stop", "Orders", KEY_S, null, null],
	["sd2_order_harvest", "Harvest", "Orders", KEY_H, null, null],
	["sd2_order_dock", "Dock", "Orders", KEY_D, null, null],
	["sd2_order_repair", "Repair", "Orders", KEY_Y, null, null],
	["sd2_order_patrol", "Patrol", "Orders", KEY_T, null, null],
	["sd2_order_hyperspace", "Hyperspace jump", "Orders", KEY_J, null, null],
	["sd2_order_special", "Special ability", "Orders", KEY_Z, null, null],
	["sd2_order_scuttle", "Scuttle (press twice)", "Orders", KEY_DELETE, null, null],
	["sd2_stance_passive", "Tactics: passive", "Orders", KEY_F2, null, null],
	["sd2_stance_neutral", "Tactics: neutral", "Orders", KEY_F3, null, null],
	["sd2_stance_aggressive", "Tactics: aggressive", "Orders", KEY_F4, null, null],
	["sd2_formation", "Next formation", "Orders", KEY_TAB, null, null],
	["sd2_command_wheel", "Step into the command bar", "Orders", KEY_QUOTELEFT, null, "b3"],

	["sd2_build", "Build manager", "Screens", KEY_B, null, "b11"],
	["sd2_research", "Research", "Screens", KEY_R, null, "b14"],
	["sd2_fleet", "Fleet manager", "Screens", KEY_L, null, "b13"],
	["sd2_sensors", "Sensors manager", "Screens", KEY_SPACE, null, "b12"],
	["sd2_objectives", "Objectives", "Screens", KEY_O, null, "b4"],
	["sd2_help", "Help and controls", "Screens", KEY_F1, null, null],
	["sd2_menu", "Menu / back", "Screens", KEY_ESCAPE, KEY_F10, "b6"],

	["sd2_pause", "Pause the game", "Game", KEY_P, KEY_PAUSE, null],
	["sd2_speed_up", "Game speed up", "Game", KEY_EQUAL, KEY_KP_ADD, null],
	["sd2_speed_down", "Game speed down", "Game", KEY_MINUS, KEY_KP_SUBTRACT, null],
	["sd2_quick_save", "Quick save", "Game", KEY_F5, null, null],
	["sd2_quick_load", "Quick load", "Game", KEY_F9, null, null],
	["sd2_last_alert", "Jump to the last alert", "Game", KEY_BACKSPACE, KEY_END, null],
	["sd2_hide_hud", "Hide the interface", "Game", [KEY_H, CTRL], null, null],
	["sd2_show_bars", "Hold: health bars on every ship", "Game", KEY_ALT, null, null],
	["sd2_fullscreen", "Full screen", "Game", [KEY_ENTER, ALT], KEY_F11, null],
]

## Control groups use the number row: 1-0 selects, Ctrl sets, Shift adds.
## They are fixed, and listed on the Controls page for reference.
const FIXED := [
	["Left click / drag", "Select a ship / drag a box"],
	["Shift + click", "Add to or remove from the selection"],
	["Double-click", "Select all of that type on screen"],
	["Right click", "Smart order: attack, guard, harvest, move"],
	["Shift + right click", "Queue the order after the current one"],
	["Right drag", "Orbit the camera"],
	["Middle drag", "Pan the camera (Shift: raise and lower)"],
	["Mouse wheel", "Zoom"],
	["1 - 0", "Select control group (twice: jump to it)"],
	["Ctrl + 1 - 0", "Set control group"],
	["Shift + 1 - 0", "Add the group to the selection"],
	["Shift (movement disc)", "Set the height of the destination"],
]

## Actions that may share a control: they are never live at the same time
## or are meant to be the same key.
const SHARED := []

const MOD_KEYS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]
const PAD_BUTTONS := {
	0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start",
	7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "D-pad Up", 12: "D-pad Down", 13: "D-pad Left", 14: "D-pad Right", 15: "Share",
}
const PAD_AXES := {
	0: ["LS Left", "LS Right"], 1: ["LS Up", "LS Down"],
	2: ["RS Left", "RS Right"], 3: ["RS Up", "RS Down"],
	4: ["LT", "LT"], 5: ["RT", "RT"],
}
const MOUSE_BUTTONS := {
	1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel Up", 5: "Wheel Down",
	6: "Wheel Left", 7: "Wheel Right", 8: "Mouse 4", 9: "Mouse 5",
}
const KEY_NAMES := {
	KEY_QUOTELEFT: "`", KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/",
	KEY_BACKSLASH: "\\", KEY_SEMICOLON: ";", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]",
	KEY_EQUAL: "=", KEY_MINUS: "-", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_ESCAPE: "Esc",
	KEY_DELETE: "Del", KEY_BACKSPACE: "Bksp", KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -",
	KEY_CTRL: "Ctrl", KEY_SHIFT: "Shift", KEY_ALT: "Alt", KEY_SPACE: "Space", KEY_ENTER: "Enter",
	KEY_UP: "Up", KEY_DOWN: "Down", KEY_LEFT: "Left", KEY_RIGHT: "Right",
}

static var defaults := {}     # action -> {"kb": [d|null, d|null], "pad": d|null}
static var custom := {}       # only what the player changed
static var ready := false
static var persist := true    # tests turn this off so they never touch the player's file
static var revision := 0      # goes up with every change, so key hints know to redraw


## Add every action to the InputMap with the player's bindings.  Safe to
## call more than once.
static func setup() -> void:
	if ready:
		return
	ready = true
	for row in ACTIONS:
		defaults[row[0]] = {"kb": [_default(row[3]), _default(row[4])], "pad": _default(row[5])}
	_menu_pad_defaults()
	load_binds()
	apply_all()


## The engine's own menu actions get the usual pad buttons, so every
## screen can be worked from a gamepad.
static func _menu_pad_defaults() -> void:
	var pad := {"ui_accept": 0, "ui_cancel": 1, "ui_up": 11, "ui_down": 12, "ui_left": 13, "ui_right": 14}
	for a in pad:
		if not InputMap.has_action(a):
			continue
		var found := false
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton and ev.button_index == pad[a]:
				found = true
		if not found:
			var b := InputEventJoypadButton.new()
			b.button_index = pad[a]
			InputMap.action_add_event(a, b)


static func _default(v: Variant) -> Variant:
	if v == null:
		return null
	if v is int:
		return {"t": "key", "code": v, "mods": 0}
	if v is Array:
		return {"t": "key", "code": v[0], "mods": v[1]}
	var s: String = v
	if s.begins_with("m"):
		return {"t": "mouse", "button": int(s.substr(1)), "mods": 0}
	if s.begins_with("b"):
		return {"t": "pad", "button": int(s.substr(1))}
	return {"t": "axis", "axis": int(s.substr(1, 1)), "dir": 1 if s.ends_with("+") else -1}


static func _to_dict(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		var mods := 0
		if not code in MOD_KEYS:
			mods = (SHIFT if ev.shift_pressed else 0) | (CTRL if ev.ctrl_pressed else 0) | (ALT if ev.alt_pressed else 0)
		return {"t": "key", "code": code, "mods": mods}
	if ev is InputEventMouseButton:
		return {"t": "mouse", "button": ev.button_index, "mods": (SHIFT if ev.shift_pressed else 0) | (CTRL if ev.ctrl_pressed else 0) | (ALT if ev.alt_pressed else 0)}
	if ev is InputEventJoypadButton:
		return {"t": "pad", "button": ev.button_index}
	if ev is InputEventJoypadMotion:
		return {"t": "axis", "axis": ev.axis, "dir": 1 if ev.axis_value > 0.0 else -1}
	return {}


static func _to_event(d: Variant) -> InputEvent:
	if d == null or not d is Dictionary or d.is_empty():
		return null
	var mods := int(d.get("mods", 0))
	match d.get("t", ""):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.get("code", 0)) as Key
			k.shift_pressed = mods & SHIFT != 0
			k.ctrl_pressed = mods & CTRL != 0
			k.alt_pressed = mods & ALT != 0
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.get("button", 1)) as MouseButton
			m.shift_pressed = mods & SHIFT != 0
			m.ctrl_pressed = mods & CTRL != 0
			m.alt_pressed = mods & ALT != 0
			return m
		"pad":
			var b := InputEventJoypadButton.new()
			b.button_index = int(d.get("button", 0)) as JoyButton
			return b
		"axis":
			var a := InputEventJoypadMotion.new()
			a.axis = int(d.get("axis", 0)) as JoyAxis
			a.axis_value = float(d.get("dir", 1))
			return a
	return null


static func binds(action: String) -> Dictionary:
	if custom.has(action):
		return custom[action]
	return defaults.get(action, {"kb": [null, null], "pad": null})


static func apply_all() -> void:
	for row in ACTIONS:
		_apply(row[0])
	revision += 1


static func _apply(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.35)
	InputMap.action_erase_events(action)
	var b := binds(action)
	for d in b["kb"]:
		var ev := _to_event(d)
		if ev != null:
			InputMap.action_add_event(action, ev)
	var pad := _to_event(b["pad"])
	if pad != null:
		InputMap.action_add_event(action, pad)


static func _same(a: Variant, b: Variant) -> bool:
	if a == null or b == null:
		return false
	if a.get("t") != b.get("t"):
		return false
	match a.get("t"):
		"key": return a.get("code") == b.get("code") and int(a.get("mods", 0)) == int(b.get("mods", 0))
		"mouse": return a.get("button") == b.get("button") and int(a.get("mods", 0)) == int(b.get("mods", 0))
		"pad": return a.get("button") == b.get("button")
		"axis": return a.get("axis") == b.get("axis") and a.get("dir") == b.get("dir")
	return false


static func _may_share(a: String, b: String) -> bool:
	for pair in SHARED:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


## Put `ev` in an action's slot ("kb0", "kb1" or "pad").  Any other action
## that used the same control loses it; returns that action's label, or "".
static func assign(action: String, slot: String, ev: InputEvent) -> String:
	var d := _to_dict(ev)
	if d.is_empty():
		return ""
	var taken := ""
	for row in ACTIONS:
		var other: String = row[0]
		if other == action or _may_share(action, other):
			continue
		var ob: Dictionary = binds(other).duplicate(true)
		var hit := false
		for i in KB_SLOTS:
			if _same(ob["kb"][i], d):
				ob["kb"][i] = null
				hit = true
		if _same(ob["pad"], d):
			ob["pad"] = null
			hit = true
		if hit:
			custom[other] = ob
			_apply(other)
			taken = row[1]
	var b: Dictionary = binds(action).duplicate(true)
	if slot == "pad":
		b["pad"] = d
	else:
		var i := 1 if slot == "kb1" else 0
		if _same(b["kb"][1 - i], d):
			b["kb"][1 - i] = null
		b["kb"][i] = d
	custom[action] = b
	_apply(action)
	revision += 1
	save_binds()
	return taken


static func clear(action: String, slot: String) -> void:
	var b: Dictionary = binds(action).duplicate(true)
	if slot == "pad":
		b["pad"] = null
	else:
		b["kb"][1 if slot == "kb1" else 0] = null
	custom[action] = b
	_apply(action)
	revision += 1
	save_binds()


static func reset_all() -> void:
	custom.clear()
	apply_all()
	save_binds()


static func reset(action: String) -> void:
	custom.erase(action)
	_apply(action)
	revision += 1
	save_binds()


static func is_custom(action: String) -> bool:
	return custom.has(action)


static func load_binds() -> void:
	custom.clear()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for action in cfg.get_sections():
		if not defaults.has(action):
			continue
		var kb: Array = cfg.get_value(action, "kb", [null, null])
		while kb.size() < KB_SLOTS:
			kb.append(null)
		custom[action] = {"kb": kb, "pad": cfg.get_value(action, "pad", null)}


static func save_binds() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	for action in custom:
		cfg.set_value(action, "kb", custom[action]["kb"])
		cfg.set_value(action, "pad", custom[action]["pad"])
	cfg.save(PATH)


static func describe(d: Variant) -> String:
	if d == null or not d is Dictionary or d.is_empty():
		return ""
	var prefix := ""
	var mods := int(d.get("mods", 0))
	if mods & CTRL:
		prefix += "Ctrl+"
	if mods & ALT:
		prefix += "Alt+"
	if mods & SHIFT:
		prefix += "Shift+"
	match d.get("t", ""):
		"key":
			var code := int(d.get("code", 0))
			return prefix + str(KEY_NAMES.get(code, OS.get_keycode_string(code as Key)))
		"mouse":
			return prefix + str(MOUSE_BUTTONS.get(int(d.get("button", 0)), "Mouse %d" % int(d.get("button", 0))))
		"pad":
			return str(PAD_BUTTONS.get(int(d.get("button", 0)), "Button %d" % int(d.get("button", 0))))
		"axis":
			var names: Array = PAD_AXES.get(int(d.get("axis", 0)), ["Axis -", "Axis +"])
			return names[1] if int(d.get("dir", 1)) > 0 else names[0]
	return ""


static func slot_text(action: String, slot: String) -> String:
	var b := binds(action)
	if slot == "pad":
		return describe(b["pad"])
	return describe(b["kb"][1 if slot == "kb1" else 0])


## The short name of the control to show beside a button: the gamepad's
## when the player is on a pad, else the first keyboard or mouse slot.
static func hint(action: String, pad: bool = false) -> String:
	if action.is_empty():
		return ""
	if not ready:
		setup()
	var b := binds(action)
	if pad:
		var p := describe(b["pad"])
		if not p.is_empty():
			return p
	for d in b["kb"]:
		var s := describe(d)
		if not s.is_empty():
			return s
	return describe(b["pad"])


static func label(action: String) -> String:
	for row in ACTIONS:
		if row[0] == action:
			return row[1]
	return action


static func sections() -> Array:
	var out := []
	for row in ACTIONS:
		if not out.has(row[2]):
			out.append(row[2])
	return out


static func in_section(section: String) -> Array:
	return ACTIONS.filter(func(row): return row[2] == section)


## Does this event press `action`, exactly (modifiers included)?
static func pressed(ev: InputEvent, action: String) -> bool:
	return InputMap.has_action(action) and ev.is_action_pressed(action, false, true)
