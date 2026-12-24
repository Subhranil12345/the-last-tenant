extends "res://levels/part1/matsubara/dressing_kit.gd"
## The apartment numbers on the doors are one floor above the building's
## internal indices. All fittings here are in metres from the west wall.
const BOOK := preload("res://props/decor/notebook.tscn")
const WEAVE := preload("res://assets/shaders/igusa.gdshader")
const DIARIES := {
	203: preload("res://story/items/diary_203.tres"),
	303: preload("res://story/items/diary_303.tres"),
	403: preload("res://story/items/diary_403.tres"),
	407: preload("res://story/items/diary_407.tres"),
}


func _ready() -> void:
	_flat(203, 9.2, 3.0, INDIGO)
	_flat(303, 9.2, 6.0, Color("436760"))
	_flat(403, 9.2, 9.0, RED)
	_flat(405, 15.2, 9.0, Color("675778"))
	_flat(407, 21.0, 9.0, INDIGO)


func _flat(number: int, west: float, floor_y: float, cloth: Color) -> void:
	begin("Room%d" % number, Vector3(west, floor_y, 0))
	var width := 5.6 if number == 405 else 6.0 if number == 407 else 5.8
	var door := 4.5 if number == 407 else 4.3
	var building := get_parent().get_node("Building")
	var flat := building.get_node("Furniture307" if number == 407 else "Flats/Flat%d" % (number - 100))
	# A tiled genkan with an oak sill, a pair of house slippers and a
	# three-panel split curtain above eye level. Leave the door swing clear.
	for row in 3:
		for col in 5:
			box(Vector3(door + 0.31 * (col - 2), 0.0006, 0.36 + row * 0.31),
				Vector3(0.306, 0.001, 0.306), Color("656565") if (row + col) % 2 else Color("605f5c"), Vector3.ZERO, "roof")
	box(Vector3(door, 0.009, 1.17), Vector3(1.58, 0.018, 0.064), WOOD)
	for side: float in [-1.0, 1.0]:
		var x := door - 0.52 + side * 0.071
		var slipper := preload("res://props/decor/matsubara/HouseSlipper.glb").instantiate() as Node3D
		_room.add_child(slipper)
		slipper.position = Vector3(x, 0.0, 1.37 + side * 0.017)
		slipper.rotation.y = side * 0.105
		for part: MeshInstance3D in slipper.find_children("*", "MeshInstance3D", true, false):
			for index in part.mesh.get_surface_count():
				var fabric := part.get_active_material(index) as BaseMaterial3D
				if fabric and fabric.resource_name == "cloth_denim":
					var dyed := fabric.duplicate() as BaseMaterial3D
					dyed.albedo_color = cloth.lightened(0.36)
					part.set_surface_override_material(index, dyed)
	_noren(door, 1.16, cloth)
	# Timber rails, corner posts and lattice over the street windows.
	for h: float in [0.07, 2.17, 2.70]:
		box(Vector3(width / 2, h, 8.162), Vector3(width, 0.073, 0.066), WOOD)
		for x: float in [0.022, width - 0.022]:
			box(Vector3(x, h, 4.19), Vector3(0.044, 0.071, 7.98), WOOD)
	for x: float in [0.046, width * 0.5, width - 0.046]:
		box(Vector3(x, 1.4, 8.135), Vector3(0.085, 2.8, 0.108), DARK)
	for x: float in [1.5 if number == 407 else 1.3, 4.5 if number == 407 else 4.3]:
		_window(x)
	if number in DIARIES:
		_shelf(number, width, cloth)
	if number <= 403:
		_kitchen(0.0, 3.12, cloth)
	elif number == 405:
		_kitchen(0.0, 2.90, cloth)
	if number == 203 or number == 303:
		_mats(Vector3(1.21, 0, 6.23), 1.95, 2)
		_mats(Vector3(4.22, 0, 6.56), 1.45, 4)
	else:
		_mats(Vector3(width * 0.5, 0, 6.22), 1.82, 6)
		if number == 407:
			_mats(Vector3(2.5, 0, 2.63), 1.46, 4)
	for fan: Node3D in flat.find_children("*Fan", "Node3D", true, false):
		if not fan.scene_file_path.ends_with("Fan_Ceiling.glb"):
			continue
		fan.visible = false
		_pendant(_room.to_local(fan.global_position))
	finish_batch()


