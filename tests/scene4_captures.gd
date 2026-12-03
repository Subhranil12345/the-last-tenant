extends "res://tests/phase1_captures.gd"
## The owner's 307-to-103 sequence (levels/part1/scene4_sequence.gd) through
## the player's own camera, frame by frame. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/scene4_captures.tscn -- --stage=after
##
## Writes docs/snapshots/scene4_sequence/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/scene4_sequence/%s/" % _stage


func _index_heading() -> String:
	return ("# 307 to 103: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "The owner's sequence (3 Dec 2026), seen through the player's camera, torch on. "
		+ "Taken by tests/scene4_captures.tscn. [Maya is a stand-in figure; the sounds are placeholders.]")


func _tour() -> void:
	_cam.current = false
	_player.camera.current = true
	_player.flashlight.set_on(true, false)
	for flag in [StoryFlags.MESSAGE_READ, StoryFlags.POWER_OUT, StoryFlags.DOOR_307_BREACHED, StoryFlags.HAS_NECKLACE]:
		GameState.set_flag(flag)
	var door := _level.get_node("Building/Doors/Door_307") as Door
	door.locked = false
	door.open()
	# Just out of 307's door, his back to it, facing up the corridor.
	_player.global_position = Vector3(25.5, 9.02, -0.5)
	_player.rotation.y = 0.0
	_player.head.rotation.x = 0.0
	await _frames(20)
	GameState.set_flag(StoryFlags.LEFT_307)
	await _wait(0.12)
	_save("s1_slam", "The door slams behind him (his back to it)")
	await _wait(0.55)
	_save("s2_turning", "He turns to it on his own, gasping")
	await _wait(0.45)
	_save("s3_facing_door", "Facing the shut door")
	await _wait(0.6)
	_save("s4_blood", "The torch stutters and the blood trail is there, from the door")
	await _wait(1.0)
	_player.rotation.y = 0.0
	_player.head.rotation.x = deg_to_rad(-25.0)
	await _frames(4)
	_save("s5_trail", "The trail, toward the lift")
	# The half-landing between the 2nd and 1st floors, coming down; the lift has been tried.
	GameState.set_flag(StoryFlags.LIFT_DEAD_SEEN)
	await _wait(1.0)
	_player.global_position = Vector3(1.6, 4.62, -4.34)          # where the trigger catches him
	_player.rotation.y = PI / 2.0                       # facing west, toward the flight down
	_player.head.rotation.x = 0.0
	await _frames(10)
	GameState.set_flag(StoryFlags.GHOST_POUNCED)
	await _wait(0.5)
	_save("s6_ghost_appears", "On the half-landing: she comes up the flight at him")
	await _wait(0.35)
	_save("s7_ghost_close", "Almost at his face")
	await _wait(0.5)
	_save("s8_black", "Black")
	await _wait(4.6)
	_save("s9_coming_to", "Coming to on the floor of 103")
	await _wait(2.4)
	_save("s10_getting_up", "Getting up")
	await _wait(3.0)
	_save("s11_in_103", "In 103's front room: the bench by the door, with the circular on it")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
