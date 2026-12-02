"""Builds the props kit and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_props_kit.py

Outputs:
  assets/models/props/<Piece>.glb               game assets
  art_source/blender/props/props_kit.blend      editable source

Street props (stage 5): Motorcycle_Commuter, Scooter_Commuter, Auto_Rickshaw,
Tree_Neem, Electric_Pole, Electric_Pole_Light, Streetlight_Bracket,
Streetlight_Lamp, Water_Tank (see below). The parked car is the urban kit's
CC0 Poly Haven Car_Covered (tools/blender/build_interior_kit.py -- urban).

Flat interiors (no CC0 model fits): Stove_Gas_2Burner, and Door_Bolt_Right /
Door_Bolt_Left, the bolt and padlock on the outside of a flat that is shut up.

Building fittings: Lamp_Dome, the dome ceiling lamp of the 1st-floor corridor
(the game's fitting is props/lights/dome_light.tscn, which makes its glass glow).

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
from mathutils import Matrix, Vector  # noqa: E402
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

    def rbox(self, centre, size, mat: str, pitch: float = 0.0) -> "Builder":
        """Box of `size` around `centre`, pitched `pitch` degrees about Y
        (positive tips its +X end down: windscreens, aprons, fork legs)."""
        verts = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        rot = Matrix.Rotation(math.radians(pitch), 3, "Y")
        for v in verts:
            v.co = rot @ Vector(v.co[i] * size[i] for i in range(3)) + Vector(centre)
        self._tag({f for v in verts for f in v.link_faces}, mat)
        return self

    def torus(self, centre, major: float, minor: float, axis: str, mat: str, seg: int = 24,
              ring: int = 8) -> "Builder":
        """Ring round `axis` through `centre` (tyres, rims, cable coils). With
        `seg` and `ring` multiples of 4 there are vertices at the extremes, so
        a tyre touches the ground (and its bounds) at a vertex."""
        rings = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            row = []
            for j in range(ring):
                b = 2 * math.pi * j / ring
                r = major + minor * math.cos(b)
                x, y, z = r * math.cos(a), r * math.sin(a), minor * math.sin(b)
                local = {"z": (x, y, z), "x": (z, y, -x), "y": (x, z, -y)}[axis]
                row.append(self.bm.verts.new(Vector(local) + Vector(centre)))
            rings.append(row)
        faces = [self.bm.faces.new((rings[i][j], rings[(i + 1) % seg][j], rings[(i + 1) % seg][(j + 1) % ring],
                                    rings[i][(j + 1) % ring])) for i in range(seg) for j in range(ring)]
        self._tag(faces, mat)
        return self

    def tube(self, points, radius: float, mat: str, sides: int = 8, up=None, section=(1.0, 1.0)) -> "Builder":
        """Capped tube along a polyline (frames, handlebars, brackets, cables).
        Rings sit square to the averaged direction at each point; the first
        ring's +n side faces `up` (default: any). `section` scales the ring
        along n and along t x n (flat strips: mudguards). A straight end
        segment leaves the cap flat on the end point's plane."""
        pts = [Vector(p) for p in points]
        tangents = [(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(len(pts))]
        ref = Vector(up) if up is not None else (Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0)))
        n = (ref - tangents[0] * ref.dot(tangents[0])).normalized()
        rings = []
        for p, t in zip(pts, tangents):
            n = (n - t * n.dot(t)).normalized()    # carried along (parallel transport)
            b = t.cross(n)
            rings.append([self.bm.verts.new(p + (n * math.cos(2 * math.pi * k / sides) * section[0]
                                                 + b * math.sin(2 * math.pi * k / sides) * section[1]) * radius)
                          for k in range(sides)])
        faces = [self.bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % sides], rings[i][(k + 1) % sides]))
                 for i in range(len(rings) - 1) for k in range(sides)]
        faces += [self.bm.faces.new(list(reversed(rings[0]))), self.bm.faces.new(rings[-1])]
        self._tag(faces, mat)
        return self

    def lathe(self, centre, profile, mat: str, segments: int = 24, sharp_degrees: float = 30.0) -> "Builder":
        """Surface of revolution about the vertical through `centre` (buckets,
        pots, anything thrown or moulded round). `profile` is a list of
        (radius, z) points; a radius of 0 closes the surface on the axis.
        Shaded smooth, with a hard edge wherever the profile turns by more
        than `sharp_degrees` (a rim, the foot). With `segments` a multiple of
        4 there are vertices at +-X and +-Y, so the bounds are the radii."""
        c = Vector(centre)
        rows = []
        for radius, z in profile:
            if radius <= 0.0:
                rows.append([self.bm.verts.new(c + Vector((0.0, 0.0, z)))])
            else:
                rows.append([self.bm.verts.new(c + Vector((radius * math.cos(2 * math.pi * k / segments),
                                                           radius * math.sin(2 * math.pi * k / segments), z)))
                             for k in range(segments)])
        faces = []
        for lower, upper in zip(rows, rows[1:]):
            for k in range(segments):
                n = (k + 1) % segments
                if len(lower) == 1 and len(upper) == 1:
                    continue
                if len(lower) == 1:
                    faces.append(self.bm.faces.new((lower[0], upper[n], upper[k])))
                elif len(upper) == 1:
                    faces.append(self.bm.faces.new((lower[k], lower[n], upper[0])))
                else:
                    faces.append(self.bm.faces.new((lower[k], lower[n], upper[n], upper[k])))
        for f in faces:
            f.smooth = True
        for i in range(1, len(profile) - 1):
            if len(rows[i]) == 1:
                continue
            before = Vector((profile[i][0] - profile[i - 1][0], profile[i][1] - profile[i - 1][1]))
            after = Vector((profile[i + 1][0] - profile[i][0], profile[i + 1][1] - profile[i][1]))
            if math.degrees(before.angle(after)) > sharp_degrees:
                for k in range(segments):
                    self.bm.edges.get((rows[i][k], rows[i][(k + 1) % segments])).smooth = False
        self._tag(faces, mat)
        return self

    def build(self, name: str, coll: bpy.types.Collection) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(name)
        for m in self.mats:
            mesh.materials.append(kit.material(m))
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])   # hand-built rings face out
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


