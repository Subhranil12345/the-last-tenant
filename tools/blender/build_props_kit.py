"""Builds the props kit and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_props_kit.py

Outputs:
  assets/models/props/<Piece>.glb               game assets
  art_source/blender/props/props_kit.blend      editable source

Street props (stage 5): Motorcycle_Commuter, Scooter_Commuter, Toto_ERickshaw,
Electric_Pole, Electric_Pole_Light, Streetlight_Bracket,
Streetlight_Lamp, Water_Tank (see below). The parked car is the urban kit's
CC0 Poly Haven Car_Covered (tools/blender/build_interior_kit.py -- urban).

Flat interiors (no CC0 model fits): Stove_Gas_2Burner, and Door_Bolt_Right /
Door_Bolt_Left, the bolt and padlock on the outside of a flat that is shut up.
Necklace_Heart: Puja's necklace (gold cable chain, heart pendant), lying on
the floor of 307 and turned over in the item inspector. The two vehicles and
the necklace are shaped in tools/blender/vehicle_parts.py (no CC0 download
fits: owner, 3 Dec 2026).

Building fittings: Lamp_Dome, the dome ceiling lamp of the 1st-floor corridor
(the game's fitting is props/lights/dome_light.tscn, which makes its glass glow);
Lamp_Emergency, the battery twin-spot emergency lamp (props/lights/
emergency_light.tscn); Gate_Chain, the chain and padlock that lock the compound
gate once it has slammed; Gate_Steel and Gate_Steel_Fittings, the compound's
steel pedestrian gate (props/door/steel_gate.tscn).

Doors and the gate, varied (owner's playtest, 10 Dec 2026; see the section of
that name): Door_Panelled_Broken (a hole smashed through it), Door_Boards
(boards nailed over a sealed doorway), Door_Grille (an iron safety grille the
size of the leaf, with its fittings), Door_Toran (a dried marigold toran over
a doorway), Door_Nameplate (a blank brass plate) and Gate_Chain_Loose (the
gate's chain without its padlock, hanging free to swing). Boards, nails and
splinters come from tools/blender/salvage_parts.py.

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
import salvage_parts as salvage  # noqa: E402
import vehicle_parts as parts  # noqa: E402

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
        self.frames: list = []     # UV frames of boards (salvage_parts.frame), applied after box projection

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

    def soft(self, centre, size, radius: float, mat: str, segments: int = 3) -> "Builder":
        """A soft box (a cushion, a folded futon, folded clothes, a shoe's
        upper): `size` round `centre`, every edge rounded by `radius`
        (bevelled inward, so its bounds stay `size`), shaded smooth."""
        verts = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        for v in verts:
            v.co = Vector(centre[i] + v.co[i] * size[i] for i in range(3))
        sides = {f for v in verts for f in v.link_faces}
        # Bevel replaces the original side faces in Blender 5.3. Let the
        # replacement faces inherit the intended finish from the start.
        self._tag(sides, mat)
        edges = list({e for v in verts for e in v.link_edges})
        r = min(radius, *(x * 0.49 for x in size))
        result = bmesh.ops.bevel(self.bm, geom=list(verts) + edges, offset=r, offset_type="OFFSET",
                                 segments=segments, profile=0.5, affect="EDGES", clamp_overlap=True)
        faces = {f for f in sides if f.is_valid} | set(result["faces"])
        for f in faces:
            f.smooth = True
        self._tag(faces, mat)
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
        salvage.apply_frames(self.bm, self.frames)                        # boards: grain along each board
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
# 18" spoked wheels), a 110 cc scooter (~1.76 x 0.70 x 1.15 m, 10" cast
# wheels) and a battery e-rickshaw, the "toto" (~2.74 x 1.0 x 1.78 m, 12"
# wheels; it replaced the CNG auto-rickshaw, owner 3 Dec 2026), all shaped in
# tools/blender/vehicle_parts.py. Paint is the worn-steel CC0 set under a
# flat colour; seats are the rexine set (tools/textures/fetch_polyhaven.py). Each docstring names the parts that set the bounds,
# so tests/specs/props_kit.json states them from the design.

def motorcycle():
    """Commuter motorcycle on its centre stand (tools/blender/vehicle_parts.py).
    Bounds: front tyre (X +0.99), rear number plate (X -0.99), bar-end grips
    (Y +-0.36), mirror tops (Z 1.06)."""
    name = "Motorcycle_Commuter"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    parts.motorcycle(b)
    return name, boxed(name, [b.build(name, coll)], coll)


def scooter():
    """Step-through scooter on its centre stand (tools/blender/vehicle_parts.py).
    Bounds: front tyre (X +0.88), rear number plate (X -0.88), bar-end grips
    (Y +-0.35), mirror tops (Z 1.15)."""
    name = "Scooter_Commuter"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    parts.scooter(b)
    return name, boxed(name, [b.build(name, coll)], coll)


def necklace():
    """Puja's necklace, lying on the floor (tools/blender/vehicle_parts.py):
    gold cable chain in a slack loop, heart pendant toward Godot +Z. Picked
    up and turned over in the item inspector; props/necklace/ gives it its
    interaction box, so no collision here."""
    name = "Necklace_Heart"
    coll = kit.collection("Props/Room")
    b = Builder()
    links = parts.necklace(b)
    print(f"  necklace: {links} links")
    return name, [b.build(name, coll)]


def toto():
    """Battery e-rickshaw, the "toto" (tools/blender/vehicle_parts.py).
    Bounds: front tyre (X +1.37), rear number plate (X -1.37), roof edges
    (Y +-0.50), roof top (Z 1.78)."""
    name = "Toto_ERickshaw"
    coll = kit.collection("Props/Vehicles")
    b = Builder()
    parts.toto(b)
    return name, boxed(name, [b.build(name, coll)], coll)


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


STREET_PROPS = [motorcycle, scooter, toto, electric_pole, electric_pole_light,
                streetlight_bracket, streetlight_lamp, water_tank]


# --- Flat interiors ---------------------------------------------------------------

def stove_gas():
    """Compact enamel fish-grill stove, retaining the old pan and gas connection points."""
    name = "Stove_Gas_2Burner"
    coll = kit.collection("Props/Household")
    b = Builder()
    iron, steel, brass = "vehicle_black_matte", "duct_galvanised", "brass_worn"
    for fx in (-0.26, 0.26):
        for fy in (-0.115, 0.115):
            b.cyl((fx, fy, 0.009), 0.016, 0.018, "z", iron, 16)
    b.soft((0, 0, 0.047), (0.594, 0.294, 0.062), 0.009, steel)
    b.soft((0, 0, 0.077), (0.6, 0.3, 0.014), 0.006, "stove_enamel")
    b.soft((0, -0.148, 0.046), (0.22, 0.009, 0.049), 0.004, iron)
    b.soft((0, -0.155, 0.049), (0.18, 0.009, 0.026), 0.004, "steel_stainless")
    b.soft((0, -0.164, 0.061), (0.207, 0.012, 0.012), 0.004, iron)
    for i in range(27):
        b.box((-0.131+i*.01, .12, .083), (-.127+i*.01, .139, .085), iron)
    for cx in (-0.15, 0.15):
        b.lathe((cx, 0, 0), [(0,.084),(.082,.084),(.085,.087),(.084,.091),(.078,.091),(.069,.086),(0,.086)],iron,40)
        b.torus((cx,0,.089),.088,.003,"z",steel,40)
        b.cyl((cx,0,.094),.035,.015,"z",brass,40)
        b.cyl((cx,0,.102),.036,.005,"z",iron,40)
        b.torus((cx,0,.105),.027,.0012,"z",brass,32)
        for i in range(24):
            a = math.tau * i / 24
            co, si = math.cos(a), math.sin(a)
            b.cyl((cx+.035*co,.035*si,.096),.002,.007,"z",iron,6)
            if i % 4 == 0:
                b.tube([(cx+r*co,r*si,z) for r,z in [(.099,.084),(.092,.102),(.077,.108),(.046,.108)]],.004,iron,8)
        k = cx * 1.31
        b.cyl((k,-.149,.046),.023,.007,"y",iron,32)
        b.cyl((k,-.157,.046),.017,.014,"y",steel,32)
        b.soft((k,-.164,.046),(.01,.012,.031),.002,iron)
        b.box((k-.001,-.17,.052),(k+.001,-.169,.06),brass)
        for i in range(9):
            a = math.pi*i/8
            b.cyl((k+.026*math.cos(a),-.148,.043+.026*math.sin(a)),.0014,.004,"y",iron,8)
    b.cyl((0.2, 0.165, 0.05), 0.006, 0.03, "y", brass, 16)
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


ROOM_PROPS = [stove_gas, door_bolt_right, door_bolt_left, bucket_plastic_red, bucket_plastic_blue, necklace]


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


# The battery emergency lamp (owner, 4 Dec 2026, Phase 2: "battery emergency
# light fittings"; docs/part1_revised_design_2026-12-04.md, section 7): the
# common wall-mounted twin-spot kind, an off-white box with two round lamp
# heads tilted down on short necks.
EMERGENCY_HALF_W, EMERGENCY_DEPTH, EMERGENCY_HALF_H = 0.16, 0.075, 0.06
EMERGENCY_HEAD_X, EMERGENCY_HEAD_R, EMERGENCY_HEAD_LEN = 0.105, 0.034, 0.05
EMERGENCY_HEAD_BACK = (-0.03, 0.125)              # y, z of the back of each head
EMERGENCY_TILT = 35.0                              # degrees down from straight out
EMERGENCY_LENS_R, EMERGENCY_LENS_PROUD = 0.03, 0.003


def emergency_head_axes() -> tuple[Vector, Vector]:
    """The heads' axis (out of the lens) and the direction square to it that
    points down and toward the wall (a tube's ring has a vertex on it)."""
    tilt = math.radians(EMERGENCY_TILT)
    return (Vector((0.0, -math.cos(tilt), -math.sin(tilt))), Vector((0.0, math.sin(tilt), -math.cos(tilt))))


def lamp_emergency():
    """Battery emergency lamp, twin spot: the box (32 x 7.5 x 12 cm) holds the
    battery, with a dark grille, a switch and an amber charge light on its
    front; two lamp heads (6.8 cm across) on short necks on top, tilted 35
    degrees down from straight out. `<name>_Glass` is the two lenses, an
    object of its own so that the game can make them glow and go dark
    (props/lights/emergency_light.tscn). Pivot: the centre of the box's back,
    on the wall; the lamp stands out toward -Y (Godot +Z). Overhead (mounted
    above head height): no collision. Bounds (emergency_bounds()): the box
    (X +-0.16, Y 0 at the back, Z -0.06 at the bottom), the lenses' upper
    rims in front (Y), the heads' backs on top (Z)."""
    name = "Lamp_Emergency"
    coll = kit.collection("Props/Lighting")
    body = Builder()
    body.box((-EMERGENCY_HALF_W, -EMERGENCY_DEPTH, -EMERGENCY_HALF_H), (EMERGENCY_HALF_W, 0.0, EMERGENCY_HALF_H),
             "lamp_enamel_white")
    body.box((-0.1, -EMERGENCY_DEPTH - 0.0015, -0.036), (0.1, -EMERGENCY_DEPTH, -0.012), "vehicle_black_matte")  # grille
    body.box((-0.145, -EMERGENCY_DEPTH - 0.004, -0.032), (-0.125, -EMERGENCY_DEPTH, -0.016), "lamp_housing_grey")  # switch
    body.cyl((0.13, -EMERGENCY_DEPTH - 0.0015, -0.024), 0.0035, 0.003, "y", "lamp_indicator_amber", 8)        # charge light
    axis, down = emergency_head_axes()
    glass = Builder()
    for side in (-1, 1):
        back = Vector((side * EMERGENCY_HEAD_X, *EMERGENCY_HEAD_BACK))
        front = back + axis * EMERGENCY_HEAD_LEN
        body.tube([Vector((side * EMERGENCY_HEAD_X, -0.035, EMERGENCY_HALF_H - 0.005)),
                   Vector((side * EMERGENCY_HEAD_X, -0.04, back.z - 0.01))], 0.01, "lamp_housing_grey", 12)   # neck
        body.tube([back, front], EMERGENCY_HEAD_R, "lamp_enamel_white", 16, up=down)                       # head
        glass.tube([front - axis * 0.002, front + axis * EMERGENCY_LENS_PROUD], EMERGENCY_LENS_R,
                   "lamp_off_glass", 16, up=down)                                                          # lens
    return name, [body.build(name, coll), glass.build(f"{name}_Glass", coll)]


def emergency_bounds() -> tuple[Vector, Vector]:
    """What sets the emergency lamp's bounds (tests/specs/props_kit.json)."""
    axis, down = emergency_head_axes()
    back = Vector((0.0, *EMERGENCY_HEAD_BACK))
    lens_rim = back + axis * (EMERGENCY_HEAD_LEN + EMERGENCY_LENS_PROUD) - down * EMERGENCY_LENS_R
    head_top = back - down * EMERGENCY_HEAD_R
    return (Vector((-EMERGENCY_HALF_W, lens_rim.y, -EMERGENCY_HALF_H)), Vector((EMERGENCY_HALF_W, 0.0, head_top.z)))


# The chain on the compound gate (owner, 4 Dec 2026, Phase 2: "a physical
# chain and padlock on the compound gate"; docs/part1_revised_design_
# 2026-12-04.md, section 5). It is there only once the gate has slammed. A
# heavy steel chain is wound round the stem of the knob on the gate's bolt
# (gate_steel_fittings; it was the flat door's lever handle until the gate
# became steel, 4 Dec 2026, and the knob took the lever's place), its
# two strands pulled round the corner of the opening's jamb to an eye bolt in
# the compound wall beside it, and a padlock holds them there. Pivot: the
# centre of the eye bolt's plate, on the wall's face, which the piece stands
# out of toward -Y (Godot +Z). +X runs along the wall toward the gate's knob
# (in the building it is turned to face the yard, so +X is west).
CHAIN_LEVER = Vector((0.27, 0.045, 0.03))     # the knob's stem: 27 cm along, 4.5 cm behind the wall's face, 3 cm up
CHAIN_LOOP_R = 0.026                          # the loop round the neck (centreline)
CHAIN_JAMB = Vector((0.175, -0.022, -0.012))  # where both strands are pulled round the jamb's corner
CHAIN_PITCH = 0.022                           # a link's inside length
CHAIN_WIRE = 0.0035                           # wire radius (7 mm steel)
CHAIN_LINK_R = 0.0085                         # the link's end arcs (centreline): 10 mm inside
CHAIN_LINK_H = 0.006                          # half its straight sides
EYE_RING = Vector((0.0, -0.045, 0.0))         # the eye bolt's ring, out from its plate
EYE_RING_R, EYE_WIRE = 0.016, 0.0045


def chain_link(b: Builder, centre: Vector, along: Vector, across: Vector, mat: str) -> None:
    """One oval link: its long axis `along`, lying in the plane of `along`
    and `across` (both unit, square to each other)."""
    normal = along.cross(across)
    path = []
    for end in (1.0, -1.0):                   # the centreline: two half circles joined by the straights
        for i in range(6):
            a = math.pi * i / 5.0 - math.pi / 2.0
            path.append((end * (CHAIN_LINK_H + CHAIN_LINK_R * math.cos(a)), end * CHAIN_LINK_R * math.sin(a)))
    rings = []
    for k, (u, v) in enumerate(path):
        (pu, pv), (nu, nv) = path[k - 1], path[(k + 1) % len(path)]
        tangent = along * (nu - pu) + across * (nv - pv)
        out = normal.cross(tangent).normalized()
        if out.dot(along * u + across * v) < 0.0:
            out = -out
        centre_k = centre + along * u + across * v
        rings.append([b.bm.verts.new(centre_k + (out * math.cos(2 * math.pi * s / 6) + normal * math.sin(2 * math.pi * s / 6))
                                     * CHAIN_WIRE) for s in range(6)])
    n = len(rings)
    faces = [b.bm.faces.new((rings[k][s], rings[(k + 1) % n][s], rings[(k + 1) % n][(s + 1) % 6], rings[k][(s + 1) % 6]))
             for k in range(n) for s in range(6)]
    b._tag(faces, mat)


def chain_along(b: Builder, points: list[Vector], mat: str, flip: int = 0) -> None:
    """Links one pitch apart along a polyline, each a quarter turn from the
    one before."""
    lengths = [0.0]
    for p, q in zip(points, points[1:]):
        lengths.append(lengths[-1] + (q - p).length)
    s, k = CHAIN_PITCH / 2.0, flip
    while s <= lengths[-1] - CHAIN_PITCH / 2.0 + 1e-9:
        i = max(j for j in range(len(points) - 1) if lengths[j] <= s)
        t = (points[i + 1] - points[i]).normalized()
        centre = points[i] + t * (s - lengths[i])
        ref = Vector((0.0, 1.0, 0.0)) if abs(t.y) < 0.9 else Vector((0.0, 0.0, 1.0))
        flat = (ref - t * ref.dot(t)).normalized()
        chain_link(b, centre, t, t.cross(flat).normalized() if k % 2 else flat, mat)
        s += CHAIN_PITCH
        k += 1


def chain_strand(start: Vector, via: Vector, end: Vector, sag: float) -> list[Vector]:
    """A strand pulled round `via`, sagging a little between its ends."""
    pts = []
    for p, q in ((start, via), (via, end)):
        for i in range(8):
            f = i / 8.0
            pts.append(p.lerp(q, f) - Vector((0.0, 0.0, sag * 4.0 * f * (1.0 - f))))
    return pts + [end]


def gate_chain():
    """The chain and padlock that lock the compound gate: a loop of heavy
    chain round the stem of the knob on the gate's bolt, its two strands pulled
    round the jamb's corner to an eye bolt in the wall, and a 60 mm brass
    padlock through the eye. Pivot and axes: see CHAIN_LEVER above. Where it
    sits it is on the gate and in its opening, clear of the leaf (whose face
    to the yard is 7.5 cm behind the wall's): visual only (`_Detail`, no
    collision), like the door's hardware. Bounds: the eye's plate and the
    padlock (X right, Z bottom), the loop round the knob's stem (X left, Y back,
    Z top), the padlock's body (Y front)."""
    name = "Gate_Chain"
    coll = kit.collection("Props/DoorHardware")
    b = Builder()
    steel = "steel_stainless"
    loop = [CHAIN_LEVER + Vector((math.cos(a), 0.0, math.sin(a))) * CHAIN_LOOP_R
            for a in (math.radians(-60.0 + 360.0 * i / 24.0) for i in range(25))]
    chain_along(b, loop, steel)
    for side, start_deg in ((-1, -60.0), (1, -120.0)):
        start = CHAIN_LEVER + Vector((math.cos(math.radians(start_deg)), 0.0, math.sin(math.radians(start_deg)))) * CHAIN_LOOP_R
        end = EYE_RING + Vector((side * 0.012, 0.0, -EYE_RING_R - 0.004))
        chain_along(b, chain_strand(start, CHAIN_JAMB + Vector((0.0, 0.0, side * 0.009)), end, 0.02), steel, flip=1)
    # The eye bolt: a plate on the wall, a shank, the ring (square to the strands).
    b.box((-0.03, -0.004, -0.03), (0.03, 0.0, 0.03), "iron_painted_rusty")
    b.cyl((0.0, -0.0175, 0.0), 0.006, 0.027, "y", "iron_painted_rusty", 10)
    b.torus(EYE_RING, EYE_RING_R, EYE_WIRE, "x", "iron_painted_rusty", 16, 6)
    # The padlock: its shackle through the eye's bottom, the body below it.
    shackle = EYE_RING + Vector((0.0, 0.0, -EYE_RING_R - 0.006))
    b.torus(shackle, 0.013, 0.0035, "y", "chrome", 16, 6)
    b.box((-0.03, EYE_RING.y - 0.0125, shackle.z - 0.062), (0.03, EYE_RING.y + 0.0125, shackle.z - 0.01), "brass_worn")
    b.box((-0.004, EYE_RING.y - 0.0135, shackle.z - 0.05), (0.004, EYE_RING.y - 0.0125, shackle.z - 0.035),
          "vehicle_black_matte")                                              # keyhole
    return name, [b.build(f"{name}_Detail", coll)]


# --- Flat doors --------------------------------------------------------------------
# Owner, 3 Dec 2026: the flat doors were a plain slab. Now an old Indian
# six-panel wooden door: stiles, rails and a centre muntin full thickness,
# raised-and-fielded panels set 8 mm back on both faces, the grain running
# along the door (CC0 Poly Haven dark_wood, varnished; props/door/ puts the
# peeling-paint finish on the run-down floors). Same bounding box as the old
# slab (0.05 x 0.98 x 2.08 m), so props/door/door.tscn keeps its collider.
# Pivot = centre. Blender X = thickness (Godot X), Y = width (Godot -Z: +Y is
# the free edge, the hinge edge at -Y), Z = height (Godot Y).
DOOR_T, DOOR_W2, DOOR_H2 = 0.025, 0.49, 1.04
DOOR_COLS = [-0.49, -0.38, -0.045, 0.045, 0.38, 0.49]                   # stile | panel | muntin | panel | stile
DOOR_ROWS = [-1.04, -0.82, -0.16, 0.02, 0.62, 0.72, 0.92, 1.04]         # rails between bottom, middle and top panels
DOOR_PANEL_ROWS = (1, 3, 5)
DOOR_PANEL_COLS = (1, 3)


def door_leaf(b: Builder, wood: str, skip_frame=(), skip_panels=()) -> None:
    """The six-panel leaf's frame and panels into `b`, less the frame cells
    and panels named as (row, column) in skip_frame / skip_panels (the
    broken door replaces them)."""
    for r in range(len(DOOR_ROWS) - 1):
        for c in range(len(DOOR_COLS) - 1):
            if (r in DOOR_PANEL_ROWS and c in DOOR_PANEL_COLS) or (r, c) in skip_frame:
                continue
            b.box((-DOOR_T, DOOR_COLS[c], DOOR_ROWS[r]), (DOOR_T, DOOR_COLS[c + 1], DOOR_ROWS[r + 1]), wood)
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts[:], dist=1e-5)
    kit._remove_internal_faces(b.bm)
    # Raised-and-fielded panels: an 18 mm board whose edges run 8 mm into the
    # frame, bevelled up to a 31 mm field 55 mm in from the opening.
    for r in DOOR_PANEL_ROWS:
        for c in DOOR_PANEL_COLS:
            if (r, c) in skip_panels:
                continue
            y0, y1, z0, z1 = DOOR_COLS[c], DOOR_COLS[c + 1], DOOR_ROWS[r], DOOR_ROWS[r + 1]

            def rect(inset, x):
                return [Vector((x, y0 + inset, z0 + inset)), Vector((x, y1 - inset, z0 + inset)),
                        Vector((x, y1 - inset, z1 - inset)), Vector((x, y0 + inset, z1 - inset))]

            rings = [rect(0.055, -0.0155), rect(0.03, -0.009), rect(-0.008, -0.009),
                     rect(-0.008, 0.009), rect(0.03, 0.009), rect(0.055, 0.0155)]
            parts.loft(b, rings, wood, smooth=False)


