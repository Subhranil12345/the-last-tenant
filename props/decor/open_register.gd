class_name OpenRegister
extends Node3D
## The tenant register lying open: two leaves of pages rising from the gutter
## and falling to their edges, on its dark cover. What is on them is
## tools/textures/make_signs.py register(). Origin: the middle of its
## underside. 407's floor at the end (levels/part1/matsubara/way_out.gd), and
## the same in his hands (ItemData.inspect_scene). No collider of its own.

const SIZE := Vector3(0.46, 0.022, 0.31)
const COVER := 0.003
const ACROSS := 14
const PAGES := preload("res://assets/textures/signs/register_pages.jpg")


## The paper's tone. Held up to read (open_register_held.tscn) his torch is
## a hand's breadth from it, and paper as pale as it lies would burn out.
@export var shade: float = 1.0


func _ready() -> void:
	var cover := MeshInstance3D.new()
	cover.name = "Cover"
	var board := BoxMesh.new()
	board.size = Vector3(SIZE.x, COVER, SIZE.z)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.09, 0.05, 0.035)
	leather.roughness = 0.7
	board.material = leather
	cover.mesh = board
	cover.position.y = COVER * 0.5
	add_child(cover)
	var leaves := MeshInstance3D.new()
	leaves.name = "Pages"
	leaves.mesh = _pages(shade)
	add_child(leaves)


## How high the pages lie `out` of the way (0 gutter, 1 edge) from the middle.
static func rise(out: float) -> float:
	return COVER + 0.002 + (SIZE.y - COVER - 0.002) * (1.0 - exp(-out * 11.0)) * (1.0 - 0.62 * pow(out, 1.6))


static func _pages(tone: float) -> ArrayMesh:
	var half := Vector2(SIZE.x * 0.5 - 0.006, SIZE.z * 0.5 - 0.006)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ACROSS * 2:
		var a := float(i) / ACROSS - 1.0
		var b := float(i + 1) / ACROSS - 1.0
		var ya := rise(absf(a))
		var yb := rise(absf(b))
		var corners: Array[Vector3] = [Vector3(a * half.x, ya, -half.y), Vector3(b * half.x, yb, -half.y),
			Vector3(b * half.x, yb, half.y), Vector3(a * half.x, ya, half.y)]
		_quad(top, corners, [Vector2((a + 1.0) * 0.5, 0.0), Vector2((b + 1.0) * 0.5, 0.0),
			Vector2((b + 1.0) * 0.5, 1.0), Vector2((a + 1.0) * 0.5, 1.0)])
		for z: float in [-half.y, half.y]:
			var strip: Array[Vector3] = [Vector3(a * half.x, ya, z), Vector3(b * half.x, yb, z),
				Vector3(b * half.x, COVER, z), Vector3(a * half.x, COVER, z)]
			if z < 0.0:
				strip.reverse()
			_quad(sides, strip, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	for x: float in [-half.x, half.x]:
		var edge: Array[Vector3] = [Vector3(x, rise(1.0), -half.y), Vector3(x, rise(1.0), half.y),
			Vector3(x, COVER, half.y), Vector3(x, COVER, -half.y)]
		if x > 0.0:
			edge.reverse()
		_quad(sides, edge, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var written := StandardMaterial3D.new()
	written.albedo_texture = PAGES
	written.albedo_color = Color(tone, tone, tone)
	written.roughness = 0.9
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.62, 0.55, 0.41) * Color(tone, tone, tone)
	paper.roughness = 0.95
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	top.generate_normals()
	top.set_material(written)
	sides.generate_normals()
	sides.set_material(paper)
	var mesh := top.commit()
	sides.commit(mesh)
	return mesh


static func _quad(to: SurfaceTool, at: Array[Vector3], uv: Array[Vector2]) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		to.set_uv(uv[k])
		to.add_vertex(at[k])
