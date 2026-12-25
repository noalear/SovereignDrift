# Sovereign Drift II: status

State of branch `sd2` at the end of the first build day (2026-12-25). Godot 4.5, Forward+ 3D.

## What you can play

- **Title screen** with Continue, Campaign, The Endless Drift, Skirmish, Onslaught, Tutorial, Load, Settings, Controls.
- **Tutorial**: a 14-step interactive lesson.
- **Campaign "Sunfall"**: 12 voiced missions (`docs/SD2_STORY.md`), each opened by a painted storyboard and a spoken briefing, with three choices that change later missions, three difficulties (Cadet, Captain, Admiral), stars for each mission, countdown clocks, and a world behind every battle (winter Earth, the wounded Sun, a broken moon, the Skethra web, Aurelia).
- **Skirmish**: five maps (Crossing, Belt, Deep, Triad, Shoals), three peoples (Solborn, Ephyri, Skethra) plus pirates, three difficulties, against a computer commander that mines, researches, raids and attacks in waves.
- **Onslaught**: hold out against growing waves, with a countdown to the next one; best wave is recorded.
- **The Endless Drift**: a run across a chart of sectors (patrols, rich fields, ambushes, outposts, derelicts, havens, the Gate) with fleet improvements between jumps. The fleet you bring carries on; so does the danger.
- Homeworld-style play throughout: a mothership that builds everything, 3D movement with a height disc, formations, stances, patrols, control groups, sensors manager, hyperspace jumps, veterancy, mining with collectors and refineries, a 49-project tech tree, support ships (repair, salvage and capture, mines, cloak, gravity wells, drones), save and load anywhere.

## How it was checked

- `tools/sd2/run_tests.sh`: 19 headless test files, all green on the merged branch.
- `core_everything_test`: every scenario starts, saves, loads back identical and runs on.
- Soak runs (`--sd2-tool=soak`, `drift_soak`): computer-vs-computer matches on all five maps end in 15 to 26 minutes; an idle Onslaught falls on wave 10, a computer-played one on wave 22. In the Endless Drift a strong computer player clears three loops at a rising cost (Gate fights of 9, 13 and 16 minutes) and a weak one reaches the first Gate and falls there.
- `click_check` (windowed): real mouse events reach the game under the HUD (box select, right-click order, click select, wheel zoom).
- Every mode opened windowed from the title screen and from the exported pack with no script errors (software Vulkan in the cloud session).
- `story_playthrough_test`: a scripted player wins all twelve campaign missions in the real game, each also from a save made part-way through (`--all`; three of them in the regular suite). It proves each winning path holds together, not that each mission is well balanced.
- **Art checked by eye, on a software renderer only:** every hull, effect and sky was rendered at 1080p and looked at (`--sd2-tool=fx_shot`), at about one frame a second. Motion, frame rate and the look on a real graphics card are not checked.
- Interface: every screen was screenshotted from the real game and looked at, at 16:9, 4:3 and ultrawide window shapes (`--sd2-tool=ui_game_shots`, software OpenGL). Gamepad play and key rebinding are tested with made-up input events only; no real controller has been plugged in.
- **Not checked by ear:** the 602 voice clips and 135 sound effects were measured (loudness, spectrum, loop points), never listened to.
- **Not checked:** the Windows .exe has not been run on a real Windows PC or a real graphics card. Frame rate, sound output and mouse feel need a play-test there.

## Known gaps

- No music yet (by request).
- Balance has had two passes with the matchup report (`docs/SD2_FLEET.md`, "Who beats what") but no human play-test. Normal is tuned to lose to an attentive new player, judged with a computer commander standing in for the player at a person's mining rate: it beat one normal enemy in 5 headless matches of 5 (one per map, 17 to 23 minutes), and a slower-thinking stand-in won 3 of 3. Against two normal enemies it won 2 of 5, lost 2 and was far ahead in one still going at 30 minutes. Whether Normal feels fair to a person is not checked.
- The Endless Drift's difficulty has only been judged from computer-played runs.
- Solborn and pirate turrets turn toward the target (one shared bearing, no elevation); Ephyri and Skethra weapons are fixed. Hulls have procedural plating, no painted textures (`docs/SD2_ART.md`).
- No multiplayer.
- Old 2D game assets are still in the repository (left out of the build).

## Build

`tools/sd2/build_windows.sh <out-dir>` exports and zips the Windows build. The current zip is in the project files under `sd2-build/`.

## Where things are

`docs/SD2_ARCHITECTURE.md` (core, hooks, tests, controls), `docs/SD2_FLEET.md`, `docs/SD2_ART.md`, `docs/SD2_UI.md`, `docs/SD2_STORY.md`.
