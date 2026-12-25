"""Ephyri (jellyfish) ships: grown, not built. Translucent bells over glowing organs, smooth
pearly mantles, cartilage ribs, team-coloured frills and tentacles that trail and sway.
The shader moves anything with flex weight, so tentacles are modelled at rest."""
import math
from mathutils import Vector
from sdkit import Ship, TAU

PI = math.pi


# ------------------------------------------------------------------ shared bits
def bell(s, y, r, h, at=(0, 0, 0), core=0.45, rim=True, segs=16, rz=1.0, rot=None, tiers=1):
    """Dome with its rim at y and apex at y + h (toward the nose). Returns the parts added."""
    n0 = len(s.parts)
    for t in range(tiers):
        k = 1.0 - t * 0.22
        s.ellipsoid((r * k, h * k, r * rz * k), at=(0, y + h * 0.3 * t, 0), segs=segs, rings=7, mat="bell",
                    y0=0.0, y1=1.0)
        if rim:
            s.torus(r * k * 0.99, r * 0.055, at=(0, y + h * 0.3 * t, 0), segs=segs, rsegs=5, mat="accent",
                    squash=1.6).scale(1, 1, rz)
    if core > 0:
        s.ellipsoid((r * core, h * 0.42, r * core * rz), at=(0, y + h * 0.2, 0), segs=10, rings=6, mat="glow")
        s.ellipsoid((r * core * 0.6, h * 0.9, r * core * 0.6 * rz), at=(0, y - h * 0.1, 0), segs=8, rings=6, mat="trim")
    added = s.parts[n0:]
    for p in added:
        if rot:
            p.rot(*rot)
        p.move(at)
    return added


def tentacles(s, y, ring_r, n, length, r0, at=(0, 0, 0), spread=0.25, wave=0.05, phase=0.0, mat="special",
              tips=True, rz=1.0, droop=0.0, rot=None, taper=0.12, arc=1.0, segs=6):
    """A ring of tapering tentacles trailing toward -Y from a ring at y."""
    n0 = len(s.parts)
    for i in range(n):
        a = TAU * arc * i / n + phase
        cx, cz = math.cos(a) * ring_r, math.sin(a) * ring_r * rz
        pts = []
        for k in range(10):
            t = k / 9
            out = 1 + spread * math.sin(t * PI * 0.85)
            wob = wave * length * math.sin(t * 6.5 + i * 1.7) * t
            pts.append((cx * out - wob * math.sin(a), y - length * t, cz * out + wob * math.cos(a) - droop * length * t * t))
        s.path_tube(pts, r0, r0 * taper, segs=segs, mat=mat, flex=(0.0, 1.0))
        if tips:
            tip = s.ellipsoid((r0 * 0.42, r0 * 0.6, r0 * 0.42), at=pts[-1], segs=6, rings=4, mat="glow")
            tip.flex = [1.0] * len(tip.verts)
    added = s.parts[n0:]
    for p in added:
        if rot:
            p.rot(*rot)
        p.move(at)
    return added


def siphon(s, x, y, z, r, sym=False, direction=(0, -1, 0)):
    """Jet funnel whose mouth is at y. Registers an engine hardpoint."""
    def one(x):
        s.loft([(y + r * 2.2, r * 1.0, r * 1.0), (y + r * 1.0, r * 1.7, r * 1.7), (y, r * 2.1, r * 2.1),
                (y + r * 0.2, r * 1.7, r * 1.7), (y + r * 0.9, r * 0.9, r * 0.9)], segs=10, mat="trim", smooth=180)
        s.cyl(r * 0.7, r * 0.1, at=(0, y + r * 0.75, 0), segs=10, mat="engine")
        for p in s.parts[-2:]:
            p.move((x, 0, z))
        s.hp("engine", (x, y, z), direction, r)
    one(x)
    if sym:
        one(-x)


def orb(s, x, y, z, r, kind="turret", sym=False, up=(0, 0, 1)):
    """Glowing weapon organ in a cartilage socket."""
    def one(x):
        s.torus(r * 0.9, r * 0.3, at=(x, y, z), axis="z" if abs(up[2]) > 0.5 else "x", segs=10, rsegs=5, mat="trim")
        s.ellipsoid((r * 0.75, r * 0.75, r * 0.75), at=(x, y, z), segs=8, rings=6, mat="glow")
        s.hp(kind, (x, y, z), up if x >= 0 else (-up[0], up[1], up[2]), r)
    one(x)
    if sym:
        one(-x)


def ribs(s, ys, widths, heights, z=0.0, thick=0.05):
    for y, w, h in zip(ys, widths, heights):
        s.torus(1.0, thick, at=(0, y, z), segs=18, rsegs=4, mat="trim").scale(w / 2, 1, h / 2).move((0, 0, 0))


def fin(s, pts, thick, plane="xy", at=(0, 0, 0), mat="accent", sym=False, rot=None):
    p = s.plate(pts, thick, plane=plane, at=at, mat=mat, edge=0.25, smooth=70, rot=rot)
    if sym:
        s.sym(p)
    return p


def mantle(s, secs, segs=16, mat="hull"):
    return s.loft(secs, segs=segs, mat=mat, smooth=180)


# ------------------------------------------------------------------ strike craft
def scout(s):
    mantle(s, [(-3.5, 0.5, 0.5), (-2, 1.5, 1.3), (0.5, 1.9, 1.6), (2.5, 1.5, 1.2), (3.6, 0.8, 0.7)], segs=10)
    bell(s, 2.6, 1.0, 2.0, core=0.4, segs=10)
    tentacles(s, -2.5, 0.5, 3, 5.0, 0.22, wave=0.06)
    fin(s, [(0.6, 1.0), (2.6, -1.6), (2.2, -2.4), (0.6, -1.2)], 0.12, at=(0, 0, 0), sym=True)
    s.hp("gun", (0.9, 3.4, 0), (0, 1, 0), 0.3, sym=True)
    siphon(s, 0, -3.6, 0, 0.5)
    s.meta["role"] = "strike"


def interceptor(s):
    # crescent: horns swept forward
    mantle(s, [(-5, 0.6, 0.6), (-3, 2.0, 1.5), (0, 2.4, 1.8), (3, 1.8, 1.3), (5, 0.7, 0.6)], segs=10)
    bell(s, 2.6, 1.2, 2.6, core=0.4, segs=10)
    horn = s.path_tube([(1.2, -2.5, 0), (3.6, -2.0, 0.1), (5.4, 0.5, 0.1), (6.0, 3.4, 0), (5.6, 6.0, -0.1)],
                       0.85, 0.12, segs=7, mat="hull", flex=(0, 0), squash=0.5)
    s.sym(horn)
    f = fin(s, [(1.0, -1.5), (5.2, 0.0), (5.6, 2.6), (3.0, 0.2), (1.0, 0.8)], 0.14, sym=True)
    s.sym(s.ellipsoid((0.3, 0.5, 0.3), at=(5.6, 6.0, -0.1), segs=6, rings=4, mat="glow"))
    s.hp("gun", (5.6, 6.3, -0.1), (0, 1, 0), 0.4, sym=True)
    tentacles(s, -4.4, 0.5, 2, 7.0, 0.25, wave=0.07, rz=0.0)
    siphon(s, 0.9, -5.2, 0, 0.55, sym=True)
    s.meta["role"] = "strike"


def bomber(s):
    # manta: broad flat body, tail whip, spore sacs under the wings
    mantle(s, [{"y": -7, "w": 1.5, "h": 1.0}, {"y": -4, "w": 5, "h": 2.2}, {"y": 0, "w": 7, "h": 2.8},
               {"y": 4, "w": 5, "h": 2.2}, {"y": 7.5, "w": 1.8, "h": 1.0}], segs=12)
    w = s.plate([(2.0, 5.0), (9.5, -1.0), (10.5, -4.0), (7.0, -3.4), (2.0, -5.0)], 0.5, at=(0, 0, 0), mat="hull",
                edge=0.15, smooth=70)
    s.sym(w)
    fin(s, [(6.0, 0.2), (10.0, -2.0), (10.4, -3.8), (7.2, -3.0)], 0.56, mat="accent", sym=True)
    bell(s, 3.5, 1.6, 2.8, core=0.4, segs=10, at=(0, 0, 0.9))
    for sx in (1, -1):
        s.ellipsoid((1.0, 1.8, 0.9), at=(sx * 4.2, 0.5, -1.3), segs=8, rings=6, mat="glow")
        s.torus(1.0, 0.18, at=(sx * 4.2, 0.5, -1.3), segs=10, rsegs=4, mat="trim")
    s.hp("torpedo", (4.2, 2.4, -1.3), (0, 1, 0), 0.8, sym=True)
    tentacles(s, -6.5, 0.4, 1, 12.0, 0.4, wave=0.05, rz=0.0)
    orb(s, 0, -3.0, 1.5, 0.7)
    siphon(s, 1.6, -7.4, 0, 0.7, sym=True)
    s.meta["role"] = "strike"


