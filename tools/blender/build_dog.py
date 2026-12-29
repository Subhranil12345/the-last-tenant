"""Street dog: an Indian pariah dog (the "desi" street dog), modelled, rigged
and animated in Blender.

Owner, 3 Dec 2026: "we need 2-3 streetdogs playing around somewhere in the
streets and barking"; no realistic animated CC0 dog exists (the CC0 ones are
low-poly toys), so it is made here, like the vehicles ("make the dog on blender").

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup \
      --python tools/blender/build_dog.py [-- --preview <folder>]

Outputs:
  assets/models/animals/Dog_Street.glb     skinned mesh + armature + animations
  art_source/blender/animals/dog.blend
  (--preview: side-view renders of every animation into <folder>)

The dog. A lean, medium dog: 52 cm at the withers, about 1 m nose to rump,
deep chest and tucked belly, long legs, a wedge head with erect ears, and a
sickle tail carried up. Short fawn coat, darker along the back and on the
muzzle, cream on the chest, belly, inner legs, feet and the tail's tip.

How it is made:
  * body parts (torso, neck, head, legs, tail) are lofted from superellipse
    cross-sections along smooth spines (vehicle_parts.superellipse/loft), then
    fused into one closed skin by a voxel remesh, smoothed and reduced;
  * ears, eyes and nose are added after, placed on the skin by ray casts;
  * the coat is vertex colour (one fawn coat, its markings by where a vertex
    is and which way it faces), on library materials dog_coat / dog_eyes;
  * the rig: hips, spine, chest, neck, head, jaw, ears, four tail bones and
    three bones per leg; skin weights by distance to the bones (each leg only
    to its own bones);
  * legs are animated by IK (paw targets planted on the ground, lifted in
    arcs), so the feet don't slide; the exporter samples the result.

Animations (Godot loops the ones named "-loop"):
  Idle-loop   2 s   standing: breathing, looking about, a slow tail sway
  Walk-loop   20 frames, 4-beat walk, 0.825 m/s
  Trot-loop   15 frames, diagonal trot, 1.6 m/s
  Run-loop    12 frames, gallop, 3 m/s
  Sit-loop    2 s   sitting up, breathing, looking about
  Play-loop   1.2 s play bow: chest down, rump up, tail going
  Bark        0.7 s one bark: head thrust, jaw open, chest braced
  Pet         2 s   ears back, leaning into the strokes, tail wagging
  Howl        4 s   sitting, muzzle raised to the sky, jaw open, then down
Speeds are the ground speed the cycle's paws move at: the game moves the dog
at that speed, so nothing slides. (Godot: props/dog/street_dog.gd)

Axes: Blender Y forward (the dog faces +Y, Godot -Z), Z up, X across; ground
at Z 0; pivot between the four feet. Spec: tests/specs/animals_kit.json.
"""
import math
import pathlib
import random
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import kit_lib as kit  # noqa: E402
import vehicle_parts as parts  # noqa: E402

PIECE = "Dog_Street"
GLB = kit.ROOT / "assets" / "models" / "animals" / f"{PIECE}.glb"
BLEND = kit.ROOT / "art_source" / "blender" / "animals" / "dog.blend"
FPS = 30
TARGET_TRIS = 16000
rng = random.Random(2026)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


class Builder:
    """Minimal mesh builder for vehicle_parts.loft (bmesh + one material)."""

    def __init__(self) -> None:
        self.bm = bmesh.new()

    def _tag(self, faces, mat) -> None:
        pass


# --- Shape --------------------------------------------------------------------
# Spines: (x, y, z, half width, extent up, extent down). Rings stand square to
# the spine; "up" is the side away from world X turned through the spine.
TORSO = [(0, -0.42, 0.47, 0.035, 0.035, 0.04), (0, -0.37, 0.465, 0.082, 0.062, 0.088),
         (0, -0.29, 0.455, 0.097, 0.067, 0.108), (0, -0.17, 0.465, 0.085, 0.056, 0.08),
         (0, -0.05, 0.465, 0.095, 0.062, 0.135), (0, 0.07, 0.46, 0.102, 0.066, 0.185),
         (0, 0.17, 0.47, 0.102, 0.075, 0.175), (0, 0.25, 0.49, 0.078, 0.068, 0.125),
         (0, 0.29, 0.5, 0.042, 0.042, 0.058)]
NECK = [(0, 0.17, 0.49, 0.076, 0.06, 0.092), (0, 0.22, 0.54, 0.071, 0.072, 0.082),
        (0, 0.28, 0.615, 0.062, 0.068, 0.07), (0, 0.32, 0.655, 0.056, 0.06, 0.062)]
HEAD = [(0, 0.29, 0.675, 0.042, 0.042, 0.042), (0, 0.32, 0.684, 0.067, 0.058, 0.058),
        (0, 0.37, 0.684, 0.073, 0.062, 0.064), (0, 0.415, 0.668, 0.062, 0.051, 0.064),
        (0, 0.46, 0.645, 0.043, 0.037, 0.049), (0, 0.51, 0.628, 0.034, 0.029, 0.038),
        (0, 0.545, 0.62, 0.024, 0.023, 0.027), (0, 0.558, 0.62, 0.01, 0.01, 0.012)]
