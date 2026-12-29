"""Scene 0 street greybox: levels/street/street_greybox.tscn

    python tools/greybox/gen_street.py

Plan: docs/scene0_street_plan.md. WARNING: regenerating overwrites editor
edits to the scene; change the layout here.

Godot axes: +X east, +Z south. Maya's building, yard, compound wall and gate
(x 3..4, z 14..14.2) are NOT part of this scene and are not touched.

A piece of a real neighbourhood, not a sealed box (revised 1 Dec 2026 after
playtest: "no city would be built with every road blocked"). Two parallel
roads joined by two lanes; both roads carry on out of sight both ways:

  main road   z 16.2..23.2 (y -0.15), pavements z 14.2..16.2 / 23.2..25.2 (y 0)
  back road   z 59.2..63.2 (y -0.15), pavements z 58.2..59.2 / 63.2..64.2 (y 0)
  west lane   x -24..-18 (road -23..-19)  } main road <-> back road
  east lane   x   8..14  (road   9..13)   }

  The playable stretch x -42..62 ends where real streets end at night:
    west x -42  the colony's boundary: its night gates are shut on both roads
    east x  62  a pipeline trench dug across both roads, behind barricades
  Facades on every frontage; the blocks between the roads are closed on all
  sides. Beyond the gates and barricades the roads, pavements, houses and
  streetlights continue to T-junctions (`Distant`, drawn only, no collision:
  the player can't get there).

Rules applied (greybox-level skill): one root CSG solid for everything the
player can touch (no z-fight); the ground is the Blender street kit, whose
kerbs are exact visible kerbs + invisible wedge ramps (collision_proxy)
because the controller does not step up ledges; no pole between a light and a facade the player looks at; boundaries are
visible geometry only, and gaps in the gates/barricades are far narrower than
the 0.6 m player.
"""
import math
import pathlib
import re
import sys
import zlib
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "levels" / "street" / "street_greybox.tscn"

ROAD_Y, PAVE_Y = -0.15, 0.0
BASE = -0.35                                 # underside of road/pavement slabs
XW, XE = -42.0, 62.0                         # playable stretch: colony gates / barricades
FAR_W, FAR_E = -112.0, 132.0                 # distant T-junctions (crossing roads 8 m wide)
MAIN = (14.2, 16.2, 23.2, 25.2)              # main road: north facade line, road, road, south facade line
BACK = (58.2, 59.2, 63.2, 64.2)              # back road
WL = (-24.0, -23.0, -19.0, -18.0)            # west lane: facade/pavement, road, road/pavement, facade
EL = (8.0, 9.0, 13.0, 14.0)                  # east lane
LANES = ((WL[1], WL[2]), (EL[1], EL[2]))     # lane road x ranges (gaps in the pavements)
STOREY = 3.0
WIN_W, WIN_H, SILL = 1.2, 1.2, 0.9
BAY_W = 3.0
SPAWN = (-5.0, ROAD_Y, 61.2)                 # mid back road, facing west (the stroll starts here)
SPAWN_YAW = 1.5708

ext, subs, nodes = {}, [], []
_names = {}
stats = {"boxes": 0, "windows": 0, "lit": 0, "corners": 0, "bands": 0}


def ext_id(kind, path):
    if path not in ext:
        # Slot 2 belonged to the retired greybox road. Keep other IDs stable.
        number = len(ext) + (2 if ext else 1)
        ext[path] = (kind, f"{number}_{pathlib.Path(path).stem}")
    return ext[path][1]


def v3(x, y, z):
    return f"Vector3({x:.7g}, {y:.7g}, {z:.7g})"   # 7 digits: mm-exact at 100+ m


def node(name, type_, parent, props=(), extra=""):
    head = f'[node name="{name}" type="{type_}" parent="{parent}"{extra}]'
    nodes.append("\n".join([head, *props, ""]))


def uniq(parent, base):
    key = (parent, base)
    _names[key] = _names.get(key, 0) + 1
    return base if _names[key] == 1 else f"{base}{_names[key]}"


def quoted_list(items):
    return ", ".join(f'"{i}"' for i in items)


MAT = {k: ext_id("Material", f"res://assets/materials/greybox_{k}.tres")
       for k in ("floor", "prop", "glass", "window_lit")}
# Compound walls and gate pillars: monsoon-weathered plaster (rain streaks
# from the coping, damp and moss at the foot; tools/textures/fetch_polyhaven.py).
MAT["wall"] = ext_id("Material", "res://assets/materials/kit/compound_wall.tres")
MAT["drain"] = ext_id("Material", "res://assets/materials/kit/iron_painted_rusty.tres")
MAT["collar"] = ext_id("Material", "res://assets/materials/kit/metal_paint_worn.tres")
# The street kit's own (world-triplanar) materials, so the drawn-only ground
# beyond the gates/barricades matches the kit tiles seamlessly.
MAT.update({k: ext_id("Material", f"res://assets/materials/kit/{f}.tres")
            for k, f in (("asphalt", "road_asphalt"), ("pavers", "pavement_pavers"))})
KIT_DIR = "res://assets/models/street"
FACADE_DIR = "res://assets/models/facade"
# Wall finish, one per building (facade kit Facade_<Finish>_*, material
# plaster_ext_<finish>): pastel paint on four different plasters, yellow lime
# plaster, raw cement, exposed brick. Handed out in a fixed rotation in the
# order buildings are generated (roughly along each frontage), so next-door
# neighbours never share a finish.
COLOURS = ("Cream", "Pink", "Blue", "Mint", "Ochre", "Cement", "Brick")
FINISH_ROTATION = ("Pink", "Brick", "Cream", "Cement", "Blue", "Ochre", "Mint")
MAT.update({f"plaster_{c.lower()}": ext_id("Material", f"res://assets/materials/kit/plaster_ext_{c.lower()}.tres")
            for c in COLOURS})
_finishes = {}


def colour_of(name: str) -> str:
    if name not in _finishes:
        _finishes[name] = FINISH_ROTATION[len(_finishes) % len(FINISH_ROTATION)]
    return _finishes[name]


def ht(storeys: int, parapet: float = 0.9) -> float:
    """Building height: whole storeys plus the parapet band above the top floor."""
    return storeys * STOREY + parapet


def stair_head(m, name, x0, x1, z0, z1, height, mat, tank_x=None):
    """The roof-top stair room (mumty) most Indian flat roofs have, on some
    buildings: breaks up the skyline. At one end of the roof, 1 m in from the
    edge, clear of the water tank (>= 1.5 m from its centre)."""
    if zlib.crc32(f"{name}mumty".encode()) % 3 == 0 or min(x1 - x0, z1 - z0) < 6.0:
        return
    w, d = 3.2, 3.0
    ends = [x0 + 1.0, x1 - 1.0 - w]
    if zlib.crc32(f"{name}mx".encode()) % 2:
        ends.reverse()
    for cx in ends:
        if tank_x is None or tank_x < cx - 1.5 or tank_x > cx + w + 1.5:
            cz = (z0 + z1) / 2 - d / 2
            box(m, "StairHead", cx, cx + w, height - 0.01, height + 2.6, cz, cz + d, mat)
            return


def box(parent, name, x0, x1, y0, y1, z0, z1, mat="wall", subtract=False):
    xa, xb = sorted((x0, x1)); ya, yb = sorted((y0, y1)); za, zb = sorted((z0, z1))
    if min(xb - xa, yb - ya, zb - za) < 1e-4:
        return
    props = [f"position = {v3((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2)}",
             f"size = {v3(xb - xa, yb - ya, zb - za)}"]
    props.append("operation = 2" if subtract else f'material = ExtResource("{MAT[mat]}")')
    node(uniq(parent, name), "CSGBox3D", parent, props)
    stats["boxes"] += 1


def pipe(parent, name, x, y, z, radius, length):
    """Cylinder lying along Z."""
    node(uniq(parent, name), "CSGCylinder3D", parent, [
        f"transform = Transform3D(1, 0, 0, 0, 0, 1, 0, -1, 0, {x:.7g}, {y:.7g}, {z:.7g})",
        f"radius = {radius:g}", f"height = {length:g}", "sides = 12", f'material = ExtResource("{MAT["prop"]}")'])


def combiner(name, parent):
    node(name, "CSGCombiner3D", parent)
    return f"{parent}/{name}"


def split(x0, x1, gaps):
    """[x0, x1] minus the gap ranges, as (a, b) pieces."""
    edges = [x0] + [v for gap in gaps for v in gap] + [x1]
    return list(zip(edges[0::2], edges[1::2]))


# --- Roots -----------------------------------------------------------------------
node("Geometry", "Node3D", ".")
node("StreetSolid", "CSGCombiner3D", "Geometry", ["use_collision = true"])
SOLID = "Geometry/StreetSolid"
# Out of reach behind the gates / barricades: drawn, never touched, so no
# collision (saves the physics bake). Meets StreetSolid only edge to edge.
node("Distant", "CSGCombiner3D", "Geometry", ["use_collision = false"], ' groups=["no_collision"]')
DISTANT = "Geometry/Distant"


# --- Ground ----------------------------------------------------------------------------
def road_ground(parent, name, road, x0, x1):
    """Drawn-only carriageway + both pavements between x0 and x1 (beyond the
    gates/barricades), in the street kit's materials."""
    box(parent, f"{name}Road", x0, x1, BASE, ROAD_Y, road[1], road[2], "asphalt")
    box(parent, f"{name}PavementNorth", x0, x1, BASE, PAVE_Y, road[0], road[1], "pavers")
    box(parent, f"{name}PavementSouth", x0, x1, BASE, PAVE_Y, road[2], road[3], "pavers")


# --- Ground: the Blender street kit ----------------------------------------------
# assets/models/street/*.glb (tools/blender/build_street_kit.py) laid on the
# greybox lines. A piece's pivot is its front-left corner at the pavement
# datum; it extends +X along and -Z behind; a pavement's kerb is its front
# edge, with an invisible ramp proxy 0.3 m out over the road.
FRONT_YAW = {"+z": 0.0, "+x": math.pi / 2, "-z": math.pi, "-x": -math.pi / 2}
# Corner pieces have kerbs on the front and the local -X side.
CORNER_YAW = {frozenset(("+z", "-x")): 0.0, frozenset(("+x", "+z")): math.pi / 2,
              frozenset(("-z", "+x")): math.pi, frozenset(("-x", "-z")): -math.pi / 2}
kit_nodes = []          # (node name, piece, (x, z), yaw)
kit_counts = Counter()


