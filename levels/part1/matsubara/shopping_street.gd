extends "res://levels/part1/matsubara/dressing_kit.gd"
## A shuttered shopping street. Use each existing sign as the datum and
## name of the shop. Its orientation points out from the frontage.
const ICE := Color("b7d9dc")
const AMBER := Color("e2ba7e")


func _ready() -> void:
	_vehicles()
	_paving()
	_frontages()
	_markings()
	for sign: Node in get_parent().get_node("Signs").get_children():
		if sign is Label3D and sign.name.ends_with("_Sign"):
			_shop(sign)
	_drinks(Vector3(3.15, 0, 24.77), PI)
	_drinks(Vector3(-4.22, 0, 58.62), 0.0)
	_drinks(Vector3(8.42, 0, 35.25), PI / 2)
	_heights()
	_entrance()
	for board: MeshInstance3D in get_parent().get_node("Notices").get_children():
		_notice(board)
	for x: float in [-21.0, 11.0]:
		_lane(x)


func _shop(sign: Label3D) -> void:
	begin(sign.name.trim_suffix("_Sign"), sign.position - Vector3.UP * 2.79, sign.rotation.y)
	var pharmacy := sign.text.contains("薬局")
	var cafe := sign.text.contains("喫茶") or sign.text.contains("食") or sign.text.contains("そば")
	var ink := Color("215644") if pharmacy else RED if cafe else INDIGO
	var light := ICE if pharmacy else AMBER
	# Projecting enamel box, double-sided, readable along the street.
	box(Vector3(1.26, 3.5, 0.45), Vector3(0.115, 1.85, 0.49), DARK)
	for h: float in [2.95, 4.05]:
		box(Vector3(1.26, h, 0.10), Vector3(0.07, 0.07, 0.42), IRON)
	var words := "\n".join(sign.text.replace(" ", "").split(""))
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.26 + side * 0.061, 3.5, 0.45), Vector3(0.013, 1.77, 0.44), light * 0.64, Vector3.ZERO, "lit")
		lettering(words, Vector3(1.26 + side * 0.071, 3.5, 0.45), minf(0.26, 1.00 / maxi(1, words.count("\n"))), ink, side * PI / 2)
	# Separate the different businesses by trade and age.
	var traditional := cafe or sign.text.ends_with("酒店") or sign.text.ends_with("米店") or sign.text.contains("豆腐")
	var canopy := pharmacy or sign.text.contains("美容") or sign.text.contains("クリーニング")
	if traditional:
		_tiled_eave()
		_lantern(Vector3(-1.12, 1.8, 0.44))
	elif canopy:
		for i in 17:
			var tint := ink if i % 4 != 0 else LINEN
			var x := (i - 8) * 0.17
			box(Vector3(x, 2.4, 0.32), Vector3(0.17, 0.045, 0.82), tint, Vector3(0.29, 0, 0), "linen")
			box(Vector3(x, 2.21, 0.705), Vector3(0.17, 0.16, 0.021), tint, Vector3.ZERO, "linen")
	else:
		box(Vector3(0, 2.37, 0.287), Vector3(2.93, 0.127, 0.71), IRON, Vector3(0.14, 0, 0))
		box(Vector3(0, 2.31, 0.64), Vector3(2.94, 0.15, 0.042), ink, Vector3.ZERO, "enamel")
	# The old blade above the shop is very small. Give the fascia a
	# full-width enamel sign and a reflecting lip below the print.
	box(Vector3(0, 2.683, 0.045), Vector3(2.86, 0.377, 0.062), ink, Vector3.ZERO, "enamel")
	sign.position += sign.basis.z * 0.086 - Vector3.UP * 0.11
	sign.pixel_size = minf(0.0051, 2.3 / (sign.text.length() * sign.font_size))
	box(Vector3(0, 2.51, 0.08), Vector3(2.85, 0.014, 0.022), LINEN, Vector3.ZERO, "enamel")
	# Each roll-up slat has a narrow shadow line underneath.
	for rib in 26:
		box(Vector3(0, 0.12 + rib * 0.082, -0.288), Vector3(2.56, 0.009, 0.012), IRON)
	for side: float in [-1.0, 1.0]:
		for n in 6:
			box(Vector3(side * (1.04 + n * 0.082), 1.08, 0.095), Vector3(0.046, 2.14, 0.09), WOOD)
	if cafe:
		for i in 5:
			var fabric := QuadMesh.new()
			fabric.size = Vector2(0.365, 0.567)
			fabric.subdivide_width = 36
			var dye := ShaderMaterial.new()
			dye.shader = preload("res://assets/shaders/noren.gdshader")
			dye.set_shader_parameter("linen", preload("res://assets/textures/cloth_linen/cloth_linen_albedo.jpg"))
			dye.set_shader_parameter("dye", ink)
			dye.set_shader_parameter("phase", i * 1.72)
			fabric.material = dye
			var curtain := MeshInstance3D.new()
			curtain.mesh = fabric
			curtain.position = Vector3((i - 2) * 0.38, 1.89, 0.21)
			curtain.add_to_group(&"visual_only")
			_room.add_child(curtain)
	if pharmacy or cafe or sign.position.z < 26 or sign.position.z > 57:
		wash(Vector3(0, 2.49, 0.96), light, 1.13, 3.65)
	finish_batch()


