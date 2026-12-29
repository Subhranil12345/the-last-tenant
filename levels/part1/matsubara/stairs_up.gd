class_name StairsUp
extends InvestigationBeat
## After Maya's warning the climb returns him to 3F. The stair circuit stays
## dark until he finds a fuse (in the store that reads 306, by the air duct: the
## notes by the breaker and in the repair bay say so), fits it and resets the
## breaker. Crawling back with it, past the louvre: a dragging step in the
## corridor, and a pair of legs that comes along it and stops.

const LOCK := &"stairs_breaker"
const TRIP := preload("res://assets/audio/sfx/drawer_metal_shut.wav")
const STRIKE := preload("res://assets/audio/sfx/tube_flicker_on.wav")
## Its pilot lamp.
const TRIPPED := Color(1.0, 0.08, 0.015)
const RESTORED := Color(0.22, 1.0, 0.46)

@export var lights: Node3D
@export var maya: MayaGhost
@export var breaker: StairBreaker
@export var occupant: Occupant
@export var beaten: AudioStream
@export var lines_loop: Array[DialogueLine] = []
## Where it stops, in front of the louvre, and where it has come from and goes.
const LOUVRE_STOP := Vector3(17.6, 6.0, -0.72)
const LOUVRE_FROM := Vector3(20.3, 6.0, -0.72)
const BAY_DOOR := Vector3(15.1, 6.0, -0.72)
const BAY_WATCH := 2.5
const STORE_RETRY := Vector3(19.4, 6.02, -2.6)
const BEYOND_BAY := BAY_DOOR + Vector3.LEFT * 1.2
enum Patrol { OFF, APPROACH, LISTEN, STRIKE, CROSS, CHECK, LEAVE }
var _patrol := Patrol.OFF
var _linger := 0.0
var _caught := false

var armed := false
var solved := false
var loops := 0
var _jumping := false
## The legs have been past the louvre; and he was in the duct to see them (tests).
var legs_passed := false
var legs_seen := false
@onready var _use := breaker.get_node("Use") as Interactable


func _ready() -> void:
	_use.interacted.connect(_operate)
	GameState.flag_changed.connect(func(key: StringName, value: bool) -> void:
		if not value:
			return
		if key == StoryFlags.MAYA_LANDING and has(StoryFlags.CHARGE_203_ESCAPED):
			armed = true
		if key == StoryFlags.HAS_STAIR_FUSE and has(StoryFlags.MAYA_LUNGED) and not solved:
			_need_fuse())


func resume() -> void:
	armed = has(StoryFlags.MAYA_LANDING_SEEN)
	solved = has(StoryFlags.STAIRS_FREED)
	if solved:
		breaker.fit_fuse()
		breaker.light_lamp(RESTORED)
		return
	if not has(StoryFlags.STAIRS_WONT_GO_UP):
		return
	loops = 1
	breaker.trip(true)
	breaker.light_lamp(TRIPPED)
	_use.enabled = true
	var out := ["Landing2", "Half2", "Landing3"]
	if has(StoryFlags.MAYA_LUNGED):
		out.append("Corridor2_12")
		_need_fuse()
	for lamp: String in out:
		(lights.get_node(lamp) as PoweredLight).set_powered(false)


func _physics_process(delta: float) -> void:
	if _patrol != Patrol.OFF:
		_watch_bay(delta)
	if _caught:
		return
	if not solved and not legs_passed and player.is_crawling and GameState.has_item(&"stair_fuse") \
			and absf(player.global_position.y - LOUVRE_STOP.y) < 0.5 and player.global_position.x < 18.25:
		_legs_go_by()
	if not armed or solved or _jumping or player.is_input_locked() or not has(StoryFlags.MAYA_LANDING_SEEN):
		return
	var at := player.global_position
	if at.y > 8.55 and at.y < 9.4 and at.x > 1.5 and at.x < 3.1 and at.z > -2.5 and at.z < -0.9:
		_loop()


func _loop() -> void:
	_jumping = true
	loops += 1
	var torch := player.flashlight.is_on
	for lamp: String in ["Landing2", "Half2", "Landing3"]:
		(lights.get_node(lamp) as PoweredLight).set_powered(false)
	if torch:
		player.flashlight.set_on(false, false)
	Events.screen_fade_requested.emit(true, 0.14)
	await wait(0.2)
	player.global_position += Vector3.DOWN * 3.0
	await wait(0.2)
	Events.screen_fade_requested.emit(false, 0.24)
	if torch:
		player.flashlight.set_on(true, false)
		player.flashlight.flicker(0.5)
	_jumping = false
	if loops == 1:
		flag(StoryFlags.STAIRS_WONT_GO_UP)
		say(lines_loop)
		sound(TRIP, breaker.global_position, 1.0, false, 12.0)
		breaker.trip()
		breaker.light_lamp(TRIPPED)
		_use.enabled = true
		objective("Find a way upstairs")


## The louvre is at the height of its shins.
func _legs_go_by() -> void:
	legs_passed = true
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(LOUVRE_FROM, LOUVRE_STOP)
	occupant.act(Occupant.State.STALK, &"duct")
	_walk_to(LOUVRE_STOP, Patrol.APPROACH)


func _walk_to(target: Vector3, step: Patrol) -> void:
	_patrol = step
	occupant.face(target)
	occupant.play(&"Walk")


