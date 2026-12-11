"""Shaped parts for doors and windows that are boarded up, smashed or dressed:
weathered boards nailed across an opening, nails (some bent), splinters,
glass broken out of a frame. Used by build_props_kit.py, build_facade_kit.py
and build_window_kit.py (owner's playtest note, 10 Dec 2026: "All the doors
and windows are very identical ... wooden pieces nailed to the door and
window ... a broken door through which the interior on the other side can be
seen").

Every helper adds geometry to a builder `b` that has `bm` (a bmesh),
`_tag(faces, material)` and `frames` (a list): the props kit's Builder, or
`Parts` below for the kits built from kit_lib.BoxMesh. A board's faces carry
their own UV frame, so the grain runs along each board however it lies;
`apply_frames()` sets those UVs after the builder's box projection (1 UV = 1 m).

Weathered boards use two CC0 Poly Haven sets already in the library:
  wooden_ladder        raw grey-brown planks, nail-rusted (its atlas: each
                       board takes one clean plank strip of it, LADDER_STRIPS,
                       grain running up the image)
  wood_paint_peeling   a board salvaged from something painted (tileable,
                       grain along the image's U)
All randomness is seeded: a rebuild gives the same bytes.
"""
import math
import random

import bmesh
import bpy
from mathutils import Vector, geometry

import kit_lib as kit

LADDER = "wooden_ladder"
PEELING = "wood_paint_peeling"
NAIL = "iron_painted_rusty"
# Clean plank strips of the wooden_ladder atlas (Blender UV, v up): u0, u1, v0, v1.
LADDER_STRIPS = [(0.31, 0.43, 0.06, 0.88), (0.655, 0.765, 0.04, 0.92), (0.785, 0.895, 0.04, 0.92),
                 (0.525, 0.615, 0.06, 0.86), (0.01, 0.185, 0.03, 0.60)]


class Parts:
    """A mesh built from the helpers below, for kits that have no Builder."""

    def __init__(self) -> None:
        self.bm = bmesh.new()
        self.mats: list[str] = []
        self.frames: list = []

    def _tag(self, faces, mat: str) -> None:
        if mat not in self.mats:
            self.mats.append(mat)
        for f in faces:
            f.material_index = self.mats.index(mat)

    def _finish(self) -> None:
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        kit._box_project_uvs(self.bm)
        apply_frames(self.bm, self.frames)

    def build(self, name: str, coll) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(name)
        for m in self.mats:
            mesh.materials.append(kit.material(m))
        self._finish()
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(name, mesh)
        coll.objects.link(obj)
        return obj

    def merge_into(self, obj: bpy.types.Object) -> None:
        """Adds this geometry to `obj`'s mesh (materials matched by name)."""
        self._finish()
        mesh = obj.data
        names = [m.name for m in mesh.materials]
        slot = {}
        for m in self.mats:
            if m not in names:
                mesh.materials.append(kit.material(m))
                names.append(m)
            slot[self.mats.index(m)] = names.index(m)
        dst = bmesh.new()
        dst.from_mesh(mesh)
        uv_dst = dst.loops.layers.uv.verify()
        uv_src = self.bm.loops.layers.uv.verify()
        verts = {v: dst.verts.new(v.co) for v in self.bm.verts}
        for f in self.bm.faces:
            nf = dst.faces.new([verts[v] for v in f.verts])
            nf.material_index = slot[f.material_index]
            nf.smooth = f.smooth
            for la, lb in zip(nf.loops, f.loops):
                la[uv_dst].uv = lb[uv_src].uv
        dst.to_mesh(mesh)
        dst.free()
        self.bm.free()


# --- UV frames -------------------------------------------------------------------

def frame(b, faces, origin, u: Vector, v: Vector, w: Vector, mapping) -> None:
    """Gives `faces` UVs in their own frame: u along the grain, v across, w
    out of the face. `mapping`: ("tile", (du, dv)) for a tileable set with
    its grain along the image's U (metres, shifted), or ("strip", (u0, u1,
    v0, v1), k, width) for a strip of an atlas whose grain runs up the image
    (k UV per metre; `width` the board's width, the strip's U span)."""
    if hasattr(b, "frames"):
        b.frames.append((list(faces), Vector(origin), u.normalized(), v.normalized(), w.normalized(), mapping))


