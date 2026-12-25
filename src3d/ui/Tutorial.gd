## SD2Tutorial -- an interactive lesson over the HUD.  A card at the top
## says what to do, a bracket marks the control it is talking about, and
## each step finishes by itself the moment the player does the thing.
## Nothing is blocked: the player can do anything else and come back.
##
## A step is a Dictionary:
##   id      for voice clips and tests
##   title   a few words
##   text    what to do; {action_name} becomes the key bound to that action
##   short   one line, shown while a screen covers the card (optional)
##   target  a find_target id (see SD2GameUI.find_target), or a Dictionary
##           screen id -> target id, with "hud" for when no screen is open
##   wait    "next" (a button) | "event:<bridge event id>" | "check:<name>"
##           checks: cam_pan, cam_orbit, cam_zoom, warships_selected, raiders_dead,
##           or any Callable given as step["check"]
##   enter   optional Callable run when the step begins
##
## The built-in lesson is STEPS; the spoken lines are LINES (id -> text),
## played from res://assets/sd2/voice/tutorial/<id>.ogg when the file exists.
class_name SD2Tutorial
extends Control

signal step_changed(index: int, id: String)
signal finished(completed: bool)

const AVAILABLE := true
const VOICE_DIR := "res://assets/sd2/voice/tutorial/"
const SPEAKER := "Fleet Command"

const STEPS := [
	{"id": "welcome", "title": "First flight", "wait": "next",
		"text": "Welcome aboard, Commander. That is the Mothership: she builds your ships, runs your research and takes in everything your collectors mine. Lose her and it is over."},
	{"id": "cam_pan", "title": "Move the view", "wait": "check:cam_pan",
		"text": "Pan with the arrow keys, or hold the middle mouse button and drag. Pushing the pointer against the edge of the screen works too."},
	{"id": "cam_orbit", "title": "Look around", "wait": "check:cam_orbit",
		"text": "Hold the right mouse button and drag to orbit. Space is three-dimensional here: look at the fleet from above and below."},
	{"id": "cam_zoom", "title": "Zoom", "wait": "check:cam_zoom",
		"text": "Roll the mouse wheel to zoom in and out. {sd2_cam_home} always brings you back to the Mothership."},
	{"id": "select", "title": "Select your warships", "wait": "check:warships_selected", "target": "selection",
		"text": "Drag a box around your strike craft with the left mouse button, or press {sd2_select_army} to take every warship at once."},
	{"id": "move", "title": "Give a move order", "wait": "event:order:move", "target": "cmd:move",
		"text": "Right click open space to send them there. To change height, press {sd2_order_move}: move the pointer for distance, hold Shift for height, then click."},
	{"id": "group", "title": "Make a control group", "wait": "event:group", "target": "groups",
		"text": "Press Ctrl+1 to make the selection control group 1. From then on 1 selects it, and 1 twice jumps the view to it."},
	{"id": "harvest", "title": "Put the collectors to work", "wait": "event:order:harvest", "target": "res:ru",
		"text": "Select a collector ({sd2_select_idle} finds an idle one) and right click an asteroid, or press {sd2_order_harvest}. They mine, haul the ore home and go again. RU pays for everything."},
	{"id": "build", "title": "Build a ship", "wait": "event:build", "target": {"hud": "build", "build": "type:collector"},
		"short": "Click a ship's tile to lay it down. A third collector is a good start.",
		"text": "Open the build manager with {sd2_build} and click a tile to lay a ship down. A third Resource Collector pays for itself quickly."},
	{"id": "research", "title": "Start research", "wait": "event:research", "target": {"hud": "research", "research": "action"},
		"short": "Choose a project on the tree, then press Research.",
		"text": "Open research with {sd2_research}. Choose a project on the tree and press Research. New hulls and weapons all come from here; deeper tiers need more labs."},
	{"id": "sensors", "title": "The sensors view", "wait": "event:sensors", "target": "sensors",
		"text": "Press {sd2_sensors} to pull back to the sensors view: the whole battlefield at once. You can select and give orders from there. Press it again to come back."},
	{"id": "tactics", "title": "Formations and tactics", "wait": "check:tactics", "target": "commands",
		"text": "Select your warships again. {sd2_formation} steps through formations, and {sd2_stance_passive}, {sd2_stance_neutral}, {sd2_stance_aggressive} set how eagerly they fight. Try one."},
	{"id": "fight", "title": "Raiders!", "wait": "check:raiders_dead", "target": "minimap",
		"text": "A raider wing is coming for the Mothership. Select your warships ({sd2_select_army}) and right click an enemy, or press {sd2_order_attack} and click near them to attack on the move."},
	{"id": "done", "title": "Well flown", "wait": "next",
		"text": "That is everything you need. Mine, research, build a fleet worth the name, and find their Mothership before they find yours. {sd2_help} lists every control."},
]

