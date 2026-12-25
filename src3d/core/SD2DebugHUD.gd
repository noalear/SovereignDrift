## A bare stand-in HUD, shown only when the UI module is not present.
class_name SD2DebugHUD
extends CanvasLayer

var _label: Label
var _build: HBoxContainer
var _toast: Label
var _toast_t := 0.0
var _builder: SD2Unit


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 18)
	add_child(_label)
	_build = HBoxContainer.new()
	_build.position = Vector2(16, 1000)
	add_child(_build)
	_toast = Label.new()
	_toast.position = Vector2(760, 90)
	_toast.add_theme_font_size_override("font_size", 22)
	add_child(_toast)
	Bus.selection_changed.connect(_on_selection)
	Bus.notify.connect(func(text, _kind, _pos): _say(text))
	Bus.match_ended.connect(func(_w, reason): _say(("VICTORY: " if Game.last_result.get("won", false) else "DEFEAT: ") + reason, 600.0))
	Bus.build_refused.connect(func(b, _id, why):
		if SD2Unit.ok(b) and b.team_id == Game.player_team_id:
			_say(why))


func _say(t: String, secs := 3.0) -> void:
	_toast.text = t
	_toast_t = secs


func _on_selection(units: Array) -> void:
	for c in _build.get_children():
		c.queue_free()
	_builder = null
	for u in units:
		if u.is_builder() and u.team_id == Game.player_team_id:
			_builder = u
			break
	if _builder == null:
		return
	for id in _builder.def["builds"]:
		var d := SD2Defs.unit(id)
		if d.is_empty():
			continue
		var b := Button.new()
		b.text = "%s  %d" % [d["name"], int(d["cost"])]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			if SD2Unit.ok(_builder):
				_builder.queue_build(id))
		_build.add_child(b)


func _process(delta: float) -> void:
	var w := Game.world
	if w == null:
		return
	_toast_t -= delta
	if _toast_t <= 0.0:
		_toast.text = ""
	var t := w.player_team()
	var s := "RU %d    Fleet %d/%d    %s%s" % [int(t.ru), w.pop_of(t.id), t.pop_cap,
		"%d:%02d" % [int(w.time) / 60, int(w.time) % 60], "   PAUSED" if w.paused else ("   x%s" % Game.speed if Game.speed != 1.0 else "")]
	if Game.input != null:
		var counts := {}
		for u in Game.input.selection:
			counts[u.def["name"]] = int(counts.get(u.def["name"], 0)) + 1
		for k in counts:
			s += "\n%d x %s" % [counts[k], k]
		if _builder != null and SD2Unit.ok(_builder) and not _builder.build_queue.is_empty():
			s += "\nBuilding %s %d%%  (+%d queued)" % [SD2Defs.unit(_builder.build_queue[0]["id"])["name"],
				int(_builder.build_fraction() * 100.0), _builder.build_queue.size() - 1]
		if Game.input.mode != "":
			s += "\n[%s] click a target, right click cancels" % Game.input.mode
	s += "\n\nLeft click/drag select   Right click order   Right drag orbit   Wheel zoom\nM move disc (Shift height)   A attack-move   G guard   S stop   F focus\nSpace sensors   Tab formation   Ctrl+1..9 groups   F5 save   F9 load"
	_label.text = s