# ------------------------------------------------------------------ corvette / frigate
def corvette(s):
    # squid: pointed mantle, nose fins, arms trailing
    mantle(s, [(-10, 3.0, 3.0), (-4, 5.6, 5.0), (4, 5.0, 4.4), (11, 2.8, 2.4), (16, 0.4, 0.4)], segs=14)
    fin(s, [(0.8, 14.5), (6.5, 7.0), (5.5, 3.0), (0.8, 5.0)], 0.4, sym=True)
    ribs(s, (-6, 0, 6), (5.4, 5.6, 4.6), (4.8, 5.0, 4.0), thick=0.06)
    bell(s, -2, 2.0, 2.4, at=(0, 0, 2.2), core=0.45, segs=10, rot=(60, 0, 0))
    orb(s, 2.9, 3.0, 0, 0.9, sym=True, up=(1, 0, 0))
    orb(s, 0, -5.0, -2.6, 1.0, up=(0, 0, -1))
    tentacles(s, -10.5, 1.6, 6, 13.0, 0.55, spread=0.5, wave=0.05)
    s.hp("gun", (0, 16, 0), (0, 1, 0), 0.8)
    siphon(s, 0, -11.5, 0, 1.3)
    siphon(s, 2.6, -9.0, 0, 0.9, sym=True)
    s.meta["role"] = "corvette"


def frigate(s):
    # a bell-headed hunter: ribbed mantle, brood pods, five long tentacles
    mantle(s, [(-36, 5, 5), (-26, 12, 11), (-8, 15, 13), (10, 13, 12), (24, 10, 9), (30, 6, 6)], segs=16)
    bell(s, 20, 10, 20, core=0.42, tiers=2)
    ribs(s, (-26, -14, -2, 10), (12.4, 14.6, 15, 13.4), (11.4, 13, 13, 12.2), thick=0.05)
    for sx in (1, -1):
        s.ellipsoid((4.0, 11, 4.0), at=(sx * 9.5, -10, 0), segs=10, rings=8, mat="hull")
        s.ellipsoid((2.2, 6, 2.2), at=(sx * 11.5, -10, 0), segs=8, rings=6, mat="glow")
    fin(s, [(-30, 5), (-8, 6.4), (-16, 16), (-30, 13)], 0.8, plane="yz")
    fin(s, [(-30, -5), (-8, -6.4), (-16, -13), (-28, -11)], 0.8, plane="yz")
    orb(s, 0, 4, 6.8, 1.8)
    orb(s, 0, -16, -6.6, 1.8, up=(0, 0, -1))
    orb(s, 7.0, 12, 0, 1.5, sym=True, up=(1, 0, 0))
    tentacles(s, -34, 3.5, 5, 40.0, 1.3, spread=0.6, wave=0.04)
    tentacles(s, 20.5, 9.0, 10, 16.0, 0.45, spread=0.1, wave=0.05, tips=False)
    siphon(s, 0, -39, 0, 3.0)
    siphon(s, 8.5, -24, 0, 2.2, sym=True)
    s.hp("dock", (0, -5, -8), (0, 0, -1), 5)
    s.meta["role"] = "frigate"


# ------------------------------------------------------------------ capital ships
def destroyer(s):
    # lionfish: slim body under fans of long spines
    mantle(s, [(-70, 6, 7), (-50, 16, 18), (-10, 20, 22), (30, 16, 18), (60, 9, 10), (80, 2, 2)], segs=16)
    bell(s, 44, 10, 26, core=0.4, tiers=2, rz=1.1)
    ribs(s, (-50, -30, -10, 10, 30), (16.4, 19, 20.4, 19, 16.4), (18.4, 21, 22.4, 21, 18.4), thick=0.04)
    for i in range(7):
        y = 40 - i * 15
        L = 34 - abs(i - 3) * 4
        for sz in (1, -1):
            sp = s.path_tube([(0, y, sz * 9), (0, y - 6, sz * (9 + L * 0.6)), (0, y - 16, sz * (9 + L))], 1.1, 0.15,
                             segs=5, mat="trim", flex=(0, 0.25))
        fin(s, [(y + 3, 9), (y - 5, 9 + L * 0.6), (y - 20, 9 + L * 0.95), (y - 12, 9)], 0.3, plane="yz", mat="accent")
        fin(s, [(y + 3, -9), (y - 12, -9), (y - 20, -(9 + L * 0.8)), (y - 5, -(9 + L * 0.5))], 0.3, plane="yz", mat="accent")
    w = s.plate([(8, 30), (40, -10), (46, -40), (26, -30), (8, -30)], 1.6, mat="hull", edge=0.15, smooth=70)
    s.sym(w)
    fin(s, [(24, 6), (40, -12), (45, -38), (30, -28)], 1.8, mat="accent", sym=True)
    for y in (24, 0, -24):
        orb(s, 9.5, y, 4, 2.4, sym=True, up=(1, 0, 0))
    orb(s, 0, 70, 0, 3.0, kind="beam", up=(0, 1, 0))
    tentacles(s, -66, 4, 6, 60.0, 1.6, spread=0.5, wave=0.035)
    siphon(s, 0, -74, 0, 4.4)
    siphon(s, 9, -56, 0, 3.0, sym=True)
    s.hp("bay", (0, -20, -12), (0, 0, -1), 6)
    s.meta["role"] = "capital"


def cruiser(s):
    # great manta with twin bells
    mantle(s, [{"y": -110, "w": 10, "h": 8}, {"y": -70, "w": 40, "h": 22}, {"y": -10, "w": 56, "h": 30},
               {"y": 60, "w": 44, "h": 24}, {"y": 105, "w": 22, "h": 12}, {"y": 122, "w": 4, "h": 3}], segs=18)
    w = s.plate([(18, 90), (60, 60), (120, -20), (132, -70), (96, -62), (60, -80), (18, -90)], 7, mat="hull",
                edge=0.12, smooth=80)
    s.sym(w)
    fin(s, [(70, 40), (118, -18), (130, -68), (98, -58), (76, -30)], 7.6, mat="accent", sym=True)
    for sx in (1, -1):
        bell(s, 30, 15, 30, at=(sx * 26, 30, 8), core=0.42, tiers=2)
        tentacles(s, 0, 10, 6, 70, 1.5, at=(sx * 26, 58, 6), spread=0.2, wave=0.04, tips=False)
    ribs(s, (-70, -40, -10, 20, 50), (40.4, 50, 56.4, 54, 47), (22.4, 27, 30.4, 29, 26), thick=0.035)
    horn = s.path_tube([(20, 96, 0), (30, 120, -2), (34, 150, -6), (30, 176, -10)], 6, 0.8, segs=8, mat="trim", flex=(0, 0))
    s.sym(horn)
    for y in (60, 20, -30):
        orb(s, 0, y, 16 - abs(y - 20) * 0.04, 4.0)
        orb(s, 0, y, -(15 - abs(y - 20) * 0.04), 3.6, up=(0, 0, -1))
    orb(s, 80, -10, 3.5, 3.4, sym=True)
    orb(s, 50, 30, 4, 3.4, sym=True)
    orb(s, 0, 120, 0, 4.0, kind="beam", up=(0, 1, 0))
    tentacles(s, -104, 4, 3, 120, 3.0, spread=0.3, wave=0.03, rz=0.3)
    siphon(s, 0, -116, 0, 6.0)
    siphon(s, 24, -92, 0, 5.0, sym=True)
    siphon(s, 70, -80, 0, 3.6, sym=True)
    s.hp("bay", (0, -20, -17), (0, 0, -1), 9)
    s.meta["role"] = "capital"


