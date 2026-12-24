extends TestSuite
## Phase 1 building greybox: layout dimensions, collision, every stair flight
## the player can use, the locked upper gate, flat 307's furniture, the tube
## lights, the common-area clutter, the corridor finishes, the optional flats
## (shell, what stands in them, the thing to look at in each, and the doors of
## the two that open only once the story is done with 307), the padlocked
## doors, the lift (gates, dials, the closed shaft and what stands in it), the
## blood trail of Scene 4, and the Scene 1-3 story chain.
##
##   Godot_console.exe --headless --path . res://tests/building_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")

var _level: Node3D
var _player: Player
var _space: PhysicsDirectSpaceState3D


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = LEVEL.instantiate()
	(_level.get_node("Arrival") as Arrival).autostart = false  # Scene 0: its own test (prologue_test)
	# The story's beats inside the building are the playthrough's to test: here
	# walking the flats would set them off (203's charge slams its door behind
	# him). WayIn stays: it lights 307's window, which is checked here.
	for beat: String in ["CorridorPuzzles", "FlatsChain", "Nudges", "Room407", "Flight", "FearAudio", "AtHisBack", "Descent", "WayOut"]:
		_level.get_node(beat).free()
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)
	_space = _level.get_world_3d().direct_space_state
	# The owner's stairs ghost (levels/part1/scene4_sequence.gd) would carry the
	# player off to 103 mid-test once the blood and the lift have been seen:
	# these tests measure the building, so it stays off here
	# (building_playthrough_test walks the sequence).
	(_level.get_node("Building/Triggers/StairsGhost") as Area3D).monitoring = false

	if wanted("audits"):
		_test_collision_audit()
		_test_no_z_fighting()
	if wanted("rooms"):
		await _rooms()
	if wanted("walks"):
		await _walks()
	if wanted("flats"):
		await _flats()
	finish()


## What stands where, and what it is.
func _rooms() -> void:
	_test_spawn_is_clear()
	_test_dimensions()
	_test_door_layout()
	_test_flat_307_furniture()
	_test_building_lights()
	_test_light_shafts()
	_test_clutter()
	_test_floor_finishes()
	_test_basement_is_closed()
	_test_basement_is_shaded_inside()
	_test_flooded_generator_room()
	_test_signs_are_paint()
	await _test_japanese_signs()
	_test_number_plates()
	_test_paper_notes()
	await _test_vents()
	_test_graffiti()
	_test_water_stains()
	_test_exit_signs()
	_test_fire_hydrants()
	_test_neighbour_lamp()
	await _test_drips()
	_test_lobby_of_a_japanese_block()
	_test_every_sign_is_placed()
	_test_street_windows()
	_test_optional_flats()
	_test_optional_flat_dressing()
	_test_padlocked_doors()
	_test_lift()
	_test_blood_trail()
	_test_scene6_beat()
	_test_sounds()
	_test_emergency_lamps()
	_test_scene5_setting()
	_test_drums()
	_test_sighting_setting()
	_test_owner_list_10_dec()
	_test_key_pickup_size()


## What works, and what he can walk: in this order (the story chain first:
## walking the stairs would fire its triggers).
func _walks() -> void:
	await _test_stair_gates()                # shut, before the chain sets what opens them
	await _test_lamp_states()
	await _test_story_chain()
	_test_opened_doors_collision()
	await _test_every_flight()
	await _test_upper_gate_blocks()
	await _test_lift_gate_blocks()


## Every flat walked, what is in it found, and what opens opened: with the
## chain's doors unlocked and the power out, as the story leaves them.
func _flats() -> void:
	for number: String in CHAIN_DOORS:
		GameState.set_flag(CHAIN_DOORS[number])
	GameState.set_flag(StoryFlags.POWER_OUT)
	await seconds(Door.RELEASE_DURATION + 0.4)
	await _test_optional_flat_walks()
	await _test_optional_flat_finds()
	await _test_room_diaries()
	_test_closets_and_sliding_doors()
	await _test_furniture_that_opens()


## The owner's sounds (5 Dec 2026: "we need to change the heavy breathing
## sounds, we need to add door opening with a creak like in horror movies and
## also the sound for slamming the door open"; tools/audio/gen_sfx.py): every
## wooden door creaks open and thuds shut; 307 takes his blows and bursts open
## with its own crash; the steel compound gate has no wooden creak; his
## breathing (Scene 4, Scene 6) and panting (the chase) are the new recordings
## and loop.
func _test_sounds() -> void:
	const SFX := "res://assets/audio/sfx/"
	var wooden: Array[Door] = []
	for node in _level.get_node("Building/Doors").find_children("*", "Door", true, false):
		if (node as Door).scene_file_path == "res://props/door/door.tscn":
			wooden.append(node as Door)
	var silent: PackedStringArray = []
	for d in wooden:
		var creaks := d.open_sound != null and d.open_sound.resource_path == SFX + "door_creak_open.wav"
		var thuds := d.close_sound != null and d.close_sound.resource_path == SFX + "door_close.wav"
		if not (creaks and thuds):
			silent.append(String(d.name))
	check(wooden.size() > 20 and silent.is_empty(),
		"every wooden door (%d) creaks open and thuds shut (door_creak_open, door_close)" % wooden.size(),
		", ".join(silent))
	# Owner, 5 Dec 2026: "when I open the locked doors which cannot be opened it
	# does not make any sound": every locked door says so when tried.
	var mute: PackedStringArray = []
	var locked_doors := 0
	var padlocked_doors := 0
	for d in wooden:
		if not d.locked:
			continue
		locked_doors += 1
		padlocked_doors += 1 if d.padlocked else 0
		var rattle := d.padlock_sound if d.padlocked else d.locked_sound
		var want := "padlock_rattle.wav" if d.padlocked else "door_locked_rattle.wav"
		if rattle == null or rattle.resource_path != SFX + want:
			mute.append(String(d.name))
	check(locked_doors > 20 and padlocked_doors > 10 and mute.is_empty(),
		"every locked door rattles when tried: %d locked, %d of them padlocked, which clank their bolt and padlock (door_locked_rattle, padlock_rattle)"
		% [locked_doors, padlocked_doors], ", ".join(mute))
	var creak := wooden[0].open_sound if not wooden.is_empty() else null
	check(creak != null and creak.get_length() >= 1.5,
		"the creak is long and slow, like a horror film's (%.1f s)" % (creak.get_length() if creak else 0.0))
	var door_307 := _level.get_node("Building/Doors/Door_307") as Door
	check(door_307.impact_sound != null and door_307.impact_sound.resource_path == SFX + "door_pound.wav"
		and door_307.breach_sound != null and door_307.breach_sound.resource_path == SFX + "door_burst_open.wav",
		"307 thuds under each blow and crashes when it bursts open (door_pound, door_burst_open)")
	check(door_307.slam_sound == null,
		"307 has no slam of its own: Scene 4 plays the slam, so it never sounds twice")
	var audio := door_307.get_node("Audio") as AudioStreamPlayer3D
	check(audio.bus == &"SFX", "door sounds play on the SFX bus")
	# Owner, 5 Dec 2026: yes to the gate's own iron creak.
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	check(gate.open_sound != null and gate.open_sound.resource_path == SFX + "gate_creak_open.wav"
		and gate.close_sound != null and gate.close_sound.resource_path == SFX + "gate_close.wav",
		"the steel compound gate groans open on rusty iron and clangs shut, unlike the wooden doors (gate_creak_open, gate_close)")
	check(gate.locked_sound != null and gate.locked_sound.resource_path == SFX + "gate_locked_rattle.wav",
		"locked, the gate rattles its chain when tried (gate_locked_rattle)")



## The owner's beat after 103 (3 Dec 2026; levels/part1/scene6_sequence.gd):
## the basement's generator-room door is locked and says the script's Scene 6
## lines; a sticky note on its leaf (the key is with security) can be read
## from the hall; the guard's body is at the desk only once the note has been
## read, in the desk's chair, his key ring at his hip, his collider clear of
## the desk; a trigger round the desk; the footsteps' way down the stairs;
## the compound gate's chain; on lights_red only the battery emergency lamps
## turn red, never the mains lamps (owner, 4 Dec 2026).
func _test_scene6_beat() -> void:
	# Matsubara Heights (S9): the power cut opens the basement and the generator room.
	for name: String in ["Door_GeneratorRoom", "Door_Basement"]:
		var door := _level.get_node("Building/Doors/" + name) as Door
		check(door.locked and not door.breachable and door.unlock_flag == StoryFlags.POWER_OUT
			and door.push_open_on_contact and not GameState.has_flag(door.unlock_flag),
			"%s is locked until the power cut (power_out), then pushes open" % name)
	check(_level.get_node_or_null("Building/Doors/Door_GeneratorRoom/Hinge/Panel/StickyNote") == null,
		"no note on the generator-room door (retired with the Puja story)")

	var reveal := _level.get_node("Building/GuardBody") as FlagReveal
	check(reveal.reveal_flag == StoryFlags.KEY_NOTE_READ and reveal.visible == GameState.has_flag(StoryFlags.KEY_NOTE_READ),
		"the guard's body is at the desk only once the note has been read (key_note_read)")
	var guard := _level.get_node("Building/GuardBody/DeadGuard") as DeadGuard
	var chair := _level.get_node("Building/Clutter/G_DeskChair") as Node3D
	check(guard.global_transform.is_equal_approx(chair.global_transform),
		"he sits in the desk's chair: the body stands where the chair stands, turned with it")
	var keys := guard.get_node("Keys") as PickupItem
	var socket := guard.find_child("KeysSocket", true, false) as Node3D
	check(keys.flag_on_pickup == StoryFlags.HAS_GENERATOR_KEY and keys.item.id == &"generator_key"
		and socket != null and keys.global_position.distance_to(socket.global_position) < 0.001,
		"his key ring (the generator-room key) hangs at his right hip and can be taken: has_generator_key")
	var face := guard.face_position()
	check(face.y > 1.0 and face.y < 1.45 and Vector2(face.x - chair.global_position.x, face.z - chair.global_position.z).length() < 0.4,
		"his face is where a seated man's head is, over the chair (%.2f m up)" % face.y)
	var guard_bodies := _body_rids(guard)
	var into_desk: PackedStringArray = []
	var desk := _level.get_node("Building/Clutter/G_Desk")
	for shape: CollisionShape3D in desk.find_children("*", "CollisionShape3D", true, false):
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape.shape
		query.transform = shape.global_transform
		for hit: Dictionary in _space.intersect_shape(query, 8):
			if (hit.collider as CollisionObject3D).get_rid() in guard_bodies:
				into_desk.append(String(shape.get_parent().name))
	check(not guard_bodies.is_empty() and into_desk.is_empty(),
		"he has a collider (%d bodies), and it keeps out of the desk" % guard_bodies.size(), ", ".join(into_desk))
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	var gate_said := gate.first_locked_lines.map(func(l: DialogueLine) -> String: return l.text)
	check(gate.slam_sound != null and gate_said == ["I came through here. It was open."],
		"the compound gate can slam (its own sound) and, found locked, says the script's Scene 7 lines", ", ".join(gate_said))
	var found := _level.get_node("Building/Triggers/GuardFound") as StoryTrigger
	check(found.required_flags == [StoryFlags.KEY_NOTE_READ] and found.set_flags == [StoryFlags.GUARD_FOUND]
		and Vector2(found.global_position.x - chair.global_position.x, found.global_position.z - chair.global_position.z).length() < 0.01,
		"a trigger round the desk, once the note has been read, says he has found him (guard_found)")

	_test_chase_setting()

	_test_gate_chain()
	var mains := _level.get_node("Building/Lights").get_children()
	var mains_only := func(l: Node) -> bool: return l is PoweredLight and (l as PoweredLight).red_flag.is_empty() and not (l as PoweredLight).battery
	check(mains.all(mains_only), "no mains lamp turns red (%d mains lamps)" % mains.size())


## Battery emergency lamps (owner, 4 Dec 2026, Phase 2; tools/greybox/
## gen_building.py EMERGENCY_LAMPS): the twin-spot kind, on walls on the way
## from the ground floor's corridor down to the basement, above head height;
## on battery, some flat; every one turns red on lights_red, one after another
## from the far end of the ground floor's corridor, all before she runs (0.7 s).
const EMERGENCY_LAMPS := {
	"CorridorEnd": {"storey": 0, "dead": true, "delay": 0.0},
	"Lobby": {"storey": 0, "dead": false, "delay": 0.3},
	"StairHead": {"storey": 0, "dead": false, "delay": 0.4},
	"BasementLanding": {"storey": -1, "dead": true, "delay": 0.5},
	"BasementHall": {"storey": -1, "dead": false, "delay": 0.6},
}


func _test_emergency_lamps() -> void:
	var fittings := _level.get_node("Building/Emergency")
	var wrong: PackedStringArray = []
	for lamp_name: String in EMERGENCY_LAMPS:
		var spec: Dictionary = EMERGENCY_LAMPS[lamp_name]
		var fitting := fittings.get_node_or_null(lamp_name) as Node3D
		if fitting == null or fitting.scene_file_path != "res://props/lights/emergency_light.tscn":
			wrong.append("%s: missing" % lamp_name)
			continue
		var light := fitting.get_node("Light") as PoweredLight
		var out := fitting.global_basis.z
		var wall := _hit(fitting.global_position + out * 0.05, -out)
		var behind := (fitting.global_position + out * 0.05).distance_to(wall) - 0.05
		var floor_y := int(spec.storey) * 3.0
		var box := _visual_aabb(fitting)
		if absf(behind) > 0.002:
			wrong.append("%s: its back is %.3f m off the wall" % [lamp_name, behind])
		if box.position.y < floor_y + 2.2 or box.end.y > floor_y + 2.8 - 0.01:
			wrong.append("%s: from %.2f to %.2f m up" % [lamp_name, box.position.y - floor_y, box.end.y - floor_y])
		if not light.battery or light.dead != bool(spec.dead) or light.red_flag != StoryFlags.LIGHTS_RED \
				or not is_equal_approx(light.red_delay, float(spec.delay)) or light.red_delay >= 0.7:
			wrong.append("%s: battery %s, flat %s, red on %s after %.2f s" % [lamp_name, light.battery, light.dead,
				light.red_flag, light.red_delay])
		if light.global_position.distance_to(fitting.global_position) > 0.4 or light.lit_mesh != fitting.get_node("Lamp_Emergency_Glass"):
			wrong.append("%s: its light is not at its lenses" % lamp_name)
	check(fittings.get_child_count() == EMERGENCY_LAMPS.size() and wrong.is_empty(),
		"%d battery emergency lamps hang on walls above head height, ground floor to basement, 2 of them flat; red in turn from the far end of the corridor"
		% EMERGENCY_LAMPS.size(), "; ".join(wrong))


