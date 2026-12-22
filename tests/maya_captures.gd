extends "res://tests/phase1_captures.gd"
## Maya's ghost (props/ghost/maya_ghost.tscn) in the building, by torch: as
## the player would see her standing, coming, and at his face. It renders, so
## it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/maya_captures.tscn -- --stage=after
##
## Writes docs/snapshots/maya/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/maya/%s/" % _stage


func _index_heading() -> String:
	return ("# Maya's ghost: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "In the 3rd-floor corridor, power out, by torch. Taken by tests/maya_captures.tscn.")


func _tour() -> void:
	GameState.set_flag(StoryFlags.POWER_OUT)
	_player.global_position = Vector3(25.0, 9.0, -0.8)
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	var at := Vector3(12.0, 9.0, -0.8)
	ghost.appear(at, at + Vector3.RIGHT)
	await _wait(1.0)
	await _shot("m1_standing", "Standing in the corridor, 2.6 m off", at + Vector3(2.6, 1.55, 0.25), at + Vector3(0, 1.2, 0), true)
	await _shot("m2_standing_close", "Closer: her face", at + Vector3(0.9, 1.5, 0.1), at + Vector3(-0.1, 1.45, 0), true)
	await _shot("m3_side", "From the side", at + Vector3(0.3, 1.4, 0.58), at + Vector3(0, 1.35, 0), true)
	var anim := ghost.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	anim.play(&"Pounce")
	anim.seek(0.5, true)
	anim.pause()
	await _shot("m4_coming", "Coming at you, 1.8 m off (the pounce at 0.5 s)", at + Vector3(1.8, 1.55, 0.0), at + Vector3(0, 1.35, 0), true)
	await _shot("m5_at_face", "At his face, 0.5 m", at + Vector3(0.5 + 0.33, 1.45, 0.0), at + Vector3(0.33, 1.43, 0), true)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
