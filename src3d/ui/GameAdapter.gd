## SD2GameAdapter -- the provider that shows the real game to the
## interface.  It turns the core sim (Game, SD2World, SD2Unit, SD2Input,
## SD2Camera) and the fleet module (economy, research, extra orders) into
## the plain Dictionaries SD2UIBridge hands out, and carries the player's
## commands back the other way.
##
## Other modules add to the interface without touching this file by giving
## their module node any of these optional methods (all take the player's
## SD2Team first):
##   ui_resources(team) -> Array            extra resource chips (see SD2UIBridge)
##   ui_tech(team) -> Array                 the tech tree
##   ui_research(team) -> Dictionary        labs, active projects, queue, branches
##   ui_commands(team, units) -> Array      extra order buttons for the selection
##   ui_unit(team, unit) -> Dictionary      extra fields for a unit card (status, cargo, shield...)
##   ui_unit_type(def_id) -> Dictionary     extra fields for a ship type (desc, strong, weak...)
##   ui_objectives(team) -> Array
##   ui_command(id, args) -> bool           true = handled (research, custom orders, abilities)
class_name SD2GameAdapter
extends Node

const STANCES := ["passive", "neutral", "aggressive"]
const FORMATION_IDS := ["loose", "delta", "broad", "column", "wall", "sphere", "claw", "x"]
const FORMATION_ICONS := ["dot", "form_delta", "form_line", "form_line", "form_wall", "form_sphere", "form_claw", "form_x"]
const FORMATION_DESC := ["No formation: every ship for itself.", "A flat arrowhead. Good all-round firing arcs.", "Line abreast, for ships with side batteries.",
	"Line astern. Slips through gaps; only the lead ship fires ahead.", "A vertical wall. Every gun bears forward.", "A ball round the leader, for escorts.",
	"Horns forward to wrap round a target.", "Crossed lines. Hard to flank, hard to bomb."]
const ORDER_STATUS := {"": "Idle", "move": "Moving", "attack": "Attacking", "attack_move": "Attack-moving", "guard": "Guarding",
	"harvest": "Harvesting", "dock": "Docking", "repair": "Repairing", "patrol": "Patrolling", "build": "Building", "salvage": "Salvaging", "capture": "Capturing"}
const ORDER_ICONS := {"harvest": "harvest", "dock": "dock", "repair": "repair", "patrol": "patrol", "salvage": "salvage", "capture": "capture",
	"hyperspace": "hyperspace", "jump": "hyperspace", "scuttle": "scuttle", "retire": "retire", "launch": "launch", "cloak": "cloak", "scan": "scan", "kamikaze": "kamikaze"}
const ORDER_KEYS := {"harvest": "sd2_order_harvest", "dock": "sd2_order_dock", "repair": "sd2_order_repair", "patrol": "sd2_order_patrol",
	"hyperspace": "sd2_order_hyperspace", "jump": "sd2_order_hyperspace", "scuttle": "sd2_order_scuttle"}
## How the orders other modules register look on the command bar.
const ORDER_INFO := {
	"harvest": {"name": "Harvest", "icon": "harvest", "key": "sd2_order_harvest", "targeted": false, "ability": "harvest",
		"desc": "Mine the nearest field and haul the load home. Right click an asteroid, a wreck or a nebula to choose where."},
	"dock": {"name": "Dock", "icon": "dock", "key": "sd2_order_dock", "targeted": false, "mobile": true,
		"desc": "Fly to the nearest carrier or the Mothership for repairs. Right click a carrier to choose one."},
	"repair": {"name": "Repair", "icon": "repair", "key": "sd2_order_repair", "targeted": true, "ability": "repair",
		"desc": "Click a damaged friendly ship to mend its hull."},
	"salvage": {"name": "Salvage", "icon": "salvage", "key": "", "targeted": true, "ability": "salvage",
		"desc": "Click a crippled enemy ship. Enough salvage corvettes latched on will tow it home as yours."},
	"mines": {"name": "Lay mines", "icon": "minelayer", "key": "", "targeted": true, "ability": "mines",
		"desc": "Click a point in space to sow a minefield there."},
	"retire": {"name": "Retire", "icon": "retire", "key": "sd2_order_scuttle", "targeted": false, "mobile": true,
		"desc": "Fly home to be broken up. Part of the ship's cost comes back. Press twice to confirm."},
	"kamikaze": {"name": "Ram", "icon": "kamikaze", "key": "", "targeted": true, "mobile": true,
		"desc": "Click an enemy ship: the selected ships fly into it at full burn. They do not come back."},
	"hyperspace": {"name": "Hyperspace", "icon": "hyperspace", "key": "sd2_order_hyperspace", "targeted": true, "ability": "hyperspace",
		"desc": "Click a point to jump there. Jumps cost RU by distance and need a moment to charge."},
}
const ABILITY_INFO := {
	"self_cloak": {"name": "Cloak", "icon": "cloak", "desc": "Fade from enemy sensors. Firing drops the cloak."},
	"cloak_field": {"name": "Cloak field", "icon": "cloak", "desc": "Hide every friendly ship near this one. Drains its energy."},
	"gravwell": {"name": "Gravity well", "icon": "special", "desc": "Hold enemy strike craft in place and keep everything nearby out of hyperspace. Drains energy."},
}
## Keys SD2Input has wired in.  The HUD takes all of them through SD2Keys
## actions instead, so a rebound key does what the player chose.
const CORE_KEYS := [KEY_M, KEY_A, KEY_G, KEY_S, KEY_F, KEY_HOME, KEY_SPACE, KEY_TAB, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F9,
	KEY_BACKSPACE, KEY_P, KEY_PAUSE, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT, KEY_J]

var bridge: SD2UIBridge
var ui: SD2GameUI
var world: SD2World
var objectives: Array = []
var _type_dps := {}
var _idle_cursor := 0
var _income := {}            # smoothed RU per minute
var _last_ru := -1.0
var _last_ru_t := 0.0
var _rate := 0.0
var _saves_cache: Array = []
var _saves_at := -1000.0
var _cat := {}               # the fleet catalogue of the player's people, by ship id
var _options := {}           # builder uid -> {ship id: fleet build option}
var _options_at := {}        # builder uid -> when that was read (msec)
var _pick_mode := ""         # an order the HUD itself takes the click for ("rally")
var _catcher: Control = null


func _init(b: SD2UIBridge, w: SD2World) -> void:
	bridge = b
	world = w
	name = "SD2GameAdapter"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	Bus.notify.connect(_on_notify)
	Bus.build_refused.connect(_on_build_refused)
	Bus.build_finished.connect(_on_build_finished)
	Bus.speech.connect(_on_speech)
	Bus.objectives_changed.connect(_on_objectives)
	Bus.match_ended.connect(_on_match_ended)
	Bus.selection_changed.connect(_on_selection)
	Bus.sensors_toggled.connect(_on_sensors)
	Bus.order_issued.connect(_on_order_issued)
	Bus.build_queued.connect(_on_build_queued)
	Bus.research_started.connect(_on_research_started)
	Bus.research_finished.connect(_on_research_finished)
	Bus.group_assigned.connect(_on_group_assigned)
	var f := _fleet()
	if f != null and f.has_signal("research_changed"):
		f.connect("research_changed", _on_research_changed)


func _on_selection(units: Variant) -> void:
	bridge.emit_event("selection", {"count": units.size() if units is Array else 0})


func _on_order_issued(units: Variant, order: Variant) -> void:
	if not (units is Array) or units.is_empty() or not SD2Unit.ok(units[0]) or units[0].team_id != Game.player_team_id:
		return
	bridge.emit_event("order:" + str(order.get("type", "") if order is Dictionary else ""), {"count": units.size() if units is Array else 0})


func _on_build_queued(builder: Variant, def_id: Variant) -> void:
	_options_at.clear()
	if builder == null or not SD2Unit.ok(builder) or builder.team_id != Game.player_team_id:
		return
	bridge.emit_event("build:" + str(def_id), {})
	bridge.emit_event("build", {"type": str(def_id)})


