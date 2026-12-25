## Mission 6 -- The Web.  Torn out of the drift by a Loom snare.  Four
## anchor spinners hold the Sovereign in place while reelers drag her
## ships away.  Cut all four strands to jump.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m06_the_web", "title": "The Web", "act": 2, "number": 6,
		"place": "A snare node, deep in the Drift", "date": "Drift day 58",
		"summary": "The Sovereign is caught in a Loom snare. Destroy the four spinners that hold her before the web closes.",
		"animatic": "anim_06", "brief": ["m06_brief_1", "m06_brief_2"],
		"mood": "battle",
		"points": {
			"sovereign": Vector3(0, 0, 0), "north": Vector3(0, 12, -120), "east": Vector3(124, -8, 10), "south": Vector3(-10, -14, 126),
			"west": Vector3(-122, 10, -6), "reel_a": Vector3(70, 30, -70), "reel_b": Vector3(-80, -20, 80), "debris": Vector3(30, 0, 34),
		},
		"start": {"resources": 700, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 12, "bomber": 4, "corvette": 6, "salvager": 2, "harvester": 3, "research_ship": 1}, "at": "sovereign", "spread": 7.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "sovereign", "spread": 5.0, "order": ["guard", "sovereign"]},
			{"tag": "debris", "side": "neutral", "people": "none", "ships": {"debris_field": 1}, "at": "debris", "spread": 16.0},
			{"tag": "spin_n", "side": "enemy", "people": "skethra", "ships": {"anchor_spinner": 1, "frigate": 2, "corvette": 4}, "at": "north", "spread": 8.0, "order": ["guard", "north"]},
			{"tag": "spin_e", "side": "enemy", "people": "skethra", "ships": {"anchor_spinner": 1, "frigate": 2, "interceptor": 8}, "at": "east", "spread": 8.0, "order": ["guard", "east"]},
			{"tag": "spin_s", "side": "enemy", "people": "skethra", "ships": {"anchor_spinner": 1, "frigate": 3, "corvette": 4}, "at": "south", "spread": 8.0, "order": ["guard", "south"]},
			{"tag": "spin_w", "side": "enemy", "people": "skethra", "ships": {"anchor_spinner": 1, "frigate": 3, "bomber": 6}, "at": "west", "spread": 8.0, "order": ["guard", "west"]},
		]},
		"objectives": {
			"strands": {"text": "Destroy the four anchor spinners (0 of 4)"},
			"frigates": {"text": "Research the frigate chassis and build two frigates", "kind": "secondary"},
			"reelers": {"text": "Stop the reelers dragging ships away", "kind": "secondary"},
			"jump": {"text": "Survive until the drive spins back up"},
		},
	}


