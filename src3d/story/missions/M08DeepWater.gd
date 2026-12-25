## Mission 8 -- Deep Water.  The Deeps, a blind nebula.  Fuel for the
## longest drift, a hunter called the Distaff, and the day the tide ship
## puts itself between the Sovereign and the lance.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m08_deep_water", "title": "Deep Water", "act": 2, "number": 8,
		"place": "The Deeps", "date": "Drift day 79",
		"summary": "Harvest the nebula for the long drift while a Loom hunter stalks the fleet through the murk.",
		"animatic": "anim_08", "brief": ["m08_brief_1", "m08_brief_2", "m08_brief_3"],
		"mood": "eerie",
		"points": {
			"sovereign": Vector3(0, 0, 0), "gas_a": Vector3(50, 6, 40), "gas_b": Vector3(-70, -10, 30), "gas_c": Vector3(10, 14, -90),
			"stalk_a": Vector3(110, 0, 90), "stalk_b": Vector3(-130, 10, -20), "stalk_c": Vector3(40, -20, -150),
			"distaff": Vector3(-20, 20, -170), "lee": Vector3(6, 0, -10),
		},
		"start": {"resources": 900, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 12, "bomber": 6, "corvette": 6, "frigate": 4, "salvager": 2, "harvester": 4, "refinery": 1, "research_ship": 1}, "at": "sovereign", "spread": 7.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "lee", "order": ["guard", "sovereign"]},
			{"tag": "gas", "side": "neutral", "people": "none", "ships": {"gas_cloud": 3}, "at": "gas_a", "spread": 70.0},
		]},
		"objectives": {
			"gas": {"text": "Harvest the nebula for the long drift"},
			"repair": {"text": "Research field repair and build two repair corvettes", "kind": "secondary"},
			"stalkers": {"text": "Destroy the stalking packs"},
			"survive": {"text": "The Sovereign must survive the Distaff"},
			"distaff": {"text": "Destroy the Distaff"},
		},
	}


