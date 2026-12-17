class_name WaterCreep
extends Node3D
## Water that runs where water cannot (the Japanese conversion, M2; S4: on
## 203's floor it runs to the riser and climbs the pipe). A wet trail, a few
## centimetres wide, that grows along `points` (in this node's space) from the
## first to the last over `flow()`'s seconds: a film on the floor, then up the
## pipe's face. Seen by his eyes (layer 1); it shines where his torch falls.
## Visual only.

const SHADER := preload("res://props/water/water_creep.gdshader")

## The trail, from where the water lies to where it goes. Each point sits on
## the surface it runs over; `normals` (one per point, or none for straight
## up) say which way that surface faces.
@export var points: PackedVector3Array = PackedVector3Array()
@export var normals: PackedVector3Array = PackedVector3Array()
@export var width: float = 0.07
## Its width at each point, if given (else `width` all along).
@export var widths: PackedFloat32Array = PackedFloat32Array()
## How far off the surface the film lies.
@export var lift: float = 0.0015
## On the floor (where the surface faces up) it wanders off the straight
## line by up to this, as water finding its way does.
@export var meander: float = 0.05

## 0 none of it, 1 all the way.
var progress: float = 0.0
var trail: MeshInstance3D

var _material: ShaderMaterial


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	trail = MeshInstance3D.new()
	trail.name = "Trail"
	trail.material_override = _material
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.add_to_group(&"visual_only")
	add_child(trail)
	rebuild()
	set_progress(0.0)


## The ribbon along the points: across it lies in the surface, square to the
## way it runs.
func rebuild() -> void:
	if points.size() < 2:
		trail.mesh = null
		return
	var pts := PackedVector3Array()
	var ups := PackedVector3Array()
	var sizes := PackedFloat32Array()
	_wander(pts, ups, sizes)
	var total := 0.0
	var along: Array[float] = [0.0]
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
		along.append(total)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in pts.size():
		var up := ups[i]
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, pts.size() - 1)]
		var run := (b - a).normalized()
		var side := up.cross(run).normalized() * sizes[i] * 0.5
		var at := pts[i] + up * lift
		rows.append([at - side, at + side, along[i] / total, up])
	for i in range(rows.size() - 1):
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for v: Array in [[r0, 0], [r0, 1], [r1, 0], [r1, 0], [r0, 1], [r1, 1]]:
			var row: Array = v[0]
			st.set_normal(row[3])
			st.set_uv(Vector2(row[2], float(v[1])))
			st.add_vertex(row[v[1]])
	trail.mesh = st.commit()


## The points every 5 cm along the trail; on the floor, pushed sideways by a
## smooth wobble (never at its two ends, nor up a wall or a pipe).
func _wander(pts: PackedVector3Array, ups: PackedVector3Array, sizes: PackedFloat32Array) -> void:
	for i in points.size():
		var up := normals[i] if i < normals.size() else Vector3.UP
		var size := widths[i] if i < widths.size() else width
		if i == points.size() - 1:
			pts.append(points[i])
			ups.append(up)
			sizes.append(size)
			break
		var next_up := normals[i + 1] if i + 1 < normals.size() else Vector3.UP
		var next_size := widths[i + 1] if i + 1 < widths.size() else width
		var length := points[i].distance_to(points[i + 1])
		var steps := maxi(1, ceili(length / 0.05))
		var run := (points[i + 1] - points[i]).normalized()
		var flat := up.is_equal_approx(Vector3.UP) and next_up.is_equal_approx(Vector3.UP)
		var sideways := up.cross(run).normalized()
		for k in steps:
			var t := float(k) / steps
			var at := points[i].lerp(points[i + 1], t)
			if flat and (i > 0 or k > 0):
				var u := float(pts.size()) * 0.31
				at += sideways * meander * (0.65 * sin(u) + 0.35 * sin(u * 2.7 + 1.3))
			pts.append(at)
			ups.append(up)
			sizes.append(lerpf(size, next_size, t) * (1.0 + (0.25 * sin(float(pts.size()) * 0.9) if flat else 0.0)))


func set_progress(amount: float) -> void:
	progress = clampf(amount, 0.0, 1.0)
	if _material:
		_material.set_shader_parameter(&"progress", progress)
	if trail:
		trail.visible = progress > 0.0


## The water runs along the trail, all of it in `seconds`.
func flow(seconds: float) -> void:
	var run := create_tween()
	run.tween_method(set_progress, progress, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await run.finished
