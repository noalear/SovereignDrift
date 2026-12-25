"""Skethra (spider) ships: angular, flat-faceted black chitin. Every hull is a cephalothorax and a
swollen abdomen carried on jointed blade legs, with fangs at the bow, eye clusters, spines, spinneret
drives and silk webs. Everything is flat shaded (smooth=0) so the facets read like cut obsidian."""
import math
from mathutils import Vector
from sdkit import Ship, TAU


# ------------------------------------------------------------------ shared bits
def S(y, w, h, z=0.0, n=1.5, top=1.0, belly=1.0, x=0.0):
    return {"y": y, "w": w, "h": h, "z": z, "n": n, "top": top, "belly": belly, "x": x}


def shell(s, secs, segs=8, mat="hull"):
    return s.loft(secs, segs=segs, mat=mat, smooth=0.0)


def abdomen(s, y0, y1, w, h, z=0.0, segs=10, band=(0.4, 0.54), n=1.6, rings=9, top=1.0, belly=0.75,
            arch=0.12, peak=0.75):
    """Faceted teardrop, fattest toward the stern, with a team-colour band around it."""
    L = y1 - y0
    ts = sorted(set([round(i / rings, 4) for i in range(rings + 1)] + (list(band) if band else [])))

    def sec(t, k=1.0):
        r = max(0.07, math.sin(math.pi * t ** peak) ** 0.65)
        zz = z + h * arch * math.sin(math.pi * t)
        return S(y0 + L * t, w * r * k, h * r * k, zz, n, top, belly)
    if not band:
        return [shell(s, [sec(t) for t in ts], segs)]
    out = []
    for a, b, m in ((0.0, band[0], "hull"), (band[0], band[1], "accent"), (band[1], 1.0, "hull")):
        k = 1.035 if m == "accent" else 1.0
        out.append(shell(s, [sec(t, k) for t in ts if a - 1e-6 <= t <= b + 1e-6], segs, m))
    return out


def thorax(s, y0, y1, w, h, z=0.0, segs=6, n=1.4, belly=0.8):
    """Head-and-chest shell: a faceted wedge with a dorsal ridge."""
    L = y1 - y0
    return shell(s, [S(y0, w * 0.45, h * 0.5, z, n, 1, belly), S(y0 + L * 0.22, w * 0.95, h * 0.92, z, n, 1, belly),
                     S(y0 + L * 0.52, w, h, z + h * 0.05, n, 1, belly),
                     S(y0 + L * 0.82, w * 0.64, h * 0.6, z, n, 1, belly),
                     S(y1, w * 0.26, h * 0.26, z - h * 0.08, n, 1, belly)], segs)


def leg(s, pts, r, segs=6, sym=True, mat="hull", knuckle=True, squash=1.5, claw=True):
    """Jointed blade leg through the given points, tapering to a glowing claw."""
    n = len(pts)
    radii = [r * (1.0 - 0.55 * i / (n - 1)) for i in range(n)]
    radii[-1] = r * 0.06
    parts = [s.path_tube(pts, r, segs=segs, mat=mat, smooth=0.0, flex=(0.0, 0.0), squash=squash, radii=radii)]
    if knuckle:
        for i in range(1, n - 1):
            k = radii[i] * 1.45
            parts.append(s.ellipsoid((k, k, k), at=pts[i], segs=6, rings=4, mat="trim", smooth=0.0))
    if claw:
        a, b = Vector(pts[-2]), Vector(pts[-1])
        parts.append(s.tube(a.lerp(b, 0.72), b, radii[-2] * 0.42, r2=0.01, segs=4, mat="glow", smooth=0.0))
    if sym:
        for q in parts:
            s.sym(q)
    return parts


def legs(s, pairs, y0, y1, x0, z0, span, rise, r, fan=(62, -55), droop=0.8, segs=6, reach=0.0,
         knuckle=True, squash=1.5):
    """Pairs of legs fanned from front (y1) to back (y0). Returns the right-hand foot points."""
    feet = []
    span *= 0.74   # keep the body the main mass; legs are thick and close
    r *= 1.45
    for i in range(pairs):
        t = i / max(pairs - 1, 1)
        y = y1 + (y0 - y1) * t
        a = math.radians(fan[0] + (fan[1] - fan[0]) * t)
        ln = span * (1.0 - 0.2 * math.sin(math.pi * t))
        dx, dy = math.cos(a), math.sin(a)
        fwd = reach * ln * (1.0 - t)
        pts = [(x0, y, z0),
               (x0 + dx * ln * 0.42, y + dy * ln * 0.42, z0 + rise),
               (x0 + dx * ln * 0.9, y + dy * ln * 0.9 + fwd * 0.3, z0 + rise * 0.3),
               (x0 + dx * ln * 1.0, y + dy * ln * 1.0 + fwd, z0 - rise * droop)]
        leg(s, pts, r, segs=segs, knuckle=knuckle, squash=squash)
        feet.append(pts[-1])
    return feet


def eyes(s, y, z, w, r, n=4):
    """A cluster of eyes each side of the centreline, biggest in the middle."""
    for i in range(n):
        f = (i + 0.5) / n
        rr = r * (1.0 - 0.5 * f)
        e = s.ellipsoid((rr, rr, rr), at=(w * (0.12 + 0.42 * f), y - w * 0.55 * f, z + r * 0.5 * (i % 2)),
                        segs=6, rings=4, mat="glow")
        s.sym(e)


def fang(s, x, y, z, L, r, sym=True, kind="gun", inward=0.7, drop=0.3, mat="trim"):
    """Curved mandible reaching forward and in. Registers a weapon hardpoint at the tip."""
    tip = (x * (1.0 - inward), y + L, z - L * drop)
    pts = [(x, y, z), (x * 1.28, y + L * 0.38, z - L * drop * 0.15), (x * 1.08, y + L * 0.74, z - L * drop * 0.55), tip]
    parts = leg(s, pts, r, segs=5, sym=sym and abs(x) > 1e-4, mat=mat, knuckle=False, squash=1.2)
    if kind:
        s.hp(kind, tip, (0, 1, 0), r, sym=sym)
    return parts


def spinneret(s, x, y, z, r, sym=False, length=1.4):
    """Six-sided drive funnel whose mouth is at y. Registers an engine hardpoint."""
    def one(x):
        L = r * length
        s.loft([(y + L, r * 1.2, r * 1.2), (y + L * 0.5, r * 1.5, r * 1.5), (y, r * 2.0, r * 2.0),
                (y + L * 0.12, r * 1.7, r * 1.7), (y + L * 0.6, r * 1.0, r * 1.0)], segs=6, mat="trim", smooth=0.0)
        s.cyl(r * 0.62, r * 0.1, at=(0, y + L * 0.55, 0), segs=6, mat="engine")
        for p in s.parts[-2:]:
            p.move((x, 0, z))
        s.hp("engine", (x, y, z), (0, -1, 0), r)
    one(x)
    if sym:
        one(-x)


def thorn(s, x, y, z, sz, sym=False, up=1, kind="turret"):
    """Weapon nest: a faceted socket with a burning eye and two forward claws."""
    def one(x):
        r0, r1 = (sz * 0.7, sz * 0.4) if up > 0 else (sz * 0.4, sz * 0.7)
        s.cyl(r0, sz * 0.36, at=(x, y, z + up * sz * 0.17), axis="z", r2=r1, segs=6, mat="trim", smooth=0.0)
        s.ellipsoid((sz * 0.3, sz * 0.3, sz * 0.3), at=(x, y, z + up * sz * 0.45), segs=6, rings=4, mat="glow")
        for k in (-1, 1):
            s.tube((x + k * sz * 0.3, y - sz * 0.15, z + up * sz * 0.3), (x + k * sz * 0.14, y + sz * 1.35, z + up * sz * 0.8),
                   sz * 0.14, r2=0.01, segs=4, mat="trim", smooth=0.0)
        s.hp(kind, (x, y, z + up * sz * 0.5), (0, 0, up), sz)
    one(x)
    if sym:
        one(-x)


def spine(s, p, d, L, r, sym=False, mat="trim"):
    p = Vector(p)
    d = Vector(d).normalized()
    q = s.tube(p, p + d * L, r, r2=0.01, segs=5, mat=mat, smooth=0.0)
    if sym:
        s.sym(q)
    return q


def dorsal(s, y0, y1, z0, z1, count, L, r, lean=-0.35, mat="trim"):
    """A row of spines down the back from (y0, z0) to (y1, z1)."""
    for i in range(count):
        t = i / max(count - 1, 1)
        k = 0.6 + 0.4 * math.sin(math.pi * (0.15 + 0.7 * t))
        spine(s, (0, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), (0, lean, 1), L * k, r * k, mat=mat)


