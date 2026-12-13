"""The investigator (story bible v1.0 section 4: Indian, late twenties, an
ordinary build; docs/investigation/06: "rain jacket, jeans, shoulder bag"),
rebuilt from scratch as a MetaHuman (owner, 12 Dec 2026: "build the
characters from scratch I dont like them make them as realistic as possible").

    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Him
    python tools/textures/make_people_maps.py him
    blender --background --factory-startup --python tools/blender/build_protagonist.py [-- --preview]

His head, skin, eyes, teeth, hair and brows are MetaHuman Creator's (face:
the preset Mateo, a quarter of Dominic blended in; tools/unreal/
build_characters.py); his clothes are made here on his body
(tools/blender/mh_clothes.py): a dark navy rain jacket, loose, zipped, with a
stand-up collar that holds a packed hood, pocket flaps and elastic cuffs;
dark jeans, draped; worn grey trainers; a canvas crossbody bag on his left
hip. Idle and Walk are MetaHuman's motion capture; the rest are posed on
them here.

Two models:

  Protagonist.glb       all of him, rigged (MetaHuman's 341-bone body plus
                        the two eyes), for 307's TV feed, the false clips,
                        his double and the cot. `CamcorderSocket` on his
                        right hand is where the camcorder sits when he holds
                        it (Film, FilmWalk), as the first-person arm holds it.
  Protagonist_Arm.glb   his right forearm and hand, sleeve and all, gripping
                        the camcorder (camcorder_grip.py: solved, not posed),
                        static, in the camcorder's own frame.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop      MetaHuman's standing idle (motion capture)
  Walk-loop      MetaHuman's walk (motion capture), in place
  Bowed-loop     the idle, head hung (his double before it looks up)
  Film-loop      the idle, holding the camcorder lowered in his right hand
  FilmWalk-loop  the walk, holding it
  Sit-loop       on the edge of a cot (seat 0.45 m), forearms on his knees
  SitBowed-loop  the same, head hung

Writes assets/models/people/protagonist/{Protagonist,Protagonist_Arm}.glb and
art_source/blender/people/protagonist.blend; with --preview, renders to
art_source/blender/people/previews/protagonist_*. Blender axes: he faces -Y,
feet on z = 0 (Godot: he faces +Z; props/people/stand_in_man.gd turns him).
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import camcorder_grip as cg  # noqa: E402
import mh_anim as ma  # noqa: E402
import mh_clothes as mc  # noqa: E402
import mh_kit as mk  # noqa: E402
import mh_people as mp  # noqa: E402
import mpfb_kit as mh  # noqa: E402  (generic helpers: hide_covered, turn, export)

ROOT = mk.ROOT
KEY, NAME, PREFIX = "him", "Protagonist", "protagonist"
GLB_DIR = ROOT / "assets" / "models" / "people" / "protagonist"
GLB = GLB_DIR / f"{NAME}.glb"
ARM_GLB = GLB_DIR / f"{NAME}_Arm.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "protagonist.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

SPEC = {
    "body_lod": 0,                      # LOD0: his hands are seen a hand's length away
    "head_lod": 1,
    "hair": ("Hair_S_Messy", 1),
    "brows": ("Eyebrows_M_Natural", 0),
}
SOLE = 0.016                            # the trainers' sole: he stands this much higher
SOLE_LIFT = 0.0015                      # the sole's underside above the floor
SEAT = 0.45
JACKET_MAX_EDGE = 0.06                  # longer, a face was stretched (the cuff's fin, 13 Dec 2026)

# His clothes' colours (preview only; the game's are the .tres materials).
COLOURS = {"jacket": (0.018, 0.024, 0.034), "jacket_trim": (0.014, 0.018, 0.026), "zip": (0.01, 0.01, 0.012),
           "trousers": (0.035, 0.037, 0.032), "shirt": (0.09, 0.1, 0.11), "shoes": (0.30, 0.29, 0.27),
           "bag": (0.03, 0.03, 0.03),
           "strap": (0.03, 0.03, 0.025)}

HAND = {"hand*", "thumb*", "index_*", "middle_*", "ring_*", "pinky*"}
TOES = {"bigtoe*", "indextoe*", "middletoe*", "ringtoe*", "littletoe*"}


# --- Clothes -------------------------------------------------------------------------

def jacket_of(body: bpy.types.Object) -> bpy.types.Object:
    w = lambda bones: mc.weight_of(body, bones)
    torso = w({"spine*", "clavicle*", "upperarm*", "lowerarm*", "neck_01"})
    arms = w({"upperarm*", "lowerarm*"})
    hand = w(HAND)
    neck = w({"neck_01", "neck_02", "head"})
    limbs = w({"upperarm*", "lowerarm*", "thigh*", "calf*"} | HAND)
    jacket = mc.shell(body, f"{NAME}_Jacket",
                      lambda i, co: torso[i] > 0.5 and hand[i] < 0.2 and neck[i] < 0.6 and co.z > 0.95,
                      lambda i, co: 0.024 if arms[i] > 0.5 else 0.030 + 0.016 * min(1.0, max(0.0, (1.25 - co.z) / 0.3)))
    mc.relax(jacket, iterations=25, factor=0.6)
    info = [(mc.loop_centre(jacket, l), l) for l in mc.boundary_loops(jacket)]
    middle = [t for t in info if abs(t[0].x) < 0.15]
    hem = min(middle, key=lambda t: t[0].z)[1]
    collar = max(middle, key=lambda t: t[0].z)[1]
    before = len(jacket.data.vertices)
    mc.extend_loop(jacket, hem, Vector((0, 0, -0.035)), 4)
    hem_verts = set(range(before, len(jacket.data.vertices)))
    mc.hang_clear(jacket, body, hem_verts, gap=0.035, above=0.18, exclude=limbs)
    # The stand-up collar (it holds the packed hood): in to the neck, then up.
    mc.extend_loop(jacket, collar, Vector((0, 0, 0.018)), 3, taper=lambda k: 0.8 if k == 1 else 0.97)
    for c, l in [t for t in info if abs(t[0].x) >= 0.15]:          # elastic cuffs gathered at the wrists
        d = (c - Vector((math.copysign(0.2, c.x), c.y, 1.3))).normalized()
        mc.extend_loop(jacket, l, d * 0.004, 1, taper=lambda k: 0.82)
    mc.relax(jacket, iterations=4, factor=0.4)
    mc.clear_of(jacket, body, gap=0.008)
    mc.relax(jacket, iterations=3, factor=0.3)
    mc.clear_of(jacket, body, gap=0.006, passes=1)
    co = np.array([jacket.matrix_world @ v.co for v in jacket.data.vertices])
    # The sleeves and everything from the chest up keep the shell's shape;
    # only the lower jacket hangs. Free there, the recast body (13 Dec 2026)
    # pinched the cloth under the armpits into faces 9 cm long.
    origins = np.array([d.value - 1 for d in jacket.data.attributes["origin"].data])
    sleeve = (origins >= 0) & (arms[np.maximum(origins, 0)] > 0.5)
    pin = np.maximum(np.clip((co[:, 2] - 1.1) / 0.1, 0.0, 1.0), 0.9 * sleeve)
    mc.drape(jacket, pin, frames=30, stiffness=20.0)
    # The drape laid the lower jacket onto the small of his back, and the
    # shirt band and the trousers' waist (1.2-1.6 cm off him) came through it
    # (13 Dec 2026): its body below the chest (not the sleeves, nor the
    # armpits, which stretched) stands at least 2.5 cm off him again.
    jm = jacket.matrix_world
    lower = {v.index for v in jacket.data.vertices
             if not sleeve[v.index] and (jm @ v.co).z < 1.08 and abs((jm @ v.co).x) < 0.17}
    mc.clear_of(jacket, body, gap=0.025, passes=2, only=lower)
    mc.clean(jacket)
    longest = mc.longest_edge(jacket)
    print(f"  jacket: longest edge {longest * 1000:.0f} mm")
    assert longest <= JACKET_MAX_EDGE, f"the jacket has a {longest * 1000:.0f} mm edge: a stretched face (a fin)"
    return jacket


def jacket_details(jacket: bpy.types.Object) -> list[bpy.types.Object]:
    """The zip up the front, two pocket flaps."""
    tree = mc.surface_tree(jacket)

    def front(x: float, z: float) -> Vector | None:
        return tree.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0]

    path = [p for p in (front(0.0, z) for z in (0.86, 0.95, 1.1, 1.25, 1.38, 1.48, 1.53)) if p is not None]
    out = [mc.ribbon(f"{NAME}_Zip", jacket, path, 0.011, 0.003, 0.0015, samples=70)]
    for s in (-1, 1):
        centre = front(0.11 * s, 1.0) or Vector((0.11 * s, -0.15, 1.0))
        out.append(mc.patch(f"{NAME}_Pocket{'L' if s > 0 else 'R'}", jacket, centre,
                            Vector((1, 0, 0.25 * s)).normalized(), Vector((-0.25 * s, 0, 1)).normalized(),
                            (0.13, 0.028), 0.003, 0.002))
    return out


def trousers_of(body: bpy.types.Object) -> bpy.types.Object:
    """Practical trousers (the Japanese conversion's brief 6.1): dark cotton
    twill, a straight, easy leg; cargo pockets on the thighs (trousers_details)."""
    legs = mc.weight_of(body, {"pelvis", "thigh*", "calf*"})
    feet = mc.weight_of(body, {"foot*", "ball*"} | TOES)
    jeans = mc.shell(body, f"{NAME}_Trousers", lambda i, co: legs[i] > 0.5 and feet[i] < 0.3 and co.z < 0.99,
                     lambda i, co: 0.013 + 0.016 * min(1.0, max(0.0, (0.75 - co.z) / 0.4)))
    mc.relax(jeans, iterations=20, factor=0.6)
    for c, l in [(mc.loop_centre(jeans, l), l) for l in mc.boundary_loops(jeans)]:
        if c.z < 0.4:                       # over the shoe, a little wider at the hem
            mc.extend_loop(jeans, l, Vector((0, 0, -(c.z - 0.05) / 3)), 3, flare=0.006)
    mc.clear_of(jeans, body, gap=0.005)
    co = np.array([jeans.matrix_world @ v.co for v in jeans.data.vertices])
    mc.drape(jeans, np.clip((co[:, 2] - 0.80) / 0.1, 0.0, 1.0), frames=30, stiffness=25.0, mass=0.2)
    mc.clean(jeans)
    return jeans


def shirt_of(body: bpy.types.Object) -> bpy.types.Object:
    """The layered shirt (brief 6.1): only what shows is made, a band of
    shirt round his hips, inside the jacket, its hem 5 cm below the jacket's.
    The jacket's own shell stands 3 cm off him; this 1.6 cm."""
    torso = mc.weight_of(body, {"spine*", "pelvis"})
    limbs = mc.weight_of(body, {"thigh*", "upperarm*", "lowerarm*"})
    shirt = mc.shell(body, f"{NAME}_Shirt", lambda i, co: torso[i] > 0.6 and limbs[i] < 0.3 and 0.84 < co.z < 1.0,
                     lambda i, co: 0.016)
    mc.relax(shirt, iterations=10, factor=0.5)
    info = [(mc.loop_centre(shirt, l), l) for l in mc.boundary_loops(shirt)]
    hem = min(info, key=lambda t: t[0].z)[1]
    mc.extend_loop(shirt, hem, Vector((0, 0, -0.03)), 3, flare=0.004)
    mc.clear_of(shirt, body, gap=0.012)
    mc.clean(shirt)
    return shirt


def trousers_details(trousers: bpy.types.Object) -> list[bpy.types.Object]:
    """A cargo pocket on the side of each thigh."""
    tree = mc.surface_tree(trousers)
    out = []
    for s in (-1, 1):
        at = tree.ray_cast(Vector((0.4 * s, -0.02, 0.6)), Vector((-s, 0, 0)))[0] or Vector((0.14 * s, -0.02, 0.6))
        out.append(mc.patch(f"{NAME}_Cargo{'L' if s > 0 else 'R'}", trousers, at, Vector((0, -1, 0)), Vector((0, 0, 1)),
                            (0.075, 0.09), 0.004, 0.002))
    return out


def shoes_of(body: bpy.types.Object) -> bpy.types.Object:
    """Trainers: the feet's shell, smoothed (no toes), the sole flattened
    below the foot; SOLE later lifts all of him onto it."""
    feet = mc.weight_of(body, {"foot*", "ball*"} | TOES)
    shoes = mc.shell(body, f"{NAME}_Shoes", lambda i, co: feet[i] > 0.35 and co.z < 0.13, lambda i, co: 0.013)
    mc.relax(shoes, iterations=12, factor=0.5)
    mc.clear_of(shoes, body, gap=0.008)
    m = shoes.matrix_world
    inv = m.inverted()
    centres: dict[int, list[Vector]] = {}
    for v in shoes.data.vertices:
        w = m @ v.co
        centres.setdefault(1 if w.x > 0 else -1, []).append(w)
    mid = {s: sum(p, Vector()) / len(p) for s, p in centres.items()}
    for v in shoes.data.vertices:
        w = m @ v.co
        c = mid[1 if w.x > 0 else -1]
        if w.z < 0.028:
            # 1.5 mm above the ground he stands on: flush, it shared the
            # road's plane (ZFightAudit, 12 Dec 2026).
            w = Vector((c.x + (w.x - c.x) * 1.05, c.y + (w.y - c.y) * 1.04, -SOLE + SOLE_LIFT))
        v.co = inv @ w
    mc.relax(shoes, iterations=3, factor=0.3)
    mc.clean(shoes, 1e-4)                     # the sides the flattening squashed into the sole
    return shoes


def bag_of(jacket: bpy.types.Object) -> list[bpy.types.Object]:
    """A compact camera sling (brief 6.1): a small padded pouch on his left
    hip, its strap over his right shoulder."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.075, v.co.y * 0.17, v.co.z * 0.13))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.016, segments=3, affect="EDGES")
    mesh = bpy.data.meshes.new(f"{NAME}_Bag")
    bm.to_mesh(mesh)
    bm.free()
    bag = bpy.data.objects.new(f"{NAME}_Bag", mesh)
    bpy.context.scene.collection.objects.link(bag)
    bag.location = (0.20, -0.07, 0.97)
    bag.rotation_euler = (0.0, 0.0, math.radians(-25))
    bpy.context.view_layer.objects.active = bag
    bpy.ops.object.select_all(action="DESELECT")
    bag.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in bag.data.polygons:
        p.use_smooth = True
    path = [Vector(p) for p in ((0.16, -0.14, 1.02), (0.05, -0.17, 1.17), (-0.08, -0.15, 1.33), (-0.15, -0.06, 1.44),
                                (-0.14, 0.07, 1.40), (-0.02, 0.15, 1.25), (0.12, 0.13, 1.08), (0.22, 0.03, 1.02))]
    strap = mc.ribbon(f"{NAME}_Strap", jacket, path, 0.036, 0.0025, 0.004, samples=90)
    return [bag, strap]


def dress(p: mp.Person) -> dict[str, bpy.types.Object]:
    body = p.body
    mc.collider(body)
    floor = mc.floor_collider(0.0)
    jacket = jacket_of(body)
    jeans = trousers_of(body)
    shirt = shirt_of(body)
    details = jacket_details(jacket)
    pockets = trousers_details(jeans)
    shoes = shoes_of(body)
    bag, strap = bag_of(jacket)
    bpy.data.objects.remove(floor)
    body.modifiers.remove(body.modifiers["Collision"])
    for obj, mat in ((jacket, "jacket"), (details[0], "zip"), (details[1], "jacket_trim"), (details[2], "jacket_trim"),
                     (jeans, "trousers"), (pockets[0], "trousers"), (pockets[1], "trousers"), (shirt, "shirt"),
                     (shoes, "shoes"), (bag, "bag"), (strap, "strap")):
        mk.name_material(obj, f"{PREFIX}_{mat}")
        mc.metre_uvs(obj)
    # The shells copy the weights of the body vertices they were made from;
    # what lies on the jacket (zip, pockets, the bag and its strap) takes
    # the jacket's.
    for obj in (jacket, jeans, shoes, shirt):
        mc.skin_from_origin(obj, body, p.rig)
    for obj in (*details, bag, strap):
        mc.skin_to(obj, jacket, p.rig, smooth=1, away_from={"upperarm*", "lowerarm*"} | HAND)
    for obj in pockets:
        mc.skin_to(obj, jeans, p.rig, smooth=1, away_from={"upperarm*", "lowerarm*"} | HAND)
    jacket = mc.join([jacket, *details], f"{NAME}_Jacket")
    jeans = mc.join([jeans, *pockets], f"{NAME}_Trousers")
    bag = mc.join([bag, strap], f"{NAME}_Bag")
    outfit = {"jacket": jacket, "jeans": jeans, "shirt": shirt, "shoes": shoes, "bag": bag}
    gone = mh.hide_covered(body, [jacket, jeans, shoes])
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    return outfit


# --- Poses ---------------------------------------------------------------------------

HOLD_UPPER = (0.10, -0.30, -0.95)
HOLD_LOWER = (0.30, -0.92, 0.25)
HOLD_HAND = (0.16, -0.99, 0.02)
HOLD_LEVEL = [Matrix.Identity(3)]


def hold(rig: bpy.types.Object, breath: float = 0.0) -> None:
    """The right arm holding the camcorder lowered in front of his chest
    (on top of whatever the rest of him is doing)."""
    cg.aim(rig, "upperarm_r", HOLD_UPPER)
    cg.aim(rig, "lowerarm_r", Vector(HOLD_LOWER) + Vector((0.0, 0.0, 0.02 * breath)))
    cg.face_palm(rig, "r", (1.0, 0.0, 0.0), "lowerarm_r")
    turn = HOLD_LEVEL[0] @ Matrix.Rotation(math.radians(cg.GRIP_YAW), 3, "Z")
    cg.aim(rig, "hand_r", turn @ Matrix.Rotation(math.radians(cg.GRIP_TILT), 3, "X") @ Vector(HOLD_HAND))
    cg.face_palm(rig, "r", turn @ Vector((1.0, 0.0, 0.0)), "hand_r")
    for f in cg.FINGERS + ("thumb",):
        for j in cg.JOINTS:
            pb = rig.pose.bones[f"{f}_{j}_r"]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (1, 0, 0, 0)
    bpy.context.view_layer.update()
    cg.grip(rig)


def holding(rig: bpy.types.Object) -> None:
    """The pose the grip is solved in: at rest, the camcorder held."""
    mk.clear_pose(rig)
    hold(rig)


def bow(rig: bpy.types.Object, amount: float = 1.0) -> None:
    mh.turn(rig, "spine_04", X, 6 * amount)
    mh.turn(rig, "neck_01", X, 16 * amount)
    mh.turn(rig, "head", X, 30 * amount)


SIT_UPPER = Vector((0.2, -0.45, -0.87))
SIT_LOWER = Vector((-0.45, -0.85, -0.25))


def sit(rig: bpy.types.Object, parts: list[bpy.types.Object], bowed: float = 0.0, breath: float = 0.0) -> None:
    """On the edge of a cot, SEAT high: thighs level, shins down, leaning
    forward with his forearms on his knees, hands loosely together; the
    pelvis lowered until the seat of his jeans rests on SEAT."""
    mk.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"thigh_{side}", X, -88)
        mh.turn(rig, f"thigh_{side}", Z, 6 * sign)
        mh.turn(rig, f"calf_{side}", X, 92)
        mh.turn(rig, f"foot_{side}", X, -4)
    for bone, deg in (("spine_01", 8), ("spine_02", 7), ("spine_03", 5), ("spine_04", 3)):
        mh.turn(rig, bone, X, deg - 1.0 * breath)
    for side, sign in (("l", 1), ("r", -1)):
        cg.aim(rig, f"upperarm_{side}", SIT_UPPER * Vector((sign, 1, 1)))
        cg.aim(rig, f"lowerarm_{side}", SIT_LOWER * Vector((sign, 1, 1)))
        cg.face_palm(rig, side, (-sign, 0.0, 0.0), f"lowerarm_{side}")
        cg.aim(rig, f"hand_{side}", cg.joint_dir(rig, f"lowerarm_{side}") + Vector((0, 0, -0.5)))
        cg.relax_hand(rig, side, 1.4)
    mh.turn(rig, "neck_01", X, 2 + 14 * bowed)
    mh.turn(rig, "head", X, -6 + 34 * bowed)
    pts = np.vstack([mk.evaluated_coords(o) @ np.array(o.matrix_world)[:3, :3].T + np.array(o.matrix_world)[:3, 3]
                     for o in parts])
    hips = pts[(np.abs(pts[:, 0]) < 0.16) & (pts[:, 2] < 0.9) & (pts[:, 1] > -0.12)]
    drop = SEAT - float(hips[:, 2].min())
    pelvis = rig.pose.bones["pelvis"]
    pelvis.matrix = Matrix.Translation(rig.matrix_world.inverted().to_3x3() @ Vector((0.0, 0.0, drop))) @ pelvis.matrix
    bpy.context.view_layer.update()


def animate(p: mp.Person, outfit: dict[str, bpy.types.Object]) -> None:
    """Every action keyed first, the NLA tracks made after (keying while
    tracks exist remaps keys in Blender 5: 11 Dec 2026)."""
    rig = p.rig
    clips = mk.EXPORTS / KEY / "anim"
    made = []
    idle, i0, i1 = ma.load_clip(clips / "AS_MH_Neutral_Stand_Idle_Loop.fbx")
    walk, w0, w1 = ma.load_clip(clips / "AS_MH_Neutral_Walk_Loop_F.fbx")
    made.append(ma.bake_clip(rig, idle, i0, i1, "Idle-loop", step=2))
    made.append(ma.bake_clip(rig, walk, w0, w1, "Walk-loop"))
    made.append(ma.bake_clip(rig, idle, i0, i1, "Bowed-loop", step=2, post=lambda r, t: bow(r)))
    made.append(ma.bake_clip(rig, idle, i0, i1, "Film-loop", step=2,
                             post=lambda r, t: hold(r, 0.5 - 0.5 * math.cos(2 * math.pi * t * 3))))
    made.append(ma.bake_clip(rig, walk, w0, w1, "FilmWalk-loop", post=lambda r, t: hold(r)))
    bpy.data.objects.remove(idle)
    bpy.data.objects.remove(walk)
    seated = [outfit["jeans"]]
    breaths = ((0, 0.0), (45, 1.0), (90, 0.0))
    made.append(ma.key_static(rig, "Sit-loop", [(f, lambda r, b=b: sit(r, seated, 0.0, b)) for f, b in breaths]))
    made.append(ma.key_static(rig, "SitBowed-loop", [(f, lambda r, b=b: sit(r, seated, 1.0, b)) for f, b in breaths]))
    rig.animation_data.action = None
    for act in made:
        ma.push_track(rig, act, act.name)
    mk.clear_pose(rig)


# --- Build ---------------------------------------------------------------------------

def stand_on_soles(objs: list[bpy.types.Object], rig: bpy.types.Object) -> None:
    """Lifts him SOLE so the trainers' soles, not his feet, are on z = 0."""
    for o in [rig, *objs]:
        if o.parent is None:
            o.location.z += SOLE
    bpy.context.view_layer.update()
    mk._apply_all([rig])
    for o in objs:
        world = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = world
    mk._apply_all(objs)
    for o in objs:
        world = o.matrix_world.copy()
        o.parent = rig
        o.matrix_world = world


def materials(p: mp.Person, outfit: dict[str, bpy.types.Object]) -> None:
    mp.skin_previews(p, PREFIX)
    for name, colour in COLOURS.items():
        mat = bpy.data.materials.get(f"{PREFIX}_{name}")
        if mat is not None:
            rough = 0.85 if name in ("trousers", "shirt", "bag", "strap") else 0.5
            mp.preview_material(mat, colour=colour, roughness=rough, specular=0.12)


def main() -> None:
    mk.start()
    p = mp.assemble(KEY, NAME, PREFIX, SPEC)
    outfit = dress(p)
    meshes = p.meshes() + list(outfit.values())
    stand_on_soles(meshes, p.rig)
    materials(p, outfit)
    cg.curl_axes(p.rig, "r")
    cg.curl_axes(p.rig, "l")

    # The grip, solved on the standing pose with the camcorder; the hand
    # then turned until the lens looks level and ahead, and solved again.
    cam_root = cg.load_camcorder()
    level = Matrix(((-1.0, 0.0, 0.0), (0.0, -1.0, 0.0), (0.0, 0.0, 1.0)))
    skin = [p.body, outfit["jacket"]]
    for attempt in range(5):
        cg.solve_grip(p.rig, skin, holding)
        holding(p.rig)
        cam_world = cg.camcorder_in_hand(p.rig)
        axes = cam_world.to_3x3().normalized()
        off = math.degrees(axes.col[1].angle(Vector((0.0, -1.0, 0.0))))
        lean = math.degrees(axes.col[2].angle(Vector((0.0, 0.0, 1.0))))
        print(f"  grip: in the Film pose the lens looks {off:.1f} degrees off ahead, leans {lean:.1f}")
        if off <= 1.0 and lean <= 2.0:
            break
        HOLD_LEVEL[0] = level @ axes.inverted() @ HOLD_LEVEL[0]
    assert off <= 1.0 and lean <= 2.0, "in the Film pose the camcorder does not look level and ahead"
    cam_root.matrix_world = cam_world
    arm = cg.first_person_arm(p.rig, [(p.body, f"{PREFIX}_body"), (outfit["jacket"], f"{PREFIX}_jacket")],
                              cam_world, f"{NAME}_Arm")
    settled = cg.settle_skin(arm, cg.GRIP_GAP / 2.0)
    pts = np.array([v.co for v in arm.data.vertices])
    inside = -float(cg.camcorder_distance(pts).min())
    print(f"  first-person arm: {len(pts)} vertices ({settled} settled), deepest into the camcorder {inside * 1000:.2f} mm")
    assert inside <= cg.GRIP_MAX_PENETRATION + 0.0005, f"the first-person arm goes {inside * 1000:.1f} mm into the camcorder"
    strap = cg.arm_strap(arm, f"{NAME}_Arm_Strap")
    socket = bpy.data.objects.new("CamcorderSocket", None)
    bpy.context.scene.collection.objects.link(socket)
    hand = p.rig.pose.bones["hand_r"]
    hand_world = p.rig.matrix_world @ hand.matrix
    socket.parent = p.rig
    socket.parent_type = "BONE"
    socket.parent_bone = "hand_r"
    tail_world = hand_world @ Matrix.Translation(Vector((0.0, hand.length, 0.0)))
    socket.matrix_parent_inverse = Matrix.Identity(4)
    socket.matrix_basis = tail_world.inverted() @ cam_world
    bpy.context.view_layer.update()
    print(f"  socket error: {(socket.matrix_world.translation - cam_world.translation).length * 1000:.2f} mm")
    mk.clear_pose(p.rig)

    animate(p, outfit)
    meshes = [o for o in meshes if o.name in bpy.data.objects]
    for o in meshes + [arm, strap]:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris (him): {sum(len(o.data.loop_triangles) for o in meshes)}")
    for o in [cam_root, *cam_root.children_recursive]:
        bpy.data.objects.remove(o)
    mh.export([p.rig] + meshes + [socket], GLB, animated=True)
    mh.export([arm, strap], ARM_GLB, animated=False)
    if "--preview" in sys.argv:
        arm.hide_render = strap.hide_render = True        # in the camcorder's frame: at his feet
        preview(p)
        arm.hide_render = strap.hide_render = False
    for o in [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("PROTAGONIST DONE")


def preview(p: mp.Person) -> None:
    mp.studio()
    rig = p.rig
    rig.animation_data.use_nla = False
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    for name, action, frame, target, angle, dist, lens in (
            ("protagonist_face", None, 0, eyes - Vector((0, 0, 0.03)), 20, 0.8, 85),
            ("protagonist_idle_front", "Idle-loop", 0, Vector((0, 0, 0.92)), 0, 4.4, 50),
            ("protagonist_idle_three_q", "Idle-loop", 0, Vector((0, 0, 0.92)), 35, 4.4, 50),
            ("protagonist_idle_back", "Idle-loop", 0, Vector((0, 0, 0.92)), 180, 4.4, 50),
            ("protagonist_walk_side", "Walk-loop", 20, Vector((0, 0, 0.92)), 90, 4.4, 50),
            ("protagonist_film_three_q", "Film-loop", 0, Vector((0, 0, 1.1)), 25, 3.0, 50),
            ("protagonist_bowed_three_q", "Bowed-loop", 0, Vector((0, 0, 0.92)), 20, 4.4, 50),
            ("protagonist_sit_three_q", "Sit-loop", 0, Vector((0, 0, 0.6)), 30, 4.0, 50)):
        rig.animation_data.action = bpy.data.actions.get(action) if action else None
        if action is None:
            mk.clear_pose(rig)
        bpy.context.scene.frame_set(frame)
        mp.shoot(PREVIEWS / f"{name}.png", target, angle, dist, lens, size=(800, 1000))
    rig.animation_data.action = None
    rig.animation_data.use_nla = True


if __name__ == "__main__":
    main()
