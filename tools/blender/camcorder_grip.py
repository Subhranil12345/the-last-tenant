"""His right hand round the camcorder, solved, never posed by eye (owner, 11
Dec 2026, on fingers that went through it: "we cannot make these mistakes in
detailing"). Moved here from the MakeHuman build of build_protagonist.py for
the MetaHuman rebuild (12 Dec 2026); the method is the same:

- fit_palm(): a plane fitted to the skin of the palm (the bones alone tilt it).
- camcorder_in_hand(): where the camcorder sits for the current pose: the palm
  flat on its right side under the strap, GRIP_YAW in, the middle knuckle at
  (GRIP_SIDE, GRIP_KNUCKLE) in the camcorder's frame.
- solve_grip(): the palm moved out until it is GRIP_GAP off the side; each
  finger curled (all three joints together, CURL_RATIO, then the tips on
  alone) until its skin is GRIP_GAP off the camcorder's shape; the thumb turned
  clear (smallest turn on a 5 degree grid) and wrapped. Fails if any skin of
  the hand or forearm is inside the camcorder.

What is new for the MetaHuman hand: its finger bones do not curl about local
X as MakeHuman's did. Each joint's curl axis (and the spread axis across it)
is measured: the local axis whose turn moves the finger's tip toward the
palm (curl_axes()).

The camcorder's frame (Blender): +X its right side, +Y the lens, +Z up. Its
shape below is measured from tools/blender/build_camcorder.py's mesh; the
unit test (tests/unit_test.gd, "the hand holds it, not through it") has a copy.
"""
import math
import pathlib

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

import mpfb_kit as mh       # the generic helpers only (bone_weights, dominant, turn)

ROOT = pathlib.Path(__file__).resolve().parents[2]
CAMCORDER = ROOT / "assets" / "models" / "camcorder" / "Camcorder_Handheld.glb"
FINGERS = ("index", "middle", "ring", "pinky")
JOINTS = ("01", "02", "03")

GRIP_TILT = 0.0
GRIP_YAW = 15.0
GRIP_ROLL = 0.0
# The middle knuckle (y, z) in the camcorder's frame: back and low, so the
# long fingers bend round the front's lower right corner, clear of the lens's
# view (at mid height they crossed it, and the solver left them straight
# along the side, 12 Dec 2026).
GRIP_KNUCKLE = (-0.006, -0.012)
GRIP_SIDE = [0.06]                # the knuckle's X, solved by solve_grip()
GRIP_SPREAD = {"index": 3, "middle": 0, "ring": 2, "pinky": 5}
FLEX_MAX = {"01": 80.0, "02": 100.0, "03": 75.0}
THUMB_FLEX_MAX = {"02": 20.0, "03": 25.0}
# How far a finger may open back (degrees): MetaHuman's hand rests with its
# fingers curled (tips 33-52 mm toward the palm side), so the solver has to
# be able to straighten them before it wraps them (the MakeHuman hand rested
# flat: 30 at the knuckle and 20 at the other joints were enough there).
FINGER_OPEN_MAX = 60.0
JOINT_OPEN_MAX = 45.0
CURL_RATIO = {"01": 1.0, "02": 1.3, "03": 0.75}
GRIP_GAP = 0.0015
GRIP_MAX_PENETRATION = 0.0005
GRIP_SOLVED: dict[str, Quaternion] = {}

CAMCORDER_SOLIDS = {
    "body": ((-0.035, -0.0652, -0.0301), (0.031, 0.042, 0.0302)),
    "top": ((-0.024, -0.050, 0.030), (0.022, 0.016, 0.0442)),
    "bracket_front": ((0.024, 0.027, -0.0096), (0.0315, 0.037, 0.0176)),
    "bracket_back": ((0.024, -0.047, -0.0096), (0.0315, -0.037, 0.0176)),
    "screen": ((-0.1, 0.0142, -0.022), (-0.035, 0.0235, 0.026)),
}
CAMCORDER_ROUND = {"body": 0.007, "top": 0.006}
CAMCORDER_LENS_AXIS = (-0.006, 0.006)
CAMCORDER_LENS = ((0.0185, 0.040, 0.0705),)
CAMCORDER_VIEW = (0.0656, 0.011, 40.0)
STRAP_ENDS = ((0.025, -0.042), (0.025, 0.032))
STRAP_Z = 0.004
STRAP_SECTION = (0.0085, 0.42, 1.4)

