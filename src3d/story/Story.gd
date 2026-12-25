## SD2Story -- the campaign director.
##
## Runs one SD2Mission: ticks its beats, tracks objectives, timers and
## choices, sends lines to SD2Comms and asks the game for everything else
## through an SD2StoryWorld.  The HUD listens to the signals; nothing here
## draws.
##
##   var story := SD2Story.new()
##   add_child(story)
##   story.begin("m01_slipway", world)      # world: an SD2StoryWorld
##
## Conditions (`when`), all of which must hold:
##   t: 12.0                 seconds since the mission began
##   after: [beat, 5.0]      seconds since that beat fired
##   beat / not_beat: id     that beat has / has not fired
##   obj_done / obj_failed / obj_active: id
##   dead: tag               the group was on the map and none is left
##   alive_max: [tag, n]     at most n of the group are left (and it was spawned)
##   alive_min: [tag, n]     at least n are on the map
##   lost_min: [tag, n]      at least n of the group have been destroyed
##   captured: tag           one of the group has been captured
##   hp_below: [tag, 0.5]    someone in the group is under that hull fraction
##   near: [tag, point, r]   one of the group is within r of the point
##   docked: [tag, point, r] the same, read as "has arrived"
##   built: [hull, n]        the player has built n of that hull this mission
##   researched: tech
##   collected: n / banked: n   resources gathered this mission / in the bank
##   event: name             the game raised that event
##   flag: [name, value] / not_flag: [name, value]   campaign flags (choices)
##   var_min: [name, n]      a mission counter
##   timer_done: id
##   said: line id           that line has finished playing
##   any: [cond, ...] / all: [cond, ...]
##
## Actions (`do`), run in order; "wait" and "wait_said" pause the rest:
##   ["say", line] ["say_now", line]      queue a line / cut in with it
##   ["objective", id] ["complete", id] ["fail", id] ["retext", id, text]
##   ["spawn", {group}] ["order", tag, [order]] ["remove", tag]
##   ["hand_over", tag, side] ["invulnerable", tag, on] ["stance", tag, name]
##   ["ping", id, point, label] ["unping", id] ["reveal", point, r, seconds]
##   ["camera", point, seconds] ["letterbox", on]
##   ["flag", name, value] ["var", name, value] ["add", name, n]
##   ["timer", id, seconds, label] ["stop_timer", id]
##   ["grant", {resources, tech}] ["hazard", kind, {params}] ["mood", name]
##   ["choice", id, prompt line, [[option, label], ...]]
##   ["sfx", name, point] ["bark", event, hull, point]
##   ["wait", seconds] ["wait_said"] ["run", beat] ["call", name, args...]
##   ["win"] ["lose", line] or ["lose", line, "why, for the end screen"]
class_name SD2Story
extends Node

signal mission_started(id: String, info: Dictionary)
signal objective_changed(id: String, state: String, text: String, kind: String)
signal timer_changed(id: String, left: float, label: String)
signal choice_offered(id: String, prompt: String, options: Array)
signal choice_made(id: String, option: String)
signal mission_ended(won: bool, id: String)
signal cinematic_changed(on: bool)
signal beat_fired(id: String)

const TICK := 0.2

var world: SD2StoryWorld = null
var comms: Node = null            # an SD2Comms; made on begin() if not given
var mission: SD2Mission = null
var info := {}
var time := 0.0
var running := false
var won := false
var over := false
var fired := {}                   # beat id -> time it fired
var objectives := {}              # id -> {text, kind, state}
var timers := {}                  # id -> {left, label, done}
var vars := {}
var flags := {}                   # campaign flags; SD2Campaign loads and saves them
var pending_choice := ""
var seen_events := {}
var _beats: Array = []
var _threads: Array = []          # beats part-way through: {beat, i, wait, said}
var _acc := 0.0
var _in_threads := false


