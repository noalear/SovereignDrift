"""Solborn (human) ships: industrial, blocky, trussed. Light hull plating, dark machinery,
team-colour paint bands, warm windows, blue-white drives."""
import math
from mathutils import Vector
from sdkit import Ship, TAU


# ------------------------------------------------------------------ shared bits
def nozzle(s, x, y, z, r, sym=False, length=1.5):
    """Hollow engine bell whose exit plane is at y. Registers an engine hardpoint."""
    def one(x):
        L = r * length
        s.loft([(y + L, r * 1.1, r * 1.1), (y + L * 0.55, r * 1.3, r * 1.3), (y, r * 2.0, r * 2.0),
                (y + L * 0.1, r * 1.72, r * 1.72), (y + L * 0.6, r * 1.0, r * 1.0)],
               segs=14, mat="trim", smooth=50)
        s.cyl(r * 0.6, r * 0.1, at=(0, y + L * 0.55, 0), segs=12, mat="engine")
        for p in s.parts[-2:]:
            p.move((x, 0, z))
        s.hp("engine", (x, y, z), (0, -1, 0), r)
    one(x)
    if sym:
        one(-x)


def turret(s, x, y, z, sz, barrels=2, up=1, sym=False, kind="turret"):
    def one(x):
        # the ring stays put; the house and barrels carry a pivot so the hull shader can turn them
        s.cyl(sz * 0.55, sz * 0.3, at=(x, y, z + up * sz * 0.15), axis="z", segs=10, mat="trim")
        n = len(s.parts)
        s.box((sz * 0.9, sz * 1.0, sz * 0.42), (x, y + sz * 0.05, z + up * sz * 0.5), mat="hull",
              bevel=sz * 0.07, taper=(0.65, 0.7))
        for b in range(barrels):
            bx = x + (b - (barrels - 1) / 2) * sz * 0.34
            s.cyl(sz * 0.075, sz * 1.2, at=(bx, y + sz * 1.0, z + up * sz * 0.5), segs=6, mat="trim")
        for p in s.parts[n:]:
            p.pivot = Vector((x, y, z))
        s.hp(kind, (x, y, z + up * sz * 0.5), (0, 0, up), sz)
    one(x)
    if sym:
        one(-x)


def bridge(s, x, y, z, w, l, h):
    """Stepped command tower with a glass band."""
    s.box((w, l, h * 0.5), (x, y, z + h * 0.25), bevel=h * 0.04, taper=(0.8, 0.9))
    s.box((w * 0.7, l * 0.6, h * 0.35), (x, y + l * 0.08, z + h * 0.62), bevel=h * 0.04, taper=(0.7, 0.8))
    s.box((w * 0.72, l * 0.3, h * 0.1), (x, y + l * 0.25, z + h * 0.66), mat="glass")
    s.cyl(h * 0.015, h * 0.7, at=(x - w * 0.2, y - l * 0.2, z + h * 1.1), axis="z", segs=5, mat="trim")
    s.cyl(h * 0.01, h * 0.45, at=(x + w * 0.22, y - l * 0.25, z + h * 1.0), axis="z", segs=5, mat="trim")
    s.box((w * 0.1, w * 0.1, w * 0.04), (x - w * 0.2, y - l * 0.2, z + h * 1.46), mat="glow")


def stripe(s, size, at, rot=None):
    return s.box(size, at, mat="accent", rot=rot)


def radiator(s, x, y, z, l, w, sym=True, tilt=0.0):
    """Thin heat-radiator fin sticking out along +X."""
    p = s.box((w, l, l * 0.012 + 0.03), (x + w / 2, y, z), mat="special")
    if tilt:
        p.move((-x, 0, -z)).rot(0, tilt, 0).move((x, 0, z))
    s.beam((x, y, z), (x + w, y, z), l * 0.03, mat="trim")
    if sym:
        s.sym(s.parts[-2])
        s.sym(s.parts[-2])


def dish(s, x, y, z, r, up=(0, 0, 1)):
    s.ellipsoid((r, r * 0.35, r), at=(0, 0, 0), segs=12, rings=4, mat="hull", y0=-1.0, y1=0.0, smooth=60)
    d = s.parts[-1]
    s.cyl(r * 0.04, r * 0.8, at=(0, r * 0.15, 0), segs=5, mat="trim")
    c = s.parts[-1]
    from sdkit import align_matrix
    from mathutils import Matrix
    m = Matrix.Translation((x, y, z)) @ align_matrix(up)
    d.xform(m)
    c.xform(m)


def tank(s, x, y, z, r, l, mat="hull", sym=False):
    s.ellipsoid((r, l / 2, r), at=(x, y, z), segs=12, rings=8, mat=mat, n=2.0, smooth=60)
    s.torus(r * 1.0, r * 0.06, at=(x, y, z), segs=14, rsegs=4, mat="trim")
    if sym:
        s.sym(s.parts[-2])
        s.sym(s.parts[-2])


def nav_lights(s, pts, r):
    for p in pts:
        s.box((r, r, r), p, mat="glow")
        s.hp("light", p, (0, 0, 1), r)


# ------------------------------------------------------------------ strike craft
def scout(s):
    s.loft([(-4.2, 1.0, 0.9, 0, 3), (-2.5, 1.5, 1.2, 0, 3), (0.5, 1.3, 1.1, 0.05, 3), (3.2, 0.7, 0.6, 0, 2.5),
            (5.0, 0.12, 0.12, -0.05, 2)], segs=10, smooth=50)
    s.ellipsoid((0.42, 1.1, 0.42), at=(0, 1.3, 0.38), segs=8, rings=6, mat="glass")
    w = s.plate([(0.5, 0.6), (3.4, -2.6), (3.4, -3.5), (0.5, -2.6)], 0.14, at=(0, 0, -0.1), edge=0.3)
    s.sym(w)
    st = s.plate([(0.5, -0.2), (3.0, -2.75), (3.0, -3.0), (0.5, -1.0)], 0.16, at=(0, 0, -0.08), mat="accent", edge=0.3)
    s.sym(st)
    s.sym(s.cyl(0.07, 2.2, at=(3.4, -2.2, -0.1), segs=5, mat="trim"))
    s.hp("gun", (3.4, -1.1, -0.1), (0, 1, 0), 0.3, sym=True)
    s.plate([(-4.0, 0.3), (-2.0, 0.3), (-3.4, 1.7), (-4.3, 1.7)], 0.1, plane="yz", edge=0.3)
    nozzle(s, 0.55, -4.3, 0.0, 0.42, sym=True, length=1.2)
    s.meta["role"] = "strike"


def interceptor(s):
    s.loft([(-6, 1.6, 1.3, 0, 3), (-3, 2.2, 1.6, 0, 3.5), (1, 1.8, 1.4, 0.05, 3), (4.5, 1.0, 0.8, 0, 2.5),
            (7.2, 0.15, 0.15, -0.1, 2)], segs=10, smooth=50)
    s.ellipsoid((0.5, 1.5, 0.5), at=(0, 2.0, 0.5), segs=8, rings=6, mat="glass")
    w = s.plate([(0.8, 2.5), (5.2, -4.2), (5.2, -5.6), (3.0, -5.0), (0.8, -5.2)], 0.2, at=(0, 0, -0.15), edge=0.25)
    s.sym(w)
    st = s.plate([(2.6, -0.4), (5.0, -4.1), (5.0, -4.6), (2.6, -1.6)], 0.22, at=(0, 0, -0.14), mat="accent", edge=0.3)
    s.sym(st)
    f = s.plate([(-5.8, 0.4), (-3.2, 0.4), (-4.9, 2.6), (-6.2, 2.6)], 0.12, plane="yz", at=(1.3, 0, 0), edge=0.3)
    f.move((-1.3, 0, 0)).rot(0, 18, 0).move((1.3, 0, 0))
    s.sym(f)
    s.sym(s.box((0.5, 3.2, 0.4), (5.2, -3.6, -0.15), mat="trim", bevel=0.06, taper=(0.5, 0.5)))
    s.sym(s.cyl(0.08, 2.0, at=(5.2, -1.2, -0.15), segs=5, mat="trim"))
    s.hp("gun", (5.2, -0.2, -0.15), (0, 1, 0), 0.4, sym=True)
    s.sym(s.box((0.9, 2.6, 0.7), (1.5, -3.2, -0.5), mat="trim", bevel=0.08))
    nozzle(s, 0.75, -6.2, 0.05, 0.6, sym=True, length=1.3)
    s.meta["role"] = "strike"


def bomber(s):
    s.loft([(-7, 2.4, 2.0, 0, 4), (-2, 3.0, 2.4, 0, 4), (4, 2.6, 2.0, 0, 3.5), (8.5, 1.2, 1.0, -0.2, 3)],
           segs=12, smooth=45)
    s.box((1.6, 2.6, 0.7), (0, 4.6, 1.0), mat="glass", bevel=0.15, taper=(0.6, 0.5))
    # twin booms with torpedo racks
    b = s.loft([(-8, 1.4, 1.4, 0, 4), (-3, 1.8, 1.7, 0, 4), (4, 1.5, 1.4, 0, 3.5), (7, 0.5, 0.5, 0, 3)],
               segs=10, smooth=45, at=(4.6, -0.5, -0.4))
    s.sym(b)
    s.sym(s.box((3.4, 4.5, 0.5), (2.6, -1.5, -0.3), bevel=0.08, taper=(0.9, 1)))
    s.sym(stripe(s, (3.42, 1.0, 0.52), (2.6, -1.0, -0.3)))
    for i in range(2):
        s.sym(s.cyl(0.32, 4.2, at=(2.2 + i * 1.0, 0.3, -0.95), segs=8, mat="trim", r2=0.2))
    s.hp("torpedo", (2.7, 2.6, -0.95), (0, 1, 0), 0.6, sym=True)
    s.sym(s.plate([(-7.5, 0.5), (-4.5, 0.5), (-6.5, 3.2), (-8.0, 3.2)], 0.15, plane="yz", at=(4.6, -0.5, 0), edge=0.3))
    turret(s, 0, -3.0, 1.15, 1.1, barrels=2)
    nozzle(s, 0, -7.2, 0, 0.85, length=1.2)
    nozzle(s, 4.6, -8.7, -0.4, 0.62, sym=True, length=1.2)
    s.meta["role"] = "strike"


