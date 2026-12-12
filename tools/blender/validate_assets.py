"""Blender asset validation (testing spec A). Read-only: it never fixes anything.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup \
      --python tools/blender/validate_assets.py -- tests/specs/architecture_kit.json

Opens the .blend named in the spec and checks every piece against it:
naming, dimensions, applied transforms, mesh validity, loose/duplicate
geometry, materials, UVs, collision presence/naming/fit, unexpected or hidden
objects, triangle budget, consistent face winding (a face turned the wrong
way inside a mesh renders as a hole: the door's peephole, 11 Dec 2026; a
piece may name known exceptions in "winding_allow"), and, for a rigged
piece, that every looping animation ("-loop") ends in the pose it starts
in. Prints results in the TestSuite format, writes
test_reports/blender_asset_audit_<spec>.md, and exits with the number of failures.
"""
import json
import pathlib
import re
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

ROOT = pathlib.Path(__file__).resolve().parents[2]
NAME_RE = re.compile(r"^[A-Z][A-Za-z0-9]*(_[A-Za-z0-9]+)*$")
COLLISION_SUFFIXES = ("_COL", "_Collision_COLONLY", "_Proxy_COLONLY")


def bounds(objs) -> tuple[Vector, Vector]:
    """Union of local-space bounds (pieces are offset only by location for
    display; transforms must otherwise be identity, which is checked)."""
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for v in o.data.vertices:
            lo = Vector(map(min, lo, v.co))
            hi = Vector(map(max, hi, v.co))
    return lo, hi


def tris(obj) -> int:
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def flipped_edges(bm) -> int:
    """Edges between two faces wound opposite ways (both faces run the edge
    from the same vertex): one of the two faces is turned inside out."""
    count = 0
    for e in bm.edges:
        if len(e.link_faces) != 2:
            continue
        a, b = (next(l for l in f.loops if l.edge == e) for f in e.link_faces)
        if a.vert == b.vert:
            count += 1
    return count


def longest_edge(obj) -> float:
    """The longest edge (metres). A face stretched across the body (his
    jacket's cuff, 13 Dec 2026: 27 cm, a fin in his first-person arm) shows
    up here; the spec's "max_edge_m" names the meshes it limits."""
    co = [v.co for v in obj.data.vertices]
    return max(((co[e.vertices[0]] - co[e.vertices[1]]).length for e in obj.data.edges), default=0.0)


def geometry_problems(obj, winding_allow: int = 0) -> list[str]:
    problems = []
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    flipped = flipped_edges(bm)
    loose_verts = sum(1 for v in bm.verts if not v.link_edges)
    loose_edges = sum(1 for e in bm.edges if not e.link_faces)
    degenerate = sum(1 for f in bm.faces if f.calc_area() < 1e-8)
    kd = KDTree(len(bm.verts))
    for v in bm.verts:
        kd.insert(v.co, v.index)
    kd.balance()
    duplicates = sum(1 for v in bm.verts if len(kd.find_range(v.co, 1e-5)) > 1) // 2
    bm.free()
    copy = mesh.copy()  # validate a copy so nothing in the file is changed
    invalid = copy.validate(verbose=False)
    bpy.data.meshes.remove(copy)
    if invalid:
        problems.append("mesh.validate() reports corrupt data")
    if loose_verts or loose_edges:
        problems.append(f"loose geometry: {loose_verts} verts, {loose_edges} edges")
    if degenerate:
        problems.append(f"{degenerate} zero-area faces")
    if duplicates:
        problems.append(f"{duplicates} duplicate vertices")
    if flipped > winding_allow:
        problems.append(f"{flipped} edges between faces wound opposite ways (allowed {winding_allow}): "
                        "a face is turned inside out")
    return problems


