"""Street tree: Poly Haven's CC0 jacaranda made game-ready.

Owner, 3 Dec 2026: "the trees need to be remodelled". No CC0 neem exists;
Poly Haven's jacaranda (common on Indian streets too) is the right tree but
comes at about 3.9 million triangles (every leaf modelled). This script makes
a street-prop version of it at a mature street tree's size:

  * the trunk and branches are the model's own, decimated;
  * the leaves are replaced by leaf cards: clusters of the real leaves are
    rendered (albedo and alpha, no lighting) into a 2 x 2 atlas, and crossed
    cards carry it wherever the source model has leaves, with normals turned
    out from the crown so the canopy shades as one volume.

Run from the project root (after python tools/models/fetch_polyhaven_models.py urban):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup \
      --python tools/blender/build_tree.py

Outputs:
  assets/models/trees/Tree_Jacaranda.glb
      Tree_Jacaranda_COL               the trunk: seen, and it collides (trimesh)
      Tree_Jacaranda_Branches_Detail   branches (visual only, overhead)
      Tree_Jacaranda_Canopy_Detail     leaf cards (visual only, overhead)
  assets/textures/tree_leaf_cards/tree_leaf_cards_albedo.png   the card atlas
  art_source/blender/trees/trees.blend
Spec: tests/specs/trees_kit.json.
"""
import math
import pathlib
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "models"))
import kit_lib as kit  # noqa: E402
from fetch_polyhaven_models import SOURCES  # noqa: E402

ASSET = "jacaranda_tree"
PIECE = "Tree_Jacaranda"
SCALE = 0.36                 # 24 x 18 x 20 m source -> about 8.7 x 6.5 x 7.1 m
TRUNK_TRIS = 7000
BRANCH_TRIS = 14000
CELL_M = 0.42                # leaf-card grid (after scaling)
CARD_M = 0.78                # card size
MIN_LEAVES = 40              # leaf faces a cell needs to get a card
ATLAS_PX = 1024              # per cluster; the atlas is 2 x 2 of them
CLUSTER_R = 1.4              # metres (source scale) of leaves rendered per cluster
CARD_MATERIAL = "tree_leaf_cards"
GLB = kit.ROOT / "assets" / "models" / "trees" / f"{PIECE}.glb"
ATLAS = kit.ROOT / "assets" / "textures" / CARD_MATERIAL / f"{CARD_MATERIAL}_albedo.png"
BLEND = kit.ROOT / "art_source" / "blender" / "trees" / "trees.blend"
rng = random.Random(307)


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[0]


