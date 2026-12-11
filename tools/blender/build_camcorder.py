"""The investigator's camcorder (story bible v1.0 section 6; docs/investigation/
04_camera_spec.md and 06 section 4), rebuilt after the owner's note of
5 Dec 2026: "the camcorder model looks very crude we need to improve it
drastically". A compact consumer camcorder of today, the kind a small
YouTube channel can afford, unbranded, no lettering:

  body     a rounded shell (every edge bevelled, 7 mm), matte black plastic,
           a raised grip along the top where the zoom rocker sits, a satin
           grey panel on the right side under the strap
  lens     a stepped barrel: a collar, a bright ring, a ribbed focus ring, the
           front bezel and a short hood; a second bright ring round coated
           glass, domed, set back in it. The infrared lamp at the front's
           lower left, the REC lamp at its upper right
  top      the microphone grille (two rows of holes) at the front; the zoom
           rocker and the photo button on the grip
  back     the battery (left of middle); the record button, red in a black
           ring, under his thumb on its right
  left     the flip screen swung out on its hinge to face him: a bevelled
           panel, a black bezel, the screen set in it (`_Screen`)
  right    the padded hand strap along the side at mid-height, standing off
           the body, into a bracket at each end
  bottom   the tripod socket

    blender --background --factory-startup --python tools/blender/build_camcorder.py

Writes assets/models/camcorder/Camcorder_Handheld.glb and
art_source/blender/camcorder/camcorder.blend.
Blender axes: the lens looks along +Y (Godot -Z, the way the player looks), X
to the right, Z up. Pivot: the middle of the body; its underside is z = -30 mm
(Maya's camcorder stands on a shelf by it: props/decor/charging_camcorder.tscn).
Hand-held, so it never collides (spec "collision": "NONE"). Objects:
  Camcorder_Handheld         body, lens, strap, controls
  Camcorder_Handheld_Screen  the flip screen's picture: 0..1 UVs, u left to
                             right and v bottom to top as he looks at it, so
                             Godot can show the live lens on it. It lies
                             1.2 mm in front of its panel (ZFightAudit:
                             closer than 1 mm is one plane)
  Camcorder_Handheld_RecLamp the red REC lamp (Godot lights it while
                             recording)
  Camcorder_Handheld_Strap   the hand strap (hidden in his hand: his arm
                             brings its own, over the back of his hand)
Materials: the kit's camcorder_* (assets/materials/kit), phone_screen,
lamp_tail_red. Smooth shading with a hard edge wherever faces meet at more
than 32 degrees: the bevels round the edges, the flats stay flat. Sizes are
written into tests/specs/camcorder.json from this design.
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "camcorder"
BLEND = kit.ROOT / "art_source" / "blender" / "camcorder" / "camcorder.blend"
NAME = "Camcorder_Handheld"

BODY, PANEL, RUBBER, METAL, LENS, GRILLE, SCREEN, RED = (
    "camcorder_body", "camcorder_panel", "camcorder_rubber", "camcorder_metal", "camcorder_lens",
    "camcorder_grille", "phone_screen", "lamp_tail_red")

# The body: x -W/2..W/2, y BACK..FRONT, z LOW..HIGH (56 x 92 x 60 mm).
W, BACK, FRONT, LOW, HIGH = 0.056, -0.050, 0.042, -0.030, 0.030
EDGE = 0.007                                   # the body's bevel
FLAT_X, FLAT_Z = W / 2 - EDGE, HIGH - EDGE     # where its faces stop being flat
# The raised grip on top: half width, y0, y1, z0, z1 (top at 40 mm).
GRIP = (0.020, BACK + 0.004, 0.014, HIGH - 0.004, HIGH + 0.010)
GRIP_EDGE = 0.006
LENS_Z = 0.0                                   # the flip screen's middle height
# The lens's axis (x, z) and the barrel's scale (its radii as drawn below).
# Up and to the left, like a real camcorder's, small enough to leave the
# front's lower right free: his fingers curl round the body's front corner
# there (owner, 11 Dec 2026: the hand went through the camcorder; centred and
# 44 mm across, the barrel left 9 mm of front for 18 mm fingers).
LENS_AXIS = (-0.006, 0.006)
LENS_SCALE = 0.8
COLLAR = 0.021                                 # the barrel's radius where it leaves the body
LCD = (0.070, 0.048, 0.0075)                   # the flip screen: length out from the body, height, thickness
LCD_Y = 0.016                                  # its face to him (-Y side) when swung out
STRAP_X = W / 2 + 0.010                        # the strap's middle line, outside the body
STRAP_HALF = (0.0085 * 0.42, 0.0085 * 1.4)     # half its thickness (x), half its width
STRAP_Z = 0.004                                # its height on the side
REC_AT = (0.0175, 0.019)                       # the REC lamp on the front (x, z)
IR_AT = (-0.0175, -0.020)                      # the infrared lamp on the front (x, z)


def bevelled_box(b: Builder, lo, hi, radius: float, mat: str, segments: int = 4) -> None:
    """A box from `lo` to `hi` with every edge rounded (`radius`)."""
    before = set(b.bm.faces)
    b.box(lo, hi, mat)
    new = [f for f in b.bm.faces if f not in before]
    edges = list({e for f in new for e in f.edges})
    bmesh.ops.bevel(b.bm, geom=edges, offset=radius, offset_type="OFFSET", segments=segments,
                    profile=0.5, affect="EDGES", clamp_overlap=True)
    b._tag([f for f in b.bm.faces if f not in before], mat)


def lathe_y(b: Builder, profile, mat: str, segments: int = 48, at=LENS_AXIS, scale: float = LENS_SCALE) -> None:
    """A surface of revolution about the line x = at[0], z = at[1] along Y,
    from `profile`: (radius, y) points, the radii times `scale`; a radius of
    0 closes it on the axis. (Builder.build turns the faces outward.)"""
    bm = b.bm
    rows = []
    for r, y in profile:
        r *= scale
        if r <= 0.0:
            rows.append([bm.verts.new((at[0], y, at[1]))])
        else:
            rows.append([bm.verts.new((at[0] + r * math.cos(2 * math.pi * k / segments), y,
                                       at[1] + r * math.sin(2 * math.pi * k / segments))) for k in range(segments)])
    faces = []
    for lower, upper in zip(rows, rows[1:]):
        for k in range(segments):
            n = (k + 1) % segments
            if len(lower) == 1 and len(upper) == 1:
                continue
            if len(lower) == 1:
                faces.append(bm.faces.new((lower[0], upper[n], upper[k])))
            elif len(upper) == 1:
                faces.append(bm.faces.new((lower[k], lower[n], upper[0])))
            else:
                faces.append(bm.faces.new((lower[k], lower[n], upper[n], upper[k])))
    b._tag(faces, mat)


def body(b: Builder) -> None:
    bevelled_box(b, (-W / 2, BACK, LOW), (W / 2, FRONT, HIGH), EDGE, BODY, 5)
    hw, y0, y1, z0, z1 = GRIP
    bevelled_box(b, (-hw, y0, z0), (hw, y1, z1), GRIP_EDGE, BODY, 4)
    # The satin panel on the right side, 1.2 mm proud, inside the flat.
    bevelled_box(b, (W / 2 - 0.0012, BACK + 0.012, LOW + 0.008), (W / 2 + 0.0012, FRONT - 0.016, HIGH - 0.010),
                 0.001, PANEL, 2)
    # The battery at the back, left of the middle (the record button is on its right).
    bevelled_box(b, (-W / 2 + 0.004, BACK - 0.014, LOW + 0.004), (W / 2 - 0.020, BACK + 0.002, HIGH - 0.008),
                 0.003, PANEL, 3)
    # Its latch: a thin ridge across the battery's back near the top.
    bevelled_box(b, (-W / 2 + 0.010, BACK - 0.0152, HIGH - 0.014), (W / 2 - 0.026, BACK - 0.012, HIGH - 0.0115),
                 0.0005, BODY, 1)
    # The tripod socket underneath: a dark disc, flush.
    b.cyl((0.0, -0.004, LOW + 0.0004), 0.0045, 0.001, "z", GRILLE, segments=16)


def lens(b: Builder) -> None:
    y = FRONT - 0.002                              # the barrel starts 2 mm inside the front
    # The collar out of the body, stepping in to the bright ring.
    lathe_y(b, [(0.0, y), (COLLAR, y), (COLLAR, y + 0.008), (0.0200, y + 0.0085), (0.0200, y + 0.0100)], BODY, 32)
    lathe_y(b, [(0.0199, y + 0.0098), (0.0212, y + 0.0100), (0.0212, y + 0.0122), (0.0199, y + 0.0125)], METAL)
    # The focus ring: ridges round it.
    ribs = []
    for i in range(10):
        yy = y + 0.0125 + i * 0.0011
        ribs += [(0.0204 if i % 2 == 0 else 0.0212, yy), (0.0212 if i % 2 == 0 else 0.0204, yy + 0.00055)]
    lathe_y(b, [(0.0198, y + 0.0123)] + ribs + [(0.0198, y + 0.0235)], RUBBER)
    # The front bezel and the short hood, flaring a little, closed deep inside.
    lathe_y(b, [(0.0197, y + 0.0232), (0.0208, y + 0.0238), (0.0208, y + 0.0262), (0.0220, y + 0.0300),
                (0.0212, y + 0.0305), (0.0172, y + 0.0278), (0.0160, y + 0.0262), (0.0160, y + 0.0250),
                (0.0, y + 0.0250)], BODY)
    # The bright ring round the glass, 1.1 mm in front of the hood's floor.
    lathe_y(b, [(0.0159, y + 0.0252), (0.0159, y + 0.0261), (0.0136, y + 0.0261), (0.0136, y + 0.0255)], METAL)
    # The coated glass, domed.
    lathe_y(b, [(0.0135, y + 0.0256), (0.0120, y + 0.0263), (0.0080, y + 0.0271), (0.0, y + 0.0274)], LENS)
    # The infrared lamp: a dark housing, red glass in it.
    x, z = IR_AT
    b.cyl((x, FRONT + 0.0005, z), 0.0034, 0.004, "y", BODY, segments=20)
    b.cyl((x, FRONT + 0.0028, z), 0.0026, 0.001, "y", RED, segments=20)


def top(b: Builder) -> None:
    # The microphone grille: a dark plate, two rows of holes in it.
    bevelled_box(b, (-0.012, FRONT - 0.018, HIGH - 0.0008), (0.012, FRONT - 0.008, HIGH + 0.0008), 0.0007, PANEL, 1)
    for row in range(2):
        for i in range(7):
            b.cyl((-0.009 + i * 0.003, FRONT - 0.015 + row * 0.004, HIGH + 0.0009), 0.0007, 0.0008, "z", GRILLE,
                  segments=8)
    hw, y0, y1, z0, z1 = GRIP
    # The zoom rocker on the grip, its middle a little proud.
    bevelled_box(b, (0.0, y0 + 0.010, z1 - 0.0005), (0.013, y0 + 0.022, z1 + 0.0035), 0.0012, PANEL, 2)
    b.cyl((0.0065, y0 + 0.016, z1 + 0.0038), 0.0012, 0.0008, "z", METAL, segments=12)
    # The photo button, ahead of it.
    b.cyl((0.0065, y0 + 0.032, z1 + 0.0006), 0.0035, 0.0024, "z", METAL, segments=20)


def back(b: Builder) -> None:
    # The record button under his thumb: a black ring, the red button in it.
    x, z = W / 2 - 0.0135, HIGH - 0.018
    b.cyl((x, BACK - 0.001, z), 0.0055, 0.002, "y", RUBBER, segments=24)
    b.cyl((x, BACK - 0.0025, z), 0.0038, 0.0015, "y", RED, segments=24)


def flip_screen(b: Builder) -> tuple:
    """The flip screen, swung out from its hinge at the left: returns the
    screen's rectangle (x0, x1, z0, z1, y)."""
    length, height, thick = LCD
    x_in = -W / 2 - 0.0015
    x_out = x_in - length
    z0, z1 = LENS_Z - height / 2 + 0.002, LENS_Z + height / 2 + 0.002
    bevelled_box(b, (x_out, LCD_Y, z0), (x_in, LCD_Y + thick, z1), 0.0025, PANEL, 3)
    # The black bezel on its face to him: a frame round the screen's hole.
    sx0, sx1, sz0, sz1 = x_out + 0.0055, x_in - 0.0055, z0 + 0.0055, z1 - 0.0055
    fy0, fy1 = LCD_Y - 0.0018, LCD_Y + 0.0005
    for lo, hi in (((x_out + 0.0025, fy0, z0 + 0.0025), (x_in - 0.0025, fy1, sz0)),
                   ((x_out + 0.0025, fy0, sz1), (x_in - 0.0025, fy1, z1 - 0.0025)),
                   ((x_out + 0.0025, fy0, sz0 - 0.0005), (sx0, fy1, sz1 + 0.0005)),
                   ((sx1, fy0, sz0 - 0.0005), (x_in - 0.0025, fy1, sz1 + 0.0005))):
        b.box(lo, hi, GRILLE)
    # The hinge: a bright barrel at the panel's inner end, an arm into the body.
    zc = (z0 + z1) / 2
    b.cyl((x_in + 0.0012, LCD_Y + thick / 2, zc), 0.0035, height * 0.8, "z", METAL, segments=16)
    b.box((x_in - 0.001, LCD_Y + 0.001, zc - 0.012), (-W / 2 + 0.002, LCD_Y + thick - 0.001, zc + 0.012), PANEL)
    return (sx0, sx1, sz0, sz1, LCD_Y - 0.0012)


