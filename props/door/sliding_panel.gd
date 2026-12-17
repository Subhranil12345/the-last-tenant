class_name SlidingPanel
extends AnimatableBody3D
## One panel of a sliding door (引き戸): a fusuma (paper over a wooden frame)
## or a frosted bath door (glass in an aluminium frame). Built in code, the
## collider is the panel's whole box, the same box its frame draws (CLAUDE.md:
## collision matches what he sees). [Greybox look until the dressing pass.]
##
## Its origin is the panel's middle. Local X runs along its track, Y up, Z
## through it.

enum Look { FUSUMA, FROSTED }

const FRAME := 0.03            # the frame's width round the paper or the glass
const FUSUMA_PAPER := Color(0.78, 0.74, 0.64)
const FUSUMA_FRAME := Color(0.13, 0.09, 0.06)
const FROSTED_FRAME := Color(0.55, 0.56, 0.57)
const FROSTED_SHADER := preload("res://props/door/frosted_glass.gdshader")

var size: Vector3
var look: Look
## Toward which end (local -X for -1, +X for 1) the pull sits: the edge a
## hand slides it by.
var lead: float = -1.0


## A panel `size` (along its track, high, thick) in `look`, its pull toward
## `lead_end`.
static func make(panel_size: Vector3, panel_look: Look, panel_name: String = "Panel",
		lead_end: float = -1.0) -> SlidingPanel:
	var panel := SlidingPanel.new()
	panel.name = panel_name
	panel.size = panel_size
	panel.look = panel_look
	panel.lead = signf(lead_end)
	panel.sync_to_physics = false
	panel.collision_layer = 1
	panel.collision_mask = 0
	panel._build()
	return panel


func _build() -> void:
	var frame := StandardMaterial3D.new()
	frame.albedo_color = FUSUMA_FRAME if look == Look.FUSUMA else FROSTED_FRAME
	frame.roughness = 0.6 if look == Look.FUSUMA else 0.4
	frame.metallic = 0.0 if look == Look.FUSUMA else 0.55
	# The infill, a little thinner than the frame (its faces 3 mm inside the
	# frame's) and running into the frame on every side, so no two faces
	# share a plane.
	var infill := MeshInstance3D.new()
	infill.name = "Infill"
	var fill := BoxMesh.new()
	fill.size = Vector3(size.x - FRAME, size.y - FRAME, size.z - 0.006)
	infill.mesh = fill
	if look == Look.FUSUMA:
		var paper := StandardMaterial3D.new()
		paper.albedo_color = FUSUMA_PAPER
		paper.roughness = 0.95
		infill.material_override = paper
	else:
		var glass := ShaderMaterial.new()
		glass.shader = FROSTED_SHADER
		infill.material_override = glass
		infill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(infill)
	# The frame: two stiles and two rails, the panel's full size (what its
	# collider is measured against).
	for bar: Array in [
			[Vector3(FRAME, size.y, size.z), Vector3(-(size.x - FRAME) * 0.5, 0.0, 0.0)],
			[Vector3(FRAME, size.y, size.z), Vector3((size.x - FRAME) * 0.5, 0.0, 0.0)],
			# The rails run 2 mm into the stiles, 1 mm short of their faces.
			[Vector3(size.x - 2.0 * FRAME + 0.004, FRAME - 0.002, size.z - 0.002), Vector3(0.0, (size.y - FRAME) * 0.5, 0.0)],
			[Vector3(size.x - 2.0 * FRAME + 0.004, FRAME - 0.002, size.z - 0.002), Vector3(0.0, -(size.y - FRAME) * 0.5, 0.0)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = bar[0]
		mesh.mesh = box
		mesh.position = bar[1]
		mesh.material_override = frame
		add_child(mesh)
	# The pull (引手) on both faces, near the stile that leads.
	var pull := StandardMaterial3D.new()
	pull.albedo_color = Color(0.05, 0.04, 0.03) if look == Look.FUSUMA else Color(0.3, 0.3, 0.31)
	pull.metallic = 0.6
	for face: float in [-1.0, 1.0]:
		var dish := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.028
		disc.bottom_radius = 0.028
		disc.height = 0.002
		disc.radial_segments = 20
		dish.mesh = disc
		dish.rotation.x = PI / 2
		# 1 mm proud of the infill's face, 1 mm into it.
		dish.position = Vector3(lead * (size.x * 0.5 - 0.09), 0.0, face * (size.z * 0.5 - 0.003))
		dish.material_override = pull
		dish.add_to_group(&"visual_only")
		add_child(dish)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	add_child(shape)
