"""Synthesize the placeholder sounds of the Japanese conversion's M2 scares.

    python tools/audio/gen_m2_sfx.py

[PLACEHOLDERS: local procedural synthesis, like gen_lift_sfx.py. The plan's
asset list (P0 audio) wants real takes for the lift chime and doors, the
intercom and the auto-lock buzzer: proposed for the owner's choice, never
bought without asking.]

  water_drip.wav        one drop into a shallow puddle (103's kitchen, S3)
  water_trickle.wav     a thin trickle along a floor and up a pipe (203, S4)
  slide_door.wav        a paper door (fusuma) running in its wooden track
  slide_bang.wav        its stile hitting the jamb or the stop, hard
  lift_chime.wav        the lift's arrival chime, two soft tones (S2)
  intercom_buzz.wav     the gate intercom's call light blinking, a dead buzz (S1)
  bicycle_crash.wav     a parked bicycle going over: the stand, the frame,
                        the bell, the wheel ticking round (S1)
"""
import json
import math
import pathlib
import random
import struct
import wave

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx"
MANIFEST = OUT / "sfx_manifest.json"
RATE = 44100
DATE = "2026-12-18"


def clamp(v):
    return max(-1.0, min(1.0, v))


def drip(t, rng):
    # A bright pluck that falls in pitch (the bubble), a short splash under it.
    pitch = 1150.0 * math.exp(-t * 9.0) + 700.0
    plink = 0.55 * math.sin(2.0 * math.pi * pitch * t) * math.exp(-t * 38.0)
    splash = 0.12 * rng.uniform(-1.0, 1.0) * math.exp(-t * 90.0)
    tail = 0.04 * math.sin(2.0 * math.pi * 520.0 * t) * math.exp(-t * 14.0)
    return plink + splash + tail


def trickle(t, rng, state):
    # Filtered noise with many tiny bubbles.
    state["lp"] += 0.18 * (rng.uniform(-1.0, 1.0) - state["lp"])
    if rng.random() < 0.0022:
        state["bubbles"].append((t, rng.uniform(600.0, 1900.0)))
    b = 0.0
    for start, f in state["bubbles"]:
        age = t - start
        if age < 0.06:
            b += 0.22 * math.sin(2.0 * math.pi * (f + 3000.0 * age) * age) * math.exp(-age * 70.0)
    state["bubbles"] = [x for x in state["bubbles"] if t - x[0] < 0.06]
    return 0.35 * state["lp"] + b


def slide(t, rng, state, duration):
    # Wood on wood: a low rumble with grain (clicks) that rises and falls.
    env = math.sin(math.pi * min(t / duration, 1.0)) ** 0.6
    state["lp"] += 0.05 * (rng.uniform(-1.0, 1.0) - state["lp"])
    grain = 0.0
    if rng.random() < 0.012:
        state["clicks"].append(t)
    for c in state["clicks"]:
        age = t - c
        if age < 0.01:
            grain += 0.25 * rng.uniform(-1.0, 1.0) * math.exp(-age * 600.0)
    state["clicks"] = [c for c in state["clicks"] if t - c < 0.01]
    body = 0.08 * math.sin(2.0 * math.pi * (95.0 + 20.0 * math.sin(3.0 * t)) * t)
    return env * (0.9 * state["lp"] + grain + body)


def bang(t, rng):
    # A wooden knock with a short rattle of the panel in its track after it.
    knock = 0.8 * math.sin(2.0 * math.pi * 140.0 * t) * math.exp(-t * 28.0)
    crack = 0.5 * rng.uniform(-1.0, 1.0) * math.exp(-t * 160.0)
    rattle = 0.0
    for k, at in enumerate((0.09, 0.15, 0.2)):
        age = t - at
        if age >= 0.0:
            rattle += (0.18 / (k + 1)) * math.sin(2.0 * math.pi * 260.0 * age) * math.exp(-age * 60.0)
    return knock + crack + rattle


def chime(t, rng):
    # Two soft tones, high then lower (the old lift's arrival), a little detuned.
    out = 0.0
    for start, f in ((0.0, 880.0), (0.42, 698.5)):
        age = t - start
        if age >= 0.0:
            env = math.exp(-age * 2.6) * min(age / 0.008, 1.0)
            out += 0.32 * env * (math.sin(2.0 * math.pi * f * age) + 0.3 * math.sin(2.0 * math.pi * f * 2.01 * age))
    return out


