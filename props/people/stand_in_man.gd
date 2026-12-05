class_name StandInMan
extends Node3D
## [PLACEHOLDER] The protagonist's body, until the MPFB figure of phase 3
## (docs/investigation/06 section 4): a man built of capsules in a dark rain
## jacket and jeans, faceless. Used for his own body (seen only by 307's TV
## feed: CameraLayers.BODY), for his double in the corridor and in the false
## clips, and for him sitting on 307's cot.
##
## Feet at the origin, facing -Z. Sitting, the hips are `seat_height` up and
## the thighs point forward.

enum Pose { STANDING, SITTING }

@export var pose: Pose = Pose.STANDING:
	set(value):
		pose = value
		if is_node_ready():
			_build()
## His head bowed (sitting on the cot, the double before it looks up).
@export var head_down: bool = false:
	set(value):
		head_down = value
		if _neck:
			_neck.rotation.x = -0.65 if value else 0.0
@export var seat_height: float = 0.45
@export var jacket := Color(0.075, 0.085, 0.1)
@export var jeans := Color(0.11, 0.14, 0.2)
@export var skin := Color(0.45, 0.33, 0.26)

var _neck: Node3D
var _layers: int = 1
var _shadows: bool = true


func _ready() -> void:
	_build()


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
	head_down = false
	if _neck:
		_neck.rotation.x = -0.65
		create_tween().tween_property(_neck, "rotation:x", 0.0, seconds).set_trans(Tween.TRANS_SINE)


func _build() -> void:
	for child in get_children():
		if child.has_meta(&"stand_in"):
			child.free()
	var cloth := _material(jacket)
	var denim := _material(jeans)
	var face := _material(skin)
	var hip := 0.9 if pose == Pose.STANDING else seat_height + 0.08
	if pose == Pose.STANDING:
		for x in [-0.1, 0.1]:
			_capsule(Vector3(x, 0.45, 0.0), 0.075, 0.9, Vector3.ZERO, denim)
	else:
		for x in [-0.1, 0.1]:
			_capsule(Vector3(x, hip, -0.22), 0.08, 0.5, Vector3(PI / 2, 0, 0), denim)    # thighs, forward
			_capsule(Vector3(x, (hip) / 2, -0.44), 0.07, hip, Vector3.ZERO, denim)       # shins, down
	var chest := hip + 0.33
	_capsule(Vector3(0, chest, 0), 0.18, 0.66, Vector3.ZERO, cloth)
	for x in [-0.25, 0.25]:
		if pose == Pose.STANDING:
			_capsule(Vector3(x, chest - 0.04, 0.0), 0.055, 0.62, Vector3(0, 0, 0.06 * signf(x)), cloth)
		else:
			_capsule(Vector3(x * 0.8, chest - 0.12, -0.16), 0.055, 0.5, Vector3(0.9, 0, 0), cloth)   # forearms on his knees
	_neck = Node3D.new()
	_neck.set_meta(&"stand_in", true)
	_neck.position = Vector3(0, chest + 0.34, 0)
	add_child(_neck)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.24
	head.mesh = sphere
	head.material_override = face
	head.position = Vector3(0, 0.14, -0.02)
	_neck.add_child(head)
	var hood := MeshInstance3D.new()                      # his hair, the back of his head
	var cap := SphereMesh.new()
	cap.radius = 0.115
	cap.height = 0.2
	hood.mesh = cap
	hood.material_override = _material(Color(0.02, 0.02, 0.025))
	hood.position = Vector3(0, 0.17, 0.02)
	_neck.add_child(hood)
	_neck.rotation.x = -0.65 if head_down else 0.0
	seen_by(_layers, _shadows)


func _capsule(at: Vector3, radius: float, length: float, turn: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.set_meta(&"stand_in", true)
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = maxf(length, radius * 2.0)
	mesh.mesh = capsule
	mesh.material_override = material
	mesh.position = at
	mesh.rotation = turn
	add_child(mesh)


func _material(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.9
	return m
