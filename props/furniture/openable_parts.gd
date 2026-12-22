class_name OpenableParts
extends Node3D
## Furniture whose drawers and doors open (owner, 18 Dec 2026: "the drawers
## in the cupboard and all that should be openable"). Put on a kit piece's
## instance (gen_building.py writes it on every piece in its OPENABLE table).
##
## The kit builds each part that opens as a mesh of its own beside the piece,
## <Piece>_<Part>, with its own collider <Piece>_<Part>_Collision
## (tools/blender/build_interior_kit.py MOVING_PARTS; the props kit's lobby
## pieces). Here every part gets a pivot, a body that moves with it and a
## handle on its front. The part's name says how it moves:
##   Drawer*, Slide*   pull straight out of the front (local +Z), `pull` of
##                     their depth;
##   DoorL*, DoorR*    swing out on a hinge at their left / right edge, seen
##                     from the front, by `swing_degrees`.
## A part opens only as far as what it sweeps is clear (no wall, no other
## piece, not him): a cupboard turned to the wall stays shut. What is put
## inside it (a child of the piece with metadata `part`, the part's name
## after the piece's, e.g. "Drawer") rides with it.

signal part_moved(part: StringName, open: bool)

const PART_PATTERN := "_(Drawer|Slide|DoorL|DoorR)[A-Z]?\\d*$"
const LAYER_WORLD := 1 << 0
const LAYER_PLAYER := 1 << 1
## How much smaller the clearance test's box is than the part on every side,
## so the floor under it and the carcass round it never count.
const CLEARANCE_SHRINK := 0.006
## A door's hinge, this far in front of its back face.
const HINGE_INSET := 0.012
## The handle: a drawer's front this deep while it is shut (all of it while
## it is out), a door's whole leaf; this much bigger than the part, so the
## player's ray finds it before the part's own collider.
const HANDLE_DEPTH := 0.06
const HANDLE_MARGIN := 0.01
## Opened less than this (of the way), it is as good as stuck.
const MIN_OPEN := 0.25

## Steel (a desk, the lobby's cabinets): its parts sound like it.
@export var metal: bool = false
## How far a drawer comes out, as a share of its depth.
@export_range(0.2, 0.9) var pull: float = 0.62
@export var swing_degrees: float = 92.0
@export var open_seconds: float = 0.45

## Part name (the mesh's) -> Part.
var parts: Dictionary = {}

var _audio: AudioStreamPlayer3D
var _own: Array[RID] = []


class Part:
	var name: StringName
	var drawer: bool            ## Drawer or Slide; else a door
	var slide: bool             ## a writing slide
	var hinge: float = 1.0      ## a door: 1 hinged on its right (opens turning +Y), -1 on its left
	var pivot: Node3D
	var rest: Vector3           ## the pivot's place, shut
	var box: AABB               ## the part in the pivot's space
	var travel: float           ## a drawer: metres out, fully open
	var body: AnimatableBody3D
	var handle: Interactable
	var pickup: PickupItem
	var amount: float = 0.0     ## 0 shut .. 1 open
	var tween: Tween


func _ready() -> void:
	var pattern := RegEx.create_from_string(PART_PATTERN)
	var found: Dictionary = {}          # mesh -> how it moves; found first: adding a part frees its old collider
	for child in get_children():
		if child is MeshInstance3D:
			var match := pattern.search(String(child.name))
			if match:
				found[child] = match.get_string(1)
	for mesh: MeshInstance3D in found:
		_add_part(mesh, found[mesh])
	for child in get_children():
		if child is PickupItem and child.has_meta(&"drawer_slots"):
			var slots: Dictionary = child.get_meta(&"drawer_slots")
			var suffix: String = slots.keys().pick_random()
			var part := part_named(suffix)
			if part == null or not part.drawer:
				push_error("Invalid drawer %s on %s" % [suffix, get_path()])
				continue
			part.pickup = child
			child.position = slots[suffix]
			child.reparent(part.pivot)
			_enable_pickup(part, false)
		if child.has_meta(&"part"):
			var into := part_named(String(child.get_meta(&"part")))
			if into:
				child.reparent(into.pivot)
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "PartSound"
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	add_child(_audio)
	for node in find_children("*", "CollisionObject3D", true, false):
		if not node is Area3D:
			_own.append((node as CollisionObject3D).get_rid())


