"""The night security guard, dead in his chair at the lobby desk (owner,
3 Dec 2026: "when the player goes back to the security table and chair he
finds the dead body of the security guard on the chair ... and collects the
key from his guard"). [His look is PROPOSED: a man in his fifties in a khaki
shirt and navy trousers, his beret fallen on the floor.]

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_guard.py [-- --preview]

A MakeHuman man (MPFB, CC0 assets: see mpfb_kit.py) in MakeHuman's shirt and
jeans (male_casualsuit01) and black shoes (shoes03), the suit recoloured as a uniform (the shirt khaki, the jeans and belt navy), posed in the lobby's chair
(Chair_Wooden, clutter kit: seat 0.447 m, back from y 0.2): slid forward, legs
out, arms hanging, head fallen back and to one side, eyes and mouth open. He
does not move, so the pose is applied and he is exported as static meshes, in
the chair's own frame: put him where the chair is.

Writes
  assets/models/people/guard/Guard_Dead.glb    him, and two empties:
                                         KeysSocket at his right hip, where his
                                         key ring hangs, and FaceSocket between
                                         his eyes; and his collider,
                                         Guard_Body_Collision_COLONLY (two hulls)
  assets/models/people/guard/Guard_Beret.glb   his beret, on the floor by the chair
  assets/models/people/guard/Key_Ring.glb      the key ring (the generator-room key
                                         on it), the pickup and what the
                                         inspector turns over
  assets/textures/people/guard_uniform_albedo.png   the suit's texture recoloured
  assets/textures/people/guard_*          his other textures, copied from MakeHuman's library
  art_source/blender/people/guard.blend
with --preview, renders to art_source/blender/people/previews/.
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import mpfb_kit as mh  # noqa: E402

ROOT = mh.ROOT
GLB_DIR = ROOT / "assets" / "models" / "people" / "guard"     # one folder per character (tests/specs/people_guard.json)
GLB = GLB_DIR / "Guard_Dead.glb"
BERET_GLB = GLB_DIR / "Guard_Beret.glb"
KEYS_GLB = GLB_DIR / "Key_Ring.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "guard.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
UNIFORM = ROOT / "assets" / "textures" / "people" / "guard_uniform_albedo.png"
CHAIR = ROOT / "assets" / "models" / "clutter" / "Chair_Wooden.glb"
SUIT = "male_casualsuit01"
SHOES = "shoes03"                                 # black shoes, dark socks

TEXTURES = {   # assets/textures/people/<name> <- MakeHuman's library (CC0)
    "guard_skin_albedo.png": ("skins/middleage_caucasian_male/middleage_lightskinned_male_diffuse.png", 2048),
    "guard_hair_albedo.png": ("hair/short02/short02_diffuse.png", 1024),
    "guard_brows_albedo.png": ("eyebrows/eyebrow009/eyebrow009.png", 512),
    "guard_lashes_albedo.png": ("eyelashes/eyelashes02/eyelashes02.png", 512),
    "guard_eyes_albedo.png": ("eyes/materials/brown_eye.png", 512),
    "guard_shoes_albedo.png": ("clothes/shoes03/shoes03_diffuse.png", 1024),
    "guard_uniform_normal.png": ("clothes/male_casualsuit01/male_casualsuit01_normal.png", 1024),
}
PHENOTYPE = {"gender": 1.0, "age": 0.8, "muscle": 0.4, "weight": 0.65, "height": 0.45, "proportions": 0.4,
             "race": {"caucasian": 0.5, "african": 0.3, "asian": 0.2}}
DEAD_FACE = {"mouth-open": 0.7, "neck-platysma": 0.4, "mouth-depression": 0.3}

SEAT = 0.447            # the chair's seat (clutter kit Chair_Wooden, measured)
BACK = 0.205            # the front of its back rest (y)
KHAKI = np.array([0.74, 0.64, 0.44])
NAVY = np.array([0.12, 0.14, 0.21])
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def evaluated_points(obj: bpy.types.Object) -> np.ndarray:
    dg = bpy.context.evaluated_depsgraph_get()
    me = obj.evaluated_get(dg).to_mesh()
    pts = np.array([obj.matrix_world @ v.co for v in me.vertices])
    obj.evaluated_get(dg).to_mesh_clear()
    return pts


def sit(rig: bpy.types.Object, suit: bpy.types.Object, shoes: bpy.types.Object) -> None:
    """Slumped dead in the chair: hips slid forward on the seat, back against
    the back rest, legs out to the floor, arms hanging, head back."""
    mh.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"thigh_{side}", X, -84)             # forward, the knees a little below the hips
        mh.turn(rig, f"thigh_{side}", Z, 9 * sign)        # and apart
        mh.turn(rig, f"upperarm_{side}", Y, 31 * sign)    # hanging, a little out from the seat
        mh.turn(rig, f"upperarm_{side}", X, 8)
        mh.turn(rig, f"lowerarm_{side}", X, 40)
        mh.turn(rig, f"hand_{side}", X, 15)
    for bone, deg in (("spine_01", -7), ("spine_02", -6), ("spine_03", -3)):
        mh.turn(rig, bone, X, deg)                        # leaning back
    mh.turn(rig, "spine_02", Y, -4)
    mh.turn(rig, "neck_01", X, -12)
    mh.turn(rig, "head", X, -26)                          # fallen back
    mh.turn(rig, "head", Y, -24)                          # and over to his right
    _set_legs(rig, 0.0)
    # On the seat and against the back rest (measured on the uniform: the
    # body under it is masked off).
    pts = evaluated_points(suit)
    seat = pts[(np.abs(pts[:, 0]) < 0.17) & (pts[:, 1] > -0.25) & (pts[:, 1] < BACK) & (pts[:, 2] < 1.0)]
    under = seat[:, 2].min()
    back = pts[(np.abs(pts[:, 0]) < 0.17) & (pts[:, 2] > under + 0.15) & (pts[:, 2] < under + 0.5)][:, 1].max()   # the back rest's height
    rig.location += Vector((0.0, BACK - 0.004 - back, SEAT + 0.003 - under))
    bpy.context.view_layer.update()
    # Lower legs: straight down if they reach, else out in front until the
    # shoes rest on the floor.
    lo, hi = 0.0, 70.0
    for _ in range(14):
        mid = (lo + hi) / 2
        _set_legs(rig, mid)
        sole = evaluated_points(shoes)[:, 2].min()
        lo, hi = (mid, hi) if sole < 0.0 else (lo, mid)
    _set_legs(rig, (lo + hi) / 2)
    print(f"  seated: hip moved {tuple(round(c, 3) for c in rig.location)}, lower legs out {(lo + hi) / 2:.1f} deg")


def _set_legs(rig: bpy.types.Object, out: float) -> None:
    """Knees bent back down (from the thighs' pose), the lower legs `out`
    degrees forward of that, the feet flat."""
    for side in ("l", "r"):
        for bone in (f"calf_{side}", f"foot_{side}"):
            pb = rig.pose.bones[bone]
            pb.rotation_quaternion = (1, 0, 0, 0)
        bpy.context.view_layer.update()
        mh.turn(rig, f"calf_{side}", X, 84 - out)
        mh.turn(rig, f"foot_{side}", X, out - 6)


def bake_pose(objects: list[bpy.types.Object]) -> list[bpy.types.Object]:
    """Each mesh as it is posed, shaped and masked: static meshes in place."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for obj in objects:
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), preserve_all_data_layers=False, depsgraph=dg)
        mesh.transform(obj.matrix_world)
        static = bpy.data.objects.new(obj.name + "_Posed", mesh)
        bpy.context.scene.collection.objects.link(static)
        out.append(static)
    for obj in objects:
        bpy.data.objects.remove(obj)
    for o in out:
        o.name = o.data.name = o.name.removesuffix("_Posed")
        mh.tidy(o)
    return out


