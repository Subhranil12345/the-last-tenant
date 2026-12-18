"""Sets correct 3D import settings on every texture under assets/textures/.

Godot's defaults suit UI images, not 3D surfaces. For kit textures we want:
  compress/mode=2          VRAM compressed (small on the GPU, fast)
  mipmaps/generate=true    no shimmering at a distance
  compress/normal_map=1    on *_normal.* files (correct compression for normals)
  detect_3d/compress_to=0  already handled, don't let Godot re-guess
  (a texture imported lossless, compress/mode=0, is left as it is: the
  decals, photographs and printed papers keep their fine detail)
  compress/high_quality=true  on colour maps (BC7, not BC1: BC1's 4x4 blocks
                           banded the dark walls; owner, 18 Dec 2026: "improve
                           the graphics the textures"). Normal and ORM maps
                           keep their own compression.

Run after new textures have been imported once (so .import files exist), then
re-open the project or run the headless import; Godot reimports changed files:
  python tools/godot/set_texture_imports.py
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
NOT_COLOUR = re.compile(r"_(normal|orm|rough|roughness|ao|height|arm|disp|metal|mask)\.", re.IGNORECASE)
SETTINGS = {
    "compress/mode": "2",
    "mipmaps/generate": "true",
    "detect_3d/compress_to": "0",
}


def main() -> None:
    changed = 0
    for import_file in sorted((ROOT / "assets" / "textures").rglob("*.import")):
        text = import_file.read_text(encoding="utf-8")
        if re.search(r"^compress/mode=0$", text, flags=re.MULTILINE):
            continue        # imported lossless on purpose (decals, photographs, printed papers): keep it
        wanted = dict(SETTINGS)
        if "_normal." in import_file.name:
            wanted["compress/normal_map"] = "1"
        if not NOT_COLOUR.search(import_file.name[:-len(".import")]):
            wanted["compress/high_quality"] = "true"
        new = text
        for key, value in wanted.items():
            new = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", new, flags=re.MULTILINE)
        if new != text:
            import_file.write_text(new, encoding="utf-8", newline="\n")
            changed += 1
    print(f"updated {changed} texture import file(s)")


if __name__ == "__main__":
    main()
