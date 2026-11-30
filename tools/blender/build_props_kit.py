"""Builds the props kit and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_props_kit.py

Outputs:
  assets/models/props/<Piece>.glb               game assets
  art_source/blender/props/props_kit.blend      editable source

Street props (stage 5): Motorcycle_Commuter, Car_Hatchback, Auto_Rickshaw,
Tree_Neem, Electric_Pole, Streetlight_Lamp, Water_Tank (see below).

Phone_Smartphone: the protagonist's phone, held in first person (reading
messages, flashlight). Generic and unbranded: 75 x 160 x 8 mm slab with
rounded corners, a screen on the front, a camera bump with lens and LED
flash on the back. Pivot = centre of the body. Blender axes: X width, Z
height, screen facing -Y (Godot +Z, i.e. toward a camera looking -Z at it).
`<name>_Screen` has 0..1 UVs (u left->right, v bottom->top as seen from the
front) so Godot can put a rendered UI on it. Hand-held: never collides, so
no collision objects (spec "collision": "NONE").
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import kit_lib as kit  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "props"
BLEND = kit.ROOT / "art_source" / "blender" / "props" / "props_kit.blend"

# Phone dimensions (metres)
W, H, T = 0.075, 0.16, 0.008
CORNER_R = 0.008
SCREEN_INSET = 0.0035
SCREEN_CORNER_SEGMENTS = 8   # rounded screen corners, as smooth as the body's (8 bevel segments)
SCREEN_PROUD = 0.0012      # > 1 mm so it never shares a depth plane with the body
BUMP = (0.006, 0.026, 0.050, 0.074)      # x0, x1, z0, z1 on the back (front-view top right)
BUMP_T = 0.0015
LENS = 0.007
LED = 0.003
LED_CENTRE = (0.0195, 0.0560)            # x, z: the flashlight's origin (Godot side uses the same)


def rounded_slab(name: str, coll: bpy.types.Collection) -> bpy.types.Object:
    """Phone body: box with its four Y-parallel edges bevelled round."""
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(kit.material("phone_body"))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * W, v.co.y * T, v.co.z * H))
    edges = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().y) > 0.99]
    bmesh.ops.bevel(bm, geom=edges, offset=CORNER_R, segments=8, affect="EDGES", profile=0.5)
    kit._box_project_uvs(bm)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def screen(name: str, coll: bpy.types.Collection) -> bpy.types.Object:
    """Front glass just proud of the body, with rounded corners concentric
    with the body's (radius CORNER_R - SCREEN_INSET), UVs 0..1 across it."""
    import math
    x0, x1 = -W / 2 + SCREEN_INSET, W / 2 - SCREEN_INSET
    z0, z1 = -H / 2 + SCREEN_INSET, H / 2 - SCREEN_INSET
    r = CORNER_R - SCREEN_INSET
    y = -T / 2 - SCREEN_PROUD
    outline = []
    # Counter-clockwise as seen from the front (-Y): corners BL, BR, TR, TL.
    for cx, cz, start in ((x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270), (x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90)):
        for k in range(SCREEN_CORNER_SEGMENTS + 1):
            a = math.radians(start + 90 * k / SCREEN_CORNER_SEGMENTS)
            outline.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(kit.material("phone_screen"))
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, z)) for x, z in outline])
    face.normal_update()
    if face.normal.y > 0:          # must face -Y (the front)
        face.normal_flip()
    uv = bm.loops.layers.uv.verify()
    for loop in face.loops:
        c = loop.vert.co
        loop[uv].uv = ((c.x - x0) / (x1 - x0), (c.z - z0) / (z1 - z0))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def phone():
    name = "Phone_Smartphone"
    coll = kit.collection("Props/Phone")
    body = rounded_slab(name, coll)
    back = T / 2
    details = kit.BoxMesh()
    details.add((BUMP[0], back, BUMP[2]), (BUMP[1], back + BUMP_T, BUMP[3]), "phone_body")
    # Lens (upper) and LED flash (lower) set into the bump.
    lx, lz = (BUMP[0] + BUMP[1]) / 2 - 0.004, BUMP[3] - 0.010
    details.add((lx - LENS / 2, back + BUMP_T, lz - LENS / 2), (lx + LENS / 2, back + BUMP_T + 0.0004, lz + LENS / 2),
                "phone_lens")
    ex, ez = LED_CENTRE
    details.add((ex - LED / 2, back + BUMP_T, ez - LED / 2), (ex + LED / 2, back + BUMP_T + 0.0004, ez + LED / 2),
                "phone_flash")
    bump = details.build(f"{name}_Camera", coll)
    return name, [body, screen(f"{name}_Screen", coll), bump]