## Start a mission by id (see SD2Campaign.MISSIONS) or from an instance.
func begin(which, w: SD2StoryWorld = null, keep_flags: Dictionary = {}) -> bool:
	mission = which if which is SD2Mission else SD2Campaign.load_mission(which)
	if mission == null:
		push_error("SD2Story: no mission %s" % str(which))
		return false
	world = w if w != null else SD2StoryWorld.new()
	if comms == null:
		comms = SD2Comms.shared(self)
	flags = keep_flags.duplicate() if not keep_flags.is_empty() else flags
	info = mission.info()
	_beats = mission.beats()
	time = 0.0
	fired = {}
	vars = {}
	timers = {}
	seen_events = {}
	_threads = []
	pending_choice = ""
	won = false
	over = false
	objectives = {}
	var defs: Dictionary = info.get("objectives", {})
	for oid in defs:
		objectives[oid] = {"text": defs[oid].get("text", oid), "kind": defs[oid].get("kind", "primary"), "state": "hidden"}
	world.setup(info)
	running = true
	mission_started.emit(info.get("id", ""), info)
	return true


func _process(delta: float) -> void:
	advance(delta)


## Move the story on.  The game calls this through _process; tests call it
## directly with their own clock.
func advance(delta: float) -> void:
	if not running or over:
		return
	if pending_choice != "":
		return                      # the world waits for the player's answer
	time += delta
	world.tick(delta)
	for tid in timers:
		var tm: Dictionary = timers[tid]
		if tm.done:
			continue
		tm.left = maxf(tm.left - delta, 0.0)
		if tm.left <= 0.0:
			tm.done = true
		timer_changed.emit(tid, tm.left, tm.label)
	_run_threads(delta)
	_acc += delta
	if _acc < TICK:
		return
	_acc = 0.0
	for e in world.pop_events():
		seen_events[e] = time
	mission.watch(self)
	for b in _beats:
		if over:
			break
		var bid: String = b.get("id", "")
		if fired.has(bid) or not b.has("when"):
			continue
		if _test(b["when"]):
			fire(bid)


## Fire a beat now, whatever its condition.
func fire(bid: String) -> void:
	for b in _beats:
		if b.get("id", "") == bid:
			if fired.has(bid) and not b.get("repeat", false):
				return
			fired[bid] = time
			beat_fired.emit(bid)
			_threads.append({"beat": b, "i": 0, "wait": 0.0, "said": false})
			if not _in_threads:
				_run_threads(0.0)
			return
	push_warning("SD2Story: no beat %s" % bid)


## Beats part-way through their actions.  A beat fired from inside
## another (["run", id]) joins the end of the list and runs in this pass.
func _run_threads(delta: float) -> void:
	_in_threads = true
	var i := 0
	while i < _threads.size():
		var th: Dictionary = _threads[i]
		if th.get("new", false):
			th.erase("new")
		elif th.wait > 0.0:
			th.wait -= delta
		if th.said and comms != null and comms.busy():
			i += 1
			continue
		th.said = false
		if th.get("show", false) and world.animatic_busy():
			i += 1
			continue
		th.erase("show")
		var acts: Array = th.beat.get("do", [])
		while th.wait <= 0.0 and not th.said and th.i < acts.size() and not over and pending_choice == "":
			var a: Array = acts[th.i]
			th.i += 1
			if a[0] == "wait":
				th.wait = float(a[1])
			elif a[0] == "wait_said":
				th.said = comms != null and comms.busy()
			elif a[0] == "animatic":
				# a storyboard in the middle of a mission (the epilogue): the
				# beat waits until it has played or been skipped
				world.animatic(str(a[1]))
				if world.animatic_busy():
					th["show"] = true
					break
			else:
				_act(a)
		if th.i >= acts.size() and th.wait <= 0.0 and not th.said:
			_threads.remove_at(i)
		else:
			i += 1
	_in_threads = false


# ------------------------------------------------------------------ conditions

func _test(w: Dictionary) -> bool:
	for k in w:
		if not _test_one(k, w[k]):
			return false
	return true


