extends Node
## Verifies the Blender architecture kit inside a real assembled space:
## collision audit, materials, and the player physically meeting each surface
## exactly where it is drawn.
##
##   Godot_console.exe --headless --path . res://tests/kit_architecture_test.tscn

const LEVEL := preload("res://levels/kit_test/architecture_kit_test.tscn")
const CAPSULE_RADIUS := 0.3
const TOLERANCE := 0.02  # metres; capsule contact + physics margin

var _failures: int = 0
var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await _frames(5)

	_test_collision_audit()
	_test_library_materials()
	_test_ceiling_height()
	await _test_walk_into("end wall (window)", Vector3(1, 0.02, -2), 0.0, func() -> float: return _player.global_position.z, -6.0 + CAPSULE_RADIUS)
	await _test_walk_into("left wall", Vector3(1, 0.02, -2), PI / 2.0, func() -> float: return _player.global_position.x, 0.0 + CAPSULE_RADIUS)
	await _test_doorway()

	print("\n%s - %d failure(s)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(_failures)


func _test_collision_audit() -> void:
	var problems := CollisionAudit.run(_level)
	for problem in problems:
		print("        ", problem)
	_check(problems.is_empty(), "collision audit: kit collision matches visuals (%d problem(s))" % problems.size())


func _test_library_materials() -> void:
	var missing := 0
	for node in _level.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat == null or not mat.resource_path.begins_with("res://assets/materials/kit/"):
				missing += 1
	_check(missing == 0, "every kit surface uses a library material (%d without)" % missing)


func _test_ceiling_height() -> void:
	var space := _level.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1, 1, -2), Vector3(1, 5, -2)))
	var height: float = hit.position.y if hit else -1.0
	_check(absf(height - 2.8) < 0.005, "ceiling collision at 2.8 m clear height (hit %.3f)" % height)


## Walks the player into a surface and checks they stop exactly at it.
func _test_walk_into(label: String, start: Vector3, yaw: float, coordinate: Callable, expected: float) -> void:
	await _teleport(start, yaw)
	Input.action_press(&"move_forward")
	await _seconds(4.0)
	Input.action_release(&"move_forward")
	await _frames(3)
	var actual: float = coordinate.call()
	_check(absf(actual - expected) < TOLERANCE and _player.is_on_floor(),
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
	await _frames(10)
	_check(_player.global_position.x > 2.6, "player walks through the doorway (x %.2f)" % _player.global_position.x)
	_check(absf(_player.global_position.y) < 0.02, "floor heights match through the doorway (y %.3f)" % _player.global_position.y)


# --- Helpers ---------------------------------------------------------------

func _teleport(position: Vector3, yaw: float) -> void:
	_player.global_position = position
	_player.rotation.y = yaw
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