func _on_research_started(team_id: Variant, tech_id: Variant) -> void:
	if int(team_id) != Game.player_team_id:
		return
	bridge.notify("tech")
	bridge.emit_event("research:" + str(tech_id), {})
	bridge.emit_event("research", {"id": str(tech_id)})


func _on_research_finished(team_id: Variant, tech_id: Variant) -> void:
	_cat.clear()
	_options_at.clear()
	bridge.notify("tech")
	bridge.notify("types")
	if int(team_id) == Game.player_team_id:
		bridge.emit_event("researched:" + str(tech_id), {})


func _on_research_changed(team_id: Variant) -> void:
	if int(team_id) == Game.player_team_id:
		bridge.notify("tech")


func _on_group_assigned(i: Variant, _units: Variant) -> void:
	bridge.emit_event("group", {"n": i})


func _team() -> SD2Team:
	return world.player_team() if world != null and is_instance_valid(world) else null


func _fleet() -> Node:
	return Game.modules.get("fleet")


func _modules_with(method: String) -> Array:
	var out := []
	for key in Game.modules:
		var m: Node = Game.modules[key]
		if key != "ui" and is_instance_valid(m) and m.has_method(method):
			out.append(m)
	return out


func _unit(id: Variant) -> SD2Unit:
	if world == null or id == null or not (id is int or id is float):
		return null
	var u := world.unit(int(id))
	return u if SD2Unit.ok(u) else null


func _units(ids: Array) -> Array:
	var out := []
	for id in ids:
		var u := _unit(id)
		if u != null:
			out.append(u)
	return out


static func group_n(core_index: int) -> int:
	return 0 if core_index < 0 else (10 if core_index == 0 else core_index)


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# ---------------------------------------------------------------------------
# Signals from the game

func _on_notify(text, kind, pos) -> void:
	var sev := {"bad": "danger", "warn": "warn", "good": "good"}.get(str(kind), "info") as String
	var k := "notify"
	var low := str(text).to_lower()
	if low.contains("under attack"):
		k = "under_attack"
	elif low.contains("saved"):
		k = "saved"
	elif low.contains("research"):
		k = "research_done"
	bridge.push_alert(k, str(text), sev, flat(pos) if pos is Vector3 else null)


func _on_build_refused(builder, def_id, reason) -> void:
	if builder != null and SD2Unit.ok(builder) and builder.team_id != Game.player_team_id:
		return          # the computer's yards have their own troubles
	var low := str(reason).to_lower()
	var funds := low.contains("resource") or low.contains("afford") or low.contains("ru")
	bridge.alert.emit({"kind": "no_funds" if funds else "refused", "text": "%s: %s" % [str(SD2Defs.unit(str(def_id)).get("name", def_id)), str(reason)], "severity": "warn", "pos": null, "unit": null})


func _on_build_finished(builder, unit) -> void:
	if not SD2Unit.ok(unit) or unit.team_id != Game.player_team_id:
		return
	bridge.push_alert("build_done", "%s ready" % unit.display_name(), "good", flat(unit.pos), unit.uid)
	if SD2Unit.ok(builder):
		bridge.emit_event("built:" + unit.def_id, {})


func _on_speech(speaker, text, _clip) -> void:
	bridge.say(str(speaker), str(text))


func _on_objectives(list) -> void:
	objectives = list if list is Array else []
	bridge.notify("objectives")


func _on_sensors(on) -> void:
	if ui != null and is_instance_valid(ui):
		ui.set_sensors(bool(on))
	bridge.emit_event("sensors", {"on": on})


func _on_match_ended(_winner, reason) -> void:
	if ui == null or not is_instance_valid(ui) or Game.test_mode:
		return
	# let the last explosion play before the verdict
	await get_tree().create_timer(2.2, true, false, true).timeout
	if ui != null and is_instance_valid(ui) and world != null and is_instance_valid(world):
		var won := bool(Game.last_result.get("won", false))
		ui.open_screen("end", {"victory": won, "reason": str(reason), "can_continue": won and _next_mission() != ""})


# ---------------------------------------------------------------------------
# What the interface reads

func ui_resources() -> Array:
	var t := _team()
	if t == null:
		return []
	var out := []
	var custom := false
	for m in _modules_with("ui_resources"):
		var extra: Variant = m.ui_resources(t)
		if extra is Array and not extra.is_empty():
			out.append_array(extra)
			custom = true
	var f := _fleet()
	if not custom and f != null and f.has_method("resources_info"):
		var info: Dictionary = f.resources_info(t.id)
		if not info.is_empty():
			var idle := int(info.get("collectors_idle", 0))
			var crew := "%d collectors at work" % (int(info.get("collectors", 0)) - idle)
			if int(info.get("collectors", 0)) == 0:
				crew = "No collectors. Build one at the Mothership."
			elif idle > 0:
				crew += ", %d idle" % idle
			out.append({"id": "ru", "name": "Resource units", "short": "RU", "amount": float(info.get("ru", 0.0)), "rate": float(info.get("ru_rate", 0.0)), "cap": 0, "icon": "ore",
				"color": Color(1.0, 0.78, 0.45), "warn": idle > 0 or int(info.get("collectors", 0)) == 0,
				"desc": "Refined ore, the fleet's main currency. Collectors mine asteroids and wrecks and unload at the Mothership, a carrier or a refinery ship.\n%s." % crew})
			out.append({"id": "exotics", "name": "Exotics", "short": "EX", "amount": float(info.get("exotics", 0.0)), "rate": float(info.get("exotics_rate", 0.0)), "cap": 0, "icon": "gas",
				"color": Color(0.74, 0.6, 1.0),
				"desc": "Rare matter siphoned from nebulae. Advanced hulls and most research need it."})
			custom = true
	if not custom:
		# RU per minute, measured from the bank itself so spending does not hide it
		var now := world.time
		if _last_ru < 0.0:
			_last_ru = t.ru
			_last_ru_t = now
		var mined := float(t.stats.get("mined", 0.0))
		if now - _last_ru_t >= 2.0:
			var gained: float = mined - float(_income.get("mined", mined))
			_rate = lerpf(_rate, (gained / (now - _last_ru_t) + t.income) * 60.0, 0.5)
			_income["mined"] = mined
			_last_ru_t = now
		elif not _income.has("mined"):
			_income["mined"] = mined
			_rate = t.income * 60.0
		out.append({"id": "ru", "name": "Resource units", "amount": t.ru, "rate": _rate, "cap": 0, "icon": "ore", "color": Color(1.0, 0.78, 0.45),
			"desc": "RU: refined ore, the fleet's only currency. Collectors mine asteroid fields and unload at the Mothership or a drop-off ship."})
	return out


func ui_supply() -> Dictionary:
	var t := _team()
	if t == null:
		return {"used": 0, "cap": 0, "queued": 0}
	return {"used": world.pop_of(t.id), "cap": t.pop_cap, "queued": world.queued_pop(t.id), "idle": _idle_support().size()}


## Support ships (collectors, repair craft and the like) with nothing to do.
func _idle_support() -> Array:
	if world == null:
		return []
	return world.units_of(Game.player_team_id).filter(func(u): return SD2Unit.ok(u) and u.orders.is_empty() and u.weapons.is_empty() and u.klass != "mothership" and not u.is_builder())


## The ship under the mouse in the world, for the hover card.
func ui_hover() -> Variant:
	var inp: SD2Input = Game.input
	if inp == null or not is_instance_valid(inp) or inp.blocked or inp.box_active or not SD2Unit.ok(inp.hover):
		return null
	return inp.hover.uid


## Every ship in view carries its health bar while the player holds the key.
func ui_hold_bars(on: bool) -> void:
	var over: SD2Overlay = Game.overlay
	if over != null and is_instance_valid(over):
		over.show_all_bars = on or str(SD2Settings.get_value("health_bars")) == "always"


func ui_clock() -> Dictionary:
	var mission := ""
	if world != null and world.scenario != null:
		mission = str(world.data.get("title", world.scenario.get("title") if world.scenario.get("title") != null else ""))
	return {"time": world.time if world != null else 0.0, "speed": Game.speed, "paused": Game.is_paused(), "mission": mission}


