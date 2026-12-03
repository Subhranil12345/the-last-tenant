extends "res://tests/phase1_captures.gd"
## Fixed viewpoints for the trees-and-signs fix (owner, 3 Dec 2026: the trees
## don't look nice, the leaves should move in the wind, and the painted signs
## glow when they should not). Same routine as Phase 1: the same cameras before
## and after, so the two sets compare frame for frame. It renders, so it needs
## a window (no --headless):
##
##   Godot_console.exe --path . --resolution 1600x900 res://tests/trees_signs_captures.tscn -- --stage=before
##
## Writes docs/snapshots/trees_signs/<stage>/. Stills cannot show wind; the
## motion is checked by tests/street_test.gd (the canopy shader moves the
## leaves) and by a recorded clip.


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/trees_signs/%s/" % _stage


func _index_heading() -> String:
	return ("# Trees and signs: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Fixed viewpoints taken by tests/trees_signs_captures.tscn (Godot 4.7, 1600 x 900). The same file "
		+ "name in another stage's folder is the same camera. Building lamps on unless the caption says "
		+ "\"power out\".")


func _tour() -> void:
	# --clip: just hold the camera on the west crown for 6 s, for a clip of the
	# wind (run with --write-movie <folder>/f.png --fixed-fps 15).
	if OS.get_cmdline_user_args().has("--clip"):
		_cam.global_position = Vector3(-1.0, 1.65, 16.5)
		_cam.look_at(Vector3(-3.0, 4.2, 12.5), Vector3.UP)
		_torch.visible = true
		await get_tree().create_timer(6.0).timeout
		return
	# --- Trees ----------------------------------------------------------------
	await _shot("t_street_trees", "Trees. The west yard tree from the main road (the progress-report view)",
		Vector3(-9.5, 1.7, 21.0), Vector3(-3.6, 3.6, 12.0), false)
	await _shot("t_tree_west_pavement", "Trees. The west yard tree from the pavement outside Shanti Niwas, looking up into the crown",
		Vector3(-0.5, 1.65, 17.5), Vector3(-3.6, 4.8, 12.0), false)
	await _shot("t_tree_east", "Trees. The east yard tree from the main road",
		Vector3(23.5, 1.7, 20.0), Vector3(30.2, 3.6, 12.0), false)
	await _shot("t_frontage", "Trees. The frontage from the main road (both yard trees in the distance)",
		Vector3(10.0, 1.7, 22.5), Vector3(4.0, 4.5, 8.0), false)
	await _shot("t_tree_torch", "Trees. The west tree's lower crown by torchlight, from the pavement",
		Vector3(-1.0, 1.65, 16.5), Vector3(-3.0, 3.2, 12.5), true)
	# --- Street signs ---------------------------------------------------------
	await _shot("g_nameboard", "Signs. The Shanti Niwas name board on the compound wall",
		Vector3(6.0, 1.65, 19.5), Vector3(6.0, 1.4, 14.2), false)
	await _sign_shot("Street/Signs/ColonyGateMain", "g_colony_gate", "Signs. The colony gate's notice (GATE CLOSED 11 PM - 5 AM)", 3.5)
	await _sign_shot("Street/Signs/RoadClosedMain", "g_road_closed", "Signs. The roadworks board (ROAD CLOSED)", 4.0)
	var shop := _first_shop_sign()
	if shop:
		await _sign_shot(String(_level.get_path_to(shop)), "g_shop_sign", "Signs. A shop's signboard over its shutter (shut for the night)", 5.0)
	# --- Building signs, lamps on ---------------------------------------------
	await _shot("g_lift_G", "Signs. Ground-floor lift landing: the painted floor letter G beside the lift gate",
		Vector3(2.4, 1.65, -0.4), Vector3(0.01, 1.6, -0.3), false)
	await _shot("g_corridor_1st", "Signs. 1st-floor corridor: the flat numbers painted over the doors (lamps on)",
		Vector3(1.8, 4.6, -0.8), Vector3(27.0, 4.6, -0.8), false)
	await _shot("g_door_101", "Signs. Flat number 101 over its door",
		Vector3(7.5, 4.9, -1.45), Vector3(7.5, 5.3, 0.0), false)
	# --- Building signs, power out (as played) --------------------------------
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _frames(30)
	await _shot("p_lift_3rd", "Signs, power out (torch). 3rd-floor lift landing: the floor number 3",
		Vector3(2.4, 10.65, -0.4), Vector3(0.01, 10.6, -0.3), true)
	await _shot("p_corridor_3rd", "Signs, power out (torch). 3rd-floor corridor: the flat numbers down the corridor",
		Vector3(1.8, 10.6, -0.8), Vector3(27.0, 10.5, -0.8), true)
	await _shot("p_corridor_3rd_dark", "Signs, power out, torch pointed at the floor: what still shows in the dark",
		Vector3(1.8, 10.6, -0.8), Vector3(6.0, 9.0, -0.8), true)
	await _shot("p_generator_room", "Signs, power out (torch). Basement: the GENERATOR ROOM sign over its door",
		Vector3(17.5, -1.4, -2.0), Vector3(21.0, -0.9, -2.0), true)
	# --- Wind: the same camera, a second apart --------------------------------
	await _wind_pair()


