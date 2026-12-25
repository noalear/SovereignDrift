## Writes docs/SD2_STORY.md, the storyboard of the campaign, from the
## mission scripts themselves, so the document can not drift from the
## game.  The prose that is not in the scripts (premise, cast, how each
## mission plays) lives here.
##
##   godot --headless --path . -s tools/sd2/story_doc.gd
extends SceneTree

const OUT := "res://docs/SD2_STORY.md"

const PREMISE := """Eleven years ago the Frontier War ended when the Solborn drove the Skethra flagship, the Hammer of Mars, into the Sun. Everyone called it a victory. But the Hammer carried a star tap, a thing the Skethra call an **anchor**, and it did not die in the fire. It took hold and began to drink. The astronomers named the dark place it made **the Wound**, and they gave the Sun ten years.

The Ephyri, the old drifters who have watched suns die before, did not offer rescue. They offered a heading: a blue world far across the dark that they call **Aurelia**, where their own people once went into the sea to sleep.

So the Solborn built one ship. Not a warship: a shipyard that can fly, a refinery, a city, a seed. They named her **Sovereign**. She has room for one million of eleven billion. The campaign begins on the day she leaves the slipway at Ceres, ten years early, because the Sun has just told everyone it does not have ten years.

What follows is an exodus in the Homeworld tradition. The fleet you end a mission with is the fleet you start the next one with. What you research, you keep. Who you help, comes back for you. And the thing that killed the Sun is not a weapon at all: it is one strand of a web that a single Skethra matriarch, the Loom Mother, is weaving between the stars to feed her brood forever. Somewhere on the way to Aurelia the Sovereign stops running from it."""

const PEOPLES := [
	["Solborn", "Humans, people born under Sol. Plain, stubborn, good at building things under pressure. Their fleet is the player's fleet: kinetic guns, armour, strike craft in numbers."],
	["Ephyri", "Jellyfish people, aquatic, ancient. They do not die so much as begin again, smaller. They speak as \"we\", measure distance in lifetimes, and sing to their machines. Their dead cities are guarded by automatic sentinels that do not know the war is over."],
	["Skethra", "Spiders. Most serve the Loom Mother and her web; they fight in swarms and drag prey away alive. The Unspun are Skethra who cut themselves out of the web and are hunted for it."],
]

const CAST := [
	["hale", "Admiral Hale", "Fleet Command. The voice the player hears most. She put the Hammer into the Sun herself and carries that. Dry, exact, never raises her voice."],
	["marrow", "Ilsa Marrow", "Fleet Intelligence. Used to sell secrets at Jupiter. Reads the enemy, delivers the bad news, enjoys being right less than she pretends."],
	["voss", "Yardmaster Voss", "Fabrication. Everything the Sovereign builds goes through him. Calls the yard hands \"my people\"."],
	["kettle", "Strike Lead Kettle", "Leads Lantern wing. The fleet's morale, and its mouth. Names a star after his squadron."],
	["ruiz", "Captain Ruiz", "Senior frigate captain. Laconic. Speaks for the line ships."],
	["tenn", "Speaker Tenn", "The Ephyri guide aboard the tide ship. Formal, kind, immeasurably old. Dies shielding the Sovereign in mission 8."],
	["tenn_young", "Tenn, reborn", "The same Ephyri, begun again as a child. Remembers a lantern. Hears stars. Tells the truth because she has not learned not to."],
	["ashka", "Loom Mother Ashka Varr", "The antagonist. A thousand years old, patient, courteous, and entirely sincere: she is saving her children the only way she knows."],
	["thess", "Thess the Unspun", "A Skethra weaver who cut an anchor once and has been running since. An ally if the player shelters his people."],
	["corrigan", "Mags Corrigan", "Wrecker queen of the Shoals. Owns the only charts of the outer dark. Fair, in her way, if paid."],
	["narrator", "The Chronicler", "Narrates the storyboards between missions, looking back from long after."],
]

