extends Node3D
## Moths at a working lamp, flies over refuse or roaches on floors and walls.
## The flight and escape paths are local to the fixture or floor mark.

@export var lamp: PoweredLight
@export var player: Player
## A swarm lifts off when disturbed by movement or the torch.
@export var flies := false
@export var escape := Vector3.ZERO

const WINGS := preload("res://assets/shaders/house_insects.gdshader")
const FLUTTER := preload("res://assets/audio/sfx/moth_flutter.wav")
const SCATTER := preload("res://assets/audio/sfx/roach_scatter.wav")
const BUZZ := preload("res://assets/audio/sfx/flies_close.wav")
const NEST: Array[Vector2] = [
	Vector2(-0.26, -0.13), Vector2(-0.05, -0.11), Vector2(0.17, -0.15),
	Vector2(-0.18, 0.1), Vector2(0.03, 0.14), Vector2(0.25, 0.09),
]

@onready var _sound := AudioStreamPlayer3D.new()
var _bugs: Array[Node3D] = []
var _clock := 0.0
var _next_flutter := 0.0
var scattered := false
var _alarm := 0.0
var _away := 0.0


func _ready() -> void:
	_sound.stream = BUZZ if flies else (FLUTTER if lamp else SCATTER)
	_sound.bus = &"SFX"
	_sound.volume_db = -6.0 if lamp else -4.0
	_sound.unit_size = 1.5
	_sound.max_distance = 5.0
	add_child(_sound)
	var membrane := PlaneMesh.new()
	membrane.size = Vector2(0.092, 0.06) if lamp else Vector2(0.066, 0.09)
	if flies:
		membrane.size = Vector2(0.04, 0.025)
	membrane.subdivide_width = 1
	var material := ShaderMaterial.new()
	material.shader = WINGS
	material.set_shader_parameter(&"moth", lamp != null)
	material.set_shader_parameter(&"fly", flies)
	membrane.material = material
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color("664632") if lamp else Color("4f2817")
	shell.roughness = 0.8 if lamp else 0.26
	if flies:
		shell.albedo_color = Color("142c28")
		shell.metallic = 0.58
	var body := SphereMesh.new()
	body.radial_segments = 12
	body.rings = 6
	body.material = shell
	for i in (13 if flies else (4 if lamp else NEST.size())):
		var bug := Node3D.new()
		bug.name = "Insect%d" % i
		add_child(bug)
		_bugs.append(bug)
		var wings := _part(bug, membrane)
		wings.name = "Wings" if lamp or flies else "Legs"
		wings.set_instance_shader_parameter(&"phase", float(i) * 1.7)
		var back := _part(bug, body)
		back.scale = Vector3(0.009, 0.004, 0.037) if lamp else Vector3(0.019, 0.006, 0.035)
		if flies:
			back.scale = Vector3(0.01, 0.005, 0.019)
		elif not lamp:
			back.position = Vector3(0, 0.004, 0.012)
			var head := _part(bug, body)
			head.position = Vector3(0, 0.003, -0.006)
			head.scale = Vector3(0.014, 0.005, 0.014)
			bug.position = _nest(i)
			bug.rotation.y = i * 1.9
			bug.scale *= 1.4
		bug.scale *= 0.8 + 0.12 * (i % 4)
	if flies:
		_swarm()
	elif lamp:
		_fly()


func _nest(i: int) -> Vector3:
	return Vector3(NEST[i].x, 0.002, NEST[i].y)


func _part(bug: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	# No shadow: the tube's point source would project a moth at the lens across
	# an entire wall, and a roach that crawls, or only waves its feelers, makes
	# every lamp in reach draw its whole shadow map again each frame.
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_to_group(&"visual_only")
	bug.add_child(part)
	return part


func _process(delta: float) -> void:
	var to := global_position - player.camera.global_position
	var near := to.length()
	var lit := player.flashlight.is_on and -player.camera.global_basis.z.dot(to.normalized()) > 0.91
	visible = near < 9.0 and (lamp.is_powered if lamp else absf(player.global_position.y - global_position.y) < 1.75)
	if scattered:
		_away = _away + delta if near > 5.0 else 0.0
		if _away > 6.0:
			for i in _bugs.size():
				_bugs[i].position = _nest(i)
				_bugs[i].show()
				(_bugs[i].get_node("Legs") as MeshInstance3D).set_instance_shader_parameter(&"scurry", 0.0)
			scattered = false
			_away = 0.0
		return
	if not visible:
		if _sound.playing:
			_sound.stop()
		return
	_clock += delta
	if flies:
		var disturbed := (near < 2.0 or (lit and near < 3.2)) and _clear_sight()
		_alarm = move_toward(_alarm, 1.0 if disturbed else 0.0, delta * (2.6 if disturbed else 0.52))
		_swarm()
		if disturbed and _clock >= _next_flutter:
			_sound.play()
			_next_flutter = _clock + randf_range(6.0, 10.0)
		return
	if not lamp:
		if (near < 2.65 or (lit and near < 3.4)) and _clear_sight():
			_scatter()
		return
	_fly()
	if near < 3.4 and _clock >= _next_flutter:
		_sound.play()
		_next_flutter = _clock + randf_range(8.0, 14.0)


func _clear_sight() -> bool:
	var query := PhysicsRayQueryParameters3D.create(player.camera.global_position,
		global_position + global_basis.y * 0.025, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _fly() -> void:
	for i in _bugs.size():
		var t := _clock * (2.2 + 0.25 * i) + 1.7 * i
		var bug := _bugs[i]
		bug.position = Vector3(0.46 * cos(t), 0.19 * sin(2.1 * t) - 0.26, 0.34 * sin(t * 1.4))
		bug.rotation = Vector3(0.4 * sin(t), atan2(0.46 * sin(t), -0.476 * cos(t * 1.4)), 0.55 * cos(t))


func _swarm() -> void:
	for i in _bugs.size():
		var t := _clock * (2.25 + i * 0.17) + i * 2.4
		var dart := sin(t * 0.56) * sin(3.2 * t)
		_bugs[i].position = Vector3(0.26 * sin(t) + 0.08 * dart, 0.14 * cos(t * 1.31) + 0.07 * dart,
			0.14 * cos(t * 0.83)) * (1.0 + _alarm * 0.65) + Vector3.UP * _alarm * (0.45 + 0.033 * i)
		_bugs[i].rotation = Vector3(0.3 * dart, t, 0.6 * sin(t * 1.6))


func _scatter() -> void:
	scattered = true
	_sound.play()
	for i in _bugs.size():
		var bug := _bugs[i]
		var to := escape + Vector3(0.25 * sin(i * 2.4), 0.002, 0.12 * cos(i * 2.4))
		var run := create_tween()
		run.tween_interval(randf_range(0.02, 0.36))
		run.tween_callback(bug.look_at.bind(to_global(to), global_basis.y))
		run.tween_callback((bug.get_node("Legs") as MeshInstance3D).set_instance_shader_parameter.bind(&"scurry", 1.0))
		var bend := bug.position.lerp(to, 0.43) + Vector3(randf_range(-0.13, 0.13), 0, randf_range(-0.08, 0.08))
		run.tween_property(bug, "position", bend, randf_range(0.26, 0.42))
		run.tween_callback(bug.look_at.bind(to_global(to), global_basis.y))
		run.tween_property(bug, "position", to, randf_range(0.35, 0.62))
		run.tween_callback(bug.hide)
