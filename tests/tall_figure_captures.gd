extends "res://tests/snapshot_tour.gd"
## Scene 12's tall figure (owner, 5 Dec 2026: "remove the walking scene in the
## beginning ... some tall weird looking separate ghost"): back inside at the
## far end of the ground floor's corridor after the gate, the generator's
## lamps on, he looks back west; the tall, thin figure crosses the landing,
## stops facing him and goes slowly up. Through the player's own camera. It
## renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/tall_figure_captures.tscn
##
## Writes docs/snapshots/tall_figure/.


func _default_out() -> String:
	return "res://docs/snapshots/tall_figure/"


func _index_heading() -> String:
	return ("# Scene 12: the tall figure (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/tall_figure_captures.tscn through the player's own camera, from the corridor's far end.")


func _tour() -> void:
	var sighting := _level.get_node("Scene2") as StairsSighting
	_player.camera.current = true
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)          # the stair and corridor tubes are back
	_player.global_position = Vector3(25.6, 0.0, -0.8)        # CorridorEndArrive
	_player.rotation.y = PI / 2.0                             # facing -X: back along the corridor
	_player.head.rotation.x = 0.0
	await _frames(30)
	GameState.set_flag(&"back_inside")
	var shot := 0
	var waited := 0.0
	while waited < 40.0 and (shot == 0 or sighting.is_walking):
		await _frames(1)
		waited += get_process_delta_time()
		if waited >= shot * 1.6 and shot < 14:
			_save("figure_%02d" % shot, "%.1f s after he is back inside" % waited)
			shot += 1
	_save("figure_gone", "When it has gone up")
