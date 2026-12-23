extends "res://levels/part1/matsubara/dressing_kit.gd"
## A shuttered shopping street. Use each existing sign as the datum and
## name of the shop. Its orientation points out from the frontage.
const ICE := Color("b7d9dc")
const AMBER := Color("e2ba7e")


func _ready() -> void:
	for sign: Node in get_parent().get_node("Signs").get_children():
		if sign is Label3D and sign.name.ends_with("_Sign"):
			_shop(sign)
	_drinks(Vector3(3.15, 0, 24.77), PI)
	_drinks(Vector3(-4.22, 0, 58.62), 0.0)
	_drinks(Vector3(8.42, 0, 35.25), PI / 2)
	_heights()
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
	# Striped weather hood and two timber screens against the closed shutter.
	for i in 17:
		var tint := ink if i % 4 != 0 else LINEN
		var x := (i - 8) * 0.17
		box(Vector3(x, 2.4, 0.32), Vector3(0.17, 0.045, 0.82), tint, Vector3(0.29, 0, 0), "linen")
		box(Vector3(x, 2.21, 0.705), Vector3(0.17, 0.16, 0.021), tint, Vector3.ZERO, "linen")
	for side: float in [-1.0, 1.0]:
		for n in 6:
			box(Vector3(side * (1.04 + n * 0.082), 1.08, 0.095), Vector3(0.046, 2.14, 0.09), WOOD)
	if cafe:
		for i in 5:
			box(Vector3((i - 2) * 0.38, 1.89, 0.21), Vector3(0.367, 0.59, 0.02), ink, Vector3.ZERO, "linen")
			box(Vector3((i - 2) * 0.38, 1.66, 0.223), Vector3(0.366, 0.018, 0.005), LINEN)
		lettering(sign.text, Vector3(0, 1.92, 0.23), 0.23, LINEN)
	if pharmacy or cafe or sign.position.z < 26:
		wash(Vector3(0, 2.02, 0.83), light, 0.72, 3.5)
	finish_batch()


func _drinks(at: Vector3, yaw: float) -> void:
	begin("Drinks", at, yaw)
	var enamel := RED if at.z > 50 else Color("afbcb9")
	box(Vector3(0, 0.94, 0), Vector3(1.12, 1.83, 0.73), enamel, Vector3.ZERO, "metal")
	box(Vector3(0, 1.35, 0.37), Vector3(1.045, 0.87, 0.035), IRON)
	box(Vector3(0, 1.35, 0.391), Vector3(0.986, 0.83, 0.012), ICE * 0.84, Vector3.ZERO, "lit")
	var cans := [RED, INDIGO, Color("597931"), Color("b88434"), Color("538aa6"), Color("dddac8")]
	for row in 3:
		var y := 1.097 + row * 0.274
		box(Vector3(0, y - 0.121, 0.42), Vector3(1.0, 0.063, 0.07), IRON)
		for i in 10:
			var x := (i - 4.5) * 0.096
			var tint: Color = cans[(i / 2 + row * 2) % cans.size()]
			box(Vector3(x, y, 0.423), Vector3(0.066, 0.158, 0.065), tint, Vector3.ZERO, "round")
			box(Vector3(x, y + 0.079, 0.423), Vector3(0.05, 0.015, 0.051), LINEN, Vector3.ZERO, "round")
			box(Vector3(x, y, 0.457), Vector3(0.053, 0.021, 0.003), LINEN, Vector3.ZERO, "lit")
			box(Vector3(x, y - 0.123, 0.458), Vector3(0.054, 0.016, 0.005), AMBER if row == 0 else ICE, Vector3.ZERO, "lit")
	box(Vector3(0.31, 0.71, 0.385), Vector3(0.35, 0.32, 0.048), DARK)
	box(Vector3(0.24, 0.79, 0.415), Vector3(0.14, 0.04, 0.01), RED, Vector3.ZERO, "lit")
	box(Vector3(0.35, 0.62, 0.415), Vector3(0.19, 0.026, 0.01), IRON)
	box(Vector3(0, 0.31, 0.38), Vector3(0.83, 0.23, 0.036), IRON)
	box(Vector3(0, 0.31, 0.405), Vector3(0.75, 0.17, 0.02), DARK)
	lettering(TextTable.ja("sign.drinks"), Vector3(-0.196, 0.74, 0.371), 0.097, ICE)
	wash(Vector3(0, 1.23, 0.84), ICE, 1.45, 4.9)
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


func _lane(x: float) -> void:
	begin("Lane", Vector3(x, -0.146, 25.2))
	var paint := Color("bfbca7")
	for side: float in [-1.0, 1.0]:
		box(Vector3(1.76 * side, 0, 16.5), Vector3(0.09, 0.002, 32.8), paint)
	for end in 2:
		var z := 0.55 if end == 0 else 32.45
		box(Vector3(0, 0, z), Vector3(3.48, 0.002, 0.24), paint)
		var stop := lettering("\n".join(TextTable.ja("sign.stop").split("")), Vector3(0, 0.004, z + (2.45 if end == 0 else -2.45)), 0.78, paint)
		stop.rotation = Vector3(-PI / 2, PI * end, 0)
		stop.shaded = true
	finish_batch()


func _heights() -> void:
	begin("Matsubara", Vector3(0, 0, 8.41))
	var rail := Color("79817e")
	for x: float in [0.70, 8.7, 15.0, 21.0, 27.0]:
		box(Vector3(x, 6, 0.105), Vector3(0.106, 12, 0.106), rail, Vector3.ZERO, "round")
		for y in 8:
			box(Vector3(x, 0.65 + y * 1.5, 0.108), Vector3(0.144, 0.06, 0.14), IRON)
	for floor_no in range(1, 4):
		var y := floor_no * 3.0
		# Shallow utility balconies with privacy dividers. Leave the
		# windows themselves clear, particularly the silhouette in 407.
		for x: float in [2.25, 6.75, 10.5, 13.5, 16.5, 19.5, 22.5, 25.5]:
			if floor_no == 3 and x >= 22.5:
				continue # unobstructed oblique sightline from the gate to 407
			box(Vector3(x, y + 0.1, 0.46), Vector3(2.85, 0.15, 0.96), Color("948e80"))
			box(Vector3(x, y + 1.08, 0.91), Vector3(2.84, 0.052, 0.053), rail)
			box(Vector3(x, y + 0.57, 0.89), Vector3(2.78, 0.66, 0.036), Color("55666a"))
			for i in 9:
				box(Vector3(x + (i - 4) * 0.35, y + 0.61, 0.92), Vector3(0.032, 0.93, 0.035), rail)
			if x > 9 and int(x) % 2 == 0:
				box(Vector3(x + 1.49, y + 1.08, 0.44), Vector3(0.048, 1.86, 0.86), Color("b7b499"))
				box(Vector3(x, y + 2.24, 0.8), Vector3(2.64, 0.028, 0.028), rail)
				for side: float in [-1.0, 1.0]:
					box(Vector3(x + side, y + 2.25, 0.4), Vector3(0.037, 0.046, 0.85), rail)
	# A cool tube under the entrance canopy and warm spill at the name plate.
	box(Vector3(4, 2.67, 0.58), Vector3(2.94, 0.13, 1.23), IRON)
	box(Vector3(4, 2.59, 0.83), Vector3(1.17, 0.048, 0.11), ICE, Vector3.ZERO, "lit")
	wash(Vector3(4, 2.35, 0.88), ICE, 1.25, 5.2)
	wash(Vector3(5.58, 2.01, 6.26), AMBER, 0.73, 2.8)
	finish_batch()
