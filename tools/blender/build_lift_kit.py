"""Builds the lift kit and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_lift_kit.py

Outputs:
  assets/models/lift/<Piece>.glb             game assets
  art_source/blender/lift/lift_kit.blend     editable source

The building's lift (owner, 3 Dec 2026): an old collapsible-gate lift, the kind
still running in older Indian apartment blocks. A folding scissor gate in a
steel-lined doorway on every landing, a second gate on the car, a painted
steel car with wood panelling below a brass rail, a semicircular floor dial
over each landing doorway. Behind the gates the shaft shows what moves it:
guide rails, the steel ropes, the counterweight, and spring buffers in the pit.

Sizes fit the building's shaft (tools/greybox/gen_building.py): 1.6 x 1.6 m
inside its concrete lining, landing doorways 1.0 x 2.1 m in a 0.2 m wall, the
car 1.3 m wide and 1.27 m deep, 2.2 m high inside.

Axes (kit_lib): X width, Y depth (+Y = behind, Godot -Z), Z up.
  Landing pieces: pivot at the doorway's foot, on the corridor face of the
  wall, in the middle of the opening; +Y runs through the wall into the shaft.
  The car: pivot on its floor, at the middle of its front edge; +Y runs to its
  back wall. Shaft pieces say their own pivot.

Collision: the landing gate is the only thing the player can touch, so it is
the only piece with a collider (its exact bounding box: a closed collapsible
gate cannot be reached through). Everything behind it is in a shaft that is
closed on every floor and has no collision (spec "NONE"); the frame round the
doorway stands at most 8 mm proud of the wall (a `_Detail`, like a door bolt).
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder, bounds_of  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "lift"
BLEND = kit.ROOT / "art_source" / "blender" / "lift" / "lift_kit.blend"

GATE_PAINT, CREAM, GREASY = "lift_gate_paint", "lift_paint_cream", "lift_steel_greasy"
# The car's own gate is in old aluminium paint (the landing gates are bottle green).
CAR_GATE_PAINT = "lift_gate_silver"
BRASS, WOOD, ALLOY = "brass_worn", "wood_dark_varnished", "engine_alloy"

# Landing doorway (wall opening) and the gate in it.
OPEN_HALF, OPEN_H, WALL_T = 0.5, 2.1, 0.2
LINING = 0.003                 # steel lining of the reveal
PROUD = 0.008                  # architrave and sill lip stand this far into the corridor
ARCHITRAVE = 0.06
SILL_T = 0.004

# Car, measured from its pivot (front edge of the floor, middle).
CAR_HALF, CAR_DEPTH, CAR_H = 0.65, 1.27, 2.2
CAR_WALL = 0.03


# --- Shapes the Builder does not have ----------------------------------------------

def prism(b: Builder, points, y0: float, y1: float, mat: str) -> None:
    """Convex polygon in the XZ plane (points in order) extruded from y0 to y1."""
    front = [b.bm.verts.new((x, y0, z)) for x, z in points]
    back = [b.bm.verts.new((x, y1, z)) for x, z in points]
    faces = [b.bm.faces.new(front), b.bm.faces.new(list(reversed(back)))]
    n = len(points)
    faces += [b.bm.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n])) for i in range(n)]
    b._tag(faces, mat)


def band(b: Builder, r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, mat: str,
         segments: int = 24) -> None:
    """Arc of a flat ring in the XZ plane round the origin, from angle a0 to a1
    (degrees from +X towards +Z), between radii r0 and r1, y0..y1 thick."""
    rings = []
    for i in range(segments + 1):
        a = math.radians(a0 + (a1 - a0) * i / segments)
        c, s = math.cos(a), math.sin(a)
        rings.append([b.bm.verts.new((r * c, y, r * s)) for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))])
    faces = [b.bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % 4], rings[i][(k + 1) % 4]))
             for i in range(segments) for k in range(4)]
    faces += [b.bm.faces.new(rings[0]), b.bm.faces.new(list(reversed(rings[-1])))]
    b._tag(faces, mat)


def strap(b: Builder, p0, p1, y0: float, y1: float, width: float, mat: str, reach: float = 0.006) -> None:
    """Flat bar from p0 to p1 (XZ points), `width` across, y0..y1 thick, running
    `reach` past each end (into the bar it is pinned to)."""
    (x0, z0), (x1, z1) = p0, p1
    length = math.hypot(x1 - x0, z1 - z0)
    dx, dz = (x1 - x0) / length, (z1 - z0) / length
    nx, nz = -dz * width / 2, dx * width / 2
    ends = [(x0 - dx * reach, z0 - dz * reach), (x1 + dx * reach, z1 + dz * reach)]
    outline = [(ends[0][0] - nx, ends[0][1] - nz), (ends[1][0] - nx, ends[1][1] - nz),
               (ends[1][0] + nx, ends[1][1] + nz), (ends[0][0] + nx, ends[0][1] + nz)]
    prism(b, outline, y0, y1, mat)


def collapsible_gate(b: Builder, y_front: float, y_back: float, z_foot: float, z_track: float,
                     latch_toward: int, paint: str = GATE_PAINT) -> None:
    """A closed collapsible ("scissor") gate across the opening X -0.497..0.497:
    upright channels, three tiers of crossed lattice bars (front layer rising
    to the right, back layer rising to the left), pinned where they cross and
    where they meet a channel; the top track it hangs from; a brass latch on
    the leading post, on the face toward -Y (latch_toward -1) or +Y (+1)."""
    half = OPEN_HALF - LINING
    post, picket, bays, tiers = 0.04, 0.016, 8, 3
    track_bottom = z_track - 0.039
    xs = [-half + post / 2 + i * (2 * half - post) / bays for i in range(bays + 1)]
    for i, x in enumerate(xs):
        w = post if i in (0, bays) else picket
        inset = 0.0 if i in (0, bays) else 0.0015
        b.box((x - w / 2, y_front + 0.002 + inset, z_foot), (x + w / 2, y_back - 0.002 - inset, track_bottom + 0.002),
              paint)
    b.box((-half, y_front - 0.006, track_bottom), (half, y_back + 0.006, z_track), paint)
    lattice_lo, lattice_hi = z_foot + 0.09, track_bottom - 0.09
    zs = [lattice_lo + k * (lattice_hi - lattice_lo) / tiers for k in range(tiers + 1)]
    pins = set()
    for k in range(tiers):
        for i in range(bays):
            # Front layer: rising to the right. Back layer: rising to the left.
            strap(b, (xs[i], zs[k]), (xs[i + 1], zs[k + 1]), y_front, y_front + 0.004, 0.016, paint)
            strap(b, (xs[i + 1], zs[k]), (xs[i], zs[k + 1]), y_back - 0.004, y_back, 0.016, paint)
            pins.update({(i, k), (i + 1, k + 1), (i + 1, k), (i, k + 1)})
            # The pin where the two bars cross, through the gap between the layers.
            b.cyl(((xs[i] + xs[i + 1]) / 2, (y_front + y_back) / 2, (zs[k] + zs[k + 1]) / 2), 0.005,
                  y_back - y_front + 0.002, "y", paint, 8)
    for i, k in sorted(pins):
        b.cyl((xs[i], (y_front + y_back) / 2, zs[k]), 0.006, y_back - y_front + 0.003, "y", paint, 8)
    # Latch on the leading post (X -), 7 mm proud of it.
    face = y_front + 0.002 if latch_toward < 0 else y_back - 0.002
    y0, y1 = sorted((face, face + 0.007 * latch_toward))
    b.box((xs[0] - 0.015, y0, 0.98), (xs[0] + 0.015, y1, 1.12), BRASS)


# --- Landing pieces ---------------------------------------------------------------

def landing_frame():
    """Steel frame of a landing doorway: an angle architrave round the opening
    on the corridor face (6 cm wide, 8 mm proud), the reveal lined with 3 mm
    plate, and a cast sill plate with the gate's guide groove, 4 mm high,
    reaching 8 mm into the corridor. Visual only (`_Detail`): nothing stands
    more than 8 mm proud of a surface that collides. Bounds: architrave
    (X +-0.56, Y -0.008, Z 2.16), lining (Y 0.2), floor (Z 0)."""
    name = "Lift_Landing_Frame"
    coll = kit.collection("Lift/Landing")
    m = kit.BoxMesh()
    edge = OPEN_HALF + ARCHITRAVE
    for s in (-1, 1):
        xa, xb = sorted((s * OPEN_HALF, s * edge))
        m.add((xa, -PROUD, 0.0), (xb, 0.0, OPEN_H), GATE_PAINT)                          # architrave jamb
        xa, xb = sorted((s * (OPEN_HALF - LINING), s * OPEN_HALF))
        m.add((xa, 0.0, SILL_T), (xb, WALL_T, OPEN_H - LINING), GATE_PAINT)              # reveal lining
    m.add((-edge, -PROUD, OPEN_H), (edge, 0.0, OPEN_H + ARCHITRAVE), GATE_PAINT)         # architrave head
    m.add((-OPEN_HALF, 0.0, OPEN_H - LINING), (OPEN_HALF, WALL_T, OPEN_H), GATE_PAINT)   # head lining
    m.add((-OPEN_HALF, -PROUD, 0.0), (OPEN_HALF, WALL_T, SILL_T), ALLOY)                 # sill plate
    return name, [m.build(f"{name}_Detail", coll)]


def landing_gate():
    """The landing's collapsible gate, closed, in the middle of the wall's
    depth (lattice faces at Y 0.08 and 0.12), hanging from a top track under
    the head lining, its feet 8 mm over the sill; the latch on the corridor
    side. Collides as its bounding box. Bounds: opening inside the lining
    (X +-0.497), top track (Y 0.074..0.126, Z 2.097), feet (Z 0.012)."""
    name = "Lift_Landing_Gate"
    coll = kit.collection("Lift/Landing")
    b = Builder()
    collapsible_gate(b, 0.08, 0.12, SILL_T + 0.008, OPEN_H - LINING, -1)
    objects = [b.build(name, coll)]
    lo, hi = bounds_of(objects)
    return name, objects + [kit.collision_box(f"{name}_Collision_COLONLY", lo, hi, coll)]


def floor_dial():
    """Floor indicator over a landing doorway: a brass backplate, half a disc
    34 cm across on a 3.5 cm foot, an enamel face, a brass bezel and a dusty
    glass. Its numbers are the game's (shaded Label3D, B G 1 2 3 4 round the
    arc) and its needle is a piece of its own (Lift_Floor_Dial_Needle), so
    the game can set where it points. Pivot: the needle's axis, on the wall.
    Overhead (2.3 m): no collision. Bounds: plate (X +-0.17, Z -0.035, Z
    0.17, Y 0 on the wall), bezel (Y -0.02)."""
    name = "Lift_Floor_Dial"
    coll = kit.collection("Lift/Landing")
    arc = [(0.17 * math.cos(math.radians(a)), 0.17 * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    b = Builder()
    prism(b, arc + [(-0.17, -0.035), (0.17, -0.035)], -0.006, 0.0, BRASS)
    face = [(0.15 * math.cos(math.radians(a)), 0.15 * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    prism(b, face, -0.0075, -0.0055, "lamp_enamel_white")
    band(b, 0.149, 0.165, 0.0, 180.0, -0.02, -0.0055, BRASS)
    b.box((-0.166, -0.02, -0.016), (0.166, -0.0055, 0.0005), BRASS)
    glass = Builder()
    pane = [(0.152 * math.cos(math.radians(a)), 0.152 * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    prism(glass, pane, -0.016, -0.014, "glass_dusty")
    return name, [b.build(name, coll), glass.build(f"{name}_Glass", coll)]


def floor_dial_needle():
    """The dial's needle: a black tapered pointer 13 cm long with a short
    tail, on a brass hub. Pivot: its axis; at rest it points up (+Z) and the
    game turns it about Y. Lies between the face and the glass. Bounds: hub
    (X +-0.012, Y -0.013..-0.0075), tip (Z 0.13), tail (Z -0.025)."""
    name = "Lift_Floor_Dial_Needle"
    coll = kit.collection("Lift/Landing")
    b = Builder()
    prism(b, [(-0.004, 0.0), (-0.0015, 0.13), (0.0015, 0.13), (0.004, 0.0), (0.003, -0.025), (-0.003, -0.025)],
          -0.012, -0.0095, "vehicle_black_matte")
    b.cyl((0.0, -0.01025, 0.0), 0.012, 0.0055, "y", BRASS, 16)
    return name, [b.build(name, coll)]


# --- The car ---------------------------------------------------------------------

def car():
    """The car, parked with its gate shut. Painted cream steel; inside, dark
    varnished wood panelling up to a brass rail at 1.05 m, a stainless kick
    plate, a worn vinyl floor behind an alloy sill, a brass handrail on the
    back wall, a brass control panel with white buttons and a red alarm
    button by the gate (right-hand wall), a round ceiling light and a fan
    grille. Outside: the sling that carries it (stiles, safety plank,
    crosshead with the rope hitch), guide shoes on the rails, a toe guard
    under the sill. The car's own collapsible gate (`_Gate`, in old aluminium
    paint) is closed, latch inside. Behind a closed landing gate in a closed shaft: no collision.
    Bounds: guide shoes (X +-0.73), front edge (Y 0), back wall (Y 1.27), toe
    guard (Z -0.5), rope hitch (Z 2.52)."""
    name = "Lift_Car"
    coll = kit.collection("Lift/Car")
    inner = CAR_HALF - CAR_WALL
    body = kit.BoxMesh()
    body.add((-CAR_HALF, 0.0, -0.16), (CAR_HALF, CAR_DEPTH, -0.012), GREASY)              # platform
    body.add((-inner, 0.065, -0.012), (inner, CAR_DEPTH - CAR_WALL, 0.0), "lift_floor_vinyl")
    body.add((-inner, 0.0, -0.012), (inner, 0.065, 0.0), ALLOY)                             # sill
    for s in (-1, 1):
        xa, xb = sorted((s * inner, s * CAR_HALF))
        body.add((xa, 0.0, -0.012), (xb, CAR_DEPTH, CAR_H), CREAM)                         # side wall
        xa, xb = sorted((s * OPEN_HALF, s * inner))
        body.add((xa, 0.0, 0.0), (xb, CAR_WALL, CAR_H), CREAM)                             # front return
        # Panelling, kick plate and rail on the inside of the side wall.
        xa, xb = sorted((s * (inner - 0.008), s * inner))
        body.add((xa, CAR_WALL, 0.09), (xb, CAR_DEPTH - CAR_WALL - 0.008, 1.05), WOOD)
        xa, xb = sorted((s * (inner - 0.006), s * inner))
        body.add((xa, CAR_WALL, 0.0), (xb, CAR_DEPTH - CAR_WALL - 0.006, 0.09), "steel_stainless")
        xa, xb = sorted((s * (inner - 0.012), s * inner))
        body.add((xa, CAR_WALL, 1.05), (xb, CAR_DEPTH - CAR_WALL - 0.012, 1.07), BRASS)
    back = CAR_DEPTH - CAR_WALL
    body.add((-inner, back, -0.012), (inner, CAR_DEPTH, CAR_H), CREAM)                     # back wall
    body.add((-(inner - 0.008), back - 0.008, 0.09), (inner - 0.008, back, 1.05), WOOD)
    body.add((-(inner - 0.006), back - 0.006, 0.0), (inner - 0.006, back, 0.09), "steel_stainless")
    body.add((-(inner - 0.012), back - 0.012, 1.05), (inner - 0.012, back, 1.07), BRASS)
    body.add((-OPEN_HALF, 0.0, 2.1), (OPEN_HALF, CAR_WALL, CAR_H), CREAM)                  # header
    body.add((-CAR_HALF, 0.0, CAR_H), (CAR_HALF, CAR_DEPTH, CAR_H + 0.04), CREAM)          # ceiling/roof
    body.add((-OPEN_HALF, 0.0, -0.5), (OPEN_HALF, 0.004, -0.16), GREASY)                   # toe guard
    # Sling: two stiles, the safety plank under the platform, the crosshead
    # over the roof with the hitch the ropes come down to.
    sy0, sy1 = 0.595, 0.675
    for s in (-1, 1):
        xa, xb = sorted((s * 0.655, s * 0.685))
        body.add((xa, sy0, -0.30), (xb, sy1, 2.48), GREASY)
        for z0 in (-0.28, 2.32):                                                           # guide shoe cheeks
            xa, xb = sorted((s * 0.672, s * 0.73))
            body.add((xa, 0.605, z0), (xb, 0.62, z0 + 0.12), GREASY)
            body.add((xa, 0.65, z0), (xb, 0.665, z0 + 0.12), GREASY)
    body.add((-0.655, sy0, -0.30), (0.655, sy1, -0.16), GREASY)                            # safety plank
    body.add((-0.655, sy0, 2.36), (0.655, sy1, 2.48), GREASY)                              # crosshead
    body.add((-0.08, 0.60, 2.48), (0.08, 0.67, 2.52), GREASY)                              # rope hitch

    fit = Builder()
    rail_y, rail_z = back - 0.05, 0.92
    fit.tube([(-0.45, rail_y, rail_z), (0.45, rail_y, rail_z)], 0.016, BRASS, 12)        # handrail
    for x in (-0.35, 0.35):
        fit.tube([(x, rail_y + 0.01, rail_z), (x, back - 0.006, rail_z)], 0.008, BRASS, 8)
    # Control panel: its back 1.5 mm short of the wall (not in the plane of the
    # panelling's back, which would z-fight).
    fit.box((inner - 0.02, 0.10, 0.95), (inner - 0.0015, 0.26, 1.55), BRASS)
    for row, z in enumerate((1.42, 1.34, 1.26)):
        for y in (0.145, 0.215):
            fit.cyl((inner - 0.0225, y, z), 0.013, 0.008, "x", "lamp_enamel_white", 16)
    fit.cyl((inner - 0.0225, 0.18, 1.12), 0.016, 0.008, "x", "lamp_tail_red", 16)          # alarm
    fit.lathe((0.0, 0.62, 0.0), [(0.0, CAR_H + 0.0005), (0.11, CAR_H + 0.0005), (0.105, CAR_H - 0.03),
                                 (0.08, CAR_H - 0.05), (0.0, CAR_H - 0.055)], "lamp_off_glass", 24)
    fit.lathe((0.0, 1.0, 0.0), [(0.0, CAR_H + 0.0005), (0.09, CAR_H + 0.0005), (0.09, CAR_H - 0.008),
                                (0.0, CAR_H - 0.008)], "vehicle_black_matte", 24)        # fan grille
    gate = Builder()
    collapsible_gate(gate, 0.04, 0.08, 0.01, OPEN_H - 0.002, 1, CAR_GATE_PAINT)
    return name, [body.build(name, coll), fit.build(f"{name}_Fittings", coll), gate.build(f"{name}_Gate", coll)]


# --- The shaft ---------------------------------------------------------------------

def guide_rail():
    """A T-section guide rail the full height of the shaft, pit floor to the
    shaft's top (19 m): 89 mm flange, 60 mm blade, on rusty brackets every
    2.5 m. Pivot: the foot of the rail, on the wall face its brackets are
    bolted to; the blade points toward -Y (into the shaft). Bounds: brackets
    (X +-0.06, Y 0), blade tip (Y -0.10), Z 0..19."""
    name = "Lift_Rail"
    coll = kit.collection("Lift/Shaft")
    m = kit.BoxMesh()
    m.add((-0.0445, -0.04, 0.0), (0.0445, -0.03, 19.0), GREASY)                           # flange
    m.add((-0.008, -0.10, 0.0), (0.008, -0.04, 19.0), GREASY)                             # blade
    for i in range(8):
        z = 1.0 + 2.5 * i
        m.add((-0.06, -0.03, z - 0.1), (0.06, 0.0, z + 0.1), "iron_painted_rusty")
    return name, [m.build(name, coll)]


def counterweight():
    """The counterweight: a steel frame 64 cm wide and 16 cm deep holding
    twenty rusty cast-iron fillers, the rope hitch on top. Pivot: the middle of
    its front face, at its foot. Bounds: frame (X +-0.32, Y 0..0.16, Z 0),
    hitch (Z 2.35)."""
    name = "Lift_Counterweight"
    coll = kit.collection("Lift/Shaft")
    m = kit.BoxMesh()
    for s in (-1, 1):
        xa, xb = sorted((s * 0.28, s * 0.32))
        m.add((xa, 0.0, 0.0), (xb, 0.16, 2.2), GREASY)
    m.add((-0.28, 0.0, 0.0), (0.28, 0.16, 0.12), GREASY)
    m.add((-0.28, 0.0, 2.08), (0.28, 0.16, 2.2), GREASY)
    for i in range(20):
        z0 = 0.122 + i * 0.098
        m.add((-0.278, 0.015, z0), (0.278, 0.145, z0 + 0.096), "iron_painted_rusty")
    m.add((-0.06, 0.04, 2.2), (0.06, 0.12, 2.35), GREASY)
    return name, [m.build(name, coll)]


def ropes():
    """Four steel hoist ropes, 10 mm, side by side 3 cm apart, one metre long:
    the game stretches it (scale Y) from a hitch to the top of the shaft.
    Pivot: the middle of the group, at the foot. Bounds: X +-0.05, Y +-0.005,
    Z 0..1."""
    name = "Lift_Ropes"
    coll = kit.collection("Lift/Shaft")
    b = Builder()
    for x in (-0.045, -0.015, 0.015, 0.045):
        b.cyl((x, 0.0, 0.5), 0.005, 1.0, "z", GREASY, 8)
    return name, [b.build(name, coll)]


def buffer():
    """A spring buffer in the pit: a coil of 22 mm wire, 17 cm across, between
    a base plate and a top plate with a rubber pad. Pivot: the middle of the
    base, on the pit floor. Bounds: base plate (X, Y +-0.12, Z 0), pad (Z 0.4)."""
    name = "Lift_Buffer"
    coll = kit.collection("Lift/Shaft")
    b = Builder()
    b.box((-0.12, -0.12, 0.0), (0.12, 0.12, 0.02), GREASY)
    turns, steps = 6, 96
    b.tube([(0.075 * math.cos(2 * math.pi * turns * t / steps), 0.075 * math.sin(2 * math.pi * turns * t / steps),
             0.026 + 0.338 * t / steps) for t in range(steps + 1)], 0.011, "vehicle_paint_yellow", 8)
    b.cyl((0.0, 0.0, 0.37), 0.09, 0.02, "z", GREASY, 24)
    b.cyl((0.0, 0.0, 0.39), 0.06, 0.02, "z", "vehicle_black_matte", 24)
    return name, [b.build(name, coll)]


PIECES = [landing_frame, landing_gate, floor_dial, floor_dial_needle, car, guide_rail, counterweight, ropes, buffer]


def main() -> None:
    kit.reset_scene()
    pieces = [make() for make in PIECES]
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