func _tiled_eave() -> void:
	var slate := Color("515c66")
	for course in 4:
		var z := 0.066 + course * 0.183
		var h := 2.474 - course * 0.079
		box(Vector3(0, h, z), Vector3(2.935, 0.05, 0.221), slate, Vector3(0.34, 0, 0), "roof")
		for i in 14:
			box(Vector3((i - 6.5) * 0.21, h + 0.022, z), Vector3(0.069, 0.235, 0.069), slate, Vector3(1.93, 0, 0), "round")
	box(Vector3(0, 2.14, 0.657), Vector3(2.92, 0.096, 0.08), WOOD)


func _lantern(at: Vector3) -> void:
	var paper := SphereMesh.new()
	paper.radius = 0.136
	paper.height = 0.446
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/cloth_linen/cloth_linen_albedo.jpg")
	mat.albedo_color = Color("ca3716")
	mat.emission_enabled = true
	mat.emission = Color("f64b20")
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.material = mat
	var glow := MeshInstance3D.new()
	glow.mesh = paper
	glow.position = at
	glow.add_to_group(&"visual_only")
	_room.add_child(glow)
	for i in range(-8, 9):
		var h := i * 0.022
		var width := 0.275 * sqrt(1.0 - pow(h / 0.223, 2))
		box(at + Vector3.UP * h, Vector3(width, 0.0035, width), RED, Vector3.ZERO, "round")
	for side: float in [-1.0, 1.0]:
		box(at + Vector3.UP * side * 0.206, Vector3(0.15, 0.052, 0.15), DARK, Vector3.ZERO, "round")
	box(at + Vector3.UP * 0.326, Vector3(0.01, 0.19, 0.01), IRON)
	wash(at + Vector3.BACK * 0.26, Color("ff7638"), 0.26, 2.1)


