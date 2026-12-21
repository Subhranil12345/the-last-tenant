"""Voices the game's subtitled lines with ElevenLabs (owner, 5 Dec 2026: "with
eleven labs ofcourse we finally give voice with the right suitable emotional
aspect to it that we are currently showing subtitles for"; Starter plan,
commercial use).

    python tools/audio/gen_voices.py --status        plan, credits used, lines voiced / to voice
    python tools/audio/gen_voices.py --list-voices   library voices that could play each part
    python tools/audio/gen_voices.py --audition ID [ID ...] --part ""|"Puja (distant)"
                                                     the part's audition lines in each voice ->
                                                     docs/snapshots/voice_audition/ (git-ignored)
    python tools/audio/gen_voices.py --dry-run       what it would voice, and the characters
    python tools/audio/gen_voices.py                 voices every line that is new or changed
    python tools/audio/gen_voices.py --check         offline test for tools/run_tests.py: every
                                                     spoken line plays its current recording
    python tools/audio/gen_voices.py --index-only    rewrites voice_index.tres from the recordings
                                                     there are (no key, nothing voiced)

Needs `pip install elevenlabs` (not for --check). The key: ELEVENLABS_API_KEY
from the environment, or from the project's .env (git-ignored; written by
`npx @elevenlabs/cli onboard init`). It is never printed.

Lines: every DialogueLine (.tscn/.tres under levels/, props/, story/,
interaction/, player/, ui/; not the Phase 0 sandbox's copies) that is spoken,
i.e. not a [sound caption]. One recording per (speaker, text), so a line used
in two scenes is voiced once. A keyed line uses the Japanese text table for
speech and its English subtitle for lookup. Maya's three positioned takes
are supplied separately by gen_ghost_voices.py, not played twice.
Cast and delivery: tools/audio/voice_script.json. Who plays each speaker; per
line, the ElevenLabs v4 audio tags that set its emotion (sent in front of the
text, never shown in the subtitle), an optional stability, and an optional
`take` (bump it for another performance of the same line).

Writes:
  assets/audio/voice/<part>_<line>_<take>.mp3   <line>: hash of speaker and text;
                                                <take>: hash of everything sent
  assets/audio/voice/voice_index.tres           VoiceIndex: "<speaker>|<text>" -> the
                                                line's current recording (what the game plays)
  assets/audio/voice/voice_manifest.json        per recording: speaker, text, tags, voice,
                                                model, settings, seed, the plan it was made
                                                on, date, characters charged
A recording is never overwritten or deleted: recasting or redirecting a line
makes a new file, and going back to an earlier voice reuses the old one for
free. --status lists recordings no line plays any more (delete them by hand).
"""
import argparse
import datetime
import hashlib
import html
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tools" / "audio" / "voice_script.json"
OUT = ROOT / "assets" / "audio" / "voice"
INDEX = OUT / "voice_index.tres"
MANIFEST = OUT / "voice_manifest.json"
AUDITION = ROOT / "docs" / "snapshots" / "voice_audition"
SEARCH = ("levels", "props", "story", "interaction", "player", "ui")
TEXT_TABLE = ROOT / "story" / "text" / "text_table.json"
JAPANESE = json.loads(TEXT_TABLE.read_text(encoding="utf-8"))["strings"]
# These play spatially through MayaGhost.cry(), never again on the narration bus.
GHOST_TAKES = {"line.maya.stop": "maya_stop", "line.maya.get_out": "maya_get_out",
               "line.maya.cant_stay": "maya_cant_stay"}
STR = r'"((?:[^"\\]|\\.)*)"'
FREE_TIERS = ("free",)


def load_key() -> None:
    """ELEVENLABS_API_KEY into the environment from the project's .env, if it
    isn't there already (the SDK reads it from the environment)."""
    if os.environ.get("ELEVENLABS_API_KEY"):
        return
    env = ROOT / ".env"
    if env.exists():
        for raw in env.read_text(encoding="utf-8").splitlines():
            name, _, value = raw.strip().partition("=")
            if name.strip() == "ELEVENLABS_API_KEY" and value.strip():
                os.environ["ELEVENLABS_API_KEY"] = value.strip().strip('"').strip("'")
                return
    sys.exit("No ELEVENLABS_API_KEY: run `npx -y @elevenlabs/cli@latest onboard init` in the project folder.")


def client():
    load_key()
    from elevenlabs import ElevenLabs                      # only after the key is in the environment
    return ElevenLabs()


