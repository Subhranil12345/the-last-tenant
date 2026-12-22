class_name RelayBank
extends StaticBody3D
## Three pilot buttons on the repair bay circuit. The same pattern is
## replayed until the player returns it, even after a wrong press.

signal solved
signal missed

enum Phase { OFF, SHOW, INPUT, MISS, SOLVED }

const CASE := Vector3(0.62, 0.24, 0.06)
const ENAMEL := preload("res://assets/materials/kit/metal_paint_worn.tres")
const STEEL := preload("res://assets/materials/kit/lift_steel_greasy.tres")
const TICK := preload("res://assets/audio/sfx/relay_tick.wav")
const AMBER := Color(1.0, 0.52, 0.13)
const GREEN := Color(0.25, 0.95, 0.63)

var phase := Phase.OFF
var buttons: Array[MeshInstance3D] = []
var _order: Array[int] = [0, 1, 2]
var _next := 0
var _time := 0.0
var _tick := AudioStreamPlayer3D.new()


func _ready() -> void:
	var plate := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.material = ENAMEL
	panel.size = CASE
	plate.mesh = panel
	add_child(plate)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = CASE
	hit.shape = box
	add_child(hit)
	for x: float in [-0.28, 0.28]:
		for y: float in [-0.09, 0.09]:
			_disc(Vector3(x, y, 0.032), 0.008, 0.006, STEEL)
	for i in 3:
		var x := (i - 1) * 0.18
		_disc(Vector3(x, 0, 0.041), 0.069, 0.024, STEEL)
		_disc(Vector3(x, 0, 0.056), 0.057, 0.011, ENAMEL)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.25, 0.19, 0.12)
		glass.roughness = 0.24
		glass.emission_enabled = true
		var cap := _disc(Vector3(x, 0, 0.067), 0.045, 0.017, glass)
		buttons.append(cap)
		var use := Interactable.box_target(cap, "Press", Vector3(0.15, 0.06, 0.17))
		use.interacted.connect(_press.bind(i))
		use.enabled = false
	_tick.stream = TICK
	_tick.bus = &"SFX"
	_tick.unit_size = 2.0
	_tick.max_distance = 5.0
	_tick.volume_db = -3.0
	add_child(_tick)
	_order.shuffle()
	set_physics_process(false)
	GameState.flag_changed.connect(_power)


func _disc(at: Vector3, radius: float, depth: float, finish: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius * 0.93
	disc.bottom_radius = radius
	disc.height = depth
	disc.radial_segments = 32
	part.mesh = disc
	part.material_override = finish
	part.position = at
	part.rotation.x = PI / 2.0
	part.add_to_group(&"visual_only")
	add_child(part)
	return part


func _power(key: StringName, _value: bool) -> void:
	if phase == Phase.SOLVED and key in [StoryFlags.POWER_OUT, StoryFlags.GENERATOR_RUNNING]:
		_light_all(Color.BLACK if GameState.has_flag(StoryFlags.POWER_OUT) and not GameState.has_flag(StoryFlags.GENERATOR_RUNNING) else GREEN)


func _light_all(colour: Color) -> void:
	for button in buttons:
		(button.material_override as StandardMaterial3D).emission = colour
		(button.get_node("Use") as Interactable).enabled = phase == Phase.INPUT


## Solved, its lamps green (a saved game: he pressed them in order before).
func stand_solved() -> void:
	phase = Phase.SOLVED
	set_physics_process(false)
	_power(StoryFlags.POWER_OUT, true)


func start() -> void:
	phase = Phase.SHOW
	_next = 0
	_time = 0.5
	_light_all(Color.BLACK)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time -= delta
	if _time > 0.0:
		return
	if phase == Phase.INPUT or phase == Phase.MISS:
		start()
		return
	if _next == _order.size():
		phase = Phase.INPUT
		_next = 0
		_time = 8.0
		_light_all(Color.BLACK)
		return
	_light_all(Color.BLACK)
	var index := _order[_next]
	(buttons[index].material_override as StandardMaterial3D).emission = AMBER * 3.0
	_tick.pitch_scale = 0.85 + 0.15 * index
	_tick.play()
	_next += 1
	_time = 0.78


func _press(_by: Node3D, index: int) -> void:
	if phase != Phase.INPUT:
		return
	_tick.pitch_scale = 0.85 + 0.15 * index
	_tick.play()
	var button := buttons[index]
	var click := create_tween()
	click.tween_property(button, "position:z", 0.06, 0.05)
	click.tween_property(button, "position:z", 0.067, 0.12)
	if index != _order[_next]:
		phase = Phase.MISS
		_light_all(Color(1, 0.04, 0.01))
		_time = 1.0
		missed.emit()
		return
	(button.material_override as StandardMaterial3D).emission = GREEN
	_next += 1
	_time = 8.0
	if _next == _order.size():
		phase = Phase.SOLVED
		_light_all(GREEN)
		set_physics_process(false)
		solved.emit()
