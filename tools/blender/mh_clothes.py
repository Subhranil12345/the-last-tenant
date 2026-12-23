"""Clothes for the MetaHuman people, made from the body they go on
(MetaHuman Creator has only a T-shirt and shorts; owner, 12 Dec 2026: "as
realistic as possible").

A garment starts as a shell: the faces of the body (LOD0) that its bones
move, pushed out along their normals by how loose it is there; its open
edges are then extended (a jacket's hem past the hips, trousers over the
shoe) or drawn in (an elastic cuff). Cloth simulation drapes it on the body
(gravity, the body as collider, pinned where it hangs from), so it folds
like cloth; then it gets its thickness, its details, the body's skin weights
(Data Transfer) and UVs in metres (fabric textures tile at their real size;
the game's cloth shaders expect that, see assets/shaders/).

Blender axes: the person faces -Y, Z up, metres; +X is their left.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree


def weight_of(obj: bpy.types.Object, bones: set[str]) -> np.ndarray:
    """Per vertex: the summed weight of the groups whose name is in bones
    (or starts with one of them followed by '_' when it ends in '*')."""
    exact = {b for b in bones if not b.endswith("*")}
    prefixes = tuple(b[:-1] for b in bones if b.endswith("*"))
    pick = {g.index for g in obj.vertex_groups if g.name in exact or (prefixes and g.name.startswith(prefixes))}
    out = np.zeros(len(obj.data.vertices))
    for v in obj.data.vertices:
        out[v.index] = sum(g.weight for g in v.groups if g.group in pick)
    return out


def shell(body: bpy.types.Object, name: str, include, offset) -> bpy.types.Object:
    """A copy of the body's faces whose every vertex passes include(index,
    world co) -> bool, each vertex pushed out along its normal by
    offset(index, world co) metres (indices are the body's). Keeps the
    body's vertex groups."""
    obj = body.copy()
    obj.data = body.data.copy()
    obj.modifiers.clear()
    obj.parent = None
    obj.matrix_world = body.matrix_world
    obj.name = obj.data.name = name
    bpy.context.scene.collection.objects.link(obj)
    m = obj.matrix_world
    keep = np.array([include(v.index, m @ v.co) for v in obj.data.vertices])
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    origin = bm.verts.layers.int.new("origin")
    for v in bm.verts:
        v[origin] = v.index + 1           # 0 means "made here, not from the body"
    gone = [f for f in bm.faces if not all(keep[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # Unreal's FBX splits vertices along UV seams (the body falls apart at
    # its midline): weld them, or every opening is two half-loops.
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bm.normal_update()
    bm.verts.index_update()
    index_of = {v.index: v[origin] - 1 for v in bm.verts}
    inv = m.inverted()
    nm = m.to_3x3()
    for v in bm.verts:
        world = m @ v.co
        n = (nm @ v.normal).normalized()
        v.co = inv @ (world + n * offset(index_of[v.index], world))
    bm.to_mesh(obj.data)
    bm.free()
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def boundary_loops(obj: bpy.types.Object) -> list[list[int]]:
    """The open edges as closed loops of vertex indices."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    edges = [e for e in bm.edges if e.is_boundary]
    nxt: dict[int, list[int]] = {}
    for e in edges:
        a, b = e.verts[0].index, e.verts[1].index
        nxt.setdefault(a, []).append(b)
        nxt.setdefault(b, []).append(a)
    bm.free()
    loops, seen = [], set()
    for start in nxt:
        if start in seen:
            continue
        loop, prev, cur = [start], None, start
        seen.add(start)
        while True:
            options = [n for n in nxt[cur] if n != prev and n not in seen]
            if not options:
                break
            prev, cur = cur, options[0]
            loop.append(cur)
            seen.add(cur)
        loops.append(loop)
    return loops


def loop_centre(obj: bpy.types.Object, loop: list[int]) -> Vector:
    m = obj.matrix_world
    return sum((m @ obj.data.vertices[i].co for i in loop), Vector()) / len(loop)


def extend_loop(obj: bpy.types.Object, loop: list[int], step: Vector, rings: int,
                flare: float = 0.0, taper=None) -> list[int]:
    """Extrudes an open loop `rings` times by `step` (world), each ring
    pushed `flare` metres further from the loop's centre line (a skirt's
    flare, a hem), or scaled toward it by taper(ring) (0..1, a cuff).
    Returns the last ring's vertex indices. Only new vertices are added
    (at the end), so other loops' indices stay valid."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    m = obj.matrix_world
    inv = m.inverted()
    ring = [bm.verts[i] for i in loop]
    centre = sum((m @ v.co for v in ring), Vector()) / len(ring)
    axis = step.normalized()
    origin = bm.verts.layers.int.get("origin")
    for k in range(1, rings + 1):
        new_ring = [bm.verts.new(v.co) for v in ring]
        if origin is not None:            # an extension follows the body where its edge came from
            for a, b in zip(ring, new_ring):
                b[origin] = a[origin]
        for a in range(len(ring)):
            b = (a + 1) % len(ring)
            if bm.edges.get((ring[a], ring[b])) is None:
                continue           # an open strip, not a closed loop
            bm.faces.new((ring[a], ring[b], new_ring[b], new_ring[a]))
        c = centre + step * k
        for v_new in new_ring:
            w = m @ v_new.co + step
            radial = w - c
            radial -= axis * radial.dot(axis)
            if flare:
                w += radial.normalized() * flare
            if taper is not None:
                w = c + radial * taper(k) + axis * (w - c).dot(axis)
            v_new.co = inv @ w
        ring = new_ring
    bm.verts.index_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    out = [v.index for v in ring]
    bm.to_mesh(obj.data)
    bm.free()
    return out


def subdivide(obj: bpy.types.Object, cuts: int = 1, smooth: float = 0.0) -> None:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True, smooth=smooth)
    bm.to_mesh(obj.data)
    bm.free()


def relax(obj: bpy.types.Object, iterations: int = 5, factor: float = 0.5, keep_boundary: bool = True) -> None:
    """Laplacian smoothing. keep_boundary holds every open edge's vertices
    and their neighbours where they are: smoothed, the oblique cut at his
    wrists threw cuff vertices 27 cm down past his hands, and the stretched
    faces stood out of the first-person arm as a fin (13 Dec 2026)."""
    mod = obj.modifiers.new("Relax", "LAPLACIANSMOOTH")
    mod.iterations = iterations
    mod.lambda_factor = factor
    mod.use_volume_preserve = True
    mod.use_normalized = True
    mod.use_x = mod.use_y = mod.use_z = True
    group = None
    if keep_boundary:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        held = {v.index for v in bm.verts if v.is_boundary}
        held |= {e.other_vert(v).index for v in bm.verts if v.index in held for e in v.link_edges}
        bm.free()
        group = obj.vertex_groups.new(name="RelaxFree")
        group.add([i for i in range(len(obj.data.vertices)) if i not in held], 1.0, "REPLACE")
        mod.vertex_group = group.name
    apply(obj, mod.name)
    if group is not None and "RelaxFree" in obj.vertex_groups:
        obj.vertex_groups.remove(obj.vertex_groups["RelaxFree"])


def apply(obj: bpy.types.Object, modifier: str) -> None:
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier)


def clear_of(obj: bpy.types.Object, body: bpy.types.Object, gap: float = 0.008, passes: int = 3,
             only: set[int] | None = None) -> int:
    """Moves every vertex of obj that is inside the body, or nearer it than
    gap, out along the body's normal to gap. A shell pushed out from two
    surfaces that meet (an A-posed arm and the side of the chest) starts
    inside the body in the armpit, and the cloth solver flings such vertices
    away in long spikes (12 Dec 2026). Returns how many moved."""
    m = body.matrix_world
    tree = BVHTree.FromPolygons([m @ v.co for v in body.data.vertices], [list(p.vertices) for p in body.data.polygons])
    om = obj.matrix_world
    inv = om.inverted()
    moved = 0
    for _ in range(passes):
        for v in obj.data.vertices:
            if only is not None and v.index not in only:
                continue
            w = om @ v.co
            loc, normal, _, dist = tree.find_nearest(w)
            if loc is None:
                continue
            side = (w - loc).dot(normal)
            if side < gap:
                v.co = inv @ (loc + normal.normalized() * gap)
                moved += 1
    obj.data.update()
    return moved


def collider(body: bpy.types.Object, thickness: float = 0.004) -> None:
    mod = body.modifiers.get("Collision") or body.modifiers.new("Collision", "COLLISION")
    body.collision.thickness_outer = thickness
    body.collision.thickness_inner = 0.002
    body.collision.cloth_friction = 5.0


def drape(obj: bpy.types.Object, pin: np.ndarray, frames: int = 40, mass: float = 0.15,
          shrink: float = 0.0, stiffness: float = 15.0, gravity: float = 1.0,
          pressure: float = 0.0) -> None:
    """Cloth simulation from frame 1 to `frames`, then applied. pin: per
    vertex 0..1 (1 holds the vertex where it is)."""
    group = obj.vertex_groups.new(name="Pin")
    for i, w in enumerate(pin):
        if w > 0.0:
            group.add([i], float(min(1.0, w)), "REPLACE")
    mod = obj.modifiers.new("Cloth", "CLOTH")
    s = mod.settings
    s.quality = 8
    s.mass = mass
    s.tension_stiffness = stiffness
    s.compression_stiffness = stiffness
    s.shear_stiffness = stiffness * 0.5
    s.bending_stiffness = 0.6
    s.air_damping = 2.0
    s.vertex_group_mass = "Pin"
    s.pin_stiffness = 1.0
    s.shrink_min = shrink
    s.effector_weights.gravity = gravity
    if pressure:
        s.use_pressure = True
        s.uniform_pressure_force = pressure
    s.quality = 12
    c = mod.collision_settings
    c.use_collision = True
    c.distance_min = 0.004
    c.use_self_collision = False      # with it on, folds pinched together exploded
    c.collision_quality = 5
    mod.point_cache.frame_start = 1
    mod.point_cache.frame_end = frames
    scene = bpy.context.scene
    for f in range(1, frames + 1):
        scene.frame_set(f)
    apply(obj, mod.name)
    scene.frame_set(1)
    if "Pin" in obj.vertex_groups:
        obj.vertex_groups.remove(obj.vertex_groups["Pin"])


def open_front(obj: bpy.types.Object, half_width: float, front_y: float, top_z: float) -> int:
    """Opens a garment down its front (a cardigan): cut along the planes
    x = +-half_width and z = top_z first, so the opening's edges are clean
    lines, then the faces between them in front (y < front_y) and below
    top_z go. Deleting the faces alone left a sawtooth edge (13 Dec 2026).
    Returns how many faces went."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    m = obj.matrix_world
    inv = m.inverted()
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    for co, no in (((half_width, 0, 0), (1, 0, 0)), ((-half_width, 0, 0), (1, 0, 0)), ((0, 0, top_z), (0, 0, 1))):
        local_co = inv @ Vector(co)
        local_no = (inv.to_3x3().transposed().inverted() @ Vector(no)).normalized()
        res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=local_co, plane_no=local_no)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    cut = [f for f in bm.faces
           if (lambda c: abs(c.x) < half_width and c.y < front_y and c.z < top_z)(m @ f.calc_center_median())]
    bmesh.ops.delete(bm, geom=cut, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return len(cut)


def longest_edge(obj: bpy.types.Object) -> float:
    """The longest edge in world units (a stretched face shows up here)."""
    m = np.array(obj.matrix_world)
    co = np.array([v.co for v in obj.data.vertices]) @ m[:3, :3].T
    edges = np.array([e.vertices[:] for e in obj.data.edges])
    return float(np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1).max()) if len(edges) else 0.0


def clean(obj: bpy.types.Object, dist: float = 0.0005) -> None:
    """Welds what the cloth pressed together and removes degenerate faces
    (Solidify's even offset turns a sliver into a spike half a metre long:
    12 Dec 2026). The "origin" attribute (shell()) is put back from the
    nearest vertex before: collapsing an edge averages it, and an average of
    two body indices is some other body vertex (a shoe took an arm's
    weights, 12 Dec 2026)."""
    attr = obj.data.attributes.get("origin")
    before = None
    if attr is not None:
        before = KDTree(len(obj.data.vertices))
        for v in obj.data.vertices:
            before.insert(v.co, v.index)
        before.balance()
        origins = [d.value for d in attr.data]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=dist)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=dist)
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # Faces dissolve_degenerate left with no area (slivers) go too.
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # Where a collapse folded the surface over itself no winding is right
    # for both sides of an edge (validate_assets.py's flipped edges): the
    # smaller face goes.
    flipped = set()
    for e in bm.edges:
        if len(e.link_loops) == 2 and e.link_loops[0].vert == e.link_loops[1].vert:
            flipped.add(min(e.link_faces, key=lambda f: f.calc_area()))
    if flipped:
        bmesh.ops.delete(bm, geom=list(flipped), context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # Cloth is shaded smooth: faces a loop's extension made came flat, and
    # her skirt read as plates (12 Dec 2026).
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()
    if before is not None:
        attr = obj.data.attributes["origin"]
        for v in obj.data.vertices:
            attr.data[v.index].value = origins[before.find(v.co)[1]]


def thicken(obj: bpy.types.Object, thickness: float, offset: float = 1.0) -> None:
    clean(obj)
    mod = obj.modifiers.new("Thickness", "SOLIDIFY")
    mod.thickness = thickness
    mod.offset = offset
    mod.use_even_offset = False
    mod.use_rim = True
    mod.use_quality_normals = True
    apply(obj, mod.name)


def limit_bones(obj: bpy.types.Object, rig: bpy.types.Object, forbidden: tuple[str, ...]) -> None:
    """Moves the weights of bones whose names start with one of `forbidden`
    onto their nearest allowed ancestor. A jacket's cuff that took finger
    weights flew off in spikes when the fingers curled (12 Dec 2026)."""
    import mh_kit as mk
    allowed = {b.name for b in rig.data.bones if not b.name.startswith(forbidden)}
    mapping = {b.name: mk.kept_ancestor(b, allowed) for b in rig.data.bones if b.name not in allowed}
    mk.merge_weights(obj, mapping)


FINGER_BONES = ("thumb_", "index_", "middle_", "ring_", "pinky_")
TOE_BONES = ("bigtoe_", "indextoe_", "middletoe_", "ringtoe_", "littletoe_")


def skin_from_origin(obj: bpy.types.Object, body: bpy.types.Object, rig: bpy.types.Object, smooth: int = 2,
                     forbidden: tuple[str, ...] = None) -> None:
    """A shell's own weights: each vertex takes the weights of the body
    vertex it was made from (shell(): attribute "origin"; extensions carry
    their edge's). Nearest-face transfer gave a jacket's hem, beside the
    A-posed hands, the hands' weights, and it stretched to them when he held
    the camcorder up (12 Dec 2026). Vertices with no origin fall back to the
    nearest face."""
    forbidden = FINGER_BONES + TOE_BONES if forbidden is None else forbidden
    attr = obj.data.attributes.get("origin")
    if attr is None:
        skin_to(obj, body, rig, smooth, forbidden)
        return
    origins = [d.value - 1 for d in attr.data]
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    names = {g.index: g.name for g in body.vertex_groups}
    groups = {}
    orphans = []
    for v, o in zip(obj.data.vertices, origins):
        if o < 0 or o >= len(body.data.vertices):
            orphans.append(v.index)
            continue
        for ge in body.data.vertices[o].groups:
            if ge.weight <= 0.0:
                continue
            name = names[ge.group]
            if name not in groups:
                groups[name] = obj.vertex_groups.new(name=name)
            groups[name].add([v.index], ge.weight, "REPLACE")
    if orphans:
        print(f"  {obj.name}: {len(orphans)} vertices with no body origin take their neighbours' weights")
        orphan_set = set(orphans)
        kd = KDTree(len(obj.data.vertices) - len(orphans))
        for v in obj.data.vertices:
            if v.index not in orphan_set:
                kd.insert(v.co, v.index)
        kd.balance()
        for i in orphans:
            _, j, _ = kd.find(obj.data.vertices[i].co)
            for ge in obj.data.vertices[j].groups:
                obj.vertex_groups[ge.group].add([i], ge.weight, "REPLACE")
    _finish_skin(obj, rig, smooth, forbidden)


def _finish_skin(obj: bpy.types.Object, rig: bpy.types.Object, smooth: int, forbidden: tuple[str, ...]) -> None:
    """Smooths the weights over the mesh's edges (`smooth` passes, half
    toward the neighbours' mean), moves forbidden bones' weights to their
    nearest allowed ancestor, keeps the 4 strongest bones per vertex,
    normalises, and binds obj to the rig. Plain arrays: Blender's
    weight-paint operators (smooth, limit total, normalise) lost a jacket's
    sleeve weights in the build though not in a test (12 Dec 2026)."""
    import mh_kit as mk
    names = [g.name for g in obj.vertex_groups]
    n = len(obj.data.vertices)
    w = np.zeros((n, max(1, len(names))))
    for v in obj.data.vertices:
        for ge in v.groups:
            w[v.index, ge.group] = ge.weight
    if forbidden:
        allowed = {b.name for b in rig.data.bones if not b.name.startswith(forbidden)}
        index = {name: i for i, name in enumerate(names)}
        for i, name in enumerate(list(names)):
            bone = rig.data.bones.get(name)
            if bone is None or name in allowed:
                continue
            target = mk.kept_ancestor(bone, allowed)
            if not target:
                continue
            if target not in index:
                names.append(target)
                index[target] = len(names) - 1
                w = np.c_[w, np.zeros(n)]
            w[:, index[target]] += w[:, i]
            w[:, i] = 0.0
    if smooth:
        edges = np.array([tuple(e.vertices) for e in obj.data.edges], dtype=int)
        degree = np.bincount(edges.ravel(), minlength=n).astype(float)
        for _ in range(smooth):
            acc = np.zeros_like(w)
            np.add.at(acc, edges[:, 0], w[edges[:, 1]])
            np.add.at(acc, edges[:, 1], w[edges[:, 0]])
            mean = acc / np.maximum(degree, 1.0)[:, None]
            w = np.where(degree[:, None] > 0, 0.5 * w + 0.5 * mean, w)
    if w.shape[1] > 4:
        cut = np.sort(w, axis=1)[:, -4][:, None]
        w = np.where(w >= cut, w, 0.0)
    total = w.sum(axis=1, keepdims=True)
    w = np.where(total > 0, w / np.maximum(total, 1e-9), w)
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    used = np.nonzero(w.max(axis=0) > 1e-4)[0]
    for col in used:
        group = obj.vertex_groups.new(name=names[col])
        rows = np.nonzero(w[:, col] > 1e-4)[0]
        for r in rows:
            group.add([int(r)], float(w[r, col]), "REPLACE")
    unweighted = int((total[:, 0] <= 0).sum())
    if unweighted:
        print(f"  {obj.name}: {unweighted} vertices with no weights")
    arm = obj.modifiers.new("Armature", "ARMATURE")
    arm.object = rig
    world = obj.matrix_world.copy()
    obj.parent = rig
    obj.matrix_world = world


def drop_far_weights(obj: bpy.types.Object, rig: bpy.types.Object, reach: float = 0.24) -> int:
    """Takes out of each vertex's skin every bone further from it (at rest) than
    `reach`, and shares its weight among the rest: a point of the Occupant's
    collar followed its hand, and stood out as a spike whenever an arm went out
    (23 Dec 2026). Returns how many weights went."""
    m = rig.matrix_world
    ends = {b.name: (m @ b.head_local, m @ (b.children[0].head_local if len(b.children) == 1 else b.tail_local))
            for b in rig.data.bones}
    gone = 0
    for v in obj.data.vertices:
        at = obj.matrix_world @ v.co
        far, near = [], 0.0
        for g in v.groups:
            name = obj.vertex_groups[g.group].name
            if name not in ends or g.weight <= 0.0:
                continue
            a, b = ends[name]
            along = b - a
            t = max(0.0, min(1.0, (at - a).dot(along) / max(along.length_squared, 1e-9)))
            if (a + along * t - at).length > reach:
                far.append(g.group)
            else:
                near += g.weight
        if not far or near <= 0.0:
            continue
        for index in far:
            obj.vertex_groups[index].remove([v.index])
        for g in v.groups:
            g.weight /= near
        gone += len(far)
    return gone


def skin_to(obj: bpy.types.Object, body: bpy.types.Object, rig: bpy.types.Object, smooth: int = 2,
            forbidden: tuple[str, ...] = FINGER_BONES + TOE_BONES, away_from: set[str] | None = None) -> None:
    """The body's skin weights onto obj (nearest face, interpolated), then
    smoothed so folds do not tear where two bones meet. Clothes follow no
    finger or toe (`forbidden`: their weights go to the hand, the foot).
    away_from: bone patterns (weight_of) whose parts of the source are left
    out: a bag at his hip took the A-posed arm's weights from the jacket's
    sleeve beside it (12 Dec 2026)."""
    if away_from:
        source = body.copy()
        source.data = body.data.copy()
        bpy.context.scene.collection.objects.link(source)
        for mod in list(source.modifiers):
            source.modifiers.remove(mod)
        mask = weight_of(source, away_from) > 0.5
        bm = bmesh.new()
        bm.from_mesh(source.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(mask)[0]], context="VERTS")
        bm.to_mesh(source.data)
        bm.free()
        try:
            skin_to(obj, source, rig, smooth, forbidden)
        finally:
            mesh = source.data
            bpy.data.objects.remove(source)
            bpy.data.meshes.remove(mesh)
        return
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    for g in body.vertex_groups:
        obj.vertex_groups.new(name=g.name)
    mod = obj.modifiers.new("Weights", "DATA_TRANSFER")
    mod.object = body
    mod.use_vert_data = True
    mod.data_types_verts = {"VGROUP_WEIGHTS"}
    mod.vert_mapping = "POLYINTERP_NEAREST"
    mod.layers_vgroup_select_src = "ALL"
    mod.layers_vgroup_select_dst = "NAME"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.datalayout_transfer(modifier=mod.name)
    apply(obj, mod.name)
    _finish_skin(obj, rig, smooth, forbidden)


def metre_uvs(obj: bpy.types.Object) -> None:
    """Box-projected UVs, 1 UV unit = 1 metre (the fabrics tile at their
    real size)."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    me.uv_layers[0].name = "UVMap"        # one name, so joined pieces share one layer
    layer = me.uv_layers[0].data
    m = obj.matrix_world
    for poly in me.polygons:
        n = (m.to_3x3() @ poly.normal)
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = m @ me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                uv = (co.y, co.z)
            elif ax == 1:
                uv = (co.x, co.z)
            else:
                uv = (co.x, co.y)
            layer[li].uv = uv


def distance_to(obj: bpy.types.Object, points: np.ndarray) -> np.ndarray:
    m = obj.matrix_world
    verts = [m @ v.co for v in obj.data.vertices]
    tree = BVHTree.FromPolygons(verts, [list(p.vertices) for p in obj.data.polygons])
    return np.array([tree.find_nearest(Vector(p))[3] for p in points])


def surface_tree(obj: bpy.types.Object) -> BVHTree:
    m = obj.matrix_world
    return BVHTree.FromPolygons([m @ v.co for v in obj.data.vertices], [list(p.vertices) for p in obj.data.polygons])


def on_surface(tree: BVHTree, point: Vector, lift: float) -> tuple[Vector, Vector]:
    """The nearest surface point to `point`, lifted `lift` along its normal;
    and the normal."""
    loc, normal, _, _ = tree.find_nearest(point)
    return loc + normal * lift, normal


def ribbon(name: str, surface: bpy.types.Object, path: list[Vector], width: float, thickness: float,
           lift: float, samples: int = 60, twist_up: Vector | None = None) -> bpy.types.Object:
    """A flat strip (a zip, a strap) along a polyline laid on the surface:
    the path resampled evenly, each sample put on the surface (lifted by
    `lift`), the strip `width` wide across the surface and `thickness`
    thick out of it."""
    tree = surface_tree(surface)
    lengths = [0.0]
    for a, b in zip(path, path[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1]
    pts = []
    for k in range(samples + 1):
        s = total * k / samples
        i = max(j for j in range(len(lengths)) if lengths[j] <= s) if s < total else len(path) - 2
        i = min(i, len(path) - 2)
        t = (s - lengths[i]) / max(lengths[i + 1] - lengths[i], 1e-9)
        pts.append(on_surface(tree, path[i].lerp(path[i + 1], t), lift))
    bm = bmesh.new()
    rows = []
    for k, (p, n) in enumerate(pts):
        nxt = pts[min(k + 1, samples)][0] - pts[max(k - 1, 0)][0]
        side = nxt.cross(n).normalized() * (width / 2)
        out = n.normalized() * thickness
        rows.append([bm.verts.new(p - side), bm.verts.new(p + side), bm.verts.new(p + side + out), bm.verts.new(p - side + out)])
    for a, b in zip(rows, rows[1:]):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return obj


def patch(name: str, surface: bpy.types.Object, centre: Vector, right: Vector, up: Vector,
          size: tuple[float, float], thickness: float, lift: float, cells: tuple[int, int] = (8, 4)) -> bpy.types.Object:
    """A rectangle (a pocket flap) conformed to the surface: a grid of
    size (across, down) centred near `centre`, each point put on the
    surface, then given its thickness."""
    tree = surface_tree(surface)
    nx, ny = cells
    bm = bmesh.new()
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            p = centre + right * (size[0] * (i / nx - 0.5)) + up * (size[1] * (0.5 - j / ny))
            q, _ = on_surface(tree, p, lift)
            row.append(bm.verts.new(q))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    thicken(obj, thickness, offset=1.0)
    return obj


def join(objs: list[bpy.types.Object], name: str) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = out.data.name = name
    return out


def floor_collider(z: float = 0.0) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=2.0)
    mesh = bpy.data.meshes.new("Floor")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Floor", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location.z = z
    obj.modifiers.new("Collision", "COLLISION")
    return obj


def hang_clear(obj: bpy.types.Object, body: bpy.types.Object, verts: set[int], gap: float,
               above: float = 0.15, exclude: np.ndarray | None = None, reach: float = 0.5) -> int:
    """Pushes each of `verts` straight out from the body's vertical axis
    (horizontally) until it is `gap` outside the widest the trunk gets at
    that angle between its height and `above` metres higher: a hem hangs
    from the hips and seat, it does not follow the body back in under them.
    exclude: per body vertex, > 0.5 for parts that are not the trunk (the
    hanging arms: rays hit the hands at hip height and pulled the hem out
    into wings, 12 Dec 2026). Pushing along the nearest body normal instead
    dug the hem into the crotch."""
    m = body.matrix_world
    pts = np.array([m @ v.co for v in body.data.vertices])
    polys = [list(p.vertices) for p in body.data.polygons
             if exclude is None or max(exclude[i] for i in p.vertices) < 0.5]
    tree = BVHTree.FromPolygons([Vector(p) for p in pts], polys)
    trunk = pts if exclude is None else pts[exclude < 0.5]
    om = obj.matrix_world
    inv = om.inverted()
    moved = 0
    for i in verts:
        v = obj.data.vertices[i]
        w = om @ v.co
        best = 0.0
        for hz in np.linspace(w.z, w.z + above, 7):
            slab = trunk[np.abs(trunk[:, 2] - hz) < 0.02]
            if len(slab) == 0:
                continue
            axis = Vector((float(slab[:, 0].mean()), float(slab[:, 1].mean()), hz))
            d = Vector((w.x - axis.x, w.y - axis.y, 0.0))
            if d.length < 1e-6:
                continue
            d.normalize()
            hit = tree.ray_cast(axis + d * reach, -d, reach)
            if hit[0] is not None:
                best = max(best, (hit[0] - axis).length)
        if best <= 0.0:
            continue
        slab = trunk[np.abs(trunk[:, 2] - w.z) < 0.03]
        axis = Vector((float(slab[:, 0].mean()), float(slab[:, 1].mean()), w.z)) if len(slab) else Vector((0, 0, w.z))
        d = Vector((w.x - axis.x, w.y - axis.y, 0.0))
        if d.length < 1e-6:
            continue
        if d.length < best + gap:
            v.co = inv @ (axis + d.normalized() * (best + gap))
            moved += 1
    obj.data.update()
    return moved


def follow_nearest(obj: bpy.types.Object, body: bpy.types.Object, amount: dict[int, float],
                   exclude: np.ndarray | None = None, smooth: int = 6) -> None:
    """Blends the weights of some of obj's vertices toward the weights of the
    nearest point of the body (optionally leaving out parts of it, by vertex
    mask `exclude` > 0.5): amount[i] 0 keeps vertex i's own, 1 takes the
    nearest's. A skirt hung with the waist's weights let the knees swing
    through it; its lower panels have to follow the thighs (12 Dec 2026)."""
    m = body.matrix_world
    pts = [m @ v.co for v in body.data.vertices]
    polys = [list(p.vertices) for p in body.data.polygons
             if exclude is None or max(exclude[i] for i in p.vertices) < 0.5]
    tree = BVHTree.FromPolygons(pts, polys)
    bnames = {g.index: g.name for g in body.vertex_groups}
    om = obj.matrix_world
    groups = {g.name: g for g in obj.vertex_groups}
    for i, t in amount.items():
        if t <= 0.0:
            continue
        loc, _, face, _ = tree.find_nearest(om @ obj.data.vertices[i].co)
        if face is None:
            continue
        corners = polys[face]
        d = np.array([1.0 / max((pts[c] - loc).length, 1e-5) for c in corners])
        d /= d.sum()
        near: dict[str, float] = {}
        for c, wc in zip(corners, d):
            for ge in body.data.vertices[c].groups:
                near[bnames[ge.group]] = near.get(bnames[ge.group], 0.0) + ge.weight * wc
        own = {obj.vertex_groups[ge.group].name: ge.weight for ge in obj.data.vertices[i].groups}
        for name in set(own) | set(near):
            w = (1.0 - t) * own.get(name, 0.0) + t * near.get(name, 0.0)
            if name not in groups:
                groups[name] = obj.vertex_groups.new(name=name)
            if w > 1e-4:
                groups[name].add([i], w, "REPLACE")
            elif name in own:
                groups[name].remove([i])
    if smooth:
        _smooth_some(obj, {i for i, t in amount.items() if t > 0.0}, smooth)


def _smooth_some(obj: bpy.types.Object, verts: set[int], passes: int) -> None:
    """Smooths the weights of `verts` toward their neighbours' (half each
    pass), keeps 4 bones, normalises. The nearest body face jumps from one
    thigh to the other down the front of a skirt: the panel tore there
    (12 Dec 2026)."""
    names = [g.name for g in obj.vertex_groups]
    n = len(obj.data.vertices)
    w = np.zeros((n, len(names)))
    for v in obj.data.vertices:
        for ge in v.groups:
            w[v.index, ge.group] = ge.weight
    edges = np.array([tuple(e.vertices) for e in obj.data.edges], dtype=int)
    degree = np.bincount(edges.ravel(), minlength=n).astype(float)
    free = np.zeros(n, dtype=bool)
    free[list(verts)] = True
    free &= degree > 0
    for _ in range(passes):
        acc = np.zeros_like(w)
        np.add.at(acc, edges[:, 0], w[edges[:, 1]])
        np.add.at(acc, edges[:, 1], w[edges[:, 0]])
        mean = acc / np.maximum(degree, 1.0)[:, None]
        w = np.where(free[:, None], 0.5 * w + 0.5 * mean, w)
    if w.shape[1] > 4:
        cut = np.sort(w, axis=1)[:, -4][:, None]
        w = np.where(free[:, None] & (w < cut), 0.0, w)
    total = w.sum(axis=1, keepdims=True)
    w = np.where(free[:, None] & (total > 0), w / np.maximum(total, 1e-9), w)
    groups = list(obj.vertex_groups)
    for i in np.nonzero(free)[0]:
        for col, g in enumerate(groups):
            if w[i, col] > 1e-4:
                g.add([int(i)], float(w[i, col]), "REPLACE")
            else:
                g.remove([int(i)])
