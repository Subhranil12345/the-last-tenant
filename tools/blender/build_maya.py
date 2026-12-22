"""Kuroda Maya (黒田 麻耶), the former tenant of 407 and a genuine ghost (the
Japanese conversion, approved 13 Dec 2026; its brief 6.2: a Japanese woman,
long dark hair, pale worn clothes adapted to a Japanese resident; decision
D7: a faded blouse, a thin cardigan and a long skirt; "distinct from the
Occupant": warning, grief and urgency, never hunting). A MetaHuman (owner,
12 Dec 2026: "as realistic as possible"): the preset Aera with a fifth of
Tuya (tools/unreal/build_characters.py). The onryo-inspired pallor, black
eyes and wet look are the game's ghost materials (assets/materials/kit/
maya_*), not her skin.

    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Maya
    python tools/textures/make_people_maps.py maya
    blender --background --factory-startup --python tools/blender/build_maya.py [-- --preview]

Her clothes are made here on her body (tools/blender/mh_clothes.py): Maya_Dress
is the blouse and the long skirt in one garment, two materials split at her
waist (maya_blouse above, maya_skirt below): long sleeves, a round neck, the
skirt to her ankles, a little flared, soft folds. Maya_Cardigan over it:
thin, long sleeved, open down the front, to below her hips. Bare feet. Her
hair drawn out to the middle of her back (mh_hair.py).

Shape keys: Speak, Scream, and for the stair peek only, Grin and Tangled.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop      MetaHuman's idle, her head hung a little to one side
  Walk-loop      MetaHuman's walk, her head down
  Run-loop       MetaHuman's run (kept for old scenes; she never runs at him)
  Talk-loop      the idle, upright
  Warn-loop      the warning: her right hand raised, palm out (stop), her
                 head up, breathing (brief 6.4: "warning hand gesture")
  HeadRaise      1.2 s: her hung head comes up to look at him
  Pounce         kept for old scenes

Writes assets/models/people/maya/Maya_Ghost.glb and
art_source/blender/people/maya.blend. Blender axes: she faces -Y, feet on
z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import camcorder_grip as cg  # noqa: E402  (bone helpers: aim, joint_dir, curl_axes)
import mh_anim as ma  # noqa: E402
import mh_clothes as mc  # noqa: E402
import mh_hair as mhair  # noqa: E402
import mh_kit as mk  # noqa: E402
import mh_people as mp  # noqa: E402
import mpfb_kit as mh  # noqa: E402

ROOT = mk.ROOT
KEY, NAME, PREFIX = "maya", "Maya", "maya"
GLB = ROOT / "assets" / "models" / "people" / "maya" / "Maya_Ghost.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "maya.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def speak(rig: bpy.types.Object) -> None:
    mk.rotate_world(rig, "FACIAL_C_Jaw", X, 9.0)


def scream(rig: bpy.types.Object) -> None:
    mk.rotate_world(rig, "FACIAL_C_Jaw", X, 24.0)


def grin(rig: bpy.types.Object) -> None:
    """Open the jaw beneath lifted, uneven corners, without smiling with her eyes."""
    # The lower lip and teeth rotate on a sibling of the jaw, not its child.
    for bone in ("FACIAL_C_Jaw", "FACIAL_C_LowerLipRotation"):
        mk.rotate_world(rig, bone, X, 17.0)
    mk.move_world(rig, "FACIAL_C_LipUpper", Vector((0, 0.002, 0.005)))
    mk.move_world(rig, "FACIAL_C_LipLower", Vector((0, 0.002, -0.002)))
    for side, sign in (("L", 1), ("R", -1)):
        # Millimetres in the face's frame: out, back round the teeth, up.
        for joint, x, y, z in (("LipCorner", 20, 11, 19 if side == "L" else 16),
                               ("LipUpper", 5, 3, 6), ("LipUpperOuter", 12, 7, 10),
                               ("LipLower", 5, 3, 1), ("LipLowerOuter", 12, 6, 10),
                               ("LipUpperOuterSkin", 8, 4, 7), ("LipLowerOuterSkin", 9, 5, 8),
                               ("NasolabialBulge", 7, 6, 11), ("NasolabialFurrow", 5, 3, 6),
                               ("CheekLower", 4, 3, 7), ("CheekOuter", 2, 0, 3)):
            mk.move_world(rig, f"FACIAL_{side}_{joint}", Vector((x * sign, y, z)) * 0.001)


SPEC = {
    "body_lod": 0,
    "head_lod": 1,
    "hair": ("Hair_L_Straight", 1),
    "brows": ("Eyebrows_M_Fine", 0),
    "expressions": {"Speak": speak, "Scream": scream, "Grin": grin},
}
HAND = {"hand*", "thumb*", "index_*", "middle_*", "ring_*", "pinky*"}
TOES = {"bigtoe*", "indextoe*", "middletoe*", "ringtoe*", "littletoe*"}
COLOURS = {"blouse": (0.66, 0.64, 0.6), "skirt": (0.34, 0.33, 0.31), "cardigan": (0.45, 0.43, 0.4)}


# --- Clothes -------------------------------------------------------------------------

WAIST_Z = 0.985        # where the blouse meets the skirt (material split)


def dress_of(body: bpy.types.Object, rig: bpy.types.Object) -> bpy.types.Object:
    """The blouse and the long skirt in one garment: a shell of her torso and
    arms (long sleeves, a round neck), the skirt hung from its hem to her
    ankles, each ring at the widest her hips and legs get above it, with
    ease, a slight flare and soft folds deepening to the hem. Shaped, not
    simulated (a skirt draped as cloth against her legs came out in shreds,
    12 Dec 2026)."""
    w = lambda bones: mc.weight_of(body, bones)
    torso = w({"spine*", "clavicle*", "upperarm*", "lowerarm*"})
    arms = w({"upperarm*", "lowerarm*"})
    hand = w(HAND)
    neck = w({"neck_01", "neck_02", "head"})
    arms_only = w({"upperarm*", "lowerarm*"} | HAND)
    wrists = [rig.matrix_world @ rig.pose.bones[f"hand_{s}"].head for s in ("l", "r")]

    def include(i, co):
        if torso[i] <= 0.5 or hand[i] >= 0.2 or neck[i] >= 0.35 or co.z <= 0.96:
            return False
        return min((co - wr).length for wr in wrists) > 0.035          # long sleeves, to the wrist

    dress = mc.shell(body, f"{NAME}_Dress", include,
                     lambda i, co: 0.014 if arms[i] > 0.5 else 0.018 + 0.012 * min(1.0, max(0.0, (1.2 - co.z) / 0.25)))
    mc.relax(dress, iterations=30, factor=0.6)
    origin = dress.data.attributes["origin"].data
    dm = dress.matrix_world
    trunk = {v.index for v in dress.data.vertices
             if arms[origin[v.index].value - 1] < 0.5 and 0.9 < (dm @ v.co).z < 1.18}
    mc.hang_clear(dress, body, trunk, gap=0.018, above=0.3, exclude=arms_only)
    mc.relax(dress, iterations=6, factor=0.4)
    info = [(mc.loop_centre(dress, l), l) for l in mc.boundary_loops(dress)]
    middle = [t for t in info if abs(t[0].x) < 0.15]
    hem = min(middle, key=lambda t: t[0].z)[1]
    neckline = max(middle, key=lambda t: t[0].z)[1]
    mc.extend_loop(dress, neckline, Vector((0, 0, 0.006)), 1, taper=lambda k: 0.97)
    for c, l in [t for t in info if abs(t[0].x) >= 0.15]:             # the cuffs, a little gathered
        d = (c - Vector((math.copysign(0.2, c.x), c.y, 1.3))).normalized()
        mc.extend_loop(dress, l, d * 0.006, 1, taper=lambda k: 0.9)
    before = len(dress.data.vertices)
    rings, drop = 16, 0.052                                           # from the hip to the ankle
    mc.extend_loop(dress, hem, Vector((0, 0, -drop)), rings)
    skirt = set(range(before, len(dress.data.vertices)))
    # Each ring hangs clear of the widest her hips and legs get above it at
    # its angle (her arms left out: in the rest pose her hands hang at her
    # hips, and mh_clothes.hang_clear pushed the skirt 27 cm out round them,
    # 13 Dec 2026), with ease, a flare and soft folds deepening to the hem.
    m = dress.matrix_world
    inv = m.inverted()
    pts = np.array([m @ v.co for v in dress.data.vertices])
    top = max(pts[list(skirt)][:, 2])
    cy = float(pts[list(skirt)][:, 1].mean())
    bw = np.array(body.matrix_world)
    bpts = np.array([v.co for v in body.data.vertices]) @ bw[:3, :3].T + bw[:3, 3]
    legs = bpts[(arms_only < 0.3) & (bpts[:, 2] < top + 0.05)]
    leg_a = np.arctan2(legs[:, 1] - cy, legs[:, 0])
    leg_r = np.hypot(legs[:, 0], legs[:, 1] - cy)
    for i in skirt:
        v = dress.data.vertices[i]
        w_ = m @ v.co
        depth = (top - w_.z) / (rings * drop)                         # 0 at the hip, 1 at the hem
        a = math.atan2(w_.y - cy, w_.x)
        near = (np.abs((leg_a - a + math.pi) % (2 * math.pi) - math.pi) < 0.12) & (legs[:, 2] >= w_.z - 0.02)
        widest = float(leg_r[near].max()) if near.any() else math.hypot(w_.x, w_.y - cy)
        r = widest + 0.035 + 0.06 * depth + 0.012 * depth * math.sin(9.0 * a + 0.7) + 0.005 * depth * math.sin(23.0 * a)
        v.co = inv @ Vector((math.cos(a) * r, cy + math.sin(a) * r, w_.z))
    mc.relax(dress, iterations=4, factor=0.35)
    mc.clear_of(dress, body, gap=0.008)
    dress["skirt_from"] = before
    return dress


def cardigan_of(body: bpy.types.Object, dress: bpy.types.Object, rig: bpy.types.Object) -> bpy.types.Object:
    """A thin knit cardigan over the blouse: long sleeves a little past the
    blouse's, down to below her hips, open down the front."""
    w = lambda bones: mc.weight_of(body, bones)
    torso = w({"spine*", "clavicle*", "upperarm*", "lowerarm*"})
    arms = w({"upperarm*", "lowerarm*"})
    hand = w(HAND)
    neck = w({"neck_01", "neck_02", "head"})
    wrists = [rig.matrix_world @ rig.pose.bones[f"hand_{s}"].head for s in ("l", "r")]

    def include(i, co):
        if torso[i] <= 0.5 or hand[i] >= 0.2 or neck[i] >= 0.25 or co.z <= 0.88:
            return False
        return min((co - wr).length for wr in wrists) > 0.02

    cardigan = mc.shell(body, f"{NAME}_Cardigan", include,
                        lambda i, co: 0.024 if arms[i] > 0.5 else 0.034 + 0.016 * min(1.0, max(0.0, (1.2 - co.z) / 0.3)))
    mc.relax(cardigan, iterations=25, factor=0.6)
    # Open down the front: the faces either side of her midline, in front,
    # below the collarbones.
    mc.open_front(cardigan, 0.05, -0.02, 1.42)
    mc.relax(cardigan, iterations=4, factor=0.35)
    # Its own offset stands a centimetre outside the blouse; where the draped
    # blouse still comes near, its front and back (not the armpits: pushed
    # off the blouse there it stretched to 8 cm faces) stand clear of it.
    cm = cardigan.matrix_world
    middle = {v.index for v in cardigan.data.vertices if abs((cm @ v.co).x) < 0.12}
    mc.clear_of(cardigan, dress, gap=0.006, only=middle)
    mc.clear_of(cardigan, body, gap=0.012, passes=1)
    return cardigan


