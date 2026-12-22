"""The street dog made from a downloaded model instead of lofted by hand.

Owner, 4 Dec 2026: "i downloaded two dogs check them out we can use them
instead". The source is `dog-light.glb`, a realistic tan dog with a black
saddle. It is a static mesh with one 1024 px texture and no rig. It comes from
Meshy's community library, and its licence is CC0 (confirmed by the owner,
4 Dec 2026). The file is in art_source/incoming/dogs/ (git-ignored).

build_dog.py uses this module with `-- --source <glb>`:

  load(path)
      Welds the model into one skin. Turns it to face +Y (it stands 22 deg off
      its axes) and turns its head straight (it looks to its right). Scales it
      to WITHERS m at the shoulders and centres it between its feet on Z 0.
  fit_bones(bones)
      Moves build_dog.BONES's joints onto this dog (JOINTS, measured on it).
  low_poly(hi, tris, size)
      A copy cut down to about `tris` triangles, with its own UVs. The coat
      colour and the fine detail (a normal map) are baked onto it from the
      original.
  auto_skin(mesh, rig)
      Weights by Blender's bone heat. Root takes none.
"""
import math
import pathlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

WITHERS = 0.53          # m at the top of the shoulders: the hand-made dog's 0.52, near enough
WELD = 3e-4             # the glTF's vertices are split along UV seams


def _mesh_co(obj: bpy.types.Object) -> np.ndarray:
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def _set_co(obj: bpy.types.Object, co: np.ndarray) -> None:
    obj.data.vertices.foreach_set("co", co.reshape(-1))
    obj.data.update()


def _main_axis(points: np.ndarray) -> np.ndarray:
    """The longest direction of `points` on the ground plane."""
    c = points[:, :2] - points[:, :2].mean(0)
    w, v = np.linalg.eigh(c.T @ c)
    return v[:, int(np.argmax(w))]


def _paws(co: np.ndarray) -> dict[str, np.ndarray]:
    """Centre of each paw's sole (the lowest 2.5 cm per quarter, around the middle)."""
    low = co[co[:, 2] < co[:, 2].min() + 0.025]
    mx, my = np.median(low[:, 0]), np.median(low[:, 1])
    quarters = {"FL": (low[:, 0] > mx) & (low[:, 1] > my), "FR": (low[:, 0] <= mx) & (low[:, 1] > my),
                "HL": (low[:, 0] > mx) & (low[:, 1] <= my), "HR": (low[:, 0] <= mx) & (low[:, 1] <= my)}
    return {k: low[m].mean(0) for k, m in quarters.items()}


