## SD2FleetSupport -- support ships (stub; filled in by the next change).
class_name SD2FleetSupport
extends RefCounted

var fleet: SD2FleetModule


func _init(module: SD2FleetModule) -> void:
	fleet = module


func register() -> void:
	pass


func reset() -> void:
	pass


func on_world_ready(_w: SD2World) -> void:
	pass


func on_unit_spawned(_u: SD2Unit) -> void:
	pass


func on_unit_destroyed(_u: SD2Unit, _killer: Variant) -> void:
	pass


func tick(_w: SD2World, _dt: float) -> void:
	pass


func speed_factor(_u: SD2Unit) -> float:
	return 1.0


func docked_count(_u: SD2Unit) -> int:
	return 0


func order_dock(_units: Array, _host: SD2Unit, _stay: bool) -> void:
	pass


func set_ability(_units: Array, _on: bool) -> void:
	pass


func in_enemy_well(_pos: Vector3, _team_id: int) -> bool:
	return false