def hulled(name: str, objects, coll):
    """Adds the convex hull of the piece as its collider: for round things,
    which a bounding box would overshoot by centimetres at its corners."""
    bm = bmesh.new()
    verts = [bm.verts.new(v.co) for o in objects for v in o.data.vertices]
    result = bmesh.ops.convex_hull(bm, input=verts)
    unused = list({g for g in result["geom_interior"] + result["geom_unused"] if isinstance(g, bmesh.types.BMVert)})
    bmesh.ops.delete(bm, geom=unused, context="VERTS")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")
    mesh = bpy.data.meshes.new(f"{name}_Collision_COLONLY")
    bm.to_mesh(mesh)
    bm.free()
    col = bpy.data.objects.new(mesh.name, mesh)
    coll.objects.link(col)
    col.display_type = "WIRE"
    col.hide_render = True
    return objects + [col]


# --- Vehicles --------------------------------------------------------------------
# Generic (no badges) versions of the commonest Indian street vehicles, at
# their real sizes: a 100-125 cc commuter motorcycle (~1.98 x 0.72 x 1.06 m,
# 18" spoked wheels), a 110 cc scooter (~1.76 x 0.70 x 1.15 m, 10" pressed-
# steel wheels) and a CNG auto-rickshaw (~2.62 x 1.30 x 1.75 m, 8" wheels) in
# Delhi's green body / yellow hood. Paint is the worn-steel CC0 set under a
# flat colour; seats and the hood are the rexine set (tools/textures/
# fetch_polyhaven.py). Each docstring names the parts that set the bounds,
# so tests/specs/props_kit.json states them from the design.

def tyre(b: Builder, x: float, y: float, radius: float, section: float) -> None:
    """Tyre on an axle along Y; its lowest vertex touches Z 0."""
    b.torus((x, y, radius), radius - section / 2, section / 2, "y", "tyre_rubber", 32, 8)


def spoked_wheel(b: Builder, x: float, radius: float, section: float = 0.08, spokes: int = 18) -> None:
    """Motorcycle wheel: tyre, chrome rim, drum-brake hub, laced spokes."""
    tyre(b, x, 0.0, radius, section)
    rim = radius - section + 0.004
    b.torus((x, 0.0, radius), rim, 0.011, "y", "chrome", 32, 6)
    b.cyl((x, 0.0, radius), 0.065, 0.11, "y", "engine_alloy", 16)
    for k in range(spokes):
        a = 2 * math.pi * (k + 0.5) / spokes
        side = 0.045 if k % 2 else -0.045          # laced from alternate hub flanges
        b.tube([(x + 0.05 * math.cos(a + 0.5), side, radius + 0.05 * math.sin(a + 0.5)),
                (x + rim * math.cos(a), 0.0, radius + rim * math.sin(a))], 0.0022, "chrome", 4)


def pressed_wheel(b: Builder, x: float, y: float, radius: float, section: float) -> None:
    """Scooter / auto-rickshaw wheel: tyre on a pressed-steel disc, hub cap."""
    tyre(b, x, y, radius, section)
    b.cyl((x, y, radius), radius - section - 0.004, section * 0.8, "y", "engine_alloy", 20)
    b.cyl((x, y, radius), 0.045, section, "y", "chrome", 12)


def mudguard(b: Builder, x: float, z: float, radius: float, a0: float, a1: float, width: float, mat: str) -> None:
    """Thin curved strip over a wheel, from angle a0 to a1 (degrees, 0 = +X, 90 = up)."""
    arc = [(x + radius * math.cos(math.radians(a)), 0.0, z + radius * math.sin(math.radians(a)))
           for a in range(int(a0), int(a1) + 1, 10)]
    b.tube(arc, 1.0, mat, 8, up=(0, 1, 0), section=(width / 2, 0.006))


