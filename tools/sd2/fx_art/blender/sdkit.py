"""Sovereign Drift II ship kit: procedural low/mid-poly ship modelling for Blender (headless).

Ships are modelled nose toward +Y, up +Z (Blender). The glTF exporter turns that into
Godot's nose -Z, up +Y. One mesh per ship, one surface ("ship"), plus an optional
see-through surface ("bell") for Ephyri domes.

Vertex data the Godot hull shader reads:
  UV.x   = material id band: (id + 0.5) / 8   (see MAT)
  UV.y   = flex weight 0..1 (tentacles sway by this in the vertex shader)
  COLOR  = (ambient occlusion, per-part random, glow phase, 1)

Hardpoints are exported as empty nodes (engine_N, turret_N, beam_N, bay_N, dock_N, light_N)
and also written to the manifest in Godot coordinates.
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

MAT = {"hull": 0, "trim": 1, "accent": 2, "glow": 3, "engine": 4, "glass": 5, "special": 6, "bell": 7}
TAU = math.tau


def V(*a):
    if len(a) == 1:
        return Vector(a[0])
    return Vector(a)


def rot_matrix(rot):
    """rot = (rx, ry, rz) in degrees, applied X then Y then Z."""
    rx, ry, rz = [math.radians(a) for a in rot]
    return Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")


def align_matrix(direction, up_hint=(0, 0, 1)):
    """Matrix whose +Y axis points along direction."""
    d = Vector(direction).normalized()
    up = Vector(up_hint)
    if abs(d.dot(up)) > 0.98:
        up = Vector((1, 0, 0))
    x = d.cross(up).normalized()
    z = x.cross(d).normalized()
    m = Matrix.Identity(4)
    m.col[0][:3] = x
    m.col[1][:3] = d
    m.col[2][:3] = z
    return m


PIVOT_MARK = 1000.0


class Part:
    """A piece of raw geometry before it is merged into the ship."""

    def __init__(self, verts, faces, mat="hull", smooth=40.0, bevel=0.0, flex=None):
        self.verts = [Vector(v) for v in verts]
        self.faces = [tuple(f) for f in faces]
        self.mat = mat
        self.smooth = smooth  # crease angle in degrees; 0 = faceted, 180 = fully smooth
        self.bevel = bevel
        self.flex = list(flex) if flex is not None else None
        self.rnd = None
        self.phase = None
        self.closed = True
        self.pivot = None  # set on turret parts: the point they turn about (vertical axis)

    def copy(self):
        p = Part(self.verts, self.faces, self.mat, self.smooth, self.bevel, self.flex)
        p.rnd = self.rnd
        p.phase = self.phase
        p.closed = self.closed
        p.pivot = self.pivot.copy() if self.pivot is not None else None
        return p

    def xform(self, m):
        self.verts = [m @ v for v in self.verts]
        if self.pivot is not None:
            self.pivot = m @ self.pivot
        if m.determinant() < 0:
            self.faces = [tuple(reversed(f)) for f in self.faces]
        return self

    def move(self, *a):
        return self.xform(Matrix.Translation(V(*a)))

    def rot(self, rx=0, ry=0, rz=0):
        return self.xform(rot_matrix((rx, ry, rz)))

    def scale(self, sx, sy=None, sz=None):
        if sy is None:
            sy = sz = sx
        return self.xform(Matrix.Diagonal((sx, sy, sz, 1)))

    def bend(self, fn):
        """Apply a free-form function Vector -> Vector to every vertex."""
        self.verts = [Vector(fn(v)) for v in self.verts]
        return self


class Ship:
    def __init__(self, name, faction, seed=1):
        self.name = name
        self.faction = faction
        self.parts = []
        self.hard = []  # dicts: name, pos, dir, size
        self.rng = random.Random(seed)
        self.counts = {}
        self.meta = {}

    # ------------------------------------------------------------ plumbing
    def add(self, part, at=None, rot=None):
        if rot is not None:
            part.rot(*rot)
        if at is not None:
            part.move(at)
        if part.rnd is None:
            part.rnd = self.rng.random()
        if part.phase is None:
            part.phase = self.rng.random()
        self.parts.append(part)
        return part

    def sym(self, part):
        """Add an X-mirrored copy of a part (the part itself must already be added)."""
        m = part.copy()
        m.xform(Matrix.Diagonal((-1, 1, 1, 1)))
        m.rnd = part.rnd
        m.phase = part.phase
        self.parts.append(m)
        return m

    def radial(self, part, n, axis="y", include_first=False):
        """Copies of a part rotated about an axis through the origin, n-fold."""
        out = []
        for i in range(0 if include_first else 1, n):
            c = part.copy()
            c.xform(Matrix.Rotation(TAU * i / n, 4, axis.upper()))
            self.parts.append(c)
            out.append(c)
        return out

    def hp(self, kind, pos, direction=(0, -1, 0), size=1.0, sym=False):
        """Register a hardpoint. direction: where it points (engines point aft = (0,-1,0))."""
        def one(p, d):
            i = self.counts.get(kind, 0)
            self.counts[kind] = i + 1
            self.hard.append({"name": "%s_%d" % (kind, i), "kind": kind, "pos": Vector(p),
                              "dir": Vector(d).normalized(), "size": float(size)})
        one(pos, direction)
        if sym and abs(pos[0]) > 1e-4:
            one((-pos[0], pos[1], pos[2]), (-direction[0], direction[1], direction[2]))

    # ------------------------------------------------------------ primitives
    def box(self, size, at=(0, 0, 0), mat="hull", bevel=0.0, taper=(1.0, 1.0), taper_back=(1.0, 1.0),
            rot=None, smooth=40.0, shear_z=0.0):
        """Box centred at `at`. taper scales the +Y end (x, z); taper_back the -Y end."""
        sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
        vs = []
        for y, t in ((-sy, taper_back), (sy, taper)):
            zs = shear_z * (1 if y > 0 else -1)
            vs += [(-sx * t[0], y, -sz * t[1] + zs), (sx * t[0], y, -sz * t[1] + zs),
                   (sx * t[0], y, sz * t[1] + zs), (-sx * t[0], y, sz * t[1] + zs)]
        # winding is fixed up by recalc_face_normals in build_mesh
        fs = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.add(Part(vs, fs, mat, smooth, bevel), at, rot)

    def loft(self, secs, segs=16, mat="hull", smooth=40.0, bevel=0.0, at=None, rot=None, cap=True,
             flex=None, twist=0.0):
        """Loft superellipse cross-sections along +Y.

        secs: list of dicts or tuples (y, w, h[, z[, n[, x]]]); dict keys y, w, h, z, n, x, belly, top.
        n is the superellipse exponent: 2 round, 4+ boxy, 1 diamond.
        belly/top scale the lower/upper half heights (flat bellies, domed tops).
        """
        norm = []
        for s in secs:
            if not isinstance(s, dict):
                keys = ("y", "w", "h", "z", "n", "x")
                s = dict(zip(keys, s))
            d = {"z": 0.0, "n": 2.0, "x": 0.0, "belly": 1.0, "top": 1.0}
            d.update(s)
            norm.append(d)
        vs, fs, fl = [], [], []
        for si, s in enumerate(norm):
            e = 2.0 / max(s["n"], 0.2)
            for k in range(segs):
                a = TAU * (k + 0.5) / segs + twist * si
                c, sn = math.cos(a), math.sin(a)
                x = (abs(c) ** e) * (1 if c >= 0 else -1) * s["w"] / 2
                z = (abs(sn) ** e) * (1 if sn >= 0 else -1) * s["h"] / 2
                z *= s["top"] if z > 0 else s["belly"]
                vs.append((x + s["x"], s["y"], z + s["z"]))
                fl.append(flex[si] if flex else 0.0)
        for si in range(len(norm) - 1):
            a0, b0 = si * segs, (si + 1) * segs
            for k in range(segs):
                k2 = (k + 1) % segs
                fs.append((a0 + k, a0 + k2, b0 + k2, b0 + k)[::-1])
        if cap:
            fs.append(tuple(range(segs)))
            last = (len(norm) - 1) * segs
            fs.append(tuple(reversed(range(last, last + segs))))
        # ensure outward winding: sections must run toward +Y
        if norm[-1]["y"] < norm[0]["y"]:
            fs = [tuple(reversed(f)) for f in fs]
        return self.add(Part(vs, fs, mat, smooth, bevel, fl if flex else None), at, rot)

    def cyl(self, r, length, at=(0, 0, 0), axis="y", r2=None, segs=12, mat="trim", smooth=40.0, bevel=0.0,
            rot=None, cap=True):
        """Cylinder/cone along an axis, centred at `at`. r at the -axis end, r2 at the +axis end."""
        if r2 is None:
            r2 = r
        secs = [(-length / 2, r * 2, r * 2), (length / 2, max(r2, 1e-4) * 2, max(r2, 1e-4) * 2)]
        p = self.loft(secs, segs=segs, mat=mat, smooth=smooth, bevel=bevel, cap=cap)
        if axis == "x":
            p.rot(0, 0, -90)
        elif axis == "z":
            p.rot(90, 0, 0)
        if rot is not None:
            p.rot(*rot)
        p.move(at)
        return p

    def beam(self, p0, p1, w, h=None, mat="trim", bevel=0.0, taper=(1.0, 1.0), smooth=40.0, up=(0, 0, 1)):
        """A box stretched between two points."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        b = self.box((w, d.length, h if h else w), mat=mat, bevel=bevel, taper=taper, smooth=smooth)
        b.xform(Matrix.Translation((p0 + p1) / 2) @ align_matrix(d, up))
        return b

    def tube(self, p0, p1, r, r2=None, segs=8, mat="trim", smooth=40.0, cap=True):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        c = self.cyl(r, d.length, r2=r2, segs=segs, mat=mat, smooth=smooth, cap=cap)
        c.xform(Matrix.Translation((p0 + p1) / 2) @ align_matrix(d))
        return c

    def ellipsoid(self, radii, at=(0, 0, 0), segs=16, rings=10, mat="hull", smooth=180.0, y0=-1.0, y1=1.0,
                  rot=None, n=2.0):
        """Ellipsoid lofted along Y. y0..y1 (-1..1) cut it into a dome or band."""
        secs = []
        for i in range(rings + 1):
            t = y0 + (y1 - y0) * i / rings
            t = max(-1.0, min(1.0, t))
            rr = math.sqrt(max(0.0, 1 - t * t))
            rr = max(rr, 0.02)
            secs.append({"y": t * radii[1], "w": 2 * radii[0] * rr, "h": 2 * radii[2] * rr, "n": n})
        return self.loft(secs, segs=segs, mat=mat, smooth=smooth, at=at, rot=rot)

    def torus(self, R, r, at=(0, 0, 0), axis="y", segs=32, rsegs=8, mat="hull", smooth=60.0, squash=1.0,
              arc=1.0, rot=None):
        vs, fs = [], []
        n = segs if arc >= 1.0 else segs + 1
        for i in range(n):
            a = TAU * arc * i / segs
            for j in range(rsegs):
                b = TAU * (j + 0.5) / rsegs
                rr = R + r * math.cos(b)
                vs.append((rr * math.cos(a), r * math.sin(b) * squash, rr * math.sin(a)))
        for i in range(segs):
            i2 = (i + 1) % n
            if arc < 1.0 and i + 1 >= n:
                break
            for j in range(rsegs):
                j2 = (j + 1) % rsegs
                fs.append((i * rsegs + j, i * rsegs + j2, i2 * rsegs + j2, i2 * rsegs + j))
        if arc < 1.0:
            fs.append(tuple(reversed(range(rsegs))))
            fs.append(tuple(range((n - 1) * rsegs, n * rsegs)))
        p = Part(vs, fs, mat, smooth)
        if axis == "z":
            p.rot(90, 0, 0)
        elif axis == "x":
            p.rot(0, 0, 90)
        return self.add(p, at, rot)

    def plate(self, pts, thick, plane="xy", at=(0, 0, 0), mat="hull", bevel=0.0, smooth=30.0, rot=None,
              edge=1.0):
        """Extrude a 2D outline (counter-clockwise) into a slab. plane picks which axes the points use.
        edge < 1 pinches the slab toward its centroid on both faces for a bladed section."""
        n = len(pts)
        cx = sum(p[0] for p in pts) / n
        cy = sum(p[1] for p in pts) / n
        vs = []
        if edge < 1.0:
            # three layers: thin rim, fat middle
            for k, (t, s) in enumerate(((-thick / 2, edge), (0.0, 1.0), (thick / 2, edge))):
                for p in pts:
                    px = cx + (p[0] - cx) * (1.0 if k == 1 else 0.82)
                    py = cy + (p[1] - cy) * (1.0 if k == 1 else 0.82)
                    vs.append((px, py, t))
            fs = [tuple(reversed(range(n))), tuple(range(2 * n, 3 * n))]
            for layer in range(2):
                for i in range(n):
                    j = (i + 1) % n
                    fs.append((layer * n + i, layer * n + j, (layer + 1) * n + j, (layer + 1) * n + i))
        else:
            for t in (-thick / 2, thick / 2):
                for p in pts:
                    vs.append((p[0], p[1], t))
            fs = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
            for i in range(n):
                j = (i + 1) % n
                fs.append((i, j, n + j, n + i))
        part = Part(vs, fs, mat, smooth, bevel)
        if plane == "yz":   # points are (y, z), thickness along x
            part.xform(Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
        elif plane == "xz":  # points are (x, z), thickness along y
            part.xform(Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
        return self.add(part, at, rot)

    def path_tube(self, pts, r0, r1=None, segs=7, mat="hull", smooth=180.0, flex=(0.0, 1.0), n=2.0,
                  squash=1.0, radii=None, flex_pow=1.5):
        """Tapered tube following a list of points. flex ramps along the length (tentacles)."""
        pts = [Vector(p) for p in pts]
        if r1 is None:
            r1 = r0
        vs, fs, fl = [], [], []
        m = len(pts)
        prev_x = None
        for i, p in enumerate(pts):
            if i == 0:
                d = pts[1] - pts[0]
            elif i == m - 1:
                d = pts[-1] - pts[-2]
            else:
                d = pts[i + 1] - pts[i - 1]
            d.normalize()
            if prev_x is None:
                up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
                x = d.cross(up).normalized()
            else:
                x = (prev_x - d * prev_x.dot(d)).normalized()
            prev_x = x
            z = x.cross(d).normalized()
            t = i / (m - 1)
            r = radii[i] if radii else r0 + (r1 - r0) * t
            e = 2.0 / n
            for k in range(segs):
                a = TAU * (k + 0.5) / segs
                c, s = math.cos(a), math.sin(a)
                cx = (abs(c) ** e) * (1 if c >= 0 else -1)
                sz = (abs(s) ** e) * (1 if s >= 0 else -1) * squash
                vs.append(p + x * cx * r + z * sz * r)
                fl.append(flex[0] + (flex[1] - flex[0]) * (t ** flex_pow))
        for i in range(m - 1):
            a0, b0 = i * segs, (i + 1) * segs
            for k in range(segs):
                k2 = (k + 1) % segs
                fs.append((a0 + k, b0 + k, b0 + k2, a0 + k2))
        fs.append(tuple(reversed(range(segs))))
        fs.append(tuple(range((m - 1) * segs, m * segs)))
        fs = [tuple(reversed(f)) for f in fs]
        use_flex = flex[1] > 0.0 or flex[0] > 0.0
        return self.add(Part(vs, fs, mat, smooth, 0.0, fl if use_flex else None))

    def truss(self, p0, p1, width, bays=6, bar=None, mat="trim"):
        """Square lattice girder between two points."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        L = d.length
        m = Matrix.Translation(p0) @ align_matrix(d)
        bar = bar or width * 0.09
        hw = width / 2
        corners = [(-hw, -hw), (hw, -hw), (hw, hw), (-hw, hw)]
        out = []
        for cx, cz in corners:
            out.append(self.beam(m @ Vector((cx, 0, cz)), m @ Vector((cx, L, cz)), bar, mat=mat))
        for b in range(bays + 1):
            y = L * b / bays
            for i in range(4):
                a, c = corners[i], corners[(i + 1) % 4]
                out.append(self.beam(m @ Vector((a[0], y, a[1])), m @ Vector((c[0], y, c[1])), bar * 0.8, mat=mat))
                if b < bays:
                    y2 = L * (b + 1) / bays
                    if (b + i) % 2 == 0:
                        out.append(self.beam(m @ Vector((a[0], y, a[1])), m @ Vector((c[0], y2, c[1])), bar * 0.6, mat=mat))
                    else:
                        out.append(self.beam(m @ Vector((c[0], y, c[1])), m @ Vector((a[0], y2, a[1])), bar * 0.6, mat=mat))
        return out

    def greeble(self, center, size, face="+z", count=12, hmin=0.05, hmax=0.3, smin=0.08, smax=0.3,
                mat="trim", bevel=0.0, mats=None):
        """Scatter small boxes over a rectangular patch facing +/-x, +/-y or +/-z.
        size = (u, v) extent of the patch; heights and footprints are fractions of min(u, v)."""
        sign = 1 if face[0] == "+" else -1
        ax = face[1]
        u, v = size
        ref = min(u, v)
        out = []
        for _ in range(count):
            fu = self.rng.uniform(smin, smax) * ref * self.rng.choice((1.0, 1.0, 2.2))
            fv = self.rng.uniform(smin, smax) * ref * self.rng.choice((1.0, 1.0, 2.2))
            fu, fv = min(fu, u * 0.9), min(fv, v * 0.9)
            h = self.rng.uniform(hmin, hmax) * ref
            pu = self.rng.uniform(-(u - fu) / 2, (u - fu) / 2)
            pv = self.rng.uniform(-(v - fv) / 2, (v - fv) / 2)
            m = mat if not mats else self.rng.choice(mats)
            c = Vector(center)
            if ax == "z":
                out.append(self.box((fu, fv, h), (c.x + pu, c.y + pv, c.z + sign * h / 2), mat=m, bevel=bevel))
            elif ax == "x":
                out.append(self.box((h, fu, fv), (c.x + sign * h / 2, c.y + pu, c.z + pv), mat=m, bevel=bevel))
            else:
                out.append(self.box((fu, h, fv), (c.x + pu, c.y + sign * h / 2, c.z + pv), mat=m, bevel=bevel))
        return out


# ---------------------------------------------------------------------------- finalize
def build_mesh(ship, ao=True, ao_rays=20):
    """Merge parts into one Blender mesh object with UV/colour data. Returns (object, stats)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    col = bm.loops.layers.float_color.new("Col")
    f_part = bm.faces.layers.int.new("part")
    v_flex = bm.verts.layers.float.new("flex")
    has_bell = any(p.mat == "bell" for p in ship.parts)
    # second UV set, only on hulls with turning turrets: u = pivot x + PIVOT_MARK, v = pivot y
    # (Blender axes). Zero everywhere else, so u > PIVOT_MARK / 2 marks a turret vertex.
    uv2 = bm.loops.layers.uv.new("Pivot") if any(p.pivot is not None for p in ship.parts) else None

    for pi, p in enumerate(ship.parts):
        before = set(bm.faces)
        bverts = []
        for i, v in enumerate(p.verts):
            bv = bm.verts.new(v)
            bv[v_flex] = p.flex[i] if p.flex else 0.0
            bverts.append(bv)
        for f in p.faces:
            try:
                bm.faces.new([bverts[i] for i in f])
            except ValueError:
                pass
        newf = [f for f in bm.faces if f not in before]
        # drop degenerate faces
        dead = [f for f in newf if f.calc_area() < 1e-9]
        if dead:
            bmesh.ops.delete(bm, geom=dead, context="FACES")
            newf = [f for f in newf if f.is_valid]
        if p.closed:
            bmesh.ops.recalc_face_normals(bm, faces=newf)
        if p.bevel > 0.0:
            edges = set()
            for f in newf:
                for e in f.edges:
                    if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(25):
                        edges.add(e)
            if edges:
                bmesh.ops.bevel(bm, geom=list(edges), offset=p.bevel, segments=1, affect="EDGES",
                                profile=0.5, clamp_overlap=True)
        newf = [f for f in bm.faces if f not in before and f.is_valid]
        thr = math.radians(p.smooth)
        matid = MAT[p.mat]
        for f in newf:
            f[f_part] = pi
            f.smooth = p.smooth > 0.0
            f.material_index = 1 if (p.mat == "bell" and has_bell) else 0
            for lp in f.loops:
                lp[uv].uv = ((matid + 0.5) / 8.0, lp.vert[v_flex])
                if uv2 is not None:
                    lp[uv2].uv = (p.pivot.x + PIVOT_MARK, p.pivot.y) if p.pivot is not None else (0.0, 0.0)
                lp[col] = (1.0, p.rnd, p.phase, 1.0)
            for e in f.edges:
                if len(e.link_faces) == 2:
                    e.smooth = p.smooth > 0.0 and e.calc_face_angle(0.0) < thr
                else:
                    e.smooth = False

    bm.normal_update()
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    # bounds
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    bmin = Vector((min(xs), min(ys), min(zs)))
    bmax = Vector((max(xs), max(ys), max(zs)))
    size = (bmax - bmin).length

    if ao:
        tree = BVHTree.FromBMesh(bm, epsilon=0.0)
        rng = random.Random(7)
        # fixed set of cosine-weighted hemisphere directions (local frame, z = normal)
        dirs = []
        for i in range(ao_rays):
            u1, u2 = (i + 0.5) / ao_rays, rng.random()
            r = math.sqrt(u1)
            th = TAU * u2
            dirs.append(Vector((r * math.cos(th), r * math.sin(th), math.sqrt(max(0.0, 1 - u1)))))
        maxd = size * 0.22
        eps = size * 0.0015
        cache = {}
        for f in bm.faces:
            if f[f_part] < 0:
                continue
            fn = f.normal
            for lp in f.loops:
                n = lp.vert.normal if f.smooth else fn
                n = (n + fn).normalized() if n.length > 0 else fn
                key = (lp.vert.index, round(n.x, 2), round(n.y, 2), round(n.z, 2))
                occ = cache.get(key)
                if occ is None:
                    # tangent frame
                    t = n.cross(Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))).normalized()
                    b = n.cross(t)
                    # start a little toward the face centre so corner verts do not self-hit
                    o = lp.vert.co + n * eps + (f.calc_center_median() - lp.vert.co) * 0.04
                    hit = 0.0
                    for d in dirs:
                        w = t * d.x + b * d.y + n * d.z
                        loc, _, _, dist = tree.ray_cast(o, w, maxd)
                        if loc is not None:
                            hit += 1.0 - 0.5 * (dist / maxd)
                    occ = 1.0 - hit / ao_rays
                    occ = max(0.0, min(1.0, occ)) ** 1.2
                    cache[key] = occ
                c = lp[col]
                lp[col] = (occ, c[1], c[2], 1.0)

    mesh = bpy.data.meshes.new(ship.name)
    bm.to_mesh(mesh)
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    bm.free()
    mesh.materials.append(_material("ship"))
    if has_bell:
        mesh.materials.append(_material("bell"))
    mesh.color_attributes.active_color = mesh.color_attributes["Col"]
    mesh.color_attributes.render_color_index = 0
    obj = bpy.data.objects.new(ship.name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj, {"tris": tris, "bmin": bmin, "bmax": bmax}


def _material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    return m


def g(v):
    """Blender (x, y, z) -> Godot (x, z, -y), rounded for the manifest."""
    return [round(v[0], 3), round(v[2], 3), round(-v[1], 3)]


def export_ship(ship, path, ao=True):
    """Build, export a .glb and return the manifest entry."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
    obj, st = build_mesh(ship, ao=ao)
    for h in ship.hard:
        e = bpy.data.objects.new(h["name"], None)
        e.empty_display_size = 1.0
        m = align_matrix(h["dir"])
        m.translation = h["pos"]
        e.matrix_world = m @ Matrix.Scale(h["size"], 4)
        e.parent = obj
        bpy.context.scene.collection.objects.link(e)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_normals=True, export_texcoords=True, export_tangents=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_active_vertex_color_when_no_material=True,
                              export_materials="EXPORT", export_animations=False, export_skins=False,
                              export_morph=False, export_cameras=False, export_lights=False)
    bmin, bmax = st["bmin"], st["bmax"]
    entry = {
        "tris": st["tris"],
        "length": round(bmax.y - bmin.y, 2),
        "width": round(bmax.x - bmin.x, 2),
        "height": round(bmax.z - bmin.z, 2),
        "center": g((bmin + bmax) / 2),
        "radius": round((bmax - bmin).length / 2, 2),
        "hardpoints": {},
    }
    for h in ship.hard:
        entry["hardpoints"].setdefault(h["kind"], []).append(
            {"pos": g(h["pos"]), "dir": g(h["dir"]), "size": round(h["size"], 3)})
    entry.update(ship.meta)
    return entry
