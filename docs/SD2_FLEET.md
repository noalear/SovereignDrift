# Sovereign Drift II: fleet, mining and research

This is the manual for the fleet module (`src3d/fleet`, loaded by the core as
`Game.modules["fleet"]`). It covers what the player gets (ships, two
resources, the tech tree, support ships, the computer commander) and what
other threads can call. The numbers live in code; the tables at the end are
generated from it and the code wins if they ever differ.

| File | Class | Holds |
|---|---|---|
| `FleetModule.gd` | `SD2FleetModule` | the plug into the core, shields, build rules, everything the interface calls |
| `FleetCatalog.gd` | `SD2FleetCatalog` | every ship, weapon and people: **the balance table** |
| `FleetTech.gd` | `SD2FleetTech` | the research tree (data only) |
| `FleetEconomy.gd` | `SD2FleetEconomy` | the `harvest` order, drop-offs, Exotics, wrecks, income |
| `FleetResearch.gd` | `SD2FleetResearch` | labs, projects, the research queue |
| `FleetSupport.gd` | `SD2FleetSupport` | docking, repair, salvage and capture, mines, drones, cloak, gravity wells, webs, point defence |
| `FleetAI.gd` | `SD2FleetAI` | the computer commander |

Tests: `tools/sd2/fleet_economy_test.gd`, `fleet_support_test.gd`,
`fleet_ai_test.gd`. Tools: `fleet_soak.gd` and `fleet_balance.gd` (see
"Tools" below).

## The game in one page

You start with a **mothership**, two **collectors** and a small escort.

- **Two resources.** Collectors mine **RU** from asteroids (and from the
  wrecks of big ships) and siphon **Exotics** from nebula pockets, then haul
  the load to a drop-off: the mothership, a carrier or a mobile refinery.
  Basic ships cost RU only. Research and everything advanced also cost
  Exotics, so you have to decide how many collectors work the gas. Left to
  themselves a quarter of them do, more when the Exotics bank runs low.
  Every side with a mothership also gets a trickle of 2 RU a second.
- **Research.** The mothership is a laboratory, and you can build two
  research vessels. Each lab runs one project at a time. Tier 3 projects
  need two labs and tier 4 needs three, so research vessels are worth
  protecting. Research unlocks hulls and upgrades the ones you have.
- **Build.** The mothership works on three ships at once, a carrier on two.
  Fleet capacity (pop) is the core's cap.
- **Fleet.** Strike craft are cheap and fast and dock to repair. Corvettes
  hunt strike craft or sting frigates. Frigates are the line. Capital ships
  end fights. Each class has a job and a counter (see "Who beats what").
- **Support ships.** Repair corvettes and support frigates mend the fleet.
  Salvage corvettes capture crippled enemy ships. Minelayers close a lane.
  Probes and sensor arrays see; proximity sensors find cloaked ships. Cloak
  generators hide a fleet, gravity well generators pin strike craft and stop
  hyperspace jumps.
- **Three peoples.** They share the roster but not the numbers, and each has
  a strike craft and a frigate of its own.

## Peoples

