"""Phase 1 greybox of the Part I building: levels/building/building_greybox.tscn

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
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "levels" / "building" / "building_greybox.tscn"

STOREY, T, SLAB = 3.0, 0.2, 0.2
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


MAT = {k: ext_id("Material", f"res://assets/materials/greybox_{k}.tres")
       for k in ("wall", "floor", "ceiling", "prop", "glass")}


# --- Geometry helpers ---------------------------------------------------------

def box(parent, name, x0, x1, y0, y1, z0, z1, mat="wall"):
    xa, xb = sorted((x0, x1)); ya, yb = sorted((y0, y1)); za, zb = sorted((z0, z1))
    if xb - xa < 1e-4 or yb - ya < 1e-4 or zb - za < 1e-4:
        return
    node(uniq(parent, name), "CSGBox3D", parent, [
        f"position = {v3((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2)}",
        f"size = {v3(xb - xa, yb - ya, zb - za)}",
        f'material = ExtResource("{MAT[mat]}")',
    ])


def wall_x(parent, name, x0, x1, y0, y1, z0, z1, openings=(), mat="wall"):
    """Wall running along X; openings = [(x_a, x_b, y_a, y_b)] cut through it."""
    cursor = x0
    for xa, xb, ya, yb in sorted(openings):
        box(parent, name, cursor, xa, y0, y1, z0, z1, mat)
        box(parent, name + "Below", xa, xb, y0, ya, z0, z1, mat)
        box(parent, name + "Above", xa, xb, yb, y1, z0, z1, mat)
        cursor = xb
    box(parent, name, cursor, x1, y0, y1, z0, z1, mat)


def wall_z(parent, name, z0, z1, y0, y1, x0, x1, openings=(), mat="wall"):
    """Wall running along Z; openings = [(z_a, z_b, y_a, y_b)] (z_a > z_b ok)."""
    lo, hi = sorted((z0, z1))
    cursor = lo
    for za, zb, ya, yb in sorted((min(a, b), max(a, b), c, d) for a, b, c, d in openings):
        box(parent, name, x0, x1, y0, y1, cursor, za, mat)
        box(parent, name + "Below", x0, x1, y0, ya, za, zb, mat)
        box(parent, name + "Above", x0, x1, yb, y1, za, zb, mat)
        cursor = zb
    box(parent, name, x0, x1, y0, y1, cursor, hi, mat)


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


line("arrive_0", "Right... this is it.", delay=0.6)
line("arrive_1", "Come on, Maya. Please be home.")
line("lobby_0", "Hello?")
line("lobby_1", "Some security...", delay=0.8)
line("lift_0", "[Nothing happens]", duration=1.6)
line("lift_1", "[Still nothing. The lift isn't working.]", duration=2.2)
line("cut_0", "[The lights click off]", duration=1.6, delay=0.2)
line("cut_1", "Oh, you've got to be kidding me.")
line("cut_2", "Third floor. Great.")
line("scream_0", "HELP!", speaker="Puja (distant)", duration=1.6)
line("scream_1", "Pu... Puja?", delay=0.5)
line("scream_2", "That's Puja! I need to hurry!")
line("door_0", "[Screaming from inside 307. A man is laughing.]", duration=3.0)
line("locked_0", "PUJA! OPEN THE DOOR! IT'S ME!", duration=2.2)
line("neck_0", "No way...", delay=0.3)
line("neck_1", "Why is this here?")

# --- Building -------------------------------------------------------------------

def flat_door_x(flat):
    return flat[1] - DOOR_OFFSET_FROM_EAST, flat[1] - DOOR_OFFSET_FROM_EAST + DOOR_W


ramps = []      # (name, lane, start_z, dir, base_y, risers)
doors = []      # (name, label, hinge(x,y,z), yaw, open_angle, props)
labels = []     # (text, pos, yaw, size)

for n in STOREYS:
    y = n * STOREY
    tag = {-1: "Basement", 0: "Ground"}.get(n, f"Floor{n}")
    g = combiner(tag)

    # Floor slabs (the slab of storey n is the ceiling of storey n-1).
    box(g, "LandingSlab", -T, CORE_X1, y - SLAB, y, 0.2, LANDING_Z, "floor")
    box(g, "LaneBExt", LANE_B[0], LANE_B[1], y - SLAB, y, LANDING_Z, LANE_B_EXT_Z, "floor")
    if n == -1:
        box(g, "CoreFloor", 0, CORE_X1, y - SLAB, y, LANDING_Z, MID_Z1, "floor")
        box(g, "HallFloor", CORE_X1, 21.2, y - SLAB, y, 2.2, -6.2, "floor")
    elif n == 0:
        box(g, "GroundSlabEast", CORE_X1, END_X + T, y - SLAB, y, SOUTH_FACADE + T, -6.2, "floor")  # also the basement hall ceiling
        box(g, "GroundSlabWest", -T, CORE_X1, y - SLAB, y, SOUTH_FACADE + T, 0.2, "floor")
    else:
        box(g, "CorridorSlab", CORE_X1, END_X + T, y - SLAB, y, 0.2, CORR_N - T, "floor")
        if n == 1:
            box(g, "LobbyCeiling", -T, 9.0 + T, y - SLAB, y, 0.2, SOUTH_FACADE + T, "ceiling")
        if n in (3, 4):  # 307's floor and ceiling
            box(g, "Flat307Slab", 21.0 - T, END_X + T, y - SLAB, y, 0.2, SOUTH_FACADE + T, "floor")

    # Stair core walls (every storey, full height).
    top = y + STOREY
    lift_door = [(-0.3, -1.3, y, y + DOOR_H)]
    wall_z(g, "CoreWestWall", 0.2, CORE_N, y, top, -T, 0.0, lift_door)
    box(g, "CoreNorthWall", -T, CORE_X1 + T, y, top, MID_Z1, CORE_N)
    box(g, "CoreEastWall", CORE_X1, CORE_X1 + T, y, top, CORR_N, CORE_N)
    if n < 4:
        box(g, "MidWall", LANE_A[1], LANE_B[0], y, top, LANDING_Z, MID_Z0)

    # Lift shaft (x -2..0), grill gate in each doorway, car parked on floor 3.
    box(g, "LiftShaftWest", -2.0, -2.0 + T, y, top, 0.2, CORR_N - T)
    box(g, "LiftShaftSouth", -2.0, -T, y, top, 0.0, 0.2)
    box(g, "LiftShaftNorth", -2.0, -T, y, top, CORR_N, CORR_N - T)
    box(g, "LiftGrill", -0.13, -0.07, y, y + DOOR_H, -0.3, -1.3, "prop")
    if n == 3:
        box(g, "LiftCarFloor", -1.8, -T, y - 0.1, y, 0.0, CORR_N, "prop")
        box(g, "LiftCarBack", -1.8, -1.7, y, y + 2.3, 0.0, CORR_N, "prop")
        box(g, "LiftCarRoof", -1.8, -T, y + 2.3, y + 2.4, 0.0, CORR_N, "prop")

    # Stairs up from this storey (not above the 4th floor).
    if n < 4:
        for i in range(1, FLIGHT1_STEPS + 1):
            t = y + RISE * i
            box(g, "StepA", LANE_A[0], LANE_A[1], t - 0.35, t,
                LANDING_Z - (i - 1) * RUN, LANDING_Z - i * RUN, "floor")
        box(g, "MidLanding", 0, CORE_X1, y + 1.6 - SLAB, y + 1.6, MID_Z0, MID_Z1, "floor")
        for j in range(1, FLIGHT2_STEPS + 1):
            t = y + 1.6 + RISE * j
            box(g, "StepB", LANE_B[0], LANE_B[1], t - 0.35, t,
                MID_Z0 + (j - 1) * RUN, MID_Z0 + j * RUN, "floor")
        ramps.append((f"Ramp_{tag}_A", LANE_A, LANDING_Z, -1, y, FLIGHT1_STEPS + 1))
        ramps.append((f"Ramp_{tag}_B", LANE_B, MID_Z0, 1, y + 1.6, FLIGHT2_STEPS + 1))
    labels.append(({-1: "B", 0: "G"}.get(n, str(n)), (0.01, y + 2.45, -0.8), math.pi / 2, 96))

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
        wall_x(g, "CorridorSouthWall", start, END_X + T, y, top, 0.0, 0.2,
               [(a, b, y, y + DOOR_H) for a, b, _ in south_doors])
        wall_x(g, "CorridorNorthWall", CORE_X1 + T, END_X + T, y, top, CORR_N, CORR_N - T,
               [(a, b, y, y + DOOR_H) for a, b, _ in north_doors if a > CORE_X1 + T])
        wall_z(g, "CorridorEndWall", 0.2, CORR_N - T, y, top, END_X, END_X + T,
               [(-0.2, -1.4, y + SILL, y + SILL + WIN_H)])
        box(g, "EndWindowGlass", END_X + 0.08, END_X + 0.12, y + SILL, y + SILL + WIN_H, -0.2, -1.4, "glass")

        for a, b, num in south_doors:
            label = f"{prefix}{num}" if n == 0 else f"{n}0{num}"
            doors.append((f"Door_{label}", label, (a, y, 0.1), -math.pi / 2, -100.0, "south"))
            labels.append((label, (a + 0.5, y + DOOR_H + 0.25, -0.01), math.pi, 64))
        for a, b, num in north_doors:
            if a <= CORE_X1 + T:
                continue
            label = f"{prefix}{num}" if n == 0 else f"{n}0{num}"
            doors.append((f"Door_{label}", label, (a, y, CORR_N - 0.1), -math.pi / 2, 100.0, "north"))
            labels.append((label, (a + 0.5, y + DOOR_H + 0.25, CORR_N + 0.01), 0.0, 64))

        # Street facade with two windows per flat (and the entrance on ground).
        windows = []
        for flat in FLATS_X:
            w = flat[1] - flat[0]
            for c in (flat[0] + w * 0.25, flat[0] + w * 0.75):
                windows.append((c - WIN_W / 2, c + WIN_W / 2, y + SILL, y + SILL + WIN_H))
        if n == 0:
            windows = [w for w in windows if not (w[0] < 5.0 and w[1] > 3.0)]
            windows.append((3.0, 5.0, y, y + 2.4))  # entrance opening
        wall_x(g, "StreetFacade", -T, END_X + T, y, top, SOUTH_FACADE, SOUTH_FACADE + T, windows)
        for wx0, wx1, wy0, wy1 in windows:
            if wy0 > y:  # glass, not the entrance
                box(g, "WindowGlass", wx0, wx1, wy0, wy1, SOUTH_FACADE + 0.08, SOUTH_FACADE + 0.12, "glass")
        box(g, "WestFacade", -T, 0.0, y, top, 0.2, SOUTH_FACADE)
        box(g, "EastFacade", END_X, END_X + T, y, top, 0.2, SOUTH_FACADE)

    # Ground floor lobby: security desk and chair by the entrance.
    if n == 0:
        box(g, "LobbyEastWall", 9.0, 9.0 + T, y, top, 0.2, SOUTH_FACADE)
        box(g, "SecurityDesk", 5.6, 7.0, y, y + 0.75, 7.4, 6.7, "prop")
        box(g, "SecurityChairSeat", 6.1, 6.55, y, y + 0.45, 6.35, 5.9, "prop")
        box(g, "SecurityChairBack", 6.1, 6.55, y + 0.45, y + 0.95, 5.95, 5.9, "prop")

    # Apartment 307 interior: party wall, partition with doorway, bed.
    if n == 3:
        box(g, "Flat307WestWall", 21.0 - T, 21.0, y, top, 0.2, SOUTH_FACADE)
        wall_x(g, "Flat307Partition", 21.0, END_X, y, top, 4.2, 4.4, [(22.0, 23.0, y, y + DOOR_H)])
        box(g, "Bed307", 24.85, 26.35, y, y + 0.5, 5.75, 7.85, "prop")
        box(g, "Bed307Pillow", 24.95, 26.25, y + 0.5, y + 0.62, 7.4, 7.8, "prop")

    # Basement hall (generator room door in its east wall).
    if n == -1:
        box(g, "LandingSouthWall", -T, CORE_X1, y, top, 0.0, 0.2)
        box(g, "HallWestWall", CORE_X1 - T, CORE_X1, y, top, 0.2, 2.2)
        box(g, "HallSouthWall", CORE_X1 - T, 21.2, y, top, 2.0, 2.2)
        box(g, "HallNorthWall", CORE_X1, 21.2, y, top, -6.0, -6.2)
        wall_z(g, "HallEastWall", 2.2, -6.2, y, top, 21.0, 21.2, [(-1.5, -2.5, y, y + DOOR_H)])
        for px in (9.0, 15.0):
            box(g, "Pillar", px - 0.2, px + 0.2, y, top, -1.8, -2.2)
        doors.append(("Door_GeneratorRoom", "ELECTRICAL / GENERATOR ROOM", (21.1, y, -1.5), 0.0, -100.0, "generator"))
        labels.append(("GENERATOR ROOM", (20.98, y + 2.35, -2.0), -math.pi / 2, 48))

    # Locked grill gate stopping the climb above the 3rd floor.
    if n == 3:
        box(g, "UpperGate", LANE_A[0], LANE_A[1], y, y + 2.2, LANDING_Z + 0.02, LANDING_Z - 0.02, "prop")

# Roof over the corridor, core and lift.
g = combiner("Roof")
box(g, "RoofCore", -2.0, CORE_X1 + T, 15.0 - SLAB, 15.0, 0.2, CORE_N, "ceiling")
box(g, "RoofCorridor", CORE_X1 + T, END_X + T, 15.0 - SLAB, 15.0, 0.2, CORR_N - T, "ceiling")
box(g, "RoofStreetFlats", -T, END_X + T, 15.0 - SLAB, 15.0, 0.2, SOUTH_FACADE + T, "ceiling")

# Exterior: yard, compound wall with the pedestrian gate, street.
g = combiner("Exterior")
box(g, "Yard", -6.0, 33.0, -SLAB, 0.0, SOUTH_FACADE + T, 14.2, "floor")  # runs under the gate
wall_x(g, "CompoundWall", -6.2, 33.2, 0.0, 2.0, 14.0, 14.2, [(3.0, 4.0, 0.0, 2.0)])
box(g, "CompoundWallWest", -6.2, -6.0, 0.0, 2.0, SOUTH_FACADE + T, 14.0)
box(g, "CompoundWallEast", 33.0, 33.2, 0.0, 2.0, SOUTH_FACADE + T, 14.0)
box(g, "Street", -15.0, 45.0, -SLAB, 0.0, 14.2, 26.0, "floor")
box(g, "StreetFarWall", -15.0, 45.0, 0.0, 4.0, 26.0, 26.2)
box(g, "StreetEndWest", -15.2, -15.0, 0.0, 4.0, 14.2, 26.0)
box(g, "StreetEndEast", 45.0, 45.2, 0.0, 4.0, 14.2, 26.0)
box(g, "LampPost", 11.9, 12.1, 0.0, 5.6, 15.4, 15.2, "prop")
doors.append(("Gate_Compound", "", (3.0, 0.0, 14.1), -math.pi / 2, 100.0, "gate"))

# --- Assemble the scene ---------------------------------------------------------
LEVEL_SCRIPT = ext_id("Script", "res://levels/building/building.gd")
PLAYER = ext_id("PackedScene", "res://player/player.tscn")
DOOR = ext_id("PackedScene", "res://props/door/door.tscn")
RADIO = ext_id("PackedScene", "res://props/radio/haunted_radio.tscn")
NECKLACE = ext_id("PackedScene", "res://props/necklace/necklace_pickup.tscn")
BUTTON = ext_id("PackedScene", "res://props/lift/lift_call_button.tscn")
TRIGGER = ext_id("Script", "res://story/story_trigger.gd")
LIGHT = ext_id("Script", "res://props/lights/powered_light.gd")
LINE = ext_id("Script", "res://story/dialogue_line.gd")

tail = []  # nodes after Geometry

tail.append('[node name="Ramps" type="Node3D" parent="."]\n')
for name, (lx0, lx1), s, d, base, risers in ramps:
    foot = (s - d * RUN, base)
    end = (s + d * (risers - 1) * RUN, base + RISE * risers)
    length = math.hypot(end[0] - foot[0], end[1] - foot[1])
    angle = math.atan2(RISE, RUN) * (1 if d < 0 else -1)
    mz, my = (foot[0] + end[0]) / 2, (foot[1] + end[1]) / 2
    ny, nz = math.cos(angle), math.sin(angle)
    sid = f"Shape_{name}"
    subs.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = {v3(lx1 - lx0, 0.2, round(length, 4))}\n')
    meta = ('{"lane_x0": %g, "lane_x1": %g, "start_z": %.6f, "dir": %d, "base_y": %g, "risers": %d, "run": %.6f, "rise": %g}'
            % (lx0, lx1, s, d, base, risers, RUN, RISE))
    tail.append("\n".join([
        f'[node name="{name}" type="StaticBody3D" parent="Ramps" groups=["collision_proxy"]]',
        f"position = {v3((lx0 + lx1) / 2, my - ny * 0.1, mz - nz * 0.1)}",
        f"rotation = Vector3({angle:.6f}, 0, 0)",
        f"metadata/flight = {meta}", "",
        f'[node name="CollisionShape3D" type="CollisionShape3D" parent="Ramps/{name}"]',
        f'shape = SubResource("{sid}")', ""]))

tail.append('[node name="Doors" type="Node3D" parent="."]\n')
for name, label, (x, y, z), yaw, angle, kind in doors:
    props = [f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
             f"open_angle_degrees = {angle}"]
    if kind == "gate":
        props += ["start_angle_degrees = 35.0", "push_open_on_contact = true"]
    elif name == "Door_307":
        props += ["locked = true", "breachable = true", 'breach_flag = &"door_307_breached"',
                  f"first_locked_lines = {line_array('locked_0')}"]
    else:
        props += ["locked = true"]
    tail.append("\n".join([f'[node name="{name}" parent="Doors" instance=ExtResource("{DOOR}")]', *props, ""]))

tail.append('[node name="Signs" type="Node3D" parent="."]\n')
for i, (text, (x, y, z), yaw, size) in enumerate(labels):
    tail.append("\n".join([
        f'[node name="Sign{i:02d}" type="Label3D" parent="Signs"]',
        f"position = {v3(x, y, z)}", f"rotation = Vector3(0, {yaw:.6f}, 0)",
        "pixel_size = 0.004", f'text = "{text}"', f"font_size = {size}",
        "modulate = Color(0.85, 0.8, 0.65, 1)", ""]))

# Lights wired to the building power (off after the power cut).
tail.append('[node name="Lights" type="Node3D" parent="."]\n')
light_specs = [("LobbyLight", (4.5, 2.6, 4.5), 9.0, 1.6, True, True)]
for n in CORRIDOR_STOREYS:
    for lx in (6.0, 12.0, 18.0, 24.0):
        light_specs.append((f"Corridor{n}_{int(lx)}", (lx, n * 3 + 2.6, -0.8), 6.0, 1.0, n == 3 and lx == 24.0, False))
for n in STOREYS:
    light_specs.append((f"Landing{n}".replace("-", "B"), (1.5, n * 3 + 2.6, -0.8), 6.0, 0.9, False, False))
light_specs.append(("BasementHall", (12.0, -0.4, -2.0), 10.0, 1.2, True, False))
for name, (x, y, z), rng, energy, flicker, shadows in light_specs:
    tail.append("\n".join([
        f'[node name="{name}" type="OmniLight3D" parent="Lights"]',
        f"position = {v3(x, y, z)}", "light_color = Color(0.88, 1, 0.86, 1)",
        f"light_energy = {energy}", f"shadow_enabled = {'true' if shadows else 'false'}",
        f"omni_range = {rng}", f'script = ExtResource("{LIGHT}")',
        f"flicker = {'true' if flicker else 'false'}", ""]))
tail.append("\n".join([
    '[node name="StreetLamp" type="OmniLight3D" parent="Lights"]',
    f"position = {v3(12.0, 5.85, 15.3)}", "light_color = Color(1, 0.62, 0.3, 1)",  # above the post so it does not shadow the facade
    "light_energy = 2.2", "shadow_enabled = true", "omni_range = 22.0", ""]))

# Props.
tail.append('[node name="Props" type="Node3D" parent="."]\n')
tail.append("\n".join([
    f'[node name="LiftCallButton" parent="Props" instance=ExtResource("{BUTTON}")]',
    f"position = {v3(0.0, 1.25, -1.5)}", f"rotation = Vector3(0, {math.pi / 2:.6f}, 0)",
    f"press_lines = {line_array('lift_0', 'lift_1')}",
    f"lines_after_power_cut = {line_array('cut_0', 'cut_1', 'cut_2')}",
    'tutorial_after_power_cut = "Press {flashlight} for your phone flashlight"', "",
    f'[node name="Radio" parent="Props" instance=ExtResource("{RADIO}")]',
    f"position = {v3(26.3, 9.0, 3.2)}", "rotation = Vector3(0, -2.88, 0)",  # by the east wall, facing the door, clear of the walk to the bedroom
    'switched_off_flag = &"radio_switched_off"', "",
    f'[node name="Necklace" parent="Props" instance=ExtResource("{NECKLACE}")]',
    f"position = {v3(24.55, 9.0, 6.9)}", "rotation = Vector3(0, 0.6, 0)",
    f"lines_after_inspect = {line_array('neck_0', 'neck_1')}", ""]))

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

trigger("Arrival", (3.5, 1.2, 20.0), (6, 2.4, 3), [f"lines = {line_array('arrive_0', 'arrive_1')}"])
trigger("LobbyHello", (4.0, 1.2, 6.0), (6, 2.4, 2.5), [f"lines = {line_array('lobby_0', 'lobby_1')}"])
trigger("PowerCutStairs", (0.7, 1.0, -2.2), (1.4, 2.0, 1.0), [
    'set_flags = Array[StringName]([&"power_out"])',
    'blocking_flags = Array[StringName]([&"power_out"])',
    f"lines = {line_array('cut_0', 'cut_1', 'cut_2')}", "interrupt_dialogue = true",
    'tutorial_prompt = "Press {flashlight} for your phone flashlight"', "tutorial_duration = 5.0"])
trigger("Scream", (1.5, 7.6 + 1.2, (MID_Z0 + MID_Z1) / 2), (3.0, 2.4, 1.4), [
    'required_flags = Array[StringName]([&"power_out"])',
    'set_flags = Array[StringName]([&"heard_puja_scream", &"sprint_unlocked"])',
    'objective = "Get to apartment 307"', f"lines = {line_array('scream_0', 'scream_1', 'scream_2')}",
    "interrupt_dialogue = true", "hold_player_during_lines = true",
    'tutorial_prompt = "Hold {sprint} to sprint"', "tutorial_duration = 5.0", "delay = 0.2"])
trigger("DoorSounds307", (24.0, 10.2, -0.8), (5.0, 2.4, 1.6), [
    'required_flags = Array[StringName]([&"heard_puja_scream"])',
    'blocking_flags = Array[StringName]([&"door_307_breached"])', f"lines = {line_array('door_0')}"])

tail.append("\n".join([
    f'[node name="Player" parent="." instance=ExtResource("{PLAYER}")]',
    f"position = {v3(3.5, 0.0, 20.8)}", "",
    '[node name="PowerCutAudio" type="AudioStreamPlayer" parent="."]', 'bus = &"SFX"', ""]))

# Dialogue sub-resources.
for key, (text, speaker, duration, delay) in LINES.items():
    esc = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
    subs.append("\n".join([f'[sub_resource type="Resource" id="Line_{key}"]', f'script = ExtResource("{LINE}")',
                           f'speaker = "{esc(speaker)}"', f'text = "{esc(text)}"',
                           f"duration = {duration:g}", f"delay_before = {delay:g}", ""]))
subs.append("\n".join([
    '[sub_resource type="Environment" id="Env"]', "background_mode = 1", "background_color = Color(0.01, 0.012, 0.02, 1)",
    "ambient_light_source = 2", "ambient_light_color = Color(0.45, 0.5, 0.62, 1)", "ambient_light_energy = 0.05",
    "tonemap_mode = 3", "ssao_enabled = true", "glow_enabled = true",
    "volumetric_fog_enabled = true", "volumetric_fog_density = 0.015", ""]))

out = ["[gd_scene format=3]", ""]
for path, (kind, i) in ext.items():
    out.append(f'[ext_resource type="{kind}" path="{path}" id="{i}"]')
out.append("")
out += subs
out += ['[node name="Building" type="Node3D"]', f'script = ExtResource("{LEVEL_SCRIPT}")', "",
        '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]', 'environment = SubResource("Env")', ""]
out += nodes
out += tail
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(out), encoding="utf-8", newline="\n")
print(f"wrote {OUT.relative_to(ROOT)}: {sum(1 for n_ in nodes if 'CSGBox3D' in n_)} boxes, "
      f"{len(ramps)} ramps, {len(doors)} doors, {len(light_specs)} lights")
