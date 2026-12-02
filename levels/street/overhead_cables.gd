class_name OverheadCables
extends MeshInstance3D
## Overhead wiring, built as thin sagging tubes when the level loads. Visual
## only (no collision: it's all above head height), no shadows.
##
## Two kinds:
##  - power lines: one cable per insulator, pole to pole along the line
##    (`attach_points`, `per_pole` per pole, `sag_per_metre`, `radius`);
##  - everything else Indian streets string up: cable-TV, phone and LT
##    bundles slung loosely under the power lines, service drops to the
##    houses, wires across the lanes. Each is one span between two points
##    (`span_ends`, pairs) with its own sag and thickness (`span_sags`,
##    `span_radii`), so the bundle looks tangled rather than ruled.

## Insulator tops of each pole, in order along the line (world space).
## Each pole has `per_pole` insulators listed together.
@export var attach_points: PackedVector3Array = []
@export var per_pole: int = 3
## How far a power-line span dips in the middle, per metre of span.
@export var sag_per_metre: float = 0.012
@export var radius: float = 0.012
@export var segments_per_span: int = 14
@export var cable_color: Color = Color(0.02, 0.02, 0.022)
## Loose cables: [start0, end0, start1, end1, ...] in world space.
@export var span_ends: PackedVector3Array = []
## Dip at the middle of each loose cable (metres), one per pair in span_ends.
@export var span_sags: PackedFloat32Array = []
## Radius of each loose cable (metres), one per pair in span_ends.
@export var span_radii: PackedFloat32Array = []


func _ready() -> void:
	add_to_group(&"visual_only")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = build_mesh()


## Power-line spans (pole to pole, one per insulator).
func span_count() -> int:
	return maxi(0, attach_points.size() / per_pole - 1) * per_pole


## Loose cables (bundles, service drops, wires across the lanes).
func loose_span_count() -> int:
	return mini(span_ends.size() / 2, mini(span_sags.size(), span_radii.size()))


## Lowest point of any cable (world space): what hangs closest to the
## player's head.
func lowest_point() -> float:
	var lowest := INF
	var poles := attach_points.size() / per_pole
	for p in poles - 1:
		for c in per_pole:
			var a := attach_points[p * per_pole + c]
			var b := attach_points[(p + 1) * per_pole + c]
			lowest = minf(lowest, minf(a.y, b.y) - a.distance_to(b) * sag_per_metre)
	for i in loose_span_count():
		lowest = minf(lowest, minf(span_ends[2 * i].y, span_ends[2 * i + 1].y) - span_sags[i])
	return lowest


func build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var to_local := global_transform.affine_inverse()
	var poles := attach_points.size() / per_pole
	for p in poles - 1:
		for c in per_pole:
			var a := to_local * attach_points[p * per_pole + c]
			var b := to_local * attach_points[(p + 1) * per_pole + c]
			_add_span(st, a, b, a.distance_to(b) * sag_per_metre, radius)
	for i in loose_span_count():
		_add_span(st, to_local * span_ends[2 * i], to_local * span_ends[2 * i + 1], span_sags[i], span_radii[i])
	st.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_color = cable_color
	material.roughness = 0.7
	st.set_material(material)
	return st.commit()


## A parabola-ish sag (lowest by `sag` mid-span) swept as a 5-sided tube.
func _add_span(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, tube_radius: float) -> void:
	var points: Array[Vector3] = []
	for i in segments_per_span + 1:
		var t := float(i) / segments_per_span
		points.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.001 else Vector3.RIGHT   # a vertical drop
	var up := side.cross(along).normalized()
	const SIDES := 5
	for i in segments_per_span:
		for k in SIDES:
			var a0 := TAU * k / SIDES
			var a1 := TAU * (k + 1) / SIDES
			var o0 := (side * cos(a0) + up * sin(a0)) * tube_radius
			var o1 := (side * cos(a1) + up * sin(a1)) * tube_radius
			var p0 := points[i]
			var p1 := points[i + 1]
			for v: Vector3 in [p0 + o0, p1 + o0, p1 + o1, p0 + o0, p1 + o1, p0 + o1]:
				st.add_vertex(v)
