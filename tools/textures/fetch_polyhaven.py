"""Download the project's CC0 PBR texture sets from Poly Haven.

Usage (from the project root):
    python tools/textures/fetch_polyhaven.py

Each entry maps our material name -> Poly Haven asset id. Files land in
assets/textures/<name>/ as:
    <name>_albedo.jpg   base colour
    <name>_normal.jpg   normal map, OpenGL convention (what Godot expects)
    <name>_orm.jpg      packed R=ambient occlusion, G=roughness, B=metallic
                        (Poly Haven's "arm" map == Godot's ORM layout)

All Poly Haven assets are CC0 (public domain): free for commercial use, no
attribution required. We still record the source in assets/textures/CREDITS.md.
Existing files are skipped, so re-running only fetches what's missing.
"""
import json
import pathlib
import sys
import urllib.request

RESOLUTION = "2k"

# material name -> (Poly Haven id, albedo tint RGB, world-triplanar?[, reuse folder])
#  - world-triplanar: architecture surfaces; the texture is projected in world
#    space so it flows across modular pieces with no seams.
#  - otherwise: the mesh's own UVs (Blender kit UVs are in metres).
# Texture repeat = the texture's real-world size from Poly Haven (≈2 m each).
#  - reuse folder: a tinted variant of a set we already have (no download),
#    e.g. the kerb paint stripes reuse the concrete texture.
TEXTURES = {
    "plaster_painted": ("painted_plaster_wall", (0.93, 0.89, 0.80), True),   # faded cream distemper
    "plaster_dado_teal": ("blue_plaster_weathered", (1.0, 1.0, 1.0), True),
    "floor_tiles_beige": ("interior_tiles", (1.0, 1.0, 1.0), True),
    "ceiling_plaster": ("white_stucco", (0.92, 0.91, 0.88), True),
    "concrete_rough": ("chipped_concrete", (1.0, 1.0, 1.0), True),
    "wood_dark_varnished": ("dark_wood", (0.85, 0.80, 0.75), False),
    "iron_painted_rusty": ("rusty_metal_04", (1.0, 1.0, 1.0), False),
    # Street kit (Scene 0)
    "road_asphalt": ("asphalt_02", (0.92, 0.9, 0.88), True),                # worn, cracked
    "pavement_pavers": ("concrete_pavers", (0.95, 0.92, 0.88), True),        # I-shaped interlocking "paver blocks"
    "kerb_paint_yellow": ("chipped_concrete", (1.0, 0.82, 0.35), True, "concrete_rough"),
    "kerb_paint_black": ("chipped_concrete", (0.25, 0.25, 0.25), True, "concrete_rough"),
    # Facade kit: exterior cement plaster in the pastel colours of Indian
    # residential streets (tinted reuse of the painted plaster set).
    "plaster_ext_cream": ("painted_plaster_wall", (0.95, 0.86, 0.66), True, "plaster_painted"),
    "plaster_ext_pink": ("painted_plaster_wall", (0.93, 0.72, 0.66), True, "plaster_painted"),
    "plaster_ext_blue": ("painted_plaster_wall", (0.68, 0.80, 0.88), True, "plaster_painted"),
    "plaster_ext_mint": ("painted_plaster_wall", (0.74, 0.87, 0.74), True, "plaster_painted"),
}
MATERIALS_OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "materials" / "kit"

MAPS = {  # our suffix -> Poly Haven map key
    "albedo": "Diffuse",
    "normal": "nor_gl",
    "orm": "arm",
}

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
HEADERS = {"User-Agent": "texture-fetch"}


def fetch_json(url: str) -> dict:
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        return json.load(r)


def download(url: str, dest: pathlib.Path) -> None:
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        dest.write_bytes(r.read())


def write_godot_material(name: str, tint: tuple, triplanar: bool, size_m: float, folder: str) -> None:
    """Writes assets/materials/kit/<name>.tres. The kit import plugin assigns
    it to any imported surface whose Blender material has the same name."""
    tex = f"res://assets/textures/{folder}/{folder}"
    scale = round(1.0 / size_m, 4)
    lines = [
        '[gd_resource type="ORMMaterial3D" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="1_albedo"]',
        f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="2_orm"]',
        f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="3_normal"]',
        "",
        "[resource]",
        f'resource_name = "{name}"',
        "albedo_color = Color(%g, %g, %g, 1)" % tint,
        'albedo_texture = ExtResource("1_albedo")',
        'orm_texture = ExtResource("2_orm")',
        "normal_enabled = true",
        'normal_texture = ExtResource("3_normal")',
        f"uv1_scale = Vector3({scale}, {scale}, {scale})",
    ]
    if triplanar:
        lines += ["uv1_triplanar = true", "uv1_world_triplanar = true"]
    MATERIALS_OUT.mkdir(parents=True, exist_ok=True)
    (MATERIALS_OUT / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main() -> int:
    credits = ["# Texture credits", "", "All textures are CC0 from [Poly Haven](https://polyhaven.com).", "",
               "| Material | Poly Haven asset |", "|---|---|"]
    failures = 0
    for name, (asset_id, tint, triplanar, *reuse) in TEXTURES.items():
        info = fetch_json(f"https://api.polyhaven.com/info/{asset_id}")
        size_m = (info.get("dimensions") or [2000])[0] / 1000.0
        write_godot_material(name, tint, triplanar, size_m, reuse[0] if reuse else name)
        if reuse:
            credits.append(f"| `{name}` | [{asset_id}](https://polyhaven.com/a/{asset_id}) (tinted `{reuse[0]}`) |")
            continue
        folder = OUT / name
        folder.mkdir(parents=True, exist_ok=True)
        files = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
        for suffix, key in MAPS.items():
            dest = folder / f"{name}_{suffix}.jpg"
            if dest.exists():
                continue
            try:
                url = files[key][RESOLUTION]["jpg"]["url"]
            except KeyError:
                print(f"  MISSING {asset_id}: {key} {RESOLUTION} jpg")
                failures += 1
                continue
            download(url, dest)
            print(f"  {dest.relative_to(ROOT)}  ({dest.stat().st_size // 1024} KB)")
        credits.append(f"| `{name}` | [{asset_id}](https://polyhaven.com/a/{asset_id}) |")
    (OUT / "CREDITS.md").write_text("\n".join(credits) + "\n", encoding="utf-8", newline="\n")
    return failures


if __name__ == "__main__":
    sys.exit(main())