def faces_out(obj: bpy.types.Object, half: float) -> None:
    """Every face lying on the leaf's two faces (x = +-half) points away from
    its middle. The normals' recalculation over the welded frame and the
    fielded panels turned the muntin's square above the peephole (between the
    middle and top panels) inward on both faces, and Godot culled it: a hole
    through every door (owner, 11 Dec 2026: "a glitched hole over the
    peephole")."""
    flipped = 0
    for poly in obj.data.polygons:
        c = poly.center
        if abs(abs(c.x) - half) < 1e-4 and abs(poly.normal.x) > 0.99 and c.x * poly.normal.x < 0:
            poly.flip()
            flipped += 1
    obj.data.update()
    print(f"  {obj.name}: {flipped} face(s) turned out")


def door_grain(obj: bpy.types.Object) -> None:
    """Grain along the door: U runs up the leaf on its faces and edges."""
    uv = obj.data.uv_layers.active.data
    for poly in obj.data.polygons:
        if abs(poly.normal.z) > 0.5:
            continue
        for li in poly.loop_indices:
            co = obj.data.vertices[obj.data.loops[li].vertex_index].co
            uv[li].uv = (co.z, co.y if abs(poly.normal.x) >= abs(poly.normal.y) else co.x)


def door_panelled():
    """Six-panel door leaf. Bounds: frame faces X +-0.025, edges Y +-0.49,
    top and bottom Z +-1.04."""
    name = "Door_Panelled"
    coll = kit.collection("Props/Doors")
    b = Builder()
    door_leaf(b, "wood_dark_varnished")
    obj = b.build(name, coll)
    faces_out(obj, DOOR_T)
    door_grain(obj)
    return name, [obj]


def door_fittings():
    """The door's hardware, on both faces: brass lock case with a lever
    handle and keyhole near the free edge, a peephole at eye level, three
    butt hinges on the hinge edge. Visual only (props/door/ puts it in the
    visual_only group). Same axes as Door_Panelled; the levers reach 7.5 cm
    out of each face."""
    name = "Door_Fittings"
    coll = kit.collection("Props/Doors")
    b = Builder()
    hy, hz = 0.38, -0.06                                            # handle: old slab's spot
    for s in (-1, 1):
        face = s * DOOR_T
        b.box((face if s > 0 else face - 0.004, hy - 0.03, hz - 0.13), (face + 0.004 if s > 0 else face, hy + 0.03, hz + 0.11),
              "brass_worn")                                         # lock case plate
        rose = Vector((face + s * 0.004, hy, hz))
        parts.lathe(b, rose, Vector((s, 0, 0)), [(0.019, 0.0), (0.019, 0.006), (0.014, 0.012), (0.009, 0.02)],
                    "brass_worn", 16, caps=(False, True))
        b.tube([rose + Vector((s * 0.018, 0, 0)), rose + Vector((s * 0.05, 0, 0)), rose + Vector((s * 0.06, -0.035, 0)),
                rose + Vector((s * 0.062, -0.11, -0.004))], 0.0085, "brass_worn", 10)      # lever, toward the hinge
        b.box((face if s > 0 else face - 0.0015, hy - 0.004, hz - 0.1), (face + 0.0015 if s > 0 else face, hy + 0.004, hz - 0.08),
              "vehicle_black_matte")                                # keyhole
        parts.lathe(b, Vector((face, 0.0, 0.51)), Vector((s, 0, 0)), [(0.011, 0.0), (0.011, 0.004), (0.008, 0.007)],
                    "brass_worn", 16, caps=(False, False))          # peephole collar
        parts.lathe(b, Vector((face, 0.0, 0.51)), Vector((s, 0, 0)), [(0.0075, 0.0065), (0.005, 0.0085)],
                    "lamp_off_glass", 16, caps=(False, True))       # its lens
    for z in (-0.8, 0.0, 0.8):                                      # butt hinges on the hinge edge
        b.box((-0.016, -DOOR_W2 - 0.003, z - 0.05), (0.016, -DOOR_W2, z + 0.05), "brass_worn")
        b.cyl((0.0, -DOOR_W2 - 0.007, z), 0.006, 0.1, "z", "brass_worn", 12)
    return name, [b.build(f"{name}_Detail", coll)]     # _Detail: imported into group visual_only


