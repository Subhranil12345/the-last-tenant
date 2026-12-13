"""Builds the game's people as MetaHumans (owner, 12 Dec 2026: "build the
characters from scratch ... as realistic as possible"; MetaHuman chosen).

    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Him --stage=create,preview
    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Him --stage=cloud,export

Stages (comma separated; default all, in this order):
  create   copy the preset to /Game/Characters/<Key> (anew each time), blend
           in the other faces, set body, skin, eyes, teeth, lashes, grooms
  preview  portraits and full-length shots to
           art_source/metahuman/_previews/<key>/ (no cloud needed)
  cloud    Epic's cloud: the face rig (joints) and the high resolution skin
           textures. Needs an Epic sign-in the first time (a browser opens)
  export   to art_source/metahuman/<key>/: the DCC package (DNA, PNG maps),
           head and body skeletal meshes as FBX, the grooms' card meshes and
           atlases, the archetype groom head (cards are authored on it), and
           the MetaHuman locomotion clips as FBX

What each character is comes from the story (docs/investigation/00, section
3 and 4; 06 for his clothes): the table CHARACTERS below. Clothes are not
made here (MetaHuman Creator only has a T-shirt and shorts): Blender adds
them (tools/blender/build_people_mh.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tlt_ue  # noqa: E402

import unreal  # noqa: E402

PRESETS = "/MetaHumanCharacter/Optional/Presets"
GROOMS = "/MetaHumanCharacter/Optional/Grooms/Bindings"
WORK = "/Game/Characters"

# Hue (u) and value (v) on MetaHuman Creator's skin tone picker; texture
# indices pick its scanned skin detail sets. Tones are chosen by eye from the
# preview renders; the ghost's pallor is the game's shader, not her skin.
CHARACTERS = {
    "Him": {
        # A Japanese man in his mid-to-late twenties, a small paranormal
        # YouTuber, an ordinary build (the Japanese conversion, approved
        # 13 Dec 2026; its brief, 6.1). Kelvin is the presets' young East
        # Asian man (contact sheet); a fifth of Bo makes the face no preset's
        # own and breaks its symmetry a little. The preset's skin tone is kept.
        # (12 Dec: Mateo + 0.25 Dominic, the Indian cast.)
        "preset": "Kelvin",
        "blend": [("Bo", 0.2)],
        "body": {"Height": 172.0, "Fat": -0.2},
        "skin": {"roughness": 1.0, "freckles": 0.0},
        "iris": {"primary_color_u": 0.1, "primary_color_v": 0.25, "secondary_color_u": 0.08,
                 "secondary_color_v": 0.18, "global_saturation": 0.9},
        "grooms": {
            "Hair": "Hair/WI_Hair_S_Messy",
            "Eyebrows": "Eyebrows/WI_Eyebrows_M_Natural",
            "Eyelashes": "Eyelashes/WI_Eyelashes_S_Fine",
            "Beard": "Beards/WI_Beard_S_Stubble",
            "Mustache": "Mustaches/WI_Mustache_S_Stubble",
            "Peachfuzz": "Peachfuzz/WI_Peachfuzz_M_Thin",
        },
        "melanin": 0.95,
    },
    "Maya": {
        # Kuroda Maya, a Japanese former tenant of 407, late twenties; long
        # loose black hair; slight (the Japanese conversion, its brief 6.2;
        # the onryo-inspired pallor, hollows and wet look are the game's
        # ghost shader, not her skin). Aera is the presets' young East Asian
        # woman; a fifth of Tuya makes the face no preset's own. Her tone is
        # the preset's. (12 Dec: Sunita + 0.15 Etta, the Indian cast.)
        "preset": "Aera",
        "blend": [("Tuya", 0.2)],
        "body": {"Height": 158.0, "Fat": -0.4},
        "skin": {"roughness": 1.0, "freckles": 0.0},
        "iris": {"primary_color_u": 0.1, "primary_color_v": 0.22, "secondary_color_u": 0.08,
                 "secondary_color_v": 0.16, "global_saturation": 0.9},
        "grooms": {
            "Hair": "Hair/WI_Hair_L_Straight",
            "Eyebrows": "Eyebrows/WI_Eyebrows_M_Fine",
            "Eyelashes": "Eyelashes/WI_Eyelashes_L_SlightCurl",
            "Peachfuzz": "Peachfuzz/WI_Peachfuzz_M_Thin",
        },
        "melanin": 1.0,
    },
    "Occupant": {
        # Faceless and drawn flat black in the game (owner): only the body
        # matters: tall, gaunt, long limbed. The face is removed in Blender.
        "preset": "Walter",
        "blend": [],
        "body": {"Height": 186.0, "Muscularity": -1.6, "Fat": -2.2,
                 "Upper Arm Length": 40.0, "Lower Arm Length": 31.0},
        "skin": {"roughness": 1.0, "freckles": 0.0},
        "grooms": {},
    },
}

GROOM_WAIT = 45     # seconds a preview waits for the hair to bind to the head

LOCOMOTION = "/MetaHumanCharacter/Optional/Animation/UEFNAnimPreset/Locomotion"
CLIPS = ["AS_MH_Neutral_Stand_Idle_Loop", "AS_MH_Neutral_Walk_Loop_F", "AS_MH_Neutral_Run_Loop_F"]
TEMPLATE_IDLES = "/MetaHumanCharacter/Optional/Animation/TemplateAnimations/Technical_Loops/Idle"


def subsystem():
    return unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)


def character_path(key: str) -> str:
    return f"{WORK}/{key}"


def load_character(key: str):
    path = character_path(key)
    if not unreal.EditorAssetLibrary.does_asset_exist(path):
        raise RuntimeError(f"{key}: no character at {path}; run the create stage")
    return unreal.load_asset(path)


class Editing:
    """Adds the character to the MetaHuman subsystem for the with-block."""

    def __init__(self, character):
        self.character = character

    def __enter__(self):
        if not subsystem().try_add_object_to_edit(self.character):
            raise RuntimeError(f"could not open {self.character.get_name()} for editing")
        return self.character

    def __exit__(self, *_):
        if subsystem().is_object_added_for_editing(self.character):
            subsystem().remove_object_to_edit(self.character)
        return False


# ---------------------------------------------------------------- create

def preset_coefficients(name: str) -> list[float]:
    path = f"/Game/Characters/_Blend/{name}"
    assets = unreal.EditorAssetLibrary
    if assets.does_asset_exist(path):
        assets.delete_asset(path)
    other = assets.duplicate_asset(f"{PRESETS}/{name}", path)
    with Editing(other):
        coefficients = list(subsystem().get_face_model_coefficients(other))
    assets.delete_asset(path)
    return coefficients


def blend_face(character, blends: list[tuple[str, float]]) -> None:
    """Moves the face model's coefficients part of the way to other presets'.
    The same model's coefficients, so a linear mix stays a plausible face."""
    if not blends:
        return
    mine = list(subsystem().get_face_model_coefficients(character))
    for name, weight in blends:
        other = preset_coefficients(name)
        if len(other) != len(mine):
            raise RuntimeError(f"{name}: {len(other)} coefficients, expected {len(mine)}")
        mine = [a + (b - a) * weight for a, b in zip(mine, other)]
    subsystem().set_face_model_coefficients(character, mine)
    subsystem().commit_face_state(character)


