"""Shared helpers for building The Last Tenant kit assets in Blender.

Conventions (see docs/blender_pipeline.md):
  * 1 Blender unit = 1 m. Blender Z is up; the glTF exporter converts to Godot Y-up.
  * Pieces extend +X (width), +Z (up) and +Y (depth/"behind") from their pivot,
    so in Godot they extend +X, +Y and -Z, with the front face at z = 0 facing +Z.
  * Geometry is built from axis-aligned boxes; coincident internal faces between
    boxes are removed so the result is a clean shell.
  * UVs are box-projected in metres (1 UV unit = 1 m).
  * Materials only need the right NAME; Godot swaps in the shared library
    material on import. Blender materials load the same textures for preview.
  * Collision naming: "Name_COL" (collision from the visible mesh),
    "Name_Collision_COLONLY" (simplified invisible collider for "Name"),
    "Name_Proxy_COLONLY" (deliberate stand-in such as a stair ramp or kerb ramp),
    "Name_Detail" (small visual-only detail, no collision: e.g. a manhole cover
    5 mm proud of the road; tagged visual_only on import so the audit knows).
"""
import pathlib

import bmesh
import bpy
from mathutils import Vector

ROOT = pathlib.Path(__file__).resolve().parents[2]
TEXTURES = ROOT / "assets" / "textures"
TEXTURE_SIZE_M = 2.0  # Poly Haven sets are ~2 m; matches the Godot materials.

# Faces of a box, by outward normal.
PX, NX, PY, NY, PZ, NZ = "px", "nx", "py", "ny", "pz", "nz"


# --- Scene -------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def collection(path: str) -> bpy.types.Collection:
    """Returns (creating as needed) a nested collection like 'Architecture/Walls'."""
    parent = bpy.context.scene.collection
    for name in path.split("/"):
        child = parent.children.get(name)
        if child is None:
            child = bpy.data.collections.new(name)
            parent.children.link(child)
        parent = child
    return parent


# --- Materials -----------------------------------------------------------------