func _noren(x: float, z: float, cloth: Color) -> void:
	box(Vector3(x, 2.62, z), Vector3(1.62, 0.039, 0.039), WOOD)
	for side: float in [-0.72, 0.72]:
		box(Vector3(x + side, 2.71, z), Vector3(0.025, 0.18, 0.025), IRON)
	for panel in 3:
		var mid := x + (panel - 1) * 0.446
		var panel_mesh := QuadMesh.new()
		panel_mesh.size = Vector2(0.433, 0.62)
		panel_mesh.subdivide_width = 48
		var dye := ShaderMaterial.new()
		dye.shader = preload("res://assets/shaders/noren.gdshader")
		dye.set_shader_parameter("linen", preload("res://assets/textures/cloth_linen/cloth_linen_albedo.jpg"))
		dye.set_shader_parameter("dye", cloth)
		dye.set_shader_parameter("phase", float(panel))
		var drop := MeshInstance3D.new()
		drop.mesh = panel_mesh
		drop.position = Vector3(mid, 2.305, z)
		drop.material_override = dye
		drop.add_to_group(&"visual_only")
		_room.add_child(drop)


func _window(x: float) -> void:
	for n in 9:
		var at := Vector3(x + 0.15 * (n - 4), 1.5, 8.118)
		box(at, Vector3(0.036 if n % 4 == 0 else 0.012, 1.26, 0.024), WOOD)
	for n in 7:
		box(Vector3(x, 0.9 + n * 0.2, 8.117), Vector3(1.24, 0.038 if n % 6 == 0 else 0.015, 0.026), WOOD)
	box(Vector3(x, 0.86, 8.12), Vector3(1.38, 0.062, 0.15), WOOD)


func _shelf(number: int, width: float, cloth: Color) -> void:
	var centre := Vector3(width - 0.17, 1.018, 0.91 if number == 203 else 1.16)
	box(centre, Vector3(0.34, 0.043, 0.78), WOOD)
	for side: float in [-0.28, 0.28]:
		box(centre + Vector3(0.12, -0.105, side), Vector3(0.065, 0.19, 0.034), DARK)
	var book := BOOK.instantiate() as ExamineItem
	book.item = DIARIES[number]
	book.name = "Notebook"
	book.position = centre + Vector3(-0.032, 0.022, -0.02)
	book.rotation.y = -1.42
	_room.add_child(book)
	# A striped ceramic yunomi beside the book, dark tea still in it.
	var cup := centre + Vector3(0, 0.067, 0.244)
	box(cup, Vector3(0.083, 0.09, 0.083), LINEN, Vector3.ZERO, "round")
	for i in 3:
		box(cup + Vector3.UP * (0.011 * i), Vector3(0.085, 0.005, 0.085), cloth, Vector3.ZERO, "round")
	box(cup + Vector3.UP * 0.046, Vector3(0.073, 0.002, 0.073), DARK, Vector3.ZERO, "round")


func _kitchen(x: float, end: float, cloth: Color) -> void:
	# Flush sliding cupboard doors below the existing worktop.
	for i in 4:
		var z := 0.2 + (i + 0.5) * (end - 0.2) / 4
		box(Vector3(x + 0.68, 0.405, z), Vector3(0.028, 0.77, (end - 0.2) / 4 - 0.009), LINEN)
		box(Vector3(x + 0.705, 0.709, z), Vector3(0.023, 0.026, 0.22), IRON)
		box(Vector3(x + 0.696, 0.13, z), Vector3(0.006, 0.046, (end - 0.2) / 4 - 0.012), cloth)


func _pendant(at: Vector3) -> void:
	box(at - Vector3.UP * 0.135, Vector3(0.019, 0.27, 0.019), DARK)
	box(at - Vector3.UP * 0.344, Vector3(0.56, 0.183, 0.56), LINEN, Vector3.ZERO, "round")
	for h: float in [0.25, 0.294, 0.344, 0.394, 0.438]:
		box(at - Vector3.UP * h, Vector3(0.569, 0.011, 0.569), WOOD, Vector3.ZERO, "round")
	box(at - Vector3.UP * 0.534, Vector3(0.006, 0.20, 0.006), DARK)


func _mats(at: Vector3, length: float, count: int) -> void:
	var patch := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(length * count / 2.0, length * 2.0)
	patch.mesh = floor_mesh
	var rush := ShaderMaterial.new()
	rush.shader = WEAVE
	rush.set_shader_parameter("columns", float(count))
	patch.material_override = rush
	# The floor finish occupies the 1 mm layer between the slab and
	# puddles/insect feet (2 mm). Wet footprints start at 3 mm.
	patch.position = at + Vector3.UP * 0.001
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.add_to_group(&"visual_only")
	_room.add_child(patch)
