class_name ZFightAudit
extends RefCounted
## Finds z-fighting: two visible surfaces lying in the same plane, facing the
## same way, and overlapping. The GPU can't decide which to draw, so they
## flicker and show "glitchy" strips at edges (e.g. the top of a basement wall
## lying exactly in the ground-floor surface).
##
## Works on the real rendered geometry: CSG roots (their built mesh), mesh
## instances (kit pieces, props, doors). Faces in the same plane but facing
## opposite ways (back to back inside a solid) are not reported: one of them is
## always culled.
##
## "The same plane" is decided where the two surfaces overlap: less than
## PLANE_EPSILON apart there, measured across them. Triangles are first sorted
## by the way they face (to 0.001, about 0.03 degrees) and by height along that
## shared direction in cells of PLANE_EPSILON; a triangle is entered in every
## cell it reaches and in the next one, so two that come within PLANE_EPSILON
## of each other always meet in a cell. All of a group is measured along the
## group's one direction, never along each triangle's own normal: a face that
## leans by a hundredth of a degree would otherwise be judged by where its
## plane passes the world origin, which may be many metres away.
##
## In passes, for the memory (kept whole, a level's triangles took over 4 GB):
## first only the way each triangle faces is noted, then the cells reached by
## those that face a way two meshes share; only the triangles in a cell that
## two meshes reach are kept and compared, the only ones that could be found.

const PLANE_EPSILON := 0.001      # metres: closer than this is "the same plane"
const MIN_OVERLAP_M2 := 0.0001    # 1 cm² of overlap counts
const FACING_STEPS := 1000.0      # triangles are grouped by normal, to three decimals
const FLOAT_SLACK := 0.00002      # surfaces built exactly PLANE_EPSILON apart are apart (32-bit coordinates, 100 m out)

# One triangle: [owner, its corners in the group's plane, their bounds, its
# normal, its plane offset (normal . corner), the first cell it is entered in].
enum {OWNER, POLY, RECT, NORMAL, OFFSET, FIRST_CELL}

const SHARED := -1
const NO_AREA := -1
const PARTS := 48
const PARALLEL := 6       # of the laptop's threads: other suites run beside it
const CELLS := 1 << 24    # more than there are cells along one direction, either way (8 km)


## Returns one line per overlapping pair (grouped by plane); empty = clean.
##
## Only surfaces that face the same way can clash, so the facings are dealt out
## to PARTS and those run side by side (PARALLEL at a time).
static func run(root: Node) -> PackedStringArray:
	var meshes := _collect_meshes(root)
	var corners_of := {}   # mesh -> its triangles' corners (read here: the threads touch no resource)
	for entry: Array in meshes:
		if not corners_of.has(entry[1]):
			var all := PackedVector3Array()
			for s in (entry[1] as Mesh).get_surface_count():
				all.append_array(_corners(entry[1] as Mesh, s))
			corners_of[entry[1]] = all
	var solids := []       # [transform, corners, name, the way each triangle faces]
	var faced_by := {}     # facing -> the one mesh facing that way, or SHARED
	for m in meshes.size():
		var ways := _facings(meshes[m][0] as Transform3D, corners_of[meshes[m][1]] as PackedVector3Array)
		solids.append([meshes[m][0], corners_of[meshes[m][1]], meshes[m][2], ways])
		for way in ways:
			if way != NO_AREA and faced_by.get_or_add(way, m) != m:
				faced_by[way] = SHARED
	var dealt := []        # each part's triangles: mesh, triangle, mesh, triangle, ...
	for k in PARTS:
		dealt.append(PackedInt32Array())
	for m in solids.size():
		var ways: PackedInt64Array = solids[m][3]
		for at in ways.size():
			if ways[at] != NO_AREA and faced_by[ways[at]] == SHARED:
				var part: PackedInt32Array = dealt[ways[at] * 7919 % PARTS]
				part.append(m)
				part.append(at)
				dealt[ways[at] * 7919 % PARTS] = part
	var found: Array[PackedStringArray] = []
	found.resize(PARTS)
	var lock := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void:
		var problems := _part(solids, dealt[k] as PackedInt32Array)
		lock.lock()
		found[k] = problems
		lock.unlock(), PARTS, PARALLEL, true, "ZFightAudit")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var problems := PackedStringArray()
	for part in found:
		problems.append_array(part)
	return problems


