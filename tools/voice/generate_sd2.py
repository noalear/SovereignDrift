"""Sovereign Drift II -- voice-line generator.

Speaks every line of the SD2 campaign (missions, narrator storyboards,
fleet command status calls, unit barks) with Kokoro-82M and writes
assets/voice/sd2/<id>.ogg (48 kHz mono Ogg Vorbis, loudness-matched).
It shares the model set-up, loudness chain and limiter with
tools/voice/generate.py and adds the SD2 cast's effect chains.

    ~/tts/bin/python tools/voice/generate_sd2.py              # every line
    ~/tts/bin/python tools/voice/generate_sd2.py m03_ anim_   # ids starting so
    ~/tts/bin/python tools/voice/generate_sd2.py --missing    # only lines with no file yet
    ~/tts/bin/python tools/voice/generate_sd2.py --stale      # lines whose text or voice changed
    ~/tts/bin/python tools/voice/generate_sd2.py --jobs 3     # split over 3 processes
    ~/tts/bin/python tools/voice/generate_sd2.py --report     # lengths and levels only
    ~/tts/bin/python tools/voice/generate_sd2.py --sample ashka "Text"   # try a speaker

Lines come from the game through tools/voice/export_sd2_lines.gd
(GODOT=path to the Godot binary, default "godot"), so SD2Lines, SD2Barks
and the mission scripts stay the one source.  A manifest
(assets/voice/sd2/manifest.json: id -> text, speaker, seconds) lets the
game size subtitles and lets --stale find lines that need a new take.
After rendering, run `godot --headless --path . --import`.
"""
import hashlib
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate as base  # noqa: E402

ROOT = base.ROOT
RATE = base.RATE
OUT = os.path.join(ROOT, "assets", "voice", "sd2")
MANIFEST = os.path.join(OUT, "manifest.json")


def read_lines():
    out = os.path.join(tempfile.gettempdir(), "sd2_voice_lines.json")
    subprocess.run([base.GODOT, "--headless", "--path", ROOT, "-s", "tools/voice/export_sd2_lines.gd", "--", out],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    with open(out, encoding="utf-8") as f:
        return json.load(f)


def _bp(x, lo, hi, order=4):
    return signal.sosfilt(signal.butter(order, [lo, hi], "bandpass", fs=RATE, output="sos"), x)


def _sat(x, amount):
    return np.tanh(x * amount) / np.tanh(amount)


def _room(x, seconds, wet, seed=7, lo=300.0, hi=6000.0):
    """A small dark room: the line convolved with decaying filtered noise."""
    rng = np.random.default_rng(seed)
    n = int(seconds * RATE)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (seconds * RATE / 6.0))
    ir = _bp(ir, lo, hi, 2)
    ir[: int(0.012 * RATE)] = 0.0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    out = np.zeros(len(x) + n)
    out[: len(x)] = x
    tail = signal.fftconvolve(x, ir)[: len(out)]
    out[: len(tail)] += tail * wet
    return out


