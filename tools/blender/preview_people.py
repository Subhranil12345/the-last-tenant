"""Preview renders of a character build (Eevee, grey studio): for checking a
build by eye, not for the game. Used by build_maya.py / build_guard.py with
--preview."""
import math
import pathlib

import bpy
from mathutils import Vector


def render(prefix: pathlib.Path, target=(0.0, 0.0, 0.85), dist: float = 2.6, height: float | None = None,
           views=((0, "front"), (35, "three_q")), res=(640, 800), lens: float = 50.0) -> None:
    """One PNG per view: <prefix>_<name>.png, the camera `dist` from `target`
    at `height` (default: the target's), turned `degrees` round from the front
    (-Y)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = res
    world = scene.world or bpy.data.worlds.new("Preview")
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs[0].default_value = (0.18, 0.18, 0.2, 1)
    background.inputs[1].default_value = 0.6
    for name, rot, energy in (("PreviewKey", (50, 0, 30), 3.5), ("PreviewFill", (60, 0, -120), 1.2)):
        sun = bpy.data.objects.get(name)
        if not sun:
            sun = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
            scene.collection.objects.link(sun)
        sun.rotation_euler = tuple(math.radians(a) for a in rot)
        sun.data.energy = energy
    cam = bpy.data.objects.get("PreviewCam")
    if not cam:
        cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
        scene.collection.objects.link(cam)
    cam.data.lens = lens
    scene.camera = cam
    t = Vector(target)
    for degrees, name in views:
        a = math.radians(degrees)
        cam.location = t + Vector((math.sin(a) * dist, -math.cos(a) * dist, (t.z if height is None else height) - t.z))
        cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{prefix}_{name}.png"
        bpy.ops.render.render(write_still=True)
