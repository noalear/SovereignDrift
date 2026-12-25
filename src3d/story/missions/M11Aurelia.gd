## Mission 11 -- Aurelia.  The birth sea of the Ephyri, under a dimmed
## sun wrapped in the Great Loom.  Break the picket, bring the bloom ship
## down to wake the sea, and hold the beachhead.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m11_aurelia", "title": "Aurelia", "act": 3, "number": 11,
		"place": "High orbit, Aurelia", "date": "Drift day 126",
		"summary": "Break the Loom's picket over Aurelia, escort the bloom ship to the birth sea and hold while the Ephyri wake.",
		"animatic": "anim_11", "brief": ["m11_brief_1", "m11_brief_2", "m11_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "aurelia": Vector3(60, -150, -120), "sea": Vector3(40, -70, -100), "ring": Vector3(-70, -4, 30),
			"picket_a": Vector3(-60, 10, -110), "picket_b": Vector3(90, 0, -60), "picket_c": Vector3(30, -30, -170),
			"loom": Vector3(0, 80, -400), "counter_a": Vector3(-170, 20, -160), "counter_b": Vector3(160, 30, -200), "bloom": Vector3(4, 0, 8),
		},
		"start": {"resources": 1800, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 16, "bomber": 10, "corvette": 8, "frigate": 6, "ion_frigate": 3, "destroyer": 2, "salvager": 2, "repair_corvette": 3, "harvester": 5, "refinery": 1, "research_ship": 1}, "at": "sovereign", "spread": 9.0},
			{"tag": "ring", "side": "neutral", "people": "none", "ships": {"asteroid_field": 3}, "at": "ring", "spread": 40.0},
			{"tag": "picket_a", "side": "enemy", "people": "skethra", "ships": {"station": 1, "platform": 6, "frigate": 3, "interceptor": 10}, "at": "picket_a", "spread": 9.0, "order": ["guard", "picket_a"]},
			{"tag": "picket_b", "side": "enemy", "people": "skethra", "ships": {"station": 1, "platform": 6, "frigate": 4, "ion_frigate": 2}, "at": "picket_b", "spread": 9.0, "order": ["guard", "picket_b"]},
			{"tag": "picket_c", "side": "enemy", "people": "skethra", "ships": {"station": 1, "platform": 8, "destroyer": 2, "corvette": 8}, "at": "picket_c", "spread": 9.0, "order": ["guard", "picket_c"]},
		]},
		"objectives": {
			"pickets": {"text": "Destroy the three picket stations (0 of 3)"},
			"stockpile": {"text": "Harvest the ring to stock the yards for the assault"},
			"bloom": {"text": "Escort the bloom ship to the birth sea"},
			"hold": {"text": "Hold the sea until the Ephyri wake"},
			"bloom_alive": {"text": "The bloom ship must survive"},
		},
	}