# --- The compound gate -------------------------------------------------------------
# Owner, 4 Dec 2026: "the main gate should be like a steel gate". An Indian
# compound's pedestrian gate in mild steel: a frame of 40 x 50 mm hollow
# section, pressed sheet below the middle rail, 16 mm square bars above it
# that run through the top rail into spear tips, a band of rings under the top
# rail, ball caps on the stiles. Old grey paint gone to rust (Poly Haven
# rusty_metal_04, CC0). Same axes, pivot and bounding box as Door_Panelled
# (0.05 x 0.98 x 2.08 m), so props/door/steel_gate.tscn keeps the door's
# collider: X thickness (-X faces the yard in the building), Y width (+Y the
# free edge, the hinge axis 1 cm past -Y), Z height.
GATE_FRAME_X, GATE_STILE = 0.025, 0.04
GATE_BARS = [-0.35 + 0.1 * i for i in range(8)]                 # bar centres, 10 cm apart
GATE_BAR = 0.008                                                # half a 16 mm square bar
GATE_MID = (-0.08, -0.04)                                       # the middle rail: 0.96..1.00 m up
GATE_TOP = (0.84, 0.88)                                         # the top rail: 1.88..1.92 m up
GATE_BAND = (0.70, 0.72)                                        # the flat bar under the rings
GATE_HINGE_Y = -0.50                                            # the hinge axis (door.tscn: the panel's middle is 0.5 m from it)
GATE_HINGES = (-0.75, 0.65)                                     # knuckle centres
GATE_KNOB = Vector((-0.078, 0.38, -0.06))                       # the bolt's knob, yard side; the chain loops round its stem


def gate_steel():
    """The gate's leaf. Bounds: frame faces X +-0.025, stiles' outer edges
    Y +-0.49, bottom rail Z -1.04, spear tips Z 1.04."""
    name = "Gate_Steel"
    coll = kit.collection("Props/Doors")
    b = Builder()
    paint = "iron_painted_rusty"
    x, w = GATE_FRAME_X, DOOR_W2
    inner = w - GATE_STILE
    rails = [(-1.04, -1.0), GATE_MID, GATE_TOP]                                    # bottom, middle and top rails
    cuts = sorted({z for r in rails for z in r})
    for y0, y1 in ((-w, -inner), (inner, w)):                                       # stiles, cut where the rails meet them
        for z0, z1 in zip(cuts, cuts[1:]):
            b.box((-x, y0, z0), (x, y1, z1), paint)
    for z0, z1 in rails:
        b.box((-x, -inner, z0), (x, inner, z1), paint)
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts[:], dist=1e-5)                  # one welded frame:
    kit._remove_internal_faces(b.bm)                                                # no faces hidden in the joints
    b.box((-0.001, -inner, -1.0), (0.001, inner, GATE_MID[0]), paint)               # 2 mm sheet below the middle rail
    for z in (-0.77, -0.54, -0.31):                                                 # its pressed ribs, both faces
        b.box((-0.006, -inner + 0.02, z - 0.012), (0.006, inner - 0.02, z + 0.012), paint)
    for y in GATE_BARS:                                                             # bars, through the top rail
        b.box((-GATE_BAR, y - GATE_BAR, GATE_MID[1]), (GATE_BAR, y + GATE_BAR, 0.96), paint)
        b.cyl((0.0, y, 1.0), 0.016, 0.08, "z", paint, segments=4, radius_top=0.0)  # spear tip, 0.96..1.04
    b.box((-0.006, -inner, GATE_BAND[0]), (0.006, inner, GATE_BAND[1]), paint)    # flat bar under the rings
    edges = [-inner] + [e for y in GATE_BARS for e in (y - GATE_BAR, y + GATE_BAR)] + [inner]
    ring_z = (GATE_BAND[1] + GATE_TOP[0]) / 2.0
    for y0, y1 in zip(edges[::2], edges[1::2]):                                     # a ring in each gap
        b.torus(((0.0), (y0 + y1) / 2.0, ring_z), (y1 - y0) / 2.0 - 0.005, 0.005, "x", paint, 16, 4)
    for y in (-w + GATE_STILE / 2.0, w - GATE_STILE / 2.0):                         # ball caps on the stiles
        b.lathe((0.0, y, GATE_TOP[1]), [(0.0, 0.0), (0.012, 0.002), (0.018, 0.015), (0.02, 0.025), (0.018, 0.035),
                                        (0.011, 0.044), (0.0, 0.047)], paint, 16)
    return name, [b.build(name, coll)]


def gate_steel_fittings():
    """The gate's hardware: two pin hinges on the hinge axis, welded to the
    stile; on the yard face of the middle rail a sliding bolt (back plate,
    two straps, the rod drawn back) with a stem and knob to work it, whose
    stem the chain loops round once the gate is locked (gate_chain). Visual
    only (`_Detail`): it reaches past the collider. Same axes as Gate_Steel."""
    name = "Gate_Steel_Fittings"
    coll = kit.collection("Props/Doors")
    b = Builder()
    paint, steel = "iron_painted_rusty", "steel_stainless"
    for z in GATE_HINGES:
        b.cyl((0.0, GATE_HINGE_Y, z), 0.013, 0.09, "z", paint, 16)                  # knuckle round the pin
        b.box((-0.005, GATE_HINGE_Y, z - 0.03), (0.005, -DOOR_W2, z + 0.03), paint)  # strap to the stile
    face, kz = -GATE_FRAME_X, GATE_KNOB.z
    b.box((face - 0.002, 0.30, kz - 0.02), (face, 0.47, kz + 0.02), paint)          # back plate
    for y0 in (0.31, 0.44):                                                          # straps the rod slides in
        b.box((face - 0.015, y0, kz - 0.018), (face, y0 + 0.02, kz + 0.018), paint)
    rod_x = face - 0.0075
    b.cyl((rod_x, 0.40, kz), 0.0065, 0.17, "y", steel, 12)                           # the rod, 0.315..0.485
    knob_back = GATE_KNOB.x + 0.006
    b.cyl(((rod_x + knob_back) / 2.0, GATE_KNOB.y, kz), 0.006, rod_x - knob_back, "x", steel, 12)   # stem, rod to knob
    b.cyl(GATE_KNOB, 0.012, 0.012, "x", steel, 16)                                  # the knob, X -0.084..-0.072
    return name, [b.build(f"{name}_Detail", coll)]     # _Detail: imported into group visual_only


# --- Doors and the gate, varied (owner's playtest, 10 Dec 2026) --------------------
# "All the doors and windows are very identical ... wooden pieces nailed to
# the door and window ... a broken door through which the interior on the
# other side can be seen", and a chain without its padlock that swings when
# the compound gate slams shut. Boards, nails, splinters and broken glass are
# shaped in tools/blender/salvage_parts.py.
import random  # noqa: E402

from mathutils import geometry  # noqa: E402

# Door_Panelled_Broken: Door_Panelled with its upper panel on the free-edge
# side (DOOR_ROWS row 3, DOOR_COLS column 3), the rail over it (row 4) and the
# lower part of the small top panel (row 5) smashed through. A panel board
# breaks along its grain: what is left of it is strips (BROKEN_EDGES), each
# torn to a point where it broke, a few curled toward +X (it was hit from -X);
# the rail is two stubs with splintered ends. Nothing reaches into
# BROKEN_HOLE, the clear opening (y0, y1, z0, z1 in the leaf's axes), so the
# door's collider can be boxes round it.
BROKEN_HOLE = (0.10, 0.33, 0.13, 0.78)
BROKEN_CELLS = {3: (0.045, 0.38, 0.02, 0.62), 5: (0.045, 0.38, 0.72, 0.92)}   # the two panels' openings
BROKEN_EDGES = [0.037, 0.070, 0.094, 0.135, 0.171, 0.214, 0.250, 0.291, 0.333, 0.360, 0.388]
# Per strip, the pieces left of it: (z0, z1, tip at the bottom, tip at the top,
# curl toward +X). A tip is (length, where across the strip its point is);
# None = a square end buried in the frame (the boards run 8 mm into it).
BROKEN_MIDDLE = [
    [(0.012, 0.31, None, (0.05, 0.75), 0.0), (0.405, 0.628, (0.04, 0.6), None, 0.003)],
    [(0.012, 0.22, None, (0.06, 0.7), 0.004), (0.53, 0.628, (0.07, 0.3), None, 0.0)],
    [(0.012, 0.118, None, (0.04, 0.2), 0.0)],
    [(0.012, 0.122, None, (0.05, 0.6), 0.006)],
    [(0.012, 0.09, None, (0.035, 0.4), 0.0)],
    [(0.012, 0.124, None, (0.06, 0.75), 0.009)],
    [(0.012, 0.105, None, (0.045, 0.3), 0.0)],
    [(0.012, 0.12, None, (0.05, 0.85), 0.005)],
    [(0.012, 0.25, None, (0.06, 0.4), 0.0), (0.50, 0.628, (0.07, 0.6), None, -0.005)],
    [(0.012, 0.335, None, (0.035, 0.3), 0.0), (0.37, 0.628, (0.03, 0.55), None, 0.0)],
]
BROKEN_TOP = [
    [(0.712, 0.928, None, None, 0.0)],
    [(0.712, 0.928, None, None, 0.0)],
    [(0.80, 0.928, (0.03, 0.5), None, 0.0)],
    [(0.83, 0.928, (0.04, 0.3), None, 0.005)],
    [(0.79, 0.928, (0.045, 0.6), None, -0.006)],
    [(0.86, 0.928, (0.03, 0.5), None, 0.0)],
    [(0.805, 0.928, (0.05, 0.4), None, 0.004)],
    [(0.84, 0.928, (0.035, 0.7), None, 0.0)],
    [(0.712, 0.928, None, None, 0.0)],
    [(0.712, 0.928, None, None, 0.0)],
]
# The rail's stubs: (z, y) along each broken end, bottom to top; each stub is
# buried 5 mm in the muntin / stile it is left on, and its end still covers
# the panel strips that sit in it.
BROKEN_RAIL_LEFT = [(0.62, 0.0975), (0.627, 0.097), (0.637, 0.072), (0.655, 0.0955), (0.668, 0.083), (0.684, 0.090),
                    (0.703, 0.062), (0.711, 0.096), (0.72, 0.0975)]
BROKEN_RAIL_RIGHT = [(0.62, 0.3325), (0.627, 0.333), (0.640, 0.360), (0.652, 0.341), (0.672, 0.364), (0.69, 0.345),
                     (0.70, 0.352), (0.711, 0.333), (0.72, 0.3325)]
# Splinters torn out of the stubs' ends: (x, z, y of the base, length, tilt in z, curl in x).
BROKEN_RAIL_SPLINTERS = {
    1: [(-0.014, 0.700, 0.058, 0.036, 0.05, 0.0), (0.008, 0.698, 0.060, 0.030, -0.08, 0.004),
        (0.017, 0.704, 0.059, 0.024, 0.12, 0.0), (-0.004, 0.639, 0.069, 0.026, -0.06, 0.003),
        (0.013, 0.637, 0.070, 0.022, 0.1, 0.0), (-0.012, 0.668, 0.079, 0.016, 0.0, 0.0)],
    -1: [(0.012, 0.672, 0.368, 0.028, 0.05, 0.004), (-0.013, 0.670, 0.367, 0.024, -0.1, 0.0),
         (-0.004, 0.641, 0.364, 0.027, 0.08, 0.002), (0.015, 0.643, 0.363, 0.022, -0.1, 0.0),
         (0.0, 0.70, 0.356, 0.018, 0.0, 0.0)],
}


def panel_half_thickness(cell, y: float, z: float) -> float:
    """Half the thickness of a raised-and-fielded panel at (y, z): 9 mm at its
    edges, bevelled up 30..55 mm in from the opening to the 15.5 mm field."""
    y0, y1, z0, z1 = cell
    d = min(y - y0, y1 - y, z - z0, z1 - z)
    if d <= 0.03:
        return 0.009
    if d >= 0.055:
        return 0.0155
    return 0.009 + (d - 0.03) / 0.025 * 0.0065


