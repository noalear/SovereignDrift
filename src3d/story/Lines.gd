## SD2Lines -- the cast of Sovereign Drift II and every spoken line that
## does not belong to one mission: fleet command status calls, the
## narrator's storyboards and the shared failure lines.  Mission lines
## live with their mission (SD2Mission.lines()); all() gathers the lot.
##
## tools/voice/generate_sd2.py renders each line with the speaker's Kokoro
## voice into assets/voice/sd2/<id>.ogg.  The words are plain English;
## aliens get their sound from the effect chain, not the spelling.
class_name SD2Lines
extends RefCounted

const SET := "sd2"
const DIR := "res://assets/voice/sd2/"

## voice: Kokoro voice; fx: effect chain in the generator; color: subtitle
## and portrait tint; role: what the HUD writes under the name.
const SPEAKERS := {
	"hale": {"name": "Admiral Hale", "role": "Fleet Command", "voice": "af_heart", "speed": 0.96, "fx": "command", "color": Color(0.55, 0.8, 1.0), "people": "solborn"},
	"marrow": {"name": "Ilsa Marrow", "role": "Fleet Intelligence", "voice": "bf_alice", "speed": 0.98, "fx": "command", "color": Color(0.85, 0.7, 1.0), "people": "solborn"},
	"voss": {"name": "Yardmaster Voss", "role": "Fabrication", "voice": "am_adam", "speed": 1.0, "fx": "intercom", "color": Color(1.0, 0.8, 0.45), "people": "solborn"},
	"kettle": {"name": "Cdr. Brandt \"Kettle\"", "role": "Strike Lead", "voice": "am_michael", "speed": 1.02, "fx": "radio", "color": Color(0.5, 0.9, 0.75), "people": "solborn"},
	"ruiz": {"name": "Captain Ruiz", "role": "Ark Cormorant", "voice": "bm_daniel", "speed": 1.0, "fx": "radio", "color": Color(0.9, 0.75, 0.5), "people": "solborn"},
	"tenn": {"name": "Speaker Tenn", "role": "Ephyri tide ship", "voice": "af_nicole", "speed": 0.95, "fx": "ephyri", "color": Color(0.5, 1.0, 0.8), "people": "ephyri"},
	"tenn_young": {"name": "Tenn", "role": "Ephyri, newly reborn", "voice": "af_nicole", "speed": 1.0, "fx": "ephyri_young", "color": Color(0.6, 1.0, 0.85), "people": "ephyri"},
	"ashka": {"name": "Ashka Varr", "role": "Loom Mother of the Skethra", "voice": "af_bella", "speed": 0.86, "fx": "loom", "color": Color(1.0, 0.35, 0.3), "people": "skethra"},
	"thess": {"name": "Thess the Unspun", "role": "Skethra exile", "voice": "am_fenrir", "speed": 0.94, "fx": "skethra", "color": Color(1.0, 0.6, 0.4), "people": "skethra"},
	"corrigan": {"name": "Mags Corrigan", "role": "Wrecker queen", "voice": "bf_isabella", "speed": 1.02, "fx": "radio", "color": Color(1.0, 0.75, 0.3), "people": "pirate"},
	"narrator": {"name": "", "role": "", "voice": "bf_emma", "speed": 0.9, "fx": "narrator", "color": Color(0.9, 0.9, 0.9), "people": "none"},
}

