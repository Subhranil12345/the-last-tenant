class_name Drizzle
extends GPUParticles3D
## Fine drizzle round the camera (owner, 5 Dec 2026: "make the outdoors cloudy
## and rainy or rather drizzles"). [PROPOSED]
##
## The drops are emitted in a box above and round the camera, and the box
## follows the camera; the drops themselves are in world space, so they keep
## falling where they are as the player walks. Each is drawn by
## assets/shaders/rain_drop.gdshader (owner, 21 Dec 2026: "they do not look
## real ... just plain white ... no texture"): a streak drawn out by its fall,
## mostly clear, a thin core thickening toward the drop and fading up its
## tail, what is behind it bent and lifted, lamps catching it, a faint grey of
## the sky's light, each drop its own strength. On the ground round him drops
## throw up flecks (Splashes, kept on the floor under the camera).
##
## `Roofs` (a GPUParticlesCollisionHeightField3D that moves with the box) is a
## depth map of everything below it, seen from above: a drop that reaches a
## roof, a balcony, a sunshade or a tree's crown is gone, and so is one that
## starts under one. So it never rains inside the building, even though the
## box goes in with the camera. It maps only what his eyes see (render layer
## 1, `heightfield_mask`): his own body, drawn only for 407's TV (layer BODY),
## stood under every drop as a roof and no rain reached the street from 18 Dec
## until 21 Dec 2026 ("I did not see the rain particles"). The drizzle's sound
## is in NightAmbience (Rain).

## Metres the emission box's centre sits above the camera.
@export var height_above: float = 5.0
## Indoors (the boxes of these fog volumes: the building, the basement): no
## drop is drawn inside one (rain_drop.gdshader), whatever the roofs' map lets
## through (owner, 21 Dec 2026: "why can I see rain inside the building?").
@export var indoors: Array[FogVolume] = []
## A camera move longer than this in one frame is a cut (a teleport, a
## wake-up): the drizzle starts again round the new place, already falling
## (preprocess), instead of being left behind.
@export var cut_distance: float = 4.0

var _last_camera := Vector3.INF
var _splashes: GPUParticles3D


func _ready() -> void:
	_splashes = get_node_or_null(^"Splashes") as GPUParticles3D
	_follow()
	var lows := PackedVector3Array()
	var highs := PackedVector3Array()
	for box in indoors:
		if box and lows.size() < 4:
			lows.append(box.global_position - box.size / 2.0)
			highs.append(box.global_position + box.size / 2.0)
	for material: ShaderMaterial in [_drop_material(self), _drop_material(get_node_or_null(^"Splashes") as GPUParticles3D)]:
		if material:
			material.set_shader_parameter(&"indoor_count", lows.size())
			material.set_shader_parameter(&"indoor_min", lows)
			material.set_shader_parameter(&"indoor_max", highs)


static func _drop_material(particles: GPUParticles3D) -> ShaderMaterial:
	if particles == null or not particles.draw_pass_1 is PrimitiveMesh:
		return null
	return (particles.draw_pass_1 as PrimitiveMesh).material as ShaderMaterial


## Is `point` inside one of the indoor boxes (no rain drawn there).
func is_indoors(point: Vector3) -> bool:
	for box in indoors:
		if box and AABB(box.global_position - box.size / 2.0, box.size).has_point(point):
			return true
	return false


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	global_position = at + Vector3.UP * height_above
	if _splashes:
		var query := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 4.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		var ground: float = (hit.position as Vector3).y if not hit.is_empty() else at.y - 1.6
		_splashes.global_position = Vector3(at.x, ground + 0.01, at.z)
	if _last_camera != Vector3.INF and _last_camera.distance_to(at) > cut_distance:
		restart()
	_last_camera = at


## The box drops are made in, in world space (for tests).
func emission_box() -> AABB:
	var process := process_material as ParticleProcessMaterial
	var half := process.emission_box_extents if process else Vector3.ZERO
	return AABB(global_position - half, half * 2.0)
