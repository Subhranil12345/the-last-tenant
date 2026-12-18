class_name WayOut
extends InvestigationBeat
## S11 of Matsubara Heights, the way out. The tall figure says what it is
## doing (Occupant.act: way_out OBSERVE, never closer).
##
##   the doors  the generator runs: the entrance's auto-lock doors open. He
##              goes out through them, and is on the 3rd floor's corridor
##              (it reads 4F). At its far end the tall figure stands; once
##              seen, it is gone when he looks away, or if he comes near
##              (never close: decision D11). Down the
##              stairs: the same corridor again. Every flat door he goes to
##              lets him into 407's genkan.
##   407        the tenant register lies open by the TV, his name in 407's row
##              (his name: TBD). Three knocks at the door; a pause; a fourth.
##              Black. The title.

const LOCK := &"way_out"

@export var register: ExamineItem
@export var tall_figure: Occupant
@export var end_card: CanvasLayer
@export var knocks: AudioStream
@export var knock: AudioStream
## Doors on the 3rd floor's corridor (Building/Doors): going to any of them
## lets him into 407.
@export var doors: Node3D
## Closer than this to a doorway's middle: walking the corridor's middle line
## stays 0.9 m from every door; stepping into a door's recess comes within 0.4.
@export var door_reach: float = 0.6
@export var figure_too_close: float = 7.0
@export_multiline var register_line: String = "The last line is new, in a hand like his own: his own name, and 407. No date."
## What his name in the row will be (not shown).
@export var register_placeholder: String = "[His name in 407's row: TBD]"

enum Stage { WAITING, ENTRANCE, CORRIDOR, ROOM, DONE }
var stage: Stage = Stage.WAITING
var _jumping: bool = false
var _figure_seen: bool = false


func _ready() -> void:
	end_card.visible = false
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.GENERATOR_RUNNING:
			stage = Stage.ENTRANCE
			flag(StoryFlags.ESCAPE_STARTED)
			objective("Get out"))


func _physics_process(_delta: float) -> void:
	if _jumping or player == null:
		return
	var at := player.global_position
	match stage:
		Stage.ENTRANCE:
			# Out through the entrance's doorway (x 3..5 in the street facade).
			if at.z > 8.45 and at.x > 2.8 and at.x < 5.2 and absf(at.y) < 0.6:
				stage = Stage.CORRIDOR
				_jump(&"ThirdFloorArrive")
				flag(StoryFlags.LOOPED_TO_THIRD)
				_stand_the_figure()
		Stage.CORRIDOR:
			# Seen, and he looks away: it is gone (never close; never waits to
			# be stared at).
			if tall_figure.visible:
				var head := tall_figure.global_position + Vector3.UP * 2.0
				_figure_seen = _figure_seen or looking_at(head) > 0.9
				if at.distance_to(tall_figure.global_position) < figure_too_close or (_figure_seen and looking_at(head) < 0.4):
					tall_figure.vanish()
			if at.y < 7.6:
				_jump(&"ThirdFloorArrive")             # down the stairs: the same corridor
			elif _at_a_door(at):
				stage = Stage.ROOM
				tall_figure.vanish()
				_jump(&"Genkan307Arrive")
				_lay_register()


func _at_a_door(at: Vector3) -> bool:
	if doors == null:
		return false
	for door: Node in doors.get_children():
		var d := door as Node3D
		if d == null or absf(d.global_position.y - 9.0) > 0.1 or not d.name.begins_with("Door_"):
			continue
		# The hinge is at one jamb; the doorway's middle is half a metre along X.
		var middle := d.global_position + Vector3(0.5, 0.0, 0.0)
		if Vector2(at.x - middle.x, at.z - middle.z).length() < door_reach:
			return true
	return false


func _stand_the_figure() -> void:
	var end := mark(&"CorridorEnd3")
	tall_figure.seen_by(Occupant.Seen.EVERYONE)
	tall_figure.appear(end.global_position, player.global_position)
	tall_figure.act(Occupant.State.OBSERVE, &"way_out")
	tall_figure.play(&"Idle")
	_figure_leaves()


## Seen, it stays a moment and is gone.
func _figure_leaves() -> void:
	var head := tall_figure.global_position + Vector3.UP * 2.0
	await until(func() -> bool: return not tall_figure.visible or looking_at(head) > 0.9, 8.0)
	await wait(2.0)
	await gone(tall_figure, 1.0)


func _jump(where: StringName) -> void:
	_jumping = true
	player.lock_input(LOCK)
	Events.screen_fade_requested.emit(true, 0.18)
	await wait(0.22)
	var m := mark(where)
	player.global_position = m.global_position + Vector3.UP * 0.02
	player.rotation.y = m.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 0.24)
	await wait(0.5)
	player.unlock_input(LOCK)
	_jumping = false


## The register from the caretaker's desk lies open in 407 now, his name in
## the room's row.
func _lay_register() -> void:
	var page := register.item.duplicate() as ItemData
	page.description = register_line
	page.placeholder = register_placeholder
	register.item = page
	var at := mark(&"Register307")
	register.global_position = at.global_position + Vector3.UP * 0.01
	register.rotation.y = at.global_rotation.y
	register.examined.connect(func(_i: ItemData) -> void: _end(), CONNECT_ONE_SHOT)
	# "Get out" is never ticked: he did not get out (a cold playtest, 18 Dec
	# 2026, saw it ticked as he was pulled back in). It stays to the end.


func _end() -> void:
	if stage == Stage.DONE:
		return
	stage = Stage.DONE
	flag(StoryFlags.HIS_NAME_IN_REGISTER)
	await wait(1.5)
	var door := mark(&"Genkan307Arrive").global_position + Vector3(0.0, 1.3, -0.9)
	sound(knocks, door, 0.0, false, 6.0)
	await wait(5.0)
	sound(knock, door, 0.0, false, 6.0)
	await wait(1.4)
	player.lock_input(LOCK)
	Events.screen_fade_requested.emit(true, 0.6)
	await wait(1.5)
	flag(StoryFlags.TRAPPED_IN_307)
	end_card.visible = true