## The part whose name ends with `suffix` ("Drawer", "DoorR", "DrawerL2"), or null.
func part_named(suffix: String) -> Part:
	for key: StringName in parts:
		if String(key).ends_with("_" + suffix):
			return parts[key]
	return null


func is_open(suffix: String) -> bool:
	var part := part_named(suffix)
	return part != null and part.amount > 0.01


## Opens the part named by `suffix` as far as it is clear. False if it is
## blocked (it knocks against what is in the way) or there is no such part.
func open_part(suffix: String, seconds: float = -1.0) -> bool:
	var part := part_named(suffix)
	return part != null and _open(part, seconds)


func close_part(suffix: String, seconds: float = -1.0) -> void:
	var part := part_named(suffix)
	if part and part.amount > 0.0:
		_move(part, 0.0, seconds)


## The interact key on a part's handle.
func toggle(part: Part) -> void:
	if part.amount > 0.01:
		_move(part, 0.0)
	else:
		_open(part)


## How far (0..1) the part can open before it would run into something.
func clear_amount(part: Part) -> float:
	if not is_inside_tree():
		return 1.0
	var space := get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = (part.box.size - Vector3.ONE * CLEARANCE_SHRINK * 2.0).max(Vector3.ONE * 0.002)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = LAYER_WORLD | LAYER_PLAYER
	query.exclude = _own
	var steps := 8
	var reach := 0.0
	for i in range(1, steps + 1):
		var amount := float(i) / steps
		query.transform = global_transform * pose(part, amount) * Transform3D(Basis(), part.box.get_center())
		if not space.intersect_shape(query, 1).is_empty():
			break
		reach = amount
	return reach


## The part's pivot, `amount` open, in the piece's space.
func pose(part: Part, amount: float) -> Transform3D:
	if part.drawer:
		return Transform3D(Basis(), part.rest + Vector3(0.0, 0.0, part.travel * amount))
	return Transform3D(Basis(Vector3.UP, part.hinge * deg_to_rad(swing_degrees) * amount), part.rest)


func _open(part: Part, seconds: float = -1.0) -> bool:
	var reach := clear_amount(part)
	if reach < MIN_OPEN:
		_play(_sound(part, false), -10.0)
		return false
	if reach > part.amount + 0.01:
		_move(part, reach, seconds)
	return true


func _add_part(mesh: MeshInstance3D, kind: String) -> void:
	var box := mesh.transform * mesh.get_aabb()        # in the piece's space
	var part := Part.new()
	part.name = mesh.name
	part.drawer = kind == "Drawer" or kind == "Slide"
	part.slide = kind == "Slide"
	part.hinge = -1.0 if kind == "DoorL" else 1.0
	part.pivot = Node3D.new()
	part.pivot.name = String(mesh.name) + "_Pivot"
	if part.drawer:
		part.rest = box.get_center()
		part.travel = box.size.z * pull
	else:
		var edge := box.end.x if part.hinge > 0.0 else box.position.x
		part.rest = Vector3(edge, box.get_center().y, box.position.z + HINGE_INSET)
	part.pivot.position = part.rest
	add_child(part.pivot)
	part.box = Transform3D(Basis(), -part.rest) * box
	mesh.reparent(part.pivot)

	# Its collider moves with it: the kit's static body becomes an animatable one.
	part.body = AnimatableBody3D.new()
	part.body.name = String(mesh.name) + "_Collision"
	part.body.sync_to_physics = false
	part.body.collision_layer = LAYER_WORLD
	part.body.collision_mask = 0
	part.pivot.add_child(part.body)
	var still := get_node_or_null(NodePath(String(mesh.name) + "_Collision")) as StaticBody3D
	if still:
		part.body.global_transform = still.global_transform
		for shape in still.get_children():
			if shape is CollisionShape3D:
				shape.reparent(part.body)
		remove_child(still)
		still.free()
	part.body.set_meta(&"collision_visual", NodePath("../" + String(mesh.name)))

	# Its handle: the front of it.
	part.handle = Interactable.new()
	part.handle.name = String(mesh.name) + "_Handle"
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = part.box.size + Vector3.ONE * HANDLE_MARGIN * 2.0
	reach.shape = reach_box
	part.handle.add_child(reach)
	part.handle.position = part.box.get_center()
	part.pivot.add_child(part.handle)
	part.handle.interacted.connect(func(_who: Node3D) -> void: toggle(part))
	parts[part.name] = part
	_set_prompt(part)