def battlecruiser(s):
    # colossal squid: long mantle, broad fins, eight clubbed arms
    mantle(s, [(-110, 24, 24), (-70, 44, 42), (0, 50, 46), (70, 40, 36), (130, 20, 18), (164, 2, 2)], segs=20)
    fin(s, [(6, 160), (64, 96), (70, 40), (20, 30), (6, 60)], 4, sym=True, mat="hull")
    fin(s, [(30, 120), (62, 94), (67, 44), (40, 40)], 4.6, sym=True)
    ribs(s, (-90, -60, -30, 0, 30, 60, 90), (36, 46, 49, 50.4, 48, 43, 34), (35, 44, 46, 46.4, 44, 39, 31), thick=0.03)
    bell(s, -20, 16, 20, at=(0, 10, 18), core=0.45, tiers=2, rot=(55, 0, 0))
    s.sym(s.ellipsoid((7, 9, 7), at=(23, 100, 0), segs=10, rings=6, mat="glow"))
    s.sym(s.torus(7.4, 2.0, at=(23.5, 100, 0), axis="x", segs=14, rsegs=5, mat="trim"))
    for y in (80, 40, 0, -40):
        orb(s, 24 - abs(y - 20) * 0.05, y, 8, 4.4, sym=True, up=(1, 0, 0.4))
    for y in (60, 10, -50):
        orb(s, 0, y, -23, 4.6, up=(0, 0, -1))
    orb(s, 0, 60, 21, 4.6)
    orb(s, 0, 164, 0, 5.0, kind="beam", up=(0, 1, 0))
    tentacles(s, -108, 9, 8, 120.0, 3.6, spread=0.9, wave=0.03, taper=0.3)
    tentacles(s, -108, 4, 2, 170.0, 2.6, spread=1.6, wave=0.02, taper=0.6, rz=0.0)
    siphon(s, 0, -118, 0, 8.0)
    siphon(s, 20, -92, 12, 5.5, sym=True)
    siphon(s, 20, -92, -12, 5.5, sym=True)
    s.hp("bay", (0, -30, -24), (0, 0, -1), 12)
    s.meta["role"] = "capital"


def battleship(s):
    # nautilus: a coiled shell behind a hooded head
    n = 15
    for i in range(n):
        t = i / (n - 1)
        ang = -2.6 * PI * (1 - t) + PI * 0.5
        rad = 12 + 118 * t ** 1.5
        r = 14 + 62 * t ** 1.25
        y = -30 + math.cos(ang) * rad * 0.95
        z = 10 + math.sin(ang) * rad * 0.8
        s.ellipsoid((r * 0.78, r, r), at=(0, y, z), segs=16, rings=10, mat="hull" if i % 2 else "trim")
        if i > 5 and i % 2 == 0:
            s.torus(r * 1.0, r * 0.05, at=(0, y, z), axis="x", segs=20, rsegs=4, mat="accent").scale(0.8, 1, 1)
    # head and hood
    mantle(s, [(60, 80, 90), (120, 70, 70), (170, 44, 40), (200, 14, 12)], segs=18).move((0, 0, -30))
    bell(s, 110, 34, 60, at=(0, 0, 12), core=0.4, tiers=2)
    s.sym(s.ellipsoid((8, 12, 12), at=(34, 150, -24), segs=10, rings=6, mat="glow"))
    for y in (150, 110, 70):
        orb(s, 36, y, -40, 5.0, sym=True, up=(1, 0, -0.2))
    for i in range(4):
        orb(s, 0, -80 + i * 50, 92 - abs(i - 1.5) * 16, 6.0)
        orb(s, 50, -70 + i * 44, 40, 5.0, sym=True, up=(1, 0, 0.3))
    orb(s, 0, 200, -30, 6.0, kind="beam", up=(0, 1, 0))
    tentacles(s, 190, 14, 10, 90, 3.0, at=(0, 0, -44), spread=0.6, wave=0.04, droop=0.25)
    tentacles(s, -110, 10, 6, 110, 3.4, at=(0, 0, -50), spread=0.5, wave=0.03)
    siphon(s, 0, -150, -40, 11.0)
    siphon(s, 30, -140, -20, 8.0, sym=True)
    siphon(s, 26, -100, -66, 7.0, sym=True)
    s.hp("bay", (0, 60, -78), (0, 0, -1), 16)
    s.meta["role"] = "capital"


def dreadnought(s):
    # leviathan: overlapping shell plates down a long back, fin rows, a beard of tentacles
    mantle(s, [(-260, 20, 20), (-200, 70, 60), (-80, 100, 84), (60, 96, 80), (180, 70, 60), (260, 34, 30),
               (300, 6, 6)], segs=22)
    for i in range(9):
        y = 210 - i * 52
        w = 96 - abs(i - 3.5) * 9
        s.loft([{"y": y - 42, "w": w * 1.12, "h": w * 0.6, "belly": 0.15}, {"y": y - 10, "w": w * 1.06, "h": w * 0.58, "belly": 0.15},
                {"y": y + 14, "w": w * 0.7, "h": w * 0.36, "belly": 0.2}], segs=18, mat="trim" if i % 2 else "hull",
               smooth=180).move((0, 0, 22))
        s.box((w * 1.0, 5, 3), (0, y - 40, 22 + w * 0.3), mat="accent", bevel=0.8)
        for sx in (1, -1):
            fin(s, [(sx * w * 0.5, y), (sx * (w * 0.5 + 60), y - 50), (sx * (w * 0.5 + 54), y - 76), (sx * w * 0.5, y - 34)][::sx],
                3.0, at=(0, 0, -10))
        if i % 2 == 0:
            orb(s, w * 0.36, y - 14, 22 + w * 0.26, 6.0, sym=True)
    bell(s, 196, 30, 70, at=(0, 0, 4), core=0.4, tiers=3)
    for y in (140, 40, -60, -160):
        orb(s, 0, y, -44 + abs(y) * 0.06, 7.0, up=(0, 0, -1))
        orb(s, 52 - abs(y) * 0.06, y, -8, 5.6, sym=True, up=(1, 0, -0.3))
    orb(s, 0, 300, 0, 9.0, kind="beam", up=(0, 1, 0))
    tentacles(s, 230, 18, 12, 110, 3.2, at=(0, 0, -16), spread=0.5, wave=0.04, droop=0.3, arc=0.5, phase=PI)
    tentacles(s, -250, 8, 7, 200, 5.0, spread=0.8, wave=0.025)
    siphon(s, 0, -272, 0, 15.0)
    siphon(s, 32, -236, 0, 10.0, sym=True)
    siphon(s, 0, -236, -30, 9.0)
    siphon(s, 60, -180, -10, 8.0, sym=True)
    s.hp("bay", (0, 0, -46), (0, 0, -1), 20)
    s.hp("bay", (40, -120, -36), (0, 0, -1), 12, sym=True)
    s.meta["role"] = "capital"


def carrier(s):
    # man o' war: a gas float under a tall crest, brood pods along the flanks, a curtain of tentacles
    s.loft([{"y": -230, "w": 30, "h": 30}, {"y": -160, "w": 110, "h": 100}, {"y": -20, "w": 140, "h": 120},
            {"y": 130, "w": 110, "h": 96}, {"y": 220, "w": 50, "h": 44}, {"y": 256, "w": 6, "h": 6}],
           segs=22, mat="bell", smooth=180).move((0, 0, 30))
    mantle(s, [{"y": -220, "w": 30, "h": 20}, {"y": -150, "w": 90, "h": 50}, {"y": 0, "w": 110, "h": 60},
               {"y": 140, "w": 86, "h": 46}, {"y": 230, "w": 30, "h": 18}], segs=20).move((0, 0, -22))
    s.ellipsoid((28, 120, 30), at=(0, 0, 30), segs=14, rings=12, mat="glow")
    crest = [(-200, 80), (-150, 150), (-40, 190), (80, 170), (170, 120), (220, 60), (120, 84), (-60, 96)]
    fin(s, crest, 5, plane="yz")
    for i in range(8):
        y = 190 - i * 54
        s.path_tube([(0, y, 84 - abs(i - 3.5) * 6), (0, y - 8, 140 - abs(i - 3.5) * 14)], 2.4, 0.8, segs=5, mat="trim", flex=(0, 0))
    for i in range(5):
        y = 150 - i * 70
        for sx in (1, -1):
            s.ellipsoid((20, 28, 20), at=(sx * 62, y, -34), segs=12, rings=8, mat="hull")
            s.torus(15, 3, at=(sx * 76, y, -34), axis="x", segs=14, rsegs=5, mat="trim")
            s.ellipsoid((3, 12, 12), at=(sx * 77, y, -34), segs=10, rings=6, mat="glow")
            s.hp("bay", (sx * 80, y, -34), (sx, 0, 0), 14)
    for y in (180, 60, -60, -170):
        orb(s, 40, y, 8, 6.0, sym=True, up=(1, 0, 0.5))
        orb(s, 0, y, -54 + abs(y) * 0.06, 6.0, up=(0, 0, -1))
    for row, (rx, n, L) in enumerate(((40, 9, 150), (20, 7, 220), (0, 5, 280))):
        for i in range(n):
            y = 180 - i * (360 / max(n - 1, 1))
            for sx in ((1, -1) if rx else (1,)):
                pts = [(sx * rx, y - L * 0.25 * t * t, -50 - L * t + math.sin(t * 6 + i) * L * 0.03) for t in [k / 9 for k in range(10)]]
                s.path_tube(pts, 2.6 - row * 0.4, 0.3, segs=6, mat="special", flex=(0, 1))
    siphon(s, 0, -236, -22, 13.0)
    siphon(s, 30, -210, -24, 9.0, sym=True)
    siphon(s, 46, -180, 20, 8.0, sym=True)
    s.meta["role"] = "capital"


