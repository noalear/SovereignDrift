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
