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

Bays (Matsubara shopping street):
  Window      sliding timber window with transom, folded eave and sill
  Window_Lit  same, curtains lit warm from inside
  Balcony     glazed door, balcony slab with an iron railing, sunshade
  Door        ground-floor entrance: panelled wooden door, door hood, kota
              stone threshold
  Shop        rolling shutter (closed for the night), signboard above, kota
              stone step in front of it
  Plain       plain wall with a small bathroom ventilator
  Window_Boarded / Window_Broken / Window_AC / Window_Shuttered
              the Window bay boarded up, with two panes broken, with a
              window air conditioner in it, behind closed louvred shutters
              (see "Window variants" below; gen_street.py mixes them in)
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


def eave(box, x0, x1, z, reach):
    """Deep timber soffit with standing seams, stepped apron and rolled drip."""
    box.add((x0, -reach + 0.045, z), (x1, 0, z + 0.055), WOOD)
    box.add((x0, -reach, z - 0.026), (x1, -reach + 0.045, z + 0.073), IRON)
    box.add((x0, -reach + 0.045, z + 0.055), (x1, 0, z + 0.073), IRON)
    for i in range(8):
        x = x0 + (i + 0.5) * (x1 - x0) / 8
        box.add((x - 0.013, -reach + 0.05, z - 0.045), (x + 0.013, 0, z), WOOD)
        box.add((x - 0.007, -reach + 0.045, z + 0.073), (x + 0.007, 0, z + 0.087), IRON)


def window(colour: str, lit: bool):
    name = f"Facade_{colour}_Window" + ("_Lit" if lit else "")
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.51, 2.49, 0.84, 2.22
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, mullion=True)
    # Two sliding panels with a narrow ranma above and a low guard rail.
    box.add((x0, 0.06, 1.94), (x1, 0.10, 1.98), WOOD)
    for i in range(1, 8):
        x = x0 + i * (x1 - x0) / 8
        box.add((x - 0.01, 0.06, 1.98), (x + 0.01, 0.10, z1 - 0.05), WOOD)
    for z in (1.02, 1.28):
        box.add((x0, 0.01, z), (x1, 0.035, z + 0.028), IRON)
    box.add((1.48, 0.035, z0), (1.52, 0.06, 1.94), WOOD)
    eave(box, x0 - 0.2, x1 + 0.2, z1 + 0.05, 0.45)
    box.add((x0 - 0.05, -0.05, z0 - 0.05), (x1 + 0.05, 0, z0), CHAJJA)            # sill
    main = box.build(f"{name}_COL", coll)
    glass = kit.BoxMesh().add((x0 + 0.05, 0.142, z0 + 0.05), (x1 - 0.05, 0.146, z1 - 0.05),
                              "glass_lit_warm" if lit else "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


def balcony(colour: str):
    name = f"Facade_{colour}_Balcony"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.47, 2.53, 0.0, 2.1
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
    # Recessed privacy skirt with open top and bottom ventilation slots.
    for i in range(4):
        x = 0.24 + i * 0.63
        box.add((x, -out + 0.012, 0.1), (x + 0.63, -out + 0.035, 0.81), plaster)
        if i:
            box.add((x - 0.015, -out, 0), (x + 0.015, -out + 0.012, 0.96), IRON)
    for x in (0.31, 2.65):
        box.add((x, -0.72, 1.84), (x + 0.032, 0, 1.88), IRON)
    box.add((0.21, -0.68, 1.88), (2.79, -0.655, 1.906), IRON)
    for xa in (0.212, 2.772):                                                       # side balusters
        for j in range(1, 6):
            cy = -out + out * j / 6
            box.add((xa, cy - 0.008, 0.0), (xa + 0.016, cy + 0.008, 0.96), IRON)
    eave(box, 0.2, 2.8, 2.25, 0.6)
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
    for i in range(13):
        x = x0 + 0.09 + i * 0.07
        box.add((x, 0.158, 0.26), (x + 0.025, 0.2, 1.92), WOOD)
    for z in (0.21, 1.92):
        box.add((x0 + 0.06, 0.15, z), (x1 - 0.06, 0.2, z + 0.05), WOOD)
    box.add((x1 - 0.095, 0.126, 0.85), (x1 - 0.065, 0.2, 1.12), IRON)                    # handle plate
    eave(box, 0.21, 2.79, 2.3, 0.6)
    box.add((x0, 0, 0), (x1, 0.2, THRESHOLD), STONE)                                # threshold, up to the leaf
    return name, [box.build(f"{name}_COL", coll)]


def shop(colour: str):
    name = f"Facade_{colour}_Shop"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = 0.2, 2.8, 0.0, 2.7
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.25, back="duct_galvanised")               # the shutter is the back
    rib = 0.082
    z = 0.12
    while z + rib <= z1 - 0.15:                                                     # corrugation ribs
        box.add((x0, 0.236, z + 0.006), (x1, 0.25, z + rib - 0.006), "duct_galvanised")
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