func ui_player() -> Dictionary:
	var t := _team()
	if t == null:
		return {}
	return {"name": t.name, "faction": t.race.capitalize(), "color": t.color}


func ui_selection() -> Array:
	var out := []
	if Game.input == null:
		return out
	var list: Array = Game.input.selection.filter(func(u): return SD2Unit.ok(u))
	# biggest ships first, then by type, so the cards group naturally
	list.sort_custom(func(a, b):
		var ra := int(SD2Defs.CLASS_RANK.get(a.klass, 0))
		var rb := int(SD2Defs.CLASS_RANK.get(b.klass, 0))
		if ra != rb:
			return ra > rb
		if a.def_id != b.def_id:
			return a.def_id < b.def_id
		return a.uid < b.uid)
	for u in list:
		out.append(u.uid)
	return out


func ui_units() -> Array:
	var out := []
	if world == null:
		return out
	for u in world.units_of(Game.player_team_id):
		if SD2Unit.ok(u):
			out.append(u.uid)
	return out


const TYPE_ICONS := {"mothership": "mothership", "scout": "probe", "interceptor": "interceptor", "bomber": "bomber", "bulwark": "fighter", "mote": "fighter", "lurker": "fighter",
	"gunship": "corvette", "corvette": "corvette", "repair_corvette": "repair_ship", "salvager": "transport", "minelayer": "minelayer",
	"frigate": "frigate", "flak_frigate": "frigate", "lance_frigate": "frigate", "support_frigate": "repair_ship", "aegis_frigate": "frigate", "drone_frigate": "frigate", "web_frigate": "frigate",
	"destroyer": "destroyer", "missile_destroyer": "destroyer", "carrier": "carrier", "battlecruiser": "cruiser", "dreadnought": "battleship",
	"collector": "harvester", "refinery": "refinery", "research_vessel": "research", "probe": "probe", "proximity_sensor": "sensor", "sensor_array": "sensor",
	"cloak_generator": "cloak", "gravwell_generator": "special", "gun_platform": "platform", "lance_platform": "turret", "mine": "minelayer", "drone": "fighter"}


static func icon_for(def: Dictionary) -> String:
	var id := str(def.get("id", ""))
	if TYPE_ICONS.has(id):
		return TYPE_ICONS[id]
	if SD2Icons.has(id):
		return id
	var hint := str(def.get("icon", ""))
	if SD2Icons.has(hint):
		return hint
	var role := str(def.get("role", ""))
	for probe in [id, role, str(def.get("class_name", "")).to_lower()]:
		for key in ["collector", "harvest", "refinery", "research", "repair", "support", "probe", "scout", "sensor", "mine", "carrier", "bomber", "interceptor",
				"destroyer", "cruiser", "battle", "dreadnought", "platform", "turret", "transport", "salvage", "station"]:
			if probe.contains(key):
				return SD2Icons.for_class(key)
	match str(def.get("class", "")):
		"capital": return "destroyer"
		"utility": return "repair_ship"
	return SD2Icons.for_class(str(def.get("class", "frigate")))


static func weapon_dps(def: Dictionary) -> float:
	var total := 0.0
	for w in def.get("weapons", []):
		total += float(w.get("damage", 0.0)) * float(w.get("burst", 1)) / maxf(float(w.get("cooldown", 1.0)), 0.05)
	return total


func ui_unit(id: Variant) -> Dictionary:
	var u := _unit(id)
	if u == null:
		return {}
	var rel := "own"
	if u.team_id != Game.player_team_id:
		rel = "enemy" if world.hostile(u.team_id, Game.player_team_id) else "ally"
	var order := u.order_type()
	var status: String = ORDER_STATUS.get(order, "")
	if status.is_empty():
		var h: Dictionary = SD2Orders.handlers.get(order, {})
		status = str(h.get("label", order.capitalize()))
	if order.is_empty() and not u.build_queue.is_empty():
		status = "Building"
	if order.is_empty() and SD2Unit.ok(u.target):
		status = "Engaging"
	if world.time - u.last_hit_time < 3.0:
		status = "Under attack"
	var d := {"id": u.uid, "type": u.def_id, "name": u.display_name(), "class": u.klass.capitalize(), "icon": icon_for(u.def), "klass": u.klass, "owner": u.team_id, "relation": rel,
		"hp": u.hp, "hp_max": u.max_hp, "shield": 0.0, "shield_max": 0.0, "status": status, "order": "attack" if order == "attack_move" else order,
		"group": group_n(u.group), "stance": STANCES[clampi(u.stance, 0, 2)], "formation": FORMATION_IDS[clampi(u.formation, 0, FORMATION_IDS.size() - 1)],
		"veterancy": int(u.get("rank")) if u.get("rank") != null else 0, "kills": u.kills, "cargo": {}, "cargo_max": 0, "docked": 0, "dock_max": 0,
		"building": str(u.build_queue[0].get("id", "")) if not u.build_queue.is_empty() else "", "speed": u.max_speed,
		"dps": weapon_dps(u.def) * u.damage_mult, "range": u.attack_range, "abilities": [], "pos": u.pos}
	_fleet_unit(u, d)
	var owner := u.team()
	d["portrait"] = _portrait(owner.race if owner != null else "solborn", u.def, u.def_id)
	d["owner_name"] = owner.name if owner != null else ""
	for m in _modules_with("ui_unit"):
		var extra: Variant = m.ui_unit(_team(), u)
		if extra is Dictionary:
			d.merge(extra, true)
	return d


func ui_unit_types() -> Array:
	return SD2Defs.all_ids()


func ui_unit_type(type: String) -> Dictionary:
	var def := SD2Defs.unit(type)
	if def.is_empty():
		return {}
	var strong := []
	var weak := []
	var vs := {}
	for w in def.get("weapons", []):
		for cls in w.get("vs", {}):
			vs[cls] = maxf(float(vs.get(cls, 0.0)), float(w["vs"][cls]))
	for cls in vs:
		if float(vs[cls]) >= 1.2:
			strong.append(str(cls).capitalize())
		elif float(vs[cls]) <= 0.5:
			weak.append(str(cls).capitalize())
	var armor := float(def.get("armor", 0.0))
	var d := {"id": type, "name": def.get("name", type), "klass": str(def.get("class", "")), "class": str(def.get("class", "")).capitalize(), "role": str(def.get("role", "")).capitalize(), "icon": icon_for(def),
		"desc": def.get("desc", ""), "cost": {"ru": float(def.get("cost", 0.0))} if float(def.get("cost", 0.0)) > 0.0 else {}, "time": float(def.get("build_time", 0.0)),
		"supply": int(def.get("pop", 0)), "hp": float(def.get("hp", 0.0)), "shield": 0.0, "speed": float(def.get("speed", 0.0)), "dps": weapon_dps(def),
		"range": _max_range(def), "armor": ("%d" % int(armor)) if armor > 0.0 else "", "requires": def.get("requires", []), "limit": int(def.get("limit", 0)),
		"strong": strong, "weak": weak}
	_fleet_type(type, d)
	var mine := _team()
	d["portrait"] = _portrait(str(def.get("race", mine.race if mine != null else "solborn")), def, type)
	for m in _modules_with("ui_unit_type"):
		var extra: Variant = m.ui_unit_type(type)
		if extra is Dictionary:
			d.merge(extra, true)
	return d


func _max_range(def: Dictionary) -> float:
	var r := 0.0
	for w in def.get("weapons", []):
		r = maxf(r, float(w.get("range", 0.0)))
	return r