func _reelers(tag: String, at: String, n: int) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": {"reeler": n, "interceptor": n * 2}, "at": at, "spread": 7.0, "order": ["capture", "fleet"], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 0.5}, "do": [
			["letterbox", true], ["sfx", "snare", "sovereign"], ["camera", "sovereign", 6.0], ["hazard", "snare", {"hull_per_minute": 0.012}],
			["say", "m06_open_1"], ["say", "m06_open_2"], ["say", "m06_open_3"], ["say", "m06_ashka_1"], ["say", "m06_ashka_2"], ["wait_said"],
			["letterbox", false], ["say", "m06_open_4"], ["objective", "strands"], ["objective", "frigates"],
			["ping", "n", "north", "Spinner"], ["ping", "e", "east", "Spinner"], ["ping", "s", "south", "Spinner"], ["ping", "w", "west", "Spinner"]]},
		{"id": "frigates_done", "when": {"researched": "frigate_hulls", "built": ["frigate", 2]}, "do": [["complete", "frigates"], ["say", "m06_frigates"]]},
		{"id": "reel_1", "when": {"t": 100.0}, "do": [["spawn", _reelers("reel1", "reel_a", 3)], ["say_now", "m06_reel_1"], ["say", "m06_reel_2"], ["objective", "reelers"]]},
		{"id": "reel_2", "when": {"t": 260.0}, "do": [["spawn", _reelers("reel2", "reel_b", 4)], ["say", "m06_reel_3"]]},
		{"id": "reel_3", "when": {"t": 420.0}, "do": [["spawn", _reelers("reel3", "reel_a", 5)]]},
		{"id": "taken", "bad": true, "when": {"var_min": ["dragged", 3]}, "do": [["fail", "reelers"], ["say", "m06_taken"]]},
		{"id": "cut_1", "when": {"var_min": ["cut", 1]}, "do": [["retext", "strands", "Destroy the four anchor spinners (1 of 4)"], ["say", "m06_cut_1"]]},
		{"id": "cut_2", "when": {"var_min": ["cut", 2]}, "do": [["retext", "strands", "Destroy the four anchor spinners (2 of 4)"], ["say", "m06_cut_2"], ["say", "m06_ashka_3"]]},
		{"id": "cut_3", "when": {"var_min": ["cut", 3]}, "do": [
			["retext", "strands", "Destroy the four anchor spinners (3 of 4)"], ["say", "m06_cut_3"],
			["spawn", {"tag": "tight", "side": "enemy", "people": "skethra", "ships": {"interceptor": 12, "bomber": 6, "frigate": 4}, "at": "reel_b", "spread": 9.0, "order": ["attack", "sovereign"], "jump_in": true}]]},
		{"id": "cut_4", "when": {"var_min": ["cut", 4]}, "do": [
			["complete", "strands"], ["hazard", "snare", {"hull_per_minute": 0.0}], ["unping", "n"], ["unping", "e"], ["unping", "s"], ["unping", "w"],
			["call", "tally_reelers"], ["say_now", "m06_free_1"], ["say", "m06_free_2"], ["objective", "jump"], ["timer", "spin", 90.0, "Drift drive"]]},
		{"id": "away", "when": {"timer_done": "spin"}, "do": [
			["complete", "jump"], ["letterbox", true], ["camera", "sovereign", 6.0], ["sfx", "jump_charge", "sovereign"],
			["say", "m06_end_1"], ["say", "m06_end_2"], ["say", "m06_end_3"], ["wait_said"], ["sfx", "jump_out", "sovereign"], ["wait", 2.0], ["win"]]},
		{"id": "hull_warn", "bad": true, "when": {"hp_below": ["sovereign", 0.5]}, "do": [["say_now", "m06_hull_1"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func watch(story: Node) -> void:
	var cut := 0
	for t in ["spin_n", "spin_e", "spin_s", "spin_w"]:
		if story.world.count_hull(t, "anchor_spinner") == 0:
			cut += 1
	story.vars["cut"] = cut
	story.vars["dragged"] = story.world.captured_by_enemy()


func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "tally_reelers" and story.objectives["reelers"].state == "active":
		story._set_objective("reelers", "done")


func lines() -> Array:
	return [
		["m06_brief_1", "narrator", "The drift is not a place. It is a falling. For nineteen days the Sovereign fell between the stars with her million souls asleep in shifts, and no one aboard felt her move."],
		["m06_brief_2", "narrator", "On the nineteenth day, something caught her."],
		["m06_open_1", "voss", "Drive has dropped out! We did not do that. Something has reached into the drift and pulled us out of it."],
		["m06_open_2", "marrow", "Four sources, all around us, and lines of force between them. We are sitting in the middle of a net."],
		["m06_open_3", "tenn", "A snare. They are strung across every current we could have taken. The Loom Mother has been waiting for us to choose one."],
		["m06_ashka_1", "ashka", "Solborn. You carry my strand in your belly, and it has sung to me across every league you ran. Did you think the web had an edge?"],
		["m06_ashka_2", "ashka", "Be still. Struggling only tires the meat."],
		["m06_open_4", "hale", "The snare is pulling at the hull, and it will not stop. Four spinners hold it. Kill all four and we can jump. Fleet, pick one and go."],
		["m06_frigates", "voss", "Frigates are away. Real ships, at last, with real armour. They will stand in a line of battle and stay there."],
		["m06_reel_1", "kettle", "New contacts, small and fast. They are not shooting. They are throwing lines on our ships and hauling them off."],
		["m06_reel_2", "marrow", "Reelers. They take crews alive. I would rather not tell you what for. Kill the reelers and the lines go slack."],
		["m06_reel_3", "kettle", "More reelers inbound. Watch the harvesters, they love the slow ones."],
		["m06_taken", "hale", "We have lost three ships to the reelers. Three crews. Mark their names, Marrow. We will be asking for them back."],
		["m06_cut_1", "voss", "One strand is cut. The pull on the hull just dropped by a quarter. Three more."],
		["m06_cut_2", "voss", "Second spinner is gone. Halfway. The old girl is breathing easier."],
		["m06_ashka_3", "ashka", "You bite. Good. My brood son said your kind only begged. I will weave you tighter."],
		["m06_cut_3", "marrow", "Three down. She is throwing everything she has left in this node at the Sovereign. One more spinner, quickly."],
		["m06_free_1", "voss", "That is all four! The snare is down. Drive is spinning back up. Give me ninety seconds."],
		["m06_free_2", "hale", "All ships, fall back on the Sovereign and hold. Nobody gets left in this place."],
		["m06_hull_1", "voss", "Hull stress is past the red line. The snare is pulling her frames apart. Cut those strands, or there will be nothing left to jump."],
		["m06_end_1", "ashka", "Run, then. Every thread you follow leads to me. I am patient. I have eaten suns."],
		["m06_end_2", "hale", "Marrow. She tracked the fragment. Can she still?"],
		["m06_end_3", "marrow", "Voss has it wrapped in a lattice from the first pearl. It is quiet for now. But she does not need to track us any more, Admiral. She knows where we are going."],
	]
