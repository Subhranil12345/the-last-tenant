extends Node3D
## Camera tour of Part I for progress reports: a fixed list of shots of what
## has been built, saved as PNGs with an index of captions. Not part of the
## test runner; it renders, so it needs a window (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/snapshot_tour.tscn -- --out=<folder>
##
## Default folder: docs/snapshots/<today>/.

const LEVEL := preload("res://levels/part1/part1.tscn")
const ROAD_Y := -0.15

var _level: Node3D
var _player: Player
var _cam: Camera3D
var _torch: SpotLight3D
var _out: String
var _index: PackedStringArray = []
var _count: int = 0


func _ready() -> void:
	_out = ProjectSettings.globalize_path(_default_out())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(_out)
	_level = LEVEL.instantiate() as Node3D
	(_level.get_node("Arrival") as Arrival).autostart = false
	add_child(_level)
	_player = _level.get_node("Player")
	_player.global_position = Vector3(-30.0, ROAD_Y + 0.05, 61.2)     # out of every shot and trigger
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.far = 400.0
	add_child(_cam)
	_torch = SpotLight3D.new()
	_torch.spot_range = 22.0
	_torch.spot_angle = 38.0
	_torch.light_energy = 2.2
	_torch.shadow_enabled = true
	_cam.add_child(_torch)
	_cam.current = true
	await _frames(30)
	await _tour()
	_write_index()
	get_tree().quit()


func _tour() -> void:
	# --- Scene 0: the street -------------------------------------------------
	await _shot("street_back_road", "Scene 0 start: the back road at night, where the stroll begins (sodium lights, overhead wiring, facades)",
		Vector3(-5, 1.5, 61.2), Vector3(-30, 2.0, 61.0), false)
	await _shot("street_main_road_building", "The main road: Shanti Niwas Apartments (Maya's building) behind its compound wall, name board by the gate",
		Vector3(10, 1.7, 22.5), Vector3(4, 4.5, 8), false)
	await _shot("street_trees", "Street trees: Poly Haven's CC0 jacaranda, made game-ready (leaf cards rendered from the real leaves)",
		Vector3(-9.5, 1.7, 21.0), Vector3(-3.6, 3.6, 12.0), false)
	for pair: Array in [["ParkedBike0", "motorcycle", "Commuter motorcycle, remodelled in Blender (laced wheels, finned engine, shocks)"],
			["ParkedScooter0", "scooter", "Step-through scooter, remodelled in Blender"],
			["ParkedToto0", "toto", "Toto (battery e-rickshaw), modelled in Blender"]]:
		var n := _level.get_node("Street/Props/" + String(pair[0])) as Node3D
		var fwd := n.global_basis.x.normalized()
		var size := 3.6 if pair[1] == "toto" else 2.6
		var target := n.global_position + Vector3.UP * 0.6
		var from := target
		for side: Vector3 in [n.global_basis.z.normalized(), -n.global_basis.z.normalized()]:
			from = n.global_position + side * size + fwd * size * 0.35 + Vector3.UP * 1.35
			if _clear(target + Vector3.UP * 0.4, from):
				break
		await _shot("vehicle_%s" % pair[1], String(pair[2]), from, target, true)
	# --- Scene 0: the phone ---------------------------------------------------
	await _phone_shots()
	# --- The building ---------------------------------------------------------
	await _shot("yard_gate", "Compound gate and yard: Maya's building's facade", Vector3(5.0, 1.65, 21.5), Vector3(4.0, 3.2, 8.4), false)
	await _shot("lobby", "Lobby: the watchman's desk and chair (CC0 Poly Haven), nobody at it", Vector3(3.6, 1.55, 4.2), Vector3(6.3, 0.55, 6.8), false)
	await _shot("lobby_lift", "Ground floor lift landing: collapsible gate and floor dial", Vector3(3.2, 1.6, -0.8), Vector3(-0.3, 1.3, -0.8), false)
	await _shot("corridor_1st", "1st floor corridor: warm yellow, lived-in, varnished panelled doors", Vector3(1.8, 4.6, -0.8), Vector3(27, 4.2, -0.8), false)
	await _shot("door_varnished", "Panelled flat door, varnished (ground and 1st floors), brass handle and peephole", Vector3(7.5, 4.55, -1.45), Vector3(7.5, 4.15, 0.0), true)
	await _shot("corridor_2nd", "2nd floor corridor: teal dado, damp, abandoned repairs", Vector3(1.8, 7.6, -0.8), Vector3(27, 7.2, -0.8), true)
	await _shot("corridor_3rd", "3rd floor corridor (the story floor): dark, grimy, dead tube lights, by torchlight", Vector3(1.8, 10.6, -0.8), Vector3(27, 10.2, -0.8), true)
	await _shot("door_peeling", "Panelled flat door with peeling paint (2nd to 4th floors), padlocked", Vector3(19.5, 10.55, -1.45), Vector3(19.5, 10.15, 0.0), true)
	var door_307 := _level.get_node("Building/Doors/Door_307") as Door
	door_307.locked = false
	door_307.open()
	await _frames(40)
	await _shot("flat307_door", "Flat 307, its door forced open", Vector3(25.5, 10.6, -1.35), Vector3(25.5, 10.0, 2.5), true)
	await _shot("flat307_tv", "307 front room: the haunted CRT TV on its table", Vector3(24.6, 10.5, 3.6), Vector3(21.25, 9.65, 1.65), true)
	await _shot("flat307_bedroom", "307 bedroom: the bare iron cot; the necklace lies partly under it", Vector3(22.6, 10.5, 5.0), Vector3(26.2, 9.2, 7.0), true)
	await _shot("necklace_floor", "Puja's necklace on the floor: gold cable chain, heart pendant (modelled in Blender)", Vector3(25.85, 9.38, 6.42), Vector3(26.08, 9.0, 6.76), true)
	GameState.set_flag(StoryFlags.BLOOD_TRAIL_REVEALED)
	await _frames(40)
	await _shot("blood_trail_corridor", "Scene 4: the blood trail, shown once he leaves 307 with the necklace, toward the lift", Vector3(25.5, 10.55, -0.5), Vector3(8.0, 9.2, -0.8), true)
	await _shot("blood_trail_lift", "The trail ends under the closed 3rd-floor lift gate: smear on the car floor, hand mark on the car gate", Vector3(2.4, 10.5, -0.75), Vector3(-0.6, 9.9, -0.8), true)
	await _shot("flat103", "Optional flat 103 (1st floor), open on the way up", Vector3(14.3, 4.6, 0.9), Vector3(10.0, 3.6, 6.0), true)
	await _shot("flat203", "Optional flat 203 (2nd floor): a repair left half done, standing water", Vector3(14.3, 7.6, 0.9), Vector3(10.0, 6.6, 6.0), true)
	await _shot("flat303", "Optional flat 303 (3rd floor): every seat in a ring", Vector3(14.3, 10.6, 0.9), Vector3(10.0, 9.6, 6.0), true)
	await _shot("flat305", "Optional flat 305 (3rd floor): someone lived here until lately", Vector3(20.3, 10.6, 0.9), Vector3(16.0, 9.6, 6.0), true)
	await _shot("stairs", "Dog-leg stairs between floors", Vector3(2.3, 4.7, -0.6), Vector3(0.7, 4.6, -4.6), true)
	await _shot("basement", "Basement corridor toward the generator room", Vector3(4.0, -1.4, -0.8), Vector3(21.0, -2.0, -1.0), true)
	await _necklace_inspect()


