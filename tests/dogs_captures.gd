extends "res://tests/phase1_captures.gd"
## The street dogs in the night scene (owner, 3 Dec 2026). It renders, so it
## needs a window (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/dogs_captures.tscn -- --stage=after
##
## Writes docs/snapshots/street_dogs/<stage>/. The dogs move, so each shot frames
## a dog where it is at that moment, from a few metres off at eye height.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/street_dogs/%s/" % _stage


func _index_heading() -> String:
	return ("# Street dogs: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/dogs_captures.tscn (Godot 4.7, 1600 x 900). The dogs move, so the cameras follow them.")


func _tour() -> void:
	var a := _level.get_node("Street/Dogs/DogMainA") as Node3D
	var b := _level.get_node("Street/Dogs/DogMainB") as Node3D
	var lone := _level.get_node("Street/Dogs/DogBack") as Node3D
	await get_tree().create_timer(3.0).timeout
	await _dog_shot(a, "d_main_pair", "The pair on the main road, in front of Shanti Niwas", 4.5, 1.6)
	await _dog_shot(b, "d_main_close", "One of the pair, close", 2.4, 1.2)
	await _dog_shot(lone, "d_back_road", "The dog on the back road, behind where the stroll starts", 3.5, 1.5)
	await get_tree().create_timer(8.0).timeout
	await _dog_shot(a, "d_main_pair_later", "The pair a few seconds later", 5.0, 1.6)
	await _dog_shot(lone, "d_back_road_later", "The back-road dog a few seconds later", 3.0, 1.4)
	await _dog_shot(lone, "d_close_torch", "Close, by torchlight: the coat", 1.3, 1.0, true)


func _dog_shot(dog: Node3D, file: String, caption: String, distance: float, height: float, torch := false) -> void:
	var side := dog.global_basis.x.normalized()
	var at := dog.global_position + Vector3.UP * 0.45
	var from := at + side * distance + Vector3.UP * (height - 0.45)
	if not _clear(at, from):
		from = at - side * distance + Vector3.UP * (height - 0.45)
	await _shot(file, caption, from, at, torch)