## The lamps' states (props/lights/powered_light.gd), on lamps made for the
## test: a mains lamp, a battery lamp, a flat one, one the story switches on,
## one that turns red late.
func _test_lamp_states() -> void:
	var made: Array[PoweredLight] = []
	for setup: Dictionary in [{}, {"battery": true}, {"battery": true, "dead": true}, {"lit_flag": &"test_lit"},
			{"battery": true, "red_delay": 0.3}]:
		var omni: Node = OmniLight3D.new()                    # PoweredLight extends the abstract Light3D
		omni.set_script(load("res://props/lights/powered_light.gd"))
		var lamp := omni as PoweredLight
		lamp.red_flag = &"test_red"
		for key: String in setup:
			lamp.set(key, setup[key])
		add_child(lamp)
		made.append(lamp)
	var mains := made[0]
	var battery := made[1]
	var flat := made[2]
	var story := made[3]
	var late := made[4]
	var had_power_out := GameState.has_flag(StoryFlags.POWER_OUT)
	GameState.set_flag(StoryFlags.POWER_OUT, false)
	check(mains.visible and story.visible and not battery.visible and not flat.visible and not late.visible,
		"with the mains on, the mains lamps burn and the battery lamps are dark")
	GameState.set_flag(StoryFlags.POWER_OUT)
	check(not mains.visible and not story.visible and battery.visible and late.visible and not flat.visible,
		"the mains cut: the mains lamps go out, the battery lamps come on, a flat one stays dark")
	GameState.set_flag(&"test_lit")
	check(story.visible and story.is_powered, "a lamp's story flag lights it with the mains cut (307's, after the gate)")
	GameState.set_flag(&"test_red")
	var red := func(l: PoweredLight) -> bool: return l.is_red and l.visible and l.light_color.r > 0.9 and l.light_color.g < 0.2
	check(red.call(mains) and red.call(battery) and red.call(flat) and not late.is_red,
		"on its red flag a lamp burns red, power or none, flat battery or not; one with a delay waits")
	await seconds(0.45)
	check(red.call(late), "and turns red after its delay")
	GameState.set_flag(&"test_red", false)
	check(not made.any(func(l: PoweredLight) -> bool: return l.is_red) and battery.visible and not flat.visible
		and not mains.visible and story.visible, "the red taken back (a restart), each lamp is as the power and the story leave it")
	GameState.set_flag(&"test_lit", false)
	GameState.set_flag(StoryFlags.POWER_OUT, had_power_out)
	for lamp in made:
		lamp.queue_free()

	# Owner, 5 Dec 2026: "some flickering randomly". A minute of each style
	# (60 steps a second): how long it is lit, how often it strikes again.
	var stats := {}
	var twins: Array[PackedFloat32Array] = []
	for style: int in [PoweredLight.FlickerStyle.DROPOUTS, PoweredLight.FlickerStyle.STUTTER,
			PoweredLight.FlickerStyle.STUTTER, PoweredLight.FlickerStyle.DYING]:
		var omni: Node = OmniLight3D.new()
		omni.set_script(load("res://props/lights/powered_light.gd"))
		var lamp := omni as PoweredLight
		lamp.flicker = true
		lamp.flicker_style = style as PoweredLight.FlickerStyle
		add_child(lamp)
		lamp.set_process(false)
		var lit := 0
		var strikes := 0
		var was_lit := true
		var trace := PackedFloat32Array()
		for step in 3600:
			var level: float = lamp.call(&"_flicker_intensity", 1.0 / 60.0)
			trace.append(level)
			lit += 1 if level > 0.5 else 0
			strikes += 1 if level > 0.5 and not was_lit else 0
			was_lit = level > 0.5
		if style == PoweredLight.FlickerStyle.STUTTER:
			twins.append(trace)
		stats[style] = [lit / 3600.0, strikes]
		lamp.queue_free()
	var drop: Array = stats[PoweredLight.FlickerStyle.DROPOUTS]
	var stutter: Array = stats[PoweredLight.FlickerStyle.STUTTER]
	var dying: Array = stats[PoweredLight.FlickerStyle.DYING]
	check(drop[0] > 0.7 and stutter[0] > 0.5 and stutter[0] < 0.95 and int(stutter[1]) > 20 and dying[0] < 0.45 and int(dying[1]) > 5,
		"the flicker styles differ: drop-outs lit %d%% of a minute; a stuttering tube lit %d%%, striking %d times; a dying one lit %d%%, striking %d times"
		% [roundi(drop[0] * 100), roundi(stutter[0] * 100), stutter[1], roundi(dying[0] * 100), dying[1]])
	check(twins.size() == 2 and twins[0] != twins[1], "two tubes flickering the same way never flicker in step")

	# A flickering tube buzzes while it has power, and is silent without it.
	var buzzer: Node = OmniLight3D.new()
	buzzer.set_script(load("res://props/lights/powered_light.gd"))
	var tube := buzzer as PoweredLight
	tube.flicker = true
	tube.flicker_style = PoweredLight.FlickerStyle.STUTTER
	tube.buzz_sound = load("res://assets/audio/sfx/tube_buzz_loop.wav")
	GameState.set_flag(StoryFlags.POWER_OUT, false)
	add_child(tube)
	var buzz := tube.get_node_or_null("Buzz") as AudioStreamPlayer3D
	var buzzing := buzz != null and buzz.playing and buzz.bus == &"SFX"
	GameState.set_flag(StoryFlags.POWER_OUT)
	var silent := buzz != null and not buzz.playing
	var loops := tube.buzz_sound is AudioStreamWAV and (tube.buzz_sound as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	check(buzzing and silent and loops, "a flickering tube buzzes (a loop, on the SFX bus) while it has power and falls silent at the power cut")
	GameState.set_flag(StoryFlags.POWER_OUT, false)

	# A steady lamp's moment of trouble (the stairs sighting's landing lamp):
	# it blinks for the time asked, then burns steady again.
	var shaky: Node = OmniLight3D.new()
	shaky.set_script(load("res://props/lights/powered_light.gd"))
	var steady := shaky as PoweredLight
	add_child(steady)
	var levels: Array[float] = []
	steady.burst(0.6)
	for i in 20:
		await get_tree().physics_frame
		levels.append(steady.light_energy)
	await seconds(0.8)
	var blinked := levels.any(func(e: float) -> bool: return e < 0.3) and levels.any(func(e: float) -> bool: return e > 0.7)
	check(blinked and not steady.flicker and steady.visible and is_equal_approx(steady.light_energy, 1.0) and not steady.is_processing(),
		"a steady lamp's burst blinks it on and off, then it burns steady again")
	GameState.set_flag(StoryFlags.POWER_OUT, had_power_out)
	steady.queue_free()
	tube.queue_free()


## The chain and padlock on the compound gate (owner, 4 Dec 2026, Phase 2;
## tools/blender/build_props_kit.py gate_chain): there once the gate has
## slammed; its loop round the stem of the knob on the steel gate's bolt (yard
## side; Gate_Steel_Fittings), between the bolt and the knob; clear of the
## gate's leaf and in front of the wall where it runs past the jamb.
func _test_gate_chain() -> void:
	var reveal := _level.get_node("Building/GateChain") as FlagReveal
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	check(reveal.reveal_flag == StoryFlags.GATE_LOCKED and reveal.visible == GameState.has_flag(StoryFlags.GATE_LOCKED),
		"the chain and padlock are on the compound gate only once it has slammed (gate_locked)")
	var chain := reveal.get_node("Chain") as Node3D
	var closed := gate.global_transform * Transform3D(Basis.IDENTITY, gate.panel.position)   # the leaf shut
	# The knob's stem (build_props_kit GATE_KNOB; Blender (x, y, z) is Godot
	# (x, z, -y) in the leaf): from the bolt's rod, 3.25 cm out of the yard
	# face, to the knob's back, 7.2 cm out; the knob 2.4 cm across.
	var neck_a := closed * Vector3(-0.0325, -0.06, -0.38)
	var neck_b := closed * Vector3(-0.072, -0.06, -0.38)
	var loop := chain.global_transform * Vector3(0.27, 0.03, -0.045)                         # CHAIN_LEVER
	var off := Geometry3D.get_closest_point_to_segment(loop, neck_a, neck_b).distance_to(loop)
	check(off < 0.003, "its loop goes round the stem of the gate bolt's knob (%.1f mm off its axis)" % (off * 1000.0))
	var into_bolt := 0
	var into_knob := 0
	for mesh: MeshInstance3D in chain.find_children("*", "MeshInstance3D", true, false):
		for v: Vector3 in mesh.mesh.get_faces():
			var p := closed.affine_inverse() * (mesh.global_transform * v)         # in the shut leaf's frame
			if p.x > -0.0405 and p.y > -0.0805 and p.y < -0.0395 and p.z > -0.4705 and p.z < -0.2995:
				into_bolt += 1                                                      # its plate, straps and rod
			if p.x > -0.0845 and p.x < -0.0715 and Vector2(p.y + 0.06, p.z + 0.38).length() < 0.0125:
				into_knob += 1
	check(into_bolt == 0 and into_knob == 0,
		"the loop hangs between the bolt and the knob, clear of both (%d, %d points in)" % [into_bolt, into_knob])
	var gate_mesh := gate.get_node("Hinge/Panel/Fittings").scene_file_path
	check(gate_mesh.ends_with("Gate_Steel_Fittings.glb"), "the knob it goes round is the steel gate's (%s)" % gate_mesh.get_file())
	var leaf_face := (closed * Vector3(-Door.PANEL_SIZE.x / 2.0, 0.0, 0.0)).z
	var wall_face := _hit(Vector3(4.6, 0.95, 13.5), Vector3.BACK).z
	var jamb := _hit(Vector3(3.6, 0.95, 14.1), Vector3.RIGHT).x
	var into_leaf := 0
	var into_wall := 0
	for mesh: MeshInstance3D in chain.find_children("*", "MeshInstance3D", true, false):
		for v: Vector3 in mesh.mesh.get_faces():
			var w := mesh.global_transform * v
			if w.z > leaf_face - 0.003:
				into_leaf += 1
			if w.x > jamb + 0.0005 and w.z > wall_face + 0.0005:
				into_wall += 1
	check(into_leaf == 0 and into_wall == 0 and absf(wall_face - 14.0) < 0.001 and absf(jamb - 4.0) < 0.001,
		"it keeps out of the gate's leaf and runs in front of the wall past the jamb (%d, %d points in)" % [into_leaf, into_wall])


## 307's window (owner, 4 Dec 2026, Phase 2: "a real curtain lit through the
## fabric"): drawn cream curtains on both its bedroom windows, seen from the
## room and from the street, clear of its furniture; a lamp on the bedroom
## ceiling that the story lights again once the gate has slammed; the old
## glowing panel gone.
func _test_307_window() -> void:
	var wrong: PackedStringArray = []
	var furniture := _level.get_node("Building/Furniture307").get_children()
	for curtain_name: String in ["Curtain3_2250", "Curtain3_2550"]:
		var curtain := _level.get_node_or_null("Building/Windows/" + curtain_name) as Node3D
		if curtain == null or curtain.scene_file_path != "res://props/decor/curtain_backlit.tscn":
			wrong.append("%s: not the backlit curtain" % curtain_name)
			continue
		var cloth := (curtain.get_node("Curtain_Closed_Cream_Detail") as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		var code := cloth.shader.code if cloth and cloth.shader else ""
		if not ("cull_disabled" in code and "BACKLIGHT" in code and "FRONT_FACING" in code):
			wrong.append("%s: its cloth is not seen from both sides, or lets no light through" % curtain_name)
		if not curtain.find_children("*", "CollisionObject3D", true, false).is_empty():
			wrong.append("%s: collides" % curtain_name)
		var box := _visual_aabb(curtain)
		for piece: Node in furniture:
			if box.intersects(_visual_aabb(piece)):
				wrong.append("%s: into the %s" % [curtain_name, piece.name])
	check(wrong.is_empty(), "307's bedroom windows have real curtains drawn: both sides show, the light comes through, nothing runs into them",
		"; ".join(wrong))
	# Matsubara Heights S0: from the street 307's window is lit for his eyes,
	# a figure's shape behind its curtain (WayIn), until he comes in at the gate.
	var glow := _level.get_node("Flat307LensGlow")
	var panes := 0
	var shape: MeshInstance3D = null
	var to_eye := true
	for node: Node in glow.get_children():
		var mesh := node as MeshInstance3D
		if mesh == null:
			continue
		to_eye = to_eye and mesh.layers == 1
		if mesh.name == "Silhouette":
			shape = mesh
		elif mesh.global_position.y > 10.0 and mesh.global_position.y < 11.0 and mesh.global_position.x > 21.0 \
				and mesh.global_position.x < 27.0:
			panes += 1
	check(panes == 2 and shape != null and to_eye and shape.global_position.z > 8.18
		and _level.find_children("Flat307", "Light3D", true, false).is_empty(),
		"307's window glows for his eyes (both bedroom windows, layer 1), a figure's shape in front of the glow; no lamp lights it")


## Scene 5 (owner, 4 Dec 2026, Phase 2; levels/part1/scene5_sequence.gd): the
## 1st floor's landing listens once he has come to in 103 and read the
## circular; the sound comes from the 2nd floor, above it; the script's lines.
## The garbage drums (owner, 5 Dec 2026: "When I go down in the basement near
## the generator room there should be a drum for garbage where i should be
## able to hide and another tripped over and fallen"; tools/blender/
## build_drum.py, props/drum): one standing by the generator-room door to hide
## in, its front to the hall, clear of the door, reachable, searched by the
## chase; one knocked over against the south wall, its rubbish spilled out of
## its mouth, its lid on the floor with a collider of its own.
func _test_drums() -> void:
	var drum := _level.get_node_or_null("Building/Drums/Drum0") as GarbageDrum
	if not check(drum != null, "a garbage drum to hide in stands in the basement (Building/Drums/Drum0)"):
		return
	var gen_door := _level.get_node("Building/Doors/Door_GeneratorRoom") as Door
	var box := _visual_aabb(drum)
	var at := drum.global_position
	var doorway := Vector2(gen_door.global_position.x, gen_door.global_position.z - 0.5)   # the opening z -2.5..-1.5
	var near := Vector2(at.x, at.z).distance_to(doorway)
	var east_gap := 21.0 - box.end.x
	var clear_of_door := box.end.z < -2.5 - 0.5 or box.position.z > -1.5 + 0.5
	check(absf(at.y + 3.0) < 0.001 and near < 2.5 and clear_of_door and drum.global_basis.z.x < -0.99
		and east_gap > 0.015 and east_gap < 0.03,
		"it stands on the hall's floor %.1f m from the generator-room door, clear of its swing, its front to the hall, %.1f cm off the east wall"
		% [near, east_gap * 100.0])
	var lid_bodies := drum.get_node("LidHinge").find_children("*", "CollisionObject3D", true, false)
	var problems := CollisionAudit.run(drum)
	check(not _body_rids(drum.get_node("Model")).is_empty() and lid_bodies.is_empty() and problems.is_empty(),
		"it collides as its round shell (its convex hull, matching it); its loose lid is visual only", "; ".join(problems))
	check(drum.occupant == null and not drum.is_open and is_zero_approx((drum.get_node("LidHinge") as Node3D).rotation.x),
		"it is shut, its lid on, and empty")
	check(drum.open_sound != null and drum.open_sound.resource_path.ends_with("drum_lid_open.wav")
		and drum.close_sound != null and drum.close_sound.resource_path.ends_with("drum_lid_close.wav"),
		"its lid scrapes off and clangs back on (drum_lid_open, drum_lid_close)")
	var eye := Vector3(at.x, at.y + 1.62, at.z) + drum.global_basis.z * 1.0
	var aim := PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 0.6, 1 | Interactable.LAYER_INTERACTABLE, [_player.get_rid()])
	aim.collide_with_areas = true
	var seen := _space.intersect_ray(aim)
	var prompt := (seen.collider as Interactable).prompt if not seen.is_empty() and seen.collider is Interactable else ""
	check(prompt == "Hide in the drum", "looked at from in front, it offers 'Hide in the drum' (%s)" % (prompt if prompt else "nothing"))
	var way := _level.get_node_or_null("Building/Story/ChaseWays/Drum0") as Marker3D
	var links: PackedStringArray = way.get_meta(&"links", PackedStringArray()) if way else PackedStringArray()
	check(way != null and (way.global_position - at).dot(drum.global_basis.z) > 0.9 and links.size() >= 2,
		"the ghost has a way to the front of it, so the chase can search it (links %s)" % ", ".join(links))

	var fallen := _level.get_node_or_null("Building/Drums/DrumFallen") as Node3D
	var lid := _level.get_node_or_null("Building/Drums/DrumFallenLid") as Node3D
	if not check(fallen != null and lid != null, "a second drum lies knocked over, its lid by it (Building/Drums/DrumFallen, DrumFallenLid)"):
		return
	var lying := _visual_aabb(fallen)
	var mouth := fallen.global_basis.x                                    # its open end, in the model
	var floor_y := _hit(fallen.global_position + Vector3(0.0, 0.05, 0.0) + mouth * 0.8, Vector3.DOWN).y
	var south_gap := 2.0 - lying.end.z
	check(absf(lying.position.y - floor_y) < 0.003 and absf(lying.size.y - 0.62) < 0.01 and mouth.z < -0.99
		and south_gap > 0.015 and south_gap < 0.03 and fallen.global_position.x > 17.0,
		"it lies on its side on the floor (%.2f m high), its closed end %.1f cm off the south wall, its mouth to the hall, near the generator room"
		% [lying.size.y, south_gap * 100.0])
	var mouth_at := fallen.global_position + mouth * 0.46
	var spilled: PackedStringArray = []
	for piece: Node3D in _level.get_node("Building/Clutter").get_children():
		if piece.scene_file_path.ends_with("Trashbag.glb") and Vector2(piece.global_position.x - mouth_at.x, piece.global_position.z - mouth_at.z).length() < 1.2:
			spilled.append(String(piece.name))
	check(spilled.size() >= 2, "its rubbish has spilled out of its mouth (%s)" % ", ".join(spilled))
	var lid_box := _visual_aabb(lid)
	var lid_floor := _hit(lid.global_position + Vector3(0.45, 0.2, 0.0), Vector3.DOWN).y
	var lid_problems := CollisionAudit.run(lid) + CollisionAudit.run(fallen)
	check(absf(lid_box.position.y - lid_floor) < 0.003 and lid_problems.is_empty() and not _body_rids(lid).is_empty(),
		"its lid lies on the floor with a collider round it; both match what is drawn", "; ".join(lid_problems))
	var probe := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = 1
	var embedded: PackedStringArray = []
	for thing: Node3D in [drum, fallen, lid]:
		var b := _visual_aabb(thing)
		probe.size = b.size - Vector3.ONE * 0.02
		query.transform = Transform3D(Basis.IDENTITY, b.get_center())
		query.exclude = _body_rids(thing) + [_player.get_rid()]
		for hit: Dictionary in _space.intersect_shape(query, 4):
			embedded.append("%s in %s" % [thing.name, _level.get_path_to(hit.collider)])
	check(embedded.is_empty(), "neither drum nor the lid is pushed into a wall or another piece", "; ".join(embedded))


## Owner, 5 Dec 2026: something draws him down the ground floor's corridor,
## and from its far end, looking back, he sees a woman's silhouette go up the
## stairs (levels/part1/stairs_sighting.gd). What it stands on: "Hello?" in
## the lobby sets lobby_called_out; the lure comes from the padlocked door at
## the corridor's end (G-8); the trigger takes the corridor's end, before the
## power cut; her way starts out of sight of that end (in the lobby), crosses
## where it can be seen (the foot of the stairs, against the lit landing) and
## ends out of sight again (the half-landing); between him and her the lamp is
## dead and the landing's lamp burns, so she is a dark shape against light.
func _test_sighting_setting() -> void:
	# Matsubara Heights S2 (the 5 Dec lure and silhouette are retired with The
	# Investigation): his call into the lobby.
	var hello := _level.get_node("Building/Triggers/LobbyHello") as StoryTrigger
	check(hello.set_flags.has(StoryFlags.LOBBY_CALLED_OUT) and hello.lines.size() == 1
		and hello.lines[0].text == "Excuse me... is anyone here?",
		"his 'Excuse me... is anyone here?' in the lobby sets lobby_called_out")


func _test_scene5_setting() -> void:
	var trigger := _level.get_node("Building/Triggers/SoundAbove") as StoryTrigger
	var shape := (trigger.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var lo := trigger.global_position - shape.size / 2.0
	var hi := trigger.global_position + shape.size / 2.0
	check(trigger.required_flags == [StoryFlags.WOKE_IN_103, StoryFlags.GENERATOR_CLUE_READ]
		and trigger.blocking_flags == [StoryFlags.SOUND_ABOVE_HEARD] and trigger.set_flags == [StoryFlags.SOUND_ABOVE_HEARD]
		and lo.x < 0.01 and hi.x > 2.99 and lo.z < -1.59 and hi.z > -0.01 and absf(lo.y - 3.0) < 0.01,
		"Scene 5 listens on the whole 1st-floor landing, once he has come to in 103 and read the circular")
	# [Scene 5's sequence retired with the Puja story: its trigger stays, inert.]

## The chase (owner, 3 Dec 2026; levels/part1/chase.gd): five almirahs in the
## basement by the generator room, against its walls, each a hiding place; the
## basement door between the landing and the hall, standing open; the ghost's
## ways, every link walkable in a straight line; where she comes from and goes.
func _test_chase_setting() -> void:
	var almirahs := _level.get_node("Building/Almirahs").get_children()
	var placed: PackedStringArray = []
	for node: Node in almirahs:
		var a := node as Almirah
		var at := a.global_position if a else Vector3.ZERO
		var hide := a.find_child("HideSocket", true, false) as Node3D if a else null
		var ok := a != null and absf(at.y + 3.0) < 0.001 and at.x > 12.0 and at.x < 21.0 and at.z > -6.0 and at.z < 2.0 \
			and hide != null and not _body_rids(a).is_empty() and a.occupant == null and not a.is_open
		if not ok:
			placed.append(String(node.name))
	check(almirahs.size() == 5 and placed.is_empty(),
		"five almirahs stand in the basement hall by the generator room, shut and empty, a place to hide inside each",
		", ".join(placed))
	# Owner, 5 Dec 2026: "change the almirah hiding place opening and closing
	# sound": recordings (tools/audio/gen_sfx.py) in place of the synthesised pair.
	var unsounded: PackedStringArray = []
	for node: Node in almirahs:
		var a := node as Almirah
		var opens := a != null and a.door_sound != null and a.door_sound.resource_path.ends_with("almirah_open.wav")
		var shuts := a != null and a.close_sound != null and a.close_sound.resource_path.ends_with("almirah_shut.wav")
		if not opens or not shuts:
			unsounded.append(String(node.name))
	check(not almirahs.is_empty() and unsounded.is_empty(),
		"each almirah has its own sounds for opening (handle, rods, hinge) and for shutting", ", ".join(unsounded))
	var door := _level.get_node("Building/Doors/Door_Basement") as Door
	check(door != null and is_equal_approx(door.global_position.x, 3.1),
		"the basement door stands between the stair landing and the hall")
	var ways := _level.get_node("Building/Story/ChaseWays")
	var doors: Array[RID] = [_player.get_rid()]          # the doors swing: she pushes through them
	for d: Node in _level.get_node("Building/Doors").get_children():
		doors.append_array(_body_rids(d))
	for gate: StairGate in _level.get_node("Building/StairGates").get_children():
		doors.append(gate.lattice.get_rid())             # open by the time anything chases him (_test_stair_gates)
	var blocked: PackedStringArray = []
	var one_way: PackedStringArray = []
	var links := 0
	for marker: Node3D in ways.get_children():
		for other: String in marker.get_meta(&"links", PackedStringArray()):
			var there := ways.get_node_or_null(other) as Node3D
			if there == null or not (there.get_meta(&"links", PackedStringArray()) as PackedStringArray).has(String(marker.name)):
				one_way.append("%s -> %s" % [marker.name, other])
				continue
			links += 1
			var ray := PhysicsRayQueryParameters3D.create(marker.global_position + Vector3.UP * 0.9,
				there.global_position + Vector3.UP * 0.9, 1, doors)
			var hit := _space.intersect_ray(ray)
			if not hit.is_empty():
				blocked.append("%s - %s at %s" % [marker.name, other, _round3(hit.position)])
	check(ways.get_child_count() >= 50 and one_way.is_empty(), "the ghost's ways: %d places, every link both ways" % ways.get_child_count(),
		", ".join(one_way.slice(0, 6)))
	check(blocked.is_empty(), "every one of the ways' links (%d) can be walked straight, at a body's height" % (links / 2),
		"; ".join(blocked.slice(0, 8)))
	var start := ways.get_node("B-1") as Node3D
	var exit := _level.get_node("Building/Story/GhostExit") as Node3D
	var chase := _level.get_node("Chase") as Chase
	check(chase.start_marker == start and absf(start.global_position.y) < 0.01 and start.global_position.distance_to(Vector3(2.3, 0, -1.933)) < 0.1
		and absf(exit.global_position.y + 3.0) < 0.01 and exit.global_position.x < door.global_position.x,
		"the Occupant starts at the top of the basement stairs and withdraws through the basement door")


func _round3(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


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
	var cull_errors: PackedStringArray = []
	var occluders := _level.get_node("Building/Geometry").find_children("*", "OccluderInstance3D", true, false)
	for cut: OccluderInstance3D in occluders:
		var wall := cut.get_parent() as CSGBox3D
		var volume := cut.occluder as BoxOccluder3D
		if not wall or not volume or not cut.transform.is_equal_approx(Transform3D.IDENTITY):
			cull_errors.append(str(cut.get_path()))
			continue
		var gap := wall.size - volume.size
		if gap[gap.min_axis_index()] < 0.03 or wall.operation != CSGShape3D.OPERATION_UNION:
			cull_errors.append(str(cut.get_path()))
	check(not occluders.is_empty() and cull_errors.is_empty(), "occlusion stays inside solid masonry, clear of doorways and windows",
		", ".join(cull_errors.slice(0, 3)))
	# 3rd-floor corridor (owner, 11 Dec 2026: "narrower paths ... a more
	# claustrophobic vibe"): between the doors both walls are lined to 1.2 m;
	# round a door its alcove keeps the old 1.6 m.
	var width := _gap(Vector3(10, 10, -0.8), Vector3.BACK, Vector3.FORWARD)
	check(absf(width - 1.2) < 0.005, "between the doors the corridor is lined to 1.2 m wide (%.3f)" % width)
	var alcove := _gap(Vector3(12.75, 10, -0.8), Vector3.BACK, Vector3.FORWARD)      # beside 303's doorway
	check(absf(alcove - 1.6) < 0.005, "at a door its alcove keeps 1.6 m (%.3f)" % alcove)
	var height := _gap(Vector3(11, 10, -0.8), Vector3.UP, Vector3.DOWN)
	check(absf(height - 2.8) < 0.005, "corridor clear height is 2.8 m (%.3f)" % height)
	# Stair lane A on a flight (between the core west wall and the mid wall).
	var lane := _gap(Vector3(0.7, 4.0, -2.8), Vector3.RIGHT, Vector3.LEFT)
	check(absf(lane - 1.4) < 0.005, "stair flight is 1.4 m wide (%.3f)" % lane)
	for storey_index in range(-1, 3):
		var base := storey_index * 3.0
		var first := _hit(Vector3(0.7, base + 1.8, -2.767), Vector3.RIGHT)
		var second := _hit(Vector3(2.3, base + 3.3, -2.933), Vector3.LEFT)
		check(absf(first.x - 1.269) < 0.005 and absf(second.x - 1.731) < 0.005,
			"both handrails stand 90 cm above the step noses on storey %d" % storey_index, "%s / %s" % [first, second])
	var storey := _hit(Vector3(15, 10, -0.8), Vector3.DOWN).y - _hit(Vector3(15, 7, -0.8), Vector3.DOWN).y  # 3rd floor - 2nd floor
	check(absf(storey - 3.0) < 0.005, "floor-to-floor height is 3.0 m (%.3f)" % storey)


func _test_door_layout() -> void:
	var doors := _level.get_node("Building/Doors")
	var leaks: PackedStringArray = []
	for door: Door in doors.get_children():
		if not door.name.begins_with("Door_G-"):
			continue
		var toward := Vector3.BACK if door.global_position.z > -0.8 else Vector3.FORWARD
		for offset: Vector3 in [Vector3(0.005, 1.6, 0), Vector3(0.995, 1.6, 0), Vector3(0.5, 2.09, 0)]:
			var seam := door.global_position + offset
			if _space.intersect_ray(PhysicsRayQueryParameters3D.create(seam - toward * 0.5, seam + toward * 0.2, 1)).is_empty():
				leaks.append("%s at %s" % [door.name, offset])
	check(leaks.is_empty(), "no sightline past either jamb or the head of a closed 1F door", "; ".join(leaks))
	var third := doors.get_children().filter(func(d: Node) -> bool: return String(d.name).begins_with("Door_3"))
	check(third.size() == 8, "8 flat doors on the 3rd floor (%d)" % third.size())
	var door_307 := doors.get_node("Door_307") as Door
	var furthest := 0.0
	for d: Node3D in third:
		furthest = maxf(furthest, d.global_position.x)
	check(is_equal_approx(door_307.global_position.x, furthest) and door_307.global_position.z > -0.5,
		"307 is the last door on the street side (x %.1f)" % door_307.global_position.x)
	check(door_307.locked and not door_307.breachable and not door_307.padlocked and door_307.push_open_on_contact
		and door_307.unlock_flag == StoryFlags.CORRIDOR_4_CLEAR,
		"307 is locked until the quiet crossing with the key from 305, no padlock")
	# Leaves (owner, 3 Dec 2026): the panelled door everywhere, its visual the
	# collider's size; varnished on the ground and 1st floors, peeling paint
	# above. The compound gate (owner, 4 Dec 2026): the steel gate, unpainted
	# by the generator (its own rusted paint), its visual the collider's size.
	var leaf_problems: PackedStringArray = []
	for d: Door in doors.get_children():
		var leaf := AABB()                                  # in the panel's frame (some stand ajar)
		var meshes := d.get_node("Hinge/Panel/Mesh").find_children("*", "MeshInstance3D", true, false)
		for i in meshes.size():
			var m := meshes[i] as MeshInstance3D
			var b := (d.panel.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			leaf = b if i == 0 else leaf.merge(b)
		var shape_box := AABB()
		var shapes := d.panel.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D)
		for i in shapes.size():
			var cs := shapes[i] as CollisionShape3D
			var part := AABB(cs.position - (cs.shape as BoxShape3D).size / 2.0, (cs.shape as BoxShape3D).size)
			shape_box = part if i == 0 else shape_box.merge(part)
		var is_gate := d.name == &"Gate_Compound"
		var flat_door := String(d.name).begins_with("Door_") and d.name not in [&"Door_GeneratorRoom", &"Door_Basement"]
		var peeling := d.finish != null and d.finish.resource_path.ends_with("wood_paint_peeling.tres")
		var wants_peeling := not is_gate and (not flat_door or d.global_position.y >= 6.0 - 0.01 or d.global_position.y < -0.01)
		var model := "Gate_Steel.glb" if is_gate else ("Door_Panelled_Broken.glb" if d.broken else "Door_Panelled.glb")
		var off := (leaf.size - shape_box.size).abs()
		if not d.get_node("Hinge/Panel/Mesh").scene_file_path.ends_with(model) \
				or (is_gate and d.finish != null) \
				or off[off.max_axis_index()] > 0.005 or leaf.get_center().length() > 0.005 \
				or peeling != wants_peeling:
			leaf_problems.append("%s (%s, %s, size %s vs %s)" % [d.name, model, "peeling" if peeling else "unpainted",
				leaf.size, shape_box.size])
	check(leaf_problems.is_empty(), "every door is the panelled leaf (203's broken through), varnished on the ground and 1st floors, peeling paint above; the compound gate is the steel gate; each leaf the size of its collider",
		"; ".join(leaf_problems.slice(0, 4)))


## Flat 307 is furnished with interior kit pieces (CC0 Poly Haven models):
## each stands inside its room, on what it should rest on, clear of the walls
## and of each other, and the walk from the door to the necklace stays open.
## The necklace lies "beside the bed, partly underneath it" (Part I script).
const FLAT_307 := {"x": Vector2(21.0, 27.0), "front_z": Vector2(0.2, 4.2), "bedroom_z": Vector2(4.4, 8.2),
	"floor": 9.0, "ceiling": 11.8}
const FURNITURE_307 := {
	"Bed": "Bed_IronCot", "Nightstand": "Nightstand_Painted", "Cabinet": "Cabinet_Painted",
	"BedroomChair": "Chair_Monobloc", "BedroomFan": "Fan_Ceiling", "TVTable": "Table_Small",
	"FrontRoomChair": "Chair_Monobloc", "Bench": "Bench_Painted",
	"Clock": "Clock_Wall", "FrontRoomFan": "Fan_Ceiling",
}


func _test_flat_307_furniture() -> void:
	var furniture := _level.get_node("Building/Furniture307")
	var wrong := []
	for piece: String in FURNITURE_307:
		var node := furniture.get_node_or_null(piece)
		var path := "res://assets/models/interior/%s.glb" % FURNITURE_307[piece]
		if node == null or node.scene_file_path != path:
			wrong.append(piece)
	check(wrong.is_empty() and furniture.get_child_count() == FURNITURE_307.size(),
		"307 has its %d interior kit pieces (Poly Haven models)" % FURNITURE_307.size(), "wrong/missing: %s" % [wrong])
	var greybox_bed := _level.find_child("Bed307*", true, false)
	check(greybox_bed == null, "the greybox box bed and pillow are gone")
	var tv := _level.get_node("Building/Props/TV")
	check(tv is HauntedTV and tv.get_node("Body/Model").scene_file_path == "res://assets/models/interior/TV_CRT.glb"
		and _level.find_child("Radio*", true, false) == null, "the haunted TV is the kit's CRT (no radio any more)")

	# Placement: inside the right room, resting on the floor / table / ceiling / wall.
	var boxes := {}
	var outside := []
	var unsupported := []
	for piece: String in FURNITURE_307:
		boxes[piece] = _visual_aabb(furniture.get_node(piece))
	boxes["TV"] = _visual_aabb(tv.get_node("Body/Model"))
	for piece: String in boxes:
		var box: AABB = boxes[piece]
		var room: Vector2 = FLAT_307.front_z if box.get_center().z < 4.3 else FLAT_307.bedroom_z
		if box.position.x < FLAT_307.x.x - 0.001 or box.end.x > FLAT_307.x.y + 0.001 				or box.position.z < room.x - 0.001 or box.end.z > room.y + 0.001 				or box.position.y < FLAT_307.floor - 0.002 or box.end.y > FLAT_307.ceiling + 0.002:
			outside.append("%s %s" % [piece, box])
		var rests_on: float = FLAT_307.floor
		match piece:
			"TV": rests_on = (boxes["TVTable"] as AABB).end.y
			"BedroomFan", "FrontRoomFan": rests_on = NAN
			"Clock": rests_on = NAN
		if is_nan(rests_on):
			if piece == "Clock":
				if absf(box.end.x - FLAT_307.x.y) > 0.005:
					unsupported.append("Clock: %.3f m off the east wall" % (FLAT_307.x.y - box.end.x))
			elif absf(box.end.y - FLAT_307.ceiling) > 0.002:
				unsupported.append("%s: top %.3f, ceiling %.1f" % [piece, box.end.y, FLAT_307.ceiling])
		elif absf(box.position.y - rests_on) > 0.002:
			unsupported.append("%s: bottom %.4f, expected %.4f" % [piece, box.position.y, rests_on])
	check(outside.is_empty(), "307 furniture stays inside its room (walls, floor, ceiling)", "; ".join(outside))
	check(unsupported.is_empty(), "307 furniture rests on the floor (TV on its table, fans on the ceiling, clock on the wall)",
		"; ".join(unsupported))

	# No two pieces inside each other (touching is fine: the TV on its table).
	var overlaps := []
	var names := boxes.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			if (boxes[names[i]] as AABB).grow(-0.002).intersects((boxes[names[j]] as AABB).grow(-0.002)):
				overlaps.append("%s / %s" % [names[i], names[j]])
	check(overlaps.is_empty(), "307 furniture pieces don't overlap", ", ".join(overlaps))

	# The player's capsule fits all along the walk door -> bedroom -> necklace
	# (the playthrough also walks it with real input).
	var route := [Vector3(25.5, 9.0, 0.75), Vector3(22.5, 9.0, 3.2), Vector3(22.5, 9.0, 5.2), Vector3(25.2, 9.0, 6.5)]
	var capsule := _player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var blocked := []
	for k in route.size() - 1:
		var a: Vector3 = route[k]
		var b: Vector3 = route[k + 1]
		var steps := ceili(a.distance_to(b) / 0.1)
		for t in steps + 1:
			var at := a.lerp(b, float(t) / steps) + Vector3.UP * (capsule.position.y + 0.02)
			query.transform = Transform3D(capsule.global_basis, at)
			for hit: Dictionary in _space.intersect_shape(query, 1):
				blocked.append("%s at %s" % [_level.get_path_to(hit.collider), _round(at)])
	check(blocked.is_empty(), "the walk from 307's door to the necklace is clear of furniture", "; ".join(blocked.slice(0, 3)))

	var bed: AABB = boxes["Bed"]
	# The cot is open above its springs: its collider stops at the rails
	# instead of filling the bed's bounding box up to the headboard.
	var deck := _hit(Vector3(bed.get_center().x, FLAT_307.floor + 1.1, bed.get_center().z), Vector3.DOWN).y - FLAT_307.floor
	check(deck > 0.3 and deck < 0.55, "the cot's collision follows its frame (springs at %.2f m, not a 1.2 m box)" % deck)


## The building's own lamps (Building/Fixtures and Building/Lights; the
## generator's FLOOR_LIGHTS). Every lamp is a fitting on the ceiling. One that
## works has a light of the same name just under it, and the light dims the
## fitting's glow with the power. Every floor has its own: the fitting, the
## colour of the light, and what each lamp does while the building has power:
##   steady   lit
##   flicker  lit, dropping out like a dying tube
##   stutter  lit, a failing starter: bursts of blinking, dark moments
##   dying    mostly dark, struggling to strike
##   hanging  come away from the ceiling at one end, hanging; lit, stuttering
##   dead     a spent tube: grey, no glow, no light
##   empty    the tube taken out: a bare batten, no light
##   hanging_dead  hanging, with a spent tube
## In the story as built the power is cut before the player leaves the ground
## floor, so above it the fittings are what shows, by torch. Owner, 5 Dec
## 2026: "the lightings within the building are very uniform some of the
## tubelights should be non functional some flickering randomly and some like
## broken and hanging".
const TUBE_SCENE := "res://props/lights/tube_light.tscn"
const LIGHT_FITTINGS := {
	"tube": {"glow": "Tube", "glow_hanging": "Drop/Fitting/Tube",
		"steady": TUBE_SCENE, "flicker": TUBE_SCENE, "stutter": TUBE_SCENE, "dying": TUBE_SCENE,
		"hanging": "res://props/lights/tube_light_hanging.tscn",
		"dead": "res://props/lights/tube_light_dead.tscn", "empty": "res://props/lights/tube_light_empty.tscn",
		"hanging_dead": "res://props/lights/tube_light_hanging_dead.tscn"},
	"dome": {"glow": "Lamp_Dome_Glass",
		"steady": "res://props/lights/dome_light.tscn", "flicker": "res://props/lights/dome_light.tscn"},
}
const LIT_STATES: Array[String] = ["steady", "flicker", "stutter", "dying", "hanging"]
## How each flickering state flickers (PoweredLight.FlickerStyle).
const FLICKER_STYLES := {"flicker": PoweredLight.FlickerStyle.DROPOUTS, "stutter": PoweredLight.FlickerStyle.STUTTER,
	"dying": PoweredLight.FlickerStyle.DYING, "hanging": PoweredLight.FlickerStyle.STUTTER}
const TUBE_PARTS: Array[String] = ["Tube", "EndL", "EndR"]   # what an empty batten has lost
const FLOOR_LIGHTS := {
	# The flooded generator room's tubes (on the generator's circuit) are the
	# basement's too: one steady, one spent, one stuttering, one hanging spent.
	-1: {"name": "basement", "fitting": "tube", "warm": false,
		"lamps": {"LandingB1": "steady", "BasementHall": "flicker", "GenRoom25": "steady", "GenRoom30": "dead",
			"GenRoom35": "stutter", "GenRoom40": "hanging_dead"}},
	# Seen with the power on: dead by the stairs (the lit landing stands out
	# beyond it), steady, hanging and stuttering, dying at the dead end.
	0: {"name": "ground", "fitting": "tube", "warm": false,
		"lamps": {"LobbyLight": "flicker", "Corridor0_6": "dead", "Corridor0_12": "steady", "Corridor0_18": "hanging",
			"Corridor0_24": "dying", "Landing0": "steady", "Half0": "steady", "Desk": "steady", "Meters": "steady", "ServiceEnd": "dead"}},
	# Looked after: dome lamps with a bulb in them, all of them working.
	1: {"name": "1st", "fitting": "dome", "warm": true,
		"lamps": {"Corridor1_6": "steady", "Corridor1_12": "steady", "Corridor1_18": "steady", "Corridor1_24": "steady",
			"Landing1": "steady", "Half1": "steady", "Family": "steady", "Laundry": "steady"}},
	# Damp, the repairs given up: one tube stutters outside 203, the far half
	# is out (one batten hangs), and the last batten, by the step ladder, has no tube in it.
	2: {"name": "2nd", "fitting": "tube", "warm": false,
		"lamps": {"Corridor2_6": "steady", "Corridor2_12": "stutter", "Corridor2_18": "hanging_dead", "Corridor2_24": "empty",
			"Landing2": "steady", "Half2": "steady", "Repair": "steady", "RepairExit": "stutter"}},
	# Dark: only the tube outside 307 still comes on, and it flickers; one dead batten hangs.
	3: {"name": "3rd", "fitting": "tube", "warm": false,
		"lamps": {"Corridor3_6": "dead", "Corridor3_12": "hanging_dead", "Corridor3_18": "dead", "Corridor3_24": "flicker",
			"Landing3": "steady", "Dogleg": "flicker", "HiddenReturn": "hanging_dead"}},
	# Abandoned, behind the grill gate: nothing works.
	4: {"name": "4th", "fitting": "tube", "warm": false,
		"lamps": {"Corridor4_6": "dead", "Corridor4_12": "dead", "Corridor4_18": "dead", "Corridor4_24": "dead",
			"Landing4": "dead"}},
}


func _test_light_shafts() -> void:
	var errors: PackedStringArray = []
	var motes := _level.get_node("Building/Motes")
	var drawn := AirborneDust.MOTE.code
	if drawn.contains("EMISSION") or drawn.contains("unshaded"):
		errors.append("dust_mote.gdshader gives light of its own")
	for cloud: AirborneDust in motes.get_children():
		var motion := cloud.process_material as ParticleProcessMaterial
		var speck := cloud.draw_pass_1 as QuadMesh
		var lit := speck.material as ShaderMaterial
		var bounds := AABB(cloud.global_position - cloud.volume * 0.5, cloud.volume)
		if not motion.emission_box_extents.is_equal_approx(cloud.volume * 0.5) \
				or lit == null or lit.shader != AirborneDust.MOTE \
				or cloud.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
				or bounds.intersects(AABB(Vector3(21.0, 9.0, 0.2), Vector3(6.0, 2.8, 8.0))):
			errors.append(str(cloud.name))
	check(motes.get_child_count() > 0 and errors.is_empty(), "dust only catches existing light and leaves 407's air clear",
		", ".join(errors))


func _test_building_lights() -> void:
	var fixtures := _level.get_node("Building/Fixtures")
	var lights := _level.get_node("Building/Lights")
	var every_light := _level.find_children("*", "Light3D", true, false)
	var named := 0
	var working := 0
	var misplaced: PackedStringArray = []
	var miswired: PackedStringArray = []
	var glowing: PackedStringArray = []
	var miscoloured: PackedStringArray = []
	var by_floor: PackedStringArray = []
	var hanging: PackedStringArray = []
	var low_hanging: PackedStringArray = []
	for storey: int in FLOOR_LIGHTS:
		var floor_lights: Dictionary = FLOOR_LIGHTS[storey]
		var kind: Dictionary = LIGHT_FITTINGS[floor_lights.fitting]
		var lamps: Dictionary = floor_lights.lamps
		var counts := {}
		for lamp: String in lamps:
			var state: String = lamps[lamp]
			var lit := LIT_STATES.has(state)
			named += 1
			working += 1 if lit else 0
			counts[state] = int(counts.get(state, 0)) + 1
			var fixture := fixtures.get_node_or_null(lamp) as Node3D
			if fixture == null:
				misplaced.append("%s: no fitting" % lamp)
				continue

			# The fitting: its floor's kind, in the state the design gives the
			# lamp, flush under this storey's ceiling (storeys are 3 m, ceilings 2.8 m up).
			var ceiling := _hit(fixture.global_position + Vector3.DOWN * 0.1, Vector3.UP)
			var gap := ceiling.y - fixture.global_position.y
			var box := _visual_aabb(fixture)
			if fixture.scene_file_path != String(kind.get(state, "")):
				misplaced.append("%s: is %s, where the design has a %s (%s)" % [lamp, fixture.scene_file_path.get_file(), floor_lights.fitting, state])
			elif gap < -0.001 or gap > 0.01 or absf(box.end.y - ceiling.y) > 0.01:
				misplaced.append("%s: %.3f m under the ceiling, its top %.3f m" % [lamp, gap, ceiling.y - box.end.y])
			elif absf(ceiling.y - (storey * 3.0 + 2.8 + (1.6 if lamp.begins_with("Half") else 0.0))) > 0.005:
				misplaced.append("%s: under the ceiling at %.2f m, which is not the %s floor's" % [lamp, ceiling.y, floor_lights.name])
			if state.begins_with("hanging"):
				# Hangs from the ceiling at one end, its loose end well down, but
				# above the head of anyone walking under it (it has no collision).
				var drop := ceiling.y - box.position.y
				var clearance := box.position.y - (ceiling.y - 2.8)
				hanging.append("%s %.2f m down" % [lamp, drop])
				if drop < 0.5 or clearance < 1.95 or not fixture.find_children("*", "CollisionObject3D", true, false).is_empty():
					low_hanging.append("%s: hangs %.2f m, its lowest point %.2f m over the floor" % [lamp, drop, clearance])

			var light := lights.get_node_or_null(lamp) as PoweredLight
			if not lit:
				# No light, by any name, and nothing on the fitting that glows.
				var near: PackedStringArray = []
				for other: Light3D in every_light:
					if other.global_position.distance_to(fixture.global_position) < 1.0:
						near.append(String(other.name))
				if light != null or not near.is_empty():
					miswired.append("%s: %s, but has a light (%s)" % [lamp, state, ", ".join(near)])
				var emissive: PackedStringArray = []
				var shown: PackedStringArray = []
				var battens := 0
				for mesh: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
					if not mesh.is_visible_in_tree():
						continue
					if TUBE_PARTS.has(String(mesh.name)):
						shown.append(String(mesh.name))
					else:
						battens += 1
					for surface in mesh.mesh.get_surface_count():
						var material := mesh.get_active_material(surface) as BaseMaterial3D
						if material != null and material.emission_enabled:
							emissive.append(String(mesh.name))
				if not emissive.is_empty():
					glowing.append("%s: %s, but its %s can glow" % [lamp, state, ", ".join(emissive)])
				elif battens == 0 or shown.size() != (TUBE_PARTS.size() if state in ["dead", "hanging_dead"] else 0):
					glowing.append("%s: %s, but shows %d part(s) of the batten and of the tube %s"
						% [lamp, state, battens, "nothing" if shown.is_empty() else ", ".join(shown)])
				continue

			# A lamp that works: its light is wired to this fitting's glass, hangs
			# clear under it (the fitting does not stand in its own light) and
			# close to the ceiling, and flickers only if the design says so.
			var glow_path := String(kind.get("glow_" + state, kind.glow))
			var glow := fixture.get_node_or_null(glow_path) as MeshInstance3D
			if light == null or glow == null or light.lit_mesh != glow:
				miswired.append("%s: no light wired to its %s" % [lamp, glow_path])
				continue
			if state == "hanging":
				# By the hanging tube's middle (its LightAt), not under the ceiling.
				var at := fixture.get_node("LightAt") as Node3D
				var off := light.global_position.distance_to(at.global_position)
				var by_tube := light.global_position.distance_to(glow.global_position)
				if off > 0.01 or by_tube > 0.12:
					miswired.append("%s: its light is %.3f m from the hanging tube's LightAt, %.2f m from the tube" % [lamp, off, by_tube])
			else:
				var aside := Vector2(light.global_position.x - fixture.global_position.x,
					light.global_position.z - fixture.global_position.z).length()
				var clear := box.position.y - light.global_position.y
				var below := ceiling.y - light.global_position.y
				if aside > 0.01 or clear < 0.02 or below > 0.3:
					miswired.append("%s: its light is %.2f m to the side, %.3f m under the fitting's lowest point, %.2f m under the ceiling"
						% [lamp, aside, clear, below])
			var flickers := state != "steady"
			var buzz := light.buzz_sound.resource_path.get_file() if light.buzz_sound else ""
			var wants_buzz := "tube_buzz_loop.wav" if flickers and floor_lights.fitting == "tube" else ""
			if light.flicker != flickers:
				miswired.append("%s: %s" % [lamp, "flickers" if light.flicker else "does not flicker"])
			elif flickers and light.flicker_style != FLICKER_STYLES[state]:
				miswired.append("%s: flickers in style %d, where the design has %s" % [lamp, light.flicker_style, state])
			elif buzz != wants_buzz:
				miswired.append("%s: buzz '%s', where the design has '%s'" % [lamp, buzz, wants_buzz])
			elif not light.shadow_enabled:
				miswired.append("%s: casts no shadows" % lamp)

			# Its glass goes dark when the light loses power and glows again with it.
			var glass := glow.material_override as StandardMaterial3D
			if glass == null or not glass.emission_enabled or not glow.is_visible_in_tree():
				glowing.append("%s: its %s cannot glow" % [lamp, kind.glow])
				continue
			var was_powered := light.is_powered
			light.set_powered(false)
			var dark := glass.emission_energy_multiplier
			var off := not light.visible
			light.set_powered(true)
			var bright := glass.emission_energy_multiplier
			var on := light.visible and light.light_energy > 0.0
			light.set_powered(was_powered)
			if dark > 0.0 or bright <= 0.0 or not off or not on:
				glowing.append("%s: glow %.1f and light %s without power, glow %.1f and light %s with"
					% [lamp, dark, "off" if off else "on", bright, "on" if on else "off"])

			# Bulbs behind opal glass are warm, tubes are not: the light and the glass agree.
			var warmth := light.light_color.r - light.light_color.b
			var glass_warmth := glass.emission.r - glass.emission.b
			var warm: bool = floor_lights.warm
			if (warm and (warmth < 0.25 or glass_warmth < 0.25)) or (not warm and (warmth > 0.1 or glass_warmth > 0.1)):
				miscoloured.append("%s: light %s, glass %s" % [lamp, light.light_color, glass.emission])
		var parts: PackedStringArray = []
		for state: String in ["steady", "flicker", "stutter", "dying", "hanging", "dead", "empty", "hanging_dead"]:
			if counts.has(state):
				parts.append("%d %s" % [counts[state], state])
		by_floor.append("%s %s" % [floor_lights.name, ", ".join(parts)])

	check(misplaced.is_empty() and fixtures.get_child_count() == named,
		"every building lamp is a fitting flush under its ceiling: %d, tubes on every floor but the 1st, which has dome lamps (%d fittings in the scene)"
		% [named, fixtures.get_child_count()], "; ".join(misplaced))
	check(miswired.is_empty() and lights.get_child_count() == working,
		"a lamp that works has its light just under its fitting, a dead or empty one has none: %d lit, %d not (%s); %d lights in the scene"
		% [working, named - working, "; ".join(by_floor), lights.get_child_count()], "; ".join(miswired))
	check(glowing.is_empty(),
		"a fitting goes dark when its light loses power and glows again with it; a dead tube or an empty batten never glows",
		"; ".join(glowing))
	check(miscoloured.is_empty(), "the 1st floor's dome lamps give a warm light, the tubes of the other floors a cold one",
		"; ".join(miscoloured))
	check(hanging.size() >= 3 and low_hanging.is_empty(),
		"battens that have come down at one end hang from the ceiling, their loose end above head height (%s)" % ", ".join(hanging),
		"; ".join(low_hanging))
	# The ground floor is the one seen lit: no two of its corridor lamps alike.
	var ground: Dictionary = FLOOR_LIGHTS[0].lamps
	var kinds := {}
	for lamp: String in ground:
		if lamp.begins_with("Corridor"):
			kinds[ground[lamp]] = true
	check(kinds.size() == 4, "the ground floor's corridor lamps are all different (%s)" % ", ".join(kinds.keys()))


## Common-area clutter (Building/Clutter, Frames, Pipes): what the generator's
## rules promise (tools/greybox/gen_building.py). Corridors run z -1.6..0 with
## flat doors at x 7, 13, 19 and 25 (1 m wide) in both walls; landings x 0..3.
const CORRIDOR_Z := Vector2(-1.6, 0.0)
## The corridors' linings (gen_building.py LINING_X0, DOOR_ALCOVE): from the
## stair head's end, never within this of a doorway.
const LINING_X0 := 4.4
const LINING_ALCOVE := 0.5
const DOOR_XS: Array[float] = [7.0, 13.0, 19.0, 25.0]
const REACHABLE_STOREYS: Array[int] = [0, 1, 2, 3]   # the grill gate closes the 4th floor
## The lobby's props-kit pieces (gen_building.py LOBBY_PIECES).
const LOBBY_PIECES: Array[String] = ["Mailbox_Bank", "Shoe_Cabinet", "Umbrella_Stand"]


func _test_clutter() -> void:
	var clutter := _level.get_node("Building/Clutter").get_children()
	var boxes := {}
	var not_kit: PackedStringArray = []
	for piece: Node in clutter:
		boxes[piece] = _visual_aabb(piece)
		# The lobby of a Japanese block is hand-built in the props kit (M5).
		var lobby_piece := piece.scene_file_path.get_file().get_basename() in LOBBY_PIECES \
			and piece.scene_file_path.begins_with("res://assets/models/props/")
		if not piece.scene_file_path.begins_with("res://assets/models/clutter/") and not lobby_piece:
			not_kit.append(piece.name)
	check(not_kit.is_empty() and clutter.size() >= 40,
		"corridors, landings, lobby and basement are dressed with clutter kit pieces (%d)" % clutter.size(), ", ".join(not_kit))

	# Standing on the floor or on the piece underneath; inside nothing.
	var floating: PackedStringArray = []
	var embedded: PackedStringArray = []
	var probe := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = 1
	# The dead guard sits in the desk's chair by design (owner, 3 Dec 2026):
	# _test_scene6_beat checks his collider against the desk's own shapes.
	var guard_rids := _body_rids(_level.get_node("Building/GuardBody/DeadGuard"))
	for piece: Node3D in clutter:
		var box: AABB = boxes[piece]
		var own := _body_rids(piece)
		own.append(_player.get_rid())
		own.append_array(guard_rids)
		var foot := Vector3(box.get_center().x, box.position.y + 0.05, box.get_center().z)
		var ray := PhysicsRayQueryParameters3D.create(foot, foot + Vector3.DOWN)
		ray.exclude = own
		var ground := _space.intersect_ray(ray)
		if ground.is_empty() or absf(ground.position.y - box.position.y) > 0.003:
			floating.append("%s: bottom %.3f, support %s" % [piece.name, box.position.y,
				"none" if ground.is_empty() else "%.3f" % ground.position.y])
		probe.size = box.size - Vector3.ONE * 0.01
		query.transform = Transform3D(Basis.IDENTITY, box.get_center())
		query.exclude = own
		for hit: Dictionary in _space.intersect_shape(query, 2):
			embedded.append("%s in %s" % [piece.name, _level.get_path_to(hit.collider)])
	check(floating.is_empty(), "every piece of clutter stands on the floor or on the piece under it", "; ".join(floating))
	check(embedded.is_empty(), "no clutter is pushed into a wall, a door or another piece", "; ".join(embedded.slice(0, 4)))

	_test_floor_routes()

	# Corridor rules, per floor: never narrower than 1 m up to the last doors
	# (what stands beyond them is at a dead end), nothing against a wall in
	# front of a door, and on the 3rd floor nothing outside 307 or at the
	# corridor end (Scenes 2-3 keep their stage).
	var frames := _level.get_node("Building/Frames").get_children()
	var linings := _level.get_node("Building/Geometry/Building").find_children("CorridorLining*", "CSGBox3D", true, false)
	var in_alcove: PackedStringArray = []
	var loose: PackedStringArray = []
	var narrow: PackedStringArray = []
	var in_front: PackedStringArray = []
	var on_stage: PackedStringArray = []
	for storey in REACHABLE_STOREYS:
		var floor_y := storey * 3.0
		var here: Array[AABB] = []
		for piece: Node3D in clutter + frames:
			var box: AABB = boxes[piece] if boxes.has(piece) else _visual_aabb(piece)
			var c := box.get_center()
			if c.y < floor_y or c.y > floor_y + 2.8 or c.x < 3.0 or c.z < CORRIDOR_Z.x or c.z > CORRIDOR_Z.y:
				continue
			if storey == 3 and (box.end.x > 24.5 or (box.end.x > 20.5 and c.z > -0.8)):
				on_stage.append(piece.name)
			if not boxes.has(piece):
				continue   # a picture on the wall takes no floor
			here.append(box)
			var at_wall := box.end.z > CORRIDOR_Z.y - 0.05 or box.position.z < CORRIDOR_Z.x + 0.05
			for door_x in DOOR_XS:
				if at_wall and box.end.x > door_x - 0.1 and box.position.x < door_x + 1.1:
					in_front.append("%s (door at x %.0f)" % [piece.name, door_x])
		# The walls' linings (gen_building.py "Narrower corridors") stand in
		# the corridor like the clutter does.
		var lined_here: Array[AABB] = []
		for lining: CSGBox3D in linings:
			var at := lining.global_position
			if at.y > floor_y and at.y < floor_y + 2.8:
				var lbox := AABB(at - lining.size / 2.0, lining.size)
				here.append(lbox)
				lined_here.append(lbox)
				for door_x in DOOR_XS:
					if lbox.end.x > door_x - LINING_ALCOVE + 0.01 and lbox.position.x < door_x + 1.0 + LINING_ALCOVE - 0.01:
						in_alcove.append("%s (door at x %.0f)" % [lining.name, door_x])
		var x := 3.2
		var narrowest := INF
		var samples := 0
		var tight := 0
		while x <= 25.8:
			var south := 0.0
			var north := 0.0
			for box in here:
				if x >= box.position.x and x <= box.end.x:
					if box.get_center().z > -0.8:
						south = maxf(south, CORRIDOR_Z.y - box.position.z)
					else:
						north = maxf(north, box.end.z - CORRIDOR_Z.x)
			var clear := 1.6 - south - north
			narrowest = minf(narrowest, clear)
			if x >= LINING_X0 and x <= 24.5 and (storey != 3 or x <= 20.5):
				samples += 1
				tight += 1 if clear <= 1.25 else 0
			if clear < 0.899:
				narrow.append("floor %d at x %.2f: %.2f m" % [storey, x, clear])
				break
			x += 0.05
		if float(tight) / maxi(samples, 1) < 0.4 or narrowest > 1.0:
			loose.append("floor %d: %.0f%% of it 1.25 m or less, narrowest %.2f m" % [storey, 100.0 * tight / maxi(samples, 1), narrowest])
	check(narrow.is_empty(), "no corridor is narrower than 0.9 m anywhere (its linings and clutter together)", "; ".join(narrow))
	check(loose.is_empty(), "every reachable corridor is lined narrow along at least 40% of it, with a pinch point under 1 m (owner, 11 Dec 2026)",
		"; ".join(loose))
	check(in_alcove.is_empty() and not linings.is_empty(), "no lining stands in a door's alcove (%d linings)" % linings.size(),
		", ".join(in_alcove))
	check(in_front.is_empty(), "no clutter stands in front of a flat door", ", ".join(in_front))
	check(on_stage.is_empty(), "3rd floor: nothing outside 307 or at the corridor end", ", ".join(on_stage))

	# Framed photographs: each hangs flat on a wall at eye level and shows its print.
	var bad_frames: PackedStringArray = []
	for frame: Node3D in frames:
		var photo := frame as FramedPhoto
		var facing := frame.global_basis.z
		var own := _body_rids(frame)
		own.append(_player.get_rid())
		var ray := PhysicsRayQueryParameters3D.create(frame.global_position + facing * 0.1, frame.global_position - facing * 0.3)
		ray.exclude = own
		var wall := _space.intersect_ray(ray)
		var gap: float = INF if wall.is_empty() else (wall.position as Vector3).distance_to(frame.global_position)
		var height := fposmod(frame.global_position.y, 3.0)
		var shown := false
		for mesh: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_surface_override_material(surface) as BaseMaterial3D
				if photo and photo.picture and material and material.albedo_texture == photo.picture:
					shown = true
		if not shown or gap > 0.005 or height < 1.4 or height > 1.8:
			bad_frames.append("%s: print shown %s, %.3f m off the wall, centre %.2f m up" % [frame.name, shown, gap, height])
	check(frames.size() >= 4 and bad_frames.is_empty(),
		"framed photographs hang flat on the walls at eye level, each showing its print (%d)" % frames.size(), "; ".join(bad_frames))

	# Exposed plumbing: on every corridor floor, along the top of the north
	# wall, out of reach, so deliberately without collision.
	var pipe_runs := _level.get_node("Building/Pipes").get_children()
	var bad_pipes: PackedStringArray = []
	for run: Node3D in pipe_runs:
		var floor_y := String(run.name).to_int() * 3.0
		for mesh: MeshInstance3D in run.get_children():
			var box := mesh.global_transform * mesh.get_aabb()
			if not mesh.is_in_group(&"visual_only") or box.position.y < floor_y + 2.5 or box.end.y > floor_y + 2.82 \
					or box.position.z < CORRIDOR_Z.x - 0.001 or box.end.z > CORRIDOR_Z.x + 0.15:
				bad_pipes.append("%s/%s" % [run.name, mesh.name])
	check(pipe_runs.size() == 5 and bad_pipes.is_empty(),
		"every corridor has its plumbing along the top of the north wall, above 2.5 m (visual only)", ", ".join(bad_pipes.slice(0, 4)))


## Independent plans. Probe each axis of both branches, not the old straight
## line that now runs into walls on all but the lobby floor.
func _test_floor_routes() -> void:
	var plans := [
		[0, []],
		[0, [[17.7,-0.8],[17.7,-4.0],[23.6,-4.0],[23.6,-0.8]]],
		[1, [[9.1,-0.8],[9.1,-2.47],[11.15,-2.47],[11.15,-0.8]]],
		[1, [[9.1,-0.8],[9.1,-4.87],[11.38,-4.87],[11.14,-0.8]]],
		[2, [[9.75,-0.8],[9.75,-5.04],[12.66,-5.04],[12.66,-2.85],[15.1,-2.85],[15.1,-0.8]]],
		[3, [[3.95,-0.8],[3.95,2.7],[6.3,2.7],[6.3,-0.8]]],
		[3, [[3.95,-0.8],[3.95,2.7],[2.04,2.7],[2.04,4.56],[7.99,4.56],[7.99,2.7],[6.3,2.7],[6.3,-0.8]]],
	]
	for plan: Array in plans:
		var y := float(plan[0]) * 3.0
		var points := [Vector3(0.6, y, -0.8)]
		for p: Array in plan[1]:
			points.append(Vector3(p[0], y, p[1]))
		points.append(Vector3(25.5, y, -0.8))
		var blocked := _blocked_along(points)
		for i in points.size() - 1:
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			var steps := ceili(a.distance_to(b) / 0.25)
			for k in steps:
				var mid := a.lerp(b, float(k) / steps) + Vector3.UP * 1.2
				var portal: bool = (plan[0] < 3 and mid.z <= -1.558 and mid.z >= -1.842) or (plan[0] == 3 and mid.z >= -0.04 and mid.z <= 0.242)
				var expected := 2.29 if portal else 2.8
				var height := _hit_shell(mid, Vector3.UP).y - y
				if absf(_hit_shell(mid, Vector3.DOWN).y - y) > 0.005 or absf(height - expected) > 0.005:
					blocked.append("floor or ceiling missing at %s (height %.3f)" % [mid, height])
		check(blocked.is_empty(), "%dF: all %d legs have a floor, a ceiling and capsule clearance" % [plan[0] + 1, points.size() - 1],
			"; ".join(blocked.slice(0, 4)))
	for n in [1, 2, 3]:
		var x := _hit(Vector3(3.4, n * 3 + 1.3, -0.8), Vector3.RIGHT).x
		check(absf(x - [0.0, 9.96, 10.86, 5.24][n]) < 0.05,
			"%dF: the straight route ends at its own real return (x %.2f)" % [n + 1, x])


func _body_rids(root: Node) -> Array[RID]:
	var rids: Array[RID] = []
	for body: PhysicsBody3D in root.find_children("*", "PhysicsBody3D", true, false):
		rids.append(body.get_rid())
	return rids


func _visual_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
		var b := m.global_transform * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _round(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


func _test_story_chain() -> void:
	# "Check the caretaker's log in the lobby" is set on arrival in the street (street/prologue tests).
	await seconds(1.2)
	var button := _level.get_node("Building/Props/LiftCallButton") as LiftCallButton
	var lobby_light := _level.get_node("Building/Lights/LobbyLight") as PoweredLight
	check(lobby_light.is_powered, "lobby light is on before the power cut")
	# Matsubara Heights S2: the lift is out of service. Called, nothing moves
	# and the power stays on (it dies after 407, S8).
	var car := button.lift_car
	var car_y := car.position.y
	var motor := button.get_node("LiftMotor") as AudioStreamPlayer3D
	button.get_node("Interactable").interact(_player)
	await seconds(button.power_cut_delay + 0.5)
	check(button.out_of_service and not motor.playing and is_equal_approx(car.position.y, car_y)
		and not GameState.has_flag(StoryFlags.POWER_OUT) and lobby_light.is_powered,
		"calling the lift: out of service; nothing moves and the power stays on")

	# The physical chain (the Japanese conversion's S3-S8): each door on the
	# way to 307 is shut until the beat that sends him to it; tried, it only
	# rattles. Its flag set, it unlocks and stands ajar.
	var chain := _chain_doors()
	var early: PackedStringArray = []
	for number: String in chain:
		var waiting: Door = chain[number]
		for tap in 12:
			waiting.interactable.interact(_player)
			await frames(2)
		await frames(20)   # the last rattle springs back
		if not waiting.locked or waiting.is_open or absf(waiting.hinge.rotation.y) > 0.002 \
				or waiting.interactable.prompt != waiting.locked_prompt:
			early.append("%s (%s, %.1f degrees, '%s')" % [number, "locked" if waiting.locked else "unlocked",
				absf(rad_to_deg(waiting.hinge.rotation.y)), waiting.interactable.prompt])
	check(early.is_empty() and chain.size() == CHAIN_DOORS.size(),
		"before their beats, %s are shut: tried a dozen times they only rattle and say 'Locked'" % ", ".join(chain.keys()),
		"; ".join(early))
	for number: String in CHAIN_DOORS:
		GameState.set_flag(CHAIN_DOORS[number])
	await seconds(Door.RELEASE_DURATION + 0.2)
	var stuck: PackedStringArray = []
	for number: String in chain:
		var freed: Door = chain[number]
		var ajar_by := absf(rad_to_deg(freed.hinge.rotation.y))
		if freed.locked or not freed.is_ajar or not freed.push_open_on_contact or ajar_by < 8.0 or ajar_by > 20.0 \
				or freed.interactable.prompt != freed.push_prompt:
			stuck.append("%s (%s, %.1f degrees, '%s')" % [number, "locked" if freed.locked else "unlocked", ajar_by, freed.interactable.prompt])
	check(stuck.is_empty(), "with their flags, %s are unlocked and stand ajar, to be pushed open" % ", ".join(chain.keys()),
		"; ".join(stuck))
	# The power dies after 307 (S8): the basement opens (and the walks below
	# run in the dark, as they always have).
	GameState.set_flag(StoryFlags.POWER_OUT)
	await seconds(Door.RELEASE_DURATION + 0.2)
	var basement := _level.get_node("Building/Doors/Door_Basement") as Door
	check(not basement.locked and not lobby_light.is_powered, "the power cut opens the basement door")


## The doors on the chain (CHAIN_DOORS), by flat number.
func _chain_doors() -> Dictionary:
	var out := {}
	for number: String in CHAIN_DOORS:
		out[number] = _level.get_node("Building/Doors/Door_%s" % number) as Door
	return out


## Walks up every flight from the basement to the 3rd floor, and the flooded
## generator room's steps (along X: up out of the water to the door, up onto
## the plinth), and checks the feet against the visible steps on every
## physics frame.
func _test_every_flight() -> void:
	for gate: StairGate in _level.get_node("Building/StairGates").get_children():
		gate.open(true)
	await frames(3)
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
	var base: float = f.base_y
	# Along Z (the stairwell), or along X (the generator room's steps): `along`
	# reads the coordinate the flight climbs on; start_z and end_z are on it.
	var on_x := String(f.get("axis", "z")) == "x"
	var start_z: float = f.start_x if on_x else f.start_z
	var lane_center := (float(f.lane_z0) + float(f.lane_z1)) / 2.0 if on_x else (float(f.lane_x0) + float(f.lane_x1)) / 2.0
	var end_z := start_z + dir * (risers - 1) * run
	var along := func() -> float: return _player.global_position.x if on_x else _player.global_position.z
	if on_x:
		await _teleport(Vector3(start_z - dir * 0.9, base + 0.02, lane_center), -PI / 2.0 if dir > 0 else PI / 2.0)
	else:
		await _teleport(Vector3(lane_center, base + 0.02, start_z - dir * 0.9), 0.0 if dir < 0 else PI)

	var lowest := INF
	var highest := -INF
	var on_floor := 0
	var samples := 0
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 5000
	while dir * (float(along.call()) - end_z) < 0.5 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var progress := dir * (float(along.call()) - start_z)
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


## The stairs are shut until a storey's own work is done (owner, 23 Dec 2026: "the
## user can straight away run to the 4th floor and find 407 locked"): a folding
## gate at the foot of the flight up from 2F and from 3F, and no way round it.
const STAIR_GATES := {  # its storey, what opens it, the notice on it
	"Gate_2F": [1, &"water_from_above", "sign.stairs_closed"],
	"Gate_3F": [2, &"riser_knocks_heard", "sign.no_entry"],
}

func _test_stair_gates() -> void:
	var gates := _level.get_node("Building/StairGates")
	check(gates.get_child_count() == STAIR_GATES.size(), "two flights are shut by a gate, 2F to 3F and 3F to 4F")
	for label: String in STAIR_GATES:
		var gate := gates.get_node(label) as StairGate
		var y: float = STAIR_GATES[label][0] * 3.0
		check(not gate.is_open and gate.open_flag == STAIR_GATES[label][1] and absf(gate.global_position.y - y) < 0.001,
			"%s stands padlocked on its floor until %s" % [label, gate.open_flag])
		# Its posts: against the lift's wall, and against the end of the wall between the flights.
		var gaps: Array[float] = []
		for ray: Array in [[Vector3(0.05, 1.9, 0.0), Vector3.LEFT, "PostWest"], [Vector3(1.422, 1.9, 0.1), Vector3.FORWARD, "PostEast"]]:
			var from: Vector3 = gate.global_position + ray[0]
			var post := gate.get_node(String(ray[2])) as Node3D
			var skip: Array[RID] = []
			for body: CollisionObject3D in gate.find_children("*", "CollisionObject3D", true, false):
				skip.append(body.get_rid())
			var query := PhysicsRayQueryParameters3D.create(from, from + (ray[1] as Vector3) * 0.3, 1, skip)
			var hit := _space.intersect_ray(query)
			var depth := 0.022 if ray[2] == "PostWest" else 0.0287
			gaps.append(9.0 if hit.is_empty() else ((post.global_position - (hit.position as Vector3)).dot(-(ray[1] as Vector3)) - depth))
		check(gaps.all(func(gap: float) -> bool: return gap > -0.0005 and gap < 0.006), "%s's posts stand against the walls" % label, "gaps %s" % [gaps])
		var text := ""
		for sign_text: Label3D in gate.find_children("*", "Label3D", true, false):
			text += sign_text.text.replace("\n", "")
		check(text == TextTable.ja(STAIR_GATES[label][2]).replace(" ", ""), "its notice is on it: %s" % text)
		await _teleport(Vector3(0.7, y + 0.02, -0.6), 0.0)
		await frames(3)
		check(_player.interactor.current == gate.use, "facing the flight up, the gate is what he can try")
		for x: float in [0.35, 0.7, 1.15, 1.5]:                  # and squeezing by at either post
			await _teleport(Vector3(x, y + 0.02, -0.7), 0.0)
			Input.action_press(&"move_forward")
			await seconds(1.6)
			Input.action_release(&"move_forward")
			check(_player.global_position.z > -1.57 and _player.global_position.y < y + 0.1,
				"walked at from x %.2f, it holds (z %.2f)" % [x, _player.global_position.z])
		gate.open(true)
		await frames(3)
		var in_the_way: PackedStringArray = []
		for x: float in [0.6, 0.7, 0.9, 1.1]:                    # (the stairs' own ramp is in every sweep up them)
			for hit in _blocked_along([Vector3(x, y, -0.8), Vector3(x, y, -1.55), Vector3(x, y + 0.42, -2.3)]):
				if hit.contains("StairGates"):
					in_the_way.append(hit)
		check(in_the_way.is_empty(), "open, its folded bars are clear of the way up", ", ".join(in_the_way.slice(0, 4)))


func _test_upper_gate_blocks() -> void:
	await _teleport(Vector3(0.7, 9.02, -0.6), 0.0)  # 3rd-floor landing, facing the flight up
	Input.action_press(&"move_forward")
	await seconds(2.0)
	Input.action_release(&"move_forward")
	check(_player.global_position.z > -1.35 and _player.global_position.y < 9.2,
		"the junk thrown down the flight stops the climb above the 3rd floor (z %.2f)" % _player.global_position.z)


## Each corridor above the ground floor has its own wall finish (owner,
## 2 Dec 2026: repainted after the four reference pictures); the ground floor
## keeps the building's standard one. A finish may only change the inside of
## its walls: what drives the outside must be the same on all of them.
func _test_floor_finishes() -> void:
	var landing := _level.get_node("Building/Geometry/Building/Ground")
	var tile := (landing.get_node("GroundSlabCorridor") as CSGBox3D).material
	for piece in ["LandingSlab", "LaneBExt", "GroundSlabLobby", "GroundSlabWest"]:
		check(tile != null and (landing.get_node(piece) as CSGBox3D).material == tile,
			"1F tile continues across the lift approach at " + piece)
	var standard := load("res://assets/materials/kit/building_wall.tres") as ShaderMaterial
	var colours: Array[Color] = []
	var problems: PackedStringArray = []
	for storey in 5:
		var expected := "building_wall" if storey == 0 else "corridor_wall_%d" % storey
		var combiner := _level.get_node("Building/Geometry/Building/%s" % ("Ground" if storey == 0 else "Floor%d" % storey))
		var walls := 0
		var finish: ShaderMaterial
		for child: Node in combiner.get_children():
			var box := child as CSGBox3D
			var piece := String(child.name)
			if box == null or not (piece.begins_with("CorridorSouthWall") or piece.begins_with("CorridorNorthWall")
					or piece.begins_with("CorridorEndWall")):
				continue
			walls += 1
			var found := box.material.resource_path.get_file().get_basename() if box.material else "nothing"
			if found != expected:
				problems.append("%s/%s has %s" % [combiner.name, piece, found])
			else:
				finish = box.material as ShaderMaterial
		if walls < 3 or finish == null:
			problems.append("%s: %d corridor wall pieces, none with %s" % [combiner.name, walls, expected])
			continue
		colours.append(_interior_colour(finish))
		for parameter: StringName in [&"paint_color", &"envelope_min", &"envelope_max", &"grime_strength",
				&"peel_amount", &"streak_strength", &"moss_strength", &"plaster_albedo"]:
			if finish.get_shader_parameter(parameter) != standard.get_shader_parameter(parameter):
				problems.append("%s changes the outside (%s)" % [expected, parameter])
	check(problems.is_empty(), "every corridor's walls carry their floor's finish, and no finish changes the outside",
		"; ".join(problems))
	var alike: PackedStringArray = []
	for a in colours.size():
		for b in range(a + 1, colours.size()):
			var apart := Vector3(colours[a].r - colours[b].r, colours[a].g - colours[b].g, colours[a].b - colours[b].b)
			if apart.length() < 0.1:
				alike.append("floors %d and %d" % [a, b])
	check(colours.size() == 5 and alike.is_empty(), "the five corridors are painted five different colours",
		", ".join(alike))


## A finish's wall colour, or the shader's default where the material leaves
## it alone (read from the shader's source: a headless run has no renderer to ask).
func _interior_colour(finish: ShaderMaterial) -> Color:
	var colour: Variant = finish.get_shader_parameter(&"interior_color")
	if colour != null:
		return colour
	var found := RegEx.create_from_string("interior_color[^=;]*=\\s*vec4\\(([^)]*)\\)").search(finish.shader.code)
	var parts := found.get_string(1).split(",")
	return Color(parts[0].strip_edges().to_float(), parts[1].strip_edges().to_float(), parts[2].strip_edges().to_float())


## The basement hall is a closed box. (The audit of 2 Dec 2026 found its
## north-west corner open to the sky: a slot at x 3.0, z -6.0..-5.53.) Rays
## fanned out from two points in the hall, at three heights, must all end
## inside the basement's own footprint.
func _test_basement_is_closed() -> void:
	var leaks: PackedStringArray = []
	var rays := 0
	for origin: Vector2 in [Vector2(12.0, -4.0), Vector2(6.0, -5.77)]:
		for height: float in [-2.8, -1.5, -0.3]:
			var from := Vector3(origin.x, height, origin.y)
			for step in 720:
				var direction := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(step * 0.5))
				var end := _hit(from, direction)
				rays += 1
				if end.x < -2.01 or end.x > 21.21 or end.z < -6.21 or end.z > 2.21:
					if leaks.size() < 4:
						leaks.append("from %s towards %s" % [_round(from), _round(direction)])
	check(leaks.is_empty(), "the basement hall is closed all round: no ray gets out (%d rays)" % rays, "; ".join(leaks))


## Flats the player may walk into besides 307 (owner, 2 Dec 2026). They are
## built by the flat module in gen_building.py (OPTIONAL_FLATS). Per flat:
##   floor, x     its floor level and the x of its party walls' inside faces
##   wall, ground its wall and floor finish (kit materials)
##   rooms        every room as x, z, width, depth of its inside faces
##   gaps         clear distances that must hold: label, from, two opposite
##                directions, metres
##   walk         a walk through every room and out again, starting in the
##                corridor outside its door
##   door         how its door is found: "ajar" from the start, or "chain":
##                shut and locked, without a padlock, until the beat that
##                leads to it (CHAIN_DOORS, Door.unlock_flag), ajar from then on
## and what it is dressed with (under Building/Flats/Flat<number>):
##   furniture    Furniture/<node> -> kit model, for everything that stands
##   hung         Walls/<node> -> kit model, for kit pieces on a wall
##   pictures     Walls/<node> -> print, for framed photographs
##   inverted     the pictures that hang upside down (everything else on the
##                walls hangs the right way up)
##   fans, tubes  Ceiling/<node>; a tube light names the room it hangs in
##   find         the thing to look at: its node, its item, where the player
##                stands to pick it up, and what to call it where the node's
##                name does not say
##   built        Built/<node>: the masonry and the pipework built into one of
##                its rooms (solid, like its walls)
##   shelved      Furniture/<node> -> the rack it is kept on, for things that
##                stand on a shelf (inside the rack's bounds by design)
##   on_seat      <node> (a thing to look at) -> the seat it lies on, between
##                that seat's arms (inside its bounds by design)
##   ring         seats set in a circle round the thing to look at: the piece
##                in the middle, the seats, the circle's radius, and the way
##                in (the one place left empty is the one towards it)
##   blocked      Furniture/<node> -> the street window it was dragged in front
##                of (the x of the window's two jambs)
const FLAT_DEPTH := Vector2(0.2, 8.2)   # corridor wall to street facade, inside faces
const WINDOW_SILL := 0.9                # street windows: sill and head above the floor
const WINDOW_HEAD := 2.1
const COOKING_PLATFORM: Array[String] = ["PlatformSlab", "PlatformPier", "PlatformPier2", "PlatformPier3"]
## A plywood screen (gen_building.py plywood_screen(); owner, 11 Dec 2026:
## partitions in the flats): its panel, cap and post, in the flat's Built body.
const SCREEN: Array[String] = ["Screen", "ScreenCap", "ScreenPost"]
## The physical chain of the Japanese conversion (approved 13 Dec 2026): the
## flag that opens each door on the way to 307 (gen_building.py CHAIN_DOORS).
const CHAIN_DOORS := {"103": &"corridor_2_clear", "203": &"corridor_3_clear", "303": &"riser_knocks_heard",
	"305": &"footprints_followed", "307": &"corridor_4_clear"}
const OPTIONAL_FLATS := {
	"103": {
		"floor": 3.0, "x": Vector2(9.2, 15.0), "wall": "flat103_wall", "ground": "flat103_floor", "door": "chain",
		"rooms": {"front room": Rect2(11.8, 0.2, 3.2, 8.0), "kitchen": Rect2(9.2, 0.2, 2.4, 3.8),
			"bedroom": Rect2(9.2, 4.2, 2.4, 4.0)},
		"gaps": [
			["front room is 3.2 m wide", Vector3(13.4, 4.4, 7.0), Vector3.LEFT, Vector3.RIGHT, 3.2],
			["front room runs 8 m from the corridor wall to the street wall", Vector3(14.6, 4.4, 4.0), Vector3.FORWARD, Vector3.BACK, 8.0],
			["kitchen is 2.4 m wide", Vector3(10.4, 4.4, 1.2), Vector3.LEFT, Vector3.RIGHT, 2.4],
			["kitchen is 3.8 m deep", Vector3(10.4, 4.4, 2.0), Vector3.FORWARD, Vector3.BACK, 3.8],
			["bedroom is 2.4 m wide", Vector3(10.4, 4.4, 4.8), Vector3.LEFT, Vector3.RIGHT, 2.4],
			["bedroom is 4 m deep", Vector3(9.5, 4.4, 6.0), Vector3.FORWARD, Vector3.BACK, 4.0],
			["kitchen doorway is 1 m wide", Vector3(11.7, 4.0, 2.7), Vector3.FORWARD, Vector3.BACK, 1.0],
			["kitchen doorway is 2.1 m high", Vector3(11.7, 4.0, 2.7), Vector3.UP, Vector3.DOWN, 2.1],
			["bedroom doorway is 1 m wide", Vector3(11.7, 4.0, 5.9), Vector3.FORWARD, Vector3.BACK, 1.0],
			["bedroom doorway is 2.1 m high", Vector3(11.7, 4.0, 5.9), Vector3.UP, Vector3.DOWN, 2.1],
		],
		"walk": [
			["from the corridor", Vector3(13.5, 3.0, -0.8)],
			["through its door, which stands ajar and swings open when walked into", Vector3(13.5, 3.0, 1.6)],
			["to the kitchen doorway", Vector3(13.1, 3.0, 2.7)],
			["into the kitchen", Vector3(10.4, 3.0, 2.7)],
			["along the cooking platform to the far end of the kitchen", Vector3(10.6, 3.0, 1.2)],
			["back to the kitchen doorway", Vector3(10.4, 3.0, 2.7)],
			["out of the kitchen into the front room", Vector3(13.1, 3.0, 2.7)],
			["between the bookshelf and the sofa to the bedroom doorway", Vector3(13.1, 3.0, 5.9)],
			["into the bedroom", Vector3(10.6, 3.0, 5.9)],
			["to the nightstand under the bedroom window", Vector3(10.8, 3.0, 7.1)],
			["back to the bedroom doorway", Vector3(10.6, 3.0, 5.9)],
			["out of the bedroom into the front room", Vector3(13.1, 3.0, 5.9)],
			["past the screen's post to the street window, beside the rocking chair", Vector3(13.1, 3.0, 7.3)],
			["back round the screen", Vector3(13.1, 3.0, 5.9)],
			["back to the door", Vector3(13.5, 3.0, 1.4)],
			["out into the corridor", Vector3(13.5, 3.0, -0.8)],
		],
		"furniture": {
			"Stove": "props/Stove_Gas_2Burner", "StovePot": "household/Pot_Brass_Lidded", "OpenPot": "household/Pot_Brass_Open",
			"Bottle": "household/Bottle_Gallon", "Kettle": "household/Kettle_Old", "CuttingBoard": "household/Board_Cutting",
			"Pan": "household/Pan_Brass", "Cylinder": "clutter/LPG_Cylinder", "Can": "clutter/Water_Can",
			"Crate": "clutter/Crate_Plastic", "FloorPot": "clutter/Pot_Clay", "Rack": "clutter/Shoe_Rack",
			"Stool": "clutter/Stool_Painted", "WaterPot": "clutter/Pot_Clay", "Broom": "clutter/Broom",
			"KitchenCarton": "clutter/Carton", "ShoeRack": "clutter/Shoe_Rack", "Bench": "interior/Bench_Painted",
			"Bookshelf": "household/Bookshelf_Worn", "Sofa": "household/Sofa_Painted", "RockingChair": "household/Chair_Rocking",
			"Carton1": "clutter/Carton", "Carton2": "clutter/Carton", "Carton3": "clutter/Carton",
			"Daybed": "household/Daybed_Cane", "Nightstand": "interior/Nightstand_Painted", "AlarmClock": "household/Clock_Alarm",
			"Suitcase": "household/Suitcase_Plain", "BedroomCarton": "clutter/Carton",
			"Basket": "household/Basket_Wicker",
			# What is kept in the closet (the M2 scares detailed, 18 Dec 2026).
			"ClosetFuton": "props/Futon_Folded_Indigo", "ClosetQuilt": "props/Futon_Folded_Floral",
			"ClosetPillow": "props/Pillow_Soba", "ClosetPillow2": "props/Pillow_Soba", "ClosetCase": "props/Storage_Case",
		},
		# M2 (S3): the closet (押入れ) where something bangs, and the fusuma in
		# the bedroom's doorway that slides shut behind him.
		"closet": {"room": "bedroom", "node": "Closet", "opening": Vector2(4.2, 5.9), "face_x": 10.036,
			"pieces": ["ClosetSide", "ClosetSoffit", "ClosetLiningBack", "ClosetLiningEnd", "ClosetShelf", "ClosetShelfEdge"]},
		"sliding": {"BedroomDoor": {"look": SlidingPanel.Look.FUSUMA, "open": true, "doorway": Vector3(11.7, 3.0, 5.9)}},
		"hung": {"Clock": "interior/Clock_Wall"},
		"pictures": {"PortraitGroup": "group", "PortraitSitter": "sitter"},
		"fans": ["FrontRoomFan", "BedroomFan"],
		"tubes": {"KitchenTube": "kitchen", "FrontRoomTube": "front room", "BedroomTube": "bedroom"},
		"find": {"node": "Photo", "item": &"photo_flat_103", "stand": Vector3(10.8, 3.0, 7.1)},
		# [103's circular, the Puja story's generator clue: retired 5 Dec 2026.]
		"clues": {},
		"built": {"room": "kitchen", "masonry": COOKING_PLATFORM, "pipes": ["PipeRiser", "PipeCoupling"]},
		"screen": {"room": "front room", "hides": "RockingChair", "from": Vector3(13.5, 4.6, 0.8)},
	},
	"203": {
		"floor": 6.0, "x": Vector2(9.2, 15.0), "wall": "flat203_wall", "ground": "flat203_floor", "door": "chain",
		"rooms": {"front room": Rect2(11.8, 0.2, 3.2, 8.0), "kitchen": Rect2(9.2, 0.2, 2.4, 3.8),
			"bedroom": Rect2(9.2, 4.2, 2.4, 4.0)},
		"gaps": [
			["front room is 3.2 m wide", Vector3(13.4, 7.4, 7.0), Vector3.LEFT, Vector3.RIGHT, 3.2],
			["front room runs 8 m from the corridor wall to the street wall", Vector3(14.6, 7.4, 4.0), Vector3.FORWARD, Vector3.BACK, 8.0],
			["kitchen is 2.4 m wide", Vector3(10.4, 7.4, 1.2), Vector3.LEFT, Vector3.RIGHT, 2.4],
			["kitchen is 3.8 m deep by the cupboard", Vector3(9.95, 7.4, 2.0), Vector3.FORWARD, Vector3.BACK, 3.8],
			["through-door to the bedroom is 1 m wide", Vector3(10.9, 7.4, 4.1), Vector3.LEFT, Vector3.RIGHT, 1.0],
			["the repair flat has a continuous 8 m sightline", Vector3(11.25, 7.4, 2.0), Vector3.FORWARD, Vector3.BACK, 8.0],
			["bedroom is 2.4 m wide", Vector3(10.4, 7.4, 4.8), Vector3.LEFT, Vector3.RIGHT, 2.4],
			["bedroom is 4 m deep", Vector3(9.5, 7.4, 6.0), Vector3.FORWARD, Vector3.BACK, 4.0],
			["kitchen doorway is 1 m wide", Vector3(11.7, 7.0, 2.7), Vector3.FORWARD, Vector3.BACK, 1.0],
			["kitchen doorway is 2.1 m high", Vector3(11.7, 7.0, 2.7), Vector3.UP, Vector3.DOWN, 2.1],
			["bedroom doorway is 1 m wide", Vector3(11.7, 7.0, 5.9), Vector3.FORWARD, Vector3.BACK, 1.0],
			["bedroom doorway is 2.1 m high", Vector3(11.7, 7.0, 5.9), Vector3.UP, Vector3.DOWN, 2.1],
		],
		"walk": [
			["from the corridor", Vector3(13.5, 6.0, -0.8)],
			["through its door, which stands ajar and swings open when walked into", Vector3(13.5, 6.0, 1.6)],
			["to the kitchen doorway", Vector3(13.1, 6.0, 2.7)],
			["into the kitchen", Vector3(10.45, 6.0, 2.7)],
			["along the cooking platform to the opened pipe, where the tools were left", Vector3(10.5, 6.0, 1.15)],
			["back to the kitchen doorway", Vector3(10.45, 6.0, 2.7)],
			["out of the kitchen into the front room", Vector3(13.1, 6.0, 2.7)],
			["between the table and the vessels under the drips to the bedroom doorway", Vector3(13.1, 6.0, 5.9)],
			["into the bedroom", Vector3(10.9, 6.0, 5.9)],
			["to the cupboard", Vector3(10.7, 6.0, 5.1)],
			["back to the bedroom doorway", Vector3(10.9, 6.0, 5.9)],
			["out of the bedroom into the front room", Vector3(13.1, 6.0, 5.9)],
			["past the screen's post to the street window, between the rubbish bags and the chair", Vector3(13.1, 6.0, 7.3)],
			["back round the screen", Vector3(13.1, 6.0, 5.9)],
			["back to the door", Vector3(13.5, 6.0, 1.4)],
			["out into the corridor", Vector3(13.5, 6.0, -0.8)],
		],
		"furniture": {
			"PipeBucket": "props/Bucket_Plastic_Blue", "Bleach": "household/Bottle_Bleach", "Wrench": "household/Wrench_Pipe",
			"Toolbox": "household/Toolbox_Metal", "Stove": "props/Stove_Gas_2Burner", "Cylinder": "clutter/LPG_Cylinder",
			"Ladder": "clutter/Ladder_Wooden", "CementBag1": "clutter/Cement_Bag", "CementBag2": "clutter/Cement_Bag",
			"Broom": "clutter/Broom", "Dustpan": "household/Dustpan", "Boots": "household/Boots_Rubber",
			"CornerChair": "interior/Chair_Monobloc", "Rack": "household/Shelves_Steel", "RackCrate": "clutter/Crate_Plastic",
			"RackCan": "clutter/Water_Can", "RackPot": "clutter/Pot_Clay", "RackBottle": "household/Bottle_Gallon",
			"RackBasket": "household/Basket_Wicker", "RackKettle": "household/Kettle_Old", "RackCarton": "clutter/Carton",
			"DripBucket": "props/Bucket_Plastic_Red", "DripPot": "household/Pot_Brass_Open", "DripClay": "clutter/Pot_Clay",
			"Table": "interior/Table_Small", "TablePot": "household/Pot_Brass_Lidded", "WindowChair": "interior/Chair_Monobloc",
			"Trashbag1": "clutter/Trashbag", "Trashbag2": "clutter/Trashbag", "Cupboard": "interior/Cabinet_Painted",
			"Daybed": "household/Daybed_Cane", "FloorPot": "clutter/Pot_Clay", "FloorPan": "household/Pan_Brass",
			"Chair": "clutter/Chair_Wooden", "BedroomBag": "clutter/Trashbag",
		},
		"hung": {},
		"pictures": {"PortraitDuo": "duo"},
		"fans": ["FrontRoomFan", "BedroomFan"],
		"tubes": {"KitchenTube": "kitchen", "FrontRoomTube": "front room", "BedroomTube": "bedroom"},
		"find": {"node": "JobSheet", "name": "job sheet", "item": &"job_sheet_flat_203", "stand": Vector3(10.5, 6.0, 1.15)},
		"built": {"room": "kitchen", "masonry": COOKING_PLATFORM,
			"pipes": ["PipeRiser", "PipeBranch", "PipeStub", "PipeTee", "PipeElbow", "PipeCoupling"]},
		"screen": {"room": "front room", "hides": "WindowChair", "from": Vector3(13.5, 7.6, 0.8)},
		"shelved": {"RackCrate": "Rack", "RackCan": "Rack", "RackPot": "Rack", "RackBottle": "Rack", "RackBasket": "Rack",
			"RackKettle": "Rack", "RackCarton": "Rack"},
		# M2 (S4): the bedroom's frosted door, shut; the shape stands behind it.
		"sliding": {"BedroomDoor": {"look": SlidingPanel.Look.FROSTED, "open": false, "doorway": Vector3(11.7, 6.0, 5.9)},
			"KitchenLink": {"look": SlidingPanel.Look.FUSUMA, "open": false, "doorway": Vector3(10.9, 6.0, 4.1)}},
	},
	# Over 203, without the long partition: the kitchen recess, the space inside
	# the door, and one hall across the whole bay on the street side.
	"303": {
		"floor": 9.0, "x": Vector2(9.2, 15.0), "wall": "flat303_wall", "ground": "flat303_floor", "door": "chain",
		"rooms": {"hall": Rect2(9.2, 4.2, 5.8, 4.0), "kitchen": Rect2(9.2, 0.2, 2.4, 3.8),
			"entrance": Rect2(11.6, 0.2, 3.4, 4.0)},
		"gaps": [
			["hall is 5.8 m wide, from party wall to party wall", Vector3(12.0, 10.4, 6.2), Vector3.LEFT, Vector3.RIGHT, 5.8],
			["hall is 4 m deep at its west end", Vector3(9.5, 10.4, 6.2), Vector3.FORWARD, Vector3.BACK, 4.0],
			["it runs 8 m from the corridor wall to the street wall at its east end", Vector3(14.6, 10.4, 4.0), Vector3.FORWARD, Vector3.BACK, 8.0],
			["kitchen and entrance are 5.8 m wide together, nothing between them", Vector3(10.4, 10.4, 2.0), Vector3.LEFT, Vector3.RIGHT, 5.8],
			["kitchen is 3.8 m deep", Vector3(10.4, 10.4, 2.0), Vector3.FORWARD, Vector3.BACK, 3.8],
		],
		"walk": [
			["from the corridor", Vector3(13.5, 9.0, -0.8)],
			["through its door, which stands ajar and swings open when walked into", Vector3(13.5, 9.0, 1.6)],
			["towards the kitchen", Vector3(12.2, 9.0, 2.5)],
			["around the kitchen partition", Vector3(11.05, 9.0, 2.5)],
			["into the kitchen, along the cooking platform", Vector3(10.5, 9.0, 1.6)],
			["back around the partition", Vector3(11.05, 9.0, 2.5)],
			["out of the kitchen again", Vector3(12.2, 9.0, 2.5)],
			["past the bed to where the hall begins", Vector3(13.4, 9.0, 4.3)],
			["along the east wall, behind the rocking chair, under the portraits", Vector3(14.45, 9.0, 4.95)],
			["on to the street wall", Vector3(14.45, 9.0, 7.5)],
			["back along the east wall", Vector3(14.45, 9.0, 4.95)],
			["round to the empty place in the ring", Vector3(13.6, 9.0, 4.7)],
			["into the ring, to the stool in its middle", Vector3(12.62, 9.0, 5.68)],
			["out of the ring", Vector3(13.6, 9.0, 4.7)],
			["back to the door", Vector3(13.5, 9.0, 1.4)],
			["out into the corridor", Vector3(13.5, 9.0, -0.8)],
		],
		"furniture": {
			"Bottle": "household/Bottle_Gallon", "OpenPot": "household/Pot_Brass_Open", "Stove": "props/Stove_Gas_2Burner",
			"Kettle": "household/Kettle_Old", "Crate": "clutter/Crate_Plastic", "Cylinder": "clutter/LPG_Cylinder",
			"ShoeRack": "clutter/Shoe_Rack", "Table": "interior/Table_Small", "TableBasket": "household/Basket_Wicker",
			"Daybed": "household/Daybed_Cane", "SeatE": "household/Chair_Rocking", "SeatSE": "household/Stool_Workshop",
			"SeatS": "household/Chair_School", "SeatSW": "clutter/Chair_Wooden", "SeatW": "interior/Chair_Monobloc",
			"SeatNW": "household/Stool_Wooden", "SeatN": "household/Chair_Painted_Tall", "RingStool": "clutter/Stool_Painted",
			"Cupboard": "interior/Cabinet_Painted",
		},
		"hung": {},
		"pictures": {"PortraitRow": "row", "PortraitLone": "lone", "PortraitPair": "pair"},
		"inverted": ["PortraitRow", "PortraitLone", "PortraitPair"],
		"fans": ["HallFan"],
		"tubes": {"KitchenTube": "kitchen", "EntranceTube": "entrance", "HallTube": "hall"},
		"find": {"node": "CassettePlayer", "name": "cassette player", "item": &"cassette_player_flat_303",
			"stand": Vector3(12.62, 9.0, 5.68)},
		"built": {"room": "kitchen", "masonry": COOKING_PLATFORM, "pipes": ["PipeRiser", "PipeCoupling"]},
		"screen": {"room": "entrance", "hides": "SeatW", "name": "west seat of the ring", "from": Vector3(13.5, 10.6, 0.8)},
		"ring": {"middle": "RingStool", "seats": ["SeatE", "SeatSE", "SeatS", "SeatSW", "SeatW", "SeatNW", "SeatN"],
			"radius": 1.4, "way_in": Vector3(13.4, 9.0, 4.3)},
	},
	# Beside 307 and laid out like it: a front room and, behind a partition with
	# one doorway, a bedroom on the street side.
	"305": {
		"floor": 9.0, "x": Vector2(15.2, 20.8), "wall": "flat305_wall", "ground": "flat305_floor", "door": "chain",
		"rooms": {"front room": Rect2(15.2, 0.2, 5.6, 4.0), "bedroom": Rect2(15.2, 4.4, 5.6, 3.8)},
		"gaps": [
			["front room is 5.6 m wide", Vector3(18.0, 10.4, 2.0), Vector3.LEFT, Vector3.RIGHT, 5.6],
			["front room is 4 m deep", Vector3(17.9, 10.4, 2.0), Vector3.FORWARD, Vector3.BACK, 4.0],
			["bedroom is 5.6 m wide", Vector3(18.0, 10.4, 6.3), Vector3.LEFT, Vector3.RIGHT, 5.6],
			["bedroom is 3.8 m deep", Vector3(18.0, 10.4, 6.3), Vector3.FORWARD, Vector3.BACK, 3.8],
			["bedroom doorway is 1 m wide", Vector3(16.9, 10.0, 4.3), Vector3.LEFT, Vector3.RIGHT, 1.0],
			["bedroom doorway is 2.1 m high", Vector3(16.9, 10.0, 4.3), Vector3.UP, Vector3.DOWN, 2.1],
		],
		"walk": [
			["from the corridor", Vector3(19.5, 9.0, -0.8)],
			["through its door, which stands ajar and swings open when walked into", Vector3(19.5, 9.0, 1.6)],
			["to the desk, where the notebook lies", Vector3(19.45, 9.0, 2.2)],
			["back from the desk", Vector3(19.3, 9.0, 1.6)],
			["past the cartons to the cooking platform", Vector3(16.5, 9.0, 2.3)],
			["to the bedroom doorway", Vector3(16.9, 9.0, 3.6)],
			["into the bedroom", Vector3(16.9, 9.0, 5.2)],
			["to the foot of the bed, between the two blocked windows", Vector3(19.0, 9.0, 6.4)],
			["back to the bedroom doorway", Vector3(16.9, 9.0, 5.2)],
			["out of the bedroom into the front room", Vector3(16.9, 9.0, 3.6)],
			["across the front room, clear of the chair on the floor and the emptied bookshelf", Vector3(18.2, 9.0, 1.9)],
			["back to the door", Vector3(19.5, 9.0, 1.5)],
			["out into the corridor", Vector3(19.5, 9.0, -0.8)],
		],
		"furniture": {
			"PlatformBottle": "household/Bottle_Gallon", "Stove": "props/Stove_Gas_2Burner", "StoveKettle": "household/Kettle_Old",
			"OpenPot": "household/Pot_Brass_Open", "CuttingBoard": "household/Board_Cutting", "Cylinder": "clutter/LPG_Cylinder",
			"Can1": "clutter/Water_Can", "Can2": "clutter/Water_Can", "Carton1": "clutter/Carton", "Carton2": "clutter/Carton",
			"Carton3": "clutter/Carton", "Suitcase": "household/Suitcase_Plain", "Basket": "household/Basket_Wicker",
			"Trashbag": "clutter/Trashbag", "Desk": "household/Desk_Metal", "Lantern": "household/Lantern_Kerosene",
			"Thermos": "household/Thermos_Plastic", "FallenChair": "clutter/Chair_Wooden_Fallen",
			"Bookshelf": "household/Bookshelf_Worn", "Cupboard": "interior/Cabinet_Painted",
			"Sofa": "household/Sofa_Painted_Upended", "Daybed": "household/Daybed_Cane", "BedStool": "clutter/Stool_Painted",
			"AlarmClock": "household/Clock_Alarm", "WaterCan1": "clutter/Water_Can", "WaterCan2": "clutter/Water_Can",
			"Bottle": "household/Bottle_Gallon",
		},
		"hung": {},
		"pictures": {},
		"fans": ["FrontRoomFan", "BedroomFan"],
		"tubes": {"FrontRoomTube": "front room", "BedroomTube": "bedroom"},
		"find": {"node": "Notebook", "item": &"notebook_flat_305", "stand": Vector3(19.45, 9.0, 2.2)},
		"built": {"room": "front room", "masonry": COOKING_PLATFORM, "pipes": []},
		"screen": {"room": "bedroom", "hides": "Cupboard", "from": Vector3(19.3, 10.6, 6.9)},
		"blocked": {"Cupboard": Vector2(15.9, 17.1), "Sofa": Vector2(18.9, 20.1)},
		# S7 re-planned (18 Dec 2026): where he hides when it comes along the corridor.
		"hideout": {"node": "Almirah", "room": "bedroom", "faces": Vector3.RIGHT},
	},
}


## The shell of every optional flat: its door, the size of its rooms and
## doorways, floor and ceiling without holes, walls closed all round, and its
## own finishes on everything that faces into it. Measured with _hit_shell, so
## what the rooms are dressed with can neither break nor hide a fault.
func _test_optional_flats() -> void:
	var standard := load("res://assets/materials/kit/building_wall.tres") as ShaderMaterial
	var doors := _level.get_node("Building/Doors")
	for number: String in OPTIONAL_FLATS:
		var flat: Dictionary = OPTIONAL_FLATS[number]
		var floor_y: float = flat.floor
		var across: Vector2 = flat.x
		var rooms: Dictionary = flat.rooms
		var gaps: Array = flat.gaps
		var storey := roundi(floor_y / 3.0)

		# The door. Of a flat that is open from the start: unlocked and standing
		# ajar, so it cannot be mistaken for one of the doors that never open.
		# Of one that opens once the story is done with 307: until then shut and
		# locked like the door of a flat somebody is in, without a padlock (it
		# will open), and waiting for that flag. What it does when the flag
		# comes is checked in the story chain.
		var door := doors.get_node("Door_%s" % number) as Door
		var ajar_by := absf(rad_to_deg(door.hinge.rotation.y))
		if flat.door == "ajar":
			check(not door.locked and door.unlock_flag.is_empty() and door.is_ajar and door.push_open_on_contact and ajar_by > 8.0,
				"%s: its door is unlocked and stands ajar (%.0f degrees)" % [number, ajar_by])
		else:
			check(door.locked and not door.breachable and not door.padlocked and not door.has_node("Hinge/Panel/Padlock")
				and not door.is_open and not door.is_ajar and ajar_by < 0.1
				and door.unlock_flag == CHAIN_DOORS[number] and not GameState.has_flag(door.unlock_flag),
				"%s: its door is shut and locked, without a padlock, until the beat that leads to it (it waits for the flag '%s')" % [number, door.unlock_flag],
				"locked %s, breachable %s, padlocked %s, open %s, %.1f degrees, flag '%s'" % [door.locked, door.breachable, door.padlocked, door.is_open, ajar_by, door.unlock_flag])

		# Clear distances: room sizes, doorways, clear height.
		var wrong: PackedStringArray = []
		for gap: Array in gaps:
			var from: Vector3 = gap[1]
			var found := _hit_shell(from, gap[2]).distance_to(_hit_shell(from, gap[3]))
			if absf(found - float(gap[4])) > 0.005:
				wrong.append("%s: %.3f m" % [gap[0], found])
		var first_room: Rect2 = rooms.values()[0]
		var under := Vector3(first_room.get_center().x, floor_y + 1.4, first_room.get_center().y)
		var height := _hit_shell(under, Vector3.UP).distance_to(_hit_shell(under, Vector3.DOWN))
		if absf(height - 2.8) > 0.005:
			wrong.append("clear height: %.3f m" % height)
		check(wrong.is_empty(), "%s: its %d rooms and their doorways measure as designed, 2.8 m clear height (%d distances)" % [number, rooms.size(), gaps.size() + 1],
			"; ".join(wrong))

		# Floor and ceiling everywhere, no holes: a grid of rays down and up in every room.
		var holes: PackedStringArray = []
		var probes := 0
		for room: String in rooms:
			var rect: Rect2 = (rooms[room] as Rect2).grow(-0.1)
			for i in ceili(rect.size.x / 0.4) + 1:
				for j in ceili(rect.size.y / 0.4) + 1:
					var at := Vector3(minf(rect.position.x + i * 0.4, rect.end.x), floor_y + 1.4, minf(rect.position.y + j * 0.4, rect.end.y))
					probes += 1
					var down := _hit_shell(at, Vector3.DOWN).y
					var up := _hit_shell(at, Vector3.UP).y
					if (absf(down - floor_y) > 0.005 or absf(up - floor_y - 2.8) > 0.005) and holes.size() < 4:
						holes.append("%s at (%.1f, %.1f): floor %.3f, ceiling %.3f" % [room, at.x, at.z, down, up])
		check(holes.is_empty(), "%s: floor and ceiling are whole in every room (%d probes)" % [number, probes], "; ".join(holes))

		# Closed all round: rays fanned out from the middle of every room end on
		# the flat's own walls or windows, or (through its door) in the corridor.
		var leaks: PackedStringArray = []
		var rays := 0
		for room: String in rooms:
			var middle := (rooms[room] as Rect2).get_center()
			for h: float in [0.3, 1.4, 2.5]:
				var from := Vector3(middle.x, floor_y + h, middle.y)
				for step in 360:
					var end := _hit_shell(from, Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(step))))
					rays += 1
					var inside := end.x > across.x - 0.01 and end.x < across.y + 0.01 and end.z > FLAT_DEPTH.x - 0.01 and end.z < FLAT_DEPTH.y + 0.13
					var in_corridor := end.z <= FLAT_DEPTH.x - 0.01 and end.z > CORRIDOR_Z.x - 0.21 and end.x > 3.0 and end.x < 27.01
					if not (inside or in_corridor) and leaks.size() < 4:
						leaks.append("%s towards %s ends at %s" % [room, _round(end - from), _round(end)])
		check(leaks.is_empty(), "%s: closed all round, no ray leaves except through its door (%d rays)" % [number, rays], "; ".join(leaks))

		# Finishes: the room's own on everything that faces into it, the
		# building's outside unchanged behind them.
		var combiner := _level.get_node("Building/Geometry/Building/Floor%d" % storey)
		var above := _level.get_node("Building/Geometry/Building/Floor%d" % (storey + 1))
		var problems: PackedStringArray = []
		var pieces := 0
		# What closes it from above: its own ceiling slab, or the floor slab of
		# the optional flat over it. That slab carries the upper flat's floor
		# finish, so what seeps through its floor shows on this ceiling.
		var over := ""
		for other: String in OPTIONAL_FLATS:
			var upper: Dictionary = OPTIONAL_FLATS[other]
			if is_equal_approx(float(upper.floor), floor_y + 3.0) and upper.x == across:
				over = other
		var lid := ""
		var underfoot := ""
		for child: Node in combiner.get_children() + above.get_children():
			var box := child as CSGBox3D
			var piece := String(child.name)
			if box == null:
				continue
			var expected := ""
			if not over.is_empty() and piece == "Flat%sSlab" % over:
				expected = (OPTIONAL_FLATS[over] as Dictionary).ground
				lid = piece
			elif piece.begins_with("Flat%sSlab" % number) or piece.begins_with("Flat%sCeiling" % number):
				expected = flat.ground
				if piece.begins_with("Flat%sCeiling" % number):
					lid = piece
				else:
					underfoot = piece
			elif piece.begins_with("Flat%s" % number):
				expected = flat.wall
			elif piece.begins_with("StreetFacade") and child.get_parent() == combiner \
					and box.global_position.x - box.size.x / 2.0 > across.x - 0.001 \
					and box.global_position.x + box.size.x / 2.0 < across.y + 0.001:
				expected = flat.wall
			if expected.is_empty():
				continue
			pieces += 1
			var found := box.material.resource_path.get_file().get_basename() if box.material else "nothing"
			if found != expected:
				problems.append("%s has %s" % [piece, found])
		for finish_name: String in [flat.wall, flat.ground]:
			var finish := load("res://assets/materials/kit/%s.tres" % finish_name) as ShaderMaterial
			for parameter: StringName in [&"paint_color", &"envelope_min", &"envelope_max", &"grime_strength",
					&"peel_amount", &"streak_strength", &"moss_strength", &"plaster_albedo"]:
				if finish.get_shader_parameter(parameter) != standard.get_shader_parameter(parameter):
					problems.append("%s changes the outside (%s)" % [finish_name, parameter])
		if underfoot.is_empty():
			problems.append("it has no floor slab of its own (no Flat%sSlab)" % number)
		if lid.is_empty():
			problems.append("nothing closes it from above (no Flat%sCeiling, no floor slab of an optional flat over it)" % number)
		check(problems.is_empty() and pieces >= 12, "%s: walls, floor, ceiling (%s) and the facade behind it carry its finishes (%d pieces), outside unchanged" % [number, lid, pieces],
			"; ".join(problems))

		# No stand-in lighting inside a room the player can stand in: the only
		# lights are the building's own ceiling lights (each with its fitting),
		# and no glowing-curtain stand-in hangs in its windows. Nor may the
		# stand-in behind a neighbour's lit window reach in: a light without
		# shadows goes through walls. (The street's lamps are left out: whether
		# the nearest get shadows is the owner's decision, see PROGRESS.md.)
		var room := AABB(Vector3(across.x, floor_y, FLAT_DEPTH.x), Vector3(across.y - across.x, 2.8, FLAT_DEPTH.y - FLAT_DEPTH.x))
		var stand_ins: PackedStringArray = []
		for light: Node in _level.find_children("*", "Light3D", true, false):
			if room.has_point((light as Light3D).global_position) and not _level.get_node("Building/Lights").is_ancestor_of(light) \
					and not _player.is_ancestor_of(light):
				stand_ins.append(String(_level.get_path_to(light)))
		for mesh: Node in _level.get_node("Flat307LensGlow").find_children("*", "MeshInstance3D", true, false):
			if room.intersects(_visual_aabb(mesh)):
				stand_ins.append(String(_level.get_path_to(mesh)))
		for light: Node in _level.get_node("Flat307LensGlow").find_children("*", "OmniLight3D", true, false):
			var lamp := light as OmniLight3D
			var away := lamp.global_position.distance_to(lamp.global_position.clamp(room.position, room.end))
			if not lamp.shadow_enabled and away < lamp.omni_range:
				stand_ins.append("%s shines through its walls (no shadows, %.1f m away, range %.1f m)" % [_level.get_path_to(lamp), away, lamp.omni_range])
		check(stand_ins.is_empty(), "%s: no stand-in light or glowing curtain inside it, and none that shines in through its walls (it can be walked into)" % number,
			", ".join(stand_ins))

	# Every other flat door stays shut: 307 can be forced, the rest are locked
	# and no flag will ever free them.
	var open_doors: PackedStringArray = []
	var flat_doors := 0
	for node: Node in doors.get_children():
		var door := node as Door
		var label := String(node.name).trim_prefix("Door_")
		if door == null or not String(node.name).begins_with("Door_") or label in ["GeneratorRoom", "Basement"]:
			continue
		flat_doors += 1
		if (not door.locked or not door.unlock_flag.is_empty()) and not OPTIONAL_FLATS.has(label) and label != "307":
			open_doors.append(label)
	var door_307 := doors.get_node("Door_307") as Door
	var from_the_start: PackedStringArray = []
	for number: String in OPTIONAL_FLATS:
		if (OPTIONAL_FLATS[number] as Dictionary).door == "ajar":
			from_the_start.append(number)
	check(open_doors.is_empty() and flat_doors == 39 and door_307.locked and door_307.unlock_flag == CHAIN_DOORS["307"],
		"of the %d flat doors only those of %s (from the start) and %s (each after the beat that leads to it) can be walked through"
			% [flat_doors, ", ".join(from_the_start), ", ".join(_chain_doors().keys())],
		"unlocked, or waiting for a flag: %s" % ", ".join(open_doors))


## Walks each optional flat with real input (through its ajar door, into every
## room, out again), then sweeps the player's capsule along the same route.
func _test_optional_flat_walks() -> void:
	for number: String in OPTIONAL_FLATS:
		var flat: Dictionary = OPTIONAL_FLATS[number]
		var door := _level.get_node("Building/Doors/Door_%s" % number) as Door
		var route: Array = flat.walk
		# A sliding door that stands shut he slides open (the interact key)
		# when he comes to it; put back as it was after the walk.
		var slid: Array[SlidingDoor] = []
		for node: Node in _level.get_node("Building/Flats/Flat%s" % number).get_children():
			if node is SlidingDoor and (node as SlidingDoor).is_shut():
				slid.append(node as SlidingDoor)
				(node as SlidingDoor).slide(true, 0.2)
		await frames(30)
		await _teleport((route[0][1] as Vector3) + Vector3.UP * 0.02, PI)
		for k in range(1, route.size()):
			if not await walk_to(_player, route[k][1], "%s: walks %s" % [number, route[k][0]]):
				break
		check(door.is_open and not door.is_ajar, "%s: its door stands open after the player has walked in" % number)
		await frames(60)   # let the door finish its swing
		var blocked := _blocked_along(route.map(func(step: Array) -> Vector3: return step[1]))
		check(blocked.is_empty(), "%s: the player's capsule fits all along that walk" % number, "; ".join(blocked.slice(0, 3)))
		for sliding in slid:
			sliding.slide(false, 0.05)
		await frames(10)
	var problems := CollisionAudit.run(_level.get_node("Building/Doors"))
	check(problems.is_empty(), "doors' collision matches their drawn position after the flats were walked", "; ".join(problems))


## What stands in each optional flat (tools/greybox/gen_building.py, "Inside
## the optional flats"). Its own furniture mix out of the kits; everything
## that stands is inside one room, on the floor or on what is under it, in no
## wall and in no other piece; what is kept on a rack ("shelved") stands on one
## of the rack's own boards and inside its edges; what is built into a room
## ("built": the cooking platform, pipework on the corridor wall) is solid like
## the walls and where it belongs; photographs and a clock hang flat on the
## walls; fans and tube lights hang under the ceiling, a dead tube in every
## room; one thing to pick up and look at; a slot for the flat's sound.
func _test_optional_flat_dressing() -> void:
	var corridor_prints: Array[Texture2D] = []
	for frame: Node in _level.get_node("Building/Frames").get_children():
		corridor_prints.append((frame as FramedPhoto).picture)
	for number: String in OPTIONAL_FLATS:
		var flat: Dictionary = OPTIONAL_FLATS[number]
		var floor_y: float = flat.floor
		var across: Vector2 = flat.x
		var rooms: Dictionary = flat.rooms
		var inside := AABB(Vector3(across.x, floor_y, FLAT_DEPTH.x), Vector3(across.y - across.x, 2.8, FLAT_DEPTH.y - FLAT_DEPTH.x))
		var root := _level.get_node_or_null("Building/Flats/Flat%s" % number)
		if not check(root != null and root.has_node("Furniture") and root.has_node("Walls") and root.has_node("Ceiling"),
				"%s: it is dressed (Building/Flats/Flat%s with Furniture, Walls and Ceiling)" % [number, number]):
			continue

		# Its own furniture mix, out of the kits.
		var furniture := root.get_node("Furniture")
		var expected: Dictionary = flat.furniture
		var wrong: PackedStringArray = []
		var models := {}
		for piece: String in expected:
			var node := furniture.get_node_or_null(piece)
			models[expected[piece]] = true
			if node == null or node.scene_file_path != "res://assets/models/%s.glb" % expected[piece]:
				wrong.append(piece)
		check(wrong.is_empty() and furniture.get_child_count() == expected.size(),
			"%s: it has its %d pieces of furniture and household things (%d different kit models)" % [number, expected.size(), models.size()],
			"wrong or missing: %s; %d in the scene" % [", ".join(wrong), furniture.get_child_count()])

		# Everything that stands (the thing to look at too): inside one room, on
		# the floor or on what is under it, in no wall and in no other piece.
		var find: Dictionary = flat.find
		var find_node := root.get_node_or_null(String(find.node)) as ExamineItem
		var standing: Array[Node3D] = []
		for piece: Node in furniture.get_children():
			standing.append(piece as Node3D)
		if find_node:
			standing.append(find_node)
		# Things kept on a rack are inside its bounds by design: the pair is not
		# compared box against box, and the rack's own probe looks past them.
		# Each of them is still probed itself, against the rack's boards and
		# uprights as much as against everything else.
		var shelved: Dictionary = flat.get("shelved", {})
		var boxes := {}
		var supports := {}
		var outside: PackedStringArray = []
		var floating: PackedStringArray = []
		var embedded: PackedStringArray = []
		var probe := BoxShape3D.new()
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = probe
		query.collision_mask = 1
		for piece in standing:
			var box := _visual_aabb(piece)
			boxes[String(piece.name)] = box
			var home := Rect2()
			for room: String in rooms:
				if (rooms[room] as Rect2).has_point(Vector2(box.get_center().x, box.get_center().z)):
					home = rooms[room]
			if home.size == Vector2.ZERO or box.position.x < home.position.x - 0.001 or box.end.x > home.end.x + 0.001 \
					or box.position.z < home.position.y - 0.001 or box.end.z > home.end.y + 0.001 \
					or box.position.y < floor_y - 0.002 or box.end.y > floor_y + 2.8 + 0.002:
				outside.append("%s %s" % [piece.name, box])
			var own := _body_rids(piece)
			own.append(_player.get_rid())
			var foot := Vector3(box.get_center().x, box.position.y + 0.05, box.get_center().z)
			var ray := PhysicsRayQueryParameters3D.create(foot, foot + Vector3.DOWN)
			ray.exclude = own
			var ground := _space.intersect_ray(ray)
			if ground.is_empty() or absf(ground.position.y - box.position.y) > 0.003:
				floating.append("%s: bottom %.3f, support %s" % [piece.name, box.position.y,
					"none" if ground.is_empty() else "%.3f" % ground.position.y])
			else:
				supports[String(piece.name)] = ground.collider
			probe.size = box.size - Vector3.ONE * 0.01
			query.transform = Transform3D(Basis.IDENTITY, box.get_center())
			var unseen := own.duplicate()
			for guest: String in shelved:
				if shelved[guest] == String(piece.name) and furniture.has_node(guest):
					unseen.append_array(_body_rids(furniture.get_node(guest)))
			var on_seat: Dictionary = flat.get("on_seat", {})
			for guest: String in on_seat:
				if on_seat[guest] == String(piece.name) and furniture.get_parent().has_node(guest):
					unseen.append_array(_body_rids(furniture.get_parent().get_node(guest)))
			query.exclude = unseen
			for hit: Dictionary in _space.intersect_shape(query, 2):
				embedded.append("%s in %s" % [piece.name, _level.get_path_to(hit.collider)])
		var names := boxes.keys()
		for i in names.size():
			for j in range(i + 1, names.size()):
				if shelved.get(names[i], "") == names[j] or shelved.get(names[j], "") == names[i]:
					continue
				if (boxes[names[i]] as AABB).grow(-0.002).intersects((boxes[names[j]] as AABB).grow(-0.002)):
					embedded.append("%s in %s" % [names[i], names[j]])
		check(outside.is_empty(), "%s: everything that stands in it is inside one of its rooms (%d things)" % [number, standing.size()],
			"; ".join(outside))
		check(floating.is_empty(), "%s: everything stands on the floor, on the room's masonry or on the piece under it" % number,
			"; ".join(floating))
		check(embedded.is_empty(), "%s: nothing is pushed into a wall or into another piece" % number, "; ".join(embedded.slice(0, 4)))
		if not shelved.is_empty():
			var off_shelf: PackedStringArray = []
			for guest: String in shelved:
				var rack := furniture.get_node_or_null(String(shelved[guest]))
				var support := supports.get(guest) as Node
				if rack == null or not boxes.has(guest):
					off_shelf.append("%s: no %s to stand on" % [guest, shelved[guest]])
					continue
				var on: AABB = boxes[guest]
				var host: AABB = boxes[String(rack.name)]
				if support == null or not rack.is_ancestor_of(support):
					off_shelf.append("%s stands on %s" % [guest, "nothing" if support == null else String(_level.get_path_to(support))])
				elif on.position.x < host.position.x - 0.001 or on.end.x > host.end.x + 0.001 \
						or on.position.z < host.position.z - 0.001 or on.end.z > host.end.z + 0.001:
					off_shelf.append("%s hangs over the edge of %s" % [guest, rack.name])
			check(off_shelf.is_empty(), "%s: the %d things kept on its rack each stand on one of its boards, none over the edge" % [number, shelved.size()],
				"; ".join(off_shelf))

		# Seats set in a ring (303): on one circle round the piece in the middle,
		# evenly spaced, no two alike, each turned to face the middle, where the
		# thing to look at stands; and one place left empty, the one towards the
		# way in.
		if flat.has("ring"):
			var ring: Dictionary = flat.ring
			var seats: Array = ring.seats
			var radius: float = ring.radius
			var way_in: Vector3 = ring.way_in
			var middle := furniture.get_node_or_null(String(ring.middle)) as Node3D
			var bad_ring: PackedStringArray = []
			var bearings: Array[float] = []
			var kinds := {}
			for seat_name: String in seats:
				var seat := furniture.get_node_or_null(seat_name) as Node3D
				if middle == null or seat == null:
					bad_ring.append("%s or the %s is missing" % [seat_name, ring.middle])
					continue
				var to_middle := Vector2(middle.global_position.x - seat.global_position.x, middle.global_position.z - seat.global_position.z)
				var front := Vector2(seat.global_basis.z.x, seat.global_basis.z.z).normalized()
				var turned := rad_to_deg(absf(front.angle_to(to_middle)))
				bearings.append((-to_middle).angle())      # where it stands, seen from the middle
				kinds[seat.scene_file_path] = true
				if absf(to_middle.length() - radius) > 0.02 or turned > 3.0:
					bad_ring.append("%s stands %.2f m from the middle, turned %.0f degrees away from it" % [seat_name, to_middle.length(), turned])
			if bad_ring.is_empty():
				bearings.sort()
				var step := TAU / (seats.size() + 1)
				var uneven := 0
				var empty_place := NAN
				for k in bearings.size():
					var next := bearings[(k + 1) % bearings.size()] + (TAU if k == bearings.size() - 1 else 0.0)
					var apart := next - bearings[k]
					if is_nan(empty_place) and absf(apart - 2.0 * step) < deg_to_rad(1.0):
						empty_place = bearings[k] + step
					elif absf(apart - step) > deg_to_rad(1.0):
						uneven += 1
				var support := supports.get(String(find.node)) as Node
				if uneven > 0 or is_nan(empty_place):
					bad_ring.append("its seats do not stand on %d of %d places %.0f degrees apart" % [seats.size(), seats.size() + 1, rad_to_deg(step)])
				else:
					var to_way_in := Vector2(way_in.x - middle.global_position.x, way_in.z - middle.global_position.z).angle()
					var off := rad_to_deg(absf(angle_difference(empty_place, to_way_in)))
					if off > rad_to_deg(step) / 2.0:
						bad_ring.append("the empty place is %.0f degrees off the way in" % off)
				if kinds.size() != seats.size():
					bad_ring.append("only %d kinds of seat among the %d" % [kinds.size(), seats.size()])
				if find_node == null or support == null or not middle.is_ancestor_of(support) \
						or Vector2(find_node.global_position.x - middle.global_position.x, find_node.global_position.z - middle.global_position.z).length() > 0.05:
					bad_ring.append("the %s does not stand on the %s, in the middle" % [find.node, ring.middle])
			check(bad_ring.is_empty(),
				"%s: its %d seats, no two alike, stand evenly on a circle of %.1f m round the %s with the %s on it, each turned to face it; one place is left empty, the one towards the way in"
					% [number, seats.size(), radius, ring.middle, find.get("name", String(find.node).to_lower())],
				"; ".join(bad_ring.slice(0, 4)))

		# Dragged in front of a street window (305): seen from inside the room,
		# at least three quarters of the window's opening are hidden behind the
		# piece. Rays square at the wall, one every 10 cm across the opening and
		# every 20 cm up it; first that there is a window (the piece looked
		# through), then what is in front of it.
		if flat.has("blocked"):
			var blocked: Dictionary = flat.blocked
			var bad_blocked: PackedStringArray = []
			var shares: PackedStringArray = []
			for piece_name: String in blocked:
				var piece := furniture.get_node_or_null(piece_name)
				var jambs: Vector2 = blocked[piece_name]
				var columns := roundi((jambs.y - jambs.x) / 0.1)
				var rows := roundi((WINDOW_HEAD - WINDOW_SILL) / 0.2)
				var hidden := 0
				var glazed := 0
				for i in columns:
					for j in rows:
						var from := Vector3(jambs.x + 0.05 + 0.1 * i, floor_y + WINDOW_SILL + 0.1 + 0.2 * j, FLAT_DEPTH.y - 1.5)
						if _hit_shell(from, Vector3.BACK).z > FLAT_DEPTH.y + 0.01:
							glazed += 1
						var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.BACK * 2.0)
						ray.exclude = [_player.get_rid()]
						var hit := _space.intersect_ray(ray)
						if piece != null and not hit.is_empty() and piece.is_ancestor_of(hit.collider):
							hidden += 1
				var share := 100.0 * hidden / (columns * rows)
				shares.append("%s %.0f%%" % [piece_name.to_lower(), share])
				if glazed != columns * rows:
					bad_blocked.append("no window at x %.1f..%.1f (%d of %d rays reach glass)" % [jambs.x, jambs.y, glazed, columns * rows])
				elif share < 75.0:
					bad_blocked.append("the %s hides %.0f%% of the window at x %.1f..%.1f" % [piece_name.to_lower(), share, jambs.x, jambs.y])
			check(bad_blocked.is_empty(),
				"%s: %d street windows are shut off from inside, each behind a piece of furniture that hides at least three quarters of it (%s)"
					% [number, blocked.size(), ", ".join(shares)],
				"; ".join(bad_blocked))

		# Built into it: masonry and pipework, solid like the walls (a hand can
		# reach them), inside the room they belong to. Pipes run on the room's
		# corridor wall: clear of the plaster, never more than a hand off it.
		var built_data: Dictionary = flat.built
		var built := root.get_node_or_null("Built") as CSGCombiner3D
		var masonry: Array = built_data.masonry
		var pipes: Array = built_data.pipes
		var built_room: Rect2 = rooms[built_data.room]
		var bad_built: PackedStringArray = []
		var screen_data: Dictionary = flat.get("screen", {})
		var returns := {"103": ["WindowReturn", "front room"], "303": ["KitchenFin", "entrance"], "305": ["DeskReturn", "front room"]}
		var closet_data: Dictionary = flat.get("closet", {})
		var closet_pieces: Array = closet_data.get("pieces", [])
		var labels: Array = []
		labels.append_array(masonry)
		labels.append_array(pipes)
		if not screen_data.is_empty():
			labels.append_array(SCREEN)
		if returns.has(number):
			labels.append(returns[number][0])
		labels.append_array(closet_pieces)
		if built == null:
			bad_built.append("no Built node (a CSGCombiner3D) under Flat%s" % number)
		elif not built.use_collision:
			bad_built.append("Built has no collision")
		elif built.get_child_count() != labels.size():
			bad_built.append("%d pieces in Built, %d expected" % [built.get_child_count(), labels.size()])
		for label: String in labels:
			var shape: CSGPrimitive3D = null
			if built:
				shape = built.get_node_or_null(label) as CSGPrimitive3D
			var is_pipe := pipes.has(label)
			var is_screen := SCREEN.has(label) and not screen_data.is_empty()
			var is_return: bool = returns.has(number) and returns[number][0] == label
			if shape == null or (is_pipe and not (shape is CSGCylinder3D or shape is CSGSphere3D)) or (not is_pipe and not shape is CSGBox3D):
				bad_built.append("%s is missing or not what it should be" % label)
				continue
			var box: AABB = shape.global_transform * shape.get_aabb()
			if closet_pieces.has(label):
				var closet_room: Rect2 = rooms[closet_data.room]
				if box.position.x < closet_room.position.x - 0.001 or box.end.x > closet_room.end.x + 0.001 \
						or box.position.z < closet_room.position.y - 0.001 or box.end.z > closet_room.end.y + 0.001 \
						or box.position.y < floor_y - 0.001 or box.end.y > floor_y + 2.8 + 0.001:
					bad_built.append("%s is not inside the %s: %s" % [label, closet_data.room, box])
				continue
			if is_screen or is_return:
				var screen_room: Rect2 = rooms[returns[number][1] if is_return else screen_data.room]
				if box.position.x < screen_room.position.x - 0.001 or box.end.x > screen_room.end.x + 0.001 \
						or box.position.z < screen_room.position.y - 0.001 or box.end.z > screen_room.end.y + 0.001 \
						or box.end.y > floor_y + 2.2 or (label != "ScreenCap" and absf(box.position.y - floor_y) > 0.001):
					bad_built.append("%s is not standing in the %s, under 2.2 m: %s" % [label, screen_data.room, box])
				continue
			# A riser comes up through the floor and goes on through the ceiling.
			var slack := 0.02 if is_pipe else 0.001
			if box.position.x < built_room.position.x - 0.001 or box.end.x > built_room.end.x + 0.001 \
					or box.position.z < built_room.position.y - 0.001 or box.end.z > built_room.end.y + 0.001 \
					or box.position.y < floor_y - slack or box.end.y > floor_y + 2.8 + slack:
				bad_built.append("%s is not inside the %s: %s" % [label, built_data.room, box])
			if not is_pipe:
				continue
			var off_wall := box.position.z - built_room.position.y
			if off_wall < 0.004 or off_wall > 0.035:
				bad_built.append("%s is %.3f m off the corridor wall" % [label, off_wall])
			var front := Vector3(box.get_center().x, box.get_center().y, box.end.z + 0.3)
			var ray := PhysicsRayQueryParameters3D.create(front, Vector3(front.x, front.y, built_room.position.y - 0.05))
			ray.exclude = [_player.get_rid()]
			var hit := _space.intersect_ray(ray)
			if hit.is_empty() or hit.collider != built or (hit.position as Vector3).z < box.end.z - 0.003:
				bad_built.append("%s is not solid: a ray at it ends %s" % [label,
					"nowhere" if hit.is_empty() else "on %s at z %.3f" % [_level.get_path_to(hit.collider), (hit.position as Vector3).z]])
		check(bad_built.is_empty(),
			"%s: what is built into its %s is solid and in place: the cooking platform (%d pieces)%s%s" % [number, built_data.room, masonry.size(),
				"" if pipes.is_empty() else " and %d lengths and fittings of pipe on the corridor wall" % pipes.size(),
				"" if screen_data.is_empty() else ", and a plywood screen in the %s" % screen_data.room],
			"; ".join(bad_built.slice(0, 4)))

		# The screen confines the room: seen from where he stands, it hides
		# what it was put up to hide (a ray at the piece's middle ends on it).
		if not screen_data.is_empty() and built != null:
			var hidden_piece := furniture.get_node_or_null(String(screen_data.hides)) as Node3D
			var from: Vector3 = screen_data.from
			var target := _visual_aabb(hidden_piece).get_center() if hidden_piece else from
			var ray := PhysicsRayQueryParameters3D.create(from, target)
			ray.exclude = [_player.get_rid()]
			var hit := _space.intersect_ray(ray)
			check(hidden_piece != null and not hit.is_empty() and hit.collider == built,
				"%s: from %s the plywood screen hides the %s" % [number, _round(from), screen_data.get("name", String(screen_data.hides).to_snake_case().replace("_", " "))],
				"the ray ends %s" % ("nowhere" if hit.is_empty() else "on %s" % _level.get_path_to(hit.collider)))

		# On the walls: flat against one, inside the flat, where a hand would hang
		# them, and the right way up (a little crooked at most) unless they are
		# meant to hang upside down.
		var walls := root.get_node("Walls")
		var hung: Dictionary = flat.hung
		var pictures: Dictionary = flat.pictures
		var inverted: Array = flat.get("inverted", [])
		var bad_walls: PackedStringArray = []
		for child: Node3D in walls.get_children():
			var label := String(child.name)
			var facing := child.global_basis.z
			var own := _body_rids(child)
			own.append(_player.get_rid())
			var ray := PhysicsRayQueryParameters3D.create(child.global_position + facing * 0.1, child.global_position - facing * 0.3)
			ray.exclude = own
			var wall := _space.intersect_ray(ray)
			var gap: float = INF if wall.is_empty() else (wall.position as Vector3).distance_to(child.global_position)
			var height := child.global_position.y - floor_y
			var fault := ""
			if hung.has(label):
				if child.scene_file_path != "res://assets/models/%s.glb" % hung[label]:
					fault = "is not %s" % hung[label]
			elif pictures.has(label):
				var photo := child as FramedPhoto
				var print_file := photo.picture.resource_path.get_file() if photo and photo.picture else "nothing"
				if print_file != "photo_%s_albedo.jpg" % pictures[label] or not _shows_its_print(photo):
					fault = "shows %s" % print_file
				elif corridor_prints.has(photo.picture):
					fault = "repeats a print from the corridors"
			else:
				fault = "is not expected"
			if fault.is_empty() and (gap > 0.005 or height < 1.4 or height > 2.2 or not inside.has_point(child.global_position + facing * 0.05)):
				fault = "is %.3f m off the wall, %.2f m up" % [gap, height]
			var from_plumb := rad_to_deg(acos(clampf(child.global_basis.y.normalized().dot(Vector3.UP), -1.0, 1.0)))
			if fault.is_empty() and inverted.has(label) and from_plumb < 172.0:
				fault = "does not hang upside down (%.0f degrees from plumb)" % from_plumb
			elif fault.is_empty() and not inverted.has(label) and from_plumb > 8.0:
				fault = "hangs %.0f degrees from plumb" % from_plumb
			if not fault.is_empty():
				bad_walls.append("%s %s" % [label, fault])
		var on_walls := "nothing hangs on its walls (bare, as designed)"
		if walls.get_child_count() > 0 or not pictures.is_empty() or not hung.is_empty():
			on_walls = "%d framed photographs and %d other thing(s) hang flat on its walls, %s; no print from the corridors is repeated" % [pictures.size(), hung.size(),
				"the right way up" if inverted.is_empty() else "%d of the photographs upside down" % inverted.size()]
		var all_listed := inverted.all(func(listed: String) -> bool: return pictures.has(listed))
		check(bad_walls.is_empty() and walls.get_child_count() == hung.size() + pictures.size() and all_listed,
			"%s: %s" % [number, on_walls], "; ".join(bad_walls))

		# Under the ceiling: fans, and a tube light in every room. The tubes
		# are dead: no light behind them and no glow, so the flat stays dark.
		var ceiling := root.get_node("Ceiling")
		var fans: Array = flat.fans
		var tubes: Dictionary = flat.tubes
		var bad_ceiling: PackedStringArray = []
		var rooms_with_tube := {}
		var hanging: Array[AABB] = []
		for child: Node3D in ceiling.get_children():
			var label := String(child.name)
			var box := _visual_aabb(child)
			var top := _hit_shell(Vector3(child.global_position.x, floor_y + 2.0, child.global_position.z), Vector3.UP).y
			var fault := ""
			if fans.has(label):
				if child.scene_file_path != "res://assets/models/interior/Fan_Ceiling.glb" or absf(box.end.y - top) > 0.002:
					fault = "is no ceiling fan, or hangs with its top at %.3f under a ceiling at %.3f" % [box.end.y, top]
			elif tubes.has(label):
				var tube := child.get_node_or_null("Tube") as MeshInstance3D
				var glass := (tube.material_override as StandardMaterial3D) if tube else null
				var gap := top - child.global_position.y
				var room: Rect2 = rooms.get(tubes[label], Rect2())
				if child.scene_file_path != "res://props/lights/tube_light_dead.tscn":
					fault = "is not a dead tube light"
				elif gap < -0.001 or gap > 0.01 or absf(box.end.y - top) > 0.01:
					fault = "hangs %.3f m under the ceiling" % gap
				elif glass == null or glass.emission_enabled or not child.find_children("*", "Light3D", true, false).is_empty():
					fault = "glows or has a light"
				elif not room.has_point(Vector2(child.global_position.x, child.global_position.z)):
					fault = "is not in the %s" % tubes[label]
				rooms_with_tube[tubes[label]] = true
			else:
				fault = "is not expected"
			for other in hanging:
				if other.grow(-0.002).intersects(box.grow(-0.002)):
					fault = "hangs in another fitting"
			hanging.append(box)
			if not fault.is_empty():
				bad_ceiling.append("%s %s" % [label, fault])
		check(bad_ceiling.is_empty() and ceiling.get_child_count() == fans.size() + tubes.size() and rooms_with_tube.size() == rooms.size(),
			"%s: %d fans hang from its ceiling and every room has a tube light, a dead one: no light, no glow (%d)" % [number, fans.size(), tubes.size()],
			"; ".join(bad_ceiling))

		# One thing to pick up and look at, and a slot for the flat's sound.
		var item := find_node.item if find_node else null
		var model_is_bare := false
		if item and item.inspect_scene:
			var model := item.inspect_scene.instantiate()
			model_is_bare = not (model is CollisionObject3D) and model.find_children("*", "CollisionObject3D", true, false).is_empty()
			model.free()
		var things := 0
		var stored: Array[PickupItem] = []
		for node: Node in root.find_children("*", "", true, false):
			if node is ExamineItem:
				things += 1
			elif node is PickupItem:
				stored.append(node)
		var expected_pickup: String = {"305": "SpareKey307"}.get(number, "")
		check(stored.is_empty() if expected_pickup.is_empty() else stored.size() == 1 and stored[0].name == expected_pickup
			and not (stored[0].get_node("Interactable") as Interactable).enabled, "%s: expected drawer finds are inaccessible while shut" % number)
		var clues: Dictionary = flat.get("clues", {})
		var clues_ok := true
		for clue_node: String in clues:
			var clue := root.get_node_or_null(clue_node) as ExamineItem
			clues_ok = clues_ok and clue != null and clue.item != null and clue.item.id == clues[clue_node]
		check(item != null and item.id == find.item and not item.display_name.is_empty() and model_is_bare
			and things == 1 + clues.size() and clues_ok,
			"%s: it has one thing to pick up and look at (%s)%s, and what the inspector shows of it has no collision"
				% [number, find.node, (" plus the story's clue (%s)" % ", ".join(clues.keys())) if not clues.is_empty() else ""],
			"things to pick up in the flat: %d" % things)
		var ambience := root.get_node_or_null("Ambience") as Marker3D
		check(ambience != null and inside.has_point(ambience.global_position),
			"%s: it has a slot for its sound (a marker; nothing plays yet)" % number)


