extends "res://levels/part1/matsubara/dressing_kit.gd"
## Narrow lots run back from the shops. The roof fits the actual footprint
## of each building, including its setbacks from the service alleys.
const END_WALL := Color("aba79c")
const TILE := Color("495563")


func _ready() -> void:
	for block in get_parent().get_node("Geometry/StreetSolid/Blocks").get_children():
		var mass := block.get_node_or_null("Mass") as CSGBox3D
		if not mass:
			continue
		var top := mass.position + Vector3.UP * mass.size.y * 0.5
		# Windowless block returns show above the wall from inside the
		# compound. Stack access galleries on the facing elevations.
		if block.name in [&"EastNeighbour", &"NorthNeighbour", &"NorthEast0", &"NorthWest1"]:
			var flank := block.name in [&"NorthEast0", &"NorthWest1"]
			var outward := -1.0 if block.name == &"NorthEast0" else 1.0
			var origin := Vector3(top.x, 0.0, top.z)
			origin += Vector3.RIGHT * outward * mass.size.x / 2 if flank else Vector3.BACK * mass.size.z / 2
			begin("Galleries_" + block.name, origin, outward * PI / 2 if flank else 0.0)
			var span := (mass.size.z if flank else mass.size.x) - 0.5
			for floor_no in range(1, floori(top.y / 3.0)):
				var y := 3.0 * floor_no
				box(Vector3(0, y, 0.39), Vector3(span, 0.155, 0.82), END_WALL, Vector3.ZERO, "cement")
				box(Vector3(0, y + 0.56, 0.78), Vector3(span, 0.84, 0.062), IRON)
				box(Vector3(0, y + 1.091, 0.78), Vector3(span, 0.036, 0.048), IRON)
				for unit in floori(span / 2.8):
					var x := -span * 0.5 + 1.47 + unit * 2.8
					box(Vector3(x, y + 1.05, 0.06), Vector3(0.96, 2.095, 0.135), INDIGO, Vector3.ZERO, "enamel")
					box(Vector3(x + 0.96, y + 1.61, 0.07), Vector3(0.71, 0.66, 0.16), DARK)
					if (floor_no + unit) % 3 == 0:
						box(Vector3(x, y + 2.31, 0.12), Vector3(0.46, 0.063, 0.078), LINEN * 0.49, Vector3.ZERO, "lit")
					box(Vector3(x - 1.0, y + 1.5, 0.748), Vector3(0.095, 3.0, 0.096), IRON)
			finish_batch()
		var turn := mass.size.x > mass.size.z * 1.26
		var w := mass.size.z if turn else mass.size.x
		var d := mass.size.x if turn else mass.size.z
		if top.y < 12:
			begin("Gables_" + block.name, top, PI / 2 if turn else 0.0)
			var lots := maxi(1, roundi(w / 6.3))
			for i in lots:
				var pitch := 0.41 + 0.044 * ((i + block.name.hash()) % 4)
				_gable((i + 0.5) * w / lots - w * 0.5, w / lots, d, pitch, lots == 1)
				if block.name == &"InnerSouth":
					_perch(_room, Vector3(0, w * pitch * 0.5 + 0.48, d / 2 + 0.31), 1.23)
		else:
			begin("Setback_" + block.name, top, PI / 2 if turn else 0.0)
			_setback(w, d)
		finish_batch()
	_perch(self, Vector3(-7, 8.47, 14.83), 0.79)
	_perch(self, Vector3(15.5, 8.47, 14.02), -1.23)
	_perch(self, Vector3(1.37, 2.071, 14.1), 1.18)
	_perch(self, Vector3(9.45, 2.071, 14.1), -1.08)