func ui_commands() -> Array:
	if Game.input == null:
		return []
	var us: Array = Game.input.commandable()
	if us.is_empty():
		return []
	var mode: String = Game.input.mode
	var armed := false
	var builders := false
	var mobile := false
	for u in us:
		if not u.weapons.is_empty():
			armed = true
		if u.is_builder():
			builders = true
		if u.max_speed > 0.5:
			mobile = true
	var out := []
	if mobile:
		out.append({"id": "move", "name": "Move", "icon": "move", "key": "sd2_order_move", "targeted": true, "enabled": true, "active": mode == "move", "group": "orders",
			"desc": "Opens the movement disc: move the mouse for distance, hold Shift for height, click to go. Right click in space moves on the fleet's own level."})
	if armed:
		out.append({"id": "attack", "name": "Attack", "icon": "attack", "key": "sd2_order_attack", "targeted": true, "enabled": true, "active": mode == "attack_move", "group": "orders",
			"desc": "Click an enemy to attack it. Click open space to attack-move: the ships fight whatever they meet on the way. Ctrl+drag attacks everything in the box."})
	if mobile:
		out.append({"id": "guard", "name": "Guard", "icon": "guard", "key": "sd2_order_guard", "targeted": true, "enabled": true, "active": mode == "guard", "group": "orders",
			"desc": "Escort a friendly ship and engage whatever attacks it."})
	out.append({"id": "stop", "name": "Stop", "icon": "stop", "key": "sd2_order_stop", "targeted": false, "enabled": true, "active": false, "group": "orders",
		"desc": "Drop every order and come to a halt."})
	# orders other modules registered (harvest, dock, repair...)
	var seen := {"move": true, "attack": true, "attack_move": true, "guard": true, "stop": true}
	if not SD2Orders.handlers.has("hyperspace") and us.any(_can_jump):
		seen["hyperspace"] = true
		var hi: Dictionary = ORDER_INFO["hyperspace"]
		out.append({"id": "hyperspace", "name": hi["name"], "icon": hi["icon"], "key": hi["key"], "targeted": true, "enabled": true, "active": mode == "hyperspace",
			"group": "orders", "desc": hi["desc"]})
	for m in _modules_with("ui_commands"):
		var extra: Variant = m.ui_commands(_team(), us)
		if extra is Array:
			for c in extra:
				var cd: Dictionary = c.duplicate()
				var cid := str(cd.get("id", ""))
				if cid.is_empty() or seen.has(cid):
					continue
				seen[cid] = true
				if not cd.has("icon"):
					cd["icon"] = ORDER_ICONS.get(cid, "special")
				if not cd.has("key"):
					cd["key"] = ORDER_KEYS.get(cid, "")
				if not cd.has("enabled"):
					cd["enabled"] = true
				if not cd.has("active"):
					cd["active"] = mode == cid
				if not cd.has("group"):
					cd["group"] = "orders"
				out.append(cd)
	for type: String in SD2Orders.handlers:
		if seen.has(type):
			continue
		var h: Dictionary = SD2Orders.handlers[type]
		var info: Dictionary = ORDER_INFO.get(type, {})
		if (not h.has("label") and info.is_empty()) or bool(h.get("hidden", false)) or bool(info.get("hidden", false)):
			continue
		if h.has("applies") and not bool((h["applies"] as Callable).call(us)):
			continue
		var ability := str(h.get("ability", info.get("ability", "")))
		var fits := 0
		for u: SD2Unit in us:
			if not ability.is_empty() and not u.has_ability(ability):
				continue
			if h.has("valid") and not bool((h["valid"] as Callable).call(u, {"type": type})):
				continue
			if bool(info.get("mobile", false)) and u.max_speed <= 0.5:
				continue
			if type == "retire" and u.klass == "mothership":
				continue
			fits += 1
		if fits == 0:
			continue
		seen[type] = true
		out.append({"id": type, "name": str(info.get("name", h.get("label", type.capitalize()))), "icon": str(h.get("icon", info.get("icon", ORDER_ICONS.get(type, "special")))),
			"key": str(h.get("key", info.get("key", ORDER_KEYS.get(type, "")))), "targeted": bool(h.get("targeted", info.get("targeted", true))), "enabled": true,
			"active": mode == type, "group": "orders", "desc": str(h.get("desc", info.get("desc", "")))})
	# switched abilities (cloak, gravity well...) come from the fleet module
	var toggles := {}
	for u: SD2Unit in us:
		for ab: String in ABILITY_INFO:
			if u.has_ability(ab):
				var on := bool(u.extra.get("on", u.extra.get("cloaked", false)))
				toggles[ab] = bool(toggles.get(ab, false)) or on
	for ab: String in toggles:
		var ai: Dictionary = ABILITY_INFO[ab]
		out.append({"id": "ability:" + ab, "name": str(ai["name"]), "icon": str(ai["icon"]), "key": "sd2_order_special", "targeted": false, "enabled": true,
			"active": bool(toggles[ab]), "group": "orders", "desc": str(ai["desc"])})
	if builders:
		out.append({"id": "rally", "name": "Set rally point", "icon": "rally", "key": "", "targeted": true, "enabled": true, "active": _pick_mode == "rally", "group": "orders",
			"desc": "New ships fly here when they leave the yard. Alt+right click does the same."})
	if armed:
		var stance: int = us[0].stance
		var texts := ["Never fire. Evade and keep to orders.", "Return fire and hold formation.", "Chase anything in range and break formation to kill it."]
		var icons := ["stance_passive", "stance_defensive", "stance_aggressive"]
		for i in 3:
			out.append({"id": "stance:" + STANCES[i], "name": SD2Unit.STANCE_NAMES[i], "icon": icons[i], "key": "sd2_stance_" + STANCES[i], "targeted": false, "enabled": true,
				"active": stance == i, "group": "stance", "desc": texts[i]})
	if us.size() > 1 and mobile:
		var subs := []
		var cur: int = us[0].formation
		for i in SD2Formation.COUNT:
			subs.append({"id": "formation:" + FORMATION_IDS[i], "name": SD2Formation.NAMES[i], "icon": FORMATION_ICONS[i], "key": "", "targeted": false, "enabled": true,
				"active": cur == i, "desc": FORMATION_DESC[i]})
		out.append({"id": "formation", "name": "Formation: %s" % SD2Formation.NAMES[clampi(cur, 0, SD2Formation.COUNT - 1)], "icon": FORMATION_ICONS[clampi(cur, 0, FORMATION_ICONS.size() - 1)],
			"key": "", "targeted": false, "enabled": true, "active": false, "group": "stance", "sub": subs,
			"desc": "Choose how the group flies together. %s steps to the next one." % SD2Keys.hint("sd2_formation")})
	return out


func ui_producers() -> Array:
	var out := []
	if world == null:
		return out
	for u in world.units_of(Game.player_team_id):
		if not SD2Unit.ok(u) or not u.is_builder():
			continue
		var q := []
		var f := _fleet()
		var lanes := maxi(1, int(f.build_lanes(u))) if f != null and f.has_method("build_lanes") else 1
		for i in u.build_queue.size():
			var job: Dictionary = u.build_queue[i]
			var total := maxf(float(job.get("time", 1.0)), 0.01)
			# a yard with several slipways works on the first few at once
			var frac := clampf(float(job.get("progress", 0.0)) / total, 0.0, 1.0)
			q.append({"uid": i, "type": str(job.get("id", "")), "progress": frac, "active": i < lanes, "remaining": (1.0 - frac) * total / maxf(Game.build_speed(_team(), u), 0.01),
				"paused": bool(u.extra.get("build_paused", false)) and i < lanes, "count": 1})
		out.append({"id": u.uid, "name": u.display_name(), "type": u.def_id, "icon": icon_for(u.def), "options": _build_menu(u), "queue": q, "lanes": lanes,
			"queue_max": int(u.def.get("queue_max", 0)), "rally": u.rally if u.rally != Vector3.INF else null})
	return out


## What a yard offers: its menu without the other peoples' designs.
func _build_menu(u: SD2Unit) -> Array:
	var opts := _fleet_options(u)
	if opts.is_empty():
		return u.def.get("builds", [])
	var out := []
	for id: String in u.def.get("builds", []):
		var o: Dictionary = opts.get(id, {})
		if not str(o.get("reason", "")).begins_with("Not a"):
			out.append(id)
	return out


