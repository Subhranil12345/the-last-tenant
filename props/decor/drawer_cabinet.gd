class_name DrawerCabinet
extends Node3D
## The watchman's steel drawer cabinet beside the lobby desk (The
## Investigation: docs/investigation/02 v2, Scenes 1 and 7). Its top drawer is
## locked when he arrives ("Locked", it rattles). When `open_flag` is set (after
## Maya on the stairs) it stands pulled out, and what was in it (its children
## under Drawer/Contents) can be taken: the building's keys. Nobody is seen
## opening it: doors found open after being locked are the Occupant's habit.
##
## [PLACEHOLDER model: boxes, until a kit piece is made.]

@export var open_flag: StringName = &"maya_apparition_seen"
@export var rattle_sound: AudioStream
## How far the drawer stands out (metres).
@export var pull: float = 0.3

@onready var _drawer: Node3D = $Drawer
@onready var _contents: Node3D = $Drawer/Contents
@onready var _interactable: Interactable = $Interactable
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	_interactable.interacted.connect(_on_tried)
	GameState.flag_changed.connect(_on_flag_changed)
	_show(GameState.has_flag(open_flag))


func is_open() -> bool:
	return _drawer.position.z > 0.01


func _on_tried(_by: Node3D) -> void:
	if rattle_sound:
		_audio.stream = rattle_sound
		_audio.pitch_scale = randf_range(1.05, 1.15)
		_audio.play()


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == open_flag:
		_show(value)


func _show(open: bool) -> void:
	_drawer.position.z = pull if open else 0.0
	_interactable.enabled = not open
	_contents.visible = open
	for item: Node in _contents.get_children():
		for area: Interactable in item.find_children("*", "Interactable", true, false):
			area.enabled = open
		if item is Interactable:
			(item as Interactable).enabled = open
