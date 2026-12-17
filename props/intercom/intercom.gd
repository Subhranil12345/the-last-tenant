class_name Intercom
extends StaticBody3D
## The gate's intercom panel (インターホン; the Japanese conversion, M2, S1):
## dead, its call light dark, until something on the other side of the yard
## presses it: the light blinks once, with a dry buzz. Pressed by him, it
## does nothing. [Greybox: boxes and a disc, until the dressing pass.]
##
## Its origin is the middle of its back, on the wall; local +Z points out of
## the wall. Its collider is its housing's box (CLAUDE.md: collision matches
## what he sees); the button, grille and light sit inside that box.

const HOUSING := Vector3(0.11, 0.17, 0.035)
const LIT := Color(1.0, 0.62, 0.22)

@export var buzz_sound: AudioStream
@export var pressed_prompt: String = "No answer"

var blinks: int = 0
var lamp: MeshInstance3D
var glow: OmniLight3D

var _lamp_material: StandardMaterial3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.2, 0.2, 0.19)
	plastic.roughness = 0.55
	var housing := MeshInstance3D.new()
	housing.name = "Housing"
	var box := BoxMesh.new()
	box.size = HOUSING - Vector3(0.0, 0.0, 0.002)
	housing.mesh = box
	housing.material_override = plastic
	housing.position.z = 0.001 + box.size.z * 0.5           # 1 mm off the wall
	add_child(housing)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = HOUSING
	shape.shape = box_shape
	shape.position.z = HOUSING.z * 0.5
	add_child(shape)
	var front := 0.001 + box.size.z + 0.0015           # 1.5 mm proud of the housing's face (ZFightAudit: over 1 mm)
	# The speaker grille: dark slots across its top half.
	var slots := StandardMaterial3D.new()
	slots.albedo_color = Color(0.04, 0.04, 0.04)
	slots.roughness = 0.9
	for i in 5:
		var slot := _plate(Vector2(0.06, 0.004), slots, Vector3(0.0, 0.045 - i * 0.009, front))
		slot.name = "Grille%d" % i
	# The call button and, over it, its light.
	var button_material := StandardMaterial3D.new()
	button_material.albedo_color = Color(0.62, 0.62, 0.6)
	button_material.roughness = 0.4
	var button := MeshInstance3D.new()
	button.name = "Button"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.018
	disc.bottom_radius = 0.018
	disc.height = 0.004
	disc.radial_segments = 24
	button.mesh = disc
	button.rotation.x = PI / 2
	button.position = Vector3(0.0, -0.035, front)
	button.material_override = button_material
	button.add_to_group(&"visual_only")
	add_child(button)
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.albedo_color = Color(0.25, 0.18, 0.1)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = LIT
	_lamp_material.emission_energy_multiplier = 0.0
	lamp = _plate(Vector2(0.012, 0.012), _lamp_material, Vector3(0.0, 0.0, front))
	lamp.name = "CallLight"
	glow = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = LIT
	glow.light_energy = 0.0
	glow.omni_range = 0.6
	glow.position = Vector3(0.0, 0.0, front + 0.03)
	add_child(glow)
	var press := Interactable.new()
	press.name = "Interactable"
	press.prompt = "Press the call button"
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = HOUSING + Vector3(0.02, 0.02, 0.04)
	reach.shape = reach_box
	press.add_child(reach)
	press.position.z = HOUSING.z * 0.5
	add_child(press)
	press.interacted.connect(func(_who: Node3D) -> void:
		Events.tutorial_prompt_shown.emit(pressed_prompt, 1.5))
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position.z = front
	add_child(_audio)


func _plate(size: Vector2, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mesh.mesh = quad
	mesh.material_override = material
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.add_to_group(&"visual_only")
	add_child(mesh)
	return mesh


func is_lit() -> bool:
	return glow.light_energy > 0.0


## The call light comes on, and goes out: someone pressed it.
func blink(times: int = 1, on_seconds: float = 0.6) -> void:
	for i in times:
		blinks += 1
		if buzz_sound:
			_audio.stream = buzz_sound
			_audio.play()
		_lamp_material.emission_energy_multiplier = 4.0
		glow.light_energy = 0.35
		await get_tree().create_timer(on_seconds, false).timeout
		_lamp_material.emission_energy_multiplier = 0.0
		glow.light_energy = 0.0
		await get_tree().create_timer(0.25, false).timeout