# ------------------------------------------------------------------ corvette / frigate
def corvette(s):
    s.loft([(-13, 5.0, 4.2, 0, 5), (-6, 6.4, 4.8, 0, 5), (4, 5.6, 4.2, 0, 4.5), (11, 3.6, 2.8, -0.3, 4),
            (16, 1.6, 1.4, -0.6, 3)], segs=12, smooth=40)
    s.box((2.6, 4.2, 1.5), (0, 6.5, 2.2), bevel=0.2, taper=(0.6, 0.6))
    s.box((2.62, 1.4, 0.5), (0, 8.0, 2.35), mat="glass")
    s.sym(s.box((2.2, 12, 3.0), (4.0, -4, -0.3), bevel=0.3, taper=(0.7, 0.8), mat="hull"))
    s.sym(stripe(s, (2.25, 2.4, 3.05), (4.0, -1.0, -0.3)))
    s.sym(s.box((1.2, 5.0, 1.2), (4.6, 4.5, -0.6), mat="trim", bevel=0.12, taper=(0.5, 0.5)))
    s.hp("gun", (4.6, 7.2, -0.6), (0, 1, 0), 0.8, sym=True)
    turret(s, 0, -1.5, 2.4, 2.2)
    turret(s, 0, -7.5, -2.3, 1.8, up=-1)
    s.plate([(-12.5, 1.5), (-7.0, 1.5), (-10.5, 6.0), (-13.5, 6.0)], 0.3, plane="yz", edge=0.3)
    s.greeble((0, -6, 2.35), (4.0, 8.0), count=10, hmax=0.12)
    nozzle(s, 4.0, -12.5, -0.3, 1.5, sym=True, length=1.3)
    nozzle(s, 0, -14.0, 0, 1.2, length=1.2)
    nav_lights(s, [(0, -11.5, 6.1)], 0.35)
    s.meta["role"] = "corvette"


def frigate(s):
    # bow block, truss neck, engine block
    s.loft([(8, 13, 9, 0, 6), (22, 14, 10, 0, 6), (36, 10, 7, -0.5, 5), (45, 4, 3, -1.0, 4)], segs=12, smooth=38)
    s.box((14.2, 3.0, 10.2), (0, 18, 0), mat="accent")
    s.truss((0, -14, 0), (0, 9, 0), 6.5, bays=5)
    s.cyl(2.0, 23, at=(0, -2.5, 0), segs=8, mat="trim")
    s.loft([(-38, 12, 10, 0, 6), (-30, 15, 12, 0, 6), (-18, 14, 11, 0, 6), (-13, 9, 7, 0, 5)], segs=12, smooth=38)
    bridge(s, 0, 24, 5.0, 7, 10, 6)
    tank(s, 6.0, -2.5, 0, 2.6, 18, sym=True)
    radiator(s, 7.5, -24, 0, 12, 13)
    turret(s, 0, 33, 3.6, 3.2)
    turret(s, 0, 14, -5.2, 3.2, up=-1)
    turret(s, 0, -22, 6.0, 3.4)
    turret(s, 6.6, 28, 0, 2.2, sym=True)
    s.greeble((0, -24, 6.0), (10, 14), count=14, hmax=0.14)
    s.greeble((0, 22, -5.0), (9, 16), face="-z", count=12, hmax=0.12)
    nozzle(s, 3.9, -39, 2.4, 2.6, sym=True, length=1.3)
    nozzle(s, 3.9, -39, -2.6, 2.6, sym=True, length=1.3)
    nav_lights(s, [(0, 44.5, -0.2), (7.2, -30, 0), (-7.2, -30, 0)], 0.6)
    s.meta["role"] = "frigate"


# ------------------------------------------------------------------ capital ships
def destroyer(s):
    # long needle with gun decks
    s.loft([(-70, 20, 16, 0, 6), (-45, 26, 20, 0, 6), (0, 24, 18, 0, 6), (45, 16, 12, -1, 5), (72, 7, 5, -2, 4),
            (82, 2, 1.5, -2.5, 3)], segs=14, smooth=36)
    s.box((26.4, 8, 20.4), (0, -30, 0), mat="accent")
    s.box((24.4, 2.5, 18.4), (0, 8, 0), mat="accent")
    s.box((14, 60, 5), (0, 10, 10.5), bevel=0.8, taper=(0.6, 0.6))
    s.box((12, 50, 4), (0, 5, -10.5), bevel=0.8, taper=(0.6, 0.6), mat="trim")
    bridge(s, 0, -38, 10.5, 13, 20, 13)
    for i, y in enumerate((30, 12, -6)):
        turret(s, 0, y, 13.0, 5.5 - i * 0.2)
    turret(s, 0, 20, -12.5, 5.0, up=-1)
    turret(s, 0, -10, -12.5, 5.0, up=-1)
    turret(s, 12.5, 30, 0, 3.2, sym=True)
    turret(s, 13.5, -5, 0, 3.2, sym=True)
    s.sym(s.box((6, 40, 8), (14, -40, 0), bevel=1.0, taper=(0.5, 0.7)))
    radiator(s, 17, -52, 0, 18, 18, tilt=-20)
    s.sym(s.box((3, 20, 3), (9, 62, -2), mat="trim", bevel=0.4, taper=(0.4, 0.4)))
    s.hp("torpedo", (9, 72, -2), (0, 1, 0), 2.0, sym=True)
    s.greeble((0, -15, 13.0), (10, 30), count=22, hmax=0.2, smax=0.22)
    s.greeble((12.2, 5, 0), (50, 10), face="+x", count=18, hmax=0.12, smax=0.2)
    s.greeble((-12.2, 5, 0), (50, 10), face="-x", count=18, hmax=0.12, smax=0.2)
    nozzle(s, 0, -74, 0, 5.2, length=1.2)
    nozzle(s, 13.5, -64, 0, 3.6, sym=True, length=1.2)
    s.hp("bay", (0, -20, -13), (0, 0, -1), 6)
    nav_lights(s, [(0, 82, -2.4), (13.5, -50, 4.5), (-13.5, -50, 4.5), (0, -42, 25)], 1.0)
    s.meta["role"] = "capital"


def cruiser(s):
    # hammerhead
    s.loft([(-110, 34, 26, 0, 6), (-70, 44, 32, 0, 6), (-10, 38, 28, 0, 6), (50, 26, 20, 0, 6), (88, 22, 16, 0, 5)],
           segs=14, smooth=36)
    s.loft([(84, 84, 20, 0, 7), (100, 90, 24, 0, 7), (118, 78, 18, -1, 6), (128, 50, 8, -2, 5)], segs=16, smooth=36)
    s.box((90.6, 5, 24.6), (0, 101, 0), mat="accent")
    s.sym(s.box((8, 30, 26), (41, 100, 0), bevel=1.2, taper=(0.8, 0.6), mat="trim"))
    s.box((40.6, 12, 28.6), (0, -40, 0), mat="accent")
    bridge(s, 0, -55, 16, 20, 30, 18)
    s.box((20, 70, 6), (0, 20, 15), bevel=1.0, taper=(0.7, 0.6))
    for y in (45, 22, -2):
        turret(s, 0, y, 18, 7.5)
    for y in (40, 5):
        turret(s, 0, y, -15.5, 7.0, up=-1)
    turret(s, 30, 104, 12, 6.0, sym=True)
    turret(s, 30, 104, -12, 6.0, up=-1, sym=True)
    turret(s, 21, 10, 0, 4.0, sym=True)
    turret(s, 22.5, -30, 0, 4.0, sym=True)
    s.sym(s.box((14, 60, 14), (24, -78, 0), bevel=1.5, taper=(0.6, 0.7), taper_back=(0.9, 0.9)))
    radiator(s, 31, -85, 0, 26, 22, tilt=25)
    radiator(s, 31, -85, 0, 26, 22, tilt=-25)
    s.greeble((0, -20, 16), (26, 50), count=30, hmax=0.14, smax=0.18)
    s.greeble((0, -30, -16), (30, 90), face="-z", count=36, hmax=0.12, smax=0.16)
    s.greeble((0, 101, 12), (70, 22), count=24, hmax=0.12, smax=0.2)
    for x, z in ((-9, 7), (9, 7), (-9, -7), (9, -7)):
        nozzle(s, x, -116, z, 6.0, length=1.2)
    nozzle(s, 24, -112, 0, 5.2, sym=True, length=1.2)
    s.hp("beam", (0, 128, -2), (0, 1, 0), 5)
    s.hp("bay", (0, -10, -16), (0, 0, -1), 8)
    nav_lights(s, [(44, 110, 0), (-44, 110, 0), (0, -60, 35), (31, -100, 0), (-31, -100, 0)], 1.4)
    s.meta["role"] = "capital"