## Two frames of the west tree's crown by torchlight, 1.2 s apart, and how much
## of the picture moved between them (a still can't show wind; this measures it).
func _wind_pair() -> void:
	var from := Vector3(-1.0, 1.65, 16.5)
	var to := Vector3(-3.0, 4.2, 12.5)
	await _shot("w_wind_a", "Wind. The west crown by torchlight (frame A)", from, to, true)
	var a := get_viewport().get_texture().get_image()
	await get_tree().create_timer(1.2).timeout
	await _shot("w_wind_b", "Wind. The same camera 1.2 s later (frame B)", from, to, true)
	var b := get_viewport().get_texture().get_image()
	var share := _moved(a, b)
	print("WIND: %.1f%% of the crown's pixels changed in 1.2 s" % share)
	_index.append("| (A vs B) | Wind: %.1f%% of the upper half's pixels changed between A and B |" % share)
	# Control: the same pair with the wind stilled (anything else that moves
	# on its own, a flickering lamp say, would show here too).
	var materials: Array[ShaderMaterial] = []
	for path in ["tree_leaf_cards", "jacaranda_tree_branches", "jacaranda_tree_trunk"]:
		var m := load("res://assets/materials/kit/%s.tres" % path) as ShaderMaterial
		if m:
			materials.append(m)
			m.set_shader_parameter(&"wind_strength", 0.0)
	await _frames(4)
	a = get_viewport().get_texture().get_image()
	await get_tree().create_timer(1.2).timeout
	b = get_viewport().get_texture().get_image()
	var still := _moved(a, b)
	print("WIND: control, wind stilled: %.1f%%" % still)
	_index.append("| (control) | Wind stilled: %.1f%% of the same pixels changed in 1.2 s |" % still)
	for m in materials:
		m.set_shader_parameter(&"wind_strength", 1.0)


## Percentage of the upper half's pixels (the crown) that differ between two frames.
func _moved(a: Image, b: Image) -> float:
	var changed := 0
	var total := 0
	for y in range(0, a.get_height() / 2, 4):         # the upper half: the crown
		for x in range(0, a.get_width(), 4):
			total += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.03:
				changed += 1
	return 100.0 * changed / maxf(total, 1.0)


## A camera square in front of a Label3D (its readable face is +Z).
func _sign_shot(path: String, file: String, caption: String, distance: float) -> void:
	var sign := _level.get_node(path) as Node3D
	var front := sign.global_basis.z.normalized()
	var target := sign.global_position
	var from := target + front * distance
	from.y = maxf(1.65, target.y - 0.4)
	await _shot(file, caption, from, target, false)


func _first_shop_sign() -> Label3D:
	for child in _level.get_node("Street/Signs").get_children():
		if child is Label3D and String(child.name).ends_with("_Sign"):
			return child
	return null