def dress(p: mp.Person) -> dict[str, bpy.types.Object]:
    body = p.body
    mc.collider(body)
    floor = mc.floor_collider(0.0)
    gown = dress_of(body, p.rig)
    # The bodice settles as cloth: the shoulders held, the shaped skirt held.
    co = np.array([gown.matrix_world @ v.co for v in gown.data.vertices])
    skirt_from = gown["skirt_from"]
    pin = np.clip((co[:, 2] - 1.28) / 0.1, 0.0, 1.0)
    pin[skirt_from:] = 1.0
    mc.drape(gown, pin, frames=25, stiffness=14.0, mass=0.12)
    mc.clean(gown)
    cardigan = cardigan_of(body, gown, p.rig)
    mc.clean(cardigan)
    bpy.data.objects.remove(floor)
    if "Collision" in body.modifiers:
        body.modifiers.remove(body.modifiers["Collision"])
    # The blouse above her waist, the skirt below: two materials in one mesh.
    mk.name_material(gown, f"{PREFIX}_blouse")
    gown.data.materials.append(bpy.data.materials.get(f"{PREFIX}_skirt") or bpy.data.materials.new(f"{PREFIX}_skirt"))
    gm = gown.matrix_world
    for poly in gown.data.polygons:
        poly.material_index = 1 if (gm @ poly.center).z < WAIST_Z else 0
    mk.name_material(cardigan, f"{PREFIX}_cardigan")
    for obj in (gown, cardigan):
        mc.metre_uvs(obj)
    outfit = {"dress": gown, "cardigan": cardigan}
    for obj in outfit.values():
        mc.skin_from_origin(obj, body, p.rig)
    # The skirt's lower panels follow her thighs, more toward the hem (only
    # the trunk: the sleeves hang at hip height in the rest pose).
    arms = mc.weight_of(body, {"upperarm*", "lowerarm*"} | HAND)
    amount = {v.index: min(0.8, max(0.0, (0.92 - (gm @ v.co).z) / 0.5)) * 0.8
              for v in gown.data.vertices if abs((gm @ v.co).x) < 0.25 and v.index >= skirt_from}
    mc.follow_nearest(gown, body, amount, exclude=arms)
    gone = mh.hide_covered(body, [gown, cardigan], reach=0.08)
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    for obj in outfit.values():
        print(f"  {obj.name}: longest edge {mc.longest_edge(obj) * 1000:.0f} mm")
    return outfit


