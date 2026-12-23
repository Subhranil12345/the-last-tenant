"""His heart, from ElevenLabs text-to-sound (owner, 23 Dec 2026: "the heart beat
sounds can be made better", "use elevenlabs whenever we need sounds").

    python tools/audio/gen_heart.py            every beat into the game
    python tools/audio/gen_heart.py --check    offline: they are there, land at once,
                                               and can be heard on small speakers

It was one take played faster the more afraid he was, which made it higher too: a
tapping, not a heart. This cuts the takes into beats, and the game starts each one
itself (levels/part1/matsubara/fear_audio.gd): the pace is the game's, the pitch
stays a chest's. A heart that races does not only beat oftener, its two sounds come
closer together, so there are three sets, each its own gap from the first to the
second (PACES).

A take is paid for once: kept in art_source/audio/heart/, its name carrying a hash
of what was asked. Writes assets/audio/sfx/heart/heart_<pace>_<n>.wav and their
entries in assets/audio/sfx/sfx_manifest.json.
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_steps import MANIFEST, MODEL, RATE, envelope, high_pass, low_pass, read, write  # noqa: E402
from gen_voices import FREE_TIERS, ROOT, client, plan  # noqa: E402

OUT = ROOT / "assets" / "audio" / "sfx" / "heart"
TAKES = ROOT / "art_source" / "audio" / "heart"
SOURCE = "tools/audio/gen_heart.py"
PROMPT = ("A frightened human heart heard from inside the chest. Each beat is a heavy double thump: a deep round boom, "
          "then a shorter tighter thud. A long silent gap between one beat and the next. Very close, warm, full low end. "
          "No hiss, no music, no breathing, no other sound.")
SECONDS = 8.0
TAKE_COUNT = 3
# pace: seconds from its first sound to its second, how long each rings.
PACES = {"slow": (0.30, 0.30), "quick": (0.235, 0.22), "racing": (0.175, 0.165)}
WANT = 3
SECOND = 0.62           # the second sound against the first
DRIVE = 1.9             # rounds the thump over, which gives a low sound its overtones
PEAK = 0.92


def take_files() -> list[pathlib.Path]:
    out = []
    for n in range(1, TAKE_COUNT + 1):
        ask = json.dumps([MODEL, PROMPT, SECONDS, n])
        out.append(TAKES / f"heart_{n}_{hashlib.sha1(ask.encode()).hexdigest()[:8]}.wav")
    return out


def thumps(x: np.ndarray) -> list[tuple[int, float]]:
    """(where, how loud) of every thump, in order."""
    env = envelope(x, 25.0)
    found = []
    taken = np.zeros(len(x), bool)
    for i in np.argsort(env)[::-1]:
        if env[i] < env.max() * 0.12:
            break
        if taken[i]:
            continue
        found.append((int(i), float(env[i])))
        taken[max(0, i - int(0.13 * RATE)):i + int(0.13 * RATE)] = True
    return sorted(found)


def thump(x: np.ndarray, peak: int, rings: float) -> np.ndarray:
    """One thump on its own, from its start, `rings` seconds long, at one loudness."""
    env = envelope(x, 6.0)
    a = peak
    first = max(0, peak - int(0.09 * RATE))
    while a > first and env[a] > env[peak] * 0.12:
        a -= 1
    s = x[a:a + int(rings * RATE)].copy()
    s = np.pad(s, (0, int(rings * RATE) - len(s)))
    fade_in = int(0.004 * RATE)
    s[:fade_in] *= np.linspace(0, 1, fade_in)
    s *= np.cos(np.linspace(0, np.pi / 2, len(s))) ** 1.5
    return s / np.abs(s).max()


def beats() -> dict[str, list[np.ndarray]]:
    """The best whole beats (a loud thump, then a quieter one soon after) of all takes."""
    whole = []
    for path in take_files():
        x = high_pass(low_pass(read(path), 1400.0), 32.0)
        hits = thumps(x)
        quiet = np.percentile(envelope(x, 25.0), 20) + 1e-6
        for (i, a), (j, b) in zip(hits, hits[1:]):
            gap = (j - i) / RATE
            if 0.14 < gap < 0.5 and b < a * 1.05:
                whole.append((a / quiet, x, i, j))
    whole.sort(key=lambda w: -w[0])
    assert len(whole) >= WANT, f"only {len(whole)} whole beats in the takes"
    out = {}
    for pace, (gap, rings) in PACES.items():
        out[pace] = []
        for _, x, i, j in whole[:WANT]:
            first, second = thump(x, i, rings), thump(x, j, rings * 0.8)
            beat = np.zeros(int((gap + rings) * RATE))
            beat[:len(first)] += first
            at = int(gap * RATE)
            beat[at:at + len(second)] += second * SECOND
            beat = np.tanh(beat * DRIVE) / np.tanh(DRIVE)
            out[pace].append(beat / np.abs(beat).max() * PEAK)
    return out


def generate() -> None:
    missing = [p for p in take_files() if not p.exists()]
    if missing:
        el = client()
        p = plan(el)
        if p["tier"] in FREE_TIERS:
            sys.exit("This account is on the free plan: its audio can't be used in a commercial game. Nothing made.")
        for path in missing:
            audio = el.text_to_sound_effects.convert(text=PROMPT, duration_seconds=SECONDS, loop=False,
                                                     prompt_influence=0.6, model_id=MODEL, output_format="wav_44100")
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"".join(audio))
            print(f"  {path.relative_to(ROOT).as_posix()}")
        print(f"  {plan(el)['used'] - p['used']} credits spent")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    today = datetime.date.today().isoformat()
    for pace, made in beats().items():
        for n, s in enumerate(made, 1):
            file = f"heart_{pace}_{n}.wav"
            write(OUT / file, s)
            date = manifest.get(f"heart/{file}", {}).get("date", today)
            manifest[f"heart/{file}"] = {
                "prompt": PROMPT, "duration": round(len(s) / RATE, 3), "loop": False, "made_by": SOURCE, "model": MODEL,
                "source": ", ".join(p.name for p in take_files()), "path": f"res://assets/audio/sfx/heart/{file}",
                "plan": "starter", "date": date, "use": "his heart, a beat at a time (levels/part1/matsubara/fear_audio.gd)"}
        print(f"  {pace}: {len(made)} beats, " + ", ".join(f"{len(s) / RATE:.2f}" for s in made))
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")


def share(x: np.ndarray, lo: float, hi: float) -> float:
    """How much of its energy lies between two frequencies."""
    s = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return float(s[(f >= lo) & (f < hi)].sum() / s.sum())


def check() -> int:
    fails = 0

    def report(ok: bool, desc: str, details: str = "") -> None:
        nonlocal fails
        fails += 0 if ok else 1
        print(f"  {'ok  ' if ok else 'FAIL'}  {desc}" + (f"\n        {details}" if details and not ok else ""))

    print("[His heart]")
    files = [OUT / f"heart_{pace}_{n}.wav" for pace in PACES for n in range(1, WANT + 1)]
    missing = [f.name for f in files if not f.exists() or not f.with_name(f.name + ".import").exists()]
    report(not missing, f"every beat is there, imported ({len(files)})", ", ".join(missing))
    late, thin, double = [], [], []
    for f in files:
        if f.name in missing:
            continue
        x = read(f)
        env = envelope(x, 20.0)
        gap = PACES[f.name.split("_")[1]][0]
        if np.argmax(env > env.max() * 0.3) / RATE > 0.05:
            late.append(f.name)
        if share(x, 80, 400) < 0.12 or share(x, 30, 400) < 0.85:
            thin.append(f"{f.name} {share(x, 80, 400):.2f} {share(x, 30, 400):.2f}")
        near = env[int((gap - 0.02) * RATE):int((gap + 0.09) * RATE)].max()
        dip = env[int(gap * 0.6 * RATE):int(gap * RATE)].min()
        if near < dip * 1.25:
            double.append(f"{f.name} {near / dip:.2f}")
    report(not late, "each lands as its file starts", ", ".join(late))
    report(not thin, "deep, with enough above 80 Hz for a small speaker", ", ".join(thin))
    report(not double, "each is two sounds, not one", ", ".join(double))
    print(("PASS" if fails == 0 else "FAIL") + f" - {fails} failure(s)")
    return fails


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    if ap.parse_args().check:
        sys.exit(check())
    generate()