func _gable(x: float, span: float, depth: float, pitch: float, detached: bool) -> void:
	var half := span / 2
	var ridge := half * pitch + 0.14
	var attic := PrismMesh.new()
	attic.size = Vector3(span, ridge, depth)
	attic.material = preload("res://assets/materials/kit/kerb_paint_yellow.tres")
	var end := MeshInstance3D.new()
	end.mesh = attic
	end.position = Vector3(x, ridge / 2, 0)
	end.add_to_group(&"visual_only")
	_room.add_child(end)
	for side: float in [-1.0, 1.0]:
		var z := side * (depth / 2 + 0.035)
		box(Vector3(x, 0.018, z), Vector3(span, 0.17, 0.11), DARK)
		for i in range(-3, 4):
			var h := ridge * (1.0 - absf(i / 4.0))
			box(Vector3(x + half * i / 4, h / 2, z), Vector3(0.1, h, 0.082), WOOD)
		var run := half + (0.28 if detached else -0.01)
		var angle := atan(pitch)
		var length := run / cos(angle)
		var turn := Vector3(0, 0, -side * angle)
		var at := Vector3(x + side * run / 2, ridge - pitch * run / 2, 0)
		box(at, Vector3(length, 0.146, depth + 0.92), TILE, turn, "roof")
		box(at - Vector3.UP * 0.106, Vector3(length, 0.084, depth + 0.8), DARK, turn)
		var courses := ceili(length / 0.31)
		for i in range(1, courses + 1):
			var along := run * i / courses
			box(Vector3(x + side * along, ridge - pitch * along + 0.08, 0),
				Vector3(0.042, 0.052, depth + 0.922), TILE, turn, "roof")
		for edge: float in [-1.0, 1.0]:
			box(at + Vector3.BACK * edge * (depth / 2 + 0.47), Vector3(length, 0.19, 0.07), DARK, turn)
		box(Vector3(x + side * run, ridge - pitch * run - 0.047, 0), Vector3(0.125, 0.133, depth + 0.905), IRON)
	box(Vector3(x, ridge + 0.1, 0), Vector3(0.23, 0.22, depth + 1.07), TILE, Vector3.ZERO, "roof")
	box(Vector3(x, ridge + 0.208, 0), Vector3(0.26, depth + 1.13, 0.26), IRON, Vector3(PI / 2, 0, 0), "round")


func _setback(width: float, depth: float) -> void:
	var w := width * 0.52
	var d := depth * 0.49
	box(Vector3(0, 1.06, 0), Vector3(w, 2.12, d), Color("b2b2aa"), Vector3.ZERO, "cement")
	box(Vector3(0, 2.18, 0), Vector3(w + 0.58, 0.158, d + 0.58), IRON)
	for side: float in [-1.0, 1.0]:
		var z := side * (depth / 2 - 0.34)
		box(Vector3(0, 1, z), Vector3(width - 0.68, 0.047, 0.047), IRON)
		box(Vector3(side * (width / 2 - 0.34), 1, 0), Vector3(0.047, 0.047, depth - 0.68), IRON)
		for i in 10:
			box(Vector3((width - 0.68) * (i / 9.0 - 0.5), 0.5, z), Vector3(0.039, 1, 0.039), IRON)
			box(Vector3(side * (width / 2 - 0.34), 0.5, (depth - 0.68) * (i / 10.0 - 0.45)), Vector3(0.039, 1, 0.039), IRON)
		for i in 4:
			box(Vector3((i - 1.5) * w * 0.182, 1.16, side * (d / 2 + 0.018)), Vector3(w * 0.162, 0.79, 0.044), INDIGO, Vector3.ZERO, "enamel")


func _perch(parent: Node3D, at: Vector3, yaw: float) -> void:
	var bird := preload("res://props/decor/matsubara/Crow.glb").instantiate() as Node3D
	parent.add_child(bird)
	bird.position = at
	bird.rotation.y = yaw
	var head := preload("res://props/decor/matsubara/CrowHead.glb").instantiate() as Node3D
	head.name = "CrowHead"
	bird.add_child(head)
	head.position = Vector3(0, 0.257, 0.102)
	var glance := bird.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	glance.tween_interval(2.1 + fposmod(at.x, 3.6))
	glance.tween_property(head, "rotation", Vector3(0.23, 0.8, -0.18), 0.16)
	glance.tween_interval(0.91)
	glance.tween_property(head, "rotation", Vector3(-0.08, -0.29, 0.0), 0.12)
	glance.tween_interval(1.48)
	glance.tween_property(head, "rotation", Vector3.ZERO, 0.22)
