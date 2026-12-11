"""The investigator (story bible v1.0; docs/investigation/06 section 4,
"Protagonist's body: late 20s, rain jacket, jeans"), from MakeHuman (MPFB,
CC0 assets: see mpfb_kit.py). It replaces the capsule stand-in
(props/people/stand_in_man.gd) and the capsule hands round the camcorder
(owner, 10 Dec 2026: "what are the two clips ... the character in that looks
shit"; "we need a hand holding the camera ... it currently looks weird";
"more detailing on ... every character ... even if it comes to using more
polys").

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_protagonist.py [-- --preview]

Two models from one man:

  Protagonist.glb       all of him, rigged (game-engine rig, 53 bones), for
                        307's TV feed, the false clips, his double and the
                        cot. A man in his late 20s, South Asian, short black
                        hair; MakeHuman's casual suit 05 recoloured into a
                        dark navy rain jacket over a charcoal shirt and dark
                        jeans; dark trainers. A node `CamcorderSocket` on
                        his right hand bone is where the camcorder sits when
                        he holds it (Film and FilmWalk), as the first-person
                        arm holds it.
  Protagonist_Arm.glb   his right forearm and hand, jacket sleeve and all,
                        gripping the camcorder as he holds it lowered: the
                        palm on its right side under the strap, the fingers
                        round the front corner by the lens, the thumb at the
                        back on the record button. Static, subdivided once
                        (it is seen a hand's length from the eye), in the
                        camcorder's own frame: player/camcorder/ puts it
                        under the camcorder's model with no offset.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop      standing, at ease, breathing
  Bowed-loop     standing still, head hung (his double before it looks up)
  Walk-loop      an ordinary walk, 36 frames a cycle at 30 fps
  Film-loop      standing, holding the camcorder lowered in his right hand
  FilmWalk-loop  walking with it
  Sit-loop       on the edge of a cot (seat 0.45 m), forearms on his knees
  SitBowed-loop  the same, head hung

Writes assets/models/people/protagonist/{Protagonist,Protagonist_Arm}.glb,
assets/textures/people/protagonist_* and art_source/blender/people/
protagonist.blend; with --preview, renders to art_source/blender/people/
previews/protagonist_*. Blender axes: he faces -Y, feet on z = 0 (Godot: he
faces +Z; props/people/stand_in_man.gd turns him round).
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import hair_cards as hc  # noqa: E402
import mpfb_kit as mh  # noqa: E402
import skin_detail as sd  # noqa: E402

ROOT = mh.ROOT
NAME = "Protagonist"
GLB_DIR = ROOT / "assets" / "models" / "people" / "protagonist"
GLB = GLB_DIR / f"{NAME}.glb"
ARM_GLB = GLB_DIR / f"{NAME}_Arm.glb"
CAMCORDER = ROOT / "assets" / "models" / "camcorder" / "Camcorder_Handheld.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "protagonist.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
PEOPLE = ROOT / "assets" / "textures" / "people"
SUIT, SHOES = "male_casualsuit05", "shoes02"

PHENOTYPE = {"gender": 1.0, "age": 0.53, "muscle": 0.55, "weight": 0.48, "height": 0.56, "proportions": 0.55,
             "race": {"caucasian": 0.6, "african": 0.25, "asian": 0.15}}
TEXTURES = {   # assets/textures/people/<name> <- MakeHuman's library (CC0); the skin and the outfit are recoloured
    "protagonist_brows_albedo.png": ("eyebrows/eyebrow010/eyebrow010.png", 512),
    "protagonist_lashes_albedo.png": ("eyelashes/eyelashes02/eyelashes02.png", 512),
    "protagonist_eyes_albedo.png": ("eyes/materials/brown_eye.png", 512),
    "protagonist_shoes_albedo.png": (f"clothes/{SHOES}/{SHOES}_diffuse.png", 1024),
    "protagonist_outfit_normal.png": (f"clothes/{SUIT}/{SUIT}_normal.png", 2048),
}
SKIN_SRC = "skins/young_caucasian_male/young_lightskinned_male_diffuse.png"
SKIN_OUT = PEOPLE / "protagonist_skin_albedo.png"
OUTFIT_OUT = PEOPLE / "protagonist_outfit_albedo.png"
# A medium brown complexion (the light-skinned texture's mean scaled to it).
SKIN_MEAN = np.array([0.56, 0.38, 0.27])
JACKET = np.array([0.075, 0.095, 0.13])     # dark navy rain jacket
SHIRT = np.array([0.16, 0.15, 0.15])        # charcoal shirt (its stripes kept, dimmed)
DENIM = np.array([0.085, 0.105, 0.16])      # dark jeans
# His hair (detail pass, 11 Dec 2026; MakeHuman's short02 was a light brown
# bowl): short and black, cards grown from his scalp (hair_cards.py), parted
# on his left, the top longer and swept back and over, the sides and the
# back short. The scalp under it is painted HAIR_COLOUR.
HAIR_COLOUR = (0.03, 0.025, 0.022)
HAIR_SLOTS = 8
HAIR_LAYERS = [   # see hair_cards.groom; lengths are scaled by _hair_length()
    dict(count=520, spacing=0.0055, length=(0.03, 0.045), height=0.002, width=0.016, step=0.007, slots=[0, 1, 2],
         lift=0.08, taper=0.5),
    dict(count=520, spacing=0.0055, length=(0.035, 0.055), height=0.005, width=0.013, step=0.007, slots=[2, 3, 4, 5],
         lift=0.15, taper=0.5),
    dict(count=320, spacing=0.0072, length=(0.04, 0.06), height=0.008, width=0.011, step=0.007, slots=[4, 5, 6, 7],
         lift=0.25, taper=0.55, wave=(0.002, 0.04)),
]
PARTING_X = 0.035      # the parting, on his left (+X), this far from the middle

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
FINGERS = ("index", "middle", "ring", "pinky")
SEAT = 0.45


# --- Textures ----------------------------------------------------------------------

def _pixels(path: pathlib.Path) -> tuple[bpy.types.Image, np.ndarray]:
    img = bpy.data.images.load(str(path))
    w, h = img.size
    rgba = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(rgba)
    return img, rgba.reshape(h, w, 4)


def _save(rgba: np.ndarray, dest: pathlib.Path, size: int) -> None:
    h, w = rgba.shape[:2]
    out = bpy.data.images.new(dest.stem, w, h, alpha=True)
    out.pixels.foreach_set(rgba.ravel())
    if w > size:
        out.scale(size, size * h // w)
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.filepath_raw = str(dest)
    out.file_format = "PNG"
    out.save()
    print(f"  texture {dest.name}: {out.size[0]} x {out.size[1]}")


def skin_texture() -> None:
    """The light-skinned texture scaled, channel by channel, to SKIN_MEAN
    (lips, brows and shading keep their contrast)."""
    _, rgba = _pixels(mh.LIBRARY / SKIN_SRC)
    rgb = rgba[:, :, :3]
    lum = rgb.sum(axis=2)
    skin = lum > 0.3                                    # not the black between the UV islands
    mean = rgb[skin].mean(axis=0)
    rgb[:] = np.clip(rgb * (SKIN_MEAN / mean), 0.0, 1.0)
    _save(rgba, SKIN_OUT, 2048)


def outfit_texture(suit: bpy.types.Object) -> None:
    """The suit's texture: the jacket navy, the shirt charcoal, the jeans dark.
    Which pixel is which: the UV islands by height on the body (jeans below
    the belt), and above it, the shirt's saturated red-and-black stripes from
    the jacket's grey-green by colour."""
    _, rgba = _pixels(mh.LIBRARY / "clothes" / SUIT / f"{SUIT}_diffuse.png")
    h, w = rgba.shape[:2]
    label = _island_labels(suit, 1024, lambda z: 2 if z < 0.95 else 1)
    label = np.repeat(np.repeat(label, h // 1024, axis=0), w // 1024, axis=1)
    rgb = rgba[:, :, :3]
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    upper = label == 1
    stripes = upper & ((sat > 0.12) | (lum < 0.06))
    jacket = upper & ~stripes
    jeans = label == 2
    for mask, colour in ((jacket, JACKET), (stripes, SHIRT), (jeans, DENIM)):
        if mask.any():
            mean = max(float(lum[mask].mean()), 1e-3)
            rgb[mask] = np.clip(colour * (lum[mask] / mean)[:, None] ** 0.8, 0.0, 1.0)
    _save(rgba, OUTFIT_OUT, 2048)


def _island_labels(obj: bpy.types.Object, n: int, kind_at) -> np.ndarray:
    """An n x n image of the object's UV islands, each filled with
    kind_at(its median height on the body), seams grown over."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    bm.faces.ensure_lookup_table()
    parent = list(range(len(bm.faces)))

    def find(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for e in bm.edges:
        if len(e.link_faces) != 2:
            continue
        a, b = e.link_faces
        if all((la[uv].uv - lb[uv].uv).length < 1e-5 for la in a.loops for lb in b.loops
               if la.vert == lb.vert and la.vert in e.verts):
            parent[find(a.index)] = find(b.index)
    islands: dict[int, list] = {}
    for f in bm.faces:
        islands.setdefault(find(f.index), []).append(f)
    label = np.zeros((n, n), dtype=np.uint8)
    for faces in islands.values():
        z = sorted(f.calc_center_median().z for f in faces)[len(faces) // 2]
        kind = kind_at(z)
        for f in faces:
            pts = [(lp[uv].uv.x * n, lp[uv].uv.y * n) for lp in f.loops]
            for k in range(1, len(pts) - 1):
                _fill(label, pts[0], pts[k], pts[k + 1], kind)
    bm.free()
    for _ in range(4):
        grown = label.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            shifted = np.roll(label, (dy, dx), axis=(0, 1))
            grown = np.where(grown == 0, shifted, grown)
        label = grown
    return label


def _fill(img: np.ndarray, a, b, c, value: int) -> None:
    xs, ys = (a[0], b[0], c[0]), (a[1], b[1], c[1])
    x0, x1 = max(int(min(xs)), 0), min(int(max(xs)) + 1, img.shape[1] - 1)
    y0, y1 = max(int(min(ys)), 0), min(int(max(ys)) + 1, img.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)

    def side(p, q):
        return (q[0] - p[0]) * (gy - p[1]) - (q[1] - p[1]) * (gx - p[0])
    d1, d2, d3 = side(a, b), side(b, c), side(c, a)
    inside = ((d1 >= 0) & (d2 >= 0) & (d3 >= 0)) | ((d1 <= 0) & (d2 <= 0) & (d3 <= 0))
    region = img[y0:y1 + 1, x0:x1 + 1]
    region[inside] = value


def show_texture(material: str, path: pathlib.Path) -> None:
    """Puts a recoloured texture into the Blender material (for previews)."""
    mat = bpy.data.materials.get(material)
    if not mat or not mat.use_nodes:
        return
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image and "normal" not in node.image.name.lower():
            node.image = bpy.data.images.load(str(path))
            return


# --- Poses -------------------------------------------------------------------------

def local_turn(rig: bpy.types.Object, bone: str, axis, degrees: float) -> None:
    """Turns a bone about its own axis (X curls a finger)."""
    pb = rig.pose.bones[bone]
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(axis, math.radians(degrees))
    bpy.context.view_layer.update()


def relax_hand(rig: bpy.types.Object, side: str, amount: float = 1.0) -> None:
    """A hand at rest: the fingers a little curled, more toward the little finger."""
    for i, finger in enumerate(FINGERS):
        for joint, deg in (("01", 10 + 4 * i), ("02", 18 + 4 * i), ("03", 10)):
            local_turn(rig, f"{finger}_{joint}_{side}", X, deg * amount)
    local_turn(rig, f"thumb_02_{side}", X, 8 * amount)


# The grip round the camcorder (right hand), as a camcorder with a hand
# strap is held: the palm on its right side, on the strap's pad; the fingers
# forward and a little up (GRIP_TILT), wrapped round the front corner and
# over the top; the thumb at the back. Owner, 11 Dec 2026, on the first try
# (set by eye, fingers straight along the side and curled toward the palm):
# "we cannot make these mistakes in detailing": the fingers went through
# the camcorder. Since then nothing here is set by eye: solve_grip() bends
# each joint, base to tip, until its skin meets the camcorder's shape
# (CAMCORDER_SOLIDS) and stops there, and the build fails if any vertex of
# the hand or forearm lies inside it. The solved turns (GRIP_SOLVED) are put
# on the hand in every pose that holds the camcorder.
# How far each finger fans out from the middle one (degrees, in the palm's
# plane, + away from the middle finger): the rest pose fans them wide; held
# round something they lie nearly side by side.
GRIP_SPREAD = {"index": 3, "middle": 0, "ring": 2, "pinky": 5}
# The thumb's start before it is wrapped: turned toward the palm and down
# behind the camcorder.
GRIP_THUMB = (("thumb_01_r", Z, -16), ("thumb_01_r", X, 10))
# How far each joint may bend (degrees, about the bone's X): the knuckle,
# the middle joint, the last.
FLEX_MAX = {"01": 80.0, "02": 100.0, "03": 75.0}
THUMB_FLEX_MAX = {"02": 20.0, "03": 25.0}
# How far a finger may open back at its knuckle (degrees).
FINGER_OPEN_MAX = 30.0
# A natural curl: how far each joint closes for one step of the whole finger.
CURL_RATIO = {"01": 1.0, "02": 1.3, "03": 0.75}
GRIP_GAP = 0.0015                 # skin to camcorder when a joint stops bending
GRIP_MAX_PENETRATION = 0.0005     # the build fails beyond this
GRIP_SOLVED: dict[str, Quaternion] = {}


def grip(rig: bpy.types.Object) -> None:
    """The right hand round the camcorder: the solved turns (solve_grip), or,
    before they are solved, the fingers spread and straight, the thumb set."""
    if GRIP_SOLVED:
        for bone, q in GRIP_SOLVED.items():
            pb = rig.pose.bones[bone]
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = q.copy()
        bpy.context.view_layer.update()
        return
    close_fingers(rig)
    for bone, axis, deg in GRIP_THUMB:
        local_turn(rig, bone, axis, deg)


def _fan(rig: bpy.types.Object, finger: str) -> float:
    """Degrees between a finger's first bone and the middle one's, in the
    palm's plane (+ away from the middle finger)."""
    pose = rig.pose.bones
    n, _ = palm_normal(rig, "r")
    def flat(b):
        d = pose[b].tail - pose[b].head
        return (d - n * d.dot(n)).normalized()
    mid, own = flat("middle_01_r"), flat(f"{finger}_01_r")
    side = (pose[f"{finger}_01_r"].head - pose["middle_01_r"].head)
    side = (side - n * side.dot(n)).normalized()
    angle = math.degrees(mid.angle(own))
    return angle if own.dot(side) >= mid.dot(side) else -angle


def close_fingers(rig: bpy.types.Object) -> None:
    """Turns each finger about its knuckle (its bone's Z) until it fans out
    from the middle finger by GRIP_SPREAD, no more."""
    for finger in ("index", "ring", "pinky"):
        for _ in range(4):
            error = _fan(rig, finger) - GRIP_SPREAD[finger]
            if abs(error) < 0.3:
                break
            local_turn(rig, f"{finger}_01_r", Z, error)
            if abs(_fan(rig, finger) - GRIP_SPREAD[finger]) > abs(error):
                local_turn(rig, f"{finger}_01_r", Z, -2.0 * error)


def aim(rig: bpy.types.Object, bone: str, direction) -> None:
    """Turns a bone, and everything on it, to point along `direction`
    (armature space: he faces -Y, +X is his left, +Z up)."""
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    q = (pb.tail - pb.head).normalized().rotation_difference(Vector(direction).normalized())
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def spin(rig: bpy.types.Object, bone: str, degrees: float) -> None:
    """Turns a bone about its own length."""
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    axis = (pb.tail - pb.head).normalized()
    head = pb.head.copy()
    r = Quaternion(axis, math.radians(degrees)).to_matrix().to_4x4()
    pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def palm_normal(rig: bpy.types.Object, side: str) -> tuple[Vector, Vector]:
    """(out of the palm, along the hand) as posed."""
    pose = rig.pose.bones
    along = (pose[f"middle_01_{side}"].head - pose[f"hand_{side}"].head).normalized()
    across = (pose[f"index_01_{side}"].head - pose[f"pinky_01_{side}"].head).normalized()
    n = across.cross(along).normalized()
    return (n if side == "r" else -n), along


def face_palm(rig: bpy.types.Object, side: str, toward, bone: str) -> None:
    """Spins `bone` (the forearm or the hand) so the palm faces `toward`
    as nearly as it can."""
    bpy.context.view_layer.update()
    pb = rig.pose.bones[bone]
    axis = (pb.tail - pb.head).normalized()
    cur, _ = palm_normal(rig, side)
    want = Vector(toward)
    a = (cur - axis * cur.dot(axis)).normalized()
    b = (want - axis * want.dot(axis)).normalized()
    spin(rig, bone, math.degrees(math.atan2(axis.dot(a.cross(b)), a.dot(b))))


def hang(rig: bpy.types.Object, side: str, forward: float = 0.0) -> None:
    """An arm hanging at ease, the palm to the thigh; `forward` swings it
    (degrees, + forward)."""
    s = -1.0 if side == "r" else 1.0               # outward: -X for the right arm
    aim(rig, f"upperarm_{side}", (s * 0.13, 0.03, -1.0))
    if forward:
        mh.turn(rig, f"upperarm_{side}", X, -forward)
    up_dir = rig.pose.bones[f"upperarm_{side}"]
    d = (up_dir.tail - up_dir.head).normalized()
    aim(rig, f"lowerarm_{side}", d + Vector((s * -0.04, -0.2 - 0.004 * max(forward, 0.0), 0.0)))
    face_palm(rig, side, (-s, 0.0, 0.0), f"lowerarm_{side}")
    lower = rig.pose.bones[f"lowerarm_{side}"]
    aim(rig, f"hand_{side}", (lower.tail - lower.head).normalized())
    face_palm(rig, side, (-s, 0.0, 0.0), f"hand_{side}")
    relax_hand(rig, side)


# The right arm holding the camcorder lowered in front of his chest: the
# upper arm, the forearm and the hand aimed (armature space), the palm
# turned in toward his left. The hand is level although the forearm rises
# a little (the wrist bent down), so the lens looks straight ahead.
HOLD_UPPER = (0.10, -0.30, -0.95)
HOLD_LOWER = (0.30, -0.92, 0.25)
HOLD_HAND = (0.16, -0.99, 0.02)
# A turn of the hand's aim (world), measured so that the camcorder in his
# hand looks level and straight ahead (main(): level_the_lens()).
HOLD_LEVEL = [Matrix.Identity(3)]


def hold(rig: bpy.types.Object, breath: float = 0.0) -> None:
    aim(rig, "upperarm_r", HOLD_UPPER)
    aim(rig, "lowerarm_r", Vector(HOLD_LOWER) + Vector((0.0, 0.0, 0.02 * breath)))
    face_palm(rig, "r", (1.0, 0.0, 0.0), "lowerarm_r")
    # The fingers rise GRIP_TILT above the lens and the hand turns GRIP_YAW
    # in: the hand is tilted up and turned toward his left by as much, so the
    # lens looks level and ahead (main() checks it).
    # HOLD_LEVEL is the measured rest of it (main(): solved with the grip).
    turn = HOLD_LEVEL[0] @ Matrix.Rotation(math.radians(GRIP_YAW), 3, "Z")
    aim(rig, "hand_r", turn @ Matrix.Rotation(math.radians(GRIP_TILT), 3, "X") @ Vector(HOLD_HAND))
    face_palm(rig, "r", turn @ Vector((1.0, 0.0, 0.0)), "hand_r")
    grip(rig)


def stand(rig: bpy.types.Object, breath: float = 0.0, bowed: float = 0.0, camcorder: bool = False,
          swing: float = 0.0) -> None:
    """At ease: arms hanging, weight even; `breath` 0..1 lifts the chest;
    `bowed` 0..1 hangs the head; `swing` -1..1 swings the arms (walking)."""
    mh.clear_pose(rig)
    mh.turn(rig, "spine_02", X, -1.2 * breath)
    mh.turn(rig, "spine_03", X, -1.0 * breath + 6 * bowed)
    mh.turn(rig, "neck_01", X, 4 + 16 * bowed)
    mh.turn(rig, "head", X, 2 + 30 * bowed)
    hang(rig, "l", 16 * swing)
    if camcorder:
        hold(rig, breath)
    else:
        hang(rig, "r", -16 * swing)


# Walk: (frame, left thigh, left knee, right thigh, right knee, swing);
# a thigh's minus swings it forward, a knee's plus bends it.
WALK_KEYS = ((0, -22, 5, 18, 20, 1.0), (9, -3, 12, -12, 42, 0.0), (18, 18, 20, -22, 5, -1.0),
             (27, -12, 42, -3, 12, 0.0), (36, -22, 5, 18, 20, 1.0))


def stride(rig: bpy.types.Object, legs: tuple, camcorder: bool = False) -> None:
    l_thigh, l_knee, r_thigh, r_knee, swing = legs
    stand(rig, camcorder=camcorder, swing=swing)
    mh.turn(rig, "spine_01", Z, -3 * swing)
    for side, thigh, knee in (("l", l_thigh, l_knee), ("r", r_thigh, r_knee)):
        mh.turn(rig, f"thigh_{side}", X, thigh)
        mh.turn(rig, f"calf_{side}", X, knee)
        mh.turn(rig, f"foot_{side}", X, -0.4 * knee + 0.3 * max(thigh, 0.0))


# Seated, the arms: upper arms down and forward to the knees, forearms
# forward and in over them (left side; the right mirrors X).
SIT_UPPER = Vector((0.2, -0.45, -0.87))
SIT_LOWER = Vector((-0.45, -0.85, -0.25))


def sit(rig: bpy.types.Object, bowed: float = 0.0, breath: float = 0.0) -> None:
    """On the edge of a cot, SEAT high: thighs level, shins down, leaning
    forward with his forearms on his knees, hands loosely together."""
    mh.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"thigh_{side}", X, -88)
        mh.turn(rig, f"thigh_{side}", Z, 6 * sign)
        mh.turn(rig, f"calf_{side}", X, 92)
        mh.turn(rig, f"foot_{side}", X, -4)
    for bone, deg in (("spine_01", 10), ("spine_02", 9), ("spine_03", 6)):
        mh.turn(rig, bone, X, deg - 1.0 * breath)
    for side, sign in (("l", 1), ("r", -1)):
        aim(rig, f"upperarm_{side}", SIT_UPPER * Vector((sign, 1, 1)))
        aim(rig, f"lowerarm_{side}", SIT_LOWER * Vector((sign, 1, 1)))
        face_palm(rig, side, (-sign, 0.0, 0.0), f"lowerarm_{side}")
        lower = rig.pose.bones[f"lowerarm_{side}"]
        aim(rig, f"hand_{side}", (lower.tail - lower.head).normalized() + Vector((0, 0, -0.5)))
        relax_hand(rig, side, 1.4)
    mh.turn(rig, "neck_01", X, 2 + 14 * bowed)
    mh.turn(rig, "head", X, -6 + 34 * bowed)


def seat(rig: bpy.types.Object, body_parts: list[bpy.types.Object]) -> None:
    """Moves the rig so his seat rests on SEAT (z) at y 0: measured on the
    posed outfit."""
    pts = np.vstack([_evaluated(o) for o in body_parts])
    hips = pts[(np.abs(pts[:, 0]) < 0.16) & (pts[:, 2] < 0.9)]
    under = hips[:, 2].min()
    rig.location = Vector((0.0, 0.0, SEAT - under))
    bpy.context.view_layer.update()


def _evaluated(obj: bpy.types.Object) -> np.ndarray:
    dg = bpy.context.evaluated_depsgraph_get()
    me = obj.evaluated_get(dg).to_mesh()
    pts = np.array([obj.matrix_world @ v.co for v in me.vertices])
    obj.evaluated_get(dg).to_mesh_clear()
    return pts


# --- Animations --------------------------------------------------------------------

def animate(rig: bpy.types.Object, parts: list[bpy.types.Object]) -> None:
    rig.animation_data_create()
    # Every action is keyed before any NLA track exists (with tracks below
    # it, Blender adjusts a key at the scene's current frame to the stack's
    # blend, and every action after the first began in a wrong pose; found
    # by validate_assets.py's loop check, 11 Dec 2026).
    made = []

    def action(name: str, keys) -> None:
        act = bpy.data.actions.new(name)
        rig.animation_data.action = act
        for frame, pose in keys:
            rig.location = Vector()
            pose()
            mh.key_pose(rig, frame)
        made.append(act)
        rig.animation_data.action = None

    breaths = ((0, 0.0), (45, 1.0), (90, 0.0))
    action("Idle-loop", [(f, lambda b=b: stand(rig, b)) for f, b in breaths])
    action("Bowed-loop", [(f, lambda b=b: stand(rig, b, bowed=1.0)) for f, b in breaths])
    action("Film-loop", [(f, lambda b=b: stand(rig, b, camcorder=True)) for f, b in breaths])
    action("Walk-loop", [(f, lambda k=k: stride(rig, k)) for f, *k in WALK_KEYS])
    action("FilmWalk-loop", [(f, lambda k=k: stride(rig, k, camcorder=True)) for f, *k in WALK_KEYS])
    # Seated: the root comes down onto the seat (keyed on the root bone).
    for name, bowed in (("Sit-loop", 0.0), ("SitBowed-loop", 1.0)):
        act = bpy.data.actions.new(name)
        rig.animation_data.action = act
        for frame, b in breaths:
            sit(rig, bowed, b)
            seat_drop = _seat_drop(rig, parts)
            root = rig.pose.bones["Root"]
            root.matrix = Matrix.Translation(Vector((0.0, 0.0, seat_drop))) @ root.matrix
            bpy.context.view_layer.update()
            mh.key_pose(rig, frame)
        made.append(act)
        rig.animation_data.action = None
    for act in made:
        _track(rig.animation_data, act)
    mh.clear_pose(rig)


def _seat_drop(rig: bpy.types.Object, parts: list[bpy.types.Object]) -> float:
    pts = np.vstack([_evaluated(o) for o in parts])
    hips = pts[(np.abs(pts[:, 0]) < 0.16) & (pts[:, 2] < 0.9) & (pts[:, 1] > -0.12)]
    return SEAT - float(hips[:, 2].min())


def _track(anim: bpy.types.AnimData, act: bpy.types.Action) -> None:
    track = anim.nla_tracks.new()
    track.name = act.name
    strip = track.strips.new(act.name, int(act.frame_range[0]), act)
    strip.name = act.name


# --- His hair and his clothes ------------------------------------------------------------

def _on_top(centre: Vector, top: float):
    """0 at the temples' height and below, 1 on the crown."""
    return lambda p: max(0.0, min(1.0, (p.z - (top - 0.09)) / 0.06))


def _hair_length(centre: Vector, top: float):
    """A factor on a strand's length by where it grows: the top and the
    front (the part he sweeps over) long, the sides and the back of the head
    short, shortest at the nape."""
    up = _on_top(centre, top)

    def at(p: Vector) -> float:
        front = max(0.0, min(1.0, (centre.y - p.y) / 0.06))
        nape = max(0.0, min(1.0, ((top - 0.14) - p.z) / 0.04))
        return (0.55 + 0.55 * up(p) + 0.25 * front * up(p)) * (1.0 - 0.35 * nape)
    return at


def _hair_height(centre: Vector, top: float):
    """A factor on how far the cards stand off the scalp: the top full, the
    sides lying close."""
    up = _on_top(centre, top)
    return lambda p: 0.45 + 1.1 * up(p)


def make_hair(body: bpy.types.Object, rig: bpy.types.Object, suit: bpy.types.Object) -> bpy.types.Object:
    """Short black hair: cards grown from his scalp (hair_cards.py), parted
    on his left (PARTING_X); the top full and swept over to his right, the
    front falling across the forehead as a short fringe, the sides and the
    back short and lying close, combed down and back."""
    hc.paint_atlas(PEOPLE / "protagonist_hair_albedo.png", slots=HAIR_SLOTS, seed=11, size=(1024, 512),
                   strands=(40, 70), wave=0.6, tip_spread=0.2, thickness=(1.1, 1.8), short_from=0.7)
    faces = hc.scalp_faces(body)
    pts = [c for f in faces for c in f[0]]
    centre = sum(pts, Vector()) / len(pts)
    top = max(c.z for c in pts)
    front_edge = min(c.y for c in pts)

    def comb(p: Vector, n: Vector) -> Vector:
        side = 1.0 if p.x > PARTING_X else -1.0
        if p.z > top - 0.07:
            fringe = max(0.0, min(1.0, (front_edge + 0.07 - p.y) / 0.05))      # 1 at the hairline
            over = Vector((side * 0.55, 0.75, 0.0))                             # swept over and back
            across = Vector((side * 0.9, -0.35, -0.1))                          # across the forehead
            return over * (1 - fringe) + across * fringe
        s = 1.0 if p.x >= 0 else -1.0                # the sides and back: down and back
        return Vector((s * 0.1, 0.6, -1.0))
    mh.clear_pose(rig)
    colliders = hc.Colliders([body, suit])
    layers = [dict(layer, hug=0.2, hug_below=-1.0, gravity=(0.005, 0.03), fall_after=0.2,
                   length_at=_hair_length(centre, top), height_at=_hair_height(centre, top)) for layer in HAIR_LAYERS]
    return hc.groom(f"{NAME}_Hair", body, rig, colliders, layers=layers, comb=comb, slots=HAIR_SLOTS, seed=13,
                    material="protagonist_hair")


def wind_consistently(obj: bpy.types.Object) -> int:
    """Turns the faces wound against their neighbours (MakeHuman's casual
    suit had 20 such edges: an inside-out face renders as a hole) so each
    connected piece is wound one way, the way most of its faces already
    were. Vertices do not move (the grip is solved on this mesh)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    before = {f.index: f.normal.copy() for f in bm.faces}
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    seen, turned = set(), 0
    for f in bm.faces:
        if f.index in seen:
            continue
        piece, todo = [], [f]
        seen.add(f.index)
        while todo:
            g = todo.pop()
            piece.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        todo.append(h)
        flipped = [g for g in piece if g.normal.dot(before[g.index]) < 0]
        if len(flipped) * 2 > len(piece):            # recalc turned the whole piece over: turn it back
            bmesh.ops.reverse_faces(bm, faces=piece)
            turned += len(piece) - len(flipped)
        else:
            turned += len(flipped)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return turned


# --- The camcorder in his hand ---------------------------------------------------------

def load_camcorder() -> bpy.types.Object:
    """The camcorder's GLB as one empty with its meshes under it (Blender
    frame: lens +Y, X right, Z up)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(CAMCORDER))
    new = [o for o in bpy.data.objects if o not in before]
    dark = bpy.data.materials.new("preview_camcorder")
    dark.use_nodes = True
    dark.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1)
    for o in new:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(dark)
    root = bpy.data.objects.new("Camcorder", None)
    bpy.context.scene.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
    return root


