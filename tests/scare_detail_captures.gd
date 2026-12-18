extends "res://tests/room_captures.gd"
## The scare detailing of 18 Dec 2026 (owner: "more detailing on the textures
## and lighting can be added to make it scarier"; gen_building.py "Scare
## detailing") as he sees it, through his own camera: the water stains by
## torch and lit, the 非常口 exit lights and the 消火栓 hydrants with the power
## on and after the cut, and the neighbours' floodlight through the 4F
## corridor's end window. For checking by eye what the audits cannot see. It
## renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/scare_detail_captures.tscn [-- --stage=scare]
##
## Writes docs/snapshots/scare_details/<stage>/ (1600 x 900).

var _scare_stage := "scare"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_scare_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/scare_details/%s/" % _scare_stage


func _index_heading() -> String:
	return ("# Matsubara Heights: scare detailing, 18 Dec 2026: %s (%s)\n\n" % [_scare_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/scare_detail_captures.tscn through the player's own camera: before the power cut, then after it.")


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true

	# With the power on (as he climbs, before 407).
	await _stand(Vector3(2.4, 6.0, -0.2), Vector3(0.8, 8.7, -1.45))
	await _take("exit_3f_lit", "3F stair head, power on: the 非常口 exit light over the flights")
	await _stand(Vector3(7.0, 6.0, -0.55), Vector3(4.9, 7.1, -1.35))
	await _take("hydrant_3f_lit", "3F corridor by the stairs: the 消火栓 cabinet, its red lamp lit")
	await _stand(Vector3(9.5, 9.0, -0.5), Vector3(4.9, 10.0, -1.3))
	await _take("hydrant_4f_lit", "4F corridor (the story floor), power on: the hydrant's red lamp in the dark corridor")
	await _stand(Vector3(10.0, 6.0, -0.8), Vector3(16.0, 8.4, -0.7))
	await _take("corridor_3f_stain_lit", "3F corridor, lit: the ceiling stain between 203 and the far end, a damp patch low on the lining")

	# The stains, each in a lamp held by the camera (his phone's torch points
	# low): what they look like.
	var lamp := SpotLight3D.new()
	lamp.spot_range = 12.0
	lamp.spot_angle = 40.0
	lamp.light_energy = 1.6
	lamp.shadow_enabled = true
	_player.camera.add_child(lamp)
	for shot: Array in [
			["kitchen_203", "203's kitchen: the stain over the riser's corner, the run down the wall past the leak sign", Vector3(11.3, 6.0, 2.9), Vector3(10.9, 8.3, 0.6)],
			["front_203", "203's front room: the tide-marked stain over the buckets and pots, the run down the east wall", Vector3(12.6, 6.0, 3.2), Vector3(14.4, 8.6, 5.3)],
			["bedroom_203", "203's bedroom: the stain where the water comes down, mould out of the corner over the cupboard", Vector3(11.2, 6.0, 7.6), Vector3(9.6, 8.4, 5.0)],
			["kitchen_303", "303's kitchen: the stain and the run beside the riser", Vector3(12.4, 9.0, 2.6), Vector3(10.7, 11.0, 0.5)],
			["hall_303", "303's hall: the worst of it, over the ring of seats; mould in the corner by the street wall", Vector3(11.4, 9.0, 4.9), Vector3(14.0, 11.6, 7.7)],
			["hall_303_street", "303's street wall between its windows: the run from the ceiling", Vector3(12.0, 9.0, 5.6), Vector3(12.0, 10.9, 8.2)],
			["front_305", "305's front room: a stain by the door", Vector3(18.0, 9.0, 2.8), Vector3(20.1, 11.6, 1.0)],
			["corridor_3f", "3F corridor: the ceiling stain, a damp patch on the lining", Vector3(12.6, 6.0, -0.8), Vector3(15.6, 8.4, -0.5)],
			["corridor_4f_307", "4F corridor by 307: the ceiling stain and the run down the south wall", Vector3(19.4, 9.0, -0.8), Vector3(22.3, 11.0, -0.2)],
			["landing_4f", "4F landing ceiling", Vector3(2.7, 9.0, -0.3), Vector3(2.3, 11.8, -0.9)],
			["half_landing", "The half landing between 3F and 4F: the run and the damp patch", Vector3(2.3, 7.6, -3.9), Vector3(1.4, 9.2, -5.3)],
			["corridor_3f_end", "3F corridor end: mould out of the corner over the end window", Vector3(25.2, 6.0, -0.9), Vector3(26.9, 8.5, -0.2)]]:
		await _stand(shot[2], shot[3])
		await _take("stain_" + String(shot[0]), String(shot[1]))
	lamp.queue_free()
	# And by his own torch, as he would see one.
	_player.flashlight.set_on(true, false)
	await _stand(Vector3(12.0, 6.0, 3.0), Vector3(14.0, 9.4, 5.0))
	await _take("front_203_torch", "203's front room by his phone's torch")
	_player.flashlight.set_on(false, false)

	# The power cut.
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _seconds(0.5)
	_player.flashlight.set_on(false, false)
	await _stand(Vector3(2.4, 6.0, -0.2), Vector3(0.8, 8.4, -1.45))
	await _take("exit_3f_dark", "3F stair head after the power cut, no torch: the exit light still lit, its green pool")
	await _stand(Vector3(1.3, 6.0, -0.2), Vector3(0.8, 8.65, -1.45))
	await _take("exit_3f_close", "Close under the 3F exit light: the running man, the doorway, 非常口")
	await _stand(Vector3(2.6, 9.0, -0.1), Vector3(0.8, 11.2, -1.6))
	await _take("exit_4f_dark", "4F stair head after the cut: its exit light failing (stutters, buzzes)")
	await _stand(Vector3(7.0, 6.0, -0.55), Vector3(4.9, 7.1, -1.35))
	await _take("hydrant_3f_dark", "3F hydrant after the cut, no torch: its lamp dark with the corridor")
	await _stand(Vector3(14.0, 9.0, -0.8), Vector3(27.0, 9.6, -0.8))
	await _take("yard_lamp_dark", "4F corridor after the cut, looking to the end window: the neighbours' floodlight's cold shaft")
	await _stand(Vector3(23.4, 9.0, -0.45), Vector3(18.0, 9.0, -0.8))
	await _take("yard_lamp_stripe", "4F corridor, back to the window: the stripe on the floor and the shaft in the haze")
