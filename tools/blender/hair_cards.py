"""Hair for The Last Tenant's people, made of cards (owner, 11 Dec 2026: "we
need to build the characters ... high quality and detailed all of them").
MakeHuman's own hair is a few wide sheets that read as a helmet; this grows
the hair instead, strand by strand, and lays a card (a thin strip with a
painted clump of hairs on it) along each.

How it is made:
  roots    spread over the body's "scalp" vertex group (MakeHuman's base
           mesh has one), area-weighted and kept apart from each other
  strands  each root grows a strand in short steps: first combed along the
           scalp away from the parting (or down from the crown), held
           just off the head; gravity takes it more and more as it goes,
           and wherever it would go into the body or the clothes it is
           pushed back out to its layer's height above them, so it lies
           over the head, falls from its widest part, rests on the
           shoulders and runs down the back (or the chest, for a lock
           sent forward)
  layers   three: an under layer (wide, dense, close to the scalp: no skin
           shows through), a middle one and a top one (narrower, wispier,
           further out), plus a few stray hairs
  cards    each strand becomes a strip lying flat on the surface under it,
           tapered to the tip; U runs along the hair (root 0, tip 1: Godot's
           tangent follows it, for the anisotropic shine), V across, into
           one of the atlas's slots
  atlas    painted here (numpy): rows of hair clumps, each strand a thin
           wavy line, thinning and ending at different lengths; RGB is the
           brightness of each hair (the material's colour multiplies it),
           alpha its coverage
  skin     the root of each strand on the head bone, blending down its
           length into the weights of the body under it (neck, shoulders,
           spine), so it rests on the shoulders when the head turns

The scalp under the hair is painted the hair's colour by paint_scalp(), so
what shows between the cards is hair, not bright skin.

Blender axes: MakeHuman people face -Y, feet on z = 0.
"""
import math
import pathlib
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

DOWN = Vector((0.0, 0.0, -1.0))


# --- The atlas ------------------------------------------------------------------------------

