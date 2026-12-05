"""The investigator's camcorder, rebuilt (owner, 5 Dec 2026: "the camcorder
model looks very crude we need to improve it drastically"). A compact
consumer camcorder of today (story bible v1.0 section 6), unbranded:

  body     a rounded shell (every edge bevelled, 7 mm), matte black plastic,
           a raised grip along its top-back where the zoom rocker sits, a satin
           grey side panel on the right under the strap
  lens     a stepped barrel: a satin collar, a silver ring, a ribbed focus ring,
           the front bezel and a short sun hood; coated glass, slightly domed,
           set back in it; the infrared lamp under it
  top      a microphone grille (two rows of holes) at the front, the zoom
           rocker (W/T) and a photo button at the back
  back     the battery, a red record button in a black ring under the thumb,
           a small knurled mode dial
  left     the flip screen swung out on its hinge to face him: a bevelled
           panel, a black bezel, the screen (`_Screen`, 0..1 UVs for the live
           picture) set in it
  right    the hand strap: a padded band from front to back, standing off the
           body, two buckles, its brackets
  bottom   a tripod socket
  front    the REC lamp (`_RecLamp`, lit by the game)

    blender --background --factory-startup --python tools/blender/build_camcorder.py

Writes assets/models/camcorder/Camcorder_Handheld.glb and
art_source/blender/camcorder/camcorder.blend. Blender axes: the lens looks
along +Y (Godot -Z), X to the right, Z up; pivot the middle of the body.
Hand-held: never collides. Materials are the kit's camcorder_* (assets/
materials/kit). Sizes are written into tests/specs/camcorder.json from this
design.
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402
from build_props_kit import Builder  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "camcorder"
BLEND = kit.ROOT / "art_source" / "blender" / "camcorder" / "camcorder.blend"
NAME = "Camcorder_Handheld"

BODY, PANEL, RUBBER, METAL, LENS, GRILLE, SCREEN, RED = (
    "camcorder_body", "camcorder_panel", "camcorder_rubber", "camcorder_metal", "camcorder_lens",
    "camcorder_grille", "phone_screen", "lamp_tail_red")

# The body: x -W/2..W/2, y BACK..FRONT, z LOW..HIGH.
W, BACK, FRONT, LOW, HIGH = 0.056, -0.058, 0.052, -0.032, 0.030
EDGE = 0.007                                  # its bevel
GRIP = (0.021, -0.054, 0.012, HIGH - 0.004, HIGH + 0.011)   # half width, y0, y1, z0, z1: the raised top grip
LENS_Z = 0.0                                   # the lens's axis
LCD = (0.068, 0.048, 0.0075)                   # the flip screen: length out from the body, height, thickness
LCD_Y = 0.020                                  # its face to him (-Y side) when swung out
STRAP_X = W / 2 + 0.010                        # the strap's outer line


def bevelled_box(b: Builder, lo, hi, radius: float, mat: str, segments: int = 4) -> None:
    """A box from `lo` to `hi` with every edge rounded (`radius`)."""
    before = set(b.bm.faces)
    b.box(lo, hi, mat)
    new = [f for f in b.bm.faces if f not in before]
    edges = list({e for f in new for e in f.edges})
    bmesh.ops.bevel(b.bm, geom=edges, offset=radius, offset_type="OFFSET", segments=segments,
                    profile=0.5, affect="EDGES", clamp_overlap=True)
    b._tag([f for f in b.bm.faces if f not in before], mat)


def lathe_y(b: Builder, profile, mat: str, segments: int = 32, at=(0.0, 0.0)) -> None:
    """A surface of revolution about the line x=at[0], z=at[1] along Y, from
    `profile`: (radius, y) points; a radius of 0 closes it on the axis."""
    bm = b.bm
    rows = []
    for r, y in profile:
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
    bevelled_box(b, (-hw, y0, z0), (hw, y1, z1), 0.006, BODY, 4)                   # the raised grip on top
    bevelled_box(b, (W / 2 - 0.0012, BACK + 0.012, LOW + 0.008), (W / 2 + 0.0012, FRONT - 0.016, HIGH - 0.010),
                 0.001, PANEL, 2)                                                    # the satin side panel (right)
    # The battery at the back, a little narrower than the body.
    bevelled_box(b, (-W / 2 + 0.004, BACK - 0.014, LOW + 0.004), (W / 2 - 0.004, BACK + 0.002, HIGH - 0.008),
                 0.003, PANEL, 3)
    # Tripod socket underneath: a dark disc.
    b.cyl((0.0, -0.01, LOW + 0.0002), 0.0045, 0.0012, "z", GRILLE, segments=16)


def lens(b: Builder) -> None:
    y = FRONT - 0.002
    lathe_y(b, [(0.0, y), (0.0262, y), (0.0262, y + 0.010),                          # the collar
                (0.0248, y + 0.0105), (0.0248, y + 0.012)], BODY)
    lathe_y(b, [(0.0249, y + 0.0118), (0.0262, y + 0.012), (0.0262, y + 0.0145), (0.0249, y + 0.015)], METAL)
    # The focus ring, ribbed: alternating radii.
    ribs = []
    for i in range(10):
        yy = y + 0.015 + i * 0.0012
        ribs += [(0.0254 if i % 2 == 0 else 0.0262, yy), (0.0262 if i % 2 == 0 else 0.0254, yy + 0.0006)]
    lathe_y(b, [(0.0247, y + 0.0148)] + ribs + [(0.0247, y + 0.0272)], RUBBER, segments=48)
    # The front bezel and a short sun hood, flaring a little.
    lathe_y(b, [(0.0245, y + 0.0268), (0.0258, y + 0.0275), (0.0258, y + 0.031), (0.0272, y + 0.0365),
                (0.0262, y + 0.037), (0.0215, y + 0.0335), (0.0200, y + 0.0315), (0.0200, y + 0.0300),
                (0.0, y + 0.0300)], BODY, segments=48)
    # The silver ring inside the hood, round the glass.
    lathe_y(b, [(0.0199, y + 0.0302), (0.0199, y + 0.0312), (0.0172, y + 0.0312), (0.0172, y + 0.0305)], METAL, 48)
    # The coated glass, domed.
    lathe_y(b, [(0.0171, y + 0.0306), (0.0150, y + 0.0315), (0.0100, y + 0.0324), (0.0, y + 0.0328)], LENS, 48)
    # The infrared lamp under the lens, behind dark red glass.
    b.cyl((0.0, FRONT + 0.0015, LOW + 0.0085), 0.0042, 0.004, "y", BODY, segments=20)
    b.cyl((0.0, FRONT + 0.0036, LOW + 0.0085), 0.0032, 0.001, "y", RED, segments=20)


def top(b: Builder) -> None:
    # The microphone grille: a dark plate, two rows of holes in it.
    bevelled_box(b, (-0.012, FRONT - 0.016, HIGH - 0.0008), (0.012, FRONT - 0.006, HIGH + 0.0008), 0.0007, PANEL, 1)
    for row in range(2):
        for i in range(7):
            x = -0.009 + i * 0.003
            b.cyl((x, FRONT - 0.013 + row * 0.004, HIGH + 0.0006), 0.0007, 0.0008, "z", GRILLE, segments=8)
    hw, y0, y1, z0, z1 = GRIP
    # The zoom rocker (W/T) on the grip, its middle a little proud.
    bevelled_box(b, (0.004, y0 + 0.012, z1 - 0.0005), (0.019, y0 + 0.024, z1 + 0.0035), 0.0012, PANEL, 2)
    b.cyl((0.0115, y0 + 0.018, z1 + 0.0038), 0.0012, 0.0008, "z", METAL, segments=12)
    # The photo button, ahead of it.
    b.cyl((0.0115, y0 + 0.034, z1 + 0.0006), 0.0035, 0.0024, "z", METAL, segments=20)


def back(b: Builder) -> None:
    # The record button under the thumb: a black ring, a red button in it.
    yb = BACK - 0.014
    b.cyl((W / 2 - 0.013, yb - 0.0008, HIGH - 0.016), 0.0072, 0.002, "y", RUBBER, segments=24)
    b.cyl((W / 2 - 0.013, yb - 0.0022, HIGH - 0.016), 0.0050, 0.0016, "y", RED, segments=24)
    # A small knurled mode dial on the back-left.
    for k in range(24):
        a = 2 * math.pi * k / 24
        r = 0.0065 if k % 2 == 0 else 0.0060
        b.box((-W / 2 + 0.012 + r * math.cos(a) - 0.0006, yb - 0.0026, HIGH - 0.016 + r * math.sin(a) - 0.0006),
              (-W / 2 + 0.012 + r * math.cos(a) + 0.0006, yb + 0.0004, HIGH - 0.016 + r * math.sin(a) + 0.0006), PANEL)
    b.cyl((-W / 2 + 0.012, yb - 0.0012, HIGH - 0.016), 0.0062, 0.0024, "y", PANEL, segments=24)


def flip_screen(b: Builder) -> tuple:
    """The flip screen, swung out from its hinge at the left front: returns
    the screen's rectangle (x0, x1, z0, z1, y)."""
    length, height, thick = LCD
    x_in = -W / 2 - 0.0015
    x_out = x_in - length
    z0, z1 = LENS_Z - height / 2 + 0.002, LENS_Z + height / 2 + 0.002
    bevelled_box(b, (x_out, LCD_Y, z0), (x_in, LCD_Y + thick, z1), 0.0025, PANEL, 3)
    # The black bezel on its face to him: a frame round the screen, which sits
    # in its hole 1.2 mm off the panel (ZFightAudit: closer than 1 mm is one plane).
    sx0, sx1, sz0, sz1 = x_out + 0.0055, x_in - 0.0055, z0 + 0.0055, z1 - 0.0055
    fy0, fy1 = LCD_Y - 0.0018, LCD_Y + 0.0005
    for lo, hi in (((x_out + 0.0025, fy0, z0 + 0.0025), (x_in - 0.0025, fy1, sz0)),
                   ((x_out + 0.0025, fy0, sz1), (x_in - 0.0025, fy1, z1 - 0.0025)),
                   ((x_out + 0.0025, fy0, sz0 - 0.0005), (sx0, fy1, sz1 + 0.0005)),
                   ((sx1, fy0, sz0 - 0.0005), (x_in - 0.0025, fy1, sz1 + 0.0005))):
        b.box(lo, hi, GRILLE)
    # The hinge: a barrel at the panel's inner end, into the body.
    b.cyl((x_in + 0.0012, LCD_Y + thick / 2, (z0 + z1) / 2), 0.0035, height * 0.8, "z", METAL, segments=16)
    b.box((x_in - 0.001, LCD_Y + 0.001, (z0 + z1) / 2 - 0.012), (-W / 2 + 0.002, LCD_Y + thick - 0.001, (z0 + z1) / 2 + 0.012), PANEL)
    return (sx0, sx1, sz0, sz1, LCD_Y - 0.0012)


