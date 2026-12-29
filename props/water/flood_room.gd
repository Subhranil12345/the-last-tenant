class_name FloodRoom
extends Node3D
## The flooded generator room (owner, 6 Dec 2026: "the generator room need to
## be kinda submerged in water and larger with fog ... footsteps here and
## there"; layout approved the same day: a long hall, shin-deep water, low fog
## thicker toward the far end, unseen steps in the water with a ripple where
## each lands).
##
##   water     a plane `size` across at this node (its surface), drawn by
##             assets/shaders/flood_water.gdshader; no collision (the floor
##             is `depth` below). Wading (feet under the surface inside it)
##             slows him to `wade_speed` and his footsteps splash; every step
##             he takes rings the water where that foot comes down, and as he
##             moves each leg throws small ripples ahead of him (owner,
##             21 Dec 2026: "the ripples ... weird ... It should match").
##   steps     while he is in the room, now and then two or three steps
##             splash somewhere in the fog round him, never where he is
##             looking, each ringing the water; nobody is there. The camcorder
##             hears them (they are on its recordings).
##   fog       the FogVolume children, low over the water and thicker toward
##             the far end. While he is in the room the night's own fog (the
##             Environment's global volumetric density) is taken out, so only
##             the room's own shows; it comes back when he leaves. The
##             building's fog-clearing volumes stop short of this room
##             (levels/part1/part1.tscn): they would cancel its fog.
##   ambience  drips and lapping, while he is in the room.
##   detail    (owner, 21 Dec 2026: "very low graphics ... particles ... make
##             the water kind of dirty"): dust hanging in the air that only
##             his torch shows (Dust), rubbish floating on it, bobbing and
##             turning (FLOATING), and flecks thrown up at his legs when he
##             walks or runs in it, not when he creeps (Splashes).
## Dry places (the steps' landing, the plinth) and the columns are given in
## world X/Z (`dry`, `posts`): no unseen step lands on them.

signal phantom_step(at: Vector3)

## The water's extent in X and Z (metres), centred on this node.
@export var size: Vector2 = Vector2(24.0, 12.0)
## Water over the floor (metres).
@export var depth: float = 0.3
## His speed while wading (fraction of walking and running).
@export var wade_speed: float = 0.8
@export var wade_steps: Array[AudioStream] = []
@export var ambience: AudioStream
## Seconds between the unseen steps (random in this range).
@export var phantom_every: Vector2 = Vector2(5.0, 10.0)
## How far from him they splash (random in this range).
@export var phantom_distance: Vector2 = Vector2(4.0, 9.0)
## Out of his view: at least this many degrees off where he is looking.
@export var phantom_off_view: float = 70.0
## Dry rectangles in world X/Z (the landing and steps, the plinth).
@export var dry: Array[Rect2] = []
## Columns in world X/Z.
@export var posts: PackedVector2Array = PackedVector2Array()
## Leaking pipe flanges in world space. Drops ripple the surface but do not count as footsteps.
@export var leaks := PackedVector3Array()
## A battery lantern someone left (world position; INF: none): with the power
## out the one light in the room besides his torch, far off, the mannequins
## standing dark against it, its glow on the water.
@export var lantern_at: Vector3 = Vector3.INF
## How far below the surface he still counts as in the room (the steps down,
## the landing): metres.
@export var room_reach: float = 1.6

## Rubbish floating on the water: where (x, z from its middle, m), what, its
## size (m), its turn (radians). Gathered toward the walls and the columns,
## where the film is.
const FLOATING: Array[Array] = [
	[Vector2(-9.8, -5.2), "paper", Vector2(0.21, 0.3), 0.4],
	[Vector2(-6.1, 4.9), "plank", Vector2(0.12, 0.9), 1.2],
	[Vector2(-4.3, -3.4), "bottle", Vector2(0.07, 0.24), 2.1],
	[Vector2(-2.0, 5.3), "foam", Vector2(0.3, 0.22), 0.3],
	[Vector2(0.4, -5.4), "paper", Vector2(0.21, 0.3), 2.6],
	[Vector2(1.6, 3.4), "bottle", Vector2(0.06, 0.2), 0.9],
	[Vector2(3.9, -5.0), "foam", Vector2(0.24, 0.18), 1.7],
	[Vector2(5.6, 5.1), "paper", Vector2(0.15, 0.21), 0.2],
	[Vector2(-7.4, 1.6), "paper", Vector2(0.21, 0.3), 1.1],
	[Vector2(8.8, 4.7), "plank", Vector2(0.1, 0.7), 2.9],
]

