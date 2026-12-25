## Mission 7 -- Cutstrand.  A brood of Skethra exiles, the Unspun, is
## being hunted down by the Loom.  Second choice: shelter them, or stand
## off and salvage what is left.  Either way, the truth about the web.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m07_cutstrand", "title": "Cutstrand", "act": 2, "number": 7,
		"place": "The Cutstrand, a broken moon", "date": "Drift day 66",
		"summary": "Skethra are killing Skethra over a broken moon. Decide whether the hunted are worth saving.",
		"animatic": "anim_07", "brief": ["m07_brief_1", "m07_brief_2", "m07_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "moon": Vector3(40, -30, -150), "broods": Vector3(20, 0, -90), "loom_a": Vector3(150, 10, -120),
			"loom_b": Vector3(-120, 0, -140), "loom_c": Vector3(60, 30, 60), "rubble": Vector3(-30, -6, -40), "core": Vector3(26, -2, -96),
		},
		"start": {"resources": 900, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 12, "bomber": 6, "corvette": 6, "frigate": 3, "salvager": 2, "harvester": 4, "research_ship": 1}, "at": "sovereign", "spread": 7.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "sovereign", "spread": 5.0, "order": ["guard", "sovereign"]},
			{"tag": "rubble", "side": "neutral", "people": "none", "ships": {"asteroid_field": 2}, "at": "rubble", "spread": 30.0},
			{"tag": "broods", "side": "neutral", "people": "unspun", "ships": {"brood_ship": 4}, "at": "broods", "spread": 10.0, "order": ["hold"]},
			{"tag": "unspun", "side": "neutral", "people": "unspun", "ships": {"frigate": 2, "corvette": 5}, "at": "broods", "spread": 12.0, "order": ["guard", "broods"]},
			{"tag": "hunt0", "side": "enemy", "people": "skethra", "ships": {"interceptor": 8, "frigate": 2}, "at": "loom_a", "spread": 9.0, "order": ["attack", "broods"]},
		]},
		"objectives": {
			"decide": {"text": "Decide the fate of the Unspun"},
			"shelter": {"text": "Protect the brood ships (at least two must live)"},
			"all_broods": {"text": "Save all four brood ships", "kind": "secondary"},
			"stand_off": {"text": "Hold position. Do not interfere."},
			"core": {"text": "Salvage the data core from the brood wreck"},
			"hunters": {"text": "Destroy the Loom hunters"},
			"ions": {"text": "Research ion cannons", "kind": "secondary"},
		},
	}