func _test_one(k: String, v) -> bool:
	match k:
		"t":
			return time >= float(v)
		"after":
			return fired.has(v[0]) and time - float(fired[v[0]]) >= float(v[1])
		"beat":
			return fired.has(v)
		"not_beat":
			return not fired.has(v)
		"obj_done":
			return objectives.has(v) and objectives[v].state == "done"
		"obj_failed":
			return objectives.has(v) and objectives[v].state == "failed"
		"obj_active":
			return objectives.has(v) and objectives[v].state == "active"
		"dead":
			return world.was_spawned(v) and world.alive(v) == 0
		"alive_max":
			return world.was_spawned(v[0]) and world.alive(v[0]) <= int(v[1])
		"alive_min":
			return world.alive(v[0]) >= int(v[1])
		"lost_min":
			return world.lost_count(v[0]) >= int(v[1])
		"captured":
			return world.captured_count(v) > 0
		"hp_below":
			return world.alive(v[0]) > 0 and world.hp_frac(v[0]) < float(v[1])
		"near", "docked":
			return world.near(v[0], v[1], float(v[2])) > 0
		"built":
			return world.built_count(v[0]) >= int(v[1])
		"researched":
			return world.researched(v)
		"collected":
			return world.collected_total() >= float(v)
		"banked":
			return world.banked() >= float(v)
		"event":
			return seen_events.has(v)
		"flag":
			return str(flags.get(v[0], "")) == str(v[1])
		"not_flag":
			return str(flags.get(v[0], "")) != str(v[1])
		"var_min":
			return float(vars.get(v[0], 0)) >= float(v[1])
		"timer_done":
			return timers.has(v) and timers[v].done
		"said":
			return comms == null or comms.was_said(v)
		"any":
			for sub in v:
				if _test(sub):
					return true
			return false
		"all":
			for sub in v:
				if not _test(sub):
					return false
			return true
	push_warning("SD2Story: unknown condition %s" % k)
	return false


# --------------------------------------------------------------------- actions

func _act(a: Array) -> void:
	match a[0]:
		"say":
			if comms != null:
				comms.say(a[1])
		"say_now":
			if comms != null:
				comms.say(a[1], true)
		"bark":
			SD2Audio.bark(a[1], a[2], world.point(a[3]) if a.size() > 3 else Vector3.ZERO)
		"objective":
			_set_objective(a[1], "active")
		"complete":
			_set_objective(a[1], "done")
		"fail":
			_set_objective(a[1], "failed")
		"retext":
			if objectives.has(a[1]):
				objectives[a[1]].text = a[2]
				_set_objective(a[1], objectives[a[1]].state)
		"spawn":
			world.spawn(a[1])
		"order":
			world.order(a[1], a[2])
		"remove":
			world.remove(a[1])
		"hand_over":
			world.hand_over(a[1], a[2])
		"invulnerable":
			world.invulnerable(a[1], a[2])
		"stance":
			world.stance(a[1], a[2])
		"ping":
			world.ping(a[1], a[2], a[3] if a.size() > 3 else "")
		"unping":
			world.unping(a[1])
		"reveal":
			world.reveal(a[1], float(a[2]), float(a[3]))
		"camera":
			world.camera(a[1], float(a[2]) if a.size() > 2 else 3.0)
		"letterbox":
			world.letterbox(a[1])
			cinematic_changed.emit(a[1])
		"flag":
			flags[a[1]] = a[2]
		"var":
			vars[a[1]] = a[2]
		"add":
			vars[a[1]] = float(vars.get(a[1], 0)) + float(a[2])
		"timer":
			timers[a[1]] = {"left": float(a[2]), "label": a[3] if a.size() > 3 else "", "done": false}
			timer_changed.emit(a[1], float(a[2]), timers[a[1]].label)
		"stop_timer":
			if timers.has(a[1]):
				timers.erase(a[1])
				timer_changed.emit(a[1], -1.0, "")
		"grant":
			world.grant(a[1])
		"hazard":
			world.hazard(a[1], a[2] if a.size() > 2 else {})
		"mood":
			world.mood(a[1])
			SD2Audio.mood(a[1])
		"choice":
			pending_choice = a[1]
			if comms != null:
				comms.say(a[2])
			choice_offered.emit(a[1], SD2Lines.text(a[2]), a[3])
		"sfx":
			SD2Audio.play_at(a[1], world.point(a[2]) if a.size() > 2 else Vector3.ZERO)
		"run":
			fire(a[1])
		"call":
			mission.call_hook(self, a[1], a.slice(2))
		"win":
			_end(true)
		"lose":
			if a.size() > 1 and comms != null:
				comms.say(a[1], true)
			if a.size() > 1:
				world.end_reason = str(a[2]) if a.size() > 2 else str(SD2Lines.LOSS_REASONS.get(a[1], ""))
			_end(false)
		_:
			push_warning("SD2Story: unknown action %s" % str(a[0]))


