"""MakeHuman people for The Last Tenant: the steps build_maya.py and
build_guard.py share. MPFB (MakeHuman Plugin For Blender) makes the body, its
face, hair and rig from MakeHuman's CC0 assets; this module turns that into a
game character: targets baked, helper geometry removed, body hidden under the
clothes, materials named for the Godot library, exported as GLB.

Run a build with MPFB's own Blender profile (tools/blender/fetch_mpfb.py
fetches MPFB and MakeHuman's CC0 system assets into art_source/thirdparty/):

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_maya.py

Never in a Blender someone is working in: start() resets the scene.

Blender axes: MakeHuman people face -Y, feet on z = 0. In Godot that front is
+Z; a scene that turns a person to face something with -Z turns the model
round (props/ghost/maya_ghost.tscn).
"""
import math
import os
import pathlib

import addon_utils
import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ROOT = pathlib.Path(__file__).resolve().parents[2]
USER = ROOT / "art_source" / "thirdparty" / "blender_user"
EXT = USER / "extensions" / "user_default" / "mpfb"
LIBRARY = USER / "extensions" / ".user" / "user_default" / "mpfb" / "data"
MODULE = "bl_ext.user_default.mpfb"


def start() -> None:
    """Empty scene with MPFB enabled; stops with instructions if MPFB or its
    assets are missing or Blender was not started with their profile."""
    given = os.environ.get("BLENDER_USER_RESOURCES", "")
    if not given or pathlib.Path(given).resolve() != USER.resolve():
        raise SystemExit(f"Run Blender with BLENDER_USER_RESOURCES={USER} (MPFB's profile).")
    if not (EXT / "__init__.py").exists() or not (LIBRARY / "hair").exists():
        raise SystemExit("MPFB or MakeHuman's system assets are missing: python tools/blender/fetch_mpfb.py")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable(MODULE, default_set=True, persistent=False)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.render.fps = 30


def human(phenotype: dict, *, rig: str, skin: str, eyes: str, eyebrows: str, eyelashes: str,
          hair: str = "", clothes: tuple[str, ...] = (), teeth: str = "", tongue: str = "",
          targets: dict[str, float] | None = None) -> tuple[bpy.types.Object, bpy.types.Object]:
    """The body (MakeHuman macro sliders `phenotype`, and detail `targets` by
    name: "measure-upperarm-length-incr": 1.0), its rig and the named assets
    ("folder/file.mhclo" / ".mhmat" under MakeHuman's library; "" for none).
    Returns (body, rig). Everything is fitted to the body; nothing is
    subdivided."""
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    info = HumanService._create_default_human_info_dict()
    info["phenotype"].update(phenotype)
    info.update({"rig": rig, "eyes": eyes, "eyebrows": eyebrows, "eyelashes": eyelashes, "hair": hair,
                 "teeth": teeth, "tongue": tongue,
                 "clothes": list(clothes), "skin_mhmat": skin, "skin_material_type": "GAMEENGINE",
                 "alternative_materials": {}})
    if targets:
        info["targets"] = [{"target": name, "value": value} for name, value in targets.items()]
    settings = HumanService.get_default_deserialization_settings()
    settings["subdiv_levels"] = 0
    body = HumanService.deserialize_from_dict(info, settings)
    armature = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            for mod in [m for m in obj.modifiers if m.type == "SUBSURF"]:
                obj.modifiers.remove(mod)
    return body, armature


def bake(body: bpy.types.Object) -> None:
    """The phenotype's targets become the mesh."""
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    TargetService.bake_targets(body)