def long_hair(p: mp.Person, cardigan: bpy.types.Object) -> None:
    """Her hair drawn out to the middle of her back (long loose black hair;
    MetaHuman's longest straight groom stops at her shoulders):
    tools/blender/mh_hair.py. It falls clear of her body, head and cardigan,
    not of her arms; her face is not scalp."""
    hair = next(o for o in p.hair if o.name.endswith("_Hair"))
    head = p.head["skin"]
    eyes_z = float(mk.evaluated_coords(p.head["eyes"])[:, 2].mean())
    face = np.array([(head.matrix_world @ v.co).z < eyes_z + 0.03 for v in head.data.vertices])
    reach = {"upperarm*", "lowerarm*", "clavicle*"} | HAND
    got = mhair.lengthen(hair, (head, face), [(p.body, mc.weight_of(p.body, reach) > 0.5), (head, None),
                                              (cardigan, mc.weight_of(cardigan, reach) > 0.5)])
    print(f"  hair: {got['cards']} of {got['of']} cards drawn out, lowest tip "
          f"{got['lowest_before']:.3f} -> {got['lowest_after']:.3f} m")
    cards, _ = mhair._cards(hair.data)
    comb_front(hair, cards)
    mhair.weight_to_back(hair, p.rig)
    tangled(hair, cards)


