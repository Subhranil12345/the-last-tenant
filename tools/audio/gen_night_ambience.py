"""Synthesises the night ambience for the Scene 0 street (PLACEHOLDERS until
real recordings are sourced; CC0 field recordings can replace any file with
the same name).

    python tools/audio/gen_night_ambience.py

Writes assets/audio/ambience/*.wav (16-bit, 44.1 kHz):
  night_bed_loop.wav       stereo 24 s seamless loop: a chorus of field
                           crickets, a tree-cricket trill, katydid rasps and
                           the low hum of a city at night
  cricket_single_loop.wav  mono 8 s seamless loop: one nearby cricket, for
                           positional emitters
  distant_horn_1/2.wav     mono one-shots: a far-off two-tone car horn
Every loop is built from events whose periods divide the loop length (and
noise beds crossfaded end-to-start), so it repeats without a click.
"""
import pathlib
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "ambience"
RATE = 44100
rng = np.random.default_rng(1147)          # deterministic: re-running gives the same files


def write(name: str, data: np.ndarray) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    data = np.clip(data, -1.0, 1.0)
    pcm = (data * 32767).astype("<i2")
    channels = 1 if pcm.ndim == 1 else pcm.shape[1]
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(channels)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())
    print(f"  {name}: {len(data) / RATE:.1f} s, {channels} ch, peak {np.abs(data).max():.2f}")


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """One-pole low-pass (applied forwards; fine for beds)."""
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def fft_band(noise: np.ndarray, lo: float, hi: float) -> np.ndarray:
    """Band-limits noise in the frequency domain (periodic: loops cleanly)."""
    spec = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(len(noise), 1 / RATE)
    spec[(freqs < lo) | (freqs > hi)] = 0
    out = np.fft.irfft(spec, len(noise))
    return out / (np.abs(out).max() + 1e-9)


def cricket(length_s: float, period_s: float, carrier: float, pulses: int, phase: float) -> np.ndarray:
    """A field cricket: chirps of `pulses` short tone pulses every period_s."""
    n = int(length_s * RATE)
    t = np.arange(n) / RATE
    env = np.zeros(n)
    pulse_len, pulse_gap = 0.014, 0.022
    for start in np.arange(phase, length_s, period_s):
        for k in range(pulses):
            s0 = int((start + k * pulse_gap) * RATE) % n
            m = int(pulse_len * RATE)
            idx = (s0 + np.arange(m)) % n
            env[idx] += np.sin(np.linspace(0, np.pi, m)) ** 2
    tone = np.sin(2 * np.pi * carrier * t) + 0.25 * np.sin(2 * np.pi * carrier * 2 * t)
    return env * tone


def night_bed() -> np.ndarray:
    length = 24.0
    n = int(length * RATE)
    left, right = np.zeros(n), np.zeros(n)
    # Field crickets: periods that divide the loop exactly (24 / k s).
    for _ in range(14):
        k = int(rng.integers(30, 56))                       # 0.43 .. 0.8 s between chirps
        voice = cricket(length, length / k, rng.uniform(4100, 5200), int(rng.integers(3, 5)), rng.uniform(0, length / k))
        gain = rng.uniform(0.02, 0.07)
        pan = rng.uniform(-0.9, 0.9)
        left += voice * gain * (1 - pan) / 2
        right += voice * gain * (1 + pan) / 2
    # Tree cricket: a continuous high trill (pulsed at 50 Hz), slowly swelling.
    t = np.arange(n) / RATE
    trill = np.sin(2 * np.pi * 2900 * t) * (0.5 + 0.5 * np.sin(2 * np.pi * 50 * t)) ** 4
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / length * 2)
    left += trill * swell * 0.012
    right += trill * swell * 0.010
    # Katydid rasps: short bursts of 7-10 kHz noise.
    rasp_noise = fft_band(rng.standard_normal(n), 7000, 10000)
    rasp_env = np.zeros(n)
    for start in rng.uniform(0, length, 18):
        m = int(rng.uniform(0.08, 0.25) * RATE)
        idx = (int(start * RATE) + np.arange(m)) % n
        rasp_env[idx] += np.sin(np.linspace(0, np.pi, m)) * (0.5 + 0.5 * np.sign(np.sin(np.linspace(0, 40 * np.pi, m))))
    pan = rng.uniform(-0.6, 0.6)
    left += rasp_noise * rasp_env * 0.02 * (1 - pan) / 2
    right += rasp_noise * rasp_env * 0.02 * (1 + pan) / 2
    # Distant city: band-limited rumble (periodic in the FFT, so it loops).
    hum = fft_band(rng.standard_normal(n), 30, 220)
    left += hum * 0.05
    right += np.roll(hum, RATE // 3) * 0.05
    return np.stack([left, right], axis=1) * 1.6


def single_cricket() -> np.ndarray:
    length = 8.0
    voice = cricket(length, length / 12, 4600, 4, 0.1)
    return voice * 0.35


def horn(f1: float, f2: float) -> np.ndarray:
    """A far-off two-tone car horn: two square-ish tones, muffled and echoing."""
    dur = 2.6
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    tone = np.sign(np.sin(2 * np.pi * f1 * t)) + np.sign(np.sin(2 * np.pi * f2 * t))
    env = np.zeros(n)
    for start, length in ((0.0, 0.35), (0.5, 0.6)):           # "beep... beeep"
        a, b = int(start * RATE), int((start + length) * RATE)
        env[a:b] = 1.0
    env = lowpass(env, 30)                                     # soft edges
    dry = lowpass(tone * env, 900)
    wet = dry.copy()
    for delay, gain in ((0.11, 0.45), (0.27, 0.3), (0.46, 0.18)):   # street echoes
        d = int(delay * RATE)
        wet[d:] += dry[:-d] * gain
    return wet / (np.abs(wet).max() + 1e-9) * 0.25


def main() -> None:
    write("night_bed_loop.wav", night_bed())
    write("cricket_single_loop.wav", single_cricket())
    write("distant_horn_1.wav", horn(415, 520))
    write("distant_horn_2.wav", horn(370, 466))


if __name__ == "__main__":
    main()
