extends TestSuite
## Gameplay unit tests (testing spec C): each system on its own, in a fresh
## copy of the Phase 0 sandbox for every section so results don't leak.
##
##   Godot_console.exe --headless --path . res://tests/unit_test.tscn

const FIXTURE := preload("res://levels/sandbox/phase0_sandbox.tscn")
const DOOR := preload("res://props/door/door.tscn")
const STANDING_PHOTO := preload("res://props/decor/standing_photo.tscn")
const PHOTO_ITEM := preload("res://story/items/photo_flat_103.tres")
const LIFT_GATE := preload("res://props/lift/lift_gate.tscn")
const FLOOR_DIAL := preload("res://props/lift/floor_dial.tscn")
const FLOOD_ROOM := preload("res://props/water/flood_room.tscn")
const WADE_STEPS: Array[AudioStream] = [preload("res://assets/audio/sfx/wade_step_1.wav"),
	preload("res://assets/audio/sfx/wade_step_2.wav"), preload("res://assets/audio/sfx/wade_step_3.wav")]

var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	if wanted("him"):
		await _player_tests()
		await _footstep_tests()
		await _interaction_tests()
		await _examine_tests()
		await _story_tests()
		await _prop_tests()
		await _door_tests()
		await _padlock_tests()
		await _door_flag_tests()
		await _lift_tests()
		await _scare_prop_tests()
		await _knocking_door_tests()
		await _flag_reveal_tests()
	if wanted("figures"):
		await _sight_tests()
		await _occupant_state_tests()
		await _ghost_character_tests()
		await _limp_tests()
		await _gait_tests()
		await _dog_gaits()
		await _pet_dog()
		await _dog_not_stuck()
		await _mannequin_tests()
	if wanted("things"):
		_plate_and_note_tests()
		await _letterbox_tests()
		await _openable_tests()
		await _relay_tests()
		await _breaker_tests()
		await _stair_gate_tests()
		await _insect_tests()
		await _old_leak_tests()
		await _flood_tests()
		_zfight_audit_tests()
		await _voice_tests()
		await _camcorder_tests()
		await _objective_list_tests()
		await _hud_text_tests()
		await _look_tests()
		await _spared_work_tests()
		_plaster_noise_tests()
		_dust_tests()
		_fullscreen_tests()
		_text_table_tests()
	# The last sandbox still has a live TV. Give the audio thread real time
	# to release its generator playback before the test runner quits.
	if is_instance_valid(_level):
		Voice.stop()
		_level.queue_free()
		await get_tree().create_timer(0.35, true, false, true).timeout
	finish()


## The folding gate across a flight of stairs (owner, 23 Dec 2026: "block the way
## up past 2nd floor ... and it finally gets unlocks when we get the stuff done").
func _stair_gate_tests() -> void:
	section("The gate across the stairs")
	const FLAG := &"test_stair_gate"
	const SCENE := preload("res://props/stair_gate/stair_gate.tscn")
	var make := func(quiet: bool, z: float) -> StairGate:
		var made := SCENE.instantiate() as StairGate
		made.open_flag = FLAG
		made.quiet = quiet
		made.after = 0.4
		made.position = Vector3(40.0, 0.0, z)
		var notice := MeshInstance3D.new()
		notice.mesh = QuadMesh.new()
		notice.name = "NoticeTest"
		notice.position = Vector3(0.7, 1.5, 0.0155)
		made.add_child(notice)
		add_child(made)
		return made
	GameState.set_flag(FLAG, false)
	var gate := make.call(false, 0.0) as StairGate
	var still := make.call(true, 4.0) as StairGate
	await frames(4)
	# What the bars cover, from the parts themselves.
	var covers := func(of: StairGate) -> AABB:
		var all := AABB()
		for mesh: MeshInstance3D in of.lattice.find_children("*", "MeshInstance3D", true, false):
			var box := of.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			all = box if all.size == Vector3.ZERO else all.merge(box)
		return all
	var shut := covers.call(gate) as AABB
	check(not gate.is_open and shut.position.x < 0.044 and shut.end.x > 1.4 and shut.position.y < 0.03 and shut.end.y > 2.74,
		"padlocked, its bars run from post to post and from the floor into the track", "they cover %s" % shut)
	var straight := true
	for strap: Node3D in gate.lattice.find_children("Strap*", "Node3D", false, false):
		for end: Vector3 in [strap.position, strap.position + strap.basis.y * StairGate.STRAP]:
			var bay := (end.x - StairGate.FIRST_X) / StairGate.SHUT_PITCH
			straight = straight and absf(bay - roundf(bay)) < 0.01 and end.y > 0.05 and end.y < 2.73
	check(straight, "every crossing bar ends on an upright")
	check(gate.use.enabled and gate.use.prompt == "Open the gate", "he is offered it")
	var tried: Array[int] = []
	gate.tried.connect(func(count: int) -> void: tried.append(count))
	gate.use.interact(null)
	await seconds(1.0)
	check(tried == [1] and not gate.is_open and gate.use.prompt == "Padlocked" and absf(gate.pitch - StairGate.SHUT_PITCH) < 0.0001,
		"tried, it rattles, stays shut and says why (\"%s\")" % gate.use.prompt)
	var said: Array[String] = []
	var on_said := func(_who: String, text: String, _for: float) -> void: said.append(text)
	Events.subtitle_shown.connect(on_said)
	GameState.set_flag(FLAG)
	check(still.is_open and not gate.is_open and said.is_empty(), "its flag set: the quiet one is open at once, the other waits a moment")
	await _until_open(gate)
	Events.subtitle_shown.disconnect(on_said)
	check(said == [gate.heard_as], "heard, and in the subtitles for who cannot hear it: %s" % ", ".join(said))
	var open := covers.call(gate) as AABB
	check(gate.is_open and not gate.use.enabled and open.end.x < 0.26 and open.end.y < 2.76,
		"then the lattice runs back against its wall, %.2f m of the way left clear" % (1.4 - open.end.x), "it covers %s" % open)
	check(gate.padlock.position.y < 0.02 and (gate.get_node("NoticeTest") as Node3D).position.y < 0.01
		and (gate.get_node("NoticeTest") as Node3D).basis.z.y > 0.99,
		"its padlock and its notice lie on the floor, the words up")
	var problems := CollisionAudit.run(gate) + CollisionAudit.run(still)
	check(problems.is_empty(), "folded, its collision is where its bars are", "; ".join(problems))
	var later := make.call(false, 8.0) as StairGate
	await frames(2)
	check(later.is_open and absf(later.pitch - StairGate.OPEN_PITCH) < 0.0001, "with its flag in the save, it stands open from the start")
	for made: StairGate in [gate, still, later]:
		made.queue_free()
	GameState.set_flag(FLAG, false)
	await frames(2)


func _until_open(gate: StairGate) -> void:
	var limit := Time.get_ticks_msec() + 6000
	while absf(gate.pitch - StairGate.OPEN_PITCH) > 0.0001 and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	await frames(3)


## The Japanese conversion's words (milestone M0): one table, both languages,
## and a face that can draw every character of what it is given.
func _text_table_tests() -> void:
	section("Text table (Japanese and English)")
	var table := TextTable.strings()
	var problems := TextTable.problems()
	check(table.size() > 0 and problems.is_empty(), "the table loads and every entry is complete (%d strings)" % table.size(),
		"; ".join(problems))
	var bad := {"sign.x": {"kind": "sign", "ja": "空室", "where": "-", "status": "draft"},
		"doc.y": {"kind": "poster", "ja": "a", "en": "a", "where": "-", "status": "final"},
		"line.z": {"kind": "line", "ja": "a", "en": "a", "where": "-", "status": "draft"}}
	var caught := TextTable.problems(bad)
	check(caught.size() == 4, "a missing English, an unknown kind, an unknown status and a line with no speaker are caught",
		"; ".join(caught))
	# The glossary of the approved proposal, by kind.
	# 13 of the proposal's glossary, 32 shop names, the name board's second
	# line, the street's three closure notices (M5), the intercom's 呼出 (M2
	# detailed, 18 Dec 2026), the fire hydrants' 消火栓 (scare detailing, 18 Dec 2026),
	# his "...Third floor?" and the lift gate's "Still no power...".
	# The 3F stair breaker's 階段灯, 入 and 切 (22 Dec 2026). The store's 倉庫, the
	# caretaker's rounds and the eight notes that are clues (23 Dec 2026). The
	# notice on the gate across the stairs (the same night).
	# The two street markings and eight handwritten room clues.
	var expected := {"sign": 58, "document": 25, "graffiti": 7, "line": 11}
	var counted := {}
	for key in TextTable.keys():
		var k := TextTable.kind(key)
		counted[k] = int(counted.get(k, 0)) + 1
	check(counted == expected, "every string of the glossary is in it", "counted %s, expected %s" % [counted, expected])
	check(TextTable.ja("sign.vacant") == "空室" and TextTable.en("sign.vacant") == "Vacant",
		"a key gives its Japanese and its English")
	var spoken := 0
	for key in TextTable.keys():
		if TextTable.kind(key) == "line" and str(TextTable.entry(key).get("speaker")) == "He":
			spoken += 1
	check(spoken <= 18, "he has at most 18 lines (%d)" % spoken)
	# Decision D3: Japanese numbering, so the story's room is 407.
	var old_number: Array[String] = []
	for key in TextTable.keys():
		if (TextTable.ja(key) + TextTable.en(key)).contains("307"):
			old_number.append(key)
	check(old_number.is_empty() and TextTable.ja("doc.tip").contains("407号室"),
		"room numbers are Japanese: the tip names 407, nothing names 307", ", ".join(old_number))
	# The faces.
	var sign_face := load(TextTable.SIGN_FONT) as FontFile
	var hand_face := load(TextTable.HAND_FONT) as FontFile
	check(sign_face != null and hand_face != null, "both faces load (Noto Sans JP, Yomogi)")
	if sign_face == null or hand_face == null:
		return
	check(TextTable.missing_chars(sign_face, "abcก空") == "ก", "a character a face lacks is found (self-check)")
	var gaps: Array[String] = []
	for key in TextTable.keys():
		var e := TextTable.entry(key)
		var text := str(e.get("ja", "")) + str(e.get("reading", "")) + str(e.get("en", ""))
		var face := TextTable.font(key)
		var missing := TextTable.missing_chars(face, text)
		if not missing.is_empty():
			gaps.append("%s (%s): %s" % [key, TextTable.font_path(key).get_file(), missing])
		# Subtitles show every line's Japanese in the sign face too.
		if TextTable.kind(key) == "line":
			missing = TextTable.missing_chars(sign_face, text)
			if not missing.is_empty():
				gaps.append("%s (subtitle): %s" % [key, missing])
	check(gaps.is_empty(), "each face draws every character of every string it is given", "; ".join(gaps))
	check(TextTable.font_path("doc.door_note") == TextTable.HAND_FONT
		and TextTable.font_path("sign.vacant") == TextTable.SIGN_FONT,
		"hand-written papers take the hand face, printed signs the sign face")


## Owner, 11 Dec 2026: "make this full screen mode". On by default, saved,
## F11 / Alt+Enter switch it (headless, the window itself is left alone).
func _fullscreen_tests() -> void:
	section("Full screen")
	var keys: Array[int] = []
	for event in InputMap.action_get_events(&"toggle_fullscreen"):
		if event is InputEventKey:
			keys.append((event as InputEventKey).physical_keycode)
	check(keys.has(KEY_F11) and keys.has(KEY_ENTER), "F11 and Alt+Enter switch full screen (%s)" % [keys])
	var was := Settings.fullscreen
	var fresh := (load("res://autoload/settings.gd") as GDScript).new() as Node
	check(fresh.get(&"fullscreen") == true, "the game starts full screen unless the player chose a window")
	fresh.free()
	Settings.toggle_fullscreen()
	var cfg := ConfigFile.new()
	cfg.load(Settings.SAVE_PATH)
	check(Settings.fullscreen == not was and cfg.get_value("display", "fullscreen") == Settings.fullscreen,
		"switching it is saved with the other settings")
	Settings.toggle_fullscreen()
	check(Settings.fullscreen == was, "and switched back")


# --- Fixture -----------------------------------------------------------------

func _fresh_level() -> void:
	if _level:
		_level.free()
	Voice.stop()
	_level = FIXTURE.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	# The sandbox sets its opening objective a second after it starts. Let it
	# arrive before the reset: otherwise it lands in the middle of a section,
	# and a comparison of story state before and after fails by chance.
	var waited := 0
	while GameState.objective.is_empty() and waited < 300:
		await frames(1)
		waited += 1
	await frames(5)
	GameState.reset()
	# Park the player in the lobby, away from every story trigger.
	await _place(Vector3(-2.5, 0.02, -3.0), 0.0)


func _place(position: Vector3, yaw: float) -> void:
	teleport(_player, position, yaw)
	await frames(4)


func _speed_over(duration: float, actions: Array[StringName]) -> float:
	var start := _player.global_position
	for a in actions:
		Input.action_press(a)
	await frames(10)  # accelerate first
	start = _player.global_position
	await seconds(duration)
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	for a in actions:
		Input.action_release(a)
	await frames(10)
	return travelled / duration


## Walks or runs for `duration` seconds of game time (counted in physics
## ticks). Returns the footsteps per second, timed from the first step to the
## last (a count over the whole window would be off by up to a step), and how
## far the camera rode from its rest height.
func _gait(duration: float, actions: Array[StringName]) -> Dictionary:
	var camera := _player.get_node("Head/Camera3D") as Camera3D
	var rest := camera.position.y
	var tick_seconds := Engine.time_scale / Engine.physics_ticks_per_second
	var result := {"steps": 0, "first": 0, "last": 0, "tick": 0, "bob": 0.0, "cadence": 0.0}
	var count := func(_sprinting: bool) -> void:
		if result.steps == 0:
			result.first = result.tick
		result.last = result.tick
		result.steps += 1
	for a in actions:
		Input.action_press(a)
	await frames(10)  # accelerate first
	_player.footstep.connect(count)
	for tick in roundi(duration / tick_seconds):
		result.tick = tick
		await get_tree().physics_frame
		result.bob = maxf(result.bob, absf(camera.position.y - rest))
	_player.footstep.disconnect(count)
	for a in actions:
		Input.action_release(a)
	await frames(10)
	if result.steps > 1:
		result.cadence = float(result.steps - 1) / ((result.last - result.first) * tick_seconds)
	return result


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await frames(1)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await frames(1)


# --- Footsteps, plates, notes, bars (owner, 23 Dec 2026) -------------------------

## "Subtle footsteps ... for the usual walk for the focussed slow walk and the
## running note that it should match the timing of the corresponding animation":
## in each gait a step is heard at the lowest point of his bob, never between.
func _footstep_tests() -> void:
	section("His footsteps")
	await _fresh_level()
	var feet := _player.find_children("*", "Footsteps", true, false)[0] as Footsteps
	var camera := _player.camera
	var cadence := {}
	var loud := {}
	for gait: Array in [["walk", [&"move_forward"], 3.0], ["creep", [&"move_forward", &"creep"], 5.0], ["run", [&"move_forward", &"sprint"], 2.0]]:
		await _fresh_level()
		feet = _player.find_children("*", "Footsteps", true, false)[0] as Footsteps
		camera = _player.camera
		GameState.set_flag(&"sprint_unlocked")
		var heights: Array[float] = []
		var steps: Array[int] = []
		var streams: Array[String] = []
		var heard := func(_sprinting: bool) -> void:
			steps.append(heights.size())
			streams.append(feet.stream.resource_path.get_file() if feet.stream else "")
		for action: StringName in gait[1]:
			Input.action_press(action)
		await frames(25)
		_player.footstep.connect(heard)
		var tick := Engine.time_scale / Engine.physics_ticks_per_second
		for i in roundi(float(gait[2]) / tick):
			await get_tree().physics_frame
			heights.append(camera.position.y)
		_player.footstep.disconnect(heard)
		for action: StringName in gait[1]:
			Input.action_release(action)
		var late: Array[int] = []
		for s in steps:
			if s < 4 or s > heights.size() - 5:
				continue
			var lowest := s
			for k in range(s - 3, s + 4):
				if heights[k] < heights[lowest]:
					lowest = k
			if absi(lowest - s) > 1:
				late.append(lowest - s)
		var right := streams.all(func(f: String) -> bool: return f.contains("_%s_" % gait[0]))
		var repeated := false
		for i in range(1, streams.size()):
			repeated = repeated or streams[i] == streams[i - 1]
		cadence[gait[0]] = float(steps.size() - 1) / maxf((steps.back() - steps.front()) * tick, 0.01) if steps.size() > 1 else 0.0
		loud[gait[0]] = feet.volume_db
		check(steps.size() >= 3 and late.is_empty() and right and not repeated,
			"%s: each of %d steps is heard as his head is lowest, its own sound, never the same foot twice" % [gait[0], steps.size()],
			"ticks off %s, sounds %s" % [late, streams])
	check(cadence.creep < cadence.walk and cadence.walk < cadence.run and loud.creep < loud.walk and loud.walk < loud.run and loud.walk <= -10.0,
		"creeping is slower and softer than walking, running quicker and louder; walking is quiet (%.1f / %.1f / %.1f a second, %d / %d / %d dB)"
		% [cadence.creep, cadence.walk, cadence.run, loud.creep, loud.walk, loud.run])


func _plate_and_note_tests() -> void:
	section("Number plates and notes")
	var plate := NumberPlate.new()
	plate.text = "407"
	add_child(plate)
	var before := plate.mesh
	plate.text = "103"
	check(before != null and plate.mesh != before and NumberPlate.plate("103") == plate.mesh,
		"a plate's number can change while the game runs, and each is drawn once")
	check(NumberPlate.cell("407") == Rect2(6.0 / 8.0, 3.0 / 5.0, 1.0 / 8.0, 0.2) and NumberPlate.cell("B1").size.x > 0.0
		and NumberPlate.cell("999").size == Vector2.ZERO and NumberPlate.cell("4F").position.x > NumberPlate.cell("3F").position.x,
		"each number has its own place on the atlas, and one that is not painted has none")
	plate.queue_free()
	var bad: PackedStringArray = []
	for key in TextTable.keys():
		if TextTable.kind(key) != "document" or not key.ends_with("_note"):
			continue
		for line in NotePaper.lines_of(TextTable.ja(key)).split("\n"):
			if line.is_empty() or line.length() > NotePaper.TO_A_LINE + 2 or NotePaper.NEVER_FIRST.contains(line[0]):
				bad.append("%s: '%s'" % [key, line])
	check(bad.is_empty(), "every note breaks into lines that fit the pad, none beginning with a mark that may not", "; ".join(bad))


func _letterbox_tests() -> void:
	section("A cutscene's bars")
	var hud := get_tree().root.find_child("HUD", true, false)
	var bars := hud.letterbox as Array[ColorRect]
	Events.letterbox_requested.emit(true, 0.2)
	await seconds(0.5)
	check(bars.size() == 2 and bars[0].visible and is_equal_approx(bars[0].anchor_bottom, hud.LETTERBOX_HEIGHT)
		and is_equal_approx(bars[1].anchor_top, 1.0 - hud.LETTERBOX_HEIGHT) and bars[0].get_index() < hud.get_node("Subtitles").get_index()
		and hud.objectives.modulate.a < 0.05, "they come in over and under the picture, under the words; the checklist goes")
	Events.letterbox_requested.emit(false, 0.2)
	await seconds(0.8)
	check(not bars[0].visible and not bars[1].visible and hud.objectives.modulate.a > 0.95, "and go, and it comes back")


# --- Player ------------------------------------------------------------------

func _player_tests() -> void:
	section("Player")
	await _fresh_level()
	var walk := await _speed_over(1.0, [&"move_forward"])
	check(absf(walk - _player.walk_speed) < 0.25, "walks at walk speed (%.2f m/s, expected %.2f)" % [walk, _player.walk_speed])

	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)  # 9 m of clear lobby ahead
	var locked := await _speed_over(1.0, [&"move_forward", &"sprint"])
	check(absf(locked - _player.walk_speed) < 0.25, "sprint is locked before the scream (%.2f m/s)" % locked)

	GameState.set_flag(StoryFlags.SPRINT_UNLOCKED)
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	var sprint := await _speed_over(1.0, [&"move_forward", &"sprint"])
	check(absf(sprint - _player.sprint_speed) < 0.35, "sprint works after the scream unlocks it (%.2f m/s)" % sprint)
	# Owner, 21 Dec 2026: the flooded room's mannequins hear him; a creep key.
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	var noises := {}
	var listen := func() -> void:
		noises[_player.is_creeping] = maxf(float(noises.get(_player.is_creeping, -1.0)), _player.noise())
	get_tree().physics_frame.connect(listen)
	var creep := await _speed_over(1.0, [&"move_forward", &"creep"])
	get_tree().physics_frame.disconnect(listen)
	check(absf(creep - _player.creep_speed) < 0.12 and _player.creep_speed <= 0.7 and float(noises.get(true, 1.0)) == 0.0,
		"holding the creep key he creeps (%.2f m/s) and makes no noise to speak of" % creep)
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	Input.action_press(&"move_forward")
	await seconds(0.6)
	var walking_noise := _player.noise()
	Input.action_press(&"sprint")
	await seconds(0.6)
	var running_noise := _player.noise()
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	await seconds(0.6)
	check(walking_noise == 1.0 and running_noise == 2.0 and _player.noise() == 0.0,
		"walking he is heard (%.0f), running more (%.0f), standing still not at all" % [walking_noise, running_noise])

	# Gait (owner, 2 Dec 2026: the walk, the run and the up-and-down motion
	# were too fast). A footstep lands at each low point of the bob, so the
	# cadence is the bob's rate.
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	var running := await _gait(2.0, [&"move_forward", &"sprint"])
	check(running.cadence > 2.6 and running.cadence < 3.1, "running: %.2f steps a second, a heavy jog" % running.cadence)
	GameState.set_flag(StoryFlags.SPRINT_UNLOCKED, false)
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	var walking := await _gait(4.0, [&"move_forward"])
	check(walking.cadence > 1.8 and walking.cadence < 2.05,
		"walking: %.2f steps a second, an unhurried walk (the head bobs once per step)" % walking.cadence)
	check(walking.bob > _player.bob_amplitude * 0.4 and walking.bob <= _player.bob_amplitude * 1.05
		and running.bob <= _player.bob_amplitude * _player.sprint_bob_multiplier * 1.05,
		"head bob stays small: %.1f cm walking, %.1f cm running" % [walking.bob * 100.0, running.bob * 100.0])
	check(_player.walk_speed <= 1.6 and _player.sprint_speed <= 3.6,
		"walk and run are slow (%.2f and %.2f m/s)" % [_player.walk_speed, _player.sprint_speed])

	var light := _player.flashlight
	var lens := light.light_projector as GradientTexture2D
	if check(lens != null and light.shadow_enabled and light.spot_angle > 40.0, "the phone projects a wide, shadowed beam"):
		var profile := lens.gradient
		var core := profile.sample(0.0).get_luminance()
		var mid := profile.sample(0.55).get_luminance()
		var spill := profile.sample(0.8).get_luminance()
		check(core > mid and mid > spill and spill > 0.1 and profile.sample(1.0).get_luminance() < 0.01,
			"its white core fades to spill and then to black, without a hard edge")
	var was_on := light.is_on
	await _press(&"flashlight")
	check(light.is_on != was_on and light.visible == light.is_on, "flashlight key toggles the light")
	if not light.is_on:
		await _press(&"flashlight")
	var held := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	await seconds(0.6)
	check(held.visible and held.pose == HeldPhone.Pose.TORCH and held.is_settled(),
		"flashlight on: the 3D phone is out, held low on the right (torch pose)")
	check(light.global_position.distance_to(held.led.global_position) < 0.001
		and light.global_basis.z.dot(held.led.global_basis.z) > 0.9999,
		"the light comes from the LED on the phone's back, pointing where the phone points")
	var reach := 0.0
	for mesh: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		for i in 8:
			var corner := box.get_endpoint(i) - _player.camera.global_position
			reach = maxf(reach, Vector2(corner.x, corner.z).length())
	check(reach < 0.29, "the held phone stays inside the player's 0.3 m capsule (farthest corner %.3f m), so it never pokes into walls" % reach)
	var energies: Array[float] = []
	light.flicker(0.6)
	for i in 20:
		await frames(2)
		energies.append(light.light_energy)
	await seconds(0.8)
	check(energies.min() < light.on_energy * 0.5 and is_equal_approx(light.light_energy, light.on_energy) and light.is_on,
		"flicker dips the light, then restores it (min %.2f of %.2f)" % [energies.min(), light.on_energy])
	light.player_can_toggle = false
	await _press(&"flashlight")
	check(light.is_on, "story can stop the player toggling the flashlight")
	light.player_can_toggle = true
	await _press(&"flashlight")
	await seconds(0.8)
	check(not light.is_on and held.pose == HeldPhone.Pose.POCKET and not held.visible,
		"flashlight off: the phone goes back in the pocket (out of view)")