def loop_problems(rig) -> list[str]:
    """Every looping animation (its NLA track named "...-loop") must end in
    the pose it starts in, bone by bone; a first frame keyed wrong (11 Dec
    2026: Maya's Talk began bowed with her arms up) fails here."""
    problems = []
    anim = rig.animation_data
    if anim is None:
        return problems
    for track in anim.nla_tracks:
        if not track.name.endswith("-loop"):
            continue
        for strip in track.strips:
            action = strip.action
            slot = getattr(strip, "action_slot", None) or (action.slots[0] if action.slots else None)
            curves = []
            for layer in action.layers:
                for st in layer.strips:
                    bag = st.channelbag(slot) if slot else None
                    if bag:
                        curves += list(bag.fcurves)
            first, last = action.frame_range
            quats: dict = {}
            bad = []
            for fc in curves:
                a, b = fc.evaluate(first), fc.evaluate(last)
                if fc.data_path.endswith("rotation_quaternion"):
                    q = quats.setdefault(fc.data_path, [[0.0] * 4, [0.0] * 4])
                    q[0][fc.array_index], q[1][fc.array_index] = a, b
                elif abs(a - b) > 0.001:
                    bad.append(fc.data_path)
            for path, (qa, qb) in quats.items():
                if abs(sum(x * y for x, y in zip(qa, qb))) < 0.9998:      # about 2 degrees apart
                    bad.append(path)
            if bad:
                bones = sorted({p.split('"')[1] for p in bad if '"' in p})
                problems.append(f"{track.name}: ends in another pose than it starts in "
                                f"({len(bones)} bones: {', '.join(bones[:6])}{' ...' if len(bones) > 6 else ''})")
    return problems


def validate_piece(name: str, spec: dict, cfg: dict, report: dict) -> list[str]:
    fails = []
    objs = {n: bpy.data.objects.get(n) for n in spec["objects"]}
    missing = [n for n, o in objs.items() if o is None]
    if missing:
        return [f"missing objects: {missing}"]
    objs = list(objs.values())
    visual = [o for o in objs if not o.name.endswith(("_COLONLY",))]
    collision = [o for o in objs if o.name.endswith(COLLISION_SUFFIXES)]

    # A rigged piece lists its armature (<Piece>_Rig): named like the rest, not measured.
    rigs = [o for o in objs if o.type == "ARMATURE" and o.name.endswith("_Rig")]
    # Empties a scene attaches things to (<Name>Socket: the guard's KeysSocket):
    # named like the rest, not measured.
    rigs += [o for o in objs if o.type == "EMPTY" and o.name.endswith("Socket")]
    objs = [o for o in objs if o not in rigs]
    visual = [o for o in visual if o not in rigs]
    for o in rigs:
        if not NAME_RE.match(o.name) or re.search(r"\.\d{3}$", o.name):
            fails.append(f"bad name '{o.name}'")
        if o.type == "ARMATURE":
            fails += [f"{o.name}: {p}" for p in loop_problems(o)]
    for o in objs:
        if not NAME_RE.match(o.name) or re.search(r"\.\d{3}$", o.name):
            fails.append(f"bad name '{o.name}'")
        if o.type != "MESH":
            fails.append(f"{o.name} is a {o.type}, expected MESH")
            continue
        if (o.scale - Vector((1, 1, 1))).length > 1e-6 or Vector(o.rotation_euler).length > 1e-6:
            fails.append(f"{o.name}: transforms not applied (scale {tuple(o.scale)}, rot {tuple(o.rotation_euler)})")
        fails += [f"{o.name}: {p}" for p in geometry_problems(o, spec.get("winding_allow", {}).get(o.name, 0))]
        limit = spec.get("max_edge_m", {}).get(o.name)
        if limit is not None:
            longest = longest_edge(o)
            if longest > limit:
                fails.append(f"{o.name}: an edge {longest * 1000:.0f} mm long (at most {limit * 1000:.0f} mm): "
                             "a face is stretched (a fin)")
        if o.hide_get() or o.hide_viewport:
            fails.append(f"{o.name} is hidden")

    lo, hi = bounds(visual)
    want_lo, want_hi = Vector(spec["bounds"][0]), Vector(spec["bounds"][1])
    err = max(max(abs(a - b) for a, b in zip(lo, want_lo)), max(abs(a - b) for a, b in zip(hi, want_hi)))
    if err > spec.get("tolerance_m", cfg["tolerance_m"]):      # organic pieces may set their own
        fails.append(f"dimensions {tuple(round(x, 4) for x in hi - lo)} at {tuple(round(x, 4) for x in lo)}, "
                     f"expected {tuple(want_hi - want_lo)} at {tuple(want_lo)} (off by {err:.4f} m)")

    library = ROOT / cfg["material_library"]
    used, missing_mats = set(), []
    for o in visual:
        if not o.data.uv_layers:
            fails.append(f"{o.name}: no UV map")
        slots = [s.material for s in o.material_slots]
        if not slots or any(m is None for m in slots):
            fails.append(f"{o.name}: empty material slot")
        for m in slots:
            if m:
                used.add(m.name)
                if not (library / f"{m.name}.tres").exists():
                    missing_mats.append(m.name)
    if missing_mats:
        fails.append(f"materials not in the Godot library: {sorted(set(missing_mats))}")
    if used != set(spec["materials"]):
        fails.append(f"materials {sorted(used)}, expected {sorted(spec['materials'])}")

    collision_status = "missing"
    if spec["collision"] == "NONE":     # hand-held props: must NOT collide
        collision_status = "none (hand-held / overhead, never collides)"
        if collision:
            fails.append(f"a no-collision prop has collision objects: {[o.name for o in collision]}")
    elif not collision:
        fails.append("no collision object (needs _COL or _Collision_COLONLY)")
    elif spec["collision"] == "COL":
        collision_status = "exact (generated from the visible mesh)"
    else:
        clo, chi = bounds([o for o in collision if o.name.endswith("_COLONLY")])
        cerr = max(max(abs(a - b) for a, b in zip(clo, lo)), max(abs(a - b) for a, b in zip(chi, hi)))
        collision_status = f"separate collider, off by {cerr * 100:.2f} cm"
        if cerr > cfg["collision_tolerance_m"]:
            fails.append(f"collision differs from visuals by {cerr * 100:.2f} cm (max 1 cm)")

    tri_count = sum(tris(o) for o in visual)
    if tri_count > spec["max_tris"]:
        fails.append(f"{tri_count} triangles, budget {spec['max_tris']}")
    report.update(dims=tuple(round(x, 4) for x in hi - lo), tris=tri_count,
                  missing=sorted(set(missing_mats)), collision=collision_status)
    return fails


