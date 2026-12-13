class_name AutoLockDoor
extends Node3D
## The lobby entrance's auto-lock doors (オートロック): a greybox stand-in
## until the model of milestone M5 (the Japanese conversion, approved
## 13 Dec 2026). Two glass panels in the doorway that part when he comes near
## while the building has power. Once the power is out they stay shut and
## locked (S9: he has to go down to the generator) until the generator runs
## (S11: out through them).
##
## Built when the game runs: each panel is a box mesh with an
## AnimatableBody3D of the same box (collision matches what he sees). The
## node stands at the doorway's middle, on its floor; local X runs across
## the doorway, local Z through the wall.

## The doorway the panels fill (metres).
@export var width: float = 2.0
@export var height: float = 2.4
@export var thickness: float = 0.04
## Kept clear of the jambs, the lintel, the floor and each other, so no face
## shares another's plane (ZFightAudit).
@export var gap: float = 0.006
## Shut and locked from this flag on...
@export var lock_flag: StringName = StoryFlags.POWER_OUT
## ...until this one.
@export var unlock_flag: StringName = StoryFlags.GENERATOR_RUNNING
## They part for him closer than this to the doorway's middle.
@export var sense_distance: float = 2.0
@export var open_seconds: float = 0.7
@export var locked_prompt: String = "Locked (no power)"
@export var slide_sound: AudioStream
@export var locked_sound: AudioStream

signal locked_attempted

var is_locked: bool = false
## 0 shut, 1 fully apart.
var openness: float = 0.0
var _panels: Array[Node3D] = []
var _player: Node3D
var _interactable: Interactable
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.62, 0.64, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic_specular = 0.7
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.32, 0.33, 0.34)
	frame.metallic = 0.6
	frame.roughness = 0.45
	var panel_size := _panel_size()
	for side: float in [-1.0, 1.0]:
		var panel := AnimatableBody3D.new()
		panel.name = "PanelLeft" if side < 0.0 else "PanelRight"
		panel.sync_to_physics = false
		add_child(panel)
		panel.position = _shut_at(side)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = panel_size
		mesh.mesh = box
		mesh.material_override = glass
		panel.add_child(mesh)
		# The aluminium stile at the panel's meeting edge (visual only, inside
		# the panel's own collider).
		var stile := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.04, panel_size.y - 0.004, panel_size.z - 0.004)
		stile.mesh = bar
		stile.material_override = frame
		stile.position = Vector3(-side * (panel_size.x * 0.5 - 0.022), 0.0, 0.0)
		stile.add_to_group(&"visual_only")
		panel.add_child(stile)
		var shape := CollisionShape3D.new()
		var collider := BoxShape3D.new()
		collider.size = panel_size
		shape.shape = collider
		panel.add_child(shape)
		_panels.append(panel)
	_interactable = Interactable.new()
	_interactable.name = "Interactable"
	_interactable.prompt = locked_prompt
	_interactable.enabled = false
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = Vector3(width, height, thickness + 0.1)
	reach.shape = reach_box
	_interactable.add_child(reach)
	_interactable.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_interactable)
	_interactable.interacted.connect(func(_who: Node3D) -> void: _rattle())
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_audio)
	GameState.flag_changed.connect(func(_f: StringName, _v: bool) -> void: _update_lock())
	_update_lock()
	_player = get_tree().get_first_node_in_group(&"player") as Node3D


func _panel_size() -> Vector3:
	return Vector3(width * 0.5 - 1.5 * gap, height - 2.0 * gap, thickness)


## Where a panel stands shut (side -1 left, +1 right, in local X).
func _shut_at(side: float) -> Vector3:
	return Vector3(side * (width * 0.25 + 0.25 * gap), height * 0.5, 0.0)


func _update_lock() -> void:
	var locked := lock_flag != &"" and GameState.has_flag(lock_flag) \
			and not (unlock_flag != &"" and GameState.has_flag(unlock_flag))
	if locked == is_locked:
		return
	is_locked = locked
	if _interactable:
		_interactable.enabled = locked


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var near := false
	if _player:
		var local := to_local(_player.global_position)
		near = Vector2(local.x, local.z).length() < sense_distance
	var want := 1.0 if near and not is_locked else 0.0
	if not is_equal_approx(openness, want):
		if is_zero_approx(openness) and slide_sound:
			_play(slide_sound)
		openness = move_toward(openness, want, delta / open_seconds)
		for i in _panels.size():
			var side := -1.0 if i == 0 else 1.0
			# Each panel slides behind its half of the wall.
			_panels[i].position = _shut_at(side) + Vector3(side * openness * (width * 0.5 - 0.02), 0.0, 0.0)


func is_open() -> bool:
	return openness > 0.99


func _rattle() -> void:
	locked_attempted.emit()
	if locked_sound:
		_play(locked_sound)
	Events.tutorial_prompt_shown.emit(locked_prompt, 2.0)


func _play(stream: AudioStream) -> void:
	_audio.stream = stream
	_audio.play()