def panel_strip(b: Builder, cell, ya: float, yb: float, piece, wood: str) -> None:
    """A strip of a smashed panel's board, y ya..yb, as BROKEN_MIDDLE names it."""
    z0, z1, tip0, tip1, curl = piece
    body0 = z0 + (tip0[0] if tip0 else 0.0)
    body1 = z1 - (tip1[0] if tip1 else 0.0)
    marks = [cell[2] + 0.03, cell[2] + 0.055, cell[3] - 0.055, cell[3] - 0.03]
    zs = sorted({body0, body1, *[z for z in marks if body0 < z < body1]})

    def ring(z, a, c, scale, dx):
        ta, tc = panel_half_thickness(cell, a, z) * scale, panel_half_thickness(cell, c, z) * scale
        return [Vector((dx - ta, a, z)), Vector((dx - tc, c, z)), Vector((dx + tc, c, z)), Vector((dx + ta, a, z))]

    rings = [ring(z, ya, yb, 1.0, 0.0) for z in zs]
    for end, tip in ((0, tip0), (1, tip1)):
        if not tip:
            continue
        length, where = tip
        yt = ya + (yb - ya) * where
        base, sign = (body0, -1.0) if end == 0 else (body1, 1.0)
        torn = []
        for f, keep, thin in ((0.4, 0.55, 0.8), (0.75, 0.25, 0.55), (1.0, 0.0, 0.25)):
            half = max(0.0008, (yb - ya) * keep / 2.0)
            a = min(max(ya, yt - half), yb - 2.0 * half)
            torn.append(ring(base + sign * length * f, a, a + 2.0 * half, thin, curl * f * f))
        rings = (list(reversed(torn)) + rings) if end == 0 else (rings + torn)
    salvage.loft(b, rings, wood)


def jagged_prism(b: Builder, loop, half_x, mat: str) -> None:
    """A slab through X (+-half_x[i] at loop point i) whose outline is the
    (y, z) loop: a broken rail's stub."""
    tris = geometry.tessellate_polygon([[(y, z, 0.0) for y, z in loop]])
    front = [b.bm.verts.new((-hx, y, z)) for (y, z), hx in zip(loop, half_x)]
    back = [b.bm.verts.new((hx, y, z)) for (y, z), hx in zip(loop, half_x)]
    faces = []
    for i, j, k in tris:
        faces += [b.bm.faces.new((front[i], front[j], front[k])), b.bm.faces.new((back[k], back[j], back[i]))]
    n = len(loop)
    faces += [b.bm.faces.new((front[k], front[(k + 1) % n], back[(k + 1) % n], back[k])) for k in range(n)]
    b._tag(faces, mat)


def broken_rail(b: Builder, side: int, wood: str) -> None:
    """A stub of the broken rail: side +1 on the muntin (its end toward +Y),
    -1 on the stile (its end toward -Y)."""
    z0, z1 = DOOR_ROWS[4], DOOR_ROWS[5]
    root = DOOR_COLS[3] - 0.005 if side > 0 else DOOR_COLS[4] + 0.005
    end = BROKEN_RAIL_LEFT if side > 0 else BROKEN_RAIL_RIGHT
    loop = [(root, z0)] + [(y, z) for z, y in end] + [(root, z1)]
    ys = [y for _, y in end]
    half = [DOOR_T]
    for i, y in enumerate(ys):                      # the points the end tore out to are thinner
        sharp = 0 < i < len(ys) - 1 and (y - ys[i - 1]) * side > 0 and (y - ys[i + 1]) * side > 0
        half.append(0.016 if sharp else DOOR_T)
    jagged_prism(b, loop, half + [DOOR_T], wood)
    for x, z, y, length, tilt, curl in BROKEN_RAIL_SPLINTERS[side]:
        salvage.splinter(b, (x, y, z), (0.0, side, tilt), (1.0, 0.0, 0.0), length, 0.007, 0.005, wood,
                         bend=Vector((curl, 0.0, 0.0)))


def check_clear(obj: bpy.types.Object, hole) -> None:
    """Asserts that no face of `obj` reaches into the hole's clear rectangle
    (y0, y1, z0, z1), sampling every triangle."""
    y0, y1, z0, z1 = hole
    mesh = obj.data
    mesh.calc_loop_triangles()
    for tri in mesh.loop_triangles:
        a, b, c = (mesh.vertices[i].co for i in tri.vertices)
        for i in range(11):
            for j in range(11 - i):
                p = a + (b - a) * (i / 10.0) + (c - a) * (j / 10.0)
                assert not (y0 < p.y < y1 and z0 < p.z < z1), f"{obj.name}: geometry in the hole at {tuple(p)}"


def door_panelled_broken():
    """Door_Panelled smashed through (see BROKEN_HOLE above). Same axes, pivot
    and bounds as Door_Panelled (X +-0.025, Y +-0.49, Z +-1.04), so
    props/door/door.tscn's hinge and Door_Fittings fit it (the lock and the
    peephole are below and beside the hole). No collision here: the door's
    scene builds the leaf's collider as boxes round BROKEN_HOLE
    (y 0.10..0.33, z 0.13..0.78: 1.17..1.82 m over the floor)."""
    name = "Door_Panelled_Broken"
    coll = kit.collection("Props/Doors")
    wood = "wood_dark_varnished"
    b = Builder()
    door_leaf(b, wood, skip_frame={(4, 3)}, skip_panels={(3, 3), (5, 3)})
    for row, strips in ((3, BROKEN_MIDDLE), (5, BROKEN_TOP)):
        for k, pieces in enumerate(strips):
            ya = BROKEN_EDGES[k] + (0.0003 if k > 0 else 0.0)
            yb = BROKEN_EDGES[k + 1] - (0.0003 if k < len(strips) - 1 else 0.0)
            for piece in pieces:
                panel_strip(b, BROKEN_CELLS[row], ya, yb, piece, wood)
    broken_rail(b, 1, wood)
    broken_rail(b, -1, wood)
    obj = b.build(name, coll)
    faces_out(obj, DOOR_T)
    door_grain(obj)
    check_clear(obj, BROKEN_HOLE)
    lo, hi = bounds_of([obj])
    assert all(abs(v) <= lim + 1e-6 for v, lim in zip((*lo, *hi), (DOOR_T, DOOR_W2, DOOR_H2) * 2)), (lo, hi)
    return name, [obj]


# Door_Boards: a flat sealed up, boards nailed across its doorway onto the wall
# either side. Pivot: the middle of the doorway at floor level, on the wall's
# corridor face; X along the wall, Z up, the boards stand out toward -Y
# (Godot +Z). The doorway is gen_building.py's DOOR_W x DOOR_H, 1.0 x 2.1 m.
# Boards: (start x, z), (end x, z) of the centre line of the board's back,
# its width, its wooden_ladder strip (None: painted). The steep diagonal is
# nailed on first; the others cross it and bow out over it (BOARD_T + 1.5 mm)
# between their nailed ends.
DOORWAY_W2, DOORWAY_H = 0.5, 2.1
BOARD_T = 0.02
DOOR_BOARD_DIAGONAL = ((-0.62, 0.30), (0.60, 1.92), 0.15, 1)
DOOR_BOARD_TOP = ((-0.76, 1.70), (0.80, 1.76), 0.12, 2)
DOOR_BOARD_MIDDLE = ((-0.72, 1.16), (0.78, 1.10), 0.135, None)       # painted, split at its left end
DOOR_BOARD_LOW = ((-0.78, 0.67), (0.47, 0.57), 0.10, 3)              # snapped off at its right end
DOOR_BOARD_GONE_NAILS = [((0.63, 0.585), (0.0, 0.0, -1.0)), ((0.645, 0.535), (0.4, 0.0, -0.9))]


def door_boards():
    """Boards nailed across a sealed doorway (see DOOR_BOARD_* above): a steep
    diagonal under three crossing boards, 10-15 cm wide, 2 cm thick, weathered
    raw wood (wooden_ladder) and one painted board (wood_paint_peeling) split
    along its grain at one end; the lowest board snapped off at its right
    end, the nails that held the lost piece still standing out of the wall,
    bent. Round nail heads, rusty, at every nailed end and where a board is
    nailed through into the diagonal. Collides as its bounding box
    (`boxed()`): it stands out up to 4.5 cm, so the player stops at the
    boards, not at the door behind them. Bounds: the lowest board's left end
    and the top board's right end (X), the boards bowed over the diagonal
    with their nail heads (Y), the diagonal's two ends (Z)."""
    name = "Door_Boards"
    coll = kit.collection("Props/Doors")
    b = Builder()
    out = Vector((0.0, -1.0, 0.0))
    rng = random.Random(31)

    def plank(spec, bow=None):
        (x0, z0), (x1, z1), width, _ = spec
        return salvage.Board((x0, 0.0, z0), (x1, 0.0, z1), out, width, BOARD_T, bow)

    def nails(bd, ats, rows=(-0.27, 0.27)):
        for a in ats:
            for c in rows:
                tilt = Vector((rng.uniform(-0.12, 0.12), 0.0, rng.uniform(-0.12, 0.12)))
                salvage.nail(b, bd.front(a + rng.uniform(-0.01, 0.01), c * bd.width + rng.uniform(-0.006, 0.006)),
                             bd.w, tilt=tilt)

    diag = plank(DOOR_BOARD_DIAGONAL)
    salvage.board(b, diag, salvage.LADDER, salvage.strip_mapping(DOOR_BOARD_DIAGONAL[3], diag.length, diag.width))
    nails(diag, (0.05, diag.length - 0.05), (-0.23, 0.23))
    lift = BOARD_T + 0.0015
    for spec in (DOOR_BOARD_TOP, DOOR_BOARD_MIDDLE, DOOR_BOARD_LOW):
        bow, a0, a1 = salvage.bow_over(plank(spec), diag, lift)
        bd = plank(spec, bow)
        stations = [0.04 * k for k in range(1, int(bd.length / 0.04) + 1)] + [a0, a1]
        if spec is DOOR_BOARD_MIDDLE:
            mapping = ("tile", (0.13, 0.41))
            crack = 0.30
            salvage.split_end(b, bd, salvage.PEELING, mapping, crack, 0.007)
            rest = salvage.Board(bd.at(crack, 0.0, -bd.bow(crack)), bd.at(bd.length, 0.0, -bd.bow(bd.length)), out,
                                 bd.width, BOARD_T, lambda a: bd.bow(a + crack))
            salvage.board(b, rest, salvage.PEELING, mapping, stations=[s - crack for s in stations], uv_board=bd)
            nails(bd, (0.045,), (-0.3, 0.3))
            nails(bd, (bd.length - 0.045,))
        elif spec is DOOR_BOARD_LOW:
            mapping = salvage.strip_mapping(spec[3], bd.length, bd.width)
            tip = 0.09
            salvage.board(b, bd, salvage.LADDER, mapping, stations=stations, tip=(tip, -1), seed=5)
            for c, length, tilt, width in ((0.036, 0.075, 0.1, 0.009), (0.024, 0.05, 0.22, 0.008), (0.044, 0.035, 0.32, 0.006),
                                           (0.012, 0.06, 0.05, 0.007)):
                salvage.splinter(b, bd.at(bd.length - tip - 0.008, c, BOARD_T * 0.5), bd.u + bd.v * tilt, bd.v, length,
                                 width, 0.009, salvage.LADDER, mapping, frame_of=bd)
            nails(bd, (0.045,))
        else:
            salvage.board(b, bd, salvage.LADDER, salvage.strip_mapping(spec[3], bd.length, bd.width), stations=stations)
            nails(bd, (0.045, bd.length - 0.045))
        nails(bd, ((a0 + a1) / 2.0,), (rng.uniform(-0.1, 0.1),))       # nailed through into the diagonal
    for (x, z), bend in DOOR_BOARD_GONE_NAILS:
        salvage.bent_nail(b, (x, 0.0, z), out, bend)
    return name, boxed(name, [b.build(name, coll)], coll)


# Door_Grille: the iron safety grille door fitted in front of a flat's wooden
# door. Same axes, pivot and bounds as Door_Panelled (X +-0.025, Y +-0.49,
# Z +-1.04): a frame of 50 x 35 mm hollow section with a lock rail at the
# handle's height; above it a diamond lattice of 20 x 6 mm flat bar set on
# edge, a ring welded round every crossing; below it flat bars with a band of
# S-scrolls between them, and a kick plate at the foot. Green paint
# (metal_paint_worn) gone to rust at the bottom (iron_painted_rusty).
GRILLE_STILE = 0.035
GRILLE_RAILS = [(-1.04, -0.99), (-0.08, -0.04), (1.005, 1.04)]       # bottom, lock and top rails
GRILLE_KICK = (-0.70, -0.68)                                           # the flat bar on top of the kick plate
GRILLE_BAR = (0.003, 0.010)                                            # half a flat bar: across its face, deep
GRILLE_SCROLL_Z = -0.39


def s_scroll(yc: float, zc: float, r_out: float = 0.0375, dy: float = 0.015, dz: float = 0.05) -> list[Vector]:
    """An S of flat bar centred on (yc, zc): two 1.25-turn spirals whose
    outer arcs touch the bars either side, joined through the middle."""
    ca = Vector((yc + dy, zc + dz))
    th_out, turns, r_in = 3.0 * math.pi, 1.25, 0.006
    th_in = th_out - turns * 2.0 * math.pi
    half = []
    for i in range(17):
        f = i / 16.0
        th = th_in + (th_out - th_in) * f
        r = r_in + (r_out - r_in) * min(1.0, f / 0.6)
        half.append(ca + Vector((math.cos(th), math.sin(th))) * r)
    p, c = half[-1], Vector((yc, zc))
    ctrl = Vector((p.x, zc + 0.012))
    for i in range(1, 5):
        t = i / 4.0
        half.append(p * (1 - t) ** 2 + ctrl * 2 * t * (1 - t) + c * t * t)
    other = [c * 2.0 - q for q in reversed(half[:-1])]
    return [Vector((0.0, q.x, q.y)) for q in half + other]


