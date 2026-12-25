## SD2CampaignScreen -- the campaign's own page: the twelve missions by
## act, the picture and briefing of the one picked, the choices made so
## far, and the way in.  The main menu adds it over itself
## (Game.modules["story"].open_campaign_screen()) and shows its own column
## again when this leaves the tree.
class_name SD2CampaignScreen
extends Control

signal launch(mission_id: String)
signal watch(anim_id: String)

var selected := ""

var _list: VBoxContainer
var _detail: VBoxContainer
var _picture: SD2StoryPicture
var _rows := {}
var _voice: AudioStreamPlayer
var _brief_queue: Array = []
var _brief_wait := 0.0

var _stars := {}
var _progress: Label
## the bonus objectives listed on the page now showing
var shown_bonus: Array = []


## The texts of a mission's bonus objectives, in script order.
static func bonus_objectives(info: Dictionary) -> Array:
	var out: Array = []
	var defs: Dictionary = info.get("objectives", {})
	for oid in defs:
		if str(defs[oid].get("kind", "primary")) == "secondary":
			out.append(str(defs[oid].get("text", oid)))
	return out


func progress_text() -> String:
	var won: Dictionary = SD2Campaign.load_state().get("won", {})
	var out := "%d of %d missions complete" % [won.size(), SD2Campaign.MISSIONS.size()]
	if SD2Campaign.stars_total() > 0:
		out += "   -   %d of %d stars" % [SD2Campaign.stars_total(), SD2Campaign.MISSIONS.size() * 3]
	return out


func _show_progress() -> void:
	if _progress != null:
		_progress.text = progress_text().to_upper()


## "WON ON CAPTAIN   -   BONUS 2 OF 3   -   14:32"
static func best_text(best: Dictionary) -> String:
	var t := int(best.get("time", 0.0))
	var out := "WON ON %s" % str(SD2Campaign.DIFFICULTIES[clampi(int(best.get("difficulty", 1)), 0, 2)]).to_upper()
	if int(best.get("bonus_of", 0)) > 0:
		out += "   -   BONUS %d OF %d" % [int(best.get("bonus", 0)), int(best.get("bonus_of", 0))]
	return out + "   -   %d:%02d" % [t / 60, t % 60]


## Three small stars, `count` of them lit.
class Stars extends Control:
	var count := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(66, 18)

	func _draw() -> void:
		for i in 3:
			var c := Vector2(10 + i * 22, 9)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 9.0 if k % 2 == 0 else 3.9
				var a := -PI / 2.0 + k * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			if i < count:
				draw_colored_polygon(pts, SD2UI.AMBER)
			else:
				pts.append(pts[0])
				draw_polyline(pts, SD2UI.FAINT, 1.2, true)


var _diff_buttons: Array = []
var _diff_note: Label


func set_difficulty(i: int, save := true) -> void:
	if save:
		SD2Campaign.set_difficulty(i)
	for k in _diff_buttons.size():
		_diff_buttons[k].set_pressed_no_signal(k == i)
	_diff_note.text = SD2Campaign.DIFFICULTY_NOTES[i]