def blade(s, pts, thick, plane="yz", at=(0, 0, 0), mat="hull", sym=False, rot=None):
    p = s.plate(pts, thick, plane=plane, at=at, mat=mat, smooth=0.0, rot=rot, edge=0.25)
    if sym:
        s.sym(p)
    return p


def web(s, hub, tips, rings=(0.3, 0.55, 0.8, 1.0), w=0.1, closed=True, sag=0.14):
    """Silk web: spokes from hub to each tip and sagging threads between neighbouring spokes."""
    hub = Vector(hub)
    tips = [Vector(t) for t in tips]
    for t in tips:
        s.beam(hub, t, w, mat="special")
    n = len(tips)
    for f in rings:
        for i in range(n if closed else n - 1):
            a = hub.lerp(tips[i], f)
            b = hub.lerp(tips[(i + 1) % n], f)
            m = ((a + b) / 2).lerp(hub, sag)
            s.beam(a, m, w * 0.7, mat="special")
            s.beam(m, b, w * 0.7, mat="special")


def sac(s, x, y, z, r, sym=False, stretch=1.25, mat="glass"):
    """Amber egg sac / resin pod."""
    e = s.ellipsoid((r, r * stretch, r), at=(x, y, z), segs=8, rings=5, mat=mat, smooth=0.0)
    if sym:
        s.sym(e)
    return e


def pincer(s, root, elbow, wrist, r, claw, sym=True):
    """Crab arm ending in two converging claws. Returns the point between the claw tips."""
    w = Vector(wrist)
    leg(s, [root, elbow, wrist], r, segs=6, sym=sym, knuckle=True, claw=False)
    tip = w + Vector((-0.12 * claw, claw, 0))
    for k in (-1, 1):
        mid = w + Vector((k * claw * 0.42, claw * 0.45, 0))
        leg(s, [tuple(w), tuple(mid), tuple(tip + Vector((k * claw * 0.06, 0, 0)))], r * 0.75, segs=5, sym=sym,
            knuckle=False, squash=1.7)
    return tuple(tip)


# ------------------------------------------------------------------ strike craft
def scout(s):
    shell(s, [S(-4.2, 0.7, 0.6), S(-2.2, 2.4, 1.5, 0.1), S(0.8, 1.7, 1.1), S(3.2, 0.8, 0.6, -0.05),
              S(5.0, 0.12, 0.12, -0.1)], segs=6)
    shell(s, [S(-2.9, 1.2, 0.5, 0.7), S(-2.0, 1.6, 0.6, 0.78), S(-0.9, 0.9, 0.4, 0.66)], segs=6, mat="accent")
    leg(s, [(0.7, 0.2, 0), (2.4, 1.2, 0.55), (3.1, 3.4, 0.15), (2.5, 5.4, -0.25)], 0.3, segs=4, knuckle=False)
    leg(s, [(0.8, -1.6, 0), (2.5, -2.4, 0.5), (3.3, -4.2, 0.0), (3.0, -5.2, -0.3)], 0.26, segs=4, knuckle=False)
    eyes(s, 3.3, 0.22, 0.8, 0.17, n=2)
    s.hp("gun", (2.5, 5.4, -0.25), (0, 1, 0), 0.3, sym=True)
    spinneret(s, 0, -4.5, 0, 0.5)
    s.meta["role"] = "strike"


def interceptor(s):
    shell(s, [S(-6.0, 0.9, 0.7), S(-3.4, 3.0, 1.9, 0.15), S(0.5, 2.3, 1.4), S(3.6, 1.3, 0.8, -0.05),
              S(5.4, 0.3, 0.25, -0.1)], segs=6)
    shell(s, [S(-4.4, 1.4, 0.6, 0.85), S(-3.2, 2.0, 0.75, 0.98), S(-1.6, 1.0, 0.5, 0.82)], segs=6, mat="accent")
    fang(s, 0.75, 3.4, -0.1, 4.2, 0.34, inward=0.45, drop=0.08)
    leg(s, [(1.0, -0.4, 0), (3.8, -1.2, 0.9), (5.6, -4.2, 0.25), (5.2, -7.2, -0.35)], 0.4, segs=4, knuckle=False)
    leg(s, [(1.0, 1.2, 0), (3.0, 2.4, 0.7), (4.2, 4.6, 0.1), (3.5, 6.4, -0.3)], 0.32, segs=4, knuckle=False)
    blade(s, [(-5.5, 0.4), (-2.0, 0.9), (-4.2, 2.3)], 0.16, at=(0, 0, 0.3), mat="trim")
    eyes(s, 3.9, 0.3, 1.1, 0.2, n=3)
    spinneret(s, 1.0, -6.2, 0, 0.5, sym=True)
    s.meta["role"] = "strike"


def bomber(s):
    abdomen(s, -9.0, 0.5, 6.4, 5.0, z=0.2, segs=8, rings=6, band=(0.36, 0.52))
    thorax(s, -0.5, 7.5, 4.4, 2.6)
    legs(s, 3, -1.0, 4.5, 1.4, 0.0, 5.2, 1.5, 0.36, fan=(55, -50), segs=4, knuckle=False, reach=0.5)
    fang(s, 0.7, 6.6, -0.3, 2.4, 0.26, kind="")
    eyes(s, 6.5, 0.45, 1.3, 0.22, n=3)
    sac(s, 1.5, -3.6, -2.0, 1.15, sym=True, stretch=1.6)
    s.hp("torpedo", (1.5, -1.6, -2.2), (0, 1, 0), 0.8, sym=True)
    thorn(s, 0, 2.2, 1.2, 0.8)
    spine(s, (0, -4.5, 2.6), (0, -0.5, 1), 2.2, 0.3)
    spine(s, (0, -6.6, 2.2), (0, -0.7, 1), 1.7, 0.26)
    spinneret(s, 0, -9.4, 0.3, 0.8)
    spinneret(s, 1.7, -8.2, 0.1, 0.5, sym=True)
    s.meta["role"] = "strike"


# ------------------------------------------------------------------ line ships
def corvette(s):
    abdomen(s, -16, 0.5, 9.5, 7.4, z=0.5, segs=8, rings=7)
    thorax(s, -1, 13, 7.4, 4.2)
    legs(s, 4, -1.0, 8.5, 2.6, 0.2, 10.5, 3.6, 0.62, reach=0.45, segs=5)
    fang(s, 1.3, 11.5, -0.5, 5.0, 0.5)
    eyes(s, 11.2, 0.8, 2.4, 0.42, n=3)
    thorn(s, 0, 4.0, 2.0, 1.3)
    thorn(s, 0, -7.0, 4.6, 1.4)
    dorsal(s, -13.5, -10.0, 3.6, 4.4, 2, 3.0, 0.4)
    spinneret(s, 0, -16.6, 0.5, 1.3)
    spinneret(s, 2.6, -14.4, 0.2, 0.8, sym=True)
    s.meta["role"] = "corvette"


def frigate(s):
    abdomen(s, -44, 6, 27, 21, z=2.0, segs=10, rings=9)
    thorax(s, 2, 40, 19, 11, segs=8)
    shell(s, [S(-1, 7, 6, 0.5), S(5, 8, 7, 0.5)], segs=6, mat="trim")
    legs(s, 4, 6, 28, 7.5, 0.5, 29, 10.5, 1.7, reach=0.5)
    fang(s, 3.4, 36, -1.5, 13, 1.3)
    eyes(s, 35.5, 2.2, 6.5, 1.1, n=4)
    thorn(s, 5.0, 18, 4.0, 2.6, sym=True)
    thorn(s, 0, 27, 4.4, 2.2)
    thorn(s, 7.5, -16, 9.2, 2.8, sym=True)
    dorsal(s, -36, -8, 9.5, 13.0, 5, 9.0, 1.1)
    blade(s, [(-30, 0), (-6, 0), (-12, 5), (-26, 6)], 0.8, at=(0, 0, 11.0), mat="trim")
    sac(s, 9.5, -24, -5.0, 3.2, sym=True)
    spinneret(s, 0, -45.5, 2.0, 3.2)
    spinneret(s, 6.5, -41, 0.5, 2.0, sym=True)
    spinneret(s, 0, -42.5, -4.0, 1.6)
    s.meta["role"] = "frigate"


