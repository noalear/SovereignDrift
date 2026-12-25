# Sovereign Drift II: architecture and who owns what

Sovereign Drift II is a 3D fleet-command game (Godot 4.5, Forward+): a
mothership, a fleet, a tech tree, mining and support ships, in the spirit of
the first Homeworld, set in the Sovereign Drift universe (Solborn, Ephyri,
Skethra, pirates; see `src/Names.gd`).

Branch `sd2` (cut from `remake`). The old 2D game code was removed from this
branch; it lives on `remake` if you want to read it. The old assets
(`assets/ships`, `assets/sfx`, `assets/fonts`, `assets/planets`, ...) and
tools (`tools/voice`, `tools/art`, `tools/sfx`) are still here to reuse.

## Rules for every thread

1. **Stay in your folders** (table below). Need something in someone else's
   folder? Message that thread. Core changes: message the lead (core) thread.
2. **Do not edit `project.godot`, `src3d/Main.*` or `src3d/core/*`** unless you
   are the core thread. Input actions are registered at runtime; autoloads
   are only `Bus` and `Game`.
3. **Plug in through your module file** (below), `Bus` signals and the hooks
   on `Game`. Never `get_node` into another thread's nodes.
4. Class names are prefixed `SD2`. Ships fly with **-Z forward, +Y up**.
5. One sim unit is about 10 m. Fighter radius about 2.5, frigate 18, capital
   38, mothership 110. Bases start about 4000 apart; the map radius is
   `world.bounds` (about 5200).
6. Work on your own `claude/...` branch, open a PR into **`sd2`**, rebase on
   `origin/sd2`, run `tools/sd2/run_tests.sh`, and merge it yourself when
   green. Small PRs, merged often. Do not publish SFUpdater patches and do
   not touch `remake`.
7. Everything must load headless (tests run with `--headless`): guard
   anything that needs a GPU or audio device with
   `DisplayServer.get_name() == "headless"`.
8. Save data must be plain JSON values (numbers, strings, bools, arrays,
   dictionaries). Vector3 goes as `[x, y, z]`.

## Folders

| Folder | Owner | Holds |
|---|---|---|
| `src3d/core`, `src3d/Main.*`, `project.godot`, `tools/sd2/SD2Test.gd`, `tools/sd2/run_tests.sh`, `tools/sd2/core_*` | core (lead) | sim, units, orders, camera, input, formations, save/load, scenarios, skirmish |
| `src3d/fleet`, `tools/sd2/fleet_*` | fleet thread | ship catalog, tech tree, mining and economy, support ships, docking, the computer commander |
| `assets3d`, `src3d/fx`, `tools/sd2/fx_*` | art thread | ship models, materials, space environment, weapon and explosion effects, engine trails |
| `src3d/ui`, `tools/sd2/ui_*` | UI thread | HUD, build and research panels, command card, minimap/sensors chrome, menus, settings, tutorial prompts |
| `src3d/story`, `src3d/audio`, `tools/sd2/story_*`, `tools/sd2/audio_*` | story/sound thread | campaign missions, briefings, voice, sound effects, barks |

## Modules

On start `Game.load_modules()` looks for these files, creates each as a Node
under `Game` and calls `sd2_register()` on it once. A missing file is fine.

| Key | File |
|---|---|
| `fleet` | `res://src3d/fleet/FleetModule.gd` |
| `fx` | `res://src3d/fx/FxModule.gd` |
| `audio` | `res://src3d/audio/AudioModule.gd` |
| `story` | `res://src3d/story/StoryModule.gd` |
| `ui` | `res://src3d/ui/UIModule.gd` |

```gdscript
extends Node    # src3d/<area>/<Area>Module.gd

func sd2_register() -> void:
    # runs once at boot, before any world: register defs, orders, hooks
    Game.model_factory = func(unit): return MyModels.build(unit)
    Bus.world_ready.connect(_on_world_ready)

func _on_world_ready(world: SD2World) -> void:
    pass    # a match just started (new or loaded): attach to it
```