def battlecruiser(s):
    # catamaran: twin hulls bridged by a command span
    h = s.loft([(-150, 30, 34, 0, 6), (-100, 40, 42, 0, 6), (0, 36, 38, 0, 6), (90, 26, 28, 0, 5), (140, 12, 14, -2, 4),
                (164, 3, 3, -3, 3)], segs=14, smooth=36, at=(40, 0, 0))
    s.sym(h)
    s.sym(s.box((36.6, 14, 38.6), (40, -30, 0), mat="accent"))
    s.sym(s.box((30.6, 4, 32.6), (40, 60, 0), mat="accent"))
    s.box((60, 90, 22), (0, -40, 0), bevel=2.0, taper=(0.8, 0.8), taper_back=(0.9, 0.9))
    s.box((50, 30, 14), (0, 30, 0), bevel=1.5, taper=(0.6, 0.6), mat="trim")
    s.truss((0, 45, 0), (0, 110, 0), 12, bays=6)
    s.box((14, 10, 14), (0, 112, 0), bevel=1.5, mat="trim")
    s.hp("beam", (0, 118, 0), (0, 1, 0), 7)
    bridge(s, 0, -50, 11, 28, 40, 26)
    for y in (70, 30, -10, -60):
        turret(s, 40, y, 19 if y < 50 else 15, 9.0, sym=True)
    for y in (50, -20):
        turret(s, 40, y, -19 if y < 40 else -16, 8.0, up=-1, sym=True)
    turret(s, 0, -5, 11, 7.0)
    turret(s, 0, -80, -11, 7.0, up=-1)
    turret(s, 58, 20, 0, 5.0, sym=True)
    turret(s, 60, -70, 0, 5.0, sym=True)
    radiator(s, 60, -115, 0, 40, 30, tilt=20)
    s.greeble((0, -40, 11), (50, 80), count=40, hmax=0.1, smax=0.14)
    s.sym(s.greeble((40, -90, 21), (26, 70), count=24, hmax=0.12, smax=0.2)[0])
    s.greeble((0, -40, -11), (50, 80), face="-z", count=30, hmax=0.1, smax=0.14)
    for z in (9, -9):
        nozzle(s, 40, -158, z, 8.0, sym=True, length=1.2)
    nozzle(s, 0, -92, 0, 9.0, length=1.2)
    s.hp("bay", (0, -40, -12), (0, 0, -1), 12)
    nav_lights(s, [(40, 164, -3), (-40, 164, -3), (0, -55, 38), (88, -125, 0), (-88, -125, 0)], 1.8)
    s.meta["role"] = "capital"


def battleship(s):
    # layered wedge
    s.loft([{"y": -200, "w": 90, "h": 50, "n": 6}, {"y": -120, "w": 110, "h": 60, "n": 6},
            {"y": 0, "w": 92, "h": 50, "n": 6}, {"y": 120, "w": 56, "h": 30, "n": 5, "z": -3},
            {"y": 190, "w": 24, "h": 12, "n": 4, "z": -6}, {"y": 214, "w": 6, "h": 4, "n": 3, "z": -7}],
           segs=16, smooth=36)
    s.box((80, 240, 14), (0, -50, 30), bevel=2.5, taper=(0.5, 0.6), taper_back=(0.9, 0.9))
    s.box((50, 150, 12), (0, -80, 41), bevel=2.0, taper=(0.5, 0.6))
    s.box((70, 220, 12), (0, -60, -30), bevel=2.5, taper=(0.5, 0.6), mat="trim")
    s.box((111, 18, 61), (0, -110, 0), mat="accent")
    s.box((84, 5, 44.6), (0, 30, -1), mat="accent")
    s.box((40, 4, 20.6), (0, 155, -4.5), mat="accent")
    bridge(s, 0, -120, 47, 34, 50, 34)
    for i, y in enumerate((130, 85, 40)):
        turret(s, 0, y, 16 + (2 - i) * 0 + (21 if i > 0 else 10), 12.0, barrels=3)
    turret(s, 0, -20, 47, 12.0, barrels=3)
    for y in (100, 30, -50):
        turret(s, 0, y, -36 if y < 90 else -22, 11.0, up=-1, barrels=3)
    for y in (60, 0, -60):
        turret(s, 30, y, 37 if y < 50 else 24, 6.5, sym=True)
        turret(s, 47 if y < 50 else 36, y, 0, 5.5, sym=True)
    s.sym(s.box((26, 130, 30), (62, -130, 0), bevel=3, taper=(0.4, 0.6), taper_back=(0.8, 0.8)))
    s.sym(s.box((26.4, 20, 30.4), (62, -150, 0), mat="accent"))
    radiator(s, 75, -160, 0, 50, 34, tilt=28)
    radiator(s, 75, -160, 0, 50, 34, tilt=-28)
    s.greeble((0, -40, 37), (70, 200), count=50, hmax=0.07, smax=0.1)
    s.greeble((0, -60, -36), (60, 200), face="-z", count=50, hmax=0.07, smax=0.1)
    s.greeble((46, -20, 0), (160, 30), face="+x", count=30, hmax=0.2, smax=0.25)
    s.greeble((-46, -20, 0), (160, 30), face="-x", count=30, hmax=0.2, smax=0.25)
    for x in (-28, 0, 28):
        for z in (-11, 11):
            nozzle(s, x, -210, z, 10.0, length=1.1)
    nozzle(s, 62, -202, 0, 9.0, sym=True, length=1.2)
    s.hp("beam", (0, 214, -7), (0, 1, 0), 8)
    s.hp("bay", (0, -60, -37), (0, 0, -1), 16)
    nav_lights(s, [(0, 214, -6), (0, -125, 83), (75, -170, 0), (-75, -170, 0)], 2.2)
    s.meta["role"] = "capital"


def dreadnought(s):
    # trident: spinal cannon hull with two flanking prongs
    s.loft([{"y": -270, "w": 110, "h": 76, "n": 6}, {"y": -160, "w": 130, "h": 90, "n": 6},
            {"y": 0, "w": 100, "h": 70, "n": 6}, {"y": 150, "w": 60, "h": 50, "n": 5},
            {"y": 250, "w": 44, "h": 40, "n": 5}], segs=16, smooth=36)
    # spinal cannon
    s.cyl(15, 140, at=(0, 230, 0), segs=12, mat="trim", r2=12)
    for y in (190, 230, 270):
        s.torus(18, 4, at=(0, y, 0), segs=16, rsegs=6, mat="hull")
    s.cyl(9, 4, at=(0, 301, 0), segs=12, mat="glow")
    s.hp("beam", (0, 302, 0), (0, 1, 0), 14)
    pr = s.loft([(-200, 44, 40, 0, 6), (-100, 56, 48, 0, 6), (40, 44, 38, 0, 5), (170, 22, 18, 0, 4), (230, 4, 4, 0, 3)],
                segs=14, smooth=36, at=(105, -40, -6))
    s.sym(pr)
    s.sym(s.box((60, 130, 24), (60, -120, -4), bevel=3, taper=(0.9, 0.8)))
    s.sym(s.box((56.6, 22, 48.6), (105, -130, -6), mat="accent"))
    s.sym(s.box((40, 5, 34), (105, 30, -6), mat="accent"))
    s.box((131, 26, 91), (0, -150, 0), mat="accent")
    s.box((90, 6, 64), (0, 30, 0), mat="accent")
    s.box((84, 260, 16), (0, -90, 44), bevel=3, taper=(0.5, 0.6))
    s.box((56, 170, 14), (0, -120, 57), bevel=2.5, taper=(0.5, 0.6))
    s.box((80, 240, 14), (0, -100, -43), bevel=3, taper=(0.5, 0.6), mat="trim")
    bridge(s, 0, -170, 64, 40, 60, 40)
    for y in (110, 50, -10):
        turret(s, 0, y, 52 if y < 100 else 33, 14.0, barrels=3)
    for y in (90, 10, -80):
        turret(s, 0, y, -50 if y < 80 else -34, 13.0, up=-1, barrels=3)
    for y in (60, -20, -100):
        turret(s, 105, y - 40, 17 if y < 50 else 13, 10.0, sym=True)
        turret(s, 105, y - 40, -29 if y < 50 else -25, 9.0, up=-1, sym=True)
        turret(s, 133 if y < 50 else 126, y - 40, -6, 6.0, sym=True)
    radiator(s, 133, -210, -6, 60, 44, tilt=25)
    radiator(s, 133, -210, -6, 60, 44, tilt=-25)
    s.greeble((0, -60, 52), (70, 220), count=60, hmax=0.07, smax=0.1)
    s.greeble((0, -100, -50), (70, 220), face="-z", count=60, hmax=0.07, smax=0.1)
    s.sym(s.greeble((105, -60, 18), (40, 200), count=30, hmax=0.1, smax=0.14)[0])
    for x in (-36, 0, 36):
        for z in (-18, 18):
            nozzle(s, x, -282, z, 13.0, length=1.1)
    for z in (-10, 10):
        nozzle(s, 105, -244, z - 6, 9.5, sym=True, length=1.2)
    s.hp("bay", (0, -40, -51), (0, 0, -1), 20)
    s.hp("bay", (60, -120, -17), (0, 0, -1), 12, sym=True)
    nav_lights(s, [(105, 190, -6), (-105, 190, -6), (0, -175, 106), (178, -220, -6), (-178, -220, -6)], 2.6)
    s.meta["role"] = "capital"


def carrier(s):
    # flat-top with hangar galleries down both sides
    s.loft([{"y": -240, "w": 120, "h": 64, "n": 7}, {"y": -100, "w": 130, "h": 70, "n": 7},
            {"y": 120, "w": 120, "h": 64, "n": 7}, {"y": 220, "w": 80, "h": 44, "n": 6, "z": -4},
            {"y": 260, "w": 40, "h": 20, "n": 5, "z": -8}], segs=16, smooth=36)
    s.box((104, 420, 6), (0, -10, 36), bevel=1.5, taper=(0.7, 1), mat="trim")
    for i in range(7):
        s.box((2.5, 26, 6.4), (0, -170 + i * 50, 36), mat="glow")
    s.sym(s.box((2.0, 400, 6.3), (44, -10, 36), mat="accent"))
    # hangar mouths
    for i in range(5):
        y = -150 + i * 62
        s.sym(s.box((10, 40, 20), (62, y, -2), mat="trim", bevel=1.0))
        s.sym(s.box((4, 34, 14), (66.4, y, -2), mat="glass"))
        s.sym(s.box((1.5, 36, 1.5), (67.5, y, 7.5), mat="glow"))
        s.hp("bay", (68, y, -2), (1, 0, 0), 14, sym=True)
    s.box((131, 14, 71), (0, -200, 0), mat="accent")
    s.box((122, 5, 66), (0, 150, 0), mat="accent")
    bridge(s, 46, -60, 39, 22, 70, 36)
    dish(s, 46, -100, 78, 9, up=(0.3, 0.4, 1))
    turret(s, -40, 190, 30, 8.0)
    turret(s, -40, -200, 36, 8.0)
    turret(s, 40, 200, 28, 8.0)
    for y in (160, 0, -160):
        turret(s, 30, y, -35, 8.0, up=-1, sym=True)
    s.sym(s.box((30, 110, 40), (72, -190, -4), bevel=3, taper=(0.5, 0.7), taper_back=(0.8, 0.8)))
    radiator(s, 87, -200, -4, 44, 30, tilt=-30)
    s.greeble((0, -30, -35), (100, 380), face="-z", count=80, hmax=0.05, smax=0.08)
    s.greeble((0, 232, 18), (50, 40), count=14, hmax=0.1, smax=0.2)
    for x in (-36, -12, 12, 36):
        nozzle(s, x, -252, -2, 11.0, length=1.1)
    nozzle(s, 72, -250, -4, 9.0, sym=True, length=1.2)
    nav_lights(s, [(0, 260, -8), (58, -65, 92), (88, -230, -4), (-88, -230, -4)], 2.4)
    s.meta["role"] = "capital"


