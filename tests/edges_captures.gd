extends "res://tests/phase1_captures.gd"
## Building edges and the ground at the street doors (owner, 4 Dec 2026: "the
## building edges are too sharp ... they look slightly blocky" and "below the
## doors of the building and the shutters there are gaps that show the void").
## Fixed cameras: the foot of a shutter and of a door (the owner's screenshot),
## block corners at the lane mouths, the rooflines, and two of the outdoor
## views (tests/outdoor_captures.gd). It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/edges_captures.tscn -- --stage=before
##
## Writes docs/snapshots/edges/<stage>/ (git-ignored).


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/edges/%s/" % _stage


func _index_heading() -> String:
	return ("# Building edges and door thresholds: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Owner, 4 Dec 2026. Taken by tests/edges_captures.tscn (1600 x 900). The torch is on only where the caption says.")


func _tour() -> void:
	await _wait(1.5)
	await _shot("shop_base", "Looking down at the foot of a shop shutter on the back road (the owner's screenshot)",
		Vector3(-2.0, 1.6, 59.5), Vector3(-2.0, 0.0, 58.1), true)
	await _shot("door_base", "Looking down at the foot of a street door on the back road",
		Vector3(-12.5, 1.6, 59.5), Vector3(-12.5, 0.0, 58.1), true)
	await _shot("shops_along", "Shops along the back road at eye height",
		Vector3(-0.5, 1.6, 61.8), Vector3(-12.0, 0.6, 58.2), false)
	await _shot("corner_east_lane", "Block corner at the mouth of the east lane",
		Vector3(11.5, 1.6, 62.0), Vector3(8.0, 4.0, 58.2), false)
	await _shot("corner_west_lane", "Block corners at the mouth of the west lane",
		Vector3(-21.0, 1.6, 62.5), Vector3(-21.0, 4.5, 52.0), false)
	await _shot("roofline_up", "Up the facades at the rooflines on the back road",
		Vector3(0.0, 1.6, 61.5), Vector3(-6.0, 12.0, 58.2), false)
	await _shot("back_road", "Scene 0 start: the back road, where the stroll begins (west)",
		Vector3(-5.0, 1.5, 61.2), Vector3(-30.0, 2.0, 61.0), false)
	await _shot("back_road_east", "The back road the other way (east), toward the east lane",
		Vector3(-5.0, 1.5, 61.2), Vector3(30.0, 2.0, 61.0), false)
	await _shot("main_road_building", "Shanti Niwas from the main road",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	await _shot("yard_along", "Along the yard, the building on the left",
		Vector3(5.2, 1.65, 10.8), Vector3(22.0, 2.0, 9.6), false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
