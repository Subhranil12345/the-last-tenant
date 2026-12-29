"""Download the CC0 Poly Haven models used by the interior kit (flat 307),
the urban kit (street: covered car, utility boxes, electric cables), the
clutter kit (corridors, landings, lobby, basement) and the household kit
(the other flats the player may walk into).

Usage (from the project root):
    python tools/models/fetch_polyhaven_models.py [kit ...]     (default: every kit)

For every model of a kit:
  1. The glTF source (.gltf + .bin + JPG textures) is downloaded into
     art_source/polyhaven/<asset id>/ (not imported by Godot) and checked
     against Poly Haven's md5 sums. Existing, matching files are skipped.
  2. Each glTF material's textures are copied into the project's texture
     library as assets/textures/<material>/<material>_{albedo,normal,orm}.jpg
     (Poly Haven's "arm" map = Godot's ORM layout: R ambient occlusion,
     G roughness, B metallic; normal maps are the OpenGL ("nor_gl") variant).
     Three things are put right on the way, because the JPG glTF export loses
     them:
       - alpha: the separate opacity/alpha map is packed into the albedo (PNG);
         a stencil (bristles, holes: CUTOUT_MATERIALS) becomes alpha scissor,
         a film (glass) stays alpha blended
       - a roughness-only map is rebuilt as ORM, so it is not read as metal
       - art_source/texture_overrides/<material>_albedo.png, if there is one,
         replaces the model's own albedo (the photo frame ships a blank card;
         ours comes from tools/textures/make_photos.py)
  3. A library material assets/materials/kit/<material>.tres is written. The
     kit import plugin swaps it in for any imported surface whose Blender
     material has the same name, so the model textures live in one place and
     are tuned in Godot like the rest of the kit (the GLB carries no images).

tools/blender/build_interior_kit.py then turns the sources into kit pieces
(`-- urban` builds the urban kit).

Material names: "<asset id>" when the model has one material, otherwise
"<asset id>_<glTF material name>", lower-cased snake_case. The Blender build
script uses the same function (material_name) so the names always agree.

All Poly Haven assets are CC0 (public domain): free for commercial use, no
attribution required. We still record the sources in
assets/models/<kit>/CREDITS.md.
"""
import hashlib
import json
import pathlib
import re
import shutil
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / "art_source" / "polyhaven"
TEXTURES = ROOT / "assets" / "textures"
MATERIALS = ROOT / "assets" / "materials" / "kit"
OVERRIDES = ROOT / "art_source" / "texture_overrides"
HEADERS = {"User-Agent": "asset-fetch"}