const PLAYS := {
	"m01_slipway": "The tutorial, in disguise. Voss wants ore, so you build collectors; ore pays for a research vessel; research gives the strike drive; the drive gives Kettle his wing, and the wing clears a gunnery range. Then the Sun throws a flare, the sensors go white, and wreckers jump in under the noise: one raid on the unarmed yard tugs, a second with salvage boats that mean to latch on to the Sovereign herself. Hale's answer is the campaign's first turn: they do not wait ten years. They go to Earth today.",
	"m02_last_convoy": "Six arks lift from Earth in three pairs. Each carries a city and each can lift only once. They crawl to the Sovereign through the wreckage of the old war while wrecker wings come for them, and a storm front from the Sun counts down over everything. Corvettes are the new answer to massed fighters. When the last ark is in, the front is seventy five seconds out and everything outside the Sovereign's shadow burns. Three arks must live. The game remembers how many did.",
	"m03_hammerfall": "Hale takes the Sovereign sunward, into Mercury's shadow, to look at what she planted. Probes fly to three survey points over the Wound, and anything outside the shadow cooks. The survey finds a fragment of the anchor, and three Loom scouts find the survey: kill them before their clock runs out or the Loom comes early and in greater strength. A salvage corvette tows the fragment home. Then the fleet holds three waves for five minutes while the drift drive charges, and the Sovereign makes her first jump with a piece of the enemy in her cold bay.",
	"m04_dead_reckoning": "The first quiet water: an ice shoal to refuel in, and jackals who live off ships that do. The way on is charted by one person, Mags Corrigan, and she charges a toll. **Choice.** Pay her 1500 ore and her gate guards fight beside you when the Loom's hunting pack arrives; refuse, and you break her gate, take the charts from the wreck with 900 in salvage, and fight the pack alone. She does not forget either answer.",
	"m05_tidewrack": "A dead Ephyri city, drowned in its own ice. Three reefs hold three memory pearls, the stored dead of a people, and the city's automatic sentinels wake as the fleet comes near. Bombers crack the wardens. The first pearl teaches the yards Ephyri shield lattice. Two Loom spinners are watching from the dark: find them, or the Loom comes twice. The tide ship must live. At the end the fleet holds while Tenn sings the pearls awake, and one of them is a pilot who knows the way to the birth sea.",
	"m06_the_web": "The Sovereign comes out of the drift already caught. Four anchor spinners hold her at the corners of a snare, the hull groans and loses plate every minute, and reelers come in waves to drag ships away alive. Frigates arrive just in time to matter. When the third spinner dies the web tightens and everything the Loom has nearby comes in. Cut the fourth, survive the spin up, jump.",
	"m07_cutstrand": "Skethra are killing Skethra over a broken moon. **Choice**, at once and under fire: shelter the Unspun, and defend four brood ships full of children through three hunter waves; or stand off, let the hunt finish, and pick the wreck clean. Sheltering wins Thess, his web mines and strand cutters, and a fleet that comes back twice. Standing off wins 2200 ore, a data core and silence. Either way the truth comes out, from a living weaver or a dead one's records: the web is a larder, every anchor drinks a sun, and an anchor has been cut before.",
	"m08_deep_water": "A nebula so thick the sensors reach a third as far. The fleet has to harvest it for the long drift while packs stalk the collectors through the murk, and repair corvettes keep the line standing. Then the Distaff arrives, the Loom Mother's lance ship, and winds a shot the Sovereign can not survive. Tenn moves the tide ship into its path. The fleet kills the Distaff in what is left of the light, and in the wreck of the tide ship finds one small pod, with one small Ephyri in it, who thinks she remembers a lantern.",
	"m09_lantern_road": "The first attack the Sovereign chooses to make. A working anchor hangs over a living gold star that Kettle names Lantern. Three tethers carry its shield: cut all three, in any order, then the anchor. The yards launch their first destroyer. A half crewed Loom carrier sits at the anchor's yard, and salvage corvettes can take it whole. The Loom does not wait to be besieged: it sends three sorties at the Sovereign until the shield falls. When the anchor breaks, the star gets brighter. It can be undone. Not for the Sun, which is eleven years deep and three months behind. For the next one.",
	"m10_brood_war": "The Loom Mother comes herself, with more ships than Kettle can count, and offers thread instead of teeth: the fragment, the pearls and the traitors, and she will anchor no sun the Solborn nest beside. **Choice.** Refuse, and the battle begins now. Pretend to consider it, and build for two minutes while she waits, then take the strike she sends when she sees through it. After that it is eight minutes of drive charge against four waves, and this is where the campaign pays its debts: the Unspun arrive if they were sheltered, Corrigan's wreckers if she was paid, and if the Sovereign has no friends at all, the sentinels of Tidewrack answer the pearls.",
	"m11_aurelia": "Aurelia is blue, and held. Three picket stations watch the birth sea. The fleet harvests the ring to stock the yards, breaks the pickets, and brings the bloom ship down to the water. Then it holds for five minutes against three counter attacks while the sea wakes. What comes up through the clouds is a people: hundreds of Ephyri hulls, grown in the deep and waiting ten thousand years for someone to turn on the light.",
	"m12_cut_the_thread": "The Great Loom hangs over Aurelia's sun and the sun is going out: twenty five minutes. Every friend the player made arrives in the first two minutes. Four spires fall. Then the Sovereign herself, the ship that has been protected for eleven missions, has to be flown into the Eye, because the fragment she has carried since Mercury is the only counter anchor there is. Three minutes to wind it, with everything the Loom Mother has left coming in. The pulse takes the whole web apart, strand after strand, and drops the shield on the Spindle. Then it is only a ship.",
}

