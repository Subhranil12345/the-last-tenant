extends "res://tests/snapshot_tour.gd"
## The camcorder as the player sees it (phase 1 of docs/investigation/,
## owner approved 5 Dec 2026): in his hand, recording with its flip screen
## live, raised as the viewfinder (standby, recording, zoomed), and in night
## mode after the power cut. Through the player's own camera, so the hand
## model, the viewfinder and the masks are the game's. It renders, so it needs
## a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/camcorder_captures.tscn -- --stage=after
##
## Writes docs/snapshots/camcorder/<stage>/.

var _stage := "after"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/camcorder/%s/" % _stage


func _index_heading() -> String:
	return ("# The camcorder: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Phase 1 of docs/investigation/. Taken by tests/camcorder_captures.tscn through the player's own camera.")


func _tour() -> void:
	var cam := _player.camcorder
	cam.available = true
	_player.set_physics_process(false)
	_player.camera.current = true
	# The street: Shanti Niwas across the main road.
	await _stand(Vector3(10.0, 0.08, 22.5), Vector3(4.0, 4.5, 8.0))
	await _take("street_in_hand", "The street, camcorder in his right hand (standby, its screen dark)")
	cam.raise()
	await _take("street_viewfinder", "Raised: the viewfinder on the street (STBY, timecode, battery, card, zoom bar)")
	cam.start_recording()
	await _seconds(0.4)
	await _take("street_recording", "Recording (REC and its blinking dot, clip number)")
	cam.lower()
	await _seconds(0.5)
	await _take("street_recording_in_hand", "Lowered while recording: the flip screen shows the lens live, the REC lamp is lit")
	# The ground-floor corridor, lamps on.
	cam.stop_recording()
	await _stand(Vector3(3.2, 0.0, -0.75), Vector3(27.0, 1.6, -0.8))
	await _take("corridor_in_hand", "The ground-floor corridor with the power on, camcorder in hand")
	cam.raise()
	await _take("corridor_wide", "Raised, at its widest (70 degrees)")
	for i in cam.zoom_steps:
		cam.step_zoom(1)
	await _seconds(2.0)
	await _take("corridor_tele", "Zoomed all the way in (7 degrees): the corridor's far end")
	for i in cam.zoom_steps:
		cam.step_zoom(-1)
	await _seconds(2.0)
	# The power cut: by torch, then the night mode.
	GameState.set_flag(StoryFlags.POWER_OUT)
	cam.lower()
	_player.flashlight.toggle()
	await _seconds(0.5)
	await _take("dark_torch_in_hand", "After the power cut: the phone torch, camcorder in hand")
	cam.raise()
	await _take("dark_viewfinder_torch", "Raised, by the torch's light")
	_player.flashlight.toggle()
	await _seconds(0.3)
	await _take("dark_viewfinder_no_light", "Raised, torch off: what a cheap sensor sees in the dark")
	cam.set_night_mode(true)
	await _seconds(0.3)
	await _take("dark_night_mode", "Night mode, torch off: green-grey mono, the infrared lamp lighting a few metres")
	cam.start_recording()
	cam.lower()
	await _seconds(0.5)
	await _take("dark_night_in_hand", "Lowered, recording in night mode: the flip screen in the dark")


## Puts him at `feet`, looking at `look`.
func _stand(feet: Vector3, look: Vector3) -> void:
	_player.global_position = feet
	var eye := feet + Vector3.UP * _player.head.position.y
	var flat := Vector3(look.x - eye.x, 0.0, look.z - eye.z)
	_player.rotation.y = atan2(-flat.x, -flat.z)
	_player.head.rotation.x = atan2(look.y - eye.y, flat.length())
	await _frames(20)


func _take(file: String, caption: String) -> void:
	await _frames(12)
	_save(file, caption)
