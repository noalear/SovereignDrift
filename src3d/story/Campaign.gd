## SD2Campaign -- the order of the missions, and what the player carries
## between them: which are won, the choices made (flags) and the fleet
## that survived.  Saved as plain JSON in user://sd2_campaign.json.
class_name SD2Campaign
extends RefCounted

const SAVE := "user://sd2_campaign.json"
const DIR := "res://src3d/story/missions/"

## id -> script, in play order.
const MISSIONS := {
	"m01_slipway": "M01Slipway.gd",
	"m02_last_convoy": "M02LastConvoy.gd",
	"m03_hammerfall": "M03Hammerfall.gd",
	"m04_dead_reckoning": "M04DeadReckoning.gd",
	"m05_tidewrack": "M05Tidewrack.gd",
	"m06_the_web": "M06TheWeb.gd",
	"m07_cutstrand": "M07Cutstrand.gd",
	"m08_deep_water": "M08DeepWater.gd",
	"m09_lantern_road": "M09LanternRoad.gd",
	"m10_brood_war": "M10BroodWar.gd",
	"m11_aurelia": "M11Aurelia.gd",
	"m12_cut_the_thread": "M12CutTheThread.gd",
}

const ACTS := {1: "Hammerfall", 2: "The Drift", 3: "The Far Shore"}
## (The run mode in src3d/core/drift is "The Long Drift"; the campaign has
## its own name so the two do not get mixed up on the menu.)
const TITLE := "Sunfall"

static var state: Dictionary = {}

## How hard the campaign fights.  It changes how much damage ships take and
## nothing else, so every mission plays the same story at each setting.
const DIFFICULTIES := ["Cadet", "Captain", "Admiral"]
const DIFFICULTY_NOTES := [
	"Your ships take a third less damage and enemy hulls break sooner. For the story.",
	"The campaign as written.",
	"Your ships take a quarter more damage and the enemy's hulls hold longer. For veterans.",
]
## [damage the player's ships take, damage hostile ships take]
const DIFFICULTY_DAMAGE := [[0.67, 1.2], [1.0, 1.0], [1.25, 0.8]]


static func order() -> Array:
	return MISSIONS.keys()


static func load_mission(id: String) -> SD2Mission:
	if not MISSIONS.has(id):
		return null
	var script = load(DIR + MISSIONS[id])
	return script.new() if script != null else null


## {won: {id: true}, flags: {}, fleet: [core fleet snapshot], ru: float, last: id}
static func load_state() -> Dictionary:
	if not state.is_empty():
		return state
	state = {"won": {}, "flags": {}, "fleet": [], "ru": 0.0, "research": [], "exotics": 0.0, "last": ""}
	if FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			for k in d:
				state[k] = d[k]
	return state


static func save_state() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(state, "  "))


static func reset() -> void:
	var keep := difficulty()
	state = {"won": {}, "flags": {}, "fleet": [], "ru": 0.0, "research": [], "exotics": 0.0, "last": "", "difficulty": keep}
	save_state()


## Stars for a win: one for the win, a second with every bonus objective
## done, a third for doing that on the hardest setting.
static func stars_for(level: int, bonus: int, bonus_of: int) -> int:
	var all := bonus >= bonus_of
	return 1 + (1 if all else 0) + (1 if all and level >= DIFFICULTIES.size() - 1 else 0)


## Keeps the best result on a mission (more stars, then the quicker win)
## and returns this one: {stars, difficulty, bonus, bonus_of, time}.
static func record_result(id: String, level: int, bonus: int, bonus_of: int, time: float) -> Dictionary:
	var s := load_state()
	if not (s.get("record") is Dictionary):
		s["record"] = {}
	var res := {"stars": stars_for(level, bonus, bonus_of), "difficulty": level, "bonus": bonus, "bonus_of": bonus_of, "time": snappedf(time, 1.0)}
	var old: Dictionary = s["record"].get(id, {})
	if old.is_empty() or res.stars > int(old.get("stars", 0)) or (res.stars == int(old.get("stars", 0)) and res.time < float(old.get("time", 0.0))):
		s["record"][id] = res
		save_state()
	return res


## Stars held across the campaign (three a mission at most).
static func stars_total() -> int:
	var n := 0
	var rec = load_state().get("record")
	if rec is Dictionary:
		for id in rec:
			if MISSIONS.has(id) and rec[id] is Dictionary:
				n += clampi(int(rec[id].get("stars", 0)), 0, 3)
	return n


## The best result on a mission, {} when there is none.
static func result(id: String) -> Dictionary:
	var rec = load_state().get("record")
	return rec.get(id, {}) if rec is Dictionary else {}


static func difficulty() -> int:
	return clampi(int(load_state().get("difficulty", 1)), 0, DIFFICULTIES.size() - 1)


## The difficulty a mission runs at: its own "difficulty" option when it
## has one (tests, and anything that passes one in), else the campaign's.
static func level_of(options: Dictionary) -> int:
	return clampi(int(options.get("difficulty", difficulty())), 0, DIFFICULTIES.size() - 1)


static func set_difficulty(i: int) -> void:
	load_state()["difficulty"] = clampi(i, 0, DIFFICULTIES.size() - 1)
	save_state()


## The first mission not yet won ("" when the campaign is finished).
static func next_id() -> String:
	var s := load_state()
	for id in MISSIONS:
		if not s["won"].has(id):
			return id
	return ""


## A mission can be played when every one before it has been won.
static func unlocked(id: String) -> bool:
	var s := load_state()
	for mid in MISSIONS:
		if mid == id:
			return true
		if not s["won"].has(mid):
			return false
	return false


## What the menu lists: [{id, number, act, act_title, title, place, summary, won, unlocked}].
static func listing() -> Array:
	var s := load_state()
	var out: Array = []
	for id in MISSIONS:
		var info := load_mission(id).info()
		out.append({"id": id, "number": info.get("number", 0), "act": info.get("act", 1),
			"act_title": ACTS.get(info.get("act", 1), ""), "title": info.get("title", id),
			"place": info.get("place", ""), "date": info.get("date", ""), "summary": info.get("summary", ""),
			"won": s["won"].has(id), "unlocked": unlocked(id)})
	return out


## Record a win: the mission, the flags as they stand, the fleet that lived.
static func record_win(id: String, flags: Dictionary, fleet: Array, ru: float, research: Array = [], exotics: float = 0.0) -> void:
	var s := load_state()
	s["won"][id] = true
	s["last"] = id
	for k in flags:
		s["flags"][k] = flags[k]
	s["fleet"] = fleet
	s["ru"] = ru
	s["research"] = research
	s["exotics"] = exotics
	save_state()