## Does a framed photograph show the print it was given?
func _shows_its_print(photo: FramedPhoto) -> bool:
	if photo == null or photo.picture == null:
		return false
	for mesh: MeshInstance3D in photo.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(surface) as BaseMaterial3D
			if material and material.albedo_texture == photo.picture:
				return true
	return false


## The thing to look at in each optional flat, used the way the player uses
## it: stand in front of it, aim, interact. It comes up in the item inspector
## and goes back where it stood: it is not taken, it can be looked at again,
## and looking changes nothing in the story beyond the flag it declares (none,
## as long as what it means is undecided).
## The direct scares' fittings in the flats (the Japanese conversion, M2): a
## closet (押入れ) whose carcass is the room's masonry, its two fusuma on twin
## tracks filling the opening behind the carcass's face; sliding doors that
## stand in their doorways and run into the wall, open or shut at the start
## as the story needs (103's fusuma open, 203's frosted door shut).
## Furniture that opens (owner, 18 Dec 2026: "the drawers in the cupboard and
## all that should be openable"; gen_building.py OPENABLE): which pieces, and
## their parts (props/furniture/openable_parts.gd).
const OPENABLE_PIECES := {
	"Building/Furniture307/Nightstand": ["Drawer"],
	"Building/Furniture307/Cabinet": ["Drawer", "DoorR"],
	"Building/Flats/Flat103/Furniture/Nightstand": ["Drawer"],
	"Building/Flats/Flat103/Furniture/ClosetCase": ["Drawer1", "Drawer2", "Drawer3"],
	"Building/Flats/Flat203/Furniture/Cupboard": ["Drawer", "DoorR"],
	"Building/Flats/Flat303/Furniture/Cupboard": ["Drawer", "DoorR"],
	"Building/Flats/Flat305/Furniture/Cupboard": ["Drawer", "DoorR"],
	"Building/Flats/Flat305/Furniture/Desk": ["DrawerL1", "DrawerL2", "DrawerL3", "DrawerR1", "DrawerR2", "DrawerR3",
		"SlideL", "SlideR"],
	"Building/Clutter/G_ShoeCabinet": ["DoorL", "DoorR"],
	"Building/Clutter/G_Mailboxes": 40,
}
## Parts meant not to open where they stand, and why.
## Parts that cannot open all the way where they stand: they open only until
## they meet what is in their way (under half way).
const OPENABLE_STUCK := {
	"Building/Flats/Flat303/Furniture/Cupboard": {"DoorR": "turned to face the wall a foot off it, its door swings only until it meets the wall"},
}
## What is kept in a drawer (gen_building.py DRAWER_THINGS): node -> its drawer.
const DRAWER_THINGS := {
	"Building/Flats/Flat103/Furniture/Nightstand/Letters": "Drawer",
	"Building/Flats/Flat103/Furniture/Nightstand/GlassesCase": "Drawer",
	"Building/Flats/Flat203/Furniture/Cupboard/Candles": "Drawer",
	"Building/Flats/Flat203/Furniture/Cupboard/Letters": "Drawer",
	"Building/Flats/Flat305/Furniture/Desk/Letters": "DrawerR1",
	"Building/Flats/Flat305/Furniture/Desk/GlassesCase": "DrawerR2",
	"Building/Flats/Flat305/Furniture/Desk/Candles": "DrawerL1",
}