## Fleet command status calls and shared lines: [id, speaker, text].
## Several ids share a stem (cmd_lost_frigate_1, _2): SD2Comms.pick(stem)
## rotates through them.
const COMMON := [
	["cmd_sovereign_lost", "narrator", "The Sovereign was lost with all hands, and with her the last of the Solborn. The drift ended there."],
	["cmd_victory_1", "hale", "All hostiles destroyed. Well done, Lantern."],
	["cmd_victory_2", "hale", "The field is ours. Stand down from action stations."],
	["cmd_defeat_1", "hale", "Fleet Command to all ships. We are beaten. Save who you can."],
	["cmd_build_fighter_1", "hale", "Strike craft launched."],
	["cmd_build_fighter_2", "hale", "New wing is clear of the bays."],
	["cmd_build_corvette_1", "hale", "Corvette launched."],
	["cmd_build_corvette_2", "hale", "Corvette is clear and under way."],
	["cmd_build_frigate_1", "hale", "Frigate construction complete."],
	["cmd_build_frigate_2", "hale", "Frigate launched. She is ready for orders."],
	["cmd_build_capital_1", "hale", "Capital ship construction complete."],
	["cmd_build_capital_2", "voss", "Capital ship is clear of the yard. Look after her. She was not cheap."],
	["cmd_build_utility_1", "hale", "Support ship launched."],
	["cmd_build_utility_2", "voss", "Support ship away."],
	["cmd_build_platform_1", "hale", "Platform deployed."],
	["cmd_research_start_1", "marrow", "Research under way."],
	["cmd_research_done_1", "marrow", "Research complete."],
	["cmd_research_done_2", "marrow", "The labs have something new for you."],
	["cmd_research_done_3", "marrow", "Research complete. New designs are in the yard."],
	["cmd_ms_attack_1", "hale", "The Sovereign is under attack."],
	["cmd_ms_attack_2", "hale", "Fleet Command to all ships. The Sovereign is taking fire."],
	["cmd_ms_attack_3", "hale", "Enemy fire on the Sovereign. Recall the escorts."],
	["cmd_ms_critical_1", "voss", "Hull breach! The Sovereign cannot take much more of this."],
	["cmd_collector_attack_1", "hale", "Harvesters under attack."],
	["cmd_collector_attack_2", "voss", "Our harvesters are taking fire. Send them an escort."],
	["cmd_under_attack_1", "hale", "Our ships are under attack."],
	["cmd_under_attack_2", "hale", "Enemy contact. We are engaged."],
	["cmd_under_attack_3", "kettle", "We are taking fire out here."],
	["cmd_lost_fighter_1", "hale", "Strike craft lost."],
	["cmd_lost_fighter_2", "kettle", "We have lost a fighter."],
	["cmd_lost_corvette_1", "hale", "Corvette lost."],
	["cmd_lost_frigate_1", "hale", "Frigate lost."],
	["cmd_lost_frigate_2", "hale", "We have lost a frigate. All hands."],
	["cmd_lost_capital_1", "hale", "Capital ship lost. Mark the names."],
	["cmd_lost_utility_1", "hale", "Support ship lost."],
	["cmd_lost_collector_1", "voss", "Harvester lost. That is ore we will not see."],
	["cmd_lost_platform_1", "hale", "Platform destroyed."],
	["cmd_low_ru_1", "voss", "Not enough ore."],
	["cmd_low_ru_2", "voss", "The hoppers are empty, Admiral. I cannot build on promises."],
	["cmd_pop_cap_1", "voss", "We are at fleet capacity. There are no more crews to spare."],
	["cmd_kill_capital_1", "kettle", "Enemy capital ship destroyed."],
	["cmd_kill_capital_2", "kettle", "Scratch one capital ship."],
	["cmd_kill_mothership_1", "hale", "Enemy flagship destroyed."],
	["cmd_depleted_1", "voss", "That field is mined out. Find the harvesters fresh rock."],
	["cmd_capture_1", "marrow", "Capture complete. She is ours."],
	["cmd_jump_ready_1", "voss", "Drift drive is charged."],
	["cmd_group_1", "hale", "Group assigned."],
	["cmd_objective_1", "marrow", "New objective."],
	["cmd_objective_done_1", "marrow", "Objective complete."],
]

## The narrator's storyboards.  One animatic plays before each mission
## (and anim_13 after the last).  Each shot: [line id, text, scene, pan].
## scene names a sketch in SD2Animatic; pan is [from zoom, to zoom, drift x, drift y].
## Why a mission was lost, for the end screen, by the line that says so.
const LOSS_REASONS := {
	"cmd_sovereign_lost": "the Sovereign was destroyed",
	"m02_fail": "four arks were lost",
	"m05_fail": "the tide ship was destroyed",
	"m07_fail": "three Unspun broods were destroyed",
	"m11_fail": "the bloom ship was destroyed",
	"m12_fail": "the Loom drank Aurelia's sun before the thread was cut",
}


