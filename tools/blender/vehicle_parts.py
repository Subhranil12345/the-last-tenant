"""Shaped parts for the props kit's hero pieces: the parked two-wheelers of the
street (Motorcycle_Commuter, Scooter_Commuter) and Puja's necklace.

Owner, 3 Dec 2026: the first vehicles (boxes, stretched spheres and tubes)
"won't do", and no CC0 download fits (no CC0 Indian scooter or motorcycle
exists online), so they are remodelled here, part by part:

  * body panels (tank, seat, side panels, cowls, apron, headlamp shells) are
    lofted from superellipse cross-sections along a smooth (Catmull-Rom)
    spine, so they curve like pressed steel and moulded plastic;
  * wheels are turned on a lathe: tyre with sidewalls and a tread (a centre
    rib that touches the ground, staggered shoulder blocks), a channel rim,
    a drum or a disc, laced spokes or cast spokes;
  * springs are helices, pipes and cables follow paths, lenses bulge.

Paint and seat are the CC0 Poly Haven sets already in the library
(metal_paint_worn tinted per colour, fabric_rexine); metal, rubber, glass and
the lenses are plain library materials (assets/materials/kit/*.tres).

Blender axes as the rest of the kit: X = forward (front wheel at +X),
Y = across, Z = up, ground at Z 0. Each builder only adds geometry to the
Builder it is given; build_props_kit.py names, bounds and exports it.
"""
import math

from mathutils import Vector

TAU = 2.0 * math.pi
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# --- Geometry -----------------------------------------------------------------

def superellipse(centre, u, v, a, b_pos, b_neg=None, n=2.0, count=24, bend=None) -> list[Vector]:
    """Closed ring of `count` points round `centre` in the plane (u, v): half
    width `a` along u, `b_pos` / `b_neg` along +v / -v; n = 2 an ellipse,
    higher squarer. Point k = 0 is at +u, k = count/4 at +v, so with count a
    multiple of 4 the extremes are vertices. `bend(p, x, y)` may move a point
    (x, y: its position in the ring's own plane)."""
    c0, u, v = Vector(centre), Vector(u), Vector(v)
    b_neg = b_pos if b_neg is None else b_neg
    pts = []
    for k in range(count):
        t = TAU * k / count
        c, s = math.cos(t), math.sin(t)
        x = a * math.copysign(abs(c) ** (2.0 / n), c)
        y = (b_pos if s >= 0 else b_neg) * math.copysign(abs(s) ** (2.0 / n), s)
        p = c0 + u * x + v * y
        pts.append(bend(p, x, y) if bend else p)
    return pts


def loft(b, rings, mat: str, caps=(True, True), closed=False, smooth=True):
    """Skins rings of equal size into a tube, capped with a fan at each end
    (flat-shaded, so the cap reads as a face, not a dent). `closed` joins the
    last ring back to the first (a torus-like surface)."""
    bm = b.bm
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rows[0])
    faces = []
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for lo, hi in pairs:
        for k in range(n):
            faces.append(bm.faces.new((lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k])))
    for f in faces:
        f.smooth = smooth
    cap_faces = []
    if not closed:
        for row, on in ((rows[0], caps[0]), (rows[-1], caps[1])):
            if on:
                centre = bm.verts.new(sum((v.co for v in row), Vector()) / n)
                cap_faces += [bm.faces.new((row[k], row[(k + 1) % n], centre)) for k in range(n)]
    for f in cap_faces:
        f.smooth = False
    b._tag(faces + cap_faces, mat)
    return rows


def catmull(points, steps: int):
    """Catmull-Rom through tuples of numbers, `steps` samples per span."""
    if len(points) < 2 or steps <= 1:
        return [tuple(p) for p in points]
    ext = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * q1 + (-q0 + q2) * t + (2 * q0 - 5 * q1 + 4 * q2 - q3) * t2
                                    + (-q0 + 3 * q1 - 3 * q2 + q3) * t3)
                             for q0, q1, q2, q3 in zip(p0, p1, p2, p3)))
    out.append(tuple(points[-1]))
    return out


AXES = {"x": (Y, Z), "y": (X, Z), "z": (Y, X)}


def spine(b, stations, mat: str, axis: str = "x", count: int = 24, steps: int = 4, caps=(True, True), bend=None):
    """A smooth body lofted through stations (cx, cy, cz, a, b_up, b_down, n),
    rings square to `axis`: for "x" a = half width across (Y), b = up / down
    (Z); for "y" a = along X; for "z" a = across (Y), b = forward / back (X)."""
    u, v = AXES[axis]
    rings = [superellipse((cx, cy, cz), u, v, a, bu, bd, nn, count, bend)
             for cx, cy, cz, a, bu, bd, nn in catmull(stations, steps)]
    return loft(b, rings, mat, caps)


def lathe(b, centre, axis, profile, mat: str, segments: int = 24, closed=False, caps=(False, False),
          radius_fn=None, ref=None, smooth=True):
    """Surface of revolution about `axis` through `centre`. `profile`:
    (radius, height along the axis). `ref` = the direction of angle 0 (it
    turns toward axis x ref). `radius_fn(i, k, r)` may change the radius of
    profile point i at angle step k (a tyre's tread)."""
    axis = Vector(axis).normalized()
    p = Vector(ref) if ref is not None else (X if abs(axis.x) < 0.9 else Z)
    p = (p - axis * p.dot(axis)).normalized()
    q = axis.cross(p)
    c0 = Vector(centre)
    rings = []
    for i, (r, h) in enumerate(profile):
        ring = []
        for k in range(segments):
            t = TAU * k / segments
            rr = radius_fn(i, k, r) if radius_fn else r
            ring.append(c0 + axis * h + (p * math.cos(t) + q * math.sin(t)) * rr)
        rings.append(ring)
    return loft(b, rings, mat, caps=caps, closed=closed, smooth=smooth)


def helix(b, start, end, radius: float, turns: float, wire: float, mat: str, per_turn: int = 12, sides: int = 6):
    """Coil spring from `start` to `end` (shock absorbers)."""
    s, e = Vector(start), Vector(end)
    axis = (e - s).normalized()
    p = (X if abs(axis.x) < 0.9 else Z)
    p = (p - axis * p.dot(axis)).normalized()
    q = axis.cross(p)
    n = int(turns * per_turn)
    pts = [s + (e - s) * (i / n) + (p * math.cos(TAU * turns * i / n) + q * math.sin(TAU * turns * i / n)) * radius
           for i in range(n + 1)]
    b.tube(pts, wire, mat, sides)


def arc_shell(b, centre, radius: float, a0: float, a1: float, half_w: float, thick: float, mat: str,
              steps: int = 14, curl: float = 0.0, y: float = 0.0):
    """Mudguard: a strip curving round an axle along Y at `centre` (x, z),
    from angle a0 to a1 (degrees; 0 = +X, 90 = up), its edges curling `curl`
    toward the wheel."""
    rings = []
    for i in range(steps + 1):
        ang = math.radians(a0 + (a1 - a0) * i / steps)
        radial = Vector((math.cos(ang), 0.0, math.sin(ang)))
        c = Vector((centre[0], y, centre[1])) + radial * radius

        def bend(pt, xx, _yy, radial=radial):
            return pt - radial * curl * (xx / half_w) ** 2

        rings.append(superellipse(c, Y, radial, half_w, thick / 2, thick / 2, 6.0, 16, bend))
    loft(b, rings, mat)


def tyre(b, centre, outer: float, half_h: float, half_w: float, mat: str = "tyre_rubber",
         segments: int = 48, tread: float = 0.0035):
    """Tyre on an axle along Y. The centre rib is never grooved, so the tyre
    touches the ground (and its bounds) at a vertex: `outer` exactly."""
    prof = []
    rows = 16
    for j in range(rows):
        t = TAU * j / rows
        c, s = math.cos(t), math.sin(t)
        prof.append((outer - half_h + half_h * math.copysign(abs(c) ** (2 / 2.8), c),
                     half_w * math.copysign(abs(s) ** (2 / 2.8), s)))

    def grooves(i, k, r):
        if i in (1, rows - 1) and k % 4 in (0, 1):
            return r - tread
        if i in (2, rows - 2) and k % 4 in (2, 3):
            return r - tread * 0.7
        return r

    lathe(b, centre, Y, prof, mat, segments, closed=True, radius_fn=grooves, ref=X)


# --- Shared vehicle parts --------------------------------------------------------

