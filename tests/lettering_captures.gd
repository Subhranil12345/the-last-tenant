extends "res://tests/room_captures.gd"
## The building's lettering by eye (owner, 23 Dec 2026: "the text written on
## the elevator and the doors to each room for ex 1F ... need to improved it
## does not go well"): the lift on every floor, the numbers over the doors by
## the lamps and by his torch, and close. It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/lettering_captures.tscn -- --stage=<name> [--only=a,b]
##
## Writes docs/snapshots/lettering/<stage>/ (1600 x 900).

## A name, what it shows, his feet, where he looks, by his torch.
const SHOTS: Array[Array] = [
	["lift_1f", "1F: the lift from the lobby, by its lamps", Vector3(2.6, 0.0, -0.8), Vector3(0.0, 1.55, -0.75), false],
	["lift_1f_close", "1F: beside the gate, close", Vector3(1.05, 0.0, -0.45), Vector3(0.0, 1.75, -0.2), false],
	["lift_3f", "3F: the lift, by his torch", Vector3(2.3, 6.0, -0.8), Vector3(0.0, 7.6, -0.75), true],
	["lift_4f", "4F: the lift, by his torch", Vector3(2.3, 9.0, -0.8), Vector3(0.0, 10.6, -0.75), true],
	["landing_2f", "2F: what he sees as he comes up onto the landing", Vector3(2.3, 2.9, -2.6), Vector3(1.6, 4.6, 0.0), true],
	["landing_4f", "4F: the same", Vector3(2.3, 8.9, -2.6), Vector3(1.6, 10.6, 0.0), true],
	["doors_1f", "1F: two doors facing, along the corridor", Vector3(11.0, 0.0, -0.8), Vector3(14.5, 1.9, -0.75), false],
	["door_2f", "2F: 203's door, by his torch", Vector3(12.3, 3.0, -1.2), Vector3(13.5, 4.75, 0.0), true],
	["door_4f", "4F: 407's door, by his torch", Vector3(24.1, 9.0, -1.2), Vector3(25.5, 10.75, 0.0), true],
	["door_4f_close", "4F: its number, close", Vector3(25.5, 9.0, -1.1), Vector3(25.5, 11.3, 0.0), true],
	["corridor_3f", "3F: the corridor's numbers in a row", Vector3(16.0, 6.0, -0.8), Vector3(27.0, 7.5, -0.8), true],
	["dial", "The dial over the 1F gate, close", Vector3(0.75, 0.0, -0.8), Vector3(0.0, 2.36, -0.8), false],
	["basement", "B1: the lift and the landing", Vector3(2.4, -3.0, -0.8), Vector3(0.0, -1.4, -0.75), true],
	["generator_door", "B1: the generator room's door", Vector3(18.6, -3.0, -2.0), Vector3(21.0, -1.2, -2.0), true],
]

var _lettering_stage := "before"
var _only: PackedStringArray = []


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_lettering_stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	return "res://docs/snapshots/lettering/%s/" % _lettering_stage


func _index_heading() -> String:
	return ("# The building's lettering: %s (%s)\n\n" % [_lettering_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/lettering_captures.tscn through the player's own camera.")


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	for shot in SHOTS:
		if not _only.is_empty() and not _only.has(shot[0]):
			continue
		_player.flashlight.set_on(shot[4], false)
		await _stand(shot[2], shot[3])
		await _seconds(0.4)
		await _take(shot[0], shot[1])
