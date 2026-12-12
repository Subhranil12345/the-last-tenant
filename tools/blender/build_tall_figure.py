"""Scene 12's tall figure (owner, 5 Dec 2026: "some tall weird looking separate
ghost ... that would make things more mysterious"; 6 Dec: a tall slender
figure; rebuilt from scratch on a MetaHuman, 12 Dec 2026: "as realistic as
possible"). Not anyone's character: no suit, no tie, nothing borrowed. The
Occupant's starved body (tools/unreal/build_characters.py, the preset
Walter at the constraints' extremes) thinned further and drawn too long, to
2.34 m, and where the head should be a smooth egg with no face, narrow at the
bottom, a third taller than the head it replaces. Godot draws it near black
(props/occupant/occupant.gd), so it reads as a long, thin, wrong shape on the
lit landing.

    blender --background --factory-startup --python tools/blender/build_tall_figure.py [-- --preview]

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop  MetaHuman's idle (motion capture), stooped at the shoulders,
             the head tipped hard to one side
  Walk-loop  MetaHuman's walk, stooped; levels/part1/part1.tscn slows it
             (walk_animation_speed) to its slow pace on the stairs

Writes assets/models/people/tall_figure/Tall_Figure.glb and
art_source/blender/people/tall_figure.blend. One material,
`tall_figure_skin`. Blender axes: it faces -Y, feet on z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import build_occupant as occ  # noqa: E402
import mh_anim as ma  # noqa: E402
import mh_clothes as mc  # noqa: E402
import mh_kit as mk  # noqa: E402
import mh_people as mp  # noqa: E402
import mpfb_kit as mh  # noqa: E402

ROOT = mk.ROOT
NAME = "Tall_Figure"
GLB = ROOT / "assets" / "models" / "people" / "tall_figure" / f"{NAME}.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "tall_figure.blend"
SKIN = "tall_figure_skin"
HEIGHT = 2.34
THIN = 0.010                    # pulled in along its normals: starved
X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))


def egg(rig: bpy.types.Object, head_pts: np.ndarray) -> bpy.types.Object:
    """A smooth egg where the head was: as wide and deep as the head, a
    third taller, narrow at the bottom; on the head bone."""
    lo, hi = head_pts.min(axis=0), head_pts.max(axis=0)
    size = hi - lo
    centre = (lo + hi) / 2.0
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1.0)
    for v in bm.verts:
        z = v.co.z
        narrow = 0.78 + 0.22 * (z + 1.0) / 2.0               # narrower toward the bottom
        v.co = Vector((v.co.x * size[0] * 0.5 * narrow, v.co.y * size[1] * 0.52 * narrow, z * size[2] * 0.5 * 1.33))
    mesh = bpy.data.meshes.new(f"{NAME}_Head")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{NAME}_Head", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector((centre[0], centre[1], lo[2] + size[2] * 0.5 * 1.33))
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.uv_layers.new(name="UVMap")
    return obj


def main() -> None:
    mk.start()
    p = mp.assemble(occ.KEY, NAME, "tall_figure", occ.SPEC)
    head = p.head["skin"]
    head_pts = mk.evaluated_coords(head) @ np.array(head.matrix_world)[:3, :3].T + np.array(head.matrix_world)[:3, 3]
    top_of_neck = (p.rig.matrix_world @ p.rig.data.bones["head"].head_local).z
    head_pts = head_pts[head_pts[:, 2] > top_of_neck]
    for part in list(p.head):
        bpy.data.objects.remove(p.head.pop(part))
    body = p.body
    # Close the neck where the head mesh met it, and thin it.
    bm = bmesh.new()
    bm.from_mesh(body.data)
    edges = [e for e in bm.edges if e.is_boundary and (body.matrix_world @ e.verts[0].co).z > top_of_neck - 0.15]
    if edges:
        bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.normal_update()
    for v in bm.verts:
        v.co -= v.normal * THIN
    bm.to_mesh(body.data)
    bm.free()
    mc.clean(body, 1e-5)                      # a sliver the filled neck leaves
    body.name = body.data.name = f"{NAME}_Body"
    head_obj = egg(p.rig, head_pts)
    mk.bind_rigid(head_obj, p.rig, "head")
    for obj in (body, head_obj):
        mk.name_material(obj, SKIN)
    # Drawn too long: scaled to HEIGHT (the egg's top).
    top = max(float((head_obj.matrix_world @ v.co).z) for v in head_obj.data.vertices)
    s = HEIGHT / top
    p.rig.scale = (s, s, s)
    bpy.context.view_layer.update()
    mk._apply_all([p.rig, body, head_obj])            # the armature and its meshes together
    top = max(float((head_obj.matrix_world @ v.co).z) for v in head_obj.data.vertices)
    print(f"  scaled {s:.3f}: the egg's top at {top:.3f} m")
    import camcorder_grip as cg
    cg.curl_axes(p.rig, "r")
    cg.curl_axes(p.rig, "l")
    clips = mk.EXPORTS / occ.KEY / "anim"
    idle, i0, i1 = ma.load_clip(clips / "AS_MH_Neutral_Stand_Idle_Loop.fbx")
    walk, w0, w1 = ma.load_clip(clips / "AS_MH_Neutral_Walk_Loop_F.fbx")
    made = [ma.bake_clip(p.rig, idle, i0, i1, "Idle-loop", step=2, post=lambda r, t: occ.stoop(r, 2.0, 24.0)),
            ma.bake_clip(p.rig, walk, w0, w1, "Walk-loop", post=lambda r, t: occ.stoop(r, 2.0, 20.0))]
    bpy.data.objects.remove(idle)
    bpy.data.objects.remove(walk)
    p.rig.animation_data.action = None
    for act in made:
        ma.push_track(p.rig, act, act.name)
    mk.clear_pose(p.rig)
    for o in (body, head_obj):
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris")
    mh.export([p.rig, body, head_obj], GLB, animated=True)
    if "--preview" in sys.argv:
        occ.preview(p, "tall_figure")
    for o in [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("TALL FIGURE DONE")


if __name__ == "__main__":
    main()
