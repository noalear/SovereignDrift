## SD2Mission -- one campaign mission as data.
##
## A mission is a script under src3d/story/missions/ that extends this and
## returns three things:
##
##   info()   who/where/when, the briefing, the starting set-up, the named
##            points on the map and the objectives
##   beats()  the script: a list of {id, when, do}.  `when` is a condition
##            (see SD2Story._test), `do` a list of actions run in order
##            (see SD2Story._act).  A beat fires once, the first time its
##            condition holds; one with no `when` only runs when another
##            beat says ["run", id].
##   lines()  every spoken line of the mission: [id, speaker, text]
##
## Missions never touch the game directly.  The director (SD2Story) reads
## this data and talks to the game through SD2StoryWorld, so a mission can
## be played by the real game or by the headless simulation in the tests.
##
## Distances are in story units (su): the Sovereign is about 1 su long, a
## fight happens inside 20-40 su, a map is 150-300 su across.  The world
## adapter scales them to the game's units.
class_name SD2Mission
extends RefCounted

## Conditions a `when` may use, and what satisfies them.  Kept here so the
## validator and the test solver agree with the director.
const WHEN_KEYS := ["t", "after", "beat", "not_beat", "obj_done", "obj_failed", "obj_active",
	"dead", "alive_max", "alive_min", "lost_min", "built", "researched", "collected", "banked",
	"near", "captured", "hp_below", "event", "flag", "not_flag", "var_min", "timer_done", "said", "any", "all", "docked"]

const ACTIONS := ["say", "say_now", "bark", "objective", "complete", "fail", "retext", "spawn", "order", "remove",
	"ping", "unping", "camera", "letterbox", "flag", "var", "add", "timer", "stop_timer", "grant", "choice",
	"mood", "sfx", "hazard", "invulnerable", "stance", "wait", "wait_said", "run", "win", "lose", "call", "reveal", "hand_over",
	"animatic"]


func info() -> Dictionary:
	return {}


func beats() -> Array:
	return []


func lines() -> Array:
	return []


## A mission may answer ["call", name, args...] actions with its own code.
func call_hook(_story: Node, _name: String, _args: Array) -> void:
	pass


## Called every director tick: a mission may keep its own counters in
## story.vars (how many arks are home, how many spinners are cut).
func watch(_story: Node) -> void:
	pass


func id() -> String:
	return info().get("id", "")


