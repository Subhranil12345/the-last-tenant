class_name PoweredLight
extends Light3D
## A building light wired to the power state (StoryFlags.POWER_OUT).
## Optionally flickers like a dying tube light. If `lit_mesh` is set, its
## emissive material dims with the light so the fixture itself goes dark too.
## A battery emergency lamp (`battery`) works the other way round: it comes on
## when the mains goes, unless its battery is flat (`dead`).

enum FlickerStyle {
	DROPOUTS,   ## mostly steady, with short irregular drop-outs
	STUTTER,    ## a failing starter: steady spells broken by bursts of rapid blinking, now and then dark before it strikes again
	DYING,      ## mostly dark or dim, struggling to strike: weak glows, blinks, a moment of light
}

@export var flicker: bool = false
## 0..1, how deep the flicker dips go.
@export_range(0.0, 1.0) var flicker_depth: float = 0.8
## How it flickers (owner, 5 Dec 2026: "some flickering randomly"). Each lamp
## draws its own random timings, so no two flicker alike.
@export var flicker_style: FlickerStyle = FlickerStyle.DROPOUTS
## The tube's buzz while it is lit and flickering (tube_buzz_loop.wav): it
## follows the light, loudest when lit, a faint tick in the dark. Empty: silent.
@export var buzz_sound: AudioStream
@export var buzz_db: float = -14.0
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
## The basement generator feeds it (The Investigation, Scene 10: the stair
## and corridor tubes, the basement hall; never a flat's lamp): once it runs
## (StoryFlags.GENERATOR_RUNNING) a mains lamp that is not dead burns again,
## and a battery lamp, its job done, goes dark.
@export var on_generator: bool = true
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
var _rng := RandomNumberGenerator.new()
enum _Phase { STEADY, BURST, DARK, GLOW }
var _phase: _Phase = _Phase.STEADY
var _phase_left: float = 0.0
var _blink_left: float = 0.0
var _blink_level: float = 1.0
var _buzz: AudioStreamPlayer3D


func _ready() -> void:
	_base_energy = light_energy
	_noise.seed = randi()
	_rng.randomize()
	if flicker_style == FlickerStyle.DYING:
		_enter(_Phase.DARK)
	else:
		_enter(_Phase.STEADY)
	if buzz_sound:
		_buzz = AudioStreamPlayer3D.new()
		_buzz.name = &"Buzz"
		_buzz.stream = buzz_sound
		_buzz.bus = &"SFX"
		_buzz.unit_size = 1.5
		_buzz.max_distance = 14.0
		_buzz.volume_db = buzz_db
		add_child(_buzz)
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
	if on_generator and GameState.has_flag(StoryFlags.GENERATOR_RUNNING):
		return not battery
	return GameState.has_flag(power_out_flag) == battery


func _process(delta: float) -> void:
	_set_intensity(_flicker_intensity(delta))


## This frame's share of full light, by flicker_style, `delta` seconds on.
func _flicker_intensity(delta: float) -> float:
	_time += delta
	if flicker_style == FlickerStyle.DROPOUTS or is_red:
		# Mostly steady, with short irregular drop-outs.
		var n := _noise.get_noise_1d(_time * 9.0)
		return randf_range(1.0 - flicker_depth, 1.0) * 0.35 if n < -0.3 else 1.0
	_phase_left -= delta
	if _phase_left <= 0.0:
		_next_phase()
	match _phase:
		_Phase.STEADY:
			return _rng.randf_range(0.94, 1.0) if flicker_style == FlickerStyle.STUTTER else _rng.randf_range(0.8, 0.95)
		_Phase.GLOW:
			return _rng.randf_range(0.22, 0.4)
		_Phase.DARK:
			return 0.0
	# A burst: the tube blinks on and off as the starter tries again and again.
	_blink_left -= delta
	if _blink_left <= 0.0:
		_blink_left = _rng.randf_range(0.03, 0.1)
		var high := 1.0 if flicker_style == FlickerStyle.STUTTER else 0.8
		_blink_level = high if _blink_level < 0.5 else _rng.randf_range(0.0, 0.12)
	return _blink_level


