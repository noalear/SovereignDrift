## SD2StoryHud -- what only a story mission puts on the screen: the
## letterbox bars of a scripted moment, the mission's title card, its
## countdown clocks and the card for a choice.  The interface module draws
## everything else (subtitles, objectives, the fleet); when it is not
## there, this draws plain subtitles and objectives itself.
##
## It listens to the director (SD2Story) and never changes the game except
## to answer a choice.
class_name SD2StoryHud
extends CanvasLayer

const BAR := 0.105               # letterbox bar height, as a share of the screen
const TITLE_HOLD := 5.0

var story: SD2Story = null
var cinematic := false
var choice_id := ""
var timers := {}                 # id -> {panel, label, name}

var _root: Control
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _bars := 0.0
var _title: Control
var _title_t := -1.0
var _timer_row: HBoxContainer
var _choice: Control = null
var _choice_buttons: Array = []
var _choice_options: Array = []
var _sub: Control = null
var _sub_t := 0.0
var _obj: VBoxContainer = null
var _own_text := false           # draw subtitles and objectives ourselves
var _blocked := false
var _skip_hint: Label = null


func _init() -> void:
	layer = 14                     # above the HUD (10), below menus and screens
	name = "StoryHud"


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = SD2UI.theme()
	add_child(_root)
	_bar_top = _bar()
	_bar_bottom = _bar()
	_timer_row = SD2UI.hbox(10)
	_timer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_timer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_timer_row)
	_skip_hint = SD2UI.caption("SPACE  skip", SD2UI.MUTE, 15)
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint.visible = false
	_root.add_child(_skip_hint)
	_own_text = not Game.modules.has("ui")
	if _own_text:
		_make_own_text()
	_layout()
	get_viewport().size_changed.connect(_layout)


func _bar() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	return r


## Follow a director.  Safe to call again after a load.
func bind(s: SD2Story) -> void:
	story = s
	s.mission_started.connect(_on_mission_started)
	s.timer_changed.connect(_on_timer)
	s.choice_offered.connect(_on_choice_offered)
	s.choice_made.connect(_on_choice_made)
	s.cinematic_changed.connect(set_cinematic)
	s.mission_ended.connect(_on_mission_ended)
	if s.comms != null and _own_text and s.comms.has_signal("line_started"):
		s.comms.line_started.connect(_on_line)
	if _own_text:
		Bus.objectives_changed.connect(_on_objectives)


## Catch up with a director that is already running (a loaded game).
func sync() -> void:
	if story == null:
		return
	for tid in story.timers:
		var tm: Dictionary = story.timers[tid]
		if not bool(tm.get("done", false)):
			_on_timer(tid, float(tm.get("left", 0.0)), str(tm.get("label", "")))
	if story.pending_choice != "" and choice_id == "" and story.mission != null:
		for b in story.mission.beats():
			for a in b.get("do", []):
				if a[0] == "choice" and a[1] == story.pending_choice:
					_on_choice_offered(a[1], SD2Lines.text(a[2]), a[3])


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _layout() -> void:
	if _root == null or not is_inside_tree():
		return
	var s := _size()
	var h := s.y * BAR * _bars
	_bar_top.position = Vector2.ZERO
	_bar_top.size = Vector2(s.x, h)
	_bar_bottom.position = Vector2(0, s.y - h)
	_bar_bottom.size = Vector2(s.x, h)
	_skip_hint.position = Vector2(s.x - 150.0, s.y - 30.0)
	_timer_row.position = Vector2(0, maxf(86.0, h + 12.0))
	_timer_row.size = Vector2(s.x, 44.0)
	if _title != null:
		_title.position = Vector2(s.x * 0.08, s.y * 0.3)
		_title.size = Vector2(s.x * 0.84, 260.0)
	if _choice != null:
		var w := minf(860.0, s.x * 0.7)
		_choice.custom_minimum_size.x = w
		_choice.reset_size()
		_choice.position = Vector2((s.x - w) * 0.5, maxf(s.y * 0.2, (s.y - _choice.size.y) * 0.42))
	if _sub != null:
		_sub.position = Vector2(s.x * 0.2, s.y * 0.76)
		_sub.size = Vector2(s.x * 0.6, 0)
	if _obj != null:
		_obj.position = Vector2(24, 110)


# ---------------------------------------------------------------- letterbox

