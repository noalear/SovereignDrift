## The sound module of Sovereign Drift II (Game.modules["audio"]).
##
## Owns the sound engine (SD2Audio) and the comms channel (SD2Comms) and
## turns the game's Bus signals into sound: weapons, hits and explosions
## in 3D, engine loops on every ship, interface clicks, fleet command's
## status calls and the crews answering their orders.  Core never calls
## in here; it only emits on the Bus.
extends Node

## How often one kind of status call may repeat, seconds.
const STATUS_GAP := {"ms_attack": 14.0, "collector_attack": 20.0, "under_attack": 22.0, "lost": 5.0,
	"build": 3.0, "low_ru": 12.0, "pop_cap": 15.0, "kill": 8.0, "research": 2.0, "depleted": 20.0}

var audio: SD2Audio
var comms: SD2Comms
var world: SD2World = null
var _status_at := {}
var _last_select := -10.0
var _last_order := -10.0
var _clock := 0.0
var _story_running := false


func sd2_register() -> void:
	audio = SD2Audio.new()
	audio.name = "SD2Audio"
	add_child(audio)
	comms = SD2Comms.new()
	comms.name = "SD2Comms"
	add_child(comms)
	Bus.world_ready.connect(_on_world_ready)
	Bus.world_closing.connect(_on_world_closing)
	Bus.unit_spawned.connect(_on_unit_spawned)
	Bus.unit_destroyed.connect(_on_unit_destroyed)
	Bus.shot_fired.connect(_on_shot_fired)
	Bus.shot_hit.connect(_on_shot_hit)
	Bus.order_issued.connect(_on_order_issued)
	Bus.selection_changed.connect(_on_selection_changed)
	Bus.group_assigned.connect(_on_group_assigned)
	Bus.build_queued.connect(func(_b, _id): SD2Audio.ui("ui_queue"))
	Bus.build_cancelled.connect(func(_b, _id): SD2Audio.ui("ui_back"))
	Bus.build_finished.connect(_on_build_finished)
	Bus.build_refused.connect(_on_build_refused)
	Bus.research_started.connect(_on_research_started)
	Bus.research_finished.connect(_on_research_finished)
	Bus.resource_depleted.connect(_on_resource_depleted)
	Bus.under_attack.connect(_on_under_attack)
	Bus.unit_captured.connect(_on_unit_captured)
	Bus.unit_docked.connect(func(u, _c): _at_unit("dock_clamp", u))
	Bus.unit_launched.connect(func(u, _c): _at_unit("launch_bay", u))
	Bus.notify.connect(_on_notify)
	Bus.match_ended.connect(_on_match_ended)
	Bus.sensors_toggled.connect(func(on): SD2Audio.ui("ui_sensors_on" if on else "ui_sensors_off"))
	Bus.paused_changed.connect(func(_p): SD2Audio.ui("ui_click"))
	Bus.move_mode_changed.connect(func(on): if on: SD2Audio.ui("ui_tab"))
	# signals newer cores add; connect when they exist
	if Bus.has_signal("hyperspace_charge"):
		Bus.connect("hyperspace_charge", func(u, _dest): _at_unit("jump_charge", u))
		Bus.connect("hyperspace_out", func(u, from_pos, _dest): if not SD2Unit.ok(u) or u.seen: SD2Audio.play_at("jump_out", from_pos))
		Bus.connect("hyperspace_in", func(u, pos): if not SD2Unit.ok(u) or u.seen: SD2Audio.play_at("jump_in", pos))
		Bus.connect("hyperspace_aborted", func(u): if _mine(u): SD2Audio.ui("ui_error"))
	if Bus.has_signal("unit_promoted"):
		Bus.connect("unit_promoted", func(u, _rank): if _mine(u): SD2Audio.ui("promote"))


func _process(delta: float) -> void:
	_clock += delta


## The story says when a mission is running, so skirmish-style victory
## calls do not talk over a scripted ending.
func set_story_running(on: bool) -> void:
	_story_running = on


func _on_world_ready(w: SD2World) -> void:
	world = w
	_status_at.clear()
	comms.clear()
	audio.set_mood("calm")
	for u in w.units:
		_on_unit_spawned(u)


