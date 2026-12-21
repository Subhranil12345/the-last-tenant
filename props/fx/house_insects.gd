extends Node3D
## Moths at a working lamp, or a group of roaches that scatter once under cover.
## The flight and escape paths are local to the fixture or floor mark.

@export var lamp: PoweredLight
@export var player: Player
@export var escape := Vector3.ZERO

const WINGS := preload("res://assets/shaders/house_insects.gdshader")
const FLUTTER := preload("res://assets/audio/sfx/moth_flutter.wav")
const SCATTER := preload("res://assets/audio/sfx/roach_scatter.wav")

@onready var _sound := AudioStreamPlayer3D.new()
var _bugs: Array[Node3D] = []
var _clock := 0.0
var _next_flutter := 0.0
var scattered := false


func _ready() -> void:
	_sound.stream = FLUTTER if lamp else SCATTER
	_sound.bus = &"SFX"
	_sound.volume_db = -6.0 if lamp else -4.0
	_sound.unit_size = 1.5
	_sound.max_distance = 5.0
	add_child(_sound)
	var membrane := PlaneMesh.new()
	membrane.size = Vector2(0.092, 0.06) if lamp else Vector2(0.066, 0.09)
	membrane.subdivide_width = 1
	var material := ShaderMaterial.new()
	material.shader = WINGS
	material.set_shader_parameter(&"moth", lamp != null)
	membrane.material = material
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color("664632") if lamp else Color("4f2817")
	shell.roughness = 0.8 if lamp else 0.26
	var body := SphereMesh.new()
	body.radial_segments = 12
	body.rings = 6
	body.material = shell
	for i in (4 if lamp else 6):
		var bug := Node3D.new()
		bug.name = "Insect%d" % i
		add_child(bug)
		_bugs.append(bug)
		var wings := _part(bug, membrane)
		wings.name = "Wings" if lamp else "Legs"
		wings.set_instance_shader_parameter(&"phase", float(i) * 1.7)
		var back := _part(bug, body)
		back.scale = Vector3(0.009, 0.004, 0.037) if lamp else Vector3(0.019, 0.006, 0.035)
		if not lamp:
			back.position = Vector3(0, 0.004, 0.012)
			var head := _part(bug, body)
			head.position = Vector3(0, 0.003, -0.006)
			head.scale = Vector3(0.014, 0.005, 0.014)
			bug.position = Vector3(0.24 * sin(2.4 * i), 0.002, 0.16 * cos(2.4 * i))
			bug.rotation.y = i * 1.9
		bug.scale *= 0.8 + 0.12 * (i % 4)
	if lamp:
		_fly()


func _part(bug: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.add_to_group(&"visual_only")
	bug.add_child(part)
	return part


func _process(delta: float) -> void:
	var near := player.camera.global_position.distance_to(global_position)
	if not lamp:
		if near < 2.65 and absf(player.global_position.y - global_position.y) < 0.5:
			_scatter()
		return
	visible = lamp.is_powered and near < 12.0
	if not visible:
		if _sound.playing:
			_sound.stop()
		return
	_clock += delta
	_fly()
	if near < 3.4 and _clock >= _next_flutter:
		_sound.play()
		_next_flutter = _clock + randf_range(8.0, 14.0)


func _fly() -> void:
	for i in _bugs.size():
		var t := _clock * (2.2 + 0.25 * i) + 1.7 * i
		var bug := _bugs[i]
		bug.position = Vector3(0.46 * cos(t), 0.19 * sin(2.1 * t) - 0.26, 0.34 * sin(t * 1.4))
		bug.rotation = Vector3(0.4 * sin(t), atan2(0.46 * sin(t), -0.476 * cos(t * 1.4)), 0.55 * cos(t))


func _scatter() -> void:
	scattered = true
	set_process(false)
	_sound.play()
	for i in _bugs.size():
		var bug := _bugs[i]
		var to := escape + Vector3(0.25 * sin(i * 2.4), 0.002, 0.12 * cos(i * 2.4))
		var run := create_tween()
		run.tween_interval(0.045 * i)
		run.tween_callback(bug.look_at.bind(to_global(to)))
		run.tween_callback((bug.get_node("Legs") as MeshInstance3D).set_instance_shader_parameter.bind(&"scurry", 1.0))
		run.tween_property(bug, "position", to, 0.78 + 0.08 * (i % 3))
		run.tween_callback(bug.hide)
