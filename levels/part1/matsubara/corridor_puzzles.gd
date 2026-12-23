class_name CorridorPuzzles
extends InvestigationBeat
## The building answers him: first the doors, then the photograph, the
## repair circuit and finally the figure that listens for his footsteps.

@export var signs: Node3D
@export var doors: Array[Door]
@export var portrait: FramedPhoto
@export var family_watcher: Mannequin
@export var relay: RelayBank
@export var repair_lamp: PoweredLight
@export var mannequin: Mannequin
@export var last_lamp: PoweredLight

const KNOCK := preload("res://assets/audio/sfx/knock_single.wav")
const LATCH := preload("res://assets/audio/sfx/drawer_metal_shut.wav")
const RAIL := preload("res://assets/audio/sfx/stair_rail.wav")
const RESET_X := 20.25
const LISTEN_X := 21.0
const CLEAR_X := 24.25

var _numbers: Array[NumberPlate] = []
var _false_door: int
var _photo_use: Interactable
var _tilt: float
var _turns_left: int
var _repair_hint := false
var _armed := false
var _heard := false


func _ready() -> void:
	_tilt = portrait.rotation.z
	_photo_use = Interactable.box_target(portrait, "Turn the portrait", Vector3(0.57, 0.82, 0.12))
	_photo_use.enabled = false
	_photo_use.interacted.connect(_rotate_portrait)
	relay.solved.connect(_circuit_closed)
	relay.missed.connect(_trip)
	GameState.flag_changed.connect(_on_flag)
	for start: StringName in [StoryFlags.CARETAKER_LOG_READ, StoryFlags.LIFT_FIGURE_SEEN]:
		if has(start):
			_on_flag(start, true)


func resume() -> void:
	if has(StoryFlags.CORRIDOR_3_CLEAR):
		relay.stand_solved()


func _on_flag(key: StringName, value: bool) -> void:
	if not value:
		return
	match key:
		StoryFlags.CARETAKER_LOG_READ:
			if not has(StoryFlags.CORRIDOR_1_CLEAR) and _numbers.is_empty():
				_wrong_floor()
		StoryFlags.LIFT_FIGURE_SEEN:
			if not has(StoryFlags.CORRIDOR_2_CLEAR):
				_turns_left = randi_range(1, 3)
				portrait.rotation.z = _tilt - _turns_left * PI / 2.0
				_photo_use.enabled = true


func _wrong_floor() -> void:
	for number: String in ["103", "104"]:
		for plate: NumberPlate in signs.find_children("*", "NumberPlate", false, false):
			if plate.text == number:
				_numbers.append(plate)
				break
	_false_door = randi_range(0, 1)
	_numbers[_false_door].text = "407"
	for i in doors.size():
		var door := doors[i]
		door.knock_sound = KNOCK
		door.answers_knocks = true
		door.knocked.connect(_answer.bind(i))
		var plate := Interactable.box_target(_numbers[i], "Knock", Vector3(0.5, 0.32, 0.14))
		plate.interacted.connect(door.interactable.interact)


func _answer(index: int) -> void:
	if has(StoryFlags.CORRIDOR_1_CLEAR):
		return
	if index != _false_door:
		sound(KNOCK, _numbers[_false_door].global_position, -2.0)
		caption("[Something answers, behind another door]")
		return
	for i in doors.size():
		doors[i].answers_knocks = false
		_numbers[i].get_node("Use").queue_free()
	_numbers[index].text = str(103 + index)
	Events.flashlight_flicker_requested.emit(0.25)
	caption("[The number is back.]", 0.8)
	flag(StoryFlags.CORRIDOR_1_CLEAR)


func _rotate_portrait(_by: Node3D) -> void:
	_photo_use.enabled = false
	_turns_left -= 1
	sound(LATCH, portrait.global_position, -12.0, false, 2.0)
	var turn := create_tween().set_trans(Tween.TRANS_SINE)
	turn.tween_property(portrait, "rotation:z", _tilt - _turns_left * PI / 2.0, 0.42)
	await turn.finished
	if _turns_left > 0:
		_photo_use.enabled = true
		return
	family_watcher.turn_toward(player.global_position)
	sound(LATCH, Vector3(13.5, 4.0, 0.0), -5.0)
	caption("[A click beside the photograph. A latch farther on.]")
	flag(StoryFlags.CORRIDOR_2_CLEAR)
	objective("Find what unlocked")


func _trip() -> void:
	repair_lamp.burst(0.55)
	caption("[The lamps begin again]", 2.0)


func _circuit_closed() -> void:
	sound(RAIL, Vector3(1.3, 8.1, -3.6), 5.0, false, 10.0)
	caption("[Metal taps back from the stairwell.]")
	flag(StoryFlags.CORRIDOR_3_CLEAR)
	objective("Find where the water comes from")


func _physics_process(_delta: float) -> void:
	if player.is_input_locked() or has(StoryFlags.POWER_OUT):
		return
	var at := player.global_position
	if absf(at.y - 6.0) < 0.35 and has(StoryFlags.WATER_FROM_ABOVE) and not has(StoryFlags.CORRIDOR_3_CLEAR):
		if not _repair_hint:
			_repair_hint = true
			caption("[A relay, ticking, past the wet floor]")
			sound(RelayBank.TICK, relay.global_position, 0.0, false, 9.0)
		if relay.phase == RelayBank.Phase.OFF and at.distance_to(relay.global_position) < 2.7:
			relay.start()
	if absf(at.y - 9.0) < 0.35 and at.z > -1.65 and at.z < 0.05 and has(StoryFlags.HAS_KEY_307) \
			and has(StoryFlags.CHASE_305_SURVIVED) and not has(StoryFlags.CORRIDOR_4_CLEAR):
		_pass_watcher(at)


func _pass_watcher(at: Vector3) -> void:
	if at.x <= RESET_X and not _armed:
		if _heard:
			mannequin.look_away()
		_armed = true
		_heard = false
		objective("Room 407")
		hint("Hold {creep} to walk without a sound", 6.0)
		return
	if at.x < LISTEN_X or _heard:
		return
	if not _armed or player.noise() > 0.0:
		_armed = false
		_heard = true
		mannequin.turn_toward(at)
		last_lamp.burst(0.65)
		caption("[Plaster creaks. It has turned its head]", 3.0)
		hint("It heard you. Back away until it settles.", 5.0)
	elif at.x >= CLEAR_X:
		sound(LATCH, Vector3(25.5, 10.0, 0.0), -5.0)
		flag(StoryFlags.CORRIDOR_4_CLEAR)
		objective("Room 407")
