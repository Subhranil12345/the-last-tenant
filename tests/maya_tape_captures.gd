extends "res://tests/snapshot_tour.gd"
## Maya's last recording as he plays it back (Scene 10; owner, 6 Dec 2026: she
## is alive on her tape, not her ghost): early on, talking; at the knock,
## looking past the lens; her last words. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/maya_tape_captures.tscn
##
## Writes docs/snapshots/maya_tape/.


func _default_out() -> String:
	return "res://docs/snapshots/maya_tape/"


func _index_heading() -> String:
	return ("# Scene 10: Maya's last recording (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/maya_tape_captures.tscn: the camcorder's playback of her clip.")


func _tour() -> void:
	var beat := _level.get_node("Generator") as GeneratorAndDouble
	var cam := _player.camcorder
	cam.available = true
	_player.camera.current = true
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	_player.global_position = Vector3(11.5, -3.0, -5.0)       # by her camcorder's shelf
	await _frames(20)
	beat.maya_clip = beat._maya_clip()
	cam.add_clip(beat.maya_clip)
	cam.open_playback(beat.maya_clip)
	var knock := beat._maya_knock_at
	var last: Vector2 = beat._maya_speech.back()
	for shot: Array in [[4.0, "talking", "Early on: alive, talking to her camera"],
			[knock + 1.0, "knock", "The knock: she looks past the lens to her door"],
			[last.x + 0.4, "last_words", "Back to the lens: \"Don't let it—\""]]:
		while cam.playback.t < float(shot[0]):
			await _frames(1)
		_save(String(shot[1]), String(shot[2]))
	cam.playback.close()