def set_body(character, targets: dict) -> None:
    """Only the measurements given; the rest stay the preset's. (Do not set
    "Masculine/Feminine" lightly: positive is feminine; +1.2 made him a
    woman, 12 Dec 2026.)"""
    constraints = subsystem().get_body_constraints(character)
    by_name = {str(c.name): c for c in constraints}
    for name, value in targets.items():
        if name not in by_name:
            raise RuntimeError(f"no body constraint {name!r}; have {sorted(by_name)}")
        c = by_name[name]
        c.is_active = True
        c.target_measurement = max(c.min_measurement, min(c.max_measurement, value))
    subsystem().set_body_constraints(character, list(by_name.values()))
    subsystem().commit_body_state(character)


def set_skin(character, spec: dict) -> None:
    settings = character.skin_settings
    skin = settings.skin
    skin.show_top_underwear = True
    for key in ("u", "v", "roughness", "body_texture_index", "face_texture_index"):
        if key in spec:            # anything not given stays the preset's
            setattr(skin, key, spec[key])
    settings.skin = skin
    freckles = settings.freckles
    freckles.density = spec.get("freckles", 0.0)
    freckles.strength = spec.get("freckles", 0.0)
    settings.freckles = freckles
    resolutions = settings.desired_texture_sources_resolutions
    for field in ("face_albedo", "face_normal", "face_cavity", "body_albedo", "body_normal", "body_cavity"):
        setattr(resolutions, field, unreal.RequestTextureResolution.RES4K)
    settings.desired_texture_sources_resolutions = resolutions
    subsystem().commit_skin_settings(character, settings)