func _fleet_options(u: SD2Unit) -> Dictionary:
	var f := _fleet()
	if f == null or not f.has_method("build_options") or not SD2Unit.ok(u):
		return {}
	var now := Time.get_ticks_msec()
	if _options.has(u.uid) and now - int(_options_at.get(u.uid, -10000)) < 200:
		return _options[u.uid]
	var by_id := {}
	for o: Dictionary in f.build_options(u):
		by_id[str(o["id"])] = o
	_options[u.uid] = by_id
	_options_at[u.uid] = now
	return by_id


func ui_build_option(producer_id: Variant, type: String) -> Dictionary:
	var u := _unit(producer_id)
	var t := _team()
	var def := SD2Defs.unit(type)
	var out := {"ok": true, "reason": "", "missing": [], "count": world.count_of(Game.player_team_id, type) if world != null else 0, "limit": int(def.get("limit", 0))}
	if u == null or t == null or def.is_empty():
		out["ok"] = false
		out["reason"] = "No shipyard"
		return out
	for r in def.get("requires", []):
		if not t.has_tech(str(r)):
			out["missing"].append(str(r))
	var fo: Dictionary = _fleet_options(u).get(type, {})
	if not fo.is_empty():
		out["ok"] = bool(fo["ok"])
		out["reason"] = str(fo["reason"])
		out["count"] = int(fo.get("owned", out["count"]))
		out["limit"] = int(fo.get("limit", out["limit"]))
		out["locked"] = bool(fo.get("locked", false))
		return out
	var why := Game.build_refusal(t, type, u)
	if not why.is_empty():
		out["ok"] = false
		out["reason"] = why
	elif not out["missing"].is_empty():
		out["ok"] = false
		var names := []
		for r in out["missing"]:
			names.append(str(bridge.tech_by_id(r).get("name", str(r).capitalize())))
		out["reason"] = "Needs research: " + ", ".join(names)
	elif world.pop_of(t.id) + world.queued_pop(t.id) + int(def.get("pop", 0)) > t.pop_cap and int(def.get("pop", 0)) > 0:
		out["ok"] = false
		out["reason"] = "Not enough fleet supply"
	return out


const BRANCH_ICONS := {"strike": "fighter", "corvette": "corvette", "frigate": "frigate", "capital": "destroyer", "economy": "tech_industry",
	"sensors": "tech_sensors", "weapons": "tech_weapons", "defense": "tech_defense"}
const TECH_STATES := {"done": "done", "researching": "active", "queued": "queued", "available": "available", "locked": "locked"}


func ui_tech() -> Array:
	var t := _team()
	for m in _modules_with("ui_tech"):
		var list: Variant = m.ui_tech(t)
		if list is Array:
			return list
	var f := _fleet()
	var out := []
	if t == null or f == null or not f.has_method("research_info"):
		return out
	for row: Dictionary in f.research_info(t.id):
		var cost := {}
		if float(row.get("cost", 0.0)) > 0.0:
			cost["ru"] = float(row["cost"])
		if float(row.get("exotics", 0.0)) > 0.0:
			cost["exotics"] = float(row["exotics"])
		var reason := str(row.get("reason", ""))
		out.append({"id": row["id"], "name": row["name"], "branch": row["branch"], "tier": int(row["tier"]), "icon": BRANCH_ICONS.get(row["branch"], "science"),
			"desc": str(row.get("description", "")), "cost": cost, "time": float(row["time"]), "requires": row.get("prerequisites", []), "unlocks": row.get("unlocks", []),
			"state": TECH_STATES.get(str(row.get("state", "locked")), "locked"), "progress": float(row.get("progress", 0.0)), "time_left": float(row.get("time_left", 0.0)),
			"reason": reason, "labs": int(row.get("labs", 1)), "affordable": bool(row.get("affordable", true)), "queue_index": int(row.get("queue_index", -1))})
	return out


func ui_research() -> Dictionary:
	var t := _team()
	for m in _modules_with("ui_research"):
		var d: Variant = m.ui_research(t)
		if d is Dictionary:
			return d
	var f := _fleet()
	if t == null or f == null or not f.has_method("research_info"):
		return {"active": [], "queue": [], "slots": 0, "branches": []}
	var active := []
	var queued := []
	var seen := {}
	for row: Dictionary in f.research_info(t.id):
		seen[row["branch"]] = str(row.get("branch_name", str(row["branch"]).capitalize()))
		match str(row.get("state", "")):
			"researching":
				active.append(row["id"])
			"queued":
				queued.append([int(row.get("queue_index", 0)), row["id"]])
	queued.sort_custom(func(a, b): return a[0] < b[0])
	var branches := []
	for b: String in BRANCH_ICONS:
		if seen.has(b):
			branches.append({"id": b, "name": seen[b], "icon": BRANCH_ICONS[b]})
	for b: String in seen:
		if not BRANCH_ICONS.has(b):
			branches.append({"id": b, "name": seen[b], "icon": "science"})
	return {"active": active, "queue": queued.map(func(e): return e[1]), "slots": int(f.labs(t.id)), "branches": branches, "queue_when_short": true}


func ui_groups() -> Array:
	var out := []
	if Game.input == null:
		return out
	for i in Game.input.groups:
		var us: Array = Game.input.group_units(int(i))
		if us.is_empty():
			continue
		var hp := 0.0
		var top: SD2Unit = us[0]
		for u in us:
			hp += u.hp / maxf(u.max_hp, 1.0)
			if u.max_hp > top.max_hp:
				top = u
		out.append({"n": group_n(int(i)), "count": us.size(), "icon": icon_for(top.def), "hp": hp / us.size(), "busy": false})
	out.sort_custom(func(a, b): return a["n"] < b["n"])
	return out


func ui_contacts() -> Array:
	var out := []
	if world == null:
		return out
	var me := Game.player_team_id
	for u in world.units:
		if not SD2Unit.ok(u):
			continue
		var own: bool = u.team_id == me
		if not own and not u.seen and not Game.reveal_all:
			continue
		var rel := "own" if own else ("enemy" if world.hostile(u.team_id, me) else "ally")
		var rank := int(SD2Defs.CLASS_RANK.get(u.klass, 0))
		out.append({"id": u.uid, "pos": flat(u.pos), "kind": "capital" if rank >= 4 else "ship", "relation": rel,
			"size": 2.0 if u.klass == "mothership" else (1.3 if rank >= 4 else (1.0 if rank >= 1 else 0.75)), "selected": u.selected})
	for r in world.resources:
		if is_instance_valid(r):
			out.append({"id": 0, "pos": flat(r.position), "kind": "resource", "relation": "resource", "size": clampf(r.radius / 14.0, 0.6, 1.4), "selected": false})
	if Game.last_event_pos != Vector3.INF and false:
		out.append({"id": 0, "pos": flat(Game.last_event_pos), "kind": "ping", "relation": "enemy", "size": 1.0, "selected": false})
	return out


func ui_map() -> Dictionary:
	var foot := PackedVector2Array()
	if Game.camera != null and is_instance_valid(Game.camera) and Game.camera.is_inside_tree():
		var vp := Game.camera.get_viewport().get_visible_rect().size
		var y := Game.camera.focus.y
		var lim := world.bounds * 1.6
		for corner in [Vector2(0, 0), Vector2(vp.x, 0), vp, Vector2(0, vp.y)]:
			var p: Variant = Game.camera.plane_point(corner, y)
			if p is Vector3:
				var v := flat(p)
				if v.length() > lim:
					v = v.normalized() * lim
				foot.append(v)
		if foot.size() < 3:
			# looking past the horizon: a small box round the focus is better than nothing
			var c := flat(Game.camera.focus)
			var s := Game.camera.dist * 0.6
			foot = PackedVector2Array([c + Vector2(-s, -s), c + Vector2(s, -s), c + Vector2(s, s), c + Vector2(-s, s)])
	var yaw := Game.camera.yaw if Game.camera != null and is_instance_valid(Game.camera) else 0.0
	return {"center": Vector2.ZERO, "radius": (world.bounds if world != null else 5000.0) * 1.05, "camera": foot, "fog": not Game.reveal_all, "yaw": yaw}