const CARRIES := {
	"m02_last_convoy": "`arks_saved` (3 to 6): spoken of later, and sets the mood of the ending.",
	"m03_hammerfall": "`fragment = aboard`; `loom_warned = early | late` (an extra wave here if the scouts report).",
	"m04_dead_reckoning": "`corrigan = deal | refuse`: her fleet joins in missions 10 and 12 if paid.",
	"m05_tidewrack": "`tidewrack_spinners = dead` spares the second Loom wave; the pearls bring the sentinels in mission 10 if the Sovereign has no other friends.",
	"m07_cutstrand": "`unspun = shelter | leave`: Thess and his fleet in missions 9, 10 and 12, or Marrow reading a dead man's records.",
	"m08_deep_water": "`tenn = reborn`: Tenn speaks with a child's voice from here on.",
	"m09_lantern_road": "`loomship = taken`: the prize carrier and its wing join the player in mission 12.",
	"m10_brood_war": "`bargain = refuse | stall`; `heddle = dead` if her carrier was killed.",
	"m11_aurelia": "`ephyri = awake`: the shoal fights in mission 12.",
}

const TEACHES := {
	"m01_slipway": "Collectors, research vessel, strike drive, interceptors",
	"m02_last_convoy": "Corvette chassis, escorting",
	"m03_hammerfall": "Probes, salvage, holding a line",
	"m04_dead_reckoning": "Mobile refinery, sensors, first choice",
	"m05_tidewrack": "Plasma bombs and bombers, salvage under fire, shields",
	"m06_the_web": "Frigate chassis, fighting on a clock",
	"m07_cutstrand": "Lance weapons, second choice",
	"m08_deep_water": "Nebula harvesting, field repair",
	"m09_lantern_road": "Capital chassis, destroyers, capturing a capital ship",
	"m10_brood_war": "Battlecruiser, third choice, allies",
	"m11_aurelia": "Combined arms assault and defence",
	"m12_cut_the_thread": "Everything",
}


