class_name FlatPuzzles
extends Node3D
## Two rooms that answer what he sees: the backlit screens in 103 and
## the strip of prints in 303. The passage and the cushion stay open once earned.

const PAPER := preload("res://assets/shaders/shadow_paper.gdshader")
const SLIDE := preload("res://assets/audio/sfx/slide_door.wav")
const BANG := preload("res://assets/audio/sfx/slide_bang.wav")
const CLICK := preload("res://assets/audio/sfx/drawer_wood_shut.wav")
const PORTRAITS: Array[String] = ["PortraitLone", "PortraitPair", "PortraitRow"]

var _rows: Array[Node3D] = []
var _frames: Array[FramedPhoto] = []
var _prints: Array[MeshInstance3D] = []
var _next := 0
var _moving := false


func _ready() -> void:
	# Stagger the openings around the sofa, bookshelf and existing screen.
	_row(11.81, 14.99, 2.09, 1)
	_row(12.43, 14.99, 4.91, 0)


func _row(left: float, right: float, z: float, clear: int) -> void:
	var row := Node3D.new()
	row.name = "Screens%d" % _rows.size()
	add_child(row)
	_rows.append(row)
	var width := (right - left) * 0.5
	for side in 2:
		var size := Vector3(width - 0.006, 2.09, 0.036)
		var panel := SlidingPanel.make(size, SlidingPanel.Look.FUSUMA, "Leaf%d" % side, 1 - 2 * side)
		panel.position = Vector3(left + (side + 0.5) * width, 4.05, z - 0.052 * side)
		row.add_child(panel)
		if side == clear:
			panel.set_meta(&"slides", width * (1 - 2 * side))
		var sheet := panel.get_node("InfillBack") as MeshInstance3D
		var glow := ShaderMaterial.new()
		glow.shader = PAPER
		glow.set_shader_parameter(&"paper", (sheet.material_override as StandardMaterial3D).albedo_texture)
		glow.set_shader_parameter(&"occupied", side != clear)
		glow.set_shader_parameter(&"width", width)
		glow.set_shader_parameter(&"light", 1.0)
		sheet.material_override = glow
		var use := Interactable.box_target(panel, "Slide screen", Vector3(width - 0.02, 2.0, 0.08))
		use.interacted.connect(_slide.bind(row, panel, side == clear, width * (1 - 2 * side)))


func _slide(_by: Node3D, row: Node3D, panel: SlidingPanel, clear: bool, travel: float) -> void:
	if _moving or _rows.is_empty() or row != _rows.front():
		return
	if not clear:
		_play(panel, BANG)
		Events.tutorial_prompt_shown.emit("Someone is behind that one.", 2.5)
		return
	_moving = true
	for leaf: SlidingPanel in row.get_children():
		(leaf.get_node("Use") as Interactable).enabled = false
	_play(panel, SLIDE)
	var slide := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slide.tween_property(panel, "position:x", panel.position.x + travel, 1.05).set_trans(Tween.TRANS_SINE)
	for leaf: SlidingPanel in row.get_children():
		var paper := (leaf.get_node("InfillBack") as MeshInstance3D).material_override as ShaderMaterial
		slide.parallel().tween_method(func(amount: float) -> void: paper.set_shader_parameter(&"light", amount), 1.0, 0.0, 1.0)
	await slide.finished
	_rows.pop_front()
	_moving = false
	if _rows.is_empty():
		GameState.set_flag(StoryFlags.SCREENS_OPENED)


## Both rows open, their lamps out (a saved game: he found the way before).
func stand_open() -> void:
	for row in _rows:
		for leaf: SlidingPanel in row.get_children():
			(leaf.get_node("Use") as Interactable).enabled = false
			leaf.position.x += float(leaf.get_meta(&"slides", 0.0))
			((leaf.get_node("InfillBack") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"light", 0.0)
	_rows.clear()


## The three portraits upright (a saved game: he turned them before).
func stand_matched(walls: Node3D) -> void:
	for frame_name in PORTRAITS:
		(walls.get_node(frame_name) as FramedPhoto).rotation.z = 0.0


func show_prints(walls: Node3D) -> void:
	# Seen from the entrance, left to right is decreasing world X.
	for frame_name in PORTRAITS:
		var frame := walls.get_node(frame_name) as FramedPhoto
		var index := _frames.size()
		_frames.append(frame)
		var use := Interactable.box_target(frame, "Turn photograph", Vector3(0.46, 0.5, 0.15))
		use.interacted.connect(_turn.bind(index))
		var print_mesh := MeshInstance3D.new()
		print_mesh.name = "Print%d" % index
		var quad := QuadMesh.new()
		quad.size = Vector2(0.31, 0.38)
		print_mesh.mesh = quad
		print_mesh.position = Vector3(12.56 - 0.365 * index, 10.53, 4.133)
		print_mesh.rotation.y = PI
		var paper := StandardMaterial3D.new()
		paper.albedo_texture = frame.picture
		paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paper.uv1_scale = Vector3(0.7, 0.9, 1.0)
		paper.uv1_offset = Vector3(0.15, 0.05, 0.0)
		print_mesh.material_override = paper
		print_mesh.add_to_group(&"visual_only")
		add_child(print_mesh)
		_prints.append(print_mesh)
	_show_next()


func _show_next() -> void:
	for i in _prints.size():
		var paper := _prints[i].material_override as StandardMaterial3D
		paper.albedo_color = Color(1.0, 0.87, 0.67) if i == _next else Color(0.32, 0.34, 0.37)
		_prints[i].visible = i >= _next


func _turn(_by: Node3D, index: int) -> void:
	if _moving or index < _next:
		return
	var frame := _frames[index]
	_moving = true
	var turn := create_tween().set_trans(Tween.TRANS_SINE)
	if index != _next:
		_play(frame, BANG)
		var tilt := frame.rotation.z
		turn.tween_property(frame, "rotation:z", tilt + 0.15, 0.08)
		turn.tween_property(frame, "rotation:z", tilt, 0.2)
		Events.tutorial_prompt_shown.emit("Match the glowing print on the screen.", 3.0)
	else:
		_play(frame, CLICK)
		(frame.get_node("Use") as Interactable).enabled = false
		turn.tween_property(frame, "rotation:z", 0.0, 0.85)
		_next += 1
		_show_next()
	await turn.finished
	_moving = false
	if _next == _frames.size():
		GameState.set_flag(StoryFlags.PORTRAITS_MATCHED)


func _play(at: Node3D, stream: AudioStream) -> void:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.bus = &"SFX"
	audio.unit_size = 3.0
	audio.volume_db = -5.0
	at.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()
