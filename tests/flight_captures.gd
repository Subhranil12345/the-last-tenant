extends "res://tests/phase1_captures.gd"
## The owner's list of 23 Dec 2026, by eye: Maya already at the stairs, the
## store and its duct, the legs past the louvre, the gates across the stairs, what 407's dead set shows him
## (the feed itself and the set), its face, where it blocks his way, the pursuit in the laundry duct (`crawl`), the attack
## outside the gate (`ending`) and his hand on a street dog (`petting`).
## Use `pursuit` for both chases in sequence, `flats` for room decor and
## `reading` for the bilingual notebook in the inspector. It renders:
##
##   Godot_console.exe --path . res://tests/flight_captures.tscn -- --stage=<name> [--only=tv,face,...]
##
## Writes docs/snapshots/flight/<stage>/. The whole of it as it moves:
## building_playthrough_test -- --from-save=corridor_4_clear --film=<folder>.

var _only: PackedStringArray = []


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	return "res://docs/snapshots/flight/%s/" % _stage


func _index_heading() -> String:
	return "# The peek, the vents, 407 and the way down: %s" % _stage


func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _tour() -> void:
	get_window().unfocusable = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var occupant := _level.get_node("Occupant") as Occupant
	for beat: String in ["Flight", "Room407", "StairsUp", "Nudges", "Descent"]:
		_level.get_node(beat).process_mode = Node.PROCESS_MODE_DISABLED
	_player.global_position = Vector3(2.3, 0.0, -0.8)
	if _want("lighting"):
		Settings.set_quality(Settings.Quality.HIGH)
		var physics_enabled := _player.is_physics_processing()
		_player.set_physics_process(false)
		_player.global_position = Vector3(35,-4,-2)
		var flood := _level.get_node("Building/FloodRoom") as FloodRoom
		var unit := _level.get_node("Building/Investigation/Generator") as GeneratorSet
		unit._set_lamp(true)
		await _shot("water", "At the generator", Vector3(36.3,-2.45,-.57), Vector3(41,-3.5,-2.2), true)
		await _shot("column", "Wet post", Vector3(37.41,-2.53,-4.63), Vector3(39,-3.28,-5), true)
		await _shot("lantern_pool", "Lantern on water", Vector3(38.3,-2.63,-4.9), Vector3(40.6,-3.63,-3.77), false)
		assert(flood._reflection and flood._reflection.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
		flood.ripple(Vector3(39.7,-3.7,-4.07), 1.0)
		await _shot("ripple", "Ripples", Vector3(38.5,-3,-4.59),Vector3(39.95,-3.7,-4.0),true)
		_player.global_position = Vector3(2.3,0,-.8)
		unit._set_lamp(GameState.has_flag(StoryFlags.GENERATOR_RUNNING))
		await _frames(2)
		assert(flood._reflection.render_target_update_mode == SubViewport.UPDATE_DISABLED)
		_player.set_physics_process(physics_enabled)
	if _want("weathering"):
		await _shot("door_trim", "403 door", Vector3(13.42,10.42,1.85),Vector3(13.81,10.14,.12),true)
		await _shot("sill_decay", "203 sill", Vector3(10.73,4.45,6.26),Vector3(10.04,4.47,8.04),true)
		await _shot("damp", "Damp corridor", Vector3(12.22,7.52,-1.12),Vector3(15.4,7.14,.12),true)
		await _shot("worn_floor", "403 floor", Vector3(13.53,10.24,6.83),Vector3(14.2,9.02,7.78),true)
	if _want("vehicles"):
		await _shot("scooter", "Scooter", Vector3(-.54,1.22,61.02), Vector3(1,.59,59.75), true)
		await _shot("bike", "Motorbike", Vector3(-12.67,1.3,61.18), Vector3(-14,.63,62.7), true)
		await _shot("car", "West car", Vector3(-27,1.44,19.91), Vector3(-30,.78,22.1), true)
		await _shot("city", "Bicycle", Vector3(2.53,1.29,11.8), Vector3(.85,.55,13.07), true)
	if _want("caretaker"):
		_player.global_position = Vector3(6, 0, 8.25)
		await _shot("caretaker", "Caretaker desk", Vector3(6.05, 1.57, 8.25), Vector3(6.23, 0.85, 7.05), true)
	if _want("lift_floor"):
		_player.global_position = Vector3(6, 0, 4)
		await _shot("approach", "1F landing from the hall", Vector3(4.2, 1.57, -0.74), Vector3(1.45, 0.0, -0.84), true)
		await _shot("sill", "Lift threshold", Vector3(1.56, 1.57, -0.94), Vector3(0.22, 0.0, -0.8), true)
		await _shot("reverse", "1F landing from the lift", Vector3(0.45, 1.57, -0.76), Vector3(3.2, 0.0, -0.65), true)
		await _shot("lobby", "Lobby to lift", Vector3(3.85, 1.57, 2.1), Vector3(3.45, 0.0, -0.82), true)
	if _want("peek"):
		var corner := (_level.get_node("Building/Investigation/Marks/MayaPeek") as Node3D).global_position
		(_level.get_node("Building/StairGates/Gate_3F") as StairGate).open(true)      # as the knocks leave it
		maya.lurk(corner, Vector3(0.8, 7.62, -1.0), Vector3.LEFT)
		await _wait(0.5)
		await _shot("peek_corridor", "As he turns the corner to the stairs on 3F", Vector3(1.7, 7.6, -0.75), corner + Vector3.UP * 0.9, true)
		await _shot("peek_foot", "At the foot of the flight", Vector3(0.8, 7.6, -1.0), corner + Vector3.UP * 1.3, true)
		await _shot("peek_near", "Half way up", Vector3(0.6, 8.4, -2.5), corner + Vector3.UP * 1.4, true)
		await maya.grin(0.3, 0.7)
		await _shot("peek_grin", "Looked at, she smiles a little", Vector3(0.6, 8.4, -2.5), corner + Vector3.UP * 1.4, true)
		maya.vanish()
	if _want("vents"):
		await _shot("vent_bay", "The grating in the repair bay's wall", Vector3(14.3, 7.5, -3.0), Vector3(16.15, 6.5, -3.9), true)
		await _shot("vent_hatch", "The grating in its floor", Vector3(13.4, 7.6, -3.6), Vector3(14.9, 6.0, -4.9), true)
		(_level.get_node("Building/Vents/BayGrille") as Vent).open(true)
		(_level.get_node("Building/Vents/BayHatch") as Vent).open(true)
		await _wait(0.2)
		await _shot("vent_open", "Both off", Vector3(13.6, 7.6, -3.3), Vector3(15.6, 6.1, -4.5), true)
		await _shot("duct", "In the duct, on hands and knees", Vector3(16.6, 6.55, -3.9), Vector3(17.4, 6.5, -3.0), true)
		(_level.get_node("Building/Vents/StoreGrille") as Vent).open(true)
		await _shot("store", "The store that reads 306", Vector3(18.7, 7.6, -2.3), Vector3(20.8, 6.7, -4.7), true)
		await _shot("store_shelf", "Its shelves, and the fuse", Vector3(20.3, 7.5, -3.6), (_level.get_node("Building/Store306/StairFuse") as Node3D).global_position, true)
	if _want("louvre"):
		occupant.appear(StairsUp.LOUVRE_STOP, StairsUp.BAY_DOOR)
		await _wait(0.5)
		await _shot("louvre", "Through the louvre: its legs", Vector3(17.6, 6.55, -2.45), Vector3(17.6, 6.4, -0.7), true)
		await _shot("louvre_near", "Nearer", Vector3(17.6, 6.45, -1.95), Vector3(17.6, 6.38, -0.7), true)
		occupant.vanish()
	if _want("gates"):
		await _gates()
	if _want("notes"):
		for note: PaperNote in _level.get_node("Building/Investigation/Notes").get_children():
			await _shot(String(note.name).to_snake_case(), "A clue on a wall", note.global_position + note.global_basis.z * 0.75 + Vector3.UP * 0.1,
				note.global_position, true)
	if _want("tv"):
		await _tv(maya)
	if _want("face"):
		await _face(occupant)
	if _want("ways"):
		await _ways(occupant)
	if _want("doorway"):
		var flight := _level.get_node("Flight") as Flight
		flight.process_mode = Node.PROCESS_MODE_INHERIT
		flight.set_physics_process(false)
		(_level.get_node("Building/Doors/Door_307") as Door).stand_open()
		_player.global_position = Vector3(22.6, 9.02, -0.8)
		_player.rotation.y = PI / 2
		_player.flashlight.set_on(true, false)
		_through_his_eyes(true)
		flight._comes_out()
		await _wait(1.4)
		await RenderingServer.frame_post_draw
		_save("peek407", "Maya in the doorway")
		await _wait(2.1)
		await RenderingServer.frame_post_draw
		_save("out407", "Maya in the hall")
		await _wait(1.0)
		occupant.vanish()
		_through_his_eyes(false)
	if _want("pursuit"):
		var start := Vector3(24.9, 9.0, -0.8)
		occupant.appear(start, Vector3(19, 9, -0.8))
		occupant.act(Occupant.State.PURSUE, &"flight")
		occupant.crawl_as_maya()
		await _shot("pursuit", "Maya at 407", Vector3(19.6, 10.4, -0.83), Vector3(24, 9.25, -0.8), true)
		var crossing := create_tween()
		crossing.tween_property(occupant, "global_position", Vector3(20.96, 9.0, -0.8), 1.65)
		await _wait(1.52)
		await RenderingServer.frame_post_draw
		_save("pursuit_near", "The last reach")
		await crossing.finished
		occupant.vanish()
		await _crawl(occupant)
		_player.crawl(false, 0.0)
	if _want("details"):
		_player.global_position = Vector3(13, 6, 3)
		await _shot("cooker", "303 cooker", Vector3(10.42,7.52,2.36), Vector3(9.55,6.93,2.75), true)
		await _shot("sill", "Slippers", Vector3(12.82,6.94,2.04), Vector3(12.98,6.03,1.37), true)
		await _shot("bicycles", "Inside the gate", Vector3(1.42,1.59,12.5),Vector3(.9,1.49,14),true)
		await _shot("lantern", "Plinth", Vector3(39.65,-2.93,-3.43), Vector3(40.6,-3.44,-3.75), false)
		var gen := _level.get_node("Building/Investigation/Generator") as GeneratorSet
		gen._set_lamp(true)
		await _shot("pendant", "Work light", Vector3(41.61,-1.76,-1.68), Vector3(42.8,-1,-2), false)
	if _want("diesel"):
		var unit := _level.get_node("Building/Investigation/Generator") as GeneratorSet
		await _shot("approach", "Diesel platform", Vector3(38.43,-2.44,-.51), Vector3(42.45,-3,-2), true)
		await _shot("wheel", "Fuel", Vector3(40.52,-2.57,-1.39), Vector3(41.5,-3,-1.8), true)
		await _shot("switch", "Panel", Vector3(43,-2.38,-.51), Vector3(43.2,-2.7,-1.4), true)
		unit._on_valve(_player)
		await unit._on_switch(_player)
		await get_tree().create_timer(1.0).timeout
		await _shot("meters", "Running panel", Vector3(43,-2.38,-.51), Vector3(43.2,-2.7,-1.4), true)
		await _shot("running", "Diesel", Vector3(39.86,-2.36,.86), Vector3(42.72,-2.94,-2), false)
		await _shot("slab", "Drainage and plinth", Vector3(40.22,-1.93,0.19), Vector3(41.8,-3.34,-.94), true)
	if _want("flats"):
		await _shot("bedroom", "203", Vector3(11.35, 4.55, 4.86), Vector3(10.3, 4.15, 8.1), true)
		await _shot("hall", "Inside 403", Vector3(12.7, 10.53, 3.47), Vector3(13.8, 10.4, 0.4), true)
		await _shot("chairs", "The empty place", Vector3(13.86, 10.46, 4.48), Vector3(12, 10, 7.7), true)
		await _shot("flat407", "407", Vector3(25.4, 10.58, 1.48), Vector3(22.2, 9.9, 2.41), true)
		for n in [203, 303, 403, 407]:
			var diary := _level.get_node("Apartments/Room%d/Notebook" % n) as ExamineItem
			await _shot("diary_%d" % n, "The notebook", diary.global_position + Vector3(-0.98, 0.5, 0.57), diary.global_position, true)
	if _want("reading"):
		var book := _level.get_node("Apartments/Room403/Notebook") as ExamineItem
		_player.global_position = Vector3(13.7, 9.02, 1.59)
		_player.camera.current = true
		_player.flashlight.set_on(true, false)
		await _player.look_toward(book.global_position, 0.3)
		book._on_interacted(_player)
		await _wait(0.7)
		await RenderingServer.frame_post_draw
		_save("reading", "The chair room notebook")
		_player.inspector.close()
		await _wait(0.4)
		_cam.current = true
	if _want("ending"):
		await _ending()
	if _want("petting"):
		await _petting()
	if _want("crawl"):
		occupant.appear(Vector3(24, 9, -0.8), Vector3(19, 9, -0.8))
		occupant.act(Occupant.State.PURSUE, &"flight")
		occupant.crawl_as_maya()
		await _shot("corridor", "The double at 407", Vector3(21.5, 10.45, -0.72), Vector3(24, 9.45, -0.8), true)
		occupant.vanish()
		await _crawl(occupant)


func _gates() -> void:
	for label: String in ["Gate_2F", "Gate_3F"]:
		var gate := _level.get_node("Building/StairGates/" + label) as StairGate
		var on := label.to_lower()
		var at := gate.global_position
		await _shot(on + "_shut", "Up the stairs from here: shut", at + Vector3(1.5, 1.6, 1.35), at + Vector3(0.7, 1.4, 0.0), true)
		await _shot(on + "_near", "Its notice and its padlock", at + Vector3(0.95, 1.6, 0.85), at + Vector3(1.0, 1.25, 0.0), true)
		gate.open(true)
		await _wait(0.2)
		await _shot(on + "_open", "Found open", at + Vector3(1.5, 1.6, 1.35), at + Vector3(0.6, 0.9, 0.0), true)
		await _shot(on + "_floor", "What hung on it", at + Vector3(0.9, 1.6, 1.1), at + Vector3(1.05, 0.0, 0.28), true)


func _tv(maya: MayaGhost) -> void:
	var tv := _level.get_node("Building/Props/TV") as HauntedTV
	var apparition := _level.get_node("Apparition") as Occupant
	(_player.get_node("Body") as Node3D).visible = false
	GameState.set_flag(StoryFlags.POWER_OUT)
	tv.set_on(true, false)
	await _wait(0.8)
	var lamp := Room407.make_lamp()
	tv.feed_camera().add_child(lamp)
	tv.show_feed(600.0, 1.0)
	maya.appear(Room407.SHE_STANDS, Room407.SHE_STANDS + Vector3.LEFT)
	maya.play(&"Talk")
	apparition.appear(Room407.IT_STANDS, tv.global_position)
	InvestigationBeat.show_to(apparition, CameraLayers.bit(CameraLayers.BODY))
	var near := tv.screen_middle() + tv.global_basis.z * 0.5
	for which: StringName in Room407.PICTURES:
		Room407.point(tv.feed_camera(), lamp, which)
		await _wait(0.7)
		tv.feed_camera().get_viewport().get_texture().get_image().save_jpg(_out + "feed_%s.jpg" % which, 0.9)
		await _shot("tv_%s" % which, "What the set shows him: %s" % which, near, tv.screen_middle(), false)
	tv.set_on(false, false)
	maya.vanish()
	apparition.vanish()
	lamp.queue_free()


func _face(occupant: Occupant) -> void:
	_player.global_position = Vector3(22.45, 9.0, 1.65)
	_player.rotation.y = PI / 2.0
	_player.flashlight.set_on(false, false)
	GameState.set_flag(StoryFlags.POWER_OUT)
	var room := _level.get_node("Room407") as Room407
	room.process_mode = Node.PROCESS_MODE_INHERIT
	_cam.current = false
	_player.camera.current = true
	await _wait(0.6)
	room._at_his_face()
	while not occupant.visible:
		await get_tree().process_frame
	for i in 14:
		await RenderingServer.frame_post_draw
		_save("face_%02d" % i, "The scare, every tenth of a second")
		await _wait(0.07)
	await _wait(1.0)
	_player.camera.current = false
	_cam.current = true
	Events.screen_fade_requested.emit(false, 0.0)


## From the lit window to waking by the register, through his own eyes.
func _ending() -> void:
	GameState.set_flag(StoryFlags.POWER_OUT)
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	var way := _level.get_node("WayOut") as WayOut
	(_level.get_node("WayIn") as WayIn).resume()
	(way.doors.get_node("Gate_Compound") as Door).stand_open()
	_player.crawl(false, 0.0)
	_player.head.rotation.x = 0.0
	_player.global_position = Vector3(3.5, 0.02, 15.7)
	_player.rotation.y = PI
	_player.flashlight.set_on(true, false)
	_through_his_eyes(true)
	# This sequence depends on the HUD's blackouts and captions.
	(get_node("/root/UI/HUD") as CanvasItem).visible = true
	for phase in [WayOut.Echo.ROAD, WayOut.Echo.RECOGNITION, WayOut.Echo.YARD]:
		while way.echo < phase:
			await get_tree().process_frame
		await _wait(2.15 if phase == WayOut.Echo.YARD else 1.2)
		await RenderingServer.frame_post_draw
		_save("echo_%s" % phase, "The footsteps return")
	while way.stage == WayOut.Stage.STREET:
		if way.window_glow.visible and way.stage == WayOut.Stage.STREET:
			await _wait(1.6)
			await RenderingServer.frame_post_draw
			_save("ending_window_%d" % (Time.get_ticks_msec() / 1000), "407's window, from outside the gate")
		await get_tree().process_frame
	var shot := 0
	while way.stage != WayOut.Stage.ROOM and shot < 80:
		await RenderingServer.frame_post_draw
		_save("ending_%02d" % shot, "The attack and the waking, every sixth of a second")
		shot += 1
		await _wait(0.15 if way.stage == WayOut.Stage.ATTACK else 0.4)
	await RenderingServer.frame_post_draw
	_save("ending_register", "The register in front of him")
	_player.inspector.open(way.register.item)
	await _wait(1.0)
	await RenderingServer.frame_post_draw
	_save("ending_register_read", "In his hands")
	_player.inspector.close()
	_through_his_eyes(false)


## On the street outside the gate, by his torch and the street lamps: a dog of
## its own that stands facing him (the street's are on their rounds).
## Use the same turn, phone light, camera height and crawl as the playable shaft.
func _crawl(occupant: Occupant) -> void:
	var flight := _level.get_node("Flight") as Flight
	flight.process_mode = Node.PROCESS_MODE_INHERIT
	flight.set_physics_process(false)
	flight.stage = Flight.Stage.DUCT
	_player.crawl(true, 0.0)
	_player.global_position = Vector3(13.55, 3.14, -4.9)
	_player.rotation.y = PI / 2.0
	_player.head.rotation.x = 0.0
	_player.flashlight.set_on(true, false)
	_through_his_eyes(true)
	await _wait(0.45)
	flight._drops_in()
	await _wait(1.0)
	await RenderingServer.frame_post_draw
	_save("crawl_landing", "Looking back at the foot of the shaft")
	await _wait(0.72)
	await RenderingServer.frame_post_draw
	_save("crawl_near", "It crawls toward him before he turns back")
	await _wait(0.9)
	occupant.vanish()
	_through_his_eyes(false)


func _petting() -> void:
	_player.global_position = Vector3(6.5, 0.02, 17.2)
	_player.rotation.y = -PI / 2.0
	Input.action_press(&"creep")
	_through_his_eyes(true)
	_player.flashlight.set_on(true, false)
	await _wait(1.2)
	var dog := preload("res://props/dog/street_dog.tscn").instantiate() as StreetDog
	_level.add_child(dog)
	dog.global_position = _player.global_position + Vector3(1.4, 0.0, 0.0)
	dog.rotation.y = PI / 2.0
	await _wait(0.3)
	await _player.look_toward(dog.global_position + Vector3.UP * 0.48, 0.0)
	await _wait(0.1)
	_player.interactor.try_interact(_player)
	Input.action_release(&"creep")
	for i in 28:
		await RenderingServer.frame_post_draw
		_save("petting_%02d" % i, "His hand on the dog's head, every eighth of a second")
		await _wait(0.12)
	_through_his_eyes(false)


func _through_his_eyes(on: bool) -> void:
	_cam.current = not on
	_player.camera.current = on
	(get_node("/root/UI/HUD") as CanvasItem).visible = not on


func _ways(occupant: Occupant) -> void:
	GameState.set_flag(StoryFlags.POWER_OUT)
	occupant.appear(Flight.BLOCKS_STAIRS, Vector3(2.3, 6.0, 0.0))
	await _wait(0.4)
	await _shot("way_stairs", "On the next flight down", Vector3(1.6, 7.6, -0.7), Flight.BLOCKS_STAIRS + Vector3.UP * 1.1, true)
	occupant.appear(Flight.BLOCKS_BAY, Vector3(13.0, 6.0, -3.0))
	await _wait(0.4)
	await _shot("way_bay", "In the bay's other doorway", Vector3(13.6, 7.6, -3.3), Flight.BLOCKS_BAY + Vector3.UP * 1.1, true)
	occupant.appear(Flight.BLOCKS_LANE, Vector3(11.5, 3.0, -4.2))
	await _wait(0.4)
	await _shot("way_lane", "In the laundry's nearer lane", Vector3(11.8, 4.6, -4.0), Flight.BLOCKS_LANE + Vector3.UP * 1.1, true)
	occupant.vanish()


func _wait(duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout
