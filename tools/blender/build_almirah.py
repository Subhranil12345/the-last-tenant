"""The steel almirah (owner, 3 Dec 2026: "keep a wardrobe or a few wardrobes
down outside the generator room so that the player can hide there and the
ghost will open lets say 2 out 5 of them"). An Indian two-door steel almirah,
the kind every flat had, old ones carried down to the basement: folded steel
painted grey-green, on a plinth, a chrome handle on each door, a keyhole, and
a louvred vent at eye height in each door that a man hiding inside can see
out through. Inside: hanging space and a rod, room for a man to stand.

    blender --background --factory-startup --python tools/blender/build_almirah.py

Writes assets/models/almirah/Almirah_Steel.glb (the carcass), Almirah_Steel_DoorL.glb
and Almirah_Steel_DoorR.glb (the doors), and art_source/blender/almirah/almirah.blend.
Blender axes: front -Y (Godot +Z), pivot on the floor in the middle. Objects:
  Almirah_Steel                     the carcass (sides, back, top, bottom, plinth, rail)
  Almirah_Steel_Collision_COLONLY   a box round the carcass
  HideSocket                        where a man stands inside (on its floor, in the middle)
  Almirah_Steel_DoorL / _DoorR      the doors, each with its hinge line at its origin
                                    (in the .blend placed at the hinge by location;
                                    hinges at x -/+0.456, y -0.271), each with its
                                    own box collider (<door>_Collision_COLONLY)
"""
import pathlib
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402

GLB = kit.ROOT / "assets" / "models" / "almirah" / "Almirah_Steel.glb"
BLEND = kit.ROOT / "art_source" / "blender" / "almirah" / "almirah.blend"

W, D, H = 0.92, 0.56, 1.98         # outside: wide, deep, tall
SHEET = 0.012                      # folded steel, drawn thick enough to read
PLINTH = 0.08                      # the base it stands on, set back 2 cm
DOOR_T = 0.018                     # door leaves
GAP = 0.004                        # round a door
SLIT = 0.012                       # between the two doors: a crack of light
VENT = (1.56, 1.80)                # louvres at the eyes of a man standing inside (1.71 m up)
SLATS = 7
STEEL, CHROME = "almirah_steel", "chrome"


def carcass(coll) -> bpy.types.Object:
    x0, x1 = -W / 2, W / 2
    front = -D / 2 + DOOR_T                     # the carcass's front edge, behind the doors
    back = D / 2
    m = kit.BoxMesh()
    m.add((x0 + 0.02, -D / 2 + 0.03, 0.0), (x1 - 0.02, back - 0.02, PLINTH), STEEL)          # plinth
    m.add((x0, front, PLINTH), (x0 + SHEET, back, H), STEEL)                                 # sides
    m.add((x1 - SHEET, front, PLINTH), (x1, back, H), STEEL)
    m.add((x0 + SHEET, back - SHEET, PLINTH), (x1 - SHEET, back, H), STEEL)                 # back
    m.add((x0 + SHEET, front, H - SHEET), (x1 - SHEET, back - SHEET, H), STEEL)             # top
    m.add((x0 + SHEET, front, PLINTH), (x1 - SHEET, back - SHEET, PLINTH + SHEET), STEEL)   # bottom
    m.add((x0 + SHEET, back - 0.21, H - 0.15), (x1 - SHEET, back - 0.19, H - 0.13), CHROME)   # hanging rail
    return m.build("Almirah_Steel", coll)


def door(name: str, left: bool, coll) -> bpy.types.Object:
    """One leaf, closed, with its vent, handle and (right) keyhole."""
    z0, z1 = PLINTH + GAP, H - GAP
    y0, y1 = -D / 2, -D / 2 + DOOR_T - 0.001
    if left:
        x0, x1 = -W / 2 + GAP, -SLIT / 2
    else:
        x0, x1 = SLIT / 2, W / 2 - GAP
    m = kit.BoxMesh()
    m.add((x0, y0, z0), (x1, y1, VENT[0]), STEEL)                    # below the vent
    m.add((x0, y0, VENT[1]), (x1, y1, z1), STEEL)                    # above it
    m.add((x0, y0, VENT[0]), (x0 + 0.08, y1, VENT[1]), STEEL)        # stiles either side of it
    m.add((x1 - 0.08, y0, VENT[0]), (x1, y1, VENT[1]), STEEL)
    pitch = (VENT[1] - VENT[0]) / SLATS
    for i in range(SLATS):                                           # slats, open between
        zb = VENT[0] + i * pitch + pitch * 0.45
        m.add((x0 + 0.08, y0 + 0.003, zb), (x1 - 0.08, y1 - 0.003, zb + pitch * 0.55), STEEL)
    hx = x1 - 0.05 if left else x0 + 0.05                            # chrome handle by the middle
    m.add((hx - 0.009, y0 - 0.008, 0.98), (hx + 0.009, y0, 1.26), CHROME)
    if not left:
        m.add((x0 + 0.035, y0 - 0.003, 1.08), (x0 + 0.05, y0, 1.1), CHROME)   # the lock's escutcheon
    return m.build(name, coll)


def _join(target: bpy.types.Object, others: list[bpy.types.Object]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in [target] + others:
        o.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.join()


def socket(name: str, at, coll) -> bpy.types.Object:
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    coll.objects.link(obj)
    return obj


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("Almirah")
    body = carcass(coll)
    front = -D / 2 + DOOR_T                                   # the carcass's own front edge
    col = kit.collision_box("Almirah_Steel_Collision_COLONLY", (-W / 2, front, 0.0), (W / 2, D / 2, H), coll)
    hide = socket("HideSocket", (0.0, 0.04, PLINTH + SHEET), coll)
    kit.export_glb([body, col, hide], GLB)
    report = [body]
    # Each door its own model, its hinge line at the origin (props/almirah/
    # almirah.tscn hangs it on a hinge there), with its own box collider.
    for name, left in (("Almirah_Steel_DoorL", True), ("Almirah_Steel_DoorR", False)):
        leaf = door(name, left, coll)
        hinge = Vector((-W / 2 + GAP if left else W / 2 - GAP, -D / 2 + DOOR_T / 2, 0.0))
        leaf.data.transform(Matrix.Translation(-hinge))
        lo = Vector(map(min, *[v.co for v in leaf.data.vertices]))
        hi = Vector(map(max, *[v.co for v in leaf.data.vertices]))
        box = kit.collision_box(f"{name}_Collision_COLONLY", lo, hi, coll)
        kit.export_glb([leaf, box], GLB.parent / f"{name}.glb")
        print(f"  {name}: hinge at {tuple(round(c, 4) for c in hinge)}, box {tuple(round(c, 4) for c in lo)} .. {tuple(round(c, 4) for c in hi)}")
        leaf.location = hinge                                  # shown in place in the .blend
        box.location = hinge
        report.append(leaf)
    for o in report:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, {[s.material.name for s in o.material_slots]}")
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("ALMIRAH DONE")


if __name__ == "__main__":
    main()
