class_name MayaGhost
extends Node3D
## Maya's ghost (owner, 3 Dec 2026: "the ghost of Maya should pounce on him at
## the stairs at the junction between the first and second floor"). Hidden
## until a beat calls her.
##
## The figure is tools/blender/build_maya.py's (MetaHuman since 12 Dec 2026; her look approved by
## the owner the same day: long loose black hair, a plain off-white salwar
## kameez, pale skin). Its AnimationPlayer has "Idle" and "Pounce" (into a
## lunge at you in 0.27 s, screaming, then holding it, shaking), and "Run" and
## "Walk" for the chase (levels/part1/chase.gd moves her).

signal reached

## Her scream as she comes. [Placeholder sound: tools/audio/gen_scene4_sfx.py.]
@export var scream: AudioStream
## How far in front of his eyes her eyes stop (metres).
@export var stop_short: float = 0.22
## Her eyes in this node's frame while she lunges (build_maya.py prints it):
## up from her feet and forward (-Z) of them.
@export var eye_offset: Vector3 = Vector3(0.0, 1.431, -0.326)

@onready var _voice: AudioStreamPlayer3D = $Voice


func _ready() -> void:
	visible = false


## Appears at `from` and rushes at `camera`, reaching it in `seconds` (she
## speeds up all the way), screaming. Emits `reached` with her face at his.
func pounce(from: Vector3, camera: Camera3D, seconds: float) -> void:
	global_position = from
	face(camera.global_position)
	visible = true
	play(&"Pounce")
	if scream:
		_voice.stream = scream
		_voice.play()
	# She stutters into view, as if the dark can't hold her still.
	for i in 2:
		visible = false
		await get_tree().create_timer(0.04, false).timeout
		visible = true
		await get_tree().create_timer(0.06, false).timeout
	var eyes := camera.global_position - camera.global_basis.z * stop_short
	var target := eyes - global_basis * eye_offset
	var tween := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "global_position", target, maxf(seconds - 0.2, 0.05))
	await tween.finished
	reached.emit()


## Stands at `at`, facing `point`, swaying, her head to one side.
func appear(at: Vector3, point: Vector3) -> void:
	global_position = at
	face(point)
	visible = true
	play(&"Idle")


func vanish() -> void:
	visible = false
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		player.stop()


## Plays one of the model's animations (Idle, Pounce, Run, Walk) from its start.
func play(animation: StringName) -> void:
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(animation):
			player.play(animation)
			player.seek(0.0, true)


## Turns her (about the vertical) to face `point`.
func face(point: Vector3) -> void:
	var to := point - global_position
	rotation.y = atan2(-to.x, -to.z)