def mothership(s):
    """The Solborn ark: armoured prow, hab ring, a hangar canyon amidships, yard gantries
    under the keel and a drive block with radiator sails."""
    # main keel hull
    s.loft([{"y": -520, "w": 190, "h": 150, "n": 7}, {"y": -380, "w": 230, "h": 190, "n": 7},
            {"y": -180, "w": 210, "h": 180, "n": 7}, {"y": -60, "w": 150, "h": 130, "n": 6},
            {"y": 120, "w": 150, "h": 130, "n": 6}, {"y": 300, "w": 190, "h": 170, "n": 7},
            {"y": 440, "w": 150, "h": 130, "n": 6}, {"y": 540, "w": 70, "h": 60, "n": 5, "z": -6},
            {"y": 580, "w": 20, "h": 18, "n": 4, "z": -8}], segs=20, smooth=36)
    # armoured prow shields
    for sx in (1, -1):
        s.box((16, 260, 150), (sx * 104, 330, 0), bevel=4, taper=(0.5, 0.45), taper_back=(1, 0.8))
        s.box((17, 30, 120), (sx * 104, 300, 0), mat="accent")
    s.box((150, 240, 14), (0, 330, 92), bevel=4, taper=(0.45, 1), taper_back=(1, 1))
    s.box((150, 240, 14), (0, 330, -92), bevel=4, taper=(0.45, 1), taper_back=(1, 1), mat="trim")
    s.box((152, 28, 15), (0, 290, 92), mat="accent")
    # hab ring on spokes amidships
    s.torus(210, 20, at=(0, 30, 0), segs=40, rsegs=8, mat="hull", squash=1.5)
    s.torus(230.5, 1.6, at=(0, 30, 0), segs=40, rsegs=4, mat="glass", squash=3.0)
    s.torus(210, 21, at=(0, 30, 0), segs=40, rsegs=8, mat="accent", squash=0.25)
    for i in range(6):
        a = TAU * i / 6 + TAU / 12
        s.beam((math.cos(a) * 60, 30, math.sin(a) * 55), (math.cos(a) * 200, 30, math.sin(a) * 200), 12, 10,
               mat="trim", bevel=1.5)
    # hangar canyon: big lit mouths on both flanks
    for sx in (1, -1):
        s.box((30, 150, 70), (sx * 78, 30, 0), mat="trim", bevel=3)
        s.box((6, 130, 52), (sx * 92, 30, 0), mat="glass")
        s.box((3, 136, 3), (sx * 94, 30, 30), mat="glow")
        s.box((3, 136, 3), (sx * 94, 30, -30), mat="glow")
        s.hp("bay", (sx * 96, 30, 0), (sx, 0, 0), 50)
    # dorsal command citadel
    s.box((110, 260, 30), (0, -250, 100), bevel=5, taper=(0.6, 0.6), taper_back=(0.8, 0.8))
    s.box((70, 160, 26), (0, -270, 126), bevel=4, taper=(0.6, 0.6))
    bridge(s, 0, -290, 138, 56, 90, 60)
    dish(s, -40, -210, 150, 22, up=(-0.4, 0.5, 1))
    dish(s, 44, -340, 150, 16, up=(0.5, -0.2, 1))
    # ventral shipyard gantries
    for sx in (1, -1):
        s.truss((sx * 60, -330, -95), (sx * 60, -40, -95), 22, bays=10)
        s.beam((sx * 60, -330, -95), (sx * 60, -330, -150), 14, mat="trim", bevel=1.5)
        s.beam((sx * 60, -40, -95), (sx * 60, -40, -150), 14, mat="trim", bevel=1.5)
        s.box((16, 300, 8), (sx * 60, -185, -152), mat="hull", bevel=1.5)
        for k in range(5):
            s.box((3, 3, 3), (sx * 60, -310 + k * 62, -157.5), mat="glow")
    s.hp("dock", (0, -185, -130), (0, 0, -1), 60)
    s.box((60, 280, 10), (0, -185, -96), mat="trim", bevel=2)
    # fuel tanks
    for sx in (1, -1):
        for z in (46, -46):
            tank(s, sx * 128, -230, z, 32, 150)
        s.box((30, 60, 120), (sx * 108, -230, 0), mat="trim", bevel=3)
    # team bands
    s.box((231, 40, 191), (0, -390, 0), mat="accent")
    s.box((212, 10, 182), (0, -190, 0), mat="accent")
    s.box((152, 8, 132), (0, 120, 0), mat="accent")
    # drive block + radiator sails
    s.loft([{"y": -620, "w": 150, "h": 120, "n": 7}, {"y": -560, "w": 200, "h": 160, "n": 7},
            {"y": -500, "w": 200, "h": 160, "n": 7}], segs=18, smooth=36)
    for sx in (1, -1):
        for tilt in (28, -28):
            p = s.box((150, 110, 2.0), (sx * 170, -470, 0), mat="special")
            p.move((-sx * 100, 0, 0)).rot(0, tilt * sx, 0).move((sx * 100, 0, 0))
            b = s.beam((sx * 100, -470, 0), (sx * 245, -470, 0), 5, mat="trim")
            b.move((-sx * 100, 0, 0)).rot(0, tilt * sx, 0).move((sx * 100, 0, 0))
    for x in (-58, 0, 58):
        for z in (-42, 0, 42):
            if x == 0 and z == 0:
                continue
            nozzle(s, x, -632, z, 21.0, length=1.0)
    nozzle(s, 0, -640, 0, 30.0, length=1.0)
    # weapons
    for y in (380, 250):
        turret(s, 0, y, 99, 16, barrels=3)
        turret(s, 0, y, -99, 16, up=-1, barrels=3)
    for y in (-120, -420):
        turret(s, 70, y, 88 if y > -200 else 92, 14, sym=True)
        turret(s, 70, y, -88 if y > -200 else -92, 14, up=-1, sym=True)
    turret(s, 112, 400, 40, 10, sym=True)
    turret(s, 112, 400, -40, 10, up=-1, sym=True)
    s.hp("beam", (0, 580, -8), (0, 1, 0), 14)
    # surface detail
    s.greeble((0, -230, 114), (100, 240), count=60, hmax=0.06, smax=0.09)
    s.greeble((0, 60, 65), (120, 200), count=60, hmax=0.05, smax=0.08)
    s.greeble((0, 60, -65), (120, 200), face="-z", count=60, hmax=0.05, smax=0.08)
    s.greeble((0, 330, 99), (100, 200), count=50, hmax=0.05, smax=0.08)
    s.greeble((114, -350, 0), (200, 120), face="+x", count=50, hmax=0.05, smax=0.08)
    s.greeble((-114, -350, 0), (200, 120), face="-x", count=50, hmax=0.05, smax=0.08)
    nav_lights(s, [(0, 582, -8), (0, -300, 200), (250, -470, 70), (-250, -470, 70), (250, -470, -70),
                   (-250, -470, -70), (0, 30, 233), (0, 30, -233)], 4.0)
    s.meta["role"] = "mothership"


# ------------------------------------------------------------------ support ships
def collector(s):
    """Resource collector: mining head on two arms, ore drums, one drive."""
    s.loft([(-26, 14, 12, 0, 6), (-14, 18, 15, 0, 6), (6, 16, 13, 0, 6), (16, 10, 9, 0, 5)], segs=12, smooth=38)
    s.box((18.4, 5, 15.4), (0, -8, 0), mat="accent")
    s.box((8, 8, 4), (0, 8, 7.5), bevel=0.6, taper=(0.7, 0.6))
    s.box((8.1, 2.5, 1.4), (0, 11, 8), mat="glass")
    tank(s, 13.5, -10, 0, 6.5, 22, sym=True)
    s.sym(s.box((6, 6, 6), (9, -10, 0), mat="trim", bevel=0.6))
    # mining arms and head
    for sx in (1, -1):
        s.beam((sx * 5, 12, 0), (sx * 9, 26, 0), 2.6, mat="trim", bevel=0.3)
        s.beam((sx * 9, 26, 0), (sx * 4, 34, 0), 2.0, mat="trim", bevel=0.3, taper=(0.4, 0.4))
        s.cyl(1.7, 3.0, at=(sx * 9, 26, 0), axis="z", segs=8, mat="hull")
    s.cyl(2.6, 8, at=(0, 20, 0), segs=10, mat="trim", r2=1.6)
    s.cyl(1.3, 1.0, at=(0, 24.4, 0), segs=10, mat="glow")
    s.hp("mine", (0, 25, 0), (0, 1, 0), 2.6)
    s.hp("dock", (0, -6, -8), (0, 0, -1), 6)
    s.greeble((0, -6, 7.5), (12, 18), count=10, hmax=0.15)
    nozzle(s, 0, -27, 0, 4.2, length=1.2)
    nav_lights(s, [(13.5, 1.5, 0), (-13.5, 1.5, 0)], 0.6)
    s.meta["role"] = "support"


