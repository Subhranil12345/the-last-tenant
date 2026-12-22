class_name Mannequin
extends Node3D
## A shop mannequin on its stand (owner, 21 Dec 2026: "why don't we add some
## mannequins in the generator room and in some of the corridors ... the black
## ghost can come out of one of the mannequin. It should take up the shape of
## that, and then some sort of animation ... walks towards us"). It is the
## Occupant's own body, with a moulded display face, a sectional neck and
## wrist sockets on its skeleton. Held in a shop pose, its skin pale aged
## plastic (assets/shaders/mannequin_plastic.gdshader) with the flood's tide
## line on its legs, dressed in the clothes the Occupant wears, dry and dusty
## (the body under them was trimmed away in the build: bare, it had holes).
## Woken (`wake()`), the black comes down it from the head and the water
## soaks its clothes dark, its arms and neck draw out, its head drops over,
## and it is the Occupant:
## the hunt in the flooded room moves it (levels/part1/matsubara/mannequin_hunt.gd).
## `sleep()` makes it plastic again where it stands.
##
## In a corridor (`watching`) it only unsettles: while he is not looking its
## head turns a little further toward him.

signal woke

## The water it stands in (world height of its surface; -1000: none): its
## tide line.
@export var water_level: float = -1000.0
## Its head turned (radians, + to its left) as it stands.
@export var head_turn: float = 0.0
## Corridor mannequins: its head turns toward him while he is not looking.
@export var watching: bool = false
## Finish, clothes and display stance. The Occupant is the same under all four.
@export_range(0, 3) var batch: int = 0

const PLASTIC := preload("res://assets/shaders/mannequin_plastic.gdshader")
const FACE := preload("res://assets/models/people/mannequin/Mannequin_Face.glb")
const APRON := preload("res://assets/models/people/mannequin/Mannequin_Apron.glb")
const SOCKET := preload("res://assets/materials/kit/lift_steel_greasy.tres")
const CLOTHES: Array[String] = ["Occupant_Cardigan", "Occupant_Shirt", "Occupant_Slacks"]
const CASTS := [Color("8f7d6a"), Color("897c6e"), Color("736f68"), Color("87694f")]
## Its shop pose is not the one the clothes were fitted in: the layers under
## the cardigan are drawn in and it a little out, or they show through it (m).
const LAYERS: Dictionary[StringName, float] = {
	&"Occupant_Cardigan": 0.003, &"Occupant_Shirt": -0.010, &"Occupant_Slacks": -0.010}
const JACKETS := [Color("705e51"), Color("626b5e"), Color("515966"), Color("704b44")]
const APRONS := [Color("535965"), Color("76574b"), Color("625c53"), Color("3d5554")]
const WAKE_SECONDS := 2.4
## How far round its head may turn toward him (radians).
const WATCH_MOST := 0.9

var figure: Occupant
var awake: bool = false
## How far the black has come (0..1; tests).
var blackened: float = 0.0
## Times its head turned while he was not looking (tests).
var turns: int = 0
var _plastic: ShaderMaterial
var _face_finish: ShaderMaterial
var _face: Node3D
var _apron: Node3D
var _apron_finish: ShaderMaterial
var _sockets: Array[MeshInstance3D] = []
var _skeleton: Skeleton3D
var _own: Dictionary = {}               # MeshInstance3D -> Array[Material]: its surfaces as the Occupant
var _dry: Array[ShaderMaterial] = []    # its clothes, dry (soaked as it wakes)
var _anim: AnimationPlayer
var _home: Transform3D
var _waking: Tween
var _unseen_for: float = 0.0
var _turned_since: bool = true
var pivots: int = 0
var _turn: Tween

@onready var _body: StaticBody3D = $Body


func _ready() -> void:
	figure = $Occupant as Occupant
	_home = figure.transform
	_anim = figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_plastic = ShaderMaterial.new()
	_plastic.shader = PLASTIC
	_plastic.set_shader_parameter(&"water_y", water_level)
	_plastic.set_shader_parameter(&"plastic", CASTS[batch])
	_plastic.set_shader_parameter(&"batch", float(batch))
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var surfaces: Array[Material] = []
		for i in mesh.get_surface_override_material_count():
			surfaces.append(mesh.get_surface_override_material(i))
		_own[mesh] = surfaces
	_fit_cast()
	_be_plastic()


func _attach(part: Node3D, bone: StringName) -> void:
	var joint := BoneAttachment3D.new()
	joint.bone_name = bone
	_skeleton.add_child(joint)
	joint.add_child(part)
	# Modelled in the figure's rest axes, not the imported joint's axes.
	part.basis = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).basis.inverse()