def paint_atlas(path: pathlib.Path, *, slots: int = 8, size: tuple[int, int] = (2048, 1024), seed: int = 1,
                strands: tuple[int, int] = (34, 60), wave: float = 1.6, tip_spread: float = 0.35,
                thickness: tuple[float, float] = (1.3, 2.4), short_from: float = 0.55) -> None:
    """The hair atlas: `slots` rows (V) of clumps running along U (root at
    U 0, tip at U 1). Each clump has `strands` hairs (min, max), each a wavy
    line `thickness` px wide (root, thinning to 40% at its tip), ending
    somewhere after `short_from` of the length; `tip_spread` how far the
    hairs fan out (fraction of the slot) toward the tips, `wave` px of wave.
    Saved as a PNG with alpha (straight, not premultiplied)."""
    rng = np.random.default_rng(seed)
    w, h = size
    slot_h = h // slots
    alpha = np.zeros((h, w), dtype=np.float32)
    shade = np.zeros((h, w), dtype=np.float32)
    weight = np.zeros((h, w), dtype=np.float32)
    u = (np.arange(w) + 0.5) / w
    for s in range(slots):
        top = s * slot_h
        margin = max(3, slot_h // 16)
        lo, hi = top + margin, top + slot_h - margin
        mid = (lo + hi) / 2
        half = (hi - lo) / 2
        count = int(rng.integers(*strands))
        for _ in range(count):
            start = rng.uniform(-0.92, 0.92)                    # across the slot, at the root
            spread = start * (1.0 + tip_spread * rng.uniform(0.3, 1.0))
            end = rng.uniform(short_from, 1.0) if rng.random() < 0.7 else rng.uniform(0.9, 1.0)
            freq = rng.uniform(1.5, 4.0)
            phase = rng.uniform(0, 2 * math.pi)
            amp = wave * rng.uniform(0.4, 1.3)
            yc = mid + half * (start + (spread - start) * u ** 1.4) + amp * np.sin(2 * math.pi * freq * u + phase)
            th = rng.uniform(*thickness) * (1.0 - 0.6 * np.clip(u / end, 0, 1))
            fade = np.clip((end - u) / 0.08, 0.0, 1.0) * np.clip(u / 0.07, 0.0, 1.0) ** 0.7   # hairs come out from under others
            bright = rng.uniform(0.55, 1.0)
            r = int(math.ceil(thickness[1])) + 2
            base = np.floor(yc).astype(int)
            for dy in range(-r, r + 1):
                rows = base + dy
                ok = (rows >= top) & (rows < top + slot_h)
                cover = np.clip(th / 2 + 0.5 - np.abs(rows + 0.5 - yc), 0.0, 1.0) * fade
                cols = np.nonzero(ok & (cover > 0))[0]
                if cols.size == 0:
                    continue
                rr = rows[cols]
                a = cover[cols]
                alpha[rr, cols] = 1.0 - (1.0 - alpha[rr, cols]) * (1.0 - a)
                shade[rr, cols] += a * bright
                weight[rr, cols] += a
    rgb = np.where(weight > 1e-4, shade / np.maximum(weight, 1e-4), 0.8)
    rgb *= 0.75 + 0.25 * np.clip(u / 0.25, 0, 1)[None, :]          # darker at the roots
    img_px = np.zeros((h, w, 4), dtype=np.float32)
    img_px[..., 0] = img_px[..., 1] = img_px[..., 2] = rgb
    img_px[..., 3] = np.clip(alpha * 1.15, 0, 1)
    name = path.stem
    img = bpy.data.images.get(name) or bpy.data.images.new(name, w, h, alpha=True)
    if tuple(img.size) != (w, h):
        img.scale(w, h)
    img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(img_px.ravel())
    path.parent.mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    print(f"  hair atlas {path.name}: {w} x {h}, {slots} slots, coverage {float(alpha.mean()):.2f}")


# --- Roots ----------------------------------------------------------------------------------

def scalp_faces(body: bpy.types.Object, group: str = "scalp", threshold: float = 0.5) -> list[tuple]:
    """(corners, normal, area) of the faces whose every vertex is in `group`."""
    gi = body.vertex_groups[group].index
    member = {v.index for v in body.data.vertices if any(g.group == gi and g.weight > threshold for g in v.groups)}
    m = body.matrix_world
    out = []
    for p in body.data.polygons:
        if all(i in member for i in p.vertices):
            corners = [m @ body.data.vertices[i].co for i in p.vertices]
            out.append((corners, (m.to_3x3() @ p.normal).normalized(), p.area))
    return out


def sample_roots(faces: list[tuple], count: int, spacing: float, rng: random.Random,
                 keep=None) -> list[tuple[Vector, Vector]]:
    """`count` points on the faces (area-weighted), none nearer than
    `spacing` to another (fewer if they do not fit); `keep(point)` may
    refuse a point."""
    areas = [f[2] for f in faces]
    total = sum(areas)
    cum, acc = [], 0.0
    for a in areas:
        acc += a / total
        cum.append(acc)
    from bisect import bisect_left
    picked: list[tuple[Vector, Vector]] = []
    tree_pts: list[Vector] = []
    tries = 0
    while len(picked) < count and tries < count * 40:
        tries += 1
        corners, normal, _ = faces[min(bisect_left(cum, rng.random()), len(faces) - 1)]
        a, b = rng.random(), rng.random()
        if a + b > 1:
            a, b = 1 - a, 1 - b
        tri = corners[:3] if len(corners) == 3 or rng.random() < 0.5 else [corners[0], corners[2], corners[3]]
        p = tri[0] + (tri[1] - tri[0]) * a + (tri[2] - tri[0]) * b
        if keep and not keep(p):
            continue
        if tree_pts and min((p - q).length for q in tree_pts[-400:]) < spacing:
            # cheap check on the recent ones, then the full one
            continue
        if tree_pts:
            kd = KDTree(len(tree_pts))
            for i, q in enumerate(tree_pts):
                kd.insert(q, i)
            kd.balance()
            if kd.find(p)[2] < spacing:
                continue
        picked.append((p, normal))
        tree_pts.append(p)
    return picked


# --- Strands --------------------------------------------------------------------------------

class Colliders:
    """What the hair may not go into: the body and the clothes, as one BVH
    of their evaluated meshes (in world space), with the body's own for
    the weights."""

    def __init__(self, objects: list[bpy.types.Object]):
        dg = bpy.context.evaluated_depsgraph_get()
        verts, polys = [], []
        for obj in objects:
            ev = obj.evaluated_get(dg)
            me = ev.to_mesh()
            base = len(verts)
            verts += [obj.matrix_world @ v.co for v in me.vertices]
            polys += [[base + i for i in p.vertices] for p in me.polygons]
            ev.to_mesh_clear()
        self.bvh = BVHTree.FromPolygons(verts, polys, all_triangles=False, epsilon=0.0)

    def push_out(self, p: Vector, height: float) -> tuple[Vector, Vector, float]:
        """`p` moved out to `height` above the surface if it is nearer or
        inside; returns (point, the surface's normal there, distance)."""
        loc, nrm, _, dist = self.bvh.find_nearest(p)
        if loc is None:
            return p, Vector((0, 0, 1)), 1.0
        side = (p - loc).dot(nrm)
        if side < height:
            return loc + nrm * height, nrm, height
        return p, nrm, side


def grow(root: Vector, normal: Vector, comb: Vector, *, length: float, step: float, height: float,
         colliders: Colliders, lift: float = 0.35, gravity: tuple[float, float] = (0.02, 0.32),
         fall_after: float = 0.06, bias: Vector | None = None, bias_after: float = 0.15,
         wave: tuple[float, float] = (0.0, 0.08), hug: float = 0.0, hug_below: float = -0.3,
         hug_above: float = -1e9, shoulders: float = -1e9, rng: random.Random | None = None) -> list[Vector]:
    """One strand from `root` (on the scalp, `normal` out of it) combed along
    `comb` (made tangent to the scalp here), `length` long in steps of
    `step`, held `height` off the surface. Gravity's pull per step goes from
    gravity[0] to gravity[1] over the first `fall_after` of length; `bias`
    (a direction) is added after `bias_after` until it is past the shoulders
    (a lock sent forward over the shoulder). `wave` (amplitude, wavelength) bends it a little side to side.

    For its first `hug` metres, while it is above `hug_above` (z) and the
    surface under it faces up more than `hug_below` (the normal's z), it
    lies on the head `height` off it: hair follows the skull until it passes
    its widest part, and only then falls. In the 12 cm below `shoulders`
    (z), where it lands on a shoulder's top (outside the neck, the surface
    facing up and out) and would slide out along it, it slides off to the
    front (a strand with a `bias`) or the back instead (people face -Y, the
    body's middle at x = 0)."""
    rng = rng or random.Random(0)
    n = normal.normalized()
    c = (comb - n * comb.dot(n))
    c = c.normalized() if c.length > 1e-6 else Vector((0, 0, -1))
    d = (c + n * lift).normalized()
    p = root + n * min(height, 0.002)
    pts = [p.copy()]
    travelled = 0.0
    phase = rng.uniform(0, 2 * math.pi)
    off = Vector((0.0, -1.0 if bias is not None else 1.0, 0.0))
    while travelled < length:
        k = min(1.0, travelled / max(fall_after, 1e-6))
        g = gravity[0] + (gravity[1] - gravity[0]) * k
        d = (d + DOWN * g).normalized()
        if bias is not None and travelled > bias_after and p.z > shoulders - 0.08:
            d = (d + bias * 0.12).normalized()
        q = p + d * step
        h = height if travelled > 0.01 else min(height, 0.002 + travelled * 0.5)
        q, nrm, gap = colliders.push_out(q, h)
        if travelled < hug and q.z > hug_above and nrm.z > hug_below and gap < h + 0.04:
            q = q - nrm * (gap - h)
        outward = 1.0 if q.x >= 0 else -1.0
        if (shoulders - 0.12 < q.z < shoulders and nrm.z > 0.3 and abs(q.x) > 0.06
                and nrm.x * outward > 0.1 and (q.x - p.x) * outward > 0):
            q.x -= (q.x - p.x) * 0.85                    # not out along the shoulder's top,
            q += off * step * 0.35                       # but off it, front or back
            q, nrm, gap = colliders.push_out(q, h)
        if wave[0] > 0 and wave[1] > 0:
            side = d.cross(nrm)
            if side.length > 1e-6:
                q += side.normalized() * wave[0] * math.sin(phase + 2 * math.pi * travelled / wave[1]) * 0.15
        moved = q - p
        if moved.length < 1e-6:
            break
        d = moved.normalized()
        travelled += moved.length
        p = q
        pts.append(p.copy())
    return pts


def relax(pts: list[Vector], colliders: Colliders, height: float, passes: int = 3) -> list[Vector]:
    """Smooths a strand's kinks (the root stays), keeping it off the body."""
    pts = [p.copy() for p in pts]
    for _ in range(passes):
        for i in range(1, len(pts) - 1):
            pts[i] = pts[i].lerp((pts[i - 1] + pts[i + 1]) / 2, 0.5)
            pts[i], _, _ = colliders.push_out(pts[i], height)
    return pts


# --- Cards ----------------------------------------------------------------------------------

def card(bm: bmesh.types.BMesh, uv, pts: list[Vector], colliders: Colliders, *, width: float, slot: int,
         slots: int, taper: float = 0.35, flip: bool = False) -> list[tuple[bmesh.types.BMVert, float, Vector]]:
    """A strip along `pts`, lying flat on the surface under it, `width` wide
    at the root, narrowing to `taper` of that at the tip; UV U along it (0
    root, 1 tip), V across the atlas slot `slot`. Returns each vertex with
    its fraction along the strand and the point on the strand it hangs from."""
    total = sum((b - a).length for a, b in zip(pts, pts[1:])) or 1e-6
    along = [0.0]
    for a, b in zip(pts, pts[1:]):
        along.append(along[-1] + (b - a).length / total)
    v0, v1 = slot / slots, (slot + 1) / slots
    if flip:
        v0, v1 = v1, v0
    rows = []
    out = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        _, nrm, _ = colliders.push_out(p, 0.0)
        side = t.cross(nrm)
        if side.length < 1e-6:
            side = t.cross(Vector((0, 1, 0)))
        side.normalize()
        half = width * (1.0 - (1.0 - taper) * along[i] ** 1.2) / 2
        a = bm.verts.new(p - side * half)
        b = bm.verts.new(p + side * half)
        rows.append((a, b))
        out += [(a, along[i], p), (b, along[i], p)]
    for i in range(len(rows) - 1):
        a0, b0 = rows[i]
        a1, b1 = rows[i + 1]
        f = bm.faces.new((a0, b0, b1, a1))
        f.smooth = True
        for loop, (uu, vv) in zip(f.loops, ((along[i], v0), (along[i], v1), (along[i + 1], v1), (along[i + 1], v0))):
            loop[uv].uv = (uu, vv)
    return out


# --- Skinning -------------------------------------------------------------------------------

def bone_weights_at(body: bpy.types.Object, bones: set[str]):
    """A function: world point -> the bone weights of the body's nearest
    vertex (normalised)."""
    m = body.matrix_world
    kd = KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        kd.insert(m @ v.co, v.index)
    kd.balance()
    names = {g.index: g.name for g in body.vertex_groups if g.name in bones}
    table = []
    for v in body.data.vertices:
        w = {names[g.group]: g.weight for g in v.groups if g.group in names and g.weight > 0.0}
        if not w:                               # an arm's vertex: the clavicle it hangs from
            w = {"spine_03": 1.0}
        s = sum(w.values()) or 1.0
        table.append({k: x / s for k, x in w.items()})

    def at(p: Vector) -> dict[str, float]:
        return table[kd.find(p)[1]]
    return at


ARM_BONES = ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")


def skin_hair(obj: bpy.types.Object, rig: bpy.types.Object, body: bpy.types.Object,
              verts: list[tuple[int, float, Vector, float]], head: str = "head", hold: float = 0.16,
              blend: float = 0.12) -> None:
    """Weights each card vertex (index, fraction along, strand point, metres
    from the root): on `head` for the first `hold` metres of its strand,
    then over `blend` metres into the weights of the body under it, the
    arms' bones left out (hair on a shoulder stays on the torso when the
    arm moves)."""
    bones = {b.name for b in rig.data.bones if not b.name.startswith(ARM_BONES)}
    at = bone_weights_at(body, bones)
    groups: dict[str, bpy.types.VertexGroup] = {}
    for index, _, point, metres in verts:
        k = min(1.0, max(0.0, (metres - hold) / blend))
        k = k * k * (3 - 2 * k)
        w = {head: 1.0 - k}
        if k > 0:
            under = at(point) or {"spine_03": 1.0}
            for name, x in under.items():
                w[name] = w.get(name, 0.0) + x * k
        for name, x in w.items():
            if x <= 1e-4:
                continue
            if name not in groups:
                groups[name] = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
            groups[name].add([index], x, "REPLACE")
    obj.modifiers.new("Armature", "ARMATURE").object = rig
    obj.parent = rig


# --- Grooming --------------------------------------------------------------------------------

ROOTS: dict[str, list[Vector]] = {}     # groom(): the roots of each hair mesh made, by name (paint_scalp)


def groom(name: str, body: bpy.types.Object, rig: bpy.types.Object, colliders: Colliders, *,
          layers: list[dict], comb, slots: int, seed: int = 1, keep=None, material: str = "") -> bpy.types.Object:
    """The hair: for each layer (dict: count, spacing, length (min, max),
    height, width, step, gravity, fall_after, lift, wave, hug, hug_below,
    hug_above, shoulders (see grow), slots (which atlas slots), taper, bias
    (point -> direction or None), length_at and height_at (point -> a
    factor on the length and on the height: a man's short, flat sides and
    longer, fuller top)), roots on
    the scalp, strands grown with `comb(point, normal) -> direction`, cards
    along them. One mesh, skinned to `rig`, material `material`."""
    rng = random.Random(seed)
    faces = scalp_faces(body)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    meta: list[tuple[bmesh.types.BMVert, float, Vector, float]] = []
    total_cards = 0
    ROOTS[name] = []
    for layer in layers:
        roots = sample_roots(faces, layer["count"], layer["spacing"], rng, keep)
        ROOTS[name] += [p.copy() for p, _ in roots]
        for p, n in roots:
            length = rng.uniform(*layer["length"])
            if layer.get("length_at"):
                length *= layer["length_at"](p)
            height = layer["height"] * (layer["height_at"](p) if layer.get("height_at") else 1.0)
            bias = layer.get("bias")
            pts = grow(p, n, comb(p, n), length=length, step=layer["step"], height=height,
                       colliders=colliders, lift=layer.get("lift", 0.35), gravity=layer.get("gravity", (0.02, 0.3)),
                       fall_after=layer.get("fall_after", 0.06), bias=bias(p) if bias else None,
                       bias_after=layer.get("bias_after", 0.15), wave=layer.get("wave", (0.0, 0.08)),
                       hug=layer.get("hug", 0.0), hug_below=layer.get("hug_below", -0.3),
                       hug_above=layer.get("hug_above", -1e9), shoulders=layer.get("shoulders", -1e9), rng=rng)
            if len(pts) < 3:
                continue
            pts = relax(pts, colliders, height, layer.get("relax", 2))
            seg = [0.0]
            for a, b in zip(pts, pts[1:]):
                seg.append(seg[-1] + (b - a).length)
            width = layer["width"] * rng.uniform(0.8, 1.2)
            slot = rng.choice(layer["slots"])
            made = card(bm, uv, pts, colliders, width=width, slot=slot, slots=slots,
                        taper=layer.get("taper", 0.35), flip=rng.random() < 0.5)
            for (v, f, q) in made:
                i = min(range(len(pts)), key=lambda j: (pts[j] - q).length_squared)
                meta.append((v, f, q, seg[i]))
            total_cards += 1
    mesh = bpy.data.meshes.new(name)
    bm.verts.index_update()
    verts = [(v.index, f, q, m) for v, f, q, m in meta]
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    if material:
        mat = bpy.data.materials.get(material) or bpy.data.materials.new(material)
        mesh.materials.append(mat)
    skin_hair(obj, rig, body, verts)
    mesh.calc_loop_triangles()
    print(f"  {name}: {total_cards} cards, {len(mesh.vertices)} verts, {len(mesh.loop_triangles)} tris")
    return obj


def preview_material(obj: bpy.types.Object, atlas: pathlib.Path, colour: tuple[float, float, float]) -> None:
    """A Blender material for the previews (Godot uses the library's): the
    atlas's alpha cut out, its brightness times `colour`."""
    mat = obj.data.materials[0]
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(atlas), check_existing=True)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (*colour, 1.0)
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.45
    try:
        mat.surface_render_method = "DITHERED"
    except (AttributeError, TypeError):
        pass
    mat.use_backface_culling = False


