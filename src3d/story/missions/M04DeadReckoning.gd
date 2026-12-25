## Mission 4 -- Dead Reckoning.  The Shoals, at the edge of Sol's reach.
## Thin ice, no charts, and Mags Corrigan's toll gate.  First choice:
## pay her, or break her.  Then the Loom's hunters find the fleet.
extends SD2Mission


func info() -> Dictionary:
	return {
		"id": "m04_dead_reckoning", "title": "Dead Reckoning", "act": 2, "number": 4,
		"place": "The Shoals, outer dark", "date": "Drift day 23",
		"summary": "Refuel in the ice shoals, find a way through, and settle with the wrecker queen who owns the only charts.",
		"animatic": "anim_04", "brief": ["m04_brief_1", "m04_brief_2", "m04_brief_3"],
		"mood": "calm",
		"points": {
			"sovereign": Vector3(0, 0, 0), "ice_a": Vector3(40, -4, 26), "ice_b": Vector3(-56, 8, 50), "ice_c": Vector3(84, 10, -70),
			"gate": Vector3(-130, 0, -90), "gate_guard": Vector3(-112, 4, -76), "ambush": Vector3(70, -10, 60),
			"loom_a": Vector3(150, 20, 0), "loom_b": Vector3(30, -20, 150), "meet": Vector3(-40, 0, -30),
		},
		"start": {"resources": 500, "carry_fleet": true, "groups": [
			{"tag": "sovereign", "side": "player", "people": "solborn", "ships": {"mothership": 1}, "at": "sovereign"},
			{"tag": "fleet", "side": "player", "people": "solborn", "ships": {"interceptor": 10, "corvette": 5, "salvager": 1, "harvester": 3, "research_ship": 1}, "at": "sovereign", "spread": 6.0},
			{"tag": "tide", "side": "ally", "people": "ephyri", "ships": {"tide_ship": 1}, "at": "sovereign", "spread": 5.0, "order": ["guard", "sovereign"]},
			{"tag": "ice", "side": "neutral", "people": "none", "ships": {"ice_field": 3}, "at": "ice_a", "spread": 60.0},
			{"tag": "gate", "side": "neutral", "people": "wreckers", "ships": {"station": 1}, "at": "gate"},
			{"tag": "gate_guard", "side": "neutral", "people": "wreckers", "ships": {"interceptor": 10, "corvette": 6, "frigate": 2}, "at": "gate_guard", "spread": 8.0, "order": ["guard", "gate"]},
		]},
		"objectives": {
			"ice": {"text": "Harvest ice from the shoals to refuel the drive"},
			"refinery": {"text": "Build a refinery ship to shorten the haul", "kind": "secondary"},
			"sensors": {"text": "Research the deep sensor array"},
			"corrigan": {"text": "Settle with Mags Corrigan"},
			"toll": {"text": "Pay the toll: have the ore in the bank when her barge docks"},
			"break_gate": {"text": "Destroy the toll gate and take the charts from the wreck"},
			"hunters": {"text": "Destroy the Loom hunting pack"},
		},
	}


func _loom(tag: String, at: String, ships: Dictionary, target: String = "sovereign") -> Dictionary:
	return {"tag": tag, "side": "enemy", "people": "skethra", "ships": ships, "at": at, "spread": 9.0, "order": ["attack", target], "jump_in": true}


