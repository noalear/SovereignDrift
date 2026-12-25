"""Generate every Sovereign Drift II ship mesh.

  blender -b --python tools/sd2/fx_art/blender/gen_ships.py -- --out assets3d/ships [--only solborn/frigate,ephyri] [--part 0/4]

Writes <out>/<faction>/<class>.glb and merges <out>/manifest.json.
"""
import sys
import os
import json
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdkit  # noqa: E402

FACTIONS = ["solborn", "ephyri", "skethra"]


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = "assets3d/ships"
    only = None
    part = (0, 1)
    no_ao = False
    i = 0
    while i < len(argv):
        if argv[i] == "--out":
            out = argv[i + 1]; i += 1
        elif argv[i] == "--only":
            only = argv[i + 1].split(","); i += 1
        elif argv[i] == "--part":
            a, b = argv[i + 1].split("/"); part = (int(a), int(b)); i += 1
        elif argv[i] == "--no-ao":
            no_ao = True
        i += 1

    jobs = []
    for fac in FACTIONS:
        try:
            mod = __import__(fac)
        except ImportError:
            continue
        for cls, fn in mod.SHIPS.items():
            key = "%s/%s" % (fac, cls)
            if only and not any(o == key or o == fac or o == cls for o in only):
                continue
            jobs.append((fac, cls, fn))
    jobs = [j for n, j in enumerate(jobs) if n % part[1] == part[0]]

    entries = {}
    for fac, cls, fn in jobs:
        t0 = time.time()
        ship = sdkit.Ship("%s_%s" % (fac, cls), fac, seed=hash((fac, cls)) & 0xffff if False else sum(map(ord, fac + cls)))
        fn(ship)
        d = os.path.join(out, fac)
        os.makedirs(d, exist_ok=True)
        entry = sdkit.export_ship(ship, os.path.join(d, cls + ".glb"), ao=not no_ao)
        entry["faction"] = fac
        entry["class"] = cls
        entries["%s/%s" % (fac, cls)] = entry
        print("SHIP %s/%s tris=%d len=%.1f parts=%d  %.1fs" % (fac, cls, entry["tris"], entry["length"],
                                                              len(ship.parts), time.time() - t0))
        sys.stdout.flush()

    # each parallel run writes its own piece; merge_manifest.py joins them
    piece = os.path.join(out, "manifest.part%d.json" % part[0])
    with open(piece, "w") as f:
        json.dump(entries, f, indent=1, sort_keys=True)


main()
