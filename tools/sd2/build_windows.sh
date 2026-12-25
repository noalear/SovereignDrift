#!/bin/sh
# Exports the Windows build and zips it.
# Usage: tools/sd2/build_windows.sh [out-dir] [godot-binary]
OUT="${1:-build}"
GODOT="${2:-godot}"
cd "$(dirname "$0")/../.." || exit 2
# an excluded asset folder that the code still names would ship broken
for d in assets/voice/tutorial assets/voice/campaign assets/voice/wing assets/ships assets/parts assets/munitions assets/cargo assets/music; do
	if grep -rqs "res://$d" src3d; then
		echo "src3d uses res://$d, which export_presets.cfg leaves out of the build" >&2
		exit 1
	fi
done
mkdir -p build/windows "$OUT"
rm -f build/windows/*
"$GODOT" --headless --path . --import >/dev/null 2>&1
"$GODOT" --headless --path . --export-release "Windows Desktop" build/windows/SovereignDriftII.exe 2>&1 | grep -E "^ERROR|export.*fail" | grep -v ALSA
[ -f build/windows/SovereignDriftII.exe ] || { echo "export failed" >&2; exit 1; }
cat > build/windows/README.txt <<'TXT'
Sovereign Drift II (development build)

To play
  1. Unzip the whole folder somewhere first (do not run it from inside the zip).
  2. Run SovereignDriftII.exe.  Windows may say it "protected your PC" because
     the build is not signed: choose More info, then Run anyway.
  3. Start with Tutorial on the title screen, then Campaign, Skirmish,
     Onslaught or The Endless Drift.

Needs a graphics card with Vulkan support.  If the window stays black or the
game will not start, open a Command Prompt in this folder and run:
     SovereignDriftII.exe --rendering-driver opengl3

Controls in short (F1 in the game shows them all, Controls rebinds them)
  Left click or drag a box   select ships        Right click   move, attack, guard
  Right drag                 turn the camera     Wheel         zoom
  Middle drag, arrow keys    move the camera     Space         sensors view
  M   movement disc (hold Shift for height)      A   attack-move
  B   build      R   research      L   fleet     T   patrol
  J   hyperspace jump      Tab   formation       F2 F3 F4   stance
  Ctrl+1..9 set a group, 1..9 select it          F5 / F9   quick save and load
  P   pause      + and -   game speed            Esc   menu

Saves and settings are kept in %APPDATA%\Godot\app_userdata\Sovereign Drift II.
There is no music yet.
TXT
rm -f "$OUT/SovereignDriftII-windows.zip"
(cd build/windows && zip -q -r "../../sd2tmp.zip" .) && mv sd2tmp.zip "$OUT/SovereignDriftII-windows.zip"
ls -la "$OUT/SovereignDriftII-windows.zip"
