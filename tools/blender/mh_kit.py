"""MetaHuman people for The Last Tenant: the Blender half of the pipeline
(owner, 12 Dec 2026: "build the characters from scratch ... as realistic as
possible"; MetaHuman chosen). tools/unreal/build_characters.py makes each
character in MetaHuman Creator and exports it to art_source/metahuman/<key>/:

    fbx/<Key>_Head.fbx, <Key>_Body.fbx   skeletal meshes, LODs, UE units (cm)
    textures/T_Face_*.png, T_Body_*.png  the 4K skin maps (materials export)
    dcc/<Key>/Maps/*.png                 the DCC package's maps (2K; its body
                                         base colour carries the skin tone)
    grooms/<Groom>/...                   card meshes and atlases, authored on
                                         grooms/MH_Groom_Head.fbx (the archetype
                                         head: same topology as every head LOD0)
    anim/AS_MH_*.fbx                     MetaHuman's locomotion clips

This module turns that into one game character: one armature (the body's 341
bones and the two eyes), the head reskinned to it with its expressions baked
as shape keys, hair and brows fitted to the head, skin maps composited, the
clips put on the armature as NLA tracks. Build scripts (build_protagonist.py,
build_maya.py, ...) add clothes, poses and export.

Blender axes after import: the person faces -Y, feet on z = 0, metres (the
same as the MakeHuman people before, so stand_in_man.gd and the scenes that
turn the model round keep working).
"""
import math
import pathlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = pathlib.Path(__file__).resolve().parents[2]
EXPORTS = ROOT / "art_source" / "metahuman"
PEOPLE_TEXTURES = ROOT / "assets" / "textures" / "people"

# Head mesh material slots as MetaHuman exports them (identified 12 Dec 2026
# from their bones and bounds): 0 skin, 1 teeth and tongue, 2 saliva, 3 left
# eye, 4 right eye, 5 eye shell (occlusion), 6 eyelashes, 7 tear line,
# 8 eye edge (cartilage). 9.. are empty.
HEAD_SLOTS = {0: "skin", 1: "teeth", 2: "saliva", 3: "eye_l", 4: "eye_r", 5: "eyeshell",
              6: "lashes", 7: "tearline", 8: "eyeedge"}
EYE_BONES = {"eye_l": "FACIAL_L_Eye", "eye_r": "FACIAL_R_Eye"}


def start() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30


def import_fbx(path: pathlib.Path) -> list[bpy.types.Object]:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), use_custom_normals=True, ignore_leaf_bones=False,
                             automatic_bone_orientation=False, use_anim=True)
    return [o for o in bpy.data.objects if o not in before]


def _apply_all(objs: list[bpy.types.Object]) -> None:
    """Applies location, rotation and scale to objs, parents first."""
    for o in objs:
        if o.parent is not None and o.parent not in objs:
            world = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = world
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def load_skeletal(path: pathlib.Path, keep_lods: tuple[int, ...]) -> tuple[bpy.types.Object, dict[int, bpy.types.Object]]:
    """A MetaHuman skeletal mesh FBX as an armature (named for the file) and
    the LOD meshes asked for, in metres, transforms applied. Drops the FBX's
    empties and the other LODs."""
    objs = import_fbx(path)
    arm = next(o for o in objs if o.type == "ARMATURE")
    meshes = [o for o in objs if o.type == "MESH"]
    empties = [o for o in objs if o.type == "EMPTY"]
    lods = {}
    for o in meshes:
        lod = int(o.name.rsplit("LOD", 1)[1].split(".")[0])
        if lod in keep_lods:
            lods[lod] = o
        else:
            bpy.data.objects.remove(o)
    world = arm.matrix_world.copy()
    arm.parent = None
    arm.matrix_world = world
    for o in empties:
        bpy.data.objects.remove(o)
    _apply_all([arm, *lods.values()])
    for o in lods.values():
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.object = arm
    arm.name = path.stem + "_Rig"
    return arm, lods


def load_static(path: pathlib.Path) -> bpy.types.Object:
    objs = import_fbx(path)
    mesh = next(o for o in objs if o.type == "MESH")
    world = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.matrix_world = world
    for m in list(mesh.modifiers):
        mesh.modifiers.remove(m)
    for o in [o for o in objs if o is not mesh]:
        bpy.data.objects.remove(o)
    _apply_all([mesh])
    return mesh