# --- Street props (Scene 0, stage 5) ---------------------------------------------
# Pivot: centre of the footprint at ground level (Z 0), length along X.
# Parked vehicles collide as one box (`_Collision_COLONLY`) = their exact
# bounding box: you can't climb or squeeze into them, and the audit checks the
# box against the visuals. Overhead / rooftop pieces never collide ("NONE").
import math  # noqa: E402


class Builder:
    """Boxes, cylinders (any axis) and blobs in one mesh, a material per part."""

    def __init__(self) -> None:
        self.bm = bmesh.new()
        self.mats: list[str] = []

    def _tag(self, new_faces, mat: str) -> None:
        if mat not in self.mats:
            self.mats.append(mat)
        for f in new_faces:
            f.material_index = self.mats.index(mat)

    def box(self, mn, mx, mat: str) -> "Builder":
        verts = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        for v in verts:
            v.co = Vector(mn[i] + (v.co[i] + 0.5) * (mx[i] - mn[i]) for i in range(3))
        self._tag({f for v in verts for f in v.link_faces}, mat)
        return self

    def cyl(self, centre, radius: float, length: float, axis: str, mat: str, segments: int = 16,
            radius_top: float | None = None) -> "Builder":
        verts = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segments, radius1=radius,
                                      radius2=radius if radius_top is None else radius_top, depth=length)["verts"]
        for v in verts:
            x, y, z = v.co
            v.co = Vector({"z": (x, y, z), "x": (z, y, -x), "y": (x, z, -y)}[axis]) + Vector(centre)
        self._tag({f for v in verts for f in v.link_faces}, mat)
        return self

    def blob(self, centre, radius: float, mat: str, squash=(1.0, 1.0, 1.0)) -> "Builder":
        verts = bmesh.ops.create_icosphere(self.bm, subdivisions=2, radius=radius)["verts"]
        for v in verts:
            v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) + Vector(centre)
        self._tag({f for v in verts for f in v.link_faces}, mat)
        return self

    def build(self, name: str, coll: bpy.types.Collection) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(name)
        for m in self.mats:
            mesh.materials.append(kit.material(m))
        kit._box_project_uvs(self.bm)
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(name, mesh)
        coll.objects.link(obj)
        return obj


def bounds_of(objects) -> tuple[Vector, Vector]:
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objects:
        for v in o.data.vertices:
            lo = Vector(map(min, lo, v.co))
            hi = Vector(map(max, hi, v.co))
    return lo, hi


def boxed(name: str, objects, coll):
    """Adds the exact bounding-box collider for a parked vehicle."""
    lo, hi = bounds_of(objects)
    return objects + [kit.collision_box(f"{name}_Collision_COLONLY", lo, hi, coll)]


def wheel(b: Builder, x: float, y: float, radius: float, width: float) -> None:
    b.cyl((x, y, radius), radius, width, "y", "tyre_rubber", 20)   # multiple of 4: a vertex touches the ground
    b.cyl((x, y, radius), radius * 0.55, width + 0.01, "y", "chrome", 12)


def motorcycle():
    """Generic 110-125 cc commuter bike on its side stand, ~1.95 x 0.7 x 1.08 m."""
    name = "Motorcycle_Commuter"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    r = 0.29
    wheel(b, -0.68, 0.0, r, 0.09)
    wheel(b, 0.68, 0.0, r, 0.09)
    b.box((-0.28, -0.13, 0.28), (0.18, 0.13, 0.55), "chrome")                 # engine
    b.box((-0.45, -0.035, 0.5), (0.55, 0.035, 0.6), "vehicle_black_matte")     # frame spine
    b.box((0.02, -0.15, 0.62), (0.42, 0.15, 0.8), "vehicle_paint_red")         # fuel tank
    b.box((-0.62, -0.14, 0.62), (0.05, 0.14, 0.76), "vehicle_black_matte")     # seat
    b.box((-0.86, -0.13, 0.55), (-0.5, 0.13, 0.66), "vehicle_paint_red")       # tail panel
    b.box((-0.92, -0.1, 0.32), (-0.42, 0.1, 0.36), "vehicle_black_matte")      # rear mudguard
    b.cyl((0.6, 0.11, 0.6), 0.022, 0.75, "z", "chrome", 8)                     # forks (tilted look via offset)
    b.cyl((0.6, -0.11, 0.6), 0.022, 0.75, "z", "chrome", 8)
    b.box((0.58, -0.35, 0.96), (0.62, 0.35, 0.99), "chrome")                   # handlebar
    b.box((0.62, -0.09, 0.84), (0.75, 0.09, 0.98), "vehicle_paint_red")        # headlight cowl
    b.box((0.75, -0.06, 0.86), (0.76, 0.06, 0.95), "lamp_off_glass")           # headlight
    b.cyl((-0.3, -0.19, 0.33), 0.04, 0.6, "x", "chrome", 10)                   # silencer
    b.box((0.52, -0.35, 1.01), (0.56, -0.25, 1.08), "chrome")                  # mirror
    return name, boxed(name, [b.build(name, coll)], coll)


