## SD2EndScreen -- victory or defeat: the verdict, the numbers of the
## match, and where to go next.
class_name SD2EndScreen
extends SD2Screen

var _args := {}


func _init(b: SD2UIBridge, args: Dictionary = {}) -> void:
	super(b)
	_args = args
	var stats := b.stats()
	var won := bool(args.get("victory", stats.get("victory", false)))
	title = "Victory" if won else "Defeat"
	icon = "star" if won else "wreck"
	window_size = Vector2(900, 640)
	show_close = false
	dim = 0.72
	pauses_game = false


func build() -> void:
	var stats := bridge.stats()
	var won := bool(_args.get("victory", stats.get("victory", false)))
	var col := SD2UI.vbox(10)
	content.add_child(col)
	var verdict := SD2UI.heading("VICTORY" if won else "DEFEAT", SD2UI.SIZE_HERO, SD2UI.GREEN if won else SD2UI.RED)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(verdict)
	var reason := str(_args.get("reason", stats.get("reason", "")))
	var sub := SD2UI.para(reason if not reason.is_empty() else ("The field is yours." if won else "The fleet is lost."), SD2UI.SIZE_LABEL, SD2UI.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	if not str(stats.get("title", "")).is_empty():
		var t := SD2UI.caption(str(stats["title"]), SD2UI.MUTE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
	col.add_child(SD2UI.hsep())
	var g := SD2UI.grid(2, 8)
	g.add_theme_constant_override("h_separation", 40)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for line in stats.get("lines", []):
		g.add_child(SD2UI.label(str(line.get("name", "")), SD2UI.SIZE_LABEL, SD2UI.DIM))
		var v := SD2UI.number(str(line.get("value", "")), SD2UI.SIZE_LABEL, SD2UI.INK)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size.x = 160
		g.add_child(v)
	var gc := CenterContainer.new()
	gc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gc.add_child(g)
	col.add_child(gc)
	var row := SD2UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if bool(_args.get("can_continue", false)):
		var next := SD2UI.button("Continue", func(): _go("continue"))
		next.custom_minimum_size = Vector2(200, 48)
		row.add_child(next)
		first_focus(next)
	var again := SD2UI.button("Play again" if won else "Try again", func(): _go("restart"))
	again.custom_minimum_size = Vector2(200, 48)
	row.add_child(again)
	if _first_focus == null:
		first_focus(again)
	var look := SD2UI.button("Look around", close)
	look.custom_minimum_size = Vector2(200, 48)
	SD2Tooltip.attach(look, {"title": "Look around", "body": "Close this and keep the camera. The menu key brings the options back."})
	row.add_child(look)
	var menu := SD2UI.button("Main menu", func(): _go("quit_to_menu"))
	menu.custom_minimum_size = Vector2(200, 48)
	row.add_child(menu)
	col.add_child(row)


func _go(cmd: String) -> void:
	bridge.send(cmd)
	close_now()


func _unhandled_input(ev: InputEvent) -> void:
	# Esc does not dismiss the verdict by accident
	if ev is InputEventKey or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
