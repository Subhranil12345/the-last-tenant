class_name OverheadCables
extends MeshInstance3D
## Overhead power lines strung between the electric poles: one sagging cable
## per insulator, built as thin tubes when the level loads. Visual only (no
## collision: they're 8 m up), no shadows.

## Insulator tops of each pole, in order along the line (world space).
## Each pole has `per_pole` insulators listed together.
@export var attach_points: PackedVector3Array = []
@export var per_pole: int = 3
## How far a span dips in the middle, per metre of span.
@export var sag_per_metre: float = 0.012
@export var radius: float = 0.012
@export var segments_per_span: int = 14
@export var cable_color: Color = Color(0.02, 0.02, 0.022)


func _ready() -> void:
	add_to_group(&"visual_only")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = build_mesh()


func span_count() -> int:
	return maxi(0, attach_points.size() / per_pole - 1) * per_pole


func build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var to_local := global_transform.affine_inverse()
	var poles := attach_points.size() / per_pole
	for p in poles - 1:
		for c in per_pole:
			var a := to_local * attach_points[p * per_pole + c]
			var b := to_local * attach_points[(p + 1) * per_pole + c]
			_add_span(st, a, b)
	st.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = cable_color
	material.roughness = 0.7
	st.set_material(material)
	return st.commit()


func _add_span(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var sag := a.distance_to(b) * sag_per_metre
	var points: Array[Vector3] = []
	for i in segments_per_span + 1:
		var t := float(i) / segments_per_span
		points.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	const SIDES := 5
	for i in segments_per_span:
		for k in SIDES:
			var a0 := TAU * k / SIDES
			var a1 := TAU * (k + 1) / SIDES
			var o0 := (side * cos(a0) + up * sin(a0)) * radius
			var o1 := (side * cos(a1) + up * sin(a1)) * radius
			var p0 := points[i]
			var p1 := points[i + 1]
			for v: Vector3 in [p0 + o0, p1 + o0, p1 + o1, p0 + o0, p1 + o1, p0 + o1]:
				st.add_vertex(v)