## What the tube does next: a stuttering one is mostly lit, a dying one mostly not.
func _next_phase() -> void:
	var roll := _rng.randf()
	if flicker_style == FlickerStyle.STUTTER:
		match _phase:
			_Phase.STEADY:
				_enter(_Phase.BURST if roll < 0.72 else _Phase.DARK)
			_Phase.BURST:
				_enter(_Phase.STEADY if roll < 0.8 else _Phase.DARK)
			_:
				_enter(_Phase.BURST)              # it strikes again, blinking
	else:
		match _phase:
			_Phase.DARK:
				_enter(_Phase.GLOW if roll < 0.4 else _Phase.BURST)
			_Phase.GLOW:
				_enter(_Phase.DARK if roll < 0.55 else _Phase.BURST)
			_Phase.BURST:
				_enter(_Phase.DARK if roll < 0.6 else _Phase.STEADY)
			_:
				_enter(_Phase.BURST if roll < 0.5 else _Phase.DARK)


func _enter(phase: _Phase) -> void:
	_phase = phase
	_blink_left = 0.0
	var dying := flicker_style == FlickerStyle.DYING
	match phase:
		_Phase.STEADY:
			_phase_left = _rng.randf_range(0.4, 2.0) if dying else _rng.randf_range(1.5, 6.0)
		_Phase.BURST:
			_phase_left = _rng.randf_range(0.2, 0.8) if dying else _rng.randf_range(0.25, 1.2)
		_Phase.DARK:
			_phase_left = _rng.randf_range(0.6, 3.0) if dying else _rng.randf_range(0.3, 1.6)
		_Phase.GLOW:
			_phase_left = _rng.randf_range(0.3, 1.5)


func set_powered(value: bool) -> void:
	if is_red:
		return                      # red does not answer to the power
	is_powered = value
	set_process(is_powered and flicker)
	_set_intensity(1.0 if is_powered else 0.0)
	if _buzz:
		if is_powered and flicker and not _buzz.playing:
			_buzz.play(_rng.randf_range(0.0, 5.0))  # not every tube from the same moment
		elif not (is_powered and flicker):
			_buzz.stop()


func _set_intensity(intensity: float) -> void:
	light_energy = _base_energy * intensity
	visible = intensity > 0.0
	if _buzz and _buzz.playing:
		_buzz.volume_db = buzz_db + linear_to_db(0.12 + 0.88 * intensity)
	if _material:
		_material.emission_energy_multiplier = _base_emission * intensity
	if _glow_material is ShaderMaterial:
		(_glow_material as ShaderMaterial).set_shader_parameter(&"glow", glow_through_energy * intensity)
	elif _glow_material is BaseMaterial3D:
		(_glow_material as BaseMaterial3D).emission_energy_multiplier = glow_through_energy * intensity


## A moment of trouble, for a scare: it blinks as a failing tube does for
## `seconds`, then burns as it did before. Only while it has power.
func burst(seconds: float) -> void:
	if not is_powered or is_red:
		return
	var was_flicker := flicker
	var was_style := flicker_style
	flicker = true
	flicker_style = FlickerStyle.STUTTER
	_enter(_Phase.BURST)
	_phase_left = seconds
	set_process(true)
	await get_tree().create_timer(seconds, false).timeout
	flicker = was_flicker
	flicker_style = was_style
	_enter(_Phase.STEADY)
	if not is_red:
		set_powered(should_be_lit())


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
	if flag == power_out_flag or flag == StoryFlags.GENERATOR_RUNNING or (flag == lit_flag and not lit_flag.is_empty()):
		set_powered(should_be_lit())
	elif flag == red_flag and value and not is_red:
		if red_delay > 0.0:
			await get_tree().create_timer(red_delay, false).timeout
			if not GameState.has_flag(red_flag) or is_red:
				return                  # taken back (a restart) before its turn came
		go_red()
	elif flag == red_flag and not value and is_red:
		go_normal()