## Every piece that opens, in the building as placed: each part opens all the
## way (but where it is meant not to), its collider with it, what is kept in
## it riding along, inside it; and shuts again. The closet's clothes case
## only once the closet is open.
func _test_furniture_that_opens() -> void:
	var found: Array[String] = []
	for node in _level.find_children("*", "Node3D", true, false):
		if node is OpenableParts:
			found.append(str(_level.get_path_to(node)))
	found.sort()
	var expected: Array = OPENABLE_PIECES.keys()
	expected.sort()
	check(found == expected, "%d pieces have drawers or doors that open, the ones listed" % found.size(),
		"found %s" % [found])
	var player_layer := _player.collision_layer          # he stands wherever the last test left him
	_player.collision_layer = 0
	var case := _level.get_node_or_null("Building/Flats/Flat103/Furniture/ClosetCase") as OpenableParts
	var closet := _level.get_node_or_null("Building/Flats/Flat103/Closet") as Closet
	if case and closet:
		check(case.clear_amount(case.part_named("Drawer1")) < OpenableParts.MIN_OPEN,
			"103: the clothes case in the closet stays shut while the closet's fusuma are shut")
		closet.slide(true, 0.1)
		await seconds(0.4)
	for path: String in OPENABLE_PIECES:
		var piece := _level.get_node_or_null(path) as OpenableParts
		if piece == null:
			continue
		var want: Variant = OPENABLE_PIECES[path]
		var names: Array = []
		for key: StringName in piece.parts:
			names.append(String(key).get_slice("_", String(key).get_slice_count("_") - 1))
		names.sort()
		var sorted_want: Array = [] if want is int else (want as Array).duplicate()
		sorted_want.sort()
		var parts_ok: bool = names.size() == want if want is int else names == sorted_want
		var problems: PackedStringArray = []
		var meant: Dictionary = OPENABLE_STUCK.get(path, {})
		for suffix: String in names:
			var reach := piece.clear_amount(piece.part_named(suffix))
			if meant.has(suffix) and reach >= 0.5:
				problems.append("%s opens %.2f of the way, but is meant to stop short (%s)" % [suffix, reach, meant[suffix]])
			elif not meant.has(suffix) and reach < 0.99:
				problems.append("%s blocked at %.2f" % [suffix, reach])
		for suffix: String in names:
			if not meant.has(suffix):
				piece.open_part(suffix, 0.05)
		await seconds(0.3)
		var report := CollisionAudit.run(piece)
		if not report.is_empty():
			problems.append("open: " + "; ".join(report))
		for suffix: String in names:
			if not meant.has(suffix) and piece.part_named(suffix).amount < 0.99:
				problems.append("%s did not open" % suffix)
		var what := "%d parts" % names.size() if want is int else ", ".join(names)
		var stuck_note := "" if meant.is_empty() else " (%s)" % ", ".join(meant.values())
		check(parts_ok and problems.is_empty(), "%s: %s, each opens with its collider%s" % [path.get_file(), what, stuck_note],
			"parts %s; %s" % [names, "; ".join(problems)])
	# What is kept in a drawer is in it, open (all are, now).
	var misplaced: PackedStringArray = []
	for path: String in DRAWER_THINGS:
		var host := _level.get_node_or_null(path.get_base_dir()) as OpenableParts
		var thing := host.find_child(path.get_file(), true, false) as Node3D if host else null
		var part: OpenableParts.Part = host.part_named(DRAWER_THINGS[path]) if host else null
		if thing == null or part == null or thing.get_parent() != part.pivot:
			misplaced.append("%s: not in its drawer" % path.get_file())
			continue
		var drawer := part.pivot.get_node(String(part.name)) as MeshInstance3D
		var room := (drawer.global_transform * drawer.get_aabb()).grow(0.002)
		for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			var box := mesh.global_transform * mesh.get_aabb()
			if not room.encloses(box):
				misplaced.append("%s sticks out of %s" % [path.get_file(), part.name])
		if part.amount < 0.99:
			misplaced.append("%s: its drawer is not open" % path.get_file())
	check(misplaced.is_empty(), "%d small things are kept in drawers, inside them, and came out with them" % DRAWER_THINGS.size(),
		"; ".join(misplaced))
	for path: String in OPENABLE_PIECES:
		var piece := _level.get_node_or_null(path) as OpenableParts
		if piece:
			for key: StringName in piece.parts:
				piece.close_part(String(key).get_slice("_", String(key).get_slice_count("_") - 1), 0.05)
	await seconds(0.3)
	if closet:
		closet.slide(false, 0.1)
		await seconds(0.4)
	_player.collision_layer = player_layer


