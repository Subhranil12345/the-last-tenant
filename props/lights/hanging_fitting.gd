class_name HangingFitting
extends Node3D
## A tube-light batten that has come away from the ceiling at one end and hangs
## from the other by its last screw, its flex looping down to it (owner, 5 Dec
## 2026: "some like broken and hanging to give it more sense of horror"). It
## sways a little in the draught. Visual only: its lowest point stays above the
## player's head (building_test checks it). A working one is lit by a
## PoweredLight placed at its LightAt marker, by the tube's middle.

## How far the loose end has dropped (degrees below the ceiling).
@export var drop_degrees: float = 35.0
## The sway either way (degrees), and how long one swing takes (seconds).
@export var sway_degrees: float = 1.2
@export var sway_period: float = 4.6

var _time: float = 0.0

@onready var _drop: Node3D = $Drop


func _ready() -> void:
	_time = randf() * sway_period          # no two swing in step
	_drop.rotation.z = deg_to_rad(drop_degrees)


func _process(delta: float) -> void:
	_time += delta
	_drop.rotation.z = deg_to_rad(drop_degrees + sway_degrees * sin(TAU * _time / sway_period))
