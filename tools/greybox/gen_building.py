"""Phase 1 greybox of the Part I building: levels/building/building_greybox.tscn
(a sub-scene of levels/part1/part1.tscn, which adds the street, player,
environment and chapter director).

    python tools/greybox/gen_building.py

WARNING: regenerating overwrites edits made to that scene in the editor. Change
the layout here, then regenerate.

Building (decided 2026-11-30): ground + 4 floors + basement, dog-leg stairs,
8 flats per floor (x01-x08; odd = street side, even = opposite), 1.6 m corridor,
1.4 m stair flights, locked grill gate above the 3rd floor.

Godot axes: +X east, +Y up, +Z south (toward the street). Storey n has its floor
surface at y = 3n (n = -1 basement ... 4); slabs are 0.2 m, clear height 2.8 m.

Plan (any floor):
  x -2..0   lift shaft          x 0..3   stair core (lane A x 0..1.4 goes north,
  mid wall x 1.4..1.6, lane B x 1.6..3.0 comes back south)
  corridor z 0..-1.6 from x 0 (stair landing) to x 27 (end window)
  street-side flats (odd) z 0.2..8.2, opposite flats (even) z -1.8..-9.8
  ground floor: lobby instead of x01, open to the corridor; entrance at x 3..5
  yard z 8.4..14.2, compound wall + pedestrian gate at x 3..4, street beyond
"""
import json
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "levels" / "building" / "building_greybox.tscn"

STOREY, T, SLAB = 3.0, 0.2, 0.2
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import text_table as tt  # noqa: E402  (the game's words: story/text/text_table.json)
RISE, RUN = 0.2, 1.0 / 3.0
LANE_A = (0.0, 1.4)
LANE_B = (1.6, 3.0)
CORE_X1 = 3.0
LANDING_Z = -1.6                              # floor landing: z 0..-1.6
FLIGHT1_STEPS, FLIGHT2_STEPS = 7, 6           # 8 + 7 risers = 15 per storey
MID_Z0 = LANDING_Z - FLIGHT1_STEPS * RUN      # -3.933: mid landing starts
MID_Z1 = MID_Z0 - 1.4                         # -5.333
LANE_B_EXT_Z = MID_Z0 + FLIGHT2_STEPS * RUN   # -1.933: top of flight 2
CORE_N = MID_Z1 - T                           # outer face of core north wall
CORR_N = -1.6                                 # corridor north face
END_X = 27.0                                  # corridor end wall (inner face)
SOUTH_FACADE = 8.2                            # inner face of street facade
DOOR_W, DOOR_H = 1.0, 2.1
WIN_W, WIN_H, SILL = 1.2, 1.2, 0.9
FLATS_X = [(0.0, 9.0), (9.0, 15.0), (15.0, 21.0), (21.0, 27.0)]  # per side
DOOR_OFFSET_FROM_EAST = 2.0   # door opening starts 2 m before the flat's east wall
STOREYS = range(-1, 5)        # basement .. 4th floor
CORRIDOR_STOREYS = range(0, 5)
LINING = 0.2          # how deep the corridor walls are lined (see "Narrower corridors")
# Street numbers 1F..4F. Portal cuts are shared with the corridor wall linings.
SIDE_PORTALS = {
    (0, "north"): ((16.9, 18.5), (22.8, 24.4)),
    (1, "north"): ((8.4, 9.85), (10.45, 12.0)),
    (2, "north"): ((8.95, 10.55), (14.45, 15.8)),
    (3, "south"): ((3.2, 4.7), (5.65, 6.95)),
}

L = []          # output lines
subs = []       # sub_resource blocks
ext = {}        # path -> id
nodes = []      # node blocks
_names = {}


def ext_id(kind, path):
    if path not in ext:
        ext[path] = (kind, f"{len(ext) + 1}_{pathlib.Path(path).stem}")
    return ext[path][1]


def uniq(parent, base):
    key = (parent, base)
    _names[key] = _names.get(key, 0) + 1
    return base if _names[key] == 1 else f"{base}{_names[key]}"


def v3(x, y, z):
    return f"Vector3({x:.4g}, {y:.4g}, {z:.4g})"


def node(name, type_, parent, props=(), extra=""):
    head = f'[node name="{name}" type="{type_}" parent="{parent}"{extra}]' if type_ else \
        f'[node name="{name}" parent="{parent}"{extra}]'
    nodes.append("\n".join([head, *props, ""]))


MAT = {k: ext_id("Material", f"res://assets/materials/greybox_{k}.tres") for k in ("prop", "glass")}
# Monsoon-weathered plaster (assets/shaders/weathered_plaster.gdshader, written
# by tools/textures/fetch_polyhaven.py): the same streaked, damp ochre outside
# everywhere; inside, each zone has its own finish. A box's material covers all
# its faces, so a wall between two zones is built as two layers.
#   corridors   grey speckled tiles ("corridor_floor"). Walls: green distemper +
#               teal dado on the ground floor ("wall"); above it one finish per
#               floor, after the owner's reference pictures (CORRIDOR_WALL)
#   stairwell   limewash, Kota-stone treads/risers/landings ("stair_wall", "stair")
#   lobby       cream + red-oxide dado, chip mosaic floor ("lobby_wall", "lobby_floor")
#   flat 307    pale blue distemper, red-oxide floor ("flat_wall", "flat_floor")
#   other flats the player can enter: a wall and a floor finish each (OPTIONAL_FLATS)
#   basement    bare grey cement, worn concrete floor ("basement_wall", "basement_floor")
#   other flats beige tiles ("floor"); roof and lobby ceiling concrete ("ceiling")
MAT.update({k: ext_id("Material", f"res://assets/materials/kit/{f}.tres")
            for k, f in (("wall", "building_wall"), ("floor", "building_floor"), ("ceiling", "building_ceiling"),
                         ("yard", "yard_concrete"), ("compound", "compound_wall"),
                         ("corridor_floor", "corridor_floor"), ("stair_wall", "stair_wall"), ("stair", "stair_stone"),
                         ("lobby_wall", "lobby_wall"), ("lobby_floor", "lobby_floor"), ("flat_wall", "flat_wall"),
                         ("flat_floor", "flat_floor"), ("basement_wall", "basement_wall"),
                         ("basement_floor", "basement_floor"), ("lift_shaft", "basement_wall"),
                         ("duct", "duct_galvanised"))})
# Corridor walls by storey (decided 2 Dec 2026): 1st warm yellow and
# looked-after, 2nd cream over a teal dado and damp, 3rd dark and grimy, 4th
# (behind the grill gate) abandoned blue. Materials: fetch_polyhaven.WEATHERED.
CORRIDOR_WALL = {n: f"corridor{n}" for n in (1, 2, 3, 4)}
MAT.update({key: ext_id("Material", f"res://assets/materials/kit/corridor_wall_{n}.tres")
            for n, key in CORRIDOR_WALL.items()})
# Corridor slabs that differ: the 2nd floor's tiles have water standing on
# them, and the slab over the 2nd floor (the 3rd floor's) is stained through.
CORRIDOR_SLAB = {n: f"corridor_floor{n}" for n in (2, 3)}
MAT.update({key: ext_id("Material", f"res://assets/materials/kit/corridor_floor_{n}.tres")
            for n, key in CORRIDOR_SLAB.items()})
FLAT_307_X = (21.0, 27.0)

# --- Optional flats -------------------------------------------------------------
# Street-side flats the player may walk into besides 307 (owner, 2 Dec 2026;
# docs/interior_expansion_plan.md). 307 keeps its own code further down: it is
# the story flat and nothing about it changes here. The others come from one
# module: floor and ceiling slabs, party walls, partitions, and the room's
# side of the corridor wall and of the street facade. What stands in them
# comes further down ("Inside the optional flats").
#
# Party walls stand on these lines (x of the two faces). At x 9 the wall sits
# on the lobby's east wall, at x 21 it is 307's west wall, so an x03 room is
# 5.8 m wide inside and an x05 room 5.6 m.
PARTY_WALLS = [(9.0, 9.2), (15.0, 15.2), (20.8, 21.0)]     # between bays 0|1, 1|2, 2|3 of FLATS_X
BAY_INSIDE = {1: (9.2, 15.0), 2: (15.2, 20.8)}             # bay -> x of the room's west and east faces
# number -> storey, bay (index in FLATS_X), wall and floor finish (kit
# materials), partitions, and how its door is found:
#   "ajar"       unlocked and standing a hand's width open from the start, so
#                it cannot be taken for a sealed one
#   "chain"      locked, and without a padlock, until the beat that leads to
#                it (CHAIN_DOORS); found standing ajar from then on
#   ("z", x, z0, z1, doorways): a 0.2 m wall along Z from z0 to z1, west face at x
#   ("x", z, x0, x1, doorways): a 0.2 m wall along X from x0 to x1, north face at z
#   A doorway (a, b) is an opening DOOR_H high between a and b along the wall.
# 103: the door opens into a long front room on the east side (x 11.8..15);
#      a kitchen (z 0.2..4) and a bedroom (z 4.2..8.2) open off it to the west.
# 203: a second way into the bedroom opens from the kitchen after the charge.
# 303: over that, with the long partition taken out: one room from the door
#      to the street windows, the kitchen a recess off it (its south wall is
#      all that is left of the plan below). Its slab is 203's ceiling.
# 305: beside 307 and laid out like it: a front room behind the door
#      (z 0.2..4.2) and a bedroom on the street side (z 4.4..8.2).
PLAN_X03 = [("z", 11.6, 0.2, SOUTH_FACADE, [(2.2, 3.2), (5.4, 6.4)]),
            ("x", 4.0, 9.2, 11.6, [])]
PLAN_REPAIR = [PLAN_X03[0], ("x", 4.0, 9.2, 11.6, [(10.4, 11.4)])]
PLAN_303 = PLAN_X03[1:]
PLAN_305 = [("x", 4.2, 15.2, 20.8, [(16.4, 17.4)])]
OPTIONAL_FLATS = {
    "103": {"storey": 1, "bay": 1, "wall": "flat103_wall", "floor": "flat103_floor", "door": "chain",
            "partitions": PLAN_X03},
    "203": {"storey": 2, "bay": 1, "wall": "flat203_wall", "floor": "flat203_floor", "door": "chain",
            "partitions": PLAN_REPAIR},
    "303": {"storey": 3, "bay": 1, "wall": "flat303_wall", "floor": "flat303_floor", "door": "chain",
            "partitions": PLAN_303},
    "305": {"storey": 3, "bay": 2, "wall": "flat305_wall", "floor": "flat305_floor", "door": "chain",
            "partitions": PLAN_305},
}
MAT.update({k: ext_id("Material", f"res://assets/materials/kit/{k}.tres")
            for f in OPTIONAL_FLATS.values() for k in (f["wall"], f["floor"])})
# The plywood screens in the flats (plywood_screen()): old varnished plywood, dulled,
# mapped in world space so that a CSG box of any size takes it unstretched.
MAT["partition"] = ext_id("Material", "res://assets/materials/kit/flat_partition.tres")
# The edge of a closet's middle shelf (中段框, closet_on_west_wall()): varnished wood.
MAT["closet_edge"] = ext_id("Material", "res://assets/materials/kit/wood_dark_varnished.tres")
MAT["rust"] = ext_id("Material", "res://assets/materials/kit/iron_painted_rusty.tres")
MAT["enamel"] = ext_id("Material", "res://assets/materials/kit/metal_paint_worn.tres")
AJAR = 0.12     # share of its full swing that an "ajar" door stands open
# The physical chain of the Japanese conversion (approved 13 Dec 2026, its
# screenplay S3-S8): each flat on the way to 307 opens on the beat that sends
# him there, never on a camcorder flag (Door.unlock_flag; story/story_flags.gd).
# The portrait releases 103. Water from above leads to the relays for 203.
# The knocks and prints lead through 303 and 305. Only with 307's spare key
# and after the hunt can he make the quiet crossing to 307.
CHAIN_DOORS = {"103": "corridor_2_clear", "203": "corridor_3_clear", "303": "riser_knocks_heard",
               "305": "footprints_followed", "307": "corridor_4_clear"}
# The power cut keeps the entrance's auto-lock doors shut and lets him down to
# the generator (S9): the basement and generator-room doors open with it.
BASEMENT_OPENS = "power_out"
# Every flat door that never opens carries a bolt and padlock on its corridor
# side (owner, 2 Dec 2026; Door.padlocked), so it cannot be taken for one that
# does. Except the flats with a lit window (MayaWindowLights in
# levels/part1/part1.tscn): somebody is in, so those doors are locked from
# inside and only say "Locked". [Who is in is undecided; a padlock outside a
# lit flat would say more than has been decided.]
# The Investigation (docs/investigation/01 B4, approved 5 Dec 2026): nobody has
# lived here for years, so no flat's window is lit; every locked flat is padlocked.
LIT_FLATS = ()


# --- Geometry helpers ---------------------------------------------------------

