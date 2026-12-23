class_name FloorSurface
extends Node3D
## What the floor sounds like under his feet here (player/footsteps.gd): a box
## `size` across, centred on this node, unturned. Placed by
## tools/greybox/gen_building.py. Where boxes overlap the smaller one wins, and
## a box that says what is `outside` it only speaks where no other does.

const GROUP := &"floor_surface"

@export var surface: StringName = Footsteps.TILE
@export var size: Vector3 = Vector3.ONE
## The surface is everything but this box (the street round the building).
@export var outside: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)


func covers(point: Vector3) -> bool:
	return AABB(global_position - size / 2.0, size).has_point(point) != outside


## The surface at `point` (tiles where nothing says otherwise).
static func at(tree: SceneTree, point: Vector3) -> StringName:
	var best: FloorSurface
	for zone: FloorSurface in tree.get_nodes_in_group(GROUP):
		if zone.covers(point) and (best == null or zone._rank() < best._rank()):
			best = zone
	return best.surface if best else Footsteps.TILE


func _rank() -> float:
	return INF if outside else size.x * size.y * size.z
