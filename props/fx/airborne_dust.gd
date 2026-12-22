class_name AirborneDust
extends GPUParticles3D
## Slow, world-anchored motes. Only the light crossing the room picks them out.

const MOTE := preload("res://assets/shaders/dust_mote.gdshader")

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
	draw_pass_1 = mote(0.008, Color(0.85, 0.82, 0.74, 0.7))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One soft speck, `size` metres across at its faint edge (its bright middle is
## about half that): dust_mote.gdshader, shared with DustPuff.
static func mote(size: float, colour: Color) -> QuadMesh:
	var speck := QuadMesh.new()
	speck.size = Vector2(size, size)
	var lit := ShaderMaterial.new()
	lit.shader = MOTE
	lit.set_shader_parameter(&"dust", colour)
	lit.set_shader_parameter(&"quad_size", size)
	speck.material = lit
	return speck
