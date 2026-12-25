## SD2StoryWorldGame -- the story's hands in the real game.
##
## Answers everything SD2StoryWorld promises from a live SD2World: spawns
## tagged groups on story sides, keeps their standing orders alive, counts
## what the player builds, researches, mines, captures and loses, runs the
## mission hazards and the scripted capture rules (salvagers lifting a
## pearl, reelers dragging a ship away), and moves the camera.
##
## Tags live in unit.extra ("story_tag", "story_hull"), so they are saved
## with the game.  Story units are 12 sim units to the story unit.
class_name SD2StoryWorldGame
extends SD2StoryWorld

const SCALE := 12.0
const ENEMY_GROUP := 100
const COLORS := {"solborn": Color(0.25, 0.6, 1.0), "ephyri": Color(0.2, 0.95, 0.6), "skethra": Color(1.0, 0.25, 0.2),
	"unspun": Color(1.0, 0.55, 0.25), "wreckers": Color(1.0, 0.8, 0.25), "none": Color(0.6, 0.6, 0.6)}
const RACES := {"solborn": "solborn", "ephyri": "ephyri", "skethra": "skethra", "unspun": "skethra", "wreckers": "pirate", "none": "pirate"}
const TEAM_NAMES := {"ally:solborn": "Solborn Yards", "ally:ephyri": "The Ephyri", "ally:unspun": "The Unspun", "ally:wreckers": "Corrigan's Wreckers",
	"enemy:skethra": "The Loom", "enemy:wreckers": "Wreckers", "enemy:ephyri": "Sentinels", "enemy:none": "Drones",
	"neutral:wreckers": "Corrigan's Wreckers", "neutral:unspun": "The Unspun", "neutral:ephyri": "Tidewrack", "neutral:skethra": "Wreckage", "neutral:none": "Derelicts"}
## Resource kinds are the fleet module's: "ore" and "wreck" pay RU,
## "nebula" pays Exotics.
const FIELDS := {"asteroid_field": ["ore", 9, 1500.0], "ice_field": ["ore", 10, 1400.0], "gas_cloud": ["nebula", 10, 1200.0],
	"debris_field": ["wreck", 7, 900.0], "derelict_field": ["wreck", 8, 1300.0]}
## A tech is also taken as known once the player owns the hull it unlocks.
## The backdrop of each mission (the fx module's sky presets).
const SKIES := {"m01_slipway": "ember", "m02_last_convoy": "azure", "m03_hammerfall": "ember", "m04_dead_reckoning": "void",
	"m05_tidewrack": "verdant", "m06_the_web": "violet", "m07_cutstrand": "void", "m08_deep_water": "verdant",
	"m09_lantern_road": "ember", "m10_brood_war": "violet", "m11_aurelia": "azure", "m12_cut_the_thread": "ember"}
const TECH_HULL := {"corvette_frames": "corvette", "salvage_clamps": "salvager", "bomber_frames": "bomber", "frigate_hulls": "frigate",
	"ion_cannons": "ion_frigate", "field_repair": "repair_corvette", "capital_hulls": "destroyer", "heavy_cruisers": "cruiser"}
## Story tech -> ids the fleet's tech tree might use for it.
const TECH_ALIASES := {
	"strike_drives": ["strike_drive", "strike_drives", "strike_engines"],
	"corvette_frames": ["corvette_chassis", "heavy_corvette", "corvette_frames"],
	"salvage_clamps": ["salvage", "salvage_clamps"],
	"deep_sensors": ["sensors_1", "sensor_array", "proximity_detection", "deep_sensors"],
	"bomber_frames": ["plasma_bombs", "bomber_frames"],
	"frigate_hulls": ["frigate_chassis", "frigate_hulls"],
	"ion_cannons": ["lance_weapons", "ion_cannons"],
	"field_repair": ["field_repair"],
	"capital_hulls": ["capital_chassis", "capital_hulls"],
	"heavy_cruisers": ["battlecruiser", "heavy_cruisers"],
}
## What a story gift of knowledge is worth in the fleet's tech tree.
const TECH_GRANTS := {"ephyri_lattice": ["shields_1"], "web_mines": ["minelaying"], "strand_cutters": ["kinetics_1", "beams_1"]}
const CARGO_SECONDS := 6.0
const PRIZE_SECONDS := 14.0
const REEL_SECONDS := 6.0

var w: SD2World = null
var scenario: Node = null
var player_id := 0
## the campaign difficulty: [damage the player's ships take, damage hostile ships take]
var damage_scale: Array = [1.0, 1.0]
var options := {}
var info := {}
var capturable := {}          # tag -> true (from the mission's `captured` conditions)
var teams := {}               # "side:people" -> team id
var tagged := {}              # tag -> Array of units
var standing := {}            # tag -> order
var mined_at_start := 0.0
var stunned: Array = []       # [[unit, seconds left]]
var _capture := {}            # target uid -> seconds of clamp time
var _reel := {}               # reeler uid -> seconds latched
var _counted := {}            # uid -> true (captures already counted)
var _tech_asked := {}         # tech -> mission time it was first asked for
var _research_events := 0
var _t_orders := 0.0
var _t_slow := 0.0
var _time := 0.0
var _removed := {}            # uids the story took off the map (not losses)
var _letterbox := false
var scenery: SD2StoryScenery = null
var _scenery_tried := false
var _cam_saved := {}
var _opening := true          # the first scripted moment sets the play camera's angle
var _animatic_on := false


