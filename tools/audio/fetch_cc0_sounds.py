"""Downloads the CC0 sound recordings the game uses and makes them game-ready.

    python tools/audio/fetch_cc0_sounds.py

Needs `soundfile` (pip install soundfile) to decode Ogg Vorbis; the other
audio tools need only numpy.

Each source is checked on Wikimedia Commons before it is fetched: its licence
must read CC0 there (the project takes CC0 only), or the script stops. The
original goes to art_source/audio_raw/commons/ (git-ignored: re-downloadable),
the game files to assets/audio/, and assets/audio/CREDITS.md lists them. One
recording can give several game files ("cuts").

  wind_howl_loop.wav   (ambience) "Howling wind.ogg" by Tvabutzku1234, CC0:
                       wind howling round a building. 60 s from the steady
                       middle (clear of the handling bumps at 0.2 s, 10 s and
                       the end), low-passed at 3.5 kHz (wind lives below it;
                       above it the recording has a faint whine), looped with a
                       4 s equal-power crossfade. Mono, 16 kHz as recorded.
                       levels/part1/night_ambience.gd swells it with the trees'
                       gusts (owner, 4 Dec 2026: "whooshing sounds of the wind").

The drizzle and the thunder (owner, 5 Dec 2026: "cloudy and rainy or rather
drizzles ... with lightnings and thunder here and there in the sky") [PROPOSED]
come from "Light Rain Distant Thunder July 5th 2016.wav" by kvgarlic, CC0:
110 s of light rain in a wood, two distant rolls of thunder in it (0-7 s and
21-33 s, found by their energy below 150 Hz).

  drizzle_loop.wav     38 s between the rolls (31.5-69.5 s), high-passed at
                       150 Hz (nothing of the rolls' rumble left), stereo,
                       32 kHz, 4 s crossfade loop, levelled to -26 dBFS RMS
                       with the loudest drop clicks softly limited.
  thunder_far_1/2.wav  the two rolls, low-passed at 2.5 kHz (far off, the
                       rain's hiss under them gone), faded in and out.
  thunder_near_1/2.wav a near strike: a SYNTHESISED crack (a tearing burst of
                       clicks and a low boom; placeholder until the final audio
                       pass) and then the same rolls, fuller and brighter;
                       the second one slowed to 0.85 (deeper).
No CC0 recording of a close thunderclap was found on Commons (5 Dec 2026), so
the crack is made here.
"""
import json
import pathlib
import urllib.parse
import urllib.request
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW = ROOT / "art_source" / "audio_raw" / "commons"
CREDITS = ROOT / "assets" / "audio" / "CREDITS.md"
AMBIENCE = ROOT / "assets" / "audio" / "ambience"
API = "https://commons.wikimedia.org/w/api.php"
HEADERS = {"User-Agent": "GameAssetFetch/1.0 (generic client)"}
STORM_USE = "levels/part1/lightning_storm.gd"

SOURCES = [
    {
        "title": "File:Howling wind.ogg",
        "author": "Tvabutzku1234",
        "cuts": [{
            "out": AMBIENCE / "wind_howl_loop.wav",
            "excerpt": (40.0, 100.0),
            "lowpass_hz": 3500.0,
            "crossfade_s": 4.0,
            "use": "night wind bed (levels/part1/night_ambience.gd)",
        }],
    },
    {
        "title": "File:Light Rain Distant Thunder July 5th 2016.wav",
        "author": "kvgarlic (freesound.org/people/kvgarlic)",
        "cuts": [
            {"out": AMBIENCE / "drizzle_loop.wav", "excerpt": (31.5, 69.5), "highpass_hz": 150.0,
             "lowpass_hz": 12000.0, "crossfade_s": 4.0, "stereo": True, "rate": 32000, "rms_db": -26.0,
             "use": "the drizzle (levels/part1/night_ambience.gd)"},
            {"out": AMBIENCE / "thunder_far_1.wav", "excerpt": (21.0, 33.0), "oneshot": (0.8, 2.5),
             "lowpass_hz": 2500.0, "rate": 32000, "use": f"far thunder ({STORM_USE})"},
            {"out": AMBIENCE / "thunder_far_2.wav", "excerpt": (0.0, 7.0), "oneshot": (1.2, 2.0),
             "lowpass_hz": 2500.0, "rate": 32000, "use": f"far thunder ({STORM_USE})"},
            {"out": AMBIENCE / "thunder_near_1.wav", "excerpt": (21.0, 33.0), "oneshot": (0.3, 2.5),
             "lowpass_hz": 6000.0, "rate": 32000, "crack": 11,
             "use": f"near thunder: a synthesised crack (placeholder), then this roll ({STORM_USE})"},
            {"out": AMBIENCE / "thunder_near_2.wav", "excerpt": (0.0, 7.0), "oneshot": (0.3, 2.0),
             "lowpass_hz": 6000.0, "rate": 32000, "crack": 23, "speed": 0.85,
             "use": f"near thunder: a synthesised crack (placeholder), then this roll, slowed ({STORM_USE})"},
        ],
    },
]