def strap(b: Builder, pad: Builder) -> None:
    """The padded hand strap along the right side at mid-height, standing off
    the body, into a bracket at each end. The strap itself is its own object
    (`_Strap`, in `pad`): in his hand it is hidden and his arm's own strap
    (tools/blender/build_protagonist.py), drawn over the back of his hand
    into the same brackets, takes its place; on Maya's shelf it shows."""
    z = STRAP_Z
    pts = [(W / 2 - 0.003, FRONT - 0.010, z), (STRAP_X - 0.002, FRONT - 0.020, z),
           (STRAP_X + 0.0015, FRONT - 0.036, z - 0.001), (STRAP_X + 0.0015, BACK + 0.030, z - 0.001),
           (STRAP_X - 0.002, BACK + 0.016, z), (W / 2 - 0.003, BACK + 0.008, z)]
    pad.tube(pts, 0.0085, RUBBER, 12, up=(1, 0, 0), section=(0.42, 1.4))
    for y in (FRONT - 0.010, BACK + 0.008):
        reach = STRAP_HALF[1] + 0.0016
        bevelled_box(b, (W / 2 - 0.004, y - 0.005, z - reach), (W / 2 + 0.0035, y + 0.005, z + reach), 0.0015, METAL, 2)


def screen(coll, rect) -> bpy.types.Object:
    x0, x1, z0, z1, y = rect
    mesh = bpy.data.meshes.new(f"{NAME}_Screen")
    mesh.materials.append(kit.material(SCREEN))
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, z)) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])
    face.normal_update()
    if face.normal.y > 0:          # it faces him: -Y
        face.normal_flip()
    uv = bm.loops.layers.uv.verify()
    for loop in face.loops:
        c = loop.vert.co
        loop[uv].uv = ((c.x - x0) / (x1 - x0), (c.z - z0) / (z1 - z0))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{NAME}_Screen", mesh)
    coll.objects.link(obj)
    return obj