# Where the camcorder sits in his right hand (owner, 11 Dec 2026: "we cannot
# make these mistakes in detailing", the fingers went through it). The grip
# of a hand-strap camcorder: the palm flat on its right side under the strap,
# the long fingers along the side and bent at their middle joints round the
# front corner, beside the lens; the index along the top by the zoom rocker;
# the thumb round the back by the record button. In the camcorder's own frame
# (Blender axes: +X its right side, +Y the lens, +Z up) the hand's palm (fitted
# to its skin, fit_palm) faces -X; its length rises GRIP_TILT degrees toward
# +Z and turns GRIP_YAW in toward the camcorder; the middle knuckle sits at
# GRIP_KNUCKLE (y, z): one finger bone behind the front, so the middle joints
# come to the corner. How far out on X is solved (the palm GRIP_GAP off the
# side). The hand is ~19 cm, the camcorder 13.5 cm with its lens: the fingers
# have to bend round its front or stand out in the lens's view.
GRIP_TILT = 0.0
# The hand turned in about its own index axis (degrees): the heel of the hand
# is thicker than its knuckles, so a palm resting flat on the side angles in;
# square to the side, the wrist met the battery's corner and held the
# knuckles 2.5 cm off. hold() turns the hand back by as much in the Film pose,
# so the lens still looks ahead.
GRIP_YAW = 15.0
# The hand rolled about its own length (degrees), the palm turned up. Not
# used (0): it is there to try grips with (the solver handles any).
GRIP_ROLL = 0.0
GRIP_KNUCKLE = (0.0, 0.0)
GRIP_SIDE = [0.06]                # the knuckle's X, solved by solve_grip()

# The camcorder's shape (tools/blender/build_camcorder.py, measured from its
# mesh; camcorder frame): its body, the raised grip on top, the strap's two
# metal brackets on the right side, and the open flip screen on the left.
# Its hand strap is not here: his hand goes under it (the camcorder's own
# strap is hidden in his hand, and arm_strap() draws one over the back of
# his hand into the same brackets). Boxes are (min, max).
CAMCORDER_SOLIDS = {
    "body": ((-0.035, -0.0652, -0.0301), (0.031, 0.042, 0.0302)),
    "top": ((-0.024, -0.050, 0.030), (0.022, 0.016, 0.0442)),
    "bracket_front": ((0.024, 0.027, -0.0096), (0.0315, 0.037, 0.0176)),
    "bracket_back": ((0.024, -0.047, -0.0096), (0.0315, -0.037, 0.0176)),
    "screen": ((-0.1, 0.0142, -0.022), (-0.035, 0.0235, 0.026)),
}
# Their rounded edges (build_camcorder.py EDGE, GRIP_EDGE).
CAMCORDER_ROUND = {"body": 0.007, "top": 0.006}
# The lens (build_camcorder.py LENS_AXIS, LENS_SCALE): its axis (x, z), the
# barrel as a cylinder along +Y (radius, y from, y to; its hood is 17.6 mm),
# and what it sees: a cone from the glass (y, radius, half angle in degrees)
# that no finger may enter, or it is in his footage.
CAMCORDER_LENS_AXIS = (-0.006, 0.006)
CAMCORDER_LENS = ((0.0185, 0.040, 0.0705),)
CAMCORDER_VIEW = (0.0656, 0.011, 40.0)
# The strap's line (build_camcorder.py strap()): its ends in the brackets,
# its height on the side, its section (radius, x and z scale).
STRAP_ENDS = ((0.025, -0.042), (0.025, 0.032))        # (x, y) at the back, at the front
STRAP_Z = 0.004
STRAP_SECTION = (0.0085, 0.42, 1.4)