func _search(seconds: float, step: Patrol) -> void:
	_patrol = step
	_linger = seconds
	occupant.play(&"Idle")
	occupant.act(Occupant.State.SEARCH)


## Keep the walk interruptible. A catch cancels the entire patrol, including
## the wait at the grille, so no delayed action can override the retry.
func _watch_bay(delta: float) -> void:
	if _sees_returning_player():
		_patrol = Patrol.OFF
		_knock_out()
		return
	if _patrol in [Patrol.APPROACH, Patrol.CROSS, Patrol.LEAVE]:
		var target := LOUVRE_STOP if _patrol == Patrol.APPROACH else BAY_DOOR
		if _patrol == Patrol.LEAVE:
			target = BEYOND_BAY
		occupant.global_position = occupant.global_position.move_toward(target, Occupant.WALK_SPEED * delta)
		if occupant.global_position != target:
			return
		match _patrol:
			Patrol.APPROACH:
				_search(1.7, Patrol.LISTEN)
			Patrol.CROSS:
				occupant.face(BAY_DOOR + Vector3.FORWARD)
				_search(BAY_WATCH, Patrol.CHECK)
			Patrol.LEAVE:
				_patrol = Patrol.OFF
				gone(occupant, 0.1)
		return
	_linger -= delta
	if _linger > 0.0:
		return
	if _patrol == Patrol.LISTEN and player.is_crawling:
		legs_seen = true
		sound(beaten, Vector3(LOUVRE_STOP.x, 6.42, -1.45), 3.0, false, 6.0)
		Events.camera_shake_requested.emit(0.5)
		player.add_trauma(0.35)
		player.flashlight.flicker(0.6)
		_patrol = Patrol.STRIKE
		_linger = 1.1
		return
	occupant.act(Occupant.State.WITHDRAW)
	if _patrol == Patrol.CHECK:
		_walk_to(BEYOND_BAY, Patrol.LEAVE)
	else:
		_walk_to(BAY_DOOR, Patrol.CROSS)


func _sees_returning_player() -> bool:
	if player.is_crawling or player.is_input_locked() or not occupant.visible:
		return false
	var eye := occupant.global_position + Vector3.UP * 1.55
	var chest := player.global_position + Vector3.UP * 1.2
	var offset := chest - eye
	if absf(offset.y) > 1.2 or offset.length_squared() > 25.0:
		return false
	var horizontal := Vector3(offset.x, 0, offset.z)
	if horizontal.length_squared() > 0.49 and horizontal.normalized().dot(-occupant.global_basis.z) < 0.34:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, chest, 1, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _knock_out() -> void:
	_caught = true
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	player.look_toward(occupant.global_position + Vector3.UP * 1.5, 0.14)
	occupant.shriek()
	occupant.pounce(occupant.global_position, player.camera, 0.28)
	await occupant.reached
	Events.camera_shake_requested.emit(0.9)
	Events.screen_fade_requested.emit(true, 0.06)
	await wait(1.2)
	occupant.vanish()
	player.global_position = STORE_RETRY
	player.rotation.y = PI / 2.0
	player.head.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	legs_passed = false
	legs_seen = false
	_caught = false
	player.unlock_input(LOCK)
	Events.screen_fade_requested.emit(false, 0.5)


func _operate(_by: Node3D) -> void:
	if solved or _caught or not _use.enabled:
		return
	if not has(StoryFlags.MAYA_LUNGED):
		_use.enabled = false
		await _lunge()
		_need_fuse()
		_use.enabled = true
	elif has(StoryFlags.STAIR_FUSE_FITTED):
		_use.enabled = false
		await breaker.reset()
		sound(STRIKE, breaker.global_position)
		breaker.light_lamp(RESTORED)
		for name_on_wall: String in ["Corridor2_12", "Landing2", "Half2", "Landing3"]:
			var lamp := lights.get_node(name_on_wall) as PoweredLight
			lamp.set_powered(lamp.should_be_lit())
			lamp.burst(0.5)
		solved = true
		flag(StoryFlags.STAIRS_FREED)
		objective("Room 407")
	elif GameState.has_item(&"stair_fuse"):
		GameState.remove_item(&"stair_fuse")
		breaker.fit_fuse()
		sound(TRIP, breaker.global_position)
		flag(StoryFlags.STAIR_FUSE_FITTED)
		_use.prompt = "Reset the stair breaker"
	else:
		_need_fuse()


func _need_fuse() -> void:
	if GameState.has_item(&"stair_fuse"):
		_use.prompt = "Fit the spare fuse"
	else:
		_use.prompt = "Fuse missing"


func _lunge() -> void:
	player.lock_input(LOCK)
	var from := player.global_position + Vector3(3.8, 0.0, 0.0)
	from.z = -0.8
	sound(TRIP, from, -3.0)
	await player.look_toward(from + Vector3.UP * 1.45, 0.62)
	sighting.emit()
	maya.pounce(from, player.camera, 0.48)
	await maya.reached
	Events.camera_shake_requested.emit(0.7)
	Events.screen_fade_requested.emit(true, 0.04)
	await wait(0.32)
	maya.vanish()
	(lights.get_node("Corridor2_12") as PoweredLight).set_powered(false)
	player.flashlight.set_on(false, false)
	Events.screen_fade_requested.emit(false, 0.5)
	player.unlock_input(LOCK)
	flag(StoryFlags.MAYA_LUNGED)