func bind(world: SD2World, sc: Node, opts: Dictionary) -> void:
	w = world
	scenario = sc
	options = opts
	damage_scale = SD2Campaign.DIFFICULTY_DAMAGE[int(opts.get("difficulty", SD2Campaign.difficulty()))]
	if not Bus.unit_destroyed.is_connected(_on_destroyed):
		Bus.unit_destroyed.connect(_on_destroyed)
		Bus.build_finished.connect(_on_built)
		Bus.research_finished.connect(_on_research)
		Bus.unit_captured.connect(_on_captured)
		Bus.unit_damaged.connect(_on_damaged)


func unbind() -> void:
	if Bus.unit_destroyed.is_connected(_on_destroyed):
		Bus.unit_destroyed.disconnect(_on_destroyed)
		Bus.build_finished.disconnect(_on_built)
		Bus.research_finished.disconnect(_on_research)
		Bus.unit_captured.disconnect(_on_captured)
		Bus.unit_damaged.disconnect(_on_damaged)


# ------------------------------------------------------------------- set-up

func setup(mission_info: Dictionary) -> void:
	info = mission_info
	points = {}
	var pts: Dictionary = info.get("points", {})
	for k in pts:
		points[k] = pts[k] * SCALE
	var start: Dictionary = info.get("start", {})
	w.bounds = 5600.0
	w.data["sky"] = str(info.get("sky", SKIES.get(str(info.get("id", "")), "void")))
	# the story draws its own worlds; the sky keeps its nebula and stars
	if not SD2StoryScenery.bodies_for(str(info.get("id", ""))).is_empty():
		w.data["sky_bodies"] = false
	var ru := float(start.get("resources", 0))
	var carried: Array = options.get("fleet", [])
	if not carried.is_empty():
		ru = clampf(float(options.get("ru", ru)), ru, ru * 2.5 + 500.0)
	var p := w.add_team("Sovereign Fleet", "solborn", COLORS["solborn"], {"is_player": true, "ru": ru, "income": 0.0})
	player_id = p.id
	Game.player_team_id = p.id
	teams["player:solborn"] = p.id
	for g in start.get("groups", []):
		if g.get("tag", "") == "fleet" and not carried.is_empty() and bool(start.get("carry_fleet", false)):
			_spawn_carried(g, carried)
		else:
			spawn(g)
	_ensure_buildable()
	_starting_research(p, options.get("research", []))
	if float(options.get("exotics", 0.0)) > 0.0:
		_add_exotics(p, float(options["exotics"]))
	mined_at_start = _mined()
	var ms := w.mothership(player_id)
	if ms != null:
		ms.rally = ms.pos + Vector3(0, 0, -340)


## The player's fleet from the mission before, topped up to half of what
## this mission would have given and trimmed to twice that.
func _spawn_carried(g: Dictionary, carried: Array) -> void:
	var defaults: Dictionary = g.get("ships", {})
	var have := {}
	var keep: Array = []
	var cap := {}
	for hull in defaults:
		cap[SD2StoryUnits.resolve(hull)] = int(defaults[hull]) * 2 + 6
	carried.sort_custom(func(a, b): return int(a.get("rank", 0)) > int(b.get("rank", 0)))
	for item in carried:
		var def_id := str(item.get("def", ""))
		if not SD2Defs.has_unit(def_id) or SD2Defs.unit(def_id).get("class", "") == "mothership" or SD2StoryUnits.is_story_def(def_id):
			continue
		if int(have.get(def_id, 0)) >= int(cap.get(def_id, 8)):
			continue
		have[def_id] = int(have.get(def_id, 0)) + 1
		var it: Dictionary = item.duplicate(true)
		it["hp"] = maxf(float(it.get("hp", 1.0)), 0.6)       # patched up in the drift
		it["extra"] = {}
		keep.append(it)
	for hull in defaults:
		var def_id := SD2StoryUnits.resolve(hull)
		var need: int = ceili(int(defaults[hull]) * 0.5) - int(have.get(def_id, 0))
		for i in maxi(need, 0):
			keep.append({"def": def_id, "hp": 1.0})
	var at := point(g.get("at", Vector3.ZERO)) + Vector3(0, 0, -260)
	var us: Array = w.spawn_fleet(keep, player_id, at, Vector3.FORWARD)
	spawned["fleet"] = true
	for u in us:
		_tag(u, "fleet", _hull_of(u.def_id))