def box(parent, name, x0, x1, y0, y1, z0, z1, mat="wall", exact=False):
    """exact: refuse a box that v3() would round. v3() keeps 4 significant
    digits (up to 5 mm off above 10 m); the optional flats are written exactly."""
    xa, xb = sorted((x0, x1)); ya, yb = sorted((y0, y1)); za, zb = sorted((z0, z1))
    if xb - xa < 1e-4 or yb - ya < 1e-4 or zb - za < 1e-4:
        return
    if exact:
        for v in ((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2, xb - xa, yb - ya, zb - za):
            assert abs(float(f"{v:.4g}") - v) < 1e-9, f"{name}: {v} does not survive v3()'s 4 digits"
    label = uniq(parent, name)
    node(label, "CSGBox3D", parent, [
        f"position = {v3((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2)}",
        f"size = {v3(xb - xa, yb - ya, zb - za)}",
        f'material = ExtResource("{MAT[mat]}")',
    ])
    # Use only solid wall/slab sections, after the doors and windows have
    # been cut. Inset each face so culling never peeks past a jamb.
    sizes = (xb - xa, yb - ya, zb - za)
    if parent.startswith("Geometry/Building/") and mat != "glass" and min(sizes) >= 0.08 and sorted(sizes)[1] >= 1.5:
        sid = "Occlusion_" + uniq("Occlusion", "Box")
        subs.append(f'[sub_resource type="BoxOccluder3D" id="{sid}"]\nsize = {v3(*(s - 0.04 for s in sizes))}\n')
        node("Occlusion", "OccluderInstance3D", f"{parent}/{label}", [f'occluder = SubResource("{sid}")'])


def wall_x(parent, name, x0, x1, y0, y1, z0, z1, openings=(), mat="wall", exact=False):
    """Wall running along X; openings = [(x_a, x_b, y_a, y_b)] cut through it."""
    cursor = x0
    for xa, xb, ya, yb in sorted(openings):
        box(parent, name, cursor, xa, y0, y1, z0, z1, mat, exact)
        box(parent, name + "Below", xa, xb, y0, ya, z0, z1, mat, exact)
        box(parent, name + "Above", xa, xb, yb, y1, z0, z1, mat, exact)
        cursor = xb
    box(parent, name, cursor, x1, y0, y1, z0, z1, mat, exact)


def wall_z(parent, name, z0, z1, y0, y1, x0, x1, openings=(), mat="wall", exact=False):
    """Wall running along Z; openings = [(z_a, z_b, y_a, y_b)] (z_a > z_b ok)."""
    lo, hi = sorted((z0, z1))
    cursor = lo
    for za, zb, ya, yb in sorted((min(a, b), max(a, b), c, d) for a, b, c, d in openings):
        box(parent, name, x0, x1, y0, y1, cursor, za, mat, exact)
        box(parent, name + "Below", x0, x1, y0, ya, za, zb, mat, exact)
        box(parent, name + "Above", x0, x1, yb, y1, za, zb, mat, exact)
        cursor = zb
    box(parent, name, x0, x1, y0, y1, cursor, hi, mat, exact)


node("Geometry", "Node3D", ".")

# ONE root solid for the whole building. Separate root solids are not merged,
# so wherever two of them touch (a basement wall top in the ground-floor
# surface, a storey's walls in the slab above) both surfaces get drawn in the
# same plane and z-fight. Storeys are nested combiners inside the root: they
# keep the editor tree organised but are unioned into one mesh/collider.
node("Building", "CSGCombiner3D", "Geometry", ["use_collision = true"])


def combiner(name, parent="Geometry/Building"):
    node(name, "CSGCombiner3D", parent)
    return f"{parent}/{name}"


# --- Dialogue -------------------------------------------------------------------
LINES = {}


def line(key, text, speaker="", duration=0.0, delay=0.0):
    LINES[key] = (text, speaker, duration, delay)
    return key


def line_array(*keys):
    lid = ext_id("Script", "res://story/dialogue_line.gd")
    inner = ", ".join(f'SubResource("Line_{k}")' for k in keys)
    return f'Array[ExtResource("{lid}")]([{inner}])'


# Owner, 5 Dec 2026: "we have way too many dialogues we should reduce it" (chose
# "Heavy: cut 25"). Cut here: "Some security...", "You're kidding me...", "What?", "Who the hell locked this?",
# "Oh, you've got to be kidding me.", "That's Puja! I need to hurry!", "No way...".
# S2: his call into the lobby (text table line.he.anyone_here; the English
# subtitle of a Japanese line whose voice comes in M6).
line("lobby_0", "Excuse me... is anyone here?", duration=2.0)
# Scene 4 of the script: "The lift is waiting on the third floor, but the power
# is still out." Said the first time the 3rd floor's lift gate is tried.
line("lift3_0", tt.en("line.he.no_power"))
# Scene 6 of the script: the generator-room door in the basement is locked.
line("gen_locked_1", "Where the hell is the key?", delay=0.3)
# Scene 7 of the script: the main gate, locked from inside. Owner, 3 Dec 2026:
# it slams shut when he finds the guard dead; he says these when he tries it.
line("gate_locked_1", "I came through here. It was open.", delay=0.3)
line("cut_0", "[The lights click off]", duration=1.6, delay=0.2)
line("cut_2", "Third floor. Great.")
line("scream_0", "HELP!", speaker="Puja (distant)", duration=1.6)
line("scream_1", "Pu... Puja?", delay=0.5)
line("door_0", "[Screaming from inside 307. A man is laughing.]", duration=3.0)
line("locked_0", "PUJA! OPEN THE DOOR! IT'S ME!", duration=2.2)
line("neck_1", "Why is this here?", delay=0.3)

# --- Building -------------------------------------------------------------------

def flat_door_x(flat):
    return flat[1] - DOOR_OFFSET_FROM_EAST, flat[1] - DOOR_OFFSET_FROM_EAST + DOOR_W


def flat_at(n, bay):
    """Number of the flat the player can enter in that bay of storey n, or None."""
    if (n, bay) == (3, 3):
        return "307"
    return next((num for num, f in OPTIONAL_FLATS.items() if (f["storey"], f["bay"]) == (n, bay)), None)


def flat_slab_x(n, bay):
    """x range of the slab piece of an optional flat's bay at storey n (its
    floor, or the ceiling of the flat below): the room and its east wall, and
    its west wall too unless something lies there already (the lobby's ceiling
    on the 1st floor, the slab of a flat to its west). 307's own slabs reach
    under the wall at x 21."""
    west, east = PARTY_WALLS[bay - 1], PARTY_WALLS[bay]
    covered = (n == 1 and bay == 1) or flat_at(n, bay - 1) or flat_at(n - 1, bay - 1)
    return (west[1] if covered else west[0]), (east[0] if bay == 2 and n in (3, 4) else east[1])


# The lift shaft: x -2..0 between z 0 and -1.6 inside its walls, lined with
# 1 cm of bare cement (the basement's finish); a pit 1.2 m deep under the basement doorway.
SHAFT_LINING = 0.01
PIT_DEPTH = 1.2


def shaft_lining(g, y0, y1, door):
    """Bare concrete on the inside of the lift shaft between y0 and y1, on its
    four walls (with the landing doorway cut through the east one)."""
    inner_w, inner_e = -2.0 + T, -T
    box(g, "LiftLiningWest", inner_w, inner_w + SHAFT_LINING, y0, y1, 0.0, CORR_N, "lift_shaft")
    box(g, "LiftLiningSouth", inner_w, inner_e, y0, y1, 0.0, -SHAFT_LINING, "lift_shaft")
    box(g, "LiftLiningNorth", inner_w, inner_e, y0, y1, CORR_N + SHAFT_LINING, CORR_N, "lift_shaft")
    openings = [(-0.3, -1.3, y0, y0 + DOOR_H)] if door else []
    wall_z(g, "LiftLiningEast", 0.0, CORR_N, y0, y1, inner_e - SHAFT_LINING, inner_e, openings, "lift_shaft")


ramps = []      # (name, lane, start_z, dir, base_y, risers)
doors = []      # (name, label, hinge(x,y,z), yaw, open_angle, props)
plates = []     # enamel number plates: (words, the wall point behind its middle, yaw)


# Japanese numbering (decision D3 of the Japanese conversion, approved
# 13 Dec 2026): the ground floor is 1F, so every flat is shown one floor up
# (the story's 307 reads 407; the ground floor's G-2..G-8 read 102..108). Only
# what is painted changes: node names, tables and story flags keep the
# building's own numbers (Door_307 is the door that reads 407).
def shown_number(label: str) -> str:
    if label.startswith("G-"):
        return f"10{label[2:]}"
    return f"{int(label[0]) + 1}{label[1:]}"


def shown_floor(storey: int) -> str:
    return f"{tt.ja('sign.basement')} B1" if storey < 0 else f"{storey + 1}F"


street_windows = []     # (storey, bay, centre x, sill y): a window unit in each (see "Street windows")


# --- Flats nobody enters ---------------------------------------------------------
# Owner, 3 Dec 2026: from the yard, the street-side windows of G-3, G-5 and the
# rest looked into the empty shell behind the facade: no flats are built there,
# and above the ground floor not even floors, so a window looked into a hollow
# up to the roof. Every bay with no room in it (no flat the player enters, not
# the lobby) is now closed as a dark, empty flat: a floor slab where nothing
# else supplies one, and a party wall wherever both sides are such flats (a
# room builds its own). The windows of these flats have their curtains drawn
# (see "Street windows"); the three with a lit window keep their glowing
# stand-in (MayaWindowLights in levels/part1/part1.tscn), now inside a room of
# their own. building_test checks that every street window looks into a closed room.
def room_at(n, bay):
    """A room the player can be in behind this bay's windows (lobby or a flat)."""
    return (n == 0 and bay == 0) or flat_at(n, bay)


def slab_supplied(n, bay):
    """Something already builds the floor of this bay at storey n (n >= 1): the
    lobby's ceiling, a flat's own floor, or the ceiling of a flat below it."""
    return (n == 1 and bay == 0) or flat_at(n, bay) or flat_at(n - 1, bay)


def bay_x(bay):
    """x from the west wall's line to the east wall's line of a street bay (the
    party walls included, as a slab under them)."""
    return (0.0 if bay == 0 else PARTY_WALLS[bay - 1][0]), (END_X if bay == len(FLATS_X) - 1 else PARTY_WALLS[bay][1])


def lit_bay(n, bay):
    """A flat with a lit window (LIT_FLATS): 105 is storey 1, bay 2 (x05)."""
    return any(int(num[0]) == n and (int(num[1:]) - 1) // 2 == bay for num in LIT_FLATS)


# --- The flooded generator room (The Investigation, Scene 10) ---------------------
# Owner, 6 Dec 2026: "the generator room need to be kinda submerged in water
# and larger with fog ... footsteps here and there". Of three layouts he chose
# the long flooded hall: behind the door in the basement hall's east wall a
# landing, five steps down between two walls into shin-deep water (30 cm),
# and a hall 24 x 12 m that runs on past the building's own east wall, under
# the ground (the screenplay's "bigger inside than the building allows").
# Two rows of columns, pipes and a cable tray overhead, low fog over the
# water, thicker toward the far end, where the generator stands on a dry
# plinth against the east wall, two steps up out of the water. The water, the
# fog, his wading and the steps in the water that nobody takes are
# props/water/flood_room.tscn (Building/FloodRoom). Its tubes are on the
# generator's circuit: dark until it runs (FLOOR_LIGHTS, GEN_LAMPS).
# Under the building the ground slab is its ceiling; past it, its own slab.
# Its steps have 30 cm treads (the building's are 1/3 m), so that every edge
# is a whole millimetre.
GEN_X0, GEN_X1 = 21.2, 45.2               # inside faces: west wall (the hall's east wall), east wall
GEN_Z0, GEN_Z1 = -8.0, 4.0                # inside faces: north wall, south wall
GEN_FLOOR = -STOREY - 5 * RISE            # -4.0: five risers under the hall's floor
GEN_CEIL = -SLAB                          # -0.2: 3.8 m clear over the floor
GEN_WATER = 0.3                           # its depth (owner: shin-deep)
GEN_RUN = 0.3                             # tread depth of its steps
GEN_LANDING_X = 22.6                      # the landing behind the door: x 21.2..22.6
GEN_STAIR_Z = (-3.2, -0.8)                # the steps, between their walls' inside faces
GEN_STEP_X = GEN_LANDING_X + 4 * GEN_RUN  # 23.8: the front of the lowest step
GEN_PLINTH = (40.4, GEN_X1, -4.0, 0.0)    # x0, x1, z0, z1: against the east wall
GEN_PLINTH_TOP = GEN_FLOOR + 2 * RISE     # -3.6: 10 cm over the water
GEN_COLUMN = 0.45                         # square columns, two rows of four
GEN_COLUMNS = [(x, z) for x in (27.0, 31.0, 35.0, 39.0) for z in (-5.0, 1.0)]
GENERATOR_AT = (42.8, GEN_PLINTH_TOP, -2.0)   # its middle; long along the room, its panel to the south
# The fittings down its middle (x): one burns steady, one is spent, one
# stutters, one hangs from one end with a spent tube.
GEN_LAMPS = ((25.0, "steady"), (30.0, "dead"), (35.0, "stutter"), (40.0, "hanging_dead"))
MAT["flood"] = ext_id("Material", "res://assets/materials/kit/flood_concrete.tres")
MAT["flood_column"] = ext_id("Material", "res://assets/materials/kit/flood_column.tres")
GEN_CROSS = (26.1, 32.6, 37.9)
GEN_LEAKS = [(GEN_CROSS[0], -0.94, -1.35), (GEN_CROSS[1], -0.94, -3.85), (GEN_CROSS[2], -0.94, -0.55)]


def rail(g, name, x, y, z, length, radius, angle=0.0, mat="rust"):
    node(uniq(g, name), "CSGCylinder3D", g, [
        f"position = Vector3({x:.6f}, {y:.6f}, {z:.6f})", f"rotation = Vector3({angle:.7f}, 0, 0)",
        f"radius = {radius}", f"height = {length:.6f}", "sides = 16", f'material = ExtResource("{MAT[mat]}")'])


def handrail(g, wall, side, first_y, first_z, direction, treads):
    # The return bends stop short of both corners of the centre partition.
    x = wall + 0.105 * side
    slope = math.atan2(direction * RUN, RISE)
    length = math.hypot(RUN, RISE) * treads - 0.16
    y, z = first_y + 0.9 + RISE * treads / 2, first_z + direction * RUN * treads / 2
    rail(g, "Handrail", x, y, z, length, 0.026, slope, "enamel")
    for offset in (-0.46, 0.0, 0.46):
        by, bz = y + math.cos(slope) * length * offset, z + math.sin(slope) * length * offset
        box(g, "RailBracket", wall - side * 0.01, x, by - 0.017, by + 0.017, bz - 0.018, bz + 0.018, "rust")
        box(g, "RailFoot", wall, wall + side * 0.014, by - 0.067, by + 0.067, bz - 0.044, bz + 0.044, "enamel")


# --- Air ducts (owner, 23 Dec 2026: "we can introduce some vents to the game which
# helps the player to access some parts of the game") -------------------------------
# Sheet-metal ducts in the void north of the corridors, wide enough to crawl
# (Player.crawl). Two of them:
#   STORE  from the repair bay on 3F round the back of the corridor, past a
#          louvre that looks out at the stair breaker, into a store that has no
#          other way in: the one behind the padlocked door that reads 306
#          (Door_206). The breaker's spare fuse is kept there.
#   SHAFT  from under a grating in the repair bay's floor down to 2F and out
#          through the laundry's east wall: the way out when the thing from 407
#          stands in his way (S8b).
# Their covers are props/vent/vent.tscn (VENTS, further down).
DUCT_SILL, DUCT_W, DUCT_H, DUCT_T = 0.12, 0.80, 0.72, 0.04
LOUVRE = (17.3, 17.9, 0.20, 0.62)                          # x0, x1, and up from 3F's floor
HATCH = (14.5, 15.3, -5.3, -4.5)                           # x0, x1, z0, z1 in the repair bay's floor
STORE = (18.3, 21.4, -4.9)                                 # x of its west and east faces, z of its back one
STORE_RACK = (20.72, -4.9 + 0.02 + 0.25)                   # its steel shelves' middle (x, z)
# Inside plans (x0, x1, z0, z1), end to end; an end that opens into a room
# stands 12 mm proud of that room's wall.
DUCT_STORE = ((16.138, 17.6, -4.3, -3.5), (16.8, 17.6, -4.3, -2.0), (16.8, 18.312, -2.8, -2.0))
DUCT_SHAFT = ((13.0, 15.3, -5.3, -4.5), (13.0, 13.8, -5.3, -3.9), (12.238, 13.8, -4.7, -3.9))
DUCT_MOUTHS = {(1, "bay_east"): (-4.7, -3.9), (2, "bay_east"): (-4.3, -3.5), (2, "store_west"): (-2.8, -2.0)}


def duct_opening(n, key):
    """The hole a duct leaves in a wall along Z: a centimetre smaller all round
    than the sheet metal, which is let into it."""
    if (n, key) not in DUCT_MOUTHS:
        return []
    a, b = DUCT_MOUTHS[(n, key)]
    y = n * STOREY + DUCT_SILL
    return [(a - 0.02, b + 0.02, y - 0.02, y + DUCT_H + 0.02)]


def duct(g, name, solids, hollows):
    """A combiner of its own: the outside solid, then the inside taken out of
    it. Each is (x0, x1, y0, y1, z0, z1)."""
    path = f"{g}/{name}"
    node(name, "CSGCombiner3D", g)
    for label, boxes, cut in (("Sheet", solids, False), ("Inside", hollows, True)):
        for x0, x1, y0, y1, z0, z1 in boxes:
            node(uniq(path, label), "CSGBox3D", path, [
                f"position = Vector3({(x0 + x1) / 2:.4f}, {(y0 + y1) / 2:.4f}, {(z0 + z1) / 2:.4f})",
                f"size = Vector3({x1 - x0:.4f}, {y1 - y0:.4f}, {z1 - z0:.4f})",
                *(["operation = 2"] if cut else []), f'material = ExtResource("{MAT["duct"]}")'])


def ducts(g, n, y):
    """The sheet metal on storey n (1: under the shaft; 2: to the store)."""
    y0, y1 = y + DUCT_SILL, y + DUCT_SILL + DUCT_H
    t = DUCT_T
    if n == 2:
        a, b, c = DUCT_STORE
        lx0, lx1, ly0, ly1 = LOUVRE
        south, face = c[3], CORR_N + LINING                       # the duct's south side, the corridor's face
        duct(g, "DuctStore",
             [(a[0], a[1] + t, y0 - t, y1 + t, a[2] - t, a[3] + t), (b[0] - t, b[1] + t, y0 - t, y1 + t, b[2] - t, b[3] + t),
              (c[0] - t, c[1], y0 - t, y1 + t, c[2] - t, c[3] + t),
              (lx0 - t, lx1 + t, y + ly0 - t, y + ly1 + t, south, face)],
             [(a[0] - 0.1, a[1], y0, y1, a[2], a[3]), (b[0], b[1], y0, y1, b[2], b[3]),
              (c[0], c[1] + 0.1, y0, y1, c[2], c[3]),
              (lx0, lx1, y + ly0, y + ly1, south - 0.1, face + 0.1)])
    else:
        a, b, c = DUCT_SHAFT
        hx0, hx1, hz0, hz1 = HATCH
        top = y + STOREY - SLAB
        duct(g, "DuctShaft",
             [(a[0] - t, a[1] + t, y0 - t, y1 + t, a[2] - t, a[3] + t), (b[0] - t, b[1] + t, y0 - t, y1 + t, b[2] - t, b[3] + t),
              (c[0], c[1] + t, y0 - t, y1 + t, c[2] - t, c[3] + t),
              (hx0 - t, hx1 + t, y0 - t, top + 0.03, hz0 - t, hz1 + t)],     # let into the slab over it
             [(a[0], a[1], y0, y1, a[2], a[3]), (b[0], b[1], y0, y1, b[2], b[3]),
              (c[0] - 0.1, c[1], y0, y1, c[2], c[3]), (hx0, hx1, y0, top + 0.1, hz0, hz1)])


def louvre_hole(y):
    """The louvre's hole through 3F's north wall and its lining (as duct_opening())."""
    x0, x1, y0, y1 = LOUVRE
    return x0 - 0.02, x1 + 0.02, y + y0 - 0.02, y + y1 + 0.02


def store_306(g, y, finish):
    """The store behind Door_206: its three walls (the corridor's own is the
    fourth), bare; the slabs under and over it are the storeys'."""
    west, east, back = STORE
    cap = y + STOREY - SLAB
    wall_z(g, "StoreWest", CORR_N - T, back - T, y, cap, west - T, west, duct_opening(2, "store_west"), "basement_wall")
    box(g, "StoreEast", east, east + T, y, cap, back - T, CORR_N - T, "basement_wall")
    box(g, "StoreBack", west, east, y, cap, back - T, back, "basement_wall")


def side_rooms(g, n, y, finish):
    """The north side was a shell. These are enclosed extensions, with a
    slab under each room and one over it, not doorways into the shell."""
    cap = y + STOREY - SLAB
    if n < 3:
        west, east, back = ((16.7, 24.6, -5.0), (8.15, 12.25, -5.65), (8.55, 16.15, -5.95))[n]
        box(g, "BaySide", west - T, west, y, cap, back - T, CORR_N - T, finish)
        wall_z(g, "BaySide", back - T, CORR_N - T, y, cap, east, east + T, duct_opening(n, "bay_east"), finish)
        box(g, "BayBack", west, east, y, cap, back - T, back, finish)
        box(g, "BayBase", west, east, y, y + 0.13, back, back + 0.016, "stair")
        box(g, "BayCap", west, east, cap - 0.16, cap, back, back + 0.11, "basement_wall")
    for a, b in SIDE_PORTALS[n, "south" if n == 3 else "north"]:
        mat = "partition" if n in (1, 3) else "enamel"
        z0, z1 = (-0.028, 0.23) if n == 3 else (-1.83, -1.57)
        for x in (a, b):
            box(g, "Jamb", x - 0.028, x + 0.028, y, y + 2.32, z0, z1, mat)
        box(g, "Transom", a - 0.045, b + 0.045, y + 2.29, y + 2.39, z0 - 0.012, z1 + 0.012, mat)
    if n == 0:
        # The service passage behind 106. The direct lobby hall stays open.
        box(g, "MeterBank", 18.6, 22.6, y, cap, -3.06, -1.8, "basement_wall")
        box(g, "BusDuct", 18.6, 22.6, 2.13, 2.29, -3.17, -3.06, "rust")
        for i in range(6):
            x = 19.0 + 0.64 * i
            box(g, "Meter", x - 0.28, x + 0.28, 0.87, 1.8, -3.19, -3.06, "enamel")
            box(g, "MeterLid", x - 0.25, x + 0.25, 0.9, 1.77, -3.21, -3.19, "rust")
            rail(g, "Conduit", x, 1.97, -3.12, 0.37, 0.024, mat="enamel")
    elif n == 1:
        # The family wing turns round the old riser. A second route through
        # the utility room passes behind the freestanding cupboard wall.
        box(g, "FamilyReturn", 9.96, 10.22, y, cap, -1.8, 0.0, finish)
        box(g, "LaundryIsland", 9.78, 10.62, y, cap, -4.16, -3.15, "flat103_wall")
        for x in (9.81, 10.59):
            box(g, "LaundryStile", x - 0.05, x + 0.05, y, cap, -4.19, -3.12, "partition")
        for h in (0.1, 0.92, 2.16, 2.6):
            box(g, "LaundryRail", 9.77, 10.63, y + h, y + h + 0.07, -4.21, -3.1, "partition")
        for i in range(10):
            x = 9.9 + i * 0.066
            box(g, "LaundryLouvre", x, x + 0.025, y + 0.96, y + 2.19, -4.18, -3.13, "partition")
    elif n == 2:
        # Staggered walls around the condemned wet bay. 303 is now reached
        # from the east; its kitchen and bedroom have their own cut-through.
        box(g, "WetReturn", 10.86, 11.06, y, cap, -4.16, 0.0, finish)
        box(g, "WetPier", 13.58, 13.86, y, cap, -5.95, -3.7, "basement_wall")
        box(g, "WetDuct", 12.75, 14.35, y, cap, -2.03, -1.8, "basement_wall")
        for x, r in ((13.04, 0.045), (13.26, 0.078), (14.04, 0.057)):
            rail(g, "Feed", x, y + 1.4, -2.15, 2.82, r)
            for h in (0.24, 1.63, 2.42):
                rail(g, "FeedUnion", x, y + h, -2.15, 0.09, r + 0.021, mat="enamel")
        for h in (0.55, 2.15):
            box(g, "PipeRack", 12.86, 14.23, y + h, y + h + 0.06, -2.12, -2.03, "rust")
    elif n == 3:
        # 401 has been cut into a dogleg and a concealed return behind a
        # full-height screen. The straight fire door slides into the spine.
        for x in (1.1, 8.65):
            box(g, "WestWingSide", x, x + T, y, cap, 0.2, 5.72, finish)
        box(g, "WestWingBack", 1.3, 8.65, y, cap, 5.52, 5.72, finish)
        box(g, "WestWingSpine", 5.12, 5.38, y, cap, 0.0, 1.94, finish)
        box(g, "FireDoorHead", 5.12, 5.38, y + 2.15, cap, -1.6, 0.0, finish)
        box(g, "HiddenReturn", 2.72, 7.21, y, cap, 3.43, 3.65, "partition")
        for x in (2.76, 3.63, 4.52, 5.43, 6.31, 7.17):
            box(g, "ScreenPost", x - 0.05, x + 0.05, y, cap, 3.38, 3.7, "closet_edge")
        for h in (0.05, 0.91, 2.24):
            box(g, "ScreenBatten", 2.72, 7.21, y + h, y + h + 0.085, 3.395, 3.69, "closet_edge")
        for x in (5.12, 5.38):
            box(g, "FireDoorStop", x - 0.03, x + 0.03, y, y + 2.21, -0.04, 0.15, "enamel")
        # A short return wall makes the space beside the TV a separate alcove.
        box(g, "TVReturn", 23.84, 24.0, y, cap, 3.06, 4.2, "flat_wall")


def flooded_generator_room(g):
    """Its shell, steps, plinth and columns, in the basement's solid (g)."""
    box(g, "GenRoomFloor", GEN_X0, GEN_X1 + T, GEN_FLOOR - SLAB, GEN_FLOOR, GEN_Z0 - T, GEN_Z1 + T, "basement_floor")
    box(g, "GenRoomNorthWall", GEN_X0, GEN_X1 + T, GEN_FLOOR - SLAB, 0.0, GEN_Z0 - T, GEN_Z0, "flood")
    box(g, "GenRoomSouthWall", GEN_X0, GEN_X1 + T, GEN_FLOOR - SLAB, 0.0, GEN_Z1, GEN_Z1 + T, "flood")
    box(g, "GenRoomEastWall", GEN_X1, GEN_X1 + T, GEN_FLOOR - SLAB, 0.0, GEN_Z0 - T, GEN_Z1 + T, "flood")
    # Its ceiling where the ground floor's slabs are not (they reach x 27.2
    # and, north of the corridor, z -6.2).
    # Its top is the ground outside (the side yard east of the building and
    # the strip north of it): the slab's top 5 cm is yard, the rest ceiling
    # (one combiner, so the two are one solid).
    for part, (y0, y1, mat) in (("", (GEN_CEIL, -0.05, "ceiling")), ("Top", (-0.05, 0.0, "yard"))):
        box(g, f"GenRoomCeiling{part}", END_X + T, GEN_X1 + T, y0, y1, GEN_Z0 - T, GEN_Z1 + T, mat)
        box(g, f"GenRoomCeilingNorth{part}", 21.0, END_X + T, y0, y1, GEN_Z0 - T, -6.2, mat)
    # The landing behind the door, level with the hall, and the five steps
    # down to the floor between two walls that open onto the room.
    box(g, "GenLanding", GEN_X0, GEN_LANDING_X, GEN_FLOOR, -STOREY, *GEN_STAIR_Z, "basement_floor")
    for i in range(1, 5):
        box(g, "GenStep", GEN_STEP_X - i * GEN_RUN, GEN_STEP_X - (i - 1) * GEN_RUN, GEN_FLOOR, GEN_FLOOR + RISE * i,
            *GEN_STAIR_Z, "basement_floor")
    box(g, "GenStairWallNorth", GEN_X0, GEN_STEP_X, GEN_FLOOR, GEN_CEIL, GEN_STAIR_Z[0] - T, GEN_STAIR_Z[0], "flood")
    box(g, "GenStairWallSouth", GEN_X0, GEN_STEP_X, GEN_FLOOR, GEN_CEIL, GEN_STAIR_Z[1], GEN_STAIR_Z[1] + T, "flood")
    ramps.append(("Ramp_GenRoomSteps", GEN_STAIR_Z, GEN_STEP_X, -1, GEN_FLOOR, 5, {"axis": "x", "run": GEN_RUN}))
    # The plinth, and one step up onto it along its west side.
    px0, px1, pz0, pz1 = GEN_PLINTH
    box(g, "GenPlinth", px0, px1, GEN_FLOOR, GEN_PLINTH_TOP, pz0, pz1, "basement_floor")
    box(g, "GenPlinthStep", px0 - GEN_RUN, px0, GEN_FLOOR, GEN_FLOOR + RISE, pz0, pz1, "basement_floor")
    ramps.append(("Ramp_GenPlinth", (pz0, pz1), px0 - GEN_RUN, 1, GEN_FLOOR, 2, {"axis": "x", "run": GEN_RUN}))
    # Extrude one rounded-square profile: 45 mm eased corners, with the
    # same 450 mm flats and real curved collision on all eight columns.
    radius = 0.045
    inset = GEN_COLUMN / 2 - radius
    profile = []
    for quadrant, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(5):
            angle = (quadrant + i / 4) * math.pi / 2
            profile.extend((sx * inset + radius * math.cos(angle), sz * inset + radius * math.sin(angle)))
    for cx, cz in GEN_COLUMNS:
        node(uniq(g, "GenColumn"), "CSGPolygon3D", g, [
            f"position = {v3(cx, GEN_FLOOR, cz)}", f"rotation = Vector3({math.pi / 2:.9f}, 0, 0)",
            "polygon = PackedVector2Array(" + ", ".join(f"{p:.7g}" for p in profile) + ")",
            f"depth = {GEN_CEIL - GEN_FLOOR:g}", f'material = ExtResource("{MAT["flood_column"]}")'])


for n in STOREYS:
    y = n * STOREY
    tag = {-1: "Basement", 0: "Ground"}.get(n, f"Floor{n}")
    g = combiner(tag)

    # Floor slabs (the slab of storey n is the ceiling of storey n-1).
    box(g, "LandingSlab", -T, CORE_X1, y - SLAB, y, 0.2, LANDING_Z, "stair")
    box(g, "LaneBExt", LANE_B[0], LANE_B[1], y - SLAB, y, LANDING_Z, LANE_B_EXT_Z, "stair")
    if n == -1:
        box(g, "CoreFloor", 0, CORE_X1, y - SLAB, y, LANDING_Z, MID_Z1, "basement_floor")
        box(g, "HallFloor", CORE_X1, 21.2, y - SLAB, y, 2.2, -6.2, "basement_floor")
    elif n == 0:
        # The ground slab is also the basement hall's ceiling. Lobby (open to
        # the corridor west of x 9), corridor, and the ground-floor flats.
        box(g, "GroundSlabLobby", CORE_X1, 9.0, y - SLAB, y, SOUTH_FACADE + T, 0.0, "lobby_floor")
        box(g, "GroundSlabCorridor", CORE_X1, END_X + T, y - SLAB, y, 0.0, CORR_N - T, "corridor_floor")
        box(g, "GroundSlabFlats", 9.0, END_X + T, y - SLAB, y, SOUTH_FACADE + T, 0.0, "floor")
        box(g, "GroundSlabNorth", CORE_X1, END_X + T, y - SLAB, y, CORR_N - T, -6.2, "floor")
        box(g, "GroundSlabWest", -T, CORE_X1, y - SLAB, y, SOUTH_FACADE + T, 0.2, "lobby_floor")
    else:
        box(g, "CorridorSlab", CORE_X1, END_X + T, y - SLAB, y, 0.2, CORR_N - T,
            CORRIDOR_SLAB.get(n, "corridor_floor"))
        if n <= 3:
            finish, (hx0, hx1, hz0, hz1) = CORRIDOR_SLAB.get(n, "corridor_floor"), HATCH
            if n == 2:                                       # the shaft's hole in the repair bay's floor
                box(g, "ServiceSlab", CORE_X1 + T, hx0, y - SLAB, y, -6.2, CORR_N - T, finish)
                box(g, "ServiceSlab", hx1, END_X + T, y - SLAB, y, -6.2, CORR_N - T, finish)
                box(g, "ServiceSlab", hx0, hx1, y - SLAB, y, -6.2, hz0, finish)
                box(g, "ServiceSlab", hx0, hx1, y - SLAB, y, hz1, CORR_N - T, finish)
            else:
                box(g, "ServiceSlab", CORE_X1 + T, END_X + T, y - SLAB, y, -6.2, CORR_N - T, finish)
        if n == 1:
            box(g, "LobbyCeiling", -T, 9.0 + T, y - SLAB, y, 0.2, SOUTH_FACADE + T, "ceiling")
        if n in (3, 4):  # 307's floor and ceiling
            box(g, "Flat307Slab", 21.0 - T, END_X + T, y - SLAB, y, 0.2, SOUTH_FACADE + T, "flat_floor")
        # Optional flats: the floor of one on this storey; the ceiling over one
        # on the storey below, unless a flat above it supplies that.
        for num, f in OPTIONAL_FLATS.items():
            if f["storey"] == n:
                piece = "Slab"
            elif f["storey"] == n - 1 and not flat_at(n, f["bay"]):
                piece = "Ceiling"
            else:
                continue
            sx0, sx1 = flat_slab_x(n, f["bay"])
            box(g, f"Flat{num}{piece}", sx0, sx1, y - SLAB, y, 0.2, SOUTH_FACADE + T, f["floor"], exact=True)

    # Stair core walls (every storey, full height).
    top = y + STOREY
    core = "basement_wall" if n == -1 else "stair_wall"
    lift_door = [(-0.3, -1.3, y, y + DOOR_H)]
    wall_z(g, "CoreWestWall", 0.2, CORE_N, y, top, -T, 0.0, lift_door, core)
    box(g, "CoreNorthWall", -T, CORE_X1 + T, y, top, MID_Z1, CORE_N, core)
    box(g, "CoreEastWall", CORE_X1, CORE_X1 + T, y, top, CORR_N, CORE_N, core)
    if n < 4:
        box(g, "MidWall", LANE_A[1], LANE_B[0], y, top, LANDING_Z, MID_Z0, core)

    # Lift shaft (x -2..0): its walls, bare concrete inside, and under the
    # basement the pit. The gates, the car and what moves it are placed
    # further down ("The lift").
    box(g, "LiftShaftWest", -2.0, -2.0 + T, y, top, 0.2, CORR_N - T, core)
    box(g, "LiftShaftSouth", -2.0, -T, y, top, 0.0, 0.2, core)
    box(g, "LiftShaftNorth", -2.0, -T, y, top, CORR_N, CORR_N - T, core)
    shaft_lining(g, y, top, door=True)
    if n == -1:
        pit = y - PIT_DEPTH
        box(g, "LiftPitWest", -2.0, -2.0 + T, pit - SLAB, y, 0.2, CORR_N - T, "lift_shaft")
        box(g, "LiftPitSouth", -2.0 + T, 0.0, pit - SLAB, y, 0.0, 0.2, "lift_shaft")
        box(g, "LiftPitNorth", -2.0 + T, 0.0, pit - SLAB, y, CORR_N, CORR_N - T, "lift_shaft")
        box(g, "LiftPitEast", -T, 0.0, pit - SLAB, y - SLAB, 0.0, CORR_N, "lift_shaft")
        box(g, "LiftPitFloor", -2.0 + T, -T, pit - SLAB, pit, 0.0, CORR_N, "basement_floor")
        shaft_lining(g, pit, y, door=False)

    # Stairs up from this storey (not above the 4th floor).
    if n < 4:
        for i in range(1, FLIGHT1_STEPS + 1):
            t = y + RISE * i
            box(g, "StepA", LANE_A[0], LANE_A[1], t - 0.35, t,
                LANDING_Z - (i - 1) * RUN, LANDING_Z - i * RUN, "stair")
        box(g, "MidLanding", 0, CORE_X1, y + 1.6 - SLAB, y + 1.6, MID_Z0, MID_Z1, "stair")
        for j in range(1, FLIGHT2_STEPS + 1):
            t = y + 1.6 + RISE * j
            box(g, "StepB", LANE_B[0], LANE_B[1], t - 0.35, t,
                MID_Z0 + (j - 1) * RUN, MID_Z0 + j * RUN, "stair")
        ramps.append((f"Ramp_{tag}_A", LANE_A, LANDING_Z, -1, y, FLIGHT1_STEPS + 1))
        ramps.append((f"Ramp_{tag}_B", LANE_B, MID_Z0, 1, y + 1.6, FLIGHT2_STEPS + 1))
        if n < 3:
            handrail(g, LANE_A[1], -1, y + RISE, LANDING_Z, -1, FLIGHT1_STEPS)
            handrail(g, LANE_B[0], 1, y + 1.6 + RISE, MID_Z0, 1, FLIGHT2_STEPS)
    # The floor's enamel plate, beside the lift gate at eye level, over its
    # call button (the floor dial is over the doorway).
    # (5 cm nearer the lift where a stair gate's post stands beside it: STAIR_GATES.)
    plates.append((shown_floor(n).split()[-1], (0.0, y + 1.72, -1.45 if n in (1, 2) else -1.5), math.pi / 2))     # ("地下 B1": its plate reads B1)

    # Corridor storeys: corridor walls, flat doors, facades.
    if n in CORRIDOR_STOREYS:
        prefix = "G-" if n == 0 else str(n) + "0"
        south_doors, north_doors = [], []
        for k, flat in enumerate(FLATS_X):
            dx0, dx1 = flat_door_x(flat)
            odd, even = 2 * k + 1, 2 * k + 2
            if not (n == 0 and k == 0):     # ground floor x01 is the lobby
                south_doors.append((dx0, dx1, odd))
            north_doors.append((dx0, dx1, even))
        start = 9.0 if n == 0 else -T                      # ground: open to lobby
        south_openings = [(a, b, y, y + DOOR_H) for a, b, _ in south_doors]
        south_openings.extend((a, b, y, y + 2.32) for a, b in SIDE_PORTALS.get((n, "south"), ()))
        corr = CORRIDOR_WALL.get(n, "wall")                # this floor's corridor finish
        # Where a room stands behind it the wall is two layers: the corridor's
        # finish on the corridor side, the room's on the inside.
        rooms = [(*BAY_INSIDE[f["bay"]], num, f["wall"]) for num, f in OPTIONAL_FLATS.items() if f["storey"] == n]
        if n == 3:
            rooms.append((FLAT_307_X[0], END_X + T, "307", "flat_wall"))
        cursor, placed = start, 0
        for rx0, rx1, num, finish in sorted(rooms):
            before = [o for o in south_openings if cursor <= o[0] and o[1] <= rx0]
            inside = [o for o in south_openings if rx0 <= o[0] and o[1] <= rx1]
            wall_x(g, "CorridorSouthWall", cursor, rx0, y, top, 0.0, 0.2, before, corr)
            # Stop the two skins at the soffit. Running the seam up into
            # the slab can pull the lintel's outer vertex 10 cm into it.
            wall_x(g, f"CorridorSouthWall{num}", rx0, rx1, y, top - SLAB, 0.0, 0.1, inside, corr)
            wall_x(g, f"Flat{num}SouthWall", rx0, rx1, y, top - SLAB, 0.1, 0.2, inside, finish)
            cursor, placed = rx1, placed + len(before) + len(inside)
        rest = [o for o in south_openings if o[0] >= cursor]
        wall_x(g, "CorridorSouthWall", cursor, END_X + T, y, top, 0.0, 0.2, rest, corr)
        assert placed + len(rest) == len(south_openings), f"storey {n}: a door straddles a room's edge"
        wall_x(g, "CorridorNorthWall", CORE_X1 + T, END_X + T, y, top, CORR_N, CORR_N - T,
               [(a, b, y, y + DOOR_H) for a, b, _ in north_doors if a > CORE_X1 + T]
               + [(a, b, y, y + 2.32) for a, b in SIDE_PORTALS.get((n, "north"), ())]
               + ([louvre_hole(y)] if n == 2 else []), corr)
        if n < 4:
            side_rooms(g, n, y, corr)
        if n == 2:
            store_306(g, y, corr)
        if n in (1, 2):
            ducts(g, n, y)
        if n == 0:
            # The fixed 1F leaves are 980 x 2080 in a 1000 x 2100 opening.
            # A rebated stop just behind the leaf closes the sightline at an angle too.
            for row, face, sign in ((north_doors, CORR_N, -1), (south_doors, 0, 1)):
                for a, b, _ in row:
                    z0, z1 = face + sign * 0.127, face + sign * 0.17
                    for jamb in (a, b):
                        box(g, "DoorStop", jamb - 0.035, jamb + 0.035, y, y + DOOR_H, z0, z1, "closet_edge")
                    box(g, "DoorStopHead", a, b, y + 2.05, y + DOOR_H, z0, z1, "closet_edge")
        wall_z(g, "CorridorEndWall", 0.2, CORR_N - T, y, top, END_X, END_X + T,
               [(-0.2, -1.4, y + SILL, y + SILL + WIN_H)], corr)
        box(g, "EndWindowGlass", END_X + 0.08, END_X + 0.12, y + SILL, y + SILL + WIN_H, -0.2, -1.4, "glass")

        for a, b, num in south_doors:
            label = f"{prefix}{num}" if n == 0 else f"{n}0{num}"
            doors.append((f"Door_{label}", label, (a, y, 0.1), -math.pi / 2, -100.0, "south"))
            plates.append((shown_number(label), (a + 0.5, y + DOOR_H + 0.22, 0.0), math.pi))
        for a, b, num in north_doors:
            if a <= CORE_X1 + T:
                continue
            label = f"{prefix}{num}" if n == 0 else f"{n}0{num}"
            doors.append((f"Door_{label}", label, (a, y, CORR_N - 0.1), -math.pi / 2, 100.0, "north"))
            plates.append((shown_number(label), (a + 0.5, y + DOOR_H + 0.22, CORR_N), 0.0))

        # Street facade with two windows per flat (and the entrance on ground).
        windows = []
        for flat in FLATS_X:
            w = flat[1] - flat[0]
            for c in (flat[0] + w * 0.25, flat[0] + w * 0.75):
                windows.append((c - WIN_W / 2, c + WIN_W / 2, y + SILL, y + SILL + WIN_H))
        if n == 0:
            windows = [w for w in windows if not (w[0] < 5.0 and w[1] > 3.0)]
            windows.append((3.0, 5.0, y, y + 2.4))  # entrance opening
        # Interior finish of each stretch behind the facade (outside is the same).
        inner = [(*BAY_INSIDE[f["bay"]], f["wall"]) for f in OPTIONAL_FLATS.values() if f["storey"] == n]
        inner += {0: [(-T, 9.0, "lobby_wall")], 3: [(FLAT_307_X[0], END_X + T, "flat_wall")]}.get(n, [])
        cursor, placed = -T, 0
        for fx0, fx1, finish in sorted(inner):
            before = [w for w in windows if cursor <= w[0] and w[1] <= fx0]
            behind = [w for w in windows if fx0 <= w[0] and w[1] <= fx1]
            wall_x(g, "StreetFacade", cursor, fx0, y, top, SOUTH_FACADE, SOUTH_FACADE + T, before)
            wall_x(g, "StreetFacade", fx0, fx1, y, top, SOUTH_FACADE, SOUTH_FACADE + T, behind, finish)
            cursor, placed = fx1, placed + len(before) + len(behind)
        rest = [w for w in windows if w[0] >= cursor]
        wall_x(g, "StreetFacade", cursor, END_X + T, y, top, SOUTH_FACADE, SOUTH_FACADE + T, rest)
        assert placed + len(rest) == len(windows), f"storey {n}: a window straddles a room's edge"
        for wx0, wx1, wy0, wy1 in windows:
            if wy0 > y:  # a window unit (Windows/ below), not the entrance
                cx = (wx0 + wx1) / 2
                street_windows.append((n, next(k for k, (a, b) in enumerate(FLATS_X) if a <= cx < b), cx, wy0))
        # Flats nobody enters: closed as dark rooms (see "Flats nobody enters").
        for k in range(len(FLATS_X)):
            if n >= 1 and not slab_supplied(n, k):
                box(g, "EmptyFlatSlab", *bay_x(k), y - SLAB, y, 0.2, SOUTH_FACADE, "floor")
            if k + 1 < len(FLATS_X) and not room_at(n, k) and not room_at(n, k + 1):
                box(g, "EmptyFlatPartyWall", *PARTY_WALLS[k], y, top - SLAB, 0.2, SOUTH_FACADE, "wall")
        box(g, "WestFacade", -T, 0.0, y, top, 0.2, SOUTH_FACADE, "lobby_wall" if n == 0 else "wall")
        box(g, "EastFacade", END_X, END_X + T, y, top, 0.2, SOUTH_FACADE, "flat_wall" if n == 3 else "wall")

    # Ground floor lobby. Its watchman's desk and chair are kit pieces (CC0
    # Poly Haven, clutter kit): see "Ground floor" under the clutter below.
    if n == 0:
        box(g, "LobbyEastWall", 9.0, 9.0 + T, y, top, 0.2, SOUTH_FACADE, "lobby_wall")
        for z in (2.6, 5.45):
            box(g, "LobbyRib", 0.0, 9.0, 2.55, 2.8, z, z + 0.22, "lobby_wall")
            box(g, "LobbyRibTrim", 0.0, 9.0, 2.52, 2.55, z - 0.02, z + 0.24, "partition")

    # Apartment 307 interior: party wall, partition with doorway. Its
    # furniture is the interior kit (FURNITURE_307 below), not greybox.
    if n == 3:
        # Its west wall is 307's half of the party wall where a room stands on
        # the other side (that room builds its own half, in its own finish).
        # The face 307 sees is the same either way.
        box(g, "Flat307WestWall", 21.0 - (T / 2 if flat_at(n, 2) else T), 21.0, y, top, 0.2, SOUTH_FACADE, "flat_wall")
        wall_x(g, "Flat307Partition", 21.0, END_X, y, top, 4.2, 4.4, [(22.0, 23.0, y, y + DOOR_H)], "flat_wall")

    # Optional flats on this storey: party walls and partitions. They stop
    # under the slab above, which rests on them, so that no wall top can lie
    # in the floor of a flat built over this one. A party wall is one layer per
    # room that stands against it, each in that room's finish.
    for k, (wx0, wx1) in enumerate(PARTY_WALLS):
        beside = {"East": flat_at(n, k), "West": flat_at(n, k + 1)}     # the room to the west sees this as its east wall
        shared = all(beside.values())           # a room on both sides (307 counts): half the wall each
        for side, num in beside.items():
            if num not in OPTIONAL_FLATS:       # 307 builds its own half (Flat307WestWall)
                continue
            lx0 = (wx0 + wx1) / 2 if shared and side == "West" else wx0
            lx1 = (wx0 + wx1) / 2 if shared and side == "East" else wx1
            box(g, f"Flat{num}{side}Wall", lx0, lx1, y, top - SLAB, 0.2, SOUTH_FACADE,
                OPTIONAL_FLATS[num]["wall"], exact=True)
    for num, f in OPTIONAL_FLATS.items():
        if f["storey"] != n:
            continue
        for axis, at, a0, a1, doorways in f["partitions"]:
            cuts = [(a, b, y, y + DOOR_H) for a, b in doorways]
            if axis == "x":
                wall_x(g, f"Flat{num}Partition", a0, a1, y, top - SLAB, at, at + T, cuts, f["wall"], exact=True)
            else:
                wall_z(g, f"Flat{num}Partition", a0, a1, y, top - SLAB, at, at + T, cuts, f["wall"], exact=True)

    # Basement hall (generator room door in its east wall).
    if n == -1:
        box(g, "LandingSouthWall", -T, CORE_X1, y, top, 0.0, 0.2, "basement_wall")
        box(g, "HallWestWall", CORE_X1 - T, CORE_X1, y, top, 0.2, 2.2, "basement_wall")
        box(g, "HallSouthWall", CORE_X1 - T, 21.2, y, top, 2.0, 2.2, "basement_wall")
        box(g, "HallNorthWall", CORE_X1, 21.2, y, top, -6.0, -6.2, "basement_wall")
        # The hall's north-west corner. The core's east wall stops at the
        # core's north face, 0.47 m short of the hall's north wall, and the
        # sky showed through the slot (audit of 2 Dec 2026). Overlaps the edges
        # of the floor slab and the ceiling slab, so no hairline is left.
        box(g, "HallNorthWestWall", CORE_X1 - T, CORE_X1, y - SLAB, top, CORE_N, -6.2, "basement_wall")
        # Its east wall is also the flooded generator room's west wall: it runs
        # the room's width and down to the room's floor slab (see below).
        wall_z(g, "HallEastWall", GEN_Z1 + T, GEN_Z0 - T, GEN_FLOOR - SLAB, top, 21.0, GEN_X0,
               [(-1.5, -2.5, y, y + DOOR_H)], "flood")
        for px in (9.0, 15.0):
            box(g, "Pillar", px - 0.2, px + 0.2, y, top, -1.8, -2.2, "basement_wall")
        doors.append(("Door_GeneratorRoom", "ELECTRICAL / GENERATOR ROOM", (21.1, y, -1.5), 0.0, -100.0, "generator"))
        # Owner, 3 Dec 2026: after searching the almirahs the ghost "goes back
        # and shuts the outside door behind": the basement's door, between the
        # stair landing and the hall (until then the landing was open to it).
        # It stands open into the hall; she pulls it shut as she leaves.
        wall_z(g, "HallDoorWall", 0.2, CORR_N, y, top, CORE_X1, CORE_X1 + T, [(-0.3, -1.3, y, y + DOOR_H)], "basement_wall")
        doors.append(("Door_Basement", "", (CORE_X1 + T / 2, y, -0.3), 0.0, -100.0, "basement"))
        flooded_generator_room(g)

    # Locked grill gate stopping the climb above the 3rd floor.
    if n == 3:
        # The visual barrier is a pile of things left across the fourth-floor
        # stair. Its invisible collider is generated below with the clutter.
        pass

# Roof over the corridor, core and lift.
g = combiner("Roof")
box(g, "RoofCore", -2.0, CORE_X1 + T, 15.0 - SLAB, 15.0, 0.2, CORE_N, "ceiling")
box(g, "RoofCorridor", CORE_X1 + T, END_X + T, 15.0 - SLAB, 15.0, 0.2, CORR_N - T, "ceiling")
box(g, "RoofStreetFlats", -T, END_X + T, 15.0 - SLAB, 15.0, 0.2, SOUTH_FACADE + T, "ceiling")

# Exterior: yard and compound wall with the pedestrian gate. The street
# outside is its own scene (tools/greybox/gen_street.py).
g = combiner("Exterior")
box(g, "Yard", -6.0, 33.0, -SLAB, 0.0, SOUTH_FACADE + T, 14.2, "yard")  # runs under the gate
wall_x(g, "CompoundWall", -6.2, 33.2, 0.0, 2.0, 14.0, 14.2, [(3.0, 4.0, 0.0, 2.0)], "compound")
box(g, "CompoundWallWest", -6.2, -6.0, 0.0, 2.0, SOUTH_FACADE + T, 14.0, "compound")
box(g, "CompoundWallEast", 33.0, 33.2, 0.0, 2.0, SOUTH_FACADE + T, 14.0, "compound")
# East of the building (owner's playtest list, 7 Dec 2026, point 6: through
# every corridor's end window "the void or the unfinished map can be seen"):
# the strip of the compound beside the building's east wall, closed by the
# compound's east and north walls, and beyond them the neighbours' block
# (tools/greybox/gen_street.py, EastNeighbour). Only ever seen from windows:
# the wall across the yard on the street facade's line (gen_street.py
# MayaYardWallEast) keeps it out of reach. Over the flooded generator room
# the ground is that room's own ceiling slab (GenRoomCeilingTop);
# north and south of it, its own slab, flush with it.
SIDE_YARD = (END_X + T, 35.0, -16.0, SOUTH_FACADE + T)        # x0, x1, z0, z1
sx0, sx1, sz0, sz1 = SIDE_YARD
box(g, "SideYardNorth", sx0, sx1, -SLAB, 0.0, sz0, GEN_Z0 - T, "yard")
box(g, "SideYardSouth", sx0, sx1, -SLAB, 0.0, GEN_Z1 + T, sz1, "yard")
# (It stops where gen_street.py's MayaYardWallEast, z 8.2..8.4, begins: end to
# end, never overlapping, or their tops and ends would z-fight.)
box(g, "CompoundWallEastSide", 33.0, 33.2, 0.0, 2.0, sz0, SOUTH_FACADE, "compound")
box(g, "CompoundWallNorthSide", sx0, 33.2, 0.0, 2.0, sz0 - 0.2, sz0, "compound")
box(g, "NeighbourStrip", 33.2, sx1, -SLAB, 0.0, SOUTH_FACADE + T, 14.0, "yard")     # behind the compound's east wall
doors.append(("Gate_Compound", "", (3.0, 0.0, 14.1), -math.pi / 2, 100.0, "gate"))

# --- Assemble the scene ---------------------------------------------------------
DOOR = ext_id("PackedScene", "res://props/door/door.tscn")
TV = ext_id("PackedScene", "res://props/tv/haunted_tv.tscn")
NECKLACE = ext_id("PackedScene", "res://props/necklace/necklace_pickup.tscn")
BUTTON = ext_id("PackedScene", "res://props/lift/lift_call_button.tscn")
TRIGGER = ext_id("Script", "res://story/story_trigger.gd")
LIGHT = ext_id("Script", "res://props/lights/powered_light.gd")
TUBE = ext_id("PackedScene", "res://props/lights/tube_light.tscn")
LINE = ext_id("Script", "res://story/dialogue_line.gd")

tail = []  # nodes after Geometry

# Apartment 307 furniture: interior kit pieces (CC0 Poly Haven models, see
# tools/blender/build_interior_kit.py). Flat 307: x 21..27, front room
# z 0.2..4.2 (entry door x 25..26 swings in), bedroom z 4.4..8.2 (partition
# doorway x 22..23, street windows x 21.9..23.1 / 24.9..26.1, 307's curtain
# glow quad at z 8.18). Kit front faces +Z at yaw 0; yaw pi/2 faces +X (east),
# -pi/2 faces -X (west), pi faces -Z (north). Everything stands >= 1.5 cm off
# the walls and clear of the walk door -> bedroom doorway -> necklace (the
# playthrough walks it; building_test checks the layout).
F307_FLOOR, F307_CEILING = 9.0, 11.8
FURNITURE_307 = [
    # Bedroom. The iron cot along the east wall, head (its +Z after yaw pi)
    # to the street wall; nightstand at its head under the east window.
    # (4 Dec 2026: the cot and the chair stand a few cm further from the
    # street wall than before, clear of the curtains now drawn across its
    # windows; see "Street windows".)
    ("Bed", "Bed_IronCot", (26.53, F307_FLOOR, 7.04), math.pi),
    ("Nightstand", "Nightstand_Painted", (25.79, F307_FLOOR, 7.86), math.pi),
    ("Cabinet", "Cabinet_Painted", (21.385, F307_FLOOR, 6.55), math.pi / 2),
    ("BedroomChair", "Chair_Monobloc", (22.55, F307_FLOOR, 7.62), math.pi + 0.35),
    ("BedroomFan", "Fan_Ceiling", (24.0, F307_CEILING, 6.3), 0.0),
    # Front room. A small table against the party wall with the haunted TV
    # on it (Props/TV, below), a chair facing it, a bench along the east wall
    # with the clock above it.
    ("TVTable", "Table_Small", (21.245, F307_FLOOR, 1.65), math.pi / 2),
    ("FrontRoomChair", "Chair_Monobloc", (23.0, F307_FLOOR, 1.05), -math.pi / 2 + 0.25),
    ("Bench", "Bench_Painted", (26.73, F307_FLOOR, 1.98), -math.pi / 2),
    ("Clock", "Clock_Wall", (26.998, F307_FLOOR + 2.0, 1.98), -math.pi / 2),
    ("FrontRoomFan", "Fan_Ceiling", (24.0, F307_CEILING, 2.2), 0.0),
]
# Furniture whose drawers and doors open (owner, 18 Dec 2026: "the drawers in
# the cupboard and all that should be openable"): piece -> steel? Its
# instance gets props/furniture/openable_parts.gd, which moves the parts the
# kit builds apart (build_interior_kit.py MOVING_PARTS; the props kit's lobby
# pieces). building_test opens every one of them.
OPENABLE = {"Cabinet_Painted": False, "Nightstand_Painted": False, "Desk_Metal": True,
            "Shoe_Cabinet": True, "Mailbox_Bank": True, "Storage_Case": False}
OPENABLE_SCRIPT = ext_id("Script", "res://props/furniture/openable_parts.gd")


def openable(piece):
    """The lines that make a placed piece's drawers and doors open, if it has any."""
    if piece not in OPENABLE:
        return []
    return [f'script = ExtResource("{OPENABLE_SCRIPT}")'] + (["metal = true"] if OPENABLE[piece] else [])


tail.append('[node name="Furniture307" type="Node3D" parent="."]\n')
for name, piece, (x, y, z), yaw in FURNITURE_307:
    model = ext_id("PackedScene", f"res://assets/models/interior/{piece}.glb")
    tail.append("\n".join([
        f'[node name="{name}" parent="Furniture307" instance=ExtResource("{model}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        *openable(piece), ""]))

# --- Common-area clutter ------------------------------------------------------------
# What people leave outside their doors in an old block, and a few things
# that are simply wrong to find there: an empty wheelchair facing you from
# the far end of the lit ground-floor corridor, a pair of crutches on the
# 3rd-floor landing, a chair turned to the wall in the basement, family
# portraits whose faces are gone. Clutter kit pieces (CC0 Poly Haven models,
# tools/blender/build_interior_kit.py -- clutter). Their sizes are read from
# the kit spec, so nothing here is placed by eye.
#
# Rules (building_test checks every one):
#   - a piece stands on the floor or on the piece under it, 2 cm off its
#     wall, and never in front of a door
#   - the middle of every corridor and landing stays free: where the player
#     walks the centre line (z -0.8, radius 0.3) nothing reaches further than
#     0.47 m from a wall, and no corridor narrows below 1 m
#   - 3rd floor (the story floor): nothing outside 307, x > 20.5 on its wall
#     and nothing at the corridor end. Scenes 2-3 keep their stage.
#   - 4th floor: unreachable (the grill gate), so it is left bare.
# Kit fronts face +Z at yaw 0 (see FURNITURE_307). Floor identities, as far as
# props go: ground lit and looked-after, 1st lived-in, 2nd maintenance mess,
# 3rd sparse. [Which tenant owns what is undecided: nothing here says.]
CLUTTER_SPEC = json.loads((ROOT / "tests" / "specs" / "clutter_kit.json").read_text(encoding="utf-8"))["pieces"]
# The lobby of a Japanese block (M5) is hand-built in the props kit
# (tools/blender/build_props_kit.py LOBBY_PROPS): the same rules hold for it.
PROPS_SPEC = json.loads((ROOT / "tests" / "specs" / "props_kit.json").read_text(encoding="utf-8"))["pieces"]
LOBBY_PIECES = ("Mailbox_Bank", "Shoe_Cabinet", "Umbrella_Stand")
WALL_GAP = 0.02


def clutter_model(piece):
    return f"res://assets/models/{'props' if piece in LOBBY_PIECES else 'clutter'}/{piece}.glb"


def clutter_size(piece):
    """Width (X), depth (Z) and height of a clutter piece at yaw 0."""
    lo, hi = (PROPS_SPEC if piece in LOBBY_PIECES else CLUTTER_SPEC)[piece]["bounds"]   # Blender axes: X, Y depth, Z up
    return hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]


def bounds_offset(piece, yaw):
    """Where a piece's bounding box is centred, from its pivot, in world X and
    Z once turned by yaw (a pull or a handle on its front makes it deeper in
    front than behind). Blender X is Godot X, Blender -Y is Godot +Z."""
    lo, hi = (PROPS_SPEC if piece in LOBBY_PIECES else CLUTTER_SPEC)[piece]["bounds"]
    lx, lz = (lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2
    return lx * math.cos(yaw) + lz * math.sin(yaw), -lx * math.sin(yaw) + lz * math.cos(yaw)


def footprint(piece, yaw):
    """Extent along X and Z of a piece turned by yaw (of its bounding box)."""
    w, d, _ = clutter_size(piece)
    c, s_ = abs(math.cos(yaw)), abs(math.sin(yaw))
    return c * w + s_ * d, s_ * w + c * d


clutter = []    # (name, piece, (x, y, z), yaw)


def against(name, piece, y, yaw=0.0, *, x=None, z=None, e=None, w=None, s=None, n=None):
    """Adds a piece standing at height y. On each axis give its centre (x, z)
    or the face of the wall it stands against: e / w = a wall to its east /
    west (x of the face), s / n = a wall to its south / north (z of the face)."""
    fx, fz = footprint(piece, yaw)
    ox, oz = bounds_offset(piece, yaw)              # the pivot is that far from the box's middle
    if x is None:
        x = (e - WALL_GAP - fx / 2 if e is not None else w + WALL_GAP + fx / 2) - ox
    if z is None:
        z = (s - WALL_GAP - fz / 2 if s is not None else n + WALL_GAP + fz / 2) - oz
    clutter.append((name, piece, (x, y, z), yaw))
    return x, z


def south(name, piece, x, y, turn=0.0):
    """Against the south wall of a corridor or landing (z = 0), front to the corridor."""
    return against(name, piece, y, math.pi + turn, x=x, s=0.0)


def north(name, piece, x, y, turn=0.0):
    """Against the corridor north wall, front to the corridor."""
    return against(name, piece, y, turn, x=x, n=CORR_N)


def stack(name, piece, on, turn=0.0, **walls):
    """On top of the piece named `on`, turned a little. A turned box's corners
    reach further than the box under it, so give the wall(s) it must still
    clear (as for against()); an axis without one is centred on the piece below."""
    _, below, (bx, by, bz), byaw = next(c for c in clutter if c[0] == on)
    if not {"x", "e", "w"} & walls.keys():
        walls["x"] = bx
    if not {"z", "s", "n"} & walls.keys():
        walls["z"] = bz
    against(name, piece, by + clutter_size(below)[2], byaw + turn, **walls)


SIDEWAYS = math.pi / 2

# Ground floor (lit when he walks in): lobby x 0..9, z 0..8.2, entrance x 3..5.
against("G_Wheelchair", "Wheelchair_Old", 0.0, -math.pi / 2 + 0.08, e=END_X, z=-0.8)   # corridor end, facing the lobby
north("G_Broom", "Broom", 4.3, 0.0)
# Two pinch points between the lined walls (owner, 11 Dec 2026: "narrower
# paths"): each stands in its own niche in the lining, and the way past it is
# under a metre.
north("G_Box1", "Carton", 10.6, 0.0, SIDEWAYS)
stack("G_Box2", "Carton", "G_Box1", 0.1, n=CORR_N)
south("G_LPG", "LPG_Cylinder", 16.3, 0.0)
south("G_ServiceShoes", "Shoe_Rack", 23.4, 0.0)
against("G_ServiceCrate", "Crate_Plastic", 0.0, x=19.2, n=-5.0)
stack("G_ServiceBox", "Carton", "G_ServiceCrate", SIDEWAYS, n=-5.0)
against("G_ServiceBroom", "Broom", 0.0, x=21.94, n=-5.0)
against("G_ServiceCan", "Water_Can", 0.0, x=21.53, n=-5.0)
against("G_Carton1", "Carton", 0.0, 0.1, e=9.0, s=SOUTH_FACADE)                         # lobby corner behind the desk
stack("G_Carton2", "Carton", "G_Carton1", 0.3, e=9.0, s=SOUTH_FACADE)
against("G_Crate", "Crate_Plastic", 0.0, -0.08, x=8.1, s=SOUTH_FACADE)
against("G_Pot1", "Pot_Clay", 0.0, 0.0, x=2.6, s=SOUTH_FACADE)                          # either side of the entrance
against("G_Pot2", "Pot_Clay", 0.0, 0.7, x=5.3, s=SOUTH_FACADE)
# The watchman's post just inside the entrance, where the grey desk stood
# (owner, 3 Dec 2026: a wooden table and chair, CC0). Nobody at it ("Some
# security..."): the chair is pushed back from the table and half turned
# toward the way in, as if he got up and went.
against("G_Desk", "Table_Wooden", 0.0, math.pi, x=6.3, z=7.05)
# The lobby of a Japanese block (M5): along its west wall, from the entrance
# in, the umbrella stand, the shoe cabinet (下駄箱) and the tenants' letterboxes
# (集合ポスト); the noticeboard (掲示板) hangs beyond them (Japanese signs, below).
LOBBY_WEST = 0.0                                   # the lobby's west wall face (x), z 0..8.2
against("G_Umbrellas", "Umbrella_Stand", 0.0, math.pi / 2, w=LOBBY_WEST, z=7.7)
against("G_ShoeCabinet", "Shoe_Cabinet", 0.0, math.pi / 2, w=LOBBY_WEST, z=6.75)
against("G_Mailboxes", "Mailbox_Bank", 0.0, math.pi / 2, w=LOBBY_WEST, z=4.9)
against("G_DeskChair", "Chair_Wooden", 0.0, -0.45, x=6.45, z=6.1)

# 1st floor: lived-in. Shoe racks and pots by the doors, a gas cylinder waiting
# to be collected, someone's chair outside 108.
south("L1_Pot", "Pot_Clay", 0.45, 3.0, 0.3)                    # landing
south("L1_Can", "Water_Can", 0.9, 3.0, SIDEWAYS + 0.2)
south("F1_Rack", "Shoe_Rack", 6.4, 3.0)
south("F1_Pot", "Pot_Clay", 8.3, 3.0, 0.4)
south("F1_Can", "Water_Can", 14.3, 3.0, SIDEWAYS)
south("F1_Rack2", "Shoe_Rack", 20.6, 3.0)
south("F1_Pot2", "Pot_Clay", 24.6, 3.0, 1.1)
against("F1_Stool", "Stool_Painted", 3.0, x=8.52, n=-5.65)
against("F1_LaundryBasket", "Crate_Plastic", 3.0, x=10.1, n=-5.65)
against("F1_LaundrySoap", "Water_Can", 3.0, x=10.62, n=-5.65)
against("F1_LaundryCarton", "Carton", 3.0, SIDEWAYS, e=12.25, n=-5.65)
stack("F1_LaundryCartonTop", "Carton", "F1_LaundryCarton", n=-5.65)
north("F1_LPG", "LPG_Cylinder", 12.4, 3.0, -SIDEWAYS)
north("F1_Carton", "Carton", 16.5, 3.0, SIDEWAYS)
north("F1_Chair", "Chair_Wooden", 22.3, 3.0, SIDEWAYS)

# 2nd floor: somebody started repairs and stopped. A step ladder left under
# the end window, cement, rubbish nobody carried down.
south("L2_Broom", "Broom", 0.55, 6.0)                          # landing
south("L2_Can", "Water_Can", 2.2, 6.0, SIDEWAYS - 0.15)
against("F2_Ladder", "Ladder_Wooden", 6.0, -SIDEWAYS, e=END_X, z=-0.8)   # 0.5 m deep: only fits the dead end, under the window
south("F2_Can1", "Water_Can", 9.3, 6.0, SIDEWAYS)
south("F2_Can2", "Water_Can", 9.7, 6.0, SIDEWAYS + 0.25)
south("F2_Carton", "Carton", 15.2, 6.0, SIDEWAYS)
south("F2_Trash1", "Trashbag", 21.0, 6.0)
south("F2_Trash2", "Trashbag", 21.62, 6.0, math.pi)
north("F2_Cement1", "Cement_Bag", 6.2, 6.0, SIDEWAYS)
stack("F2_Cement2", "Cement_Bag", "F2_Cement1")
stack("F2_Cement3", "Cement_Bag", "F2_Cement2")
north("F2_Crate", "Crate_Plastic", 11.5, 6.0)
north("F2_LPG", "LPG_Cylinder", 22.4, 6.0, math.pi)          # clear of the duct's louvre and the mannequin
north("F2_Stool", "Stool_Painted", 23.4, 6.0)
against("F2_Plaster", "Cement_Bag", 6.0, SIDEWAYS, x=11.64, n=-5.95)
stack("F2_PlasterTop", "Cement_Bag", "F2_Plaster", 0.05, n=-5.95)
against("F2_Trestle", "Ladder_Wooden", 6.0, SIDEWAYS, w=8.55, z=-3.13)
against("F2_Supply", "Crate_Plastic", 6.0, w=13.86, n=-5.95)     # clear of the grating in the floor
against("F2_Waste", "Trashbag", 6.0, 0.35, e=16.15, n=-5.95)
against("F2_Waste2", "Trashbag", 6.0, 0.2, e=16.15, z=-4.65)

# 3rd floor: the story floor. Sparse, nothing deeper than 0.45 m (he runs
# this corridor), nothing outside 307.
south("L3_Crutches", "Crutches", 1.9, 9.0, 0.1)                # landing: the first thing the torch finds
against("F3_Can1", "Water_Can", 9.0, SIDEWAYS, w=1.3, z=1.6)
against("F3_Can2", "Water_Can", 9.0, SIDEWAYS - 0.3, w=1.3, z=2.04)
against("F3_ChairToWall", "Chair_Wooden", 9.0, math.pi, x=4.2, s=5.52)
against("F3_LostCrate", "Crate_Plastic", 9.0, 0.14, x=6.9, s=5.52)
against("F3_Clay", "Pot_Clay", 9.0, x=2.32, n=0.2)
against("F3_Box", "Carton", 9.0, w=1.3, n=0.2)
stack("F3_BoxTop", "Carton", "F3_Box", 0.14, w=1.3, n=0.2)
south("F3_Rack", "Shoe_Rack", 12.3, 9.0)
south("F3_Pot", "Pot_Clay", 14.3, 9.0, 0.9)
south("F3_Crate", "Crate_Plastic", 17.5, 9.0)
south("F3_Carton1", "Carton", 18.2, 9.0, SIDEWAYS)
stack("F3_Carton2", "Carton", "F3_Carton1", 0.08, s=0.0)
north("F3_Stool", "Stool_Painted", 9.4, 9.0)
north("F3_LPG", "LPG_Cylinder", 11.2, 9.0, SIDEWAYS)
north("F3_Chair", "Chair_Wooden", 16.0, 9.0, SIDEWAYS)
# The climb above the 3rd floor (owner's playtest list, point 9: "blocked with
# random stuff instead of the placeholder block"): what the tenants upstairs
# threw down the flight when the 4th floor was shut, lying where it landed on
# flight A's first steps. Things laid along the flight rest on the steps'
# front edges (the nosing line); the rest stand on a step, overhanging its
# edge. Every piece 2 mm off what it rests on (no shared planes). Nothing on
# the landing itself: the lift's gate is there.
STAIR3 = 3 * STOREY
NOSING_PITCH = math.atan2(RISE, RUN)                          # 30.96 degrees


def on_step(i):
    """Middle (z) and top (y) of flight A's step i above the 3rd floor."""
    return LANDING_Z - (i - 0.5) * RUN, STAIR3 + RISE * i


def on_nosings(z):
    """The point of the nosing line above z (flight A, 3rd floor)."""
    return STAIR3 + RISE + (LANDING_Z - z) * RISE / RUN


UP = (math.cos(NOSING_PITCH), math.sin(NOSING_PITCH))         # the slope's normal: (y, z)
UPPER_STAIR_DEBRIS = []        # (name, piece, (x, y, z), (pitch, yaw, roll))
# The table, upside down, slid down the flight: its top on the nosings, its
# legs in the air, across the lane.
_tz = LANDING_Z - 0.55
_ty, _th = on_nosings(_tz), clutter_size("Table_Wooden")[2]
UPPER_STAIR_DEBRIS.append(("UpperStairTable", "Table_Wooden",
                           (0.7, _ty + (_th + 0.002) * UP[0], _tz + (_th + 0.002) * UP[1]), (NOSING_PITCH + math.pi, 0.06, 0.0)))
# Two cement bags laid along the flight beside it, one on the other.
for k, (bx, lift) in enumerate(((0.32, 0.0), (0.36, clutter_size("Cement_Bag")[2]))):
    bz = LANDING_Z - 1.25
    by = on_nosings(bz)
    UPPER_STAIR_DEBRIS.append((f"UpperStairCement{k + 1}", "Cement_Bag",
                               (bx, by + (lift + 0.002 + 0.002 * k) * UP[0], bz + (lift + 0.002 + 0.002 * k) * UP[1]),
                               (NOSING_PITCH, 0.08 - 0.15 * k, 0.0)))
# Crates stacked on the first step, a carton pair on the second, a trash
# bag on the first, a chair on the fourth and a stool up on the fifth.
cz, cy = on_step(1)
UPPER_STAIR_DEBRIS += [
    ("UpperStairCrate1", "Crate_Plastic", (1.08, cy + 0.002, cz), (0.0, 0.12, 0.0)),
    ("UpperStairCrate2", "Crate_Plastic", (1.06, cy + 0.004 + clutter_size("Crate_Plastic")[2], cz - 0.01), (0.0, -0.1, 0.0)),
    ("UpperStairTrash", "Trashbag", (0.36, cy + 0.002, cz + 0.02), (0.0, 0.7, 0.0)),
]
cz, cy = on_step(2)
UPPER_STAIR_DEBRIS += [
    ("UpperStairCarton1", "Carton", (0.98, cy + 0.002, cz), (0.0, math.pi / 2 + 0.15, 0.0)),
    ("UpperStairCarton2", "Carton", (1.0, cy + 0.004 + clutter_size("Carton")[2], cz - 0.02), (0.0, math.pi / 2 - 0.2, 0.0)),
]
cz, cy = on_step(4)
UPPER_STAIR_DEBRIS.append(("UpperStairChair", "Chair_Wooden", (0.95, cy + 0.002, cz), (0.0, math.pi - 0.5, 0.0)))
cz, cy = on_step(5)
UPPER_STAIR_DEBRIS.append(("UpperStairStool", "Stool_Painted", (0.4, cy + 0.002, cz), (0.0, 0.4, 0.0)))

# Basement hall (x 3..21, z -6..2, generator door in the east wall at
# z -2.5..-1.5): against the walls only; the chase route is undecided.
against("B_Trash1", "Trashbag", -3.0, 0.0, x=4.3, s=2.0)
against("B_Trash2", "Trashbag", -3.0, 0.8, x=4.98, s=2.0)
against("B_Trash3", "Trashbag", -3.0, 2.1, x=5.74, s=2.0)
against("B_Ladder", "Ladder_Wooden", -3.0, math.pi, x=17.2, s=2.0)
against("B_Cement1", "Cement_Bag", -3.0, 0.0, e=21.0, s=2.0)
stack("B_Cement2", "Cement_Bag", "B_Cement1")
against("B_Cement3", "Cement_Bag", -3.0, 0.2, e=21.0 - 0.55, s=2.0)
against("B_Crate", "Crate_Plastic", -3.0, SIDEWAYS, e=21.0, z=-0.5)
against("B_Can", "Water_Can", -3.0, 0.4, e=21.0, z=0.15)
against("B_Chair", "Chair_Wooden", -3.0, math.pi, x=19.4, n=-6.0)   # facing the wall, far corner
# What spilled out of the knocked-over garbage drum (Drums/DrumFallen, below):
# two bags lying out of its mouth, into the hall, clear of the walked middle.
# The Investigation, Scene 8: the crate Maya's box stands on.
against("B_MayaCrate", "Crate_Plastic", -STOREY, 0.1, x=12.8, s=2.0)
against("B_Spill1", "Trashbag", -3.0, 0.5, x=19.15, z=0.70)
against("B_Spill2", "Trashbag", -3.0, -0.3, x=19.85, z=0.55)

# --- Narrower corridors (owner, 11 Dec 2026) ----------------------------------
# "the rooms are big enough and all but we need narrower paths ... to creat a
# more claustrophobic vibe": every corridor wall between the door alcoves is
# lined with masonry LINING deep, LINING_TOP high (under the water pipes, which
# stay on the old wall above it: a dusty ledge at 2.45 m). The corridor is
# 1.2 m wide where both walls are lined and 1.6 m in the alcove round each door
# (DOOR_ALCOVE each side of the doorway: the nameplate and toran stay on the
# wall itself); the stair head (to LINING_X0, clear of the basement door's
# swing) and the end bay by the window keep their width. Where a piece of
# clutter stands the lining leaves it a niche (NICHE_GAP clear each side): it
# stays against the old wall face, and with the other wall lined the way past
# it pinches to about 0.95 m (the owner's pinch points). The 3rd floor's stage
# (Scenes 2-3, east of LINING_STAGE_X) is not lined. Part of each storey's CSG
# body (collision and no z-fighting for free). tests/building_test.gd works the
# widths out from the scene itself.
LINING_TOP = 2.45
DOOR_ALCOVE = 0.5
LINING_X0 = 4.4
NICHE_GAP = 0.15
LINING_STAGE_X = 20.5
# Floor, x, z, yaw, head angle. Leave a recess in the lining.
CORRIDOR_MANNEQUINS = [(1, 11.7, -0.25, -math.pi / 2, 0.25),
                       (2, 16.1, -1.35, 2.12, -0.35),
                       (3, 22.7, -1.35, 2.98, 0.1)]


def lining_runs(n, side):
    """x ranges of storey n's corridor wall ("south" z 0 or "north" CORR_N) that are lined."""
    start = 9.0 if (n == 0 and side == "south") else LINING_X0      # ground floor: the lobby is open
    end = LINING_STAGE_X if n == 3 else END_X
    cuts = [(a - DOOR_ALCOVE, b + DOOR_ALCOVE) for a, b in map(flat_door_x, FLATS_X)]
    cuts.extend(SIDE_PORTALS.get((n, side), ()))
    cuts.extend((x - 0.5, x + 0.5) for floor, x, z, *_ in CORRIDOR_MANNEQUINS
                if floor == n and (z > -0.8) == (side == "south"))
    y = n * STOREY
    for _, piece, (x, py, z), yaw in clutter:
        if y - 0.1 <= py < y + 2.0 and -1.7 < z < 0.1 and x > CORE_X1 and (z > -0.8) == (side == "south"):
            fx, _ = footprint(piece, yaw)
            cuts.append((x - fx / 2 - NICHE_GAP, x + fx / 2 + NICHE_GAP))
    runs, cursor = [], start
    for c0, c1 in sorted(cuts):
        if c0 > cursor:
            runs.append((cursor, min(c0, end)))
        cursor = max(cursor, c1)
    return [(round(a, 3), round(b, 3)) for a, b in runs if b - a >= 0.4]   # the end bay, past the last alcove, stays open


LINING_RUNS = {(n, side): lining_runs(n, side) for n in CORRIDOR_STOREYS for side in ("south", "north")}


def corridor_face(n, side, x0, x1):
    """z of the corridor's wall face on that side over x0..x1 at storey n: the lining's, if it is lined there."""
    lined = any(a < x1 and x0 < b for a, b in LINING_RUNS.get((n, side), ()))
    if side == "south":
        return -LINING if lined else 0.0
    return CORR_N + LINING if lined else CORR_N


for n in CORRIDOR_STOREYS:
    body = "Geometry/Building/" + {0: "Ground"}.get(n, f"Floor{n}")
    finish = CORRIDOR_WALL.get(n, "wall")
    for a, b in LINING_RUNS[(n, "south")]:
        box(body, "CorridorLiningSouth", a, b, n * STOREY, n * STOREY + LINING_TOP, 0.0, -LINING, finish)
    for a, b in LINING_RUNS[(n, "north")]:
        hole = louvre_hole(n * STOREY)
        wall_x(body, "CorridorLiningNorth", a, b, n * STOREY, n * STOREY + LINING_TOP, CORR_N, CORR_N + LINING,
               [hole] if n == 2 and a < hole[0] and hole[1] < b else [], finish)

tail.append('[node name="Clutter" type="Node3D" parent="."]\n')
for name, piece, (x, y, z), yaw in clutter:
    model = ext_id("PackedScene", clutter_model(piece))
    tail.append("\n".join([
        f'[node name="{name}" parent="Clutter" instance=ExtResource("{model}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        *openable(piece), ""]))

tail.append('[node name="UpperStairDebris" type="Node3D" parent="."]\n')
for name, piece, (x, y, z), (pitch, yaw, roll) in UPPER_STAIR_DEBRIS:
    model = ext_id("PackedScene", f"res://assets/models/clutter/{piece}.glb")
    tail.append("\n".join([
        f'[node name="{name}" parent="UpperStairDebris" instance=ExtResource("{model}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3({pitch:.6f}, {yaw:.6f}, {roll:.6f})", ""]))
# The pieces collide as they are drawn (the clutter kit's own colliders), but a
# man could climb a pile of crates: this keeps him off it. Invisible, so a
# named proxy (CLAUDE.md: collision_proxy), standing at the foot of the flight
# just clear of the first step's nosing and of the pile.
subs.append('[sub_resource type="BoxShape3D" id="Shape_UpperStairBlock"]\nsize = Vector3(1.4, 2.6, 0.1)\n')
tail.append("\n".join([
    '[node name="UpperStairBlock" type="StaticBody3D" parent="." groups=["collision_proxy"]]',
    f"position = Vector3(0.7, {STAIR3 + 1.3:.4f}, {LANDING_Z + 0.06:.4f})",
    "collision_layer = 1", "collision_mask = 0",
    'metadata/_doc = "Keeps him off the junk on the flight above the 3rd floor (it is climbable): a named collision proxy."',
    '[node name="CollisionShape3D" type="CollisionShape3D" parent="UpperStairBlock"]',
    'shape = SubResource("Shape_UpperStairBlock")', ""]))

# --- The lift ---------------------------------------------------------------------
# An old collapsible-gate lift (owner, 3 Dec 2026; kit:
# tools/blender/build_lift_kit.py). In every landing doorway a steel frame and a
# closed collapsible gate (props/lift/lift_gate.tscn), a floor dial over it
# (props/lift/floor_dial.tscn). The car waits at the 3rd floor (script, Scene 4),
# its own gate shut; every dial points there. In the shaft: the car's and the
# counterweight's guide rails, the ropes, the counterweight (low in the shaft,
# as the car is high), and the buffers in the pit. Every gate stays shut, so
# nothing in the shaft can be reached and none of it collides.
LIFT_STOREY = 3                                 # where the car waits
SHAFT_Z = -0.8                                  # middle of the doorways and of the car
CAR_FRONT_X, CAR_DEPTH = -0.23, 1.27            # the car's sill edge (3 cm from the wall), its depth
CAR_X = CAR_FRONT_X - CAR_DEPTH / 2             # -0.865: the car's middle: its rails, ropes, buffer
CAR_HITCH = 2.52                                # top of the car's rope hitch, over its floor
SHAFT_INNER = (-2.0 + T + SHAFT_LINING, -SHAFT_LINING, CORR_N + SHAFT_LINING)   # west x, south z, north z
PIT_FLOOR = -STOREY - PIT_DEPTH                 # -4.2
SHAFT_TOP = 15.0 - SLAB                         # 14.8: under the roof
CW_FRONT_X, CW_X = -1.56, -1.64                 # counterweight: front face, middle of its depth
CW_FOOT, CW_HITCH = 0.3, 2.35                   # its foot with the car at the 3rd floor; hitch over its foot
CW_RAIL_Z = (-1.2, -0.4)
DIAL_Y = 2.33                                   # the dial's axis over the landing floor
GATE = ext_id("PackedScene", "res://props/lift/lift_gate.tscn")
DIAL = ext_id("PackedScene", "res://props/lift/floor_dial.tscn")
FLOOR_MARK = {-1: "B", 0: "G"}


def lift_piece(name, piece, pos, yaw, scale_y=1.0):
    model = ext_id("PackedScene", f"res://assets/models/lift/{piece}.glb")
    props = [f"position = {v3(*pos)}", f"rotation = Vector3(0, {yaw:.6f}, 0)"]
    if scale_y != 1.0:
        props.append(f"scale = Vector3(1, {scale_y:.4g}, 1)")
    tail.append("\n".join([f'[node name="{name}" parent="Lift/Shaft" instance=ExtResource("{model}")]', *props, ""]))


tail.append('[node name="Lift" type="Node3D" parent="."]\n')
tail.append('[node name="Gates" type="Node3D" parent="Lift"]\n')
tail.append('[node name="Dials" type="Node3D" parent="Lift"]\n')
# The car, its ropes and the counterweight move together (props/lift/
# lift_shaft.gd; S2 of the Japanese conversion, M2: it comes down by itself).
tail.append("\n".join([
    '[node name="Shaft" type="Node3D" parent="Lift" node_paths=PackedStringArray("dials")]',
    f'script = ExtResource("{ext_id("Script", "res://props/lift/lift_shaft.gd")}")',
    f"storey_height = {STOREY:g}", f"car_hitch = {CAR_HITCH:g}", f"counterweight_hitch = {CW_HITCH:g}",
    f"shaft_top = {SHAFT_TOP:g}", 'dials = NodePath("../Dials")',
    f'motor_sound = ExtResource("{ext_id("AudioStream", "res://assets/audio/sfx/lift_motor.wav")}")', ""]))
for n in STOREYS:
    y = n * STOREY
    tag = {-1: "Basement", 0: "Ground"}.get(n, f"Floor{n}")
    props = [f"position = {v3(0.0, y, SHAFT_Z)}", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)"]
    if n == LIFT_STOREY:
        props.append(f"tried_lines = {line_array('lift3_0')}")
    tail.append("\n".join([f'[node name="Gate_{tag}" parent="Lift/Gates" instance=ExtResource("{GATE}")]', *props, ""]))
    tail.append("\n".join([
        f'[node name="Dial_{tag}" parent="Lift/Dials" instance=ExtResource("{DIAL}")]',
        f"position = {v3(0.0, y + DIAL_Y, SHAFT_Z)}", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)",
        f'showing = "{FLOOR_MARK.get(LIFT_STOREY, str(LIFT_STOREY))}"', ""]))
car_y = LIFT_STOREY * STOREY
lift_piece("Car", "Lift_Car", (CAR_FRONT_X, car_y, SHAFT_Z), math.pi / 2)
lift_piece("CarRailSouth", "Lift_Rail", (CAR_X, PIT_FLOOR, SHAFT_INNER[1]), math.pi)
lift_piece("CarRailNorth", "Lift_Rail", (CAR_X, PIT_FLOOR, SHAFT_INNER[2]), 0.0)
for i, z in enumerate(CW_RAIL_Z):
    lift_piece(f"CounterweightRail{'NS'[i]}", "Lift_Rail", (SHAFT_INNER[0], PIT_FLOOR, z), math.pi / 2)
lift_piece("Counterweight", "Lift_Counterweight", (CW_FRONT_X, CW_FOOT, SHAFT_Z), math.pi / 2)
lift_piece("CarRopes", "Lift_Ropes", (CAR_X, car_y + CAR_HITCH, SHAFT_Z), math.pi / 2,
           SHAFT_TOP - (car_y + CAR_HITCH))
lift_piece("CounterweightRopes", "Lift_Ropes", (CW_X, CW_FOOT + CW_HITCH, SHAFT_Z), math.pi / 2,
           SHAFT_TOP - (CW_FOOT + CW_HITCH))
lift_piece("CarBuffer", "Lift_Buffer", (CAR_X, PIT_FLOOR, SHAFT_Z), 0.0)
lift_piece("CounterweightBuffer", "Lift_Buffer", (CW_X, PIT_FLOOR, SHAFT_Z), 0.0)

# --- The blood trail ---------------------------------------------------------------
# Scene 4 of the script: leaving 307, "his flashlight catches a dark red smear on
# the floor. He follows the blood trail toward the elevator." Owner, 3 Dec 2026:
# restrained (a drag smear with drips beside it, drying darker at its edges,
# one smudged hand mark), and it ends at the closed 3rd-floor lift gate: under
# it, across the car's floor to a smudged patch, and a hand mark on the car's
# own gate.
# When (owner, 3 Dec 2026, replacing "there from the start"): NOT there on the
# way in. It appears once he leaves 307 with the necklace: the trigger
# Leaving307 in the doorway (needs has_necklace) sets blood_trail_revealed, and
# the Blood node (FlagReveal) shows the marks while the phone torch stutters,
# so they do not pop in under a steady beam.
# [Whose blood it is, and what the lift hides: undecided. Nothing here says.]
# Decals (textures: tools/textures/make_blood_decals.py) along BLOOD_ROUTE: it
# leaves the corridor's south side just outside 307's door, keeps to the free
# middle of the corridor (the clutter stays within 0.47 m of the walls), and
# crosses the landing to the gate.
BLOOD_Y = LIFT_STOREY * STOREY
BLOOD_ROUTE = [(25.55, -0.22), (24.3, -0.62), (21.5, -0.85), (18.0, -0.78), (15.0, -0.88), (11.0, -0.75),
               (7.0, -0.85), (3.5, -0.8), (1.2, -0.8), (0.0, -0.8), (CAR_FRONT_X, -0.8), (-0.9, -0.95),
               (-1.25, -1.1)]
# (decal texture, start and end along the route in metres, strength): smears
# between the two points, drop clusters (one point) and the patch at the end.
BLOOD_MARKS = [
    ("smear_1", 0.0, 1.6, 1.0), ("smear_4", 1.35, 2.95, 0.95), ("drops_2", 3.3, None, 0.9),
    ("smear_2", 3.6, 5.2, 0.85), ("drops_1", 5.9, None, 0.8), ("drops_3", 6.8, None, 0.8),
    ("smear_3", 7.4, 8.8, 0.7), ("drops_2", 9.7, None, 0.75), ("smear_1", 10.4, 12.0, 0.65),
    ("drops_1", 12.9, None, 0.7), ("drops_3", 14.0, None, 0.7), ("smear_4", 14.6, 16.2, 0.7),
    ("drops_2", 17.2, None, 0.75), ("smear_2", 17.9, 19.5, 0.75), ("drops_3", 20.4, None, 0.8),
    ("smear_3", 21.0, 22.5, 0.8), ("smear_1", 22.25, 23.85, 0.9), ("smear_4", 23.6, 25.2, 0.95),
    ("smear_2", 24.95, 26.6, 1.0), ("patch_1", 26.85, None, 1.0),
]
# Smears that follow one another overlap by 25 cm, so a run reads as one mark
# (each tile fades out only over its last 6 cm); a gap is a lift-off or drops.
SMEAR_WIDTH, DROPS_SIZE, PATCH_SIZE = 0.4, 0.3, 0.55
DECAL_DEPTH = 0.1          # the box a floor decal projects through: 5 cm either side of the floor
# The hand mark on the car's gate: in its depth (x), 1.05 m up, left of the
# gate's middle as you face it from the landing; slid down, so it projects
# toward the car (-X) and its texture's +u runs down. 36 cm: the hand and
# its slide.
HAND = ("hand_1", (CAR_FRONT_X - 0.06, BLOOD_Y + 1.05, SHAFT_Z + 0.14), 0.36, 1.0)


def route_point(dist):
    """Point (x, z) and direction (dx, dz) at `dist` metres along BLOOD_ROUTE."""
    left = dist
    for (x0, z0), (x1, z1) in zip(BLOOD_ROUTE, BLOOD_ROUTE[1:]):
        length = math.hypot(x1 - x0, z1 - z0)
        if left <= length or (x1, z1) == BLOOD_ROUTE[-1]:
            t = min(left / length, 1.0)
            return (x0 + t * (x1 - x0), z0 + t * (z1 - z0)), ((x1 - x0) / length, (z1 - z0) / length)
        left -= length
    raise AssertionError("past the end of the route")


def blood_decal(name, tex, pos, rotation, size, strength, normal_fade):
    ids = {k: ext_id("Texture2D", f"res://assets/textures/blood/blood_{tex}_{k}.png")
           for k in ("albedo", "normal", "orm")}
    tail.append("\n".join([
        f'[node name="{name}" type="Decal" parent="Blood"]',
        f"position = Vector3({pos[0]:.4f}, {pos[1]:.4f}, {pos[2]:.4f})",
        f"rotation = Vector3({rotation[0]:.6f}, {rotation[1]:.6f}, {rotation[2]:.6f})",
        f"size = Vector3({size[0]:.4f}, {size[1]:.4f}, {size[2]:.4f})",
        f'texture_albedo = ExtResource("{ids["albedo"]}")',
        f'texture_normal = ExtResource("{ids["normal"]}")',
        f'texture_orm = ExtResource("{ids["orm"]}")',
        f"modulate = Color(1, 1, 1, {strength:g})",
        f"normal_fade = {normal_fade:g}", ""]))


REVEAL = ext_id("Script", "res://story/flag_reveal.gd")
BLOOD_FLICKER, BLOOD_REVEAL_DELAY = 0.9, 0.35   # seconds: the marks appear mid-stutter
tail.append("\n".join([
    '[node name="Blood" type="Node3D" parent="."]', f'script = ExtResource("{REVEAL}")',
    'reveal_flag = &"blood_trail_revealed"', f"flicker_seconds = {BLOOD_FLICKER:g}",
    f"reveal_delay = {BLOOD_REVEAL_DELAY:g}", "", ""]))
for i, (tex, s0, s1, strength) in enumerate(BLOOD_MARKS, start=1):
    if s1 is None:
        (x, z), (dx, dz) = route_point(s0)
        size = PATCH_SIZE if tex.startswith("patch") else DROPS_SIZE
        blood_decal(f"Mark{i:02d}", tex, (x, BLOOD_Y, z), (0.0, math.atan2(-dz, dx), 0.0),
                    (size, DECAL_DEPTH, size), strength, 0.5)
        continue
    (xa, za), _ = route_point(s0)
    (xb, zb), _ = route_point(s1)
    length = math.hypot(xb - xa, zb - za)
    # Texture +x (the way it was dragged) points along the route, toward the lift.
    blood_decal(f"Mark{i:02d}", tex, ((xa + xb) / 2, BLOOD_Y, (za + zb) / 2),
                (0.0, math.atan2(-(zb - za), xb - xa), 0.0), (length, DECAL_DEPTH, SMEAR_WIDTH), strength, 0.5)
tex, pos, size, strength = HAND
blood_decal("HandMark", tex, pos, (0.0, 0.0, -math.pi / 2), (size, 0.07, size), strength, 0.3)

# Framed photographs (props/decor/framed_photo.tscn): old family and studio
# portraits, public-domain photographs of ordinary Japanese people, aged
# (tools/textures/make_photos.py; owner, 18 Dec 2026: "add photos to the
# photo frames ... appropriately"). No print is hung twice. Hung 2 mm off the
# wall at eye level; tilt = hanging crooked.
# name, print, (x, centre y, z), yaw (the way it faces), tilt in degrees
FRAME = ext_id("PackedScene", "res://props/decor/framed_photo.tscn")
FRAME_Y = 1.6
frames = [
    ("G_LobbyPortrait", "elder", (9.0 - 0.002, FRAME_Y, 4.2), -math.pi / 2, 0.0),
    ("F1_Family", "family", (10.72, 3.0 + FRAME_Y, -0.002), math.pi, 1.5),
    ("F1_Couple", "couple", (15.4, 3.0 + FRAME_Y, CORR_N + 0.002), 0.0, -1.0),
    ("F3_Family", "household", (10.3, 9.0 + FRAME_Y, CORR_N + 0.002), 0.0, 6.5),
    ("F3_Elder", "portrait", (16.2, 9.0 + FRAME_Y, -0.002), math.pi, -3.0),
]
tail.append('[node name="Frames" type="Node3D" parent="."]\n')
for k, (name, picture, (x, y, z), yaw, tilt) in enumerate(frames):        # a corridor's on its lining, if lined
    n = int(y // STOREY)
    if n in CORRIDOR_STOREYS and -1.7 < z < 0.1:
        side = "south" if z > -0.8 else "north"
        face = corridor_face(n, side, x - 0.3, x + 0.3)
        frames[k] = (name, picture, (x, y, face - 0.002 if side == "south" else face + 0.002), yaw, tilt)
for name, picture, (x, y, z), yaw, tilt in frames:
    photo = ext_id("Texture2D", f"res://assets/textures/photos/photo_{picture}_albedo.jpg")
    tail.append("\n".join([
        f'[node name="{name}" parent="Frames" instance=ExtResource("{FRAME}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})",
        f"rotation = Vector3(0, {yaw:.6f}, {math.radians(tilt):.6f})",
        f'picture = ExtResource("{photo}")', ""]))

# Exposed plumbing along the top of every corridor's north wall: a painted
# water main with a thinner line under it, strapped to the wall, coupled
# every 6 m, turning up through the ceiling at the stair end and running into
# the end wall. Above the door numbers (their text ends at 2.48 m) and out of
# reach, so visual only (group "visual_only"); the tube lights throw its
# shadow down the wall.
PIPES = (("Main", 0.03, 2.66, 0.025, 3.45), ("Line", 0.018, 2.56, 0.012, 3.33))   # name, radius, height, off the wall, west end x
PIPE_EAST = END_X + 0.01     # 1 cm into the end wall
STRAP_XS = [4.5 + 3.0 * i for i in range(8)]
COUPLING_XS = (9.0, 15.0, 21.0)
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="Pipe_paint"]', 'resource_name = "pipe_paint_green"',
    "albedo_color = Color(0.2, 0.27, 0.25, 1)", "metallic = 0.2", "roughness = 0.55", "",
    '[sub_resource type="StandardMaterial3D" id="Pipe_galvanised"]', 'resource_name = "pipe_galvanised"',
    "albedo_color = Color(0.42, 0.41, 0.38, 1)", "metallic = 0.5", "roughness = 0.5", "",
    '[sub_resource type="StandardMaterial3D" id="Pipe_iron"]', 'resource_name = "pipe_strap_iron"',
    "albedo_color = Color(0.1, 0.09, 0.08, 1)", "metallic = 0.5", "roughness = 0.6", ""]))
for pname, radius, height, _, west in PIPES:
    mat = "Pipe_paint" if pname == "Main" else "Pipe_galvanised"
    for part, length in (("run", PIPE_EAST - west), ("riser", STOREY - SLAB + 0.01 - height)):
        subs.append("\n".join([
            f'[sub_resource type="CylinderMesh" id="Pipe_{pname}_{part}"]', f'material = SubResource("{mat}")',
            f"top_radius = {radius}", f"bottom_radius = {radius}", f"height = {length:.4f}",
            "radial_segments = 10", "rings = 1", ""]))
    subs.append("\n".join([
        f'[sub_resource type="SphereMesh" id="Pipe_{pname}_elbow"]', f'material = SubResource("{mat}")',
        f"radius = {radius * 1.1:.4f}", f"height = {radius * 2.2:.4f}", "radial_segments = 10", "rings = 6", ""]))
subs.append("\n".join([
    '[sub_resource type="CylinderMesh" id="Pipe_coupling"]', 'material = SubResource("Pipe_paint")',
    "top_radius = 0.037", "bottom_radius = 0.037", "height = 0.07", "radial_segments = 10", "rings = 1", "",
    '[sub_resource type="BoxMesh" id="Pipe_strap"]', 'material = SubResource("Pipe_iron")',
    "size = Vector3(0.03, 0.074, 0.089)", ""]))
ALONG_X = "0, -1, 0, 1, 0, 0, 0, 0, 1"    # a cylinder's Y axis laid along X
ALONG_Z = "1, 0, 0, 0, 0, -1, 0, 1, 0"    # ...and along Z
UPRIGHT = "1, 0, 0, 0, 1, 0, 0, 0, 1"


def pipe_part(parent, name, mesh, basis, x, y, z):
    tail.append("\n".join([
        f'[node name="{name}" type="MeshInstance3D" parent="{parent}" groups=["visual_only"]]',
        f"transform = Transform3D({basis}, {x:.4f}, {y:.4f}, {z:.4f})", f'mesh = SubResource("{mesh}")', ""]))


tail.append('[node name="Pipes" type="Node3D" parent="."]\n')
for n in CORRIDOR_STOREYS:
    floor = f"Floor{n}"
    tail.append(f'[node name="{floor}" type="Node3D" parent="Pipes"]\n')
    y0 = n * STOREY
    for pname, radius, height, off, west in PIPES:
        pz = CORR_N + off + radius
        top = STOREY - SLAB + 0.01
        pipe_part(f"Pipes/{floor}", pname, f"Pipe_{pname}_run", ALONG_X, (west + PIPE_EAST) / 2, y0 + height, pz)
        pipe_part(f"Pipes/{floor}", f"{pname}Riser", f"Pipe_{pname}_riser", UPRIGHT, west, y0 + (height + top) / 2, pz)
        pipe_part(f"Pipes/{floor}", f"{pname}Elbow", f"Pipe_{pname}_elbow", UPRIGHT, west, y0 + height, pz)
    _, radius, height, off, _ = PIPES[0]
    for i, sx in enumerate(STRAP_XS):
        pipe_part(f"Pipes/{floor}", f"Strap{i}", "Pipe_strap", UPRIGHT, sx, y0 + height, CORR_N + 0.001 + 0.089 / 2)
    for i, cx in enumerate(COUPLING_XS):
        pipe_part(f"Pipes/{floor}", f"Coupling{i}", "Pipe_coupling", ALONG_X, cx, y0 + height, CORR_N + off + radius)

tail.append('[node name="Ramps" type="Node3D" parent="."]\n')
# A flight runs along Z (the stairwell's) or, with {"axis": "x"}, along X (the
# generator room's steps: their lane is then a z range, "start" an x).
for name, (lx0, lx1), s, d, base, risers, *more in ramps:
    opts = more[0] if more else {}
    run = opts.get("run", RUN)
    foot = (s - d * run, base)
    end = (s + d * (risers - 1) * run, base + RISE * risers)
    length = math.hypot(end[0] - foot[0], end[1] - foot[1])
    ma, my = (foot[0] + end[0]) / 2, (foot[1] + end[1]) / 2
    sid = f"Shape_{name}"
    if opts.get("axis", "z") == "z":
        angle = math.atan2(RISE, run) * (1 if d < 0 else -1)
        ny, nz = math.cos(angle), math.sin(angle)
        subs.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = {v3(lx1 - lx0, 0.2, round(length, 4))}\n')
        meta = ('{"lane_x0": %g, "lane_x1": %g, "start_z": %.6f, "dir": %d, "base_y": %g, "risers": %d, "run": %.6f, "rise": %g}'
                % (lx0, lx1, s, d, base, risers, run, RISE))
        place = [f"position = {v3((lx0 + lx1) / 2, my - ny * 0.1, ma - nz * 0.1)}", f"rotation = Vector3({angle:.6f}, 0, 0)"]
    else:
        # Turned about Z: up toward +X for d > 0. Written to the micrometre.
        angle = math.atan2(RISE, run) * (1 if d > 0 else -1)
        nx, ny = -math.sin(angle), math.cos(angle)
        subs.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = Vector3({length:.6f}, 0.2, {lx1 - lx0:.6f})\n')
        meta = ('{"axis": "x", "lane_z0": %g, "lane_z1": %g, "start_x": %.6f, "dir": %d, "base_y": %g, "risers": %d, "run": %.6f, "rise": %g}'
                % (lx0, lx1, s, d, base, risers, run, RISE))
        place = [f"position = Vector3({ma - nx * 0.1:.6f}, {my - ny * 0.1:.6f}, {(lx0 + lx1) / 2:.6f})",
                 f"rotation = Vector3(0, 0, {angle:.6f})"]
    tail.append("\n".join([
        f'[node name="{name}" type="StaticBody3D" parent="Ramps" groups=["collision_proxy"]]', *place,
        f"metadata/flight = {meta}", "",
        f'[node name="CollisionShape3D" type="CollisionShape3D" parent="Ramps/{name}"]',
        f'shape = SubResource("{sid}")', ""]))

# The flooded generator room's water, fog, unseen steps and ambience
# (props/water/flood_room.tscn), its node at the water's surface in the room's
# middle. No unseen step lands on the stairs (and their walls) or on the
# plinth, or in a column.
FLOOD = ext_id("PackedScene", "res://props/water/flood_room.tscn")
_px0, _px1, _pz0, _pz1 = GEN_PLINTH
GEN_DRY = [(GEN_X0, GEN_STAIR_Z[0] - T, GEN_STEP_X - GEN_X0, GEN_STAIR_Z[1] - GEN_STAIR_Z[0] + 2 * T),
           (_px0 - GEN_RUN, _pz0, _px1 - _px0 + GEN_RUN, _pz1 - _pz0)]
tail.append("\n".join([
    f'[node name="FloodRoom" parent="." instance=ExtResource("{FLOOD}")]',
    f"position = {v3((GEN_X0 + GEN_X1) / 2, GEN_FLOOR + GEN_WATER, (GEN_Z0 + GEN_Z1) / 2)}",
    f"size = Vector2({GEN_X1 - GEN_X0:g}, {GEN_Z1 - GEN_Z0:g})",
    f"depth = {GEN_WATER:g}",
    "wade_steps = Array[AudioStream]([" + ", ".join(
        f'ExtResource("{ext_id("AudioStream", f"res://assets/audio/sfx/wade_step_{i}.wav")}")' for i in (1, 2, 3)) + "])",
    f'ambience = ExtResource("{ext_id("AudioStream", "res://assets/audio/sfx/flooded_room_loop.wav")}")',
    "dry = Array[Rect2]([" + ", ".join(f"Rect2({x:g}, {z:g}, {w:g}, {h:g})" for x, z, w, h in GEN_DRY) + "])",
    "posts = PackedVector2Array(" + ", ".join(f"{x:g}, {z:g}" for x, z in GEN_COLUMNS) + ")",
    "leaks = PackedVector3Array(" + ", ".join(f"{x:g}, {y:g}, {z:g}" for x, y, z in GEN_LEAKS) + ")",
    # A battery lantern left on the plinth's south-west corner, off his way
    # round the generator (owner, 21 Dec 2026: the room "looks very plain"):
    # with the power out the one light in it besides his torch.
    f"lantern_at = {v3(_px0 + 0.2, GEN_PLINTH_TOP, _pz0 + 0.25)}", ""]))

# Overhead in the flooded room, out of reach (over 3 m above its floor), so
# visual only: a painted main and a galvanised line along the north wall on
# iron brackets, and a cable tray down the south side hung on rods from the
# ceiling, all from wall to wall.
GEN_OVERHEAD = (  # name, mesh, radius or (w, h), y, z
    ("Main", 0.07, GEN_CEIL - 0.45, GEN_Z0 + 0.12 + 0.07),
    ("Line", 0.035, GEN_CEIL - 0.7, GEN_Z0 + 0.1 + 0.035),
)
GEN_TRAY = (0.4, 0.07, GEN_CEIL - 0.5, 2.6)        # width, height, y of its top, z of its middle
GEN_RUN_X = (GEN_X0 - 0.01, GEN_X1 + 0.01)         # 1 cm into the west and east walls
subs.append("\n".join([
    *[f'[sub_resource type="CylinderMesh" id="GenPipe_{pname}"]\n'
      f'material = SubResource("{"Pipe_paint" if pname == "Main" else "Pipe_galvanised"}")\n'
      f"top_radius = {r}\nbottom_radius = {r}\nheight = {GEN_RUN_X[1] - GEN_RUN_X[0]:.4f}\n"
      "radial_segments = 12\nrings = 1\n" for pname, r, _, _ in GEN_OVERHEAD],
    '[sub_resource type="BoxMesh" id="GenPipe_bracket"]', 'material = SubResource("Pipe_iron")',
    "size = Vector3(0.05, 0.05, 1)", "",
    '[sub_resource type="BoxMesh" id="GenTray"]', 'material = SubResource("Pipe_galvanised")',
    f"size = Vector3({GEN_RUN_X[1] - GEN_RUN_X[0]:.4f}, {GEN_TRAY[1]}, {GEN_TRAY[0]})", "",
    '[sub_resource type="CylinderMesh" id="GenTray_rod"]', 'material = SubResource("Pipe_iron")',
    f"top_radius = 0.008\nbottom_radius = 0.008\nheight = {GEN_CEIL - GEN_TRAY[2] + 0.01:.4f}\nradial_segments = 6\nrings = 1", ""]))
tail.append('[node name="GenRoomOverhead" type="Node3D" parent="."]\n')
mid_x = (GEN_RUN_X[0] + GEN_RUN_X[1]) / 2
for pname, r, py, pz in GEN_OVERHEAD:
    pipe_part("GenRoomOverhead", pname, f"GenPipe_{pname}", ALONG_X, mid_x, py, pz)
for i, bx in enumerate(x + 0.5 for x in range(22, 45, 3)):
    # A bracket from the wall under both pipes: its length is set by scaling Z.
    for pname, r, py, pz in GEN_OVERHEAD:
        reach = pz - GEN_Z0 + 0.01                          # 1 cm into the wall
        tail.append("\n".join([
            f'[node name="Bracket{pname}{i}" type="MeshInstance3D" parent="GenRoomOverhead" groups=["visual_only"]]',
            f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, {reach:.4f}, {bx:.4f}, {py - r - 0.025:.4f}, {GEN_Z0 - 0.01 + reach / 2:.4f})",
            'mesh = SubResource("GenPipe_bracket")', ""]))
pipe_part("GenRoomOverhead", "Tray", "GenTray", UPRIGHT, mid_x, GEN_TRAY[2] - GEN_TRAY[1] / 2, GEN_TRAY[3])
for i, rx in enumerate(x + 0.5 for x in range(22, 45, 3)):
    for side in (-1, 1):
        pipe_part("GenRoomOverhead", f"Rod{i}{'N' if side < 0 else 'S'}", "GenTray_rod", UPRIGHT, rx,
                  (GEN_CEIL + 0.01 + GEN_TRAY[2]) / 2, GEN_TRAY[3] + side * (GEN_TRAY[0] / 2 - 0.03))

# Cross feeds from the north main. The wet flanges are the origins of the
# drops below; the slack cable runs from a feed to the tray or the next post.
rust = MAT["rust"]
for name, radius, length in (("Branch", 0.068, 12.01), ("Flange", 0.108, 0.105),
                             ("Clamp", 0.082, 0.05), ("Hanger", 0.009, 0.6)):
    subs.append("\n".join([f'[sub_resource type="CylinderMesh" id="Flood{name}"]',
                           f'material = ExtResource("{rust}")', f"top_radius = {radius}", f"bottom_radius = {radius}",
                           f"height = {length}", "radial_segments = 24", "rings = 1", ""]))
for i, (x, y, z) in enumerate(GEN_LEAKS):
    pipe_part("GenRoomOverhead", f"Feed{i}", "FloodBranch", ALONG_Z, x, -0.835, -2.0)
    pipe_part("GenRoomOverhead", f"Joint{i}", "FloodFlange", ALONG_Z, x, -0.835, z)
    for j, at in enumerate((-6.4, -4.65, 1.15, 3.45)):
        pipe_part("GenRoomOverhead", f"Clamp{i}_{j}", "FloodClamp", ALONG_Z, x, -0.835, at)
        pipe_part("GenRoomOverhead", f"Support{i}_{j}", "FloodHanger", UPRIGHT, x, -0.49, at)

spans = []
for x, fall in zip(GEN_CROSS, (0.7, 0.43, 0.92)):
    for dx, sag, r in ((0.0, fall, 0.019), (0.03, fall * 0.69, 0.012)):
        spans.append(((x + dx, -0.83, -5.4), (x + 0.24 + dx, -0.74, 2.6), sag, r))
for a, b in zip(GEN_CROSS, GEN_CROSS[1:]):
    spans.append(((a, -0.83, -4.4), (b, -0.83, -4.55), 0.64, 0.024))


def cables(name, runs):
    tail.append("\n".join([
        f'[node name="{name}" type="MeshInstance3D" parent="."]',
        f'script = ExtResource("{ext_id("Script", "res://levels/street/overhead_cables.gd")}")',
        "span_ends = PackedVector3Array(" + ", ".join(f"{x:g}, {y:g}, {z:g}" for a, b, _, _ in runs for x, y, z in (a, b)) + ")",
        "span_sags = PackedFloat32Array(" + ", ".join(f"{s:g}" for _, _, s, _ in runs) + ")",
        "span_radii = PackedFloat32Array(" + ", ".join(f"{r:g}" for _, _, _, r in runs) + ")", ""]))


cables("FloodCables", spans)
cables("HouseCables", [
    ((16.69, 2.62, -3.33), (19.12, 2.23, -3.13), 0.23, 0.014),
    ((22.12, 2.25, -3.13), (24.61, 2.72, -3.58), 0.19, 0.022),
    ((8.54, 8.68, -3.4), (10.87, 8.69, -3.9), 0.36, 0.014),
    ((13.74, 8.63, -3.71), (13.29, 8.45, -2.17), 0.24, 0.012),
    ((2.74, 11.74, 3.47), (5.22, 11.7, 1.93), 0.44, 0.018),
    ((2.75, 11.78, 3.43), (5.18, 11.69, 1.91), 0.3, 0.01),
    ((7.19, 11.7, 3.6), (8.66, 11.55, 4.82), 0.36, 0.014),
    *[((x, -0.45, -4.5), (x + 0.45, -0.19, 1.47), sag, 0.022)
      for x, sag in ((6.7, 0.38), (6.79, 0.26), (14.35, 0.49), (18.97, 0.32))],
])
services = combiner("ServicePipes")
for z, r in ((-4.5, 0.065), (-4.77, 0.042)):
    node(uniq(services, "Main"), "CSGCylinder3D", services, [
        f"position = {v3(12.08, -0.45, z)}", f"rotation = Vector3(0, 0, {SIDEWAYS:.7f})",
        f"height = 17.86", f"radius = {r}", "sides = 16", f'material = ExtResource("{rust}")'])
for x in (4.7, 8.2, 11.7, 15.2, 18.7):
    box(services, "Saddle", x - 0.03, x + 0.03, -0.55, -0.48, -4.94, -4.33, "enamel")
    for z in (-4.9, -4.37):
        rail(services, "ThreadedRod", x, -0.36, z, 0.35, 0.012)

# Small die-cast switchgear from the street kit. The steel enclosures
# underneath are solid; only the protruding switches are decorative.
tail.append('[node name="Switchgear" type="Node3D" parent="."]\n')
for i in range(6):
    model = ext_id("PackedScene", "res://assets/models/urban/Switch_Box.glb")
    tail.append("\n".join([
        f'[node name="Switch{i}" parent="Switchgear" groups=["visual_only"] instance=ExtResource("{model}")]',
        f"position = {v3(19.0 + 0.64 * i, 1.38, -3.214)}", "rotation = Vector3(0, 3.141593, 0)", ""]))

tail.append('[node name="Doors" type="Node3D" parent="."]\n')
# Door leaves (props kit Door_Panelled, owner 3 Dec 2026): varnished wood on
# the looked-after ground and 1st floors; on the run-down floors above and in
# the basement, dark paint flaking off the wood. The compound gate is steel
# (owner, 4 Dec 2026: "the main gate should be like a steel gate"; props kit
# Gate_Steel, props/door/steel_gate.tscn) in its own rusted paint.
# [The generator-room door is still the flat's door model: a steel door is to come.]
PEELING = ext_id("Material", "res://assets/materials/kit/wood_paint_peeling.tres")
STEEL_GATE = ext_id("PackedScene", "res://props/door/steel_gate.tscn")


# Owner's playtest list, 7 Dec 2026, point 11: "doors and windows all look
# the same ... boards nailed, a broken door you can see through, creative
# stuff". Of the doors that never open (props kit pieces, tools/blender/
# build_props_kit.py "Doors and the gate, varied"; fitted by door.gd when the
# game runs): some nailed shut with boards (no padlock), some behind a steel
# grille door with the padlock on the grille. 203's leaf is broken through
# (below). None on the 3rd floor (the story floor keeps its stage); the 4th
# is never reached.
BOARDED_DOORS = ("106", "204", "207")
GRILLE_DOORS = ("102", "105", "G-6")
# Dressing on the corridor wall round some doors (no collision, never in the
# way): a dried marigold-and-mango-leaf toran over the doorway, a nameplate
# (blank brass) beside it on the latch side. [Whose names: TBD, so blank.]
# Matsubara Heights (the Japanese conversion): the torans are retired; the
# blank plates stay (a 表札 holder beside a door); padlocked doors carry a
# paper 空室 plate instead (Japanese signs, below).
TORAN_DOORS = ()
NAMEPLATE_DOORS = ("G-2", "G-4", "G-5", "101", "102", "104", "107", "201", "202", "205", "208")
NAMEPLATE_UP = 1.55                           # its middle, above the floor
NAMEPLATE_OFF = 0.25                          # its middle, past the doorway's latch side


def door_finish(y, kind):
    if kind == "gate":
        return None
    return None if kind != "generator" and 0.0 <= y < 2 * STOREY else PEELING


for name, label, (x, y, z), yaw, angle, kind in doors:
    props = [f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
             f"open_angle_degrees = {angle}"]
    if door_finish(y, kind):
        props.append(f'finish = ExtResource("{door_finish(y, kind)}")')
    if kind == "gate":
        # It bangs shut behind him after his "Hello?" (StairsSighting); run out
        # through it in Scene 12, it swings out over the pavement, away from him.
        props += ["start_angle_degrees = 35.0", "push_open_on_contact = true", "swings_both_ways = true",
                  f'slam_sound = ExtResource("{ext_id("AudioStream", "res://assets/audio/sfx/gate_slam.wav")}")',
                  f"first_locked_lines = {line_array('gate_locked_1')}"]
    elif name == "Door_307":
        # S8: locked until he slips past the watcher with the key; then ajar (a
        # door swings to its start angle when its flag frees it).
        props += ["locked = true", f'unlock_flag = &"{CHAIN_DOORS["307"]}"', "push_open_on_contact = true",
                  f"start_angle_degrees = {angle * AJAR:g}"]
    elif name in ("Door_GeneratorRoom", "Door_Basement"):
        # S9: the power cut lets him down to the generator.
        props += ["locked = true", f'unlock_flag = &"{BASEMENT_OPENS}"', "push_open_on_contact = true"]
    elif label in OPTIONAL_FLATS:
        # Ajar from the start, or (on the chain) shut and locked until its
        # flag, then ajar: a door swings to its start angle when freed.
        props += ["push_open_on_contact = true", f"start_angle_degrees = {angle * AJAR:g}"]
        if OPTIONAL_FLATS[label]["door"] == "chain":
            props += ["locked = true", f'unlock_flag = &"{CHAIN_DOORS[label]}"']
        if name == "Door_203":
            # Broken through (owner's playtest list, point 11): the props kit's
            # Door_Panelled_Broken, its collision built round the hole (door.gd).
            props += ["broken = true"]
    else:
        props += ["locked = true"]
        if label in BOARDED_DOORS:
            props += ["boarded = true"]
        elif kind in ("south", "north") and label not in LIT_FLATS:
            props += ["padlocked = true"]
            if label in GRILLE_DOORS:
                props += ["grille = true"]
    scene = STEEL_GATE if kind == "gate" else DOOR
    tail.append("\n".join([f'[node name="{name}" parent="Doors" instance=ExtResource("{scene}")]', *props, ""]))

TORAN = ext_id("PackedScene", "res://assets/models/props/Door_Toran.glb")
NAMEPLATE = ext_id("PackedScene", "res://assets/models/props/Door_Nameplate.glb")
tail.append('[node name="DoorDressing" type="Node3D" parent="."]\n')
door_dressing = []          # (node name, scene, (x, y, z), yaw): checked by building_test
vacant_plates = []          # (door label, (x, y, z) on the wall face, yaw facing the corridor)
for name, label, (x, y, z), yaw, angle, kind in doors:
    if kind not in ("south", "north"):
        continue
    face, turn = (0.0, math.pi) if kind == "south" else (CORR_N, 0.0)     # the corridor's face of the wall
    padlocked = label not in OPTIONAL_FLATS and name != "Door_307" and label not in BOARDED_DOORS
    # Not on the 3rd floor (the story floor keeps its stage) nor the 4th (never reached).
    if padlocked and label not in NAMEPLATE_DOORS and label[0] not in "34":
        vacant_plates.append((label, (x + DOOR_W + NAMEPLATE_OFF, y + NAMEPLATE_UP, face), turn))
    # Both kit pieces stand off the wall toward their +Z, pivot on the wall face.
    if label in TORAN_DOORS:
        door_dressing.append((f"Toran_{label}", TORAN, (x + DOOR_W / 2, y + DOOR_H, face), turn))
    if label in NAMEPLATE_DOORS:
        door_dressing.append((f"Nameplate_{label}", NAMEPLATE, (x + DOOR_W + NAMEPLATE_OFF, y + NAMEPLATE_UP, face), turn))
for dname, scene, (dx, dy, dz), turn in door_dressing:
    tail.append("\n".join([
        f'[node name="{dname}" parent="DoorDressing" instance=ExtResource("{scene}")]',
        f"position = Vector3({dx:.4f}, {dy:.4f}, {dz:.4f})", f"rotation = Vector3(0, {turn:.6f}, 0)", ""]))

# Owner, 3 Dec 2026: on the locked generator-room door, "a note like a sticky
# note saying that the keys should be with the security" (the script's Scene 6
# has that note in a maintenance area). It is stuck on the leaf, on the hall's
# side (-X), at 1.5 m, toward the hinge (the handle is at the other edge), so
# it rattles with the door. [Its text: story/items/sticky_note_generator_key.tres, DRAFT.]
STICKY = ext_id("PackedScene", "res://props/decor/sticky_note.tscn")
LEAF = (0.05, 2.08, 0.98)                       # props/door/door.gd PANEL_SIZE: the panel's middle is 1.04 m up
# [Retired with the Puja story, 5 Dec 2026: the note is no longer stuck on.]

# Street windows (owner, 3 Dec 2026; tools/blender/build_window_kit.py): every
# opening in the street facade gets a window like the neighbours': wooden
# frame and glazed shutters, iron grill, sill and sunshade, dark night glass.
# Pivot on the outer face at the sill, so no turn is needed. The windows of
# flats nobody enters have curtains drawn (one fabric per flat, now and then
# a pair left a hand's width apart); the lobby, the flats the player enters
# and the lit flats get none (their insides are what shows, or a lit stand-in).
WINDOW = ext_id("PackedScene", "res://assets/models/windows/Window_Grilled.glb")
FABRICS = ("Maroon", "Floral", "Blue", "Cream")
CURTAINS = {(parted, f): ext_id("PackedScene", f"res://assets/models/windows/Curtain_{'Parted' if parted else 'Closed'}_{f}.glb")
            for parted in (False, True) for f in FABRICS}
CURTAIN_307 = ext_id("PackedScene", "res://props/decor/curtain_backlit.tscn")
FLAT_307_BAY = (3, 3)                       # storey, bay: x 21..27
tail.append('[node name="Windows" type="Node3D" parent="."]\n')
# Point 11 again: the first window of two flats nobody enters has lost its
# upper panes (Window_Grilled_Broken), and one has boards nailed across it
# (Window_Boards, on the unit's own transform).
WINDOW_BROKEN = ext_id("PackedScene", "res://assets/models/windows/Window_Grilled_Broken.glb")
WINDOW_BOARDS = ext_id("PackedScene", "res://assets/models/windows/Window_Boards.glb")
BROKEN_WINDOW_BAYS = {(2, 0), (4, 2)}
BOARDED_WINDOW_BAY = (1, 0)
seen_bays = set()
for i, (n, k, cx, sill) in enumerate(street_windows):
    where = f"{n}_{round(cx * 100):04d}"
    pos = f"position = {v3(cx, sill, SOUTH_FACADE + T)}"
    first_in_bay = (n, k) not in seen_bays
    seen_bays.add((n, k))
    unit = WINDOW_BROKEN if first_in_bay and (n, k) in BROKEN_WINDOW_BAYS else WINDOW
    tail.append("\n".join([f'[node name="Window{where}" parent="Windows" instance=ExtResource("{unit}")]', pos, ""]))
    if first_in_bay and (n, k) == BOARDED_WINDOW_BAY:
        tail.append("\n".join([f'[node name="Boards{where}" parent="Windows" instance=ExtResource("{WINDOW_BOARDS}")]', pos, ""]))
    if not room_at(n, k) and not lit_bay(n, k):
        fabric = FABRICS[(3 * n + 5 * k) % len(FABRICS)]
        parted = (n + 2 * k + i) % 4 == 1
        tail.append("\n".join([f'[node name="Curtain{where}" parent="Windows" instance=ExtResource("{CURTAINS[(parted, fabric)]}")]',
                               pos, ""]))
    elif (n, k) == FLAT_307_BAY:
        # 307's bedroom (owner, 4 Dec 2026, Phase 2: "replace the 307 glowing
        # stand-in with a real curtain lit through the fabric"): closed cream
        # curtains on both its windows, seen from the room and from the
        # street, which its lamp (Flat307Lamp) shows through.
        tail.append("\n".join([f'[node name="Curtain{where}" parent="Windows" instance=ExtResource("{CURTAIN_307}")]',
                               pos, ""]))

# Numbers (owner, 23 Dec 2026: "the text written on the elevator and the doors to
# each room for ex 1F and all that need to improved it does not go well"; they
# were flat painted words): an enamel plate over every door and by the lift
# (props/signs/number_plate.gd), and the floor's number stencilled big on the
# wall he faces as he comes off the stairs, worn (FLOOR_PAINT, a decal like the
# graffiti). Neither glows (owner, 3 Dec 2026). building_test checks them.
LABEL_PAINT = ["shaded = true", "double_sided = false", "outline_size = 0"]
SIGN_FONT = ext_id("FontVariation", tt.SIGN_FONT)
NUMBER_PLATE = ext_id("Script", "res://props/signs/number_plate.gd")
tail.append('[node name="Signs" type="Node3D" parent="."]\n')
for words, (x, y, z), yaw in plates:
    tail.append("\n".join([
        f'[node name="Plate{words}" type="MeshInstance3D" parent="Signs"]',
        f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        f'script = ExtResource("{NUMBER_PLATE}")', f'text = "{words}"', ""]))
FLOOR_PAINT = 0.95         # the stencil's square (m), its number 0.52 of it tall
tail.append('[node name="FloorPaint" type="Node3D" parent="."]\n')
for n in STOREYS:
    # 1F: the lobby's west wall, between the lift and the noticeboard; elsewhere
    # the landing's south wall.
    (x, z), (nx, nz) = ((0.0, 1.12), (1, 0)) if n == 0 else ((1.05, 0.0), (0, -1))
    words = shown_floor(n).split()[-1]
    tail.append("\n".join([
        f'[node name="Floor{words}" type="Decal" parent="FloorPaint"]',
        f"position = {v3(x, n * STOREY + 1.72, z)}", f"rotation = Vector3({math.pi / 2:.6f}, {math.atan2(nx, nz):.6f}, 0)",
        f"size = Vector3({FLOOR_PAINT:g}, 0.12, {FLOOR_PAINT:g})",
        f'texture_albedo = ExtResource("{ext_id("Texture2D", f"res://assets/textures/signs/floor_{words.lower()}.png")}")',
        "normal_fade = 0.5", "upper_fade = 0.05", "lower_fade = 0.05",
        "distance_fade_enabled = true", "distance_fade_begin = 16.0", "distance_fade_length = 4.0", ""]))

# Japanese signs (the Japanese conversion, M5; their words are the text
# table's): printed on a plate (paper, plastic or the green exit sign), the
# lettering 1 mm in front of it, the plate 1 mm off its wall (no two faces in
# one plane). Visual only.
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="SignPaper"]', "albedo_color = Color(0.78, 0.76, 0.7, 1)",
    "roughness = 0.95", ""]))
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="SignPlastic"]', "albedo_color = Color(0.86, 0.86, 0.84, 1)",
    "roughness = 0.5", ""]))
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="SignExitGreen"]', "albedo_color = Color(0.05, 0.42, 0.2, 1)",
    "emission_enabled = true", "emission = Color(0.1, 0.75, 0.35, 1)", "emission_energy_multiplier = 0.6",
    "roughness = 0.4", ""]))