def comb_front(hair: bpy.types.Object, cards: list[np.ndarray]) -> None:
    """Sweep the short fringe toward the temples. Guide long front locks
    over the collar instead of letting their ends hook into the sleeves."""
    points = np.array([v.co[:] for v in hair.data.vertices])
    for card in cards:
        lock = points[card]
        x, y, z = lock.T
        fringe = (abs(x) < 0.047) & (y < -0.090) & (z > 1.442) & (z < 1.50)
        if fringe.any():
            centre = x[fringe].mean()
            t = np.clip((1.545 - z) / 0.065, 0.0, 1.0)
            t = t * t * (3.0 - 2.0 * t)
            x += t * (math.copysign(0.058, centre) - centre)
            y += t * 0.018
        if z.min() < 1.34:
            neck = lock[abs(z - 1.365).argsort()[:4]].mean(axis=0)
            if neck[1] < -0.01:
                t = np.clip((1.38 - z) / 0.18, 0.0, 1.0)
                x += 0.75 * t * (0.85 * neck[0] - x)
                guide = -0.04 - 0.118 * np.clip((1.34 - z) / 0.14, 0.0, 1.0)
                y += np.minimum(0.0, guide - y) * np.minimum(1.0, 3.0 * t) * 0.92
            elif abs(x).max() > 0.105 and y[z < 1.34].min() < 0.018:
                # Side locks caught on the shoulder roll behind it.
                t = np.clip((1.41 - z) / 0.135, 0.0, 1.0)
                x += 0.7 * t * (0.9 * neck[0] - x)
                y += 0.91 * t * np.maximum(0.0, 0.115 - y)
        points[card] = lock
    hair.data.vertices.foreach_set("co", points.astype(np.float32).ravel())
    hair.data.update()


