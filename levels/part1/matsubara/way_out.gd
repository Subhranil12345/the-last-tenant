class_name WayOut
extends InvestigationBeat
## S11 of Matsubara Heights (owner, 23 Dec 2026: "when we get out of the
## building and hear our own voice from the fourth floor something should attack
## us from behind and the light should dim, we find ourselves waking up in 407
## with the register").
##
##   the street  out of the entrance, across the yard, out of the gate: free.
##               His own arrival plays out twice, first in front of him on
##               the road, then through the gate without passing him.
##               Behind him 407's window lights up, somebody standing in it, and
##               his own voice calls out of it. He turns and looks up. (Out here,
##               where he first saw it: from the yard its reveal hides it.)
##   the attack  every light sinks. Steps, fast, behind him: it has him. On the
##               ground, on his side, he sees it come round and stand over him.
##   the black   something heavy dragged over concrete; a door shut.
##   407         he wakes on its floor, the television on, the door locked, the
##               register in front of him. LOOPED_TO_THIRD saves here.

const LOCK := &"way_out"

@export var register: ExamineItem
@export var occupant: Occupant
@export var window_glow: Node3D
@export var tv: HauntedTV
@export var end_card: CanvasLayer
@export var knocks: AudioStream
@export var knock: AudioStream
@export var doors: Node3D
@export_multiline var register_line: String = "The last line is new. My own name, in my handwriting.\nRoom 407. No move-out date."
## What his name in the row will be (not shown).
@export var register_placeholder: String = "[His name in 407's row: TBD]"

enum Stage { WAITING, ENTRANCE, STREET, ATTACK, WAKING, ROOM, DONE }
var stage: Stage = Stage.WAITING
enum Echo { NONE, ROAD, RECOGNITION, YARD, WINDOW }
var echo: Echo = Echo.NONE
var double: StandInMan
const CHIME := preload("res://assets/audio/sfx/lift_chime.wav")
const CHIRP := preload("res://assets/audio/sfx/camcorder_chirp.wav")
const STEP := preload("res://assets/audio/sfx/footstep_heavy.wav")
var _night: Environment
var _eye_fov: float = NAN

const HIT := preload("res://assets/audio/sfx/scare_hit.wav")
const FALL := preload("res://assets/audio/sfx/occupant_footfall.wav")
const DRAGGED := preload("res://assets/audio/sfx/body_dragged.wav")
const DOOR := preload("res://assets/audio/sfx/door_close.wav")
const OPEN_REGISTER := preload("res://props/decor/open_register.tscn")
const HELD_REGISTER := preload("res://props/decor/open_register_held.tscn")
const WARM := Color(1.0, 0.55, 0.27)
## What is left of the night's light when it has him.
const DIMMED := 0.7
## How bright 407's curtains are now (1 when he came).
const CURTAIN := 3.0
const LEANS_IN := 0.42
## Past the compound wall (its gate stands at z 14.1).
const OUT_OF_THE_GATE := 15.5
const RUSHES_FROM := 3.4
const RUSH := 0.85


func _ready() -> void:
	end_card.visible = false
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.GENERATOR_RUNNING:
			stage = Stage.ENTRANCE
			flag(StoryFlags.ESCAPE_STARTED)
			objective("Get out"))


## The night belongs to the level's file: left to the menu half way through, it
## must not stay dim for the next game.
func _exit_tree() -> void:
	if _night:
		_night.adjustment_brightness = 1.0


func resume() -> void:
	if has(StoryFlags.LOOPED_TO_THIRD):
		_prepare_room()
	elif has(StoryFlags.GENERATOR_RUNNING):
		stage = Stage.ENTRANCE


func _physics_process(_delta: float) -> void:
	if stage == Stage.ENTRANCE and player.global_position.z > OUT_OF_THE_GATE and absf(player.global_position.y) < 0.6:
		stage = Stage.STREET
		_his_voice()