def expression(body: bpy.types.Object, name: str, units: dict[str, float], race: str = "caucasian") -> None:
    """A shape key `name` mixing MakeHuman's expression units (face muscles,
    data/targets/expression/units/<race>/<unit>.target.gz) at the weights
    given. Call after bake(): the key is the only one besides the basis.
    Targets address vertices by index, so call it before deleting any."""
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    if body.data.shape_keys is None:
        body.shape_key_add(name="Basis", from_mix=False)
    folder = EXT / "data" / "targets" / "expression" / "units" / race
    for unit, weight in units.items():
        TargetService.load_target(body, str(folder / f"{unit}.target.gz"), weight=weight, name=f"unit_{unit}")
    body.shape_key_add(name=name, from_mix=True)
    keys = body.data.shape_keys.key_blocks
    for unit in units:
        body.shape_key_remove(keys[f"unit_{unit}"])
    keys[name].value = 0.0


def follow_keys(part: bpy.types.Object, body: bpy.types.Object, keys: tuple[str, ...]) -> None:
    """Gives a fitted part (teeth, tongue) the body's shape keys `keys`: for
    each, the body is set to that shape alone and MPFB refits the part to it
    (the way it was fitted to the body in the first place), and the part's
    vertices there become its own shape key of the same name. Call after
    expression() and before anything is deleted from the body."""
    from bl_ext.user_default.mpfb.services.clothesservice import ClothesService
    blocks = body.data.shape_keys.key_blocks
    saved = {k.name: k.value for k in blocks}
    rest = [v.co.copy() for v in part.data.vertices]
    shapes = {}
    for name in keys:
        for k in blocks:
            k.value = 1.0 if k.name == name else 0.0
        ClothesService.fit_clothes_to_human(part, body, set_parent=False)
        shapes[name] = [v.co.copy() for v in part.data.vertices]
    for k in blocks:
        k.value = saved[k.name]
    for v, co in zip(part.data.vertices, rest):
        v.co = co
    part.shape_key_add(name="Basis", from_mix=False)
    for name, cos in shapes.items():
        key = part.shape_key_add(name=name, from_mix=False)
        for i, co in enumerate(cos):
            key.data[i].co = co
        key.value = 0.0
    moved = max((a - b).length for cos in shapes.values() for a, b in zip(cos, rest))
    print(f"  {part.name}: refitted to {', '.join(keys)} (moves up to {moved * 1000:.1f} mm)")


def in_group(obj: bpy.types.Object, group: str, threshold: float = 0.5) -> set[int]:
    index = obj.vertex_groups[group].index
    return {v.index for v in obj.data.vertices if any(g.group == index and g.weight > threshold for g in v.groups)}


def keep_only(obj: bpy.types.Object, keep: set[int]) -> None:
    """Deletes every vertex not in `keep` (shape keys and weights stay with the
    rest), and whatever that leaves without a face."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    _drop_loose(bm)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def tidy(obj: bpy.types.Object, weld: float = 1e-5) -> None:
    """Welds vertices closer than `weld` (MakeHuman's hair has a doubled one),
    drops faces smaller than 0.01 mm2 (specks left by converted lettering) and
    removes edges and vertices that belong to no face."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES_ONLY")   # specks (lettering)
    _drop_loose(bm)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _drop_loose(bm: bmesh.types.BMesh) -> None:
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")


def strip_helpers(body: bpy.types.Object) -> None:
    """Removes MakeHuman's helper geometry (tights, skirt, hair and eye
    helpers, joint cubes) and the mask that hid it."""
    keep_only(body, in_group(body, "body"))
    for mod in [m for m in body.modifiers if m.type == "MASK"]:
        body.modifiers.remove(mod)


def copy_part(body: bpy.types.Object, group: str, name: str) -> bpy.types.Object:
    """A new object from the body's vertices in `group` (a helper), rigged
    like the body, without shape keys or non-bone vertex groups."""
    obj = body.copy()
    obj.data = body.data.copy()
    obj.name = obj.data.name = name
    bpy.context.scene.collection.objects.link(obj)
    if obj.data.shape_keys:
        obj.shape_key_clear()
    keep_only(obj, in_group(obj, group))
    for mod in [m for m in obj.modifiers if m.type != "ARMATURE"]:
        obj.modifiers.remove(mod)
    armature = next(m.object for m in obj.modifiers if m.type == "ARMATURE")
    bones = {b.name for b in armature.data.bones}
    for vg in [g for g in obj.vertex_groups if g.name not in bones]:
        obj.vertex_groups.remove(vg)
    obj.data.materials.clear()
    return obj