def import_source() -> dict[str, bpy.types.Object]:
    """The model joined, transforms applied, split by material."""
    bpy.ops.import_scene.gltf(filepath=str(SOURCES / ASSET / f"{ASSET}.gltf"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    select_only(meshes)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = {}
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and o.data.materials:
            parts[o.data.materials[0].name.split(".")[0].replace(f"{ASSET}_", "")] = o
    return parts       # "trunk", "branches", "leaves"


def leaf_centres(leaves: bpy.types.Object) -> np.ndarray:
    n = len(leaves.data.polygons)
    centres = np.empty(n * 3, dtype=np.float32)
    leaves.data.polygons.foreach_get("center", centres)
    return centres.reshape(n, 3)


def cluster_object(leaves: bpy.types.Object, centre: np.ndarray, radius: float) -> bpy.types.Object:
    """A new object of the leaf faces within `radius` of `centre`, with their UVs."""
    me = leaves.data
    centres = leaf_centres(leaves)
    keep = np.nonzero(np.linalg.norm(centres - centre, axis=1) < radius)[0]
    loop_start = np.empty(len(me.polygons), dtype=np.int32)
    loop_total = np.empty(len(me.polygons), dtype=np.int32)
    me.polygons.foreach_get("loop_start", loop_start)
    me.polygons.foreach_get("loop_total", loop_total)
    loop_vert = np.empty(len(me.loops), dtype=np.int32)
    me.loops.foreach_get("vertex_index", loop_vert)
    co = np.empty(len(me.vertices) * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    uv = np.empty(len(me.loops) * 2, dtype=np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    verts, faces, uvs = [], [], []
    for p in keep:
        s, t = loop_start[p], loop_total[p]
        face = []
        for li in range(s, s + t):
            face.append(len(verts))
            verts.append(co[loop_vert[li]] - centre)
            uvs.append(uv[li])
        faces.append(face)
    mesh = bpy.data.meshes.new("LeafCluster")
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.array(uvs, dtype=np.float32).ravel())
    mesh.materials.append(me.materials[0])
    obj = bpy.data.objects.new("LeafCluster", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def unlit_leaf_material(source: bpy.types.Material) -> bpy.types.Material:
    """Emission of the leaves' albedo, cut out by its alpha: renders flat colour."""
    image = next(n.image for n in source.node_tree.nodes if n.type == "TEX_IMAGE" and n.image
                 and "diff" in n.image.name.lower())
    mat = bpy.data.materials.new("LeafUnlit")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    emit = nodes.new("ShaderNodeEmission")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    mix = nodes.new("ShaderNodeMixShader")
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(tex.outputs["Color"], emit.inputs["Color"])
    links.new(tex.outputs["Alpha"], mix.inputs["Fac"])
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(emit.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    return mat


def render_atlas(leaves: bpy.types.Object) -> None:
    """Four clusters of real leaves, seen from the side, into a 2 x 2 atlas."""
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = ATLAS_PX
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("AtlasCam", bpy.data.cameras.new("AtlasCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = CLUSTER_R * 2.0
    unlit = unlit_leaf_material(leaves.data.materials[0])
    centres = leaf_centres(leaves)
    middle = centres.mean(axis=0)
    # Clusters from the outer crown (where a card stands), spread round the tree.
    reach = np.linalg.norm((centres - middle)[:, :2], axis=1)
    outer = np.nonzero(reach > np.percentile(reach, 70))[0]
    tiles = []
    tmp = kit.ROOT / "art_source" / "blender" / "trees"
    tmp.mkdir(parents=True, exist_ok=True)
    for k in range(4):
        pick = centres[outer[rng.randrange(len(outer))]]
        cluster = cluster_object(leaves, pick, CLUSTER_R)
        cluster.data.materials[0] = unlit
        side = Vector((math.cos(k * 1.7), math.sin(k * 1.7), 0.0))
        cam.location = side * 10.0
        cam.rotation_euler = (-side).to_track_quat("-Z", "Z").to_euler()
        for o in scene.objects:
            o.hide_render = o not in (cluster, cam)
        path = tmp / f"_cluster_{k}.png"
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        tiles.append(path)
        bpy.data.objects.remove(cluster)
    atlas = np.zeros((ATLAS_PX * 2, ATLAS_PX * 2, 4), dtype=np.float32)
    for k, path in enumerate(tiles):
        img = bpy.data.images.load(str(path))
        px = np.array(img.pixels[:], dtype=np.float32).reshape(ATLAS_PX, ATLAS_PX, 4)
        row, col = divmod(k, 2)
        atlas[row * ATLAS_PX:(row + 1) * ATLAS_PX, col * ATLAS_PX:(col + 1) * ATLAS_PX] = px
        bpy.data.images.remove(img)
        path.unlink()
    # Bleed colour into the clear pixels so cut-out edges don't go dark.
    rgb, alpha = atlas[..., :3], atlas[..., 3:]
    mean = (rgb * alpha).sum(axis=(0, 1)) / max(alpha.sum(), 1.0)
    atlas[..., :3] = np.where(alpha > 0.02, rgb / np.maximum(alpha, 1e-3) * (alpha > 0.02), mean)
    atlas[..., :3] = np.clip(atlas[..., :3], 0.0, 1.0)
    out = bpy.data.images.new("tree_leaf_cards_albedo", ATLAS_PX * 2, ATLAS_PX * 2, alpha=True)
    out.pixels = atlas.ravel()
    ATLAS.parent.mkdir(parents=True, exist_ok=True)
    out.filepath_raw = str(ATLAS)
    out.file_format = "PNG"
    out.save()
    bpy.data.objects.remove(cam)
    for o in scene.objects:
        o.hide_render = False


def decimate(obj: bpy.types.Object, target_tris: int) -> None:
    obj.data.calc_loop_triangles()
    ratio = min(1.0, target_tris / max(len(obj.data.loop_triangles), 1))
    mod = obj.modifiers.new("Decimate", "DECIMATE")
    mod.ratio = ratio
    select_only([obj])
    bpy.ops.object.modifier_apply(modifier=mod.name)


def clean(obj: bpy.types.Object) -> None:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-6)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()


def leaf_cards(leaves: bpy.types.Object, coll) -> bpy.types.Object:
    """Crossed cards wherever the scaled source has leaves, UVs on one atlas tile each."""
    centres = leaf_centres(leaves)
    cells: dict[tuple, list] = {}
    for c in centres:
        cells.setdefault(tuple(np.floor(c / CELL_M).astype(int)), []).append(c)
    crown = centres.mean(axis=0)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    normals = []
    count = 0
    for key, members in sorted(cells.items()):
        if len(members) < MIN_LEAVES:
            continue
        centre = Vector(np.mean(members, axis=0))
        tile = rng.randrange(4)
        u0, v0 = (tile % 2) * 0.5, (1 - tile // 2) * 0.5      # image row 0 is the bottom
        yaw = rng.uniform(0, math.pi)
        out = (centre - Vector(crown) + Vector((0, 0, 0.8))).normalized()
        for turn in (0.0, math.pi / 2):
            rot = Matrix.Rotation(yaw + turn, 3, "Z") @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 3, "X")
            half = CARD_M * rng.uniform(0.85, 1.15) / 2
            corners = [rot @ Vector((x * half, 0.0, z * half)) + centre for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            verts = [bm.verts.new(c) for c in corners]
            face = bm.faces.new(verts)
            for loop, (du, dv) in zip(face.loops, ((0, 0), (0.5, 0), (0.5, 0.5), (0, 0.5))):
                loop[uv_layer].uv = (u0 + du, v0 + dv)
                normals.append(out)
            face.smooth = True
        count += 1
    mesh = bpy.data.meshes.new(f"{PIECE}_Canopy_Detail")
    bm.to_mesh(mesh)
    bm.free()
    mesh.normals_split_custom_set(normals)
    mesh.materials.append(kit.material(CARD_MATERIAL))
    obj = bpy.data.objects.new(mesh.name, mesh)
    coll.objects.link(obj)
    print(f"  {count} leaf-card clusters ({count * 4} triangles)")
    return obj


def main() -> None:
    kit.reset_scene()
    parts = import_source()
    for o in parts.values():
        o.data.transform(Matrix.Scale(SCALE, 4))
    # Pivot: the trunk's foot, on the ground.
    trunk = parts["trunk"]
    zs = [v.co.z for v in trunk.data.vertices]
    foot_z = min(zs)
    foot = [v.co for v in trunk.data.vertices if v.co.z < foot_z + 0.3]
    shift = Vector((-sum(v.x for v in foot) / len(foot), -sum(v.y for v in foot) / len(foot), -foot_z))
    for o in parts.values():
        o.data.transform(Matrix.Translation(shift))
    # The atlas comes from the leaves at source size (crisper, as modelled).
    leaves = parts["leaves"]
    leaves.data.transform(Matrix.Scale(1.0 / SCALE, 4))
    render_atlas(leaves)
    leaves.data.transform(Matrix.Scale(SCALE, 4))
    coll = kit.collection(f"Trees/{PIECE}")
    cards = leaf_cards(leaves, coll)
    bpy.data.objects.remove(leaves)
    pieces = [(parts["trunk"], f"{PIECE}_COL", TRUNK_TRIS), (parts["branches"], f"{PIECE}_Branches_Detail", BRANCH_TRIS)]
    objects = []
    for obj, name, tris in pieces:
        decimate(obj, tris)
        clean(obj)
        obj.name = obj.data.name = name
        mat_name = obj.data.materials[0].name.split(".")[0]
        obj.data.materials.clear()
        obj.data.materials.append(kit.material(mat_name))
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        coll.objects.link(obj)
        objects.append(obj)
    objects.append(cards)
    GLB.parent.mkdir(parents=True, exist_ok=True)
    kit.export_glb(objects, GLB)
    for o in objects:
        o.data.calc_loop_triangles()
        vs = [v.co for v in o.data.vertices]
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, "
              f"x {min(v.x for v in vs):.2f}..{max(v.x for v in vs):.2f}, y {min(v.y for v in vs):.2f}..{max(v.y for v in vs):.2f}, "
              f"z {min(v.z for v in vs):.2f}..{max(v.z for v in vs):.2f}")
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("TREE DONE")


main()
