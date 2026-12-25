## Mission 2 -- The Last Convoy.  High orbit over Earth.  Six arks climb
## out of the well ahead of a storm front; every one that docks is a city
## saved.  Fail forward: the count rides with the campaign.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m02_last_convoy", "title": "The Last Convoy", "act": 1, "number": 2,
		"place": "High orbit, Earth", "date": "Year 11 after Hammerfall, day 9",
		"summary": "Six arks are climbing from Earth. Screen them to the Sovereign before the storm front arrives.",
		"animatic": "anim_02", "brief": ["m02_brief_1", "m02_brief_2", "m02_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "earth": Vector3(0, -140, 60), "climb_a": Vector3(-30, -60, 50),
			"climb_b": Vector3(20, -64, 62), "climb_c": Vector3(46, -58, 30), "luna": Vector3(-150, 10, -40),
			"wreck_a": Vector3(-90, 0, 40), "wreck_b": Vector3(100, 6, 70), "wreck_c": Vector3(60, -20, -90),
			"sunward": Vector3(0, 0, -200), "shadow": Vector3(0, 6, 18),
		},
		"start": {"resources": 900, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 8, "harvester": 2, "research_ship": 1}, "at": "shadow", "spread": 5.0},
			{"tag": "debris", "side": "neutral", "people": "none", "ships": {"debris_field": 2}, "at": "wreck_a", "spread": 40.0},
		]},
		"objectives": {
			"corvettes": {"text": "Research the corvette chassis and build three corvettes", "kind": "secondary"},
			"arks": {"text": "Bring the arks to the Sovereign (at least three of six)"},
			"storm": {"text": "Recall the fleet into the Sovereign's shadow before the front hits"},
			"all_arks": {"text": "Lose no arks", "kind": "secondary"},
		},
	}


func _ark(tag: String, at: String, people_name: String) -> Dictionary:
	return {"tag": tag, "side": "ally", "people": "solborn", "ships": {"ark": 1}, "at": at, "order": ["dock", "sovereign"], "name": people_name}