## Every problem with the mission's data: unknown line ids, tags that are
## used but never spawned, objectives never resolved, unknown points,
## misspelt condition or action names.  An empty list means it is sound.
func problems(known_lines: Dictionary) -> Array:
	var out: Array = []
	var inf := info()
	var mid: String = inf.get("id", "?")
	for key in ["id", "title", "act", "place", "brief", "points", "objectives", "start"]:
		if not inf.has(key):
			out.append("%s: info() has no %s" % [mid, key])
	var points: Dictionary = inf.get("points", {})
	var objectives: Dictionary = inf.get("objectives", {})
	var tags := {}
	for g in inf.get("start", {}).get("groups", []):
		tags[g.get("tag", "")] = true
		_check_point(out, mid, "start", g.get("at", ""), points)
	# what the player builds is tagged built_<hull> by the world
	for hull in SD2StoryUnits.ALIASES:
		tags["built_" + hull] = true
	var ids := {}
	var all_beats := beats()
	for b in all_beats:
		for a in b.get("do", []):
			if a[0] == "spawn":
				tags[a[1].get("tag", "")] = true
	var shown := {}
	var resolved := {}
	for line_id in inf.get("brief", []):
		if not known_lines.has(line_id):
			out.append("%s: briefing line %s is not written" % [mid, line_id])
	for b in all_beats:
		var bid: String = b.get("id", "")
		if bid == "":
			out.append("%s: a beat has no id" % mid)
		if ids.has(bid):
			out.append("%s: two beats are called %s" % [mid, bid])
		ids[bid] = true
	for b in all_beats:
		var bid: String = b.get("id", "")
		_check_when(out, mid, bid, b.get("when", {}), ids, tags, points, objectives)
		for a in b.get("do", []):
			var verb: String = a[0]
			if not ACTIONS.has(verb):
				out.append("%s/%s: unknown action %s" % [mid, bid, verb])
				continue
			match verb:
				"say", "say_now":
					if not known_lines.has(a[1]):
						out.append("%s/%s: line %s is not written" % [mid, bid, a[1]])
				"objective":
					shown[a[1]] = true
					if not objectives.has(a[1]):
						out.append("%s/%s: no objective %s" % [mid, bid, a[1]])
				"complete", "fail":
					resolved[a[1]] = true
					if not objectives.has(a[1]):
						out.append("%s/%s: no objective %s" % [mid, bid, a[1]])
				"spawn":
					_check_point(out, mid, bid, a[1].get("at", ""), points)
					if a[1].get("ships", {}).is_empty():
						out.append("%s/%s: spawn %s has no ships" % [mid, bid, a[1].get("tag", "?")])
				"order", "remove", "invulnerable", "stance", "hand_over":
					if not tags.has(a[1]):
						out.append("%s/%s: %s on tag %s that is never spawned" % [mid, bid, verb, a[1]])
				"ping":
					_check_point(out, mid, bid, a[2], points, tags)
				"camera":
					_check_point(out, mid, bid, a[1], points, tags)
				"run":
					if not ids.has(a[1]):
						out.append("%s/%s: runs unknown beat %s" % [mid, bid, a[1]])
				"choice":
					if not known_lines.has(a[2]):
						out.append("%s/%s: choice prompt line %s is not written" % [mid, bid, a[2]])
	for o in objectives:
		if not shown.has(o):
			out.append("%s: objective %s is never shown" % [mid, o])
		if not resolved.has(o):
			out.append("%s: objective %s is never completed or failed" % [mid, o])
	var has_win := false
	for b in all_beats:
		for a in b.get("do", []):
			if a[0] == "win":
				has_win = true
	if not has_win:
		out.append("%s: nothing ever wins the mission" % mid)
	return out


func _check_point(out: Array, mid: String, where: String, p, points: Dictionary, tags: Dictionary = {}) -> void:
	if p is Vector3:
		return
	if p is String and (points.has(p) or tags.has(p)):
		return
	out.append("%s/%s: unknown point %s" % [mid, where, str(p)])


func _check_when(out: Array, mid: String, bid: String, w: Dictionary, ids: Dictionary, tags: Dictionary, points: Dictionary, objectives: Dictionary) -> void:
	for k in w:
		if not WHEN_KEYS.has(k):
			out.append("%s/%s: unknown condition %s" % [mid, bid, k])
			continue
		var v = w[k]
		match k:
			"beat", "not_beat":
				if not ids.has(v):
					out.append("%s/%s: waits on unknown beat %s" % [mid, bid, v])
			"after":
				if not ids.has(v[0]):
					out.append("%s/%s: waits on unknown beat %s" % [mid, bid, v[0]])
			"obj_done", "obj_failed", "obj_active":
				if not objectives.has(v):
					out.append("%s/%s: waits on unknown objective %s" % [mid, bid, v])
			"dead", "captured":
				if not tags.has(v):
					out.append("%s/%s: %s on tag %s that is never spawned" % [mid, bid, k, v])
			"alive_max", "alive_min", "lost_min", "hp_below":
				if not tags.has(v[0]):
					out.append("%s/%s: %s on tag %s that is never spawned" % [mid, bid, k, v[0]])
			"near", "docked":
				if not tags.has(v[0]):
					out.append("%s/%s: near on tag %s that is never spawned" % [mid, bid, v[0]])
				_check_point(out, mid, bid, v[1], points, tags)
			"any", "all":
				for sub in v:
					_check_when(out, mid, bid, sub, ids, tags, points, objectives)
