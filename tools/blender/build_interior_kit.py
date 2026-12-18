"""Poly Haven kits: CC0 models turned into kit pieces.

  interior  flat 307's furniture (default)
  urban     the street: covered car, utility boxes, junction/switch boxes
  clutter   corridors, landings, lobby, basement: what people leave outside
            their doors, and a few things that shouldn't be there
  household the other flats the player may walk into: what a family leaves behind

Run from the project root (after python tools/models/fetch_polyhaven_models.py):
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup \
      --python tools/blender/build_interior_kit.py [-- urban | -- clutter | -- household]

Unlike the other kits these pieces are not modelled here: the meshes are
Poly Haven's, at their real-world size (see assets/models/<kit>/CREDITS.md).
This script makes them follow the kit conventions:

  * one mesh object per piece, named like the kit (Bed_IronCot), with the
    model's parts joined and transforms applied;
  * pivot moved to the kit convention for its kind:
      floor    centre of the footprint on the ground (furniture)
      ceiling  centre of the top, hanging down from it (ceiling fan)
      wall     centre of the back, which sits on the wall plane; the piece
               stands out of the wall toward Godot +Z (wall clock)
    (a few floor pieces stand half a millimetre clear of it: see LIFTS)
    Front faces Blender -Y = Godot +Z, as Poly Haven models already do;
  * cleaned so the asset validator passes: coincident vertices welded (the
    glTF split them along UV seams; hard edges are kept as sharp edges and
    the shading rebuilt from them), zero-area faces and loose geometry removed;
  * materials renamed to their library names (the fetch script writes the
    matching assets/materials/kit/<name>.tres with the textures);
  * collision added (see COLLIDERS) as "<Piece>_Collision_COLONLY";
  * exported to assets/models/<kit>/<Piece>.glb (material names only).

The .blend is saved to art_source/blender/<kit>/<kit>_kit.blend with the
pieces spread out for viewing; tests/specs/<kit>_kit.json is the spec the
validator checks it against.
"""
import json
import math
import pathlib
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "models"))
import kit_lib as kit  # noqa: E402
from fetch_polyhaven_models import MODELS, SOURCES, material_name  # noqa: E402

KIT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "interior"
# Optional piece names after the kit: rebuild only those GLBs (the kit's .blend
# is then not saved, since it would hold only them).
ONLY = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
GLB_DIR = kit.ROOT / "assets" / "models" / KIT
BLEND = kit.ROOT / "art_source" / "blender" / KIT / f"{KIT}_kit.blend"