ARM_BONES = {"lowerarm_r", "hand_r"} | {f"{f}_{j}_r" for f in FINGERS + ("thumb",) for j in JOINTS}
# Every bone of the right forearm and hand, helpers included (MetaHuman's
# twist and corrective joints): what the first-person arm is cut from.
ARM_PREFIXES = ("lowerarm_", "hand_r", "thumb_", "index_", "middle_", "ring_", "pinky_")

# Measured per bone by curl_axes(): (curl, spread) unit axes in the bone's
# local space.
AXES: dict[str, tuple[Vector, Vector]] = {}


def arm_bones(rig: bpy.types.Object) -> set[str]:
    return {b.name for b in rig.data.bones if b.name.endswith("_r") and b.name.startswith(ARM_PREFIXES)}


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


def load_camcorder() -> bpy.types.Object:
    """The camcorder's GLB as one empty with its meshes under it."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(CAMCORDER))
    new = [o for o in bpy.data.objects if o not in before]
    dark = bpy.data.materials.new("preview_camcorder")
    dark.use_nodes = True
    next(n for n in dark.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1)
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


# --- Bone helpers -----------------------------------------------------------------
# A MetaHuman bone's tail, as Blender's FBX import makes it, points across
# the limb (measured 12 Dec 2026: tail and the next joint at right angles on
# every arm, leg and finger bone): a limb's direction is from its joint to
# the next one. CHILD names the next joint; a last finger bone carries on its
# parent's line.

LIMB_CHILD = {"upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01", "thigh": "calf",
              "calf": "foot", "foot": "ball"}


def next_joint(bone: str) -> str | None:
    """The joint a bone points at (its direction is from its own joint to
    that one); None for a last finger bone."""
    if bone.startswith("spine_0"):
        n = int(bone[-1])
        return f"spine_0{n + 1}" if n < 5 else "neck_01"
    if bone in ("neck_01", "neck_02"):
        return "neck_02" if bone == "neck_01" else "head"
    stem, side = bone.rsplit("_", 1)
    if stem in LIMB_CHILD:
        return f"{LIMB_CHILD[stem]}_{side}"
    finger, _, joint = stem.rpartition("_")
    if joint in ("01", "02"):
        return f"{finger}_0{int(joint) + 1}_{side}"
    return None


def joint_dir(rig: bpy.types.Object, bone: str) -> Vector:
    """Posed direction of a bone, armature space: from its joint to the next
    (a last finger bone: on along its parent's line)."""
    pose = rig.pose.bones
    child = next_joint(bone)
    if child and child in pose:
        return (pose[child].head - pose[bone].head).normalized()
    return (pose[bone].head - pose[bone].parent.head).normalized()


def tip(rig: bpy.types.Object, bone: str) -> Vector:
    """Where a last finger bone ends: its joint carried on along its parent's
    line by 0.8 of the parent's length."""
    pose = rig.pose.bones
    parent = pose[bone].parent
    d = pose[bone].head - parent.head
    return pose[bone].head + d * 0.8


def local_turn(rig: bpy.types.Object, bone: str, axis, degrees: float) -> None:
    pb = rig.pose.bones[bone]
    pb.rotation_mode = "QUATERNION"
    pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(Vector(axis), math.radians(degrees))
    bpy.context.view_layer.update()


def aim(rig: bpy.types.Object, bone: str, direction) -> None:
    """Turns a bone, and everything on it, to point along `direction`
    (armature space: he faces -Y, +X is his left, +Z up)."""
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    q = joint_dir(rig, bone).rotation_difference(Vector(direction).normalized())
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def spin(rig: bpy.types.Object, bone: str, degrees: float) -> None:
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    axis = joint_dir(rig, bone)
    head = pb.head.copy()
    r = Quaternion(axis, math.radians(degrees)).to_matrix().to_4x4()
    pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def palm_normal(rig: bpy.types.Object, side: str) -> tuple[Vector, Vector]:
    """(out of the palm, along the hand) as posed, armature space."""
    pose = rig.pose.bones
    along = (pose[f"middle_01_{side}"].head - pose[f"hand_{side}"].head).normalized()
    across = (pose[f"index_01_{side}"].head - pose[f"pinky_01_{side}"].head).normalized()
    n = across.cross(along).normalized()
    return (n if side == "r" else -n), along


def face_palm(rig: bpy.types.Object, side: str, toward, bone: str) -> None:
    bpy.context.view_layer.update()
    axis = joint_dir(rig, bone)
    cur, _ = palm_normal(rig, side)
    want = Vector(toward)
    a = (cur - axis * cur.dot(axis)).normalized()
    b = (want - axis * want.dot(axis)).normalized()
    spin(rig, bone, math.degrees(math.atan2(axis.dot(a.cross(b)), a.dot(b))))


def curl_axes(rig: bpy.types.Object, side: str = "r") -> None:
    """Measures, for every finger and thumb joint, the axis it curls about
    toward the palm (and the spread axis across it), in the bone's own frame.
    Geometric, so it holds however curled the finger already is: a finger
    curls about (its base direction x the palm's normal), which turns its
    direction toward the palm's side. (A first try took the local axis that
    moved the tip out along the palm's normal: right for a straight finger,
    backwards for MetaHuman's, which rest curled; the solver then straightened
    fingers into the camcorder, 12 Dec 2026.)"""
    normal, _ = palm_normal(rig, side)
    m3 = rig.matrix_world.to_3x3()
    for finger in FINGERS + ("thumb",):
        base = joint_dir(rig, f"{finger}_01_{side}")
        n = (normal - base * normal.dot(base)).normalized()
        curl_world = m3 @ base.cross(n)
        spread_world = m3 @ n
        for j in JOINTS:
            name = f"{finger}_{j}_{side}"
            to_local = (rig.matrix_world @ rig.pose.bones[name].matrix).to_3x3().normalized().inverted()
            AXES[name] = ((to_local @ curl_world).normalized(), (to_local @ spread_world).normalized())


def relax_hand(rig: bpy.types.Object, side: str, amount: float = 1.0) -> None:
    for i, finger in enumerate(FINGERS):
        for joint, deg in (("01", 10 + 4 * i), ("02", 18 + 4 * i), ("03", 10)):
            name = f"{finger}_{joint}_{side}"
            local_turn(rig, name, AXES[name][0], deg * amount)
    local_turn(rig, f"thumb_02_{side}", AXES[f"thumb_02_{side}"][0], 8 * amount)


# --- The grip ----------------------------------------------------------------------

PALM_FIT: dict[str, Vector] = {}


def family(rig: bpy.types.Object, bones: set[str]) -> set[str]:
    """The bones and their MetaHuman helpers: a joint `middle_02_r` brings
    `middle_02_bulge_r`, `middle_02_half_r`, `middle_02_pip_r` ...; the hand
    brings the metacarpals and the palm's helpers. Skin those helpers move
    was left out of the clearance checks and ended up 3.4 mm inside the
    camcorder (12 Dec 2026)."""
    out = set(bones)
    names = [b.name for b in rig.data.bones]
    for bone in bones:
        stem, side = bone.rsplit("_", 1)
        out |= {n for n in names if n.endswith(f"_{side}") and n.startswith(stem + "_")}
        if stem == "hand":
            out |= {n for n in names if n.endswith(f"_{side}") and ("metacarpal" in n or "palm" in n.lower())}
    return out


def _dominated(objs: list[bpy.types.Object], bones: set[str], rig: bpy.types.Object) -> list[tuple[bpy.types.Object, np.ndarray]]:
    """Each object's vertices whose strongest bone is one of `bones` or
    their helpers (family)."""
    bones = family(rig, bones)
    every = arm_bones(rig) | {"upperarm_r"}
    out = []
    for obj in objs:
        weights = mh.bone_weights(obj, every)
        out.append((obj, np.array([i for i, w in enumerate(weights) if mh.dominant(w) in bones], dtype=int)))
    return out


def _skin_points(objs: list[tuple[bpy.types.Object, np.ndarray]], cam_world: Matrix) -> np.ndarray:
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


def fit_palm(rig: bpy.types.Object, skin: bpy.types.Object) -> None:
    dg = bpy.context.evaluated_depsgraph_get()
    ev = skin.evaluated_get(dg)
    me = ev.to_mesh()
    count = len(me.vertices)
    co = np.empty(count * 3)
    nor = np.empty(count * 3)
    me.vertices.foreach_get("co", co)
    me.vertices.foreach_get("normal", nor)
    ev.to_mesh_clear()
    idx = _dominated([skin], {"hand_r"}, rig)[0][1]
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
    pose = rig.pose.bones
    m = rig.matrix_world
    wrist = m @ pose["hand_r"].head
    knuckle = m @ pose["middle_01_r"].head
    index = m @ pose["index_01_r"].head
    pinky = m @ pose["pinky_01_r"].head
    along = (knuckle - wrist).normalized()
    across = (index - pinky).normalized()
    palm = across.cross(along).normalized()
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


def grip(rig: bpy.types.Object) -> None:
    """The solved turns (solve_grip) on the right hand."""
    for bone, q in GRIP_SOLVED.items():
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q.copy()
    bpy.context.view_layer.update()


def solve_grip(rig: bpy.types.Object, skin: list[bpy.types.Object], pose_fn) -> None:
    """pose_fn(rig): puts him in the pose that holds the camcorder (fingers
    straight). skin: the meshes his hand and sleeve are made of."""
    GRIP_SOLVED.clear()
    PALM_FIT.clear()
    pose_fn(rig)
    fit_palm(rig, skin[0])
    # The palm onto the side: his own skin only. A loose jacket cuff at the
    # wrist met the camcorder's back end first and held the palm 11 cm off
    # (12 Dec 2026); the sleeve is settled clear of the camcorder in the
    # first-person arm instead (settle_skin).
    hand_skin = skin[:1]
    palm = _dominated(hand_skin, {"hand_r", "lowerarm_r"}, rig)

    def nearest(points) -> float:
        return float(camcorder_distance(points).min()) if len(points) else 1.0

    for _ in range(6):
        gap = nearest(_skin_points(palm, camcorder_in_hand(rig)))
        if abs(gap - GRIP_GAP) < 0.0002:
            break
        GRIP_SIDE[0] += GRIP_GAP - gap
    print(f"  grip: palm {nearest(_skin_points(palm, camcorder_in_hand(rig))) * 1000:.1f} mm off, knuckle at x {GRIP_SIDE[0]:.4f}")
    cam = camcorder_in_hand(rig)

    def wrap(bone: str, distal: list[str], hi: float) -> float:
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        base = pb.rotation_quaternion.copy()
        verts = _dominated(hand_skin, set(distal), rig)
        axis = AXES[bone][0]

        def clear(deg: float) -> bool:
            pb.rotation_quaternion = base @ Quaternion(axis, math.radians(deg))
            bpy.context.view_layer.update()
            return nearest(_skin_points(verts, cam)) >= GRIP_GAP

        lo = -JOINT_OPEN_MAX
        if not clear(lo):
            # Opened right back it still meets the camcorder (the recast
            # hand's index tip, 13 Dec 2026): bent over the edge instead, the
            # least bend from its rest that clears.
            for deg in sorted(range(int(-JOINT_OPEN_MAX), int(hi) + 1, 3), key=abs):
                if clear(float(deg)):
                    return float(deg)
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
        pbs = [rig.pose.bones[b] for b in bones]
        for pb in pbs:
            pb.rotation_mode = "QUATERNION"
        bases = [pb.rotation_quaternion.copy() for pb in pbs]
        joints = [b.split("_")[1] for b in bones]
        verts = _dominated(hand_skin, set(bones), rig)

        def angles(c: float) -> list[float]:
            if c < 0.0:
                return [c, 0.0, 0.0]
            return [min(c * CURL_RATIO[j], FLEX_MAX[j]) for j in joints]

        def clear(c: float) -> bool:
            for b, pb, base, a in zip(bones, pbs, bases, angles(c)):
                pb.rotation_quaternion = base @ Quaternion(AXES[b][0], math.radians(a))
            bpy.context.view_layer.update()
            return nearest(_skin_points(verts, cam)) >= GRIP_GAP

        top = max(FLEX_MAX[j] / CURL_RATIO[j] for j in joints)
        lo, hi = 0.0, top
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
        bent = curl([f"{finger}_{j}_r" for j in JOINTS])
        print(f"  grip: {finger} bends {', '.join(f'{d:.0f}' for d in bent)} degrees")
    thumb = ["thumb_02_r", "thumb_03_r"]
    pb = rig.pose.bones["thumb_01_r"]
    pb.rotation_mode = "QUATERNION"
    base = pb.rotation_quaternion.copy()
    all_thumb = _dominated(hand_skin, {"thumb_01_r", "thumb_02_r", "thumb_03_r"}, rig)
    curl_ax, spread_ax = AXES["thumb_01_r"]

    def thumb_clear(s_deg: float, c_deg: float) -> bool:
        pb.rotation_quaternion = base @ Quaternion(spread_ax, math.radians(s_deg)) @ Quaternion(curl_ax, math.radians(c_deg))
        bpy.context.view_layer.update()
        return nearest(_skin_points(all_thumb, cam)) >= GRIP_GAP

    if not thumb_clear(0.0, 0.0):
        turns = sorted(((s, c) for s in range(-70, 75, 5) for c in range(-50, 55, 5)), key=lambda t: t[0] ** 2 + t[1] ** 2)
        found = next((t for t in turns if thumb_clear(float(t[0]), float(t[1]))), None)
        assert found is not None, "the thumb cannot be turned clear of the camcorder"
        thumb_clear(float(found[0]), float(found[1]))
        print(f"  grip: thumb turned {found[0]} (spread), {found[1]} (curl) degrees to clear the camcorder")
    bent = [wrap(b, thumb[i:], THUMB_FLEX_MAX[b.split("_")[1]]) for i, b in enumerate(thumb)]
    print(f"  grip: thumb bends {', '.join(f'{d:.0f}' for d in bent)} degrees")
    for bone in [f"{f}_{j}_r" for f in FINGERS + ("thumb",) for j in JOINTS]:
        p = rig.pose.bones[bone]
        p.rotation_mode = "QUATERNION"
        GRIP_SOLVED[bone] = p.rotation_quaternion.copy()
    everything = _dominated(hand_skin, arm_bones(rig), rig)
    worst = nearest(_skin_points(everything, cam))
    print(f"  grip: nearest skin to the camcorder {worst * 1000:.2f} mm")
    assert worst >= -GRIP_MAX_PENETRATION, f"the hand goes {-worst * 1000:.1f} mm into the camcorder"
    if len(skin) > 1:
        sleeve = nearest(_skin_points(_dominated(skin[1:], arm_bones(rig), rig), cam))
        print(f"  grip: nearest sleeve to the camcorder {sleeve * 1000:.2f} mm (settled in the first-person arm)")


# --- The first-person arm and its strap ------------------------------------------------

def first_person_arm(rig: bpy.types.Object, parts: list[tuple[bpy.types.Object, str]], cam_world: Matrix,
                     name: str) -> bpy.types.Object:
    """His right forearm and hand as posed, one static mesh in the
    camcorder's frame: from each (object, material), the vertices the
    forearm and hand bones move."""
    keep = []
    dg = bpy.context.evaluated_depsgraph_get()
    bones = arm_bones(rig)
    for obj, material in parts:
        weights = mh.bone_weights(obj, bones | {"upperarm_r"})
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=False, depsgraph=dg)
        assert len(mesh.vertices) == len(weights), f"{obj.name}: modifiers changed its vertex count"
        mesh.transform(obj.matrix_world)
        part = bpy.data.objects.new(f"Arm_{material}", mesh)
        bpy.context.scene.collection.objects.link(part)
        chosen = {i for i, w in enumerate(weights) if sum(v for b, v in w.items() if b in bones) >= 0.5}
        mh.keep_only(part, chosen)
        part.data.materials.clear()
        part.data.materials.append(bpy.data.materials.get(material) or bpy.data.materials.new(material))
        keep.append(part)
    keep = [o for o in keep if len(o.data.vertices)]
    bpy.ops.object.select_all(action="DESELECT")
    for o in keep:
        o.select_set(True)
    bpy.context.view_layer.objects.active = keep[0]
    bpy.ops.object.join()
    arm = keep[0]
    arm.name = arm.data.name = name
    # Anything the join left (an empty part) goes: the .blend may hold only
    # what the spec lists (validate_assets.py).
    for o in [o for o in bpy.data.objects if o.name.startswith("Arm_")]:
        bpy.data.objects.remove(o)
    arm.data.transform(cam_world.inverted())
    for poly in arm.data.polygons:
        poly.use_smooth = True
    for g in list(arm.vertex_groups):
        arm.vertex_groups.remove(g)
    return arm


def settle_skin(obj: bpy.types.Object, clearance: float) -> int:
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


def arm_strap(arm: bpy.types.Object, name: str) -> bpy.types.Object:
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
    strap = b.build(name, bpy.context.scene.collection)
    for poly in strap.data.polygons:
        poly.use_smooth = True
    print(f"  arm strap: {len(line)} points, out to x {xs.max():.4f} over his hand")
    return strap
