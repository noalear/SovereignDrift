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
	var mission := str(stats.get("title", ""))
	title = mission if not mission.is_empty() else "After action"
	icon = "star" if won else "wreck"
	var goals := b.objectives().filter(func(o): return not bool(o.get("note", false)))
	var scored := int(args.get("stars", stats.get("stars", 0))) > 0
	window_size = Vector2(980, (660 if goals.size() > 4 else 600) + (40 if scored else 0))
	show_close = false
	dim = 0.72
	pauses_game = false


func build() -> void:
	var stats := bridge.stats()
	var won := bool(_args.get("victory", stats.get("victory", false)))
	var col := SD2UI.vbox(8)
	content.add_child(col)
	var verdict := SD2UI.heading("VICTORY" if won else "DEFEAT", SD2UI.SIZE_HERO, SD2UI.GREEN if won else SD2UI.RED)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(verdict)
	var reason := str(_args.get("reason", stats.get("reason", "")))
	var sub := SD2UI.para(reason if not reason.is_empty() else ("The field is yours." if won else "The fleet is lost."), SD2UI.SIZE_LABEL, SD2UI.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	# a campaign win is scored: one star for the win, one for every bonus
	# objective, one for doing that on the hardest setting
	var stars := int(_args.get("stars", stats.get("stars", 0)))
	if won and stars > 0:
		var srow := SD2UI.hbox(10)
		srow.name = "Stars"
		srow.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in 3:
			var st := SD2IconRect.new("star", 34, SD2UI.AMBER if i < stars else SD2UI.FAINT)
			st.name = "Star%d" % i
			srow.add_child(st)
		var level := str(_args.get("difficulty", stats.get("difficulty", "")))
		if not level.is_empty():
			var lv := SD2UI.caption(level, SD2UI.DIM)
			lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			srow.add_child(SD2UI.spacer(false, Vector2(6, 0)))
			srow.add_child(lv)
		SD2Tooltip.attach(srow, {"title": "Campaign stars", "body": "One for the win. One for every bonus objective. One for doing both on Admiral."})
		col.add_child(srow)
	col.add_child(SD2UI.spacer(false, Vector2(0, 4)))
	col.add_child(SD2UI.hsep())
	col.add_child(SD2UI.spacer(false, Vector2(0, 14)))
	# the numbers on the left, what was asked of the player on the right
	var cols := SD2UI.hbox(40)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := SD2UI.vbox(8)
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left.add_child(SD2UI.caption("The battle", SD2UI.CYAN))
	var g := SD2UI.grid(2, 7)
	g.add_theme_constant_override("h_separation", 36)
	for line in stats.get("lines", []):
		g.add_child(SD2UI.label(str(line.get("name", "")), SD2UI.SIZE_LABEL, SD2UI.DIM))
		var v := SD2UI.number(str(line.get("value", "")), SD2UI.SIZE_LABEL, SD2UI.INK)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size.x = 110
		g.add_child(v)
	left.add_child(g)
	cols.add_child(left)
	# standing notes (the hunt, the holds) are not part of the verdict
	var goals := bridge.objectives().filter(func(o): return not bool(o.get("note", false)))
	if not goals.is_empty():
		cols.add_child(VSeparator.new())
		var right := SD2UI.vbox(8)
		right.custom_minimum_size.x = 400
		right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		right.add_child(SD2UI.caption("Objectives", SD2UI.CYAN))
		for o in goals:
			var done := bool(o.get("done", false))
			var failed := bool(o.get("failed", false)) or (not done and not won and not bool(o.get("optional", false)))
			var optional := bool(o.get("optional", false))
			var r := SD2UI.hbox(8)
			var ic := SD2IconRect.new("check" if done else ("cancel" if failed else "diamond"), 16, SD2UI.GREEN if done else (SD2UI.RED if failed else SD2UI.MUTE))
			ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			r.add_child(ic)
			r.add_child(SD2UI.para(("Bonus: " if optional else "") + str(o.get("text", "")), SD2UI.SIZE_BODY, SD2UI.INK if done else SD2UI.DIM))
			right.add_child(r)
		cols.add_child(right)
	col.add_child(cols)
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