## What Fleet Command says at each step (for the voice pipeline).
const LINES := {
	"welcome": "Welcome aboard, Commander. The Mothership is yours.",
	"cam_pan": "Start by moving the view.",
	"cam_orbit": "Now look around her. Up and down as well.",
	"cam_zoom": "Good. Zoom in close, then pull back.",
	"select": "Take command of your warships.",
	"move": "Send them out.",
	"group": "Put them in a control group. You will want them in a hurry.",
	"harvest": "The collectors are idle. Put them to work.",
	"build": "We could use another collector. Open the build manager.",
	"research": "The labs are waiting for a project.",
	"sensors": "Pull back to the sensors view.",
	"tactics": "Set a formation and tactics for the warships.",
	"fight": "Contacts! Raiders, closing on the Mothership. All ships, weapons free.",
	"done": "Well flown, Commander. The fleet is ready.",
}

var ui: SD2GameUI
var steps: Array = []
var index := -1
var _done_t := -1.0
var _t := 0.0
var _cam0 := {}
var _moved := 0.0
var _card: PanelContainer
var _count: Label
var _title: Label
var _body: Label
var _next: Button
var _bar: SD2Bar
var _buttons: HBoxContainer
var _target: Control = null
var _compact := false
var _tactics_seen := false
var done_delay := 0.9        # the pause on "Done." before the next step


