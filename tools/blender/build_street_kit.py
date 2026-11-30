"""Builds the street kit, batch 1 (ground) and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_street_kit.py

Outputs:
  assets/models/street/<Piece>.glb                 game assets
  art_source/blender/street/street_kit.blend       editable source

Dimensions follow the Scene 0 greybox (source of truth, tools/greybox/gen_street.py):
  datum Z 0 = pavement top (level with the building yard); road top -0.15
  (a 15 cm kerb); slabs go down to -0.35
  main road 7 m wide, lanes / back road 4 m; pavements 2 m (main road) / 1 m
Pivot: front-left corner at the datum. Pieces extend +X (along the street)
and +Y (behind = Godot -Z); a pavement's kerb is its FRONT edge (Y = 0), the
road lies in front of it (Godot +Z).

Indian street details: interlocking "paver block" footpaths, kerb stones
painted in alternating 1 m black / yellow bands, concrete drain-cover slabs
as footpath, cast-iron manhole covers.

Collision: everything walkable is `_COL` (exact, from the visible mesh). The
controller can't step up a 15 cm kerb, so each kerb gets an invisible wedge
ramp (`_Proxy_COLONLY`, 0.3 m out over the road, like the stair ramps).
Manhole covers stand 5 mm proud of the road with no collision of their own
(`_Detail` -> visual_only, an explicit audited exception).
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy  # noqa: E402
import kit_lib as kit  # noqa: E402

ROAD_TOP = -0.15
BASE = -0.35
PAVE_TOP = 0.0
KERB_W = 0.15          # kerb stone width
KERB_RAMP = 0.3        # how far the invisible ramp reaches out over the road
MANHOLE_R = 0.3
DETAIL_H = 0.005       # manhole cover stands this proud of the road
DRAIN_SLAB = 0.5       # drain-cover slab width along the street
DRAIN_GAP = 0.02       # joint between slabs
DRAIN_GAP_DEPTH = 0.03

OUT = kit.ROOT / "assets" / "models" / "street"
BLEND = kit.ROOT / "art_source" / "blender" / "street" / "street_kit.blend"


def kerb_paint(metre: int) -> str:
    """Alternating 1 m bands, yellow first from the pivot corner."""
    return "kerb_paint_yellow" if metre % 2 == 0 else "kerb_paint_black"


def road(length: float, width: float, manhole: bool = False):
    name = f"Road_{length:g}x{width:g}m" + ("_Manhole" if manhole else "")
    coll = kit.collection("Street/Road")
    objects = [kit.BoxMesh().add((0, 0, BASE), (length, width, ROAD_TOP), "road_asphalt").build(f"{name}_COL", coll)]
    if manhole:
        objects.append(kit.cylinder(f"{name}_Detail", (length / 2, width / 2), MANHOLE_R, ROAD_TOP,
                                    ROAD_TOP + DETAIL_H, "iron_painted_rusty", coll))
    return name, objects


def pavement(length: int, depth: int, corner: bool = False, drain: bool = False):
    """Footpath tile with a painted kerb along the front (and the left side
    for an outer corner). `drain`: concrete drain-cover slabs instead of pavers."""
    kind = "Corner_" if corner else "Drain_" if drain else ""
    name = f"Pavement_{kind}{length}x{depth}m"
    coll = kit.collection("Street/Pavement")
    box = kit.BoxMesh()
    side = KERB_W if corner else 0.0
    for i in range(length):                                    # front kerb, 1 m painted bands
        box.add((i, 0, BASE), (i + 1, KERB_W, PAVE_TOP), kerb_paint(i))
    if corner:                                                 # left kerb, continuing the bands
        for j in range(depth):
            box.add((0, max(j, KERB_W), BASE), (KERB_W, j + 1, PAVE_TOP), kerb_paint(j))
    if drain:
        _drain_slabs(box, side, length, depth)
    else:
        for i in range(length):                                # pavers, per metre so faces match the kerb
            box.add((max(i, side), KERB_W, BASE), (i + 1, depth, PAVE_TOP), "pavement_pavers")
    objects = [box.build(f"{name}_COL", coll)]

    rt = ROAD_TOP
    objects.append(kit.proxy_hull(f"{name}_KerbFront_Proxy_COLONLY", [
        (0, 0, PAVE_TOP), (length, 0, PAVE_TOP), (0, -KERB_RAMP, rt), (length, -KERB_RAMP, rt),
        (0, 0, rt), (length, 0, rt)], coll))
    if corner:
        objects.append(kit.proxy_hull(f"{name}_KerbSide_Proxy_COLONLY", [
            (0, 0, PAVE_TOP), (0, depth, PAVE_TOP), (-KERB_RAMP, 0, rt), (-KERB_RAMP, depth, rt),
            (0, 0, rt), (0, depth, rt)], coll))
        objects.append(kit.proxy_hull(f"{name}_KerbCorner_Proxy_COLONLY", [
            (0, 0, PAVE_TOP), (-KERB_RAMP, 0, rt), (0, -KERB_RAMP, rt), (-KERB_RAMP, -KERB_RAMP, rt),
            (0, 0, rt)], coll))
    return name, objects


def _drain_slabs(box: kit.BoxMesh, x_start: float, length: int, depth: int) -> None:
    """Slabs across the drain, DRAIN_SLAB wide, with 2 cm joints (3 cm deep);
    half a joint at each end so tiled pieces form full joints."""
    half = DRAIN_GAP / 2
    count = round(length / DRAIN_SLAB)
    for k in range(count):
        a, b = k * DRAIN_SLAB, (k + 1) * DRAIN_SLAB
        box.add((max(a + half, x_start), KERB_W, BASE), (b - half, depth, PAVE_TOP), "concrete_rough")
        box.add((a, KERB_W, BASE), (a + half, depth, -DRAIN_GAP_DEPTH), "concrete_rough")       # joint floor
        box.add((b - half, KERB_W, BASE), (b, depth, -DRAIN_GAP_DEPTH), "concrete_rough")


def main() -> None:
    kit.reset_scene()
    pieces = [
        road(4, 7), road(4, 4), road(4, 7, manhole=True), road(4, 4, manhole=True),
        pavement(2, 2), pavement(1, 2), pavement(2, 1), pavement(1, 1),
        pavement(2, 2, corner=True), pavement(1, 1, corner=True),
        pavement(2, 2, drain=True), pavement(2, 1, drain=True),
    ]
    x = 0.0
    for name, objects in pieces:
        kit.export_glb(objects, OUT / f"{name}.glb")
        print(f"  exported {name}.glb  ({len(objects)} object(s))")
        width = max(max(v.co.x for v in o.data.vertices) for o in objects)
        kit.offset(objects, x)
        x += width + 1.0

    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("KIT DONE", len(pieces), "pieces")


if __name__ == "__main__":
    main()