def apply_frames(bm, frames) -> None:
    uv = bm.loops.layers.uv.verify()
    for faces, origin, u, v, w, mapping in frames:
        for f in faces:
            n = f.normal
            du, dv, dw = abs(n.dot(u)), abs(n.dot(v)), abs(n.dot(w))
            for loop in f.loops:
                d = loop.vert.co - origin
                a, c, e = d.dot(u), d.dot(v), d.dot(w)
                if dw >= du and dw >= dv:
                    along, across = a, c
                elif dv >= du:
                    along, across = a, e
                else:
                    along, across = e, c
                if mapping[0] == "tile":
                    loop[uv].uv = (along + mapping[1][0], across + mapping[1][1])
                elif mapping[0] == "strip":
                    (u0, u1, v0, v1), k, width = mapping[1], mapping[2], mapping[3]
                    loop[uv].uv = (u0 + 0.004 + (across + width / 2.0) * k, v0 + 0.004 + along * k)
                else:                                   # ("patch", (cu, cv), k): a small patch of an atlas
                    (cu, cv), k = mapping[1], mapping[2]
                    loop[uv].uv = (cu + along * k, cv + across * k)


def strip_mapping(index: int, length: float, width: float):
    """A wooden_ladder strip for a board `length` x `width` (the whole strip
    along it, the same scale across)."""
    u0, u1, v0, v1 = LADDER_STRIPS[index % len(LADDER_STRIPS)]
    k = min((v1 - v0 - 0.01) / length, (u1 - u0 - 0.01) / width)
    return ("strip", (u0, u1, v0, v1), k, width)


# --- Lofting ---------------------------------------------------------------------

def loft(b, rings, mat: str, caps=(True, True), smooth=False):
    """Skins rings of equal size (closed loops) into a tube, capped with a
    fan at each end. Returns the faces."""
    bm = b.bm
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rows[0])
    faces = []
    for lo, hi in zip(rows, rows[1:]):
        for k in range(n):
            faces.append(bm.faces.new((lo[k], lo[(k + 1) % n], hi[(k + 1) % n], hi[k])))
    for row, on in ((rows[0], caps[0]), (rows[-1], caps[1])):
        if on:
            centre = bm.verts.new(sum((v.co for v in row), Vector()) / n)
            faces += [bm.faces.new((row[k], row[(k + 1) % n], centre)) for k in range(n)]
    for f in faces:
        f.smooth = smooth
    b._tag(faces, mat)
    return faces