# --- Interaction -------------------------------------------------------------

func _interaction_tests() -> void:
	section("Interaction")
	await _fresh_level()
	var door := _level.get_node("Door307") as Door
	await _place(Vector3(0.1, 3.05, -20.5), -PI / 2.0)   # 1 m from the door, facing it
	check(_player.interactor.current == door.interactable, "door is interactable within range")

	await _place(Vector3(0.1, 3.05, -18.0), PI)          # same spot, looking away
	var before := GameState.snapshot()
	check(_player.interactor.current == null, "looking away: nothing to interact with")
	check(not _player.interactor.try_interact(_player) and GameState.snapshot() == before,
		"interacting with nothing changes no story state")

	await _place(Vector3(-0.6, 3.05, -20.5), -PI / 2.0)  # 1.7 m + reach limit
	_player.interactor.target_position = Vector3(0, 0, -1.0)
	await frames(3)
	check(_player.interactor.current == null, "door is out of reach beyond the interaction range")
	_player.interactor.target_position = Vector3(0, 0, -2.2)

	var pickup := _level.get_node("Necklace") as PickupItem
	var interactable := pickup.get_node("Interactable") as Interactable
	interactable.interact(_player)
	await frames(2)
	_player.inspector.close()
	await frames(2)
	var after_first := GameState.snapshot()
	await frames(2)
	check(not is_instance_valid(pickup), "a picked-up necklace is removed from the world")
	await _place(Vector3(4.0, 3.05, -21.6), PI * 0.8)   # stand where it was, look at the spot
	_player.head.rotation.x = -0.9
	await frames(3)
	check(not _player.interactor.try_interact(_player) and GameState.snapshot() == after_first,
		"the necklace can't be picked up twice")


# --- Looking at things -------------------------------------------------------

## A standing photograph that shows flat 103's placeholder item.
func _new_standing_photo() -> ExamineItem:
	var photo := STANDING_PHOTO.instantiate() as ExamineItem
	photo.item = PHOTO_ITEM
	return photo


## ExamineItem: a thing that is picked up, looked at and put back. It is not
## taken, it can be looked at again, and what a look does to the story (a
## flag, a line) happens once, after the first look.
func _examine_tests() -> void:
	section("Looking at things")
	await _fresh_level()
	var photo := _new_standing_photo()
	var after_first_look: Array[DialogueLine] = [DialogueLine.make("[Test: a line after the first look]", "", 0.2)]
	photo.flag_on_first_look = &"test_looked"
	photo.lines_after_first_look = after_first_look
	photo.position = Vector3(-2.5, 0.0, -5.0)           # on the lobby floor
	_level.add_child(photo)
	var interactable := photo.get_node("Interactable") as Interactable
	var held := photo.held_visual
	var looks: Array[ItemData] = []
	photo.examined.connect(func(item: ItemData) -> void: looks.append(item))
	var flags: Array[StringName] = []
	var record_flag := func(flag: StringName, _value: bool) -> void: flags.append(flag)
	GameState.flag_changed.connect(record_flag)
	var lines: Array[DialogueLine] = []
	var record_line := func(line: DialogueLine) -> void: lines.append(line)
	Voice.line_started.connect(record_line)

	await _place(Vector3(-2.5, 0.02, -4.0), 0.0)        # 1 m short of it, looking down at it
	_player.head.rotation.x = -0.98
	await frames(3)
	check(_player.interactor.current == interactable and interactable.prompt == "Look at",
		"a standing photograph can be aimed at and offers 'Look at'")
	var body_box := _shape_box(photo.get_node("Body/CollisionShape3D") as CollisionShape3D)
	var reach_box := _shape_box(interactable.get_node("CollisionShape3D") as CollisionShape3D)
	var problems := CollisionAudit.run(photo)
	check(problems.is_empty() and reach_box.grow(-0.02).encloses(body_box),
		"its collision matches the frame, and its interactable is larger on every side, so the ray reaches that first",
		"; ".join(problems))

	var before := GameState.snapshot()
	var looked := _player.interactor.try_interact(_player)
	await frames(2)
	check(looked and _player.inspector.is_active() and _player.inspector.current_item == photo.item and _player.is_input_locked(),
		"interacting brings it up in the item inspector")
	check(held != null and not held.visible and not interactable.enabled,
		"while he holds it, it is off its place and can't be picked up again")
	interactable.interacted.emit(_player)               # a second press that got through anyway
	await frames(2)
	var during := GameState.snapshot()
	check(during == before and looks.is_empty() and lines.is_empty(),
		"nothing happens in the story while he is still looking",
		"story state before %s, now %s; %d look(s), %d line(s)" % [before, during, looks.size(), lines.size()])
	_player.inspector.close()
	await frames(2)
	check(is_instance_valid(photo) and held.visible and interactable.enabled
		and not _player.inspector.is_active() and not _player.is_input_locked(),
		"put back, it stands where it stood and control returns")
	check(not GameState.has_item(photo.item.id) and GameState.snapshot().items == before.items,
		"it is not taken: the inventory is unchanged")
	check(photo.times_examined == 1 and looks.size() == 1 and looks[0] == photo.item and flags == [&"test_looked"]
		and GameState.has_flag(&"test_looked") and lines.size() == 1,
		"the first look counts once, sets its flag and speaks its line (%d look(s), flags %s, %d line(s))"
		% [photo.times_examined, flags, lines.size()])

	var after_first := GameState.snapshot()
	if Voice.is_playing:
		await Voice.sequence_finished                   # so that a line spoken a second time would be heard
	await frames(3)
	looked = _player.interactor.try_interact(_player)
	await frames(2)
	var again := looked and _player.inspector.is_active()
	_player.inspector.close()
	await frames(2)
	check(again and photo.times_examined == 2 and looks.size() == 2 and flags.size() == 1 and lines.size() == 1
		and not Voice.is_playing and GameState.snapshot() == after_first,
		"it can be looked at again, and that changes nothing more (%d look(s), flags %s, %d line(s))"
		% [photo.times_examined, flags, lines.size()])

	# Only one thing in his hands at a time.
	var other := _new_standing_photo()
	other.position = Vector3(-1.9, 0.0, -5.0)
	_level.add_child(other)
	await frames(2)
	var other_interactable := other.get_node("Interactable") as Interactable
	interactable.interact(_player)
	await frames(2)
	other_interactable.interact(_player)
	await frames(2)
	var untouched := other.held_visual.visible and other_interactable.enabled
	_player.inspector.close()
	await frames(2)
	check(untouched and other.times_examined == 0 and photo.times_examined == 3,
		"while one thing is held, another can't be picked up")

	# A thing with nothing to show, or pressed by something that is not the
	# player, must not take control away.
	other.item = null
	other_interactable.interact(_player)
	await frames(2)
	var idle := not _player.inspector.is_active() and not _player.is_input_locked()
	other.item = ItemData.new()                         # an item, but no model to show
	other_interactable.interact(_player)
	await frames(2)
	idle = idle and not _player.inspector.is_active() and not _player.is_input_locked()
	other.item = PHOTO_ITEM
	other_interactable.interact(_level)                 # not the player
	await frames(2)
	check(idle and not _player.inspector.is_active() and not _player.is_input_locked()
		and other.times_examined == 0 and other.held_visual.visible and other_interactable.enabled,
		"a thing with nothing to show, or pressed by something that is not the player, does nothing and takes no control away")
	GameState.flag_changed.disconnect(record_flag)
	Voice.line_started.disconnect(record_line)


## A box collision shape's bounds in the world.
func _shape_box(node: CollisionShape3D) -> AABB:
	var size := (node.shape as BoxShape3D).size
	return node.global_transform * AABB(-size / 2.0, size)


# --- Story -------------------------------------------------------------------

func _story_tests() -> void:
	section("Story")
	await _fresh_level()
	var changes: Array[StringName] = []
	var record := func(flag: StringName, _value: bool) -> void: changes.append(flag)
	GameState.flag_changed.connect(record)
	GameState.set_flag(&"test_flag")
	GameState.set_flag(&"test_flag")
	check(GameState.has_flag(&"test_flag") and changes.count(&"test_flag") == 1,
		"setting a flag works and signals once, not on repeats")
	GameState.flag_changed.disconnect(record)

	GameState.reset()
	var scream := _level.get_node("Triggers/Scream") as StoryTrigger
	await _place(Vector3(0, 1.3, -12.0), 0.0)
	await seconds(0.4)
	check(not scream.has_fired, "a trigger doesn't fire while its required flag is missing")
	GameState.set_flag(StoryFlags.POWER_OUT)
	await seconds(0.5)
	check(scream.has_fired and GameState.has_flag(StoryFlags.SPRINT_UNLOCKED),
		"the same trigger fires once its flag is set, even with the player already inside")
	await Voice.sequence_finished

	var objectives: Array[String] = []
	GameState.objective_changed.connect(func(text: String) -> void: objectives.append(text))
	GameState.reset()
	GameState.set_objective("A")
	GameState.set_objective("A")
	GameState.set_objective("B")
	check(objectives == ["", "A", "B"], "objectives update in order, without duplicates (%s)" % [objectives])
	await _optional_encounter_tests()


## Scene 5's sound from the floor above (owner, 4 Dec 2026: "a subtle optional
## sound"): it never takes control away or changes the objective, its lines
## come in order (the last one not once he is at the generator door), and
## nothing in the building waits for it.
func _optional_encounter_tests() -> void:
	await _fresh_level()
	var run := await _run_scene5(false)
	check(run.heard == ["heard", "moving on"]
		and run.sounds == ["creak_above.wav -4", "footstep_heavy.wav 0", "footstep_heavy.wav -12"],
		"the optional sound above: creak, step, his lines in order, the faint step (%s, %s)" % [run.heard, run.sounds])
	check(run.from_source, "the sounds come from the source above him, not from the player")
	check(not run.locked and run.moved > 0.3,
		"it never takes control away: he walks on through it (%.2f m)" % run.moved)
	check(run.objective == "Go down to the basement" and run.flags == [StoryFlags.SOUND_ABOVE_HEARD],
		"it changes no objective and sets no other flag (%s, %s)" % [run.objective, run.flags])

	await _fresh_level()
	run = await _run_scene5(true)
	check(run.heard == ["heard"], "once he has reached the generator door it does not send him on to it (%s)" % [run.heard])

	var building := (load("res://levels/building/building_greybox.tscn") as PackedScene).instantiate()
	var waits_on: Array[String] = []
	var sound_above: StoryTrigger = null
	for node in building.find_children("*", "", true, false):
		if node is StoryTrigger and StoryFlags.SOUND_ABOVE_HEARD in (node as StoryTrigger).required_flags:
			waits_on.append(node.name)
		if node is StoryTrigger and StoryFlags.SOUND_ABOVE_HEARD in (node as StoryTrigger).set_flags:
			sound_above = node
		if node is Door and (node as Door).unlock_flag == StoryFlags.SOUND_ABOVE_HEARD:
			waits_on.append(node.name)
		if node is FlagReveal and (node as FlagReveal).reveal_flag == StoryFlags.SOUND_ABOVE_HEARD:
			waits_on.append(node.name)
	check(waits_on.is_empty(), "no trigger, door or reveal in the building waits for it, so missing it blocks nothing (%s)" % [waits_on])
	check(sound_above != null and sound_above.objective.is_empty() and not sound_above.hold_player_during_lines
		and is_zero_approx(sound_above.hold_player_seconds),
		"its trigger in the building holds nobody and sets no objective")
	building.free()


## Runs Scene5Sequence in the sandbox with the player walking. `at_door`: he
## reaches the generator door while it plays.
func _run_scene5(at_door: bool) -> Dictionary:
	var source := Marker3D.new()
	_level.add_child(source)
	source.global_position = _player.global_position + Vector3(0.0, 3.5, 0.0)
	var scene5 := Scene5Sequence.new()
	scene5.source = source
	scene5.creak_sound = load("res://assets/audio/sfx/creak_above.wav")
	scene5.step_sound = load("res://assets/audio/sfx/footstep_heavy.wav")
	var heard_line := DialogueLine.new()
	heard_line.text = "heard"
	heard_line.duration = 1.0
	var moving_on_line := DialogueLine.new()
	moving_on_line.text = "moving on"
	moving_on_line.duration = 1.0
	scene5.lines_heard = [heard_line]
	scene5.lines_moving_on = [moving_on_line]
	_level.add_child(scene5)
	var audio := scene5.find_children("*", "AudioStreamPlayer3D", false, false)[0] as AudioStreamPlayer3D

	var run := {heard = [], flags = [], sounds = [], from_source = true, locked = false, moved = 0.0, objective = ""}
	var record_line := func(line: DialogueLine) -> void: run.heard.append(line.text)
	var record_flag := func(flag: StringName, _value: bool) -> void: run.flags.append(flag)
	Voice.line_started.connect(record_line)
	GameState.set_objective("Go down to the basement")
	GameState.flag_changed.connect(record_flag)
	var start := _player.global_position
	var timer := get_tree().create_timer(9.0)          # the whole of it, and a little more
	GameState.set_flag(StoryFlags.SOUND_ABOVE_HEARD)
	var walk_frames := 30
	Input.action_press(&"move_forward")
	while timer.time_left > 0.0:
		await get_tree().physics_frame
		walk_frames -= 1
		if walk_frames == 0:
			Input.action_release(&"move_forward")
		run.locked = run.locked or _player.is_input_locked()
		if audio.stream:
			var sound := "%s %d" % [audio.stream.resource_path.get_file(), roundi(audio.volume_db)]
			if run.sounds.is_empty() or run.sounds.back() != sound:
				run.sounds.append(sound)
				run.from_source = run.from_source and audio.global_position.distance_to(source.global_position) < 0.01
		if at_door and run.heard.size() == 1 and not GameState.has_flag(StoryFlags.GENERATOR_DOOR_TRIED):
			GameState.flag_changed.disconnect(record_flag)
			GameState.set_flag(StoryFlags.GENERATOR_DOOR_TRIED)
			GameState.flag_changed.connect(record_flag)
	Input.action_release(&"move_forward")
	run.moved = Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	run.objective = GameState.objective
	Voice.line_started.disconnect(record_line)
	GameState.flag_changed.disconnect(record_flag)
	return run


# --- Props -------------------------------------------------------------------

func _prop_tests() -> void:
	section("Props")
	await _fresh_level()
	var tv := _level.get_node("TV") as HauntedTV
	var screen := tv.find_child("*Screen*", true, false) as MeshInstance3D
	var picture := screen.material_override as ShaderMaterial
	tv.glimpse_every = Vector2(0.1, 0.1)      # glimpse of the room as soon as it's back on
	tv.glimpse_length = Vector2(5.0, 5.0)
	tv.glimpse_range = 1000.0
	await seconds(0.2)
	check(float(picture.get_shader_parameter(&"power")) > 0.99, "the TV's screen shows a picture while it's on")
	tv.get_node("Interactable").interact(_player)
	check(not tv.is_on, "TV switches off")
	await seconds(0.5)
	check(is_zero_approx(float(picture.get_shader_parameter(&"power"))) and not (tv.get_node("Body/ScreenLight") as Light3D).visible,
		"switched off, the picture collapses and the screen goes dark")
	await seconds(tv.restart_delay.y)
	check(tv.is_on, "TV turns itself back on")
	await seconds(0.6)
	var feed := tv.get_node("FeedViewport") as SubViewport
	var screen_hidden := (feed.get_node("FeedCamera") as Camera3D).cull_mask & screen.layers == 0
	check(tv.is_glimpsing() and feed.render_target_update_mode == SubViewport.UPDATE_ALWAYS and screen_hidden,
		"through the snow the TV shows the room (its feed camera never films the screen itself)")

	# Godot 4.7 lets an AudioStreamGenerator die under a playback that the audio
	# thread still mixes once more: it then reads freed memory, which crashed or
	# hung the game on exit (godotengine/godot#92349). The TV must not allow it.
	var spare := (load("res://props/tv/haunted_tv.tscn") as PackedScene).instantiate() as HauntedTV
	_level.add_child(spare)
	var static_player := spare.get_node("StaticPlayer") as AudioStreamPlayer3D
	var static_playback := static_player.get_stream_playback()
	var generator: WeakRef = weakref(static_player.stream)
	spare.free()
	check(static_playback != null and generator.get_ref() != null,
		"the generator behind the TV's static lives as long as its playback, also once the TV is gone")
	static_playback = null
	var freed_by := Time.get_ticks_msec() + 3000
	while generator.get_ref() != null and Time.get_ticks_msec() < freed_by:
		await get_tree().process_frame
	check(generator.get_ref() == null, "and it is freed once the audio server has let that playback go")

	var pickup := _level.get_node("Necklace") as PickupItem
	pickup.get_node("Interactable").interact(_player)
	await frames(2)
	check(_player.inspector.is_active() and _player.inspector.current_item.id == &"necklace",
		"necklace opens in the inspector")
	_player.inspector.close()
	await frames(2)
	check(GameState.has_item(&"necklace") and GameState.has_flag(StoryFlags.HAS_NECKLACE),
		"necklace is collected after inspecting")
	skip("generator key unlocks the generator-room door", "Scene 6-11 key/generator not built yet")


# --- Doors -------------------------------------------------------------------

func _door_tests() -> void:
	section("Doors")
	await _fresh_level()
	var door := _level.get_node("Door307") as Door
	door.interactable.interact(_player)          # first try: "it's locked"
	for i in door.hits_to_breach + 6:            # slow, half-hearted taps
		door.interactable.interact(_player)
		await seconds(1.5)
	check(door.locked, "slow tapping does NOT break the door (needs a real burst)")
	var taps := 0
	while door.locked and taps < door.hits_to_breach * 2:
		door.interactable.interact(_player)
		taps += 1
		await frames(6)
	check(not door.locked and door.is_open, "rapid tapping breaks it (%d taps)" % taps)
	await frames(30)
	var problems := CollisionAudit.run(door)
	check(problems.is_empty(), "an opened door's collision moves with it", "; ".join(problems))

	# An ajar door must never block the way.
	var gate := DOOR.instantiate() as Door
	gate.start_angle_degrees = 35.0
	gate.push_open_on_contact = true
	gate.position = Vector3(-3.0, 0.0, -6.0)
	_level.add_child(gate)
	await frames(3)
	check(gate.interactable.prompt == gate.push_prompt, "ajar door offers 'Push open'")
	gate.interactable.interact(_player)
	await seconds(1.2)
	check(gate.is_open and not gate.is_ajar and is_equal_approx(rad_to_deg(gate.hinge.rotation.y), gate.open_angle_degrees),
		"interacting with an ajar door opens it fully (not closed)")

	# The audit must catch the bug that hid the gate's collision.
	check(not _solid_at(gate, 0.0) and _solid_at(gate, gate.open_angle_degrees),
		"pushed-open door: doorway is physically clear, collision is where the door is drawn")

	# Reproduce the gate bug (ajar at creation + sync_to_physics) and prove the
	# audit and the probe both catch it.
	var bad := DOOR.instantiate() as Door
	(bad.get_node("Hinge/Panel") as AnimatableBody3D).sync_to_physics = true
	bad.start_angle_degrees = 35.0
	bad.position = Vector3(-3.0, 0.0, -2.0)  # placed before entering the scene, like level doors
	_level.add_child(bad)
	await frames(3)
	bad.open()
	await seconds(1.2)
	check(not CollisionAudit.run(bad).is_empty(), "audit catches collision left behind by an opened door")
	check(_solid_at(bad, 0.0), "doorway probe catches the same bug (closed-position collision still solid)")

	# The compound gate (swings_both_ways): pushed from either side, it swings
	# away from him (owner's playtest list, point 10: it bangs shut behind him,
	# and run out through it, its leaf must not trap him in the yard).
	var both := DOOR.instantiate() as Door
	both.swings_both_ways = true
	both.open_angle_degrees = 100.0
	both.position = Vector3(3.0, 0.0, -6.0)
	_level.add_child(both)
	await frames(3)
	var swung: Array[float] = []
	for side: float in [-1.0, 1.0]:
		var who := Node3D.new()
		_level.add_child(who)
		who.global_position = both.global_transform * Vector3(side * 0.8, 1.0, -0.5)
		both.open(who)
		await seconds(1.2)
		swung.append(rad_to_deg(both.hinge.rotation.y))
		# Where its free edge went, in the door's frame: away from him.
		var edge := both.global_transform.affine_inverse() * (both.hinge.global_transform * Vector3(0, 0, -0.98))
		check(signf(edge.x) == -side and both.is_open, "a both-ways door pushed from its %s side swings away (%.0f deg)"
			% ["-X" if side < 0 else "+X", swung.back()])
		both.close()
		await seconds(1.2)
		who.queue_free()
	check(is_equal_approx(absf(swung[0]), 100.0) and is_equal_approx(swung[0], -swung[1]), "the same angle each way (%s)" % [swung])


# --- Padlocked doors ---------------------------------------------------------

## A door bolted and padlocked from outside, swinging the given way.
func _new_padlocked_door(open_angle: float) -> Door:
	var door := DOOR.instantiate() as Door
	door.open_angle_degrees = open_angle
	door.padlocked = true
	door.breachable = true           # a padlock overrules it
	return door


