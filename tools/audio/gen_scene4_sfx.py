"""Generate the door slam and provide shared audio synthesis helpers.

    python tools/audio/gen_scene4_sfx.py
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


def main() -> None:
    write("door_slam.wav", door_slam())


if __name__ == "__main__":
    main()
