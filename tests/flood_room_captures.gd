extends "res://tests/snapshot_tour.gd"
## The flooded generator room (owner, 6 Dec 2026: "submerged in water and
## larger with fog ... footsteps here and there"; the long flooded hall he
## chose). Dark as he finds it, by his eye and through the camcorder's night
## vision; by a torch, to see what is built; with the generator running and
## its lamps on; a ring on the water; and the outside from the corridor's
## east windows (the room runs on under the ground past the building). It
## renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/flood_room_captures.tscn
##
## Writes docs/snapshots/flood_room/.


func _default_out() -> String:
	return "res://docs/snapshots/flood_room/"


func _index_heading() -> String:
	return ("# The flooded generator room (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/flood_room_captures.tscn: through the player's own camera where it says so, otherwise a free camera.")


func _tour() -> void:
	var room := _level.get_node("Building/FloodRoom") as FloodRoom
	var cam := _player.camcorder
	# What his eye sees (not his body, which is for the TV feed, nor lens or
	# tape), without his own hands: he stands near this camera.
	_cam.cull_mask = _player.camera.cull_mask & ~CameraLayers.bit(CameraLayers.EYE_ONLY)
	cam.available = true
	_player.set_physics_process(false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	# As he finds it: the power is out.
	_player.camera.current = true
	await _stand(Vector3(22.0, -3.0, -2.0), Vector3(40.0, -2.6, -2.0))
	await _take("landing_eye", "Through the door, on the landing: what his eye sees with the power out")
	cam.toggle_night_view()                                         # F
	await _seconds(0.4)
	await _take("landing_night_vision", "F: night vision from the landing, five steps down into the water")
	await _stand(Vector3(24.6, -4.0, -2.0), Vector3(40.0, -2.8, -2.0))
	await _seconds(0.4)
	await _take("stairs_foot_night_vision", "Night vision at the foot of the steps, in the water: columns, the fog")
	await _stand(Vector3(31.0, -4.0, -2.0), Vector3(38.0, -3.4, 2.0))
	room.ripple(Vector3(34.2, room.global_position.y, -0.4), 1.0)
	await _seconds(0.6)
	await _take("wading_night_vision", "Night vision half-way, a ring spreading where a step landed and nobody is")
	cam.toggle_night_view()
	await _seconds(0.4)

	# By a torch, to see what is built (the player stands by the camera: the
	# room's own fog is in, the night's out).
	_player.global_position = Vector3(24.6, -4.0, -2.0)
	await _shot("torch_from_steps", "By a torch from the foot of the steps: the long hall, its columns, the far end in the fog",
		Vector3(24.3, -2.3, -2.0), Vector3(44.0, -3.2, -2.0), true)
	await _shot("torch_back_to_stairs", "Looking back by the torch: the steps between their walls, the door at the top",
		Vector3(28.0, -2.3, -0.4), Vector3(22.0, -2.6, -2.0), true)
	_player.global_position = Vector3(31.0, -4.0, 2.0)
	await _shot("torch_overhead", "Overhead: the pipes on the north wall, the cable tray on its rods, the battens",
		Vector3(29.0, -2.2, 2.6), Vector3(36.0, -0.6, -6.0), true)
	room.ripple(Vector3(31.0, room.global_position.y, -0.6), 1.0)
	await _seconds(0.5)
	await _shot("torch_ripple", "A ring on the water by the torch", Vector3(29.5, -2.5, 1.2), Vector3(31.0, -3.7, -0.6), true)

	# The generator running: its lamp and the room's tubes are on.
	var generator := _level.get_node("Building/Investigation/Generator") as GeneratorSet
	generator.fuel_open = true
	generator.get_node("Switch").interact(_player)                 # it starts: its lamp, the tubes
	await _seconds(6.0)
	_player.global_position = Vector3(24.6, -4.0, -2.0)
	await _shot("lit_from_steps", "The generator running: its work lamp, one tube steady and one stuttering, the fog lit",
		Vector3(22.4, -1.4, -2.0), Vector3(44.0, -3.0, -2.0), false)
	_player.global_position = Vector3(37.0, -4.0, -2.0)
	await _shot("lit_generator", "The generator on its plinth at the far end, a step up out of the water",
		Vector3(37.0, -2.3, -0.4), Vector3(42.8, -3.2, -2.0), false)
	_player.global_position = Vector3(42.0, -3.6, -0.5)
	await _shot("lit_back_from_plinth", "From the plinth, back the way he came",
		Vector3(42.0, -2.0, -0.5), Vector3(22.6, -2.6, -2.0), false)

	# Outside: the corridor's east windows look out over where the room runs on.
	_player.global_position = Vector3(-30.0, ROAD_Y + 0.05, 61.2)
	await _seconds(0.5)
	await _shot("east_window_ground", "Out of the ground floor's east window: over the ground the room runs on under",
		Vector3(26.5, 1.6, -0.8), Vector3(36.0, -0.5, -0.8), false)
	await _shot("east_window_3rd", "Out of the 3rd floor's east window, looking down",
		Vector3(26.5, 10.6, -0.8), Vector3(36.0, 0.0, -1.2), false)


func _stand(feet: Vector3, look: Vector3) -> void:
	_player.global_position = feet
	var eye := feet + Vector3.UP * _player.head.position.y
	var flat := Vector3(look.x - eye.x, 0.0, look.z - eye.z)
	_player.rotation.y = atan2(-flat.x, -flat.z)
	_player.head.rotation.x = atan2(look.y - eye.y, flat.length())
	_player.camera.current = true
	await _frames(20)


func _take(file: String, caption: String) -> void:
	await _frames(12)
	_save(file, caption)
