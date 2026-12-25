## A harvestable rock (or salvage, gas...).  Mining itself belongs to the
## fleet module; core only owns the node, its amount and its save data.
class_name SD2Resource
extends Node3D

var uid := 0
var kind := "ore"
var amount := 1000.0
var max_amount := 1000.0
var radius := 10.0
var spin := Vector3.ZERO
var model: Node3D
## Module state (who is latched on, etc.); not saved.
var extra: Dictionary = {}


## Take up to `want`; returns what came out.  Frees the rock when empty.
func take(want: float) -> float:
	var got := minf(want, amount)
	amount -= got
	if model != null and max_amount > 0.0:
		var s := lerpf(0.45, 1.0, clampf(amount / max_amount, 0.0, 1.0))
		model.scale = Vector3.ONE * s
	if amount <= 0.0:
		var w := get_parent().get_parent() as SD2World
		if w != null:
			w.remove_resource(self)
	return got