def camcorder_distance(points: np.ndarray) -> np.ndarray:
    """Signed distance (metres) from each point (camcorder frame, N x 3) to
    the camcorder's shape: negative inside."""
    best = np.full(len(points), np.inf)
    for name, (lo, hi) in CAMCORDER_SOLIDS.items():
        r = CAMCORDER_ROUND.get(name, 0.0)
        c = (np.array(lo) + np.array(hi)) / 2.0
        h = (np.array(hi) - np.array(lo)) / 2.0 - r
        q = np.abs(points - c) - h
        d = np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(q.max(axis=1), 0.0) - r
        best = np.minimum(best, d)
    radial = np.hypot(points[:, 0] - CAMCORDER_LENS_AXIS[0], points[:, 2] - CAMCORDER_LENS_AXIS[1])
    y_glass, r_glass, half = CAMCORDER_VIEW
    t = points[:, 1] - y_glass
    a = math.radians(half)
    best = np.minimum(best, np.maximum((radial - (r_glass + t * math.tan(a))) * math.cos(a), -t))
    for r, y0, y1 in CAMCORDER_LENS:
        dr = radial - r
        dy = np.abs(points[:, 1] - (y0 + y1) / 2.0) - (y1 - y0) / 2.0
        q = np.stack([dr, dy], axis=1)
        d = np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(q.max(axis=1), 0.0)
        best = np.minimum(best, d)
    return best


