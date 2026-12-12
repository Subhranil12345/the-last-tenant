class_name StandInMan
extends Node3D
## The protagonist's body: tools/blender/build_protagonist.py's MetaHuman man
## (a dark navy rain jacket, jeans, trainers, a shoulder bag), replacing the capsule stand-in
## (owner, 10 Dec 2026: the man in the false clips "looks shit"). Used for his
## own body (seen only by 307's TV feed: CameraLayers.BODY), for his double in
## the corridor and in the false clips, and for him sitting on 307's cot.
##
## Feet at the origin, facing -Z. Sitting, he sits on the edge of something
## `seat_height` high (the model's sitting poses are made for 0.45 m).
## His own body (`follow` set to the player) walks when the player walks and
## holds the camcorder the way the first-person arm does.

enum Pose { STANDING, SITTING }

const MODEL := preload("res://assets/models/people/protagonist/Protagonist.glb")
const CAMCORDER := preload("res://assets/models/camcorder/Camcorder_Handheld.glb")
## His arm in the camcorder's frame: only its strap is used here (over the
## back of his hand, in place of the camcorder's own, which his hand goes under).
const ARM := preload("res://assets/models/people/protagonist/Protagonist_Arm.glb")
## The model's sitting poses put his seat this high.
const MODEL_SEAT := 0.45
## How fast his Walk clip walks at speed 1 (MetaHuman's motion capture, in
## place: the planted foot slides back at this pace; measured by
## tools/blender/mh_measure.py, 12 Dec 2026).
const WALK_SPEED := 1.90
const BLEND := 0.25

@export var pose: Pose = Pose.STANDING:
	set(value):
		pose = value
		_refresh()
## His head bowed (sitting on the cot, the double before it looks up).
@export var head_down: bool = false:
	set(value):
		head_down = value
		_refresh(_next_blend)
		_next_blend = BLEND
@export var seat_height: float = 0.45:
	set(value):
		seat_height = value
		_refresh()
## The camcorder in his right hand, held lowered (his own body).
@export var holds_camcorder: bool = false:
	set(value):
		holds_camcorder = value
		_refresh()
## A body to walk with: when it moves, he walks (his own body, under Player).
@export var follow: CharacterBody3D

## Walking on the spot (a scene moves him), or following `follow`.
var walking: bool = false:
	set(value):
		if walking != value:
			walking = value
			_refresh()

var _model: Node3D
var _anim: AnimationPlayer
var _camcorder: Node3D
var _layers: int = 1
var _shadows: bool = true
var _held: bool = false          # an animation is held at a time (hold_walk), not playing
var _next_blend: float = BLEND


func _ready() -> void:
	_model = MODEL.instantiate() as Node3D
	_model.name = "Model"
	_model.rotation.y = PI                       # the model faces +Z; he faces -Z
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var socket := _model.find_child("CamcorderSocket", true, false) as Node3D
	if socket:
		_camcorder = CAMCORDER.instantiate() as Node3D
		_camcorder.name = "Camcorder"
		socket.add_child(_camcorder)
		(_camcorder.find_child("Camcorder_Handheld_Strap", true, false) as Node3D).visible = false
		var strap := ARM.instantiate() as Node3D
		strap.name = "HandStrap"
		_camcorder.add_child(strap)
		for mesh: MeshInstance3D in strap.find_children("*", "MeshInstance3D", true, false):
			mesh.visible = String(mesh.name).ends_with("Strap")
	seen_by(_layers, _shadows)
	_refresh(0.0)
	set_physics_process(follow != null)


func _physics_process(_delta: float) -> void:
	if follow:
		walking = Vector2(follow.velocity.x, follow.velocity.z).length() > 0.25


## Which cameras see him (a bitmask of render layers). `shadows` off for a
## figure only some cameras see.
func seen_by(layers: int, shadows: bool = false) -> void:
	_layers = layers
	_shadows = shadows
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lifts his bowed head over `seconds` (he looks up at whoever is filming).
func raise_head(seconds: float) -> void:
	_next_blend = 0.0
	head_down = true
	_next_blend = seconds
	head_down = false


## Walking, held at `t` seconds into the cycle (a tape that is paused holds
## him mid-stride). `speed` scales the cycle (1: the clip's own pace,
## WALK_SPEED metres a second).
func hold_walk(t: float, speed: float = 1.0) -> void:
	if _anim == null:
		return
	var name := current_animation_name(true)
	if _anim.assigned_animation != name:
		_anim.play(name)
	_anim.pause()
	_held = true
	_anim.seek(fposmod(t * speed, _anim.get_animation(name).length), true)


## The animation his pose and state call for.
func current_animation_name(walk: bool = walking) -> StringName:
	if pose == Pose.SITTING:
		return &"SitBowed" if head_down else &"Sit"
	if walk:
		return &"FilmWalk" if holds_camcorder else &"Walk"
	if head_down:
		return &"Bowed"
	return &"Film" if holds_camcorder else &"Idle"


func _refresh(blend: float = BLEND) -> void:
	if not is_node_ready() or _anim == null:
		return
	if _camcorder:
		_camcorder.visible = holds_camcorder and pose == Pose.STANDING
	_model.position.y = seat_height - MODEL_SEAT if pose == Pose.SITTING else 0.0
	var name := current_animation_name()
	if _held or _anim.current_animation != name:
		_held = false
		_anim.play(name, blend)
