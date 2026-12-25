# Sovereign Drift II: the interface (src3d/ui)

Everything the player reads or clicks lives in `src3d/ui`. It is loaded as
`Game.modules["ui"]` (`SD2UIModule`) and needs no scene files and no entries in
`project.godot`: input actions are registered at run time.

## How it fits together

```
SD2UIModule            entry point: title screen, puts the HUD over each world
  SD2MainMenu          title screen (campaign, Endless Drift, skirmish, Onslaught, load, settings)
  SD2GameUI            CanvasLayer 10 over a world: HUD panels, screens, tooltip
    SD2UIBridge        the only thing the HUD talks to: plain Dictionaries in, commands out
    SD2GameAdapter     the provider that reads Game / SD2World / the fleet module for the bridge
SD2UIDemo              a stand-in provider, so the whole interface runs with no game
```

The HUD never touches the sim. It asks the bridge (`resources()`, `selection()`,
`unit(id)`, `commands()`, `producers()`, `tech()`...) and sends commands
(`bridge.send("build", {...})`). The shapes are documented at the top of
`UIBridge.gd`. `SD2GameAdapter` is the one file that knows the real game.

## For other modules

```gdscript
var ui: SD2UIModule = Game.modules["ui"]
ui.say("Fleet Command", "Hold the line.")             # a subtitle (Bus.speech does the same)
ui.bridge.push_alert("notify", "Text", "warn", Vector2(x, z))   # or Bus.notify
ui.game_ui.open_screen("research", {"tech": "flak"}) # build, research, fleet, pause, settings, help, end
ui.game_ui.find_target("cmd:move")                    # a Control, for spotlights
ui.start_tutorial(steps)                              # see Tutorial.gd
SD2GameUI.screen_factories["briefing"] = my_factory   # func(bridge, args) -> SD2Screen
```

A module can add to the HUD without editing this folder by giving its module
node any of the optional methods listed at the top of `GameAdapter.gd`
(`ui_commands`, `ui_unit`, `ui_objectives`, `ui_command`...). Orders registered
with `SD2Orders.register` that carry a `"label"` show on the command bar by
themselves; `ORDER_INFO` in the adapter gives known ones an icon, key and text.

Objectives come from `Bus.objectives_changed([{id, text, done | state, optional | kind, warn}])`.
Alerts come from `Bus.notify(text, kind, pos)`. The end screen opens on `Bus.match_ended`.

## Keys

`SD2Keys.ACTIONS` is the table of every action with two keyboard/mouse slots
and one gamepad slot. The HUD handles keys in `SD2GameUI._hud_key` and swallows
the keys `SD2Input` has wired in (`SD2GameAdapter.CORE_KEYS`), so whatever the
player binds is what works. Bindings are saved to `user://sd2_keybinds.cfg`,
settings to `user://sd2_settings.cfg`.

## Look

`SD2UI` holds the palette, fonts (Orbitron, Rajdhani), the Theme and small
factories (`SD2UI.label`, `button`, `panel`...). `SD2Icons` draws every icon
from vectors, so they stay sharp at any interface size. Statics that hold
resources are dropped in `SD2UI.release()` when the module leaves the tree.

## Tools and tests

```
tools/sd2/run_tests.sh                       # includes ui_widgets and ui_game
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
    -- --sd2-tool=ui_game_shots --out=/tmp/ui      # title screen, HUD and screens over a real skirmish
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
    -s tools/sd2/ui_shots.gd -- /tmp/ui            # the same over SD2UIDemo, with every panel filled
```

## Tutorial

`SD2Tutorial` (Tutorial.gd) is a lesson laid over the HUD: a card, a bracket on
the control it is talking about, and steps that finish when the player does the
thing (`wait`: `next`, `event:<bridge event>`, `check:<name>` or a Callable).
The built-in lesson runs on its own quiet map, scenario `tutorial`
(TutorialScenario.gd), started from the title screen. Other modules can run
their own steps with `Game.modules["ui"].start_tutorial(steps)`.

Spoken lines are `SD2Tutorial.LINES` (step id -> text). A clip at
`res://assets/sd2/voice/tutorial/<id>.ogg` is sent on `Bus.speech` when present.

## Gamepad

The left stick pans, the right stick turns and zooms, and a reticle sits in the
middle of the view (`SD2PadCursor`). A selects what the reticle is on, X gives
the smart order there, Y steps into the command bar (D-pad and A choose, B
leaves), B cancels. The D-pad opens build, research, fleet and sensors; Start
is the menu. With the movement disc up, the zoom stick sets its height. All of
it is in the Keys page and can be rebound.

## Settings that reach the game

