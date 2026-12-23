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
const LOUVRE_ON := Vector3(16.0, 6.0, -0.72)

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


func _physics_process(_delta: float) -> void:
	if not legs_passed and player.is_crawling and has(StoryFlags.HAS_STAIR_FUSE) \
			and player.global_position.y > 5.5 and player.global_position.x < 18.25:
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
		objective("Get the stair lights back on")


## The louvre is at the height of its shins.
func _legs_go_by() -> void:
	legs_passed = true
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(LOUVRE_FROM, LOUVRE_STOP)
	occupant.act(Occupant.State.STALK, &"duct")
	await occupant.limp_to(LOUVRE_STOP)
	occupant.play(&"Idle")
	occupant.act(Occupant.State.SEARCH)
	await wait(1.7)
	if player.is_crawling:                             # it knows
		legs_seen = true
		var louvre := Vector3(LOUVRE_STOP.x, 6.42, -1.45)
		sound(beaten, louvre, 3.0, false, 6.0)
		Events.camera_shake_requested.emit(0.5)
		player.add_trauma(0.35)
		player.flashlight.flicker(0.6)
		await wait(1.1)
	occupant.act(Occupant.State.WITHDRAW)
	await occupant.limp_to(LOUVRE_ON)
	await gone(occupant, 0.1)


func _operate(_by: Node3D) -> void:
	if solved or not _use.enabled:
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
		objective("Go up")
	elif GameState.has_item(&"stair_fuse"):
		GameState.remove_item(&"stair_fuse")
		breaker.fit_fuse()
		sound(TRIP, breaker.global_position)
		flag(StoryFlags.STAIR_FUSE_FITTED)
		_use.prompt = "Reset the stair breaker"
		objective("Reset the stair breaker")
	else:
		_need_fuse()


func _need_fuse() -> void:
	if GameState.has_item(&"stair_fuse"):
		_use.prompt = "Fit the spare fuse"
		objective("Get the stair lights back on")
	else:
		_use.prompt = "Fuse missing"
		objective("The breaker needs a fuse")


func _lunge() -> void:
	player.lock_input(LOCK)
	var from := player.global_position + Vector3(3.8, 0.0, 0.0)
	from.z = -0.8
	sound(TRIP, from, -3.0)
	await player.look_toward(from + Vector3.UP * 1.45, 0.62)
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
