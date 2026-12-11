"""The Occupant (story bible v1.0 section 2.2; docs/investigation/06 section 4:
"the same human base, faceless, near-black, light-absorbing, an unstable soft
edge"). Until now it was Maya's model drawn near black (owner, 10 Dec 2026:
"we need more detailing on the ghost models and every character"); this is
its own figure: a MakeHuman person (MPFB, CC0 assets: see mpfb_kit.py),
neither man nor woman, thin, a little too long in the neck, the forearms and
the fingers, with no clothes, no hair and no face: where the face should be
the head is smooth, the eyes' openings closed and the nose, lips and sockets
smoothed away. Godot draws it in the Occupant's own shader
(assets/shaders/occupant.gdshader: near black, light-absorbing, its edge
crawling), so its shape reads, never its skin.

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_occupant.py [-- --preview]

Animations (Godot loops those ending in "-loop" and drops the suffix), the
names Maya's figure had, so levels/part1/chase.gd and every scene that calls
the Occupant keep working (props/ghost/maya_ghost.gd plays them):
  Idle-loop  standing too still, the arms hanging straight, the head tipped
             a little; it sways, and once its head ticks over
  Walk-loop  slow and stiff, the arms hardly swinging (40 frames a cycle)
  Run-loop   bent forward, long strides, the arms hanging back
  Pounce     into a lunge at you in 8 frames, both arms reaching, then
             holding it, shaking

Writes assets/models/people/occupant/Occupant.glb and art_source/blender/
people/occupant.blend; with --preview, renders to art_source/blender/people/
previews/occupant_*. One material, `occupant_skin`. Blender axes: it faces
-Y, feet on z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import mpfb_kit as mh  # noqa: E402
import build_protagonist as bp  # noqa: E402  (pose helpers: aim, hang, relax_hand, local_turn)

ROOT = mh.ROOT
NAME = "Occupant"
GLB = ROOT / "assets" / "models" / "people" / "occupant" / f"{NAME}.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "occupant.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
SKIN = "occupant_skin"

PHENOTYPE = {"gender": 0.5, "age": 0.5, "muscle": 0.15, "weight": 0.18, "height": 0.62, "proportions": 0.3,
             "race": {"caucasian": 0.34, "african": 0.33, "asian": 0.33}}
TARGETS = {
    "measure-lowerarm-length-incr": 0.5, "measure-upperarm-length-incr": 0.25,
    "measure-neck-height-incr": 0.6, "measure-neck-circ-decr": 0.6,
    "measure-wrist-circ-decr": 0.7, "measure-upperarm-circ-decr": 0.5, "measure-calf-circ-decr": 0.4,
    "l-hand-fingers-length-incr": 0.7, "r-hand-fingers-length-incr": 0.7,
}
# The face cut away: the head's faces in front of this fraction of its depth
# (from the back), within the half width; the new surface relaxed this many
# times.
FACE_FROM, FACE_PASSES = 0.62, 120
FACE_HALF_WIDTH = 0.058      # the cut's half width (the ears stay)
FACE_ABOVE_JAW = 0.035       # the cut stops this far above the jaw's underside
FACE_SET_BACK = 0.022        # the new face lies this far behind where the nose's tip was
FACE_SUBDIV = 2              # how often the new surface's spokes are halved

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def faceless(body: bpy.types.Object) -> None:
    """No face: the front of the head (nose, lips, the eyes' sockets, the
    mouth's pocket) is cut away and the opening closed with a new surface,
    curved like the head's own (an ellipsoid on its bounds, set back from
    where the nose was) and relaxed into the cut's edge. The ears, the back
    of the head and the neck stay as they are."""
    head = mh.in_group(body, "head", 0.5)
    group = body.vertex_groups["head"].index
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    pts = [bm.verts[i].co.copy() for i in head]
    lo = Vector(map(min, *pts))
    hi = Vector(map(max, *pts))
    cx = (lo.x + hi.x) / 2
    depth = hi.y - lo.y                                     # it faces -Y: lo.y is the nose's tip

    def in_face(v) -> bool:
        t = (hi.y - v.co.y) / depth                         # 0 at the back of the head, 1 at the nose
        return (v.index in head and t > FACE_FROM and abs(v.co.x - cx) < FACE_HALF_WIDTH
                and v.co.z > lo.z + FACE_ABOVE_JAW)
    cut = [f for f in bm.faces if any(in_face(v) for v in f.verts)]
    bmesh.ops.delete(bm, geom=cut, context="FACES_ONLY")
    mh._drop_loose(bm)
    # Pieces left floating inside the head (the back of the mouth's pocket).
    bm.verts.ensure_lookup_table()
    seen, islands = set(), []
    for v in bm.verts:
        if v in seen:
            continue
        stack, island = [v], []
        seen.add(v)
        while stack:
            u = stack.pop()
            island.append(u)
            for e in u.link_edges:
                w = e.other_vert(u)
                if w not in seen:
                    seen.add(w)
                    stack.append(w)
        islands.append(island)
    islands.sort(key=len, reverse=True)
    for island in islands[1:]:
        bmesh.ops.delete(bm, geom=island, context="VERTS")
    rim = [e for e in bm.edges if e.is_boundary]
    # The head's own vertices are marked 1; the new ones come out below 1
    # (subdivision interpolates the mark). Python's handles on BMesh elements
    # do not survive topology changes, so the mark is a layer.
    own = bm.verts.layers.float.new("own")
    for v in bm.verts:
        v[own] = 1.0
    filled = bmesh.ops.holes_fill(bm, edges=rim, sides=0)["faces"]
    centres = bmesh.ops.poke(bm, faces=filled)["verts"]
    for v in centres:
        v[own] = 0.0
    for _ in range(FACE_SUBDIV):                            # finer toward the middle, where it curves most
        spokes = list({e for v in bm.verts if v[own] < 0.999 for e in v.link_edges})
        bmesh.ops.subdivide_edges(bm, edges=spokes, cuts=1, use_grid_fill=True)
    fresh = [v for v in bm.verts if v[own] < 0.999]
    patch = list({f for v in fresh for f in v.link_faces})
    patch = bmesh.ops.triangulate(bm, faces=patch)["faces"]
    patch_edges = list({e for f in patch for e in f.edges if not e.is_boundary and any(u[own] < 0.999 for u in e.verts)})
    bmesh.ops.beautify_fill(bm, faces=patch, edges=patch_edges)
    fresh = [v for v in bm.verts if v[own] < 0.999]
    uv = bm.loops.layers.uv.active
    if uv:                                                  # one spot of the skin's map (the material has none)
        rim_uv = [lp[uv].uv.copy() for v in bm.verts if v[own] >= 0.999 and v.is_valid
                  for lp in v.link_loops if any(u[own] < 0.999 for u in lp.face.verts)]
        mid_uv = sum(rim_uv, rim_uv[0] * 0) / max(len(rim_uv), 1) if rim_uv else None
        if mid_uv is not None:
            for v in fresh:
                for lp in v.link_loops:
                    lp[uv].uv = mid_uv
    centre = Vector((cx, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2 + 0.01))
    radii = Vector(((hi.x - lo.x) / 2 * 0.98, (hi.y - lo.y) / 2 - FACE_SET_BACK, (hi.z - lo.z) / 2))

    def on_shell(p: Vector) -> Vector:
        d = p - centre
        q = Vector((d.x / radii.x, d.y / radii.y, d.z / radii.z))
        return centre + d / max(q.length, 1e-6)
    deform = bm.verts.layers.deform.verify()
    for v in fresh:
        v.co = on_shell(v.co)
        v[deform].clear()
        v[deform][group] = 1.0
    for _ in range(FACE_PASSES):
        moved = {}
        for v in fresh:
            ns = [e.other_vert(v) for e in v.link_edges]
            mid = sum((n.co for n in ns), Vector()) / len(ns)
            relaxed = v.co.lerp(mid, 0.5)
            moved[v] = on_shell(relaxed).lerp(relaxed, 0.6)
        for v, co in moved.items():
            v.co = co
    bm.verts.layers.float.remove(own)
    for f in bm.faces:
        f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()
    print(f"  face: {len(cut)} faces cut, {len(islands) - 1} pieces inside dropped, {len(filled)} opening(s), "
          f"{len(fresh)} new vertices")


# --- Poses ---------------------------------------------------------------------------

def stand(rig: bpy.types.Object, sway: float = 0.0, tick: float = 0.0) -> None:
    """Too still: upright, the shoulders a little raised, arms hanging
    straight with the fingers apart, the head tipped; `sway` -1..1 leans it,
    `tick` 0..1 snaps the head over."""
    mh.clear_pose(rig)
    mh.turn(rig, "spine_01", Y, 1.5 * sway)
    mh.turn(rig, "spine_03", X, 4)
    mh.turn(rig, "clavicle_l", Y, -4)
    mh.turn(rig, "clavicle_r", Y, 4)
    mh.turn(rig, "neck_01", X, 8)
    mh.turn(rig, "head", X, -4)
    mh.turn(rig, "head", Y, 12 + 18 * tick)
    for side in ("l", "r"):
        bp.hang(rig, side)
        for finger in bp.FINGERS:
            bp.local_turn(rig, f"{finger}_01_{side}", X, -8)       # undo some of the relaxed curl: spread, open


# (frame, left thigh, left knee, right thigh, right knee, swing)
WALK_KEYS = ((0, -20, 6, 16, 16, 1.0), (10, -2, 10, -16, 40, 0.0), (20, 16, 16, -20, 6, -1.0),
             (30, -16, 40, -2, 10, 0.0), (40, -20, 6, 16, 16, 1.0))
RUN_KEYS = ((0, -40, 14, 32, 60, 1.0), (5, -6, 24, -40, 90, 0.0), (10, 32, 60, -40, 14, -1.0),
            (15, -40, 90, -6, 24, 0.0), (20, -40, 14, 32, 60, 1.0))


def stride(rig: bpy.types.Object, legs: tuple, run: bool) -> None:
    l_thigh, l_knee, r_thigh, r_knee, swing = legs
    stand(rig)
    if run:
        for bone, deg in (("spine_01", 14), ("spine_02", 12), ("spine_03", 8)):
            mh.turn(rig, bone, X, deg)
        mh.turn(rig, "neck_01", X, -14)
        mh.turn(rig, "head", X, -16)
        for side in ("l", "r"):
            mh.turn(rig, f"upperarm_{side}", X, 34)                # trailing back, loose
            mh.turn(rig, f"lowerarm_{side}", X, 10)
        mh.turn(rig, "spine_02", Z, 5 * swing)
    else:
        mh.turn(rig, "upperarm_l", X, 3 * swing)
        mh.turn(rig, "upperarm_r", X, -3 * swing)
    for side, thigh, knee in (("l", l_thigh, l_knee), ("r", r_thigh, r_knee)):
        mh.turn(rig, f"thigh_{side}", X, thigh)
        mh.turn(rig, f"calf_{side}", X, knee)
        mh.turn(rig, f"foot_{side}", X, -0.35 * knee)


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    """Coming at you: bent forward, the head pushed at your face, both arms
    reaching, the fingers spread; one leg trailing."""
    mh.clear_pose(rig)
    for bone, deg in (("spine_01", 10), ("spine_02", 10), ("spine_03", 8)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -14 + 3 * jitter)
    mh.turn(rig, "head", X, -12)
    mh.turn(rig, "head", Y, 8 * jitter)
    for side, sign in (("l", 1), ("r", -1)):
        bp.aim(rig, f"upperarm_{side}", (sign * 0.25, -0.95, 0.15 + 0.03 * jitter * sign))
        bp.aim(rig, f"lowerarm_{side}", (sign * 0.1, -0.98, 0.05))
        bp.aim(rig, f"hand_{side}", (sign * 0.05, -0.97, -0.15))
        for finger in bp.FINGERS:
            for joint, deg in (("01", 18), ("02", 26), ("03", 20)):
                bp.local_turn(rig, f"{finger}_{joint}_{side}", X, deg)
    mh.turn(rig, "thigh_l", X, 28)
    mh.turn(rig, "calf_l", X, 38)
    mh.turn(rig, "thigh_r", X, -14)
    mh.turn(rig, "calf_r", X, 22)
    mh.turn(rig, "foot_l", X, -25)
    mh.turn(rig, "foot_r", X, -20)


def animate(rig: bpy.types.Object) -> None:
    rig.animation_data_create()
    # Every action is keyed before any NLA track exists: with tracks below
    # it, Blender adjusts a key at the scene's current frame to the stack's
    # blend, and the loops began in another pose than they ended in (found by
    # validate_assets.py's loop check, 11 Dec 2026).
    made = []

    def action(name: str, keys) -> None:
        act = bpy.data.actions.new(name)
        rig.animation_data.action = act
        for frame, pose in keys:
            pose()
            mh.key_pose(rig, frame)
        made.append(act)
        rig.animation_data.action = None

    action("Idle-loop", [(f, lambda s=s, t=t: stand(rig, s, t)) for f, s, t in
                         ((0, 0.0, 0.0), (70, 0.8, 0.0), (118, 0.3, 0.0), (120, 0.3, 1.0), (136, 0.2, 0.9),
                          (160, -0.5, 0.0), (210, 0.0, 0.0))])
    action("Walk-loop", [(f, lambda k=k: stride(rig, k, False)) for f, *k in WALK_KEYS])
    action("Run-loop", [(f, lambda k=k: stride(rig, k, True)) for f, *k in RUN_KEYS])
    action("Pounce", [(0, lambda: stand(rig))] + [(f, lambda j=j: lunge(rig, j)) for f, j in
                                                  ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5))])
    for act in made:
        bp._track(rig.animation_data, act)
    mh.clear_pose(rig)


def head_front(rig: bpy.types.Object, body: bpy.types.Object) -> Vector:
    """Where its eyes would be (the front of the head at eye height), as posed."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = body.evaluated_get(dg).to_mesh()
    head_bone = rig.matrix_world @ rig.pose.bones["head"].head
    pts = [body.matrix_world @ v.co for v in me.vertices]
    top = max(p.z for p in pts)
    eye_z = head_bone.z + (top - head_bone.z) * 0.45
    near = [p for p in pts if abs(p.z - eye_z) < 0.015 and abs(p.x - head_bone.x) < 0.04]
    front = min(near, key=lambda p: p.y) if near else head_bone
    body.evaluated_get(dg).to_mesh_clear()
    return front


