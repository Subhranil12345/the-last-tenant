"""The Occupant (story bible v1.0 section 2.2; docs/investigation/06 section 4:
"the same human base, faceless, near-black, light-absorbing, an unstable soft
edge"), rebuilt from scratch on a MetaHuman (owner, 12 Dec 2026: "build the
characters from scratch ... as realistic as possible"; the Occupant stays
flat black: owner, 11 Dec 2026). A real body's anatomy, a too-thin one (the
preset Walter at the body constraints' extremes: tall, no fat, no muscle,
long arms; tools/unreal/build_characters.py), with no hair and no face: the
eyes' and mouth's openings closed and the face smoothed away under a soft
mask, ears and all. Dressed as a resident it copies (the Japanese
conversion's brief 6.3: "imitates human occupancy: an almost-correct
silhouette"; owner, 13 Dec 2026: the bare figure read as a mannequin with
no textures): a cardigan and slacks, both a little wrong, the sleeves and
the legs too short on its long limbs, soaked near black but woven cloth
under a torch (occupant_cardigan, occupant_slacks). Godot draws it in the Occupant's shader
(assets/shaders/occupant.gdshader: near black, light-absorbing, its edge
crawling), so its shape reads, never its skin.

    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Occupant
    blender --background --factory-startup --python tools/blender/build_occupant.py [-- --preview]

Animations (Godot loops those ending in "-loop" and drops the suffix), the
names every scene that calls the Occupant uses (levels/part1/chase.gd ...):
  Idle-loop  lurking (tools/blender/mh_gait.py lurk): its weight on the good
             leg, the bad one straight behind on its toes, turned in;
             hunched, heaving, a jolt through it
  Walk-loop  its limp (mh_gait.py limp; owner, 21 Dec 2026: "it should walk
             sluggishly ... drag one of its legs"): a lurching step of the
             good leg, the stiff right leg hauled up after it on its toes;
             played at Occupant.WALK_SPEED (mh_gait.LIMP_SPEED, 0.64 m/s)
  Run-loop   its limp at speed (mh_gait.py run; owner, 23 Dec 2026: "the
             footsteps of the ghost does not go well"; it was a captured
             jogger's, and its feet skated): Occupant.RUN_SPEED, 3.0 m/s
  Crawl-loop on its hands, low enough for an air duct, the stiff leg dragged
             (mh_gait.py crawl; "make it crawl"): Occupant.CRAWL_SPEED, 0.9 m/s
  Pounce     into a lunge at you in 8 frames, both arms reaching, shaking
  Mannequin  a shop mannequin's stance, held (props/mannequin: its bare body
             in plastic in the flooded room; owner, 21 Dec 2026)

Writes assets/models/people/occupant/Occupant.glb and art_source/blender/
people/occupant.blend. Materials `occupant_skin`, `occupant_cardigan`,
`occupant_shirt`, `occupant_slacks`. Blender axes: it
faces -Y, feet on z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import camcorder_grip as cg  # noqa: E402  (bone helpers)
import mh_anim as ma  # noqa: E402
import mh_clothes as mc  # noqa: E402
import mh_gait as mg  # noqa: E402
import mh_kit as mk  # noqa: E402
import mh_people as mp  # noqa: E402
import mpfb_kit as mh  # noqa: E402

ROOT = mk.ROOT
KEY, NAME, PREFIX = "occupant", "Occupant", "occupant"
GLB = ROOT / "assets" / "models" / "people" / "occupant" / f"{NAME}.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "occupant.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
SKIN = "occupant_skin"
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
SPEC = {"body_lod": 1, "head_lod": 2}
FACE_RADIUS = (0.05, 0.085)       # the smoothing mask: full inside, none past (metres from the face's middle)
FACE_PASSES = 90


def _ellipsoid(points: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Axis-aligned ellipsoid through points (least squares): centre, radii."""
    x, y, z = points.T
    a = np.c_[x * x, y * y, z * z, x, y, z]
    coef, *_ = np.linalg.lstsq(a, np.ones(len(points)), rcond=None)
    A, B, C, D, E, F = coef
    centre = np.array([-D / (2 * A), -E / (2 * B), -F / (2 * C)])
    g = 1 + A * centre[0] ** 2 + B * centre[1] ** 2 + C * centre[2] ** 2
    radii = np.sqrt(g / np.array([A, B, C]))
    return centre, radii


