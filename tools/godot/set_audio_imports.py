"""Makes every *_loop.wav under assets/audio/ import as a seamless loop.

Run after the files have been imported once (so .import files exist), then
run the headless import again so Godot reimports them:
  python tools/godot/set_audio_imports.py
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
LOOP = {"edit/loop_mode": "2", "edit/loop_begin": "0", "edit/loop_end": "-1"}   # 2 = forward


def main() -> None:
    changed = 0
    for import_file in sorted((ROOT / "assets" / "audio").rglob("*_loop.wav.import")):
        text = original = import_file.read_text(encoding="utf-8")
        for key, value in LOOP.items():
            pattern = re.compile(rf"^{re.escape(key)}=.*$", re.M)
            text = pattern.sub(f"{key}={value}", text) if pattern.search(text) else text.rstrip("\n") + f"\n{key}={value}\n"
        if text != original:
            import_file.write_text(text, encoding="utf-8", newline="\n")
            changed += 1
    print(f"updated {changed} audio import file(s)")


if __name__ == "__main__":
    main()
