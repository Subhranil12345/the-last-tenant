extends "res://tests/room_captures.gd"
## Retired 23 Dec 2026: S5, S8 and the way down are no longer staged like this
## (tests/flight_captures.gd has them); it fails if run. Kept for its pictures' record.
##
## The Japanese conversion's M1 beats as he sees them (greybox placeholders):
## each staged where he would stand and photographed through his own camera,
## for the owner's review of the route and for checking the placeholders by
## eye. It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/m1_captures.tscn [-- --stage=m1]
##
## Writes docs/snapshots/m1/<stage>/ (1600 x 900).

var _m1_stage := "m1"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_m1_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/m1/%s/" % _m1_stage


func _index_heading() -> String:
	return ("# Matsubara Heights, M1 beats (greybox placeholders): %s (%s)\n\n" % [_m1_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/m1_captures.tscn through the player's own camera. M2 stages these scares properly; "
		+ "these show where each happens and that it is there for his eyes.")


func _tour() -> void:
	_player.camcorder.available = true
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	var marks := _level.get_node("Building/Investigation/Marks")
	var at := func(mark: String) -> Vector3: return (marks.get_node(mark) as Node3D).global_position

	# S0: the lit window from the main road and from the gate.
	await _stand(Vector3(11.0, -0.15, 20.5), at.call("WindowFigure") + Vector3.UP * 1.1)
	await _take("s0_window_road", "S0: 407's window from the main road, a figure's shape behind its curtain")
	await _stand(Vector3(3.5, 0.0, 15.2), at.call("WindowFigure") + Vector3.UP * 1.1)
	await _take("s0_window_gate", "S0: the same, from the compound gate")

	# S1: the yard runner, mid-run.
	await _stand(Vector3(3.6, 0.0, 13.2), Vector3(2.6, 0.8, 10.4))
	GameState.set_flag(StoryFlags.GATE_ENTERED)
	await _seconds(1.25 + 0.6)
	await _take("s1_yard_runner", "S1: in at the gate the window goes dark; only the runner's shadow crosses the entrance wall")
	await _seconds(2.5)

	# S2: the auto-lock doors parting; the caretaker's log; the figure at the lift.
	await _stand(Vector3(4.0, 0.0, 10.4), Vector3(4.0, 1.2, 6.0))
	await _seconds(1.0)
	await _take("s2_auto_lock_open", "S2: the entrance's auto-lock doors part for him (greybox stand-in)")
	var log_node := _level.get_node("Building/Investigation/CaretakerLog") as Node3D
	await _stand(Vector3(5.6, 0.0, 5.8), log_node.global_position)
	await _take("s2_caretaker_log", "S2: the caretaker's log on the desk (the first clue)")
	GameState.set_flag(StoryFlags.CARETAKER_LOG_READ)
	await _stand(Vector3(2.6, 0.0, 0.3), at.call("LiftWait") + Vector3.UP * 1.0)
	GameState.set_flag(&"lift_called")
	await _seconds(1.6)
	await _take("s2_lift_figure", "S2: a figure waiting at the lift's gate, its back to him")
	await _seconds(6.0)

	# Upstairs the flats are dark: his torch (F) is his light.
	_player.flashlight.set_on(true, false)

	# S4: the shape in 203's front room, then where its charge stops.
	GameState.set_flag(StoryFlags.WATER_FROM_ABOVE)
	await _stand(Vector3(12.0, 6.0, 2.7), at.call("Shape203") + Vector3.UP * 1.1)
	GameState.set_flag(StoryFlags.AT_RISER_203)
	await _seconds(3.0)
	await _take("s4_shape_203", "S4: the shape at the far end of 203's front room")
	await _seconds(2.2)
	await _take("s4_charge_203", "S4: its charge, stopped short of him")

	# S5: Maya at the head of the flight.
	await _stand(Vector3(2.3, 8.31, -2.9), at.call("MayaLanding") + Vector3.UP * 1.33)
	GameState.set_flag(StoryFlags.RISER_KNOCKS_HEARD)
	GameState.set_flag(StoryFlags.MAYA_LANDING)
	await _seconds(5.6)
	await _take("s5_maya_landing", "S5: Maya grinning round the corner at the head of the flight")
	while not GameState.has_flag(StoryFlags.MAYA_LANDING_SEEN):
		await GameState.flag_changed

	# S6: the figure in 303's doorway; the footprints to 305.
	await _stand(Vector3(12.2, 9.0, 2.2), at.call("Doorway303") + Vector3.UP * 1.2)
	GameState.set_flag(StoryFlags.ENTERED_303)
	await _seconds(12.0)
	await _take("s6_doorway_303", "S6: after the knocks, a dark figure in 303's doorway")
	await _seconds(3.0)
	await _stand(Vector3(13.6, 9.0, -0.5), Vector3(19.5, 9.0, -0.6))
	await _take("s6_footprints", "S6: wet footprints from 303's door along the corridor to 305")

	# S7: the Occupant along the corridor, seen from 305's door.
	await _stand(Vector3(19.5, 9.0, -0.35), Vector3(10.0, 10.2, -0.8))                  # in 305's door recess
	GameState.set_flag(StoryFlags.HAS_KEY_307)
	await _seconds(8.0)
	await _take("s7_corridor_walker", "S7: the Occupant comes along the corridor toward 305")
	await _seconds(14.0)

	# S8: 407: the TV's picture, the figure at the window, Maya.
	var tv := _level.get_node("Building/Props/TV") as Node3D
	await _stand(Vector3(22.75, 9.0, 1.95), tv.global_position)
	GameState.set_flag(&"entered_307")
	await _seconds(3.6)
	await _take("s8_tv", "S8: the TV comes on by itself: the room, him, someone behind him (on the screen)")
	await _seconds(3.4)
	await _stand(Vector3(22.55, 9.0, 1.9), at.call("Window307") + Vector3.UP * 1.2)     # through the bedroom doorway
	await _seconds(0.6)
	await _take("s8_window_figure", "S8: he turns: a figure at the bedroom window, really there")
	await _seconds(2.2)
	await _take("s8_maya", "S8: Maya, between him and the window: \"Run. You can't stay here.\"")
	await _seconds(5.0)
	await _stand(Vector3(22.55, 9.0, 1.9), at.call("Aside307") + Vector3.UP * 1.2)
	await _take("s8_the_miss", "S8: the Occupant, after its lunge missed him, stood aside")

	# S9: the auto-lock doors after the power cut.
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _stand(Vector3(4.0, 0.0, 6.6), Vector3(4.0, 1.2, 8.3))
	await _seconds(1.0)
	await _take("s9_doors_dead", "S9: the power out, the auto-lock doors shut and dead")

	# S11: the generator runs (the lamps back), the 3rd floor's corridor again,
	# the Occupant coming towards him.
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	await _seconds(0.5)
	(_level.get_node("WayOut") as WayOut).call(&"_stand_the_figure")
	await _stand(at.call("ThirdFloorArrive"), at.call("CorridorEnd3") + Vector3.UP * 1.4)
	await _take("s11_occupant", "S11: back on 4F, the Occupant limps towards him")
