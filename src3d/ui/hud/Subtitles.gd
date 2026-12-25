## SD2Subtitles -- spoken lines as text: who is speaking, what they say,
## for as long as the line lasts.  Lines queue; a new speaker never cuts
## the last one off mid-sentence unless it is urgent.
class_name SD2Subtitles
extends PanelContainer

var bridge: SD2UIBridge
var _speaker: Label
var _text: Label
var _queue: Array = []
var _left := 0.0


func _init(b: SD2UIBridge) -> void:
	bridge = b
	name = "Subtitles"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(760, 0)
	var sb := SD2UI.box(Color(0.0, 0.01, 0.025, 0.8), Color(SD2UI.EDGE, 0.2), 0, 6, 12.0)
	sb.border_width_left = 3
	sb.border_color = SD2UI.CYAN
	add_theme_stylebox_override("panel", sb)
	var col := SD2UI.vbox(2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_speaker = SD2UI.caption("", SD2UI.CYAN, SD2UI.SIZE_SMALL)
	col.add_child(_speaker)
	_text = SD2UI.para("", SD2UI.SIZE_LABEL + 2, SD2UI.INK)
	col.add_child(_text)
	bridge.subtitle.connect(say)


func say(speaker: String, text: String, seconds: float) -> void:
	_queue.append({"speaker": speaker, "text": text, "seconds": seconds})
	if _left <= 0.0:
		_next()


func clear() -> void:
	_queue.clear()
	_left = 0.0
	visible = false


func _next() -> void:
	if _queue.is_empty():
		visible = false
		return
	var line: Dictionary = _queue.pop_front()
	_speaker.text = str(line["speaker"]).to_upper()
	_speaker.visible = not str(line["speaker"]).is_empty()
	_text.text = str(line["text"])
	_left = float(line["seconds"])
	visible = bool(SD2Settings.get_value("subtitles"))
	reset_size()


func _process(delta: float) -> void:
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_next()
