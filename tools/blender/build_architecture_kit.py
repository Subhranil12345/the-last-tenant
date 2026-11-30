"""Builds the modular architecture kit (batch 1) and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_architecture_kit.py

Outputs:
  assets/models/architecture/<Piece>.glb            game assets
  art_source/blender/architecture/architecture_kit.blend   editable source

Dimensions follow the greybox (source of truth):
  storey 3.0 m floor-to-floor; slab 0.2 m, so clear height under a slab is 2.8 m
  wall thickness 0.2 m; walls run the full 3.0 m storey (top 0.2 m hides in the slab)
  door opening 1.0 x 2.1 m (wooden frame inside: clear 0.88 x 2.04 m)
  window opening 1.2 x 1.2 m, sill at 0.9 m
Wall finish (old Indian residential, see art_source/reference/):
  0-0.1 tile skirting | 0.1-1.2 teal distemper dado | 1.2-1.25 dark band | painted plaster
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy  # noqa: E402
import kit_lib as kit  # noqa: E402
from kit_lib import NY, NZ, PY, PZ  # noqa: E402

STOREY = 3.0
WALL_T = 0.2
SLAB_T = 0.2
DOOR_W, DOOR_H = 1.0, 2.1
FRAME = 0.06            # wooden door/window frame width
WINDOW_W, WINDOW_H, SILL = 1.2, 1.2, 0.9

# Vertical finish bands: (bottom, top, material)
BANDS = [
    (0.0, 0.1, "floor_tiles_beige"),
    (0.1, 1.2, "plaster_dado_teal"),
    (1.2, 1.25, "wood_dark_varnished"),
    (1.25, STOREY, "plaster_painted"),
]

OUT = kit.ROOT / "assets" / "models" / "architecture"
BLEND = kit.ROOT / "art_source" / "blender" / "architecture" / "architecture_kit.blend"


def banded(box: kit.BoxMesh, x0: float, x1: float, z0: float = 0.0, z1: float = STOREY,
           y0: float = 0.0, y1: float = WALL_T) -> kit.BoxMesh:
    """Adds a wall section from height z0 to z1, split into the finish bands."""
    for b0, b1, mat in BANDS:
        lo, hi = max(b0, z0), min(b1, z1)
        if hi > lo + 1e-6:
            box.add((x0, y0, lo), (x1, y1, hi), mat)
    return box


def wall(width: float):
    name = f"Wall_{width:g}m"
    coll = kit.collection("Architecture/Walls")
    obj = banded(kit.BoxMesh(), 0.0, width).build(f"{name}_COL", coll)
    return name, [obj]


def doorway():
    name = "Wall_Doorway_1m"
    coll = kit.collection("Architecture/Doors")
    box = banded(kit.BoxMesh(), 0.0, DOOR_W, z0=DOOR_H)          # lintel
    wood = "wood_dark_varnished"
    box.add((0.0, 0.0, 0.0), (FRAME, WALL_T, DOOR_H), wood)            # left jamb
    box.add((DOOR_W - FRAME, 0.0, 0.0), (DOOR_W, WALL_T, DOOR_H), wood)  # right jamb
    box.add((FRAME, 0.0, DOOR_H - FRAME), (DOOR_W - FRAME, WALL_T, DOOR_H), wood)  # head
    return name, [box.build(f"{name}_COL", coll)]


def window():
    name = "Wall_Window_2m"
    coll = kit.collection("Architecture/Windows")
    width = 2.0
    left, right = (width - WINDOW_W) / 2, (width + WINDOW_W) / 2
    head = SILL + WINDOW_H
    box = kit.BoxMesh()
    banded(box, 0.0, width, z1=SILL)                    # below the sill
    banded(box, 0.0, left, z0=SILL, z1=head)            # left of opening
    banded(box, right, width, z0=SILL, z1=head)         # right of opening
    banded(box, 0.0, width, z0=head)                    # above the opening

    wood, iron = "wood_dark_varnished", "iron_painted_rusty"
    fy0, fy1 = 0.07, 0.13                               # frame sits mid-wall
    box.add((left, fy0, SILL), (left + FRAME, fy1, head), wood)
    box.add((right - FRAME, fy0, SILL), (right, fy1, head), wood)
    box.add((left + FRAME, fy0, SILL), (right - FRAME, fy1, SILL + FRAME), wood)
    box.add((left + FRAME, fy0, head - FRAME), (right - FRAME, fy1, head), wood)
    visual = [box.build(name, coll)]

    # Glass pane, separate object so it can be transparent / broken later.
    visual.append(kit.BoxMesh().add((left + FRAME, 0.098, SILL + FRAME), (right - FRAME, 0.102, head - FRAME),
                                    "glass_dusty").build(f"{name}_Glass", coll))
    # Iron security grill on the front face: vertical bars + two flat rails.
    grill = kit.BoxMesh()
    gy0, gy1 = 0.015, 0.03
    bar = 0.012
    count = 9
    inner_w = WINDOW_W - 2 * FRAME
    for i in range(count):
        cx = left + FRAME + inner_w * (i + 1) / (count + 1)
        grill.add((cx - bar / 2, gy0, SILL + FRAME), (cx + bar / 2, gy1, head - FRAME), iron)
    for h in (SILL + WINDOW_H / 3, SILL + 2 * WINDOW_H / 3):
        grill.add((left + FRAME, gy0 - 0.004, h - 0.015), (right - FRAME, gy0, h + 0.015), iron)
    visual.append(grill.build(f"{name}_Grill", coll))

    # The grill and glass block the opening, so collision is the full wall box.
    col = kit.collision_box(f"{name}_Collision_COLONLY", (0, 0, 0), (width, WALL_T, STOREY), coll)
    return name, visual + [col]


def corner_pillar():
    name = "Pillar_Corner"
    coll = kit.collection("Architecture/Pillars")
    obj = banded(kit.BoxMesh(), 0.0, WALL_T).build(f"{name}_COL", coll)
    return name, [obj]


def slab(size: float):
    """Floor/ceiling slab. Top face = floor at height 0; underside = ceiling of
    the storey below. Extends +X and +Y (Godot -Z) from the pivot corner."""
    name = f"Slab_{size:g}x{size:g}"
    coll = kit.collection("Architecture/Floors")
    box = kit.BoxMesh().add((0.0, 0.0, -SLAB_T), (size, size, 0.0), "concrete_rough",
                            {PZ: "floor_tiles_beige", NZ: "ceiling_plaster"})
    return name, [box.build(f"{name}_COL", coll)]


def main() -> None:
    kit.reset_scene()
    pieces = [wall(1), wall(2), wall(4), doorway(), window(), corner_pillar(), slab(1), slab(2), slab(4)]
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