def place(prefix, piece, x0, x1, z0, z1, yaw):
    """Puts `piece` (local footprint x 0..L, z -D..0) turned by `yaw` so it
    covers exactly the world rectangle x0..x1, z0..z1."""
    length, depth = map(int, re.search(r"(\d+)x(\d+)m", piece).groups())
    c, s_ = math.cos(yaw), math.sin(yaw)
    corners = [(x * c + z * s_, -x * s_ + z * c) for x, z in ((0, 0), (length, 0), (0, -depth), (length, -depth))]
    lo_x, lo_z = min(q[0] for q in corners), min(q[1] for q in corners)
    hi_x, hi_z = max(q[0] for q in corners), max(q[1] for q in corners)
    assert abs((hi_x - lo_x) - (x1 - x0)) < 1e-6 and abs((hi_z - lo_z) - (z1 - z0)) < 1e-6, (piece, x0, x1, z0, z1)
    kit_counts[piece] += 1
    kit_nodes.append((f"{prefix}{len(kit_nodes):03d}", piece, (x0 - lo_x, z0 - lo_z), yaw))


def pavement_tile(prefix, x0, x1, z0, z1, kerbs, drain=False):
    w, d = round(x1 - x0), round(z1 - z0)
    if len(kerbs) == 2:
        place(prefix, f"Pavement_Corner_{w}x{d}m", x0, x1, z0, z1, CORNER_YAW[frozenset(kerbs)])
        return
    (kerb,) = kerbs
    along, depth = (w, d) if kerb in ("+z", "-z") else (d, w)
    drain = drain and along == 2
    place(prefix, f"Pavement_{'Drain_' if drain else ''}{along}x{depth}m", x0, x1, z0, z1, FRONT_YAW[kerb])