func _drinks(at: Vector3, yaw: float) -> void:
	begin("Drinks", at, yaw)
	var enamel := Color("bc3233") if at.z > 50 else Color("d4dcd5")
	var chrome := Color("afbabb")
	var gasket := Color("21282b")
	# Enamel poster on each exposed flank. Use the same illustration as
	# the spring water sleeves with the varnish scuffed by the weather.
	for side: float in [-1.0, 1.0]:
		var poster := MeshInstance3D.new()
		var panel := QuadMesh.new()
		panel.size = Vector2(0.538, 1.075)
		var art := StandardMaterial3D.new()
		art.albedo_texture = preload("res://assets/textures/signs/matsubara_drinks.svg")
		art.uv1_scale = Vector3(0.163, 1, 1)
		art.uv1_offset = Vector3(0.168, 0, 0)
		art.normal_enabled = true
		art.normal_texture = preload("res://assets/textures/metal_paint_worn/metal_paint_worn_normal.jpg")
		art.normal_scale = 0.28
		art.roughness = 0.42
		panel.material = art
		poster.mesh = panel
		poster.position = Vector3(side * 0.562, 1.096, -0.036)
		poster.rotation.y = side * PI / 2
		poster.add_to_group(&"visual_only")
		_room.add_child(poster)
		for i in 7:
			box(Vector3(side * 0.561, 0.178 + i * 0.031, -0.034), Vector3(0.012, 0.014, 0.443), gasket, Vector3.ZERO, "enamel")
	# Separate front door and rolled case edges. The fluorescent trays sit
	# behind a smoked cover, with a service grille below the pickup flap.
	box(Vector3(0, 0.945, -0.04), Vector3(1.12, 1.79, 0.65), enamel, Vector3.ZERO, "enamel")
	box(Vector3(0, 0.94, 0.29), Vector3(1.09, 1.76, 0.035), gasket, Vector3.ZERO, "enamel")
	box(Vector3(0, 0.94, 0.333), Vector3(1.11, 1.78, 0.072), enamel, Vector3.ZERO, "enamel")
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 0.412, 0.032, 0), Vector3(0.1, 0.064, 0.63), IRON)
	box(Vector3(0, 1.35, 0.372), Vector3(1.045, 0.875, 0.034), gasket, Vector3.ZERO, "enamel")
	box(Vector3(0, 1.35, 0.391), Vector3(0.986, 0.83, 0.012), ICE * 0.62, Vector3.ZERO, "lit")
	_products()
	for row in 3:
		var y := 1.097 + row * 0.274
		box(Vector3(0, y - 0.115, 0.43), Vector3(1.0, 0.073, 0.086), chrome, Vector3.ZERO, "enamel")
		box(Vector3(0, y - 0.089, 0.474), Vector3(1.0, 0.013, 0.004), AMBER if row == 0 else ICE, Vector3.ZERO, "lit")
		box(Vector3(0, y + 0.109, 0.435), Vector3(0.966, 0.013, 0.04), Color("e7f7ff"), Vector3.ZERO, "lit")
		for i in 10:
			var x := (i - 4.5) * 0.096
			box(Vector3(x, y - 0.125, 0.475), Vector3(0.07, 0.036, 0.012), gasket, Vector3.ZERO, "enamel")
			box(Vector3(x, y - 0.125, 0.484), Vector3(0.052, 0.019, 0.008), Color("bd5445") if i == 3 and row == 1 else ICE, Vector3.ZERO, "lit")
	# Payment reader, coin return, locking handle and collection flap.
	box(Vector3(0.306, 0.705, 0.387), Vector3(0.372, 0.33, 0.05), chrome, Vector3.ZERO, "enamel")
	box(Vector3(0.306, 0.705, 0.414), Vector3(0.35, 0.31, 0.012), gasket, Vector3.ZERO, "enamel")
	box(Vector3(0.24, 0.796, 0.421), Vector3(0.164, 0.06, 0.005), Color("300e11"), Vector3.ZERO, "lit")
	lettering("¥ 120", Vector3(0.24, 0.796, 0.426), 0.033, Color("ff7140"))
	box(Vector3(0.406, 0.794, 0.424), Vector3(0.092, 0.085, 0.024), chrome, Vector3.ZERO, "enamel")
	box(Vector3(0.406, 0.794, 0.438), Vector3(0.043, 0.008, 0.005), gasket, Vector3.ZERO, "enamel")
	box(Vector3(0.313, 0.658, 0.422), Vector3(0.263, 0.053, 0.035), chrome, Vector3.ZERO, "enamel")
	box(Vector3(0.313, 0.659, 0.441), Vector3(0.21, 0.018, 0.006), gasket, Vector3.ZERO, "enamel")
	box(Vector3(0.207, 0.593, 0.423), Vector3(0.072, 0.02, 0.019), AMBER, Vector3.ZERO, "lit")
	box(Vector3(-0.062, 0.317, 0.384), Vector3(0.87, 0.232, 0.042), chrome, Vector3.ZERO, "enamel")
	box(Vector3(-0.062, 0.317, 0.407), Vector3(0.84, 0.205, 0.016), gasket, Vector3.ZERO, "enamel")
	box(Vector3(-0.062, 0.333, 0.423), Vector3(0.8, 0.149, 0.013), Color("445259"), Vector3(-0.12, 0, 0), "enamel")
	for i in 5:
		box(Vector3(0, 0.09 + i * 0.018, 0.369), Vector3(0.96, 0.009, 0.009), gasket, Vector3.ZERO, "enamel")
	box(Vector3(-0.21, 0.708, 0.371), Vector3(0.57, 0.308, 0.008), INDIGO, Vector3.ZERO, "enamel")
	for h: float in [0.57, 0.846]:
		box(Vector3(-0.21, h, 0.376), Vector3(0.54, 0.008, 0.003), ICE, Vector3.ZERO, "lit")
	lettering(TextTable.ja("sign.drinks"), Vector3(-0.21, 0.715, 0.38), 0.114, ICE)
	wash(Vector3(0, 1.32, 0.94), ICE, 1.05, 4.5)
	# One cabinet hull covers the batched case, glass and recessed controls.
	var body := StaticBody3D.new()
	body.add_to_group(&"collision_proxy")
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.12, 1.86, 0.76)
	shape.shape = bounds
	shape.position.y = 0.93
	body.add_child(shape)
	_room.add_child(body)
	finish_batch()


