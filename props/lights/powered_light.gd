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


func _process(delta: float) -> void:
	_time += delta
	# Mostly steady, with short irregular drop-outs.
	var n := _noise.get_noise_1d(_time * 9.0)
	var intensity := 1.0
	if n < -0.3:
		intensity = randf_range(1.0 - flicker_depth, 1.0) * 0.35
	_set_intensity(intensity)


func set_powered(value: bool) -> void:
	is_powered = value
	set_process(is_powered and flicker)
	_set_intensity(1.0 if is_powered else 0.0)


func _set_intensity(intensity: float) -> void:
	light_energy = _base_energy * intensity
	visible = intensity > 0.0
	if _material:
		_material.emission_energy_multiplier = _base_emission * intensity


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == power_out_flag:
		set_powered(not value)