func _test_closets_and_sliding_doors() -> void:
	for number: String in OPTIONAL_FLATS:
		var flat: Dictionary = OPTIONAL_FLATS[number]
		var root := _level.get_node("Building/Flats/Flat%s" % number)
		var floor_y: float = flat.floor
		var hideout: Dictionary = flat.get("hideout", {})
		if not hideout.is_empty():
			var almirah := root.get_node_or_null(String(hideout.node)) as Almirah
			var bad: PackedStringArray = []
			if almirah == null:
				bad.append("no Almirah node")
			else:
				var room: Rect2 = flat.rooms[hideout.room]
				var at := almirah.global_position
				if not room.has_point(Vector2(at.x, at.z)) or absf(at.y - floor_y) > 0.001:
					bad.append("not on the %s's floor (%s)" % [hideout.room, at])
				var faces: Vector3 = hideout.faces
				if almirah.global_basis.z.dot(faces) < 0.99:
					bad.append("faces %s, not %s" % [almirah.global_basis.z, faces])
				# Where he steps out, and where it stands to open it: clear.
				for ahead: float in [0.75, 1.1]:
					var query := PhysicsPointQueryParameters3D.new()
					query.position = at + almirah.global_basis.z * ahead + Vector3.UP * 1.0
					if not _space.intersect_point(query, 4).is_empty():
						bad.append("something stands %.2f m in front of it" % ahead)
			check(bad.is_empty(), "%s: a steel almirah in its %s to hide in, its doors to the room" % [number, hideout.get("room", "")],
				"; ".join(bad))
		var closet_data: Dictionary = flat.get("closet", {})
		if not closet_data.is_empty():
			var problems: PackedStringArray = []
			var closet := root.get_node_or_null(String(closet_data.node)) as Closet
			var soffit := root.get_node_or_null("Built/ClosetSoffit") as CSGBox3D
			if closet == null or soffit == null:
				problems.append("no Closet node or no soffit in Built")
			else:
				var opening: Vector2 = closet_data.opening
				var face: float = closet_data.face_x
				for panel: SlidingPanel in [closet.left, closet.right]:
					var box := panel.global_transform * AABB(-panel.size * 0.5, panel.size)
					if box.position.z < opening.x + 0.003 or box.end.z > opening.y - 0.003:
						problems.append("%s runs past the opening (z %.3f..%.3f)" % [panel.name, box.position.z, box.end.z])
					if box.end.x > face - 0.002:
						problems.append("%s stands proud of the carcass's face (x %.3f)" % [panel.name, box.end.x])
					if box.position.y < floor_y + 0.003 or box.end.y > floor_y + closet.height - 0.003:
						problems.append("%s touches the floor or the soffit (y %.3f..%.3f)" % [panel.name, box.position.y, box.end.y])
				var top := soffit.global_transform * soffit.get_aabb()
				if absf(top.position.y - (floor_y + closet.height)) > 0.002 or absf(top.end.x - face) > 0.002:
					problems.append("the soffit is not over the doors at the carcass's face: %s" % top)
				var behind_right := closet.to_global(Vector3(closet.opening_side * closet.width * 0.25, 1.0, closet.track_offset()))
				var query := PhysicsPointQueryParameters3D.new()
				query.position = behind_right
				if _space.intersect_point(query, 4).is_empty():
					problems.append("shut, nothing solid where its front panel is drawn")
			check(problems.is_empty(), "%s: its closet's carcass is the room's masonry; its two fusuma fill the opening on twin tracks, behind the carcass's face"
				% number, "; ".join(problems))
		var sliding: Dictionary = flat.get("sliding", {})
		for door_name: String in sliding:
			var spec: Dictionary = sliding[door_name]
			var door := root.get_node_or_null(door_name) as SlidingDoor
			var problems: PackedStringArray = []
			if door == null:
				problems.append("missing")
			else:
				var doorway: Vector3 = spec.doorway
				if door.global_position.distance_to(doorway) > 0.002:
					problems.append("at %s, not the doorway's middle %s" % [door.global_position, doorway])
				if door.look != spec.look:
					problems.append("looks %s" % door.look)
				if door.is_open() != bool(spec.open):
					problems.append("open %s at the start" % door.is_open())
				var query := PhysicsPointQueryParameters3D.new()
				query.position = doorway + Vector3.UP * 1.0
				var solid := not _space.intersect_point(query, 4).is_empty()
				if solid == bool(spec.open):
					problems.append("the doorway is %s" % ("blocked though it is open" if solid else "clear though it is shut"))
				var lead := door.to_global(Vector3(door.panel.position.x - door.pocket_side * door.panel.size.x * 0.5, 1.0, 0.0))
				var inside := door.to_local(lead).x * door.pocket_side
				if bool(spec.open) and inside < door.width * 0.5:
					problems.append("open, its edge still shows in the doorway")
			check(problems.is_empty(), "%s: its %s slides in its doorway and runs into the wall (%s at the start)"
				% [number, door_name, "open" if spec.open else "shut"], "; ".join(problems))


