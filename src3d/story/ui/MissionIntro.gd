## SD2MissionIntro -- what plays before a mission: its storyboard (the
## narrated pictures of SD2Lines.ANIMATICS), then its briefing (the
## mission card and the voiced briefing lines), then `finished`.
##
##   var intro := SD2MissionIntro.new()
##   parent.add_child(intro)
##   intro.finished.connect(...)
##   intro.start("m03_hammerfall")            # storyboard, then briefing
##   intro.start_storyboard("anim_13")        # pictures only (the epilogue)
##
## Space, Enter or a click moves on; Esc skips to the end of the part.
class_name SD2MissionIntro
extends Control

signal finished

const FADE := 0.9
const GAP := 0.9                 # silence after a narrated line
const WORDS_PER_SECOND := 2.5    # for a line with no recording

var mission_id := ""
var anim_id := ""
var phase := ""                  # "storyboard", "briefing", "done"
var shot := -1
var brief_line := -1
var instant := false             # tests: no waiting on voices

var _shots: Array = []
var _brief: Array = []
var _info := {}
var _pics: Array = []            # two pictures, cross-faded
var _front := 0
var _frame: Control
var _subtitle: Label
var _title: Label
var _hint: Label
var _card: Control
var _lines_box: VBoxContainer
var _launch: Button
var _voice: AudioStreamPlayer
var _t := 0.0
var _dur := 0.0
var _move := [1.0, 1.08, 0.0, 0.0]
var _fade_t := 1.0
var _ending := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	theme = SD2UI.theme()
	var black := ColorRect.new()
	black.color = Color(0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_frame = Control.new()
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	for i in 2:
		var p := SD2StoryPicture.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.modulate.a = 0.0
		_frame.add_child(p)
		_pics.append(p)
	_title = SD2UI.heading("", 30, SD2UI.INK)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_subtitle = SD2UI.para("", 26, Color(0.93, 0.95, 1.0))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle)
	_hint = SD2UI.caption("SPACE  next        ESC  skip", SD2UI.MUTE, 15)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
	add_child(_voice)
	resized.connect(_layout)
	_layout()
	_focus_later(self)


func _layout() -> void:
	var s := size
	var h := minf(s.y * 0.8, s.x / 1.9)
	_frame.position = Vector2(0, (s.y - h) * 0.3)
	_frame.size = Vector2(s.x, h)
	for p: Control in _pics:
		p.size = _frame.size
		p.pivot_offset = _frame.size * 0.5
	var below := _frame.position.y + h
	_subtitle.position = Vector2(s.x * 0.14, below + 6.0)
	_subtitle.size = Vector2(s.x * 0.72, s.y - below - 40.0)
	_title.position = Vector2(s.x * 0.05, maxf(6.0, _frame.position.y - 46.0))
	_title.size = Vector2(s.x * 0.9, 44.0)
	_hint.position = Vector2(s.x - 300.0, s.y - 34.0)
	_hint.size = Vector2(280.0, 24.0)
	if _card != null:
		_card.position = Vector2(s.x * 0.05, s.y * 0.12)
		_card.size = Vector2(minf(760.0, s.x * 0.5), s.y * 0.7)


# -------------------------------------------------------------------- start

## The whole run-up to a mission.
func start(id: String, with_storyboard := true, with_briefing := true) -> void:
	mission_id = id
	var m := SD2Campaign.load_mission(id)
	_info = m.info() if m != null else {}
	_brief = _info.get("brief", []) if with_briefing else []
	anim_id = str(_info.get("animatic", ""))
	_shots = SD2Lines.ANIMATICS.get(anim_id, {}).get("shots", []) if with_storyboard else []
	if SD2Audio.inst != null:
		SD2Audio.mood(str(_info.get("mood", "calm")))
	_begin()