def car():
    """Generic small hatchback, ~3.7 x 1.62 x 1.5 m (no badges)."""
    name = "Car_Hatchback"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    for x in (-1.2, 1.25):
        for y in (-0.68, 0.68):
            wheel(b, x, y, 0.29, 0.18)
    b.box((-1.85, -0.78, 0.3), (1.85, 0.78, 0.82), "vehicle_paint_white")      # lower body
    b.box((-1.8, -0.81, 0.28), (1.8, 0.81, 0.4), "vehicle_black_matte")        # sills / bumpers
    b.box((-1.5, -0.72, 0.82), (0.75, 0.72, 0.86), "vehicle_paint_white")      # waist
    b.box((-1.42, -0.68, 0.86), (0.6, 0.68, 1.38), "glass_vehicle")            # glasshouse
    b.box((-1.3, -0.66, 1.38), (0.42, 0.66, 1.5), "vehicle_paint_white")       # roof
    b.box((0.6, -0.7, 0.82), (1.85, 0.7, 0.9), "vehicle_paint_white")          # bonnet
    b.box((1.84, -0.62, 0.62), (1.86, -0.38, 0.74), "lamp_off_glass")          # headlights
    b.box((1.84, 0.38, 0.62), (1.86, 0.62, 0.74), "lamp_off_glass")
    b.box((-1.86, -0.7, 0.66), (-1.84, -0.5, 0.78), "lamp_tail_red")           # tail lights
    b.box((-1.86, 0.5, 0.66), (-1.84, 0.7, 0.78), "lamp_tail_red")
    b.box((-1.86, -0.25, 0.48), (-1.84, 0.25, 0.58), "vehicle_black_matte")    # number plate (blank)
    return name, boxed(name, [b.build(name, coll)], coll)


def auto_rickshaw():
    """Three-wheeler taxi, black and yellow, ~2.65 x 1.3 x 1.75 m, canopy down."""
    name = "Auto_Rickshaw"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    wheel(b, 0.98, 0.0, 0.22, 0.12)                                             # front
    wheel(b, -0.78, -0.55, 0.22, 0.12)
    wheel(b, -0.78, 0.55, 0.22, 0.12)
    b.box((-1.3, -0.62, 0.22), (0.6, 0.62, 0.78), "vehicle_paint_yellow")       # body tub
    b.box((0.55, -0.42, 0.22), (1.2, 0.42, 0.9), "vehicle_paint_yellow")        # nose
    b.box((0.85, -0.12, 0.25), (1.3, 0.12, 0.42), "vehicle_black_matte")        # front mudguard
    b.box((-1.0, -0.6, 0.6), (-0.35, 0.6, 0.85), "vehicle_black_matte")         # passenger bench
    b.box((0.25, -0.22, 0.65), (0.6, 0.22, 0.8), "vehicle_black_matte")         # driver seat
    b.box((0.62, -0.58, 0.9), (0.72, 0.58, 1.42), "glass_vehicle")              # windscreen
    for x in (-1.25, 0.62):                                                      # canopy posts
        for y in (-0.6, 0.6):
            b.cyl((x + 0.03, y, 1.3), 0.025, 0.9, "z", "chrome", 8)
    b.box((-1.3, -0.65, 1.62), (0.75, 0.65, 1.75), "vehicle_paint_yellow")      # canopy top (yellow)
    b.box((-1.32, -0.67, 1.32), (0.77, -0.63, 1.62), "vehicle_black_matte")     # canopy sides
    b.box((-1.32, 0.63, 1.32), (0.77, 0.67, 1.62), "vehicle_black_matte")
    b.box((-1.31, -0.63, 0.78), (-1.27, 0.63, 1.62), "vehicle_black_matte")     # back, inset between the sides
    b.box((1.2, -0.08, 0.7), (1.24, 0.08, 0.8), "lamp_off_glass")               # headlamp
    return name, boxed(name, [b.build(name, coll)], coll)