def tangled(hair: bpy.types.Object, cards: list[np.ndarray]) -> None:
    """Drape loose locks for the 77-degree stair lean. The low side hangs
    from her temple; the high side clears her jaw before falling."""
    hair.shape_key_add(name="Basis", from_mix=False)
    key = hair.shape_key_add(name="Tangled", from_mix=False)
    rng = np.random.default_rng(407)
    rest = np.array([v.co[:] for v in hair.data.vertices])
    for card in cards:
        points = rest[card]
        lock = points[np.abs(points[:, 2] - 1.48).argsort()[:4]].mean(axis=0)
        side = np.clip((lock[0] + 0.05) / 0.11, 0.0, 1.0)
        start = 1.355 + side * 0.158 + rng.uniform(-0.009, 0.009)
        if points[:, 2].min() >= start:
            continue
        root = points[np.abs(points[:, 2] - start).argsort()[:2]].mean(axis=0)
        # Locks resting on her back follow the shoulder partway instead
        # of swinging out as far as the loose ones by her cheek.
        held = 0.22 * np.clip(points[points[:, 2].argmin(), 1] / 0.09, 0.0, 1.0)
        radius = rng.uniform(0.042, 0.072)
        tilt = math.radians(77.0 + rng.uniform(-6.0, 6.0))
        phase = rng.uniform(0.0, math.tau)
        spread = rng.uniform(0.002, 0.009)
        for i in card:
            co = key.data[int(i)].co
            drop = start - co.z
            if drop <= 0.0:
                continue
            # Follow a circular bend, then its tangent. Rotate the ribbon's
            # width with the bend rather than shearing it over her face.
            angle = min(tilt, drop / radius)
            tail = drop - radius * angle
            c, s = math.cos(angle), math.sin(angle)
            free = min(1.0, drop / 0.12)
            across = (co.x - root[0]) * (1.0 - 0.45 * free) + free * spread * math.sin(phase + drop * 24.0)
            co.x = root[0] + radius * (1.0 - c) + tail * s + across * c
            co.z = start - radius * s - tail * c + across * s
            co.y += free * spread * math.cos(phase + drop * 19.0)
            if held > 0:
                key.data[int(i)].co = co.lerp(Vector(rest[i]), held)
    edges = np.array([edge.vertices[:] for edge in hair.data.edges])
    posed = np.array([v.co[:] for v in key.data])
    longest = np.linalg.norm(posed[edges[:, 0]] - posed[edges[:, 1]], axis=1).max()
    assert longest < 0.125, f"Stretched stair hair ribbon: {longest * 1000:.1f} mm"


# --- Poses ---------------------------------------------------------------------------

def ghost_head(rig: bpy.types.Object, down: float = 10.0, tilt: float = 9.0) -> None:
    """Her head hung a little, to one side (the ghost's carriage)."""
    mh.turn(rig, "neck_01", X, down * 0.4)
    mh.turn(rig, "head", X, down * 0.6)
    mh.turn(rig, "head", Y, tilt)


def warn(rig: bpy.types.Object, breath: float = 0.0) -> None:
    """Her warning (brief 6.2 / 6.4), over her idle: head up, looking at him,
    her right hand raised in front of her at shoulder height, palm out:
    stop."""
    # Solved once (the first frame), then the same rotations every frame:
    # re-solved on each, the palm's turn picked up the idle's small drift and
    # the loop did not close at her hand (13 Dec 2026). Her shoulder moves
    # with the idle; the breath lifts the upper arm a little.
    arm = ["upperarm_r", "lowerarm_r", "hand_r"] + [f"{f}_{j}_r" for f in cg.FINGERS + ("thumb",) for j in cg.JOINTS]
    arm = [b for b in arm if b in rig.pose.bones]
    if not WARN_POSE:
        for bone in arm:
            pb = rig.pose.bones[bone]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        # The upper arm forward and a little down, the forearm up, the hand
        # up: the palm at her shoulder's height in front of her (a first try
        # aimed the upper arm up and she hailed someone over her head).
        cg.aim(rig, "upperarm_r", (-0.14, -0.8, -0.58))
        cg.aim(rig, "lowerarm_r", (-0.04, -0.55, 0.83))
        cg.aim(rig, "hand_r", (0.0, -0.18, 0.98))
        cg.face_palm(rig, "r", (0.0, -1.0, 0.0), "hand_r")
        cg.relax_hand(rig, "r", 0.25)
        WARN_POSE.update({bone: rig.pose.bones[bone].rotation_quaternion.copy() for bone in arm})
    for bone in arm:
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = WARN_POSE[bone]
    mh.turn(rig, "head", X, -3.0)
    mh.turn(rig, "upperarm_r", X, -1.5 * breath)


