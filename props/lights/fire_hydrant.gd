class_name FireHydrant
extends StaticBody3D
## 屋内消火栓: the indoor fire hydrant cabinet of a Japanese block, on the
## corridor wall by the stairs (owner, 18 Dec 2026: "more detailing on the
## textures and lighting ... to make it scarier"). A red steel cabinet standing
## on the floor 2 cm off the wall (the corridor clutter rules), 消火栓 on its
## door (the text table's sign.fire_hydrant, in the sign face), and over it on
## the wall its round red lamp (位置表示灯), which burns day and night.
##
## The lamp is on the landlord's meter like the corridor tubes: its light is a
## PoweredLight (`light`) wired to the lens (`lamp`), dark from the power cut
## (power_out) until the generator runs, the lens dark with it. A small red
## glow on the wall and the cabinet's top, no shadows, short enough that it
## never reaches the floor above.
##
## Its origin is on the wall face at floor level, under the cabinet's middle;
## local +Z points out of the wall. Its collider is the cabinet's box
## (CLAUDE.md: collision matches what he sees); the door, handle, louvres and
## lamp stand less than 7 mm proud of it or sit over head height on the wall:
## visual only.

const CABINET := Vector3(0.6, 1.4, 0.17)
const WALL_GAP := 0.02                            # off the wall (gen_building.py WALL_GAP)
const LIFT := 0.002                               # off the floor (no face in the floor's plane)
const DOOR := Vector3(0.54, 1.12, 0.006)
const DOOR_BOTTOM := 0.2                          # over the cabinet's foot: the louvred kick panel below it
const PROUD := 0.0015                             # what sits on a face stands this far out (ZFightAudit: over 1 mm)
const LAMP_Y := 1.72                              # the lamp's middle above the floor
const LAMP_R := 0.05
const RED := Color(1.0, 0.07, 0.03)
const TEXT_KEY := "sign.fire_hydrant"
const PAINT := preload("res://assets/materials/kit/vehicle_paint_red.tres")
const FONT := preload("res://assets/fonts/noto_sans_jp/sign_bold.tres")
const POWERED_LIGHT := preload("res://props/lights/powered_light.gd")

@export var light_energy: float = 0.9
@export var light_range: float = 1.15

## The red lens over the cabinet; its light.
var lamp: MeshInstance3D
var light: Light3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var paint := PAINT.duplicate() as BaseMaterial3D
	paint.albedo_color = Color(0.55, 0.05, 0.035)
	paint.uv1_triplanar = true
	paint.uv1_world_triplanar = true
	paint.uv1_scale = Vector3(0.7, 0.7, 0.7)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.62, 0.6)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.04, 0.04)
	black.roughness = 0.8

	var front := WALL_GAP + CABINET.z
	_box("Cabinet", CABINET, Vector3(0.0, LIFT + CABINET.y * 0.5, WALL_GAP + CABINET.z * 0.5), paint)
	var door_y := LIFT + DOOR_BOTTOM + DOOR.y * 0.5
	_box("Door", DOOR, Vector3(0.0, door_y, front + DOOR.z * 0.5), paint).add_to_group(&"visual_only")
	var door_face := front + DOOR.z
	_box("Handle", Vector3(0.025, 0.11, 0.018), Vector3(DOOR.x * 0.5 - 0.05, door_y - 0.12, door_face + 0.009), steel) \
		.add_to_group(&"visual_only")
	# The kick panel's louvres, under the door.
	for k in 3:
		_box("Louvre%d" % k, Vector3(DOOR.x - 0.08, 0.012, 0.006),
			Vector3(0.0, LIFT + 0.06 + 0.045 * k, front + 0.003), black).add_to_group(&"visual_only")
	var words := Label3D.new()
	words.name = "Text"
	words.text = TextTable.ja(TEXT_KEY)
	words.font = FONT
	words.font_size = 96
	words.pixel_size = 0.105 / 96.0
	words.modulate = Color(0.92, 0.9, 0.84)
	words.shaded = true                                          # paint (building_test): lit by what lights it
	words.double_sided = false
	words.outline_size = 0
	words.position = Vector3(0.0, door_y + DOOR.y * 0.5 - 0.16, door_face + PROUD)
	words.set_meta(&"text_key", TEXT_KEY)
	add_child(words)

	# The lamp on the wall over it: a steel ring, the red lens in it.
	var ring := CylinderMesh.new()
	ring.top_radius = LAMP_R + 0.012
	ring.bottom_radius = LAMP_R + 0.012
	ring.height = 0.02
	ring.radial_segments = 24
	var base := MeshInstance3D.new()
	base.name = "LampBase"
	base.mesh = ring
	base.material_override = steel
	base.rotation.x = PI / 2.0
	base.position = Vector3(0.0, LAMP_Y, 0.001 + ring.height * 0.5)
	base.add_to_group(&"visual_only")
	add_child(base)
	var dome := SphereMesh.new()
	dome.radius = LAMP_R
	dome.height = LAMP_R
	dome.is_hemisphere = true
	dome.radial_segments = 24
	dome.rings = 8
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.04, 0.03)
	glass.roughness = 0.2
	glass.emission_enabled = true
	glass.emission = RED
	glass.emission_energy_multiplier = 3.0
	lamp = MeshInstance3D.new()
	lamp.name = "Lamp"
	lamp.mesh = dome
	lamp.material_override = glass
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.rotation.x = PI / 2.0                                    # its dome out of the wall
	lamp.position = Vector3(0.0, LAMP_Y, 0.001 + ring.height + 0.0005)
	lamp.add_to_group(&"visual_only")
	add_child(lamp)

	var omni: Node = OmniLight3D.new()                           # PoweredLight extends the abstract Light3D
	omni.set_script(POWERED_LIGHT)
	light = omni as Light3D
	light.name = "Light"
	(light as PoweredLight).lit_mesh = lamp
	light.light_color = RED
	light.light_energy = light_energy
	light.light_volumetric_fog_energy = 0.8
	light.shadow_enabled = false
	(light as OmniLight3D).omni_range = light_range
	(light as OmniLight3D).omni_attenuation = 1.4
	light.position = Vector3(0.0, LAMP_Y, 0.001 + ring.height + LAMP_R + 0.03)
	add_child(light)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = CABINET
	shape.shape = box_shape
	shape.position = Vector3(0.0, LIFT + CABINET.y * 0.5, WALL_GAP + CABINET.z * 0.5)
	add_child(shape)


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
