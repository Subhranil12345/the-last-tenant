class_name Intercom
extends StaticBody3D
## The gate's intercom (インターホン; the Japanese conversion, M2, S1): dead,
## its call light dark, until something on the other side of the yard presses
## it: the ring round its button lights once, with a dry buzz. Pressed by him,
## it does nothing. Detailed 18 Dec 2026 (owner: "add proper detailing for the
## scares"): a stainless backplate screwed to the wall under a little rain
## hood; on the unit's face a camera window in a chrome ring, a speaker of
## punched holes, a blank name window, the call button in its light ring and
## 呼出 under it (the text table's sign.intercom_call).
##
## Its origin is the middle of its back, on the wall; local +Z points out of
## the wall. Its collider is the box round all of it (CLAUDE.md: collision
## matches what he sees).

const PLATE := Vector3(0.13, 0.2, 0.004)          # the stainless backplate, 1 mm off the wall
const UNIT := Vector3(0.11, 0.165, 0.028)         # the unit on it
const HOOD := Vector3(0.13, 0.008, 0.05)          # the rain hood over its top, tilted down
const HOOD_TILT := 0.26
## The box round all of it: the hood sets its top and its reach from the wall.
const HOUSING := Vector3(0.13, 0.208, 0.05)
const HOUSING_Y := 0.004                          # the box's middle, over the plate's
const PROUD := 0.0015                             # what sits on a face stands this far out (ZFightAudit: over 1 mm)
const LIT := Color(1.0, 0.62, 0.22)
const FONT := preload("res://assets/fonts/noto_sans_jp/sign_bold.tres")

@export var buzz_sound: AudioStream
@export var pressed_prompt: String = "No answer"

var blinks: int = 0
## The light ring round the call button.
var lamp: MeshInstance3D
var glow: OmniLight3D