def mothership(s):
    """The Ephyri world-bell: a tall jellyfish. Three tiered bells over a glowing heart, ruffled oral
    arms, a skirt of long tentacles and brood pods round the rim. Up is +Z, the bow is +Y."""
    up = (90, 0, 0)  # parts are modelled along Y then stood upright
    n0 = len(s.parts)
    # bells
    for t, (r, h, y) in enumerate(((300, 230, 0), (230, 200, 90), (150, 170, 190))):
        s.ellipsoid((r, h, r), at=(0, y, 0), segs=28, rings=10, mat="bell", y0=0.0, y1=1.0)
        s.torus(r * 0.99, 14 - t * 3, at=(0, y, 0), segs=28, rsegs=6, mat="accent", squash=1.5)
        # scalloped frill under each rim
        for i in range(28):
            a = TAU * i / 28
            s.ellipsoid((r * 0.1, 22 - t * 4, r * 0.05), at=(math.cos(a) * r * 0.97, y - 14, math.sin(a) * r * 0.97),
                        segs=6, rings=4, mat="accent")
    # ribs over the main bell
    for i in range(14):
        a = TAU * i / 14
        pts = []
        for k in range(8):
            t = k / 7
            ang = t * PI * 0.47
            pts.append((math.cos(a) * 302 * math.cos(ang), 232 * math.sin(ang), math.sin(a) * 302 * math.cos(ang)))
        s.path_tube(pts, 9, 4, segs=5, mat="trim", flex=(0, 0))
    # heart and inner organs
    s.ellipsoid((120, 150, 120), at=(0, 70, 0), segs=18, rings=12, mat="glow")
    s.ellipsoid((170, 60, 170), at=(0, -10, 0), segs=20, rings=8, mat="hull")
    s.torus(150, 30, at=(0, -40, 0), segs=24, rsegs=8, mat="trim")
    for i in range(6):
        a = TAU * i / 6 + 0.3
        s.ellipsoid((34, 60, 34), at=(math.cos(a) * 190, 50, math.sin(a) * 190), segs=10, rings=8, mat="glow")
    # crown at the apex
    s.ellipsoid((60, 50, 60), at=(0, 350, 0), segs=14, rings=8, mat="hull")
    s.cyl(8, 120, at=(0, 430, 0), segs=6, mat="trim", r2=2)
    s.ellipsoid((14, 14, 14), at=(0, 494, 0), segs=8, rings=6, mat="glow")
    # brood pods and guns round the rim
    for i in range(8):
        a = TAU * i / 8 + TAU / 16
        px, pz = math.cos(a) * 250, math.sin(a) * 250
        s.ellipsoid((40, 54, 40), at=(px, -30, pz), segs=12, rings=8, mat="hull")
        s.ellipsoid((18, 26, 18), at=(math.cos(a) * 280, -30, math.sin(a) * 280), segs=8, rings=6, mat="glow")
    for p in s.parts[n0:]:
        p.rot(*up)
    n1 = len(s.parts)
    # oral arms: thick ruffled ribbons hanging from the heart
    for i in range(5):
        a = TAU * i / 5
        pts = []
        for k in range(14):
            t = k / 13
            rr = 60 + 50 * math.sin(t * PI) + 20 * math.sin(t * 9 + i)
            pts.append((math.cos(a + t * 1.2) * rr, math.sin(a + t * 1.2) * rr, -40 - 560 * t))
        s.path_tube(pts, 46, 10, segs=8, mat="accent", flex=(0, 0.6), squash=0.35)
    # long tentacles from the main rim
    for i in range(18):
        a = TAU * i / 18 + 0.1
        L = 620 + 160 * math.sin(i * 2.3)
        pts = []
        for k in range(12):
            t = k / 11
            rr = 296 * (1 + 0.12 * math.sin(t * PI)) - 60 * t
            wob = 26 * math.sin(t * 7 + i * 1.9) * t
            pts.append((math.cos(a) * rr - math.sin(a) * wob, math.sin(a) * rr + math.cos(a) * wob, -10 - L * t))
        s.path_tube(pts, 11, 1.6, segs=6, mat="special", flex=(0, 1))
        tip = s.ellipsoid((6, 6, 9), at=pts[-1], segs=6, rings=4, mat="glow")
        tip.flex = [1.0] * len(tip.verts)
    # short inner fringe
    for i in range(24):
        a = TAU * i / 24
        pts = [(math.cos(a) * 200, math.sin(a) * 200, -20 - 180 * t + 0) for t in (0, 0.3, 0.6, 1.0)]
        s.path_tube(pts, 6, 1.0, segs=5, mat="special", flex=(0, 1))
    # hardpoints
    for i in range(8):
        a = TAU * i / 8 + TAU / 16
        s.hp("bay", (math.cos(a) * 300, math.sin(a) * 300, -30), (math.cos(a), math.sin(a), 0), 40)
    for i in range(12):
        a = TAU * i / 12
        orb(s, 0, 0, 0, 14)
        for p in s.parts[-2:]:
            p.move((math.cos(a) * 262, math.sin(a) * 262, 120))
        s.hard[-1]["pos"] = Vector((math.cos(a) * 262, math.sin(a) * 262, 120))
    for i in range(6):
        a = TAU * i / 6
        s.hp("turret", (math.cos(a) * 150, math.sin(a) * 150, 300), (0, 0, 1), 12)
    s.hp("beam", (0, 0, 500), (0, 0, 1), 14)
    s.hp("dock", (0, 0, -120), (0, 0, -1), 60)
    # jets: a ring of siphons under the bell, pointing aft
    for x, z in ((-110, -50), (110, -50), (0, -70), (-60, 20), (60, 20)):
        siphon(s, x, -300, z, 26.0)
    s.meta["role"] = "mothership"
    s.meta["tall"] = True


# ------------------------------------------------------------------ support ships
def collector(s):
    # filter feeder: a cupped mouth of short arms forward, a see-through crop behind
    mantle(s, [(-16, 6, 6), (-6, 14, 13), (8, 13, 12), (16, 9, 9)], segs=14)
    s.ellipsoid((11, 16, 11), at=(0, -12, 0), segs=14, rings=10, mat="bell")
    s.ellipsoid((6, 10, 6), at=(0, -12, 0), segs=10, rings=8, mat="glow")
    ribs(s, (-22, -12, -2), (16, 22.4, 18), (16, 22.4, 18), thick=0.04)
    for i in range(7):
        a = TAU * i / 7
        s.path_tube([(math.cos(a) * 4.5, 15, math.sin(a) * 4.5), (math.cos(a) * 8, 22, math.sin(a) * 8),
                     (math.cos(a) * 6, 30, math.sin(a) * 6)], 1.3, 0.3, segs=6, mat="accent", flex=(0, 0.3))
    s.ellipsoid((2.4, 2.4, 2.4), at=(0, 18, 0), segs=8, rings=6, mat="glow")
    s.hp("mine", (0, 21, 0), (0, 1, 0), 2.4)
    s.hp("dock", (0, -6, -8), (0, 0, -1), 6)
    tentacles(s, -26, 2, 4, 14, 0.6, wave=0.05)
    siphon(s, 0, -29, 0, 3.0)
    siphon(s, 7, -20, 0, 1.8, sym=True)
    s.meta["role"] = "support"


def refinery(s):
    # reef: barrel sponges and sacs round a trunk
    mantle(s, [(-100, 16, 16), (-60, 40, 36), (20, 44, 40), (80, 30, 28), (108, 8, 8)], segs=18)
    for i in range(7):
        a = TAU * i / 7
        for j, y in enumerate((-40, 20)):
            r = 13 - j * 2
            px, pz = math.cos(a + j * 0.45) * 34, math.sin(a + j * 0.45) * 30
            s.loft([(y - 26, r * 1.2, r * 1.2), (y, r * 2.0, r * 2.0), (y + 22, r * 2.3, r * 2.3), (y + 20, r * 1.7, r * 1.7),
                    (y + 4, r * 1.0, r * 1.0)], segs=10, mat="hull", smooth=180).move((px, 0, pz))
            s.ellipsoid((r * 0.7, 3, r * 0.7), at=(px, y + 8, pz), segs=8, rings=4, mat="glow")
    bell(s, 70, 16, 34, core=0.45, tiers=2)
    for sx in (1, -1):
        s.path_tube([(sx * 20, 10, -18), (sx * 50, 16, -40), (sx * 80, 20, -46)], 5, 3, segs=7, mat="trim", flex=(0, 0))
        s.ellipsoid((16, 22, 8), at=(sx * 84, 20, -48), segs=12, rings=8, mat="hull")
        s.ellipsoid((9, 14, 3), at=(sx * 84, 20, -55), segs=10, rings=6, mat="glow")
        s.hp("dock", (sx * 84, 20, -60), (0, 0, -1), 10)
    orb(s, 0, 60, 18, 3.4)
    orb(s, 0, -80, -15, 3.4, up=(0, 0, -1))
    tentacles(s, -98, 5, 6, 60, 2.0, spread=0.6, wave=0.04)
    siphon(s, 0, -106, 0, 7.0)
    siphon(s, 14, -90, 0, 4.4, sym=True)
    s.meta["role"] = "support"


