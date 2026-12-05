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
	# The power cut: no torch (owner, 5 Dec 2026); F is the camcorder's night vision.
	GameState.set_flag(StoryFlags.POWER_OUT)
	cam.lower()
	await _seconds(0.5)
	await _take("dark_in_hand", "After the power cut, camcorder in hand: no torch")
	cam.raise()
	await _seconds(0.3)
	await _take("dark_viewfinder_no_light", "Raised without night mode: what a cheap sensor sees in the dark")
	cam.lower()
	cam.toggle_night_view()                         # F
	await _seconds(0.3)
	await _take("dark_night_mode", "F: night vision, green-grey mono, the infrared lamp lighting a few metres")
	cam.start_recording()
	cam.lower()
	await _seconds(0.5)
	await _take("dark_night_in_hand", "Lowered, recording in night mode: the flip screen in the dark")
	cam.stop_recording()
	await _close_ups()


## The model on its own, lit, from four sides (the rebuild after the owner's
## note of 5 Dec 2026, "very crude"): his view from behind and above, the
## lens, the strap side, the flip screen.
func _close_ups() -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.global_position = Vector3(10.0, 1.3, 22.5)       # the street, in the open
	var ui := get_node_or_null(^"/root/UI") as CanvasLayer
	if ui:
		ui.visible = false
	var model := (load("res://assets/models/camcorder/Camcorder_Handheld.glb") as PackedScene).instantiate() as Node3D
	stage.add_child(model)
	for at: Vector3 in [Vector3(0.6, 0.5, 0.5), Vector3(-0.5, 0.3, -0.4)]:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 2.0
		lamp.light_energy = 1.4 if at.x > 0.0 else 0.5
		lamp.light_color = Color(1.0, 0.95, 0.88)
		stage.add_child(lamp)
		lamp.position = at
	var view := Camera3D.new()
	view.fov = 32.0
	view.near = 0.01
	stage.add_child(view)
	view.current = true
	for shot: Array in [
			["model_his_view", "The model: from behind and above, as he holds it", Vector3(-0.12, 0.2, 0.32)],
			["model_lens", "The model: the lens, the REC and infrared lamps, the microphone grille", Vector3(0.18, 0.08, -0.32)],
			["model_strap_side", "The model: the strap side (right), the record button at the back", Vector3(0.36, 0.06, 0.08)],
			["model_screen_side", "The model: the flip screen swung out, facing him", Vector3(-0.2, 0.05, 0.34)]]:
		view.position = shot[2]
		view.look_at(stage.global_position + Vector3(-0.02, 0.0, 0.0))
		await _take(shot[0], shot[1])
	stage.queue_free()
	_player.camera.current = true
	if ui:
		ui.visible = true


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
