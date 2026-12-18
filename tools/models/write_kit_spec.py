"""Write tests/specs/<kit>_kit.json for a Poly Haven kit from the SOURCE
glTF files (art_source/polyhaven/), not from the built .blend/.glb, so the
asset validator checks the build against independent numbers.

    python tools/models/write_kit_spec.py clutter | household

Per piece:
  bounds     min/max of every vertex position in the source glTF (through its
             node transforms), converted to Blender axes (X width, Y depth,
             Z up), scaled, rolled, tilted and turned if the build script
             does that to the piece (SCALES, ROLLS, TILTS, TURNS), moved to its pivot
             (floor / ceiling / wall) and raised off it by the build script's
             LIFTS, if it is listed there
  materials  the library names the fetch script gives the glTF's materials
  max_tris   the source triangle count, rounded up to the next 100
  collision  COLONLY (hulls/box colliders) or NONE, from the build script's table
  objects    the piece and its collider, and each part that opens (the build
             script's MOVING_PARTS) with its own

A piece cut from a set (the build script's SUBSETS: one suitcase of a pair)
is measured over its own glTF nodes only, and lists only the materials those
use. The interior and urban specs were written by hand from Poly Haven's
published dimensions and are left alone.
"""
import ast
import json
import math
import pathlib
import struct
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from fetch_polyhaven_models import KITS, ROOT, SOURCES, material_name  # noqa: E402

BUILD_SCRIPT = ROOT / "tools" / "blender" / "build_interior_kit.py"
COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
FORMATS = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}


def build_table(name: str) -> dict:
    """A dict literal of the build script, e.g. <KIT>_PIECES: piece -> (pivot, collider)."""
    tree = ast.parse(BUILD_SCRIPT.read_text(encoding="utf-8"))
    for node in tree.body:
        if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == name:
            return ast.literal_eval(node.value)
    raise SystemExit(f"{name} not found in {BUILD_SCRIPT.name}")


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def node_matrix(node: dict):
    if "matrix" in node:
        m = node["matrix"]   # column-major
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    tx, ty, tz = node.get("translation", (0, 0, 0))
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    sx, sy, sz = node.get("scale", (1, 1, 1))
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[r[0][0] * sx, r[0][1] * sy, r[0][2] * sz, tx],
            [r[1][0] * sx, r[1][1] * sy, r[1][2] * sz, ty],
            [r[2][0] * sx, r[2][1] * sy, r[2][2] * sz, tz],
            [0, 0, 0, 1]]


def read_accessor(gltf: dict, buffers: list[bytes], index: int) -> list[tuple]:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    n = COMPONENTS[acc["type"]]
    fmt = "<" + FORMATS[acc["componentType"]] * n
    size = struct.calcsize(fmt)
    stride = view.get("byteStride", size)
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    data = buffers[view["buffer"]]
    return [struct.unpack_from(fmt, data, start + i * stride) for i in range(acc["count"])]


def measure(asset_id: str, keep: list[str] | None = None, turn_degrees: float = 0.0,
            scale: float = 1.0, tilt_degrees: float = 0.0,
            roll_degrees: float = 0.0) -> tuple[list[float], list[float], int, list[str]]:
    """Blender-axes bounds, triangle count and library material names.
    keep: only these glTF nodes (a piece cut from a set). In the build
    script's order: scale (its SCALES), roll_degrees about Blender Y (ROLLS),
    tilt_degrees about Blender X (TILTS), turn_degrees about Blender Z,
    anticlockwise seen from above (TURNS)."""
    folder = SOURCES / asset_id
    gltf = json.loads((folder / f"{asset_id}.gltf").read_text(encoding="utf-8"))
    buffers = [(folder / b["uri"]).read_bytes() for b in gltf["buffers"]]
    lo, hi, tris = [math.inf] * 3, [-math.inf] * 3, 0
    identity = [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]
    cos_t, sin_t = math.cos(math.radians(turn_degrees)), math.sin(math.radians(turn_degrees))
    cos_a, sin_a = math.cos(math.radians(tilt_degrees)), math.sin(math.radians(tilt_degrees))
    cos_r, sin_r = math.cos(math.radians(roll_degrees)), math.sin(math.radians(roll_degrees))
    used: set[int] = set()
    found: set[str] = set()

    def visit(index: int, parent) -> None:
        nonlocal tris
        node = gltf["nodes"][index]
        world = mat_mul(parent, node_matrix(node))
        if "mesh" in node and (keep is None or node.get("name") in keep):
            found.add(node.get("name", ""))
            for prim in gltf["meshes"][node["mesh"]]["primitives"]:
                if "material" in prim:
                    used.add(prim["material"])
                for x, y, z in read_accessor(gltf, buffers, prim["attributes"]["POSITION"]):
                    wx = world[0][0] * x + world[0][1] * y + world[0][2] * z + world[0][3]
                    wy = world[1][0] * x + world[1][1] * y + world[1][2] * z + world[1][3]
                    wz = world[2][0] * x + world[2][1] * y + world[2][2] * z + world[2][3]
                    bx, by, bz = wx * scale, -wz * scale, wy * scale   # glTF Y-up -> Blender Z-up
                    bx, bz = bx * cos_r + bz * sin_r, -bx * sin_r + bz * cos_r
                    by, bz = by * cos_a - bz * sin_a, by * sin_a + bz * cos_a
                    for axis, value in enumerate((bx * cos_t - by * sin_t, bx * sin_t + by * cos_t, bz)):
                        lo[axis] = min(lo[axis], value)
                        hi[axis] = max(hi[axis], value)
                count = (gltf["accessors"][prim["indices"]]["count"] if "indices" in prim
                         else gltf["accessors"][prim["attributes"]["POSITION"]]["count"])
                tris += count // 3
        for child in node.get("children", []):
            visit(child, world)

    for root in gltf["scenes"][gltf.get("scene", 0)]["nodes"]:
        visit(root, identity)
    if keep is not None and found != set(keep):
        raise SystemExit(f"{asset_id}: nodes {sorted(set(keep) - found)} not found")
    materials = gltf.get("materials", [])
    names = []
    for index, mat in enumerate(materials):
        if keep is not None and index not in used:
            continue
        name = material_name(asset_id, mat.get("name", asset_id), len(materials))
        if name not in names:
            names.append(name)
    return lo, hi, tris, names