func _move(part: Part, to: float, seconds: float = -1.0) -> void:
	if part.tween and part.tween.is_valid():
		part.tween.kill()
	var opening := to > part.amount
	var time := (open_seconds if seconds < 0.0 else seconds) * absf(to - part.amount)
	if part.drawer or opening:
		_play(_sound(part, opening), 0.0 if opening else -2.0)
	part.handle.enabled = false
	_enable_pickup(part, false)
	part.tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	part.tween.tween_method(_apply.bind(part), part.amount, to, maxf(time, 0.05)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	await part.tween.finished
	if not part.drawer and not opening:
		_play(_sound(part, false), -2.0)
	part.handle.enabled = true
	_enable_pickup(part, opening and part.amount >= 0.5)
	_set_prompt(part)
	part_moved.emit(part.name, opening)


func _enable_pickup(part: Part, enabled: bool) -> void:
	if not is_instance_valid(part.pickup):
		return
	var target := part.pickup.get_node("Interactable") as Interactable
	target.enabled = enabled and part.pickup.visible
	target.collision_layer = Interactable.LAYER_INTERACTABLE if target.enabled else 0
	if target.enabled:
		# The kit's drawer collider is a solid box. Put the reach across its
		# exposed opening, just above the rim, leaving the front free to close.
		var reach := target.get_node("CollisionShape3D") as CollisionShape3D
		var box := BoxShape3D.new()
		var depth := part.travel * part.amount - HANDLE_DEPTH
		box.size = Vector3(part.box.size.x - 0.025, 0.045, depth)
		reach.shape = box
		var centre := Vector3(part.box.get_center().x, part.box.end.y + 0.01, part.box.end.z - HANDLE_DEPTH - depth / 2.0)
		target.global_transform = part.pivot.global_transform * Transform3D(Basis(), centre)


func _apply(amount: float, part: Part) -> void:
	part.amount = amount
	part.pivot.transform = pose(part, amount)


func _set_prompt(part: Part) -> void:
	var open := part.amount > 0.01
	if part.drawer:            # shut, its front is the handle; out, all of it (he looks into it)
		var reach := (part.handle.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var depth := part.box.size.z if open and not is_instance_valid(part.pickup) else minf(HANDLE_DEPTH, part.box.size.z)
		reach.size = Vector3(part.box.size.x, part.box.size.y, depth) + Vector3.ONE * HANDLE_MARGIN * 2.0
		part.handle.position = Vector3(part.box.get_center().x, part.box.get_center().y, part.box.end.z - depth * 0.5)
	if part.slide:
		part.handle.prompt = "Push in" if open else "Pull out"
	elif part.drawer:
		part.handle.prompt = "Close the drawer" if open else "Open the drawer"
	else:
		part.handle.prompt = "Close" if open else "Open"


func _sound(part: Part, opening: bool) -> AudioStream:
	var key: String
	if part.drawer:
		key = "drawer_%s_%s" % ["metal" if metal else "wood", "open" if opening else "shut"]
	else:
		key = "%s_%s" % ["locker" if metal else "cupboard", "open" if opening else "shut"]
	var path := "res://assets/audio/sfx/%s.wav" % key
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func _play(stream: AudioStream, volume_db: float) -> void:
	if stream == null or _audio == null:
		return
	_audio.stream = stream
	_audio.volume_db = volume_db
	_audio.pitch_scale = randf_range(0.94, 1.06)
	_audio.global_position = global_position + global_basis.y * 0.5
	_audio.play()