def door_grille():
    """The grille's leaf (see GRILLE_* above). The door's scene gives it its
    collider (the leaf box, as the wooden door's and the steel gate's); its
    hardware is Door_Grille_Fittings_Detail, in the same file and axes."""
    name = "Door_Grille"
    coll = kit.collection("Props/Doors")
    b = Builder()
    paint, rust = "metal_paint_worn", "iron_painted_rusty"
    x, w = DOOR_T, DOOR_W2
    inner = w - GRILLE_STILE
    cuts = sorted({z for r in GRILLE_RAILS for z in r})
    for y0, y1 in ((-w, -inner), (inner, w)):                                       # stiles, cut at the rails
        for z0, z1 in zip(cuts, cuts[1:]):
            b.box((-x, y0, z0), (x, y1, z1), rust if z1 <= GRILLE_RAILS[0][1] + 1e-6 else paint)
    for i, (z0, z1) in enumerate(GRILLE_RAILS):
        b.box((-x, -inner, z0), (x, inner, z1), rust if i == 0 else paint)
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts[:], dist=1e-5)                  # one welded frame
    kit._remove_internal_faces(b.bm)
    axis_x, half_w = Vector((1.0, 0.0, 0.0)), GRILLE_BAR[0]
    # Diamond lattice: 4 diamonds across, 3 high, the bars 6 mm into the frame.
    z_lo, z_hi = GRILLE_RAILS[1][1], GRILLE_RAILS[2][0]
    dw, dh = 2.0 * inner / 4.0, (z_hi - z_lo) / 3.0
    s = dh / dw
    feet = [-inner + dw / 2.0 + j * dw for j in range(-6, 10)]
    for sign, depth in ((1.0, GRILLE_BAR[1]), (-1.0, GRILLE_BAR[1] - 0.0005)):      # two families, 0.5 mm apart in depth
        for yf in feet:
            ya, yb = (yf, yf + (z_hi - z_lo) / s) if sign > 0 else (yf - (z_hi - z_lo) / s, yf)
            ya, yb = max(ya, -inner), min(yb, inner)
            if yb - ya < 1e-4:
                continue
            p0 = Vector((0.0, ya, z_lo + sign * s * (ya - yf)))
            p1 = Vector((0.0, yb, z_lo + sign * s * (yb - yf)))
            d = (p1 - p0).normalized()
            p0, p1 = p0 - d * 0.006, p1 + d * 0.006
            salvage.obox(b, (p0 + p1) / 2.0, d, axis_x.cross(d), axis_x, ((p1 - p0).length / 2.0, half_w, depth), paint)
    for ya in feet:                                                                  # a ring round every crossing
        for yb in feet:
            if yb <= ya:
                continue
            y, z = (ya + yb) / 2.0, z_lo + s * (yb - ya) / 2.0
            if -inner + 0.04 < y < inner - 0.04 and z_lo + 0.04 < z < z_hi - 0.04:
                b.torus((0.0, y, z), 0.026, 0.0035, "x", paint, 12, 4)
    # Below the lock rail: the kick plate, flat bars, and S-scrolls between them.
    gap = 2.0 * inner / 8.0
    b.box((-0.001, -inner - 0.004, GRILLE_RAILS[0][1] - 0.004), (0.001, inner + 0.004, GRILLE_KICK[0] + 0.002), rust)
    for z in (-0.90, -0.79):                                                         # the plate's pressed ribs
        b.box((-0.005, -inner + 0.02, z - 0.012), (0.005, inner - 0.02, z + 0.012), rust)
    b.box((-GRILLE_BAR[1], -inner - 0.004, GRILLE_KICK[0]), (GRILLE_BAR[1], inner + 0.004, GRILLE_KICK[1]), paint)
    for k in range(1, 8):
        y = -inner + k * gap
        b.box((-GRILLE_BAR[1], y - half_w, GRILLE_KICK[1] - 0.004), (GRILLE_BAR[1], y + half_w, GRILLE_RAILS[1][0] + 0.004),
              paint)
    for k in range(8):
        salvage.ribbon(b, s_scroll(-inner + (k + 0.5) * gap, GRILLE_SCROLL_Z), axis_x, half_w, GRILLE_BAR[1] - 0.001, paint)
    leaf = b.build(name, coll)
    lo, hi = bounds_of([leaf])
    assert (lo - Vector((-DOOR_T, -DOOR_W2, -DOOR_H2))).length < 1e-6, lo
    assert (hi - Vector((DOOR_T, DOOR_W2, DOOR_H2))).length < 1e-6, hi
    return name, [leaf, door_grille_fittings(f"{name}_Fittings_Detail", coll)]


def door_grille_fittings(name: str, coll) -> bpy.types.Object:
    """The grille's hardware, visual only: three pin hinges on the hinge axis
    (1 cm past the -Y edge, as the gate's), and on its -X face a sliding bolt
    on the lock rail (back plate, two straps, the rod drawn back, its handle
    hanging over a staple for a padlock) and a D pull handle above it."""
    b = Builder()
    rust, steel = "iron_painted_rusty", "steel_stainless"
    for z in (-0.75, 0.0, 0.75):
        b.cyl((0.0, GATE_HINGE_Y, z), 0.013, 0.09, "z", rust, 16)
        b.box((-0.005, GATE_HINGE_Y, z - 0.03), (0.005, -DOOR_W2 + 0.004, z + 0.03), rust)
    face, kz = -DOOR_T, (GRILLE_RAILS[1][0] + GRILLE_RAILS[1][1]) / 2.0
    b.box((face - 0.002, 0.30, kz - 0.017), (face + 0.001, 0.47, kz + 0.017), rust)       # back plate
    for y0 in (0.31, 0.44):                                                           # straps
        b.box((face - 0.015, y0, kz - 0.016), (face - 0.001, y0 + 0.02, kz + 0.016), rust)
    rod_x = face - 0.0075
    b.cyl((rod_x, 0.395, kz), 0.0065, 0.17, "y", steel, 12)                          # the rod, 0.31..0.48
    b.box((rod_x - 0.0025, 0.365, kz - 0.07), (rod_x + 0.0025, 0.395, kz - 0.004), steel)   # its handle, hanging
    b.torus((face - 0.009, 0.38, kz - 0.052), 0.009, 0.0028, "y", rust, 12, 6)      # staple through the handle's slot
    b.tube([(face + 0.001, 0.43, 0.06), (face - 0.045, 0.43, 0.075), (face - 0.05, 0.43, 0.13),
            (face - 0.045, 0.43, 0.185), (face + 0.001, 0.43, 0.2)], 0.008, steel, 10)      # pull handle
    return b.build(name, coll)


# Door_Toran: a toran of DRIED marigolds and mango leaves left over a door
# since some festival: flowers threaded on a cord tied to two nails either
# side of the doorway, 5 cm over its top, sagging 5 cm; dry leaves hang from
# the cord between them, and three short strands of flowers. Pivot: the
# middle of the top of the doorway, on the wall face (Y 0); X along the wall,
# Z up, it hangs out toward -Y. Colours from the library: the flowers faded
# mustard (kerb_paint_yellow, world-triplanar) or tan-orange and brown
# (patches of the street dog's coat texture, dog_street_coat, whose fur reads
# as dry petals); the leaves dark brown (tree_bark) or dark olive
# (tree_leaves); the cord brown.
TORAN_NAIL = (0.52, 0.05)
TORAN_SAG, TORAN_Y = 0.05, -0.03
TORAN_FLOWERS = [("kerb_paint_yellow", None), ("dog_street_coat", (0.25, 0.20)), ("kerb_paint_yellow", None),
                 ("dog_street_coat", (0.65, 0.35)), ("dog_street_coat", (0.70, 0.30))]
TORAN_LEAVES = ("tree_bark", "tree_bark", "tree_leaves")
TORAN_STRANDS = (-0.34, 0.0, 0.34)


def toran_cord(x: float) -> Vector:
    return Vector((x, TORAN_Y, TORAN_NAIL[1] - TORAN_SAG * (1.0 - (x / TORAN_NAIL[0]) ** 2)))


def marigold(b: Builder, centre, radius: float, rng: random.Random) -> None:
    """A dried marigold head: a ball of shrunken, ruffled petals."""
    c = Vector(centre)
    verts = bmesh.ops.create_icosphere(b.bm, subdivisions=2, radius=1.0)["verts"]
    phase, tilt = rng.uniform(0.0, 6.28), rng.uniform(0.0, 6.28)
    for k, v in enumerate(verts):
        d = v.co.normalized()
        ruffle = 0.16 * math.sin(11.0 * math.atan2(d.y, d.x) + phase) * math.sin(9.0 * math.acos(max(-1.0, min(1.0, d.z))) + tilt)
        r = radius * (1.0 + ruffle + rng.uniform(-0.16, 0.16))
        v.co = c + Vector((d.x * r, d.y * r * 0.85, d.z * r * 0.9))
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.smooth = True
    mat, patch = rng.choice(TORAN_FLOWERS)
    b._tag(faces, mat)
    if patch:
        salvage.frame(b, faces, c, Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0)), ("patch", patch, 1.0))


def mango_leaf(b: Builder, top: Vector, length: float, width: float, rng: random.Random) -> None:
    """A dry mango leaf hanging by its stalk: lance-shaped, folded along its
    midrib, curling out from the wall and twisting as it dried; 0.6 mm thick
    (a closed shell, so it shows from both sides whatever its material)."""
    down = Vector((rng.uniform(-0.18, 0.18), 0.0, -1.0)).normalized()
    across = Vector((1.0, 0.0, 0.0))
    across = (across - down * across.dot(down)).normalized()
    normal = down.cross(across)
    if normal.y > 0:                                  # out of the wall (-Y)
        normal = -normal
    curl, twist, fold = rng.uniform(0.012, 0.03), rng.uniform(-0.6, 0.6), rng.uniform(0.25, 0.45)
    rows = []
    for i in range(9):
        t = 0.03 + 0.97 * i / 8.0
        mid = top + down * (length * t) + normal * (curl * t * t)
        if i == 8:
            rows.append([mid])
            break
        half = width / 2.0 * math.sin(math.pi * t ** 0.8)
        tw = twist * t
        side = across * math.cos(tw) + normal * math.sin(tw)
        lift = normal * math.cos(tw) - across * math.sin(tw)
        rows.append([mid - side * half + lift * half * fold, mid, mid + side * half + lift * half * fold])
    bm = b.bm
    sheets = [[[bm.verts.new(p + normal * dt) for p in row] for row in rows] for dt in (0.0, 0.0006)]
    faces = []
    for sheet, flip in zip(sheets, (False, True)):
        for r0, r1 in zip(sheet, sheet[1:]):
            quads = ([(r0[0], r0[1], r1[0]), (r0[1], r0[2], r1[0])] if len(r1) == 1 else
                     [(r0[0], r0[1], r1[1], r1[0]), (r0[1], r0[2], r1[2], r1[1])])
            faces += [bm.faces.new(tuple(reversed(q)) if flip else q) for q in quads]
    front, back = sheets
    rim = ([(0, 0), (0, 1), (0, 2)] + [(i, 2) for i in range(1, len(rows) - 1)] + [(len(rows) - 1, 0)]
           + [(i, 0) for i in range(len(rows) - 2, 0, -1)])
    for (i, j), (k, m) in zip(rim, rim[1:] + rim[:1]):
        faces.append(bm.faces.new((front[i][j], front[k][m], back[k][m], back[i][j])))
    mat = rng.choice(TORAN_LEAVES)
    b._tag(faces, mat)
    salvage.tube(b, [top + Vector((0.0, 0.004, 0.012)), top + down * 0.004], 0.0012, mat, 4)   # stalk


def door_toran():
    """A dried toran over a doorway (see TORAN_* above). Visual only
    (`_Detail`). Bounds: the nails and the end flowers (X), the flowers'
    fronts and the wall (Y), the nails (Z top), the hanging strands (Z bottom)."""
    name = "Door_Toran"
    coll = kit.collection("Props/Doors")
    b = Builder()
    rng = random.Random(1912)
    nx, nz = TORAN_NAIL
    for side in (-1.0, 1.0):
        salvage.tube(b, [(side * nx, 0.0, nz), (side * nx, -0.045, nz)], 0.0018, salvage.NAIL, 6)
        salvage.nail(b, (side * nx, -0.045, nz), (0.0, -1.0, 0.0), radius=0.004, height=0.002, sink=0.0005)
    salvage.tube(b, [toran_cord(-nx + 2 * nx * i / 30.0) for i in range(31)], 0.0015, "tree_bark", 6)
    count = 23
    for i in range(count):                                           # flowers threaded along the cord
        x = -nx + 0.03 + (2 * nx - 0.06) * i / (count - 1)
        marigold(b, toran_cord(x) + Vector((0.0, rng.uniform(-0.002, 0.002), rng.uniform(-0.004, 0.0))),
                 rng.uniform(0.018, 0.022), rng)
    for i in range(14):                                              # leaves hanging between them
        x = -0.455 + 0.91 * i / 13.0 + rng.uniform(-0.008, 0.008)
        mango_leaf(b, toran_cord(x) + Vector((0.0, -0.012, -0.012)), rng.uniform(0.11, 0.15), rng.uniform(0.032, 0.04), rng)
    for x in TORAN_STRANDS:                                          # three strands of flowers
        top = toran_cord(x)
        bottom = top + Vector((0.0, -0.004, -0.27))
        salvage.tube(b, [top, bottom], 0.0009, "tree_bark", 4)
        for k in range(5):
            marigold(b, top.lerp(bottom, (k + 1) / 5.4), rng.uniform(0.015, 0.018), rng)
    return name, [b.build(f"{name}_Detail", coll)]


