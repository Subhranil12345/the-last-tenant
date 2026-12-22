"""A removable shop-window face over the Occupant's blank head.

The mould and its UVs share millimetre coordinates with mannequin_plastic.
Its pivot is the head joint, 12.5 mm forward of the character origin.
"""
import math
import pathlib
import sys

import bpy

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import kit_lib as kit  # noqa: E402

# Height above the joint, half-width, centre depth, falloff to the rim.
PROFILE = [(-75, 23, 85, 20), (-55, 48, 107, 48), (-35, 65, 117, 66),
           (-10, 73, 124, 73), (15, 80, 128, 83), (45, 84, 122, 78),
           (85, 83, 119, 73), (115, 71, 114, 53), (135, 56, 101, 39), (145, 35, 90, 18)]


def profile(z: float) -> tuple[float, float, float]:
    for i, (h, *hi) in enumerate(PROFILE[1:]):
        if z <= h:
            a, *lo = PROFILE[i]
            t = (z - a) / (h - a)
            return tuple(b + t * (c - b) for b, c in zip(lo, hi))
    raise ValueError(f"Outside the facial mould at {z} mm")


def relief(x: float, z: float) -> float:
    def bell(cx, cz, w, h):
        return math.exp(-((abs(x) - cx) / w) ** 2 - ((z - cz) / h) ** 2)

    eye = z - 48 - 0.12 * (abs(x) - 32)
    lid = (abs(x) - 32) / 16
    mouth = z + 23 + 0.002 * x * x
    lip = math.exp(-(x / 22) ** 4)
    return (6 * bell(32, 66, 22, 7) - 8 * bell(32, 48, 21, 13)
            + 4 * math.exp(-lid * lid - (eye / 6) ** 2)
            + 5 * bell(42, 24, 18, 17)
            + 10 * bell(0, 30, 8, 30) + 16 * bell(0, 8, 10, 10)
            + 6 * bell(10, 5, 5, 5) - 4 * bell(8, 2, 2.8, 2.6)
            - 2 * bell(0, -8, 3, 7)
            + lip * (5 * math.exp(-((mouth - 3) / 3.5) ** 2)
                     + 6 * math.exp(-((mouth + 4) / 4.5) ** 2)
                     - 3 * math.exp(-(mouth / 1.5) ** 2)) + 3 * bell(0, -46, 17, 11))


def export(name, verts, faces, uv) -> None:
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    layer = mesh.uv_layers.new()
    for loop in mesh.loops:
        layer.data[loop.index].uv = uv[loop.vertex_index]
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.materials.append(kit.material(name.lower()))
    part = bpy.data.objects.new(f"{name}_Detail", mesh)
    kit.collection("Mannequin").objects.link(part)
    kit.export_glb([part], kit.ROOT / f"assets/models/people/mannequin/{name}.glb")


def face() -> None:
    cols, rows = 72, 90
    verts, faces, uv = [], [], []
    for j in range(rows + 1):
        z = -75 + 220 * j / rows
        width, depth, fall = profile(z)
        for i in range(cols + 1):
            u = 2 * i / cols - 1
            x = width * u
            bevel = max(0, 1 - min(i, cols - i, j, rows - j) / 2.0)
            y = depth - fall * u * u + relief(x, z) - 12 * bevel ** 2
            verts.append((x * 0.001, (12.5 - y) * 0.001, z * 0.001))
            uv.append((0.5 + x / 180, (z + 80) / 230))
            if i and j:
                a = j * (cols + 1) + i
                faces.append((a - cols - 2, a - cols - 1, a, a - 1))
    export("Mannequin_Face", verts, faces, uv)


def apron() -> None:
    """Pleated shop apron, fitted over the cardigan in the fixed display pose."""
    verts, faces, uv = [], [], []
    # Height, half-width, distance forward, how far the cloth wraps back.
    sections = [(0.71, .2, .153, .048), (.88, .198, .175, .037), (1.03, .19, .162, .043),
                (1.11, .177, .16, .04), (1.16, .173, .168, .046), (1.21, .143, .171, .032),
                (1.38, .139, .185, .028), (1.46, .138, .162, .028), (1.49, .14, .143, .026)]
    cols = 40
    for j in range(49):
        z = .71 + j * .78 / 48
        for (z0, *a), (z1, *b) in zip(sections, sections[1:]):
            if z <= z1:
                w, depth, fall = [lo + (hi - lo) * (z - z0) / (z1 - z0) for lo, hi in zip(a, b)]
                break
        for i in range(cols + 1):
            u = 2 * i / cols - 1
            ripple = math.sin(u * 14 + z * 2) + 0.4 * math.cos(u * 25 - z * 3)
            pleat = ripple * (.002 + .009 * max(0, (1.1 - z) / .39))
            verts.append((w * u, -depth + fall * u * u + pleat, z + pleat * 0.35))
            uv.append((i / cols, j / 48))
            if i and j:
                a = len(verts) - 1
                faces.append((a - cols - 2, a - cols - 1, a, a - 1))
    for side in (-1, 1):
        for j, (z, y) in enumerate(((1.465, -.153), (1.51, -.119), (1.55, -.09), (1.58, -.055), (1.58, .0))):
            for dx in (-.017, .017):
                verts.append((side * .112 + dx, y, z))
                uv.append((.5 + dx * 2, .76 + .05 * j))
            if j:
                a = len(verts) - 1
                faces.append((a - 3, a - 2, a, a - 1))
    export("Mannequin_Apron", verts, faces, uv)


def main() -> None:
    kit.reset_scene()
    face()
    apron()
    bpy.ops.wm.save_as_mainfile(filepath=str(kit.ROOT / "art_source/blender/people/mannequin.blend"))


if __name__ == "__main__":
    main()
