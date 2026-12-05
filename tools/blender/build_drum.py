"""The basement's garbage drums (owner, 5 Dec 2026: "When I go down in the
basement near the generator room there should be a drum for garbage where i
should be able to hide and another tripped over and fallen"). An open-head
steel drum, the kind an Indian building's sweeper keeps the rubbish in: rolled
steel painted a faded blue over rust, two rolling hoops, a rolled rim, a loose
lid with a strap handle. Rust inside. Wide and deep enough for a man to crouch
in (0.6 m across, 0.92 m to the rim), with the lid pulled down over him and a
crack left open at the front to see out through.

    blender --background --factory-startup --python tools/blender/build_drum.py

Writes assets/models/drum/*.glb and art_source/blender/drum/drum.blend.
Blender axes: front -Y (Godot +Z), pivot on the floor in the middle. Pieces:
  Drum_Steel           the drum standing, open at the top
    Drum_Steel                       its shell (painted outside, rust inside)
    Drum_Steel_Collision_COLONLY     its convex hull
    HideSocket                       its floor inside, in the middle
    EyeSocket                        a crouching man's eyes: just over the rim,
                                     0.2 m toward the front, where the crack under
                                     the lid is (props/drum/garbage_drum.gd)
  Drum_Steel_Lid       the lid, on its own so it can be lifted
    Drum_Steel_Lid_Detail            visual only (it lies on the drum's rim,
                                     inside its collider but for the 1.4 cm lip)
    pivot: the middle of the underside of its plate, which rests on the rim
    (RIM_TOP up from the drum's pivot)
  Drum_Steel_Fallen    the same drum knocked over: lying on its hoops, its
                       open end toward +X (Godot +X), no lid
    Drum_Steel_Fallen                its shell
    Drum_Steel_Fallen_Collision_COLONLY  its convex hull
Sizes are written into tests/specs/drum.json from this design, not measured.
"""
import math
import pathlib
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder, hulled  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "drum"
BLEND = kit.ROOT / "art_source" / "blender" / "drum" / "drum.blend"

R = 0.30              # the shell's outside radius
H = 0.92              # the shell's height (its rim's top edge)
WALL = 0.004          # drawn thicker than the 1.2 mm sheet so it reads
FLOOR = 0.016         # the floor inside, over the bottom chime
UNDER = 0.004         # the shell's underside (it stands on its bottom chime)
BEAD = 0.007          # the rolled rim: a ring this thick round the top edge
CHIME = 0.008         # the bottom chime: a ring round the foot, touching the floor
HOOP = 0.010          # the rolling hoops, 1 cm proud
HOOPS = (0.31, 0.61)  # their heights
RIM_TOP = H + BEAD    # 0.927: where the lid's plate rests
LID_R = R + 0.014     # the lid's skirt, outside the rim's bead
LID_SKIRT = 0.03      # how far its skirt reaches down past the rim
LID_DOME = 0.012      # its plate rises this much in the middle
HANDLE_UP = 0.045     # the strap handle's top over the plate's edge
EYE = (0.0, -0.20, 0.945)   # Blender: 0.2 m to the front, 1.8 cm over the rim
SEG = 32              # round things: vertices at +-X and +-Y, so the bounds are the radii
PAINT, RUST, STEEL = "drum_steel_paint", "iron_painted_rusty", "engine_alloy"


def shell(b: Builder) -> None:
    """The drum: one closed lathe (outside, rim, inside, floor), so every face
    points the right way; its inside faces are then given the rust."""
    before = set(b.bm.faces)
    b.lathe((0, 0, 0), [(0.0, UNDER), (R, UNDER), (R, H), (R - WALL, H), (R - WALL, FLOOR), (0.0, FLOOR)],
            PAINT, segments=SEG)
    cut = (R - WALL / 2) * math.cos(math.pi / SEG)     # between the inside and the outside faces' centres
    inside = [f for f in b.bm.faces if f not in before
              and UNDER + 0.002 < f.calc_center_median().z < H - 0.001
              and Vector(f.calc_center_median().xy).length < cut]
    b._tag(inside, RUST)
    b.torus((0, 0, H), R - WALL / 2, BEAD, "z", PAINT, seg=SEG, ring=8)              # the rolled rim
    b.torus((0, 0, CHIME), R - 0.003, CHIME, "z", PAINT, seg=SEG, ring=8)            # the bottom chime (its top ring clear of the floor's edge)
    for z in HOOPS:
        b.torus((0, 0, z), R, HOOP, "z", PAINT, seg=SEG, ring=8)                     # rolling hoops


def lid(b: Builder) -> None:
    """The lid: a domed plate with a skirt that goes down outside the rim's
    bead, and a strap handle across the top."""
    top = 0.003
    b.lathe((0, 0, 0), [(0.0, LID_DOME + top), (LID_R - 0.02, top + 0.002), (LID_R, top), (LID_R, -LID_SKIRT),
                        (LID_R - 0.003, -LID_SKIRT), (LID_R - 0.003, 0.0), (0.0, LID_DOME)], PAINT, segments=SEG)
    reach = 0.09
    b.tube([(-reach, 0.0, 0.004 + LID_DOME * (1 - (reach / LID_R) ** 2)), (-reach * 0.8, 0.0, HANDLE_UP * 0.85),
            (0.0, 0.0, HANDLE_UP), (reach * 0.8, 0.0, HANDLE_UP * 0.85),
            (reach, 0.0, 0.004 + LID_DOME * (1 - (reach / LID_R) ** 2))], 0.005, STEEL, 8,
           up=(0, 1, 0), section=(2.6, 0.8))


def socket(name: str, at, coll) -> bpy.types.Object:
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    coll.objects.link(obj)
    return obj


def report(objs) -> None:
    for o in objs:
        if o.type != "MESH":
            continue
        o.data.calc_loop_triangles()
        lo = Vector(map(min, *[v.co for v in o.data.vertices]))
        hi = Vector(map(max, *[v.co for v in o.data.vertices]))
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, {[s.material.name for s in o.material_slots if s.material]}, "
              f"bounds {tuple(round(c, 4) for c in lo)} .. {tuple(round(c, 4) for c in hi)}")


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("Drum")

    b = Builder()
    shell(b)
    body = b.build("Drum_Steel", coll)
    standing = hulled("Drum_Steel", [body], coll)
    standing += [socket("HideSocket", (0.0, 0.0, FLOOR), coll), socket("EyeSocket", EYE, coll)]
    kit.export_glb(standing, OUT / "Drum_Steel.glb")
    report(standing)

    b = Builder()
    lid(b)
    cover = b.build("Drum_Steel_Lid_Detail", coll)
    kit.export_glb([cover], OUT / "Drum_Steel_Lid.glb")
    report([cover])
    cover.location = (0.0, 0.0, RIM_TOP)                     # shown on its drum in the .blend

    # Knocked over: turned onto its side (its open end to +X), lifted onto its
    # hoops, its length centred on the pivot.
    b = Builder()
    shell(b)
    fallen = b.build("Drum_Steel_Fallen", coll)
    length = H + BEAD
    fallen.data.transform(Matrix.Translation((-length / 2, 0.0, R + HOOP)) @ Matrix.Rotation(math.radians(90.0), 4, "Y"))
    lying = hulled("Drum_Steel_Fallen", [fallen], coll)
    kit.export_glb(lying, OUT / "Drum_Steel_Fallen.glb")
    report(lying)
    for o in lying:
        o.location.x += 1.2                                   # beside the standing one in the .blend

    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("DRUM DONE")


if __name__ == "__main__":
    main()