## A door that is locked and nothing more.
func _new_locked_door() -> Door:
	var door := DOOR.instantiate() as Door
	door.locked = true
	return door


## Door.padlocked (owner, 2 Dec 2026: a padlock on every door that never
## opens): the door is locked for good, says so before it is tried, and
## carries a bolt and padlock on the face it does not swing toward.
func _padlock_tests() -> void:
	section("Padlocked doors")
	await _fresh_level()
	var x := -3.0
	for swing: float in [-100.0, 100.0]:
		var door := _new_padlocked_door(swing)
		door.position = Vector3(x, 0.0, -6.0)
		x += 1.5
		_level.add_child(door)
		await frames(3)
		# Where the open panel ends up, seen from the hinge: the bolt goes on the other face.
		var swing_side := signf((Basis(Vector3.UP, deg_to_rad(swing)) * Vector3.FORWARD).x)
		var way := "swinging to %s" % ("+X" if swing_side > 0.0 else "-X")
		check(door.locked and not door.breachable and door.interactable.prompt == door.padlocked_prompt
			and door.padlocked_prompt == "Padlocked",
			"a padlocked door (%s) is locked, can't be forced, and says 'Padlocked' before it has been tried" % way)

		var bolt := door.get_node_or_null("Hinge/Panel/Padlock") as Node3D
		var panel_size := Door.PANEL_SIZE
		var box := AABB()
		var visual_only := bolt != null and bolt.find_children("*", "CollisionObject3D", true, false).is_empty()
		if bolt:
			var first := true
			for mesh: MeshInstance3D in bolt.find_children("*", "MeshInstance3D", true, false):
				var mesh_box := door.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
				box = mesh_box if first else box.merge(mesh_box)
				first = false
				visual_only = visual_only and mesh.is_in_group(&"visual_only")
			visual_only = visual_only and not first
		# In the door's own frame: the panel's faces are at x = +-thickness / 2, its latch edge is the far end along -Z.
		var off_face := (box.end.x + panel_size.x / 2.0) if swing_side > 0.0 else (box.position.x - panel_size.x / 2.0)
		var past_latch := (door.panel.position.z - panel_size.z / 2.0) - box.position.z
		check(bolt != null and bolt.get_parent() == door.panel and absf(off_face) < 0.001
			and box.position.y > 1.1 and box.end.y < 1.3 and past_latch > 0.03 and past_latch < 0.05,
			"its bolt and padlock hang on the panel, on the face it does not swing toward, about 1.25 m up, the rod shot past the latch edge",
			"%.3f m off that face, %.2f..%.2f m up, rod %.3f m past the latch edge" % [off_face, box.position.y, box.end.y, past_latch])
		var problems := CollisionAudit.run(door)
		check(visual_only and problems.is_empty(), "the padlock adds no collision: the door's collision still matches its panel",
			"; ".join(problems))

		door.interactable.interact(_player)            # the first try
		var taps := 0
		while taps < door.hits_to_breach * 2:
			door.interactable.interact(_player)
			taps += 1
			await frames(6)
		door.open()
		await seconds(0.5)
		check(door.locked and not door.is_open and is_zero_approx(door.hinge.rotation.y)
			and door.interactable.prompt == door.padlocked_prompt,
			"%d rapid taps and a call to open() leave it shut, and it still says 'Padlocked'" % taps)

	var plain := _new_locked_door()
	plain.position = Vector3(x, 0.0, -6.0)
	_level.add_child(plain)
	await frames(3)
	check(not plain.has_node("Hinge/Panel/Padlock") and plain.interactable.prompt == plain.open_prompt,
		"a door that is only locked carries no padlock and gives nothing away before it is tried")

	# Owner, 5 Dec 2026: "when I open the locked doors which cannot be opened it
	# does not make any sound". Tried, a locked door rattles in its lock (every
	# time); a padlocked one clanks its bolt and padlock.
	var audio := plain.get_node("Audio") as AudioStreamPlayer3D
	var heard: PackedStringArray = []
	for attempt in 3:
		audio.stop()
		plain.interactable.interact(_player)
		await frames(2)
		heard.append(audio.stream.resource_path.get_file() if audio.playing and audio.stream else "silence")
	check(heard == PackedStringArray(["door_locked_rattle.wav", "door_locked_rattle.wav", "door_locked_rattle.wav"]),
		"a locked door rattles in its lock each time it is tried (%s)" % ", ".join(heard))
	var bolted := _new_padlocked_door(-100.0)
	bolted.position = Vector3(x + 1.5, 0.0, -6.0)
	_level.add_child(bolted)
	await frames(3)
	var bolted_audio := bolted.get_node("Audio") as AudioStreamPlayer3D
	bolted.interactable.interact(_player)
	await frames(2)
	var clank := bolted_audio.stream.resource_path.get_file() if bolted_audio.playing and bolted_audio.stream else "silence"
	check(clank == "padlock_rattle.wav", "a padlocked door clanks its bolt and padlock when tried (%s)" % clank)


# --- Doors a story flag unlocks ----------------------------------------------

## A door that waits for `flag`, to stand ajar at `ajar` degrees afterwards.
func _new_flag_door(flag: StringName, ajar: float, at: Vector3) -> Door:
	var door := DOOR.instantiate() as Door
	door.unlock_flag = flag
	door.start_angle_degrees = ajar
	door.push_open_on_contact = true
	door.position = at
	return door


## Door.unlock_flag (the optional flats that open after 307): locked like any
## other door until the story sets the flag, then unlocked and standing ajar.
func _door_flag_tests() -> void:
	section("Doors a story flag unlocks")
	await _fresh_level()
	var flag := &"test_door_released"
	var door := _new_flag_door(flag, -12.0, Vector3(-3.0, 0.0, -6.0))
	_level.add_child(door)
	await frames(3)
	check(door.locked and not door.is_open and not door.is_ajar and is_zero_approx(door.hinge.rotation.y)
		and door.interactable.prompt == door.open_prompt and not door.has_node("Hinge/Panel/Padlock"),
		"before its flag the door is shut and locked, carries no padlock and gives nothing away")

	door.interactable.interact(_player)            # the first try
	var taps := 0
	while taps < door.hits_to_breach * 2:
		door.interactable.interact(_player)
		taps += 1
		await frames(6)
	door.open()
	door._on_push_zone_body_entered(_player)
	await seconds(0.5)
	check(door.locked and not door.is_open and is_zero_approx(door.hinge.rotation.y)
		and door.interactable.prompt == door.locked_prompt,
		"tried, tapped %d times and walked into, it stays shut and says 'Locked'" % taps)

	GameState.set_flag(&"test_some_other_flag")
	await seconds(0.5)
	check(door.locked and is_zero_approx(door.hinge.rotation.y), "another story flag does not unlock it")

	var audio := door.get_node("Audio") as AudioStreamPlayer3D
	audio.stop()                                   # the last try's rattle (a locked door rattles since 5 Dec 2026)
	GameState.set_flag(flag)
	await frames(2)
	var silent := not audio.playing
	await seconds(2.5)
	check(not door.locked and door.is_open and door.is_ajar and absf(rad_to_deg(door.hinge.rotation.y) + 12.0) < 0.01
		and door.interactable.prompt == door.push_prompt,
		"when its flag is set it unlocks and comes to stand ajar (12 degrees), offering 'Push open'",
		"locked %s, ajar %s, %.2f degrees, prompt '%s'" % [door.locked, door.is_ajar, rad_to_deg(door.hinge.rotation.y), door.interactable.prompt])
	check(silent, "it does so without a sound")
	var problems := CollisionAudit.run(door)
	check(problems.is_empty() and _solid_at(door, -12.0) and not _solid_at(door, 40.0),
		"its collision has turned with the panel", "; ".join(problems))

	door._on_push_zone_body_entered(_player)
	await seconds(1.2)
	check(door.is_open and not door.is_ajar and is_equal_approx(rad_to_deg(door.hinge.rotation.y), door.open_angle_degrees),
		"walked into, it swings fully open")

	var late := _new_flag_door(flag, -12.0, Vector3(1.5, 0.0, -6.0))
	_level.add_child(late)
	await frames(3)
	check(not late.locked and late.is_ajar and absf(rad_to_deg(late.hinge.rotation.y) + 12.0) < 0.01
		and late.interactable.prompt == late.push_prompt,
		"a door that enters the level after its flag was set starts unlocked and ajar")

	GameState.set_flag(flag, false)
	var plain := _new_flag_door(flag, 0.0, Vector3(-1.5, 0.0, -6.0))
	_level.add_child(plain)
	await frames(3)
	var was_locked := plain.locked
	GameState.set_flag(flag)
	await seconds(0.5)
	check(was_locked and not plain.locked and not plain.is_open and is_zero_approx(plain.hinge.rotation.y)
		and plain.interactable.prompt == plain.open_prompt,
		"one with no ajar angle is unlocked by its flag and stays shut, offering 'Open'")

	GameState.set_flag(flag, false)
	var sealed := _new_flag_door(flag, -12.0, Vector3(0.0, 0.0, -6.0))
	sealed.padlocked = true
	_level.add_child(sealed)
	await frames(3)
	GameState.set_flag(flag)
	await seconds(2.5)
	check(sealed.locked and not sealed.is_open and is_zero_approx(sealed.hinge.rotation.y)
		and sealed.interactable.prompt == sealed.padlocked_prompt,
		"a padlock overrules the flag: that door never opens")
	GameState.set_flag(flag, false)
	GameState.set_flag(&"test_some_other_flag", false)


## Is there solid collision where the middle of the door panel would be at
## this hinge angle?
func _solid_at(door: Door, degrees: float) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = door.global_transform * (Basis(Vector3.UP, deg_to_rad(degrees)) * Vector3(0, 1.0, -0.5))
	return not door.get_world_3d().direct_space_state.intersect_point(query, 4).is_empty()


# --- Lift --------------------------------------------------------------------

## A landing's lift gate never opens in Part I (owner, 3 Dec 2026): tried, it
## rattles, its prompt changes and it says its lines once; it stays shut.
## FlagReveal (the blood trail's switch): hidden until its flag, asks the torch
## to stutter, shows its children mid-flicker, only once; already set at load
## = shown at once, no flicker.
func _flag_reveal_tests() -> void:
	section("Flag reveal")
	await _fresh_level()
	var flickers: Array[float] = []
	var on_flicker := func(duration: float) -> void: flickers.append(duration)
	Events.flashlight_flicker_requested.connect(on_flicker)
	var reveal := FlagReveal.new()
	reveal.reveal_flag = &"test_reveal"
	reveal.flicker_seconds = 0.6
	reveal.reveal_delay = 0.3
	var child := Node3D.new()
	reveal.add_child(child)
	var shown := [0]
	reveal.revealed.connect(func() -> void: shown[0] += 1)
	_level.add_child(reveal)
	await frames(2)
	check(not reveal.visible and not child.is_visible_in_tree(), "hidden (children too) until its flag is set")
	GameState.set_flag(&"some_other_flag")
	await frames(2)
	check(not reveal.visible and flickers.is_empty(), "another flag does nothing")
	GameState.set_flag(&"test_reveal")
	await frames(1)
	check(flickers == [0.6] and not reveal.visible, "its flag asks the torch to stutter for 0.6 s, before anything shows")
	await seconds(0.45)
	check(reveal.visible and child.is_visible_in_tree() and shown[0] == 1, "after reveal_delay it shows, once")
	GameState.set_flag(&"test_reveal", false)
	GameState.set_flag(&"test_reveal")
	await seconds(0.45)
	check(reveal.visible and shown[0] == 1 and flickers.size() == 1, "setting the flag again does not replay the reveal")
	var loaded := FlagReveal.new()
	loaded.reveal_flag = &"test_reveal"
	loaded.flicker_seconds = 0.6
	_level.add_child(loaded)
	await frames(1)
	check(loaded.visible and loaded.is_revealed and flickers.size() == 1, "flag already set when it loads: shown at once, no flicker")
	Events.flashlight_flicker_requested.disconnect(on_flicker)
	_player.flashlight.set_on(true, false)
	Events.flashlight_flicker_requested.emit(0.5)
	var energies: Array[float] = []
	for i in 12:
		await frames(2)
		energies.append(_player.flashlight.light_energy)
	check(energies.min() < _player.flashlight.on_energy * 0.5, "the player's torch answers a flicker request (min %.2f)" % energies.min())
	await seconds(1.6)


func _lift_tests() -> void:
	section("Lift")
	await _fresh_level()
	var gate := LIFT_GATE.instantiate() as LiftGate
	var said := DialogueLine.make("[test] the gate's line", "", 0.5)
	gate.tried_lines = [said]
	_level.add_child(gate)
	gate.global_position = Vector3(-2.5, 0.0, -5.2)     # facing +Z, toward the lobby spot
	var quiet := LIFT_GATE.instantiate() as LiftGate     # one with nothing to say
	_level.add_child(quiet)
	quiet.global_position = Vector3(2.5, 0.0, -5.2)
	var interactable := gate.get_node("Interactable") as Interactable
	var tried: Array[int] = []
	gate.tried.connect(func(count: int) -> void: tried.append(count))
	var lines: Array[DialogueLine] = []
	var record_line := func(line: DialogueLine) -> void: lines.append(line)
	Voice.line_started.connect(record_line)

	await _place(Vector3(-2.5, 0.02, -4.2), 0.0)       # 1 m in front of it, facing it
	await frames(3)
	check(_player.interactor.current == interactable and interactable.prompt == "Open the gate",
		"a lift gate can be aimed at and offers 'Open the gate'")
	var before := GameState.snapshot()
	var leaf := gate.get_node("Gate") as Node3D
	_player.interactor.try_interact(_player)
	await frames(2)
	check(gate.tries == 1 and tried == [1] and interactable.prompt == "Won't open",
		"tried, the gate won't open and its prompt says so")
	check(not is_zero_approx(leaf.position.x), "it rattles in its track")
	check(lines.size() == 1 and lines[0] == said, "the first try says the gate's line")
	await seconds(0.6)
	check(is_zero_approx(leaf.position.x), "and settles back where it was")
	if Voice.is_playing:
		await Voice.sequence_finished
	_player.interactor.try_interact(_player)
	await frames(2)
	check(gate.tries == 2 and tried == [1, 2] and lines.size() == 1, "a second try rattles it but says nothing again")
	check(GameState.snapshot() == before, "trying the gate changes no story state")

	Input.action_press(&"move_forward")
	await seconds(1.5)
	Input.action_release(&"move_forward")
	var front := gate.global_position.z - 0.074         # the gate's face, toward the player (+Z)
	check(_player.global_position.z > front and _player.global_position.z < front + 0.45,
		"walked into, the gate holds (player at z %.2f, gate face at %.2f)" % [_player.global_position.z, front])

	await _place(Vector3(2.5, 0.02, -4.2), 0.0)
	await frames(3)
	lines.clear()
	quiet.get_node("Interactable").interact(_player)
	await frames(2)
	check(quiet.tries == 1 and lines.is_empty(), "a gate without lines rattles and says nothing")
	Voice.line_started.disconnect(record_line)

	# The floor dial: its needle points at the mark it shows.
	var dial := FLOOR_DIAL.instantiate() as FloorDial
	_level.add_child(dial)
	dial.global_position = Vector3(0.0, 2.0, -5.0)
	var sweep := true
	for i in range(1, FloorDial.FLOORS.size()):
		sweep = sweep and FloorDial.needle_angle(FloorDial.FLOORS[i]) < FloorDial.needle_angle(FloorDial.FLOORS[i - 1])
	check(sweep and is_equal_approx(FloorDial.needle_angle("3"), deg_to_rad(-42.0)),
		"the dial's marks run B to 4, left to right")
	var off: PackedStringArray = []
	for floor_name: String in FloorDial.FLOORS:
		dial.showing = floor_name
		var needle := (dial.get_node("Needle") as Node3D).global_basis.y
		var mark := dial.get_node("Marks/Mark%s" % floor_name) as Node3D
		var to_mark := (mark.global_position - dial.global_position) * Vector3(1, 1, 0)
		var angle := rad_to_deg(needle.angle_to(to_mark))
		if angle > 2.0:
			off.append("%s: %.1f deg" % [floor_name, angle])
	check(off.is_empty(), "showing each floor, the needle points at that floor's mark", ", ".join(off))
	# Driven by the car (S2, M2): between two floors, between their marks.
	dial.point_at_storey(1.5)
	var between := rad_to_deg((dial.get_node("Needle") as Node3D).rotation.z) + 90.0
	check(is_equal_approx(between, (FloorDial.MARK_ANGLES[2] + FloorDial.MARK_ANGLES[3]) * 0.5) and dial.showing == "2",
		"with the car between the 1st and 2nd floors, the needle is between their marks (%.1f deg)" % between)
	dial.point_at_storey(3.0)
	check(dial.showing == "3" and is_equal_approx((dial.get_node("Needle") as Node3D).rotation.z, FloorDial.needle_angle("3")),
		"stopped at a floor, it points at that floor's mark")

	# S2 (M2): the lift folds its own gate back; he still cannot step into the shaft.
	var proxy := gate.get_node("DoorwayProxy") as StaticBody3D
	await gate.fold(true, 0.3)
	await frames(2)
	var squeezed := true
	for mesh: MeshInstance3D in gate.get_node("Gate").find_children("*", "MeshInstance3D", true, false):
		squeezed = squeezed and mesh.scale.x < 0.2
	var own_off := true
	for shape: CollisionShape3D in gate.get_node("Gate").find_children("*", "CollisionShape3D", true, false):
		own_off = own_off and shape.disabled
	check(gate.is_folded and squeezed and own_off and not (proxy.get_child(0) as CollisionShape3D).disabled
		and proxy.is_in_group(&"collision_proxy") and not (gate.get_node("Interactable") as Interactable).enabled,
		"folded back: drawn squeezed to its jamb, its own collider off, a named proxy holding the doorway")
	await _place(Vector3(-2.5, 0.02, -4.2), 0.0)
	Input.action_press(&"move_forward")
	await seconds(1.5)
	Input.action_release(&"move_forward")
	check(_player.global_position.z > gate.global_position.z - 0.1,
		"walked into the open doorway, he is held at its threshold (z %.2f)" % _player.global_position.z)
	await gate.fold(false, 0.3)
	await frames(2)
	var whole := true
	for mesh: MeshInstance3D in gate.get_node("Gate").find_children("*", "MeshInstance3D", true, false):
		whole = whole and is_equal_approx(mesh.scale.x, 1.0) and is_zero_approx(mesh.position.x)
	own_off = false
	for shape: CollisionShape3D in gate.get_node("Gate").find_children("*", "CollisionShape3D", true, false):
		own_off = own_off or shape.disabled
	check(not gate.is_folded and whole and not own_off and (proxy.get_child(0) as CollisionShape3D).disabled,
		"drawn across again, it is as it was")

	# The car and what hangs on its ropes move together (props/lift/lift_shaft.gd).
	var rig := Node3D.new()
	for part: String in ["Car", "CarRopes", "Counterweight", "CounterweightRopes"]:
		var piece := Node3D.new()
		piece.name = part
		rig.add_child(piece)
	var dials := Node3D.new()
	dials.name = "Dials"
	var car_dial := FLOOR_DIAL.instantiate() as FloorDial
	dials.add_child(car_dial)
	_level.add_child(dials)
	(rig.get_node("Car") as Node3D).position.y = 9.0
	(rig.get_node("Counterweight") as Node3D).position.y = 0.3
	rig.set_script(LiftShaft)
	(rig as LiftShaft).dials = dials
	_level.add_child(rig)
	var shaft := rig as LiftShaft
	await shaft.move_car(0, 0.6)
	var weight := rig.get_node("Counterweight") as Node3D
	var ropes := rig.get_node("CarRopes") as Node3D
	check(is_zero_approx(shaft.car.position.y) and is_equal_approx(weight.position.y, 9.3)
		and is_equal_approx(ropes.position.y + ropes.scale.y, shaft.shaft_top) and car_dial.showing == "G",
		"the car comes down: the counterweight goes up as far, the ropes still reach the top, the dial says G")


# --- The scares' props (the Japanese conversion, M2) ---------------------------------

