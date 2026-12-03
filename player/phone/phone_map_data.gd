class_name PhoneMapData
extends Resource
## A street map for the phone's maps view, in world metres seen from above:
## Vector2(x, z), north (-Z) up. Written by the level's generator from its
## own layout (tools/greybox/gen_street.py -> levels/street/colony_map.tres).
##
## The route network is a graph of road centre lines: `nodes` and `edges`
## (pairs of node indices). route_from() walks it to `destination_node`.

## Carriageways and lanes.
@export var roads: Array[Rect2] = []
## Footpaths along the roads (drawn under the roads, lighter than blocks).
@export var pavements: Array[Rect2] = []
## Building blocks.
@export var blocks: Array[Rect2] = []
## Where a road is shut (gates, roadworks): drawn as a red bar across it.
@export var closures: Array[Rect2] = []
## The shared place: its footprint (highlighted) and grounds (its yard).
@export var destination_block: Rect2
@export var destination_grounds: Rect2
@export var destination_name: String = ""
@export var nodes: PackedVector2Array = PackedVector2Array()
@export var edges: PackedInt32Array = PackedInt32Array()
## The node the route ends at (the way in).
@export var destination_node: int = -1


## Shortest walk along the road network from `from` to the destination:
## from, the nearest point on the network, the nodes on the way, the end.
func route_from(from: Vector2) -> PackedVector2Array:
	if nodes.is_empty() or edges.size() < 2 or destination_node < 0:
		return PackedVector2Array()
	# Join the network at the nearest point of the nearest edge.
	var best := INF
	var join := Vector2.ZERO
	var join_edge := 0
	for e in edges.size() / 2:
		var a := nodes[edges[2 * e]]
		var b := nodes[edges[2 * e + 1]]
		var p := Geometry2D.get_closest_point_to_segment(from, a, b)
		var d := from.distance_to(p)
		if d < best:
			best = d
			join = p
			join_edge = e
	# Dijkstra from both ends of that edge (the network is a handful of nodes).
	var dist: Array[float] = []
	var prev: Array[int] = []
	dist.resize(nodes.size())
	prev.resize(nodes.size())
	dist.fill(INF)
	prev.fill(-1)
	var ea := edges[2 * join_edge]
	var eb := edges[2 * join_edge + 1]
	dist[ea] = join.distance_to(nodes[ea])
	dist[eb] = join.distance_to(nodes[eb])
	var done: Array[bool] = []
	done.resize(nodes.size())
	done.fill(false)
	for _i in nodes.size():
		var u := -1
		for n in nodes.size():
			if not done[n] and (u < 0 or dist[n] < dist[u]):
				u = n
		if u < 0 or dist[u] == INF:
			break
		done[u] = true
		for e in edges.size() / 2:
			var a := edges[2 * e]
			var b := edges[2 * e + 1]
			var v := b if a == u else (a if b == u else -1)
			if v >= 0 and dist[u] + nodes[u].distance_to(nodes[v]) < dist[v]:
				dist[v] = dist[u] + nodes[u].distance_to(nodes[v])
				prev[v] = u
	var chain: Array[Vector2] = []
	var at := destination_node
	while at >= 0:
		chain.push_front(nodes[at])
		at = prev[at]
	var path := PackedVector2Array([from])
	for p: Vector2 in [join] + chain:
		if p.distance_to(path[path.size() - 1]) > 0.01:    # no zero-length legs (standing on a node or the line)
			path.append(p)
	return path


## Length of a path in metres.
static func path_length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total