def fx_chain(x, sr, fx):
    """The SD2 cast's sounds.  Words stay clear in every one of them."""
    x = signal.sosfilt(signal.butter(2, 90.0, "highpass", fs=sr, output="sos"), x)
    if fx == "command":
        # Fleet Command: close, clean, a little presence, the faintest room
        b, a = base._peaking(3200.0, 1.8, 0.9, sr)
        x = signal.lfilter(b, a, x)
        x = _room(x, 0.35, 0.05, seed=3)
    elif fx == "intercom":
        # the yards calling the bridge: a small speaker in a big noisy place
        x = _bp(x, 220.0, 4800.0)
        x = _sat(x, 1.6)
        x = _room(x, 0.5, 0.08, seed=5, lo=400.0, hi=3000.0)
    elif fx == "radio":
        x = _bp(x, 320.0, 3400.0)
        x = _sat(x, 2.2)
    elif fx == "skethra":
        # a Skethra over comms: lower and heavier, a growl of grit
        x = base.pitch_shift(x, sr, -3.0)
        x = _bp(x, 180.0, 3800.0)
        x = _sat(x, 3.2)
    elif fx == "loom":
        # the Loom Mother: low, doubled an octave down, in a vast chamber
        main = base.pitch_shift(x, sr, -2.5)
        under = base.pitch_shift(x, sr, -14.5)
        n = min(len(main), len(under))
        x = main[:n] * 0.85 + under[:n] * 0.3
        t = np.arange(n) / sr
        x *= 1.0 + 0.1 * np.sin(2 * np.pi * 47.0 * t)       # a faint chitinous flutter
        x = _bp(x, 140.0, 5200.0)
        x = _sat(x, 2.0)
        x = _room(x, 1.1, 0.14, seed=11, lo=200.0, hi=3500.0)
    elif fx in ("ephyri", "ephyri_young"):
        # an Ephyri: a doubled voice a few cents apart, a water shimmer;
        # the reborn Tenn is the same voice, smaller
        if fx == "ephyri_young":
            x = base.pitch_shift(x, sr, 2.4)
        y = base.pitch_shift(x, sr, 0.14)
        n = min(len(x), len(y))
        x = x[:n] * 0.75 + np.roll(y[:n], int(0.012 * sr)) * 0.45
        x = _bp(x, 250.0, 6500.0)
        x = _room(x, 0.8, 0.1, seed=13, lo=800.0, hi=7000.0)
    elif fx == "narrator":
        # the chronicle: warm and close, a quiet hall behind it
        b, a = base._peaking(180.0, 1.5, 0.7, sr)
        x = signal.lfilter(b, a, x)
        b, a = base._peaking(3000.0, 1.2, 0.9, sr)
        x = signal.lfilter(b, a, x)
        x = _room(x, 1.3, 0.07, seed=17)
    else:
        b, a = base._peaking(3200.0, 1.5, 0.9, sr)
        x = signal.lfilter(b, a, x)
    return x


def render(k, text, spk, say=None):
    lang = spk.get("lang", "en-us")
    ph = base.say_names(k, text, lang, say or {})
    audio, sr = k.create(ph if ph else text, voice=spk["voice"], speed=float(spk.get("speed", 1.0)), lang=lang,
                         is_phonemes=bool(ph))
    x = np.asarray(audio, dtype=np.float64)
    x = signal.resample_poly(x, RATE, sr)
    x = base.trim(x, RATE)
    x = fx_chain(x, RATE, spk.get("fx", "clean"))
    x = base.trim(x, RATE, floor=0.0015, pad=0.05)
    x *= 10 ** ((base.TARGET_LUFS - 3.0 - base.loudness(x, RATE)) / 20)
    x = base.compress(x, RATE)
    for _ in range(3):
        x *= 10 ** ((base.TARGET_LUFS - base.loudness(x, RATE)) / 20)
        x = base.limit(x, RATE)
    return x


def write_ogg(x, path, quality):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
        wav = t.name
    sf.write(wav, x.astype(np.float32), RATE, subtype="FLOAT")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
    os.unlink(wav)


def key_of(line, spk):
    return hashlib.sha1(json.dumps([line["text"], spk["voice"], spk["speed"], spk["fx"]]).encode()).hexdigest()[:12]


def load_manifest():
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            return json.load(f)
    return {}


def tutorial(data, argv):
    """The interface's tutorial (src3d/ui/Tutorial.gd, const LINES), in
    Fleet Command's voice, to assets/sd2/voice/tutorial/<id>.ogg."""
    import re
    with open(os.path.join(ROOT, "src3d", "ui", "Tutorial.gd"), encoding="utf-8") as f:
        src = f.read()
    block = src[src.index("const LINES := {"):]
    block = block[:block.index("\n}")]
    lines = re.findall(r'"([a-z0-9_]+)":\s*"((?:[^"\\]|\\.)*)"', block)
    out_dir = os.path.join(ROOT, "assets", "sd2", "voice", "tutorial")
    spk = data["speakers"]["hale"]
    k = base.kokoro()
    for lid, text in lines:
        text = text.replace('\\"', '"')
        path = os.path.join(out_dir, lid + ".ogg")
        if "--missing" in argv and os.path.exists(path):
            continue
        x = render(k, text, spk, data.get("say", {}))
        write_ogg(x, path, 5)
        y, sr = sf.read(path)
        print("%-12s %5.1f s  %6.1f LUFS  %s" % (lid, len(y) / sr, base.loudness(y, sr), text), flush=True)
    print("tutorial: %d lines" % len(lines))