## The research the fleet starts a mission with: everything carried from
## the mission before, plus whatever the ships it was given need (a fleet
## that has frigates knows how to build frigates).
func _starting_research(team: SD2Team, carried: Array) -> void:
	var want := {}
	for id in carried:
		want[str(id)] = true
	for u in w.units_of(team.id):
		for tid in SD2Defs.unit(u.def_id).get("requires", []):
			want[str(tid)] = true
	# what the missions before this one asked the labs for
	var here := str(info.get("id", ""))
	for mid in SD2Campaign.order():
		if mid == here:
			break
		var m := SD2Campaign.load_mission(mid)
		if m != null:
			for tech in _asked_research(m):
				want[_fleet_tech(tech)] = true
	for id in want.keys():
		_with_prereqs(str(id), want)
	for id in want:
		_grant_tech(team, id, false)
	# enough Exotics in the hold for the research this mission asks for
	if scenario != null and scenario.get("mission") != null:
		var need := 0.0
		var seen := want.duplicate()
		for tech in _asked_research(scenario.mission):
			var chain := {}
			_with_prereqs(_fleet_tech(tech), chain)
			chain[_fleet_tech(tech)] = true
			for id in chain:
				if not seen.has(id):
					seen[id] = true
					need += _tech_exotics(str(id))
		if need > 0.0:
			_add_exotics(team, need * 1.15)


func _asked_research(m: SD2Mission) -> Array:
	var out := {}
	for b in m.beats():
		_collect_research(b.get("when", {}), out)
	return out.keys()


func _collect_research(cond: Dictionary, out: Dictionary) -> void:
	for k in cond:
		if k == "researched":
			out[str(cond[k])] = true
		elif k == "any" or k == "all":
			for sub in cond[k]:
				_collect_research(sub, out)


## The fleet tech tree's id for a story research name.
func _fleet_tech(tech: String) -> String:
	var known := _tech_table()
	for cand in TECH_ALIASES.get(tech, [tech]):
		if known.has(cand):
			return cand
	return tech


func _tech_table() -> Dictionary:
	var fleet = Game.modules.get("fleet")
	if fleet == null:
		return {}
	var script = load("res://src3d/fleet/FleetTech.gd")
	return script.TECHS if script != null else {}


func _with_prereqs(id: String, into: Dictionary) -> void:
	var row: Dictionary = _tech_table().get(id, {})
	for r in row.get("req", []):
		if not into.has(r):
			into[str(r)] = true
			_with_prereqs(str(r), into)


func _tech_exotics(id: String) -> float:
	var cost: Array = _tech_table().get(id, {}).get("cost", [0, 0])
	return float(cost[1]) if cost.size() > 1 else 0.0


func _grant_tech(team: SD2Team, id: String, announce: bool) -> void:
	if team.research.has(id):
		return
	var fleet = Game.modules.get("fleet")
	if fleet != null and fleet.get("research") != null and fleet.research.has_method("grant"):
		fleet.research.grant(team, id, announce)
	else:
		team.research[id] = true
		if announce:
			Bus.research_finished.emit(team.id, id)


func _add_exotics(team: SD2Team, amount: float) -> void:
	var fleet = Game.modules.get("fleet")
	if fleet != null and fleet.get("economy") != null and fleet.economy.has_method("add_exotics"):
		fleet.economy.add_exotics(team, amount)


func exotics() -> float:
	var fleet = Game.modules.get("fleet")
	if fleet != null and fleet.has_method("exotics"):
		return fleet.exotics(w.team(player_id))
	return 0.0


## Everything the player has mined: RU and Exotics together.
func _mined() -> float:
	var t := w.team(player_id)
	var x := 0.0
	var st = t.data.get("fleet")
	if st is Dictionary:
		x = float(st.get("mined_exotics", 0.0))
	return float(t.stats.get("mined", 0.0)) + x


func _hull_of(def_id: String) -> String:
	if SD2StoryUnits.COUNTS_AS.has(def_id):
		return SD2StoryUnits.COUNTS_AS[def_id]
	for hull in SD2StoryUnits.ALIASES:
		if SD2StoryUnits.resolve(hull) == def_id:
			return hull
	return def_id.trim_prefix("story_")


## Every hull a mission asks the player to build must be on the
## Sovereign's build list, whatever catalog is loaded.
func _ensure_buildable() -> void:
	var need := {}
	if scenario != null and scenario.get("mission") != null:
		for b in scenario.mission.beats():
			_collect(b.get("when", {}), need)
	var ms := w.mothership(player_id)
	if ms == null:
		return
	var builds: Array = ms.def.get("builds", [])
	for hull in need:
		var def_id := SD2StoryUnits.resolve(hull)
		if not builds.has(def_id):
			builds.append(def_id)


func _collect(cond: Dictionary, need: Dictionary) -> void:
	for k in cond:
		if k == "built":
			need[cond[k][0]] = true
		elif k == "captured":
			capturable[cond[k]] = true
		elif k == "any" or k == "all":
			for sub in cond[k]:
				_collect(sub, need)


func _team_for(side: String, people: String) -> int:
	if side == "player":
		return player_id
	var key := side + ":" + people
	if teams.has(key):
		return teams[key]
	var group := ENEMY_GROUP if side == "enemy" else w.team(player_id).ally_group
	var t := w.add_team(TEAM_NAMES.get(key, people.capitalize()), RACES.get(people, "pirate"), COLORS.get(people, Color.GRAY),
		{"ally_group": group, "ru": 0.0})
	t.data["story_side"] = side
	teams[key] = t.id
	return t.id