# --- Window variants (owner's playtest, 10 Dec 2026: "All the doors and windows
# are very identical") ---------------------------------------------------------------
# The same bay as Window (opening, frame, grill, sill, sunshade; outer bounds
# and the _COL / _Glass objects), with something done to it. Boards, nails
# and broken glass: tools/blender/salvage_parts.py.
#   Window_Boarded    weathered boards nailed over the window outside its grill:
#                     three across a diagonal, bowing out over it, up to 4.5 cm
#                     out of the facade (all in _COL: they collide as drawn).
#   Window_Broken     dark, two panes broken (jagged glass left in the frame),
#                     the grill whole; behind the glass the room is a dark box
#                     to the back of the slot (DARK), not the plaster niche.
#   Window_AC         a window air conditioner in the lower part of the
#                     opening, sagging 2.5 degrees outward on two angle brackets,
#                     its back (condenser grille, side louvres) 28-30 cm out of the
#                     facade, the grill cut round it, a painted board either side,
#                     a rust streak down the wall from its drip; glazed above.
#   Window_Shuttered  closed wooden louvred shutters, two leaves, behind the
#                     grill, their paint peeling; one slat gone, one hanging.
import math  # noqa: E402
import random  # noqa: E402

from mathutils import Matrix, Vector  # noqa: E402

import salvage_parts as salvage  # noqa: E402

DARK = "vehicle_black_matte"           # the unlit room behind a broken pane
AC_CASE, AC_GRILLE = "lift_paint_cream", "iron_painted_rusty"
SHUTTER = "wood_paint_peeling"
WIN = (0.9, 2.1, 0.9, 2.1)            # the window bays' opening: x0, x1, z0, z1
GLASS_Y = (0.142, 0.146)


def window_front(box: kit.BoxMesh, x0, x1, z0, z1) -> None:
    """The sill and the sunshade of a window bay (as Window's)."""
    sunshade(box, x0 - 0.2, x1 + 0.2, z1 + 0.05, 0.45)
    box.add((x0 - 0.05, -0.05, z0 - 0.05), (x1 + 0.05, 0, z0), CHAJJA)            # sill