`Game.modules["fleet"]` etc. gives other threads your node if you agree an
API between you.

## Hooks on `Game` (set them in `sd2_register`)

| Hook | Signature | Owner | Fallback |
|---|---|---|---|
| `model_factory` | `func(unit: SD2Unit) -> Node3D` | art | grey boxes (`SD2Fallback`) |
| `resource_model_factory` | `func(res: SD2Resource) -> Node3D` | art | grey rock |
| `environment_factory` | `func(world) -> Node` (sky, sun, WorldEnvironment) | art | plain star sky |
| `ai_factory` | `func(team: SD2Team, world) -> Node` with `step(dt)` | fleet | `SD2BasicAI` |
| `menu_factory` | `func() -> Node` title screen; it calls `Game.start()` | UI | straight into a skirmish |
| `build_filters` (Array) | `func(team, def_id, builder) -> String` ("" = allowed) | fleet (tech) | none |
| `build_speed_mods` (Array) | `func(team, builder) -> float` | fleet | 1.0 |
| `jump_filters` (Array) | `func(unit, dest) -> String` ("" = may hyperspace) | fleet, story | none |
| `Game.register_scenario(id, script_path)` | script extends `SD2Scenario` | story | `skirmish`, `sandbox` |

The model the factory returns is added as a child of the unit; the unit node
itself is moved and rotated by the sim. `unit.model` points at it. Fighters
get `model.rotation.z` set for banking. The art thread can also turn off the
default shot drawing with `world.shots.draw_default = false` and draw its
own from `Bus.shot_fired` / `Bus.shot_hit` or by reading `world.shots.list`
(projectiles: `{p, v, life, w, team}`) and `world.shots.beams`
(`{a, b, life, w, team}`).

When there is no `ui` module, core shows `SD2DebugHUD`. Once
`src3d/ui/UIModule.gd` exists, core shows nothing and the UI is yours.

## The sim (`src3d/core`)

- `Game` (autoload): `Game.world`, `Game.camera`, `Game.input`,
  `Game.overlay`, `Game.player_team_id`, `Game.start(scenario_id, options)`,
  `Game.stop()`, `Game.end_match(winner_team_id, reason)`,
  `Game.set_paused(b)`, `Game.is_paused()`, `Game.set_speed(x)`,
  `Game.save_game(slot)`, `Game.load_game(slot)`, `Game.has_save(slot)`,
  `Game.list_saves()`, `Game.last_result` (`{winner, reason, time, won}`),
  `Game.reveal_all` (no fog).
- `SD2World` (Node3D): `teams`, `units` (alive), `resources`, `time`,
  `bounds`, `data` (free dictionary, saved), `scenario`.
  `spawn_unit(def_id, team_id, pos, facing)`, `add_team(name, race, color, opts)`,
  `team(id)`, `player_team()`, `hostile(a, b)`, `units_of(team)`,
  `enemies_of(team)`, `count_of(team, def_id)`, `pop_of(team)`,
  `mothership(team)`, `first_of(team, def_id)`, `unit(uid)`,
  `nearest_enemy(unit, reach)`, `units_in_sphere(pos, r, team)`,
  `add_resource(pos, amount, size, kind)`, `nearest_resource(pos, max_dist)`,
  `fire(from_unit, weapon_def, target)`.
- `SD2Team`: `id`, `name`, `race`, `color`, `ally_group`, `is_player`,
  `is_ai`, `ru`, `income`, `pop_cap`, `research` (tech id -> true),
  `stats`, `data` (free, saved). `add_ru(x)`, `can_afford(x)`, `has_tech(id)`.
