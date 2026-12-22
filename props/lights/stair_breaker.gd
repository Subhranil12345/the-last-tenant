class_name StairBreaker
extends Node3D
## The 3F stair-light breaker (levels/part1/matsubara/stairs_up.gd runs it): an
## open knife-switch panel (tools/blender/build_stair_breaker.py). Its blades
## are up while the stairs have light; tripped, they fall open and hang out over
## the case; a fuse goes into the spring clips; reset, they are pushed up home
## and the pilot lamp turns green. 階段灯 on its plate, 入 and 切 beside the blades.

## How far the blades hang open (degrees from shut).
const OPEN_DEGREES := 160.0
const FALL_SECONDS := 0.34
const PUSH_SECONDS := 0.24

var tripped := false
var _swing: Tween

@onready var use := $Use as Interactable
@onready var lever := $Lever as Node3D
@onready var fuse := $Fuse as Node3D
@onready var _glow := $Glow as OmniLight3D
@onready var _lens := ($Indicator as MeshInstance3D).material_override as StandardMaterial3D


## The blades fall open (`at_once`: they already have).
func trip(at_once: bool = false) -> void:
	tripped = true
	if _swing:
		_swing.kill()
	if at_once:
		lever.rotation_degrees.x = OPEN_DEGREES
		return
	_swing = create_tween()
	_swing.tween_property(lever, "rotation_degrees:x", OPEN_DEGREES, FALL_SECONDS) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## He pushes them home. Await it: the contact is at the end.
func reset(at_once: bool = false) -> void:
	tripped = false
	if _swing:
		_swing.kill()
	if at_once:
		lever.rotation_degrees.x = 0.0
		return
	_swing = create_tween()
	_swing.tween_property(lever, "rotation_degrees:x", 0.0, PUSH_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _swing.finished


func fit_fuse() -> void:
	fuse.visible = true


## The pilot lamp lit in `colour`.
func light_lamp(colour: Color) -> void:
	_lens.emission = colour
	_lens.emission_energy_multiplier = 3.0
	_glow.visible = true
	_glow.light_color = colour
