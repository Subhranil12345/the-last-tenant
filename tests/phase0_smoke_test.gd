extends TestSuite
## Plays through the Phase 0 sandbox beats automatically and reports PASS/FAIL.
##
## Run headless from the project folder:
##   Godot_console.exe --headless --path . res://tests/phase0_smoke_test.tscn
## Exit code = number of failed checks (0 = all good).

const SANDBOX := preload("res://levels/sandbox/phase0_sandbox.tscn")

var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = SANDBOX.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)

	_test_collision_alignment()
	_test_no_z_fighting()
	await _test_movement()
	await _test_power_cut()
	await _test_scream_and_sprint()
	await _test_stairs_follow_steps()
	await _test_interactor_ray()
	await _test_door_breach()
	await _test_tv_restarts()
	await _test_necklace_pickup()

	# Stop the last line and let the mixer release its playback before shutdown.
	Voice.stop()
	_level.queue_free()
	await get_tree().create_timer(0.35, true, false, true).timeout
	finish()


func _test_collision_alignment() -> void:
	var problems := CollisionAudit.run(_level)
	for problem in problems:
		print("        ", problem)
	check(problems.is_empty(), "collision audit: all collision matches the visuals (%d problem(s))" % problems.size())

	# Prove the audit can fail: a 1 m box whose collider is 5 cm too big.
	var bad := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3.ONE * 1.1
	shape.shape = box_shape
	bad.add_child(mesh)
	bad.add_child(shape)
	add_child(bad)
	check(CollisionAudit.run(bad).size() == 1, "collision audit catches a 5 cm misalignment")
	bad.free()


## Walks up the real stairs and measures the feet against the visible steps
## every physics frame: they must never sink into a step, and never float
## noticeably above the line over the step corners.
func _test_stairs_follow_steps() -> void:
	const RISE := 0.2
	const RUN := 5.0 / 15.0
	const FIRST_STEP_Z := -10.0
	await _teleport(Vector3(0, 0.02, -9.0))

	var lowest_clearance := INF   # feet height above the visible tread
	var highest_float := -INF     # feet height above the nosing line
	var frames_on_stairs := 0
	var frames_on_floor := 0
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 6000
	while _player.global_position.z > -15.4 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var z := _player.global_position.z
		var feet := _player.global_position.y
		if z < FIRST_STEP_Z and z > FIRST_STEP_Z - 15.0 * RUN:
			var step := floori((FIRST_STEP_Z - z) / RUN)
			var tread := RISE * (step + 1)
			var nosing_line := RISE * (FIRST_STEP_Z + RUN - z) / RUN
			lowest_clearance = minf(lowest_clearance, feet - tread)
			highest_float = maxf(highest_float, feet - nosing_line)
			frames_on_stairs += 1
			if _player.is_on_floor():
				frames_on_floor += 1
	Input.action_release(&"move_forward")

	check(_player.global_position.z <= -15.4 and absf(_player.global_position.y - 3.0) < 0.05,
		"player climbs the stairs onto the upper floor")
	check(lowest_clearance >= -0.005,
		"feet never sink into a step (lowest clearance %.3f m)" % lowest_clearance)
	check(highest_float <= 0.08,
		"feet ride the step corners, not floating (max %.3f m above)" % highest_float)
	check(frames_on_stairs > 0 and frames_on_floor >= frames_on_stairs * 0.95,
		"grounded on the stairs, no bouncing (%d/%d frames)" % [frames_on_floor, frames_on_stairs])


func _test_movement() -> void:
	# One second of game time, counted in physics ticks: a timer would also
	# count the frame the audits above just spent, and he'd get nowhere in it.
	# The distance is judged against his walk speed (it includes speeding up).
	var start := _player.global_position
	Input.action_press(&"move_forward")
	await frames(roundi(Engine.physics_ticks_per_second / Engine.time_scale))
	Input.action_release(&"move_forward")
	var moved := start.z - _player.global_position.z
	check(moved > 0.7 * _player.walk_speed and moved < 1.05 * _player.walk_speed,
		"player walks forward (-Z): %.2f m in a second at walk speed %.2f m/s" % [moved, _player.walk_speed])
	check(not _player.is_sprinting, "sprint is locked before the scream")


func _test_power_cut() -> void:
	var lobby_light: PoweredLight = _level.get_node("Lights/LobbyLight")
	check(lobby_light.is_powered, "lobby light starts powered")
	await _teleport(Vector3(0, 0.05, -8.6))
	check(GameState.has_flag(StoryFlags.POWER_OUT), "power cut trigger sets power_out")
	check(not lobby_light.is_powered, "lobby light turns off with the power")


func _test_scream_and_sprint() -> void:
	await _teleport(Vector3(0, 1.3, -12.0))
	await seconds(0.5)
	check(GameState.has_flag(StoryFlags.SPRINT_UNLOCKED), "scream unlocks sprint")
	check(GameState.objective == "Get to apartment 307", "scream updates the objective")
	check(_player.is_input_locked(), "player freezes at the scream")
	await Voice.sequence_finished
	await frames(2)
	check(not _player.is_input_locked(), "control returns when the scream lines end")


func _test_interactor_ray() -> void:
	# Stand in the hall facing the door of 307 (+X).
	await _teleport(Vector3(0.1, 3.05, -20.5), -PI / 2.0)
	await frames(4)
	var door: Door = _level.get_node("Door307")
	check(_player.interactor.current == door.interactable, "interactor ray finds the 307 door")


func _test_door_breach() -> void:
	var door: Door = _level.get_node("Door307")
	door.interactable.interact(_player)
	check(door.locked and not door.is_open, "first try finds 307 locked")
	check(door.interactable.prompt == door.breach_prompt, "prompt switches to the breach prompt")
	# Progress drains between taps, so allow a few more than hits_to_breach.
	var taps := 0
	while door.locked and taps < door.hits_to_breach * 2:
		door.interactable.interact(_player)
		taps += 1
		await frames(6)  # ~10 taps per second
	check(taps >= door.hits_to_breach, "breach needs at least hits_to_breach taps (took %d)" % taps)
	check(not door.locked and door.is_open, "rapid tapping breaches the door")
	check(GameState.has_flag(StoryFlags.DOOR_307_BREACHED), "breach sets door_307_breached")


func _test_tv_restarts() -> void:
	var tv: HauntedTV = _level.get_node("TV")
	check(tv.is_on, "TV starts on")
	tv.get_node("Interactable").interact(_player)
	check(not tv.is_on, "player can switch the TV off")
	check(GameState.has_flag(StoryFlags.TV_SWITCHED_OFF), "switching off sets tv_switched_off")
	await seconds(tv.restart_delay.y + 0.5)
	check(tv.is_on, "TV switches itself back on")


func _test_necklace_pickup() -> void:
	var pickup: PickupItem = _level.get_node("Necklace")
	pickup.get_node("Interactable").interact(_player)
	await frames(2)
	check(_player.inspector.is_active(), "picking up the necklace opens the inspector")
	check(_player.is_input_locked(), "player is locked while inspecting")
	check(GameState.has_item(&"necklace"), "necklace is in the inventory")
	_player.inspector.close()
	await frames(2)
	check(not _player.is_input_locked(), "closing the inspector unlocks the player")
	check(GameState.has_flag(StoryFlags.HAS_NECKLACE), "has_necklace is set after inspecting")
	check(GameState.objective == "Find a way to restore the power", "objective moves on to the generator")


# --- Helpers ---------------------------------------------------------------

func _teleport(position: Vector3, yaw: float = 0.0) -> void:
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