func _loom(tag: String, at: String, ships: Dictionary, target: String) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 9.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "broods", 7.0], ["say", "m07_open_1"], ["say", "m07_open_2"], ["say", "m07_thess_1"], ["say", "m07_thess_2"],
			["say", "m07_open_3"], ["say", "m07_open_4"], ["wait_said"], ["letterbox", false], ["objective", "decide"], ["objective", "ions"],
			["choice", "unspun", "m07_choice", [["shelter", "Shelter the Unspun"], ["leave", "Stand off and salvage the wrecks"]]]]},
		{"id": "ions_done", "when": {"researched": "ion_cannons"}, "do": [["complete", "ions"], ["say", "m07_ions"]]},
		# --- shelter
		{"id": "shelter", "when": {"flag": ["unspun", "shelter"], "beat": "open"}, "do": [
			["complete", "decide"], ["hand_over", "broods", "ally"], ["hand_over", "unspun", "ally"], ["mood", "battle"],
			["say", "m07_shelter_1"], ["say", "m07_shelter_2"], ["objective", "shelter"], ["objective", "all_broods"], ["ping", "broods", "broods", "Brood ships"],
			["wait", 40.0], ["spawn", _loom("hunt1", "loom_b", {"interceptor": 10, "bomber": 6, "frigate": 3}, "broods")], ["say", "m07_shelter_3"],
			["wait", 110.0], ["spawn", _loom("hunt2", "loom_a", {"corvette": 8, "frigate": 4, "ion_frigate": 2}, "broods")], ["say", "m07_shelter_4"],
			["wait", 110.0], ["spawn", _loom("hunt3", "loom_c", {"interceptor": 12, "bomber": 8, "frigate": 4, "destroyer": 1}, "broods")], ["say", "m07_shelter_5"], ["var", "last_wave", 1]]},
		{"id": "brood_lost", "bad": true, "when": {"beat": "shelter", "lost_min": ["broods", 1]}, "do": [["fail", "all_broods"], ["say_now", "m07_brood_lost"]]},
		{"id": "broods_gone", "bad": true, "when": {"beat": "shelter", "lost_min": ["broods", 3]}, "do": [["fail", "shelter"], ["lose", "m07_fail"]]},
		{"id": "sheltered", "when": {"var_min": ["last_wave", 1], "all": [{"dead": "hunt0"}, {"dead": "hunt1"}, {"dead": "hunt2"}, {"dead": "hunt3"}]}, "do": [
			["complete", "shelter"], ["call", "tally_broods"], ["unping", "broods"], ["mood", "calm"],
			["say", "m07_saved_1"], ["say", "m07_saved_2"], ["hand_over", "unspun", "player"], ["grant", {"tech": ["web_mines", "strand_cutters"]}],
			["say", "m07_saved_3"], ["wait_said"], ["run", "truth"]]},
		# --- leave
		{"id": "leave", "when": {"flag": ["unspun", "leave"], "beat": "open"}, "do": [
			["complete", "decide"], ["say", "m07_leave_1"], ["say", "m07_thess_3"], ["objective", "stand_off"], ["timer", "dying", 120.0, "Brood ships failing"],
			["spawn", _loom("hunt1", "loom_b", {"interceptor": 10, "bomber": 8, "frigate": 3}, "broods")],
			["wait", 50.0], ["say", "m07_leave_2"], ["wait", 40.0], ["say", "m07_leave_3"]]},
		{"id": "left", "when": {"beat": "leave", "timer_done": "dying"}, "do": [
			["complete", "stand_off"], ["remove", "broods"], ["remove", "unspun"], ["mood", "battle"],
			["spawn", {"tag": "wreck", "side": "neutral", "people": "unspun", "ships": {"derelict_field": 1}, "at": "broods", "spread": 12.0}],
			["spawn", {"tag": "core", "side": "neutral", "people": "unspun", "ships": {"data_core": 1}, "at": "core"}],
			["order", "hunt0", ["attack", "sovereign"]], ["order", "hunt1", ["attack", "sovereign"]],
			["say", "m07_leave_4"], ["say", "m07_leave_5"], ["objective", "hunters"], ["objective", "core"], ["ping", "core", "core", "Data core"]]},
		{"id": "left_hunters", "when": {"beat": "left", "all": [{"dead": "hunt0"}, {"dead": "hunt1"}]}, "do": [["complete", "hunters"], ["grant", {"resources": 2200}], ["say", "m07_leave_6"]]},
		{"id": "core_home", "when": {"beat": "left", "captured": "core", "obj_done": "hunters"}, "do": [
			["complete", "core"], ["unping", "core"], ["mood", "calm"], ["say", "m07_core_1"], ["grant", {"tech": ["strand_cutters"]}], ["wait_said"], ["run", "truth"]]},
		# --- the truth, from Thess or from the core
		{"id": "truth", "do": [["letterbox", true], ["camera", "moon", 8.0]]},
		{"id": "truth_thess", "when": {"beat": "truth", "flag": ["unspun", "shelter"]}, "do": [
			["say", "m07_truth_t1"], ["say", "m07_truth_t2"], ["say", "m07_truth_t3"], ["say", "m07_truth_hale"], ["say", "m07_truth_t4"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "truth_core", "when": {"beat": "truth", "flag": ["unspun", "leave"]}, "do": [
			["say", "m07_truth_c1"], ["say", "m07_truth_c2"], ["say", "m07_truth_c3"], ["say", "m07_truth_hale"], ["say", "m07_truth_c4"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "tally_broods":
		var saved: int = story.world.alive("broods")
		story.flags["broods_saved"] = saved
		if saved == 4:
			story._set_objective("all_broods", "done")


func lines() -> Array:
	return [
		["m07_brief_1", "marrow", "We have come out of the drift on top of a battle, and for once it is not ours. Skethra are killing Skethra over a broken moon."],
		["m07_brief_2", "marrow", "One side is the Loom. The other flies no web marks at all. They are slow, they are losing, and they are screaming on every band for anyone to hear."],
		["m07_brief_3", "hale", "We owe the Skethra nothing but a dead world. But I would like to know why the Loom wants these ones dead so badly. Take us in close and keep the guns warm."],
		["m07_open_1", "kettle", "Four big hulls in the middle, fat as freighters. Brood ships. The escorts around them are being cut to pieces."],
		["m07_open_2", "marrow", "They are hailing us. Us, specifically. Putting it through."],
		["m07_thess_1", "thess", "Solborn ship. I am Thess. I was a weaver of the Loom. I cut my own strand, and those who followed me cut theirs. We are the Unspun."],
		["m07_thess_2", "thess", "My ships carry eggs, not guns. Forty thousand unhatched. The Loom Mother does not forgive a cut thread. Stand with us, and what I know of her web is yours. Stand aside, and watch how she ends things."],
		["m07_open_3", "tenn", "We know the Unspun. They stopped the killing of one sea. Only one. But they stopped."],
		["m07_open_4", "marrow", "Or we wait ten minutes and take what we want from the wrecks. Four brood ships is a great deal of salvage, and a dead weaver's computer tells no lies. I only mention it."],
		["m07_choice", "hale", "It is a hard sum either way. Lantern, your call. Do we shelter them?"],
		["m07_ions", "voss", "Ion cannon research is complete. Mount them on a frigate and you have a blade that will open a capital ship from end to end."],
		["m07_shelter_1", "hale", "Thess, this is Admiral Hale of the Sovereign. Bring your brood ships in behind my line. Fleet, those hulls are ours now. Defend them."],
		["m07_shelter_2", "thess", "Then we are in your web, Solborn. Strange. It does not pull."],
		["m07_shelter_3", "marrow", "Second hunting group, coming around the moon. Bombers. They want the brood ships, not us."],
		["m07_shelter_4", "kettle", "More of them, and heavy. I count ion frigates. Do not let those get a line on the broods."],
		["m07_shelter_5", "thess", "She has sent a destroyer for forty thousand eggs. That is how much she fears a cut thread. This is the last of them, Solborn. Hold."],
		["m07_brood_lost", "thess", "A brood ship is gone. Ten thousand, unhatched. I felt them go."],
		["m07_fail", "thess", "The broods are dead. There is nothing left to shelter. You should have stood aside, Solborn."],
		["m07_saved_1", "kettle", "Field is clear. I just fought beside spiders. I am going to need a minute."],
		["m07_saved_2", "thess", "You have bought forty thousand lives you will never meet. I pay my debts. My warriors are yours, and so is what I stole from the Loom."],
		["m07_saved_3", "voss", "The labs are getting Skethra schematics. Web mines. And something they call a strand cutter. Admiral, this changes what we can build."],
		["m07_leave_1", "hale", "Sovereign to all ships. Hold position. We do not engage."],
		["m07_thess_3", "thess", "So. You weave like she does after all. Watch closely, Solborn. Learn how it is done."],
		["m07_leave_2", "kettle", "Two brood ships are gone. They are not even shooting back. Admiral, I have a clear run at those bombers."],
		["m07_leave_3", "hale", "Hold, Kettle. That is an order. I do not like it any better than you do."],
		["m07_leave_4", "marrow", "That is the last brood ship. The Loom hunters are turning toward us now. They do not leave witnesses."],
		["m07_leave_5", "hale", "Now we fight. All wings, engage. Salvage teams, there is a data core in that wreck. I want it."],
		["m07_leave_6", "voss", "Hunters are finished, and the wrecks are rich. We will not want for ore this month. I am not proud of how we came by it."],
		["m07_core_1", "marrow", "Core is aboard and it is intact. A weaver's own records. Give me a moment. Oh. Oh, that is ugly."],
		["m07_truth_t1", "thess", "Hear it, then. The web is not a weapon. It is a larder. Every anchor drinks a sun, and the web carries that fire to the Loom Mother's nest."],
		["m07_truth_t2", "thess", "Our own sun was the first. We wove the first anchor to save it, and the anchor ate it instead. She called that a beginning."],
		["m07_truth_t3", "thess", "She believes that when every star is drunk, the web will still be warm, and the brood will live in it forever. Your Sun was one more cup."],
		["m07_truth_hale", "hale", "Then it can be stopped. If an anchor can be woven, it can be cut."],
		["m07_truth_t4", "thess", "One was cut, once. By me. It is why I am hunted. I will show you where the next one hangs."],
		["m07_truth_c1", "marrow", "This was a weaver named Thess. A defector. And these are the Loom's own working records."],
		["m07_truth_c2", "marrow", "The web is not a weapon. It is a larder. Every anchor drinks a sun and sends the fire down the strands to one place. Her nest."],
		["m07_truth_c3", "marrow", "She means to drink every star there is and live in the warmth of the web forever. Our Sun was one more cup, Admiral."],
		["m07_truth_c4", "marrow", "This Thess cut one, once. The method is in here, and a chart to another anchor, not far. It is a pity we cannot ask him anything else."],
	]
