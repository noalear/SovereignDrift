## Mission 9 -- The Lantern Road.  A living star with a Loom anchor
## feeding on it.  The fleet's first attack: break the three tethers,
## kill the anchor, and watch a sun come back.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m09_lantern_road", "title": "The Lantern Road", "act": 3, "number": 9,
		"place": "Anchor over the star Kettle named Lantern", "date": "Drift day 104",
		"summary": "Strike a working Loom anchor: destroy its three tethers, then the anchor itself. Prove a sun can be saved.",
		"animatic": "anim_09", "brief": ["m09_brief_1", "m09_brief_2", "m09_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "anchor": Vector3(0, 0, -190), "tether_a": Vector3(-90, 20, -130), "tether_b": Vector3(96, -10, -140),
			"tether_c": Vector3(10, 40, -250), "yard": Vector3(130, 0, -40), "rocks": Vector3(-50, -6, 40), "reinforce": Vector3(-160, 0, -220), "star": Vector3(0, -60, -420),
		},
		"start": {"resources": 1500, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 14, "bomber": 8, "corvette": 6, "frigate": 5, "ion_frigate": 2, "salvager": 2, "repair_corvette": 2, "harvester": 4, "refinery": 1, "research_ship": 1}, "at": "sovereign", "spread": 8.0},
			{"tag": "rocks", "side": "neutral", "people": "none", "ships": {"asteroid_field": 2}, "at": "rocks", "spread": 30.0},
			{"tag": "anchor", "side": "enemy", "people": "skethra", "ships": {"anchor": 1}, "at": "anchor"},
			{"tag": "tether_a", "side": "enemy", "people": "skethra", "ships": {"tether": 1, "frigate": 3, "corvette": 6, "platform": 4}, "at": "tether_a", "spread": 9.0, "order": ["guard", "tether_a"]},
			{"tag": "tether_b", "side": "enemy", "people": "skethra", "ships": {"tether": 1, "frigate": 3, "ion_frigate": 2, "platform": 4}, "at": "tether_b", "spread": 9.0, "order": ["guard", "tether_b"]},
			{"tag": "tether_c", "side": "enemy", "people": "skethra", "ships": {"tether": 1, "frigate": 4, "destroyer": 1, "platform": 6}, "at": "tether_c", "spread": 9.0, "order": ["guard", "tether_c"]},
			{"tag": "loomship", "side": "enemy", "people": "skethra", "ships": {"carrier": 1}, "at": "yard", "order": ["hold"]},
			{"tag": "loom_guard", "side": "enemy", "people": "skethra", "ships": {"interceptor": 12, "corvette": 4}, "at": "yard", "spread": 8.0, "order": ["guard", "loomship"]},
		]},
		"objectives": {
			"destroyers": {"text": "Research the capital chassis and build a destroyer", "kind": "secondary"},
			"tethers": {"text": "Destroy the three tethers that shield the anchor (0 of 3)"},
			"anchor": {"text": "Destroy the anchor"},
			"loomship": {"text": "Capture the Loom carrier with salvage corvettes", "kind": "secondary"},
		},
	}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "anchor", 8.0], ["invulnerable", "anchor", true],
			["say", "m09_open_1"], ["say", "m09_open_2"]]},
		{"id": "open_thess", "when": {"beat": "open", "flag": ["unspun", "shelter"]}, "do": [["say", "m09_open_thess"], ["wait_said"], ["run", "open_2"]]},
		{"id": "open_marrow", "when": {"beat": "open", "not_flag": ["unspun", "shelter"]}, "do": [["say", "m09_open_marrow"], ["wait_said"], ["run", "open_2"]]},
		{"id": "open_2", "do": [
			["say", "m09_open_3"], ["wait_said"], ["letterbox", false], ["objective", "tethers"], ["objective", "destroyers"], ["objective", "loomship"],
			["ping", "ta", "tether_a", "Tether"], ["ping", "tb", "tether_b", "Tether"], ["ping", "tc", "tether_c", "Tether"], ["ping", "ls", "loomship", "Loom carrier"]]},
		# the Loom does not wait to be besieged: sorties until the shield falls
		{"id": "sortie_1", "when": {"after": ["open_2", 210.0], "not_beat": "t3"}, "do": [
			["spawn", {"tag": "sortie1", "side": "enemy", "people": "skethra", "ships": {"interceptor": 10, "bomber": 6}, "at": "reinforce", "spread": 8.0, "order": ["attack", "sovereign"], "jump_in": true}],
			["say", "m09_sortie_1"]]},
		{"id": "sortie_2", "when": {"after": ["sortie_1", 240.0], "not_beat": "t3"}, "do": [
			["spawn", {"tag": "sortie2", "side": "enemy", "people": "skethra", "ships": {"interceptor": 12, "bomber": 8, "corvette": 4}, "at": "reinforce", "spread": 8.0, "order": ["attack", "sovereign"], "jump_in": true}],
			["say", "m09_sortie_2"]]},
		{"id": "sortie_3", "when": {"after": ["sortie_2", 260.0], "not_beat": "t3"}, "do": [
			["spawn", {"tag": "sortie3", "side": "enemy", "people": "skethra", "ships": {"interceptor": 12, "bomber": 8, "frigate": 3}, "at": "reinforce", "spread": 8.0, "order": ["attack", "sovereign"], "jump_in": true}]]},
		{"id": "destroyer_built", "when": {"researched": "capital_hulls", "built": ["destroyer", 1]}, "do": [["complete", "destroyers"], ["say", "m09_destroyer"]]},
		{"id": "loomship_taken", "when": {"captured": "loomship"}, "do": [["complete", "loomship"], ["unping", "ls"], ["flag", "loomship", "taken"], ["say", "m09_loomship_1"], ["say", "m09_loomship_2"]]},
		{"id": "loomship_dead", "bad": true, "when": {"dead": "loomship", "not_beat": "loomship_taken"}, "do": [["fail", "loomship"], ["unping", "ls"]]},
		{"id": "t1", "when": {"var_min": ["tethers", 1]}, "do": [["retext", "tethers", "Destroy the three tethers that shield the anchor (1 of 3)"], ["say", "m09_t1"]]},
		{"id": "t2", "when": {"var_min": ["tethers", 2]}, "do": [
			["retext", "tethers", "Destroy the three tethers that shield the anchor (2 of 3)"], ["say", "m09_t2"],
			["spawn", {"tag": "relief", "side": "enemy", "people": "skethra", "ships": {"interceptor": 14, "bomber": 8, "frigate": 4, "destroyer": 1}, "at": "reinforce", "spread": 10.0, "order": ["attack", "sovereign"], "jump_in": true}],
			["say", "m09_relief"]]},
		{"id": "t3", "when": {"var_min": ["tethers", 3]}, "do": [
			["complete", "tethers"], ["unping", "ta"], ["unping", "tb"], ["unping", "tc"], ["invulnerable", "anchor", false],
			["say_now", "m09_t3"], ["say", "m09_anchor_1"], ["objective", "anchor"], ["ping", "anchor", "anchor", "The anchor"]]},
		{"id": "anchor_half", "when": {"beat": "t3", "hp_below": ["anchor", 0.5]}, "do": [["say", "m09_ashka_1"], ["say", "m09_anchor_2"]]},
		{"id": "anchor_dead", "when": {"beat": "t3", "dead": "anchor"}, "do": [
			["complete", "anchor"], ["unping", "anchor"], ["call", "tally"], ["letterbox", true], ["camera", "star", 10.0], ["sfx", "anchor_break", "anchor"], ["mood", "calm"],
			["wait", 3.0], ["say", "m09_end_1"], ["say", "m09_end_2"], ["say", "m09_end_3"], ["say", "m09_end_4"], ["say", "m09_end_5"], ["say", "m09_end_6"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func watch(story: Node) -> void:
	var n := 0
	for t in ["tether_a", "tether_b", "tether_c"]:
		if story.world.count_hull(t, "tether") == 0:
			n += 1
	story.vars["tethers"] = n


func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "tally" and story.objectives["loomship"].state == "active":
		story._set_objective("loomship", "failed")


func lines() -> Array:
	return [
		["m09_brief_1", "narrator", "For three months the Sovereign had run. From the Sun, from the wreckers, from the web. Her people had learned to sleep through alarms."],
		["m09_brief_2", "narrator", "Now she came out of the long drift before a living star, small and gold, with a ring of black iron hung in front of it like a hand across a lamp. For the first time, the Sovereign had not come to hide."],
		["m09_brief_3", "hale", "This is what killed the Sun. One of these, eleven years ago, and we did not know to look. Today we know. Three tethers feed it and shield it. Break all three, and the anchor is just a target. I want it dead."],
		["m09_open_1", "kettle", "Look at that star. Gold. I had forgotten they came in gold. I am calling it Lantern, and nobody is going to stop me."],
		["m09_open_2", "tenn_young", "It is being eaten. I can hear it. It is like someone humming with a hand over their mouth."],
		["m09_open_thess", "thess", "The tethers bind the anchor to the star and carry its shield. I cut one such knot alone, with nine ships. You have a fleet. Strike the tethers in any order, but strike them all."],
		["m09_open_marrow", "marrow", "Going by the dead weaver's records, the tethers carry the anchor's shield. Take all three and it is naked. He did it once with nine ships. I would like to have asked him how."],
		["m09_open_3", "hale", "There is a Loom carrier fitting out at that yard, half crewed. Marrow wants it. If the salvage teams can take it whole, so do I."],
		["m09_destroyer", "voss", "Admiral, the destroyer Resolute is clear of the bay. First capital ship ever built in the drift. She is yours."],
		["m09_loomship_1", "marrow", "Salvage teams have the carrier. Crew have abandoned her. She is ours, web marks and all."],
		["m09_loomship_2", "voss", "A Loom carrier. Give me a week and a great deal of paint."],
		["m09_sortie_1", "kettle", "Strike craft coming off the Loom yards, straight for the Sovereign. They are not going to sit and watch us cut their strings."],
		["m09_sortie_2", "marrow", "Another sortie, bigger than the last. They will keep coming until that shield is down."],
		["m09_t1", "marrow", "First tether is down. The anchor's shield just flickered."],
		["m09_t2", "marrow", "Second tether is gone. One left. The anchor is drawing harder on it, and it is showing the strain."],
		["m09_relief", "kettle", "Jump signatures behind us. A relief force, and they have a destroyer with them. Somebody watch the Sovereign."],
		["m09_t3", "marrow", "Third tether is down! Shield has collapsed. The anchor is open."],
		["m09_anchor_1", "hale", "All ships, all guns, the anchor. Lance frigates, cut it in half."],
		["m09_ashka_1", "ashka", "Stop. You do not know what you unpick. Ten thousand years of weaving. The brood beyond the death of stars. You would end eternity for one small sun."],
		["m09_anchor_2", "hale", "For every small sun. Keep firing."],
		["m09_end_1", "marrow", "The anchor is breaking up. The strand is going dark, all the way down the line."],
		["m09_end_2", "kettle", "The star. Look at the star. It is getting brighter. I am not imagining that."],
		["m09_end_3", "tenn_young", "The humming has stopped. It is singing. It is quite loud, really."],
		["m09_end_4", "hale", "It can be undone. Marrow. If we went back. If we cut the anchor in the Sun."],
		["m09_end_5", "marrow", "It is eleven years deep, Admiral, and we are three months away. I have run it every way I can. I am sorry. Not that sea."],
		["m09_end_6", "hale", "Then the next one. Set course for Aurelia. We are done running."],
	]
