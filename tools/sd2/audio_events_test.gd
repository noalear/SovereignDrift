## The sound module hears the game: shots, deaths, orders and builds on
## the Bus turn into the right sounds and the right voices.
extends SD2Test


func run() -> void:
	var mod = Game.modules.get("audio")
	check(mod != null and SD2Audio.inst != null, "the audio module is loaded")
	var a: SD2Audio = SD2Audio.inst
	for bus in ["SFX", "World", "WorldFar", "UI", "Voice", "Ambience"]:
		check(AudioServer.get_bus_index(bus) >= 0, "bus %s exists" % bus)
	# every sound the game names has a recording
	var missing := []
	for sound in SD2Audio.SPEC:
		if not a.has_sound(sound):
			missing.append(sound)
	for klass in SD2Audio.ENGINES:
		if not a.has_sound(SD2Audio.ENGINES[klass][0][0]):
			missing.append(SD2Audio.ENGINES[klass][0][0])
	for m in SD2Audio.MOODS:
		if not a.has_sound(SD2Audio.MOODS[m][0]):
			missing.append(SD2Audio.MOODS[m][0])
	for sound in ["amb_battle", "ui_select", "ui_order", "ui_order_attack", "ui_error", "ui_queue", "ui_tab", "ui_alert", "ui_sensors_on",
			"ui_sensors_off", "notify_good", "notify_warn", "objective_new", "objective_done", "objective_failed", "mission_won",
			"mission_lost", "promote", "comms_open", "build_done", "research_start", "research_done"]:
		if not a.has_sound(sound):
			missing.append(sound)
	check(missing.is_empty(), "every sound has a recording %s" % str(missing))
	check(a.bank("eng_mothership").size() == 1 and a._looped("eng_mothership").loop, "engine recordings loop")
	if Game.modules.has("fleet"):
		var unvoiced := []
		for id in SD2Defs.units:
			for wpn in SD2Defs.unit(id).get("weapons", []):
				if not mod.WEAPON_SOUNDS.has(wpn.get("id", "")):
					unvoiced.append(wpn.get("id", "?"))
		check(unvoiced.is_empty(), "every fleet weapon has its own sound %s" % str(unvoiced))
	# the interface's tutorial is voiced line for line
	var tut = load("res://src3d/ui/Tutorial.gd")
	if tut != null:
		var silent := []
		for id in tut.LINES:
			if not ResourceLoader.exists(str(tut.VOICE_DIR) + str(id) + ".ogg"):
				silent.append(id)
		check(silent.is_empty(), "every tutorial line has a voice clip (%d) %s" % [tut.LINES.size(), str(silent)])
	check(mod.comms.has_method("speak_clip") and not mod.comms.emitting, "outside speech with a clip is played")
	# the warm-up finds every recording and the command lines
	a._warm_list()
	var banks_listed := 0
	var clips_listed := 0
	for job in a._warm_todo:
		if job[0] == "bank":
			banks_listed += 1
			if not a.has_sound(job[1]):
				missing.append(job[1])
		else:
			clips_listed += 1
	check(banks_listed >= 50 and clips_listed >= 40 and missing.is_empty(), "the warm-up lists the sounds (%d) and command lines (%d)" % [banks_listed, clips_listed])
	a._warm_todo.clear()
	var w := start("sandbox")
	advance(w, 0.5)
	var me := Game.player_team_id
	var mine: Array = w.units_of(me)
	check(not mine.is_empty(), "the sandbox has player ships")
	check(a._emitters.size() >= mine.size(), "every ship has an engine voice (%d)" % a._emitters.size())
	a.log.clear()
	var u: SD2Unit = mine[0]
	Bus.shot_fired.emit({"kind": "gun"}, u, u.pos, null, u.pos + Vector3(0, 0, -100))
	Bus.shot_fired.emit({"kind": "ion"}, u, u.pos, null, u.pos)
	Bus.shot_fired.emit({"kind": "missile"}, u, u.pos, null, u.pos)
	Bus.shot_hit.emit({"kind": "gun"}, u.pos, u)
	check(_played(a, "play") >= 4, "shots and hits play world sounds")
	check(_has(a, "play", "w_ion"), "an ion cannon has its own sound")
	a.log.clear()
	SD2Orders.move([u], u.pos + Vector3(100, 0, 0))
	check(_has(a, "ui", "ui_order"), "a move order clicks")
	SD2Orders.attack_move([u], u.pos + Vector3(100, 0, 0))
	check(_has(a, "ui", "ui_order_attack"), "an attack order has its own click")
	Bus.selection_changed.emit([u])
	check(_has(a, "ui", "ui_select"), "selecting clicks")
	Bus.build_finished.emit(w.mothership(me), u)
	check(_has(a, "ui", "build_done"), "a finished build chimes")
	Bus.build_refused.emit(w.mothership(me), "frigate", "Not enough resources")
	check(_has(a, "ui", "ui_error"), "a refused build buzzes")
	a.log.clear()
	var foe: SD2Unit = null
	for t in w.teams:
		if w.hostile(t.id, me) and not w.units_of(t.id).is_empty():
			foe = w.units_of(t.id)[0]
	if foe != null:
		foe.seen = true
		foe.die(null)
		check(_played(a, "play") >= 1, "a death plays an explosion")
	# --- barks: every class and order has a voiced answer, and they rotate
	var ids := {}
	for klass in ["fighter", "corvette", "frigate", "capital", "utility", "mothership"]:
		for ev in ["select", "move", "attack", "guard", "stop"]:
			var id := SD2Barks.pick(klass, ev)
			check(id != "" and SD2Lines.has(id), "%s answers %s (%s)" % [klass, ev, id])
			ids[id] = true
	var first := SD2Barks.pick("fighter", "move")
	check(SD2Barks.pick("fighter", "move") != first, "barks do not repeat back to back")
	check(not SD2Lines.variants("cmd_ms_attack").is_empty(), "fleet command has status calls")
	var pick: Array = mod.shot_sound({"kind": "gun"}, u)
	check(not pick[0].is_empty(), "a gun resolves to samples %s" % str(pick[0]))
	# --- moods
	a.set_mood("battle")
	check(a._mood == "battle", "the ambience follows the mood")
	# --- the comms queue keeps order and drops stale chatter
	var c: SD2Comms = mod.comms
	c.clear()
	c.history.clear()
	c.say("m01_open_1")
	c.say("m01_open_2")
	c.chatter("f1_move_1")
	check(c.busy(), "comms is busy with a line queued")
	for i in 400:
		c.advance(0.1)
	check(c.history.size() >= 2 and c.history[0] == "m01_open_1" and c.history[1] == "m01_open_2", "story lines play in order")
	check(c.was_said("m01_open_2") and not c.busy(), "and finish")
	check(not c.history.has("f1_move_1"), "chatter that waited too long is dropped")


func _played(a: SD2Audio, kind: String) -> int:
	var n := 0
	for row in a.log:
		if row[0] == kind:
			n += 1
	return n


func _has(a: SD2Audio, kind: String, sound: String) -> bool:
	for row in a.log:
		if row[0] == kind and row[1] == sound:
			return true
	return false
