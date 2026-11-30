extends TestSuite
## GLB import validation (testing spec B). For every kit piece in every spec
## in tests/specs/:
## the .glb loads, has no missing dependencies, contains the expected nodes,
## uses library materials, has collision, and its imported size, position and
## orientation match the Blender spec (Blender Z-up -> Godot Y-up).
##
##   Godot_console.exe --headless --path . res://tests/glb_import_test.tscn

const SPEC_DIR := "res://tests/specs"


func _ready() -> void:
	var files := Array(DirAccess.get_files_at(SPEC_DIR)).filter(func(f: String) -> bool: return f.ends_with(".json"))
	check(files.size() >= 3, "kit specs found: %s" % [files])
	for file: String in files:
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [SPEC_DIR, file]))
		var tolerance: float = spec.tolerance_m
		section("GLB import: %s (%s)" % [spec.glb_dir, file])
		for piece: String in spec.pieces:
			var p: Dictionary = spec.pieces[piece]
			_validate(piece, p, spec.glb_dir, float(p.get("tolerance_m", tolerance)))
		_check_no_unexpected_glbs(spec)
	finish()


func _validate(piece: String, p: Dictionary, dir: String, tolerance: float) -> void:
	var path := "%s/%s.glb" % [dir, piece]
	if not check(ResourceLoader.exists(path), "%s: .glb exists and is imported" % piece):
		return
	var missing := []
	for dep in ResourceLoader.get_dependencies(path):
		var dep_path := dep.get_slice("::", 2) if dep.contains("::") else dep
		if not ResourceLoader.exists(dep_path):
			missing.append(dep_path)
	check(missing.is_empty(), "%s: no missing external resources" % piece, str(missing))

	var scene := (load(path) as PackedScene).instantiate()
	add_child(scene)

	# Expected nodes: "_COL" -> mesh named without the suffix (collision inside);
	# "_Collision_COLONLY" -> StaticBody3D "<Name>_Collision"; others as-is.
	var missing_nodes := []
	for obj: String in p.objects:
		var node_name := obj.trim_suffix("_COL").trim_suffix("_COLONLY")
		if scene.find_child(node_name, true, false) == null:
			missing_nodes.append(node_name)
	check(missing_nodes.is_empty(), "%s: expected nodes exist" % piece, "missing %s" % [missing_nodes])

	var meshes := scene.find_children("*", "MeshInstance3D", true, false)
	var materials := {}
	var bad_materials := []
	var bounds := AABB()
	var first := true
	var transforms_ok := true
	for m: MeshInstance3D in meshes:
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat and mat.resource_path.begins_with("res://assets/materials/kit/"):
				materials[mat.resource_path.get_file().get_basename()] = true
			else:
				bad_materials.append("%s surface %d" % [m.name, i])
		var box := m.global_transform * m.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		transforms_ok = transforms_ok and m.transform.basis.is_equal_approx(Basis.IDENTITY)
	check(bad_materials.is_empty(), "%s: every surface uses a library material" % piece, str(bad_materials))
	var expected_mats: Array = p.materials.duplicate()
	expected_mats.sort()
	var got_mats: Array = materials.keys()
	got_mats.sort()
	check(got_mats == expected_mats, "%s: materials match the spec" % piece, "got %s, expected %s" % [got_mats, expected_mats])

	var shapes := scene.find_children("*", "CollisionShape3D", true, false).filter(
		func(s: CollisionShape3D) -> bool: return s.shape != null and s.get_parent() is StaticBody3D)
	if p.collision == "NONE":
		check(shapes.is_empty(), "%s: no-collision prop (hand-held / overhead) has no collision" % piece)
	else:
		check(not shapes.is_empty(), "%s: collision geometry is present" % piece)
	# Explicit exceptions must arrive tagged, so the collision audit knows.
	var untagged := []
	for node: Node in scene.find_children("*", "", true, false):
		var n := String(node.name)
		if n.ends_with("_Detail") and not node.is_in_group(&"visual_only"):
			untagged.append(n)
		if n.ends_with("_Proxy") and not node.is_in_group(&"collision_proxy"):
			untagged.append(n)
	check(untagged.is_empty(), "%s: _Detail / _Proxy nodes are tagged visual_only / collision_proxy" % piece, str(untagged))

	# Blender (x, y, z) -> Godot (x, z, -y).
	var lo: Array = p.bounds[0]
	var hi: Array = p.bounds[1]
	var want := AABB(Vector3(lo[0], lo[2], -float(hi[1])),
		Vector3(float(hi[0]) - float(lo[0]), float(hi[2]) - float(lo[2]), float(hi[1]) - float(lo[1])))
	var err := maxf((bounds.position - want.position).abs()[(bounds.position - want.position).abs().max_axis_index()],
		(bounds.end - want.end).abs()[(bounds.end - want.end).abs().max_axis_index()])
	check(err <= tolerance, "%s: imported size/position match Blender (off %.4f m)" % [piece, err],
		"got %s, expected %s" % [bounds, want])
	check(transforms_ok and is_equal_approx((scene as Node3D).scale.x, 1.0),
		"%s: no unexpected scaling or rotation on import" % piece)
	scene.free()


func _check_no_unexpected_glbs(spec: Dictionary) -> void:
	var unexpected := []
	for file in DirAccess.get_files_at(spec.glb_dir):
		if file.ends_with(".glb") and not spec.pieces.has(file.get_basename()):
			unexpected.append(file)
	check(unexpected.is_empty(), "%s: no .glb files without a spec entry" % spec.glb_dir, str(unexpected))
