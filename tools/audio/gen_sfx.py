"""Sound effects made with ElevenLabs text-to-sound (owner's paid plan).

    python tools/audio/gen_sfx.py --audition      render every sound's variants
                                                  (docs/snapshots/sfx_audition_el/)
    python tools/audio/gen_sfx.py                 copy each sound's picked variant
                                                  into the game (renders it first if
                                                  the audition doesn't have it)
    python tools/audio/gen_sfx.py --check         offline: what tools/run_tests.py runs

What to make is in tools/audio/sfx_script.json: a prompt, a length and
whether it loops, per sound; `pick` is the variant the game uses. Owner, 5 Dec
2026: "we need to change the heavy breathing sounds, we need to add door
opening with a creak like in horror movies and also the sound for slamming the
door open". The key comes from the environment or the project's .env, as for
gen_voices.py (never printed).

A variant is rendered once and kept (the audition folder is git-ignored): its
file name carries a hash of what was asked, so changing a prompt, a length or
`take` makes new variants and never pays twice for the same one.
  assets/audio/sfx/<name>.wav            the game's copy of the picked variant
  assets/audio/sfx/sfx_manifest.json     per sound: prompt, model, variant, plan,
                                         date (its provenance)
"""
import argparse
import datetime
import hashlib
import html
import json
import pathlib
import shutil
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from gen_voices import FREE_TIERS, ROOT, client, plan  # noqa: E402

SCRIPT = ROOT / "tools" / "audio" / "sfx_script.json"
AUDIO = ROOT / "assets" / "audio"
OUT = AUDIO / "sfx"
MANIFEST = OUT / "sfx_manifest.json"
AUDITION = ROOT / "docs" / "snapshots" / "sfx_audition_el"


def load_script() -> dict:
    return json.loads(SCRIPT.read_text(encoding="utf-8"))


def game_file(script: dict, name: str) -> pathlib.Path:
    """Where the game's copy goes: assets/audio/<dir>/<name>.wav (`dir` defaults to sfx)."""
    return AUDIO / script["sounds"][name].get("dir", "sfx") / f"{name}.wav"


def variant_file(script: dict, name: str, n: int) -> pathlib.Path:
    s = script["sounds"][name]
    ask = json.dumps([script["model"], script["output_format"], s["prompt"], s["duration"], s["loop"],
                      s.get("prompt_influence"), s.get("take", 1), n], sort_keys=True)
    return AUDITION / name / f"{name}_{n}_{hashlib.sha1(ask.encode()).hexdigest()[:8]}.wav"


def render(el, script: dict, name: str, n: int) -> pathlib.Path:
    path = variant_file(script, name, n)
    if path.exists():
        return path
    s = script["sounds"][name]
    audio = el.text_to_sound_effects.convert(
        text=s["prompt"], duration_seconds=s["duration"], loop=s["loop"],
        prompt_influence=s.get("prompt_influence", 0.5), model_id=script["model"],
        output_format=script["output_format"])
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as f:
        for chunk in audio:
            f.write(chunk)
    print(f"  {path.relative_to(ROOT).as_posix()}")
    return path


def paid_client():
    el = client()
    p = plan(el)
    if p["tier"] in FREE_TIERS:
        sys.exit("This account is on the free plan: its audio can't be used in a commercial game. Nothing made.")
    print(f"  plan {p['tier']}: {p['used']} of {p['limit']} credits used this month")
    return el, p


def audition(script: dict) -> None:
    el, _ = paid_client()
    rows = []
    for name, s in script["sounds"].items():
        files = [render(el, script, name, n) for n in range(1, s["variants"] + 1)]
        cells = "".join(f'<td><audio controls preload="none" src="{html.escape(f.relative_to(AUDITION).as_posix())}">'
                        f"</audio><br><small>{n}{' (in the game)' if n == s['pick'] else ''}</small></td>"
                        for n, f in enumerate(files, 1))
        rows.append(f"<tr><td><b>{html.escape(name)}</b><br><small>{html.escape(s['prompt'])}</small></td>{cells}</tr>")
    page = ("<!DOCTYPE html><meta charset='utf-8'><title>Sound effects audition</title>"
            "<style>body{font:14px sans-serif;margin:2em}td{padding:8px;vertical-align:top;border-bottom:1px solid #ddd}"
            "small{color:#555}</style><h1>Sound effects (ElevenLabs), pick one per row</h1>"
            "<p>Tell Claude the number you want for each row (sfx_script.json, <code>pick</code>).</p><table>"
            + "".join(rows) + "</table>")
    (AUDITION / "index.html").write_text(page, encoding="utf-8", newline="\n")
    print(f"  {(AUDITION / 'index.html').relative_to(ROOT).as_posix()}")
    _, p = paid_client()


def generate(script: dict) -> None:
    el, p = paid_client()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    today = datetime.date.today().isoformat()
    for name, s in script["sounds"].items():
        src = render(el, script, name, s["pick"])
        dest = game_file(script, name)
        shutil.copyfile(src, dest)
        old = manifest.get(f"{name}.wav", {})
        made = old["date"] if old.get("source") == src.name and old.get("date") else today
        manifest[f"{name}.wav"] = {"prompt": s["prompt"], "duration": s["duration"], "loop": s["loop"],
                                   "prompt_influence": s.get("prompt_influence", 0.5), "take": s.get("take", 1),
                                   "variant": s["pick"], "source": src.name, "model": script["model"],
                                   "path": "res://" + dest.relative_to(ROOT).as_posix(),
                                   "plan": p["tier"], "date": made, "use": s["use"]}
        print(f"  {dest.relative_to(ROOT).as_posix()}  (variant {s['pick']})")
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent="\t", ensure_ascii=False) + "\n",
                        encoding="utf-8", newline="\n")
    paid_client()


def check(script: dict) -> int:
    """Offline (no key, no network)."""
    fails = 0

    def report(ok: bool, desc: str, details: str = "") -> None:
        nonlocal fails
        fails += 0 if ok else 1
        print(f"  {'ok  ' if ok else 'FAIL'}  {desc}" + (f"\n        {details}" if details and not ok else ""))

    print("[Sound effects]")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    names = list(script["sounds"])
    missing = [n for n in names if not game_file(script, n).exists()
               or not game_file(script, n).with_name(f"{n}.wav.import").exists()]
    report(not missing, f"every sound effect in sfx_script.json ({len(names)}) is in the game and imported",
           ", ".join(missing))
    stale = [n for n in names if manifest.get(f"{n}.wav", {}).get("source") != variant_file(script, n, script["sounds"][n]["pick"]).name
             or manifest.get(f"{n}.wav", {}).get("prompt") != script["sounds"][n]["prompt"]]
    report(not stale, "each is the variant sfx_script.json picks, for its current prompt (rerun gen_sfx.py)",
           ", ".join(stale))
    unproven = [n for n in names if not all(manifest.get(f"{n}.wav", {}).get(k) for k in ("model", "plan", "date"))]
    report(not unproven, "every one says how it was made (model, plan, date)", ", ".join(unproven))
    free = [n for n in names if manifest.get(f"{n}.wav", {}).get("plan") in FREE_TIERS]
    report(not free, "every one was made on a paid plan (commercial use)", ", ".join(free))
    print(("PASS" if fails == 0 else "FAIL") + f" - {fails} failure(s)")
    return fails


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--audition", action="store_true")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    script = load_script()
    if args.check:
        sys.exit(check(script))
    if args.audition:
        audition(script)
    else:
        generate(script)


if __name__ == "__main__":
    main()