## Ripple slots (flood_water.gdshader's `ripples`), and how long one runs.
const RIPPLES := 32
const RIPPLE_LIFE := 2.6
## While he wades, a leg throws a ripple each this far moved (m); the legs
## this far either side of him and ahead (m).
const WAKE_EVERY := 0.11
const LEG_SIDE := 0.13
const LEG_AHEAD := 0.1

var in_room: bool = false
var wading: bool = false
## Ripples his legs have thrown (tests).
var wake_ripples: int = 0
var _wake_moved: float = 0.0
var _floating: Array[MeshInstance3D] = []
var _drops: Array[MeshInstance3D] = []
## The battery lantern's light (null without one).
var lantern: OmniLight3D
var _splashes: GPUParticles3D
var _wake_leg: int = 0
var _was_at := Vector3.INF
## Steps heard so far (for the story and the tests).
var phantom_count: int = 0

var _player: Player
var _now: float = 0.0
var _ripples: Array[Vector4] = []
var _next_ripple: int = 0
var _phantom_wait: float = 0.0
var _night_fog: float = -1.0       # the Environment's density while he is in here (-1: not taken)
var _material: ShaderMaterial
var _reflection: SubViewport
var _mirror: Camera3D

@onready var _water: MeshInstance3D = $Water
@onready var _ambience: AudioStreamPlayer3D = $Ambience
@onready var _steps: Array[AudioStreamPlayer3D] = [$Step0, $Step1]


func _ready() -> void:
	# The plane carries the water shader (a surface override set in the scene
	# would be dropped: the node has no mesh yet when it loads).
	var plane := (_water.mesh as PlaneMesh).duplicate() as PlaneMesh
	plane.size = size + Vector2(0.2, 0.2)     # its edges 10 cm into the walls: no seam
	plane.material = plane.material.duplicate()
	_water.mesh = plane
	_water.layers = CameraLayers.bit(CameraLayers.WATER)
	# Low over the water everywhere, and a deeper bank over the far end.
	var low := $FogLow as FogVolume
	low.size = Vector3(size.x, 1.8, size.y)
	low.position = Vector3(0.0, 0.55, 0.0)
	var far := $FogFar as FogVolume
	far.size = Vector3(size.x * 0.45, 3.4, size.y)
	far.position = Vector3(size.x * 0.275, 1.6, 0.0)
	_material = plane.material as ShaderMaterial
	for i in RIPPLES:
		_ripples.append(Vector4.ZERO)
	if _material:
		_material.set_shader_parameter(&"room_centre", Vector2(global_position.x, global_position.z))
		_material.set_shader_parameter(&"room_half", size / 2.0)
		var columns := PackedVector4Array()
		for post in posts.slice(0, 8):
			columns.append(Vector4(post.x, post.y, 0.32, 0.0))
		_material.set_shader_parameter(&"posts", columns)
		_material.set_shader_parameter(&"post_count", columns.size())
	_ambience.stream = ambience
	_phantom_wait = randf_range(phantom_every.x, phantom_every.y) * 0.5
	_add_dust()
	_add_floating()
	_add_splashes()
	_add_leaks()
	if lantern_at != Vector3.INF:
		_add_lantern()


func _process(delta: float) -> void:
	_now += delta
	if _material:
		_material.set_shader_parameter(&"now", _now)
	if _player == null:
		# The player joins its group in its own _ready, which may come after this one's.
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
		_player.footstep.connect(_on_his_step)
	var feet := _player.global_position
	var local := feet - global_position
	var inside := absf(local.x) < size.x / 2.0 and absf(local.z) < size.y / 2.0
	_set_in_room(inside and local.y < room_reach and local.y > -depth - 0.5)
	_update_reflection()
	_set_wading(inside and local.y < 0.0 and local.y > -depth - 0.5)
	if wading:
		_wake(feet)
	else:
		_was_at = Vector3.INF
	if _splashes:
		var heard := wading and _player.noise() > 0.0
		if _splashes.emitting != heard:
			_splashes.emitting = heard
		if heard:
			_splashes.global_position = Vector3(feet.x, global_position.y + 0.01, feet.z) - _player.global_basis.z * 0.12
	if lantern:
		lantern.light_energy = 1.4 * (0.9 + 0.1 * sin(_now * 1.3) * sin(_now * 3.7 + 1.0))
	for i in _floating.size():
		var piece := _floating[i]
		var t := _now * 0.7 + i * 1.9
		piece.position.y = 0.004 + 0.006 * sin(t)
		piece.rotation.x = 0.04 * sin(t * 1.3)
		piece.rotation.z = 0.04 * cos(t * 1.1)
	if in_room:
		_drip(delta)
		_phantom_wait -= delta
		if _phantom_wait <= 0.0:
			_phantom_wait = randf_range(phantom_every.x, phantom_every.y)
			_phantom_walk()


