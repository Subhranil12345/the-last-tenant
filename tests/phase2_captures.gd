extends "res://tests/phase1_captures.gd"
## The owner's Phase 2 environment changes (4 Dec 2026): the battery emergency
## lamps (mains on, the power cut, the red), the chain and padlock on the
## compound gate, 307's curtains lit through. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/phase2_captures.tscn -- --stage=after
##
## Writes docs/snapshots/phase2/<stage>/ (git-ignored).


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/phase2/%s/" % _stage


func _index_heading() -> String:
	return ("# Phase 2, the building's emergency lamps, the gate's chain, 307's window: %s (%s)\n\n"
		% [_stage, Time.get_date_string_from_system()]
		+ "Owner's plan, 4 Dec 2026. Taken by tests/phase2_captures.tscn. The torch is on only where the caption says.")


func _tour() -> void:
	await _wait(1.0)
	await _shot("a0_307_arrival", "Arrival, the mains on: 307's bedroom lamp shows through its drawn curtains (from the street)",
		Vector3(24.0, 1.6, 22.0), Vector3(24.0, 10.4, 8.4), false)
	await _shot("a1_lobby_lamp_mains", "The mains on: the lobby's emergency lamp, dark (on charge)",
		Vector3(6.8, 1.7, 4.8), Vector3(9.0, 2.5, 6.2), false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _wait(0.5)
	await _shot("a2_lobby_cut", "The power cut: the lobby by its emergency lamp's weak light alone",
		Vector3(3.6, 1.65, 7.6), Vector3(7.5, 1.2, 5.0), false)
	await _shot("a3_stair_head_cut", "The power cut: the emergency lamp by the stairs down",
		Vector3(6.5, 1.65, 0.0), Vector3(4.2, 2.3, -1.6), false)
	await _shot("a4_corridor_end_cut", "The power cut: the far end of the ground floor's corridor; its emergency lamp's battery is flat (torch)",
		Vector3(21.0, 1.65, -0.8), Vector3(27.0, 2.3, -0.8), true)
	await _shot("a5_basement_hall_cut", "The power cut: the basement hall by its emergency lamp alone",
		Vector3(5.0, -1.4, -0.5), Vector3(14.0, -2.0, -4.5), false)
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	gate.slam_shut(true, false)
	GameState.set_flag(StoryFlags.GATE_LOCKED)
	await _wait(1.0)
	await _shot("a6_chain", "The gate slammed: the chain round its lever, padlocked to the wall (torch)",
		Vector3(3.75, 1.3, 13.35), Vector3(4.0, 0.95, 14.0), true)
	await _shot("a7_chain_back", "The chain from further back (torch)",
		Vector3(2.9, 1.6, 12.2), Vector3(3.9, 1.0, 14.0), true)
	await _shot("a8_307_from_yard", "After the gate: 307's window alone is lit again, through its curtains (from the yard)",
		Vector3(23.5, 1.6, 13.4), Vector3(24.0, 10.4, 8.4), false)
	await _shot("a9_307_inside", "307's bedroom, inside: the curtains drawn, its lamp lit",
		Vector3(23.8, 10.6, 4.7), Vector3(24.0, 10.3, 8.2), false)
	GameState.set_flag(StoryFlags.LIGHTS_RED)
	await _wait(1.0)
	await _shot("b1_lobby_red", "The red: the lobby (only the emergency lamps; no torch)",
		Vector3(3.6, 1.65, 7.6), Vector3(7.5, 1.2, 5.0), false)
	await _shot("b2_corridor_red", "The red: the ground floor's corridor toward its far end, where she comes from",
		Vector3(5.0, 1.65, -0.8), Vector3(27.0, 1.9, -0.8), false)
	await _shot("b3_corridor_end_red", "The red: the flat emergency lamp at the far end, burning red",
		Vector3(24.0, 1.7, -0.5), Vector3(27.0, 2.45, -0.8), false)
	await _shot("b4_basement_hall_red", "The red: the basement hall, the almirahs",
		Vector3(5.0, -1.4, -0.5), Vector3(14.0, -2.0, -4.5), false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