- `SD2Unit` (Node3D): `uid`, `def`, `def_id`, `klass`, `team_id`, `hp`,
  `max_hp`, `armor`, `radius`, `max_speed`, `accel`, `turn_rate`, `sensor`,
  `pos`, `vel`, `heading`, `speed`, `orders`, `stance`, `formation`,
  `weapons`, `attack_range`, `target`, `build_queue`, `rally`, `group`,
  `selected`, `seen` (fog), `alive`, `kills`, `extra` (free, saved),
  `frozen` (true = core stops flying and firing it; you move it),
  `damage_mult`. Methods: `team()`, `give_order(order, queued)`,
  `clear_orders()`, `finish_order()`, `order_type()`, `steer_to(pos, arrive, top_speed) -> bool`,
  `face(dir)`, `take_damage(amount, attacker)`, `heal(amount)`, `die(killer)`,
  `queue_build(def_id) -> String`, `cancel_build(index)`, `build_fraction()`,
  `is_builder()`, `has_ability(name)`. Always test other units with
  `SD2Unit.ok(u)` before using them: dead units are freed.
- `SD2Resource` (Node3D): `amount`, `max_amount`, `radius`, `kind`,
  `take(want) -> float` (frees itself when empty), `extra`.
- `SD2Defs`: `register_unit(def)`, `unit(id)`, `has_unit(id)`, `all_ids()`.
  The def keys are documented at the top of `SD2Defs.gd`. Core ships a base
  roster (`mothership`, `scout`, `interceptor`, `bomber`, `corvette`,
  `frigate`, `destroyer`, `collector`); the fleet module registers the real
  catalog over it. Keep those eight ids alive (skirmish and tests use them).
  Classes: `fighter`, `corvette`, `frigate`, `capital`, `mothership`,
  `utility`, `platform`. Races: `solborn`, `ephyri`, `skethra`, `pirate`.
- `SD2Orders`: commands everyone uses to give orders, so `Bus.order_issued`
  always fires: `move(units, pos, queued, formation)`,
  `attack(units, target, queued)`, `attack_move(units, pos, queued)`,
  `guard(units, ward, queued)`, `stop(units)`, `set_stance(units, s)`,
  `set_formation(units, kind)`, `custom(units, type, params, queued)`.
  Core registers one custom order itself, `patrol` (key T on the command
  bar; `SD2Orders.install()`): fly between where the order was given and
  the clicked point, fighting on the way. New order types:

  ```gdscript
  SD2Orders.register("harvest", {
      "label": "Harvest",
      "tick": func(unit, order, dt) -> bool: ...,   # true = finished
      "end": func(unit, order): ...,                 # optional
      "valid": func(unit, order) -> bool: ...,       # optional
      # optional: claim a right click.  hit = {unit, resource, pos, queued}
      "context": func(units, hit) -> bool: ...,
  })
  ```
  Inside `tick` fly the ship with `unit.steer_to(...)` / `unit.face(...)`.
- `SD2Formation`: `NONE, DELTA, BROAD, COLUMN, WALL, SPHERE, CLAW, CROSS`,
  `NAMES`, `offsets(kind, units, dir)`.
- `SD2Scenario` (Node): `setup(world)`, `resume(world)` (after a load),
  `tick(dt)`, `check_end()` (once a second), `save_state()`,
  `load_state(d)`, helpers `spawn_group(...)`, `scatter_resources(...)`.
- `SD2Camera` (Camera3D): `focus`, `yaw`, `pitch`, `dist`, `sensors`,
  `locked`; `focus_on(pos, dist)`, `focus_units(units)`, `jump_to(pos, dist)`,
  `set_sensors(on)`, `zoom(steps)`, `plane_point(screen, y)`. For a minimap:
  `camera.unproject_position(world_pos)` and `camera.plane_point(corner, 0)`
  for the four screen corners give the ground footprint.