func _on_world_closing(_w: SD2World) -> void:
	world = null
	comms.clear()
	audio.stop_ambience()


func _mine(u) -> bool:
	return SD2Unit.ok(u) and u.team_id == Game.player_team_id


func _at_unit(sound: String, u) -> void:
	if SD2Unit.ok(u) and u.seen:
		SD2Audio.play_at(sound, u.pos)


## Rate-limited status call from fleet command.
func _status(kind: String, stem: String) -> void:
	var gap: float = STATUS_GAP.get(kind, 6.0)
	if _clock - float(_status_at.get(kind, -1000.0)) < gap:
		return
	_status_at[kind] = _clock
	comms.status(stem)


# --------------------------------------------------------------------- units

func _on_unit_spawned(u: SD2Unit) -> void:
	audio.add_engine(u, u.klass)


func _on_unit_destroyed(u: SD2Unit, _killer) -> void:
	if u == null:
		return
	var seen: bool = u.seen
	match u.klass:
		"fighter":
			if seen: SD2Audio.play_at("explode", u.pos, 0.8, 0.85)
		"corvette", "utility":
			if seen: SD2Audio.play_at("explode", u.pos, 1.2)
		"frigate", "platform":
			if seen:
				SD2Audio.play_at("bigexplode", u.pos)
				SD2Audio.play_at("debris", u.pos)
		"capital":
			if seen:
				SD2Audio.play_at("capexplode" if audio.has_sound("capexplode") or audio.silent else "bigexplode", u.pos)
				SD2Audio.play_at("debris", u.pos, 1.5)
		"mothership":
			SD2Audio.play_at("megaexplode" if audio.has_sound("megaexplode") or audio.silent else "bigexplode", u.pos)
	if u.team_id == Game.player_team_id:
		var k: String = u.klass
		if u.def_id == "collector" or u.has_ability("harvest"):
			k = "collector"
		if k != "mothership":
			_status("lost", "cmd_lost_" + k)
	elif world != null and world.hostile(u.team_id, Game.player_team_id) and seen:
		if u.klass == "capital":
			_status("kill", "cmd_kill_capital")
		elif u.klass == "mothership":
			_status("kill", "cmd_kill_mothership")


func _on_unit_captured(u, _old_team) -> void:
	_at_unit("capture_done", u)
	if _mine(u):
		_status("kill", "cmd_capture")


# -------------------------------------------------------------------- combat

## Which sample a weapon fires with, from its kind and who carries it.
func shot_sound(weapon: Dictionary, from) -> Array:
	var kind: String = weapon.get("kind", "gun")
	var klass := "fighter"
	var race := "solborn"
	if SD2Unit.ok(from):
		klass = from.klass
		var t: SD2Team = from.team()
		if t != null:
			race = t.race
	var names: Array = []
	var pitch_size := 1.0
	match kind:
		"gun":
			if race == "skethra":
				names = ["w_skethra"]
			elif race == "ephyri":
				names = ["w_ephyri"]
			match klass:
				"fighter": names += ["w_autocannon", "rapid"]
				"corvette", "utility": names += ["w_pulse", "rapid"]
				"frigate", "platform": names += ["w_kinetic", "cannon"]
				_: names += ["w_heavy", "battery"]
		"beam":
			names = (["w_ephyri"] if race == "ephyri" else []) + ["beam"]
		"ion":
			names = ["w_ion", "beam"]
			pitch_size = 1.4
		"missile":
			names = ["missile", "torpedo"]
		"flak":
			names = ["w_flak", "cannon"]
		_:
			names = ["rapid"]
	if klass in ["capital", "mothership"]:
		pitch_size *= 1.3
	return [names, pitch_size]


func _on_shot_fired(weapon, from, from_pos, _target, _target_pos) -> void:
	if SD2Unit.ok(from) and not from.seen:
		return
	var pick: Array = shot_sound(weapon, from)
	var sound := str(pick[0][0]) if audio.silent else audio.first_of(pick[0])
	if sound != "":
		SD2Audio.play_at(sound, from_pos, pick[1])