# --- Head and body on one armature -------------------------------------------------

def kept_ancestor(bone: bpy.types.Bone, keep: set[str]) -> str:
    b = bone
    while b is not None and b.name not in keep:
        b = b.parent
    return b.name if b is not None else ""


def merge_weights(obj: bpy.types.Object, mapping: dict[str, str]) -> None:
    """Moves each vertex group's weights onto mapping[group] (adding), then
    removes the groups mapped elsewhere."""
    groups = {g.name: g for g in obj.vertex_groups}
    by_index = {g.index: g.name for g in obj.vertex_groups}
    adds: dict[str, dict[int, float]] = {}
    for v in obj.data.vertices:
        for ge in v.groups:
            src = by_index[ge.group]
            dst = mapping.get(src, src)
            if dst != src and ge.weight > 0.0:
                adds.setdefault(dst, {}).setdefault(v.index, 0.0)
                adds[dst][v.index] += ge.weight
    for dst, weights in adds.items():
        group = groups.get(dst) or obj.vertex_groups.new(name=dst)
        for index, w in weights.items():
            group.add([index], w, "ADD")
    for src, dst in mapping.items():
        if dst != src and src in groups:
            obj.vertex_groups.remove(groups[src])


def add_eye_bones(body_rig: bpy.types.Object, head_rig: bpy.types.Object) -> None:
    """The two eye joints, copied from the head's armature under the body's
    head bone (the eyes turn on them; everything else in the face is baked)."""
    rest = {name: (head_rig.data.bones[name].head_local.copy(), head_rig.data.bones[name].tail_local.copy(),
                   head_rig.data.bones[name].matrix_local.copy()) for name in EYE_BONES.values()}
    bpy.context.view_layer.objects.active = body_rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, matrix) in rest.items():
        eb = body_rig.data.edit_bones.new(name)
        eb.head, eb.tail = head, tail
        eb.matrix = matrix
        eb.parent = body_rig.data.edit_bones["head"]
        eb.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")


def onto_body(head: bpy.types.Object, head_rig: bpy.types.Object, body_rig: bpy.types.Object) -> None:
    """Reskins the head mesh from the face rig (874 joints) to the body's
    armature: every facial joint's weight goes to its nearest ancestor the
    body has (head, neck_02, ...), the eyes to the eye bones. Call after the
    expressions are baked (they need the face rig)."""
    keep = {b.name for b in body_rig.data.bones}
    mapping = {}
    for b in head_rig.data.bones:
        if b.name in keep:
            continue
        name = b.name
        if "_L_Eye" in name or "_L_Pupil" in name or "L_EyeParallel" in name:
            mapping[name] = EYE_BONES["eye_l"] if name.startswith("FACIAL_L_Eye") and "lid" not in name.lower() and "lash" not in name.lower() and "sack" not in name.lower() else kept_ancestor(b, keep)
        elif "_R_Eye" in name or "_R_Pupil" in name or "R_EyeParallel" in name:
            mapping[name] = EYE_BONES["eye_r"] if name.startswith("FACIAL_R_Eye") and "lid" not in name.lower() and "lash" not in name.lower() and "sack" not in name.lower() else kept_ancestor(b, keep)
        else:
            mapping[name] = kept_ancestor(b, keep)
    for side, bone in EYE_BONES.items():
        lr = "L" if side == "eye_l" else "R"
        for extra in (f"FACIAL_{lr}_Pupil", f"FACIAL_{lr}_EyeParallel"):
            if extra in mapping:
                mapping[extra] = bone
    merge_weights(head, mapping)
    for m in head.modifiers:
        if m.type == "ARMATURE":
            m.object = body_rig
    world = head.matrix_world.copy()
    head.parent = body_rig
    head.matrix_world = world


# --- Expressions as shape keys --------------------------------------------------

