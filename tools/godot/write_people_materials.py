"""Writes the people's Godot materials (assets/materials/kit/<name>.tres) for
the MetaHuman rebuild (owner, 12 Dec 2026). The kit import plugin
(addons/kit_import) gives every surface of a GLB the library material named
like its Blender material, so these names are the ones the Blender builds
give (tools/blender/build_protagonist.py, build_maya.py, ...).

    python tools/godot/write_people_materials.py

Kinds:
  skin    assets/shaders/ghost_skin.gdshader with the character's 4K maps
          (tools/textures/make_people_maps.py); nothing of the ghost
  eyes    wet eyes: clear coat over the iris map
  teeth   the teeth map, a little rough
  hair    assets/shaders/people_hair.gdshader (cards: hair, brows, lashes)
  cloth   assets/shaders/people_cloth.gdshader over a Poly Haven fabric
          (assets/textures/cloth_*; tools/textures/fetch_polyhaven.py)
  plain   a flat StandardMaterial3D (the zip)
"""
import pathlib
import re

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
KIT = ROOT / "assets" / "materials" / "kit"
PEOPLE = "res://assets/textures/people"


def fabric(folder: str) -> tuple[float, float]:
    """(repeats per metre, mean brightness) of a Poly Haven fabric set."""
    tres = (KIT / f"{folder}.tres").read_text(encoding="utf-8")
    scale = float(re.search(r"uv1_scale = Vector3\(([\d.]+)", tres).group(1))
    image = Image.open(ROOT / "assets" / "textures" / folder / f"{folder}_albedo.jpg").convert("RGB")
    image.thumbnail((256, 256))
    a = np.asarray(image).astype(np.float32) / 255.0
    lum = (a @ np.array([0.2126, 0.7152, 0.0722])).mean()
    return scale, float(lum)


def write(name: str, lines: list[str]) -> None:
    (KIT / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"  {name}.tres")


def colour(c) -> str:
    return "Color(%g, %g, %g, 1)" % tuple(c)


GHOST = {"tint": (0.66, 0.7, 0.76), "desaturate": 0.65, "brightness": 0.72, "rim": 0.15, "sss": 0.15}


def skin(name: str, prefix: str, part: str, doc: str, sss: float = 0.35, ghost: bool = False) -> None:
    g = GHOST if ghost else {"tint": (1, 1, 1), "desaturate": 0.0, "brightness": 1.0, "rim": 0.0, "sss": sss}
    write(name, [
        '[gd_resource type="ShaderMaterial" format=3]', "",
        '[ext_resource type="Shader" path="res://assets/shaders/ghost_skin.gdshader" id="1_shader"]',
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{prefix}_{part}_albedo.jpg" id="2_albedo"]',
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{prefix}_{part}_normal.png" id="3_normal"]',
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{prefix}_{part}_rough.png" id="4_rough"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
        'shader_parameter/albedo_texture = ExtResource("2_albedo")',
        f"shader_parameter/tint = {colour(g['tint'])}", f"shader_parameter/desaturate = {g['desaturate']:g}",
        "shader_parameter/whiten = 0.0", f"shader_parameter/brightness = {g['brightness']:g}",
        # ghost_skin multiplies the roughness map by roughness x 1.7: 0.588 reads the map as it is.
        "shader_parameter/roughness = 0.588",
        "shader_parameter/rim_color = Color(0.55, 0.65, 0.8, 1)", f"shader_parameter/rim_strength = {g['rim']:g}",
        "shader_parameter/rim_power = 3.0", "shader_parameter/glow = 0.0",
        'shader_parameter/normal_texture = ExtResource("3_normal")', "shader_parameter/normal_strength = 1.0",
        'shader_parameter/roughness_texture = ExtResource("4_rough")', "shader_parameter/use_roughness_texture = true",
        "shader_parameter/pore_strength = 0.0",
        f"shader_parameter/sss_strength = {g['sss']:g}",
        f'metadata/_doc = "{doc}"'])


