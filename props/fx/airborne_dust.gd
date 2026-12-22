class_name AirborneDust
extends GPUParticles3D
## Slow, world-anchored motes. Only the light crossing the room picks them out.

## Width, height and depth of the volume, centred on this node.
@export var volume: Vector3


func _ready() -> void:
	lifetime = 14.0
	local_coords = false
	visibility_aabb = AABB(-volume * 0.5, volume).grow(0.5)
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = volume * 0.5
	motion.direction = Vector3(0.3, 0.1, 0.2)
	motion.spread = 180.0
	motion.initial_velocity_min = 0.005
	motion.initial_velocity_max = 0.03
	motion.gravity = Vector3(0.0, -0.002, 0.0)
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.4
	motion.turbulence_noise_scale = 3.0
	motion.scale_min = 0.5
	motion.scale_max = 1.2
	process_material = motion
	var speck := QuadMesh.new()
	speck.size = Vector2(0.004, 0.004)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(0.85, 0.82, 0.74, 0.7)
	lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lit.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lit.billboard_keep_scale = true
	lit.roughness = 1.0
	speck.material = lit
	draw_pass_1 = speck
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
