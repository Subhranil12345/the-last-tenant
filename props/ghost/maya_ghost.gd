class_name MayaGhost
extends Node3D
## Maya's ghost, hidden until a beat calls her. The stair peek uses the
## Grin and Tangled shape keys on tools/blender/build_maya.py's figure.

signal reached

## Where the Pounce clip is in its lunge (frame 8 of 30): its first frames come
## out of the rest pose, arms straight out to the sides, and a cold playtest
## (18 Dec 2026) caught both figures in that T at the lens. A pounce starts
## here (build_maya.py / build_occupant.py `lunge`).
const POUNCE_LUNGE := 8.0 / 30.0
## lurk(): how high her eyes are over the floor, and how far she leans out (degrees).
const LURK_EYES := 1.42
const LURK_LEAN := 22.0

## Her broken cry at the breaker.
@export var scream: AudioStream
## Distinct performances, not cuts from the same laugh.
@export var laugh_sound: AudioStream
@export var answer: AudioStream
@export var ear: AudioStream
@export var bedroom: AudioStream
## How far in front of his eyes her eyes stop (metres).
@export var stop_short: float = 0.22
## Her eyes in this node's frame while she lunges (build_maya.py prints it):
## up from her feet and forward (-Z) of them.
@export var eye_offset: Vector3 = Vector3(0.0, 1.454, -0.243)

## How many times she has laughed and cried out (tests).
var laughs: int = 0
var cries: int = 0
var _laugh_id: int = 0
var _laugh_take: AudioStream
var _peeking := false
var _out := Vector3.ZERO
@onready var _rest_figure := ($Figure as Node3D).transform

@onready var _voice: AudioStreamPlayer3D = $Voice


func _ready() -> void:
	visible = false


## Appears at `from` and rushes at `camera`, reaching it in `seconds` (she
## speeds up all the way), screaming. Emits `reached` with her face at his.
func pounce(from: Vector3, camera: Camera3D, seconds: float, start: float = POUNCE_LUNGE) -> void:
	global_position = from
	face(camera.global_position)
	visible = true
	play(&"Pounce", 1.0, start)
	if scream:
		_voice.stream = scream
		_voice.volume_db = -4.0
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


## Walk out from cover instead of materialising on the final mark.
func walk_in(from: Vector3, to: Vector3, seconds: float) -> void:
	appear(from, to)
	play(&"Walk", 0.75)
	var walk := create_tween()
	walk.tween_property(self, "global_position", to, seconds)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.transparency = 1.0
		walk.parallel().tween_property(mesh, "transparency", 0.0, seconds * 0.65)
	await walk.finished
	play(&"Idle")


func turn_to(point: Vector3, seconds: float) -> void:
	var to := point - global_position
	var yaw := atan2(-to.x, -to.z)
	var turn := create_tween().set_trans(Tween.TRANS_SINE)
	turn.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, yaw), seconds)
	await turn.finished


## A single slow lean around the edge, not a step into the stairwell.
## The eye line is the pivot so the exposure stays the same across the flight.
func peek(corner: Vector3, eye: Vector3) -> void:
	_peeking = true
	play(&"Talk", 0.0)
	rotation = Vector3.ZERO
	var along := (corner - eye) * Vector3(1, 0, 1)
	var across := Vector3(along.z, 0.0, -along.x).normalized()
	var pivot := corner + along.normalized() * 0.18 + Vector3.UP * 1.33
	var face := pivot - across * 0.088
	var tilt := Basis.looking_at(eye - face) * Basis(Vector3.BACK, deg_to_rad(77.0))
	var figure := $Figure as Node3D
	var pose := tilt * _rest_figure.basis
	figure.transform = Transform3D(pose, _voice.position - pose * Vector3(0.01, 1.445, 0.093))
	global_position = pivot + across * 0.23 - _voice.position
	_expression(0.92, &"Tangled")
	visible = true
	var lean := create_tween().set_trans(Tween.TRANS_SINE)
	lean.tween_property(self, "global_position", face - _voice.position, 2.2)
	lean.parallel().tween_method(_expression.bind(&"Tangled"), 0.92, 1.0, 0.8).set_delay(1.4)
	await lean.finished