def unescape(s: str) -> str:
    return s.replace('\\"', '"').replace("\\\\", "\\")


def escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"')


def collect_lines() -> dict:
    """{(speaker, text): [where it is used]} for every spoken DialogueLine."""
    found = {}
    for top in SEARCH:
        for f in sorted(list((ROOT / top).rglob("*.tscn")) + list((ROOT / top).rglob("*.tres"))):
            if "sandbox" in f.parts:
                continue                                      # the Phase 0 sandbox: copies of the building's lines
            s = f.read_text(encoding="utf-8", errors="ignore")
            ids = set(re.findall(r'\[ext_resource type="Script" path="res://story/dialogue_line.gd" id="([^"]+)"\]', s))
            if not ids:
                continue
            for m in re.finditer(r'\[sub_resource type="Resource" id="([^"]+)"\]\n(.*?)(?=\n\[|\Z)', s, re.S):
                body = m.group(2)
                sm = re.search(r'script = ExtResource\("([^"]+)"\)', body)
                if not sm or sm.group(1) not in ids:
                    continue
                t = re.search(r"^text = " + STR, body, re.M)
                sp = re.search(r"^speaker = " + STR, body, re.M)
                text = unescape(t.group(1)) if t else ""
                if not text.strip() or text.lstrip().startswith("["):
                    continue                                  # a sound caption, never spoken
                draft = re.search(r"^metadata/draft = ", body, re.M) is not None
                key = (unescape(sp.group(1)) if sp else "", text)
                if key[0] == "Maya" and any(JAPANESE[k]["en"] == text for k in GHOST_TAKES):
                    continue
                found.setdefault(key, []).append(f"{f.relative_to(ROOT).as_posix()}::{m.group(1)}" + (" (DRAFT)" if draft else ""))
    return found


def line_key(speaker: str, text: str) -> str:
    return hashlib.sha1(f"{speaker}\n{text}".encode("utf-8")).hexdigest()[:12]


def part_slug(speaker: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", speaker.lower()).strip("_") or "him"


def request(script: dict, speaker: str, text: str) -> dict:
    """What a line is sent as (voice, text with its tags, settings, seed) and
    the file that recording is kept in."""
    cast = script["cast"].get(speaker) or script["cast"][""]
    direction = script["lines"].get(text, {})
    spoken = text
    if not speaker and "key" in direction:
        entry = JAPANESE[direction["key"]]
        if entry["en"] != text or not entry["ja"].strip():
            raise ValueError(f"Check the Japanese script for {text}")
        cast = script["cast"]["Japanese investigator"]
        spoken = entry["ja"]
    tags = direction.get("tags", "")
    take = int(direction.get("take", 1))
    key = line_key(speaker, text)
    req = {
        "voice_id": cast.get("voice_id"),
        "voice_name": cast.get("voice_name"),
        "model": script["model"],
        "tags": tags,
        "spoken": f"{tags} {spoken}".strip(),
        "stability": direction.get("stability", cast.get("stability", 0.4)),
        "similarity_boost": cast.get("similarity_boost", 0.8),
        "seed": int(hashlib.sha1(f"{key}:{take}".encode("utf-8")).hexdigest()[:8], 16),
        "take": take,
        "directed": bool(direction),
    }
    sent = json.dumps([req[k] for k in ("voice_id", "model", "spoken", "stability", "similarity_boost", "seed")])
    req["file"] = f"{part_slug(speaker)}_{key}_{hashlib.sha1(sent.encode('utf-8')).hexdigest()[:8]}.mp3"
    return req


def render(el, script: dict, req: dict, path: pathlib.Path) -> int:
    """One TTS request to `path`; returns the characters it was charged."""
    from elevenlabs import VoiceSettings
    response = el.text_to_speech.with_raw_response.convert(
        req["voice_id"], text=req["spoken"], model_id=req["model"], output_format=script["output_format"],
        seed=req["seed"], voice_settings=VoiceSettings(stability=req["stability"], similarity_boost=req["similarity_boost"]))
    with response as raw:
        data = b"".join(raw.data)
        charged = int(raw.headers.get("x-character-count", len(req["spoken"])))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return charged


def plan(el) -> dict:
    sub = el.user.subscription.get()
    return {"tier": sub.tier, "used": sub.character_count, "limit": sub.character_limit}


def load_manifest() -> dict:
    return json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}