func _init(game_ui: SD2GameUI = null, custom_steps: Array = []) -> void:
	ui = game_ui
	steps = custom_steps if not custom_steps.is_empty() else STEPS
	name = "SD2Tutorial"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = SD2UI.panel()
	_card.add_theme_stylebox_override("panel", SD2UI.glass(true, 10, 14.0))
	_card.custom_minimum_size = Vector2(660, 0)
	add_child(_card)
	var col := SD2UI.vbox(6)
	_card.add_child(col)
	var head := SD2UI.hbox(10)
	col.add_child(head)
	head.add_child(SD2IconRect.new("objective", 22, SD2UI.AMBER))
	_title = SD2UI.heading("", SD2UI.SIZE_LABEL + 1, SD2UI.INK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_count = SD2UI.number("", SD2UI.SIZE_SMALL, SD2UI.MUTE)
	head.add_child(_count)
	_bar = SD2Bar.new(3.0)
	_bar.color = SD2UI.AMBER
	col.add_child(_bar)
	_body = SD2UI.para("", SD2UI.SIZE_BODY, SD2UI.INK)
	col.add_child(_body)
	_buttons = SD2UI.hbox(8)
	col.add_child(_buttons)
	_next = SD2UI.button("Continue", next_step)
	_next.custom_minimum_size.x = 150
	_buttons.add_child(_next)
	_buttons.add_child(SD2UI.spacer())
	var skip := SD2UI.button("Skip this step", next_step, "FlatButton")
	skip.focus_mode = Control.FOCUS_NONE
	_buttons.add_child(skip)
	var end := SD2UI.button("End tutorial", stop, "FlatButton")
	end.focus_mode = Control.FOCUS_NONE
	_buttons.add_child(end)
	_next.focus_mode = Control.FOCUS_NONE
	if ui != null and ui.bridge != null:
		ui.bridge.event.connect(_on_event)
	go_to(0)


func current() -> Dictionary:
	return steps[index] if index >= 0 and index < steps.size() else {}


func go_to(i: int) -> void:
	if i >= steps.size():
		_finish(true)
		return
	index = i
	_done_t = -1.0
	_moved = 0.0
	_tactics_seen = false
	_remember_camera()
	var s := current()
	if s.has("enter") and s["enter"] is Callable:
		(s["enter"] as Callable).call()
	elif str(s.get("id", "")) == "fight":
		_spawn_raiders()
	_show()
	var id := str(s.get("id", ""))
	var clip := VOICE_DIR + id + ".ogg"
	if LINES.has(id) and ResourceLoader.exists(clip):
		Bus.speech.emit(SPEAKER, LINES[id], clip)
	step_changed.emit(index, id)
	if ui != null and ui.bridge != null:
		ui.bridge.emit_event("tutorial:" + id, {"index": index})


func next_step() -> void:
	SD2UI.sound("ui_click", 0.6)
	go_to(index + 1)


## Leave the lesson; the match goes on.
func stop() -> void:
	_finish(false)


func _finish(completed: bool) -> void:
	finished.emit(completed)
	if ui != null and is_instance_valid(ui):
		if ui.tutorial == self:
			ui.tutorial = null
		if ui.bridge != null:
			ui.bridge.emit_event("tutorial_done", {"completed": completed})
	if completed and not Game.test_mode and Game.world != null and Game.world.scenario is SD2TutorialScenario:
		Game.set_record("tutorial_done", true)
		Game.end_match(Game.player_team_id, "Tutorial complete")
	queue_free()


## Where the lesson card sits for a card `tall` pixels high.
func card_y(tall: float) -> float:
	if ui != null and ui.is_modal():
		return size.y - tall - 4.0
	return 58.0


const SPOKEN_KEYS := {".": "the period key", ",": "the comma key", "`": "the backtick key", "'": "the apostrophe key",
	";": "the semicolon key", "/": "the slash key", "\\": "the backslash key", "-": "the minus key", "=": "the equals key",
	"[": "the [ key", "]": "the ] key", "Bksp": "Backspace", "Del": "Delete", "Ins": "Insert", "PgUp": "Page Up", "PgDn": "Page Down"}


static func fill_keys(text: String) -> String:
	var out := text
	var from := out.find("{")
	while from >= 0:
		var to := out.find("}", from)
		if to < 0:
			break
		var action := out.substr(from + 1, to - from - 1)
		var key := SD2Keys.hint(action, SD2KeyCap.pad_mode)
		if key.is_empty():
			key = SD2Keys.hint(action, false)
		# a bare mark reads as punctuation in a sentence, so name it
		if SPOKEN_KEYS.has(key):
			key = str(SPOKEN_KEYS[key])
			if from == 0 or out.substr(maxi(from - 2, 0), 2) in [". ", "? ", "! "] or out.substr(from - 1, 1) == "\n":
				key = key.substr(0, 1).to_upper() + key.substr(1)
		out = out.substr(0, from) + (key if not key.is_empty() else "(unbound)") + out.substr(to + 1)
		from = out.find("{", from + 1)
	return out


func _show() -> void:
	var s := current()
	_title.text = str(s.get("title", "")).to_upper()
	_count.text = "%d / %d" % [index + 1, steps.size()]
	_bar.value = float(index) / maxf(steps.size() - 1, 1.0)
	_refresh_text()
	_next.visible = str(s.get("wait", "next")) == "next"
	_next.text = "Finish" if index == steps.size() - 1 else "Continue"


func _refresh_text() -> void:
	var s := current()
	var modal := ui != null and ui.is_modal()
	_compact = modal
	var text := str(s.get("short", s.get("text", ""))) if modal else str(s.get("text", ""))
	if _done_t >= 0.0:
		text = "Done."
	_body.text = fill_keys(text)
	_body.add_theme_color_override("font_color", SD2UI.GREEN if _done_t >= 0.0 else SD2UI.INK)
	_buttons.visible = not modal
	_card.size = Vector2(_card.custom_minimum_size.x, 0)


func _complete() -> void:
	if _done_t >= 0.0:
		return
	_done_t = done_delay
	SD2UI.sound("ui_good", 0.7)
	_refresh_text()


func _on_event(id: String, data: Dictionary) -> void:
	if index < 0 or _done_t >= 0.0:
		return
	var s := current()
	if id == "cmd:formation" or id == "cmd:stance":
		_tactics_seen = true
	var wait := str(s.get("wait", "next"))
	if not wait.begins_with("event:"):
		return
	var want := wait.trim_prefix("event:")
	if id != want:
		return
	if want == "sensors" and not bool(data.get("on", true)):
		return
	_complete()


func _remember_camera() -> void:
	var cam: SD2Camera = Game.camera
	if cam != null and is_instance_valid(cam):
		_cam0 = {"focus": cam.focus, "yaw": cam.yaw, "pitch": cam.pitch, "dist": cam.dist}
	else:
		_cam0 = {}


func _check(what: String) -> bool:
	var cam: SD2Camera = Game.camera
	var have_cam := cam != null and is_instance_valid(cam) and not _cam0.is_empty()
	match what:
		"cam_pan":
			return have_cam and (cam.focus - (_cam0["focus"] as Vector3)).length() > 140.0 and cam.follow.is_empty()
		"cam_orbit":
			return have_cam and (absf(angle_difference(cam.yaw, float(_cam0["yaw"]))) > 0.5 or absf(cam.pitch - float(_cam0["pitch"])) > 0.3)
		"cam_zoom":
			return have_cam and absf(cam.dist / maxf(float(_cam0["dist"]), 1.0) - 1.0) > 0.3
		"warships_selected":
			if Game.input == null:
				return false
			var n := 0
			for u in Game.input.selection:
				if SD2Unit.ok(u) and not u.weapons.is_empty() and u.klass != "mothership":
					n += 1
			return n >= 2
		"tactics":
			return _tactics_seen
		"raiders_dead":
			var w := Game.world
			if w == null or not (w.scenario is SD2TutorialScenario):
				return true
			return (w.scenario as SD2TutorialScenario).raiders_left() == 0
	return false


func _spawn_raiders() -> void:
	var w := Game.world
	if w != null and w.scenario is SD2TutorialScenario:
		(w.scenario as SD2TutorialScenario).spawn_raiders()


func _process(delta: float) -> void:
	_t += delta
	if index < 0 or ui == null or not is_instance_valid(ui):
		return
	var s := current()
	if _done_t >= 0.0:
		_done_t -= delta
		if _done_t < 0.0:
			go_to(index + 1)
			return
	else:
		var wait := str(s.get("wait", "next"))
		if s.has("check") and s["check"] is Callable:
			if bool((s["check"] as Callable).call()):
				_complete()
		elif wait.begins_with("check:") and _check(wait.trim_prefix("check:")):
			_complete()
	if ui.is_modal() != _compact:
		_refresh_text()
	# the card sits under the top bar, in the middle, no taller than its text;
	# while a screen is open it drops under the window, clear of its title
	if _card.size.y > _card.get_combined_minimum_size().y + 1.0:
		_card.size = Vector2(_card.custom_minimum_size.x, 0)
	_card.position = Vector2((size.x - _card.size.x) * 0.5, card_y(_card.size.y))
	_target = _find_target(s)
	queue_redraw()


func _find_target(s: Dictionary) -> Control:
	var t: Variant = s.get("target")
	if t == null or _done_t >= 0.0:
		return null
	var id := ""
	if t is Dictionary:
		var where := ui.screen_id if ui.is_modal() else "hud"
		id = str(t.get(where, ""))
	else:
		id = str(t)
		if ui.is_modal():
			return null
	if id.is_empty():
		return null
	var c := ui.find_target(id)
	return c if c != null and is_instance_valid(c) and c.is_visible_in_tree() else null


func _draw() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var inv := get_global_transform().affine_inverse()
	var gr := _target.get_global_rect()
	var r := Rect2(inv * gr.position, gr.size * inv.get_scale()).grow(6.0 + 3.0 * sin(_t * 5.0))
	var col := SD2UI.AMBER
	draw_rect(r, Color(col, 0.08))
	var k := minf(18.0, minf(r.size.x, r.size.y) * 0.35)
	for corner: Array in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		draw_line(p, p + Vector2(d.x * k, 0), col, 3.0)
		draw_line(p, p + Vector2(0, d.y * k), col, 3.0)
	# a pointer that bobs on the side nearer the middle of the screen
	var c := r.get_center()
	var below := c.y < size.y * 0.5
	var tip := Vector2(c.x, r.end.y + 10.0) if below else Vector2(c.x, r.position.y - 10.0)
	var bob := (6.0 + 5.0 * sin(_t * 6.0)) * (1.0 if below else -1.0)
	tip.y += bob
	var up := -1.0 if below else 1.0
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, -18 * up), tip + Vector2(11, -18 * up)]), col)


func _unhandled_input(ev: InputEvent) -> void:
	if index < 0 or ui == null or ui.is_modal():
		return
	if str(current().get("wait", "next")) == "next" and ev.is_action_pressed("ui_accept"):
		next_step()
		get_viewport().set_input_as_handled()
