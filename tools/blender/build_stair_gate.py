"""The folding gate across the foot of a stair (owner, 23 Dec 2026: "the user
can straight away run to the 4th floor and find 407 locked ... we would rather
block the way up past 2nd floor").

    blender --background --factory-startup --python tools/blender/build_stair_gate.py

Writes assets/models/stair_gate/*.glb and art_source/blender/stair_gate/stair_gate.blend.
Blender axes: front -Y (Godot +Z). The parts, which props/stair_gate/stair_gate.gd
puts together and folds (its numbers are these: change both):
  Stair_Gate_Post     a steel channel from floor to ceiling, one at either wall
  Stair_Gate_Head     between them, against the ceiling: the track the lattice
                      hangs from. Nothing else stays over the stairs when it is
                      open: S5's peek is seen through here. Pivot: its left end, on the floor.
  Stair_Gate_Picket   an upright of the lattice
  Stair_Gate_Lead     the leading upright, with its handle and hasp
  Stair_Gate_Strap    a crossing bar, rivets and all. Pivot: its lower rivet; it runs up.
  Stair_Gate_Padlock  hangs by its shackle. Pivot: the inside of the shackle's top.
Sizes are written into tests/specs/stair_gate.json from this design, not measured.
"""
import math
import pathlib
import sys

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder, boxed  # noqa: E402
from build_stair_breaker import report, screw, sheet  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "stair_gate"
BLEND = kit.ROOT / "art_source" / "blender" / "stair_gate" / "stair_gate.blend"

PAINT, STEEL, BRASS = "iron_painted_rusty", "steel_stainless", "brass_worn"
CEILING = 2.7995                 # the slab over the landing, less half a millimetre
POST = 0.044                     # a post's width
SPAN = 1.356                     # between the posts
TRACK = (2.745, CEILING)         # the track's bottom and top
FOOT, LATTICE_TOP = 0.015, 2.755 # the uprights, up into the track
TIER = 0.635                     # height of a crossing, shut (four of them)
SHUT_PITCH = 0.1355              # between uprights, shut
STRAP = math.hypot(SHUT_PITCH, TIER)


def post(b: Builder) -> None:
    """A channel, its open side to the lattice; screwed to the wall behind it."""
    h = POST / 2
    sheet(b, (-h, -0.025, 0.0005), (h, -0.020, CEILING), PAINT, 0.0015)
    sheet(b, (-h, 0.020, 0.0005), (h, 0.025, CEILING), PAINT, 0.0015)
    sheet(b, (-h + 0.0006, -0.0202, 0.0008), (-h + 0.0056, 0.0202, CEILING - 0.0004), PAINT, 0.0008)
    for i, z in enumerate((0.22, 0.95, 1.7, 2.45)):
        screw(b, 0.004, z, 0.025, 0.006, STEEL, 0.5 + 1.1 * i)


def head(b: Builder) -> None:
    lo, hi = TRACK
    sheet(b, (0.0004, -0.026, lo), (SPAN - 0.0004, -0.021, hi), PAINT, 0.0015)
    sheet(b, (0.0004, 0.021, lo), (SPAN - 0.0004, 0.026, hi), PAINT, 0.0015)
    sheet(b, (0.0008, -0.0212, hi - 0.006), (SPAN - 0.0008, 0.0212, hi - 0.0006), PAINT, 0.001)


def picket(b: Builder) -> None:
    sheet(b, (-0.007, -0.009, FOOT), (0.007, 0.009, LATTICE_TOP), PAINT, 0.0018, 1)


def lead(b: Builder) -> None:
    sheet(b, (-0.018, -0.0155, FOOT), (0.018, 0.0155, LATTICE_TOP), PAINT, 0.0025)
    # A bent flat-bar handle, and under it the hasp the padlock goes through.
    for z in (1.17, 1.31):
        b.cyl((-0.004, -0.029, z), 0.005, 0.028, "y", PAINT, 10)
    sheet(b, (-0.011, -0.0475, 1.15), (0.003, -0.0425, 1.33), PAINT, 0.0018)
    sheet(b, (-0.012, -0.0185, 0.985), (0.0175, -0.0150, 1.055), STEEL, 0.001)
    sheet(b, (-0.002, -0.0420, 1.006), (0.002, -0.0180, 1.034), STEEL, 0.0008)


def strap(b: Builder) -> None:
    """2 mm of flat bar, a rivet at either end and one where the bars cross."""
    sheet(b, (-0.008, -0.0012, -0.012), (0.008, 0.0012, STRAP + 0.012), PAINT, 0.0006, 1)
    for z in (0.0, STRAP / 2, STRAP):
        b.cyl((0.0, -0.0018, z), 0.0048, 0.0016, "y", PAINT, 8)


def padlock(b: Builder) -> None:
    sheet(b, (-0.022, -0.0095, -0.074), (0.022, 0.0095, -0.030), BRASS, 0.003, 3)
    r, x = 0.0032, 0.0135
    for side in (-1, 1):
        b.cyl((side * x, 0.0, -0.0225), r, 0.019, "z", STEEL, 10)
    n = 8
    for i in range(n):                                             # the bow, in short lengths
        a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
        p0 = (math.cos(a0) * x, -0.0135 + math.sin(a0) * x)
        p1 = (math.cos(a1) * x, -0.0135 + math.sin(a1) * x)
        mid = ((p0[0] + p1[0]) / 2, 0.0, (p0[1] + p1[1]) / 2)
        before = set(b.bm.verts)
        b.cyl((0.0, 0.0, 0.0), r, math.hypot(p1[0] - p0[0], p1[1] - p0[1]) + 0.0015, "z", STEEL, 10)
        turn = math.atan2(p1[0] - p0[0], p1[1] - p0[1])
        for v in b.bm.verts:
            if v not in before:
                vx, vz = v.co.x, v.co.z
                v.co.x = mid[0] + vx * math.cos(turn) + vz * math.sin(turn)
                v.co.z = mid[2] - vx * math.sin(turn) + vz * math.cos(turn)
    b.cyl((0.0, -0.0100, -0.056), 0.0042, 0.0012, "y", STEEL, 12)      # the keyway's plug


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("StairGate")
    for name, make, solid, at in (
            ("Stair_Gate_Post", post, True, (0, 0, 0)), ("Stair_Gate_Head", head, True, (0.1, 0, 0)),
            ("Stair_Gate_Picket", picket, False, (1.7, 0, 0)), ("Stair_Gate_Lead", lead, False, (1.85, 0, 0)),
            ("Stair_Gate_Strap", strap, False, (2.0, 0, 0.1)), ("Stair_Gate_Padlock", padlock, False, (2.15, 0, 1.0))):
        b = Builder()
        make(b)
        obj = b.build(name if solid else f"{name}_Detail", coll)
        objs = boxed(name, [obj], coll) if solid else [obj]
        kit.export_glb(objs, OUT / f"{name}.glb")
        report(objs)
        for o in objs:
            o.location = at                                         # side by side in the .blend
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("STAIR GATE DONE")


if __name__ == "__main__":
    main()
