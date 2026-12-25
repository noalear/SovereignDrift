## SD2Screen -- the frame every full screen shares (build, research, fleet,
## settings, pause): a dimmed backdrop, a glass window with a title bar
## and a close button, a footer of key hints, a fade in, and Esc or the
## pad's B to leave.
##
## A subclass fills `content` in build() and may override refresh() (called
## a few times a second while open) and handle_key(event).
class_name SD2Screen
extends Control

signal closed()

var bridge: SD2UIBridge
var title := "Screen"
var icon := "menu"
var window_size := Vector2(1500, 860)   # at the 1920x1080 design size; 0 = full
var dim := 0.55
var content: MarginContainer            # the subclass's area
var footer: HBoxContainer
var header_extra: HBoxContainer         # between the title and the close button
var refresh_every := 0.2
var pauses_game := false
var show_close := true
var _win: PanelContainer
var _t := 0.0
var _anim := 0.0
var _closing := false
var _first_focus: Control = null
var _hints: Array = []


func _init(b: SD2UIBridge = null) -> void:
	bridge = b
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = SD2UI.theme()
	_win = SD2UI.panel("Solid")
	var sb := SD2UI.glass(true, 12, 0.0)
	sb.border_color = SD2UI.EDGE_STRONG
	_win.add_theme_stylebox_override("panel", sb)
	add_child(_win)
	var col := SD2UI.vbox(0)
	_win.add_child(col)
	# title bar
	var bar := SD2UI.panel("Bare")
	var bsb := SD2UI.box(Color(0.03, 0.08, 0.15, 0.9), Color(SD2UI.EDGE, 0.3), 0, 0, 12.0)
	bsb.border_width_bottom = 1
	bsb.content_margin_left = 20.0
	bsb.content_margin_right = 12.0
	bar.add_theme_stylebox_override("panel", bsb)
	var row := SD2UI.hbox(12)
	row.add_child(SD2IconRect.new(icon, 26, SD2UI.CYAN))
	row.add_child(SD2UI.heading(title.to_upper(), SD2UI.SIZE_HEAD))
	header_extra = SD2UI.hbox(8)
	header_extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(header_extra)
	if show_close:
		var x := SD2IconButton.new("cancel", 34)
		x.focus_mode = Control.FOCUS_NONE
		x.pressed.connect(close)
		SD2Tooltip.attach(x, {"title": "Close", "key": "sd2_menu"})
		row.add_child(x)
	bar.add_child(row)
	col.add_child(bar)
	# body
	content = SD2UI.margin(18)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(content)
	# footer
	var foot := SD2UI.panel("Bare")
	var fsb := SD2UI.box(Color(0.01, 0.025, 0.05, 0.9), Color(SD2UI.EDGE, 0.2), 0, 0, 8.0)
	fsb.border_width_top = 1
	fsb.content_margin_left = 20.0
	fsb.content_margin_right = 20.0
	foot.add_theme_stylebox_override("panel", fsb)
	footer = SD2UI.hbox(22)
	foot.add_child(footer)
	col.add_child(foot)
	build()
	_fill_footer()
	_layout()
	get_viewport().size_changed.connect(_layout)
	modulate.a = 0.0
	refresh()
	call_deferred("_grab_first")


## Subclasses build their widgets into `content` here.
func build() -> void:
	pass


## Subclasses update what they show here.
func refresh() -> void:
	pass


## Subclasses may take a key before the screen's own handling.
func handle_key(_ev: InputEvent) -> bool:
	return false


## A key hint in the footer: an action's key (or fixed text) and what it does.
func add_hint(action_or_text: String, label: String, fixed: bool = false) -> void:
	_hints.append([action_or_text, label, fixed])


func _fill_footer() -> void:
	SD2UI.clear(footer)
	for h in _hints:
		var chip := SD2UI.hbox(6)
		var cap := SD2KeyCap.new("" if h[2] else h[0], 13)
		if h[2]:
			cap.text = h[0]
		chip.add_child(cap)
		chip.add_child(SD2UI.label(h[1], SD2UI.SIZE_SMALL, SD2UI.MUTE))
		footer.add_child(chip)
	footer.add_child(SD2UI.spacer())
	if not show_close:
		return          # a screen that cannot be backed out of does not offer it
	var chip := SD2UI.hbox(6)
	chip.add_child(SD2KeyCap.new("sd2_menu", 13))
	chip.add_child(SD2UI.label("Back", SD2UI.SIZE_SMALL, SD2UI.MUTE))
	footer.add_child(chip)


func first_focus(c: Control) -> void:
	_first_focus = c


func _grab_first() -> void:
	if not SD2KeyCap.pad_mode and _first_focus == null:
		return      # with a mouse nothing needs to start lit
	if _first_focus != null and is_instance_valid(_first_focus) and _first_focus.is_visible_in_tree():
		_first_focus.grab_focus()
	else:
		var n := find_focusable(content)
		if n != null:
			n.grab_focus()


static func find_focusable(n: Node) -> Control:
	for c in n.get_children():
		if c is Control and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and c.disabled):
			return c
		var deep := find_focusable(c)
		if deep != null:
			return deep
	return null


var _want := Vector2.ZERO


func _layout() -> void:
	var area := size
	if area.x <= 0.0:
		area = get_viewport_rect().size
	var want := window_size
	if want.x <= 0.0:
		want = area
	want = Vector2(minf(want.x, area.x - 40.0), minf(want.y, area.y - 40.0))
	_want = want
	_win.size = want
	_win.position = ((area - want) * 0.5).round()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _win != null:
		_layout()


func _process(delta: float) -> void:
	# wrapped text asks for a tall window before it knows its width; once it
	# has settled, take the window back to the size it was meant to be
	if _win != null and (_win.size.y > _want.y + 0.5 or _win.size.x > _want.x + 0.5):
		_win.size = _want
	var target := 0.0 if _closing else 1.0
	if not is_equal_approx(_anim, target):
		_anim = move_toward(_anim, target, delta * (12.0 if bool(SD2Settings.get_value("reduce_motion")) else 7.0))
		modulate.a = _anim
		if _win != null and not bool(SD2Settings.get_value("reduce_motion")):
			_win.pivot_offset = _win.size * 0.5
			_win.scale = Vector2.ONE * lerpf(0.97, 1.0, ease(_anim, 0.4))
		queue_redraw()
	if _closing and _anim <= 0.0:
		closed.emit()
		queue_free()
		return
	_t -= delta
	if _t <= 0.0:
		_t = refresh_every
		refresh()
	# a gamepad needs something lit to steer from
	if SD2KeyCap.pad_mode and get_viewport().gui_get_focus_owner() == null:
		_grab_first()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.03, dim))


func close() -> void:
	if _closing:
		return
	_closing = true
	SD2UI.sound("ui_back", 0.6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Close at once, with no fade (tests, and when the world goes away).
func close_now() -> void:
	_closing = true
	closed.emit()
	queue_free()


func is_closing() -> bool:
	return _closing


func _gui_input(ev: InputEvent) -> void:
	# a click on the dimmed backdrop closes the screen
	if show_close and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not _win.get_rect().has_point(ev.position):
		close()
		accept_event()


func _unhandled_input(ev: InputEvent) -> void:
	if _closing or not is_visible_in_tree():
		return
	if ev is InputEventKey or ev is InputEventJoypadButton:
		if ev.is_pressed() and handle_key(ev):
			get_viewport().set_input_as_handled()
			return
		if ev.is_action_pressed("sd2_menu") or ev.is_action_pressed("ui_cancel"):
			close()
		# nothing behind an open screen hears the keyboard
		get_viewport().set_input_as_handled()
