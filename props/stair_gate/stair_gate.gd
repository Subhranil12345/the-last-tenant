class_name StairGate
extends Node3D
## A folding steel gate, padlocked, across the foot of a flight (owner, 23 Dec
## 2026: "the user can straight away run to the 4th floor and find 407 locked
## which can be confusing so we would rather block the way up past 2nd floor ...
## and it finally gets unlocks when we get the stuff done"). Placed by
## tools/greybox/gen_building.py `STAIR_GATES`, one before each storey the story
## has not reached yet.
##
## Its origin is on the floor at the foot of the west wall, X along the gate,
## +Z out to the landing. It opens by itself when `open_flag` is set, and stays
## open: the padlock and the notice (its children named "Notice*", hung on the
## bars) lie on the floor. A save that has the flag finds it so.
##
## The parts are tools/blender/build_stair_gate.py's, and so are these numbers.

signal tried(count: int)
signal opened

const PARTS := "res://assets/models/stair_gate/Stair_Gate_%s.glb"
const POST := 0.044
const SPAN := 1.356
## The uprights, the first in the west post's channel, the last the leading one.
const BAYS := 10
const TIERS := 4
const FIRST_X := 0.037
const SHUT_PITCH := 0.1355
const OPEN_PITCH := 0.0165
## The lowest rivets, over the floor, and between a crossing bar's two.
const RIVETS_FROM := 0.09
const STRAP := 0.64930
## A crossing bar's middle, from the gate's: against the uprights; and every
## second row that much farther out, since a row's ends lap over the next's.
const STRAP_OUT := 0.0105
const LAP := 0.0012
const LOCK_AT := Vector3(0.0, 1.02, 0.036)
const LOCK_DOWN := Vector3(1.17, 0.0105, 0.2)
const NOTICE_DOWN := Vector3(0.93, 0.002, 0.34)
## As stair_gate_open.wav goes: the lock lands, then the bars run back.
const LOCK_LANDS := 0.6
const LOCK_FALLS := 0.42
const FOLD_SECONDS := 1.5
## Where a wire goes through a notice, from its upper corners (of its width, its height).
const TIE_IN := Vector2(0.07, 0.10)

@export var open_flag: StringName = &""
## Nobody hears it: he finds it open (3F: Maya's peek is quiet).
@export var quiet: bool = false
## Seconds from the flag to the lock coming off.
@export var after: float = 3.0
## What the subtitles say of it, heard from wherever he is.
@export var heard_as: String = "[From the stairs: a lock falls, a gate clatters open]"
@export var rattle_sound: AudioStream = preload("res://assets/audio/sfx/stair_gate_rattle.wav")
@export var open_sound: AudioStream = preload("res://assets/audio/sfx/stair_gate_open.wav")

var is_open: bool = false
var tries: int = 0
var use: Interactable
## The part that folds: the uprights, the bars and the leading upright.
var lattice: StaticBody3D
var padlock: Node3D
## Between two uprights now.
var pitch: float = SHUT_PITCH

var _uprights: Array[Node3D] = []
var _straps: Array[Node3D] = []
var _bars_shape := CollisionShape3D.new()
var _handle_shape := CollisionShape3D.new()
var _voice := AudioStreamPlayer3D.new()
var _tween: Tween


func _ready() -> void:
	_build()
	_voice.bus = &"SFX"
	_voice.position = Vector3(0.7, 1.2, 0.0)
	add_child(_voice)
	use = Interactable.box_target(self, "Open the gate", Vector3(POST + SPAN, 2.1, 0.13))
	use.position = Vector3((POST + SPAN) / 2.0, 1.06, 0.01)
	use.interacted.connect(_on_tried)
	if open_flag.is_empty():
		return
	if GameState.has_flag(open_flag):
		open(true)
	else:
		GameState.flag_changed.connect(_on_flag)


## The lock off, the lattice run back against the west wall. `at_once`: it was already.
func open(at_once: bool = false) -> void:
	if is_open:
		return
	is_open = true
	use.enabled = false
	if _tween and _tween.is_valid():
		_tween.kill()
	if not at_once:
		_play(open_sound, 8.0, 0.0)                          # (14 m off, in 203: far, but plain)
		if Settings.subtitles_enabled:
			Events.subtitle_shown.emit("", heard_as, 3.5)
		_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_tween.tween_interval(LOCK_LANDS - LOCK_FALLS)
		_tween.tween_property(padlock, "position:y", LOCK_DOWN.y, LOCK_FALLS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_callback(_on_the_floor)
		_tween.tween_method(_lay, SHUT_PITCH, OPEN_PITCH, FOLD_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _tween.finished
	_on_the_floor()
	_lay(OPEN_PITCH)
	opened.emit()


func _on_flag(key: StringName, value: bool) -> void:
	if key != open_flag or not value or is_open:
		return
	if quiet:
		open(true)
		return
	await get_tree().create_timer(after, false).timeout
	open()


func _on_tried(_by: Node3D) -> void:
	tries += 1
	use.prompt = "Padlocked"
	_play(rattle_sound, 5.0, -4.0)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for pull: float in [-0.0009, 0.0004, -0.0007, 0.0003, 0.0]:
		_tween.tween_method(_lay, pitch, SHUT_PITCH + pull, 0.09)
	tried.emit(tries)


func _play(stream: AudioStream, unit_size: float, volume: float) -> void:
	_voice.stream = stream
	_voice.unit_size = unit_size
	_voice.volume_db = volume
	_voice.play()


## What hung on the bars lies where it fell, clear of the way up.
func _on_the_floor() -> void:
	padlock.transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -PI / 2.0), LOCK_DOWN)
	for notice: Node in find_children("Notice*", "Node3D", false, false):
		(notice as Node3D).transform = Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -PI / 2.0), NOTICE_DOWN)


