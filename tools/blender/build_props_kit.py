"""Builds the props kit and exports one .glb per piece.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background \
      --factory-startup --python tools/blender/build_props_kit.py

Outputs:
  assets/models/props/<Piece>.glb               game assets
  art_source/blender/props/props_kit.blend      editable source

Phone_Smartphone: the protagonist's phone, held in first person (reading
messages, flashlight). Generic and unbranded: 75 x 160 x 8 mm slab with
rounded corners, a screen on the front, a camera bump with lens and LED
flash on the back. Pivot = centre of the body. Blender axes: X width, Z
height, screen facing -Y (Godot +Z, i.e. toward a camera looking -Z at it).
`<name>_Screen` has 0..1 UVs (u left->right, v bottom->top as seen from the
front) so Godot can put a rendered UI on it. Hand-held: never collides, so
no collision objects (spec "collision": "NONE").
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import kit_lib as kit  # noqa: E402

OUT = kit.ROOT / "assets" / "models" / "props"
BLEND = kit.ROOT / "art_source" / "blender" / "props" / "props_kit.blend"

# Phone dimensions (metres)
W, H, T = 0.075, 0.16, 0.008
CORNER_R = 0.008
SCREEN_INSET = 0.0035
SCREEN_PROUD = 0.0012      # > 1 mm so it never shares a depth plane with the body
BUMP = (0.006, 0.026, 0.050, 0.074)      # x0, x1, z0, z1 on the back (front-view top right)
BUMP_T = 0.0015
LENS = 0.007
LED = 0.003
LED_CENTRE = (0.0195, 0.0560)            # x, z: the flashlight's origin (Godot side uses the same)


def rounded_slab(name: str, coll: bpy.types.Collection) -> bpy.types.Object:
    """Phone body: box with its four Y-parallel edges bevelled round."""
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(kit.material("phone_body"))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * W, v.co.y * T, v.co.z * H))
    edges = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().y) > 0.99]
    bmesh.ops.bevel(bm, geom=edges, offset=CORNER_R, segments=4, affect="EDGES", profile=0.5)
    kit._box_project_uvs(bm)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def screen(name: str, coll: bpy.types.Collection) -> bpy.types.Object:
    """Front glass: a quad just proud of the body, UVs 0..1 across it."""
    x0, x1 = -W / 2 + SCREEN_INSET, W / 2 - SCREEN_INSET
    z0, z1 = -H / 2 + SCREEN_INSET, H / 2 - SCREEN_INSET
    y = -T / 2 - SCREEN_PROUD
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(kit.material("phone_screen"))
    bm = bmesh.new()
    corners = [bm.verts.new((x, y, z)) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]
    face = bm.faces.new(corners)
    face.normal_update()
    if face.normal.y > 0:          # must face -Y (the front)
        face.normal_flip()
    uv = bm.loops.layers.uv.verify()
    for loop in face.loops:
        c = loop.vert.co
        loop[uv].uv = ((c.x - x0) / (x1 - x0), (c.z - z0) / (z1 - z0))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def phone():
    name = "Phone_Smartphone"
    coll = kit.collection("Props/Phone")
    body = rounded_slab(name, coll)
    back = T / 2
    details = kit.BoxMesh()
    details.add((BUMP[0], back, BUMP[2]), (BUMP[1], back + BUMP_T, BUMP[3]), "phone_body")
    # Lens (upper) and LED flash (lower) set into the bump.
    lx, lz = (BUMP[0] + BUMP[1]) / 2 - 0.004, BUMP[3] - 0.010
    details.add((lx - LENS / 2, back + BUMP_T, lz - LENS / 2), (lx + LENS / 2, back + BUMP_T + 0.0004, lz + LENS / 2),
                "phone_lens")
    ex, ez = LED_CENTRE
    details.add((ex - LED / 2, back + BUMP_T, ez - LED / 2), (ex + LED / 2, back + BUMP_T + 0.0004, ez + LED / 2),
                "phone_flash")
    bump = details.build(f"{name}_Camera", coll)
    return name, [body, screen(f"{name}_Screen", coll), bump]


def main() -> None:
    kit.reset_scene()
    pieces = [phone()]
    x = 0.0
    for name, objects in pieces:
        kit.export_glb(objects, OUT / f"{name}.glb")
        print(f"  exported {name}.glb  ({len(objects)} object(s))")
        kit.offset(objects, x)
        x += 0.5
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    print("KIT DONE", len(pieces), "pieces")


if __name__ == "__main__":
    main()
