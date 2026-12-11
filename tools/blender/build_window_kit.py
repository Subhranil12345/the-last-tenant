"""Builds the window kit for Shanti Niwas's street facade and exports one .glb
per piece.

Owner, 3 Dec 2026: seen from the yard, the street-side windows (G-3, G-5 and
the rest) were bare holes in the greybox wall with near-clear glass, and
behind most of them was the empty shell of flats that are not built. The
neighbours' windows (facade kit) are grilled, framed and dark; these now are
too, and the windows of flats nobody enters have their curtains drawn.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_window_kit.py

Outputs:
  assets/models/windows/<Piece>.glb        game assets
  art_source/blender/windows/window_kit.blend

Axes and pivot (every piece): Blender X along the wall, Y into the building,
Z up. The pivot is the middle of the opening's sill line on the wall's OUTER
face. The opening is the greybox's: 1.2 x 1.2 m through a 0.2 m wall (Y 0 to
0.2); gen_building.py places a piece at (window centre, sill height, outer face).

Pieces:
  Window_Grilled   wooden frame with two glazed shutters (a mullion where they
                   meet, a glazing bar across each), an iron security grill just
                   inside the outer face (bars every 12 cm, two flat rails), a
                   concrete sill outside and a sunshade (chajja) over it. Exact
                   collision (_COL): grill, frame, sill and sunshade; the
                   player stops at the grill. The glass is a separate object
                   (dark night glass you can just see a curtain or a lit room
                   through), solid like the greybox pane it replaces
                   (_Glass_COL): a flat the player enters stays closed at its
                   windows (building_test casts rays at them).
                   Bounds: sunshade X +-0.80, Y -0.45 (its front) to 0.14 (the
                   frame's back), Z -0.05 (under the sill) to 1.33 (its top).
  Curtain_Closed_<Fabric>, Curtain_Parted_<Fabric>
                   gathered cotton on a rod 7 cm inside the inner face of the
                   wall, from 2 cm over the rod down to 12 cm below the sill,
                   15 cm past the opening on each side. Closed: one panel
                   across. Parted: two panels with a 22 cm gap a little off
                   the middle. Visual only (_Detail): they hang inside rooms
                   nobody enters. Bounds: X +-0.85 (the rod), Y 0.20 (brackets
                   at the wall) to 0.31 (front of the pleats; 0.32 parted),
                   Z -0.12 to 1.36.
  Window_Grilled_Broken
                   Window_Grilled with two of its panes broken (the upper
                   two: a big hole on the right, a smaller one on the left),
                   jagged glass left in the frame; same bounds, same _COL and
                   _Glass_COL (the glass collides as drawn, holes and all).
  Window_Boards    three boards (11-14 cm, 2 cm thick; weathered wood and one
                   painted board split along its grain) nailed over
                   Window_Grilled's outer face onto the wall either side.
                   Same pivot as Window_Grilled: place it on its transform.
                   Collides as drawn (_COL). Bounds: the boards' ends (X),
                   the wall face and the nail heads (Y), the lowest board's
                   bottom and the top board's top (Z).
  (Owner's playtest, 10 Dec 2026: "All the doors and windows are very
  identical"; boards, nails and broken glass: tools/blender/salvage_parts.py.)
Fabrics (CC0 Poly Haven, tools/textures/fetch_polyhaven.py): maroon jacquard,
dark floral jacquard, blue linen, cream terlenka.
Spec: tests/specs/windows_kit.json.
"""
import math
import pathlib
import random
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import kit_lib as kit  # noqa: E402
import salvage_parts as salvage  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "windows"
BLEND = kit.ROOT / "art_source" / "blender" / "windows" / "window_kit.blend"

W, H, WALL = 1.2, 1.2, 0.2            # the opening, and the wall it is cut through
X0, X1 = -W / 2, W / 2
WOOD, IRON = "wood_dark_varnished", "iron_painted_rusty"
# The sill and the sunshade: bare cast concrete, not the wall's plaster (owner,
# 5 Dec 2026: "the sunshades cannot have the same texture right over the
# windows"). [PROPOSED]
CHAJJA = "concrete_chajja"
GLASS = "glass_window_night"
FABRICS = ("Maroon", "Floral", "Blue", "Cream")

ROD_Y, ROD_Z, ROD_R = 0.27, 1.34, 0.01
CURTAIN_TOP, CURTAIN_BOTTOM = 1.36, -0.12
CURTAIN_X = 0.75                       # half-width of the cloth


FW = 0.05                              # the frame's members


