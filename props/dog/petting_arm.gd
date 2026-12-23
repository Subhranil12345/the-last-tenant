extends Node3D
## His free left hand. Keep the protagonist's skin weights and finger joints.
## The jacket pivots at the wrist, with no scaling or warping during the reach.
const BODY := preload("res://assets/models/people/protagonist/Protagonist.glb")
const SKIN := preload("res://assets/materials/kit/protagonist_body.tres")
const SLEEVE := preload("res://assets/materials/kit/protagonist_jacket.tres")
const PALM := Vector3(0.0, -0.023, -0.076)
static var _hand_mesh: ArrayMesh
static var _sleeve_mesh: ArrayMesh
var _rig: Skeleton3D
var _joints: Array[int] = []
var _axes: Array[Vector3] = []
var _forearm := Node3D.new()
var _dog: Skeleton3D
var _head: int
var _camera: Camera3D
## His torch is in the other hand, on the dog: what it throws back off the wet
## fur and the road, enough to see his own hand by.
var _bounce := OmniLight3D.new()
const BOUNCE := 0.3
var _time := 0.0


func reach(model: Node3D, camera: Camera3D) -> void:
	name = "PettingArm"
	_camera = camera
	_dog = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head = _dog.find_bone("Head")
	_make_arm()
	_bounce.light_color = Color(0.93, 0.95, 1.0)
	_bounce.omni_range = 1.1
	_bounce.light_specular = 0.2
	_bounce.light_volumetric_fog_energy = 0.0
	add_child(_bounce)
	_process(0.0)


func _process(delta: float) -> void:
	if not _camera:
		return
	_time += delta
	var skull := _dog.global_transform * _dog.get_bone_global_pose(_head)
	var reach_amount := smoothstep(0.0, 0.34, _time) * (1.0 - smoothstep(1.62, 2.0, _time))
	var phase := TAU * (_time - 0.34) / 0.74
	var stroke := sin(phase)
	# The head's local Y follows the muzzle and Z points out through the crown.
	var crown := skull * Vector3(0.026, 0.058 + 0.029 * stroke, 0.069)
	var view := _camera.global_transform
	var rest := view * Vector3(-0.24, -0.37, -0.24)
	var contact := rest.lerp(crown, reach_amount)
	var direction := view.basis * Vector3(0.68, 0.46 + 0.055 * stroke, -0.82)
	var palm := Basis.looking_at(direction, Vector3.UP).rotated(direction.normalized(), -0.12)
	global_transform = Transform3D(palm, contact - palm * PALM)
	var elbow := view * Vector3(-0.30, -0.33, -0.105)
	_forearm.global_basis = Basis.looking_at(global_position - elbow, Vector3.UP)
	_bounce.global_position = view * Vector3(-0.02, 0.10, -0.12)
	_bounce.light_energy = BOUNCE * smoothstep(0.0, 0.2, _time) * (1.0 - smoothstep(1.75, 2.0, _time))
	# The outer fingers curl a little more, trailing the change of direction.
	for i in _joints.size():
		var joint := _joints[i]
		var curl := 0.045 + (0.05 + 0.01 * floorf(i * 0.5)) * cos(phase - i * 0.065) * reach_amount
		var relaxed := _rig.get_bone_rest(joint).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(joint, relaxed * Quaternion(_axes[i], curl))


func _make_arm() -> void:
	var model := BODY.instantiate()
	_rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := model.find_child("Protagonist_Body", true, false) as MeshInstance3D
	var jacket := model.find_child("Protagonist_Jacket", true, false) as MeshInstance3D
	var wrist := _rig.get_bone_global_rest(_rig.find_bone("hand_l")).origin
	var elbow := _rig.get_bone_global_rest(_rig.find_bone("lowerarm_l")).origin
	var index := _rig.get_bone_global_rest(_rig.find_bone("index_01_l")).origin
	var pinky := _rig.get_bone_global_rest(_rig.find_bone("pinky_01_l")).origin
	var back := (elbow - wrist).normalized()
	var up := back.cross(index - pinky).normalized()
	var local := Basis(up.cross(back), up, back).transposed()
	for digit: String in ["index", "middle", "ring", "pinky"]:
		for segment in [1, 2]:
			var joint := _rig.find_bone("%s_0%d_l" % [digit, segment])
			_joints.append(joint)
			_axes.append((_rig.get_bone_global_rest(joint).basis.inverse() * (local.transposed() * Vector3.RIGHT)).normalized())
	if not _hand_mesh:
		_hand_mesh = _cut(hand, SKIN, false)
		_sleeve_mesh = _cut(jacket, SLEEVE, true)
	hand.mesh = _hand_mesh
	hand.material_override = _hand_mesh.surface_get_material(0)
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.get_parent().remove_child(_rig)
	for child in _rig.get_children():
		if child != hand:
			child.free()
	model.free()
	_rig.transform = Transform3D(local, -(local * wrist))
	add_child(_rig)
	add_child(_forearm)
	var sleeve := MeshInstance3D.new()
	sleeve.mesh = _sleeve_mesh
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeve.transform = _rig.transform.scaled(Vector3(0.82, 0.82, 1.0))
	sleeve.position.z += 0.054
	_forearm.add_child(sleeve)
	# The cotton cuff peeks out of the rain jacket as he reaches.
	var cuff := MeshInstance3D.new()
	var band := CylinderMesh.new()
	band.height = 0.039
	band.top_radius = 0.037
	band.bottom_radius = 0.042
	band.material = preload("res://assets/materials/kit/protagonist_shirt.tres")
	cuff.mesh = band
	cuff.rotation.x = -PI / 2.0
	cuff.position.z = 0.035
	cuff.scale.z = 0.84
	cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_forearm.add_child(cuff)


## Both meshes are in the same rest pose. Keep only the left arm triangles.
## The cut through the sleeve stays below the bottom edge of the view.
static func _cut(source: MeshInstance3D, material: ShaderMaterial, sleeve: bool) -> ArrayMesh:
	var arrays := source.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if points[indices[i]].x > 0.29:
			kept.append(indices[i])
			kept.append(indices[i + 1])
			kept.append(indices[i + 2])
	arrays[Mesh.ARRAY_INDEX] = kept
	var finish := material.duplicate() as ShaderMaterial
	if sleeve:
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		finish.set_shader_parameter(&"wet", 0.08)
		finish.set_shader_parameter(&"roughness_scale", 1.0)
		finish.set_shader_parameter(&"specular_amount", 0.28)
		finish.set_shader_parameter(&"tint", Color(0.065, 0.078, 0.104))
	else:
		finish.set_shader_parameter(&"desaturate", 0.0)
		finish.set_shader_parameter(&"whiten", 0.0)
		finish.set_shader_parameter(&"tint", Color(1.0, 0.97, 0.91))
		finish.set_shader_parameter(&"rim_strength", 0.0)
		finish.set_shader_parameter(&"roughness", 0.8)
		finish.set_shader_parameter(&"sss_strength", 0.12)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, finish)
	return result
