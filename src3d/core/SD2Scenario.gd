## SD2Scenario -- the rules of one match: who starts where, what happens
## over time, and when it ends.  Skirmish lives in core; story missions
## extend this in src3d/story and register with Game.register_scenario().
class_name SD2Scenario
extends Node

var scenario_id := ""
var world: SD2World
var options: Dictionary = {}


## Build the map: add teams, spawn units and resources.  New games only.
func setup(_world: SD2World) -> void:
	pass


## After a load: the world is rebuilt from the save; re-attach anything
## that is not saved (AI nodes, triggers).
func resume(_world: SD2World) -> void:
	pass


## Every sim tick.
func tick(_dt: float) -> void:
	pass


## Once a second.  Default rule: a side with no mothership and no builder
## left is beaten; the match ends when one alliance remains.
func check_end() -> void:
	var alive_groups: Dictionary = {}
	for t in world.teams:
		if t.defeated:
			continue
		var has_core := false
		for u in world.units_of(t.id):
			if u.klass == "mothership" or u.is_builder():
				has_core = true
				break
		if not has_core:
			t.defeated = true
			Bus.notify.emit("%s has been defeated" % t.name, "warn", null)
			continue
		alive_groups[t.ally_group] = t.id
	if alive_groups.size() <= 1:
		var winner := -1
		for g in alive_groups:
			winner = alive_groups[g]
		var p := world.player_team()
		var won := p != null and winner >= 0 and not world.hostile(winner, p.id)
		Game.end_match(winner, "Enemy mothership destroyed" if won else "Your mothership was lost")


func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


## Helper: a loose cloud of rocks.
func scatter_resources(center: Vector3, count: int, spread: float, amount := 1400.0) -> void:
	for i in count:
		var off := Vector3(world.rng.randf_range(-1, 1), world.rng.randf_range(-0.25, 0.25), world.rng.randf_range(-1, 1)) * spread
		world.add_resource(center + off, amount * world.rng.randf_range(0.6, 1.5), world.rng.randf_range(0.8, 2.2))


## Helper: spawn n units in a formation around a point.
func spawn_group(def_id: String, team_id: int, n: int, at: Vector3, facing: Vector3 = Vector3.FORWARD, formation := SD2Formation.DELTA) -> Array:
	var out: Array = []
	var d := SD2Defs.unit(def_id)
	if d.is_empty():
		return out
	var fake: Array = []
	for i in n:
		fake.append({"radius": float(d["radius"])})
	var s := float(d["radius"]) * 2.6 + 4.0
	for i in n:
		var row := (i + 1) / 2
		var side := -1.0 if i % 2 == 1 else 1.0
		var local := Vector3(side * row * s, 0, row * s * 0.8)
		var u := world.spawn_unit(def_id, team_id, at + SD2Formation.facing_basis(facing) * local, facing)
		if u != null:
			u.formation = formation
			out.append(u)
	return out
