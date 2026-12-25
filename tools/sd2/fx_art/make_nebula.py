#!/usr/bin/env python3
"""Bake the nebula panoramas used by SD2SpaceEnv (assets3d/env/nebula_<name>.jpg).

Each sky is an equirectangular image painted from 3D noise sampled on the unit sphere, so there is
no seam and no pinching at the poles. Stars, the sun and planets are drawn by space_sky.gdshader.

    python3 tools/sd2/fx_art/make_nebula.py assets3d/env [name ...] [--size 4096]
"""
import sys
import numpy as np
from PIL import Image

F = np.float32

# name -> seed, band normal, colours (gas, filament, core, second gas, haze), amounts
PRESETS = {
    "azure": dict(seed=11, band=(0.55, 0.55, 0.6), gas=(0.05, 0.22, 0.75), gas2=(0.0, 0.5, 0.62), fil=(0.25, 0.65, 1.0),
                  core=(1.0, 0.45, 0.8), haze=(0.16, 0.22, 0.42), amount=1.0, dust=0.8),
    "ember": dict(seed=23, band=(-0.6, 0.5, 0.55), gas=(0.75, 0.16, 0.04), gas2=(0.55, 0.05, 0.2), fil=(1.0, 0.5, 0.15),
                  core=(1.0, 0.85, 0.5), haze=(0.4, 0.2, 0.14), amount=1.0, dust=1.0),
    "verdant": dict(seed=37, band=(0.6, 0.6, -0.5), gas=(0.03, 0.5, 0.3), gas2=(0.05, 0.3, 0.55), fil=(0.5, 1.0, 0.6),
                    core=(1.0, 0.85, 0.4), haze=(0.14, 0.34, 0.3), amount=0.95, dust=0.85),
    "violet": dict(seed=51, band=(0.35, 0.5, -0.75), gas=(0.38, 0.1, 0.75), gas2=(0.75, 0.1, 0.45), fil=(0.7, 0.45, 1.0),
                   core=(0.55, 0.85, 1.0), haze=(0.3, 0.18, 0.42), amount=1.0, dust=0.8),
    "abyss": dict(seed=67, band=(-0.65, 0.45, 0.6), gas=(0.03, 0.09, 0.3), gas2=(0.1, 0.05, 0.28), fil=(0.2, 0.35, 0.6),
                  core=(0.6, 0.75, 1.0), haze=(0.1, 0.13, 0.26), amount=0.6, dust=1.0),
    "gold": dict(seed=83, band=(0.7, 0.55, 0.3), gas=(0.6, 0.36, 0.06), gas2=(0.1, 0.3, 0.5), fil=(1.0, 0.8, 0.4),
                 core=(1.0, 0.95, 0.8), haze=(0.36, 0.28, 0.16), amount=0.9, dust=0.9),
}


class Noise:
    def __init__(self, seed):
        rng = np.random.default_rng(seed)
        self.t = rng.random((64, 64, 64), dtype=F)
        self.off = rng.random((64, 3)).astype(F) * 37.0
        self.k = 0

    def value(self, x, y, z):
        xi = np.floor(x).astype(np.int32)
        yi = np.floor(y).astype(np.int32)
        zi = np.floor(z).astype(np.int32)
        xf = x - xi
        yf = y - yi
        zf = z - zi
        xf = xf * xf * (3 - 2 * xf)
        yf = yf * yf * (3 - 2 * yf)
        zf = zf * zf * (3 - 2 * zf)
        x0, y0, z0 = xi & 63, yi & 63, zi & 63
        x1, y1, z1 = (xi + 1) & 63, (yi + 1) & 63, (zi + 1) & 63
        t = self.t
        a = t[x0, y0, z0] * (1 - xf) + t[x1, y0, z0] * xf
        b = t[x0, y1, z0] * (1 - xf) + t[x1, y1, z0] * xf
        c = t[x0, y0, z1] * (1 - xf) + t[x1, y0, z1] * xf
        d = t[x0, y1, z1] * (1 - xf) + t[x1, y1, z1] * xf
        return (a * (1 - yf) + b * yf) * (1 - zf) + (c * (1 - yf) + d * yf) * zf

    def fbm(self, p, octaves=5, freq=1.0, gain=0.5, ridged=False):
        """p: tuple of three arrays. Returns 0..1."""
        self.k += 1
        o = self.off[self.k % 64]
        total = np.zeros_like(p[0])
        amp, norm = 1.0, 0.0
        f = freq
        for i in range(octaves):
            n = self.value(p[0] * f + o[0] + i * 3.1, p[1] * f + o[1] + i * 5.7, p[2] * f + o[2] + i * 7.3)
            if ridged:
                n = 1.0 - np.abs(2.0 * n - 1.0)
                n = n * n
            total += n * amp
            norm += amp
            amp *= gain
            f *= 2.03
        return total / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bake(name, W):
    P = PRESETS[name]
    H = W // 2
    nz = Noise(P["seed"])
    u = (np.arange(W, dtype=F) + 0.5) / W
    v = (np.arange(H, dtype=F) + 0.5) / H
    phi = (u - 0.5) * 2 * np.pi
    th = v * np.pi
    st = np.sin(th)[:, None]
    dx = (st * np.sin(phi)[None, :]).astype(F)
    dy = np.repeat(np.cos(th)[:, None], W, axis=1).astype(F)
    dz = (-st * np.cos(phi)[None, :]).astype(F)
    d = (dx, dy, dz)

    # domain warp: two rounds give the curling, smoky look
    w1 = [nz.fbm(d, 4, 1.4) - 0.5 for _ in range(3)]
    q = tuple(d[i] * 2.0 + w1[i] * 1.9 for i in range(3))
    w2 = [nz.fbm(q, 4, 1.0) - 0.5 for _ in range(3)]
    r = tuple(q[i] + w2[i] * 1.25 for i in range(3))

    base = nz.fbm(r, 7, 1.0)
    fil = nz.fbm(r, 6, 2.2, ridged=True)
    lanes = nz.fbm(q, 6, 1.6)
    hue = nz.fbm(d, 3, 1.1)
    low = nz.fbm(d, 3, 0.8)

    bn = np.array(P["band"], dtype=F)
    bn /= np.linalg.norm(bn)
    lat = dx * bn[0] + dy * bn[1] + dz * bn[2]
    band = np.exp(-(lat / 0.42) ** 2)
    wide = np.exp(-(lat / 0.8) ** 2)
    mask = smooth(0.46, 0.84, low * 0.8 + band * 0.42)

    dens = mask * smooth(0.36, 0.78, base)
    wisp = mask * smooth(0.25, 0.9, fil) * smooth(0.3, 0.6, base)
    core = smooth(0.5, 0.86, base * (0.55 + 0.45 * mask)) ** 2 * mask
    dust = smooth(0.5, 0.74, lanes) * P["dust"]

    def c3(c):
        return np.array(c, dtype=F)[None, None, :]
    gas = c3(P["gas"]) * (1 - smooth(0.4, 0.62, hue))[..., None] + c3(P["gas2"]) * smooth(0.4, 0.62, hue)[..., None]
    col = gas * (dens * 0.7)[..., None]
    col += c3(P["fil"]) * (wisp * 0.3)[..., None]
    col += c3(P["core"]) * (core * 0.5)[..., None]
    # dark dust lanes bite into the bright gas
    col *= (1.0 - 0.82 * dust * smooth(0.0, 0.5, dens + 0.2))[..., None]
    # reddened glow on the rims of the dust
    rim = smooth(0.38, 0.5, lanes) * (1 - smooth(0.5, 0.62, lanes)) * dens
    col += c3(P["core"]) * (rim * 0.12)[..., None]
    # galactic haze: a dim band of unresolved stars with its own lanes
    grain = nz.fbm(d, 3, 90.0)
    haze = wide * (0.25 + 0.75 * nz.fbm(q, 5, 1.2)) * (1.0 - 0.7 * dust)
    col += c3(P["haze"]) * (haze * (0.028 + 0.045 * grain))[..., None]
    col *= P["amount"]
    # filmic shoulder keeps the cores from clipping
    col = 1.0 - np.exp(-col * 1.25)
    # keep it rich: push saturation back up after the shoulder
    lum = (col * np.array([0.3, 0.55, 0.15], dtype=F)).sum(axis=2, keepdims=True)
    col = np.clip(lum + (col - lum) * 1.3, 0.0, 1.0)
    col = np.power(np.clip(col, 0, 1), 1.0 / 2.2)   # to sRGB
    rng = np.random.default_rng(1)
    out = np.clip(col * 255.0 + rng.random(col.shape, dtype=F) - 0.5, 0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGB")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    size = 4096
    if "--size" in sys.argv:
        size = int(sys.argv[sys.argv.index("--size") + 1])
        args = [a for a in args if a != str(size)]
    out = args[0]
    names = args[1:] or list(PRESETS.keys())
    for n in names:
        img = bake(n, size)
        path = "%s/nebula_%s.jpg" % (out, n)
        img.save(path, quality=90)
        print("baked", path, img.size)


if __name__ == "__main__":
    main()
