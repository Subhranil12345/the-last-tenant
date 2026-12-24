extends Node3D
## One batch per material per shop or room. Small fittings travel with their
## parent, without hundreds of separate draw calls and shadow casters.
const FONT := preload("res://assets/fonts/noto_sans_jp/sign_bold.tres")
const WOOD := Color("674431")
const DARK := Color("352e28")
const LINEN := Color("d1c5a3")
const IRON := Color("50545a")
const INDIGO := Color("2c4359")
const RED := Color("96352b")

const FINISHES := {
	"wood": "wood_dark_varnished",
	"metal": "metal_paint_worn",
	"linen": "cloth_linen",
	"cement": "concrete_rough",
	"enamel": "metal_paint_worn",
	"roof": "floor_tiles_grey",
	"brick": "brick_red",
}
var _beveled: ArrayMesh
var _surfaces: Dictionary[String, BaseMaterial3D] = {}
var _parts: Dictionary = {}
var _room: Node3D


func begin(label: String, at: Vector3, yaw := 0.0) -> void:
	_room = Node3D.new()
	_room.name = label
	add_child(_room)
	_room.position = at
	_room.rotation.y = yaw


func box(at: Vector3, size: Vector3, tint: Color, angles := Vector3.ZERO, finish := "wood") -> void:
	if finish == "wood" and tint == IRON:
		finish = "metal"
	if not _parts.has(finish):
		_parts[finish] = []
	_parts[finish].append([Transform3D(Basis.from_euler(angles).scaled_local(size), at), tint])


# Round the edges once per kit. Keep the flat center and share the mesh
# across all batches so fittings still cost one draw per finish.
func _soft_box() -> ArrayMesh:
	if _beveled:
		return _beveled
	var cube := BoxMesh.new()
	cube.subdivide_width = 2
	cube.subdivide_height = 2
	cube.subdivide_depth = 2
	var arrays := cube.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var v := vertices[i]
		var core := v.sign() * 0.478
		var outward := Vector3(roundf(v.x * 2), roundf(v.y * 2), roundf(v.z * 2)).normalized()
		vertices[i] = core + outward * 0.022
		normals[i] = outward
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	_beveled = ArrayMesh.new()
	_beveled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _beveled


func _surface(key: String) -> BaseMaterial3D:
	if _surfaces.has(key):
		return _surfaces[key]
	var surface := ORMMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.metallic_specular = 0.21
	if key == "lit":
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	elif key in FINISHES:
		var path := "res://assets/textures/%s/%s_" % [FINISHES[key], FINISHES[key]]
		if key != "enamel":
			surface.albedo_texture = load(path + "albedo.jpg")
		surface.normal_enabled = true
		surface.normal_texture = load(path + "normal.jpg")
		surface.normal_scale = 0.24 if key == "enamel" else 0.55
		surface.orm_texture = load(path + "orm.jpg")
		surface.uv1_triplanar = true
		surface.uv1_world_triplanar = true
		surface.uv1_scale = Vector3.ONE * (1.6 if key == "linen" else 0.78)
		# Compensate the painted tint for the dark scans.
		var gain := 1.0 if key == "enamel" else 1.32 if key == "linen" else 2.35
		surface.albedo_color = Color(gain, gain, gain)
	_surfaces[key] = surface
	return surface


func finish_batch() -> void:
	for key: String in _parts:
		var parts: Array = _parts[key]
		var primitive: Mesh
		if key == "round":
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 32
			cylinder.rings = 1
			cylinder.height = 1.0
			primitive = cylinder
		else:
			primitive = _soft_box()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = primitive
		batch.instance_count = parts.size()
		for i in parts.size():
			batch.set_instance_transform(i, parts[i][0])
			batch.set_instance_color(i, (parts[i][1] as Color).srgb_to_linear())
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = batch
		draw.material_override = _surface(key)
		draw.add_to_group(&"visual_only")
		if key == "lit":
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_room.add_child(draw)
	_parts.clear()


func lettering(words: String, at: Vector3, size: float, tint: Color, yaw := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.rotation.y = yaw
	label.font = FONT
	label.font_size = 64
	label.pixel_size = size / 64.0
	label.outline_size = 0
	label.modulate = tint
	label.shaded = true
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = 32.0
	label.visibility_range_end_margin = 3.0
	label.add_to_group(&"visual_only")
	_room.add_child(label)
	return label


func wash(at: Vector3, tint: Color, power: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.light_specular = 0.45
	lamp.light_volumetric_fog_energy = 0.24
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 19
	lamp.distance_fade_length = 7
	_room.add_child(lamp)
