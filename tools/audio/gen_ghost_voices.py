"""Maya's words aloud, from ElevenLabs (owner, 18 Dec 2026: "mayas voice can
be better"; "yes ofc use elevenlabs for the sounds why else would we pay for
it"): her three lines in Japanese, spoken by a library voice, then made a
ghost's here (a breath doubling the words, the words' own echo drawn in
before them, a room).

    python tools/audio/gen_ghost_voices.py --audition   every line in every
                                                         candidate voice ->
                                                         docs/snapshots/voice_audition/maya_ghost/
    python tools/audio/gen_ghost_voices.py              the picked voice's takes
                                                         into the game

The subtitles stay the DialogueLines' (line.maya.*; gen_voices.py lists them
as waiting for their Japanese voice, M6): these takes are what the game plays
from her, positioned, through MayaGhost.cry(). A take is paid for once: the
raw take is kept in art_source/audio/maya_ghost/ (its name carries a hash of
what was asked), so this script makes the game's files again for free.
The Occupant's shriek and rattle that this script used to synthesise are
ElevenLabs sound effects now (tools/audio/sfx_script.json).

Writes assets/audio/sfx/maya_stop.wav, maya_cant_stay.wav, maya_get_out.wav
and their manifest entries.
"""
import argparse
import datetime
import hashlib
import html
import json
import pathlib
import sys
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_voices import FREE_TIERS, client, plan  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "sfx"
MANIFEST = OUT / "sfx_manifest.json"
TAKES = ROOT / "art_source" / "audio" / "maya_ghost"
AUDITION = ROOT / "docs" / "snapshots" / "voice_audition" / "maya_ghost"
RATE = 44100
SOURCE_RATE = 24000
MODEL = "eleven_v4"
SOURCE = "tools/audio/gen_ghost_voices.py"

# Japanese library voices that could be Maya's ghost (the shared library,
# native speakers). PICK is the one the game uses: the owner chooses by ear
# from the audition page.
VOICES = {
    "izayoi": ("cpUQFbEcX3tjJdSSiDPb", "Izayoi - Serene, Soft & Whispery"),
    "yukina": ("P80ZI7U01i868Sy6UlmZ", "Yukina - Warm & Natural Japanese"),
    "ayayan": ("m4vnqJZVruXFkaNDSfuK", "Ayayan - Calm, Low & Expressive"),
}
PICK = "izayoi"

# Each line: what is sent (v4 audio tags, then her words), the voice's
# stability (lower: more range), and how she is made a ghost (breath: the
# whispered double; swell: the drawn-in echo; room: seconds of room).
LINES = {
    "maya_stop": {"spoken": "[whispers] [slowly] 止まって……", "key": "line.maya.stop", "stability": 0.35,
                  "breath": 0.3, "swell": 0.5, "room": 2.0, "use": "S5, the stairs up to 4F: \"Stop.\""},
    "maya_cant_stay": {"spoken": "[whispering] [trembling] ここにいちゃ、だめ。", "key": "line.maya.cant_stay",
                       "stability": 0.35, "breath": 0.3, "swell": 0.4, "room": 1.3,
                       "use": "S8, 407: \"You can't stay here.\""},
    "maya_get_out": {"spoken": "[screaming] [desperate] 出ていって！", "key": "line.maya.get_out", "stability": 0.25,
                     "breath": 0.15, "swell": 0.25, "room": 1.4, "use": "S8, 407: \"Get out!\" screamed"},
}


# --- The ghost made of a voice (FFT filters) ---------------------------------------

def band(x: np.ndarray, lo: float, hi: float, soft: float = 0.15) -> np.ndarray:
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    edge_lo = np.clip((f - lo * (1 - soft)) / max(lo * soft * 2, 1.0), 0, 1)
    edge_hi = np.clip((hi * (1 + soft) - f) / max(hi * soft * 2, 1.0), 0, 1)
    return np.fft.irfft(spectrum * edge_lo * edge_hi, len(x))


def smooth(x: np.ndarray, seconds: float) -> np.ndarray:
    n = max(3, int(seconds * RATE))
    w = np.hanning(n)
    return np.convolve(x, w / w.sum(), "same")


def whisper(x: np.ndarray, seed: int, bands: int = 18) -> np.ndarray:
    """x's words breathed: noise shaped band by band by x's own envelope."""
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(len(x))
    edges = np.geomspace(180, 9000, bands + 1)
    out = np.zeros_like(x)
    for lo, hi in zip(edges[:-1], edges[1:]):
        out += band(noise, lo, hi) * smooth(np.abs(band(x, lo, hi)), 0.012)
    return out


def reverb(x: np.ndarray, seconds: float, wet: float, decay: float, seed: int) -> np.ndarray:
    """A concrete room: a noise tail, darker as it dies."""
    rng = np.random.default_rng(seed)
    n = int(seconds * RATE)
    k = np.arange(n) / RATE
    ir = band(rng.standard_normal(n), 120, 5000) * np.exp(-k / (decay * 0.35)) \
        + band(rng.standard_normal(n), 80, 1400) * np.exp(-k / decay)
    ir[: int(0.015 * RATE)] *= np.linspace(0, 1, int(0.015 * RATE))
    ir /= np.sqrt((ir ** 2).sum())
    padded = np.concatenate([x, np.zeros(n)])
    tail = np.fft.irfft(np.fft.rfft(padded) * np.fft.rfft(ir, len(padded)), len(padded))
    return padded * (1 - wet) + tail * wet