def tube(b, points, radius: float, mat: str, sides: int = 6):
    """Capped round tube along a polyline (a nail's shank, a cord)."""
    pts = [Vector(p) for p in points]
    tangents = [(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(len(pts))]
    ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    n = (ref - tangents[0] * ref.dot(tangents[0])).normalized()
    rings = []
    for p, t in zip(pts, tangents):
        n = (n - t * n.dot(t)).normalized()
        bb = t.cross(n)
        rings.append([p + (n * math.cos(2 * math.pi * k / sides) + bb * math.sin(2 * math.pi * k / sides)) * radius
                      for k in range(sides)])
    return loft(b, rings, mat, smooth=True)


def obox(b, centre, u: Vector, v: Vector, w: Vector, half, mat: str):
    """Box of half sizes `half` along the unit axes u, v, w round `centre`."""
    c = Vector(centre)
    hu, hv, hw = half
    ring = lambda s: [c + u * s + v * (hv * x) + w * (hw * y) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return loft(b, [ring(-hu), ring(hu)], mat)


# --- Boards ------------------------------------------------------------------------

class Board:
    """Where a board lies: its back centre line from `start` along `u`, `v`
    across it, `w` out of its front face; `bow(a)` lifts it off whatever it
    is nailed to at distance a along it. `front(a, c)` is a point on its front face."""

    def __init__(self, start, end, out, width: float, thick: float, bow=None) -> None:
        self.start = Vector(start)
        self.length = (Vector(end) - self.start).length
        self.u = (Vector(end) - self.start).normalized()
        w = Vector(out)
        self.w = (w - self.u * w.dot(self.u)).normalized()
        self.v = self.w.cross(self.u)
        self.width, self.thick = width, thick
        self.bow = bow or (lambda a: 0.0)

    def at(self, a: float, c: float, e: float) -> Vector:
        return self.start + self.u * a + self.v * c + self.w * (e + self.bow(a))

    def front(self, a: float, c: float) -> Vector:
        return self.at(a, c, self.thick)


def board(b, bd: Board, mat: str, mapping, stations=None, chamfer: float = 0.003, tip=None, seed: int = 0,
          uv_board: Board | None = None):
    """A plank lofted along `bd`: its front edges chamfered, square sawn ends.
    `stations`: distances along it where its section is placed (both ends
    are added; add more where it bows). `tip`: (length, side) breaks its far
    end off over its last `length` metres into a torn, narrowing point
    leaning to `side` (+1 / -1 across). `uv_board`: the board whose grain it
    continues (a piece of a split board)."""
    rng = random.Random(seed)
    h, t, c = bd.width / 2.0, bd.thick, chamfer
    end = bd.length
    body_end = end - tip[0] if tip else end
    stations = sorted({0.0, body_end, *[s for s in (stations or []) if 1e-4 < s < body_end - 1e-4]})

    def section(a, h0, h1, tt, cc):
        return [bd.at(a, -h0, 0.0), bd.at(a, h1, 0.0), bd.at(a, h1, tt - cc), bd.at(a, h1 - cc, tt),
                bd.at(a, -h0 + cc, tt), bd.at(a, -h0, tt - cc)]

    rings = [section(a, h, h, t, c) for a in stations]
    if tip:
        length, side = tip
        # The torn end: the section narrows toward one edge, thinning, in
        # uneven steps (a break along the grain, then across it).
        steps = [(0.12, 0.62, 0.9), (0.5, 0.5, 0.75), (0.62, 0.24, 0.6), (0.85, 0.16, 0.45), (1.0, 0.04, 0.3)]
        for f, keep, thin in steps:
            a = body_end + length * f
            keep = max(0.02, keep + rng.uniform(-0.08, 0.08))
            span = 2 * h * keep
            if side > 0:
                h0, h1 = -(h - span), h
            else:
                h0, h1 = h, -(h - span)
            rings.append(section(a, h0, h1, t * thin, min(c, t * thin * 0.3)))
    faces = loft(b, rings, mat)
    ub = uv_board or bd
    frame(b, faces, ub.start, ub.u, ub.v, ub.w, mapping)
    return faces


def bow_over(bd: Board, under, lift: float):
    """Bows `bd` out by `lift` where it crosses `under` (a board, or a list
    of them: it then spans straight from the first crossing to the last),
    easing back to the wall at its nailed ends. Returns the bow and the
    crossing (a0, a1), or (None, None, None) if it crosses nothing."""
    unders = under if isinstance(under, (list, tuple)) else [under]
    hits = []
    steps = int(bd.length / 0.002)
    for i in range(steps + 1):
        a = bd.length * i / steps
        for j in range(21):
            p = bd.start + bd.u * a + bd.v * (bd.width * (j / 20.0 - 0.5))
            if any(0.0 <= (p - un.start).dot(un.u) <= un.length and abs((p - un.start).dot(un.v)) <= un.width / 2.0
                   for un in unders):
                hits.append(a)
                break
    if not hits:
        return None, None, None
    a0, a1, length = min(hits) - 0.01, max(hits) + 0.01, bd.length
    assert a0 > 0.05 and a1 < length - 0.05, "a board must reach the wall past what it crosses"

    def ease(t: float) -> float:
        t = min(1.0, max(0.0, t))
        return t * t * (3.0 - 2.0 * t)

    def bow(a: float) -> float:
        if a < a0:
            return lift * ease(a / a0)
        if a > a1:
            return lift * ease((length - a) / (length - a1))
        return lift

    return bow, a0, a1


def boarded(b, boards, seed: str, thick: float = 0.02, spacing: float = 0.06, segments: int = 6) -> None:
    """Boards nailed over an opening in a wall whose face is the plane Y 0
    (they stand out toward -Y). `boards`: (start (x, z), end (x, z), width,
    wooden_ladder strip or None for a painted board, how) with `how` None (on
    the wall), "over" (laid over the boards before it, bowing out over them)
    or "split" (on the wall, split along its grain at its start). Nails at
    both ends and where a board is nailed through another."""
    rng = random.Random(seed)
    out = Vector((0.0, -1.0, 0.0))
    laid = []
    for (x0, z0), (x1, z1), width, strip, how in boards:
        flat = Board((x0, 0.0, z0), (x1, 0.0, z1), out, width, thick)
        bow, a0, a1 = bow_over(flat, laid, thick + 0.0015) if how == "over" and laid else (None, None, None)
        bd = Board((x0, 0.0, z0), (x1, 0.0, z1), out, width, thick, bow)
        mat = LADDER if strip is not None else PEELING
        mapping = strip_mapping(strip, bd.length, width) if strip is not None else             ("tile", (rng.uniform(0.0, 0.7), rng.uniform(0.0, 0.7)))
        stations = [spacing * k for k in range(1, int(bd.length / spacing) + 1)] + ([a0, a1] if bow else [])
        if how == "split":
            crack = min(0.3, bd.length * 0.25)
            split_end(b, bd, mat, mapping, crack, 0.006)
            rest = Board(bd.at(crack, 0.0, 0.0), bd.at(bd.length, 0.0, 0.0), out, width, thick)
            board(b, rest, mat, mapping, stations=[s - crack for s in stations if s > crack], uv_board=bd)
        else:
            board(b, bd, mat, mapping, stations=stations)
        ends = [(0.04, c) for c in ((-0.3, 0.3) if how == "split" else (-0.27, 0.27))] +                [(bd.length - 0.04, c) for c in (-0.27, 0.27)]
        if bow:
            ends.append(((a0 + a1) / 2.0, rng.uniform(-0.12, 0.12)))
        for a, c in ends:
            tilt = Vector((rng.uniform(-0.1, 0.1), 0.0, rng.uniform(-0.1, 0.1)))
            nail(b, bd.front(a + rng.uniform(-0.008, 0.008), c * width), bd.w, tilt=tilt, segments=segments)
        laid.append(flat)


def split_end(b, bd: Board, mat: str, mapping, crack: float, gap: float, at_start: bool = True):
    """A board split along the grain over `crack` metres from one end: two
    halves that open to `gap` at the end, each a board of its own; the whole
    board continues from `crack` on (build it with board() from there)."""
    faces = []
    a0, a1 = (0.0, crack + 0.008) if at_start else (bd.length - crack - 0.008, bd.length)
    for sign in (-1, 1):
        half = (bd.width - 0.004) / 2.0
        centre_c = sign * (half / 2.0 + 0.002)
        root = bd.start + bd.u * (a1 if at_start else a0) + bd.v * centre_c
        tip_a = a0 if at_start else a1
        tip = bd.start + bd.u * tip_a + bd.v * (centre_c + sign * gap / 2.0)
        sub = Board(tip if at_start else root, root if at_start else tip, bd.w, half, bd.thick - 0.0015,
                    bow=(lambda s, base=tip_a if at_start else a0: bd.bow(base + s)))
        faces += board(b, sub, mat, mapping, stations=[0.04 * k for k in range(1, int(sub.length / 0.04) + 1)],
                       uv_board=bd)
    return faces


def ribbon(b, points, depth_axis, half_w: float, half_d: float, mat: str):
    """Flat bar bent along a curve: a rectangular section, `half_d` along
    the fixed `depth_axis` and `half_w` across the curve (scrolls)."""
    pts = [Vector(p) for p in points]
    ax = Vector(depth_axis).normalized()
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        acr = t.cross(ax).normalized()
        rings.append([p - ax * half_d - acr * half_w, p - ax * half_d + acr * half_w,
                      p + ax * half_d + acr * half_w, p + ax * half_d - acr * half_w])
    return loft(b, rings, mat)


def nail(b, pos, axis, mat: str = NAIL, radius: float = 0.006, height: float = 0.003, sink: float = 0.0015,
         segments: int = 8, tilt: Vector | None = None):
    """A round nail head on a face: `pos` on the face, `axis` out of it."""
    ax = Vector(axis).normalized()
    if tilt is not None:
        ax = (ax + Vector(tilt)).normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))
    p = (ref - ax * ref.dot(ax)).normalized()
    q = ax.cross(p)
    ring = lambda base, r: [base + (p * math.cos(2 * math.pi * k / segments) + q * math.sin(2 * math.pi * k / segments)) * r
                            for k in range(segments)]
    p0 = Vector(pos) - ax * sink
    return loft(b, [ring(p0, radius * 0.92), ring(p0 + ax * (sink + height * 0.6), radius),
                    ring(p0 + ax * (sink + height), radius * 0.7)], mat)