def motorcycle():
    """Commuter motorcycle on its centre stand. Bounds: front tyre (X +0.99),
    rear number plate (X -0.99), bar-end grips (Y +-0.36), mirror tops (Z 1.06)."""
    name = "Motorcycle_Commuter"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    r, fx, rx = 0.3, 0.69, -0.54                         # wheelbase 1.23 m
    spoked_wheel(b, fx, r)
    spoked_wheel(b, rx, r)
    # Front end: raked fork, mudguard, headlamp, visor, handlebar, mirrors.
    for y in (-0.075, 0.075):
        b.tube([(fx, y, r), (0.45, y, 0.82)], 0.019, "chrome", 10)
    mudguard(b, fx, r, 0.34, 40, 150, 0.11, "vehicle_paint_red")
    b.cyl((0.44, 0.0, 0.84), 0.04, 0.16, "z", "vehicle_black_matte", 12)         # steering head
    b.cyl((0.56, 0.0, 0.86), 0.085, 0.12, "x", "chrome", 16)                      # headlamp shell
    b.cyl((0.625, 0.0, 0.86), 0.075, 0.012, "x", "lamp_off_glass", 16)
    b.blob((0.5, 0.0, 0.93), 0.12, "vehicle_paint_red", (1.0, 0.85, 0.5))         # visor
    b.cyl((0.47, 0.0, 0.99), 0.045, 0.04, "z", "vehicle_black_matte", 12)         # speedometer
    b.tube([(0.40, -0.355, 0.99), (0.40, -0.30, 0.99), (0.45, -0.12, 0.97), (0.46, 0.0, 0.965),
            (0.45, 0.12, 0.97), (0.40, 0.30, 0.99), (0.40, 0.355, 0.99)], 0.012, "chrome", 8)
    for s in (-1, 1):
        b.tube([(0.40, s * 0.36, 0.99), (0.40, s * 0.25, 0.99)], 0.017, "vehicle_black_matte", 8)   # grips
        b.tube([(0.41, s * 0.22, 0.99), (0.375, s * 0.25, 1.025)], 0.006, "chrome", 6)              # mirror stalk
        b.blob((0.37, s * 0.28, 1.06 - 0.03), 0.06, "vehicle_black_matte", (0.3, 1.0, 0.5))        # mirror
    # Frame, tank, seat, side panels, tail.
    b.tube([(0.44, 0.0, 0.8), (0.3, 0.0, 0.62), (0.2, 0.0, 0.5)], 0.024, "vehicle_black_matte", 8)
    b.tube([(0.44, 0.0, 0.84), (0.1, 0.0, 0.74), (-0.4, 0.0, 0.7), (-0.8, 0.0, 0.72)], 0.022, "vehicle_black_matte", 8)
    b.blob((0.2, 0.0, 0.82), 0.2, "vehicle_paint_red", (1.3, 0.78, 0.55))         # fuel tank
    for s in (-1, 1):
        b.blob((0.06, s * 0.125, 0.78), 0.05, "vehicle_black_matte", (1.2, 0.5, 1.0))   # knee pads
    b.blob((-0.3, 0.0, 0.8), 0.2, "vehicle_seat_black", (1.9, 0.62, 0.32))        # seat
    b.box((-0.36, -0.12, 0.55), (-0.06, 0.12, 0.73), "vehicle_paint_red")         # side panels
    b.blob((-0.66, 0.0, 0.75), 0.16, "vehicle_paint_red", (1.6, 0.6, 0.45))       # tail cowl
    b.box((-0.935, -0.06, 0.72), (-0.9, 0.06, 0.78), "lamp_tail_red")
    b.tube([(-0.86, 0.0, 0.7), (-0.975, 0.0, 0.6)], 0.01, "vehicle_black_matte", 6)
    b.box((-0.99, -0.09, 0.5), (-0.975, 0.09, 0.62), "number_plate_blank")
    mudguard(b, rx, r, 0.34, 80, 200, 0.12, "vehicle_paint_red")
    b.tube([(-0.45, -0.14, 0.86), (-0.7, -0.15, 0.86), (-0.78, 0.0, 0.87), (-0.7, 0.15, 0.86),
            (-0.45, 0.14, 0.86)], 0.012, "chrome", 8)                              # grab rail
    # Engine, swingarm, shocks, chain guard, exhaust, footrests, centre stand.
    b.box((-0.14, -0.12, 0.3), (0.18, 0.12, 0.52), "engine_alloy")
    for k in range(5):                                                             # cylinder fins
        b.rbox((0.21 + 0.015 * k, 0.0, 0.47 + 0.032 * k), (0.15, 0.17, 0.012), "engine_alloy", -20)
    for s in (-1, 1):
        b.tube([(-0.12, s * 0.1, 0.42), (rx, s * 0.1, r)], 0.02, "vehicle_black_matte", 8)
        b.tube([(rx + 0.06, s * 0.13, r + 0.03), (-0.48, s * 0.13, 0.72)], 0.014, "chrome", 8)
        b.tube([(rx + 0.07, s * 0.13, r + 0.09), (-0.485, s * 0.13, 0.62)], 0.032, "vehicle_black_matte", 10)
        b.tube([(-0.16, s * 0.14, 0.32), (-0.24, s * 0.17, 0.06), (-0.24, s * 0.17, 0.0)], 0.012,
               "vehicle_black_matte", 6)                                           # centre stand legs
    b.box((rx + 0.05, 0.115, 0.27), (-0.08, 0.135, 0.37), "vehicle_black_matte")    # chain guard
    b.tube([(0.2, -0.06, 0.4), (0.22, -0.12, 0.28), (0.05, -0.16, 0.25), (-0.27, -0.17, 0.33)], 0.022, "chrome", 8)
    b.cyl((-0.52, -0.17, 0.34), 0.05, 0.5, "x", "chrome", 16)                        # silencer
    b.cyl((-0.776, -0.17, 0.34), 0.032, 0.012, "x", "vehicle_black_matte", 12)
    b.tube([(0.02, -0.26, 0.3), (0.02, 0.26, 0.3)], 0.012, "vehicle_black_matte", 8)
    b.tube([(-0.35, -0.24, 0.42), (-0.35, 0.24, 0.42)], 0.01, "vehicle_black_matte", 8)
    return name, boxed(name, [b.build(name, coll)], coll)