# Piece -> (pivot, collider).
#   collider "hulls": one convex hull per loose part of the mesh (legs, panels,
#     knobs, the TV's buttons ...), joined into one invisible collider. It
#     follows the silhouette closely without the thousands of triangles of the
#     visible mesh, and never fills the space between separate parts.
#   collider "bed": the cot is mostly air (a spring deck on rails between a
#     tall head and a lower foot frame), so a hull would put an invisible wall
#     over the springs. Three boxes instead: the whole frame from the floor to
#     the top of its rails, plus the head and foot frames at their own height.
#   collider "box": the exact bounding box, like the props kit's parked
#     vehicles (the covered car: you can't climb on it or reach under it) and
#     the box-shaped utility cabinets.
#   collider "hull": one convex hull around the whole piece, for small things
#     that stand on a table or a counter (a kettle's 121 parts are not worth
#     121 hulls, and nobody walks between a pot and its lid).
#   collider None: out of reach (ceiling fan; wall clock above head height;
#     junction boxes high on poles), like the props kit's overhead pieces.
INTERIOR_PIECES = {
    "Bed_IronCot": ("floor", "bed"),
    "Nightstand_Painted": ("floor", "hulls"),
    "Cabinet_Painted": ("floor", "hulls"),
    "Chair_Monobloc": ("floor", "hulls"),
    "Bench_Painted": ("floor", "hulls"),
    "Table_Small": ("floor", "hulls"),
    "TV_CRT": ("floor", "hulls"),
    "Fan_Ceiling": ("ceiling", None),
    "Clock_Wall": ("wall", None),
}
URBAN_PIECES = {
    "Car_Covered": ("floor", "box"),
    "Utility_Box_Single": ("floor", "box"),
    "Utility_Box_Double": ("floor", "box"),
    "Junction_Box": ("wall", None),
    "Switch_Box": ("wall", None),
}
# Clutter: everything on the floor collides through hulls of its parts (you
# walk around a carton, you don't walk through a wheelchair), box-shaped
# things as their bounding box. The photo frame hangs at eye level and stands
# 1.6 cm off the wall: a box too, so the collision matches what you see.
CLUTTER_PIECES = {
    "Wheelchair_Old": ("floor", "hulls"),
    "Crutches": ("floor", "hulls"),
    "LPG_Cylinder": ("floor", "hulls"),
    "Carton": ("floor", "box"),
    "Crate_Plastic": ("floor", "box"),
    "Trashbag": ("floor", "hulls"),
    "Broom": ("floor", "hulls"),
    "Ladder_Wooden": ("floor", "hulls"),
    "Frame_Photo": ("wall", "box"),
    "Shoe_Rack": ("floor", "hulls"),
    "Pot_Clay": ("floor", "hulls"),
    "Stool_Painted": ("floor", "hulls"),
    "Water_Can": ("floor", "hulls"),
    "Cement_Bag": ("floor", "box"),
    "Chair_Wooden": ("floor", "hulls"),
    "Chair_Wooden_Fallen": ("floor", "hulls"),      # the same chair, knocked over backwards (SUBSETS, TILTS)
    "Table_Wooden": ("floor", "hulls"),             # the lobby watchman's desk
}
# Household: furniture collides through hulls of its parts (the seat of a
# sofa stays open between its arms, a shelf's boards stay shelves). The photo
# frame has no collider of its own: props/decor/standing_photo.tscn adds a
# box, and the bare model is what the item inspector turns over.
HOUSEHOLD_PIECES = {
    "Daybed_Cane": ("floor", "hulls"),
    "Sofa_Painted": ("floor", "hulls"),
    "Chair_Rocking": ("floor", "hulls"),
    "Bookshelf_Worn": ("floor", "hulls"),
    "Suitcase_Plain": ("floor", "hulls"),
    "Frame_Standing": ("floor", None),
    "Clock_Alarm": ("floor", "hull"),
    "Kettle_Old": ("floor", "hull"),
    "Pot_Brass_Lidded": ("floor", "hull"),
    "Pot_Brass_Open": ("floor", "hull"),
    "Pan_Brass": ("floor", "hull"),
    "Bottle_Gallon": ("floor", "hull"),
    "Basket_Wicker": ("floor", "hull"),
    "Board_Cutting": ("floor", "hull"),
    # Flat 203. The shelves keep their boards as boards, so things can stand
    # on them. The clipboard is like the photo frame: its prop scene
    # (props/decor/job_sheet.tscn) adds the collider, and the bare model is
    # what the item inspector turns over.
    "Toolbox_Metal": ("floor", "hull"),
    "Wrench_Pipe": ("floor", "hull"),
    "Bottle_Bleach": ("floor", "hull"),
    "Dustpan": ("floor", "hull"),
    "Boots_Rubber": ("floor", "hull"),
    "Shelves_Steel": ("floor", "hulls"),
    "Clipboard": ("floor", None),
    # Flat 305. The notebook is like the clipboard: props/decor/notebook.tscn
    # adds its collider.
    "Desk_Metal": ("floor", "hulls"),
    "Notebook_Closed": ("floor", None),
    "Lantern_Kerosene": ("floor", "hull"),
    "Thermos_Plastic": ("floor", "hull"),
    # Flat 303: more kinds of seat, and the cassette player they stand round
    # (props/decor/cassette_player.tscn adds its collider).
    "Chair_Painted_Tall": ("floor", "hulls"),
    "Chair_School": ("floor", "hulls"),
    "Stool_Workshop": ("floor", "hulls"),
    "Stool_Wooden": ("floor", "hulls"),
    "Player_Cassette": ("floor", None),
    # Flat 305 again: the sofa stood on its end, the way it was left against
    # a window (SUBSETS, ROLLS).
    "Sofa_Painted_Upended": ("floor", "hulls"),
}
PIECES = {"interior": INTERIOR_PIECES, "urban": URBAN_PIECES, "clutter": CLUTTER_PIECES,
          "household": HOUSEHOLD_PIECES}[KIT]