def strap(b: Builder) -> None:
    """The padded hand strap down the right side, standing off the body."""
    pts = [(W / 2 - 0.002, FRONT - 0.010, HIGH - 0.006), (STRAP_X - 0.002, FRONT - 0.026, HIGH - 0.014),
           (STRAP_X + 0.002, FRONT - 0.050, LOW + 0.030), (STRAP_X + 0.002, BACK + 0.040, LOW + 0.024),
           (STRAP_X - 0.002, BACK + 0.016, HIGH - 0.014), (W / 2 - 0.002, BACK + 0.006, HIGH - 0.006)]
    b.tube(pts, 0.0085, RUBBER, 12, up=(1, 0, 0), section=(0.42, 1.9))
    # Its brackets at both ends, and two buckles.
    for y in (FRONT - 0.010, BACK + 0.006):
        bevelled_box(b, (W / 2 - 0.004, y - 0.005, HIGH - 0.012), (W / 2 + 0.003, y + 0.005, HIGH - 0.001), 0.0015, METAL, 2)
    for y in (FRONT - 0.030, BACK + 0.022):
        bevelled_box(b, (STRAP_X - 0.0038, y - 0.006, HIGH - 0.026), (STRAP_X + 0.0045, y + 0.006, HIGH - 0.010), 0.0012, PANEL, 2)


def screen(coll, rect) -> bpy.types.Object:
    x0, x1, z0, z1, y = rect
    mesh = bpy.data.meshes.new(f"{NAME}_Screen")
    mesh.materials.append(kit.material(SCREEN))
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, z)) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])
    face.normal_update()
    if face.normal.y > 0:          # faces him: -Y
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
    `sharp_degrees` (the bevels round the edges; the flats stay flat)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    limit = math.radians(sharp_degrees)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > limit:
            e.smooth = False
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
    strap(b)
    shell = b.build(NAME, coll)
    smooth(shell)
    lamp = Builder()
    lamp.cyl((W / 2 - 0.009, FRONT + 0.0004, HIGH - 0.008), 0.0022, 0.0024, "y", RED, segments=16)
    rec = lamp.build(f"{NAME}_RecLamp", coll)
    smooth(rec)
    objects = [shell, screen(coll, rect), rec]
    kit.export_glb(objects, OUT / f"{NAME}.glb")
    report(objects)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("CAMCORDER DONE")


if __name__ == "__main__":
    main()