func _phone_shots() -> void:
	var phone := _level.get_node("Phone") as Phone
	var arrival := _level.get_node("Arrival") as Arrival
	_player.global_position = Vector3(11.0, ROAD_Y + 0.02, 40.0)    # the east lane, facing the main road
	_player.rotation.y = 0.0
	_player.camera.current = true
	await _frames(10)
	phone.receive(arrival.submission)
	await _frames(20)
	_save("phone_banner", "The anonymous tip arrives: buzz and banner with its first line")
	phone.open()
	await _seconds(1.6)
	_save("phone_typing", "Reading: her first bubble, then 'Puja is typing...' before each next one")
	Engine.time_scale = 4.0
	while phone.is_delivering():
		await _frames(1)
	Engine.time_scale = 1.0
	await _seconds(0.6)
	_save("phone_thread", "The whole message, then her shared location: 'Tap to open in Maps'")
	_save_screen(phone, "phone_screen_thread", "The phone's screen at full resolution: Puja's thread with the location card")
	phone.toggle_map()
	await _seconds(0.6)
	_save("phone_map", "The map: where he stands (blue), the walk by the roads, the pin on Shanti Niwas Apartments")
	_save_screen(phone, "phone_screen_map", "The phone's screen at full resolution: the map, route and distance")
	phone.close()
	await _seconds(0.8)
	_player.global_position = Vector3(-30.0, ROAD_Y + 0.05, 61.2)
	_cam.current = true
	await _frames(10)


func _necklace_inspect() -> void:
	var pickup := _level.get_node_or_null("Building/Props/Necklace") as Node3D
	if pickup == null:
		return                       # retired with the Puja story (tag part1-puja-story)
	_player.global_position = Vector3(25.2, 9.02, 6.3)
	var look := pickup.global_position - (_player.global_position + Vector3.UP * 1.6)
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.camera.current = true
	_player.flashlight.set_on(true, false)
	await _frames(10)
	pickup.get_node("Interactable").interact(_player)
	await _seconds(1.0)
	_save("necklace_inspect", "Picking up the necklace: the item inspector (engraving on the back still to be decided)")


func _shot(file: String, caption: String, from: Vector3, to: Vector3, torch: bool) -> void:
	_cam.current = true
	_cam.global_position = from
	_cam.look_at(to, Vector3.UP)
	_torch.visible = torch
	await _frames(14)
	_save(file, caption)


## The phone's own screen (its offscreen viewport), at its full resolution.
func _save_screen(phone: Phone, file: String, caption: String) -> void:
	_count += 1
	var name := "%02d_%s.png" % [_count, file]
	(phone.get_node("ScreenViewport") as SubViewport).get_texture().get_image().save_png(_out + name)
	_index.append("| %s | %s |" % [name, caption])


## No collision between a and b (a camera spot is not inside a wall).
func _clear(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b)
	query.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _save(file: String, caption: String) -> void:
	_count += 1
	var name := "%02d_%s.png" % [_count, file]
	get_viewport().get_texture().get_image().save_png(_out + name)
	_index.append("| %s | %s |" % [name, caption])


## Where the PNGs go when no --out= is given.
func _default_out() -> String:
	return "res://docs/snapshots/%s/" % Time.get_date_string_from_system()


## Title and first paragraph of the folder's README.md.
func _index_heading() -> String:
	return ("# The Last Tenant: snapshots, %s\n\n" % Time.get_date_string_from_system()
		+ "In-game captures (Godot 4.7, 1600 x 900) taken by tests/snapshot_tour.tscn. "
		+ "Placeholder art and greybox remain in places; night lighting is the game's own.")


func _write_index() -> void:
	var f := FileAccess.open(_out + "README.md", FileAccess.WRITE)
	f.store_string(_index_heading() + "\n\n| File | What it shows |\n|---|---|\n" + "\n".join(_index) + "\n")
	f.close()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout
