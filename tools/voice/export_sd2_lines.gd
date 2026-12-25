## Writes every Sovereign Drift II voiced line (campaign, narrator, fleet
## command, unit barks) to JSON for tools/voice/generate_sd2.py.
##   godot --headless --path . -s tools/voice/export_sd2_lines.gd -- <out.json>
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if not args.is_empty() else "user://sd2_voice_lines.json"
	var lines := []
	var all: Dictionary = SD2Lines.all()
	for id in all:
		lines.append({"set": SD2Lines.SET, "id": id, "speaker": all[id]["speaker"], "text": all[id]["text"]})
	var speakers := {}
	for k in SD2Lines.SPEAKERS:
		var s: Dictionary = SD2Lines.SPEAKERS[k]
		speakers[k] = {"voice": s["voice"], "speed": s["speed"], "fx": s["fx"]}
	for k in SD2Barks.VOICES:
		var s: Dictionary = SD2Barks.VOICES[k]
		speakers[k] = {"voice": s["voice"], "speed": s["speed"], "fx": s["fx"]}
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"speakers": speakers, "lines": lines, "say": {"Skethra": "skˈɛθɹə"}}, "  "))
	f.close()
	print("wrote %d lines to %s" % [lines.size(), out])
	quit(0)