def lens(b, centre, normal, a: float, bb: float, depth: float, mat: str, n: float = 2.6, count: int = 24, up=Z):
    """A lamp lens bulging `depth` out along `normal` from a ring a x bb."""
    nrm = Vector(normal).normalized()
    u = Vector(up).cross(nrm).normalized()
    v = nrm.cross(u)
    c = Vector(centre)
    rings = [superellipse(c + nrm * depth * f, u, v, a * s, bb * s, bb * s, n, count)
             for f, s in ((0.0, 1.0), (0.55, 0.9), (0.9, 0.62), (1.0, 0.3))]
    loft(b, rings, mat, caps=(True, True))


def indicator(b, root, tip, lens_r: float, mat_stalk: str = "vehicle_black_matte",
              mat_lens: str = "lamp_indicator_amber"):
    """Turn signal on a stalk: stalk from `root` to `tip`, amber lens body there."""
    r, t = Vector(root), Vector(tip)
    b.tube([r, t], 0.0065, mat_stalk, 8)
    d = (t - r).normalized()
    spine_pts = [t - d * 0.004, t + d * lens_r * 0.9, t + d * lens_r * 1.9]
    u = Z if abs(d.z) < 0.9 else X
    u = (u - d * u.dot(d)).normalized()
    v = d.cross(u)
    rings = [superellipse(p, v, u, rad, rad * 0.8, rad * 0.8, 2.4, 16)
             for p, rad in zip(spine_pts, (lens_r * 0.75, lens_r, lens_r * 0.7))]
    loft(b, rings, mat_lens)


def mirror(b, stalk_root, centre, a: float, bb: float, n: float, glass_side: Vector):
    """Rear-view mirror: stalk, a housing with its top vertex at centre.z + bb,
    the glass on the rider's side."""
    c = Vector(centre)
    g = Vector(glass_side).normalized()
    foot = c - Z * (bb * 0.8) - g * 0.008              # into the housing's lower edge, behind the glass
    root = Vector(stalk_root)
    b.tube([root, root + (foot - root) * 0.55 + Vector((0, 0, 0.01)), foot], 0.0055, "chrome", 6)
    rings = [superellipse(c - g * d, Y, Z, a * s, bb * s, bb * s, n, 24)
             for d, s in ((0.022, 0.55), (0.012, 0.9), (0.0, 1.0), (-0.004, 1.0))]
    loft(b, rings, "vehicle_black_matte")
    glass = [superellipse(c + g * d, Y, Z, a * s, bb * s, bb * s, n, 24) for d, s in ((-0.002, 0.9), (0.0045, 0.9))]
    loft(b, glass, "lamp_off_glass")


def grip(b, x: float, z: float, y_in: float, y_out: float, radius: float = 0.017):
    """Rubber grip from y_in to y_out with a flange at the inner end; its end
    face lies exactly on y_out (the bounds)."""
    s = 1.0 if y_out > 0 else -1.0
    b.tube([(x, y_in, z), (x, y_in + s * 0.006, z)], radius * 1.45, "tyre_rubber", 16)
    prof = [(radius * 0.96, y_in + s * 0.004)]
    steps = 8
    for i in range(1, steps):
        prof.append((radius * (1.0 if i % 2 else 0.93), y_in + s * 0.004 + (y_out - y_in - s * 0.004) * i / steps))
    prof.append((radius * 0.97, y_out))
    lathe(b, (x, 0.0, z), Y, prof, "tyre_rubber", 16, caps=(False, True), ref=X)


def lever(b, pivot, tip_y: float, s: float):
    """Brake / clutch lever in front of a grip."""
    px, py, pz = pivot
    b.box((px - 0.012, py - 0.012, pz - 0.012), (px + 0.018, py + 0.012, pz + 0.012), "engine_alloy")
    b.tube([(px + 0.012, py, pz), (px + 0.045, py + s * 0.03, pz - 0.003), (px + 0.05, tip_y, pz - 0.008)],
           0.006, "engine_alloy", 6, section=(1.0, 0.55))


def centre_stand(b, pivot_x: float, pivot_z: float, foot_x: float, half_track: float):
    """Centre stand, down: two legs, cross tube, feet on the ground (Z 0)."""
    for s in (-1, 1):
        b.tube([(pivot_x, s * (half_track - 0.03), pivot_z), (foot_x, s * half_track, 0.03),
                (foot_x - 0.005, s * half_track, 0.012)], 0.011, "vehicle_black_matte", 8)
        b.box((foot_x - 0.03, s * half_track - 0.025, 0.001), (foot_x + 0.025, s * half_track + 0.025, 0.013),
              "vehicle_black_matte")
    b.tube([(pivot_x, -(half_track - 0.03), pivot_z), (pivot_x, half_track - 0.03, pivot_z)], 0.012,
           "vehicle_black_matte", 8)
    b.tube([(foot_x + 0.04, -half_track + 0.01, 0.06), (foot_x + 0.04, half_track - 0.01, 0.06)], 0.009,
           "vehicle_black_matte", 8)


def number_plate(b, x_back: float, z0: float, z1: float, half_w: float):
    """Blank plate; its back face is the piece's rear bound."""
    b.box((x_back, -half_w, z0), (x_back + 0.004, half_w, z1), "number_plate_blank")
    b.box((x_back + 0.002, -half_w + 0.006, z0 + 0.006), (x_back + 0.012, half_w - 0.006, z1 - 0.006),
          "vehicle_black_matte")


# --- Motorcycle --------------------------------------------------------------------
# A 100-125 cc commuter motorcycle (~1.98 x 0.72 x 1.06 m), generic and
# unbadged: 18" spoked wheels with drum brakes, telescopic fork with rubber
# gaiters, a headlamp nacelle with a small visor, round mirrors, a tear-drop
# tank, a long flat seat, a forward-inclined finned single, an upswept
# silencer, twin rear shocks, a chain guard, centre stand down.

def spoked_wheel(b, x: float, R: float, brake_side: float):
    c = Vector((x, 0.0, R))
    tyre(b, c, R, 0.036, 0.038)
    rim = [(0.2350, -0.028), (0.2290, -0.026), (0.2240, -0.017), (0.2180, -0.010), (0.2150, 0.0),
           (0.2180, 0.010), (0.2240, 0.017), (0.2290, 0.026), (0.2350, 0.028), (0.2335, 0.031),
           (0.2230, 0.026), (0.2120, 0.012), (0.2090, 0.0), (0.2120, -0.012), (0.2230, -0.026), (0.2335, -0.031)]
    lathe(b, c, Y, rim, "chrome", 48, closed=True, ref=X)
    sb = brake_side
    hub = [(0.022, -0.072 * sb), (0.064, -0.070 * sb), (0.078, -0.058 * sb), (0.082, -0.040 * sb),
           (0.064, -0.034 * sb), (0.044, -0.026 * sb), (0.040, 0.0), (0.044, 0.030 * sb), (0.060, 0.042 * sb),
           (0.064, 0.050 * sb), (0.040, 0.058 * sb), (0.022, 0.062 * sb)]
    lathe(b, c, Y, hub, "engine_alloy", 24, closed=True, ref=X)
    lathe(b, c, Y, [(0.0205, -0.085), (0.0205, 0.085)], "chrome", 8, caps=(True, True), ref=X)       # axle
    for s in (-1, 1):
        lathe(b, c + Y * s * 0.083, Y, [(0.012, -0.004), (0.012, 0.004)], "chrome", 6, caps=(True, True), ref=X)
    # 36 spokes, 18 from each flange, crossing (tangential lacing).
    for s in (-1, 1):
        for k in range(18):
            a = TAU * (k + (0.5 if s > 0 else 0.0)) / 18
            lead = 0.42 if k % 2 else -0.42
            hub_pt = c + Y * (s * 0.044) + (X * math.cos(a) - Z * math.sin(a)) * 0.056
            rim_pt = c + Y * (s * 0.007) + (X * math.cos(a + lead) - Z * math.sin(a + lead)) * 0.2125
            b.tube([hub_pt, rim_pt], 0.0017, "chrome", 4)