# --- The scalp under the hair ----------------------------------------------------------------

def paint_scalp(body: bpy.types.Object, texture: pathlib.Path, colour: tuple[float, float, float],
                amount: float = 0.85, group: str = "scalp", roots: list[Vector] | None = None,
                near: float = 0.005, far: float = 0.013) -> None:
    """Paints the skin texture's scalp the hair's `colour` (mottled), so the
    gaps between the cards show hair, not skin. With `roots` (the hair's,
    ROOTS[name]) the paint follows where the hair grows: full within `near`
    of a root, none beyond `far`, interpolated across each face, so the
    hairline is a soft curve (by `group`'s faces it came out in steps along
    the face edges, seen at his nape, 11 Dec 2026)."""
    img = bpy.data.images.load(str(texture), check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    mask = np.zeros((h, w), dtype=np.float32)
    uvl = body.data.uv_layers.active.data
    if roots:
        tree = KDTree(len(roots))
        for i, r in enumerate(roots):
            tree.insert(r, i)
        tree.balance()
        m = body.matrix_world
        weight = {}
        for v in body.data.vertices:
            d = tree.find(m @ v.co)[2]
            t = max(0.0, min(1.0, (far - d) / (far - near)))
            weight[v.index] = t * t * (3 - 2 * t)
        for poly in body.data.polygons:
            ks = [weight[i] for i in poly.vertices]
            if max(ks) <= 0.01:
                continue
            tri = [(uvl[i].uv.x * w, uvl[i].uv.y * h) for i in poly.loop_indices]
            for j in range(1, len(tri) - 1):
                _fill(mask, tri[0], tri[j], tri[j + 1], (ks[0], ks[j], ks[j + 1]))
        mask[:] = _blur(mask, 2)
    else:
        gi = body.vertex_groups[group].index
        weight = {v.index: max((g.weight for g in v.groups if g.group == gi), default=0.0) for v in body.data.vertices}
        for poly in body.data.polygons:
            k = min(weight[i] for i in poly.vertices)
            if k <= 0.05:
                continue
            tri = [(uvl[i].uv.x * w, uvl[i].uv.y * h) for i in poly.loop_indices]
            for j in range(1, len(tri) - 1):
                _fill(mask, tri[0], tri[j], tri[j + 1], k)
        for _ in range(2):
            mask[:] = _blur(mask, 4)
    rng = np.random.default_rng(3)
    mottle = 0.85 + 0.3 * rng.random((h, w)).astype(np.float32)
    rgb = px[:, :, :3]
    target = np.array(colour, dtype=np.float32)[None, None, :] * mottle[:, :, None]
    m = (mask * amount)[:, :, None]
    rgb[:] = rgb * (1 - m) + target * m
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = str(texture)
    img.file_format = "PNG"
    img.save()
    print(f"  scalp painted on {texture.name}: {int((mask > 0.05).sum())} px")


def _fill(img: np.ndarray, a, b, c, value) -> None:
    """Rasterises a UV triangle (pixels) into `img`, keeping the larger
    value: `value` one number, or three (at a, b, c) interpolated."""
    xs, ys = (a[0], b[0], c[0]), (a[1], b[1], c[1])
    x0, x1 = max(int(min(xs)), 0), min(int(max(xs)) + 1, img.shape[1] - 1)
    y0, y1 = max(int(min(ys)), 0), min(int(max(ys)) + 1, img.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-12:
        return
    l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (l1 + l2 <= 1.02)
    region = img[y0:y1 + 1, x0:x1 + 1]
    if isinstance(value, tuple):
        va, vb, vc = value
        value = (np.clip(l1, 0, 1) * va + np.clip(l2, 0, 1) * vb + np.clip(1 - l1 - l2, 0, 1) * vc)[inside]
    region[inside] = np.maximum(region[inside], value)


def _blur(img: np.ndarray, r: int) -> np.ndarray:
    out = img
    for axis in (0, 1):
        c = np.cumsum(np.pad(out, [(r + 1, r) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
        out = (np.take(c, range(2 * r + 1, c.shape[axis]), axis=axis)
               - np.take(c, range(0, c.shape[axis] - 2 * r - 1), axis=axis)) / (2 * r + 1)
    return out
