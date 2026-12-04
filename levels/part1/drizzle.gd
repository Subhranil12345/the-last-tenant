class_name Drizzle
extends GPUParticles3D
## Fine drizzle round the camera (owner, 5 Dec 2026: "make the outdoors cloudy
## and rainy or rather drizzles"). [PROPOSED]
##
## The drops are emitted in a box above and round the camera, and the box
## follows the camera; the drops themselves are in world space, so they keep
## falling where they are as the player walks. They are thin, faint streaks,
## lit by the scene's lights (seen against a street lamp, dark elsewhere, white
## in a lightning flash), never glowing on their own.
##
## `Roofs` (a GPUParticlesCollisionHeightField3D that moves with the box) is a
## depth map of everything below it, seen from above: a drop that reaches a
## roof, a balcony, a sunshade or a tree's crown is gone, and so is one that
## starts under one. So it never rains inside the building, even though the
## box goes in with the camera. The drizzle's sound is in NightAmbience (Rain).

## Metres the emission box's centre sits above the camera.
@export var height_above: float = 5.0
## A camera move longer than this in one frame is a cut (a teleport, a
## wake-up): the drizzle starts again round the new place, already falling
## (preprocess), instead of being left behind.
@export var cut_distance: float = 4.0

var _last_camera := Vector3.INF


func _ready() -> void:
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	global_position = at + Vector3.UP * height_above
	if _last_camera != Vector3.INF and _last_camera.distance_to(at) > cut_distance:
		restart()
	_last_camera = at


## The box drops are made in, in world space (for tests).
func emission_box() -> AABB:
	var process := process_material as ParticleProcessMaterial
	var half := process.emission_box_extents if process else Vector3.ZERO
	return AABB(global_position - half, half * 2.0)