def motorcycle(b):
    R, fx, rx = 0.30, 0.69, -0.54                     # wheelbase 1.23 m
    paint = "vehicle_paint_red"
    spoked_wheel(b, fx, R, -1.0)
    spoked_wheel(b, rx, R, 1.0)

    # Front end. Steering axis raked 25 degrees; fork tubes 0.15 m apart.
    rake = Vector((-math.sin(math.radians(25)), 0.0, math.cos(math.radians(25))))
    axle_f = Vector((fx, 0.0, R))
    back = Vector((-rake.z, 0.0, rake.x))             # perpendicular to the steering axis, back and down
    for s in (-1, 1):
        side = Y * (s * 0.075)
        b.tube([axle_f + side + rake * -0.01, axle_f + side + rake * 0.25], 0.024, "engine_alloy", 14)   # slider
        b.box(tuple(axle_f + side + Vector((-0.02, -0.012, -0.03))), tuple(axle_f + side + Vector((0.02, 0.012, 0.02))),
              "engine_alloy")                                                                            # axle lug
        for g in range(6):                                                                               # gaiter
            p = axle_f + side + rake * (0.26 + 0.02 * g)
            b.tube([p, p + rake * 0.02], 0.026 if g % 2 else 0.021, "tyre_rubber", 12)
        b.tube([axle_f + side + rake * 0.38, axle_f + side + rake * 0.64], 0.017, "chrome", 12)          # stanchion
    bottom_yoke, top_yoke = axle_f + rake * 0.47, axle_f + rake * 0.62
    for yoke, h in ((bottom_yoke, 0.022), (top_yoke, 0.018)):
        spine(b, [(yoke.x - 0.02, 0.0, yoke.z, 0.105, h / 2, h / 2, 3.5), (yoke.x + 0.02, 0.0, yoke.z, 0.105, h / 2, h / 2, 3.5)],
              "vehicle_black_matte", "x", 16, 1)
    head_lo, head_hi = axle_f + rake * 0.44 + back * 0.04, axle_f + rake * 0.66 + back * 0.04
    b.tube([head_lo, head_hi], 0.032, "vehicle_black_matte", 14)                                         # head tube
    arc_shell(b, (fx, R), 0.335, 32, 150, 0.052, 0.004, paint, 16, curl=0.016)                           # front mudguard
    for s in (-1, 1):
        b.tube([(fx + 0.015, s * 0.072, R + 0.02), (fx - 0.02, s * 0.06, R + 0.30)], 0.0045, "chrome", 6)     # stays

    # Headlamp nacelle with lens, chrome bezel and visor; front indicators.
    nac = [(0.47, 0.0, 0.83, 0.075, 0.07, 0.065, 3.0), (0.52, 0.0, 0.835, 0.10, 0.08, 0.072, 3.2),
           (0.565, 0.0, 0.84, 0.098, 0.078, 0.07, 3.2), (0.575, 0.0, 0.84, 0.094, 0.074, 0.066, 3.2)]
    spine(b, nac, paint, "x", 32, 3, caps=(True, False))
    bezel = [superellipse((0.574 + d, 0.0, 0.84), Y, Z, a, a * 0.75, a * 0.71, 3.2, 32)
             for d, a in ((0.0, 0.094), (0.006, 0.092), (0.006, 0.083), (0.0, 0.081))]
    loft(b, bezel, "chrome", caps=(False, False))
    lens(b, (0.576, 0.0, 0.84), X, 0.081, 0.058, 0.014, "lamp_off_glass", 3.2, 32)
    spine(b, [(0.50, 0.0, 0.925, 0.07, 0.004, 0.004, 2.6), (0.545, 0.0, 0.918, 0.085, 0.004, 0.004, 2.6),
              (0.585, 0.0, 0.905, 0.07, 0.004, 0.004, 2.6)], "vehicle_black_matte", "x", 20, 3)        # visor
    for s in (-1, 1):
        indicator(b, (0.52, s * 0.085, 0.80), (0.53, s * 0.135, 0.805), 0.022)
    lathe(b, (0.505, 0.0, 0.74), X, [(0.045, -0.012), (0.048, 0.0), (0.04, 0.012)], "vehicle_black_matte", 20,
          caps=(True, True))                                                                             # horn

    # Speedometer pod on the top yoke, tilted to the rider.
    tilt = Vector((-0.55, 0.0, 0.835)).normalized()
    pod = top_yoke + Vector((0.035, 0.0, 0.06))
    lathe(b, pod, tilt, [(0.040, -0.035), (0.050, -0.02), (0.052, 0.012), (0.049, 0.018)], "vehicle_black_matte", 24,
          caps=(True, False))
    lathe(b, pod, tilt, [(0.048, 0.016), (0.044, 0.021), (0.02, 0.024)], "lamp_off_glass", 24, caps=(False, True))

    # Handlebar, risers, switches, levers, grips, mirrors (top at Z 1.06).
    bar_x, bar_z = 0.40, 0.99
    for s in (-1, 1):
        b.tube([top_yoke + Y * (s * 0.04) + Vector((0, 0, 0.008)), Vector((0.42, s * 0.04, 0.955))], 0.016,
               "vehicle_black_matte", 10)
    bar = [(bar_x, -0.33, bar_z), (0.405, -0.22, 0.985), (0.42, -0.10, 0.962), (0.425, 0.0, 0.957),
           (0.42, 0.10, 0.962), (0.405, 0.22, 0.985), (bar_x, 0.33, bar_z)]
    b.tube(bar, 0.011, "chrome", 10)
    for s in (-1, 1):
        grip(b, bar_x, bar_z, s * 0.245, s * 0.36)
        spine(b, [(bar_x, s * 0.205, bar_z, 0.028, 0.022, 0.02, 3.0), (bar_x, s * 0.23, bar_z, 0.026, 0.02, 0.018, 3.0)],
              "vehicle_black_matte", "y", 16, 1)                                                          # switch box
        lever(b, (bar_x + 0.01, s * 0.215, bar_z + 0.005), s * 0.335, s)
        mirror(b, (bar_x - 0.005, s * 0.19, bar_z + 0.012), (0.365, s * 0.265, 1.06 - 0.045), 0.06, 0.045, 2.0, -X)
    b.tube([(0.41, 0.215, 0.99), (0.36, 0.17, 0.93), (0.30, 0.13, 0.80), (0.24, 0.11, 0.60), (0.20, 0.11, 0.48)],
           0.004, "vehicle_black_matte", 6)                                                               # clutch cable
    b.tube([(0.41, -0.215, 0.99), (0.37, -0.15, 0.92), (0.47, -0.1, 0.75), (0.60, -0.085, 0.45), (0.67, -0.08, 0.34)],
           0.004, "vehicle_black_matte", 6)                                                               # front brake cable

    # Frame: backbone under the tank, down tube, rear subframe.
    b.tube([head_hi + Vector((-0.01, 0, -0.03)), Vector((0.25, 0, 0.78)), Vector((0.05, 0, 0.72)),
            Vector((-0.12, 0, 0.62))], 0.026, "vehicle_black_matte", 12)
    b.tube([head_lo + Vector((-0.01, 0, 0.02)), Vector((0.38, 0, 0.56)), Vector((0.33, 0, 0.40))], 0.024,
           "vehicle_black_matte", 12)
    for s in (-1, 1):
        b.tube([(-0.05, s * 0.07, 0.64), (-0.40, s * 0.09, 0.71), (-0.78, s * 0.075, 0.73)], 0.013,
               "vehicle_black_matte", 8)
        b.tube([(-0.15, s * 0.09, 0.42), (-0.30, s * 0.10, 0.55), (-0.44, s * 0.09, 0.70)], 0.012,
               "vehicle_black_matte", 8)

    # Tank (tear-drop, knee recesses), fuel cap, rubber knee pads.
    tank = [(0.41, 0.0, 0.835, 0.055, 0.03, 0.04, 2.4), (0.37, 0.0, 0.86, 0.11, 0.052, 0.07, 2.6),
            (0.28, 0.0, 0.88, 0.152, 0.062, 0.10, 2.8), (0.16, 0.0, 0.872, 0.158, 0.062, 0.11, 2.8),
            (0.06, 0.0, 0.845, 0.118, 0.052, 0.09, 2.6), (0.015, 0.0, 0.825, 0.07, 0.036, 0.06, 2.4)]
    spine(b, tank, paint, "x", 32, 4)
    lathe(b, (0.24, 0.0, 0.94), Z, [(0.036, -0.004), (0.036, 0.006), (0.03, 0.011), (0.012, 0.013)], "chrome", 20,
          caps=(False, True))
    for s in (-1, 1):
        spine(b, [(0.15, s * 0.152, 0.83, 0.008, 0.035, 0.035, 3.0), (0.07, s * 0.122, 0.82, 0.008, 0.032, 0.03, 3.0)],
              "tyre_rubber", "x", 16, 3)

    # Seat (long, flat, stitched seam band), side panels, tail cowl, tail lamp.
    seat = [(0.035, 0.0, 0.835, 0.08, 0.028, 0.03, 3.0), (-0.05, 0.0, 0.852, 0.128, 0.045, 0.04, 3.2),
            (-0.30, 0.0, 0.862, 0.136, 0.05, 0.045, 3.2), (-0.55, 0.0, 0.862, 0.122, 0.046, 0.04, 3.2),
            (-0.665, 0.0, 0.857, 0.085, 0.034, 0.03, 3.0)]
    spine(b, seat, "vehicle_seat_black", "x", 32, 4)
    spine(b, [(0.01, 0.0, 0.808, 0.07, 0.012, 0.012, 3.0), (-0.32, 0.0, 0.812, 0.141, 0.012, 0.012, 3.4),
              (-0.66, 0.0, 0.822, 0.09, 0.012, 0.012, 3.0)], "vehicle_black_matte", "x", 24, 4)          # seat pan
    side = [(-0.02, 0.0, 0.645, 0.085, 0.055, 0.055, 3.2), (-0.12, 0.0, 0.665, 0.118, 0.075, 0.08, 3.4),
            (-0.25, 0.0, 0.685, 0.108, 0.06, 0.07, 3.4), (-0.33, 0.0, 0.705, 0.07, 0.04, 0.04, 3.0)]
    spine(b, side, paint, "x", 24, 3)
    tail = [(-0.40, 0.0, 0.765, 0.10, 0.04, 0.05, 3.0), (-0.60, 0.0, 0.775, 0.09, 0.038, 0.045, 3.0),
            (-0.79, 0.0, 0.785, 0.07, 0.034, 0.036, 2.8), (-0.895, 0.0, 0.785, 0.05, 0.03, 0.03, 2.6)]
    spine(b, tail, paint, "x", 24, 4)
    lens(b, (-0.9, 0.0, 0.785), -X, 0.046, 0.026, 0.03, "lamp_tail_red", 2.6, 24)
    for s in (-1, 1):
        indicator(b, (-0.84, s * 0.05, 0.76), (-0.85, s * 0.135, 0.755), 0.02)
    b.tube([(-0.44, -0.135, 0.835), (-0.70, -0.148, 0.84), (-0.79, 0.0, 0.85), (-0.70, 0.148, 0.84),
            (-0.44, 0.135, 0.835)], 0.0115, "chrome", 10)                                                # grab rail
    for s in (-1, 1):
        b.tube([(-0.44, s * 0.135, 0.835), (-0.42, s * 0.115, 0.74)], 0.0115, "chrome", 10)

    # Rear mudguard, plate bracket, plate (rear bound X -0.99).
    arc_shell(b, (rx, R), 0.335, 62, 168, 0.058, 0.004, "vehicle_black_matte", 16, curl=0.014)
    spine(b, [(-0.80, 0.0, 0.735, 0.06, 0.004, 0.004, 4.0), (-0.90, 0.0, 0.70, 0.07, 0.004, 0.004, 4.0),
              (-0.965, 0.0, 0.64, 0.085, 0.004, 0.004, 4.0), (-0.975, 0.0, 0.615, 0.088, 0.004, 0.004, 4.0)],
          "vehicle_black_matte", "x", 16, 3)                                                             # plate hanger
    number_plate(b, -0.99, 0.50, 0.62, 0.09)

    # Engine: crankcase, side covers, inclined finned cylinder and head,
    # carburettor and air box, kick-start and gear levers.
    case = [(0.0, -0.105, 0.36, 0.16, 0.10, 0.10, 3.0), (0.0, 0.0, 0.365, 0.175, 0.11, 0.105, 3.2),
            (0.0, 0.105, 0.36, 0.16, 0.10, 0.10, 3.0)]
    spine(b, case, "engine_alloy", "y", 32, 2)
    lathe(b, (0.03, -0.10, 0.345), -Y, [(0.105, 0.0), (0.104, 0.022), (0.094, 0.036), (0.06, 0.042)],
          "engine_alloy", 32, caps=(False, True), ref=X)                                                 # clutch cover
    lathe(b, (-0.04, 0.10, 0.37), Y, [(0.085, 0.0), (0.084, 0.02), (0.07, 0.032), (0.04, 0.036)],
          "engine_alloy", 32, caps=(False, True), ref=X)                                                 # magneto cover
    cyl_axis = Vector((math.sin(math.radians(62)), 0.0, math.cos(math.radians(62))))
    across = Vector((cyl_axis.z, 0.0, -cyl_axis.x)) * -1.0
    base = Vector((0.10, 0.0, 0.43))
    b.tube([base, base + cyl_axis * 0.19], 0.045, "engine_alloy", 16)
    for i in range(8):
        c = base + cyl_axis * (0.03 + 0.017 * i)
        ring_a, ring_b = (superellipse(c + cyl_axis * d, Y, across, 0.082, 0.072, 0.072, 3.6, 24) for d in (-0.0028, 0.0028))
        loft(b, [ring_a, ring_b], "engine_alloy")
    head = base + cyl_axis * 0.185
    loft(b, [superellipse(head + cyl_axis * d, Y, across, a, h, h, 3.4, 24)
             for d, a, h in ((-0.03, 0.088, 0.078), (0.02, 0.09, 0.08), (0.035, 0.07, 0.06))], "engine_alloy")
    b.tube([head + cyl_axis * 0.03 + Y * 0.03, head + cyl_axis * 0.055 + Y * 0.05], 0.009, "vehicle_black_matte", 8)
    b.tube([head + cyl_axis * 0.05 + Y * 0.05, Vector((0.30, 0.09, 0.70)), Vector((0.30, 0.03, 0.78))], 0.0035,
           "vehicle_black_matte", 6)                                                                     # HT lead
    b.tube([(0.02, 0.0, 0.52), (-0.06, 0.0, 0.55)], 0.03, "engine_alloy", 14)                            # carburettor
    b.tube([(-0.06, 0.0, 0.55), (-0.13, 0.0, 0.58)], 0.028, "tyre_rubber", 14)                           # air hose
    b.tube([(-0.02, -0.14, 0.33), (-0.08, -0.17, 0.30), (-0.20, -0.17, 0.42)], 0.011, "chrome", 8)        # kick lever
    b.tube([(-0.20, -0.17, 0.42), (-0.20, -0.21, 0.42)], 0.012, "tyre_rubber", 8)
    b.tube([(0.03, 0.13, 0.36), (0.10, 0.15, 0.32), (0.16, 0.16, 0.33)], 0.008, "vehicle_black_matte", 8)  # gear lever
    b.tube([(-0.02, -0.12, 0.30), (0.12, -0.16, 0.30), (0.17, -0.17, 0.32)], 0.008, "vehicle_black_matte", 8)  # brake pedal

    # Exhaust: header off the head, round under the engine, upswept silencer
    # with a black heat shield and an end cap.
    port = head - across * 0.07                       # exhaust port: the lower, forward side of the head
    b.tube([port, port - across * 0.05 + Vector((0.02, -0.02, -0.02)), Vector((0.26, -0.07, 0.24)),
            Vector((0.12, -0.13, 0.19)), Vector((-0.08, -0.155, 0.22)), Vector((-0.24, -0.17, 0.29))], 0.019, "chrome", 12)
    sil_dir = Vector((-0.53, 0.0, 0.075)).normalized()
    sil = [(0.022, 0.0), (0.045, 0.05), (0.054, 0.10), (0.056, 0.14), (0.056, 0.43), (0.052, 0.48), (0.04, 0.515)]
    lathe(b, (-0.24, -0.17, 0.29), sil_dir, sil, "chrome", 24, caps=(False, False))
    lathe(b, (-0.24, -0.17, 0.29), sil_dir, [(0.04, 0.513), (0.022, 0.522), (0.016, 0.523)], "vehicle_black_matte",
          24, caps=(False, True))

    # Swing arm, chain and sprockets, chain guard, rear drum's torque arm.
    for s in (-1, 1):
        b.tube([(-0.12, s * 0.095, 0.37), (rx + 0.02, s * 0.095, R + 0.01)], 0.017, "vehicle_black_matte", 4,
               up=(0, 0, 1), section=(1.0, 1.5))
    lathe(b, (-0.05, 0.115, 0.34), Y, [(0.04, -0.003), (0.04, 0.003)], "vehicle_black_matte", 16, caps=(True, True), ref=X)
    lathe(b, (rx, 0.115, R), Y, [(0.098, -0.003), (0.098, 0.003)], "engine_alloy", 32, caps=(True, True), ref=X)
    chain = []
    for i in range(17):
        a = math.radians(90 + 180 * i / 16)
        chain.append(Vector((rx + 0.102 * math.cos(a), 0.115, R + 0.102 * math.sin(a))))
    for i in range(9):
        a = math.radians(270 + 180 * i / 8)
        chain.append(Vector((-0.05 + 0.044 * math.cos(a), 0.115, 0.34 + 0.044 * math.sin(a))))
    chain.append(chain[0] + Vector((0.012, 0.0, 0.0)))   # top run back to the rear sprocket (ends 1 cm apart)
    b.tube(chain, 0.0055, "vehicle_black_matte", 4, up=(0, 1, 0), section=(1.0, 0.6))
    spine(b, [(-0.02, 0.118, 0.395, 0.022, 0.012, 0.03, 3.0), (-0.30, 0.118, 0.40, 0.024, 0.012, 0.05, 3.0),
              (-0.50, 0.118, 0.405, 0.024, 0.012, 0.05, 3.0), (-0.60, 0.118, 0.40, 0.02, 0.01, 0.03, 3.0)],
          "vehicle_black_matte", "x", 16, 3)
    b.tube([(rx + 0.02, -0.09, R - 0.02), (-0.30, -0.10, 0.30)], 0.008, "vehicle_black_matte", 6)

    # Twin rear shocks: chrome springs over black dampers, eyes at both ends.
    for s in (-1, 1):
        lo, hi = Vector((rx + 0.06, s * 0.13, R + 0.04)), Vector((-0.45, s * 0.13, 0.70))
        b.tube([lo, hi], 0.014, "vehicle_black_matte", 10)
        b.tube([lo + (hi - lo) * 0.45, hi - (hi - lo) * 0.05], 0.024, "vehicle_black_matte", 12)
        helix(b, lo + (hi - lo) * 0.08, lo + (hi - lo) * 0.72, 0.028, 8.0, 0.0045, "chrome", 12, 6)
        for end in (lo, hi):
            lathe(b, end, Y, [(0.016, -0.012), (0.016, 0.012)], "vehicle_black_matte", 12, caps=(True, True), ref=X)

    # Footrests (rider and pillion), centre stand down, side stand up.
    for s in (-1, 1):
        b.tube([(0.03, s * 0.10, 0.30), (0.03, s * 0.15, 0.30)], 0.01, "vehicle_black_matte", 8)
        lathe(b, (0.03, s * 0.20, 0.30), Y, [(0.018, -0.05), (0.02, -0.04), (0.02, 0.04), (0.018, 0.05)],
              "tyre_rubber", 12, caps=(True, True), ref=X)
        b.tube([(-0.30, s * 0.10, 0.42), (-0.32, s * 0.15, 0.40)], 0.009, "vehicle_black_matte", 8)
        lathe(b, (-0.33, s * 0.185, 0.395), Y, [(0.015, -0.035), (0.017, -0.028), (0.017, 0.028), (0.015, 0.035)],
              "tyre_rubber", 12, caps=(True, True), ref=X)
    centre_stand(b, -0.15, 0.27, -0.24, 0.16)
    b.tube([(-0.05, 0.10, 0.27), (-0.30, 0.13, 0.25)], 0.01, "vehicle_black_matte", 8)


