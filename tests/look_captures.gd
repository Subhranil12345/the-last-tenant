extends "res://tests/room_captures.gd"
## The game's look (owner, 18 Dec 2026: "lets focus on only improving the
## graphics the textures and the black ghost should look menacing ... improve
## the graphics and looks of the game overall"): the street, the building by
## its lamps and by his torch, the Occupant and Maya close, the HUD's words
## over a lit wall and in the dark, and a sign read in English. The before and
## after of the graphics pass. It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/look_captures.tscn -- --stage=<name> [--only=a,b]
##
## Writes docs/snapshots/look/<stage>/ (1600 x 900). --only takes the named
## shots (each shot's file name).

## By the lamps (the power on): a name, what it shows, his feet, where he looks.
const LIT: Array[Array] = [
	["street_back_road", "The back road at night, where the walk begins", Vector3(-5.0, -0.12, 61.2), Vector3(-30.0, 2.0, 61.0)],
	["street_gate", "The compound gate and Matsubara Heights' facade", Vector3(5.0, -0.1, 21.5), Vector3(4.0, 3.2, 8.4)],
	["street_puddles", "Rain on the back road's puddles, looking down at them", Vector3(-6.0, -0.12, 61.2), Vector3(-9.0, -0.4, 61.0)],
	["lobby_lit", "The lobby by its lamps, from the entrance", Vector3(4.0, 0.0, 7.4), Vector3(8.0, 1.0, 1.0)],
	["alley", "Drainage and setbacks off the back road", Vector3(-7.65, -0.12, 60.5), Vector3(-5.7, 3.0, 65.6)],
	["meters", "1F: the meter bank behind 106", Vector3(17.56, 0, -4.13), Vector3(21.32, 1.34, -3.3)],
	["laundry", "2F: the short and long ways around the island", Vector3(9.02, 3, -2.06), Vector3(10.14, 4.2, -4.3)],
	["repair", "3F: repair bay, looking back toward the stairs", Vector3(12.78, 6, -4.94), Vector3(9.66, 7.22, -4.32)],
	["pipework", "3F: through the staggered returns", Vector3(11.78, 6, -3.16), Vector3(14.4, 7.36, -2.48)],
	["dogleg", "4F: around the fire door", Vector3(3.94, 9, 1.66), Vector3(6.04, 10.23, 2.85)],
	["stair_rail", "Both flights from the half landing", Vector3(1.63, 4.6, -4.98), Vector3(1.91, 6.11, -1.85)],
	["corridor_2_lit", "2nd-floor corridor by its lamps", Vector3(4.6, 6.0, -0.8), Vector3(27.0, 7.2, -0.8)],
]
## By his torch, after the power cut.
const TORCH: Array[Array] = [
	["corridor_3_torch", "3rd-floor corridor toward 407, by torch", Vector3(4.6, 9.0, -0.8), Vector3(27.0, 10.2, -0.8)],
	["stairs_torch", "The stairs up from the 2nd-floor landing, by torch", Vector3(2.3, 6.0, -0.6), Vector3(0.7, 7.6, -4.6)],
	["flat103_torch", "103 from its door, by torch", Vector3(13.5, 3.0, 1.0), Vector3(10.0, 3.6, 6.0)],
	["flat203_kitchen_torch", "203's kitchen and its opened riser, by torch", Vector3(11.0, 6.0, 3.2), Vector3(10.3, 6.6, 0.4)],
	["flat303_torch", "303's ring of seats, by torch", Vector3(13.5, 9.0, 0.9), Vector3(10.0, 9.6, 6.0)],
	["flat305_torch", "305's bedroom, by torch", Vector3(16.9, 9.0, 4.9), Vector3(18.4, 9.8, 7.6)],
	["flat407_torch", "407's front room and the TV, by torch", Vector3(24.6, 9.0, 2.53), Vector3(21.25, 9.65, 1.65)],
	["return_torch", "4F: behind the timber screen", Vector3(2.11, 9, 4.48), Vector3(6.51, 10.14, 4.73)],
	["window_203", "203: spill through the grilles", Vector3(12.72, 3, 6.85), Vector3(13.57, 3.58, 4.1)],
	["window_403", "403: the street lamp behind the chairs", Vector3(13.28, 9, 3.35), Vector3(11.9, 10.1, 7.38)],
	["basement_torch", "The basement hall, by torch", Vector3(4.0, -3.0, -0.8), Vector3(21.0, -2.0, -1.0)],
	["flood_room_torch", "The flooded generator room from its landing, by torch", Vector3(22.0, -3.0, -2.0), Vector3(44.0, -3.6, -2.0)],
	["flood_column", "The rounded concrete column and water mark", Vector3(25.7, -4.0, -0.6), Vector3(27, -2.7, 1)],
	["flood_wall", "Old formwork and seepage above the flood", Vector3(29.0, -4.0, -5.8), Vector3(31.4, -2.8, -8.0)],
	["flood_water_close", "The flooded room's water by torch, close: silt, scum, oil, specks, floating rubbish", Vector3(26.4, -4.0, -2.4), Vector3(28.6, -3.75, -4.4)],
]

