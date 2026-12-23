class_name NumberPlate
extends MeshInstance3D
## An enamel number plate screwed to a wall: a room's over its door, a storey's
## by the lift (owner, 23 Dec 2026: "the text written on the elevator and the
## doors to each room ... need to improved"). Drawn from an atlas of finished
## plates, chips and rust and all (tools/textures/make_signs.py: change its
## words here too). Origin = the middle of its back on the wall; it faces +Z.
##
## `text` may change while the game runs (CorridorPuzzles: the room that reads
## 407 on the wrong floor).

const DOORS_ACROSS := 8
const FLOORS: Array[String] = ["B1", "1F", "2F", "3F", "4F", "5F"]
const DOOR_SIZE := Vector2(0.30, 0.15)
const FLOOR_SIZE := Vector2(0.16, 0.16)
const DEPTH := 0.007
## Its rounded corners, in the atlas's own proportion (20 px of 192 or 256).
const DOOR_CORNER := 0.0156
const FLOOR_CORNER := 0.0125
const DOOR_FACE: Material = preload("res://props/signs/door_numbers.tres")
const FLOOR_FACE: Material = preload("res://props/signs/floor_numbers.tres")

static var _plates: Dictionary[String, ArrayMesh] = {}

@export var text: String = "101":
	set(value):
		text = value
		mesh = plate(value)


func _ready() -> void:
	add_to_group(&"visual_only")
	mesh = plate(text)


## Where on the atlas `words` is painted: (column, row, columns, rows); an
## empty rectangle if it is not.
static func cell(words: String) -> Rect2:
	if FLOORS.has(words):
		return Rect2(float(FLOORS.find(words)) / FLOORS.size(), 0.0, 1.0 / FLOORS.size(), 1.0)
	var storey := words.to_int() / 100
	var flat := words.to_int() % 100
	if words.length() != 3 or storey < 1 or storey > 5 or flat < 1 or flat > DOORS_ACROSS:
		return Rect2()
	return Rect2(float(flat - 1) / DOORS_ACROSS, float(storey - 1) / 5.0, 1.0 / DOORS_ACROSS, 0.2)


static func plate(words: String) -> ArrayMesh:
	if _plates.has(words):
		return _plates[words]
	var at := cell(words)
	if at.size == Vector2.ZERO:
		push_error("NumberPlate: no plate reads '%s'" % words)
		return null
	var storey := FLOORS.has(words)
	var size := FLOOR_SIZE if storey else DOOR_SIZE
	var corner := FLOOR_CORNER if storey else DOOR_CORNER
	var rim: Array[Vector2] = []
	for quarter in 4:
		var middle := Vector2(size.x / 2.0 - corner, size.y / 2.0 - corner)
		if quarter == 1 or quarter == 2:
			middle.x = -middle.x
		if quarter >= 2:
			middle.y = -middle.y
		for step in 6:
			rim.append(middle + Vector2.from_angle((quarter + step / 5.0) * PI / 2.0) * corner)
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corner_of := func(point: Vector2, z: float, normal: Vector3) -> void:
		build.set_normal(normal)
		build.set_uv(at.position + Vector2(point.x / size.x + 0.5, 0.5 - point.y / size.y) * at.size)
		build.add_vertex(Vector3(point.x, point.y, z))
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		for point: Vector2 in [Vector2.ZERO, b, a]:                   # the face
			corner_of.call(point, DEPTH, Vector3.BACK)
		var out := Vector3(a.x + b.x, a.y + b.y, 0.0).normalized()
		var side := b - a
		if side.length() > 0.0001:
			out = Vector3(side.y, -side.x, 0.0).normalized()
		for v: Array in [[a, DEPTH], [b, DEPTH], [b, 0.001], [a, DEPTH], [b, 0.001], [a, 0.001]]:
			corner_of.call(v[0], v[1], out)                             # its edge
	build.generate_tangents()
	var made := build.commit()
	made.surface_set_material(0, FLOOR_FACE if storey else DOOR_FACE)
	_plates[words] = made
	return made