func _tag(u: SD2Unit, tag: String, hull: String) -> void:
	u.extra["story_tag"] = tag
	u.extra["story_hull"] = hull
	if not tagged.has(tag):
		tagged[tag] = []
	tagged[tag].append(u)


func group(tag: String) -> Array:
	var out: Array = []
	if tagged.has(tag):
		for u in tagged[tag]:
			if SD2Unit.ok(u) and u.alive:
				out.append(u)
		tagged[tag] = out
	return out


# ---------------------------------------------------------------- the world

func point(p) -> Vector3:
	if p is Vector3:
		return p * SCALE
	if points.has(p):
		return points[p]
	var us := group(p)
	if us.is_empty():
		return Vector3.ZERO
	return SD2Orders.centroid(us)


func spawn(g: Dictionary) -> void:
	var tag: String = g.get("tag", "")
	spawned[tag] = true
	var side: String = g.get("side", "enemy")
	var people: String = g.get("people", "skethra")
	var at := point(g.get("at", Vector3.ZERO))
	var spread := float(g.get("spread", 3.0)) * SCALE
	var ships: Dictionary = g.get("ships", {})
	var team_id := _team_for(side, people)
	var facing := Vector3.FORWARD
	var ms := w.mothership(player_id)
	if side == "enemy" and ms != null and at.distance_to(ms.pos) > 1.0:
		facing = (ms.pos - at).normalized()
	var made: Array = []
	var i := 0
	for hull in ships:
		if FIELDS.has(hull):
			_field(hull, int(ships[hull]), at, spread)
			continue
		var def_id := SD2StoryUnits.resolve(hull)
		for k in int(ships[hull]):
			var r := 0.0 if i == 0 else spread * sqrt(float(i)) * 0.45
			var a := i * 2.399963
			var off := Vector3(cos(a) * r, sin(i * 1.7) * r * 0.12, sin(a) * r)
			var u := w.spawn_unit(def_id, team_id, at + off, facing)
			i += 1
			if u == null:
				continue
			_tag(u, tag, hull)
			if g.has("name"):
				u.extra["name"] = g["name"]
			if g.has("hp"):
				u.hp = u.max_hp * float(g["hp"])
			if g.get("cloaked", false):
				u.extra["cloaked"] = true
			if side == "neutral":
				u.stance = SD2Unit.Stance.PASSIVE
			if u.has_ability("story_cargo"):
				u.untargetable = true
			if hazards.has("nebula"):
				_dim(u)
			made.append(u)
	if g.get("jump_in", false) and not made.is_empty():
		SD2Audio.play_at("jump_in", at)
		Bus.notify.emit("%s jumping in" % w.team(team_id).name, "warn" if side == "enemy" else "good", at)
	if g.has("order") and not made.is_empty():
		order(tag, g["order"])
	log.append(["spawn", tag, ships])


func _field(kind: String, n: int, at: Vector3, spread: float) -> void:
	var f: Array = FIELDS[kind]
	for i in n:
		var c := at
		if n > 1:
			var a := i * TAU / n + 0.6
			c += Vector3(cos(a), 0.0, sin(a)) * spread
		for k in int(f[1]):
			var off := Vector3(w.rng.randf_range(-1, 1), w.rng.randf_range(-0.25, 0.25), w.rng.randf_range(-1, 1)) * 210.0
			w.add_resource(c + off, float(f[2]) * w.rng.randf_range(0.6, 1.5), w.rng.randf_range(0.8, 2.2), f[0])


func order(tag: String, what: Array) -> void:
	standing[tag] = what
	_apply(tag, what, true)
	log.append(["order", tag, what])


func _apply(tag: String, what: Array, fresh: bool) -> void:
	var us := group(tag)
	if us.is_empty():
		return
	var idle: Array = []
	for u in us:
		if fresh or u.order_type() == "":
			idle.append(u)
	match what[0]:
		"attack":
			if idle.is_empty():
				return
			var targets := group(what[1]) if what[1] is String else []
			if targets.is_empty() and what[1] is String and not points.has(what[1]):
				# nothing left of that name: go for the flagship
				var ms := w.mothership(player_id)
				if ms != null and w.hostile(us[0].team_id, player_id):
					SD2Orders.attack_move(idle, ms.pos)
				return
			SD2Orders.attack_move(idle, point(what[1]))
		"move", "jump":
			if fresh:
				SD2Orders.move(us, point(what[1]))
		"dock":
			var dest := point(what[1])
			for u in us:
				if fresh or (u.order_type() == "" and u.pos.distance_to(dest) > 60.0 + u.radius * 2.0):
					SD2Orders.move([u], dest)
		"guard":
			var wards := group(what[1]) if what[1] is String else []
			if not wards.is_empty() and wards[0] != us[0]:
				if not idle.is_empty():
					SD2Orders.guard(idle, wards[0])
			elif fresh:
				SD2Orders.stop(us)
		"hold":
			if fresh:
				SD2Orders.stop(us)
		"patrol":
			if not idle.is_empty():
				var pts: Array = what[1]
				var c: Vector3 = point(pts[randi() % pts.size()])
				SD2Orders.attack_move(idle, c + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 160.0)
		"harvest":
			if fresh:
				SD2Orders.custom(us, "harvest", {})
		"capture":
			pass          # reelers are flown by _tick_reelers


