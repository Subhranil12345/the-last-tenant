extends "res://tests/snapshot_tour.gd"
## Fixed viewpoints for Phase 1 (visual improvements, docs/
## phase1_checklist_and_asset_audit.md): every place a Phase 1 step changes,
## shot from exactly the same camera before and after the step, so the two
## sets compare frame for frame. Not part of the test runner; it renders, so
## it needs a window (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/phase1_captures.tscn -- --stage=before
##
## Writes docs/snapshots/phase1/<stage>/ (default stage: "before"). Shots are
## numbered in a fixed order, so NN_x.png in one stage is the same view as
## NN_x.png in any other. The building shots are taken with the building's
## power on (its own lamps, as in snapshot_tour); the last "as played" shots
## cut the power, as the stairs do in the story, and light only by torch.

var _stage := "before"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/phase1/%s/" % _stage


func _index_heading() -> String:
	return ("# Phase 1 captures: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Fixed viewpoints taken by tests/phase1_captures.tscn (Godot 4.7, 1600 x 900). The same file name "
		+ "in another stage's folder is the same camera. Building lamps on (as built) unless the caption "
		+ "says \"power out\".")


## JPEG (quality 0.9), not PNG: one set is about 8 MB instead of 40 MB, and a
## set is kept for every step (Git LFS quota).
func _save(file: String, caption: String) -> void:
	_count += 1
	var name := "%02d_%s.jpg" % [_count, file]
	get_viewport().get_texture().get_image().save_jpg(_out + name, 0.9)
	_index.append("| %s | %s |" % [name, caption])