JP_SIGNS = []      # (name, text, centre (x, y, z), yaw, plate (w, h), plate material, ink colour, font size, parent, hang)
EXIT_DEPTH, STEM = 0.025, 0.012               # a hanging sign's box depth; its stem's thickness


def jp_sign(name, text, at, yaw, plate, material, ink=(0.08, 0.07, 0.06), size=40, parent="JapaneseSigns", hang=None):
    """A sign on a wall (a quad 1 mm off it), or, given hang (the ceiling's
    height), a double-faced box hung from the ceiling on a stem."""
    JP_SIGNS.append((name, text, at, yaw, plate, material, ink, size, parent, hang))


# 空室 on every padlocked door without a nameplate (the plate's place).
for label, (x, y, z), turn in vacant_plates:
    out = -1.0 if turn == math.pi else 1.0          # off the wall toward the corridor
    jp_sign(f"Vacant_{label}", tt.ja("sign.vacant"), (x, y, z + out * 0.001), turn, (0.16, 0.07), "SignPaper", size=30)
# 非常口 at every stair head: since 18 Dec 2026 the lit exit signs of the
# "Scare detailing" block below (EXIT_SIGNS), under the same names.
# 管理人室 over the caretaker's desk, on the street wall.
_, _, (cdx, _, cdz), _ = next(c for c in clutter if c[0] == "G_Desk")
jp_sign("CaretakerRoom", tt.ja("sign.caretaker_room"), (cdx, 2.45, SOUTH_FACADE - 0.001), math.pi, (0.42, 0.12),
        "SignPlastic", size=44)