def set_eyes(character, iris: dict) -> None:
    if not iris:
        return
    eyes = character.eyes_settings
    for side in ("eye_left", "eye_right"):
        eye = getattr(eyes, side)
        props = eye.iris
        for key, value in iris.items():
            setattr(props, key, value)
        eye.iris = props
        setattr(eyes, side, eye)
    subsystem().commit_eyes_settings(character, eyes)


def set_grooms(character, grooms: dict, melanin: float | None) -> None:
    collection = character.internal_collection
    instance = collection.default_instance
    slots = [str(s) for s in collection.get_slot_names()]
    # Clear what the preset wore (its hair, its outfit) before choosing ours.
    for slot in slots:
        if slot in ("Hair", "Eyebrows", "Eyelashes", "Beard", "Mustache", "Peachfuzz", "Outfits"):
            instance.set_single_slot_selection(slot, unreal.MetaHumanPaletteItemKey())
    keys = {}
    for slot, item in grooms.items():
        if slot not in slots:
            raise RuntimeError(f"no slot {slot!r}; have {slots}")
        wardrobe = unreal.load_asset(f"{GROOMS}/{item}")
        if wardrobe is None:
            raise RuntimeError(f"no wardrobe item {item}")
        key = collection.try_add_item_from_wardrobe_item(slot, wardrobe)
        instance.set_single_slot_selection(slot, key)
        keys[slot] = key
    subsystem().assemble_for_preview(character)
    for slot, key in keys.items():
        path = unreal.MetaHumanPaletteItemPath(item_key=key)
        params = instance.get_instance_parameters(path)
        tlt_ue.log(f"  {slot}: parameters {[str(p.name) for p in params]}")
        if melanin is None:
            continue
        for p in params:
            name = str(p.name)
            if name == "Melanin":
                p.set_float(value=melanin)
            elif name == "Redness":
                p.set_float(value=0.12)
            elif name in ("Lightness", "DyeOpacity", "Dye"):
                tlt_ue.log(f"    {name} left as is")
    subsystem().assemble_for_preview(character)


def create(key: str):
    spec = CHARACTERS[key]
    assets = unreal.EditorAssetLibrary
    path = character_path(key)
    if assets.does_asset_exist(path):
        assets.delete_asset(path)
    character = assets.duplicate_asset(f"{PRESETS}/{spec['preset']}", path)
    with Editing(character):
        blend_face(character, spec.get("blend", []))
        yield
        set_body(character, spec["body"])
        yield
        set_skin(character, spec["skin"])
        set_eyes(character, spec.get("iris", {}))
        yield
        set_grooms(character, spec.get("grooms", {}), spec.get("melanin"))
        yield 1.0
    assets.save_asset(path, only_if_is_dirty=False)
    tlt_ue.log(f"{key}: created from {spec['preset']} at {path}")


# ---------------------------------------------------------------- preview

def preview(key: str):
    character = load_character(key)
    out = tlt_ue.EXPORTS / "_previews" / key.lower()
    rig = tlt_ue.CaptureRig(1000, 1250, fov=22.0)      # first: it clears the level
    with Editing(character):
        subsystem().assemble_for_preview(character)
        yield 0.5
        actor = subsystem().spawn_meta_human_actor(character, True)
        for _ in range(GROOM_WAIT * 4):      # groom bindings for a reshaped head build in the background
            yield 0.25
        unreal.AutomationLibrary.finish_loading_before_screenshot()
        yield 0.5
        eyes = tlt_ue.face_forward(actor)
        yield
        eyes = tlt_ue.face_forward(actor)
        unreal.AutomationLibrary.finish_loading_before_screenshot()
        yield 0.3
        target = (eyes.x, eyes.y, eyes.z - 6.0)
        for name, angle in (("face_front", 0), ("face_three_q", 35), ("face_side", 90)):
            a = math.radians(angle)
            rig.aim((target[0] + 95 * math.cos(a), target[1] + 95 * math.sin(a), target[2] + 2), target)
            yield 0.2
            rig.shoot(out, f"{name}.png")
        height = eyes.z + 12.0
        middle = (0.0, 0.0, height * 0.5)
        for name, angle in (("body_front", 0), ("body_three_q", 35), ("body_side", 90), ("body_back", 180)):
            a = math.radians(angle)
            rig.aim((middle[0] + 520 * math.cos(a), middle[1] + 520 * math.sin(a), middle[2] + 10), middle, fov=24.0)
            yield 0.2
            rig.shoot(out, f"{name}.png")
        rig.destroy()
        actor.destroy_actor()
    tlt_ue.log(f"{key}: previews in {out}")