# --- Scooter -----------------------------------------------------------------------
# A 110 cc step-through scooter (~1.76 x 0.70 x 1.15 m), generic and
# unbadged: tall curved front apron, headlamp in the handlebar cover,
# floorboard with a rubber mat, the long body cowl under the seat, 10" cast
# wheels, CVT case and shock on the +Y side, silencer on -Y, centre stand down.

def cast_wheel(b, x: float, R: float, disc_side: float = 0.0):
    c = Vector((x, 0.0, R))
    tyre(b, c, R, 0.048, 0.045)
    rim_r = R - 0.096
    rim = [(rim_r + 0.008, -0.034), (rim_r + 0.002, -0.032), (rim_r - 0.004, -0.024), (rim_r - 0.008, 0.0),
           (rim_r - 0.004, 0.024), (rim_r + 0.002, 0.032), (rim_r + 0.008, 0.034), (rim_r + 0.006, 0.037),
           (rim_r - 0.006, 0.03), (rim_r - 0.013, 0.0), (rim_r - 0.006, -0.03), (rim_r + 0.006, -0.037)]
    lathe(b, c, Y, rim, "engine_alloy", 40, closed=True, ref=X)
    lathe(b, c, Y, [(0.022, -0.05), (0.042, -0.045), (0.048, -0.02), (0.048, 0.02), (0.042, 0.045), (0.022, 0.05)],
          "engine_alloy", 20, caps=(True, True), ref=X)
    for k in range(5):                                       # five cast spokes, slightly swept
        a = TAU * k / 5 + 0.3
        p0 = c + (X * math.cos(a) - Z * math.sin(a)) * 0.044
        pm = c + (X * math.cos(a + 0.12) - Z * math.sin(a + 0.12)) * 0.085
        p1 = c + (X * math.cos(a + 0.2) - Z * math.sin(a + 0.2)) * (rim_r - 0.01)
        b.tube([p0, pm, p1], 0.011, "engine_alloy", 6, up=(0, 1, 0), section=(1.5, 0.7))
    lathe(b, c, Y, [(0.016, -0.06), (0.016, 0.06)], "chrome", 8, caps=(True, True), ref=X)
    if disc_side:
        lathe(b, c + Y * disc_side * 0.04, Y, [(0.095, -0.002), (0.095, 0.002)], "chrome", 32, caps=(True, True), ref=X)
        b.box((x + 0.05, disc_side * 0.032, R + 0.05), (x + 0.1, disc_side * 0.056, R + 0.11), "vehicle_black_matte")


