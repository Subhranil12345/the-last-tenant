class_name PoweredLight
extends Light3D
## A building light wired to the power state (StoryFlags.POWER_OUT).
## Optionally flickers like a dying tube light. If `lit_mesh` is set, its
## emissive material dims with the light so the fixture itself goes dark too.
## A battery emergency lamp (`battery`) works the other way round: it comes on
## when the mains goes, unless its battery is flat (`dead`).

@export var flicker: bool = false
## 0..1, how deep the flicker dips go.
@export_range(0.0, 1.0) var flicker_depth: float = 0.8
## Flag that, when set, means this light has no power.
@export var power_out_flag: StringName = StoryFlags.POWER_OUT
@export var lit_mesh: MeshInstance3D
## A battery emergency lamp (owner, 4 Dec 2026): dark while the mains is on,
## lit (weakly) once it is cut.
@export var battery: bool = false
## Its battery is flat (or its tube gone): dark whatever the power does. Only
## red_flag lights it, which is how the red shows it is not the wiring.
@export var dead: bool = false
## Story: once this flag is set the lamp burns, whatever the power does (307's
## bedroom lamp, lit again after the gate slams). Empty: never.
@export var lit_flag: StringName = &""
## Story: once this flag is set the lamp burns red, flickering, power or no
## power (owner, 3 Dec 2026: "suddenly the lights turn red in the building";
## 4 Dec 2026: only the battery emergency lamps, even dead ones, never the
## mains lamps). Empty: never.
@export var red_flag: StringName = &""
@export var red_color: Color = Color(1.0, 0.07, 0.04)
## Its energy when red, as a share of its normal energy.
@export var red_energy: float = 0.6
## Seconds after red_flag before this lamp turns, so the change can run along
## the building toward the player.
@export var red_delay: float = 0.0
## Cloth this lamp shows through (307's drawn curtains: owner, 4 Dec 2026):
## its first surface glows with the lamp, as the light coming through it
## would from outside (a lamp a few metres behind a curtain lights it far
## too little, through night glass, to read as a lit window). Its material:
## a ShaderMaterial with a `glow` parameter (props/decor/curtain_backlit.gdshader
## glows on the outside only), or a BaseMaterial3D with emission on.
@export var glow_through: Array[MeshInstance3D] = []
## The cloth's glow at full intensity.
@export var glow_through_energy: float = 0.5

var is_red: bool = false
var _normal: Array = []        # colour, energy, flicker, depth, glow, fitting colour before go_red()

var is_powered: bool = true

var _base_energy: float
var _material: StandardMaterial3D
var _base_emission: float = 1.0
var _glow_material: Material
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
	for cloth in glow_through:
		# One copy of the cloth's material for all of them: they glow together.
		if _glow_material == null and cloth.get_surface_override_material(0):
			_glow_material = cloth.get_surface_override_material(0).duplicate()
		if _glow_material:
			cloth.set_surface_override_material(0, _glow_material)
	GameState.flag_changed.connect(_on_flag_changed)
	set_powered(should_be_lit())
	if not red_flag.is_empty() and GameState.has_flag(red_flag):
		go_red()


## Lit or dark by the power and the story (not counting the red): mains lamps
## while the mains is on, battery lamps while it is off, dead ones never; a
## lamp whose lit_flag is set, always.
func should_be_lit() -> bool:
	if not lit_flag.is_empty() and GameState.has_flag(lit_flag):
		return true
	if dead:
		return false
	return GameState.has_flag(power_out_flag) == battery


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
	if _glow_material is ShaderMaterial:
		(_glow_material as ShaderMaterial).set_shader_parameter(&"glow", glow_through_energy * intensity)
	elif _glow_material is BaseMaterial3D:
		(_glow_material as BaseMaterial3D).emission_energy_multiplier = glow_through_energy * intensity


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
	set_powered(should_be_lit())


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == power_out_flag or (flag == lit_flag and not lit_flag.is_empty()):
		set_powered(should_be_lit())
	elif flag == red_flag and value and not is_red:
		if red_delay > 0.0:
			await get_tree().create_timer(red_delay, false).timeout
			if not GameState.has_flag(red_flag) or is_red:
				return                  # taken back (a restart) before its turn came
		go_red()
	elif flag == red_flag and not value and is_red:
		go_normal()