# Pieces cut from one model of a set: piece -> (fetched model, glTF nodes kept).
# The cable set is indoor surface wiring; its 4-way junction box and the
# switch/fuse box are what get bolted to Indian street poles too.
SUBSETS = {
    "Junction_Box": ("Cable_Set", ["cable_box_4way"]),
    "Switch_Box": ("Cable_Set", ["cable_switch"]),
    "Suitcase_Plain": ("Suitcase_Set", ["vintage_suitcase_01_bottom", "vintage_suitcase_01_clasp",
                                        "vintage_suitcase_01_handle", "vintage_suitcase_01_top"]),
    "Boots_Rubber": ("Boots_Rubber", ["rubber_boots_dirty_l", "rubber_boots_dirt_r"]),   # the muddy pair
    "Chair_Wooden_Fallen": ("Chair_Wooden", None),
    "Notebook_Closed": ("Notebook_Set", ["binder_notebook_closed"]),                       # not the open one
    "Player_Cassette": ("Player_Cassette", ["portable_cassette_player", "portable_cassette_player_lid"]),   # not the loose tape
    "Sofa_Painted_Upended": ("Sofa_Painted", None),
}
# Models whose glTF is not in metres: the factor that brings them to Poly
# Haven's published size, applied first. The steel shelves come ten times
# too large (21 m tall).
SCALES = {
    "Shelves_Steel": 0.1,
}
# Models stood on one end in the game (a sofa upended against a window):
# degrees about Blender Y, the piece's front-to-back axis, applied before
# TILTS. Positive puts its right-hand end (seen from the front) on the floor;
# what was its top then points to its left.
ROLLS = {
    "Sofa_Painted_Upended": 90.0,
}
# Models that stand upright in their source but lie flat in the game (a
# wrench on a counter, a chair that was knocked over): degrees about Blender
# X, applied before TURNS. Positive lays the piece on its front.
TILTS = {
    "Wrench_Pipe": 90.0,
    "Chair_Wooden_Fallen": -90.0,      # on its back, legs in the air
    "Player_Cassette": -90.0,          # on its back, the lid up
}
# Models whose front does not face Blender -Y: degrees about Z (seen from
# above, anticlockwise) that bring it there, applied before re-pivoting.
# The standing photo frame is modelled facing +X.
TURNS = {
    "Frame_Standing": -90.0,
}
# Models with a face that looks up from less than a millimetre above their
# underside (the folded seam round the toolbox's base, 0.66 mm up). Standing
# on a floor or a counter, that face would lie in the surface under it: the
# z-fight audit (tests/zfight_audit.gd) counts surfaces less than 1 mm apart
# as one. Metres the piece is raised by after re-pivoting, so that face clears
# the millimetre; its underside then floats by as much, which nobody can see.
LIFTS = {
    "Toolbox_Metal": 0.0005,
}
# Screens that show a picture in game (the haunted TV): a separate visual-only
# surface (`<piece>_Screen_Detail`, material `tv_screen`, UVs 0..1 across the
# picture) laid over the glass. Its vertices are ray-cast onto the curved glass
# from the front and pushed `gap` out, so it follows the bulge without touching
# it. piece -> (x0, x1, z0, z1, gap, columns, rows), after re-pivoting (front -Y).
# TV_CRT: the glass is x +-0.152, z 0.145..0.372 (bulging to Y -0.175 at the
# centre); the patch stays a few mm inside the bezel.
SCREENS = {
    "TV_CRT": (-0.142, 0.142, 0.153, 0.364, 0.003, 24, 18),
}
# Parts that open (drawers, cupboard doors, a desk's writing slides): glTF
# node -> the part's name after the piece's. Each is built as a mesh of its
# own beside the piece, in the piece's space (transforms applied, so the
# validator measures it with the rest), with its own hull collider
# (<Piece>_<Part>_Collision_COLONLY); props/furniture/openable_parts.gd moves
# them in the game. The name says how a part moves: Drawer and Slide pull
# straight out of the front (Blender -Y, Godot +Z); DoorL / DoorR swing on a
# hinge at their left / right edge, seen from the front. The spec writer
# reads this table too.
MOVING_PARTS = {
    "Cabinet_Painted": {"painted_wooden_cabinet_02_drawer": "Drawer",
                        "painted_wooden_cabinet_02_door": "DoorR"},          # knob on its left
    "Nightstand_Painted": {"painted_wooden_nightstand_drawer": "Drawer"},
    "Desk_Metal": {"metal_office_desk_drawer_01": "DrawerR1", "metal_office_desk_drawer_02": "DrawerR2",
                   "metal_office_desk_drawer_03": "DrawerR3", "metal_office_desk_drawer_04": "DrawerL1",
                   "metal_office_desk_drawer_05": "DrawerL2", "metal_office_desk_drawer_06": "DrawerL3",
                   "metal_office_desk_tray_01": "SlideL", "metal_office_desk_tray_02": "SlideR"},
}
WELD_M = 1e-5          # the validator's duplicate-vertex distance
SPACING_M = 3.0        # display spacing in the .blend