func _init() -> void:
	var out := PackedStringArray()
	out.append("# Sovereign Drift II: %s" % SD2Campaign.TITLE)
	out.append("")
	out.append("_The storyboard of the campaign. Generated from the mission scripts by `tools/sd2/story_doc.gd`; edit the scripts or that tool, not this file._")
	out.append("")
	out.append("## Premise")
	out.append("")
	out.append(PREMISE)
	out.append("")
	out.append("## The three peoples")
	out.append("")
	for p in PEOPLES:
		out.append("- **%s.** %s" % [p[0], p[1]])
	out.append("")
	out.append("## Difficulty")
	out.append("")
	out.append("Picked on the campaign screen and kept in the save. It changes how much hull damage ships take and nothing else (shields soak the same), so the story, the clocks and the fleets are the same at every setting.")
	out.append("")
	for i in SD2Campaign.DIFFICULTIES.size():
		out.append("- **%s.** %s (fleet takes x%.2f, the enemy x%.2f)" % [SD2Campaign.DIFFICULTIES[i], SD2Campaign.DIFFICULTY_NOTES[i], SD2Campaign.DIFFICULTY_DAMAGE[i][0], SD2Campaign.DIFFICULTY_DAMAGE[i][1]])
	out.append("Each mission keeps its best result as stars on the campaign screen: one for the win, a second for doing every bonus objective, a third for doing that on %s." % SD2Campaign.DIFFICULTIES[SD2Campaign.DIFFICULTIES.size() - 1])
	out.append("")
	out.append("## Cast")
	out.append("")
	out.append("| Voice | Who | Kokoro voice | Lines |")
	out.append("|---|---|---|---|")
	var counts := {}
	var all: Dictionary = SD2Lines.all()
	for id in all:
		var sp: String = all[id]["speaker"]
		counts[sp] = int(counts.get(sp, 0)) + 1
	for c in CAST:
		var sp: Dictionary = SD2Lines.SPEAKERS.get(c[0], {})
		out.append("| **%s** | %s | `%s`, %s | %d |" % [c[1], c[2], sp.get("voice", "?"), sp.get("fx", "?"), int(counts.get(c[0], 0))])
	out.append("")
	out.append("Ship crews answer orders in eleven more voices (two per ship class, one for the Sovereign). Altogether %d recorded lines." % all.size())
	out.append("")
	out.append("## Shape")
	out.append("")
	out.append("| # | Mission | Act | Place | New to the player |")
	out.append("|---|---|---|---|---|")
	for mid in SD2Campaign.MISSIONS:
		var i: Dictionary = SD2Campaign.load_mission(mid).info()
		out.append("| %d | **%s** | %s | %s | %s |" % [i["number"], i["title"], SD2Campaign.ACTS[i["act"]], i["place"], TEACHES.get(mid, "")])
	out.append("")
	out.append("Three acts. **Hammerfall** (1 to 3) is leaving: the yards, Earth, the Sun. **The Drift** (4 to 8) is the crossing: strangers, the truth about the web, and what it costs. **The Far Shore** (9 to 12) is the turn: the Sovereign stops running, breaks an anchor, and goes to break the Loom.")
	out.append("")
	out.append("### The three choices")
	out.append("")
	out.append("1. **Corrigan's toll** (mission 4). Pay a wrecker queen or break her gate.")
	out.append("2. **The Unspun** (mission 7). Shelter the enemy's children or let the hunt finish.")
	out.append("3. **The Loom Mother's bargain** (mission 10). Refuse her to her face or lie to her.")
	out.append("")
	out.append("The first two decide who comes when the Sovereign is surrounded in mission 10 and who stands with her at the Great Loom. A player who helped no one is not punished with a loss: the dead of Tidewrack answer instead. The ending is the same victory; who is there to see it is not.")
	out.append("")
	var act := 0
	for mid in SD2Campaign.MISSIONS:
		var m := SD2Campaign.load_mission(mid)
		var i: Dictionary = m.info()
		if int(i["act"]) != act:
			act = int(i["act"])
			out.append("# Act %d: %s" % [act, SD2Campaign.ACTS[act]])
			out.append("")
		out.append("## %d. %s" % [i["number"], i["title"]])
		out.append("")
		out.append("_%s. %s._" % [i["place"], i["date"]])
		out.append("")
		out.append("**%s**" % i["summary"])
		out.append("")
		var anim: Dictionary = SD2Lines.ANIMATICS.get(i.get("animatic", ""), {})
		if not anim.is_empty():
			out.append("### Storyboard: \"%s\"" % anim["title"])
			out.append("")
			out.append("| Shot | Picture | Narration |")
			out.append("|---|---|---|")
			var n := 1
			for shot in anim["shots"]:
				out.append("| %d | %s | %s |" % [n, SCENES.get(shot[2], shot[2]), shot[1]])
				n += 1
			out.append("")
		out.append("### Briefing")
		out.append("")
		for lid in i.get("brief", []):
			out.append("> **%s:** %s" % [_who(lid), SD2Lines.text(lid)])
			out.append(">")
		out.remove_at(out.size() - 1)
		out.append("")
		out.append("### How it plays")
		out.append("")
		out.append(PLAYS.get(mid, ""))
		out.append("")
		out.append("### Objectives")
		out.append("")
		for oid in i["objectives"]:
			var o: Dictionary = i["objectives"][oid]
			out.append("- %s%s" % [o["text"], " _(bonus)_" if o.get("kind", "") == "secondary" else ""])
		out.append("")
		for b in m.beats():
			for a in b.get("do", []):
				if a[0] == "choice":
					out.append("### Choice")
					out.append("")
					out.append("> **%s:** %s" % [_who(a[2]), SD2Lines.text(a[2])])
					out.append("")
					for opt in a[3]:
						out.append("- **%s**" % opt[1])
					out.append("")
		if CARRIES.has(mid):
			out.append("### Carries forward")
			out.append("")
			out.append(CARRIES[mid])
			out.append("")
		out.append("<details><summary>Full script (%d lines)</summary>" % m.lines().size())
		out.append("")
		for row in m.lines():
			out.append("- `%s` **%s:** %s" % [row[0], _name(row[1]), row[2]])
		out.append("")
		out.append("</details>")
		out.append("")
	out.append("# Production notes")
	out.append("")
	out.append(NOTES)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	print("wrote %s (%d lines)" % [OUT, out.size()])
	quit()