# 水漏れ注意 by the opened riser in the flat over 103 (it reads 303).
LEAK_SIGN_X = 10.62        # beside the riser (RISER_X 10.3, below; its pipe stands out to z 0.248), on bare wall
jp_sign("WaterLeak203", tt.ja("sign.water_leak"), (LEAK_SIGN_X, 2 * STOREY + 1.55, 0.2 + 0.001), 0.0, (0.3, 0.1),
        "SignPaper",
        size=34)
# 発電機室 by the basement's steel door, 倉庫 by the store's padlocked one.
jp_sign("GeneratorRoom", tt.ja("sign.generator_room"), (21.0, -STOREY + 2.33, -2.0), -math.pi / 2, (0.5, 0.15), "SignPlastic",
        ink=(0.42, 0.05, 0.03), size=44)
jp_sign("Basement", tt.ja("sign.basement"), (0.0, -STOREY + 1.86, -1.5), math.pi / 2, (0.16, 0.08), "SignPlastic", size=30)
jp_sign("StoreRoom", tt.ja("sign.store"), (20.0 + NAMEPLATE_OFF + 0.04, 2 * STOREY + NAMEPLATE_UP, CORR_N), 0.0, (0.2, 0.09),
        "SignPlastic", size=34)
# 立入禁止 on a rope across the flight above the 3rd floor (the top floor stays shut).
NO_ENTRY_ROPE = (STAIR3 + 1.31, LANDING_Z - 0.06)    # its middle (y, z); 12 mm thick, wall to wall and into both
# The paper folded over the rope: its top edge at the rope's middle, 1 mm in front of it.
jp_sign("NoEntryTop", tt.ja("sign.no_entry"), (0.7, NO_ENTRY_ROPE[0] - 0.06, NO_ENTRY_ROPE[1] + 0.006 + 0.001), 0.0,
        (0.34, 0.12), "SignPaper",
        ink=(0.55, 0.04, 0.03), size=44)
# エレベーター点検中 taped to the ground floor's lift gate, once the lift has
# shown him its figure (S2: the lift then stays dead).
# The gate's lattice faces the lobby at x -0.08 (build_lift_kit.py), its collider at -0.074: tied on, 2.5 mm out.
jp_sign("LiftInspection", tt.ja("sign.lift_inspection").replace("点検", "\n点検"), (-0.0725, 1.45, SHAFT_Z), math.pi / 2,
        (0.34, 0.2), "SignPaper", size=20, parent="LiftNotice")
# Folding gates across the stairs (owner, 23 Dec 2026: "we would rather block the way up
# past 2nd floor since we have something to achieve in that floor and it finally gets
# unlocks when we get the stuff done"): padlocked at the foot of the flight up from a
# storey until its own work is done (props/stair_gate/). 2F's opens with a clatter he hears
# in 203, once the water comes through its ceiling; 3F's is found open after the knocks,
# since Maya's peek past it is quiet. The west post stands against the lift's wall, the
# east one against the end of the wall between the flights. Each has its notice tied on.
STAIR_GATE = ext_id("PackedScene", "res://props/stair_gate/stair_gate.tscn")
STAIR_GATE_Z = LANDING_Z + 0.03
NOTICE_PAPER = ext_id("Texture2D", "res://assets/textures/signs/notice_paper.jpg")     # tools/textures/make_signs.py
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="SignNotice"]', "albedo_color = Color(0.72, 0.7, 0.66, 1)",
    f'albedo_texture = ExtResource("{NOTICE_PAPER}")', "metallic_specular = 0.25", "roughness = 0.95", "cull_mode = 2", ""]))
STAIR_GATES = [  # name, storey, opens on, more, its notice: name, words, plate, letters
    ("Gate_2F", 1, "water_from_above", [], ("NoticeLeak", tt.ja("sign.stairs_closed").replace(" ", "\n"), (0.40, 0.26), 20)),
    ("Gate_3F", 2, "riser_knocks_heard", ["quiet = true"], ("NoticeNoEntry", tt.ja("sign.no_entry"), (0.36, 0.22), 28)),
]
tail.append('[node name="StairGates" type="Node3D" parent="."]\n')
for name, n, flag, more, (notice, words, plate, letters) in STAIR_GATES:
    tail.append("\n".join([f'[node name="{name}" parent="StairGates" instance=ExtResource("{STAIR_GATE}")]',
                           f"position = Vector3(0, {n * STOREY:.4f}, {STAIR_GATE_Z:.4f})", f'open_flag = &"{flag}"', *more, ""]))
    # (The bars' rivets stand out 14.3 mm.)
    jp_sign(notice, words, (0.7, 1.5, 0.0155), 0.0, plate, "SignNotice", ink=(0.42, 0.05, 0.04), size=letters,
            parent=f"StairGates/{name}")
tail.append('[node name="JapaneseSigns" type="Node3D" parent="."]\n')
tail.append("\n".join(['[node name="LiftNotice" type="Node3D" parent="."]', f'script = ExtResource("{REVEAL}")',
                       'reveal_flag = &"lift_figure_seen"', ""]))
subs.append('[sub_resource type="BoxMesh" id="NoEntryRope"]\nsize = Vector3(1.44, 0.012, 0.012)\n')
tail.append("\n".join(['[node name="NoEntryRope" type="MeshInstance3D" parent="JapaneseSigns" groups=["visual_only"]]',
                       f"position = {v3(0.7, *NO_ENTRY_ROPE)}", 'mesh = SubResource("NoEntryRope")', ""]))
for name, text, (x, y, z), yaw, (pw, ph), material, ink, size, parent, hang in JP_SIGNS:
    mesh_id = "Plate_" + name.replace("-", "_")     # a scene unique ID: letters, digits, underscores only
    ink_line = f"modulate = Color({ink[0]:g}, {ink[1]:g}, {ink[2]:g}, 1)"
    words = ["pixel_size = 0.0025", f'text = "{tt.escape(text)}"', f'font = ExtResource("{SIGN_FONT}")',
             f"font_size = {size}", *LABEL_PAINT, ink_line, ""]
    if hang is None:
        subs.append("\n".join([f'[sub_resource type="QuadMesh" id="{mesh_id}"]', f"size = Vector2({pw:g}, {ph:g})",
                               f'material = SubResource("{material}")', ""]))
        ahead = (math.sin(yaw), 0.0, math.cos(yaw))      # the plate faces its +Z after the yaw
        tail.append("\n".join([
            f'[node name="{name}" type="MeshInstance3D" parent="{parent}" groups=["visual_only"]]',
            f"position = Vector3({x + ahead[0] * 0.001:.4f}, {y:.4f}, {z + ahead[2] * 0.001:.4f})",
            f"rotation = Vector3(0, {yaw:.6f}, 0)", f'mesh = SubResource("{mesh_id}")', "cast_shadow = 0", "",
            f'[node name="Text" type="Label3D" parent="{parent}/{name}"]', "position = Vector3(0, 0, 0.001)", *words]))
        continue
    assert float(v3(x, y, z).split("(")[1].split(",")[1]) == round(y, 6), f"{name}: v3() would move it"
    stem = hang + 0.005 - (y + ph / 2)                 # up to the ceiling and 5 mm into it
    subs.append("\n".join([f'[sub_resource type="BoxMesh" id="{mesh_id}"]',
                           f"size = Vector3({pw:g}, {ph:g}, {EXIT_DEPTH:g})", f'material = SubResource("{material}")', ""]))
    subs.append("\n".join([f'[sub_resource type="BoxMesh" id="Stem_{name}"]',
                           f"size = Vector3({STEM:g}, {stem:.4f}, {STEM:g})", ""]))
    tail.append("\n".join([
        f'[node name="{name}" type="MeshInstance3D" parent="{parent}" groups=["visual_only"]]',
        f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)", f'mesh = SubResource("{mesh_id}")', "",
        f'[node name="Stem" type="MeshInstance3D" parent="{parent}/{name}" groups=["visual_only"]]',
        f"position = {v3(0, ph / 2 + stem / 2, 0)}", f'mesh = SubResource("Stem_{name}")', "",
        f'[node name="Text" type="Label3D" parent="{parent}/{name}"]', f"position = {v3(0, 0, EXIT_DEPTH / 2 + 0.001)}",
        *words,
        f'[node name="TextBack" type="Label3D" parent="{parent}/{name}"]',
        f"position = {v3(0, 0, -EXIT_DEPTH / 2 - 0.001)}", f"rotation = Vector3(0, {math.pi:.6f}, 0)", *words]))