## The clashes among some triangles: all there are of the ways they face.
static func _part(solids: Array, triangles: PackedInt32Array) -> PackedStringArray:
	var reached_by := {}   # facing and cell -> the one mesh with a triangle there, or SHARED
	var cells := {}        # "nx,ny,nz,cell" -> Array of triangles
	for keeping: bool in [false, true]:
		for i in range(0, triangles.size(), 2):
			var m := triangles[i]
			var at := triangles[i + 1]
			var solid: Array = solids[m]
			var xform: Transform3D = solid[0]
			var corners: PackedVector3Array = solid[1]
			var way := (solid[3] as PackedInt64Array)[at]
			var a := xform * corners[at * 3]
			var b := xform * corners[at * 3 + 1]
			var c := xform * corners[at * 3 + 2]
			var n := (b - a).cross(c - a).normalized()
			var rounded := (n * FACING_STEPS).round()
			var along := rounded.normalized()
			var heights := Vector3(along.dot(a), along.dot(b), along.dot(c))
			var first := floori(heights[heights.min_axis_index()] / PLANE_EPSILON)
			var last := floori(heights[heights.max_axis_index()] / PLANE_EPSILON) + 1
			if not keeping:
				for cell in range(first, last + 1):
					var place := way * CELLS + cell
					if reached_by.get_or_add(place, m) != m:
						reached_by[place] = SHARED
				continue
			var triangle := []
			for cell in range(first, last + 1):
				if reached_by[way * CELLS + cell] != SHARED:
					continue
				if triangle.is_empty():
					var poly := _project([a, b, c], along)
					var rect := Rect2(poly[0], Vector2.ZERO).expand(poly[1]).expand(poly[2])
					triangle = [solid[2], poly, rect, n, n.dot(a), first]
				var key := "%d,%d,%d,%d" % [int(rounded.x), int(rounded.y), int(rounded.z), cell]
				if not cells.has(key):
					cells[key] = []
				cells[key].append(triangle)

	# A single mesh can't z-fight with itself here (CSG roots are unions; kit
	# pieces are checked for duplicate geometry in Blender), so only triangles
	# from DIFFERENT meshes are compared.
	var problems := PackedStringArray()
	var reported := {}
	for key: String in cells:
		var by_owner := {}
		for triangle: Array in cells[key]:
			if not by_owner.has(triangle[OWNER]):
				by_owner[triangle[OWNER]] = []
			by_owner[triangle[OWNER]].append(triangle)
		if by_owner.size() < 2:
			continue
		var cell := int(key.get_slice(",", 3))
		var along := _direction(key)
		var owners := by_owner.keys()
		# Most meshes in a plane are metres apart: where their outlines do not
		# meet, none of their triangles do.
		var outlines: Array[Rect2] = []
		for owner_name: String in owners:
			outlines.append(_outline(by_owner[owner_name] as Array))
		for oi in owners.size():
			for oj in range(oi + 1, owners.size()):
				if not outlines[oi].intersects(outlines[oj]):
					continue
				var others: Array = (by_owner[owners[oj]] as Array).filter(
					func(tj: Array) -> bool: return outlines[oi].intersects(tj[RECT] as Rect2))
				for ti: Array in by_owner[owners[oi]]:
					if not outlines[oj].intersects(ti[RECT] as Rect2):
						continue
					for tj: Array in others:
						# Two triangles may share several cells: they are compared in the first.
						if maxi(ti[FIRST_CELL], tj[FIRST_CELL]) == cell:
							_compare(ti, tj, key, along, reported, problems)
	return problems


## What some triangles cover between them, in their plane.
static func _outline(triangles: Array) -> Rect2:
	var all: Rect2 = triangles[0][RECT]
	for triangle: Array in triangles:
		all = all.merge(triangle[RECT] as Rect2)
	return all


