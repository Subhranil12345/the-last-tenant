extends "res://tests/phase1_captures.gd"
## The chase and what came with it (owner, 3 Dec 2026): the almirahs in the
## basement, the view out of one through its louvres with her outside, Maya
## running, coming round dizzy in 103, the new key ring. It renders, so it
## needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/chase_captures.tscn -- --stage=after
##
## Writes docs/snapshots/chase/<stage>/.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/chase/%s/" % _stage


func _index_heading() -> String:
	return ("# The chase: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Power out. Taken by tests/chase_captures.tscn. [Sounds are placeholders; the almirahs are PROPOSED dressing.]")


func _tour() -> void:
	GameState.set_flag(StoryFlags.POWER_OUT)
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	_player.global_position = Vector3(25.0, 9.0, -0.8)              # out of the shots
	await _wait(0.8)
	await _shot("c1_almirahs", "The basement hall by the generator room: the almirahs (torch)",
		Vector3(11.5, -1.45, -1.2), Vector3(16.0, -2.1, -5.2), true)
	await _shot("c2_almirah", "One of them, close: the louvres at eye height",
		Vector3(16.4, -1.45, -3.9), Vector3(16.4, -1.9, -5.7), true)
	# In the red light, he hides; she stands outside.
	GameState.set_flag(StoryFlags.LIGHTS_RED)
	var almirah := _level.get_node("Building/Almirahs/Almirah2") as Almirah
	_player.global_position = almirah.global_position + almirah.global_basis.z * 0.8
	_player.flashlight.set_on(false, false)
	await _wait(0.3)
	almirah.hide_player(_player)
	await _wait(1.2)
	_cam.current = false
	_player.camera.current = true
	ghost.appear(almirah.global_position + almirah.global_basis.z * 1.6, almirah.global_position)
	await _wait(0.6)
	_save("c3_inside", "From inside the almirah, through the louvres: her, outside, in the red light")
	almirah.reset()
	_player.camera.current = false
	_cam.current = true
	# Running.
	ghost.global_position = Vector3(16.0, 0.0, -0.8)
	ghost.face(Vector3(4.0, 0.0, -0.8))
	ghost.play(&"Run")
	await _wait(0.35)
	await _shot("c4_running", "She runs at you down the ground floor's corridor (red light, torch)",
		Vector3(10.0, 1.6, -0.8), Vector3(16.0, 1.1, -0.8), true)
	ghost.vanish()
	GameState.set_flag(StoryFlags.LIGHTS_RED, false)
	# Coming round in 103.
	var wake := _level.get_node("Building/Story/WakeIn103") as Node3D
	_player.global_transform = wake.global_transform
	_player.lie_down()
	_player.set_dizzy(1.0, 0.0)
	_player.flashlight.set_on(true, false)
	Events.screen_blur_requested.emit(0.8, 0.0)
	_cam.current = false
	_player.camera.current = true
	await _wait(1.5)
	_save("c5_waking", "Coming round in 103: dizzy, blurred, on the floor")
	Events.screen_blur_requested.emit(0.0, 0.0)
	_player.set_dizzy(0.0, 0.0)
	# The key ring in his hands.
	_player.inspector.open(load("res://story/items/generator_key.tres") as ItemData)
	await _wait(1.0)
	_save("c6_keys", "The guard's key ring, looked at")
	_player.inspector.close()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
