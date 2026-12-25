## SD2Tutorial -- the interactive first-flight tutorial (arrives with the
## next change; until then the title screen leaves its row out).
class_name SD2Tutorial
extends Control

const AVAILABLE := false


func _init(_ui: SD2GameUI = null, _steps: Array = []) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
