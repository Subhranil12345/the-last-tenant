class_name Mannequin
extends Node3D
## A shop mannequin on its stand (owner, 21 Dec 2026: "why don't we add some
## mannequins in the generator room and in some of the corridors ... the black
## ghost can come out of one of the mannequin. It should take up the shape of
## that, and then some sort of animation ... walks towards us"). It is the
## Occupant's own body (it read as a mannequin before it was dressed, 13 Dec
## 2026), held in a shop pose (Occupant.glb "Mannequin"), its skin pale aged
## plastic (assets/shaders/mannequin_plastic.gdshader) with the flood's tide
## line on its legs, dressed in the clothes the Occupant wears, dry and dusty
## (the body under them was trimmed away in the build: bare, it had holes).
## Woken (`wake()`), the black comes down it from the head and the water
## soaks its clothes dark, its arms and neck draw out, its head drops over,
## and it is the Occupant:
## the hunt in the flooded room moves it (levels/part1/matsubara/mannequin_hunt.gd).
## `sleep()` makes it plastic again where it stands.
##
## In a corridor (`watching`) it only unsettles: while he is not looking its
## head turns a little further toward him.

signal woke

## The water it stands in (world height of its surface; -1000: none): its
## tide line.
@export var water_level: float = -1000.0
## Its head turned (radians, + to its left) as it stands.
@export var head_turn: float = 0.0
## Corridor mannequins: its head turns toward him while he is not looking.
@export var watching: bool = false
## Once, turn on the stand as the player approaches, rather than only between glances.
@export var pivot: bool = false

const PLASTIC := preload("res://assets/shaders/mannequin_plastic.gdshader")
const CLOTHES: Array[String] = ["Occupant_Cardigan", "Occupant_Shirt", "Occupant_Slacks"]
## How dull and dusty its clothes are, dry (people_cloth tint).
const DUSTY := Color(0.72, 0.7, 0.66)
const WAKE_SECONDS := 2.4
## How far round its head may turn toward him (radians).
const WATCH_MOST := 0.9

var figure: Occupant
var awake: bool = false
## How far the black has come (0..1; tests).
var blackened: float = 0.0
## Times its head turned while he was not looking (tests).
var turns: int = 0
var _plastic: ShaderMaterial
var _own: Dictionary = {}               # MeshInstance3D -> Array[Material]: its surfaces as the Occupant
var _dry: Array[ShaderMaterial] = []    # its clothes, dry (soaked as it wakes)
var _anim: AnimationPlayer
var _home: Transform3D
var _waking: Tween
var _unseen_for: float = 0.0
var _turned_since: bool = true
var _pivoted: bool = false

@onready var _body: StaticBody3D = $Body


func _ready() -> void:
	figure = $Occupant as Occupant
	_home = figure.transform
	_anim = figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_plastic = ShaderMaterial.new()
	_plastic.shader = PLASTIC
	_plastic.set_shader_parameter(&"water_y", water_level)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var surfaces: Array[Material] = []
		for i in mesh.get_surface_override_material_count():
			surfaces.append(mesh.get_surface_override_material(i))
		_own[mesh] = surfaces
	_be_plastic()


func _be_plastic() -> void:
	awake = false
	blackened = 0.0
	figure.transform = _home
	figure.visible = true
	figure.act(Occupant.State.HIDDEN)
	if figure.stretch:
		figure.stretch.amount = 0.0
	if figure.head:
		figure.head.twitching = false
		figure.head.target = Vector3(0.0, head_turn, 0.0)
		figure.head.current = figure.head.target
	_plastic.set_shader_parameter(&"blacken", 0.0)
	_plastic.set_shader_parameter(&"feet_y", global_position.y)
	_plastic.set_shader_parameter(&"head_y", global_position.y + 1.85)
	_dry.clear()
	for mesh: MeshInstance3D in _own:
		var clothes := CLOTHES.has(String(mesh.name))
		var surfaces: Array[Material] = _own[mesh]
		for i in surfaces.size():
			if not clothes:
				mesh.set_surface_override_material(i, _plastic)
				continue
			# Its clothes dry, dusty, no smoke off them.
			var dry := surfaces[i].duplicate() as ShaderMaterial if surfaces[i] is ShaderMaterial else null
			if dry:
				dry.next_pass = null
				dry.set_shader_parameter(&"wet", 0.0)
				dry.set_shader_parameter(&"tint", DUSTY)
				_dry.append(dry)
			mesh.set_surface_override_material(i, dry)
	_anim.play(&"Mannequin")
	_anim.seek(0.0, true)
	_anim.speed_scale = 1.0
	_anim.pause()
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	(_body.get_node("Shape") as CollisionShape3D).disabled = false