func remove(tag: String) -> void:
	for u in group(tag):
		_despawn(u)
	standing.erase(tag)
	log.append(["remove", tag])


## Take a unit off the map quietly: no wreck, no loss counted.
func _despawn(u: SD2Unit) -> void:
	_removed[u.uid] = true
	u.alive = false
	w.remove_unit(u)
	u.queue_free()


func hand_over(tag: String, side: String) -> void:
	for u in group(tag):
		var people := "solborn"
		var t: SD2Team = u.team()
		for key in teams:
			if teams[key] == u.team_id:
				people = key.get_slice(":", 1)
		var to := _team_for(side, people)
		if t != null and to != u.team_id:
			_counted[u.uid] = true          # a gift, not a capture
			w.set_unit_team(u, to)
		u.stance = SD2Unit.Stance.PASSIVE if side == "neutral" else SD2Unit.Stance.AGGRESSIVE
	log.append(["hand_over", tag, side])


func alive(tag: String) -> int:
	return group(tag).size()


func count_hull(tag: String, hull: String) -> int:
	var n := 0
	for u in group(tag):
		if u.extra.get("story_hull", "") == hull:
			n += 1
	return n


func hp_frac(tag: String) -> float:
	var low := 1.0
	for u in group(tag):
		low = minf(low, u.hp / maxf(u.max_hp, 1.0))
	return low


func near(tag: String, p, r: float) -> int:
	var c := point(p)
	var reach := r * SCALE
	if p is String and not points.has(p):
		for t in group(p):
			reach = maxf(reach, r * SCALE + t.radius)
	var n := 0
	for u in group(tag):
		if u.pos.distance_to(c) <= reach + u.radius:
			n += 1
	return n


func researched(tech: String) -> bool:
	if techs.has(tech):
		return true
	var t := w.team(player_id)
	for cand in TECH_ALIASES.get(tech, [tech]):
		if t.has_tech(cand) or techs.has(cand):
			techs[tech] = true
			return true
	# owning the hull a tech unlocks is proof enough
	if TECH_HULL.has(tech) and w.count_of(player_id, SD2StoryUnits.resolve(TECH_HULL[tech])) > 0:
		techs[tech] = true
		return true
	if not _tech_asked.has(tech):
		_tech_asked[tech] = [_time, _research_events]
	var asked: Array = _tech_asked[tech]
	# a catalog with other names for its research: any project finished
	# since the story asked counts; with no research in the game at all,
	# the labs simply take half a minute
	if _research_events > int(asked[1]) and not TECH_HULL.has(tech) and not _tech_table().has(_fleet_tech(tech)):
		techs[tech] = true
		return true
	if not Game.modules.has("fleet") and _time - float(asked[0]) > 30.0:
		techs[tech] = true
		Bus.research_finished.emit(player_id, tech)
		return true
	return false


func collected_total() -> float:
	return _mined() - mined_at_start + collected


func banked() -> float:
	return w.team(player_id).ru


func grant(what: Dictionary) -> void:
	var t := w.team(player_id)
	if what.has("resources"):
		t.add_ru(float(what["resources"]))
	for tech in what.get("tech", []):
		techs[tech] = true
		for id in TECH_GRANTS.get(tech, [tech]):
			_grant_tech(t, id, true)
	log.append(["grant", what])


func ping(id: String, p, label: String) -> void:
	pings[id] = {"pos": point(p), "label": label, "target": p if p is String and not points.has(p) else ""}


func camera(target, _seconds: float) -> void:
	if Game.camera == null:
		return
	_make_scenery()
	var cam = Game.camera
	var p := point(target)
	if target is String and not points.has(target):
		# a ship or a group: come in close and low
		var units := group(target)
		var d := 260.0
		for u in units:
			d = maxf(d, u.radius * 4.2)
		cam.focus_on(p, d)
		cam.follow = units.duplicate()
		cam.swing(_hero_yaw(), 0.34, d)
		return
	if target is String and scenery != null and scenery.has_body(target):
		# a world or a star: frame the Sovereign against it
		var dir := scenery.direction(target)
		var ms := w.mothership(player_id)
		var at := ms.pos if ms != null else Vector3.ZERO
		var d := (ms.radius * 5.0) if ms != null else 600.0
		cam.focus_on(at, d)
		var size := deg_to_rad(float(scenery.bodies[target].size))
		var want_pitch := clampf(asin(clampf(-dir.y, -1.0, 1.0)) - size * 0.8, 0.1, 0.6)
		cam.swing(scenery.yaw_to(target, -0.1), want_pitch, d)
		return
	var near := false
	for u in w.units:
		if SD2Unit.ok(u) and u.pos.distance_to(p) < 700.0:
			near = true
			break
	cam.focus_on(p, 620.0 if near else 900.0)
	cam.swing(NAN, 0.4, NAN)