def haunt(x: np.ndarray, seed: int, breath: float, swell: float, room: float) -> np.ndarray:
    x = band(x, 90, 9500)
    peak = max(np.abs(x).max(), 1e-9)
    b = whisper(x, seed)
    voice = x + breath * b / max(np.abs(b).max(), 1e-9) * peak
    if swell > 0:
        back = reverb(voice[::-1], 0.9, 1.0, 0.3, seed + 3)[::-1]
        pull = back[: int(0.9 * RATE)] * np.linspace(0.0, 1.0, int(0.9 * RATE)) ** 1.5
        voice = np.concatenate([swell * pull / max(np.abs(pull).max(), 1e-9) * peak, voice])
    return reverb(voice, room, 0.26, room * 0.3, seed + 2)


# --- ElevenLabs --------------------------------------------------------------------

def take_file(name: str, voice: str) -> pathlib.Path:
    line = LINES[name]
    ask = json.dumps([MODEL, VOICES[voice][0], line["spoken"], line["stability"]], ensure_ascii=False)
    return TAKES / f"{name}_{voice}_{hashlib.sha1(ask.encode()).hexdigest()[:8]}.wav"


def take(el, name: str, voice: str) -> np.ndarray:
    """Her line in `voice`, as asked (paid once, then read from art_source)."""
    path = take_file(name, voice)
    if not path.exists():
        from elevenlabs import VoiceSettings
        line = LINES[name]
        audio = el.text_to_speech.convert(
            VOICES[voice][0], text=line["spoken"], model_id=MODEL, output_format=f"pcm_{SOURCE_RATE}",
            seed=int(hashlib.sha1(name.encode()).hexdigest()[:8], 16),
            voice_settings=VoiceSettings(stability=line["stability"], similarity_boost=0.8))
        pcm = b"".join(audio)
        path.parent.mkdir(parents=True, exist_ok=True)
        with wave.open(str(path), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(SOURCE_RATE)
            f.writeframes(pcm)
        print(f"  {path.relative_to(ROOT).as_posix()}")
    with wave.open(str(path), "rb") as f:
        x = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(float) / 32768.0
    return np.interp(np.arange(0, len(x), SOURCE_RATE / RATE), np.arange(len(x)), x)


def write(path: pathlib.Path, data: np.ndarray, peak: float = 0.9) -> None:
    data = data - data.mean()
    data = data / max(np.abs(data).max(), 1e-9) * peak
    fade = int(0.01 * RATE)
    data[-fade:] *= np.linspace(1, 0, fade)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((np.clip(data, -1, 1) * 32767).astype("<i2").tobytes())


def ghost(el, name: str, voice: str) -> np.ndarray:
    line = LINES[name]
    return haunt(take(el, name, voice), int(hashlib.sha1(name.encode()).hexdigest()[:6], 16),
                 line["breath"], line["swell"], line["room"])


def paid_client():
    el = client()
    p = plan(el)
    if p["tier"] in FREE_TIERS:
        sys.exit("This account is on the free plan: its audio can't be used in a commercial game. Nothing made.")
    print(f"  plan {p['tier']}: {p['used']} of {p['limit']} credits used this month")
    return el, p


def audition() -> None:
    el, _ = paid_client()
    rows = []
    for name, line in LINES.items():
        cells = ""
        for voice in VOICES:
            out = AUDITION / voice / f"{name}.wav"
            write(out, ghost(el, name, voice), 0.95 if "get_out" in name else 0.88)
            cells += (f'<td><audio controls preload="none" src="{html.escape(out.relative_to(AUDITION).as_posix())}"></audio>'
                      f'<br><small>{html.escape(VOICES[voice][1])}{" (in the game)" if voice == PICK else ""}</small></td>')
        rows.append(f"<tr><td><b>{html.escape(name)}</b><br><small>{html.escape(line['spoken'])}</small></td>{cells}</tr>")
    page = ("<!DOCTYPE html><meta charset='utf-8'><title>Maya's ghost voice</title>"
            "<style>body{font:14px sans-serif;margin:2em}td{padding:8px;vertical-align:top;border-bottom:1px solid #ddd}"
            "small{color:#555}</style><h1>Maya's ghost: her three lines in each voice</h1>"
            "<p>Tell Claude the voice you want (tools/audio/gen_ghost_voices.py <code>PICK</code>).</p><table>"
            + "".join(rows) + "</table>")
    AUDITION.mkdir(parents=True, exist_ok=True)
    (AUDITION / "index.html").write_text(page, encoding="utf-8", newline="\n")
    print(f"  {(AUDITION / 'index.html').relative_to(ROOT).as_posix()}")
    paid_client()


def generate() -> None:
    el, p = paid_client()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    for name, line in LINES.items():
        data = ghost(el, name, PICK)
        write(OUT / f"{name}.wav", data, 0.95 if "get_out" in name else 0.88)
        raw = take_file(name, PICK)
        old = manifest.get(f"{name}.wav", {})
        made = old["date"] if old.get("source") == raw.name and old.get("date") else datetime.date.today().isoformat()
        manifest[f"{name}.wav"] = {
            "prompt": line["spoken"], "duration": round(len(data) / RATE, 2), "loop": False,
            "voice": VOICES[PICK][1], "voice_id": VOICES[PICK][0], "text_key": line["key"],
            "source": raw.name, "made_by": SOURCE, "model": MODEL,
            "path": f"res://assets/audio/sfx/{name}.wav", "plan": p["tier"], "date": made, "use": line["use"],
        }
        print(f"  assets/audio/sfx/{name}.wav  ({VOICES[PICK][1]})")
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")
    paid_client()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--audition", action="store_true")
    args = ap.parse_args()
    if args.audition:
        audition()
    else:
        generate()


if __name__ == "__main__":
    main()