func _on_shot_hit(weapon, pos, target) -> void:
	if SD2Unit.ok(target) and not target.seen:
		return
	var kind: String = weapon.get("kind", "gun")
	if kind == "missile" or kind == "flak":
		SD2Audio.play_at("explode", pos, 0.6, 0.6)
	elif SD2Unit.ok(target) and target.klass in ["frigate", "capital", "mothership", "platform"]:
		SD2Audio.play_at("hit_armor", pos)
	else:
		SD2Audio.play_at("hit", pos)


func _on_under_attack(u, _attacker) -> void:
	if not _mine(u):
		return
	if u.klass == "mothership":
		SD2Audio.ui("ui_alert")
		if u.hp < u.max_hp * 0.3:
			_status("ms_attack", "cmd_ms_critical")
		else:
			_status("ms_attack", "cmd_ms_attack")
	elif u.def_id == "collector" or u.has_ability("harvest"):
		_status("collector_attack", "cmd_collector_attack")
	else:
		_status("under_attack", "cmd_under_attack")


# ------------------------------------------------------------ orders, interface

## The loudest voice in a group answers: the biggest hull class present.
func _lead_class(units: Array) -> String:
	var best := ""
	var rank := -1
	for u in units:
		if not _mine(u):
			continue
		var r: int = SD2Defs.CLASS_RANK.get(u.klass, 0)
		if u.klass == "platform":
			r = -1
		if r > rank:
			rank = r
			best = u.klass
	return best


func _on_selection_changed(units: Array) -> void:
	if units.is_empty():
		return
	var k := _lead_class(units)
	SD2Audio.ui("ui_select")
	if k != "" and _clock - _last_select > 2.5:
		_last_select = _clock
		comms.chatter(SD2Barks.pick(k, "select"))


func _on_order_issued(units: Array, order: Dictionary) -> void:
	var k := _lead_class(units)
	if k == "":
		return
	var type: String = order.get("type", "move")
	var event := "move"
	match type:
		"attack", "attack_move":
			event = "attack"
			SD2Audio.ui("ui_order_attack")
		"guard":
			event = "guard"
			SD2Audio.ui("ui_order")
		"stop":
			event = "stop"
			SD2Audio.ui("ui_order")
		"harvest":
			event = "harvest"
			SD2Audio.ui("ui_order")
		_:
			SD2Audio.ui("ui_order")
	if _clock - _last_order > 1.6:
		_last_order = _clock
		var id := SD2Barks.pick(k, event)
		if id == "":
			id = SD2Barks.pick(k, "move")
		comms.chatter(id)


func _on_group_assigned(_i, _units) -> void:
	SD2Audio.ui("ui_tab")


func _on_build_finished(builder, unit) -> void:
	if not _mine(unit):
		return
	SD2Audio.ui("build_done")
	if SD2Unit.ok(builder):
		SD2Audio.play_at("launch_bay", builder.pos)
	_status("build", "cmd_build_" + unit.klass)


func _on_build_refused(builder, _def_id, reason) -> void:
	if not _mine(builder):
		return
	SD2Audio.ui("ui_error")
	var r := str(reason).to_lower()
	if "resource" in r:
		_status("low_ru", "cmd_low_ru")
	elif "capacity" in r:
		_status("pop_cap", "cmd_pop_cap")


func _on_research_started(team_id, _tech) -> void:
	if team_id == Game.player_team_id:
		SD2Audio.ui("research_start")
		_status("research", "cmd_research_start")


func _on_research_finished(team_id, _tech) -> void:
	if team_id == Game.player_team_id:
		SD2Audio.ui("research_done")
		_status("research", "cmd_research_done")


func _on_resource_depleted(_res) -> void:
	_status("depleted", "cmd_depleted")


func _on_notify(_text, kind, _pos) -> void:
	match str(kind):
		"good": SD2Audio.ui("notify_good")
		"warn": SD2Audio.ui("notify_warn")
		"bad": SD2Audio.ui("ui_alert")
		_: SD2Audio.ui("notify")


func _on_match_ended(winner, _reason) -> void:
	if _story_running:
		return
	var won: bool = world != null and int(winner) >= 0 and not world.hostile(int(winner), Game.player_team_id)
	SD2Audio.ui("mission_won" if won else "mission_lost")
	comms.say("cmd_victory_%d" % (1 + randi() % 2) if won else "cmd_defeat_1", true)