## The lift chimes in the middle of the road. The man approaching is
## dressed like him. At arm's length the recording starts from the beginning.
func _arrival_again() -> void:
	var road := Vector3(3.5, -0.15, 21.85)
	double = StandInMan.new()
	double.head_down = true
	player.get_parent().add_child(double)
	double.seen_by(1, true)
	double.global_position = road
	double.look_at(Vector3(player.global_position.x, road.y, player.global_position.z))
	echo = Echo.ROAD
	sound(CHIME, road + Vector3.UP, 1.0, false, 9.0)
	caption("[The lift bell, out in the street]", 2.6)
	_lean_in(0.74, 2.5)
	await player.look_toward(road + Vector3.UP * 1.35, 1.0)
	await wait(0.65)
	await _walk_again(Vector3(player.global_position.x, road.y, 17.45))
	echo = Echo.RECOGNITION
	double.raise_head(0.65)
	await player.look_toward(double.global_position + Vector3.UP * 1.52, 0.55)
	sound(CHIRP, double.global_position + Vector3.UP, -6.0)
	var intro := TextTable.en("line.he.intro")
	var recording := VoiceIndex.lookup("", intro)
	sound(recording, double.global_position + Vector3.UP * 1.4, -2.0, false, 6.0)
	caption(intro, recording.get_length())
	await wait(recording.get_length() + 0.55)
	# A single blink. There is only room for one person in the gate.
	Events.screen_fade_requested.emit(true, 0.13)
	await wait(0.18)
	double.global_position = Vector3(3.5, 0.0, 13.4)
	double.rotation.y = 0.0
	(doors.get_node("Gate_Compound") as Door).slam_shut()
	Events.screen_fade_requested.emit(false, 0.22)
	await wait(0.65)
	echo = Echo.YARD
	sound(knocks, double.global_position + Vector3.UP, -1.0, false, 7.0)
	await player.look_toward(Vector3(3.5, 1.25, 11.5), 1.35)
	await _walk_again(Vector3(3.5, 0.0, 9.05))
	await wait(0.48)
	double.head_down = true
	await wait(0.65)
	Events.screen_fade_requested.emit(true, 0.09)
	await wait(0.13)
	double.queue_free()
	double = null
	sound(DOOR, Vector3(3.5, 1.2, 8.4), 1.0, false, 9.0)
	Events.screen_fade_requested.emit(false, 0.34)
	echo = Echo.WINDOW


func _walk_again(to: Vector3) -> void:
	var seconds := double.global_position.distance_to(to) / StandInMan.WALK_SPEED
	double.walking = true
	var crossing := create_tween()
	crossing.tween_property(double, "global_position", to, seconds)
	var steps := create_tween()
	steps.set_loops(maxi(1, floori(seconds / 0.41)))
	steps.tween_callback(func() -> void:
		if is_instance_valid(double):
			sound(STEP, double.global_position, -8.0, false, 6.0))
	steps.tween_interval(0.41)
	await crossing.finished
	double.walking = false


func _his_voice() -> void:
	player.lock_input(LOCK)
	await _arrival_again()
	var window := mark(&"WindowFigure").global_position + Vector3.UP * 1.5
	await wait(0.8)
	# From this grazing angle the reveal conceals the curtain. Bring the
	# light to the glass, with the shadow just in front of it.
	window_glow.position.z = 0.23
	window_glow.visible = true
	var spill := _spill(window + Vector3.BACK * 0.4)
	sound(knock, window, 1.0, false, 21.0)
	_lean_in(LEANS_IN, 3.2)
	await player.look_toward(window, 1.6)
	await wait(0.8)
	var voice := VoiceIndex.lookup("", TextTable.en("line.he.anyone_here"))
	sound(voice, window, -2.0, false, 22.0)
	caption("[Your voice, from upstairs]", voice.get_length())
	await wait(voice.get_length() + 0.5)
	await _attack(spill)
	spill.queue_free()
	await _wake()


## His whole attention on one thing: the view narrows to `share` of its width.
func _lean_in(share: float, seconds: float) -> void:
	if is_nan(_eye_fov):
		_eye_fov = player.camera.fov
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
		.tween_property(player.camera, "fov", _eye_fov * share, seconds)


## The window brighter than when he came, its light on its bars and its
## sunshade, and a warm shaft of it out into the rain.
func _spill(window: Vector3) -> Node3D:
	for pane: MeshInstance3D in window_glow.find_children("*", "MeshInstance3D", false, false):
		var curtain := pane.material_override as StandardMaterial3D
		if curtain and curtain.emission_enabled:
			curtain = curtain.duplicate() as StandardMaterial3D
			curtain.emission_energy_multiplier = CURTAIN
			pane.material_override = curtain
	var spill := Node3D.new()
	window_glow.add_child(spill)
	var near := OmniLight3D.new()
	near.light_color = WARM
	near.light_energy = 5.0
	near.omni_range = 3.2
	spill.add_child(near)
	near.global_position = window + Vector3.BACK * 1.1
	var shaft := SpotLight3D.new()
	shaft.light_color = WARM
	shaft.light_energy = 6.0
	shaft.light_volumetric_fog_energy = 9.0
	shaft.spot_range = 9.0
	shaft.spot_angle = 24.0
	shaft.spot_attenuation = 0.8
	spill.add_child(shaft)
	shaft.look_at_from_position(window + Vector3.BACK * 0.5, window + Vector3(-1.4, -2.2, 6.0))
	return spill


func _dim(spill: Node3D, seconds: float) -> void:
	var dark := create_tween().set_parallel()
	for lamp: Light3D in spill.get_children():
		dark.tween_property(lamp, "light_energy", 0.0, seconds)
	_night = player.get_world_3d().environment
	dark.tween_property(_night, "adjustment_brightness", DIMMED, seconds)


