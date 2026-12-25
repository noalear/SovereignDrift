## Mission 12 -- Cut the Thread.  The Great Loom.  Break the outer
## spires, bring the Sovereign to the Eye, and hold while the stolen
## anchor fragment teaches the web to let go.  Then finish the Spindle.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m12_cut_the_thread", "title": "Cut the Thread", "act": 3, "number": 12,
		"place": "The Great Loom, Aurelia's sun", "date": "Drift day 127",
		"summary": "Assault the Great Loom: break its spires, carry the counter anchor to the Eye and hold until the web lets go.",
		"animatic": "anim_12", "outro": "anim_13", "brief": ["m12_brief_1", "m12_brief_2", "m12_brief_3", "m12_brief_4"],
		"mood": "battle",
		"points": {
			"sovereign": Vector3(0, 0, 0), "eye": Vector3(0, 0, -260), "spire_a": Vector3(-130, 20, -150), "spire_b": Vector3(140, -10, -160),
			"spire_c": Vector3(-60, 60, -300), "spire_d": Vector3(70, -50, -310), "spindle": Vector3(0, 10, -330), "sun": Vector3(0, -40, -600),
			"rear": Vector3(0, 0, 140), "rocks": Vector3(-60, -6, 50), "flank_a": Vector3(-200, 0, -40), "flank_b": Vector3(200, 0, -60),
		},
		"start": {"resources": 3000, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 18, "bomber": 12, "corvette": 8, "frigate": 8, "ion_frigate": 4, "destroyer": 3, "cruiser": 1, "salvager": 2, "repair_corvette": 4, "harvester": 5, "refinery": 1, "research_ship": 1}, "at": "sovereign", "spread": 10.0},
			{"tag": "shoal", "side": "ally", "people": "ephyri", "ships": {"warden": 6, "sentinel": 24, "tide_ship": 2}, "at": "rear", "spread": 12.0, "order": ["guard", "sovereign"]},
			{"tag": "rocks", "side": "neutral", "people": "none", "ships": {"asteroid_field": 2}, "at": "rocks", "spread": 30.0},
			{"tag": "spire_a", "side": "enemy", "people": "skethra", "ships": {"spire": 1, "platform": 8, "frigate": 5, "interceptor": 12}, "at": "spire_a", "spread": 10.0, "order": ["guard", "spire_a"]},
			{"tag": "spire_b", "side": "enemy", "people": "skethra", "ships": {"spire": 1, "platform": 8, "frigate": 4, "ion_frigate": 3}, "at": "spire_b", "spread": 10.0, "order": ["guard", "spire_b"]},
			{"tag": "spire_c", "side": "enemy", "people": "skethra", "ships": {"spire": 1, "platform": 10, "destroyer": 2, "corvette": 10}, "at": "spire_c", "spread": 10.0, "order": ["guard", "spire_c"]},
			{"tag": "spire_d", "side": "enemy", "people": "skethra", "ships": {"spire": 1, "platform": 10, "destroyer": 3, "bomber": 12}, "at": "spire_d", "spread": 10.0, "order": ["guard", "spire_d"]},
			{"tag": "spindle", "side": "enemy", "people": "skethra", "ships": {"spindle": 1}, "at": "spindle", "order": ["hold"]},
		]},
		"objectives": {
			"spires": {"text": "Destroy the four spires of the Great Loom (0 of 4)"},
			"advance": {"text": "Bring the Sovereign to the Eye of the Loom"},
			"hold": {"text": "Protect the Sovereign while the counter anchor winds"},
			"spindle": {"text": "Destroy the Spindle"},
			"dusk": {"text": "Finish before Aurelia's sun goes out"},
		},
	}


