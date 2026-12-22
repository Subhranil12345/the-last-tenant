class_name Descent
extends InvestigationBeat
## S9-S10 of Matsubara Heights. S9 staged in M2 (no caption, no black: his
## torch and the battery lamps fail together while the building moves him);
## M3 builds the chase's routes, hiding places and checkpoint properly. The
## Occupant says what it is doing (basement STALK; the chase PURSUE, SEARCH,
## WITHDRAW).
##
##   S9 the stairs  the power is out (Room407). Going down, the first landing
##                  he comes to is the floor he just left: the same sign,
##                  again. In the lobby the entrance's auto-lock doors are
##                  shut and dead (props/door/auto_lock_door.gd), so he goes
##                  down: the basement door opened with the power cut.
##   S10 the hunt   in the hall, the Occupant at its stairs end, between him and
##                  the way out; the lamps die from the far end and it comes
##                  (levels/part1/chase.gd): hide in an almirah or the drum. It
##                  searches; Maya shows him the turn to the safe almirah, for
##                  a moment, pale and still, and is gone. Found: black, and he is back at the
##                  checkpoint. Not found: it goes, the lamps come back: the
##                  generator (props/generator/generator_set.gd) runs, and the
##                  entrance opens (generator_running).

@export var occupant: Occupant
@export var maya: MayaGhost
@export var chase: Chase
@export var almirahs: Node3D
@export var drums: Node3D
## Building/Lights and Building/Emergency: the lamps that die from the far end.
@export var lights: Node3D
@export var emergency: Node3D
## Where he is in the hall when it shows itself (x past this).
@export var hunt_from_x: float = 10.0
@export var restart_black: float = 2.0

enum Stage { WAITING, STAIRS, LOBBY, HALL, HUNT, GENERATOR, DONE }
var stage: Stage = Stage.WAITING
var deaths: int = 0
var _jumping: bool = false

const LOCK := &"descent"


func _ready() -> void:
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.ESCAPED_307:
			stage = Stage.STAIRS)
	chase.caught.connect(_on_caught)
	chase.escaped.connect(_on_escaped)


func resume() -> void:
	if has(StoryFlags.OCCUPANT_HUNT_SURVIVED):
		stage = Stage.GENERATOR
	elif has(&"occupant_seen"):
		stage = Stage.HALL                             # he walks in on it again
	elif has(StoryFlags.ESCAPED_307):
		stage = Stage.STAIRS


func _physics_process(_delta: float) -> void:
	if _jumping or player == null:
		return
	var at := player.global_position
	match stage:
		Stage.STAIRS:
			# First landing he comes down to: the 1st floor's, coming off flight A.
			if at.y > 2.6 and at.y < 3.4 and at.x < 1.6 and at.z > -1.7 and at.z < -0.2:
				stage = Stage.LOBBY
				_same_floor_again()
		Stage.LOBBY:
			if at.y < 0.4 and at.y > -0.4:
				stage = Stage.HALL
				objective("Find the generator")
		Stage.HALL:
			if at.y < -2.5 and at.x > hunt_from_x and at.z < 2.5:
				stage = Stage.HUNT
				hunt(true)


## The building puts him back on the floor he just left: the sign on the
## landing reads that floor again. His torch dies and the battery lamps round
## him gutter out together for a breath; in that dark he is a floor higher,
## walking on as he was.
func _same_floor_again() -> void:
	_jumping = true
	var near := _lamps_near(player.global_position, 9.0)
	var torch_was_on := player.flashlight.is_on
	for lamp in near:
		lamp.set_powered(false)
	if torch_was_on:
		player.flashlight.set_on(false, false)
	await wait(0.18)
	player.global_position += Vector3(0.0, 3.0, 0.0)
	await wait(0.22)
	for lamp in near:
		lamp.set_powered(lamp.should_be_lit())
	if torch_was_on:
		player.flashlight.set_on(true, false)
		player.flashlight.flicker(0.5)
	flag(StoryFlags.STAIRS_LOOPED)
	_jumping = false


## The lit lamps within `metres` of `at` (on either floor of the jump).
func _lamps_near(at: Vector3, metres: float) -> Array[PoweredLight]:
	var near: Array[PoweredLight] = []
	for light in _all_lamps():
		if light.is_powered and light.global_position.distance_to(at) < metres + 3.0:
			near.append(light)
	return near


# --- S10 -----------------------------------------------------------------------------

func hunt(first: bool) -> void:
	flag(&"occupant_seen")
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(mark(&"OccupantFar").global_position, player.global_position)
	occupant.act(Occupant.State.STALK, &"basement")
	_maya_marks_the_turn()
	await wait(1.6 if first else 1.0)
	await _lamps_die()
	chase.start_marker.global_position = occupant.global_position
	flag(StoryFlags.SPRINT_UNLOCKED)
	occupant.shriek()                                  # and it comes
	chase.start()
	objective("Hide")
	if first:
		hint("Run ({sprint}). Hide: an almirah or the drum ({interact}).", 6.0)


## Maya at the turn to the safe almirah, facing it: there for a moment, once
## he has seen her (or a few seconds), then gone. She points the way; she
## does not stay to watch.
func _maya_marks_the_turn() -> void:
	var at := mark(&"MayaJunction").global_position
	var safe := almirahs.get_node_or_null(^"Almirah4") as Node3D
	maya.appear(at, safe.global_position if safe else player.global_position)
	maya.play(&"Idle")
	await until(func() -> bool: return looking_at(at + Vector3.UP * 1.4) > 0.75, 4.0)
	await wait(1.2)
	await gone(maya, 1.0)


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
	found.sort_custom(func(a: PoweredLight, b: PoweredLight) -> bool: return a.global_position.x > b.global_position.x)
	return found


func _lamps_die() -> void:
	for light in _basement_lamps():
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
	deaths += 1
	occupant.shriek()
	player.add_trauma(0.8)
	Events.screen_fade_requested.emit(true, 0.15)
	await wait(restart_black)
	chase.stop()
	maya.vanish()
	for spot in _spots():
		spot.reset()
	_lamps_back()
	var at := mark(&"Checkpoint")
	player.global_position = at.global_position
	player.rotation.y = at.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 1.0)
	await wait(2.0)
	hunt(false)


func _on_escaped() -> void:
	occupant.vanish()
	maya.vanish()
	_lamps_back()
	stage = Stage.GENERATOR
	flag(StoryFlags.OCCUPANT_HUNT_SURVIVED)
	objective("Start the generator")