def scooter(b):
    R, fx, rx = 0.225, 0.655, -0.585                  # wheelbase 1.24 m
    paint = "vehicle_paint_blue"
    cast_wheel(b, fx, R, -1.0)
    cast_wheel(b, rx, R)
    lathe(b, (rx, 0.0, R), Y, [(0.07, -0.05), (0.075, -0.035), (0.075, -0.02), (0.06, -0.015)], "engine_alloy", 20,
          caps=(False, True), ref=X)                                                                     # rear drum

    # Front fork and mudguard.
    rake = Vector((-math.sin(math.radians(24)), 0.0, math.cos(math.radians(24))))
    axle_f = Vector((fx, 0.0, R))
    for s in (-1, 1):
        side = Y * (s * 0.068)
        b.tube([axle_f + side + rake * -0.012, axle_f + side + rake * 0.24], 0.022, "engine_alloy", 12)
        b.tube([axle_f + side + rake * 0.24, axle_f + side + rake * 0.42], 0.016, "chrome", 12)
    b.tube([axle_f + rake * 0.42, axle_f + rake * 0.75], 0.03, "vehicle_black_matte", 12)                # steering stem
    arc_shell(b, (fx, R), 0.262, 37, 158, 0.072, 0.005, paint, 16, curl=0.025)
    spine(b, [(fx - 0.04, 0.0, R + 0.24, 0.07, 0.02, 0.02, 3.0), (fx - 0.1, 0.0, R + 0.29, 0.06, 0.02, 0.02, 3.0)],
          paint, "x", 16, 2)                                                                             # fender to fork

    # Apron (front leg shield): tall, curving back at its sides, nose ridge.
    def apron(x_at, z0: float, z1: float, width, thick: float, bend_k: float, mat: str, nose: float):
        rings = []
        steps = 10
        for i in range(steps + 1):
            z = z0 + (z1 - z0) * i / steps
            w = width(z)
            cx = x_at(z)

            def bend(p, xx, _yy, w=w):
                return p - X * (bend_k * xx * xx) + X * nose * max(0.0, 1.0 - abs(xx) / (0.35 * w))

            rings.append(superellipse((cx, 0.0, z), Y, X, w, thick / 2, thick / 2, 4.0, 32, bend))
        loft(b, rings, mat)

    def front_x(z):
        return 0.505 - 0.24 * (z - 0.30)

    def front_w(z):
        return 0.20 + 0.03 * math.sin(math.pi * (z - 0.30) / 0.7) - 0.09 * max(0.0, (z - 0.72) / 0.2)

    apron(front_x, 0.30, 0.92, front_w, 0.05, 2.0, paint, 0.012)
    apron(lambda z: front_x(z) - 0.045, 0.32, 0.88, lambda z: front_w(z) - 0.03, 0.05, 2.0, "vehicle_black_matte", 0.0)
    b.tube([(front_x(0.55) + 0.04, 0.0, 0.55), (front_x(0.70) + 0.035, 0.0, 0.70), (front_x(0.84) + 0.028, 0.0, 0.84)],
           0.012, "chrome", 8, section=(1.0, 0.45))                                                      # nose garnish
    for s in (-1, 1):
        lens(b, (front_x(0.80) - 0.04 * 0.04, s * 0.115, 0.80), Vector((1.0, s * 0.5, 0.15)), 0.03, 0.018, 0.01,
             "lamp_indicator_amber", 2.6, 16)

    # Floorboard with its rubber mat; the frame under it.
    floor = [(0.47, 0.0, 0.29, 0.15, 0.03, 0.03, 4.0), (0.40, 0.0, 0.29, 0.17, 0.03, 0.03, 4.0), (0.25, 0.0, 0.285, 0.19, 0.03, 0.03, 4.0),
             (0.0, 0.0, 0.285, 0.185, 0.03, 0.03, 4.0), (-0.12, 0.0, 0.30, 0.17, 0.03, 0.03, 4.0)]
    spine(b, floor, paint, "x", 24, 3)
    spine(b, [(0.33, 0.0, 0.318, 0.15, 0.004, 0.004, 5.0), (-0.07, 0.0, 0.318, 0.15, 0.004, 0.004, 5.0)],
          "tyre_rubber", "x", 24, 2)
    for k in range(9):                                                                                   # mat ribs
        xk = 0.28 - 0.04 * k
        b.box((xk - 0.006, -0.13, 0.32), (xk + 0.006, 0.13, 0.327), "tyre_rubber")
    b.tube([(0.42, 0.0, 0.55), (0.40, 0.0, 0.22), (0.0, 0.0, 0.21), (-0.25, 0.0, 0.30)], 0.03,
           "vehicle_black_matte", 10)

    # Body cowl under the seat (it hides the top of the rear wheel), seat,
    # grab rail, tail lamp, rear indicators.
    body = [(-0.09, 0.0, 0.53, 0.115, 0.17, 0.17, 3.0), (-0.17, 0.0, 0.55, 0.165, 0.20, 0.19, 3.0),
            (-0.35, 0.0, 0.57, 0.185, 0.20, 0.18, 3.0), (-0.55, 0.0, 0.59, 0.185, 0.185, 0.165, 3.0),
            (-0.72, 0.0, 0.625, 0.155, 0.15, 0.13, 2.8), (-0.82, 0.0, 0.66, 0.11, 0.11, 0.09, 2.6),
            (-0.855, 0.0, 0.67, 0.07, 0.07, 0.055, 2.4)]
    spine(b, body, paint, "x", 32, 4)
    seat = [(0.0, 0.0, 0.79, 0.12, 0.028, 0.03, 3.0), (-0.08, 0.0, 0.81, 0.175, 0.045, 0.04, 3.2),
            (-0.30, 0.0, 0.828, 0.19, 0.05, 0.045, 3.2), (-0.50, 0.0, 0.842, 0.19, 0.05, 0.045, 3.2),
            (-0.67, 0.0, 0.848, 0.165, 0.045, 0.04, 3.0), (-0.735, 0.0, 0.843, 0.11, 0.034, 0.03, 3.0)]
    spine(b, seat, "vehicle_seat_black", "x", 32, 4)
    b.tube([(-0.60, -0.168, 0.835), (-0.76, -0.14, 0.85), (-0.815, 0.0, 0.856), (-0.76, 0.14, 0.85),
            (-0.60, 0.168, 0.835)], 0.0125, "vehicle_black_matte", 10)
    for s in (-1, 1):
        b.tube([(-0.60, s * 0.168, 0.835), (-0.58, s * 0.16, 0.76)], 0.0125, "vehicle_black_matte", 10)
    lens(b, (-0.855, 0.0, 0.672), -X, 0.062, 0.03, 0.02, "lamp_tail_red", 2.8, 24)
    for s in (-1, 1):
        lens(b, (-0.835, s * 0.075, 0.70), Vector((-1.0, s * 0.8, 0.0)), 0.022, 0.016, 0.009, "lamp_indicator_amber",
             2.6, 16)

    # Rear mudguard and plate (rear bound X -0.88).
    arc_shell(b, (rx, R), 0.255, 110, 200, 0.07, 0.004, "vehicle_black_matte", 12, curl=0.02)
    b.tube([(-0.80, 0.0, 0.56), (-0.86, 0.0, 0.50)], 0.01, "vehicle_black_matte", 6)
    number_plate(b, -0.88, 0.43, 0.55, 0.10)

    # Handlebar cover with the headlamp, instrument glass, grips, levers,
    # mirrors (top at Z 1.15).
    cover = [(-0.27, 0.40, 0.975, 0.05, 0.035, 0.03, 2.5), (-0.22, 0.41, 0.98, 0.09, 0.058, 0.05, 2.6),
             (-0.10, 0.42, 0.985, 0.12, 0.072, 0.06, 2.8), (0.0, 0.425, 0.99, 0.125, 0.076, 0.06, 2.8),
             (0.10, 0.42, 0.985, 0.12, 0.072, 0.06, 2.8), (0.22, 0.41, 0.98, 0.09, 0.058, 0.05, 2.6),
             (0.27, 0.40, 0.975, 0.05, 0.035, 0.03, 2.5)]
    spine(b, [(cx, cy, cz, a, bu, bd, nn) for cy, cx, cz, a, bu, bd, nn in cover], paint, "y", 32, 3)
    lens(b, (0.545, 0.0, 0.985), Vector((1.0, 0.0, 0.12)), 0.105, 0.034, 0.012, "lamp_off_glass", 3.2, 32)
    lens(b, (0.34, 0.0, 1.045), Vector((-0.45, 0.0, 0.9)), 0.075, 0.03, 0.006, "lamp_off_glass", 3.0, 24)
    b.tube([(front_x(0.86) - 0.03, 0.0, 0.86), (0.41, 0.0, 0.93)], 0.05, paint, 16)                      # column cover
    bar_x, bar_z = 0.37, 0.975
    b.tube([(bar_x, -0.25, bar_z), (bar_x + 0.01, 0.0, bar_z - 0.005), (bar_x, 0.25, bar_z)], 0.011, "chrome", 8)
    for s in (-1, 1):
        grip(b, bar_x, bar_z, s * 0.245, s * 0.35)
        lever(b, (bar_x + 0.012, s * 0.22, bar_z + 0.004), s * 0.325, s)
        mirror(b, (0.39, s * 0.17, 1.03), (0.335, s * 0.255, 1.15 - 0.04), 0.07, 0.04, 3.0, -X)

    # Engine: horizontal finned cylinder under the floor's rear, fan cowl,
    # CVT case with its rear shock on +Y, air box; exhaust on -Y.
    eng = Vector((-0.10, 0.0, 0.21))
    b.tube([eng, eng + X * 0.15], 0.042, "engine_alloy", 16)
    for i in range(6):
        c = eng + X * (0.03 + 0.019 * i)
        loft(b, [superellipse(c + X * d, Y, Z, 0.07, 0.065, 0.065, 3.4, 24) for d in (-0.003, 0.003)], "engine_alloy")
    spine(b, [(-0.13, 0.0, 0.24, 0.11, 0.08, 0.07, 3.0), (-0.24, 0.0, 0.24, 0.12, 0.09, 0.08, 3.0)],
          "vehicle_black_matte", "x", 24, 2)                                                             # fan cowl
    cvt = [(-0.14, 0.13, 0.27, 0.045, 0.07, 0.07, 2.6), (-0.26, 0.135, 0.255, 0.052, 0.10, 0.10, 2.8),
           (-0.50, 0.135, 0.24, 0.052, 0.105, 0.105, 2.8), (-0.62, 0.13, 0.23, 0.045, 0.065, 0.065, 2.6)]
    spine(b, cvt, "engine_alloy", "x", 24, 3)
    spine(b, [(-0.20, 0.10, 0.42, 0.06, 0.07, 0.06, 3.0), (-0.45, 0.10, 0.44, 0.065, 0.075, 0.06, 3.0)],
          "vehicle_black_matte", "x", 24, 3)                                                             # air box
    lo, hi = Vector((-0.57, 0.16, 0.28)), Vector((-0.47, 0.16, 0.60))
    b.tube([lo, hi], 0.013, "vehicle_black_matte", 10)
    b.tube([lo + (hi - lo) * 0.5, hi - (hi - lo) * 0.05], 0.022, "vehicle_black_matte", 12)
    helix(b, lo + (hi - lo) * 0.1, lo + (hi - lo) * 0.7, 0.026, 7.0, 0.0045, "chrome", 12, 6)
    b.tube([eng + X * 0.15 + Z * -0.02, Vector((0.02, -0.06, 0.12)), Vector((-0.12, -0.13, 0.13)),
            Vector((-0.26, -0.16, 0.19))], 0.016, "chrome", 10)
    sil_dir = Vector((-0.47, 0.0, 0.08)).normalized()
    lathe(b, (-0.26, -0.165, 0.20), sil_dir, [(0.02, 0.0), (0.05, 0.05), (0.058, 0.09), (0.058, 0.40), (0.05, 0.45),
                                             (0.03, 0.475)], "vehicle_black_matte", 24, caps=(False, True))
    lathe(b, (-0.26, -0.165, 0.20), sil_dir, [(0.012, 0.47), (0.012, 0.50)], "chrome", 12, caps=(False, True))

    centre_stand(b, -0.25, 0.18, -0.32, 0.15)