FRONT_LEG = [(0.078, 0.18, 0.46, 0.054, 0.074, 0.074), (0.078, 0.21, 0.36, 0.046, 0.056, 0.056),
             (0.074, 0.22, 0.29, 0.035, 0.041, 0.041), (0.071, 0.217, 0.2, 0.026, 0.028, 0.028),
             (0.069, 0.213, 0.09, 0.024, 0.024, 0.024), (0.069, 0.222, 0.045, 0.022, 0.024, 0.024),
             (0.069, 0.245, 0.02, 0.03, 0.034, 0.034), (0.069, 0.27, 0.014, 0.022, 0.016, 0.016)]
HIND_LEG = [(0.08, -0.26, 0.47, 0.063, 0.096, 0.096), (0.086, -0.22, 0.36, 0.059, 0.082, 0.082),
            (0.086, -0.19, 0.285, 0.036, 0.045, 0.045), (0.084, -0.235, 0.21, 0.03, 0.04, 0.04),
            (0.081, -0.3, 0.13, 0.022, 0.03, 0.03), (0.08, -0.298, 0.065, 0.02, 0.022, 0.022),
            (0.08, -0.285, 0.022, 0.029, 0.033, 0.033), (0.08, -0.26, 0.014, 0.021, 0.016, 0.016)]
TAIL = [(0, -0.38, 0.48, 0.03, 0.03, 0.03), (0, -0.43, 0.54, 0.028, 0.028, 0.028),
        (0, -0.465, 0.62, 0.025, 0.025, 0.025), (0, -0.465, 0.69, 0.021, 0.021, 0.021),
        (0, -0.435, 0.745, 0.017, 0.017, 0.017), (0, -0.39, 0.765, 0.011, 0.011, 0.011)]


def mirrored(spine):
    return [(-x, y, z, a, bp, bn) for x, y, z, a, bp, bn in spine]


