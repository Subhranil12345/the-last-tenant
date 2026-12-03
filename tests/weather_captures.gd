extends "res://tests/phase1_captures.gd"
## Fixed viewpoints for the night's weather and light (owner, 3 Dec 2026: "the
## weather outside should be foggy and the lighting should be cool slightly
## bluish under the moonlight ... to make the ambience scary"). Same routine as
## Phase 1: the same cameras before and after. It renders, so it needs a window
## (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/weather_captures.tscn -- --stage=before
##
## Writes docs/snapshots/night_weather/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/night_weather/%s/" % _stage


func _index_heading() -> String:
	return ("# Night weather and light: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Fixed viewpoints taken by tests/weather_captures.tscn (Godot 4.7, 1600 x 900). The same file "
		+ "name in another stage's folder is the same camera. Building lamps on unless the caption says "
		+ "\"power out\".")


func _tour() -> void:
	await _shot("o_back_road", "Outside. Scene 0 start: the back road, where the stroll begins",
		Vector3(-5.0, 1.5, 61.2), Vector3(-30.0, 2.0, 61.0), false)
	await _shot("o_main_road_long", "Outside. Down the main road past Shanti Niwas (street lamps in a row)",
		Vector3(-35.0, 1.7, 18.6), Vector3(40.0, 2.2, 18.0), false)
	await _shot("o_main_road_building", "Outside. Shanti Niwas from the main road",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	await _shot("o_moon", "Outside. Up the east lane toward the moon, over Maya's building",
		Vector3(11.0, 1.6, 44.0), Vector3(11.0, 31.6, -8.0), false)
	await _shot("o_trees", "Outside. The west yard tree and the street lamp by it",
		Vector3(-9.5, 1.7, 21.0), Vector3(-3.6, 3.6, 12.0), false)
	await _shot("o_yard_gate", "Outside. The compound gate and the yard from the pavement",
		Vector3(5.0, 1.65, 21.5), Vector3(4.0, 3.2, 8.4), false)
	await _shot("o_yard_along", "Outside. Along the yard, the building on the left",
		Vector3(5.2, 1.65, 10.8), Vector3(22.0, 2.0, 9.6), false)
	await _shot("i_lobby_out", "Inside. From the lobby out through the entrance to the yard",
		Vector3(4.0, 1.6, 2.5), Vector3(4.0, 1.4, 14.0), false)
	await _shot("i_corridor_1st", "Inside. 1st-floor corridor (lamps on)",
		Vector3(1.8, 4.6, -0.8), Vector3(27.0, 4.2, -0.8), false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _frames(30)
	await _shot("p_corridor_3rd", "Inside, power out (torch). 3rd-floor corridor",
		Vector3(1.8, 10.6, -0.8), Vector3(27.0, 10.2, -0.8), true)
	await _shot("p_flat_303_window", "Inside, power out (torch). Flat 303, toward its street windows (moonlight through them)",
		Vector3(12.5, 10.6, 2.0), Vector3(12.0, 10.2, 8.2), true)
	await _shot("p_yard_after", "Outside, power out (torch). The yard on the way back to the gate (Scene 7)",
		Vector3(5.2, 1.65, 10.8), Vector3(3.5, 1.1, 14.1), true)