def grilled_unit(box: kit.BoxMesh) -> None:
    """Window_Grilled's frame, grill, sill and sunshade."""
    # Frame: 5 cm members, 6 cm deep, in the middle of the wall.
    fw, fy0, fy1 = FW, 0.08, 0.14
    box.add((X0, fy0, 0), (X0 + fw, fy1, H), WOOD)                       # jambs
    box.add((X1 - fw, fy0, 0), (X1, fy1, H), WOOD)
    box.add((X0 + fw, fy0, H - fw), (X1 - fw, fy1, H), WOOD)             # head
    box.add((X0 + fw, fy0, 0), (X1 - fw, fy1, fw), WOOD)                 # bottom rail
    box.add((-fw / 2, fy0, fw), (fw / 2, fy1, H - fw), WOOD)             # where the shutters meet
    # A glazing bar across each shutter, thinner and set back from the frame.
    for a, b in ((X0 + fw, -fw / 2), (fw / 2, X1 - fw)):
        box.add((a, 0.10, H / 2 - 0.015), (b, 0.12, H / 2 + 0.015), WOOD)
    # Grill: vertical bars every 12 cm, two flat rails in front of them
    # (as the facade kit's), just inside the outer face.
    count = int(W / 0.12)
    for i in range(1, count):
        cx = X0 + W * i / count
        box.add((cx - 0.006, 0.02, 0), (cx + 0.006, 0.035, H), IRON)
    for h in (H / 3, 2 * H / 3):
        box.add((X0, 0.015, h - 0.015), (X1, 0.02, h + 0.015), IRON)
    # Concrete sill outside, and the sunshade with its drip lip.
    box.add((X0 - 0.08, -0.06, -0.05), (X1 + 0.08, 0.0, 0.0), CHAJJA)
    box.add((-0.8, -0.45, H + 0.05), (0.8, 0.0, H + 0.13), CHAJJA)
    box.add((-0.8, -0.45, H + 0.01), (0.8, -0.41, H + 0.05), CHAJJA)


def window_grilled():
    name = "Window_Grilled"
    coll = kit.collection("Windows")
    box = kit.BoxMesh()
    grilled_unit(box)
    main = box.build(f"{name}_COL", coll)
    glass = kit.BoxMesh().add((X0 + FW, 0.108, FW), (X1 - FW, 0.112, H - FW), GLASS).build(f"{name}_Glass_COL", coll)
    return name, [main, glass]


# Window_Grilled_Broken: the same unit with two of its four panes broken, the
# jagged glass left in the frame. The panes meet behind the mullion and the
# glazing bar (1 mm apart there). (pane, hole centre, hole radii, spikes).
BROKEN_PANES = [((X0 + FW, -0.001, FW, H / 2 - 0.001), None, None, 0.0),
                ((0.001, X1 - FW, FW, H / 2 - 0.001), None, None, 0.0),
                ((X0 + FW, -0.001, H / 2 + 0.001, H - FW), (-0.34, 0.86), (0.1, 0.12), 0.45),
                ((0.001, X1 - FW, H / 2 + 0.001, H - FW), (0.29, 0.87), (0.2, 0.21), 0.55)]


def window_grilled_broken():
    name = "Window_Grilled_Broken"
    coll = kit.collection("Windows")
    box = kit.BoxMesh()
    grilled_unit(box)
    main = box.build(f"{name}_COL", coll)
    glass = salvage.Parts()
    rng = random.Random("Window_Grilled_Broken")
    for (a, b, c, d), centre, radii, spike in BROKEN_PANES:
        holes = [salvage.jagged_hole(rng, centre, radii, 24, spike)] if centre else []
        salvage.pane(glass, [(a, c), (b, c), (b, d), (a, d)], holes, lambda x, z, y: Vector((x, y, z)), 0.108, 0.112, GLASS)
    return name, [main, glass.build(f"{name}_Glass_COL", coll)]


# Window_Boards: boards nailed over Window_Grilled's outer face, onto the wall
# either side. Same pivot and axes as Window_Grilled (the middle of the
# opening's sill line on the wall's outer face; the boards stand out toward
# -Y): place it on the same transform. Between the sill's top (Z 0) and the
# sunshade's lip (Z 1.21). (start (x, z), end (x, z), width, wooden_ladder
# strip or None for a painted board, how: salvage_parts.boarded).
WINDOW_BOARDS = [((-0.74, 1.02), (0.74, 1.07), 0.14, 1, None),
                 ((-0.72, 0.60), (0.73, 0.53), 0.12, None, "split"),
                 ((-0.70, 0.14), (0.74, 0.19), 0.11, 3, None)]