func _add_leaks() -> void:
	var bead := SphereMesh.new()
	bead.radius = 0.008
	bead.height = 0.044
	bead.radial_segments = 16
	bead.rings = 8
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.37, 0.5, 0.53)
	water.roughness = 0.06
	water.metallic = 0.5
	bead.material = water
	for source in leaks:
		var drop := MeshInstance3D.new()
		drop.name = "Leak%d" % _drops.size()
		drop.add_to_group(&"visual_only")
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.mesh = bead
		add_child(drop)
		drop.global_position = source
		_drops.append(drop)


func _drip(delta: float) -> void:
	for i in _drops.size():
		var source := leaks[i]
		var seconds := sqrt(2.0 * (source.y - global_position.y) / 9.8)
		var period := seconds + 0.37 + i * 0.31
		var t := fmod(_now + 0.45 * i, period)
		var drop := _drops[i]
		if t >= seconds and t - delta < seconds:
			ripple(source, 0.34)
		drop.visible = t < seconds
		drop.global_position.y = source.y - 4.9 * t * t
		drop.scale.y = 0.4 + 2.2 * t


## Rings the water at `at` (world), `strength` 0..1.
func ripple(at: Vector3, strength: float = 1.0) -> void:
	_ripples[_next_ripple] = Vector4(at.x, at.z, _now, strength)
	_next_ripple = (_next_ripple + 1) % _ripples.size()
	if _material:
		_material.set_shader_parameter(&"ripples", PackedVector4Array(_ripples))


## The ripples that are still spreading.
func live_ripples() -> int:
	var live := 0
	for r in _ripples:
		if r.w > 0.0 and _now - r.z < RIPPLE_LIFE:
			live += 1
	return live


## Dust hanging in the air over the water: specks too small to see in the
## dark, lit by his torch (and the lamps) as they drift.
func _add_dust() -> void:
	var dust := AirborneDust.new()
	dust.name = "Dust"
	dust.amount = 900
	dust.preprocess = 14.0
	dust.volume = Vector3(size.x, 3.2, size.y)
	dust.position = Vector3(0.0, 1.8, 0.0)
	add_child(dust)


## Rubbish floating on the water (FLOATING): soggy paper, a plank, plastic
## bottles, foam; dark with the water, drawn only (it bobs; nothing to walk into).
func _add_floating() -> void:
	var looks := {
		"paper": [Color(0.42, 0.4, 0.33), 0.95, 0.004],
		"plank": [Color(0.2, 0.15, 0.1), 0.85, 0.035],
		"bottle": [Color(0.32, 0.36, 0.34, 0.85), 0.2, 0.0],
		"foam": [Color(0.5, 0.48, 0.42), 0.9, 0.05],
	}
	for entry: Array in FLOATING:
		var at: Vector2 = entry[0]
		var kind: String = entry[1]
		var dims: Vector2 = entry[2]
		var look: Array = looks[kind]
		var mesh := MeshInstance3D.new()
		mesh.name = "Floating_%s_%d" % [kind, _floating.size()]
		var material := StandardMaterial3D.new()
		var colour: Color = look[0]
		material.albedo_color = colour
		material.roughness = float(look[1])
		if colour.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if kind == "bottle":
			var bottle := CapsuleMesh.new()
			bottle.radius = dims.x / 2.0
			bottle.height = dims.y
			bottle.material = material
			mesh.mesh = bottle
		else:
			var slab := BoxMesh.new()
			slab.size = Vector3(dims.x, float(look[2]), dims.y)
			slab.material = material
			mesh.mesh = slab
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_to_group(&"visual_only")
		var pivot := Node3D.new()
		pivot.name = "Float%d" % _floating.size()
		add_child(pivot)
		pivot.position = Vector3(at.x, 0.0, at.y)
		pivot.rotation.y = float(entry[3])
		pivot.add_child(mesh)
		if kind == "bottle":
			mesh.rotation.z = PI / 2.0                # lying on the water
			mesh.position.y = 0.012
		_floating.append(mesh)