def bent_nail(b, pos, axis, bend_dir, mat: str = NAIL, length: float = 0.045):
    """A nail left standing out of a wall where its board was torn off,
    bent over halfway: a shank and a head."""
    ax, bd = Vector(axis).normalized(), Vector(bend_dir).normalized()
    p0 = Vector(pos)                                  # the shank's end on the wall's face
    mid = Vector(pos) + ax * length * 0.5
    top = mid + (ax * 0.35 + bd).normalized() * length * 0.5
    faces = tube(b, [p0, Vector(pos) + ax * length * 0.25, mid, mid + (ax * 0.7 + bd * 0.7).normalized() * 0.006, top],
                 0.0017, mat, 6)
    head_axis = (top - mid).normalized()
    faces += nail(b, top, head_axis, mat, radius=0.0055, height=0.002, sink=0.0004, segments=6)
    return faces


def splinter(b, base, direction, across, length: float, width: float, thick: float, mat: str, mapping=None,
             frame_of: Board | None = None, bend: Vector | None = None):
    """A splinter: a sliver of wood from `base` (buried in the wood it tore
    from) along `direction`, `width` across `across`, tapering to a point,
    curling toward `bend` (a vector added at its tip)."""
    d = Vector(direction).normalized()
    acr = Vector(across)
    acr = (acr - d * acr.dot(d)).normalized()
    nrm = d.cross(acr)
    bend = Vector(bend) if bend is not None else Vector()

    def rect(f, w, t):
        c = Vector(base) + d * (length * f) + bend * (f * f)
        return [c - acr * w / 2 - nrm * t / 2, c + acr * w / 2 - nrm * t / 2, c + acr * w / 2 + nrm * t / 2,
                c - acr * w / 2 + nrm * t / 2]

    faces = loft(b, [rect(0.0, width, thick), rect(0.55, width * 0.55, thick * 0.7), rect(1.0, 0.0012, 0.001)], mat)
    if mapping is not None and frame_of is not None:
        frame(b, faces, frame_of.start, frame_of.u, frame_of.v, frame_of.w, mapping)
    return faces