func set_cinematic(on: bool) -> void:
	cinematic = on
	var ui = Game.modules.get("ui")
	if ui != null and ui.get("game_ui") != null and is_instance_valid(ui.game_ui):
		ui.game_ui.hud_hidden = on
	_block(on or choice_id != "")
	if _skip_hint != null:
		_skip_hint.visible = on and choice_id == ""


## Hold the player's orders (only ever undoing our own hold).
func _block(want: bool) -> void:
	if Game.input == null or not is_instance_valid(Game.input):
		return
	if want and not Game.input.blocked:
		Game.input.blocked = true
		_blocked = true
	elif not want and _blocked:
		Game.input.blocked = false
		_blocked = false


## Space during a scripted moment: stop the talking and get on with it.
func skip_talk() -> void:
	if story != null and story.comms != null and story.comms.has_method("clear"):
		story.comms.clear()


# --------------------------------------------------------------- title card

func _on_mission_started(_id: String, info: Dictionary) -> void:
	show_title(info)


## The end screen follows in a couple of seconds: clear the stage for it.
func _on_mission_ended(_won: bool, _id: String) -> void:
	set_cinematic(false)
	if _title != null and _title_t >= 0.0:
		_title_t = maxf(_title_t, TITLE_HOLD + 1.0)
	if _timer_row != null:
		_timer_row.visible = false
	if _sub != null:
		_sub.visible = false


func show_title(info: Dictionary) -> void:
	if _title != null:
		_title.queue_free()
	var col := SD2UI.vbox(4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var act := int(info.get("act", 1))
	var top := SD2UI.caption("ACT %d   %s   -   MISSION %d" % [act, str(SD2Campaign.ACTS.get(act, "")).to_upper(), int(info.get("number", 0))], SD2UI.CYAN, 20)
	var name_ := SD2UI.heading(str(info.get("title", "")).to_upper(), 76, SD2UI.INK)
	var place := SD2UI.caption("%s   -   %s" % [str(info.get("place", "")), str(info.get("date", ""))], SD2UI.AMBER, 22)
	for l: Label in [top, name_, place]:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
	col.modulate.a = 0.0
	_title = col
	_root.add_child(col)
	_title_t = 0.0
	_layout()


# ------------------------------------------------------------------- timers

func _on_timer(id: String, left: float, label: String) -> void:
	if left < 0.0:
		if timers.has(id):
			timers[id].panel.queue_free()
			timers.erase(id)
		return
	if not timers.has(id):
		var panel := SD2UI.panel()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := SD2UI.hbox(12)
		var cap := SD2UI.caption(label.to_upper(), SD2UI.AMBER, 16)
		var num := SD2UI.number("0:00", 26, SD2UI.INK)
		num.custom_minimum_size.x = 74
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cap)
		row.add_child(num)
		panel.add_child(row)
		_timer_row.add_child(panel)
		timers[id] = {"panel": panel, "label": num, "cap": cap, "left": left}
	var t: Dictionary = timers[id]
	t.left = left
	(t.label as Label).text = clock(left)
	var urgent := left <= 30.0
	(t.label as Label).add_theme_color_override("font_color", SD2UI.RED if urgent else SD2UI.INK)
	(t.cap as Label).add_theme_color_override("font_color", SD2UI.RED if urgent else SD2UI.AMBER)
	if left <= 0.0:
		t.panel.queue_free()
		timers.erase(id)