## The battery lantern: a squat dark body, a warm globe, its light low and
## failing a little (`lantern`), throwing the mannequins' shadows.
func _add_lantern() -> void:
	var lamp := Node3D.new()
	lamp.name = "Lantern"
	add_child(lamp)
	lamp.global_position = lantern_at
	var guard := preload("res://props/decor/matsubara/BatteryGuard.glb").instantiate() as Node3D
	lamp.add_child(guard)
	guard.position.y = 0.17
	for part: MeshInstance3D in guard.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var globe := MeshInstance3D.new()
	var glass := CylinderMesh.new()
	glass.top_radius = 0.053
	glass.bottom_radius = 0.056
	glass.height = 0.14
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.85, 0.6)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.78, 0.5)
	glow.emission_energy_multiplier = 1.65
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.material = glow
	globe.mesh = glass
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.position.y = 0.17
	globe.add_to_group(&"visual_only")
	lamp.add_child(globe)
	lantern = OmniLight3D.new()
	lantern.name = "Light"
	lantern.light_color = Color(1.0, 0.76, 0.48)
	lantern.light_energy = 1.4
	lantern.omni_range = 15.0
	lantern.omni_attenuation = 1.4
	lantern.shadow_enabled = true
	lantern.position.y = 0.2
	lamp.add_child(lantern)


## Flecks thrown up at his legs as he walks or runs in the water (not creeping).
func _add_splashes() -> void:
	_splashes = GPUParticles3D.new()
	_splashes.name = "Splashes"
	_splashes.amount = 90
	_splashes.lifetime = 0.45
	_splashes.local_coords = false
	_splashes.emitting = false
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.18, 0.01, 0.1)
	motion.direction = Vector3(0.0, 1.0, 0.0)
	motion.spread = 40.0
	motion.initial_velocity_min = 0.6
	motion.initial_velocity_max = 1.4
	motion.gravity = Vector3(0.0, -9.8, 0.0)
	motion.scale_min = 0.6
	motion.scale_max = 1.2
	_splashes.process_material = motion
	var fleck := SphereMesh.new()
	fleck.radius = 0.005
	fleck.height = 0.012
	fleck.radial_segments = 12
	fleck.rings = 6
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.3, 0.29, 0.24, 0.8)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.05
	wet.metallic_specular = 1.0
	fleck.material = wet
	_splashes.draw_pass_1 = fleck
	_splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splashes)


## Where one of his legs is in the water (0 left, 1 right), a little ahead.
func _leg(feet: Vector3, which: int) -> Vector3:
	var side := _player.global_basis.x * (LEG_SIDE if which == 1 else -LEG_SIDE)
	var ahead := -_player.global_basis.z * LEG_AHEAD
	return Vector3(feet.x, global_position.y, feet.z) + side + ahead


## As he moves through the water his legs throw small ripples, one leg then
## the other, stronger the faster he goes.
func _wake(feet: Vector3) -> void:
	if _was_at != Vector3.INF:
		var moved := Vector2(feet.x - _was_at.x, feet.z - _was_at.z).length()
		_wake_moved += moved
		var speed := moved / maxf(get_process_delta_time(), 0.001)
		if _wake_moved >= WAKE_EVERY:
			_wake_moved = 0.0
			_wake_leg = 1 - _wake_leg
			ripple(_leg(feet, _wake_leg), clampf(speed / 1.3, 0.2, 0.7))
			wake_ripples += 1
	_was_at = feet


## The level's Environment (its WorldEnvironment puts it on the world).
func _environment() -> Environment:
	var world := get_world_3d()
	return world.environment if world else null


func _exit_tree() -> void:
	if _night_fog >= 0.0:
		var env := _environment()
		if env:
			env.volumetric_fog_density = _night_fog
		_night_fog = -1.0


func is_dry(x: float, z: float) -> bool:
	for rect in dry:
		if rect.grow(0.3).has_point(Vector2(x, z)):
			return true
	for post in posts:
		if post.distance_to(Vector2(x, z)) < 0.7:
			return true
	return false


func _set_in_room(inside: bool) -> void:
	if inside == in_room:
		return
	in_room = inside
	var env := _environment()
	if env:
		if inside:
			_night_fog = env.volumetric_fog_density
			env.volumetric_fog_density = 0.0
		elif _night_fog >= 0.0:
			env.volumetric_fog_density = _night_fog
			_night_fog = -1.0
	if inside and ambience:
		_ambience.play()
	elif not inside:
		_ambience.stop()


func _set_wading(now_wading: bool) -> void:
	if now_wading == wading:
		return
	wading = now_wading
	_player.set_wading(wade_speed if wading else 1.0, wade_steps if wading else ([] as Array[AudioStream]))


