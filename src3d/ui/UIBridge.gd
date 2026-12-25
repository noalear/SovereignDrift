## SD2UIBridge -- the one door between the interface and the game.
##
## The interface never touches game nodes.  It asks this bridge for plain
## Dictionaries and Arrays, and it tells the game what the player wants by
## calling `send(id, args)`, which the game hears as the `command` signal.
##
## The game side is a "provider": any Object with some of the `ui_*`
## methods below.  Every method is optional; a missing one gives the
## empty default, so the interface can be wired up a piece at a time.
## SD2UIDemo is a complete provider with made-up data, used by the tests
## and the screenshots.  SD2GameAdapter is the provider for the real game.
##
## --- What the provider returns -------------------------------------------
## ui_resources() -> Array of {id, name, amount, rate (per minute), cap (0 = none), icon, color}
## ui_supply() -> {used, cap, queued}
## ui_clock() -> {time (s), speed (1.0 = normal), paused, mission}
## ui_player() -> {name, faction, color}
## ui_selection() -> Array of unit ids, in the order the cards should show
## ui_unit(id) -> {id, type, name, class, icon, owner, relation ("own"/"ally"/"enemy"/"neutral"),
##     hp, hp_max, shield, shield_max, energy, energy_max, status, order, group (0 = none),
##     stance, formation, squad, veterancy (0-3), kills, cargo {res: amount}, cargo_max,
##     docked (count), dock_max, building (type id being built or ""), speed, dps, range,
##     abilities [{id, name, cooldown, cooldown_max}], pos (Vector3)}
## ui_units() -> Array of ids of everything the player owns
## ui_unit_type(type) -> {id, name, class, role, icon, desc, cost {res: amount}, time (s), supply,
##     hp, shield, speed, dps, range, armor, requires [tech ids], limit (0 = none), strong [classes], weak [classes]}
## ui_unit_types() -> Array of type ids
## ui_commands() -> Array of {id, name, icon, key (action name), desc, enabled, reason, active,
##     targeted, cost {res: amount}, cooldown (0-1), group, sub [commands]} for the selection
## ui_producers() -> Array of {id, name, type, icon, options [type ids], queue [{uid, type, progress (0-1),
##     remaining (s), paused, count}], queue_max, repeat, rally}
## ui_build_option(producer_id, type) -> {ok, reason, missing [tech ids], count (owned), limit}
## ui_tech() -> Array of {id, name, branch, tier, icon, desc, cost {res: amount}, time (s),
##     requires [ids], unlocks [text], state ("locked"/"available"/"queued"/"active"/"done"), progress (0-1)}
## ui_research() -> {active [ids], queue [ids], slots, branches [{id, name, icon}]}
## ui_groups() -> Array of {n (1-10), count, icon, hp (0-1), busy}
## ui_contacts() -> Array of {pos (Vector2, map units), kind ("ship"/"capital"/"station"/"resource"/"ping"/"objective"),
##     relation, size, selected, id}
## ui_map() -> {center (Vector2), radius, camera (PackedVector2Array ground footprint), fog}
## ui_objectives() -> Array of {id, text, done, failed, optional, progress (0-1 or -1), detail}
## ui_world_to_screen(pos: Vector3) -> {pos (Vector2), visible}
## ui_saves() -> Array of {slot, name, mission, time (unix), played (s), auto}
## ui_stats() -> {title, victory, lines [{name, value}]}  for the end screen
## ui_command(id, args) -> called for every command, before the signal
##
## --- What the interface sends --------------------------------------------
## select {ids, add, toggle} | select_type {type} | select_all | select_army | select_idle {kind}
## focus {id} | focus_selection | camera_to {pos (Vector2 map)} | camera_home
## order {order, ids?} (the game asks for a target itself when the order needs one) | order_at {pos (Vector2 map), queue}
## order_cancel | stance {value} | formation {value} | ability {unit, ability}
## build {producer, type, count} | build_cancel {producer, uid} | build_move {producer, uid, to}
## build_pause {producer, on} | build_repeat {producer, on} | rally {producer}
## research {id} | research_cancel {id} | research_move {id, to}
## group_select {n, add} | group_set {n} | group_add {n}
## pause {on} | speed {value} | sensors {on} | ping {pos}
## rename {id, name} | retire {ids} | squad {ids, squad}
## save {slot, name} | load {slot} | restart | quit_to_menu | quit
## new_game {mode, ...} from the main menu (campaign, skirmish, tutorial)
class_name SD2UIBridge
extends Node

signal command(id: String, args: Dictionary)   ## the player asked for something
signal alert(data: Dictionary)                 ## {kind, text, severity ("info"/"good"/"warn"/"danger"), pos (Vector2 map), unit, voice}
signal changed(what: String)                   ## the game says a slow-changing thing changed: "tech", "types", "objectives", "saves"
signal event(id: String, data: Dictionary)     ## anything the tutorial may be waiting on (also every command, as "cmd:<id>")
signal subtitle(speaker: String, text: String, seconds: float)   ## a line of dialogue to show