func letterbox(on: bool) -> void:
	cinematic = on
	if Game.camera != null:
		var cam = Game.camera
		if on and not _letterbox:
			_cam_saved = {"yaw": cam.yaw, "pitch": cam.pitch, "dist": cam.dist}
		elif not on and _letterbox and not _cam_saved.is_empty():
			# hand the camera back the way the player had it, on the flagship
			cam.follow = []
			cam.swing(_hero_yaw() if _opening else NAN, float(_cam_saved.pitch), float(_cam_saved.dist))
			_opening = false
			var ms := w.mothership(player_id)
			if ms != null:
				cam.focus_on(ms.pos, float(_cam_saved.dist))
			_cam_saved = {}
		cam.locked = on
	_letterbox = on
	if Game.input != null:
		Game.input.blocked = on


## The camera angle that puts the mission's own world behind the subject
## (NAN, which leaves the angle alone, when the mission has none).
func _hero_yaw() -> float:
	if scenery == null or scenery.hero() == "":
		return NAN
	return scenery.yaw_to(scenery.hero(), 0.12)


## The worlds behind the mission (only where there is a screen to see them).
func _make_scenery() -> void:
	if _scenery_tried:
		return
	_scenery_tried = true
	if DisplayServer.get_name() == "headless" or w == null:
		return
	if SD2StoryScenery.bodies_for(str(info.get("id", ""))).is_empty():
		return
	scenery = SD2StoryScenery.make(str(info.get("id", "")))
	w.add_child(scenery)
	var fx = Game.modules.get("fx")
	if fx != null and fx.get("env") != null and is_instance_valid(fx.env):
		scenery.light(fx.env.sun)


func invulnerable(tag: String, on: bool) -> void:
	for u in group(tag):
		if on and not u.extra.has("story_armor"):
			u.extra["story_armor"] = u.armor
			u.armor = 1.0e9
		elif not on and u.extra.has("story_armor"):
			u.armor = float(u.extra["story_armor"])
			u.extra.erase("story_armor")
	log.append(["invulnerable", tag, on])


func stance(tag: String, what: String) -> void:
	for u in group(tag):
		match what:
			"stunned":
				u.frozen = true
				stunned.append([u, 25.0])
			"passive":
				u.stance = SD2Unit.Stance.PASSIVE
			"aggressive":
				u.stance = SD2Unit.Stance.AGGRESSIVE
	log.append(["stance", tag, what])


func hazard(kind: String, params: Dictionary) -> void:
	var p := params.duplicate()
	p["until"] = _time + float(params.get("seconds", 1.0e9))
	hazards[kind] = p
	if kind == "nebula":
		for u in w.units:
			_dim(u)
	log.append(["hazard", kind, params])


func _dim(u: SD2Unit) -> void:
	if not u.extra.has("story_sensor"):
		u.extra["story_sensor"] = u.sensor
		u.sensor *= float(hazards["nebula"].get("sensor_range", 0.4))


func mood(mood_name: String) -> void:
	w.data["story_mood"] = mood_name


func animatic(id: String) -> void:
	var mod = Game.modules.get("story")
	if mod == null or Game.test_mode or DisplayServer.get_name() == "headless":
		return
	_animatic_on = true
	mod.show_storyboard(id, func(): _animatic_on = false)


func animatic_busy() -> bool:
	return _animatic_on


func finish(won: bool) -> void:
	if _letterbox:
		letterbox(false)
	var winner := player_id
	if not won:
		winner = -1
		for key in teams:
			if key.begins_with("enemy:"):
				winner = teams[key]
				break
	var reason := "Mission failed: " + end_reason if end_reason != "" else "Mission failed"
	if won:
		reason = "Mission complete"
		var story = scenario.get("story") if scenario != null else null
		if story != null:
			var bonus: Array = story.bonus_count()
			var level := int(options.get("difficulty", SD2Campaign.difficulty()))
			reason += ": %d of 3 stars on %s" % [SD2Campaign.stars_for(level, bonus[0], bonus[1]), SD2Campaign.DIFFICULTIES[level]]
			if int(bonus[1]) > 0:
				reason += ", bonus objectives %d of %d" % [bonus[0], bonus[1]]
	Game.end_match(winner, reason)


# ------------------------------------------------------------------- events

func _on_destroyed(u, _killer) -> void:
	if u == null or u.world != w:
		return
	var tag: String = u.extra.get("story_tag", "")
	if tag != "" and not _removed.has(u.uid):
		lost[tag] = int(lost.get(tag, 0)) + 1


## A ship the story has made untouchable takes nothing: armor alone still
## lets a share of every hit through, so the hit is given back here, before
## the hull is checked.
## Runs between the hit landing and the check for a kill, so what it gives
## back or takes is part of the same hit.
func _on_damaged(u, dealt, _attacker) -> void:
	if u == null or u.world != w:
		return
	if u.extra.has("story_armor"):
		u.hp = minf(u.hp + float(dealt), u.max_hp)
		return
	var k := 1.0
	if u.team_id == player_id:
		k = damage_scale[0]
	elif w.hostile(u.team_id, player_id):
		k = damage_scale[1]
	# what a shield soaked or a dock stopped has been given back already
	# (the fleet module hears the hit first): only hull damage is scaled
	if k != 1.0 and not u.extra.has("docked") and float(u.extra.get("sh", 0.0)) <= 0.0:
		u.hp = minf(u.hp + float(dealt) * (1.0 - k), u.max_hp)