def scooter():
    """Scooter on its centre stand: step-through floor, leg shield, cowl over
    the engine. Bounds: front tyre (X +0.88), rear number plate (X -0.88),
    bar-end grips (Y +-0.35), mirror tops (Z 1.15)."""
    name = "Scooter_Commuter"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    r, fx, rx = 0.225, 0.655, -0.585                    # wheelbase 1.24 m
    pressed_wheel(b, fx, 0.0, r, 0.09)
    pressed_wheel(b, rx, 0.0, r, 0.09)
    paint = "vehicle_paint_blue"
    # Front: link fork, mudguard, leg shield, handlebar cowl with headlamp.
    b.tube([(fx, 0.06, r), (0.52, 0.06, 0.62)], 0.025, "vehicle_black_matte", 8)
    mudguard(b, fx, r, 0.27, 40, 150, 0.12, paint)
    b.rbox((0.45, 0.0, 0.62), (0.06, 0.44, 0.62), paint, -15)                      # leg shield
    b.rbox((0.36, 0.0, 0.6), (0.05, 0.36, 0.5), "vehicle_black_matte", -15)        # inner panel
    b.tube([(0.47, 0.0, 0.9), (0.38, 0.0, 0.95)], 0.03, "vehicle_black_matte", 8)  # steering column
    b.blob((0.38, 0.0, 0.98), 0.16, paint, (0.9, 0.95, 0.4))                       # handlebar cowl
    b.cyl((0.52, 0.0, 0.98), 0.06, 0.04, "x", "lamp_off_glass", 16)
    b.tube([(0.36, -0.345, 0.99), (0.36, 0.345, 0.99)], 0.012, "chrome", 8)
    for s in (-1, 1):
        b.tube([(0.36, s * 0.35, 0.99), (0.36, s * 0.24, 0.99)], 0.017, "vehicle_black_matte", 8)
        b.tube([(0.36, s * 0.2, 1.0), (0.335, s * 0.25, 1.1)], 0.006, "chrome", 6)
        b.blob((0.33, s * 0.27, 1.15 - 0.055 * 0.55), 0.055, "vehicle_black_matte", (0.3, 1.0, 0.55))
    # Floorboard, body cowl, seat, rear.
    b.box((-0.2, -0.12, 0.2), (0.3, 0.12, 0.27), "vehicle_black_matte")
    b.box((-0.18, -0.19, 0.27), (0.33, 0.19, 0.33), "vehicle_black_matte")         # rubber floor mat
    b.blob((-0.44, 0.0, 0.6), 0.42, paint, (1.0, 0.47, 0.5))                       # body cowl
    b.blob((-0.4, 0.0, 0.83), 0.33, "vehicle_seat_black", (1.1, 0.42, 0.17))      # seat
    b.tube([(-0.62, -0.16, 0.84), (-0.8, -0.12, 0.85), (-0.84, 0.0, 0.85), (-0.8, 0.12, 0.85),
            (-0.62, 0.16, 0.84)], 0.012, "chrome", 8)                              # grab rail
    b.box((-0.865, -0.1, 0.6), (-0.835, 0.1, 0.68), "lamp_tail_red")
    b.box((-0.88, -0.1, 0.43), (-0.865, 0.1, 0.55), "number_plate_blank")
    mudguard(b, rx, r, 0.27, 100, 200, 0.12, "vehicle_black_matte")
    # Engine/CVT unit (+Y), exhaust (-Y), centre stand.
    b.box((-0.62, 0.06, 0.16), (-0.12, 0.17, 0.36), "engine_alloy")
    b.tube([(-0.2, -0.08, 0.2), (-0.4, -0.15, 0.24)], 0.025, "chrome", 8)
    b.cyl((-0.62, -0.17, 0.28), 0.055, 0.4, "x", "vehicle_black_matte", 16)
    for s in (-1, 1):
        b.tube([(-0.25, s * 0.12, 0.2), (-0.3, s * 0.15, 0.05), (-0.3, s * 0.15, 0.0)], 0.012,
               "vehicle_black_matte", 6)
    return name, boxed(name, [b.build(name, coll)], coll)