def refinery(s):
    """Resource controller: tank farm around a processing spine with docking arms."""
    s.loft([(-100, 40, 36, 0, 6), (-60, 50, 44, 0, 6), (40, 44, 40, 0, 6), (90, 30, 26, 0, 5), (108, 14, 12, 0, 4)],
           segs=14, smooth=36)
    for i in range(3):
        y = -50 + i * 44
        for a in range(6):
            ang = TAU * a / 6 + TAU / 12
            tank(s, math.cos(ang) * 40, y, math.sin(ang) * 36, 14, 40)
    s.box((51, 10, 45), (0, -72, 0), mat="accent")
    s.box((46, 6, 42), (0, 62, 0), mat="accent")
    # processing towers
    for x in (-12, 12):
        s.cyl(6, 50, at=(x, -20, 40), axis="z", segs=10, mat="trim", r2=4)
        s.cyl(4.5, 3, at=(x, -20, 66), axis="z", segs=10, mat="glow")
    bridge(s, 0, 70, 16, 18, 26, 18)
    # docking arms
    for sx in (1, -1):
        s.truss((sx * 20, 20, -20), (sx * 78, 20, -46), 8, bays=5)
        s.box((16, 30, 6), (sx * 82, 20, -48), bevel=0.8)
        s.box((10, 24, 1.5), (sx * 82, 20, -51.5), mat="glow")
        s.hp("dock", (sx * 82, 20, -54), (0, 0, -1), 10)
    dish(s, 0, 40, 26, 9, up=(0, 0.5, 1))
    turret(s, 0, 95, 9, 5.0)
    turret(s, 0, -90, -20, 5.0, up=-1)
    radiator(s, 22, -92, 0, 26, 40)
    for x in (-11, 11):
        nozzle(s, x, -106, 0, 8.0, length=1.2)
    nav_lights(s, [(0, 108, 0), (82, 20, -44), (-82, 20, -44)], 1.4)
    s.meta["role"] = "support"


def research(s):
    """Research ship: lab spine through a spinning ring, dishes and sensor booms."""
    s.loft([(-80, 22, 22, 0, 5), (-40, 28, 28, 0, 5), (40, 24, 24, 0, 5), (80, 14, 14, 0, 4), (92, 5, 5, 0, 3)],
           segs=12, smooth=38)
    s.torus(62, 9, at=(0, 10, 0), segs=32, rsegs=8, mat="hull", squash=1.4)
    s.torus(71.2, 0.8, at=(0, 10, 0), segs=32, rsegs=4, mat="glass", squash=3)
    s.torus(62, 9.6, at=(0, 10, 0), segs=32, rsegs=8, mat="accent", squash=0.25)
    for i in range(4):
        a = TAU * i / 4 + TAU / 8
        s.beam((math.cos(a) * 10, 10, math.sin(a) * 10), (math.cos(a) * 56, 10, math.sin(a) * 56), 5, mat="trim",
               bevel=0.6)
    for y in (-30, 44):
        for a in range(4):
            ang = TAU * a / 4
            s.box((12, 20, 12), (math.cos(ang) * 16, y, math.sin(ang) * 16), bevel=1.2)
    s.box((24.5, 6, 24.5), (0, 60, 0), mat="accent")
    dish(s, 0, 70, 16, 14, up=(0, 0.6, 1))
    dish(s, 0, -50, -18, 10, up=(0, -0.3, -1))
    s.truss((0, 92, 0), (0, 150, 0), 5, bays=7)
    s.box((8, 8, 8), (0, 152, 0), mat="trim", bevel=1)
    s.cyl(2.5, 2, at=(0, 157, 0), segs=8, mat="glow")
    radiator(s, 12, -64, 0, 22, 30)
    nozzle(s, 0, -86, 0, 8.0, length=1.2)
    s.hp("dock", (0, -30, -24), (0, 0, -1), 8)
    nav_lights(s, [(0, 158.5, 0), (72, 10, 0), (-72, 10, 0), (0, 10, 72), (0, 10, -72)], 1.2)
    s.meta["role"] = "support"


def repair(s):
    """Support frigate: workshop hull with two crane arms and repair emitters."""
    s.loft([(-32, 18, 14, 0, 6), (-18, 22, 17, 0, 6), (14, 20, 15, 0, 6), (30, 12, 9, -1, 5), (38, 5, 4, -1.5, 4)],
           segs=12, smooth=38)
    s.box((22.4, 6, 17.4), (0, -12, 0), mat="accent")
    bridge(s, 0, 10, 7, 9, 12, 7)
    for sx in (1, -1):
        s.cyl(2.5, 4, at=(sx * 9, 2, 8), axis="z", segs=8, mat="trim")
        s.beam((sx * 9, 2, 10), (sx * 17, 18, 16), 2.2, mat="accent", bevel=0.3)
        s.beam((sx * 17, 18, 16), (sx * 13, 36, 9), 1.8, mat="trim", bevel=0.25)
        s.cyl(1.6, 3.5, at=(sx * 13, 37, 8.5), segs=8, mat="trim", r2=1.0)
        s.cyl(0.8, 0.8, at=(sx * 13, 39, 8.5), segs=8, mat="glow")
        s.hp("repair", (sx * 13, 39.5, 8.5), (0, 1, 0), 1.6)
    tank(s, 12.5, -16, -2, 4.5, 16, sym=True)
    s.greeble((0, -18, 8.5), (14, 20), count=12, hmax=0.14)
    s.hp("dock", (0, 0, -8.5), (0, 0, -1), 6)
    nozzle(s, 5.5, -33, 0, 3.4, sym=True, length=1.2)
    nav_lights(s, [(0, 38, -1.5)], 0.6)
    s.meta["role"] = "support"


def salvager(s):
    """Salvage tug: all engine and grapple claws."""
    s.loft([(-18, 10, 9, 0, 6), (-8, 13, 11, 0, 6), (6, 11, 9, 0, 5), (14, 7, 6, 0, 4)], segs=10, smooth=40)
    s.box((13.3, 4, 11.3), (0, -6, 0), mat="accent")
    s.box((6, 5, 3), (0, 6, 5.2), bevel=0.4, taper=(0.7, 0.6))
    s.box((6.1, 1.6, 1.0), (0, 7.8, 5.6), mat="glass")
    for sx in (1, -1):
        for sz in (1, -1):
            s.beam((sx * 4, 12, sz * 3), (sx * 9, 20, sz * 6), 1.8, mat="trim", bevel=0.2)
            s.beam((sx * 9, 20, sz * 6), (sx * 5, 27, sz * 3), 1.4, mat="hull", bevel=0.2, taper=(0.3, 0.3))
    s.cyl(2.0, 3, at=(0, 15, 0), segs=8, mat="trim")
    s.cyl(1.2, 0.6, at=(0, 16.8, 0), segs=8, mat="glow")
    s.hp("tractor", (0, 17.5, 0), (0, 1, 0), 2.0)
    nozzle(s, 4.6, -19, 0, 3.0, sym=True, length=1.2)
    nozzle(s, 0, -19.5, 3.4, 2.2, length=1.2)
    s.meta["role"] = "support"


def freighter(s):
    """Container hauler: cab, spine with container rows, drive block."""
    s.loft([(60, 30, 24, 0, 6), (80, 30, 24, 0, 6), (96, 18, 14, 2, 5), (104, 8, 6, 3, 4)], segs=12, smooth=38)
    s.box((20, 10, 6), (0, 84, 14), bevel=0.8, taper=(0.7, 0.6))
    s.box((20.2, 3, 2), (0, 88, 15), mat="glass")
    s.box((30.5, 6, 24.5), (0, 68, 0), mat="accent")
    s.truss((0, -60, 0), (0, 62, 0), 10, bays=10)
    mats = ["hull", "accent", "trim", "hull", "special"]
    for i in range(6):
        y = -50 + i * 20
        for sx in (1, -1):
            for sz in (1, -1):
                m = mats[(i * 3 + (sx > 0) * 2 + (sz > 0)) % len(mats)]
                s.box((18, 18.6, 12), (sx * 15, y, sz * 8), mat=m, bevel=0.6)
    s.loft([(-104, 26, 22, 0, 6), (-90, 34, 28, 0, 6), (-66, 32, 26, 0, 6), (-60, 22, 18, 0, 5)], segs=12, smooth=38)
    radiator(s, 17, -84, 0, 18, 22)
    turret(s, 0, 72, -13, 4.0, up=-1)
    for x in (-8.5, 8.5):
        nozzle(s, x, -105, 0, 7.0, length=1.2)
    s.hp("dock", (0, 0, -16), (0, 0, -1), 10)
    nav_lights(s, [(0, 104, 3), (17, -100, 0), (-17, -100, 0)], 1.2)
    s.meta["role"] = "support"


def constructor(s):
    """Construction ship: open build frame with fabricator arms."""
    s.loft([(-76, 30, 26, 0, 6), (-50, 36, 30, 0, 6), (-20, 32, 26, 0, 6), (-10, 22, 18, 0, 5)], segs=12, smooth=38)
    s.box((36.5, 8, 30.5), (0, -52, 0), mat="accent")
    bridge(s, 0, -40, 14, 16, 22, 14)
    for sx in (1, -1):
        for sz in (1, -1):
            s.truss((sx * 16, -12, sz * 12), (sx * 34, 70, sz * 26), 5, bays=7)
            s.cyl(2.2, 6, at=(sx * 34, 72, sz * 26), segs=8, mat="trim", r2=1.2)
            s.cyl(1.0, 1.0, at=(sx * 34, 75.5, sz * 26), segs=8, mat="glow")
        s.beam((sx * 34, 70, -26), (sx * 34, 70, 26), 3, mat="trim")
    s.beam((-34, 70, 26), (34, 70, 26), 3, mat="trim")
    s.beam((-34, 70, -26), (34, 70, -26), 3, mat="trim")
    s.hp("build", (0, 60, 0), (0, 1, 0), 30)
    tank(s, 22, -46, 0, 7, 30, sym=True)
    radiator(s, 18, -66, 0, 16, 24)
    nozzle(s, 8, -78, 0, 6.5, sym=True, length=1.2)
    nav_lights(s, [(34, 76, 26), (-34, 76, 26), (34, 76, -26), (-34, 76, -26)], 1.0)
    s.meta["role"] = "support"


