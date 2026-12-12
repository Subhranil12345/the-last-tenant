"""What one MetaHuman character exposes to a script: body constraints (name,
range, value), wardrobe slots and the items each allows, skin, eyes, head
model and makeup settings, face coefficient count. Read-only on a copy.

    python tools/unreal/ue.py tools/unreal/probe_character.py [-- --preset=Asha]

Writes art_source/metahuman/_probe/character_<preset>.txt.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tlt_ue  # noqa: E402

import unreal  # noqa: E402


def dump_struct(lines: list[str], title: str, value, depth: int = 0) -> None:
    pad = "  " * depth
    if hasattr(value, "to_dict"):
        lines.append(f"{pad}{title}:")
        for key, item in value.to_dict().items():
            dump_struct(lines, key, item, depth + 1)
    else:
        lines.append(f"{pad}{title} = {value}")


def steps():
    preset = tlt_ue.option("preset", "Asha")
    out = tlt_ue.EXPORTS / "_probe" / f"character_{preset}.txt"
    lines: list[str] = []
    assets = unreal.EditorAssetLibrary
    path = f"/Game/Probe/{preset}"
    if assets.does_asset_exist(path):
        assets.delete_asset(path)
    character = assets.duplicate_asset(f"/MetaHumanCharacter/Optional/Presets/{preset}", path)
    subsystem = unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)
    if not subsystem.try_add_object_to_edit(character):
        raise RuntimeError("could not open the character for editing")
    yield 0.5
    lines.append(f"== {preset}")
    lines.append(f"has_high_resolution_textures = {character.has_high_resolution_textures}")
    lines.append(f"fixed_body_type = {character.fixed_body_type}")
    lines.append("== body constraints")
    for c in subsystem.get_body_constraints(character):
        d = c.to_dict()
        lines.append(f"  {d}")
    lines.append("== face model coefficients")
    coefficients = subsystem.get_face_model_coefficients(character)
    lines.append(f"  {len(coefficients)} coefficients, first {list(coefficients)[:8]}")
    lines.append(f"  landmarks: {len(subsystem.get_face_landmarks(character))}")
    dump_struct(lines, "skin_settings", character.skin_settings)
    dump_struct(lines, "eyes_settings", character.eyes_settings)
    dump_struct(lines, "head_model_settings", character.head_model_settings)
    dump_struct(lines, "makeup_settings", character.makeup_settings)
    collection = character.internal_collection
    lines.append(f"== collection {collection}")
    for name in dir(collection):
        if not name.startswith("_") and ("slot" in name or "pipeline" in name or "item" in name):
            lines.append(f"  member {name}")
    instance = collection.default_instance
    for data in instance.get_slot_selection_data():
        lines.append(f"  selected: {data.to_dict() if hasattr(data, 'to_dict') else data}")
    pipeline = collection.get_editor_property("pipeline") if hasattr(collection, "get_editor_property") else None
    lines.append(f"  pipeline: {pipeline}")
    try:
        spec = pipeline.get_specification()
        for slot_name, slot in spec.slots.items():
            lines.append(f"  slot {slot_name}: {slot.to_dict() if hasattr(slot, 'to_dict') else slot}")
    except Exception as error:  # noqa: BLE001 - probing
        lines.append(f"  (specification: {error})")
    for slot in ("Hair", "Eyebrows", "Eyelashes", "Beard", "Mustache", "Peachfuzz", "Outfits", "Outfit"):
        try:
            keys = instance.get_allowed_item_keys_for_slot(slot)
            lines.append(f"  allowed {slot}: {len(keys)} {[str(k) for k in list(keys)[:6]]}")
        except Exception as error:  # noqa: BLE001
            lines.append(f"  allowed {slot}: {error}")
    for item_path in instance.get_instance_parameter_item_paths():
        params = instance.get_instance_parameters(item_path)
        lines.append(f"  params {item_path.to_dict() if hasattr(item_path, 'to_dict') else item_path}: "
                     f"{[str(p.name) for p in params]}")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    tlt_ue.log(f"written {out}")
    subsystem.remove_object_to_edit(character)


tlt_ue.run_steps(steps())
