"""Builds the facade + shopfront kit (Scene 0 street buildings) and exports
one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_facade_kit.py

Outputs:
  assets/models/facade/<Piece>.glb                 game assets
  art_source/blender/facade/facade_kit.blend       editable source

A piece is one bay of a street facade: 3 m wide x 3 m (one storey), filling a
slot 0.3 m deep cut into the building block (tools/greybox/gen_street.py).
Pivot: bottom-left of the facade plane. X along the facade, Z up, the
building behind (+Y, Godot -Z); projections (sunshades, sills, balconies,
signboards) stand in front (-Y). Dimensions follow the greybox: storey 3 m,
windows 1.2 x 1.2 at 0.9 sill recessed 0.15, shop shutters 2.6 x 2.7
recessed 0.25. A ground-floor opening that reaches the ground (door, shop)
has a floor across its recess (THRESHOLD high): the building block's slot is
open underneath, so without it you look down past the shutter into the void
(owner, 4 Dec 2026: "below the doors of the building and the shutters there
are gaps that show the void").

Bays (Indian residential street):
  Window      grilled window, wooden frame, concrete sunshade (chajja), sill
  Window_Lit  same, curtains lit warm from inside
  Balcony     glazed door, balcony slab with an iron railing, sunshade
  Door        ground-floor entrance: panelled wooden door, door hood, kota
              stone threshold
  Shop        rolling shutter (closed for the night), signboard above, kota
              stone step in front of it
  Plain       plain wall with a small bathroom ventilator
Each in the wall finishes below. The sunshades and window sills are bare cast
concrete (CHAJJA), not the wall's plaster (owner, 5 Dec 2026: "the sunshades
cannot have the same texture right over the windows"). [PROPOSED] Collision: `_COL` (exact) for the whole
bay including grills, railings and shutters, so nothing can be walked into
deeper than it's drawn; glass is a separate `_Glass` object behind them.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bpy  # noqa: E402
import kit_lib as kit  # noqa: E402

BAY = 3.0
DEPTH = 0.3
# Wall finishes (material plaster_ext_<finish>): pastel paints on different
# plasters, yellow lime plaster, raw cement, exposed brick (see
# tools/textures/fetch_polyhaven.py WEATHERED).
COLOURS = ("Cream", "Pink", "Blue", "Mint", "Ochre", "Cement", "Brick")
WOOD, IRON = "wood_dark_varnished", "iron_painted_rusty"
STONE = "stone_kota"
CHAJJA = "concrete_chajja"   # sunshades and sills: weathered cast concrete
THRESHOLD = 0.04          # top of a door's threshold / a shop's step above the pavement

OUT = kit.ROOT / "assets" / "models" / "facade"
BLEND = kit.ROOT / "art_source" / "blender" / "facade" / "facade_kit.blend"


def wall_with_opening(box: kit.BoxMesh, plaster: str, x0: float, x1: float, z0: float, z1: float,
                      recess: float, back: str | None = None) -> None:
    """3 x 3 x DEPTH wall with an opening recessed `recess` deep; the back of
    the recess is solid wall (`back` material, default plaster)."""
    box.add((0, 0, 0), (x0, DEPTH, BAY), plaster)                  # left of the opening
    box.add((x1, 0, 0), (BAY, DEPTH, BAY), plaster)                # right
    if z0 > 0:
        box.add((x0, 0, 0), (x1, DEPTH, z0), plaster)              # below
    if z1 < BAY:
        box.add((x0, 0, z1), (x1, DEPTH, BAY), plaster)            # above
    box.add((x0, recess, z0), (x1, DEPTH, z1), back or plaster)    # back of the recess


def frame(box: kit.BoxMesh, x0, x1, z0, z1, y0, y1, w=0.05, bottom=True, mullion=False) -> None:
    box.add((x0, y0, z0), (x0 + w, y1, z1), WOOD)
    box.add((x1 - w, y0, z0), (x1, y1, z1), WOOD)
    box.add((x0 + w, y0, z1 - w), (x1 - w, y1, z1), WOOD)
    if bottom:
        box.add((x0 + w, y0, z0), (x1 - w, y1, z0 + w), WOOD)
    if mullion:
        mx = (x0 + x1) / 2
        box.add((mx - w / 2, y0, z0 + (w if bottom else 0)), (mx + w / 2, y1, z1 - w), WOOD)


def grill(box: kit.BoxMesh, x0, x1, z0, z1) -> None:
    """Iron security grill at the front of a window recess: vertical bars
    every 12 cm and two flat rails (the player stops at it, not the glass)."""
    count = int((x1 - x0) / 0.12)
    for i in range(1, count):
        cx = x0 + (x1 - x0) * i / count
        box.add((cx - 0.006, 0.02, z0), (cx + 0.006, 0.035, z1), IRON)
    for h in (z0 + (z1 - z0) / 3, z0 + 2 * (z1 - z0) / 3):
        box.add((x0, 0.015, h - 0.015), (x1, 0.02, h + 0.015), IRON)


def sunshade(box: kit.BoxMesh, x0, x1, z, projection) -> None:
    """Chajja: thin cast-concrete ledge over an opening, sloping drip edge."""
    box.add((x0, -projection, z), (x1, 0, z + 0.08), CHAJJA)
    box.add((x0, -projection, z - 0.04), (x1, -projection + 0.04, z), CHAJJA)     # drip lip


def window(colour: str, lit: bool):
    name = f"Facade_{colour}_Window" + ("_Lit" if lit else "")
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.9, 2.1, 0.9, 2.1
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, mullion=True)
    grill(box, x0, x1, z0, z1)
    sunshade(box, x0 - 0.2, x1 + 0.2, z1 + 0.05, 0.45)
    box.add((x0 - 0.05, -0.05, z0 - 0.05), (x1 + 0.05, 0, z0), CHAJJA)            # sill
    main = box.build(f"{name}_COL", coll)
    glass = kit.BoxMesh().add((x0 + 0.05, 0.142, z0 + 0.05), (x1 - 0.05, 0.146, z1 - 0.05),
                              "glass_lit_warm" if lit else "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


def balcony(colour: str):
    name = f"Facade_{colour}_Balcony"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.9, 2.1, 0.0, 2.1
    out = 0.9
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, bottom=False, mullion=True)
    box.add((0.2, -out, -0.12), (2.8, 0, 0.0), plaster)                             # balcony slab
    for x in (0.2, 2.76):                                                           # corner posts
        box.add((x, -out, 0.0), (x + 0.04, -out + 0.04, 1.0), IRON)
    box.add((0.2, -out, 0.96), (2.8, -out + 0.04, 1.0), IRON)                       # top rail, front
    for xa, xb in ((0.2, 0.24), (2.76, 2.8)):                                       # top rails, sides
        box.add((xa, -out + 0.04, 0.96), (xb, 0, 1.0), IRON)
    n = 21
    for i in range(1, n):                                                           # front balusters
        cx = 0.2 + 2.6 * i / n
        box.add((cx - 0.008, -out + 0.012, 0.0), (cx + 0.008, -out + 0.028, 0.96), IRON)
    for xa in (0.212, 2.772):                                                       # side balusters
        for j in range(1, 6):
            cy = -out + out * j / 6
            box.add((xa, cy - 0.008, 0.0), (xa + 0.016, cy + 0.008, 0.96), IRON)
    sunshade(box, 0.2, 2.8, 2.25, 0.6)
    main = box.build(f"{name}_COL", coll)
    glass = kit.BoxMesh().add((x0 + 0.05, 0.142, 0.05), (x1 - 0.05, 0.146, z1 - 0.05),
                              "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


def door(colour: str):
    name = f"Facade_{colour}_Door"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.95, 2.05, 0.0, 2.1
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.2, back=WOOD)               # the door leaf is the back
    frame(box, x0, x1, z0, z1, 0.12, 0.2, w=0.06, bottom=False)
    for pz0, pz1 in ((0.15, 0.95), (1.1, 1.95)):                                    # raised panels
        box.add((x0 + 0.16, 0.18, pz0), (x1 - 0.16, 0.2, pz1), WOOD)
    box.add((x1 - 0.2, 0.17, 1.0), (x1 - 0.12, 0.2, 1.06), IRON)                    # handle plate
    sunshade(box, x0 - 0.2, x1 + 0.2, 2.3, 0.6)
    box.add((x0, 0, 0), (x1, 0.2, THRESHOLD), STONE)                                # threshold, up to the leaf
    return name, [box.build(f"{name}_COL", coll)]


def shop(colour: str):
    name = f"Facade_{colour}_Shop"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.2, 2.8, 0.0, 2.7
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.25, back=IRON)               # the shutter is the back
    rib = 0.1
    z = 0.12
    while z + rib <= z1 - 0.15:                                                     # corrugation ribs
        box.add((x0, 0.235, z + 0.03), (x1, 0.25, z + rib - 0.03), IRON)
        z += rib
    box.add((x0, 0.2, 0.0), (x1, 0.25, 0.12), IRON)                                 # bottom bar
    box.add((x1 - 0.5, 0.19, THRESHOLD + 0.01), (x1 - 0.4, 0.2, 0.115), IRON)       # padlock hasp, above the step
    box.add((x0, 0.2, z1 - 0.15), (x1, 0.25, z1), IRON)                             # shutter box
    box.add((0.1, -0.05, 2.72), (2.9, 0.0, 2.86), "signboard_paint")                # signboard (blank), clear of a balcony slab above (2.88)
    box.add((x0, 0, 0), (x1, 0.2, THRESHOLD), STONE)                                # step, up to the bottom bar
    return name, [box.build(f"{name}_COL", coll)]


def plain(colour: str):
    name = f"Facade_{colour}_Plain"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, 1.3, 1.75, 2.2, 2.5, 0.08, back=IRON)          # bathroom ventilator
    for i in range(1, 4):                                                           # louvres
        zz = 2.2 + 0.3 * i / 4
        box.add((1.3, 0.04, zz - 0.012), (1.75, 0.08, zz + 0.012), IRON)
    return name, [box.build(f"{name}_COL", coll)]


def main() -> None:
    kit.reset_scene()
    pieces = []
    for colour in COLOURS:
        pieces += [window(colour, False), window(colour, True), balcony(colour), door(colour), shop(colour),
                   plain(colour)]
    x = 0.0
    for name, objects in pieces:
        kit.export_glb(objects, OUT / f"{name}.glb")
        print(f"  exported {name}.glb  ({len(objects)} object(s))")
        kit.offset(objects, x)
        x += BAY + 1.0
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("KIT DONE", len(pieces), "pieces")


if __name__ == "__main__":
    main()