## Only the pictures of one storyboard (the epilogue, or a replay).
func start_storyboard(id: String) -> void:
	anim_id = id
	_shots = SD2Lines.ANIMATICS.get(id, {}).get("shots", [])
	_brief = []
	_info = {}
	if SD2Audio.inst != null:
		SD2Audio.mood("calm")
	_begin()


func _begin() -> void:
	shot = -1
	brief_line = -1
	if not _shots.is_empty():
		phase = "storyboard"
		_title.text = str(SD2Lines.ANIMATICS.get(anim_id, {}).get("title", "")).to_upper()
		_next_shot()
	elif not _brief.is_empty():
		_start_briefing()
	else:
		_finish()


## How long a storyboard runs if nobody skips it.
static func storyboard_seconds(id: String) -> float:
	var total := 0.0
	for s in SD2Lines.ANIMATICS.get(id, {}).get("shots", []):
		total += _line_seconds(str(s[0]), str(s[1])) + GAP
	return total


static func _line_seconds(id: String, text: String) -> float:
	var clip := SD2Lines.clip_path(id)
	if ResourceLoader.exists(clip):
		var st := load(clip) as AudioStream
		if st != null and st.get_length() > 0.0:
			return st.get_length()
	return 1.2 + float(text.split(" ", false).size()) / WORDS_PER_SECOND


func _say(id: String, text: String) -> float:
	var seconds := _line_seconds(id, text)
	if instant:
		return 0.05
	var clip := SD2Lines.clip_path(id)
	_voice.stop()
	if ResourceLoader.exists(clip) and DisplayServer.get_name() != "headless":
		_voice.stream = load(clip)
		_voice.play()
	return seconds


# --------------------------------------------------------------- storyboard

func _next_shot() -> void:
	shot += 1
	if shot >= _shots.size():
		if _brief.is_empty():
			_finish()
		else:
			_start_briefing()
		return
	var s: Array = _shots[shot]
	_front = 1 - _front
	var pic: SD2StoryPicture = _pics[_front]
	pic.scene_name = str(s[2])
	_frame.move_child(pic, _frame.get_child_count() - 1)
	_move = s[3] if s.size() > 3 else [1.0, 1.08, 0.0, 0.0]
	_subtitle.text = str(s[1])
	_dur = _say(str(s[0]), str(s[1])) + GAP
	_t = 0.0
	_fade_t = 0.0
	_place(pic, 0.0)


func _place(pic: Control, f: float) -> void:
	# a little over-size, so a drifting picture never shows its edge
	var z := lerpf(float(_move[0]), float(_move[1]), f) * 1.03
	pic.scale = Vector2(z, z)
	pic.position = Vector2(float(_move[2]), float(_move[3])) * _frame.size * (f - 0.5)


# ----------------------------------------------------------------- briefing

func _start_briefing() -> void:
	phase = "briefing"
	_subtitle.text = ""
	_title.text = ""
	# the last picture stays up, dimmed, behind the card
	if _shots.is_empty():
		var pic: SD2StoryPicture = _pics[_front]
		var a: Dictionary = SD2Lines.ANIMATICS.get(str(_info.get("animatic", "")), {})
		var shots: Array = a.get("shots", [])
		pic.scene_name = str(shots[0][2]) if not shots.is_empty() else "sovereign"
		pic.modulate.a = 1.0
	_card = _make_card()
	add_child(_card)
	_layout()
	_hint.text = "SPACE  next        ESC  launch"
	_next_brief()


