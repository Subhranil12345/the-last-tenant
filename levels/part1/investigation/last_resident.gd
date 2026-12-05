class_name LastResident
extends InvestigationBeat
## Scene 7, the last resident (docs/investigation/02 v2). Back at the desk the
## drawer that was locked stands open (props/decor/drawer_cabinet.gd); his
## papers are on the desk (Building/Investigation/DeskRecords): the residents'
## register (Maya Sen, 307: no move-out, keys not returned), the night log,
## the complaint sheet, the missing-person notice, the maintenance file. The
## building's keys are in the drawer: the basement and the generator room.

@export var residents_register: ExamineItem
## The basement's door: the keys open it wide (it swings into the hall, so
## ajar it would sweep into him coming back out).
@export var basement_door: Door
@export var lines_on_register: Array[DialogueLine] = []


func _ready() -> void:
	residents_register.examined.connect(_on_register, CONNECT_ONE_SHOT)
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.BASEMENT_KEYS_TAKEN:
			objective("Go down to the basement")
			_open_wide())


func _on_register(_item: ItemData) -> void:
	flag(&"residents_register_read")
	await say(lines_on_register)


func _open_wide() -> void:
	await get_tree().process_frame                  # after the door has unlocked itself
	if basement_door:
		basement_door.open()
