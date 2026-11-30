class_name CollisionAudit
extends RefCounted
## Checks that collision matches what the player sees. Run it on every level
## (see tests/phase0_smoke_test.gd) and on every imported Blender asset.
##
## Rules it enforces:
##  1. Every physics body's collision shapes must cover the same space as its
##     visible meshes, within TOLERANCE (compared as world-space bounding boxes).
##     Its meshes are the body's MeshInstance3D descendants, or its parent mesh
##     (the Blender "-col" import pattern), or the node named in its
##     "collision_visual" metadata.
##  2. Every CSG root must have use_collision on (collision is then generated
##     from the exact same geometry).
##
## Opt-outs, which must be deliberate:
##  - group "collision_proxy" on a body: intentionally differs from the visuals
##    (e.g. the smooth ramp laid over the stair corners).
##  - group "visual_only" on a mesh: small detail with no collision (handles).
##  - group "no_collision" on a CSG root: decoration you can walk through.

const TOLERANCE := 0.01  # metres


## Returns one human-readable line per problem; empty means aligned.
static func run(root: Node) -> PackedStringArray:
	var problems := PackedStringArray()
	for node in _all_nodes(root):
		if node is CSGShape3D and (node as CSGShape3D).is_root_shape():
			var csg := node as CSGShape3D
			if not csg.use_collision and not csg.is_in_group(&"no_collision"):
				problems.append("%s: CSG root has use_collision off" % root.get_path_to(csg))
		elif node is PhysicsBody3D and not node is CharacterBody3D:
			var problem := _audit_body(node as PhysicsBody3D, root)
			if not problem.is_empty():
				problems.append(problem)
	return problems


static func _audit_body(body: PhysicsBody3D, root: Node) -> String:
	if body.is_in_group(&"collision_proxy"):
		return ""
	var label := str(root.get_path_to(body))

	var collision_box := _collision_aabb(body)
	if collision_box.size == Vector3.ZERO:
		return "%s: body has no collision shapes" % label

	var visual_box := _visual_aabb(body)
	if visual_box.size == Vector3.ZERO:
		return "%s: collision with no visible mesh (add it to group collision_proxy if intended)" % label

	var start_error := (visual_box.position - collision_box.position).abs()
	var end_error := (visual_box.end - collision_box.end).abs()
	var worst := maxf(start_error[start_error.max_axis_index()], end_error[end_error.max_axis_index()])
	if worst > TOLERANCE:
		return "%s: collision is off from the visuals by %.3f m (visual %s vs collision %s)" \
			% [label, worst, visual_box, collision_box]
	return ""


## Where the collision REALLY is: the body's transform is read from the
## physics server, not the scene tree. They can disagree (e.g. an
## AnimatableBody3D with sync_to_physics on whose parent rotates: the door
## looks open but its collider is still closed). Only the physics transform
## is what blocks the player.
static func _collision_aabb(body: PhysicsBody3D) -> AABB:
	var physics_xform: Transform3D = PhysicsServer3D.body_get_state(body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
	var node_to_physics := physics_xform * body.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for child in body.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.shape == null or shape_node.disabled:
			continue
		var shape_box := node_to_physics * shape_node.global_transform * shape_node.shape.get_debug_mesh().get_aabb()
		box = shape_box if first else box.merge(shape_box)
		first = false
	return box


static func _visual_aabb(body: PhysicsBody3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	if body.has_meta(&"collision_visual"):
		var target := body.get_node_or_null(body.get_meta(&"collision_visual") as NodePath)
		if target is MeshInstance3D:
			meshes.append(target)
	if meshes.is_empty():
		for node in _all_nodes(body):
			if node is MeshInstance3D and not node.is_in_group(&"visual_only"):
				meshes.append(node)
	if meshes.is_empty() and body.get_parent() is MeshInstance3D:
		meshes.append(body.get_parent())

	var box := AABB()
	var first := true
	for mesh in meshes:
		var mesh_box := mesh.global_transform * mesh.get_aabb()
		box = mesh_box if first else box.merge(mesh_box)
		first = false
	return box


static func _all_nodes(root: Node) -> Array[Node]:
	var result: Array[Node] = [root]
	for child in root.get_children():
		result.append_array(_all_nodes(child))
	return result
