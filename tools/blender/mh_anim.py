"""MetaHuman's mocap clips on a character's armature (tools/blender/mh_kit.py).

The clips (art_source/metahuman/<key>/anim/AS_MH_*.fbx, exported by
tools/unreal/build_characters.py) are on MetaHuman's standard body skeleton:
the same joint names and rest orientations as every MetaHuman body, so a
bone's local rotation carries straight over. Only the pelvis's translation is
scaled (to the character's leg length). The root bone's motion (Blender: the
clip armature's object transform) is dropped: the game moves the people.
"""
import pathlib

import bpy
from mathutils import Quaternion, Vector

import mh_kit as mk


def load_clip(path: pathlib.Path) -> tuple[bpy.types.Object, int, int]:
    """Imports a clip FBX; returns its armature and frame range."""
    objs = mk.import_fbx(path)
    arm = next(o for o in objs if o.type == "ARMATURE")
    for o in objs:
        if o is not arm:
            bpy.data.objects.remove(o)
    action = arm.animation_data.action
    start, end = (int(round(f)) for f in action.frame_range)
    return arm, start, end


def pelvis_height(rig: bpy.types.Object) -> float:
    return (rig.matrix_world @ rig.data.bones["pelvis"].head_local).z


def bake_clip(rig: bpy.types.Object, clip: bpy.types.Object, start: int, end: int, name: str,
              frames: tuple[int, int] | None = None, step: int = 1, post=None) -> bpy.types.Action:
    """Keys rig with the clip's local bone rotations (and the pelvis's
    translation, scaled) from frame `frames[0]` to `frames[1]` of the clip,
    as action `name` starting at frame 0. post(rig, t): changes the pose on
    top of the clip's before it is keyed (t 0..1 through the clip); every
    bone is keyed, so what post turns is kept."""
    first, last = frames or (start, end)
    clip_pelvis = pelvis_height(clip)
    scale = pelvis_height(rig) / clip_pelvis if clip_pelvis else 1.0
    # The clip's armature object carries 0.01 (centimetres): its pelvis
    # location values are in its bone units; ours are metres.
    unit = clip.matrix_world.to_scale().x
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    names = [pb.name for pb in rig.pose.bones if pb.name in clip.pose.bones]
    scene = bpy.context.scene
    frames_list = list(range(first, last + 1, step))
    for f in frames_list:
        out_frame = f - first          # keys keep the clip's timing when step > 1
        scene.frame_set(f)
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (1, 0, 0, 0)
            pb.location = (0, 0, 0)
        for n in names:
            src = clip.pose.bones[n]
            dst = rig.pose.bones[n]
            q = src.rotation_quaternion if src.rotation_mode == "QUATERNION" else src.rotation_euler.to_quaternion()
            dst.rotation_quaternion = Quaternion(q)
            if n == "pelvis":
                dst.location = Vector(src.location) * unit * scale
        bpy.context.view_layer.update()
        if post is not None:
            post(rig, (f - first) / max(1, last - first))
        for pb in rig.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=out_frame)
            pb.keyframe_insert("location", frame=out_frame)
    return action


def key_static(rig: bpy.types.Object, name: str, poses: list[tuple[int, object]]) -> bpy.types.Action:
    """An action from pose functions: [(frame, pose_fn(rig))]; every bone keyed."""
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    for frame, pose in poses:
        pose(rig)
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.keyframe_insert("rotation_quaternion", frame=frame)
            pb.keyframe_insert("location", frame=frame)
    return action


def root_travel(clip: bpy.types.Object, start: int, end: int) -> Vector:
    """How far the clip's root (its armature object) travels over the clip
    (world metres): the stride a walk covers."""
    scene = bpy.context.scene
    scene.frame_set(start)
    a = clip.matrix_world.translation.copy()
    scene.frame_set(end)
    b = clip.matrix_world.translation.copy()
    return b - a


def push_track(rig: bpy.types.Object, action: bpy.types.Action, name: str) -> None:
    """The action as an NLA track named `name` (the glTF exporter writes one
    animation per track). Call after every action is keyed: keying while
    tracks exist remaps keys in Blender 5 (see build_protagonist.py NOTE)."""
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(action.frame_range[0]), action)
    strip.name = name
    rig.animation_data.action = None