func _make_card() -> Control:
	var panel := SD2UI.panel()
	var col := SD2UI.vbox(8)
	panel.add_child(col)
	var act := int(_info.get("act", 1))
	col.add_child(SD2UI.caption("ACT %d   %s   -   MISSION %d" % [act, str(SD2Campaign.ACTS.get(act, "")).to_upper(), int(_info.get("number", 0))], SD2UI.CYAN, 16))
	col.add_child(SD2UI.heading(str(_info.get("title", "")).to_upper(), 44, SD2UI.INK))
	col.add_child(SD2UI.caption("%s   -   %s" % [str(_info.get("place", "")), str(_info.get("date", ""))], SD2UI.AMBER, 17))
	var sum := SD2UI.para(str(_info.get("summary", "")), 18, SD2UI.DIM)
	sum.custom_minimum_size.x = 400
	col.add_child(sum)
	col.add_child(SD2UI.hsep())
	_lines_box = SD2UI.vbox(12)
	_lines_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_lines_box)
	col.add_child(SD2UI.hsep())
	var row := SD2UI.hbox(12)
	_launch = SD2UI.button("Launch", _finish)
	_launch.custom_minimum_size = Vector2(220, 48)
	row.add_child(_launch)
	col.add_child(row)
	return panel


func _next_brief() -> void:
	brief_line += 1
	if brief_line >= _brief.size():
		_dur = 0.0
		_hint.text = "ENTER  launch"
		if _launch != null:
			_focus_later(_launch)
		return
	var id: String = _brief[brief_line]
	var who: Dictionary = SD2Lines.speaker_info(SD2Lines.speaker(id))
	var block := SD2UI.vbox(2)
	block.add_child(SD2UI.caption(("%s   %s" % [str(who.get("name", "")), str(who.get("role", ""))]).to_upper(), who.get("color", SD2UI.CYAN), 15))
	var text := SD2UI.para(SD2Lines.text(id), 21, SD2UI.INK)
	text.custom_minimum_size.x = 400
	block.add_child(text)
	block.modulate.a = 0.0
	_lines_box.add_child(block)
	create_tween().tween_property(block, "modulate:a", 1.0, 0.5)
	for i in _lines_box.get_child_count() - 1:
		(_lines_box.get_child(i) as Control).modulate = Color(1, 1, 1, 0.55)
	_dur = _say(id, SD2Lines.text(id)) + 0.6
	_t = 0.0


# --------------------------------------------------------------------- flow

func _process(delta: float) -> void:
	if phase == "done":
		_ending -= delta
		modulate.a = clampf(_ending / 0.5, 0.0, 1.0)
		if _ending <= 0.0:
			set_process(false)
			finished.emit()
		return
	_t += delta
	if phase == "storyboard":
		_fade_t = minf(1.0, _fade_t + delta / FADE)
		var front: Control = _pics[_front]
		var back: Control = _pics[1 - _front]
		front.modulate.a = _fade_t
		back.modulate.a = minf(back.modulate.a, 1.0 - _fade_t) if shot > 0 else 0.0
		_place(front, clampf(_t / maxf(_dur, 0.1), 0.0, 1.0))
		_subtitle.modulate.a = clampf(_t / 0.6, 0.0, 1.0)
		if _t >= _dur:
			_next_shot()
	elif phase == "briefing":
		var pic: Control = _pics[_front]
		pic.modulate = pic.modulate.lerp(Color(0.45, 0.45, 0.5, 1.0), minf(1.0, delta * 2.0))
		if _dur > 0.0 and _t >= _dur:
			_next_brief()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or phase == "done" or phase == "":
		return
	if k.keycode == KEY_ESCAPE:
		skip()
		get_viewport().set_input_as_handled()
	elif k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		advance()
		get_viewport().set_input_as_handled()


## On to the next picture or line.
func advance() -> void:
	if phase == "storyboard":
		_next_shot()
	elif phase == "briefing":
		if brief_line >= _brief.size():
			_finish()
		else:
			_next_brief()


## Past the rest of this part.
func skip() -> void:
	if phase == "storyboard" and not _brief.is_empty():
		_voice.stop()
		shot = _shots.size()
		_start_briefing()
	else:
		_finish()


func _finish() -> void:
	if phase == "done":
		return
	phase = "done"
	_voice.stop()
	_ending = 0.5
	if instant:
		_ending = 0.0


func _focus_later(c: Control) -> void:
	(func():
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus()).call_deferred()