func _products() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.height = 1.0
	var wraps := ShaderMaterial.new()
	wraps.shader = preload("res://assets/shaders/can_wrap.gdshader")
	wraps.set_shader_parameter("artwork", preload("res://assets/textures/signs/matsubara_drinks.svg"))
	cylinder.material = wraps
	var cans := MultiMesh.new()
	cans.transform_format = MultiMesh.TRANSFORM_3D
	cans.use_custom_data = true
	cans.mesh = cylinder
	cans.instance_count = 30
	for i in 30:
		var row := floori(i / 10.0)
		var kind := (floori(i / 2.0) + 3 * row) % 6
		var height := 0.124 if kind == 4 else 0.157
		var at := Vector3((i % 10 - 4.5) * 0.096, 1.018 + row * 0.274 + height * 0.5, 0.434)
		cans.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.069, height, 0.069)), at))
		cans.set_instance_custom_data(i, Color(kind, 0, 0))
	var display := MultiMeshInstance3D.new()
	display.name = "DrinksDisplay"
	display.multimesh = cans
	display.add_to_group(&"visual_only")
	_room.add_child(display)
	var glass := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(1.005, 0.819)
	var finish := StandardMaterial3D.new()
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.albedo_color = Color(0.56, 0.74, 0.84, 0.1)
	finish.roughness = 0.12
	finish.normal_enabled = true
	finish.normal_texture = preload("res://assets/textures/metal_paint_worn/metal_paint_worn_normal.jpg")
	finish.normal_scale = 0.12
	pane.material = finish
	glass.mesh = pane
	glass.position = Vector3(0, 1.388, 0.471)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.add_to_group(&"visual_only")
	_room.add_child(glass)


func _paving() -> void:
	# Only change the street kerbs. Other props reuse the painted materials.
	var granite := preload("res://assets/materials/kit/kerb_paint_black.tres").duplicate() as ORMMaterial3D
	granite.albedo_color = Color("b7b6ad")
	for child in get_parent().get_node("Ground").find_children("*", "MeshInstance3D", true, false):
		var piece := child as MeshInstance3D
		if not piece.mesh:
			continue
		for i in piece.mesh.get_surface_count():
			var old := piece.get_active_material(i)
			if old and old.resource_name.begins_with("kerb_paint_"):
				piece.set_surface_override_material(i, granite)


func _markings() -> void:
	begin("RoadPaint", Vector3(0, -0.146, 0))
	var chalk := Color("adaea8")
	for road_z: float in [19.7, 61.2]:
		var edge := 3.15 if road_z < 30 else 1.72
		for side: float in [-1.0, 1.0]:
			for span: Vector2 in [Vector2(-41, -24), Vector2(-18, 8), Vector2(14, 61)]:
				box(Vector3((span.x + span.y) * 0.5, 0, road_z + edge * side), Vector3(span.y - span.x, 0.002, 0.103), chalk, Vector3.ZERO, "cement")
	for x: float in [-17.0, 7.0]:
		for i in 8:
			box(Vector3(x, 0, 16.88 + i * 0.805), Vector3(2.54, 0.002, 0.409), chalk, Vector3.ZERO, "cement")
	finish_batch()