## A point 1 m up in the middle of a doorway-sized thing, `through` metres
## in front of (+) or behind (-) its plane: is anything solid there?
func _solid_point(at: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at
	return not _level.get_world_3d().direct_space_state.intersect_point(query, 4).is_empty()


func _all_on_layer_one(node: Node) -> bool:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.layers != 1:
			return false
	return true


## The props M2's direct scares stand on: each does its thing where he can
## see it (layer 1), and what collides is what is drawn.
func _scare_prop_tests() -> void:
	section("Scares (M2): a sliding door run into its wall")
	await _fresh_level()
	var fusuma := SlidingDoor.new()
	fusuma.position = Vector3(0.0, 0.0, -6.0)
	_level.add_child(fusuma)
	await frames(3)
	var middle := fusuma.global_position + Vector3.UP * 1.0
	check(fusuma.is_open() and not _solid_point(middle)
		and fusuma.panel.position.is_equal_approx(fusuma.panel_at(1.0)),
		"it starts open, run into its wall: the doorway is clear")
	check(fusuma.panel.position.x - fusuma.panel.size.x * 0.5 > fusuma.width * 0.5,
		"open, nothing of it is left in the doorway (its lead edge %.3f m past the jamb)"
		% (fusuma.panel.position.x - fusuma.panel.size.x * 0.5 - fusuma.width * 0.5))
	var moved: Array[bool] = []
	fusuma.moved.connect(func(open: bool) -> void: moved.append(open))
	fusuma.slide(false, 0.3, true)
	await seconds(0.6)
	check(fusuma.is_shut() and _solid_point(middle) and moved == [false], "slid shut (hard), it fills the doorway")
	var lead := fusuma.panel.position.x - fusuma.panel.size.x * 0.5
	var trail := fusuma.panel.position.x + fusuma.panel.size.x * 0.5
	check(is_equal_approx(lead, -(fusuma.width * 0.5 - fusuma.gap)) and is_equal_approx(trail, fusuma.width * 0.5 + fusuma.overlap),
		"shut, a few mm short of the far jamb, and still in the wall at its own (%.3f..%.3f)" % [lead, trail])
	var report := CollisionAudit.run(fusuma)
	check(report.is_empty(), "its collider is the panel's own box, where it is drawn", "; ".join(report))
	check(_all_on_layer_one(fusuma), "it is drawn for his eyes")
	await _place(Vector3(0.0, 0.02, -4.8), 0.0)
	await frames(3)
	var reach := fusuma.get_node("Interactable") as Interactable
	check(_player.interactor.current == reach and reach.enabled, "shut, he can aim at it and slide it open")
	_player.interactor.try_interact(_player)
	await seconds(1.2)
	check(fusuma.is_open() and not _solid_point(middle) and not reach.enabled, "and it runs back into its wall")
	var frosted := SlidingDoor.new()
	frosted.look = SlidingPanel.Look.FROSTED
	frosted.start_open = false
	frosted.position = Vector3(3.0, 0.0, -6.0)
	_level.add_child(frosted)
	await frames(3)
	var glass := (frosted.panel.get_node("Infill") as MeshInstance3D).material_override as ShaderMaterial
	check(frosted.is_shut() and glass != null and glass.shader.resource_path.ends_with("frosted_glass.gdshader"),
		"a frosted door: glass that blurs what stands behind it")
	# Detailed (owner, 18 Dec 2026: "add proper detailing for the scares").
	var paper := (fusuma.panel.get_node("Infill") as MeshInstance3D).material_override as StandardMaterial3D
	check(paper != null and paper.albedo_texture != null and paper.albedo_texture.resource_path.contains("karakami")
		and fusuma.panel.has_node("InfillBack") and fusuma.panel.has_node("PullRim") and fusuma.panel.has_node("PullDishBack")
		and fusuma.panel.get_node("PullRim").is_in_group(&"visual_only"),
		"the fusuma: printed paper on both faces, a sunk pull in each, in a lacquered frame")
	var kick := frosted.panel.get_node_or_null("KickPanel") as MeshInstance3D
	var glass_box := (frosted.panel.get_node("Infill") as MeshInstance3D).get_aabb()
	check(kick != null and frosted.panel.has_node("Muntin") and frosted.panel.has_node("RailMid")
		and glass.get_shader_parameter(&"pattern") != null
		and frosted.panel.get_node("Infill").position.y + glass_box.position.y > kick.position.y,
		"the glass door: a wooden kick panel below, figured glass above it with a bar across")
	var t0 := Time.get_ticks_msec()
	await frosted.bang_open()
	check(frosted.is_open() and (Time.get_ticks_msec() - t0) * Engine.time_scale < 600.0,
		"banged open from the other side, it is in the wall at once (%d ms)" % int((Time.get_ticks_msec() - t0) * Engine.time_scale))

	section("Scares (M2): a closet (押入れ)")
	var closet := Closet.new()
	closet.position = Vector3(-3.0, 0.0, -7.0)
	_level.add_child(closet)
	await frames(3)
	check(closet.openness == 0.0 and closet.right.position.z > closet.left.position.z
		and absf(closet.right.position.x - closet.left.position.x) < closet.width * 0.5 + 0.01,
		"two panels on two tracks, shut, meeting in the middle")
	report = CollisionAudit.run(closet)
	check(report.is_empty(), "each panel collides as it is drawn", "; ".join(report))
	var peak := [0.0]
	var watch := func() -> void: peak[0] = maxf(peak[0], closet.openness)
	get_tree().physics_frame.connect(watch)
	await closet.rattle(2)
	get_tree().physics_frame.disconnect(watch)
	check(peak[0] > 0.05 and closet.openness == 0.0 and closet.bangs == 2,
		"knocked from inside, a panel jumps a hand's breadth and bangs shut, twice (%.2f)" % peak[0])
	var dust := closet.find_children("DustPuff*", "DustPuff", false, false)
	check(not dust.is_empty() and (dust[0] as DustPuff).emitting and (dust[0] as Node3D).position.y > closet.height - 0.1,
		"and old dust is shaken out of its top track (%d puffs)" % dust.size())
	await _place(closet.global_position + Vector3(0.4, 0.02, 1.1), 0.0)
	await frames(3)
	check(_player.interactor.current == closet.get_node("Interactable"), "he can aim at it")
	_player.interactor.try_interact(_player)
	await seconds(1.0)
	check(closet.openness > 0.99 and (closet.right.position.x - closet.left.position.x) < 0.01,
		"slid open: one panel stands in front of the other")
	var hider := Closet.new()
	hider.can_hide = true
	hider.position = Vector3(3.0, 0.0, -9.0)
	_level.add_child(hider)
	await frames(3)
	var hidden: Array[Player] = []
	hider.hidden.connect(func(who: Player) -> void: hidden.append(who))
	await hider.hide_player(_player)
	check(hider.occupant == _player and hidden == [_player] and hider.openness > 0.0 and hider.openness < 0.05
		and _player.is_input_locked(), "with room to hide, he shuts himself in, a slit left to look out of")
	check(await hider.search_open() == _player, "slid open by the Occupant: he is found")
	hider.reset()
	await frames(2)
	check(hider.occupant == null and not _player.is_input_locked() and hider.openness == 0.0, "reset: shut, empty, he is out")

	section("Scares (M2): water through a ceiling, water that climbs")
	var drip := CeilingDrip.new()
	drip.ceiling = 2.6
	drip.every = 0.5
	drip.position = Vector3(0.0, 0.0, -3.0)
	_level.add_child(drip)
	await frames(2)
	check(not drip.visible, "nothing shows until it starts")
	drip.start()
	var stain_before := drip.stain.scale.x
	await seconds(3.0)
	check(drip.visible and drip.drops >= 2 and drip.stain.scale.x > stain_before and _all_on_layer_one(drip),
		"started: the stain spreads, drops form, fall and ring on the floor, for his eyes (%d drops)" % drip.drops)
	var creep := WaterCreep.new()
	creep.points = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1.4, 0, -0.4), Vector3(1.4, 0, -0.45),
		Vector3(1.4, 1.5, -0.45)])
	creep.normals = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.BACK, Vector3.BACK])
	creep.position = Vector3(-2.0, 0.0, -2.0)
	_level.add_child(creep)
	await frames(2)
	check(creep.trail.mesh != null and not creep.trail.visible, "a trail along the floor and up: not there yet")
	await creep.flow(1.0)
	var aabb := creep.trail.get_aabb()
	check(creep.progress == 1.0 and creep.trail.visible and creep.trail.layers == 1 and aabb.size.y > 1.4,
		"it runs along the floor and climbs (%.2f m up), for his eyes" % aabb.size.y)

	section("Scares (M2): the gate's intercom, a bicycle knocked over")
	var intercom := Intercom.new()
	intercom.position = Vector3(2.0, 1.3, -10.0)
	_level.add_child(intercom)
	await frames(2)
	report = CollisionAudit.run(intercom)
	check(not intercom.is_lit() and report.is_empty(), "dark, its collider its housing", "; ".join(report))
	var call_label := intercom.get_node_or_null("CallLabel") as Label3D
	check(call_label != null and call_label.text == TextTable.ja("sign.intercom_call")
		and call_label.font.resource_path.ends_with("sign_bold.tres") and intercom.has_node("CameraRing")
		and intercom.has_node("Speaker") and intercom.has_node("Hood") and intercom.lamp.name == &"CallLight",
		"a real door station: camera, speaker holes, a hood, the call button in its light ring, 呼出 under it")
	var lit_seen := [false]
	var watch_lit := func() -> void: lit_seen[0] = lit_seen[0] or intercom.is_lit()
	get_tree().physics_frame.connect(watch_lit)
	await intercom.blink(1)
	get_tree().physics_frame.disconnect(watch_lit)
	check(lit_seen[0] and not intercom.is_lit() and intercom.blinks == 1, "its call light blinks once, and is dark again")
	var bike := (load("res://props/bicycle/bicycle.tscn") as PackedScene).instantiate() as Bicycle
	bike.position = Vector3(-1.0, 0.0, -9.0)
	_level.add_child(bike)
	await frames(2)
	check(CollisionAudit.run(bike).is_empty(), "a parked bicycle collides as its hull")
	await bike.knock_over()
	await frames(3)
	var lowest := INF
	for mesh: MeshInstance3D in bike.find_children("*", "MeshInstance3D", true, false):
		for v in mesh.mesh.get_faces():
			lowest = minf(lowest, (mesh.global_transform * v).y)
	report = CollisionAudit.run(bike)
	check(bike.fallen and absf(bike.rotation.x) > deg_to_rad(55.0) and absf(lowest) < 0.01 and report.is_empty(),
		"knocked over, it lies on its side on the ground, nothing under it (lowest %.3f m), its hull with it" % lowest,
		"; ".join(report))


## A beat's sight test (InvestigationBeat.in_sight, M2): facing something
## through a wall is not seeing it.
## A kit piece with OpenableParts on it, as gen_building.py places one.
func _furniture(path: String, at: Vector3, yaw: float, metal: bool = false, inside: Node3D = null,
		part: String = "") -> OpenableParts:
	var piece := (load(path) as PackedScene).instantiate()
	piece.set_script(OpenableParts)
	var furniture := piece as OpenableParts
	furniture.metal = metal
	furniture.position = at
	furniture.rotation.y = yaw
	if inside:
		inside.set_meta(&"part", part)
		furniture.add_child(inside)
	_level.add_child(furniture)
	return furniture


func _aim_at(point: Vector3) -> void:
	var look := point - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)


## Furniture whose drawers and doors open (owner, 18 Dec 2026: "the drawers
## in the cupboard and all that should be openable"): each part moves with
## its own collider, opens only as far as it is clear, and carries what is
## put in it.
func _openable_tests() -> void:
	section("Furniture that opens: a nightstand's drawer")
	await _fresh_level()
	var letters := Node3D.new()
	letters.name = "Letters"
	var stand := _furniture("res://assets/models/interior/Nightstand_Painted.glb", Vector3(0.0, 0.0, -6.0), 0.0,
		false, letters, "Drawer")
	await frames(3)
	var drawer := stand.part_named("Drawer")
	check(drawer != null and stand.parts.size() == 1 and drawer.drawer and drawer.amount == 0.0,
		"its one drawer is a part of its own, shut")
	check(drawer != null and drawer.body.get_parent() == drawer.pivot
		and stand.get_node_or_null("Nightstand_Painted_Drawer_Collision") == null
		and stand.get_node_or_null("Nightstand_Painted_Collision") is StaticBody3D,
		"its collider moves with it; the carcass keeps its own")
	var report := CollisionAudit.run(stand)
	check(report.is_empty(), "shut, every collider is where it is drawn", "; ".join(report))
	check(letters.get_parent() == drawer.pivot, "what was put in the drawer is in it")
	var shut_front := (drawer.pivot.get_node("Nightstand_Painted_Drawer") as MeshInstance3D).global_transform \
		* (drawer.pivot.get_node("Nightstand_Painted_Drawer") as MeshInstance3D).get_aabb()
	var letters_at := letters.global_position
	await _place(Vector3(0.0, 0.02, -4.9), 0.0)
	await _aim_at(stand.to_global(drawer.rest + Vector3(0.0, 0.0, drawer.box.end.z)))
	check(_player.interactor.current == drawer.handle and drawer.handle.prompt == "Open the drawer",
		"he aims at its front: \"%s\"" % drawer.handle.prompt)
	_player.interactor.try_interact(_player)
	await seconds(1.0)
	var open_box := (drawer.pivot.get_node("Nightstand_Painted_Drawer") as MeshInstance3D).global_transform \
		* (drawer.pivot.get_node("Nightstand_Painted_Drawer") as MeshInstance3D).get_aabb()
	var out := open_box.end.z - shut_front.end.z
	check(is_equal_approx(drawer.amount, 1.0) and absf(out - drawer.travel) < 0.005 and drawer.travel > 0.2,
		"it comes out of the front, %.2f m" % out)
	check(absf(open_box.position.x - shut_front.position.x) < 0.001 and absf(open_box.position.y - shut_front.position.y) < 0.001,
		"straight out: not up, not sideways")
	report = CollisionAudit.run(stand)
	check(report.is_empty(), "open, its collider came with it", "; ".join(report))
	check(_solid_point(stand.to_global(drawer.rest + Vector3(0.0, 0.0, drawer.travel))), "open, it is solid where it is drawn")
	check((letters.global_position - letters_at).is_equal_approx(Vector3(0.0, 0.0, drawer.travel)),
		"what is in it came out with it")
	check(drawer.handle.prompt == "Close the drawer", "and the prompt says \"%s\"" % drawer.handle.prompt)
	await _aim_at(stand.to_global(drawer.rest + Vector3(0.0, 0.0, drawer.travel - 0.05)))
	check(_player.interactor.current == drawer.handle, "open, he can look into it and push it shut")
	_player.interactor.try_interact(_player)
	await seconds(1.0)
	check(drawer.amount == 0.0 and drawer.pivot.position.is_equal_approx(drawer.rest), "pushed shut, it is back in")
	_player.head.rotation.x = 0.0

	section("Furniture that opens: a cupboard's drawer and door")
	var cupboard := _furniture("res://assets/models/interior/Cabinet_Painted.glb", Vector3(3.0, 0.0, -6.5), 0.0)
	await frames(3)
	var door := cupboard.part_named("DoorR")
	check(cupboard.parts.size() == 2 and door != null and not door.drawer and door.hinge == 1.0
		and cupboard.part_named("Drawer") != null, "a drawer and a door, hinged on its right")
	check(cupboard.open_part("DoorR", 0.3), "the door opens")
	await seconds(0.6)
	var door_mesh := door.pivot.get_node("Cabinet_Painted_DoorR") as MeshInstance3D
	var swung := door_mesh.global_transform * door_mesh.get_aabb()
	check(is_equal_approx(door.amount, 1.0) and swung.end.z > cupboard.global_position.z + 0.6
		and swung.size.x < 0.15, "it swings out on its hinge until it stands across the front (%.2f m out)"
		% (swung.end.z - cupboard.global_position.z))
	report = CollisionAudit.run(cupboard)
	check(report.is_empty(), "open, its collider swung with it", "; ".join(report))
	cupboard.close_part("DoorR", 0.3)
	await seconds(0.6)
	check(door.amount == 0.0 and door.pivot.transform.basis.is_equal_approx(Basis()), "and shuts")

	section("Furniture that opens: not into a wall, not into him")
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(2.0, 2.0, 0.1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	_level.add_child(wall)
	var turned := _furniture("res://assets/models/interior/Cabinet_Painted.glb", Vector3(-3.0, 0.0, -6.5), 0.0)
	await frames(2)
	var turned_door := turned.part_named("DoorR")
	wall.global_position = turned.global_position + Vector3(0.0, 1.0, turned_door.rest.z + turned_door.box.end.z + 0.1 + 0.05)
	await frames(3)
	check(not turned.open_part("DoorR") and turned.part_named("DoorR").amount == 0.0,
		"a cupboard with its face to a wall: the door will not open")
	var narrow := turned.clear_amount(turned.part_named("Drawer"))
	check(narrow < 1.0, "and its drawer only comes out as far as the wall lets it (%.2f of the way)" % narrow)
	wall.queue_free()
	await _place(stand.global_position + Vector3(0.0, 0.02, 0.65), 0.0)
	await frames(3)
	check(stand.clear_amount(stand.part_named("Drawer")) < 1.0, "a drawer does not come out through him either")

	section("Furniture that opens: a steel desk")
	var desk := _furniture("res://assets/models/household/Desk_Metal.glb", Vector3(0.0, 0.0, -8.6), 0.0, true)
	await frames(3)
	var names: Array = desk.parts.keys().map(func(k: StringName) -> String: return String(k).trim_prefix("Desk_Metal_"))
	names.sort()
	check(names == ["DrawerL1", "DrawerL2", "DrawerL3", "DrawerR1", "DrawerR2", "DrawerR3", "SlideL", "SlideR"],
		"six drawers and two writing slides: %s" % [names])
	var stuck: Array[String] = []
	for key: StringName in desk.parts:
		if not desk.open_part(String(key).trim_prefix("Desk_Metal_"), 0.2):
			stuck.append("%s (%.2f)" % [key, desk.clear_amount(desk.parts[key])])
	await seconds(0.5)
	report = CollisionAudit.run(desk)
	check(stuck.is_empty() and report.is_empty(), "all of them open, each collider with its part",
		"stuck %s; %s" % [stuck, "; ".join(report)])
	check(desk.part_named("SlideL").handle.prompt == "Push in", "a slide: \"Pull out\" / \"Push in\"")
	check(desk._sound(desk.part_named("DrawerR1"), true).resource_path.ends_with("drawer_metal_open.wav")
		and stand._sound(drawer, true).resource_path.ends_with("drawer_wood_open.wav")
		and cupboard._sound(door, false).resource_path.ends_with("cupboard_shut.wav"),
		"steel sounds like steel, wood like wood")


func _sight_tests() -> void:
	section("Scares (M2): facing a thing through a wall is not seeing it")
	await _fresh_level()
	var beat := InvestigationBeat.new()
	beat.player = _player
	_level.add_child(beat)
	await _place(Vector3(0.0, 0.02, -2.0), 0.0)
	var thing := _player.camera.global_position + Vector3(0.0, 0.0, -4.0)
	check(beat.looking_at(thing) > 0.95 and beat.in_sight(thing), "in the open, facing it, he sees it")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.2)
	shape.shape = box
	wall.add_child(shape)
	_level.add_child(wall)
	wall.global_position = Vector3(thing.x, thing.y, thing.z + 2.0)
	await frames(3)
	check(beat.looking_at(thing) > 0.95 and not beat.in_sight(thing), "a wall between: he faces it but does not see it")
	check(beat.in_sight(thing, [wall.get_rid()]), "unless the wall is what he is looking at")
	wall.queue_free()


## The Occupant's states (the plan's state machine, M2): each change is
## logged once, with the encounter it belongs to; gone is HIDDEN.
func _occupant_state_tests() -> void:
	section("The Occupant: what it is doing, logged")
	await _fresh_level()
	var it := (load("res://props/occupant/occupant.tscn") as PackedScene).instantiate() as Occupant
	_level.add_child(it)
	await frames(2)
	var heard: Array[String] = []
	it.state_changed.connect(func(encounter: StringName, state: Occupant.State) -> void:
		heard.append("%s:%s" % [encounter, Occupant.state_name(state)]))
	check(it.state == Occupant.State.HIDDEN and it.history.is_empty(), "it starts nowhere, nothing logged")
	it.appear(Vector3(0, 0, -5), Vector3.ZERO)
	it.act(Occupant.State.MANIFEST, &"lobby")
	it.act(Occupant.State.MANIFEST)
	it.act(Occupant.State.WITHDRAW)
	it.vanish()
	it.act(Occupant.State.OBSERVE, &"street")
	check(it.story() == PackedStringArray(["lobby:MANIFEST", "lobby:WITHDRAW", "lobby:HIDDEN", "street:OBSERVE"])
		and PackedStringArray(heard) == it.story(), "each change once, in order, with its encounter (%s)" % [it.story()])


## The two presences given a character (owner, 18 Dec 2026: "the ghost makes
## no screaming sound ... Maya should have a maniac laugh and says stop or get
## out ... and for the other ghost too there should be a scream ... make its
## character better"): the Occupant's head held wrong and jerking, its rattle
## and its shriek, the water dripping off it; Maya's laugh, cut off dead, and
## her cries; the almirah's doors that give when it tries them.
func _ghost_character_tests() -> void:
	section("The Occupant and Maya: their character")
	await _fresh_level()
	var it := (load("res://props/occupant/occupant.tscn") as PackedScene).instantiate() as Occupant
	_level.add_child(it)
	await frames(2)
	var skeleton := it.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	check(it.head != null and it.head.get_parent() == skeleton and skeleton.find_bone(&"head") >= 0
		and it.shriek_sound != null and it.rattle_sound != null,
		"it has a lean on its neck, a shriek and a rattle")
	it.appear(Vector3(0, 0, -5), Vector3.ZERO)
	await frames(3)
	var level := it.head.bent_degrees
	it.act(Occupant.State.MANIFEST, &"test")
	await seconds(3.5)
	var over := it.head.bent_degrees
	check(level < 0.5 and it.head.twitching and over > 25.0,
		"shown close, its head hangs over toward a shoulder (%.0f degrees) and jerks now and then" % over)
	check(it.rattles >= 1, "close, it rattles by itself every few seconds (%d)" % it.rattles)
	var drips := it.get_node("Drips") as CPUParticles3D
	check(drips.emitting, "water drips off it while it is in sight")
	InvestigationBeat.show_to(it, CameraLayers.bit(CameraLayers.BODY))
	await frames(2)
	check(not drips.emitting, "...not while it is only on a screen (407's TV)")
	InvestigationBeat.show_to(it, 1)
	it.act(Occupant.State.PURSUE)
	it.shriek()
	await frames(2)
	var rattles := it.rattles
	it.rattle()
	check(it.shrieks == 1 and it.rattles == rattles and it.head.target.x > 0.3,
		"coming at him it screams (no rattle over its scream) and drops its head forward")
	it.vanish()
	await frames(2)
	check(not drips.emitting and it.head.target == Vector3.ZERO, "gone: no drips, its head let go")
	it.queue_free()

	var maya := (load("res://props/ghost/maya_ghost.tscn") as PackedScene).instantiate() as MayaGhost
	_level.add_child(maya)
	await frames(2)
	maya.global_position = Vector3(0, 0, -4)
	maya.laugh(maya.laugh_sound, 2.0)
	check(maya.laugh_sound != null and maya.laughs == 1 and maya.is_laughing() and not maya.visible,
		"Maya laughs before she is seen")
	maya.appear(Vector3(0, 0, -4), Vector3.ZERO)
	maya.hush()
	check(not maya.is_laughing(), "seen, the laugh stops dead")
	maya.cry(load("res://assets/audio/sfx/maya_get_out.wav") as AudioStream, 5.0)
	maya.laugh(maya.ear, 0.0, 0.3)
	await seconds(0.6)
	check(maya.cries == 1 and maya.laughs == 2 and not maya.is_laughing(), "she cries out; a laugh given a length stops after it")
	var takes: Array[AudioStream] = []
	for take: AudioStream in [maya.laugh_sound, maya.answer, maya.ear, maya.bedroom]:
		maya.laugh(take, -6.0)
		var heard := (maya.get_node("Voice") as AudioStreamPlayer3D).stream
		if heard and not takes.has(heard):
			takes.append(heard)
	maya.hush()
	check(takes.size() == 4 and not maya.is_laughing(), "the upper flight, answer, ear and bedroom use four different performances")
	maya.vanish()
	var figure := maya.get_node("Figure") as Node3D
	var upright := figure.transform
	var face := figure.find_child("Maya_Head", true, false) as MeshInstance3D
	var teeth := figure.find_child("Maya_Teeth", true, false) as MeshInstance3D
	var hair := figure.find_child("Maya_Hair", true, false) as MeshInstance3D
	var cards := hair.mesh.surface_get_arrays(0)
	var atlas: PackedVector2Array = cards[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = cards[Mesh.ARRAY_INDEX]
	var collapsed := 0
	for i in range(0, indices.size(), 3):
		if atlas[indices[i]] == atlas[indices[i + 1]] and atlas[indices[i]] == atlas[indices[i + 2]]:
			collapsed += 1
	check(not indices.is_empty() and collapsed == 0,
		"both hair layers sample the strand atlas instead of a single transparent pixel (%d collapsed triangles)" % collapsed)
	for part: String in ["Maya_Eyes", "Maya_Lashes", "Maya_Teeth"]:
		var mesh := figure.find_child(part, true, false) as MeshInstance3D
		check(mesh != null and mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) == face.get_node_or_null(face.skeleton),
			"%s follows the same skeleton as Maya's face instead of staying in the rest pose" % part)
	var eyes := figure.find_child("Maya_Eyes", true, false) as MeshInstance3D
	var ghost_material := eyes.get_active_material(0) if eyes else null
	var black := ghost_material as StandardMaterial3D
	check(black != null and black.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		and black.albedo_color == Color.BLACK and black.albedo_texture == null and not black.emission_enabled,
		"ghost Maya has solid black eyes with no iris, pupil or torch reflection")
	var recording := (load("res://props/people/maya_recorded.tscn") as PackedScene).instantiate() as MayaRecorded
	_level.add_child(recording)
	var recorded_eyes := recording.find_child("Maya_Eyes", true, false) as MeshInstance3D
	var living := recorded_eyes.get_active_material(0) as StandardMaterial3D if recorded_eyes else null
	check(living != null and living == recording.eyes and living.albedo_texture != null
		and eyes != null and eyes.get_active_material(0) == ghost_material, "only the living Maya keeps her natural eye texture")
	recording.queue_free()
	await maya.peek(Vector3(1, 0, -3), _player.camera.global_position)
	await maya.grin()
	check(face.get("blend_shapes/Grin") == 1.0 and teeth.get("blend_shapes/Grin") == 1.0
		and hair.get("blend_shapes/Tangled") == 1.0, "the stair grin opens her lips and jaw together as her hair settles")
	maya.vanish()
	maya.appear(Vector3.ZERO, Vector3.FORWARD)
	check(figure.transform.is_equal_approx(upright) and face.get("blend_shapes/Grin") == 0.0
		and teeth.get("blend_shapes/Grin") == 0.0 and hair.get("blend_shapes/Tangled") == 0.0,
		"Maya stands upright again, without the grin or tangled hair, for later scenes")
	maya.queue_free()

	var almirah := (load("res://props/almirah/almirah.tscn") as PackedScene).instantiate() as Almirah
	_level.add_child(almirah)
	almirah.global_position = Vector3(3, 0, -6)
	# Let the frame that loaded the model finish before starting its 180 ms idle tween.
	await _settle()
	var hinge := almirah.get_node("HingeR") as Node3D
	var widest := 0.0
	almirah.jolt()
	for i in 12:
		await frames(1)
		widest = maxf(widest, absf(hinge.rotation.y))
	await seconds(0.4)
	check(widest > deg_to_rad(1.0) and widest < deg_to_rad(6.0) and is_zero_approx(hinge.rotation.y) and not almirah.is_open,
		"tried from outside, the almirah's doors give a finger's width (%.1f degrees) and clap shut" % rad_to_deg(widest))
	almirah.queue_free()


