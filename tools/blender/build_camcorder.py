"""The investigator's camcorder (story bible v1.0 section 6; owner approved
5 Dec 2026; docs/investigation/04_camera_spec.md and 06 section 4). A cheap
consumer camcorder of today, the kind a small YouTube channel can afford:
a dark plastic body with a rounded top, a lens in a short barrel with a thin
bright ring, an infrared lamp under it, a small red REC lamp on the front, the
flip LCD swung out on its left side to face him, a fabric hand strap on its
right, a zoom rocker on top, a record button at the back, the battery behind.
No brand, no lettering.

    blender --background --factory-startup --python tools/blender/build_camcorder.py

Writes assets/models/camcorder/Camcorder_Handheld.glb and
art_source/blender/camcorder/camcorder.blend.
Blender axes: the lens looks along +Y (Godot -Z, the way the player looks), X
to the right, Z up. Pivot: the middle of the body. Hand-held, so it never
collides (spec "collision": "NONE"). Objects:
  Camcorder_Handheld         body, lens, strap, controls
  Camcorder_Handheld_Screen  the LCD's picture: 0..1 UVs, u left to right and
                             v bottom to top as he looks at it, so Godot can
                             show the live lens on it
  Camcorder_Handheld_RecLamp the red REC lamp (Godot lights it while
                             recording)
Sizes are written into tests/specs/camcorder.json from this design.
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

W, BACK, FRONT, LOW, HIGH = 0.055, -0.058, 0.050, -0.030, 0.018   # the body box
TOP_R = 0.0275                                                   # its rounded top: a half cylinder
TOP_Z = HIGH                                                     # axis of the rounded top
LENS_Z = 0.004                                                   # lens axis height
LENS_R, LENS_L = 0.021, 0.030                                    # barrel
BATTERY = (0.024, 0.014, -0.027, 0.012)                          # half width, depth, low, high
LCD_T, LCD_LEN, LCD_LOW, LCD_HIGH = 0.007, 0.064, -0.022, 0.026  # the flip screen, swung out
LCD_Y = 0.030                                                    # its back face (the screen) at this Y
STRAP_R = 0.006
BODY, LENS, FLASH, SCREEN, RED, STRAP, BRIGHT = ("phone_body", "phone_lens", "phone_flash", "phone_screen",
                                                 "lamp_tail_red", "fabric_rexine", "chrome")


def body(b: Builder) -> None:
    b.box((-W / 2, BACK, LOW), (W / 2, FRONT, HIGH), BODY)
    b.cyl((0.0, (BACK + FRONT) / 2 - 0.004, TOP_Z), TOP_R - 0.0005, FRONT - BACK - 0.012, "y", BODY, segments=16)
    # Lens: the barrel, a bright ring round its mouth, the glass set in it.
    # (Every part starts a millimetre inside the one it sits on: no shared planes.)
    mouth = FRONT - 0.001 + LENS_L
    b.cyl((0.0, mouth - LENS_L / 2, LENS_Z), LENS_R, LENS_L, "y", BODY, segments=24)
    b.torus((0.0, mouth - 0.001, LENS_Z), LENS_R - 0.002, 0.0025, "y", BRIGHT, seg=24, ring=8)
    b.cyl((0.0, mouth + 0.0005, LENS_Z), LENS_R - 0.006, 0.002, "y", LENS, segments=24)
    # Infrared lamp under the lens.
    b.cyl((0.0, FRONT + 0.002, LOW + 0.007), 0.0045, 0.006, "y", FLASH, segments=12)
    # Battery at the back.
    hw, depth, lo, hi = BATTERY
    b.box((-hw, BACK - depth, lo), (hw, BACK + 0.001, hi), BODY)
    # Record button at the back, zoom rocker on top.
    b.cyl((W / 2 - 0.012, BACK - depth - 0.0015, hi - 0.010), 0.0055, 0.004, "y", RED, segments=12)
    b.box((0.004, BACK + 0.010, TOP_Z + TOP_R - 0.003), (0.020, BACK + 0.026, TOP_Z + TOP_R + 0.004), BRIGHT)
    # Hand strap down the right side, front to back, standing off the body.
    x = W / 2 + STRAP_R * 0.8
    b.tube([(W / 2 - 0.002, FRONT - 0.006, HIGH - 0.004), (x + 0.004, FRONT - 0.026, HIGH - 0.018),
            (x + 0.006, (BACK + FRONT) / 2, LOW + 0.018), (x + 0.004, BACK + 0.022, HIGH - 0.018),
            (W / 2 - 0.002, BACK + 0.006, HIGH - 0.004)], STRAP_R, STRAP, 8, up=(1, 0, 0), section=(0.45, 2.2))
    # The flip LCD, swung out 90 degrees from its hinge at the left front edge,
    # its screen toward him (-Y).
    b.box((-W / 2 - LCD_LEN, LCD_Y, LCD_LOW), (-W / 2 - 0.0005, LCD_Y + LCD_T, LCD_HIGH), BODY)
    b.cyl((-W / 2 - 0.0025, LCD_Y + LCD_T / 2, (LCD_LOW + LCD_HIGH) / 2), 0.003, LCD_HIGH - LCD_LOW, "z", BRIGHT, segments=8)


def screen(coll) -> bpy.types.Object:
    """The LCD's picture, 1.5 mm proud of the panel's back face (ZFightAudit
    counts surfaces closer than 1 mm as one plane)."""
    x0, x1 = -W / 2 - LCD_LEN + 0.004, -W / 2 - 0.004
    z0, z1 = LCD_LOW + 0.004, LCD_HIGH - 0.004
    y = LCD_Y - 0.0015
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
    shell = b.build(NAME, coll)
    lamp = Builder()
    lamp.cyl((W / 2 - 0.008, FRONT + 0.0005, HIGH - 0.006), 0.0025, 0.003, "y", RED, segments=12)
    rec = lamp.build(f"{NAME}_RecLamp", coll)
    objects = [shell, screen(coll), rec]
    kit.export_glb(objects, OUT / f"{NAME}.glb")
    report(objects)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("CAMCORDER DONE")


if __name__ == "__main__":
    main()