func _frontages() -> void:
	# Each bay has its origin at the left jamb with local +Z outwards.
	for bay: Node3D in get_parent().get_node("Facades").get_children():
		if bay.position.y != 0.0:
			continue
		var plain := bay.scene_file_path.ends_with("_Plain.glb")
		var entry := bay.scene_file_path.ends_with("_Door.glb")
		if not (plain or entry or bay.scene_file_path.ends_with("_Window.glb")):
			continue
		begin("Frontage", bay.position, bay.rotation.y)
		var boards := Color("785440") if bay.name.hash() % 2 else Color("524842")
		var top := 2.09 if plain else 0.737
		if not entry:
			for i in 15:
				box(Vector3(0.1 + i * 0.2, top / 2, 0.024), Vector3(0.195, top, 0.036), boards)
			box(Vector3(1.5, top, 0.043), Vector3(2.993, 0.052, 0.066), DARK)
			box(Vector3(1.5, 0.089, 0.043), Vector3(2.999, 0.178, 0.074), Color("afa99c"), Vector3.ZERO, "cement")
		if plain or entry:
			# Drain stack, wall straps and a ceramic blue address plate.
			box(Vector3(0.155, 2.91, 0.11), Vector3(0.089, 5.815, 0.089), IRON, Vector3.ZERO, "round")
			for h: float in [0.42, 2.18, 3.35, 5.38]:
				box(Vector3(0.155, h, 0.11), Vector3(0.117, 0.053, 0.117), IRON, Vector3.ZERO, "round")
			box(Vector3(2.67, 1.54, 0.06), Vector3(0.34, 0.174, 0.029), Color("244c72"), Vector3.ZERO, "enamel")
			lettering("%d - %d" % [1 + int(absf(bay.position.z) / 20), 1 + int(absf(bay.position.x))], Vector3(2.67, 1.54, 0.08), 0.075, LINEN)
		finish_batch()


func _lane(x: float) -> void:
	begin("Lane", Vector3(x, -0.146, 25.2))
	var paint := Color("adaea8")
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.76 * side, 0, 16.5), Vector3(0.09, 0.002, 32.8), paint, Vector3.ZERO, "cement")
	for end in 2:
		var z := 0.55 if end == 0 else 32.45
		box(Vector3(0, 0, z), Vector3(3.48, 0.002, 0.24), paint, Vector3.ZERO, "cement")
		var stop := lettering("\n".join(TextTable.ja("sign.stop").split("")), Vector3(0, 0.004, z + (2.45 if end == 0 else -2.45)), 0.78, paint)
		stop.rotation = Vector3(-PI / 2, PI * end, 0)
		stop.shaded = true
	finish_batch()