def preview(rig: bpy.types.Object, body: bpy.types.Object) -> None:
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    rig.animation_data.use_nla = False
    stand(rig)
    preview_people.render(PREVIEWS / "occupant_idle", target=(0, 0, 0.9), dist=2.9,
                          views=((0, "front"), (35, "three_q"), (90, "side")))
    head = rig.matrix_world @ rig.pose.bones["head"].head
    preview_people.render(PREVIEWS / "occupant_face", target=tuple(head + Vector((0, -0.02, 0.08))), dist=0.7,
                          views=((0, "front"), (30, "three_q"), (80, "side")), res=(560, 560))
    stride(rig, RUN_KEYS[1][1:], True)
    preview_people.render(PREVIEWS / "occupant_run", target=(0, 0, 0.9), dist=2.9, views=((80, "side"),))
    stride(rig, WALK_KEYS[0][1:], False)
    preview_people.render(PREVIEWS / "occupant_walk", target=(0, 0, 0.9), dist=2.9, views=((80, "side"),))
    lunge(rig)
    preview_people.render(PREVIEWS / "occupant_pounce", target=(0, -0.2, 1.0), dist=2.9,
                          views=((10, "front"), (70, "side")))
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
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH" and o is not body]:
        bpy.data.objects.remove(obj)
    faceless(body)
    # Nothing it has needs its skin's markings: genitals and nipples go
    # smooth with the rest (a mannequin's body, not a person's).
    for group in ("genitals", "nipple", "nippleTip"):
        if group in body.vertex_groups:
            _smooth_group(body, group, 30)
    mh.name_material(body, SKIN, (0.03, 0.03, 0.035))
    mh.tidy(body)
    animate(rig)
    lunge(rig)
    eyes = head_front(rig, body)
    # Godot, in occupant.tscn's frame (the model turned to face -Z): (-x, z, y).
    print(f"  head front lunging: Godot ({-eyes.x:.3f}, {eyes.z:.3f}, {eyes.y:.3f})")
    mh.clear_pose(rig)
    body.data.calc_loop_triangles()
    lo = Vector(map(min, *[v.co for v in body.data.vertices]))
    hi = Vector(map(max, *[v.co for v in body.data.vertices]))
    print(f"  {body.name}: {len(body.data.vertices)} verts, {len(body.data.loop_triangles)} tris")
    print(f"  bounds {tuple(round(c, 4) for c in lo)} .. {tuple(round(c, 4) for c in hi)}: {hi.z:.3f} m tall")
    mh.export([rig, body], GLB, animated=True)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        preview(rig, body)
    print("OCCUPANT DONE")


def _smooth_group(body: bpy.types.Object, group: str, passes: int) -> None:
    ids = mh.in_group(body, group, 0.2)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    verts = [bm.verts[i] for i in ids if i < len(bm.verts)]
    for _ in range(passes):
        bmesh.ops.smooth_vert(bm, verts=verts, factor=0.6, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(body.data)
    bm.free()


if __name__ == "__main__":
    main()
