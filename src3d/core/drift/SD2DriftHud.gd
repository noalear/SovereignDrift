## The in-sector drift drive readout: a charge bar that becomes a JUMP
## button, and the Enter key.  Shown only in an Endless Drift sector.  The UI
## thread may hide it (Game.drift.hud_enabled = false) and draw its own
## from Game.drift.jump_charge() / can_jump() / jump().
class_name SD2DriftHud
extends CanvasLayer

var _bar: ProgressBar
var _btn: Button
var _label: Label


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	var font: Font = load("res://assets/fonts/Rajdhani-SemiBold.ttf") if ResourceLoader.exists("res://assets/fonts/Rajdhani-SemiBold.ttf") else ThemeDB.fallback_font
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-170, 92)
	box.custom_minimum_size = Vector2(340, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(340, 10)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.07, 0.12, 0.85)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.85, 1.0)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_btn = Button.new()
	_btn.text = "JUMP  (Enter)"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.add_theme_font_override("font", font)
	_btn.add_theme_font_size_override("font_size", 22)
	_btn.pressed.connect(func(): Game.drift.jump())
	box.add_child(_btn)


func _process(_delta: float) -> void:
	var d: SD2Drift = Game.drift
	visible = d.hud_enabled and d.encounter() != null
	if not visible:
		return
	var c := d.jump_charge()
	_bar.value = c
	_bar.visible = c < 1.0
	_btn.visible = d.can_jump()
	var e: SD2DriftEncounter = d.encounter()
	if e.kind == "boss":
		_bar.visible = false
		_label.text = "DRIFT DRIVE JAMMED BY THE GATE"
	elif e.leaving >= 0.0:
		_label.text = "JUMPING"
	elif c < 1.0:
		_label.text = "DRIFT DRIVE CHARGING  %d%%" % int(c * 100.0)
	else:
		_label.text = "DRIFT DRIVE READY"


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_ENTER or ev.physical_keycode == KEY_KP_ENTER):
		if Game.drift.encounter() != null:
			Game.drift.jump()
			get_viewport().set_input_as_handled()
