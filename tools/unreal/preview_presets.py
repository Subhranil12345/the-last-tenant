"""Portraits of MetaHuman Creator's presets, to choose the faces the
characters start from (owner, 12 Dec 2026: "use references accordingly").

    python tools/unreal/ue.py tools/unreal/preview_presets.py [-- --only=Asha,Sunita]

Each preset is copied into /Game/PresetPreview (the plugin's own assets are
never touched), opened for editing, spawned in an empty lit level and shot
from the front and at three quarters. Writes
art_source/metahuman/_previews/presets/<Name>_{front,three_q}.png; then
python tools/unreal/contact_sheet.py makes the sheet.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tlt_ue  # noqa: E402

import unreal  # noqa: E402

PRESETS = "/MetaHumanCharacter/Optional/Presets"
WORK = "/Game/PresetPreview"
OUT = tlt_ue.EXPORTS / "_previews" / "presets"


def preset_names() -> list[str]:
    only = [n for n in tlt_ue.option("only").split(",") if n]
    registry = unreal.AssetRegistryHelpers.get_asset_registry()
    names = sorted(str(d.asset_name) for d in registry.get_assets_by_path(PRESETS, recursive=False))
    return [n for n in names if not only or n in only]


def socket_location(actor, socket: str):
    for component in actor.get_components_by_class(unreal.SkeletalMeshComponent):
        if component.does_socket_exist(socket):
            return component.get_socket_location(socket)
    return None


def describe(actor) -> None:
    for component in actor.get_components_by_class(unreal.SkeletalMeshComponent):
        mesh = component.get_skeletal_mesh_asset() if hasattr(component, "get_skeletal_mesh_asset") else None
        names = [str(component.get_bone_name(i)) for i in range(min(component.get_num_bones(), 12))]
        tlt_ue.log(f"  component {component.get_name()} mesh={mesh.get_name() if mesh else None} "
                   f"bones={component.get_num_bones()} first={names}")


def steps():
    level = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    level.new_level("/Game/Studio/PresetPreview")
    yield
    rig = tlt_ue.CaptureRig(900, 1100, fov=22.0)
    assets = unreal.EditorAssetLibrary
    subsystem = unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)
    names = preset_names()
    tlt_ue.log(f"{len(names)} presets: {names}")
    for index, name in enumerate(names):
        path = f"{WORK}/{name}"
        if assets.does_asset_exist(path):
            assets.delete_asset(path)
        character = assets.duplicate_asset(f"{PRESETS}/{name}", path)
        if character is None or not subsystem.try_add_object_to_edit(character):
            tlt_ue.log(f"{name}: could not open")
            continue
        subsystem.assemble_for_preview(character)      # grooms (hair, brows, lashes) come with the assembly
        yield 0.5
        actor = subsystem.spawn_meta_human_actor(character, True)
        for _ in range(20):                               # groom bindings build over a few frames
            yield 0.25
        unreal.AutomationLibrary.finish_loading_before_screenshot()
        yield 0.5
        if index == 0:
            describe(actor)
        head = socket_location(actor, "head")
        left = socket_location(actor, "FACIAL_L_Eye")
        right = socket_location(actor, "FACIAL_R_Eye")
        if head is None or left is None or right is None:
            tlt_ue.log(f"{name}: head/eye sockets missing (head={head}, L={left}, R={right})")
            describe(actor)
            continue
        eyes = (left + right) * 0.5
        forward = eyes - head
        forward.z = 0.0
        length = math.hypot(forward.x, forward.y) or 1.0
        fx, fy = forward.x / length, forward.y / length
        # Turn the figure to face +X (the rig's lights are placed for that), then measure again.
        yaw = math.degrees(math.atan2(fy, fx))
        actor.set_actor_rotation(unreal.Rotator(0.0, 0.0, actor.get_actor_rotation().yaw - yaw), False)
        yield
        left = socket_location(actor, "FACIAL_L_Eye")
        right = socket_location(actor, "FACIAL_R_Eye")
        eyes = (left + right) * 0.5
        target = (eyes.x, eyes.y, eyes.z - 6.0)
        unreal.AutomationLibrary.finish_loading_before_screenshot()
        yield 0.3
        rig.aim((target[0] + 95.0, target[1], target[2] + 2.0), target)
        yield 0.2
        rig.shoot(OUT, f"{name}_front.png")
        angle = math.radians(35.0)
        rig.aim((target[0] + 95.0 * math.cos(angle), target[1] + 95.0 * math.sin(angle), target[2] + 2.0), target)
        yield 0.2
        rig.shoot(OUT, f"{name}_three_q.png")
        tlt_ue.log(f"{name}: shot")
        actor.destroy_actor()
        subsystem.remove_object_to_edit(character)
        yield


tlt_ue.run_steps(steps())