const ANIMATICS := {
	"anim_01": {"title": "Hammerfall", "shots": [
		["anim_01_1", "Eleven years ago, in the last hour of the Frontier War, the flagship of the Skethra overlord fell burning into the Sun. The Solborn called it victory, and went home.", "hammer_fall", [1.0, 1.15, 0.0, 0.04]],
		["anim_01_2", "But the Hammer of Mars did not die in the fire. Something it carried woke, and took hold, and began to drink.", "sun_wound", [1.2, 1.0, 0.0, 0.0]],
		["anim_01_3", "Within a year, the light of the Sun had changed. Within five, the winters did not end. The astronomers called it the Wound, and they gave the Sun a decade.", "earth_winter", [1.0, 1.1, 0.03, 0.0]],
		["anim_01_4", "The Ephyri came then, the old drifters, who had seen suns die before. They did not offer rescue. They offered a heading. A blue world, far across the dark, that they named Aurelia.", "tide_ship", [1.0, 1.12, -0.03, 0.0]],
		["anim_01_5", "So the Solborn built a ship. Not a warship. A shipyard that could fly. A furnace, a city, a seed. Ten years in the building, at the Ceres yards. They named her Sovereign.", "slipway", [1.25, 1.0, 0.0, 0.02]],
		["anim_01_6", "On the day she left the slipway, there were eleven billion people under the Sun. She had room for one million.", "sovereign", [1.0, 1.2, 0.0, 0.0]],
	]},
	"anim_02": {"title": "The Last Convoy", "shots": [
		["anim_02_1", "The lottery had been drawn years before. Everyone knew their number. Almost no one had expected to hear it called so soon.", "crowd", [1.0, 1.1, 0.0, 0.03]],
		["anim_02_2", "On the equator, six arks stood fuelled on their towers. Each would lift a city into orbit. Each would lift only once.", "arks", [1.15, 1.0, 0.0, -0.04]],
		["anim_02_3", "Above them, between the Earth and the Sovereign, hung the wreckage of the old war, and the people who lived in it.", "wreck_field", [1.0, 1.15, 0.04, 0.0]],
	]},
	"anim_03": {"title": "Hammerfall", "shots": [
		["anim_03_1", "The Sovereign did not turn for the outer dark. Not yet. Admiral Hale took her sunward instead, down past the orbit of Venus, into the shadow of Mercury.", "mercury", [1.0, 1.15, 0.03, 0.0]],
		["anim_03_2", "She had put the Hammer into the Sun herself, eleven years before. She wanted to see what she had planted.", "sun_wound", [1.0, 1.25, 0.0, 0.0]],
	]},
	"anim_04": {"title": "The Drift", "shots": [
		["anim_04_1", "The Sovereign's first drift lasted nine days. When it ended, the Sun was a bright star behind her, one among thousands.", "drift", [1.0, 1.1, -0.04, 0.0]],
		["anim_04_2", "No Solborn ship had ever come so far. No chart described what lay ahead. Only the tide ship knew the way, and the Ephyri measured distance in lifetimes.", "tide_ship", [1.1, 1.0, 0.03, 0.0]],
		["anim_04_3", "A million people learned to live in corridors. Children were born who would never see a sky. The yards worked every shift.", "corridor", [1.0, 1.12, 0.0, 0.03]],
		["anim_04_4", "And in the cold bay, wrapped in every shield the engineers could devise, a piece of the thing that had killed the Sun sat in the dark, and hummed.", "fragment", [1.0, 1.3, 0.0, 0.0]],
	]},
	"anim_05": {"title": "Tidewrack", "shots": [
		["anim_05_1", "The Ephyri do not die as the Solborn do. When one grows old, it folds, and sinks, and from it rises something small and new that remembers a little of what it was.", "ephyra", [1.0, 1.15, 0.0, -0.03]],
		["anim_05_2", "But a rebirth needs a warm sea, and light. Where their suns were taken, the Ephyri simply stopped.", "tidewrack", [1.2, 1.0, 0.03, 0.0]],
		["anim_05_3", "What they left were pearls. The memory of a life, laid down layer upon layer. A city of forty million leaves a great many pearls. The Sovereign had come for three.", "pearl", [1.0, 1.25, 0.0, 0.0]],
	]},
	"anim_06": {"title": "The Web", "shots": [
		["anim_06_1", "Between Tidewrack and the birth sea lay the Drift proper. Forty light years without a living star. The Ephyri had crossed it once, fleeing. They had not gone back.", "drift", [1.0, 1.15, 0.04, 0.0]],
		["anim_06_2", "It was not empty. It had never been empty.", "web", [1.3, 1.0, 0.0, 0.0]],
	]},
	"anim_07": {"title": "Cutstrand", "shots": [
		["anim_07_1", "The Skethra had come to the Sun as conquerors, and the Solborn had learned to hate them as one hates a storm. No one had thought to ask what the storm was running from.", "skethra_fleet", [1.0, 1.12, -0.03, 0.0]],
		["anim_07_2", "The snare had cost the Sovereign ships and crews. In its wreckage, intelligence found something no one expected. A distress call. In Skethra.", "broken_moon", [1.15, 1.0, 0.0, 0.03]],
	]},
	"anim_08": {"title": "Deep Water", "shots": [
		["anim_08_1", "The weaver's records held a map of the web, anchor by anchor, strand by strand. It covered a third of the sky.", "web_map", [1.0, 1.2, 0.0, 0.0]],
		["anim_08_2", "The nearest anchor that could be reached, and cut, lay beyond the range of the Sovereign's tanks. Between her and the fuel she needed was a nebula the Ephyri called the Deeps.", "nebula", [1.1, 1.0, 0.04, 0.0]],
		["anim_08_3", "Speaker Tenn had been quiet since Tidewrack. On the night before the crossing, the Speaker asked the Admiral a question. If a thing must be given, is it not better given freely? Hale did not understand it until later.", "tide_ship", [1.0, 1.15, 0.0, 0.02]],
	]},
	"anim_09": {"title": "The Lantern Road", "shots": [
		["anim_09_1", "They held a funeral for a tide ship, with nothing to bury. The smallest Ephyri anyone had ever seen sat in the front row, and asked what a funeral was.", "ephyra", [1.0, 1.1, 0.0, 0.03]],
		["anim_09_2", "Then the Sovereign filled her tanks, and turned her bow toward the anchor.", "anchor_star", [1.25, 1.0, 0.0, 0.0]],
	]},
	"anim_10": {"title": "Brood War", "shots": [
		["anim_10_1", "Word travels down a web faster than light. By the time the star called Lantern had brightened by a tenth, every Skethra brood in the Drift knew that an anchor could die.", "web_map", [1.2, 1.0, 0.0, 0.0]],
		["anim_10_2", "The Loom Mother could not allow it to happen twice.", "skethra_fleet", [1.0, 1.25, 0.0, 0.0]],
	]},
	"anim_11": {"title": "Aurelia", "shots": [
		["anim_11_1", "The last drift was the shortest. Nobody slept.", "aurelia", [1.3, 1.0, 0.0, 0.03]],
	]},
	"anim_12": {"title": "Cut the Thread", "shots": [
		["anim_12_1", "That night the sea of Aurelia was bright enough to read by, from orbit. Ephyri ships rose through the clouds in their hundreds, unpractised and unafraid.", "sea_glow", [1.0, 1.15, 0.0, -0.03]],
		["anim_12_2", "In the Sovereign's yards, the welders worked through three shifts. In her cold bay, the Yardmaster finished the strangest thing he had ever built, and told no one what he thought the odds were.", "fragment", [1.2, 1.0, 0.0, 0.0]],
		["anim_12_3", "Up sun, the Great Loom turned in front of the dying star, and waited.", "great_loom", [1.0, 1.3, 0.0, 0.0]],
	]},
	"anim_13": {"title": "The Far Shore", "shots": [
		["anim_13_1", "The arks went down over nine days, to islands the Ephyri had chosen for them, in a shallow sea as warm as blood.", "landing", [1.0, 1.12, 0.0, 0.04]],
		["anim_13_2", "A million Solborn stood under a white sun and an open sky. Most of them wept. The children, who had never seen weather, hid from the rain.", "shore", [1.15, 1.0, 0.03, 0.0]],
		["anim_13_3", "The Sovereign did not land. She had never been meant to. She hangs there still, above the far shore, her yards cold and her lamps lit, where anyone who looks up can find her.", "sovereign_orbit", [1.0, 1.2, 0.0, 0.0]],
		["anim_13_4", "And far behind her, across the Drift, the web is letting go. Strand by strand. Star by star. Somewhere on the road back there is a small gold sun that a pilot named Lantern. And beyond it, perhaps, another. Older. Not yet quite cold.", "web_fading", [1.2, 1.0, 0.0, 0.0]],
		["anim_13_5", "But that is another drift.", "drift", [1.0, 1.1, 0.0, 0.0]],
	]},
}