var provider: Object = null
var _type_cache := {}


func _init(p: Object = null) -> void:
	provider = p
	name = "SD2UIBridge"


func set_provider(p: Object) -> void:
	provider = p
	_type_cache.clear()
	changed.emit("all")


## The interface's only way to act on the game.
func send(id: String, args: Dictionary = {}) -> void:
	if provider != null and provider.has_method("ui_command"):
		provider.call("ui_command", id, args)
	command.emit(id, args)
	event.emit("cmd:" + id, args)


## The game (or its adapter) reports something worth the player's eye.
func push_alert(kind: String, text: String, severity: String = "info", pos = null, unit = null) -> void:
	alert.emit({"kind": kind, "text": text, "severity": severity, "pos": pos, "unit": unit})
	event.emit("alert:" + kind, {"text": text})


func notify(what: String) -> void:
	if what == "types" or what == "all":
		_type_cache.clear()
	changed.emit(what)


func emit_event(id: String, data: Dictionary = {}) -> void:
	event.emit(id, data)


func say(speaker: String, text: String, seconds: float = 0.0) -> void:
	subtitle.emit(speaker, text, seconds if seconds > 0.0 else clampf(text.length() * 0.06, 2.5, 12.0))


func _ask(method: String, fallback: Variant, args: Array = []) -> Variant:
	if provider == null or not is_instance_valid(provider) or not provider.has_method(method):
		return fallback
	var out: Variant = provider.callv(method, args)
	return fallback if out == null else out


func resources() -> Array: return _ask("ui_resources", [])
func supply() -> Dictionary: return _ask("ui_supply", {"used": 0, "cap": 0, "queued": 0})
func clock() -> Dictionary: return _ask("ui_clock", {"time": 0.0, "speed": 1.0, "paused": false, "mission": ""})
func player() -> Dictionary: return _ask("ui_player", {"name": "Commander", "faction": "", "color": SD2UI.REL_OWN})
func selection() -> Array: return _ask("ui_selection", [])
func unit(id: Variant) -> Dictionary: return _ask("ui_unit", {}, [id])
func units() -> Array: return _ask("ui_units", [])
func unit_types() -> Array: return _ask("ui_unit_types", [])
func commands() -> Array: return _ask("ui_commands", [])
func producers() -> Array: return _ask("ui_producers", [])
func build_option(producer_id: Variant, type: String) -> Dictionary: return _ask("ui_build_option", {"ok": true, "reason": "", "missing": [], "count": 0, "limit": 0}, [producer_id, type])
func tech() -> Array: return _ask("ui_tech", [])
func research() -> Dictionary: return _ask("ui_research", {"active": [], "queue": [], "slots": 1, "branches": []})
func groups() -> Array: return _ask("ui_groups", [])
func contacts() -> Array: return _ask("ui_contacts", [])
func map() -> Dictionary: return _ask("ui_map", {"center": Vector2.ZERO, "radius": 1000.0, "camera": PackedVector2Array(), "fog": false})
func objectives() -> Array: return _ask("ui_objectives", [])
func range_rings() -> Array: return _ask("ui_range_rings", [])
func hover() -> Variant: return _ask("ui_hover", null)
func saves() -> Array: return _ask("ui_saves", [])
func stats() -> Dictionary: return _ask("ui_stats", {"title": "", "victory": false, "lines": []})
func world_to_screen(pos: Vector3) -> Dictionary: return _ask("ui_world_to_screen", {"pos": Vector2.ZERO, "visible": false}, [pos])


## Type data changes rarely, so it is kept until notify("types").
func unit_type(type: String) -> Dictionary:
	if _type_cache.has(type):
		return _type_cache[type]
	var d: Dictionary = _ask("ui_unit_type", {}, [type])
	if not d.is_empty():
		_type_cache[type] = d
	return d


func tech_by_id(id: String) -> Dictionary:
	for t in tech():
		if t.get("id", "") == id:
			return t
	return {}


## Can the player pay `cost` ({res: amount}) right now?  Returns the
## resource ids that fall short.
func short_of(cost: Dictionary) -> Array:
	var short := []
	var have := {}
	for r in resources():
		have[r.get("id", "")] = float(r.get("amount", 0.0))
	for k in cost:
		if float(cost[k]) > float(have.get(k, 0.0)):
			short.append(k)
	return short


func resource_info(id: String) -> Dictionary:
	for r in resources():
		if r.get("id", "") == id:
			return r
	return {"id": id, "name": id.capitalize(), "icon": id, "color": SD2UI.INK}