def bone_weights(obj: bpy.types.Object, bones: set[str]) -> list[dict[str, float]]:
    names = {g.index: g.name for g in obj.vertex_groups if g.name in bones}
    return [{names[g.group]: g.weight for g in v.groups if g.group in names and g.weight > 0.0}
            for v in obj.data.vertices]


def dominant(weights: dict[str, float]) -> str:
    return max(weights, key=weights.get) if weights else ""


def rest_segment(armature: bpy.types.Object, bone: str) -> tuple[Vector, Vector]:
    b = armature.data.bones[bone]
    m = armature.matrix_world
    return m @ b.head_local, m @ b.tail_local


def along(point: Vector, segment: tuple[Vector, Vector]) -> float:
    """0 at the segment's head, 1 at its tail (not clamped)."""
    a, b = segment
    ab = b - a
    return (point - a).dot(ab) / ab.length_squared


def hide_covered(body: bpy.types.Object, cloths: list[bpy.types.Object], reach: float = 0.035,
                 margin: float = 0.05) -> int:
    """Deletes the body's vertices under the clothes, so no skin pokes through
    when the rig bends: those within `reach` of a cloth vertex, further than
    `margin` from any open edge of the cloth (hems, cuffs, the neckline,
    slits), and with cloth over them: a ray out along the skin's normal meets
    the cloth within `reach`, or the cloth is just under the skin (it pokes
    through). Without that last test the nape above his folded collar went
    (near the collar, far from its open edge) and showed a hole when his head
    came forward (11 Dec 2026). Returns how many went."""
    cloth_points, edge_points = [], []
    for cloth in cloths:
        m = cloth.matrix_world
        bm = bmesh.new()
        bm.from_mesh(cloth.data)
        cloth_points += [m @ v.co for v in bm.verts]
        edge_points += [m @ v.co for v in bm.verts if v.is_boundary]
        bm.free()
    near = KDTree(len(cloth_points))
    for i, p in enumerate(cloth_points):
        near.insert(p, i)
    near.balance()
    edges = KDTree(max(len(edge_points), 1))
    for i, p in enumerate(edge_points):
        edges.insert(p, i)
    edges.balance()
    verts, polys = [], []
    for cloth in cloths:
        cm = cloth.matrix_world
        base = len(verts)
        verts += [cm @ v.co for v in cloth.data.vertices]
        polys += [[base + i for i in poly.vertices] for poly in cloth.data.polygons]
    over = BVHTree.FromPolygons(verts, polys)
    m = body.matrix_world
    nm = m.to_3x3().inverted().transposed()
    keep = set()
    for v in body.data.vertices:
        p = m @ v.co
        covered = near.find(p)[2] < reach and (not edge_points or edges.find(p)[2] > margin)
        if covered:
            n = (nm @ v.normal).normalized()
            covered = (over.ray_cast(p, n, reach)[0] is not None
                       or over.ray_cast(p, -n, 0.01)[0] is not None)
        if not covered:
            keep.add(v.index)
    gone = len(body.data.vertices) - len(keep)
    keep_only(body, keep)
    return gone


PEOPLE_TEXTURES = ROOT / "assets" / "textures" / "people"


