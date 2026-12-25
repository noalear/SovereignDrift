## Formation slots.  offsets() returns one world-space offset per unit,
## relative to the group's anchor, for a group facing `dir`.
class_name SD2Formation
extends RefCounted

enum { NONE, DELTA, BROAD, COLUMN, WALL, SPHERE, CLAW, CROSS }
const NAMES := ["Loose", "Delta", "Broad", "Column", "Wall", "Sphere", "Claw", "X"]
const COUNT := 8


## Units sorted so the biggest take the lead slots.
static func ordered(units: Array) -> Array:
	var a := units.duplicate()
	a.sort_custom(func(x, y):
		var rx: int = SD2Defs.CLASS_RANK.get(x.klass, 0)
		var ry: int = SD2Defs.CLASS_RANK.get(y.klass, 0)
		if rx != ry:
			return rx > ry
		return x.uid < y.uid)
	return a


static func spacing(units: Array) -> float:
	var r := 3.0
	for u in units:
		r = maxf(r, u.radius)
	return r * 2.6 + 4.0


## Offsets in the same order as `units` (call ordered() first if you care
## who leads).  Local frame: -Z ahead, +X right, +Y up.
static func offsets(kind: int, units: Array, dir: Vector3) -> Array:
	var n := units.size()
	var out: Array = []
	if n == 0:
		return out
	var s := spacing(units)
	var local: Array = []
	match kind:
		DELTA:
			local.append(Vector3.ZERO)
			var i := 1
			while local.size() < n:
				var row := (i + 1) / 2
				var side := -1.0 if i % 2 == 1 else 1.0
				local.append(Vector3(side * row * s, 0, row * s * 0.8))
				i += 1
		BROAD:
			for i in n:
				var k := (i + 1) / 2
				var side := -1.0 if i % 2 == 1 else 1.0
				local.append(Vector3(side * k * s, 0, 0))
		COLUMN:
			for i in n:
				local.append(Vector3(0, 0, i * s))
		WALL:
			var cols := int(ceil(sqrt(float(n))))
			for i in n:
				var cx := i % cols
				var cy := i / cols
				local.append(Vector3((cx - (cols - 1) * 0.5) * s, ((cols - 1) * 0.5 - cy) * s * 0.8, 0))
		SPHERE:
			# Fibonacci sphere
			var rad := s * maxf(1.0, sqrt(float(n)) * 0.55)
			for i in n:
				var y := 1.0 - (float(i) + 0.5) / float(n) * 2.0
				var rr := sqrt(maxf(0.0, 1.0 - y * y))
				var th := float(i) * 2.399963
				local.append(Vector3(cos(th) * rr, y, sin(th) * rr) * rad)
		CLAW:
			for i in n:
				var k := (i + 1) / 2
				var side := -1.0 if i % 2 == 1 else 1.0
				var a := float(k) / maxf(1.0, float(n) * 0.5) * 1.3
				local.append(Vector3(side * sin(a) * s * n * 0.35, 0, -(1.0 - cos(a)) * s * n * 0.35))
		CROSS:
			for i in n:
				var arm := i % 4
				var k := i / 4 + 1
				if i == 0:
					local.append(Vector3.ZERO)
					continue
				var v := Vector3(1, 1, 0)
				if arm == 1: v = Vector3(-1, 1, 0)
				elif arm == 2: v = Vector3(1, -1, 0)
				elif arm == 3: v = Vector3(-1, -1, 0)
				local.append(v * k * s * 0.7)
		_:
			# Loose: a flat-ish blob, rows of 5
			var cols2 := int(clampf(ceil(sqrt(float(n))), 1, 6))
			for i in n:
				var cx2 := i % cols2
				var cz := i / cols2
				local.append(Vector3((cx2 - (cols2 - 1) * 0.5) * s, 0, cz * s))
	var basis := facing_basis(dir)
	for v in local:
		out.append(basis * v)
	return out


static func facing_basis(dir: Vector3) -> Basis:
	var d := dir
	if d.length_squared() < 0.0001:
		d = Vector3.FORWARD
	d = d.normalized()
	var up := Vector3.UP
	if absf(d.dot(up)) > 0.98:
		up = Vector3.RIGHT
	return Basis.looking_at(d, up)