def main(argv):
    data = read_lines()
    speakers = data["speakers"]
    say = data.get("say", {})
    if "--tutorial" in argv:
        tutorial(data, argv)
        return
    if "--sample" in argv:
        i = argv.index("--sample")
        spk, text = argv[i + 1], argv[i + 2]
        x = render(base.kokoro(), text, speakers.get(spk, {"voice": spk}), say)
        out = os.path.join(tempfile.gettempdir(), "sd2_voice_sample_%s.wav" % spk)
        sf.write(out, x.astype(np.float32), RATE)
        print(out, "%.1f s" % (len(x) / RATE))
        return
    jobs = 1
    part = None
    picks = []
    skip = False
    for i, a in enumerate(argv):
        if skip:
            skip = False
            continue
        if a == "--jobs":
            jobs = int(argv[i + 1]); skip = True
        elif a == "--part":
            part = [int(v) for v in argv[i + 1].split("/")]; skip = True
        elif not a.startswith("--"):
            picks.append(a)
    report_only = "--report" in argv
    manifest = load_manifest()
    todo = []
    for line in data["lines"]:
        if picks and not any(line["id"].startswith(p) for p in picks):
            continue
        path = os.path.join(OUT, line["id"] + ".ogg")
        spk = speakers[line["speaker"]]
        if "--missing" in argv and os.path.exists(path):
            continue
        if "--stale" in argv and os.path.exists(path) and manifest.get(line["id"], {}).get("key") == key_of(line, spk):
            continue
        todo.append(line)
    if jobs > 1 and not report_only:
        procs = [subprocess.Popen([sys.executable, os.path.abspath(__file__)] + [a for a in argv if a not in ("--jobs", str(jobs))] + ["--part", "%d/%d" % (j, jobs)]) for j in range(jobs)]
        code = max(p.wait() for p in procs)
        merge_manifest(data, speakers)
        sys.exit(code)
    if part:
        todo = [l for i, l in enumerate(todo) if i % part[1] == part[0]]
    k = None if report_only else base.kokoro()
    for line in todo:
        path = os.path.join(OUT, line["id"] + ".ogg")
        spk = speakers[line["speaker"]]
        if not report_only:
            x = render(k, line["text"], spk, say)
            long = line["speaker"] in ("narrator", "hale", "ashka", "tenn", "tenn_young")
            write_ogg(x, path, 5 if long else 4)
        if os.path.exists(path):
            x, sr = sf.read(path)
            words = len(line["text"].split())
            print("%-26s %5.1f s  %4.1f words/s  %6.1f LUFS  peak %5.1f dB" % (
                line["id"], len(x) / sr, words / (len(x) / sr), base.loudness(x, sr), 20 * np.log10(np.max(np.abs(x)) + 1e-9)), flush=True)
        else:
            print("%-26s missing" % line["id"])
    if not part and not report_only:
        merge_manifest(data, speakers)


def merge_manifest(data, speakers):
    """id -> {text, speaker, seconds, key} for every line that has a file."""
    out = {}
    for line in data["lines"]:
        path = os.path.join(OUT, line["id"] + ".ogg")
        if os.path.exists(path):
            info = sf.info(path)
            out[line["id"]] = {"speaker": line["speaker"], "text": line["text"], "seconds": round(info.frames / info.samplerate, 2),
                               "key": key_of(line, speakers[line["speaker"]])}
    os.makedirs(OUT, exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, sort_keys=True)
    print("manifest: %d of %d lines have a clip" % (len(out), len(data["lines"])))


if __name__ == "__main__":
    main(sys.argv[1:])