## The Occupant limps (owner, 21 Dec 2026: "it should walk sluggishly ... drag
## one of its legs ... walk in a creepy manner"; tools/blender/mh_gait.py):
## moved at WALK_SPEED its planted good foot stays put on the floor; the bad
## leg is hauled after it stiff, on its toes; each step its good foot falls
## and the bad one drags, heard; standing, it lurks on the good leg, the bad
## one behind it on its toes.
func _limp_tests() -> void:
	section("The Occupant limps")
	await _fresh_level()
	var it := (load("res://props/occupant/occupant.tscn") as PackedScene).instantiate() as Occupant
	_level.add_child(it)
	await frames(2)
	var anim := it.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := it.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var walk := anim.get_animation(&"Walk")
	check(walk != null and walk.loop_mode == Animation.LOOP_LINEAR and absf(walk.length - 1.1) < 0.05,
		"its Walk is a limp, a 1.1 s loop (%.2f s)" % (walk.length if walk else 0.0))
	it.appear(Vector3(0, 0, 0), Vector3(0, 0, -5))                  # facing -Z
	var at := func(bone: StringName, t: float) -> Vector3:
		anim.play(&"Walk")
		anim.seek(t, true)
		anim.pause()
		return it.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	# The good foot planted from its fall (0.3 of the cycle) to its lift: it
	# slides back under the figure at the pace the game moves it.
	var t1 := 0.4
	var t2 := 1.0
	var a: Vector3 = at.call(&"ball_l", t1)
	var b: Vector3 = at.call(&"ball_l", t2)
	var slide := (b.z - a.z) / (t2 - t1)
	check(absf(slide - Occupant.WALK_SPEED) < 0.03 and absf(b.x - a.x) < 0.01 and absf(b.y - a.y) < 0.01,
		"moved at its pace (%.2f m/s) its planted foot stays put (slides back %.3f m/s under it)" % [Occupant.WALK_SPEED, slide])
	check(Occupant.WALK_SPEED < 0.7, "it walks sluggishly: %.2f m/s, a third of its old walk (1.90)" % Occupant.WALK_SPEED)
	# Hauled up behind: the bad leg straight, the heel up, the toes on the floor.
	var hip: Vector3 = at.call(&"thigh_r", 0.62)
	var knee: Vector3 = at.call(&"calf_r", 0.62)
	var ankle: Vector3 = at.call(&"foot_r", 0.62)
	var ball: Vector3 = at.call(&"ball_r", 0.62)
	var bend := rad_to_deg((knee - hip).angle_to(ankle - knee))
	check(bend < 14.0 and ankle.y - ball.y > 0.1 and ball.y < 0.04 and ball.z > hip.z + 0.15,
		"its bad leg is dragged stiff (knee %.0f degrees), behind it on its toes (heel %.0f cm over the ball)"
			% [bend, (ankle.y - ball.y) * 100.0])
	# Its feet heard: a footfall and a drag each step.
	it.play(&"Walk")
	await seconds(2.25)
	check(it.footfalls == 2 and it.drags == 2, "each step its good foot falls and the bad one drags (%d, %d in two steps)"
		% [it.footfalls, it.drags])
	# Going somewhere: at its pace.
	var start := Time.get_ticks_msec()
	await it.limp_to(Vector3(0, 0, -1.27))
	var took := (Time.get_ticks_msec() - start) / 1000.0 * Engine.time_scale
	check(absf(took - 1.27 / Occupant.WALK_SPEED) < 0.25 and it.global_position.distance_to(Vector3(0, 0, -1.27)) < 0.01,
		"limp_to takes it there at its pace (%.1f s for 1.27 m)" % took)
	# Standing: on the good leg, the bad one behind on its toes.
	it.play(&"Idle")
	anim.seek(0.0, true)
	var good := it.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"ball_l")).origin)
	var bad := it.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"ball_r")).origin)
	var heel := it.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"foot_r")).origin)
	check(bad.z - good.z > 0.15 and heel.y - bad.y > 0.1, "standing, it lurks on its good leg, the bad one behind it on its toes")
	it.queue_free()
	var tall := (load("res://props/occupant/tall_figure.tscn") as PackedScene).instantiate() as Occupant
	check(not tall.limps, "the tall figure walks upright (no limp, no limp's sounds)")
	tall.free()


## Its run and its crawl (owner, 23 Dec 2026: "the footsteps of the ghost does not go
## well it does not crawl if i crawl ... make it crawl"; tools/blender/mh_gait.py):
## what is planted stays put, however fast it is moved each step is heard as it lands,
## and on its hands and knees it fits an air duct.
func _gait_tests() -> void:
	section("The Occupant runs and crawls")
	await _fresh_level()
	var it := (load("res://props/occupant/occupant.tscn") as PackedScene).instantiate() as Occupant
	_level.add_child(it)
	await frames(2)
	var anim := it.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := it.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	it.appear(Vector3.ZERO, Vector3(0, 0, -5))
	# Its bones as they are drawn: its arms are drawn out after the clip (Elongate).
	var drawn: Dictionary[StringName, Vector3] = {}
	var bones: Array[StringName] = [&"ball_l", &"ball_r", &"hand_l", &"hand_r", &"lowerarm_l", &"lowerarm_r", &"head", &"middle_03_l"]
	skeleton.skeleton_updated.connect(func() -> void:
		for bone in bones:
			drawn[bone] = it.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin))
	it.set_physics_process(false)
	var at := func(clip: StringName, u: float) -> Dictionary:
		anim.play(clip)
		anim.seek(u * anim.get_animation(clip).length, true)
		anim.pause()
		await frames(2)
		return drawn.duplicate()
	var run := anim.get_animation(&"Run")
	var crawl := anim.get_animation(&"Crawl")
	check(run != null and crawl != null and run.loop_mode == Animation.LOOP_LINEAR and crawl.loop_mode == Animation.LOOP_LINEAR,
		"it has a run and a crawl, looping")
	var a: Dictionary = await at.call(&"Run", 0.06)
	var b: Dictionary = await at.call(&"Run", 0.24)
	var slide: float = (b[&"ball_l"].z - a[&"ball_l"].z) / (0.18 * run.length)
	check(absf(slide - Occupant.RUN_SPEED) < 0.12, "run at its pace (%.1f m/s) the foot it stands on stays put (%.2f)" % [Occupant.RUN_SPEED, slide])
	a = await at.call(&"Crawl", 0.1)
	b = await at.call(&"Crawl", 0.5)
	slide = (b[&"hand_l"].z - a[&"hand_l"].z) / (0.4 * crawl.length)
	check(absf(slide - Occupant.CRAWL_SPEED) < 0.05 and absf(a[&"hand_l"].y - b[&"hand_l"].y) < 0.02,
		"crawling (%.1f m/s) so does the hand it leans on (%.2f)" % [Occupant.CRAWL_SPEED, slide])
	var wide := 0.0
	var widest := ""
	var tall := 0.0
	for i in 8:
		a = await at.call(&"Crawl", i / 8.0)
		for bone: StringName in [&"hand_l", &"hand_r", &"lowerarm_l", &"lowerarm_r", &"head"]:
			if absf(a[bone].x) > wide:
				wide = absf(a[bone].x)
				widest = "%s at %d/8" % [bone, i]
			tall = maxf(tall, a[bone].y)
	check(wide < 0.40 and tall + 0.14 < 0.72, "down on its hands it fits an air duct, 80 by 72 cm (elbows %.0f cm out, head %.0f cm up)" % [wide * 100.0, tall * 100.0], widest)
	it.set_physics_process(true)
	# Moved at any pace, its clip keeps up and every step is heard.
	for part: Array in [[&"Run", 3.3, 5.8], [&"Run", 2.0, 3.6], [&"Crawl", 0.75, 2.4]]:
		it.appear(Vector3(0, 0, 4), Vector3(0, 0, -5))
		it.act(Occupant.State.PURSUE, &"test")
		it.go(part[0] as StringName, 0.0)
		var pace := part[1] as float
		var heard := it.landed[part[0]]
		var for_s := 2.0
		var move := it.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		move.tween_property(it, "global_position", it.global_position + Vector3.FORWARD * pace * for_s, for_s)
		await move.finished
		var steps := it.landed[part[0]] - heard
		var due := for_s * pace / ((Occupant.GAITS[part[0]] as float) * anim.get_animation(part[0]).length) * (2.0 if part[0] == &"Run" else 3.0)
		check(absf(anim.speed_scale - pace / (Occupant.GAITS[part[0]] as float)) < 0.12 and absf(steps - due) <= 2.0,
			"%s at %.2f m/s: its legs keep that pace and its steps are heard as they land (%d of %.1f)" % [part[0], pace, steps, due],
			"clip at x%.2f" % anim.speed_scale)
	check((it.get_node("Breath") as AudioStreamPlayer3D).playing and it.is_crawling(), "after him, its breath is heard from where it is")
	it.vanish()
	await frames(2)
	check(not (it.get_node("Breath") as AudioStreamPlayer3D).playing and is_equal_approx(anim.speed_scale, 1.0), "gone, its breath with it")
	for id: StringName in [&"it_run", &"it_scuff", &"it_crawl", &"it_claw"]:
		check(Occupant.takes(id).size() >= 4, "%s: %d takes, no two steps alike" % [id, Occupant.takes(id).size()])
	it.queue_free()


