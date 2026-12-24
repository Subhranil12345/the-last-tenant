class_name Bicycle
extends Node3D
## A parked city bicycle (ママチャリ; tools/blender/build_props_kit.py
## `bicycle_city`, spec tests/specs/props_kit.json) that can be knocked over
## (the Japanese conversion, M2, S1: one goes over behind the gate, and
## something low and dark runs for the lobby). Its collider is the model's
## own convex hull and falls with it.
##
## The node stands on the ground under the bicycle's middle; the bicycle runs
## along local X, its bars across local Z.

## Which side it falls to (local +Z for 1, -Z for -1): toward the side whose
## pedal is up.
@export var fall_side: float = -1.0
## Lying on its side it leans this far over: at 80 degrees it rests on three
## points at once, the bar's end, the stand's foot and the pedal that was up.
@export var lie_degrees: float = 80.0
@export var crash_sound: AudioStream

var fallen: bool = false
## How far it is raised lying down, so that its lowest point is on the ground
## (worked out from its own vertices: the stand's feet stand wider than the
## tyres, so tipped about its tyres it would sink).
var lie_lift: float = 0.0
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	var trim := preload("res://props/decor/matsubara/CycleKit.glb").instantiate()
	add_child(trim)
	var colours := [Color("ddd6ba"), Color("77443d"), Color("34625d")]
	for part: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i)
			if mat and mat.resource_name == "vehicle_paint_white":
				var paint := mat.duplicate() as BaseMaterial3D
				paint.albedo_color = colours[get_index() % colours.size()]
				part.set_surface_override_material(i, paint)
	lie_lift = _lift_lying()
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 6.0
	_audio.position = Vector3(0.0, 0.5, 0.0)
	add_child(_audio)


## How far its lowest vertex would be under the ground, lying over.
func _lift_lying() -> float:
	var lying := Basis(Vector3.RIGHT, fall_side * deg_to_rad(lie_degrees))
	var lowest := INF
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var to_me := global_transform.affine_inverse() * mesh.global_transform if is_inside_tree() \
				else Transform3D.IDENTITY
		for v in mesh.mesh.get_faces():
			lowest = minf(lowest, (lying * (to_me * v)).y)
	return maxf(-lowest, 0.0) + 0.002


## Lying there already (a saved game: it went over before).
func lie_fallen() -> void:
	if fallen:
		return
	fallen = true
	rotation.x = fall_side * deg_to_rad(lie_degrees)
	position.y += lie_lift


## Over it goes: it leans, falls, bounces once on the pedal and lies still.
func knock_over() -> void:
	if fallen:
		return
	fallen = true
	if crash_sound:
		_audio.stream = crash_sound
		_audio.play()
	var lie := fall_side * deg_to_rad(lie_degrees)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "rotation:x", fall_side * deg_to_rad(9.0), 0.12).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "rotation:x", lie, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "position:y", position.y + lie_lift, 0.36)
	tween.tween_property(self, "rotation:x", lie - fall_side * deg_to_rad(5.0), 0.08).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:x", lie, 0.12).set_ease(Tween.EASE_IN)
	await tween.finished