## The art module's rendered picture of a ship, or null when there is none
## (the interface then draws its own glyph).
func _portrait(race: String, def: Dictionary, id: String) -> Texture2D:
	var key := race + "/" + id
	if not _portraits.has(key):
		var fx: Object = Game.modules.get("fx")
		var tex: Variant = null
		if fx != null and fx.has_method("icon_for_def") and not def.is_empty():
			# every type has its own hull and its own picture
			var with_id := def
			if not def.has("id"):
				with_id = def.duplicate()
				with_id["id"] = id
			tex = fx.icon_for_def(race, with_id)
		elif fx != null and fx.has_method("icon_for"):
			tex = fx.icon_for(race, str(def.get("model", id)), str(def.get("class", "")))
		_portraits[key] = tex if tex is Texture2D else null
	return _portraits[key]


var _portraits := {}


## A new mission comes up from black with its name; a loaded save and an
## automated run do not.
func ui_show_intro() -> bool:
	return not Game.test_mode and world != null and world.time < 1.0


## The name to show over the opening seconds.  The campaign and the
## tutorial introduce themselves, so they get the fade alone.
func ui_intro_title() -> String:
	var story: Node = Game.modules.get("story")
	if story != null and story.has_method("director") and story.director() != null:
		return ""
	if world != null and world.scenario != null and bool(world.scenario.options.get("tutorial", false)):
		return ""
	return str(ui_clock().get("mission", ""))


## First-time hints stay out of automated runs.
func ui_hints_allowed() -> bool:
	return not Game.test_mode


## Weapon reach of the selected warships as rings on the screen, for the
## "range rings" setting: [{points: PackedVector2Array, color}].  One ring
## per ship up to a dozen, longest reach first.
func ui_range_rings() -> Array:
	var out := []
	var cam: SD2Camera = Game.camera
	var inp: SD2Input = Game.input
	if cam == null or inp == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		return out
	var armed: Array = inp.selection.filter(func(u): return SD2Unit.ok(u) and u.attack_range > 1.0)
	armed.sort_custom(func(a, b): return a.attack_range > b.attack_range)
	for u in armed.slice(0, 12):
		var pts := PackedVector2Array()
		var whole := true
		for i in 49:
			var a := i * TAU / 48.0
			var p: Vector3 = u.pos + Vector3(cos(a), 0.0, sin(a)) * u.attack_range
			if cam.is_position_behind(p):
				whole = false
				break
			pts.append(cam.unproject_position(p))
		if whole:
			out.append({"points": pts, "color": SD2Settings.relation_color("own" if u.team_id == Game.player_team_id else "enemy")})
	return out


func ui_objectives() -> Array:
	for m in _modules_with("ui_objectives"):
		var list: Variant = m.ui_objectives(_team())
		if list is Array and not list.is_empty():
			return list
	var out := []
	for o in objectives:
		if o is Dictionary:
			# core modes send done/optional/warn, the story sends state and kind
			var row: Dictionary = o.duplicate()
			var state := str(row.get("state", ""))
			row["done"] = bool(row.get("done", false)) or state == "done"
			row["failed"] = bool(row.get("failed", false)) or state == "failed"
			row["optional"] = bool(row.get("optional", false)) or str(row.get("kind", "")) == "secondary"
			# a row that carries "warn" is a standing note (the hunt, the
			# holds), not a goal to tick
			row["note"] = row.has("warn")
			row["warn"] = bool(row.get("warn", false))
			out.append(row)
		else:
			out.append({"id": str(o), "text": str(o), "done": false})
	return out


func ui_world_to_screen(pos: Vector3) -> Dictionary:
	if Game.camera == null or not is_instance_valid(Game.camera):
		return {"pos": Vector2.ZERO, "visible": false}
	return {"pos": Game.camera.unproject_position(pos), "visible": not Game.camera.is_position_behind(pos)}


func ui_saves() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _saves_at < 1.0:
		return _saves_cache
	_saves_at = now
	var out := []
	for slot in Game.list_saves():
		var path: String = Game.save_path(str(slot))
		var nice := str(slot).replace("_", " ").capitalize()
		out.append({"slot": slot, "name": "Autosave" if slot == "autosave" else ("Quick save" if slot == "quick" else nice), "mission": "",
			"time": FileAccess.get_modified_time(path), "played": 0, "auto": slot == "autosave"})
	out.sort_custom(func(a, b): return int(a["time"]) > int(b["time"]))
	_saves_cache = out
	return out


func ui_stats() -> Dictionary:
	var t := _team()
	var res: Dictionary = Game.last_result
	var lines := [{"name": "Time", "value": SD2UI.clock(float(res.get("time", world.time if world != null else 0.0)))}]
	if t != null:
		lines.append({"name": "Ships built", "value": str(int(t.stats.get("built", 0)))})
		lines.append({"name": "Ships lost", "value": str(int(t.stats.get("lost", 0)))})
		lines.append({"name": "Enemy ships destroyed", "value": str(int(t.stats.get("kills", 0)))})
		lines.append({"name": "Resources mined", "value": SD2UI.amount(float(t.stats.get("mined", 0.0)))})
		lines.append({"name": "Resources spent", "value": SD2UI.amount(float(t.stats.get("spent", 0.0)))})
	var out := {"title": ui_clock().get("mission", ""), "victory": bool(res.get("won", false)), "reason": str(res.get("reason", "")), "lines": lines}
	# a won campaign mission is scored in stars by the story module
	var scored: Variant = world.scenario.get("result") if world != null and world.scenario != null else null
	if scored is Dictionary and int(scored.get("stars", 0)) > 0:
		out["stars"] = clampi(int(scored["stars"]), 0, 3)
		out["difficulty"] = _campaign_difficulty(int(scored.get("difficulty", -1)))
		if int(scored.get("bonus_of", 0)) > 0:
			lines.append({"name": "Bonus objectives", "value": "%d of %d" % [int(scored.get("bonus", 0)), int(scored["bonus_of"])]})
	return out


func _campaign_difficulty(i: int) -> String:
	var path := "res://src3d/story/Campaign.gd"
	if i < 0 or not ResourceLoader.exists(path):
		return ""
	var names: Variant = (load(path) as Script).get_script_constant_map().get("DIFFICULTIES", [])
	return str(names[i]) if names is Array and i < names.size() else ""


## Keys the 3D input has wired in.  The HUD has already acted on the ones
## the player kept; whatever is left must not reach the core's own switch.
func ui_swallow_key(ev: InputEventKey) -> bool:
	return ev.physical_keycode in CORE_KEYS


## Held camera controls from rebindable actions and the gamepad sticks.
## pan is (right, forward), all three in -1..1.
func ui_camera_move(pan: Vector2, rot: float, zoom: float, delta: float) -> void:
	var cam: SD2Camera = Game.camera
	var inp: SD2Input = Game.input
	if cam == null or not is_instance_valid(cam) or cam.locked:
		return
	# the camera polls the arrow keys itself: do not count those twice
	pan.x -= _arrow("sd2_cam_right", KEY_RIGHT) - _arrow("sd2_cam_left", KEY_LEFT)
	pan.y -= _arrow("sd2_cam_forward", KEY_UP) - _arrow("sd2_cam_back", KEY_DOWN)
	if pan.length() > 0.05:
		cam.pan(pan.x * 620.0 * delta, pan.y * 620.0 * delta)
	if absf(rot) > 0.05:
		cam.rotate_by(rot * 260.0 * delta, 0.0)
	if absf(zoom) > 0.05:
		if inp != null and inp.mode == "move":
			# with the movement disc up, the zoom control sets its height
			inp.disc_height += zoom * cam.dist * 0.7 * delta
		else:
			cam.zoom(zoom * 3.2 * delta)


func _arrow(action: String, key: Key) -> float:
	if not Input.is_physical_key_pressed(key):
		return 0.0
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	return 1.0 if SD2Keys.pressed(ev, action) else 0.0