def material(name: str) -> bpy.types.Material:
    """Preview material for the kit texture set `name` (Godot replaces it)."""
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    try:
        mat.use_nodes = True  # Always on (and deprecated) in newer Blender.
    except AttributeError:
        pass
    folder = TEXTURES / name
    albedo = folder / f"{name}_albedo.jpg"
    if not albedo.exists():
        return mat  # Name-only material (e.g. glass); fine for export.

    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    coords = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1 / TEXTURE_SIZE_M,) * 3
    links.new(coords.outputs["UV"], mapping.inputs["Vector"])

    def image(path: pathlib.Path, color: bool) -> bpy.types.Node:
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(path), check_existing=True)
        node.image.colorspace_settings.name = "sRGB" if color else "Non-Color"
        links.new(mapping.outputs["Vector"], node.inputs["Vector"])
        return node

    links.new(image(albedo, True).outputs["Color"], bsdf.inputs["Base Color"])
    orm = image(folder / f"{name}_orm.jpg", False)
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(orm.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    normal_map = nodes.new("ShaderNodeNormalMap")
    links.new(image(folder / f"{name}_normal.jpg", False).outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# --- Geometry ------------------------------------------------------------------

class BoxMesh:
    """Accumulates axis-aligned boxes (each face with a material) into one mesh."""

    def __init__(self) -> None:
        self.boxes: list[tuple[Vector, Vector, dict]] = []

    def add(self, mn, mx, mat: str, faces: dict | None = None) -> "BoxMesh":
        """Box from corner mn to mx. `mat` for all faces; `faces` overrides
        individual faces, e.g. {PZ: "floor_tiles_beige"}."""
        per_face = {f: mat for f in (PX, NX, PY, NY, PZ, NZ)}
        per_face.update(faces or {})
        self.boxes.append((Vector(mn), Vector(mx), per_face))
        return self

    def build(self, name: str, coll: bpy.types.Collection) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(name)
        obj = bpy.data.objects.new(name, mesh)
        coll.objects.link(obj)

        mat_names: list[str] = []
        for _, _, faces in self.boxes:
            for m in faces.values():
                if m not in mat_names:
                    mat_names.append(m)
        for m in mat_names:
            mesh.materials.append(material(m))

        bm = bmesh.new()
        for mn, mx, faces in self.boxes:
            new_verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
            for v in new_verts:
                v.co = Vector(mn[i] + (v.co[i] + 0.5) * (mx[i] - mn[i]) for i in range(3))
            new_faces = {f for v in new_verts for f in v.link_faces}
            for f in new_faces:
                f.material_index = mat_names.index(faces[_face_key(f.normal)])

        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        _remove_internal_faces(bm)
        _box_project_uvs(bm)
        bm.to_mesh(mesh)
        bm.free()
        return obj


def _face_key(normal: Vector) -> str:
    axis = max(range(3), key=lambda i: abs(normal[i]))
    return ("px", "py", "pz")[axis] if normal[axis] > 0 else ("nx", "ny", "nz")[axis]


def _remove_internal_faces(bm: bmesh.types.BMesh) -> None:
    """Deletes pairs of faces that share exactly the same vertices: those are
    the touching faces between stacked boxes, hidden inside the solid."""
    seen: dict[frozenset, list] = {}
    for f in bm.faces:
        seen.setdefault(frozenset(v.index for v in f.verts), []).append(f)
    doomed = [f for group in seen.values() if len(group) > 1 for f in group]
    bmesh.ops.delete(bm, geom=doomed, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")


def _box_project_uvs(bm: bmesh.types.BMesh) -> None:
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        axis = max(range(3), key=lambda i: abs(f.normal[i]))
        for loop in f.loops:
            c = loop.vert.co
            if axis == 0:
                loop[uv].uv = (c.y * (1 if f.normal.x > 0 else -1), c.z)
            elif axis == 1:
                loop[uv].uv = (c.x * (-1 if f.normal.y > 0 else 1), c.z)
            else:
                loop[uv].uv = (c.x, c.y)


def collision_box(name: str, mn, mx, coll: bpy.types.Collection) -> bpy.types.Object:
    """Invisible collider. Name must end in _Collision_COLONLY or _Proxy_COLONLY."""
    obj = BoxMesh().add(mn, mx, "collision").build(name, coll)
    obj.data.materials.clear()
    obj.display_type = "WIRE"
    obj.hide_render = True
    return obj


def proxy_hull(name: str, points, coll: bpy.types.Collection) -> bpy.types.Object:
    """Invisible convex collider through `points` (e.g. a kerb ramp wedge).
    Name must end in _Proxy_COLONLY: a deliberate stand-in the collision audit
    skips (it intentionally differs from the visuals)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for pt in points:
        bm.verts.new(Vector(pt))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.dissolve_limit(bm, angle_limit=0.001, verts=bm.verts[:], edges=bm.edges[:])
    _box_project_uvs(bm)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    obj.display_type = "WIRE"
    obj.hide_render = True
    return obj


def cylinder(name: str, centre_xy, radius: float, z0: float, z1: float, mat: str,
             coll: bpy.types.Collection, segments: int = 24) -> bpy.types.Object:
    """Upright cylinder (e.g. a manhole cover) from z0 to z1."""
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(material(mat))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=z1 - z0)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=Vector((centre_xy[0], centre_xy[1], (z0 + z1) / 2)))
    _box_project_uvs(bm)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


# --- Export --------------------------------------------------------------------

def export_glb(objects: list[bpy.types.Object], path: pathlib.Path, **options) -> None:
    """Exports only `objects`, positioned at their pivots (world origin).

    `options` go to the glTF exporter as they are (e.g. export_vertex_color="ACTIVE"
    for a mesh whose vertex colours carry data a Godot shader reads)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_image_format="NONE",
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        **options,
    )


def offset(objects: list[bpy.types.Object], dx: float, dy: float = 0.0) -> None:
    """Moves exported pieces apart for viewing in the .blend (after export)."""
    for obj in objects:
        obj.location.x += dx
        obj.location.y += dy