# The lobby's noticeboard (掲示板, props kit), its back on the west wall, and
# what is pinned to it: a header and the rubbish rules (the text table's
# words), and one notice too faded to read. Each paper 1 mm off the felt.
NOTICEBOARD = ext_id("PackedScene", "res://assets/models/props/Noticeboard.glb")
NOTICEBOARD_AT = (LOBBY_WEST + 0.001, 1.55, 2.6)       # its back 1 mm off the wall, facing +X
FELT = 0.019                                           # the felt's face, out from the board's back
tail.append("\n".join(['[node name="Noticeboard" type="Node3D" parent="."]',
                        f"position = {v3(*NOTICEBOARD_AT)}", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)", "",
                        f'[node name="Board" parent="Noticeboard" instance=ExtResource("{NOTICEBOARD}")]', ""]))
subs.append('[sub_resource type="StandardMaterial3D" id="NoticeFaded"]\nalbedo_color = Color(0.7, 0.66, 0.55, 1)\nroughness = 0.95\n')
NOTICE_PAPERS = [  # name, text key or None, centre (x, y) on the board, size (w, h), material, font size
    ("Header", "sign.notice", (0.0, 0.215), (0.26, 0.08), "SignPlastic", 20),
    ("RubbishRules", "sign.rubbish_rules", (-0.17, -0.03), (0.3, 0.38), "SignPaper", 16),
    ("Faded", None, (0.22, -0.06), (0.21, 0.29), "NoticeFaded", 0),
]
for name, key, (px, py), (pw, ph), material, size in NOTICE_PAPERS:
    mesh_id = f"Notice_{name}"
    subs.append("\n".join([f'[sub_resource type="QuadMesh" id="{mesh_id}"]', f"size = Vector2({pw:g}, {ph:g})",
                            f'material = SubResource("{material}")', ""]))
    tail.append("\n".join([
        f'[node name="{name}" type="MeshInstance3D" parent="Noticeboard" groups=["visual_only"]]',
        f"position = {v3(px, py, FELT + 0.001)}", f'mesh = SubResource("{mesh_id}")', "cast_shadow = 0",
        *([f'metadata/text_key = &"{key}"'] if key else []), ""]))
    if key:
        display_text = tt.ja(key)
        if key == "sign.rubbish_rules":
            display_text = display_text.replace("の", "の\n", 1)
        tail.append("\n".join([
            f'[node name="Text" type="Label3D" parent="Noticeboard/{name}"]', f"position = {v3(0, 0, 0.001)}",
            "pixel_size = 0.0025", f'text = "{tt.escape(display_text)}"', f'font = ExtResource("{SIGN_FONT}")',
            f"font_size = {size}", *LABEL_PAINT, "modulate = Color(0.08, 0.07, 0.06, 1)", ""]))

# Graffiti (the Japanese conversion, M5; brief sections 3-4): the text table's
# graffiti.* words, drawn by tools/textures/make_graffiti.py, as wall Decals.
# Two hands that never mix: the Occupant's big repeated scrawl, Maya's small
# pencil. Each on bare wall (building_test: the decal's box touches the
# building and nothing else), its wall's normal given; size = the texture's
# at its pixels per metre (make_graffiti.py GRAFFITI: change both).
GRAFFITI = [  # name, texture, wall point (x, y, z), wall normal (x, z), size (w, h), strength
    ("GoHome_Stairs", "go_home", (0.0, 2.35, -3.2), (1, 0), (1.3, 0.65), 0.92),        # flight A's west wall, early
    ("Watching_4F", "watching", (17.5, 9 + 1.4, CORR_N + LINING), (0, 1), (1.8, 1.0), 0.95),   # the lining's run x 16.55..18.5
    ("ImHere_407", "im_here", (21.0, 9 + 0.42, 3.2), (1, 0), (0.7, 0.3), 0.8),         # low on the front room's west wall
    ("DontOpen_407", "dont_open", (21.0, 9 + 1.05, 5.55), (1, 0), (0.36, 0.1), 0.9),   # beside the cabinet (the closet)
    ("Run_407", "run", (24.45, 9 + 1.35, 0.2), (0, 1), (0.3, 0.1), 0.9),               # by the door, seen leaving
    ("Run_Basement", "run", (7.0, -3 + 1.1, 2.0), (0, -1), (0.4, 0.133333), 1.0),      # legible from the approach, still Maya's small hand
    ("StillHere_Basement", "still_here", (10.5, -3 + 1.5, -6.0), (0, 1), (1.6, 0.8), 0.95),
    ("Help_303", "help", (11.8, 6 + 1.3, 4.0), (1, 0), (0.55, 0.22), 0.8),            # under the paint (it reads 303)
]
GRAFFITI_DEPTH = 0.12                         # the projection box's depth, centred on the wall
tail.append('[node name="Graffiti" type="Node3D" parent="."]\n')
for name, tex, (x, y, z), (nx, nz), (w, h), strength in GRAFFITI:
    gid = ext_id("Texture2D", f"res://assets/textures/graffiti/{tex}_albedo.png")
    tail.append("\n".join([
        f'[node name="{name}" type="Decal" parent="Graffiti"]',
        f"position = {v3(x, y, z)}", f"rotation = Vector3({math.pi / 2:.6f}, {math.atan2(nx, nz):.6f}, 0)",
        f"size = Vector3({w:g}, {GRAFFITI_DEPTH:g}, {h:g})", f'texture_albedo = ExtResource("{gid}")',
        f"modulate = Color(1, 1, 1, {strength:g})", "normal_fade = 0.5", "upper_fade = 0.05", "lower_fade = 0.05",
        f'metadata/text_key = &"graffiti.{tex}"', f"metadata/wall_normal = Vector3({nx:g}, 0, {nz:g})", ""]))

# --- Scare detailing (owner, 18 Dec 2026) ----------------------------------------------
# "more detailing on the textures and lighting can be added to make it
# scarier": on the upper floors, where the scares are (storeys 2 and 3, which
# read 3F and 4F: 203, 303, 305, their corridors and the stairwell). Nothing
# inside 307, nothing on the 4th floor. building_test checks each part
# (_test_water_stains, _test_exit_signs, _test_fire_hydrants, _test_neighbour_lamp).
#
# 1. Water damage. The story is water coming from above (103's drip -> 203's
#    riser -> 303): its traces, drawn by tools/textures/make_stains.py, as
#    Decals. The worst in 203's and 303's kitchens round the riser and on
#    303's ceiling, some in 305, some in the corridors near 307 and on the
#    stair landings. Each lies on flat bare masonry (the building's own CSG,
#    15 points across it in its plane), its projection box only STAIN_DEPTH
#    deep and holding nothing but the building (no furniture, fitting,
#    picture, pipe or sign in it: it would be painted). A streak's top edge
#    meets the ceiling; a mould bloom grows out of a room's top corner, on both
#    walls and the ceiling.
CLEAR = STOREY - SLAB       # a storey's floor to its ceiling (CEIL, below)
STAIN_DEPTH = 0.02          # the projection box: 1 cm each side of the surface
STAIN_EDGE = 0.005          # what meets a ceiling or a corner stops this short of it
RISER_AT = 10.3             # the x03 flats' water riser (RISER_X, "Inside the optional flats")
STAINS = []                 # name, texture, centre (x, y, z), surface normal (x, y, z), size (w, h), turn, strength


def stain_ceiling(name, tex, n, x, z, size, turn=0.0, strength=0.9):
    """On storey n's ceiling, its middle at (x, z), the texture turned by `turn`."""
    STAINS.append((name, tex, (x, n * STOREY + CLEAR, z), (0.0, -1.0, 0.0), size, turn, strength))


def stain_wall(name, tex, n, normal, plane, along, size, y=None, strength=0.9):
    """On a wall of storey n facing `normal` (nx, nz), its face at `plane` (its x
    if it faces east or west, else its z), the decal's middle at `along` across
    it; its top edge under the ceiling, or (given y) its middle y above the floor."""
    w, h = size
    cy = n * STOREY + (CLEAR - STAIN_EDGE - h / 2 if y is None else y)
    x, z = (plane, along) if normal[0] else (along, plane)
    STAINS.append((name, tex, (x, cy, z), (normal[0], 0.0, normal[1]), size, 0.0, strength))


def stain_corner(name, n, corner, into, side, strength=0.95):
    """Mould out of storey n's top corner at corner (x, z), the room toward
    into (sx, sz): a square of `side` on each wall and on the ceiling. The
    texture's strong corner (mould_corner_l: top left) goes to the corner."""
    (cx, cz), (sx, sz), half = corner, into, side / 2 + STAIN_EDGE
    top = n * STOREY + CLEAR - half
    for wall, normal, centre in (("X", (0.0, sz), (cx + sx * half, top, cz)), ("Z", (sx, 0.0), (cx, top, cz + sz * half))):
        yaw = math.atan2(normal[0], normal[1])
        to_corner = (cx - centre[0]) * math.cos(yaw) - (cz - centre[2]) * math.sin(yaw)   # along the decal's +X
        STAINS.append((f"{name}_{wall}", "mould_corner_l" if to_corner < 0 else "mould_corner_r", centre,
                       (normal[0], 0.0, normal[1]), (side, side), 0.0, strength))
    # On the ceiling (rotation (pi, turn, 0)) the texture's top-left corner lies
    # half a side along (-cos t + sin t, sin t + cos t): turn it to the corner.
    turn = {(-1, 1): 0.0, (1, 1): math.pi / 2, (1, -1): math.pi, (-1, -1): -math.pi / 2}[(-sx, -sz)]
    STAINS.append((f"{name}_Ceiling", "mould_corner_l", (cx + sx * half, n * STOREY + CLEAR, cz + sz * half),
                   (0.0, -1.0, 0.0), (side, side), turn, strength))


NORTH_FACING, SOUTH_FACING, EAST_FACING, WEST_FACING = (0.0, -1.0), (0.0, 1.0), (1.0, 0.0), (-1.0, 0.0)
# 203 (it reads 303), over 103: where 103's water comes from.
stain_ceiling("Kitchen203", "ceiling_stain_b", 2, 10.75, 0.85, (1.0, 0.9), 0.0, 0.95)          # over the riser's corner
stain_wall("Kitchen203Run", "wall_streak_b", 2, SOUTH_FACING, 0.2, 11.17, (0.6, 1.2))          # past the leak sign, the ladder before it
stain_ceiling("Front203", "ceiling_stain_a", 2, 14.28, 5.0, (1.4, 1.2), 0.0, 0.95)             # over the buckets and pots
stain_wall("Front203Run", "wall_streak_a", 2, WEST_FACING, 15.0, 5.9, (0.8, 1.6), strength=0.85)
stain_ceiling("Bedroom203", "ceiling_stain_b", 2, 9.75, 6.0, (1.0, 0.9), math.pi, 0.9)          # where the water comes down
stain_corner("Bedroom203Mould", 2, (9.2, 4.2), (1, 1), 0.6)
# 303 (it reads 403), over 203: the worst of it.
stain_ceiling("Kitchen303", "ceiling_stain_b", 3, 10.75, 0.82, (1.0, 0.9), 0.0, 1.0)
stain_wall("Kitchen303Run", "wall_streak_a", 3, SOUTH_FACING, 0.2, 10.85, (0.8, 1.6), strength=0.95)   # beside the riser
stain_ceiling("Hall303", "ceiling_stain_a", 3, 13.35, 7.35, (1.75, 1.5), math.pi, 1.0)          # the biggest, over the ring
stain_ceiling("Hall303West", "ceiling_stain_a", 3, 10.4, 5.4, (1.4, 1.2), 0.0, 0.95)
stain_corner("Hall303Mould", 3, (15.0, SOUTH_FACADE), (-1, -1), 0.7)
stain_ceiling("Entrance303", "ceiling_stain_b", 3, 14.2, 1.6, (1.0, 0.9), math.pi / 2, 0.9)
stain_wall("Hall303StreetRun", "wall_streak_a", 3, NORTH_FACING, SOUTH_FACADE, 12.0, (0.8, 1.6), strength=0.9)   # between its windows
# 305 (it reads 405), beside 307: a little.
stain_ceiling("Front305", "ceiling_stain_b", 3, 20.1, 1.0, (1.0, 0.9), math.pi / 2, 0.8)
stain_wall("Bedroom305Damp", "damp_patch", 3, WEST_FACING, 20.8, 5.6, (1.0, 0.8), y=1.9, strength=0.8)
# The corridors: the 3rd floor's (4F) near 307 and outside 303, the 2nd's (3F) between 203 and the far end.
stain_ceiling("Corridor3By307", "ceiling_stain_a", 3, 21.6, -0.72, (1.4, 1.2), 0.0, 0.95)
stain_ceiling("Corridor3End", "ceiling_stain_b", 3, 25.95, -0.7, (1.0, 0.9), math.pi, 0.9)
stain_wall("Corridor3By307Run", "wall_streak_a", 3, NORTH_FACING, 0.0, 22.6, (0.8, 1.6), strength=0.9)
stain_ceiling("Corridor3By303", "ceiling_stain_b", 3, 8.9, -0.75, (1.0, 0.9), 0.0, 0.85)
stain_wall("Corridor3Damp", "damp_patch", 3, SOUTH_FACING, CORR_N + LINING, 17.4, (1.0, 0.8), y=1.0, strength=0.75)
stain_ceiling("Corridor2", "ceiling_stain_a", 2, 15.0, -0.72, (1.4, 1.2), math.pi, 0.85)
stain_wall("Corridor2Damp", "damp_patch", 2, NORTH_FACING, -LINING, 16.6, (1.0, 0.8), y=0.9, strength=0.8)
stain_corner("Corridor2EndMould", 2, (END_X, 0.0), (-1, -1), 0.6)
stain_wall("RepairRun", "wall_streak_b", 2, SOUTH_FACING, -5.95, 9.82, (0.95, 1.9), y=1.59)
stain_wall("RepairPier", "damp_patch", 2, WEST_FACING, 13.58, -4.84, (1.25, 1.0), y=1.34)
stain_ceiling("RepairSeep", "ceiling_stain_a", 2, 12.3, -4.7, (1.575, 1.35), 0.0, 0.95)
stain_wall("WestWing", "wall_streak_a", 3, NORTH_FACING, 5.52, 5.66, (0.97, 1.94))
stain_ceiling("WestWingLeak", "ceiling_stain_b", 3, 3.18, 4.57, (1.4, 1.26), 0.0, 0.94)
# The stair landings (3F, 4F) and the half landing between them.
stain_ceiling("Landing3", "ceiling_stain_b", 3, 2.45, -0.8, (1.0, 0.9), math.pi / 2, 0.85)
stain_corner("Landing2Mould", 2, (0.0, 0.0), (1, -1), 0.5)                                 # over the lift's side of the landing
stain_wall("HalfLanding23Run", "wall_streak_b", 2, SOUTH_FACING, MID_Z1, 0.75, (0.6, 1.2), y=1.6 + CLEAR - STAIN_EDGE - 0.6)   # from under the half landing above
stain_wall("HalfLanding23Damp", "damp_patch", 2, SOUTH_FACING, MID_Z1, 2.1, (1.0, 0.8), y=1.6 + 1.0, strength=0.75)
for name, tex, (x, y, z), normal, (w, h), turn, strength in STAINS:
    head = (ROOT / "assets" / "textures" / "stains" / f"{tex}_albedo.png").read_bytes()[16:24]   # the PNG's IHDR
    tw, th = int.from_bytes(head[:4], "big"), int.from_bytes(head[4:], "big")
    assert abs(tw / th / (w / h) - 1.0) < 0.02, f"{name}: {tex} is {tw}x{th}, the decal {w} x {h} m"
    assert not (FLAT_307_X[0] < x < FLAT_307_X[1] and 0.2 < z < SOUTH_FACADE and y > 3 * STOREY), f"{name}: inside 307"
    assert 2 * STOREY < y <= 3 * STOREY + CLEAR + 1e-6, f"{name}: not on the 3F or 4F (storeys 2, 3)"
tail.append('[node name="Stains" type="Node3D" parent="."]\n')
for name, tex, (x, y, z), (nx, ny, nz), (w, h), turn, strength in STAINS:
    sid = ext_id("Texture2D", f"res://assets/textures/stains/{tex}_albedo.png")
    # Wall: like the graffiti. Ceiling: turned over to project upward, then by `turn`.
    rot = (math.pi, turn, 0.0) if ny < -0.5 else (math.pi / 2, math.atan2(nx, nz), 0.0)
    tail.append("\n".join([
        f'[node name="{name}" type="Decal" parent="Stains"]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", "rotation = Vector3({:.6f}, {:.6f}, {:.6f})".format(*rot),
        f"size = Vector3({w:g}, {STAIN_DEPTH:g}, {h:g})", f'texture_albedo = ExtResource("{sid}")',
        f"modulate = Color(1, 1, 1, {strength:g})", "normal_fade = 0.5",
        "distance_fade_enabled = true", "distance_fade_begin = 18.0", "distance_fade_length = 6.0",
        f'metadata/stain = &"{tex}"', f"metadata/surface_normal = Vector3({nx:g}, {ny:g}, {nz:g})", ""]))

# 2. Emergency lighting, Japanese style.
#  a. 非常口 (props/lights/exit_sign.tscn): the green exit light hung at every
#     stair head over the way to the flights (the slab's edge, z -1.45, its
#     middle EXIT_HANG under the ceiling), read from both sides. On the mains
#     and its own battery: lit whatever the power does, so after the cut the
#     stairwell is the green pools under them. The 4th floor's has no light of
#     its own (nobody goes there); the 3rd floor's (4F) is failing.
EXIT_SIGN = ext_id("PackedScene", "res://props/lights/exit_sign.tscn")
EXIT_HANG = 0.1
EXIT_FAILING = 3                    # the storey whose sign stutters and buzzes (PoweredLight.FlickerStyle.STUTTER)
for n in STOREYS:
    tail.append("\n".join([
        f'[node name="Exit_{"B" if n < 0 else n}" parent="JapaneseSigns" instance=ExtResource("{EXIT_SIGN}")]',
        f"position = {v3(0.8, n * STOREY + CLEAR - EXIT_HANG, -1.45)}", f"hang = {EXIT_HANG:g}",
        *(["casts_light = false"] if n == 4 else []),
        *(["flicker = true", "flicker_style = 1",
           f'buzz_sound = ExtResource("{ext_id("AudioStream", "res://assets/audio/sfx/tube_buzz_loop.wav")}")']
          if n == EXIT_FAILING else []), ""]))
#  b. 屋内消火栓 (props/lights/fire_hydrant.tscn): a red hydrant cabinet by the
#     stairs on the 3F and 4F, on the corridor's north wall where the lining
#     runs unbroken behind it (so its back is on one flat face), clear of every
#     door's recess and far from 307, its red lamp over it. One above the
#     other, as the standpipe runs. The lamp is on the landlord's meter: dark
#     from the power cut until the generator runs. By the clutter rules: on
#     the floor 2 cm off the wall, the corridor still 1 m wide past it.
FIRE_HYDRANT = ext_id("PackedScene", "res://props/lights/fire_hydrant.tscn")
HYDRANT_W, HYDRANT_REACH = 0.6, 0.02 + 0.17 + 0.006      # its width; out from the wall (gap, cabinet, door)
HYDRANTS = [("Hydrant3F", 2, 4.9), ("Hydrant4F", 3, 4.9)]   # name, storey, middle x (north wall)
tail.append('[node name="Hydrants" type="Node3D" parent="."]\n')
for name, n, x in HYDRANTS:
    x0, x1 = x - HYDRANT_W / 2, x + HYDRANT_W / 2
    assert any(a <= x0 - 0.1 and x1 + 0.1 <= b for a, b in LINING_RUNS[(n, "north")]), f"{name}: not on one run of lining"
    assert all(x1 < a - DOOR_ALCOVE or x0 > b + DOOR_ALCOVE for a, b in map(flat_door_x, FLATS_X)), f"{name}: by a door"
    assert n < 4 and (n < 3 or x1 < LINING_STAGE_X), f"{name}: on the 4th floor or on 307's stage"
    wall = corridor_face(n, "north", x0, x1)
    assert 1.6 - (wall - CORR_N) - HYDRANT_REACH - LINING >= 0.99, f"{name}: the corridor narrower than 1 m past it"
    tail.append("\n".join([f'[node name="{name}" parent="Hydrants" instance=ExtResource("{FIRE_HYDRANT}")]',
                           f"position = Vector3({x:.4f}, {n * STOREY:.4f}, {wall:.4f})", ""]))

# 3. The lighting pass: the neighbours' yard floodlight. A mercury lamp on a
#    pole in the side yard beyond the end wall (only ever seen from the
#    windows), aimed through the 4F corridor's end window: a long cold shaft
#    in the corridor's haze and a stripe down its floor toward 307, the
#    window's shape cut by the wall's shadow. Not the building's: it burns
#    through the power cut, when it and the green exit lights are all there
#    is up there. The one light here that casts shadows (it must: the wall
#    keeps it out but for the window); a narrow cone, so no other floor's
#    window is in it. Visual only (out of reach).
YARD_LAMP = (32.6, 12.2, -0.8)                     # the lamp's face, level with the corridor's middle
YARD_LAMP_AIM = (END_X + 0.1, 3 * STOREY + SILL + WIN_H / 2, -0.8)          # the 4F end window's middle
YARD_POLE_X = 32.95                                 # its pole, 5 cm in from the compound's east wall
_f = [b - a for a, b in zip(YARD_LAMP, YARD_LAMP_AIM)]
_fl = math.sqrt(sum(c * c for c in _f))
YARD_LAMP_TURN = (math.asin(_f[1] / _fl), math.atan2(-_f[0], -_f[2]), 0.0)   # its -Z to the window (YXZ)
subs.append("\n".join([
    '[sub_resource type="StandardMaterial3D" id="YardLampSteel"]', "albedo_color = Color(0.3, 0.31, 0.3, 1)",
    "metallic = 0.6", "roughness = 0.6", "",
    '[sub_resource type="StandardMaterial3D" id="YardLampLens"]', "albedo_color = Color(0.8, 0.88, 0.92, 1)",
    "emission_enabled = true", "emission = Color(0.78, 0.9, 1, 1)", "emission_energy_multiplier = 6.0", "",
    '[sub_resource type="CylinderMesh" id="YardLampPole"]', 'material = SubResource("YardLampSteel")',
    "top_radius = 0.06", "bottom_radius = 0.08", f"height = {YARD_LAMP[1] + 0.25:g}", "radial_segments = 10", "",
    '[sub_resource type="BoxMesh" id="YardLampArm"]', 'material = SubResource("YardLampSteel")',
    f"size = Vector3({YARD_POLE_X - YARD_LAMP[0] + 0.05:g}, 0.04, 0.04)", "",
    '[sub_resource type="BoxMesh" id="YardLampHead"]', 'material = SubResource("YardLampSteel")',
    "size = Vector3(0.32, 0.22, 0.14)", "",
    '[sub_resource type="QuadMesh" id="YardLampGlass"]', 'material = SubResource("YardLampLens")',
    "size = Vector2(0.28, 0.18)", ""]))
tail.append("\n".join([
    '[node name="YardLamp" type="Node3D" parent="."]',
    f'metadata/_doc = "The neighbours\' yard floodlight, aimed through the 4F corridor\'s end window (gen_building.py, Scare detailing 3)."',
    "",
    '[node name="Pole" type="MeshInstance3D" parent="YardLamp" groups=["visual_only"]]',
    f"position = Vector3({YARD_POLE_X:.4f}, {(YARD_LAMP[1] + 0.25) / 2:.4f}, {YARD_LAMP[2]:.4f})", 'mesh = SubResource("YardLampPole")', "",
    '[node name="Arm" type="MeshInstance3D" parent="YardLamp" groups=["visual_only"]]',
    f"position = Vector3({(YARD_POLE_X + YARD_LAMP[0]) / 2 + 0.02:.4f}, {YARD_LAMP[1] + 0.13:.4f}, {YARD_LAMP[2]:.4f})",
    'mesh = SubResource("YardLampArm")', "",
    '[node name="Head" type="MeshInstance3D" parent="YardLamp" groups=["visual_only"]]',
    f"position = Vector3({YARD_LAMP[0] + 0.07:.4f}, {YARD_LAMP[1]:.4f}, {YARD_LAMP[2]:.4f})",
    "rotation = Vector3({:.6f}, {:.6f}, {:.6f})".format(*YARD_LAMP_TURN), 'mesh = SubResource("YardLampHead")', "",
    '[node name="Glass" type="MeshInstance3D" parent="YardLamp/Head" groups=["visual_only"]]',
    "position = Vector3(0, 0, -0.0715)", f"rotation = Vector3(0, {math.pi:.6f}, 0)", 'mesh = SubResource("YardLampGlass")',
    "cast_shadow = 0", "",
    '[node name="Light" type="SpotLight3D" parent="YardLamp"]',
    f"position = Vector3({YARD_LAMP[0] - 0.03:.4f}, {YARD_LAMP[1]:.4f}, {YARD_LAMP[2]:.4f})",
    "rotation = Vector3({:.6f}, {:.6f}, {:.6f})".format(*YARD_LAMP_TURN),
    "light_color = Color(0.72, 0.86, 1, 1)", "light_energy = 5.0", "light_volumetric_fog_energy = 1.4",
    "shadow_enabled = true", "shadow_blur = 1.5", "distance_fade_enabled = true", "distance_fade_begin = 40.0",
    "distance_fade_shadow = 30.0", "distance_fade_length = 8.0",
    "spot_range = 26.0", "spot_attenuation = 0.9", "spot_angle = 8.5", "spot_angle_attenuation = 0.6", ""]))

# Lights wired to the building power (off after the power cut). Every lamp is
# a fitting on the ceiling (in Fixtures/). One that works has an omni light of
# the same name (in Lights/) just under it, and the light dims the fitting's
# glow with it (lit_mesh). Shadows keep the light from bleeding through walls
# into the flats; they fade out with distance to keep the cost down.
#
# Every floor has its own lamps (owner, 2 Dec 2026; docs/
# interior_expansion_plan.md, section 6, step 5). FLOOR_LIGHTS gives, per
# storey, the fitting, the colour of its light, and what the four lamps along
# the corridor (x 6, 12, 18, 24: from the stairs to the dead end) and the one
# on the stair landing do while the building has power:
#   steady    lit
#   flicker   lit, dropping out like a dying tube
#   stutter   lit, a failing starter: steady spells, bursts of blinking, dark
#             moments before it strikes again
#   dying     mostly dark, struggling: weak glows and blinks
#   hanging   come away from the ceiling at one end and hanging from the other
#             (tube_light_hanging.tscn), still lit, stuttering
#   dead      a spent tube: grey, no glow, no light (tube_light_dead.tscn)
#   empty     the tube taken out: a bare batten, no light (tube_light_empty.tscn)
#   hanging_dead  hanging, with a spent tube (tube_light_hanging_dead.tscn)
# Owner, 5 Dec 2026: "the lightings within the building are very uniform some
# of the tubelights should be non functional some flickering randomly and some
# like broken and hanging". Every flickering tube buzzes (tube_buzz_loop.wav).
# In the story as built the power is cut before the player leaves the ground
# floor, so above it the fittings are what shows, by torch; what the lamps do
# shows only while the building has power. building_test checks all of it
# against its own copy of the table (_test_building_lights). The mains lamps
# never turn red (owner, 4 Dec 2026): only the emergency lamps below do.
CEIL = STOREY - SLAB   # ceiling height above a floor
TUBE_LIGHT = (0.88, 1.0, 0.86)      # old tubes: a greenish white
BULB_LIGHT = (1.0, 0.82, 0.58)      # a bulb behind opal glass
DEAD_TUBE = ext_id("PackedScene", "res://props/lights/tube_light_dead.tscn")
EMPTY_TUBE = ext_id("PackedScene", "res://props/lights/tube_light_empty.tscn")
HANGING_TUBE = ext_id("PackedScene", "res://props/lights/tube_light_hanging.tscn")
HANGING_DEAD_TUBE = ext_id("PackedScene", "res://props/lights/tube_light_hanging_dead.tscn")
DOME = ext_id("PackedScene", "res://props/lights/dome_light.tscn")
FITTINGS = {   # fitting -> the mesh in it that glows, its scene per state
    "tube": ("Tube", {"steady": TUBE, "flicker": TUBE, "stutter": TUBE, "dying": TUBE, "hanging": HANGING_TUBE,
                      "dead": DEAD_TUBE, "empty": EMPTY_TUBE, "hanging_dead": HANGING_DEAD_TUBE}),
    "dome": ("Lamp_Dome_Glass", {"steady": DOME, "flicker": DOME}),
}
GLOW_PATH = {"hanging": "Drop/Fitting/Tube"}     # where the glowing mesh is, if not at the top
LIT = ("steady", "flicker", "stutter", "dying", "hanging")
FLICKER_STYLE = {"flicker": 0, "stutter": 1, "dying": 2, "hanging": 1}   # PoweredLight.FlickerStyle
BUZZ = ext_id("AudioStream", "res://assets/audio/sfx/tube_buzz_loop.wav")
# The hanging batten's light sits by the tube's middle, not under the ceiling
# (props/lights/tube_light_hanging.tscn LightAt, in the fitting's frame).
HANGING_LIGHT_AT = (0.140143, -0.452478)
# How much each lamp lights the indoor haze (levels/part1/part1.tscn
# BuildingHaze, dark and thin): a soft halo round the tube and its throw
# (owner, 11 Dec 2026: "more smoky or foggy air within the rooms").
LAMP_HAZE = 1.2
FLOOR_LIGHTS = {   # storey -> fitting, light colour, the corridor's four lamps, the landing's
    -1: ("tube", TUBE_LIGHT, (), "steady"),
    # The ground floor, the only one seen with the power on: the batten nearest
    # the stairs is dead, so the landing beyond stands out lit (where the
    # figure is seen going up: Scene 2, levels/part1/stairs_sighting.gd); one
    # burns steady; one has come down at one end and hangs, stuttering; the
    # one at the dead end is dying.
    0: ("tube", TUBE_LIGHT, ("dead", "steady", "hanging", "dying"), "steady"),
    # Looked after: dome lamps with a bulb in them, all of them working.
    1: ("dome", BULB_LIGHT, ("steady", "steady", "steady", "steady"), "steady"),
    # Damp, the repairs given up: one tube stutters outside 203, the far half
    # is out (one batten has come down at one end), and the last batten, by the
    # step ladder, has no tube in it.
    2: ("tube", TUBE_LIGHT, ("steady", "stutter", "hanging_dead", "empty"), "steady"),
    # Dark: only the tube outside 307 still comes on, and it flickers; one of
    # the dead battens hangs from the ceiling.
    3: ("tube", TUBE_LIGHT, ("dead", "hanging_dead", "dead", "flicker"), "steady"),
    # Abandoned, behind the grill gate: nothing works.
    4: ("tube", TUBE_LIGHT, ("dead", "dead", "dead", "dead"), "dead"),
}
# name, ceiling point (x, ceiling y, z), fitting yaw, range, energy, state, storey
light_specs = [
    ("LobbyLight", (4.5, CEIL, 4.5), 0.0, 9.0, 1.6, "flicker", 0),
    ("Desk", (6.46, CEIL, 6.78), 0.0, 3.65, 0.67, "steady", 0),
    ("Meters", (19.85, CEIL, -4.1), 0.0, 5.2, 0.92, "steady", 0),
    ("ServiceEnd", (23.56, CEIL, -3.45), SIDEWAYS, 4.0, 0.0, "dead", 0),
    ("Laundry", (9.23, 3 + CEIL, -4.46), 0.0, 4.2, 0.78, "steady", 1),
    ("Family", (11.38, 3 + CEIL, -2.22), 0.0, 3.75, 0.65, "steady", 1),
    ("Repair", (10.45, 6 + CEIL, -5.08), 0.0, 4.8, 0.86, "steady", 2),
    ("RepairExit", (14.91, 6 + CEIL, -3.78), SIDEWAYS, 4.0, 0.65, "stutter", 2),
    ("Dogleg", (6.62, 9 + CEIL, 2.6), 0.0, 4.4, 0.64, "flicker", 3),
    ("HiddenReturn", (4.86, 9 + CEIL, 4.58), 0.0, 4.0, 0.0, "hanging_dead", 3),
]
for n in CORRIDOR_STOREYS:
    for lx, state in zip((6.0, 12.0, 18.0, 24.0), FLOOR_LIGHTS[n][2], strict=True):
        light_specs.append((f"Corridor{n}_{int(lx)}", (lx, n * 3 + CEIL, -0.8), 0.0, 6.0, 1.0, state, n))
    if n < 3:
        light_specs.append((f"Half{n}", (1.56, n * STOREY + 1.6 + CEIL, -4.66), 0.0, 4.1,
                            (0.44, 0.54, 0.31)[n], "steady", n))
for n in STOREYS:
    light_specs.append((f"Landing{n}".replace("-", "B"), (1.5, n * 3 + CEIL, -0.8), math.pi / 2, 6.0, 0.9,
                        FLOOR_LIGHTS[n][3], n))
light_specs.append(("BasementHall", (12.0, -3 + CEIL, -2.0), 0.0, 10.0, 1.2, "flicker", -1))
# The flooded generator room (its ceiling is the basement's, 3.8 m over its floor).
for lx, state in GEN_LAMPS:
    light_specs.append((f"GenRoom{int(lx)}", (lx, GEN_CEIL, (GEN_Z0 + GEN_Z1) / 2), 0.0, 11.0, 1.3, state, -1))