def main() -> int:
    spec_path = ROOT / sys.argv[sys.argv.index("--") + 1]
    cfg = json.loads(spec_path.read_text(encoding="utf-8"))
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / cfg["blend"]))
    print(f"\n[Blender asset audit: {cfg['blend']}]")

    failures = 0
    rows = []
    for name, spec in cfg["pieces"].items():
        info: dict = {}
        fails = validate_piece(name, spec, cfg, info)
        status = "PASS" if not fails else "FAIL"
        rows.append((name, status, fails, info))
        if fails:
            failures += 1
            print(f"  FAIL  {name}")
            for f in fails:
                print(f"        {f}")
        else:
            print(f"  ok    {name}: {info['dims']} m, {info['tris']} tris, collision {info['collision']}")

    known = {o for p in cfg["pieces"].values() for o in p["objects"]}
    unexpected = sorted(o.name for o in bpy.data.objects if o.name not in known)
    if unexpected:
        failures += 1
        print(f"  FAIL  unexpected objects in the file: {unexpected}")
    else:
        print("  ok    no unexpected objects in the file")

    out = ROOT / "test_reports" / f"blender_asset_audit_{spec_path.stem}.md"
    out.parent.mkdir(exist_ok=True)
    lines = [f"# Blender asset audit: {cfg['blend']}", "",
             "| Asset | Status | Dimensions (m) | Triangles | Missing materials | Collision | Failed checks |",
             "|---|---|---|---|---|---|---|"]
    for name, status, fails, info in rows:
        lines.append(f"| {name} | {status} | {info.get('dims', '-')} | {info.get('tris', '-')} | "
                     f"{', '.join(info.get('missing', [])) or '-'} | {info.get('collision', '-')} | "
                     f"{'<br>'.join(fails) or '-'} |")
    if unexpected:
        lines += ["", f"Unexpected objects: {unexpected}"]
    out.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"\n{'PASS' if failures == 0 else 'FAIL'} - {failures} failure(s)")
    return failures


if __name__ == "__main__":
    code = main()
    sys.stdout.flush()
    sys.exit(code)
