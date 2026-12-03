"""Synthesises the sounds of the basement-key-to-guard sequence
(levels/part1/scene6_sequence.gd). PLACEHOLDERS for the Phase 2 audio pass:
a recording saved under the same file name replaces any of them.

    python tools/audio/gen_scene6_sfx.py

Writes assets/audio/sfx/ (mono, 16-bit, 44.1 kHz):
  laugh_manic.wav         9 s of a woman's manic laughter: runs of "ha" that
                          speed up and climb, a wheezing breath, a shriek, a
                          giggle that trails off; the stairwell's echo
  footstep_bare_1..4.wav  a bare foot slapping concrete at a run (Maya is
                          barefoot; owner, 3 Dec 2026: "the footsteps sound
                          should be changed"): heel, then the ball of the
                          foot, the stairwell's short echo
  pant_loop.wav           3 s of panting, mouth open (seamless loop)
  keys_take.wav           a key ring unhooked from a belt: clinks, leather
  lights_red_on.wav       relays clunk and the lamps' hum comes up
  gate_slam.wav           the compound gate slammed: a heavy leaf, its iron
                          latch and bolt, the rattle, the street's echo
  almirah_door.wav        a steel almirah's door: a dry creak, then the clank
                          of thin sheet steel
"""
import pathlib
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_scene4_sfx import RATE, bandpass, lowpass, reverb, t_axis, write  # noqa: E402

rng = np.random.default_rng(606)


def syllable(f0: float, seconds: float, bend: float, breath: float) -> np.ndarray:
    """One "ha": a breathy onset, then a voiced /a/ at `f0` that bends by
    `bend` (fraction) over its length."""
    t = t_axis(seconds)
    f = f0 * (1.0 + bend * t / seconds) * (1.0 + 0.012 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t)))
    phase = 2 * np.pi * np.cumsum(f) / RATE
    voice = sum(np.sin(h * phase) / h ** 1.15 for h in range(1, 24))
    voice *= 1.0 + 0.08 * rng.standard_normal(len(t))                       # shimmer
    air = rng.standard_normal(len(t))
    onset = np.clip(1.0 - t / 0.03, 0, 1)                                   # the "h"
    src = voice * np.clip((t - 0.018) / 0.02, 0, 1) + air * (breath + 1.2 * onset)
    out = bandpass(src, 950, 160) * 1.0 + bandpass(src, 1550, 200) * 0.7 + bandpass(src, 2900, 320) * 0.45 \
        + bandpass(src, 4100, 500) * 0.2
    env = np.clip(t / 0.012, 0, 1) * np.clip((seconds - t) / (seconds * 0.45), 0, 1) ** 1.3
    return out * env


def wheeze(seconds: float) -> np.ndarray:
    """A sharp, whistling in-breath between runs."""
    t = t_axis(seconds)
    air = rng.standard_normal(len(t))
    tone = np.sin(2 * np.pi * np.cumsum(900 + 700 * t / seconds) / RATE) * 0.3
    out = bandpass(air, 1900, 900) * 2.0 + bandpass(air, 3600, 600) + tone
    return out * np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.7 * 0.5


def laugh_manic() -> np.ndarray:
    parts = []

    def gap(seconds: float) -> None:
        parts.append(np.zeros(int(seconds * RATE)))

    def run(count: int, f_start: float, f_end: float, d_start: float, d_end: float, bend: float, loud: float) -> None:
        for i in range(count):
            k = i / max(count - 1, 1)
            f0 = f_start + (f_end - f_start) * k + rng.uniform(-25, 25)
            d = d_start + (d_end - d_start) * k
            parts.append(syllable(f0, d, bend + rng.uniform(-0.05, 0.05), 0.25) * loud)
            gap(d * rng.uniform(0.25, 0.45))

    gap(0.15)
    run(5, 330, 420, 0.16, 0.12, -0.12, 0.7)               # it starts low, a little held back
    gap(0.12)
    parts.append(wheeze(0.42))
    gap(0.05)
    run(9, 440, 620, 0.12, 0.09, -0.2, 1.0)                # then runs away with itself, climbing
    parts.append(syllable(780, 0.55, 0.25, 0.4) * 1.1)     # a shriek of it
    gap(0.1)
    parts.append(wheeze(0.5))
    run(7, 600, 470, 0.1, 0.13, -0.25, 0.95)
    gap(0.2)
    run(6, 520, 380, 0.11, 0.16, -0.3, 0.8)
    parts.append(wheeze(0.38))
    run(5, 420, 300, 0.12, 0.18, -0.35, 0.55)              # and trails off, breathy
    gap(0.4)
    dry = np.concatenate(parts)
    return reverb(dry, 1.6, 0.45, 0.42)


def footstep_bare(variant: int) -> np.ndarray:
    """Heel, then the ball of the foot: two slaps of skin on concrete."""
    t = t_axis(0.7)
    out = np.zeros_like(t)
    pitch = 1.0 + 0.07 * (variant - 1.5)
    for at, loud in ((0.0, 1.0), (0.028 + 0.004 * variant, 0.65)):
        tt = np.clip(t - at, 0, None)
        on = t >= at
        noise = rng.standard_normal(len(t))
        slap = bandpass(noise, 1700 * pitch, 2200) * np.exp(-tt / 0.006) * 3.0
        smack = bandpass(noise, 520 * pitch, 400) * np.exp(-tt / 0.016) * 1.6
        thump = np.sin(2 * np.pi * 80 * pitch * tt) * np.exp(-tt / 0.03) * 0.6
        out += (slap + smack + thump) * on * loud
    return reverb(out, 0.6, 0.55, 0.16)