# --- Puja's necklace ---------------------------------------------------------------
# "The anniversary necklace you gave her": a fine gold cable chain (about
# 50 cm, oval links 4.6 x 2.8 mm of 0.65 mm wire, each turned 90 degrees to
# the last) lying slack in a loose loop on the floor, with a puffed heart
# pendant (18 x 17 x 3.4 mm) on its bail at the front of the loop. The back
# of the heart is left blank: [Engraving text: TBD].
# Lies on Z 0 (the floor); Godot +Z (toward the viewer) is Blender -Y, where
# the pendant lies.

LINK_LEN, LINK_W, WIRE = 0.0046, 0.0028, 0.00065


def _chain_loop(theta: float) -> Vector:
    r = 0.076 * (1.0 + 0.2 * math.sin(2 * theta + 0.7) + 0.11 * math.cos(3 * theta + 0.3)
                 + 0.05 * math.sin(5 * theta + 1.1))
    return Vector((r * math.cos(theta) * 1.08, r * math.sin(theta) * 0.9, 0.0))


def _link(b, centre: Vector, along: Vector, standing: bool):
    """One oval link: a stadium-shaped ring of round wire, long axis `along`."""
    u = along.normalized()
    side = Z if standing else Z.cross(u).normalized()
    normal = u.cross(side).normalized()
    half_straight = (LINK_LEN - LINK_W) / 2
    r = (LINK_W - WIRE) / 2
    path = []
    for i in range(7):
        a = -math.pi / 2 + math.pi * i / 6
        path.append(centre + u * (half_straight + r * math.cos(a)) + side * (r * math.sin(a)))
    for i in range(7):
        a = math.pi / 2 + math.pi * i / 6
        path.append(centre + u * (-half_straight + r * math.cos(a)) + side * (r * math.sin(a)))
    rings = []
    for k, p in enumerate(path):
        t = (path[(k + 1) % len(path)] - path[k - 1]).normalized()
        bn = t.cross(normal).normalized()
        rings.append([p + (normal * math.cos(TAU * j / 4) + bn * math.sin(TAU * j / 4)) * (WIRE / 2) for j in range(4)])
    loft(b, rings, "jewellery_gold", closed=True)