func _heights() -> void:
	begin("Matsubara", Vector3(0, 0, 8.41))
	var rail := Color("79817e")
	for x: float in [0.70, 8.54, 14.81, 20.83, 26.82]:
		box(Vector3(x, 6, 0.105), Vector3(0.106, 12, 0.106), rail, Vector3.ZERO, "round")
		for y in 8:
			box(Vector3(x, 0.65 + y * 1.5, 0.108), Vector3(0.144, 0.06, 0.14), IRON)
	for floor_no in range(1, 4):
		var y := floor_no * 3.0
		# Continuous recessed bays, divided at the fire partitions. Keep
		# the last bay below the oblique line from the gate to 407.
		var east := 20.91 if floor_no == 3 else 27.09
		for span: Vector2 in [Vector2(0.48, 3.63), Vector2(5.18, 8.49), Vector2(8.66, east)]:
			var length := span.y - span.x
			var mid := (span.x + span.y) * 0.5
			box(Vector3(mid, y + 0.048, 0.57), Vector3(length, 0.193, 1.18), Color("beb8a9"), Vector3.ZERO, "cement")
			box(Vector3(mid, y + 0.135, 1.17), Vector3(length, 0.063, 0.061), IRON)
			box(Vector3(mid, y + 1.149, 1.104), Vector3(length, 0.055, 0.058), rail, Vector3.ZERO, "enamel")
			var panels := ceili(length / 0.94)
			for i in panels:
				var x := span.x + length * (i + 0.5) / panels
				box(Vector3(x, y + 0.62, 1.082), Vector3(length / panels - 0.021, 0.759, 0.041),
					Color("708286") if i % 4 else Color("6a7778"), Vector3.ZERO, "enamel")
			for i in range(panels + 1):
				box(Vector3(span.x + length * i / panels, y + 0.65, 1.111), Vector3(0.038, 1.018, 0.038), IRON)
			for edge: float in [span.x, span.y]:
				box(Vector3(edge, y + 0.67, 0.54), Vector3(0.068, 1.031, 1.104), Color("aca698"), Vector3.ZERO, "cement")
		for x: float in [9, 15, 21, 27]:
			if x > east + 0.1:
				continue
			box(Vector3(x, y + 1.47, 0.51), Vector3(0.146, 2.957, 1.1), Color("aca898"), Vector3.ZERO, "cement")
			if x < east - 2:
				box(Vector3(x + 1.62, y + 2.19, 0.831), Vector3(2.66, 0.028, 0.028), rail, Vector3.ZERO, "enamel")
				for offset: float in [0.46, 2.78]:
					box(Vector3(x + offset, y + 2.218, 0.468), Vector3(0.042, 0.047, 0.884), IRON)
	# A projecting stair enclosure above the entry. Slotted precast panels
	# let light out in narrow strips between the landings.
	for x: float in [3.672, 5.12]:
		box(Vector3(x, 9.09, 0.681), Vector3(0.149, 12.39, 1.394), Color("b1a799"), Vector3.ZERO, "brick")
	for storey in range(1, 5):
		var y := storey * 3.0
		box(Vector3(4.4, y + 0.34, 1.31), Vector3(1.316, 0.758, 0.132), Color("b9ae9f"), Vector3.ZERO, "cement")
		for n in 8:
			box(Vector3(3.8 + n * 0.17, y + 1.85, 1.338), Vector3(0.086, 2.32, 0.153), Color("c0b7a8"), Vector3.ZERO, "cement")
		if storey in [1, 3]:
			box(Vector3(4.4, y + 2.09, 0.14), Vector3(1.24, 0.11, 0.078), ICE, Vector3.ZERO, "lit")
			wash(Vector3(4.41, y + 2.0, 0.73), ICE, 0.62, 2.3)
	box(Vector3(4.39, 15.35, 0.56), Vector3(1.916, 0.17, 1.936), IRON)
	box(Vector3(13.5, 15.04, 0.374), Vector3(27.66, 0.147, 0.862), Color("bbb5ac"), Vector3.ZERO, "cement")
	box(Vector3(13.5, 12.13, 0.568), Vector3(27.4, 0.154, 1.246), Color("c3b8a7"), Vector3.ZERO, "cement")
	# A cool tube under the entrance canopy and warm spill at the name plate.
	box(Vector3(4, 2.67, 0.58), Vector3(2.94, 0.13, 1.23), IRON)
	box(Vector3(4, 2.59, 0.83), Vector3(1.17, 0.048, 0.11), ICE, Vector3.ZERO, "lit")
	wash(Vector3(4, 2.35, 0.88), ICE, 1.25, 5.2)
	# Lights under occasional balcony soffits break up the dark elevation.
	for point: Vector3 in [Vector3(2.26, 2.85, 0.52), Vector3(10.6, 5.88, 0.56), Vector3(19.52, 2.86, 0.48)]:
		box(point, Vector3(0.62, 0.044, 0.088), ICE * 0.63, Vector3.ZERO, "lit")
		wash(point - Vector3.UP * 0.27, ICE, 0.54, 3.85)
	finish_batch()