func _tour() -> void:
	# --- Steps 1-2: door frames, door paint --------------------------------------
	await _shot("s1_corridor_G", "Steps 1-2. Ground-floor corridor: varnished doors G-2 to G-8 (lamps on)",
		Vector3(9.6, 1.6, -0.8), Vector3(27.0, 1.2, -0.8), false)
	await _shot("s1_door_101", "Steps 1-2. Door 101 (1st floor, varnished), corridor face",
		Vector3(7.5, 4.55, -1.45), Vector3(7.5, 4.15, 0.0), true)
	await _shot("s1_corridor_2nd", "Steps 1-2. 2nd-floor corridor: the peeling-paint doors",
		Vector3(1.8, 7.6, -0.8), Vector3(27.0, 7.2, -0.8), true)
	await _shot("s1_door_304", "Steps 1-2. Door 304 (3rd floor, peeling, padlocked): the padlock keeper is where a frame goes",
		Vector3(13.5, 10.55, -0.15), Vector3(13.5, 10.15, -1.6), true)
	await _shot("s1_door_305", "Steps 1-2. Door 305 (3rd floor, peeling; locked until 307's beat)",
		Vector3(19.5, 10.55, -1.45), Vector3(19.5, 10.15, 0.0), true)
	await _shot("s1_flat103_door_inside", "Step 1. Inside 103, looking back at its door: the frame's inner face",
		Vector3(13.5, 4.6, 3.2), Vector3(13.5, 4.1, 0.1), true)
	await _shot("s1_door_generator", "Steps 1-2 and 6. Basement: the generator-room door (still a wooden flat door; the script says metal)",
		Vector3(17.5, -1.4, -2.0), Vector3(21.0, -2.0, -2.0), true)
	# --- Step 3: electrical fittings and conduit ----------------------------------
	await _shot("s3_lobby_north", "Step 3. Lobby toward the lift and stairs: walls and ceiling for switchboards, conduit, meter board",
		Vector3(7.5, 1.6, 7.0), Vector3(1.0, 1.9, 0.0), false)
	await _shot("s3_landing_1st", "Step 3. 1st-floor stair landing and lift gate: landing lamp and its wall",
		Vector3(2.7, 4.6, -0.3), Vector3(0.3, 4.9, -1.3), true)
	await _shot("s3_corridor_1st", "Step 3. 1st-floor corridor ceiling: the four dome lamps the conduit must reach",
		Vector3(1.8, 4.6, -0.8), Vector3(27.0, 4.8, -0.8), false)
	# --- Step 4: handrails ------------------------------------------------------
	await _shot("s4_flight_G_up", "Step 4. Ground floor, first flight up",
		Vector3(0.7, 1.65, -0.5), Vector3(0.7, 2.7, -4.3), true)
	await _shot("s4_mid_landing_1st", "Step 4. Mid landing between 1st and 2nd: the second flight up",
		Vector3(2.3, 6.2, -5.0), Vector3(2.3, 6.7, -1.5), true)
	await _shot("s4_flight_B_up", "Step 4. Basement, first flight up",
		Vector3(0.7, -1.35, -0.5), Vector3(0.7, -0.3, -4.3), true)
	# --- Step 5: lobby ----------------------------------------------------------
	await _shot("s5_lobby_desk", "Step 5. The watchman's desk and chair",
		Vector3(3.6, 1.55, 4.2), Vector3(6.3, 0.55, 6.8), false)
	await _shot("s5_lobby_west_wall", "Step 5. Lobby west wall by the lift: where the noticeboard would go",
		Vector3(6.5, 1.6, 3.5), Vector3(0.0, 1.5, 1.5), false)
	await _shot("s5_lobby_walk_in", "Step 5. What he sees walking in from the entrance",
		Vector3(4.0, 1.65, 7.8), Vector3(4.0, 1.4, 0.0), false)
	# --- Step 6: basement -------------------------------------------------------
	await _shot("s6_basement_hall", "Step 6. Basement hall from the stairs toward the generator room",
		Vector3(4.0, -1.4, -0.8), Vector3(21.0, -2.0, -1.0), true)
	await _shot("s6_basement_back", "Step 6. Basement hall from the generator-room end back to the stairs",
		Vector3(19.5, -1.4, -4.5), Vector3(3.5, -2.2, -0.8), true)
	await _shot("s6_basement_north_wall", "Step 6. Basement north wall: room for the landmarks and the maintenance corner",
		Vector3(8.0, -1.4, 1.4), Vector3(14.0, -2.4, -6.0), true)
	# --- Step 7: compound gate --------------------------------------------------
	await _shot("s7_gate_street", "Step 7. The compound gate from the pavement (it stands ajar, as he finds it)",
		Vector3(3.5, 1.65, 18.0), Vector3(3.5, 1.1, 14.1), false)
	await _shot("s7_gate_yard", "Step 7. The compound gate from the yard (the Scene 7 view)",
		Vector3(5.2, 1.65, 10.8), Vector3(3.5, 1.1, 14.1), false)
	# --- Step 8: name board -----------------------------------------------------
	await _shot("s8_nameboard", "Step 8. The Shanti Niwas name board on the compound wall",
		Vector3(6.0, 1.65, 19.5), Vector3(6.0, 1.4, 14.2), false)
	await _shot("s8_frontage", "Step 8. The frontage from the main road",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	# --- Step 1: 307's door, forced (the breach) ------------------------------------
	var door_307 := _level.get_node("Building/Doors/Door_307") as Door
	door_307.locked = false
	door_307.open()
	await _frames(40)
	await _shot("s1_door_307", "Step 1. Flat 307's door, forced open (the frame question in the checklist)",
		Vector3(25.5, 10.6, -1.35), Vector3(25.5, 10.0, 2.5), true)
	# --- As played: the power is out ----------------------------------------------
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _frames(30)
	await _shot("p_corridor_3rd", "As played (power out, torch). 3rd-floor corridor",
		Vector3(1.8, 10.6, -0.8), Vector3(27.0, 10.2, -0.8), true)
	await _shot("p_stairs", "As played (power out, torch). 1st floor, first flight up",
		Vector3(0.7, 4.65, -0.5), Vector3(0.7, 5.7, -4.3), true)
	await _shot("p_basement", "As played (power out, torch). Basement hall",
		Vector3(4.0, -1.4, -0.8), Vector3(21.0, -2.0, -1.0), true)
	await _shot("p_lobby", "As played (power out, torch). Lobby on the way back to the desk (Scene 7)",
		Vector3(4.0, 1.65, 3.0), Vector3(6.3, 0.8, 7.2), true)
	await _shot("p_gate_yard", "As played (power out, torch). The gate from the yard (Scene 7)",
		Vector3(5.2, 1.65, 10.8), Vector3(3.5, 1.1, 14.1), true)
