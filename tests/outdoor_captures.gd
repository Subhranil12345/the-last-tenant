extends "res://tests/phase1_captures.gd"
## The outdoor look (owner, 4 Dec 2026: "we have to enhance the graphics for
## the outside environment and make the vibe more spooky"). Fixed cameras on
## the street, the lanes, the yard and the frontage, the first ones those of
## tests/weather_captures.gd, so a stage compares frame for frame with any
## other. It renders, so it needs a window:
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/outdoor_captures.tscn -- --stage=before
##
## Writes docs/snapshots/outdoor/<stage>/ (git-ignored).


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/outdoor/%s/" % _stage


func _index_heading() -> String:
	return ("# Outside, the look: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Owner, 4 Dec 2026. Taken by tests/outdoor_captures.tscn (1600 x 900). The torch is on only where the caption says.")


func _tour() -> void:
	# No strike at random during the tour: the same view in two stages must
	# not differ by a flash. One shot below holds a strike at its brightest.
	var storm := _level.get_node_or_null("Storm") as LightningStorm
	if storm:
		storm.enabled = false
	await _wait(1.5)
	await _shot("back_road", "Scene 0 start: the back road, where the stroll begins (west)",
		Vector3(-5.0, 1.5, 61.2), Vector3(-30.0, 2.0, 61.0), false)
	await _shot("pharmacy", "The pharmacy near the start", Vector3(-10, 1.6, 62), Vector3(-5, 1.9, 58.2), false)
	await _shot("gate_reverse", "Across from the gate", Vector3(3.5, 1.6, 16), Vector3(3.5, 2.2, 25), false)
	await _shot("back_road_east", "The back road the other way (east), toward the east lane",
		Vector3(-5.0, 1.5, 61.2), Vector3(30.0, 2.0, 61.0), false)
	await _shot("east_lane", "Down the east lane toward the main road",
		Vector3(11.0, 1.6, 52.0), Vector3(11.0, 1.4, 20.0), false)
	await _shot("main_road_long", "Down the main road past Matsubara Heights (street lamps in a row)",
		Vector3(-35.0, 1.7, 18.6), Vector3(40.0, 2.2, 18.0), false)
	await _shot("main_road_building", "Matsubara Heights from the main road",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	await _shot("moon", "Up the east lane toward the moon, over Maya's building",
		Vector3(11.0, 1.6, 44.0), Vector3(11.0, 31.6, -8.0), false)
	await _shot("trees", "The west yard tree and the street lamp by it",
		Vector3(-9.5, 1.7, 21.0), Vector3(-3.6, 3.6, 12.0), false)
	await _shot("yard_gate", "The compound gate and the yard from the pavement",
		Vector3(5.0, 1.65, 21.5), Vector3(4.0, 3.2, 8.4), false)
	await _shot("yard_along", "Along the yard, the building on the left",
		Vector3(5.2, 1.65, 10.8), Vector3(22.0, 2.0, 9.6), false)
	await _shot("lobby_out", "From the lobby out through the entrance to the yard",
		Vector3(4.0, 1.6, 2.5), Vector3(4.0, 1.4, 14.0), false)
	await _shot("drinks", "Vending machine beside the pharmacy", Vector3(-4.85, 1.52, 60.45), Vector3(-4.22, 1.12, 59.05), false)
	await _shot("cafe", "Cafe from the east lane", Vector3(11.1, 1.6, 38.0), Vector3(8.1, 1.86, 36.5), false)
	await _shot("ridge", "Paired gables along the back street", Vector3(-1.0, 1.7, 63.0), Vector3(-5.0, 5.1, 58.2), false)
	await _shot("crow", "Wall beside gate", Vector3(1.96, 1.62, 15.6), Vector3(1.37, 2.17, 14.1), true)
	if storm:
		_cam.global_position = Vector3(10.0, 1.7, 22.5)
		_cam.look_at(Vector3(4.0, 4.5, 8.0), Vector3.UP)
		await _frames(30)                          # the drizzle refills round the camera
		storm.strike()
		storm.advance(0.03)                        # the first flicker's peak
		storm.set_process(false)                   # held there for the shot
		await _shot("lightning_building", "A lightning strike (held at its first flicker): Matsubara Heights from the main road",
			Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
		await _shot("lightning_sky", "The same strike: the sky over the east lane",
			Vector3(11.0, 1.6, 44.0), Vector3(11.0, 31.6, -8.0), false)
		storm.set_process(true)
		storm.advance(5.0)                         # flash over
		if storm.thunder_player:
			storm.thunder_player.stop()
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _wait(1.0)
	await _shot("cut_building", "After the power cut: Matsubara Heights from the main road",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	await _shot("cut_yard", "After the power cut: along the yard (torch)",
		Vector3(5.2, 1.65, 10.8), Vector3(22.0, 2.0, 9.6), true)
	await _shot("cut_gate_from_yard", "After the power cut: the gate and the street from the yard (Scene 7; no torch)",
		Vector3(6.0, 1.65, 9.6), Vector3(3.5, 1.4, 16.0), false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
