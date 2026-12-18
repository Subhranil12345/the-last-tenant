"""Synthesises the sounds of the 307-to-103 sequence (levels/part1/scene4_sequence.gd).
PLACEHOLDERS for the Phase 2 audio pass: a recording saved under the same
file name replaces any of them.

    python tools/audio/gen_scene4_sfx.py

Writes assets/audio/sfx/ (mono, 16-bit, 44.1 kHz):
  door_slam.wav           a wooden flat door slammed: thump, latch, rattle, the
                          corridor's echo
  gasp.wav                a sharp, frightened in-breath
  breath_scared_loop.wav  4 s of fast, shaky breathing (seamless loop)
  ghost_scream.wav        a woman's scream, harsh and inhuman at the edges
  ear_ring.wav            the ringing in the ears after a blackout, fading
"""
import pathlib
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx"
RATE = 44100
rng = np.random.default_rng(1103)


def write(name: str, data: np.ndarray, peak: float = 0.9) -> None:
    import json
    real = json.loads((ROOT / "tools" / "audio" / "sfx_script.json").read_text(encoding="utf-8"))["sounds"]
    if name.removesuffix(".wav") in real:
        print(f"  skip {name}: an ElevenLabs take now (sfx_script.json)")
        return
    OUT.mkdir(parents=True, exist_ok=True)
    data = data / max(np.abs(data).max(), 1e-9) * peak
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())
    print(f"  {name}: {len(data) / RATE:.2f} s")


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def bandpass(x: np.ndarray, freq: float, bw: float) -> np.ndarray:
    r = np.exp(-np.pi * bw / RATE)
    c1, c2 = 2 * r * np.cos(2 * np.pi * freq / RATE), -r * r
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    for i, v in enumerate(x):
        y0 = v + c1 * y1 + c2 * y2
        y[i] = y0
        y2, y1 = y1, y0
    return y * (1 - r)


def reverb(x: np.ndarray, seconds: float, mix: float, decay: float) -> np.ndarray:
    n = int(seconds * RATE)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (decay * RATE))
    ir[0] = 1.0 / mix
    out = np.fft.irfft(np.fft.rfft(np.concatenate([x, np.zeros(n)])) * np.fft.rfft(ir, len(x) + n), len(x) + n)
    return out


def door_slam() -> np.ndarray:
    t = t_axis(0.6)
    thump = np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.06) + 0.6 * np.sin(2 * np.pi * 115 * t) * np.exp(-t / 0.05)
    crack = lowpass(rng.standard_normal(len(t)), 3500) * np.exp(-t / 0.012) * 3
    latch = np.zeros_like(t)
    k = int(0.035 * RATE)
    latch[k:k + 600] = bandpass(rng.standard_normal(600), 2600, 400) * 8 * np.exp(-np.arange(600) / 120)
    rattle = bandpass(rng.standard_normal(len(t)), 900, 300) * np.exp(-t / 0.15) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t))
    return reverb(thump * 1.2 + crack + latch + rattle * 0.8, 1.1, 0.35, 0.25)


def gasp() -> np.ndarray:
    t = t_axis(0.55)
    env = np.clip(t / 0.05, 0, 1) * np.exp(-np.clip(t - 0.18, 0, None) / 0.08)
    air = bandpass(rng.standard_normal(len(t)), 1400, 900) + 0.6 * bandpass(rng.standard_normal(len(t)), 2600, 1200)
    voice = np.sin(2 * np.pi * np.cumsum(260 + 120 * t) / RATE) * 0.15 * np.clip((t - 0.03) / 0.05, 0, 1)
    return (air * 3 + voice) * env


def breath_loop() -> np.ndarray:
    period = 1.0                    # four breaths in 4 s
    t = t_axis(4.0)
    ph = (t % period) / period
    inhale = np.clip(np.sin(np.pi * np.clip(ph / 0.4, 0, 1)), 0, 1) ** 1.5
    exhale = np.clip(np.sin(np.pi * np.clip((ph - 0.45) / 0.5, 0, 1)), 0, 1) ** 1.2
    shake = 1 + 0.25 * np.sin(2 * np.pi * 9 * t)
    noise = rng.standard_normal(len(t))
    air_in = bandpass(noise, 1800, 1300)
    air_out = bandpass(np.roll(noise, 777), 900, 800)
    return (air_in * inhale * 1.2 + air_out * exhale * shake) * 3


def ghost_scream() -> np.ndarray:
    t = t_axis(1.6)
    f0 = 520 + 600 * np.clip(t / 0.18, 0, 1) - 180 * np.clip((t - 0.6) / 1.0, 0, 1)
    f0 *= 1 + 0.035 * np.sin(2 * np.pi * 7.5 * t) + 0.02 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
    phase = 2 * np.pi * np.cumsum(f0) / RATE
    src = sum(np.sin(h * phase) / h ** 0.9 for h in range(1, 18))
    src += 0.9 * np.sin(0.5 * phase) * (1 + np.sin(phase))            # rough, doubled
    src += 0.8 * rng.standard_normal(len(t))
    out = bandpass(src, 1100, 260) + 0.9 * bandpass(src, 2700, 380) + 0.6 * bandpass(src, 4200, 600)
    out = np.tanh(out * 6) * 0.8                                        # torn
    env = np.clip(t / 0.06, 0, 1) * np.clip((1.6 - t) / 0.4, 0, 1)
    return reverb(out * env, 1.2, 0.4, 0.3)


def ear_ring() -> np.ndarray:
    t = t_axis(9.0)
    tone = np.sin(2 * np.pi * 4100 * t) + 0.3 * np.sin(2 * np.pi * 4130 * t) + 0.15 * np.sin(2 * np.pi * 8200 * t)
    hiss = bandpass(rng.standard_normal(len(t)), 3800, 1500) * 0.4
    env = np.clip(t / 0.3, 0, 1) * np.exp(-t / 3.5)
    return (tone * 0.4 + hiss) * env


def main() -> None:
    write("door_slam.wav", door_slam())
    write("gasp.wav", gasp(), peak=0.7)
    write("breath_scared_loop.wav", breath_loop(), peak=0.5)
    write("ghost_scream.wav", ghost_scream(), peak=0.95)
    write("ear_ring.wav", ear_ring(), peak=0.35)


if __name__ == "__main__":
    main()