const FLAG_TEXT := {
	"corrigan": {"deal": "Paid Corrigan's toll. Her wreckers owe you.", "refuse": "Broke Corrigan's gate."},
	"unspun": {"shelter": "Sheltered the Unspun. Thess flies with you.", "leave": "Left the Unspun to the hunt."},
	"bargain": {"refuse": "Refused the Loom Mother to her face.", "stall": "Lied to the Loom Mother, and bought two minutes."},
	"loomship": {"taken": "Took a Loom carrier as a prize."},
	"tenn": {"reborn": "Tenn died for the Sovereign, and began again."},
	"ephyri": {"awake": "Woke the sea of Aurelia."},
	"fragment": {"aboard": "Carries a fragment of the anchor that killed the Sun."},
	"tidewrack_spinners": {"dead": "Blinded the Loom at Tidewrack."},
}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SD2UI.theme()
	_picture = SD2StoryPicture.new()
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.modulate = Color(0.7, 0.7, 0.75)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.03, 0.3)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var pad := SD2UI.margin(48)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pad)
	var cols := SD2UI.hbox(28)
	pad.add_child(cols)
	# left: the campaign and its missions
	var left := SD2UI.panel()
	left.custom_minimum_size = Vector2(470, 0)
	cols.add_child(left)
	var lcol := SD2UI.vbox(6)
	left.add_child(lcol)
	lcol.add_child(SD2UI.caption("SOVEREIGN DRIFT II   -   CAMPAIGN", SD2UI.CYAN, 15))
	lcol.add_child(SD2UI.heading(SD2Campaign.TITLE.to_upper(), 46, SD2UI.INK))
	var state := SD2Campaign.load_state()
	var won: Dictionary = state.get("won", {})
	_progress = SD2UI.caption("", SD2UI.AMBER, 16)
	lcol.add_child(_progress)
	_show_progress()
	# how hard it fights
	var drow := SD2UI.hbox(6)
	var dcap := SD2UI.caption("DIFFICULTY", SD2UI.MUTE, 13)
	dcap.custom_minimum_size = Vector2(96, 0)
	drow.add_child(dcap)
	for i in SD2Campaign.DIFFICULTIES.size():
		var b := SD2UI.button(SD2Campaign.DIFFICULTIES[i], set_difficulty.bind(i))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(108, 34)
		drow.add_child(b)
		_diff_buttons.append(b)
	lcol.add_child(drow)
	_diff_note = SD2UI.para("", 13, SD2UI.MUTE)
	_diff_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diff_note.custom_minimum_size = Vector2(430, 36)
	lcol.add_child(_diff_note)
	set_difficulty(SD2Campaign.difficulty(), false)
	lcol.add_child(SD2UI.hsep())
	_list = SD2UI.vbox(3)
	var sc := SD2UI.scroll(_list)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcol.add_child(sc)
	lcol.add_child(SD2UI.hsep())
	var foot := SD2UI.hbox(10)
	var back := SD2UI.button("Back", close)
	back.custom_minimum_size = Vector2(140, 44)
	foot.add_child(back)
	var reset := SD2UI.button("Start over", _ask_reset)
	reset.custom_minimum_size = Vector2(140, 44)
	reset.disabled = won.is_empty()
	foot.add_child(reset)
	lcol.add_child(foot)
	# right: the mission picked
	var right := SD2UI.panel()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_detail = SD2UI.vbox(8)
	right.add_child(_detail)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
	add_child(_voice)
	_fill_list()
	var next := SD2Campaign.next_id()
	select(next if next != "" else SD2Campaign.order()[0])
	if SD2Audio.inst != null:
		SD2Audio.mood("calm")


func _fill_list() -> void:
	SD2UI.clear(_list)
	_rows = {}
	_stars = {}
	_show_progress()
	var act := 0
	var next := SD2Campaign.next_id()
	for row: Dictionary in SD2Campaign.listing():
		if int(row.get("act", 1)) != act:
			act = int(row.get("act", 1))
			var h := SD2UI.caption("ACT %d   %s" % [act, str(SD2Campaign.ACTS.get(act, "")).to_upper()], SD2UI.MUTE, 14)
			h.custom_minimum_size.y = 26
			h.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_list.add_child(h)
		var id := str(row["id"])
		var mark := "    "
		if bool(row.get("won", false)):
			mark = "done"
		elif id == next:
			mark = "next"
		elif not bool(row.get("unlocked", false)):
			mark = "lock"
		var b := SD2UI.button("%02d    %s" % [int(row.get("number", 0)), str(row.get("title", ""))], func(): select(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 38)
		b.disabled = mark == "lock"
		b.toggle_mode = true
		var best: Dictionary = SD2Campaign.result(id)
		if mark == "done" and not best.is_empty():
			var st := Stars.new()
			st.count = int(best.get("stars", 1))
			st.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			st.position.x -= 104
			st.position.y -= 9
			b.add_child(st)
			_stars[id] = st
		else:
			var tag := SD2UI.caption({"done": "COMPLETE", "next": "NEXT", "lock": "LOCKED"}.get(mark, ""), {"done": SD2UI.GREEN, "next": SD2UI.AMBER}.get(mark, SD2UI.FAINT), 13)
			tag.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			tag.position.x -= 104
			tag.position.y -= 9
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tag)
		_list.add_child(b)
		_rows[id] = b