func _test_room_diaries() -> void:
	var clues := {203: "closet", 303: "pipe", 403: "cushion", 405: "drawer", 407: "TV"}
	for number: int in clues:
		var path := "Building/Flats/Flat305/Notebook" if number == 405 else "Apartments/Room%d/Notebook" % number
		var diary := _level.get_node(path) as ExamineItem
		var key := String(diary.item.text_keys[0])
		check(not TextTable.ja(key).is_empty() and diary.item.full_description().contains(clues[number]),
			"%d has a bilingual clue to the room" % number)
		if number == 405: # already picked up and returned in the finds test
			continue
		var at := diary.global_position
		await _teleport(at + Vector3(-1.0, -1.02, 0.45), 0.0)
		_aim_at(at + Vector3.UP * 0.02)
		await frames(4)
		check(_player.interactor.current == diary.get_node("Interactable") and _player.interactor.try_interact(_player),
			"%d notebook can be read from inside the doorway" % number)
		await frames(3)
		if _player.inspector.is_active():
			_player.inspector.close()
		await frames(3)
		check(diary.times_examined == 1 and diary.held_visual.visible, "the notebook returns to its shelf")


func _test_optional_flat_finds() -> void:
	for number: String in OPTIONAL_FLATS:
		var flat: Dictionary = OPTIONAL_FLATS[number]
		var find: Dictionary = flat.find
		var called: String = find.get("name", String(find.node).to_lower())
		var thing := _level.get_node_or_null("Building/Flats/Flat%s/%s" % [number, find.node]) as ExamineItem
		if not check(thing != null, "%s: its %s is there to look at" % [number, called]):
			continue
		var interactable := thing.get_node("Interactable") as Interactable
		var held := thing.held_visual
		var target := _visual_aabb(thing).get_center()
		await _teleport((find.stand as Vector3) + Vector3.UP * 0.02, 0.0)
		_aim_at(target)
		await frames(4)
		check(_player.interactor.current == interactable,
			"%s: from where the walk stops, the player can aim at the %s (%.2f m away, prompt '%s')"
			% [number, called, _player.head.global_position.distance_to(target), interactable.prompt])
		var before := GameState.snapshot()
		var looked := _player.interactor.try_interact(_player)
		await frames(3)
		check(looked and _player.inspector.is_active() and _player.inspector.current_item == thing.item
			and (held == null or not held.visible) and _player.is_input_locked(),
			"%s: interacting brings it up in the item inspector, and off its place while it is held" % number)
		_player.inspector.close()
		await frames(3)
		var expected := before.duplicate(true)
		if not thing.flag_on_first_look.is_empty():
			(expected.flags as Dictionary)[thing.flag_on_first_look] = true
		check(is_instance_valid(thing) and (held == null or held.visible) and interactable.enabled and not _player.is_input_locked()
			and thing.times_examined == 1 and not GameState.has_item(thing.item.id) and GameState.snapshot() == expected,
			"%s: put back, it stands where it stood: not taken, control returns, no story state changed that it does not declare" % number)
		_aim_at(target)
		await frames(4)
		_player.interactor.try_interact(_player)
		await frames(3)
		var again := _player.inspector.is_active()
		_player.inspector.close()
		await frames(3)
		check(again and thing.times_examined == 2 and GameState.snapshot() == expected, "%s: it can be looked at again" % number)
		_player.head.rotation.x = 0.0


## Turns the player and tilts the head so that the camera looks at `target`.
func _aim_at(target: Vector3) -> void:
	var to := target - _player.head.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Every flat door that never opens carries a bolt and padlock on its corridor
## side (owner, 2 Dec 2026), so it cannot be taken for one that opens: hung on
## the panel itself (it rattles with the door), about 1.25 m up, its rod shot
## past the latch edge into the frame. The doors that open carry none (those
## that open from the start, 307, and those a story flag unlocks later: locked
## until then, but they will open), and neither do the flats with a lit window
## (somebody is in: locked from inside).
func _test_padlocked_doors() -> void:
	var lit: PackedStringArray = []          # The Investigation: nobody lives here, no flat is lit
	var wrong: PackedStringArray = []
	var misplaced: PackedStringArray = []
	var plain: PackedStringArray = []
	var padlocked := 0
	for node: Node in _level.get_node("Building/Doors").get_children():
		var door := node as Door
		if door == null:
			continue
		var label := String(node.name).trim_prefix("Door_")
		var is_flat_door := String(node.name).begins_with("Door_") and label != "GeneratorRoom"
		var never_opens := is_flat_door and door.locked and not door.breachable and door.unlock_flag.is_empty() and not lit.has(label) \
			and not door.boarded
		var padlock := door.get_node_or_null("Hinge/Panel/Padlock") as Node3D
		if door.padlocked != never_opens or (padlock != null) != never_opens:
			wrong.append("%s %s" % [node.name, "has none" if never_opens else "has one"])
			continue
		if padlock == null:
			if is_flat_door:
				plain.append(label)
			continue
		padlocked += 1
		var bolt := _visual_aabb(padlock)
		var panel := _visual_aabb(door.get_node("Hinge/Panel/Mesh"))
		# The corridor's centre line is z -0.8: north of the street-side doors, south of the others.
		var off_face := (bolt.position.z - panel.end.z) if panel.get_center().z < -0.8 else (panel.position.z - bolt.end.z)
		if door.grille:
			off_face -= Door.GRILLE_PADLOCK_OUT  # on the grille, in front of the leaf
		var bottom := bolt.position.y - door.global_position.y
		var top := bolt.end.y - door.global_position.y
		var past_latch := bolt.end.x - panel.end.x      # every flat door's panel runs east from its hinge
		var loose := not _body_rids(padlock).is_empty()
		for mesh: MeshInstance3D in padlock.find_children("*", "MeshInstance3D", true, false):
			loose = loose or not mesh.is_in_group(&"visual_only")
		if absf(off_face) > 0.001 or bottom < 1.1 or top > 1.3 or past_latch < 0.03 or past_latch > 0.05 \
				or bolt.position.x < panel.position.x or loose or door.interactable.prompt != door.padlocked_prompt:
			misplaced.append("%s: %.3f m off the panel's corridor face, %.2f..%.2f m up, rod %.3f m past the latch edge, prompt '%s'%s"
				% [node.name, off_face, bottom, top, past_latch, door.interactable.prompt, ", has collision" if loose else ""])
	check(wrong.is_empty() and padlocked >= 30,
		"every flat door that never opens is padlocked (%d); those that open, at once or later, and the flats with a lit window are not (%s)" % [padlocked, ", ".join(plain)],
		"; ".join(wrong))
	check(misplaced.is_empty(), "each padlock hangs on the corridor face of its door's panel, about 1.25 m up, its bolt shot past the latch edge; no collision, and the door says 'Padlocked' before it is tried",
		"; ".join(misplaced.slice(0, 4)))


# --- The lift and the blood trail (owner, 3 Dec 2026) -------------------------

const LIFT_TAGS := {-1: "Basement", 0: "Ground", 1: "Floor1", 2: "Floor2", 3: "Floor3", 4: "Floor4"}
const LIFT_DOOR_Z := -0.8                  # the shaft's doorway: 1.0 m wide, through the wall x 0 .. -0.2
const LIFT_GATE_FACE := -0.074             # the closed gate's landing face (x), its latch 74 mm into the wall
const LIFT_GATE_BACK := -0.126             # and its shaft side
## Inside faces of the shaft: west, east x; south, north z; pit floor and the roof's underside.
const SHAFT := {"west": -1.79, "east": -0.21, "south": -0.01, "north": -1.59, "pit": -4.2, "top": 14.8}
const LIFT_CAR_STOREY := 3                 # the car stands at the 3rd floor, its gate shut


## Every landing has a collapsible gate in its lift doorway and a dial over it
## pointing at 3; the shaft behind is closed on every side, top and bottom; the
## car, its rails, ropes and counterweight stand inside it.
func _test_lift() -> void:
	var gates := _level.get_node_or_null("Building/Lift/Gates")
	var dials := _level.get_node_or_null("Building/Lift/Dials")
	var wrong: PackedStringArray = []
	for storey: int in LIFT_TAGS:
		var y := storey * 3.0
		var gate := (gates.get_node_or_null("Gate_%s" % LIFT_TAGS[storey]) if gates else null) as LiftGate
		var dial := (dials.get_node_or_null("Dial_%s" % LIFT_TAGS[storey]) if dials else null) as FloorDial
		if gate == null or dial == null:
			wrong.append("%s: %s" % [LIFT_TAGS[storey], "no gate" if gate == null else "no dial"])
			continue
		if not gate.global_position.is_equal_approx(Vector3(0.0, y, LIFT_DOOR_Z)):
			wrong.append("gate %s at %s" % [LIFT_TAGS[storey], _round(gate.global_position)])
		var needle := (dial.get_node("Needle") as Node3D).rotation.z
		if dial.showing != "3" or not is_equal_approx(needle, FloorDial.needle_angle("3")) or dial.global_position.y < y + 2.16:
			wrong.append("dial %s shows '%s' (needle %.1f deg), %.2f m up" % [LIFT_TAGS[storey], dial.showing,
				rad_to_deg(needle), dial.global_position.y - y])
	check(wrong.is_empty(), "every landing, basement to 4th floor, has its lift gate in the doorway and a dial over it that points at 3",
		"; ".join(wrong))
	if gates == null:
		return

	# The gate fills the doorway: rays from the landing stop on its face, over
	# the opening's height and width (its collider is its own bounding box).
	var open: PackedStringArray = []
	for storey: int in LIFT_TAGS:
		for up: float in [0.05, 0.6, 1.2, 2.05]:
			for across: float in [-0.45, 0.0, 0.45]:
				var hit := _hit(Vector3(0.8, storey * 3.0 + up, LIFT_DOOR_Z + across), Vector3.LEFT)
				if absf(hit.x - LIFT_GATE_FACE) > 0.01:
					open.append("%s %.2f up, %+.2f across: ends at x %.3f" % [LIFT_TAGS[storey], up, across, hit.x])
	check(open.is_empty(), "each closed gate fills its doorway: from the landing, every ray ends on the gate's face, within 1 cm (72 rays)",
		"; ".join(open.slice(0, 4)))

	var floor3 := gates.get_node("Gate_Floor3") as LiftGate
	var lines_elsewhere := 0
	for gate: LiftGate in gates.get_children():
		lines_elsewhere += gate.tried_lines.size() if gate != floor3 else 0
	check(floor3.tried_lines.size() == 1 and floor3.tried_lines[0].text == TextTable.en("line.he.no_power")
		and floor3.tried_lines[0].get_audio() != null and lines_elsewhere == 0,
		"the 4F lift gate plays the voiced power-cut line; the others say nothing")

	# The shaft is closed: from inside, every way out ends on its walls (the
	# gate's back in a doorway), the pit floor or the roof.
	var leaks: PackedStringArray = []
	var ends := {"west": [Vector3.LEFT, "west"], "south": [Vector3.BACK, "south"], "north": [Vector3.FORWARD, "north"]}
	var heights: Array[float] = [-3.6]          # the pit
	for storey: int in LIFT_TAGS:
		heights.append_array([storey * 3.0 + 1.0, storey * 3.0 + 2.6])   # in the doorway; above it
	for y: float in heights:
		var at := Vector3(-1.0, y, LIFT_DOOR_Z)
		for side: String in ends:
			var hit := _hit(at, ends[side][0])
			var got := hit.x if side == "west" else hit.z
			if absf(got - float(SHAFT[ends[side][1]])) > 0.01:
				leaks.append("%.1f m up, %s: ends at %s" % [y, side, _round(hit)])
		var east := _hit(at, Vector3.RIGHT).x
		var expected: float = LIFT_GATE_BACK if y > -3.0 and fposmod(y, 3.0) < 2.1 else SHAFT.east
		if absf(east - expected) > 0.01:
			leaks.append("%.1f m up, east: ends at x %.3f, not %.3f" % [y, east, expected])
	var pit := _hit(Vector3(-1.0, -3.0, LIFT_DOOR_Z), Vector3.DOWN).y
	var roof := _hit(Vector3(-1.0, 14.0, LIFT_DOOR_Z), Vector3.UP).y
	check(leaks.is_empty() and absf(pit - SHAFT.pit) < 0.01 and absf(roof - SHAFT.top) < 0.01,
		"the lift shaft is closed: its walls, the gates, a pit floor 1.2 m under the basement and the roof (pit %.2f, top %.2f; %d heights)"
			% [pit, roof, heights.size()], "; ".join(leaks.slice(0, 4)))

	# What stands in the shaft: inside it, none of it colliding; the car level
	# with the 3rd floor behind its gate, the counterweight clear of it.
	var shaft := _level.get_node("Building/Lift/Shaft")
	var outside: PackedStringArray = []
	for piece: Node3D in shaft.get_children():
		var box := _visual_aabb(piece)
		if box.position.x < SHAFT.west - 0.005 or box.end.x > SHAFT.east + 0.005 or box.position.z < SHAFT.north - 0.005 \
				or box.end.z > SHAFT.south + 0.005 or box.position.y < SHAFT.pit - 0.005 or box.end.y > SHAFT.top + 0.005:
			outside.append("%s %s..%s" % [piece.name, _round(box.position), _round(box.end)])
	check(outside.is_empty() and shaft.get_child_count() >= 9 and _body_rids(shaft).is_empty(),
		"the car, its rails, ropes, buffers and counterweight stand inside the shaft, with no collision", "; ".join(outside))
	var car := shaft.get_node("Car") as Node3D
	var car_box := _visual_aabb(car)
	var weight_box := _visual_aabb(shaft.get_node("Counterweight"))
	check(is_equal_approx(car.global_position.y, LIFT_CAR_STOREY * 3.0) and car_box.end.x < SHAFT.east - 0.01
		and car_box.position.z > SHAFT.north + 0.03 and car_box.end.z < SHAFT.south - 0.03 and car_box.position.x > SHAFT.west + 0.2
		and not car_box.intersects(weight_box),
		"the car stands level with the 3rd floor, %.2f m behind the gate, 3 cm or more clear of the shaft's sides; the counterweight behind it"
			% (LIFT_GATE_BACK - car_box.end.x))


## The blood trail (Scene 4; owner, 3 Dec 2026): always there, from the start,
## restrained. It leaves the corridor just outside 307's door, keeps on along
## the corridor's middle to the lift, runs under the closed 3rd-floor gate and
## across the car's floor; one hand mark on the car's gate. Only on the 3rd floor.
func _test_blood_trail() -> void:
	var blood := _level.get_node_or_null("Building/Blood")
	check(blood != null, "there is a blood trail")
	if blood == null:
		return
	var marks: Array[Decal] = []
	var hand: Decal
	var problems: PackedStringArray = []
	for node: Node in blood.get_children():
		var decal := node as Decal
		if decal == null:
			continue
		if decal.name == &"HandMark":
			hand = decal
		else:
			marks.append(decal)
		for texture: Texture2D in [decal.texture_albedo, decal.texture_normal, decal.texture_orm]:
			if texture == null or not texture.resource_path.begins_with("res://assets/textures/blood/"):
				problems.append("%s: texture %s" % [decal.name, texture.resource_path if texture else "missing"])
		if not decal.visible or decal.modulate.a < 0.5:
			problems.append("%s switched off or faint" % decal.name)
	check(problems.is_empty() and marks.size() >= 15 and hand != null,
		"the trail has %d marks and the hand mark, each with its blood texture" % marks.size(),
		"; ".join(problems.slice(0, 4)))
	# Owner, 3 Dec 2026: not there on the way in; it appears once he leaves 307
	# with the necklace (trigger Leaving307 -> left_307 -> the door slams, he
	# turns -> blood_trail_revealed, levels/part1/scene4_sequence.gd).
	var reveal := blood as FlagReveal
	check(reveal != null and reveal.reveal_flag == StoryFlags.BLOOD_TRAIL_REVEALED and not blood.visible
		and not reveal.is_revealed and reveal.flicker_seconds > reveal.reveal_delay and reveal.reveal_delay > 0.0,
		"on the way in the whole trail (hand mark included) is hidden, waiting for blood_trail_revealed; it will appear mid torch-flicker")
	var leaving := _level.get_node_or_null("Building/Triggers/Leaving307") as StoryTrigger
	var door_307 := _level.get_node("Building/Doors/Door_307") as Node3D
	var covers_doorway := false
	if leaving:
		var box := (leaving.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
		var lo := leaving.global_position - box.size / 2.0
		var hi := leaving.global_position + box.size / 2.0
		var mid_x := door_307.global_position.x + 0.5   # the 1 m opening runs east from the hinge
		# In the corridor just outside the door: the capsule (r 0.3) reaches it
		# only once the player's centre is through the doorway (z < 0.2).
		covers_doorway = lo.x < mid_x - 0.45 and hi.x > mid_x + 0.45 and lo.z < -0.5 and hi.z <= -0.1 and hi.z > -0.3 \
			and lo.y <= 9.1 and hi.y > 10.5
	check(leaving != null and covers_doorway and leaving.one_shot
		and leaving.required_flags == [StoryFlags.HAS_NECKLACE] and leaving.set_flags == [StoryFlags.LEFT_307],
		"a one-shot trigger just outside 307's door, reached only once through the doorway: it sets left_307 (the slam, then the trail), and only once the necklace is found")
	if marks.is_empty() or hand == null:
		return

	# Each mark lies on the 3rd floor, projecting straight down onto it: the
	# corridor, landing and doorway (the building's floor), or the car's floor.
	var floor_y := LIFT_CAR_STOREY * 3.0
	var car_box := _visual_aabb(_level.get_node("Building/Lift/Shaft/Car"))
	var off_floor: PackedStringArray = []
	for mark: Decal in marks:
		var at := mark.global_position
		var flat := mark.global_basis.y.normalized().dot(Vector3.UP) > 0.999
		var through := absf(at.y - floor_y) < mark.size.y / 2.0 - 0.01
		var surface := _hit_shell(at + Vector3(0.0, 0.04, 0.0), Vector3.DOWN).y if at.x > SHAFT.east else floor_y
		var in_car := at.x < car_box.end.x and at.x > car_box.position.x and at.z > car_box.position.z and at.z < car_box.end.z
		if not flat or not through or absf(surface - floor_y) > 0.01 or (at.x <= SHAFT.east and not in_car):
			off_floor.append("%s at %s" % [mark.name, _round(at)])
	check(off_floor.is_empty(), "every mark lies flat on the 3rd floor's corridor, landing or car floor, its box through the surface",
		"; ".join(off_floor.slice(0, 4)))

	# Where it runs: from 307's doorway to the back of the car, no gap over 1 m
	# (drops between the smears), never inside a flat. Swept in 5 cm steps along
	# x, across the corridor's width.
	var door := _level.get_node("Building/Doors/Door_307") as Node3D
	var gaps: Array[float] = []
	var gap := 0.0
	var east_end := -INF
	var west_end := INF
	var x := door.global_position.x + 1.5
	while x > -1.7:
		var covered := false
		for step in 16:
			if _covers_any(marks, Vector3(x, floor_y, 0.0 - step * 0.1)):
				covered = true
				break
		if covered:
			if gap > 0.0:
				gaps.append(gap)
			gap = 0.0
			east_end = maxf(east_end, x)
			west_end = minf(west_end, x)
		elif east_end > -INF:
			gap += 0.05
		x -= 0.05
	var widest: float = gaps.max() if not gaps.is_empty() else 0.0
	var in_flat := 0
	for mark: Decal in marks:
		in_flat += 1 if mark.global_position.z + mark.size.z / 2.0 > 0.0 else 0
	var door_span := Vector2(door.global_position.x, door.global_position.x + 0.9)   # its panel runs east from the hinge
	check(east_end > door_span.x and east_end < door_span.y + 0.3 and west_end < car_box.position.x + 0.5 and widest < 1.0
		and in_flat == 0,
		"the trail starts at 307's doorway (x %.2f) and runs to the back of the car (x %.2f), no gap wider than 1 m (%.2f), never in a flat"
			% [east_end, west_end, widest])
	var under_gate := true
	for gx: float in [0.1, LIFT_GATE_FACE, LIFT_GATE_BACK, SHAFT.east, car_box.end.x - 0.05, car_box.end.x - 0.4]:
		var crossed := false
		for dz in 5:
			crossed = crossed or _covers_any(marks, Vector3(gx, floor_y, LIFT_DOOR_Z - 0.2 + dz * 0.1))
		under_gate = under_gate and crossed
	check(under_gate, "the smear runs under the closed gate, over the sill and onto the car's floor")

	# The hand mark: on the car's own gate (4 to 8 cm behind the car's front),
	# projecting into the car, at hand height, inside the doorway.
	var into_car := -hand.global_basis.y.normalized()
	var at_hand := hand.global_position
	var depth := hand.size.y / 2.0
	var on_gate := at_hand.x + depth > car_box.end.x - 0.04 and at_hand.x - depth < car_box.end.x - 0.08
	check(into_car.dot(Vector3.LEFT) > 0.999 and on_gate and at_hand.y > floor_y + 0.7 and at_hand.y < floor_y + 1.5
		and absf(at_hand.z - LIFT_DOOR_Z) < 0.4,
		"one smudged hand mark on the car's gate, %.2f m up, seen through the landing gate" % (at_hand.y - floor_y))


## True if `point` lies in the box of any of `decals` (what each one projects through).
func _covers_any(decals: Array[Decal], point: Vector3) -> bool:
	for decal: Decal in decals:
		var local := decal.global_transform.affine_inverse() * point
		if absf(local.x) <= decal.size.x / 2.0 and absf(local.z) <= decal.size.z / 2.0 and absf(local.y) <= decal.size.y / 2.0:
			return true
	return false


## The 3rd-floor gate: aimed at from the landing it offers to be opened; walked
## into, it holds.
func _test_lift_gate_blocks() -> void:
	var gate := _level.get_node_or_null("Building/Lift/Gates/Gate_Floor3") as LiftGate
	await _teleport(Vector3(1.3, 9.02, LIFT_DOOR_Z), PI / 2.0)   # on the landing, facing the gate (-X)
	await frames(3)
	check(gate != null and _player.interactor.current == gate.get_node("Interactable"),
		"on the 3rd-floor landing, facing the lift, the gate is what the player can interact with")
	Input.action_press(&"move_forward")
	await seconds(2.0)
	Input.action_release(&"move_forward")
	var x := _player.global_position.x
	check(x > LIFT_GATE_FACE and x < LIFT_GATE_FACE + 0.45, "walked into, the closed lift gate holds (player at x %.2f)" % x)


## Sweeps the player's capsule along a polyline of floor points (10 cm steps,
## 2 cm above the floor); returns what it touches.
func _blocked_along(route: Array) -> PackedStringArray:
	var capsule := _player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var blocked: PackedStringArray = []
	for k in route.size() - 1:
		var a: Vector3 = route[k]
		var b: Vector3 = route[k + 1]
		var steps := ceili(a.distance_to(b) / 0.1)
		for t in steps + 1:
			var at := a.lerp(b, float(t) / steps) + Vector3.UP * (capsule.position.y + 0.02)
			query.transform = Transform3D(capsule.global_basis, at)
			for hit: Dictionary in _space.intersect_shape(query, 1):
				blocked.append("%s at %s" % [_level.get_path_to(hit.collider), _round(at)])
	return blocked


## Flat numbers, floor numbers and the generator-room sign are paint on the
## wall (owner, 3 Dec 2026: they glowed; "it does not look natural"): shaded,
## so after the power cut they show only in the torch beam; one-sided; no
## outline (which made them read as on-screen text). The lift's floor dials
## are included.
func _test_signs_are_paint() -> void:
	var labels := _level.get_node("Building").find_children("*", "Label3D", true, false)
	var glowing: PackedStringArray = []
	for label: Label3D in labels:
		if not label.shaded or label.double_sided or label.outline_size > 0:
			glowing.append("%s (%s)" % [label.name, label.text])
	check(labels.size() >= 20 and glowing.is_empty(),
		"every sign in the building is paint, lit only by the lamps and torch on it (%d labels: shaded, one-sided, no outline)"
		% labels.size(), ", ".join(glowing.slice(0, 6)))


## Japanese signs (the Japanese conversion, M5): every label in the building
## is in the bold Noto face, which draws every character of it; the printed
## signs' words are the text table's; a sign on a wall is a plate 1 to 4 mm off
## it; a hanging sign's stem reaches the ceiling; the 立入禁止 rope runs into the
## flight's walls; no 空室 plate on the story floor or above; the lift's notice
## shows only after the lobby sighting.
func _test_japanese_signs() -> void:
	var building := _level.get_node("Building")
	var labels := building.find_children("*", "Label3D", true, false)
	var wrong_face: PackedStringArray = []
	var undrawn: PackedStringArray = []
	for label: Label3D in labels:
		if label.get_parent() is NotePaper:
			continue                      # written by hand (_test_paper_notes)
		if label.font == null or label.font.resource_path != "res://assets/fonts/noto_sans_jp/sign_bold.tres":
			wrong_face.append("%s (%s)" % [label.name, label.text])
		elif not TextTable.missing_chars(label.font, label.text).is_empty():
			undrawn.append("%s: %s" % [label.name, TextTable.missing_chars(label.font, label.text)])
	check(not labels.is_empty() and wrong_face.is_empty() and undrawn.is_empty(),
		"every sign in the building is in Noto Sans JP bold and the face draws every character (%d labels)" % labels.size(),
		", ".join(wrong_face.slice(0, 4)) + " " + ", ".join(undrawn.slice(0, 4)))
	var sign_words: Dictionary = {}
	for key: String in TextTable.keys():
		if TextTable.kind(key) == "sign":
			sign_words[TextTable.ja(key).replace(" ", "")] = true
	var signs: Array[Node] = building.get_node("JapaneseSigns").get_children() + building.get_node("LiftNotice").get_children()
	var not_table: PackedStringArray = []
	var off_wall: PackedStringArray = []
	var no_stem: PackedStringArray = []
	var plates := 0
	for plate: Node in signs:
		if not plate is MeshInstance3D or not plate.has_node("Text"):
			continue
		var text := (plate.get_node("Text") as Label3D).text.replace("\n", "").replace(" ", "")
		if not sign_words.has(text):
			not_table.append("%s (%s)" % [plate.name, text])
		var m := plate as MeshInstance3D
		var basis := m.global_transform.basis.orthonormalized()
		if m.mesh is QuadMesh and plate.name == &"NoEntryTop":
			pass                          # hung on the rope across the flight (checked below)
		elif m.mesh is QuadMesh:
			plates += 1
			var ahead := basis.z
			var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(
				m.global_position + ahead * 0.05, m.global_position - ahead * 0.02, 1))
			var gap := -1.0 if hit.is_empty() else (m.global_position - (hit.position as Vector3)).dot(ahead)
			if gap < 0.0005 or gap > 0.004:
				off_wall.append("%s %.1f mm" % [plate.name, gap * 1000.0])
		elif m.mesh is BoxMesh:
			var stem := m.get_node("Stem") as MeshInstance3D
			var top := stem.global_position + Vector3.UP * (stem.mesh as BoxMesh).size.y / 2.0
			var up := _space.intersect_ray(PhysicsRayQueryParameters3D.create(stem.global_position, top + Vector3.UP * 0.05, 1))
			if up.is_empty() or absf((up.position as Vector3).y - top.y) > 0.006 or not m.has_node("TextBack"):
				no_stem.append(String(plate.name))
	check(not_table.is_empty(), "every printed sign's words are a sign of the text table", ", ".join(not_table))
	check(plates >= 8 and off_wall.is_empty(), "every sign on a wall is a plate 1-4 mm off it (%d plates)" % plates,
		", ".join(off_wall))
	check(building.has_node("JapaneseSigns/Exit_0") and no_stem.is_empty(),
		"the 非常口 signs hang from the ceiling on a stem and read from both sides", ", ".join(no_stem))
	var rope := building.get_node("JapaneseSigns/NoEntryRope") as MeshInstance3D
	var half := (rope.mesh as BoxMesh).size.x / 2.0
	var ends_in := true
	for side: float in [-1.0, 1.0]:
		var to := rope.global_position + Vector3(side * half, 0, 0)
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(rope.global_position, to, 1))
		ends_in = ends_in and not hit.is_empty() and absf((hit.position as Vector3).x - to.x) > 0.005
	check(ends_in, "the 立入禁止 rope runs into the flight's walls at both ends")
	var high: PackedStringArray = []
	var vacant := 0
	for plate: Node in building.get_node("JapaneseSigns").get_children():
		if String(plate.name).begins_with("Vacant_"):
			vacant += 1
			if (plate as Node3D).global_position.y > 3 * 3.0 - 0.5:
				high.append(String(plate.name))
	check(vacant >= 4 and high.is_empty(), "空室 plates on padlocked doors, none on the story floor or above (%d)" % vacant,
		", ".join(high))
	var notice := building.get_node("LiftNotice") as Node3D
	var hidden_before := not notice.visible
	GameState.set_flag(StoryFlags.LIFT_FIGURE_SEEN)
	await frames(2)
	check(hidden_before and notice.visible, "エレベーター点検中 is taped to the lift gate only after the lobby sighting")
	GameState.set_flag(StoryFlags.LIFT_FIGURE_SEEN, false)