func _fit_cast() -> void:
	_skeleton = figure.head.get_skeleton()
	_face = FACE.instantiate() as Node3D
	_attach(_face, &"head")
	var shell := _face.get_node("Mannequin_Face_Detail") as MeshInstance3D
	_face_finish = _plastic.duplicate() as ShaderMaterial
	_face_finish.set_shader_parameter(&"cast_face", true)
	shell.material_override = _face_finish
	_apron = APRON.instantiate() as Node3D
	figure.get_node("Figure").add_child(_apron)
	var fabric := _apron.get_node("Mannequin_Apron_Detail") as MeshInstance3D
	_apron_finish = fabric.get_active_material(0).duplicate() as ShaderMaterial
	_apron_finish.set_shader_parameter(&"dye", APRONS[batch])
	fabric.material_override = _apron_finish
	for bone: StringName in [&"neck_02", &"hand_l", &"hand_r"]:
		var ring := MeshInstance3D.new()
		var metal := CylinderMesh.new()
		metal.top_radius = 0.063 if bone == &"neck_02" else 0.036
		metal.bottom_radius = metal.top_radius * 0.96
		metal.height = 0.016
		metal.radial_segments = 32
		metal.material = SOCKET
		ring.mesh = metal
		ring.add_to_group(&"visual_only")
		_attach(ring, bone)
		if bone != &"neck_02":
			var forearm := &"lowerarm_l" if bone == &"hand_l" else &"lowerarm_r"
			var axis := _skeleton.get_bone_global_rest(_skeleton.find_bone(forearm)).origin \
				- _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).origin
			ring.basis *= Basis(Quaternion(Vector3.UP, axis.normalized()))
		_sockets.append(ring)


func _pose_arm(bone: StringName, bend: float) -> void:
	var index := _skeleton.find_bone(bone)
	var pose := _skeleton.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.RIGHT, -bend) * pose.basis
	_skeleton.set_bone_global_pose(index, pose)


func _be_plastic() -> void:
	awake = false
	blackened = 0.0
	figure.transform = _home
	figure.visible = true
	figure.act(Occupant.State.HIDDEN)
	if figure.stretch:
		figure.stretch.amount = 0.0
	if figure.head:
		figure.head.twitching = false
		figure.head.target = Vector3(0.0, head_turn, 0.0)
		figure.head.current = figure.head.target
	for finish in [_plastic, _face_finish]:
		finish.set_shader_parameter(&"feet_y", global_position.y)
		finish.set_shader_parameter(&"head_y", global_position.y + 1.85)
	_set_black(0.0)
	_dry.clear()
	for mesh: MeshInstance3D in _own:
		var clothes := CLOTHES.has(String(mesh.name))
		var surfaces: Array[Material] = _own[mesh]
		for i in surfaces.size():
			if not clothes:
				mesh.set_surface_override_material(i, _plastic)
				continue
			# Its clothes dry, dusty, no smoke off them.
			var dry := surfaces[i].duplicate() as ShaderMaterial if surfaces[i] is ShaderMaterial else null
			if dry:
				dry.next_pass = null
				dry.set_shader_parameter(&"wet", 0.0)
				dry.set_shader_parameter(&"swell", LAYERS[mesh.name])
				var tint: Color = JACKETS[batch]
				if mesh.name == &"Occupant_Shirt":
					tint = CASTS[batch]
				elif mesh.name == &"Occupant_Slacks":
					tint = tint.darkened(0.42)
				dry.set_shader_parameter(&"tint", tint)
				_dry.append(dry)
			mesh.set_surface_override_material(i, dry)
	_stand_still()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_body.position = _home.origin
	(_body.get_node("Shape") as CollisionShape3D).disabled = false


## The clip's pose and this batch's arms, held.
func _shop_pose() -> void:
	_anim.play(&"Mannequin")
	_anim.seek(0.0, true)
	_anim.speed_scale = 1.0
	_anim.pause()
	if batch == 1 or batch == 3:
		_pose_arm(&"lowerarm_l", 0.98 if batch == 1 else 0.45)
	if batch >= 2:
		_pose_arm(&"lowerarm_r", 0.72 if batch == 2 else 1.24)


## Poses it once, arms and head, and leaves the skeleton alone: nothing in it
## runs until it wakes (HeadTilt.settle()).
func _stand_still() -> void:
	_shop_pose()
	if figure.stretch:
		figure.stretch.active = false
	if figure.head:
		figure.head.settle()


## Its head round to `yaw` (radians, + to its left), and still again.
func _turn_head(yaw: float) -> void:
	figure.head.target.y = yaw
	figure.head.current.y = yaw
	_stand_still()


## In front of him: its head comes round to `yaw` with the body (`_turn`), over
## `seconds`, then it is still again.
func _ease_head(yaw: float, seconds: float) -> void:
	_come_alive()
	_turn.parallel().tween_property(figure.head, "target:y", yaw, seconds)
	_turn.parallel().tween_property(figure.head, "current:y", yaw, seconds)
	_turn.tween_callback(_turn_head.bind(yaw))