## A click from the gamepad reticle, given to the 3D view as the mouse's
## would be: "left" selects, "right" is the smart order, "move" hovers.
func ui_pointer(kind: String, at: Vector2, shift: bool = false) -> void:
	var inp: SD2Input = Game.input
	if inp == null or not is_instance_valid(inp) or inp.blocked:
		return
	if kind == "move":
		var mv := InputEventMouseMotion.new()
		mv.position = at
		mv.global_position = at
		mv.shift_pressed = shift
		inp._unhandled_input(mv)
		return
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT if kind == "left" else MOUSE_BUTTON_RIGHT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		ev.shift_pressed = shift
		inp._unhandled_input(ev)


# ---------------------------------------------------------------------------
# What the interface asks for

func ui_command(id: String, args: Dictionary) -> void:
	for m in _modules_with("ui_command"):
		if bool(m.ui_command(id, args)):
			return
	var inp: SD2Input = Game.input
	var cam: SD2Camera = Game.camera
	match id:
		"ui_modal":
			if inp != null:
				inp.blocked = bool(args.get("on", false))
				if inp.blocked:
					inp.cancel_mode()
			if cam != null:
				cam.locked = bool(args.get("on", false))
		"pause":
			Game.set_paused(bool(args.get("on", not Game.is_paused())))
		"speed":
			Game.set_speed(float(args.get("value", 1.0)))
		"save":
			Game.save_game(str(args.get("slot", "quick")))
			_saves_at = -1000.0
		"load":
			var slot := str(args.get("slot", "quick"))
			if Game.has_save(slot):
				_leave("LOADING", func(): Game.load_game(slot))
			else:
				bridge.push_alert("notify", "No saved game in that slot", "warn")
		"restart":
			var sc := world.scenario
			var sid := sc.scenario_id if sc != null else "skirmish"
			var opts: Dictionary = sc.options.duplicate() if sc != null else {}
			_leave("RESTARTING", func(): Game.start(sid, opts))
		"continue":
			var m: Node = Game.modules.get("story")
			if _next_mission() != "":
				_leave("LAUNCHING", func(): m.play_next())
			else:
				SD2UIModule.show_menu()
		"quit_to_menu":
			SD2UIModule.show_menu()
		"quit":
			get_tree().quit()
	if world == null:
		return
	match id:
		"build":
			var b := _unit(args.get("producer"))
			if b != null:
				for n in int(args.get("count", 1)):
					var why: String = b.queue_build(str(args.get("type", "")))
					if not why.is_empty():
						break
		"build_cancel":
			var b := _unit(args.get("producer"))
			if b != null:
				var i := int(args.get("index", args.get("uid", 0)))
				if i >= 0 and i < b.build_queue.size():
					b.cancel_build(i)
		"research":
			var f := _fleet()
			if f != null and f.has_method("start_research"):
				var why: String = f.start_research(Game.player_team_id, str(args.get("id", "")))
				if not why.is_empty():
					bridge.push_alert("refused", why, "warn")
				bridge.notify("tech")
		"research_cancel":
			var f := _fleet()
			if f != null and f.has_method("cancel_research"):
				f.cancel_research(Game.player_team_id, str(args.get("id", "")))
				bridge.notify("tech")
		"research_move":
			var f := _fleet()
			var t := _team()
			if f != null and t != null and f.get("research") != null:
				var q: Array = ui_research().get("queue", [])
				var from := q.find(str(args.get("id", "")))
				if from >= 0:
					f.research.move_queued(t, from, clampi(int(args.get("to", 0)), 0, q.size() - 1))
				bridge.notify("tech")
		"build_move":
			var b := _unit(args.get("producer"))
			var f := _fleet()
			_options_at.clear()
			if b != null and f != null and f.has_method("move_build"):
				f.move_build(b, int(args.get("index", args.get("uid", 0))), int(args.get("to", 0)))
			elif b != null:
				var from := int(args.get("index", args.get("uid", 0)))
				var to := int(args.get("to", 0))
				# the job on the slip keeps its place: only waiting jobs swap
				if from > 0 and from < b.build_queue.size() and to > 0 and to < b.build_queue.size():
					var job: Dictionary = b.build_queue[from]
					b.build_queue.remove_at(from)
					b.build_queue.insert(to, job)
		"retire":
			var f := _fleet()
			var going := _units(args.get("ids", [])).filter(func(u): return u.team_id == Game.player_team_id and u.klass != "mothership")
			if f != null and f.has_method("order_retire") and SD2Orders.handlers.has("retire"):
				f.order_retire(going)
				return
			for u in going:
				if u.team_id == Game.player_team_id and u.klass != "mothership":
					var t: SD2Team = u.team()
					t.add_ru(float(u.def.get("cost", 0.0)) * 0.5 * u.hp / maxf(u.max_hp, 1.0))
					u.die(null)


	if inp == null:
		return
	match id:
		"select":
			var us := _units(args.get("ids", []))
			if bool(args.get("toggle", false)):
				for u in us:
					if inp.selection.has(u):
						inp.deselect(u)
					else:
						inp.select([u], true)
			else:
				inp.select(us, bool(args.get("add", false)))
		"select_type":
			var type := str(args.get("type", ""))
			inp.select(inp.selection.filter(func(u): return SD2Unit.ok(u) and u.def_id == type))
		"select_all":
			inp.select(world.units_of(Game.player_team_id))
		"select_army":
			inp.select_all_combat()
		"select_idle":
			var idle := _idle_support()
			if idle.is_empty():
				bridge.push_alert("notify", "No idle support ships", "info")
			else:
				_idle_cursor = (_idle_cursor + 1) % idle.size()
				inp.select([idle[_idle_cursor]])
				cam.focus_units([idle[_idle_cursor]])
		"focus":
			var u := _unit(args.get("id"))
			if u != null and cam != null:
				if cam.sensors:
					cam.set_sensors(false)
				cam.focus_units([u])
		"focus_selection":
			inp.focus_selection()
		"camera_to":
			var p: Variant = args.get("pos")
			if p is Vector2 and cam != null:
				cam.focus_on(Vector3(p.x, cam.focus.y, p.y))
		"camera_home":
			var ms := world.mothership(Game.player_team_id)
			if ms != null:
				inp.select([ms])
				cam.focus_units([ms])
		"order":
			_order(str(args.get("order", "")))
		"order_at":
			var p: Variant = args.get("pos")
			if p is Vector2 and not inp.commandable().is_empty():
				var us := inp.commandable()
				var dest := Vector3(p.x, SD2Orders.centroid(us).y, p.y)
				var queued := bool(args.get("queue", false))
				if _pick_mode == "rally":
					inp.set_rally(dest)
					_pick("")
				elif inp.mode == "attack_move":
					SD2Orders.attack_move(us, dest, queued)
				else:
					SD2Orders.move(us, dest, queued)
				inp.cancel_mode()
		"order_cancel":
			inp.cancel_mode()
			_pick("")
		"stance":
			var i := STANCES.find(str(args.get("value", "neutral")))
			if i >= 0:
				inp.set_stance(i)
		"formation":
			if str(args.get("value", "")) == "next":
				inp.cycle_formation()
			else:
				var i := FORMATION_IDS.find(str(args.get("value", "")))
				if i >= 0:
					inp.set_formation(i)
		"ability":
			var ab := str(args.get("ability", ""))
			var f := _fleet()
			var us := inp.commandable().filter(func(u): return u.has_ability(ab))
			if f != null and f.has_method("set_ability") and not us.is_empty():
				var on := false
				for u: SD2Unit in us:
					on = on or bool(u.extra.get("on", u.extra.get("cloaked", false)))
				f.set_ability(us, not on)
		"rally":
			_pick("rally")
		"group_select":
			var n := int(args.get("n", 0)) % 10
			if bool(args.get("add", false)):
				inp.select(inp.group_units(n), true)
			else:
				var us := inp.group_units(n)
				if not us.is_empty():
					inp.select(us)
		"group_set":
			inp.assign_group(int(args.get("n", 0)) % 10)
		"group_add":
			var n := int(args.get("n", 0)) % 10
			var merged: Array = inp.group_units(n)
			for u in inp.commandable():
				if not merged.has(u):
					merged.append(u)
			var keep: Array = inp.selection.duplicate()
			inp.select(merged)
			inp.assign_group(n)
			inp.select(keep)
		"sensors":
			if cam != null:
				cam.set_sensors(bool(args.get("on", not cam.sensors)))
