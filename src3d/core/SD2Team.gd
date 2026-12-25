## One side of a match.  Plain data; the world owns the list.
class_name SD2Team
extends RefCounted

var id := 0
var name := "Team"
## "solborn", "ephyri", "skethra" or "pirate" (see SD2Defs.RACES).
var race := "solborn"
var color := Color(0.3, 0.6, 1.0)
## Teams with the same ally_group do not fight.
var ally_group := 0
var is_player := false
var is_ai := false
## Resource units in the bank.
var ru := 0.0
## Passive income per second (a stand-in until mining feeds the bank).
var income := 0.0
var pop_cap := 120
## tech id -> true.  Owned by the fleet module's tech tree.
var research: Dictionary = {}
## Score-screen counters: built, lost, kills, mined, spent.
var stats: Dictionary = {"built": 0, "lost": 0, "kills": 0, "mined": 0.0, "spent": 0.0}
## Free space for modules; saved with the game (plain JSON values only).
var data: Dictionary = {}
var defeated := false


func add_ru(amount: float) -> void:
	ru = maxf(0.0, ru + amount)
	if amount < 0.0:
		stats["spent"] = float(stats.get("spent", 0.0)) - amount
	Bus.resources_changed.emit(id, ru)


func can_afford(cost: float) -> bool:
	return ru + 0.001 >= cost


func has_tech(tech_id: String) -> bool:
	return research.has(tech_id)


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "race": race, "color": color.to_html(),
		"ally_group": ally_group, "is_player": is_player, "is_ai": is_ai,
		"ru": ru, "income": income, "pop_cap": pop_cap,
		"research": research.keys(), "stats": stats, "data": data,
		"defeated": defeated,
	}


static func from_dict(d: Dictionary) -> SD2Team:
	var t := SD2Team.new()
	t.id = int(d.get("id", 0))
	t.name = str(d.get("name", "Team"))
	t.race = str(d.get("race", "solborn"))
	t.color = Color.html(str(d.get("color", "4d99ff")))
	t.ally_group = int(d.get("ally_group", t.id))
	t.is_player = bool(d.get("is_player", false))
	t.is_ai = bool(d.get("is_ai", false))
	t.ru = float(d.get("ru", 0.0))
	t.income = float(d.get("income", 0.0))
	t.pop_cap = int(d.get("pop_cap", 120))
	for k in d.get("research", []):
		t.research[str(k)] = true
	t.stats = d.get("stats", t.stats)
	t.data = d.get("data", {})
	t.defeated = bool(d.get("defeated", false))
	return t