def load(path: pathlib.Path) -> bpy.types.Object:
    """The source model as one welded skin, facing +Y, head straight, WITHERS tall, feet at Z 0."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    dog = next(o for o in new if o.type == "MESH")
    dog.data.transform(dog.matrix_world)
    dog.parent = None
    dog.matrix_world = Matrix.Identity(4)
    for o in new:
        if o is not dog:
            bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new()
    bm.from_mesh(dog.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=WELD)
    bm.to_mesh(dog.data)
    bm.free()

    # Face +Y: the trunk's long axis (the middle half of the body between the
    # elbows and the withers), the head at the end that stands higher.
    co = _mesh_co(dog)
    z0 = co[:, 2].min()
    band = co[(co[:, 2] > z0 + 0.28) & (co[:, 2] < z0 + 0.6)]
    axis = _main_axis(band)
    for _ in range(3):
        t = (band[:, :2] - band[:, :2].mean(0)) @ axis
        lo, hi = np.percentile(t, [25, 75])
        axis = _main_axis(band[(t > lo) & (t < hi)])
    t = (co[:, :2] - co[:, :2].mean(0)) @ axis
    if co[t > np.percentile(t, 90), 2].mean() < co[t < np.percentile(t, 10), 2].mean():
        axis = -axis
    turn = math.atan2(axis[0], axis[1])                  # from +Y toward +X
    co = co @ np.array(Matrix.Rotation(turn, 3, "Z")).T
    print(f"  source: turned {math.degrees(turn):+.1f} deg to face +Y")

    # Centre between the paws, feet on the ground.
    paws = _paws(co)
    front = (paws["FL"] + paws["FR"]) / 2
    hind = (paws["HL"] + paws["HR"]) / 2
    co -= np.array([(front[0] + hind[0]) / 2, (front[1] + hind[1]) / 2, co[:, 2].min()])

    # Head straight: it looks off to one side. Measure the skull-to-nose
    # direction and turn the head back about the base of the neck, the neck
    # twisting smoothly between the shoulders and the head.
    nose = co[int(np.argmax(co[:, 1]))]
    skull = co[(co[:, 1] > nose[1] - 0.2) & (co[:, 1] < nose[1] - 0.14) & (co[:, 2] > nose[2] - 0.04)].mean(0)
    yaw = math.atan2(nose[0] - skull[0], nose[1] - skull[1])
    neck = np.array([0.0, front[1] - (front[1] + hind[1]) / 2 - 0.05])   # above the front paws, a little back
    w = np.clip((co[:, 1] - neck[1]) / max(skull[1] - neck[1], 0.05), 0.0, 1.0)
    w = w * w * (3 - 2 * w)
    a = -yaw * w
    dx, dy = co[:, 0] - neck[0], co[:, 1] - neck[1]
    co[:, 0] = neck[0] + dx * np.cos(a) + dy * np.sin(a)
    co[:, 1] = neck[1] - dx * np.sin(a) + dy * np.cos(a)
    print(f"  source: head turned {math.degrees(-yaw):+.1f} deg straight")

    # Height: the withers are the top of the back a hand behind the front paws
    # (further forward the neck rises).
    withers = co[np.abs(co[:, 1] - (front[1] - (front[1] + hind[1]) / 2 - 0.1)) < 0.02, 2].max()
    s = WITHERS / withers
    co *= s
    print(f"  source: withers {withers:.3f} m, scaled x{s:.3f}")
    _set_co(dog, co)
    dog.name = dog.data.name = "DogSource"
    return dog


# --- Rig fit --------------------------------------------------------------------
# Joints measured on this dog after load() (ortho side and front views on a
# 5 cm grid): (y, z), and x for the bones on the middle line. The legs' x, and
# the y of the lower joints, come from the mesh itself (_leg_centre).
JOINTS = {
    "hips": ((-0.29, 0.42), (-0.12, 0.43)),
    "spine": ((-0.12, 0.43), (0.06, 0.435)),
    "chest": ((0.06, 0.435), (0.2, 0.455)),
    "neck": ((0.19, 0.47), (0.3, 0.6)),
    "head": ((0.3, 0.625), (0.45, 0.6)),
    "jaw": ((0.36, 0.565), (0.465, 0.54)),
    "tail": ((-0.285, 0.435), (-0.32, 0.36), (-0.345, 0.29), (-0.39, 0.245), (-0.47, 0.235)),
    "ear": ((0.055, 0.295, 0.665), (0.095, 0.335, 0.605)),       # x, y, z (drop ears)
    # Front leg: shoulder (x, y, z), elbow, wrist, toe. Hind leg: hip, knee, hock, toe.
    "front": ((0.07, 0.215, 0.43), (0.165, 0.27), (0.185, 0.08), (0.235, 0.012)),
    "hind": ((0.08, -0.25, 0.42), (-0.205, 0.265), (-0.305, 0.16), (-0.245, 0.012)),
    # Where the hind paw bends from the foot above it (a Toe bone from here to the
    # toe keeps the paw flat while the hock lies on the ground in the sit).
    "hind_paw": (-0.285, 0.035),
}
# The sit for this dog (replaces build_dog.SIT): its hips sit lower than the
# hand-made dog's and its tail hangs, so the pelvis drops further and tips up
# more (rump on the ground, shoulders where they stand), the hocks lie on the
# ground, the front paws step back under the shoulders, the head comes level.
# World-space pitch at each hock: the two sole meshes are not symmetric.
SIT = {"front": (0, -0.06, 0), "hind": (0, 0.10, -0.115), "hind_rot": {"L": 76.4, "R": 73.4},
       "hips_loc": (0, 0.04, -0.33), "hips_rot": 40, "spine": 0, "chest": -4, "neck": -28, "head": 2,
       "tail_lift": -60}
MOUTH_Z = 0.553          # the lips meet here; below it, in front of the hinge, is the lower jaw
JAW_FROM_Y = 0.37
TAIL_FROM_Y = -0.27


def _leg_centre(co: np.ndarray, side: int, front: bool, z: float) -> np.ndarray:
    """Middle of one leg's cross-section at height `z`."""
    m = (np.sign(co[:, 0]) == side) & (np.abs(co[:, 2] - z) < 0.015)
    m &= (co[:, 1] > 0.05) if front else (co[:, 1] < -0.1)
    return co[m].mean(0)


