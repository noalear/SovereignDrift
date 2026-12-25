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

Run SovereignDriftII.exe.  Needs a graphics card with Vulkan support.
Saves and settings are kept in %APPDATA%\Godot\app_userdata\Sovereign Drift II.
TXT
rm -f "$OUT/SovereignDriftII-windows.zip"
(cd build/windows && zip -q -r "../../sd2tmp.zip" .) && mv sd2tmp.zip "$OUT/SovereignDriftII-windows.zip"
ls -la "$OUT/SovereignDriftII-windows.zip"
