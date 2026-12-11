class_name NightWeather
extends Node
## The night's weather (owner, 3 Dec 2026: "the weather outside should be foggy
## and the lighting should be cool slightly bluish under the moonlight ... to
## make the ambience scary"). The fog itself is set on the level's Environment
## (levels/part1/part1.tscn): cool blue-grey distance fog that lies thicker near
## the ground, and volumetric fog that the moon and the sodium lamps light up.
## A FogVolume with negative density keeps the volumetric fog out of Maya's
## building.
##
## The distance fog is not tied to a place: it is measured from the camera. So
## this node thins it while the camera is inside the building (inside
## `indoor_area`, the same volume the night ambience uses): a corridor is not
## misty, but the yard seen from the lobby is. It blends over `blend_seconds`
## as the player walks in or out, and jumps at once when the camera does (a
## cut, a teleport).
##
## The volumetric fog's depth blends the same way (room redesign, approved
## 12 Dec 2026): outdoors its froxels run out to `outdoor_fog_length` for the
## street's long views; indoors no room is deeper than the corridors, so the
## same froxels are spread over `indoor_fog_length` and the haze near the lens
## (the lamps' halos, the camcorder's beam) is finer, at the same cost.

## The level's environment.
@export var world: WorldEnvironment
## Being inside this volume counts as indoors (any of its CollisionShape3D boxes:
## the building, and the flooded generator room that runs on past it).
@export var indoor_area: Area3D
@export var outdoor_fog_density: float = 0.022
@export var indoor_fog_density: float = 0.002
@export var outdoor_height_density: float = 0.2
@export var indoor_height_density: float = 0.0
## How far the volumetric fog is computed (Environment.volumetric_fog_length).
@export var outdoor_fog_length: float = 96.0
@export var indoor_fog_length: float = 28.0
@export var blend_seconds: float = 1.2

## 0 = outdoor fog, 1 = indoor fog.
var indoor_blend: float = 0.0

var _last_camera_position := Vector3.INF


func _ready() -> void:
	_apply()


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or world == null or world.environment == null:
		return
	var at := camera.global_position
	var target := 1.0 if is_indoors(at) else 0.0
	if _last_camera_position.distance_to(at) > 2.0:
		indoor_blend = target                       # a cut: no fade
	else:
		indoor_blend = move_toward(indoor_blend, target, delta / maxf(blend_seconds, 0.01))
	_last_camera_position = at
	_apply()


## Whether a point is inside the indoor volume.
func is_indoors(point: Vector3) -> bool:
	if indoor_area == null:
		return false
	for child in indoor_area.get_children():
		var shape := child as CollisionShape3D
		if shape and shape.shape is BoxShape3D:
			var local := shape.global_transform.affine_inverse() * point
			var half := (shape.shape as BoxShape3D).size / 2.0
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				return true
	return false


func _apply() -> void:
	if world == null or world.environment == null:
		return
	var env := world.environment
	env.fog_density = lerpf(outdoor_fog_density, indoor_fog_density, indoor_blend)
	env.fog_height_density = lerpf(outdoor_height_density, indoor_height_density, indoor_blend)
	var length := lerpf(outdoor_fog_length, indoor_fog_length, indoor_blend)
	if not is_equal_approx(env.volumetric_fog_length, length):
		env.volumetric_fog_length = length