def faceless(head: bpy.types.Object, face_centre: Vector) -> None:
    """The face taken away: what faces into the skull under the face (the
    mouth's inside, the nostrils) is deleted and the holes closed, then the
    face is smoothed flat under a soft mask. Smoothing with the cavities left
    in kept the eyes' slits and a dark slot of a mouth; projecting the face
    onto an egg fitted to the skull gave it a muzzle (12 Dec 2026)."""
    m = head.matrix_world
    inv = m.inverted()
    centre_f = np.array(face_centre)
    inner, outer = FACE_RADIUS

    def mask_of(co: np.ndarray) -> np.ndarray:
        r = np.linalg.norm(co - centre_f, axis=1)
        front = co[:, 1] < centre_f[1] + 0.05
        return np.clip((outer - r) / (outer - inner), 0.0, 1.0) * front

    bm = bmesh.new()
    bm.from_mesh(head.data)
    bm.verts.ensure_lookup_table()
    co = np.array([tuple(m @ v.co) for v in bm.verts])
    mask = mask_of(co)
    skull = co[(co[:, 2] > centre_f[2] - 0.02) & (mask == 0.0)]
    c, radii = _ellipsoid(skull)
    normals = np.array([tuple(m.to_3x3() @ v.normal) for v in bm.verts])
    inward = np.einsum("ij,ij->i", normals, co - c) < 0.0       # the mouth's inside, the nostrils: facing in
    cavity = [bm.verts[i] for i in np.nonzero((mask > 0.1) & inward)[0]]
    bmesh.ops.delete(bm, geom=cavity, context="VERTS")
    holes = 0
    while True:
        edges = [e for e in bm.edges if e.is_boundary]
        # Leave the neck's opening (the lowest boundary) open.
        groups = []
        seen = set()
        for e in edges:
            if e.index in seen:
                continue
            group, stack = [], [e]
            while stack:
                x = stack.pop()
                if x.index in seen:
                    continue
                seen.add(x.index)
                group.append(x)
                for v in x.verts:
                    stack += [y for y in v.link_edges if y.is_boundary and y.index not in seen]
            groups.append(group)
        neck = min(groups, key=lambda g: min((m @ v.co).z for e in g for v in e.verts))
        others = [g for g in groups if g is not neck]
        if not others or holes > 20:
            break
        for g in others:
            bmesh.ops.holes_fill(bm, edges=g, sides=0)
            holes += 1
        bm.edges.index_update()
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    co = np.array([tuple(m @ v.co) for v in bm.verts])
    mask = mask_of(co)
    neighbours = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
    for _ in range(FACE_PASSES * 2):
        avg = np.array([co[n].mean(axis=0) if n else co[i] for i, n in enumerate(neighbours)])
        co = co + (avg - co) * (0.6 * mask)[:, None]
    for v, p in zip(bm.verts, co):
        v.co = inv @ Vector(p)
    bm.normal_update()
    bm.to_mesh(head.data)
    bm.free()
    for p in head.data.polygons:
        p.use_smooth = True
    print(f"  faceless: {len(cavity)} cavity vertices gone, {holes} holes closed, {int((mask > 0).sum())} vertices smoothed")


def figure(key: str, name: str) -> mp.Person:
    """The bare figure: body and smoothed head as one mesh on the rig."""
    p = mp.assemble(key, name, PREFIX, SPEC)
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    for part in ("eyes", "teeth", "lashes", "eyeshell"):
        if part in p.head:
            bpy.data.objects.remove(p.head.pop(part))
    head = p.head["skin"]
    if head.data.shape_keys:
        head.shape_key_clear()
    faceless(head, eyes + Vector((0.0, 0.0, -0.035)))
    body = mc.join([p.body, head], f"{name}_Body")
    mk.weld(body, 1e-4)                       # the neck seam: head and body meet there
    mc.clean(body, 1e-5)                      # what the face's surgery left: slivers, loose ends
    p.body = body
    p.head = {}
    mk.name_material(body, SKIN)
    p.eyes_at = eyes                          # where its eyes were (for eye_offset)
    return p


HAND = {"hand*", "thumb*", "index_*", "middle_*", "ring_*", "pinky*"}
FEET = {"foot*", "ball*", "bigtoe*", "indextoe*", "middletoe*", "ringtoe*", "littletoe*"}