## The fourth-floor anomaly leaves the metal stand behind, not an invisible body.
func set_empty_stand(empty: bool) -> void:
	figure.visible = not empty
	(_body.get_node("Shape") as CollisionShape3D).disabled = empty


## It wakes: the black comes down it from the head, its limbs draw out, its
## head drops over, a rattle in it; then it is the Occupant (its own surfaces,
## its smoke), off its stand. `woke` when it is.
func wake() -> void:
	if awake or (_waking and _waking.is_valid()):
		return
	figure.act(Occupant.State.MANIFEST, &"generator")
	figure.rattle()
	if figure.head:
		figure.head.twitching = true
	_waking = create_tween().set_parallel()
	_waking.tween_method(_set_black, 0.0, 1.0, WAKE_SECONDS)
	for dry in _dry:
		_waking.tween_method(func(w: float) -> void: dry.set_shader_parameter(&"wet", w), 0.0, Occupant.SOAKED, WAKE_SECONDS)
	if figure.stretch:
		_waking.tween_property(figure.stretch, "amount", 1.0, WAKE_SECONDS * 0.65).set_delay(WAKE_SECONDS * 0.35)
	await _waking.finished
	for mesh: MeshInstance3D in _own:
		var surfaces: Array[Material] = _own[mesh]
		for i in surfaces.size():
			mesh.set_surface_override_material(i, surfaces[i])
	(_body.get_node("Shape") as CollisionShape3D).disabled = true      # it steps off; the stand stays
	awake = true
	woke.emit()


func _set_black(amount: float) -> void:
	blackened = amount
	_plastic.set_shader_parameter(&"blacken", amount)


## Plastic again, where it stands now: the black goes, it is still.
func sleep() -> void:
	if _waking and _waking.is_valid():
		_waking.kill()
	var at := figure.global_transform
	_be_plastic()
	figure.global_transform = at
	_plastic.set_shader_parameter(&"feet_y", at.origin.y)
	_plastic.set_shader_parameter(&"head_y", at.origin.y + 1.85)


## Back on its stand, plastic (a restart).
func reset() -> void:
	if _waking and _waking.is_valid():
		_waking.kill()
	_be_plastic()


func _process(delta: float) -> void:
	if not watching or awake or figure.head == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := figure.global_position + Vector3.UP * 1.6
	var to := eye - camera.global_position
	if absf(to.y) > 1.25:
		return
	if (-camera.global_basis.z).dot(to.normalized()) > 0.55 and to.length() < 14.0:
		if pivot and not _pivoted and to.length() < 4.2:
			var sight := PhysicsRayQueryParameters3D.create(camera.global_position, eye, 1, [_body.get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
				return
			_pivoted = true
			var yaw := atan2(to.x, to.z)
			var turn := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
			turn.tween_property(figure, "global_rotation:y", figure.global_rotation.y
				+ angle_difference(figure.global_rotation.y, yaw), 0.65)
			figure.rattle()
			figure.head.target.y = 0.0
		_unseen_for = 0.0
		_turned_since = false
		return
	# Each time he looks away a moment, its head has come round toward him a
	# little further.
	_unseen_for += delta
	if _turned_since or _unseen_for < 0.8 or to.length() > 10.0:
		return
	var local := figure.global_basis.inverse() * (camera.global_position - eye)
	var toward := clampf(atan2(-local.x, -local.z), -WATCH_MOST, WATCH_MOST)
	_turned_since = true
	if absf(toward - figure.head.target.y) > 0.05:
		figure.head.target.y = move_toward(figure.head.target.y, toward, 0.35)
		figure.head.current.y = figure.head.target.y
		turns += 1