def research(s):
    # sea star: a bright core with five sensing arms
    s.ellipsoid((24, 40, 24), segs=16, rings=12, mat="hull")
    bell(s, 20, 22, 40, core=0.5, tiers=2)
    for i in range(5):
        a = TAU * i / 5 + PI / 2
        pts = []
        for k in range(8):
            t = k / 7
            pts.append((math.cos(a) * (18 + 80 * t), -10 + 26 * math.sin(t * PI) - 10 * t, math.sin(a) * (18 + 80 * t)))
        s.path_tube(pts, 9, 1.6, segs=8, mat="hull", flex=(0, 0.2), squash=0.5)
        s.path_tube([(p[0], p[1] + 1.6, p[2]) for p in pts], 3.2, 0.6, segs=5, mat="accent", flex=(0, 0.2), squash=0.5)
        tip = pts[-1]
        s.ellipsoid((4, 4, 4), at=tip, segs=8, rings=6, mat="glow")
    s.torus(40, 2.4, at=(0, 0, 0), segs=28, rsegs=5, mat="trim")
    for i in range(10):
        a = TAU * i / 10
        s.path_tube([(math.cos(a) * 12, 56, math.sin(a) * 12), (math.cos(a) * 20, 80, math.sin(a) * 20),
                     (math.cos(a) * 16, 104, math.sin(a) * 16)], 1.0, 0.2, segs=5, mat="special", flex=(0, 0.5))
    tentacles(s, -36, 6, 5, 50, 1.6, wave=0.04)
    siphon(s, 0, -44, 0, 6.0)
    s.hp("dock", (0, -10, -26), (0, 0, -1), 8)
    s.meta["role"] = "support"


def repair(s):
    # mender: a small bell with four working arms reaching forward
    mantle(s, [(-28, 6, 6), (-14, 16, 14), (6, 17, 15), (20, 11, 10)], segs=14)
    bell(s, 14, 9, 16, core=0.45, tiers=2)
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1))):
        pts = [(sx * 7, 4, sz * 6), (sx * 15, 16, sz * 11), (sx * 13, 32, sz * 8), (sx * 8, 40, sz * 5)]
        s.path_tube(pts, 1.8, 0.7, segs=6, mat="accent", flex=(0, 0.15))
        s.ellipsoid((1.3, 1.3, 1.3), at=pts[-1], segs=6, rings=4, mat="glow")
        if sz > 0:
            s.hp("repair", pts[-1], (0, 1, 0), 1.6)
    ribs(s, (-14, -2, 10), (16.4, 17.4, 15), (14.4, 15.4, 13.4), thick=0.05)
    s.sym(s.ellipsoid((4, 9, 4), at=(9, -12, 0), segs=8, rings=6, mat="glow"))
    tentacles(s, -26, 2.4, 4, 22, 0.8, wave=0.05)
    s.hp("dock", (0, 0, -8), (0, 0, -1), 6)
    siphon(s, 0, -31, 0, 3.2)
    siphon(s, 7, -22, 0, 2.0, sym=True)
    s.meta["role"] = "support"


def salvager(s):
    # octopus: a bulb head and six grasping arms
    s.ellipsoid((7, 10, 7.5), at=(0, -6, 0), segs=14, rings=10, mat="hull")
    s.sym(s.ellipsoid((1.6, 1.6, 1.6), at=(4.6, 0, 3.4), segs=8, rings=6, mat="glow"))
    ribs(s, (-8, -2), (14, 12.4), (15, 13.4), thick=0.05)
    for i in range(6):
        a = TAU * i / 6 + PI / 6
        pts = [(math.cos(a) * 3, 2, math.sin(a) * 3), (math.cos(a) * 9, 10, math.sin(a) * 9),
               (math.cos(a) * 10, 19, math.sin(a) * 10), (math.cos(a) * 5, 26, math.sin(a) * 5),
               (math.cos(a) * 2.4, 23, math.sin(a) * 2.4)]
        s.path_tube(pts, 1.7, 0.4, segs=6, mat="accent", flex=(0, 0.2))
    s.ellipsoid((1.8, 1.8, 1.8), at=(0, 6, 0), segs=8, rings=6, mat="glow")
    s.hp("tractor", (0, 9, 0), (0, 1, 0), 2.0)
    siphon(s, 0, -17, 0, 2.8)
    siphon(s, 4.4, -13, 0, 1.6, sym=True)
    s.meta["role"] = "support"


def freighter(s):
    # siphonophore: a chain of cargo sacs on one stem
    s.path_tube([(0, -100, 0), (0, -40, 3), (0, 30, -2), (0, 96, 0)], 6, 5, segs=8, mat="trim", flex=(0, 0))
    for i in range(6):
        y = -70 + i * 28
        for j in range(3):
            a = TAU * j / 3 + i * 0.5
            px, pz = math.cos(a) * 17, math.sin(a) * 17
            s.ellipsoid((13, 15, 13), at=(px, y, pz), segs=12, rings=8, mat="bell")
            s.ellipsoid((7, 8, 7), at=(px, y, pz), segs=8, rings=6, mat="glow" if (i + j) % 2 else "accent")
    mantle(s, [(84, 16, 16), (98, 24, 22), (112, 16, 14), (120, 3, 3)], segs=14)
    bell(s, 104, 10, 16, core=0.4)
    orb(s, 0, 96, -12, 2.6, up=(0, 0, -1))
    tentacles(s, -98, 3, 5, 50, 1.6, wave=0.04)
    siphon(s, 0, -106, 0, 6.0)
    s.hp("dock", (0, 0, -32), (0, 0, -1), 10)
    s.meta["role"] = "support"


def constructor(s):
    # weaver: a ring mouth that spins hulls, four spinneret arms
    mantle(s, [(-76, 10, 10), (-50, 30, 28), (-20, 32, 30), (0, 20, 18)], segs=16)
    bell(s, -16, 14, 20, core=0.45)
    s.torus(40, 5, at=(0, 60, 0), segs=28, rsegs=7, mat="hull")
    s.torus(40, 5.6, at=(0, 60, 0), segs=28, rsegs=7, mat="accent", squash=0.3)
    for i in range(4):
        a = TAU * i / 4 + PI / 4
        s.path_tube([(math.cos(a) * 12, -6, math.sin(a) * 12), (math.cos(a) * 34, 24, math.sin(a) * 34),
                     (math.cos(a) * 40, 60, math.sin(a) * 40)], 4.2, 3.0, segs=7, mat="trim", flex=(0, 0))
        s.path_tube([(math.cos(a) * 40, 60, math.sin(a) * 40), (math.cos(a) * 30, 78, math.sin(a) * 30),
                     (math.cos(a) * 14, 84, math.sin(a) * 14)], 2.4, 0.6, segs=6, mat="accent", flex=(0, 0.2))
        s.ellipsoid((2.2, 2.2, 2.2), at=(math.cos(a) * 14, 84, math.sin(a) * 14), segs=6, rings=4, mat="glow")
    s.hp("build", (0, 60, 0), (0, 1, 0), 30)
    s.sym(s.ellipsoid((6, 16, 6), at=(17, -44, 0), segs=10, rings=8, mat="glow"))
    tentacles(s, -72, 3.4, 5, 40, 1.4, wave=0.04)
    siphon(s, 0, -80, 0, 6.0)
    siphon(s, 12, -64, 0, 3.6, sym=True)
    s.meta["role"] = "support"