def save_textures(textures: dict[str, tuple[str, int]]) -> None:
    """Copies MakeHuman textures (CC0) into assets/textures/people/: name ->
    (path under MakeHuman's library, largest size in pixels). The extension
    of the name decides the format (.png keeps the alpha hair and lashes need).
    Use .png: Godot's importer rejects the JPEGs Blender writes (3 Dec 2026)."""
    for name, (src, size) in textures.items():
        img = bpy.data.images.load(str(LIBRARY / src))
        if img.size[0] > size:
            img.scale(size, size * img.size[1] // img.size[0])
        dest = PEOPLE_TEXTURES / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        img.filepath_raw = str(dest)
        img.file_format = "PNG" if dest.suffix == ".png" else "JPEG"
        img.save()
        print(f"  texture {name}: {img.size[0]} x {img.size[1]}")


def tidy_edges(obj: bpy.types.Object, iterations: int = 6, level_below: float | None = None,
               level_at: float = 0.0) -> None:
    """Smooths the open edges of a cut garment (a hem cut along the mesh's own
    edges zigzags): each boundary vertex moves toward the middle of its two
    neighbours along the edge. With `level_below`, the boundary vertices lower
    than that are first set level at `level_at` (a cuff, a hem)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    edge_verts = [v for v in bm.verts if v.is_boundary]
    if level_below is not None:
        for v in edge_verts:
            if v.co.z < level_below:
                v.co.z = level_at
    neighbours = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in edge_verts}
    for _ in range(iterations):
        moved = {v: (v.co + sum((n.co for n in ns), Vector())) / (1 + len(ns)) for v, ns in neighbours.items() if ns}
        for v, co in moved.items():
            if level_below is not None and v.co.z == level_at:
                co.z = level_at
            v.co = co
    bm.to_mesh(obj.data)
    bm.free()


def boundary_loops(bm: bmesh.types.BMesh) -> list[tuple[list, bool]]:
    """The mesh's open edges chained into loops: (vertices in order, closed).
    Open chains (a slit's end) are walked from an end."""
    nbrs: dict = {}
    for e in bm.edges:
        if e.is_boundary:
            a, b = e.verts
            nbrs.setdefault(a, []).append(b)
            nbrs.setdefault(b, []).append(a)
    seen, loops = set(), []
    for start in [v for v in nbrs if len(nbrs[v]) == 1] + list(nbrs):
        if start in seen:
            continue
        chain, prev, cur = [start], None, start
        seen.add(start)
        while True:
            nxt = [n for n in nbrs[cur] if n is not prev and n not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            chain.append(cur)
            seen.add(cur)
        loops.append((chain, len(chain) > 2 and chain[0] in nbrs[chain[-1]]))
    return loops


def pipe_edges(obj: bpy.types.Object, radius: float = 0.0025, sides: int = 6, min_verts: int = 4,
               skip=None) -> int:
    """A rolled hem on every open edge of a garment (neckline, cuffs, hems,
    slits): a thin tube along each, the cloth's edge running through it a
    little inside its middle, so the edge has thickness and a finished look
    instead of a paper sheet's. Each ring takes the weights of the edge
    vertex it is round. Call after the edges are tidied and before
    box_uvs(). `skip(points)` may leave a loop bare (an edge hidden under
    another piece). Returns how many loops were piped."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    deform = bm.verts.layers.deform.verify()
    loops = boundary_loops(bm)
    piped = 0
    for chain, closed in loops:
        if len(chain) < min_verts or (skip and skip([v.co.copy() for v in chain])):
            continue
        rings = []
        made = []
        n = len(chain)
        for i, v in enumerate(chain):
            a = chain[(i - 1) % n] if closed or i > 0 else v
            b = chain[(i + 1) % n] if closed or i < n - 1 else v
            t = (b.co - a.co)
            if t.length < 1e-9:
                t = Vector((1, 0, 0))
            t.normalize()
            nrm = v.normal - t * v.normal.dot(t)
            nrm = nrm.normalized() if nrm.length > 1e-6 else Vector((0, 0, 1))
            out = t.cross(nrm).normalized()
            # out points off the cloth when it points away from the edge's face
            face = next((f for f in v.link_faces), None)
            if face is not None and (face.calc_center_median() - v.co).dot(out) > 0:
                out = -out
            centre = v.co - out * radius * 0.6
            ring = []
            for k in range(sides):
                ang = 2 * math.pi * k / sides
                q = bm.verts.new(centre + (nrm * math.cos(ang) + out * math.sin(ang)) * radius)
                q[deform].clear()
                for g, w in v[deform].items():
                    q[deform][g] = w
                ring.append(q)
            rings.append(ring)
        count = n if closed else n - 1
        for i in range(count):
            r0, r1 = rings[i], rings[(i + 1) % n]
            for k in range(sides):
                f = bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
                f.smooth = True
                made.append(f)
        bmesh.ops.recalc_face_normals(bm, faces=made)
        piped += 1
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return piped


def box_uvs(obj: bpy.types.Object) -> None:
    """UVs box-projected in metres from the rest pose (1 UV unit = 1 m), so a
    tiling fabric keeps its size everywhere and does not swim when posed."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        axis = max(range(3), key=lambda i: abs(f.normal[i]))
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = ((c.y * (1 if f.normal.x > 0 else -1), c.z) if axis == 0 else
                           (c.x * (-1 if f.normal.y > 0 else 1), c.z) if axis == 1 else (c.x, c.y))
    bm.to_mesh(obj.data)
    bm.free()


def name_material(obj: bpy.types.Object, name: str, colour: tuple[float, float, float] = (0.8, 0.8, 0.8)) -> None:
    """One material slot, named for the Godot library (assets/materials/kit/<name>.tres).
    MPFB's own material is kept under that name (its textures show in
    previews); a part without one gets a plain `colour`."""
    mat = obj.data.materials[0] if len(obj.data.materials) and obj.data.materials[0] else None
    if mat is None:
        mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        mat.use_nodes = True
        mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colour, 1.0)
    mat.name = name
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def mouth_dark(body: bpy.types.Object, rig: bpy.types.Object, name: str, material: str) -> bpy.types.Object:
    """A dark ellipsoid behind the lips, on the head bone: an open mouth shows
    black, not the inside of the head. Call while the body still has its
    joint vertex groups (before strip_helpers)."""
    ids = in_group(body, "joint-mouth", 0.0)
    centre = sum((body.data.vertices[i].co for i in ids), Vector()) / len(ids)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.018, v.co.y * 0.026, v.co.z * 0.026)) + centre + Vector((0.0, 0.042, -0.01))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.vertex_groups.new(name="head").add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
    obj.modifiers.new("Armature", "ARMATURE").object = rig
    obj.parent = rig
    box_uvs(obj)
    name_material(obj, material, (0.01, 0.005, 0.005))
    return obj