func beats() -> Array:
	return [
		{"id": "open", "when": {"t": 1.5}, "do": [
			["letterbox", true], ["camera", "sovereign", 6.0], ["say", "m04_open_1"], ["say", "m04_open_2"], ["say", "m04_open_3"], ["wait_said"],
			["letterbox", false], ["objective", "ice"], ["objective", "refinery"], ["ping", "ice", "ice_a", "Ice shoals"]]},
		{"id": "ambush", "when": {"collected": 400}, "do": [
			["spawn", {"tag": "jackals", "side": "enemy", "people": "wreckers", "ships": {"interceptor": 7, "corvette": 2}, "at": "ambush", "spread": 6.0, "order": ["attack", "fleet"], "jump_in": true}],
			["say_now", "m04_ambush_1"], ["say", "m04_ambush_2"]]},
		{"id": "refinery_built", "when": {"built": ["refinery", 1]}, "do": [["complete", "refinery"], ["say", "m04_refinery"]]},
		{"id": "ambush_done", "when": {"dead": "jackals"}, "do": [["say", "m04_ambush_3"], ["say", "m04_sensors_1"], ["objective", "sensors"]]},
		{"id": "sensors_done", "when": {"beat": "ambush_done", "researched": "deep_sensors"}, "do": [
			["complete", "sensors"], ["reveal", "gate", 50.0, 99999.0], ["ping", "gate", "gate", "Toll gate"],
			["say", "m04_sensors_2"], ["say", "m04_corrigan_1"], ["say", "m04_corrigan_2"], ["say", "m04_corrigan_3"], ["say", "m04_hale_1"], ["wait_said"],
			["objective", "corrigan"],
			["choice", "corrigan", "m04_choice", [["deal", "Pay the toll (1500 ore)"], ["refuse", "Refuse and break the gate"]]]]},
		# --- she is paid
		{"id": "deal", "when": {"flag": ["corrigan", "deal"], "beat": "sensors_done"}, "do": [
			["complete", "corrigan"], ["say", "m04_deal_1"], ["say", "m04_deal_2"], ["objective", "toll"],
			["spawn", {"tag": "barge", "side": "neutral", "people": "wreckers", "ships": {"transport": 1}, "at": "gate_guard", "order": ["dock", "sovereign"]}]]},
		{"id": "deal_paid", "when": {"beat": "deal", "docked": ["barge", "sovereign", 4.0], "banked": 1500, "obj_done": "ice"}, "do": [
			["grant", {"resources": -1500}], ["complete", "toll"], ["say", "m04_deal_3"], ["say", "m04_deal_4"], ["wait", 5.0], ["run", "hunters"]]},
		# --- she is refused
		{"id": "refuse", "when": {"flag": ["corrigan", "refuse"], "beat": "sensors_done"}, "do": [
			["complete", "corrigan"], ["say", "m04_refuse_1"], ["say", "m04_refuse_2"], ["objective", "break_gate"], ["mood", "battle"],
			["hand_over", "gate", "enemy"], ["hand_over", "gate_guard", "enemy"], ["order", "gate_guard", ["attack", "sovereign"]]]},
		{"id": "gate_half", "when": {"beat": "refuse", "hp_below": ["gate", 0.5]}, "do": [["say", "m04_refuse_3"]]},
		{"id": "gate_dead", "when": {"beat": "refuse", "dead": "gate", "obj_done": "ice"}, "do": [
			["complete", "break_gate"], ["grant", {"resources": 900}], ["say", "m04_refuse_4"], ["say", "m04_refuse_5"], ["wait", 5.0], ["run", "hunters"]]},
		{"id": "ice_done", "when": {"collected": 2400}, "do": [["complete", "ice"], ["unping", "ice"], ["say", "m04_ice_done"]]},
		# --- the Loom finds them either way
		{"id": "hunters", "do": [
			["mood", "battle"], ["spawn", _loom("pack1", "loom_a", {"interceptor": 10, "corvette": 6, "frigate": 3})],
			["spawn", _loom("pack2", "loom_b", {"bomber": 6, "frigate": 2})],
			["say_now", "m04_loom_1"], ["say", "m04_loom_2"], ["objective", "hunters"], ["wait", 20.0], ["run", "hunters_help"]]},
		{"id": "hunters_help", "do": []},
		{"id": "help_deal", "when": {"beat": "hunters_help", "flag": ["corrigan", "deal"]}, "do": [
			["hand_over", "gate_guard", "ally"], ["order", "gate_guard", ["attack", "pack1"]], ["say", "m04_help_1"], ["say", "m04_help_2"]]},
		{"id": "help_refuse", "when": {"beat": "hunters_help", "flag": ["corrigan", "refuse"]}, "do": [["say", "m04_nohelp_1"]]},
		{"id": "hunters_dead", "when": {"beat": "hunters", "all": [{"dead": "pack1"}, {"dead": "pack2"}]}, "do": [
			["complete", "hunters"], ["mood", "calm"], ["say", "m04_end_1"]]},
		{"id": "end_deal", "when": {"beat": "hunters_dead", "flag": ["corrigan", "deal"]}, "do": [["say", "m04_end_deal"], ["say", "m04_end_2"], ["wait_said"], ["win"]]},
		{"id": "end_refuse", "when": {"beat": "hunters_dead", "flag": ["corrigan", "refuse"]}, "do": [["say", "m04_end_refuse"], ["say", "m04_end_2"], ["wait_said"], ["win"]]},
		{"id": "sovereign_lost", "bad": true, "when": {"dead": "sovereign"}, "do": [["lose", "cmd_sovereign_lost"]]},
	]