# Pieces whose CC0 source has faces wound opposite ways to their neighbours
# (tools/blender/validate_assets.py counts the edges between them; found
# 11 Dec 2026, when that check came in). Allowed at that count until each is
# looked at by torch and fixed in the build script.
WINDING_ALLOW = {"Broom": 1}


def main() -> int:
    kit = sys.argv[1]
    subsets, turns = build_table("SUBSETS"), build_table("TURNS")
    scales, tilts, lifts = build_table("SCALES"), build_table("TILTS"), build_table("LIFTS")
    rolls, moving = build_table("ROLLS"), build_table("MOVING_PARTS")
    pieces = {}
    for piece, (pivot, collider) in build_table(f"{kit.upper()}_PIECES").items():
        source, keep = subsets.get(piece, (piece, None))
        asset_id = KITS[kit][source][0]
        lo, hi, tris, materials = measure(asset_id, keep, turns.get(piece, 0.0),
                                          scales.get(piece, 1.0), tilts.get(piece, 0.0), rolls.get(piece, 0.0))
        cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
        shift = {"floor": (-cx, -cy, -lo[2]), "ceiling": (-cx, -cy, -hi[2]),
                 "wall": (-cx, -hi[1], -(lo[2] + hi[2]) / 2)}[pivot]
        shift = (shift[0], shift[1], shift[2] + lifts.get(piece, 0.0))
        objects = [piece] + ([f"{piece}_Collision_COLONLY"] if collider else [])
        for part in moving.get(piece, {}).values():      # drawers and doors: a mesh and a hull each
            objects += [f"{piece}_{part}", f"{piece}_{part}_Collision_COLONLY"]
        pieces[piece] = {
            "objects": objects,
            "bounds": [[round(lo[i] + shift[i], 5) for i in range(3)], [round(hi[i] + shift[i], 5) for i in range(3)]],
            "collision": "COLONLY" if collider else "NONE",
            "materials": materials,
            "max_tris": (tris // 100 + 1) * 100,
        }
        if piece in WINDING_ALLOW:
            pieces[piece]["winding_allow"] = {piece: WINDING_ALLOW[piece]}
        print(f"  {piece}: {[round(hi[i] - lo[i], 4) for i in range(3)]} m, {tris} tris")
    spec = {
        "_comment": (f"Expected values for every {kit} kit piece. The meshes are CC0 Poly Haven models "
                     f"(assets/models/{kit}/CREDITS.md). Written by tools/models/write_kit_spec.py from the SOURCE "
                     "glTF files (vertex positions through the node transforms, source triangle counts, the fetch "
                     "script's material names), NOT read from the built assets. Blender axes (X width, Y depth, "
                     "Z up), metres. Pivot: floor pieces = centre of the footprint on the ground (a piece in the "
                     "build script's LIFTS stands that much clear of it); wall pieces = "
                     "centre of the back, on the wall plane (they stand out toward -Y = Godot +Z). Colliders are "
                     "convex hulls (of the parts, or one around a small piece) or the exact bounding box "
                     "(COLONLY), so the collider's bounds match the visuals."),
        "blend": f"art_source/blender/{kit}/{kit}_kit.blend",
        "glb_dir": f"res://assets/models/{kit}",
        "material_library": "assets/materials/kit",
        "tolerance_m": 0.0005,
        "collision_tolerance_m": 0.01,
        "pieces": pieces,
    }
    out = ROOT / "tests" / "specs" / f"{kit}_kit.json"
    out.write_text(json.dumps(spec, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