# The palm's plane, fitted to the skin of the palm by fit_palm() (solve_grip):
# "normal" out of the palm and "along" the hand toward the fingers, both in
# hand_r's own space, so the camcorder follows the hand wherever it goes.
PALM_FIT: dict[str, Vector] = {}


def fit_palm(rig: bpy.types.Object, skin: bpy.types.Object) -> None:
    """Fits a plane to the palm: the skin of hand_r that faces out of the
    palm (the bones' rough palm normal within 50 degrees). The bones alone
    (wrist to knuckle, index to little finger) tilt it: the knuckles arch, so
    a frame built from them laid the hand on its edge and held the knuckles
    4 cm off the camcorder's side."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = skin.evaluated_get(dg)
    me = ev.to_mesh()
    count = len(me.vertices)
    co = np.empty(count * 3)
    nor = np.empty(count * 3)
    me.vertices.foreach_get("co", co)
    me.vertices.foreach_get("normal", nor)
    ev.to_mesh_clear()
    idx = _dominated([skin], {"hand_r"})[0][1]
    world = np.array(skin.matrix_world)
    pts = (np.c_[co.reshape(-1, 3)[idx], np.ones(len(idx))] @ world.T)[:, :3]
    normals = nor.reshape(-1, 3)[idx] @ world[:3, :3].T
    normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-9
    rough, along = palm_normal(rig, "r")
    m3 = rig.matrix_world.to_3x3()
    rough = np.array((m3 @ rough).normalized())
    face = normals @ rough > math.cos(math.radians(50))
    palm = pts[face]
    centre = palm.mean(axis=0)
    _, _, vt = np.linalg.svd(palm - centre)
    normal = Vector(vt[2])
    if normal.dot(Vector(rough)) < 0:
        normal = -normal
    bone = (rig.matrix_world @ rig.pose.bones["hand_r"].matrix).to_3x3().inverted()
    PALM_FIT["normal"] = (bone @ normal).normalized()
    PALM_FIT["along"] = (bone @ (m3 @ along)).normalized()
    print(f"  grip: palm fitted to {len(palm)} vertices, "
          f"{math.degrees(normal.angle(Vector(rough))):.0f} degrees off the bones' palm")


def camcorder_in_hand(rig: bpy.types.Object) -> Matrix:
    """The camcorder's world matrix for the current pose, from the hand: its
    middle knuckle, its length (wrist to knuckle) and the way the palm faces
    (index to little finger, crossed). The hand's own frame: +X out of the
    back of the hand, +Y along it, +Z toward the index; in the camcorder's
    frame it is turned up by GRIP_TILT about X, its knuckle at
    (GRIP_SIDE, GRIP_KNUCKLE)."""
    pose = rig.pose.bones
    m = rig.matrix_world
    wrist = m @ pose["hand_r"].head
    knuckle = m @ pose["middle_01_r"].head
    index = m @ pose["index_01_r"].head
    pinky = m @ pose["pinky_01_r"].head
    along = (knuckle - wrist).normalized()
    across = (index - pinky).normalized()
    palm = across.cross(along).normalized()               # out of the palm
    if PALM_FIT:
        bone = (m @ pose["hand_r"].matrix).to_3x3()
        palm = (bone @ PALM_FIT["normal"]).normalized()
        along = bone @ PALM_FIT["along"]
        along = (along - palm * along.dot(palm)).normalized()
    x_axis = -palm
    z_axis = x_axis.cross(along).normalized()
    hand = Matrix.Translation(knuckle) @ Matrix((x_axis, along, z_axis)).transposed().to_4x4()
    k = Vector((GRIP_SIDE[0], *GRIP_KNUCKLE))
    return (hand @ Matrix.Rotation(math.radians(-GRIP_ROLL), 4, "Y") @ Matrix.Rotation(math.radians(-GRIP_YAW), 4, "Z")
            @ Matrix.Rotation(math.radians(-GRIP_TILT), 4, "X") @ Matrix.Translation(-k))


def _skin_points(objs: list[tuple[bpy.types.Object, np.ndarray]], cam_world: Matrix) -> np.ndarray:
    """The posed vertices `idx` of each object, in the camcorder's frame."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    to_cam = np.array(cam_world.inverted())
    for obj, idx in objs:
        if len(idx) == 0:
            continue
        ev = obj.evaluated_get(dg)
        me = ev.to_mesh()
        co = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        ev.to_mesh_clear()
        co = co.reshape(-1, 3)[idx]
        world = np.c_[co, np.ones(len(co))] @ np.array(obj.matrix_world).T
        out.append((world @ to_cam.T)[:, :3])
    return np.concatenate(out) if out else np.zeros((0, 3))


