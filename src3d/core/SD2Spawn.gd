## Helpers for scenarios that need "an enemy force worth about this much".
class_name SD2Spawn
extends RefCounted


## Every armed, mobile warship in the catalog, cheapest first.
static func roster(max_cost := INF) -> Array:
	var out: Array = []
	for id in SD2Defs.all_ids():
		var d := SD2Defs.unit(id)
		if (d["weapons"] as Array).is_empty() or float(d["cost"]) <= 0.0 or float(d["cost"]) > max_cost:
			continue
		if d["class"] in ["mothership", "platform", "utility"] or d.get("role", "") == "recon":
			continue
		if d.get("no_spawn", false):
			continue
		out.append(d)
	out.sort_custom(func(a, b): return float(a["cost"]) < float(b["cost"]))
	return out


## Unit ids worth about `budget` RU in total, no single hull dearer than
## `max_cost`.  Favors a mix: a few big hulls, the rest escorts.
static func pick(budget: float, max_cost: float, rng: RandomNumberGenerator, limit := 60) -> Array:
	var r := roster(max_cost)
	var out: Array = []
	if r.is_empty():
		return out
	var left := budget
	# spend up to 45% on the biggest hulls the cap allows
	var big_share := budget * 0.45
	var i := r.size() - 1
	while i >= 0 and big_share > 0.0 and out.size() < limit:
		var c := float(r[i]["cost"])
		if c <= big_share and c >= max_cost * 0.4 and rng.randf() < 0.75:
			out.append(r[i]["id"])
			big_share -= c
			left -= c
		else:
			i -= 1
	var tries := 0
	var cheapest := float(r[0]["cost"])
	while left >= cheapest and out.size() < limit and tries < 400:
		tries += 1
		var d: Dictionary = r[rng.randi() % r.size()]
		var c := float(d["cost"])
		if c > left + cheapest * 0.5:
			continue
		out.append(d["id"])
		left -= c
	return out


## Spawn ids as a loose group around a point.  Returns the units.
static func group(world: SD2World, ids: Array, team_id: int, at: Vector3, facing: Vector3, spread := 240.0) -> Array:
	var out: Array = []
	for id in ids:
		var off := Vector3(world.rng.randf_range(-1, 1), world.rng.randf_range(-0.3, 0.3), world.rng.randf_range(-1, 1)) * spread
		var u := world.spawn_unit(id, team_id, at + off, facing)
		if u != null:
			out.append(u)
	return out
