"""Street tree: Poly Haven's CC0 jacaranda made game-ready.

Owner, 3 Dec 2026: "the trees need to be remodelled". No CC0 neem exists;
Poly Haven's jacaranda (common on Indian streets too) is the right tree but
comes at about 3.9 million triangles (every leaf modelled). This script makes
a street-prop version of it at a mature street tree's size:

  * the trunk and branches are the model's own, decimated;
  * the leaves are replaced by leaf cards: the densest clusters of the real
    leaves are rendered into a 2 x 2 atlas (their colour, darkened where the
    leaves shade each other, so a card has depth of its own), and three cards
    (two crossed upright, one tipped flat, for looking up into the crown)
    carry it wherever the source model has leaves.

Rework of 3 Dec 2026 (owner: "these trees dont look nice", and the leaves
should show the wind):
  * every card vertex gets a normal pointing out of the crown (per vertex, not
    per card), and Godot's tree_foliage.gdshader shades both faces of a card
    with it, so the canopy shades smoothly as one volume (before, neighbouring
    cards and the back faces of cards shaded differently: a patchwork);
  * cards are larger and overlap (fuller crown, fewer holes);
  * the atlas edges are no longer brightened (straight alpha was divided by
    alpha, as if premultiplied);
  * vertex colours carry data for the wind: r a random number per card
    (flutter phase, slight tint), g how much it flutters, b how open it is
    (1 at the crown's skin, less deep inside, where it is shaded darker).
  The trunk and branches take tree_bark.gdshader: the same wind bends the
  whole tree above 2.4 m (assets/shaders/tree_wind.gdshaderinc).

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
CELL_M = 0.55                # leaf-card grid (after scaling)
CARD_M = 1.15                # card size: leaves at their real size (2 x CLUSTER_R x SCALE)
MIN_LEAVES = 70              # leaf faces a cell needs to get cards
FLAT_CARD = 0.8              # the tipped card, relative to CARD_M
ATLAS_PX = 1024              # per cluster; the atlas is 2 x 2 of them
CLUSTER_R = 1.6              # metres (source scale) of leaves rendered per cluster
LOWEST_LEAVES = 2.9         # no cards lower than this (m): the source has a few low shoots that
                             # hung down to the compound wall and into the player's face
SHADE_MIN = 0.5              # darkest a leaf in a cluster render gets (in its neighbours' shade)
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


def dense_clusters(centres: np.ndarray, count: int, radius: float) -> list[np.ndarray]:
    """Centres of the `count` densest patches of the outer crown, well apart.

    Dense patches fill a card; the sparse ones the old atlas used left most of
    each card empty (holes in the crown)."""
    middle = centres.mean(axis=0)
    reach = np.linalg.norm((centres - middle)[:, :2], axis=1)
    outer = centres[reach > np.percentile(reach, 50)]
    keys, inverse, counts = np.unique(np.floor(outer / radius).astype(np.int64), axis=0,
                                      return_inverse=True, return_counts=True)
    inverse = inverse.ravel()
    picks: list[np.ndarray] = []
    for cell in np.argsort(-counts):
        centre = outer[inverse == cell].mean(axis=0)
        if all(np.linalg.norm(centre - p) > 3.0 * radius for p in picks):
            picks.append(centre)
        if len(picks) == count:
            break
    return picks


def render_tile(path: pathlib.Path) -> np.ndarray:
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(str(path))
    px = np.array(img.pixels[:], dtype=np.float32).reshape(ATLAS_PX, ATLAS_PX, 4)
    bpy.data.images.remove(img)
    path.unlink()
    return px


def render_atlas(leaves: bpy.types.Object) -> None:
    """Four dense clusters of real leaves, seen from outside the crown, into a 2 x 2 atlas.

    Each cluster is rendered twice: flat (the leaves' own colour) and lit by a
    sun from above with soft sky light, where leaves in their neighbours'
    shade come out darker. The tile is the flat colour times how lit each
    leaf is (relative to the best-lit leaves), so a card has depth of its own
    without the render's light direction showing."""
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = ATLAS_PX
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("AtlasSky")
    scene.world = world
    try:
        world.use_nodes = True
    except AttributeError:
        pass
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (0.6, 0.62, 0.65, 1.0)
    background.inputs["Strength"].default_value = 0.6
    sun = bpy.data.objects.new("AtlasSun", bpy.data.lights.new("AtlasSun", "SUN"))
    sun.data.energy = 3.0
    sun.data.angle = math.radians(10.0)
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("AtlasCam", bpy.data.cameras.new("AtlasCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = CLUSTER_R * 2.0
    source = leaves.data.materials[0]
    source.use_transparent_shadow = True
    unlit = unlit_leaf_material(source)
    centres = leaf_centres(leaves)
    middle = Vector(centres.mean(axis=0))
    tmp = kit.ROOT / "art_source" / "blender" / "trees"
    tmp.mkdir(parents=True, exist_ok=True)
    atlas = np.zeros((ATLAS_PX * 2, ATLAS_PX * 2, 4), dtype=np.float32)
    for k, pick in enumerate(dense_clusters(centres, 4, CLUSTER_R)):
        cluster = cluster_object(leaves, pick, CLUSTER_R)
        out = Vector(pick) - middle
        out.z = 0.0
        side = out.normalized() if out.length > 1e-3 else Vector((1.0, 0.0, 0.0))
        cam.location = side * 10.0          # the cluster is built about the origin
        cam.rotation_euler = (-side).to_track_quat("-Z", "Z").to_euler()
        light_dir = (-0.45 * side + Vector((0.0, 0.0, -1.0))).normalized()   # from above, a little from the front
        sun.rotation_euler = light_dir.to_track_quat("-Z", "Y").to_euler()
        for o in scene.objects:
            o.hide_render = o not in (cluster, cam, sun)
        lit = render_tile(tmp / f"_cluster_{k}_lit.png")
        cluster.data.materials[0] = unlit
        flat = render_tile(tmp / f"_cluster_{k}_flat.png")
        bpy.data.objects.remove(cluster)
        lum_lit = lit[..., :3].mean(axis=-1)
        lum_flat = flat[..., :3].mean(axis=-1)
        light = lum_lit / np.maximum(lum_flat, 0.02)
        solid = flat[..., 3] > 0.5
        if solid.any():
            light = light / max(float(np.percentile(light[solid], 90)), 1e-3)
        # Best-lit leaves keep their colour; the most shaded get SHADE_MIN of it.
        light = SHADE_MIN + (1.0 - SHADE_MIN) * np.clip(light, 0.0, 1.0) ** 0.7
        tile = flat.copy()
        tile[..., :3] = flat[..., :3] * light[..., None]
        row, col = divmod(k, 2)
        atlas[row * ATLAS_PX:(row + 1) * ATLAS_PX, col * ATLAS_PX:(col + 1) * ATLAS_PX] = tile
        print(f"  cluster {k}: {solid.mean() * 100:.0f}% of the tile is leaf")
    # Fill the clear pixels with the leaves' mean colour so mipmaps don't darken
    # the cut-out edges. (The render's alpha is straight, not premultiplied: the
    # colour of a part-covered pixel is kept as it is.)
    rgb, alpha = atlas[..., :3], atlas[..., 3:]
    mean = (rgb * alpha).sum(axis=(0, 1)) / max(float(alpha.sum()), 1.0)
    atlas[..., :3] = np.clip(np.where(alpha > 0.02, rgb, mean), 0.0, 1.0)
    out_img = bpy.data.images.new("tree_leaf_cards_albedo", ATLAS_PX * 2, ATLAS_PX * 2, alpha=True)
    out_img.pixels = atlas.ravel()
    ATLAS.parent.mkdir(parents=True, exist_ok=True)
    out_img.filepath_raw = str(ATLAS)
    out_img.file_format = "PNG"
    out_img.save()
    for o in (cam, sun):
        bpy.data.objects.remove(o)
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
    """Cards wherever the scaled source has leaves, UVs on one atlas tile each.

    Per cell: two upright cards crossed at right angles, and one tipped nearly
    flat (seen from below, when the player looks up into the crown). Normals
    point out of the crown at every vertex, so the canopy shades smoothly as
    one volume. Vertex colour: r random (per card), g flutter, b openness."""
    centres = leaf_centres(leaves)
    cells: dict[tuple, list] = {}
    for c in centres:
        cells.setdefault(tuple(np.floor(c / CELL_M).astype(int)), []).append(c)
    lo, hi = np.percentile(centres, 2, axis=0), np.percentile(centres, 98, axis=0)
    crown = Vector((lo + hi) / 2)
    radii = Vector(np.maximum((hi - lo) / 2, 0.5))

    def depth(p: Vector) -> float:
        """0 at the crown's centre, 1 at its skin (ellipsoid)."""
        d = p - crown
        return math.sqrt((d.x / radii.x) ** 2 + (d.y / radii.y) ** 2 + (d.z / radii.z) ** 2)

    def outward(p: Vector) -> Vector:
        d = p - crown
        n = Vector((d.x / radii.x ** 2, d.y / radii.y ** 2, d.z / radii.z ** 2))
        return (n.normalized() + Vector((0.0, 0.0, 0.35))).normalized()

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    colour = bm.loops.layers.float_color.new("WindData")
    normals = []
    count = 0
    for key, members in sorted(cells.items()):
        if len(members) < MIN_LEAVES:
            continue
        centre = Vector(np.mean(members, axis=0))
        if centre.z < LOWEST_LEAVES:
            continue
        openness = min(max((depth(centre) - 0.3) / 0.65, 0.0), 1.0)
        yaw = rng.uniform(0, math.pi)
        planes = [Matrix.Rotation(yaw + turn, 3, "Z") @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 3, "X")
                  for turn in (0.0, math.pi / 2)]
        planes.append(Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z")
                      @ Matrix.Rotation(math.pi / 2 - rng.uniform(0.25, 0.5), 3, "X"))
        for i, rot in enumerate(planes):
            tile = rng.randrange(4)
            u0, v0 = (tile % 2) * 0.5, (1 - tile // 2) * 0.5      # image row 0 is the bottom
            half = CARD_M * (FLAT_CARD if i == 2 else 1.0) * rng.uniform(0.85, 1.15) / 2
            corners = [rot @ Vector((x * half, 0.0, z * half)) + centre for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            face = bm.faces.new([bm.verts.new(c) for c in corners])
            data = (rng.random(), 0.35 + 0.65 * openness, 0.35 + 0.65 * openness, 1.0)
            for loop, (du, dv) in zip(face.loops, ((0, 0), (0.5, 0), (0.5, 0.5), (0, 0.5))):
                loop[uv_layer].uv = (u0 + du, v0 + dv)
                loop[colour] = data
                normals.append(outward(loop.vert.co))
            face.smooth = True
        count += 1
    mesh = bpy.data.meshes.new(f"{PIECE}_Canopy_Detail")
    bm.to_mesh(mesh)
    bm.free()
    mesh.normals_split_custom_set(normals)
    mesh.color_attributes.active_color = mesh.color_attributes["WindData"]
    mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
    mesh.materials.append(kit.material(CARD_MATERIAL))
    obj = bpy.data.objects.new(mesh.name, mesh)
    coll.objects.link(obj)
    print(f"  {count} leaf-card clusters ({count * 6} triangles)")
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
    kit.export_glb(objects, GLB, export_vertex_color="ACTIVE")
    for o in objects:
        o.data.calc_loop_triangles()
        vs = [v.co for v in o.data.vertices]
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, "
              f"x {min(v.x for v in vs):.2f}..{max(v.x for v in vs):.2f}, y {min(v.y for v in vs):.2f}..{max(v.y for v in vs):.2f}, "
              f"z {min(v.z for v in vs):.2f}..{max(v.z for v in vs):.2f}")
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("TREE DONE")


if __name__ == "__main__":
    main()
