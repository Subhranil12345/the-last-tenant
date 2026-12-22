class_name WayOut
extends InvestigationBeat
## S11: in the yard the window from his first night outside lights again.
## One blink later he is back on 4F. The Occupant comes towards him.
## Every door leads to 407; the register has followed him there.

const LOCK := &"way_out"

@export var register: ExamineItem
@export var occupant: Occupant
@export var window_glow: Node3D
@export var tv: HauntedTV
@export var end_card: CanvasLayer
@export var knocks: AudioStream
@export var knock: AudioStream
## Doors on the 3rd floor's corridor (Building/Doors): going to any of them
## lets him into 407.
@export var doors: Node3D
## Closer than this to a doorway's middle: walking the corridor's middle line
## stays 0.9 m from every door; stepping into a door's recess comes within 0.4.
@export var door_reach: float = 0.6
@export_multiline var register_line: String = "The last line is new. My own name, in my handwriting.\nRoom 407. No move-out date."
## What his name in the row will be (not shown).
@export var register_placeholder: String = "[His name in 407's row: TBD]"

enum Stage { WAITING, ENTRANCE, YARD, CORRIDOR, ROOM, DONE }
var stage: Stage = Stage.WAITING
var _jumping: bool = false


func _ready() -> void:
	end_card.visible = false
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.GENERATOR_RUNNING:
			stage = Stage.ENTRANCE
			flag(StoryFlags.ESCAPE_STARTED)
			objective("Get out"))


func resume() -> void:
	if has(StoryFlags.LOOPED_TO_THIRD):
		_back_on_the_third()
	elif has(StoryFlags.GENERATOR_RUNNING):
		stage = Stage.ENTRANCE


func _physics_process(_delta: float) -> void:
	if _jumping or player == null:
		return
	var at := player.global_position
	match stage:
		Stage.ENTRANCE:
			if at.z > 12.1 and absf(at.y) < 0.6:
				stage = Stage.YARD
				_return_from_yard()
		Stage.CORRIDOR:
			if at.y < 7.6:
				_jump(&"ThirdFloorArrive")             # down the stairs: the same corridor
			elif at.x > 21.0 and at.z > 1.3:
				stage = Stage.ROOM
				_enter_room()
			elif _at_a_door(at):
				stage = Stage.ROOM
				_enter_room(true)


func _return_from_yard() -> void:
	player.lock_input(LOCK)
	var window := mark(&"WindowFigure").global_position + Vector3.UP * 1.5
	await wait(1.0)
	window_glow.visible = true
	# Up against the building the reveals hide the glass. Let the light spill
	# across its bars and the underside of the sunshade.
	var spill := OmniLight3D.new()
	spill.light_color = Color(1.0, 0.55, 0.27)
	spill.light_energy = 4.0
	spill.omni_range = 2.4
	spill.shadow_enabled = true
	window_glow.add_child(spill)
	spill.global_position = window + Vector3.BACK * 1.1
	sound(knock, window, 1.0, false, 21.0)
	await player.look_toward(window, 1.6)
	await wait(0.8)
	var voice := VoiceIndex.lookup("", TextTable.en("line.he.anyone_here"))
	sound(voice, window, -2.0, false, 22.0)
	caption("[Your voice, from upstairs]", voice.get_length())
	await wait(voice.get_length() + 0.5)
	window_glow.visible = false
	await _jump(&"ThirdFloorArrive")
	flag(StoryFlags.LOOPED_TO_THIRD)
	_back_on_the_third()


func _back_on_the_third() -> void:
	stage = Stage.CORRIDOR
	_stand_the_figure()
	(doors.get_node("Door_307") as Door).open()
	hint("The light was in 407.", 5.0)


func _enter_room(through_other_door: bool = false) -> void:
	if occupant.visible:
		occupant.vanish()
	if through_other_door:
		await _jump(&"Genkan307Arrive")
	(doors.get_node("Door_307") as Door).slam_shut()
	_lay_register()
	tv.set_on(true, false)
	hint("The caretaker's register. Here?", 4.0)


func _at_a_door(at: Vector3) -> bool:
	if doors == null:
		return false
	for door: Node in doors.get_children():
		var d := door as Node3D
		if d == null or d.name == &"Door_307" or absf(d.global_position.y - 9.0) > 0.1 or not d.name.begins_with("Door_"):
			continue
		# The hinge is at one jamb; the doorway's middle is half a metre along X.
		var middle := d.global_position + Vector3(0.5, 0.0, 0.0)
		if Vector2(at.x - middle.x, at.z - middle.z).length() < door_reach:
			return true
	return false


func _stand_the_figure() -> void:
	var end := mark(&"ThirdFloorArrive").global_position + Vector3.RIGHT * 11.0
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(end, player.global_position)
	occupant.act(Occupant.State.OBSERVE, &"way_out")
	await occupant.limp_to(end - Vector3.RIGHT * 1.45)
	await gone(occupant, 0.6)


func _jump(where: StringName) -> void:
	_jumping = true
	player.lock_input(LOCK)
	Events.screen_fade_requested.emit(true, 0.85)
	await wait(1.05)
	var m := mark(where)
	player.global_position = m.global_position + Vector3.UP * 0.02
	player.rotation.y = m.global_rotation.y
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	await wait(0.45)
	Events.screen_fade_requested.emit(false, 1.0)
	await wait(1.05)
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