def probe(s):
    s.ellipsoid((1.2, 1.5, 1.2), segs=10, rings=8, mat="bell")
    s.ellipsoid((0.6, 0.8, 0.6), segs=8, rings=6, mat="glow")
    s.torus(1.2, 0.1, segs=12, rsegs=4, mat="accent")
    tentacles(s, -1.2, 0.5, 3, 3.5, 0.12, wave=0.08)
    s.hp("engine", (0, -1.5, 0), (0, -1, 0), 0.4)
    s.cyl(0.4, 0.1, at=(0, -1.45, 0), segs=8, mat="engine")
    s.meta["role"] = "support"


def dropship(s):
    # horseshoe crab: domed shell, tail spike
    s.loft([{"y": -14, "w": 16, "h": 9, "belly": 0.25}, {"y": -4, "w": 24, "h": 13, "belly": 0.25},
            {"y": 10, "w": 22, "h": 12, "belly": 0.25}, {"y": 20, "w": 12, "h": 6, "belly": 0.3},
            {"y": 23, "w": 3, "h": 2, "belly": 0.4}], segs=18, mat="hull", smooth=180)
    s.loft([{"y": -12, "w": 16.6, "h": 9.4, "belly": 0.1}, {"y": -9, "w": 21, "h": 11.4, "belly": 0.1}], segs=18, mat="accent", smooth=180)
    bell(s, 6, 5, 6, at=(0, 0, 4.6), core=0.5, rot=(60, 0, 0), segs=10)
    s.path_tube([(0, -13, 0), (0, -24, 0.6), (0, -36, 0)], 1.4, 0.15, segs=6, mat="trim", flex=(0, 0.3))
    for sx in (1, -1):
        for y in (-6, 2, 10):
            s.path_tube([(sx * 6, y, -1.5), (sx * 11, y - 2, -5), (sx * 12, y - 3, -9)], 0.9, 0.3, segs=5, mat="trim", flex=(0, 0))
    orb(s, 0, 12, 5.2, 1.5)
    s.hp("dock", (0, 0, -4), (0, 0, -1), 6)
    siphon(s, 5.5, -15.5, 0, 2.2, sym=True)
    s.meta["role"] = "support"


# ------------------------------------------------------------------ structures
def turret_platform(s):
    # urchin: a spined globe with a ring of eyes
    s.ellipsoid((13, 13, 13), segs=16, rings=12, mat="hull")
    s.torus(13.2, 1.2, axis="z", segs=20, rsegs=5, mat="accent")
    import random
    rng = random.Random(4)
    for i in range(26):
        z = rng.uniform(-1, 1)
        a = rng.uniform(0, TAU)
        r = math.sqrt(1 - z * z)
        d = (r * math.cos(a), r * math.sin(a), z)
        s.tube([c * 11 for c in d], [c * (22 + rng.uniform(0, 8)) for c in d], 0.9, 0.08, segs=5, mat="trim")
    for i in range(6):
        a = TAU * i / 6
        s.ellipsoid((2.6, 2.6, 2.6), at=(math.cos(a) * 12.4, math.sin(a) * 12.4, 0), segs=8, rings=6, mat="glow")
    s.ellipsoid((5, 5, 3), at=(0, 0, 12), segs=10, rings=6, mat="glow")
    s.hp("turret", (0, 0, 14), (0, 0, 1), 12)
    s.meta["role"] = "structure"


def sensor_array(s):
    # sea fan on a float
    s.ellipsoid((6, 9, 6), segs=12, rings=8, mat="bell")
    s.ellipsoid((3, 4.5, 3), segs=8, rings=6, mat="glow")
    for i in range(9):
        a = -PI * 0.42 + PI * 0.84 * i / 8
        L = 30 - abs(i - 4) * 2.4
        pts = [(math.sin(a) * 5, 0, math.cos(a) * 5), (math.sin(a) * L * 0.6, 3, math.cos(a) * L * 0.6),
               (math.sin(a) * L, 0, math.cos(a) * L)]
        s.path_tube(pts, 0.9, 0.2, segs=5, mat="trim", flex=(0, 0.3))
        s.ellipsoid((0.8, 0.8, 0.8), at=pts[-1], segs=6, rings=4, mat="glow")
    fan = [(math.sin(-PI * 0.42 + PI * 0.84 * i / 12) * 27, math.cos(-PI * 0.42 + PI * 0.84 * i / 12) * 27) for i in range(13)]
    s.plate([(0, 3)] + fan[::-1], 0.3, plane="xz", mat="special", edge=1.0)
    tentacles(s, -8, 2, 4, 20, 0.6, wave=0.05)
    s.hp("engine", (0, -9, 0), (0, -1, 0), 1.6)
    s.cyl(1.4, 0.3, at=(0, -8.8, 0), segs=8, mat="engine")
    s.meta["role"] = "structure"


# ------------------------------------------------------------------ specialist hulls
def _frigate_body(s, bell_r=10, bell_h=20, arms=5, pods=True):
    """The frigate's shared body: ribbed mantle, head bell, tail fins, arms and jets."""
    mantle(s, [(-36, 5, 5), (-26, 12, 11), (-8, 15, 13), (10, 13, 12), (24, 10, 9), (30, 6, 6)], segs=16)
    if bell_r > 0:
        bell(s, 20, bell_r, bell_h, core=0.42, tiers=2)
    ribs(s, (-26, -14, -2, 10), (12.4, 14.6, 15, 13.4), (11.4, 13, 13, 12.2), thick=0.05)
    if pods:
        for sx in (1, -1):
            s.ellipsoid((4.0, 11, 4.0), at=(sx * 9.5, -10, 0), segs=10, rings=8, mat="hull")
            s.ellipsoid((2.2, 6, 2.2), at=(sx * 11.5, -10, 0), segs=8, rings=6, mat="glow")
    fin(s, [(-30, 5), (-8, 6.4), (-16, 16), (-30, 13)], 0.8, plane="yz")
    fin(s, [(-30, -5), (-8, -6.4), (-16, -13), (-28, -11)], 0.8, plane="yz")
    if arms:
        tentacles(s, -34, 3.5, arms, 40.0, 1.3, spread=0.6, wave=0.04)
    siphon(s, 0, -39, 0, 3.0)
    siphon(s, 8.5, -24, 0, 2.2, sym=True)
    s.meta["role"] = "frigate"


def cluster(s, x, y, z, r, up=(0, 0, 1), sym=False, n=5):
    """Polyp cluster: a mound of small stinging organs, for flak."""
    def one(x):
        ux = up[0] if x >= 0 else -up[0]
        s.ellipsoid((r * 1.3, r * 1.3, r * 1.3), at=(x, y, z), segs=8, rings=5, mat="trim")
        for i in range(n):
            a = TAU * i / n
            if abs(up[2]) > 0.5:
                o = (math.cos(a) * r * 0.9, math.sin(a) * r * 0.9, up[2] * r * 0.8)
            else:
                o = (ux * r * 0.8, math.cos(a) * r * 0.9, math.sin(a) * r * 0.9)
            s.ellipsoid((r * 0.42, r * 0.42, r * 0.42), at=(x + o[0], y + o[1], z + o[2]), segs=6, rings=4, mat="glow")
        s.ellipsoid((r * 0.5, r * 0.5, r * 0.5), at=(x + ux * r * 1.1, y, z + up[2] * r * 1.1), segs=6, rings=4, mat="glow")
        s.hp("turret", (x + ux * r, y, z + up[2] * r), (ux, up[1], up[2]), r)
    one(x)
    if sym:
        one(-x)


def flak_frigate(s):
    """Flak frigate: a sea cucumber studded with stinging polyp clusters and a crown of short arms."""
    _frigate_body(s, bell_r=8, bell_h=12, arms=0)
    cluster(s, 0, 12, 7.0, 2.8)
    cluster(s, 0, -6, 7.6, 3.2)
    cluster(s, 0, -22, 6.6, 2.8)
    cluster(s, 0, 4, -7.4, 3.0, up=(0, 0, -1))
    cluster(s, 7.6, 14, 0, 2.6, up=(1, 0, 0), sym=True)
    tentacles(s, -34, 4.0, 9, 18.0, 0.9, spread=0.9, wave=0.06)
    tentacles(s, 20.5, 7.5, 12, 9.0, 0.4, spread=0.5, wave=0.05, tips=True)


def lance_frigate(s):
    """Lance frigate: a narwhal. One long horn of grown crystal carries the beam."""
    _frigate_body(s, bell_r=9, bell_h=14, arms=4)
    s.path_tube([(0, 24, 0), (0, 40, 0), (0, 56, 0), (0, 74, 0)], 5.6, 0.7, segs=8, mat="trim", flex=(0, 0))
    for i, y in enumerate((36, 45, 54, 63)):
        rr = 6.4 - i * 1.25
        s.torus(rr, 0.9, at=(0, y, 0), segs=12, rsegs=5, mat="glow")
    s.ellipsoid((1.4, 2.8, 1.4), at=(0, 74, 0), segs=6, rings=5, mat="glow")
    s.hp("beam", (0, 76, 0), (0, 1, 0), 3.0)
    fin(s, [(3.0, 24), (13, 6), (16, -8), (9, -2), (3.0, 4)], 0.6, sym=True)
    orb(s, 0, -16, 6.8, 1.6)