def pavement_strip(prefix, axis, a, b, c0, c1, kerb, start_kerb=None, end_kerb=None, drains=()):
    """Footpath from a to b along `axis` ("x" or "z"), c0..c1 across, kerb
    facing `kerb`. start/end_kerb: a second kerb at that end (outer corner at
    a lane mouth). 2 m tiles, a 1 m filler if the length is odd. `drains`:
    along-ranges paved with drain-cover slabs instead of pavers."""
    d = round(c1 - c0)
    tiles, s0, e0 = [], a, b
    if start_kerb:
        tiles.append((s0, s0 + d, start_kerb))
        s0 += d
    tail = None
    if end_kerb:
        tail = (e0 - d, e0, end_kerb)
        e0 -= d
    n = round(e0 - s0)
    for length in [2] * (n // 2) + [1] * (n % 2):
        tiles.append((s0, s0 + length, None))
        s0 += length
    if tail:
        tiles.append(tail)
    for t0, t1, extra in tiles:
        kerbs = [kerb] + ([extra] if extra else [])
        drain = not extra and any(lo <= t0 + 1e-6 and t1 <= hi + 1e-6 for lo, hi in drains)
        rect = (t0, t1, c0, c1) if axis == "x" else (c0, c1, t0, t1)
        pavement_tile(prefix, *rect, kerbs, drain)


# Manholes (tile index): main road x 10..14 (on the route from the east lane),
# back road x -14..-10, east lane z 43.2..47.2.
MANHOLES = {("Main", 13), ("Back", 7), ("EastLane", 5)}
for i, x in enumerate(range(int(XW), int(XE), 4)):
    place("MainRoad", "Road_4x7m" + ("_Manhole" if ("Main", i) in MANHOLES else ""), x, x + 4, MAIN[1], MAIN[2], 0.0)
    place("BackRoad", "Road_4x4m" + ("_Manhole" if ("Back", i) in MANHOLES else ""), x, x + 4, BACK[1], BACK[2], 0.0)
for tag, lane in (("WestLane", WL), ("EastLane", EL)):
    for i in range(round((BACK[1] - MAIN[2]) / 4)):
        z = MAIN[2] + 4 * i
        place(f"{tag}Road", "Road_4x4m" + ("_Manhole" if (tag, i) in MANHOLES else ""), lane[1], lane[2], z, z + 4, 0.0)
LANE_EDGES_W = {WL[2], EL[2]}      # pavement runs that START at a lane road's east edge
LANE_EDGES_E = {WL[1], EL[1]}      # ... that END at a lane road's west edge
# Drain-cover slabs along Maya's compound (by her gate) and part of the back road.
pavement_strip("MainNorth", "x", XW, XE, MAIN[0], MAIN[1], "+z", drains=[(-6.0, 34.0)])
pavement_strip("BackSouth", "x", XW, XE, BACK[2], BACK[3], "-z", drains=[(-30.0, -6.0)])
for a, b in split(XW, XE, LANES):
    corners = ("-x" if a in LANE_EDGES_W else None, "+x" if b in LANE_EDGES_E else None)
    pavement_strip("MainSouth", "x", a, b, MAIN[2], MAIN[3], "-z", *corners)
    pavement_strip("BackNorth", "x", a, b, BACK[0], BACK[1], "+z", *corners)
for tag, lane in (("WestLane", WL), ("EastLane", EL)):
    pavement_strip(f"{tag}W", "z", MAIN[3], BACK[0], lane[0], lane[1], "+x")
    pavement_strip(f"{tag}E", "z", MAIN[3], BACK[0], lane[2], lane[3], "-x")


# --- Facade masses with windows ----------------------------------------------------
def lit(*key) -> bool:
    # A fifth of the windows lit at this hour (it was a third until 4 Dec 2026:
    # fewer, so the neighbourhood reads asleep and the street emptier; the
    # same hash, so every window still lit was lit before). [PROPOSED.]
    return zlib.crc32(repr(key).encode()) % 100 < 20


MAP_BLOCKS = []      # (x0, x1, z0, z1) of every block, for the phone's map (colony_map.tres)
BLOCKS = []          # every block (both kinds), for soften_blocks(): its neighbours


def facade_mass(root, name, x0, x1, z0, z1, height, faces, shop_face=None, recess=True):
    """A building block. `faces`: which sides face a street ("n", "s", "e", "w")
    and get windows. `shop_face`: ground floor gets closed rolling shutters.
    recess=False (distant blocks): panes stand 3 cm proud instead of being cut
    in - cheaper, and nobody gets close enough to tell."""
    MAP_BLOCKS.append((x0, x1, z0, z1))
    m = combiner(name, f"{root}/Blocks")
    box(m, "Mass", x0, x1, 0.0, height, z0, z1, f"plaster_{colour_of(name).lower()}")
    BLOCKS.append({"name": name, "m": None, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "h": height, "faces": faces})
    storeys = int(height // STOREY)
    for face in faces:
        horizontal = face in ("n", "s")
        a0, a1 = (x0, x1) if horizontal else (z0, z1)
        plane = {"n": z0, "s": z1, "w": x0, "e": x1}[face]
        inward = {"n": 1, "s": -1, "w": 1, "e": -1}[face]
        bays = int((a1 - a0) // 3.0)
        offset = a0 + ((a1 - a0) - bays * 3.0) / 2
        for s in range(storeys):
            for b in range(bays):
                c = offset + 1.5 + 3.0 * b
                if s == 0 and face == shop_face:
                    if b % 2 == 0:  # shutters on alternate bays
                        _opening(m, horizontal, plane, inward, c - 1.3, c + 1.3, 0.0, 2.7, 0.25, "prop", recess)
                    continue
                if s == 0 and b % 3 == 1:
                    continue  # blank bays at street level (doors/gates come with the kit)
                y = s * STOREY + SILL
                mat = "window_lit" if lit(name, face, s, b) else "glass"
                _opening(m, horizontal, plane, inward, c - WIN_W / 2, c + WIN_W / 2, y, y + WIN_H, 0.15, mat, recess)
                stats["windows"] += 1
                stats["lit"] += mat == "window_lit"


def _opening(m, horizontal, plane, inward, a0, a1, y0, y1, depth, pane_mat, recess):
    """Recess cut into the facade with a pane at its back, or (recess=False) a
    pane standing 3 cm proud of the wall."""
    if recess:
        p1 = plane + inward * depth
        cut, pane = (plane - inward * 0.01, p1), (p1, p1 + inward * 0.04)
    else:
        cut, pane = None, (plane - inward * 0.03, plane + inward * 0.01)
    if horizontal:
        if cut:
            box(m, "Recess", a0, a1, y0, y1, *cut, subtract=True)
        box(m, "Pane", a0, a1, y0, y1, *pane, pane_mat)
    else:
        if cut:
            box(m, "Recess", *cut, y0, y1, a0, a1, subtract=True)
        box(m, "Pane", *pane, y0, y1, a0, a1, pane_mat)


# --- Facades: the Blender facade kit ----------------------------------------------
# Each building is a solid block (exact collision, plaster colour) with a slot
# 0.3 m deep cut into each street face where the bays go; facade kit bays
# (assets/models/facade, 3 x 3 m) fill the slots exactly. Bays stop 0.3 m
# short of each corner so bays on two faces of a block never overlap.
SLOT = 0.3
FACE_YAW = {"s": 0.0, "e": math.pi / 2, "n": math.pi, "w": -math.pi / 2}   # turns the bay's front outward
facade_nodes = []          # (node name, piece, (x, y, z), yaw)
facade_counts = Counter()
# Joints between bays, per facade plane: ("x" or "z", plane coordinate) -> along
# positions. Poles against a facade stand on a joint: every projection
# (sunshade, hood, balcony, signboard) keeps >= 0.2 m clear of a bay's edge.
bay_joints = {}
street_props = []          # (node name, props-kit piece, (x, y, z), yaw)
# One name per shop, never two alike (owner, 3 Dec 2026: "some of the shop
# names are identical which should not be the case"). Ordinary neighbourhood
# shops: no real chains or brands, nothing that pins down a region or city
# (still undecided), and no character's name. street_test checks they differ.
# Matsubara Heights (the Japanese conversion, approved 13 Dec 2026): ordinary
# family shops of a commuter town, in Japanese (story/text/text_table.json,
# sign.shop.*). The Indian names below are retired.
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import text_table as tt  # noqa: E402

RETIRED_SHOP_NAMES = ["SHARMA GENERAL STORE", "NEW STAR TAILORS", "MOBILE REPAIRING CENTRE", "GUPTA MEDICAL", "LAXMI SWEETS",
              "XEROX & PRINTING", "BALAJI HARDWARE", "FRESH DAIRY", "OM ELECTRICALS", "DEEPAK FOOTWEAR",
              "ROYAL HAIR CUTTING", "KRISHNA KIRANA", "GANESH TEA STALL", "SAI PHOTO STUDIO", "ANAND CLOTH HOUSE",
              "SHREE RAM PROVISIONS", "JYOTI BEAUTY PARLOUR", "RAJU CYCLE REPAIR", "VISHAL PAINTS", "KUMAR BOOK DEPOT",
              "HARI OM PLUMBING", "SURYA OPTICALS", "NEW INDIA BAKERY", "MOHAN WATCH CO.", "SINGH STEEL & UTENSILS",
              "CITY DRY CLEANERS", "NEELAM FANCY STORE", "SAGAR STATIONERY", "PRIYA GIFT CENTRE", "MANGAL JEWELLERS",
              "ASHOKA FURNITURE", "BHARAT AUTO PARTS"]
SHOP_NAMES = [tt.ja(k) for k in tt.keys("sign.shop.")]
assert len(set(SHOP_NAMES)) == len(SHOP_NAMES), "two shops share a name"
shop_signs = []            # (name, text, (x, y, z), yaw)


def snap_to_joint(axis, plane, along):
    joints = bay_joints[(axis, round(plane, 3))]
    return min(joints, key=lambda j: abs(j - along))


def bay_kind(name, face, storey, bay, shop):
    if storey == 0 and shop:
        return "Shop" if bay % 2 == 0 else "Plain"
    if storey == 0 and bay % 3 == 1:
        return "Door"
    if storey > 0 and zlib.crc32(repr((name, face, storey, bay, "balcony")).encode()) % 5 == 0:
        return "Balcony"
    return "Window_Lit" if lit(name, face, storey, bay) else "Window"


# Window variants [PROPOSED] (owner's playtest, 10 Dec 2026: "All the doors and
# windows are very identical"): about one window bay in six is boarded up, has
# broken glass, an air conditioner in it or closed louvred shutters (the facade
# kit's Window_Boarded / _Broken / _AC / _Shuttered, same 3 x 3 m bay). Only
# unlit windows (every lit window stays lit and where it was); never an AC on
# the ground floor (it stands 30 cm out over the pavement); never the same
# variant in two bays side by side (round a corner or into the next block too)
# or one above the other. Seeded by the bay's name, like lit().
WINDOW_VARIANTS = ("Window_Boarded", "Window_Broken", "Window_AC", "Window_Shuttered")
VARIANT_SHARE = 28                    # percent of the unlit window bays tried (63 of the 379 window bays)
KEEP_WINDOWS = {"WestBlock1_n0_0"}    # tests/street_test.gd walks into this one's grill
variant_bays = []                     # (storey, (x, z) of the bay's middle, kind)


def window_variant(node, storey, centre):
    """The variant for the unlit window bay `node`, or None (it stays a Window)."""
    key = zlib.crc32(repr((node, "variant")).encode())
    if node in KEEP_WINDOWS or key % 100 >= VARIANT_SHARE:
        return None
    taken = set()
    for st, (cx, cz), kind in variant_bays:
        apart = math.hypot(cx - centre[0], cz - centre[1])
        if (st == storey and apart < BAY_W + 1.2) or (abs(st - storey) == 1 and apart < 0.1):
            taken.add(kind)
    choices = [k for k in WINDOW_VARIANTS if k not in taken and (storey > 0 or k != "Window_AC")]
    if not choices:
        return None
    kind = choices[(key // 100) % len(choices)]
    variant_bays.append((storey, centre, kind))
    return kind


def facade_kit_mass(name, x0, x1, z0, z1, height, faces, shop_face=None):
    """A building block on a street frontage, faced with the facade kit."""
    colour = colour_of(name)
    m = combiner(name, f"{SOLID}/Blocks")
    # Leave a service alley inside each lot, never set back the pavement face.
    # A short capped boundary wall closes each alley mouth, not the skyline.
    setback = (0.95, 1.12, 1.45)[zlib.crc32(name.encode()) % 3]
    for face in faces:
        along_x = face in ("n", "s")
        plane = {"n": z0, "s": z1, "w": x0, "e": x1}[face]
        inward = 1 if face in ("n", "w") else -1
        ends = (("w", x0), ("e", x1)) if along_x else (("n", z0), ("s", z1))
        for side, edge in ends:
            if side in faces or (along_x and edge in (XW, XE)):
                continue
            end = edge + (setback + 0.015) * (1 if side in ("w", "n") else -1)
            for part, bottom, top, depth, thick in (("Boundary", -0.02, 1.14, 0.02, 0.16),
                                                     ("BoundaryCap", 1.14, 1.21, -0.005, 0.21)):
                across = (plane + inward * depth, plane + inward * (depth + thick))
                xs, zs = ((edge, end), across) if along_x else (across, (edge, end))
                box(m, part, *xs, bottom, top, *zs, "wall")
            if setback < 1.1:
                continue  # retain 1.76 m clear between stacks
            # Rainwater stacks against the blank returns, inside the low
            # boundary. Stagger the depth on either side of the alley.
            deep = plane + inward * (0.84 + 0.32 * (zlib.crc32((name + side).encode()) % 5))
            near = end + (-0.13 if side in ("w", "n") else 0.13)
            x, z = (near, deep) if along_x else (deep, near)
            top = height - 0.32
            for h, length, r, mat in [(top / 2 - 0.01, top + 0.02, 0.059, "drain"),
                                      (top - 0.14, 0.28, 0.093, "collar"),
                                      (0.36, 0.74, 0.082, "collar")]:
                node(uniq(m, "Downpipe"), "CSGCylinder3D", m, [
                    f"position = {v3(x, h, z)}", f"radius = {r}", f"height = {length}", "sides = 12",
                    f'material = ExtResource("{MAT[mat]}")'])
            lo, hi = sorted((near, end))
            xs, zs = ((lo - 0.04, hi + 0.04), (deep - 0.04, deep + 0.04))
            if not along_x:
                xs, zs = zs, xs
            for level in range(1, int(top), 3):
                box(m, "PipeClip", *xs, level - 0.042, level + 0.042, *zs, "collar")
            box(m, "Hopper", *xs, top - 0.18, top + 0.04, *zs, "drain")
    if "w" not in faces and x0 != XW:
        x0 += setback
    if "e" not in faces and x1 != XE:
        x1 -= setback
    if "n" not in faces:
        z0 += setback
    if "s" not in faces:
        z1 -= setback
    MAP_BLOCKS.append((x0, x1, z0, z1))
    box(m, "Mass", x0, x1, -0.02, height, z0, z1, f"plaster_{colour.lower()}")
    BLOCKS.append({"name": name, "m": m, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "h": height, "faces": faces,
                   "mat": f"plaster_{colour.lower()}"})
    # Shallow two and three storey houses carry tiled gables. Only
    # apartment blocks need a rooftop stair enclosure.
    if height >= 12:
        stair_head(m, name, x0, x1, z0, z1, height, f"plaster_{colour.lower()}")
    storeys = int(height // STOREY)
    for face in faces:
        horizontal = face in ("n", "s")
        a0, a1 = (x0, x1) if horizontal else (z0, z1)
        plane = {"n": z0, "s": z1, "w": x0, "e": x1}[face]
        inward = {"n": 1, "s": -1, "w": 1, "e": -1}[face]
        bays = int((a1 - a0 - 2 * SLOT) // BAY_W + 1e-6)
        if bays < 1 or storeys < 1:
            continue
        start = a0 + ((a1 - a0) - bays * BAY_W) / 2
        end = start + bays * BAY_W
        bay_joints.setdefault(("z" if horizontal else "x", round(plane, 3)), set()).update(
            start + BAY_W * k for k in range(bays + 1))
        slot = (plane - inward * 0.01, plane + inward * SLOT)
        if horizontal:
            box(m, "Slot", start, end, -0.01, storeys * STOREY, *slot, subtract=True)
        else:
            box(m, "Slot", *slot, -0.01, storeys * STOREY, start, end, subtract=True)
        for st in range(storeys):
            for b in range(bays):
                kind = bay_kind(name, face, st, b, face == shop_face)
                lo, hi = start + BAY_W * b, start + BAY_W * (b + 1)
                if kind == "Window":
                    centre = ((lo + hi) / 2, plane) if horizontal else (plane, (lo + hi) / 2)
                    kind = window_variant(f"{name}_{face}{st}_{b}", st, centre) or kind
                piece = f"Facade_{colour}_{kind}"
                # Pivot = the bay's left end (seen from the street) on the facade plane.
                pivot = {"s": (lo, plane), "n": (hi, plane), "e": (plane, hi), "w": (plane, lo)}[face]
                x, z = pivot
                facade_counts[piece] += 1
                if piece.endswith("_Shop"):                                # name on the signboard
                    import math as _m
                    yaw = FACE_YAW[face]
                    # Signboard front: local (1.5, 2.79, +0.06) of the bay (front = +Z after the yaw).
                    lx, lz = 1.5, 0.06
                    wx = pivot[0] + lx * _m.cos(yaw) + lz * _m.sin(yaw)
                    wz = pivot[1] - lx * _m.sin(yaw) + lz * _m.cos(yaw)
                    assert len(shop_signs) < len(SHOP_NAMES), "more shops than shop names"
                    shop_signs.append((f"{name}_{face}{st}_{b}_Sign", SHOP_NAMES[len(shop_signs)],
                                       (wx, st * STOREY + 2.79, wz), yaw))
                stats["windows"] += "Window" in piece
                stats["lit"] += piece.endswith("_Lit")
                facade_nodes.append((f"{name}_{face}{st}_{b}", piece, (x, st * STOREY, z), FACE_YAW[face]))


# --- Softer edges [PROPOSED] ---------------------------------------------------------
# Owner, 4 Dec 2026: "the building edges are too sharp ... they look slightly
# blocky". Each street block, once every block is placed (so a corner or a
# side against a neighbour is known):
#   corners   rounded (CORNER_R) wherever a street face's corner shows: from
#             the top of the plinth (PLINTH: below it the corner stays square,
#             so the cut never opens onto the ground under the pavement), or
#             from the roof of a lower neighbour up
#   coping    the roof slab's edge (COPING_H) stands proud (COPING_OUT) of every
#             side with no neighbour against it: a shadow line under the roofline
#   bands     a floor band (BAND_H, BAND_OUT proud) at every floor level of a
#             street face, the RCC slab edges of an Indian block of flats; it
#             runs on round an open corner
# All above head height except the plinth corners: the pavements keep their
# width. Distant blocks (beyond the gates) are left as they are.
CORNER_R, PLINTH = 0.12, 0.45
COPING_H, COPING_OUT = 0.1, 0.06
BAND_H, BAND_OUT = 0.15, 0.03
EPS = 1e-6


def _touching(a, side):
    """Blocks against side `side` ("n", "s", "w", "e") of block a: (block, along-overlap range)."""
    out = []
    for b in BLOCKS:
        if b is a:
            continue
        if side in ("w", "e"):
            plane_a, plane_b = (a["x0"], b["x1"]) if side == "w" else (a["x1"], b["x0"])
            lo, hi = max(a["z0"], b["z0"]), min(a["z1"], b["z1"])
        else:
            plane_a, plane_b = (a["z0"], b["z1"]) if side == "n" else (a["z1"], b["z0"])
            lo, hi = max(a["x0"], b["x0"]), min(a["x1"], b["x1"])
        if abs(plane_a - plane_b) < EPS and hi - lo > EPS:
            out.append((b, lo, hi))
    return out


def _hidden_up_to(a, side, along):
    """Height up to which side `side` of block a is hidden by a neighbour at `along`."""
    h = 0.0
    for b, lo, hi in _touching(a, side):
        if lo - EPS <= along <= hi + EPS:
            h = max(h, b["h"])
    return h


def soften_blocks():
    for a in BLOCKS:
        m = a["m"]
        if m is None:
            continue
        x0, x1, z0, z1, h = a["x0"], a["x1"], a["z0"], a["z1"], a["h"]
        # Corners: (x, z, step into the block in x, in z, the face along x, the side face).
        exposed = {}
        for cx, cz, sx, sz, fx, fz in ((x0, z0, 1, 1, "n", "w"), (x1, z0, -1, 1, "n", "e"),
                                       (x0, z1, 1, -1, "s", "w"), (x1, z1, -1, -1, "s", "e")):
            start = max(PLINTH, _hidden_up_to(a, fz, cz), _hidden_up_to(a, fx, cx))
            exposed[(cx, cz)] = start
            if fx not in a["faces"] and fz not in a["faces"]:
                continue                                   # a back corner: nobody sees it
            if start > h - 0.3:
                continue
            box(m, "CornerCut", cx, cx + sx * CORNER_R, start, h + 0.01, cz, cz + sz * CORNER_R, subtract=True)
            node(uniq(m, "CornerRound"), "CSGCylinder3D", m, [
                f"position = {v3(cx + sx * CORNER_R, (start + h) / 2, cz + sz * CORNER_R)}",
                f"radius = {CORNER_R:g}", f"height = {h - start:.4f}", "sides = 24", "smooth_faces = true",
                f'material = ExtResource("{MAT[a["mat"]]}")'])
            stats["corners"] += 1
        # Coping: proud of every side nobody stands against.
        out = {side: (0.0 if _touching(a, side) else COPING_OUT) for side in ("n", "s", "w", "e")}
        box(m, "Coping", x0 - out["w"], x1 + out["e"], h - COPING_H, h, z0 - out["n"], z1 + out["s"], a["mat"])
        # Floor bands on the street faces.
        for face in a["faces"]:
            for k in range(1, int(h // STOREY) + 1):
                y = k * STOREY
                if y + BAND_H / 2 > h - COPING_H:
                    break
                if face in ("n", "s"):
                    zc = z0 if face == "n" else z1
                    inward = 1 if face == "n" else -1
                    lo = x0 - (BAND_OUT if exposed[(x0, zc)] < y - BAND_H / 2 else 0.0)
                    hi = x1 + (BAND_OUT if exposed[(x1, zc)] < y - BAND_H / 2 else 0.0)
                    box(m, "Band", lo, hi, y - BAND_H / 2, y + BAND_H / 2, zc - inward * BAND_OUT, zc + inward * 0.005,
                        a["mat"])
                else:
                    xc = x0 if face == "w" else x1
                    inward = 1 if face == "w" else -1
                    lo = z0 - (BAND_OUT if exposed[(xc, z0)] < y - BAND_H / 2 else 0.0)
                    hi = z1 + (BAND_OUT if exposed[(xc, z1)] < y - BAND_H / 2 else 0.0)
                    box(m, "Band", xc - inward * BAND_OUT, xc + inward * 0.005, y - BAND_H / 2, y + BAND_H / 2, lo, hi,
                        a["mat"])
                stats["bands"] += 1


# A continuous surface under each city block, not just an apron at the mouth
# of each alley. Leave the roads, the side yard and the generator roof to
# their own solids (gen_building.py: SIDE_YARD and GenRoomCeilingTop).
lots = combiner("Lots", SOLID)
# Recess the paving behind the kerb without covering the bottom of the facade kit.
lot_y = PAVE_Y - 0.006
for a, b in ((XW, WL[0]), (WL[3], EL[0]), (EL[3], XE)):
    box(lots, "Inner", a, b, BASE, lot_y, MAIN[3], BACK[0], "pavers")
box(lots, "South", XW, XE, BASE, lot_y, BACK[3], 82.0, "pavers")
for a, b, front, back in ((XW, -6.2, -36, 14), (-6.2, 35, -36, -16),
                          (-6.2, 21, -16, -6.2), (21, 27.2, -16, -8.2),
                          (-6.2, -2, -6.2, 8.2), (35, XE, -36, -8.2),
                          (45.4, XE, -8.2, 4.2), (35, XE, 4.2, 14)):
    box(lots, "North", a, b, BASE, lot_y, front, back, "pavers")
box(lots, "SouthBoundary", XW, XE, lot_y, 2.1, 79.8, 80)
box(lots, "NorthBoundary", XW, XE, lot_y, 2.1, -35, -34.8)

combiner("Blocks", SOLID)
# West block (x -42..-24): main road, west lane, back road.
# Heights: ground + 1 to ground + 5 (Maya's is ground + 4), parapets 0.3-1.2 m,
# so the skyline steps up and down instead of one even line.
facade_kit_mass("WestBlock0", XW, -33.0, MAIN[3], 36.0, ht(2, 0.6), ["n"], "n")
facade_kit_mass("WestBlock1", -33.0, WL[0], MAIN[3], 36.0, ht(4, 0.28), ["n", "e"])
facade_kit_mass("WestBlock2", XW, WL[0], 36.0, 48.0, ht(3, 0.3), ["e"])
facade_kit_mass("WestBlock3", XW, WL[0], 48.0, BACK[0], ht(4, 1.2), ["e", "s"], "s")
# Inner block (x -18..8), between the lanes: frontage on all four streets.
facade_kit_mass("InnerNorth0", WL[3], -11.0, MAIN[3], 33.0, ht(6, 0.6), ["n", "w"], "n")
facade_kit_mass("InnerNorth1", -11.0, -3.0, MAIN[3], 33.0, ht(2, 1.2), ["n"])
facade_kit_mass("InnerNorth2", -3.0, EL[0], MAIN[3], 33.0, ht(2, 0.36), ["n", "e"], "n")
facade_kit_mass("InnerWest0", WL[3], -10.0, 33.0, 45.0, ht(3), ["w"], "w")
facade_kit_mass("InnerWest1", WL[3], -10.0, 45.0, BACK[0], ht(3, 0.32), ["w", "s"])
facade_kit_mass("InnerSouth", -10.0, 0.0, 46.0, BACK[0], ht(2, 0.6), ["s"], "s")
facade_kit_mass("InnerEast0", 0.0, EL[0], 33.0, 42.0, ht(2, 0.24), ["e"], "e")
facade_kit_mass("InnerEast1", 0.0, EL[0], 42.0, BACK[0], ht(2, 0.34), ["e", "s"])
# East block (x 14..62).
for i, (xa, xb, h, shop) in enumerate([(14, 23, ht(3), True), (23, 31, ht(5, 0.6), False), (31, 40, ht(2, 1.2), True),
                                       (40, 50, ht(6, 0.3), False), (50, XE, ht(4), True)]):
    facade_kit_mass(f"EastBlockNorth{i}", xa, xb, MAIN[3], 33.0, h, ["n"] + (["w"] if xa == 14 else []),
                "n" if shop else None)
facade_kit_mass("EastBlockLane0", EL[3], 22.0, 33.0, 44.0, ht(2, 0.9), ["w"])
facade_kit_mass("EastBlockLane1", EL[3], 22.0, 44.0, BACK[0], ht(3, 0.24), ["w", "s"])
for i, (xa, xb, h, shop) in enumerate([(22, 34, ht(3, 0.6), True), (34, 48, ht(5), False), (48, XE, ht(2, 0.6), True)]):
    facade_kit_mass(f"EastBlockSouth{i}", xa, xb, 33.0, BACK[0], h, ["s"], "s" if shop else None)
# South side of the back road.
BACK_SOUTH_STOREYS = (3, 5, 2, 2, 5, 3, 2, 5, 4)
for i, (xa, xb) in enumerate([(XW, -30), (-30, -18), (-18, -6), (-6, 4), (4, 16), (16, 28), (28, 40),
                              (40, 52), (52, XE)]):
    facade_kit_mass(f"BackSouth{i}", xa, xb, BACK[3], 72.0, ht(BACK_SOUTH_STOREYS[i], (0.9, 0.3, 1.2, 0.6)[i % 4]),
                ["n"], "n" if i % 2 else None)
# North side of the main road: neighbours behind their own compound walls
# (Maya's compound is x -6.2..33.2).
facade_kit_mass("NorthWest0", XW, -24.0, 2.0, 12.0, ht(3, 0.6), ["s"])
facade_kit_mass("NorthWest1", -24.0, -8.0, 2.0, 12.0, ht(3, 0.24), ["s"])
facade_kit_mass("NorthEast0", 35.0, 48.0, 2.0, 12.0, ht(4, 1.2), ["s"])
facade_kit_mass("NorthEast1", 48.0, XE, 2.0, 12.0, ht(2, 0.6), ["s"])
# Behind Maya's compound, east and north of her building (owner's playtest
# list, 7 Dec 2026, point 6: the corridors' end windows looked out on the
# void): the neighbours' block across her side yard, and the one behind it.
# Only ever seen from those windows (gen_building.py, SIDE_YARD).
facade_kit_mass("EastNeighbour", 35.0, 50.0, -18.0, 2.0, ht(5, 0.6), ["w"])
facade_kit_mass("NorthNeighbour", 18.0, 50.0, -34.0, -19.0, ht(4, 1.2), ["s"])           # a 1 m gap between the two

# --- Compound walls of the neighbours (continue the line of Maya's wall) ------------
w = combiner("Walls", SOLID)
box(w, "NeighbourWallWest", XW - 0.4, -6.2, 0.0, 2.0, 14.0, MAIN[0])
box(w, "NeighbourWallEast", 33.2, XE + 0.4, 0.0, 2.0, 14.0, MAIN[0])
# Maya's yard (building scene: x -6..33, z 8.4..14.2) has side strips beside
# the building with nothing beyond them (playtest: "an empty space just after
# entering"). Close each with a wall from the compound wall to the building's
# side face (measured: x -0.2 and 27.2), on the line of its street facade.
MAYA_FACADE = (8.2, 8.4)
box(w, "MayaYardWallWest", -6.2, -0.2, 0.0, 2.0, *MAYA_FACADE)
box(w, "MayaYardWallEast", 27.2, 33.2, 0.0, 2.0, *MAYA_FACADE)
# Name board on the street face of Maya's compound wall, right of the gate
# (owner, 1 Dec 2026: "Shanti Niwas Apartments", matching Puja's location pin).
NAME_BOARD = (4.5, 7.5, 1.05, 1.75, MAIN[0], MAIN[0] + 0.04)
box(w, "NameBoardShantiNiwas", *NAME_BOARD, "prop")

# --- West: the colony's night gates ---------------------------------------------------
# Pillars at the pavement edges (and mid-road on the wide main road), leaves of
# vertical bars: 3 cm bars, 12 cm gaps - you see the road carry on, you can't
# get through. Bars stand 0.2 m clear of the road: far too low to pass under.
GATE_X0, GATE_X1 = XW - 0.06, XW                 # plane of the bars


def colony_gate(parent, name, road, pillar_zs):
    gt = combiner(name, parent)
    for za, zb in pillar_zs:
        on_road = road[1] < za < road[2]
        box(gt, "Pillar", XW - 0.4, XW + 0.1, ROAD_Y if on_road else PAVE_Y, 2.8, za, zb)
    for (_, za), (zb, _) in zip(pillar_zs, pillar_zs[1:]):
        for y0, y1 in ((0.05, 0.11), (1.15, 1.21), (2.25, 2.31)):
            box(gt, "Rail", GATE_X0, GATE_X1, y0, y1, za, zb, "prop")
        z = za + 0.09
        while z < zb - 0.05:
            box(gt, "Bar", GATE_X0, GATE_X1, 0.05, 2.45, z - 0.015, z + 0.015, "prop")
            z += 0.15
    return gt


gate_main = colony_gate(SOLID, "ColonyGateMain", MAIN, [(MAIN[0], MAIN[0] + 0.5), (19.45, 19.95), (MAIN[3] - 0.5, MAIN[3])])
box(gate_main, "SignBoard", GATE_X1, GATE_X1 + 0.03, 1.45, 2.05, 16.0, 18.6)    # on the left leaf, clear of the pillar
gate_back = colony_gate(SOLID, "ColonyGateBack", BACK, [(BACK[0], BACK[0] + 0.5), (BACK[3] - 0.5, BACK[3])])
box(gate_back, "SignBoard", GATE_X1, GATE_X1 + 0.03, 1.45, 2.05, 60.0, 62.4)

# --- East: the pipeline trench, behind barricades -------------------------------------
# A continuous line of plate barricades across each road (no gaps).
bw = combiner("Barricades", SOLID)
BAR_X0, BAR_X1 = XE, XE + 0.05
for road in (MAIN, BACK):
    for za, zb, y in ((road[0], road[1], PAVE_Y), (road[1], road[2], ROAD_Y), (road[2], road[3], PAVE_Y)):
        n = max(1, round((zb - za) / 1.8))
        for k in range(n):
            a, b = za + (zb - za) * k / n, za + (zb - za) * (k + 1) / n
            box(bw, "Plate", BAR_X0, BAR_X1, y + 0.12, y + 1.05, a, b, "prop")
            box(bw, "Leg", BAR_X0 - 0.03, BAR_X1 + 0.03, y, y + 1.1, a, a + 0.06, "prop")
            box(bw, "Leg", BAR_X0 - 0.03, BAR_X1 + 0.03, y, y + 1.1, b - 0.06, b, "prop")

# --- Streetlights ---------------------------------------------------------------
# Indian style: sodium lamps on bent bracket arms. On the main road the arm
# is clamped to the concrete poles that carry the power lines (props kit
# Electric_Pole_Light, at the back of the north pavement); on the narrow back
# road and lanes (1 m pavements, no room for a pole) it is bolted to a facade
# (Streetlight_Bracket). The lamp head (Streetlight_Lamp) hangs under the
# arm's end and the light sits just under the lamp. Arm ends: POLE_ARM_END /
# BRACKET_ARM_END in tools/blender/build_props_kit.py.
lights = []        # (x, y, z, shadow)
light_names = []   # the pole's or bracket's name, for each light
lamp_heads = []    # (x, y, z, yaw)
POLE_Z = MAIN[0] + 0.2
POLE_ARM = (1.95, 7.3 - 0.03)          # arm reach over the road (+Z); underside of its end
BRACKET_Y = 5.6                        # wall bracket plate centre
BRACKET_ARM = (1.5, 0.3 - 0.025)       # arm reach from the wall; underside of its end above the plate
LAMP_TOP = 0.12                        # lamp head's top above its pivot
LIGHT_BELOW_LAMP = 0.04


def pole_radius(y):
    """Half-diagonal of the tapered square concrete pole at height y."""
    return 0.15 - 0.06 * y / 9.0


def light_at(name, x, arm_y, z, lamp_yaw, shadow):
    lamp_y = arm_y - LAMP_TOP
    light_names.append(name)
    lamp_heads.append((x, lamp_y, z, lamp_yaw))
    lights.append((x, lamp_y - LIGHT_BELOW_LAMP, z, shadow))


def pole_light(name, x):
    """Lit concrete pole at the back of the main road's north pavement."""
    street_props.append((name, "Electric_Pole_Light", (x, 0.0, POLE_Z), 0.0))
    light_at(name, x, POLE_ARM[1], POLE_Z + POLE_ARM[0], 1.5708, False)   # lamp along the arm (Z)


def wall_light(name, x, z, yaw, shadow=False):
    """Bracket on a facade at (x, z); the arm points along kit yaw `yaw`
    (0 = +Z, pi/2 = +X, -pi/2 = -X, pi = -Z)."""
    street_props.append((name, "Streetlight_Bracket", (x, BRACKET_Y, z), yaw))
    dx, dz = round(math.sin(yaw), 6), round(math.cos(yaw), 6)
    light_at(name, x + dx * BRACKET_ARM[0], BRACKET_Y + BRACKET_ARM[1], z + dz * BRACKET_ARM[0],
             0.0 if abs(dx) > 0.5 else 1.5708, shadow)


# Main road: the lit poles ARE the electric line (no pole in the sightline from
# the lane mouth to Maya's gate, x ~4..14). The line carries on past the gate
# and the barricades (MAIN_POLES_DISTANT, added with the distant scenery).
MAIN_POLES = (-36.0, -22.0, -7.0, 15.5, 28.0, 42.0, 55.0)
MAIN_POLES_DISTANT = (-104.0, -88.0, -72.0, -56.0, 76.0, 92.0, 108.0, 124.0)
for x in MAIN_POLES:
    pole_light(f"LightPole{x:+.0f}".replace("+", "E").replace("-", "W"), x)
# Wall brackets stand on a joint between bays (never through a balcony,
# sunshade or signboard); shadows only at the stroll start and up the east lane.
for x in (-36.0, -21.0, -6.0, 11.0, 26.0, 41.0, 56.0):
    xs = snap_to_joint("z", BACK[3], x)
    wall_light(f"WallLampBack{len(lamp_heads)}", xs, BACK[3], math.pi, x == -6.0)
for z, shadow in ((32.0, True), (48.0, False)):
    wall_light(f"WallLampEastLane{len(lamp_heads)}", EL[3], snap_to_joint("x", EL[3], z), -math.pi / 2, shadow)
for z in (34.0, 50.0):
    wall_light(f"WallLampWestLane{len(lamp_heads)}", WL[0], snap_to_joint("x", WL[0], z), math.pi / 2)

# --- Beyond the gates and the barricades (no collision) ---------------------------------
d = combiner("Ground", DISTANT)
for a, b in ((FAR_W, XW), (XE, FAR_E)):
    for front, back in ((-36, MAIN[0]), (MAIN[3], BACK[0]), (BACK[3], 82.0)):
        box(d, "DistantLot", a, b, BASE, PAVE_Y, front, back, "pavers")
for road, name in ((MAIN, "Main"), (BACK, "Back")):
    road_ground(d, f"{name}W", road, FAR_W, XW)
    road_ground(d, f"{name}E", road, XE, FAR_E)
for x0, x1 in ((FAR_W - 8.0, FAR_W), (FAR_E, FAR_E + 8.0)):       # crossing roads at the T-junctions
    box(d, "CrossRoad", x0, x1, BASE, ROAD_Y, 0.0, 80.0, "asphalt")
# The pipeline trench across both roads (earth under the slab gives it walls
# and a floor), spoil heap and pipes on the main road.
TRENCH = (XE + 2.4, XE + 4.0)
for road in (MAIN, BACK):
    box(d, "Earth", TRENCH[0] - 0.5, TRENCH[1] + 0.5, -1.2, BASE, road[1], road[2], "floor")
    box(d, "Trench", TRENCH[0], TRENCH[1], -0.9, 0.5, road[1] + 0.6, road[2] - 0.6, subtract=True)
box(d, "Spoil", TRENCH[1] + 0.8, TRENCH[1] + 3.6, ROAD_Y, 0.55, 17.4, 21.6, "floor")
box(d, "SpoilTop", TRENCH[1] + 1.4, TRENCH[1] + 3.0, 0.55, 0.95, 18.2, 20.8, "floor")
for y, z in ((0.15, 21.95), (0.15, 22.6), (0.68, 22.27)):
    pipe(d, "Pipe", TRENCH[1] + 4.6, y, z, 0.3, 4.0)
dw = combiner("Walls", DISTANT)
for x0, x1 in ((FAR_W, XW - 0.4), (XE + 0.4, FAR_E)):
    box(dw, "CompoundWall", x0, x1, 0.0, 2.0, 14.0, MAIN[0])
combiner("Blocks", DISTANT)
for side, (x0, x1) in (("W", (FAR_W, XW)), ("E", (XE, FAR_E))):
    xs = [x0 + (x1 - x0) * k / 5 for k in range(6)]
    for k in range(5):
        st = (3, 5, 2, 4, 6)[(k + (side == "E")) % 5]
        left, right = xs[k] + 1.35, xs[k + 1] - 1.35
        facade_mass(DISTANT, f"North{side}{k}", left, right, 2.0, 12.0, ht(st, 0.6), ["s"], recess=False)
        facade_mass(DISTANT, f"Middle{side}{k}", left, right, MAIN[3], BACK[0], ht((st + 2) % 5 + 2),
                    ["n", "s"], "n" if k % 2 else None, recess=False)
        facade_mass(DISTANT, f"South{side}{k}", left, right, BACK[3], 72.0, ht((st + 3) % 5 + 2, 1.2), ["n"],
                    recess=False)
facade_mass(DISTANT, "TJunctionWest", FAR_W - 16.0, FAR_W - 8.0, 0.0, 80.0, 12.0, ["e"], recess=False)
facade_mass(DISTANT, "TJunctionEast", FAR_E + 8.0, FAR_E + 16.0, 0.0, 80.0, 10.5, ["w"], recess=False)
soften_blocks()          # every block is placed: round corners, copings, floor bands
for x in MAIN_POLES_DISTANT:
    pole_light(f"LightPole{x:+.0f}".replace("+", "E").replace("-", "W"), x)
for x in (-64.0, -94.0, 84.0, 114.0):      # distant blocks: no bays, brackets between storeys
    wall_light(f"WallLampBack{len(lamp_heads)}", x, BACK[3], math.pi)

# --- Street props (props kit, tools/blender/build_props_kit.py; urban kit,
# tools/blender/build_interior_kit.py -- urban) -------------------------------------
PROPS_DIR = "res://assets/models/props"
URBAN_DIR = "res://assets/models/urban"
TREES_DIR = "res://assets/models/trees"
URBAN_PIECES = {"Car_Covered", "Utility_Box_Single", "Utility_Box_Double", "Junction_Box", "Switch_Box"}
for i, (x, y, z, yaw) in enumerate(lamp_heads):
    street_props.append((f"Lamp{i}", "Streetlight_Lamp", (x, y, z), yaw))

# Pole fittings at the feet of a few main-road poles: grey "DANGER" utility
# boxes against the compound walls beside the pole (the pavement keeps 1.5 m
# clear), a switch box and a junction box on the pole's road side above head
# height. All CC0 Poly Haven (urban kit).
UTILITY_BOXES = {-22.0: ("Utility_Box_Double", 0.46), 15.5: ("Utility_Box_Single", 0.26),
                 42.0: ("Utility_Box_Double", 0.46)}
BOX_DEPTH = 0.432
for x, (piece, half_width) in UTILITY_BOXES.items():
    street_props.append((f"UtilityBox{x:+.0f}".replace("+", "E").replace("-", "W"), piece,
                         (x + 0.15 + 0.06 + half_width, 0.0, MAIN[0] + BOX_DEPTH / 2 + 0.006), 0.0))
    street_props.append((f"SwitchBox{x:+.0f}".replace("+", "E").replace("-", "W"), "Switch_Box",
                         (x, 2.6, POLE_Z + pole_radius(2.6)), 0.0))
for x in (-36.0, -22.0, -7.0, 15.5, 28.0, 42.0, 55.0):
    street_props.append((f"JunctionBox{x:+.0f}".replace("+", "E").replace("-", "W"), "Junction_Box",
                         (x, 3.3, POLE_Z + pole_radius(3.3)), 0.0))

# --- Overhead wiring (levels/street/overhead_cables.gd) -----------------------------
# Power lines: one per insulator along the main road's pole line (crossarm
# 8.35..8.47, insulator tops 8.69). Under them, the tangle every Indian street
# has: cable-TV, phone and LT bundles slung pole to pole with their own sag,
# service drops from the poles to the houses across the road and to Maya's
# building, and wires strung across the back road and the lanes between
# facades (at bay joints, clear of balconies and sunshades). Seeded, so the
# tangle is the same every build. Nothing hangs below 4 m.
import random  # noqa: E402

rng = random.Random(307)
line = sorted(MAIN_POLES + MAIN_POLES_DISTANT)
cable_points = []
for x in line:
    cable_points += [(x, 8.69, POLE_Z + dz) for dz in (-0.75, 0.0, 0.75)]
loose = []     # (a, b, sag, radius)
THIN = (0.004, 0.005, 0.006, 0.008, 0.01, 0.013, 0.016)


def on_pole(x, y):
    return (x + rng.uniform(-0.05, 0.05), y, POLE_Z + rng.uniform(-0.1, 0.1))


for a, b in zip(line, line[1:]):
    span = b - a
    for _ in range(rng.randint(4, 6)):
        loose.append((on_pole(a, rng.uniform(5.9, 6.6)), on_pole(b, rng.uniform(5.9, 6.6)),
                      rng.uniform(0.02, 0.06) * span, rng.choice(THIN)))
# Service drops to the houses across the main road (south facades, at joints).
for x in MAIN_POLES:
    for _ in range(rng.randint(1, 2)):
        jx = snap_to_joint("z", MAIN[3], x + rng.uniform(-6.0, 6.0))
        loose.append((on_pole(x, rng.uniform(6.0, 6.5)), (jx, rng.uniform(4.3, 4.7), MAIN[3]),
                      rng.uniform(0.15, 0.3), rng.choice(THIN[:4])))
# ... and to Maya's building over its yard (between the second-floor windows).
for x, wall_x in ((15.5, 18.0), (28.0, 24.0)):
    loose.append((on_pole(x, 6.3), (wall_x, 6.4, 8.42), 0.35, 0.007))
# Across the back road (north facades to south facades) and the lanes.
for x in (-38.0, -30.0, -16.0, -1.0, 7.0, 19.0, 33.0, 47.0):
    for _ in range(rng.randint(1, 3)):
        a = (snap_to_joint("z", BACK[0], x + rng.uniform(-1.5, 1.5)), rng.uniform(4.5, 6.2), BACK[0])
        b = (snap_to_joint("z", BACK[3], x + rng.uniform(-2.0, 2.0)), rng.uniform(4.5, 6.2), BACK[3])
        loose.append((a, b, rng.uniform(0.15, 0.4), rng.choice(THIN[:5])))
for (west, east), zs in (((EL[0], EL[3]), (29.0, 37.0, 44.0, 53.0)), ((WL[0], WL[3]), (30.0, 39.0, 46.0, 54.0))):
    for z in zs:
        a = (west, rng.uniform(4.5, 6.0), snap_to_joint("x", west, z + rng.uniform(-1.0, 1.0)))
        b = (east, rng.uniform(4.5, 6.0), snap_to_joint("x", east, z + rng.uniform(-1.0, 1.0)))
        loose.append((a, b, rng.uniform(0.1, 0.3), rng.choice(THIN[:5])))
# The back road's lamp feeder, bracket to bracket over the kerb.
back_lamps = sorted((x, y, z) for x, y, z, _ in lamp_heads if abs(z - (BACK[3] - BRACKET_ARM[0])) < 1e-6 and XW < x < XE)
for (xa, ya, za), (xb, yb, zb) in zip(back_lamps, back_lamps[1:]):
    loose.append(((xa, ya + LAMP_TOP + 0.05, za), (xb, yb + LAMP_TOP + 0.05, zb), 0.5, 0.008))

# Parked vehicles: at the kerb, leaving every walking route >= 2.2 m clear.
# The car is Poly Haven's covered car (its length runs along its Z: yaw
# +-pi/2 parks it along the road).
street_props += [
    ("ParkedCar0", "KeiVan", (-30.0, ROAD_Y, 22.1), 0.0),
    ("ParkedCar1", "Car_Covered", (40.0, ROAD_Y, 17.3), -1.5708),
    ("ParkedCar2", "Car_Covered", (32.0, ROAD_Y, 62.3), 1.5708),
    ("ParkedScooter2", "Scooter_Commuter", (-16.0, ROAD_Y, 17.0), 0.1),
    ("ParkedBike0", "Motorcycle_Commuter", (-14.0, ROAD_Y, 62.7), 0.25),
    ("ParkedBike1", "Motorcycle_Commuter", (12.5, ROAD_Y, 40.0), 1.5708),
    ("ParkedBike2", "Motorcycle_Commuter", (-22.4, ROAD_Y, 51.0), -1.5708),
    ("ParkedScooter0", "Scooter_Commuter", (1.0, ROAD_Y, 59.75), 3.0),
    ("ParkedScooter1", "Scooter_Commuter", (-9.5, ROAD_Y, 22.75), 0.1),
    # Neem trees in Maya's yard, either side of her building (clear of 307's window).
    # Street trees: the game-ready CC0 jacaranda (tools/blender/build_tree.py; owner, 3 Dec 2026).
    ("MayaYardTreeWest", "Tree_Jacaranda", (-3.6, 0.0, 12.0), 0.6),
    ("MayaYardTreeEast", "Tree_Jacaranda", (30.2, 0.0, 12.0), 2.1),
]

# --- Lights (not on the building's power: the street stays lit) ---------------------
# Lamps that are not burning as they should (owner, 4 Dec 2026: "make the vibe
# more spooky"; levels/street/street_lamp.gd). [PROPOSED.] The pole beyond the
# gate on the main road is failing: it burns, stutters, goes out and strikes
# again, seen down the road from the gate and the yard. The first lamp in the
# east lane, where the walk turns off the back road, is dead, so the lane
# opens dark and the next lamp is a pool to walk toward.
STREET_LAMP_FAULTS = {"LightPoleW7": "FAILING", "WallLampEastLane15": "DEAD"}
LAMP_SCRIPT = ext_id("Script", "res://levels/street/street_lamp.gd")
node("Lights", "Node3D", ".")
for i, ((x, y, z, shadow), lamp_name) in enumerate(zip(lights, light_names)):
    fault = STREET_LAMP_FAULTS.get(lamp_name)
    # The two lamps framing the apartment and the wall lamps along the walk.
    shadow = shadow or i in (3, 4)
    node(f"Streetlight{i}", "OmniLight3D", "Lights", [
        # Sodium, dimmed (owner, 3 Dec 2026: the night should read cool and
        # moonlit, foggy; the lamps are warm pools in it, not the whole picture).
        f"position = {v3(x, y, z)}", "light_color = Color(1, 0.6, 0.28, 1)", "light_energy = 1.7",
        f"shadow_enabled = {'true' if shadow else 'false'}", "omni_range = 17.0",
        *(['light_size = 0.24', 'shadow_blur = 1.5', 'shadow_normal_bias = 0.75',
           'distance_fade_enabled = true', 'distance_fade_shadow = 21.0',
           'distance_fade_begin = 31.0', 'distance_fade_length = 8.0'] if shadow else []),
        # A small warm halo in the fog and the low mist; the moon lights the
        # rest of it (4 Dec 2026: at 1.1 the mist went brown, like smog).
        "light_volumetric_fog_energy = 0.6"]
        + ([f'script = ExtResource("{LAMP_SCRIPT}")', f"fault = {['NONE', 'FAILING', 'DEAD'].index(fault)}",
            f'lamp_head = NodePath("../../Props/Lamp{i}")'] if fault else []),
        ' node_paths=PackedStringArray("lamp_head")' if fault else "")
assert set(STREET_LAMP_FAULTS) <= set(light_names), "a faulty lamp that is not in the street"
# The reflector of the lamp across from the family flats. The grille and
# mullions cut its light; fade the shadows with the beam, never before it.
x, y, z, _ = lights[MAIN_POLES.index(15.5)]
node("WindowSpill", "SpotLight3D", "Lights", [
    f"position = {v3(x, y, z)}", f"rotation = {v3(0.03, math.atan2(x - 12.0, z - 8.4), 0.0)}",
    "light_color = Color(1, 0.68, 0.4, 1)", "light_energy = 4.6", "light_size = 0.24",
    "light_volumetric_fog_energy = 0.35", "shadow_enabled = true", "shadow_blur = 1.2",
    "spot_range = 18.5", "spot_angle = 29", "spot_angle_attenuation = 0.85", "spot_attenuation = 0.85",
    "distance_fade_enabled = true", "distance_fade_begin = 18.5", "distance_fade_shadow = 18.5",
    "distance_fade_length = 3.5"])
for road, name in ((MAIN, "RoadworksLampMain"), (BACK, "RoadworksLampBack")):  # amber warning lamps
    node(name, "OmniLight3D", "Lights", [f"position = {v3(XE + 0.3, 1.3, (road[1] + road[2]) / 2)}",
         "light_color = Color(1, 0.55, 0.1, 1)", "light_energy = 1.2", "omni_range = 5.0"])

# --- Mist (owner, 4 Dec 2026: "make the vibe more spooky") ----------------------------
# [PROPOSED.] Patchy mist lying low over the roads, the lanes and Maya's yard,
# drifting slowly along the street (assets/shaders/ground_mist.gdshader). The
# boxes run from under the road to 2.4 m up; the mist is thickest at the ground
# and gone by head height. Part1's volumetric fog colours it; its
# BuildingFogClear keeps it out of the building.
MIST_SHADER = ext_id("Shader", "res://assets/shaders/ground_mist.gdshader")
subs.append(f'[sub_resource type="ShaderMaterial" id="Mist"]\nshader = ExtResource("{MIST_SHADER}")\n')
MIST_Y = (ROAD_Y - 0.2, 2.4)
MIST = [  # name, x0, x1, z0, z1: each road with its pavements, to the facades
    ("MistMainRoad", XW, XE, MAIN[0], MAIN[3]),
    ("MistBackRoad", XW, XE, BACK[0], BACK[3]),
    ("MistWestLane", WL[0], WL[3], MAIN[3], BACK[0]),
    ("MistEastLane", EL[0], EL[3], MAIN[3], BACK[0]),
    ("MistYard", -0.2, 27.2, 8.4, MAIN[0]),             # Maya's yard, facade to compound wall
]
node("Mist", "Node3D", ".")
for name, x0, x1, z0, z1 in MIST:
    node(name, "FogVolume", "Mist", [f"position = {v3((x0 + x1) / 2, (MIST_Y[0] + MIST_Y[1]) / 2, (z0 + z1) / 2)}",
                                     f"size = {v3(x1 - x0, MIST_Y[1] - MIST_Y[0], z1 - z0)}",
                                     'material = SubResource("Mist")'])

# --- Signs (greybox text; real signage comes with the props pass) ------------------------
# Each label sits on a plain panel, in front of the legs/pillars around it.
node("Signs", "Node3D", ".")
SIGNS = [("ColonyGateMain", tt.ja("sign.night_closed").replace(" ", "\\n", 1), (GATE_X1 + 0.04, 1.75, 17.3), 1.5708),
         ("ColonyGateBack", tt.ja("sign.night_closed").replace(" ", "\\n", 1), (GATE_X1 + 0.04, 1.75, 61.2), 1.5708),
         ("RoadClosedMain", tt.ja("sign.road_works").replace(" ", "\\n", 1), (XE - 0.05, 0.6, 18.825), -1.5708),
         ("RoadClosedBack", tt.ja("sign.road_closed"), (XE - 0.05, 0.6, 60.2), -1.5708),
         ("MayaNameBoard", tt.ja("sign.building") + "\\n" + tt.ja("sign.building_en"),
          ((NAME_BOARD[0] + NAME_BOARD[1]) / 2, 1.4, NAME_BOARD[5] + 0.01), 0.0)]
SIGN_FONT = ext_id("FontVariation", tt.SIGN_FONT)
# Painted lettering, not lights (owner, 3 Dec 2026: the signs "are glowing which
# should not be the case"): shaded, so a sign is only as bright as the street
# lamp or torch on it; one-sided; no outline. street_test checks every Label3D.
LABEL_PAINT = ["shaded = true", "double_sided = false", "outline_size = 0"]
# Paper notices on the compound wall (the Japanese conversion, M5; the text
# table's words): a plate 1 mm off the wall, the lettering 1 mm in front of
# it. Visual only. 入居者募集 on the street face past the name board; 自転車置場
# on the yard face, over the bicycles (gen_building.py, M2).
subs.append('[sub_resource type="StandardMaterial3D" id="NoticePaper"]\nalbedo_color = Color(0.8, 0.78, 0.72, 1)\n'
            'roughness = 0.95\n')
NOTICES = [  # name, text key, centre (x, y, z) on the wall, yaw (the plate faces its +Z), plate (w, h), font size
    ("TenantsWanted", "sign.tenants_wanted", (8.05, 1.35, MAIN[0]), 0.0, (0.58, 0.204), 37),
    # Over the bicycles parked nose to the wall west of the gate (gen_building.py, M2).
    ("BicycleParking", "sign.bicycle_parking", (0.9, 1.5, MAIN[0] - 0.2), math.pi, (0.84, 0.254), 47),
]
node("Notices", "Node3D", ".")
for name, key, (x, y, z), yaw, (pw, ph), size in NOTICES:
    subs.append(f'[sub_resource type="QuadMesh" id="Notice_{name}"]\nsize = Vector2({pw:g}, {ph:g})\n'
                'material = SubResource("NoticePaper")\n')
    ahead = (math.sin(yaw), math.cos(yaw))
    node(name, "MeshInstance3D", "Notices", [f"position = {v3(x + ahead[0] * 0.001, y, z + ahead[1] * 0.001)}",
                                            f"rotation = {v3(0, yaw, 0)}", f'mesh = SubResource("Notice_{name}")',
                                            "cast_shadow = 0", f'metadata/text_key = &"{key}"'], ' groups=["visual_only"]')
    node("Text", "Label3D", f"Notices/{name}", ["position = Vector3(0, 0, 0.001)", f'text = "{tt.escape(tt.ja(key))}"',
                                                 f'font = ExtResource("{SIGN_FONT}")', "pixel_size = 0.0021",
                                                 f"font_size = {size}", *LABEL_PAINT,
                                                 "modulate = Color(0.1, 0.09, 0.08, 1)"])

for name, text, pos, yaw in SIGNS:
    node(name, "Label3D", "Signs", [f"position = {v3(*pos)}", f"rotation = {v3(0, yaw, 0)}", f'text = "{text}"',
                                     f'font = ExtResource("{SIGN_FONT}")',
                                     "pixel_size = 0.004", "font_size = 72", *LABEL_PAINT,
                                     "modulate = Color(0.9, 0.86, 0.74, 1)"])

# --- Street dogs (owner, 3 Dec 2026: "2-3 streetdogs playing around somewhere in the
# streets and barking"; props/dog/street_dog.tscn) --------------------------------------
# A pair on the main road east of the gate and one in view at the start. Each keeps to its
# patch of road (clear of the parked car, the scooters) and to the
# player's distance; no collision, so they never block the way.
DOG = ext_id("PackedScene", "res://props/dog/street_dog.tscn")
node("Dogs", "Node3D", ".")
DOGS = [  # name, start (x, z), yaw, patch (x0, z0, x1, z1), buddy, rests by, seed
    ("DogMainA", (16.0, 19.4), 1.2, (9.0, 17.2, 25.0, 22.1), "DogMainB", "Sit", 11),
    ("DogMainB", (19.5, 20.6), -2.0, (9.0, 17.2, 25.0, 22.1), "DogMainA", "Idle", 23),
    ("DogBack", (-12.5, 60.4), 0.5, (-22.5, 59.9, -6.0, 61.1), None, "Idle", 37),
]
for name, (x, z), yaw, (x0, z0, x1, z1), buddy, rest, seed in DOGS:
    head = (f'[node name="{name}" parent="Dogs"'
            + (' node_paths=PackedStringArray("buddy")' if buddy else "")
            + f' instance=ExtResource("{DOG}")]')
    props = [f"position = {v3(x, ROAD_Y, z)}", f"rotation = {v3(0, yaw, 0)}",
             f"roam_area = AABB({x0:g}, {ROAD_Y:g}, {z0:g}, {x1 - x0:g}, 1, {z1 - z0:g})",
             f'rest_animation = &"{rest}"', f"choice_seed = {seed}"]
    if buddy:
        props.append(f'buddy = NodePath("../{buddy}")')
    nodes.append("\n".join([head, *props, ""]))

# --- Crickets you can locate (night ambience, see levels/part1/night_ambience.gd) -------
# Single crickets at the foot of walls, kerbs and the yard; each slightly
# detuned so they never chirp in step. The night ambience sings them in bouts
# and hushes one the player comes near (owner, 4 Dec 2026: crickets "very
# frequent and too overwhelming ... in intervals").
CRICKET = ext_id("AudioStream", "res://assets/audio/ambience/cricket_single_loop.wav")
node("Crickets", "Node3D", ".")
for i, (x, z) in enumerate([(-6.0, 13.0), (30.0, 13.6), (-40.5, 24.8), (13.7, 36.0), (-23.6, 41.0),
                            (13.6, 52.0), (-15.0, 64.0), (50.0, 58.5), (-30.0, 14.6)]):
    node(f"Cricket{i}", "AudioStreamPlayer3D", "Crickets", [
        f"position = {v3(x, 0.15, z)}", f'stream = ExtResource("{CRICKET}")', "volume_db = -10.0",
        "unit_size = 2.5", "max_distance = 28.0", f"pitch_scale = {0.9 + 0.04 * (i % 6):.2f}",
        "autoplay = true", 'bus = &"Ambience"'], ' groups=["ambience_emitter"]')

# --- Spawn and story ------------------------------------------------------------------
node("PlayerStart", "Marker3D", ".", [f"position = {v3(*SPAWN)}", f"rotation = {v3(0, SPAWN_YAW, 0)}"])

LINE = ext_id("Script", "res://story/dialogue_line.gd")
TRIGGER = ext_id("Script", "res://story/story_trigger.gd")
# Owner, 5 Dec 2026: "we have way too many dialogues we should reduce it"
# (chose "Heavy: cut 25"): "Right... this is it.", "Locked this side too." and
# "This one as well." are gone.
LINES = {
    "arrive_1": ("Come on, Maya. Please be home.", 0.6),
    # DRAFT (not in the story script): reactions at the edges of the area.
    "gate": ("Colony gate's shut for the night.", 0.0),
    "roadworks": ("Dug up again. Of course.", 0.0),
}
for key, (text, delay) in LINES.items():
    subs.append("\n".join([f'[sub_resource type="Resource" id="Line_{key}"]', f'script = ExtResource("{LINE}")',
                           f'text = "{text}"', f"delay_before = {delay:g}", ""]))


def line_array(*keys):
    return f'Array[ExtResource("{LINE}")]([{", ".join(f"SubResource({chr(34)}Line_{k}{chr(34)})" for k in keys)}])'


def trigger(name, centre, size, props, groups=(), more=()):
    """A StoryTrigger box; `more`: further (centre, size) boxes of the same
    trigger, so it fires (once) at whichever the player reaches first."""
    sid = f"Shape_Trigger_{name}"
    subs.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = {v3(*size)}\n')
    extra = f" groups=[{quoted_list(groups)}]" if groups else ""
    node(name, "Area3D", "Triggers", [f"position = {v3(*centre)}", f'script = ExtResource("{TRIGGER}")', *props], extra)
    node("CollisionShape3D", "CollisionShape3D", f"Triggers/{name}", [f'shape = SubResource("{sid}")'])
    for i, (c, sz) in enumerate(more, start=2):
        mid = f"{sid}_{i}"
        subs.append(f'[sub_resource type="BoxShape3D" id="{mid}"]\nsize = {v3(*sz)}\n')
        offset = tuple(a - b for a, b in zip(c, centre))
        node(f"CollisionShape3D{i}", "CollisionShape3D", f"Triggers/{name}",
             [f"position = {v3(*offset)}", f'shape = SubResource("{mid}")'])


node("Triggers", "Node3D", ".")
# Puja's message arrives here at the latest, if the player heads for the main
# road before the stroll lines have finished (levels/part1/prologue.gd).
for name, lane in (("MessageWestLane", WL), ("MessageEastLane", EL)):
    trigger(name, ((lane[0] + lane[3]) / 2, 1.0, 31.0), (lane[3] - lane[0], 2.4, 2.0),
            ['blocking_flags = Array[StringName]([&"message_received"])'], ["prologue_message_now"])
# The whole frontage of Maya's building (reached from either lane), once the
# message has been read.
trigger("Arrival", (13.5, 1.0, (MAIN[0] + MAIN[3]) / 2), (39.0, 2.4, MAIN[3] - MAIN[0]),
        ['required_flags = Array[StringName]([&"message_read"])', 'objective = "Find apartment 307"',
         f"lines = {line_array('arrive_1')}"])
# One remark per kind of edge, at whichever end (main road or back road) the
# player reaches first.
for name, x, key in (("GateRemark", XW + 2.0, "gate"), ("RoadworksRemark", XE - 2.0, "roadworks")):
    boxes = [((x, 1.0, (road[0] + road[3]) / 2), (2.0, 2.4, road[3] - road[0])) for road in (MAIN, BACK)]
    trigger(name, *boxes[0], [f"lines = {line_array(key)}"], more=boxes[1:])

# --- Props, signs and cables -----------------------------------------------------------
node("Props", "Node3D", ".")
for name, piece, (x, y, z), yaw in street_props:
    kit_dir = URBAN_DIR if piece in URBAN_PIECES else (TREES_DIR if piece.startswith("Tree_") else PROPS_DIR)
    if piece == "KeiVan":
        kit_dir = "res://props/decor/matsubara"
    head = f'[node name="{name}" parent="Props" instance=ExtResource("{ext_id("PackedScene", f"{kit_dir}/{piece}.glb")}")]'
    nodes.append("\n".join([head, f"position = {v3(x, y, z)}"] + ([f"rotation = {v3(0, yaw, 0)}"] if yaw else []) + [""]))
for name, text, (x, y, z), yaw in shop_signs:
    node(name, "Label3D", "Signs", [f"position = {v3(x, y, z)}", f"rotation = {v3(0, yaw, 0)}", f'text = "{text}"',
                                     f'font = ExtResource("{SIGN_FONT}")',
                                     "pixel_size = 0.0028", "font_size = 48", *LABEL_PAINT,
                                     "modulate = Color(0.92, 0.86, 0.66, 1)"])
CABLES = ext_id("Script", "res://levels/street/overhead_cables.gd")
node("OverheadCables", "MeshInstance3D", ".", [f'script = ExtResource("{CABLES}")',
     "attach_points = PackedVector3Array(" + ", ".join(f"{x:.7g}, {y:.7g}, {z:.7g}" for x, y, z in cable_points) + ")",
     "span_ends = PackedVector3Array(" + ", ".join(f"{x:.5f}, {y:.5f}, {z:.5f}" for a, b, _, _ in loose
                                                   for x, y, z in (a, b)) + ")",
     "span_sags = PackedFloat32Array(" + ", ".join(f"{sag:.4f}" for _, _, sag, _ in loose) + ")",
     "span_radii = PackedFloat32Array(" + ", ".join(f"{r:.4f}" for _, _, _, r in loose) + ")"])

# --- Kit instances -----------------------------------------------------------------
node("Ground", "Node3D", ".")
for name, piece, (x, z), yaw in kit_nodes:
    props = [f"position = {v3(x, 0, z)}"] + ([f"rotation = {v3(0, yaw, 0)}"] if yaw else [])
    head = f'[node name="{name}" parent="Ground" instance=ExtResource("{ext_id("PackedScene", f"{KIT_DIR}/{piece}.glb")}")]'
    nodes.append("\n".join([head, *props, ""]))

node("Facades", "Node3D", ".")
for name, piece, (x, y, z), yaw in facade_nodes:
    head = f'[node name="{name}" parent="Facades" instance=ExtResource("{ext_id("PackedScene", f"{FACADE_DIR}/{piece}.glb")}")]'
    props = [f"position = {v3(x, y, z)}"] + ([f"rotation = {v3(0, yaw, 0)}"] if yaw else [])
    nodes.append("\n".join([head, *props, ""]))

# --- Write ---------------------------------------------------------------------------
body = subs + ['[node name="Street" type="Node3D"]', ""] + nodes
used = set(re.findall(r'ExtResource\("([^"]+)"\)', "\n".join(body)))
out = ["[gd_scene format=3]", ""]
out += [f'[ext_resource type="{k}" path="{p}" id="{i}"]' for p, (k, i) in ext.items() if i in used]
out += [""] + body
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")

# --- The phone's map (player/phone/phone_map_data.gd) ---------------------------
# Puja's shared location opens a map on his phone (owner, 3 Dec 2026): these
# streets from above, in world metres (x, z), north up. Roads and lanes,
# their footpaths, every block, the shut colony gates and the dug-up road,
# Maya's building (Shanti Niwas) with its yard, and the walking network:
# road and lane centre lines, the compound gate, the building's door.
MAP_OUT = ROOT / "levels" / "street" / "colony_map.tres"
MAIN_C, BACK_C = (MAIN[1] + MAIN[2]) / 2, (BACK[1] + BACK[2]) / 2
WL_C, EL_C = (WL[1] + WL[2]) / 2, (EL[1] + EL[2]) / 2
MAYA_GATE_X = 3.5                       # the compound gate's opening (levels/building: Gate_Compound)


def r2(x0, x1, z0, z1):
    return f"Rect2({x0:g}, {z0:g}, {x1 - x0:g}, {z1 - z0:g})"


map_roads = [(FAR_W, FAR_E, MAIN[1], MAIN[2]), (FAR_W, FAR_E, BACK[1], BACK[2]),
             (WL[1], WL[2], MAIN[3], BACK[0]), (EL[1], EL[2], MAIN[3], BACK[0])]
map_pavements = [(FAR_W, FAR_E, MAIN[0], MAIN[3]), (FAR_W, FAR_E, BACK[0], BACK[3]),
                 (WL[0], WL[3], MAIN[3], BACK[0]), (EL[0], EL[3], MAIN[3], BACK[0])]
map_closures = [(XW - 0.6, XW + 0.6, MAIN[1], MAIN[2]), (XW - 0.6, XW + 0.6, BACK[1], BACK[2]),
                (TRENCH[0], TRENCH[1], MAIN[1], MAIN[2]), (TRENCH[0], TRENCH[1], BACK[1], BACK[2])]
MAYA_BLOCK = (-0.2, 27.2, -5.6, MAYA_FACADE[1])
MAYA_YARD = (-0.2, 27.2, MAYA_FACADE[1], MAIN[0])
nodes = [(XW + 1, BACK_C), (WL_C, BACK_C), (EL_C, BACK_C), (XE - 1, BACK_C),
         (XW + 1, MAIN_C), (WL_C, MAIN_C), (MAYA_GATE_X, MAIN_C), (EL_C, MAIN_C), (XE - 1, MAIN_C),
         (MAYA_GATE_X, 14.1), (4.0, 9.0)]
edges = [0, 1, 1, 2, 2, 3, 4, 5, 5, 6, 6, 7, 7, 8, 1, 5, 2, 7, 6, 9, 9, 10]
map_lines = [
    '[gd_resource type="Resource" script_class="PhoneMapData" format=3]', "",
    '[ext_resource type="Script" path="res://player/phone/phone_map_data.gd" id="1_map"]', "",
    "[resource]", 'script = ExtResource("1_map")',
    "roads = Array[Rect2]([" + ", ".join(r2(*r) for r in map_roads) + "])",
    "pavements = Array[Rect2]([" + ", ".join(r2(*r) for r in map_pavements) + "])",
    "blocks = Array[Rect2]([" + ", ".join(r2(*b) for b in MAP_BLOCKS) + "])",
    "closures = Array[Rect2]([" + ", ".join(r2(*r) for r in map_closures) + "])",
    f"destination_block = {r2(*MAYA_BLOCK)}", f"destination_grounds = {r2(*MAYA_YARD)}",
    # Matsubara Heights (the Japanese conversion, approved 13 Dec 2026): as the
    # tip's location pin names it (story/messages/submission.tres).
    'destination_name = "松原ハイツ  Matsubara Heights"',
    "nodes = PackedVector2Array(" + ", ".join(f"{x:g}, {z:g}" for x, z in nodes) + ")",
    "edges = PackedInt32Array(" + ", ".join(str(e) for e in edges) + ")",
    f"destination_node = {len(nodes) - 1}", ""]
MAP_OUT.write_text("\n".join(map_lines), encoding="utf-8", newline="\n")
print(f"wrote {OUT.relative_to(ROOT)}: {stats['boxes']} boxes, {stats['windows']} windows "
      f"({stats['lit']} lit), {len(lights)} streetlights, {len(kit_nodes)} street kit pieces:")
for piece, count in sorted(kit_counts.items()):
    print(f"    {count:4d}  {piece}")
print(f"  {len(street_props)} props ({dict(Counter(pc for _, pc, _, _ in street_props))}), {len(shop_signs)} shop signs")
kinds = Counter(p.split("_", 2)[2] for p in facade_counts.elements())
print(f"  {len(facade_nodes)} facade kit bays: " + ", ".join(f"{n} {k}" for k, n in sorted(kinds.items())))
print(f"  softer edges: {stats['corners']} rounded corners, {stats['bands']} floor bands")