def commons_info(title: str) -> dict:
    query = urllib.parse.urlencode({"action": "query", "titles": title, "prop": "imageinfo",
                                    "iiprop": "url|size|extmetadata", "format": "json"})
    with urllib.request.urlopen(urllib.request.Request(f"{API}?{query}", headers=HEADERS), timeout=30) as r:
        page = next(iter(json.load(r)["query"]["pages"].values()))
    info = page["imageinfo"][0]
    meta = info["extmetadata"]
    return {"url": info["url"].split("?")[0], "size": info["size"],
            "licence": meta.get("LicenseShortName", {}).get("value", ""),
            "page": f"https://commons.wikimedia.org/wiki/{urllib.parse.quote(title.replace(' ', '_'))}"}


def fetch(src: dict) -> tuple[pathlib.Path, dict]:
    info = commons_info(src["title"])
    if info["licence"].strip().upper() != "CC0":
        raise SystemExit(f"{src['title']}: licence is {info['licence']!r}, not CC0: not used")
    RAW.mkdir(parents=True, exist_ok=True)
    path = RAW / src["title"].split(":", 1)[1].replace(" ", "_")
    if not path.exists() or path.stat().st_size != info["size"]:
        with urllib.request.urlopen(urllib.request.Request(info["url"], headers=HEADERS), timeout=300) as r:
            path.write_bytes(r.read())
    print(f"  {path.name}: {path.stat().st_size} bytes, licence {info['licence']}")
    return path, info


def fft_lowpass(x: np.ndarray, rate: int, cutoff: float) -> np.ndarray:
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / rate)
    spec *= np.clip((cutoff * 1.15 - freqs) / (cutoff * 0.3), 0, 1)        # a soft shoulder, not a brick wall
    return np.fft.irfft(spec, len(x))


def fft_highpass(x: np.ndarray, rate: int, cutoff: float) -> np.ndarray:
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / rate)
    spec *= np.clip((freqs - cutoff * 0.85) / (cutoff * 0.3), 0, 1)
    return np.fft.irfft(spec, len(x))