- `SD2Input` (Node): `selection`, `groups`, `mode`, `hover`, `blocked`
  (set true while a menu is open). `select(units, add)`, `clear_selection()`,
  `commandable()`, `select_all_of(def_id)`, `assign_group(i)`,
  `select_group(i)`, `group_units(i)`, `focus_selection()`,
  `begin_mode("move" | "attack_move" | "guard" | "<custom order type>")`,
  `cancel_mode()`, `order_move/attack/attack_move/guard/stop`,
  `set_formation(kind)`, `cycle_formation()`, `set_stance(s)`,
  `toggle_sensors()`, `pick_unit(screen)`, `pick_resource(screen)`.
  It uses `_unhandled_input`, so any Control that takes the mouse blocks it.
- `SD2Overlay` (Control under a CanvasLayer at layer 0): selection brackets,
  hull bars, box-select, order lines, sensors blips. Put UI layers above 0.

## Core systems added since the skeleton

- **Sim clock for modules**: `Bus.sim_tick(world, dt)` at the end of every
  `SD2World.step` (it runs inside `SD2Test.advance`).
- **Hidden and captured ships**: `unit.untargetable` (skipped by scans and
  guns, unseen by hostile sides), `world.set_unit_team(unit, team_id)`
  (emits `Bus.unit_captured`).
- **Veterancy**: `unit.xp`, `unit.rank` (0..3, `SD2Unit.RANK_NAMES`),
  `unit.gain_xp(x)`, `unit.set_rank(r)`, `Bus.unit_promoted(unit, rank)`.
  A kill gives xp equal to the victim's cost; each rank is +12% hull and
  +10% damage.
- **A fleet that persists between missions**: `world.fleet_snapshot(team_id)`
  (plain JSON-safe array) and `world.spawn_fleet(snapshot, team_id, at, facing)`.
- **Hyperspace** (`SD2Hyperspace`): units whose def lists the ability
  `"hyperspace"` can jump: `SD2Hyperspace.jump(units, dest)`,
  `can_jump(unit, dest) -> String`, `cost(unit, dest)`, `cooldown_left(unit)`.
  Key `J`, or `Game.input.begin_mode("hyperspace")`. Signals:
  `Bus.hyperspace_charge(unit, dest)` (3.5 s before it leaves),
  `Bus.hyperspace_out(unit, from_pos, dest)`, `Bus.hyperspace_in(unit, pos)`,
  `Bus.hyperspace_aborted(unit)`. While `unit.in_hyperspace` the ship is
  hidden, cannot be hit and takes no orders. Core only pings the overlay;
  the tunnel effect and sound belong to the fx and audio modules.
- **Skirmish setup**: `SD2Skirmish.MAPS`, `MAP_ORDER`, `DIFFICULTIES`,
  `FLEETS`; `Game.start("skirmish", {map, enemies, difficulty, fleet, race, ru})`.
- **Alerts**: core sends under-attack alerts through `Bus.notify(text, kind, pos)`;
  `Game.last_event_pos`; Backspace jumps there. `Game.overlay.ping(pos, color)`
  draws a closing ring on a point in space.
- **Input extras**: rally points (`Game.input.set_rally(pos)`, Alt+right
  click), Ctrl+drag box attack, Alt+click focus, Ctrl+A all warships.
- **Camera extras**: `camera.swing(yaw, pitch, dist)`, `camera.footprint(y)`.
- **Tuning**: `Game.damage_scale` on every weapon hit; a def may list
  `"prefers": [classes]`; `Game.autosave_every` (sim seconds, slot `autosave`).