## The corners of a surface's triangles, three by three.
static func _corners(mesh: Mesh, surface: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return verts
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var corners := PackedVector3Array()
	corners.resize(indices.size())
	for i in indices.size():
		corners[i] = verts[indices[i]]
	return corners


## The way each triangle of a mesh faces, to three decimals, as one number.
static func _facings(xform: Transform3D, corners: PackedVector3Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	for t in range(0, corners.size(), 3):
		var a := xform * corners[t]
		var n := (xform * corners[t + 1] - a).cross(xform * corners[t + 2] - a)
		if n.length_squared() < 1e-12:
			out.append(NO_AREA)
			continue
		var way := Vector3i((n.normalized() * FACING_STEPS).round()) + Vector3i.ONE * 1000
		out.append((way.x * 2001 + way.y) * 2001 + way.z)
	return out


static func _compare(a: Array, b: Array, key: String, along: Vector3, reported: Dictionary, problems: PackedStringArray) -> void:
	var ri: Rect2 = a[RECT]
	var rj: Rect2 = b[RECT]
	# Quick reject on bounding rects shrunk by 1 mm (touching edges don't
	# count). Slivers thinner than 2 mm can't be shrunk: test them as they are.
	var gi := ri.grow(-0.001)
	var gj := rj.grow(-0.001)
	if gi.size.x > 0.0 and gi.size.y > 0.0 and gj.size.x > 0.0 and gj.size.y > 0.0:
		if not gi.intersects(gj):
			return
	elif not ri.intersects(rj):
		return
	var area := 0.0
	var largest := 0.0
	var centre := Vector2.ZERO
	for piece in Geometry2D.intersect_polygons(a[POLY], b[POLY]):
		var piece_area := absf(_area(piece))
		area += piece_area
		if piece_area > largest:
			largest = piece_area
			centre = Vector2.ZERO
			for corner: Vector2 in piece:
				centre += corner / piece.size()
	if area < MIN_OVERLAP_M2:
		return
	# How far apart the two surfaces are in the middle of where they overlap.
	var basis := _basis(along)
	var foot: Vector3 = basis[0] * centre.x + basis[1] * centre.y
	var height_a := _height_over(a, foot, along)
	var height_b := _height_over(b, foot, along)
	var apart := absf(height_a - height_b)
	if apart >= PLANE_EPSILON - FLOAT_SLACK:
		return
	var names: Array[String] = [a[OWNER], b[OWNER]]
	names.sort()
	var pair := "%s <-> %s" % names
	# Once per pair of meshes and plane (planes a centimetre apart are different planes).
	var seen := "%s|%s|%d" % [pair, key.get_slice(",", 0) + key.get_slice(",", 1) + key.get_slice(",", 2), roundi(height_a * 100.0)]
	if not reported.has(seen):
		reported[seen] = true
		var where := foot + along * height_a
		problems.append("z-fight on plane [%s]: %s (around (%.2f, %.2f, %.2f), %.2f mm apart)"
			% [key, pair, where.x, where.y, where.z, apart * 1000.0])


## Where the plane of `triangle` passes over `foot` (a point of the group's
## plane through the origin), as a height along the group's direction.
static func _height_over(triangle: Array, foot: Vector3, along: Vector3) -> float:
	var n: Vector3 = triangle[NORMAL]
	return (float(triangle[OFFSET]) - n.dot(foot)) / n.dot(along)


## The one direction a group of triangles is measured along: its rounded
## normal, from the first three numbers of a cell's key.
static func _direction(key: String) -> Vector3:
	return Vector3(float(key.get_slice(",", 0)), float(key.get_slice(",", 1)), float(key.get_slice(",", 2))).normalized()


static func _collect_meshes(root: Node) -> Array:
	var out := []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is CSGShape3D:
			var csg := node as CSGShape3D
			if csg.is_root_shape() and csg.visible:
				var built := csg.get_meshes()
				if built.size() == 2 and built[1] != null:
					out.append([csg.global_transform * (built[0] as Transform3D), built[1], str(root.get_path_to(csg))])
			continue  # children are part of the root's built mesh
		if node is MeshInstance3D and (node as MeshInstance3D).mesh and (node as MeshInstance3D).is_visible_in_tree():
			out.append([(node as MeshInstance3D).global_transform, (node as MeshInstance3D).mesh, str(root.get_path_to(node))])
		for child in node.get_children():
			stack.append(child)
	return out


## Two directions that span the plane square to `n`.
static func _basis(n: Vector3) -> Array[Vector3]:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	return [u, n.cross(u)]


static func _project(points: Array, n: Vector3) -> PackedVector2Array:
	var basis := _basis(n)
	var out := PackedVector2Array()
	for p: Vector3 in points:
		out.append(Vector2(p.dot(basis[0]), p.dot(basis[1])))
	return out


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		s += poly[i].cross(poly[(i + 1) % poly.size()])
	return s * 0.5