def resample(x: np.ndarray, factor: float) -> np.ndarray:
    """x played `factor` times as long (band-limited: the spectrum is cut or padded)."""
    n = int(round(len(x) * factor))
    spec = np.fft.rfft(x)
    out = np.zeros(n // 2 + 1, dtype=complex)
    k = min(len(spec), len(out))
    out[:k] = spec[:k]
    return np.fft.irfft(out, n) * (n / len(x))


def synth_crack(rate: int, seed: int, seconds: float = 2.5) -> np.ndarray:
    """A close lightning strike's crack: a tearing burst of clicks thinning out
    over half a second, over a low boom with a fast attack."""
    rng = np.random.default_rng(seed)
    n = int(rate * seconds)
    t = np.arange(n) / rate
    tear = np.zeros(n)
    for _ in range(int(rng.integers(45, 75))):
        at = rng.exponential(0.09)
        if at > 0.6:
            continue
        i = int(at * rate)
        length = min(int(rate * rng.uniform(0.002, 0.014)), n - i)
        env = np.exp(-np.arange(length) / max(length / 3.0, 1.0))
        tear[i:i + length] += rng.normal(0.0, 1.0, length) * env * rng.uniform(0.25, 1.0) * np.exp(-at / 0.25)
    tear = fft_highpass(tear, rate, 350.0)
    boom = fft_lowpass(rng.normal(0.0, 1.0, n), rate, 130.0) * np.minimum(t / 0.012, 1.0) * np.exp(-t / 0.8)
    tear /= np.abs(tear).max() + 1e-9
    boom /= np.abs(boom).max() + 1e-9
    return 0.8 * tear + 0.9 * boom


def write_wav(out: pathlib.Path, rate: int, x: np.ndarray) -> None:
    """Mono (1-D) or stereo (n x 2), 16-bit."""
    out.parent.mkdir(parents=True, exist_ok=True)
    frames = np.clip(x, -1, 1)
    with wave.open(str(out), "wb") as f:
        f.setnchannels(1 if frames.ndim == 1 else frames.shape[1])
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((frames * 32767).astype("<i2").tobytes())


def make_cut(cut: dict, data: np.ndarray, rate: int) -> None:
    """One game file from the recording (data: frames x channels)."""
    channels = [data[:, c] for c in range(data.shape[1])] if cut.get("stereo") and data.shape[1] > 1 else [data.mean(axis=1)]
    a, b = (int(s * rate) for s in cut["excerpt"])
    fade = int(cut.get("crossfade_s", 0.0) * rate)
    out_rate = cut.get("rate", rate)
    made = []
    for x in channels:
        seg = x[a:min(b + fade, len(x))]
        if "highpass_hz" in cut:
            seg = fft_highpass(seg, rate, cut["highpass_hz"])
        seg = fft_lowpass(seg, rate, cut["lowpass_hz"])
        if "oneshot" in cut:
            fade_in, fade_out = (int(s * rate) for s in cut["oneshot"])
            seg = seg[:b - a].copy()
            seg[:fade_in] *= np.sin(np.linspace(0, np.pi / 2, fade_in))
            seg[len(seg) - fade_out:] *= np.cos(np.linspace(0, np.pi / 2, fade_out))
        else:
            length = b - a
            loop = seg[:length].copy()
            k = np.linspace(0, np.pi / 2, fade)
            loop[:fade] = seg[:fade] * np.sin(k) + seg[length:length + fade] * np.cos(k)    # end runs into the start
            seg = loop
        if out_rate != rate or cut.get("speed", 1.0) != 1.0:
            seg = resample(seg, out_rate / rate / cut.get("speed", 1.0))
        made.append(seg)
    sound = np.stack(made, axis=1) if len(made) > 1 else made[0]
    if "crack" in cut:
        roll = sound / (np.abs(sound).max() + 1e-9)
        roll = roll + 0.6 * fft_lowpass(roll, out_rate, 160.0)                # a near roll: fuller low end
        crack = synth_crack(out_rate, cut["crack"])
        start = int(0.35 * out_rate)                                          # the roll follows the crack
        sound = np.zeros(max(len(crack), start + len(roll)))
        sound[:len(crack)] += crack
        sound[start:start + len(roll)] += 0.75 * roll / (np.abs(roll).max() + 1e-9)
    if "rms_db" in cut:
        # Level by loudness, not by the odd loud drop: then round off the
        # clicks of drops right by the microphone (soft limit at 0.6).
        sound = sound * 10 ** (cut["rms_db"] / 20) / (np.sqrt(np.mean(sound ** 2)) + 1e-9)
        sound = np.tanh(sound / 0.6) * 0.6
    else:
        sound = sound / (np.abs(sound).max() + 1e-9) * (0.85 if "oneshot" in cut else 0.7)
    write_wav(cut["out"], out_rate, sound)
    kind = "one-shot" if "oneshot" in cut else "loop"
    print(f"  {cut['out'].relative_to(ROOT)}: {len(sound) / out_rate:.1f} s {kind}, {out_rate} Hz, "
          f"{'stereo' if sound.ndim > 1 else 'mono'}")


def write_credits(rows: list) -> None:
    lines = ["# Audio credits", "",
             "Field recordings used in assets/audio/ (CC0, listed by",
             "tools/audio/fetch_cc0_sounds.py). The voices in assets/audio/voice/ are",
             "ElevenLabs text-to-speech made on a paid plan (tools/audio/gen_voices.py;",
             "voice_manifest.json records each one). The sound effects listed in",
             "assets/audio/sfx/sfx_manifest.json (his breathing and panting, the doors'",
             "creak, close, pound, burst and locked rattle, the padlocks, the steel",
             "gate's creak, clang and chain, the almirahs, the garbage drum's lid, the",
             "faulty tubes' buzz, the heavy rain over the drizzle) are ElevenLabs",
             "text-to-sound, also made on",
             "a paid plan (tools/audio/gen_sfx.py). The remaining effects and ambience",
             "are synthesised by project audio tools.", "",
             "| File | Source | Author | Licence | Used for |", "|---|---|---|---|---|"]
    for src, info in rows:
        for cut in src["cuts"]:
            lines.append(f"| {cut['out'].relative_to(ROOT).as_posix()} | [{src['title']}]({info['page']}) | "
                         f"{src['author']} | {info['licence']} | {cut['use']} |")
    if CREDITS.exists():
        previous = CREDITS.read_text(encoding="utf-8")
        lines.extend(row for row in previous.splitlines() if row.startswith("| assets/audio/sfx/lift_motor.wav |"))
        _, heading, section = previous.partition("## Music")
        if heading:
            lines += ["", heading + section.rstrip()]
    CREDITS.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"  {CREDITS.relative_to(ROOT)}")


def main() -> None:
    import soundfile                                              # only this tool needs it
    rows = []
    for src in SOURCES:
        path, info = fetch(src)
        data, rate = soundfile.read(str(path), always_2d=True)
        for cut in src["cuts"]:
            make_cut(cut, data, rate)
        rows.append((src, info))
    write_credits(rows)


if __name__ == "__main__":
    main()
