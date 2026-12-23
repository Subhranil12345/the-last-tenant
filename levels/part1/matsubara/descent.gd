class_name Descent
extends InvestigationBeat
## S9-S10 of Matsubara Heights. The Occupant says what it is doing (basement
## STALK; the chase PURSUE, SEARCH, WITHDRAW).
##
##   S9 the lobby   out of the Flight he comes down to 1F: the entrance's
##                  auto-lock doors are shut and dead (props/door/
##                  auto_lock_door.gd; the television showed him, and the
##                  caretaker's notice beside them says what opens them), so he
##                  goes down: the basement door opened with the power cut.
##   S10 the hunt   Half way down, steps on the stairs above him: it has
##                  followed him from upstairs. One look up at it, and he runs:
##                  down, through the basement door, into the hall, where the
##                  lamps die behind him and it loses him. He hides there. (It
##                  used to be standing in the hall, with Maya: the owner, 23
##                  Dec 2026, "Maya appears for no reason ... we can build the
##                  chase up to hide there".) Caught, he is back at the top of
##                  the stairs.

@export var occupant: Occupant
@export var chase: Chase
@export var almirahs: Node3D
@export var drums: Node3D
## Building/Lights and Building/Emergency: the lamps that go dark behind him.
@export var lights: Node3D
@export var emergency: Node3D
@export var restart_black: float = 2.0

enum Stage { WAITING, LOBBY, HALL, HUNT, HIDING, GENERATOR, DONE }
var stage: Stage = Stage.WAITING
var deaths: int = 0

const LOCK := &"descent"


func _ready() -> void:
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.ESCAPED_307:
			stage = Stage.LOBBY)
	chase.caught.connect(_on_caught)
	chase.escaped.connect(_on_escaped)


func resume() -> void:
	if has(StoryFlags.OCCUPANT_HUNT_SURVIVED):
		stage = Stage.GENERATOR
	elif has(&"occupant_seen"):
		stage = Stage.HALL                             # he walks in on it again
	elif has(StoryFlags.ESCAPED_307):
		stage = Stage.LOBBY


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var at := player.global_position
	match stage:
		Stage.LOBBY:
			if at.y < 0.4 and at.y > -0.4:
				stage = Stage.HALL
				objective("Get the power back")
		Stage.HALL:
			if at.y < -1.05 and at.z < -3.4:
				hunt()
		Stage.HUNT:
			if at.y < -2.5 and at.x > 4.3:
				stage = Stage.HIDING
				objective("Hide")
				_lamps_die()


func hunt() -> void:
	stage = Stage.HUNT
	flag(&"occupant_seen")
	# A foot catches the rail above. Give him the turn back before it runs.
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	var top := chase.start_marker.global_position
	sound(preload("res://assets/audio/sfx/stair_rail.wav"), top, 1.0)
	caption("[Footsteps on the stairs above]", 1.8)
	await player.look_toward(top + Vector3.UP * 1.3, 0.48)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(top, player.global_position)
	occupant.act(Occupant.State.STALK, &"basement")
	await wait(0.82)
	occupant.shriek()
	await player.look_toward((chase.ways.get_node("MA-1") as Node3D).global_position + Vector3.UP * 1.16, 0.35)
	player.unlock_input(LOCK)
	flag(StoryFlags.SPRINT_UNLOCKED)
	hint("Hold {sprint}", 2.5)
	await wait(1.65)
	chase.start()


func _all_lamps() -> Array[PoweredLight]:
	var all: Array[PoweredLight] = []
	for group: Node3D in [lights, emergency]:
		if group == null:
			continue
		for node: Node in group.find_children("*", "Light3D", true, false):
			if node is PoweredLight:
				all.append(node as PoweredLight)
	return all


func _basement_lamps() -> Array[PoweredLight]:
	var found: Array[PoweredLight] = []
	for light in _all_lamps():
		if light.global_position.y < -0.5 and light.is_powered:
			found.append(light)
	found.sort_custom(func(a: PoweredLight, b: PoweredLight) -> bool: return a.global_position.x < b.global_position.x)
	return found


func _lamps_die() -> void:
	for light in _basement_lamps():
		if stage != Stage.HIDING:
			return
		light.set_powered(false)
		await wait(0.45)


func _lamps_back() -> void:
	for light in _all_lamps():
		light.set_powered(light.should_be_lit())


func _spots() -> Array[HidingSpot]:
	var all: Array[HidingSpot] = []
	for group: Node3D in [almirahs, drums]:
		for spot: Node in group.get_children():
			if spot is HidingSpot:
				all.append(spot as HidingSpot)
	return all


func _on_caught() -> void:
	stage = Stage.WAITING
	deaths += 1
	player.lock_input(LOCK)
	occupant.shriek()
	player.add_trauma(0.8)
	Events.screen_fade_requested.emit(true, 0.15)
	await wait(restart_black)
	chase.stop()
	for spot in _spots():
		spot.reset()
	_lamps_back()
	var point := Checkpoints.TABLE[Checkpoints.index_of(&"occupant_seen")]
	player.global_position = point.at
	player.rotation.y = deg_to_rad(point.yaw as float)
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	objective("Get the power back")
	Events.screen_fade_requested.emit(false, 1.0)
	await wait(1.0)
	player.unlock_input(LOCK)
	stage = Stage.HALL
	if chase.saw_him_hide:
		hint("It saw you get in. Lose it first, then hide", 6.0)


func _on_escaped() -> void:
	occupant.vanish()
	_lamps_back()
	stage = Stage.GENERATOR
	flag(StoryFlags.OCCUPANT_HUNT_SURVIVED)
	objective("Get the power back")