# --- Broken glass ------------------------------------------------------------------

def jagged_hole(rng: random.Random, centre, radii, count: int = 22, spike: float = 0.35):
    """A star-shaped hole round `centre` (2D): `radii` (rx, ry) its rough
    size; every other point is pulled in (a shard pointing into the hole)."""
    cx, cy = centre
    rx, ry = radii
    pts = []
    for k in range(count):
        t = 2 * math.pi * (k + rng.uniform(-0.3, 0.3)) / count
        r = 1.0 - (spike * rng.uniform(0.4, 1.0) if k % 2 else rng.uniform(0.0, 0.12))
        pts.append((cx + rx * r * math.cos(t), cy + ry * r * math.sin(t)))
    return pts


def pane(b, outer, holes, to3d, depth0: float, depth1: float, mat: str):
    """A pane of glass (2D outline `outer`, with `holes` broken out of it,
    each a 2D loop inside it), `depth0`..`depth1` thick. `to3d(x, y, d)`
    places a 2D point at depth d."""
    loops = [outer] + holes
    tris = geometry.tessellate_polygon([[(x, y, 0.0) for x, y in loop] for loop in loops])
    flat = [p for loop in loops for p in loop]
    bm = b.bm
    front = [bm.verts.new(to3d(x, y, depth0)) for x, y in flat]
    back = [bm.verts.new(to3d(x, y, depth1)) for x, y in flat]
    faces = []
    for i, j, k in tris:
        faces.append(bm.faces.new((front[i], front[j], front[k])))
        faces.append(bm.faces.new((back[k], back[j], back[i])))
    start = 0
    for loop in loops:
        n = len(loop)
        for k in range(n):
            a, c = start + k, start + (k + 1) % n
            faces.append(bm.faces.new((front[a], front[c], back[c], back[a])))
        start += n
    b._tag(faces, mat)
    return faces