func _on_built(_builder, u) -> void:
	if not SD2Unit.ok(u) or u.world != w or u.team_id != player_id:
		return
	var hull := _hull_of(u.def_id)
	built[hull] = int(built.get(hull, 0)) + 1
	spawned["built_" + hull] = true
	_tag(u, "built_" + hull, hull)
	if hazards.has("nebula"):
		_dim(u)


func _on_research(team_id, tech) -> void:
	if team_id == player_id:
		techs[str(tech)] = true
		_research_events += 1


func _on_captured(u, _old_team) -> void:
	if not SD2Unit.ok(u) or u.world != w or _counted.has(u.uid):
		return
	var tag: String = u.extra.get("story_tag", "")
	if u.team_id == player_id and tag != "":
		_counted[u.uid] = true
		taken[tag] = int(taken.get(tag, 0)) + 1


# ------------------------------------------- a player's deeds, at a stroke
# For the play-through test: each does in the live game what a player would
# have done the long way, through the same counters the story reads.

func sim_kill(tag: String, how_many: int = -1) -> void:
	for u in group(tag).duplicate():
		if how_many == 0:
			break
		if u.extra.has("story_armor"):
			continue          # what the story shields can not be killed yet
		u.die(null)
		how_many -= 1


## Salvage crews are put alongside one prize at a time; the capture rule
## itself does the rest.
func sim_capture(tag: String) -> void:
	var crews: Array = []
	for u in w.units_of(player_id):
		if u.has_ability("salvage") or u.has_ability("capture") or u.def_id == SD2StoryUnits.resolve("salvager"):
			crews.append(u)
	if crews.size() < 3:
		sim_build("salvager", 3 - crews.size())
		return
	for target in group(tag):
		if target.team_id == player_id:
			continue
		for i in crews.size():
			var c: SD2Unit = crews[i]
			c.pos = target.pos + Vector3(cos(i * 2.1), 0.0, sin(i * 2.1)) * (target.radius + 24.0)
			c.vel = Vector3.ZERO
		return


func sim_build(hull: String, n: int = 1) -> void:
	var had := {}
	for u in w.units_of(player_id):
		had[u.uid] = true
	spawn({"tag": "built_" + hull, "side": "player", "people": "solborn", "ships": {hull: n}, "at": "sovereign", "spread": 6.0})
	for u in w.units_of(player_id):
		if not had.has(u.uid):
			Bus.build_finished.emit(w.mothership(player_id), u)


func sim_research(tech: String) -> void:
	var id := _fleet_tech(tech)
	if id != "" and _tech_table().has(id):
		_grant_tech(w.team(player_id), id, false)
	else:
		techs[tech] = true


func sim_collect(amount: float) -> void:
	var t := w.team(player_id)
	t.stats["mined"] = float(t.stats.get("mined", 0.0)) + amount
	t.add_ru(amount)


func sim_move(tag: String, p) -> void:
	var c := point(p)
	var i := 0
	for u in group(tag):
		u.pos = c + Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * (10.0 * sqrt(float(i)))
		u.vel = Vector3.ZERO
		i += 1


func sim_damage(tag: String, to_frac: float) -> void:
	for u in group(tag):
		u.hp = u.max_hp * to_frac


# --------------------------------------------------------------------- tick

func tick(dt: float) -> void:
	_time += dt
	_make_scenery()
	if _letterbox and Game.camera != null:
		# a slow drift around the subject while the talking is done
		Game.camera.yaw += dt * 0.009
	_t_orders -= dt
	_t_slow -= dt
	if _t_orders <= 0.0:
		_t_orders = 3.0
		for tag in standing.keys():
			_apply(tag, standing[tag], false)
	for id in pings:
		var pg: Dictionary = pings[id]
		if pg.target != "" and alive(pg.target) > 0:
			pg.pos = point(pg.target)
	var i := 0
	while i < stunned.size():
		stunned[i][1] -= dt
		if stunned[i][1] <= 0.0 or not SD2Unit.ok(stunned[i][0]):
			if SD2Unit.ok(stunned[i][0]):
				stunned[i][0].frozen = false
			stunned.remove_at(i)
		else:
			i += 1
	if _t_slow <= 0.0:
		_t_slow = 0.5
		_tick_hazards(0.5)
		_tick_captures(0.5)
		_tick_reelers(0.5)