func _pack(tag: String, at: String, ships: Dictionary, target: String = "fleet") -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 8.0, "order": ["attack", target], "cloaked": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["hazard", "nebula", {"sensor_range": 0.35}], ["letterbox", true], ["camera", "sovereign", 6.0],
			["say", "m08_open_1"], ["say", "m08_open_2"], ["say", "m08_open_3"], ["wait_said"], ["letterbox", false],
			["objective", "gas"], ["objective", "repair"], ["ping", "gas", "gas_a", "Dense gas"]]},
		{"id": "repair_done", "when": {"researched": "field_repair", "built": ["repair_corvette", 2]}, "do": [["complete", "repair"], ["say", "m08_repair"]]},
		{"id": "stalk_1", "when": {"collected": 500}, "do": [
			["spawn", _pack("stalk1", "stalk_a", {"interceptor": 8, "corvette": 4})], ["say_now", "m08_stalk_1"], ["say", "m08_stalk_2"], ["objective", "stalkers"], ["mood", "battle"]]},
		{"id": "quiet_1", "when": {"dead": "stalk1"}, "do": [["mood", "eerie"], ["say", "m08_quiet_1"], ["say", "m08_quiet_2"]]},
		{"id": "stalk_2", "when": {"collected": 1400, "beat": "quiet_1"}, "do": [
			["spawn", _pack("stalk2", "stalk_b", {"bomber": 8, "frigate": 3}, "sovereign")], ["spawn", _pack("stalk2b", "stalk_c", {"interceptor": 10, "corvette": 4})],
			["say_now", "m08_stalk_3"], ["mood", "battle"]]},
		{"id": "stalkers_dead", "when": {"beat": "stalk_2", "all": [{"dead": "stalk2"}, {"dead": "stalk2b"}]}, "do": [["complete", "stalkers"], ["mood", "eerie"], ["say", "m08_stalk_4"]]},
		{"id": "gas_done", "when": {"collected": 2600}, "do": [["complete", "gas"], ["unping", "gas"], ["say", "m08_gas_done"]]},
		{"id": "distaff", "when": {"beat": "gas_done", "obj_done": "stalkers"}, "do": [
			["wait", 8.0], ["letterbox", true], ["camera", "distaff", 7.0], ["mood", "battle"],
			["spawn", {"tag": "distaff", "side": "enemy", "people": "skethra", "ships": {"distaff": 1}, "at": "distaff", "order": ["attack", "sovereign"]}],
			["spawn", {"tag": "distaff_escort", "side": "enemy", "people": "skethra", "ships": {"frigate": 4, "ion_frigate": 2, "interceptor": 12}, "at": "distaff", "spread": 12.0, "order": ["guard", "distaff"]}],
			["invulnerable", "distaff", true], ["sfx", "lance_charge", "distaff"],
			["say", "m08_distaff_1"], ["say", "m08_distaff_2"], ["say", "m08_distaff_3"], ["wait_said"], ["letterbox", false],
			["objective", "survive"], ["say", "m08_distaff_4"]]},
		{"id": "lance", "when": {"beat": "distaff", "said": "m08_distaff_4", "any": [{"hp_below": ["sovereign", 0.45]}, {"after": ["distaff", 150.0]}]}, "do": [
			["letterbox", true], ["camera", "tide", 8.0], ["invulnerable", "sovereign", true], ["order", "tide", ["move", "lee"]],
			["say_now", "m08_tenn_1"], ["say", "m08_hale_1"], ["say", "m08_tenn_2"], ["say", "m08_tenn_3"], ["wait_said"],
			["sfx", "ephyri_death", "tide"], ["remove", "tide"], ["flag", "tenn", "reborn"], ["wait", 2.0],
			["invulnerable", "distaff", false], ["invulnerable", "sovereign", false], ["stance", "distaff", "stunned"],
			["say", "m08_marrow_1"], ["say", "m08_hale_2"], ["wait_said"], ["letterbox", false],
			["complete", "survive"], ["objective", "distaff"], ["ping", "distaff", "distaff", "The Distaff"]]},
		{"id": "distaff_dead", "when": {"beat": "lance", "dead": "distaff"}, "do": [
			["complete", "distaff"], ["unping", "distaff"], ["mood", "eerie"], ["sfx", "capexplode", "distaff"], ["wait", 4.0],
			["letterbox", true], ["camera", "lee", 8.0],
			["spawn", {"tag": "ephyra", "side": "ally", "people": "ephyri", "ships": {"ephyra_pod": 1}, "at": "lee", "order": ["dock", "sovereign"]}],
			["say", "m08_end_1"], ["say", "m08_end_2"], ["say", "m08_end_3"], ["say", "m08_end_4"], ["say", "m08_end_5"], ["wait_said"], ["letterbox", false], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func lines() -> Array:
	return [
		["m08_brief_1", "hale", "The anchor Thess charted hangs over a star we cannot reach on what is in the tanks. The crossing is the longest we have tried. For that we need fuel, more than ice can give us."],
		["m08_brief_2", "marrow", "So we are going into the Deeps. A nebula, rich as cream. It is also blind. Sensors reach a third of their range in there, and theirs are better than ours."],
		["m08_brief_3", "tenn", "In deep water, stay near the light, Admiral. We will keep our ship beside yours. Whatever comes, we will be beside you."],
		["m08_open_1", "kettle", "I cannot see my own wingtips. Lantern wing is flying on instruments and prayer."],
		["m08_open_2", "voss", "The gas is as good as promised. Harvesters, get in there. I want the tanks brimming."],
		["m08_open_3", "marrow", "Keep everything close. If we cannot see them, the only warning will be the shooting."],
		["m08_repair", "voss", "Repair corvettes are flying. They will patch a hull in the field so you need not limp it home. Keep them behind the line."],
		["m08_stalk_1", "kettle", "Contact! Right on top of the harvesters. They came out of nowhere."],
		["m08_stalk_2", "marrow", "A stalking pack. They have been pacing us since we came in. There will be others."],
		["m08_quiet_1", "kettle", "That pack is done. And now it is quiet again. I hate the quiet in here."],
		["m08_quiet_2", "tenn", "Something large is moving in the deep. We feel it on our skin. It is not in a hurry."],
		["m08_stalk_3", "marrow", "Two packs at once, either side. Bombers on the Sovereign. This is a drive, Admiral. They are herding us."],
		["m08_stalk_4", "hale", "Herding us toward what, Marrow?"],
		["m08_gas_done", "voss", "Tanks are full to the caps. We have the fuel for the long drift. I suggest we take it and go."],
		["m08_distaff_1", "marrow", "There. Dead ahead. That is no frigate. It is a kilometre long and most of it is one gun."],
		["m08_distaff_2", "ashka", "This is the Distaff. I drew out your thread with it, league by league, and now I wind it in. You fed well in my larder, Solborn. So shall I."],
		["m08_distaff_3", "voss", "It is charging a lance. Admiral, our armour was not built for that. Nothing was."],
		["m08_distaff_4", "hale", "All ships, attack that vessel. Everything we have."],
		["m08_tenn_1", "tenn", "Admiral Hale. The lance is wound. It will not miss, and you will not live through it. We are moving our ship into its path."],
		["m08_hale_1", "hale", "Tenn, no. Break off. That is not a request."],
		["m08_tenn_2", "tenn", "You carried our dead out of Tidewrack. You did not have to. It is a small thing, to stand between."],
		["m08_tenn_3", "tenn", "Do not grieve as your people do. We do not end. We begin again, smaller. Look for us after."],
		["m08_marrow_1", "marrow", "The tide ship took the whole lance. It is gone. And the Distaff is dark. The burst has blinded it. Its shields are down."],
		["m08_hale_2", "hale", "All ships. Kill it. Kill it now."],
		["m08_end_1", "kettle", "Distaff is breaking up. Admiral. There is something in the wreckage of the tide ship. Small. It is alive."],
		["m08_end_2", "voss", "We have it in the cradle. It is a pod, no bigger than a launch. There is one Ephyri in it, and she is no larger than a child."],
		["m08_end_3", "tenn_young", "We are. I am. It is very bright here. Are you the Admiral? I think I remember a lantern."],
		["m08_end_4", "hale", "Yes. I am the Admiral. You are safe. You are aboard the Sovereign."],
		["m08_end_5", "tenn_young", "Sovereign. That is a good word. I will keep that one."],
	]