func _wave(tag: String, at: String, target: String, n: int, corv: int) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "wreckers", "ships": {"interceptor": n, "corvette": corv}, "at": at, "spread": 8.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "earth", 6.0], ["say", "m02_open_1"], ["say", "m02_open_2"], ["wait_said"],
			["letterbox", false], ["say", "m02_open_3"], ["objective", "arks"], ["objective", "all_arks"], ["objective", "corvettes"],
			["timer", "front", 780.0, "Storm front"], ["hazard", "flare", {"strength": 0.05, "from": "sunward", "seconds": 780.0}],
			["wait", 20.0], ["run", "ark_1"]]},
		{"id": "ark_1", "do": [
			["spawn", _ark("ark1", "climb_a", "Cormorant")], ["spawn", _ark("ark2", "climb_b", "Halcyon")],
			["ping", "arks", "climb_a", "Arks climbing"], ["say", "m02_ark_1"], ["say", "m02_ark_2"]]},
		{"id": "corvettes_done", "when": {"researched": "corvette_frames", "built": ["corvette", 3]}, "do": [["complete", "corvettes"], ["say", "m02_corvettes"]]},
		{"id": "wave_1", "when": {"after": ["ark_1", 45.0]}, "do": [
			["spawn", _wave("w1", "wreck_a", "ark1", 6, 0)], ["say_now", "m02_wave_1"], ["mood", "battle"]]},
		{"id": "ark_2", "when": {"after": ["ark_1", 150.0]}, "do": [
			["spawn", _ark("ark3", "climb_c", "Meridian")], ["spawn", _ark("ark4", "climb_a", "Tamsin Gray")], ["say", "m02_ark_3"]]},
		{"id": "wave_2", "when": {"after": ["ark_2", 40.0]}, "do": [
			["spawn", _wave("w2", "wreck_b", "ark3", 7, 2)], ["say", "m02_wave_2"]]},
		{"id": "kettle_plea", "when": {"after": ["wave_2", 30.0]}, "do": [["say", "m02_banter_1"], ["say", "m02_banter_2"]]},
		{"id": "ark_3", "when": {"after": ["ark_2", 170.0]}, "do": [
			["spawn", _ark("ark5", "climb_b", "Low Lantern")], ["spawn", _ark("ark6", "climb_c", "Annapurna")], ["say", "m02_ark_4"]]},
		{"id": "wave_3", "when": {"after": ["ark_3", 35.0]}, "do": [
			["spawn", _wave("w3", "wreck_c", "ark5", 8, 3)], ["spawn", _wave("w3b", "wreck_a", "ark6", 5, 2)], ["say", "m02_wave_3"]]},
		{"id": "ark_docked_first", "when": {"any": [{"docked": ["ark1", "sovereign", 4.0]}, {"docked": ["ark2", "sovereign", 4.0]}]}, "do": [["say", "m02_docked_1"]]},
		{"id": "ark_lost_first", "bad": true, "when": {"var_min": ["arks_lost", 1]}, "do": [["fail", "all_arks"], ["say_now", "m02_lost_1"]]},
		{"id": "ark_lost_many", "bad": true, "when": {"var_min": ["arks_lost", 3]}, "do": [["say", "m02_lost_2"]]},
		{"id": "too_many_lost", "bad": true, "when": {"var_min": ["arks_lost", 4]}, "do": [["fail", "arks"], ["lose", "m02_fail"]]},
		{"id": "front_warning", "when": {"beat": "ark_3", "any": [{"timer_done": "front"}, {"var_min": ["arks_settled", 6]}]}, "do": [
			["call", "count_arks"], ["complete", "arks"], ["unping", "arks"], ["stop_timer", "front"],
			["say_now", "m02_front_1"], ["say", "m02_front_2"], ["objective", "storm"], ["ping", "shadow", "shadow", "Sovereign's shadow"],
			["timer", "impact", 75.0, "Front arrives"], ["mood", "tense"]]},
		{"id": "front_hits", "when": {"timer_done": "impact"}, "do": [
			["hazard", "flare", {"strength": 1.0, "from": "sunward", "seconds": 25.0, "shadow": "sovereign"}], ["sfx", "flare_front", "sunward"],
			["letterbox", true], ["camera", "earth", 8.0], ["complete", "storm"], ["unping", "shadow"],
			["say", "m02_end_1"], ["say", "m02_end_2"], ["say", "m02_end_3"], ["say", "m02_end_4"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


## Arks settle one way or the other: docked (saved) or destroyed.  The
## director polls through this hook from a repeating beat in advance().
func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "count_arks":
		var saved := 0
		for i in range(1, 7):
			if story.world.lost_count("ark%d" % i) == 0:
				saved += 1
		story.flags["arks_saved"] = saved
		story.flags["arks"] = "all" if saved == 6 else ("most" if saved >= 4 else "few")
		if saved == 6:
			story._set_objective("all_arks", "done")


## Counters the beats above read; SD2Story calls watch() every tick.
func watch(story: Node) -> void:
	var lost := 0
	var settled := 0
	for i in range(1, 7):
		var tag := "ark%d" % i
		if not story.world.was_spawned(tag):
			continue
		if story.world.lost_count(tag) > 0:
			lost += 1
			settled += 1
		elif story.world.near(tag, "sovereign", 4.0) > 0:
			settled += 1
	story.vars["arks_lost"] = lost
	story.vars["arks_settled"] = settled


func lines() -> Array:
	return [
		["m02_brief_1", "hale", "The flare at Ceres was the first of many. The fronts are coming days apart now, not years. Earth cannot wait for the schedule we wrote."],
		["m02_brief_2", "hale", "Six arks are fuelled on the equator. Each one carries the people of a city, and each one has to climb through the wreck fields of the last war to reach us. The wreckers know it."],
		["m02_brief_3", "marrow", "I will be plain. A storm front reaches Earth orbit inside a quarter of an hour. What is docked by then lives. Anything still in the open does not. Use the time."],
		["m02_open_1", "hale", "Sovereign is holding in high orbit. Earth is below us. Take a good look, everyone. It is the last one we get."],
		["m02_open_2", "tenn", "Admiral Hale. We are Speaker Tenn, of the Ephyri. Our tide ship rides beside you. We have watched suns die before. We will show you where to drift."],
		["m02_open_3", "hale", "Then stay close, Speaker. Fleet, the arks launch in pairs. Meet them on the climb and bring them home."],
		["m02_ark_1", "ruiz", "Sovereign, this is the ark Cormorant, Captain Ruiz. We are off the ground with forty thousand aboard and no guns. I would take it kindly if someone met us."],
		["m02_ark_2", "kettle", "Ruiz, you old pirate bait. Lantern wing is on its way down to you. Same as last time."],
		["m02_corvettes", "voss", "Corvettes are off the line. Heavier guns, thicker skin. Put them between the arks and anything that wants them."],
		["m02_wave_1", "marrow", "Wreckers, coming out of the old battle debris. They are going for the arks, not for us. An ark is forty thousand ransoms."],
		["m02_ark_3", "hale", "Second pair is climbing. Meridian and Tamsin Gray. Spread the escorts, do not leave the first pair bare."],
		["m02_wave_2", "marrow", "More of them, with gunboats this time. Somebody out there is organising these people."],
		["m02_banter_1", "kettle", "Admiral, there are more ships on the ground down there. Ferries. Barges. Anything that floats."],
		["m02_banter_2", "hale", "I know, Kettle. Six arks is what the Sovereign can hold. I counted it more than once."],
		["m02_ark_4", "hale", "Last pair. Low Lantern and Annapurna. After these, there is no one left to launch."],
		["m02_wave_3", "kettle", "Here they come, both sides at once. All wings, stay with your arks. Do not chase."],
		["m02_docked_1", "voss", "First ark is in the cradle and locked. Forty thousand souls on the manifest. Welcome aboard the Sovereign."],
		["m02_lost_1", "ruiz", "We have lost an ark. She is gone. All of them. Keep the rest moving, do not stop, do not stop."],
		["m02_lost_2", "hale", "That is three arks lost. Fleet, if we lose another we have lost more than we saved. Hold the line."],
		["m02_fail", "hale", "Too many are gone. There are not enough of us left to make the crossing. We have failed them."],
		["m02_front_1", "marrow", "Time is up. The front is crossing the orbit of Venus and it is not slowing."],
		["m02_front_2", "hale", "All ships, come about and get behind the Sovereign. Her hull will take it. Yours will not."],
		["m02_end_1", "tenn", "The tide comes in. Do not look away from it, Admiral. Someone should see."],
		["m02_end_2", "hale", "I see it, Speaker."],
		["m02_end_3", "marrow", "Front has passed. Earth's sky is burning. I am reading nothing on any band from the surface. Nothing at all."],
		["m02_end_4", "hale", "Log it. Then set course for Mars. Before we leave this system, I want to look at what is killing it."],
	]