## Graffiti (the Japanese conversion, M5; brief sections 3-4): every decal
## writes a graffiti line of the text table, its texture the decal's shape;
## it sits on a wall at its middle, on bare wall (its box touches the building
## and nothing else); the two hands never mix (Maya's small, the Occupant's big).
func _test_graffiti() -> void:
	const MAYA: Array[String] = ["graffiti.dont_open", "graffiti.run"]
	var decals := _level.get_node("Building/Graffiti").get_children()
	var faults: PackedStringArray = []
	for d: Decal in decals:
		var key := String(d.get_meta(&"text_key", &""))
		var n: Vector3 = d.get_meta(&"wall_normal", Vector3.ZERO)
		if TextTable.kind(key) != "graffiti" or d.texture_albedo == null:
			faults.append("%s: no graffiti line or texture" % d.name)
			continue
		var tex_aspect := float(d.texture_albedo.get_width()) / d.texture_albedo.get_height()
		if absf(tex_aspect / (d.size.x / d.size.z) - 1.0) > 0.03:
			faults.append("%s: texture %.2f vs decal %.2f" % [d.name, tex_aspect, d.size.x / d.size.z])
		var projects := -d.global_transform.basis.y.normalized()
		if projects.dot(-n) < 0.999:
			faults.append("%s: projects %s, not into its wall" % [d.name, projects])
		# The wall is flat under all of it (a niche in the lining would swallow
		# part of the writing): 15 points across it lie on the decal's plane.
		var across := d.global_transform.basis.x.normalized()
		var down := d.global_transform.basis.z.normalized()
		var off_plane := 0
		for i in 5:
			for j in 3:
				var at := d.global_position + across * d.size.x * (i / 4.0 - 0.5) * 0.92 \
					+ down * d.size.z * (j / 2.0 - 0.5) * 0.9
				var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(at + n * 0.05, at - n * 0.05, 1))
				if hit.is_empty() or absf(((hit.position as Vector3) - d.global_position).dot(n)) > 0.01:
					off_plane += 1
		if off_plane > 0:
			faults.append("%s: %d of 15 points off its wall" % [d.name, off_plane])
		var box := BoxShape3D.new()
		box.size = d.size
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = box
		query.transform = d.global_transform.orthonormalized()
		query.collision_mask = 1
		for touch: Dictionary in _space.intersect_shape(query, 16):
			if (touch.collider as Node).name != &"Building":
				faults.append("%s: paints %s" % [d.name, (touch.collider as Node).name])
		var small := key in MAYA
		if small != (d.size.x <= 0.401) or (not small and d.size.x < 0.55):
			faults.append("%s: %s's writing %.2f m wide" % [d.name, "Maya" if small else "the Occupant", d.size.x])
	check(decals.size() == 8 and faults.is_empty(),
		"the graffiti: %d decals on bare wall, in the text table's words, Maya's small and the Occupant's big" % decals.size(),
		"; ".join(faults.slice(0, 6)))


# --- Scare detailing (owner, 18 Dec 2026) ---------------------------------------------
# "more detailing on the textures and lighting can be added to make it
# scarier": tools/greybox/gen_building.py "Scare detailing". On the 3F and 4F
# (storeys 2 and 3), never inside 307, nothing new on the 4th floor.

## Water damage (STAINS; tools/textures/make_stains.py). Every stain is a
## decal of a stain texture, its texture the decal's shape, projecting into
## its surface; it lies on flat bare masonry (15 points across it lie on the
## building's own surface, in its plane); its box is thin (2 cm at most) and
## holds nothing but the building: no collider, and nothing drawn (a fitting,
## a picture, a pipe, a sign would be painted with it). Where the water comes
## from: 203's and 303's kitchens each have a stain on the ceiling and one
## running down the riser's wall, within a metre of the riser; 303 has the
## most of the flats, 305 some; the corridor by 307 some.
func _test_water_stains() -> void:
	var shell := _level.get_node("Building/Geometry/Building")
	var stains := _level.get_node("Building/Stains").get_children()
	var drawn := _drawn_boxes()
	var faults: PackedStringArray = []
	var zones := {}
	var by_riser := {}
	for d: Decal in stains:
		var n: Vector3 = d.get_meta(&"surface_normal", Vector3.ZERO)
		var at := d.global_position
		var tex := d.texture_albedo
		if tex == null or not tex.resource_path.begins_with("res://assets/textures/stains/"):
			faults.append("%s: not a stain texture" % d.name)
			continue
		if absf(float(tex.get_width()) / tex.get_height() / (d.size.x / d.size.z) - 1.0) > 0.03:
			faults.append("%s: texture %.2f vs decal %.2f" % [d.name, float(tex.get_width()) / tex.get_height(), d.size.x / d.size.z])
		if (-d.global_transform.basis.y.normalized()).dot(-n) < 0.999:
			faults.append("%s: does not project into its surface" % d.name)
		if d.size.y > 0.0201:
			faults.append("%s: its box is %.3f m deep" % [d.name, d.size.y])
		if at.y < 6.0 or at.y > 9.0 + 2.8 + 0.001 or (at.y > 9.0 and at.x > 21.0 and at.x < 27.0 and at.z > 0.2 and at.z < 8.2):
			faults.append("%s: not on the 3F or 4F, or inside 307 (%s)" % [d.name, _round(at)])
		# Flat bare masonry under all of it.
		var across := d.global_transform.basis.x.normalized()
		var down := d.global_transform.basis.z.normalized()
		var off_surface := 0
		for i in 5:
			for j in 3:
				var p := at + across * d.size.x * (i / 4.0 - 0.5) * 0.92 + down * d.size.z * (j / 2.0 - 0.5) * 0.9
				var query := PhysicsRayQueryParameters3D.create(p + n * 0.05, p - n * 0.05, 1)
				query.exclude = [_player.get_rid()]
				var hit := _space.intersect_ray(query)
				if hit.is_empty() or hit.collider != shell or absf(((hit.position as Vector3) - at).dot(n)) > 0.005:
					off_surface += 1
		if off_surface > 0:
			faults.append("%s: %d of 15 points off bare masonry" % [d.name, off_surface])
		# Nothing in its box but the building: no collider...
		var box := BoxShape3D.new()
		box.size = d.size
		var shape_query := PhysicsShapeQueryParameters3D.new()
		shape_query.shape = box
		shape_query.transform = d.global_transform.orthonormalized()
		shape_query.collision_mask = 1
		for touch: Dictionary in _space.intersect_shape(shape_query, 16):
			if touch.collider != shell:
				faults.append("%s: its box holds %s" % [d.name, (touch.collider as Node).name])
		# ...and nothing drawn, but the drips that hang from a stain (their
		# wet bead and the drop swelling on it: the stain's own water).
		var drips := _level.get_node_or_null("Building/Drips")
		for thing: Node in _drawn_in(d, drawn):
			if drips and drips.is_ancestor_of(thing):
				continue
			faults.append("%s: would paint %s" % [d.name, _level.get_path_to(thing)])
		var zone := _stain_zone(at)
		zones[zone] = int(zones.get(zone, 0)) + 1
		# By the riser: on the kitchen ceiling, or down its wall (the corridor wall, facing south).
		for flat: String in ["203", "303"]:
			var riser := _level.get_node_or_null("Building/Flats/Flat%s/Built/PipeRiser" % flat) as Node3D
			if riser == null or absf(at.y - riser.global_position.y) > 1.5 or absf(at.x - riser.global_position.x) > 1.0:
				continue
			if n.y < -0.5 and at.z < riser.global_position.z + 1.2:
				by_riser[flat + " ceiling"] = true
			elif n.z > 0.5 and absf(at.z - 0.2) < 0.01:
				by_riser[flat + " wall"] = true
	check(faults.is_empty() and stains.size() >= 20,
		"%d water stains, each on flat bare masonry, its box 2 cm deep and holding nothing but the building, on the 3F and 4F only"
		% stains.size(), "; ".join(faults.slice(0, 6)))
	check(by_riser.size() == 4, "203's and 303's kitchens: a stain on the ceiling and one down the wall, by the riser (%s)"
		% ", ".join(by_riser.keys()))
	var in_303 := int(zones.get("303", 0))
	var in_305 := int(zones.get("305", 0))
	check(in_303 >= int(zones.get("203", 0)) and in_303 > in_305 and in_305 >= 1 and int(zones.get("corridor by 307", 0)) >= 2,
		"the worst in 303, some in 203 and 305, some in the corridor by 307 (%s)" % str(zones))


## Where a stain is, for the counts above.
func _stain_zone(at: Vector3) -> String:
	var storey := floori(at.y / 3.0)
	if at.z > 0.19 and at.x > 9.19 and at.x < 15.01:
		return "%d03" % storey
	if at.z > 0.19 and at.x > 15.19 and at.x < 20.81:
		return "%d05" % storey
	if at.x < 3.01:
		return "stairs"
	return "corridor by 307" if storey == 3 and at.x > 20.0 else "corridor"


## Every drawn thing in the level but the building's shell: [its world box, it].
## A CSG solid is taken by its parts (a flat's Built body is a platform, a
## pipe, a screen: its whole box would cover the room).
func _drawn_boxes() -> Array:
	var shell := _level.get_node("Building/Geometry/Building")
	var out := []
	for node: Node in _level.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		if not g.is_visible_in_tree() or g == shell or shell.is_ancestor_of(g) or g is GPUParticles3D or g is CPUParticles3D:
			continue
		if g is CSGShape3D and (g is CSGCombiner3D or (g as CSGShape3D).operation != CSGShape3D.OPERATION_UNION):
			continue
		out.append([g.global_transform * g.get_aabb(), g])
	return out


## What of `drawn` reaches into the decal's box: a mesh by its triangles (a
## fan's blades hang well under the ceiling its canopy is on), anything else
## by its box, turned into the decal's frame.
func _drawn_in(d: Decal, drawn: Array) -> Array[Node]:
	var half := d.size / 2.0 - Vector3.ONE * 0.001
	var inside := AABB(-half, half * 2.0)
	var frame := d.global_transform.orthonormalized()
	var world := frame * AABB(-d.size / 2.0, d.size)
	var found: Array[Node] = []
	for entry: Array in drawn:
		var box: AABB = entry[0]
		if not box.intersects(world):
			continue
		var thing: GeometryInstance3D = entry[1]
		if thing is MeshInstance3D and (thing as MeshInstance3D).mesh != null:
			var to_local := frame.affine_inverse() * thing.global_transform
			var faces := (thing as MeshInstance3D).mesh.get_faces()
			for t in range(0, faces.size(), 3):
				var tri := AABB(to_local * faces[t], Vector3.ZERO).expand(to_local * faces[t + 1]).expand(to_local * faces[t + 2])
				if tri.intersects(inside):
					found.append(thing)
					break
			continue
		var local := AABB()
		for k in 8:
			var p := frame.affine_inverse() * box.get_endpoint(k)
			local = AABB(p, Vector3.ZERO) if k == 0 else local.expand(p)
		if local.intersects(inside):
			found.append(thing)
	return found


## The 非常口 exit lights (EXIT_SIGNS; props/lights/exit_sign.gd), one at every
## stair head over the way to the flights: each hangs on a stem that reaches
## the ceiling, reads from both sides in the text table's words, and glows.
## On the mains and its own battery: lit, and still lit when the power is
## cut or the generator runs, each (but the 4th floor's) with a faint green
## pool under it (a spot straight down, no shadows, short, reaching the
## floor), none of them among the lamps the story switches (Lights,
## Emergency); one, the 4F's, failing and buzzing.
func _test_exit_signs() -> void:
	var faults: PackedStringArray = []
	var pools := 0
	var failing: PackedStringArray = []
	for n in range(-1, 5):
		var sign := _level.get_node_or_null("Building/JapaneseSigns/Exit_%s" % ("B" if n < 0 else str(n))) as ExitSign
		if sign == null:
			faults.append("storey %d: no exit sign" % n)
			continue
		var floor_y := n * 3.0
		if sign.global_position.distance_to(Vector3(0.8, floor_y + 2.7, -1.45)) > 0.01:
			faults.append("%s: at %s, not over the stair head" % [sign.name, _round(sign.global_position)])
		var stem := sign.get_node("Stem") as MeshInstance3D
		var top := stem.global_position + Vector3.UP * (stem.mesh as BoxMesh).size.y / 2.0
		var up := _space.intersect_ray(PhysicsRayQueryParameters3D.create(stem.global_position, top + Vector3.UP * 0.05, 1))
		if up.is_empty() or absf((up.position as Vector3).y - top.y) > 0.006:
			faults.append("%s: its stem does not reach the ceiling" % sign.name)
		for face: String in ["Face", "FaceBack"]:
			var words := sign.get_node_or_null(face + "/Text") as Label3D
			var mesh := sign.get_node(face) as MeshInstance3D
			var glass := mesh.material_override as StandardMaterial3D
			if words == null or words.text != TextTable.ja("sign.emergency_exit") or not words.shaded:
				faults.append("%s: %s does not read 非常口" % [sign.name, face])
			if glass == null or not glass.emission_enabled or glass.emission_energy_multiplier <= 0.0 or glass != sign.face_material:
				faults.append("%s: %s does not glow with the other face" % [sign.name, face])
		if (sign.get_node("Face") as Node3D).global_basis.z.dot((sign.get_node("FaceBack") as Node3D).global_basis.z) > -0.99:
			faults.append("%s: its faces do not look both ways" % sign.name)
		var light := sign.light as PoweredLight
		if n == 4:
			if light != null or not sign.find_children("*", "Light3D", true, false).is_empty():
				faults.append("Exit_4: a light on the 4th floor")
			continue
		var spot := sign.light as SpotLight3D
		if light == null or spot == null:
			faults.append("%s: no light" % sign.name)
			continue
		var below := spot.global_position.y - floor_y
		if spot.global_basis.z.dot(Vector3.UP) < 0.99 or spot.shadow_enabled or spot.spot_range > 3.5 or spot.spot_range < below + 0.2 \
				or spot.light_color.g < 0.9 or spot.light_color.r > 0.5:
			faults.append("%s: its light is not a short green pool straight down (range %.1f, %.2f m over the floor)"
				% [sign.name, spot.spot_range, below])
		# Mains and battery: the power cut does not put it out (a failing one
		# may be in a dark blink: it is its power that is checked).
		var lit := light.is_powered and light.should_be_lit()
		_power_cut_for([light], true)
		lit = lit and light.is_powered and light.should_be_lit()
		_power_cut_for([light], false)
		if not lit or not light.power_out_flag.is_empty() or light.battery or light.dead or light.on_generator:
			faults.append("%s: goes out with the power" % sign.name)
		if _level.get_node("Building/Lights").is_ancestor_of(light) or _level.get_node("Building/Emergency").is_ancestor_of(light):
			faults.append("%s: among the lamps the story switches" % sign.name)
		pools += 1
		if light.flicker:
			failing.append(String(sign.name))
			if light.buzz_sound == null:
				faults.append("%s: flickers without a buzz" % sign.name)
	check(faults.is_empty() and pools == 5,
		"the 非常口 exit lights hang at every stair head, read from both sides, glow, and stay lit through the power cut, a green pool under each but the 4th floor's (%d)"
		% pools, "; ".join(faults.slice(0, 6)))
	check(failing == PackedStringArray(["Exit_3"]), "one exit light is failing: the 4F's (%s)" % ", ".join(failing))


## The 屋内消火栓 hydrant cabinets (HYDRANTS; props/lights/fire_hydrant.gd) on
## the 3F and 4F, one over the other by the stairs: each stands on the floor
## 2 cm off the corridor's wall, its collider its cabinet, not in a door's
## recess nor in front of a door, far from 307, the corridor at least 0.9 m
## wide past it (rays across, among the linings and the clutter); 消火栓 on
## it in the text table's words; its red lamp over it at 1.6 to 2.45 m, on
## the mains: the lens goes dark with its light when the power is cut, and
## comes back with the generator.
func _test_fire_hydrants() -> void:
	var hydrants := _level.get_node("Building/Hydrants").get_children()
	var faults: PackedStringArray = []
	var storeys: Array[int] = []
	var door_307 := (_level.get_node("Building/Doors/Door_307") as Node3D).global_position
	for h: FireHydrant in hydrants:
		var floor_y := roundf(h.global_position.y / 3.0) * 3.0
		storeys.append(roundi(floor_y / 3.0))
		var cabinet := h.get_node("Cabinet") as MeshInstance3D
		var box := cabinet.global_transform * cabinet.get_aabb()
		var out := h.global_basis.z
		var behind := _hit(cabinet.global_position, -out)
		var gap := (cabinet.global_position - behind).dot(out) - (cabinet.mesh as BoxMesh).size.z / 2.0
		if absf(gap - 0.02) > 0.003 or absf(box.position.y - floor_y) > 0.003:
			faults.append("%s: %.3f m off the wall, its foot %.3f m over the floor" % [h.name, gap, box.position.y - floor_y])
		var x0 := box.position.x
		var x1 := box.end.x
		for door_x in DOOR_XS:
			if x1 > door_x - LINING_ALCOVE and x0 < door_x + 1.0 + LINING_ALCOVE:
				faults.append("%s: in the recess of the door at x %.0f" % [h.name, door_x])
		if h.global_position.distance_to(door_307) < 5.0 or (floor_y > 8.0 and x1 > 20.5):
			faults.append("%s: by 307" % h.name)
		# The way past it.
		var front := box.end.z if out.z > 0.0 else box.position.z
		var narrowest := INF
		for i in 5:
			for height: float in [0.1, 0.5, 0.9, 1.3]:
				var from := Vector3(lerpf(x0 + 0.02, x1 - 0.02, i / 4.0), floor_y + height, front + out.z * 0.005)
				var query := PhysicsRayQueryParameters3D.create(from, from + out * 1.6, 1)
				query.exclude = [_player.get_rid()]
				var hit := _space.intersect_ray(query)
				narrowest = minf(narrowest, 1.6 if hit.is_empty() else from.distance_to(hit.position))
		if narrowest < 0.9:
			faults.append("%s: the corridor %.2f m wide past it" % [h.name, narrowest])
		var words := h.get_node("Text") as Label3D
		if words.text != TextTable.ja("sign.fire_hydrant") or not words.shaded:
			faults.append("%s: does not read 消火栓" % h.name)
		var light := h.light as PoweredLight
		var glass := h.lamp.material_override as StandardMaterial3D
		var lamp_up := h.lamp.global_position.y - floor_y
		if light == null or light.lit_mesh != h.lamp or light.battery or light.dead or not light.on_generator \
				or light.power_out_flag != StoryFlags.POWER_OUT or light.light_color.r < 0.9 or light.light_color.g > 0.2:
			faults.append("%s: its lamp is not a red mains lamp wired to its lens" % h.name)
			continue
		if lamp_up < 1.6 or lamp_up > 2.45 or light.global_position.distance_to(h.lamp.global_position) > 0.12:
			faults.append("%s: its lamp %.2f m up, its light %.2f m from it" % [h.name, lamp_up,
				light.global_position.distance_to(h.lamp.global_position)])
		if (h.light as OmniLight3D).omni_range > floor_y + 2.8 - light.global_position.y + 0.15:
			faults.append("%s: its light reaches through the ceiling" % h.name)
		var lit := light.visible and glass.emission_energy_multiplier > 0.0
		_power_cut_for([light], true)
		var dark := not light.visible and glass.emission_energy_multiplier == 0.0
		_power_cut_for([light], false)
		var back := light.visible and glass.emission_energy_multiplier > 0.0
		if not (lit and dark and back):
			faults.append("%s: lit %s, dark in the power cut %s, lit again %s" % [h.name, lit, dark, back])
	storeys.sort()
	check(storeys == [2, 3] and faults.is_empty(),
		"a red 消火栓 cabinet by the stairs on the 3F and 4F, 2 cm off the wall, clear of the doors and of 307, the corridor 0.9 m or more past it, its red lamp dark in the power cut",
		"; ".join(faults.slice(0, 6)))


## The lighting pass (YARD_LAMP): the neighbours' floodlight on its pole in
## the side yard, outside the building, aimed through the 4F corridor's end
## window, its cone narrow enough that no other floor's end window is in it,
## its shadows on (the wall keeps it out but for the window); its light falls
## on the corridor's floor inside; its glass glows. Not the building's: no
## power cut puts it out. Out of reach: visual only, nothing to collide with.
## The drips (owner, 18 Dec 2026: "water droplets wherever applicable ... with
## a subtle drop sound"): old leaks under the stains, dripping from the start,
## quietly; a drop falls clear to the floor (or into the vessel under it),
## never through anything.
const DRIP_VESSELS := {"Bucket203": "DripBucket", "Clay203": "DripClay", "FloorPot203": "FloorPot", "FloorPan203": "FloorPan"}


func _test_drips() -> void:
	var drips := _level.get_node_or_null("Building/Drips")
	var all: Array[CeilingDrip] = []
	if drips:
		for node: Node in drips.get_children():
			if node is CeilingDrip:
				all.append(node as CeilingDrip)
	check(drips != null and all.size() == drips.get_child_count() and all.size() >= 8,
		"old leaks drip upstairs (%d drips)" % all.size())
	var stains: Array[Decal] = []
	for node: Node in _level.get_node("Building/Stains").find_children("*", "Decal", true, false):
		stains.append(node as Decal)
	await seconds(8.0)
	var bad: PackedStringArray = []
	for drip in all:
		var at := drip.global_position
		var top := at.y + drip.ceiling
		if not drip.running or not drip.visible or drip.drops < 1:
			bad.append("%s is not dripping (%d drops)" % [drip.name, drip.drops])
		if drip.drip_sound == null or drip.drip_volume_db > -12.0 or drip.drip_max_distance > 8.0:
			bad.append("%s: no sound, or not quiet" % drip.name)
		var under := false
		for stain in stains:
			var local := stain.global_transform.affine_inverse() * Vector3(at.x, top, at.z)
			if absf(local.x) < stain.size.x * 0.5 and absf(local.z) < stain.size.z * 0.5 and absf(local.y) < stain.size.y \
					and stain.global_basis.y.dot(Vector3.DOWN) > 0.9:
				under = true
		if not under:
			bad.append("%s is under no stain" % drip.name)
		# The ceiling is there, at its height.
		var up := PhysicsRayQueryParameters3D.create(Vector3(at.x, top - 0.3, at.z), Vector3(at.x, top + 0.3, at.z), 1)
		var hit_up := _space.intersect_ray(up)
		if hit_up.is_empty() or absf((hit_up.position as Vector3).y - top) > 0.01:
			bad.append("%s: no ceiling %.3f over it" % [drip.name, top])
		# The fall: clear to its floor, or into its vessel.
		var down := PhysicsRayQueryParameters3D.create(Vector3(at.x, top - 0.01, at.z), Vector3(at.x, at.y - 0.3, at.z), 1)
		var hit := _space.intersect_ray(down)
		var hit_y: float = (hit.position as Vector3).y if not hit.is_empty() else -INF
		if DRIP_VESSELS.has(drip.name):
			var vessel := _level.get_node_or_null("Building/Flats/Flat203/Furniture/" + String(DRIP_VESSELS[drip.name]))
			var holder: Node = hit.get("collider") as Node if not hit.is_empty() else null
			var into := vessel != null and holder != null and (holder == vessel or vessel.is_ancestor_of(holder))
			if not into or hit_y < at.y - 0.3 or hit_y > at.y + 0.4 or drip.puddle_radius > 0.0:
				bad.append("%s does not fall into %s (hit %s at %.3f, lands %.3f)" % [drip.name, DRIP_VESSELS[drip.name],
					holder.name if holder else "nothing", hit_y, at.y])
		elif hit.is_empty() or absf(hit_y - at.y) > 0.01 or drip.puddle_radius <= 0.0:
			bad.append("%s: its fall is not clear to the floor (hit %.3f, floor %.3f)" % [drip.name, hit_y, at.y])
	check(bad.is_empty(), "each drips quietly from under a ceiling stain, clear to the floor or into the vessel put under it",
		"; ".join(bad))


func _test_neighbour_lamp() -> void:
	var lamp := _level.get_node("Building/YardLamp")
	var light := lamp.get_node("Light") as SpotLight3D
	var faults: PackedStringArray = []
	var at := light.global_position
	var ahead := -light.global_basis.z
	if at.x < 27.2 + 1.0 or light.get_script() != null or not light.shadow_enabled:
		faults.append("not a shadowed lamp outside the building, of its own power")
	# Its axis through the 4F window (x 27.1, y 9.9..11.1, z -1.4..-0.2), and no other floor's in its cone.
	var through := at + ahead * ((27.1 - at.x) / ahead.x)
	if through.y < 9.9 or through.y > 11.1 or through.z < -1.4 or through.z > -0.2:
		faults.append("its axis meets the end wall at %s, not the 4F window" % _round(through))
	for storey in [2, 4]:
		var other := Vector3(27.1, storey * 3.0 + 1.5, -0.8)
		if rad_to_deg(ahead.angle_to(other - at)) < light.spot_angle + 2.0:
			faults.append("the %dF end window is in its cone" % (storey + 1))
	var inside := through + ahead * 0.3                 # past the glass
	var query := PhysicsRayQueryParameters3D.create(inside, at + ahead * light.spot_range, 1)
	query.exclude = [_player.get_rid()]
	var hit := _space.intersect_ray(query)
	if hit.is_empty() or (hit.position as Vector3).x > 27.0 or absf((hit.position as Vector3).y - 9.0) > 0.01 \
			or at.distance_to(hit.position) > light.spot_range * 0.8:
		faults.append("its light does not fall on the 4F corridor's floor (%s)" % ("nothing" if hit.is_empty() else _round(hit.position)))
	var glass := lamp.get_node("Head/Glass") as MeshInstance3D
	var lens := glass.mesh.surface_get_material(0) as StandardMaterial3D
	if lens == null or not lens.emission_enabled:
		faults.append("its glass does not glow")
	for mesh: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_in_group(&"visual_only"):
			faults.append("%s: not visual only" % mesh.name)
	check(faults.is_empty() and lamp.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"the neighbours' floodlight shines through the 4F corridor's end window only, a cold shaft down its floor, burning through the power cut",
		"; ".join(faults))


## The power cut for these lamps only (the story's flag is not set: doors
## that open on it would stay open for the tests after this one).
func _power_cut_for(lights: Array, cut: bool) -> void:
	if cut:
		GameState._flags[StoryFlags.POWER_OUT] = true
	else:
		GameState._flags.erase(StoryFlags.POWER_OUT)
	for light: PoweredLight in lights:
		light._on_flag_changed(StoryFlags.POWER_OUT, cut)


## The lobby of a Japanese block (M5): the letterboxes, the shoe cabinet and
## the umbrella stand stand against its west wall (the clutter rules check
## them with the rest); the noticeboard hangs on that wall, its back 1 mm off
## it, its papers 1 mm off the felt, each printed one in the text table's words.
func _test_lobby_of_a_japanese_block() -> void:
	var clutter := _level.get_node("Building/Clutter")
	var against_wall: PackedStringArray = []
	for piece: String in ["G_Mailboxes", "G_ShoeCabinet", "G_Umbrellas"]:
		var node := clutter.get_node_or_null(piece) as Node3D
		if node == null:
			against_wall.append("%s missing" % piece)
			continue
		var box := _visual_aabb(node)
		if absf(box.position.x - 0.02) > 0.004 or box.position.y < -0.001 or box.position.y > 0.003:
			against_wall.append("%s: x %.3f, bottom %.3f" % [piece, box.position.x, box.position.y])
	check(against_wall.is_empty(), "the lobby's letterboxes, shoe cabinet and umbrella stand stand 2 cm off its west wall",
		", ".join(against_wall))
	var board := _level.get_node("Building/Noticeboard") as Node3D
	var faults: PackedStringArray = []
	var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(board.global_position + Vector3(0.05, 0, 0),
		board.global_position - Vector3(0.02, 0, 0), 1))
	if hit.is_empty() or absf(board.global_position.x - (hit.position as Vector3).x - 0.001) > 0.0005:
		faults.append("the board is not 1 mm off the wall")
	for paper: Node in board.get_children():
		if not paper is MeshInstance3D:
			continue
		var m := paper as MeshInstance3D
		if absf(m.position.z - 0.02) > 0.0001:
			faults.append("%s %.4f off the board's back" % [paper.name, m.position.z])
		if m.has_node("Text"):
			var key := String(m.get_meta(&"text_key", &""))
			if TextTable.kind(key) != "sign" or (m.get_node("Text") as Label3D).text.replace("\n", "") != TextTable.ja(key):
				faults.append("%s: not the table's %s" % [paper.name, key])
	check(faults.is_empty() and board.get_child_count() >= 3,
		"the noticeboard hangs on the lobby wall, its papers on the felt in the text table's words", "; ".join(faults))


## The numbers (owner, 23 Dec 2026: "the text written on the elevator and the
## doors to each room ... need to improved it does not go well"): an enamel
## plate over every flat's door with its painted number, one storey's by the
## lift on each floor, screwed flat to the wall; and the storey's mark in worn
## paint by the stairs.
func _test_number_plates() -> void:
	var plates := {}
	for plate: NumberPlate in _level.get_node("Building/Signs").find_children("*", "NumberPlate", false, false):
		plates[plate.text] = plate
	var faults: PackedStringArray = []
	var doors := 0
	for door: Node in _level.get_node("Building/Doors").get_children():
		var number := String(door.name).trim_prefix("Door_").replace("G-", "0").to_int()
		if number == 0 or number % 100 > 8:
			continue
		doors += 1
		var shown := str(number + 100)
		var plate: NumberPlate = plates.get(shown)
		var at := (door as Node3D).global_position
		if plate == null or absf(plate.global_position.x - at.x) > 1.05 or plate.global_position.y - at.y < 2.1 \
				or plate.global_position.y - at.y > 2.6 or absf(plate.global_position.z - at.z) > 0.3:
			faults.append("%s has no %s over it" % [door.name, shown])
	for floor_name: String in NumberPlate.FLOORS.slice(0, 5):
		if not plates.has(floor_name):
			faults.append("no %s by the lift" % floor_name)
	for words: String in plates:
		var plate: NumberPlate = plates[words]
		var out := plate.global_basis.z
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(plate.global_position + out * 0.05,
			plate.global_position - out * 0.02, 1))
		var off := 9.0 if hit.is_empty() else (plate.global_position - (hit.position as Vector3)).dot(out)
		if NumberPlate.cell(words).size == Vector2.ZERO or plate.mesh == null:
			faults.append("%s is not on the atlas" % words)
		if absf(off) > 0.002:
			faults.append("%s is %.1f mm off its wall" % [words, off * 1000.0])
	check(doors >= 36 and faults.is_empty(), "an enamel plate over each of %d doors and a storey's by the lift on every floor, flat on the wall"
		% doors, "; ".join(faults.slice(0, 8)))
	var marks := _level.get_node("Building/FloorPaint").get_children()
	check(marks.size() >= 5 and marks.all(func(d: Node) -> bool:
			return d is Decal and (d as Decal).texture_albedo != null and is_equal_approx((d as Decal).size.x, (d as Decal).size.z)),
		"and each storey's mark in worn paint by the stairs (%d)" % marks.size())


## The clues (owner, 23 Dec 2026: "leave some clues here and there in the
## building for the player to find it"): on a wall, at a height to be read,
## nothing in front, in ink, by hand, every character drawn; they can be taken
## down; and the English is there for the HUD.
const NOTES: Array[String] = ["NotePortrait", "NoteShadow", "NoteRelay", "NoteFuse", "NoteDuct", "NoteQuiet", "NoteDoll", "NotePower"]

func _test_paper_notes() -> void:
	var faults: PackedStringArray = []
	for note_name in NOTES:
		var note := _level.get_node_or_null("Building/Investigation/Notes/" + note_name) as PaperNote
		if note == null:
			faults.append(note_name + " is missing")
			continue
		var out := note.global_basis.z
		var at := note.global_position
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out * 0.05, at - out * 0.03, 1))
		if hit.is_empty() or absf((at - (hit.position as Vector3)).dot(out)) > 0.004:
			faults.append("%s is not on its wall" % note_name)
		if not _space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out * 0.01, at + out * 0.55, 1)).is_empty():
			faults.append("%s has something in front of it" % note_name)
		var words := note.find_children("Words", "Label3D", true, false)
		if words.is_empty() or (words[0] as Label3D).font != NotePaper.HAND \
				or not TextTable.missing_chars(NotePaper.HAND, (words[0] as Label3D).text).is_empty():
			faults.append("%s is not written, or not wholly" % note_name)
		else:
			var written := words[0] as Label3D
			var on_sheet := written.transform * written.get_aabb()     # the sheet's middle is the origin
			var sheet := Rect2(-NotePaper.SIZE / 2.0, NotePaper.SIZE).grow(-0.004)
			if on_sheet.size.x < 0.03 or not sheet.encloses(Rect2(on_sheet.position.x, on_sheet.position.y, on_sheet.size.x, on_sheet.size.y)):
				faults.append("%s: its words run off the paper (%s)" % [note_name, on_sheet])
		if TextTable.en(String(note.item.text_keys[0])).is_empty():
			faults.append("%s has no English" % note_name)
	check(faults.is_empty(), "%d notes hang where they can be read, written by hand, nothing in front" % NOTES.size(), "; ".join(faults))


