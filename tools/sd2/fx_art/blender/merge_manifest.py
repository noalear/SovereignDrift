"""Join the manifest pieces written by parallel gen_ships.py runs into manifest.json."""
import glob
import json
import os
import sys

out = sys.argv[1] if len(sys.argv) > 1 else "assets3d/ships"
path = os.path.join(out, "manifest.json")
data = {}
if os.path.exists(path):
    with open(path) as f:
        data = json.load(f)
for piece in sorted(glob.glob(os.path.join(out, "manifest.part*.json"))):
    with open(piece) as f:
        data.update(json.load(f))
    os.remove(piece)
# drop entries whose mesh is gone
data = {k: v for k, v in data.items() if os.path.exists(os.path.join(out, k + ".glb"))}
with open(path, "w") as f:
    json.dump(data, f, indent=1, sort_keys=True)
print("manifest: %d ships" % len(data))