def door_nameplate():
    """A blank nameplate for a flat door (no lettering): a brass plate 20 x
    7 cm on a varnished wooden backing 24 x 10 x 1.2 cm, both chamfered, two
    domed screws. Pivot: the centre of its back; it stands out toward -Y.
    Visual only (`_Detail`). Bounds: the backing (X, Z, Y 0), the screw heads (Y)."""
    name = "Door_Nameplate"
    coll = kit.collection("Props/Doors")
    b = Builder()

    def slab(w2, h2, y0, y1, c, mat):
        def ring(y, i):
            return [Vector((-w2 + i, y, -h2 + i)), Vector((w2 - i, y, -h2 + i)), Vector((w2 - i, y, h2 - i)),
                    Vector((-w2 + i, y, h2 - i))]
        salvage.loft(b, [ring(y0, 0.0), ring(y1 + c, 0.0), ring(y1, c)], mat)

    slab(0.12, 0.05, 0.0, -0.012, 0.003, "wood_dark_varnished")
    slab(0.10, 0.035, -0.0115, -0.0135, 0.0008, "brass_worn")
    for x in (-0.088, 0.088):
        parts.lathe(b, Vector((x, -0.0133, 0.0)), Vector((0.0, -1.0, 0.0)),
                    [(0.0034, 0.0), (0.0034, 0.0007), (0.0022, 0.0015), (0.0008, 0.0019)], "brass_worn", 12,
                    caps=(True, True))
    return name, [b.build(f"{name}_Detail", coll)]


# Gate_Chain_Loose: the compound gate's chain with no padlock on it, left
# hanging (owner: "a jumpscare to close the main gate ... the chain swings").
# A noose of chain round the gate bar two bars from the bolt (GATE_BARS[6],
# Y 0.25), lying on the middle rail; the chain drops over the rail's yard-side
# top edge and hangs 45 cm, its last links curling toward the free edge.
# Pivot: that edge, LOOSE_PIVOT in Gate_Steel's axes. The hanging part
# (`_Detail`) swings about it; the noose (`_Noose_Detail`, same pivot) lies
# on the rail: swing the hanging part's node alone, or the whole piece by a
# few degrees (the noose then dips into the rail by about its angle x 5 cm).
LOOSE_PIVOT = Vector((-GATE_FRAME_X, GATE_BARS[6], GATE_MID[1]))     # (-0.025, 0.25, -0.04)
LOOSE_NOOSE_R = 0.026
LOOSE_DROP = 0.37


def gate_chain_loose():
    """See LOOSE_* above. Visual only (`_Detail`): it hangs clear of the
    gate's bolt and bars. Bounds: the noose (X back, Z top), the hanging links
    (X front, Y at the curl, Z bottom)."""
    name = "Gate_Chain_Loose"
    coll = kit.collection("Props/DoorHardware")
    steel = "steel_stainless"
    up = CHAIN_LINK_R + CHAIN_WIRE + 0.0005             # a standing link's half height, and air

    def rel(p):
        return Vector(p) - LOOSE_PIVOT

    centre = Vector((0.0, GATE_BARS[6], GATE_MID[1] + up))
    noose = Builder()
    chain_along(noose, [rel(centre + Vector((-math.cos(a), math.sin(a), 0.0)) * LOOSE_NOOSE_R)
                        for a in (2.0 * math.pi * i / 28.0 for i in range(29))], steel)
    tail = Builder()
    edge = LOOSE_PIVOT
    path = [centre + Vector((-LOOSE_NOOSE_R, 0.0, 0.0))]
    path += [edge + Vector((-up * math.sin(f), 0.0, up * math.cos(f))) for f in (math.radians(d) for d in (20, 45, 70, 90))]
    straight_end = edge + Vector((-up, 0.0, -LOOSE_DROP))
    path.append(straight_end)
    radius = 0.11
    path += [straight_end + Vector((0.0, radius * (1.0 - math.cos(t)), -radius * math.sin(t)))
             for t in (0.75 * i / 6.0 for i in range(1, 7))]
    chain_along(tail, [rel(p) for p in path], steel, flip=1)
    return name, [tail.build(f"{name}_Detail", coll), noose.build(f"{name}_Noose_Detail", coll)]


BUILDING_PROPS = [lamp_dome, lamp_emergency, door_panelled, door_fittings, gate_chain, gate_steel, gate_steel_fittings,
                  door_panelled_broken, door_boards, door_grille, door_toran, door_nameplate, gate_chain_loose]


# --- The lobby of a Japanese block (Matsubara Heights, the Japanese conversion M5)
# Built by hand: no CC0 model fits. Fronts face -Y (Godot +Z); a standing piece
# is centred on its footprint, on the floor; the noticeboard hangs with its back
# on the wall (Y 0). Sizes from the real things (tests/specs/props_kit.json).
MAILBOX_COLS, MAILBOX_ROWS = 8, 5
MAILBOX_CELL = (0.15, 0.11)                      # one box's opening: width, height
MAILBOX_RAIL = 0.008                             # the steel between two boxes
MAILBOX_DEPTH = 0.32
MAILBOX_BASE = 0.86                              # the closed cabinet the boxes stand on
MAILBOX_TAPED = (2, 5, 9, 14, 17, 22, 27, 30, 33, 38)   # vacant flats: tape over the slot


def mailbox_size() -> tuple[float, float, float]:
    w = MAILBOX_COLS * MAILBOX_CELL[0] + (MAILBOX_COLS + 1) * MAILBOX_RAIL
    h = MAILBOX_ROWS * MAILBOX_CELL[1] + (MAILBOX_ROWS + 1) * MAILBOX_RAIL
    return w, MAILBOX_DEPTH, MAILBOX_BASE + h


MAILBOX_DOOR_GAP = 0.0015                       # the doors' backs, clear of the rails' fronts
# The flats whose box is full of old post (row * MAILBOX_COLS + col; row 0 is
# the top floor, 5F): 407's (taped over, the post kept coming).
MAILBOX_STUFFED = (14,)
MAILBOX_POST = (3, 11, 20, 26, 35)               # an occupied box with a flyer or two in it


def mailbox_cell(col: int, row: int) -> tuple[float, float, float, float]:
    """A box's opening: x0, x1, z0, z1."""
    w, _, _ = mailbox_size()
    x0 = -w / 2 + MAILBOX_RAIL + col * (MAILBOX_CELL[0] + MAILBOX_RAIL)
    z0 = MAILBOX_BASE + MAILBOX_RAIL + (MAILBOX_ROWS - 1 - row) * (MAILBOX_CELL[1] + MAILBOX_RAIL)
    return x0, x0 + MAILBOX_CELL[0], z0, z0 + MAILBOX_CELL[1]


def mailbox_bank():
    """集合ポスト: the tenants' letterboxes, 5 rows of 8, in painted steel on
    a closed base. Each box is hollow and has its own door (a part that
    opens, hinged on its left: <Piece>_DoorL01..40, props/furniture/
    openable_parts.gd), with its slot (a black flap), a white name strip
    (blank: whose names, TBD) and a dial lock; vacant flats' slots are taped
    over. Some boxes hold a flyer; 407's, taped, is full of old post.
    Bounds: the carcass (X +-0.636, Y to +0.16, Z 0..1.458); in front, the
    dial locks (Y -0.1735). The carcass and every door collide as their
    bounding boxes."""
    name = "Mailbox_Bank"
    coll = kit.collection("Props/Lobby")
    w, d, h = mailbox_size()
    steel, black, white, chrome = "lobby_steel", "vehicle_black_matte", "lamp_enamel_white", "chrome"
    b = Builder()
    front, back = -d / 2 + 0.002, d / 2 - 0.008
    b.box((-w / 2, -d / 2, 0.0), (w / 2, d / 2, MAILBOX_BASE + 0.005), steel)           # the base, into the boxes
    b.box((-w / 2 + 0.02, -d / 2 - 0.003, 0.03), (w / 2 - 0.02, -d / 2 + 0.01, MAILBOX_BASE - 0.03), steel)  # its door
    b.box((-0.06, -d / 2 - 0.012, MAILBOX_BASE - 0.12), (0.06, -d / 2 + 0.001, MAILBOX_BASE - 0.105), chrome)  # its pull
    b.box((-w / 2, back, MAILBOX_BASE), (w / 2, d / 2, h), steel)                       # the boxes' back
    for col in range(MAILBOX_COLS + 1):                                                 # uprights, the ends too
        x = -w / 2 + col * (MAILBOX_CELL[0] + MAILBOX_RAIL)
        b.box((x, front, MAILBOX_BASE), (x + MAILBOX_RAIL, back + 0.002, h), steel)
    for row in range(MAILBOX_ROWS + 1):                                                 # shelves, set back 1.5 mm
        z = MAILBOX_BASE + row * (MAILBOX_CELL[1] + MAILBOX_RAIL)
        b.box((-w / 2 + 0.002, front + MAILBOX_DOOR_GAP, z), (w / 2 - 0.002, back + 0.002, z + MAILBOX_RAIL), steel)
    rng = random.Random(407)
    for row in range(MAILBOX_ROWS):
        for col in range(MAILBOX_COLS):
            x0, x1, z0, _ = mailbox_cell(col, row)
            k = row * MAILBOX_COLS + col
            if k in MAILBOX_STUFFED:                 # leaning in rows, front to back, up to the slot
                for i in range(9):
                    y = front + 0.03 + i * 0.028
                    b.rbox(((x0 + x1) / 2 + rng.uniform(-0.01, 0.01), y, z0 + 0.052), (0.118, 0.004, 0.1),
                           "paper_flyer" if i % 3 else "cardboard_box_01", pitch=rng.uniform(-6, 6))
            elif k in MAILBOX_POST:                  # one flyer leaning on the box's side
                b.rbox((x0 + 0.03, front + 0.12, z0 + 0.045), (0.004, 0.16, 0.098), "paper_flyer_pink", pitch=-14.0)
    objects = boxed(name, [b.build(name, coll)], coll)
    for row in range(MAILBOX_ROWS):
        for col in range(MAILBOX_COLS):
            k = row * MAILBOX_COLS + col
            x0, x1, z0, z1 = mailbox_cell(col, row)
            face = front - MAILBOX_DOOR_GAP - 0.008                                     # the door's front
            door = Builder()
            door.box((x0 - 0.003, face, z0 - 0.003), (x1 + 0.003, front - MAILBOX_DOOR_GAP, z1 + 0.003), steel)
            door.box((x0 + 0.025, face - 0.003, z1 - 0.035), (x1 - 0.025, face + 0.001, z1 - 0.018), black)   # slot flap
            door.box((x0 + 0.012, face - 0.0015, z0 + 0.012), (x0 + 0.072, face + 0.001, z0 + 0.026), white)  # name strip
            door.cyl((x1 - 0.022, face - 0.003, z0 + 0.028), 0.011, 0.006, "y", chrome, segments=10)          # dial lock
            if k in MAILBOX_TAPED:
                door.rbox(((x0 + x1) / 2, face - 0.0045, z1 - 0.027), (0.13, 0.0012, 0.022), "cardboard_box_01",
                          pitch=8.0 if col % 2 else -6.0)
            part = f"{name}_DoorL{k + 1:02d}"
            objects += boxed(part, [door.build(part, coll)], coll)
    return name, objects


SHOE_CABINET = (0.9, 0.36, 1.05)                 # 下駄箱: width, depth, height
SHOE_SHELVES = (0.33, 0.57, 0.81)                # its shelves' tops
SHOE_PANEL = 0.015                               # its steel's thickness


def shoe(b: Builder, x: float, y: float, z: float, length: float, upper: str, sole: str,
         height: float | None = None) -> None:
    """One shoe standing on z, toe to the front (-Y): a sole, the upper over
    the heel and instep, a rounded toe."""
    width = length * 0.36
    tall = height if height is not None else length * 0.28
    b.soft((x, y, z + 0.009), (width, length, 0.018), 0.008, sole)
    b.soft((x, y + length * 0.14, z + 0.016 + tall * 0.5), (width * 0.94, length * 0.68, tall), min(width, tall) * 0.3, upper)
    b.soft((x, y - length * 0.32, z + 0.016 + 0.024), (width * 0.9, length * 0.34, 0.048), width * 0.4, upper)


