class_name LiftShaft
extends Node3D
## The lift's moving parts (Building/Lift/Shaft, tools/greybox/gen_building.py
## "The lift"): the car with its own gate, its ropes, the counterweight and
## its ropes. The Japanese conversion's S2 (M2) has the car come down to the
## ground floor by itself, open with a figure in it, and climb away; the
## ropes, the counterweight and every landing's dial go with it.
##
## The pieces keep the generator's places as the start: the car waits at
## `start_storey`. Moving it is `move_car()`; a car light (in its ceiling
## fitting) and the car's gate (`fold_car_gate()`) are for the scene.

## Metres from one landing to the next.
@export var storey_height: float = 3.0
## Top of the car's rope hitch over its floor (gen_building.py CAR_HITCH).
@export var car_hitch: float = 2.52
## Top of the counterweight's hitch over its foot (CW_HITCH).
@export var counterweight_hitch: float = 2.35
## Under the roof, where the ropes go over the sheave (SHAFT_TOP).
@export var shaft_top: float = 14.8
## The landings' dials (Building/Lift/Dials).
@export var dials: Node3D
@export var motor_sound: AudioStream

## The car's floor over the ground floor's (metres).
var car_y: float = 0.0
var car: Node3D
var car_gate: Node3D
var car_light: OmniLight3D

var _car_ropes: Node3D
var _counterweight: Node3D
var _counterweight_ropes: Node3D
## The counterweight's foot plus the car's floor: the ropes' length is fixed.
var _balance: float = 0.0
var _audio: AudioStreamPlayer3D
var _gate_width: float = 0.994


func _ready() -> void:
	car = get_node(^"Car") as Node3D
	_car_ropes = get_node_or_null(^"CarRopes") as Node3D
	_counterweight = get_node_or_null(^"Counterweight") as Node3D
	_counterweight_ropes = get_node_or_null(^"CounterweightRopes") as Node3D
	car_gate = car.find_child("Lift_Car_Gate", true, false) as Node3D
	car_y = car.position.y
	_balance = (_counterweight.position.y if _counterweight else 0.0) + car_y
	car_light = OmniLight3D.new()
	car_light.name = "CarLight"
	car_light.light_color = Color(1.0, 0.86, 0.64)
	car_light.light_energy = 0.0
	car_light.omni_range = 3.2
	car_light.shadow_enabled = true
	car.add_child(car_light)
	car_light.position = Vector3(0.0, 2.1, -0.62)        # under the fitting in the car's ceiling
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 6.0
	car.add_child(_audio)
	_audio.position = Vector3(0.0, 1.2, -0.6)


## The storey the car's floor is at (fractional while it moves).
func car_storey() -> float:
	return car_y / storey_height


## Puts the car's floor at `y` and everything hung on its ropes with it.
func set_car_y(y: float) -> void:
	car_y = y
	car.position.y = y
	if _car_ropes:
		_car_ropes.position.y = y + car_hitch
		_car_ropes.scale.y = maxf(shaft_top - (y + car_hitch), 0.01)
	if _counterweight:
		var foot := _balance - y
		_counterweight.position.y = foot
		if _counterweight_ropes:
			_counterweight_ropes.position.y = foot + counterweight_hitch
			_counterweight_ropes.scale.y = maxf(shaft_top - (foot + counterweight_hitch), 0.01)
	if dials:
		for dial: Node in dials.get_children():
			if dial is FloorDial:
				(dial as FloorDial).point_at_storey(car_storey())


## The car runs to `storey` at a lift's pace (`seconds` for the whole run).
func move_car(storey: int, seconds: float) -> void:
	if motor_sound:
		_audio.stream = motor_sound
		_audio.play()
	var run := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	run.tween_method(set_car_y, car_y, storey * storey_height, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await run.finished


## The car's own collapsible gate folds back toward its +X jamb (1 open, 0 shut).
func fold_car_gate(amount: float, seconds: float) -> void:
	if car_gate == null:
		return
	var k := lerpf(1.0, 0.14, amount)
	var fold := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fold.tween_property(car_gate, "scale:x", k, seconds).set_trans(Tween.TRANS_SINE)
	fold.tween_property(car_gate, "position:x", _gate_width * 0.5 * (1.0 - k), seconds).set_trans(Tween.TRANS_SINE)
	await fold.finished
