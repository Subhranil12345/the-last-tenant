extends "res://tests/room_captures.gd"
## The Japanese conversion's M2 scares as he sees them: each staged where he
## would stand and photographed through his own camera (by his torch in the
## flats, which are dark), for the owner's M2 review and for checking by eye
## what the audits cannot see (a wrong look). It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/m2_captures.tscn [-- --stage=m2]
##
## Writes docs/snapshots/m2/<stage>/ (1600 x 900).

var _m2_stage := "m2"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_m2_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/m2/%s/" % _m2_stage


func _index_heading() -> String:
	return ("# Matsubara Heights, M2: the direct scares: %s (%s)\n\n" % [_m2_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/m2_captures.tscn through the player's own camera, every one on layer 1 (his eyes): "
		+ "nothing here needs the camcorder. Placeholder sounds and greybox props are marked in PROGRESS.md.")


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	var marks := _level.get_node("Building/Investigation/Marks")
	var at := func(mark: String) -> Vector3: return (marks.get_node(mark) as Node3D).global_position
	var chain := _level.get_node("FlatsChain") as FlatsChain

	# S0: walking up to the gate, its intercom's call light blinks once.
	var intercom := _level.get_node("Building/Investigation/Intercom") as Intercom
	(_level.get_node("WayIn") as WayIn).intercom_blinked = true     # the capture blinks it, held long enough to photograph
	await _stand(Vector3(3.2, 0.0, 15.0), intercom.global_position)
	intercom.blink(1, 2.0)
	await _take("s0_intercom", "S0: at the gate, the intercom's call light blinks once, by itself (held here for the photograph)")
	await _seconds(2.0)

	# S1: in at the gate, a bicycle by the wall goes over.
	await _stand(Vector3(3.6, 0.0, 13.2), Vector3(1.2, 0.5, 13.1))
	GameState.set_flag(StoryFlags.GATE_ENTERED)
	await _seconds(1.25)
	await _take("s1_bicycle_falls", "S1: a bicycle by the wall goes over")
	await _seconds(1.0)
	await _take("s1_bicycle_down", "S1: down, resting on its pedal and its bar")
	await _seconds(3.0)

	# S2: the lift comes down by itself and opens; lit, a figure inside.
	GameState.set_flag(StoryFlags.CARETAKER_LOG_READ)
	await _stand(Vector3(2.6, 0.0, 0.0), Vector3(-0.6, 1.3, -0.8))
	GameState.set_flag(&"lift_called")
	await _seconds(2.0)
	await _take("s2_lift_coming", "S2: the lift's car comes down by itself, dark, its dial unwinding")
	await _seconds(3.0)
	await _take("s2_lift_open", "S2: it chimes and folds its gates open: lit, a figure inside, its back to him")
	await _seconds(6.0)
	await _take("s2_lift_gone", "S2: after the lamps dropped out: gone, the gates drawn, the car climbing away")
	await _seconds(6.0)

	# Upstairs the flats are dark: his torch is his light.
	_player.flashlight.set_on(true, false)

	# S3: 103's closet, its fusuma, the drip.
	var closet := _level.get_node("Building/Flats/Flat103/Closet") as Closet
	var fusuma := _level.get_node("Building/Flats/Flat103/BedroomDoor") as SlidingDoor
	await _stand(Vector3(12.7, 3.0, 6.0), closet.global_position + Vector3(0.0, 1.0, 0.2))
	GameState.set_flag(StoryFlags.ENTERED_103)
	await _seconds(2.9)
	await _take("s3_closet_bang", "S3: from the bedroom's doorway: a panel of the closet jumps and bangs shut")
	await _seconds(4.0)
	closet.slide(true)
	await _stand(Vector3(10.95, 3.0, 5.6), closet.global_position + Vector3(0.0, 0.9, 0.4))
	await _seconds(1.2)
	await _take("s3_closet_open", "S3: slid open: bedding on the shelf, a clothes case under it; no one")
	await _stand(Vector3(10.8, 3.0, 6.9), fusuma.global_position + Vector3.UP * 1.1)
	chain.photo_looked = true
	await _seconds(1.6)
	await _take("s3_fusuma_shut", "S3: the bedroom's fusuma, slid shut behind him")
	await _seconds(3.0)
	fusuma.slide(true)
	var drip := Vector3(10.85, 3.0, 1.5)
	await _seconds(1.0)
	await _stand(Vector3(10.95, 3.0, 2.6), drip + Vector3(-0.25, 3.0, 0.2))
	await _seconds(8.0)
	await _take("s3_drip_stain", "S3: water through the kitchen ceiling: the stain spreading, a drop forming")
	await _stand(Vector3(10.95, 3.0, 2.45), drip + Vector3(-0.2, 0.45, 0.1))
	await _seconds(1.0)
	await _take("s3_drip_puddle", "S3: the drops ringing on the puddle under it")

	# S4: 203: the water runs to the riser and climbs; the frosted door; the charge.
	GameState.set_flag(StoryFlags.WATER_FROM_ABOVE)
	await _stand(Vector3(11.0, 6.0, 2.9), Vector3(10.4, 6.0, 1.0))
	GameState.set_flag(StoryFlags.AT_RISER_203)
	await _seconds(2.6)
	await _take("s4_water_runs", "S4: the water on 203's floor runs to the riser")
	await _seconds(2.2)
	await _stand(Vector3(10.75, 6.0, 1.3), Vector3(10.15, 7.1, 0.25))
	await _take("s4_water_climbs", "S4: and climbs the pipe")
	var frosted := _level.get_node("Building/Flats/Flat203/BedroomDoor") as SlidingDoor
	# Not quite at it (he has not looked yet: it waits for that).
	await _stand(Vector3(13.4, 6.0, 4.6), Vector3(11.7, 7.25, 4.75))
	await _seconds(0.5)
	await _take("s4_frosted_shape", "S4: behind the bedroom's frosted door, a shape, the window's light behind it")
	await _stand(Vector3(13.4, 6.0, 4.6), frosted.global_position + Vector3.UP * 1.25)
	await _seconds(1.5)
	await _take("s4_charge", "S4: he looks at it: the door bangs open and it comes at him across the front room")
	await _seconds(4.0)

	# S6: 303: the cassette player starts; the picture jumps at the knock.
	GameState.set_flag(StoryFlags.RISER_KNOCKS_HEARD)
	var deck := (_level.get_node("Building/Flats/Flat303/CassettePlayer") as Node3D).global_position
	await _stand(Vector3(12.2, 9.0, 4.9), deck)
	GameState.set_flag(StoryFlags.ENTERED_303)
	await _seconds(2.6)
	await _take("s6_deck_light", "S6: the cassette player starts by itself, its light on")
	var picture := _level.get_node("Building/Flats/Flat303/Walls/PortraitPair") as Node3D
	await _stand(Vector3(12.4, 9.0, 5.6), picture.global_position)
	await _seconds(5.9)
	await _take("s6_picture_jumps", "S6: at the knock on the wall the picture jumps on its nail")
	await _seconds(6.0)
