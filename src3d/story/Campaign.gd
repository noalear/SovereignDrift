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
	state = {"won": {}, "flags": {}, "fleet": [], "ru": 0.0, "research": [], "exotics": 0.0, "last": ""}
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
