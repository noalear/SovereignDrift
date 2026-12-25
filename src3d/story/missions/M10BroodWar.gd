## Mission 10 -- Brood War.  The Loom Mother meets the fleet at the last
## waypoint with her main strength and an offer.  Third choice.  Every
## friend made on the road arrives, or does not.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m10_brood_war", "title": "Brood War", "act": 3, "number": 10,
		"place": "The last waypoint before Aurelia", "date": "Drift day 121",
		"summary": "The Loom's main fleet stands between the Sovereign and Aurelia. Survive until the drive is charged.",
		"animatic": "anim_10", "brief": ["m10_brief_1", "m10_brief_2", "m10_brief_3"],
		"mood": "tense",
		"points": {
			"sovereign": Vector3(0, 0, 0), "heddle": Vector3(0, 10, -210), "wave_a": Vector3(-150, 0, -120), "wave_b": Vector3(150, 10, -110),
			"wave_c": Vector3(0, -30, -170), "flank": Vector3(170, 0, 110), "friends_a": Vector3(-140, 0, 120), "friends_b": Vector3(40, 20, 160), "rocks": Vector3(40, -6, 50),
		},
		"start": {"resources": 2000, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 16, "bomber": 10, "corvette": 8, "frigate": 6, "ion_frigate": 3, "destroyer": 1, "salvager": 2, "repair_corvette": 3, "harvester": 4, "refinery": 1, "research_ship": 1}, "at": "sovereign", "spread": 9.0},
			{"tag": "rocks", "side": "neutral", "people": "none", "ships": {"asteroid_field": 2}, "at": "rocks", "spread": 30.0},
			{"tag": "heddle", "side": "enemy", "people": "skethra", "ships": {"heddle": 1}, "at": "heddle", "order": ["hold"]},
			{"tag": "heddle_guard", "side": "enemy", "people": "skethra", "ships": {"frigate": 6, "destroyer": 2, "interceptor": 16}, "at": "heddle", "spread": 12.0, "order": ["guard", "heddle"]},
		]},
		"objectives": {
			"answer": {"text": "Answer the Loom Mother"},
			"stall": {"text": "Use the truce: build while she waits"},
			"survive": {"text": "Survive until the drift drive is charged"},
			"heddle": {"text": "Destroy the carrier Heddle", "kind": "secondary"},
			"cruiser": {"text": "Research and build a battlecruiser", "kind": "secondary"},
		},
	}