# ---------------------------------------------------------------- cloud

def cloud(key: str):
    character = load_character(key)
    with Editing(character):
        rig = unreal.MetaHumanCharacterAutoRiggingRequestParams()
        rig.blocking = True
        rig.report_progress = False
        rig.rig_type = unreal.MetaHumanRigType.JOINTS_ONLY
        tlt_ue.log(f"{key}: asking Epic's cloud for the face rig")
        subsystem().request_auto_rigging(character, rig)
        yield
        textures = unreal.MetaHumanCharacterTextureRequestParams()
        textures.blocking = True
        textures.report_progress = False
        tlt_ue.log(f"{key}: asking Epic's cloud for the skin textures")
        subsystem().request_texture_sources(character, textures)
        yield
        if not character.has_high_resolution_textures:
            raise RuntimeError(f"{key}: no high resolution textures after the request (signed in?)")
    unreal.EditorAssetLibrary.save_asset(character_path(key), only_if_is_dirty=False)
    tlt_ue.log(f"{key}: rigged and textured")


# ---------------------------------------------------------------- export

def fbx_options(morphs: bool = True, lods: bool = False):
    options = unreal.FbxExportOption()
    options.ascii = False
    options.collision = False
    options.level_of_detail = lods
    options.export_morph_targets = morphs
    options.vertex_color = True
    options.export_preview_mesh = False
    options.force_front_x_axis = False
    options.export_source_mesh = False
    return options


def export_asset(asset, filename, options) -> None:
    task = unreal.AssetExportTask()
    task.object = asset
    task.filename = str(filename)
    task.automated = True
    task.prompt = False
    task.replace_identical = True
    task.options = options
    filename.parent.mkdir(parents=True, exist_ok=True)
    if not unreal.Exporter.run_asset_export_task(task):
        raise RuntimeError(f"export of {asset.get_name()} to {filename} failed: {list(task.errors)}")


def export_texture(texture, filename) -> None:
    filename.parent.mkdir(parents=True, exist_ok=True)
    task = unreal.AssetExportTask()
    task.object = texture
    task.filename = str(filename)
    task.automated = True
    task.prompt = False
    task.replace_identical = True
    if not unreal.Exporter.run_asset_export_task(task):
        raise RuntimeError(f"export of {texture.get_name()} failed: {list(task.errors)}")


def export_grooms(key: str, out) -> None:
    registry = unreal.AssetRegistryHelpers.get_asset_registry()
    for slot, item in CHARACTERS[key].get("grooms", {}).items():
        folder, wi = item.split("/")
        name = wi[len("WI_"):]
        kind = {"Hair": "Hair", "Eyebrows": "Eyebrows", "Eyelashes": "Eyelashes", "Beards": "Beards",
                "Mustaches": "Mustaches", "Peachfuzz": "Peachfuzz"}[folder]
        root = f"/MetaHumanCharacter/Optional/Grooms/GroomAssets/{kind}/{name}"
        found = registry.get_assets_by_path(root, recursive=True)
        for data in found:
            asset_name = str(data.asset_name)
            cls = str(data.asset_class_path.asset_name)
            asset = unreal.load_asset(f"{data.package_name}.{asset_name}")
            if cls == "StaticMesh":
                export_asset(asset, out / "grooms" / name / f"{asset_name}.fbx", fbx_options(False))
            elif cls == "Texture2D":
                export_texture(asset, out / "grooms" / name / f"{asset_name}.tga")
        tlt_ue.log(f"{key}: groom {slot} {name}: {len(found)} assets")
    head = unreal.load_asset("/MetaHumanCharacter/Optional/Grooms/GroomMesh/MH_Groom_Head.MH_Groom_Head")
    if head is not None:
        export_asset(head, out / "grooms" / "MH_Groom_Head.fbx", fbx_options(False))


def wait_for_textures(character, key: str):
    """Opening a character for editing rebuilds its skin textures from the
    stored high resolution data in the background; an export before that
    finishes writes MetaHuman's grey checker placeholder as the face's base
    colour (seen 12 Dec 2026). Waits until every face and body texture is
    there and loaded."""
    subsystem().assemble_for_preview(character)
    face, body = {}, {}
    for _ in range(240):
        yield 0.5
        face = dict(character.synthesized_face_textures)
        body = dict(character.body_textures)
        if face and body and all(face.values()) and all(body.values()):
            break
    else:
        raise RuntimeError(f"{key}: skin textures never appeared (face {list(face)}, body {list(body)})")
    unreal.AutomationLibrary.finish_loading_before_screenshot()
    yield 2.0
    for kind, texture in list(face.items()) + list(body.items()):
        tlt_ue.log(f"  {kind.name}: {texture.get_name()} {texture.blueprint_get_size_x()}x{texture.blueprint_get_size_y()}")