## The ducts (owner, 23 Dec 2026: "introduce some vents"); the playthrough
## crawls them. Here: what covers them is where the hole is, a shut hatch
## carries him, a bolted grating does not come off, and each opening is a hole.
func _test_vents() -> void:
	var vents := _level.get_node("Building/Vents")
	var through := func(at: Vector3, to: Vector3) -> bool:
		return _space.intersect_ray(PhysicsRayQueryParameters3D.create(at, to, 1)).is_empty()
	var faults: PackedStringArray = []
	for vent: Vent in vents.get_children():
		if vent.kind == Vent.Kind.LOUVRE:
			continue
		var middle := vent.global_position + vent.global_basis.z * 0.43 if vent.kind == Vent.Kind.HATCH \
				else vent.global_position + Vector3.UP * 0.36
		var out := Vector3.UP if vent.kind == Vent.Kind.HATCH else vent.global_basis.z
		if through.call(middle + out * 0.4, middle - out * 0.4):
			faults.append("%s covers nothing" % vent.name)
		if vent.bolted:
			vent.use.interact(_player)
			await frames(2)
			if vent.is_open:
				faults.append("%s is bolted and came off" % vent.name)
		vent.open(true)
		await frames(3)
		if not through.call(middle + out * 0.4, middle - out * 0.4):
			faults.append("%s: no way through once it is off" % vent.name)
	check(vents.get_child_count() == 5 and faults.is_empty(), "five vents: shut, each covers its hole; bolted, it stays; off, there is a way through",
		"; ".join(faults))
	var store := _level.get_node("Building/Store306/StairFuse") as Node3D
	check((_level.get_node("Building/Doors/Door_206") as Door).padlocked and store.global_position.x > 18.3 and store.global_position.x < 21.4,
		"the spare fuse is in the store whose door never opens")


## Every sign of the text table (but the shop names, which are a pool) is
## readable somewhere in the level, the building's or the street's.
func _test_every_sign_is_placed() -> void:
	var written := ""
	for label: Node in _level.find_children("*", "Label3D", true, false):
		written += "|" + (label as Label3D).text.replace("\n", "").replace(" ", "")
	var missing: PackedStringArray = []
	for key: String in TextTable.keys():
		if TextTable.kind(key) == "sign" and not key.begins_with("sign.shop."):
			if not written.contains(TextTable.ja(key).replace(" ", "")):
				missing.append("%s (%s)" % [key, TextTable.ja(key)])
	check(missing.is_empty(), "every sign of the text table is in the level", ", ".join(missing))


## Street windows (owner, 3 Dec 2026: from the yard, the ground-floor windows
## of G-3, G-5 and the rest looked into the empty shell behind the facade; above
## the ground floor the shell had no floors, so a window looked into a hollow
## up to the roof). Every opening has a window unit (frame, glazed shutters,
## grill, sill, sunshade); every window looks into a closed room, its own bay
## from floor to ceiling (rays in every direction from just inside it stop at
## that bay's walls, floor or ceiling); the flats nobody enters have curtains
## drawn, and the lobby, the flats the player enters and the lit flats have none.
func _test_street_windows() -> void:
	const ROOMS := ["0:0", "1:1", "2:1", "3:1", "3:2", "3:3"]    # lobby, 103, 203, 303, 305, 307
	const LIT := []                                              # The Investigation: no flat is lit
	const BAY_EDGES: Array[float] = [0.0, 9.0, 15.0, 21.0, 27.0]
	var windows := _level.get_node("Building/Windows")
	var units := windows.get_children().filter(
		func(n: Node) -> bool: return n.scene_file_path.ends_with("/Window_Grilled.glb") or n.scene_file_path.ends_with("/Window_Grilled_Broken.glb"))
	var curtains := windows.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Curtain"))
	check(units.size() == 40,
		"every street window is a window: frame, glazed shutters, iron grill, sill and sunshade (%d of 40)" % units.size())
	var open_shell: PackedStringArray = []
	var curtain_wrong: PackedStringArray = []
	var curtained := 0
	var expected := 0
	for unit: Node3D in units:
		var p := unit.global_position
		var n := floori(p.y / 3.0)
		var k := 0
		while k < 3 and p.x >= BAY_EDGES[k + 1]:
			k += 1
		var bay := "%d:%d" % [n, k]
		var where := "storey %d, x %.2f" % [n, p.x]
		var has_curtain := curtains.any(func(c: Node3D) -> bool: return c.global_position.distance_to(p) < 0.01)
		var wants_curtain := (bay not in ROOMS and bay not in LIT) or bay == "3:3"     # 307: owner, 4 Dec 2026
		curtained += 1 if has_curtain else 0
		expected += 1 if wants_curtain else 0
		if has_curtain != wants_curtain:
			curtain_wrong.append("%s: curtain %s" % [where, "where none belongs" if has_curtain else "missing"])
		if bay == "0:0":
			continue    # the lobby: open to the corridor, as built
		var floor_y := n * 3.0
		var from := Vector3(p.x, p.y + 0.6, 8.1)
		for dx: float in [-1.0, 0.0, 1.0]:
			for dy: float in [-1.0, 0.0, 1.0]:
				var hit := _hit_shell(from, Vector3(dx, dy, -1.0).normalized())
				if hit.x < BAY_EDGES[k] - 0.01 or hit.x > BAY_EDGES[k + 1] + 0.01 or hit.y < floor_y - 0.01 \
						or hit.y > floor_y + 2.81 or hit.z < -0.01:     # z 0..0.2: the corridor wall, or the door in it
					open_shell.append("%s looks out to %s" % [where, hit.snapped(Vector3.ONE * 0.01)])
	check(open_shell.is_empty(), "every street window looks into a closed room: its own flat, floor to ceiling",
		"; ".join(open_shell.slice(0, 4)))
	check(curtain_wrong.is_empty() and curtained == expected and curtained >= 24,
		"the windows of the flats nobody enters and 307's bedroom have curtains drawn (%d); none in the lobby or the other flats the player enters"
		% curtained, "; ".join(curtain_wrong.slice(0, 4)))
	_test_307_window()


## The basement hall runs under the back yard, past the north side of the
## envelope the wall shader uses to tell inside faces from outside ones, so its
## north wall was shaded as an outside wall (plinth stone, algae, moss; found
## 2 Dec 2026). Below ground the shader must call nothing outside. (Read from
## its source: a headless run has no renderer to ask.)
## The flooded generator room (owner, 6 Dec 2026: "the generator room need to
## be kinda submerged in water and larger with fog ... footsteps here and
## there"; he chose the long flooded hall; tools/greybox/gen_building.py, "The
## flooded generator room"). Behind the hall's east door: a landing level with
## the hall, five steps down between two walls into water 30 cm deep, and a
## hall 24 x 12 m, 3.8 m high, that runs on 18 m past the building's east wall,
## under the ground. Two rows of four columns; the generator on a dry plinth
## against the far wall, one step up out of the water. The water has no
## collision; the unseen steps keep off the stairs, the plinth and the columns.
## (Its steps are walked by _test_every_flight; its lamps are in FLOOR_LIGHTS.)
const FLOODED := {"x": Vector2(21.2, 45.2), "z": Vector2(-8.0, 4.0), "floor": -4.0, "ceiling": -0.2, "water": 0.3,
	"landing": Vector2(21.2, 22.6), "stairs_z": Vector2(-3.2, -0.8), "plinth": Rect2(40.4, -4.0, 4.8, 4.0),
	"plinth_top": -3.6}
const FLOODED_COLUMNS: Array[Vector2] = [Vector2(27, -5), Vector2(27, 1), Vector2(31, -5), Vector2(31, 1),
	Vector2(35, -5), Vector2(35, 1), Vector2(39, -5), Vector2(39, 1)]


func _test_flooded_generator_room() -> void:
	var x: Vector2 = FLOODED.x
	var z: Vector2 = FLOODED.z
	var floor_y: float = FLOODED.floor
	var ceiling_y: float = FLOODED.ceiling
	# Its shell, measured from the open water at chest height (north of the
	# stairs for the west wall: in front of them the way is open to the door).
	var mid := Vector3(33.2, -2.5, -2.0)
	var found := [_hit_shell(Vector3(33.2, -2.5, -6.2), Vector3.LEFT).x, _hit_shell(mid, Vector3.RIGHT).x,
		_hit_shell(mid, Vector3.FORWARD).z, _hit_shell(mid, Vector3.BACK).z,
		_hit_shell(mid, Vector3.DOWN).y, _hit_shell(mid, Vector3.UP).y]
	var wanted := [x.x, x.y, z.x, z.y, floor_y, ceiling_y]
	var off := 0.0
	for i in wanted.size():
		off = maxf(off, absf(float(found[i]) - float(wanted[i])))
	check(off < 0.005, "the flooded room: %.1f x %.1f m inside, %.1f m from its floor to its ceiling, %.1f m deep under the hall's floor (worst %.3f m off)"
		% [x.y - x.x, z.y - z.x, ceiling_y - floor_y, -3.0 - floor_y, off], "found %s" % [found])
	check(x.y - 27.2 > 15.0, "it runs %.0f m past the building's east wall (x 27.2), under the ground: bigger inside than the building" % (x.y - 27.2))

	# Closed all round: no ray from the water gets out of it.
	var leaks: PackedStringArray = []
	var rays := 0
	for origin: Vector3 in [Vector3(27.0, -3.0, -6.5), Vector3(33.2, -2.0, -2.0), Vector3(40.0, -1.0, 2.5)]:
		for step in 360:
			for tilt: float in [-0.4, 0.0, 0.4]:
				var direction := Vector3(cos(deg_to_rad(step)), tilt, sin(deg_to_rad(step))).normalized()
				var end := _hit(origin, direction)
				rays += 1
				if end.x < x.x - 0.21 or end.x > x.y + 0.21 or end.z < z.x - 0.21 or end.z > z.y + 0.21 \
						or end.y < floor_y - 0.21 or end.y > ceiling_y + 0.21:
					if leaks.size() < 4:
						leaks.append("from %s towards %s" % [_round(origin), _round(direction)])
	check(leaks.is_empty(), "the flooded room is closed all round: no ray gets out (%d rays)" % rays, "; ".join(leaks))

	# The way in: level with the hall behind the door, five steps down
	# between two walls, the lowest two under the water; the plinth dry.
	var water_y := floor_y + float(FLOODED.water)
	var landing := _hit_shell(Vector3(22.0, -2.0, -2.0), Vector3.DOWN).y         # the visible steps, not their ramp
	var treads: Array[float] = []
	for i in 4:
		treads.append(_hit_shell(Vector3(22.75 + 0.3 * i, -2.0, -2.0), Vector3.DOWN).y)
	var plinth := _hit_shell(Vector3(40.75, -2.0, -0.6), Vector3.DOWN).y
	var stair_walls := [_hit_shell(Vector3(23.0, -2.0, -2.0), Vector3.FORWARD).z, _hit_shell(Vector3(23.0, -2.0, -2.0), Vector3.BACK).z]
	check(absf(landing + 3.0) < 0.005 and absf(treads[0] - (-3.2)) < 0.005 and absf(treads[3] - (-3.8)) < 0.005
		and treads[2] > water_y and treads[3] < water_y and absf(plinth - float(FLOODED.plinth_top)) < 0.005 and plinth > water_y
		and absf(float(stair_walls[0]) - FLOODED.stairs_z.x) < 0.005 and absf(float(stair_walls[1]) - FLOODED.stairs_z.y) < 0.005,
		"in from the hall: a landing at its level (%.2f), steps down to %.2f between walls %.1f m apart, into water %.0f cm deep; the plinth %.0f cm above it"
		% [landing, treads[3], float(stair_walls[1]) - float(stair_walls[0]), float(FLOODED.water) * 100.0, (plinth - water_y) * 100.0])

	# Columns: two rows of four, floor to ceiling, solid.
	var standing := 0
	var rounded := 0
	for c in FLOODED_COLUMNS:
		var faces := 0
		for y: float in [floor_y + 0.05, -2.0, ceiling_y - 0.05]:
			faces += 1 if absf(_hit(Vector3(c.x - 1.0, y, c.y), Vector3.RIGHT).x - (c.x - 0.225)) < 0.005 else 0
		standing += 1 if faces == 3 else 0
		var diagonal := Vector3(1, 0, 1).normalized()
		var centre := Vector3(c.x, -2.0, c.y)
		var edge := _hit(centre - diagonal, diagonal)
		if absf(edge.distance_to(centre) - 0.30) < 0.005:
			rounded += 1
	check(standing == FLOODED_COLUMNS.size(), "two rows of four columns, floor to ceiling (%d/%d found)" % [standing, FLOODED_COLUMNS.size()])
	check(rounded == FLOODED_COLUMNS.size(), "all eight column corners are relieved, not knife edges (%d found)" % rounded)

	# Overhead: pipes on brackets along the north wall, a cable tray on rods;
	# out of reach (over 3 m above the floor), so drawn only, and inside the room.
	var overhead := _level.get_node("Building/GenRoomOverhead").get_children()
	var misplaced_overhead: PackedStringArray = []
	for mesh: MeshInstance3D in overhead:
		var box := mesh.global_transform * mesh.get_aabb()
		if not mesh.is_in_group(&"visual_only") or box.position.y < floor_y + 3.0 or box.end.y > ceiling_y + 0.011 				or box.position.x < x.x - 0.011 or box.end.x > x.y + 0.011 or box.position.z < z.x - 0.011 or box.end.z > z.y + 0.011:
			misplaced_overhead.append("%s %s" % [mesh.name, _round(box.position)])
	check(overhead.size() > 10 and misplaced_overhead.is_empty(),
		"overhead pipes, brackets and a cable tray (%d pieces), out of reach over 3 m up, drawn only, wall to wall" % overhead.size(),
		", ".join(misplaced_overhead.slice(0, 4)))
	var cables := _level.get_node("Building/FloodCables") as OverheadCables
	check(cables.loose_span_count() > 0 and cables.lowest_point() > floor_y + 2.1,
		"even the sagging cables clear a standing player")
	var fittings := _level.get_node("Building/FloodBatteries").get_children()
	var seated := 0
	for fitting: Node3D in fittings:
		var out := fitting.global_basis.z
		var wall := _hit(fitting.global_position + out * 0.2, -out)
		if wall.distance_to(fitting.global_position) < 0.005 and _visual_aabb(fitting).position.y > floor_y + 2.2:
			seated += 1
	check(seated == 3, "the emergency pairs sit against the real column faces, above head height")

	# The water: a surface 30 cm over the floor across the whole room, no
	# collision, nothing dry where the unseen steps may land.
	var room := _level.get_node("Building/FloodRoom") as FloodRoom
	var wet := 0
	for i in room.leaks.size():
		var source := room.leaks[i]
		var flange := _level.get_node("Building/GenRoomOverhead/Joint%d" % i) as MeshInstance3D
		if _visual_aabb(flange).grow(0.005).has_point(source) and not room.is_dry(source.x, source.z):
			wet += 1
	check(wet == 3, "drips start under three real flanges and land in open water")
	var water := room.get_node("Water") as MeshInstance3D
	var surface := (water.mesh as PlaneMesh).size
	var solid := room.find_children("*", "CollisionObject3D", true, false)
	var drawn_with := water.get_active_material(0) as ShaderMaterial
	check(drawn_with != null and drawn_with.shader.resource_path == "res://assets/shaders/flood_water.gdshader"
		and water.get_active_material(0) == room.get(&"_material"),
		"the water draws with the flood-water shader, the one its steps' rings are sent to (%s)"
		% (drawn_with.shader.resource_path if drawn_with else "the default material"))
	check(room.global_position.distance_to(Vector3((x.x + x.y) / 2.0, water_y, (z.x + z.y) / 2.0)) < 0.001
		and room.size == Vector2(x.y - x.x, z.y - z.x) and is_equal_approx(room.depth, FLOODED.water)
		and surface.x >= room.size.x and surface.y >= room.size.y and surface.x <= room.size.x + 0.4 and solid.is_empty()
		and water.is_in_group(&"visual_only"),
		"standing water %.0f cm deep over the whole room (its surface %.1f x %.1f m, edges inside the walls), drawn only: he walks on the floor under it"
		% [room.depth * 100.0, surface.x, surface.y])
	var plinth_rect: Rect2 = FLOODED.plinth
	var dry_ok := room.is_dry(22.0, -2.0) and room.is_dry(23.5, -2.0) and room.is_dry(plinth_rect.get_center().x, plinth_rect.get_center().y) \
		and room.is_dry(40.25, -2.0) and FLOODED_COLUMNS.all(func(c: Vector2) -> bool: return room.is_dry(c.x, c.y)) \
		and not room.is_dry(33.2, -2.0) and not room.is_dry(29.0, 3.0) and not room.is_dry(25.0, -6.5)
	check(dry_ok and room.wade_steps.size() == 3 and room.ambience != null,
		"the unseen steps keep off the stairs, the plinth and the columns; three wading steps to splash with, drips and lapping for its sound")

	# The generator on the plinth, room to stand at its valve and its panel.
	var generator := _level.get_node("Building/Investigation/Generator") as GeneratorSet
	var feet := generator.global_position
	var valve := (generator.get_node("Valve") as Node3D).global_position
	var switch := (generator.get_node("Switch") as Node3D).global_position
	var at_valve := Vector2(valve.x - 0.7, valve.z)            # where he stands to open it, 0.3 m capsule
	var at_switch := Vector2(switch.x, switch.z + 0.7)
	var on_plinth := func(p: Vector2) -> bool: return plinth_rect.grow(-0.3).has_point(p)
	check(absf(feet.y - float(FLOODED.plinth_top)) < 0.001 and plinth_rect.grow(-0.5).has_point(Vector2(feet.x - 1.3, feet.z - 0.6))
		and plinth_rect.grow(-0.5).has_point(Vector2(feet.x + 1.3, feet.z + 0.6)) and on_plinth.call(at_valve) and on_plinth.call(at_switch),
		"the generator stands on the dry plinth at the far end, long along the room, with room to stand at its valve and at its panel")
	var cord := generator.get_node("WorkLamp/Cord_Detail") as MeshInstance3D
	var cord_top := cord.global_position.y + (cord.mesh as CylinderMesh).height / 2.0
	check(absf(cord_top - (ceiling_y + 0.01)) < 0.002, "its work lamp hangs on a cord from the ceiling (the cord's top %.3f m, the ceiling %.2f m)" % [cord_top, ceiling_y])

	# Indoors: no rain, no outdoor fog in here; the night's fog volumes stop at the hall.
	var weather := _level.get_node("NightWeather") as NightWeather
	check(weather.is_indoors(Vector3(43.0, -2.4, -2.0)) and weather.is_indoors(Vector3(25.0, -2.4, 3.0)),
		"the whole flooded room counts as indoors (the night ambience and fog), out to its far end")


func _test_basement_is_shaded_inside() -> void:
	var wall := load("res://assets/materials/kit/basement_wall.tres") as ShaderMaterial
	var code := wall.shader.code
	var start := code.find("bool is_outside(")
	var body := code.substr(start, code.find("\n}", start) - start) if start >= 0 else ""
	var rule := RegEx.create_from_string("if\\s*\\(p\\.y\\s*<\\s*ground_y[^)]*\\)\\s*\\{\\s*return false;").search(body)
	var envelope_min: Vector3 = wall.get_shader_parameter(&"envelope_min")
	var north := _level.get_node("Building/Geometry/Building/Basement/HallNorthWall") as CSGBox3D
	var past := envelope_min.z - (north.global_position.z + north.size.z / 2.0)
	check(rule != null and rule.get_start() < body.find("envelope_"),
		"below ground the wall shader shades nothing as an outside face (the hall's north wall stands %.2f m past the envelope)" % past)


# --- Helpers ---------------------------------------------------------------

func _hit(from: Vector3, direction: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 20.0)
	query.exclude = [_player.get_rid()]
	var result := _space.intersect_ray(query)
	return result.position if result else from + direction * 20.0


func _gap(from: Vector3, a: Vector3, b: Vector3) -> float:
	return _hit(from, a).distance_to(_hit(from, b))


## Like _hit, but sees only the building itself (walls, floors, window glass)
## and its doors. Furniture, props and pickups are looked through. The street
## windows are kit pieces in Building/Windows since 3 Dec 2026 (their glass was
## a box of the walls before), and are part of the building.
func _hit_shell(from: Vector3, direction: Vector3) -> Vector3:
	var shell := _level.get_node("Building/Geometry/Building")
	var doors := _level.get_node("Building/Doors")
	var windows := _level.get_node("Building/Windows")
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 20.0)
	var unseen: Array[RID] = [_player.get_rid()]
	for attempt in 24:
		query.exclude = unseen
		var result := _space.intersect_ray(query)
		if result.is_empty():
			break
		var collider: Node = result.collider
		# A door is a wall, never a floor or a ceiling: up and down, look through
		# it (203's broken leaf stands ajar over its front room, its hole's
		# edges level at 1.17 and 1.82 m).
		var door_counts := absf(direction.y) < 0.9 and doors.is_ancestor_of(collider)
		if collider == shell or door_counts or windows.is_ancestor_of(collider):
			return result.position
		unseen.append(result.rid)
	return from + direction * 20.0


func _teleport(position: Vector3, yaw: float) -> void:
	_player.global_position = position
	_player.rotation.y = yaw
	_player.head.rotation.x = 0.0          # level (a story beat may have left him looking down)
	_player.velocity = Vector3.ZERO
	await frames(3)


## No two visible surfaces may share a plane and overlap (z-fighting: the
## flickering strips at edges the player reported in the first building).
func _test_no_z_fighting() -> void:
	var problems := ZFightAudit.run(_level)
	check(problems.is_empty(), "no z-fighting: no overlapping coplanar surfaces (%d found)" % problems.size(),
		"; ".join(problems.slice(0, 4)))


## The owner's playtest list (7 Dec 2026), done 10 Dec 2026.
##  6  through each reachable floor's corridor-end window there is something to
##     see: rays out of it, level and up to 45 degrees either side, meet a wall
##     or a building within 40 m (the side yard's walls, the neighbours' block).
##  9  above the 3rd floor the flight is blocked by real junk lying on its steps
##     (clutter kit pieces, collision their own), and one named proxy.
##  5  203's wet footprints: left and right soles in turn, fresher toward the
##     bedroom, for everyone up to its doorway and the lens after it.
## 13/14  his body is his own model (build_protagonist.py), its camcorder
##     socket kept but nothing in his hand (13 Dec 2026); the Occupant is its
##     own faceless model (build_occupant.py), drawn by its own shader.
func _test_owner_list_10_dec() -> void:
	var space := _level.get_world_3d().direct_space_state
	var void_rays: PackedStringArray = []
	for storey in 4:
		var eye := Vector3(27.35, storey * 3.0 + 1.6, -0.8)          # just outside the end wall's glass
		for degrees: float in [-45.0, -25.0, 0.0, 25.0, 45.0]:
			var dir := Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees)))
			var query := PhysicsRayQueryParameters3D.create(eye, eye + dir * 40.0, 1)
			query.exclude = [_player.get_rid()]
			if space.intersect_ray(query).is_empty():
				void_rays.append("floor %d at %+d deg" % [storey, degrees])
	check(void_rays.is_empty(), "out of every corridor's end window there are walls and buildings, not the void",
		"nothing within 40 m: %s" % ", ".join(void_rays))
	check(not _level.has_node("Building/WindowForest"), "the jacaranda screen is gone (its canopies reached into the building)")

	var debris := _level.get_node("Building/UpperStairDebris")
	var block := _level.get_node("Building/UpperStairBlock") as StaticBody3D
	var bodies := 0
	for piece in debris.get_children():
		bodies += piece.find_children("*", "StaticBody3D", true, false).size()
	check(debris.get_child_count() >= 8 and bodies >= debris.get_child_count() and block.is_in_group(&"collision_proxy")
		and not _level.has_node("Building/UpperStairJunkCollider"),
		"the climb above the 3rd floor: %d pieces of junk on the steps, each with its own collision, one named proxy" % debris.get_child_count())
	# Point 5's footprints, now Matsubara Heights S6's trail (WetFootprints:
	# from 303's door along the corridor into 305, laid for his eyes).
	var trail := WetFootprints.new()
	_level.add_child(trail)
	var marks := _level.get_node("Building/Investigation/Marks")
	var trail_path: Array[Vector3] = []
	for m: String in ["Prints303", "PrintsCorridor303", "PrintsCorridor305", "Prints305"]:
		trail_path.append((marks.get_node(m) as Node3D).global_position)
	trail.lay(trail_path)
	var prints := trail.prints
	var alternate := prints.size() > 8
	var fresher := true
	var to_eye := true
	for i in range(1, prints.size()):
		var a := prints[i - 1].material_override as StandardMaterial3D
		var b := prints[i].material_override as StandardMaterial3D
		alternate = alternate and a.albedo_texture != b.albedo_texture
		fresher = fresher and b.albedo_color.a >= a.albedo_color.a - 0.001
		alternate = alternate and not is_equal_approx(prints[i - 1].global_position.y, prints[i].global_position.y)
	for print in prints:
		to_eye = to_eye and print.layers == 1
	check(alternate and fresher and to_eye and prints.back().global_position.x > 19.0,
		"S6: %d wet prints from 303's door to 305's, left and right in turn, never two in one plane, fresher toward 305, all for his eyes" % prints.size())
	trail.queue_free()

	# 11: doors and windows not all alike.
	var doors := _level.get_node("Building/Doors")
	var variant_problems: PackedStringArray = []
	var broken := doors.get_node("Door_203") as Door
	var leaf_scene := broken.get_node("Hinge/Panel/Mesh").scene_file_path
	var space_now := broken.get_world_3d().direct_space_state
	var through := func(local: Vector3) -> Dictionary:
		var a := broken.panel.global_transform * (local + Vector3(-0.2, 0, 0))
		var b := broken.panel.global_transform * (local + Vector3(0.2, 0, 0))
		var q := PhysicsRayQueryParameters3D.create(a, b, 1)
		q.exclude = [_player.get_rid()]
		return space_now.intersect_ray(q)
	var hole := Door.BROKEN_HOLE.get_center()
	var hit_hole: Dictionary = through.call(hole)
	var hit_low: Dictionary = through.call(Vector3(0, -0.5, hole.z))
	if not broken.broken or not leaf_scene.ends_with("Door_Panelled_Broken.glb") or (not hit_hole.is_empty() and hit_hole.collider == broken.panel) \
			or hit_low.is_empty() or hit_low.collider != broken.panel:
		variant_problems.append("203: %s, through the hole %s, below it %s" % [leaf_scene.get_file(), hit_hole.get("collider"), hit_low.get("collider")])
	for label: String in ["106", "204", "207"]:
		var d := doors.get_node("Door_" + label) as Door
		var boards := d.get_node_or_null("Boards")
		if not d.boarded or d.padlocked or not d.locked or d.breachable or boards == null or boards.find_children("*", "StaticBody3D", true, false).is_empty() \
				or d.interactable.prompt != d.boarded_prompt:
			variant_problems.append("%s is not nailed shut with boards" % label)
	for label: String in ["102", "105", "G-6"]:
		var d := doors.get_node("Door_" + label) as Door
		var grille := d.get_node_or_null("Grille") as StaticBody3D
		if not d.grille or not d.padlocked or grille == null or not (grille.get_node("Model").scene_file_path as String).ends_with("Door_Grille.glb"):
			variant_problems.append("%s has no grille door" % label)
	var dressing := _level.get_node("Building/DoorDressing").get_children()
	var torans := dressing.filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("Door_Toran.glb"))
	var plates := dressing.filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("Door_Nameplate.glb"))
	for piece: Node3D in dressing:
		var z := piece.global_position.z
		if not (is_zero_approx(z) or is_equal_approx(z, -1.6)) or piece.global_position.y - floorf(piece.global_position.y / 3.0) * 3.0 < 1.4:
			variant_problems.append("%s is off the corridor wall's face" % piece.name)
		elif piece.global_position.y >= 9.0 and piece.global_position.y < 12.0:
			variant_problems.append("%s is on the 3rd floor (its stage stays bare)" % piece.name)
	var windows := _level.get_node("Building/Windows").get_children()
	var broken_windows := windows.filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("Window_Grilled_Broken.glb"))
	var boarded_windows := windows.filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("Window_Boards.glb"))
	# The torans are retired (Matsubara Heights, M5); the blank nameplates stay.
	if torans.size() != 0 or plates.size() != 11 or broken_windows.size() != 2 or boarded_windows.size() != 1:
		variant_problems.append("%d torans, %d nameplates, %d broken windows, %d boarded" % [torans.size(), plates.size(),
			broken_windows.size(), boarded_windows.size()])
	check(variant_problems.is_empty(), "doors and windows vary: 203 broken through (seen through, not climbed), 3 nailed shut, 3 behind grilles, nameplates and no torans; 2 broken windows, 1 boarded",
		"; ".join(variant_problems))
	var gate := doors.get_node("Gate_Compound") as Door
	var chain := gate.get_node_or_null("Hinge/Panel/LooseChain") as LooseChain
	check(chain != null and chain.find_children("*", "MeshInstance3D", true, false).size() == 2
		and chain.find_children("*", "MeshInstance3D", true, false).all(func(m: Node) -> bool: return m.is_in_group(&"visual_only")),
		"a loose chain hangs on the compound gate's rail (visual only)")

	var protagonist := "res://assets/models/people/protagonist/Protagonist.glb"
	var problems: PackedStringArray = []
	# (His double and him on the cot left with The Investigation's beats.)
	for path: String in ["Player/Body"]:
		var man := _level.get_node(path) as StandInMan
		var model := man.get_node("Model")
		if model.scene_file_path != protagonist:
			problems.append("%s is %s" % [path, model.scene_file_path])
		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for name: StringName in [&"Idle", &"Walk", &"Bowed", &"Sit", &"SitBowed", &"Film", &"FilmWalk"]:
			if anim == null or not anim.has_animation(name):
				problems.append("%s has no %s" % [path, name])
		if model.find_child("CamcorderSocket", true, false) == null or man.find_child("Camcorder", true, false) == null:
			problems.append("%s: no camcorder in his hand" % path)
	# He carries no camcorder in Matsubara Heights (owner, 13 Dec 2026: "His
	# body no longer carries it either"); the model keeps its socket.
	var body := _level.get_node("Player/Body") as StandInMan
	if body.holds_camcorder or body.follow != _player:
		problems.append("his own body does not follow him, empty-handed (holds_camcorder %s)" % body.holds_camcorder)
	var occupant := _level.get_node("Occupant") as Occupant
	var occupant_model := occupant.get_node("Figure")
	var drawn := occupant.find_children("*", "MeshInstance3D", true, false)
	var shader := ((drawn[0] as MeshInstance3D).get_active_material(0) as ShaderMaterial) if not drawn.is_empty() else null
	if not String(occupant_model.scene_file_path).ends_with("people/occupant/Occupant.glb") or occupant.darken 			or shader == null or not shader.shader.resource_path.ends_with("occupant.gdshader"):
		problems.append("the Occupant is %s (darken %s, material %s)" % [occupant_model.scene_file_path, occupant.darken, shader])
	check(problems.is_empty(), "his body (seen on 407's TV) is his own model, following him empty-handed; the Occupant is its own faceless model in its own shader",
		"; ".join(problems))


func _test_key_pickup_size() -> void:
	var pickup := _level.find_child("SpareKey307", true, false) as PickupItem
	var visual := pickup.get_node("Keys") as Node3D
	var visible_bounds := _visual_aabb(visual)
	var largest_side := maxf(visible_bounds.size.x, maxf(visible_bounds.size.y, visible_bounds.size.z))
	var collider := pickup.get_node("Interactable/CollisionShape3D") as CollisionShape3D
	var box := collider.shape as BoxShape3D
	check(visual.scale.is_equal_approx(Vector3(2.5, 2.5, 2.5)) and largest_side > 0.19 and largest_side < 0.24
		and box.size.is_equal_approx(Vector3(0.3, 0.26, 0.3)),
		"the key ring is clearly visible at about 20 cm, with no giant stray mesh and the original pickup reach")
	var desk := _level.get_node("Building/Flats/Flat305/Furniture/Desk") as OpenableParts
	var in_drawer := false
	for suffix: String in ["DrawerL1", "DrawerL2"]:
		var drawer := desk.part_named(suffix)
		if pickup.get_parent() == drawer.pivot:
			var bounds := drawer.pivot.global_transform * drawer.box
			var floor_y := 9.5626 if suffix == "DrawerL1" else 9.3996
			in_drawer = bounds.encloses(visible_bounds) and absf(visible_bounds.position.y - floor_y - 0.0025) < 0.002
	check(in_drawer and visible_bounds.size.y < 0.03, "407's spare key lies flat inside the selected desk drawer")