# Kit piece -> (Poly Haven asset id, texture resolution). Hero props the
# player inspects up close (the bed the necklace lies under, the haunted
# TV) get 2k textures; furniture seen across the room gets 1k.
INTERIOR_MODELS = {
    "Bed_IronCot": ("old_bed_frame", "2k"),
    "Nightstand_Painted": ("painted_wooden_nightstand", "1k"),
    "Cabinet_Painted": ("painted_wooden_cabinet_02", "1k"),
    "Chair_Monobloc": ("plastic_monobloc_chair_01", "1k"),
    "Bench_Painted": ("painted_wooden_bench", "1k"),
    "Table_Small": ("small_wooden_table_01", "1k"),
    "TV_CRT": ("television_02", "2k"),
    "Fan_Ceiling": ("ceiling_fan", "1k"),
    "Clock_Wall": ("wall_clock", "1k"),
}
# The street (Scene 0): the parked car under a dust cover (Poly Haven has no
# CC0 Indian hatchback; a car left covered for months suits the colony), the
# grey utility boxes at pole feet, and the cable set's junction boxes and
# coils (split into pieces by the build script).
URBAN_MODELS = {
    "Car_Covered": ("covered_car", "2k"),
    "Utility_Box_Single": ("utility_box_01", "1k"),
    "Utility_Box_Double": ("utility_box_02", "1k"),
    "Cable_Set": ("modular_electric_cables", "1k"),
    # Street trees (owner, 3 Dec 2026: "the trees need to be remodelled"): no
    # CC0 neem exists; the jacaranda, common on Indian streets too, scaled
    # down to a mature street tree (build_interior_kit.py SCALES).
    "Tree_Jacaranda": ("jacaranda_tree", "1k"),
}
# Common-area clutter (corridors, landings, lobby, basement): the things
# people leave outside their doors in an old Indian apartment block, plus a
# few that are just wrong to find there (an empty wheelchair, crutches).
# All seen by torchlight at walking distance: 1k.
CLUTTER_MODELS = {
    "Wheelchair_Old": ("wheelchair_01", "1k"),
    "Crutches": ("vintage_crutches_01", "1k"),
    "LPG_Cylinder": ("small_lpg_tank", "1k"),
    "Carton": ("cardboard_box_01", "1k"),
    "Crate_Plastic": ("plastic_crate_02", "1k"),
    "Trashbag": ("trashbag", "1k"),
    "Broom": ("wooden_broom", "1k"),
    "Ladder_Wooden": ("wooden_ladder", "1k"),
    "Frame_Photo": ("hanging_picture_frame_01", "1k"),
    "Shoe_Rack": ("painted_wooden_shelves", "1k"),
    "Pot_Clay": ("planter_pot_clay", "1k"),
    "Stool_Painted": ("painted_wooden_stool", "1k"),
    "Water_Can": ("plastic_jerrycan", "1k"),
    "Cement_Bag": ("cement_bag", "1k"),
    "Chair_Wooden": ("painted_wooden_chair_01", "1k"),
    # The watchman's desk in the lobby (owner, 3 Dec 2026: a wooden table and
    # the painted chair instead of the grey boxes).
    "Table_Wooden": ("wooden_table_02", "1k"),
}
# Household things for the flats the player may walk into besides 307 (the
# optional flats, docs/interior_expansion_plan.md): what a family leaves
# behind. Seen by torchlight across a room: 1k. The standing photo frame is
# picked up and looked at (2k); its print is ours, like the hanging frame's.
HOUSEHOLD_MODELS = {
    "Daybed_Cane": ("vintage_day_bed", "1k"),
    "Sofa_Painted": ("painted_wooden_sofa", "1k"),
    "Chair_Rocking": ("Rockingchair_01", "1k"),
    "Bookshelf_Worn": ("wooden_bookshelf_worn", "1k"),
    "Suitcase_Set": ("vintage_suitcase", "1k"),             # a pair; only the plain one is built
    "Frame_Standing": ("standing_picture_frame_01", "2k"),
    "Clock_Alarm": ("alarm_clock_01", "1k"),
    "Kettle_Old": ("vintage_electric_kettle", "1k"),
    "Pot_Brass_Lidded": ("brass_pot_01", "1k"),
    "Pot_Brass_Open": ("brass_pot_02", "1k"),
    "Pan_Brass": ("brass_pan_01", "1k"),
    "Bottle_Gallon": ("plastic_bottle_gallon", "1k"),
    "Basket_Wicker": ("wicker_basket_01", "1k"),
    "Board_Cutting": ("wooden_cutting_board", "1k"),
    # Flat 203, where a repair was left half done: what a workman carries and
    # what a household fights damp with. The clipboard is picked up and
    # looked at (2k).
    "Toolbox_Metal": ("metal_toolbox", "1k"),
    "Wrench_Pipe": ("pipe_wrench", "1k"),
    "Bottle_Bleach": ("bleach_bottle", "1k"),
    "Dustpan": ("dustpan", "1k"),
    "Boots_Rubber": ("rubber_boots", "1k"),
    "Shelves_Steel": ("steel_frame_shelves_01", "1k"),
    "Clipboard": ("clipboard", "2k"),
    # Flat 305, where somebody was living until very lately: a desk to work
    # at, a flask, a lantern for the power cuts. The notebook is picked up
    # and looked at (2k).
    "Desk_Metal": ("metal_office_desk", "1k"),
    "Notebook_Set": ("binder_notebook", "2k"),
    "Lantern_Kerosene": ("Lantern_01", "1k"),
    "Thermos_Plastic": ("plastic_thermos", "1k"),
    # Flat 303, where every seat in the place stands in a ring: four more
    # kinds of seat, and what they were set round (picked up and looked at: 2k).
    "Chair_Painted_Tall": ("painted_wooden_chair_02", "1k"),
    "Chair_School": ("SchoolChair_01", "1k"),
    "Stool_Workshop": ("metal_stool_02", "1k"),
    "Stool_Wooden": ("wooden_stool_01", "1k"),
    "Player_Cassette": ("portable_cassette_player", "2k"),
}
KITS = {"interior": INTERIOR_MODELS, "urban": URBAN_MODELS, "clutter": CLUTTER_MODELS, "household": HOUSEHOLD_MODELS}

