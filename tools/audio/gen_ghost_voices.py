"""Synthesize the placeholder voices of the two presences (owner, 18 Dec 2026:
"the ghost makes no screaming sound or anything whatsoever Maya should have
a maniac laugh and says stop or get out ... and for the other ghost too there
should be a scream or something fitting").

    python tools/audio/gen_ghost_voices.py

[PLACEHOLDERS: local synthesis, like gen_m2_sfx.py ("we will polish the
sounds later for now lets keep the placeholder"). Maya's words are Windows'
own English text-to-speech voice (Microsoft Zira, System.Speech) made
ghostly here; her real voice is Japanese and comes with M6 (decision D8),
never bought without asking. Her laugh is laugh_manic.wav
(tools/audio/gen_scene6_sfx.py), her scream ghost_scream.wav.]

Writes assets/audio/sfx/ (mono, 16-bit, 44.1 kHz) and their manifest entries:
  occupant_shriek.wav   the Occupant's scream when it comes at him: a low
                        tearing growl that climbs into a shriek of several
                        voices not quite together, no words
  occupant_rattle.wav   its breath: a wet, clicking rattle in a throat, slow
                        clicks speeding up and stopping (it is close)
  maya_stop.wav         "Stop!" (S5, the stairs), shouted down the stairwell,
                        a whisper under it, the stairwell's echo
  maya_cant_stay.wav    "You can't stay here." (S8, 407), close, low, a
                        whisper doubling it
  maya_get_out.wav      "Get out!" (S8), screamed: torn, her scream under it
"""
import json
import pathlib
import subprocess
import sys
import tempfile
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx"
MANIFEST = OUT / "sfx_manifest.json"
RATE = 44100
DATE = "2026-12-18"
SOURCE = "tools/audio/gen_ghost_voices.py"


# --- Helpers (FFT filters: fast enough for a few seconds of sound) ----------------

def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def band(x: np.ndarray, lo: float, hi: float, soft: float = 0.15) -> np.ndarray:
    """x between lo and hi Hz (a smooth-edged mask on its spectrum)."""
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    edge_lo = np.clip((f - lo * (1 - soft)) / max(lo * soft * 2, 1.0), 0, 1)
    edge_hi = np.clip((hi * (1 + soft) - f) / max(hi * soft * 2, 1.0), 0, 1)
    return np.fft.irfft(spectrum * edge_lo * edge_hi, len(x))


def smooth(x: np.ndarray, seconds: float) -> np.ndarray:
    n = max(3, int(seconds * RATE))
    w = np.hanning(n)
    return np.convolve(x, w / w.sum(), "same")


def stretch(x: np.ndarray, ratio: float) -> np.ndarray:
    """Played at `ratio` of its speed: slower and lower below 1."""
    at = np.arange(0, len(x) - 1, ratio)
    return np.interp(at, np.arange(len(x)), x)


def reverb(x: np.ndarray, seconds: float, wet: float, decay: float, seed: int) -> np.ndarray:
    """A concrete room: a noise tail, darker as it dies (its highs go first)."""
    rng = np.random.default_rng(seed)
    n = int(seconds * RATE)
    k = np.arange(n) / RATE
    bright = band(rng.standard_normal(n), 120, 5000) * np.exp(-k / (decay * 0.35))
    dark = band(rng.standard_normal(n), 80, 1400) * np.exp(-k / decay)
    ir = bright + dark
    ir[: int(0.015 * RATE)] *= np.linspace(0, 1, int(0.015 * RATE))        # pre-delay
    ir /= np.sqrt((ir ** 2).sum())
    padded = np.concatenate([x, np.zeros(n)])
    tail = np.fft.irfft(np.fft.rfft(padded) * np.fft.rfft(ir, len(padded)), len(padded))
    return padded * (1 - wet) + tail * wet


def whisper(x: np.ndarray, seed: int, bands: int = 18) -> np.ndarray:
    """x's words breathed: noise shaped band by band by x's own envelope."""
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(len(x))
    edges = np.geomspace(180, 9000, bands + 1)
    out = np.zeros_like(x)
    for lo, hi in zip(edges[:-1], edges[1:]):
        env = smooth(np.abs(band(x, lo, hi)), 0.012)
        out += band(noise, lo, hi) * env
    return out


def write(name: str, data: np.ndarray, peak: float = 0.9) -> None:
    data = data - data.mean()
    data = data / max(np.abs(data).max(), 1e-9) * peak
    fade = int(0.01 * RATE)
    data[-fade:] *= np.linspace(1, 0, fade)
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2")
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())
    print(f"  {name}: {len(data) / RATE:.2f} s")


