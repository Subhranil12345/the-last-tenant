class_name Vent
extends Node3D
## A cover over the building's air ducts (owner, 23 Dec 2026: "we can introduce
## some vents to the game which helps the player to access some parts of the
## game"). The ducts themselves are part of the building's solid
## (tools/greybox/gen_building.py `DUCTS`).
##
##   GRILLE  over an opening he can crawl through. Its origin is the middle of
##           the opening's bottom edge on the wall's face, +Z out into the
##           room. From the room he pulls it off (it is left leaning by the
##           wall, or `falls` flat); from inside he pushes it out, flat onto
##           the floor. Then "Crawl in" takes him in on hands and knees
##           (Player.crawl); crawling out into the room he gets up by himself.
##   LOUVRE  only to look through: it never moves.
##   HATCH   a grating over a hole in the floor, +Z away from its hinge. Open,
##           whoever steps on the hole drops `drop` metres and is crawling.
##
## `open_flag`: set when it opens; a save that has it finds the cover already off.

enum Kind { GRILLE, LOUVRE, HATCH }

signal opened
## He is inside the duct, on his hands and knees.
signal entered
## He is out in the room, getting up.
signal left

const COVERS := {
	Kind.GRILLE: preload("res://assets/models/vents/Vent_Grille.glb"),
	Kind.LOUVRE: preload("res://assets/models/vents/Vent_Louvre.glb"),
	Kind.HATCH: preload("res://assets/models/vents/Vent_Hatch.glb"),
}
const OPENING := Vector2(0.8, 0.72)
const HATCH_SIZE := 0.8
## Held by Player.lock_input() while a move here has him.
const HELD := &"vent"
## How far in he is put, and how far out he gets up (m from the wall's face).
const IN_BY := 0.75
const OUT_BY := 0.45
const PULL_SECONDS := 0.9

@export var kind: Kind = Kind.GRILLE
## The opening's bottom edge over the room's floor (m).
@export var sill: float = 0.12
## Pulled off, the cover falls flat instead of being left against the wall.
@export var falls: bool = false
## Which side of the opening it is left on (+1: +X).
@export var lean_side: float = 1.0
## Bolted: he cannot shift it. The story may (open()).
@export var bolted: bool = false
@export var open_flag: StringName = &""
## HATCH: how far down the duct's floor is.
@export var drop: float = 2.88
## HATCH: how far its hinge lets it swing over (degrees), onto what is behind it.
@export var swing: float = 139.0
@export var pull_sound: AudioStream = preload("res://assets/audio/sfx/vent_pull.wav")
@export var clang_sound: AudioStream = preload("res://assets/audio/sfx/vent_clang.wav")
@export var land_sound: AudioStream = preload("res://assets/audio/sfx/duct_land.wav")

var is_open: bool = false
var busy: bool = false
var cover: Node3D
var use: Interactable
var _voice: AudioStreamPlayer3D
var _player: Player


func _ready() -> void:
	cover = (COVERS[kind] as PackedScene).instantiate() as Node3D
	cover.name = "Cover"
	add_child(cover)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = &"SFX"
	_voice.unit_size = 6.0
	add_child(_voice)
	set_physics_process(kind != Kind.LOUVRE)
	if kind == Kind.GRILLE:
		use = Interactable.box_target(self, "", Vector3(OPENING.x + 0.1, OPENING.y + 0.1, 0.13))
		use.position = Vector3(0.0, OPENING.y / 2.0, 0.005)
	elif kind == Kind.HATCH and bolted:
		use = Interactable.box_target(self, "Bolted down", Vector3(0.86, 0.06, 0.86))
		use.position = Vector3(0.0, 0.02, 0.43)
	if use:
		use.interacted.connect(_on_used)
	if not open_flag.is_empty() and GameState.has_flag(open_flag):
		open(true)
	_offer()