## A mannequin (owner, 21 Dec 2026): the Occupant's bare body in pale plastic
## on its stand, held in a shop pose; woken, black down it from the head and
## drawn out into the Occupant; plastic again; in a corridor its head comes
## round toward him between glances.
func _mannequin_tests() -> void:
	section("Mannequins")
	await _fresh_level()
	var m := (load("res://props/mannequin/mannequin.tscn") as PackedScene).instantiate() as Mannequin
	m.water_level = 0.3
	_level.add_child(m)
	m.global_position = Vector3(0, 0, -4)
	await frames(3)
	var body := m.figure.find_child("Occupant_Body", true, false) as MeshInstance3D
	var cardigan := m.figure.find_child("Occupant_Cardigan", true, false) as MeshInstance3D
	var plastic := body.get_surface_override_material(0) as ShaderMaterial
	var anim := m.figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var shape := m.get_node("Body/Shape") as CollisionShape3D
	var mask := m.figure.find_child("Mannequin_Face_Detail", true, false) as MeshInstance3D
	var apron := m.figure.find_child("Mannequin_Apron_Detail", true, false) as MeshInstance3D
	var joint := mask.get_parent().get_parent() as BoneAttachment3D
	check(joint != null and joint.bone_name == &"head" and mask.is_visible_in_tree() and apron.is_visible_in_tree(),
		"the mould is attached to the moving head and the shop apron is visible")
	var dressed := cardigan.visible and cardigan.get_surface_override_material(0) is ShaderMaterial \
			and is_zero_approx(float((cardigan.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter(&"wet")))
	check(m.figure.visible and dressed and plastic != null
		and plastic.shader.resource_path.ends_with("mannequin_plastic.gdshader") and anim.assigned_animation == &"Mannequin"
		and not anim.is_playing() and m.figure.stretch.amount == 0.0 and not shape.disabled and not m.awake,
		"a mannequin: plastic skin, dressed in its clothes dry, held in a shop pose, a person's proportions, solid")
	var drawn_in := true
	for layer: StringName in Mannequin.LAYERS:
		var cloth := (m.figure.find_child(layer, true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		drawn_in = drawn_in and is_equal_approx(float(cloth.get_shader_parameter(&"swell")), Mannequin.LAYERS[layer])
	check(drawn_in and Mannequin.LAYERS[&"Occupant_Shirt"] < 0.0 and Mannequin.LAYERS[&"Occupant_Slacks"] < 0.0,
		"the shirt and slacks are drawn in under the cardigan, so they do not show through it")
	check(not m.figure.stretch.active and not m.figure.head.active and await _holds_still(m),
		"standing, nothing in its skeleton runs (every lamp near one drew its shadow again each frame)")
	m.wake()
	await seconds(Mannequin.WAKE_SECONDS * 0.5)
	var halfway := m.blackened
	check(not mask.is_visible_in_tree() and apron.is_visible_in_tree(), "the face disappears before the stain reaches the hem")
	await seconds(Mannequin.WAKE_SECONDS * 0.6 + 0.3)
	var own := body.get_surface_override_material(0) as ShaderMaterial
	check(m.figure.stretch.active and m.figure.head.active, "woken, its skeleton runs again")
	check(halfway > 0.2 and halfway < 0.8 and m.awake and is_equal_approx(m.figure.stretch.amount, 1.0)
		and own != null and own.shader.resource_path.ends_with("occupant.gdshader") and shape.disabled and not apron.is_visible_in_tree(),
		"woken, black comes down it from the head (%.0f%% halfway), it draws out, and it is the Occupant, off its stand"
			% (halfway * 100.0))
	m.figure.global_position += Vector3(0.6, 0, 0.3)
	var at := m.figure.global_position
	m.sleep()
	check(not m.awake and m.blackened == 0.0 and body.get_surface_override_material(0) == plastic
		and m.figure.global_position.distance_to(at) < 0.01 and m.figure.stretch.amount == 0.0
		and mask.is_visible_in_tree() and apron.is_visible_in_tree() and (m.get_node("Body") as StaticBody3D).global_position.distance_to(at) < 0.01,
		"asleep: plastic again where it stopped")
	check(not m.figure.stretch.active and not m.figure.head.active and await _holds_still(m), "and as still as before")
	m.reset()
	check(m.figure.position.length() < 0.01 and not shape.disabled and (m.get_node("Body") as StaticBody3D).position.length() < 0.01,
		"reset: the display and its collision return to the stand")
	m.queue_free()
	# In a corridor: first see it, then turn away.
	var w := (load("res://props/mannequin/mannequin.tscn") as PackedScene).instantiate() as Mannequin
	w.watching = true
	await _place(Vector3(0, 0.02, 0), PI)
	_level.add_child(w)
	w.global_position = _player.global_position + Vector3(0, 0, 3.0)
	w.rotation.y = PI / 2.0
	await frames(3)
	var before := w.figure.head.target.y
	var facing := _head_of(w)
	_player.rotation.y = 0.0
	await seconds(1.2)
	check(w.turns >= 1 and absf(w.figure.head.target.y - before) > 0.1,
		"a corridor mannequin: out of his sight, its head has come round toward him (%.0f degrees)"
			% rad_to_deg(absf(w.figure.head.target.y - before)))
	var came_round := rad_to_deg(facing.angle_to(_head_of(w)))
	check(came_round > 5.0 and not w.figure.head.active and await _holds_still(w),
		"the head itself is round (%.0f degrees), and still again" % came_round)
	w.set_empty_stand(true)
	await frames(2)
	check(not w.figure.visible and (w.get_node("Body/Shape") as CollisionShape3D).disabled, "no unseen body on the empty stand")
	w.set_empty_stand(false)
	await frames(2)
	check(w.figure.visible and not (w.get_node("Body/Shape") as CollisionShape3D).disabled, "the figure and its collision return together")
	w.queue_free()
	# The flooded room's noise meter (owner, 21 Dec 2026): on the HUD, fed by Events.
	var meter := get_tree().root.find_child("NoiseMeter", true, false) as NoiseMeter
	Events.noise_meter_changed.emit(0.5, 0.3, true)
	await seconds(0.8)
	var showing := meter != null and meter._alpha > 0.9 and is_equal_approx(meter.level, 0.5) and is_equal_approx(meter.cold, 0.3)
	Events.noise_meter_changed.emit(0.0, 0.0, false)
	await seconds(0.8)
	check(showing and meter._alpha < 0.05, "the HUD's noise meter shows how near he is to waking one and how cold he is, then goes")


func _head_of(m: Mannequin) -> Quaternion:
	var skeleton := m.figure.head.get_skeleton()
	return skeleton.get_bone_global_pose(skeleton.find_bone(&"head")).basis.get_rotation_quaternion()


## Whether its skeleton is left alone for half a dozen frames.
func _holds_still(m: Mannequin) -> bool:
	var moved := [0]
	var count := func() -> void: moved[0] += 1
	var skeleton := m.figure.head.get_skeleton()
	await frames(3)
	skeleton.skeleton_updated.connect(count)
	await frames(6)
	skeleton.skeleton_updated.disconnect(count)
	return moved[0] == 0


## The 3F stair-light breaker (owner, 22 Dec 2026: "very amateur looking"): a
## knife switch whose blades fall open when it trips and are pushed home again.
func _breaker_tests() -> void:
	section("Stair breaker")
	await _fresh_level()
	var b := (load("res://props/lights/stair_breaker.tscn") as PackedScene).instantiate() as StairBreaker
	_level.add_child(b)
	b.position = Vector3(0.0, 1.45, -4.0)
	await frames(2)
	var report := CollisionAudit.run(b)
	check(report.is_empty(), "its case and conduit collide as they are drawn", "; ".join(report))
	var handle := func() -> Vector3: return b.to_local(b.lever.global_transform * Vector3(0.0, 0.21, 0.0))
	var up: Vector3 = handle.call()
	check(not b.tripped and up.y > 0.14 and not b.fuse.visible and not (b.get_node("Glow") as OmniLight3D).visible,
		"as he finds it: its blades up, no fuse in the clips, its lamp dead")
	b.trip()
	await seconds(StairBreaker.FALL_SECONDS + 0.3)
	var down: Vector3 = handle.call()
	check(b.tripped and down.y < -0.2 and down.z > 0.1 and down.z < 0.19,
		"tripped: the blades hang open, clear of the case and within his reach (%.0f cm off the wall)" % (down.z * 100.0))
	b.fit_fuse()
	var caps := b.get_node("Fuse").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(b.fuse.visible and is_equal_approx(b.fuse.position.x, -0.127) and caps.get_aabb().size.y > 0.14, "the fuse stands in its clips")
	b.light_lamp(Color.GREEN)
	await b.reset()
	check(not b.tripped and (handle.call() as Vector3).distance_to(up) < 0.002 and (b.get_node("Glow") as OmniLight3D).light_color == Color.GREEN,
		"reset: he pushes them home, and its lamp is lit")
	b.trip(true)
	var at_once: Vector3 = handle.call()
	b.reset(true)
	check(at_once.distance_to(down) < 0.002 and (handle.call() as Vector3).distance_to(up) < 0.002, "or either at once (a loaded game)")
	b.queue_free()


func _relay_tests() -> void:
	section("Repair bay relay")
	await _fresh_level()
	var bank := RelayBank.new()
	_level.add_child(bank)
	var first := bank.buttons[0].get_node("Use") as Interactable
	first.interact(_player)
	check(not first.enabled and bank.phase == RelayBank.Phase.OFF, "the relay cannot be solved before the leak")
	bank.start()
	var order: Array[Interactable] = []
	for frame in 300:
		await frames(1)
		if bank.phase == RelayBank.Phase.INPUT:
			break
		for button in bank.buttons:
			var lens := button.material_override as StandardMaterial3D
			var target := button.get_node("Use") as Interactable
			if lens.emission.r > 1.0 and not order.has(target):
				order.append(target)
				target.interact(_player)
	if not check(order.size() == 3 and bank.phase == RelayBank.Phase.INPUT, "presses during the demonstration cannot solve it"):
		return
	for target in order:
		target.interact(_player)
	var glass := bank.buttons[0].material_override as StandardMaterial3D
	check(bank.phase == RelayBank.Phase.SOLVED and not first.enabled and glass.emission.g > 0.5,
		"all three contacts latch and stop accepting presses")
	GameState.set_flag(StoryFlags.POWER_OUT)
	var dark := glass.emission == Color.BLACK
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	check(dark and glass.emission.g > 0.5 and bank.phase == RelayBank.Phase.SOLVED,
		"the power cut extinguishes the panel; the generator relights it without another puzzle")


## Sample the imported paw pads, not the IK target curves left in Blender.
func _dog_gaits() -> void:
	section("Street dog foot plants")
	var dog := (load("res://assets/models/animals/Dog_Street.glb") as PackedScene).instantiate() as Node3D
	add_child(dog)
	var anim := dog.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := dog.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var paws := [&"Paw.L", &"Paw.R", &"Toe.L", &"Toe.R"]
	for gait: Array in [[&"Walk", StreetDog.WALK_SPEED, 0.60, [0.25, 0.75, 0.0, 0.5]],
			[&"Trot", StreetDog.TROT_SPEED, 0.45, [0.0, 0.5, 0.5, 0.0]],
			[&"Run", StreetDog.RUN_SPEED, 0.30, [0.45, 0.55, 0.0, 0.08]]]:
		anim.play(gait[0])
		anim.pause()
		var length := anim.get_animation(gait[0]).length
		var slip := 0.0
		var height := 0.0
		for i in paws.size():
			var bone := skeleton.find_bone(paws[i])
			var rest := skeleton.global_transform * skeleton.get_bone_global_rest(bone)
			var pad := rest.affine_inverse() * Vector3(rest.origin.x, 0.0, rest.origin.z - 0.025)
			var first := Vector3.ZERO
			for k in 5:
				var phase := lerpf(0.075, float(gait[2]) - 0.075, k / 4.0)
				anim.seek(fposmod(phase - float(gait[3][i]), 1.0) * length, true)
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone) * pad
				at.z -= phase * length * float(gait[1])
				if k == 0:
					first = at
				slip = maxf(slip, first.distance_to(at))
				height = maxf(height, absf(at.y))
		check(slip < 0.01 and height < 0.01, "%s: four planted paws stay within 1 cm of the same spot (%.1f mm slip, %.1f mm height)"
			% [gait[0], slip * 1000.0, height * 1000.0])
	dog.free()


func _pet_dog() -> void:
	section("Approach and pet a stray")
	await _fresh_level()
	await _place(Vector3(0, 0.02, 0), 0.0)
	var dog := (load("res://props/dog/street_dog.tscn") as PackedScene).instantiate() as StreetDog
	dog.position = Vector3(0, 0, -1.45)
	dog.rotation.y = PI
	Input.action_press(&"creep")
	await frames(3)
	_level.add_child(dog)
	await frames(8)
	var height := _player.head.position.y
	await _player.look_toward(dog.global_position + Vector3.UP * 0.48, 0.0)
	await frames(3)
	var used := _player.interactor.try_interact(_player)
	Input.action_release(&"creep")
	await seconds(0.7)
	var anim := dog.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	check(used and anim.current_animation == &"Pet" and _player.is_input_locked()
		and _player.head.position.y < height - 0.4 and dog.barks_done == 0,
		"a slow approach lets him kneel and pet the dog instead of provoking a bark",
		"used %s, state %d, clip %s, height %.2f, barks %d" % [used, dog.state, anim.current_animation, _player.head.position.y, dog.barks_done])
	var hand := dog.get_node_or_null("PettingArm") as Node3D
	if check(hand != null and hand.find_child("Protagonist_Body", true, false) is MeshInstance3D
		and hand.find_children("*", "MeshInstance3D", true, false).size() >= 2, "he reaches with his own hand and sleeve"):
		var rig := hand.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var knuckle := rig.find_bone("middle_01_l")
		var upper := rig.find_bone("lowerarm_l")
		var wrist := rig.find_bone("hand_l")
		var rest := rig.get_bone_global_rest(upper).origin.distance_to(rig.get_bone_global_rest(wrist).origin)
		var index := rig.find_bone("index_01_l")
		var before := rig.get_bone_pose_rotation(index)
		await seconds(0.6)
		check(before.angle_to(rig.get_bone_pose_rotation(index)) > 0.05, "his fingers open from the loose reach to lie against the dog's head")
		var glow := hand.find_children("*", "SpotLight3D", true, false)
		check(glow.size() == 1 and (glow[0] as SpotLight3D).light_energy > 0.2, "enough light on it to see it by at night")
		var posed := rig.get_bone_global_pose(upper).origin.distance_to(rig.get_bone_global_pose(wrist).origin)
		check(absf(posed - rest) < 0.001, "the forearm keeps its length as the wrist turns")
		var crown := dog.global_position - dog.global_basis.z * 0.36 + Vector3.UP * 0.72
		var first := rig.global_transform * rig.get_bone_global_pose(knuckle).origin
		await seconds(0.36)
		var palm := rig.global_transform * rig.get_bone_global_pose(knuckle).origin
		check(first.distance_to(palm) > 0.012 and palm.distance_to(crown) < 0.24
			and _player.camera.is_position_in_frustum(palm), "a visible stroke across the dog's head")
	await seconds(3.2)
	check(not dog.has_node("PettingArm") and is_zero_approx(_player.head.position.z)
		and is_equal_approx(_player.flashlight.light_energy, _player.flashlight.on_energy)
		and not _player.is_input_locked() and is_equal_approx(_player.head.position.y, height)
		and dog.state == StreetDog.State.CALM, "he stands back up and the dog stays calm")


## Two dogs stood pressed together at the edge of their patch for minutes: one
## faced out of it, the other at its side kept it from turning, and its steps
## on the spot counted as walking.
func _dog_not_stuck() -> void:
	section("Street dogs do not get stuck")
	await _fresh_level()
	var pair: Array[StreetDog] = []
	for x: float in [30.0, 30.345]:
		var dog := (load("res://props/dog/street_dog.tscn") as PackedScene).instantiate() as StreetDog
		dog.position = Vector3(x, 0, 30)
		dog.roam_area = AABB(Vector3(27, 0, 30), Vector3(6, 1, 6))
		_level.add_child(dog)
		dog.set_physics_process(false)
		pair.append(dog)
	pair[0].state = StreetDog.State.WANDER
	pair[0]._target = Vector3(30.5, 0, 33)
	pair[0].set_physics_process(true)
	await seconds(StreetDog.BLOCKED_PATIENCE * 0.5)
	var waiting := pair[0].state == StreetDog.State.WANDER and pair[0].global_position.distance_to(Vector3(30, 0, 30)) < 0.05
	await seconds(StreetDog.BLOCKED_PATIENCE)
	check(waiting and pair[0].state != StreetDog.State.WANDER and pair[0].body_gap(pair[1]) > 0.0,
		"facing out of its patch with another dog at its side, it waits, then gives up the walk")
	for dog in pair:
		dog.queue_free()


func _insect_tests() -> void:
	section("House insects")
	await _fresh_level()
	await _place(Vector3(0, 0.02, 0), 0.0)
	var bugs := preload("res://props/fx/house_insects.gd").new()
	bugs.player = _player
	bugs.position = Vector3(0, 3, -1)
	bugs.escape = Vector3(0.2, 0, -1.2)
	_level.add_child(bugs)
	await frames(3)
	check(not bugs.scattered and not bugs._sound.playing, "a nearby floor above cannot trigger the insects")
	check(bugs.find_children("*", "MeshInstance3D", true, false).all(func(part: MeshInstance3D) -> bool:
			return part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
		"and they throw no shadow (a feeler waving had every lamp near it draw its shadow again)")
	bugs.position.y = 0.0
	await frames(4)
	check(bugs.scattered and bugs._sound.playing, "the skitter starts with the escape")
	# Audio playback runs on the mixer clock, not the accelerated physics clock.
	await get_tree().create_timer(2.0, false, false, true).timeout
	check(bugs._bugs.all(func(bug: Node3D) -> bool: return not bug.visible and bug.position.z < -1.0)
		and not bugs._sound.playing, "under cover, no lingering bodies or looping footsteps",
		"audio playing %s; first insect %s, visible %s" % [bugs._sound.playing, bugs._bugs[0].position, bugs._bugs[0].visible])
	bugs.position.z = -6.0
	await seconds(6.5)
	check(not bugs.scattered and bugs._bugs[0].visible, "after he leaves the roaches come back out")
	var flies := preload("res://props/fx/house_insects.gd").new()
	flies.flies = true
	flies.player = _player
	flies.position = Vector3(0, 0.8, -1.1)
	_level.add_child(flies)
	await seconds(0.65)
	check(flies._bugs[0].position.y > 0.2 and flies._sound.playing, "flies rise and buzz when disturbed")
	flies.position.z = -5.0
	await seconds(2.5)
	check(flies._bugs[0].position.y < 0.22, "the swarm settles after he moves away")


## An old leak (CeilingDrip with autostart): dripping from the start, already
## its size, quiet, each gap its own; into a vessel, no puddle and no ring.
func _old_leak_tests() -> void:
	section("Drips: an old leak")
	await _fresh_level()
	var leak := CeilingDrip.new()
	leak.ceiling = 2.5
	leak.every = 0.8
	leak.every_jitter = 0.35
	leak.autostart = true
	leak.spread_seconds = 0.0
	leak.puddle_radius = 0.15
	leak.drip_volume_db = -15.0
	leak.drip_sound = load("res://assets/audio/sfx/water_drip.wav") as AudioStream
	_level.add_child(leak)
	leak.global_position = Vector3(0, 0, -6)
	await frames(2)
	check(leak.running and leak.visible and is_equal_approx(leak.puddle.scale.x, 0.15),
		"it drips from the start, its puddle already its size")
	await seconds(4.0)
	check(leak.drops >= 2, "a drop every second or two (%d in 4 s)" % leak.drops)
	var vessel := CeilingDrip.new()
	vessel.ceiling = 2.3
	vessel.every = 0.8
	vessel.autostart = true
	vessel.spread_seconds = 0.0
	vessel.puddle_radius = 0.0
	_level.add_child(vessel)
	vessel.global_position = Vector3(1, 0.2, -6)
	var ringed := false
	for i in 120:
		await frames(1)
		ringed = ringed or (vessel.get_node("Ring") as Node3D).visible
	check(vessel.drops >= 1 and not vessel.puddle.visible and not ringed, "into a vessel: no puddle, no ring")
	leak.queue_free()
	vessel.queue_free()


## The stairs that will not go up (StairsUp): while a beat asks it, a shut
## door is knocked on, not tried ("Knock"); battered from inside, it jumps in
## its frame and stays shut.
func _knocking_door_tests() -> void:
	section("A door that is knocked on, and battered")
	await _fresh_level()
	var door := (load("res://props/door/door.tscn") as PackedScene).instantiate() as Door
	door.padlocked = true
	_level.add_child(door)
	door.global_position = Vector3(4, 0, -8)
	await frames(2)
	check(door.interactable.prompt == "Padlocked", "a padlocked door says so")
	door.knock_sound = load("res://assets/audio/sfx/knock_single.wav") as AudioStream
	door.answers_knocks = true
	check(door.interactable.prompt == "Knock", "asked to answer knocks, it says \"Knock\"")
	var knocked := [0]
	door.knocked.connect(func() -> void: knocked[0] += 1)
	door.interactable.interact(_player)
	door.interactable.interact(_player)                 # a second press while knocking: one knocking
	await seconds(1.6)
	check(knocked[0] == 1 and door.locked and not door.is_open, "used, he knocks (three knocks, once); it stays shut")
	var rest := door.hinge.rotation.y
	var jumped := 0.0
	door.batter(load("res://assets/audio/sfx/door_pound.wav") as AudioStream)
	for i in 20:
		await frames(1)
		jumped = maxf(jumped, absf(door.hinge.rotation.y - rest))
	await seconds(0.6)
	check(jumped > deg_to_rad(0.5) and is_equal_approx(door.hinge.rotation.y, rest) and not door.is_open,
		"battered from inside, it jumps in its frame (%.1f degrees) and stays shut" % rad_to_deg(jumped))
	door.answers_knocks = false
	check(door.interactable.prompt == "Padlocked", "done with knocking, it is padlocked again")
	door.queue_free()


# --- The z-fight audit itself --------------------------------------------------

## A slab with its top 2 m up (or at `top`), `out` from the origin, and a
## one-sided sheet laid over the middle of it: `apart` metres above the slab's
## top, tipped by `tilt` radians about X, facing down if `flipped`, pushed
## `aside` metres along both X and Z. Returns what the audit says about the pair.
func _zfight_report(apart: float, tilt: float = 0.0, out: Vector3 = Vector3.ZERO, top: float = 2.0,
		flipped: bool = false, aside: float = 0.0) -> PackedStringArray:
	var stage := Node3D.new()
	add_child(stage)
	var slab := MeshInstance3D.new()
	slab.name = "Slab"
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 0.1, 1.0)
	slab.mesh = box
	slab.position = Vector3(out.x, top - 0.05, out.z)
	stage.add_child(slab)
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.4, 0.4)
	sheet.mesh = plane
	sheet.transform = Transform3D(Basis(Vector3.RIGHT, tilt + (PI if flipped else 0.0)), Vector3(out.x + aside, top + apart, out.z + aside))
	stage.add_child(sheet)
	var report := ZFightAudit.run(stage)
	stage.free()
	return report


## ZFightAudit decides whether two surfaces fight by how far apart they are
## where they overlap: under 1 mm is a fight, wherever in the level they are
## and whichever way they lean. (Until 2 Dec 2026 it compared plane offsets
## measured from the world origin, each rounded to a millimetre: a sheet 0.4 mm
## over a slab passed if the two heights rounded apart, and a face leaning by a
## hundredth of a degree was judged by where its plane would pass the origin,
## metres away. Flat 203's dustpan, whose pan lies 1.02 mm over the floor
## 10 m out, was reported; a sheet 0.3 mm over a floor 85 m out was not.)
func _zfight_audit_tests() -> void:
	section("Z-fight audit")
	var same := _zfight_report(0.0)
	check(same.size() == 1 and same[0].contains("Slab") and same[0].contains("Sheet"),
		"a sheet lying in the top face of a slab is reported once, naming both", "; ".join(same))
	check(_zfight_report(0.0015).is_empty(), "the same sheet 1.5 mm above the slab is not")
	var close := _zfight_report(0.0004, 0.0, Vector3.ZERO, 2.0003)
	check(close.size() == 1, "0.4 mm above it is, also where the two heights round to different millimetres (2.0003 m and 2.0007 m)",
		"; ".join(close))
	var leaning := _zfight_report(0.0015, -0.0003, Vector3(0.0, 0.0, 5.0))
	check(leaning.is_empty(), "1.5 mm above it and leaning by 0.3 mm in a metre, 5 m from the origin, is not (its plane meets the slab's top only at the origin)",
		"; ".join(leaning))
	var far := _zfight_report(0.0003, 0.0003, Vector3(60.0, 0.0, 60.0))
	check(far.size() == 1, "0.3 mm above it and leaning the same, 85 m from the origin, is", "; ".join(far))
	check(_zfight_report(0.0015, 0.0003, Vector3(60.0, 0.0, 60.0)).is_empty(), "1.5 mm above it out there is not")
	check(_zfight_report(0.0, 0.0, Vector3.ZERO, 2.0, true).is_empty(),
		"a sheet in the same plane but facing the other way is not (one of the two is always culled)")
	check(_zfight_report(0.0, 0.0, Vector3.ZERO, 2.0, false, 0.68).size() == 1,
		"one that overlaps the slab only by a corner 2 cm square is")
	check(_zfight_report(0.0, 0.0, Vector3.ZERO, 2.0, false, 0.695).is_empty(),
		"by a corner 5 mm square (0.25 cm2) it is not: too small to see")


# --- Voice ---------------------------------------------------------------------

## Silence of `length` seconds: a stand-in recording with an exact length.
func _recording(length: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(int(length * 22050.0) * 2)
	wav.data = data
	return wav


## The spoken lines (owner, 5 Dec 2026: ElevenLabs voices for every subtitle):
## a line finds its recording by speaker and text, captions never speak, the
## subtitle stays up until the voice ends, Puja's distant cry goes through the
## muffled bus, and the voice volume works.
func _voice_tests() -> void:
	section("Voice")
	if _level:
		_level.free()
		_level = null
	Voice.stop()
	var long_take := _recording(2.0)
	var short_take := _recording(0.5)
	var cry := _recording(1.0)
	var fixture := VoiceIndex.new()
	fixture.lines = {
		VoiceIndex.key("", "A voiced line."): long_take,
		VoiceIndex.key("", "Hi."): short_take,
		VoiceIndex.key("", "[A caption]"): short_take,
		VoiceIndex.key("Puja (distant)", "HELP!"): cry,
	}
	VoiceIndex.use(fixture)

	var voiced := DialogueLine.make("A voiced line.")
	var own := DialogueLine.make("A voiced line.")
	own.audio = short_take
	var caption := DialogueLine.make("[A caption]")
	var silent := DialogueLine.make("Nobody recorded this one.")
	var other_speaker := DialogueLine.make("A voiced line.", "Puja (distant)")
	check(voiced.get_audio() == long_take, "a line plays the recording of its speaker and text")
	check(own.get_audio() == short_take, "a line's own audio comes before the voice index")
	check(caption.get_audio() == null, "a [sound caption] is never voiced, even if the index has it")
	check(silent.get_audio() == null and other_speaker.get_audio() == null,
		"a line nobody recorded, or the same words from another speaker, plays silent")

	check(is_equal_approx(voiced.get_duration(), 2.0 + DialogueLine.VOICE_TAIL),
		"an untimed voiced line's subtitle lasts its recording plus the tail (%.2f s)" % voiced.get_duration())
	var timed_short := DialogueLine.make("A voiced line.", "", 1.0)
	var timed_long := DialogueLine.make("A voiced line.", "", 3.0)
	check(is_equal_approx(timed_short.get_duration(), 2.0 + DialogueLine.VOICE_TAIL)
		and is_equal_approx(timed_long.get_duration(), 3.0),
		"a timed line is never shorter than its voice (1.0 -> %.2f s; 3.0 -> %.2f s)"
			% [timed_short.get_duration(), timed_long.get_duration()])
	check(is_equal_approx(DialogueLine.make("Hi.").get_duration(), DialogueLine.MIN_DURATION),
		"a short voiced line stays up long enough to read (%.2f s)" % DialogueLine.make("Hi.").get_duration())
	check(is_equal_approx(silent.get_duration(), maxf(DialogueLine.MIN_DURATION,
			silent.text.length() * DialogueLine.SECONDS_PER_CHARACTER)),
		"an unvoiced line keeps its estimated reading time")

	var player := Voice._player as AudioStreamPlayer
	var shown: Array[String] = []
	var on_shown := func(_speaker: String, text: String, _duration: float) -> void: shown.append(text)
	Events.subtitle_shown.connect(on_shown)
	Voice.play([voiced])
	await frames(2)
	check(player.stream == long_take and player.playing and player.bus == &"Voice" and shown == ["A voiced line."],
		"Voice plays the line's recording on the Voice bus with its subtitle",
		"stream %s, playing %s, bus %s, shown %s" % [player.stream, player.playing, player.bus, shown])
	await seconds(1.8)
	var still_up := Voice.is_playing
	await seconds(0.8)
	check(still_up and not Voice.is_playing, "the subtitle stays up until the voice ends, then clears")

	var puja := DialogueLine.make("HELP!", "Puja (distant)")
	Voice.play([puja])
	await frames(2)
	var distant := AudioServer.get_bus_index(&"VoiceDistant")
	var effects: Array[String] = []
	if distant >= 0:
		for i in AudioServer.get_bus_effect_count(distant):
			effects.append(AudioServer.get_bus_effect(distant, i).get_class())
	check(player.stream == cry and player.bus == &"VoiceDistant", "a (distant) speaker plays through VoiceDistant",
		"stream %s, bus %s" % [player.stream, player.bus])
	check(distant >= 0 and AudioServer.get_bus_send(distant) == &"Voice"
		and effects.has("AudioEffectLowPassFilter") and effects.has("AudioEffectReverb"),
		"VoiceDistant muffles (low-pass), adds the room (reverb) and sends into Voice, so the voice volume covers it",
		"effects %s" % [effects])
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(0):
		var limiter := AudioServer.get_bus_effect(0, i) as AudioEffectHardLimiter
		if limiter and AudioServer.is_bus_effect_enabled(0, i) and limiter.ceiling_db <= -1.0:
			has_limiter = true
	check(has_limiter, "overlapping screams, footfalls and heartbeat leave headroom on the master bus")
	var compressed_bus := AudioServer.get_bus_index(&"Voice")
	var squeeze: AudioEffectCompressor = null
	if compressed_bus >= 0:
		for i in AudioServer.get_bus_effect_count(compressed_bus):
			if AudioServer.get_bus_effect(compressed_bus, i) is AudioEffectCompressor and AudioServer.is_bus_effect_enabled(compressed_bus, i):
				squeeze = AudioServer.get_bus_effect(compressed_bus, i) as AudioEffectCompressor
	check(squeeze != null and squeeze.ratio > 1.0 and squeeze.gain > 0.0,
		"the Voice bus evens out whispers and shouts (compressor with make-up gain), so a whisper is not lost under the ambience")
	Voice.stop()
	await frames(1)
	check(not player.playing, "stopping the dialogue stops the voice too")

	Voice.play([voiced, caption])
	await seconds(2.0 + DialogueLine.VOICE_TAIL + 0.2)
	check(Voice.is_playing and not player.playing, "a caption after a voiced line plays no voice")
	Voice.stop()

	var before := Settings.voice_volume
	Settings.voice_volume = 0.5
	Settings.apply()
	var voice_bus := AudioServer.get_bus_index(&"Voice")
	check(is_equal_approx(AudioServer.get_bus_volume_db(voice_bus), linear_to_db(0.5)),
		"the voice volume setting drives the Voice bus")
	Settings.voice_volume = before
	Settings.apply()
	Events.subtitle_shown.disconnect(on_shown)

	VoiceIndex.use_default()
	var real := VoiceIndex.shared()
	if real == null:
		skip("the game's recorded voices load", "no voices generated yet: tools/audio/gen_voices.py")
	else:
		var bad: Array[String] = []
		for k: String in real.lines:
			var stream := real.lines[k] as AudioStream
			if stream == null or stream.get_length() < 0.3:
				bad.append(k)
		check(not real.lines.is_empty() and bad.is_empty(),
			"the game's %d recorded voices load and none is empty" % real.lines.size(), "bad: %s" % [bad])
		var sandbox_cry := DialogueLine.make("HELP!", "Puja (distant)")
		check(sandbox_cry.get_audio() != null, "Puja's cry finds its recording")

# --- Camcorder (docs/investigation/04_camera_spec.md, owner 5 Dec 2026) ----------

## Owner, 11 Dec 2026 (a screenshot of the first-person hand): "we cannot make
## these mistakes in detailing": the fingers went through the camcorder. No
## vertex of his arm (Protagonist_Arm, in the camcorder model's frame) lies
## inside the camcorder's body, its lens barrel, or in front of its lens; the
## camcorder's own strap is hidden in his hand and his arm's strap shows.
func _camcorder_grip_tests() -> void:
	section("Camcorder: the hand holds it, not through it")
	await _fresh_level()
	var cam_model := _player.camcorder.get_node("Model") as Node3D
	var arm := cam_model.get_node("Arm") as Node3D
	# Godot axes (from Blender's x, y, z: x, z, -y). The body and the raised
	# grip on top, with their rounded edges (centre, half size, radius); the
	# lens barrel round its axis (up and to the left of the middle) along -Z;
	# and what the lens sees, a 40 degree cone from the glass: a finger in it
	# would be in his footage.
	var solids: Array[Array] = [
		[Vector3(-0.002, 0.00005, 0.0116), Vector3(0.033, 0.03015, 0.0536), 0.007],
		[Vector3(-0.001, 0.0371, 0.017), Vector3(0.023, 0.0071, 0.033), 0.006],
	]
	var lens_axis := Vector2(-0.006, 0.006)
	var view_tan := tan(deg_to_rad(40.0))
	var inside_camcorder := func(q: Vector3, slack: float) -> bool:
		for solid in solids:
			var d: Vector3 = (q - solid[0]).abs() - (solid[1] - Vector3.ONE * solid[2])
			if d.max(Vector3.ZERO).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0.0) - solid[2] < -slack:
				return true
		var radial := Vector2(q.x, q.y).distance_to(lens_axis)
		if radial < 0.0185 - slack and q.z < -0.040 and q.z > -0.0705:
			return true
		var ahead := -q.z - 0.0656
		return ahead > slack and radial < 0.011 + ahead * view_tan - slack
	# The strap's ends go into its two metal brackets on the body's right
	# side (Blender y -0.047..-0.037 and 0.027..0.037, so Godot z the other way).
	var brackets: Array[Vector2] = [Vector2(0.037, 0.047), Vector2(-0.037, -0.027)]
	var inside := 0
	var vertices := 0
	var strap_astray := 0
	var strap_vertices := 0
	var front := 0.0
	var pushed_in := 0           # the same arm 8 mm further in: the check must see it
	var to_model := cam_model.global_transform.affine_inverse()
	for mesh: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		var is_strap := String(mesh.name).ends_with("Strap")
		var to_cam := to_model * mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			for point: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = to_cam * point
				var hit: bool = inside_camcorder.call(q, 0.0003)
				if not is_strap and inside_camcorder.call(q + Vector3(-0.008, 0.0, 0.0), 0.0003):
					pushed_in += 1
				var off: Vector3 = (q - solids[0][0]).abs() - solids[0][1]
				var in_body := off.x < 0.0 and off.y < 0.0 and off.z < 0.0
				if is_strap:
					strap_vertices += 1
					var at_bracket := in_body and q.x > 0.020 and brackets.any(
						func(r: Vector2) -> bool: return q.z > r.x - 0.0015 and q.z < r.y + 0.0015)
					strap_astray += 1 if hit and not at_bracket else 0
				else:
					vertices += 1
					inside += 1 if hit else 0
					front = minf(front, q.z)
	check(vertices > 5000 and inside == 0, "no vertex of his hand or arm is inside the camcorder or in its lens's view (%d of %d)" % [inside, vertices])
	check(pushed_in > 100, "the check sees a hand pushed 8 mm into the camcorder (%d vertices inside)" % pushed_in)
	check(front > -0.0705, "no finger reaches past the front of the lens (front-most %.4f m, the hood's lip 0.0705 m)" % -front)
	check(strap_vertices > 100 and strap_astray == 0,
		"his strap enters the camcorder only at its two brackets (%d of %d astray)" % [strap_astray, strap_vertices])
	var own := cam_model.find_child("Camcorder_Handheld_Strap", true, false) as Node3D
	check(own != null and not own.visible and arm.find_child("Protagonist_Arm_Strap", true, false) != null,
		"in his hand the camcorder's own strap is hidden; his arm's strap runs over the back of his hand")


func _camcorder_tests() -> void:
	await _camcorder_grip_tests()
	section("Camcorder: who sees what (CameraLayers)")
	var eye_bit := CameraLayers.bit(CameraLayers.EYE_ONLY)
	var lens_bit := CameraLayers.bit(CameraLayers.LENS)
	var tape_bit := CameraLayers.bit(CameraLayers.TAPE)
	var everything := (1 << 20) - 1
	var eye := CameraLayers.eye_mask(everything)
	var lens := CameraLayers.lens_mask(everything)
	var tape := CameraLayers.tape_mask(everything)
	check(eye & eye_bit != 0 and eye & (lens_bit | tape_bit) == 0, "his eyes see eye_only, never lens or tape")
	check(lens & lens_bit != 0 and lens & (eye_bit | tape_bit) == 0, "the viewfinder sees lens, never eye_only or tape")
	check(tape & (lens_bit | tape_bit) == (lens_bit | tape_bit) and tape & eye_bit == 0,
		"a recording holds lens and tape, never eye_only")
	var tv_screen := 1 << 19
	check(eye & tv_screen != 0 and lens & tv_screen != 0 and tape & tv_screen != 0
		and tv_screen & (eye_bit | lens_bit | tape_bit) == 0, "layer 20 (307's TV screen) is none of them and stays seen")

	await _fresh_level()
	var cam := _player.camcorder
	var view := _player.camera
	var eye_fov := view.fov
	var raised_events: Array[bool] = []
	var on_raised := func(raised: bool) -> void: raised_events.append(raised)
	Events.camcorder_raised.connect(on_raised)

	section("Camcorder: lowered, raised, recording")
	check(cam != null and not cam.available, "the sandbox has no camcorder of its own (its F is the phone torch)")
	cam.available = true
	check(view.cull_mask & eye_bit != 0 and view.cull_mask & (lens_bit | tape_bit) == 0,
		"lowered, he sees with his own eyes", "mask %x" % view.cull_mask)
	check(not cam.is_raised and not cam.is_recording, "it starts lowered, not recording")
	check(Camcorder.timecode(cam.start_clock) == "23:07:00", "the night's clock starts at 23:07:00",
		Camcorder.timecode(cam.start_clock))
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	check(not cam.is_recording, "a click while lowered does not record")
	_action(&"camera_raise", true)
	await _settle()
	check(cam.is_raised and raised_events == [true], "holding the raise key brings it up (and says so on Events)")
	check(view.cull_mask & lens_bit != 0 and view.cull_mask & (eye_bit | tape_bit) == 0,
		"raised, the view is the lens", "mask %x" % view.cull_mask)
	check(is_equal_approx(view.fov, cam.wide_fov), "at its widest", "fov %.1f" % view.fov)
	check((cam.get_node("Viewfinder") as Viewfinder).visible, "the viewfinder shows")
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	check(cam.is_recording, "a click while raised records")
	await seconds(2.0)
	_action(&"camera_raise", false)
	await _settle()
	check(not cam.is_raised and cam.is_recording, "lowered, the recording runs on")
	check(view.cull_mask & lens_bit == 0 and is_equal_approx(view.fov, eye_fov)
		and not (cam.get_node("Viewfinder") as Viewfinder).visible, "lowered: his own view back, no viewfinder")
	_action(&"camera_raise", true)
	await _settle()
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	check(not cam.is_recording and cam.clips.size() == 1, "a second click ends the clip and files it")
	if cam.clips.size() == 1:
		var clip := cam.clips[0]
		check(clip.number == 1 and clip.length > 1.9 and clip.length < 2.6 and clip.start_clock > cam.start_clock,
			"the clip has its number, its start and its length", "%d %.2f %.1f" % [clip.number, clip.length, clip.start_clock])
		check(absi(clip.sample_count() - int(clip.length * 12.0)) <= 3 and clip.poses.size() == clip.sample_count(),
			"it kept the camera's path, 12 samples a second", "%d samples" % clip.sample_count())

	section("Camcorder: in his hand")
	var model := cam.get_node("Model") as Node3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var on_eye_layer := meshes.size() >= 3
	for mesh: MeshInstance3D in meshes:
		on_eye_layer = on_eye_layer and mesh.layers == eye_bit and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	check(on_eye_layer, "the camcorder in his hand is drawn for his eyes only, casting no shadow", "%d meshes" % meshes.size())
	var phone_meshes := _player.get_node("Head/Camera3D/HeldPhone").find_children("*", "MeshInstance3D", true, false)
	var phone_eye := not phone_meshes.is_empty()
	for mesh: MeshInstance3D in phone_meshes:
		phone_eye = phone_eye and mesh.layers == eye_bit
	check(phone_eye, "so is the phone: the lens never sees the hands")
	check(not model.visible, "at his eye, the model is not in his hand")
	var rec_lamp := model.find_child("Camcorder_Handheld_RecLamp", true, false) as MeshInstance3D
	check(rec_lamp.material_override == null, "not recording, the REC lamp is dark")
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	_action(&"camera_raise", false)
	await _settle()
	check(model.visible and cam.is_lcd_live() and rec_lamp.material_override != null,
		"recording in his hand: the model shows, its screen is live, the REC lamp lit",
		"model %s raised %s recording %s lamp %s" % [model.visible, cam.is_raised, cam.is_recording, rec_lamp.material_override])
	var before := cam.lcd_frames
	await seconds(1.0)
	check(absi(cam.lcd_frames - before - int(cam.lcd_rate)) <= 2, "its picture is redrawn about 15 times a second",
		"%d in 1 s" % (cam.lcd_frames - before))
	_action(&"camera_raise", true)
	await _settle()
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	await _settle()
	check(not cam.is_lcd_live() and rec_lamp.material_override == null and cam.clips.size() == 2,
		"stopped: the screen and the lamp go dark")

	section("Camcorder: zoom")
	for i in cam.zoom_steps + 2:
		_action(&"zoom_in", true)
		await _settle()
		_action(&"zoom_in", false)
	await seconds(1.0 / cam.zoom_rate + 0.3)
	check(is_equal_approx(cam.zoom, 1.0) and absf(view.fov - cam.tele_fov) < 0.05,
		"the wheel runs the zoom to full tele, and no further", "zoom %.2f fov %.2f" % [cam.zoom, view.fov])
	check(absf(_player.look_scale - cam.tele_fov / eye_fov) < 0.01, "mouse look slows with the zoom",
		"%.3f" % _player.look_scale)
	_action(&"zoom_out", true)
	await _settle()
	_action(&"zoom_out", false)
	await seconds(0.5)
	check(absf(cam.zoom - (1.0 - 1.0 / cam.zoom_steps)) < 0.001 and view.fov > cam.tele_fov,
		"one step back out", "zoom %.3f" % cam.zoom)

	section("Camcorder: night mode (kept for The Investigation; off since decision D4)")
	cam.night_vision = true
	var ir := cam.get_node("InfraredLamp") as SpotLight3D
	_action(&"night_mode", true)
	await _settle()
	_action(&"night_mode", false)
	check(cam.is_night and ir.visible, "N turns night mode and the infrared lamp on")
	check(ir.spot_range >= 4.0 and ir.spot_range <= 4.5 and ir.shadow_enabled and ir.spot_attenuation >= 2.0,
		"the infrared lamp throws 4 to 4.5 m (owner, 11 Dec 2026: at most 5 m, go forward to see what's in the dark; room redesign, 12 Dec 2026: from a doorway, half a room), falling off steeply, and casts shadows",
		"range %.1f attenuation %.1f shadows %s" % [ir.spot_range, ir.spot_attenuation, ir.shadow_enabled])
	# spot_angle_attenuation, measured in this engine: under 1 a flat pool
	# with a hard edge; over 1 a fade from the middle out.
	check(ir.spot_angle >= 26.0 and ir.spot_angle <= 28.0 and ir.spot_angle_attenuation > 1.0
		and ir.spot_angle_attenuation <= 2.0,
		"its cone is 26 to 28 degrees off its axis (he sweeps a room) and fades to a soft dark rim, not a hard circle",
		"angle %.1f rim %.2f" % [ir.spot_angle, ir.spot_angle_attenuation])
	var mount := ir.position
	var crossing := Vector3(0.0, 0.0, -cam.ir_converge)
	var axis := -ir.transform.basis.z.normalized()
	var miss := ((crossing - mount) - axis * (crossing - mount).dot(axis)).length()
	check(mount.x >= 0.05 and mount.y <= -0.05 and mount.z < 0.0 and mount.length() >= 0.1 and miss < 0.01,
		"the lamp sits on the camcorder's front, right of and below his eye, aimed where the lens looks: what it lights throws shadows he can see",
		"at %s, misses the view's axis by %.3f m" % [mount, miss])
	var floors := {}
	var gained := true
	for file: String in ["viewfinder", "playback", "lcd_screen"]:
		var code := (load("res://player/camcorder/%s.gdshader" % file) as Shader).code
		var at := code.find("uniform float night_floor = ")
		floors[file] = code.substr(at + 28, 6).to_float() if at >= 0 else -1.0
		gained = gained and code.contains("max(luma - night_floor, 0.0) * night_gain")
	check(gained and floors["viewfinder"] >= 0.03 and floors["viewfinder"] <= 0.06,
		"night mode cuts the dim before its gain: past the lamp's throw stays black", "%s" % [floors])
	check(floors["playback"] >= 0.0 and floors["playback"] <= 0.02 and floors["lcd_screen"] == floors["playback"]
		and floors["playback"] < floors["viewfinder"],
		"the tape (playback, and the flip screen that shows what it records) keeps a lower floor: it sees a little more than he did",
		"%s" % [floors])
	_action(&"camera_raise", false)
	await _settle()
	check(not ir.visible and is_equal_approx(_player.look_scale, 1.0) and is_equal_approx(view.fov, eye_fov)
		and raised_events.back() == false, "lowered: no infrared, his normal view and look",
		"ir %s look %.3f fov %.1f events %s" % [ir.visible, _player.look_scale, view.fov, raised_events])

	section("Camcorder: autofocus (room redesign, 12 Dec 2026)")
	cam.lower()
	cam.set_night_mode(false)
	cam.zoom = 0.0
	cam.zoom_target = 0.0
	var vf := cam.get_node("Viewfinder") as Viewfinder
	var view_at := view.global_transform
	var ahead := -view_at.basis.z
	var photo := STANDING_PHOTO.instantiate() as Node3D
	_level.add_child(photo)
	photo.global_position = view_at.origin + ahead * 1.6
	await _settle()
	photo.global_position += view_at.origin + ahead * 1.6 - Camcorder.visual_bounds(photo).get_center()
	var clutter := MeshInstance3D.new()                # an ordinary thing, not a clue
	clutter.mesh = BoxMesh.new()
	clutter.mesh.size = Vector3(0.3, 0.3, 0.3)
	_level.add_child(clutter)
	clutter.global_position = view_at.origin + ahead * 1.2 + view_at.basis.x * 0.25
	cam.raise()
	await seconds(0.4)
	check(cam.focus_target == photo and photo.is_in_group(Camcorder.FOCUS_GROUP),
		"raised, the autofocus settles on a thing he can look at in the middle of the picture, 1.6 m off, not on the clutter beside it",
		"focus %s" % [cam.focus_target])
	await seconds(0.6)
	var brackets := vf.focus_brackets()
	var seen_at := view.unproject_position(Camcorder.visual_bounds(photo).get_center())
	check(brackets.has_area() and brackets.grow(2.0).has_point(seen_at) and brackets.size.x < 600.0,
		"its brackets close in round it", "%s round %s" % [brackets, seen_at])
	photo.global_position += ahead * 2.0
	await seconds(0.4)
	check(cam.focus_target == null, "3.6 m off it is out of reach: the autofocus lets go",
		"focus %s" % [cam.focus_target])
	photo.global_position = view_at.origin + ahead * 1.2 + view_at.basis.x * 1.6
	await seconds(0.4)
	check(cam.focus_target == null, "near, but at the picture's edge: nothing", "focus %s" % [cam.focus_target])
	photo.global_position += view_at.origin + ahead * 1.6 - Camcorder.visual_bounds(photo).get_center()
	var screen := StaticBody3D.new()                    # a wall between
	var screen_shape := CollisionShape3D.new()
	screen_shape.shape = BoxShape3D.new()
	(screen_shape.shape as BoxShape3D).size = Vector3(1.5, 1.5, 0.05)
	screen.add_child(screen_shape)
	_level.add_child(screen)
	screen.global_transform = Transform3D(view_at.basis, view_at.origin + ahead * 0.9)
	await seconds(0.4)
	check(cam.focus_target == null, "behind a wall it is not seen, so not focused on", "focus %s" % [cam.focus_target])
	screen.queue_free()
	await seconds(0.4)
	check(cam.focus_target == photo, "the wall gone, it is found again")
	cam.lower()
	check(cam.focus_target == null, "lowered, the autofocus lets go")
	photo.queue_free()
	clutter.queue_free()
	await _settle()

	section("Camcorder: night on tape (room redesign, 12 Dec 2026)")
	cam.set_night_mode(true)
	cam.raise()
	cam.start_recording()
	await seconds(0.6)
	cam.lower()                                        # in his hand: night mode, no lamp
	await seconds(0.5)
	cam.stop_recording()
	var night_clip := cam.clips[cam.clips.size() - 1]
	var first_t := night_clip.times[0]
	var last_t := night_clip.times[night_clip.sample_count() - 1]
	check(night_clip.lamp_at(first_t) and night_clip.night_at(last_t) and not night_clip.lamp_at(last_t),
		"the clip knows where his lamp was lit (night mode at his eye) and where it was not (night mode in his hand)",
		"%s" % [night_clip.night])
	cam.open_playback(night_clip)
	var tape_lamp := cam.playback.get_node_or_null("TapeLamp") as SpotLight3D
	cam.playback.step(-100)
	await _settle()
	var lamp_where := night_clip.pose_at(cam.playback.t) * cam.ir_lamp_mount()
	check(tape_lamp != null and tape_lamp.visible and tape_lamp.global_position.distance_to(lamp_where.origin) < 0.01
		and is_equal_approx(tape_lamp.spot_range, cam.ir_range) and tape_lamp.shadow_enabled,
		"in playback a lamp like his stands where it was and lights the tape again",
		"%s at %s, expected %s" % [tape_lamp.visible if tape_lamp else false, tape_lamp.global_position if tape_lamp else Vector3.ZERO, lamp_where.origin])
	cam.playback.step(100)
	await _settle()
	check(tape_lamp != null and not tape_lamp.visible, "where it was not lit, the tape has no lamp")
	cam.playback.step(-100)
	await _settle()
	cam.playback.close()
	check(tape_lamp != null and not tape_lamp.visible, "and closing playback puts it out")
	cam.set_night_mode(false)
	await _settle()

	section("Camcorder: with night vision on, F is night vision (owner, 5 Dec 2026)")
	var torch := _player.flashlight
	torch.set_on(false, false)
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(cam.is_raised and cam.is_night and ir.visible and not torch.is_on,
		"lowered, F brings the camcorder up in night vision; the phone torch stays off")
	await seconds(0.5)
	check(cam.is_raised, "and it stays up without the right mouse button held")
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(not cam.is_raised and not cam.is_night and not ir.visible and not torch.is_on, "F again: night vision off, the camcorder down")
	torch.set_on(true, false)                       # brings the phone out (the torch pose)
	await seconds(0.6)
	check(not model.visible, "with the phone out in his hands, the camcorder goes down out of view")
	torch.set_on(false, false)
	await seconds(1.2)
	check(model.visible, "and comes back when the phone goes away")

	section("Camcorder: sprinting lowers it")
	GameState.set_flag(&"sprint_unlocked")
	_action(&"camera_raise", true)
	await _settle()
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await seconds(0.5)
	check(not cam.is_raised, "it comes down when he sprints")
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	_action(&"camera_raise", false)
	await _settle()
	_action(&"flashlight", true)                    # night vision by F: his only light in the dark
	await _settle()
	_action(&"flashlight", false)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await seconds(0.5)
	check(cam.is_raised and cam.is_night and _player.is_sprinting,
		"but night vision brought up by F stays up while he runs")
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(not cam.is_raised and not cam.is_night, "F again puts it down")

	section("Camcorder: F is the phone torch (Japanese conversion, decision D4, 13 Dec 2026)")
	var fresh := (load("res://player/camcorder/camcorder.gd") as GDScript).new() as Camcorder
	check(not fresh.night_vision, "a camcorder has no night vision unless a level gives it")
	fresh.free()
	cam.night_vision = false
	torch.set_on(false, false)
	await _settle()
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(torch.is_on and not cam.is_raised and not cam.is_night, "F switches the phone torch on, not the camcorder")
	_action(&"camera_raise", true)
	await _settle()
	await seconds(0.3)
	check(cam.is_raised and not torch.is_on and not cam.is_night and not ir.visible,
		"raised, the camcorder takes his hand: the torch goes away, and there is no night mode")
	_action(&"camera_raise", false)
	await _settle()
	await seconds(0.3)
	check(not cam.is_raised and torch.is_on, "lowered, the torch comes back on")
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(not torch.is_on and not cam.is_raised, "F again: the torch off")
	_action(&"night_mode", true)
	await _settle()
	_action(&"night_mode", false)
	await _settle()
	check(not cam.is_night and not cam.is_raised, "N does nothing")

	section("Camcorder: battery")
	var drain := cam.record_drain
	cam.battery = 9.0
	cam.record_drain = 600.0                        # 10 % a second
	_action(&"camera_raise", true)
	await _settle()
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	await seconds(1.0)
	check(is_equal_approx(cam.battery, cam.battery_floor) and cam.is_recording,
		"before the generator runs it stops at 8%, still recording", "%.2f%%" % cam.battery)
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	await seconds(1.5)
	check(cam.battery == 0.0 and not cam.is_recording and not cam.is_raised,
		"after that it can run flat, and shuts itself down", "%.2f%%" % cam.battery)
	_action(&"camera_raise", false)
	await _settle()
	_action(&"camera_raise", true)
	await _settle()
	check(not cam.is_raised, "flat, it cannot be raised")
	_action(&"camera_raise", false)
	cam.record_drain = drain
	cam.charge(50.0)
	_action(&"camera_raise", true)
	await _settle()
	check(cam.is_raised and absf(cam.battery - 50.0) < 0.1, "charged, it works again", "%.2f%%" % cam.battery)
	_action(&"camera_raise", false)
	await _settle()

	section("Camcorder: playback")
	var playback := cam.playback
	cam.clips.clear()
	_action(&"camera_raise", true)
	await _settle()
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	var knock := AudioStreamGenerator.new()
	cam.hear(knock, _player.global_position + Vector3(0, 1, -3))
	cam.tag(&"test_clip")
	cam.splice(-180.0, 6)
	_player.rotate_y(0.8)                                # he pans while filming
	await seconds(1.0)
	_action(&"camera_raise", false)
	await _settle()
	_action(&"playback", true)
	await _settle()
	_action(&"playback", false)
	var clip := cam.clips[0] if not cam.clips.is_empty() else null
	check(playback.is_open() and not cam.is_recording and _player.is_input_locked(),
		"V stops the recording and opens it full screen; he cannot move meanwhile")
	check(clip != null and clip.cues.size() == 1 and clip.has_tag(&"test_clip") and cam.find_clip(&"test_clip") == clip,
		"the clip kept what its microphone heard and what the story tagged it with")
	if clip:
		var first := clip.poses[0]
		var turned := clip.poses[clip.poses.size() - 1]
		check(absf(first.basis.z.angle_to(turned.basis.z) - 0.8) < 0.15, "its path follows the pan", "%.2f rad" % first.basis.z.angle_to(turned.basis.z))
		var spliced := int(clip.splices[0]["from"]) if not clip.splices.is_empty() else 0
		check(spliced + 6 < clip.sample_count()
			and is_equal_approx(clip.timecode_at(clip.times[spliced]), clip.times[spliced] - 180.0)
			and is_equal_approx(clip.timecode_at(clip.times[spliced + 6]), clip.times[spliced + 6]),
			"six spliced frames carry a timecode three minutes early; the next is true again")
		var replay := playback.get_child(0).get_child(0) as Camera3D
		check(replay.cull_mask & tape_bit != 0 and replay.cull_mask & eye_bit == 0, "playback films with the tape layer on")
		check(replay.global_transform.origin.distance_to(first.origin) < 0.2, "it starts at the clip's first frame")
		_action(&"ui_accept", true)
		await _settle()
		_action(&"ui_accept", false)
		var paused_at := playback.t
		await seconds(0.3)
		check(not playback.playing and is_equal_approx(playback.t, paused_at), "space pauses it")
		_action(&"ui_right", true)
		await _settle()
		_action(&"ui_right", false)
		await _settle()
		check(playback.t > paused_at, "right steps it on", "%.3f -> %.3f" % [paused_at, playback.t])
		_action(&"zoom_in", true)
		await _settle()
		_action(&"zoom_in", false)
		_action(&"interact", true)
		await _settle()
		_action(&"interact", false)
		check(playback.zoom == 2 and clip.starred, "the wheel zooms in, E saves (stars) the clip")
	_action(&"playback", true)
	await _settle()
	_action(&"playback", false)
	await _settle()
	check(not playback.is_open() and not _player.is_input_locked(), "V closes it, and he can move again")
	var authored := CamcorderClip.new()
	var played: Array[String] = []
	authored.times = PackedFloat64Array([0.0, 1.0])
	authored.poses = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	authored.fovs = PackedFloat32Array([60.0, 60.0])
	authored.night = PackedByteArray([0, 0])
	authored.label = "MAYA 307"
	authored.on_play = func() -> void: played.append("on")
	authored.on_stop = func() -> void: played.append("off")
	cam.add_clip(authored)
	check(cam.open_playback(authored) and played == ["on"], "a clip he never shot can be put on the card; it sets its scene as it plays")
	playback.close()
	check(played == ["on", "off"] and authored.title() == "MAYA 307", "and clears it when it stops")
	await _settle()

	section("Camcorder: not his yet")
	_action(&"camera_raise", true)
	await _settle()
	_action(&"record", true)
	await _settle()
	_action(&"record", false)
	cam.available = false
	await _settle()
	check(not cam.is_raised and not cam.is_recording, "taking it away stops the recording and lowers it")
	_action(&"camera_raise", false)
	await _settle()
	_action(&"camera_raise", true)
	await _settle()
	check(not cam.is_raised, "without it, the raise key does nothing")
	_action(&"camera_raise", false)
	await _settle()
	Events.camcorder_raised.disconnect(on_raised)


## Sends an input action as the player's keys would.
func _action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## Lets queued input reach the game. Input is flushed once per idle frame,
## and at this time scale several physics frames can pass inside one, so
## counting physics frames is not enough.
func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


# --- Standing water (the flooded generator room, owner 6 Dec 2026) --------------------

## props/water/flood_room.gd on its own: laid over the sandbox's lobby floor
## (a surface 30 cm up, 20 m square round him; no walls needed).
func _flood_tests() -> void:
	section("Standing water: wading, splashes, steps nobody takes")
	await _fresh_level()
	var env := _level.get_world_3d().environment
	var night_fog := env.volumetric_fog_density
	var room := FLOOD_ROOM.instantiate() as FloodRoom
	room.size = Vector2(20.0, 20.0)
	room.depth = 0.3
	room.wade_steps = WADE_STEPS
	room.ambience = preload("res://assets/audio/sfx/flooded_room_loop.wav")
	room.phantom_every = Vector2(1000.0, 1000.0)         # none until his own steps are counted
	room.dry = [Rect2(-9.0, -6.0, 3.0, 3.0)]
	room.posts = PackedVector2Array([-2.5, -8.0])
	room.leaks = PackedVector3Array([Vector3(1.0, 3.0, -4.0)])
	_level.add_child(room)
	room.global_position = Vector3(-2.5, 0.3, -3.0)
	var motes := room.get_node("Dust") as AirborneDust
	check(motes.volume.x == room.size.x and motes.volume.z == room.size.y
		and motes.position.y - motes.volume.y * 0.5 > 0.0, "the dust fills the room above, not under, the water")
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)      # 9 m of clear lobby ahead (-Z)
	await frames(4)
	check(room.in_room and room.wading and is_equal_approx(_player.wade_scale, room.wade_speed),
		"in the water he is wading (%.0f%% of his pace)" % (room.wade_speed * 100.0))
	check(night_fog > 0.0 and is_zero_approx(env.volumetric_fog_density) and room.get_node("Ambience").get(&"playing") == true,
		"the night's fog is taken out while he is in the room (only its own shows), and its drips and lapping play")
	await seconds(1.15)
	check(room.live_ripples() > 0 and room.phantom_count == 0 and room.wake_ripples == 0,
		"a leaking joint disturbs the water without a step or a leg wake")

	# Wading: slower, and every step splashes and rings the water.
	var splashes: Array[AudioStream] = []
	var listen := func(_sprinting: bool) -> void:
		splashes.append((_player.get(&"_footstep_player") as AudioStreamPlayer3D).stream)
	_player.footstep.connect(listen)
	var wading := await _speed_over(1.5, [&"move_forward"])
	_player.footstep.disconnect(listen)
	check(absf(wading - _player.walk_speed * room.wade_speed) < 0.2,
		"wading he walks at %.2f m/s (%.2f m/s out of the water)" % [wading, _player.walk_speed])
	check(not splashes.is_empty() and splashes.all(func(a: AudioStream) -> bool: return WADE_STEPS.has(a)) and room.live_ripples() > 0,
		"his steps splash (%d steps, every one a wading sound) and ring the water (%d rings)" % [splashes.size(), room.live_ripples()])

	# The steps nobody takes: in the water round him, never where he is looking.
	var heard: Array[Vector3] = []
	var nearest := [INF]
	room.phantom_every = Vector2(0.4, 0.6)
	room.set(&"_phantom_wait", 0.0)
	var phantom := func(at: Vector3) -> void:
		heard.append(at)
		var look := -_player.camera.global_basis.z
		var to := Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z)
		nearest[0] = minf(nearest[0], rad_to_deg(absf(Vector2(look.x, look.z).angle_to(to))))
	room.phantom_step.connect(phantom)
	for turn in 4:                                     # he turns now and then
		_player.rotation.y = turn * PI / 2.0
		await seconds(1.5)
	room.phantom_step.disconnect(phantom)
	var water := Rect2(-12.5 + 0.6, -13.0 + 0.6, 20.0 - 1.2, 20.0 - 1.2)
	var in_open_water := func(at: Vector3) -> bool:
		return water.has_point(Vector2(at.x, at.z)) and not room.is_dry(at.x, at.z) and is_equal_approx(at.y, room.global_position.y)
	check(heard.size() >= 4 and nearest[0] >= room.phantom_off_view - 0.1 and heard.all(in_open_water),
		"steps splash in the water round him (%d), never where he is looking (nearest %.0f deg off it), never on the dry or in a post"
		% [heard.size(), nearest[0]])

	# Out of the water: his own pace and footsteps, the night's fog back.
	room.global_position += Vector3(100.0, 0.0, 0.0)
	await frames(4)
	check(not room.in_room and not room.wading and is_equal_approx(_player.wade_scale, 1.0)
		and is_equal_approx(env.volumetric_fog_density, night_fog) and room.get_node("Ambience").get(&"playing") == false,
		"out of it: his own pace and footsteps, the night's fog back, the room's sound stopped")
	room.queue_free()
	await frames(2)