def destroyer(s):
    # the lancer: a spear prow, slim body, legs swept back like barbs
    abdomen(s, -80, -10, 36, 30, z=2.0, segs=10, rings=9, band=(0.46, 0.58))
    thorax(s, -14, 40, 26, 16, segs=8)
    shell(s, [S(34, 9, 7, -1), S(52, 6.5, 5, -1.5), S(78, 0.6, 0.6, -2)], segs=6, mat="trim")
    blade(s, [(30, 0), (62, 0), (40, 7)], 1.0, at=(0, 0, 1.5), mat="trim")
    legs(s, 4, -12, 24, 10, 0.5, 44, 12, 2.3, fan=(-18, -68), droop=0.5)
    fang(s, 6, 38, -3, 22, 1.6, kind="torpedo", inward=0.35, drop=0.1)
    eyes(s, 34.5, 3.6, 9, 1.4, n=4)
    for y, x, z, sz in ((26, 7, 6.2, 3.0), (8, 9, 7.2, 3.2), (-30, 12, 11.5, 3.6), (-55, 11, 11.0, 3.4)):
        thorn(s, x, y, z, sz, sym=True)
    thorn(s, 0, -42, 17.2, 4.0)
    dorsal(s, -70, -50, 12, 16, 3, 13, 1.5)
    s.hp("bay", (0, -6, -8), (0, 0, -1), 6)
    spinneret(s, 0, -82, 2, 5.0)
    spinneret(s, 10, -75, 0, 3.2, sym=True)
    s.meta["role"] = "capital"


def cruiser(s):
    # the scorpion: pincers forward, a tail arched over the back ending in a beam stinger
    thorax(s, -10, 80, 70, 30, segs=8, n=1.7)
    segs = [(-20, 62, 34), (-48, 52, 30), (-74, 40, 25), (-96, 28, 19)]
    for i, (y, w, h) in enumerate(segs):
        shell(s, [S(y - 15, w * 0.8, h * 0.8, 2), S(y - 6, w, h, 3), S(y + 8, w * 0.95, h * 0.95, 3), S(y + 14, w * 0.7, h * 0.7, 2)],
              segs=8, mat="accent" if i == 1 else "hull")
    tail = [(0, -104, 4), (0, -126, 22), (0, -116, 56), (0, -84, 78), (0, -44, 82), (0, -14, 66)]
    s.path_tube(tail, 9, segs=6, mat="hull", smooth=0.0, flex=(0.0, 0.0), squash=1.15,
                radii=[10, 9, 8, 7, 6, 4.5])
    for p in tail[1:-1]:
        s.ellipsoid((9.5, 9.5, 9.5), at=p, segs=6, rings=4, mat="trim", smooth=0.0)
    s.ellipsoid((7, 9, 7), at=(0, -10, 64), segs=6, rings=4, mat="accent", smooth=0.0)
    spine(s, (0, -6, 62), (0, 1, -0.55), 30, 3.4, mat="glow")
    s.hp("beam", (0, 18, 48), (0, 1, -0.3), 4)
    tip = pincer(s, (26, 56, 0), (56, 74, 3), (50, 104, 0), 5.5, 34)
    s.hp("turret", tip, (0, 1, 0), 3, sym=True)
    legs(s, 4, -30, 40, 28, 0, 62, 20, 3.6, fan=(40, -55), reach=0.2)
    eyes(s, 70, 7, 22, 2.6, n=4)
    for y, x, z, sz in ((54, 14, 11, 4.4), (30, 22, 13, 4.8), (4, 22, 13.5, 4.8), (-26, 18, 18.5, 4.6), (-54, 15, 17.0, 4.2)):
        thorn(s, x, y, z, sz, sym=True)
    thorn(s, 0, 44, 15.5, 5.0)
    s.hp("bay", (0, 20, -13), (0, 0, -1), 9)
    for x, z in ((0, -6), (12, 2), (24, 0)):
        spinneret(s, x, -16 - abs(x) * 0.4, z - 12, 3.6 if x else 4.4, sym=x != 0)
    spinneret(s, 0, -112, 0, 4.2)
    s.meta["role"] = "capital"


def battlecruiser(s):
    # the reaver: a broad shield carapace with twin prongs and a spiked rim
    shell(s, [S(-150, 50, 26, 4), S(-120, 120, 46, 6), S(-60, 170, 58, 8), S(10, 150, 50, 6), S(70, 96, 34, 2),
              S(110, 44, 18, -2)], segs=10, mat="hull")
    shell(s, [S(-98, 70, 20, 31), S(-60, 92, 22, 37), S(-20, 80, 20, 33), S(8, 40, 12, 27)], segs=6, mat="accent")
    for sx in (1,):
        p = shell(s, [S(60, 30, 20, -2, x=30), S(120, 22, 15, -3, x=36), S(170, 11, 8, -4, x=32), S(200, 1.5, 1.5, -5, x=24)], segs=6)
        s.sym(p)
        q = blade(s, [(70, 0), (150, 0), (96, 16)], 2.4, at=(34, 0, 5), mat="trim")
        s.sym(q)
    s.ellipsoid((9, 9, 9), at=(0, 112, -2), segs=8, rings=5, mat="glow")
    s.hp("beam", (0, 120, -2), (0, 1, 0), 6)
    for i in range(7):
        t = i / 6
        y = -130 + 190 * t
        hw = 0.5 * (120 + 50 * math.sin(math.pi * (0.1 + 0.75 * t))) * (1.0 if t < 0.75 else 0.75)
        spine(s, (hw * 0.93, y, 6), (1, -0.5, 0.25), 34 - 10 * t, 5, sym=True)
    legs(s, 3, -90, 20, 62, -4, 96, 26, 6.2, fan=(30, -50), reach=0.25, droop=1.0)
    eyes(s, 96, 9, 30, 3.6, n=4)
    for y, x, z, sz in ((60, 26, 17, 6), (20, 48, 28, 6.5), (-30, 60, 33, 7), (-80, 52, 30, 6.5), (-120, 30, 24, 6),
                        (-30, 24, 36, 6), (-80, 20, 36, 6)):
        thorn(s, x, y, z, sz, sym=True)
    thorn(s, 0, 30, 30, 7)
    thorn(s, 0, -128, 27, 7)
    dorsal(s, -130, -100, 28, 36, 3, 24, 3.2)
    s.hp("bay", (0, -40, -22), (0, 0, -1), 14)
    spinneret(s, 0, -156, 4, 9)
    spinneret(s, 28, -146, 4, 6.5, sym=True)
    spinneret(s, 52, -130, 4, 5, sym=True)
    s.meta["role"] = "capital"


def battleship(s):
    # the tarantula: heavy, hunched, thick legs curled forward
    abdomen(s, -215, 0, 176, 136, z=14, segs=12, rings=11, band=(0.38, 0.5))
    thorax(s, -20, 170, 128, 72, segs=8, n=1.6)
    shell(s, [S(-30, 50, 40, 4), S(6, 56, 44, 4)], segs=6, mat="trim")
    legs(s, 4, -10, 110, 50, 2, 150, 62, 10.5, fan=(58, -48), reach=0.55, droop=0.95)
    fang(s, 22, 150, -10, 62, 8.5, kind="")
    fang(s, 9, 160, -16, 40, 5.0, kind="", inward=0.5, drop=0.5)
    s.ellipsoid((9, 9, 9), at=(0, 176, -10), segs=8, rings=5, mat="glow")
    s.hp("beam", (0, 186, -10), (0, 1, 0), 8)
    eyes(s, 150, 16, 44, 6.5, n=4)
    for y, x, z, sz in ((120, 22, 26, 9), (80, 40, 34, 10), (40, 44, 36, 10), (-50, 50, 60, 11), (-100, 60, 66, 11),
                        (-150, 50, 58, 10), (-100, 24, 82, 10), (-150, 20, 72, 10)):
        thorn(s, x, y, z, sz, sym=True)
    for y, z in ((64, 38), (0, 40), (-50, 76)):
        thorn(s, 0, y, z, 11)
    dorsal(s, -200, -60, 34, 84, 7, 52, 6)
    for i in range(5):
        t = i / 4
        spine(s, (74 - 30 * abs(t - 0.4), -170 + 110 * t, 40 + 20 * t), (1, -0.6, 0.7), 44, 5.5, sym=True)
    for i in range(4):
        sac(s, 36, -170 + i * 38, -40 + 5 * abs(i - 1.5), 15, sym=True)
    s.hp("bay", (0, 40, -30), (0, 0, -1), 20)
    spinneret(s, 0, -222, 14, 15)
    spinneret(s, 36, -206, 22, 10, sym=True)
    spinneret(s, 36, -206, -10, 10, sym=True)
    spinneret(s, 70, -180, 12, 7.5, sym=True)
    spinneret(s, 0, -214, -24, 8)
    s.meta["role"] = "capital"


def dreadnought(s):
    # the broodmother: three swelling abdomen lobes, a maw of four fangs round a beam throat
    lobes = [(-290, -150, 250, 190, 16), (-170, -50, 200, 150, 10), (-70, 40, 150, 112, 6)]
    for i, (y0, y1, w, h, z) in enumerate(lobes):
        abdomen(s, y0, y1, w, h, z=z, segs=12, rings=8, band=(0.42, 0.56), peak=0.85)
    thorax(s, 20, 270, 150, 84, segs=8, n=1.6)
    legs(s, 5, -20, 190, 56, 0, 200, 76, 12, fan=(60, -52), reach=0.5, droop=0.9)
    for k, (x, z) in enumerate(((30, 12), (30, -26))):
        fang(s, x, 244, z, 76, 9.5, kind="", inward=0.75, drop=0.12 if z > 0 else -0.12)
    s.ellipsoid((15, 15, 15), at=(0, 268, -6), segs=8, rings=5, mat="glow")
    s.torus(24, 5, at=(0, 262, -6), segs=8, rsegs=5, mat="trim", smooth=0.0)
    s.hp("beam", (0, 286, -6), (0, 1, 0), 12)
    eyes(s, 236, 22, 56, 8, n=4)
    for y, x, z, sz in ((200, 26, 30, 11), (150, 46, 40, 12), (100, 50, 42, 12), (56, 40, 40, 12), (0, 46, 56, 12),
                        (-40, 52, 52, 12), (-100, 66, 74, 13), (-140, 70, 68, 13), (-210, 86, 92, 14), (-250, 80, 84, 13),
                        (-210, 40, 108, 13)):
        thorn(s, x, y, z, sz, sym=True)
    for y, z in ((126, 44), (-6, 66)):
        thorn(s, 0, y, z, 13)
    dorsal(s, -270, -170, 70, 118, 5, 70, 8)
    dorsal(s, -150, -70, 62, 86, 4, 54, 7)
    dorsal(s, -40, 20, 50, 62, 3, 40, 6)
    for y0, y1, x, z, r, n in ((-270, -170, 96, -30, 17, 4), (-150, -70, 78, -24, 14, 3), (-50, 10, 60, -18, 11, 3)):
        for i in range(n):
            sac(s, x - 8 * abs(i - (n - 1) / 2), y0 + (y1 - y0) * i / (n - 1), z, r, sym=True)
    for x, y in ((0, 100), (40, -110), (-40, -110)):
        s.hp("bay", (x, y, -50), (0, 0, -1), 24)
    spinneret(s, 0, -300, 16, 20)
    spinneret(s, 50, -282, 40, 13, sym=True)
    spinneret(s, 50, -282, -14, 13, sym=True)
    spinneret(s, 92, -250, 14, 10, sym=True)
    spinneret(s, 0, -288, -34, 11)
    spinneret(s, 0, -288, 64, 10)
    spinneret(s, 76, -150, -30, 8, sym=True)
    s.meta["role"] = "capital"


def carrier(s):
    # the hive: a long spine with flat arms spread wide and web decks strung between them
    shell(s, [S(-250, 40, 30), S(-200, 92, 64, 4), S(-80, 76, 54, 4), S(60, 70, 46, 2), S(170, 56, 36), S(235, 24, 16, -2),
              S(262, 3, 3, -4)], segs=8)
    shell(s, [S(-190, 50, 20, 30), S(-130, 56, 20, 28), S(-90, 40, 16, 26)], segs=6, mat="accent")
    tips = []
    ys = (190, 110, 20, -70, -160)
    for i, y in enumerate(ys):
        ln = 118 - 12 * abs(i - 2)
        pts = [(26, y, 0), (26 + ln * 0.4, y + 6, 26), (26 + ln * 0.85, y + 14, 10), (26 + ln, y + 30, -8)]
        leg(s, pts, 8.5, segs=6)
        tips.append(pts[2])
    for side in (1, -1):
        for i in range(len(ys) - 1):
            a, b = Vector(tips[i]), Vector(tips[i + 1])
            a.x *= side
            b.x *= side
            hub = ((a + b) / 2)
            hub.x = side * 30
            hub.z = -2
            web(s, hub, [a, b], rings=(0.25, 0.45, 0.65, 0.85, 1.0), w=1.3, closed=False, sag=0.1)
            s.hp("bay", (side * 62, hub.y, -10), (0, 0, -1), 16)
    s.hp("bay", (0, 60, -24), (0, 0, -1), 18)
    s.hp("bay", (0, -60, -28), (0, 0, -1), 18)
    fang(s, 10, 236, -4, 34, 4.5, kind="")
    eyes(s, 226, 8, 22, 3.6, n=4)
    for y, x, z, sz in ((150, 16, 20, 7), (40, 22, 26, 8), (-50, 24, 30, 8), (-150, 30, 34, 8)):
        thorn(s, x, y, z, sz, sym=True)
    thorn(s, 0, 100, 25, 8)
    dorsal(s, -230, -60, 34, 32, 6, 40, 5)
    spinneret(s, 0, -258, 2, 13)
    spinneret(s, 30, -244, 14, 9, sym=True)
    spinneret(s, 30, -244, -12, 9, sym=True)
    spinneret(s, 0, -246, -24, 7)
    s.meta["role"] = "capital"


def mothership(s):
    """The Skethra nest-queen: a vast armoured spider. Eight colossal legs arch over a web cradle where
    new ships are spun; the abdomen is ridged with spines and hung with brood sacs."""
    abdomen(s, -640, 20, 500, 420, z=40, segs=16, rings=14, band=(0.36, 0.44), n=1.7, peak=0.8)
    # second, thinner marking band further aft
    shell(s, [S(-470, 458, 384, 75, 1.7, 1, 0.75), S(-440, 478, 402, 78, 1.7, 1, 0.75)], segs=16, mat="accent")
    thorax(s, -40, 470, 330, 190, segs=10, n=1.7)
    shell(s, [S(-70, 130, 110, 10), S(30, 150, 120, 10)], segs=8, mat="trim")
    # armour shards over the thorax
    for x, y, z, k in ((60, 150, 70, 1.0), (96, 60, 62, 0.85), (40, 280, 56, 0.7)):
        blade(s, [(-90 * k, 0), (70 * k, 0), (-50 * k, 62 * k)], 9, at=(x, y, z), mat="hull", sym=True, rot=(0, 18, 0))
    feet = legs(s, 4, 30, 330, 130, 10, 470, 210, 30, fan=(64, -44), reach=0.5, droop=1.05, squash=1.6)
    # web cradle hung under the front legs: an eight-spoke wheel of silk where new hulls are spun
    hub = Vector((0, 520, -170))
    tips = [hub + Vector((math.cos(TAU * (i + 0.5) / 8) * 230, math.sin(TAU * (i + 0.5) / 8) * 200, 26)) for i in range(8)]
    web(s, hub, tips, rings=(0.2, 0.4, 0.6, 0.8, 1.0), w=3.6, sag=0.1)
    for f in feet[:2]:
        for sx in (1, -1):
            a = Vector((f[0] * sx, f[1], f[2]))
            near = min(tips, key=lambda t: (t - a).length)
            s.beam(a, near, 3.0, mat="special")
    s.ellipsoid((14, 14, 14), at=hub, segs=6, rings=4, mat="glow")
    s.hp("dock", (0, 520, -190), (0, 0, -1), 60)
    s.hp("build", (0, 520, -170), (0, 0, -1), 60)
    fang(s, 60, 420, -30, 170, 24, kind="")
    fang(s, 24, 446, -50, 110, 14, kind="", inward=0.5, drop=0.55)
    s.ellipsoid((26, 26, 26), at=(0, 474, -24), segs=8, rings=5, mat="glow")
    s.hp("beam", (0, 500, -24), (0, 1, 0), 22)
    eyes(s, 420, 46, 118, 17, n=4)
    eyes(s, 380, 78, 70, 10, n=2)
    for y, x, z, sz in ((330, 60, 72, 22), (230, 100, 92, 24), (120, 116, 96, 24), (-150, 150, 190, 26),
                        (-300, 190, 210, 28), (-460, 170, 196, 26), (-300, 70, 262, 26), (-460, 60, 240, 26)):
        thorn(s, x, y, z, sz, sym=True)
    dorsal(s, -600, -120, 110, 270, 9, 150, 17)
    for i in range(7):
        t = i / 6
        spine(s, (226 - 70 * abs(t - 0.45), -540 + 420 * t, 120 + 50 * math.sin(math.pi * t)), (1, -0.5, 0.8),
              120 - 30 * abs(t - 0.5), 14, sym=True)
    for i in range(6):
        t = i / 5
        sac(s, 150 + 40 * math.sin(math.pi * t), -520 + 400 * t, -120 + 20 * abs(t - 0.5), 44 - 10 * abs(t - 0.5), sym=True)
    for i in range(4):
        sac(s, 50, -470 + 110 * i, -170, 36, sym=True)
    s.hp("bay", (0, 200, -90), (0, 0, -1), 50)
    s.hp("bay", (0, -40, -100), (0, 0, -1), 50)
    spinneret(s, 0, -660, 40, 48)
    spinneret(s, 110, -620, 110, 30, sym=True)
    spinneret(s, 110, -620, -20, 30, sym=True)
    spinneret(s, 200, -540, 40, 22, sym=True)
    spinneret(s, 0, -630, -80, 26)
    spinneret(s, 0, -630, 170, 24)
    for x, y, z in ((0, 300, 100), (160, 0, 60), (0, -300, 262)):
        s.hp("light", (x, y, z), (0, 0, 1), 6, sym=True)
    s.meta["role"] = "mothership"


# ------------------------------------------------------------------ support ships
def collector(s):
    # the tick: a swollen cargo sac behind a small head, two grasping arms
    abdomen(s, -32, 6, 34, 24, z=2, segs=10, rings=8, band=(0.3, 0.62), peak=0.9)
    thorax(s, 2, 24, 16, 9, segs=6)
    tip = pincer(s, (6, 16, -1), (15, 24, 1), (12, 33, -1), 1.6, 9)
    s.hp("mine", (0, tip[1] + 2, -1), (0, 1, 0), 2.5)
    legs(s, 3, -2, 12, 8, 0, 17, 6, 1.2, fan=(30, -60), segs=5)
    eyes(s, 21.5, 2.2, 5, 0.9, n=3)
    s.hp("dock", (0, -12, 14.5), (0, 0, 1), 4)
    spinneret(s, 0, -33.5, 2, 3.4)
    s.hp("light", (9, -14, 9), (0, 0, 1), 0.8, sym=True)
    s.meta["role"] = "support"


def refinery(s):
    # cocoon foundry: silk-wrapped vats slung from arms either side of a spine
    shell(s, [S(-110, 30, 26), S(-80, 62, 50, 4), S(-10, 52, 42, 4), S(50, 44, 34, 2), S(92, 22, 16), S(108, 3, 3, -2)], segs=8)
    shell(s, [S(-74, 36, 14, 25), S(-40, 40, 14, 24), S(-16, 26, 10, 22)], segs=6, mat="accent")
    for i, y in enumerate((60, 0, -60)):
        r = 24 + 4 * (i == 1)
        x = 68 + 6 * (i == 1)
        leg(s, [(18, y, 4), (x * 0.6, y + 4, 34), (x, y, 22)], 5, segs=6, claw=False)
        e = s.ellipsoid((r, r * 1.3, r), at=(x, y, -6), segs=10, rings=7, mat="special", smooth=0.0)
        s.sym(e)
        t = s.torus(r * 0.98, 2.2, at=(x, y, -6), segs=10, rsegs=4, mat="trim", smooth=0.0)
        s.sym(t)
        for k in (-1, 1):
            c = s.beam((x + k * r * 0.55, y, 20), (x + k * r * 0.7, y, -6 + r * 0.55), 1.6, mat="trim")
            s.sym(c)
    s.hp("dock", (74, 0, -40), (0, 0, -1), 10, sym=True)
    eyes(s, 88, 6, 14, 2.4, n=3)
    fang(s, 6, 96, -3, 16, 2.2, kind="")
    thorn(s, 14, 30, 19, 5, sym=True)
    dorsal(s, -96, -20, 26, 26, 4, 34, 4.5)
    for y in (-50, 10):
        spine(s, (0, y, 24), (0, 0, 1), 46, 5, mat="hull")
        s.ellipsoid((3, 3, 3), at=(0, y, 70), segs=6, rings=4, mat="glow")
    spinneret(s, 14, -114, 2, 9, sym=True)
    s.hp("light", (0, -50, 72), (0, 0, 1), 2)
    s.meta["role"] = "support"


def research(s):
    # the seer: a many-eyed orb in a crown of sensing spines
    s.ellipsoid((52, 60, 52), at=(0, 60, 0), segs=10, rings=8, mat="hull", smooth=0.0)
    s.ellipsoid((30, 30, 30), at=(0, 100, 0), segs=8, rings=6, mat="glass", smooth=0.0)
    for i in range(8):
        a = TAU * i / 8
        x, z = math.cos(a) * 34, math.sin(a) * 34
        s.ellipsoid((7, 7, 7), at=(x, 104, z), segs=6, rings=4, mat="glow")
    s.torus(70, 7, at=(0, 40, 0), segs=12, rsegs=5, mat="trim", smooth=0.0)
    for i in range(12):
        a = TAU * (i + 0.5) / 12
        d = Vector((math.cos(a), 0.25 if i % 2 else -0.15, math.sin(a)))
        p = Vector((math.cos(a) * 70, 40, math.sin(a) * 70))
        L = 86 if i % 2 else 52
        spine(s, p, d, L, 5.5, mat="hull")
        q = p + d.normalized() * L
        s.ellipsoid((3.2, 3.2, 3.2), at=q, segs=6, rings=4, mat="glow")
        if i % 3 == 0:
            s.beam((math.cos(a) * 46, 44, math.sin(a) * 46), p, 4, mat="trim")
    abdomen(s, -130, 20, 60, 60, z=0, segs=8, rings=8, band=(0.5, 0.62), belly=1.0, arch=0.0, peak=1.3)
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        spine(s, (math.cos(a) * 20, -60, math.sin(a) * 20), (math.cos(a), -1.2, math.sin(a)), 60, 4)
    s.hp("dock", (0, 20, -56), (0, 0, -1), 10)
    spinneret(s, 0, -134, 0, 9)
    s.hp("light", (0, 60, 54), (0, 0, 1), 2)
    s.meta["role"] = "support"


def repair(s):
    # the weaver: long forearms that spin patches of silk armour
    abdomen(s, -34, 2, 24, 20, z=1, segs=8, rings=7)
    thorax(s, -2, 24, 17, 10, segs=6)
    for sx in (1,):
        pts = [(6, 14, 0), (17, 20, 5), (19, 34, 2), (11, 42, -1)]
        leg(s, pts, 1.7, segs=5)
    s.hp("repair", (11, 42, -1), (0, 1, 0), 1.5, sym=True)
    legs(s, 2, -4, 6, 7, 0, 18, 6, 1.3, fan=(10, -55), segs=5)
    s.torus(7, 2.6, at=(0, -14, 12), axis="x", segs=10, rsegs=5, mat="special", smooth=0.0)
    s.cyl(2.0, 9, at=(0, -14, 12), axis="x", segs=6, mat="trim", smooth=0.0)
    eyes(s, 21, 2.6, 5.5, 1.0, n=3)
    s.hp("dock", (0, 4, -6), (0, 0, -1), 4)
    spinneret(s, 5, -35, 1, 2.6, sym=True)
    s.hp("light", (0, -14, 16), (0, 0, 1), 0.8)
    s.meta["role"] = "support"


def salvager(s):
    # the scavenger crab: wide shell, two heavy pincers, tow thread between them
    shell(s, [S(-20, 9, 6), S(-12, 20, 11, 1), S(2, 22, 12, 1), S(13, 13, 7), S(19, 4, 3, -0.5)], segs=8)
    shell(s, [S(-12, 11, 4, 5.6), S(-4, 13, 4.4, 6.0), S(4, 8, 3, 5.2)], segs=6, mat="accent")
    tip = pincer(s, (8, 8, 0), (17, 13, 2), (14, 21, 0), 2.0, 9)
    s.hp("tractor", (0, 22, 0), (0, 1, 0), 2.5)
    legs(s, 3, -12, 2, 9, 0, 13, 4.5, 1.0, fan=(10, -60), segs=5)
    eyes(s, 16.5, 2.0, 4.5, 0.8, n=3)
    spine(s, (0, -8, 6), (0, -0.4, 1), 6, 1.0)
    spinneret(s, 0, -21, 0.5, 2.4)
    spinneret(s, 6.5, -18, 0.5, 1.6, sym=True)
    s.meta["role"] = "support"


def freighter(s):
    # pack carrier: cocoons strapped along a spine between a head and a drive bulb
    thorax(s, 60, 106, 34, 20, segs=6)
    shell(s, [S(-70, 14, 12), S(66, 14, 12)], segs=6, mat="trim")
    abdomen(s, -106, -58, 44, 36, z=0, segs=8, rings=6, band=(0.4, 0.58))
    for i in range(5):
        y = 46 - i * 25
        for z, r in ((9, 11.5), (-9, 11.5)):
            e = s.ellipsoid((r, 11.5, r * 0.9), at=(15.5, y, z), segs=8, rings=5, mat="special", smooth=0.0)
            s.sym(e)
        t = s.torus(20, 1.6, at=(0, y, 0), segs=8, rsegs=4, mat="trim", smooth=0.0, squash=1.0)
        t.scale(1.35, 1.0, 1.0)
    legs(s, 2, 66, 92, 12, 0, 26, 9, 2.0, fan=(50, -30), segs=5, reach=0.4)
    eyes(s, 100, 4, 10, 1.9, n=3)
    fang(s, 4.5, 102, -2.5, 12, 1.6, kind="")
    thorn(s, 0, 80, 9, 4)
    s.hp("dock", (0, 0, -22), (0, 0, -1), 8)
    spinneret(s, 10, -108, 0, 6.5, sym=True)
    s.hp("light", (0, -80, 19), (0, 0, 1), 1.5)
    s.meta["role"] = "support"