def export_skin(character, key: str, out) -> None:
    """The skin maps at the resolution they were downloaded (4K): the DCC
    export writes 2K at most. The character's own textures are transient
    (no source data: the texture exporter asserts on them), so MetaHuman's
    materials export first saves them as texture assets in the project."""
    folder = f"{WORK}/{key}_Materials"
    params = unreal.MetaHumanMaterialsExportParams()
    params.project_path = folder
    params.apply_as_overrides = False
    unreal.MetaHumanCharacterExportBlueprintLibrary.export_materials(character, params)
    registry = unreal.AssetRegistryHelpers.get_asset_registry()
    registry.scan_paths_synchronous([folder], True)
    count = 0
    for data in registry.get_assets_by_path(folder, recursive=True):
        cls = str(data.asset_class_path.asset_name)
        if cls != "Texture2D":
            tlt_ue.log(f"  {data.package_name} [{cls}]")
            continue
        texture = unreal.load_asset(f"{data.package_name}.{data.asset_name}")
        name = str(data.asset_name)
        size = f"{texture.blueprint_get_size_x()}x{texture.blueprint_get_size_y()}"
        export_texture(texture, out / "textures" / f"{name}.png")
        tlt_ue.log(f"  {name} {size}")
        count += 1
    if not count:
        raise RuntimeError(f"{key}: the materials export made no textures in {folder}")


def textures(key: str):
    character = load_character(key)
    out = tlt_ue.EXPORTS / key.lower()
    with Editing(character):
        yield from wait_for_textures(character, key)
        export_skin(character, key, out)
    tlt_ue.log(f"{key}: skin maps in {out / 'textures'}")


def export(key: str):
    character = load_character(key)
    out = tlt_ue.EXPORTS / key.lower()
    project = f"{WORK}/{key}_Export"
    with Editing(character):
        yield from wait_for_textures(character, key)
        export_skin(character, key, out)
        dcc = unreal.MetaHumanDCCExportParams()
        dcc.external_path = str(out / "dcc")
        dcc.bake_make_up = True
        dcc.compress_in_zip_file = False
        dcc.archive_name = key
        unreal.MetaHumanCharacterExportBlueprintLibrary.export_dcc(character, dcc)
        yield 1.0
        geo = unreal.MetaHumanGeometryExportParams()
        geo.project_path = project
        geo.head_skeletal_mesh = True
        geo.body_skeletal_mesh = True
        geo.full_body_skeletal_mesh = False
        geo.overwrite_existing_assets = True
        unreal.MetaHumanCharacterExportBlueprintLibrary.export_geometry(character, geo)
        yield 1.0
    registry = unreal.AssetRegistryHelpers.get_asset_registry()
    for data in registry.get_assets_by_path(project, recursive=True):
        if str(data.asset_class_path.asset_name) == "SkeletalMesh":
            mesh = unreal.load_asset(f"{data.package_name}.{data.asset_name}")
            export_asset(mesh, out / "fbx" / f"{data.asset_name}.fbx", fbx_options(True, lods=True))
            tlt_ue.log(f"{key}: exported {data.asset_name}")
    yield
    export_grooms(key, out)
    for clip in CLIPS:
        anim = unreal.load_asset(f"{LOCOMOTION}/{clip}.{clip}")
        export_asset(anim, out / "anim" / f"{clip}.fbx", fbx_options(False))
    tlt_ue.log(f"{key}: exported to {out}")


STAGES = {"create": create, "preview": preview, "cloud": cloud, "export": export, "textures": textures}


def steps():
    only = [k for k in tlt_ue.option("only").split(",") if k] or list(CHARACTERS)
    stages = [s for s in tlt_ue.option("stage", "create,preview,cloud,export").split(",") if s]
    for stage in stages:
        if stage not in STAGES:
            raise RuntimeError(f"unknown stage {stage}; have {list(STAGES)}")
    for key in only:
        if key not in CHARACTERS:
            raise RuntimeError(f"unknown character {key}; have {list(CHARACTERS)}")
        for stage in stages:
            tlt_ue.log(f"{key}: {stage}")
            yield from STAGES[stage](key)


tlt_ue.run_steps(steps())