def eyes(name: str, texture: str, doc: str) -> None:
    write(name, [
        '[gd_resource type="StandardMaterial3D" format=3]', "",
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{texture}" id="1_albedo"]', "",
        "[resource]", f'resource_name = "{name}"', 'albedo_texture = ExtResource("1_albedo")',
        "roughness = 0.12", "clearcoat_enabled = true", "clearcoat = 1.0", "clearcoat_roughness = 0.03",
        f'metadata/_doc = "{doc}"'])


def teeth(name: str, texture: str, doc: str) -> None:
    write(name, [
        '[gd_resource type="StandardMaterial3D" format=3]', "",
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{texture}" id="1_albedo"]', "",
        "[resource]", f'resource_name = "{name}"', 'albedo_texture = ExtResource("1_albedo")',
        "albedo_color = Color(0.85, 0.83, 0.8, 1)", "roughness = 0.32",
        f'metadata/_doc = "{doc}"'])


def hair(name: str, texture: str, doc: str, tint=(1, 1, 1), roughness: float = 0.42, cut: float = 0.33,
         anisotropy: float = 0.65) -> None:
    write(name, [
        '[gd_resource type="ShaderMaterial" format=3]', "",
        '[ext_resource type="Shader" path="res://assets/shaders/people_hair.gdshader" id="1_shader"]',
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{texture}" id="2_albedo"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
        'shader_parameter/albedo_texture = ExtResource("2_albedo")',
        f"shader_parameter/tint = {colour(tint)}", f"shader_parameter/roughness = {roughness:g}",
        f"shader_parameter/alpha_cut = {cut:g}", f"shader_parameter/anisotropy_amount = {anisotropy:g}",
        f'metadata/_doc = "{doc}"'])


def cloth(name: str, folder: str, doc: str, tint=(1, 1, 1), keep: bool = False, wet: float = 0.0,
          roughness: float = 1.0, variation: float = 1.0, normal: float = 1.0, specular: float = 0.5) -> None:
    scale, mean = fabric(folder)
    tex = f"res://assets/textures/{folder}/{folder}"
    write(name, [
        '[gd_resource type="ShaderMaterial" format=3]', "",
        '[ext_resource type="Shader" path="res://assets/shaders/people_cloth.gdshader" id="1_shader"]',
        f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="2_albedo"]',
        f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="3_orm"]',
        f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="4_normal"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
        'shader_parameter/albedo_texture = ExtResource("2_albedo")',
        'shader_parameter/orm_texture = ExtResource("3_orm")',
        'shader_parameter/normal_texture = ExtResource("4_normal")',
        f"shader_parameter/uv_scale = {scale:g}", f"shader_parameter/tint = {colour(tint)}",
        f"shader_parameter/keep_colour = {'true' if keep else 'false'}",
        f"shader_parameter/texture_mean = {mean:.4f}", f"shader_parameter/variation = {variation:g}",
        f"shader_parameter/roughness_scale = {roughness:g}", f"shader_parameter/normal_strength = {normal:g}",
        f"shader_parameter/wet = {wet:g}", f"shader_parameter/specular_amount = {specular:g}",
        f'metadata/_doc = "{doc}"'])


def ghost_eyes(name: str, texture: str, doc: str) -> None:
    """Milky, dead eyes (bible 3.1): the iris drained and whitened."""
    write(name, [
        '[gd_resource type="ShaderMaterial" format=3]', "",
        '[ext_resource type="Shader" path="res://assets/shaders/ghost_skin.gdshader" id="1_shader"]',
        f'[ext_resource type="Texture2D" path="{PEOPLE}/{texture}" id="2_albedo"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
        'shader_parameter/albedo_texture = ExtResource("2_albedo")',
        "shader_parameter/tint = Color(0.84, 0.85, 0.87, 1)", "shader_parameter/desaturate = 1.0",
        "shader_parameter/whiten = 0.35", "shader_parameter/brightness = 1.0", "shader_parameter/roughness = 0.12",
        "shader_parameter/rim_strength = 0.0", f'metadata/_doc = "{doc}"'])