def import_model(asset_id: str, keep: list[str] | None = None) -> list[bpy.types.Object]:
    """Imports the glTF; with `keep`, only those nodes (the rest are deleted)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(SOURCES / asset_id / f"{asset_id}.gltf"), merge_vertices=True)
    imported = [o for o in bpy.data.objects if o not in before]
    if keep is None:
        return imported
    kept = [o for o in imported if o.name in keep]
    for o in imported:
        if o not in kept:
            bpy.data.objects.remove(o)
    if len(kept) != len(keep):
        raise SystemExit(f"{asset_id}: nodes {keep} not all found")
    return kept


def join(piece: str, objects: list[bpy.types.Object], coll: bpy.types.Collection) -> bpy.types.Object:
    """One mesh object named `piece`, transforms applied, in `coll`."""
    meshes = [o for o in objects if o.type == "MESH"]
    names = [o.name for o in objects]   # joined objects are deleted by join()
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    # Parts can be parented to each other (cabinet door): clear parents first,
    # keeping their world transforms, then bake the transforms into the mesh.
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    for name in names:   # empties and other leftovers from the importer
        leftover = bpy.data.objects.get(name)
        if leftover is not None and leftover is not obj:
            bpy.data.objects.remove(leftover)
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    coll.objects.link(obj)
    obj.name = piece
    obj.data.name = piece
    return obj


def clean(obj: bpy.types.Object) -> None:
    """Welds coincident vertices, keeping hard edges, then drops degenerate
    faces and loose geometry. Shading is rebuilt from the sharp edges (the
    glTF's custom split normals don't survive welding)."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=WELD_M, use_sharp_edge_from_normals=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    if obj.data.has_custom_normals:
        with bpy.context.temp_override(object=obj, active_object=obj):
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    for attr in list(obj.data.color_attributes):   # unused by the materials
        obj.data.color_attributes.remove(attr)


def repivot(obj: bpy.types.Object, pivot: str, parts: list[bpy.types.Object] = ()) -> None:
    """Moves the piece (and its parts that open, measured with it) onto its pivot."""
    lo, hi = bounds([obj, *parts])
    centre = (lo + hi) / 2
    if pivot == "floor":
        shift = Vector((-centre.x, -centre.y, -lo.z))
    elif pivot == "ceiling":
        shift = Vector((-centre.x, -centre.y, -hi.z))
    elif pivot == "wall":
        shift = Vector((-centre.x, -hi.y, -centre.z))
    else:
        raise ValueError(pivot)
    for o in (obj, *parts):
        o.data.transform(Matrix.Translation(shift))


def rename_materials(obj: bpy.types.Object, asset_id: str, material_count: int) -> None:
    """Library names on every slot. Blender's ".001" suffixes (a second import
    of the same model, or two glTF materials with one name, like the covered
    car's) are dropped, and slots that end up with the same library material
    are merged into one."""
    first_slot: dict[str, int] = {}
    remap: dict[int, int] = {}
    for i, slot in enumerate(obj.material_slots):
        if not slot.material:
            continue
        gltf_name = re.sub(r"\.\d{3}$", "", slot.material.name)
        target = material_name(asset_id, gltf_name, material_count)
        existing = bpy.data.materials.get(target)
        if existing is not None and existing is not slot.material:
            slot.material = existing
        else:
            slot.material.name = target
        remap[i] = first_slot.setdefault(target, i)
    if all(old == new for old, new in remap.items()):
        return
    for poly in obj.data.polygons:
        poly.material_index = remap.get(poly.material_index, poly.material_index)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.material_slot_remove_unused()   # drops the now-empty duplicates, re-indexing faces


def bounds(objs) -> tuple[Vector, Vector]:
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            lo = Vector(map(min, lo, v.co))
            hi = Vector(map(max, hi, v.co))
    return lo, hi


def loose_parts(obj: bpy.types.Object) -> list[list[Vector]]:
    """Vertex positions of each connected part of the mesh."""
    mesh = obj.data
    neighbours: list[list[int]] = [[] for _ in mesh.vertices]
    for e in mesh.edges:
        a, b = e.vertices
        neighbours[a].append(b)
        neighbours[b].append(a)
    seen = [False] * len(mesh.vertices)
    parts = []
    for start in range(len(mesh.vertices)):
        if seen[start]:
            continue
        seen[start] = True
        stack, part = [start], []
        while stack:
            i = stack.pop()
            part.append(mesh.vertices[i].co.copy())
            for j in neighbours[i]:
                if not seen[j]:
                    seen[j] = True
                    stack.append(j)
        parts.append(part)
    return parts