## The fourth-floor anomaly leaves the metal stand behind, not an invisible body.
func set_empty_stand(empty: bool) -> void:
	figure.visible = not empty
	(_body.get_node("Shape") as CollisionShape3D).disabled = empty


## It wakes: the black comes down it from the head, its limbs draw out, its
## head drops over, a rattle in it; then it is the Occupant (its own surfaces,
## its smoke), off its stand. `woke` when it is.
func wake() -> void:
	if awake or (_waking and _waking.is_valid()):
		return
	_come_alive()
	figure.act(Occupant.State.MANIFEST, &"generator")
	figure.rattle()
	if figure.head:
		figure.head.twitching = true
	_waking = create_tween().set_parallel()
	_waking.tween_method(_set_black, 0.0, 1.0, WAKE_SECONDS)
	for dry in _dry:
		_waking.tween_method(func(w: float) -> void: dry.set_shader_parameter(&"wet", w), 0.0, Occupant.SOAKED, WAKE_SECONDS)
		_waking.tween_property(dry, "shader_parameter/swell", 0.0, WAKE_SECONDS)
		var tint: Color = dry.get_shader_parameter(&"tint")
		_waking.tween_method(func(c: Color) -> void: dry.set_shader_parameter(&"tint", c),
			tint, Color(0.04, 0.032, 0.026), WAKE_SECONDS * 0.65).set_delay(WAKE_SECONDS * 0.18)
	if figure.stretch:
		_waking.tween_property(figure.stretch, "amount", 1.0, WAKE_SECONDS * 0.65).set_delay(WAKE_SECONDS * 0.35)
	await _waking.finished
	for mesh: MeshInstance3D in _own:
		var surfaces: Array[Material] = _own[mesh]
		for i in surfaces.size():
			mesh.set_surface_override_material(i, surfaces[i])
	(_body.get_node("Shape") as CollisionShape3D).disabled = true      # it steps off; the stand stays
	awake = true
	woke.emit()


## Its skeleton runs again: the lean and the stretch go over the pose afresh
## each frame.
func _come_alive() -> void:
	_shop_pose()
	if figure.stretch:
		figure.stretch.active = true
	if figure.head:
		figure.head.active = true


func _set_black(amount: float) -> void:
	blackened = amount
	_plastic.set_shader_parameter(&"blacken", amount)
	_face_finish.set_shader_parameter(&"blacken", amount)
	_face.visible = amount < 0.23
	_apron_finish.set_shader_parameter(&"blacken", amount)
	_apron.visible = amount < 1.0
	for i in _sockets.size():
		_sockets[i].visible = amount < (0.2 if i == 0 else 0.48)


## Plastic again, where it stands now: the black goes, it is still.
func sleep() -> void:
	if _waking and _waking.is_valid():
		_waking.kill()
	var at := figure.global_transform
	_be_plastic()
	figure.global_transform = at
	_body.global_position = at.origin
	for finish in [_plastic, _face_finish]:
		finish.set_shader_parameter(&"feet_y", at.origin.y)
		finish.set_shader_parameter(&"head_y", at.origin.y + 1.85)


## Back on its stand, plastic (a restart).
func reset() -> void:
	if _waking and _waking.is_valid():
		_waking.kill()
	if _turn and _turn.is_valid():
		_turn.kill()
	_be_plastic()


## A noise in the corridor turns the whole display, not just its head.
func turn_toward(point: Vector3) -> void:
	if _turn and _turn.is_valid():
		_turn.kill()
	pivots += 1
	var dir := figure.global_position - point
	var yaw := atan2(dir.x, dir.z)
	_turn = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	_turn.tween_property(figure, "global_rotation:y", figure.global_rotation.y
		+ angle_difference(figure.global_rotation.y, yaw), 0.65)
	_ease_head(0.0, 0.65)
	($Joint as AudioStreamPlayer3D).play()


func look_away() -> void:
	if _turn and _turn.is_valid():
		_turn.kill()
	_turn = create_tween().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(figure, "rotation:y", _home.basis.get_euler().y, 1.1)
	_ease_head(head_turn, 1.1)


func _process(delta: float) -> void:
	if not watching or awake or figure.head == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := figure.global_position + Vector3.UP * 1.6
	var to := eye - camera.global_position
	if absf(to.y) > 1.25:
		return
	if (-camera.global_basis.z).dot(to.normalized()) > 0.55 and to.length() < 14.0:
		_unseen_for = 0.0
		_turned_since = false
		return
	# Each time he looks away a moment, its head has come round toward him a
	# little further.
	_unseen_for += delta
	if _turned_since or _unseen_for < 0.8 or to.length() > 10.0:
		return
	var local := figure.global_basis.inverse() * (camera.global_position - eye)
	var toward := clampf(atan2(-local.x, -local.z), -WATCH_MOST, WATCH_MOST)
	_turned_since = true
	if absf(toward - figure.head.target.y) > 0.05:
		_turn_head(move_toward(figure.head.target.y, toward, 0.35))
		turns += 1