def probe(s):
    s.ellipsoid((1.3, 1.5, 1.3), segs=10, rings=6, smooth=60)
    s.torus(1.32, 0.12, segs=12, rsegs=4, mat="accent")
    dish(s, 0, 1.6, 0, 1.5, up=(0, 1, 0))
    s.sym(s.box((3.2, 1.6, 0.06), (3.0, 0, 0), mat="special"))
    s.sym(s.beam((1.2, 0, 0), (4.6, 0, 0), 0.1, mat="trim"))
    s.cyl(0.03, 2.6, at=(0, -0.4, 1.9), axis="z", segs=4, mat="trim")
    s.box((0.2, 0.2, 0.2), (0, -0.4, 3.2), mat="glow")
    nozzle(s, 0, -2.2, 0, 0.6, length=1.4)
    s.meta["role"] = "support"


def dropship(s):
    """Troop lander: armoured box, ramp, four VTOL pods."""
    s.loft([{"y": -20, "w": 14, "h": 11, "n": 6}, {"y": -8, "w": 16, "h": 12, "n": 6},
            {"y": 10, "w": 15, "h": 11, "n": 6}, {"y": 20, "w": 10, "h": 7, "n": 5, "z": 1},
            {"y": 24, "w": 5, "h": 3, "n": 4, "z": 1.5}], segs=12, smooth=38)
    s.box((9, 4, 2.4), (0, 16, 5), mat="glass", bevel=0.4, taper=(0.6, 0.5))
    s.box((16.3, 5, 12.3), (0, -2, 0), mat="accent")
    for sx in (1, -1):
        for y in (-12, 10):
            s.beam((sx * 7, y, 1), (sx * 12, y, 1), 2.2, mat="trim", bevel=0.3)
            s.cyl(3.0, 7, at=(sx * 13.5, y, 1), axis="z", segs=10, mat="hull", r2=2.6)
            s.cyl(2.2, 0.6, at=(sx * 13.5, y, -2.7), axis="z", segs=10, mat="engine")
            s.hp("engine", (sx * 13.5, y, -3.0), (0, 0, -1), 2.2)
    s.box((8, 10, 1), (0, -14, -6), mat="trim", bevel=0.2)
    turret(s, 0, 4, 6, 2.6)
    nozzle(s, 4, -21, 0, 2.6, sym=True, length=1.2)
    s.hp("dock", (0, 0, -6), (0, 0, -1), 6)
    s.meta["role"] = "support"


# ------------------------------------------------------------------ structures
def turret_platform(s):
    s.cyl(14, 6, axis="z", segs=12, mat="hull", bevel=0.8)
    s.cyl(15, 1.6, axis="z", segs=12, mat="accent")
    s.cyl(8, 6, at=(0, 0, -6), axis="z", segs=10, mat="trim", r2=11)
    s.cyl(0.5, 12, at=(0, 0, -15), axis="z", segs=5, mat="trim")
    s.box((1.2, 1.2, 1.2), (0, 0, -21.5), mat="glow")
    turret(s, 0, 0, 3, 14, barrels=2)
    for a in range(4):
        ang = TAU * a / 4 + TAU / 8
        s.box((8, 5, 0.3), (math.cos(ang) * 20, math.sin(ang) * 20, 0), mat="special", rot=(0, 0, math.degrees(ang)))
        s.beam((math.cos(ang) * 13, math.sin(ang) * 13, 0), (math.cos(ang) * 20, math.sin(ang) * 20, 0), 0.8)
    s.meta["role"] = "structure"


def sensor_array(s):
    s.cyl(5, 26, segs=10, mat="hull", bevel=0.5)
    s.cyl(5.3, 4, at=(0, 2, 0), segs=10, mat="accent")
    dish(s, 0, 15, 0, 22, up=(0, 1, 0))
    s.sym(s.box((30, 14, 0.4), (22, -6, 0), mat="special"))
    s.sym(s.beam((5, -6, 0), (37, -6, 0), 1.0))
    s.cyl(0.4, 22, at=(0, -8, 14), axis="z", segs=5, mat="trim")
    s.box((1.2, 1.2, 1.2), (0, -8, 25.5), mat="glow")
    s.torus(10, 1.2, at=(0, -4, 0), segs=20, rsegs=5, mat="trim")
    nozzle(s, 0, -14.5, 0, 2.6, length=1.0)
    s.meta["role"] = "structure"


# ------------------------------------------------------------------ specialist hulls
def _frigate_hull(s):
    """The frigate's shared hull: bow block, truss neck, engine block, bridge and drives."""
    s.loft([(8, 13, 9, 0, 6), (22, 14, 10, 0, 6), (36, 10, 7, -0.5, 5), (45, 4, 3, -1.0, 4)], segs=12, smooth=38)
    s.box((14.2, 3.0, 10.2), (0, 18, 0), mat="accent")
    s.truss((0, -14, 0), (0, 9, 0), 6.5, bays=5)
    s.cyl(2.0, 23, at=(0, -2.5, 0), segs=8, mat="trim")
    s.loft([(-38, 12, 10, 0, 6), (-30, 15, 12, 0, 6), (-18, 14, 11, 0, 6), (-13, 9, 7, 0, 5)], segs=12, smooth=38)
    bridge(s, 0, 24, 5.0, 7, 10, 6)
    nozzle(s, 3.9, -39, 2.4, 2.6, sym=True, length=1.3)
    nozzle(s, 3.9, -39, -2.6, 2.6, sym=True, length=1.3)
    nav_lights(s, [(7.2, -30, 0), (-7.2, -30, 0)], 0.6)
    s.meta["role"] = "frigate"


def flak(s, x, y, z, sz, up=1, sym=False):
    """Quad flak mount: a squat drum under a box of four short fat barrels."""
    def one(x):
        s.cyl(sz * 0.62, sz * 0.34, at=(x, y, z + up * sz * 0.17), axis="z", segs=10, mat="trim")
        s.box((sz * 1.15, sz * 0.9, sz * 0.62), (x, y, z + up * sz * 0.62), mat="hull", bevel=sz * 0.08)
        s.box((sz * 1.17, sz * 0.25, sz * 0.64), (x, y - sz * 0.2, z + up * sz * 0.62), mat="accent")
        for bx in (-1, 1):
            for bz in (-1, 1):
                s.cyl(sz * 0.13, sz * 0.95, at=(x + bx * sz * 0.3, y + sz * 0.85, z + up * sz * 0.62 + bz * sz * 0.16),
                      segs=6, mat="trim")
        s.hp("turret", (x, y, z + up * sz * 0.62), (0, 0, up), sz)
    one(x)
    if sym:
        one(-x)


def flak_frigate(s):
    """Flak frigate: four quad mounts, ammunition drums down the neck and a fire-control dish."""
    _frigate_hull(s)
    flak(s, 0, 32, 3.4, 4.6)
    flak(s, 0, -24, 6.0, 5.0)
    flak(s, 0, 16, -5.2, 4.4, up=-1)
    flak(s, 9.0, 22, 0, 3.4, sym=True)
    for y in (-9, -2.5, 4):
        s.sym(s.cyl(3.4, 5.4, at=(6.4, y, 0), segs=10, mat="hull", bevel=0.3))
        s.sym(s.cyl(3.5, 1.2, at=(6.4, y, 0), segs=10, mat="accent"))
    dish(s, 0, -12, 9.5, 5.0, up=(0, 0.4, 1))
    s.cyl(0.5, 4, at=(0, -12, 7.5), axis="z", segs=5, mat="trim")
    radiator(s, 7.5, -27, 0, 9, 9)
    nav_lights(s, [(0, 44.5, -0.2)], 0.6)


def lance_frigate(s):
    """Lance frigate: the whole ship is built round one spinal beam gun that runs out past the bow."""
    _frigate_hull(s)
    s.cyl(3.0, 62, at=(0, 37, -5.2), segs=10, mat="trim", bevel=0.3)
    s.cyl(3.6, 16, at=(0, 12, -5.2), segs=10, mat="hull", bevel=0.4)
    for y in (30, 42, 54, 64):
        s.torus(4.6, 0.8, at=(0, y, -5.2), segs=14, rsegs=5, mat="hull")
        s.torus(4.0, 0.5, at=(0, y + 1.6, -5.2), segs=14, rsegs=4, mat="glow")
    s.cyl(2.2, 1.0, at=(0, 68.4, -5.2), segs=10, mat="glow")
    s.hp("beam", (0, 69, -5.2), (0, 1, 0), 3.0)
    for sx in (1, -1):
        s.box((3.4, 20, 6.0), (sx * 8.4, -2.5, 0), mat="special", bevel=0.4)
        s.box((3.6, 2.0, 6.2), (sx * 8.4, -2.5, 0), mat="accent")
        s.beam((sx * 6.5, 8, -2), (sx * 3.0, 20, -5.2), 1.2, mat="trim")
    radiator(s, 7.5, -24, 4.0, 14, 16, tilt=-25)
    radiator(s, 7.5, -24, -4.0, 14, 16, tilt=25)
    turret(s, 0, -22, 6.0, 2.6)
    nav_lights(s, [(0, 44.5, 0.6)], 0.6)


def support_frigate(s):
    """Support frigate: a flying workshop with landing pads for strike craft and two repair cranes."""
    _frigate_hull(s)
    for sx in (1, -1):
        # landing pads on outriggers
        for y in (-4, 12):
            s.beam((sx * 5, y, -1), (sx * 15, y, -1), 1.6, mat="trim")
            s.box((9, 9, 0.8), (sx * 17, y, -0.4), mat="hull", bevel=0.2)
            s.box((6.5, 6.5, 0.2), (sx * 17, y, 0.1), mat="accent")
            s.box((1.0, 1.0, 0.4), (sx * 20.5, y + 3.5, 0.3), mat="glow")
            s.hp("dock", (sx * 17, y, 0.6), (0, 0, 1), 4)
        # cranes
        s.truss((sx * 6, 26, 3), (sx * 11, 48, 6), 2.6, bays=5)
        s.cyl(1.5, 3.0, at=(sx * 11, 49, 6), segs=8, mat="hull")
        s.cyl(0.9, 0.8, at=(sx * 11, 51, 6), segs=8, mat="glow")
        s.hp("repair", (sx * 11, 51.5, 6), (0, 1, 0), 1.5)
    for i, y in enumerate((-10, -3, 4)):
        s.box((5.0, 6.0, 5.0), (0, y, 7.0), mat="hull" if i != 1 else "accent", bevel=0.3)
        s.box((5.0, 6.0, 5.0), (0, y, -7.0), mat="hull" if i == 1 else "accent", bevel=0.3)
    turret(s, 0, -22, 6.0, 2.6)
    s.greeble((0, -24, -6.0), (10, 14), face="-z", count=12, hmax=0.14)
    nav_lights(s, [(0, 44.5, -0.2)], 0.6)