def read(path: pathlib.Path) -> np.ndarray:
    with wave.open(str(path), "rb") as f:
        rate, width, channels = f.getframerate(), f.getsampwidth(), f.getnchannels()
        raw = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2" if width == 2 else "u1")
    x = raw.astype(float).reshape(-1, channels).mean(axis=1) / (32768.0 if width == 2 else 128.0)
    if rate != RATE:
        x = np.interp(np.arange(0, len(x), rate / RATE), np.arange(len(x)), x)
    return x


def speak(text: str, rate: int, ssml_pitch: str) -> np.ndarray:
    """Windows' own text-to-speech (System.Speech, Microsoft Zira), no network."""
    with tempfile.TemporaryDirectory() as tmp:
        path = pathlib.Path(tmp) / "line.wav"
        ssml = ("<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'>"
                f"<prosody pitch='{ssml_pitch}' rate='{rate}%'>{text}</prosody></speak>")
        script = ("Add-Type -AssemblyName System.Speech; "
                  "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; "
                  "$s.SelectVoice('Microsoft Zira Desktop'); "
                  f"$s.SetOutputToWaveFile('{path}'); "
                  f"$s.SpeakSsml(\"{ssml}\"); $s.Dispose()")
        subprocess.run(["powershell", "-NoProfile", "-Command", script], check=True, capture_output=True)
        x = read(path)
    # Trim the silence round the words.
    loud = np.flatnonzero(np.abs(x) > 0.02)
    return x[max(loud[0] - 400, 0): loud[-1] + 2000] if len(loud) else x


# --- Maya ------------------------------------------------------------------------

def maya(text: str, seed: int, slow: float, scream: float, room: float, rate: int = -10,
         pitch: str = "-10%") -> np.ndarray:
    """Her words: slowed a little (lower, heavier), a whisper doubling them a
    hair late, a second copy a few cents off (two of her), torn with
    `scream`, in a room `room` seconds long."""
    dry = stretch(speak(text, rate, pitch), slow)
    dry = band(dry, 140, 7000)
    breath = whisper(dry, seed)
    late = np.concatenate([np.zeros(int(0.028 * RATE)), stretch(dry, 1.012)])[: len(dry)]
    voice = dry + 0.4 * late + 0.35 * breath / max(np.abs(breath).max(), 1e-9) * np.abs(dry).max()
    if scream > 0:
        rng = np.random.default_rng(seed + 1)
        t = np.arange(len(voice)) / RATE
        env = smooth(np.abs(dry), 0.03)
        env /= max(env.max(), 1e-9)
        # Her scream under the words: a high, rough voice riding their loudness.
        f0 = 760 + 240 * np.sin(2 * np.pi * 0.7 * t) + 40 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
        phase = 2 * np.pi * np.cumsum(f0) / RATE
        shriek = sum(np.sin(h * phase) / h for h in range(1, 14)) + 0.7 * rng.standard_normal(len(t))
        shriek = band(shriek, 900, 5200) * env
        voice = np.tanh((voice / max(np.abs(voice).max(), 1e-9) + scream * 0.5 * shriek
                         / max(np.abs(shriek).max(), 1e-9)) * (1.0 + 4.0 * scream))
    return reverb(voice, room, 0.3, room * 0.3, seed + 2)


# --- The Occupant ----------------------------------------------------------------

def occupant_shriek() -> np.ndarray:
    """A growl low in a chest that tears up into a shriek of three voices,
    each a little off the others, and is cut off."""
    rng = np.random.default_rng(7101)
    seconds = 2.1
    t = t_axis(seconds)
    rise = np.clip((t - 0.25) / 0.55, 0, 1) ** 1.6                  # the growl climbs from 0.25 s
    out = np.zeros_like(t)
    for detune, gain in ((1.0, 1.0), (1.031, 0.7), (0.962, 0.6)):
        f0 = (70 + 980 * rise) * detune
        f0 *= 1 + 0.06 * np.sin(2 * np.pi * (5.5 + 2 * detune) * t) \
            + 0.05 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
        phase = 2 * np.pi * np.cumsum(f0) / RATE
        voice = sum(np.sin(h * phase) / h ** 0.8 for h in range(1, 20))
        voice += 0.8 * np.sin(0.5 * phase) * (1 + np.sin(phase))          # a subharmonic: rough, doubled
        out += gain * voice
    out += 1.2 * rng.standard_normal(len(t)) * (0.3 + rise)              # breath torn through it
    # Formants that open as it climbs (a mouth opening too wide).
    shaped = band(out, 200, 900) * (1.2 - rise) + band(out, 900, 2600) * (0.4 + rise) \
        + band(out, 2600, 6500) * (0.15 + 0.8 * rise)
    shaped = np.tanh(shaped / np.abs(shaped).max() * 7.0)                # torn
    env = np.clip(t / 0.05, 0, 1) * np.clip((seconds - 0.15 - t) / 0.12, 0, 1)
    # Its clicking under the growl's start.
    clicks = np.zeros_like(t)
    for at in np.cumsum(rng.uniform(0.018, 0.05, 30)):
        if at < 0.4:
            i = int(at * RATE)
            clicks[i: i + 60] += np.exp(-np.arange(60) / 9.0) * rng.uniform(0.6, 1.0)
    shaped += 0.8 * band(clicks, 400, 3000)
    return reverb(shaped * env, 1.2, 0.3, 0.3, 7102)