func _entrance() -> void:
	begin("Gatehouse", Vector3(0, 0, 14.2))
	# Capped concrete block wall. Keep the 1 m gate and 407 sightline open.
	for span: Vector2 in [Vector2(-6.2, 3.0), Vector2(4.0, 33.2)]:
		var middle := (span.x + span.y) * 0.5
		box(Vector3(middle, 2.034, -0.095), Vector3(span.y - span.x, 0.071, 0.312), Color("999782"), Vector3.ZERO, "cement")
		for seam in 9:
			box(Vector3(middle, 0.2 + 0.2 * seam, 0.002), Vector3(span.y - span.x, 0.006, 0.005), Color("676659"), Vector3.ZERO, "cement")
	for x: float in [2.83, 4.17, 7.66]:
		box(Vector3(x, 1.038, 0.038), Vector3(0.318, 2.076, 0.14), Color("beb19f"), Vector3.ZERO, "brick")
		box(Vector3(x, 2.115, 0), Vector3(0.386, 0.103, 0.39), Color("9f9788"), Vector3.ZERO, "cement")
	# The intercom on the latch side and a caged entrance lamp.
	box(Vector3(4.17, 1.35, 0.138), Vector3(0.18, 0.345, 0.068), IRON)
	for i in 5:
		box(Vector3(4.17, 1.396 + i * 0.014, 0.174), Vector3(0.104, 0.006, 0.005), DARK)
	box(Vector3(4.17, 1.264, 0.176), Vector3(0.075, 0.04, 0.014), Color("87a7ae"), Vector3.ZERO, "lit")
	box(Vector3(2.83, 1.719, 0.172), Vector3(0.176, 0.309, 0.138), AMBER, Vector3.ZERO, "lit")
	for y: float in [1.56, 1.879]:
		box(Vector3(2.83, y, 0.167), Vector3(0.215, 0.038, 0.178), IRON)
	for i in 4:
		box(Vector3(2.75 + i * 0.053, 1.72, 0.246), Vector3(0.009, 0.29, 0.009), IRON)
	wash(Vector3(2.83, 1.735, 0.42), AMBER, 0.83, 3.2)
	var plate := get_parent().get_node("Signs/MayaNameBoard") as Label3D
	plate.pixel_size = 0.0032
	for y: float in [1.05, 1.75]:
		box(Vector3(6, y, 0.045), Vector3(3.008, 0.028, 0.029), AMBER, Vector3.ZERO, "enamel")
	box(Vector3(6, 1.88, 0.129), Vector3(1.41, 0.056, 0.27), IRON)
	box(Vector3(6, 1.845, 0.228), Vector3(1.35, 0.019, 0.05), AMBER, Vector3.ZERO, "lit")
	wash(Vector3(6, 1.78, 0.391), AMBER, 0.5, 2.4)
	finish_batch()


func _notice(board: MeshInstance3D) -> void:
	begin("NoticeFrame", board.position, board.rotation.y)
	var size := (board.mesh as QuadMesh).size
	var paint := preload("res://assets/materials/kit/duct_galvanised.tres").duplicate() as ORMMaterial3D
	paint.albedo_color = Color("c9d4cb")
	board.material_override = paint
	var label := board.get_node("Text") as Label3D
	label.modulate = Color("133145")
	label.position.z = 0.005
	for side: float in [-1.0, 1.0]:
		box(Vector3(0, side * size.y * 0.47, 0.005), Vector3(size.x, 0.015, 0.01), INDIGO, Vector3.ZERO, "enamel")
		box(Vector3(side * size.x * 0.49, 0, 0.005), Vector3(0.015, size.y, 0.01), INDIGO, Vector3.ZERO, "enamel")
		for top: float in [-1.0, 1.0]:
			box(Vector3(side * (size.x * 0.5 - 0.035), top * (size.y * 0.5 - 0.035), 0.006),
				Vector3(0.014, 0.011, 0.014), IRON, Vector3(PI / 2, 0, 0), "round")
	finish_batch()