def smooth(obj: bpy.types.Object, sharp_degrees: float = 32.0) -> None:
    """Smooth shading, with a hard edge wherever faces meet at more than
    `sharp_degrees`."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    limit = math.radians(sharp_degrees)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) != 2 or e.calc_face_angle(0.0) > limit)
    bm.to_mesh(obj.data)
    bm.free()


def report(objs) -> None:
    for o in objs:
        o.data.calc_loop_triangles()
        lo = Vector(map(min, *[v.co for v in o.data.vertices]))
        hi = Vector(map(max, *[v.co for v in o.data.vertices]))
        print(f"  {o.name}: {len(o.data.loop_triangles)} tris, {[s.material.name for s in o.material_slots if s.material]}, "
              f"bounds {tuple(round(c, 4) for c in lo)} .. {tuple(round(c, 4) for c in hi)}")


def main() -> None:
    kit.reset_scene()
    coll = kit.collection("Camcorder")
    b = Builder()
    body(b)
    lens(b)
    top(b)
    back(b)
    rect = flip_screen(b)
    pad = Builder()
    strap(b, pad)
    shell = b.build(NAME, coll)
    smooth(shell)
    band = pad.build(f"{NAME}_Strap", coll)
    smooth(band)
    lamp = Builder()
    lamp.cyl((REC_AT[0], FRONT + 0.0004, REC_AT[1]), 0.0018, 0.0024, "y", RED, segments=16)
    rec = lamp.build(f"{NAME}_RecLamp", coll)
    smooth(rec)
    objects = [shell, screen(coll, rect), rec, band]
    kit.export_glb(objects, OUT / f"{NAME}.glb")
    report(objects)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("CAMCORDER DONE")


if __name__ == "__main__":
    main()
