## Mission 5 -- Tidewrack.  A dead Ephyri drift city.  Tenn asks for the
## memory pearls of the drowned; the city's sentinels no longer know
## friend from foe, and Loom spinners are watching from the dark.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m05_tidewrack", "title": "Tidewrack", "act": 2, "number": 5,
		"place": "Tidewrack, the drowned city", "date": "Drift day 41",
		"summary": "Escort the tide ship through a dead Ephyri city and recover three memory pearls before the Loom takes them.",
		"animatic": "anim_05", "brief": ["m05_brief_1", "m05_brief_2", "m05_brief_3"],
		"mood": "eerie",
		"points": {
			"sovereign": Vector3(0, 0, 0), "reef_a": Vector3(60, 10, -40), "reef_b": Vector3(-20, -14, -120), "reef_c": Vector3(-110, 20, -50),
			"spire": Vector3(-30, 0, -70), "hulks": Vector3(50, -6, 40), "spin_a": Vector3(120, 0, -110), "spin_b": Vector3(-150, -10, -130),
			"loom_a": Vector3(160, 20, 40),
		},
		"start": {"resources": 800, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 10, "corvette": 6, "salvager": 2, "harvester": 3, "research_ship": 1}, "at": "sovereign", "spread": 6.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "sovereign", "spread": 5.0, "order": ["guard", "sovereign"]},
			{"tag": "hulks", "side": "neutral", "people": "ephyri", "ships": {"derelict_field": 2}, "at": "hulks", "spread": 40.0},
			{"tag": "pearl1", "side": "neutral", "people": "ephyri", "ships": {"memory_pearl": 1}, "at": "reef_a"},
			{"tag": "pearl2", "side": "neutral", "people": "ephyri", "ships": {"memory_pearl": 1}, "at": "reef_b"},
			{"tag": "pearl3", "side": "neutral", "people": "ephyri", "ships": {"memory_pearl": 1}, "at": "reef_c"},
		]},
		"objectives": {
			"reef_a": {"text": "Clear the first reef and salvage its memory pearl"},
			"reef_b": {"text": "Salvage the second pearl"},
			"reef_c": {"text": "Salvage the third pearl"},
			"tide": {"text": "The tide ship must survive"},
			"bombers": {"text": "Research and build bombers to crack the sentinels", "kind": "secondary"},
			"spinners": {"text": "Find and destroy the Loom spinners", "kind": "secondary"},
			"escape": {"text": "Hold off the Loom until the tide ship has sung the pearls awake"},
		},
	}