def save_manifest(manifest: dict) -> None:
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")


def current(script: dict, lines: dict, manifest: dict) -> dict:
    """{(speaker, text): file} for every line whose current recording exists."""
    out = {}
    for speaker, text in lines:
        file = request(script, speaker, text)["file"]
        if file in manifest and (OUT / file).exists():
            out[(speaker, text)] = file
    return out


def write_index(script: dict, lines: dict, manifest: dict) -> None:
    """VoiceIndex resource: every line in use that has its current recording."""
    entries = sorted(current(script, lines, manifest).items())
    out = ['[gd_resource type="Resource" script_class="VoiceIndex" load_steps=%d format=3]' % (len(entries) + 2), "",
           '[ext_resource type="Script" path="res://story/voice_index.gd" id="1_index"]']
    for i, (_, file) in enumerate(entries, start=2):
        out.append(f'[ext_resource type="AudioStream" path="res://assets/audio/voice/{file}" id="{i}_line"]')
    out += ["", "[resource]", 'script = ExtResource("1_index")']
    body = ",\n".join('"%s": ExtResource("%d_line")' % (escape(f"{speaker}|{text}"), i)
                      for i, ((speaker, text), _) in enumerate(entries, start=2))
    out.append("lines = {\n" + body + "\n}" if entries else "lines = {}")
    INDEX.parent.mkdir(parents=True, exist_ok=True)
    INDEX.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"  {INDEX.relative_to(ROOT).as_posix()}: {len(entries)} of {len(lines)} lines voiced")


def read_index() -> dict:
    """{"speaker|text": file} as the game will load it."""
    if not INDEX.exists():
        return {}
    s = INDEX.read_text(encoding="utf-8")
    paths = {i: p for p, i in re.findall(r'\[ext_resource type="AudioStream" path="res://assets/audio/voice/([^"]+)" id="([^"]+)"\]', s)}
    return {unescape(k): paths.get(i, "?") for k, i in re.findall(STR + r': ExtResource\("([^"]+)"\)', s)}


def todo(script: dict, lines: dict, manifest: dict) -> list:
    """Lines with no recording of what they would be sent as now."""
    have = current(script, lines, manifest)
    return [(s, t, request(script, s, t)) for (s, t) in sorted(lines) if (s, t) not in have]


def status(script: dict) -> None:
    lines = collect_lines()
    manifest = load_manifest()
    pending = todo(script, lines, manifest)
    undirected = [t for (s, t) in lines if t not in script["lines"]]
    used = set(current(script, lines, manifest).values())
    unused = sorted(f for f in manifest if f not in used)
    print(f"{len(lines)} spoken lines ({sum(len(t) for (_, t) in lines)} characters), "
          f"{len(lines) - len(pending)} voiced, {len(pending)} to voice "
          f"({sum(len(r['spoken']) for (_, _, r) in pending)} characters with their tags)")
    for speaker, cast in script["cast"].items():
        print(f"  part {speaker or '(him)'!r}: {cast.get('voice_name') or 'NOT CAST'} {cast.get('voice_id') or ''}")
    if undirected:
        print(f"  no direction yet ({len(undirected)}): " + " | ".join(undirected))
    if unused:
        print(f"  recordings no line plays any more ({len(unused)}): " + ", ".join(unused))
    p = plan(client())
    print(f"  plan {p['tier']}: {p['used']} of {p['limit']} credits used this month")


def list_voices(script: dict) -> None:
    el = client()
    searches = {
        "": dict(gender="male", age="young", accent="indian", language="en"),
        "Puja (distant)": dict(gender="female", age="young", accent="indian", language="en"),
    }
    for part, filters in searches.items():
        print(f"== {part or '(him)'}: {script['cast'][part]['role']}")
        seen = set()
        for use_case in ("characters_animation", "narrative_story", None):
            res = el.voices.get_shared(page_size=12, use_cases=use_case, **filters) if use_case else \
                el.voices.get_shared(page_size=12, **filters)
            for v in res.voices:
                if v.voice_id in seen:
                    continue
                seen.add(v.voice_id)
                extra = " CUSTOM RATE" if ((v.rate or 1.0) != 1.0 or v.fiat_rate) else ""         # 1.0: the standard price
                print(f"  {v.voice_id}  {v.name[:40]:40} age={v.age} accent={v.accent} use={v.use_case} "
                      f"desc={v.descriptive} used_by={v.cloned_by_count} notice={v.notice_period}d{extra}")
                print(f"      {(v.description or '').strip()[:160]}")


