## Mission 3 -- Hammerfall.  Mercury's shadow, Sol.  A look into the
## Wound: probes into the corona find the Hammer's star-tap still turning,
## and the Loom answers its call.  Take a piece of it and leave Sol.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m03_hammerfall", "title": "Hammerfall", "act": 1, "number": 3,
		"place": "Mercury's shadow, Sol", "date": "Year 11 after Hammerfall, day 14",
		"summary": "Probe the Wound in the Sun, salvage a piece of what you find, and hold until the drift drive is ready.",
		"animatic": "anim_03", "brief": ["m03_brief_1", "m03_brief_2", "m03_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "mercury": Vector3(-30, -20, -40), "shade": Vector3(-10, -6, -8), "wound": Vector3(0, -10, -230),
			"survey_a": Vector3(-60, 0, -110), "survey_b": Vector3(10, 14, -130), "survey_c": Vector3(70, -8, -100),
			"fragment": Vector3(24, 6, -84), "loom_a": Vector3(120, 10, -60), "loom_b": Vector3(-110, -6, -90),
			"loom_c": Vector3(40, 30, 110), "rocks": Vector3(-34, -6, -6),
		},
		"start": {"resources": 1200, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 10, "corvette": 4, "harvester": 3, "research_ship": 1}, "at": "sovereign", "spread": 6.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "sovereign", "spread": 5.0, "order": ["guard", "sovereign"]},
			{"tag": "fields", "side": "neutral", "people": "none", "ships": {"asteroid_field": 1}, "at": "rocks", "spread": 20.0},
		]},
		"objectives": {
			"probes": {"text": "Build three probes"},
			"survey": {"text": "Send a probe to each survey point over the Wound"},
			"salvager": {"text": "Research salvage and build a salvage corvette"},
			"fragment": {"text": "Salvage the anchor fragment and bring it to the Sovereign"},
			"hold": {"text": "Hold until the drift drive is charged"},
			"scouts": {"text": "Destroy the Loom scouts before they report", "kind": "secondary"},
		},
	}