func _wave(tag: String, at: String, ships: Dictionary, target: String = "sovereign") -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 10.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "eye", 9.0], ["invulnerable", "spindle", true],
			["say", "m12_open_1"], ["say", "m12_open_2"], ["say", "m12_ashka_1"], ["say", "m12_open_3"], ["wait_said"], ["letterbox", false],
			["objective", "spires"], ["objective", "dusk"], ["timer", "dusk", 1500.0, "Aurelia's sun"],
			["ping", "sa", "spire_a", "Spire"], ["ping", "sb", "spire_b", "Spire"], ["ping", "sc", "spire_c", "Spire"], ["ping", "sd", "spire_d", "Spire"]]},
		{"id": "friends_unspun", "when": {"t": 40.0, "flag": ["unspun", "shelter"]}, "do": [
			["spawn", {"tag": "thess_fleet", "side": "ally", "people": "unspun", "ships": {"frigate": 5, "corvette": 8}, "at": "flank_a", "spread": 9.0, "order": ["attack", "spire_a"], "jump_in": true}], ["say", "m12_thess_1"]]},
		{"id": "friends_corrigan", "when": {"t": 70.0, "flag": ["corrigan", "deal"]}, "do": [
			["spawn", {"tag": "corrigan_fleet", "side": "ally", "people": "wreckers", "ships": {"interceptor": 14, "corvette": 8, "frigate": 3}, "at": "flank_b", "spread": 9.0, "order": ["attack", "spire_b"], "jump_in": true}], ["say", "m12_corrigan_1"]]},
		{"id": "friends_loomship", "when": {"t": 100.0, "flag": ["loomship", "taken"]}, "do": [
			["spawn", {"tag": "prize", "side": "player", "people": "skethra", "ships": {"carrier": 1, "interceptor": 10}, "at": "rear", "spread": 8.0, "jump_in": true}], ["say", "m12_prize_1"]]},
		{"id": "s1", "when": {"var_min": ["spires", 1]}, "do": [["retext", "spires", "Destroy the four spires of the Great Loom (1 of 4)"], ["say", "m12_s1"]]},
		{"id": "s2", "when": {"var_min": ["spires", 2]}, "do": [
			["retext", "spires", "Destroy the four spires of the Great Loom (2 of 4)"], ["say", "m12_s2"], ["say", "m12_ashka_2"],
			["spawn", _wave("sortie1", "spindle", {"interceptor": 16, "bomber": 12, "frigate": 6})]]},
		{"id": "s3", "when": {"var_min": ["spires", 3]}, "do": [["retext", "spires", "Destroy the four spires of the Great Loom (3 of 4)"], ["say", "m12_s3"]]},
		{"id": "s4", "when": {"var_min": ["spires", 4]}, "do": [
			["complete", "spires"], ["unping", "sa"], ["unping", "sb"], ["unping", "sc"], ["unping", "sd"],
			["say_now", "m12_s4"], ["say", "m12_voss_1"], ["say", "m12_hale_1"], ["objective", "advance"], ["ping", "eye", "eye", "The Eye"]]},
		{"id": "at_eye", "when": {"beat": "s4", "near": ["sovereign", "eye", 14.0]}, "do": [
			["complete", "advance"], ["unping", "eye"], ["letterbox", true], ["camera", "sovereign", 7.0], ["sfx", "anchor_wind", "sovereign"],
			["say", "m12_eye_1"], ["say", "m12_ashka_3"], ["say", "m12_eye_2"], ["wait_said"], ["letterbox", false],
			["objective", "hold"], ["timer", "wind", 180.0, "Counter anchor"],
			["order", "spindle", ["attack", "sovereign"]],
			["spawn", _wave("last1", "flank_a", {"interceptor": 18, "bomber": 14, "frigate": 6, "destroyer": 2})],
			["spawn", _wave("last2", "flank_b", {"corvette": 12, "ion_frigate": 5, "destroyer": 2})]]},
		{"id": "wind_half", "when": {"after": ["at_eye", 90.0]}, "do": [
			["say", "m12_wind_1"], ["spawn", _wave("last3", "spindle", {"interceptor": 20, "bomber": 16, "frigate": 8, "destroyer": 3})], ["say", "m12_wind_2"]]},
		{"id": "hull_warn", "bad": true, "when": {"beat": "at_eye", "hp_below": ["sovereign", 0.35]}, "do": [["say_now", "m12_hull"]]},
		{"id": "pulse", "when": {"beat": "at_eye", "timer_done": "wind"}, "do": [
			["complete", "hold"], ["letterbox", true], ["camera", "sun", 10.0], ["sfx", "anchor_break", "eye"], ["stop_timer", "dusk"], ["complete", "dusk"],
			["invulnerable", "spindle", false], ["stance", "spindle", "stunned"],
			["say", "m12_pulse_1"], ["say", "m12_pulse_2"], ["say", "m12_ashka_4"], ["say", "m12_pulse_3"], ["wait_said"], ["letterbox", false],
			["objective", "spindle"], ["ping", "spindle", "spindle", "The Spindle"]]},
		{"id": "spindle_half", "when": {"beat": "pulse", "hp_below": ["spindle", 0.5]}, "do": [["say", "m12_ashka_5"]]},
		{"id": "spindle_dead", "when": {"beat": "pulse", "dead": "spindle"}, "do": [
			["complete", "spindle"], ["unping", "spindle"], ["sfx", "capexplode", "spindle"], ["mood", "calm"], ["letterbox", true], ["camera", "sun", 12.0], ["wait", 4.0],
			["say", "m12_end_1"], ["say", "m12_end_2"], ["say", "m12_end_3"], ["say", "m12_end_4"], ["say", "m12_end_5"], ["say", "m12_end_6"], ["wait_said"], ["animatic", "anim_13"], ["win"]]},
		{"id": "dusk", "bad": true, "when": {"timer_done": "dusk", "not_beat": "pulse"}, "do": [["fail", "dusk"], ["lose", "m12_fail"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func watch(story: Node) -> void:
	var n := 0
	for t in ["spire_a", "spire_b", "spire_c", "spire_d"]:
		if story.world.count_hull(t, "spire") == 0:
			n += 1
	story.vars["spires"] = n


func lines() -> Array:
	return [
		["m12_brief_1", "hale", "This is Admiral Hale, to every ship and every deck. Solborn, Ephyri, and anyone else who has thrown in with us. I will keep this short."],
		["m12_brief_2", "voss", "The fragment we took from the Sun was a piece of an anchor. It took us four months and three dead women's pearls to understand it. We cannot cut the Great Loom. It is too big. But we can make the fragment sing a note the web cannot hold. Carry it to the Eye, give me three minutes, and the whole web lets go."],
		["m12_brief_3", "marrow", "Four spires shield the Eye. They come down first. The Loom Mother's own ship, the Spindle, sits behind them, and nothing we have will scratch it while the web is whole. And that sun has about twenty five minutes left before it gutters. So."],
		["m12_brief_4", "hale", "We left a home we could not save. We are not here to take this one. We are here to save it, and then to ask if there is room. Fleet Command to all ships. Cut the thread."],
		["m12_open_1", "kettle", "Lantern wing, forming up. All of you. It has been an honour, and I expect to say so again at supper."],
		["m12_open_2", "tenn_young", "The shoal is with you. All of us. We are a little out of practice. It has been ten thousand years."],
		["m12_ashka_1", "ashka", "So the meat comes to the larder door, and brings the drowned with it. Come in, then. Come in. I have woven for ten thousand years. You have been alive an afternoon."],
		["m12_open_3", "hale", "Four spires. Take them in any order. Go."],
		["m12_thess_1", "thess", "The Unspun are on your flank, Solborn. I cut one strand and they called me traitor. Today I cut them all."],
		["m12_corrigan_1", "corrigan", "Mags Corrigan, reporting for the end of the world. Again. I want salvage rights on the big one, Hale. I am not joking."],
		["m12_prize_1", "voss", "And here is your Loom carrier, Admiral, with a new coat of paint and a Solborn crew. Let us see how they like their own ship."],
		["m12_s1", "marrow", "First spire is down. The shield over the Eye is thinning."],
		["m12_s2", "marrow", "Two spires gone. She is launching from the Spindle. Everything she kept back."],
		["m12_ashka_2", "ashka", "You pull one thread, and another. Do you know what you hold up? Every warm thing left when the stars are ash. You are killing the future to save a morning."],
		["m12_s3", "kettle", "Three! One spire left. I can see the Eye from here. It is looking back."],
		["m12_s4", "marrow", "Last spire is down. The Eye is open."],
		["m12_voss_1", "voss", "Fragment is on the bow cradle and winding. Admiral, I need the Sovereign herself at the Eye. Not a frigate. Her. The whole reactor."],
		["m12_hale_1", "hale", "Then she goes. All ahead. Every ship we have, between the Sovereign and anything that wants her."],
		["m12_eye_1", "voss", "We are in the Eye. Counter anchor is running. Three minutes. I cannot make it go faster, so please do not ask."],
		["m12_ashka_3", "ashka", "What is that. What is that sound. That is my strand. That is my own strand, and you have taught it to lie."],
		["m12_eye_2", "hale", "She has worked it out. Here she comes. All ships, this is the last three minutes of the drift. Hold."],
		["m12_wind_1", "voss", "Halfway. The web is shaking. I can feel it in the deck."],
		["m12_wind_2", "marrow", "The Spindle is emptying her bays. This is the last of them. There is no one behind these."],
		["m12_hull", "voss", "Hull is failing, Admiral. I am holding her together with both hands. Keep them off us a little longer."],
		["m12_pulse_1", "voss", "It is wound. Letting go. Now."],
		["m12_pulse_2", "marrow", "The web is coming apart. Strand after strand, all the way out. Every anchor she has. All of them."],
		["m12_ashka_4", "ashka", "No. No. Ten thousand years. Ten thousand years of weaving. You have unmade eternity. You have killed the only thing that would have lasted."],
		["m12_pulse_3", "hale", "The Spindle's shield is down. All ships. Finish it."],
		["m12_ashka_5", "ashka", "I would have kept you warm. When every sun was dead, I would have kept something warm."],
		["m12_fail", "narrator", "The sun of Aurelia went out at dusk, ship time. The sea beneath it froze within the year. The Sovereign drifted on, looking for another."],
		["m12_end_1", "kettle", "The Spindle is gone. Admiral. It is over. Is it over?"],
		["m12_end_2", "marrow", "Aurelia's sun is at ninety percent and climbing. It is white, Admiral. It is supposed to be white."],
		["m12_end_3", "tenn_young", "The sea says, come down. All of you. It says there is room. I asked twice, to be sure."],
		["m12_end_4", "voss", "Admiral, the Sovereign will never make a landing. She was not built for it. The arks can go down. She stays up here."],
		["m12_end_5", "hale", "She was never meant to land, Voss. Someone has to keep the light on. Start sending them down."],
		["m12_end_6", "hale", "Fleet Command to all ships. Stand down from action stations. We are home."],
	]