def shoe_cabinet():
    """下駄箱: a steel shoe cabinet by the entrance on a plinth, hollow, with
    three shelves; two doors with ventilation louvres and pulls that open
    (<Piece>_DoorL / _DoorR, hinged at the outer edges). What was left in it:
    a man's black shoes and short rain boots on the floor, a woman's pumps
    and white trainers above, a child's small red shoes alone on the next
    shelf, a folded cloth on the top one. Bounds: X +-0.45, Y to +0.18,
    Z 0..1.05; in front, the pulls (Y -0.2). The carcass and each door
    collide as their bounding boxes."""
    name = "Shoe_Cabinet"
    coll = kit.collection("Props/Lobby")
    w, d, h = SHOE_CABINET
    t = SHOE_PANEL
    steel, black, chrome = "lobby_steel", "vehicle_black_matte", "chrome"
    front = -d / 2 + 0.002                                                                 # the carcass's front edge
    b = Builder()
    b.box((-w / 2 + 0.02, -d / 2 + 0.03, 0.0), (w / 2 - 0.02, d / 2 - 0.02, 0.07), black)   # plinth, set back
    b.box((-w / 2, front, 0.07), (-w / 2 + t, d / 2, h), steel)                             # sides
    b.box((w / 2 - t, front, 0.07), (w / 2, d / 2, h), steel)
    inner = (-w / 2 + t - 0.002, w / 2 - t + 0.002)                                         # into the sides
    b.box((inner[0], front + 0.0015, h - t), (inner[1], d / 2, h), steel)                   # top
    b.box((inner[0], front + 0.0015, 0.07), (inner[1], d / 2, 0.07 + t), steel)             # bottom
    b.box((inner[0], d / 2 - 0.01, 0.07 + t - 0.002), (inner[1], d / 2, h - t + 0.002), steel)  # back
    for top in SHOE_SHELVES:
        b.box((inner[0], front + 0.02, top - 0.012), (inner[1], d / 2 - 0.008, top), steel)
    floor, y = 0.07 + t, 0.01
    leather, rubber, white, red = "shoe_leather_black", "tyre_rubber", "lamp_enamel_white", "vehicle_paint_red"
    for dx in (-0.055, 0.055):                    # a man's black shoes, on the floor
        shoe(b, -0.26 + dx, y, floor, 0.27, leather, rubber, 0.075)
    for dx in (-0.06, 0.06):                      # short rain boots
        shoe(b, 0.2 + dx, y + 0.005, floor, 0.26, rubber, rubber, 0.2)
    for dx in (-0.05, 0.05):                      # a woman's pumps
        shoe(b, -0.24 + dx, y, SHOE_SHELVES[0], 0.24, leather, leather, 0.05)
    for dx in (-0.055, 0.055):                    # white trainers
        shoe(b, 0.18 + dx, y, SHOE_SHELVES[0], 0.27, white, white, 0.08)
    for dx in (-0.035, 0.035):                    # a child's red shoes, alone
        shoe(b, 0.02 + dx, y + 0.03, SHOE_SHELVES[1], 0.16, red, rubber, 0.05)
    b.soft((-0.2, 0.02, SHOE_SHELVES[2] + 0.02), (0.26, 0.2, 0.04), 0.012, "cloth_linen")   # a folded cloth
    objects = boxed(name, [b.build(name, coll)], coll)
    for side, part in ((-1, "DoorL"), (1, "DoorR")):
        door = Builder()
        x0, x1 = sorted((side * 0.006, side * w / 2))
        face = -d / 2 - 0.008                                                              # the door's front
        door.box((x0, face, 0.075), (x1, front - 0.0015, h - 0.004), steel)                 # overlays the carcass
        for i in range(6):                                                                  # louvres
            z = h - 0.12 - i * 0.03
            door.box((x0 + 0.06, face - 0.002, z), (x1 - 0.06, face + 0.001, z + 0.012), black)
        px = side * 0.04
        door.box((px - 0.012, face - 0.012, 0.55), (px + 0.012, face + 0.001, 0.68), chrome)  # pull
        objects += boxed(f"{name}_{part}", [door.build(f"{name}_{part}", coll)], coll)
    return name, objects


UMBRELLA_STAND = (0.48, 0.24, 0.5)


def umbrella(b: Builder, x: float, y: float, canopy: str, handle: str) -> None:
    """A closed umbrella standing on its tip: the folded canopy, the shaft
    above it and a J handle turned toward +X."""
    b.lathe((x, y, 0.0), [(0.0, 0.035), (0.004, 0.035), (0.004, 0.07), (0.022, 0.16), (0.036, 0.36), (0.03, 0.55),
                          (0.012, 0.64), (0.0, 0.645)], canopy, segments=12)
    b.cyl((x, y, 0.69), 0.006, 0.1, "z", "chrome", segments=8)
    hook = [(x + 0.03 - 0.03 * math.cos(t), y, 0.74 + 0.03 * math.sin(t)) for t in (math.pi * i / 8 for i in range(9))]
    b.tube([(x, y, 0.73)] + hook[1:], 0.009, handle, 8)


def umbrella_stand():
    """傘立て: a stainless umbrella stand (two rows of four holes) on a black
    drip tray, two umbrellas left in it: a clear vinyl one and a black one.
    Bounds: the frame (X +-0.24, Y +-0.12, Z 0); the umbrellas' handles
    rise to Z 0.779. Collides as its convex hull."""
    name = "Umbrella_Stand"
    coll = kit.collection("Props/Lobby")
    b = Builder()
    w, d, h = UMBRELLA_STAND
    steel = "lobby_steel"
    b.box((-w / 2 + 0.01, -d / 2 + 0.01, 0.0), (w / 2 - 0.01, d / 2 - 0.01, 0.03), "vehicle_black_matte")   # tray
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * w / 2 - (0.012 if sx > 0 else 0.0), sy * d / 2 - (0.012 if sy > 0 else 0.0), 0.0),
                  (sx * w / 2 + (0.0 if sx > 0 else 0.012), sy * d / 2 + (0.0 if sy > 0 else 0.012), h), steel)
    # Every rail runs 6 mm into what it meets (no two corners in one place), 1 mm under the legs' tops.
    for z in (0.12, h - 0.013):                                                             # two rims
        for sy in (-1, 1):
            b.box((-w / 2 + 0.006, sy * d / 2 - (0.01 if sy > 0 else 0.0), z), (w / 2 - 0.006, sy * d / 2 + (0.0 if sy > 0 else 0.01), z + 0.012), steel)
        for sx in (-1, 1):
            b.box((sx * w / 2 - (0.01 if sx > 0 else 0.0), -d / 2 + 0.006, z - 0.0005), (sx * w / 2 + (0.0 if sx > 0 else 0.01), d / 2 - 0.006, z + 0.0115), steel)
    b.box((-w / 2 + 0.006, -0.004, h - 0.0125), (w / 2 - 0.006, 0.004, h - 0.0015), steel)  # the middle bar
    for i in range(1, 4):
        x = -w / 2 + i * w / 4
        b.box((x - 0.004, -d / 2 + 0.006, h - 0.012), (x + 0.004, d / 2 - 0.006, h - 0.002), steel)  # the cross bars
    umbrella(b, -w / 2 + w / 8, -d / 4, "glass_dusty", "lamp_enamel_white")
    umbrella(b, w / 8, d / 4, "cloth_nylon", "vehicle_black_matte")
    return name, hulled(name, [b.build(name, coll)], coll)


NOTICEBOARD = (0.9, 0.6, 0.025)                  # 掲示板: width, height, depth


def noticeboard():
    """掲示板: a felt noticeboard in an aluminium frame, hung on the wall (its
    back on Y 0, front toward -Y), centred on its pivot. The notices pinned to
    it are the level's (gen_building.py), in the text table's words. Bounds:
    X +-0.45, Y -0.025..0, Z +-0.3. No collider (it is 2.5 cm off the wall)."""
    name = "Noticeboard"
    coll = kit.collection("Props/Lobby")
    b = Builder()
    w, h, d = NOTICEBOARD
    frame = "lobby_steel"
    # The felt and the side bars run into the bars they meet (no two corners in one place).
    b.box((-w / 2 + 0.012, -d + 0.006, -h / 2 + 0.012), (w / 2 - 0.012, -0.001, h / 2 - 0.012), "noticeboard_felt")
    for sz in (-1, 1):
        b.box((-w / 2, -d, sz * h / 2 - (0.02 if sz > 0 else 0.0)), (w / 2, 0.0, sz * h / 2 + (0.0 if sz > 0 else 0.02)), frame)
    for sx in (-1, 1):
        b.box((sx * w / 2 - (0.02 if sx > 0 else 0.0), -d + 0.001, -h / 2 + 0.01), (sx * w / 2 + (0.0 if sx > 0 else 0.02), -0.001, h / 2 - 0.01), frame)
    return name, [b.build(f"{name}_Detail", coll)]


LOBBY_PROPS = [mailbox_bank, shoe_cabinet, umbrella_stand, noticeboard]


# --- The yard (the Japanese conversion, M2: S1's bicycle goes over) ---------------
# A mamachari (ママチャリ), the step-through city bicycle every Japanese block
# keeps by its wall: 26" wheels, a wire basket in front, a carrier behind, a
# chain guard, swept-back bars, on its two-legged rear stand. Built along X
# (front +X), standing on Z 0. Sizes from the design, not measured.
BIKE_WHEEL_R = 0.33            # to the tyre's outside (26 x 1 3/8)
BIKE_TYRE = 0.018              # the tyre's tube radius
BIKE_BASE = 0.55               # each axle from the middle (wheelbase 1.10)


def bicycle(paint: str) -> list:
    b = Builder()
    rim_r = BIKE_WHEEL_R - BIKE_TYRE
    axle_z = BIKE_WHEEL_R
    black, chrome = "vehicle_black_matte", "chrome"
    for x in (-BIKE_BASE, BIKE_BASE):
        b.torus((x, 0.0, axle_z), rim_r, BIKE_TYRE, "y", "tyre_rubber", seg=32, ring=8)      # tyre
        b.torus((x, 0.0, axle_z), rim_r - 0.022, 0.006, "y", chrome, seg=32, ring=4)          # rim
        b.cyl((x, 0.0, axle_z), 0.022, 0.1, "y", chrome, segments=12)                         # hub
        for k in range(16):                                                                   # spokes
            a = 2 * math.pi * k / 16
            side = 0.03 if k % 2 else -0.03
            # From the hub's flange (each its own hole) to the rim.
            b.tube([(x + 0.018 * math.cos(a), side, axle_z + 0.018 * math.sin(a)),
                    (x + (rim_r - 0.028) * math.cos(a), 0.0, axle_z + (rim_r - 0.028) * math.sin(a))], 0.0012, chrome, 4)
        # The mudguard: a flat strip over the top of the wheel.
        guard = [(x + (BIKE_WHEEL_R + 0.02) * math.cos(t), 0.0, axle_z + (BIKE_WHEEL_R + 0.02) * math.sin(t))
                 for t in (math.radians(d) for d in range(20, 181, 16))]
        b.tube(guard if x > 0 else [(-g[0] - 2 * BIKE_BASE, g[1], g[2]) for g in guard], 0.012, chrome, 6,
               up=(0, 0, 1), section=(0.25, 2.2))
    head_lo, head_hi = Vector((0.40, 0.0, 0.60)), Vector((0.36, 0.0, 0.80))
    bb = Vector((0.0, 0.0, 0.27))                                                             # bottom bracket
    seat = Vector((-0.17, 0.0, 0.72))
    # The step-through frame: down from the head tube in a low curve to the bracket.
    b.tube([head_lo, (0.30, 0.0, 0.42), (0.16, 0.0, 0.29), bb], 0.02, paint, 10)
    b.tube([head_lo, head_hi], 0.022, paint, 10)                                              # head tube
    b.tube([bb, seat], 0.017, paint, 10)                                                      # seat tube
    for s in (-1, 1):
        b.tube([bb + Vector((0, s * 0.02, 0)), (-BIKE_BASE, s * 0.05, axle_z)], 0.009, paint, 8)    # chain stays
        b.tube([seat + Vector((0.02, s * 0.02, -0.05)), (-BIKE_BASE, s * 0.05, axle_z)], 0.008, paint, 8)  # seat stays
        b.tube([head_lo + Vector((0, s * 0.04, 0)), (BIKE_BASE, s * 0.05, axle_z)], 0.011, chrome, 8)       # fork
        # The rear stand, its two legs down to the ground behind the axle.
        b.tube([(-BIKE_BASE, s * 0.06, axle_z), (-BIKE_BASE - 0.1, s * 0.12, 0.012)], 0.007, chrome, 6)
    b.box((-0.48, -0.06, 0.25), (0.02, 0.06, 0.3), black)                                     # chain guard
    b.cyl(bb, 0.08, 0.012, "y", chrome, segments=20)                                          # chain ring
    for s in (-1, 1):                                                                         # cranks and pedals
        b.tube([bb + Vector((0, s * 0.03, 0)), bb + Vector((s * 0.13, s * 0.08, -s * 0.06))], 0.008, chrome, 6)
        b.box((s * 0.13 - 0.04, s * 0.08 + (0.0 if s > 0 else -0.09), -s * 0.06 + 0.27 - 0.012),
              (s * 0.13 + 0.04, s * 0.08 + (0.09 if s > 0 else 0.0), -s * 0.06 + 0.27 + 0.012), black)
    b.tube([seat, seat + Vector((-0.01, 0.0, 0.1))], 0.012, chrome, 8)                        # seat post
    b.blob(seat + Vector((-0.02, 0.0, 0.14)), 0.12, "vehicle_seat_black", squash=(1.0, 0.65, 0.33))   # saddle
    # The carrier over the rear wheel.
    for s in (-1, 1):
        b.tube([(-0.30, s * 0.07, 0.74), (-0.80, s * 0.07, 0.74)], 0.006, chrome, 6)
        b.tube([(-0.78, s * 0.07, 0.74), (-BIKE_BASE, s * 0.06, axle_z)], 0.005, chrome, 6)
    for x in (-0.3, -0.55, -0.8):
        b.tube([(x, -0.07, 0.74), (x, 0.07, 0.74)], 0.005, chrome, 6)
    # Swept-back bars on a stem, grips at their ends.
    stem = head_hi + Vector((-0.02, 0.0, 0.14))
    b.tube([head_hi, stem], 0.013, chrome, 8)
    for s in (-1, 1):
        b.tube([stem, stem + Vector((-0.08, s * 0.14, 0.02)), stem + Vector((-0.2, s * 0.26, 0.02))], 0.011, chrome, 8)
        b.cyl(stem + Vector((-0.235, s * 0.27, 0.02)), 0.017, 0.11, "x", black, segments=10)          # grip
    # The wire basket in front of the bars, on a stay to the fork's crown.
    lo_x, hi_x, half_y, z0, z1 = 0.42, 0.74, 0.17, 0.74, 0.98
    for z in (z0, z1):
        # Round the rim and 1 cm on past its first corner (no ring where another is).
        b.tube([(lo_x, -half_y, z), (hi_x, -half_y, z), (hi_x, half_y, z), (lo_x, half_y, z), (lo_x, -half_y + 0.01, z)],
               0.004, chrome, 4)
    for x in (lo_x, hi_x):
        for y in (-half_y, -half_y / 2, 0.0, half_y / 2, half_y):
            b.tube([(x, y, z0), (x, y, z1)], 0.0025, chrome, 4)
    for x in (lo_x + 0.08, lo_x + 0.16, lo_x + 0.24):
        for y in (-half_y, half_y):
            b.tube([(x, y, z0), (x, y, z1)], 0.0025, chrome, 4)
    b.box((lo_x + 0.001, -half_y + 0.001, z0 - 0.0035), (hi_x - 0.001, half_y - 0.001, z0 + 0.0015), chrome)   # its floor
    b.tube([(lo_x + 0.05, 0.0, z0), (BIKE_BASE + 0.02, 0.0, axle_z + 0.05)], 0.005, chrome, 6)  # stay
    b.cyl(stem + Vector((-0.12, 0.12, 0.035)), 0.022, 0.02, "z", chrome, segments=14)           # the bell
    return b


