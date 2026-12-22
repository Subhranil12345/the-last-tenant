class_name CeilingDrip
extends Node3D
## Water coming through a ceiling (the Japanese conversion, M2; S3: 103's
## kitchen, from the flat above). A dark wet stain spreads on the ceiling, a
## drop swells under it, lets go and falls, and rings out on a puddle that
## grows on the floor. Seen by his eyes (layer 1), lit only by what lights
## the room; the drop catches his torch. Visual only (a film of water, a drop).
##
## The node stands on the floor under the drip; `ceiling` is the ceiling's
## height over it. Hidden until `start()`.
##
## With `autostart` it is an old leak (the drips upstairs, owner 18 Dec 2026:
## "water droplets wherever applicable ... with a subtle drop sound"): there
## from the start, already its size, a drop every `every` seconds give or take
## `every_jitter`, quiet (`drip_volume_db`). A puddle_radius of 0 is a drop
## falling into a vessel: no puddle, no ring, it is gone into it.

const STAIN := preload("res://props/water/wet_stain.gdshader")

@export var ceiling: float = 2.6
## Seconds between drops.
@export var every: float = 0.95
@export var drip_sound: AudioStream
@export var stain_radius: float = 0.32
@export var puddle_radius: float = 0.42
## Seconds for the stain and the puddle to reach their size (0: at once).
@export var spread_seconds: float = 25.0
## Dripping from the start (an old leak), not when a beat starts it.
@export var autostart: bool = false
## Each gap between drops is `every` times 1 give or take this.
@export_range(0.0, 0.9) var every_jitter: float = 0.0
## How loud a drop is.
@export var drip_volume_db: float = 0.0
## How far a drop is heard.
@export var drip_max_distance: float = 0.0

var running: bool = false
var drops: int = 0
var stain: MeshInstance3D
var puddle: MeshInstance3D
var drop: MeshInstance3D

var _ring: MeshInstance3D
var _audio: AudioStreamPlayer3D
var _spread: float = 0.0


func _ready() -> void:
	visible = false
	# Soft, uneven blots (wet_stain.gdshader): a brown-grey stain soaking
	# through the ceiling, a dark glossy puddle on the floor.
	var soak := ShaderMaterial.new()
	soak.shader = STAIN
	soak.set_shader_parameter(&"colour", Color(0.16, 0.13, 0.1))
	soak.set_shader_parameter(&"opacity", 0.8)
	soak.set_shader_parameter(&"gloss", 0.5)
	soak.set_shader_parameter(&"seed", 5.0)
	var pool := ShaderMaterial.new()
	pool.shader = STAIN
	pool.set_shader_parameter(&"colour", Color(0.015, 0.017, 0.02))
	pool.set_shader_parameter(&"opacity", 0.7)
	pool.set_shader_parameter(&"gloss", 0.97)
	pool.set_shader_parameter(&"seed", 11.0)
	stain = _disc("Stain", soak)
	stain.position.y = ceiling - 0.0015
	stain.rotation.x = PI                             # facing down
	puddle = _disc("Puddle", pool)
	puddle.position.y = 0.002
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.5, 0.56, 0.6, 0.55)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.0
	water.metallic_specular = 1.0
	drop = MeshInstance3D.new()
	drop.name = "Drop"
	var bead := SphereMesh.new()
	bead.radius = 0.006
	bead.height = 0.016
	bead.radial_segments = 16
	bead.rings = 8
	drop.mesh = bead
	drop.material_override = water
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drop)
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.6, 0.65, 0.7, 0.5)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.roughness = 0.0
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.045
	torus.outer_radius = 0.05
	torus.rings = 24
	torus.ring_segments = 4
	_ring.mesh = torus
	_ring.material_override = ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.003
	_ring.scale = Vector3(1.0, 0.1, 1.0)
	_ring.visible = false
	add_child(_ring)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position.y = 0.05
	add_child(_audio)
	for mesh: MeshInstance3D in [stain, puddle, drop, _ring]:
		mesh.add_to_group(&"visual_only")
	_audio.volume_db = drip_volume_db
	if drip_max_distance > 0.0:
		_audio.max_distance = drip_max_distance
	puddle.visible = puddle_radius > 0.0
	_set_spread(0.0)
	if autostart:
		start.call_deferred()


func _disc(disc_name: String, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = disc_name
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)                    # scaled to its radius
	mesh.mesh = plane
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh


## The water starts coming through.
func start() -> void:
	if running:
		return
	running = true
	visible = true
	if spread_seconds <= 0.0:
		_set_spread(1.0)
	else:
		var grow := create_tween()
		grow.tween_method(_set_spread, 0.08, 1.0, spread_seconds)
	_drip_loop()


func stop() -> void:
	running = false


func _set_spread(amount: float) -> void:
	_spread = amount
	var s := maxf(amount, 0.001)
	stain.scale = Vector3(stain_radius * s, 1.0, stain_radius * s)
	puddle.scale = Vector3(puddle_radius * s, 1.0, puddle_radius * s * 0.8)


func _drip_loop() -> void:
	while running and is_inside_tree():
		var gap := every * randf_range(1.0 - every_jitter, 1.0 + every_jitter)
		# The drop swells under the stain, lets go and falls (g = 9.8).
		drop.position = Vector3(0.0, ceiling - 0.008, 0.0)
		drop.scale = Vector3.ONE * 0.2
		var swell := create_tween()
		swell.tween_property(drop, "scale", Vector3.ONE, gap * 0.55)
		await swell.finished
		var fall_time := sqrt(2.0 * ceiling / 9.8)
		var fall := create_tween()
		fall.tween_property(drop, "position:y", 0.0, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await fall.finished
		drops += 1
		drop.scale = Vector3.ONE * 0.01
		if drip_sound:
			_audio.stream = drip_sound
			_audio.pitch_scale = randf_range(0.9, 1.12)
			_audio.play()
		if puddle_radius > 0.0:
			_ring.visible = true
			_ring.scale = Vector3(0.3, 0.1, 0.3)
			var ring := create_tween()
			ring.tween_property(_ring, "scale", Vector3(2.2, 0.1, 2.2), 0.5)
			await ring.finished
			_ring.visible = false
		else:
			await get_tree().create_timer(0.5, false).timeout
		await get_tree().create_timer(maxf(gap * 0.45 - 0.5, 0.05), false).timeout