## His eyes stay on the window: only his ears tell him.
func _attack(spill: Node3D) -> void:
	stage = Stage.ATTACK
	var behind := player.global_basis.z
	var feet := player.global_position
	player.flashlight.flicker(1.2)
	_dim(spill, 1.3)
	await wait(0.7)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(feet + behind * RUSHES_FROM, feet)
	occupant.act(Occupant.State.PURSUE, &"way_out")
	occupant.play(&"Run")
	caption("[Footsteps behind you]", 1.1)
	var rush := create_tween()
	rush.tween_property(occupant, "global_position", feet + behind * 0.45, RUSH)
	await wait(RUSH)                                    # its own feet are heard coming (occupant.gd)
	occupant.shriek()
	sound(HIT, player.camera.global_position + behind * 0.4, -5.0)
	player.add_trauma(0.9)
	_lean_in(1.0, 0.25)
	player.flashlight.set_on(false, false)
	occupant.visible = false                            # past his shoulder as he goes down
	await player.lie_down(0.42)
	sound(FALL, feet, 2.0)
	# It comes round him: a black shape against the sky, bending to him.
	var ahead := -player.global_basis.z
	occupant.appear(feet + ahead * 1.7, feet)
	occupant.play(&"Idle")
	occupant.rattle()
	await wait(0.9)
	Events.screen_fade_requested.emit(true, 1.3)
	await wait(1.35)
	occupant.vanish()


func _wake() -> void:
	window_glow.visible = false
	caption("[Something heavy, dragged over concrete]", 3.0)
	var drag := sound(DRAGGED, player.camera.global_position, 6.0)
	await wait(3.4)
	if drag:
		drag.stop()
	var point := Checkpoints.TABLE[Checkpoints.index_of(StoryFlags.LOOPED_TO_THIRD)]
	player.global_position = point.at
	player.rotation.y = deg_to_rad(point.yaw as float)
	player.velocity = Vector3.ZERO
	player.lie_down()
	_night.adjustment_brightness = 1.0
	_prepare_room()
	sound(DOOR, mark(&"Genkan307Arrive").global_position + Vector3.UP, -4.0)
	stage = Stage.WAKING
	await wait(1.2)
	Events.screen_fade_requested.emit(false, 1.6)
	await wait(1.1)
	await player.get_up(2.2)
	player.flashlight.set_on(true, false)
	await player.look_toward(register.global_position, 0.55)
	player.unlock_input(LOCK)
	stage = Stage.ROOM
	flag(StoryFlags.LOOPED_TO_THIRD)


func _prepare_room() -> void:
	stage = Stage.ROOM
	var door := doors.get_node("Door_307") as Door
	door.locked = true
	door.breachable = false
	door.stand_shut()
	_lay_register()
	tv.set_on(true, false)


## The register from the caretaker's desk lies open in 407 now, his name in
## the room's row.
func _lay_register() -> void:
	var page := register.item.duplicate() as ItemData
	page.description = register_line
	page.placeholder = register_placeholder
	page.inspect_scene = HELD_REGISTER
	page.inspect_scale = 0.75
	register.item = page
	# Shut on the caretaker's desk until now; its colliders are the open book's.
	register.held_visual.queue_free()
	var open := OPEN_REGISTER.instantiate() as OpenRegister
	register.get_node("Body").add_child(open)
	register.held_visual = open
	for part: String in ["Body", "Interactable"]:
		var shape := register.get_node(part + "/CollisionShape3D") as CollisionShape3D
		var box := BoxShape3D.new()
		box.size = OpenRegister.SIZE if part == "Body" else OpenRegister.SIZE + Vector3(0.06, 0.08, 0.06)
		shape.shape = box
		shape.position.y = OpenRegister.SIZE.y * 0.5 if part == "Body" else 0.0
	var at := mark(&"Register307")
	register.global_position = at.global_position + Vector3.UP * 0.002
	register.rotation.y = at.global_rotation.y
	register.examined.connect(func(_i: ItemData) -> void: _end(), CONNECT_ONE_SHOT)
	# "Get out" is never ticked: he did not get out (a cold playtest, 18 Dec
	# 2026, saw it ticked as he was pulled back in). It stays to the end.


func _end() -> void:
	if stage == Stage.DONE:
		return
	stage = Stage.DONE
	flag(StoryFlags.HIS_NAME_IN_REGISTER)
	(register.get_node("Interactable") as Interactable).enabled = false
	await wait(2.0)
	tv.set_on(false, false)
	caption("[The television cuts out]", 1.8)
	await wait(2.8)
	var door := mark(&"Genkan307Arrive").global_position + Vector3(0.0, 1.3, -0.9)
	player.lock_input(LOCK)
	await player.look_toward(door, 1.25)
	sound(knocks, door, 0.0, false, 6.0)
	caption("[Three knocks at the door]", 3.0)
	await wait(5.0)
	sound(knock, player.camera.global_position + player.camera.global_basis.z * 0.5, 0.0, false, 6.0)
	caption("[One more. Behind you.]", 2.0)
	await wait(2.2)
	Events.screen_fade_requested.emit(true, 1.5)
	await wait(3.0)
	flag(StoryFlags.TRAPPED_IN_307)
	end_card.visible = true