def _dominated(objs: list[bpy.types.Object], bones: set[str]) -> list[tuple[bpy.types.Object, np.ndarray]]:
    """Each object's vertices whose strongest bone is one of `bones`."""
    out = []
    for obj in objs:
        weights = mh.bone_weights(obj, ARM_BONES | {"upperarm_r"})
        out.append((obj, np.array([i for i, w in enumerate(weights) if mh.dominant(w) in bones], dtype=int)))
    return out


def solve_grip(rig: bpy.types.Object, skin: list[bpy.types.Object], thumb_too: bool = True) -> None:
    """Puts the hand on the camcorder and wraps the fingers round it (see
    GRIP_TILT, CAMCORDER_SOLIDS); fills GRIP_SOLVED and GRIP_SIDE. `skin`:
    the meshes the hand and sleeve are made of (body, outfit)."""
    GRIP_SOLVED.clear()
    PALM_FIT.clear()
    stand(rig, camcorder=True)
    fit_palm(rig, skin[0])
    palm = _dominated(skin, {"hand_r", "lowerarm_r"})

    def nearest(points) -> float:
        return float(camcorder_distance(points).min()) if len(points) else 1.0

    # The palm onto the body's right side, under the strap: move out (or in)
    # until it just clears.
    for _ in range(6):
        gap = nearest(_skin_points(palm, camcorder_in_hand(rig)))
        if abs(gap - GRIP_GAP) < 0.0002:
            break
        GRIP_SIDE[0] += GRIP_GAP - gap
    print(f"  grip: palm {nearest(_skin_points(palm, camcorder_in_hand(rig))) * 1000:.1f} mm off, knuckle at x {GRIP_SIDE[0]:.4f}")
    cam = camcorder_in_hand(rig)

    def wrap(bone: str, distal: list[str], hi: float) -> float:
        """Bends `bone` about its X as far as it goes (up to `hi` degrees)
        before the skin of `distal` comes within GRIP_GAP of the camcorder."""
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        base = pb.rotation_quaternion.copy()
        verts = _dominated(skin, set(distal))

        def clear(deg: float) -> bool:
            pb.rotation_quaternion = base @ Quaternion(X, math.radians(deg))
            bpy.context.view_layer.update()
            return nearest(_skin_points(verts, cam)) >= GRIP_GAP

        lo = -20.0
        if not clear(lo):
            pb.rotation_quaternion = base @ Quaternion(X, math.radians(lo))
            bpy.context.view_layer.update()
            return lo
        if clear(hi):
            return hi
        for _ in range(12):
            mid = (lo + hi) / 2.0
            if clear(mid):
                lo = mid
            else:
                hi = mid
        clear(lo)
        return lo

    def curl(bones: list[str]) -> list[float]:
        """Closes the three joints together (CURL_RATIO, each up to its
        FLEX_MAX) as far as they go before the finger comes within GRIP_GAP;
        then each joint from the middle out closes on alone, so the tip
        finishes the wrap. Returns the angles added to each joint."""
        pbs = [rig.pose.bones[b] for b in bones]
        for pb in pbs:
            pb.rotation_mode = "QUATERNION"
        bases = [pb.rotation_quaternion.copy() for pb in pbs]
        joints = [b.split("_")[1] for b in bones]
        verts = _dominated(skin, set(bones))

        def angles(c: float) -> list[float]:
            if c < 0.0:            # opened: only the knuckle bends back
                return [c, 0.0, 0.0]
            return [min(c * CURL_RATIO[j], FLEX_MAX[j]) for j in joints]

        def clear(c: float) -> bool:
            for pb, base, a in zip(pbs, bases, angles(c)):
                pb.rotation_quaternion = base @ Quaternion(X, math.radians(a))
            bpy.context.view_layer.update()
            return nearest(_skin_points(verts, cam)) >= GRIP_GAP

        top = max(FLEX_MAX[j] / CURL_RATIO[j] for j in joints)
        lo, hi = 0.0, top
        # Lying flat along the side, the finger has to open at the knuckle
        # first: the least it must open to clear, in 2 degree steps.
        while not clear(lo) and lo > -FINGER_OPEN_MAX:
            lo -= 2.0
        if not clear(lo):
            hi = lo
        elif clear(hi):
            lo = hi
        else:
            for _ in range(12):
                mid = (lo + hi) / 2.0
                if clear(mid):
                    lo = mid
                else:
                    hi = mid
        clear(lo)
        together = angles(lo)
        more = [0.0] + [wrap(b, bones[i:], FLEX_MAX[joints[i]] - together[i]) for i, b in enumerate(bones) if i > 0]
        return [t + m for t, m in zip(together, more)]

    for finger in FINGERS:
        bent = curl([f"{finger}_{j}_r" for j in ("01", "02", "03")])
        print(f"  grip: {finger} bends {', '.join(f'{d:.0f}' for d in bent)} degrees")
    if not thumb_too:
        return
    # The thumb's base: turned out from the palm (about its Z) only as far as
    # it must be to clear the camcorder's back, then its two joints wrapped.
    thumb = ["thumb_02_r", "thumb_03_r"]
    pb = rig.pose.bones["thumb_01_r"]
    pb.rotation_mode = "QUATERNION"
    base = pb.rotation_quaternion.copy()
    all_thumb = _dominated(skin, {"thumb_01_r", "thumb_02_r", "thumb_03_r"})

    def thumb_clear(z_deg: float, x_deg: float) -> bool:
        pb.rotation_quaternion = base @ Quaternion(Z, math.radians(z_deg)) @ Quaternion(X, math.radians(x_deg))
        bpy.context.view_layer.update()
        return nearest(_skin_points(all_thumb, cam)) >= GRIP_GAP

    # The smallest turn (about its Z, then its X) that clears it, by a grid
    # of 5 degree steps, nearest first.
    if not thumb_clear(0.0, 0.0):
        turns = sorted(((z, x) for z in range(-70, 75, 5) for x in range(-50, 55, 5)),
                       key=lambda t: t[0] ** 2 + t[1] ** 2)
        found = next((t for t in turns if thumb_clear(float(t[0]), float(t[1]))), None)
        assert found is not None, "the thumb cannot be turned clear of the camcorder"
        thumb_clear(float(found[0]), float(found[1]))
        print(f"  grip: thumb turned {found[0]} degrees (Z), {found[1]} (X) to clear the camcorder")
    bent = [wrap(b, thumb[i:], THUMB_FLEX_MAX[b.split("_")[1]]) for i, b in enumerate(thumb)]
    print(f"  grip: thumb bends {', '.join(f'{d:.0f}' for d in bent)} degrees")
    for bone in [f"{f}_{j}_r" for f in FINGERS + ("thumb",) for j in ("01", "02", "03")]:
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        GRIP_SOLVED[bone] = pb.rotation_quaternion.copy()
    everything = _dominated(skin, ARM_BONES)
    worst = nearest(_skin_points(everything, cam))
    print(f"  grip: nearest skin to the camcorder {worst * 1000:.2f} mm")
    assert worst >= -GRIP_MAX_PENETRATION, f"the hand goes {-worst * 1000:.1f} mm into the camcorder"