def bicycle_city():
    """ママチャリ: the city bicycle on its rear stand, a silver-grey frame.
    Bounds: the mudguards' tips (X +-0.8815: an axle 0.55 out, the guard's
    arc 0.35 round it ending 20 degrees above the axle, plus the strip's
    3 mm), the grips' ends (Y +-0.287: 0.27 out, 17 mm round), the bell's top
    (Z 0.985); the tyres stand on Z 0. Collides as its convex hull (it may be
    knocked over: the hull goes with it)."""
    name = "Bicycle_City"
    coll = kit.collection("Props/Yard")
    return name, hulled(name, [bicycle("vehicle_paint_white").build(name, coll)], coll)


YARD_PROPS = [bicycle_city]


# --- What is kept in a closet (押入れ; the M2 scares detailed, 18 Dec 2026) -----
# Bedding folded on its middle shelf and a clothes case under it. Soft boxes,
# their covers printed by tools/textures/make_textiles.py. Fronts face -Y
# (Godot +Z); each stands centred on its footprint.
FUTON = (1.0, 0.68, 0.075)                       # 敷布団 folded in three: a third of its length, its width, its thickness
QUILT = (0.98, 0.7, 0.1)                         # 掛布団, thicker, folded the same way
FOLD_SINK = 0.008                                # each fold pressed into the one under it
FOLD_SHIFT = ((0.0, 0.0), (0.01, -0.008), (-0.01, 0.008))     # the folds a little askew


def folded(name: str, size, mat: str):
    """Bedding folded in three: three soft layers, each a little askew.
    Bounds: X +-(size.x/2 + 0.01), Y +-(size.y/2 + 0.008), Z 0..3 x size.z
    less 2 x FOLD_SINK. Collides as its hull."""
    coll = kit.collection("Props/Closet")
    b = Builder()
    for i, (dx, dy) in enumerate(FOLD_SHIFT):
        z0 = i * (size[2] - FOLD_SINK)
        b.soft((dx, dy, z0 + size[2] / 2), size, 0.03, mat)
    return name, hulled(name, [b.build(name, coll)], coll)


def futon_folded_indigo():
    return folded("Futon_Folded_Indigo", FUTON, "futon_cover_indigo")


def futon_folded_floral():
    return folded("Futon_Folded_Floral", QUILT, "futon_cover_floral")


PILLOW = (0.5, 0.32, 0.11)


def pillow_soba():
    """そば殻枕: a buckwheat pillow in a striped cover. Bounds: X +-0.25,
    Y +-0.16, Z 0..0.11. Collides as its hull."""
    name = "Pillow_Soba"
    coll = kit.collection("Props/Closet")
    b = Builder().soft((0.0, 0.0, PILLOW[2] / 2), PILLOW, 0.045, "pillow_ticking", segments=4)
    return name, hulled(name, [b.build(name, coll)], coll)


STORAGE_CASE = (0.44, 0.7, 0.69)                 # 衣装ケース: width, depth, height
CASE_WALL = 0.012                                # its shell
CASE_SHELF = 0.008                               # between two drawers
CASE_FOOT = 0.02                                 # its base


def case_bay(k: int) -> tuple[float, float]:
    """The k-th drawer's bay (0 the top): its bottom and top."""
    _, _, h = STORAGE_CASE
    bay = (h - CASE_WALL - CASE_FOOT - 2 * CASE_SHELF) / 3
    top = h - CASE_WALL - k * (bay + CASE_SHELF)
    return top - bay, top


def storage_case():
    """衣装ケース: a milky plastic clothes case of three drawers (parts that
    open: <Piece>_Drawer1..3, props/furniture/openable_parts.gd), each with
    a moulded lip to pull it by and clothes folded in it: summer things on
    top, trousers and a towel in the middle, a yukata and a small box at
    the bottom. Bounds: X +-0.22, Y from -0.374 (the lips) to +0.35,
    Z 0..0.69. The shell and each drawer collide as their bounding boxes."""
    name = "Storage_Case"
    coll = kit.collection("Props/Closet")
    w, d, h = STORAGE_CASE
    plastic = "storage_case_plastic"
    b = Builder()
    front = -d / 2
    b.box((-w / 2, front, 0.0), (w / 2, d / 2, CASE_FOOT), plastic)                     # base
    b.box((-w / 2, front, CASE_FOOT - 0.002), (-w / 2 + CASE_WALL, d / 2, h), plastic)   # sides
    b.box((w / 2 - CASE_WALL, front, CASE_FOOT - 0.002), (w / 2, d / 2, h), plastic)
    inner = (-w / 2 + CASE_WALL - 0.002, w / 2 - CASE_WALL + 0.002)
    b.box((inner[0], front + 0.0015, h - CASE_WALL), (inner[1], d / 2, h), plastic)     # top
    b.box((inner[0], d / 2 - CASE_WALL, CASE_FOOT - 0.002), (inner[1], d / 2, h - CASE_WALL + 0.002), plastic)   # back
    for k in (0, 1):                                                                     # between the drawers
        bottom, _ = case_bay(k)
        b.box((inner[0], front + 0.0015, bottom - CASE_SHELF), (inner[1], d / 2 - CASE_WALL + 0.002, bottom), plastic)
    objects = boxed(name, [b.build(name, coll)], coll)
    clothes = (
        [("cloth_linen", (-0.08, 0.0), (0.16, 0.28, 0.06)), ("futon_cover_floral", (0.09, 0.05), (0.15, 0.26, 0.05))],
        [("cloth_denim", (-0.07, -0.02), (0.18, 0.3, 0.07)), ("pillow_ticking", (0.1, 0.06), (0.14, 0.22, 0.05))],
        [("futon_cover_indigo", (-0.06, 0.02), (0.2, 0.36, 0.07)), ("cardboard_box_01", (0.1, -0.12), (0.12, 0.16, 0.08))],
    )
    for k in range(3):
        bottom, top = case_bay(k)
        dr = Builder()
        tray = (-w / 2 + CASE_WALL + 0.006, w / 2 - CASE_WALL - 0.006)                  # clear of the shell's sides
        dr.box((-w / 2 + CASE_WALL - 0.004, front - 0.004, bottom + 0.002), (w / 2 - CASE_WALL + 0.004, front + 0.012, top - 0.002), plastic)   # its front
        dr.box((-0.08, front - 0.024, top - 0.022), (0.08, front - 0.0035, top - 0.01), plastic)   # the lip
        floor = bottom + 0.008
        dr.box((tray[0], front + 0.01, bottom + 0.004), (tray[1], d / 2 - CASE_WALL - 0.006, floor), plastic)   # its floor
        for x0, x1 in ((tray[0], tray[0] + 0.005), (tray[1] - 0.005, tray[1])):                               # its sides
            dr.box((x0, front + 0.01, floor - 0.002), (x1, d / 2 - CASE_WALL - 0.006, top - 0.03), plastic)
        dr.box((tray[0] + 0.004, d / 2 - CASE_WALL - 0.011, floor - 0.002), (tray[1] - 0.004, d / 2 - CASE_WALL - 0.006, top - 0.03), plastic)   # its back
        for mat, (cx, cy), size in clothes[k]:
            dr.soft((cx, cy, floor - 0.003 + size[2] / 2), size, 0.015, mat)
        part = f"{name}_Drawer{k + 1}"
        objects += boxed(part, [dr.build(part, coll)], coll)
    return name, objects


CLOSET_PROPS = [futon_folded_indigo, futon_folded_floral, pillow_soba, storage_case]


# --- Small things kept in a drawer (owner, 18 Dec 2026: "the drawers ... should
# be openable, add those details as well"). They ride in the drawer
# (gen_building.py DRAWER_THINGS); seen, never touched: no collider. Each
# stands centred on its footprint, its underside on Z 0.
ENVELOPE = (0.162, 0.114, 0.003)                 # a C6 envelope; 1.5 mm of air between two
ENVELOPES = ((0.0, 0.0, "paper_flyer"), (0.006, -0.004, "cardboard_box_01"), (-0.005, 0.003, "paper_flyer"),
             (0.004, 0.005, "paper_flyer_pink"), (-0.003, -0.003, "paper_flyer"))


def letters_bundle():
    """Five envelopes, a little askew, tied across with string. Bounds: the
    envelopes' corners (X -0.086..0.087, Y -0.061..0.062) and the string's
    loop (Z 0..0.0255). Visual only."""
    name = "Letters_Bundle"
    coll = kit.collection("Props/Drawer")
    b = Builder()
    ex, ey, et = ENVELOPE
    for i, (dx, dy, mat) in enumerate(ENVELOPES):
        z = 0.0015 + i * (et + 0.0015)
        b.box((dx - ex / 2, dy - ey / 2, z), (dx + ex / 2, dy + ey / 2, z + et), mat)
    top = 0.0015 + len(ENVELOPES) * (et + 0.0015) + 0.0015
    b.box((-0.003, -ey / 2 - 0.004, 0.0), (0.003, ey / 2 + 0.004, top), "cloth_linen")      # string, both ways
    b.box((-ex / 2 + 0.03, -0.003, 0.0), (-ex / 2 + 0.036, 0.003, top), "cloth_linen")
    return name, [b.build(name, coll)]


def glasses_case():
    """A hard glasses case in worn black leatherette. Bounds: X +-0.08,
    Y +-0.03, Z 0..0.035. Visual only."""
    name = "Glasses_Case"
    coll = kit.collection("Props/Drawer")
    b = Builder().soft((0.0, 0.0, 0.0175), (0.16, 0.06, 0.035), 0.015, "shoe_leather_black", segments=4)
    return name, [b.build(name, coll)]


def candles_matches():
    """For the power cuts: a box of matches and three white candle stubs lying
    by it. Bounds: X -0.07 (the stubs)..0.075 (the box), Y -0.0425 (the
    third stub)..0.0375 (the box), Z 0..0.019 (the long stubs). Visual only."""
    name = "Candles_Matches"
    coll = kit.collection("Props/Drawer")
    b = Builder()
    b.box((0.02, 0.0025, 0.0), (0.075, 0.0375, 0.018), "cardboard_box_01")                 # the matchbox
    b.box((0.0235, 0.0, 0.0025), (0.0715, 0.003, 0.0155), "vehicle_paint_red")             # its striker, 2.5 mm proud
    for i, (length, x) in enumerate(((0.09, -0.025), (0.07, -0.02), (0.055, -0.0425))):
        b.cyl((x, -0.012 - i * 0.011, 0.0095 if i < 2 else 0.0085), 0.0095 if i < 2 else 0.0085, length, "x",
              "lamp_enamel_white", segments=12)
    return name, [b.build(name, coll)]


DRAWER_PROPS = [letters_bundle, glasses_case, candles_matches]


def main() -> None:
    kit.reset_scene()
    pieces = [phone()] + [make() for make in STREET_PROPS + ROOM_PROPS + BUILDING_PROPS + LOBBY_PROPS + YARD_PROPS + CLOSET_PROPS + DRAWER_PROPS]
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