- **Tools** (windowed or headless helpers, `-- --sd2-tool=<name>` runs
  `tools/sd2/<name>.gd`): `battle` times a matchup
  (`--a=bomber:8 --b=frigate:2`), `shot` takes screenshots under software
  Vulkan (`apt-get install mesa-vulkan-drivers`, then
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver vulkan -- --sd2-tool=shot --out=/tmp/sd2shots`).
- **Static vars that hold Callables or Resources** must be cleared before
  exit or Godot crashes on shutdown (`Game._exit_tree` does this for core's;
  do the same in your module's `_exit_tree`).

## Bus signals

See `src3d/core/Bus.gd` for the full list with comments. The main ones:
`world_ready(world)`, `match_started(world)`, `match_ended(winner, reason)`,
`world_closing(world)`, `unit_spawned(unit)`, `unit_destroyed(unit, killer)`,
`unit_damaged(unit, amount, attacker)`, `under_attack(unit, attacker)`,
`shot_fired(weapon, from_unit, from_pos, target_unit, target_pos)`,
`shot_hit(weapon, pos, target_unit)`, `order_issued(units, order)`,
`selection_changed(units)`, `group_assigned(i, units)`,
`sensors_toggled(on)`, `resources_changed(team_id, amount)`,
`build_queued/build_finished/build_cancelled/build_refused`,
`research_started/research_finished(team_id, tech_id)` (fleet emits),
`notify(text, kind, pos)`, `speech(speaker, text, clip)`,
`objectives_changed(list)`, `saving(data)`, `loaded(data)`,
`paused_changed(b)`, `speed_changed(x)`.

Save data from a module: on `Bus.saving(data)` write
`data["modules"]["fleet"] = {...}`; on `Bus.loaded(data)` read it back.
Per-unit state goes in `unit.extra`, per-team in `team.data`, per-world in
`world.data`; all three are saved for you.

## Tests

`tools/sd2/<area>_<name>_test.gd`, extending `SD2Test`:

```gdscript
extends SD2Test

func run() -> void:
    var w := start("sandbox")          # no view, stepped by hand
    advance(w, 10.0)                    # ten sim seconds
    check(w.units.size() > 0, "units exist")
```

Run one: `godot --headless --path . -- --sd2-test=fleet_mining`
(the name is the file name without `_test.gd`). Run all:
`tools/sd2/run_tests.sh`. After pulling, run `godot --headless --path . --import`
once so new `class_name` scripts are known.

Play it: `godot --path .` (skirmish), or `-- --sd2-scenario=sandbox`.

### Tools (windowed or headless helpers in `tools/sd2`)

Run as `godot [--headless] --path . -- --sd2-tool=<name> [options]`.

- `soak`: a scenario with a computer commander on every side, one line a minute (`--scenario= --map= --enemies= --difficulty=0..2 --minutes= --every= --seed= --idle-player`). Prints `slow step` for any tick over 30 ms.
- `drift_soak`: a whole Endless Drift run played by the commander, one line a sector (`--seed= --sectors= --flee`).
- `battle`: a timed duel, `--a=interceptor:10 --b=corvette:4`.
- `shot`: screenshots (needs a renderer; `--only=play --scenario=X --secs=N --dist=N --fight`, `--only=drift`).
- `tools/sd2/build_windows.sh <out-dir>`: export and zip the Windows build.
- `core_everything_test` starts, saves and reloads every registered scenario; a new scenario is covered as soon as it is registered.

## Controls (core)

Left click select, Shift adds, double click all of that type on screen, drag
box select. Right click: smart order (attack an enemy, guard a friend, move
through space; Shift queues waypoints). Right drag orbits, middle drag pans
(Shift + middle drag raises), wheel zooms, arrow keys or screen edge pan.
`M` movement disc (move the mouse for range, hold Shift for height, click to
go), `A` attack-move, `G` guard, `S` stop, `F` focus, `Home` mothership,
`J` hyperspace jump, `Backspace` jump to the last alert, `Ctrl+A` all warships,
`Space` sensors view, `Tab` formation, `F2/F3/F4` passive/neutral/aggressive,
`Ctrl+0..9` set group, `0..9` select (twice to focus), `F5`/`F9` quick save
and load, `P` pause, `+`/`-` game speed. Free keys for the UI and fleet
threads: `B` build, `R` research, `H` harvest, `D` dock, `Esc` pause menu,
`F1` help, and anything else not listed.