def clothes(p: mp.Person) -> list[bpy.types.Object]:
    """A resident's cardigan and slacks, made on its body: the cardigan's
    sleeves stop well short of its wrists, the slacks a hand above its
    ankles (an almost-correct silhouette)."""
    body = p.body
    w = lambda bones: mc.weight_of(body, bones)
    torso = w({"spine*", "clavicle*", "upperarm*", "lowerarm*"})
    arms = w({"upperarm*", "lowerarm*"})
    hand = w(HAND)
    neck = w({"neck_01", "neck_02", "head"})
    legs = w({"pelvis", "thigh*", "calf*"})
    feet = w(FEET)
    wrists = [p.rig.matrix_world @ p.rig.pose.bones[f"hand_{s}"].head for s in ("l", "r")]
    ankles = [p.rig.matrix_world @ p.rig.pose.bones[f"foot_{s}"].head for s in ("l", "r")]
    cardigan = mc.shell(body, f"{NAME}_Cardigan",
                        lambda i, co: (torso[i] > 0.5 or (legs[i] > 0.5 and co.z > 0.88)) and hand[i] < 0.2
                        and neck[i] < 0.3 and co.z > 0.88 and min((co - wr).length for wr in wrists) > 0.11,
                        # Down over the slacks' waist, 1.2 cm outside them (no
                        # bare midriff; no two surfaces in one place).
                        lambda i, co: 0.014 if arms[i] > 0.5 else 0.03)
    mc.relax(cardigan, iterations=10, factor=0.5)
    # Open down the front, over a pale shirt: garments that read as garments
    # (a cardigan and slacks alone, in one dark tone, read as a bodysuit).
    mc.open_front(cardigan, 0.065, -0.03, 1.44)
    shirt = mc.shell(body, f"{NAME}_Shirt",
                     lambda i, co: torso[i] > 0.5 and arms[i] < 0.3 and hand[i] < 0.2 and neck[i] < 0.3 and co.z > 0.9,
                     lambda i, co: 0.014)
    mc.relax(shirt, iterations=6, factor=0.4)
    slacks = mc.shell(body, f"{NAME}_Slacks",
                      lambda i, co: legs[i] > 0.5 and feet[i] < 0.2 and co.z < 1.0
                      and min((co - an).length for an in ankles) > 0.12,
                      lambda i, co: 0.018)
    # Its body is a low level of detail: smoothed much, the thin shell sank
    # into its knees and shins and its crotch stretched open (13 Dec 2026).
    mc.relax(slacks, iterations=6, factor=0.4)
    for obj in (cardigan, shirt, slacks):
        mc.clear_of(obj, body, gap=0.012 if obj is not shirt else 0.008)
        mc.clean(obj)
    mk.name_material(cardigan, "occupant_cardigan")
    mk.name_material(shirt, "occupant_shirt")
    mk.name_material(slacks, "occupant_slacks")
    for obj in (cardigan, shirt, slacks):
        mc.metre_uvs(obj)
        mc.skin_from_origin(obj, body, p.rig)
        strays = mc.drop_far_weights(obj, p.rig)
        print(f"  {obj.name}: {len(obj.data.vertices)} verts, {strays} stray weights dropped, longest edge {mc.longest_edge(obj) * 1000:.0f} mm")
    gone = mh.hide_covered(body, [cardigan, shirt, slacks])
    print(f"  body: {gone} vertices under the clothes removed")
    return [cardigan, shirt, slacks]


def stoop(rig: bpy.types.Object, amount: float = 1.0, tilt: float = 12.0) -> None:
    mh.turn(rig, "spine_05", X, 5 * amount)
    mh.turn(rig, "neck_01", X, 6 * amount)
    mh.turn(rig, "head", Y, tilt)


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    mk.clear_pose(rig)
    for bone, deg in (("spine_01", 10), ("spine_03", 12), ("spine_05", 8)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -12 + 3 * jitter)
    for side, sign in (("l", 1), ("r", -1)):
        cg.aim(rig, f"upperarm_{side}", (0.2 * sign, -0.96, 0.2 + 0.03 * jitter))
        cg.aim(rig, f"lowerarm_{side}", (0.1 * sign, -0.99, 0.06))
        cg.aim(rig, f"hand_{side}", (0.05 * sign, -0.98, -0.15))
        cg.relax_hand(rig, side, 1.6)
    mh.turn(rig, "thigh_r", X, -30)
    mh.turn(rig, "calf_r", X, 24)
    mh.turn(rig, "thigh_l", X, 14)
    mh.turn(rig, "calf_l", X, 20)


