extends "res://tests/snapshot_tour.gd"
## The people built on 10 Dec 2026 (owner's playtest list, points 13 and 14),
## as the game shows them: his body (tools/blender/build_protagonist.py) in
## the false clips' playback, his double in the basement hall through the
## lens, him on 307's cot, his own body as 307's TV feed sees it; and the
## Occupant (tools/blender/build_occupant.py) by a lamp and by torch. It
## renders, so it needs a window (detail pass, 11 Dec 2026: Maya, the ghost
## and alive, lit and by torch, her scream; the tall figure). It
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/people_captures.tscn
##
## Writes docs/snapshots/people/.


func _default_out() -> String:
	return "res://docs/snapshots/people/"


func _index_heading() -> String:
	return ("# His body and the Occupant (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/people_captures.tscn (owner's playtest points 13 and 14).")


func _tour() -> void:
	var beat := _level.get_node("Generator") as GeneratorAndDouble
	var cam := _player.camcorder
	cam.available = true
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	# --- The false clips, as he plays them back ---------------------------------
	_player.camera.current = true
	_player.global_position = Vector3(11.5, -3.0, -5.0)
	await _frames(20)
	beat._add_false_clips()
	for pair: Array in [[beat.clip_a, "clip_a", "False clip A on playback: his double walking in (night mode)"],
			[beat.clip_b, "clip_b", "False clip B on playback: him on 307's cot, head bowed"]]:
		var clip := pair[0] as CamcorderClip
		cam.open_playback(clip)
		while cam.playback.t < clip.first_time() + 3.5:
			await _frames(1)
		_save(String(pair[1]), String(pair[2]))
		cam.playback.close()
		await _frames(6)
	# --- Free camera shots --------------------------------------------------------
	var everyone := (1 << 20) - 1
	_cam.cull_mask = everyone & ~CameraLayers.bit(CameraLayers.EYE_ONLY)
	var double := _level.get_node("Double") as StandInMan
	var hall := _level.get_node("Building/Investigation/Marks/DoubleHall") as Node3D
	double.global_transform = hall.global_transform
	double.head_down = true
	double.seen_by(1, true)
	double.visible = true
	var at := hall.global_position
	await _shot("double_bowed", "His double in the basement hall, head bowed",
		at - hall.global_basis.z * 2.6 + Vector3.UP * 1.5, at + Vector3.UP * 1.0, true)
	double.raise_head(0.6)
	await _seconds(1.0)
	await _shot("double_looks_up", "It looks up", at - hall.global_basis.z * 1.8 + Vector3(0.4, 1.6, 0), at + Vector3.UP * 1.5, true)
	double.walking = true
	await _seconds(0.5)
	await _shot("double_walking", "Walking (his own walk cycle)",
		at + hall.global_basis.x * 2.4 + Vector3.UP * 1.2, at + Vector3.UP * 0.9, true)
	double.visible = false
	var seated := _level.get_node("Seated") as StandInMan
	var cot := _level.get_node("Building/Investigation/Marks/CotSeat") as Node3D
	seated.global_transform = cot.global_transform
	seated.pose = StandInMan.Pose.SITTING
	seated.head_down = true
	seated.seen_by(1, true)
	seated.visible = true
	await _seconds(0.4)
	var c := cot.global_position
	await _shot("seated_cot", "On 307's cot, head bowed (false clip B, the last shot)",
		c - cot.global_basis.z * 2.2 + Vector3(0.3, 1.4, 0.0), c + Vector3.UP * 0.6, true)
	seated.visible = false
	var body := _player.get_node("Body") as StandInMan
	_player.global_position = Vector3(23.0, 9.0, 2.5)
	_player.rotation.y = PI
	await _frames(10)
	_cam.cull_mask = everyone & ~CameraLayers.bit(CameraLayers.EYE_ONLY)
	await _shot("body_from_behind", "His own body (seen only by 307's TV feed), the camcorder in his hand",
		_player.global_position + Vector3(-1.2, 1.9, -2.0), _player.global_position + Vector3.UP * 1.1, true)
	await _shot("body_side", "The same, from the side", _player.global_position + Vector3(2.0, 1.4, -0.3),
		_player.global_position + Vector3.UP * 1.0, true)
	body.walking = true
	await _seconds(0.45)
	await _shot("body_walking", "Walking with the camcorder", _player.global_position + Vector3(2.0, 1.4, 0.4),
		_player.global_position + Vector3.UP * 1.0, true)
	body.walking = false
	_player.global_position = Vector3(-30.0, ROAD_Y + 0.05, 61.2)
	# --- The Occupant -------------------------------------------------------------
	var occupant := _level.get_node("Occupant") as Occupant
	var spot := Vector3(6.0, 0.0, -0.8)                       # the ground-floor corridor, lamps on
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(spot, spot + Vector3(-4.0, 0.0, 0.0))
	await _seconds(0.6)
	await _shot("occupant_corridor", "The Occupant in the ground-floor corridor, under its lamps",
		spot + Vector3(-4.2, 1.6, 0.1), spot + Vector3.UP * 1.1, false)
	await _shot("occupant_torch", "By torch, close", spot + Vector3(-1.6, 1.65, 0.2), spot + Vector3.UP * 1.45, true)
	occupant.play(&"Run")
	await _seconds(0.3)
	await _shot("occupant_run", "Running (the hunt)", spot + Vector3(-0.3, 1.4, 3.0) + Vector3(0, 0, -2.6),
		spot + Vector3.UP * 1.0, true)
	occupant.vanish()
	# --- Maya: her ghost, and alive as her tape shows her ------------------------
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	ghost.appear(spot, spot + Vector3(-4.0, 0.0, 0.0))
	await _seconds(0.5)
	await _shot("maya_ghost_corridor", "Maya's ghost under the corridor's lamps",
		spot + Vector3(-3.0, 1.55, 0.3), spot + Vector3.UP * 1.0, false)
	await _shot("maya_ghost_torch", "Her ghost by torch, close", spot + Vector3(-1.1, 1.55, 0.15),
		spot + Vector3.UP * 1.38, true)
	ghost.play(&"Pounce")
	await _seconds(0.6)
	await _shot("maya_ghost_scream", "Her scream (the pounce, held)", spot + Vector3(-1.0, 1.45, 0.1),
		spot + Vector3(-0.25, 1.35, 0.0), true)
	ghost.vanish()
	var alive := _level.get_node("MayaRecorded") as MayaRecorded
	alive.global_position = spot
	alive.face(spot + Vector3(-4.0, 0.0, 0.0))
	alive.visible = true
	alive.hold(&"Talk", 0.0)
	alive.set_mouth(0.35)
	await _frames(4)
	await _shot("maya_alive", "Maya alive (her recording's figure), lit", spot + Vector3(-1.6, 1.5, 0.35),
		spot + Vector3.UP * 1.25, false)
	await _shot("maya_alive_face", "Her face, close", spot + Vector3(-0.75, 1.47, 0.12), spot + Vector3.UP * 1.43, false)
	await _shot("maya_alive_back", "From behind: her hair", spot + Vector3(1.4, 1.6, -0.4), spot + Vector3.UP * 1.2, false)
	alive.visible = false


func _seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout
