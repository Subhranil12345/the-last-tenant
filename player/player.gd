class_name Player
extends CharacterBody3D
## First-person controller: walk/sprint, mouse look, head bob, footsteps and
## camera shake, plus lock_input()/unlock_input() so story events, the item
## inspector and cutscenes can take control away without fighting each other.
##
## Stairs: CharacterBody3D doesn't step up ledges, so give stairs an invisible
## ramp collider (see the sandbox stairwell). That is smoother anyway.

signal footstep(sprinting: bool)

@export_group("Movement")
## A careful walk (owner: 2.2 felt too fast; 1.45 then felt "very slow",
## 4 Dec 2026: "increase the walking speed by like 10%") and a heavy run.
@export var walk_speed: float = 1.6
@export var sprint_speed: float = 3.3
## How quickly the player reaches target speed (higher = snappier).
@export var acceleration: float = 7.0
@export var friction: float = 12.0
## If set, sprint only works once this story flag is true (the scream tutorial).
@export var sprint_unlock_flag: StringName = &""
## Held (the `creep` action, Ctrl): slow, careful steps that make no noise to
## speak of, wading or not (owner, 21 Dec 2026: the generator room's
## mannequins, "walking slowly ... if we make too much sound").
@export var creep_speed: float = 0.6

@export_group("Look")
## Radians per pixel of mouse motion, before the player's sensitivity setting.
@export var base_look_sensitivity: float = 0.0025
@export_range(10.0, 89.0) var max_pitch_degrees: float = 85.0

@export_group("Head bob")
## Vertical bob in metres (side sway is half of it). Kept small: a big
## bob reads as a bouncing camera, not a person walking.
@export var bob_amplitude: float = 0.018
## Metres per full bob cycle (two footsteps). A grown man's stride: ~1.65 m
## at this walk (just under 2 steps a second: the 10% faster walk of 4 Dec
## 2026 comes from longer steps, so the bob keeps the pace the owner liked),
## ~2.3 m running (just under 3). Longer strides = a slower bob at the same speed.
@export var stride_length: float = 1.65
@export var sprint_stride_length: float = 2.3
@export var sprint_bob_multiplier: float = 1.7

@export_group("Footsteps")
## Random pick per step. Leave empty until real recordings exist.
@export var footstep_sounds: Array[AudioStream] = []

@export_group("Camera shake")
@export var shake_max_degrees: float = 3.5
## Trauma lost per second.
@export var shake_decay: float = 1.6

var is_sprinting: bool = false
var is_creeping: bool = false
## Wading (props/water/flood_room.gd): walking and running slowed to this.
var wade_scale: float = 1.0
var _wade_steps: Array[AudioStream] = []

var _input_locks: Dictionary[StringName, bool] = {}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _bob_cycles: float = 0.0   # strides walked (one bob cycle each)
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _shake_noise := FastNoiseLite.new()
var _camera_rest_position: Vector3
var _head_rest_y: float = NAN          # head height before lie_down()
## 0..1: how dizzy he is (coming round after fainting): the view sways and
## drifts. set_dizzy() eases it.
var dizziness: float = 0.0
var _dizzy_time: float = 0.0
var _dizzy_tween: Tween

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interactor: Interactor = $Head/Camera3D/Interactor
@onready var flashlight: PhoneFlashlight = $Head/Camera3D/PhoneFlashlight
@onready var inspector: ItemInspector = $Head/Camera3D/ItemInspector
@onready var _footstep_player: AudioStreamPlayer3D = $FootstepPlayer
## Kept for legacy camera code and tests; the current story never makes it available.
@onready var camcorder: Camcorder = $Head/Camera3D/Camcorder
@onready var held_phone: HeldPhone = $Head/Camera3D/HeldPhone
@onready var held_torch: HeldTorch = $Head/Camera3D/HeldTorch
## Mouse look is scaled by this (the camcorder slows it as it zooms in).
var look_scale: float = 1.0


func _ready() -> void:
	add_to_group(&"player")
	_camera_rest_position = camera.position
	_shake_noise.frequency = 0.5
	Events.camera_shake_requested.connect(add_trauma)
	Events.flashlight_flicker_requested.connect(flashlight.flicker)
	footstep.connect(_play_footstep)
	camcorder.available = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## At the blackout he leaves the dead phone behind and brings up the spare
## torch. The same toggle now controls the torch mounted in his other hand.
func switch_to_spare_torch() -> void:
	flashlight.set_on(false, false)
	held_torch.activate()
	flashlight.mount_to(held_torch.led)
	flashlight.set_on(true, false)


func _unhandled_input(event: InputEvent) -> void:
	# Clicking back into the window recaptures the mouse.
	if event is InputEventMouseButton and event.is_pressed() \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if is_input_locked():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look((event as InputEventMouseMotion).screen_relative)
	elif event.is_action_pressed(&"interact"):
		if interactor.try_interact(self):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"flashlight"):
		flashlight.toggle()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir := Vector2.ZERO
	if not is_input_locked():
		input_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")

	# Sprint only while moving forward, so it can't be used to strafe-dash.
	is_sprinting = _can_sprint() and input_dir.y < -0.1 and Input.is_action_pressed(&"sprint")
	is_creeping = not is_sprinting and not is_input_locked() and Input.is_action_pressed(&"creep")
	var speed := creep_speed if is_creeping else (sprint_speed if is_sprinting else walk_speed) * wade_scale
	var target := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)) * speed

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if input_dir != Vector2.ZERO else friction
	horizontal = horizontal.lerp(target, 1.0 - exp(-rate * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()


func _process(delta: float) -> void:
	_update_head_bob(delta)
	_update_shake(delta)


# --- Control locking -------------------------------------------------------

## Takes movement/look/interaction away. Each system uses its own reason so
## overlapping locks (inspector + story beat) release correctly.
func lock_input(reason: StringName) -> void:
	_input_locks[reason] = true
	interactor.enabled = false


func unlock_input(reason: StringName) -> void:
	_input_locks.erase(reason)
	interactor.enabled = not is_input_locked()


func is_input_locked() -> bool:
	return not _input_locks.is_empty()


# --- Camera ----------------------------------------------------------------

## Adds camera shake. 0.2 = door hit, 0.6 = slam, 1.0 = entity attack.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Story beats: turns him (body and head) to look at `point` over `seconds`.
## Lock input first, or the mouse fights the turn.
func look_toward(point: Vector3, seconds: float) -> void:
	var to := point - head.global_position
	var yaw := rotation.y + wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI)
	var max_pitch := deg_to_rad(max_pitch_degrees)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -max_pitch, max_pitch)
	if seconds <= 0.0:
		rotation.y = yaw
		head.rotation.x = pitch
		return
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "rotation:y", yaw, seconds)
	tween.tween_property(head, "rotation:x", pitch, seconds)
	await tween.finished


## Story beats: eases his dizziness to `amount` over `seconds` (0 = at once).
func set_dizzy(amount: float, seconds: float) -> void:
	if _dizzy_tween and _dizzy_tween.is_valid():
		_dizzy_tween.kill()
	if seconds <= 0.0:
		dizziness = amount
		return
	_dizzy_tween = create_tween()
	_dizzy_tween.tween_property(self, "dizziness", amount, seconds)


## Story beats: he is lying on the floor (eyes a hand's height up, head on
## its side, looking along the floor). get_up() brings him back.
func lie_down() -> void:
	if is_nan(_head_rest_y):
		_head_rest_y = head.position.y
	head.position.y = 0.22
	head.rotation = Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(75.0))


## Gets up from lie_down() over `seconds`: rolls upright, then rises.
func get_up(seconds: float) -> void:
	if is_nan(_head_rest_y):
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(head, "rotation", Vector3(deg_to_rad(-20.0), 0.0, 0.0), seconds * 0.4)
	tween.tween_property(head, "position:y", _head_rest_y * 0.55, seconds * 0.3)
	tween.tween_property(head, "position:y", _head_rest_y, seconds * 0.3)
	tween.parallel().tween_property(head, "rotation:x", 0.0, seconds * 0.3)
	await tween.finished


func _look(relative: Vector2) -> void:
	var sensitivity := base_look_sensitivity * Settings.mouse_sensitivity * look_scale
	var pitch_sign := 1.0 if Settings.invert_y else -1.0
	rotate_y(-relative.x * sensitivity)
	var max_pitch := deg_to_rad(max_pitch_degrees)
	head.rotation.x = clampf(head.rotation.x + relative.y * sensitivity * pitch_sign, -max_pitch, max_pitch)


func _update_head_bob(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var offset := Vector3.ZERO
	if is_on_floor() and speed > 0.2:
		# A footstep lands at each low point of the bob (two per stride).
		# Counted in strides, so the cadence changes smoothly between walk
		# and run instead of the phase jumping.
		var stride := lerpf(stride_length, sprint_stride_length,
				clampf(inverse_lerp(walk_speed, sprint_speed, speed), 0.0, 1.0))
		var previous_step := floori(_bob_cycles * 2.0 - 0.75)
		_bob_cycles += speed * delta / stride
		if floori(_bob_cycles * 2.0 - 0.75) != previous_step:
			footstep.emit(is_sprinting)
		var phase := _bob_cycles * TAU
		var amplitude := bob_amplitude * (sprint_bob_multiplier if is_sprinting else (0.5 if is_creeping else 1.0))
		offset = Vector3(cos(phase) * amplitude * 0.5, sin(phase * 2.0) * amplitude, 0.0)
	camera.position = camera.position.lerp(_camera_rest_position + offset, 1.0 - exp(-12.0 * delta))


func _update_shake(delta: float) -> void:
	_trauma = maxf(_trauma - shake_decay * delta, 0.0)
	_shake_time += delta * 40.0
	var strength := _trauma * _trauma * deg_to_rad(shake_max_degrees)
	camera.rotation = Vector3(
		_shake_noise.get_noise_2d(0.0, _shake_time),
		_shake_noise.get_noise_2d(100.0, _shake_time),
		_shake_noise.get_noise_2d(200.0, _shake_time) * 0.5
	) * strength
	if dizziness > 0.0:                       # slow, uneven sway: the room won't keep still
		_dizzy_time += delta
		var t := _dizzy_time
		camera.rotation += Vector3(sin(t * 0.7) * 0.05, sin(t * 0.45 + 1.3) * 0.07,
			sin(t * 0.9) * 0.1 + sin(t * 2.3) * 0.02) * dizziness


# --- Helpers ---------------------------------------------------------------

func _can_sprint() -> bool:
	return sprint_unlock_flag.is_empty() or GameState.has_flag(sprint_unlock_flag)


## In water (props/water/flood_room.gd): his speed scaled to `scale`, and
## `steps` splash instead of his footsteps (none: his own). 1.0 and none when
## he is out.
func set_wading(scale: float, steps: Array[AudioStream] = []) -> void:
	wade_scale = scale
	_wade_steps = steps


func _play_footstep(sprinting: bool) -> void:
	var pool := _wade_steps if not _wade_steps.is_empty() else footstep_sounds
	if pool.is_empty():
		return
	_footstep_player.stream = pool.pick_random()
	_footstep_player.pitch_scale = randf_range(0.92, 1.08)
	_footstep_player.volume_db = 0.0 if sprinting else (-16.0 if is_creeping else -4.0)
	_footstep_player.play()


## How much noise his moving makes: 0 still or creeping, 1 walking, 2 running
## (the generator room's mannequins hear it).
func noise() -> float:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.15 or is_creeping and speed < creep_speed + 0.1:
		return 0.0
	return 2.0 if is_sprinting else 1.0