func _build() -> void:
	for side: int in 2:
		var post := _part("Post")
		post.name = ["PostWest", "PostEast"][side]
		post.position.x = POST / 2.0 + side * (SPAN + POST)
		post.rotation.y = side * PI
		add_child(post)
	var track := _part("Head")
	track.name = "Track"
	track.position.x = POST
	add_child(track)
	lattice = StaticBody3D.new()
	lattice.name = "Lattice"
	add_child(lattice)
	for shape: CollisionShape3D in [_bars_shape, _handle_shape]:
		shape.shape = BoxShape3D.new()
		lattice.add_child(shape)
	for i in BAYS + 1:
		var upright := _part("Lead" if i == BAYS else "Picket")
		upright.name = "Upright%d" % i
		_uprights.append(upright)
		lattice.add_child(upright)
	for i in BAYS * TIERS * 2:
		var strap := _part("Strap")
		strap.name = "Strap%d" % i
		_straps.append(strap)
		lattice.add_child(strap)
	for mesh: Node in lattice.find_children("*", "MeshInstance3D", true, false):
		mesh.remove_from_group(&"visual_only")            # (an import's mark on a loose part: these he walks into)
	padlock = _part("Padlock")
	padlock.name = "Padlock"
	add_child(padlock)
	for notice: Node in find_children("Notice*", "MeshInstance3D", false, false):
		_tie(notice as MeshInstance3D)
	_lay(SHUT_PITCH)


## A twist of wire through either upper corner of a notice, round the bar behind.
func _tie(notice: MeshInstance3D) -> void:
	var half := (notice.mesh as QuadMesh).size / 2.0
	var wire := CylinderMesh.new()
	wire.top_radius = 0.0012
	wire.bottom_radius = 0.0012
	wire.height = 0.03
	wire.radial_segments = 6
	wire.rings = 0
	wire.material = preload("res://assets/materials/kit/iron_painted_rusty.tres")
	for side: float in [-1.0, 1.0]:
		var tie := MeshInstance3D.new()
		tie.mesh = wire
		tie.rotation = Vector3(0.12, 0.0, side * 0.5)
		tie.position = Vector3(side * half.x * (1.0 - 2.0 * TIE_IN.x), half.y * (1.0 - 2.0 * TIE_IN.y) + 0.011, 0.0008)
		tie.add_to_group(&"visual_only")
		notice.add_child(tie)


func _part(part: String) -> Node3D:
	return (load(PARTS % part) as PackedScene).instantiate() as Node3D


## The same part turned over or about, so that no two neighbours wear alike.
static func _turned(k: int, middle: float, about: bool) -> Transform3D:
	var worn := hash(k * 7919)
	var turn := Transform3D.IDENTITY
	if worn & 1:
		turn = Transform3D(Basis(Vector3.BACK, PI), Vector3(0.0, middle * 2.0, 0.0))
	if about and worn & 2:
		turn *= Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	return turn


## Every upright and bar where it is with the uprights `width` apart: the bars
## turn on their rivets, so the narrower the gate, the higher they reach.
func _lay(width: float) -> void:
	pitch = width
	for i in BAYS + 1:
		var worn := _turned(i, 1.385, true) if i < BAYS else Transform3D.IDENTITY
		_uprights[i].transform = Transform3D(Basis.IDENTITY, Vector3(FIRST_X + i * width, 0.0, 0.0)) * worn
	var tier := sqrt(STRAP * STRAP - width * width)
	var lean := atan2(width, tier)
	var k := 0
	for i in BAYS:
		for t in TIERS:
			var out := STRAP_OUT + (t % 2) * LAP
			var y := RIVETS_FROM + t * tier
			_straps[k].transform = Transform3D(Basis(Vector3.BACK, -lean), Vector3(FIRST_X + i * width, y, out)) \
					* _turned(k, STRAP / 2.0, false)
			_straps[k + 1].transform = Transform3D(Basis(Vector3.BACK, lean) * Basis(Vector3.UP, PI),
					Vector3(FIRST_X + (i + 1) * width, y, -out)) * _turned(k + 1, STRAP / 2.0, false)
			k += 2
	var lead := FIRST_X + BAYS * width
	_box(_bars_shape, Vector3(FIRST_X - 0.0085, 0.015, -0.0155), Vector3(lead + 0.018, 2.755, 0.0155))
	_box(_handle_shape, Vector3(lead - 0.012, 0.985, 0.0155), Vector3(lead + 0.0175, 1.33, 0.0475))
	if not is_open:
		padlock.position = LOCK_AT + Vector3(lead, 0.0, 0.0)


static func _box(node: CollisionShape3D, from: Vector3, to: Vector3) -> void:
	(node.shape as BoxShape3D).size = to - from
	node.position = (from + to) / 2.0