def heart_outline(count: int = 48) -> list[tuple[float, float]]:
    """Unit heart, point down, cleft up; even spacing in its parameter."""
    pts = []
    for k in range(count):
        t = TAU * k / count
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x / 32.0, (y + 2.0) / 32.0))      # about 1 wide, centred near its middle
    return pts


def necklace(b):
    # Chain: links laid along the slack loop, alternately flat and standing.
    n_links = 0
    samples = [_chain_loop(TAU * i / 2000) for i in range(2000)]
    length = sum((samples[(i + 1) % 2000] - samples[i]).length for i in range(2000))
    pitch = LINK_LEN - 2 * WIRE                       # each link reaches into the next
    count = int(length / pitch)
    pitch = length / count
    walked, i = 0.0, 0
    targets = [pitch * k for k in range(count)]
    for target in targets:
        while walked + (samples[(i + 1) % 2000] - samples[i]).length < target:
            walked += (samples[(i + 1) % 2000] - samples[i]).length
            i += 1
        p0, p1 = samples[i % 2000], samples[(i + 1) % 2000]
        t = (target - walked) / max((p1 - p0).length, 1e-9)
        p = p0.lerp(p1, t)
        standing = n_links % 2 == 1
        p.z = (LINK_W / 2) if standing else (WIRE / 2)
        _link(b, p, p1 - p0, standing)
        n_links += 1
    # Bail and heart at the front of the loop (-Y), pointing away from it.
    front = _chain_loop(-math.pi / 2)
    out = Vector((0.0, -1.0, 0.0))
    bail_c = front + out * 0.0045
    lathe(b, bail_c + Z * 0.0007, Z, [(0.0024, -0.0007), (0.0031, 0.0), (0.0024, 0.0007), (0.0017, 0.0)],
          "jewellery_gold", 16, closed=True, ref=X)                                                     # bail, lying flat
    size, thick = 0.018, 0.0034
    centre = bail_c + out * (size * 0.30)              # the bail passes through the heart's cleft
    outline = heart_outline()
    rings = []
    for h, s in ((-0.5, 0.80), (-0.42, 0.93), (-0.22, 0.99), (0.0, 1.0), (0.22, 0.99), (0.42, 0.93), (0.5, 0.80)):
        z = thick / 2 + h * thick
        # Heart's "up" (cleft) toward the bail, i.e. +Y here; its tip points -Y.
        rings.append([centre + Vector((x * size * s, y * size * s, z)) for x, y in outline])
    loft(b, rings, "jewellery_gold")
    return n_links


# --- Toto (battery e-rickshaw) -------------------------------------------------------
# Owner, 3 Dec 2026: the CNG auto-rickshaw becomes a "toto", the battery
# e-rickshaw of Indian streets (~2.74 x 1.0 x 1.78 m): a single front wheel
# under a curved steel cowl with the headlamp, handlebar steering, the
# driver's seat, then two passenger benches back to back (one facing
# forward, one facing the road behind) over the battery box, open sides with
# grab rails, a flat canopy roof on thin steel poles, a hub motor and
# differential on the rear axle. Generic and unbadged.

def pressed_rim(b, centre, R: float, half_w: float):
    """Small pressed-steel wheel: tyre, dished rim, hub cap."""
    c = Vector(centre)
    tyre(b, c, R, 0.068, half_w, segments=40, tread=0.004)
    rim_r = R - 0.136
    lathe(b, c, Y, [(rim_r + 0.008, -half_w * 0.75), (rim_r - 0.004, -half_w * 0.7), (rim_r - 0.01, -0.015),
                    (0.06, -0.02), (0.05, 0.0), (0.06, 0.02), (rim_r - 0.01, 0.015), (rim_r - 0.004, half_w * 0.7),
                    (rim_r + 0.008, half_w * 0.75), (rim_r + 0.006, half_w * 0.8), (rim_r - 0.012, half_w * 0.72),
                    (rim_r - 0.016, 0.0), (rim_r - 0.012, -half_w * 0.72), (rim_r + 0.006, -half_w * 0.8)],
          "engine_alloy", 32, closed=True, ref=X)
    lathe(b, c, Y, [(0.02, -0.035), (0.038, -0.03), (0.038, 0.03), (0.02, 0.035)], "chrome", 16, caps=(True, True), ref=X)


def _cushion(b, x0: float, x1: float, z: float, half_w: float, thick: float):
    h = thick / 2
    spine(b, [(x0, 0.0, z, half_w * 0.97, h, h, 4.0), (x0 + 0.02, 0.0, z, half_w, h, h, 4.0),
              (x1 - 0.02, 0.0, z, half_w, h, h, 4.0), (x1, 0.0, z, half_w * 0.97, h, h, 4.0)],
          "vehicle_seat_black", "x", 24, 2)


def _backrest(b, x: float, z0: float, z1: float, half_w: float):
    h = (z1 - z0) / 2
    spine(b, [(x - 0.03, 0.0, z0 + h, half_w, h, h, 4.0), (x + 0.03, 0.0, z0 + h, half_w, h, h, 4.0)],
          "vehicle_seat_black", "x", 24, 1)