func _on_his_step(sprinting: bool) -> void:
	if wading:
		ripple(_leg(_player.global_position, _wake_leg), 1.0 if sprinting else 0.85)


## Two or three steps somewhere in the fog round him, out of his sight: each
## one lands in open water, at least `phantom_off_view` degrees off where he
## is looking at that moment (the walk stops rather than come into view).
func _phantom_walk() -> void:
	var at := Vector2.INF
	for attempt in 12:
		var off := deg_to_rad(randf_range(phantom_off_view, 180.0)) * (1.0 if randf() < 0.5 else -1.0)
		var dir := _look().rotated(off)
		var p := _his_xz() + dir * randf_range(phantom_distance.x, phantom_distance.y)
		if _open_water(p) and _out_of_sight(p):
			at = p
			break
	if at == Vector2.INF:
		return
	var heading := Vector2.RIGHT.rotated(randf() * TAU)
	for i in randi_range(2, 3):
		var p := at + heading * 0.55 * i
		if not in_room or not _open_water(p) or not _out_of_sight(p):
			break
		_splash(Vector3(p.x, global_position.y, p.y), i)
		await get_tree().create_timer(0.7, false).timeout


func _his_xz() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


## Where he is looking, flat.
func _look() -> Vector2:
	var forward := -_player.camera.global_basis.z
	return Vector2(forward.x, forward.z).normalized()


## Inside the water, 60 cm clear of its walls, not on anything dry or in a column.
func _open_water(p: Vector2) -> bool:
	var local := p - Vector2(global_position.x, global_position.z)
	return absf(local.x) < size.x / 2.0 - 0.6 and absf(local.y) < size.y / 2.0 - 0.6 and not is_dry(p.x, p.y)


func _out_of_sight(p: Vector2) -> bool:
	return rad_to_deg(absf(_look().angle_to(p - _his_xz()))) >= phantom_off_view


func _splash(where: Vector3, i: int) -> void:
	ripple(where, 0.8)
	phantom_count += 1
	phantom_step.emit(where)
	if wade_steps.is_empty():
		return
	var speaker := _steps[i % _steps.size()]
	speaker.global_position = where + Vector3.UP * 0.2
	speaker.stream = wade_steps.pick_random()
	speaker.pitch_scale = randf_range(0.9, 1.05)
	speaker.play()
	var cam := _player.camcorder
	if cam and cam.available:
		cam.hear(speaker.stream, speaker.global_position, speaker.volume_db)


# Look straight up from the mirrored eye with the near plane on the water.
# The asymmetric frustum maps the room footprint onto the whole texture.
# This clips the submerged slab without a custom clip plane on every mesh.
func _update_reflection() -> void:
	var eye := get_viewport().get_camera_3d()
	var active := Settings.quality > Settings.Quality.LOW and in_room and eye != null and eye.global_position.y > global_position.y + .08
	if not active or DisplayServer.get_name() == "headless":
		if _reflection and _reflection.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_material.set_shader_parameter("mirror_active", false)
		return
	if not _reflection:
		_reflection = SubViewport.new()
		_reflection.name = "WaterReflection"
		_reflection.positional_shadow_atlas_size = 0
		add_child(_reflection)
		_mirror = Camera3D.new()
		_mirror.keep_aspect = Camera3D.KEEP_HEIGHT
		_mirror.environment = Environment.new()
		_mirror.environment.background_mode = Environment.BG_COLOR
		_mirror.environment.background_color = Color.BLACK
		_mirror.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		_mirror.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_reflection.add_child(_mirror)
		_material.set_shader_parameter("mirror_map", _reflection.get_texture())
	var width: int = [0, 384, 512, 640][Settings.quality]
	if _reflection.size.x != width:
		_reflection.size = Vector2i(width, width / 2)
	if _reflection.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_reflection.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_material.set_shader_parameter("mirror_active", true)
	var offset := eye.global_position - global_position
	_mirror.global_transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN),
			eye.global_position - Vector3.UP * 2.0 * offset.y)
	_mirror.cull_mask = eye.cull_mask & ~(CameraLayers.bit(CameraLayers.WATER) | CameraLayers.bit(CameraLayers.BODY)
			| CameraLayers.bit(CameraLayers.EYE_ONLY) | CameraLayers.bit(CameraLayers.TAPE) | CameraLayers.bit(20))
	_mirror.set_frustum(maxf(size.y, size.x * .5), -Vector2(offset.x, offset.z), offset.y, offset.y + 4.5)
	_material.set_shader_parameter("mirror_vp", _mirror.get_camera_projection() * Projection(_mirror.global_transform.affine_inverse()))
