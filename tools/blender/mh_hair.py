"""Long hair from a MetaHuman groom (owner's bible: Maya's "long loose black
hair"; MetaHuman's longest straight groom, Hair_L_Straight, stops at her
shoulders: 12 Dec 2026).

lengthen() draws every card out past its middle: each card's centre line is
found (the card's vertices by their distance along it from the root, the end
nearest the scalp), its part beyond `start` of the way is lengthened by
`factor` and let fall as a chain under gravity, kept `clear` off the body,
the head and the clothes (not the arms: they move and the hair would follow
them), and the card's vertices put back round the new line, turned with it.
The texture stretches along the strands, which is how hair looks anyway.
Then the hair's weights: the head bone at the crown, blending to the upper
spine below the neck, so hair lying on her back moves with her back.
"""
import heapq

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BINS = 14


def _tree(objs: list[tuple[bpy.types.Object, np.ndarray | None]]) -> BVHTree:
    """One BVH of several meshes in world space; per object an optional mask
    of the vertices to leave out (a face goes if any of its vertices does)."""
    verts: list[Vector] = []
    polys: list[list[int]] = []
    for obj, skip in objs:
        m = obj.matrix_world
        base = len(verts)
        verts.extend(m @ v.co for v in obj.data.vertices)
        for p in obj.data.polygons:
            if skip is not None and skip[list(p.vertices)].any():
                continue
            polys.append([base + i for i in p.vertices])
    return BVHTree.FromPolygons(verts, polys)


def _cards(me: bpy.types.Mesh) -> tuple[list[np.ndarray], list[list[tuple[int, float]]]]:
    n = len(me.vertices)
    parent = list(range(n))

    def find(a: int) -> int:
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    adj: list[list[tuple[int, float]]] = [[] for _ in range(n)]
    for e in me.edges:
        a, b = e.vertices
        length = (me.vertices[a].co - me.vertices[b].co).length
        adj[a].append((b, length))
        adj[b].append((a, length))
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    groups: dict[int, list[int]] = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(i)
    return [np.array(g) for g in groups.values()], adj


def _along(idx: np.ndarray, roots: np.ndarray, adj: list[list[tuple[int, float]]], scale: float) -> np.ndarray:
    """Distance along the card's edges from its root vertices (Dijkstra)."""
    dist = {int(i): 0.0 for i in roots}
    heap = [(0.0, int(i)) for i in roots]
    members = set(int(i) for i in idx)
    while heap:
        d, a = heapq.heappop(heap)
        if d > dist.get(a, 1e9):
            continue
        for b, length in adj[a]:
            if b not in members:
                continue
            nd = d + length * scale
            if nd < dist.get(b, 1e9):
                dist[b] = nd
                heapq.heappush(heap, (nd, b))
    return np.array([dist.get(int(i), 0.0) for i in idx])


def _interp(points: np.ndarray, b: np.ndarray) -> np.ndarray:
    k = np.clip(np.floor(b).astype(int), 0, len(points) - 2)
    f = (b - k)[:, None]
    return points[k] * (1.0 - f) + points[k + 1] * f


def _tangents(points: np.ndarray) -> list[Vector]:
    out = []
    for k in range(len(points)):
        a = points[max(0, k - 1)]
        b = points[min(len(points) - 1, k + 1)]
        t = Vector(b - a)
        out.append(t.normalized() if t.length > 1e-9 else Vector((0.0, 0.0, -1.0)))
    return out