def auto_rickshaw():
    """CNG auto-rickshaw, hood up, side curtains rolled. Bounds: front bumper
    (X +1.30), hood's back panel (X -1.32), hood edge rolls (Y +-0.65), hood
    top (Z 1.75)."""
    name = "Auto_Rickshaw"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    r, fx, rx, track = 0.2, 0.98, -0.78, 0.56
    body, hood = "vehicle_paint_green", "canopy_rexine_yellow"
    pressed_wheel(b, fx, 0.0, r, 0.1)
    pressed_wheel(b, rx, -track, r, 0.1)
    pressed_wheel(b, rx, track, r, 0.1)
    # Chassis and the rear tub (the passenger bench sits on it). Boxes that meet
    # are offset a few mm so no two corners coincide (the validator's duplicate check).
    b.box((-1.18, -0.6, 0.28), (0.72, 0.6, 0.335), "vehicle_black_matte")
    b.box((-1.3, -0.585, 0.33), (-0.38, 0.585, 0.555), body)                         # rear tub
    for s in (-1, 1):
        y0, y1 = sorted((s * 0.585, s * 0.64))
        b.box((-1.305, y0, 0.32), (-0.375, y1, 0.78), body)                        # tub sides
        y0, y1 = sorted((s * 0.56, s * 0.64))
        b.box((-0.375, y0, 0.3), (0.62, y1, 0.46), body)                           # door sills
    b.box((-1.3, -0.58, 0.555), (-1.26, 0.58, 0.78), body)                          # tub back
    # Nose: lower panel, sloping cowl, mudguard, headlamp, bumper.
    b.box((0.55, -0.42, 0.3), (1.12, 0.42, 0.66), body)
    b.rbox((0.84, 0.0, 0.72), (0.52, 0.8, 0.14), body, 16)
    mudguard(b, fx, r, 0.26, 20, 160, 0.16, "vehicle_black_matte")
    b.cyl((1.13, 0.0, 0.58), 0.075, 0.06, "x", "chrome", 16)
    b.cyl((1.163, 0.0, 0.58), 0.065, 0.01, "x", "lamp_off_glass", 16)
    b.tube([(1.12, -0.44, 0.4), (1.27, -0.40, 0.4), (1.27, -0.38, 0.4), (1.27, 0.38, 0.4), (1.27, 0.40, 0.4),
            (1.12, 0.44, 0.4)], 0.03, "chrome", 8)
    b.box((1.235, -0.13, 0.43), (1.255, 0.13, 0.53), "number_plate_blank")
    # Cab: windscreen, handlebar, steering column, driver's seat, grab bar.
    b.rbox((0.66, 0.0, 1.13), (0.012, 1.08, 0.6), "glass_vehicle", -8)
    b.tube([(0.9, 0.0, 0.62), (0.62, 0.0, 0.97)], 0.025, "vehicle_black_matte", 8)
    b.tube([(0.6, -0.325, 0.98), (0.6, 0.325, 0.98)], 0.013, "chrome", 8)
    for s in (-1, 1):
        b.tube([(0.6, s * 0.33, 0.98), (0.6, s * 0.23, 0.98)], 0.018, "vehicle_black_matte", 8)
    b.blob((0.38, 0.0, 0.7), 0.2, "vehicle_seat_black", (1.0, 1.1, 0.3))
    b.tube([(0.1, -0.58, 0.6), (0.1, -0.58, 1.0), (0.1, 0.58, 1.0), (0.1, 0.58, 0.6)], 0.015, "chrome", 8)
    # Passenger bench and backrest.
    b.box((-1.08, -0.58, 0.555), (-0.48, 0.58, 0.7), "vehicle_seat_black")
    b.box((-1.255, -0.58, 0.7), (-1.15, 0.58, 1.12), "vehicle_seat_black")
    # Hood: posts, rexine top with rolled edges and a front lip, back panel,
    # rear quarters, rolled-up side curtains.
    for x in (-1.22, 0.62):
        for y in (-0.6, 0.6):
            b.tube([(x, y, 0.6), (x, y, 1.62)], 0.022, "vehicle_black_matte", 8)
    b.box((-1.3, -0.57, 1.62), (0.7, 0.57, 1.72), hood)
    for s in (-1, 1):
        b.tube([(-1.3, s * 0.57, 1.67), (0.7, s * 0.57, 1.67)], 0.08, hood, 8)
        y0, y1 = sorted((s * 0.6, s * 0.63))
        b.box((-1.3, y0, 0.78), (-0.75, y1, 1.6), "canopy_rexine_black")
        b.tube([(-0.74, s * 0.6, 1.55), (0.58, s * 0.6, 1.55)], 0.045, "canopy_rexine_black", 8)
    b.tube([(0.7, -0.57, 1.665), (0.7, 0.57, 1.665)], 0.07, hood, 8)
    b.box((-1.32, -0.6, 0.78), (-1.28, 0.6, 1.62), "canopy_rexine_black")
    # Rear: tail lamps, number plate, engine and exhaust under the tub.
    for s in (-1, 1):
        y0, y1 = sorted((s * 0.4, s * 0.55))
        b.box((-1.316, y0, 0.6), (-1.29, y1, 0.7), "lamp_tail_red")
    b.box((-1.315, -0.13, 0.4), (-1.295, 0.13, 0.52), "number_plate_blank")
    b.box((-1.1, -0.3, 0.12), (-0.6, 0.3, 0.33), "engine_alloy")
    b.tube([(-0.7, -0.3, 0.18), (-1.0, -0.4, 0.2), (-1.25, -0.42, 0.2)], 0.03, "chrome", 8)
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