func _who(line_id: String) -> String:
	return _name(SD2Lines.speaker(line_id))


func _name(speaker: String) -> String:
	for c in CAST:
		if c[0] == speaker:
			return c[1]
	return speaker.capitalize()


## What each storyboard picture shows (the sketch names in SD2Lines.ANIMATICS).
const SCENES := {
	"hammer_fall": "A burning dreadnought falls into the limb of the Sun",
	"sun_wound": "The Sun, with a dark knot in it and threads running out",
	"earth_winter": "Earth from orbit, ice past the tropics",
	"tide_ship": "An Ephyri tide ship, a glass bell trailing light",
	"slipway": "The Sovereign in the Ceres slipway, gantries falling away",
	"sovereign": "The Sovereign alone against the stars",
	"crowd": "A crowd under a launch tower, faces lit from above",
	"arks": "Six arks on their towers along the equator",
	"wreck_field": "The wreckage of the old war in high orbit",
	"mercury": "Mercury, black against the Sun",
	"drift": "The fleet in the drift, stars pulled into lines",
	"corridor": "A corridor of the Sovereign, crowded, lived in",
	"fragment": "The anchor fragment in the cold bay, humming",
	"tidewrack": "A drowned Ephyri city under ice",
	"pearl": "A memory pearl, lit from inside",
	"web": "Strands of the Loom's web closing on the Sovereign",
	"web_map": "A star chart with the web drawn across it, sun to sun",
	"web_fading": "The web going dark, strand by strand",
	"broken_moon": "A broken moon, ships burning around it",
	"nebula": "The Deeps: green murk, shapes in it",
	"ephyra": "A small pod with one light in it",
	"anchor_star": "A gold star with a wheel of black iron before it",
	"skethra_fleet": "The Loom's fleet, too many to count",
	"aurelia": "Aurelia, blue and white",
	"sea_glow": "The birth sea glowing from below, hulls rising through cloud",
	"great_loom": "The Great Loom turning before a failing sun",
	"landing": "Arks going down into atmosphere",
	"shore": "People on a shore under a white sun",
	"sovereign_orbit": "The Sovereign in orbit, lamps lit, keeping watch",
}

const NOTES := """## How the campaign is built

- A mission is data: `src3d/story/missions/MNN*.gd` returns `info()` (map points, starting groups, objectives), `beats()` (when something is true, do these things) and `lines()` (id, speaker, text). No mission has its own logic beyond a few counters.
- `SD2Story` (the director) runs the beats. It talks to the game only through `SD2StoryWorld`, so every mission also runs against a small built in simulation: `tools/sd2/story_script_test.gd` plays all twelve to a win down every branch in a few seconds.
- `SD2StoryWorldGame` is the adapter to the real game. Story hull names resolve to the fleet's ships (`SD2StoryUnits`), story research to the fleet's tech tree, and things only the story has (arks, spinners, the anchor) are registered as their own unit types.
- Between missions `SD2Campaign` keeps what was won, the choices, the surviving fleet, the bank and the research in `user://sd2_campaign.json`.

## Adding a mission

1. Copy a script in `src3d/story/missions/`, give it a new id, add it to `SD2Campaign.MISSIONS`.
2. Write the lines. Plain English, no stage directions, no sounds spelled out: the voice reads exactly what is written.
3. `godot --headless --path . -- --sd2-test=story_script` checks that every line, tag, point and objective it names exists and that the mission can be won.
4. Record the new lines: `godot --headless --path . -s tools/voice/export_sd2_lines.gd`, then `tools/voice/generate_sd2.py --missing` (or `--stale` after editing text).
5. Run this tool again to refresh the storyboard.

## Sound

- Voices: Kokoro, one voice and one treatment per speaker (`SD2Lines.SPEAKERS`): command channel, yard intercom, cockpit radio, Ephyri water, Skethra rasp, the Loom Mother's hall.
- Effects: `tools/sfx/generate_sd2.py` synthesises every effect. World sounds are mono and placed in 3D with distance delay and a far bus that loses its highs; a hard cap on voices per sound keeps forty ships firing readable.
- Fleet Command reports what the player did not see (losses, attacks on collectors, research, low funds), no more than one call every few seconds, and never over a story line.
- No music yet, by design. Four ambience beds carry mood until there is.
"""