# Seats with arms and a back, welded into one part: one hull would roof the
# seat over. Piece -> (arm, seat, back): the vertices up to the seat's top
# (z = `seat`) get one hull (seat, frame and legs); above it each arm
# (|x| > `arm`) gets one, and the back (y > `back`, across the whole width)
# one. The bench (103's front room, 307): its single hull lay 8 to 24 cm over
# the seat (owner's screenshot, 3 Dec 2026: the circular "floating in the air
# slightly", because it lay on that roof).
SEAT_SPLITS = {"Bench_Painted": (0.54, 0.655, 0.225)}


def split_seat(part: list[Vector], arm: float, seat: float, back: float) -> list[list[Vector]]:
    """The part's vertices: up to the seat; above it the left arm, the right
    arm and the back (the back's hull overlaps the arms' at the corners)."""
    high = [p for p in part if p.z > seat]
    return [[p for p in part if p.z <= seat], [p for p in high if p.x < -arm], [p for p in high if p.x > arm],
            [p for p in high if p.y > back]]


def hull_collider(piece: str, obj: bpy.types.Object, coll, whole: bool = False) -> bpy.types.Object:
    """Convex hull of every loose part, joined into one collider mesh.
    whole: one hull around the whole piece instead."""
    bm = bmesh.new()
    parts = [[v.co.copy() for v in obj.data.vertices]] if whole else loose_parts(obj)
    if piece in SEAT_SPLITS:
        parts = [group for part in parts for group in split_seat(part, *SEAT_SPLITS[piece])]
    for part in parts:
        if len(part) < 4:
            continue
        verts = [bm.verts.new(p) for p in part]
        result = bmesh.ops.convex_hull(bm, input=verts)
        unused = list({g for g in result["geom_interior"] + result["geom_unused"] if isinstance(g, bmesh.types.BMVert)})
        bmesh.ops.delete(bm, geom=unused, context="VERTS")
    # Touching parts give hulls with shared corners: weld them so the
    # collider has no duplicate vertices either.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD_M)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")
    name = f"{piece}_Collision_COLONLY"
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    col = bpy.data.objects.new(name, mesh)
    coll.objects.link(col)
    col.display_type = "WIRE"
    col.hide_render = True
    return col


def bed_collider(piece: str, obj: bpy.types.Object, coll) -> bpy.types.Object:
    """Frame box up to the rails + head and foot frames (see PIECES)."""
    lo, hi = bounds([obj])
    verts = [v.co for v in obj.data.vertices]
    length = hi.y - lo.y
    middle = [v for v in verts if abs(v.y - (lo.y + hi.y) / 2) < length * 0.4]
    rail_top = max(v.z for v in middle)
    boxes = kit.BoxMesh().add((lo.x, lo.y, lo.z), (hi.x, hi.y, rail_top), "collision")
    for end in (1, -1):   # head (+Y) and foot (-Y)
        frame = [v for v in verts if v.z > rail_top + 0.01 and (v.y - (lo.y + hi.y) / 2) * end > 0]
        top = max(v.z for v in frame)
        if end > 0:
            inner = min(v.y for v in frame)
            boxes.add((lo.x, inner, rail_top), (hi.x, hi.y, top), "collision")
        else:
            inner = max(v.y for v in frame)
            boxes.add((lo.x, lo.y, rail_top), (hi.x, inner, top), "collision")
    print(f"    bed collider: rails {rail_top:.3f} m high")
    return _finish_collider(boxes.build(f"{piece}_Collision_COLONLY", coll))


def _finish_collider(col: bpy.types.Object) -> bpy.types.Object:
    col.data.materials.clear()
    col.display_type = "WIRE"
    col.hide_render = True
    return col