POLE_H = 9.0
# Where the lamp head (Streetlight_Lamp, top 0.12 above its pivot) hangs off
# each bracket: the bracket arm's end, relative to the piece's pivot. Godot's
# street generator (tools/greybox/gen_street.py) uses the same numbers.
POLE_ARM_END = (0.0, -1.95, 7.3)         # Electric_Pole_Light: over the road (Blender -Y = Godot +Z)
POLE_ARM_R = 0.03
BRACKET_ARM_END = (0.0, -1.5, 0.3)       # Streetlight_Bracket, from its wall plate
BRACKET_ARM_R = 0.025


def pole_radius(z: float) -> float:
    """Half-diagonal of the tapered square concrete pole at height z."""
    return 0.15 - 0.06 * z / POLE_H


def concrete_pole(b: Builder) -> None:
    """Tapered square (4-sided) concrete pole, crossarm across the street,
    three pin insulators for the power lines."""
    b.cyl((0, 0, POLE_H / 2), 0.15, POLE_H, "z", "concrete_rough", 4, radius_top=0.09)
    b.box((-0.08, -0.85, 8.35), (0.08, 0.85, 8.47), "iron_painted_rusty")
    for y in (-0.75, 0.0, 0.75):
        b.cyl((0, y, 8.58), 0.045, 0.22, "z", "insulator_ceramic", 10)


def electric_pole():
    """Concrete distribution pole (tapered, 9 m) with a crossarm and insulators."""
    name = "Electric_Pole"
    coll = kit.collection("Props/Utilities")
    b = Builder()
    concrete_pole(b)
    return name, [b.build(f"{name}_COL", coll)]


def sleeve(b: Builder, z: float, height: float, mat: str) -> None:
    """Clamp band round the pole at height z (same 4-sided section, 1.5 cm out)."""
    b.cyl((0, 0, z), pole_radius(z) + 0.015, height, "z", mat, 4)


def electric_pole_light():
    """The street's concrete pole carrying the power lines AND a sodium
    streetlight, Indian style: a galvanised bracket arm clamped to the pole
    bends up and out over the road (POLE_ARM_END), with a strut under it.
    Spare cable hangs coiled on the back of the pole and a cable runs down its
    side into the ground. The pole collides (`_COL`, like Electric_Pole); the
    fittings are above head height or hug the pole (`_Fittings_Detail`, no
    collision). Bounds: crossarm (Y +-0.85 ... arm end Y -1.95), coil (X +-0.29),
    pole (Z 0..9)."""
    name = "Electric_Pole_Light"
    coll = kit.collection("Props/Utilities")
    pole = Builder()
    concrete_pole(pole)
    fit = Builder()
    ax, ay, az = POLE_ARM_END
    fit.tube([(0, -0.05, 6.75), (0, -0.5, 6.8), (0, -0.95, 6.95), (0, -1.35, 7.15), (0, -1.65, 7.27),
              (0, -1.8, az), (ax, ay, az)], POLE_ARM_R, "lamp_housing_grey", 10)
    fit.tube([(0, -0.07, 6.15), (0, -0.55, 6.5), (0, -0.95, 6.92)], 0.018, "lamp_housing_grey", 8)
    sleeve(fit, 6.75, 0.08, "iron_painted_rusty")
    sleeve(fit, 6.15, 0.06, "iron_painted_rusty")
    sleeve(fit, 4.92, 0.05, "iron_painted_rusty")                                  # coil hook band
    # Spare cable coiled on the back (+Y) of the pole, hung from the band.
    for k, (radius, dx, dz) in enumerate(((0.26, -0.02, 0.0), (0.24, 0.0, 0.025), (0.275, 0.015, -0.02))):
        fit.torus((dx, 0.14 + 0.014 * k, 4.66 + dz), radius, 0.011, "y", "tyre_rubber", 24, 4)
    # A cable down the pole's +X edge, from the crossarm into the ground.
    drop = [(0.1, 0.0, 8.3), (pole_radius(6.0) + 0.02, 0.0, 6.0), (pole_radius(3.0) + 0.02, 0.0, 3.0),
            (pole_radius(0.6) + 0.02, 0.0, 0.6), (0.2, 0.0, 0.05), (0.2, 0.0, 0.0)]
    fit.tube(drop, 0.01, "tyre_rubber", 6)
    return name, [pole.build(f"{name}_COL", coll), fit.build(f"{name}_Fittings_Detail", coll)]


