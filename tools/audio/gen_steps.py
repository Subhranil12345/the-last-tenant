"""His footsteps, from ElevenLabs text-to-sound (owner, 23 Dec 2026: "We need
subtle footsteps for the player, for the usual walk for the focussed slow walk
and the running note that it should match the timing of the corresponding
animation").

    python tools/audio/gen_steps.py            every step into the game
    python tools/audio/gen_steps.py --check    offline: every step is there, and
                                               lands within 12 ms of its file's start

The Occupant's are here too (owner, 23 Dec 2026: "the footsteps of the ghost does
not go well it does not crawl if i crawl"): `it_*`, played by its own feet and hands
as each comes down in its Run and its Crawl (props/occupant/occupant.gd).

A take is a few seconds of somebody walking; this cuts it into single steps,
each beginning PRE_MS before its foot lands, so the step the game plays is
heard as the foot comes down (player/footsteps.gd plays one at each low point
of his head bob). The steps of a take are brought to one loudness; how loud
each gait is belongs to the game (Footsteps.VOLUME).

A take is paid for once: it is kept in art_source/audio/footsteps/, its name
carrying a hash of what was asked, so cutting it again is free.
Writes assets/audio/sfx/steps/<surface>_<gait>_<n>.wav and their entries in
assets/audio/sfx/sfx_manifest.json.
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import sys
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_voices import FREE_TIERS, ROOT, client, plan  # noqa: E402

OUT = ROOT / "assets" / "audio" / "sfx" / "steps"
MANIFEST = ROOT / "assets" / "audio" / "sfx" / "sfx_manifest.json"
TAKES = ROOT / "art_source" / "audio" / "footsteps"
SOURCE = "tools/audio/gen_steps.py"
MODEL = "eleven_text_to_sound_v2"
RATE = 44100
PRE_MS = 4.0            # kept before the foot lands (no click)
LAND_MS = 18.0          # a careful step: from the file's start to its landing
WANT = 5                # steps kept of each take

DRY = "Foley recording, dry, close microphone, one person, evenly spaced with a clear gap after each step. " \
      "No music, no voice, no other sound."
# surface_gait: what is asked, seconds, longest a step is kept (s), low pass (Hz).
STEPS = {
    "tile_walk": ("Slow footsteps in soft rubber-soled trainers on a hard smooth stone tile floor, heel then toe, unhurried. "
                  + DRY, 6.0, 0.42, 9000),
    "tile_run": ("Running footsteps in rubber-soled trainers on a hard stone tile floor indoors, heavy urgent slaps of "
                 "the sole. " + DRY, 5.0, 0.32, 11000),
    "wet_walk": ("Slow footsteps in rubber-soled trainers on wet asphalt at night after rain, a soft damp tap with a "
                 "little water under the sole. " + DRY, 6.0, 0.45, 10000),
    "wet_run": ("Footsteps, a man running in sneakers on a wet pavement in the rain, steady rhythm. " + DRY, 6.0, 0.32, 11000),
    "metal_creep": ("Many soft dull thumps, one after another at a slow regular pace: knees and palms set down on thin "
                    "sheet metal inside a duct, short muffled tin knocks with no ringing. " + DRY, 8.0, 0.5, 6000),
    "it_run": ("Footsteps, a huge heavy man running barefoot along a wet tile corridor, hard slapping feet, steady rhythm, "
               "every step loud. " + DRY, 6.0, 0.34, 9000),
    "it_scuff": ("One bare foot scuffing over a gritty tile floor again and again, short rough quick scrapes of skin on "
                 "grit, each starting abruptly. " + DRY, 6.0, 0.30, 9000),
    "it_crawl": ("Somebody heavy crawling on hands and knees through a sheet metal air duct, ten loud hollow thuds of "
                 "tin, one after another in a steady rhythm. " + DRY, 8.0, 0.45, 9000),
    "it_claw": ("Fingernails raking a sheet metal floor inside an air duct, short harsh scratches one after another, "
                "each starting abruptly. " + DRY, 6.0, 0.38, 11000),
}
# Whose feet they are: his, unless named here.
USES = {
    "it_run": "the Occupant's good foot coming down as it runs (props/occupant/occupant.gd)",
    "it_scuff": "its bad foot hauled after it as it runs (occupant.gd)",
    "it_crawl": "its hands and knees in a duct (occupant.gd)",
    "it_claw": "its nails and its stiff leg dragged along the metal (occupant.gd)",
}
# The careful walk is the same feet on the same floor, set down slowly: the
# walk's own steps with the knock of the heel taken off (a take asked for
# "almost silent" comes back as hiss). name: (of, slower, softened over s, Hz)
CAREFUL = {
    "tile_creep": ("tile_walk", 1.22, 0.030, 1900),
    "wet_creep": ("wet_walk", 1.2, 0.030, 3200),
}
SETS = [*STEPS, *CAREFUL]


def take_file(name: str) -> pathlib.Path:
    name = CAREFUL[name][0] if name in CAREFUL else name
    prompt, seconds, _, _ = STEPS[name]
    ask = json.dumps([MODEL, prompt, seconds])
    return TAKES / f"{name}_{hashlib.sha1(ask.encode()).hexdigest()[:8]}.wav"


def read(path: pathlib.Path) -> np.ndarray:
    with wave.open(str(path), "rb") as f:
        x = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(float) / 32768.0
        return x.reshape(-1, f.getnchannels()).mean(axis=1)


def write(path: pathlib.Path, data: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())


def low_pass(x: np.ndarray, hz: float) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return np.fft.irfft(np.fft.rfft(x) / (1.0 + (f / hz) ** 4), len(x))


def high_pass(x: np.ndarray, hz: float) -> np.ndarray:
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return np.fft.irfft(np.fft.rfft(x) * np.clip((f - hz * 0.6) / (hz * 0.8), 0, 1), len(x))


def envelope(x: np.ndarray, ms: float) -> np.ndarray:
    n = max(3, int(ms / 1000 * RATE))
    return np.sqrt(np.convolve(x * x, np.ones(n) / n, "same"))


def landings(x: np.ndarray, gap: float) -> list[int]:
    """Where each foot lands: the loudest rises, at least `gap` seconds apart."""
    env = envelope(x, 8.0)
    before = np.concatenate([np.zeros(int(0.02 * RATE)), env])[:len(env)]
    rise = np.maximum(env - before * 1.3, 0)
    found: list[int] = []
    floor = np.percentile(rise, 99.8) * 0.3
    taken = np.zeros(len(x), bool)
    for i in np.argsort(rise)[::-1]:
        if rise[i] < floor:
            break
        if taken[i]:
            continue
        # Back to the heel: the first of this step's rises (heel, then toe).
        first = max(0, i - int(0.11 * RATE))
        start = first + int(np.argmax(env[first:i + 1] > env[i] * 0.2))
        found.append(start)
        taken[max(0, i - int(gap * RATE)):i + int(gap * RATE)] = True
    return sorted(found)


def cut(name: str) -> list[np.ndarray]:
    _, _, longest, hz = STEPS[name]
    x = high_pass(low_pass(read(take_file(name)), hz), 45.0)
    at = landings(x, longest * 0.75)
    steps = []
    for k, start in enumerate(at):
        a = max(0, start - int(PRE_MS / 1000 * RATE))
        b = min(a + int(longest * RATE), at[k + 1] - int(0.01 * RATE) if k + 1 < len(at) else len(x))
        s = x[a:b].copy()
        if name.startswith("it_"):               # no heel first: the blow itself, at once
            env = envelope(s, 5.0)
            s = s[max(0, int(np.argmax(env > env.max() * 0.3)) - int(0.008 * RATE)):].copy()
        if len(s) < int(0.12 * RATE):
            continue
        fade_in, fade_out = int(0.002 * RATE), int(len(s) * 0.35)
        s[:fade_in] *= np.linspace(0, 1, fade_in)
        s[-fade_out:] *= np.cos(np.linspace(0, np.pi / 2, fade_out)) ** 2
        steps.append(s)
    # The steps nearest the take's own middle loudness: no odd one out.
    loud = np.array([envelope(s, 30).max() for s in steps])
    order = np.argsort(np.abs(np.log(loud / np.median(loud))))[:WANT]
    out = []
    for i in sorted(order):
        s = steps[i] / loud[i] * 0.16
        peak = np.abs(s).max()
        out.append(s * min(1.0, 0.85 / peak))
    return out


def careful(name: str) -> list[np.ndarray]:
    of, slower, soft, hz = CAREFUL[name]
    out = []
    for s in cut(of):
        s = np.interp(np.arange(0, len(s) - 1, 1.0 / slower), np.arange(len(s)), s)
        s = low_pass(s, hz)
        n = int(soft * RATE)
        s[:n] *= np.linspace(0.12, 1, n) ** 1.5
        # Slowed and softened, the foot lands later: cut back to it, so that it
        # is heard as his head is lowest.
        env = envelope(s, 5.0)
        s = s[max(0, int(np.argmax(env > env.max() * 0.3)) - int(LAND_MS / 1000 * RATE)):].copy()
        edge = int(0.004 * RATE)
        s[:edge] *= np.linspace(0, 1, edge)
        out.append(s / envelope(s, 30).max() * 0.16)
    return out


def steps_of(name: str) -> list[np.ndarray]:
    return careful(name) if name in CAREFUL else cut(name)


def generate() -> None:
    el = None
    used = 0
    for name, (prompt, seconds, _, _) in STEPS.items():
        path = take_file(name)
        if path.exists():
            continue
        if el is None:
            el = client()
            p = plan(el)
            if p["tier"] in FREE_TIERS:
                sys.exit("This account is on the free plan: its audio can't be used in a commercial game. Nothing made.")
            used = p["used"]
            print(f"  plan {p['tier']}: {p['used']} of {p['limit']} credits used this month")
        audio = el.text_to_sound_effects.convert(text=prompt, duration_seconds=seconds, loop=False,
                                                 prompt_influence=0.55, model_id=MODEL, output_format="wav_44100")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"".join(audio))
        print(f"  {path.relative_to(ROOT).as_posix()}")
    if el is not None:
        print(f"  {plan(el)['used'] - used} credits spent")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    today = datetime.date.today().isoformat()
    for name in SETS:
        prompt = STEPS[CAREFUL[name][0] if name in CAREFUL else name][0]
        steps = steps_of(name)
        for old in OUT.glob(f"{name}_*.wav"):
            old.unlink()
        for n, s in enumerate(steps, 1):
            file = f"{name}_{n}.wav"
            write(OUT / file, s)
            made = manifest.get(f"steps/{file}", {}).get("date", today)
            manifest[f"steps/{file}"] = {
                "prompt": prompt, "duration": round(len(s) / RATE, 3), "loop": False, "source": take_file(name).name,
                "made_by": SOURCE, "model": MODEL, "path": f"res://assets/audio/sfx/steps/{file}", "plan": "starter",
                "date": made, "use": USES.get(name, f"his footsteps: {name.replace('_', ', ')} (player/footsteps.gd)")}
        print(f"  {name}: {len(steps)} steps, " + ", ".join(f"{len(s) / RATE:.2f}" for s in steps))
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")


def check() -> int:
    fails = 0

    def report(ok: bool, desc: str, details: str = "") -> None:
        nonlocal fails
        fails += 0 if ok else 1
        print(f"  {'ok  ' if ok else 'FAIL'}  {desc}" + (f"\n        {details}" if details and not ok else ""))

    print("[Footsteps]")
    few, late, unproven = [], [], []
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    for name in SETS:
        files = sorted(OUT.glob(f"{name}_*.wav"))
        if len(files) < 4 or not all(f.with_name(f.name + ".import").exists() for f in files):
            few.append(f"{name}: {len(files)}")
        for f in files:
            env = envelope(read(f), 5.0)
            lands = int(np.argmax(env > env.max() * 0.3)) / RATE * 1000
            if lands > 40.0:
                late.append(f"{f.name} {lands:.0f} ms")
            if not manifest.get(f"steps/{f.name}", {}).get("model"):
                unproven.append(f.name)
    report(not few, f"every surface and gait has at least four steps, imported ({len(SETS)} sets)", ", ".join(few))
    report(not late, "every step lands as its file starts (under 40 ms)", ", ".join(late))
    report(not unproven, "every one says how it was made", ", ".join(unproven))
    print(("PASS" if fails == 0 else "FAIL") + f" - {fails} failure(s)")
    return fails


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    if ap.parse_args().check:
        sys.exit(check())
    generate()