# --- The objective checklist (owner, 5 Dec 2026) ---------------------------------------

func _objective_list_tests() -> void:
	section("Objectives: a checklist in the corner")
	var list := (get_node("/root/UI/HUD") as Node).get(&"objectives") as ObjectiveList
	if not check(list != null, "the HUD has an objective checklist"):
		return
	GameState.set_objective("")
	for row in list.get_children():
		row.free()
	list.current = ""
	GameState.set_objective("Check one")
	check(list.rows() == [["Check one", false]], "a new objective shows with an empty box", str(list.rows()))
	GameState.set_objective("Check two")
	check(list.rows() == [["Check one", true], ["Check two", false]], "the next ticks the one before", str(list.rows()))
	GameState.set_objective("")
	check(list.rows() == [["Check one", true], ["Check two", true]], "an empty objective ticks the current one", str(list.rows()))
	GameState.set_objective("Check three")
	GameState.set_objective("Check four")
	check(list.rows().size() == 3 and list.rows()[2] == ["Check four", false], "at most three rows, the current last",
		str(list.rows()))
	var box := list.get_global_rect()
	check(box.position.y >= 100.0 and box.end.x > get_viewport().get_visible_rect().size.x - 80.0,
		"top right, below the viewfinder's read-outs", str(box))
	GameState.set_objective("")