def fit_bones(bones: dict, dog: bpy.types.Object) -> None:
    """Rewrites `bones` (build_dog.BONES: name -> (head, tail, parent, deform)) for this dog."""
    co = _mesh_co(dog)

    def put(name, head, tail):
        _, _, parent, deform = bones[name]
        bones[name] = (tuple(float(v) for v in head), tuple(float(v) for v in tail), parent, deform)

    for name, key in (("Hips", "hips"), ("Spine", "spine"), ("Chest", "chest"), ("Neck", "neck"),
                      ("Head", "head"), ("Jaw", "jaw")):
        (y0, z0), (y1, z1) = JOINTS[key]
        put(name, (0, y0, z0), (0, y1, z1))
    tail = JOINTS["tail"]
    for i in range(4):
        put(f"Tail{i + 1}", (0, *tail[i]), (0, *tail[i + 1]))
    for side, s in (("L", 1), ("R", -1)):
        (ex, ey, ez), (tx, ty, tz) = JOINTS["ear"]
        put(f"Ear.{side}", (s * ex, ey, ez), (s * tx, ty, tz))
        for kind, upper, middle, lower in (("front", "UpperArm", "Forearm", "Paw"), ("hind", "Thigh", "Shin", "Foot")):
            (x0, y0, z0), (y1, z1), (y2, z2), (y3, z3) = JOINTS[kind]
            front = kind == "front"
            knee = _leg_centre(co, s, front, 0.22)
            low = _leg_centre(co, s, front, z2)
            paw = co[(np.sign(co[:, 0]) == s) & (co[:, 2] < 0.02) & ((co[:, 1] > 0) if front else (co[:, 1] < 0))]
            shift = low[1] - y2                          # this leg stands a little ahead or behind
            joint = (low[0], y2 + shift * 0.5, z2)
            toe = (paw[:, 0].mean(), y3 + shift, z3)
            put(f"{upper}.{side}", (s * x0, y0, z0), (knee[0], y1, z1))
            put(f"{middle}.{side}", (knee[0], y1, z1), joint)
            if front:
                put(f"{lower}.{side}", joint, toe)
            else:
                yp, zp = JOINTS["hind_paw"]
                bend = (toe[0], yp + shift, zp)
                put(f"{lower}.{side}", joint, bend)
                bones[f"Toe.{side}"] = (bend, toe, f"{lower}.{side}", True)
            ik, pole = ("IK_Front", "Pole_Front") if front else ("IK_Hind", "Pole_Hind")
            put(f"{ik}.{side}", joint, (joint[0], joint[1] + 0.05, joint[2]))
            ph, pt = bones[f"{pole}.{side}"][:2]
            put(f"{pole}.{side}", (knee[0], ph[1], ph[2]), (knee[0], pt[1], pt[2]))


# --- Low-poly copy and bake --------------------------------------------------------
def low_poly(hi: bpy.types.Object, tris: int, size: int, albedo: pathlib.Path, normal: pathlib.Path,
             material: str) -> bpy.types.Object:
    """A copy of `hi` cut to about `tris` triangles, unwrapped afresh, with the
    colour and a tangent-space normal map baked from `hi` (Cycles)."""
    scene = bpy.context.scene
    lo = hi.copy()
    lo.data = hi.data.copy()
    scene.collection.objects.link(lo)
    hi.data.calc_loop_triangles()
    dec = lo.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = tris / len(hi.data.loop_triangles)
    dec.use_collapse_triangulate = True
    bpy.ops.object.select_all(action="DESELECT")
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    bpy.ops.object.modifier_apply(modifier=dec.name)
    while lo.data.uv_layers:
        lo.data.uv_layers.remove(lo.data.uv_layers[0])
    lo.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    for poly in lo.data.polygons:
        poly.use_smooth = True

    # Bake target: an image node on the copy's own material.
    lo.data.materials.clear()
    mat = bpy.data.materials.new(material)
    lo.data.materials.append(mat)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = 0.01
    bake.max_ray_distance = 0.03
    bake.margin = 8
    images = {}
    for kind, path, colour in (("DIFFUSE", albedo, True), ("NORMAL", normal, False)):
        img = bpy.data.images.new(path.stem, size, size, alpha=False)
        img.colorspace_settings.name = "sRGB" if colour else "Non-Color"
        node = nodes.new("ShaderNodeTexImage")
        node.image = img
        nodes.active = node
        bpy.ops.object.select_all(action="DESELECT")
        hi.select_set(True)
        lo.select_set(True)
        bpy.context.view_layer.objects.active = lo
        if kind == "DIFFUSE":
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"})
        else:
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
        path.parent.mkdir(parents=True, exist_ok=True)
        img.filepath_raw = str(path)
        img.file_format = "PNG"
        img.save()
        images[kind] = node
        print(f"  baked {path.name}: {size} px")
    # The copy shows its bake (previews); Godot uses the library material.
    links.new(images["DIFFUSE"].outputs["Color"], bsdf.inputs["Base Color"])
    nmap = nodes.new("ShaderNodeNormalMap")
    links.new(images["NORMAL"].outputs["Color"], nmap.inputs["Color"])
    links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    lo.data.calc_loop_triangles()
    print(f"  low poly: {len(lo.data.loop_triangles)} tris (from {len(hi.data.loop_triangles)})")
    return lo