# --- The first-person arm -----------------------------------------------------------

ARM_BONES = {"lowerarm_r", "hand_r"} | {f"{f}_{j}_r" for f in FINGERS + ("thumb",) for j in ("01", "02", "03")}


def first_person_arm(rig: bpy.types.Object, body: bpy.types.Object, suit: bpy.types.Object,
                     cam_world: Matrix) -> bpy.types.Object:
    """His right forearm and hand, posed, as one static mesh in the
    camcorder's frame, subdivided once."""
    keep = []
    dg = bpy.context.evaluated_depsgraph_get()
    for obj, material in ((body, "protagonist_skin"), (suit, "protagonist_outfit")):
        weights = mh.bone_weights(obj, ARM_BONES | {"upperarm_r"})
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=False, depsgraph=dg)
        assert len(mesh.vertices) == len(weights), f"{obj.name}: modifiers changed its vertex count"
        mesh.transform(obj.matrix_world)
        part = bpy.data.objects.new(f"Arm_{material}", mesh)
        bpy.context.scene.collection.objects.link(part)
        chosen = {i for i, w in enumerate(weights) if sum(v for b, v in w.items() if b in ARM_BONES) >= 0.5}
        mh.keep_only(part, chosen)
        part.data.materials.clear()
        part.data.materials.append(bpy.data.materials.get(material) or bpy.data.materials.new(material))
        keep.append(part)
    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    bpy.context.view_layer.objects.active = keep[0]
    bpy.ops.object.join()
    arm = keep[0]
    arm.name = arm.data.name = f"{NAME}_Arm"
    arm.data.transform(cam_world.inverted())
    sub = arm.modifiers.new("Subdivision", "SUBSURF")
    sub.levels = sub.render_levels = 1
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.modifier_apply(modifier=sub.name)
    for poly in arm.data.polygons:
        poly.use_smooth = True
    return arm


def settle_skin(obj: bpy.types.Object, clearance: float) -> int:
    """Moves any vertex of `obj` (camcorder frame) closer than `clearance` to
    the camcorder straight out to it, along the shape's normal there. The
    subdivided arm drifts up to a couple of millimetres from the solved
    skin; this puts it back on the surface. Returns how many it moved."""
    pts = np.array([v.co for v in obj.data.vertices])
    moved = np.zeros(len(pts), dtype=bool)
    e = 1e-4
    for _ in range(4):
        d = camcorder_distance(pts)
        bad = d < clearance
        if not bad.any():
            break
        q = pts[bad]
        grad = np.stack([(camcorder_distance(q + off) - camcorder_distance(q - off)) / (2.0 * e)
                         for off in np.eye(3) * e], axis=1)
        grad /= np.linalg.norm(grad, axis=1, keepdims=True) + 1e-9
        pts[bad] = q + grad * (clearance - d[bad])[:, None]
        moved |= bad
    obj.data.vertices.foreach_set("co", pts.ravel())
    obj.data.update()
    return int(moved.sum())


def arm_strap(arm: bpy.types.Object) -> bpy.types.Object:
    """The hand strap as it lies over the back of his hand (camcorder frame):
    from the back bracket out over his hand and into the front bracket, the
    camcorder's own strap's section and rubber, 0.8 mm clear of his skin."""
    import kit_lib as kit
    from build_props_kit import Builder
    pts = np.array([v.co for v in arm.data.vertices])
    radius, sx, sz = STRAP_SECTION
    half_t, half_w = radius * sx, radius * sz
    band = pts[np.abs(pts[:, 2] - STRAP_Z) <= half_w + 0.002]
    (xb, yb), (xf, yf) = STRAP_ENDS
    ys = np.linspace(yb + 0.006, yf - 0.006, 15)
    need = []
    for y in ys:
        near = band[np.abs(band[:, 1] - y) <= 0.005]
        skin = near[:, 0].max() if len(near) else 0.0
        need.append(max(skin + half_t + 0.0008, CAMCORDER_SOLIDS["body"][1][0] + half_t + 0.0008))
    need = np.array(need)
    smooth = np.convolve(np.pad(need, 2, mode="edge"), np.ones(5) / 5.0, mode="valid")
    xs = np.maximum(smooth, need)
    line = [(xb, yb, STRAP_Z)] + [(x, y, STRAP_Z) for x, y in zip(xs, ys)] + [(xf, yf, STRAP_Z)]
    b = Builder()
    b.tube(line, radius, "camcorder_rubber", 12, up=(1, 0, 0), section=(sx, sz))
    strap = b.build(f"{NAME}_Arm_Strap", bpy.context.scene.collection)
    for poly in strap.data.polygons:
        poly.use_smooth = True
    print(f"  arm strap: {len(line)} points, out to x {xs.max():.4f} over his hand")
    return strap


# --- Previews -----------------------------------------------------------------------

