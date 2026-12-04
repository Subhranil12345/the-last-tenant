"""Synthesises street-dog barks (PLACEHOLDERS: no CC0 recording has been
sourced yet; a CC0 recording saved under the same file name replaces one).

    python tools/audio/gen_dog_barks.py

Writes assets/audio/animals/dog_bark_<n>.wav (mono, 16-bit, 44.1 kHz): single
barks of a medium-sized dog, each a little different (pitch, length, how
rough), with a short slap of street echo. props/dog/street_dog.gd plays one per
"Bark" animation, at the moment the jaw opens.

How: a voice-like source (a falling pitch contour with jitter, harmonics and
a subharmonic for roughness, plus breath noise) through three formant
resonators, under a fast attack and a short decay.

Also assets/audio/animals/dog_howl_<n>.wav (owner, 4 Dec 2026: "we can add
dog howling sounds too with the dogs but not too frequent"): a 3-4 s howl,
"ooo-OW-ooo". The pitch slides up, holds with a slow vibrato and sags, then
falls away; the vowel opens and closes with it (the formants move); a long
echo down the street. Played far off and by the street dogs, now and then
(levels/part1/night_ambience.gd, props/dog/street_dog.gd).
"""
import pathlib
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "animals"
RATE = 44100
rng = np.random.default_rng(307)


def write(name: str, data: np.ndarray) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pcm = (np.clip(data, -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())
    print(f"  {name}: {len(data) / RATE:.2f} s, peak {np.abs(data).max():.2f}")


def resonator(x: np.ndarray, freq: float, bandwidth: float) -> np.ndarray:
    r = np.exp(-np.pi * bandwidth / RATE)
    c1, c2 = 2 * r * np.cos(2 * np.pi * freq / RATE), -r * r
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    for i, v in enumerate(x):
        y0 = v + c1 * y1 + c2 * y2
        y[i] = y0
        y2, y1 = y1, y0
    return y * (1 - r)


def bark(f_start: float, f_peak: float, f_end: float, length: float, rough: float, formant_shift: float) -> np.ndarray:
    n = int(length * RATE)
    t = np.arange(n) / RATE
    k = t / length
    f0 = np.where(k < 0.12, f_start + (f_peak - f_start) * (k / 0.12),
                  f_peak + (f_end - f_peak) * np.clip((k - 0.12) / 0.88, 0, 1) ** 0.6)
    f0 *= 1 + 0.02 * np.cumsum(rng.standard_normal(n)) / np.sqrt(n)        # jitter
    phase = 2 * np.pi * np.cumsum(f0) / RATE
    src = sum(np.sin(h * phase) / h ** 1.1 for h in range(1, 30))
    src += rough * np.sin(0.5 * phase) * (1 + np.sin(phase))                 # roughness
    src += 0.6 * rng.standard_normal(n) * np.exp(-t / 0.05)                  # breath at the onset
    src += 0.15 * rng.standard_normal(n)
    out = (resonator(src, 850 * formant_shift, 220) + 0.8 * resonator(src, 1650 * formant_shift, 300)
           + 0.45 * resonator(src, 2900 * formant_shift, 450))
    attack = np.clip(t / 0.01, 0, 1)
    decay = np.exp(-np.clip(t - 0.04, 0, None) / (length * 0.32))
    out *= attack * decay
    # A slap of echo off the facades either side, and a short tail.
    tail = int(0.35 * RATE)
    ir = rng.standard_normal(tail) * np.exp(-np.arange(tail) / (0.07 * RATE)) * 0.12
    ir[0] = 1.0
    ir[int(0.045 * RATE)] += 0.35
    wet = np.fft.irfft(np.fft.rfft(np.concatenate([out, np.zeros(tail)])) * np.fft.rfft(ir, n + tail), n + tail)
    wet /= np.abs(wet).max()
    return wet * 0.9


def moving_resonator(x: np.ndarray, freqs: np.ndarray, bandwidth: float) -> np.ndarray:
    r = np.exp(-np.pi * bandwidth / RATE)
    c1, c2 = 2 * r * np.cos(2 * np.pi * freqs / RATE), -r * r
    y = np.empty_like(x)
    y1 = y2 = 0.0
    for i in range(len(x)):
        y0 = x[i] + c1[i] * y1 + c2 * y2
        y[i] = y0
        y2, y1 = y1, y0
    return y * (1 - r)


def howl(seed: int, length: float, f_base: float) -> np.ndarray:
    r = np.random.default_rng(seed)
    n = int(length * RATE)
    t = np.arange(n) / RATE
    k = t / length
    # Pitch: slides up, holds and sags, falls away at the end.
    f0 = f_base * np.interp(k, [0, 0.18, 0.5, 0.75, 1.0], [0.78, 1.14, 1.08, 1.0, 0.68])
    vibrato = 1 + 0.013 * np.sin(2 * np.pi * r.uniform(5.0, 6.2) * t) * np.interp(k, [0, 0.25, 0.8, 1], [0, 1, 1, 0.4])
    f0 = f0 * vibrato * (1 + 0.006 * np.cumsum(r.standard_normal(n)) / np.sqrt(n))
    phase = 2 * np.pi * np.cumsum(f0) / RATE
    src = sum(np.sin(h * phase) / h ** 1.7 for h in range(1, 18))
    src += 0.08 * r.standard_normal(n)                                       # breath through it
    # The vowel: "oo" opening to "ow" and closing again.
    f1 = np.interp(k, [0, 0.25, 0.6, 1.0], [380, 640, 600, 400])
    f2 = np.interp(k, [0, 0.25, 0.6, 1.0], [880, 1180, 1120, 820])
    out = moving_resonator(src, f1, 160) + 0.7 * moving_resonator(src, f2, 220) + 0.25 * resonator(src, 2500, 400)
    env = np.interp(k, [0, 0.07, 0.3, 0.75, 0.88, 1.0], [0, 0.8, 1.0, 0.9, 0.5, 0])
    out *= env
    # A long echo down the street.
    tail = int(1.4 * RATE)
    ir = r.standard_normal(tail) * np.exp(-np.arange(tail) / (0.32 * RATE)) * 0.05
    ir[0] = 1.0
    ir[int(0.09 * RATE)] += 0.3
    ir[int(0.23 * RATE)] += 0.18
    wet = np.fft.irfft(np.fft.rfft(np.concatenate([out, np.zeros(tail)])) * np.fft.rfft(ir, n + tail), n + tail)
    return wet / np.abs(wet).max() * 0.85


def main() -> None:
    for i, args in enumerate([(380, 620, 330, 0.24, 0.5, 1.0), (340, 560, 300, 0.28, 0.7, 0.94),
                              (420, 680, 380, 0.2, 0.35, 1.06), (360, 600, 280, 0.32, 0.9, 0.97)], start=1):
        write(f"dog_bark_{i}.wav", bark(*args))
    for i, (seed, length, f_base) in enumerate([(41, 3.4, 560.0), (42, 4.0, 500.0), (43, 3.0, 620.0)], start=1):
        write(f"dog_howl_{i}.wav", howl(seed, length, f_base))


if __name__ == "__main__":
    main()