def ghost_cloth(name: str, doc: str, cloth_colour, grime: float, stain: float) -> None:
    """assets/shaders/ghost_cloth.gdshader (grime toward the hem, stains) over
    the linen fabric."""
    scale, _ = fabric("cloth_linen")
    tex = "res://assets/textures/cloth_linen/cloth_linen"
    write(name, [
        '[gd_resource type="ShaderMaterial" format=3]', "",
        '[ext_resource type="Shader" path="res://assets/shaders/ghost_cloth.gdshader" id="1_shader"]',
        f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="2_albedo"]',
        f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="3_normal"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
        'shader_parameter/albedo_texture = ExtResource("2_albedo")',
        'shader_parameter/normal_texture = ExtResource("3_normal")',
        f"shader_parameter/uv_scale = {scale:g}", f"shader_parameter/cloth = {colour(cloth_colour)}",
        "shader_parameter/grime = Color(0.3, 0.27, 0.22, 1)", "shader_parameter/stain = Color(0.42, 0.34, 0.25, 1)",
        f"shader_parameter/grime_amount = {grime:g}", "shader_parameter/hem_height = 0.6",
        f"shader_parameter/stain_amount = {stain:g}", f'metadata/_doc = "{doc}"'])


def plain(name: str, doc: str, tint, roughness: float, metallic: float = 0.0) -> None:
    write(name, ['[gd_resource type="StandardMaterial3D" format=3]', "", "[resource]",
                 f'resource_name = "{name}"', f"albedo_color = {colour(tint)}",
                 f"roughness = {roughness:g}", f"metallic = {metallic:g}", f'metadata/_doc = "{doc}"'])


def protagonist() -> None:
    who = "The investigator (tools/blender/build_protagonist.py, MetaHuman rebuild, 12 Dec 2026)"
    skin("protagonist_skin", "protagonist", "face", f"{who}: his face. MetaHuman Creator's 4K skin with the baked stubble, brows and scalp shadow (tools/textures/make_people_maps.py).")
    skin("protagonist_body", "protagonist", "body", f"{who}: his body's skin (hands, neck): MetaHuman's 4K body detail in his skin tone. Also his first-person hand (Protagonist_Arm.glb).", sss=0.3)
    eyes("protagonist_eyes", "protagonist_eyes.jpg", f"{who}: his eyes, dark brown.")
    teeth("protagonist_teeth", "protagonist_teeth.jpg", f"{who}: his teeth and tongue.")
    hair("protagonist_lashes", "protagonist_lashes.png", f"{who}: his eyelashes (cards on the head mesh).", roughness=0.6, cut=0.25, anisotropy=0.0)
    hair("protagonist_hair", "protagonist_hair.png", f"{who}: his hair, short and messy (MetaHuman groom Hair_S_Messy, cards LOD1).")
    hair("protagonist_brows", "protagonist_brows.png", f"{who}: his eyebrows (groom Eyebrows_M_Natural, cards).", roughness=0.55, cut=0.3, anisotropy=0.3)
    cloth("protagonist_jacket", "cloth_nylon", f"{who}: his rain jacket, dark navy nylon, damp from the rain.",
          tint=(0.032, 0.042, 0.062), wet=0.35, roughness=0.75)
    cloth("protagonist_jacket_trim", "cloth_nylon", f"{who}: the jacket's pocket flaps.",
          tint=(0.026, 0.034, 0.05), wet=0.35, roughness=0.75)
    plain("protagonist_zip", f"{who}: the jacket's zip.", (0.02, 0.02, 0.022), 0.35, 0.4)
    cloth("protagonist_trousers", "cloth_denim", f"{who}: his practical trousers, charcoal cotton twill, cargo pockets (the Japanese conversion's brief 6.1).",
          tint=(0.055, 0.058, 0.052), wet=0.15, variation=0.7)
    cloth("protagonist_shirt", "cloth_linen", f"{who}: the hem of the shirt under his jacket, slate cotton.",
          tint=(0.11, 0.125, 0.14), variation=0.6)
    cloth("protagonist_shoes", "cloth_leather", f"{who}: his trainers, grey, worn.", tint=(0.30, 0.29, 0.27), variation=0.6)
    cloth("protagonist_bag", "cloth_nylon", f"{who}: his compact camera sling, black padded nylon.", tint=(0.03, 0.03, 0.032), wet=0.25, roughness=0.8)
    cloth("protagonist_strap", "cloth_linen", f"{who}: the sling's strap.", tint=(0.04, 0.04, 0.04), variation=0.5)