func _sentinels(tag: String, at: String, n: int, big: int) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "ephyri", "ships": {"sentinel": n, "warden": big}, "at": at, "spread": 7.0, "order": ["guard", at]}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "spire", 8.0], ["say", "m05_open_1"], ["say", "m05_open_2"], ["say", "m05_open_3"], ["wait_said"],
			["letterbox", false], ["say", "m05_open_4"], ["objective", "tide"], ["objective", "reef_a"], ["objective", "bombers"],
			["ping", "ra", "reef_a", "First reef"], ["spawn", _sentinels("sent_a", "reef_a", 8, 1)]]},
		{"id": "sentinels_wake", "when": {"near": ["fleet", "reef_a", 26.0]}, "do": [["mood", "battle"], ["say_now", "m05_wake_1"], ["say", "m05_wake_2"], ["say", "m05_wake_3"]]},
		{"id": "bombers_done", "when": {"researched": "bomber_frames", "built": ["bomber", 4]}, "do": [["complete", "bombers"], ["say", "m05_bombers"]]},
		{"id": "pearl_1", "when": {"captured": "pearl1"}, "do": [
			["complete", "reef_a"], ["unping", "ra"], ["mood", "eerie"], ["say", "m05_pearl_1a"], ["say", "m05_pearl_1b"],
			["grant", {"tech": ["ephyri_lattice"]}], ["say", "m05_pearl_1c"],
			["objective", "reef_b"], ["ping", "rb", "reef_b", "Second reef"], ["spawn", _sentinels("sent_b", "reef_b", 10, 2)],
			["spawn", {"tag": "spin1", "side": "enemy", "people": "skethra", "ships": {"spinner": 1}, "at": "spin_a", "order": ["hold"], "cloaked": true}],
			["spawn", {"tag": "spin2", "side": "enemy", "people": "skethra", "ships": {"spinner": 1}, "at": "spin_b", "order": ["hold"], "cloaked": true}]]},
		{"id": "watched", "when": {"after": ["pearl_1", 50.0]}, "do": [["say", "m05_watch_1"], ["say", "m05_watch_2"], ["objective", "spinners"]]},
		{"id": "spinners_dead", "when": {"beat": "watched", "all": [{"dead": "spin1"}, {"dead": "spin2"}]}, "do": [["complete", "spinners"], ["say", "m05_spin_dead"], ["flag", "tidewrack_spinners", "dead"]]},
		{"id": "pearl_2", "when": {"beat": "pearl_1", "captured": "pearl2"}, "do": [
			["complete", "reef_b"], ["unping", "rb"], ["say", "m05_pearl_2a"], ["say", "m05_pearl_2b"],
			["objective", "reef_c"], ["ping", "rc", "reef_c", "Third reef"], ["spawn", _sentinels("sent_c", "reef_c", 12, 3)]]},
		{"id": "pearl_3", "when": {"beat": "pearl_2", "captured": "pearl3"}, "do": [
			["complete", "reef_c"], ["unping", "rc"], ["say", "m05_pearl_3a"], ["say", "m05_pearl_3b"], ["wait_said"], ["run", "loom"]]},
		{"id": "loom", "do": [
			["mood", "battle"], ["objective", "escape"], ["timer", "song", 200.0, "Pearls waking"],
			["order", "tide", ["hold"]],
			["spawn", {"tag": "loom1", "side": "enemy", "people": "skethra", "ships": {"interceptor": 10, "bomber": 6, "frigate": 3}, "at": "loom_a", "spread": 9.0, "order": ["attack", "tide"], "jump_in": true}],
			["say_now", "m05_loom_1"], ["say", "m05_loom_2"]]},
		{"id": "loom_more", "when": {"after": ["loom", 80.0], "not_flag": ["tidewrack_spinners", "dead"]}, "do": [
			["spawn", {"tag": "loom2", "side": "enemy", "people": "skethra", "ships": {"corvette": 8, "frigate": 3}, "at": "spin_b", "spread": 9.0, "order": ["attack", "tide"], "jump_in": true}],
			["say", "m05_loom_3"]]},
		{"id": "sung", "when": {"timer_done": "song"}, "do": [
			["complete", "escape"], ["complete", "tide"], ["letterbox", true], ["camera", "tide", 8.0], ["sfx", "ephyri_song", "tide"], ["mood", "eerie"],
			["say", "m05_end_1"], ["say", "m05_end_2"], ["say", "m05_end_3"], ["say", "m05_end_4"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "tide_hurt", "bad": true, "when": {"hp_below": ["tide", 0.4]}, "do": [["say_now", "m05_tide_hurt"]]},
		{"id": "tide_lost", "bad": true, "when": {"dead": "tide"}, "do": [["fail", "tide"], ["lose", "m05_fail"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func lines() -> Array:
	return [
		["m05_brief_1", "tenn", "We ask a kindness. Ahead lies a city of ours. It drifted here when its sun went dark, and its people did not wake again. You would call it a grave. We call it Tidewrack."],
		["m05_brief_2", "tenn", "Our dead leave pearls. Not jewels. Memory. Three great pearls lie in the reefs of that city, and in them is the way to the birth sea, and the shape of what hunts us. We cannot lift them alone."],
		["m05_brief_3", "hale", "The Ephyri have guided us this far for nothing. We will pay the debt. Salvage corvettes will lift the pearls. The fleet keeps them alive while they do it."],
		["m05_open_1", "kettle", "Would you look at that. It goes on for a hundred kilometres. Towers, like coral. And not one light."],
		["m05_open_2", "tenn", "Forty million of us sang here once. We remember it. We were not there, and we remember it. That is what the pearls are for."],
		["m05_open_3", "marrow", "I am reading power in the reefs. Faint, but it is there. Something in this grave is still on watch."],
		["m05_open_4", "hale", "Then we go carefully. First reef is marked. Clear the way for the salvage teams."],
		["m05_wake_1", "kettle", "The reef is waking up. Drones, dozens of them, coming off the towers."],
		["m05_wake_2", "tenn", "Sentinels. They guard the sleepers. They have guarded so long that they have forgotten our voice. They will not know us. We are sorry."],
		["m05_wake_3", "hale", "Fleet, weapons free. The big ones are wardens. Their shields shrug off light guns. Bring something heavier."],
		["m05_bombers", "voss", "Bombers are on the line. Slow, ugly, and they hit like a dropped anvil. Point them at the wardens."],
		["m05_pearl_1a", "voss", "First pearl is in the hold. Admiral, it is the size of a house and it is warm."],
		["m05_pearl_1b", "tenn", "We hear it. Old voices. A builder of shields. She is glad to be asked. She gives you this."],
		["m05_pearl_1c", "marrow", "The labs just received a full schematic for an Ephyri shield lattice. From a dead woman. I need a drink."],
		["m05_watch_1", "marrow", "Admiral, we are not alone here. I keep catching an echo on the deep array, two of them, well out. Cloaked, and listening."],
		["m05_watch_2", "tenn", "Spinners. The eyes of the Loom. Where they watch, the web follows. Blind them, if you can find them."],
		["m05_spin_dead", "kettle", "Both spinners are burning. Whatever they saw, they did not get to send all of it."],
		["m05_pearl_2a", "voss", "Second pearl is aboard."],
		["m05_pearl_2b", "tenn", "This one is a pilot of the long drift. He knows the way home. The birth sea. Your charts have no name for it. Ours call it Aurelia."],
		["m05_pearl_3a", "voss", "Third pearl is lifting. This one is cold, Admiral. Stone cold."],
		["m05_pearl_3b", "tenn", "It is the last voice of the city. It is afraid. It says the web was here. It says, they are still here."],
		["m05_loom_1", "marrow", "Jump signatures! The Loom, in strength. They let us dig the pearls up for them."],
		["m05_loom_2", "tenn", "Our ship must be still to sing the pearls awake. We cannot run, and we cannot fight. Hold them from us. Please."],
		["m05_loom_3", "marrow", "The spinners have called in a second group. That is the price of leaving them alive."],
		["m05_tide_hurt", "tenn", "Our ship is torn. We are still singing. Do not let them end the song."],
		["m05_fail", "hale", "The tide ship is gone, and the way with it. We are lost out here."],
		["m05_end_1", "tenn", "It is done. They are awake. All three. They remember everything."],
		["m05_end_2", "tenn", "The web began at our birth sea, Admiral. The first anchor of all hangs over Aurelia. The Loom Mother nests where we were born."],
		["m05_end_3", "hale", "You are not taking us to a refuge. You are taking us to her front door."],
		["m05_end_4", "tenn", "We are taking you to the only sea that is left. We did not say it would be empty."],
	]