func select(id: String) -> void:
	if not SD2Campaign.MISSIONS.has(id):
		return
	selected = id
	for k in _rows:
		(_rows[k] as Button).set_pressed_no_signal(k == id)
	_stop_briefing()
	var m := SD2Campaign.load_mission(id)
	var info := m.info()
	var anim: Dictionary = SD2Lines.ANIMATICS.get(str(info.get("animatic", "")), {})
	var shots: Array = anim.get("shots", [])
	_picture.scene_name = str(shots[shots.size() - 1][2]) if not shots.is_empty() else "sovereign"
	SD2UI.clear(_detail)
	var act := int(info.get("act", 1))
	_detail.add_child(SD2UI.caption("ACT %d   %s   -   MISSION %d" % [act, str(SD2Campaign.ACTS.get(act, "")).to_upper(), int(info.get("number", 0))], SD2UI.CYAN, 16))
	_detail.add_child(SD2UI.heading(str(info.get("title", "")).to_upper(), 52, SD2UI.INK))
	_detail.add_child(SD2UI.caption("%s   -   %s" % [str(info.get("place", "")), str(info.get("date", ""))], SD2UI.AMBER, 17))
	_detail.add_child(SD2UI.para(str(info.get("summary", "")), 21, SD2UI.DIM))
	var best: Dictionary = SD2Campaign.result(id)
	shown_bonus = []
	if not best.is_empty():
		var brow := SD2UI.hbox(12)
		var st := Stars.new()
		st.count = int(best.get("stars", 1))
		st.custom_minimum_size = Vector2(66, 20)
		brow.add_child(st)
		brow.add_child(SD2UI.caption(best_text(best), SD2UI.GREEN, 15))
		if st.count < 3:
			brow.add_child(SD2UI.caption("Second star: every bonus objective.   Third: the same on Admiral.", SD2UI.MUTE, 13))
		_detail.add_child(brow)
		# what the second star asks for (only once the mission is won: no spoilers)
		shown_bonus = bonus_objectives(info)
		if not shown_bonus.is_empty() and st.count < 3:
			_detail.add_child(SD2UI.caption("BONUS OBJECTIVES", SD2UI.MUTE, 13))
			for t in shown_bonus:
				_detail.add_child(SD2UI.label("-  " + str(t), 16, SD2UI.DIM))
	_detail.add_child(SD2UI.hsep())
	# the briefing
	var brief := SD2UI.vbox(10)
	for lid in info.get("brief", []):
		var who: Dictionary = SD2Lines.speaker_info(SD2Lines.speaker(lid))
		var block := SD2UI.vbox(1)
		block.add_child(SD2UI.caption(("%s   %s" % [str(who.get("name", "")), str(who.get("role", ""))]).to_upper(), who.get("color", SD2UI.CYAN), 14))
		var bt := SD2UI.para(SD2Lines.text(lid), 19, SD2UI.INK)
		bt.custom_minimum_size.x = 400
		block.add_child(bt)
		brief.add_child(block)
	var bs := SD2UI.scroll(brief)
	bs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(bs)
	# what the player has done so far
	var flags: Dictionary = SD2Campaign.load_state().get("flags", {})
	var notes := []
	for k in FLAG_TEXT:
		if FLAG_TEXT[k].has(str(flags.get(k, ""))):
			notes.append(FLAG_TEXT[k][str(flags[k])])
	if not notes.is_empty():
		_detail.add_child(SD2UI.hsep())
		_detail.add_child(SD2UI.caption("YOUR DRIFT SO FAR", SD2UI.MUTE, 14))
		for n in notes:
			_detail.add_child(SD2UI.label("-  " + str(n), 17, SD2UI.DIM))
	_detail.add_child(SD2UI.hsep())
	var row := SD2UI.hbox(12)
	var go := SD2UI.button("Launch mission", func(): _launch(id))
	go.custom_minimum_size = Vector2(240, 52)
	row.add_child(go)
	var hear := SD2UI.button("Hear the briefing", func(): _play_briefing(info.get("brief", [])))
	hear.custom_minimum_size = Vector2(200, 52)
	row.add_child(hear)
	if not shots.is_empty():
		var see := SD2UI.button("Watch the storyboard", func(): _watch(str(info.get("animatic", ""))))
		see.custom_minimum_size = Vector2(230, 52)
		row.add_child(see)
	if id == SD2Campaign.order()[SD2Campaign.order().size() - 1] and bool(SD2Campaign.load_state().get("won", {}).get(id, false)):
		var epi := SD2UI.button("Epilogue", func(): _watch("anim_13"))
		epi.custom_minimum_size = Vector2(150, 52)
		row.add_child(epi)
	_detail.add_child(row)
	_focus_later(go)


func _launch(id: String) -> void:
	_stop_briefing()
	launch.emit(id)


func _watch(anim_id: String) -> void:
	_stop_briefing()
	watch.emit(anim_id)


func _play_briefing(ids: Array) -> void:
	_brief_queue = ids.duplicate()
	_brief_wait = 0.0


func _stop_briefing() -> void:
	_brief_queue = []
	if _voice != null:
		_voice.stop()


func _process(delta: float) -> void:
	if _brief_queue.is_empty() or _voice.playing:
		return
	_brief_wait -= delta
	if _brief_wait > 0.0:
		return
	var id: String = _brief_queue.pop_front()
	var clip := SD2Lines.clip_path(id)
	if ResourceLoader.exists(clip) and DisplayServer.get_name() != "headless":
		_voice.stream = load(clip)
		_voice.play()
	_brief_wait = 0.5


func _ask_reset() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Start over"
	d.dialog_text = "Forget every mission won, every choice made and the fleet that survived?"
	d.confirmed.connect(func():
		SD2Campaign.reset()
		_fill_list()
		select(SD2Campaign.order()[0]))
	add_child(d)
	d.popup_centered()


func close() -> void:
	_stop_briefing()
	queue_free()


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _focus_later(c: Control) -> void:
	(func():
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus()).call_deferred()
