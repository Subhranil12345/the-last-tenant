extends "res://tests/snapshot_tour.gd"
## What each corridor's end window shows (owner's playtest list, point 6: "the
## void or the unfinished map can be seen through the window at the end of
## the corridor in every floor"): from each floor's corridor end, looking out
## east, by daylight-free torch and lamp as the game lights it. It renders, so
## it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/window_view_captures.tscn -- --out=<folder>
##
## Default folder: docs/snapshots/window_views/.


func _default_out() -> String:
	return "res://docs/snapshots/window_views/"


func _index_heading() -> String:
	return ("# The corridor-end windows (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/window_view_captures.tscn.")


func _tour() -> void:
	for n in range(0, 5):
		var y := n * 3.0
		await _shot("floor%d_end_window" % n, "Floor %d: the corridor's end window, looking out" % n,
			Vector3(25.6, y + 1.6, -0.8), Vector3(40.0, y + 1.0, -0.8), false)
		await _shot("floor%d_end_window_left" % n, "Floor %d: looking out to the left (north-east)" % n,
			Vector3(26.3, y + 1.6, -0.3), Vector3(40.0, y + 0.6, -8.0), false)
	await _shot("outside_east", "From above the yard, the building's east side and what lies beyond",
		Vector3(20.0, 16.0, 14.0), Vector3(36.0, 2.0, -4.0), false)