## Already there, half her face past a wall's edge, not moving (owner, 23 Dec
## 2026: "she should be already peeking when we reach there with minimal
## sound"). `corner`: the foot of the edge; `eye`: where he will see her from;
## `open`: which way the edge opens, across his view. `shown`: how far the
## middle of her face stands past the edge (m).
func lurk(corner: Vector3, eye: Vector3, open: Vector3, shown: float = 0.06) -> void:
	_peeking = true
	play(&"Talk", 0.0)
	rotation = Vector3.ZERO
	var along := ((corner - eye) * Vector3(1, 0, 1)).normalized()
	_out = (open - along * open.dot(along)).normalized()
	var middle := corner + along * 0.15 + Vector3.UP * LURK_EYES + _out * shown
	# Her head leans out past the edge, the rest of her upright behind it.
	var lean := deg_to_rad(LURK_LEAN) * signf(_out.dot(along.cross(Vector3.UP)))
	var figure := $Figure as Node3D
	var pose := Basis.looking_at(eye - middle) * Basis(Vector3.BACK, lean) * _rest_figure.basis
	figure.transform = Transform3D(pose, _voice.position - pose * Vector3(0.01, 1.445, 0.093))
	global_position = middle - _voice.position
	_expression(0.55, &"Tangled")
	visible = true


## Back behind the edge, all of her, and gone.
func draw_back(seconds: float) -> void:
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(self, "global_position", global_position - _out * 0.32, seconds)
	await back.finished
	vanish()


func grin(seconds: float = 1.55, amount: float = 1.0) -> void:
	var smile := create_tween().set_trans(Tween.TRANS_SINE)
	smile.tween_method(_expression.bind(&"Grin"), 0.0, amount, seconds)
	await smile.finished


func _expression(amount: float, shape: StringName) -> void:
	for mesh: MeshInstance3D in $Figure.find_children("*", "MeshInstance3D", true, false):
		var index := mesh.find_blend_shape_by_name(shape)
		if index >= 0:
			mesh.set_blend_shape_value(index, amount)


func vanish() -> void:
	visible = false
	if _peeking:
		_peeking = false
		($Figure as Node3D).transform = _rest_figure
		_expression(0.0, &"Tangled")
		_expression(0.0, &"Grin")
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		player.stop()


## Laughs from where she stands, seen or not, for `seconds` (0: to its end).
func laugh(take: AudioStream, volume_db: float, seconds: float = 0.0) -> void:
	laughs += 1
	_laugh_id += 1
	var this_laugh := _laugh_id
	_laugh_take = take
	_voice.stream = take
	_voice.volume_db = volume_db
	_voice.pitch_scale = 1.0
	_voice.play()
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false).timeout
		if this_laugh == _laugh_id:
			hush()


## Her laugh stops dead.
func hush() -> void:
	if is_laughing():
		_voice.stop()


## Is she laughing now.
func is_laughing() -> bool:
	return _voice.playing and _voice.stream == _laugh_take


## Cries out `words` (her line, aloud: the subtitle is the dialogue's). It
## goes on after she is gone.
func cry(words: AudioStream, volume_db: float = 2.0) -> void:
	if words == null:
		return
	cries += 1
	_laugh_id += 1
	_voice.stream = words
	_voice.volume_db = volume_db
	_voice.pitch_scale = 1.0
	_voice.play()


## Plays one of the model's animations (Idle, Pounce, Run, Walk) from `from`
## seconds in (its start), at `speed` (slower under 1).
func play(animation: StringName, speed: float = 1.0, from: float = 0.0) -> void:
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(animation):
			player.play(animation, -1, speed)
			player.seek(from, true)


## Turns her (about the vertical) to face `point`.
func face(point: Vector3) -> void:
	var to := point - global_position
	rotation.y = atan2(-to.x, -to.z)
