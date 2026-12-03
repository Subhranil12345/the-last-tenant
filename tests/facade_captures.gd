extends "res://tests/phase1_captures.gd"
## Fixed viewpoints of Shanti Niwas's street-side windows, seen from the yard
## and the road (owner, 3 Dec 2026: from outside, the ground-floor windows of
## G-3, G-5 and the rest showed an empty shell behind the glass). Same routine
## as Phase 1: the same cameras before and after. It renders, so it needs a
## window (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/facade_captures.tscn -- --stage=before
##
## Writes docs/snapshots/facade_windows/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/facade_windows/%s/" % _stage


func _index_heading() -> String:
	return ("# Street-side windows: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Fixed viewpoints taken by tests/facade_captures.tscn (Godot 4.7, 1600 x 900). The same file "
		+ "name in another stage's folder is the same camera. Building lamps on unless the caption says "
		+ "\"power out\".")


func _tour() -> void:
	await _shot("f_g3_front", "Yard. Flat G-3's west window, square on, from 3 m",
		Vector3(10.5, 1.65, 11.4), Vector3(10.5, 1.5, 8.3), false)
	await _shot("f_g3_close", "Yard. Flat G-3's west window from 1 m, looking in",
		Vector3(10.7, 1.6, 9.4), Vector3(10.2, 1.3, 7.0), false)
	await _shot("f_ground_along", "Yard. Along the ground floor's windows from the entrance (G-3, G-5, G-7)",
		Vector3(5.6, 1.65, 9.6), Vector3(20.0, 1.4, 8.4), false)
	await _shot("f_ground_along_west", "Yard. Along the ground floor's windows from the east end, looking back",
		Vector3(26.0, 1.65, 9.8), Vector3(10.0, 1.5, 8.4), false)
	await _shot("f_upper_from_yard", "Yard. The 1st and 2nd floors' windows, looking up",
		Vector3(16.0, 1.65, 12.5), Vector3(17.0, 5.5, 8.4), false)
	await _shot("f_frontage", "Main road. The frontage (windows on every floor)",
		Vector3(10.0, 1.7, 22.5), Vector3(14.0, 5.0, 8.4), false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _frames(30)
	await _shot("p_g3_front", "Power out (torch). Flat G-3's west window, square on, from 3 m",
		Vector3(10.5, 1.65, 11.4), Vector3(10.5, 1.5, 8.3), true)
	await _shot("p_ground_along", "Power out (torch). Along the ground floor's windows (Scene 7, back to the gate)",
		Vector3(5.6, 1.65, 9.6), Vector3(20.0, 1.4, 8.4), true)