def turn(armature: bpy.types.Object, bone: str, axis: tuple[float, float, float], degrees: float) -> None:
    """Turns a pose bone about an axis in the armature's space, on top of the
    pose it has; pose parents first, so children follow. The person faces -Y,
    so +X is their left: +degrees about X tips the top of a bone forward (a
    bow) and swings a hanging limb back; about Y, +degrees takes a left limb
    toward the body and a right one away from it."""
    pb = armature.pose.bones[bone]
    bpy.context.view_layer.update()
    head = pb.head.copy()
    r = Matrix.Translation(head) @ Quaternion(Vector(axis).normalized(), math.radians(degrees)).to_matrix().to_4x4() \
        @ Matrix.Translation(-head)
    pb.matrix = r @ pb.matrix
    bpy.context.view_layer.update()


def clear_pose(armature: bpy.types.Object) -> None:
    for pb in armature.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def key_pose(armature: bpy.types.Object, frame: int) -> None:
    for pb in armature.pose.bones:
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)


def export(objects: list[bpy.types.Object], path: pathlib.Path, *, animated: bool) -> None:
    """GLB of `objects` (an armature and the meshes it deforms, or static
    meshes): skins, blend shapes, and the armature's NLA tracks as animations.
    Material names only; Godot's import plugin puts in the library's."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    options = dict(export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_step=1,
                   export_def_bones=True) if animated else dict(export_animations=False)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_apply=False,
                              export_yup=True, export_image_format="NONE", export_materials="EXPORT",
                              export_cameras=False, export_lights=False, export_skins=animated,
                              export_morph=True, export_morph_normal=False, **options)
