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
##             he takes rings the water.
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
## How far below the surface he still counts as in the room (the steps down,
## the landing): metres.
@export var room_reach: float = 1.6

var in_room: bool = false
var wading: bool = false
## Steps heard so far (for the story and the tests).
var phantom_count: int = 0

var _player: Player
var _now: float = 0.0
var _ripples: Array[Vector4] = []
var _next_ripple: int = 0
var _phantom_wait: float = 0.0
var _night_fog: float = -1.0       # the Environment's density while he is in here (-1: not taken)
var _material: ShaderMaterial

@onready var _water: MeshInstance3D = $Water
@onready var _ambience: AudioStreamPlayer3D = $Ambience
@onready var _steps: Array[AudioStreamPlayer3D] = [$Step0, $Step1]


func _ready() -> void:
	# The plane carries the water shader (a surface override set in the scene
	# would be dropped: the node has no mesh yet when it loads).
	var plane := (_water.mesh as PlaneMesh).duplicate() as PlaneMesh
	plane.size = size + Vector2(0.2, 0.2)     # its edges 10 cm into the walls: no seam
	_water.mesh = plane
	# Low over the water everywhere, and a deeper bank over the far end.
	var low := $FogLow as FogVolume
	low.size = Vector3(size.x, 1.8, size.y)
	low.position = Vector3(0.0, 0.55, 0.0)
	var far := $FogFar as FogVolume
	far.size = Vector3(size.x * 0.45, 3.4, size.y)
	far.position = Vector3(size.x * 0.275, 1.6, 0.0)
	_material = plane.material as ShaderMaterial
	for i in 12:
		_ripples.append(Vector4.ZERO)
	_ambience.stream = ambience
	_phantom_wait = randf_range(phantom_every.x, phantom_every.y) * 0.5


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
	_set_wading(inside and local.y < 0.0 and local.y > -depth - 0.5)
	if in_room:
		_phantom_wait -= delta
		if _phantom_wait <= 0.0:
			_phantom_wait = randf_range(phantom_every.x, phantom_every.y)
			_phantom_walk()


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
		if r.w > 0.0 and _now - r.z < 2.8:
			live += 1
	return live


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


func _on_his_step(_sprinting: bool) -> void:
	if wading:
		ripple(_player.global_position, 1.0)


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
