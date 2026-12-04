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
  almirah_door.wav        a steel almirah opened: the handle and its locking
                          rods, the hinge creaking, the sheet-steel door
  almirah_close.wav       ... and shut: the creak, the door meeting the frame,
                          a rattle, the rods locking (both take A; takes A-C
                          with --takes <dir>, for the owner to choose)
"""
import pathlib
import sys
import wave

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


# --- The steel almirah (owner, 4 Dec 2026: "the sound of the almirah opening
# needs to be changed its very weird"; again: "the almirah door opening sound
# is bad"). The old one was a square wave through a band-pass: a buzz, not a
# creak. These are built the way the real thing makes its sound: hard little
# impacts (the handle's lever, the locking rods leaving their keepers, the
# hinge pin slipping) ringing the modes of thin sheet steel.
#   handle    two clicks of the lever and the rods, a short scrape between
#   hinge     stick-slip: the pin grips and slips tens of times a second, each
#             slip a tiny impact; the slip rate rises and falls with the swing
#   panel     the door's sheet steel: a dull "tunk" when it leaves or meets the
#             frame, a wobble as it settles
# A small concrete room's reverb (the basement). Three takes of each (seeds).
# Panel and hinge modes: (Hz, decay s, gain).
PANEL = ((185, 0.22, 1.0), (330, 0.18, 0.8), (612, 0.12, 0.6), (1240, 0.07, 0.35), (2310, 0.04, 0.2))
HINGE = ((1850, 0.007, 1.0), (2720, 0.006, 0.7), (4310, 0.004, 0.45), (6050, 0.003, 0.25))
LEVER = ((2350, 0.014, 1.0), (3920, 0.009, 0.7), (6100, 0.006, 0.4), (980, 0.03, 0.5), (420, 0.05, 0.4))
ALMIRAH_TAKES = {"A": (71, 72), "B": (81, 82), "C": (91, 92)}     # take: (opening seed, closing seed)


def modal_ir(modes, seconds: float, r) -> np.ndarray:
    t = t_axis(seconds)
    return sum(g * np.sin(2 * np.pi * f * r.uniform(0.97, 1.03) * t + r.uniform(0, 6.28)) * np.exp(-t / d)
               for f, d, g in modes)


def strike(n: int, times, amps) -> np.ndarray:
    x = np.zeros(n)
    for at, a in zip(times, amps):
        i = int(at * RATE)
        if 0 <= i < n:
            x[i] += a
    return x


def ring(x: np.ndarray, ir: np.ndarray) -> np.ndarray:
    m = len(x) + len(ir)
    return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:len(x)]


def slips(start: float, seconds: float, rates, r) -> tuple[list, list]:
    """Stick-slip impacts from `start`: the slip rate (per second) follows
    `rates` (key points across the creak), each slip jittered in time and
    strength, the strength swelling and dying with the creak."""
    times, amps = [], []
    at = start
    while at < start + seconds:
        k = (at - start) / seconds
        rate = np.interp(k, np.linspace(0, 1, len(rates)), rates)
        at += (1.0 / rate) * r.uniform(0.75, 1.25)
        times.append(at)
        amps.append(np.sin(np.pi * min(k, 1.0)) ** 0.6 * r.uniform(0.35, 1.0))
    return times, amps


def almirah(opening: bool, seed: int) -> np.ndarray:
    r = np.random.default_rng(seed)
    n = int(1.25 * RATE)
    t = t_axis(n / RATE)
    parts = []
    lever = modal_ir(LEVER, 0.12, r)
    panel = modal_ir(PANEL, 0.6, r)
    hinge = modal_ir(HINGE, 0.03, r)
    scrape = bandpass(r.standard_normal(n), 3200, 2200)

    def rods(at: float, loud: float) -> None:
        parts.append(ring(strike(n, [at, at + r.uniform(0.07, 0.11)], [0.5 * loud, 1.0 * loud]), lever))
        parts.append(scrape * np.exp(-((t - at - 0.05) / 0.025) ** 2) * 0.12 * loud)

    def creak(at: float, seconds: float, rates, loud: float) -> None:
        times, amps = slips(at, seconds, rates, r)
        x = strike(n, times, amps)
        parts.append(ring(x, hinge) * 0.55 * loud + ring(x, panel) * 0.05 * loud)

    def tunk(at: float, loud: float, dull: float) -> None:
        hit = lowpass(ring(strike(n, [at], [1.0]), panel), 900 + 2500 * (1 - dull))
        tt = np.clip(t - at, 0, None)
        thud = np.sin(2 * np.pi * 105 * tt) * np.exp(-tt / 0.045) * (t > at)
        parts.append((hit * 0.9 + thud * 0.5) * loud)

    if opening:
        rods(0.02, 0.8)                                            # the handle turns, the rods let go
        tunk(0.2, 0.35, 0.8)                                       # the door leaves the frame
        creak(0.22, r.uniform(0.38, 0.5), [40, 95, 150, 120, 70], 1.0)
        tt = np.clip(t - 0.7, 0, None)                             # the sheet settles: a soft wobble
        parts.append(np.sin(2 * np.pi * 140 * tt) * np.sin(2 * np.pi * 7 * tt) * np.exp(-tt / 0.18) * (t > 0.7) * 0.12)
    else:
        creak(0.0, r.uniform(0.28, 0.36), [130, 110, 80, 55], 0.8)
        tunk(0.36, 1.0, 0.5)                                       # the door meets the frame
        parts.append(ring(strike(n, [0.4, 0.43, 0.47], [0.3, 0.2, 0.12]), lever) * 0.5)   # a rattle
        rods(0.62, 0.7)                                            # the handle turns: the rods lock
    return reverb(sum(parts), 0.5, 0.65, 0.07)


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
    if "--takes" in sys.argv:                     # every almirah take, to a review folder
        folder = pathlib.Path(sys.argv[sys.argv.index("--takes") + 1])
        folder.mkdir(parents=True, exist_ok=True)
        for take, (open_seed, close_seed) in ALMIRAH_TAKES.items():
            for opening, seed in ((True, open_seed), (False, close_seed)):
                data = almirah(opening, seed)
                data = data / max(np.abs(data).max(), 1e-9) * 0.7
                name = f"almirah_{'open' if opening else 'close'}_{take}.wav"
                with wave.open(str(folder / name), "wb") as f:
                    f.setnchannels(1)
                    f.setsampwidth(2)
                    f.setframerate(RATE)
                    f.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())
                print(f"  {name}: {len(data) / RATE:.2f} s")
        return
    write("laugh_manic.wav", laugh_manic(), peak=0.9)
    for i in range(1, 5):
        write(f"footstep_bare_{i}.wav", footstep_bare(i - 1), peak=0.8)
    write("pant_loop.wav", pant_loop(), peak=0.5)
    write("keys_take.wav", keys_take(), peak=0.6)
    write("lights_red_on.wav", lights_red_on(), peak=0.7)
    write("gate_slam.wav", gate_slam(), peak=0.95)
    write("almirah_door.wav", almirah(True, ALMIRAH_TAKES["A"][0]), peak=0.7)
    write("almirah_close.wav", almirah(False, ALMIRAH_TAKES["A"][1]), peak=0.75)


if __name__ == "__main__":
    main()