func _loom(tag: String, at: String, ships: Dictionary, target: String = "sovereign") -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 9.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "wound", 7.0], ["hazard", "flare", {"strength": 0.1, "from": "wound", "seconds": 99999.0, "shadow": "shade", "radius": 900.0}],
			["ping", "shade", "shade", "Mercury's shadow"],
			["say", "m03_open_1"], ["say", "m03_open_2"], ["wait_said"], ["letterbox", false],
			["say", "m03_open_3"], ["objective", "probes"]]},
		{"id": "probes_built", "when": {"built": ["probe", 3]}, "do": [
			["complete", "probes"], ["say", "m03_survey_1"], ["objective", "survey"],
			["ping", "sa", "survey_a", "Survey point"], ["ping", "sb", "survey_b", "Survey point"], ["ping", "sc", "survey_c", "Survey point"]]},
		{"id": "survey_a", "when": {"beat": "probes_built", "near": ["built_probe", "survey_a", 6.0]}, "do": [["unping", "sa"], ["add", "surveys", 1], ["say", "m03_survey_2"]]},
		{"id": "survey_b", "when": {"beat": "probes_built", "near": ["built_probe", "survey_b", 6.0]}, "do": [["unping", "sb"], ["add", "surveys", 1], ["say", "m03_survey_3"]]},
		{"id": "survey_c", "when": {"beat": "probes_built", "near": ["built_probe", "survey_c", 6.0]}, "do": [["unping", "sc"], ["add", "surveys", 1]]},
		{"id": "surveyed", "when": {"var_min": ["surveys", 3]}, "do": [
			["complete", "survey"], ["letterbox", true], ["camera", "wound", 8.0], ["reveal", "wound", 60.0, 30.0],
			["say", "m03_found_1"], ["say", "m03_found_2"], ["say", "m03_found_3"], ["say", "m03_found_4"], ["wait_said"], ["letterbox", false],
			["spawn", {"tag": "fragment", "side": "neutral", "people": "skethra", "ships": {"anchor_fragment": 1}, "at": "fragment"}],
			["ping", "frag", "fragment", "Anchor fragment"], ["say", "m03_frag_1"], ["objective", "salvager"],
			["spawn", _loom("scouts", "loom_a", {"scout": 3}, "fragment")], ["objective", "scouts"], ["timer", "report", 150.0, "Scouts report in"]]},
		{"id": "scouts_dead", "when": {"dead": "scouts", "not_beat": "scouts_report"}, "do": [["complete", "scouts"], ["stop_timer", "report"], ["say", "m03_scouts_dead"], ["flag", "loom_warned", "late"]]},
		{"id": "scouts_report", "bad": true, "when": {"timer_done": "report", "not_beat": "scouts_dead"}, "do": [["fail", "scouts"], ["remove", "scouts"], ["say", "m03_scouts_away"], ["flag", "loom_warned", "early"]]},
		{"id": "salvager_built", "when": {"beat": "surveyed", "researched": "salvage_clamps", "built": ["salvager", 1]}, "do": [
			["complete", "salvager"], ["say", "m03_frag_2"], ["objective", "fragment"]]},
		{"id": "fragment_home", "when": {"beat": "salvager_built", "captured": "fragment"}, "do": [
			["complete", "fragment"], ["unping", "frag"], ["flag", "fragment", "aboard"], ["say", "m03_frag_3"], ["say", "m03_frag_4"], ["wait", 4.0], ["run", "loom_arrives"]]},
		{"id": "loom_arrives", "do": [
			["mood", "battle"], ["spawn", _loom("loom1", "loom_a", {"interceptor": 8, "corvette": 4, "frigate": 1})],
			["say_now", "m03_loom_1"], ["say", "m03_loom_2"], ["say", "m03_ashka_1"], ["say", "m03_ashka_2"], ["say", "m03_loom_3"],
			["objective", "hold"], ["timer", "drive", 300.0, "Drift drive"]]},
		{"id": "loom_2", "when": {"after": ["loom_arrives", 90.0]}, "do": [
			["spawn", _loom("loom2", "loom_b", {"interceptor": 10, "bomber": 4, "frigate": 2})], ["say", "m03_loom_4"]]},
		{"id": "loom_early", "when": {"after": ["loom_arrives", 150.0], "flag": ["loom_warned", "early"]}, "do": [
			["spawn", _loom("loom2b", "loom_c", {"corvette": 6, "frigate": 1})], ["say", "m03_loom_early"]]},
		{"id": "loom_3", "when": {"after": ["loom_arrives", 200.0]}, "do": [
			["spawn", _loom("loom3", "loom_c", {"interceptor": 8, "bomber": 6, "frigate": 3})], ["say", "m03_loom_5"]]},
		{"id": "drive_ready", "when": {"timer_done": "drive"}, "do": [
			["complete", "hold"], ["say_now", "m03_jump_1"], ["say", "m03_jump_2"], ["wait_said"],
			["letterbox", true], ["camera", "sovereign", 8.0], ["sfx", "jump_charge", "sovereign"],
			["say", "m03_jump_3"], ["say", "m03_jump_4"], ["wait_said"], ["sfx", "jump_out", "sovereign"], ["wait", 2.5], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func lines() -> Array:
	return [
		["m03_brief_1", "hale", "Before we go, we look. The Hammer of Mars went into the Sun right here, off Mercury, and the Sun has been sick ever since. I will not lead a million people into the dark without knowing why."],
		["m03_brief_2", "marrow", "We call it the Wound. It is a cold spot in the corona the size of a continent, and it is getting bigger. Probes will last a few minutes down there. That should be enough."],
		["m03_brief_3", "hale", "Stay in Mercury's shadow. Anything that leaves it will burn. Build probes, send them to the survey points, and bring me an answer."],
		["m03_open_1", "hale", "There it is. The Wound. I watched the Hammer fall into that. I thought I was watching the end of a war."],
		["m03_open_2", "tenn", "You were watching a seed fall into soil, Admiral. We tried to tell your people. We did not have the words then."],
		["m03_open_3", "voss", "Probe designs are loaded. They are fast, blind and cheap, and they do not come back. Give me the word."],
		["m03_survey_1", "marrow", "Three survey points, marked. One probe on each. Mind the edge of the shadow on the way."],
		["m03_survey_2", "marrow", "First probe is on station. Readings are strange. Something down there is pulling heat out of the Sun and sending it nowhere."],
		["m03_survey_3", "marrow", "Second probe reporting. There is structure in the Wound. Regular. Built. I do not like this at all."],
		["m03_found_1", "marrow", "All three probes are looking at the same thing. Admiral, it is a machine. A ring, four kilometres across, sitting in the fire and spinning."],
		["m03_found_2", "tenn", "It is an anchor. The Skethra make them. Each one is a knot in a web that runs from star to star, and the web drinks what it is tied to."],
		["m03_found_3", "hale", "The Hammer was never a warship. It was a delivery."],
		["m03_found_4", "tenn", "Yes. We have seen the sea go dark behind the Skethra, sun after sun. Now you have seen it too."],
		["m03_frag_1", "marrow", "The last flare tore a piece off that ring and threw it up out of the corona. It is tumbling past us now. I would very much like to own it."],
		["m03_frag_2", "voss", "Salvage corvette is ready. Clamp onto the fragment and tow it home. I will find out how it works if it kills me. It may."],
		["m03_frag_3", "voss", "Fragment is aboard and in the cold bay. It is still humming, Admiral. It does not know it has been cut loose."],
		["m03_frag_4", "marrow", "It knows something. It just sent a signal. Not to us."],
		["m03_scouts_dead", "kettle", "Scouts are dust. Nobody is telling anybody anything."],
		["m03_scouts_away", "marrow", "The scouts have jumped clear. Whoever sent them now knows exactly what we have and where we are."],
		["m03_loom_1", "marrow", "Jump signatures. Skethra hulls, a kind I have never seen. No Mars markings. These are not Kesh Varr's people."],
		["m03_loom_2", "hale", "Battle stations. All wings launch. Voss, start charging the drift drive."],
		["m03_ashka_1", "ashka", "Solborn. You have cut a strand of the Loom and taken it into your nest. I am Ashka Varr, mother of the web. You will return what is mine."],
		["m03_ashka_2", "ashka", "My brood son failed here, and fell, and so he served after all. You will serve also. Everything is thread."],
		["m03_loom_3", "hale", "She can have my answer from the guns. Fleet, hold them off the Sovereign. Five minutes, and we are gone."],
		["m03_loom_4", "kettle", "Second wave, and they brought bombers. Interceptors, the bombers are yours. Keep them off the big girl."],
		["m03_loom_early", "marrow", "This is what the scouts bought them. A third group, on our blind side."],
		["m03_loom_5", "marrow", "Third wave is forming. They are not trying to win, Admiral. They are measuring us."],
		["m03_jump_1", "voss", "Drift drive is charged. I have never run it at full power. Nobody has. This is the test."],
		["m03_jump_2", "hale", "All ships, dock or form on the Sovereign. Anything outside the field stays behind."],
		["m03_jump_3", "hale", "This is Admiral Hale to all hands. Look back if you want to. I will not tell you it is easy. Then look forward. That is where we live now."],
		["m03_jump_4", "tenn", "Follow our tide ship, Sovereign. The first drift is the hardest. After that, it is only far."],
	]