def aegis_frigate(s):
    """Bulwark frigate: a shield projector ring on four pylons and slab armour over the bow."""
    _frigate_hull(s)
    s.torus(22, 1.7, at=(0, -2, 0), segs=28, rsegs=6, mat="hull")
    s.torus(22, 1.9, at=(0, -2, 0), segs=28, rsegs=6, mat="accent", squash=0.35)
    for i in range(4):
        a = TAU * i / 4 + TAU / 8
        c, sn = math.cos(a), math.sin(a)
        s.beam((c * 4, -2, sn * 4), (c * 21, -2, sn * 21), 2.0, mat="trim", bevel=0.2)
        s.box((4.5, 7, 4.5), (c * 22, -2, sn * 22), mat="hull", bevel=0.5)
        s.cyl(1.5, 2.4, at=(c * 22, 2.6, sn * 22), segs=8, mat="glow")
    for i in range(4):
        a = TAU * i / 4
        c, sn = math.cos(a), math.sin(a)
        s.box((2.6, 2.6, 2.6), (c * 22, -2, sn * 22), mat="glow")
    s.hp("special", (0, -2, 0), (0, 1, 0), 22)
    # slab armour
    s.sym(s.box((2.4, 30, 9), (9.2, 24, 0), mat="hull", bevel=0.5, taper=(0.9, 0.7)))
    s.sym(s.box((2.6, 4, 9.2), (9.2, 26, 0), mat="accent"))
    s.box((12, 26, 1.8), (0, 26, -6.2), mat="trim", bevel=0.4)
    turret(s, 0, 33, 3.6, 2.8)
    turret(s, 0, -24, 6.0, 2.8)
    nav_lights(s, [(0, 44.5, -0.2)], 0.6)


def gunship(s):
    """Gunship corvette: a stubby hull under three all-round ball turrets on outriggers."""
    s.loft([(-12, 6.0, 4.6, 0, 5), (-5, 7.6, 5.2, 0, 5), (5, 6.6, 4.6, 0, 4.5), (11, 4.2, 3.2, -0.3, 4),
            (14.5, 2.2, 1.8, -0.5, 3)], segs=12, smooth=40)
    s.box((3.0, 4.0, 1.4), (0, 8.0, 2.2), bevel=0.2, taper=(0.6, 0.6))
    s.box((3.02, 1.4, 0.5), (0, 9.4, 2.3), mat="glass")
    s.box((7.7, 2.2, 5.3), (0, -3.5, 0), mat="accent")

    def ball(x, y, z, r, up):
        s.cyl(r * 0.8, r * 0.5, at=(x, y, z - up * r * 0.5), axis="z", segs=10, mat="trim")
        s.ellipsoid((r, r, r), at=(x, y, z), segs=10, rings=6, mat="hull", smooth=60)
        s.torus(r * 1.01, r * 0.12, at=(x, y, z), axis="x", segs=12, rsegs=4, mat="accent")
        for k in (-1, 1):
            s.cyl(r * 0.13, r * 2.0, at=(x + k * r * 0.35, y + r * 1.3, z + up * r * 0.2), segs=6, mat="trim")
        s.hp("turret", (x, y, z), (0, 0, up), r)
    for sx in (1, -1):
        s.beam((sx * 3, -1, 0.5), (sx * 8.5, -1, 1.2), 1.5, mat="trim", bevel=0.2)
        ball(sx * 9.2, -1, 1.8, 2.0, 1)
    ball(0, 2.0, 3.6, 2.0, 1)
    ball(0, -6.0, -3.4, 1.7, -1)
    s.greeble((0, -7, 2.5), (4.0, 6.0), count=8, hmax=0.12)
    nozzle(s, 3.0, -12.5, 0, 1.5, sym=True, length=1.3)
    nav_lights(s, [(0, 14.6, -0.5)], 0.35)
    s.meta["role"] = "corvette"