func _vehicles() -> void:
	var props := get_parent().get_node("Props")
	for i in 3:
		var bike := props.get_node("ParkedBike%d" % i) as Node3D
		var scooter := props.get_node("ParkedScooter%d" % i) as Node3D
		_finish_vehicle(bike, [Color("873430"), Color("34404d"), Color("30534c")][i])
		_finish_vehicle(scooter, [Color("95acac"), Color("672e29"), Color("dfd4ae")][i])
		_plate(bike, -0.992, 0.56, ["32-18", "56-92", "70-63"][i])
		_plate(scooter, -0.882, 0.49, ["12-07", "58-31", "63-29"][i])
		begin("Cowl%d" % i, scooter.position, scooter.rotation.y)
		for side: float in [-1.0, 1.0]:
			for j in 4:
				box(Vector3(-.53 + j*.048,.563,side*.189),Vector3(.023,.065,.009),DARK,Vector3(0,0,-.41),"enamel")
			box(Vector3(-.413,.65,side*.183),Vector3(.39,.018,.012),LINEN,Vector3(0,0,-.075),"metal")
			box(Vector3(-.421,.676,side*.178),Vector3(.32,.006,.013),LINEN,Vector3(0,0,-.075),"metal")
		finish_batch()
	for i in [1, 2]:
		var parked := props.get_node("ParkedCar%d" % i)
		for part: MeshInstance3D in parked.find_children("*", "MeshInstance3D", true, false):
			var tarp := preload("res://assets/materials/kit/covered_car.tres").duplicate() as BaseMaterial3D
			tarp.albedo_color = Color("94aaa1") if i == 1 else Color("cdbca2")
			part.set_surface_override_material(0, tarp)
	var van := props.get_node("ParkedCar0") as Node3D
	_finish_vehicle(van, Color("dbd9c9"))
	_plate(van, 1.732, .487, "18-52", true)
	_plate(van, -1.732, .487, "18-52", true)
	for side: float in [-1,1]:
		_mark_vehicle(van, "松 原 電 器", Vector3(-.204,.872,side*.735),0.088, 0.0 if side > 0 else PI)
		_mark_vehicle(van, "修理・配達", Vector3(-.204,.788,side*.735),0.037, 0.0 if side > 0 else PI)


func _finish_vehicle(vehicle: Node3D, paint: Color) -> void:
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://assets/shaders/vehicle_finish.gdshader")
	coat.set_shader_parameter("paint", paint)
	coat.set_shader_parameter("surface_orm", preload("res://assets/textures/metal_paint_worn/metal_paint_worn_orm.jpg"))
	coat.set_shader_parameter("wear", preload("res://assets/textures/metal_paint_worn/metal_paint_worn_albedo.jpg"))
	coat.set_shader_parameter("grain", preload("res://assets/textures/metal_paint_worn/metal_paint_worn_normal.jpg"))
	for mesh: MeshInstance3D in vehicle.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i)
			if mat and mat.resource_name in ["glass_vehicle", "lamp_off_glass", "tyre_rubber"]:
				var trim := ShaderMaterial.new()
				trim.shader = preload("res://assets/shaders/vehicle_trim.gdshader")
				trim.set_shader_parameter("detail", preload("res://assets/textures/metal_paint_worn/metal_paint_worn_normal.jpg"))
				trim.set_shader_parameter("lens", mat.resource_name == "lamp_off_glass")
				trim.set_shader_parameter("rubber", mat.resource_name == "tyre_rubber")
				mesh.set_surface_override_material(i, trim)
			if mat and mat.resource_name in ["vehicle_paint_white", "vehicle_paint_red", "vehicle_paint_blue"]:
				mesh.set_surface_override_material(i, coat)


func _plate(vehicle: Node3D, x: float, y: float, digits: String, van := false) -> void:
	var turn := signf(x) * PI / 2
	var h := .077 if van else .046
	_mark_vehicle(vehicle, digits, Vector3(x, y - h*.39, 0), h, turn)
	_mark_vehicle(vehicle, "練馬 480" if van else "松原市", Vector3(x,y+h*.58,0), h*.49, turn)


func _mark_vehicle(vehicle: Node3D, words: String, at: Vector3, height: float, turn: float) -> void:
	var ink := Label3D.new()
	ink.font = FONT
	ink.font_size = 64
	ink.pixel_size = height / 64
	ink.outline_size = 0
	ink.shaded = true
	ink.double_sided = false
	ink.modulate = Color("172d36")
	ink.text = words
	ink.position = at
	ink.rotation.y = turn
	ink.visibility_range_end = 12.0
	vehicle.add_child(ink)