def rotate_world(rig: bpy.types.Object, bone: str, axis: Vector, degrees: float, pivot: Vector | None = None) -> None:
    """Turns a pose bone about a world axis through its head (or pivot)."""
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    m = rig.matrix_world
    centre = m.inverted() @ (pivot if pivot is not None else m @ pb.head)
    ax = (m.inverted().to_3x3() @ axis).normalized()
    r = (Matrix.Translation(centre) @ Matrix.Rotation(math.radians(degrees), 4, ax) @ Matrix.Translation(-centre))
    pb.matrix = r @ pb.matrix
    bpy.context.view_layer.update()


def move_world(rig: bpy.types.Object, bone: str, offset: Vector) -> None:
    pb = rig.pose.bones[bone]
    m = pb.matrix.copy()
    m.translation += rig.matrix_world.inverted().to_3x3() @ offset
    pb.matrix = m
    bpy.context.view_layer.update()


def clear_pose(rig: bpy.types.Object) -> None:
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def evaluated_coords(obj: bpy.types.Object) -> np.ndarray:
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    return co.reshape(-1, 3)


def bake_shape(obj: bpy.types.Object, name: str) -> None:
    """The armature's current pose of obj as a shape key (object space)."""
    co = evaluated_coords(obj)
    if obj.data.shape_keys is None:
        obj.shape_key_add(name="Basis", from_mix=False)
    key = obj.shape_key_add(name=name, from_mix=False)
    key.data.foreach_set("co", co.ravel())
    key.value = 0.0


# --- Grooms fitted to the head ---------------------------------------------------

def _slot_vertex_uv(obj: bpy.types.Object, slot: int) -> dict[int, tuple[float, float]]:
    out = {}
    layer = obj.data.uv_layers[0].data
    for p in obj.data.polygons:
        if p.material_index == slot:
            for li in p.loop_indices:
                out.setdefault(obj.data.loops[li].vertex_index, tuple(layer[li].uv))
    return out


def head_correspondence(archetype: bpy.types.Object, head_lod0: bpy.types.Object) -> list[tuple[int, int]]:
    """(archetype vertex, head vertex) pairs over the skin. The FBX exports
    number the vertices differently (index matching exploded the hair, 12
    Dec 2026), but every MetaHuman head shares the archetype's UVs: matched
    by UV, the skin's 24414 vertices pair exactly (gap 0)."""
    from mathutils.kdtree import KDTree
    ua, uh = _slot_vertex_uv(archetype, 0), _slot_vertex_uv(head_lod0, 0)
    keys = list(uh)
    kd = KDTree(len(keys))
    for i, v in enumerate(keys):
        kd.insert((*uh[v], 0.0), i)
    kd.balance()
    pairs, worst = [], 0.0
    for v, uv in ua.items():
        _, i, gap = kd.find((*uv, 0.0))
        pairs.append((v, keys[i]))
        worst = max(worst, gap)
    if worst > 1e-4:
        raise RuntimeError(f"head UVs do not match the archetype's (worst gap {worst})")
    return pairs


def _world_coords(obj: bpy.types.Object) -> np.ndarray:
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    return (np.c_[co, np.ones(len(co))] @ np.array(obj.matrix_world).T)[:, :3]