def support_frigate(s):
    """Support frigate: the nurse. Open cups along her flanks cradle strike craft; two long arms mend hulls."""
    _frigate_body(s, bell_r=10, bell_h=16, arms=3, pods=False)
    for sx in (1, -1):
        for y in (-12, 6):
            s.path_tube([(sx * 6, y, 0), (sx * 12, y, 1.0), (sx * 17, y, 3.0)], 1.6, 1.0, segs=6, mat="trim", flex=(0, 0))
            bell(s, 0, 6.0, 3.2, at=(sx * 18, y, 3.0), core=0.0, segs=12, rot=(-90, 0, 0))
            s.ellipsoid((2.0, 2.0, 0.8), at=(sx * 18, y, 2.2), segs=8, rings=4, mat="glow")
            s.hp("dock", (sx * 18, y, 4.0), (0, 0, 1), 4)
        arm = [(sx * 5, 20, -3), (sx * 13, 30, -6), (sx * 15, 46, -5), (sx * 9, 58, -3)]
        s.path_tube(arm, 1.8, 0.5, segs=6, mat="hull", flex=(0, 0.15))
        s.ellipsoid((1.5, 1.5, 1.5), at=arm[-1], segs=6, rings=4, mat="glow")
        s.hp("repair", arm[-1], (0, 1, 0), 1.5)
    orb(s, 0, -4, 7.2, 1.6)


def drone_frigate(s):
    """Drone frigate: the polyp. Six buds ripen on stalks round the body and break away as drones."""
    _frigate_body(s, bell_r=10, bell_h=18, arms=5, pods=False)
    for i in range(6):
        a = TAU * i / 6 + TAU / 12
        c, sn = math.cos(a), math.sin(a)
        y = -14 + (i % 2) * 14
        root = (c * 6.5, y, sn * 6.0)
        tip = (c * 17, y + 4, sn * 16)
        s.path_tube([root, (c * 12, y + 1, sn * 11.5), tip], 1.5, 0.8, segs=6, mat="trim", flex=(0, 0))
        s.ellipsoid((3.4, 4.4, 3.4), at=tip, segs=10, rings=7, mat="bell")
        s.ellipsoid((1.7, 2.4, 1.7), at=tip, segs=8, rings=5, mat="glow")
        s.torus(3.3, 0.3, at=tip, segs=10, rsegs=4, mat="accent")
        s.hp("bay", tip, (c, 0, sn), 3)
    orb(s, 7.0, 14, 0, 1.4, sym=True, up=(1, 0, 0))


def gunship(s):
    """Gunship corvette: a cuttlefish with three eyes on stalks that track in every direction."""
    mantle(s, [(-10, 3.0, 3.0), (-4, 6.4, 5.0), (4, 5.8, 4.4), (10, 3.2, 2.6), (13, 0.8, 0.8)], segs=14)
    ribs(s, (-6, 0, 6), (6.2, 6.4, 5.2), (4.8, 5.0, 4.0), thick=0.06)
    fin(s, [(3.0, 8), (8.5, 0), (8.5, -7), (3.0, -5)], 0.35, sym=True)
    for (x, y, z, up) in ((6.5, 2, 3.5, (0, 0, 1)), (-6.5, 2, 3.5, (0, 0, 1)), (0, -4, 6.0, (0, 0, 1))):
        s.path_tube([(x * 0.4, y, 1.5), (x * 0.8, y, z * 0.7), (x, y, z)], 0.8, 0.5, segs=6, mat="trim", flex=(0, 0))
        s.ellipsoid((1.4, 1.4, 1.4), at=(x, y, z + 0.6), segs=8, rings=6, mat="glow")
        s.torus(1.3, 0.35, at=(x, y, z + 0.6), axis="z", segs=10, rsegs=5, mat="trim")
        s.hp("turret", (x, y, z + 0.8), up, 1.3)
    orb(s, 0, 1.0, -2.6, 1.0, up=(0, 0, -1))
    tentacles(s, -10.5, 1.6, 6, 10.0, 0.5, spread=0.7, wave=0.05)
    siphon(s, 0, -11.5, 0, 1.3)
    siphon(s, 2.8, -9.0, 0, 0.9, sym=True)
    s.meta["role"] = "corvette"


