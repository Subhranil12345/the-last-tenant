class_name ExitSign
extends Node3D
## 非常口: the green exit light (避難口誘導灯) hung from the ceiling at every
## stair head of Matsubara Heights (owner, 18 Dec 2026: "more detailing on the
## textures and lighting ... to make it scarier"). A double-faced box: on each
## face the running man and his doorway on green, and on a pale panel 非常口
## (the text table's sign.emergency_exit, in the sign face). The faces glow.
##
## It is on the mains and on its own battery, as these lights are by law: it
## burns whatever the power does, before the cut and after it, so once the
## building goes dark the stairwell is the green pools under these signs
## (`light`: a faint green spot straight down, no shadows, short). One of
## them is failing (`flicker`). Built when the game runs, like the intercom.
##
## Its origin is the middle of the box; its faces look along +Z and -Z. It
## hangs on a stem `hang` metres from its middle up to the ceiling (5 mm into
## it). Out of reach overhead: visual only, no collider.

## One face (tools/textures/make_exit_sign.py FACE: change both).
const FACE := Vector2(0.36, 0.13)
const RIM := 0.008                                # the housing's edge round each face
const DEPTH := 0.04                               # the housing, face to face
const STEM := 0.012
const PROUD := 0.0015                             # what sits on a face stands this far out (ZFightAudit: over 1 mm)
## The pale panel the words are printed on, its middle across the face (from
## the face's middle) and the size of its letters (make_exit_sign.py).
const PANEL_X := 0.0585
const LETTER := 0.062
const FACE_TEXTURE := preload("res://assets/textures/signs/exit_sign_face_albedo.png")
const FONT := preload("res://assets/fonts/noto_sans_jp/sign_bold.tres")
const POWERED_LIGHT := preload("res://props/lights/powered_light.gd")
const TEXT_KEY := "sign.emergency_exit"
const GREEN := Color(0.32, 1.0, 0.55)

## From the box's middle up to the ceiling it hangs from.
@export var hang: float = 0.1
## Its green pool: a spot straight down under it. Off for a sign nobody
## comes near (the 4th floor's, behind the debris): its face still glows.
@export var casts_light: bool = true
## A failing tube in it: it stutters (PoweredLight.FlickerStyle) and buzzes.
@export var flicker: bool = false
@export var flicker_style: PoweredLight.FlickerStyle = PoweredLight.FlickerStyle.STUTTER
@export var buzz_sound: AudioStream
@export var light_energy: float = 1.1
@export var light_range: float = 3.2
@export var glow: float = 1.6

## The material both faces share (PoweredLight dims its glow with the light).
var face_material: StandardMaterial3D
var light: Light3D
var front: MeshInstance3D
var back: MeshInstance3D


func _ready() -> void:
	var housing_material := StandardMaterial3D.new()
	housing_material.albedo_color = Color(0.6, 0.6, 0.56)          # white enamel gone grey
	housing_material.roughness = 0.55
	housing_material.metallic = 0.2
	face_material = StandardMaterial3D.new()
	face_material.albedo_texture = FACE_TEXTURE
	face_material.roughness = 0.35
	face_material.emission_enabled = true
	face_material.emission = Color.WHITE
	face_material.emission_texture = FACE_TEXTURE
	face_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY     # the picture's own colours glow
	face_material.emission_energy_multiplier = glow

	var housing := _box("Housing", Vector3(FACE.x + 2.0 * RIM, FACE.y + 2.0 * RIM, DEPTH), Vector3.ZERO, housing_material)
	housing.add_to_group(&"visual_only")
	var stem_length := hang - (FACE.y * 0.5 + RIM) + 0.005
	var stem := _box("Stem", Vector3(STEM, stem_length, STEM), Vector3(0.0, FACE.y * 0.5 + RIM + stem_length * 0.5, 0.0),
		housing_material)
	stem.add_to_group(&"visual_only")
	front = _face("Face", 0.0)
	back = _face("FaceBack", PI)

	if casts_light:
		var spot: Node = SpotLight3D.new()                       # PoweredLight extends the abstract Light3D
		spot.set_script(POWERED_LIGHT)
		light = spot as Light3D
		light.name = "Light"
		var powered := light as PoweredLight
		powered.power_out_flag = &""                             # mains and battery: never without power
		powered.on_generator = false
		powered.flicker = flicker
		powered.flicker_style = flicker_style
		powered.flicker_depth = 0.9
		powered.buzz_sound = buzz_sound
		powered.buzz_db = -22.0
		powered.lit_mesh = front
		var cone := light as SpotLight3D
		cone.light_color = GREEN
		cone.light_energy = light_energy
		cone.light_volumetric_fog_energy = 0.6
		cone.spot_range = light_range
		cone.spot_angle = 70.0
		cone.spot_attenuation = 1.2
		cone.shadow_enabled = false
		cone.distance_fade_enabled = true
		cone.distance_fade_begin = 22.0
		cone.distance_fade_length = 6.0
		cone.position = Vector3(0.0, -(FACE.y * 0.5 + RIM) - 0.02, 0.0)
		cone.rotation.x = -PI / 2.0                              # straight down
		add_child(light)
		# PoweredLight copied the front's material to dim it: the back shares the copy.
		face_material = front.material_override as StandardMaterial3D
		back.material_override = face_material


## One face: the glowing picture 1.5 mm off the housing, the words on its panel.
func _face(part: String, turn: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = FACE
	var mesh := MeshInstance3D.new()
	mesh.name = part
	mesh.mesh = quad
	mesh.material_override = face_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.rotation.y = turn
	mesh.position = Vector3(0.0, 0.0, (DEPTH * 0.5 + PROUD) * cos(turn))
	mesh.add_to_group(&"visual_only")
	add_child(mesh)
	var words := Label3D.new()
	words.name = "Text"
	words.text = TextTable.ja(TEXT_KEY)
	words.font = FONT
	words.font_size = 64
	words.pixel_size = LETTER / 64.0
	words.modulate = Color(0.02, 0.2, 0.09)                     # dark green on the pale panel
	words.shaded = true                                          # paint (building_test): lit by what lights it
	words.double_sided = false
	words.outline_size = 0
	words.position = Vector3(PANEL_X, -0.002, PROUD)
	words.set_meta(&"text_key", TEXT_KEY)
	mesh.add_child(words)
	return mesh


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
