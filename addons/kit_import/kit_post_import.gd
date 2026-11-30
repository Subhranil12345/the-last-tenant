@tool
extends EditorScenePostImportPlugin
## Runs on every imported 3D scene (.glb from Blender).
##
## 1. Materials: Blender only exports material NAMES (no textures). Any surface
##    whose material name matches res://assets/materials/kit/<name>.tres gets
##    that shared library material, so textures live in one place and are
##    tuned in Godot.
## 2. Collision (Blender naming, see docs/blender_pipeline.md):
##    - "Name_COL"                -> Godot builds collision from the visible mesh.
##    - "Name_Collision_COLONLY"  -> invisible collider; tagged with
##      collision_visual metadata pointing at sibling "Name", so
##      CollisionAudit compares it with the right mesh.
##    - "Name_Proxy_COLONLY"      -> deliberate stand-in (e.g. stair ramp);
##      added to group "collision_proxy" so the audit skips it.
## 3. "Name_Detail" meshes (small floor-level details with no collision of
##    their own, e.g. a manhole cover 5 mm proud of the road) -> group
##    "visual_only": an explicit, audited exception.

const MATERIAL_LIBRARY := "res://assets/materials/kit/%s.tres"
const COLLISION_SUFFIX := "_Collision"
const PROXY_SUFFIX := "_Proxy"
const DETAIL_SUFFIX := "_Detail"


func _post_process(scene: Node) -> void:
	_process_node(scene)


func _process_node(node: Node) -> void:
	if node is MeshInstance3D:
		_assign_library_materials(node as MeshInstance3D)
		if String(node.name).ends_with(DETAIL_SUFFIX):
			node.add_to_group(&"visual_only", true)
	elif node is StaticBody3D:
		_tag_collision(node as StaticBody3D)
	for child in node.get_children():
		_process_node(child)


func _assign_library_materials(mesh_instance: MeshInstance3D) -> void:
	var mesh := mesh_instance.mesh
	if mesh == null:
		return
	for i in mesh.get_surface_count():
		var imported := mesh.surface_get_material(i)
		if imported == null:
			continue
		var path := MATERIAL_LIBRARY % imported.resource_name
		if ResourceLoader.exists(path):
			mesh.surface_set_material(i, load(path))
		else:
			push_warning("Kit import: no library material '%s' for %s" % [imported.resource_name, mesh_instance.name])


func _tag_collision(body: StaticBody3D) -> void:
	body.collision_layer = 1
	body.collision_mask = 0
	var body_name := String(body.name)
	if body_name.ends_with(PROXY_SUFFIX):
		body.add_to_group(&"collision_proxy", true)
	elif body_name.ends_with(COLLISION_SUFFIX):
		var visual_name := body_name.trim_suffix(COLLISION_SUFFIX)
		var parent := body.get_parent()
		if parent and parent.has_node(NodePath(visual_name)):
			body.set_meta(&"collision_visual", NodePath("../" + visual_name))
		else:
			push_warning("Kit import: %s has no visible mesh named %s" % [body_name, visual_name])