func _tick_hazards(dt: float) -> void:
	for kind in hazards.keys():
		var h: Dictionary = hazards[kind]
		if _time > float(h.get("until", 1.0e9)):
			hazards.erase(kind)
			continue
		match kind:
			"flare":
				# anything out of the shadow burns; the shadow is a tagged
				# group's lee side or a named point
				if not h.has("shadow"):
					continue
				var c := point(h["shadow"])
				var safe := float(h.get("radius", 760.0))
				for u in w.units_of(player_id):
					if u.klass == "mothership":
						continue
					if u.pos.distance_to(c) > safe:
						u.take_damage(u.max_hp * 0.05 * float(h.get("strength", 1.0)) * dt + u.armor, null)
			"snare":
				var ms := w.mothership(player_id)
				if ms != null:
					var per_s: float = float(h.get("hull_per_minute", 0.0)) / 60.0
					if per_s > 0.0:
						ms.hp = maxf(ms.hp - ms.max_hp * per_s * dt, 1.0)
						if ms.hp <= 1.0:
							ms.die(null)


## Salvage craft clamp on to a prize: cargo (a pearl, the fragment) is
## hauled aboard, a ship changes sides.
func _tick_captures(dt: float) -> void:
	for tag in capturable:
		for target in group(tag):
			if target.team_id == player_id:
				continue
			var crews := 0
			for u in w.units_in_sphere(target.pos, target.radius + 70.0, player_id):
				if u.has_ability("salvage") or u.has_ability("capture") or u.def_id == SD2StoryUnits.resolve("salvager"):
					crews += 1
			if crews == 0:
				continue
			var cargo: bool = target.has_ability("story_cargo")
			var done: float = float(_capture.get(target.uid, 0.0)) + dt * minf(crews, 3)
			_capture[target.uid] = done
			if done < (CARGO_SECONDS if cargo else PRIZE_SECONDS):
				continue
			if cargo:
				taken[tag] = int(taken.get(tag, 0)) + 1
				SD2Audio.play_at("capture_done", target.pos)
				_despawn(target)
			else:
				w.set_unit_team(target, player_id)


## Reelers latch on to small ships and drag them off.
func _tick_reelers(dt: float) -> void:
	for tag in standing:
		if standing[tag][0] != "capture":
			continue
		for r in group(tag):
			if not r.has_ability("story_reel"):
				if r.order_type() == "":
					var ms := w.mothership(player_id)
					if ms != null:
						SD2Orders.attack_move([r], ms.pos)
				continue
			var prey: SD2Unit = null
			var best := 1.0e12
			for u in w.units_of(player_id):
				if u.klass in ["fighter", "corvette", "utility"]:
					var d: float = r.pos.distance_squared_to(u.pos)
					if d < best:
						best = d
						prey = u
			if prey == null:
				continue
			if sqrt(best) > 40.0 + prey.radius:
				_reel.erase(r.uid)
				if r.order_type() == "" or randf() < 0.3:
					SD2Orders.move([r], prey.pos)
				continue
			var held: float = float(_reel.get(r.uid, 0.0)) + dt
			_reel[r.uid] = held
			if held >= REEL_SECONDS:
				_reel.erase(r.uid)
				dragged += 1
				Bus.notify.emit("%s dragged away by a reeler" % prey.display_name(), "bad", prey.pos)
				_despawn(prey)


# ---------------------------------------------------------------------- save

func to_dict() -> Dictionary:
	var pts := {}
	for k in pings:
		var p: Vector3 = pings[k].pos
		pts[k] = {"pos": [p.x, p.y, p.z], "label": pings[k].label, "target": pings[k].target}
	var hz := {}
	for k in hazards:
		var h: Dictionary = hazards[k].duplicate()
		h["left"] = float(h.get("until", 1.0e9)) - _time
		h.erase("until")
		hz[k] = h
	return {"teams": teams, "player": player_id, "spawned": spawned, "lost": lost, "taken": taken, "built": built, "techs": techs,
		"collected": collected, "mined_at_start": mined_at_start, "standing": standing, "pings": pts, "hazards": hz,
		"dragged": dragged, "time": _time, "capturable": capturable}


func from_dict(d: Dictionary) -> void:
	teams = d.get("teams", {})
	for k in teams:
		teams[k] = int(teams[k])
	player_id = int(d.get("player", 0))
	spawned = d.get("spawned", {})
	lost = d.get("lost", {})
	taken = d.get("taken", {})
	built = d.get("built", {})
	techs = d.get("techs", {})
	collected = float(d.get("collected", 0.0))
	mined_at_start = float(d.get("mined_at_start", 0.0))
	standing = d.get("standing", {})
	dragged = int(d.get("dragged", 0))
	_time = float(d.get("time", 0.0))
	capturable = d.get("capturable", {})
	pings = {}
	for k in d.get("pings", {}):
		var p: Array = d["pings"][k]["pos"]
		pings[k] = {"pos": Vector3(p[0], p[1], p[2]), "label": d["pings"][k]["label"], "target": d["pings"][k].get("target", "")}
	hazards = {}
	for k in d.get("hazards", {}):
		var h: Dictionary = d["hazards"][k]
		h["until"] = _time + float(h.get("left", 0.0))
		hazards[k] = h
	tagged = {}
	for u in w.units:
		var tag: String = u.extra.get("story_tag", "")
		if tag != "":
			if not tagged.has(tag):
				tagged[tag] = []
			tagged[tag].append(u)