def constructor(s):
    # the loom: six arms open forward round a web where new hulls are spun
    abdomen(s, -78, -6, 58, 50, z=0, segs=10, rings=8, belly=1.0, arch=0.0)
    thorax(s, -12, 30, 40, 34, segs=6, belly=1.0)
    tips = []
    for i in range(6):
        a = TAU * (i + 0.5) / 6
        c, sn = math.cos(a), math.sin(a)
        pts = [(c * 14, 8, sn * 14), (c * 46, 22, sn * 46), (c * 52, 58, sn * 52), (c * 40, 76, sn * 40)]
        leg(s, pts, 4.2, segs=6, sym=False)
        tips.append((c * 43, 70, sn * 43))
    web(s, (0, 66, 0), tips, rings=(0.3, 0.55, 0.8, 1.0), w=1.0)
    s.ellipsoid((5, 5, 5), at=(0, 66, 0), segs=6, rings=4, mat="glow")
    s.hp("build", (0, 72, 0), (0, 1, 0), 30)
    eyes(s, 26, 8, 12, 2.2, n=3)
    dorsal(s, -66, -24, 18, 26, 3, 22, 3)
    spinneret(s, 12, -80, 0, 7, sym=True)
    for a in (0.25, 0.75):
        s.hp("light", (math.cos(TAU * a) * 26, -40, math.sin(TAU * a) * 26), (0, 0, 1), 1.5)
    s.meta["role"] = "support"


def probe(s):
    s.ellipsoid((1.5, 1.9, 1.5), at=(0, 0, 0), segs=6, rings=4, mat="hull", smooth=0.0)
    s.ellipsoid((0.7, 0.7, 0.7), at=(0, 1.6, 0), segs=6, rings=4, mat="glow")
    for i in range(6):
        a = TAU * i / 6
        c, sn = math.cos(a), math.sin(a)
        leg(s, [(c * 1.0, 0, sn * 1.0), (c * 3.0, 0.9, sn * 3.0), (c * 4.4, -0.8, sn * 4.4)], 0.28, segs=4, sym=False,
            knuckle=False, squash=1.0)
    spinneret(s, 0, -2.3, 0, 0.6)
    s.meta["role"] = "support"


def dropship(s):
    # brood pod: an armoured beetle shell, legs folded underneath to grip a hull
    shell(s, [S(-21, 10, 7), S(-12, 24, 14, 1, 1.7, 1, 0.45), S(4, 26, 15, 1, 1.7, 1, 0.45), S(15, 17, 10, 0.5, 1.6, 1, 0.5),
              S(22, 5, 3, -1)], segs=8)
    shell(s, [S(-12, 15, 5, 6.5), S(-2, 17, 5.4, 6.9), S(8, 11, 4, 5.6)], segs=6, mat="accent")
    for i, y in enumerate((10, 0, -10)):
        leg(s, [(9, y, -1), (16, y + 2, 2), (15, y + 3, -6), (8, y + 4, -8.5)], 1.3, segs=5)
    eyes(s, 19, 1.6, 6, 1.0, n=3)
    fang(s, 2.5, 20, -1.5, 5, 0.8, kind="")
    thorn(s, 0, 2, 8.2, 2.4)
    s.hp("dock", (0, 0, -5), (0, 0, -1), 6)
    spinneret(s, 6, -22, 1.5, 2.2, sym=True)
    spinneret(s, 9.5, -17, -1.5, 1.5, sym=True)
    s.meta["role"] = "support"


def turret_platform(s):
    # spine nest: a faceted core in a star of barbs with one heavy thorn gun
    s.ellipsoid((9, 9, 7), at=(0, 0, 0), segs=8, rings=6, mat="hull", smooth=0.0)
    s.torus(10, 1.8, at=(0, 0, 0), axis="z", segs=8, rsegs=4, mat="accent", smooth=0.0)
    for i in range(6):
        a = TAU * i / 6
        c, sn = math.cos(a), math.sin(a)
        leg(s, [(c * 7, sn * 7, 0), (c * 14, sn * 14, 4), (c * 19, sn * 19, -3)], 1.7, segs=5, sym=False, knuckle=False)
    thorn(s, 0, 0, 6.0, 6.5)
    spine(s, (0, 0, -6), (0, 0, -1), 14, 2.4)
    s.ellipsoid((1.6, 1.6, 1.6), at=(0, 0, -20), segs=6, rings=4, mat="glow")
    s.meta["role"] = "structure"


def sensor_array(s):
    # the listening web: a wheel of silk on eight spines, a watcher at the hub
    s.ellipsoid((4.5, 6, 4.5), at=(0, 0, 0), segs=6, rings=5, mat="hull", smooth=0.0)
    s.ellipsoid((2.2, 2.2, 2.2), at=(0, 5, 0), segs=6, rings=4, mat="glow")
    tips = []
    for i in range(8):
        a = TAU * (i + 0.5) / 8
        c, sn = math.cos(a), math.sin(a)
        R = 36 if i % 2 == 0 else 30
        leg(s, [(c * 3.5, 0, sn * 3.5), (c * R * 0.55, 5, sn * R * 0.55), (c * R, 0, sn * R * 0.64)], 1.1, segs=4, sym=False,
            knuckle=False, squash=1.0)
        tips.append((c * R * 0.97, 0.4, sn * R * 0.62))
    web(s, (0, 3, 0), tips, rings=(0.3, 0.5, 0.7, 0.9), w=0.32, sag=0.12)
    spine(s, (0, -5, 0), (0, -1, 0), 10, 1.4)
    s.hp("engine", (0, -6, 0), (0, -1, 0), 1.0)
    s.meta["role"] = "structure"


# ------------------------------------------------------------------ specialist hulls
def _frigate_body(s, fangs=True, leg_pairs=4, back=True):
    """The frigate's shared body: abdomen, thorax, legs, eyes and drives."""
    abdomen(s, -44, 6, 27, 21, z=2.0, segs=10, rings=9)
    thorax(s, 2, 40, 19, 11, segs=8)
    shell(s, [S(-1, 7, 6, 0.5), S(5, 8, 7, 0.5)], segs=6, mat="trim")
    if leg_pairs:
        legs(s, leg_pairs, 6, 28, 7.5, 0.5, 29, 10.5, 1.7, reach=0.5)
    if fangs:
        fang(s, 3.4, 36, -1.5, 13, 1.3)
    eyes(s, 35.5, 2.2, 6.5, 1.1, n=4)
    if back:
        dorsal(s, -36, -8, 9.5, 13.0, 5, 9.0, 1.1)
    spinneret(s, 0, -45.5, 2.0, 3.2)
    spinneret(s, 6.5, -41, 0.5, 2.0, sym=True)
    spinneret(s, 0, -42.5, -4.0, 1.6)
    s.meta["role"] = "frigate"


def quills(s, x, y, z, sz, sym=False, up=1, n=5):
    """Flak nest: a fan of short barbed quills round a burning eye."""
    def one(x):
        s.cyl(sz * 0.75, sz * 0.3, at=(x, y, z + up * sz * 0.15), axis="z", r2=sz * 0.5, segs=6, mat="trim", smooth=0.0)
        s.ellipsoid((sz * 0.34, sz * 0.34, sz * 0.34), at=(x, y, z + up * sz * 0.42), segs=6, rings=4, mat="glow")
        for i in range(n):
            a = math.radians(-60 + 120 * i / (n - 1))
            d = (math.sin(a) * 0.8, 0.45, up * 0.75)
            s.tube((x + d[0] * sz * 0.3, y + d[1] * sz * 0.2, z + up * sz * 0.3),
                   (x + d[0] * sz * 1.5, y + d[1] * sz * 1.9, z + d[2] * sz * 1.5 + up * sz * 0.2), sz * 0.13, r2=0.01,
                   segs=4, mat="trim", smooth=0.0)
        s.hp("turret", (x, y, z + up * sz * 0.5), (0, 0, up), sz)
    one(x)
    if sym:
        one(-x)


def flak_frigate(s):
    """Flak frigate: the bristleback. Its whole back is a bed of barbed quills."""
    _frigate_body(s, back=False)
    quills(s, 0, 26, 4.4, 4.4)
    quills(s, 6.0, 13, 4.0, 3.8, sym=True)
    quills(s, 0, -6, 12.4, 5.4)
    quills(s, 8.5, -18, 9.0, 4.6, sym=True)
    quills(s, 0, -30, 11.0, 5.0)
    quills(s, 0, 12, -4.6, 3.6, up=-1)
    for y, z in ((-12, 12.6), (-24, 12.4), (-36, 9.0)):
        for sx in (-1, 1):
            spine(s, (sx * 3.5, y, z), (sx * 0.5, -0.3, 1), 5.0, 0.7)
    sac(s, 9.5, -24, -5.0, 3.2, sym=True)