`SD2Settings` stores values and looks after the window and the sound buses.
`SD2SettingsLive` (a child of the UI module) carries the rest into the game on
every world start and on every change: `Game.autosave_every`, the camera's
`edge_pan`, `pan_scale`, `rotate_scale`, `zoom_scale`, `invert_y`, the
overlay's `show_all_bars` and `show_icons`, the fx module's `fx.detail`, the
viewport's anti-aliasing and 3D scale, bloom on every WorldEnvironment and
shadows on every DirectionalLight3D that was built with them. It also pauses
and mutes when the window loses focus, if the player left those on.

A setting whose hook is missing (for example `chatter_level` on the audio
module) is listed in `SD2Settings.hidden` and the Settings screen leaves it
out, so nothing is offered that does nothing.

## Hints, field manual, portraits

- `SD2Hints`: one line under the top bar the first time something comes up
  (table `SD2Hints.HINTS`, keyed by bridge event). Shown once ever; "Reset this
  page" on Settings > Game brings them back. Silent in test mode and during
  the tutorial.
- `SD2HelpScreen` (Help key, or Field manual in the pause menu): how to play,
  every ship the player's yards can lay down, and the full list of controls.
- Ship pictures: the adapter asks `Game.modules["fx"].icon_for(race, model,
  class)` and passes the texture as `portrait` on unit and unit-type rows.
  Build tiles, selection cards, the single-ship card and the manual show it;
  without one they draw the vector glyph.
- Build queues: a producer row has `lanes`, and each queued job `active` and
  its own `progress`, so every slipway shows its bar.

## Small things on the HUD

- `SD2HoverCard`: name, owner and hull of the ship the mouse rests on
  (`ui_hover()` on the provider, which reads `SD2Input.hover`).
- `SD2EdgePings`: an alert with a place and a warn or danger severity gets an
  arrow at the screen edge while that place is out of view; clicking it flies
  there.
- Top bar: a count of idle support ships (`supply()["idle"]`), shown only when
  there are some; clicking it is the "next idle support ship" key.
- Hold the "health bars on every ship" key (Alt) to see every bar.
- A new mission fades up from black with its name (`ui_show_intro`,
  `ui_intro_title`; the campaign and the tutorial introduce themselves).
- End screen: figures on the left, the objectives and how they ended on the
  right.

## Notes in the objectives list

A row that carries a `warn` key (true or false) is a standing note from the
mode, such as the Endless Drift's hunt and cargo holds, not a goal. It is
drawn with an info or warning mark, never as a "Bonus", is not counted as an
open objective, and is left off the end screen. `SD2Objectives.look(row)`
gives the icon, colours and text for one row; the corner list, the pause menu
and the end screen all use it.

## Portraits

`SD2UI.draw_portrait(canvas_item, texture, box)` draws a ship's picture by
its used part (`SD2UI.used_rect`, found once per picture), so every ship
fills its tile whatever margin it was rendered with.

## Skirmish setup

The page describes each difficulty (`SD2MainMenu.DIFFICULTY_NOTES`, wording
agreed with the fleet module) and offers a Technology picker that passes the
fleet module's `fleet_tech` option (0 to 4).

## Window shapes

Laid out for 1920x1080 with the project's `canvas_items` stretch. Checked
in screenshots at 16:9, 4:3 (1440x1080) and ultrawide (2560x1080).

## The HUD over the other modes

`--sd2-tool=ui_modes_shots --out=DIR [--only=drift,onslaught,mission]` starts
an Endless Drift sector, an Onslaught and the first campaign mission and
takes one picture of each, to check that their panels and the HUD's do not
collide. Run it like `ui_game_shots` (xvfb, `--rendering-driver opengl3`).

## Campaign stars on the end screen

When `world.scenario.result` (set by the story module after a campaign win)
carries `stars`, `ui_stats()` adds `stars` (1 to 3) and `difficulty` (the
name from `SD2Campaign.DIFFICULTIES`) and a "Bonus objectives" line. The end
screen draws three stars under the verdict, lit for the ones earned. No
stars are shown for a defeat or for a mode that is not scored.

## Starting and leaving a world

Building a world takes a moment in which nothing on screen changes, so every
way in says so first and waits two frames for that to be seen. From the menu
that is `SD2MainMenu._launch(go, word)` ("LAUNCHING", "LOADING"); the lesson
card and the tip line also move under an open window (`SD2Tutorial.card_y`,
`SD2Hints.toast_y`). From inside a match, "load", "restart" and "continue"
go through `SD2GameAdapter._leave(word, go)`, which puts `SD2GameUI.show_busy`
over the old world; the sheet is a child of that world's HUD and goes with it.
If the new world was not built (a save that would not load), the sheet comes
off again.