# --- Skin ---------------------------------------------------------------------------
def auto_skin(mesh: bpy.types.Object, rig: bpy.types.Object) -> None:
    """Bone-heat weights, then: each leg's and ear's skin only on its own side,
    the tail only behind the rump, the jaw only below the lips."""
    # Bone heat fails on a model this small (a dog under a metre): it is
    # worked out on a copy ten times the size, rig and all, and read back.
    big = 10.0
    tmp = bpy.data.objects.new("HeatCopy", mesh.data.copy())
    bpy.context.scene.collection.objects.link(tmp)
    tmp.data.transform(Matrix.Scale(big, 4))
    rig.scale = (big, big, big)
    bpy.context.view_layer.update()
    root = rig.data.bones["Root"]
    root.use_deform = False
    bpy.ops.object.select_all(action="DESELECT")
    tmp.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    root.use_deform = True
    names = [g.name for g in tmp.vertex_groups]
    co = _mesh_co(mesh)
    w = np.zeros((len(co), len(names)))
    for v in tmp.data.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    mesh_data = tmp.data
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.meshes.remove(mesh_data)
    rig.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()
    for n in names:
        mesh.vertex_groups.new(name=n)
    mod = mesh.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    mesh.parent = rig
    col = {n: i for i, n in enumerate(names)}
    unweighted = int((w.sum(1) < 1e-6).sum())
    for n, j in col.items():
        side = n.split(".")[-1] if "." in n else None
        if side == "L":
            w[co[:, 0] < -0.012, j] = 0.0
        elif side == "R":
            w[co[:, 0] > 0.012, j] = 0.0
        if n.startswith("Tail"):
            w[co[:, 1] > TAIL_FROM_Y, j] = 0.0
        if n in ("UpperArm.L", "UpperArm.R", "Thigh.L", "Thigh.R"):
            w[co[:, 2] > 0.5, j] = 0.0
    # Lower jaw: below the lips and in front of the hinge, all on the jaw.
    head, jaw = col["Head"], col["Jaw"]
    share = w[:, head] + w[:, jaw]
    t = np.clip((MOUTH_Z - co[:, 2]) / 0.01, 0, 1) * np.clip((co[:, 1] - JAW_FROM_Y) / 0.02, 0, 1)
    w[:, jaw] = share * t
    w[:, head] = share * (1 - t)
    # Nothing left (a vertex whose only bones were masked): the nearest deform bone.
    total = w.sum(1)
    empty = np.where(total < 1e-6)[0]
    if len(empty):
        segs = {n: (rig.data.bones[n].head_local, rig.data.bones[n].tail_local) for n in names if n in rig.data.bones}
        for i in empty:
            p = Vector(co[i])
            best = min(segs, key=lambda n: _seg(p, *segs[n]))
            w[i, col[best]] = 1.0
        total = w.sum(1)
    w /= total[:, None]
    for n, j in col.items():
        g = mesh.vertex_groups[n]
        g.remove(list(range(len(co))))
        for i in np.where(w[:, j] > 0.01)[0]:
            g.add([int(i)], float(w[i, j]), "REPLACE")
    print(f"  skin: bone heat ({unweighted} vertices it left unweighted; {len(empty)} given their nearest bone)")


def _seg(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.dot(ab), 1e-9)))
    return (p - (a + ab * t)).length