def streetlight_bracket():
    """Wall-mounted streetlight bracket for the narrow back road and lanes
    (no pole on a 1 m pavement): a plate bolted to the facade and a bent
    galvanised arm out over the road, strut underneath; the lamp head hangs
    at BRACKET_ARM_END. Pivot: centre of the plate's back, on the wall
    plane; the arm sticks out toward -Y (Godot +Z). Overhead: no collision."""
    name = "Streetlight_Bracket"
    coll = kit.collection("Props/Lighting")
    b = Builder()
    ax, ay, az = BRACKET_ARM_END
    b.box((-0.08, -0.02, -0.15), (0.08, 0.0, 0.15), "iron_painted_rusty")
    b.tube([(0, -0.01, 0.06), (0, -0.4, 0.1), (0, -0.85, 0.19), (0, -1.2, 0.27), (0, -1.38, az), (ax, ay, az)],
           BRACKET_ARM_R, "lamp_housing_grey", 10)
    b.tube([(0, -0.01, -0.11), (0, -0.4, 0.0), (0, -0.8, 0.17)], 0.015, "lamp_housing_grey", 8)
    return name, [b.build(name, coll)]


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


STREET_PROPS = [motorcycle, scooter, auto_rickshaw, neem_tree, electric_pole, electric_pole_light,
                streetlight_bracket, streetlight_lamp, water_tank]


# --- Flat interiors ---------------------------------------------------------------

def stove_gas():
    """Two-burner LPG stove, the kind on every Indian kitchen platform: a
    stainless body 60 x 30 cm on four stub feet, two brass burners in black
    drip trays under cast-iron pan supports, two knobs on the front, the gas
    inlet at the back. Pivot: centre of the body on the surface it stands on;
    front (knobs) toward -Y (Godot +Z). Collides as its bounding box: a pot
    stands on the pan supports, which are its top. Bounds: body (X +-0.30),
    knobs (Y -0.17), gas inlet (Y +0.18), feet (Z 0), pan supports (Z 0.112)."""
    name = "Stove_Gas_2Burner"
    coll = kit.collection("Props/Household")
    b = Builder()
    for fx in (-0.26, 0.26):
        for fy in (-0.115, 0.115):
            b.cyl((fx, fy, 0.0125), 0.012, 0.025, "z", "vehicle_black_matte", 8)
    b.box((-0.30, -0.15, 0.025), (0.30, 0.15, 0.085), "steel_stainless")
    for cx in (-0.15, 0.15):
        b.cyl((cx, 0.0, 0.087), 0.085, 0.004, "z", "vehicle_black_matte", 20)           # drip tray
        b.cyl((cx, 0.0, 0.098), 0.04, 0.018, "z", "brass_worn", 16, radius_top=0.032)   # burner head
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):                               # pan support prongs
            near, far = (cx + 0.045 * dx, 0.045 * dy), (cx + 0.095 * dx, 0.095 * dy)
            half = (0.004 * abs(dy), 0.004 * abs(dx))
            b.box((min(near[0], far[0]) - half[0], min(near[1], far[1]) - half[1], 0.089),
                  (max(near[0], far[0]) + half[0], max(near[1], far[1]) + half[1], 0.112), "vehicle_black_matte")
        b.cyl((cx, -0.16, 0.055), 0.018, 0.02, "y", "vehicle_black_matte", 12)          # knob
    b.cyl((0.2, 0.165, 0.05), 0.006, 0.03, "y", "brass_worn", 8)                        # gas inlet
    return name, boxed(name, [b.build(name, coll)], coll)


def door_bolt(side: int):
    """Sliding door bolt ("aldrop", 10 inch) with its padlock: what is on the
    outside of a flat that has been shut up. A back plate on the door, the rod
    in three guides, thrown 6 cm past the plate into the door frame; its flat
    handle hangs over a staple, and a 55 mm brass padlock hangs from that.
    side +1 (Door_Bolt_Right): the rod throws to the right as you face it;
    -1 (Door_Bolt_Left) is its mirror image, for doors hinged the other way.
    Pivot: on the door's surface, on the rod's centre line, 4.5 cm from the
    plate's latch end; the piece stands out toward -Y (Godot +Z). It all sits
    within 4.1 cm of the door, inside the door's recess: visual only
    (`_Detail`, no collision), like the door handle. Bounds (Right): plate
    (X -0.20), rod end (X +0.105), padlock (Y -0.0405, Z -0.123), plate (Z +0.025)."""
    name = "Door_Bolt_Right" if side > 0 else "Door_Bolt_Left"
    coll = kit.collection("Props/DoorHardware")
    b = Builder()

    def part(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: str) -> None:
        xa, xb = sorted((x0 * side, x1 * side))
        b.box((xa, y0, z0), (xb, y1, z1), mat)

    part(-0.20, 0.045, -0.003, 0.0, -0.025, 0.025, "iron_painted_rusty")                 # back plate
    for guide in (-0.185, -0.075, 0.015):
        part(guide, guide + 0.02, -0.026, -0.003, -0.017, 0.017, "iron_painted_rusty")
    b.cyl((-0.045 * side, -0.0145, 0.0), 0.008, 0.30, "x", "engine_alloy", 12)           # rod, X -0.195..0.105
    part(-0.14, -0.10, -0.0245, -0.0205, -0.07, 0.008, "engine_alloy")                   # handle, hanging down
    b.torus((-0.12 * side, -0.0245, -0.055), 0.011, 0.003, "x", "iron_painted_rusty", 12, 6)   # staple
    b.torus((-0.12 * side, -0.0285, -0.069), 0.014, 0.0035, "y", "chrome", 16, 6)        # padlock shackle
    part(-0.1475, -0.0925, -0.0405, -0.0165, -0.123, -0.075, "brass_worn")               # padlock body
    return name, [b.build(f"{name}_Detail", coll)]