def lengthen(hair: bpy.types.Object, scalp: tuple[bpy.types.Object, np.ndarray | None],
             colliders: list[tuple[bpy.types.Object, np.ndarray | None]],
             start: float = 0.45, factor: float = 1.9, clear: tuple[float, float] = (0.006, 0.03),
             steps: int = 60, gravity: float = 0.004) -> dict[str, float]:
    """Draws hair's cards out (see the module's doc). Returns figures for the
    log: the cards drawn, the lowest tip before and after. scalp: the head
    and a mask of its vertices that are not scalp (the face: a tip hanging
    by her cheek was taken for a root and the card flipped over her face)."""
    me = hair.data
    m = hair.matrix_world
    inv = m.inverted()
    scale = m.to_scale().x
    co = np.array([m @ v.co for v in me.vertices])
    before = float(co[:, 2].min())
    scalp_tree = _tree([scalp])
    body = _tree(colliders)
    cards, adj = _cards(me)
    drawn = 0
    for idx in cards:
        if len(idx) < 6:
            continue
        p = co[idx]
        d_scalp = np.array([(Vector(q) - scalp_tree.find_nearest(Vector(q))[0]).length for q in p])
        roots = idx[d_scalp <= d_scalp.min() + 0.004]
        s = _along(idx, roots, adj, scale)
        length = float(s.max())
        if length < 0.04:
            continue
        # The centre line: BINS points evenly along the card, each the mean
        # of the vertices near it (a Gaussian in the distance along).
        grid = np.linspace(0.0, length, BINS)
        sigma = length / BINS
        w = np.exp(-0.5 * ((s[None, :] - grid[:, None]) / sigma) ** 2)
        line = (w @ p) / w.sum(axis=1, keepdims=True)
        b = s / length * (BINS - 1)
        offsets = p - _interp(line, b)
        first_free = int(np.searchsorted(grid, start * length, side="right"))
        if first_free >= BINS:
            continue
        seg = np.linalg.norm(np.diff(line, axis=0), axis=1)
        seg = np.where(np.arange(1, BINS) >= first_free, seg * factor, seg)
        x = [Vector(q) for q in line]
        for k in range(first_free, BINS):                 # drawn out along its own way first
            d = Vector(line[k] - line[k - 1])
            x[k] = x[k - 1] + (d.normalized() if d.length > 1e-9 else Vector((0, 0, -1))) * seg[k - 1]
        loc, nor, _, _ = body.find_nearest(x[max(first_free - 1, 0)])
        gap = (x[max(first_free - 1, 0)] - loc).dot(nor) if loc is not None else clear[1]
        keep = min(max(gap, clear[0]), clear[1])
        down = Vector((0.0, 0.0, -gravity))
        for _ in range(steps):
            for k in range(first_free, BINS):
                x[k] += down
                d = x[k] - x[k - 1]
                x[k] = x[k - 1] + (d.normalized() if d.length > 1e-9 else Vector((0, 0, -1))) * seg[k - 1]
                loc, nor, _, _ = body.find_nearest(x[k])
                if loc is not None:
                    sd = (x[k] - loc).dot(nor)
                    if sd < keep:
                        x[k] += nor * (keep - sd)
        new_line = np.array([tuple(v) for v in x])
        old_t = _tangents(line)
        new_t = _tangents(new_line)
        turns = [a.rotation_difference(c) for a, c in zip(old_t, new_t)]
        centre = _interp(new_line, b)
        for j, i in enumerate(idx):
            q = turns[int(round(b[j]))]
            world = Vector(centre[j]) + q @ Vector(offsets[j])
            me.vertices[int(i)].co = inv @ world
        drawn += 1
    me.update()
    after = min((m @ v.co).z for v in me.vertices)
    return {"cards": drawn, "of": len(cards), "lowest_before": before, "lowest_after": after}


def weight_to_back(hair: bpy.types.Object, rig: bpy.types.Object, head: str = "head",
                   back: str = "spine_05", neck: str = "neck_01") -> None:
    """The hair's weights: the head bone above the top of the neck, the upper
    spine below its base, blended in between."""
    bones = rig.data.bones
    top = (rig.matrix_world @ bones[head].head_local).z
    base = (rig.matrix_world @ bones[neck].head_local).z
    for g in list(hair.vertex_groups):
        hair.vertex_groups.remove(g)
    gh = hair.vertex_groups.new(name=head)
    gb = hair.vertex_groups.new(name=back)
    m = hair.matrix_world
    for v in hair.data.vertices:
        z = (m @ v.co).z
        t = min(max((top - z) / max(top - base, 1e-3), 0.0), 1.0)
        t = t * t * (3.0 - 2.0 * t)
        if t < 1.0:
            gh.add([v.index], 1.0 - t, "REPLACE")
        if t > 0.0:
            gb.add([v.index], t, "REPLACE")