def maya() -> None:
    who = "Kuroda Maya (tools/blender/build_maya.py, MetaHuman; recast for the Japanese conversion, 13 Dec 2026)"
    skin("maya_skin", "maya", "face", f"{who}, her ghost: her face's 4K skin drained and cooled (bible 3.1: pale skin), a faint cold rim; no glow.", ghost=True)
    skin("maya_body", "maya", "body", f"{who}, her ghost: her body's skin (hands, feet), pale like her face.", ghost=True)
    skin("maya_alive_skin", "maya", "face", f"{who}, alive in her own recording (props/people/maya_recorded.gd): her face as it was.")
    skin("maya_alive_body", "maya", "body", f"{who}, alive in her own recording: her body's skin.", sss=0.3)
    ghost_eyes("maya_eyes", "maya_eyes.jpg", f"{who}, her ghost: milky eyes (bible 3.1).")
    eyes("maya_alive_eyes", "maya_eyes.jpg", f"{who}, alive: her brown eyes.")
    teeth("maya_teeth", "maya_teeth.jpg", f"{who}: her teeth and tongue.")
    hair("maya_lashes", "maya_lashes.png", f"{who}: her eyelashes.", roughness=0.6, cut=0.25, anisotropy=0.0)
    # Black (the brief: long dark hair). The groom's own colour came out light
    # brown: Unreal could not set its melanin (the collection not built,
    # 13 Dec 2026), so the material darkens it.
    hair("maya_hair", "maya_hair.png", f"{who}: her hair, long, straight and loose, black (MetaHuman groom Hair_L_Straight, cards LOD1).",
         roughness=0.4, tint=(0.11, 0.1, 0.095))
    hair("maya_brows", "maya_brows.png", f"{who}: her eyebrows (groom Eyebrows_M_Fine).", roughness=0.55, cut=0.3, anisotropy=0.3,
         tint=(0.14, 0.12, 0.11))
    # The Japanese conversion (decision D7): a faded blouse, a thin cardigan,
    # a long skirt. (The kameez and salwar materials stay on disk, retired.)
    ghost_cloth("maya_blouse", f"{who}, her ghost: the blouse, once white, faded grey, stained.", (0.62, 0.61, 0.58), 0.35, 0.4)
    ghost_cloth("maya_skirt", f"{who}, her ghost: the long skirt, faded charcoal, grimy and damp toward the hem.", (0.3, 0.3, 0.29), 0.75, 0.3)
    ghost_cloth("maya_cardigan", f"{who}, her ghost: the thin cardigan, faded grey-beige.", (0.46, 0.44, 0.4), 0.4, 0.25)


def occupant() -> None:
    who = "The Occupant (tools/blender/build_occupant.py)"
    # Its skin stays assets/materials/kit/occupant_skin.tres (near black,
    # fraying); its clothes are real cloth, soaked near black (owner, 13 Dec
    # 2026: the bare figure read as an untextured mannequin).
    # Dark, damp, dull: the cloth must read as cloth (a cardigan, slacks)
    # against its matte void of a skin. Soaked and glossy, both shone like
    # its skin and it was a black mannequin again (13 Dec 2026).
    cloth("occupant_cardigan", "cloth_linen", f"{who}: a resident's dark brown cardigan it copies, old and damp, open over a shirt.",
          tint=(0.04, 0.032, 0.026), wet=0.0, variation=1.0, roughness=1.8, specular=0.08)
    cloth("occupant_shirt", "cloth_linen", f"{who}: the shirt under its cardigan, once white, yellowed and grimy.",
          tint=(0.2, 0.18, 0.14), wet=0.0, variation=1.0, roughness=1.8, specular=0.12)
    cloth("occupant_slacks", "cloth_denim", f"{who}: a resident's charcoal slacks, too short on its legs, damp.",
          tint=(0.05, 0.05, 0.054), wet=0.0, variation=0.9, roughness=1.8, specular=0.08)


def main() -> None:
    print("people materials:")
    protagonist()
    maya()
    occupant()


if __name__ == "__main__":
    main()