def recolour_uniform(suit: bpy.types.Object) -> None:
    """The suit's texture with the shirt khaki and the jeans navy (the shoes
    as they are). Which part of the texture is which comes from the mesh: its
    UV islands, by height on the body (shirt above, trousers below, shoes at
    the floor). The belt goes navy with the trousers. (Blender's Python has no
    imaging library: the islands are rasterised with numpy and the image
    read and written through Blender.)"""
    src = bpy.data.images.load(str(mh.LIBRARY / "clothes" / SUIT / f"{SUIT}_diffuse.png"))
    w, h = src.size
    rgba = np.empty(w * h * 4, dtype=np.float32)
    src.pixels.foreach_get(rgba)
    rgba = rgba.reshape(h, w, 4)                              # rows bottom-up, like the UVs
    bm = bmesh.new()
    bm.from_mesh(suit.data)
    uv = bm.loops.layers.uv.active
    bm.faces.ensure_lookup_table()
    parent = list(range(len(bm.faces)))

    def find(i):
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
    islands = {}
    for f in bm.faces:
        islands.setdefault(find(f.index), []).append(f)
    n = 1024                                                  # labels at half size, then enlarged
    label = np.zeros((n, n), dtype=np.uint8)
    for faces in islands.values():
        z = sorted(f.calc_center_median().z for f in faces)[len(faces) // 2]
        kind = 3 if z < 0.12 else 2 if z < 0.95 else 1           # shoes, trousers, shirt (rest pose)
        for f in faces:
            pts = [(l[uv].uv.x * n, l[uv].uv.y * n) for l in f.loops]
            for k in range(1, len(pts) - 1):
                _fill_triangle(label, pts[0], pts[k], pts[k + 1], kind)
    bm.free()
    for _ in range(3):                                        # cover the seams
        grown = label.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            shifted = np.roll(label, (dy, dx), axis=(0, 1))
            grown = np.where(grown == 0, shifted, grown)
        label = grown
    label = np.repeat(np.repeat(label, h // n, axis=0), w // n, axis=1)
    rgb = rgba[:, :, :3]
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    for kind, colour in ((1, KHAKI), (2, NAVY)):
        mask = label == kind
        mean = lum[mask].mean()
        rgb[mask] = np.clip(colour * (lum[mask] / mean)[:, None] ** 0.85, 0, 1)
    out = bpy.data.images.new("guard_uniform_albedo", w, h)
    out.pixels.foreach_set(rgba.ravel())
    out.scale(1024, 1024)
    UNIFORM.parent.mkdir(parents=True, exist_ok=True)
    out.filepath_raw = str(UNIFORM)
    out.file_format = "PNG"
    out.save()
    print(f"  uniform texture: {UNIFORM.relative_to(ROOT)} ({len(islands)} UV islands)")


def _fill_triangle(img: np.ndarray, a, b, c, value: int) -> None:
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
    region[inside] = value


def collider(posed: list[bpy.types.Object]) -> bpy.types.Object:
    """Two convex hulls round him (Guard_Body_Collision_COLONLY): from the
    seat up (body, head, upper arms) and below it (legs, feet, hands), so you
    can't walk into him and the hulls stay close to what you see (his hair and
    all are in them)."""
    pts = [v.co.copy() for o in posed for v in o.data.vertices]
    bm = bmesh.new()
    for part in ([p for p in pts if p.z > SEAT + 0.12], [p for p in pts if p.z <= SEAT + 0.12]):
        verts = [bm.verts.new(p) for p in part]
        hull = bmesh.ops.convex_hull(bm, input=verts)
        bmesh.ops.delete(bm, geom=list({g for g in hull["geom_interior"] + hull["geom_unused"]
                                        if isinstance(g, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    mesh = bpy.data.meshes.new("Guard_Body_Collision_COLONLY")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Guard_Body_Collision_COLONLY", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.display_type = "WIRE"
    obj.hide_render = True
    return obj


def beret() -> bpy.types.Object:
    """His navy beret, fallen on the floor beside the chair, on his right."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=10, radius=1.0)
    for v in bm.verts:
        z = max(v.co.z, -0.2)
        v.co = Vector((v.co.x * 0.125 * (1.0 + 0.08 * v.co.y), v.co.y * 0.12, (z + 0.2) * 0.03))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    band = bmesh.ops.create_cone(bm, cap_ends=False, segments=24, radius1=0.092, radius2=0.092, depth=0.018)
    for v in band["verts"]:
        v.co.z += 0.006
    mesh = bpy.data.meshes.new("Guard_Beret")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Guard_Beret", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.matrix_world = Matrix.Translation((-0.43, 0.06, 0.0)) @ Matrix.Rotation(math.radians(-35), 4, "Z") \
        @ Matrix.Rotation(math.radians(12), 4, "X")
    mesh.transform(obj.matrix_world)
    obj.matrix_world = Matrix()
    for v in mesh.vertices:
        v.co.z = max(v.co.z, 0.0005)
    mh.box_uvs(obj)
    mh.name_material(obj, "guard_beret", (0.08, 0.09, 0.16))
    return obj


def key_ring() -> list[bpy.types.Object]:
    """The guard's key ring (owner, 3 Dec 2026: "i need a better looking key"):
    a steel split ring; the generator-room key, a long brass flat key with a
    round bow, a shoulder, a keyway ridge down each face and five cuts; a
    steel door key with a squarer bow; a small brass padlock key; and a red
    plastic tag with "GEN. ROOM" on it in white paint. Origin = the top of the
    ring, where it hangs; it hangs in the XZ plane, the keys down (-Z)."""
    parts = []
    upright = Matrix.Rotation(math.radians(90), 4, "X")          # the ring in the XZ plane
    bpy.ops.mesh.primitive_torus_add(major_radius=0.016, minor_radius=0.0011, major_segments=36, minor_segments=8)
    ring = bpy.context.active_object
    ring.name = ring.data.name = "Key_Ring_Ring"
    ring.data.transform(Matrix.Translation((0, 0, -0.016)) @ upright)
    mh.name_material(ring, "key_steel", (0.62, 0.62, 0.64))
    parts.append(ring)
    for i, (angle, mat, colour, kind) in enumerate(((-42, "key_brass", (0.74, 0.58, 0.3), "long"),
                                                     (-16, "key_steel", (0.64, 0.64, 0.66), "door"),
                                                     (8, "key_brass", (0.74, 0.58, 0.3), "small"))):
        a = math.radians(angle - 90)
        hang = Vector((math.cos(a) * 0.016, 0.0, -0.016 + math.sin(a) * 0.016))
        obj = flat_key(f"Key_{kind.capitalize()}", kind, mat, colour)
        # The key's hole (its origin) on the ring, the key hanging away from the ring's middle.
        obj.data.transform(Matrix.Translation(hang) @ Matrix.Rotation(math.radians(angle), 4, "Y"))
        parts.append(obj)
    parts += key_tag()
    joined = parts[0]
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = joined
    bpy.ops.object.join()
    joined.name = joined.data.name = "Key_Ring"
    mh.box_uvs(joined)
    mh.tidy(joined, weld=1e-6)
    return [joined]


# Flat keys, in the XZ plane, hanging down (-Z) from the middle of the hole in
# their bow (the origin); thickness along Y. Metres.
KEYS = {   # bow radius, hole radius, bow sides, blade length, blade width, cuts (depths)
    "long": (0.0125, 0.0032, 28, 0.036, 0.0075, (0.0016, 0.0026, 0.001, 0.0022, 0.0014)),
    "door": (0.0115, 0.0030, 6, 0.030, 0.0072, (0.002, 0.001, 0.0024, 0.0012)),
    "small": (0.0085, 0.0026, 24, 0.018, 0.0055, (0.0012, 0.0018, 0.0009)),
}
KEY_T = 0.0022


def flat_key(name: str, kind: str, mat: str, colour) -> bpy.types.Object:
    bow_r, hole_r, sides, length, width, cuts = KEYS[kind]
    bm = bmesh.new()
    # Bow: a flat washer round the hole, which sits near its top (the origin is
    # the top of the hole, where the ring goes through).
    bow_c = Vector((0.0, 0.0, -bow_r + 0.0005))
    outer = [Vector((math.cos(t) * bow_r, 0.0, math.sin(t) * bow_r)) + bow_c
             for t in (2 * math.pi * k / sides + math.pi / sides for k in range(sides))]
    inner = [Vector((math.cos(2 * math.pi * k / sides + math.pi / sides) * hole_r, 0.0,
                     math.sin(2 * math.pi * k / sides + math.pi / sides) * hole_r)) + Vector((0, 0, -hole_r - 0.0012))
             for k in range(sides)]
    ov = [bm.verts.new(p) for p in outer]
    iv = [bm.verts.new(p) for p in inner]
    for k in range(sides):
        bm.faces.new((ov[k], ov[(k + 1) % sides], iv[(k + 1) % sides], iv[k]))
    # Shoulder and blade: one outline, cut along its lower edge, the tip slanted.
    top = bow_c.z - bow_r + 0.0015
    w = width
    pts = [(-w * 0.75, top), (-w * 0.75, top - 0.003), (-w / 2, top - 0.0035)]          # shoulder, then the blade's back
    pts += [(-w / 2, top - length + 0.004), (-w / 2 + 0.002, top - length)]             # tip
    pts += [(w / 2 - 0.0015, top - length + 0.0015)]
    step = (length - 0.009) / (len(cuts) + 1)
    z = top - length + 0.004
    for depth in cuts:                                                                 # the cuts, V-shaped
        z += step
        pts += [(w / 2, z - step * 0.5), (w / 2 - depth, z), (w / 2, z + step * 0.5)]
    pts += [(w / 2, top - 0.0035), (w * 0.75, top - 0.003), (w * 0.75, top)]
    bv = [bm.verts.new((x, 0.0, zz)) for x, zz in pts]
    bm.faces.new(bv)
    faces = list(bm.faces)
    ext = bmesh.ops.extrude_face_region(bm, geom=faces)
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=Vector((0.0, KEY_T, 0.0)))
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=Vector((0.0, -KEY_T / 2, 0.0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # A keyway ridge down each face of the blade.
    for side in (-1, 1):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(
            (-w * 0.08, side * (KEY_T / 2 + 0.00035), top - 0.004 - (length - 0.008) / 2))
            @ Matrix.Diagonal((w * 0.28, 0.0007, length - 0.008, 1.0)))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mh.name_material(obj, mat, colour)
    return obj


def key_tag() -> list[bpy.types.Object]:
    """The red plastic tag, on the ring beside the keys, "GEN. ROOM" painted on
    both faces in white."""
    bm = bmesh.new()
    w, h, t = 0.024, 0.036, 0.0018
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((w, t, h, 1.0)))
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) > 1e-6],
                    offset=0.004, segments=3, affect="EDGES")
    mesh = bpy.data.meshes.new("Key_Tag")
    bm.to_mesh(mesh)
    bm.free()
    tag = bpy.data.objects.new("Key_Tag", mesh)
    bpy.context.scene.collection.objects.link(tag)
    mh.name_material(tag, "key_tag", (0.55, 0.08, 0.06))
    place = Matrix.Translation((0.016, 0.0, -0.027 - h / 2)) @ Matrix.Rotation(math.radians(-20), 4, "Y")   # off to the right of the keys
    mesh.transform(place)
    out = [tag]
    for side in (-1, 1):
        curve = bpy.data.curves.new(f"TagText{side}", "FONT")
        curve.body = "GEN.\nROOM"
        curve.size = 0.0072
        curve.align_x = "CENTER"
        curve.align_y = "CENTER"
        text = bpy.data.objects.new(f"TagText{side}", curve)
        bpy.context.scene.collection.objects.link(text)
        bpy.ops.object.select_all(action="DESELECT")
        text.select_set(True)
        bpy.context.view_layer.objects.active = text
        bpy.ops.object.convert(target="MESH")
        text = bpy.context.active_object
        # The letters lie in XY: stand them on the tag's face (XZ), a hair proud of it.
        upright = Matrix.Rotation(math.radians(90), 4, "X")            # reads from -Y
        if side > 0:
            upright = Matrix.Rotation(math.pi, 4, "Z") @ upright        # the back face reads from +Y
        text.data.transform(place @ Matrix.Translation((0.0, side * (t / 2 + 0.0002), -0.002)) @ upright)
        text.name = text.data.name = f"Key_TagText{'Front' if side < 0 else 'Back'}"
        mh.name_material(text, "key_tag_paint", (0.92, 0.9, 0.85))
        out.append(text)
    return out


def preview(objects: list[bpy.types.Object]) -> None:
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    bpy.ops.import_scene.gltf(filepath=str(CHAIR))
    preview_people.render(PREVIEWS / "guard_dead", target=(0, -0.1, 0.65), dist=2.4, height=1.4,
                          views=((0, "front"), (45, "three_q"), (90, "side"), (200, "back")))
    preview_people.render(PREVIEWS / "guard_face", target=(0.02, 0.05, 1.12), dist=0.75, height=1.35,
                          views=((15, "face"),), res=(640, 640))
    keys = bpy.data.objects["Key_Ring"]
    keys.hide_render = False
    preview_people.render(PREVIEWS / "key_ring", target=tuple(keys.location + Vector((0, 0, -0.04))), dist=0.16,
                          views=((0, "front"), (180, "back")), res=(640, 640))


def main() -> None:
    # The factory starter objects are not part of the character or its key
    # ring and should never participate in exports.
    for helper_name in ("Cube", "Camera", "Light"):
        helper = bpy.data.objects.get(helper_name)
        if helper is not None:
            bpy.data.objects.remove(helper, do_unlink=True)
    if "--keys-only" in sys.argv:
        keys = key_ring()
        mh.export(keys, KEYS_GLB, animated=False)
        print("KEY RING DONE")
        return
    mh.start()
    body, rig = mh.human(PHENOTYPE, rig="game_engine", skin="middleage_caucasian_male/middleage_caucasian_male.mhmat",
                         eyes="high-poly/high-poly.mhclo", eyebrows="eyebrow009/eyebrow009.mhclo",
                         eyelashes="eyelashes02/eyelashes02.mhclo", hair="short02/short02.mhclo",
                         clothes=(f"{SUIT}/{SUIT}.mhclo", f"{SHOES}/{SHOES}.mhclo"))
    mh.bake(body)
    mh.expression(body, "Dead", DEAD_FACE)
    body.data.shape_keys.key_blocks["Dead"].value = 1.0
    mh.mouth_dark(body, rig, "Guard_Mouth", "guard_mouth")
    names = {body.name: ("Guard_Body", "guard_skin", (0.55, 0.4, 0.3))}
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj is body:
            continue
        for key, name, mat in ((SUIT, "Guard_Uniform", "guard_uniform"), ("high-poly", "Guard_Eyes", "guard_eyes"),
                               ("eyebrow", "Guard_Brows", "guard_brows"), ("eyelashes", "Guard_Lashes", "guard_lashes"),
                               ("short02", "Guard_Hair", "guard_hair"), (SHOES, "Guard_Shoes", "guard_shoes")):
            if key in obj.name:
                names[obj.name] = (name, mat, (0.5, 0.5, 0.5))
    suit = next(o for o in bpy.context.scene.objects if SUIT in o.name)
    shoes = next(o for o in bpy.context.scene.objects if SHOES in o.name)
    recolour_uniform(suit)
    sit(rig, suit, shoes)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    posed = bake_pose(meshes)
    for obj in posed:
        if obj.name == "Guard_Mouth":
            continue
        new_name, mat, colour = names[obj.name]
        obj.name = obj.data.name = new_name
        mh.name_material(obj, mat, colour)
    bpy.data.objects.remove(rig)
    eyes = next(o for o in posed if o.name == "Guard_Eyes")
    eyes_at = sum((v.co for v in eyes.data.vertices), Vector()) / len(eyes.data.vertices)
    # All of him as one mesh, Guard_Body, one material per part (skin,
    # uniform, shoes, eyes, lashes, brows, hair, mouth): his collider is
    # checked against it, in Blender and in Godot (CollisionAudit pairs a
    # collider with the one mesh it is named after).
    body = next(o for o in posed if o.name == "Guard_Body")
    bpy.ops.object.select_all(action="DESELECT")
    for o in posed:
        o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    posed = [body]
    cap = beret()
    # Where his key ring hangs: his right hip, at the belt.
    hip_r = next(o for o in posed if o.name == "Guard_Body")
    pts = np.array([v.co for v in hip_r.data.vertices])
    side = pts[(pts[:, 0] < -0.12) & (pts[:, 2] > SEAT + 0.02) & (pts[:, 2] < SEAT + 0.16) & (pts[:, 1] > -0.1)]
    socket_at = Vector((side[:, 0].min() - 0.004, float(np.median(side[:, 1])), SEAT + 0.11))
    socket = bpy.data.objects.new("KeysSocket", None)
    bpy.context.scene.collection.objects.link(socket)
    socket.location = socket_at
    socket.rotation_euler = (0, 0, math.radians(90))               # the ring flat against his hip
    print(f"  keys hang at {tuple(round(c, 3) for c in socket_at)}")
    face = bpy.data.objects.new("FaceSocket", None)                # between his eyes: where you look
    bpy.context.scene.collection.objects.link(face)
    face.location = eyes_at
    print(f"  his eyes at {tuple(round(c, 3) for c in face.location)}")
    statics = posed + [cap, collider(posed)]
    for o in statics:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, {[s.material.name for s in o.material_slots]}")
    mh.export([o for o in statics if o is not cap] + [socket, face], GLB, animated=False)
    mh.export([cap], BERET_GLB, animated=False)
    mh.save_textures(TEXTURES)
    keys = key_ring()
    mh.export(keys, KEYS_GLB, animated=False)
    for o in keys:
        o.location.x += 1.0                                       # out of the way in the .blend
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        for o in keys:
            o.hide_render = True
        preview(statics)
    print("GUARD DONE")


if __name__ == "__main__":
    main()