def lance_frigate(s):
    """Lance frigate: the stinger. A spear prow with the beam running down its length."""
    _frigate_body(s, fangs=False)
    shell(s, [S(30, 8, 6.5, -0.5), S(46, 6.5, 5, -1.0), S(64, 4.0, 3.2, -1.4), S(86, 0.5, 0.5, -1.8)], segs=6, mat="trim")
    blade(s, [(34, 0), (70, 0), (42, 8)], 0.9, at=(0, 0, 1.4), mat="trim")
    blade(s, [(34, 0), (66, 0), (42, -6)], 0.9, at=(0, 0, -3.4), mat="trim")
    for y in (44, 54, 64):
        s.torus(5.4 - (y - 44) * 0.12, 0.7, at=(0, y, -1.2), segs=6, rsegs=4, mat="glow", smooth=0.0)
    s.ellipsoid((1.2, 2.2, 1.2), at=(0, 86, -1.8), segs=6, rings=4, mat="glow")
    s.hp("beam", (0, 88, -1.8), (0, 1, 0), 3.0)
    sac(s, 7.0, 8, 5.2, 3.0, sym=True)
    sac(s, 9.5, -24, -5.0, 3.2, sym=True)
    thorn(s, 7.5, -16, 9.2, 2.6, sym=True)


def support_frigate(s):
    """Support frigate: the silk-tender. Web cradles on outstretched arms hold strike craft while she mends them."""
    _frigate_body(s, leg_pairs=0, back=False)
    for sx in (1, -1):
        for y in (-18, 14):
            hub = (sx * 26, y, 4)
            tips = []
            for i in range(5):
                a = TAU * i / 5 + 0.3
                tips.append((hub[0] + math.cos(a) * 9, hub[1] + math.sin(a) * 9, hub[2] + 2.5))
            leg(s, [(sx * 6, y, 1), (sx * 16, y, 8), hub], 3.0, segs=5, sym=False, claw=False)
            for tpt in tips:
                s.tube(hub, tpt, 1.1, r2=0.15, segs=4, mat="trim", smooth=0.0)
            web(s, hub, tips, rings=(0.5, 1.0), w=0.35)
            s.ellipsoid((1.6, 1.6, 1.0), at=hub, segs=6, rings=4, mat="glow")
            s.hp("dock", (hub[0], hub[1], hub[2] + 3), (0, 0, 1), 4)
    tip = pincer(s, (5, 30, -2), (15, 40, -4), (12, 52, -4), 1.6, 6.0)
    s.sym(s.ellipsoid((1.3, 1.3, 1.3), at=tip, segs=6, rings=4, mat="glow"))
    s.hp("repair", tip, (0, 1, 0), 1.5, sym=True)
    sac(s, 6.0, -10, 11.0, 3.6, sym=True)
    sac(s, 0, -24, 12.0, 4.0)
    thorn(s, 0, 27, 4.4, 2.2)


def web_frigate(s):
    """Web frigate: the weaver. Four long forelegs hold a net open ahead of her."""
    _frigate_body(s, fangs=False, leg_pairs=2)
    tips = []
    for (x, z) in ((30, 20), (34, -14), (-34, -14), (-30, 20)):
        sx = 1 if x > 0 else -1
        pts = [(sx * 7, 30, z * 0.1), (x * 0.7, 40, z * 0.6), (x, 58, z), (x * 0.86, 74, z * 0.86)]
        leg(s, pts, 2.0, segs=5, sym=False)
        tips.append(pts[-1])
    web(s, (0, 70, 2), tips, rings=(0.25, 0.5, 0.75, 1.0), w=0.6)
    s.ellipsoid((2.6, 2.6, 2.6), at=(0, 70, 2), segs=6, rings=4, mat="glow")
    s.hp("special", (0, 72, 2), (0, 1, 0), 20)
    s.hp("tractor", (0, 72, 2), (0, 1, 0), 3)
    sac(s, 9.5, -24, -5.0, 3.2, sym=True)
    thorn(s, 7.5, -16, 9.2, 2.6, sym=True)


def gunship(s):
    """Gunship corvette: the pouncer. Three weapon nests carried high on raised limbs."""
    abdomen(s, -15, 0.5, 9.0, 6.6, z=0.4, segs=8, rings=7)
    thorax(s, -1, 12, 8.4, 4.2)
    legs(s, 3, -1.0, 7.5, 2.6, 0.2, 9.0, 3.0, 0.56, reach=0.4, segs=5)
    eyes(s, 10.2, 0.8, 2.6, 0.42, n=3)
    for (x, y, z) in ((6.5, 1.0, 5.0), (-6.5, 1.0, 5.0), (0, -7.0, 7.2)):
        leg(s, [(x * 0.3, y, 1.5), (x * 0.9, y - 0.6, z * 0.75), (x, y, z)], 0.8, segs=5, sym=False, claw=False)
        thorn(s, x, y, z, 1.7)
    thorn(s, 0, 4.0, -1.8, 1.3, up=-1)
    spinneret(s, 0, -15.6, 0.4, 1.3)
    spinneret(s, 2.6, -13.6, 0.2, 0.8, sym=True)
    s.meta["role"] = "corvette"