# Library materials whose alpha is a stencil (holes, bristles), though the
# glTF calls them alpha blended. Written as alpha scissor instead: a stencil
# sorts correctly and casts shadows, which alpha blending does neither of.
# Films (picture glass, the clock's glass) are not listed and stay blended.
CUTOUT_MATERIALS = {"plastic_crate_02", "wooden_broom_bristles"}
# Materials of a fetched model that no kit piece uses: not copied into the
# library. (The second suitcase of the pair is covered in travel stickers;
# the boots come as a clean pair and a muddy pair, and the muddy one is built.)
# The canopy uses a baked atlas. The cable kit only supplies junction boxes.
SKIP_MATERIALS = {"vintage_suitcase_02", "rubber_boots", "jacaranda_tree_leaves", "modular_electric_cables"}
MODELS = {piece: model for models in KITS.values() for piece, model in models.items()}


def snake(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")


def material_name(asset_id: str, gltf_material: str, material_count: int) -> str:
    """Library name for a glTF material of a Poly Haven model."""
    if material_count == 1:
        return snake(asset_id)
    name = snake(gltf_material)
    return name if name.startswith(snake(asset_id)) else f"{snake(asset_id)}_{name}"


def fetch_json(url: str) -> dict:
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        return json.load(r)


def download(url: str, dest: pathlib.Path, md5: str) -> bool:
    """Downloads url to dest unless a file with the right md5 is there.
    Returns False if the download doesn't match Poly Haven's checksum."""
    if dest.exists() and hashlib.md5(dest.read_bytes()).hexdigest() == md5:
        return True
    dest.parent.mkdir(parents=True, exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        data = r.read()
    if hashlib.md5(data).hexdigest() != md5:
        print(f"  CHECKSUM MISMATCH {url}")
        return False
    dest.write_bytes(data)
    print(f"  {dest.relative_to(ROOT)}  ({len(data) // 1024} KB)")
    return True


def fetch_source(asset_id: str, resolution: str, files: dict) -> pathlib.Path | None:
    """Downloads the glTF bundle; returns the .gltf path (None on failure)."""
    entry = files["gltf"][resolution]["gltf"]
    folder = SOURCES / asset_id
    gltf_path = folder / f"{asset_id}.gltf"
    ok = download(entry["url"], gltf_path, entry["md5"])
    for rel, inc in entry.get("include", {}).items():
        ok &= download(inc["url"], folder / rel, inc["md5"])
    return gltf_path if ok else None


def texture_uri(gltf: dict, ref: dict | None) -> str | None:
    if not ref:
        return None
    return gltf["images"][gltf["textures"][ref["index"]]["source"]]["uri"]


def opacity_map(asset_id: str, gltf: dict, mat: dict, resolution: str, files: dict) -> pathlib.Path | None:
    """The glTF exports carry JPG base colour maps, which have no alpha, so an
    alpha-blended or masked material (picture glass, broom bristles, the holes
    of a crate) would render solid. Poly Haven publishes the alpha separately;
    returns it downloaded, or None if the model has none.

    Which map it is: Blender's exporter names a merged colour + alpha image
    "<colour map>-<alpha map>" (e.g. "wooden_broom_bristles_diff-
    wooden_broom_bristles_alpha"), so the second half names the file. The
    fallbacks are the usual "<part>_opacity", then the model's one alpha map
    for everything, which Poly Haven lists as "opacity" or "Alpha": the glass
    of a photo frame or a clock shares the body's colour map and its alpha.
    (The API's capitals vary, so the names are compared in lower case.)"""
    keys = []
    ref = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if ref:
        merged = gltf["images"][gltf["textures"][ref["index"]]["source"]].get("name", "")
        if "-" in merged:
            keys.append(merged.split("-", 1)[1].removeprefix(asset_id).strip("_"))
    part = snake(mat.get("name", "")).removeprefix(snake(asset_id)).strip("_")
    keys += [f"{part}_opacity" if part else "opacity", "opacity", "alpha"]
    listed = {name.lower(): name for name in files}
    for key in dict.fromkeys(k.lower() for k in keys):
        entry = files.get(listed.get(key, ""), {}).get(resolution, {}).get("jpg")
        if entry:
            dest = SOURCES / asset_id / "textures" / f"{asset_id}_{key}_{resolution}.jpg"
            return dest if download(entry["url"], dest, entry["md5"]) else None
    return None


def bake_orm(path: pathlib.Path, pbr: dict) -> None:
    """A metallicRoughness map that is not Poly Haven's packed AO/rough/metal
    'arm' file is a roughness-only map: grey in every channel. ORMMaterial3D
    reads blue as metal and has no factors, so the grey would turn the surface
    part metal. Rebuilds the file as ORM: no occlusion, green = roughness,
    blue = metal, each times its glTF factor."""
    from PIL import Image
    source = Image.open(path).convert("RGB")
    rough_factor, metal_factor = pbr.get("roughnessFactor", 1.0), pbr.get("metallicFactor", 1.0)
    rough = source.getchannel("G").point(lambda v: round(v * rough_factor))
    metal = source.getchannel("B").point(lambda v: round(v * metal_factor))
    Image.merge("RGB", (Image.new("L", source.size, 255), rough, metal)).save(path, quality=95)


def write_material(name: str, folder: str, mat: dict, albedo_ext: str | None, has_normal: bool, has_orm: bool,
                   cutout: bool = False) -> None:
    """ORMMaterial3D using the model's own UVs (no triplanar, no UV scale).
    cutout: the alpha is a stencil (CUTOUT_MATERIALS), whatever the glTF says.
    Emissive and KHR specular/transmission extras are not carried over: the
    only emitter (the ceiling fan's lamp) is off once the power is cut, and
    glass is approximated with alpha blending."""
    tex = f"res://assets/textures/{folder}/{folder}"
    pbr = mat.get("pbrMetallicRoughness", {})
    lines = [f'[gd_resource type="ORMMaterial3D" format=3]', ""]
    if albedo_ext:
        lines.append(f'[ext_resource type="Texture2D" path="{tex}_albedo.{albedo_ext}" id="1_albedo"]')
    if has_orm:
        lines.append(f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="2_orm"]')
    if has_normal:
        lines.append(f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="3_normal"]')
    lines += ["", "[resource]", f'resource_name = "{name}"']
    alpha = mat.get("alphaMode", "OPAQUE")
    if alpha == "MASK" or cutout:
        lines += ["transparency = 2", f"alpha_scissor_threshold = {mat.get('alphaCutoff', 0.5):g}"]
    elif alpha == "BLEND":
        lines.append("transparency = 1")
    if mat.get("doubleSided"):
        lines.append("cull_mode = 2")
    factor = pbr.get("baseColorFactor", [1, 1, 1, 1])
    lines.append("albedo_color = Color(%g, %g, %g, %g)" % tuple(factor))
    if albedo_ext:
        lines.append('albedo_texture = ExtResource("1_albedo")')
    if has_orm:
        lines.append('orm_texture = ExtResource("2_orm")')
    else:   # no packed map: use the glTF scalar factors
        lines += [f"roughness = {pbr.get('roughnessFactor', 1.0):g}", f"metallic = {pbr.get('metallicFactor', 0.0):g}"]
    if has_normal:
        lines += ["normal_enabled = true", 'normal_texture = ExtResource("3_normal")']
    MATERIALS.mkdir(parents=True, exist_ok=True)
    (MATERIALS / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def share_glass_maps(names: list[str]) -> None:
    """Reuse matching surface maps within a model, keeping glass opacity separate."""
    for name in names:
        if not name.endswith("_glass"):
            continue
        base = name.removesuffix("_glass")
        if base == "lantern_01":
            base = "lantern_01_brass"
        if base not in names:
            continue
        material = MATERIALS / f"{name}.tres"
        text = material.read_text(encoding="utf-8")
        for channel in ("normal", "orm"):
            source = TEXTURES / base / f"{base}_{channel}.jpg"
            copy = TEXTURES / name / f"{name}_{channel}.jpg"
            old = f"res://assets/textures/{name}/{copy.name}"
            if old in text and source.exists() and source.read_bytes() == copy.read_bytes():
                text = text.replace(old, f"res://assets/textures/{base}/{source.name}")
                copy.unlink()
        material.write_text(text, encoding="utf-8", newline="\n")


def build_library(asset_id: str, gltf_path: pathlib.Path, resolution: str, files: dict) -> list[str]:
    """Copies the textures into assets/textures/ and writes the .tres for
    every material of the model. Returns the library material names."""
    gltf = json.loads(gltf_path.read_text(encoding="utf-8"))
    materials = gltf.get("materials", [])
    names = []
    for mat in materials:
        name = material_name(asset_id, mat.get("name", asset_id), len(materials))
        if name in SKIP_MATERIALS:
            continue
        pbr = mat.get("pbrMetallicRoughness", {})
        albedo = texture_uri(gltf, pbr.get("baseColorTexture"))
        normal = texture_uri(gltf, mat.get("normalTexture"))
        orm = texture_uri(gltf, pbr.get("metallicRoughnessTexture"))
        occlusion = texture_uri(gltf, mat.get("occlusionTexture"))
        if albedo is None and "baseColorFactor" not in pbr:
            raise SystemExit(f"{asset_id}: material '{mat.get('name')}' has no base colour")
        if orm and occlusion and occlusion != orm:
            raise SystemExit(f"{asset_id}: '{mat.get('name')}' has separate AO and roughness/metal maps "
                             "(not the packed 'arm' layout this script expects)")
        out = TEXTURES / name
        out.mkdir(parents=True, exist_ok=True)
        for suffix, uri in (("albedo", albedo), ("normal", normal), ("orm", orm)):
            if uri:
                shutil.copyfile(gltf_path.parent / uri, out / f"{name}_{suffix}.jpg")
        if orm and "_arm_" not in orm:
            bake_orm(out / f"{name}_orm.jpg", pbr)
        override = OVERRIDES / f"{name}_albedo.png"
        if albedo and override.exists():   # our own picture in place of the model's
            from PIL import Image
            Image.open(override).convert("RGB").save(out / f"{name}_albedo.jpg", quality=92)
            print(f"  {name}: albedo from {override.relative_to(ROOT)}")
        albedo_ext = "jpg" if albedo else None
        masked = albedo and mat.get("alphaMode", "OPAQUE") != "OPAQUE"
        opacity = opacity_map(asset_id, gltf, mat, resolution, files) if masked else None
        if opacity:   # pack the alpha into the albedo (PNG)
            from PIL import Image
            rgba = Image.open(out / f"{name}_albedo.jpg").convert("RGBA")
            rgba.putalpha(Image.open(opacity).convert("L").resize(rgba.size))
            rgba.save(out / f"{name}_albedo.png")
            for stale in (out / f"{name}_albedo.jpg", out / f"{name}_albedo.jpg.import"):
                stale.unlink(missing_ok=True)
            albedo_ext = "png"
        elif name in CUTOUT_MATERIALS:
            raise SystemExit(f"{asset_id}: '{name}' is listed as a cut-out but no alpha map was found")
        write_material(name, name, mat, albedo_ext, normal is not None, orm is not None,
                       name in CUTOUT_MATERIALS)
        names.append(name)
    share_glass_maps(names)
    return names


def main() -> int:
    kits = sys.argv[1:] or list(KITS)
    unknown = [kit for kit in kits if kit not in KITS]
    if unknown:
        raise SystemExit(f"unknown kit {unknown}; choose from {list(KITS)}")
    return sum(fetch_kit(kit, KITS[kit]) for kit in kits)


def fetch_kit(kit: str, models: dict) -> int:
    builder = "tools/blender/build_interior_kit.py" + ("" if kit == "interior" else f" -- {kit}")
    rows = [f"# {kit.capitalize()} kit credits", "",
            "All models are CC0 (public domain) from [Poly Haven](https://polyhaven.com/models): free for",
            "commercial use, no attribution required. Built into kit pieces by",
            f"`{builder}` (re-pivoted, cleaned, collision added).", "",
            "| Kit piece | Poly Haven model | Authors | Library materials |", "|---|---|---|---|"]
    failures = 0
    for piece, (asset_id, resolution) in models.items():
        print(f"{piece}: {asset_id} ({resolution})")
        files = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
        gltf_path = fetch_source(asset_id, resolution, files)
        if gltf_path is None:
            failures += 1
            continue
        names = build_library(asset_id, gltf_path, resolution, files)
        info = fetch_json(f"https://api.polyhaven.com/info/{asset_id}")
        authors = ", ".join(info.get("authors", {}).keys())
        rows.append(f"| `{piece}` | [{info.get('name', asset_id)}](https://polyhaven.com/a/{asset_id}) | "
                    f"{authors} | {', '.join(f'`{n}`' for n in dict.fromkeys(names))} |")
    credits = ROOT / "assets" / "models" / kit / "CREDITS.md"
    credits.parent.mkdir(parents=True, exist_ok=True)
    credits.write_text("\n".join(rows) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {credits.relative_to(ROOT)}")
    return failures


if __name__ == "__main__":
    sys.exit(main())