def window_boards():
    name = "Window_Boards"
    coll = kit.collection("Windows")
    boards = salvage.Parts()
    salvage.boarded(boards, WINDOW_BOARDS, "window boards", spacing=0.05, segments=8)
    return name, [boards.build(f"{name}_COL", coll)]


def pleated_panel(bm, uv, x0: float, x1: float, amplitude: float, wavelength: float, mat_index: int,
                  phase: float = 0.0) -> None:
    """Cloth hanging from the rod: a sheet folded in pleats along X (a sine in
    Y about 3 cm in front of the rod), facing out of the room (-Y). UVs in
    metres along the cloth."""
    columns = max(2, int(round((x1 - x0) / 0.01)))
    rows = 4
    grid = []
    for r in range(rows + 1):
        z = CURTAIN_TOP + (CURTAIN_BOTTOM - CURTAIN_TOP) * r / rows
        row = []
        for c in range(columns + 1):
            x = x0 + (x1 - x0) * c / columns
            y = ROD_Y + 0.015 + amplitude * math.sin(2 * math.pi * (x - x0) / wavelength + phase)
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for r in range(rows):
        for c in range(columns):
            # Counter-clockwise seen from -Y: the face looks out of the room.
            face = bm.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]))
            face.material_index = mat_index
            face.smooth = True
            for loop in face.loops:
                co = loop.vert.co
                loop[uv].uv = (co.x * (1.0 + 2 * amplitude / wavelength), co.z)


def curtain(fabric: str, parted: bool):
    name = f"Curtain_{'Parted' if parted else 'Closed'}_{fabric}_Detail"
    coll = kit.collection("Windows/Curtains")
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    mesh.materials.append(kit.material(f"curtain_{fabric.lower()}"))
    mesh.materials.append(kit.material(IRON))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    if parted:
        pleated_panel(bm, uv, -CURTAIN_X, -0.14, 0.035, 0.09, 0)
        pleated_panel(bm, uv, 0.08, CURTAIN_X, 0.035, 0.09, 0, phase=1.3)
    else:
        pleated_panel(bm, uv, -CURTAIN_X, CURTAIN_X, 0.025, 0.13, 0)
    # The rod (iron, square in section, like the cheap rods of the 80s) and its two brackets.
    rod = kit.BoxMesh()
    rod.add((-0.85, ROD_Y - ROD_R, ROD_Z - ROD_R), (0.85, ROD_Y + ROD_R, ROD_Z + ROD_R), IRON)
    for x in (-0.8, 0.8):
        rod.add((x - 0.01, WALL, ROD_Z - 0.01), (x + 0.01, ROD_Y - ROD_R, ROD_Z + 0.01), IRON)
    rod_obj = rod.build("_rod", coll)
    rod_bm = bmesh.new()
    rod_bm.from_mesh(rod_obj.data)
    rod_uv = rod_bm.loops.layers.uv.verify()
    rod_verts = {v.index: bm.verts.new(v.co) for v in rod_bm.verts}
    for f in rod_bm.faces:
        nf = bm.faces.new([rod_verts[v.index] for v in f.verts])
        nf.material_index = 1
        for loop, src in zip(nf.loops, f.loops):
            loop[uv].uv = src[rod_uv].uv
    rod_bm.free()
    bpy.data.objects.remove(rod_obj)
    bm.to_mesh(mesh)
    bm.free()
    return name.removesuffix("_Detail"), [obj]


def main() -> None:
    kit.reset_scene()
    pieces = [window_grilled()] + [curtain(f, parted) for parted in (False, True) for f in FABRICS] +         [window_grilled_broken(), window_boards()]
    x = 0.0
    for name, objects in pieces:
        kit.export_glb(objects, OUT / f"{name}.glb")
        for o in objects:
            o.data.calc_loop_triangles()
            vs = [v.co for v in o.data.vertices]
            print(f"  {o.name}: {len(o.data.loop_triangles)} tris, x {min(v.x for v in vs):.4f}..{max(v.x for v in vs):.4f}, "
                  f"y {min(v.y for v in vs):.4f}..{max(v.y for v in vs):.4f}, z {min(v.z for v in vs):.4f}..{max(v.z for v in vs):.4f}")
        kit.offset(objects, x)
        x += 2.0
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("KIT DONE", len(pieces), "pieces")


if __name__ == "__main__":
    main()
