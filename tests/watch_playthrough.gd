extends "res://tests/building_playthrough_test.gd"
## The playthrough's walk of Part I at real speed, in a window, to be watched
## (owner, 21 Dec 2026: "I want you to play the game while I can see"). The
## same steering, story and checks as building_playthrough_test, at 1x instead
## of 3x, and it leaves the mouse alone (the owner is at his desk meanwhile).
##
##   Godot_console.exe --path . res://tests/watch_playthrough.tscn


func _process(_delta: float) -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# His torch on (the owner: "you're playing mostly with the lights turned
	# off"), except where the story puts it out: then he is held, or it is the
	# building's blink taking him back a storey.
	if _player and not _player.flashlight.is_on and not _player.is_input_locked() and _player.global_position.y < 40.0:
		_torch_off_for += _delta
		if _torch_off_for > 0.8:
			_player.flashlight.set_on(true, false)
	else:
		_torch_off_for = 0.0


var _torch_off_for: float = 0.0