## Off it comes. `at_once`: it already was. `from_inside`: pushed out by
## whoever is in the duct, so it falls out into the room.
func open(at_once: bool = false, from_inside: bool = false) -> void:
	if is_open or kind == Kind.LOUVRE:
		return
	is_open = true
	var flat := falls or from_inside
	var rest := _rest(flat)
	if not at_once:
		busy = true
		_offer()
		_play(clang_sound if flat or kind == Kind.HATCH else pull_sound)
		var tween := create_tween()
		if kind == Kind.HATCH:
			tween.tween_property(cover, "transform", rest, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		elif flat:
			tween.tween_property(cover, "transform", rest, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		else:
			tween.tween_property(cover, "position", Vector3(0.012, 0.0, 0.03), PULL_SECONDS * 0.45) \
					.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(cover, "position", Vector3(0.0, 0.03, 0.3), PULL_SECONDS * 0.25).set_trans(Tween.TRANS_SINE)
			tween.tween_property(cover, "transform", rest, PULL_SECONDS * 0.5).set_trans(Tween.TRANS_SINE)
		await tween.finished
		busy = false
	cover.transform = rest
	if not open_flag.is_empty():
		GameState.set_flag(open_flag)
	opened.emit()
	_offer()


## Where the cover ends up.
func _rest(flat: bool) -> Transform3D:
	if kind == Kind.HATCH:
		return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-swing)), Vector3(0.0, 0.004, -0.004))
	if flat:                                                    # face down on the floor, before the opening
		return Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, -sill + 0.0248, 0.09))
	return Transform3D(Basis(Vector3.RIGHT, -0.19), Vector3(lean_side * 1.0, -sill + 0.056, 0.172))


## In his way of saying it: what the prompt offers from where he is.
func _offer() -> void:
	if use == null:
		return
	if kind == Kind.HATCH:
		use.enabled = not is_open
		return
	var inside := _player != null and _player.is_crawling and to_local(_player.global_position).z < 0.1
	use.enabled = not busy and not (is_open and inside)
	if bolted and not inside:
		use.prompt = "Screwed shut"
	elif not is_open:
		use.prompt = "Push it out" if inside else "Pull it off"
	else:
		use.prompt = "Crawl in"


func _on_used(_by: Node3D) -> void:
	if busy or kind == Kind.HATCH:
		return
	var inside := _player != null and _player.is_crawling and to_local(_player.global_position).z < 0.1
	if not is_open:
		if inside or not bolted:
			open(false, inside)
	elif not inside:
		enter()


func _physics_process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var at := to_local(_player.global_position)
	if at.length_squared() > 16.0:
		return
	_offer()
	if busy or not is_open or _player.is_input_locked():
		return
	if kind == Kind.GRILLE:
		if _player.is_crawling and at.z > OUT_BY and at.z < 1.6 and absf(at.x) < 0.9 and at.y > -sill - 0.2 and at.y < 0.3:
			_player.crawl(false, 0.7)
			left.emit()
	elif not _player.is_crawling and at.y > -0.6 and at.y < 0.2 and absf(at.x) < HATCH_SIZE * 0.42 \
			and at.z > 0.03 + HATCH_SIZE * 0.08 and at.z < 0.03 + HATCH_SIZE * 0.92:
		fall_in()


## Down on hands and knees and in through the opening.
func enter() -> void:
	if _player == null or _player.is_crawling:
		return
	busy = true
	_player.lock_input(HELD)
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	var out := global_basis.z
	_player.look_toward(to_global(Vector3(0.0, 0.3, -1.5)), 0.5)
	_player.crawl(true, 0.55)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var before := to_global(Vector3(0.0, 0.0, 0.42))
	tween.tween_property(_player, "global_position", Vector3(before.x, _player.global_position.y, before.z), 0.5)
	tween.tween_property(_player, "global_position", global_position + out * 0.1 + Vector3.UP * 0.01, 0.3)
	tween.tween_property(_player, "global_position", global_position - out * IN_BY + Vector3.UP * 0.01, 0.5)
	await tween.finished
	_player.set_physics_process(true)
	_player.unlock_input(HELD)
	busy = false
	_offer()
	entered.emit()


## The floor is not there: down the shaft onto his hands and knees.
func fall_in() -> void:
	busy = true
	_player.lock_input(HELD)
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(false)
	var foot := to_global(Vector3(0.0, -drop + 0.01, 0.03 + HATCH_SIZE / 2.0))
	var tween := create_tween().set_parallel()
	var seconds := sqrt(2.0 * drop / 9.8)
	tween.tween_property(_player, "global_position:x", foot.x, seconds * 0.4)
	tween.tween_property(_player, "global_position:z", foot.z, seconds * 0.4)
	tween.tween_property(_player, "global_position:y", foot.y, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	_play(land_sound)
	_player.add_trauma(0.55)
	_player.crawl(true, 0.22)
	await get_tree().create_timer(0.5, false).timeout
	_player.set_physics_process(true)
	_player.unlock_input(HELD)
	busy = false
	entered.emit()


func _play(sound: AudioStream) -> void:
	_voice.stream = sound
	_voice.pitch_scale = randf_range(0.95, 1.05)
	_voice.play()