def occupant_rattle() -> np.ndarray:
    """A wet rattle in a throat: clicks slow then fast, then nothing; bubbles
    of spit in it; air drawn in under it."""
    rng = np.random.default_rng(7201)
    seconds = 1.9
    t = t_axis(seconds)
    x = np.zeros_like(t)
    at = 0.05
    while at < 1.55:
        rate = 9 + 34 * (at / 1.55) ** 1.5                                # 9 to 43 clicks a second
        i = int(at * RATE)
        n = int(0.012 * RATE)
        f = rng.uniform(260, 520)
        x[i: i + n] += np.sin(2 * np.pi * f * np.arange(n) / RATE) * np.exp(-np.arange(n) / (0.0025 * RATE)) \
            * rng.uniform(0.5, 1.0)
        at += 1.0 / rate * rng.uniform(0.7, 1.3)
    throat = band(x, 180, 1400) * 1.6 + band(x, 1400, 3200) * 0.4
    bubbles = np.zeros_like(t)
    for _ in range(26):
        i = int(rng.uniform(0.05, 1.6) * RATE)
        n = int(rng.uniform(0.008, 0.025) * RATE)
        f = rng.uniform(500, 1500)
        sweep = f * (1 + 0.8 * np.arange(n) / n)
        bubbles[i: i + n] += np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.exp(-np.arange(n) / (n * 0.3)) * 0.5
    air = band(rng.standard_normal(len(t)), 300, 2400) * 0.18 * np.clip(np.sin(np.pi * t / seconds), 0, 1)
    out = throat + bubbles + air
    out *= np.clip((seconds - t) / 0.3, 0, 1)
    return reverb(out, 0.5, 0.2, 0.12, 7202)


SOUNDS = {
    "occupant_shriek": (occupant_shriek, "the Occupant's scream as it comes at him: a low tearing growl climbing into a "
                        "shriek of three voices not quite together", "the Occupant: 203's charge, 407's lunge, "
                        "the 405 catch (props/occupant/occupant.gd shriek)"),
    "occupant_rattle": (occupant_rattle, "a wet clicking rattle in a throat, slow clicks speeding up and stopping",
                        "the Occupant's breath when it shows itself or searches (props/occupant/occupant.gd rattle)"),
    "maya_stop": (lambda: maya("Stop!", 7301, 0.9, 0.55, 1.8, rate=0, pitch="+5%"),
                  "Maya: \"Stop!\" shouted down a stairwell (Windows TTS, made ghostly)",
                  "S5, the stairs up to 4F (levels/part1/matsubara/flats_chain.gd)"),
    "maya_cant_stay": (lambda: maya("You can't stay here.", 7401, 0.9, 0.0, 1.2),
                       "Maya: \"You can't stay here.\" close and low, a whisper doubling it (Windows TTS, made ghostly)",
                       "S8, 407 (levels/part1/matsubara/room_407.gd)"),
    "maya_get_out": (lambda: maya("Get out!", 7501, 0.86, 1.0, 1.4, rate=10, pitch="+15%"),
                     "Maya: \"Get out!\" screamed, torn, her scream under it (Windows TTS, made ghostly)",
                     "S8, 407 (levels/part1/matsubara/room_407.gd)"),
}


def main() -> None:
    if sys.platform != "win32":
        sys.exit("Maya's words need Windows' own text-to-speech (System.Speech).")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    for name, (fn, prompt, use) in SOUNDS.items():
        data = fn()
        write(f"{name}.wav", data, 0.95 if "shriek" in name or "get_out" in name else 0.85)
        manifest[f"{name}.wav"] = {
            "prompt": f"[PLACEHOLDER] Local synthesis: {prompt}",
            "duration": round(len(data) / RATE, 2), "loop": False, "source": SOURCE,
            "model": "local synthesis (numpy; Maya's words: Windows System.Speech, Microsoft Zira)",
            "path": f"res://assets/audio/sfx/{name}.wav", "plan": "procedural", "date": DATE, "use": use,
        }
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8")


if __name__ == "__main__":
    main()