def almirah_door() -> np.ndarray:
    t = t_axis(0.9)
    f = 640 + 280 * np.clip(t / 0.35, 0, 1) + 40 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
    creak = np.sign(np.sin(2 * np.pi * np.cumsum(f) / RATE)) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t)) ** 2
    creak = bandpass(creak, 1400, 900) * np.clip(t / 0.03, 0, 1) * np.clip((0.38 - t) / 0.05, 0, 1)
    tt = np.clip(t - 0.4, 0, None)
    clank = sum(np.sin(2 * np.pi * fr * tt) * np.exp(-tt / d) for fr, d in ((310, 0.12), (760, 0.08), (1450, 0.05), (2900, 0.03)))
    clank = clank * (t >= 0.4) + bandpass(rng.standard_normal(len(t)), 2500, 1500) * np.exp(-tt / 0.004) * (t >= 0.4) * 2
    return reverb(creak * 0.7 + clank * 0.8, 0.7, 0.5, 0.2)


def pant_loop() -> np.ndarray:
    period = 0.5                                           # six breaths in 3 s
    t = t_axis(3.0)
    ph = (t % period) / period
    inhale = np.sin(np.pi * np.clip(ph / 0.38, 0, 1)) ** 1.4
    exhale = np.sin(np.pi * np.clip((ph - 0.42) / 0.5, 0, 1)) ** 1.1
    noise = rng.standard_normal(len(t))
    voiced = np.sin(2 * np.pi * 135 * t) * 0.25 + np.sin(2 * np.pi * 270 * t) * 0.1       # a catch in the throat
    air_in = bandpass(noise, 2100, 1500)
    air_out = bandpass(np.roll(noise, 999), 1100, 900) + bandpass(voiced, 700, 400) * 0.6
    shake = 1.0 + 0.2 * np.sin(2 * np.pi * 7.5 * t)
    return (air_in * inhale * 0.9 + air_out * exhale * shake * 1.2) * 3


def keys_take() -> np.ndarray:
    t = t_axis(0.9)
    out = bandpass(rng.standard_normal(len(t)), 700, 500) * np.exp(-t / 0.25) * 0.4          # leather, the belt
    for start in (0.05, 0.12, 0.16, 0.27, 0.33, 0.45, 0.52):
        tt = np.clip(t - start, 0, None)
        on = t >= start
        clink = sum(np.sin(2 * np.pi * f * rng.uniform(0.97, 1.03) * tt) * np.exp(-tt / d)
                    for f, d in ((2400, 0.06), (3700, 0.05), (5100, 0.04), (6900, 0.03)))
        out += clink * on * rng.uniform(0.35, 0.8)
    return out


def lights_red_on() -> np.ndarray:
    t = t_axis(3.0)
    clunk = np.zeros_like(t)
    for start, strength in ((0.0, 1.0), (0.09, 0.6), (0.21, 0.8)):
        tt = np.clip(t - start, 0, None)
        clunk += (np.sin(2 * np.pi * 85 * tt) * np.exp(-tt / 0.03) + bandpass(rng.standard_normal(len(t)), 3000, 2000)
                  * np.exp(-tt / 0.006) * 1.5) * (t >= start) * strength
    hum = sum(np.sign(np.sin(2 * np.pi * 100 * h * t)) / h ** 1.5 for h in (1, 2, 3)) * 0.18
    hum = lowpass(hum, 1800)
    swell = np.clip((t - 0.2) / 0.6, 0, 1) * (0.55 + 0.45 * np.exp(-np.clip(t - 0.8, 0, None) / 0.9))
    flutter = 1.0 - 0.35 * (np.sin(2 * np.pi * 9 * t) > 0.6)
    return reverb(clunk + hum * swell * flutter, 0.8, 0.6, 0.2)


def gate_slam() -> np.ndarray:
    t = t_axis(1.6)
    thump = np.sin(2 * np.pi * 55 * t) * np.exp(-t / 0.08) + 0.7 * np.sin(2 * np.pi * 92 * t) * np.exp(-t / 0.06)
    crack = lowpass(rng.standard_normal(len(t)), 4000) * np.exp(-t / 0.015) * 3
    iron = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, d in ((420, 0.35), (1130, 0.22), (2210, 0.15), (3390, 0.1)))
    bolt = np.zeros_like(t)
    k = int(0.06 * RATE)
    bolt[k:k + 900] = bandpass(rng.standard_normal(900), 2400, 500) * 6 * np.exp(-np.arange(900) / 200)
    rattle = bandpass(rng.standard_normal(len(t)), 1300, 400) * np.exp(-t / 0.3) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 23 * t)))
    return reverb(thump * 1.4 + crack + iron * 0.5 + bolt + rattle * 0.6, 1.5, 0.3, 0.35)


def main() -> None:
    write("laugh_manic.wav", laugh_manic(), peak=0.9)
    for i in range(1, 5):
        write(f"footstep_bare_{i}.wav", footstep_bare(i - 1), peak=0.8)
    write("pant_loop.wav", pant_loop(), peak=0.5)
    write("keys_take.wav", keys_take(), peak=0.6)
    write("lights_red_on.wav", lights_red_on(), peak=0.7)
    write("gate_slam.wav", gate_slam(), peak=0.95)
    write("almirah_door.wav", almirah_door(), peak=0.7)


if __name__ == "__main__":
    main()
