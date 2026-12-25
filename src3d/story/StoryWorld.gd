## SD2StoryWorld -- everything the story may ask of the game, in one place.
##
## The director (SD2Story) only ever calls these methods.  This base class
## is a complete small simulation: units are plain records with a tag, a
## side, a hull class, a place and hull points.  It is what the headless
## tests play the campaign against, and what a mission falls back on when
## it is previewed without the game.  The real game subclasses it
## (SD2StoryWorldGame) and answers the same questions from live ships.
##
## Sides: "player" (the Sovereign's fleet), "ally", "enemy", "neutral".
## A group also names its people ("solborn", "ephyri", "skethra",
## "unspun", "wreckers") so the game can pick hulls and colours.
class_name SD2StoryWorld
extends RefCounted

signal event(name: String)

var points := {}             # name -> Vector3 (story units)
var units: Array = []        # [{tag, side, people, hull, pos, hp, alive, captured}]
var spawned := {}            # tag -> true once any unit with it existed
var lost := {}               # tag -> how many of it have been destroyed
var taken := {}              # tag -> how many of it have been captured
var built := {}              # hull -> how many the player built this mission
var techs := {}              # tech id -> true
var collected := 0.0         # resources gathered this mission
var bank := 0.0
var pings := {}
var hazards := {}
var events: Array = []       # custom events since the last pop
var log: Array = []          # what the story asked for, for the tests
var cinematic := false
## why the mission was lost, in a few plain words for the end screen
var end_reason := ""
var dragged := 0


## What a save needs to bring the story's side of the world back.
func to_dict() -> Dictionary:
	return {}


func from_dict(_d: Dictionary) -> void:
	pass


## Lay out a mission: its named points and the fleets that start on the map.
func setup(info: Dictionary) -> void:
	points = info.get("points", {}).duplicate()
	var start: Dictionary = info.get("start", {})
	bank = float(start.get("resources", 0))
	for g in start.get("groups", []):
		spawn(g)


## A named point, a tagged group's centre, or a literal position.
func point(p) -> Vector3:
	if p is Vector3:
		return p
	if points.has(p):
		return points[p]
	var sum := Vector3.ZERO
	var n := 0
	for u in units:
		if u.tag == p and u.alive:
			sum += u.pos
			n += 1
	return sum / n if n > 0 else Vector3.ZERO


## Bring a group onto the map.
## {tag, side, people, ships: {hull: count}, at, spread, order, jump_in, hp}
func spawn(g: Dictionary) -> void:
	var tag: String = g.get("tag", "")
	spawned[tag] = true
	var at := point(g.get("at", Vector3.ZERO))
	var ships: Dictionary = g.get("ships", {})
	var i := 0
	for hull in ships:
		for k in int(ships[hull]):
			var off := Vector3(cos(i * 2.4), 0.15 * sin(i * 1.7), sin(i * 2.4)) * float(g.get("spread", 3.0)) * sqrt(i + 1.0) * 0.5
			units.append({"tag": tag, "side": g.get("side", "enemy"), "people": g.get("people", "skethra"),
				"hull": hull, "pos": at + off, "hp": float(g.get("hp", 1.0)), "alive": true, "captured": false,
				"order": g.get("order", [])})
			i += 1
	log.append(["spawn", tag, ships])


## Give a group an order: ["attack", tag], ["move", point], ["guard", tag],
## ["harvest"], ["dock", tag], ["hold"], ["jump", point], ["patrol", [points]].
func order(tag: String, what: Array) -> void:
	for u in units:
		if u.tag == tag and u.alive:
			u.order = what
			if what.size() > 1 and what[0] in ["move", "jump"]:
				u.pos = point(what[1])
	log.append(["order", tag, what])


## Take a group off the map without it counting as lost (it jumps away).
func remove(tag: String) -> void:
	for u in units:
		if u.tag == tag:
			u.alive = false
	log.append(["remove", tag])


## Hand a group to another side (an ally joins the player's fleet).
func hand_over(tag: String, side: String) -> void:
	for u in units:
		if u.tag == tag:
			u.side = side
	log.append(["hand_over", tag, side])


func alive(tag: String) -> int:
	var n := 0
	for u in units:
		if u.tag == tag and u.alive:
			n += 1
	return n


