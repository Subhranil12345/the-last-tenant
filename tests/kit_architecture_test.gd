extends TestSuite
## Verifies the Blender architecture kit inside a real assembled space:
## collision audit, materials, and the player physically meeting each surface
## exactly where it is drawn.
##
##   Godot_console.exe --headless --path . res://tests/kit_architecture_test.tscn

const LEVEL := preload("res://levels/kit_test/architecture_kit_test.tscn")
const CAPSULE_RADIUS := 0.3
const TOLERANCE := 0.02  # metres; capsule contact + physics margin

var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)

	_test_collision_audit()
	_test_no_z_fighting()
	_test_library_materials()
	_test_ceiling_height()
	_test_no_gaps()
	await _test_walk_into("end wall (window)", Vector3(1, 0.02, -2), 0.0, func() -> float: return _player.global_position.z, -6.0 + CAPSULE_RADIUS)
	await _test_walk_into("left wall", Vector3(1, 0.02, -2), PI / 2.0, func() -> float: return _player.global_position.x, 0.0 + CAPSULE_RADIUS)
	await _test_doorway()

	finish()


func _test_collision_audit() -> void:
	var problems := CollisionAudit.run(_level)
	for problem in problems:
		print("        ", problem)
	check(problems.is_empty(), "collision audit: kit collision matches visuals (%d problem(s))" % problems.size())


func _test_library_materials() -> void:
	var missing := 0
	# The player is present so the walking checks can run, but their phone and
	# camcorder materials are not part of the architecture kit audit.
	for node in _level.get_node("Kit").find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat == null or not mat.resource_path.begins_with("res://assets/materials/kit/"):
				missing += 1
	check(missing == 0, "every kit surface uses a library material (%d without)" % missing)


func _test_ceiling_height() -> void:
	var space := _level.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1, 1, -2), Vector3(1, 5, -2)))
	var height: float = hit.position.y if hit else -1.0
	check(absf(height - 2.8) < 0.005, "ceiling collision at 2.8 m clear height (hit %.3f)" % height)


## Scans every 10 cm along both walls, the floor and the ceiling at three
## heights: each ray must hit collision exactly at the drawn surface. Catches
## gaps between modular pieces and collision floating off the visual.
func _test_no_gaps() -> void:
	var space := _level.get_world_3d().direct_space_state
	var bad: Array[String] = []
	var rays := 0
	var z := -0.05
	while z > -5.95:
		for y: float in [0.3, 1.2, 2.4]:
			var left := _ray(space, Vector3(1, y, z), Vector3(-5, y, z))
			rays += 1
			if absf(left.x) > 0.005:
				bad.append("left wall at z %.2f y %.1f hit x %.3f" % [z, y, left.x])
			var in_doorway := z < -3.0 and z > -4.0 and y < 2.1
			if not in_doorway:
				var right := _ray(space, Vector3(1, y, z), Vector3(5, y, z))
				rays += 1
				if absf(right.x - 2.0) > 0.005:
					bad.append("right wall at z %.2f y %.1f hit x %.3f" % [z, y, right.x])
		for x: float in [0.25, 1.0, 1.75]:
			var floor_hit := _ray(space, Vector3(x, 1, z), Vector3(x, -3, z))
			var ceiling_hit := _ray(space, Vector3(x, 1, z), Vector3(x, 5, z))
			rays += 2
			if absf(floor_hit.y) > 0.005:
				bad.append("floor at x %.2f z %.2f hit y %.3f" % [x, z, floor_hit.y])
			if absf(ceiling_hit.y - 2.8) > 0.005:
				bad.append("ceiling at x %.2f z %.2f hit y %.3f" % [x, z, ceiling_hit.y])
		z -= 0.1
	check(bad.is_empty(), "no gaps or offsets: %d rays across every seam hit the drawn surface within 5 mm" % rays,
		"; ".join(bad.slice(0, 6)))


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	return hit.position if hit else Vector3(INF, INF, INF)


## Walks the player into a surface and checks they stop exactly at it.
func _test_walk_into(label: String, start: Vector3, yaw: float, coordinate: Callable, expected: float) -> void:
	await _teleport(start, yaw)
	Input.action_press(&"move_forward")
	await seconds(4.0)
	Input.action_release(&"move_forward")
	await frames(3)
	var actual: float = coordinate.call()
	check(absf(actual - expected) < TOLERANCE and _player.is_on_floor(),
		"player stops flush against the %s (%.3f, expected %.3f)" % [label, actual, expected])


func _test_doorway() -> void:
	await _teleport(Vector3(1, 0.02, -3.5), -PI / 2.0)  # face +X, centred on the doorway
	# Walk until just past the wall (x 2.2) and onto the 2 m landing; stop
	# well before its far edge at x 4.2.
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 3000
	while _player.global_position.x < 2.8 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	await frames(10)
	check(_player.global_position.x > 2.6, "player walks through the doorway (x %.2f)" % _player.global_position.x)
	check(absf(_player.global_position.y) < 0.02, "floor heights match through the doorway (y %.3f)" % _player.global_position.y)


# --- Helpers ---------------------------------------------------------------

func _teleport(position: Vector3, yaw: float) -> void:
	_player.global_position = position
	_player.rotation.y = yaw
	_player.velocity = Vector3.ZERO
	await frames(3)


## No two visible surfaces may share a plane and overlap (z-fighting: the
## flickering strips at edges the player reported in the first building).
func _test_no_z_fighting() -> void:
	var problems := ZFightAudit.run(_level)
	check(problems.is_empty(), "no z-fighting: no overlapping coplanar surfaces (%d found)" % problems.size(),
		"; ".join(problems.slice(0, 4)))