def preview_grip(cam_root: bpy.types.Object, arm: bpy.types.Object, shown: tuple = ()) -> None:
    """The arm and the camcorder alone: from the player's eye (Godot: the
    camcorder's model sits at (0.2, -0.17, -0.34) from the eye, turned 10
    degrees), and round it."""
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    hidden = [o for o in scene.objects if o.type == "MESH" and (o.name.startswith(f"{NAME}_")
              or o.name == "Camcorder_Handheld_Strap") and o is not arm and o not in shown and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    m = cam_root.matrix_world
    centre = m.translation
    preview_people.render(PREVIEWS / "protagonist_grip", target=tuple(centre), dist=0.42,
                          views=((90, "strap_side"), (-90, "screen_side"), (200, "behind"), (20, "front")),
                          res=(560, 560))
    cam = scene.camera
    # Eye: Godot (-0.256, 0.17, 0.30) in the camcorder's frame -> Blender (x, -z, y).
    eye_local = Vector((-0.256, -0.30, 0.17))
    look_local = Vector((math.sin(math.radians(10)), math.cos(math.radians(10)), 0.0))
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(72)
    cam.location = m @ eye_local
    cam.rotation_euler = (m.to_3x3() @ look_local).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.render.filepath = str(PREVIEWS / "protagonist_grip_eye.png")
    bpy.ops.render.render(write_still=True)
    cam.data.sensor_fit = "AUTO"
    for o in hidden:
        o.hide_render = False


def preview_body(rig: bpy.types.Object, parts: list[bpy.types.Object]) -> None:
    import preview_people
    for anim in (rig.animation_data,):
        anim.use_nla = False
    mh.clear_pose(rig)
    stand(rig)
    preview_people.render(PREVIEWS / "protagonist_idle", target=(0, 0, 0.9), dist=2.8,
                          views=((0, "front"), (35, "three_q"), (90, "side"), (180, "back")))
    stand(rig, camcorder=True)
    preview_people.render(PREVIEWS / "protagonist_film", target=(0, 0, 0.9), dist=2.8,
                          views=((25, "three_q"), (160, "back")))
    stride(rig, WALK_KEYS[0][1:])
    preview_people.render(PREVIEWS / "protagonist_walk", target=(0, 0, 0.9), dist=2.8, views=((80, "side"),))
    stand(rig, bowed=1.0)
    preview_people.render(PREVIEWS / "protagonist_bowed", target=(0, 0, 0.9), dist=2.8, views=((20, "three_q"),))
    sit(rig, 1.0)
    rig.pose.bones["Root"].location = (0, 0, 0)
    bpy.context.view_layer.update()
    drop = _seat_drop(rig, parts)
    rig.pose.bones["Root"].matrix = Matrix.Translation(Vector((0, 0, drop))) @ rig.pose.bones["Root"].matrix
    bpy.context.view_layer.update()
    preview_people.render(PREVIEWS / "protagonist_sit", target=(0, 0, 0.6), dist=2.6, views=((30, "three_q"), (90, "side")))
    mh.clear_pose(rig)
    stand(rig)
    head = rig.matrix_world @ rig.pose.bones["head"].head
    preview_people.render(PREVIEWS / "protagonist_face", target=tuple(head + Vector((0, -0.02, 0.08))), dist=0.7,
                          views=((15, "face"),), res=(640, 640))
    rig.animation_data.use_nla = True


# --- Build ---------------------------------------------------------------------------

def main() -> None:
    mh.start()
    body, rig = mh.human(PHENOTYPE, rig="game_engine", skin="young_caucasian_male/young_caucasian_male.mhmat",
                         eyes="high-poly/high-poly.mhclo", eyebrows="eyebrow010/eyebrow010.mhclo",
                         eyelashes="eyelashes02/eyelashes02.mhclo",
                         clothes=(f"{SUIT}/{SUIT}.mhclo", f"{SHOES}/{SHOES}.mhclo"))
    mh.bake(body)
    body.name = f"{NAME}_Body"
    rig.name = f"{NAME}_Rig"
    mh.mouth_dark(body, rig, f"{NAME}_Mouth", "protagonist_mouth")
    mh.strip_helpers(body)
    suit = next(o for o in bpy.context.scene.objects if SUIT in o.name)
    shoes = next(o for o in bpy.context.scene.objects if SHOES in o.name)
    gone = mh.hide_covered(body, [suit, shoes])
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    parts = {body.name: "protagonist_skin"}
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or obj is body or obj.name.endswith("_Mouth"):
            continue
        for key, name, mat in ((SUIT, "Outfit", "protagonist_outfit"), (SHOES, "Shoes", "protagonist_shoes"),
                               ("high-poly", "Eyes", "protagonist_eyes"),
                               ("eyebrow", "Brows", "protagonist_brows"), ("eyelashes", "Lashes", "protagonist_lashes")):
            if key in obj.name:
                obj.name = obj.data.name = f"{NAME}_{name}"
                parts[obj.name] = mat
    for name, mat in parts.items():
        mh.name_material(bpy.data.objects[name], mat)
        mh.tidy(bpy.data.objects[name])
    print(f"  {suit.name}: {wind_consistently(suit)} faces turned to match their neighbours")
    hair = make_hair(body, rig, suit)
    parts[hair.name] = "protagonist_hair"
    skin_texture()
    maps = sd.bake(body, PEOPLE, "protagonist", size=2048, kind="young")
    hc.paint_scalp(body, SKIN_OUT, HAIR_COLOUR, roots=hc.ROOTS[hair.name])
    sd.darken_with_cavity(SKIN_OUT, maps["cavity"])
    maps["cavity"].unlink()                           # only for darkening the colour; not shipped
    outfit_texture(suit)
    mh.save_textures(TEXTURES)
    show_texture("protagonist_skin", SKIN_OUT)
    show_texture("protagonist_outfit", OUTFIT_OUT)
    hc.preview_material(hair, PEOPLE / "protagonist_hair_albedo.png", HAIR_COLOUR)

    # The grip, solved on the standing pose with the camcorder; the hand then
    # turned until the lens looks level and ahead, and the grip solved again
    # (the wrist bends with it).
    cam_root = load_camcorder()
    level = Matrix(((-1.0, 0.0, 0.0), (0.0, -1.0, 0.0), (0.0, 0.0, 1.0)))  # its right, lens, up: his right, ahead, up
    for attempt in range(5):
        solve_grip(rig, [body, suit])
        stand(rig, camcorder=True)
        cam_world = camcorder_in_hand(rig)
        axes = cam_world.to_3x3().normalized()
        ahead, up = axes.col[1], axes.col[2]
        off = math.degrees(ahead.angle(Vector((0.0, -1.0, 0.0))))
        lean = math.degrees(up.angle(Vector((0.0, 0.0, 1.0))))
        print(f"  grip: in the Film pose the lens looks {off:.1f} degrees off ahead, leans {lean:.1f}")
        if off <= 1.0 and lean <= 2.0:
            break
        HOLD_LEVEL[0] = level @ axes.inverted() @ HOLD_LEVEL[0]
    assert off <= 1.0 and lean <= 2.0, "in the Film pose the camcorder does not look level and ahead"
    cam_root.matrix_world = cam_world
    arm = first_person_arm(rig, body, suit, cam_world)
    settled = settle_skin(arm, GRIP_GAP / 2.0)
    print(f"  first-person arm: {settled} vertices settled onto the camcorder's surface")
    arm_points = np.array([v.co for v in arm.data.vertices])
    inside = -float(camcorder_distance(arm_points).min())
    print(f"  first-person arm: {len(arm_points)} vertices, deepest into the camcorder {inside * 1000:.2f} mm")
    assert inside <= GRIP_MAX_PENETRATION + 0.0005, f"the first-person arm goes {inside * 1000:.1f} mm into the camcorder"
    strap = arm_strap(arm)
    socket = bpy.data.objects.new("CamcorderSocket", None)
    bpy.context.scene.collection.objects.link(socket)
    hand = rig.pose.bones["hand_r"]
    hand_world = rig.matrix_world @ hand.matrix
    socket.parent = rig
    socket.parent_type = "BONE"
    socket.parent_bone = "hand_r"
    # A bone-parented object is placed from the bone's tail.
    tail_world = hand_world @ Matrix.Translation(Vector((0.0, hand.length, 0.0)))
    socket.matrix_parent_inverse = Matrix.Identity(4)
    socket.matrix_basis = tail_world.inverted() @ cam_world
    bpy.context.view_layer.update()
    print(f"  socket error: {(socket.matrix_world.translation - cam_world.translation).length * 1000:.2f} mm")
    if "--preview" in sys.argv:
        arm_view, strap_view = arm.copy(), strap.copy()
        for o in (arm_view, strap_view):
            bpy.context.scene.collection.objects.link(o)
            o.matrix_world = cam_world
        preview_grip(cam_root, arm_view, (strap_view,))
        bpy.data.objects.remove(arm_view)
        bpy.data.objects.remove(strap_view)
    mh.clear_pose(rig)

    meshes = [bpy.data.objects[n] for n in parts] + [bpy.data.objects[f"{NAME}_Mouth"]]
    animate(rig, [bpy.data.objects[f"{NAME}_Outfit"]])
    for o in meshes + [arm]:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris (body): {sum(len(o.data.loop_triangles) for o in meshes)}")
    cam_root.hide_set(True)
    for child in cam_root.children_recursive:
        child.hide_render = True
    mh.export([rig] + meshes + [socket], GLB, animated=True)
    mh.export([arm, strap], ARM_GLB, animated=False)
    # Only the model goes into the .blend (validate_assets.py: no unexpected
    # objects): not the camcorder it was measured with, nor the preview rig.
    for o in [cam_root, *cam_root.children_recursive] + [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        arm.hide_render = True
        strap.hide_render = True
        preview_body(rig, [bpy.data.objects[f"{NAME}_Outfit"]])
    print("PROTAGONIST DONE")


if __name__ == "__main__":
    main()