func _wave(tag: String, at: String, ships: Dictionary, target: String) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 10.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "aurelia", 9.0], ["say", "m11_open_1"], ["say", "m11_open_2"], ["say", "m11_open_3"], ["say", "m11_open_4"], ["wait_said"],
			["letterbox", false], ["objective", "pickets"], ["objective", "stockpile"],
			["ping", "pa", "picket_a", "Picket"], ["ping", "pb", "picket_b", "Picket"], ["ping", "pc", "picket_c", "Picket"], ["ping", "ring", "ring", "Ring ore"]]},
		{"id": "stocked", "when": {"collected": 3000}, "do": [["complete", "stockpile"], ["unping", "ring"], ["say", "m11_stocked"]]},
		{"id": "p1", "when": {"var_min": ["pickets", 1]}, "do": [["retext", "pickets", "Destroy the three picket stations (1 of 3)"], ["say", "m11_p1"]]},
		{"id": "p2", "when": {"var_min": ["pickets", 2]}, "do": [["retext", "pickets", "Destroy the three picket stations (2 of 3)"], ["say", "m11_p2"], ["say", "m11_ashka_1"]]},
		{"id": "p3", "when": {"var_min": ["pickets", 3]}, "do": [
			["complete", "pickets"], ["unping", "pa"], ["unping", "pb"], ["unping", "pc"], ["mood", "calm"], ["say", "m11_p3"],
			["spawn", {"tag": "bloom", "side": "ally", "people": "ephyri", "ships": {"bloom_ship": 1}, "at": "bloom", "order": ["move", "sea"]}],
			["say", "m11_bloom_1"], ["say", "m11_bloom_2"], ["objective", "bloom"], ["objective", "bloom_alive"], ["ping", "sea", "sea", "Birth sea"],
			["wait", 30.0], ["spawn", _wave("hunt1", "counter_a", {"interceptor": 14, "bomber": 8, "corvette": 6}, "bloom")], ["say", "m11_bloom_3"]]},
		{"id": "at_sea", "when": {"beat": "p3", "docked": ["bloom", "sea", 8.0]}, "do": [
			["complete", "bloom"], ["order", "bloom", ["hold"]], ["letterbox", true], ["camera", "sea", 7.0], ["sfx", "ephyri_song", "sea"],
			["say", "m11_sea_1"], ["say", "m11_sea_2"], ["wait_said"], ["letterbox", false], ["mood", "battle"],
			["objective", "hold"], ["timer", "wake", 300.0, "The sea is waking"],
			["spawn", _wave("c1", "counter_b", {"interceptor": 14, "bomber": 10, "frigate": 5}, "bloom")], ["say", "m11_hold_1"]]},
		{"id": "c2", "when": {"after": ["at_sea", 100.0]}, "do": [["spawn", _wave("c2", "counter_a", {"corvette": 10, "frigate": 6, "ion_frigate": 3, "destroyer": 1}, "bloom")], ["say", "m11_hold_2"]]},
		{"id": "c3", "when": {"after": ["at_sea", 200.0]}, "do": [
			["spawn", _wave("c3", "counter_b", {"interceptor": 16, "bomber": 12, "frigate": 6, "destroyer": 3}, "sovereign")], ["say", "m11_hold_3"]]},
		{"id": "woken", "when": {"beat": "at_sea", "timer_done": "wake"}, "do": [
			["complete", "hold"], ["complete", "bloom_alive"], ["unping", "sea"], ["letterbox", true], ["camera", "sea", 10.0], ["sfx", "ephyri_song", "sea"], ["mood", "calm"],
			["spawn", {"tag": "shoal", "side": "ally", "people": "ephyri", "ships": {"warden": 6, "sentinel": 30, "tide_ship": 3}, "at": "sea", "spread": 14.0, "order": ["attack", "c3"]}],
			["flag", "ephyri", "awake"],
			["say", "m11_end_1"], ["say", "m11_end_2"], ["say", "m11_end_3"], ["say", "m11_end_4"], ["say", "m11_end_5"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "bloom_hurt", "bad": true, "when": {"hp_below": ["bloom", 0.4]}, "do": [["say_now", "m11_bloom_hurt"]]},
		{"id": "bloom_lost", "bad": true, "when": {"dead": "bloom"}, "do": [["fail", "bloom_alive"], ["lose", "m11_fail"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func watch(story: Node) -> void:
	var n := 0
	for t in ["picket_a", "picket_b", "picket_c"]:
		if story.world.count_hull(t, "station") == 0:
			n += 1
	story.vars["pickets"] = n


func lines() -> Array:
	return [
		["m11_brief_1", "narrator", "On the one hundred and twenty sixth day of the drift, the Sovereign came out of the dark above a blue world wrapped in cloud, turning under a sun the colour of old brass."],
		["m11_brief_2", "narrator", "The sun should have been white. Across its face lay the Great Loom, the first anchor and the largest, ten thousand years in the weaving. Beneath it, in a warm and shallow sea, forty million Ephyri lay unborn, waiting for a light that had been stolen."],
		["m11_brief_3", "hale", "There it is. Everything we were promised, and everything we were warned about, in one sky. The Loom has a picket over the planet. We break it, then the bloom ship goes down to the sea. If the Ephyri wake, we do not face the Loom alone."],
		["m11_open_1", "kettle", "Oceans. Clouds. Admiral, that is weather. I can see weather."],
		["m11_open_2", "tenn_young", "That is the sea. I have never seen it. I have missed it my whole life, and I am four weeks old."],
		["m11_open_3", "marrow", "Three picket stations in orbit, with platforms. And up-sun, the Great Loom. I cannot give you its size. The numbers do not fit on my screen."],
		["m11_open_4", "hale", "One thing at a time. The pickets. Harvesters to the ring. We will need every hull the yards can turn out."],
		["m11_stocked", "voss", "The hoppers are full, Admiral. I can build you a fleet out of this. Tell me what you need for tomorrow."],
		["m11_p1", "kettle", "First picket station is gone. Two to go."],
		["m11_p2", "marrow", "Second station destroyed. The last one is the strongest, low over the planet."],
		["m11_ashka_1", "ashka", "You are in my nursery, Solborn. Do you know what a mother does to what comes into her nursery?"],
		["m11_p3", "hale", "That is the last picket. The sky over Aurelia is ours, for the moment. Speaker, it is your turn."],
		["m11_bloom_1", "tenn_young", "The bloom ship is ready. The pearls are aboard. I am going down with it. The sea will not wake for a machine. Someone has to sing."],
		["m11_bloom_2", "hale", "Fleet, the bloom ship carries the last living Ephyri and the memory of all the rest. Escort her to the sea. Nothing touches her."],
		["m11_bloom_3", "marrow", "The Loom has seen her move. Hunters, coming down from the anchor, straight for the bloom ship."],
		["m11_sea_1", "tenn_young", "I am over the sea. I am singing. It is cold down there, and dark, and they have been waiting so long."],
		["m11_sea_2", "tenn_young", "Something is answering. Faint. It will take time. Please do not let her stop me."],
		["m11_hold_1", "hale", "All ships, ring the bloom ship and hold. Five minutes. We have held for longer against worse."],
		["m11_hold_2", "kettle", "Second counter attack, heavy ships. Lance frigates on the bloom ship. Break them up!"],
		["m11_hold_3", "marrow", "Third wave, and this one is coming for the Sovereign. She is trying to make us choose."],
		["m11_bloom_hurt", "tenn_young", "The ship is hurt. I am still singing. I am frightened, and I am still singing."],
		["m11_fail", "hale", "The bloom ship is gone. The sea will stay dark. We came all this way to watch it die."],
		["m11_end_1", "tenn_young", "Admiral. Look down."],
		["m11_end_2", "kettle", "The sea is glowing. All of it. From the pole to the equator. There are lights coming up through the clouds."],
		["m11_end_3", "marrow", "Ships. Hundreds of them, rising from the water. Ephyri hulls. They were grown down there, and they have been waiting ten thousand years for someone to turn on the light."],
		["m11_end_4", "tenn_young", "They are awake. They are all awake. They want to know who you are. I told them. I said, these are the ones who carried us."],
		["m11_end_5", "hale", "Then tell them one thing more. Tomorrow we cut the Loom. All of us."],
	]