static var _all: Dictionary = {}


## Every line in the game: id -> {speaker, text}.
static func all() -> Dictionary:
	if not _all.is_empty():
		return _all
	for row in COMMON:
		_all[row[0]] = {"speaker": row[1], "text": row[2]}
	for aid in ANIMATICS:
		for shot in ANIMATICS[aid]["shots"]:
			_all[shot[0]] = {"speaker": "narrator", "text": shot[1]}
	for mid in SD2Campaign.MISSIONS:
		var m := SD2Campaign.load_mission(mid)
		if m == null:
			continue
		for row in m.lines():
			_all[row[0]] = {"speaker": row[1], "text": row[2]}
	for row in SD2Barks.rows():
		_all[row[0]] = {"speaker": row[1], "text": row[2]}
	return _all


static func has(id: String) -> bool:
	return all().has(id)


static func text(id: String) -> String:
	return all().get(id, {}).get("text", "")


static func speaker(id: String) -> String:
	return all().get(id, {}).get("speaker", "")


static func speaker_info(speaker_id: String) -> Dictionary:
	if SPEAKERS.has(speaker_id):
		return SPEAKERS[speaker_id]
	return SD2Barks.VOICES.get(speaker_id, {})


static func clip_path(id: String) -> String:
	return DIR + id + ".ogg"


## Every id whose name is `stem` plus _1, _2 ... (for rotating variants).
static func variants(stem: String) -> Array:
	var out: Array = []
	var i := 1
	while all().has("%s_%d" % [stem, i]):
		out.append("%s_%d" % [stem, i])
		i += 1
	return out