## Orders the core has no click mode for: a clear sheet over the view
## takes the next click.  Left click chooses the point, anything else
## cancels.
func _pick(mode: String) -> void:
	_pick_mode = mode
	if _catcher != null and is_instance_valid(_catcher):
		_catcher.queue_free()
		_catcher = null
	if mode.is_empty() or ui == null or not is_instance_valid(ui):
		return
	Game.input.cancel_mode()
	_catcher = Control.new()
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_catcher.gui_input.connect(_catch)
	ui.hud.add_child(_catcher)
	ui.hud.move_child(_catcher, 0)


func _catch(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index == MOUSE_BUTTON_LEFT and Game.camera != null and Game.input != null:
		var us: Array = Game.input.commandable()
		var y := SD2Orders.centroid(us).y if not us.is_empty() else Game.camera.focus.y
		var p: Variant = Game.camera.plane_point(get_viewport().get_mouse_position(), y)
		if p is Vector3 and _pick_mode == "rally":
			Game.input.set_rally(p)
	_catcher.accept_event()
	_pick("")


func _order(order: String) -> void:
	var inp: SD2Input = Game.input
	match order:
		"move":
			inp.begin_mode("" if inp.mode == "move" else "move")
		"attack":
			inp.begin_mode("" if inp.mode == "attack_move" else "attack_move")
		"guard":
			inp.begin_mode("" if inp.mode == "guard" else "guard")
		"stop":
			inp.order_stop()
		"rally":
			_pick("" if _pick_mode == "rally" else "rally")
		"scuttle":
			for u in inp.commandable():
				if u.klass != "mothership":
					u.die(null)
		"hyperspace":
			inp.begin_mode("" if inp.mode == "hyperspace" else "hyperspace")
		"harvest":
			var miners := inp.commandable().filter(func(u): return u.has_ability("harvest"))
			if not miners.is_empty():
				SD2Orders.custom(miners, "harvest", {}, false)
		"dock":
			var f := _fleet()
			if f != null and f.has_method("order_dock"):
				f.order_dock(inp.commandable().filter(func(u): return u.klass != "mothership"), null, false)
		"retire":
			var f := _fleet()
			if f != null and f.has_method("order_retire"):
				f.order_retire(inp.commandable().filter(func(u): return u.klass != "mothership"))
		_:
			if order.begins_with("ability:"):
				ui_command("ability", {"ability": order.trim_prefix("ability:")})
				return
			var h: Dictionary = SD2Orders.handlers.get(order, {})
			if h.is_empty():
				return
			var info: Dictionary = ORDER_INFO.get(order, {})
			var ability := str(h.get("ability", info.get("ability", "")))
			if bool(h.get("targeted", info.get("targeted", true))):
				inp.begin_mode("" if inp.mode == order else order)
			else:
				var us := inp.commandable().filter(func(u): return ability.is_empty() or u.has_ability(ability))
				SD2Orders.custom(us, order, {}, false)


# ---------------------------------------------------------------------------
# The fleet module: shields, cargo, the people's own ship names and prices

## The campaign mission after this one, if this is a campaign mission.
## Loading, restarting and moving on each build a whole new world, which takes
## a moment with nothing changing on screen.  Say so first, give that two
## frames to reach the screen, then go.  The new world fades up from the same
## dark; a start that did not happen uncovers this one again.
var _leaving := false

func _leave(word: String, go: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	var was := world
	if ui != null and is_instance_valid(ui):
		ui.show_busy(word)
	await get_tree().process_frame
	await get_tree().process_frame
	go.call()
	if Game.world == was and is_inside_tree():
		_leaving = false
		if ui != null and is_instance_valid(ui):
			ui.hide_busy()


func _next_mission() -> String:
	var m: Node = Game.modules.get("story")
	if m == null or not m.has_method("director") or m.director() == null or not m.has_method("next_id"):
		return ""
	return str(m.next_id())


func _can_jump(u: SD2Unit) -> bool:
	return u.has_ability("hyperspace")


func _fleet_unit(u: SD2Unit, d: Dictionary) -> void:
	var f := _fleet()
	if f == null or not f.has_method("unit_info"):
		return
	var fi: Dictionary = f.unit_info(u)
	d["shield"] = float(fi.get("shield", 0.0))
	d["shield_max"] = float(fi.get("max_shield", 0.0))
	if d["status"] != "Under attack" or bool(fi.get("docked", false)):
		d["status"] = str(fi.get("status", d["status"]))
	var kind := str(fi.get("class_name", ""))
	if not kind.is_empty() and kind != str(d["name"]):
		d["class"] = kind
	var cap := float(fi.get("cargo_cap", 0.0))
	if cap > 0.0:
		d["cargo_max"] = cap
		var amount := float(fi.get("cargo", 0.0))
		if amount > 0.0:
			d["cargo"] = {"exotics" if str(fi.get("cargo_kind", "")) == "nebula" else "ru": amount}
	d["dock_max"] = int(fi.get("hold", 0))
	d["docked"] = int(fi.get("hold_used", 0))
	d["is_docked"] = bool(fi.get("docked", false))
	d["cloaked"] = bool(fi.get("cloaked", false))
	if float(fi.get("energy", -1.0)) >= 0.0:
		d["energy"] = float(fi["energy"])
		d["energy_max"] = maxf(float(u.def.get("energy", 100.0)), float(fi["energy"]))


func _catalogue() -> Dictionary:
	if _cat.is_empty():
		var f := _fleet()
		var t := _team()
		if f != null and t != null and f.has_method("catalogue"):
			for row: Dictionary in f.catalogue(t.id):
				_cat[str(row["id"])] = row
	return _cat


const CLASS_PLURALS := {"fighter": "Strike craft", "corvette": "Corvettes", "frigate": "Frigates", "capital": "Capital ships"}


func _fleet_type(type: String, d: Dictionary) -> void:
	var row: Dictionary = _catalogue().get(type, {})
	if row.is_empty():
		return
	d["name"] = str(row["name"])
	d["class"] = str(row.get("class_name", d["class"]))
	d["role"] = str(row.get("role", d["role"])).capitalize()
	if not str(row.get("description", "")).is_empty():
		d["desc"] = str(row["description"])
	var cost := {}
	if float(row.get("cost", 0.0)) > 0.0:
		cost["ru"] = float(row["cost"])
	if float(row.get("exotics", 0.0)) > 0.0:
		cost["exotics"] = float(row["exotics"])
	d["cost"] = cost
	d["time"] = float(row.get("build_time", d["time"]))
	d["supply"] = int(row.get("pop", d["supply"]))
	d["hp"] = float(row.get("hp", d["hp"]))
	d["shield"] = float(row.get("shield", 0.0))
	d["speed"] = float(row.get("speed", d["speed"]))
	d["range"] = float(row.get("range", d["range"]))
	d["limit"] = int(row.get("limit", d["limit"]))
	d["requires"] = row.get("requires", d["requires"])
	var dps: Dictionary = row.get("dps", {})
	var best := 0.0
	for k: String in dps:
		best = maxf(best, float(dps[k]))
	if best > 0.0:
		d["dps"] = best
		var strong := []
		var weak := []
		for k: String in CLASS_PLURALS:
			var v := float(dps.get(k, 0.0))
			if v >= best * 0.8:
				strong.append(CLASS_PLURALS[k])
			elif v <= best * 0.4:
				weak.append(CLASS_PLURALS[k])
		d["strong"] = strong if strong.size() < CLASS_PLURALS.size() else []
		d["weak"] = weak
		# a ship that barely scratches paint has no business claiming a strength
		if best < 20.0 or str(row.get("role", "")).to_lower() in ["recon", "harvest", "repair", "salvage", "support", "research", "refine"]:
			d["strong"] = []
			d["weak"] = []
