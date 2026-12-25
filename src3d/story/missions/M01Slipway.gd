## Mission 1 -- Slipway.  Ceres Yards, Sol.  The Sovereign's first day
## under her own power: harvesting, research, the first strike wing, and
## the first people who want what she carries.  Teaches the basics.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m01_slipway", "title": "Slipway", "act": 1, "number": 1,
		"place": "Ceres Yards, Sol", "date": "Year 11 after Hammerfall, day 1",
		"summary": "Bring the Sovereign to life: harvest the belt, start research, raise a strike wing and hold the yards.",
		"animatic": "anim_01", "brief": ["m01_brief_1", "m01_brief_2", "m01_brief_3"],
		"mood": "calm",
		"points": {
			"sovereign": Vector3(0, 0, 0), "yard": Vector3(-7, 0, 5), "belt_near": Vector3(34, -2, 14),
			"belt_far": Vector3(78, -6, 46), "range": Vector3(-42, 3, -30), "raid_a": Vector3(96, 8, -64),
			"raid_b": Vector3(-88, -4, 70), "sunward": Vector3(0, 0, -160),
		},
		"start": {"resources": 600, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "yard", "side": "ally", "people": "solborn", "ships": {"shipyard": 1, "tug": 4}, "at": "yard", "spread": 4.0},
			{"tag": "fields", "side": "neutral", "people": "none", "ships": {"asteroid_field": 2}, "at": "belt_near", "spread": 30.0},
		]},
		"objectives": {
			"harvesters": {"text": "Build two resource collectors"},
			"ore": {"text": "Bring in the first ore from the belt"},
			"research": {"text": "Build a research vessel"},
			"drives": {"text": "Research the strike drive"},
			"wing": {"text": "Build a wing of five interceptors"},
			"drones": {"text": "Destroy the target drones on the range"},
			"hold": {"text": "Hold the yards against the wreckers"},
			"tugs": {"text": "Keep the yard tugs alive", "kind": "secondary"},
		},
	}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "sovereign", 6.0], ["mood", "calm"],
			["say", "m01_open_1"], ["say", "m01_open_2"], ["say", "m01_open_3"], ["wait_said"],
			["letterbox", false], ["say", "m01_harvest_1"], ["objective", "harvesters"], ["objective", "tugs"],
			["ping", "belt", "belt_near", "Ceres belt"]]},
		{"id": "harvesters_built", "when": {"built": ["harvester", 2]}, "do": [
			["complete", "harvesters"], ["say", "m01_harvest_2"], ["objective", "ore"]]},
		{"id": "first_ore", "when": {"beat": "harvesters_built", "collected": 300}, "do": [
			["complete", "ore"], ["unping", "belt"], ["say", "m01_ore_1"], ["say", "m01_research_1"], ["objective", "research"]]},
		{"id": "research_built", "when": {"beat": "first_ore", "built": ["research_ship", 1]}, "do": [
			["complete", "research"], ["say", "m01_research_2"], ["objective", "drives"]]},
		{"id": "drives_done", "when": {"beat": "research_built", "researched": "strike_drives"}, "do": [
			["complete", "drives"], ["say", "m01_wing_1"], ["objective", "wing"]]},
		{"id": "wing_built", "when": {"beat": "drives_done", "built": ["interceptor", 5]}, "do": [
			["complete", "wing"], ["say", "m01_wing_2"],
			["spawn", {"tag": "drones", "side": "enemy", "people": "none", "ships": {"drone": 6}, "at": "range", "spread": 6.0, "order": ["patrol", ["range"]]}],
			["ping", "range", "range", "Gunnery range"], ["say", "m01_drones_1"], ["objective", "drones"]]},
		{"id": "drones_dead", "when": {"dead": "drones"}, "do": [
			["complete", "drones"], ["unping", "range"], ["say", "m01_drones_2"], ["wait", 6.0],
			["hazard", "flare", {"strength": 0.2, "from": "sunward", "seconds": 20.0}], ["sfx", "flare_front", "sunward"], ["mood", "tense"],
			["say", "m01_flare_1"], ["say", "m01_flare_2"], ["wait_said"], ["run", "raid_1"]]},
		{"id": "raid_1", "do": [
			["spawn", {"tag": "raid1", "side": "enemy", "people": "wreckers", "ships": {"interceptor": 6, "corvette": 2}, "at": "raid_a", "spread": 8.0, "order": ["attack", "yard"], "jump_in": true}],
			["ping", "raid", "raid_a", "Wreckers"], ["mood", "battle"],
			["say_now", "m01_raid_1"], ["say", "m01_raid_2"], ["objective", "hold"]]},
		{"id": "raid_2", "when": {"alive_max": ["raid1", 2]}, "do": [
			["say", "m01_raid_3"],
			["spawn", {"tag": "raid2", "side": "enemy", "people": "wreckers", "ships": {"interceptor": 5, "corvette": 3, "salvager": 2}, "at": "raid_b", "spread": 8.0, "order": ["attack", "sovereign"], "jump_in": true}],
			["ping", "raid", "raid_b", "Wreckers"]]},
		{"id": "salvagers_warn", "when": {"beat": "raid_2", "near": ["raid2", "sovereign", 14.0]}, "do": [["say", "m01_raid_4"]]},
		{"id": "tug_lost", "bad": true, "when": {"lost_min": ["yard", 2]}, "do": [["fail", "tugs"], ["say", "m01_tug_lost"]]},
		{"id": "raid_done", "when": {"beat": "raid_2", "all": [{"dead": "raid1"}, {"dead": "raid2"}]}, "do": [
			["complete", "hold"], ["unping", "raid"], ["mood", "calm"], ["wait", 2.0],
			["say", "m01_end_1"], ["say", "m01_end_2"], ["say", "m01_end_3"], ["wait_said"], ["run", "finish"]]},
		{"id": "finish", "do": [["call", "tally_tugs"], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "tally_tugs" and story.objectives["tugs"].state == "active":
		story._set_objective("tugs", "done")


func lines() -> Array:
	return [
		["m01_brief_1", "hale", "This is Admiral Hale. Eleven years ago we killed the Hammer of Mars in the corona of the Sun, and we thought that was the end of it. It was not. Whatever drove that ship is still down there, and the Sun is dying around it."],
		["m01_brief_2", "hale", "So we built the Sovereign. She is a shipyard, a refinery and a city, and when she leaves, she is everything we are. Today she leaves the slipway at Ceres."],
		["m01_brief_3", "hale", "You have the fleet. Bring her systems up one at a time. Harvesters first, then research, then a strike wing. Do it by the book. There will not be a second ship."],
		["m01_open_1", "hale", "Fleet Command is online. The Sovereign is free of the slipway and holding station. All decks report ready."],
		["m01_open_2", "voss", "Yardmaster Voss, fabrication. Every bay is live, Admiral. Tell me what you want built and feed me ore, and I will build it."],
		["m01_open_3", "marrow", "Marrow, intelligence. I used to sell secrets at Jupiter. Now I give them to you for nothing, so do listen. The belt is quiet. Enjoy it."],
		["m01_harvest_1", "hale", "We start with ore. Order two collectors from the yard and send them into the Ceres belt."],
		["m01_harvest_2", "voss", "Harvesters away. They will find the rock by themselves and bring it home to the Sovereign. Keep them alive and they keep us alive."],
		["m01_ore_1", "voss", "First ore is in the hoppers. Refinery is running. That is a good sound, Admiral."],
		["m01_research_1", "hale", "Good. Now the labs. Build a research vessel. Everything we do not know yet, we will have to learn on the way."],
		["m01_research_2", "marrow", "Research vessel is launched. Start with the strike drive. The designs we have were drawn for a war we already fought."],
		["m01_wing_1", "kettle", "Kettle here, strike lead. New drives are in and they are lovely. Now give me something to fly them with. Five interceptors will do for a start."],
		["m01_wing_2", "kettle", "Lantern wing is out of the bays and formed up. It has been eleven years since I said that. It still sounds good."],
		["m01_drones_1", "hale", "Voss has put target drones on the gunnery range. Send the wing and clear it. I want to see them work."],
		["m01_drones_2", "kettle", "Range is clear. The new pilots shoot straight. I will take the credit."],
		["m01_flare_1", "marrow", "Admiral, the Sun just threw a flare, and it is a big one. Sensors are white across the inner system for the next minute."],
		["m01_flare_2", "marrow", "And there it is. Jump signatures, hiding in the noise. Wreckers. Every scavenger in the belt knows we are leaving, and they have come to see what we drop."],
		["m01_raid_1", "hale", "All hands, action stations. Wreckers inbound on the yards. Strike wing, intercept."],
		["m01_raid_2", "hale", "The tugs are unarmed. Keep the raiders off them if you can."],
		["m01_raid_3", "marrow", "That was the knock on the door. Second group, bigger, coming in on the far side. They have salvage craft with them."],
		["m01_raid_4", "kettle", "Those salvage boats are heading for the Sovereign herself. They mean to latch on and cut pieces off her. Kill them first."],
		["m01_tug_lost", "voss", "We are losing tugs out there. Those are my people, Admiral."],
		["m01_end_1", "hale", "Hostiles are destroyed or running. Stand down from action stations."],
		["m01_end_2", "marrow", "They will be back with friends. A flare that size is a starting gun. Earth will not have the ten years we promised her."],
		["m01_end_3", "hale", "Then we do not wait. Signal Earth. The Sovereign is coming for her people. Today."],
	]
