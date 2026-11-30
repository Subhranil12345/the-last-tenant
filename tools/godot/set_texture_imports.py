"""Sets correct 3D import settings on every texture under assets/textures/.

Godot's defaults suit UI images, not 3D surfaces. For kit textures we want:
  compress/mode=2          VRAM compressed (small on the GPU, fast)
  mipmaps/generate=true    no shimmering at a distance
  compress/normal_map=1    on *_normal.* files (correct compression for normals)
  detect_3d/compress_to=0  already handled, don't let Godot re-guess

Run after new textures have been imported once (so .import files exist), then
re-open the project or run the headless import; Godot reimports changed files:
  python tools/godot/set_texture_imports.py
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
SETTINGS = {
    "compress/mode": "2",
    "mipmaps/generate": "true",
    "detect_3d/compress_to": "0",
}


def main() -> None:
    changed = 0
    for import_file in sorted((ROOT / "assets" / "textures").rglob("*.import")):
        text = import_file.read_text(encoding="utf-8")
        wanted = dict(SETTINGS)
        if "_normal." in import_file.name:
            wanted["compress/normal_map"] = "1"
        new = text
        for key, value in wanted.items():
            new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.MULTILINE)
        if new != text:
            import_file.write_text(new, encoding="utf-8", newline="\n")
            changed += 1
    print(f"updated {changed} texture import file(s)")


if __name__ == "__main__":
    main()