def audition(script: dict, part: str, voice_ids: list) -> None:
    """The part's audition lines, with their directions, in each voice."""
    el = client()
    lib = {}
    for vid in voice_ids:
        res = el.voices.get_shared(page_size=5, search=vid)
        for v in res.voices:
            lib[v.voice_id] = v
    folder = AUDITION / part_slug(part)
    charged = 0
    for vid in voice_ids:
        v = lib.get(vid)
        name = v.name if v else vid                       # library voices speak by ID: no need to add them to My Voices
        for n, text in enumerate(script["audition"][part], start=1):
            req = request(script, part, text)
            req["voice_id"] = vid
            path = folder / f"{part_slug(name)}_{vid}_{n}.mp3"
            if not path.exists():
                charged += render(el, script, req, path)
                print(f"  {path.relative_to(ROOT).as_posix()}")
    write_audition_page(script)
    p = plan(el)
    print(f"  charged {charged} characters; plan {p['tier']}: {p['used']} of {p['limit']} used")


def write_audition_page(script: dict) -> None:
    rows = ['<!DOCTYPE html><html><head><meta charset="utf-8"><title>Voice audition</title><style>',
            "body{font-family:system-ui,sans-serif;max-width:1100px;margin:2rem auto;padding:0 1rem;background:#16181c;color:#e6e6e6}",
            "h2{border-bottom:1px solid #333;padding-bottom:.3rem;margin-top:2rem}td{padding:.25rem .5rem;vertical-align:middle}",
            "th{text-align:left;color:#aaa;font-weight:normal;font-size:.85rem}audio{width:180px;height:32px}</style></head><body>",
            "<h1>The Last Tenant: voice audition</h1>",
            "<p>Each row is one ElevenLabs library voice reading the same lines, with the delivery directions in "
            "tools/audio/voice_script.json (in brackets: sent to ElevenLabs, never shown). Puja's cry is dry here: "
            "in the game it plays through the VoiceDistant bus (muffled, two floors up). Pick one voice per part, "
            "or ask for others.</p>"]
    for part, texts in script["audition"].items():
        folder = AUDITION / part_slug(part)
        files = sorted(folder.glob("*.mp3")) if folder.exists() else []
        voices = {}
        for f in files:
            m = re.match(r"(.+)_([A-Za-z0-9]{20})_(\d+)\.mp3$", f.name)
            if m:
                voices.setdefault((m.group(1), m.group(2)), {})[int(m.group(3))] = f.relative_to(AUDITION).as_posix()
        rows.append(f"<h2>{html.escape(script['cast'][part]['role'])}</h2><table><tr><th>Voice</th>")
        for t in texts:
            rows.append(f"<th>{html.escape(request(script, part, t)['spoken'])}</th>")
        rows.append("</tr>")
        for (name, vid), takes in sorted(voices.items()):
            rows.append(f"<tr><td>{html.escape(name)}<br><small>{vid}</small></td>")
            for n in range(1, len(texts) + 1):
                src = takes.get(n)
                rows.append(f'<td><audio controls preload="none" src="{html.escape(src)}"></audio></td>' if src else "<td></td>")
            rows.append("</tr>")
        rows.append("</table>")
    rows.append("</body></html>")
    AUDITION.mkdir(parents=True, exist_ok=True)
    (AUDITION / "index.html").write_text("\n".join(rows) + "\n", encoding="utf-8", newline="\n")
    print(f"  {(AUDITION / 'index.html').relative_to(ROOT).as_posix()}")


