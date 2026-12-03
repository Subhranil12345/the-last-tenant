extends "res://tests/phase1_captures.gd"
## The owner's basement-to-guard sequence (levels/part1/scene6_sequence.gd):
## the note on the generator-room door, the guard in his chair, then the beat
## itself through the player's camera (the red lights, the blur). It renders,
## so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/scene6_captures.tscn -- --stage=after
##
## Writes docs/snapshots/scene6_sequence/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/scene6_sequence/%s/" % _stage


func _index_heading() -> String:
	return ("# Generator room to the guard's keys: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "The owner's sequence (3 Dec 2026). Power out, torch on unless the caption says otherwise. "
		+ "Taken by tests/scene6_captures.tscn. [The sounds are placeholders; the guard's look is PROPOSED.]")


func _tour() -> void:
	# Where the story stands by then. Not left_307 or ghost_pounced: setting
	# those plays Scene 4's beats (scene4_sequence.gd) over these shots.
	for flag in [StoryFlags.MESSAGE_READ, StoryFlags.POWER_OUT, StoryFlags.DOOR_307_BREACHED, StoryFlags.HAS_NECKLACE,
			StoryFlags.BLOOD_TRAIL_REVEALED, StoryFlags.LIFT_DEAD_SEEN, StoryFlags.WOKE_IN_103,
			StoryFlags.GENERATOR_CLUE_READ, StoryFlags.GENERATOR_DOOR_TRIED]:
		GameState.set_flag(flag)
	_player.global_position = Vector3(12.0, -3.0, -2.0)          # out of the shots
	await _wait(1.0)
	var circular := _level.get_node("Building/Flats/Flat103/Circular") as Node3D
	await _shot("a0_circular", "Before it (103): the residents' circular, lying on the bench's seat",
		circular.global_position + Vector3(0.9, 0.75, 0.55), circular.global_position, true)
	await _shot("a1_generator_door", "Basement: the generator-room door, a sticky note on it",
		Vector3(18.8, -1.45, -2.2), Vector3(21.07, -1.7, -1.9), true)
	await _shot("a2_note", "The note",
		Vector3(20.45, -1.5, -1.95), Vector3(21.07, -1.5, -1.88), true)
	GameState.set_flag(StoryFlags.KEY_NOTE_READ)
	await _wait(0.5)
	var guard := _level.get_node("Building/GuardBody/DeadGuard") as DeadGuard
	var face := guard.face_position()
	await _shot("a3_desk_from_stairs", "Back up in the lobby, from the foot of the stairs: the guard in his chair",
		Vector3(1.6, 1.62, 0.6), Vector3(6.4, 0.9, 6.0), true)
	await _shot("a4_guard", "Closer",
		Vector3(4.6, 1.62, 4.6), Vector3(6.4, 0.85, 6.1), true)
	await _shot("a5_guard_face", "His face, fallen back over the chair",
		face + Vector3(-0.45, 0.45, -0.35), face, true)
	var keys := guard.get_node("Keys") as Node3D
	await _shot("a6_keys", "The key ring on his belt",
		keys.global_position + guard.global_basis * Vector3(-0.55, 0.25, 0.35), keys.global_position, true)
	# The beat, through his eyes.
	_cam.current = false
	_player.camera.current = true
	_player.flashlight.set_on(true, false)
	_player.global_position = Vector3(5.0, 0.02, 4.6)
	_player.rotation.y = atan2(-(guard.global_position.x - 5.0), -(guard.global_position.z - 4.6))
	_player.head.rotation.x = 0.0
	await _frames(10)
	GameState.set_flag(StoryFlags.GUARD_FOUND)
	await _wait(1.8)
	_save("b1_found", "He finds him: the turn to his face")
	GameState.set_flag(StoryFlags.HAS_GENERATOR_KEY)
	await _wait(0.5)
	_save("b2_red", "The keys taken: the lamps come on red")
	await _wait(1.6)
	_save("b3_laughter", "Laughter on the stairs: he turns to it, the view swims")
	await _wait(3.5)
	_save("b4_footsteps", "The footsteps coming down")
	await _wait(5.5)
	_save("b5_stopped", "They stop at the foot of the stairs")
	_cam.current = true
	_player.camera.current = false
	await _shot("b6_lobby_red", "The lobby in the red light (no torch)",
		Vector3(7.8, 1.7, 7.4), Vector3(1.5, 1.2, -0.5), false)
	await _shot("b7_stairs_red", "The stairwell in the red light (no torch)",
		Vector3(1.5, 1.6, 1.2), Vector3(0.7, 2.4, -4.0), false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