var _look_stage := "before"
var _only: PackedStringArray = []


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_look_stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	return "res://docs/snapshots/look/%s/" % _look_stage


func _index_heading() -> String:
	return ("# The game's look: %s (%s)\n\n" % [_look_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/look_captures.tscn through the player's own camera (the HUD on).")


func _wanted(file: String) -> bool:
	return _only.is_empty() or _only.has(file)


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	_open_doors()
	var occupant := _level.get_node("Occupant") as Occupant
	var maya := _level.get_node("MayaGhost") as MayaGhost
	_player.flashlight.set_on(false, false)
	for shot in LIT:
		if _wanted(shot[0]):
			await _stand(shot[2], shot[3])
			await _take(shot[0], shot[1])

	await _limp_shots(occupant)

	# The Occupant, close, in the lit 3rd-floor corridor, then by torch in 203.
	if _wanted("occupant_lit"):
		occupant.seen_by(Occupant.Seen.EVERYONE)
		occupant.appear(Vector3(9.0, 9.0, -0.8), Vector3(6.6, 9.0, -0.8))
		occupant.act(Occupant.State.MANIFEST, &"captures")
		await _stand(Vector3(6.6, 9.0, -0.8), occupant.global_position + Vector3.UP * 1.3)
		await _seconds(1.5)
		await _take("occupant_lit", "The Occupant close, under a corridor lamp (MANIFEST)")
		occupant.vanish()
	_player.flashlight.set_on(true, false)
	if _wanted("maya_landing") or _wanted("maya_approach"):
		var landing := (_level.get_node("Building/Investigation/Marks/MayaLanding") as Node3D).global_position
		await _stand(Vector3(2.3, 8.31, -2.9), landing + Vector3.UP * 1.33)
		GameState.set_flag(StoryFlags.MAYA_LANDING)
		await maya.visibility_changed
		await _seconds(1.65)
		if _wanted("maya_approach"):
			_save("maya_approach", "S5: hair and one eye round the stair wall")
		await _seconds(2.9)
		if _wanted("maya_landing"):
			_save("maya_landing", "Maya's grin, only her head visible")
		while not GameState.has_flag(StoryFlags.MAYA_LANDING_SEEN):
			await GameState.flag_changed

	await _reworked_scares(occupant)
	await _hud_words()

	GameState.set_flag(StoryFlags.POWER_OUT)
	await _seconds(0.5)
	# The Occupant by torch in the dark 3rd-floor corridor: coming, and close.
	if _wanted("occupant_torch"):
		occupant.appear(Vector3(12.0, 9.0, -0.8), Vector3(6.6, 9.0, -0.8))
		occupant.act(Occupant.State.PURSUE, &"captures")
		occupant.play(&"Walk")
		await _stand(Vector3(6.6, 9.0, -0.8), occupant.global_position + Vector3.UP * 1.3)
		await _seconds(1.2)
		await _take("occupant_torch", "The Occupant coming along the dark corridor at him, by torch (PURSUE)")
		occupant.vanish()
	if _wanted("occupant_face"):
		occupant.appear(Vector3(8.3, 9.0, -0.8), Vector3(6.6, 9.0, -0.8))
		occupant.act(Occupant.State.MANIFEST, &"captures")
		occupant.play(&"Idle")
		await _stand(Vector3(6.6, 9.0, -0.8), occupant.global_position + Vector3.UP * 1.45)
		await _seconds(1.5)
		await _take("occupant_face", "The Occupant at arm's length, by torch: its head hung over, its long hands")
		occupant.vanish()
	for shot in TORCH:
		if _wanted(shot[0]):
			await _stand(shot[2], shot[3])
			await _take(shot[0], shot[1])
	if _wanted("mannequin_waking"):
		var m := _level.get_node("Building/Investigation/Mannequins/Flood3") as Mannequin
		var plastic := (m.figure.find_child("Occupant_Body", true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		plastic.set_shader_parameter(&"blacken", 0.55)
		m.figure.stretch.amount = 0.5
		await _stand(Vector3(26.2, -4.0, -1.6), m.global_position + Vector3.UP * 1.3)
		await _seconds(0.8)
		await _take("mannequin_waking", "A mannequin in the flooded room waking: black down it from the head, its arms drawing out")
		m.reset()


## Its limp (owner, 21 Dec 2026: "it should walk sluggishly ... drag one of
## its legs"), seen side on in the street's lamplight, held at three moments of
## a step: the good leg striding out, the body fallen onto it with the bad leg
## left behind on its toes, and the bad leg hauled up after it.
func _limp_shots(occupant: Occupant) -> void:
	var anim := occupant.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for moment: Array in [["occupant_limp_stride", 0.16, "its good leg strides out"],
			["occupant_limp_fallen", 0.45, "fallen onto the good leg, the stiff one left behind on its toes"],
			["occupant_limp_drag", 0.8, "the stiff leg hauled up after it, scraping"]]:
		if not _wanted(moment[0]):
			continue
		occupant.seen_by(Occupant.Seen.EVERYONE)
		occupant.appear(Vector3(-9.0, -0.12, 61.2), Vector3(-9.0, -0.12, 70.0))     # walking across his view
		occupant.act(Occupant.State.STALK, &"captures")
		await _stand(Vector3(-5.0, -0.12, 61.2), Vector3(-9.0, 0.9, 61.2))
		anim.play(&"Walk")
		anim.seek(float(moment[1]), true)
		anim.pause()
		await _seconds(0.6)
		await _take(moment[0], "Its limp, side on under the street lamps: %s" % moment[2])
		anim.play()
		occupant.vanish()


## The scares reworked on 21 Dec 2026: 203's figure standing in the opened
## frosted door before it leaps; 407's spare key in a drawer.
func _reworked_scares(occupant: Occupant) -> void:
	if _wanted("occupant_203_doorway"):
		var frosted := _level.get_node("Building/Flats/Flat203/BedroomDoor") as SlidingDoor
		frosted.slide(true, 0.05)
		var shape := (_level.get_node("Building/Investigation/Marks/Shape203") as Node3D).global_position
		var feet := Vector3(13.6, 6.0, 4.8)
		occupant.seen_by(Occupant.Seen.EVERYONE)
		occupant.appear(shape, feet)
		occupant.act(Occupant.State.MANIFEST, &"captures")
		occupant.play(&"Idle")
		await _stand(feet, shape + Vector3.UP * 1.3)
		await _seconds(1.5)
		await _take("occupant_203_doorway", "203: the frosted door banged open, it stands there on its good leg, head hung over, before it leaps")
		occupant.vanish()
		frosted.slide(false, 0.05)
	if _wanted("occupant_303_ceiling"):
		var chain := _level.get_node("FlatsChain") as FlatsChain
		var place := (_level.get_node("Building/Investigation/Marks/EighthPlace303") as Node3D)
		var seat := place.global_position
		_player.global_position = seat
		_player.rotation.y = place.global_rotation.y
		_player.head.position.y -= 0.72
		await _frames(5)
		var cam := _player.camera.global_position
		var eyes := FlatsChain.hang_eyes_303(cam, _player.global_basis, seat.y + 2.6)
		chain._hang_303(eyes, cam)
		_player.look_toward(eyes, 0.0)
		await _seconds(1.2)
		await _take("occupant_303_ceiling", "303, sat in the empty place: it hangs head down out of the stained ceiling, reaching for him")
		occupant.vanish()
		occupant.rotation = Vector3.ZERO
		_player.head.position.y += 0.72
		_player.head.rotation.x = 0.0
	if _wanted("tracks_303"):
		var tracks := WetFootprints.new()
		_level.add_child(tracks)
		var marks := _level.get_node("Building/Investigation/Marks")
		var path: Array[Vector3] = []
		for m: String in ["Prints303", "PrintsCorridor303", "PrintsCorridor305", "Prints305"]:
			path.append((marks.get_node(m) as Node3D).global_position)
		tracks.lay(path, 303, true)
		await _stand(Vector3(12.6, 9.0, -0.8), Vector3(16.0, 9.0, -0.8))
		await _seconds(0.6)
		await _take("tracks_303", "Its tracks along the 3rd-floor corridor, by torch: a bare left print, the drag of its stiff right foot")
		tracks.queue_free()
	if _wanted("key_in_desk"):
		var desk := _level.get_node("Building/Flats/Flat305/Furniture/Desk") as OpenableParts
		var key := desk.find_child("SpareKey307", true, false) as PickupItem
		desk.open_part("DrawerL1" if desk.part_named("DrawerL1").pickup == key else "DrawerL2")
		await _seconds(0.6)
		await _stand(Vector3(18.95, 9.0, 2.12), key.global_position)
		await _seconds(0.6)
		await _take("key_in_desk", "407's spare key inside the open desk drawer, by torch")


## The HUD's words over the lit lobby wall and in the dark: the controls card,
## a hint with keys, a subtitle on two lines, a prompt, the objectives, a
## paper looked at (every one must sit inside its plate).
func _hud_words() -> void:
	if not (_wanted("hud_lit") or _wanted("hud_dark") or _wanted("hud_paper") or _wanted("sign_read")):
		return
	var long_hint := "Run ({sprint}). Hide: an almirah or the drum ({interact})."
	var card := "{move_forward}{move_left}{move_back}{move_right} Move      Hold {sprint} Run      Mouse  Look\n{interact} Interact      {phone} Phone      {flashlight} Light"
	for pass_: Array in [["hud_lit", Vector3(4.0, 0.0, 7.4), Vector3(9.0, 1.6, 7.6), card],
			["hud_dark", Vector3(9.5, 6.0, -0.8), Vector3(9.5, 6.4, 4.0), long_hint]]:
		if not _wanted(pass_[0]):
			continue
		await _stand(pass_[1], pass_[2])
		GameState.set_objective("Find where the water comes from")
		GameState.set_objective("Follow the knocks upstairs")
		Events.tutorial_prompt_shown.emit(InputHints.format(pass_[3]), 30.0)
		Events.interaction_prompt_changed.emit("Hide in the almirah")
		Events.subtitle_shown.emit("", "[On a cassette: a kitchen, a television in another room, and under it a voice saying something about the rain that will not stop]", 30.0)
		await _seconds(1.0)
		await _take(pass_[0], "The HUD's words: the card or a hint, a prompt, a long caption on two lines, the objectives")
		Events.tutorial_prompt_hidden.emit()
		Events.interaction_prompt_changed.emit("")
		Events.subtitles_cleared.emit()
	if _wanted("hud_paper"):
		await _stand(Vector3(4.0, 0.0, 7.4), Vector3(9.0, 1.6, 7.6))
		var log_item := load("res://story/items/caretaker_log.tres") as ItemData
		Events.inspect_started.emit(log_item)
		await _seconds(1.0)
		await _take("hud_paper", "A paper looked at: the caretaker's log, its Japanese and its English, over the lit lobby")
		Events.inspect_ended.emit(log_item)
	if _wanted("sign_read"):
		await _stand(Vector3(6.0, 0.0, 5.2), Vector3(6.3, 2.45, 8.2))
		await _seconds(1.5)
		await _take("sign_read", "Looking at 管理人室 over the caretaker's desk: what it says, in English")
	GameState.set_objective("")
	await _seconds(0.6)
