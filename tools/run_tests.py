"""Runs every automated check and prints the consolidated report (testing spec F).

    python tools/run_tests.py

Environment overrides: GODOT (console binary), BLENDER (blender.exe).
Writes test_reports/latest.md. Exit code 0 only if every category passes.

Rules (from docs/testing_requirements.md):
  * Never report success without running: each suite is executed here.
  * A crash, hang (timeout), non-zero exit or any "SCRIPT ERROR" is a FAIL,
    even if the individual checks printed "ok".
  * SKIP lines (features not built yet) are listed, never counted as passes.

Every suite's full output is kept in test_reports/raw/<suite>.log (overwritten
by the next run), so a crash that prints nothing in the report can be read.
"""
import json
import os
import pathlib
import re
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", r"C:\Users\subhr\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe")
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")
SPEC = "tests/specs/architecture_kit.json"            # used for the validator self-test
SPECS = sorted(f"tests/specs/{p.name}" for p in (ROOT / "tests" / "specs").glob("*.json"))
REPORTS = ROOT / "test_reports"


def godot_scene(scene, part=None):
    return [GODOT, "--headless", "--path", str(ROOT), f"res://tests/{scene}.tscn"] + (["--", f"--part={part}"] if part else [])


def blender_audit(spec):
    return [BLENDER, "--background", "--factory-startup", "--python",
            str(ROOT / "tools/blender/validate_assets.py"), "--", spec]


CATEGORIES = [
    ("BLENDER ASSET AUDIT", [(f"asset audit: {pathlib.Path(s).stem}", blender_audit(s), 300) for s in SPECS]),
    ("GODOT IMPORT", [("project import", [GODOT, "--headless", "--path", str(ROOT), "--editor", "--quit"], 600)]),
    ("GLB IMPORT TESTS", [("glb import", godot_scene("glb_import_test"), 300)]),
    ("COLLISION TESTS", [("kit corridor", godot_scene("kit_architecture_test"), 300),
                         # Its parts do not need one another (TestSuite.wanted()). The
                         # audits run ZFightAudit over building and street (2.6M triangles).
                         ("building: audits", godot_scene("building_test", "audits"), 1200),
                         ("building: rooms", godot_scene("building_test", "rooms"), 600),
                         ("building: walks", godot_scene("building_test", "walks"), 600),
                         ("building: flats", godot_scene("building_test", "flats"), 600),
                         ("street (Scene 0)", godot_scene("street_test"), 1200)]),
    ("GAMEPLAY UNIT TESTS", [("unit: him, the doors, the story", godot_scene("unit_test", "him"), 600),
                             ("unit: figures, dogs, mannequins", godot_scene("unit_test", "figures"), 600),
                             ("unit: things, sounds, the HUD", godot_scene("unit_test", "things"), 600),
                             ("phone + arrival (Scene 0)", godot_scene("prologue_test"), 600),
                             ("saved progress: every checkpoint", godot_scene("save_test"), 600),
                             ("main menu, pause menu and back", godot_scene("menu_test"), 300),
                             ("voices: every spoken line recorded",
                              [sys.executable, str(ROOT / "tools/audio/gen_voices.py"), "--check"], 120),
                             ("sound effects: made on a paid plan, picked take in the game",
                              [sys.executable, str(ROOT / "tools/audio/gen_sfx.py"), "--check"], 120),
                             ("footsteps: every gait and surface, level and cut on the foot",
                              [sys.executable, str(ROOT / "tools/audio/gen_steps.py"), "--check"], 120),
                             ("his heart: two sounds a beat, deep, heard on small speakers",
                              [sys.executable, str(ROOT / "tools/audio/gen_heart.py"), "--check"], 120)]),
    ("STORY REGRESSION", [("Phase 0 sandbox", godot_scene("phase0_smoke_test"), 300),
                          ("generator controls", godot_scene("generator_test"), 60),
                          ("building playthrough", godot_scene("building_playthrough_test"), 600),
                          ("vent: rushing the return", godot_scene("chase_test", "vent"), 300),
                          ("405: caught, and hidden", godot_scene("chase_test", "305"), 600),
                          ("the hunt in the basement: dying and the restart", godot_scene("chase_test", "basement"), 600),
                          ("the flooded room: caught, and the cold", godot_scene("chase_test", "water"), 600),
                          ("down from 407: caught, and the restart", godot_scene("chase_test", "flight"), 600)]),
]

LINE = re.compile(r"^  (ok|FAIL|SKIP)  (.*)$")


def run(label, cmd, timeout):
    """Returns dict(ok, fail, skip, failures[(desc, details)], skips, error)."""
    start = time.time()
    try:
        proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True,
                              encoding="utf-8", errors="replace", timeout=timeout)
        out, code, error = proc.stdout + proc.stderr, proc.returncode, None
    except subprocess.TimeoutExpired as exc:
        out = (exc.stdout or b"").decode("utf-8", "replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
        code, error = None, f"HUNG: no result after {timeout}s"
    result = {"label": label, "ok": 0, "fail": 0, "skip": 0, "failures": [], "skips": [],
              "error": error, "seconds": time.time() - start}
    lines = out.splitlines()
    for i, line in enumerate(lines):
        m = LINE.match(line)
        if m:
            kind, desc = m.groups()
            if kind == "ok":
                result["ok"] += 1
            elif kind == "SKIP":
                result["skip"] += 1
                result["skips"].append(desc)
            else:
                result["fail"] += 1
                details = []
                for nxt in lines[i + 1:]:
                    if nxt.startswith("        "):
                        details.append(nxt.strip())
                    else:
                        break
                result["failures"].append((desc, details))
    script_errors = [l.strip() for l in lines if "SCRIPT ERROR" in l or "Parse Error" in l]
    if script_errors and not result["error"]:
        result["error"] = "script errors: " + " | ".join(script_errors[:3])
    if code not in (0, None) and not result["error"] and result["fail"] == 0:
        result["error"] = f"exited with code {code} but reported no failures"
    raw = REPORTS / "raw" / (re.sub(r"[^a-z0-9]+", "_", label.lower()).strip("_") + ".log")
    raw.parent.mkdir(parents=True, exist_ok=True)
    raw.write_text(f"exit code: {code}\n{out}", encoding="utf-8", newline="\n")
    if result["error"]:
        result["error"] += f" (output kept in {raw.relative_to(ROOT).as_posix()})"
    return result


def blender_selftest():
    """The audit must FAIL on a deliberately wrong spec, or it proves nothing."""
    spec = json.loads((ROOT / SPEC).read_text(encoding="utf-8"))
    spec["pieces"]["Wall_1m"]["bounds"][1][0] = 1.1
    spec["pieces"]["Wall_1m"]["materials"] = ["plaster_painted"]
    REPORTS.mkdir(exist_ok=True)
    bad = REPORTS / "_selftest_spec.json"
    bad.write_text(json.dumps(spec), encoding="utf-8")
    proc = subprocess.run(blender_audit(str(bad.relative_to(ROOT))), cwd=ROOT, capture_output=True,
                          text=True, encoding="utf-8", errors="replace", timeout=300)
    caught = proc.returncode != 0 and "FAIL  Wall_1m" in proc.stdout
    bad.unlink(missing_ok=True)
    (REPORTS / "blender_asset_audit__selftest_spec.md").unlink(missing_ok=True)
    return caught


def main() -> int:
    REPORTS.mkdir(exist_ok=True)
    summary, report = [], ["# Test report", "", time.strftime("%Y-%m-%d %H:%M"), ""]
    overall_ok = True
    for category, suites in CATEGORIES:
        results = [run(label, cmd, timeout) for label, cmd, timeout in suites]
        if category == "BLENDER ASSET AUDIT":
            caught = blender_selftest()
            results[0]["ok" if caught else "fail"] += 1
            if not caught:
                results[0]["failures"].append(("validator self-test: a wrong spec was NOT caught", []))
        fails = sum(r["fail"] for r in results)
        errors = [r for r in results if r["error"]]
        oks = sum(r["ok"] for r in results)
        skips = sum(r["skip"] for r in results)
        status = "PASS" if fails == 0 and not errors else "FAIL"
        overall_ok &= status == "PASS"
        extra = f" ({oks} checks" + (f", {skips} skipped" if skips else "") + (f", {fails} failed" if fails else "") + ")"
        summary.append(f"{category + ':':<22} {status}{extra}")
        report += [f"## {category}: {status}", ""]
        for r in results:
            report.append(f"- **{r['label']}**: {r['ok']} ok, {r['fail']} failed, {r['skip']} skipped ({r['seconds']:.0f}s)")
            if r["error"]:
                report.append(f"  - **ERROR**: {r['error']}")
            for desc, details in r["failures"]:
                report.append(f"  - FAIL: {desc}")
                report += [f"    - {d}" for d in details]
            for desc in r["skips"]:
                report.append(f"  - SKIP: {desc}")
        report.append("")
        print(summary[-1], flush=True)
        for r in results:
            for desc, details in r["failures"]:
                print(f"    FAIL  [{r['label']}] {desc}")
                for d in details:
                    print(f"          {d}")
            if r["error"]:
                print(f"    ERROR [{r['label']}] {r['error']}")
    (REPORTS / "latest.md").write_text("\n".join(report) + "\n", encoding="utf-8", newline="\n")
    print(f"\n{'ALL PASS' if overall_ok else 'FAILURES - see test_reports/latest.md'}")
    return 0 if overall_ok else 1


if __name__ == "__main__":
    sys.exit(main())
