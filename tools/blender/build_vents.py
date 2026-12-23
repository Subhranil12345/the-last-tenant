"""The ventilation duct's covers (owner, 23 Dec 2026: "we can introduce some
vents to the game which helps the player to access some parts of the game").
Pressed steel, painted once, screwed to the wall when the building was new.

    blender --background --factory-startup --python tools/blender/build_vents.py

Writes assets/models/vents/*.glb and art_source/blender/vents/vents.blend.
Blender axes: front -Y (Godot +Z). Pieces (props/vent/vent.gd puts them up):
  Vent_Grille   over an opening 0.80 x 0.72 m he can crawl through. Its pivot
                is the middle of the opening's bottom edge, on the wall's face;
                the frame laps 5 cm over the wall, the louvres stand in the opening.
  Vent_Louvre   over an opening 0.60 x 0.42 m he can only look through; the same pivot.
  Vent_Hatch    a steel grating over a 0.80 x 0.80 m hole in a floor, lying on
                it, 3 cm over its edge; its pivot is the middle of its hinge side.
Sizes are written into tests/specs/vents.json from this design, not measured.
"""
import math
import pathlib
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder, boxed  # noqa: E402
from build_stair_breaker import report, screw, sheet  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "vents"
BLEND = kit.ROOT / "art_source" / "blender" / "vents" / "vents.blend"

PAINT, STEEL = "iron_painted_rusty", "steel_stainless"
LAP = 0.05            # the frame over the wall
FACE = 0.020          # the frame's thickness, out from the wall


def slat(b: Builder, half: float, z: float, deep: float, lean: float) -> None:
    """One louvre across the opening at height z, `deep` wide, leaning `lean`
    (radians from level): its outer edge the lower one."""
    before = set(b.bm.verts)
    sheet(b, (-half, -deep / 2, -0.0008), (half, deep / 2, 0.0008), PAINT, 0.0003)
    for v in b.bm.verts:
        if v not in before:
            y, up = v.co.y, v.co.z
            v.co = Vector((v.co.x, y * math.cos(lean) - up * math.sin(lean), z + y * math.sin(lean) + up * math.cos(lean)))


def cover(b: Builder, width: float, height: float, slats: int, deep: float, lean: float) -> None:
    half = width / 2
    # The frame: two stiles the full height, two rails between them.
    for side in (-1, 1):
        x0, x1 = sorted((side * (half - 0.006), side * (half + LAP)))
        sheet(b, (x0, -FACE, -LAP), (x1, -0.0005, height + LAP), PAINT, 0.0035, 3)
    for z0, z1 in ((-LAP, 0.006), (height - 0.006, height + LAP)):
        sheet(b, (-half + 0.0055, -FACE + 0.0012, z0), (half - 0.0055, -0.0005, z1), PAINT, 0.003, 3)
    step = height / slats
    for i in range(slats):
        slat(b, half - 0.004, step * (i + 0.5), deep, lean)
    # A flat bar down the middle ties the louvres.
    sheet(b, (-0.009, -0.0165, 0.004), (0.009, -0.0140, height - 0.004), PAINT, 0.0006)
    for i, (sx, z) in enumerate(((-1, -LAP / 2), (1, -LAP / 2), (-1, height + LAP / 2), (1, height + LAP / 2))):
        screw(b, sx * (half + LAP / 2), z, FACE, 0.0062, STEEL, 0.4 + i * 1.3)


def hatch(b: Builder) -> None:
    """A bar grating in an angle frame, lying on the floor (z 0), its hinge side at y 0."""
    size, thick = 0.86, 0.014
    for x0, x1 in ((-size / 2, -size / 2 + 0.035), (size / 2 - 0.035, size / 2)):
        sheet(b, (x0, -size, 0.0004), (x1, 0.0, thick), PAINT, 0.002)
    for y0, y1 in ((-size, -size + 0.035), (-0.035, 0.0)):
        sheet(b, (-size / 2 + 0.0345, y0, 0.0008), (size / 2 - 0.0345, y1, thick - 0.0006), PAINT, 0.002)
    for i in range(1, 15):                                                       # the bearing bars
        x = -size / 2 + 0.0175 + i * (size - 0.035) / 15
        sheet(b, (x - 0.0035, -size + 0.034, 0.0012), (x + 0.0035, -0.034, thick - 0.0012), PAINT, 0.0008)
    for i in range(1, 6):                                                        # the cross rods
        y = -size + i * size / 6
        b.cyl((0.0, y, 0.0072), 0.0032, size - 0.069, "x", PAINT, 8)


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("Vents")
    for name, make, at in (("Vent_Grille", lambda b: cover(b, 0.80, 0.72, 13, 0.040, math.radians(38)), (0, 0, 0)),
                           ("Vent_Louvre", lambda b: cover(b, 0.60, 0.42, 6, 0.030, math.radians(24)), (1.2, 0, 0)),
                           ("Vent_Hatch", hatch, (2.4, 0, 0))):
        b = Builder()
        make(b)
        objs = boxed(name, [b.build(name, coll)], coll)
        kit.export_glb(objs, OUT / f"{name}.glb")
        report(objs)
        for o in objs:
            o.location = at                                                      # side by side in the .blend
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("VENTS DONE")


if __name__ == "__main__":
    main()
