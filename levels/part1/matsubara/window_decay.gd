extends RefCounted
## A single static mesh for window creepers and paint debris in each room.
## Keep plants on the jambs, away from the camera sightlines through the glass.
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()


func dress(room: Node3D, number: int, width: float, cloth: Color) -> void:
	rng.seed = 919*number
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 1.5 if number == 407 else 1.3
	for i in 2:
		var middle := first + i*3.0
		var side := -1 if i == 0 else 1
		var start := Vector3(middle + side*.602, 2.11, 8.088)
		if (i == 0 and number != 405) or number == 303 or (number == 403 and i == 1):
			_vine(start,side,rng.randi_range(11,19))
			_vine(start + Vector3(-side*.09,0,.008),-side,rng.randi_range(5,10))
			_vine(start + Vector3(side*.052,-.16,-.009),side,rng.randi_range(7,12))
			for leaf in 12:
				_dry_leaf(Vector3(middle+side*.47+rng.randf_range(-.43,.43),.004,rng.randf_range(7.22,8.02)))
		for j in 23:
			_chip(Vector3(middle+rng.randf_range(-.86,.86),.003,rng.randf_range(7.7,8.08)),cloth)
	for i in 38:
		_chip(Vector3(width-rng.randf_range(.11,1.1),.003,rng.randf_range(5.9,7.87)),cloth)
	for i in 55:
		_chip(Vector3(width-rng.randf_range(.07,.42),.003,rng.randf_range(1.2,3.68)),cloth)
	mesh.generate_normals()
	var geo := MeshInstance3D.new()
	geo.name = "WindowPatina"
	geo.mesh = mesh.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://assets/textures/moss_concrete/moss_concrete_albedo.jpg")
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .86
	geo.material_override = mat
	geo.add_to_group("visual_only")
	geo.visibility_range_end = 13.
	room.add_child(geo)


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	for point: Vector3 in [a,b,c]:
		mesh.set_color(tint)
		mesh.set_uv(Vector2(point.x,point.y+point.z)*1.7)
		mesh.add_vertex(point)


func _dry_leaf(at: Vector3) -> void:
	var axis := Vector3(rng.randf_range(.034,.07),0,0).rotated(Vector3.UP,rng.randf()*TAU)
	var across := axis.cross(Vector3.UP)*.41
	var hue := Color("dfaa69").lerp(Color("a0804d"),rng.randf())
	var root := at-axis*.61
	_tri(root-across*.054,root+across*.054,at-axis*.98,hue)
	var last := root
	var left := root
	var right := root
	for step in range(1,10):
		var t := step/9.0
		var mid := root+axis*(1.6*t)+Vector3.UP*(.005*sin(PI*t)+.009*t*t*t)
		var width: Vector3 = across*pow(sin(PI*t),.74)*(.95-.24*t) if step < 9 else Vector3.ZERO
		var a := mid-width*rng.randf_range(.76,1.08)
		var b := mid+width*rng.randf_range(.8,1.12)
		a.y = maxf(at.y,mid.y-.003)
		b.y += .003*sin(t*TAU)
		if step>1:
			_tri(last,left,mid,hue)
			_tri(last,mid,right,hue.lightened(.13))
		if step<9:
			_tri(left,a,mid,hue)
			_tri(mid,b,right,hue.lightened(.13))
		last = mid
		left = a
		right = b


func _chip(at: Vector3, tint: Color) -> void:
	var size := rng.randf_range(.004,.024)
	var turn := rng.randf()*TAU
	var chalk := Color("fff5d9").lerp(tint,rng.randf()*.24)
	var peak := at+Vector3.UP*size*.15
	var corners := rng.randi_range(4,7)
	var previous := Vector3.ZERO
	var first := Vector3.ZERO
	for k in corners:
		var pt := at+Vector3(size*rng.randf_range(.55,1.3),0,0).rotated(Vector3.UP,turn+TAU*k/corners)
		if k == 0:
			first = pt
		else:
			_tri(previous,peak,pt,chalk)
		previous = pt
	_tri(previous,peak,first,chalk)


func _vine(start: Vector3, side: int, count: int) -> void:
	var at := start
	var stem := Color("827553")
	for i in count:
		var length := rng.randf_range(.046,.086)
		var next := at+Vector3(side*.019+sin(i*.92)*.024,-length,rng.randf_range(-.008,.007))
		var dx := Vector3(.003,0,0)
		_tri(at-dx,at+dx,next+dx,stem)
		_tri(at-dx,next+dx,next-dx,stem)
		var size := rng.randf_range(.066,.132)*(1.-.39*i/count)
		var axis := Vector3((-1 if i%2 else 1)*rng.randf_range(.4,1.1),rng.randf_range(-1.,.28),-.46).normalized()*size
		var lateral := axis.cross(Vector3.FORWARD).normalized()*size*rng.randf_range(.28,.51)
		var root := next+axis*.2
		var tip := root+axis
		var mid := root+axis*.43+Vector3.FORWARD*.009
		var colour := Color("7a9853").lerp(Color("354a2b"),rng.randf())
		if rng.randf()<.19:
			colour = Color("a48349")
		_tri(next-dx,next+dx,root,stem)
		for sign_side: float in [-1.,1.]:
			var lobe := root+axis*.08+lateral*sign_side*.69
			var edge := root+axis*.37+lateral*sign_side
			var shade := colour.lightened(.095) if sign_side>0 else colour
			_tri(root,lobe,mid,shade)
			_tri(mid,lobe,edge,shade)
			_tri(mid,edge,tip,shade)
		at = next