def screen_overlay(piece: str, obj: bpy.types.Object, coll, rect) -> bpy.types.Object:
    """The picture surface over a screen's glass (see SCREENS)."""
    from mathutils.bvhtree import BVHTree
    x0, x1, z0, z1, gap, cols, rows = rect
    bvh = BVHTree.FromObject(obj, bpy.context.evaluated_depsgraph_get())
    verts, uvs = [], []
    for j in range(rows + 1):
        for i in range(cols + 1):
            u, v = i / cols, j / rows
            x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * v
            hit, _normal, _index, _dist = bvh.ray_cast(Vector((x, -1.0, z)), Vector((0.0, 1.0, 0.0)))
            if hit is None:
                raise SystemExit(f"{piece}: no glass at x {x:.3f} z {z:.3f}")
            verts.append((x, hit.y - gap, z))
            uvs.append((u, v))
    # Quads a-b-c-d (x right, z up) face -Y: the front.
    faces = [(j * (cols + 1) + i, j * (cols + 1) + i + 1, (j + 1) * (cols + 1) + i + 1, (j + 1) * (cols + 1) + i)
             for j in range(rows) for i in range(cols)]
    name = f"{piece}_Screen_Detail"
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            layer.data[li].uv = uvs[mesh.loops[li].vertex_index]
    mat = bpy.data.materials.get("tv_screen") or bpy.data.materials.new("tv_screen")
    mesh.materials.append(mat)
    screen = bpy.data.objects.new(name, mesh)
    coll.objects.link(screen)
    ys = [vv[1] for vv in verts]
    print(f"  {name}: {len(faces)} quads, Y {min(ys):.4f}..{max(ys):.4f}")
    return screen


def main() -> None:
    kit.reset_scene()
    built: list[list[bpy.types.Object]] = []
    for piece, (pivot, collider) in PIECES.items():
        if ONLY and piece not in ONLY:
            continue
        source, keep = SUBSETS.get(piece, (piece, None))
        asset_id = MODELS[source][0]
        coll = kit.collection(f"{KIT.capitalize()}/{piece}")
        imported = import_model(asset_id, keep)
        # Library names count the whole model's materials (as the fetch script does).
        material_count = len(json.loads((SOURCES / asset_id / f"{asset_id}.gltf").read_text(encoding="utf-8"))
                             .get("materials", []))
        moving = MOVING_PARTS.get(piece, {})
        found = {o.name: o for o in imported if o.name in moving}
        if len(found) != len(moving):
            raise SystemExit(f"{piece}: parts {sorted(set(moving) - set(found))} not found")
        body = [o for o in imported if o.name not in moving]      # before the parts are renamed
        parts = [join(f"{piece}_{part}", [found[node]], coll) for node, part in moving.items()]
        obj = join(piece, body, coll)
        for o in (obj, *parts):
            rename_materials(o, asset_id, material_count)
            if piece in SCALES:   # before cleaning: the weld distance is in metres
                o.data.transform(Matrix.Scale(SCALES[piece], 4))
            clean(o)
            if piece in ROLLS:
                o.data.transform(Matrix.Rotation(math.radians(ROLLS[piece]), 4, "Y"))
            if piece in TILTS:
                o.data.transform(Matrix.Rotation(math.radians(TILTS[piece]), 4, "X"))
            if piece in TURNS:
                o.data.transform(Matrix.Rotation(math.radians(TURNS[piece]), 4, "Z"))
        repivot(obj, pivot, parts)
        if piece in LIFTS:
            for o in (obj, *parts):
                o.data.transform(Matrix.Translation((0.0, 0.0, LIFTS[piece])))
        objects = [obj]
        if collider in ("hulls", "hull"):
            objects.append(hull_collider(piece, obj, coll, whole=collider == "hull"))
        elif collider == "bed":
            objects.append(bed_collider(piece, obj, coll))
        elif collider == "box":
            objects.append(kit.collision_box(f"{piece}_Collision_COLONLY", *bounds([obj]), coll))
        for part in parts:         # one hull round each part that opens: it moves as one
            objects += [part, hull_collider(part.name, part, coll, whole=True)]
        if piece in SCREENS:
            objects.append(screen_overlay(piece, obj, coll, SCREENS[piece]))
        kit.export_glb(objects, GLB_DIR / f"{piece}.glb")
        obj.data.calc_loop_triangles()
        lo, hi = bounds([obj])
        print(f"  {piece}: {tuple(round(x, 4) for x in hi - lo)} m, {len(obj.data.loop_triangles)} tris, "
              f"materials {[s.material.name for s in obj.material_slots]}")
        built.append(objects)
    for i, objects in enumerate(built):
        kit.offset(objects, (i % 5) * SPACING_M, (i // 5) * SPACING_M)
    # Image data from the glTF import stays packed only as references to
    # art_source; the .blend is for inspection, the GLBs carry no images.
    if ONLY:
        return
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print(f"saved {BLEND.relative_to(kit.ROOT)}")


main()
