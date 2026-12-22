"""The 3F stair-light breaker and its fuse (owner, 22 Dec 2026: "the stair case
switch device is very amateur looking"; it was a few plain boxes). An old
building's open switch panel: a pressed steel case whose door is long gone (its
hinge knuckles and hasp are left), a dark board inside, a two-pole knife switch
on a porcelain base, a cartridge fuse's spring clips, a pilot lamp's bezel, four
porcelain tumbler switches and the wiring between them, gathered into a conduit
that turns into the wall above.

    blender --background --factory-startup --python tools/blender/build_stair_breaker.py

Writes assets/models/stair_breaker/*.glb and
art_source/blender/stair_breaker/stair_breaker.blend. Blender axes: front -Y
(Godot +Z), back against the wall at y 0, the pivot in the middle of the case's
back (Godot: y up from it). Pieces (props/lights/stair_breaker.tscn puts them
together):
  Breaker_Case      the case and its board; solid (its box is its collider)
  Breaker_Fittings  everything fixed inside it; visual only, within 15 cm of the wall
  Breaker_Lever     the blades, their bar and handle, modelled shut (blades up);
                    its pivot is the hinge pin (HINGE), it opens by turning
                    about X (props/lights/stair_breaker.gd)
  Breaker_Conduit   the pipe on the wall over the case; solid
  Stair_Fuse        the fuse, upright round its middle: in the clips (FUSE), and
                    in 303's drawer (props/lights/stair_fuse.tscn)
Sizes are written into tests/specs/stair_breaker.json from this design, not measured.
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder, boxed  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "stair_breaker"
BLEND = kit.ROOT / "art_source" / "blender" / "stair_breaker" / "stair_breaker.blend"

W, H, D = 0.46, 0.60, 0.085      # the case
LIP = 0.013                      # its front edge, folded in (under CORNER: past it the corners fold over)
CORNER = 0.018
BOARD = 0.046                    # the board's face, out from the wall
HINGE = Vector((0.06, -0.086, -0.06))     # the blades' pin
POLES = (0.03, 0.09)             # the two blades' x
FUSE = Vector((-0.127, -0.088, -0.04))    # the fuse's middle, in its clips
CLIP = 0.055                     # the clips and the caps, up and down from it
LAMP = (-0.127, 0.15)            # the pilot lamp (x, z)
SWITCH_ROW = -0.215              # the tumblers' height
PIPE_Y, PIPE_R, PIPE_UP = -0.026, 0.0127, 0.52

CASE, BOARD_MAT, CERAMIC, BAKELITE = "breaker_enamel", "breaker_board", "breaker_porcelain", "breaker_bakelite"
BRASS, COPPER, STEEL = "brass_worn", "breaker_copper", "steel_stainless"
BLACK, CABLE, PLATE, BAND = "vehicle_black_matte", "camcorder_rubber", "lamp_enamel_white", "breaker_fuse_band"
PIPE = "iron_painted_rusty"


def sheet(b: Builder, mn, mx, mat: str, r: float = 0.002, segments: int = 2) -> None:
    """A box with its edges eased by `r` (inside its bounds): its faces flat,
    its edges round, so they catch the light."""
    before = set(b.bm.faces)
    verts = bmesh.ops.create_cube(b.bm, size=1.0)["verts"]
    for v in verts:
        v.co = Vector(mn[i] + (v.co[i] + 0.5) * (mx[i] - mn[i]) for i in range(3))
    r = min(r, *((mx[i] - mn[i]) * 0.35 for i in range(3)))
    made = bmesh.ops.bevel(b.bm, geom=list(verts) + list({e for v in verts for e in v.link_edges}), offset=r,
                           offset_type="OFFSET", segments=segments, profile=0.5, affect="EDGES", clamp_overlap=True)["faces"]
    for f in made:
        f.smooth = True
    b._tag([f for f in b.bm.faces if f not in before], mat)        # (the bevel makes the flat faces anew too)


def turned(b: Builder, x: float, z: float, profile, mat: str, segments: int = 24) -> None:
    """A round thing standing out of the board at (x, z): `profile` is (radius,
    distance from the wall)."""
    before = set(b.bm.verts)
    b.lathe((0, 0, 0), profile, mat, segments)
    for v in b.bm.verts:
        if v not in before:
            v.co = Vector((v.co.x + x, -v.co.z, v.co.y + z))


def cable(b: Builder, points, r: float = 0.0032, mat: str = CABLE) -> None:
    """A wire bent through `points` (Catmull-Rom), round and smooth."""
    pts = [Vector(p) for p in points]
    ends = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    path = [pts[0]]
    for i in range(1, len(ends) - 2):
        p0, p1, p2, p3 = ends[i - 1:i + 3]
        for k in range(1, 7):
            t = k / 6
            path.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    before = set(b.bm.faces)
    b.tube(path, r, mat, 8)
    for f in b.bm.faces:
        if f not in before and len(f.verts) == 4:
            f.smooth = True


def screw(b: Builder, x: float, z: float, out: float, r: float, mat: str, turn: float) -> None:
    """A slotted round head, `out` from the wall where it sits; its slot at `turn`."""
    turned(b, x, z, [(0.0, out - 0.001), (r, out - 0.001), (r, out + r * 0.25), (r * 0.6, out + r * 0.5), (0.0, out + r * 0.55)], mat, 16)
    before = set(b.bm.verts)
    sheet(b, (-r * 0.85, -(out + r * 0.62), -r * 0.11), (r * 0.85, -(out + r * 0.3), r * 0.11), BLACK, 0.0)
    for v in b.bm.verts:
        if v not in before:
            v.co = Vector((x + v.co.x * math.cos(turn) - v.co.z * math.sin(turn), v.co.y,
                           z + v.co.x * math.sin(turn) + v.co.z * math.cos(turn)))


def case(b: Builder) -> None:
    """The pressed case: rounded corners, its front edge folded in, and the
    board at the bottom of the well."""
    bm = b.bm
    verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in verts:
        v.co = Vector((v.co.x * W, (v.co.y - 0.5) * D, v.co.z * H))
    corners = [e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) > D * 0.9]
    round_ = bmesh.ops.bevel(bm, geom=corners, offset=CORNER, offset_type="OFFSET", segments=4, profile=0.5, affect="EDGES")["faces"]
    front = min(bm.faces, key=lambda f: f.calc_center_median().y)
    bmesh.ops.inset_region(bm, faces=[front], thickness=LIP, depth=0.0, use_even_offset=True)
    bmesh.ops.inset_region(bm, faces=[front], thickness=0.0015, depth=-(D - BOARD), use_even_offset=True)
    bm.normal_update()
    folds = [e for e in bm.edges if all(abs(v.co.y + D) < 1e-5 for v in e.verts)
             and e.link_faces[0].normal.angle(e.link_faces[1].normal) > 0.5]
    eased = bmesh.ops.bevel(bm, geom=folds, offset=0.0025, offset_type="OFFSET", segments=2, profile=0.5, affect="EDGES")["faces"]
    for f in set(round_) | set(eased):
        if f.is_valid:
            f.smooth = True
    b._tag(bm.faces[:], CASE)
    b._tag([front], BOARD_MAT)
    for z in (-0.19, 0.19):                                                     # the lost door's hinge knuckles
        for part, mat in ((-0.018, CASE), (0.018, CASE)):
            b.cyl((-0.2315, -0.0765, z + part), 0.0055, 0.034, "z", mat, 12)
        b.cyl((-0.2315, -0.0765, z), 0.003, 0.082, "z", STEEL, 8)
    sheet(b, (0.2285, -0.076, -0.021), (0.237, -0.046, 0.021), CASE, 0.002)    # the hasp's plate


def fittings(b: Builder) -> None:
    k = -BOARD + 0.001                                                          # let into the board
    # The knife switch: porcelain base, a hinge and a jaw to each pole.
    sheet(b, (-0.02, -0.064, -0.115), (0.14, k, 0.105), CERAMIC, 0.004, 3)
    for i, px in enumerate(POLES):
        for foot, cheek, screw_z in (((-0.0905, -0.045), (-0.073, -0.047), -0.0815), ((0.036, 0.084), (0.045, 0.069), 0.0765)):
            sheet(b, (px - 0.012, -0.0668, foot[0]), (px + 0.012, -0.063, foot[1]), BRASS, 0.0008)
            for side in (-1, 1):
                sheet(b, (px + side * 0.0042 - 0.0014, -0.0985, cheek[0]), (px + side * 0.0042 + 0.0014, -0.0658, cheek[1]), BRASS, 0.0008)
            screw(b, px, screw_z, 0.0668, 0.0058, BRASS, 0.5 + 1.1 * i + screw_z * 9)
        b.cyl((px, HINGE.y, HINGE.z), 0.0028, 0.0165, "x", STEEL, 12)
    for x, z, turn in ((-0.009, 0.094, 0.3), (0.129, 0.094, 1.2), (-0.009, -0.104, 2.0), (0.129, -0.104, 0.9)):
        screw(b, x, z, 0.064, 0.005, STEEL, turn)
    # The fuse's base and its spring clips.
    fx, fz = FUSE.x, FUSE.z
    sheet(b, (fx - 0.038, -0.060, fz - 0.092), (fx + 0.038, k, fz + 0.092), CERAMIC, 0.004, 3)
    for up in (-1, 1):
        z = fz + up * CLIP
        lo, hi = sorted((z - up * 0.010, fz + up * 0.086))
        sheet(b, (fx - 0.014, -0.0632, lo), (fx + 0.014, -0.0592, hi), BRASS, 0.0008)
        for side in (-1, 1):
            # Each cheek leans in on the cap and turns out at its tip.
            b.tube([(fx + side * 0.012, -0.0618, z), (fx + side * 0.0205, -0.0665, z), (fx + side * 0.0222, -0.080, z),
                    (fx + side * 0.0212, -0.094, z), (fx + side * 0.0255, -0.1035, z)], 0.0085, BRASS, 8, up=(0, 0, 1), section=(1.0, 0.12))
        screw(b, fx, fz + up * 0.0765, 0.0632, 0.0058, BRASS, 0.8 * up)
    # The pilot lamp's bezel (its lens is the scene's).
    turned(b, *LAMP, [(0.0, 0.045), (0.025, 0.045), (0.025, 0.051), (0.0215, 0.0565), (0.0175, 0.0565), (0.0165, 0.0535), (0.0, 0.0535)], STEEL, 32)
    # Four porcelain tumblers, one of them thrown the other way.
    for i, x in enumerate((-0.15, -0.05, 0.05, 0.15)):
        turned(b, x, SWITCH_ROW, [(0.0, 0.045), (0.0265, 0.045), (0.0265, 0.053), (0.0235, 0.061), (0.012, 0.0665), (0.0, 0.0672)], CERAMIC, 28)
        turned(b, x, SWITCH_ROW, [(0.0, 0.0655), (0.0078, 0.0655), (0.0078, 0.0692), (0.0062, 0.0708), (0.0, 0.0709)], BRASS, 16)
        lean = -0.0085 if i == 2 else 0.0085
        b.tube([(x, -0.069, SWITCH_ROW), (x, -0.077, SWITCH_ROW + lean * 0.5), (x, -0.0855, SWITCH_ROW + lean)], 0.0027, BRASS, 8)
        b.blob((x, -0.087, SWITCH_ROW + lean * 1.1), 0.0044, BRASS)
    # The name plate stands off the board on two studs; the wires run behind it.
    sheet(b, (-0.1, -0.0625, 0.203), (0.1, -0.0598, 0.253), PLATE, 0.001)
    for x in (-0.09, 0.09):
        turned(b, x, 0.228, [(0.0, 0.045), (0.0035, 0.045), (0.0035, 0.0612), (0.0, 0.0612)], STEEL, 10)
        screw(b, x, 0.228, 0.0625, 0.0045, STEEL, 0.4 + x * 11)
    for x, z in ((-0.2, 0.268), (0.2, 0.268), (-0.2, -0.268), (0.2, -0.268)):
        screw(b, x, z, BOARD, 0.0055, STEEL, x * 7 + z * 5)
    # The wiring, gathered into the gland under the conduit.
    b.lathe((0.0, -0.0655, 0.0), [(0.0, 0.2705), (0.0145, 0.2705), (0.0165, 0.274), (0.0165, 0.2865), (0.0, 0.2865)], BLACK, 20)
    cable(b, [(fx, -0.0665, fz + 0.080), (fx + 0.004, -0.064, fz + 0.1), (-0.086, -0.052, 0.09), (-0.078, -0.0505, 0.15),
              (-0.062, -0.0512, 0.225), (-0.008, -0.062, 0.273)])
    cable(b, [(fx, -0.0665, fz - 0.080), (fx + 0.003, -0.063, fz - 0.1), (-0.098, -0.051, -0.158), (-0.01, -0.0505, -0.16),
              (0.024, -0.053, -0.145), (0.03, -0.069, -0.118), (POLES[0], -0.070, -0.086)])
    cable(b, [(POLES[0], -0.070, 0.081), (0.03, -0.0705, 0.104), (0.024, -0.054, 0.128), (0.012, -0.0505, 0.19), (0.001, -0.060, 0.273)])
    cable(b, [(POLES[1], -0.070, 0.081), (0.09, -0.0705, 0.104), (0.082, -0.054, 0.13), (0.045, -0.0505, 0.2), (0.009, -0.062, 0.273)])
    cable(b, [(POLES[1], -0.070, -0.086), (0.09, -0.069, -0.118), (0.096, -0.052, -0.143), (0.13, -0.0505, -0.165), (0.147, -0.0515, -0.195)])
    cable(b, [(0.143, -0.0505, -0.193), (0.1, -0.0502, -0.181), (0.0, -0.0502, -0.184), (-0.1, -0.0502, -0.1815), (-0.146, -0.0508, -0.194)])
    for x, z in ((-0.098, 0.1), (0.0, -0.1605), (0.115, -0.1575)):             # clips that hold them to the board
        sheet(b, (x - 0.006, -0.0552, z - 0.007), (x + 0.012, k, z + 0.001), STEEL, 0.0008)


def lever(b: Builder) -> None:
    """Shut: the blades up in their jaws. Round the hinge pin."""
    before = set(b.bm.verts)
    for px in POLES:
        sheet(b, (px - 0.0016, HINGE.y - 0.0095, -0.0695), (px + 0.0016, HINGE.y + 0.0095, 0.082), COPPER, 0.0006)
    sheet(b, (POLES[0] - 0.013, HINGE.y - 0.011, 0.078), (POLES[1] + 0.013, HINGE.y + 0.011, 0.098), BAKELITE, 0.004, 3)
    for px in POLES:
        screw(b, px, 0.088, -(HINGE.y - 0.011), 0.0042, BRASS, 0.6 + px * 9)
    b.lathe((HINGE.x, HINGE.y, 0.0), [(0.0, 0.0965), (0.0085, 0.0965), (0.0072, 0.106), (0.0095, 0.120), (0.0128, 0.136),
                                      (0.0125, 0.144), (0.0085, 0.1505), (0.0, 0.152)], BAKELITE, 24, sharp_degrees=50.0)
    for v in b.bm.verts:
        if v not in before:
            v.co -= HINGE


def conduit(b: Builder) -> None:
    """Up from the case and back into the wall, a saddle holding it."""
    top = PIPE_UP - PIPE_R
    bend = [(0.0, PIPE_Y, H / 2 - 0.004), (0.0, PIPE_Y, top - 0.02)]
    bend += [(0.0, PIPE_Y + 0.02 * (1 - math.cos(a)), top - 0.02 + 0.02 * math.sin(a)) for a in (math.radians(d) for d in (22.5, 45, 67.5))]
    bend += [(0.0, PIPE_Y + 0.02, top), (0.0, 0.0, top)]
    before = set(b.bm.faces)
    b.tube(bend, PIPE_R, PIPE, 16)
    for f in b.bm.faces:
        if f not in before and len(f.verts) == 4:
            f.smooth = True
    b.cyl((0.0, PIPE_Y, H / 2 + 0.007), 0.0165, 0.016, "z", STEEL, 6)          # the lock nut on the case
    b.tube([(0.0225, -0.0012, 0.42), (0.0145, -0.0016, 0.42), (0.0139, PIPE_Y, 0.42), (0.0098, PIPE_Y - 0.0098, 0.42), (0.0, PIPE_Y - 0.0139, 0.42),
            (-0.0098, PIPE_Y - 0.0098, 0.42), (-0.0139, PIPE_Y, 0.42), (-0.0145, -0.0016, 0.42), (-0.0225, -0.0012, 0.42)],
           0.008, STEEL, 8, up=(0, 0, 1), section=(1.0, 0.13))


def fuse(b: Builder) -> None:
    """A cartridge fuse, upright: porcelain, brass caps, a printed band."""
    b.lathe((0, 0, 0), [(0.0, -0.05), (0.0165, -0.05), (0.0165, 0.05), (0.0, 0.05)], CERAMIC, 28)
    b.lathe((0, 0, 0), [(0.0, -0.021), (0.0169, -0.021), (0.0169, 0.021), (0.0, 0.021)], BAND, 28)
    for up in (-1, 1):
        rows = [(0.0, up * 0.045), (0.0198, up * 0.045), (0.0205, up * 0.0465), (0.0205, up * 0.062), (0.0188, up * 0.064), (0.0, up * 0.064)]
        b.lathe((0, 0, 0), rows if up > 0 else rows[::-1], BRASS, 28)
        lo, hi = sorted((up * 0.062, up * 0.071))
        sheet(b, (-0.0014, -0.0075, lo), (0.0014, 0.0075, hi), BRASS, 0.0006)


def report(objs) -> None:
    for o in objs:
        o.data.calc_loop_triangles()
        lo = [min(v.co[i] for v in o.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in o.data.vertices) for i in range(3)]
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, {sorted({s.material.name for s in o.material_slots if s.material})}, "
              f"bounds {[round(c, 4) for c in lo]} .. {[round(c, 4) for c in hi]}")


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("StairBreaker")
    for name, make, solid, shown_at in (
            ("Breaker_Case", case, True, (0, 0, 0)), ("Breaker_Fittings", fittings, False, (0, 0, 0)),
            ("Breaker_Lever", lever, False, HINGE), ("Breaker_Conduit", conduit, True, (0, 0, 0)), ("Stair_Fuse", fuse, False, FUSE)):
        b = Builder()
        make(b)
        obj = b.build(name if solid else f"{name}_Detail", coll)
        objs = boxed(name, [obj], coll) if solid else [obj]
        kit.export_glb(objs, OUT / f"{name}.glb")
        report(objs)
        for o in objs:
            o.location = shown_at                                               # put together in the .blend
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("STAIR BREAKER DONE")


if __name__ == "__main__":
    main()
