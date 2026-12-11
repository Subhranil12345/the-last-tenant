extends "res://tests/snapshot_tour.gd"
## The confined pass (owner, 11 Dec 2026: "narrower paths or rooms confined
## within the same to creat a more claustrophobic vibe"): the corridors lined
## to 1.2 m with a recess round each door, the pinch points where junk stands
## in a niche, and the plywood screen in each flat the player can enter. It
## renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/confined_captures.tscn
##
## Writes docs/snapshots/confined/.


func _default_out() -> String:
	return "res://docs/snapshots/confined/"


func _index_heading() -> String:
	return ("# Narrower corridors, pinch points, screens in the flats (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/confined_captures.tscn (owner, 11 Dec 2026).")


func _tour() -> void:
	await _shot("ground_corridor", "Ground floor, lit: lined to 1.2 m, a recess at each door, two pinch points",
		Vector3(9.2, 1.6, -0.8), Vector3(27.0, 1.2, -0.8), false)
	await _shot("ground_pinch", "Ground floor: the cartons in their niche, the way past them under a metre",
		Vector3(8.8, 1.55, -0.75), Vector3(11.0, 0.6, -1.2), false)
	await _shot("corridor_1st_torch", "1st floor by torch: stool, gas cylinder, carton, each in a niche",
		Vector3(4.6, 4.6, -0.8), Vector3(27.0, 4.2, -0.8), true)
	await _shot("corridor_2nd_torch", "2nd floor by torch", Vector3(4.6, 7.6, -0.8), Vector3(27.0, 7.2, -0.8), true)
	await _shot("corridor_3rd_torch", "3rd floor by torch: lined as far as 305, 307's end left as it was",
		Vector3(4.6, 10.6, -0.8), Vector3(27.0, 10.2, -0.8), true)
	await _shot("flat103_screen", "103: the screen across the front room; the rocking chair is behind it",
		Vector3(13.4, 4.6, 1.2), Vector3(13.9, 3.9, 6.0), true)
	await _shot("flat103_behind", "103: round its post, the rocking chair at the window",
		Vector3(13.1, 4.6, 5.6), Vector3(14.3, 3.6, 7.6), true)
	await _shot("flat203_screen", "203: the screen short of the street window", Vector3(13.4, 7.6, 1.2),
		Vector3(14.0, 6.9, 7.0), true)
	await _shot("flat303_screen", "303: half the ring behind the screen from the door",
		Vector3(13.5, 10.6, 0.8), Vector3(11.6, 9.6, 5.8), true)
	await _shot("flat305_screen", "305: the bedroom split by a screen between its blocked windows",
		Vector3(16.9, 10.6, 4.9), Vector3(18.4, 9.8, 7.6), true)