def window_boarded(colour: str):
    name = f"Facade_{colour}_Window_Boarded"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = WIN
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, mullion=True)
    grill(box, x0, x1, z0, z1)
    window_front(box, x0, x1, z0, z1)
    main = box.build(f"{name}_COL", coll)
    boards = salvage.Parts()
    salvage.boarded(boards, BOARDED_FACADE, "facade boards")
    boards.merge_into(main)
    glass = kit.BoxMesh().add((x0 + 0.05, GLASS_Y[0], z0 + 0.05), (x1 - 0.05, GLASS_Y[1], z1 - 0.05),
                              "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


# Boards over a facade window (bay axes; the facade face is Y 0): (start x, z),
# (end x, z) of each board's back centre line, its width, its wooden_ladder
# strip (None: painted), how it lies (salvage_parts.boarded). Three on the
# wall, between the sill's top (0.9) and the sunshade (2.11), onto the wall
# either side; a slanting one nailed over the middle one.
BOARDED_FACADE = [((0.76, 1.87), (2.24, 1.91), 0.15, 2, None),
                  ((0.78, 1.45), (2.22, 1.39), 0.13, None, "split"),
                  ((0.80, 1.06), (2.21, 1.10), 0.12, 0, None),
                  ((0.80, 1.22), (2.20, 1.76), 0.12, 4, "over")]


def window_broken(colour: str):
    name = f"Facade_{colour}_Window_Broken"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = WIN
    box = kit.BoxMesh()
    # The opening's reveals are plaster to the glass; behind it the room is dark.
    box.add((0, 0, 0), (x0, GLASS_Y[1], BAY), plaster)
    box.add((x1, 0, 0), (BAY, GLASS_Y[1], BAY), plaster)
    box.add((x0, 0, 0), (x1, GLASS_Y[1], z0), plaster)
    box.add((x0, 0, z1), (x1, GLASS_Y[1], BAY), plaster)
    box.add((0, GLASS_Y[1], 0), (x0, DEPTH, BAY), plaster, {kit.PX: DARK})
    box.add((x1, GLASS_Y[1], 0), (BAY, DEPTH, BAY), plaster, {kit.NX: DARK})
    box.add((x0, GLASS_Y[1], 0), (x1, DEPTH, z0), plaster, {kit.PZ: DARK})
    box.add((x0, GLASS_Y[1], z1), (x1, DEPTH, BAY), plaster, {kit.NZ: DARK})
    box.add((x0, DEPTH - 0.01, z0), (x1, DEPTH, z1), DARK)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, mullion=True)
    grill(box, x0, x1, z0, z1)
    window_front(box, x0, x1, z0, z1)
    main = box.build(f"{name}_COL", coll)
    glass = salvage.Parts()
    rng = random.Random(f"{colour}glass")
    to3d = lambda x, z, y: Vector((x, y, z))                       # noqa: E731
    left, right = (x0 + 0.05, 1.499, z0 + 0.05, z1 - 0.05), (1.501, x1 - 0.05, z0 + 0.05, z1 - 0.05)   # meet behind the mullion
    for (a, b, c, d), centre, radii, spike in ((left, (1.2, 1.74), (0.13, 0.17), 0.45),
                                               (right, (1.775, 1.47), (0.235, 0.48), 0.55)):
        outer = [(a, c), (b, c), (b, d), (a, d)]
        hole = salvage.jagged_hole(rng, centre, radii, 26, spike)
        salvage.pane(glass, outer, [hole], to3d, GLASS_Y[0], GLASS_Y[1], "glass_night_dark")
    return name, [main, glass.build(f"{name}_Glass", coll)]


# The window air conditioner (bay axes): its body x 1.02..1.64, z 0.94..1.34,
# from just in front of the niche's back (Y 0.149) to 0.28 out of the facade,
# turned 2.5 degrees about its back bottom edge so the outside end sags.
AC_X, AC_Z, AC_Y = (1.02, 1.64), (0.94, 1.34), (0.149, -0.28)
AC_SAG = 2.5
AC_TRANSOM = (1.38, 1.42)