## The HUD's words (a cold playtest, 18 Dec 2026): a caption's brackets shown
## as themselves (it showed a stray "[/center]"), a soft plate behind the
## subtitles, the prompt and an inspected item, a speaker named only as the
## world has named her, no placeholder notes in what he reads.
func _hud_text_tests() -> void:
	section("The HUD's words: captions, plates, names")
	var hud := get_node("/root/UI/HUD") as Control
	var subtitles := hud.get_node("Subtitles") as RichTextLabel
	Events.subtitle_shown.emit("", "[A bang, from the bedroom closet]", 0.0)
	await frames(3)
	check(subtitles.get_parsed_text() == "[A bang, from the bedroom closet]", "a caption shows its brackets, and no markup",
		subtitles.get_parsed_text())
	var maya := DialogueLine.make("Stop!", "Maya")
	maya.shown_as = "Woman"
	var shown: Array[String] = []
	var on_shown := func(speaker: String, _text: String, _duration: float) -> void: shown.append(speaker)
	Events.subtitle_shown.connect(on_shown)
	Voice.play([maya], true)
	await frames(3)
	Events.subtitle_shown.disconnect(on_shown)
	check(shown == ["Woman"] and subtitles.get_parsed_text() == "Woman: Stop!",
		"a speaker the world has not named shows by what he can tell (\"Woman\"), not her name", "%s / %s" % [shown, subtitles.get_parsed_text()])
	await seconds(0.6)
	var plate := hud.get_node_or_null("SubtitlesPlate") as TextPlate
	if check(plate != null and plate.target == subtitles, "the subtitles have a plate"):
		var text := subtitles.get_global_transform() * Rect2(Vector2((subtitles.size.x - subtitles.get_content_width()) * 0.5,
			subtitles.size.y - subtitles.get_content_height()), Vector2(subtitles.get_content_width(), subtitles.get_content_height()))
		var drawn := plate.get_global_transform() * plate.plate_rect()
		check(plate.visible and plate.get_index() == subtitles.get_index() - 1 and drawn.encloses(text)
			and drawn.size.x < text.size.x + 100.0 and drawn.size.y < text.size.y + 40.0,
			"under them, fitted round their words", "plate %s, words %s" % [drawn, text])
		Voice.stop()
		Events.subtitles_cleared.emit()
		await seconds(0.7)
		check(not plate.visible, "and gone with them")
	check(hud.get_node_or_null("InteractionPromptPlate") is TextPlate and hud.get_node_or_null("InspectInfoPlate") is TextPlate,
		"the prompt and an inspected item's words have one too")
	# Part I's Maya lines say "Woman".
	var state := (load("res://levels/part1/part1.tscn") as PackedScene).get_state()
	var named: Array[String] = []
	for i in state.get_node_count():
		for j in state.get_node_property_count(i):
			var value: Variant = state.get_node_property_value(i, j)
			if value is Array:
				for line: Variant in value:
					if line is DialogueLine and (line as DialogueLine).speaker == "Maya":
						named.append((line as DialogueLine).subtitle_name())
	check(named.size() >= 3 and named.count("Woman") == named.size(), "in Part I her lines are shown as \"Woman\"", str(named))
	# Placeholder notes stay out of what he reads.
	var leaks: Array[String] = []
	for file in DirAccess.get_files_at("res://story/items/"):
		if file.ends_with(".tres"):
			var item := load("res://story/items/" + file) as ItemData
			if item and (item.full_description().contains("DRAFT") or item.full_description().contains("TBD")):
				leaks.append(file)
	check(leaks.is_empty(), "no item shows a placeholder note (DRAFT, TBD): they are in `placeholder`", ", ".join(leaks))


## The graphics pass (owner, 18 Dec 2026: "lets focus on only improving the
## graphics ... the black ghost should look menacing ... some of the texts get
## placed over the plate ... the flash is too low uplift it slightly and very
## slighlty increase its brightness also give subtitles for the japanese texts").
func _look_tests() -> void:
	section("The look: torch, signs read, the Occupant, the lens, keycaps")
	await _fresh_level()
	# The torch: a little brighter, and up where he looks.
	_player.flashlight.set_on(true, false)
	await seconds(1.0)
	var beam := _player.camera.global_basis.inverse() * (-_player.flashlight.global_basis.z)
	var down := rad_to_deg(atan2(-beam.y, -beam.z))
	var right := rad_to_deg(atan2(beam.x, -beam.z))
	check(down > 11.0 and down < 19.0 and absf(right) < 5.0, "the torch points just below his gaze, toward the middle (%.1f down, %.1f right; was 30 down, 14 right)" % [down, right])
	check(is_equal_approx(_player.flashlight.on_energy, 2.7) and is_equal_approx(_player.flashlight.light_energy, 2.7),
		"and a little brighter (2.7, was 2.4)")
	var phone := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	check(phone.lock_screen != null and phone.lock_screen.size == HeldPhone.LOCK_SIZE,
		"the phone in his hand shows its lock screen while it is a torch, not a black slab")

	# A sign he looks at: its words in English.
	var reader := _player.get_node("SignReader") as SignReader
	var read: Array[String] = []
	var on_read := func(_ja: String, en: String) -> void: read.append(en)
	Events.sign_read.connect(on_read)
	var sign := Label3D.new()
	sign.text = TextTable.ja("sign.caretaker_room")
	sign.font_size = 44
	sign.pixel_size = 0.0025
	_level.add_child(sign)
	var eye := _player.camera.global_transform
	sign.global_position = eye.origin - eye.basis.z * 2.5
	sign.look_at(eye.origin, Vector3.UP, true)                      # its face (+Z) to him
	await seconds(0.6)
	check(reader.reading == "sign.caretaker_room" and read.has(TextTable.en("sign.caretaker_room")),
		"looking at 管理人室 (2.5 m), he is told what it says: \"%s\"" % TextTable.en("sign.caretaker_room"), str(read))
	_player.rotate_y(PI * 0.5)
	await seconds(1.4)
	check(reader.reading.is_empty() and read.back() == "", "he looks away: the words go", str(read))
	_player.rotate_y(-PI * 0.5)
	sign.rotate_y(PI)                                               # its back to him
	read.clear()
	await seconds(0.6)
	check(read.is_empty() and reader.reading.is_empty(), "a sign seen from behind is not read")
	sign.rotate_y(PI)
	sign.global_position = eye.origin - eye.basis.z * 9.0         # letters 11 cm high, 9 m off
	await seconds(0.6)
	check(reader.reading.is_empty(), "nor one too far off to read")
	Events.sign_read.disconnect(on_read)
	var hud := get_node("/root/UI/HUD") as Control
	var line := hud.get("sign_reading") as RichTextLabel
	Events.sign_read.emit(TextTable.ja("sign.vacant"), TextTable.en("sign.vacant"))
	await frames(3)
	check(line != null and line.get_parsed_text().contains(TextTable.ja("sign.vacant")) and line.get_parsed_text().contains("Vacant")
		and hud.get_node_or_null("SignReadingPlate") is TextPlate, "the HUD shows it, Japanese and English, on its own plate")
	Events.sign_read.emit("", "")

	# The keycaps: padded plates, an en space off the words.
	var prompt := hud.get_node("InteractionPrompt") as RichTextLabel
	check(_keycap_ok(hud) and prompt.get_theme_constant(&"text_highlight_h_padding") >= 5
		and prompt.get_theme_constant(&"text_highlight_v_padding") >= 2,
		"a key's letters sit inside its plate (padded), apart from the words beside it")

	Events.interaction_prompt_changed.emit("Open")
	await frames(10)
	check(not hud.has_node("Crosshair") and prompt.modulate.a > 0.95 and prompt.get_parsed_text().contains("Open"),
		"focus shows the action promptly without a centre marker")
	Events.interaction_prompt_changed.emit("")
	await frames(10)
	check(prompt.modulate.a < 0.05, "looking away clears the action promptly")

	# The lens: on over the view, off under the camcorder's own.
	var lens := hud.get("lens") as ColorRect
	check(lens != null and lens.visible and (lens.material as ShaderMaterial).shader.resource_path == "res://ui/lens.gdshader"
		and lens.get_index() < (hud.get_node("Subtitles") as Control).get_index(), "grain and a vignette over the view, under the words")
	Events.camcorder_raised.emit(true)
	await frames(1)
	var hidden := not lens.visible
	Events.camcorder_raised.emit(false)
	await frames(1)
	check(hidden and lens.visible, "off while the camcorder's viewfinder is up")

	# The Occupant: drawn out, soaked, smoking.
	var occupant := (load("res://props/occupant/occupant.tscn") as PackedScene).instantiate() as Occupant
	_level.add_child(occupant)
	occupant.appear(Vector3(0.0, 0.0, -4.0), _player.global_position)
	occupant.play(&"Idle")
	await frames(6)
	check(occupant.stretch != null and occupant.stretch.reach_ratio > 1.12,
		"its arms reach further than a man's (%.2f of the animation's)" % (occupant.stretch.reach_ratio if occupant.stretch else 0.0))
	var smoked := 0
	var surfaces := 0
	var soaked := true
	for mesh: MeshInstance3D in occupant.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			surfaces += 1
			var m := mesh.get_surface_override_material(i)
			if m and m.next_pass == occupant.smoke:
				smoked += 1
			var cloth := m as ShaderMaterial
			if cloth and cloth.shader.resource_path.ends_with("people_cloth.gdshader"):
				soaked = soaked and is_equal_approx(float(cloth.get_shader_parameter(&"wet")), Occupant.SOAKED)
	check(occupant.smoke != null and surfaces > 0 and smoked == surfaces and soaked,
		"smoke rises off every surface of it (%d of %d), its clothes soaked" % [smoked, surfaces])
	occupant.queue_free()


## What the picture leaves out because he cannot see it (NightWeather, 23 Dec
## 2026): in the basement the moon, the street and the rain; indoors the wide
## edge of the moon's shadows. All of it is back when he is.
func _spared_work_tests() -> void:
	section("What he cannot see is not drawn")
	await _fresh_level()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	var inside := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 30.0, 20.0)
	shape.shape = box
	inside.add_child(shape)
	var moon := DirectionalLight3D.new()
	moon.light_angular_distance = 4.0
	var street := Node3D.new()
	var weather := NightWeather.new()
	weather.world = world
	weather.indoor_area = inside
	weather.moon = moon
	weather.outside = [street]
	var camera := Camera3D.new()
	for node: Node in [world, inside, moon, street, weather, camera]:
		_level.add_child(node)
	camera.current = true
	var seen: Array[Array] = []
	for at: Vector3 in [Vector3(40.0, 1.6, 0.0), Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.2, 0.0), Vector3(0.0, -1.4, 0.0),
			Vector3(40.0, -1.4, 0.0), Vector3(0.0, 1.6, 0.0)]:
		camera.global_position = at
		await frames(2)
		seen.append([moon.visible, street.visible, moon.light_angular_distance])
	check(seen[0] == [true, true, 4.0], "out in the street: all of it, the moon's shadows as wide-edged as they are set")
	check(seen[1] == [true, true, weather.indoor_moon_softness] and seen[2] == seen[1],
		"indoors, down to the basement stairs' landing: the street and the moon through the windows, with a plain soft edge")
	check(seen[3] == [false, false, weather.indoor_moon_softness], "in the basement: no moon, no street, no rain")
	check(seen[4] == [true, true, 4.0], "low ground outside is not a basement")
	check(seen[5] == seen[1], "and all of it is back on the way up")
	_player.camera.current = true
	for node: Node in [weather, world, inside, moon, street, camera]:
		node.queue_free()
	var rain := (load("res://levels/part1/drizzle.tscn") as PackedScene).instantiate()
	var dry: Array[Node] = [rain, rain.get_node("Splashes")]
	check(dry.all(func(drops: GeometryInstance3D) -> bool: return drops.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
		"no lamp draws a shadow of the rain")
	rain.free()
	var slots := []
	for i in 4:
		slots.append(int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_quadrant_%d_subdiv" % i)))
	check(slots == [2, 3, 3, 4],
		"the lamps' shadows have 4, 16, 16 and 64 places: with 4, 4, 16 and 64 the lobby's lamps kept putting each other's out",
		str(slots))


## The plaster's noise reads its hash from a texture (make_hash_lattice.py):
## the same numbers the shader would work out, or every stain moves.
func _plaster_noise_tests() -> void:
	section("Weathered plaster")
	var path := "res://assets/textures/noise/hash_lattice.png"
	var setting: Dictionary = ProjectSettings.get_setting("shader_globals/hash_lattice", {})
	check(setting.get("value", "") == path, "the shader's table of random numbers is set for the whole project", str(setting))
	var table := (load(path) as Texture2D).get_image()
	var off := 0
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(37, 412), Vector2i(-1, -1), Vector2i(-200, 90), Vector2i(700, -256)]:
		var stored := table.get_pixel(posmod(cell.x, 1024), posmod(cell.y, 1024)).r
		if absf(stored - _lattice_hash(cell)) > 0.003:
			off += 1
	var import := FileAccess.get_file_as_string(path + ".import")
	check(table.get_size() == Vector2i(1024, 1024) and not table.has_mipmaps() and off == 0,
		"and holds the numbers the shader's own hash() gives, one to a texel (%d wrong)" % off)
	check(import.is_empty() or (import.contains("compress/mode=0") and import.contains("detect_3d/compress_to=0")),
		"kept exact: never compressed, whatever it is used on")


## hash() of weathered_plaster.gdshader (32-bit unsigned arithmetic).
static func _lattice_hash(cell: Vector2i) -> float:
	const WORD := 0xFFFFFFFF
	var h := (((cell.x + (1 << 20)) * 1597334677) & WORD) ^ (((cell.y + (1 << 20)) * 3812015801) & WORD)
	h = (h * 747796405 + 2891336453) & WORD
	h = (((h >> ((h >> 28) + 4)) ^ h) * 277803737) & WORD
	h = (h >> 22) ^ h
	return h / 4294967295.0


## Dust is soft and round (owner, 22 Dec 2026: "the particles too are pixelated").
func _dust_tests() -> void:
	section("Dust")
	var air := AirborneDust.new()
	air.volume = Vector3(2.0, 2.0, 2.0)
	_level.add_child(air)
	var puff := DustPuff.burst(_level, Vector3.ZERO, 1.0)
	for quad: QuadMesh in [air.draw_pass_1 as QuadMesh, puff.mesh as QuadMesh]:
		var look := quad.material as ShaderMaterial
		check(look != null and look.shader == AirborneDust.MOTE
			and is_equal_approx(float(look.get_shader_parameter(&"quad_size")), quad.size.x),
			"%s: the soft mote, told its size (%.0f mm)" % ["in the air" if quad == air.draw_pass_1 else "shaken loose", quad.size.x * 1000.0])
	check(AirborneDust.MOTE.code.contains("abs(PROJECTION_MATRIX[1][1])"),
		"its size on the screen is worked out right way up (upside down, under Vulkan, no mote was drawn at all)")
	air.queue_free()
	puff.queue_free()


static func _keycap_ok(hud: Control) -> bool:
	var keycap: String = hud.get_script().get_script_constant_map().get("KEYCAP", "")
	return keycap.begins_with(" ") and keycap.ends_with(" ") and keycap.contains("[bgcolor=") \
		and not keycap.contains("] %s [")