def neem_tree():
    """Neem tree: trunk (collides) + canopy (`_Detail`, overhead, no collision)."""
    name = "Tree_Neem"
    coll = kit.collection("Props/Trees")
    trunk = Builder()
    trunk.cyl((0, 0, 1.6), 0.24, 3.2, "z", "tree_bark", 12, radius_top=0.16)
    trunk.cyl((0.35, 0.1, 3.45), 0.1, 1.2, "x", "tree_bark", 8)                 # limbs
    trunk.cyl((-0.3, -0.15, 3.6), 0.09, 1.1, "y", "tree_bark", 8)
    canopy = Builder()
    for (x, y, z, r) in ((0, 0, 4.6, 1.9), (1.2, 0.5, 4.2, 1.4), (-1.1, -0.4, 4.3, 1.5), (0.3, -1.1, 4.9, 1.3),
                         (-0.4, 1.0, 5.1, 1.3), (0.2, 0.2, 5.6, 1.2)):
        canopy.blob((x, y, z), r, "tree_leaves", (1.0, 1.0, 0.72))
    return name, [trunk.build(f"{name}_COL", coll), canopy.build(f"{name}_Canopy_Detail", coll)]


def electric_pole():
    """Concrete distribution pole (tapered, 9 m) with a crossarm and insulators."""
    name = "Electric_Pole"
    coll = kit.collection("Props/Utilities")
    b = Builder()
    b.cyl((0, 0, 4.5), 0.15, 9.0, "z", "concrete_rough", 4, radius_top=0.09)    # 4 sides = square section
    b.box((-0.08, -0.85, 8.35), (0.08, 0.85, 8.47), "iron_painted_rusty")       # crossarm (across the street)
    for y in (-0.75, 0.0, 0.75):
        b.cyl((0, y, 8.58), 0.045, 0.22, "z", "insulator_ceramic", 10)
    return name, [b.build(f"{name}_COL", coll)]


def streetlight_lamp():
    """Sodium street lamp head for the end of a streetlight arm (overhead)."""
    name = "Streetlight_Lamp"
    coll = kit.collection("Props/Lighting")
    b = Builder()
    b.box((-0.28, -0.12, 0.0), (0.28, 0.12, 0.12), "lamp_housing_grey")
    b.box((-0.24, -0.09, -0.02), (0.24, 0.09, 0.0), "lamp_sodium_lens")
    return name, [b.build(name, coll)]


def water_tank():
    """Black plastic rooftop water tank (~1000 L) on a low platform."""
    name = "Water_Tank"
    coll = kit.collection("Props/Rooftop")
    b = Builder()
    b.box((-0.6, -0.6, 0.0), (0.6, 0.6, 0.15), "concrete_rough")
    b.cyl((0, 0, 0.85), 0.55, 1.4, "z", "tank_plastic_black", 20)
    for z in (0.45, 0.85, 1.25):
        b.cyl((0, 0, z), 0.565, 0.05, "z", "tank_plastic_black", 20)            # moulded ribs
    b.cyl((0, 0, 1.62), 0.2, 0.06, "z", "tank_plastic_black", 14)               # lid
    return name, [b.build(name, coll)]


STREET_PROPS = [motorcycle, car, auto_rickshaw, neem_tree, electric_pole, streetlight_lamp, water_tank]


def main() -> None:
    kit.reset_scene()
    pieces = [phone()] + [make() for make in STREET_PROPS]
    x = 0.0
    for name, objects in pieces:
        kit.export_glb(objects, OUT / f"{name}.glb")
        print(f"  exported {name}.glb  ({len(objects)} object(s))")
        kit.offset(objects, x)
        x += max(0.5, (bounds_of(objects)[1].x - bounds_of(objects)[0].x) + 1.0)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("KIT DONE", len(pieces), "pieces")


if __name__ == "__main__":
    main()