def toto(b):
    paint, roof = "vehicle_paint_green", "vehicle_paint_white"
    R = 0.27
    fx, rx, track = 1.10, -0.80, 0.43                 # wheelbase 1.90 m, rear track 0.86 m
    pressed_rim(b, (fx, 0.0, R), R, 0.05)
    for s in (-1, 1):
        pressed_rim(b, (rx, s * track, R), R, 0.05)

    # Front fork and mudguard; the cowl, wrapping back round the driver's
    # legs; headlamp, indicators, steering column, handlebar, a mirror.
    rake = Vector((-math.sin(math.radians(18)), 0.0, math.cos(math.radians(18))))
    axle_f = Vector((fx, 0.0, R))
    for s in (-1, 1):
        b.tube([axle_f + Y * (s * 0.07) + rake * -0.01, axle_f + Y * (s * 0.07) + rake * 0.42], 0.022,
               "vehicle_black_matte", 10)
    arc_shell(b, (fx, R), 0.31, 40, 150, 0.075, 0.005, paint, 16, curl=0.02)

    def cowl_x(z):
        return 1.02 - 0.16 * (z - 0.40)

    rings = []
    for i in range(11):
        z = 0.40 + 0.66 * i / 10
        w = 0.44 - 0.07 * max(0.0, (z - 0.8) / 0.26) + 0.02 * math.sin(math.pi * (z - 0.4) / 0.66)

        def bend(p, xx, _yy, w=w):
            return p - X * (0.9 * xx * xx) + X * 0.015 * max(0.0, 1.0 - abs(xx) / (0.3 * w))

        rings.append(superellipse((cowl_x(z), 0.0, z), Y, X, w, 0.025, 0.025, 4.0, 32, bend))
    loft(b, rings, paint)
    lamp_at = Vector((cowl_x(0.93) + 0.03, 0.0, 0.93))
    lens(b, lamp_at, Vector((1.0, 0.0, 0.12)), 0.075, 0.075, 0.022, "lamp_off_glass", 2.0, 24)
    lathe(b, lamp_at - X * 0.005, Vector((1.0, 0.0, 0.12)), [(0.084, -0.006), (0.084, 0.006), (0.078, 0.01)],
          "chrome", 24)
    for s in (-1, 1):
        lens(b, (cowl_x(0.80) - 0.9 * 0.34 ** 2 + 0.02, s * 0.34, 0.80), Vector((1.0, s * 0.9, 0.0)), 0.03, 0.02,
             0.012, "lamp_indicator_amber", 2.6, 16)
    b.tube([axle_f + rake * 0.42, Vector((0.80, 0.0, 1.02))], 0.028, "vehicle_black_matte", 10)
    bar_x, bar_z = 0.74, 1.06
    b.tube([(bar_x, -0.27, bar_z), (0.77, -0.12, bar_z - 0.02), (0.78, 0.0, bar_z - 0.025), (0.77, 0.12, bar_z - 0.02),
            (bar_x, 0.27, bar_z)], 0.011, "chrome", 8)
    for s in (-1, 1):
        grip(b, bar_x, bar_z, s * 0.26, s * 0.36)
        lever(b, (bar_x + 0.012, s * 0.24, bar_z + 0.004), s * 0.34, s)
    mirror(b, (0.76, -0.2, 1.08), (0.74, -0.27, 1.25), 0.065, 0.045, 2.0, -X)
    lathe(b, (0.80, 0.0, 1.04), Vector((-0.4, 0.0, 0.9)), [(0.05, -0.02), (0.055, 0.0), (0.05, 0.012)],
          "vehicle_black_matte", 20, caps=(True, True))                                          # meter pod

    # Chassis: side members, chequered-steel floor with its ribs, side skirts.
    for s in (-1, 1):
        b.tube([(0.95, s * 0.30, 0.38), (0.60, s * 0.36, 0.33), (-1.30, s * 0.36, 0.33)], 0.03, "vehicle_black_matte", 4,
               up=(0, 0, 1), section=(1.0, 0.6))
    spine(b, [(0.85, 0.0, 0.36, 0.38, 0.012, 0.012, 6.0), (0.55, 0.0, 0.36, 0.46, 0.012, 0.012, 6.0),
              (-1.28, 0.0, 0.36, 0.46, 0.012, 0.012, 6.0)], "engine_alloy", "x", 24, 2)
    for k in range(14):
        xk = 0.45 - 0.12 * k
        b.box((xk - 0.004, -0.42, 0.371), (xk + 0.004, 0.42, 0.378), "engine_alloy")
    for s in (-1, 1):
        y0, y1 = sorted((s * 0.455, s * 0.47))
        b.box((-0.50, y0, 0.371), (0.62, y1, 0.53), paint)

    # Driver's seat, then the passengers' benches back to back over the
    # battery box; cushions in black rexine.
    b.box((0.42, -0.34, 0.379), (0.66, 0.34, 0.64), "vehicle_black_matte")                     # seat box
    _cushion(b, 0.40, 0.68, 0.68, 0.36, 0.07)
    _backrest(b, 0.36, 0.76, 1.02, 0.34)
    spine(b, [(-0.60, 0.0, 0.50, 0.44, 0.12, 0.12, 6.0), (-0.10, 0.0, 0.50, 0.44, 0.12, 0.12, 6.0)],
          "vehicle_black_matte", "x", 24, 1)                                                      # battery box
    _cushion(b, -0.36, -0.02, 0.655, 0.45, 0.07)                                                  # facing forward
    _cushion(b, -0.98, -0.64, 0.655, 0.45, 0.07)                                                  # facing back
    _backrest(b, -0.43, 0.72, 1.10, 0.45)
    _backrest(b, -0.57, 0.72, 1.10, 0.45)
    b.box((-0.53, -0.44, 0.69), (-0.47, 0.44, 1.12), "vehicle_black_matte")                     # backrest frame
    for xb in (-0.30, -0.10, -0.92, -0.72):
        for s in (-1, 1):
            b.tube([(xb, s * 0.40, 0.37), (xb, s * 0.40, 0.62)], 0.012, "vehicle_black_matte", 6)
    b.box((-1.30, -0.44, 0.379), (-0.99, 0.44, 0.42), "vehicle_black_matte")                    # rear footboard

    # Roof poles, rails, the canopy roof (top at Z 1.78).
    poles = [((0.90, 0.36, 1.03), (0.92, 0.45, 1.70)), ((-0.50, 0.46, 0.37), (-0.50, 0.46, 1.70)),
             ((-1.26, 0.46, 0.37), (-1.24, 0.46, 1.70))]
    for (x0, y0, z0), (x1, y1, z1) in poles:
        for s in (-1, 1):
            b.tube([(x0, s * y0, z0), (x1, s * y1, z1)], 0.016, "chrome", 10)
    for s in (-1, 1):
        b.tube([(-0.50, s * 0.46, 0.95), (-1.24, s * 0.46, 0.95)], 0.013, "chrome", 8)            # rear bench rails
        b.tube([(-0.50, s * 0.46, 1.38), (0.91, s * 0.452, 1.38)], 0.012, "chrome", 8)             # grab rails
    b.tube([(-1.24, -0.454, 0.95), (-1.24, 0.454, 0.95)], 0.013, "chrome", 8)     # ends short of the side rails' ends
    spine(b, [(-1.33, 0.0, 1.735, 0.47, 0.03, 0.03, 6.0), (-1.30, 0.0, 1.74, 0.50, 0.04, 0.03, 6.0),
              (0.95, 0.0, 1.74, 0.50, 0.04, 0.03, 6.0), (0.99, 0.0, 1.735, 0.47, 0.03, 0.03, 6.0)], roof, "x", 32, 1)
    spine(b, [(-1.30, 0.0, 1.698, 0.48, 0.01, 0.01, 6.0), (0.95, 0.0, 1.698, 0.48, 0.01, 0.01, 6.0)],
          "vehicle_black_matte", "x", 24, 1)                                                      # roof frame

    # Rear: mudguards, axle with the hub motor and differential, tail lamps,
    # a guard rail, the number plate (rear bound X -1.37).
    for s in (-1, 1):
        arc_shell(b, (rx, R), 0.31, 15, 165, 0.065, 0.004, "vehicle_black_matte", 16, curl=0.015, y=s * track)
    b.tube([(rx, -track + 0.04, R), (rx, track - 0.04, R)], 0.028, "vehicle_black_matte", 10)
    lathe(b, (rx, 0.0, R), Y, [(0.03, -0.11), (0.09, -0.10), (0.11, -0.05), (0.11, 0.06), (0.08, 0.10), (0.03, 0.11)],
          "engine_alloy", 24, closed=True, ref=X)
    for s in (-1, 1):
        b.tube([(rx + 0.02, s * 0.30, R + 0.02), (-0.62, s * 0.34, 0.33)], 0.02, "vehicle_black_matte", 8)
        lens(b, (-1.34, s * 0.40, 0.62), -X, 0.035, 0.05, 0.012, "lamp_tail_red", 3.0, 16)
        b.tube([(-1.30, s * 0.40, 0.40), (-1.32, s * 0.40, 0.68)], 0.015, "vehicle_black_matte", 8)
    b.tube([(-1.32, -0.40, 0.68), (-1.32, 0.40, 0.68)], 0.013, "chrome", 8)
    number_plate(b, -1.37, 0.43, 0.55, 0.10)
    b.tube([(-1.30, 0.0, 0.40), (-1.355, 0.0, 0.48)], 0.01, "vehicle_black_matte", 6)