WARN_POSE: dict = {}


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    """Thrown forward at you: leaning in, arms reaching, the right foot
    forward."""
    mk.clear_pose(rig)
    for bone, deg in (("spine_01", 8), ("spine_03", 10), ("spine_05", 6)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -10 + 3 * jitter)
    mh.turn(rig, "head", X, -8)
    for side, sign in (("l", 1), ("r", -1)):
        cg.aim(rig, f"upperarm_{side}", (0.25 * sign, -0.95, 0.15 + 0.03 * jitter))
        cg.aim(rig, f"lowerarm_{side}", (0.12 * sign, -0.99, 0.05))
        cg.aim(rig, f"hand_{side}", (0.05 * sign, -0.98, -0.2))
        cg.relax_hand(rig, side, 2.0)
    mh.turn(rig, "thigh_r", X, -28)
    mh.turn(rig, "calf_r", X, 22)
    mh.turn(rig, "thigh_l", X, 12)
    mh.turn(rig, "calf_l", X, 18)


def animate(p: mp.Person) -> None:
    rig = p.rig
    mouths = [o for o in p.head.values() if o.data.shape_keys and "Scream" in o.data.shape_keys.key_blocks]
    clips = mk.EXPORTS / KEY / "anim"
    made, faces = [], []
    idle, i0, i1 = ma.load_clip(clips / "AS_MH_Neutral_Stand_Idle_Loop.fbx")
    walk, w0, w1 = ma.load_clip(clips / "AS_MH_Neutral_Walk_Loop_F.fbx")
    run, r0, r1 = ma.load_clip(clips / "AS_MH_Neutral_Run_Loop_F.fbx")
    made.append(ma.bake_clip(rig, idle, i0, i1, "Idle-loop", step=2, post=lambda r, t: ghost_head(r)))
    made.append(ma.bake_clip(rig, walk, w0, w1, "Walk-loop", post=lambda r, t: ghost_head(r, down=18, tilt=4)))
    made.append(ma.bake_clip(rig, run, r0, r1, "Run-loop", post=lambda r, t: mh.turn(r, "spine_03", X, 8)))
    made.append(ma.bake_clip(rig, idle, i0, i1, "Talk-loop", step=2))
    made.append(ma.bake_clip(rig, idle, i0, i1, "Warn-loop", step=2,
                             post=lambda r, t: warn(r, 0.5 - 0.5 * math.cos(2 * math.pi * t * 2))))
    # The head comes up in the clip's first eighth (about 1.2 s), then she
    # stands looking at him; played once (no "-loop").
    made.append(ma.bake_clip(rig, idle, i0, i1, "HeadRaise", step=2,
                             post=lambda r, t: ghost_head(r, down=34.0 * max(0.0, 1.0 - t / 0.12),
                                                          tilt=6.0 * max(0.0, 1.0 - t / 0.12))))
    pounce = ma.key_static(rig, "Pounce", [(0, lambda r: mk.clear_pose(r))] +
                           [(f, lambda r, j=j: lunge(r, j)) for f, j in ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5))])
    made.append(pounce)
    bpy.data.objects.remove(idle)
    bpy.data.objects.remove(walk)
    bpy.data.objects.remove(run)
    rig.animation_data.action = None
    # The scream on her face and teeth (both carry the shape): shut in the
    # idle and the walk, half open in the run, wide in the lunge. Talk has no
    # face track: Godot moves her mouth ("Speak") on her lines.
    curves = (("Idle-loop", ((0, 0.0), (int(made[0].frame_range[1]), 0.0))),
              ("Walk-loop", ((0, 0.0), (int(made[1].frame_range[1]), 0.0))),
              ("Run-loop", ((0, 0.55), (int(made[2].frame_range[1]), 0.55))),
              ("Pounce", ((0, 0.0), (5, 1.0), (30, 1.0))))
    for mesh in mouths:
        keys = mesh.data.shape_keys
        keys.animation_data_create()
        scream_key = keys.key_blocks["Scream"]
        for name, pts in curves:
            act = bpy.data.actions.new(f"{name}_{mesh.name}")
            keys.animation_data.action = act
            for frame, value in pts:
                scream_key.value = value
                scream_key.keyframe_insert("value", frame=frame)
            faces.append((keys, act, name))
            keys.animation_data.action = None
        scream_key.value = 0.0
    for act in made:
        ma.push_track(rig, act, act.name)
    for keys, act, name in faces:
        track = keys.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(act.frame_range[0]), act)
        strip.name = name
    mk.clear_pose(rig)


def materials(p: mp.Person) -> None:
    mp.skin_previews(p, PREFIX)
    mp.preview_material(bpy.data.materials["maya_eyes"], colour=(0.0, 0.0, 0.0), specular=0.0)
    for name, colour in COLOURS.items():
        mp.preview_material(bpy.data.materials[f"{PREFIX}_{name}"], colour=colour, roughness=0.85, specular=0.1)


def main() -> None:
    mk.start()
    p = mp.assemble(KEY, NAME, PREFIX, SPEC)
    teeth = p.head["teeth"].data.shape_keys.key_blocks
    drop = max(a.co.z - b.co.z for a, b in zip(teeth["Basis"].data, teeth["Grin"].data, strict=True))
    assert 0.015 < drop < 0.030, f"Lower teeth move {drop * 1000:.1f} mm in the stair grin"
    outfit = dress(p)
    long_hair(p, outfit["cardigan"])
    materials(p)
    cg.curl_axes(p.rig, "r")
    cg.curl_axes(p.rig, "l")
    animate(p)
    meshes = p.meshes() + list(outfit.values())
    # Her eyes in the lunge, for props/ghost/maya_ghost.gd (eye_offset).
    p.rig.animation_data.use_nla = False
    p.rig.animation_data.action = bpy.data.actions["Pounce"]
    bpy.context.scene.frame_set(8)
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    joints = [p.rig.matrix_world @ p.rig.pose.bones[name].head for name in mk.EYE_BONES.values()]
    error = (eyes - joints[0].lerp(joints[1], 0.5)).length
    assert error < 0.006, f"Maya's eyes are {error * 1000:.1f} mm off their joints during the lunge"
    print(f"  eyes in the lunge (Blender): {tuple(round(c, 3) for c in eyes)}; Godot eye_offset "
          f"(0, {eyes.z:.3f}, {eyes.y:.3f}) before the scene turns her round")
    p.rig.animation_data.action = None
    p.rig.animation_data.use_nla = True
    bpy.context.scene.frame_set(0)
    for o in meshes:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris (Maya): {sum(len(o.data.loop_triangles) for o in meshes)}")
    mh.export([p.rig] + meshes, GLB, animated=True)
    if "--preview" in sys.argv:
        preview(p)
    for o in [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("MAYA DONE")


def preview(p: mp.Person) -> None:
    mp.studio()
    rig = p.rig
    rig.animation_data.use_nla = False
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    for name, action, frame, target, angle, dist, lens in (
            ("maya_face", None, 0, eyes - Vector((0, 0, 0.03)), 15, 0.8, 85),
            ("maya_idle_front", "Idle-loop", 0, Vector((0, 0, 0.85)), 0, 4.0, 50),
            ("maya_idle_three_q", "Idle-loop", 0, Vector((0, 0, 0.85)), 35, 4.0, 50),
            ("maya_idle_side", "Idle-loop", 0, Vector((0, 0, 0.85)), 90, 4.0, 50),
            ("maya_idle_back", "Idle-loop", 0, Vector((0, 0, 0.85)), 180, 4.0, 50),
            ("maya_walk_side", "Walk-loop", 20, Vector((0, 0, 0.85)), 90, 4.0, 50),
            ("maya_talk_front", "Talk-loop", 0, eyes - Vector((0, 0, 0.25)), 10, 1.6, 50),
            ("maya_warn_front", "Warn-loop", 0, Vector((0, 0, 1.0)), 15, 3.2, 50),
            ("maya_pounce_side", "Pounce", 12, Vector((0, 0, 0.9)), 70, 4.0, 50)):
        rig.animation_data.action = bpy.data.actions.get(action) if action else None
        if action is None:
            mk.clear_pose(rig)
        bpy.context.scene.frame_set(frame)
        mp.shoot(PREVIEWS / f"{name}.png", target, angle, dist, lens, size=(800, 1000))
    rig.animation_data.action = None
    rig.animation_data.use_nla = True


if __name__ == "__main__":
    main()