def loft_spine(b: Builder, spine, steps: int = 4, count: int = 20) -> None:
    pts = parts.catmull(spine, steps)
    centres = [Vector(p[:3]) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        a_, b_pos, b_neg = p[3], p[4], p[5]
        t = (centres[min(i + 1, len(centres) - 1)] - centres[max(i - 1, 0)]).normalized()
        u = (X - t * X.dot(t)).normalized()
        v = t.cross(u).normalized()
        if v.dot(Z) < 0 and abs(t.dot(Z)) < 0.7:       # torso-like: +v is up
            v = -v
        if abs(t.dot(Z)) >= 0.7 and v.dot(Y) > 0:       # legs: +v is back
            v = -v
        rings.append(parts.superellipse(centres[i], u, v, max(a_, 0.004), max(b_pos, 0.004), max(b_neg, 0.004),
                                        n=2.0, count=count))
    parts.loft(b, rings, "dog_coat", caps=(True, True))


def body() -> bpy.types.Object:
    b = Builder()
    for spine in (TORSO, NECK, HEAD, TAIL, FRONT_LEG, mirrored(FRONT_LEG), HIND_LEG, mirrored(HIND_LEG)):
        loft_spine(b, spine)
    mesh = bpy.data.meshes.new("DogShell")
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    b.bm.to_mesh(mesh)
    b.bm.free()
    obj = bpy.data.objects.new("DogShell", mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.0045
    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.6
    smooth.iterations = 6
    blend = obj.modifiers.new("Blend", "LAPLACIANSMOOTH")      # soften where the parts meet, keep the volume
    blend.iterations = 8
    blend.lambda_factor = 0.8
    blend.use_volume_preserve = True
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    obj.data.calc_loop_triangles()
    dec = obj.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = min(1.0, TARGET_TRIS / max(len(obj.data.loop_triangles), 1))
    bpy.ops.object.modifier_apply(modifier=dec.name)
    relax = obj.modifiers.new("Relax", "SMOOTH")          # even out the decimated triangles
    relax.factor = 0.4
    relax.iterations = 2
    bpy.ops.object.modifier_apply(modifier=relax.name)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def surface_point(bvh: BVHTree, origin, direction):
    hit = bvh.ray_cast(Vector(origin), Vector(direction).normalized(), 1.0)
    if hit[0] is None:
        raise RuntimeError(f"no skin found from {origin} toward {direction}")
    return hit[0], hit[1]


def details(shell: bpy.types.Object) -> bpy.types.Object:
    """Ears, eyes and nose, on the skin."""
    bm_shell = bmesh.new()
    bm_shell.from_mesh(shell.data)
    bvh = BVHTree.FromBMesh(bm_shell)
    bm = bmesh.new()
    eye_faces, coat_faces = [], []
    for s in (1, -1):
        # Ear: an erect, slightly cupped triangle, thick at the base.
        base, normal = surface_point(bvh, (s * 0.04, 0.35, 0.95), (0, 0, -1))
        base = base - normal * 0.006
        tip = base + Vector((s * 0.026, -0.014, 0.088))
        rows = []
        for h in (0.0, 0.45, 0.8, 1.0):
            c = base.lerp(tip, h)
            w = 0.031 * (1.0 - h ** 1.3) + 0.002        # half-width, side to side: the opening faces forward
            th = 0.016 * (1.0 - h) + 0.002              # depth, front to back: a cupped cone
            rows.append([bm.verts.new(c + Vector((-w, 0, 0))), bm.verts.new(c + Vector((0, -th, 0))),
                         bm.verts.new(c + Vector((w, 0, 0))), bm.verts.new(c + Vector((0, -th * 0.35, 0)))])
        for lo, hi in zip(rows, rows[1:]):
            for k in range(4):
                coat_faces.append(bm.faces.new((lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k])))
        coat_faces.append(bm.faces.new(rows[0][::-1]))
        # Eye: a small dark dome set into the skin.
        at, normal = surface_point(bvh, (s * 0.2, 0.418, 0.684), (-s, -0.15, 0))
        centre = at - normal * 0.003
        sphere = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.0095)
        for v in sphere["verts"]:
            v.co = v.co * Vector((0.8, 1.0, 0.85)) + centre
        eye_faces += list({f for v in sphere["verts"] for f in v.link_faces})
    # Nose: a black, slightly flattened blob on the muzzle's tip.
    at, normal = surface_point(bvh, (0, 0.8, 0.622), (0, -1, 0))
    sphere = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.017)
    for v in sphere["verts"]:
        v.co = v.co * Vector((1.1, 0.75, 0.8)) + at - normal * 0.004 + Vector((0, 0, 0.002))
    eye_faces += list({f for v in sphere["verts"] for f in v.link_faces})
    bm_shell.free()
    mesh = bpy.data.meshes.new("DogDetails")
    mesh.materials.append(kit.material("dog_coat"))
    mesh.materials.append(kit.material("dog_eyes"))
    for f in coat_faces:
        f.material_index = 0
        f.smooth = True
    for f in eye_faces:
        f.material_index = 1
        f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("DogDetails", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def lin(c):
    return tuple(((x / 255.0 if x > 1 else x) ** 2.2) for x in c)


FAWN, SADDLE, CREAM, MASK = lin((0.72, 0.52, 0.32)), lin((0.5, 0.34, 0.2)), lin((0.88, 0.8, 0.66)), lin((0.24, 0.17, 0.11))


def coat_colours(obj: bpy.types.Object) -> None:
    """Fawn coat with a darker back and muzzle, cream underneath, on the feet and the tail tip."""
    mesh = obj.data
    attr = mesh.color_attributes.new("Coat", "FLOAT_COLOR", "CORNER")
    normals = [l.normal.copy() for l in mesh.loops] if hasattr(mesh.loops[0], "normal") else None
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            n = normals[li] if normals else poly.normal
            col = np.array(FAWN)
            noise = 0.92 + 0.16 * (math.sin(co.x * 41 + co.y * 23) * math.sin(co.y * 37 - co.z * 29) * 0.5 + 0.5)
            torso = -0.4 < co.y < 0.3 and co.z > 0.3
            if torso and n.z > 0.35:
                col = col + (np.array(SADDLE) - col) * min(1.0, (n.z - 0.35) / 0.4)
            under = (n.z < -0.25 and co.z < 0.45) or (abs(co.x) < 0.06 and co.y > 0.15 and co.z < 0.5 and n.y > 0.3)
            if under:
                col = col + (np.array(CREAM) - col) * 0.85
            if co.z < 0.07:                                         # socks
                col = col + (np.array(CREAM) - col) * min(1.0, (0.07 - co.z) / 0.035)
            if co.y > 0.45 and co.z > 0.57:                         # muzzle
                col = col + (np.array(MASK) - col) * min(1.0, (co.y - 0.45) / 0.07)
            if co.z > 0.72 and co.y < -0.38:                        # tail tip
                col = col + (np.array(CREAM) - col) * min(1.0, (co.z - 0.72) / 0.03)
            if co.z > 0.76 and abs(co.x) > 0.03 and co.y < 0.4:     # ear tips
                col = col + (np.array(MASK) - col) * 0.5
            attr.data[li].color = (*(col * noise), 1.0)
    mesh.color_attributes.active_color = attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index


# --- Rig ----------------------------------------------------------------------------
BONES = {   # name: (head, tail, parent, deform)
    "Root": ((0, 0, 0), (0, 0.15, 0), None, True),
    "Hips": ((0, -0.3, 0.465), (0, -0.12, 0.47), "Root", True),
    "Spine": ((0, -0.12, 0.47), (0, 0.06, 0.47), "Hips", True),
    "Chest": ((0, 0.06, 0.47), (0, 0.2, 0.49), "Spine", True),
    "Neck": ((0, 0.19, 0.52), (0, 0.31, 0.645), "Chest", True),
    "Head": ((0, 0.31, 0.67), (0, 0.46, 0.655), "Neck", True),
    "Jaw": ((0, 0.39, 0.625), (0, 0.55, 0.603), "Head", True),
    "Tail1": ((0, -0.38, 0.48), (0, -0.43, 0.54), "Hips", True),
    "Tail2": ((0, -0.43, 0.54), (0, -0.465, 0.62), "Tail1", True),
    "Tail3": ((0, -0.465, 0.62), (0, -0.465, 0.69), "Tail2", True),
    "Tail4": ((0, -0.465, 0.69), (0, -0.39, 0.765), "Tail3", True),
}
for side, s in (("L", 1), ("R", -1)):
    BONES.update({
        f"Ear.{side}": ((s * 0.038, 0.35, 0.715), (s * 0.06, 0.338, 0.79), "Head", True),
        f"UpperArm.{side}": ((s * 0.075, 0.18, 0.45), (s * 0.072, 0.22, 0.27), "Chest", True),
        f"Forearm.{side}": ((s * 0.072, 0.22, 0.27), (s * 0.068, 0.212, 0.085), f"UpperArm.{side}", True),
        f"Paw.{side}": ((s * 0.068, 0.212, 0.085), (s * 0.068, 0.262, 0.012), f"Forearm.{side}", True),
        f"Thigh.{side}": ((s * 0.08, -0.26, 0.46), (s * 0.085, -0.19, 0.28), "Hips", True),
        f"Shin.{side}": ((s * 0.085, -0.19, 0.28), (s * 0.08, -0.305, 0.125), f"Thigh.{side}", True),
        f"Foot.{side}": ((s * 0.08, -0.305, 0.125), (s * 0.08, -0.265, 0.012), f"Shin.{side}", True),
        # IK targets (at the wrist and the hock) and poles: not exported.
        f"IK_Front.{side}": ((s * 0.068, 0.212, 0.085), (s * 0.068, 0.262, 0.085), "Root", False),
        f"IK_Hind.{side}": ((s * 0.08, -0.305, 0.125), (s * 0.08, -0.255, 0.125), "Root", False),
        f"Pole_Front.{side}": ((s * 0.072, -0.1, 0.27), (s * 0.072, -0.08, 0.27), "Chest", False),
        f"Pole_Hind.{side}": ((s * 0.085, 0.15, 0.28), (s * 0.085, 0.17, 0.28), "Hips", False),
    })
LEGS = {"FL": ("Front", "L"), "FR": ("Front", "R"), "HL": ("Hind", "L"), "HR": ("Hind", "R")}


def armature() -> bpy.types.Object:
    data = bpy.data.armatures.new(f"{PIECE}_Rig")
    rig = bpy.data.objects.new(f"{PIECE}_Rig", data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = data.edit_bones
    for name, (head, tail, parent, deform) in BONES.items():
        b = eb.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        # The IK target carries the paw's rest orientation, not the shin's.
        if name.startswith("IK_"):
            paw = name.replace("IK_Front", "Paw").replace("IK_Hind", "Foot")
            b.tail = Vector(BONES[paw][1])
        d = (b.tail - b.head).normalized()
        side = X if abs(d.dot(X)) < 0.9 else Z
        b.align_roll(side.cross(d))         # local X = world X: rotation about X pitches the bone
        b.use_deform = deform
    for name, (_, _, parent, _) in BONES.items():
        if parent:
            eb[name].parent = eb[parent]
            eb[name].use_connect = False
    bpy.ops.object.mode_set(mode="POSE")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    for leg, (kind, side) in LEGS.items():
        lower = f"Forearm.{side}" if kind == "Front" else f"Shin.{side}"
        end = f"Paw.{side}" if kind == "Front" else f"Foot.{side}"
        ik = rig.pose.bones[lower].constraints.new("IK")
        ik.target, ik.subtarget = rig, f"IK_{kind}.{side}"
        ik.pole_target, ik.pole_subtarget = rig, f"Pole_{kind}.{side}"
        ik.chain_count = 2
        cr = rig.pose.bones[end].constraints.new("COPY_ROTATION")
        cr.target, cr.subtarget = rig, f"IK_{kind}.{side}"
        cr.mix_mode = "REPLACE"
        cr.target_space = cr.owner_space = "WORLD"
    bpy.ops.object.mode_set(mode="OBJECT")
    calibrate_poles(rig)
    return rig


def calibrate_poles(rig) -> None:
    """Pick each IK pole angle that keeps the rest pose where it is."""
    for leg, (kind, side) in LEGS.items():
        lower = f"Forearm.{side}" if kind == "Front" else f"Shin.{side}"
        ik = rig.pose.bones[lower].constraints[0]
        rest = rig.data.bones[lower].head_local.copy()
        best = None
        for deg in range(-180, 180, 5):
            ik.pole_angle = math.radians(deg)
            bpy.context.view_layer.update()
            err = (rig.pose.bones[lower].head - rest).length
            if best is None or err < best[0]:
                best = (err, deg)
        ik.pole_angle = math.radians(best[1])
        bpy.context.view_layer.update()
        print(f"  pole {lower}: {best[1]} deg, joint off by {best[0] * 1000:.1f} mm")


def seg_dist(p: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def skin(mesh_obj, rig) -> None:
    """Weights by distance to each deform bone; a leg's skin only follows that leg."""
    co = np.array([v.co[:] for v in mesh_obj.data.vertices])
    deform = [n for n, (_, _, _, d) in BONES.items() if d and n != "Root"]
    dist = np.stack([seg_dist(co, np.array(BONES[n][0]), np.array(BONES[n][1])) for n in deform], axis=1)
    for j, n in enumerate(deform):
        side = n.split(".")[-1] if "." in n else None
        if side == "L":
            dist[co[:, 0] < -0.012, j] = np.inf
        elif side == "R":
            dist[co[:, 0] > 0.012, j] = np.inf
        if n.startswith("Ear"):
            dist[co[:, 2] < 0.72, j] = np.inf
        if n == "Jaw":
            dist[(co[:, 1] < 0.4) | (co[:, 2] > 0.627 - (co[:, 1] - 0.39) * 0.14), j] = np.inf
        if n.startswith("Tail"):
            dist[co[:, 1] > -0.37, j] = np.inf
        if n in ("UpperArm.L", "UpperArm.R", "Thigh.L", "Thigh.R"):
            dist[co[:, 2] > 0.5, j] = np.inf
    # Ears, eyes, nose: rigid on the head (ears on their bones).
    w = 1.0 / (dist + 0.004) ** 4
    top = np.argsort(-w, axis=1)[:, :3]
    groups = {n: mesh_obj.vertex_groups.new(name=n) for n in deform}
    for i in range(len(co)):
        ws = w[i, top[i]]
        ws = ws / ws.sum()
        for j, wt in zip(top[i], ws):
            if wt > 0.01:
                groups[deform[j]].add([i], float(wt), "REPLACE")
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    mesh_obj.parent = rig


# --- Animation ---------------------------------------------------------------------
REST = {n: Vector(h) for n, (h, _, _, _) in BONES.items()}


def key(rig, frame, name, loc=None, rot=None):
    pb = rig.pose.bones[name]
    if loc is not None:
        pb.location = Vector(loc)
        pb.keyframe_insert("location", frame=frame)
    if rot is not None:
        pb.rotation_euler = (math.radians(rot[0]), math.radians(rot[1]), math.radians(rot[2]))
        pb.keyframe_insert("rotation_euler", frame=frame)


def target_loc(rig, name, world):
    """Pose location of a Root-parented target bone that puts its head at `world` (armature space)."""
    bone = rig.data.bones[name]
    return bone.matrix_local.to_3x3().inverted() @ (Vector(world) - bone.head_local)


def all_fcurves(act):
    """F-curves of an action (Blender 4.4+ keeps them in layers/strips/channelbags)."""
    if hasattr(act, "fcurves") and len(act.fcurves):
        return list(act.fcurves)
    curves = []
    for layer in getattr(act, "layers", []):
        for strip in layer.strips:
            for bag in getattr(strip, "channelbags", []):
                curves += list(bag.fcurves)
    return curves


def new_action(rig, name):
    act = bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
    return act


def finish_action(rig, act, frames):
    keyed = {fc.data_path for fc in all_fcurves(act)}
    for pb in rig.pose.bones:
        for prop, rest in (("location", (0, 0, 0)), ("rotation_euler", (0, 0, 0))):
            if f'pose.bones["{pb.name}"].{prop}' not in keyed:
                setattr(pb, prop, rest)
                pb.keyframe_insert(prop, frame=0)
    act.use_frame_range = True
    act.frame_start, act.frame_end = 0, frames
    track = rig.animation_data.nla_tracks.new()
    track.name = act.name
    track.strips.new(act.name, 0, act)
    track.mute = True
    rig.animation_data.action = None


def legs_cycle(rig, frames, stride, lift, duty, offsets, body, extra=None):
    """A gait: each paw's target slides back on the ground (stance) and swings
    forward in an arc; `body(f, phase)` keys the rest."""
    for f in range(frames + 1):
        ph = f / frames
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            p = (ph + offsets[leg]) % 1.0
            if p < duty:
                s = p / duty
                dy, dz, flex = stride * (0.5 - s), 0.0, 0.0
            else:
                s = (p - duty) / (1.0 - duty)
                e = s * s * (3 - 2 * s)
                dy, dz = stride * (-0.5 + e), lift * math.sin(math.pi * s)
                flex = math.sin(math.pi * s)
            rest = REST[name]
            front = kind == "Front"
            upper = ("UpperArm." if front else "Thigh.") + side
            # Centre each stride on its own shoulder/hip. The scapula travels
            # with the stride so the elbow does not straighten and snap back.
            offset = REST[upper].y - rest.y - (0.0 if front else 0.025)
            slide = dy * (0.32 if front else 0.14)
            key(rig, f, upper, loc=target_loc(rig, upper, REST[upper] + Y * slide))
            key(rig, f, name, loc=target_loc(rig, name, rest + Vector((0, dy + offset, dz))),
                rot=(-25 * flex if front else -14 * flex, 0, 0))
        body(f, ph)
        if extra:
            extra(f, ph)


# The sit, for this dog's build (dog_source.SIT replaces it for the downloaded
# model): IK target offsets from rest (m) and rotations (deg).
SIT = {"front": (0, -0.02, 0), "hind": (0, 0.11, -0.095), "hind_rot": {"L": 64, "R": 64},
       "hips_loc": (0, 0, -0.19), "hips_rot": 24, "spine": 2, "chest": -4, "neck": -16, "head": 10,
       "tail_lift": -60}


def level_toes(rig, frame) -> None:
    """Toe bones (where the rig has them) keyed to keep each paw as it stands
    at rest, however the foot above it is turned: a sitting dog's paws lie
    flat while its hocks are on the ground."""
    for side in ("L", "R"):
        name = f"Toe.{side}"
        if name not in rig.pose.bones:
            return
        rig.pose.bones[name].rotation_euler = (0, 0, 0)
        bpy.context.view_layer.update()
        foot = rig.pose.bones[f"Foot.{side}"]
        rest = rig.data.bones[f"Foot.{side}"]
        d0, d1 = rest.tail_local - rest.head_local, foot.tail - foot.head
        pitch = math.atan2(d1.z, d1.y) - math.atan2(d0.z, d0.y)
        key(rig, frame, name, rot=(-math.degrees(pitch), 0, 0))


def animate(rig) -> dict:
    speeds = {}
    sin, cos, tau = math.sin, math.cos, math.tau

    def tail_wag(f, ph, amp, rate, lift=0.0):
        if "Toe.L" in BONES:  # Shiba curl rests over the back, clear of the spine.
            amp *= 0.38
            lift *= 0.12
        for i, n in enumerate(("Tail1", "Tail2", "Tail3", "Tail4")):
            key(rig, f, n, rot=(lift * (1 if i == 0 else 0.3), 0, amp * sin(tau * rate * ph - i * 0.6)))

    # A planted paw has to stay within both bones' reach through the entire stance.
    act = new_action(rig, "Walk-loop")
    frames, stride, duty = 20, 0.33, 0.6

    def walk_body(f, ph):
        key(rig, f, "Hips", loc=(0, 0, -0.025 + 0.006 * cos(2 * tau * ph)), rot=(0, 0, 2 * sin(tau * ph)))
        key(rig, f, "Chest", rot=(0, 0, -3 * sin(tau * ph)))
        key(rig, f, "Neck", rot=(-4 + 3 * sin(2 * tau * ph + 1), 0, 0))
        key(rig, f, "Head", rot=(-2 * sin(2 * tau * ph + 1), 0, 0))
        tail_wag(f, ph, 10, 1)
    legs_cycle(rig, frames, stride, 0.045, duty, {"HL": 0.0, "FL": 0.25, "HR": 0.5, "FR": 0.75}, walk_body)
    finish_action(rig, act, frames)
    speeds["Walk-loop"] = stride / (duty * frames / FPS)

    # Trot: diagonal pairs, 0.5 s.
    act = new_action(rig, "Trot-loop")
    frames, stride, duty = 15, 0.36, 0.45

    def trot_body(f, ph):
        key(rig, f, "Hips", loc=(0, 0, -0.034 + 0.012 * cos(2 * tau * ph)))
        key(rig, f, "Neck", rot=(-10 + 3 * sin(2 * tau * ph), 0, 0))
        key(rig, f, "Head", rot=(5, 0, 0))
        tail_wag(f, ph, 8, 2, lift=-10)
    legs_cycle(rig, frames, stride, 0.08, duty, {"FL": 0.0, "HR": 0.0, "FR": 0.5, "HL": 0.5}, trot_body)
    finish_action(rig, act, frames)
    speeds["Trot-loop"] = stride / (duty * frames / FPS)

    # Run (gallop): 0.4 s.
    act = new_action(rig, "Run-loop")
    frames, stride, duty = 12, 0.36, 0.3

    def run_body(f, ph):
        key(rig, f, "Hips", loc=(0, 0, -0.048 + 0.018 * sin(tau * ph)), rot=(-4 * sin(tau * ph + 0.5), 0, 0))
        key(rig, f, "Spine", rot=(7 * sin(tau * ph + 0.5), 0, 0))
        key(rig, f, "Chest", rot=(-4 * sin(tau * ph + 1.2), 0, 0))
        key(rig, f, "Neck", rot=(-18 + 6 * sin(tau * ph), 0, 0))
        key(rig, f, "Head", rot=(10, 0, 0))
        key(rig, f, "Ear.L", rot=(-25, 0, 0))
        key(rig, f, "Ear.R", rot=(-25, 0, 0))
        tail_wag(f, ph, 6, 1, lift=-25)
    legs_cycle(rig, frames, stride, 0.1, duty, {"HL": 0.0, "HR": 0.08, "FL": 0.45, "FR": 0.55}, run_body)
    finish_action(rig, act, frames)
    speeds["Run-loop"] = stride / (duty * frames / FPS)

    # Idle: 2 s, feet planted.
    act = new_action(rig, "Idle-loop")
    frames = 60
    for f in range(frames + 1):
        ph = f / frames
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            key(rig, f, name, loc=target_loc(rig, name, REST[name]), rot=(0, 0, 0))
        key(rig, f, "Chest", loc=(0, 0, 0.004 * sin(2 * tau * ph)))
        key(rig, f, "Neck", rot=(2 * sin(tau * ph), 0, 12 * sin(tau * ph + 0.4)))
        key(rig, f, "Head", rot=(3 * sin(tau * ph * 2), 0, 8 * sin(tau * ph + 0.9)))
        twitch = 15 * max(0.0, sin(tau * ph * 3 + 2)) ** 8
        key(rig, f, "Ear.L", rot=(-twitch, 0, 0))
        key(rig, f, "Ear.R", rot=(0, 0, 0))
        tail_wag(f, ph, 6, 1)
    finish_action(rig, act, frames)

    # Sit: hips down and tipped up, hind legs folded (hocks flat), 2 s.
    act = new_action(rig, "Sit-loop")
    frames = 60
    for f in range(frames + 1):
        ph = f / frames
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            if kind == "Front":
                key(rig, f, name, loc=target_loc(rig, name, REST[name] + Vector(SIT["front"])), rot=(0, 0, 0))
            else:
                key(rig, f, name, loc=target_loc(rig, name, REST[name] + Vector(SIT["hind"])), rot=(SIT["hind_rot"][side], 0, 0))
        key(rig, f, "Hips", loc=SIT["hips_loc"], rot=(SIT["hips_rot"], 0, 0))
        key(rig, f, "Spine", rot=(SIT["spine"], 0, 0))
        key(rig, f, "Chest", loc=(0, 0, 0.004 * sin(2 * tau * ph)), rot=(SIT["chest"], 0, 0))
        key(rig, f, "Neck", rot=(SIT["neck"], 0, 14 * sin(tau * ph + 0.4)))
        key(rig, f, "Head", rot=(SIT["head"], 0, 6 * sin(tau * ph + 1.0)))
        tail_wag(f, ph, 5, 1, lift=SIT["tail_lift"])
        level_toes(rig, f)
    finish_action(rig, act, frames)

    # Howl: sitting, the muzzle lifted to the sky, jaw a little open, ears
    # back, the chest heaving with it, a faint tremble; then the head comes
    # down. 4 s, played once (owner, 4 Dec 2026: "we can add dog howling
    # sounds too with the dogs"; assets/audio/animals/dog_howl_*.wav).
    act = new_action(rig, "Howl")
    frames = 120
    for f in range(frames + 1):
        t = f / FPS
        up = min(1.0, t / 0.5) if t < 3.3 else max(0.0, 1.0 - (t - 3.3) / 0.7)
        up = up * up * (3 - 2 * up)
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            if kind == "Front":
                key(rig, f, name, loc=target_loc(rig, name, REST[name] + Vector(SIT["front"])), rot=(0, 0, 0))
            else:
                key(rig, f, name, loc=target_loc(rig, name, REST[name] + Vector(SIT["hind"])), rot=(SIT["hind_rot"][side], 0, 0))
        key(rig, f, "Hips", loc=SIT["hips_loc"], rot=(SIT["hips_rot"], 0, 0))
        key(rig, f, "Spine", rot=(SIT["spine"], 0, 0))
        key(rig, f, "Chest", loc=(0, 0, 0.006 * up * sin(tau * t / 1.6)), rot=(SIT["chest"] + 5 * up, 0, 0))
        key(rig, f, "Neck", rot=(SIT["neck"] + 38 * up, 0, 0))
        key(rig, f, "Head", rot=(SIT["head"] + 24 * up + 1.2 * up * sin(tau * 5.6 * t), 0, 0))
        key(rig, f, "Jaw", rot=(-9 * up, 0, 0))
        key(rig, f, "Ear.L", rot=(-22 * up, 0, 0))
        key(rig, f, "Ear.R", rot=(-22 * up, 0, 0))
        tail_wag(f, t, 0, 1, lift=SIT["tail_lift"])
        level_toes(rig, f)
    finish_action(rig, act, frames)

    # Play bow: chest down on the forearms, rump up, tail going; 1.2 s.
    act = new_action(rig, "Play-loop")
    frames = 36
    for f in range(frames + 1):
        ph = f / frames
        bob = sin(2 * tau * ph)
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            if kind == "Front":
                key(rig, f, name, loc=target_loc(rig, name, REST[name] + Y * 0.13), rot=(0, 0, 0))
            else:
                key(rig, f, name, loc=target_loc(rig, name, REST[name]), rot=(0, 0, 0))
        key(rig, f, "Hips", rot=(-16 - 2 * bob, 0, 0))
        key(rig, f, "Spine", rot=(-4, 0, 0))
        key(rig, f, "Neck", rot=(30 + 4 * bob, 0, 8 * sin(tau * ph)))
        key(rig, f, "Head", rot=(-6, 0, 0))
        tail_wag(f, ph, 30, 4, lift=-20)
    finish_action(rig, act, frames)

    act = new_action(rig, "Pet")
    frames = 60
    for f in range(frames + 1):
        ph = f / frames
        ease = sin(math.pi * ph)
        rub = sin(tau * ph * 2) * ease
        key(rig, f, "Neck", rot=(8 * ease, 0, 6 * rub))
        key(rig, f, "Head", rot=((10 + 5 * cos(tau * ph * 2)) * ease, 12 * rub, 0))
        for side in ("L", "R"):
            key(rig, f, f"Ear.{side}", rot=(-24 * ease, 0, 0))
        tail_wag(f, ph, 18 * ease, 4, lift=-30 * ease)
    finish_action(rig, act, frames)

    # Bark: one bark, 0.7 s.
    act = new_action(rig, "Bark")
    frames = 21
    for f in range(frames + 1):
        t = f / FPS
        thrust = math.exp(-((t - 0.16) / 0.07) ** 2)
        for leg, (kind, side) in LEGS.items():
            name = f"IK_{kind}.{side}"
            key(rig, f, name, loc=target_loc(rig, name, REST[name]), rot=(0, 0, 0))
        key(rig, f, "Chest", loc=(0, -0.01 * thrust, -0.012 * thrust))
        key(rig, f, "Neck", rot=(-6 - 10 * thrust, 0, 0))
        key(rig, f, "Head", rot=(8 * thrust, 0, 0))
        key(rig, f, "Jaw", rot=(-16 * thrust, 0, 0))
        key(rig, f, "Ear.L", rot=(-10 * thrust, 0, 0))
        key(rig, f, "Ear.R", rot=(-10 * thrust, 0, 0))
        tail_wag(f, t, 0, 1, lift=-15)
    finish_action(rig, act, frames)
    return speeds


def preview(rig, folder: pathlib.Path) -> None:
    """Side and three-quarter renders of each animation's frames (contact sheets for review)."""
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x, scene.render.resolution_y = 480, 360
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("PreviewSky")
    scene.world = world
    try:
        world.use_nodes = True
    except AttributeError:
        pass
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs["Strength"].default_value = 0.8
    sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)
    floor = bpy.data.meshes.new("PreviewFloor")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=2.0)
    bm.to_mesh(floor)
    bm.free()
    floor_obj = bpy.data.objects.new("PreviewFloor", floor)
    scene.collection.objects.link(floor_obj)
    cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 50
    folder.mkdir(parents=True, exist_ok=True)
    # Preview only: the coat material shows the vertex colours (Godot's library
    # material does the same; this one is just Blender's stand-in).
    coat = bpy.data.materials.get("dog_coat")
    if coat and coat.node_tree:
        nodes = coat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Coat"
        coat.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.8
    views = {"side": ((2.2, 0.05, 0.45), (0, 0.05, 0.38)), "front": ((1.3, 1.6, 0.6), (0, 0.05, 0.38))}
    only = None                                   # -- --preview-actions Howl,Sit-loop: just those
    if "--preview-actions" in sys.argv:
        only = set(sys.argv[sys.argv.index("--preview-actions") + 1].split(","))
    for track in rig.animation_data.nla_tracks:
        act = track.strips[0].action
        if only and act.name not in only:
            continue
        rig.animation_data.action = act
        frames = int(act.frame_end)
        for k, f in enumerate(np.linspace(0, frames, 4, endpoint=False).astype(int) if frames > 4 else [0]):
            scene.frame_set(int(f))
            for view, (loc, look) in views.items():
                cam.location = loc
                cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
                scene.render.filepath = str(folder / f"{act.name}_{view}_{k}.png")
                bpy.ops.render.render(write_still=True)
        rig.animation_data.action = None
    for o in (sun, floor_obj, cam):
        bpy.data.objects.remove(o)


SOURCE_TEXTURES = kit.ROOT / "assets" / "textures" / "animals"
SOURCE_MATERIAL = "dog_street_coat"


def from_source(path: pathlib.Path) -> bpy.types.Object:
    """The dog made from a downloaded model (tools/blender/dog_source.py): the
    rig's joints moved onto it, a low-poly copy with its colour and detail baked."""
    import dog_source
    hi = dog_source.load(path)
    dog_source.fit_bones(BONES, hi)
    REST.update({n: Vector(h) for n, (h, _, _, _) in BONES.items()})
    SIT.update(dog_source.SIT)
    mesh_obj = dog_source.low_poly(hi, TARGET_TRIS, 2048, SOURCE_TEXTURES / "dog_street_albedo.png",
                                   SOURCE_TEXTURES / "dog_street_normal.png", SOURCE_MATERIAL)
    bpy.data.objects.remove(hi, do_unlink=True)
    mesh_obj.name = mesh_obj.data.name = f"{PIECE}_Detail"
    return mesh_obj


def main() -> None:
    kit.reset_scene()
    bpy.context.scene.render.fps = FPS
    bpy.context.scene.render.fps_base = 1.0
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--source" in args:
        mesh_obj = from_source(pathlib.Path(args[args.index("--source") + 1]))
        rig = armature()
        import dog_source
        dog_source.auto_skin(mesh_obj, rig)
        finish(mesh_obj, rig, args, vertex_colours=False)
        return
    shell = body()
    coat_colours(shell)
    det = details(shell)
    coat_colours(det)
    # One mesh: the skin and its details.
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    det.select_set(True)
    bpy.context.view_layer.objects.active = shell
    if not shell.data.materials:
        shell.data.materials.append(kit.material("dog_coat"))
    bpy.ops.object.join()
    mesh_obj = shell
    mesh_obj.name = mesh_obj.data.name = f"{PIECE}_Detail"
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-10], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    kit._box_project_uvs(bm)        # metres (the coat's fur normal map is triplanar; tangents need UVs)
    bm.to_mesh(mesh_obj.data)
    bm.free()
    rig = armature()
    skin(mesh_obj, rig)
    finish(mesh_obj, rig, args, vertex_colours=True)


def finish(mesh_obj, rig, args, vertex_colours: bool) -> None:
    """Animates, previews if asked, exports the GLB and saves the .blend."""
    speeds = animate(rig)
    for name, v in speeds.items():
        print(f"  {name}: {v:.2f} m/s")
    if "--preview" in args:
        folder = pathlib.Path(args[args.index("--preview") + 1])
        preview(rig, folder if folder.is_absolute() else kit.ROOT / folder)     # not the drive root
    mesh_obj.data.calc_loop_triangles()
    vs = [v.co for v in mesh_obj.data.vertices]
    print(f"  {mesh_obj.name}: {len(mesh_obj.data.loop_triangles)} tris, "
          f"x {min(v.x for v in vs):.3f}..{max(v.x for v in vs):.3f}, y {min(v.y for v in vs):.3f}..{max(v.y for v in vs):.3f}, "
          f"z {min(v.z for v in vs):.3f}..{max(v.z for v in vs):.3f}")
    kit.export_glb([rig, mesh_obj], GLB, export_vertex_color="ACTIVE" if vertex_colours else "NONE",
                   export_def_bones=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                   export_frame_step=1)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("DOG DONE")


if __name__ == "__main__":
    main()