def buzz(t, rng):
    # A dead intercom: a mains buzz under a relay click, cut short.
    on = 1.0 if 0.03 < t < 0.55 else 0.0
    hum = 0.0
    for h in range(1, 9, 2):
        hum += math.sin(2.0 * math.pi * 100.0 * h * t) / h
    click = 0.0
    for at in (0.03, 0.55):
        age = t - at
        if age >= 0.0:
            click += 0.4 * rng.uniform(-1.0, 1.0) * math.exp(-age * 400.0)
    return 0.22 * on * hum + click


def crash(t, rng):
    # The stand kicking free, the frame hitting the ground, the bell, then the
    # front wheel ticking round as it slows.
    out = 0.0
    for at, amp, f, decay in ((0.0, 0.25, 900.0, 60.0), (0.28, 0.9, 210.0, 18.0), (0.31, 0.6, 520.0, 22.0),
                              (0.36, 0.35, 1300.0, 30.0), (0.52, 0.3, 330.0, 25.0)):
        age = t - at
        if age >= 0.0:
            out += amp * (0.6 * rng.uniform(-1.0, 1.0) + math.sin(2.0 * math.pi * f * age)) * math.exp(-age * decay)
    bell_age = t - 0.33
    if bell_age >= 0.0:
        out += 0.22 * (math.sin(2.0 * math.pi * 2900.0 * bell_age) + 0.5 * math.sin(2.0 * math.pi * 4170.0 * bell_age)) \
            * math.exp(-bell_age * 4.5)
    # The ticks: faster, then slower.
    tick_at = 0.7
    gap = 0.07
    while tick_at < 2.6:
        age = t - tick_at
        if 0.0 <= age < 0.01:
            out += 0.12 * rng.uniform(-1.0, 1.0)
        tick_at += gap
        gap *= 1.12
    return out


def render(fn, duration, seed, loop=False, fade=0.004):
    rng = random.Random(seed)
    state = {"lp": 0.0, "bubbles": [], "clicks": []}
    frames = int(RATE * duration)
    data = bytearray(frames * 2)
    for i in range(frames):
        t = i / RATE
        if fn is trickle:
            v = trickle(t, rng, state)
        elif fn is slide:
            v = slide(t, rng, state, duration)
        else:
            v = fn(t, rng)
        edge = min(t / fade, (duration - t) / fade, 1.0)
        if fn is trickle:                       # swells in, dies away
            edge = min(t / 0.6, (duration - t) / 0.9, 1.0)
        struct.pack_into("<h", data, i * 2, int(clamp(v * max(edge, 0.0)) * 32767.0))
    return bytes(data)


SOUNDS = {
    "water_drip": (drip, 0.5, 11, False, "one drop of water into a shallow puddle on a tiled floor",
                   "S3: the drip from 203 through 103's kitchen ceiling"),
    "water_trickle": (trickle, 4.5, 12, False, "a thin trickle of water running along a floor and up a pipe",
                      "S4: the water on 203's floor runs to the riser and climbs it"),
    "slide_door": (slide, 0.8, 13, False, "a paper sliding door running in a dry wooden track",
                   "S3: 103's fusuma; the closets' panels"),
    "slide_bang": (bang, 0.4, 14, False, "a sliding door's wooden stile hitting the jamb hard, the panel rattling",
                   "S3: the closet's slam and the fusuma shut; S4: 203's frosted door banged open"),
    "lift_chime": (chime, 1.6, 15, False, "an old apartment lift's arrival chime, two soft tones",
                   "S2: the lift arrives and opens by itself"),
    "intercom_buzz": (buzz, 0.7, 16, False, "a dead gate intercom: a relay click and a short mains buzz",
                      "S1: the intercom's call light blinks once"),
    "bicycle_crash": (crash, 2.6, 17, False, "a parked bicycle falling over on concrete, the bell, the wheel ticking",
                      "S1: a bicycle crashes over behind the gate"),
}


def main():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    for name, (fn, duration, seed, loop, prompt, use) in SOUNDS.items():
        out = OUT / f"{name}.wav"
        with wave.open(str(out), "wb") as sound:
            sound.setnchannels(1)
            sound.setsampwidth(2)
            sound.setframerate(RATE)
            sound.writeframes(render(fn, duration, seed, loop))
        manifest[f"{name}.wav"] = {
            "prompt": f"[PLACEHOLDER] Local procedural synthesis: {prompt}",
            "duration": duration, "loop": loop, "source": "tools/audio/gen_m2_sfx.py",
            "model": "local procedural synthesis", "path": f"res://assets/audio/sfx/{name}.wav",
            "plan": "procedural", "date": DATE, "use": use,
        }
        print(f"wrote {out.relative_to(ROOT)}")
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8")


if __name__ == "__main__":
    main()
