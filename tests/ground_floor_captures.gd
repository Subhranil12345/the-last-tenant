extends "res://tests/phase1_captures.gd"
## The owner's requests of 5 Dec 2026, as the player would see them: the
## ground floor's lamps (dead, steady, hanging, dying) with the power on, the
## silhouette on the stairs seen from the corridor's far end, the basement's
## garbage drums by torch and the view from inside the one he hides in, and a
## hanging dead batten upstairs by torch. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/ground_floor_captures.tscn -- --stage=after
##
## Writes docs/snapshots/ground_floor/<stage>/. Flickering lamps are held at
## full light (the dying one at a quarter) so shots compare.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/ground_floor/%s/" % _stage


func _index_heading() -> String:
	return ("# Ground floor, stairs sighting, drums: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Owner's requests of 5 Dec 2026. Taken by tests/ground_floor_captures.tscn.")


func _hold_lamps() -> void:
	for light: PoweredLight in _level.get_node("Building/Lights").get_children():
		if light.flicker and light.is_powered:
			light.set_process(false)
			light.call(&"_set_intensity", 0.25 if light.flicker_style == PoweredLight.FlickerStyle.DYING else 1.0)


func _tour() -> void:
	_hold_lamps()
	var eye := 1.62
	await _shot("g1_corridor_from_landing", "Ground-floor corridor from the landing, power on: dead, steady, hanging (lit, stuttering), dying at the end",
		Vector3(3.2, eye, -0.75), Vector3(27.0, 1.6, -0.8), false)
	await _shot("g2_hanging_tube", "The batten that has come down at one end (Corridor0_18), lit",
		Vector3(16.2, 1.7, -0.3), Vector3(18.1, 2.4, -0.8), false)
	await _shot("g3_back_from_end_empty", "From the corridor's end, looking back toward the stairs (nobody yet)",
		Vector3(25.5, eye, -0.8), Vector3(0.7, 1.0, -0.8), false)
	var sighting := _level.get_node("Scene2") as StairsSighting
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	var him := Vector3(25.5, eye, -0.8)
	for spot: Array in [["g4_crossing", "She crosses the landing out of the lobby, a dark shape", Vector3(0.9, 0.0, -0.4), Vector3(0.7, 0.0, -1.4)],
			["g5_turned", "At the foot of the stairs she has stopped and turned to him", Vector3(0.7, 0.0, -1.2), him],
			["g6_going_up", "Going up the first flight", Vector3(0.7, 0.2, -1.75), Vector3(0.7, 1.6, -4.6)]]:
		ghost.appear(spot[2], spot[3])
		sighting.call(&"_darken", true)
		await _wait(0.4)
		await _shot(spot[0], spot[1] + " (the player's view from the end, 62 degrees)", him, Vector3(0.7, 1.0, -0.8), false)
		_cam.fov = 20.0
		await _shot(spot[0] + "_zoom", spot[1] + " (zoomed in, 20 degrees)", him, Vector3(0.75, 1.0, -0.9), false)
		_cam.fov = 62.0
		sighting.call(&"_darken", false)
	ghost.vanish()

	GameState.set_flag(StoryFlags.POWER_OUT)
	await _wait(0.2)
	await _shot("d1_drums_from_hall", "Basement by torch: the garbage drum against the east wall by the generator-room door",
		Vector3(16.0, -3.0 + eye, -1.6), Vector3(20.6, -2.6, -3.0), true)
	await _shot("d2_fallen_drum", "The drum knocked over against the south wall, its rubbish spilled, its lid by the wall",
		Vector3(18.6, -3.0 + eye, -1.0), Vector3(19.0, -2.8, 1.3), true)
	await _shot("d3_drum_close", "The drum close, its lid on",
		Vector3(19.2, -3.0 + 1.5, -3.2), Vector3(20.6, -2.4, -3.4), true)
	var drum := _level.get_node("Building/Drums/Drum0") as GarbageDrum
	var lid := drum.get_node("LidHinge") as Node3D
	lid.rotation.x = -deg_to_rad(drum.peek_degrees)
	var eyes := (drum.get_node("Model") as Node3D).find_child("EyeSocket", true, false) as Node3D
	_cam.near = 0.03
	await _shot("d4_inside_drum", "From inside the drum, the lid down but for a crack: the hall, by the light that comes in",
		eyes.global_position, eyes.global_position + drum.global_basis.z * 3.0, false)
	await _shot("d5_inside_drum_torch", "The same with the phone torch on",
		eyes.global_position, eyes.global_position + drum.global_basis.z * 3.0, true)
	lid.rotation.x = 0.0
	_cam.near = 0.05

	await _shot("u1_hanging_dead_3rd", "3rd floor by torch: a dead batten hanging at Corridor3_12",
		Vector3(8.5, 9.0 + eye, -0.7), Vector3(12.0, 11.2, -0.8), true)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
