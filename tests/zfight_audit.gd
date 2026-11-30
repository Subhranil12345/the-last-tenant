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

const PLANE_EPSILON := 0.001      # metres: "same plane"
const MIN_OVERLAP_M2 := 0.0001    # 1 cm² of overlap counts


## Returns one line per overlapping pair (grouped by plane); empty = clean.
static func run(root: Node) -> PackedStringArray:
	var buckets := {}   # plane key -> Array of [owner_name, PackedVector2Array, Rect2]
	for entry in _collect_meshes(root):
		var xform: Transform3D = entry[0]
		var mesh: Mesh = entry[1]
		var owner_name: String = entry[2]
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := indices.size() if not indices.is_empty() else verts.size()
			for t in range(0, count, 3):
				var a := xform * verts[indices[t] if not indices.is_empty() else t]
				var b := xform * verts[indices[t + 1] if not indices.is_empty() else t + 1]
				var c := xform * verts[indices[t + 2] if not indices.is_empty() else t + 2]
				var n := (b - a).cross(c - a)
				if n.length_squared() < 1e-12:
					continue
				n = n.normalized()
				var key := "%d,%d,%d,%d" % [roundi(n.x * 1000), roundi(n.y * 1000), roundi(n.z * 1000),
					roundi(n.dot(a) / PLANE_EPSILON)]
				var poly := _project([a, b, c], n)
				var rect := Rect2(poly[0], Vector2.ZERO).expand(poly[1]).expand(poly[2])
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append([owner_name, poly, rect])

	# A single mesh can't z-fight with itself here (CSG roots are unions; kit
	# pieces are checked for duplicate geometry in Blender), so only triangles
	# from DIFFERENT meshes in the same plane are compared.
	var problems := PackedStringArray()
	for key: String in buckets:
		var by_owner := {}
		for tri: Array in buckets[key]:
			if not by_owner.has(tri[0]):
				by_owner[tri[0]] = []
			by_owner[tri[0]].append(tri)
		if by_owner.size() < 2:
			continue
		var owners := by_owner.keys()
		var reported := {}
		for oi in owners.size():
			for oj in range(oi + 1, owners.size()):
				for ti: Array in by_owner[owners[oi]]:
					for tj: Array in by_owner[owners[oj]]:
						_compare(ti, tj, key, reported, problems)
	return problems


static func _compare(a: Array, b: Array, key: String, reported: Dictionary, problems: PackedStringArray) -> void:
	var ri: Rect2 = a[2]
	var rj: Rect2 = b[2]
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
	for piece in Geometry2D.intersect_polygons(a[1], b[1]):
		area += absf(_area(piece))
	if area < MIN_OVERLAP_M2:
		return
	var pair := "%s <-> %s" % [a[0], b[0]]
	if not reported.has(pair):
		reported[pair] = true
		var centre: Vector2 = ri.intersection(rj).get_center()
		problems.append("z-fight on plane [%s]: %s (around %s in plane coords)" % [key, pair, centre])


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


static func _project(points: Array, n: Vector3) -> PackedVector2Array:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var out := PackedVector2Array()
	for p: Vector3 in points:
		out.append(Vector2(p.dot(u), p.dot(v)))
	return out


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		s += poly[i].cross(poly[(i + 1) % poly.size()])
	return s * 0.5