static func clock(seconds: float) -> String:
	var s := int(ceil(maxf(seconds, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


# ------------------------------------------------------------------- choice

func _on_choice_offered(id: String, prompt: String, options: Array) -> void:
	choice_id = id
	_choice_options = options
	_choice_buttons = []
	if _choice != null:
		_choice.queue_free()
	var panel := SD2UI.panel()
	var col := SD2UI.vbox(12)
	panel.add_child(col)
	col.add_child(SD2UI.caption("YOUR DECISION", SD2UI.AMBER, 16))
	var who := {}
	for a in _prompt_line(id):
		who = SD2Lines.speaker_info(SD2Lines.speaker(a))
	if not who.is_empty():
		col.add_child(SD2UI.caption(str(who.get("name", "")).to_upper(), who.get("color", SD2UI.CYAN), 15))
	var ask := SD2UI.para(prompt, 24, SD2UI.INK)
	ask.custom_minimum_size.x = 400
	col.add_child(ask)
	col.add_child(SD2UI.hsep())
	var n := 1
	for opt in options:
		var oid := str(opt[0])
		var b := SD2UI.button("%d      %s" % [n, str(opt[1])], func(): choose(oid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", 22)
		col.add_child(b)
		_choice_buttons.append(b)
		n += 1
	col.add_child(SD2UI.caption("The fleet holds while you decide. This can not be taken back.", SD2UI.MUTE, 15))
	_choice = panel
	_root.add_child(panel)
	_layout()
	_layout.call_deferred()          # once the wrapped text knows its height
	set_cinematic(cinematic)
	SD2Audio.ui("objective_new")
	if not _choice_buttons.is_empty():
		_focus_later(_choice_buttons[0])


## The line id of a choice's prompt, to find who is asking.
func _prompt_line(id: String) -> Array:
	if story == null or story.mission == null:
		return []
	for b in story.mission.beats():
		for a in b.get("do", []):
			if a[0] == "choice" and a[1] == id:
				return [a[2]]
	return []


func choose(option: String) -> void:
	if choice_id == "" or story == null:
		return
	SD2Audio.ui("ui_click")
	story.choose(option)


func _on_choice_made(_id: String, _option: String) -> void:
	choice_id = ""
	if _choice != null:
		_choice.queue_free()
		_choice = null
	set_cinematic(cinematic)


func _input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if choice_id == "":
		if cinematic and k.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			skip_talk()
		return
	var i := -1
	if k.keycode >= KEY_1 and k.keycode <= KEY_4:
		i = k.keycode - KEY_1
	elif k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_4:
		i = k.keycode - KEY_KP_1
	if i >= 0 and i < _choice_options.size():
		get_viewport().set_input_as_handled()
		choose(str(_choice_options[i][0]))


# --------------------------------------- plain text, when there is no HUD

func _make_own_text() -> void:
	var panel := SD2UI.panel()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := SD2UI.vbox(2)
	col.add_child(SD2UI.caption("", SD2UI.CYAN, 15))
	col.add_child(SD2UI.para("", 22, SD2UI.INK))
	panel.add_child(col)
	panel.visible = false
	_sub = panel
	_root.add_child(panel)
	_obj = SD2UI.vbox(4)
	_obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_obj)


func _on_line(id: String, speaker: String, text: String, seconds: float) -> void:
	if _sub == null or not SD2Lines.has(id):
		return
	var who: Dictionary = SD2Lines.speaker_info(speaker)
	var col := _sub.get_child(0)
	(col.get_child(0) as Label).text = str(who.get("name", speaker)).to_upper()
	(col.get_child(0) as Label).add_theme_color_override("font_color", who.get("color", SD2UI.CYAN))
	(col.get_child(1) as Label).text = text
	_sub.visible = true
	_sub_t = seconds + 0.8
	_layout()


func _on_objectives(list: Array) -> void:
	if _obj == null:
		return
	SD2UI.clear(_obj)
	for row in list:
		var state := str(row.get("state", "active"))
		var mark := "[ ]"
		var col := SD2UI.INK
		if state == "done":
			mark = "[x]"
			col = SD2UI.GREEN
		elif state == "failed":
			mark = "[-]"
			col = SD2UI.RED
		elif str(row.get("kind", "primary")) == "secondary":
			col = SD2UI.DIM
		var l := SD2UI.label("%s  %s" % [mark, str(row.get("text", ""))], 18, col, "label")
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		_obj.add_child(l)


# --------------------------------------------------------------------- time

func _process(delta: float) -> void:
	var want := 1.0 if cinematic else 0.0
	if not is_equal_approx(_bars, want):
		_bars = move_toward(_bars, want, delta * 1.6)
		_layout()
	if _title != null and _title_t >= 0.0:
		_title_t += delta
		var a := clampf(_title_t / 1.0, 0.0, 1.0) * clampf((TITLE_HOLD + 2.5 - _title_t) / 1.5, 0.0, 1.0)
		_title.modulate.a = a
		if _title_t > TITLE_HOLD + 2.5:
			_title.queue_free()
			_title = null
			_title_t = -1.0
	for id in timers:
		var t: Dictionary = timers[id]
		if float(t.left) <= 30.0:
			(t.panel as Control).modulate.a = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.008)
	if _sub != null and _sub.visible:
		_sub_t -= delta
		if _sub_t <= 0.0:
			_sub.visible = false


func _exit_tree() -> void:
	# never leave the interface hidden or the mouse dead behind us
	var ui = Game.modules.get("ui")
	if ui != null and is_instance_valid(ui) and ui.get("game_ui") != null and is_instance_valid(ui.game_ui):
		ui.game_ui.hud_hidden = false
	_block(false)


func _focus_later(c: Control) -> void:
	(func():
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus()).call_deferred()