| People | Hull | Shields | Trait | Own ships |
|---|---|---|---|---|
| **Solborn** | +8%, armour +1 | none | free point defence on every frigate and larger hull, kinetics +8% | Escort Fighter (shoots torpedoes down), Bulwark Frigate (friends in its field take a quarter less damage) |
| **Ephyri** | -14% | 32% of hull, regrow fast | hulls slowly heal, beams +12% | Attack Mote (tiny, cheap, in swarms), Drone Frigate (grows six drones and regrows them) |
| **Skethra** | -10% | 16% of hull | deflectors: three hits in ten glance off while the shield holds (never a blow more than twice the shield's size); ships cost 10% less and build 12% faster, missiles +8% | Cloaked Fighter (unseen until it fires), Web Frigate (slows what it hits to 45% speed) |
| Pirates | -15% | none | cheap and fast | none |

`SD2FleetCatalog.RACES` holds the multipliers and `NAMES` each people's own
ship names (a Solborn frigate is a "Halberd", and so on).
`SD2FleetCatalog.team_def(team, id)` returns the row a side really flies:
people applied, research folded in. The module puts that row on every unit as
`unit.def`, so the core, the interface and the art all read true numbers.

## Mining

- Order `harvest`: `{resource?, kind?, unload?}`. With no resource a
  collector picks the best node itself (near it, near a drop-off, with a
  free slot) and keeps going for ever: mine, haul, unload, repeat. Built
  collectors start on their own.
- Node kinds on `SD2Resource.kind`: `"ore"` gives RU (2 collectors a rock),
  `"nebula"` gives Exotics (3 a pocket), `"wreck"` gives RU fast (the wreck
  of any ship that cost 400 or more holds a fifth of its price).
- A hold carries one kind at a time. Hold size, rates and unload time are
  `cargo` on the collector row and `RATE`, `UNLOAD_TIME` in
  `FleetEconomy.gd`. Research raises both.
- Right-click a rock or pocket to mine it, your own drop-off to unload now.
- A collector left with no orders goes back to mining by itself after 20
  seconds (scenario option `fleet_no_auto_harvest` switches that off).
- Maps made by the core have rocks only, so the module seeds nebula pockets
  beside every mothership and a rich cloud in the middle, unless the scenario
  sets option `fleet_no_nebula`. A scenario can place its own with
  `world.add_resource(pos, amount, size, "nebula")`.
- The computer's mining rate is scaled by difficulty through
  `fleet.state(team)["income_mul"]`.

## Research

- Rows are in `SD2FleetTech.TECHS`: name, branch, tier, cost `[RU,
  Exotics]`, time, `req`, `labs`, `effects`, `desc` and sometimes `faction`.
- What a technology unlocks is not written on the technology. Ships name the
  technologies they need (`requires` in the catalogue) and
  `SD2FleetTech.unlocks(race, id)` reads that back.
- Effects are data: `{"stat": "hp", "mul": 1.15, "classes": ["frigate"]}`,
  `{"stat": "armor", "add": 1.0}`, `{"flag": "pd_tracking"}`. Side-wide
  stats are `harvest`, `build_speed` and `research_speed`.
- Finished research is in `team.research` (the core's dictionary), so
  `team.has_tech(id)` works everywhere and saves with the game.
- A scenario can hand out technology with `fleet.grant_tech(team_id, id)`.
- Scenario options read when a match starts: `fleet_tech` (1 to 4: every
  side starts with the tree researched up to that tier), `fleet_exotics`
  (starting Exotics, default 150) and `fleet_no_nebula` (seed no nebula
  pockets). A skirmish setup screen can offer the first two as "tech level"
  and "starting resources".
- Hyperspace belongs to the core. Every frigate and capital hull has the
  ability from the start, and the "Efficient jump cores" project halves the
  cost.

## Support ships

| Order | Who | What happens |
|---|---|---|
| `dock` `{target?, stay?}` | strike craft, corvettes | fly into the nearest dock (mothership, carrier, support frigate), repair at 10% of hull a second, launch again. `stay` keeps them aboard, hidden and safe. If the host dies they are thrown clear with 40% damage |
| `retire` | anything but the mothership | fly home and be scrapped for half the price |
| `repair` `{target}` | repair corvette, support frigate | mend a friendly hull. Idle repair ships look for hurt friends within 450 |
| `salvage` `{target}` | salvage corvette | latch on to an enemy hull. When enough are on (frigate 2, destroyer 3, battlecruiser 4, dreadnought 5) the hull is seized, towed to the nearest dock and joins your fleet with its own people's numbers. Kill the tugs and the tow breaks |
| `mines` `{pos}` | minelayer | sow mines on the way to the point. Mines are hidden from ships without a detector |
| `kamikaze` `{target}` | strike craft | ram the target for two and a half times the rammer's hull |

Switched abilities (`fleet.set_ability(units, on)`): **cloak generator**
(hides friends in its field while its energy lasts; firing shows a ship for
3 seconds) and **gravity well generator** (holds enemy strike craft to a
crawl and vetoes hyperspace jumps into or out of the field).

Always on: drone frigates keep six drones; bulwark frigates shield friends
near them; web frigates slow what they hit; point defence (Solborn frigates,
escort fighters, anything with a PDC) shoots down torpedoes aimed at ships
near it; the "Fire control" project gives ships near a sensor array or the
mothership 10% more damage. Detectors (mothership, probes, proximity sensors)
reveal cloaked ships and mines.

## The computer commander

`SD2FleetAI` is made for every computer side through `Game.ai_factory` and
stepped by the scenario. It uses the same calls as the player.

- **Economy:** collectors first (4, growing to 6, 8 or 10 by difficulty),
  research vessels at about 1 and 5 minutes, a refinery parked beside rich
  rock that is far from home. When it is broke every RU goes to a collector.
- **Research:** a plan per temperament, with missing requirements filled in
  on the way; it holds back enough RU to keep building.
- **Fleet:** three temperaments, `swarm`, `line` and `balanced` (Skethra,
  Solborn and Ephyri by default; one commander in three plays against type).
  Each is a split of fleet value between hull classes. The class furthest
  behind its share is served first, and within it the ship that does the
  most to what the enemy has, counting armour. It saves for a hull it wants
  instead of buying whatever is cheapest. No class may fill more than its
  share of fleet capacity (so a rich side does not spend the whole cap on
  fighters), room is kept for the labs and collectors still to come, and at
  the cap it scraps cheap ships to make room.
- **War:** it defends its miners, sends a fighter squad (scouts included)
  after yours, and attacks in waves: stage, strike the nearest builder, fall
  back when cut to pieces. The first waves are probes of limited size that
  hit, stay about a minute and go home. Later waves are the whole fleet,
  followed by whatever is built while the fight is going well. Several
  commanders on one side each attack later and with smaller probes, so two
  enemies are a hard fight and not a wall.
- **Support:** repair corvettes for a big fleet, its people's own support
  frigate (web or bulwark) and a tender once it has a line of frigates, gun
  platforms at home, one carrier when it is rich, a proximity sensor when
  the enemy has cloaked ships.
- **Prizes:** normal and hard commanders build salvage corvettes and seize
  frigates and capital ships that come near their mothership; the hard one
  also takes them in front of its own attack.
- **Difficulty** (scenario option `difficulty`, 0 to 2): thinks every 3.5,
  2.5 or 1.2 seconds, mines at 70%, 80% or 120%, grows to 5, 6 or 10
  collectors, first raid at about 5.5, 3 or 1.5 minutes, first probe at about
  7, 5 or 3 minutes. A raiding party turns for home when the guns near it or
  its prey are worth more than 2.2 times (normal) or 1 times (hard) its own
  value, and the next party waits 200, 120 or 70 seconds, longer after each
  one that is cut down. A hard commander wants a fleet about as strong as
  yours before it attacks and pulls a wave out when it is down to 55% and
  outgunned (30% on normal, 20% on easy); the easy one never calls a raid
  off. Easy and normal commanders that share a side each run a smaller
  economy (65% of the mining rate and collectors with one ally, 55% with
  more), take turns at raiding, and size up only the side they are about to
  attack.
  Before a wave it counts the target's mothership guns as part of the fleet
  it must match.
  Normal is meant to lose to an attentive new player. It was judged with a
  commander standing in for the player at a person's plain mining rate
  (`fleet_soak --player-difficulty=2 --player-income=1.0`), no human
  play-test. A hard-thinking stand-in beat one normal enemy in 5 headless
  matches of 5, one per map, in 17 to 23 minutes; a normal-thinking one won 3
  of 3 and beat an easy enemy in the one match run. Against two normal
  enemies the hard-thinking stand-in won 2 matches of 5, lost 2 and was far
  ahead in one still going at 30 minutes: two enemies are a hard fight, not
  a wall. Hard plays level and richer.

Its saved state is the plain record `team.data["fleet_ai"]`.

## For other threads: the API

Everything is on `Game.modules["fleet"]` and returns plain dictionaries and
arrays.

**Information**

| Call | Returns |
|---|---|
| `resources_info(team_id)` | `{ru, exotics, ru_rate, exotics_rate (per minute), pop, pop_cap, collectors, collectors_idle, mined_ru, mined_exotics}` |
| `build_options(builder)` | one entry per id on the builder's menu: `{id, name, class_name, class, role, description, cost, exotics, build_time, pop, limit, owned, requires, ok, reason, locked, hp, shield, speed, range}` |
| `build_lanes(builder)` | how many queue items the builder works on at once. Items `0..lanes-1` of `builder.build_queue` all gain `progress` |
| `move_build(builder, from, to)` | reorder a queue |
| `research_info(team_id)` | the whole tree: each row of `SD2FleetTech.tree(race)` plus `state` (`done`, `researching`, `queued`, `available`, `locked`), `progress`, `time_left`, `reason`, `queue_index`, `affordable` |
| `labs(team_id)` | laboratories the side has |
| `fleet_info(team_id)` / `unit_info(unit)` | per ship: `{uid, id, name, class_name, class, role, hp, max_hp, shield, max_shield, status, order, cargo, cargo_cap, cargo_kind, abilities, docked, cloaked, energy, ability_on, hold, hold_used, ...}` |
| `status_text(unit)` | a few words on what the ship is doing |
| `catalogue(team_id)` / `races_info()` | the ship list and the peoples, for menus |
| `exotics(team)` / `shield_of(unit)` | the Exotics bank / `[now, max]` |

**Orders**

`start_research(team_id, id)`, `cancel_research(team_id, id)`,
`can_research(team_id, id)` (a reason, or `""`), `grant_tech(team_id, id)`,
`order_harvest(units, resource = null, queued = false)`,
`order_dock(units, host = null, stay = false)`, `order_repair(units, target)`,
`order_salvage(units, target)`, `order_mines(units, pos)`,
`order_retire(units)`, `order_kamikaze(units, target)`,
`set_ability(units, on)`. Building is the core's `builder.queue_build(id)`;
the module refuses through `Game.build_filters` (wrong people, missing
research, limit, not enough Exotics) and settles the Exotics price on
`Bus.build_queued` and `Bus.build_cancelled`.

**Signals on the module**

`exotics_changed(team_id, amount)`, `research_changed(team_id)`,
`shield_hit(unit, absorbed)`, `shot_deflected(unit)`,
`torpedo_intercepted(pos)`, `ability_toggled(unit, kind, on)`,
`mine_exploded(pos, radius)`, `capture_progress(target, latched, needed)`,
`alert(team_id, kind, text, pos)`. The core's `Bus.research_finished`,
`Bus.unit_docked`, `Bus.unit_launched` and `Bus.unit_captured` are emitted
too.

**Effects.** While a ship works, `unit.extra["work"]` holds the uid of what
it is working on, and the module sends the art thread's effects module a
`hold_beam` every frame (`mining`, `repair` or `tractor`) and a `shield_hit`
for every soaked hit.

**Saved state.** `team.data["fleet"]` holds `exotics`, `research` (projects
under way), `rqueue`, `income_mul`, `mined_ru`, `mined_exotics`. Per-ship
state is in `unit.extra`: `sh` (shield), `haul`, `cargo`, `ck`, `res`,
`want` for collectors; `docked`, `latched`, `towed`, `tow_from`, `race`,
`energy`, `on`, `cloaked`, `parent`, `life` for support ships; `ai` for the
commander's wave and raid tags.

**Catalogue keys** the module adds to the core's unit rows: `exotics`,
`limit`, `race`, `cargo`, `hold`, `lanes`, `shield`, `requires`, `prefers`,
`model` (which of the art thread's meshes to use) and the abilities
`harvest`, `dropoff`, `dock`, `repair`, `salvage`, `mines`, `research`,
`cloak_field`, `gravwell`, `self_cloak`, `detector`, `guard_field`,
`drones`, `pd_escort`, `one_way`. A def with `"no_spawn": true` is left out
of the core's enemy force picker.

## Rules worth knowing before you change something

- Never store a lambda in the core's static order table or in a `Game`
  hook. It corrupts the heap when Godot exits. Use method callables.
- `Bus.unit_damaged` fires before the core tests for death. Shields,
  deflectors, bulwark fields and docked ships give hull points back in that
  handler. Set `fleet.raw_hit = true` around damage that is not a shot (a
  ram, a mine) so deflectors do not turn it.
- Armour comes off every hit but a hit always does 15%, so light guns do
  almost nothing to plated hulls. Bombers, lances and mass drivers are how
  frigates, capital ships and motherships die.
- The module reads no input and draws nothing. It must keep loading
  headless.

## Tools

```
# one test
godot --headless --path . -- --sd2-test=fleet_economy     # or fleet_support, fleet_ai
# commanders on every side, one line a minute (RU and Exotics income, bank,
# tech, units by class, kills, losses, wave, mothership hull)
godot --headless --path . -- --sd2-tool=fleet_soak --minutes=20 --map=crossing --difficulty=1 [--enemies=2] [--idle-player] [--race=ephyri]
# every warship against every other at equal value, then a league table
godot --headless --path . -- --sd2-tool=fleet_balance [--budget=2400] [--race=solborn] [--only=bomber,frigate]
# the same mixed fleets, people against people
godot --headless --path . -- --sd2-tool=fleet_balance --peoples
# the core's single battle timer
godot --headless --path . -- --sd2-tool=battle --a=bomber:8 --b=frigate:2
```

## Who beats what

From `fleet_balance` (equal value on both sides, Solborn against Solborn,
no research). Read it as a guide, not a law: mixed fleets, range and who
shoots first all matter.

| Ship | Strong against | Weak against |
|---|---|---|
| Interceptor | bombers, escort fighters, heavy corvettes | gunships, flak, every frigate and capital hull (its guns barely scratch plating) |
| Bomber | frigates, lance frigates, destroyers, battlecruisers, the dreadnought, motherships | interceptors, gunships, flak frigates |
| Gunship corvette | all strike craft | heavy corvettes, frigates |
| Heavy corvette | gunships, bombers, lance frigates, missile destroyers | assault and flak frigates, massed interceptors |
| Assault frigate | corvettes, strike craft that cannot hurt it, flak frigates | bombers, lance frigates, battlecruisers |
| Flak frigate | every strike craft and corvette | every other frigate and capital hull |
| Lance frigate | assault frigates, destroyers, missile destroyers | bombers, heavy corvettes |
| Destroyer | frigates in a long fight, flak frigates | bombers, lance frigates, battlecruisers |
| Missile destroyer | strike craft, corvettes, and big hulls without point defence | Solborn fleets (their free point defence shoots torpedoes down) |
| Battlecruiser | everything it can reach | bombers |
| Dreadnought | capital ships and motherships (siege lance) | bombers, swarms of corvettes |

## Ships

Base numbers before a people's multipliers and research. Cost is RU, then Exotics.

### Mothership

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Mothership (`mothership`) | 0 | 45000 | nothing | Home. Builds everything, researches, refines, and must not die. |

### Strike craft

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Scout (`scout`) | 35 | 70 | nothing | Fast eyes. Sees far, hits like a pebble. |
| Interceptor (`interceptor`) | 55 | 150 | nothing | Kills bombers and scouts. Useless against big hulls. |
| Bomber (`bomber`) | 85 + 10 | 300 | Plasma bombs | Cracks frigates and capital ships. Needs an escort. |
| Escort Fighter (`bulwark`) *(Solborn only)* | 80 + 10 | 220 | Signature strike craft | Its point defence shoots torpedoes off the ships it flies with. |
| Attack Mote (`mote`) *(Ephyri only)* | 26 + 2 | 48 | Signature strike craft | An unpiloted mote. Cheap, fast, and never alone. |
| Cloaked Fighter (`lurker`) *(Skethra only)* | 95 + 18 | 180 | Signature strike craft | Unseen until it fires. Made for ambushing collectors and frigates. |

### Corvettes

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Gunship Corvette (`gunship`) | 130 | 480 | Corvette chassis | Three tracking turrets. The answer to strike craft. |
| Heavy Corvette (`corvette`) | 140 + 10 | 620 | Heavy corvette frames | Twin cannons for corvettes and frigates. |
| Repair Corvette (`repair_corvette`) | 130 + 15 | 460 | Field repair | Mends hulls in the field. |
| Salvage Corvette (`salvager`) | 140 | 640 | Salvage grapples | Latches onto enemy hulls and tows them home as prizes. |
| Minelayer Corvette (`minelayer`) | 150 + 30 | 500 | Minelaying | Sows proximity mines along the way you send it. |

### Frigates

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Assault Frigate (`frigate`) | 420 + 30 | 3600 | Frigate chassis | The line frigate. Good against corvettes and other frigates. |
| Flak Frigate (`flak_frigate`) | 430 + 60 | 3400 | Flak batteries | Bursting shells that shred whole squadrons. |
| Lance Frigate (`lance_frigate`) | 480 + 90 | 3300 | Lance weapons | One huge beam. Kills frigates and capital ships from far off. |
| Support Frigate (`support_frigate`) | 400 + 60 | 3400 | Fleet tenders | Repairs the fleet and rearms strike craft far from home. |
| Bulwark Frigate (`aegis_frigate`) *(Solborn only)* | 520 + 140 | 4000 | Signature frigate | Projects a field: friends inside it take a quarter less damage. |
| Drone Frigate (`drone_frigate`) *(Ephyri only)* | 520 + 140 | 3000 | Signature frigate | Buds six attack drones and regrows the ones it loses. |
| Web Frigate (`web_frigate`) *(Skethra only)* | 520 + 140 | 3000 | Signature frigate | Casts webs that slow whatever they touch to a crawl. |

### Capital ships

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Destroyer (`destroyer`) | 1250 + 250 | 11000 | Capital chassis | A lance and mass drivers that break frigates in a few salvos. |
| Missile Destroyer (`missile_destroyer`) | 1300 + 320 | 10500 | Guided missiles | Seekers for small craft, torpedoes for big ones. Thin skinned. |
| Carrier (`carrier`) | 2200 + 400 | 20000 | Carrier operations | A forward base: it builds, docks and refines. Limit 3. |
| Battlecruiser (`battlecruiser`) | 3000 + 800 | 30000 | Battlecruiser keels | The heaviest ship of the line. Limit 3. |
| Dreadnought (`dreadnought`) | 4800 + 1600 | 52000 | Dreadnought project | One per fleet. Its siege lance ends motherships. Limit 1. |

### Utility and support

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Resource Collector (`collector`) | 180 | 900 | nothing | Mines asteroids and siphons nebulae, then hauls the load to a drop-off. Limit 14. |
| Mobile Refinery (`refinery`) | 500 + 50 | 5000 | Mobile refining | A drop-off you can park beside the rocks. Limit 3. |
| Research Vessel (`research_vessel`) | 350 + 40 | 1800 | nothing | A flying laboratory. Each one runs another project and opens a deeper tier. Limit 2. |
| Probe (`probe`) | 30 | 80 | Deep scan | Flies once to where you send it, then watches from there. |
| Proximity Sensor (`proximity_sensor`) | 60 + 15 | 150 | Proximity detection | Reveals cloaked ships and mines around it. |
| Sensor Array (`sensor_array`) | 320 + 80 | 1500 | Sensor arrays | Sees most of the map from one spot. Limit 2. |
| Cloak Generator (`cloak_generator`) | 500 + 260 | 1600 | Cloak fields | Hides every friendly ship near it while its cells last. Limit 2. |
| Gravity Well Generator (`gravwell_generator`) | 500 + 260 | 1800 | Gravity wells | Pins enemy strike craft and corvettes in place and blocks hyperspace jumps. Limit 2. |

### Platforms

| Ship (id) | Cost | Hull | Needs | What it is for |
|---|---|---|---|---|
| Gun Platform (`gun_platform`) | 120 | 1500 | Weapon platforms | A cheap turret for guarding rocks and docks. Limit 12. |
| Lance Platform (`lance_platform`) | 260 + 70 | 1300 | Weapon platforms, Lance weapons | A lance on a raft. Keeps frigates off your home. Limit 8. |

## Research tree

Cost is RU, then Exotics. Tiers 1 and 2 need one lab, tier 3 two, tier 4 three.

### Strike craft

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Strike drives (`strike_drive`) | 1 | 130 | 20 s |  | Tuned drives: strike craft fly 6% faster. The root of every strike craft project. |
| Plasma bombs (`plasma_bombs`) | 2 | 210 + 55 | 32 s | Strike drives | Anti-ship ordnance small enough for a strike craft. |
| Signature strike craft (`signature_strike`) | 2 | 210 + 70 | 32 s | Strike drives | Your people's own strike craft. |
| Afterburners (`strike_engines`) | 2 | 170 + 35 | 28 s | Strike drives | Strike craft fly 12% faster. |
| Brood frenzy (`skethra_frenzy`) | 4 | 670 + 290 | 64 s | Capital chassis | Skethra small craft fly and bite 10% harder and every line hatches faster. |

### Corvettes

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Corvette chassis (`corvette_chassis`) | 1 | 210 | 25 s |  | A hull big enough for turrets and a crew of ten. |
| Heavy corvette frames (`heavy_corvette`) | 2 | 190 + 35 | 28 s | Corvette chassis | A corvette built around two cannons. |
| Field repair (`field_repair`) | 2 | 130 + 35 | 24 s | Corvette chassis | Repair rigs that work under fire. |
| Salvage grapples (`salvage`) | 2 | 170 | 24 s | Corvette chassis | Grapples that seize enemy hulls and strip wrecks. |
| Minelaying (`minelaying`) | 2 | 170 + 55 | 28 s | Corvette chassis | Proximity mines and a corvette to sow them. |
| Weapon platforms (`platforms`) | 2 | 170 + 20 | 24 s | Corvette chassis | Unmanned gun rafts for holding ground. |

### Frigates

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Frigate chassis (`frigate_chassis`) | 2 | 340 + 55 | 40 s | Corvette chassis | The first true warship hull. |
| Flak batteries (`flak`) | 3 | 250 + 70 | 36 s | Frigate chassis | Bursting shells against massed strike craft. |
| Lance weapons (`lance_weapons`) | 3 | 340 + 145 | 44 s | Frigate chassis | A beam that needs a whole frigate to carry it. |
| Fleet tenders (`fleet_tenders`) | 3 | 210 + 70 | 32 s | Frigate chassis, Field repair | A frigate that repairs and rearms the fleet. |
| Signature frigate (`signature_frigate`) | 3 | 340 + 145 | 44 s | Frigate chassis | Your people's own frigate. |

### Capital ships

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Capital chassis (`capital_chassis`) | 3 | 630 + 180 | 60 s | Frigate chassis | Keels for destroyers and everything larger. |
| Guided missiles (`guided_missiles`) | 4 | 500 + 250 | 56 s | Capital chassis | Seekers and torpedoes for a missile destroyer. |
| Carrier operations (`carrier_ops`) | 4 | 630 + 180 | 56 s | Capital chassis | A second home for the fleet. |
| Battlecruiser keels (`battlecruiser`) | 4 | 1050 + 430 | 80 s | Capital chassis, Dense-core rounds | The heaviest ship of the line. |
| Dreadnought project (`dreadnought`) | 4 | 1680 + 900 | 112 s | Battlecruiser keels, Lance weapons | One ship to end the war. |
| Capital drive tuning (`capital_engines`) | 4 | 380 + 145 | 44 s | Capital chassis | Frigates and capital ships move 15% faster. |
| Efficient jump cores (`hyperspace`) | 4 | 630 + 360 | 64 s | Capital chassis, Deep scan | Hyperspace jumps cost half as much. |

### Industry

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Ore sifting (`refining_1`) | 1 | 150 | 24 s |  | Collectors fill their holds 15% faster. |
| Expanded holds (`cargo_1`) | 2 | 190 | 28 s | Ore sifting | Collectors carry a third more each trip. |
| Mobile refining (`mobile_refining`) | 2 | 210 + 35 | 32 s | Ore sifting | A refinery that flies to the rocks. |
| Plasma smelting (`refining_2`) | 3 | 290 + 70 | 40 s | Expanded holds | Collectors fill their holds another 15% faster. |
| Rapid assembly (`rapid_assembly`) | 4 | 500 + 180 | 52 s | Capital chassis | Every build line works 20% faster. |

### Sensors and stealth

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Deep scan (`sensors_1`) | 1 | 130 + 20 | 20 s |  | Every ship sees 20% farther. |
| Proximity detection (`proximity_detection`) | 2 | 130 + 35 | 24 s | Deep scan | Sensors that find cloaked ships and mines. |
| Sensor arrays (`sensor_array`) | 3 | 210 + 70 | 32 s | Deep scan | A craft that watches most of the map. |
| Cloak fields (`cloak_field`) | 3 | 380 + 215 | 48 s | Proximity detection | A generator that hides the ships around it. |
| Gravity wells (`gravity_well`) | 3 | 380 + 215 | 48 s | Frigate chassis, Deep scan | A generator that pins small craft and blocks hyperspace. |

### Weapons

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Dense-core rounds (`kinetics_1`) | 3 | 290 + 110 | 40 s | Frigate chassis | Kinetic weapons hit 10% harder. |
| Focused optics (`beams_1`) | 3 | 290 + 110 | 40 s | Frigate chassis | Beam weapons hit 10% harder. |
| Shaped warheads (`missiles_1`) | 3 | 290 + 110 | 40 s | Frigate chassis | Bombs, torpedoes and seekers hit 10% harder. |
| Point-defence tracking (`pd_tracking`) | 3 | 210 + 90 | 32 s | Frigate chassis | Point defence stops half again as many torpedoes. |
| Fire control (`fire_control`) | 3 | 290 + 110 | 40 s | Frigate chassis | The mothership and carriers direct the guns of ships near them: 10% more damage. |
| Rail acceleration (`kinetics_2`) | 4 | 590 + 250 | 56 s | Dense-core rounds, Capital chassis | Kinetic weapons hit 10% harder and reach 8% farther. |
| Phase-locked beams (`beams_2`) | 4 | 590 + 250 | 56 s | Focused optics, Capital chassis | Beam weapons hit 10% harder and reach 8% farther. |
| Fusion warheads (`missiles_2`) | 4 | 590 + 250 | 56 s | Shaped warheads, Capital chassis | Bombs, torpedoes and seekers hit 12% harder. |

### Hulls and shields

| Project (id) | Tier | Cost | Time | After | Effect |
|---|---|---|---|---|---|
| Composite plating (`hull_plating_1`) | 2 | 190 + 20 | 28 s | Strike drives | Strike craft and corvettes take 20% more punishment. |
| Frigate bulkheads (`frigate_armor`) | 3 | 290 + 90 | 40 s | Frigate chassis | Frigates have 15% more hull. |
| Shield lattice (`shields_1`) | 3 | 340 + 145 | 44 s | Frigate chassis | Every hull gains a shield worth a tenth of its hull, and existing shields grow 15%. |
| Capital armour belts (`capital_armor`) | 4 | 630 + 250 | 56 s | Capital chassis | Capital ships and the mothership have 15% more hull. |
| Reactive plating (`hull_plating_2`) | 4 | 340 + 110 | 40 s | Composite plating, Frigate chassis | Strike craft and corvettes gain another 20% hull. |
| Shield harmonics (`shields_2`) | 4 | 590 + 290 | 56 s | Shield lattice, Capital chassis | Shields are a quarter stronger and regrow half again as fast. |
| Bulwark doctrine (`solborn_doctrine`) | 4 | 670 + 290 | 64 s | Capital chassis | Solborn armour soaks two more points from every hit and their point defence gets deadlier. |
| Regrowth (`ephyri_regrowth`) | 4 | 670 + 290 | 64 s | Capital chassis | Ephyri hulls heal three times as fast and their shields return sooner. |

