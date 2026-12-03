class_name PoweredLight
extends Light3D
## A building light wired to the power state (StoryFlags.POWER_OUT).
## Optionally flickers like a dying tube light. If `lit_mesh` is set, its
## emissive material dims with the light so the fixture itself goes dark too.

@export var flicker: bool = false
## 0..1, how deep the flicker dips go.
@export_range(0.0, 1.0) var flicker_depth: float = 0.8
## Flag that, when set, means this light has no power.
@export var power_out_flag: StringName = StoryFlags.POWER_OUT
@export var lit_mesh: MeshInstance3D
## Story: once this flag is set the lamp burns red, flickering, power or no
## power (owner, 3 Dec 2026: "suddenly the lights turn red in the building").
## Empty: never. [What lights them with the mains cut is the owner's to say.]
@export var red_flag: StringName = &""
@export var red_color: Color = Color(1.0, 0.07, 0.04)
## Its energy when red, as a share of its normal energy.
@export var red_energy: float = 0.6

var is_red: bool = false
var _normal: Array = []        # colour, energy, flicker, depth, glow, fitting colour before go_red()

var is_powered: bool = true

var _base_energy: float
var _material: StandardMaterial3D
var _base_emission: float = 1.0
var _noise := FastNoiseLite.new()
var _time: float = 0.0


func _ready() -> void:
	_base_energy = light_energy
	_noise.seed = randi()
	if lit_mesh and lit_mesh.material_override is StandardMaterial3D:
		# Duplicate so each fixture dims independently.
		_material = (lit_mesh.material_override as StandardMaterial3D).duplicate()
		lit_mesh.material_override = _material
		_base_emission = _material.emission_energy_multiplier
	GameState.flag_changed.connect(_on_flag_changed)
	set_powered(not GameState.has_flag(power_out_flag))
	if not red_flag.is_empty() and GameState.has_flag(red_flag):
		go_red()


func _process(delta: float) -> void:
	_time += delta
	# Mostly steady, with short irregular drop-outs.
	var n := _noise.get_noise_1d(_time * 9.0)
	var intensity := 1.0
	if n < -0.3:
		intensity = randf_range(1.0 - flicker_depth, 1.0) * 0.35
	_set_intensity(intensity)


func set_powered(value: bool) -> void:
	if is_red:
		return                      # red does not answer to the power
	is_powered = value
	set_process(is_powered and flicker)
	_set_intensity(1.0 if is_powered else 0.0)


func _set_intensity(intensity: float) -> void:
	light_energy = _base_energy * intensity
	visible = intensity > 0.0
	if _material:
		_material.emission_energy_multiplier = _base_emission * intensity


## Comes on red and flickering, whatever the power does from then on.
func go_red() -> void:
	set_powered(true)
	_normal = [light_color, _base_energy, flicker, flicker_depth,
		_material.emission if _material else Color.BLACK, _material.albedo_color if _material else Color.WHITE]
	is_red = true
	light_color = red_color
	_base_energy *= red_energy
	flicker = true
	flicker_depth = maxf(flicker_depth, 0.6)
	set_process(true)
	if _material:
		_material.emission = red_color
		_material.albedo_color = _material.albedo_color.lerp(red_color, 0.5)
	_set_intensity(1.0)


## Back to what it was before go_red() (a checkpoint restart), and to the power.
func go_normal() -> void:
	if not is_red:
		return
	is_red = false
	light_color = _normal[0]
	_base_energy = _normal[1]
	flicker = _normal[2]
	flicker_depth = _normal[3]
	if _material:
		_material.emission = _normal[4]
		_material.albedo_color = _normal[5]
	set_powered(not GameState.has_flag(power_out_flag))


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == power_out_flag:
		set_powered(not value)
	elif flag == red_flag and value and not is_red:
		go_red()
	elif flag == red_flag and not value and is_red:
		go_normal()