func _set_objective(oid: String, state: String) -> void:
	if not objectives.has(oid):
		push_warning("SD2Story: no objective %s" % oid)
		return
	var o: Dictionary = objectives[oid]
	if o.state == state and state != "active":
		return
	# an objective met before it was ever shown stays met
	if state == "active" and o.state in ["done", "failed"]:
		return
	var was: String = o.state
	o.state = state
	objective_changed.emit(oid, state, o.text, o.kind)
	if was != state:
		if state == "active":
			SD2Audio.ui("objective_new")
		elif state == "done":
			SD2Audio.ui("objective_done")
		elif state == "failed":
			SD2Audio.ui("objective_failed")


## The player's answer to a ["choice", ...].
func choose(option: String) -> void:
	if pending_choice == "":
		return
	flags[pending_choice] = option
	var cid := pending_choice
	pending_choice = ""
	choice_made.emit(cid, option)


## [bonus objectives met, bonus objectives this play-through showed]
func bonus_count() -> Array:
	var done := 0
	var of := 0
	for oid in objectives:
		var o: Dictionary = objectives[oid]
		if o.kind == "secondary" and o.state != "hidden":
			of += 1
			if o.state == "done":
				done += 1
	return [done, of]


func _end(w: bool) -> void:
	over = true
	won = w
	running = false
	if w:
		flags[info.get("id", "")] = "won"
	world.finish(w)
	SD2Audio.ui("mission_won" if w else "mission_lost")
	mission_ended.emit(w, info.get("id", ""))


## Everything a save needs (plain JSON values).
func to_dict() -> Dictionary:
	var th: Array = []
	for t in _threads:
		th.append({"beat": t.beat.get("id", ""), "i": t.i, "wait": t.wait, "said": t.said})
	return {"id": info.get("id", ""), "time": time, "fired": fired, "objectives": objectives, "timers": timers,
		"vars": vars, "flags": flags, "events": seen_events, "threads": th, "choice": pending_choice,
		"over": over, "won": won}


## Pick a saved mission back up.  begin() must have run first for the
## same mission (it lays the beats out); the world comes back by itself.
func from_dict(d: Dictionary) -> void:
	time = float(d.get("time", 0.0))
	fired = d.get("fired", {})
	for oid in d.get("objectives", {}):
		if objectives.has(oid):
			objectives[oid] = d["objectives"][oid]
	timers = d.get("timers", {})
	vars = d.get("vars", {})
	flags = d.get("flags", {})
	seen_events = d.get("events", {})
	pending_choice = d.get("choice", "")
	over = bool(d.get("over", false))
	won = bool(d.get("won", false))
	running = not over
	_threads = []
	for t in d.get("threads", []):
		for b in _beats:
			if b.get("id", "") == t["beat"]:
				_threads.append({"beat": b, "i": int(t["i"]), "wait": float(t["wait"]), "said": false})
	for oid in objectives:
		var o: Dictionary = objectives[oid]
		objective_changed.emit(oid, o.state, o.text, o.kind)


## The objectives as the HUD shows them: [{id, text, kind, state}], primary first.
func objective_list() -> Array:
	var out: Array = []
	for kind in ["primary", "secondary"]:
		for oid in objectives:
			var o: Dictionary = objectives[oid]
			if o.kind == kind and o.state != "hidden":
				out.append({"id": oid, "text": o.text, "kind": o.kind, "state": o.state})
	return out
