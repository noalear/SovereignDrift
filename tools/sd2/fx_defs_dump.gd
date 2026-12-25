## Lists every unit type and the hull each race flies for it, so shared hulls are easy to spot.
##   godot --headless --path . -- --sd2-tool=fx_defs_dump
extends Node


func _ready() -> void:
	var fxm: Node = Game.modules.get("fx")
	var ids := SD2Defs.all_ids()
	ids.sort()
	var users := {}
	for id: String in ids:
		var d := SD2Defs.unit(id)
		var hint := str(d.get("model", id))
		var klass := str(d.get("class", "fighter"))
		var row := "%-20s %-10s" % [id, klass]
		for race: String in ["solborn", "ephyri", "skethra"]:
			if str(d.get("race", "")) != "" and str(d["race"]) != race:
				row += " %-28s" % "-"
				continue
			var pick: Array = fxm.call("model_for", race, hint, klass, id)
			var key := "%s/%s" % [pick[0], pick[1]]
			row += " %-28s" % key
			if not users.has(key):
				users[key] = []
			if not users[key].has(id):
				users[key].append(id)
		print("DEF ", row)
	for key: String in users:
		if users[key].size() > 1:
			print("SHARED ", key, " <- ", ", ".join(users[key]))
	get_tree().quit(0)