def _mine_body(s, r, at=(0, 0, 0), horns=8, mat="hull"):
    x, y, z = at
    s.ellipsoid((r, r, r), at=at, segs=8, rings=6, mat=mat, smooth=60)
    s.torus(r * 1.02, r * 0.14, at=at, segs=10, rsegs=4, mat="accent")
    for i in range(horns):
        a = TAU * i / (horns // 2) + (0.4 if i >= horns // 2 else 0)
        el = 0.62 if i < horns // 2 else -0.62
        d = (math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
        s.tube((x + d[0] * r * 0.8, y + d[1] * r * 0.8, z + d[2] * r * 0.8),
               (x + d[0] * r * 1.7, y + d[1] * r * 1.7, z + d[2] * r * 1.7), r * 0.16, r2=r * 0.05, segs=5, mat="trim")


def minelayer(s):
    """Minelayer corvette: a cab and drive block joined by an open stern rack of mines."""
    s.loft([(-2, 6.4, 4.8, 0, 5), (5, 6.0, 4.6, 0, 4.5), (11, 3.8, 3.0, -0.3, 4), (15, 1.8, 1.5, -0.6, 3)],
           segs=12, smooth=40)
    s.box((2.8, 4.0, 1.5), (0, 6.5, 2.3), bevel=0.2, taper=(0.6, 0.6))
    s.box((2.82, 1.4, 0.5), (0, 8.0, 2.4), mat="glass")
    s.box((6.5, 2.0, 4.9), (0, 1.5, 0), mat="accent")
    for sx in (1, -1):
        s.box((2.4, 18, 3.0), (sx * 5.6, -8, 0), bevel=0.3, taper=(0.8, 0.8))
        s.beam((sx * 2.2, -1, -1.4), (sx * 2.2, -17, -1.4), 0.5, mat="trim")
    for y in (-4, -8.4, -12.8):
        _mine_body(s, 1.7, at=(0, y, 0.6), horns=6)
        s.box((0.5, 0.5, 0.5), (0, y, 2.5), mat="glow")
    s.box((9, 1.0, 4.0), (0, -17.2, 0), mat="trim", bevel=0.2)
    s.box((10.5, 3.4, 2.6), (0, -0.6, 0), mat="trim", bevel=0.3)
    s.box((9.4, 1.2, 0.8), (0, -9, -1.6), mat="trim")
    s.hp("mine", (0, -18, 0), (0, -1, 0), 1.5)
    turret(s, 0, 3.5, 2.5, 1.8)
    nozzle(s, 5.6, -17.4, 0, 1.4, sym=True, length=1.3)
    nav_lights(s, [(5.6, -12, 1.8), (-5.6, -12, 1.8)], 0.35)
    s.meta["role"] = "corvette"


def missile_destroyer(s):
    """Missile destroyer: a slim hull stacked with launch cells and canister racks."""
    s.loft([(-70, 18, 15, 0, 6), (-45, 24, 19, 0, 6), (0, 22, 17, 0, 6), (45, 15, 11, -1, 5), (70, 7, 5, -2, 4),
            (80, 2, 1.5, -2.5, 3)], segs=14, smooth=36)
    s.box((24.4, 8, 19.4), (0, -30, 0), mat="accent")
    bridge(s, 0, -40, 9.8, 12, 18, 12)
    # vertical launch cells: three blocks down the back
    for bi, y in enumerate((34, 12, -10)):
        w = 12 - bi * 0.0
        s.box((w, 16, 4.5), (0, y, 10.2), bevel=0.5, mat="hull")
        s.box((w + 0.2, 1.5, 4.6), (0, y - 7, 10.2), mat="accent")
        for ix in range(3):
            for iy in range(4):
                s.box((2.4, 2.4, 0.5), ((ix - 1) * 3.6, y - 5.2 + iy * 3.6, 12.4), mat="trim")
                s.box((1.5, 1.5, 0.3), ((ix - 1) * 3.6, y - 5.2 + iy * 3.6, 12.75), mat="glow")
        s.hp("torpedo", (0, y, 12.8), (0, 0, 1), 5)
    # canister racks angled out from the flanks
    for sx in (1, -1):
        for y in (22, -4):
            s.box((7, 18, 7), (sx * 14.5, y, -1), mat="hull", bevel=0.6, rot=(0, sx * -20, 0))
            for k in range(4):
                s.cyl(1.3, 0.6, at=(sx * (13.2 + (k % 2) * 3.0), y + 9.2, -2.4 + (k // 2) * 3.0), segs=8, mat="glow")
            s.hp("torpedo", (sx * 14.5, y + 9.5, -1), (0, 1, 0), 3)
    turret(s, 0, 56, 6.0, 3.6)
    turret(s, 0, 10, -10.0, 3.6, up=-1)
    s.sym(s.box((6, 36, 8), (13, -44, 0), bevel=1.0, taper=(0.5, 0.7)))
    radiator(s, 16, -54, 0, 16, 14, tilt=-20)
    s.greeble((11.2, 40, 0), (30, 8), face="+x", count=12, hmax=0.12, smax=0.2)
    s.greeble((-11.2, 40, 0), (30, 8), face="-x", count=12, hmax=0.12, smax=0.2)
    nozzle(s, 0, -74, 0, 4.8, length=1.2)
    nozzle(s, 12.5, -64, 0, 3.4, sym=True, length=1.2)
    nav_lights(s, [(0, 80, -2.4), (12.5, -50, 4.5), (-12.5, -50, 4.5), (0, -43, 23)], 1.0)
    s.meta["role"] = "capital"


def mine(s):
    """Proximity mine: a horned ball with a warning band."""
    _mine_body(s, 1.2, horns=10)
    for sz in (1, -1):
        s.box((0.4, 0.4, 0.4), (0, sz * 1.25, 0), mat="glow")
    s.meta["role"] = "structure"


def drone(s):
    """Tender-controlled drone: a gun, an eye and an engine."""
    s.loft([(-2.4, 1.6, 1.2, 0, 4), (0, 2.0, 1.3, 0, 4), (2.2, 1.0, 0.8, 0, 3), (3.2, 0.3, 0.3, 0, 3)], segs=8, smooth=40)
    s.box((2.05, 0.8, 1.35), (0, -0.6, 0), mat="accent")
    s.ellipsoid((0.45, 0.45, 0.45), at=(0, 1.6, 0.55), segs=6, rings=4, mat="glow")
    s.sym(s.box((2.2, 1.6, 0.12), (1.8, -1.0, 0), mat="hull", taper=(0.4, 1.0)))
    s.cyl(0.14, 2.6, at=(0, 2.6, -0.5), segs=5, mat="trim")
    s.hp("gun", (0, 3.9, -0.5), (0, 1, 0), 0.3)
    nozzle(s, 0, -2.6, 0, 0.55, length=1.2)
    s.meta["role"] = "strike"


def bulwark(s):
    """Escort fighter: slab-sided and slow for a fighter, with a point-defence ball on its back."""
    s.loft([(-5, 2.6, 2.0, 0, 5), (-1, 3.2, 2.3, 0, 5), (3, 2.4, 1.8, -0.1, 4), (6, 0.9, 0.8, -0.3, 3)],
           segs=10, smooth=40)
    s.box((1.5, 2.0, 0.7), (0, 2.4, 1.0), mat="glass", bevel=0.15, taper=(0.6, 0.6))
    s.sym(s.box((0.5, 6.5, 2.6), (2.0, -1.0, 0), mat="hull", bevel=0.1, taper=(0.9, 0.7)))
    s.sym(s.box((0.55, 1.2, 2.65), (2.0, -1.5, 0), mat="accent"))
    s.sym(s.box((3.2, 3.4, 0.25), (3.6, -2.4, -0.2), mat="hull", taper=(0.5, 1.0)))
    s.sym(s.cyl(0.16, 3.0, at=(4.6, -0.6, -0.2), segs=5, mat="trim"))
    s.hp("gun", (4.6, 1.0, -0.2), (0, 1, 0), 0.3, sym=True)
    s.cyl(0.8, 0.4, at=(0, -1.6, 1.25), axis="z", segs=8, mat="trim")
    s.ellipsoid((0.8, 0.8, 0.8), at=(0, -1.6, 1.7), segs=8, rings=5, mat="hull", smooth=60)
    for k in (-1, 1):
        s.cyl(0.08, 1.5, at=(k * 0.3, -0.6, 1.8), segs=5, mat="trim")
    s.hp("turret", (0, -1.6, 1.7), (0, 0, 1), 0.8)
    nozzle(s, 1.1, -5.4, 0, 0.75, sym=True, length=1.2)
    s.meta["role"] = "strike"


def _utility_stern(s):
    """Small drive section shared by the field generators: engine block, bridge, tanks."""
    s.loft([(-76, 26, 22, 0, 6), (-56, 32, 26, 0, 6), (-34, 28, 22, 0, 6), (-22, 14, 12, 0, 5)], segs=12, smooth=38)
    s.box((32.4, 6, 26.4), (0, -58, 0), mat="accent")
    bridge(s, 0, -46, 12, 14, 18, 12)
    radiator(s, 15, -62, 0, 14, 18)
    nozzle(s, 7, -78, 0, 6.0, sym=True, length=1.2)
    s.meta["role"] = "support"


def cloak_generator(s):
    """Cloak generator: a dark glass sphere caged in three field rings, pushed by a small drive."""
    _utility_stern(s)
    s.truss((0, -24, 0), (0, 6, 0), 9, bays=3)
    s.ellipsoid((26, 26, 26), at=(0, 36, 0), segs=18, rings=12, mat="special")
    s.ellipsoid((9, 9, 9), at=(0, 36, 0), segs=10, rings=8, mat="glow")
    s.torus(31, 2.2, at=(0, 36, 0), axis="y", segs=28, rsegs=6, mat="hull")
    s.torus(31, 2.2, at=(0, 36, 0), axis="x", segs=28, rsegs=6, mat="hull")
    s.torus(31, 2.2, at=(0, 36, 0), axis="z", segs=28, rsegs=6, mat="special")
    for i in range(6):
        a = TAU * i / 6
        s.box((5, 5, 5), (math.cos(a) * 31, 36, math.sin(a) * 31), mat="accent", bevel=0.6)
    s.hp("special", (0, 36, 0), (0, 1, 0), 30)
    nav_lights(s, [(0, 69, 0)], 1.2)


def gravwell_generator(s):
    """Gravity well generator: a great wheel of mass drivers turning round a burning core."""
    _utility_stern(s)
    s.cyl(5, 70, at=(0, 14, 0), segs=10, mat="trim", bevel=0.4)
    s.torus(40, 4.5, at=(0, 26, 0), segs=30, rsegs=7, mat="hull")
    s.torus(40, 5.0, at=(0, 26, 0), segs=30, rsegs=7, mat="accent", squash=0.3)
    for i in range(6):
        a = TAU * i / 6
        c, sn = math.cos(a), math.sin(a)
        s.beam((c * 5, 26, sn * 5), (c * 37, 26, sn * 37), 2.4, mat="trim", bevel=0.2)
        s.box((11, 14, 11), (c * 40, 26, sn * 40), mat="hull", bevel=1.2)
        s.box((11.3, 3, 11.3), (c * 40, 26, sn * 40), mat="special")
    s.ellipsoid((10, 10, 10), at=(0, 26, 0), segs=12, rings=8, mat="glow")
    s.torus(13, 1.2, at=(0, 26, 0), axis="x", segs=18, rsegs=5, mat="trim")
    s.torus(13, 1.2, at=(0, 26, 0), axis="z", segs=18, rsegs=5, mat="trim")
    s.cyl(3, 4, at=(0, 51, 0), segs=8, mat="glow")
    s.hp("special", (0, 26, 0), (0, 1, 0), 40)


def lance_platform(s):
    """Lance platform: one long beam gun on a raft of capacitors."""
    s.cyl(11, 5, axis="z", segs=12, mat="hull", bevel=0.8)
    s.cyl(12, 1.4, axis="z", segs=12, mat="accent")
    s.cyl(7, 5, at=(0, 0, -5), axis="z", segs=10, mat="trim", r2=9)
    s.cyl(0.5, 10, at=(0, 0, -12), axis="z", segs=5, mat="trim")
    s.box((1.2, 1.2, 1.2), (0, 0, -17.5), mat="glow")
    s.box((9, 16, 6), (0, -2, 5.5), mat="hull", bevel=0.8, taper=(0.8, 0.8))
    s.cyl(2.4, 44, at=(0, 22, 6), segs=10, mat="trim", bevel=0.3)
    for y in (16, 27, 38):
        s.torus(3.8, 0.7, at=(0, y, 6), segs=12, rsegs=4, mat="hull")
        s.torus(3.3, 0.45, at=(0, y + 1.4, 6), segs=12, rsegs=4, mat="glow")
    s.cyl(1.8, 0.8, at=(0, 44.3, 6), segs=8, mat="glow")
    s.hp("beam", (0, 45, 6), (0, 1, 0), 2.4)
    s.hp("turret", (0, 0, 6), (0, 0, 1), 10)
    for sx in (1, -1):
        s.box((5, 14, 5), (sx * 9, -6, 3), mat="special", bevel=0.5)
        s.box((10, 7, 0.3), (sx * 19, -6, 0), mat="special")
        s.beam((sx * 11, -6, 0), (sx * 19, -6, 0), 0.8)
    s.meta["role"] = "structure"


def proximity_sensor(s):
    """Proximity sensor: a small buoy with three long listening prongs."""
    s.ellipsoid((1.1, 1.4, 1.1), segs=10, rings=6, smooth=60)
    s.torus(1.12, 0.12, segs=12, rsegs=4, mat="accent")
    for i in range(3):
        a = TAU * i / 3 + TAU / 4
        c, sn = math.cos(a), math.sin(a)
        s.tube((c * 0.9, 0, sn * 0.9), (c * 4.6, 1.4, sn * 4.6), 0.12, r2=0.04, segs=5, mat="trim")
        s.box((0.3, 0.3, 0.3), (c * 4.6, 1.4, sn * 4.6), mat="glow")
    s.torus(2.6, 0.07, at=(0, 0.6, 0), segs=16, rsegs=3, mat="trim")
    s.ellipsoid((0.5, 0.5, 0.5), at=(0, 1.5, 0), segs=6, rings=4, mat="glow")
    nozzle(s, 0, -2.0, 0, 0.5, length=1.3)
    s.meta["role"] = "support"


SHIPS = {
    "scout": scout, "interceptor": interceptor, "bomber": bomber, "corvette": corvette, "frigate": frigate,
    "destroyer": destroyer, "cruiser": cruiser, "battlecruiser": battlecruiser, "battleship": battleship,
    "dreadnought": dreadnought, "carrier": carrier, "mothership": mothership, "collector": collector,
    "refinery": refinery, "research": research, "repair": repair, "salvager": salvager, "freighter": freighter,
    "constructor": constructor, "probe": probe, "dropship": dropship, "turret_platform": turret_platform,
    "sensor_array": sensor_array,
    "flak_frigate": flak_frigate, "lance_frigate": lance_frigate, "support_frigate": support_frigate,
    "aegis_frigate": aegis_frigate, "gunship": gunship, "minelayer": minelayer,
    "missile_destroyer": missile_destroyer, "mine": mine, "drone": drone, "bulwark": bulwark,
    "cloak_generator": cloak_generator, "gravwell_generator": gravwell_generator,
    "lance_platform": lance_platform, "proximity_sensor": proximity_sensor,
}
