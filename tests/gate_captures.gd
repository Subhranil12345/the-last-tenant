extends "res://tests/phase1_captures.gd"
## The compound gate made steel (owner, 4 Dec 2026: "the main gate should be
## like a steel gate"). The cameras are the ones the gate was taken from before:
## Phase 1's s7_gate_street, s7_gate_yard and p_gate_yard
## (docs/snapshots/phase1/before/20, 21, 29) and Phase 2's a6_chain and
## a7_chain_back (docs/snapshots/phase2/after/07, 08), plus two closer looks.
## It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/gate_captures.tscn -- --stage=after
##
## Writes docs/snapshots/steel_gate/<stage>/ (git-ignored).


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/steel_gate/%s/" % _stage


func _index_heading() -> String:
	return ("# The compound gate, steel: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Owner, 4 Dec 2026. Taken by tests/gate_captures.tscn. The torch is on only where the caption says.")


func _tour() -> void:
	await _wait(1.0)
	await _shot("gate_street", "From the pavement, as he finds it: standing ajar (= phase1/before/20)",
		Vector3(3.5, 1.65, 18.0), Vector3(3.5, 1.1, 14.1), false)
	await _shot("gate_street_close", "Closer, from the pavement",
		Vector3(4.6, 1.65, 16.0), Vector3(3.6, 1.2, 14.1), false)
	await _shot("gate_yard", "From the yard, the Scene 7 view (= phase1/before/21)",
		Vector3(5.2, 1.65, 10.8), Vector3(3.5, 1.1, 14.1), false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _wait(0.5)
	await _shot("gate_yard_cut", "From the yard after the power cut (torch; = phase1/before/29)",
		Vector3(5.2, 1.65, 10.8), Vector3(3.5, 1.1, 14.1), true)
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	gate.slam_shut(true, false)
	GameState.set_flag(StoryFlags.GATE_LOCKED)
	await _wait(1.0)
	await _shot("chain", "Slammed: the chain round the bolt's knob, padlocked to the wall (torch; = phase2/after/07)",
		Vector3(3.75, 1.3, 13.35), Vector3(4.0, 0.95, 14.0), true)
	await _shot("chain_back", "The chain from further back (torch; = phase2/after/08)",
		Vector3(2.9, 1.6, 12.2), Vector3(3.9, 1.0, 14.0), true)
	await _shot("shut_yard_close", "Shut, from the yard: the street through the bars (torch)",
		Vector3(3.3, 1.6, 12.9), Vector3(3.5, 1.3, 14.1), true)
	await _shot("shut_street", "Shut, from the pavement",
		Vector3(3.5, 1.65, 17.0), Vector3(3.5, 1.1, 14.1), false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