def mannequin(rig: bpy.types.Object) -> None:
    """A shop mannequin's stance: straight and level, the arms a little out
    from the sides, the elbows barely bent, the hands open."""
    mk.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        cg.aim(rig, f"upperarm_{side}", (0.24 * sign, 0.02, -1.0))
        cg.aim(rig, f"lowerarm_{side}", (0.2 * sign, -0.1, -1.0))
        cg.aim(rig, f"hand_{side}", (0.14 * sign, -0.08, -1.0))
        cg.relax_hand(rig, side, 0.45)


def animate(p: mp.Person, key: str) -> None:
    rig = p.rig
    bpy.context.scene.render.fps = mg.FPS          # (an imported clip used to set it)
    # Its stance and its gaits are keyed from paths (mh_gait.py), not captured.
    made = [mg.lurk(rig, "Idle-loop"),
            mg.limp(rig, "Walk-loop"),
            mg.run(rig, "Run-loop"),
            mg.crawl(rig, "Crawl-loop"),
            ma.key_static(rig, "Pounce", [(0, lambda r: mk.clear_pose(r))] +
                          [(f, lambda r, j=j: lunge(r, j)) for f, j in ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5))]),
            ma.key_static(rig, "Mannequin", [(0, mannequin), (1, mannequin)])]
    rig.animation_data.action = None
    for act in made:
        ma.push_track(rig, act, act.name)
    mk.clear_pose(rig)


def main() -> None:
    mk.start()
    p = figure(KEY, NAME)
    worn = clothes(p)
    cg.curl_axes(p.rig, "r")
    cg.curl_axes(p.rig, "l")
    animate(p, KEY)
    # Where its face is in the lunge, for props/occupant/occupant.tscn eye_offset.
    p.rig.animation_data.use_nla = False
    p.rig.animation_data.action = bpy.data.actions["Pounce"]
    bpy.context.scene.frame_set(8)
    bpy.context.view_layer.update()
    head = p.rig.matrix_world @ p.rig.pose.bones["head"].head
    print(f"  head in the lunge (Blender): {tuple(round(c, 3) for c in head)}")
    p.rig.animation_data.action = None
    p.rig.animation_data.use_nla = True
    bpy.context.scene.frame_set(0)
    p.body.data.calc_loop_triangles()
    print(f"  {p.body.name}: {len(p.body.data.vertices)} verts, {len(p.body.data.loop_triangles)} tris")
    mh.export([p.rig, p.body, *worn], GLB, animated=True)
    if "--preview" in sys.argv:
        preview(p, "occupant")
    for o in [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("OCCUPANT DONE")


def preview(p: mp.Person, prefix: str) -> None:
    mp.studio()
    mp.preview_material(bpy.data.materials[p.body.material_slots[0].material.name], colour=(0.05, 0.05, 0.055), roughness=0.7)
    rig = p.rig
    rig.animation_data.use_nla = False
    top = max((rig.matrix_world @ rig.data.bones["head"].head_local).z, 1.0)
    for name, action, frame, angle in (("idle_front", "Idle-loop", 0, 0), ("idle_three_q", "Idle-loop", 0, 35),
                                       ("walk_side", "Walk-loop", 20, 90), ("run_side", "Run-loop", 3, 90), ("crawl_side", "Crawl-loop", 4, 90),
                                       ("pounce_side", "Pounce", 12, 70)):
        if action not in bpy.data.actions:          # the tall figure has only Idle and Walk
            continue
        rig.animation_data.action = bpy.data.actions[action]
        bpy.context.scene.frame_set(frame)
        mp.shoot(PREVIEWS / f"{prefix}_{name}.png", Vector((0, 0, top * 0.55)), angle, top * 2.6, 50, size=(800, 1000))
    rig.animation_data.action = None
    face = rig.matrix_world @ rig.pose.bones["head"].head
    mk.clear_pose(rig)
    mp.shoot(PREVIEWS / f"{prefix}_face.png", face + Vector((0, -0.02, 0.05)), 20, 0.9, 85, size=(700, 800))
    rig.animation_data.use_nla = True


if __name__ == "__main__":
    main()