def _spore(s, at, r, spikes=6):
    x, y, z = at
    s.ellipsoid((r, r, r), at=at, segs=8, rings=6, mat="bell")
    s.ellipsoid((r * 0.55, r * 0.55, r * 0.55), at=at, segs=6, rings=4, mat="glow")
    for i in range(spikes):
        a = TAU * i / spikes
        el = 0.5 if i % 2 else -0.5
        d = (math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
        s.tube((x + d[0] * r * 0.85, y + d[1] * r * 0.85, z + d[2] * r * 0.85),
               (x + d[0] * r * 1.8, y + d[1] * r * 1.8, z + d[2] * r * 1.8), r * 0.12, r2=r * 0.03, segs=4, mat="accent")


def minelayer(s):
    """Minelayer corvette: a brooding squid trailing two strings of ripe spores."""
    mantle(s, [(-10, 4.0, 3.6), (-4, 6.6, 5.4), (4, 5.4, 4.6), (11, 2.8, 2.4), (15, 0.4, 0.4)], segs=14)
    fin(s, [(0.8, 13.5), (6.0, 6.5), (5.0, 3.0), (0.8, 5.0)], 0.4, sym=True)
    ribs(s, (-6, 0, 6), (6.4, 6.0, 4.8), (5.2, 5.2, 4.2), thick=0.06)
    bell(s, -2, 2.0, 2.4, at=(0, 0, 2.4), core=0.45, segs=10, rot=(60, 0, 0))
    for sx in (1, -1):
        pts = [(sx * 2.4, -9, 0), (sx * 3.6, -14, 0), (sx * 3.2, -20, 0), (sx * 3.8, -26, 0)]
        s.path_tube(pts, 0.5, 0.2, segs=5, mat="special", flex=(0.0, 0.6))
        for k, y in enumerate((-13, -18.5, -24)):
            _spore(s, (sx * 3.5, y, 0), 1.5 - k * 0.12, spikes=6)
    s.hp("mine", (0, -26, 0), (0, -1, 0), 1.5)
    orb(s, 2.9, 3.0, 0, 0.8, sym=True, up=(1, 0, 0))
    tentacles(s, -10.5, 1.4, 4, 9.0, 0.45, spread=0.4, wave=0.05)
    siphon(s, 0, -11.5, 0, 1.3)
    s.meta["role"] = "corvette"


def missile_destroyer(s):
    """Missile destroyer: a sea slug whose back is rowed with spore pods that burst toward the enemy."""
    mantle(s, [(-70, 6, 7), (-50, 18, 16), (-10, 24, 18), (30, 18, 15), (60, 9, 9), (78, 2, 2)], segs=16)
    bell(s, 46, 9, 22, core=0.4, tiers=2)
    ribs(s, (-50, -30, -10, 10, 30), (18.4, 22.4, 24.4, 22, 18.4), (16.4, 18, 18.4, 17.4, 15.4), thick=0.04)
    for i, y in enumerate((34, 20, 6, -8, -22, -36)):
        w = 7.5 - abs(i - 2.5) * 0.7
        for sx in (1, -1):
            root = (sx * w, y, 7.0)
            tip = (sx * (w + 7), y - 3, 17.0)
            s.path_tube([root, (sx * (w + 3), y - 1, 12), tip], 1.3, 0.7, segs=6, mat="trim", flex=(0, 0.2))
            s.ellipsoid((2.6, 3.4, 2.6), at=tip, segs=8, rings=6, mat="glow")
            s.torus(2.5, 0.4, at=tip, segs=10, rsegs=4, mat="accent")
        s.hp("torpedo", (w + 7, y - 3, 18), (0, 0, 1), 2.5, sym=True)
    w = s.plate([(10, 26), (30, -6), (34, -34), (20, -26), (10, -30)], 1.4, mat="hull", edge=0.15, smooth=70)
    s.sym(w)
    fin(s, [(20, 4), (30, -8), (33, -32), (24, -24)], 1.6, mat="accent", sym=True)
    orb(s, 11.5, 10, -2, 2.2, sym=True, up=(1, 0, 0))
    orb(s, 0, -20, -9, 2.4, up=(0, 0, -1))
    tentacles(s, -66, 4, 6, 50.0, 1.5, spread=0.5, wave=0.035)
    siphon(s, 0, -74, 0, 4.4)
    siphon(s, 9, -56, 0, 3.0, sym=True)
    s.hp("bay", (0, -20, -10), (0, 0, -1), 6)
    s.meta["role"] = "capital"


def mine(s):
    """Spore mine: a glassy spore with a burning heart."""
    _spore(s, (0, 0, 0), 1.2, spikes=10)
    s.meta["role"] = "structure"


def drone(s):
    """Budling: a drone bud with one eye and two stingers."""
    s.ellipsoid((1.1, 1.6, 1.1), at=(0, 0.6, 0), segs=10, rings=7, mat="bell")
    s.ellipsoid((0.55, 0.9, 0.55), at=(0, 0.6, 0), segs=6, rings=5, mat="glow")
    s.torus(1.05, 0.12, at=(0, 0.2, 0), segs=10, rsegs=4, mat="accent")
    mantle(s, [(-2.2, 0.3, 0.3), (-1.0, 1.1, 1.0), (0.2, 1.3, 1.2)], segs=8)
    tentacles(s, -2.0, 0.3, 2, 3.2, 0.16, wave=0.08, rz=0.0)
    s.hp("gun", (0, 2.3, 0), (0, 1, 0), 0.3)
    siphon(s, 0, -2.4, 0, 0.4)
    s.meta["role"] = "strike"


def mote(s):
    """Attack mote: a dart of light with a single trailing thread."""
    mantle(s, [(-2.6, 0.3, 0.3), (-1.2, 1.2, 0.9), (0.6, 1.4, 1.0), (2.4, 0.7, 0.5), (3.4, 0.1, 0.1)], segs=8)
    s.ellipsoid((0.5, 1.5, 0.45), at=(0, 0.6, 0.35), segs=6, rings=5, mat="glow")
    fin(s, [(0.5, 1.6), (2.6, -1.0), (2.2, -2.2), (0.5, -1.0)], 0.1, sym=True)
    fin(s, [(-2.2, 0.3), (-0.2, 0.5), (-1.6, 1.8)], 0.1, plane="yz")
    tentacles(s, -2.4, 0.01, 1, 5.0, 0.2, wave=0.07, rz=0.0)
    s.hp("gun", (0, 3.5, 0), (0, 1, 0), 0.3)
    siphon(s, 0, -2.8, 0, 0.42)
    s.meta["role"] = "strike"


def _utility_tail(s):
    """Drive body shared by the field generators."""
    mantle(s, [(-76, 8, 8), (-54, 24, 22), (-30, 26, 24), (-12, 14, 13)], segs=16)
    ribs(s, (-54, -42, -30), (24.4, 27, 26.4), (22.4, 25, 24.4), thick=0.04)
    s.sym(s.ellipsoid((5, 13, 5), at=(13, -44, 0), segs=10, rings=8, mat="glow"))
    tentacles(s, -72, 3.0, 5, 34, 1.3, wave=0.04)
    siphon(s, 0, -80, 0, 5.0)
    siphon(s, 10, -64, 0, 3.2, sym=True)
    s.meta["role"] = "support"


def cloak_generator(s):
    """Cloak generator: the veil. A huge thin bell that drapes a fleet in shadow."""
    _utility_tail(s)
    bell(s, -6, 40, 62, core=0.22, tiers=3, segs=20)
    s.torus(40, 2.4, at=(0, -6, 0), segs=28, rsegs=6, mat="accent", squash=0.5)
    tentacles(s, -6, 39, 16, 46, 1.0, spread=0.12, wave=0.05, tips=True)
    tentacles(s, -6, 22, 8, 30, 1.6, spread=0.3, wave=0.04, tips=False, mat="accent")
    s.hp("special", (0, 20, 0), (0, 1, 0), 30)


def gravwell_generator(s):
    """Gravity well generator: the undertow. A whirl of arms winding round a heavy pearl."""
    _utility_tail(s)
    s.path_tube([(0, -14, 0), (0, 10, 0), (0, 30, 0)], 7.0, 4.0, segs=8, mat="trim", flex=(0, 0))
    s.ellipsoid((13, 13, 13), at=(0, 34, 0), segs=14, rings=10, mat="glow")
    s.torus(16, 2.0, at=(0, 34, 0), segs=20, rsegs=6, mat="trim")
    for i in range(5):
        a0 = TAU * i / 5
        pts = []
        for k in range(8):
            t = k / 7
            a = a0 + t * 2.4
            r = 14 + 30 * t
            pts.append((math.cos(a) * r, 34 - 8 * t * t, math.sin(a) * r))
        s.path_tube(pts, 4.2, 0.8, segs=7, mat="hull", flex=(0, 0.25), squash=0.6)
        s.ellipsoid((2.6, 2.6, 2.6), at=pts[-1], segs=6, rings=4, mat="glow")
        s.ellipsoid((2.0, 2.0, 2.0), at=pts[4], segs=6, rings=4, mat="accent")
    s.hp("special", (0, 34, 0), (0, 1, 0), 40)


def lance_platform(s):
    """Lance platform: a coral spire. One tall horn on an anchored bell."""
    s.ellipsoid((11, 11, 9), segs=14, rings=10, mat="hull")
    s.torus(11.2, 1.1, axis="z", segs=20, rsegs=5, mat="accent")
    for i in range(6):
        a = TAU * i / 6
        s.ellipsoid((2.2, 2.2, 2.2), at=(math.cos(a) * 10.6, math.sin(a) * 10.6, 0), segs=8, rings=6, mat="glow")
        s.tube((math.cos(a) * 9, math.sin(a) * 9, -3), (math.cos(a) * 16, math.sin(a) * 16, -14), 0.9, r2=0.1, segs=5, mat="trim")
    s.path_tube([(0, 0, 6), (0, 16, 9), (0, 34, 9), (0, 54, 9)], 3.6, 0.4, segs=8, mat="trim", flex=(0, 0))
    for i, y in enumerate((20, 30, 40)):
        s.torus(3.8 - i * 0.8, 0.5, at=(0, y, 9), segs=12, rsegs=5, mat="glow")
    s.ellipsoid((0.9, 2.0, 0.9), at=(0, 54, 9), segs=6, rings=5, mat="glow")
    s.hp("beam", (0, 56, 9), (0, 1, 0), 2.4)
    s.hp("turret", (0, 0, 9), (0, 0, 1), 10)
    s.meta["role"] = "structure"


def proximity_sensor(s):
    """Proximity sensor: a float with long feeling whiskers."""
    s.ellipsoid((1.1, 1.4, 1.1), segs=10, rings=8, mat="bell")
    s.ellipsoid((0.55, 0.7, 0.55), segs=8, rings=6, mat="glow")
    s.torus(1.1, 0.1, segs=12, rsegs=4, mat="accent")
    for i in range(5):
        a = TAU * i / 5
        c, sn = math.cos(a), math.sin(a)
        s.path_tube([(c * 0.9, 0.2, sn * 0.9), (c * 2.8, 1.6, sn * 2.8), (c * 4.8, 1.0, sn * 4.8)], 0.14, 0.04,
                    segs=4, mat="trim", flex=(0, 0.4))
        s.ellipsoid((0.2, 0.2, 0.2), at=(c * 4.8, 1.0, sn * 4.8), segs=5, rings=3, mat="glow")
    s.hp("engine", (0, -1.4, 0), (0, -1, 0), 0.35)
    s.cyl(0.35, 0.1, at=(0, -1.35, 0), segs=8, mat="engine")
    s.meta["role"] = "support"


SHIPS = {
    "scout": scout, "interceptor": interceptor, "bomber": bomber, "corvette": corvette, "frigate": frigate,
    "destroyer": destroyer, "cruiser": cruiser, "battlecruiser": battlecruiser, "battleship": battleship,
    "dreadnought": dreadnought, "carrier": carrier, "mothership": mothership, "collector": collector,
    "refinery": refinery, "research": research, "repair": repair, "salvager": salvager, "freighter": freighter,
    "constructor": constructor, "probe": probe, "dropship": dropship, "turret_platform": turret_platform,
    "sensor_array": sensor_array,
    "flak_frigate": flak_frigate, "lance_frigate": lance_frigate, "support_frigate": support_frigate,
    "drone_frigate": drone_frigate, "gunship": gunship, "minelayer": minelayer,
    "missile_destroyer": missile_destroyer, "mine": mine, "drone": drone, "mote": mote,
    "cloak_generator": cloak_generator, "gravwell_generator": gravwell_generator,
    "lance_platform": lance_platform, "proximity_sensor": proximity_sensor,
}
