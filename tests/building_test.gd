extends TestSuite
## Phase 1 building greybox: layout dimensions, collision, every stair flight
## the player can use, the locked upper gate, and the Scene 1-3 story chain.
##
##   Godot_console.exe --headless --path . res://tests/building_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")

var _level: Node3D
var _player: Player
var _space: PhysicsDirectSpaceState3D


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = LEVEL.instantiate()
	(_level.get_node("Prologue") as Prologue).autostart = false  # street prologue: own tests
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)
	_space = _level.get_world_3d().direct_space_state

	_test_collision_audit()
	_test_no_z_fighting()
	_test_spawn_is_clear()
	_test_dimensions()
	_test_door_layout()
	await _test_story_chain()      # first: walking the stairs would fire these triggers
	_test_opened_doors_collision()
	await _test_every_flight()
	await _test_upper_gate_blocks()

	finish()


func _test_collision_audit() -> void:
	var problems := CollisionAudit.run(_level)
	for problem in problems:
		print("        ", problem)
	check(problems.is_empty(), "collision audit: building collision matches visuals (%d problem(s))" % problems.size())


func _test_spawn_is_clear() -> void:
	var capsule := _player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.transform = capsule.global_transform
	query.exclude = [_player.get_rid()]
	var overlaps := _space.intersect_shape(query, 4)
	check(overlaps.is_empty(), "player does not spawn inside any geometry",
		str(overlaps.map(func(o: Dictionary) -> String: return str(_level.get_path_to(o.collider)))))


## After the story chain forced 307 open: every door's collision (as the
## physics engine has it) must still match where the door is drawn.
func _test_opened_doors_collision() -> void:
	var problems := CollisionAudit.run(_level.get_node("Building/Doors"))
	check(problems.is_empty(), "doors' collision matches their drawn position after opening", "; ".join(problems))


func _test_dimensions() -> void:
	# 3rd-floor corridor, between doors.
	var width := _gap(Vector3(11, 10, -0.8), Vector3.BACK, Vector3.FORWARD)
	check(absf(width - 1.6) < 0.005, "corridor is 1.6 m wide (%.3f)" % width)
	var height := _gap(Vector3(11, 10, -0.8), Vector3.UP, Vector3.DOWN)
	check(absf(height - 2.8) < 0.005, "corridor clear height is 2.8 m (%.3f)" % height)
	# Stair lane A on a flight (between the core west wall and the mid wall).
	var lane := _gap(Vector3(0.7, 4.0, -2.8), Vector3.RIGHT, Vector3.LEFT)
	check(absf(lane - 1.4) < 0.005, "stair flight is 1.4 m wide (%.3f)" % lane)
	var storey := _hit(Vector3(15, 10, -0.8), Vector3.DOWN).y - _hit(Vector3(15, 7, -0.8), Vector3.DOWN).y  # 3rd floor - 2nd floor
	check(absf(storey - 3.0) < 0.005, "floor-to-floor height is 3.0 m (%.3f)" % storey)


func _test_door_layout() -> void:
	var doors := _level.get_node("Building/Doors")
	var third := doors.get_children().filter(func(d: Node) -> bool: return String(d.name).begins_with("Door_3"))
	check(third.size() == 8, "8 flat doors on the 3rd floor (%d)" % third.size())
	var door_307 := doors.get_node("Door_307") as Door
	var furthest := 0.0
	for d: Node3D in third:
		furthest = maxf(furthest, d.global_position.x)
	check(is_equal_approx(door_307.global_position.x, furthest) and door_307.global_position.z > -0.5,
		"307 is the last door on the street side (x %.1f)" % door_307.global_position.x)
	check(door_307.breachable and door_307.locked, "307 is locked and can be forced")


