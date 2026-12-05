"""Maya's ghost (owner, 3 Dec 2026: "go with MakeHuman for Maya's ghost"; her
look as proposed and approved the same day: "long loose black hair, a plain
off-white salwar kameez and pale skin").

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_maya.py [-- --preview]

A MakeHuman woman of about 25 (MPFB, CC0 assets: see mpfb_kit.py) with the
game-engine rig (53 bones), MakeHuman's long straight hair (long01) and the
clothes made here from MakeHuman's own fitting helpers, so they sit on her
body and bend with it:
  kameez   the tights helper from the waist up (sleeves to below the elbow, a
           round neck) and the skirt helper below it, cut just under the knee,
           a little A-line, slit up both sides to the hip
  salwar   the tights helper's legs, loose round the calves and gathered at
           the ankles
Her face has one blend shape, "Scream" (MakeHuman's expression units: the
mouth wide open, the neck tight), and the mouth has a dark inside.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop  standing, head to one side, arms hanging; she sways, and now and
             then her head jerks
  Pounce     from standing into a lunge at you in 0.27 s, arms reaching, hands
             clawed, screaming (props/ghost/maya_ghost.gd plays it)
  Run-loop   the chase (owner, 3 Dec 2026: "the ghost should start chasing the
             player"): bent forward, arms reaching for you, mouth half open;
             a stride every 10 frames, 1.93 m a cycle at 30 fps (2.9 m/s)
  Walk-loop  hunched, head hanging, arms limp: searching, and going away
  Talk-loop  alive, in her own last recording (owner, 6 Dec 2026): upright,
             facing her camera, hands together in front of her, shoulders
             up; she nods as she talks and once glances aside at the door.
             No face track: Godot moves her mouth with her lines
             (levels/part1/investigation/generator_and_double.gd)

Writes assets/models/people/maya/Maya_Ghost.glb, her textures (assets/textures/people/maya_*,
copied from MakeHuman's library) and art_source/blender/people/maya.blend;
with --preview, renders to art_source/blender/people/previews/. Materials are
named for the Godot library (assets/materials/kit/maya_*.tres). Skin, hair and
eye colour are graded in Godot (pale, the hair black).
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
GLB = ROOT / "assets" / "models" / "people" / "maya" / "Maya_Ghost.glb"   # one folder per character
BLEND = ROOT / "art_source" / "blender" / "people" / "maya.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"

PHENOTYPE = {"gender": 0.0, "age": 0.5, "muscle": 0.35, "weight": 0.4, "height": 0.5, "proportions": 0.6,
             "cupsize": 0.4, "firmness": 0.5, "race": {"caucasian": 0.5, "african": 0.25, "asian": 0.25}}
TEXTURES = {   # assets/textures/people/<name> <- MakeHuman's library (CC0)
    "maya_skin_albedo.png": ("skins/young_caucasian_female/young_lightskinned_female_diffuse.png", 2048),
    "maya_hair_albedo.png": ("hair/long01/long01_diffuse.png", 1024),
    "maya_brows_albedo.png": ("eyebrows/eyebrow001/eyebrow001.png", 512),
    "maya_lashes_albedo.png": ("eyelashes/eyelashes01/eyelashes01.png", 512),
    "maya_eyes_albedo.png": ("eyes/materials/grey_eye.png", 512),
    # Alive, in her own recording (owner, 6 Dec 2026): her skin as it was (no
    # painted sockets or grey lips: paint_face only touches maya_skin) and
    # brown eyes. props/people/maya_recorded.gd puts them on.
    "maya_alive_skin_albedo.png": ("skins/young_caucasian_female/young_lightskinned_female_diffuse.png", 2048),
    "maya_alive_eyes_albedo.png": ("eyes/materials/brown_eye.png", 512),
}
SCREAM = {"mouth-open": 1.0, "neck-platysma": 0.8, "mouth-depression-retraction": 0.5,
          "nose-left-dilatation": 0.5, "nose-right-dilatation": 0.5}

TOP_OUT = 0.006            # the kameez's body stands off the tights helper (m)
SKIRT_OUT = 0.012          # and its lower half off the skirt helper, outside the top's hem
FLARE = 0.16               # the kameez widens this much (fraction) from hip to hem
SLEEVE = 0.55              # sleeves end this far down the forearm (0 elbow, 1 wrist)
HEM_BELOW_KNEE = 0.07      # the kameez's hem, under the knee joint (m)
SLIT_BELOW_HIP = 0.04      # its side slits start this far under the hip joint


# How far the salwar stands off the leg (m), along the calf (0 ankle .. 1 knee)
# and the thigh (0 knee .. 1 hip): gathered at the ankle, baggy round the calf.
CALF_LOOSE = ((0.0, 0.004), (0.1, 0.012), (0.35, 0.022), (0.7, 0.024), (1.0, 0.018))
THIGH_LOOSE = ((0.0, 0.018), (1.0, 0.01))
FOLDS = 6                  # soft vertical folds round each leg of the salwar, and
SKIRT_FOLDS = 9            # round the kameez's skirt


def _profile(points: tuple[tuple[float, float], ...], t: float) -> float:
    t = max(points[0][0], min(points[-1][0], t))
    for (t0, a), (t1, b) in zip(points, points[1:]):
        if t <= t1:
            return a + (b - a) * (t - t0) / (t1 - t0)
    return points[-1][1]


def leg_side(x: float) -> str:
    return "l" if x > 0 else "r"


def closest_on(segment: tuple[Vector, Vector], p: Vector) -> Vector:
    a, b = segment
    t = max(0.0, min(1.0, mh.along(p, segment)))
    return a.lerp(b, t)


def make_clothes(body: bpy.types.Object, rig: bpy.types.Object) -> tuple[bpy.types.Object, bpy.types.Object]:
    bones = {b.name for b in rig.data.bones}
    seg = {name: mh.rest_segment(rig, name) for name in ("thigh_l", "thigh_r", "calf_l", "calf_r",
                                                          "foot_l", "foot_r", "lowerarm_l", "lowerarm_r")}
    knee = seg["calf_l"][0].z
    ankle = seg["foot_l"][0].z
    hip = seg["thigh_l"][0].z
    skirt_ids = mh.in_group(body, "helper-skirt")
    waist = max(body.data.vertices[i].co.z for i in skirt_ids)     # the skirt helper's top
    hem = knee - HEM_BELOW_KNEE
    print(f"  joints: hip {hip:.3f}, knee {knee:.3f}, ankle {ankle:.3f}; skirt top {waist:.3f}, hem {hem:.3f}")

    # Kameez, upper half: the tights from just under the skirt's top up,
    # without neck, hands or the lower forearm.
    top = mh.copy_part(body, "helper-tights", "Maya_Kameez")
    weights = mh.bone_weights(top, bones)
    keep = set()
    for v, w in zip(top.data.vertices, weights):
        bone = mh.dominant(w)
        torso = bone.startswith(("spine", "pelvis"))
        if torso and v.co.z < hip or bone in ("neck_01", "head") or bone.startswith(("hand", "thumb", "index",
                                                                                    "middle", "ring", "pinky")):
            continue
        if bone.startswith("lowerarm") and mh.along(v.co, seg[bone]) > SLEEVE:
            continue
        if bone.startswith(("thigh", "calf", "foot", "ball")):
            continue
        keep.add(v.index)
    mh.keep_only(top, keep)
    _push_out(top, TOP_OUT)

    # Kameez, lower half: the skirt helper down to the hem, flared, slit.
    skirt = mh.copy_part(body, "helper-skirt", "Maya_KameezSkirt")
    mh.keep_only(skirt, {v.index for v in skirt.data.vertices if v.co.z >= hem})
    _push_out(skirt, SKIRT_OUT)
    ring = [v.co for v in skirt.data.vertices if v.co.z > waist - 0.03]
    centre_y = sum(c.y for c in ring) / len(ring)
    for v in skirt.data.vertices:
        drop = max(0.0, min(1.0, (hip - v.co.z) / (hip - hem)))
        around = math.atan2(v.co.x, v.co.y - centre_y)
        k = 1.0 + FLARE * drop ** 1.3 + 0.025 * drop * math.sin(SKIRT_FOLDS * around)
        v.co.x *= k
        v.co.y = centre_y + (v.co.y - centre_y) * k
    _slit_sides(skirt, centre_y, hip - SLIT_BELOW_HIP)
    kameez = _join([top, skirt])

    # Salwar: the tights' legs from the hips to the ankles, loose at the
    # calves and gathered at the ankles.
    salwar = mh.copy_part(body, "helper-tights", "Maya_Salwar")
    weights = mh.bone_weights(salwar, bones)
    keep = set()
    for v, w in zip(salwar.data.vertices, weights):
        bone = mh.dominant(w)
        if v.co.z < ankle - 0.005 or v.co.z > waist + 0.02:
            continue
        if bone.startswith(("thigh", "calf", "pelvis")) or (bone.startswith("foot") and v.co.z >= ankle - 0.005):
            keep.add(v.index)
    mh.keep_only(salwar, keep)
    for v in salwar.data.vertices:
        p = v.co
        side = leg_side(p.x)
        if p.z > knee:
            out = _profile(THIGH_LOOSE, (p.z - knee) / (hip - knee))
        else:
            calf = max(0.0, (p.z - ankle) / (knee - ankle))             # 0 ankle .. 1 knee
            out = _profile(CALF_LOOSE, calf)
            if calf < 0.18:                                             # gathered: little folds
                out += 0.003 * math.sin(p.z * 2 * math.pi / 0.022) * (1.0 - calf / 0.18)
        bone_seg = seg[f"thigh_{side}"] if p.z > knee else seg[f"calf_{side}"]
        axis = closest_on(bone_seg, p)
        radial = Vector((p.x - axis.x, p.y - axis.y, 0.0))
        if radial.length > 1e-6:
            around = math.atan2(radial.x, radial.y)
            v.co += radial.normalized() * out * (1.0 + 0.3 * math.sin(FOLDS * around))
    mh.tidy_edges(kameez)
    mh.tidy_edges(salwar, level_below=ankle + 0.04, level_at=ankle + 0.004)
    for obj in (kameez, salwar):
        mh.box_uvs(obj)
    mh.name_material(kameez, "maya_kameez", (0.86, 0.83, 0.76))
    mh.name_material(salwar, "maya_salwar", (0.84, 0.81, 0.74))
    return kameez, salwar


def _push_out(obj: bpy.types.Object, distance: float) -> None:
    obj.data.update()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * distance
    bm.to_mesh(obj.data)
    bm.free()


def _slit_sides(obj: bpy.types.Object, centre_y: float, below: float) -> None:
    """Opens the side seams below `below`: the faces whose middle lies at the
    sides (where the body's width is) go."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    gone = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.z < below:
            angle = math.atan2(abs(c.x), abs(c.y - centre_y) + 1e-9)       # 90 degrees = at the side
            if angle > math.radians(84):
                gone.append(f)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    print(f"  slits: {len(gone)} faces")


def _join(objs: list[bpy.types.Object]) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    return objs[0]


# --- Her face and hair ------------------------------------------------------------
def paint_face(body: bpy.types.Object, eyes: bpy.types.Object, texture: pathlib.Path) -> None:
    """Into her skin texture: dark, sunken eye sockets and grey lips (owner,
    3 Dec 2026: she "looks very funny": white and clean, a doll's face). Faces
    near each eyeball and the basemesh's "lips" group, rasterised in UV space,
    softened, then laid over the skin."""
    import numpy as np
    img = bpy.data.images.load(str(texture))
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    pts = np.array([v.co for v in eyes.data.vertices])
    centres = [Vector(pts[pts[:, 0] > 0].mean(axis=0)), Vector(pts[pts[:, 0] < 0].mean(axis=0))]
    lips = mh.in_group(body, "lips") if "lips" in body.vertex_groups else set()
    uv = body.data.uv_layers.active.data
    sockets = np.zeros((h, w), dtype=np.float32)
    mouth = np.zeros((h, w), dtype=np.float32)
    for poly in body.data.polygons:
        c = poly.center
        weight = 0.0
        for e in centres:
            dz = (c.z - e.z) / (0.024 if c.z > e.z else 0.034)          # deeper under the eye
            d = ((c.x - e.x) / 0.03) ** 2 + dz ** 2 + ((c.y - e.y) / 0.05) ** 2
            weight = max(weight, max(0.0, 1.0 - d) ** 1.2)
        on_lips = all(v in lips for v in poly.vertices)
        if weight <= 0.0 and not on_lips:
            continue
        tri = [(uv[i].uv.x * w, uv[i].uv.y * h) for i in poly.loop_indices]
        for k in range(1, len(tri) - 1):
            if weight > 0.0:
                _fill(sockets, tri[0], tri[k], tri[k + 1], weight)
            if on_lips:
                _fill(mouth, tri[0], tri[k], tri[k + 1], 1.0)
    for mask in (sockets, mouth):
        for _ in range(3):                                        # soft edges
            mask[:] = _blur(mask, 6)
    rgb = px[:, :, :3]
    rgb *= (1.0 - 0.6 * sockets)[:, :, None]
    rgb[:] = rgb * (1.0 - 0.6 * mouth[:, :, None]) + np.array([0.38, 0.36, 0.42]) * 0.6 * mouth[:, :, None]
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = str(texture)
    img.file_format = "PNG"
    img.save()
    print(f"  face painted: {int((sockets > 0.05).sum())} px of eye socket, {int((mouth > 0.05).sum())} px of lip")


def _fill(img, a, b, c, value: float) -> None:
    import numpy as np
    xs, ys = (a[0], b[0], c[0]), (a[1], b[1], c[1])
    x0, x1 = max(int(min(xs)), 0), min(int(max(xs)) + 1, img.shape[1] - 1)
    y0, y1 = max(int(min(ys)), 0), min(int(max(ys)) + 1, img.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-12:
        return
    l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (l1 + l2 <= 1.02)
    region = img[y0:y1 + 1, x0:x1 + 1]
    region[inside] = np.maximum(region[inside], value)


def _blur(img, r: int):
    import numpy as np
    out = img
    for axis in (0, 1):
        c = np.cumsum(np.pad(out, [(r + 1, r) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
        out = (np.take(c, range(2 * r + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, c.shape[axis] - 2 * r - 1), axis=axis)) / (2 * r + 1)
    return out


def mess_hair(hair: bpy.types.Object) -> None:
    """MakeHuman's long01 is combed straight like a wig: its strands are
    pushed about a little (a slow noise along each card's normal and down the
    length), so it hangs loose and tangled."""
    from mathutils import noise
    hair.data.update()
    bm = bmesh.new()
    bm.from_mesh(hair.data)
    bm.normal_update()
    top = max(v.co.z for v in bm.verts)
    for v in bm.verts:
        hang = max(0.0, min(1.0, (top - v.co.z) / 0.5))         # more toward the ends
        n = noise.noise_vector(v.co * 9.0)
        v.co += v.normal * n.x * 0.012 * hang + Vector((n.y * 0.01, n.z * 0.006, 0.0)) * hang
    bm.to_mesh(hair.data)
    bm.free()


# --- Poses -----------------------------------------------------------------------
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def stand(rig: bpy.types.Object, sway: float = 0.0, twitch: float = 0.0) -> None:
    """Hunched, head hanging forward and to one side so the hair falls round
    the face, one shoulder low, arms hanging a little in front of her, the
    fingers half curled; `sway` -1..1 leans her a little, `twitch` 0..1 jerks
    the head over and up."""
    mh.clear_pose(rig)
    mh.turn(rig, "upperarm_l", Y, 40)
    mh.turn(rig, "upperarm_r", Y, -35)
    mh.turn(rig, "upperarm_l", X, -7)
    mh.turn(rig, "upperarm_r", X, -12)
    mh.turn(rig, "lowerarm_l", X, 40)
    mh.turn(rig, "lowerarm_r", X, 26)
    claw(rig, "l", 0.45)
    claw(rig, "r", 0.6)
    mh.turn(rig, "spine_01", Y, 2.0 * sway)
    mh.turn(rig, "spine_02", X, 6)
    mh.turn(rig, "spine_03", X, 9)
    mh.turn(rig, "spine_03", Y, -5)                    # her right shoulder lower
    mh.turn(rig, "clavicle_r", Y, 6)
    mh.turn(rig, "neck_01", X, 14 - 6 * twitch)
    mh.turn(rig, "head", X, 16 - 10 * twitch)
    mh.turn(rig, "head", Y, 20 + 14 * twitch)


def claw(rig: bpy.types.Object, side: str, amount: float) -> None:
    """Fingers bent at every joint, like claws."""
    for finger in ("index", "middle", "ring", "pinky"):
        for joint in ("01", "02", "03"):
            pb = rig.pose.bones[f"{finger}_{joint}_{side}"]
            pb.rotation_mode = "QUATERNION"
            from mathutils import Quaternion
            pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion((1, 0, 0), math.radians(28 * amount))
    bpy.context.view_layer.update()


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    """Coming at you: bent forward, head up to your face, both arms reaching
    for you, fingers clawed, one leg trailing."""
    mh.clear_pose(rig)
    for bone, deg in (("spine_01", 9), ("spine_02", 10), ("spine_03", 9)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -12)
    mh.turn(rig, "head", X, -14 + 3 * jitter)
    mh.turn(rig, "head", Y, 9 - 5 * jitter)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"upperarm_{side}", X, -78 - 4 * jitter * sign)
        mh.turn(rig, f"upperarm_{side}", Z, -24 * sign)
        mh.turn(rig, f"lowerarm_{side}", X, 14)
        mh.turn(rig, f"hand_{side}", X, -25)
        claw(rig, side, 1.0)
    mh.turn(rig, "thigh_l", X, 28)
    mh.turn(rig, "calf_l", X, 38)
    mh.turn(rig, "thigh_r", X, -14)
    mh.turn(rig, "calf_r", X, 22)
    mh.turn(rig, "foot_l", X, -25)
    mh.turn(rig, "foot_r", X, -20)


def talk(rig: bpy.types.Object, nod: float = 0.0, glance: float = 0.0, breath: float = 0.0) -> None:
    """Alive, speaking to her camera: upright, a little forward, shoulders
    up, hands together in front of her waist; `nod` -1..1 tips her head,
    `glance` 0..1 turns it toward the door at her right, `breath` lifts her
    chest."""
    mh.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"upperarm_{side}", Y, 34 * sign)
        mh.turn(rig, f"upperarm_{side}", X, TALK_ARM)
        mh.turn(rig, f"lowerarm_{side}", X, TALK_FOREARM)
        mh.turn(rig, f"lowerarm_{side}", Y, 30 * sign)
        claw(rig, side, 0.25)
    mh.turn(rig, "spine_02", X, 3 - 1.5 * breath)
    mh.turn(rig, "spine_03", X, 2 - 1.5 * breath)
    mh.turn(rig, "neck_01", X, 2)
    mh.turn(rig, "head", X, -3 + 5 * nod)
    mh.turn(rig, "head", Y, -3)
    mh.turn(rig, "neck_01", Z, -10 * glance)
    mh.turn(rig, "head", Z, -24 * glance)


TALK_ARM, TALK_FOREARM = -6, -10     # arms a little forward; forearms up toward the waist
TALK_KEYS = ((0, 0.0, 0.0, 0.0), (22, 0.8, 0.0, 0.6), (40, -0.2, 0.0, 0.0), (64, 0.5, 0.0, 0.8), (90, 0.0, 0.0, 0.2),
             (104, 0.0, 1.0, 0.4), (124, 0.1, 1.0, 0.6), (138, 0.0, 0.0, 0.3), (160, 0.7, 0.0, 0.8),
             (180, 0.0, 0.0, 0.0))


# Run and walk cycles: (frame, left thigh, left knee, right thigh, right knee,
# twist), degrees; a thigh's minus swings it forward, a knee's plus bends it.
RUN_KEYS = ((0, -36, 12, 30, 55, 1.0), (5, -4, 20, -38, 85, 0.0), (10, 30, 55, -36, 12, -1.0),
            (15, -38, 85, -4, 20, 0.0), (20, -36, 12, 30, 55, 1.0))
WALK_KEYS = ((0, -20, 6, 16, 22, 1.0), (9, -2, 10, -16, 40, 0.0), (18, 16, 22, -20, 6, -1.0),
             (27, -16, 40, -2, 10, 0.0), (36, -20, 6, 16, 22, 1.0))


def stride(rig: bpy.types.Object, legs: tuple, run: bool) -> None:
    """One pose of a cycle: the legs as given; running, bent forward with
    both arms reaching; walking, the hunched stand with the arms swinging a
    little."""
    l_thigh, l_knee, r_thigh, r_knee, twist = legs
    if run:
        mh.clear_pose(rig)
        for bone, deg in (("spine_01", 10), ("spine_02", 9), ("spine_03", 6)):
            mh.turn(rig, bone, X, deg)
        mh.turn(rig, "spine_02", Z, 5 * twist)
        mh.turn(rig, "neck_01", X, -10)
        mh.turn(rig, "head", X, -12)
        mh.turn(rig, "head", Y, 10)
        for side, sign in (("l", 1), ("r", -1)):
            mh.turn(rig, f"upperarm_{side}", X, -68 + 10 * twist * sign)
            mh.turn(rig, f"upperarm_{side}", Z, -20 * sign)
            mh.turn(rig, f"lowerarm_{side}", X, 18)
            claw(rig, side, 0.85)
    else:
        stand(rig)
        mh.turn(rig, "upperarm_l", X, 8 * twist)
        mh.turn(rig, "upperarm_r", X, -8 * twist)
    for side, thigh, knee in (("l", l_thigh, l_knee), ("r", r_thigh, r_knee)):
        mh.turn(rig, f"thigh_{side}", X, thigh)
        mh.turn(rig, f"calf_{side}", X, knee)
        mh.turn(rig, f"foot_{side}", X, -0.35 * knee)


def animate(rig: bpy.types.Object, body: bpy.types.Object) -> None:
    rig.animation_data_create()
    keys = body.data.shape_keys
    keys.animation_data_create()
    scream = keys.key_blocks["Scream"]

    # Idle-loop, 4 s.
    idle = bpy.data.actions.new("Idle-loop")
    rig.animation_data.action = idle
    for frame, sway, twitch in ((0, 0.0, 0.0), (30, 1.0, 0.0), (60, 0.0, 0.0), (74, -0.4, 0.0), (76, -0.5, 1.0),
                                (84, -0.6, 0.9), (95, -0.8, 0.0), (120, 0.0, 0.0)):
        stand(rig, sway, twitch)
        mh.key_pose(rig, frame)
    _track(rig.animation_data, idle)
    rig.animation_data.action = None
    shut = bpy.data.actions.new("Idle-loop_face")
    keys.animation_data.action = shut
    scream.value = 0.0
    scream.keyframe_insert("value", frame=0)
    scream.keyframe_insert("value", frame=120)
    _track(keys.animation_data, shut, "Idle-loop")
    keys.animation_data.action = None

    # Pounce, 1 s: into the lunge in 8 frames, then holding it, shaking.
    pounce = bpy.data.actions.new("Pounce")
    rig.animation_data.action = pounce
    stand(rig)
    mh.key_pose(rig, 0)
    for frame, jitter in ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5)):
        lunge(rig, jitter)
        mh.key_pose(rig, frame)
    _track(rig.animation_data, pounce)
    rig.animation_data.action = None
    face = bpy.data.actions.new("Pounce_face")
    keys.animation_data.action = face
    for frame, value in ((0, 0.0), (5, 1.0), (30, 1.0)):
        scream.value = value
        scream.keyframe_insert("value", frame=frame)
    _track(keys.animation_data, face, "Pounce")
    keys.animation_data.action = None

    # Run-loop and Walk-loop.
    for name, cycle, run, mouth in (("Run-loop", RUN_KEYS, True, 0.55), ("Walk-loop", WALK_KEYS, False, 0.0)):
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame, *legs in cycle:
            stride(rig, tuple(legs), run)
            mh.key_pose(rig, frame)
        _track(rig.animation_data, action)
        rig.animation_data.action = None
        face_action = bpy.data.actions.new(name + "_face")
        keys.animation_data.action = face_action
        scream.value = mouth
        scream.keyframe_insert("value", frame=0)
        scream.keyframe_insert("value", frame=cycle[-1][0])
        _track(keys.animation_data, face_action, name)
        keys.animation_data.action = None
    # Talk-loop, 6 s: her last recording. The rig only (the mouth is Godot's).
    action = bpy.data.actions.new("Talk-loop")
    rig.animation_data.action = action
    for frame, nod, glance, breath in TALK_KEYS:
        talk(rig, nod, glance, breath)
        mh.key_pose(rig, frame)
    _track(rig.animation_data, action)
    rig.animation_data.action = None
    mh.clear_pose(rig)
    scream.value = 0.0


def _track(anim: bpy.types.AnimData, action: bpy.types.Action, name: str | None = None) -> None:
    track = anim.nla_tracks.new()
    track.name = name or action.name
    strip = track.strips.new(track.name, int(action.frame_range[0]), action)
    strip.name = track.name


def _centre(obj: bpy.types.Object) -> Vector:
    dg = bpy.context.evaluated_depsgraph_get()
    me = obj.evaluated_get(dg).to_mesh()
    c = sum((obj.matrix_world @ v.co for v in me.vertices), Vector()) / len(me.vertices)
    obj.evaluated_get(dg).to_mesh_clear()
    return c


def preview(objects: list[bpy.types.Object], rig: bpy.types.Object, body: bpy.types.Object) -> None:
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    for anim in (rig.animation_data, body.data.shape_keys.animation_data):
        anim.use_nla = False                       # show the poses set here, not the animations
    mh.clear_pose(rig)
    preview_people.render(PREVIEWS / "maya_rest", target=(0, 0, 0.8), dist=2.6,
                          views=((0, "front"), (35, "three_q"), (90, "side"), (180, "back")))
    stand(rig)
    preview_people.render(PREVIEWS / "maya_idle", target=(0, 0, 0.8), dist=2.6, views=((20, "three_q"),))
    lunge(rig)
    body.data.shape_keys.key_blocks["Scream"].value = 1.0
    preview_people.render(PREVIEWS / "maya_pounce", target=(0, -0.1, 0.9), dist=2.6,
                          views=((0, "front"), (70, "side")))
    stride(rig, RUN_KEYS[1][1:], True)
    preview_people.render(PREVIEWS / "maya_run", target=(0, -0.1, 0.9), dist=2.6, views=((70, "side"), (20, "front")))
    body.data.shape_keys.key_blocks["Scream"].value = 0.0
    talk(rig)
    preview_people.render(PREVIEWS / "maya_talk", target=(0, 0, 0.8), dist=2.6,
                          views=((0, "front"), (35, "three_q"), (90, "side")))
    talk(rig, glance=1.0)
    preview_people.render(PREVIEWS / "maya_talk_glance", target=(0, 0, 1.2), dist=1.6, views=((0, "front"),))
    body.data.shape_keys.key_blocks["Scream"].value = 1.0
    head = rig.matrix_world @ rig.pose.bones["head"].head
    preview_people.render(PREVIEWS / "maya_scream", target=tuple(head + Vector((0, -0.02, 0.06))), dist=0.6,
                          views=((10, "face"),), res=(640, 640))
    mh.clear_pose(rig)
    body.data.shape_keys.key_blocks["Scream"].value = 0.0


def main() -> None:
    mh.start()
    body, rig = mh.human(PHENOTYPE, rig="game_engine", skin="young_caucasian_female/young_caucasian_female.mhmat",
                         eyes="high-poly/high-poly.mhclo", eyebrows="eyebrow001/eyebrow001.mhclo",
                         eyelashes="eyelashes01/eyelashes01.mhclo", hair="long01/long01.mhclo")
    mh.bake(body)
    mh.expression(body, "Scream", SCREAM)              # by vertex index: before anything is deleted
    body.name = "Maya_Body"
    rig.name = "Maya_Rig"
    kameez, salwar = make_clothes(body, rig)
    mh.mouth_dark(body, rig, "Maya_Mouth", "maya_mouth")
    mh.strip_helpers(body)
    gone = mh.hide_covered(body, [kameez, salwar])
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    parts = {"Maya_Body": "maya_skin"}
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj in (body, kameez, salwar):
            continue
        for key, mat, name in (("long01", "maya_hair", "Maya_Hair"), ("high-poly", "maya_eyes", "Maya_Eyes"),
                               ("eyebrow", "maya_brows", "Maya_Brows"), ("eyelashes", "maya_lashes", "Maya_Lashes")):
            if key in obj.name:
                obj.name = obj.data.name = name
                parts[name] = mat
    for name, mat in parts.items():
        mh.name_material(bpy.data.objects[name], mat)
        mh.tidy(bpy.data.objects[name])
    mess_hair(bpy.data.objects["Maya_Hair"])
    mh.tidy(bpy.data.objects["Maya_Hair"], weld=1e-4)
    animate(rig, body)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris: {sum(len(o.data.loop_triangles) for o in meshes)}")
    mh.export([rig] + meshes, GLB, animated=True)
    mh.save_textures(TEXTURES)
    paint_face(body, bpy.data.objects["Maya_Eyes"], mh.PEOPLE_TEXTURES / "maya_skin_albedo.png")
    for name, pose in (("standing", stand), ("lunging", lunge)):
        for anim in (rig.animation_data, body.data.shape_keys.animation_data):
            anim.use_nla = False
        pose(rig)
        eyes = _centre(bpy.data.objects["Maya_Eyes"])
        # Godot, in maya_ghost.tscn's frame (the model turned to face -Z): (-x, z, y).
        print(f"  eyes {name}: Godot ({-eyes.x:.3f}, {eyes.z:.3f}, {eyes.y:.3f})")
    mh.clear_pose(rig)
    for anim in (rig.animation_data, body.data.shape_keys.animation_data):
        anim.use_nla = True
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        preview(meshes, rig, body)
    print("MAYA DONE")


if __name__ == "__main__":
    main()