func lines() -> Array:
	return [
		["m04_brief_1", "hale", "Twenty three days out. The Sun is one star among the others now. The first drift cost us most of our reaction mass, and the next one is longer."],
		["m04_brief_2", "marrow", "We have come out in the Shoals. Loose ice, old comets, no charts. The tide ship knows where we are going, but not what is in the way. For that we need local knowledge, and out here local knowledge has a price."],
		["m04_brief_3", "hale", "Harvest the ice. Keep your escorts close to the harvesters. And find me a way through."],
		["m04_open_1", "hale", "Drift complete. All ships report. Voss, how is my drive?"],
		["m04_open_2", "voss", "Thirsty, Admiral. The tanks are near dry. There is ice all around us, and ice will do. Bring me a great deal of it."],
		["m04_open_3", "tenn", "This is a shallow place. Things that hunt come to the shallows. Harvest quickly."],
		["m04_ambush_1", "kettle", "Contacts, coming out from behind the ice. Wreckers, out here? They are going for the harvesters."],
		["m04_ambush_2", "hale", "Escorts, cover the harvesters. Those are worth more than fighters today."],
		["m04_ambush_3", "kettle", "That is the last of them. They knew exactly where to wait for us."],
		["m04_refinery", "voss", "Refinery ship is on station. Harvesters can unload out there now and save themselves the trip home."],
		["m04_sensors_1", "marrow", "They did not find us by luck. Someone out here is watching. Give me the deep sensor array, and I will watch back."],
		["m04_sensors_2", "marrow", "Array is up. And there she is. A station, a toll gate, sitting on the only clear lane through the Shoals. I know that transponder."],
		["m04_corrigan_1", "corrigan", "Well. Ilsa Marrow, on a warship, working for nothing. The end of the world really has come."],
		["m04_corrigan_2", "corrigan", "Mags Corrigan, for those who have not had the pleasure. These are my shoals. I have the only charts, and you have the only ship worth robbing in ten light years. I would rather sell than rob. It is less work."],
		["m04_corrigan_3", "corrigan", "Fifteen hundred in refined ore, and I walk you through. Say no, and my boys keep nibbling until you run dry."],
		["m04_hale_1", "marrow", "She will keep the bargain, Admiral. She always does. It is the only reason anyone deals with her. But that ore is a week of building."],
		["m04_choice", "hale", "Lantern, this one is yours to call. Do we pay her, or do we break her?"],
		["m04_deal_1", "hale", "Corrigan, you have a deal. Send your barge."],
		["m04_deal_2", "corrigan", "Smart woman. Barge is on its way. Have it loaded when it docks, and do keep harvesting. I do not take promises."],
		["m04_deal_3", "corrigan", "Paid in full. Charts are on your screens. Pleasure doing business with the last of the human race."],
		["m04_deal_4", "marrow", "The charts are good. She has marked a lane clear to the far side."],
		["m04_refuse_1", "hale", "Corrigan, I have a million people aboard and no ore to spare for thieves. Stand aside."],
		["m04_refuse_2", "corrigan", "A million, is it. Then you can afford to lose a few. All boats, take what you can carry."],
		["m04_refuse_3", "corrigan", "You are scratching my paint, Admiral. Marrow, tell her how this ends."],
		["m04_refuse_4", "kettle", "Toll gate is breaking up. Corrigan's launch got clear before it went. She always does."],
		["m04_refuse_5", "marrow", "Salvage teams have her chart room. It is all here. And a fair pile of ore she took from other people."],
		["m04_ice_done", "voss", "Tanks are full. That is enough ice for the next drift, with a little over for the galley."],
		["m04_loom_1", "marrow", "Jump signatures, and these are not wreckers. Skethra hulls. The Loom has followed the fragment. It is still calling them."],
		["m04_loom_2", "hale", "Then they will keep coming until we learn to shut it up. All wings, engage. Frigates are the priority."],
		["m04_help_1", "corrigan", "Those spiders are bad for trade, and you are a paying customer. Boys, earn your keep. Hit them."],
		["m04_help_2", "kettle", "I never thought I would be glad to see wreckers on my wing."],
		["m04_nohelp_1", "marrow", "What is left of Corrigan's people are watching from the ice. They will not lift a claw for us now."],
		["m04_end_1", "hale", "Pack destroyed. Voss, I want that fragment silenced before we drift again."],
		["m04_end_deal", "corrigan", "Not bad, Admiral. If you ever need a navy with flexible morals, you know the frequency. It will cost you."],
		["m04_end_refuse", "corrigan", "This is Corrigan, on a very small boat. I will remember this, Hale. I remember everything."],
		["m04_end_2", "tenn", "The lane is open. Beyond it is a place we have not seen since before your people had fire. We ask a kindness of you there."],
	]