var _lamp_material: StandardMaterial3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.6, 0.58)
	steel.metallic = 0.75
	steel.roughness = 0.38
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.66, 0.65, 0.6)              # ivory gone grey
	plastic.roughness = 0.5
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.03, 0.03)
	black.roughness = 0.85
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.75, 0.75, 0.74)
	chrome.metallic = 1.0
	chrome.roughness = 0.2

	_box("Backplate", PLATE, Vector3(0.0, 0.0, 0.001 + PLATE.z * 0.5), steel)
	var unit_z := PLATE.z + UNIT.z * 0.5                            # 1 mm into the plate
	_box("Unit", UNIT, Vector3(0.0, -0.004, unit_z), plastic)
	var face := unit_z + UNIT.z * 0.5                               # the unit's face
	var hood := _box("Hood", HOOD, Vector3(0.0, PLATE.y * 0.5 + 0.004 - HOOD.z * 0.5 * sin(HOOD_TILT),
		0.001 + HOOD.z * 0.5 * cos(HOOD_TILT)), steel)
	hood.rotation.x = HOOD_TILT
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:     # its screws
		_disc("Screw", 0.0035, 0.002, Vector3(corner.x * 0.06, corner.y * 0.091 - 0.002, 0.001 + PLATE.z + 0.0005),
			chrome).add_to_group(&"visual_only")
	# The camera: dark glass in a chrome ring.
	_disc("CameraGlass", 0.011, 0.003, Vector3(0.0, 0.052, face + 0.0005), black).add_to_group(&"visual_only")
	_ring("CameraRing", 0.011, 0.0155, Vector3(0.0, 0.052, face + PROUD), chrome)
	# The speaker: punched holes in rows.
	var holes := MultiMesh.new()
	holes.transform_format = MultiMesh.TRANSFORM_3D
	var hole := CylinderMesh.new()
	hole.top_radius = 0.0017
	hole.bottom_radius = 0.0017
	hole.height = 0.002
	hole.radial_segments = 8
	holes.mesh = hole
	var spots: Array[Vector3] = []
	for row in 4:
		for col in 7:
			spots.append(Vector3((col - 3) * 0.0075 + (0.00375 if row % 2 else 0.0), 0.03 - row * 0.0068, face + 0.0005))
	holes.instance_count = spots.size()
	for i in spots.size():
		holes.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, PI / 2), spots[i]))
	var speaker := MultiMeshInstance3D.new()
	speaker.name = "Speaker"
	speaker.multimesh = holes
	speaker.material_override = black
	speaker.add_to_group(&"visual_only")
	add_child(speaker)
	# A blank name window (whose name: nobody's now).
	_box("NameWindow", Vector3(0.07, 0.016, 0.002), Vector3(0.0, -0.002, face + 0.0005), chrome).add_to_group(&"visual_only")
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.86, 0.84, 0.78)
	card.roughness = 0.9
	_box("NameCard", Vector3(0.064, 0.011, 0.002), Vector3(0.0, -0.002, face + 0.002), card).add_to_group(&"visual_only")
	# The call button in its light ring, 呼出 under it.
	_disc("Button", 0.017, 0.006, Vector3(0.0, -0.04, face + 0.0015), plastic).add_to_group(&"visual_only")
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.albedo_color = Color(0.3, 0.22, 0.14)
	_lamp_material.roughness = 0.3
	_lamp_material.emission_enabled = true
	_lamp_material.emission = LIT
	_lamp_material.emission_energy_multiplier = 0.0
	lamp = _ring("CallLight", 0.0175, 0.022, Vector3(0.0, -0.04, face + PROUD), _lamp_material)
	var label := Label3D.new()
	label.name = "CallLabel"
	label.text = TextTable.ja("sign.intercom_call")
	label.font = FONT
	label.font_size = 48
	label.pixel_size = 0.00028
	label.modulate = Color(0.12, 0.12, 0.12)
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true                                # paint: lit by the lamp and his torch only
	label.position = Vector3(0.0, -0.07, face + PROUD)
	label.set_meta(&"text_key", "sign.intercom_call")
	add_child(label)
	glow = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = LIT
	glow.light_energy = 0.0
	glow.omni_range = 0.6
	glow.position = Vector3(0.0, -0.04, face + 0.03)
	add_child(glow)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = HOUSING
	shape.shape = box_shape
	shape.position = Vector3(0.0, HOUSING_Y, HOUSING.z * 0.5)
	add_child(shape)
	var press := Interactable.new()
	press.name = "Interactable"
	press.prompt = "Press the call button"
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = HOUSING + Vector3(0.02, 0.02, 0.02)
	reach.shape = reach_box
	press.add_child(reach)
	press.position = Vector3(0.0, HOUSING_Y, HOUSING.z * 0.5)
	add_child(press)
	press.interacted.connect(func(_who: Node3D) -> void:
		Events.tutorial_prompt_shown.emit(pressed_prompt, 1.5))
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position.z = face
	add_child(_audio)


func _box(part: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = part
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	mesh.material_override = material
	add_child(mesh)
	return mesh


## A disc facing out of the wall, `thick` deep, its middle at `at`.
func _disc(part: String, radius: float, thick: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = part
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = thick
	disc.radial_segments = 24
	mesh.mesh = disc
	mesh.rotation.x = PI / 2
	mesh.position = at
	mesh.material_override = material
	add_child(mesh)
	return mesh


## A flat ring facing out of the wall, its middle at `at`.
func _ring(part: String, inner: float, outer: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = part
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 32
	torus.ring_segments = 8
	mesh.mesh = torus
	mesh.rotation.x = PI / 2
	mesh.scale = Vector3(1.0, 0.4, 1.0)
	mesh.position = at
	mesh.material_override = material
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
		_lamp_material.emission_energy_multiplier = 5.0
		glow.light_energy = 0.35
		await get_tree().create_timer(on_seconds, false).timeout
		_lamp_material.emission_energy_multiplier = 0.0
		glow.light_energy = 0.0
		await get_tree().create_timer(0.25, false).timeout