def _egg(s, at, r, barbs=6):
    x, y, z = at
    s.ellipsoid((r, r * 1.15, r), at=at, segs=6, rings=4, mat="glass", smooth=0.0)
    s.torus(r * 0.98, r * 0.16, at=at, segs=6, rsegs=4, mat="trim", smooth=0.0)
    for i in range(barbs):
        a = TAU * i / barbs
        el = 0.55 if i % 2 else -0.55
        d = (math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
        s.tube((x + d[0] * r * 0.8, y + d[1] * r * 0.8, z + d[2] * r * 0.8),
               (x + d[0] * r * 1.9, y + d[1] * r * 1.9, z + d[2] * r * 1.9), r * 0.15, r2=0.01, segs=4, mat="trim", smooth=0.0)


def minelayer(s):
    """Minelayer corvette: the egg-layer. A swollen abdomen with a clutch of barbed eggs under the tail."""
    abdomen(s, -19, 0.5, 12.5, 9.6, z=1.0, segs=8, rings=7, band=(0.3, 0.42))
    thorax(s, -1, 12, 7.0, 4.0)
    legs(s, 3, -1.0, 8.0, 2.6, 0.2, 9.5, 3.2, 0.56, reach=0.45, segs=5)
    fang(s, 1.2, 10.5, -0.5, 4.0, 0.42, kind="")
    eyes(s, 10.2, 0.8, 2.3, 0.4, n=3)
    for (x, y, z, r) in ((2.6, -9, -3.6, 1.7), (-2.6, -9, -3.6, 1.7), (0, -14, -3.2, 1.8), (2.4, -18.5, -1.6, 1.5),
                         (-2.4, -18.5, -1.6, 1.5)):
        _egg(s, (x, y, z), r, barbs=4)
    s.hp("mine", (0, -21, -2), (0, -1, 0), 1.5)
    thorn(s, 0, 4.0, 2.0, 1.2)
    spinneret(s, 3.4, -17.5, 2.6, 1.0, sym=True)
    s.meta["role"] = "corvette"


def missile_destroyer(s):
    """Missile destroyer: the broodmother. Rows of launch quills stand over sacs of seeker-young."""
    abdomen(s, -80, -6, 40, 30, z=2.0, segs=10, rings=9, band=(0.5, 0.6))
    thorax(s, -12, 44, 26, 15, segs=8)
    legs(s, 4, -10, 26, 10, 0.5, 40, 11, 2.2, fan=(40, -62), droop=0.6)
    fang(s, 5, 40, -2.5, 15, 1.5, kind="")
    eyes(s, 38.5, 3.4, 9, 1.4, n=4)
    for i, y in enumerate((-18, -30, -42, -54, -66)):
        k = 1.0 - abs(i - 1.5) * 0.12
        for sx in (1, -1):
            base = (sx * 9 * k, y, 14.5 * k + 2)
            spine(s, base, (sx * 0.45, 0.15, 1), 13 * k, 1.5)
            s.ellipsoid((2.0, 2.0, 2.0), at=base, segs=6, rings=4, mat="glow")
            sac(s, sx * 15.5 * k, y, 8.5 * k, 3.4 * k)
        s.hp("torpedo", (9 * k, y, 22 * k), (0, 0, 1), 2.5, sym=True)
    thorn(s, 7, 24, 6.0, 3.0, sym=True)
    thorn(s, 0, 6, 8.4, 3.2)
    thorn(s, 0, -40, -11.0, 3.4, up=-1)
    s.hp("bay", (0, -6, -8), (0, 0, -1), 6)
    spinneret(s, 0, -82, 2, 5.0)
    spinneret(s, 10, -75, 0, 3.2, sym=True)
    s.meta["role"] = "capital"


def mine(s):
    """Egg mine: an amber egg in a cage of barbs."""
    _egg(s, (0, 0, 0), 1.15, barbs=10)
    s.ellipsoid((0.5, 0.5, 0.5), at=(0, 0, 0), segs=6, rings=4, mat="glow")
    s.meta["role"] = "structure"


def drone(s):
    """Hatchling: a tick with one eye and two hooked forelegs."""
    shell(s, [S(-2.6, 0.5, 0.5), S(-1.2, 2.0, 1.3, 0.1), S(0.8, 1.5, 1.0), S(2.4, 0.3, 0.3, -0.05)], segs=6)
    shell(s, [S(-1.9, 1.0, 0.4, 0.62), S(-1.2, 1.3, 0.5, 0.7), S(-0.4, 0.7, 0.3, 0.58)], segs=6, mat="accent")
    leg(s, [(0.6, 0.4, 0), (1.9, 1.2, 0.4), (1.6, 3.4, -0.1)], 0.24, segs=4, knuckle=False)
    s.ellipsoid((0.36, 0.36, 0.36), at=(0, 1.7, 0.3), segs=6, rings=4, mat="glow")
    s.hp("gun", (0, 3.0, 0), (0, 1, 0), 0.3)
    spinneret(s, 0, -2.9, 0, 0.42)
    s.meta["role"] = "strike"


def lurker(s):
    """Cloaked fighter: the lurker. A flat razor of a hull that hides its legs under its own shadow."""
    shell(s, [S(-6.0, 1.2, 0.5), S(-3.2, 5.6, 1.0, 0.1), S(0.5, 4.2, 0.9), S(4.0, 1.6, 0.6, -0.05), S(6.6, 0.2, 0.2, -0.1)],
          segs=6)
    blade(s, [(-5.6, 1.0), (1.0, 2.0), (-1.0, 6.4), (-6.4, 5.4)], 0.14, plane="xy", at=(0, 0, 0.05), sym=True)
    blade(s, [(-5.0, 2.6), (-1.0, 3.2), (-2.4, 5.6), (-5.4, 4.9)], 0.18, plane="xy", at=(0, 0, 0.08), mat="accent", sym=True)
    leg(s, [(0.8, 2.0, -0.2), (2.4, 3.6, -0.6), (1.8, 6.2, -0.9)], 0.3, segs=4, knuckle=False)
    eyes(s, 4.6, 0.2, 1.2, 0.18, n=2)
    s.hp("gun", (1.8, 6.2, -0.9), (0, 1, 0), 0.3, sym=True)
    blade(s, [(-5.6, 0.2), (-2.6, 0.5), (-4.6, 1.5)], 0.14, at=(0, 0, 0.3), mat="trim")
    spinneret(s, 1.2, -6.2, 0, 0.5, sym=True)
    s.meta["role"] = "strike"


def _utility_tail(s):
    """Drive body shared by the field generators."""
    abdomen(s, -78, -14, 44, 38, z=0, segs=10, rings=8, belly=1.0, arch=0.0)
    thorax(s, -20, 14, 30, 24, segs=6, belly=1.0)
    eyes(s, 10, 6, 9, 1.8, n=3)
    dorsal(s, -66, -30, 14, 20, 3, 16, 2.4)
    spinneret(s, 10, -80, 0, 6, sym=True)
    s.meta["role"] = "support"


def cloak_generator(s):
    """Cloak generator: the shroud. A cocoon of silk wound on eight ribs round a dim ember."""
    _utility_tail(s)
    hub0, hub1 = (0, 8, 0), (0, 76, 0)
    ring = []
    for i in range(8):
        a = TAU * i / 8
        c, sn = math.cos(a), math.sin(a)
        pts = [(c * 8, 8, sn * 8), (c * 26, 22, sn * 26), (c * 30, 44, sn * 30), (c * 22, 64, sn * 22), (c * 5, 76, sn * 5)]
        leg(s, pts, 2.2, segs=5, sym=False, claw=False, knuckle=False)
        ring.append(pts)
    for k in (1, 2, 3):
        tips = [r[k] for r in ring]
        web(s, (0, tips[0][1], 0), tips, rings=(1.0,), w=0.7, sag=0.04)
    s.ellipsoid((17, 20, 17), at=(0, 42, 0), segs=8, rings=6, mat="special", smooth=0.0)
    s.ellipsoid((5, 5, 5), at=(0, 76, 0), segs=6, rings=4, mat="glow")
    s.hp("special", (0, 42, 0), (0, 1, 0), 30)


def gravwell_generator(s):
    """Gravity well generator: the anchor. Six hooked claws clench round a core that drags at space."""
    _utility_tail(s)
    s.ellipsoid((12, 12, 12), at=(0, 44, 0), segs=6, rings=4, mat="glow")
    s.torus(17, 2.6, at=(0, 44, 0), segs=6, rsegs=4, mat="trim", smooth=0.0)
    s.torus(17, 2.6, at=(0, 44, 0), axis="x", segs=6, rsegs=4, mat="accent", smooth=0.0)
    for i in range(6):
        a = TAU * (i + 0.5) / 6
        c, sn = math.cos(a), math.sin(a)
        pts = [(c * 10, 4, sn * 10), (c * 40, 16, sn * 40), (c * 46, 46, sn * 46), (c * 28, 70, sn * 28), (c * 16, 58, sn * 16)]
        leg(s, pts, 4.2, segs=6, sym=False)
    s.hp("special", (0, 44, 0), (0, 1, 0), 40)


def lance_platform(s):
    """Lance platform: a spine nest with one long sting."""
    s.ellipsoid((8, 8, 6), at=(0, 0, 0), segs=8, rings=6, mat="hull", smooth=0.0)
    s.torus(9, 1.6, at=(0, 0, 0), axis="z", segs=8, rsegs=4, mat="accent", smooth=0.0)
    for i in range(6):
        a = TAU * i / 6 + TAU / 12
        c, sn = math.cos(a), math.sin(a)
        leg(s, [(c * 6, sn * 6, 0), (c * 12, sn * 12, 3.5), (c * 16, sn * 16, -3)], 1.5, segs=5, sym=False, knuckle=False)
    shell(s, [S(-4, 6, 5, 6), S(10, 6.5, 5.5, 7), S(30, 4.0, 3.4, 7), S(56, 0.5, 0.5, 7)], segs=6, mat="trim")
    for y in (18, 28, 38):
        s.torus(5.0 - (y - 18) * 0.11, 0.6, at=(0, y, 7), segs=6, rsegs=4, mat="glow", smooth=0.0)
    s.ellipsoid((1.0, 2.0, 1.0), at=(0, 56, 7), segs=6, rings=4, mat="glow")
    s.hp("beam", (0, 58, 7), (0, 1, 0), 2.4)
    s.hp("turret", (0, 0, 7), (0, 0, 1), 10)
    spine(s, (0, 0, -5), (0, 0, -1), 12, 2.0)
    s.meta["role"] = "structure"


def proximity_sensor(s):
    """Proximity sensor: one wide eye on long feelers."""
    s.ellipsoid((1.3, 1.5, 1.3), at=(0, 0, 0), segs=6, rings=4, mat="hull", smooth=0.0)
    s.ellipsoid((0.8, 0.8, 0.8), at=(0, 1.2, 0), segs=6, rings=4, mat="glow")
    for i in range(4):
        a = TAU * i / 4 + TAU / 8
        c, sn = math.cos(a), math.sin(a)
        leg(s, [(c * 0.9, 0.2, sn * 0.9), (c * 2.6, 2.2, sn * 2.6), (c * 4.6, 4.6, sn * 4.6)], 0.2, segs=4, sym=False,
            knuckle=False, squash=1.0)
    spinneret(s, 0, -1.9, 0, 0.5)
    s.meta["role"] = "support"


SHIPS = {
    "scout": scout, "interceptor": interceptor, "bomber": bomber, "corvette": corvette, "frigate": frigate,
    "destroyer": destroyer, "cruiser": cruiser, "battlecruiser": battlecruiser, "battleship": battleship,
    "dreadnought": dreadnought, "carrier": carrier, "mothership": mothership, "collector": collector,
    "refinery": refinery, "research": research, "repair": repair, "salvager": salvager, "freighter": freighter,
    "constructor": constructor, "probe": probe, "dropship": dropship, "turret_platform": turret_platform,
    "sensor_array": sensor_array,
    "flak_frigate": flak_frigate, "lance_frigate": lance_frigate, "support_frigate": support_frigate,
    "web_frigate": web_frigate, "gunship": gunship, "minelayer": minelayer,
    "missile_destroyer": missile_destroyer, "mine": mine, "drone": drone, "lurker": lurker,
    "cloak_generator": cloak_generator, "gravwell_generator": gravwell_generator,
    "lance_platform": lance_platform, "proximity_sensor": proximity_sensor,
}
