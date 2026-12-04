class_name StreetLamp
extends OmniLight3D
## A sodium street lamp that is not burning as it should (owner, 4 Dec 2026:
## "make the vibe more spooky"; tools/greybox/gen_street.py STREET_LAMP_FAULTS).
## The street is not on the building's power, so this answers to nothing in
## the story: it is how the lamp is.
##
## FAILING: a sodium lamp at the end of its life cycles. It burns, then
## stutters, goes out, and after a while strikes again, coming up dim and
## pinkish before it reaches its orange. DEAD: burnt out; the light is off and
## the lens is dark glass.
##
## `lamp_head` is the Streetlight_Lamp model the light hangs under: its lens
## (the surface whose material is lamp_sodium_lens) gets its own copy of that
## material and follows the light.

enum Fault { NONE, FAILING, DEAD }

const LENS_MATERIAL := &"lamp_sodium_lens"
const DARK_LENS := preload("res://assets/materials/kit/lamp_off_glass.tres")
## The pink of a sodium lamp striking, before it warms to orange.
const STRIKE_COLOR := Color(1.0, 0.42, 0.38)

@export var fault: Fault = Fault.NONE
@export var lamp_head: Node3D
## Seconds it burns between failures (a random time in this range).
@export var burn_seconds: Vector2 = Vector2(4.0, 9.0)
## Seconds it stays out.
@export var out_seconds: Vector2 = Vector2(1.2, 3.5)
## Seconds it takes to come back up after striking.
@export var warm_up_seconds: float = 2.5

var _base_energy: float
var _base_color: Color
var _lens: StandardMaterial3D
var _base_emission: float
var _base_lens_emission: Color
var _rng := RandomNumberGenerator.new()
var _phase := 0               # 0 burning, 1 stuttering, 2 out, 3 warming up
var _left: float = 0.0
var _stutter_flip: float = 0.0
var _on := true


func _ready() -> void:
	_base_energy = light_energy
	_base_color = light_color
	_rng.seed = hash(name)
	_find_lens()
	match fault:
		Fault.DEAD:
			visible = false
			light_energy = 0.0
			if lamp_head:
				_set_lens_override(DARK_LENS)
			set_process(false)
		Fault.FAILING:
			_left = _rng.randf_range(burn_seconds.x, burn_seconds.y)
			set_process(true)
		_:
			set_process(false)


func _process(delta: float) -> void:
	_left -= delta
	match _phase:
		0:
			_set_level(1.0, 0.0)
			if _left <= 0.0:
				_phase = 1
				_left = _rng.randf_range(0.6, 1.6)
		1:
			_stutter_flip -= delta
			if _stutter_flip <= 0.0:
				_on = not _on
				_stutter_flip = _rng.randf_range(0.03, 0.14) if _on else _rng.randf_range(0.02, 0.25)
			_set_level(_rng.randf_range(0.55, 1.0) if _on else 0.0, 0.0)
			if _left <= 0.0:
				_phase = 2
				_left = _rng.randf_range(out_seconds.x, out_seconds.y)
		2:
			_set_level(0.0, 0.0)
			if _left <= 0.0:
				_phase = 3
				_left = warm_up_seconds
		3:
			var up := 1.0 - clampf(_left / warm_up_seconds, 0.0, 1.0)
			_set_level(lerpf(0.12, 1.0, up * up), 1.0 - up)
			if _left <= 0.0:
				_phase = 0
				_left = _rng.randf_range(burn_seconds.x, burn_seconds.y)


## 0 = out, 1 = full; `strike` 0..1 tints it toward the striking pink.
func _set_level(level: float, strike: float) -> void:
	light_energy = _base_energy * level
	light_color = _base_color.lerp(STRIKE_COLOR, strike)
	visible = level > 0.0
	if _lens:
		_lens.emission_energy_multiplier = _base_emission * level
		_lens.emission = _base_lens_emission.lerp(STRIKE_COLOR, strike)


func _find_lens() -> void:
	if lamp_head == null:
		return
	for mesh: MeshInstance3D in lamp_head.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material and material.resource_name == LENS_MATERIAL and material is StandardMaterial3D:
				_lens = (material as StandardMaterial3D).duplicate() as StandardMaterial3D
				_base_emission = _lens.emission_energy_multiplier
				_base_lens_emission = _lens.emission
				mesh.set_surface_override_material(i, _lens)
				return


func _set_lens_override(material: Material) -> void:
	for mesh: MeshInstance3D in lamp_head.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i)
			if own and own.resource_name == LENS_MATERIAL:
				mesh.set_surface_override_material(i, material)
	_lens = null


## Whether the lamp is giving light now (tests).
func is_lit() -> bool:
	return visible and light_energy > 0.0
