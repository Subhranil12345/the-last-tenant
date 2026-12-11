extends "res://tests/snapshot_tour.gd"
## Doors and windows not all alike (owner's playtest list, 7 Dec 2026, point
## 11; placed 10 Dec 2026): 203's door broken through, doors nailed shut and
## behind grilles, torans and nameplates, the building's broken and boarded
## windows, the street's window variants, the compound gate's loose chain,
## and a door's peephole close up. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/variants_captures.tscn
##
## Writes docs/snapshots/variants/.


func _default_out() -> String:
	return "res://docs/snapshots/variants/"


func _index_heading() -> String:
	return ("# Doors and windows, varied (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/variants_captures.tscn (owner's playtest point 11).")


func _tour() -> void:
	await _shot("door_203_broken", "203's door, broken through: the room shows through the hole",
		Vector3(12.6, 7.65, -1.35), Vector3(13.6, 7.3, 0.6), true)
	await _shot("door_102_grille_toran", "102: a grille door shut in front, padlocked; a dried toran; a nameplate",
		Vector3(7.9, 4.6, -0.15), Vector3(7.6, 4.3, -1.6), false)
	await _shot("door_105_grille", "105: behind a grille", Vector3(19.9, 4.6, -1.45), Vector3(19.6, 4.2, 0.0), false)
	await _shot("door_106_boarded", "106: nailed shut", Vector3(19.9, 4.6, -0.1), Vector3(19.5, 4.1, -1.6), false)
	await _shot("door_204_boarded", "204: nailed shut, by torch", Vector3(13.9, 7.6, -0.15), Vector3(13.5, 7.1, -1.6), true)
	# The peephole (owner, 11 Dec 2026: "a glitched hole over the peephole"): two
	# faces of the frame round it were turned inside out (build_props_kit.py
	# faces_out()); the panel must be whole round the collar.
	await _shot("door_peephole", "G-2's peephole close, by torch: the panel whole round it",
		Vector3(7.45, 1.62, -1.05), Vector3(7.45, 1.56, -1.7), true)
	await _shot("ground_doors", "The ground floor: a toran and nameplate on G-4, a grille on G-6",
		Vector3(11.0, 1.6, -0.3), Vector3(20.0, 1.1, -1.6), false)
	await _shot("street_windows", "From the yard: the boarded window (1st floor) and a broken one (2nd)",
		Vector3(2.4, 1.7, 12.8), Vector3(2.3, 5.5, 8.4), true)
	await _shot("gate_chain", "The compound gate's loose chain, on its middle rail", Vector3(4.6, 1.4, 13.0),
		Vector3(3.7, 0.9, 14.0), true)
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	gate.slam_shut(false, true)
	await get_tree().create_timer(0.35).timeout
	await _shot("gate_chain_swinging", "Slammed: the chain swings", Vector3(4.6, 1.4, 13.0), Vector3(3.7, 0.9, 14.0), true)
	await _shot("street_facades", "The street: boarded, broken, AC and shuttered windows among the plain ones",
		Vector3(-20.0, 1.7, 19.5), Vector3(0.0, 6.0, 25.2), false)
	await _shot("street_facades_east", "Further along", Vector3(30.0, 1.7, 19.5), Vector3(48.0, 6.0, 25.2), false)
