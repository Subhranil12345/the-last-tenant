extends "res://tests/room_captures.gd"
## The re-planned scares of 18 Dec 2026 (owner: "the scenes does not look
## well planned starting from the point I get to the 2nd floor ... the ghost
## makes no screaming sound ... make its character better") as he sees them,
## by his phone's torch: the Occupant's head hung over and the water off it,
## Maya at the head of the stairs, 305's almirah and the view out of it with
## the Occupant at its doors. For checking by eye. It renders, so it needs a
## window:
##
##   Godot_console.exe --path . res://tests/replan_captures.tscn [-- --stage=replan]
##
## Writes docs/snapshots/replan/<stage>/ (1600 x 900).

var _replan_stage := "replan"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_replan_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/replan/%s/" % _replan_stage


func _index_heading() -> String:
	return ("# Matsubara Heights: the scares re-planned, 18 Dec 2026: %s (%s)\n\n" % [_replan_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/replan_captures.tscn through the player's own camera, by his phone's torch.")


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	_player.flashlight.set_on(true, false)
	var occupant := _level.get_node("Occupant") as Occupant
	var maya := _level.get_node("MayaGhost") as MayaGhost

	# The Occupant, close, in a lit corridor (3rd floor): its head hanging over.
	occupant.appear(Vector3(9.0, 9.0, -0.8), Vector3(6.6, 9.0, -0.8))
	occupant.act(Occupant.State.MANIFEST, &"captures")
	await _stand(Vector3(6.6, 9.0, -0.8), occupant.global_position + Vector3.UP * 1.3)
	await _seconds(3.0)
	await _take("occupant_manifest", "Shown close (MANIFEST): its head hung right over toward a shoulder, jerking; water dripping off it")
	occupant.act(Occupant.State.SEARCH)
	await _seconds(2.5)
	await _take("occupant_search", "Searching: its cocked head turned, listening")
	occupant.act(Occupant.State.PURSUE)
	occupant.play(&"Run")
	await _seconds(1.5)
	await _take("occupant_pursue", "Coming at him: its head dropped forward")
	occupant.vanish()

	# Maya at the head of flight B, peeking round the corner.
	var landing := (_level.get_node("Building/Investigation/Marks/MayaLanding") as Node3D).global_position
	await _stand(Vector3(2.3, 8.31, -2.9), landing + Vector3.UP * 1.33)
	GameState.set_flag(StoryFlags.MAYA_LANDING)
	await maya.visibility_changed
	await _seconds(1.65)
	_save("maya_landing_peek", "S5: hair and one eye, before the laugh stops")
	await _seconds(2.9)
	_save("maya_landing_stop", "S5: \"Stop!\": the grin")
	while not GameState.has_flag(StoryFlags.MAYA_LANDING_SEEN):
		await GameState.flag_changed

	# 305: the almirah in the bedroom, and the view out of it.
	var almirah := _level.get_node("Building/Flats/Flat305/Almirah") as Almirah
	await _stand(Vector3(17.6, 9.0, 5.2), almirah.global_position + Vector3.UP * 1.0)
	await _take("almirah_305", "305's bedroom: the steel almirah he hides in when the steps come")
	occupant.appear(Vector3(16.75, 9.0, 5.6), almirah.global_position)
	occupant.act(Occupant.State.SEARCH, &"captures")
	_player.global_position = (almirah.get_node("Model") as Node3D).find_child("HideSocket", true, false).global_position
	_player.rotation.y = almirah.global_rotation.y + PI
	_player.head.rotation = Vector3.ZERO
	await _seconds(2.0)
	await _take("almirah_305_inside", "From inside, through the gap: it stands at the doors, head cocked, listening")
	# It switched the bedroom's tube on at the doorway (a cold playtest, 18 Dec
	# 2026: from the almirah he saw only slats in the dark).
	var lit_chain := _level.get_node("FlatsChain") as FlatsChain
	lit_chain._switch_305(true)
	await _seconds(2.2)
	await _take("almirah_305_lit", "The same, with the bedroom's tube on (it switched it on coming in): it stands against the lit room")
	lit_chain._switch_305(false, true)
	occupant.vanish()

	# The drips (owner, 18 Dec 2026: "water droplets wherever applicable"):
	# 303's hall, onto the floor; 203's front room, into the red bucket.
	var hall := _level.get_node("Building/Drips/Hall303") as CeilingDrip
	await _stand(hall.global_position + Vector3(1.1, 0.0, -1.0), hall.global_position + Vector3.UP * 0.6)
	await _until_falling(hall)
	await _take("drip_303_hall", "303's hall: a drop falling from the stain over the ring onto its small puddle")
	var bucket := _level.get_node("Building/Drips/Bucket203") as CeilingDrip
	await _stand(bucket.global_position + Vector3(-1.2, -bucket.global_position.y + 6.0, -0.6), bucket.global_position + Vector3.UP * 0.9)
	await _until_falling(bucket)
	await _take("drip_203_bucket", "203's front room: a drop falling from the stain into the red bucket under it")


	# The HUD's lettering (owner, 18 Dec 2026: "the fonts for the tutorial is
	# very amateurish"): the controls card, a prompt, a subtitle.
	await _stand(Vector3(9.5, 6.0, -0.8), Vector3(19.5, 7.2, -0.8))
	Events.tutorial_prompt_shown.emit("{move_forward}{move_left}{move_back}{move_right} Move      Hold {sprint} Run      Mouse  Look\n{interact} Interact      {phone} Phone      {flashlight} Light", 30.0)
	Events.interaction_prompt_changed.emit("Knock")
	Events.subtitle_shown.emit("Woman", "Stop!", 30.0)
	await _seconds(1.0)
	await _take("hud_lettering", "The HUD: Shippori Mincho, keycaps, soft shadows; the tutorial's band")
	Events.tutorial_prompt_hidden.emit()
	Events.interaction_prompt_changed.emit("")
	Events.subtitles_cleared.emit()
	# 303's ring: the cushion in the empty place (S6, the eighth place).
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var place := _level.get_node("Building/Investigation/Marks/EighthPlace303") as Marker3D
	chain._lay_cushion(place)
	await _stand(Vector3(13.6, 9.0, 4.2), place.global_position)
	await _take("eighth_place", "303: a cushion in the ring's empty place, facing the stool and the tape")
	# Seated in it: his eyes low, the ring round him.
	await _stand(place.global_position, Vector3(12.1, 9.45, 6.2))
	_player.head.position.y -= 0.72
	await _frames(10)
	await _take("eighth_place_seated", "Seated in the empty place, facing the tape")
	_player.head.position.y += 0.72


## Waits until `drip`'s drop is on its way down (half way).
func _until_falling(drip: CeilingDrip) -> void:
	for i in 600:
		await _frames(1)
		if drip.drop.position.y < drip.ceiling * 0.55 and drip.drop.scale.x > 0.5:
			return