TUBE_GAP = 0.003      # a fitting hangs 3 mm under the ceiling (no coplanar faces)
LIGHT_BELOW = 0.18    # the omni light sits this far under the ceiling, below the fitting
tail.append('[node name="Fixtures" type="Node3D" parent="."]\n')
for name, (x, y, z), yaw, rng, energy, state, n in light_specs:
    scene = FITTINGS[FLOOR_LIGHTS[n][0]][1][state]
    tail.append("\n".join([
        f'[node name="{name}" parent="Fixtures" instance=ExtResource("{scene}")]',
        f"position = {v3(x, y - TUBE_GAP, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))
tail.append('[node name="Lights" type="Node3D" parent="."]\n')
for name, (x, y, z), yaw, rng, energy, state, n in light_specs:
    if state not in LIT:
        continue                    # a dead tube, an empty batten: nothing to light
    fitting, colour = FLOOR_LIGHTS[n][:2]
    at = (x, y - LIGHT_BELOW, z)
    if state == "hanging":          # by the tube's middle, where it hangs
        hx, hy = HANGING_LIGHT_AT
        at = (x + hx * math.cos(yaw), y - TUBE_GAP + hy, z - hx * math.sin(yaw))
    flickers = state in FLICKER_STYLE
    tail.append("\n".join([
        f'[node name="{name}" type="OmniLight3D" parent="Lights" node_paths=PackedStringArray("lit_mesh")]',
        f"position = {v3(*at)}", "light_color = Color({:g}, {:g}, {:g}, 1)".format(*colour),
        f"light_energy = {energy}", "shadow_enabled = true", "shadow_blur = 1.35",
        *(["light_size = 0.065"] if name in ("Desk", "Laundry", "Meters") else []),
        f"light_volumetric_fog_energy = {LAMP_HAZE}",
        "distance_fade_enabled = true", f"distance_fade_begin = {rng + 5:g}", f"distance_fade_shadow = {rng + 5:g}",
        "distance_fade_length = 5.0",
        f"omni_range = {rng}", f'script = ExtResource("{LIGHT}")',
        f"flicker = {'true' if flickers else 'false'}",
        *([f"flicker_style = {FLICKER_STYLE[state]}"] if flickers and FLICKER_STYLE[state] else []),
        *([f'buzz_sound = ExtResource("{BUZZ}")'] if flickers and fitting == "tube" else []),
        f'lit_mesh = NodePath("../../Fixtures/{name}/{GLOW_PATH.get(state, FITTINGS[fitting][0])}")', ""]))

# Battery emergency lamps (owner, 4 Dec 2026, Phase 2: "battery emergency
# light fittings" and "restrict the red event to the emergency lights, not all
# 18 mains lamps"; docs/part1_revised_design_2026-12-04.md, section 7). The
# common wall-mounted twin-spot kind (props/lights/emergency_light.tscn), on
# the way from the ground floor's corridor down to the basement: they come on,
# weak and cool, when the mains goes; some batteries are flat. When he takes
# the guard's keys (lights_red) every one of them turns red, the flat ones
# too, which wiring cannot do; the mains lamps stay dark. The red runs from
# the far end of the ground-floor corridor, where she comes from, toward him
# and on down (red_delay), and is all through before she starts to run
# (Scene6Sequence: 0.7 s). The upper floors have none: there the torch is all.
# Each hangs on a wall with its box's middle 2.45 m above the floor (out of
# reach, under the 2.8 m ceilings). building_test checks this table.
#   name, wall point (x, y, z), the way it faces (yaw), flat battery, red delay
EMERGENCY = ext_id("PackedScene", "res://props/lights/emergency_light.tscn")
EMERGENCY_UP = 2.45
EMERGENCY_LAMPS = [
    ("CorridorEnd", (END_X, EMERGENCY_UP, -0.8), -math.pi / 2, True, 0.0),       # over the end window, facing west
    ("Lobby", (9.0, EMERGENCY_UP, 6.2), -math.pi / 2, False, 0.3),             # the lobby's east wall, by the desk
    ("StairHead", (4.2, EMERGENCY_UP, CORR_N), 0.0, False, 0.4),               # the corridor's north wall by the stairs down
    ("BasementLanding", (1.5, EMERGENCY_UP - STOREY, 0.0), math.pi, True, 0.5),  # the landing's south wall
    ("BasementHall", (12.0, EMERGENCY_UP - STOREY, -6.0), 0.0, False, 0.6),     # the hall's north wall, by the almirahs
]
tail.append('[node name="Emergency" type="Node3D" parent="."]\n')
for name, (x, y, z), yaw, flat, delay in EMERGENCY_LAMPS:
    tail.append("\n".join([
        f'[node name="{name}" parent="Emergency" instance=ExtResource("{EMERGENCY}")]',
        f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)", "",
        f'[node name="Light" parent="Emergency/{name}" index="2"]',
        f"dead = {'true' if flat else 'false'}", f"red_delay = {delay}", ""]))

# Emergency pools on alternate sides of the water. Low enough to catch
# the haze and the silhouettes, above head height even on the dry floor.
tail.append('[node name="FloodBatteries" type="Node3D" parent="."]\n')
for i, (x, z, colour, power) in enumerate(((27, 1, (0.52, 0.83, 0.91), 1.35),
                                           (31, -5, (0.49, 0.89, 0.76), 1.65),
                                           (35, 1, (1.0, 0.51, 0.22), 1.45))):
    side = 1 if z < 0 else -1
    assert (x, z) in GEN_COLUMNS
    rgb = ", ".join(str(v) for v in colour)
    tail.append("\n".join([
        f'[node name="Post{i}" parent="FloodBatteries" instance=ExtResource("{EMERGENCY}")]',
        f"position = {v3(x, -1.45, z + side * (GEN_COLUMN / 2 + 0.002))}",
        f"rotation = Vector3(0, {0.0 if side == 1 else math.pi:.7f}, 0)", "",
        f'[node name="Light" parent="FloodBatteries/Post{i}" index="2"]',
        f"light_color = Color({rgb}, 1)", f"light_energy = {power}", "omni_range = 7.5",
        "light_volumetric_fog_energy = 2.4", 'red_flag = &""', f"flicker = {str(i == 1).lower()}", ""]))

# 307's bedroom lamp (owner, 4 Dec 2026, Phase 2; see "Street windows" for its
# curtains): a bulb behind an opal dome on the ceiling, between the bedroom's
# doorway side and the fan. levels/part1/part1.tscn's MayaWindowLights/Flat307
# is its light: lit with the mains on arrival, and again, by itself, once the
# compound gate has slammed (the script's Scene 7: "Every window is dark
# except apartment 307. A warm light glows behind its curtains").
FLAT_307_LAMP = (24.0, 3 * STOREY + CEIL, 5.2)
tail.append("\n".join([f'[node name="Flat307Lamp" parent="." instance=ExtResource("{DOME}")]',
                       f"position = {v3(FLAT_307_LAMP[0], FLAT_307_LAMP[1] - TUBE_GAP, FLAT_307_LAMP[2])}", ""]))

# --- Haze per room (room redesign, owner approved 12 Dec 2026) ------------------------
# levels/part1/part1.tscn fills the building with one thin dark haze
# (IndoorHaze, 0.012, under BuildingHaze and BasementHaze). These volumes add
# to it, room by room, so each space has its own air: dust in the lobby's
# emergency light, the stairwell thicker the higher he climbs, 103's settled
# dust, 203's damp mist lying low over its wet floor, 303's shut-up air, 305
# stuffy behind its blocked windows, the basement's cold ground mist. 307 takes
# most of the haze away (a negative volume with IndoorHaze's own albedo, so
# what is left is the same haze, thinner): the clearest air in the building,
# which feels wrong (bible 7.3, "unnaturally quiet"). The corridors keep the
# baseline. No glow of their own: like IndoorHaze they show only where a lamp,
# or the camcorder's lamp, throws light. A low volume (`falloff` > 0) is
# densest from its floor to its middle and thins above (FogMaterial
# height_falloff is measured from the volume's centre). street_test checks the
# table's rules: inside the fog-cleared boxes, never over the flooded room.
HAZE_ALBEDO = (0.30, 0.31, 0.33)     # part1.tscn IndoorHaze: change both together
WARM_GREY, COOL_GREEN, NEUTRAL, WARM, COLD = \
    (0.33, 0.31, 0.28), (0.27, 0.31, 0.29), (0.31, 0.31, 0.31), (0.34, 0.31, 0.27), (0.27, 0.30, 0.35)
ROOM_HAZE = [  # name, (x0, x1, y0, y1, z0, z1), extra density, albedo, height falloff, edge fade
    ("Lobby", (0.0, 9.0, 0.0, CEIL, 0.2, SOUTH_FACADE), 0.004, HAZE_ALBEDO, 0.0, 0.1),
    *[(f"Stairs{n}", (0.0, CORE_X1, n * STOREY, (n + 1) * STOREY, MID_Z1, LANDING_Z), round(0.010 * n / 3, 4),
       HAZE_ALBEDO, 0.0, 0.1) for n in (1, 2, 3)],
    ("Flat103", (*BAY_INSIDE[1], STOREY, STOREY + CEIL, 0.2, SOUTH_FACADE), 0.006, WARM_GREY, 0.0, 0.1),
    ("Flat203", (*BAY_INSIDE[1], 2 * STOREY - 0.1, 2 * STOREY + 0.9, 0.2, SOUTH_FACADE), 0.020, COOL_GREEN, 3.0, 0.5),
    ("Flat303", (*BAY_INSIDE[1], 3 * STOREY, 3 * STOREY + CEIL, 0.2, SOUTH_FACADE), 0.012, NEUTRAL, 0.0, 0.1),
    ("Flat305", (*BAY_INSIDE[2], 3 * STOREY, 3 * STOREY + CEIL, 0.2, SOUTH_FACADE), 0.008, WARM, 0.0, 0.1),
    ("Flat307", (*FLAT_307_X, 3 * STOREY, 3 * STOREY + CEIL, 0.2, SOUTH_FACADE), -0.008, HAZE_ALBEDO, 0.0, 0.1),
    ("BasementHall", (CORE_X1, 21.0, -STOREY - 0.1, -STOREY + 0.9, -6.0, 2.0), 0.020, COLD, 2.5, 0.5),
]
tail.append('[node name="Haze" type="Node3D" parent="."]\n')
for name, (x0, x1, y0, y1, z0, z1), density, albedo, falloff, fade in ROOM_HAZE:
    sid = f"Haze_{name}"
    subs.append("\n".join([
        f'[sub_resource type="FogMaterial" id="{sid}"]', f"density = {density:g}",
        "albedo = Color({:g}, {:g}, {:g}, 1)".format(*albedo),
        *([f"height_falloff = {falloff:g}"] if falloff else []), f"edge_fade = {fade:g}", ""]))
    tail.append("\n".join([
        f'[node name="{name}" type="FogVolume" parent="Haze"]',
        f"position = {v3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)}",
        f"size = {v3(x1 - x0, y1 - y0, z1 - z0)}", f'material = SubResource("{sid}")', ""]))

# Only in the light shafts, not a screen-space layer. 407 keeps its clear air.
MOTES = ext_id("Script", "res://props/fx/airborne_dust.gd")
tail.append('[node name="Motes" type="Node3D" parent="."]\n')
for name, centre, extent, count in (
    ("Desk", (5.5, 1.52, 5.9), (4.4, 2.05, 3.6), 65),
    ("Meters", (20.5, 1.52, -4.0), (6.3, 2.0, 1.15), 44),
    ("Laundry", (9.02, 4.5, -3.7), (1.1, 2.0, 3.1), 26),
    ("Repair", (10.8, 7.5, -5.0), (3.7, 2.1, 1.12), 60),
    ("WestWing", (5.1, 10.48, 2.69), (6.1, 2.0, 0.92), 54),
    ("Hall", (22.55, 10.51, -0.82), (7.2, 2.1, 0.84), 75),
    ("Basement", (12.34, -1.46, -1.65), (15.0, 2.1, 4.9), 175),
    *[(f"Window{n}", (13.33, n * STOREY + 1.5, 6.42), (2.35, 2.0, 2.82), 54) for n in (1, 2, 3)],
):
    tail.append("\n".join([
        f'[node name="{name}" type="GPUParticles3D" parent="Motes"]',
        f"position = {v3(*centre)}", f"amount = {count}", "visibility_range_end = 12.0",
        f'script = ExtResource("{MOTES}")', f"volume = {v3(*extent)}", ""]))

# --- Inside the optional flats ------------------------------------------------------
# What stands in the rooms the player may walk into (owner, 2 Dec 2026;
# docs/interior_expansion_plan.md, section 5). Per flat: its own furniture
# mix, one thing to pick up and look at (an ExamineItem whose text is [TBD]),
# a light fitting in every room and a slot for the flat's sound. No scare, no
# key, nothing on the main path. [Who lived in a flat is undecided: the rooms
# show that somebody did, not who.]
#
# Everything of a flat hangs under Flats/Flat<number>:
#   Built      masonry and pipework that belong to the room (the cooking
#              platform, the water riser, 203's opened pipe): its own CSG
#              solid, so the shell tests keep measuring the bare rooms, and
#              solid because a hand can reach it
#   Furniture  kit pieces standing on the floor, on the masonry or on each other
#   Walls      what hangs on a wall: framed photographs, a clock
#   Ceiling    fans and tube lights
#   Ambience   where the flat's sound will sit [sound: TBD]
#   and the thing to look at, under its own name.
# The tube lights are dead ones (DEAD_TUBE, props/lights/tube_light_dead.tscn: no light
# behind them, no glow): nobody lives here, so the windows stay dark from the
# street whether the building has power or not.
# Sizes come from the kit specs (KIT_SPEC), so nothing is placed by eye, and
# building_test checks every rule (_test_optional_flat_dressing).
KIT_SPEC = {}       # piece -> (kit folder, bounds in Blender axes: X width, Y depth, Z up)
for kit_name in ("interior", "clutter", "household", "props"):
    kit_pieces = json.loads((ROOT / "tests" / "specs" / f"{kit_name}_kit.json").read_text(encoding="utf-8"))["pieces"]
    assert not KIT_SPEC.keys() & kit_pieces.keys(), f"{kit_name}: a piece name is used by two kits"
    KIT_SPEC.update({piece_name: (kit_name, entry["bounds"]) for piece_name, entry in kit_pieces.items()})
STANDING_PHOTO = ext_id("PackedScene", "res://props/decor/standing_photo.tscn")
JOB_SHEET = ext_id("PackedScene", "res://props/decor/job_sheet.tscn")
NOTEBOOK = ext_id("PackedScene", "res://props/decor/notebook.tscn")
CASSETTE_PLAYER = ext_id("PackedScene", "res://props/decor/cassette_player.tscn")
# Household kit Shelves_Steel, measured on its collider (one hull per part):
# the tops of its five boards above its foot, half the clear length and depth
# of a board between the side frames, and the room under the board above.
SHELF_BOARDS = (0.134, 0.6397, 1.146, 1.6522, 2.131)
SHELF_HALF = (0.518, 0.2485)
SHELF_CLEAR = 0.43
# Exposed water pipe inside a flat: half-inch galvanised, 1.2 cm off the wall.
PIPE_R, PIPE_OFF = 0.018, 0.012
RISER_X = 10.3      # the x03 flats' water riser, on the corridor wall of their kitchens
assert LEAK_SIGN_X - 0.15 > RISER_X + PIPE_R + 0.05, "203's leak sign must clear the riser"


# Seats whose arms and back stand above them: the top of the seat's collider
# over the piece's base (a ray down between the arms; the painted seat is 2 mm
# under it), so what lies there rests on it.
SEAT_TOPS = {"Bench_Painted": 0.6535}

# Inside the drawers things are kept in (Dressing.keep()): (piece, part) ->
# the drawer's floor over the piece's base, and the clear box on it (x, z in
# the piece's own Godot axes, its front +Z), measured on the built kit by a
# ray down from the drawer's middle and out to its four walls (18 Dec 2026).
DRAWER_THINGS = {
    ("Nightstand_Painted", "Drawer"): (0.4701, (-0.1468, 0.1486), (-0.1487, 0.1943)),
    ("Cabinet_Painted", "Drawer"): (0.9212, (-0.4379, 0.4375), (-0.1653, 0.2777)),
    ("Desk_Metal", "DrawerR1"): (0.5656, (0.5208, 0.9138), (-0.2944, 0.4185)),
    ("Desk_Metal", "DrawerR2"): (0.4022, (0.5218, 0.9148), (-0.2961, 0.4169)),
    ("Desk_Metal", "DrawerL1"): (0.5626, (-0.9149, -0.5219), (-0.2963, 0.4166)),
    ("Desk_Metal", "DrawerL2"): (0.3996, (-0.9148, -0.5218), (-0.2989, 0.4140)),
}
THING_LIFT = 0.0015     # a thing in a drawer stands this clear of its floor (no shared plane)


def piece_box(piece, yaw=0.0):
    """Extent of a kit piece turned by yaw, measured from its pivot in Godot
    axes: (x0, x1), (y0, y1), (z0, z1). Unlike footprint() it does not take
    the pivot to be in the middle (the stove's is not)."""
    lo, hi = KIT_SPEC[piece][1]
    c, s_ = math.cos(yaw), math.sin(yaw)
    corners = [(bx, by) for bx in (lo[0], hi[0]) for by in (lo[1], hi[1])]     # Godot z = -Blender y
    xs = [bx * c - by * s_ for bx, by in corners]
    zs = [-bx * s_ - by * c for bx, by in corners]
    return (min(xs), max(xs)), (lo[2], hi[2]), (min(zs), max(zs))


def kit_instance(parent, name, piece, position, yaw):
    model = ext_id("PackedScene", f"res://assets/models/{KIT_SPEC[piece][0]}/{piece}.glb")
    x, y, z = position
    return "\n".join([
        f'[node name="{name}" parent="{parent}" instance=ExtResource("{model}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        *openable(piece), ""])


class Dressing:
    """What one optional flat is dressed with. Heights are absolute. Walls are
    given as for against(): e / w / s / n = the face a piece stands against."""

    def __init__(self, number):
        self.number, self.path = number, f"Flats/Flat{number}"
        self.floor = OPTIONAL_FLATS[number]["storey"] * STOREY
        self.ceiling = self.floor + CEIL
        self.built = []         # node text of the room's own masonry
        self.pieces = []        # (name, piece, (x, y, z), yaw): kit pieces that stand on something
        self.hung = []          # (name, piece, (x, y, z), yaw): kit pieces on a wall
        self.pictures = []      # (name, print, (x, y, z), yaw, tilt in degrees): framed photographs
        self.fans = []          # (name, (x, z))
        self.tubes = []         # (name, (x, z), yaw): dead tube lights
        self.finds = []         # (name, scene, item, kit piece, (x, y, z), yaw): things to look at
        self.shelved = {}       # a piece on a board of steel shelves or on a seat -> the name of what holds it
        self.ambience = None    # (x, y, z)
        self.closets = []       # (name, (x, y, z), yaw, opening_side, carcass box): props/closet/closet.gd
        self.sliding = []       # (name, look, (x, y, z), yaw, start_open, pocket_side): props/door/sliding_door.gd
        self.stowed = {}        # a piece kept in a closet -> the closet's name (it stands inside its carcass)
        self.inside = []        # (name, piece, host, part, (x, y, z), yaw): kept in a drawer (DRAWER_THINGS)
        self.hideouts = []      # (name, (x, y, z), yaw): steel almirahs he can shut himself in (props/almirah)

    def solid(self, name, x0, x1, y0, y1, z0, z1, mat):
        """A box of the room's own masonry, written exactly like the shell."""
        count = len(nodes)
        box(f"{self.path}/Built", name, x0, x1, y0, y1, z0, z1, mat, exact=True)
        assert len(nodes) == count + 1, name
        self.built.append(nodes.pop())      # its parent comes after the building's own nodes

    def spot(self, piece, yaw, x, z, e, w, s, n, gap):
        (x0, x1), _, (z0, z1) = piece_box(piece, yaw)
        if x is None:
            x = e - gap - x1 if e is not None else w + gap - x0
        if z is None:
            z = s - gap - z1 if s is not None else n + gap - z0
        return x, z

    def put(self, name, piece, y, yaw=0.0, *, x=None, z=None, e=None, w=None, s=None, n=None, gap=WALL_GAP):
        """A kit piece standing at height y. On each axis give its pivot (x, z)
        or the face it stands against."""
        x, z = self.spot(piece, yaw, x, z, e, w, s, n, gap)
        self.pieces.append((name, piece, (x, y, z), yaw))

    def on(self, name, piece, below, yaw=0.0, *, dx=0.0, dz=0.0, e=None, w=None, s=None, n=None):
        """A kit piece on top of the piece named `below`: dx / dz from that
        piece's pivot, or against a wall it must still clear when turned."""
        bx, by, bz = self.find(below)[2]
        walls = e is not None or w is not None, s is not None or n is not None
        x, z = self.spot(piece, yaw, None if walls[0] else bx + dx, None if walls[1] else bz + dz, e, w, s, n, WALL_GAP)
        self.pieces.append((name, piece, (x, self.top(below), z), yaw))

    def shelve(self, name, piece, shelves, board, yaw=0.0, *, along=0.0, across=0.0):
        """A kit piece on a board of the steel shelves named `shelves` (board
        0 is the lowest, 4 the top): `along` the shelves and `across` them
        from the middle of the board, turned `yaw` from the shelves' own
        facing. It has to fit on the board and under the one above."""
        _, host, (sx, sy, sz), turn = self.find(shelves)
        assert host == "Shelves_Steel", f"{shelves} is no set of steel shelves"
        (a0, a1), (_, height), (c0, c1) = piece_box(piece, yaw)
        assert -SHELF_HALF[0] <= along + a0 and along + a1 <= SHELF_HALF[0] \
            and -SHELF_HALF[1] <= across + c0 and across + c1 <= SHELF_HALF[1], f"{name} does not fit on a board of {shelves}"
        assert board == len(SHELF_BOARDS) - 1 or height <= SHELF_CLEAR, f"{name} is too tall for board {board} of {shelves}"
        c, s_ = math.cos(turn), math.sin(turn)
        self.pieces.append((name, piece, (sx + along * c + across * s_, sy + SHELF_BOARDS[board], sz - along * s_ + across * c),
                            turn + yaw))
        self.shelved[name] = shelves

    def pipe(self, name, start, end, radius=PIPE_R):
        """A length of exposed pipe between two points on one axis. Part of
        the room's own masonry body: solid, like everything a hand can reach."""
        assert sum(abs(a - b) > 1e-9 for a, b in zip(start, end)) == 1, f"{name}: a pipe runs along one axis"
        basis = ALONG_X if abs(end[0] - start[0]) > 1e-9 else UPRIGHT if abs(end[1] - start[1]) > 1e-9 else ALONG_Z
        middle = [(a + b) / 2 for a, b in zip(start, end)]
        self.built.append("\n".join([
            f'[node name="{name}" type="CSGCylinder3D" parent="{self.path}/Built"]',
            f"transform = Transform3D({basis}, {middle[0]:.4f}, {middle[1]:.4f}, {middle[2]:.4f})",
            f"radius = {radius}", f"height = {sum(abs(a - b) for a, b in zip(start, end)):.4f}", "sides = 10",
            'material = SubResource("Pipe_galvanised")', ""]))

    def joint(self, name, at, radius=PIPE_R * 1.25):
        """The fitting where two pipes meet (a tee, an elbow)."""
        self.built.append("\n".join([
            f'[node name="{name}" type="CSGSphere3D" parent="{self.path}/Built"]',
            f"position = Vector3({at[0]:.4f}, {at[1]:.4f}, {at[2]:.4f})",
            f"radius = {radius:.4f}", "radial_segments = 10", "rings = 6", 'material = SubResource("Pipe_galvanised")', ""]))

    def stow(self, closet, name, piece, y, yaw=0.0, *, x, z):
        """A kit piece kept in the closet named `closet`: standing at height y
        (its floor, its shelf or the piece under it), inside its carcass."""
        self.pieces.append((name, piece, (x, y, z), yaw))
        self.stowed[name] = closet

    def keep(self, name, piece, host, part, dx=0.0, dz=0.0, yaw=0.0):
        """A small kit piece kept in a drawer of the placed piece `host`
        (DRAWER_THINGS: the drawer's floor and clear box), `dx` / `dz` from
        the middle of that floor in the host's own axes, turned `yaw`. It
        rides with the drawer (props/furniture/openable_parts.gd)."""
        host_piece = self.find(host)[1]
        floor, (x0, x1), (z0, z1) = DRAWER_THINGS[(host_piece, part)]
        (a0, a1), (_, height), (c0, c1) = piece_box(piece, yaw)
        x, z = (x0 + x1) / 2 + dx, (z0 + z1) / 2 + dz
        assert x0 <= x + a0 and x + a1 <= x1 and z0 <= z + c0 and z + c1 <= z1, f"{name} does not fit in {host}'s {part}"
        self.inside.append((name, piece, host, part, (x, floor + THING_LIFT, z), yaw))

    def find(self, name):
        return next(entry for entry in self.pieces if entry[0] == name)

    def extent(self, name):
        """World box of a placed piece: (x0, x1), (y0, y1), (z0, z1)."""
        _, piece, (x, y, z), yaw = self.find(name)
        (x0, x1), (y0, y1), (z0, z1) = piece_box(piece, yaw)
        return (x + x0, x + x1), (y + y0, y + y1), (z + z0, z + z1)

    def top(self, name):
        return self.extent(name)[1][1]

    def seat(self, name):
        """Height of the seat of the placed piece `name` (its arms and back
        stand higher, so top() is not where things lie)."""
        _, piece, (_, y, _), _ = self.find(name)
        return y + SEAT_TOPS[piece]

    def check(self):
        """Nothing that stands is outside the flat or inside another piece,
        except what stands on the boards of its shelves (boxes; building_test
        measures the real thing)."""
        fx0, fx1 = BAY_INSIDE[OPTIONAL_FLATS[self.number]["bay"]]
        boxes = {name: self.extent(name) for name, *_ in self.pieces}
        for name, _, _, piece, (x, y, z), yaw in self.finds:
            (x0, x1), (y0, y1), (z0, z1) = piece_box(piece, yaw)
            boxes[name] = ((x + x0, x + x1), (y + y0, y + y1), (z + z0, z + z1))
        for name, *_, carcass in self.closets:
            boxes[name] = carcass
        for name, (x, y, z), yaw in self.hideouts:
            (x0, x1), (y0, y1), (z0, z1) = turned_box(HIDEOUT_BOX, yaw)
            boxes[name] = ((x + x0, x + x1), (y + y0, y + y1), (z + z0, z + z1))
        for name, closet in self.stowed.items():          # kept in a closet: inside its carcass
            assert all(c0 - 1e-6 <= p0 and p1 <= c1 + 1e-6 for (p0, p1), (c0, c1) in zip(boxes[name], boxes[closet])), \
                f"{self.number}: {name} sticks out of {closet}"
        names = list(boxes)
        for i, a in enumerate(names):
            ax, ay, az = boxes[a]
            assert fx0 <= ax[0] and ax[1] <= fx1 and 0.2 <= az[0] and az[1] <= SOUTH_FACADE \
                and self.floor - 1e-9 <= ay[0] and ay[1] <= self.ceiling, f"{self.number}: {a} is outside the flat"
            for b in names[i + 1:]:
                if self.shelved.get(a) == b or self.shelved.get(b) == a or self.stowed.get(a) == b or self.stowed.get(b) == a:
                    continue
                assert not all(a0 < b1 - 0.002 and b0 < a1 - 0.002 for (a0, a1), (b0, b1) in zip(boxes[a], boxes[b])), \
                    f"{self.number}: {a} and {b} are inside each other"

    def emit(self):
        self.check()
        path = self.path
        out = [f'[node name="Flat{self.number}" type="Node3D" parent="Flats"]\n']
        if self.built:
            out.append(f'[node name="Built" type="CSGCombiner3D" parent="{path}"]\nuse_collision = true\n')
            out += self.built
        out.append(f'[node name="Furniture" type="Node3D" parent="{path}"]\n')
        out += [kit_instance(f"{path}/Furniture", *entry) for entry in self.pieces]
        for name, piece, host, part, position, yaw in self.inside:
            out.append(kit_instance(f"{path}/Furniture/{host}", name, piece, position, yaw) + f'metadata/part = "{part}"\n')
        out.append(f'[node name="Walls" type="Node3D" parent="{path}"]\n')
        out += [kit_instance(f"{path}/Walls", *entry) for entry in self.hung]
        for name, picture, (x, y, z), yaw, tilt in self.pictures:
            photo = ext_id("Texture2D", f"res://assets/textures/photos/photo_{picture}_albedo.jpg")
            out.append("\n".join([
                f'[node name="{name}" parent="{path}/Walls" instance=ExtResource("{FRAME}")]',
                f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})",
                f"rotation = Vector3(0, {yaw:.6f}, {math.radians(tilt):.6f})",
                f'picture = ExtResource("{photo}")', ""]))
        out.append(f'[node name="Ceiling" type="Node3D" parent="{path}"]\n')
        out += [kit_instance(f"{path}/Ceiling", name, "Fan_Ceiling", (x, self.ceiling, z), 0.0)
                for name, (x, z) in self.fans]
        for name, (x, z), yaw in self.tubes:
            out.append("\n".join([
                f'[node name="{name}" parent="{path}/Ceiling" instance=ExtResource("{DEAD_TUBE}")]',
                f"position = Vector3({x:.4f}, {self.ceiling - TUBE_GAP:.4f}, {z:.4f})",
                f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))
        for name, scene, item, _, (x, y, z), yaw in self.finds:
            out.append("\n".join([
                f'[node name="{name}" parent="{path}" instance=ExtResource("{scene}")]',
                f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                f'item = ExtResource("{ext_id("Resource", item)}")', ""]))
        for name, (x, y, z), yaw in self.hideouts:
            out.append("\n".join([
                f'[node name="{name}" parent="{path}" instance=ExtResource("{HIDEOUT}")]',
                f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))
        for name, (x, y, z), yaw, side, _ in self.closets:
            out.append("\n".join([
                f'[node name="{name}" type="Node3D" parent="{path}"]',
                f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                f'script = ExtResource("{CLOSET_SCRIPT}")', f"width = {CLOSET_W:g}", f"height = {CLOSET_H:g}",
                f"opening_side = {side:g}", f'slide_sound = ExtResource("{SLIDE_SOUND}")',
                f'bang_sound = ExtResource("{SLIDE_BANG}")',
                'metadata/_doc = "A closet (押入れ): its sliding doors (props/closet/closet.gd); its carcass is in Built."', ""]))
        for name, look, (x, y, z), yaw, start_open, side in self.sliding:
            out.append("\n".join([
                f'[node name="{name}" type="Node3D" parent="{path}"]',
                f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                f'script = ExtResource("{SLIDING_SCRIPT}")', f"look = {1 if look == 'frosted' else 0}",
                f"width = {DOOR_W:g}", f"height = {DOOR_H:g}", f"pocket_side = {side:g}",
                f"start_open = {'true' if start_open else 'false'}", f'slide_sound = ExtResource("{SLIDE_SOUND}")',
                *(['release_flag = &"charge_203_escaped"'] if name == "KitchenLink" else []),
                f'bang_sound = ExtResource("{SLIDE_BANG}")',
                f'metadata/_doc = "A sliding door ({look}) that runs into its wall (props/door/sliding_door.gd)."', ""]))
        if self.ambience:
            out.append("\n".join([
                f'[node name="Ambience" type="Marker3D" parent="{path}"]', f"position = {v3(*self.ambience)}",
                'metadata/_doc = "Where this flat\'s sound will sit. [Sound: TBD, Phase 2]"', ""]))
        return out


def cooking_platform(d, west, pier_depth=0.55):
    """The cooking platform these flats have instead of cabinets, along a
    west wall (its face at x = west) from the corridor wall, z 0.2..3.2: a
    4 cm stone slab, 0.62 m deep, at 0.85 m on three plastered piers. Returns
    the height of its top. (pier_depth: box() writes four digits, and the
    middle of a 0.55 m pier on the wall at x 15.2 would need five.)"""
    top = d.floor + 0.85
    d.solid("PlatformSlab", west, west + 0.62, top - 0.04, top, 0.2, 3.2, "stair")
    for pier in (0.2, 1.64, 3.08):
        d.solid("PlatformPier", west, west + pier_depth, d.floor, top - 0.04, pier, pier + 0.12,
                OPTIONAL_FLATS[d.number]["wall"])
    return top


SCREEN_H = 2.1         # a plywood screen's panel, from the floor (a hand can reach over it; the fan and the tubes stay in view)
SCREEN_CAP = 0.04      # the timber cap on top of it


def plywood_screen(d, axis, line, a, b, free):
    """A plywood screen across part of a room (owner, 11 Dec 2026: "rooms
    confined within the same", partitions in the flats): a 4 cm plywood panel
    SCREEN_H high with its middle on `line`, from a to b along `axis` ("x" or
    "z"), one end against a wall and a timber post at the other (`free`, a or
    b), a cap along the top. Built into the flat's own masonry body (solid,
    exact; nothing to z-fight with). building_test lists it under "screen"."""
    f, top = d.floor, d.floor + SCREEN_H
    post = (a, a + 0.08) if free == a else (b - 0.08, b)
    for name, (lo, hi), half, y1 in (("Screen", (a, b), 0.02, top), ("ScreenCap", (a, b), 0.03, top + SCREEN_CAP),
                                      ("ScreenPost", post, 0.04, top + SCREEN_CAP)):
        y0 = top if name == "ScreenCap" else f
        if axis == "x":
            d.solid(name, lo, hi, y0, y1, line - half, line + half, "partition")
        else:
            d.solid(name, line - half, line + half, y0, y1, lo, hi, "partition")


CLOSET_W, CLOSET_H, CLOSET_D = 1.7, 1.8, 0.8      # 押入れ: the opening's width and height, its depth
CLOSET_SIDE = 0.03                                  # its side panel
CLOSET_FRONT = 0.036                                # the carcass's face ahead of the doors' plane: both tracks behind it
CLOSET_SHELF = (0.76, 0.79)                          # the middle shelf (中段), from the floor
CLOSET_SCRIPT = ext_id("Script", "res://props/closet/closet.gd")
SLIDING_SCRIPT = ext_id("Script", "res://props/door/sliding_door.gd")
SLIDE_SOUND = ext_id("AudioStream", "res://assets/audio/sfx/slide_door.wav")
SLIDE_BANG = ext_id("AudioStream", "res://assets/audio/sfx/slide_bang.wav")


# A steel almirah to hide in (props/almirah; tests/specs/almirah.json): its box
# facing +Z, x, y, z (the handles to the front). 405's bedroom has one (S7,
# re-planned 18 Dec 2026: "Hide" needs somewhere to hide).
HIDEOUT = ext_id("PackedScene", "res://props/almirah/almirah.tscn")
HIDEOUT_BOX = ((-0.46, 0.46), (0.0, 1.98), (-0.28, 0.262))


def turned_box(local, yaw):
    """A box (x, y, z ranges) turned by `yaw` about Y (a multiple of 90
    degrees), still axis-aligned."""
    (x0, x1), ys, (z0, z1) = local
    c, s = round(math.cos(yaw)), round(math.sin(yaw))
    xs = [x * c + z * s for x in (x0, x1) for z in (z0, z1)]
    zs = [-x * s + z * c for x in (x0, x1) for z in (z0, z1)]
    return (min(xs), max(xs)), ys, (min(zs), max(zs))


CLOSET_LINING = 0.01                                # the plywood (ベニヤ) inside, on its back and its end
CLOSET_EDGE = (0.024, 0.02)                         # the wooden edge on the shelf's front (中段框): depth, drop below it


def closet_on_west_wall(d, name, west, north, shelf=True, stow=True):
    """A closet (押入れ, the Japanese conversion M2) in a room's north-west
    corner: its back the west wall (face at x = west), its north end the
    north wall (face at z = north), an opening CLOSET_W wide along Z with two
    sliding fusuma (props/closet/closet.gd, the south one opens), a side
    panel at its south end, a plastered soffit over the doors up to the
    ceiling, plywood on its back and its end, and with `shelf` the middle
    shelf with its wooden edge. With `stow`, what is kept in it (the M2
    scares detailed, 18 Dec 2026): a futon and a quilt folded on the shelf
    behind the shut half, two buckwheat pillows behind the half that opens,
    and under them a clothes case whose drawers open. The carcass is the
    flat's own masonry (Built). Returns its node's place."""
    front = west + CLOSET_D                       # the doors' plane
    face = front + CLOSET_FRONT                   # the carcass's face, ahead of the front track
    south = north + CLOSET_W                      # the side panel's north face
    back_track = front - CLOSET_FRONT - 0.006     # 6 mm behind the back track's panels
    f = d.floor
    wall = OPTIONAL_FLATS[d.number]["wall"]
    d.solid(f"{name}Side", west, face, f, d.ceiling, south, south + CLOSET_SIDE, "partition")
    d.solid(f"{name}Soffit", west, face, f + CLOSET_H, d.ceiling, north, south + CLOSET_SIDE, wall)
    # Plywood inside, against the walls like the shelf, and up into the soffit
    # (one CSG body with it: no seams).
    d.solid(f"{name}LiningBack", west, west + CLOSET_LINING, f, f + CLOSET_H + 0.01, north, south, "partition")
    d.solid(f"{name}LiningEnd", west, back_track, f, f + CLOSET_H + 0.01, north, north + CLOSET_LINING, "partition")
    if shelf:
        d.solid(f"{name}Shelf", west, back_track, f + CLOSET_SHELF[0], f + CLOSET_SHELF[1], north, south, "partition")
        d.solid(f"{name}ShelfEdge", back_track - CLOSET_EDGE[0], back_track, f + CLOSET_SHELF[0] - CLOSET_EDGE[1],
                f + CLOSET_SHELF[1] + 0.004, north, south, "closet_edge")
    middle = (front, f, (north + south) / 2)
    d.closets.append((name, middle, math.pi / 2, -1.0, ((west, face), (f, d.ceiling), (north, south + CLOSET_SIDE))))
    if shelf and stow:
        inside, top = west + CLOSET_LINING, f + CLOSET_SHELF[1]
        d.stow(name, f"{name}Futon", "Futon_Folded_Indigo", top, SIDEWAYS, x=inside + 0.368, z=north + CLOSET_LINING + 0.54)
        d.stow(name, f"{name}Quilt", "Futon_Folded_Floral", d.top(f"{name}Futon"), SIDEWAYS + 0.03,
               x=inside + 0.37, z=north + CLOSET_LINING + 0.56)
        d.stow(name, f"{name}Pillow", "Pillow_Soba", top, SIDEWAYS, x=inside + 0.19, z=south - 0.29)
        d.stow(name, f"{name}Pillow2", "Pillow_Soba", d.top(f"{name}Pillow"), SIDEWAYS - 0.12, x=inside + 0.2, z=south - 0.3)
        d.stow(name, f"{name}Case", "Storage_Case", f, SIDEWAYS, x=inside + 0.37, z=south - 0.25)
    return middle


def water_riser(d):
    """The x03 flats' water riser: one pipe up the corridor wall of their
    kitchens, through every floor and ceiling. Returns the z of its axis."""
    pipe_z = 0.2 + PIPE_OFF + PIPE_R
    d.pipe("PipeRiser", (RISER_X, d.floor - 0.01, pipe_z), (RISER_X, d.ceiling + 0.01, pipe_z))
    return pipe_z


def riser_coupling(d, pipe_z):
    """The coupling the riser has in every storey, 2 m up."""
    d.pipe("PipeCoupling", (RISER_X, d.floor + 2.0, pipe_z), (RISER_X, d.floor + 2.06, pipe_z), radius=PIPE_R + 0.006)


def dress_103():
    """103: packed up and left. Front room: a sofa under two family portraits,
    an emptied bookshelf, a rocking chair turned to the street window,
    cartons nobody came back for. Kitchen: the pots still on the cooking
    platform. Bedroom: a day bed, a cupboard, a suitcase, and one photograph
    left standing on the nightstand (the thing to look at)."""
    d = Dressing("103")
    y = d.floor
    west, east = BAY_INSIDE[1]                  # party walls: x 9.2 and 15.0
    north, south = 0.2, SOUTH_FACADE            # corridor wall and street wall
    hall = 11.8                                 # the front room's west wall (partition x 11.6..11.8)

    # Kitchen (x 9.2..11.6, z 0.2..4.0; doorway in its east wall, z 2.2..3.2).
    slab = cooking_platform(d, west)
    riser_coupling(d, water_riser(d))                                            # the pipe that is opened in 203
    d.put("Stove", "Stove_Gas_2Burner", slab, SIDEWAYS, x=9.55, z=2.35)        # knobs to the room
    d.on("StovePot", "Pot_Brass_Lidded", "Stove", dz=-0.15)                      # on the far burner
    d.put("OpenPot", "Pot_Brass_Open", slab, x=9.5, z=2.92)
    d.put("Bottle", "Bottle_Gallon", slab, 0.3, x=9.4, z=1.9)
    d.put("Kettle", "Kettle_Old", slab, SIDEWAYS + 0.35, x=9.5, z=1.45)        # spout along the platform
    d.put("CuttingBoard", "Board_Cutting", slab, SIDEWAYS + 0.1, x=9.53, z=0.95)
    d.put("Pan", "Pan_Brass", slab, -SIDEWAYS - 0.3, x=9.5, z=0.5)             # handle out to the room
    d.put("Cylinder", "LPG_Cylinder", y, w=west, z=2.35)                         # under the stove
    d.put("Can", "Water_Can", y, w=west, z=2.87)
    d.put("Crate", "Crate_Plastic", y, SIDEWAYS, w=west, z=0.95)
    d.put("FloorPot", "Pot_Clay", y, w=west, z=1.45)
    d.put("Rack", "Shoe_Rack", y, -SIDEWAYS, e=11.6, z=0.9)
    d.put("Stool", "Stool_Painted", y, x=10.75, n=north)                         # clear of the riser
    d.on("WaterPot", "Pot_Clay", "Stool")                                        # drinking water, kept on a stool
    d.put("Broom", "Broom", y, math.pi, x=9.55, s=4.0)
    d.put("KitchenCarton", "Carton", y, 0.2, x=10.9, s=4.0)
    d.tubes.append(("KitchenTube", (10.4, 2.0), SIDEWAYS))

    # Front room (x 11.8..15, z 0.2..8.2). Its door (x 13..14) swings in over
    # x 12.83..13.98, z < 1.08; the walk runs down the room at x 12.9..13.5.
    d.put("ShoeRack", "Shoe_Rack", y, x=14.6, n=north)                           # beside the door
    d.put("Bench", "Bench_Painted", y, SIDEWAYS, w=hall, z=1.2)
    # Owner, 3 Dec 2026: he comes to in 103 and finds here that the generator
    # is in the basement: a residents' circular on a clipboard, sent round for
    # signatures and left on the bench by the door. [Its text is a DRAFT for the
    # owner's review: story/items/notice_generator_flat_103.tres.]
    # It lies on the seat, between the arms (owner, 3 Dec 2026: it floated
    # at the height of the arms and the back).
    (bx0, bx1), _, (bz0, bz1) = d.extent("Bench")
    # [The circular: retired with the Puja story, 5 Dec 2026.]
    d.hung.append(("Clock", "Clock_Wall", (hall + 0.002, y + 2.0, 1.2), SIDEWAYS))
    d.put("Bookshelf", "Bookshelf_Worn", y, SIDEWAYS, w=hall, z=4.3)             # between the two doorways
    d.put("Sofa", "Sofa_Painted", y, -SIDEWAYS, e=east, z=3.6)
    d.pictures.append(("PortraitGroup", "group", (east - 0.002, y + 1.9, 3.05), -SIDEWAYS, 0.0))
    d.pictures.append(("PortraitSitter", "sitter", (east - 0.002, y + 1.9, 4.15), -SIDEWAYS, 2.5))
    d.put("RockingChair", "Chair_Rocking", y, 0.2, x=14.0, z=6.9)                # turned to the street window
    # A screen across the room past the sofa, from the east wall: what sits in
    # the window end is out of sight from the door (the walk goes round its post).
    plywood_screen(d, "x", 5.02, 13.6, east, 13.6)
    d.solid("WindowReturn", 13.6, 13.68, y, y + 2.1, 5.02, 6.24, "partition")
    d.put("Carton1", "Carton", y, 0.1, w=hall, s=south)
    d.on("Carton2", "Carton", "Carton1", 0.45, w=hall, s=south)
    d.put("Carton3", "Carton", y, SIDEWAYS - 0.1, w=hall, z=7.38)
    d.fans.append(("FrontRoomFan", (13.4, 3.6)))
    d.tubes.append(("FrontRoomTube", (13.4, 6.0), SIDEWAYS))

    # Bedroom (x 9.2..11.6, z 4.2..8.2; doorway in its east wall, z 5.4..6.4;
    # window x 9.9..11.1 with its sill at 0.9 m).
    d.put("Daybed", "Daybed_Cane", y, SIDEWAYS, w=west, s=south)                 # back to the wall, pillow at the window end
    d.put("Nightstand", "Nightstand_Painted", y, math.pi, w=d.extent("Daybed")[0][1], s=south)
    d.on("AlarmClock", "Clock_Alarm", "Nightstand", math.pi + 0.3, dx=0.14, dz=-0.07)
    d.keep("Letters", "Letters_Bundle", "Nightstand", "Drawer", dx=-0.04, dz=-0.06, yaw=0.15)   # in its drawer
    d.keep("GlassesCase", "Glasses_Case", "Nightstand", "Drawer", dx=0.05, dz=0.1, yaw=-0.3)
    nx, _, nz = d.find("Nightstand")[2]
    d.finds.append(("Photo", STANDING_PHOTO, "res://story/items/photo_flat_103.tres", "Frame_Standing",
                    (nx - 0.1, d.top("Nightstand"), nz + 0.05), math.pi - 0.25))
    # S3 (M2): the closet (押入れ) where something slams; a fusuma in the
    # doorway, run into the wall, that slides shut behind him.
    closet_on_west_wall(d, "Closet", west, 4.2)
    d.put("Suitcase", "Suitcase_Plain", y, w=west + CLOSET_D + CLOSET_FRONT, n=4.2)   # before the shut half
    d.put("BedroomCarton", "Carton", y, 0.15, e=11.6, n=4.2)
    d.sliding.append(("BedroomDoor", "fusuma", (hall - 0.1, y, 5.9), -SIDEWAYS, True, 1.0))
    d.on("Basket", "Basket_Wicker", "BedroomCarton", 0.15 + SIDEWAYS)
    d.fans.append(("BedroomFan", (10.4, 6.2)))
    d.tubes.append(("BedroomTube", (10.4, 7.5), 0.0))

    d.ambience = (13.4, y + 1.5, 4.2)
    return d


def dress_203():
    """203, over 103 with a through-door from the kitchen: wet through, and a repair left
    half done. Kitchen: a water pipe opened on the corridor wall with a
    bucket under its open end; the toolbox, a wrench and the job sheet (the
    thing to look at) on the cooking platform; a ladder, cement, a dustpan.
    Front room: what was kept here lifted off the wet floor onto a steel
    rack, vessels under the drips, rubber boots by the door. Bedroom: the
    bed pulled out from the wall, pots where the water comes down, and a
    chair turned to face them."""
    d = Dressing("203")
    y = d.floor
    west, east = BAY_INSIDE[1]                  # party walls: x 9.2 and 15.0
    north, south = 0.2, SOUTH_FACADE            # corridor wall and street wall
    hall = 11.8                                 # the front room's west wall (partition x 11.6..11.8)

    # Kitchen (x 9.2..11.6, z 0.2..4.0; doorway in its east wall, z 2.2..3.2).
    # The pipe comes up the corridor wall; its branch to the platform ends
    # in an open stub where the tap was taken off, 1.15 m up.
    slab = cooking_platform(d, west)
    riser, stub, pipe_z, tap = RISER_X, 9.95, water_riser(d), y + 1.15
    d.pipe("PipeBranch", (stub, tap, pipe_z), (riser, tap, pipe_z))
    d.pipe("PipeStub", (stub, tap, pipe_z), (stub, tap, pipe_z + 0.08))
    d.joint("PipeTee", (riser, tap, pipe_z))
    d.joint("PipeElbow", (stub, tap, pipe_z))
    riser_coupling(d, pipe_z)
    d.put("PipeBucket", "Bucket_Plastic_Blue", y, x=10.0, z=0.42)                # under the open end
    d.put("Bleach", "Bottle_Bleach", slab, 0.4, x=9.42, z=0.5)
    d.finds.append(("JobSheet", JOB_SHEET, "res://story/items/job_sheet_flat_203.tres", "Clipboard",
                    (9.56, slab, 0.95), SIDEWAYS - 0.15))                        # reads upright from the room
    d.put("Wrench", "Wrench_Pipe", slab, 0.5, x=9.5, z=1.42)
    d.put("Toolbox", "Toolbox_Metal", slab, SIDEWAYS, x=9.5, z=1.95)             # open, front to the room
    d.put("Stove", "Stove_Gas_2Burner", slab, SIDEWAYS, x=9.55, z=2.75)          # knobs to the room
    d.put("Cylinder", "LPG_Cylinder", y, w=west, z=2.4)                          # under the platform
    d.put("Ladder", "Ladder_Wooden", y, SIDEWAYS, e=11.6, n=north)
    d.put("CementBag1", "Cement_Bag", y, SIDEWAYS, e=11.6, z=1.68)
    d.on("CementBag2", "Cement_Bag", "CementBag1", SIDEWAYS + 0.04)
    d.put("Broom", "Broom", y, math.pi, x=9.55, s=4.0)
    d.put("Dustpan", "Dustpan", y, -0.3, x=10.1, s=4.0)
    d.tubes.append(("KitchenTube", (10.4, 2.0), SIDEWAYS))

    # Front room (x 11.8..15, z 0.2..8.2). Its door (x 13..14) swings in over
    # x 12.83..13.98, z < 1.08; the walk runs down the room at x 12.8..13.8.
    d.put("Boots", "Boots_Rubber", y, 0.25, x=14.4, z=0.45)                      # by the door
    d.put("CornerChair", "Chair_Monobloc", y, math.pi / 4, x=12.3, z=0.75)
    d.put("Rack", "Shelves_Steel", y, -SIDEWAYS, e=east, z=3.3)                  # what was kept here, off the floor
    d.shelve("RackCrate", "Crate_Plastic", "Rack", 0, along=-0.2)
    d.shelve("RackCan", "Water_Can", "Rack", 1, along=-0.3)
    d.shelve("RackPot", "Pot_Clay", "Rack", 1, along=0.25)
    d.shelve("RackBottle", "Bottle_Gallon", "Rack", 2, 0.4, along=-0.28, across=0.05)
    d.shelve("RackBasket", "Basket_Wicker", "Rack", 2, along=0.2)
    d.shelve("RackKettle", "Kettle_Old", "Rack", 3, 0.5, along=0.1)
    d.shelve("RackCarton", "Carton", "Rack", 4, SIDEWAYS)
    d.put("DripBucket", "Bucket_Plastic_Red", y, 0.6, x=14.2, z=5.0)             # under the drips
    d.put("DripPot", "Pot_Brass_Open", y, x=14.62, z=4.45)
    d.put("DripClay", "Pot_Clay", y, x=14.65, z=5.55)
    d.pictures.append(("PortraitDuo", "duo", (east - 0.002, y + 1.85, 5.0), -SIDEWAYS, 6.0))
    d.put("Table", "Table_Small", y, SIDEWAYS, w=hall, z=4.3)                    # between the two doorways
    d.on("TablePot", "Pot_Brass_Lidded", "Table", dz=-0.2)
    d.put("WindowChair", "Chair_Monobloc", y, -2.2, x=14.45, z=7.4)
    plywood_screen(d, "x", 6.42, 13.7, east, 13.7)                              # the window end shut off from the door
    d.put("Trashbag1", "Trashbag", y, w=hall, s=south)
    d.put("Trashbag2", "Trashbag", y, 0.8, w=hall, z=7.35)
    d.fans.append(("FrontRoomFan", (13.4, 3.6)))
    d.tubes.append(("FrontRoomTube", (13.4, 6.0), SIDEWAYS))

    # Bedroom (x 9.2..11.6, z 4.2..8.2; doorway in its east wall, z 5.4..6.4;
    # window x 9.9..11.1 with its sill at 0.9 m).
    d.put("Cupboard", "Cabinet_Painted", y, w=west, n=4.2)
    d.keep("Candles", "Candles_Matches", "Cupboard", "Drawer", dx=-0.2, yaw=0.3)                # for the power cuts
    d.keep("Letters", "Letters_Bundle", "Cupboard", "Drawer", dx=0.18, dz=0.02, yaw=-0.4)
    d.put("Daybed", "Daybed_Cane", y, math.pi + 0.2, x=10.45, z=7.2)             # pulled out from the street wall, askew
    # S4 (M2): a frosted glass door in the doorway, shut; the shape stands
    # behind it, and it is banged open from inside.
    d.sliding.append(("BedroomDoor", "frosted", (hall - 0.1, y, 5.9), -SIDEWAYS, False, 1.0))
    d.sliding.append(("KitchenLink", "fusuma", (10.9, y, 4.1), 0.0, False, -1.0))
    d.put("FloorPot", "Pot_Clay", y, x=9.45, z=5.75)                             # where the water comes down
    d.put("FloorPan", "Pan_Brass", y, 0.4, x=9.5, z=6.25)
    d.put("Chair", "Chair_Wooden", y, -SIDEWAYS, x=10.15, z=5.9)                 # turned to face them
    d.put("BedroomBag", "Trashbag", y, x=12.73, s=south)
    d.fans.append(("BedroomFan", (10.4, 6.2)))
    d.tubes.append(("BedroomTube", (10.4, 7.5), 0.0))

    d.ambience = (13.4, y + 1.5, 4.2)
    return d


def dress_303():
    """303, over 203, its long partition gone: one room from the door to the
    street windows. Every seat in the flat stands in a ring in the middle of
    it, a place left open towards the door, all of them turned to a stool
    with a pocket cassette player on it (the thing to look at). The family
    portraits hang upside down, and the cupboard has been turned to face the
    wall. Nothing else is out of place: the kitchen as it was left, the bed
    against the wall, shoes by the door. Water lies on the floor here as
    well; it is what comes through 203's ceiling. [What went on here is
    undecided: the room shows that something did. Nothing moves, nothing
    sounds, nothing jumps.]"""
    d = Dressing("303")
    y = d.floor
    west, east = BAY_INSIDE[1]                  # party walls: x 9.2 and 15.0
    north = 0.2                                 # corridor wall
    stub = 4.2                                  # south face of the kitchen's wall (x 9.2..11.6, z 4.0..4.2)

    # Kitchen recess (x 9.2..11.6, z 0.2..4.0), open to the east.
    slab = cooking_platform(d, west)
    riser_coupling(d, water_riser(d))
    d.put("Bottle", "Bottle_Gallon", slab, 0.4, x=9.42, z=0.6)
    d.put("OpenPot", "Pot_Brass_Open", slab, x=9.5, z=1.2)
    d.put("Stove", "Stove_Gas_2Burner", slab, SIDEWAYS, x=9.55, z=1.95)          # knobs to the room
    d.put("Kettle", "Kettle_Old", slab, SIDEWAYS - 0.4, x=9.5, z=2.75)
    d.put("Crate", "Crate_Plastic", y, SIDEWAYS, w=west, z=0.95)                 # under the platform
    d.put("Cylinder", "LPG_Cylinder", y, w=west, z=2.4)
    d.tubes.append(("KitchenTube", (10.4, 2.0), SIDEWAYS))

    # Inside the door (x 13..14; it swings in over x 12.83..13.98, z < 1.08)
    # and along the east wall, as far as the hall begins (z 4.2).
    d.put("ShoeRack", "Shoe_Rack", y, x=14.55, n=north)
    d.put("Table", "Table_Small", y, x=12.25, n=north)
    d.on("TableBasket", "Basket_Wicker", "Table", 0.2)
    d.put("Daybed", "Daybed_Cane", y, -SIDEWAYS, e=east, z=2.9)                  # where it always stood
    # A screen on from the end of the kitchen's wall, its post flush with the
    # wall's south face: from the door the west half of the ring is behind it
    # until he steps round its post.
    plywood_screen(d, "x", stub - 0.04, 11.6, 12.8, 12.8)
    d.solid("KitchenFin", 11.62, 11.72, y, y + 2.08, north, 1.74, "partition")
    d.tubes.append(("EntranceTube", (12.9, 2.6), SIDEWAYS))

    # The hall (x 9.2..15, z 4.2..8.2; street windows x 9.9..11.1 and
    # 12.9..14.1). The ring: seven seats on a circle of 1.4 m, 45 degrees
    # apart, each facing its middle; the eighth place, the one towards the
    # door, is empty. Named by where they stand, from the east round by the south.
    cx, cz, radius = 12.1, 6.2, 1.4
    ring = (("SeatE", "Chair_Rocking"), ("SeatSE", "Stool_Workshop"), ("SeatS", "Chair_School"),
            ("SeatSW", "Chair_Wooden"), ("SeatW", "Chair_Monobloc"), ("SeatNW", "Stool_Wooden"),
            ("SeatN", "Chair_Painted_Tall"))
    for k, (name, piece) in enumerate(ring):
        a = k * math.pi / 4
        d.put(name, piece, y, math.atan2(-math.cos(a), -math.sin(a)),
              x=cx + radius * math.cos(a), z=cz + radius * math.sin(a))
    d.put("RingStool", "Stool_Painted", y, x=cx, z=cz)
    d.finds.append(("CassettePlayer", CASSETTE_PLAYER, "res://story/items/cassette_player_flat_303.tres",
                    "Player_Cassette", (cx, d.top("RingStool"), cz), 0.35))
    d.put("Cupboard", "Cabinet_Painted", y, -SIDEWAYS, w=west, z=5.05, gap=0.3)  # its doors to the wall, a foot off it
    d.pictures.append(("PortraitRow", "row", (east - 0.002, y + 1.8, 5.3), -SIDEWAYS, 180.0))      # all three upside down
    d.pictures.append(("PortraitLone", "lone", (east - 0.002, y + 1.8, 6.6), -SIDEWAYS, 177.0))
    d.pictures.append(("PortraitPair", "pair", (11.0, y + 1.8, stub + 0.002), 0.0, 182.5))
    d.fans.append(("HallFan", (cx, cz)))                                         # over the middle of the ring
    d.tubes.append(("HallTube", (14.3, 6.2), SIDEWAYS))

    d.ambience = (cx, y + 1.5, cz)
    return d


def dress_305():
    """305, beside 307: lived in until a moment ago, and the one flat on the
    floor that was looked after. Front room: the cooking platform in use; a
    steel office desk with a kerosene lantern, a flask and a notebook on it
    (the notebook is the thing to look at), and its chair on its back on the
    floor; a suitcase and cartons inside the door and the bookshelf emptied
    into them, the packing not finished. Bedroom: a made bed, an alarm clock,
    water put by in cans, and both street windows shut off from inside: the
    cupboard dragged in front of one, the sofa stood on its end against the
    other. [Who stayed here, why the windows are shut off and why the packing
    stopped is undecided. Nothing here points at 307.]"""
    d = Dressing("305")
    y = d.floor
    west, east = BAY_INSIDE[2]                  # party walls: x 15.2 and 20.8
    north, south = 0.2, SOUTH_FACADE            # corridor wall and street wall
    bedroom = 4.4                               # the bedroom's north wall (partition z 4.2..4.4, doorway x 16.4..17.4)

    # Front room (x 15.2..20.8, z 0.2..4.2). Its door (x 19..20) swings in
    # over x 18.83..19.98, z < 1.08. The cooking platform is on the west wall.
    slab = cooking_platform(d, west, 0.56)
    d.put("PlatformBottle", "Bottle_Gallon", slab, 0.5, x=west + 0.2, z=0.55)
    d.put("Stove", "Stove_Gas_2Burner", slab, SIDEWAYS, x=west + 0.35, z=1.25)   # knobs to the room
    d.on("StoveKettle", "Kettle_Old", "Stove", SIDEWAYS + 0.5, dz=0.15)          # on the near burner
    d.put("OpenPot", "Pot_Brass_Open", slab, x=west + 0.3, z=1.95)
    d.put("CuttingBoard", "Board_Cutting", slab, SIDEWAYS - 0.1, x=west + 0.33, z=2.6)
    d.put("Cylinder", "LPG_Cylinder", y, w=west, z=1.0)                          # under the stove
    d.put("Can1", "Water_Can", y, w=west, z=2.15)
    d.put("Can2", "Water_Can", y, 0.25, w=west, z=2.6)
    d.put("Carton1", "Carton", y, SIDEWAYS, x=17.0, n=north)                     # the packing, inside the door
    d.on("Carton2", "Carton", "Carton1", SIDEWAYS + 0.3, n=north)
    d.put("Suitcase", "Suitcase_Plain", y, 0.12, x=17.9, n=north)
    d.put("Carton3", "Carton", y, 0.5, x=17.45, z=1.25)                          # one more, out on the floor
    d.on("Basket", "Basket_Wicker", "Carton3", 0.5 + SIDEWAYS)
    d.put("Trashbag", "Trashbag", y, 0.4, e=east, n=north)
    d.put("Desk", "Desk_Metal", y, -SIDEWAYS, e=east, z=2.85)                    # kneehole to the room
    d.on("Lantern", "Lantern_Kerosene", "Desk", 0.7, dx=0.1, dz=-0.72)
    d.on("Thermos", "Thermos_Plastic", "Desk", -0.5, dx=0.22, dz=-0.36)
    d.keep("Letters", "Letters_Bundle", "Desk", "DrawerR1", dz=0.05, yaw=0.1)                  # in its drawers
    d.keep("GlassesCase", "Glasses_Case", "Desk", "DrawerR2", dz=0.15, yaw=-0.2)
    d.keep("Candles", "Candles_Matches", "Desk", "DrawerL1", dz=-0.14, yaw=0.4)
    desk_x, _, desk_z = d.find("Desk")[2]
    d.finds.append(("Notebook", NOTEBOOK, "res://story/items/notebook_flat_305.tres", "Notebook_Closed",
                    (desk_x - 0.2, d.top("Desk"), desk_z + 0.08), -SIDEWAYS + 0.25))
    d.put("FallenChair", "Chair_Wooden_Fallen", y, SIDEWAYS - 0.3, x=18.85, z=3.05)   # went over backwards from the desk
    d.put("Bookshelf", "Bookshelf_Worn", y, math.pi, x=18.2, s=bedroom - T)          # against the partition, emptied into the cartons
    d.fans.append(("FrontRoomFan", (18.0, 2.2)))
    d.tubes.append(("FrontRoomTube", (17.2, 3.7), 0.0))

    # Bedroom (x 15.2..20.8, z 4.4..8.2; street windows x 15.9..17.1 and
    # 18.9..20.1, sills at 0.9 m). The cupboard and the sofa do not stand
    # square: they were dragged there.
    d.put("Cupboard", "Cabinet_Painted", y, math.pi + 0.07, x=16.5, s=south)     # in front of the west window
    d.put("Sofa", "Sofa_Painted_Upended", y, math.pi - 0.05, x=19.5, s=south)    # ...and on its end against the east one
    d.put("Daybed", "Daybed_Cane", y, x=19.3, n=bedroom)                         # back to the partition
    plywood_screen(d, "z", 18.0, 6.4, south, 6.4)                                # from the street wall, between the two windows
    d.solid("DeskReturn", 18.42, 18.5, y, y + 2.1, 0.2, 1.28, "partition")
    d.put("BedStool", "Stool_Painted", y, 0.2, e=d.extent("Daybed")[0][0], n=bedroom)
    d.on("AlarmClock", "Clock_Alarm", "BedStool", 0.3)
    # A steel almirah against the west wall, emptied, its doors to the room:
    # where he shuts himself in when it comes along the corridor (S7,
    # re-planned 18 Dec 2026). The cans were put by beside it.
    d.hideouts.append(("Almirah", (west + 0.3, y, 6.1), math.pi / 2))
    d.put("WaterCan1", "Water_Can", y, SIDEWAYS, w=west, z=4.85)
    d.put("WaterCan2", "Water_Can", y, SIDEWAYS + 0.2, w=west, z=5.3)
    d.put("Bottle", "Bottle_Gallon", y, 0.8, x=20.55, z=4.65)
    d.fans.append(("BedroomFan", (18.0, 6.3)))
    d.tubes.append(("BedroomTube", (16.3, 6.3), SIDEWAYS))

    d.ambience = (18.0, y + 1.5, 4.3)
    return d


DRESSINGS = {"103": dress_103(), "203": dress_203(), "303": dress_303(), "305": dress_305()}
assert DRESSINGS.keys() == OPTIONAL_FLATS.keys(), "every optional flat is dressed"
tail.append('[node name="Flats" type="Node3D" parent="."]\n')
for dressing in DRESSINGS.values():
    tail += dressing.emit()

tail.append("\n".join([
    '[node name="FireDoor" type="Node3D" parent="."]', 'position = Vector3(5.25, 9, -0.8)',
    f"rotation = Vector3(0, {-math.pi / 2:.7f}, 0)", f'script = ExtResource("{SLIDING_SCRIPT}")',
    "look = 1", "width = 1.6", "height = 2.15", "start_open = false",
    'release_flag = &"maya_warning_heard"', f'slide_sound = ExtResource("{SLIDE_SOUND}")',
    f'bang_sound = ExtResource("{SLIDE_BANG}")', ""]))

# Drips (owner, 18 Dec 2026: "we can add like water droplets wherever
# applicable in that scene with a subtle drop sound"): old leaks under the
# wettest stains (STAINS, "Scare detailing"), dripping from the start,
# quietly, each at its own pace. In 203 into the vessels put under them (the
# drop is gone into the vessel, 60% of its height up: no puddle); elsewhere
# onto the floor (a small glossy puddle, its ring). props/water/ceiling_drip.gd
# with autostart; building_test _test_drips. Never in 307, never in a walk's
# doorway; quiet enough to be heard only near (max 7 m).
DRIP_SCRIPT = ext_id("Script", "res://props/water/ceiling_drip.gd")
DRIP_SOUND = ext_id("AudioStream", "res://assets/audio/sfx/water_drip.wav")
DRIPS = [  # name, storey, (x, z) or the vessel it falls into (flat, piece), every (s), puddle radius
    ("Bucket203", 2, ("203", "DripBucket"), 3.1, 0.0),
    ("Clay203", 2, ("203", "DripClay"), 4.6, 0.0),
    ("FloorPot203", 2, ("203", "FloorPot"), 3.7, 0.0),
    ("FloorPan203", 2, ("203", "FloorPan"), 5.3, 0.0),
    ("Hall303", 3, (13.7, 7.55), 2.6, 0.18),
    ("Hall303West", 3, (10.55, 5.6), 4.1, 0.15),
    ("Entrance303", 3, (14.3, 1.75), 5.0, 0.13),
    ("Corridor3By307", 3, (21.7, -0.62), 3.4, 0.16),
    ("Corridor2", 2, (15.1, -0.66), 4.4, 0.14),
    ("Landing3", 3, (2.5, -0.85), 5.6, 0.12),
]
tail.append('[node name="Drips" type="Node3D" parent="."]\n')
for name, n, at, every, puddle in DRIPS:
    floor = n * STOREY
    if isinstance(at[0], str):
        flat, piece = at
        (x0, x1), (y0, y1), (z0, z1) = DRESSINGS[flat].extent(piece)
        x, z, land = (x0 + x1) / 2, (z0 + z1) / 2, y0 + 0.6 * (y1 - y0) - floor
    else:
        (x, z), land = at, 0.0
    assert not (FLAT_307_X[0] < x < FLAT_307_X[1] and 0.2 < z < SOUTH_FACADE and n == 3), f"{name}: inside 307"
    assert any(abs(sx - x) < sw / 2 and abs(sz - z) < sh / 2 and abs(sy - (floor + CLEAR)) < 1e-6
               for _, _, (sx, sy, sz), (_, ny, _), (sw, sh), turn, _ in STAINS if ny < 0 and abs(math.sin(turn)) < 0.01) \
        or any(abs(sx - x) < sh / 2 and abs(sz - z) < sw / 2 and abs(sy - (floor + CLEAR)) < 1e-6
               for _, _, (sx, sy, sz), (_, ny, _), (sw, sh), turn, _ in STAINS if ny < 0 and abs(math.cos(turn)) < 0.01), \
        f"{name}: under no ceiling stain"
    tail.append("\n".join([
        f'[node name="{name}" type="Node3D" parent="Drips"]',
        f"position = Vector3({x:.4f}, {floor + land:.4f}, {z:.4f})",
        f'script = ExtResource("{DRIP_SCRIPT}")', f"ceiling = {CLEAR - land:.4f}", f"every = {every:g}",
        f'drip_sound = ExtResource("{DRIP_SOUND}")', "stain_radius = 0.035", f"puddle_radius = {puddle:g}",
        "spread_seconds = 0.0", "autostart = true", "every_jitter = 0.35", "drip_volume_db = -15.0",
        "drip_max_distance = 7.0",
        'metadata/_doc = "An old leak dripping from a stained ceiling (gen_building.py DRIPS; props/water/ceiling_drip.gd)."', ""]))

# Props.
tail.append('[node name="Props" type="Node3D" parent="."]\n')
tail.append("\n".join([
    f'[node name="LiftCallButton" parent="Props" node_paths=PackedStringArray("lift_car") instance=ExtResource("{BUTTON}")]',
    f"position = {v3(0.0, 1.25, -1.5)}", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)",
    'lift_car = NodePath("../../Lift/Shaft/Car")',
    "car_drop = 1.4", "power_cut_delay = 2.4",
    # S2: the lift is out of service (the figure waits at its gate); the power
    # stays on until he flees 407 (S8).
    "out_of_service = true", "",
    # The haunted TV (it replaced the GDD's radio): the interior kit's CRT on
    # 307's small table, facing into the front room. Table top = its published height.
    f'[node name="TV" parent="Props" instance=ExtResource("{TV}")]',
    "position = Vector3(21.25, 9.53309, 1.65)", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)",
    'switched_off_flag = &"tv_switched_off"',
    # The Investigation, Scene 3: off when he comes in; the story switches it on.
    "start_on = false", "turns_itself_back_on = false", "glimpses = false", "switchable = false", "",
    # Scene 3: an old home inverter and its battery under the TV table (01 B6).
    f'[node name="Inverter" parent="Props" instance=ExtResource("{ext_id("PackedScene", "res://props/decor/inverter.tscn")}")]',
    "position = Vector3(21.25, 9.0, 1.7)", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)", ""]))

# Story triggers.
tail.append('[node name="Triggers" type="Node3D" parent="."]\n')
def trigger(name, center, size, props):
    sid = f"Shape_Trigger_{name}"
    subs.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = {v3(*size)}\n')
    tail.append("\n".join([
        f'[node name="{name}" type="Area3D" parent="Triggers"]', f"position = {v3(*center)}",
        f'script = ExtResource("{TRIGGER}")', *props, "",
        f'[node name="CollisionShape3D" type="CollisionShape3D" parent="Triggers/{name}"]',
        f'shape = SubResource("{sid}")', ""]))

trigger("LobbyHello", (4.0, 1.2, 6.0), (6, 2.4, 2.5), [f"lines = {line_array('lobby_0')}",
                                                       'set_flags = Array[StringName]([&"lobby_called_out"])'])
# Owner, 5 Dec 2026: something draws him down the ground floor's corridor
# before he goes up, and from its far end, looking back, he sees a woman's
# silhouette go up the stairs (levels/part1/stairs_sighting.gd; the lure is
# PROPOSED). The box takes the corridor's last 4.5 m (x 22.5..27, past the
# last doors) before the power cut; Story/Sighting holds the lure's door and
# her way: out of the lobby (hidden from the corridor by its south wall),
# across the landing, the foot of flight A, the half-landing.
trigger("CorridorEnd", ((22.5 + END_X) / 2, 1.2, CORR_N / 2), (END_X - 22.5, 2.4, -CORR_N), [
    'blocking_flags = Array[StringName]([&"power_out"])',
    'set_flags = Array[StringName]([&"corridor_end_reached"])'])
# [The Puja story's scream on the 2nd floor's stairs: retired 5 Dec 2026. Its
# other beats below (DoorSounds307, Leaving307, StairsGhost, SoundAbove,
# GuardFound, the blood, the guard, the gate chain) wait on flags The
# Investigation never sets: they stay inert until they are cleared away.]
trigger("DoorSounds307", (24.0, 10.2, -0.8), (5.0, 2.4, 1.6), [
    'required_flags = Array[StringName]([&"heard_puja_scream"])',
    'blocking_flags = Array[StringName]([&"door_307_breached"])', f"lines = {line_array('door_0')}"])
# Scene 4 begins as he steps out of 307 with the necklace. Owner, 3 Dec 2026:
# the door slams shut behind him, he turns to it gasping, and only then does
# the blood trail appear (levels/part1/scene4_sequence.gd sets
# blood_trail_revealed; see "The blood trail"). The box lies in the corridor
# just outside 307's door (x 25..26; the wall is z 0..0.2), 0.2 m clear of the
# wall, so the player's 0.3 m capsule reaches it only once he is through the
# doorway (centre at z ~0.1). On the way in has_necklace is not set yet: nothing.
trigger("Leaving307", (25.5, 9.0 + 1.2, -0.45), (1.2, 2.4, 0.5), [
    'required_flags = Array[StringName]([&"has_necklace"])',
    'set_flags = Array[StringName]([&"left_307"])'])
# Owner, 3 Dec 2026: going down, "at the junction between the first and second
# floor", Maya's ghost rushes at him and he faints (scene4_sequence.gd); later
# the same day: whether or not he has tried the lift on the 3rd floor. The box
# covers the lane-A half of the 1st floor's mid landing (y 4.6): the way down
# from there. Coming up, the blood flag isn't set yet.
MID_LANDING_1 = STOREY + 1.6
trigger("StairsGhost", ((LANE_A[0] + LANE_A[1]) / 2, MID_LANDING_1 + 1.0, (MID_Z0 + MID_Z1) / 2),
        (LANE_A[1] - LANE_A[0], 2.0, MID_Z0 - MID_Z1), [
    'required_flags = Array[StringName]([&"blood_trail_revealed"])',
    'blocking_flags = Array[StringName]([&"ghost_pounced"])',
    'set_flags = Array[StringName]([&"ghost_pounced"])'])
# Owner, 4 Dec 2026, Phase 2 ("Scene 5: a subtle optional sound from the floor
# above"; docs/part1_revised_design_2026-12-04.md, section 1): back on the 1st
# floor's landing after 103, on his way down to the basement, a creak and a
# heavy footstep come from the floor above (levels/part1/scene5_sequence.gd).
# The box takes the whole landing (x 0..3, z 0..-1.6), so he crosses it on any
# way down; until he has come to in 103 and read the circular it does nothing
# (the circular read on the way up is not enough).
trigger("SoundAbove", (CORE_X1 / 2, STOREY + 1.2, LANDING_Z / 2), (CORE_X1, 2.4, -LANDING_Z), [
    'required_flags = Array[StringName]([&"woke_in_103", &"generator_clue_read"])',
    'blocking_flags = Array[StringName]([&"sound_above_heard"])',
    'set_flags = Array[StringName]([&"sound_above_heard"])'])
# Owner, 3 Dec 2026: from the basement he goes back to the security desk and
# finds the guard dead in his chair (levels/part1/scene6_sequence.gd). The body
# is there once he has read the note on the generator-room door (the GuardBody
# FlagReveal); in the script's Scene 7 the chair is still empty. The trigger
# takes the 2.2 m round the chair, so he is close when he takes it in.
GUARD = ext_id("PackedScene", "res://props/people/dead_guard.tscn")
_, _, (chair_x, _, chair_z), chair_yaw = next(c for c in clutter if c[0] == "G_DeskChair")
tail.append("\n".join([
    '[node name="GuardBody" type="Node3D" parent="."]', f'script = ExtResource("{REVEAL}")',
    'reveal_flag = &"key_note_read"', "",
    f'[node name="DeadGuard" parent="GuardBody" instance=ExtResource("{GUARD}")]',
    f"position = {v3(chair_x, 0.0, chair_z)}", f"rotation = Vector3(0, {chair_yaw:.6f}, 0)", ""]))
# Owner, 4 Dec 2026 (Phase 2): once the gate has slammed it is held by a heavy
# chain and a padlock that were not there when he came in (tools/blender/
# build_props_kit.py gate_chain; docs/part1_revised_design_2026-12-04.md,
# section 5): wound round the stem of the knob on the steel gate's bolt
# (yard side; props kit Gate_Steel_Fittings),
# pulled round the jamb's corner and padlocked to an eye bolt in the wall,
# 15 cm past the opening (x 3..4), level with the knob. [Who put it there:
# OPEN.] building_test checks where it sits.
GATE_CHAIN = ext_id("PackedScene", "res://assets/models/props/Gate_Chain.glb")
GATE_CHAIN_AT = (4.15, 0.95, 14.0)            # the eye bolt's plate on the wall's yard face
tail.append("\n".join([
    '[node name="GateChain" type="Node3D" parent="."]', f'script = ExtResource("{REVEAL}")',
    'reveal_flag = &"gate_locked"', "",
    f'[node name="Chain" parent="GateChain" instance=ExtResource("{GATE_CHAIN}")]',
    f"position = {v3(*GATE_CHAIN_AT)}", f"rotation = Vector3(0, {math.pi:.6f}, 0)", ""]))
trigger("GuardFound", (chair_x, 1.2, chair_z), (4.4, 2.4, 4.4), [
    'required_flags = Array[StringName]([&"key_note_read"])',
    'blocking_flags = Array[StringName]([&"guard_found"])',
    'set_flags = Array[StringName]([&"guard_found"])'])
# Where the beat stands things: she comes from the foot of that flight, on the
# 1st floor's landing; he comes to on the floor of 103's front room, facing
# the bench by the door (where the residents' circular lies).
tail.append('[node name="Story" type="Node3D" parent="."]\n')
# GhostWatch: the head of that flight, where he is when she comes (the mid
# wall would hide the flight from where the trigger first catches him).
# The chase (owner, 3 Dec 2026: "the ghost should start chasing the player
# should come from the corridor of the ground floor keep a wardrobe or a few
# wardrobes down outside the generator room so that the player can hide
# there"; levels/part1/chase.gd).
#   Almirahs/   five steel almirahs (props/almirah) in the basement hall by the
#               generator room: four against the north wall, one against the
#               south wall; old ones carried down to the basement
#   Story/ChaseWays/  the ways the ghost can go: a Marker3D per place, its
#               metadata "links" the places she can walk to from it in a
#               straight line (building_test checks every link is clear):
#               every landing and flight from the basement to the 3rd floor,
#               the corridors, the flats' doors, the lobby and the yard, the
#               basement hall and the front of each almirah
#   Story/GhostChaseStart  where she comes from: the far end of the ground
#               floor's corridor, facing back along it
#   Story/GhostExit        where she goes: through the basement door to the
#               stair landing
ALMIRAH = ext_id("PackedScene", "res://props/almirah/almirah.tscn")
ALMIRAH_D = 0.568                              # its depth with the handles (tests/specs/almirah.json)
ALMIRAHS = [(x, -5.98 + 0.28, 0.0) for x in (14.2, 15.3, 16.4, 17.5)] + [(15.4, 1.98 - 0.288, math.pi)]
tail.append('[node name="Almirahs" type="Node3D" parent="."]\n')
for i, (x, z, yaw) in enumerate(ALMIRAHS):
    tail.append("\n".join([f'[node name="Almirah{i}" parent="Almirahs" instance=ExtResource("{ALMIRAH}")]',
                           f"position = {v3(x, -STOREY, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))

# The garbage drums (owner, 5 Dec 2026: "When I go down in the basement near
# the generator room there should be a drum for garbage where i should be
# able to hide and another tripped over and fallen"; tools/blender/build_drum.py,
# tests/specs/drum.json):
#   Drums/Drum0       a GarbageDrum (props/drum) to hide in: against the hall's
#                     east wall just north of the generator-room door (clear of
#                     its swing), its front to the hall; the chase searches it
#                     with the almirahs
#   Drums/DrumFallen  one knocked over against the south wall, between the
#                     step ladder and the cement, its mouth to the hall and its
#                     rubbish spilled out of it (Clutter/B_Spill1, B_Spill2)
#   Drums/DrumFallenLid  its lid on the floor by the wall, with a collider of
#                     its own (a flat cylinder round it, within 1 cm)
DRUM = ext_id("PackedScene", "res://props/drum/garbage_drum.tscn")
DRUM_FALLEN = ext_id("PackedScene", "res://assets/models/drum/Drum_Steel_Fallen.glb")
DRUM_LID = ext_id("PackedScene", "res://assets/models/drum/Drum_Steel_Lid.glb")
DRUM_SPEC = json.loads((ROOT / "tests" / "specs" / "drum.json").read_text(encoding="utf-8"))["pieces"]
LID_R = DRUM_SPEC["Drum_Steel_Lid"]["bounds"][1][0]                     # 0.314: the lid, wider than the drum
LID_LOW, LID_HIGH = DRUM_SPEC["Drum_Steel_Lid"]["bounds"][0][2], DRUM_SPEC["Drum_Steel_Lid"]["bounds"][1][2]
FALLEN_HALF = DRUM_SPEC["Drum_Steel_Fallen"]["bounds"][1][0]             # half its length, lying
HALL_EAST, HALL_SOUTH = 21.0, 2.0
DRUM_STAND = (HALL_EAST - WALL_GAP - LID_R, -3.4)                       # x, z; its front (+Z) turned to -X
DRUM_FALLEN_AT = (19.2, HALL_SOUTH - WALL_GAP - FALLEN_HALF)             # its open end (+X) turned to -Z
DRUM_LID_YAW = 0.4                                                        # dropped, not squared up
LID_REACH = LID_R * (abs(math.cos(DRUM_LID_YAW)) + abs(math.sin(DRUM_LID_YAW)))   # its turned bounding box
DRUM_FALLEN_LID = (18.25, HALL_SOUTH - WALL_GAP - LID_REACH)
tail.append('[node name="Drums" type="Node3D" parent="."]\n')
tail.append("\n".join([
    f'[node name="Drum0" parent="Drums" instance=ExtResource("{DRUM}")]',
    f"position = Vector3({DRUM_STAND[0]:.4f}, {-STOREY:.4f}, {DRUM_STAND[1]:.4f})", f"rotation = Vector3(0, {-math.pi / 2:.6f}, 0)", "",
    f'[node name="DrumFallen" parent="Drums" instance=ExtResource("{DRUM_FALLEN}")]',
    f"position = Vector3({DRUM_FALLEN_AT[0]:.4f}, {-STOREY:.4f}, {DRUM_FALLEN_AT[1]:.4f})", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)", "",
    f'[node name="DrumFallenLid" parent="Drums" instance=ExtResource("{DRUM_LID}")]',
    f"position = Vector3({DRUM_FALLEN_LID[0]:.4f}, {-STOREY - LID_LOW + 0.001:.4f}, {DRUM_FALLEN_LID[1]:.4f})",
    f"rotation = Vector3(0, {DRUM_LID_YAW}, 0)", "",
    '[node name="Collider" type="StaticBody3D" parent="Drums/DrumFallenLid"]',
    'metadata/collision_visual = NodePath("../Drum_Steel_Lid_Detail")', "",
    '[node name="Shape" type="CollisionShape3D" parent="Drums/DrumFallenLid/Collider"]',
    f"position = Vector3(0, {(LID_LOW + LID_HIGH) / 2:.4f}, 0)", 'shape = SubResource("Shape_DrumLid")', ""]))
subs.append(f'[sub_resource type="CylinderShape3D" id="Shape_DrumLid"]\nheight = {LID_HIGH - LID_LOW:.4f}\nradius = {LID_R:.4f}\n')

ways = {}            # name -> (x, y, z)
links = []           # (a, b)


def way(name, at, *to):
    ways[name] = at
    links.extend((name, t) for t in to)


HALL_BENDS = {
    (1, 12): [(9.1, -0.8), (9.1, -2.47), (11.15, -2.47), (11.15, -0.8)],
    (2, 12): [(9.75, -0.8), (9.75, -5.04), (12.66, -5.04), (12.66, -2.85), (15.1, -2.85), (15.1, -0.8)],
    (3, 6): [(3.95, -0.8), (3.95, 2.7), (6.3, 2.7), (6.3, -0.8)],
}
for n in range(-1, 4):
    y = n * STOREY
    way(f"L{n}", (1.5, y, -0.8))
    if n >= 0:                                 # the corridor, landing to dead end
        previous = f"L{n}"
        for end in (6, 12, 18, 24):
            for j, (x, z) in enumerate(HALL_BENDS.get((n, end), ())):
                turn = f"Bend{n}_{j}"
                way(turn, (x, y, z), previous)
                previous = turn
            way(f"C{n}_{end}", (float(end), y, -0.8), previous)
            # C2_12 lies in a spur west of the bay's exit.
            if (n, end) != (2, 12):
                previous = f"C{n}_{end}"
    if n < 3:                                  # the flights up to the next floor
        way(f"A{n}", ((LANE_A[0] + LANE_A[1]) / 2, y, LANDING_Z), f"L{n}")
        way(f"MA{n}", ((LANE_A[0] + LANE_A[1]) / 2, y + 1.6, (MID_Z0 + MID_Z1) / 2), f"A{n}")
        way(f"MB{n}", ((LANE_B[0] + LANE_B[1]) / 2, y + 1.6, (MID_Z0 + MID_Z1) / 2), f"MA{n}")
        way(f"B{n}", ((LANE_B[0] + LANE_B[1]) / 2, y + STOREY, LANE_B_EXT_Z), f"MB{n}", f"L{n + 1}")
for flat, x, n, corridor in (("103", 13.5, 1, "C1_12"), ("203", 13.5, 2, "C2_12"), ("303", 13.5, 3, "C3_12"),
                             ("305", 19.5, 3, "C3_18"), ("307", 25.5, 3, "C3_24")):
    way(f"D{flat}", (x, n * STOREY, -0.5), corridor)            # in front of the flat's door
    way(f"F{flat}", (x, n * STOREY, 0.8), f"D{flat}")           # just inside it
way("Lobby1", (3.0, 0.0, 1.2), "L0", "C0_6")
way("Lobby2", (5.0, 0.0, 4.0), "Lobby1")
way("Entrance", (4.0, 0.0, 7.4), "Lobby2")
way("Yard1", (4.0, 0.0, 9.6), "Entrance")
way("Yard2", (3.6, 0.0, 12.8), "Yard1")
way("HallDoor", (3.9, -STOREY, -0.8), "L-1")
for a, b in ((3.9, 6), (6, 9.5), (9.5, 12), (12, 15), (15, 18)):
    way(f"H{b}", (float(b), -STOREY, -0.8), "HallDoor" if a == 3.9 else f"H{a}")
way("GenDoor", (20.2, -STOREY, -1.9), "H18")
for i, (x, z, yaw) in enumerate(ALMIRAHS):     # in front of each almirah, 0.75 m out
    front = z + (0.28 + 0.75) * (1.0 if yaw == 0.0 else -1.0)
    way(f"Almirah{i}", (x, -STOREY, front))
links += [("Almirah0", "H12"), ("Almirah0", "Almirah1"), ("Almirah1", "Almirah2"), ("Almirah2", "Almirah3"),
          ("Almirah3", "H18"), ("Almirah4", "H15")]
# In front of the drum, 0.75 m out from its side.
way("Drum0", (DRUM_STAND[0] - DRUM_SPEC["Drum_Steel"]["bounds"][1][0] - 0.75, -STOREY, DRUM_STAND[1]),
    "GenDoor", "H18", "Almirah3")
tail.append('[node name="ChaseWays" type="Node3D" parent="Story"]\n')
for name, (x, y, z) in ways.items():
    near = sorted({b for a, b in links if a == name} | {a for a, b in links if b == name})
    tail.append("\n".join([f'[node name="{name}" type="Marker3D" parent="Story/ChaseWays"]', f"position = {v3(x, y, z)}",
                           "metadata/links = PackedStringArray(" + ", ".join(f'"{t}"' for t in near) + ")", ""]))
for name, (x, y, z), yaw in (("GhostChaseStart", (24.5, 0.0, -0.8), math.pi / 2), ("GhostExit", (1.2, -STOREY, -0.8), 0.0)):
    tail.append("\n".join([f'[node name="{name}" type="Marker3D" parent="Story"]', f"position = {v3(x, y, z)}",
                           f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))

tail.append('[node name="Sighting" type="Node3D" parent="Story"]\n')
SIGHTING_PATH = [(1.0, 0.0, 1.3),                                            # in the lobby, by the landing
                 ((LANE_A[0] + LANE_A[1]) / 2, 0.0, LANDING_Z + 0.4),        # the foot of flight A, clear of its ramp
                 ((LANE_A[0] + LANE_A[1]) / 2, 1.6, (MID_Z0 + MID_Z1) / 2)]  # the half-landing
for i, (x, y, z) in enumerate(SIGHTING_PATH):
    tail.append("\n".join([f'[node name="Path{i}" type="Marker3D" parent="Story/Sighting"]', f"position = {v3(x, y, z)}", ""]))
for name, (x, y, z), yaw in (("GhostStart", ((LANE_A[0] + LANE_A[1]) / 2, STOREY, -1.25), 0.0),
                             ("GhostWatch", ((LANE_A[0] + LANE_A[1]) / 2, MID_LANDING_1, MID_Z0 - 0.55), math.pi),
                             ("WakeIn103", (13.3, STOREY, 5.6), 0.0),
                             # Scene 5: where the creak and the footstep come from, on the floor above
                             # the 1st floor's landing (the 2nd floor's corridor, by its landing).
                             ("SoundAbove", (3.6, 2 * STOREY + 0.1, -0.8), 0.0)):
    tail.append("\n".join([f'[node name="{name}" type="Marker3D" parent="Story"]', f"position = {v3(x, y, z)}",
                           f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))


# --- Matsubara Heights (the Japanese conversion, approved 13 Dec 2026) -------------
# What its story stands in the building, where its beats fire and where its
# figures stand (the scripts are levels/part1/matsubara/*.gd; screenplay S0-S11
# in the proposal doc). The node keeps the name "Investigation" for the props
# both stories share (the generator, the drawer cabinet).
INV = "Investigation"
tail.append(f'[node name="{INV}" type="Node3D" parent="."]\n')
DESK_TOP = clutter_size("Table_Wooden")[2]
_, _, (desk_x, _, desk_z), _ = next(c for c in clutter if c[0] == "G_Desk")
EXAMINE_BOOK = ext_id("PackedScene", "res://props/decor/notebook.tscn")
EXAMINE_SHEET = ext_id("PackedScene", "res://props/decor/job_sheet.tscn")


def inv_item(name, scene, item, at, yaw=0.0, parent=INV):
    tail.append("\n".join([f'[node name="{name}" parent="{parent}" instance=ExtResource("{scene}")]',
                           f"position = {v3(*at)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                           f'item = ExtResource("{ext_id("Resource", f"res://story/items/{item}.tres")}")', ""]))


# S2: the caretaker's log open on the desk (the first clue: Kuroda, 407), the
# tenant register beside it. [The desk becomes the caretaker's room's: M5.]
inv_item("CaretakerLog", EXAMINE_BOOK, "caretaker_log", (desk_x - 0.25, DESK_TOP, desk_z - 0.05), 0.2)
inv_item("TenantRegister", EXAMINE_BOOK, "tenant_register", (desk_x + 0.25, DESK_TOP, desk_z + 0.02), -0.25)
breaker_wall = corridor_face(2, "south", 17.82, 18.28)
BREAKER = ext_id("PackedScene", "res://props/lights/stair_breaker.tscn")
tail.append("\n".join([
    f'[node name="StairBreaker" parent="{INV}" instance=ExtResource("{BREAKER}")]',
    f"position = {v3(18.05, 2 * STOREY + 1.45, breaker_wall - 0.002)}", f"rotation = Vector3(0, {math.pi:.7f}, 0)", ""]))
# The drawer cabinet beside the desk, against the street wall: dressing now
# (its drawer stays shut).
CABINET_AT = (7.35, 0.0, SOUTH_FACADE - WALL_GAP - 0.25)
tail.append("\n".join([
    f'[node name="DrawerCabinet" parent="{INV}" instance=ExtResource("{ext_id("PackedScene", "res://props/decor/drawer_cabinet.tscn")}")]',
    f"position = {v3(*CABINET_AT)}", f"rotation = Vector3(0, {math.pi:.6f}, 0)", "",
    # S10: the generator on its plinth at the flooded room's far end, long
    # along the room, its work lamp on a cord from the ceiling.
    f'[node name="Generator" parent="{INV}" instance=ExtResource("{ext_id("PackedScene", "res://props/generator/generator_set.tscn")}")]',
    f"position = {v3(*GENERATOR_AT)}", f"ceiling_above = {GEN_CEIL - GEN_PLINTH_TOP:g}", ""]))
# The fronts of the open drawers expose these pickups past the desktop.
def drawer_slots(piece, parts, z):
    slots = []
    for part in parts:
        y, (x0, x1), (z0, z1) = DRAWER_THINGS[(piece, part)]
        assert z0 + 0.1 < z < z1 - 0.1
        slots.append(f'"{part}": Vector3({(x0 + x1) / 2:.5f}, {y + THING_LIFT:.5f}, {z:g})')
    return "metadata/drawer_slots = {" + ", ".join(slots) + "}"


KEY_PICKUP = ext_id("PackedScene", "res://props/keys/key_lying_pickup.tscn")
FUSE_PICKUP = ext_id("PackedScene", "res://props/lights/stair_fuse.tscn")
tail.append("\n".join([
    f'[node name="SpareKey307" parent="Flats/Flat305/Furniture/Desk" instance=ExtResource("{KEY_PICKUP}")]',
    drawer_slots("Desk_Metal", ("DrawerL1", "DrawerL2"), 0.275), "rotation = Vector3(0, 1.570796, 0)",
    f'item = ExtResource("{ext_id("Resource", "res://story/items/key_307.tres")}")',
    'flag_on_pickup = &"has_key_307"', "",
    '[node name="Store306" type="Node3D" parent="."]', "",
    # The spare fuse on the store's shelves, at the height of his chest.
    f'[node name="StairFuse" parent="Store306" instance=ExtResource("{FUSE_PICKUP}")]',
    f"position = Vector3({STORE_RACK[0] + 0.16:.4f}, {2 * STOREY + SHELF_BOARDS[2] + 0.001:.4f}, {STORE_RACK[1] + 0.12:.4f})", ""]))
inv_item("MovingList305", EXAMINE_SHEET, "moving_list_305", (20.36, 3 * STOREY + 0.7875, 3.25), -0.2)
# The store that reads 306: spares on steel shelves, and somebody has been
# sleeping in it, by candlelight, with the door locked.
STORE_FLOOR = 2 * STOREY
for name, piece, (x, y, z), yaw in (
    ("Rack", "Shelves_Steel", (STORE_RACK[0], 0.0, STORE_RACK[1]), 0.0),
    ("RackTools", "Toolbox_Metal", (STORE_RACK[0] - 0.26, SHELF_BOARDS[2], STORE_RACK[1]), 0.08),
    ("RackCrate", "Crate_Plastic", (STORE_RACK[0] - 0.22, SHELF_BOARDS[1], STORE_RACK[1]), 0.0),
    ("RackBasket", "Basket_Wicker", (STORE_RACK[0] + 0.24, SHELF_BOARDS[1], STORE_RACK[1] + 0.03), 0.3),
    ("RackBleach", "Bottle_Bleach", (STORE_RACK[0] + 0.3, SHELF_BOARDS[3], STORE_RACK[1] + 0.05), 0.4),
    ("RackKettle", "Kettle_Old", (STORE_RACK[0] - 0.2, SHELF_BOARDS[3], STORE_RACK[1]), 2.2),
    ("Bed", "Futon_Folded_Indigo", (STORE[1] - WALL_GAP - 0.36, 0.0, -2.55), SIDEWAYS),
    ("Pillow", "Pillow_Soba", (STORE[1] - 0.36, KIT_SPEC["Futon_Folded_Indigo"][1][1][2], -2.24), SIDEWAYS + 0.2),
    ("Seat", "Crate_Plastic", (20.36, 0.0, -2.16), 0.1),
    ("Candles", "Candles_Matches", (20.46, KIT_SPEC["Crate_Plastic"][1][1][2] + 0.001, -2.14), 0.7),
    ("Thermos", "Thermos_Plastic", (20.56, 0.0, -2.72), 0.0),
    ("Lantern", "Lantern_Kerosene", (20.5, 0.0, -3.05), 0.5),
    ("CartonLow", "Carton", (18.62, 0.0, -4.56), SIDEWAYS),
    ("CartonTop", "Carton", (18.6, KIT_SPEC["Carton"][1][1][2] + 0.001, -4.58), SIDEWAYS + 0.12),
    ("Cement", "Cement_Bag", (19.3, 0.0, -4.5), 0.06),
):
    tail.append(kit_instance("Store306", name, piece, (x, STORE_FLOOR + y, z), yaw))
tail.append("\n".join([
    f'[node name="Tube" parent="Store306" instance=ExtResource("{ext_id("PackedScene", "res://props/lights/tube_light_dead.tscn")}")]',
    f"position = Vector3(19.6, {STORE_FLOOR + CEIL - TUBE_GAP:.4f}, -3.4)", ""]))

# The covers of the ducts (props/vent/vent.gd; DUCT_* and HATCH above).
VENT = ext_id("PackedScene", "res://props/vent/vent.tscn")
GRILLE, LOUVRE_KIND, HATCH_KIND = 0, 1, 2
VENTS = [  # name, the opening's bottom middle on its wall's face, yaw, what it is told
    ("BayGrille", (16.15, 2 * STOREY + DUCT_SILL, -3.9), -math.pi / 2, [f"kind = {GRILLE}", 'open_flag = &"store_vent_open"']),
    ("StoreGrille", (STORE[0], 2 * STOREY + DUCT_SILL, -2.4), math.pi / 2,
     [f"kind = {GRILLE}", "falls = true", "bolted = true", 'open_flag = &"store_vent_out"']),
    ("StairLouvre", ((LOUVRE[0] + LOUVRE[1]) / 2, 2 * STOREY + LOUVRE[2], CORR_N + LINING), 0.0, [f"kind = {LOUVRE_KIND}"]),
    ("BayHatch", ((HATCH[0] + HATCH[1]) / 2, 2 * STOREY, HATCH[2]), 0.0,
     [f"kind = {HATCH_KIND}", "bolted = true", 'open_flag = &"bay_hatch_open"']),
    ("LaundryGrille", (12.25, STOREY + DUCT_SILL, -4.3), -math.pi / 2,
     [f"kind = {GRILLE}", "falls = true", "bolted = true", 'open_flag = &"laundry_vent_open"']),
]
tail.append('[node name="Vents" type="Node3D" parent="."]\n')
for name, (x, y, z), yaw, props in VENTS:
    tail.append("\n".join([f'[node name="{name}" parent="Vents" instance=ExtResource("{VENT}")]',
                            f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)", *props, ""]))

# Clues he finds instead of being told (owner, 23 Dec 2026: "leave some clues here
# and there in the building for the player to find it dont make it so
# probable"): notes on the walls (props/decor/paper_note.tscn), each on bare
# wall at reading height. building_test _test_paper_notes.
NOTE = ext_id("PackedScene", "res://props/decor/paper_note.tscn")
NOTES = [  # item, the wall point behind its middle, yaw
    ("note_portrait", (3.55, STOREY + 1.5, 0.0), math.pi),                           # 2F, the stairs' head
    ("note_shadow", (15.0, STOREY + 1.35, 1.35), -math.pi / 2),                       # 203, inside its door
    ("note_relay", (10.86, 2 * STOREY + 1.5, -2.72), -math.pi / 2),                    # beside the three buttons
    ("note_fuse", (17.5, 2 * STOREY + 1.5, corridor_face(2, "south", 17.4, 17.6)), math.pi),
    ("note_duct", (16.15, 2 * STOREY + 1.4, -3.3), -math.pi / 2),
    ("note_quiet", (STORE[1], 2 * STOREY + 1.0, -2.6), -math.pi / 2),
    ("note_doll", (15.05, 3 * STOREY + 1.5, corridor_face(3, "north", 14.9, 15.2)), 0.0),
    ("note_power", (5.62, 1.5, SOUTH_FACADE), math.pi),
]
tail.append(f'[node name="Notes" type="Node3D" parent="{INV}"]\n')
for item, (x, y, z), yaw in NOTES:
    tail.append("\n".join([
        f'[node name="{"".join(w.capitalize() for w in item.split("_"))}" parent="{INV}/Notes" instance=ExtResource("{NOTE}")]',
        f"position = Vector3({x:.4f}, {y:.4f}, {z:.4f})", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        f'item = ExtResource("{ext_id("Resource", f"res://story/items/{item}.tres")}")', ""]))

# What the floor sounds like under him (player/footsteps.gd; owner, 23 Dec 2026):
# tiles everywhere but here.
FLOOR_SURFACE = ext_id("Script", "res://props/floor/floor_surface.gd")
_metal = [(a[0], a[1], n, a[2], a[3]) for n, plan in ((2, DUCT_STORE), (1, DUCT_SHAFT)) for a in plan]
FLOOR_SURFACES = [  # name, surface, (x0, x1, y0, y1, z0, z1), everywhere but there
    ("Street", "wet", (-2.0, 27.2, -4.4, 15.0, -6.4, SOUTH_FACADE + T), True),
    ("Flat303Water", "wet", (*BAY_INSIDE[1], 2 * STOREY - 0.1, 2 * STOREY + 0.5, 0.2, SOUTH_FACADE), False),
    ("RepairBay", "wet", (8.55, 13.58, 2 * STOREY - 0.1, 2 * STOREY + 0.5, -5.95, -1.8), False),
    ("Corridor3F", "wet", (13.9, 16.6, 2 * STOREY - 0.1, 2 * STOREY + 0.5, -1.6, 0.0), False),
    *[(f"Duct{i}", "metal", (x0, x1, n * STOREY + DUCT_SILL - 0.05, n * STOREY + DUCT_SILL + DUCT_H, z0, z1), False)
      for i, (x0, x1, n, z0, z1) in enumerate(_metal)],
]
tail.append('[node name="FloorSurfaces" type="Node3D" parent="."]\n')
for name, surface, (x0, x1, y0, y1, z0, z1), outside in FLOOR_SURFACES:
    tail.append("\n".join([
        f'[node name="{name}" type="Node3D" parent="FloorSurfaces"]',
        f"position = Vector3({(x0 + x1) / 2:.4f}, {(y0 + y1) / 2:.4f}, {(z0 + z1) / 2:.4f})",
        f'script = ExtResource("{FLOOR_SURFACE}")', f'surface = &"{surface}"',
        f"size = Vector3({x1 - x0:.4f}, {y1 - y0:.4f}, {z1 - z0:.4f})", *(["outside = true"] if outside else []), ""]))
# Mannequins (owner, 21 Dec 2026: "add some mannequins in the generator room
# and in some of the corridors"): a closed shop's stock stored in the
# basement, standing in the flooded room among the columns, clear of the
# stairs' width from the steps to the plinth (z -3.2..-0.8) and 1.5 m off any
# column. Corridor figures use the wall recesses specified at lining_runs.
# x, z, facing (yaw), head turned (radians). levels/part1/matsubara/mannequin_hunt.gd
MANNEQUIN = ext_id("PackedScene", "res://props/mannequin/mannequin.tscn")
MANNEQUINS = [(25.6, -4.4, -0.6, 0.2), (26.3, 2.4, 2.6, -0.3), (28.9, -6.3, 0.3, 0.0), (29.4, 0.5, -2.2, 0.4),
              (32.6, -4.6, -1.2, -0.2), (33.3, 2.8, 3.0, 0.0), (36.8, -6.4, 0.9, 0.3), (37.4, 0.4, -1.9, -0.4),
              (42.8, 2.4, 2.4, 0.0), (30.6, 3.1, -2.9, 0.2)]
for _x, _z, _, _ in MANNEQUINS:
    assert all(math.hypot(_x - cx, _z - cz) >= 1.5 for cx, cz in GEN_COLUMNS), (_x, _z)
    assert not (24.0 <= _x <= 40.4 and -3.2 - 0.5 < _z < -0.8 + 0.5), (_x, _z)
tail.append(f'[node name="Mannequins" type="Node3D" parent="{INV}"]\n')
for i, (x, z, yaw, turn) in enumerate(MANNEQUINS):
    tail.append("\n".join([f'[node name="Flood{i}" parent="{INV}/Mannequins" instance=ExtResource("{MANNEQUIN}")]',
                            f"position = {v3(x, GEN_FLOOR, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                            f"water_level = {GEN_FLOOR + GEN_WATER:g}", f"head_turn = {turn:g}", f"batch = {i % 4}", ""]))
tail.append(f'[node name="CorridorMannequins" type="Node3D" parent="{INV}"]\n')
for n, x, z, yaw, turn in CORRIDOR_MANNEQUINS:
    tail.append("\n".join([f'[node name="Corridor{n}" parent="{INV}/CorridorMannequins" instance=ExtResource("{MANNEQUIN}")]',
                            f"position = {v3(x, n * STOREY, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
                            f"head_turn = {turn:g}", "watching = true", f"batch = {n}", ""]))
relay = ext_id("Script", "res://props/lights/relay_bank.gd")
tail.append("\n".join([
    f'[node name="RelayBank" type="StaticBody3D" parent="{INV}"]',
    "position = Vector3(10.828, 7.45, -3.35)", f"rotation = Vector3(0, {-SIDEWAYS:.7f}, 0)",
    f'script = ExtResource("{relay}")', ""]))
# S1 (M2): the gate's intercom on the compound wall's street face, left of
# the opening (x 3..4), its call light dark; the bicycles parked nose to the
# wall's yard face west of the gate (自転車置場), the one nearest the gate
# knocked over toward it.
tail.append("\n".join([
    f'[node name="Intercom" type="StaticBody3D" parent="{INV}"]', f"position = {v3(2.6, 1.3, 14.2)}",
    f'script = ExtResource("{ext_id("Script", "res://props/intercom/intercom.gd")}")',
    f'buzz_sound = ExtResource("{ext_id("AudioStream", "res://assets/audio/sfx/intercom_buzz.wav")}")', "",
    f'[node name="Bicycles" type="Node3D" parent="{INV}"]', ""]))
BICYCLE = ext_id("PackedScene", "res://props/bicycle/bicycle.tscn")
BIKE_FROM_WALL = 14.0 - WALL_GAP - 0.8815       # its mudguard 2 cm off the wall (tests/specs/props_kit.json)
for i, bx in enumerate((0.25, 0.9, 1.55)):
    tail.append("\n".join([f'[node name="Bicycle{i}" parent="{INV}/Bicycles" instance=ExtResource("{BICYCLE}")]',
                            f"position = {v3(bx, 0.0, BIKE_FROM_WALL)}", f"rotation = Vector3(0, {-math.pi / 2:.6f}, 0)", ""]))
# S9: the entrance's auto-lock doors (a greybox stand-in until M5): shut and
# locked from the power cut until the generator runs.
tail.append("\n".join([
    f'[node name="EntranceDoors" type="Node3D" parent="{INV}"]',
    f"position = {v3(4.0, 0.0, SOUTH_FACADE + T / 2)}",
    f'script = ExtResource("{ext_id("Script", "res://props/door/auto_lock_door.gd")}")',
    "width = 2.0", "height = 2.4", ""]))

# Where its beats fire (StoryTrigger: they set the flags the scripts listen for).
# S1: just inside the compound gate.
trigger("GateYard", (3.5, 1.2, 12.9), (3.0, 2.4, 1.0), ['set_flags = Array[StringName]([&"gate_entered"])'])
# S1 -> S2: once he crosses inside, the optional camcorder goes away.
trigger("EnterLobby", (4.0, 1.2, 7.1), (2.4, 2.4, 1.0), ['set_flags = Array[StringName]([&"lobby_entered"])'])
# S2: the lift is called in code now (WayIn: walking back from the knocks at
# the ground floor's far end; owner, 21 Dec 2026), not from the landing.
# S3-S8: just inside each door on the chain (doors hinge at x 13 / 19 / 25).
for name, (x, storey), flag in (("Enter103", (13.5, 1), "entered_103"), ("Enter303", (13.5, 3), "entered_303"),
                                ("Enter305", (19.5, 3), "entered_305"), ("Enter307", (25.5, 3), "entered_307")):
    trigger(name, (x, storey * STOREY + 1.2, 1.0), (1.2, 2.4, 1.0), [f'set_flags = Array[StringName]([&"{flag}"])'])
# S4: 203's kitchen, by its opened riser.
trigger("Riser203", (10.4, 2 * STOREY + 1.2, 1.4), (2.2, 2.4, 2.2), ['set_flags = Array[StringName]([&"at_riser_203"])'])
# S5: no trigger: Maya is already at the stairs (FlatsChain._maya_peeks).
trigger("BasementHall", (12.0, -STOREY + 1.2, -2.0), (14.0, 2.4, 8.0), [
    'set_flags = Array[StringName]([&"in_basement_hall"])'])
trigger("GeneratorRoom", ((GEN_X0 + GEN_X1) / 2, GEN_FLOOR + 1.2, (GEN_Z0 + GEN_Z1) / 2),
        (GEN_X1 - GEN_X0 - 0.2, 2.4, GEN_Z1 - GEN_Z0 - 0.2), [
    'set_flags = Array[StringName]([&"in_generator_room"])'])

# Where its figures stand (yaw: the way the mark faces, -Z forward).
INV_MARKS = {
    # S0: behind 307's street window (its bedroom), facing the street.
    "WindowFigure": ((25.5, 3 * STOREY, 7.8), math.pi),
    # S1: from the bicycles by the compound wall to the lobby's doorway.
    "YardFrom": ((1.9, 0.0, 11.9), 0.0),                 # just clear of the bicycles' back wheels
    "YardTo": ((4.0, 0.0, 8.9), 0.0),
    # S2: the knocks, behind the ground floor's far north door (G-8), and
    # where he stands to find it.
    "KnocksG8": ((24.5, 1.3, -2.1), 0.0),
    # S2: a resident's place, waiting at the ground floor's lift gate.
    "LiftWait": ((0.55, 0.0, SHAFT_Z), math.pi / 2),
    # S3: 103: its bedroom's closet; over its kitchen, where the water drips.
    "Closet103": ((9.6, STOREY, 7.2), 0.0),
    "Drip103": ((10.85, STOREY, 1.5), 0.0),             # clear of the kitchen's tube, on his way in
    # S4: 203: the opened riser in the kitchen; the shape in the bedroom,
    # behind its frosted door (0.7 m back from the glass, facing it), and
    # where its charge stops: in the front room, 1.2 m short of his way from
    # the kitchen doorway to the front door.
    "Riser203": ((10.3, 2 * STOREY, 0.45), 0.0),
    "Shape203": ((11.0, 2 * STOREY, 5.9), -math.pi / 2),
    "Charge203": ((13.3, 2 * STOREY, 3.9), 0.0),
    # S5: the end of the wall between the flights, on the half-landing over
    # 3F (its west edge): she looks round it down flight A at him.
    "MayaPeek": ((LANE_A[1], 2 * STOREY + 1.6, MID_Z0), 0.0),
    # S6: 303's doorway (inside), the footprints from its door to 305's.
    "Doorway303": ((13.5, 3 * STOREY, 0.55), math.pi),
    "Prints303": ((13.5, 3 * STOREY, 0.6), 0.0),
    # The ring's empty eighth place (dress_303: a circle of 1.4 m round
    # (12.1, 6.2), the place at 315 degrees, toward the door), facing its middle.
    "EighthPlace303": ((13.09, 3 * STOREY, 5.21), 3 * math.pi / 4),
    "PrintsCorridor303": ((13.6, 3 * STOREY, -0.75), 0.0),
    "PrintsCorridor305": ((19.4, 3 * STOREY, -0.75), 0.0),
    "Prints305": ((19.5, 3 * STOREY, 0.9), 0.0),
    # S7: where the Occupant comes onto the 3rd floor, where it searches, where
    # it went before the re-plan (it goes back down the stairs now: 18 Dec
    # 2026); where he is put back if it catches him (in 305's bedroom, by
    # the almirah, facing it).
    "StairHead3": ((6.35, 3 * STOREY, -0.8), -math.pi / 2),
    "Search305": ((19.5, 3 * STOREY, -0.8), -math.pi / 2),
    "Withdraw307": ((25.5, 3 * STOREY, -0.35), -math.pi / 2),      # into 307's doorway
    "Checkpoint305": ((16.9, 3 * STOREY, 5.6), math.pi / 2),
    # S8: 307: the figure at its bedroom window; Maya between him and it; the
    # genkan the Occupant comes through.
    "Genkan307": ((25.5, F307_FLOOR, 0.6), math.pi),
    "Aside307": ((24.0, F307_FLOOR, 3.4), 0.0),          # off his way from the TV to the door
    # S10: the hunt's start (the hall's stairs end, between him and the way
    # out), the restart (by the crate, deeper in: the checkpoint at the
    # basement door is M3's, with a start for the Occupant away from it), Maya
    # at the turn to the safe almirah.
    "OccupantFar": ((5.2, -STOREY, -0.8), -math.pi / 2),
    "Checkpoint": ((12.0, -STOREY, -0.6), math.pi / 2),
    # The flooded room's restart (the mannequins: owner, 21 Dec 2026): on the
    # landing behind its door, dry, facing down the steps into the water.
    "FloodCheckpoint": ((22.0, -STOREY, -2.0), -math.pi / 2),
    "MayaJunction": ((13.8, -STOREY, 0.1), math.pi),
    # S11: out of the entrance he is on the 3rd floor's corridor; the tall
    # figure at its far end; through any door, 307's genkan; the register on
    # 307's floor by the TV.
    "ThirdFloorArrive": ((5.0, 3 * STOREY, -0.8), -math.pi / 2),
    "CorridorEnd3": ((26.4, 3 * STOREY, -0.8), math.pi / 2),
    "Genkan307Arrive": ((25.5, F307_FLOOR, 1.2), math.pi),
    "Register307": ((22.6, F307_FLOOR, 2.1), 0.3),
}
tail.append(f'[node name="Marks" type="Node3D" parent="{INV}"]\n')
for name, ((x, y, z), yaw) in INV_MARKS.items():
    tail.append("\n".join([f'[node name="{name}" type="Marker3D" parent="{INV}/Marks"]', f"position = {v3(x, y, z)}",
                           f"rotation = Vector3(0, {yaw:.6f}, 0)", ""]))


# Dialogue sub-resources.
for key, (text, speaker, duration, delay) in LINES.items():
    esc = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
    subs.append("\n".join([f'[sub_resource type="Resource" id="Line_{key}"]', f'script = ExtResource("{LINE}")',
                           f'speaker = "{esc(speaker)}"', f'text = "{esc(text)}"',
                           f"duration = {duration:g}", f"delay_before = {delay:g}", ""]))

out = ["[gd_scene format=3]", ""]
for path, (kind, i) in ext.items():
    out.append(f'[ext_resource type="{kind}" path="{path}" id="{i}"]')
out.append("")
out += subs
# Sub-scene: the player, environment and chapter director live in the Part I
# root (levels/part1/part1.tscn), which instances this and the street.
out += ['[node name="Building" type="Node3D"]', ""]
out += nodes
out += tail
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")
print(f"wrote {OUT.relative_to(ROOT)}: {sum(1 for n_ in nodes if 'CSGBox3D' in n_)} boxes, "
      f"{len(ramps)} ramps, {len(doors)} doors, {len(light_specs)} lamps "
      f"({sum(spec[5] in LIT for spec in light_specs)} that work), "
      f"{len(clutter)} clutter pieces, {len(frames)} framed photos, "
      f"{sum('padlocked = true' in t for t in tail)} padlocked doors, {len(OPTIONAL_FLATS)} optional flat(s): "
      + ", ".join(f"{number} ({len(d.pieces)} pieces standing, {len(d.hung) + len(d.pictures)} on the walls, "
                  f"{len(d.fans) + len(d.tubes)} on the ceiling)" for number, d in DRESSINGS.items()))
