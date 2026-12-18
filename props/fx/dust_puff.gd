class_name DustPuff
extends CPUParticles3D
## A puff of old dust shaken loose (the M2 scares detailed, 18 Dec 2026): out
## of a closet's top track when something inside bangs its doors, off a door's
## head when it is slammed. Pale motes, a few millimetres across, that drift
## down slowly and are gone in a few seconds: seen in the torch's beam, never
## in the way (no collider). CPU particles, so it runs headless too.

## Throws one puff along a line `length` long (local X of `parent`, at `at`),
## and frees itself when the last mote has settled.
static func burst(parent: Node3D, at: Vector3, length: float, count: int = 64) -> DustPuff:
	var puff := DustPuff.new()
	puff.name = "DustPuff"
	puff.one_shot = true
	puff.emitting = false
	puff.amount = count
	puff.lifetime = 4.0
	puff.explosiveness = 0.85
	puff.randomness = 0.6
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(length * 0.5, 0.01, 0.02)
	puff.direction = Vector3(0.0, -0.3, 1.0)
	puff.spread = 70.0
	puff.initial_velocity_min = 0.05
	puff.initial_velocity_max = 0.4
	puff.gravity = Vector3(0.0, -0.12, 0.0)
	puff.damping_min = 0.6
	puff.damping_max = 1.2
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 2.0
	var mote := QuadMesh.new()
	mote.size = Vector2(0.007, 0.007)
	var dust := StandardMaterial3D.new()
	dust.albedo_color = Color(0.78, 0.74, 0.66, 0.8)
	dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	dust.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust.vertex_color_use_as_albedo = true
	mote.material = dust
	puff.mesh = mote
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.1, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	puff.color_ramp = fade
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.position = at
	parent.add_child(puff)
	puff.finished.connect(puff.queue_free)
	puff.restart()
	return puff