def generate(script: dict, dry_run: bool) -> None:
    lines = collect_lines()
    manifest = load_manifest()
    pending = todo(script, lines, manifest)
    uncast = sorted({s for (s, _, r) in pending if not r["voice_id"]})
    print(f"{len(pending)} lines to voice, {sum(len(r['spoken']) for (_, _, r) in pending)} characters with their tags")
    for speaker, text, req in pending:
        print(f"  [{speaker or 'him'}] {req['spoken']}" + ("" if req["directed"] else "   (no direction)"))
    if dry_run:
        return
    if uncast:
        sys.exit(f"Not cast yet: {uncast}. Pick voices from the audition, then set voice_id in {SCRIPT.name}.")
    if pending:
        el = client()
        p = plan(el)
        if p["tier"] in FREE_TIERS:
            sys.exit("This account is on the free plan: its audio can't be used in a commercial game. Nothing voiced.")
        today = datetime.date.today().isoformat()
        for speaker, text, req in pending:
            charged = render(el, script, req, OUT / req["file"])
            manifest[req["file"]] = {
                "speaker": speaker, "text": text, "tags": req["tags"], "spoken": req["spoken"],
                "voice_id": req["voice_id"], "voice_name": req["voice_name"], "model": req["model"],
                "stability": req["stability"], "similarity_boost": req["similarity_boost"], "seed": req["seed"],
                "take": req["take"], "plan": p["tier"], "date": today, "characters": charged,
                "used_in": lines[(speaker, text)]}
            save_manifest(manifest)                       # after every line, so a stop loses nothing paid for
            print(f"  {req['file']}: {charged} characters")
        p = plan(el)
        print(f"  plan {p['tier']}: {p['used']} of {p['limit']} credits used this month")
    write_index(script, lines, manifest)


def check(script: dict) -> int:
    """Offline (no key, no network): what tools/run_tests.py runs."""
    fails = 0

    def report(ok: bool, desc: str, details: list = ()) -> None:
        nonlocal fails
        print(f"  {'ok  ' if ok else 'FAIL'}  {desc}")
        if not ok:
            fails += 1
            for d in list(details)[:12]:
                print(f"        {d}")

    print("[Voices]")
    lines = collect_lines()
    manifest = load_manifest()
    if not any(c.get("voice_id") for c in script["cast"].values()):
        print("  SKIP  every spoken line has its recording (no part is cast yet in tools/audio/voice_script.json)")
        return 0
    have = current(script, lines, manifest)
    ghost = OUT.parent / "sfx"
    report(all((ghost / f"{take}.wav").is_file() and (ghost / f"{take}.wav.import").is_file()
               for take in GHOST_TAKES.values()), "Maya's spatial Japanese takes are present and imported")
    missing = [f"[{s or 'him'}] {t}" for (s, t) in sorted(lines) if (s, t) not in have]
    report(not missing, f"every other spoken line ({len(lines)}) has a recording of its current text and direction",
           missing)
    index = read_index()
    expected = {f"{s}|{t}": f for (s, t), f in have.items()}
    wrong = [f"{k}: index plays {index.get(k)}, should be {f}" for k, f in sorted(expected.items()) if index.get(k) != f]
    wrong += [f"{k}: no line says this any more" for k in sorted(index) if k not in expected]
    report(not wrong, "voice_index.tres plays exactly those recordings (rerun gen_voices.py)", wrong)
    report(not [k for k in index if k.partition("|")[2].lstrip().startswith("[")], "no sound caption is voiced")
    gone = [f for f in index.values() if not (OUT / f).exists() or not (OUT / f"{f}.import").exists()]
    report(not gone, "every recording the index plays is on disk and imported", gone)
    used = [manifest.get(f, {}) for f in index.values()]
    vague = [f for f, m in zip(index.values(), used) if not all(m.get(k) for k in ("voice_id", "model", "plan", "date"))]
    report(not vague, "every recording says how it was made (voice, model, plan, date)", vague)
    free = [f for f, m in zip(index.values(), used) if m.get("plan") in FREE_TIERS]
    report(not free, "every recording was made on a paid plan (commercial use)", free)
    undirected = [f"[{s or 'him'}] {t}" for (s, t) in sorted(lines) if t not in script["lines"]]
    report(not undirected, "every spoken line has a delivery direction in voice_script.json", undirected)
    print(f"{'PASS' if fails == 0 else 'FAIL'} - {fails} failure(s)")
    return fails


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--list-voices", action="store_true")
    ap.add_argument("--audition", nargs="+", metavar="VOICE_ID")
    ap.add_argument("--part", default="")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--index-only", action="store_true",
                    help="rewrite voice_index.tres from the recordings there are (no key, nothing voiced)")
    args = ap.parse_args()
    script = json.loads(SCRIPT.read_text(encoding="utf-8"))
    if args.check:
        sys.exit(check(script))
    if args.index_only:
        write_index(script, collect_lines(), load_manifest())
        return
    if args.status:
        status(script)
    elif args.list_voices:
        list_voices(script)
    elif args.audition:
        audition(script, args.part, args.audition)
    else:
        generate(script, args.dry_run)


if __name__ == "__main__":
    main()