def _median_distance(points: np.ndarray, verts: np.ndarray, polys: list) -> float:
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons([tuple(v) for v in verts], polys)
    d = [tree.find_nearest(tuple(p))[3] for p in points[:: max(1, len(points) // 2000)]]
    return float(np.median(d))


def fit_to_head(cards_list: list[bpy.types.Object], archetype: bpy.types.Object, head_lod0: bpy.types.Object) -> dict[str, str]:
    """Moves groom cards onto this character's head. Cards are authored on
    MetaHuman's archetype head, but not all in one place (measured 12 Dec
    2026): the hair's cards sit 13 cm above the exported archetype (on it
    once it is moved by the mean offset to the character's head), the
    brows' on the archetype as exported. So each card mesh is bound
    (Surface Deform) to whichever of the two its points lie closer to, and
    that archetype's skin is then set to the head's vertices, paired by UV.
    Returns {cards: "moved" | "exported"}."""
    pairs = head_correspondence(archetype, head_lod0)
    A, H = _world_coords(archetype), _world_coords(head_lod0)
    ia = np.array([a for a, _ in pairs])
    ih = np.array([b for _, b in pairs])
    offset = (H[ih] - A[ia]).mean(axis=0)
    skin_polys = [list(p.vertices) for p in archetype.data.polygons if p.material_index == 0]
    targets = {}
    for label, shift in (("exported", np.zeros(3)), ("moved", offset)):
        target = archetype.copy()
        target.data = archetype.data.copy()
        target.modifiers.clear()
        bpy.context.scene.collection.objects.link(target)
        bm = bmesh.new()
        bm.from_mesh(target.data)
        # FACES_ONLY keeps every vertex (and its index): the pairs still apply.
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != 0], context="FACES_ONLY")
        bm.to_mesh(target.data)
        bm.free()
        inv = np.array(target.matrix_world.inverted())
        start_pts = A + shift
        target.data.vertices.foreach_set("co", (np.c_[start_pts, np.ones(len(A))] @ inv.T)[:, :3].ravel())
        target.data.update()
        final = start_pts.copy()
        final[ia] = H[ih]
        targets[label] = (target, start_pts, final, inv)
    chosen = {}
    for cards in cards_list:
        pts = _world_coords(cards)
        dist = {label: _median_distance(pts, start, skin_polys) for label, (_, start, _, _) in targets.items()}
        label = min(dist, key=dist.get)
        chosen[cards.name] = label
        print(f"  groom {cards.name}: {dist['exported'] * 100:.1f} cm off the exported archetype, "
              f"{dist['moved'] * 100:.1f} cm off the moved one: {label}")
        mod = cards.modifiers.new("Fit", "SURFACE_DEFORM")
        mod.target = targets[label][0]
        bpy.context.view_layer.objects.active = cards
        bpy.ops.object.surfacedeform_bind(modifier=mod.name)
        if not mod.is_bound:
            raise RuntimeError(f"{cards.name}: surface deform did not bind")
    for target, _, final, inv in targets.values():
        target.data.vertices.foreach_set("co", (np.c_[final, np.ones(len(final))] @ inv.T)[:, :3].ravel())
        target.data.update()
    bpy.context.view_layer.update()
    for cards in cards_list:
        bpy.context.view_layer.objects.active = cards
        bpy.ops.object.modifier_apply(modifier="Fit")
    for target, *_ in targets.values():
        bpy.data.objects.remove(target)
    return chosen


def bind_rigid(obj: bpy.types.Object, rig: bpy.types.Object, bone: str) -> None:
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    obj.vertex_groups.new(name=bone).add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    world = obj.matrix_world.copy()
    obj.parent = rig
    obj.matrix_world = world


# --- Mesh helpers --------------------------------------------------------------

def split_slots(obj: bpy.types.Object, slots: dict[int, str]) -> dict[str, bpy.types.Object]:
    """Separates obj by material slot; returns {slot name: object}. Empty
    slots are skipped."""
    out = {}
    for index, name in slots.items():
        polys = [p.index for p in obj.data.polygons if p.material_index == index]
        if not polys:
            continue
        part = obj.copy()
        part.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(part)
        bm = bmesh.new()
        bm.from_mesh(part.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != index], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(part.data)
        bm.free()
        part.name = part.data.name = f"{obj.name}_{name}"
        out[name] = part
    bpy.data.objects.remove(obj)
    return out


def name_material(obj: bpy.types.Object, name: str) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.material_index = 0
    return mat


def drop_unused_groups(obj: bpy.types.Object) -> None:
    used = set()
    for v in obj.data.vertices:
        for g in v.groups:
            if g.weight > 0.0:
                used.add(g.group)
    # Blender renumbers higher groups after each deletion. Keep the
    # original indices in `used` valid until their groups have been checked.
    for g in reversed(list(obj.vertex_groups)):
        if g.index not in used:
            obj.vertex_groups.remove(g)


def weld(obj: bpy.types.Object, dist: float = 1e-5) -> int:
    """Merges the vertices Unreal's FBX splits along UV seams (UVs live on
    the face corners, so they survive), then drops the imported custom
    normals for plain smooth shading. Returns how many vertices went."""
    before = len(obj.data.vertices)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=dist)
    bm.to_mesh(obj.data)
    bm.free()
    if obj.data.has_custom_normals:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for p in obj.data.polygons:
        p.use_smooth = True
    return before - len(obj.data.vertices)