func _wave(tag: String, at: String, ships: Dictionary) -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 10.0, "order": ["attack", "sovereign"], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "heddle", 8.0], ["say", "m10_open_1"], ["say", "m10_open_2"],
			["say", "m10_ashka_1"], ["say", "m10_ashka_2"], ["say", "m10_ashka_3"], ["say", "m10_open_3"], ["wait_said"], ["letterbox", false],
			["objective", "answer"], ["objective", "cruiser"],
			["choice", "bargain", "m10_choice", [["refuse", "Refuse her outright"], ["stall", "Pretend to consider it and buy time"]]]]},
		{"id": "cruiser_built", "when": {"researched": "heavy_cruisers", "built": ["cruiser", 1]}, "do": [["complete", "cruiser"], ["say", "m10_cruiser"]]},
		# --- refuse: she attacks at once, the drive has been charging all along
		{"id": "refuse", "when": {"beat": "open", "flag": ["bargain", "refuse"]}, "do": [
			["complete", "answer"], ["say", "m10_refuse_1"], ["say", "m10_refuse_2"], ["run", "battle"]]},
		# --- stall: two quiet minutes, then a harder first wave
		{"id": "stall", "when": {"beat": "open", "flag": ["bargain", "stall"]}, "do": [
			["complete", "answer"], ["say", "m10_stall_1"], ["say", "m10_stall_2"], ["objective", "stall"], ["timer", "truce", 120.0, "She is waiting"]]},
		{"id": "stall_over", "when": {"beat": "stall", "timer_done": "truce"}, "do": [
			["complete", "stall"], ["say", "m10_stall_3"], ["say", "m10_stall_4"],
			["spawn", _wave("spite", "flank", {"bomber": 10, "frigate": 3})], ["run", "battle"]]},
		{"id": "battle", "do": [
			["mood", "battle"], ["objective", "survive"], ["objective", "heddle"], ["timer", "drive", 480.0, "Drift drive"], ["ping", "heddle", "heddle", "Heddle"],
			["spawn", _wave("w1", "wave_a", {"interceptor": 14, "corvette": 8, "frigate": 4})], ["say_now", "m10_battle_1"]]},
		{"id": "friends_unspun", "when": {"after": ["battle", 30.0], "flag": ["unspun", "shelter"]}, "do": [
			["spawn", {"tag": "thess_fleet", "side": "ally", "people": "unspun", "ships": {"frigate": 4, "corvette": 8}, "at": "friends_a", "spread": 9.0, "order": ["guard", "sovereign"], "jump_in": true}],
			["say", "m10_thess_1"]]},
		{"id": "w2", "when": {"after": ["battle", 110.0]}, "do": [["spawn", _wave("w2", "wave_b", {"interceptor": 12, "bomber": 10, "frigate": 4, "ion_frigate": 3})], ["say", "m10_battle_2"]]},
		{"id": "friends_corrigan", "when": {"after": ["battle", 170.0], "flag": ["corrigan", "deal"]}, "do": [
			["spawn", {"tag": "corrigan_fleet", "side": "ally", "people": "wreckers", "ships": {"interceptor": 14, "corvette": 8, "frigate": 2}, "at": "friends_b", "spread": 9.0, "order": ["attack", "w2"], "jump_in": true}],
			["say", "m10_corrigan_1"], ["say", "m10_corrigan_2"]]},
		{"id": "w3", "when": {"after": ["battle", 220.0]}, "do": [["spawn", _wave("w3", "wave_c", {"corvette": 10, "frigate": 6, "destroyer": 2})], ["say", "m10_battle_3"]]},
		{"id": "friends_none", "when": {"after": ["battle", 240.0], "not_flag": ["unspun", "shelter"], "all": [{"not_flag": ["corrigan", "deal"]}]}, "do": [
			["spawn", {"tag": "wardens", "side": "ally", "people": "ephyri", "ships": {"warden": 3, "sentinel": 12}, "at": "friends_a", "spread": 9.0, "order": ["guard", "sovereign"], "jump_in": true}],
			["say", "m10_wardens_1"], ["say", "m10_wardens_2"]]},
		{"id": "w4", "when": {"after": ["battle", 330.0]}, "do": [
			["spawn", _wave("w4", "wave_a", {"interceptor": 16, "bomber": 12, "frigate": 6, "destroyer": 2})], ["spawn", _wave("w4b", "wave_b", {"ion_frigate": 4, "frigate": 4})],
			["say", "m10_battle_4"], ["say", "m10_ashka_4"]]},
		{"id": "heddle_dead", "when": {"dead": "heddle"}, "do": [["complete", "heddle"], ["unping", "heddle"], ["flag", "heddle", "dead"], ["say", "m10_heddle_1"], ["say", "m10_ashka_5"]]},
		{"id": "hull_warn", "bad": true, "when": {"hp_below": ["sovereign", 0.4]}, "do": [["say_now", "m10_hull"]]},
		{"id": "drive_ready", "when": {"beat": "battle", "timer_done": "drive"}, "do": [
			["complete", "survive"], ["call", "tally"], ["say_now", "m10_end_1"], ["say", "m10_end_2"], ["wait_said"],
			["letterbox", true], ["camera", "sovereign", 7.0], ["sfx", "jump_charge", "sovereign"], ["say", "m10_end_3"], ["say", "m10_end_4"], ["wait_said"],
			["sfx", "jump_out", "sovereign"], ["wait", 2.0], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func call_hook(story: Node, name: String, _args: Array) -> void:
	if name == "tally" and story.objectives["heddle"].state == "active":
		story._set_objective("heddle", "failed")


func lines() -> Array:
	return [
		["m10_brief_1", "marrow", "One drift from Aurelia, and she has put herself in the way. Not a hunting pack. The Loom's main fleet, around a carrier the records call the Heddle."],
		["m10_brief_2", "marrow", "She could have hit us the moment we arrived. She has not. She wants to talk first. In my old trade, that meant the other side thought they had already won."],
		["m10_brief_3", "hale", "The drive needs eight minutes. Whatever she says, whatever we answer, the Sovereign jumps in eight minutes. Everything between now and then is how many of us are aboard when she does."],
		["m10_open_1", "kettle", "That is a great many ships. I stopped counting at two hundred."],
		["m10_open_2", "marrow", "She is hailing. All bands, in the clear. She wants the whole fleet to hear this."],
		["m10_ashka_1", "ashka", "Solborn. You have cut a knot of my web, and a sun burns that was mine. No one has cost me so much in a thousand years. I find that I respect it."],
		["m10_ashka_2", "ashka", "So I offer thread, not teeth. Give me the strand you stole, the pearls of the drowned, and every traitor you shelter. Do this, and I will anchor no sun you choose to nest beside. You will live. A whole people, for a few trinkets."],
		["m10_ashka_3", "ashka", "Refuse, and I will unpick your ship plate by plate and hang your million in my larder. Choose."],
		["m10_open_3", "tenn_young", "She lies. I am very new, and even I can tell. But she will wait while she thinks you believe her."],
		["m10_choice", "hale", "She will hear my answer from my flag officer. Lantern. What do we tell her?"],
		["m10_cruiser", "voss", "Battlecruiser Unbowed is away. Biggest thing I have ever built. Biggest thing anyone has built since the Hammer. Use her well."],
		["m10_refuse_1", "hale", "Ashka Varr. This is the Sovereign. We have what is left of three peoples aboard, and none of them is yours to weigh. The answer is no."],
		["m10_refuse_2", "ashka", "Then you are thread after all. All broods. Take them."],
		["m10_stall_1", "hale", "Ashka Varr. It is a great deal to ask. My captains must be heard. Give me time to put it to them."],
		["m10_stall_2", "ashka", "Captains. You weave by committee. Very well. I have waited for suns to die. I can wait for you to talk."],
		["m10_stall_3", "ashka", "Your yards are burning bright, Solborn. You build while you beg. You weave badly, and I see every thread."],
		["m10_stall_4", "hale", "It was worth the try. All hands, she is coming, and she is angry."],
		["m10_battle_1", "hale", "All ships, this is it. Hold the line around the Sovereign. Nobody chases. Eight minutes."],
		["m10_thess_1", "thess", "Solborn. The Unspun are with you. You stood between my brood and the dark. Today I stand between yours."],
		["m10_battle_2", "marrow", "Second wave, starboard, with lance frigates. They will carve the Sovereign open if they reach her. Kill them at range."],
		["m10_corrigan_1", "corrigan", "Hale! I heard there was a spider fleet out here with nobody picking over it. Thought I would bring the family."],
		["m10_corrigan_2", "kettle", "Corrigan, I could kiss you. I will not. But I could."],
		["m10_battle_3", "kettle", "Third wave, coming up from below. Destroyers. Bombers, with me. We go for the engines."],
		["m10_wardens_1", "tenn_young", "Admiral. Something is coming up the drift behind us. It is singing. I know that song. It is from Tidewrack."],
		["m10_wardens_2", "marrow", "Ephyri wardens, the ones we fought. The pearls woke them. And this time they know whose side they are on."],
		["m10_battle_4", "marrow", "Fourth wave, both sides. This is everything she brought. Two minutes on the drive."],
		["m10_ashka_4", "ashka", "You bleed well. I will remember the taste of this. Now end."],
		["m10_heddle_1", "kettle", "The Heddle is burning! She is breaking in two. Their fighters have nowhere to land."],
		["m10_ashka_5", "ashka", "A carrier. A shuttle of the loom. I have ten more. Can you say the same of anything you have?"],
		["m10_hull", "voss", "Sovereign's hull is below half. We are venting from three decks. Admiral, she cannot take much more of this."],
		["m10_end_1", "voss", "Drive is charged! Field is forming. Everyone who is coming, come now."],
		["m10_end_2", "hale", "All ships, break off and close on the Sovereign. Allies, form on us. Nobody is left on this field. Nobody."],
		["m10_end_3", "ashka", "Go, then. Go to Aurelia. I will be there before you. I have always been there."],
		["m10_end_4", "hale", "We know. That is why we are coming."],
	]