func _test_story_chain() -> void:
	# "Find apartment 307" is set on arrival in the street (street/prologue tests).
	await seconds(1.2)
	var button := _level.get_node("Building/Props/LiftCallButton") as LiftCallButton
	var lobby_light := _level.get_node("Building/Lights/LobbyLight") as PoweredLight
	check(lobby_light.is_powered, "lobby light is on before the power cut")
	button.get_node("Interactable").interact(_player)
	await seconds(0.3)
	check(not GameState.has_flag(StoryFlags.POWER_OUT), "first lift press: nothing happens")
	button.get_node("Interactable").interact(_player)
	await seconds(button.power_cut_delay + 0.3)
	check(GameState.has_flag(StoryFlags.POWER_OUT) and not lobby_light.is_powered,
		"second lift press: the building power cuts out")

	# Scream on the mid-landing between the 2nd and 3rd floors.
	await _teleport(Vector3(1.5, 7.62, -4.6), PI)
	await seconds(0.6)
	check(GameState.has_flag(StoryFlags.HEARD_PUJA_SCREAM) and _player.is_input_locked(),
		"near the 3rd floor: Puja screams and the player freezes")
	await Voice.sequence_finished
	await frames(2)
	check(not _player.is_input_locked() and GameState.has_flag(StoryFlags.SPRINT_UNLOCKED),
		"control returns with sprint unlocked")

	var door := _level.get_node("Building/Doors/Door_307") as Door
	door.interactable.interact(_player)
	var taps := 0
	while door.locked and taps < 20:
		door.interactable.interact(_player)
		taps += 1
		await frames(6)
	check(door.is_open, "307 is forced open (%d taps)" % taps)

	var pickup := _level.get_node("Building/Props/Necklace") as PickupItem
	pickup.get_node("Interactable").interact(_player)
	await frames(2)
	_player.inspector.close()
	await frames(2)
	check(GameState.objective == "Find a way to restore the power", "necklace found: objective moves on")
	await Voice.sequence_finished


## Walks up every flight from the basement to the 3rd floor and checks the
## feet against the visible steps on every physics frame.
func _test_every_flight() -> void:
	for ramp in _level.get_node("Building/Ramps").get_children():
		var flight: Dictionary = ramp.get_meta(&"flight")
		if flight.base_y >= 9.0:
			continue  # above the 3rd floor: behind the locked gate
		await _walk_flight(String(ramp.name), flight)


func _walk_flight(label: String, f: Dictionary) -> void:
	var run: float = f.run
	var rise: float = f.rise
	var dir: int = f.dir
	var risers: int = f.risers
	var start_z: float = f.start_z
	var base: float = f.base_y
	var lane_center := (float(f.lane_x0) + float(f.lane_x1)) / 2.0
	var end_z := start_z + dir * (risers - 1) * run
	await _teleport(Vector3(lane_center, base + 0.02, start_z - dir * 0.9), 0.0 if dir < 0 else PI)

	var lowest := INF
	var highest := -INF
	var on_floor := 0
	var samples := 0
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 5000
	while dir * (_player.global_position.z - end_z) < 0.5 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var progress := dir * (_player.global_position.z - start_z)
		if progress < 0.0 or progress >= (risers - 1) * run:
			continue
		var feet := _player.global_position.y
		lowest = minf(lowest, feet - (base + rise * (floorf(progress / run) + 1.0)))
		highest = maxf(highest, feet - (base + rise * (progress / run + 1.0)))
		samples += 1
		if _player.is_on_floor():
			on_floor += 1
	Input.action_release(&"move_forward")
	var arrived := absf(_player.global_position.y - (base + rise * risers)) < 0.05
	check(arrived and samples > 0 and lowest >= -0.005 and highest <= 0.08 and on_floor >= samples * 0.95,
		"%s: climbs cleanly (min clearance above tread %.3f, max above step corners %.3f, grounded %d/%d)" % [label, lowest, highest, on_floor, samples])


func _test_upper_gate_blocks() -> void:
	await _teleport(Vector3(0.7, 9.02, -0.6), 0.0)  # 3rd-floor landing, facing the flight up
	Input.action_press(&"move_forward")
	await seconds(2.0)
	Input.action_release(&"move_forward")
	check(_player.global_position.z > -1.35 and _player.global_position.y < 9.2,
		"locked gate stops the climb above the 3rd floor (z %.2f)" % _player.global_position.z)


# --- Helpers ---------------------------------------------------------------

func _hit(from: Vector3, direction: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 20.0)
	query.exclude = [_player.get_rid()]
	var result := _space.intersect_ray(query)
	return result.position if result else from + direction * 20.0


func _gap(from: Vector3, a: Vector3, b: Vector3) -> float:
	return _hit(from, a).distance_to(_hit(from, b))


func _teleport(position: Vector3, yaw: float) -> void:
	_player.global_position = position
	_player.rotation.y = yaw
	_player.velocity = Vector3.ZERO
	await frames(3)


## No two visible surfaces may share a plane and overlap (z-fighting: the
## flickering strips at edges the player reported in the first building).
func _test_no_z_fighting() -> void:
	var problems := ZFightAudit.run(_level)
	check(problems.is_empty(), "no z-fighting: no overlapping coplanar surfaces (%d found)" % problems.size(),
		"; ".join(problems.slice(0, 4)))
