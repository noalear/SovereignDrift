"""Sovereign Drift II -- fleet-scale sound-effect generator.

Renders the sounds of the 3D game into assets/sfx/sd2/<name>_<NN>.ogg
(48 kHz Ogg Vorbis).  It reuses the synthesis kit of the first game
(tools/sfx/dsp.py and the blast and engine helpers in generate.py), but
everything here is built for a camera that sits far above a fleet:

  * world sounds are MONO, so the 3D players can place them;
  * engines are deep, steady beds with slow random swells only (the
    lesson of the first game's "weed-eater" drives: no fast flutter, no
    saw buzz, no comb widening);
  * weapons are short and distinct by class so forty ships firing do not
    turn to mush: each has its own band and its own shape;
  * interface and story stingers are stereo and sit above the battle.

    python3 tools/sfx/generate_sd2.py               # everything
    python3 tools/sfx/generate_sd2.py eng_ w_       # names starting so
    python3 tools/sfx/generate_sd2.py --report      # table only

Needs numpy, scipy, soundfile (numba optional) and ffmpeg with libvorbis.
Deterministic: same code, same files.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *  # noqa: E402,F403
import generate as g1  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sfx", "sd2")

SOUNDS = {}   # name -> (fn, variants, loudness_db, loop, mono)
BED_RMS_CAP = -25.0

J = g1.J
_drift = g1._drift
_noise2 = g1._noise2
_centre = g1._centre
_blast = g1._blast
_bell = g1._bell
TAU = 2 * math.pi


def sound(name, variants=1, loud=-18.0, loop=False, mono=True):
    def reg(fn):
        SOUNDS[name] = (fn, variants, loud, loop, mono)
        return fn
    return reg


def _swell(n, rng, rate=0.6, depth=0.2):
    return _drift(n, rng, rate, depth)


def _room(x, wet, decay, seed):
    """Reverb folded to mono-safe stereo (kept short for world sounds)."""
    return reverb(x, wet, decay, seed=seed)


# ==================================================================== engines
#
# Six hull classes, one voice each.  The class is told by where the weight
# sits (fighters 150-400 Hz, the mothership 30-90 Hz) and by one clean
# tone that gives each drive a note; all movement is slow and random.

def _engine(rng, d, body_hz, rush_hz, tones, tone_gain, rush_gain=1.0, sub=None):
    n = n_of(d)
    t = time(d)
    body = lp(brown(n, rng), body_hz) * 1.5
    rush = lp(lp(pink(n, rng), rush_hz), rush_hz * 1.5) * rush_gain
    x = drive((body + rush * _swell(n, rng, 0.5, 0.3)) * _swell(n, rng, 1.1, 0.16), 1.15)
    tone = np.zeros(n)
    for f, a, wob in tones:
        tone += sine(f * (1 + 0.0025 * np.sin(TAU * wob * t)), n) * a
    x = x + tone * tone_gain * (0.85 + 0.15 * np.sin(TAU * 0.21 * t))
    if sub:
        x = x + sine(sub, n) * 0.35
    return make_loop(hp(x, 26), 0.3)


@sound("eng_fighter", 1, -20.0, loop=True)
def eng_fighter(rng, v):
    """Strike craft: a tight, breathy thruster with a soft turbine note."""
    return _engine(rng, 4.5, 520, 1500, [(184, 1.0, 0.31), (368.6, 0.35, 0.23), (552, 0.1, 0.4)], 0.2, 1.3)


@sound("eng_corvette", 1, -20.0, loop=True)
def eng_corvette(rng, v):
    """Corvette: twin thrusters, lower and rounder."""
    return _engine(rng, 4.75, 400, 1000, [(110, 1.0, 0.19), (165.3, 0.5, 0.27), (220.4, 0.2, 0.13)], 0.26, 1.1)


@sound("eng_frigate", 1, -19.5, loop=True)
def eng_frigate(rng, v):
    """Frigate: a fusion torch with a reactor drone under it."""
    return _engine(rng, 5.25, 320, 750, [(73.4, 1.0, 0.17), (146.9, 0.4, 0.11), (220.3, 0.12, 0.29)], 0.3, 1.0)


@sound("eng_capital", 1, -19.0, loop=True)
def eng_capital(rng, v):
    """Capital ship: a slow heavy roar you feel before you hear it."""
    return _engine(rng, 5.75, 240, 560, [(49, 1.0, 0.13), (98.1, 0.45, 0.19), (147.2, 0.15, 0.09)], 0.34, 0.9)


@sound("eng_mothership", 1, -18.5, loop=True)
def eng_mothership(rng, v):
    """The Sovereign: a city under way.  A great low chord and a deep wash."""
    n = n_of(7.0)
    t = time(7.0)
    x = _engine(rng, 7.0, 200, 460, [(36.7, 1.0, 0.07), (73.4, 0.6, 0.11), (110.1, 0.3, 0.05), (146.8, 0.12, 0.13)], 0.36, 0.9)
    # the hum of the yards: a faint, clean fifth far above the drive
    m = len(x)
    air = (sine(196.0, n) + 0.6 * sine(293.7, n)) * 0.035 * (0.6 + 0.4 * np.sin(TAU * 0.09 * t))
    return x + air[n - m:] if m <= n else x


@sound("eng_utility", 1, -20.5, loop=True)
def eng_utility(rng, v):
    """Collectors and tenders: a plain, slightly rattly work drive."""
    n = n_of(4.5)
    x = _engine(rng, 4.5, 360, 880, [(92.5, 1.0, 0.23), (138.6, 0.45, 0.31)], 0.3, 1.0)
    rattle = bp(crackle(n, rng, 26.0, 0.002), 420, 1.4) * 0.5
    rattle = rattle[len(rattle) - len(x):]
    return x + rattle * 0.25


# ==================================================================== weapons

@sound("w_autocannon", 6, -19.0)
def w_autocannon(rng, v):
    """Strike craft autocannon: a three-round burp, dry and woody."""
    d = 0.34
    n = n_of(d)
    x = np.zeros(n)
    gap = J(rng, 0.052, 0.1)
    for i in range(3):
        m = n_of(0.16)
        f = J(rng, 190, 0.08)
        thump = sine(ramp(m, f * 2.2, f * 0.55), m) * env_exp(m, 0.022)
        crack = bp(white(m, rng), J(rng, 2400, 0.15), 1.1) * env_exp(m, 0.012) * 2.6
        x = place(x, thump + crack, i * gap, 1.0 - 0.12 * i)
    return drive(x, 2.0)


@sound("w_pulse", 5, -19.0)
def w_pulse(rng, v):
    """Pulse gun: a short bright bolt that drops as it leaves."""
    d = 0.3
    n = n_of(d)
    f = ramp(n, J(rng, 2300), J(rng, 420))
    body = fm_op(f, 0.5, env_points(n, [(0, 2.5), (0.05, 0.8), (d, 0.1)]), n) * env_points(n, [(0, 0), (0.002, 1), (0.06, 0.5), (d, 0)], 2.0)
    sub = sine(ramp(n, 180, 70), n) * env_exp(n, 0.03) * 0.7
    air = hp(white(n, rng), 5000) * env_exp(n, 0.012) * 0.5
    return lp(drive(body + sub + air, 1.5), 9000)


@sound("w_kinetic", 5, -17.0)
def w_kinetic(rng, v):
    """Frigate mass driver: a hard crack, a chest thump, a ring of the barrel."""
    d = 0.9
    n = n_of(d)
    crack = hp(white(n, rng), 1500) * env_exp(n, 0.014) * 3.2
    thump = sine(ramp(n, J(rng, 170), 50), n) * env_points(n, [(0, 0), (0.003, 1), (0.1, 0.35), (0.35, 0)], 2.0) * 1.0
    blast = lp(mix(brown(n, rng), pink(n, rng)), ramp(n, 5200, 300)) * env_points(n, [(0, 0), (0.004, 1), (0.08, 0.4), (0.4, 0)], 1.8) * 1.2
    ring = modal(white(n, rng) * env_exp(n, 0.002), metal_modes(J(rng, 310, 0.1), 5, rng, (0.12, 0.4))) * 0.5
    x = drive(crack + thump + blast + ring * 0.35, 2.2)
    return to_mono(_room(x, 0.22, 0.5, v))


@sound("w_heavy", 5, -15.5)
def w_heavy(rng, v):
    """Capital battery: a slow, enormous double report."""
    d = 1.9
    n = n_of(d)
    x = np.zeros(n)
    for i, at in enumerate((0.0, J(rng, 0.11, 0.2))):
        m = n_of(1.5)
        boom = sine(ramp(m, J(rng, 105), 30), m) * env_points(m, [(0, 0), (0.005, 1), (0.22, 0.4), (0.9, 0)], 1.7) * 1.6
        blast = lp(mix(brown(m, rng), pink(m, rng)), ramp(m, 6000, 220)) * env_points(m, [(0, 0), (0.004, 1.2), (0.12, 0.5), (0.8, 0)], 1.7) * 1.4
        crack = hp(white(m, rng), 1200) * env_exp(m, 0.018) * 2.6
        x = place(x, boom + blast + crack, at, 1.0 if i == 0 else 0.8)
    x = eq(drive(x, 2.0), "lowshelf", 80, 3.0)
    return to_mono(_room(x, 0.3, 0.9, v))


@sound("w_flak", 5, -18.5)
def w_flak(rng, v):
    """Flak: a quick pop-pop-pop and the crackle of the bursts."""
    d = 0.7
    n = n_of(d)
    x = np.zeros(n)
    for i in range(4):
        m = n_of(0.2)
        pop = sine(ramp(m, J(rng, 420, 0.2), 120), m) * env_exp(m, 0.016) + bp(white(m, rng), J(rng, 1500, 0.3), 0.9) * env_exp(m, 0.02) * 1.2
        x = place(x, pop, i * J(rng, 0.045, 0.25) + rng.uniform(0, 0.01), rng.uniform(0.7, 1.0))
    burst = bp(crackle(n, rng, env_points(n, [(0, 0), (0.12, 900), (0.3, 500), (d, 0)]), 0.0007), 2600, 0.8) * 6
    x = drive(x + burst * 0.3, 1.8)
    return x


@sound("w_ion", 4, -17.0)
def w_lance(rng, v):
    """Lance: a short whine of charge, then a tearing white beam."""
    d = 1.7
    n = n_of(d)
    t = time(d)
    charge = sine(ramp(n, 300, J(rng, 2600)), n) * env_points(n, [(0, 0), (0.22, 0.55), (0.25, 0)], 1.0)
    f0 = J(rng, 620, 0.06)
    env = env_points(n, [(0, 0), (0.24, 0), (0.26, 1), (1.1, 0.85), (d, 0)], 1.4)
    beam = (saw(f0, n) * 0.4 + sine(f0 * 2.01, n) * 0.5 + sine(f0 * 3.02, n) * 0.25)
    beam = lp(beam, 3200 * _swell(n, rng, 3.0, 0.25))
    tear = bp(white(n, rng), 3800 * _swell(n, rng, 2.2, 0.2), 1.2) * 0.9
    low = sine(f0 / 4, n) * 0.35
    x = charge + (beam + tear + low) * env * (1 + 0.12 * lp(white(n, rng), 14) * 6)
    snap = hp(white(n, rng), 2000) * np.roll(env_exp(n, 0.01), n_of(0.25)) * 1.5
    snap[:n_of(0.25)] = 0
    return to_mono(_room(drive(x + snap, 1.6), 0.2, 0.6, v))


@sound("w_ephyri", 5, -18.5)
def w_ephyri(rng, v):
    """Ephyri: a glassy, liquid pulse, like a struck bowl under water."""
    d = 0.9
    n = n_of(d)
    f = J(rng, [392.0, 440.0, 523.3, 587.3, 659.3][v % 5], 0.01)
    bend = ramp(n, 1.5, 1.0)
    bowl = (sine(f * bend, n) + 0.5 * sine(f * 2.76 * bend, n) + 0.25 * sine(f * 5.4 * bend, n)) * env_exp(n, 0.2, 0.004)
    drop = sine(ramp(n, f * 3.2, f * 0.8), n) * env_exp(n, 0.03) * 0.6
    wash = bp(pink(n, rng), ramp(n, 2600, 700), 2.0) * env_points(n, [(0, 0), (0.02, 0.7), (0.5, 0)], 1.5)
    return to_mono(_room(bowl * 0.6 + drop + wash * 0.6, 0.35, 0.8, v))


@sound("w_skethra", 5, -18.5)
def w_skethra(rng, v):
    """Skethra: a rasping spit of something that eats metal."""
    d = 0.55
    n = n_of(d)
    f = ramp(n, J(rng, 900), J(rng, 260))
    rasp = bp(white(n, rng), f * 2.5, 3.0) * 2.2 * (1 + 0.6 * square(J(rng, 150, 0.2), n) * env_points(n, [(0, 1), (d, 0.2)]))
    spit = fold(sine(f, n) * env_points(n, [(0, 0), (0.004, 1), (0.1, 0.5), (d, 0)], 2.0) * 1.8, 1.4) * 0.5
    hiss = hp(white(n, rng), 4500) * env_points(n, [(0, 0), (0.03, 0.6), (d, 0)], 1.3) * 0.5
    env = env_points(n, [(0, 0), (0.003, 1), (0.12, 0.6), (d, 0)], 1.8)
    return drive((rasp * 0.6 + spit) * env + hiss, 1.7)


# ================================================================= explosions

@sound("capexplode", 3, -12.0)
def capexplode(rng, v):
    """A capital ship dying: the keel breaks, magazines go, a long rumble."""
    d = 7.5
    n = n_of(d)
    t = time(d)
    x = _blast(rng, n, J(rng, 2.6, 0.08), d)
    for _ in range(int(rng.integers(3, 6))):
        m = n_of(2.6)
        x = place(x, _blast(rng, m, rng.uniform(0.7, 1.3), 2.6), rng.uniform(0.3, 3.2), rng.uniform(0.3, 0.6))
    # the hull tearing: a slow metal groan that falls in pitch
    ex = brown(n, rng) * env_points(n, [(0, 0), (0.3, 1), (2.5, 0.5), (4.5, 0)])
    groan = modal(ex, [(J(rng, 70), 0.9, 1.0), (J(rng, 113), 0.7, 0.7), (J(rng, 187), 0.5, 0.5), (J(rng, 251), 0.4, 0.3)]) * 0.5
    rumble = lp(brown(n, rng), 90) * _swell(n, rng, 1.4, 0.4) * env_points(n, [(0, 0), (0.3, 1), (3.0, 0.6), (d, 0)], 1.3) * 2.2
    x = eq(drive(x + groan + rumble, 1.6), "lowshelf", 65, 4.0)
    return to_mono(_room(x, 0.35, 2.0, v))


@sound("megaexplode", 2, -10.5)
def megaexplode(rng, v):
    """A mothership or the anchor going: silence, light, then everything."""
    d = 11.0
    n = n_of(d)
    x = np.zeros(n)
    # the intake: all sound pulled inward
    m = n_of(1.1)
    suck = (bp(white(m, rng), ramp(m, 300, 5200), 2.0) * env_points(m, [(0, 0), (1.0, 1), (1.1, 0)], 0.5) * 0.8)[::1]
    x = place(x, suck, 0.0)
    main = _blast(rng, n - n_of(1.15), 3.6, d - 1.15)
    x = place(x, main, 1.15, 1.3)
    for _ in range(7):
        mm = n_of(3.0)
        x = place(x, _blast(rng, mm, rng.uniform(0.8, 1.6), 3.0), rng.uniform(1.5, 6.0), rng.uniform(0.25, 0.5))
    sub = sine(ramp(n, 52, 19), n) * env_points(n, [(0, 0), (1.15, 0), (1.2, 1), (4.0, 0.5), (d, 0)], 1.4) * 1.8
    rumble = lp(brown(n, rng), 80) * _swell(n, rng, 1.0, 0.45) * env_points(n, [(0, 0), (1.15, 0), (1.6, 1), (5.0, 0.6), (d, 0)], 1.2) * 2.6
    x = eq(drive(x + sub + rumble, 1.7), "lowshelf", 60, 4.0)
    return to_mono(_room(x, 0.4, 2.8, v))


@sound("debris", 4, -20.0)
def debris(rng, v):
    """Wreckage tumbling past: groans, pings and a scatter of grit."""
    d = 2.6
    n = n_of(d)
    x = np.zeros(n)
    for _ in range(int(rng.integers(4, 8))):
        m = n_of(0.9)
        p = modal(white(m, rng) * env_exp(m, 0.0015), metal_modes(rng.uniform(260, 1900), 6, rng, (0.08, 0.5)))
        x = place(x, p, rng.uniform(0.0, d * 0.7), rng.uniform(0.4, 1.2))
    grit = bp(crackle(n, rng, env_points(n, [(0, 600), (d, 0)]), 0.0008), 2800, 0.8) * 5
    groan = modal(brown(n, rng) * env_points(n, [(0, 0), (0.4, 1), (d, 0)]), [(J(rng, 96), 0.6, 1.0), (J(rng, 151), 0.5, 0.6)]) * 0.25
    return to_mono(_room(drive((x + grit * 0.25 + groan) * 0.5, 2.0), 0.3, 0.9, v))


@sound("shield", 4, -20.0)
def shield(rng, v):
    """A shield taking a hit (the first game's shield voices, in mono)."""
    return to_mono(g1.shield_l(rng, v, [2, 4, 6, 3][v % 4]))


@sound("hit_armor", 4, -19.5)
def hit_armor(rng, v):
    """A round stopped by plate."""
    return to_mono(g1.hit_armor(rng, v, [1, 2, 3, 2][v % 4]))


# ================================================================= hyperspace

@sound("jump_charge", 2, -15.0)
def jump_charge(rng, v):
    """Hyperdrive spooling: a slow rising chord and gathering air."""
    d = 3.4
    n = n_of(d)
    t = time(d)
    rise = ramp(n, 1.0, 2.0)
    chord = np.zeros(n)
    for f, a in ((55, 1.0), (82.5, 0.7), (110, 0.6), (165, 0.4), (220, 0.25)):
        chord += sine(f * rise * (1 + 0.003 * np.sin(TAU * 0.7 * t)), n) * a
    chord *= env_points(n, [(0, 0), (d * 0.9, 1), (d, 0.9)], 0.6) * 0.3
    air = bp(pink(n, rng), ramp(n, 250, 4200), 1.6) * env_points(n, [(0, 0), (d, 1)], 0.5) * 0.9
    tick = hp(crackle(n, rng, env_points(n, [(0, 2), (d, 60)]), 0.0008), 3000) * 3 * env_points(n, [(0, 0.2), (d, 1)])
    x = drive(chord + air + tick * 0.2, 1.3)
    return to_mono(fade(x, 0.02, 0.01))


@sound("jump_out", 3, -13.5)
def jump_out(rng, v):
    """A ship tears a way through: a crack, a falling howl, a soft door closing."""
    d = 2.6
    n = n_of(d)
    crack = hp(white(n, rng), 900) * env_exp(n, 0.012) * 2.5
    howl = bp(mix(pink(n, rng), white(n, rng) * 0.5), ramp(n, J(rng, 5200), 140), 2.4) * env_points(n, [(0, 0), (0.01, 1.2), (0.5, 0.5), (1.6, 0)], 1.6) * 1.5
    tone = sine(ramp(n, J(rng, 880), 55), n) * env_points(n, [(0, 0), (0.01, 0.8), (0.9, 0)], 1.8) * 0.5
    boom = sine(ramp(n, 90, 28), n) * env_points(n, [(0, 0), (0.008, 1), (0.5, 0.4), (1.4, 0)], 1.6) * 1.5
    x = drive(crack + howl + tone + boom, 1.6)
    return to_mono(_room(x, 0.4, 1.6, v))


@sound("jump_in", 3, -14.0)
def jump_in(rng, v):
    """A ship arrives: air rushing back, then the thump of mass."""
    d = 2.4
    n = n_of(d)
    at = 0.75
    rush = bp(pink(n, rng), ramp(n, 180, J(rng, 4600)), 2.0) * env_points(n, [(0, 0), (at, 1), (at + 0.03, 0.1), (d, 0)], 0.45) * 1.2
    tone = sine(ramp(n, 60, J(rng, 700)), n) * env_points(n, [(0, 0), (at, 0.5), (at + 0.02, 0)], 0.5)
    m = n - n_of(at)
    thump = sine(ramp(m, 110, 30), m) * env_points(m, [(0, 0), (0.006, 1), (0.4, 0.35), (1.2, 0)], 1.7) * 1.7
    flash = hp(white(m, rng), 1500) * env_exp(m, 0.02) * 1.6 + lp(brown(m, rng), ramp(m, 3000, 200)) * env_exp(m, 0.25) * 1.2
    x = rush + tone
    x = place(x, thump + flash, at)
    return to_mono(_room(drive(x, 1.5), 0.35, 1.3, v))


# ============================================================ story set pieces

@sound("snare", 2, -15.0)
def snare(rng, v):
    """A Loom tether takes hold: a cable comes taut and the hull sings."""
    d = 3.6
    n = n_of(d)
    zing = sine(ramp(n, J(rng, 2400), 180), n) * env_points(n, [(0, 0), (0.004, 1), (0.35, 0.2), (0.8, 0)], 2.0) * 0.7
    whip = hp(white(n, rng), 2500) * env_exp(n, 0.02) * 1.5
    ex = brown(n, rng) * env_points(n, [(0, 0), (0.3, 1), (1.5, 0.6), (d, 0)]) + white(n, rng) * env_exp(n, 0.004) * 4
    f = J(rng, 82)
    cable = modal(ex, [(f, 1.6, 1.0), (f * 2.01, 1.2, 0.6), (f * 3.03, 0.9, 0.4), (f * 4.9, 0.6, 0.25), (f * 7.2, 0.4, 0.12)]) * 0.35
    creak = bp(crackle(n, rng, env_points(n, [(0, 0), (0.4, 40), (2.0, 14), (d, 0)]), 0.003), 700, 2.5) * 3
    x = drive(zing + whip + cable + creak * 0.4, 1.5)
    return to_mono(_room(x, 0.35, 1.6, v))


@sound("flare_front", 1, -13.0)
def flare_front(rng, v):
    """The dying Sun breathes out: a wall of fire crossing the system."""
    d = 9.0
    n = n_of(d)
    env = env_points(n, [(0, 0), (2.6, 1), (4.5, 0.8), (d, 0)], 0.7)
    roar = lp(_noise2(brown, n, rng, 0.5), 900) * 1.8
    sweep = svf(_noise2(pink, n, rng, 0.6), ramp(n, 240, 3800) * _swell(n, rng, 0.8, 0.25), 1.6, "lp") * 1.4
    sizzle = hp(_noise2(white, n, rng, 0.9), 5000) * 0.35 * _swell(n, rng, 2.0, 0.5)[:, None]
    sub = _centre(sine(ramp(n, 38, 52), n) * 0.3)
    x = (hp(roar, 45) + sweep + sizzle + sub) * (env * _swell(n, rng, 0.7, 0.2))[:, None]
    return to_mono(fade(drive(x, 1.4), 0.3, 1.5))


@sound("lance_charge", 1, -13.5)
def lance_charge(rng, v):
    """The Loom Mother's great lance: a long hungry charge and a blow like a bell."""
    d = 7.5
    n = n_of(d)
    t = time(d)
    at = 4.6
    up = env_points(n, [(0, 0), (at, 1), (at + 0.02, 0)], 0.5)
    f = ramp(n, 60, 480)
    hum = (saw(f, n) * 0.3 + sine(f * 1.5, n) * 0.5 + sine(f * 0.5, n) * 0.8)
    hum = lp(hum, ramp(n, 400, 5200)) * up * (1 + 0.25 * np.sin(TAU * ramp(n, 2, 15) * t)) * 0.7
    air = bp(pink(n, rng), ramp(n, 300, 6000), 2.2) * up * 0.8
    m = n - n_of(at)
    strike = _blast(rng, m, 2.2, d - at) * 1.2
    bell = modal(white(m, rng) * env_exp(m, 0.003) * 4, [(98, 2.4, 1.0), (147.5, 2.0, 0.7), (233, 1.4, 0.5), (311, 1.0, 0.3), (466, 0.7, 0.2)]) * 0.6
    beam = bp(white(m, rng), 2800, 1.0) * env_points(m, [(0, 1), (0.9, 0.6), (1.6, 0)], 1.4) * 1.3
    x = hum + air
    x = place(x, strike + bell + beam, at)
    return to_mono(_room(drive(x, 1.5), 0.35, 2.2, v))


@sound("anchor_wind", 1, -15.0)
def anchor_wind(rng, v):
    """The anchor drinking a star: a slow wheel of iron turning faster."""
    d = 7.0
    n = n_of(d)
    t = time(d)
    rate = ramp(n, 0.6, 2.6)
    phase = np.cumsum(rate) / RATE
    turn = 0.5 + 0.5 * np.sin(TAU * phase)
    grind = bp(brown(n, rng), 160 + 240 * turn, 2.5) * 1.6
    f = ramp(n, 41, 62)
    drone = (sine(f, n) + 0.6 * sine(f * 1.5, n) + 0.3 * sine(f * 2.02, n)) * 0.5
    whine = sine(ramp(n, 300, 1250) * (1 + 0.01 * np.sin(TAU * 5 * t)), n) * env_points(n, [(0, 0), (d, 0.22)], 0.5)
    env = env_points(n, [(0, 0), (1.2, 0.7), (d - 0.3, 1), (d, 0)], 0.8)
    x = (grind * (0.6 + 0.4 * turn) + drone + whine) * env
    return to_mono(_room(drive(x, 1.3), 0.3, 1.8, v))


@sound("anchor_break", 1, -11.0)
def anchor_break(rng, v):
    """The anchor breaks: a ring of black iron shatters and the star is free."""
    d = 12.0
    n = n_of(d)
    x = _blast(rng, n, 3.2, d) * 1.1
    for _ in range(9):
        m = n_of(3.0)
        x = place(x, _blast(rng, m, rng.uniform(0.9, 1.7), 3.0), rng.uniform(0.2, 5.5), rng.uniform(0.3, 0.55))
    # the ring itself: a huge cracked bell
    ex = white(n, rng) * env_exp(n, 0.004) * 5 + brown(n, rng) * env_points(n, [(0, 1), (3.0, 0)]) * 0.3
    bell = modal(ex, [(55, 5.0, 1.0), (81.6, 4.2, 0.8), (130.2, 3.4, 0.6), (196.7, 2.6, 0.45), (277.9, 1.8, 0.3), (415.1, 1.2, 0.2)]) * 0.55
    # and then the star: a warm rising light where the roar was
    t = time(d)
    warm = (sine(110, n) + 0.7 * sine(164.8, n) + 0.5 * sine(220, n) + 0.3 * sine(329.6, n)) * env_points(n, [(0, 0), (4.0, 0), (8.5, 1), (d, 0)], 0.8) * 0.12
    warm *= 0.85 + 0.15 * np.sin(TAU * 0.4 * t)
    x = eq(drive(x + bell, 1.6), "lowshelf", 60, 4.0) + warm
    return to_mono(_room(x, 0.4, 3.0, v))


def _song_voice(n, rng, notes, glide=0.25, vib=4.6):
    """An Ephyri singer: a pure, breathy voice sliding between notes."""
    t = np.arange(n) / RATE
    f = np.full(n, notes[0][1], dtype=float)
    env = np.zeros(n)
    for i, (at, hz, dur) in enumerate(notes):
        a, b = n_of(at), min(n, n_of(at + dur))
        if a >= n:
            break
        prev = notes[i - 1][1] if i else hz
        gl = min(n_of(glide), b - a)
        f[a:a + gl] = prev * (hz / prev) ** np.linspace(0, 1, gl)
        f[a + gl:] = hz
        seg = b - a
        e = np.sin(np.linspace(0, math.pi, seg)) ** 0.6
        env[a:b] = np.maximum(env[a:b], e)
    f = f * (1 + 0.006 * np.sin(TAU * vib * t) * np.clip(env, 0, 1))
    voice = sine(f, n) + 0.35 * sine(f * 2, n) + 0.12 * sine(f * 3, n) + 0.05 * sine(f * 4.02, n)
    breath = bp(pink(n, rng), f * 2.0, 3.0) * 0.5
    return (voice * 0.5 + breath) * env


@sound("ephyri_song", 3, -17.0)
def ephyri_song(rng, v):
    """The Ephyri sing: two voices, far off, in deep water."""
    d = 7.0
    n = n_of(d)
    tunes = [
        [(0.0, 220.0, 1.6), (1.4, 293.7, 1.5), (2.8, 261.6, 1.4), (4.1, 196.0, 2.4)],
        [(0.0, 196.0, 1.8), (1.6, 246.9, 1.4), (2.9, 329.6, 1.6), (4.4, 293.7, 2.2)],
        [(0.0, 261.6, 1.5), (1.3, 220.0, 1.5), (2.7, 174.6, 1.6), (4.2, 196.0, 2.4)],
    ]
    a = _song_voice(n, rng, tunes[v % 3])
    b = _song_voice(n, rng, [(at + 0.7, hz * 1.5, dur) for at, hz, dur in tunes[(v + 1) % 3]], 0.35, 4.1) * 0.5
    x = lp(a + b, 2600)
    return to_mono(reverb(x, 0.6, 2.6, seed=v, damp=3200))


@sound("ephyri_death", 1, -15.0)
def ephyri_death(rng, v):
    """An Ephyri elder dies: the song falls, breaks, and one small voice begins."""
    d = 10.0
    n = n_of(d)
    fall = _song_voice(n, rng, [(0.0, 329.6, 1.8), (1.5, 293.7, 1.6), (2.9, 220.0, 1.8), (4.4, 146.8, 2.6)], 0.5, 3.8)
    low = _song_voice(n, rng, [(0.3, 110.0, 3.0), (3.0, 82.4, 3.6)], 0.8, 2.6) * 0.7
    shatter = hp(crackle(n, rng, env_points(n, [(0, 0), (6.2, 0), (6.3, 1400), (7.6, 0)]), 0.0005), 3500) * 5
    chime = np.zeros(n)
    for i, f in enumerate((1318.5, 1568.0, 1975.5, 2349.3, 1760.0)):
        m = n_of(1.6)
        chime = place(chime, _bell(f, m, 0.7, 1.2), 6.3 + i * 0.16, 0.3)
    young = _song_voice(n, rng, [(7.6, 587.3, 1.0), (8.4, 659.3, 1.4)], 0.2, 5.4) * 0.6
    x = lp(fall + low, 2400) + shatter * 0.15 + chime + young
    return to_mono(reverb(x, 0.6, 2.8, seed=3, damp=3600))


# ================================================================ fleet work

@sound("flyby", 4, -22.0)
def flyby(rng, v):
    """A wing passing the camera."""
    d = 1.3
    n = n_of(d)
    peak = J(rng, 0.55, 0.15)
    env = env_points(n, [(0, 0), (peak, 1), (d, 0)], 0.5) ** 2
    f = ramp(n, J(rng, 1500), J(rng, 380))
    x = bp(pink(n, rng), f, 1.5) * 1.8 + lp(brown(n, rng), 300) * 0.8 + sine(ramp(n, J(rng, 240), J(rng, 150)), n) * 0.15
    return x * env


@sound("launch_bay", 3, -19.0)
def launch_bay(rng, v):
    """A ship leaves the bay: clamps let go, a push of thrust."""
    d = 1.5
    n = n_of(d)
    m = n_of(0.5)
    clunk = modal(white(m, rng) * env_exp(m, 0.002) * 3, metal_modes(J(rng, 180), 6, rng, (0.05, 0.25))) * 0.8 + sine(ramp(m, 120, 50), m) * env_exp(m, 0.04)
    push = bp(pink(n, rng), ramp(n, 300, J(rng, 1500)), 1.3) * env_points(n, [(0, 0), (0.15, 0), (0.5, 1), (d, 0)], 1.3) * 1.3
    low = lp(brown(n, rng), 260) * env_points(n, [(0, 0), (0.15, 0), (0.45, 1), (d, 0)], 1.4)
    x = push + low
    x = place(x, clunk, 0.0)
    return to_mono(_room(drive(x, 1.3), 0.2, 0.6, v))


@sound("ore_drop", 3, -21.0)
def ore_drop(rng, v):
    """A collector unloads: rock pouring into a hopper."""
    d = 1.6
    n = n_of(d)
    dens = env_points(n, [(0, 0), (0.1, 900), (0.9, 600), (d, 0)])
    rock = bp(crackle(n, rng, dens, 0.0015), J(rng, 900), 0.8) * 5 + lp(crackle(n, rng, dens * 0.25, 0.004), 300) * 6
    hopper = modal(rock, metal_modes(J(rng, 140), 4, rng, (0.05, 0.2))) * 0.1
    m = n_of(0.4)
    clank = modal(white(m, rng) * env_exp(m, 0.002) * 3, metal_modes(J(rng, 420), 5, rng, (0.05, 0.25))) * 0.5
    x = rock * 0.5 + hopper
    x = place(x, clank, d - 0.5)
    return drive(x, 1.3)


@sound("dock_clamp", 3, -20.0)
def dock_clamp(rng, v):
    """Docking: servo, latch, seal."""
    d = 1.2
    n = n_of(d)
    servo = sine(ramp(n, J(rng, 180), J(rng, 320)), n) * env_points(n, [(0, 0), (0.05, 0.4), (0.45, 0.4), (0.5, 0)]) * (1 + 0.2 * sine(31, n))
    m = n_of(0.6)
    latch = modal(white(m, rng) * env_exp(m, 0.002) * 3, metal_modes(J(rng, 240), 6, rng, (0.05, 0.3))) + sine(ramp(m, 140, 55), m) * env_exp(m, 0.05) * 1.2
    seal = hp(white(n, rng), 3000) * env_points(n, [(0, 0), (0.62, 0), (0.66, 0.5), (1.1, 0)], 1.6) * 0.5
    x = servo * 0.4 + seal
    x = place(x, latch, 0.5)
    return to_mono(_room(x, 0.18, 0.5, v))


@sound("capture_done", 2, -17.0)
def capture_done(rng, v):
    """A prize crew takes the bridge: locks fall, a short call of success."""
    d = 1.8
    n = n_of(d)
    x = np.zeros(n)
    for i in range(3):
        m = n_of(0.35)
        lock = modal(white(m, rng) * env_exp(m, 0.002) * 3, metal_modes(J(rng, 300 + i * 90), 5, rng, (0.04, 0.2)))
        x = place(x, lock, i * 0.14, 0.6)
    for i, f in enumerate((392.0, 523.3, 784.0)):
        m = n_of(0.9)
        x = place(x, _bell(f, m, 0.5, 1.4) * 0.5, 0.5 + i * 0.12)
    return to_mono(_room(x, 0.25, 0.8, v))


# ================================================================= interface
#
# One family: soft glass and brass, short, pitched on D so stacked clicks
# never clash.  Orders are answered by a tone, not a word; the voices do
# the talking.

D = 293.66


def _tick(n, f, decay=0.03, bright=1.5):
    return fm_op(f, 2.0, env_points(n, [(0, bright), (decay * 2, 0.1)]), n) * env_exp(n, decay, 0.0008)


def _ui(x, wide=0.25, verb=0.12, seed=1):
    st = np.stack([x, x], axis=1)
    return reverb(st, verb, 0.35, seed=seed, width=1.0 + wide) if verb else st


@sound("ui_select", 3, -27.0, mono=False)
def ui_select(rng, v):
    n = n_of(0.14)
    f = D * 4 * [1.0, 1.122, 0.891][v % 3]
    return _ui(_tick(n, f, 0.02, 1.0) + hp(white(n, rng), 5000) * env_exp(n, 0.004) * 0.25, verb=0.08, seed=v)


@sound("ui_order", 3, -25.0, mono=False)
def ui_order(rng, v):
    """Order given: two quick rising notes."""
    n = n_of(0.3)
    x = np.zeros(n)
    f = D * 2 * [1.0, 1.0, 1.122][v % 3]
    x = place(x, _tick(n_of(0.2), f, 0.035), 0.0)
    x = place(x, _tick(n_of(0.22), f * 1.5, 0.045), 0.06, 0.9)
    return _ui(x, seed=v)


@sound("ui_order_attack", 3, -24.0, mono=False)
def ui_order_attack(rng, v):
    """Attack order: lower, harder, with a bite."""
    n = n_of(0.34)
    x = np.zeros(n)
    f = D * [1.0, 1.0, 0.944][v % 3]
    x = place(x, _tick(n_of(0.2), f * 2, 0.03, 3.0), 0.0)
    x = place(x, _tick(n_of(0.25), f * 1.5, 0.05, 3.5), 0.055)
    x += sine(ramp(n, 160, 70), n) * env_exp(n, 0.03) * 0.5
    return _ui(drive(x, 1.4), seed=v)


@sound("ui_error", 2, -24.0, mono=False)
def ui_error(rng, v):
    n = n_of(0.32)
    x = np.zeros(n)
    for i in range(2):
        m = n_of(0.14)
        x = place(x, (square(D * 0.5, m) * 0.4 + sine(D * 0.5 * 1.06, m)) * env_points(m, [(0, 0), (0.004, 1), (0.09, 0.6), (0.14, 0)]), i * 0.15)
    return _ui(lp(x, 1800), verb=0.06, seed=v)


@sound("ui_queue", 2, -25.0, mono=False)
def ui_queue(rng, v):
    """Something added to a build or research queue: a soft stamped click."""
    n = n_of(0.22)
    x = _tick(n, D * 3, 0.03, 1.2) + sine(ramp(n, 220, 110), n) * env_exp(n, 0.02) * 0.7
    x += bp(white(n, rng), 2500, 1.2) * env_exp(n, 0.006) * 0.5
    return _ui(x, verb=0.08, seed=v)


@sound("ui_tab", 2, -28.0, mono=False)
def ui_tab(rng, v):
    n = n_of(0.12)
    x = bp(white(n, rng), ramp(n, 2000, 4200), 1.5) * env_points(n, [(0, 0), (0.03, 1), (0.1, 0)]) + _tick(n, D * 6, 0.015, 0.6) * 0.5
    return _ui(x, verb=0.06, seed=v)


@sound("ui_alert", 1, -20.0, mono=False)
def ui_alert(rng, v):
    """Under attack: three urgent notes, the top one held."""
    n = n_of(0.9)
    x = np.zeros(n)
    for i, (f, dur) in enumerate(((D * 2, 0.12), (D * 2, 0.12), (D * 2.67, 0.4))):
        m = n_of(dur + 0.15)
        note = (sine(f, m) + 0.4 * sine(f * 2, m) + 0.2 * square(f, m)) * env_points(m, [(0, 0), (0.006, 1), (dur, 0.7), (dur + 0.15, 0)])
        x = place(x, note, i * 0.15)
    return _ui(lp(x, 4500), verb=0.15, seed=4)


@sound("ui_sensors_on", 1, -24.0, mono=False)
def ui_sensors_on(rng, v):
    n = n_of(0.5)
    x = bp(pink(n, rng), ramp(n, 300, 3800), 2.2) * env_points(n, [(0, 0), (0.3, 1), (0.5, 0)], 0.6) * 1.2 + sine(ramp(n, D, D * 4), n) * env_points(n, [(0, 0), (0.3, 0.4), (0.5, 0)]) * 0.4
    return _ui(x, 0.6, 0.2, 5)


@sound("ui_sensors_off", 1, -24.0, mono=False)
def ui_sensors_off(rng, v):
    n = n_of(0.45)
    x = bp(pink(n, rng), ramp(n, 3800, 300), 2.2) * env_points(n, [(0, 0), (0.05, 1), (0.45, 0)], 1.4) * 1.2 + sine(ramp(n, D * 4, D), n) * env_points(n, [(0, 0.4), (0.4, 0)]) * 0.4
    return _ui(x, 0.6, 0.2, 6)


def _chime(notes, gap, length=1.4, decay=0.6, bright=1.6, gain=0.5):
    n = n_of(length)
    x = np.zeros(n)
    for i, f in enumerate(notes):
        m = n_of(min(length, decay * 2.2))
        x = place(x, _bell(f, m, decay, bright) * gain + sine(f, m) * env_exp(m, decay * 0.4, 0.003) * gain * 0.6, i * gap)
    return x


@sound("notify_good", 2, -23.0, mono=False)
def notify_good(rng, v):
    return _ui(_chime([D * 2, D * 3] if v == 0 else [D * 2.25, D * 3], 0.09, 0.9, 0.35), 0.4, 0.2, v)


@sound("notify_warn", 2, -22.0, mono=False)
def notify_warn(rng, v):
    return _ui(_chime([D * 2.4, D * 2] if v == 0 else [D * 2.4, D * 1.8], 0.12, 0.9, 0.3, 2.6), 0.4, 0.2, v)


@sound("comms_open", 3, -26.0, mono=False)
def comms_open(rng, v):
    """A channel opens: a breath of carrier and a soft double tick."""
    n = n_of(0.3)
    hiss = bp(white(n, rng), 2600, 0.8) * env_points(n, [(0, 0), (0.02, 0.5), (0.25, 0.15), (0.3, 0)])
    x = hiss
    x = place(x, _tick(n_of(0.1), D * 5, 0.012, 0.8), 0.0, 0.6)
    x = place(x, _tick(n_of(0.1), D * 6, 0.012, 0.8), 0.07, 0.6)
    return _ui(x, verb=0.05, seed=v)


@sound("build_done", 2, -22.0, mono=False)
def build_done(rng, v):
    """Construction complete: a yard bell and a hiss of the slip."""
    n = n_of(1.2)
    x = _chime([D * 1.5, D * 2], 0.1, 1.2, 0.5, 2.0)
    x = x + hp(white(n, rng), 3500) * env_points(n, [(0, 0), (0.02, 0.25), (0.4, 0)], 1.6)
    return _ui(x, 0.4, 0.22, 10 + v)


@sound("research_start", 1, -24.0, mono=False)
def research_start(rng, v):
    n = n_of(0.8)
    x = _chime([D * 3, D * 4, D * 4.5], 0.06, 0.8, 0.25, 1.0, 0.4)
    return _ui(x, 0.5, 0.2, 12)


@sound("research_done", 1, -21.0, mono=False)
def research_done(rng, v):
    """Research complete: a bright rising four."""
    x = _chime([D * 2, D * 2.5, D * 3, D * 4], 0.085, 1.6, 0.55, 1.4)
    return _ui(x, 0.5, 0.28, 13)


@sound("objective_new", 1, -21.0, mono=False)
def objective_new(rng, v):
    x = _chime([D * 1.5, D * 2.25], 0.14, 1.3, 0.6, 1.2)
    n = len(x)
    x = x + sine(D * 0.75, n) * env_exp(n, 0.25, 0.01) * 0.25
    return _ui(x, 0.5, 0.28, 14)


@sound("objective_done", 1, -20.0, mono=False)
def objective_done(rng, v):
    x = _chime([D * 2, D * 3, D * 4], 0.1, 1.6, 0.65, 1.4)
    n = len(x)
    x = x + sine(D, n) * env_exp(n, 0.3, 0.01) * 0.25
    return _ui(x, 0.5, 0.3, 15)


@sound("objective_failed", 1, -20.0, mono=False)
def objective_failed(rng, v):
    x = _chime([D * 2, D * 1.6, D * 1.19], 0.16, 1.8, 0.7, 2.4)
    n = len(x)
    x = x + sine(ramp(n, D * 0.6, D * 0.5), n) * env_exp(n, 0.4, 0.01) * 0.4
    return _ui(lp(x, 3500), 0.5, 0.3, 16)


@sound("promote", 1, -21.0, mono=False)
def promote(rng, v):
    """A crew earns a rank: a short bright flourish."""
    x = _chime([D * 3, D * 4, D * 6], 0.05, 1.0, 0.4, 1.8, 0.45)
    return _ui(x, 0.5, 0.22, 17)


def _pad(n, freqs, rng, bright=1600.0):
    t = np.arange(n) / RATE
    out = np.zeros((n, 2))
    for f in freqs:
        for c, det in ((0, 1.003), (1, 0.997)):
            out[:, c] += sine(f * det, n, rng.random()) + 0.35 * sine(f * 2 * det, n, rng.random()) + 0.12 * sine(f * 3 * det, n, rng.random())
    return lp(out, bright) / len(freqs)


@sound("mission_won", 1, -16.0, mono=False)
def mission_won(rng, v):
    """Mission complete: a wide major swell, brass on top, a long tail.
    Not a tune: one held breath."""
    d = 5.5
    n = n_of(d)
    env = env_points(n, [(0, 0), (0.6, 0.7), (1.6, 1), (3.2, 0.7), (d, 0)], 0.9)
    pad = _pad(n, [D * 0.5, D * 0.75, D, D * 1.26, D * 1.5], rng, 2200) * env[:, None]
    brass = np.zeros(n)
    for i, f in enumerate((D, D * 1.5, D * 2)):
        m = n_of(2.6)
        note = lp(saw(f, m) * 0.5 + sine(f, m), ramp(m, 2800, 600)) * env_points(m, [(0, 0), (0.05, 1), (0.6, 0.6), (2.6, 0)], 1.4)
        brass = place(brass, note, 0.55 + i * 0.2, 0.22)
    sub = sine(D * 0.25, n) * env * 0.35
    x = pad * 0.7 + _centre(brass + sub)
    return reverb(x, 0.4, 2.2, seed=21)


@sound("mission_lost", 1, -16.0, mono=False)
def mission_lost(rng, v):
    """Mission failed: a low minor swell that falls away."""
    d = 5.5
    n = n_of(d)
    env = env_points(n, [(0, 0), (0.4, 1), (2.0, 0.6), (d, 0)], 1.2)
    bend = ramp(n, 1.0, 0.94)
    t = np.arange(n) / RATE
    pad = np.zeros((n, 2))
    for f in (D * 0.5, D * 0.595, D * 0.75, D * 1.19):
        pad[:, 0] += sine(f * bend * 1.003, n) + 0.3 * sine(f * bend * 2.006, n)
        pad[:, 1] += sine(f * bend * 0.997, n) + 0.3 * sine(f * bend * 1.994, n)
    pad = lp(pad, 1400) / 4 * env[:, None]
    toll = _bell(D * 0.5, n, 1.6, 2.5) * 0.5
    x = pad * 0.8 + _centre(toll + sine(D * 0.25 * bend, n) * env * 0.4)
    return reverb(x, 0.45, 2.6, seed=22, damp=3000)


# ================================================================== ambience
#
# Beds, not music: no beat, no melody, nothing that repeats before 24 s.

def _bed(d, rng, layers, seed):
    n = n_of(d + 0.5)
    x = np.zeros((n, 2))
    for fn in layers:
        x += fn(n, rng)
    return make_loop(x, 2.0, 0.5)


@sound("amb_space", 1, -30.0, loop=True, mono=False)
def amb_space(rng, v):
    """Open space from the bridge: air handlers, a far hull hum, slow light."""
    d = 26.0
    n = n_of(d + 2.5)
    t = np.arange(n) / RATE
    air = hp(lp(_noise2(pink, n, rng, 0.7), 700), 70) * 0.9 * _swell(n, rng, 0.12, 0.3)[:, None]
    hum = _centre((sine(55, n) + 0.6 * sine(110, n)) * 0.04 * (0.8 + 0.2 * np.sin(TAU * t / 13.0)))
    shimmer = _pad(n, [D * 2, D * 3], rng, 3000) * 0.03 * (0.5 + 0.5 * np.sin(TAU * t / 26.0 * 2))[:, None]
    return make_loop(air + hum + shimmer, 2.0, 0.5)


@sound("amb_tense", 1, -29.0, loop=True, mono=False)
def amb_tense(rng, v):
    """Something is out there: a low unresolved interval and a slow pulse of air."""
    d = 24.0
    n = n_of(d + 2.5)
    t = np.arange(n) / RATE
    air = hp(lp(_noise2(brown, n, rng, 0.6), 300), 45) * 0.8 * _swell(n, rng, 0.2, 0.35)[:, None]
    low = _pad(n, [D * 0.25, D * 0.25 * 1.06, D * 0.375], rng, 500) * 0.3 * (0.7 + 0.3 * np.sin(TAU * t / 8.0))[:, None]
    high = _pad(n, [D * 4 * 1.06], rng, 5000) * 0.012 * (0.5 + 0.5 * np.sin(TAU * t / 12.0))[:, None]
    return make_loop(air + low + high, 2.0, 0.5)


@sound("amb_eerie", 1, -29.0, loop=True, mono=False)
def amb_eerie(rng, v):
    """The Web and the deep nebula: far voices in the dark, threads that sing."""
    d = 28.0
    n = n_of(d + 2.5)
    t = np.arange(n) / RATE
    air = bp(_noise2(pink, n, rng, 0.9), 420 * _swell(n, rng, 0.1, 0.4), 1.2) * 0.8
    x = air
    voices = np.zeros((n, 2))
    for i in range(7):
        m = n_of(rng.uniform(4.0, 7.0))
        f = rng.choice([146.8, 174.6, 207.7, 220.0, 277.2, 311.1])
        e = np.sin(np.linspace(0, math.pi, m)) ** 2
        note = (sine(f * (1 + 0.004 * np.sin(TAU * 0.3 * np.arange(m) / RATE)), m) + 0.3 * sine(f * 2.01, m)) * e * 0.08
        at = rng.uniform(1.0, d - 7.5)
        pan = rng.uniform(-0.8, 0.8)
        voices = place(voices, stereo(note, pan), at)
    thread = _centre(modal(crackle(n, rng, 0.5, 0.002) * 4, [(1244.5, 2.5, 1.0), (1661.2, 2.0, 0.6), (2217.5, 1.5, 0.4)]) * 0.02)
    wet = reverb(voices + thread, 0.7, 3.0, seed=31, damp=3000)[:n]
    return make_loop(x + wet, 2.0, 0.5)


@sound("amb_battle", 1, -27.0, loop=True, mono=False)
def amb_battle(rng, v):
    """The far wall of a fleet action: a low rolling thunder with no single shot in it."""
    d = 22.0
    n = n_of(d + 2.5)
    roll = lp(_noise2(brown, n, rng, 0.7), 160) * 1.6 * _swell(n, rng, 0.9, 0.45)[:, None]
    mid = lp(_noise2(pink, n, rng, 0.9), 700) * 0.5 * _swell(n, rng, 0.5, 0.4)[:, None]
    thuds = np.zeros((n, 2))
    for _ in range(46):
        m = n_of(0.9)
        th = sine(ramp(m, rng.uniform(85, 150), 48), m) * env_exp(m, rng.uniform(0.08, 0.2), 0.01) * rng.uniform(0.1, 0.3)
        thuds = place(thuds, stereo(lp(th, 260), rng.uniform(-0.9, 0.9)), rng.uniform(0.8, d + 1.0))
    return make_loop(hp(roll, 60) * 0.5 + mid + thuds, 2.0, 0.5)


# ==================================================================== driver

def render(name):
    fn, variants, loud, loop, mono = SOUNDS[name]
    out = []
    for v in range(variants):
        rng = np.random.default_rng(sum(map(ord, name)) * 1013 + v * 7919 + 2)
        x = fn(rng, v)
        if mono:
            x = to_mono(x)
        elif x.ndim == 1:
            x = np.stack([x, x], axis=1)
        if not loop:
            x = dc_block(x)
            x = trim_tail(x)
            x = fade(x, 0.0008, 0.0)
        st = x if x.ndim == 2 else np.stack([x, x], axis=1)
        st = set_loudness(st, loud)
        if loop and not mono:
            # beds: weight below the meter's reach must not eat the headroom
            rms = 10 * math.log10(np.mean(st ** 2) + 1e-12)
            if rms > BED_RMS_CAP:
                st = st * 10 ** ((BED_RMS_CAP - rms) / 20)
        out.append(st[:, 0] if mono else st)
    return out


def main(argv):
    report_only = "--report" in argv
    names = [a for a in argv if not a.startswith("--")]
    os.makedirs(OUT, exist_ok=True)
    print(f"{'name':18} {'var':>3} {'ch':>2} {'len s':>6} {'peak dB':>8} {'loud dB':>8}")
    for name in SOUNDS:
        if names and not any(name.startswith(p) for p in names):
            continue
        for i, x in enumerate(render(name), 1):
            st = x if x.ndim == 2 else np.stack([x, x], axis=1)
            pk = 20 * math.log10(np.abs(x).max() + 1e-12)
            print(f"{name:18} {i:3d} {x.ndim:2d} {len(x) / RATE:6.2f} {pk:8.1f} {loudness(st):8.1f}", flush=True)
            if not report_only:
                g1.write_ogg(os.path.join(OUT, f"{name}_{i:02d}.ogg"), x)


if __name__ == "__main__":
    main(sys.argv[1:])