def door_bolt_right():
    return door_bolt(1)


def door_bolt_left():
    return door_bolt(-1)


def bucket_plastic(colour: str, water: float):
    """Plastic bucket, about 15 litres: the one that stands in every Indian
    bathroom, and under every leak. 30 cm across the rim, 22 cm across the
    foot, 29 cm high, with a wire handle that has fallen against its side.
    Water stands in it up to `water` metres above the floor: a dark, still
    surface. Pivot: centre of the foot on the floor; the handle lies toward
    -Y (Godot +Z). Collides as its convex hull. Bounds: the handle's lugs
    (X +-0.162), the rim (Y +-0.15, Z 0.29), the foot (Z 0)."""
    name = f"Bucket_Plastic_{colour.capitalize()}"
    plastic = f"plastic_bucket_{colour}"
    coll = kit.collection("Props/Household")
    b = Builder()
    outer_foot, outer_top = (0.110, 0.005), (0.143, 0.275)
    inner_top, inner_foot = (0.139, 0.287), (0.107, 0.008)
    b.lathe((0, 0, 0), [(0.0, 0.0), (0.106, 0.0), outer_foot, outer_top, (0.150, 0.277), (0.150, 0.287),
                        (0.147, 0.290), (0.141, 0.290), inner_top, inner_foot, (0.0, 0.008)], plastic)
    # The water reaches 1.5 mm into the wall (which is 4 mm thick or more),
    # so there is no gap round its edge and no shared plane either.
    slope = (inner_top[0] - inner_foot[0]) / (inner_top[1] - inner_foot[1])
    water_r = inner_foot[0] + (water - inner_foot[1]) * slope + 0.0015
    b.lathe((0, 0, 0), [(0.0, water - 0.003), (water_r, water - 0.003), (water_r, water), (0.0, water)], "water_still")
    for side in (-1, 1):                                                   # the handle's lugs, under the rim
        b.box((min(side * 0.140, side * 0.162), -0.012, 0.255), (max(side * 0.140, side * 0.162), 0.012, 0.280), plastic)
    handle_r, lug_z, lie = 0.158, 0.268, math.radians(30.0)                # fallen 30 degrees below level
    b.tube([(handle_r * math.cos(t), -handle_r * math.sin(t) * math.cos(lie), lug_z - handle_r * math.sin(t) * math.sin(lie))
            for t in (math.pi * i / 18 for i in range(19))], 0.003, "engine_alloy", 6)
    return name, hulled(name, [b.build(name, coll)], coll)


def bucket_plastic_red():
    return bucket_plastic("red", 0.235)      # nearly full: nobody has emptied it


def bucket_plastic_blue():
    return bucket_plastic("blue", 0.11)


ROOM_PROPS = [stove_gas, door_bolt_right, door_bolt_left, bucket_plastic_red, bucket_plastic_blue]


# --- Building fittings ------------------------------------------------------------

def lamp_dome():
    """Ceiling dome lamp, the flush fitting of a corridor that is looked
    after: a white enamelled pan screwed to the ceiling, a brass ring 26 cm
    across round its edge, and in the ring a shallow opal glass dome, 8.5 cm
    below the ceiling at its lowest. The bulb inside is not modelled: the
    glass is opal. `<name>_Glass` is an object of its own, so that the game
    can make it glow and go dark (props/lights/dome_light.tscn). Pivot: the
    centre of the pan's back, on the ceiling; the lamp hangs toward -Z.
    Overhead: no collision. Bounds: the ring (X, Y +-0.13), the pan's back
    (Z 0), the lowest point of the glass (Z -0.085)."""
    name = "Lamp_Dome"
    coll = kit.collection("Props/Lighting")
    pan = Builder()
    pan.lathe((0, 0, 0), [(0.0, 0.0), (0.122, 0.0), (0.122, -0.020), (0.0, -0.020)], "lamp_enamel_white", 32)
    pan.torus((0, 0, -0.022), 0.1235, 0.0065, "z", "brass_worn", 32, 8)       # out to 0.130, in to 0.117
    # The glass: half an ellipsoid, its edge 1.5 mm inside the ring's bead (so
    # it comes out of the brass, with no gap and no shared plane), closed
    # behind by a flat back 1.5 mm under the pan.
    edge_r, edge_z, low_z, steps = 0.1185, -0.022, -0.085, 10
    curve = [(edge_r * math.cos(math.radians(90.0 * i / steps)),
              edge_z + (low_z - edge_z) * math.sin(math.radians(90.0 * i / steps))) for i in range(steps)]
    glass = Builder()
    glass.lathe((0, 0, 0), [(0.0, -0.0215), (edge_r, -0.0215)] + curve + [(0.0, low_z)], "lamp_glass_opal", 32)
    return name, [pan.build(name, coll), glass.build(f"{name}_Glass", coll)]


BUILDING_PROPS = [lamp_dome]


def main() -> None:
    kit.reset_scene()
    pieces = [phone()] + [make() for make in STREET_PROPS + ROOM_PROPS + BUILDING_PROPS]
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