func was_spawned(tag: String) -> bool:
	return spawned.has(tag)


func lost_count(tag: String) -> int:
	return int(lost.get(tag, 0))


func captured_count(tag: String) -> int:
	return int(taken.get(tag, 0))


## How many of a group are of one hull (the spinner among its escorts).
func count_hull(tag: String, hull: String) -> int:
	var n := 0
	for u in units:
		if u.tag == tag and u.alive and u.hull == hull:
			n += 1
	return n


## Player ships dragged off by enemy capture craft this mission.
func captured_by_enemy() -> int:
	return dragged


## Lowest hull fraction in a group (1.0 when it has no one left).
func hp_frac(tag: String) -> float:
	var low := 1.0
	for u in units:
		if u.tag == tag and u.alive:
			low = minf(low, u.hp)
	return low


## How many of a group are within r of a point.
func near(tag: String, p, r: float) -> int:
	var c := point(p)
	var n := 0
	for u in units:
		if u.tag == tag and u.alive and u.pos.distance_to(c) <= r:
			n += 1
	return n


func built_count(hull: String) -> int:
	return int(built.get(hull, 0))


func researched(tech: String) -> bool:
	return techs.has(tech)


func collected_total() -> float:
	return collected


func banked() -> float:
	return bank


## Resources, research or ships handed to the player by the story.
func grant(what: Dictionary) -> void:
	bank += float(what.get("resources", 0))
	for t in what.get("tech", []):
		techs[t] = true
	log.append(["grant", what])


func ping(id: String, p, label: String) -> void:
	pings[id] = {"pos": point(p), "label": label}


func unping(id: String) -> void:
	pings.erase(id)


func camera(_target, _seconds: float) -> void:
	pass


func letterbox(on: bool) -> void:
	cinematic = on


func invulnerable(tag: String, on: bool) -> void:
	log.append(["invulnerable", tag, on])


func stance(tag: String, what: String) -> void:
	log.append(["stance", tag, what])


## Lift the fog over a point for a while.
func reveal(_p, _r: float, _seconds: float) -> void:
	pass


## A mission hazard the game should run: "flare" (hull burn outside
## shadow), "nebula" (sensors cut), "snare" (no jumping), "storm" ...
func hazard(kind: String, params: Dictionary) -> void:
	hazards[kind] = params
	log.append(["hazard", kind, params])


func mood(_name: String) -> void:
	pass


## Play a storyboard over the game (SD2Lines.ANIMATICS).
func animatic(id: String) -> void:
	log.append(["animatic", id])


func animatic_busy() -> bool:
	return false


func pop_events() -> Array:
	var out := events
	events = []
	return out


func finish(_won: bool) -> void:
	pass


## The game calls this each frame; the simulation has nothing to move.
func tick(_dt: float) -> void:
	pass


# ---------------------------------------------------------------- simulation
# What a player could do, for the tests and previews.

func sim_kill(tag: String, how_many: int = -1) -> void:
	for u in units:
		if how_many == 0:
			break
		if u.tag == tag and u.alive:
			u.alive = false
			lost[tag] = int(lost.get(tag, 0)) + 1
			how_many -= 1


func sim_capture(tag: String) -> void:
	for u in units:
		if u.tag == tag and u.alive:
			u.captured = true
			u.side = "player"
			taken[tag] = int(taken.get(tag, 0)) + 1


func sim_build(hull: String, n: int = 1) -> void:
	built[hull] = int(built.get(hull, 0)) + n
	spawn({"tag": "built_" + hull, "side": "player", "people": "solborn", "ships": {hull: n}, "at": point("sovereign")})


func sim_research(tech: String) -> void:
	techs[tech] = true


func sim_collect(amount: float) -> void:
	collected += amount
	bank += amount


func sim_move(tag: String, p) -> void:
	var c := point(p)
	for u in units:
		if u.tag == tag and u.alive:
			u.pos = c


func sim_damage(tag: String, to_frac: float) -> void:
	for u in units:
		if u.tag == tag and u.alive:
			u.hp = to_frac


func sim_event(name: String) -> void:
	events.append(name)
	event.emit(name)