def window_ac(colour: str):
    name = f"Facade_{colour}_Window_AC"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = WIN
    (ax0, ax1), (az0, az1), (ay_in, ay_out) = AC_X, AC_Z, AC_Y
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    w = 0.05
    box.add((x0, 0.10, z0), (x0 + w, 0.14, z1), WOOD)                                # jambs
    box.add((x1 - w, 0.10, z0), (x1, 0.14, z1), WOOD)
    box.add((x0 + w, 0.10, z1 - w), (x1 - w, 0.14, z1), WOOD)                        # head
    box.add((x0 + w, 0.10, AC_TRANSOM[0]), (x1 - w, 0.14, AC_TRANSOM[1]), WOOD)      # transom over the AC
    box.add((1.475, 0.10, AC_TRANSOM[1]), (1.525, 0.14, z1 - w), WOOD)               # mullion above it
    box.add((x0 + w, 0.10, z0), (ax0 - 0.005, 0.12, AC_TRANSOM[0]), SHUTTER)          # boards either side of the AC
    box.add((ax1 + 0.005, 0.10, z0), (x1 - w, 0.12, AC_TRANSOM[0]), SHUTTER)
    box.add((ax0 - 0.005, 0.10, az1 + 0.012), (ax1 + 0.005, 0.12, AC_TRANSOM[0]), SHUTTER)   # clear of its sagged top
    # The grill, cut round the AC: a flat bar over it, the bars above it end there.
    count = int((x1 - x0) / 0.12)
    for i in range(1, count):
        cx = x0 + (x1 - x0) * i / count
        bottom = AC_TRANSOM[0] - 0.02 if ax0 - 0.02 < cx < ax1 + 0.02 else z0
        box.add((cx - 0.006, 0.02, bottom), (cx + 0.006, 0.035, z1), IRON)
    box.add((ax0 - 0.04, 0.015, AC_TRANSOM[0] - 0.035), (ax1 + 0.04, 0.035, AC_TRANSOM[0] - 0.02), IRON)
    rail = z0 + (z1 - z0) / 3
    box.add((x0, 0.015, rail - 0.015), (ax0 - 0.04, 0.02, rail + 0.015), IRON)
    box.add((ax1 + 0.04, 0.015, rail - 0.015), (x1, 0.02, rail + 0.015), IRON)
    box.add((x0, 0.015, z0 + 2 * (z1 - z0) / 3 - 0.015), (x1, 0.02, z0 + 2 * (z1 - z0) / 3 + 0.015), IRON)
    window_front(box, x0, x1, z0, z1)
    for bx in (ax0 + 0.06, ax1 - 0.06):                                              # angle brackets under it
        box.add((bx - 0.025, -0.006, 0.66), (bx + 0.025, 0.0, 0.76), IRON)            # wall plate
    main = box.build(f"{name}_COL", coll)
    # The unit and its brackets, then sagged as one.
    ac = salvage.Parts()
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

    def cube(lo, hi, mat):
        lo, hi = Vector(lo), Vector(hi)
        salvage.obox(ac, (lo + hi) / 2, X, Y, Z, tuple((hi - lo) / 2), mat)

    cube((ax0, ay_out, az0), (ax1, ay_in, az1), AC_CASE)
    cube((ax0 + 0.03, ay_out - 0.004, az0 + 0.03), (ax1 - 0.03, ay_out + 0.01, az1 - 0.03), DARK)   # the coil, set in
    k = 0
    zz = az0 + 0.045
    while zz < az1 - 0.05:                                                           # its grille's bars
        cube((ax0 + 0.035, ay_out - 0.009, zz), (ax1 - 0.035, ay_out - 0.003, zz + 0.008), AC_GRILLE)
        zz += 0.03
        k += 1
    for side, xs in ((-1, ax0), (1, ax1)):                                           # side louvres, outside the wall
        for j in range(5):
            zc = az0 + 0.1 + j * 0.045
            xa, xb = sorted((xs, xs + side * 0.006))
            cube((xa, -0.24, zc), (xb, -0.05, zc + 0.012), AC_CASE)
    cube((ax0 - 0.004, ay_out - 0.004, az0 - 0.004), (ax1 + 0.004, -0.02, az0 + 0.03), AC_GRILLE)   # rusted base pan
    pivot = Vector((0.0, 0.0, az0))
    rot = Matrix.Rotation(math.radians(AC_SAG), 4, "X")                     # +X turn: -Y (outside) end down
    bmesh_xform = Matrix.Translation(pivot) @ rot @ Matrix.Translation(-pivot)
    for v in ac.bm.verts:
        v.co = bmesh_xform @ v.co
    for bx in (ax0 + 0.06, ax1 - 0.06):                                              # brackets: arm under it, strut to the wall
        foot = bmesh_xform @ Vector((bx, -0.27, az0)) - Vector((0.0, 0.0, 0.012))
        arm_root = Vector((bx, -0.001, az0 - 0.012))
        d = (foot - arm_root).normalized()
        salvage.obox(ac, (arm_root + foot) / 2, d, d.cross(X), X, ((foot - arm_root).length / 2, 0.012, 0.014), AC_GRILLE)
        strut_a, strut_b = Vector((bx, -0.003, 0.70)), foot + Vector((0.0, 0.02, -0.008))
        d = (strut_b - strut_a).normalized()
        salvage.obox(ac, (strut_a + strut_b) / 2, d, X.cross(d), X, ((strut_b - strut_a).length / 2, 0.01, 0.012), AC_GRILLE)
    # A rust streak down the wall from its drip, 1.5 mm proud of the plaster.
    salvage.loft(ac, [[Vector((1.53 - w2, -0.0015, z)), Vector((1.53 + w2, -0.0015, z)), Vector((1.53 + w2, -0.0002, z)),
                       Vector((1.53 - w2, -0.0002, z))] for z, w2 in ((0.84, 0.025), (0.6, 0.018), (0.35, 0.008), (0.2, 0.002))],
                 AC_GRILLE)
    ac.merge_into(main)
    glass = kit.BoxMesh().add((x0 + 0.05, GLASS_Y[0], AC_TRANSOM[1]), (x1 - 0.05, GLASS_Y[1], z1 - 0.05),
                              "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


# Louvred shutters (bay axes): two leaves in the opening, behind the grill and
# in front of the frame, Y 0.058..0.097; stiles 4.5 cm, rails 6 / 5 / 9 cm;
# slats 4.4 cm wide, 8 mm thick, 45 degrees (their street edge lower), 4.2 cm
# apart. SHUTTER_GONE: (leaf, slat) missing; SHUTTER_HANGING: fallen out of
# its stile at one end.
SHUTTER_Y = (0.058, 0.097)
SHUTTER_GONE = {(1, 13)}
SHUTTER_HANGING = {(1, 16)}


def window_shuttered(colour: str):
    name = f"Facade_{colour}_Window_Shuttered"
    plaster = f"plaster_ext_{colour.lower()}"
    coll = kit.collection(f"Facade/{colour}")
    x0, x1, z0, z1 = WIN
    box = kit.BoxMesh()
    wall_with_opening(box, plaster, x0, x1, z0, z1, 0.15)
    frame(box, x0, x1, z0, z1, 0.10, 0.14, mullion=True)
    grill(box, x0, x1, z0, z1)
    window_front(box, x0, x1, z0, z1)
    ya, yb = SHUTTER_Y
    leaves = [(x0 + 0.05, 1.497), (1.503, x1 - 0.05)]
    za, zb = z0 + 0.05, z1 - 0.05
    mid = (1.475, 1.525)
    for la, lb in leaves:
        box.add((la, ya, za), (la + 0.045, yb, zb), SHUTTER)                          # stiles
        box.add((lb - 0.045, ya, za), (lb, yb, zb), SHUTTER)
        for r0, r1 in ((za, za + 0.09), (mid[0], mid[1]), (zb - 0.06, zb)):         # rails
            box.add((la + 0.045, ya, r0), (lb - 0.045, yb, r1), SHUTTER)
    main = box.build(f"{name}_COL", coll)
    slats = salvage.Parts()
    X = Vector((1, 0, 0))
    width_dir = Vector((0.0, -math.cos(math.radians(45)), -math.sin(math.radians(45))))
    normal = X.cross(width_dir)
    yc = (ya + yb) / 2
    for li, (la, lb) in enumerate(leaves):
        k = 0
        for zone in ((za + 0.09, mid[0]), (mid[1], zb - 0.06)):
            zc = zone[0] + 0.024
            while zc < zone[1] - 0.02:
                if (li, k) not in SHUTTER_GONE:
                    sa, sb = la + 0.04, lb - 0.04                                       # 5 mm into each stile
                    centre, axis = Vector(((sa + sb) / 2, yc, zc)), X
                    if (li, k) in SHUTTER_HANGING:                                      # out of its left stile, fallen
                        hinge = Vector((sb, yc, zc))
                        free = Vector((la + 0.06, yc - 0.004, zc - 0.07))
                        centre, axis = (hinge + free) / 2, (hinge - free).normalized()
                        sa, sb = 0.0, (hinge - free).length
                    across = axis.cross(normal).normalized()
                    if across.dot(width_dir) < 0:
                        across = -across
                    salvage.obox(slats, centre, axis, across, axis.cross(across), ((sb - sa) / 2, 0.022, 0.004), SHUTTER)
                zc += 0.042
                k += 1
    slats.merge_into(main)
    glass = kit.BoxMesh().add((x0 + 0.05, GLASS_Y[0], z0 + 0.05), (x1 - 0.05, GLASS_Y[1], z1 - 0.05),
                              "glass_night_dark").build(f"{name}_Glass", coll)
    return name, [main, glass]


WINDOW_VARIANTS = [window_boarded, window_broken, window_ac, window_shuttered]


def main() -> None:
    kit.reset_scene()
    pieces = []
    for colour in COLOURS:
        pieces += [window(colour, False), window(colour, True), balcony(colour), door(colour), shop(colour),
                   plain(colour)] + [variant(colour) for variant in WINDOW_VARIANTS]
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
