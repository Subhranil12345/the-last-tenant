"""Scene 12's tall figure (owner, 5 Dec 2026: "some tall weird looking separate
ghost ... that would make things more mysterious"; 6 Dec: "get a cc0 tall
slender man ... for the tall figure"). Our own figure, not anyone's
character: no suit, no tie, nothing borrowed. A man drawn too long: about
2.3 m, starved thin, arms that reach his knees, long fingers, a long neck
pushed forward, and where the head should be a smooth egg with no face.
Godot draws it near black (props/occupant/occupant.gd), so it reads as a
long, thin, wrong shape on the lit landing.

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_tall_figure.py [-- --preview]

A MakeHuman man (MPFB, CC0 assets: see mpfb_kit.py) at the macro sliders'
extremes (tallest, thinnest, no muscle) and MakeHuman's own measurement
targets (longer upper and lower arms and legs, longer neck and torso,
longer fingers, narrower waist and hips), on the game-engine rig (53 bones).
No eyes, brows, lashes, hair or clothes. His head is cut away at the head
bone's weights, the neck closed, and an egg put on the head bone in its place,
narrow at the bottom, a third taller than the head it replaces.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop  upright but stooped at the shoulders, as if under a low ceiling,
             the neck forward, the head tipped hard to one side, arms hanging
             straight; it sways, and once its head jerks over
  Walk-loop  long slow strides (48 frames a cycle at 30 fps), arms hardly
             swinging, the head held tipped

Writes assets/models/people/tall_figure/Tall_Figure.glb and
art_source/blender/people/tall_figure.blend; with --preview, renders to
art_source/blender/people/previews/tall_figure_*. One material,
`tall_figure_skin` (assets/materials/kit). Blender axes: he faces -Y, feet on
z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import mpfb_kit as mh  # noqa: E402

ROOT = mh.ROOT
NAME = "Tall_Figure"
GLB = ROOT / "assets" / "models" / "people" / "tall_figure" / f"{NAME}.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "tall_figure.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
SKIN = "tall_figure_skin"

PHENOTYPE = {"gender": 1.0, "age": 0.5, "muscle": 0.0, "weight": 0.0, "height": 0.72, "proportions": 0.2,
             "race": {"caucasian": 0.34, "african": 0.33, "asian": 0.33}}
TARGETS = {
    "measure-upperarm-length-incr": 1.0, "measure-lowerarm-length-incr": 1.0,
    "measure-upperleg-height-incr": 1.0, "measure-lowerleg-height-incr": 1.0,
    "measure-neck-height-incr": 1.0, "measure-neck-circ-decr": 1.0,
    "measure-napetowaist-dist-incr": 0.7, "measure-waist-circ-decr": 1.0, "measure-hips-circ-decr": 0.6,
    "measure-shoulder-dist-decr": 0.4, "measure-upperarm-circ-decr": 1.0, "measure-thigh-circ-decr": 1.0,
    "measure-calf-circ-decr": 1.0, "measure-wrist-circ-decr": 1.0,
    "l-hand-fingers-length-incr": 1.0, "r-hand-fingers-length-incr": 1.0,
    "l-hand-scale-incr": 0.6, "r-hand-scale-incr": 0.6,
}
# The egg, from the bounds of the head it replaces: half-widths as fractions
# of the head's size, how much taller, and how far down it sinks over the neck.
EGG_WIDTH, EGG_DEPTH, EGG_TALL, EGG_SINK, EGG_CHIN = 0.46, 0.5, 0.68, 0.16, 0.3

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def egg_head(body: bpy.types.Object, rig: bpy.types.Object) -> bpy.types.Object:
    """Cuts the head away (the head bone's vertices), closes the neck, and
    puts a smooth egg on the head bone in its place."""
    gone = mh.in_group(body, "head", 0.5)
    pts = [body.data.vertices[i].co.copy() for i in gone]
    lo = Vector(map(min, *pts))
    hi = Vector(map(max, *pts))
    size = hi - lo
    mh.keep_only(body, set(range(len(body.data.vertices))) - gone)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    open_edges = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=open_edges, sides=0)
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()

    centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z + size.z * (EGG_TALL - EGG_SINK)))
    rx, ry, rz = size.x * EGG_WIDTH, size.y * EGG_DEPTH, size.z * EGG_TALL
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1.0)
    for v in bm.verts:
        below = max(0.0, -v.co.z)                       # narrower toward the bottom: an egg
        taper = 1.0 - EGG_CHIN * below * below
        v.co = Vector((v.co.x * rx * taper, v.co.y * ry * taper, v.co.z * rz)) + centre
    for f in bm.faces:
        f.smooth = True
    mesh = bpy.data.meshes.new(f"{NAME}_Head")
    bm.to_mesh(mesh)
    bm.free()
    head = bpy.data.objects.new(f"{NAME}_Head", mesh)
    bpy.context.scene.collection.objects.link(head)
    head.vertex_groups.new(name="head").add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
    head.modifiers.new("Armature", "ARMATURE").object = rig
    head.parent = rig
    mh.box_uvs(head)
    print(f"  head cut: {len(gone)} vertices, {tuple(round(c, 3) for c in size)} m; egg "
          f"{2 * rx:.3f} x {2 * ry:.3f} x {2 * rz:.3f} m")
    return head


# --- Poses -----------------------------------------------------------------------

def stand(rig: bpy.types.Object, sway: float = 0.0, jerk: float = 0.0) -> None:
    """Upright but stooped at the shoulders, the neck pushed forward, the head
    tipped hard to one side, the long arms hanging straight; `sway` -1..1
    leans it, `jerk` 0..1 snaps the head further over."""
    mh.clear_pose(rig)
    mh.turn(rig, "upperarm_l", Y, 40)
    mh.turn(rig, "upperarm_r", Y, -40)
    mh.turn(rig, "upperarm_l", X, 12)                  # straight down past the stoop
    mh.turn(rig, "upperarm_r", X, 12)
    mh.turn(rig, "lowerarm_l", X, 5)
    mh.turn(rig, "lowerarm_r", X, 3)
    mh.turn(rig, "spine_01", Y, 1.5 * sway)
    mh.turn(rig, "spine_03", X, 9)
    mh.turn(rig, "neck_01", X, 16)
    mh.turn(rig, "head", X, -10)
    mh.turn(rig, "head", Y, -26 - 16 * jerk)


# (frame, left thigh, left knee, right thigh, right knee, swing), degrees; a
# thigh's minus swings it forward, a knee's plus bends it.
WALK_KEYS = ((0, -24, 6, 18, 18, 1.0), (12, -2, 10, -20, 44, 0.0), (24, 18, 18, -24, 6, -1.0),
             (36, -20, 44, -2, 10, 0.0), (48, -24, 6, 18, 18, 1.0))


def stride(rig: bpy.types.Object, legs: tuple) -> None:
    l_thigh, l_knee, r_thigh, r_knee, swing = legs
    stand(rig)
    mh.turn(rig, "upperarm_l", X, 4 * swing)
    mh.turn(rig, "upperarm_r", X, -4 * swing)
    mh.turn(rig, "spine_02", Z, 2 * swing)
    for side, thigh, knee in (("l", l_thigh, l_knee), ("r", r_thigh, r_knee)):
        mh.turn(rig, f"thigh_{side}", X, thigh)
        mh.turn(rig, f"calf_{side}", X, knee)
        mh.turn(rig, f"foot_{side}", X, -0.35 * knee)


def animate(rig: bpy.types.Object) -> None:
    rig.animation_data_create()
    # Every action is keyed before any NLA track exists: with tracks below
    # it, Blender adjusts a key at the scene's current frame to the stack's
    # blend, and the loops began in another pose than they ended in (found by
    # validate_assets.py's loop check, 11 Dec 2026).
    idle = bpy.data.actions.new("Idle-loop")             # 6 s
    rig.animation_data.action = idle
    for frame, sway, jerk in ((0, 0.0, 0.0), (60, 1.0, 0.0), (108, 0.3, 0.0), (110, 0.3, 1.0), (128, 0.2, 0.9),
                              (150, -0.5, 0.0), (180, 0.0, 0.0)):
        stand(rig, sway, jerk)
        mh.key_pose(rig, frame)
    rig.animation_data.action = None
    walk = bpy.data.actions.new("Walk-loop")
    rig.animation_data.action = walk
    for frame, *legs in WALK_KEYS:
        stride(rig, tuple(legs))
        mh.key_pose(rig, frame)
    rig.animation_data.action = None
    for act in (idle, walk):
        _track(rig.animation_data, act)
    mh.clear_pose(rig)


def _track(anim: bpy.types.AnimData, action: bpy.types.Action) -> None:
    track = anim.nla_tracks.new()
    track.name = action.name
    strip = track.strips.new(action.name, int(action.frame_range[0]), action)
    strip.name = action.name


def bounds(objects: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    """In the rest pose (the meshes as they are, not as the rig poses them)."""
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for o in objects:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
    return lo, hi


def preview(rig: bpy.types.Object, meshes: list[bpy.types.Object]) -> None:
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    rig.animation_data.use_nla = False
    mh.clear_pose(rig)
    preview_people.render(PREVIEWS / "tall_figure_rest", target=(0, 0, 1.25), dist=4.6,
                          views=((0, "front"), (35, "three_q"), (90, "side")))
    stand(rig)
    preview_people.render(PREVIEWS / "tall_figure_idle", target=(0, 0, 1.25), dist=4.6,
                          views=((0, "front"), (30, "three_q"), (90, "side")))
    stride(rig, WALK_KEYS[0][1:])
    preview_people.render(PREVIEWS / "tall_figure_walk", target=(0, 0, 1.25), dist=4.6, views=((90, "side"),))
    lo, hi = bounds(meshes)
    preview_people.render(PREVIEWS / "tall_figure_head", target=(0, -0.05, hi.z - 0.25), dist=1.2,
                          views=((20, "face"),), res=(640, 640))
    mh.clear_pose(rig)
    rig.animation_data.use_nla = True


def main() -> None:
    mh.start()
    body, rig = mh.human(PHENOTYPE, rig="game_engine", skin="young_caucasian_male/young_caucasian_male.mhmat",
                         eyes="", eyebrows="", eyelashes="", targets=TARGETS)
    mh.bake(body)
    body.name = body.data.name = f"{NAME}_Body"
    rig.name = f"{NAME}_Rig"
    mh.strip_helpers(body)
    head = egg_head(body, rig)
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in (body, head)]:
        bpy.data.objects.remove(obj)                    # nothing else: no eyes, no hair, no clothes
    for obj in (body, head):
        mh.name_material(obj, SKIN, (0.03, 0.03, 0.035))
        mh.tidy(obj)
    animate(rig)
    meshes = [body, head]
    lo, hi = bounds(meshes)
    for o in meshes:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris")
    print(f"  total tris: {sum(len(o.data.loop_triangles) for o in meshes)}")
    print(f"  bounds {tuple(round(c, 4) for c in lo)} .. {tuple(round(c, 4) for c in hi)}: {hi.z:.3f} m tall")
    mh.export([rig] + meshes, GLB, animated=True)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        preview(rig, meshes)
    print("TALL FIGURE DONE")


if __name__ == "__main__":
    main()
