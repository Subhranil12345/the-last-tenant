class_name SlidingPanel
extends AnimatableBody3D
## One panel of a sliding door (引き戸). Built in code; its collider is the
## panel's whole box, the same box its frame draws (CLAUDE.md: collision
## matches what he sees). Detailed 18 Dec 2026 (owner: "add proper detailing
## for the scares"):
##   FUSUMA   printed paper (唐紙, tools/textures/make_fusuma_papers.py) on
##            both faces of a black lacquered frame (縁), a bronze pull (引手)
##            sunk in each face by the leading edge;
##   FROSTED  a Showa wooden glass door: varnished stiles and rails, a kick
##            panel (腰板) to waist height, figured glass above it (型板ガラス,
##            which blurs what stands behind it), a bar across the glass, a
##            finger plate on the leading stile.
##
## Its origin is the panel's middle. Local X runs along its track, Y up, Z
## through it.

enum Look { FUSUMA, FROSTED }

const FRAME := 0.03            # a fusuma's frame round the paper
const PAPER_INSET := 0.004     # the paper's face behind the frame's
const STILE := 0.055           # a glass door's stiles and top rail
const BOTTOM_RAIL := 0.11
const KICK_TOP := 0.62         # the kick panel's top, over the panel's foot
const MID_RAIL := 0.045
const MUNTIN := 0.022          # the bar across the glass
const PULL_FROM_EDGE := 0.09   # the pull's middle, in from the leading edge
const FRAME_LACQUER := Color(0.035, 0.028, 0.024)
const PULL_BRONZE := Color(0.2, 0.14, 0.08)
const FROSTED_SHADER := preload("res://props/door/frosted_glass.gdshader")
const GLASS_PATTERN := preload("res://assets/textures/fusuma/glass_pattern_height.png")
const DOOR_WOOD := preload("res://assets/materials/kit/wood_dark_varnished.tres")
## The papers by name (the closets' panels are printed with rings, doors with waves).
const PAPERS := {
	&"seigaiha": "res://assets/textures/fusuma/karakami_seigaiha_albedo.jpg",
	&"shippo": "res://assets/textures/fusuma/karakami_shippo_albedo.jpg",
}

var size: Vector3
var look: Look
## Toward which end (local -X for -1, +X for 1) the pull sits: the edge a
## hand slides it by.
var lead: float = -1.0
## A fusuma's paper: a key of PAPERS.
var pattern: StringName = &"seigaiha"


## A panel `size` (along its track, high, thick) in `look`, its pull toward
## `lead_end`; a fusuma printed with `paper` (a key of PAPERS).
static func make(panel_size: Vector3, panel_look: Look, panel_name: String = "Panel",
		lead_end: float = -1.0, paper: StringName = &"seigaiha") -> SlidingPanel:
	var panel := SlidingPanel.new()
	panel.name = panel_name
	panel.size = panel_size
	panel.look = panel_look
	panel.lead = signf(lead_end)
	panel.pattern = paper
	panel.sync_to_physics = false
	panel.collision_layer = 1
	panel.collision_mask = 0
	panel._build()
	return panel


func _build() -> void:
	if look == Look.FUSUMA:
		_build_fusuma()
	else:
		_build_glass_door()
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	add_child(shape)


func _build_fusuma() -> void:
	var lacquer := StandardMaterial3D.new()
	lacquer.albedo_color = FRAME_LACQUER
	lacquer.roughness = 0.3
	# The frame: two stiles and two rails, the panel's full size (what its
	# collider is measured against). The rails run 2 mm into the stiles, 1 mm
	# short of their faces.
	_bar("StileLead", Vector3(FRAME, size.y, size.z), Vector3(lead * (size.x - FRAME) * 0.5, 0.0, 0.0), lacquer)
	_bar("StileTrail", Vector3(FRAME, size.y, size.z), Vector3(-lead * (size.x - FRAME) * 0.5, 0.0, 0.0), lacquer)
	var rail := Vector3(size.x - 2.0 * FRAME + 0.004, FRAME - 0.002, size.z - 0.002)
	_bar("RailTop", rail, Vector3(0.0, (size.y - FRAME) * 0.5, 0.0), lacquer)
	_bar("RailBottom", rail, Vector3(0.0, -(size.y - FRAME) * 0.5, 0.0), lacquer)
	# The paper on both faces, its edges under the frame.
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = load(PAPERS.get(pattern, PAPERS[&"seigaiha"]))
	paper.roughness = 0.88
	var face_z := size.z * 0.5 - PAPER_INSET
	for face: float in [1.0, -1.0]:
		var sheet := MeshInstance3D.new()
		sheet.name = "Infill" if face > 0.0 else "InfillBack"
		var quad := QuadMesh.new()
		quad.size = Vector2(size.x - FRAME, size.y - FRAME)
		sheet.mesh = quad
		sheet.position = Vector3(0.0, 0.0, face * face_z)
		sheet.rotation.y = 0.0 if face > 0.0 else PI
		sheet.material_override = paper
		add_child(sheet)
	# The pull (引手) sunk in each face by the leading edge: a bronze rim round
	# a dark dish, both clear of the paper's plane by more than a millimetre.
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = PULL_BRONZE
	bronze.metallic = 0.85
	bronze.roughness = 0.42
	var dish_mat := StandardMaterial3D.new()
	dish_mat.albedo_color = Color(0.03, 0.025, 0.02)
	dish_mat.metallic = 0.5
	dish_mat.roughness = 0.6
	for face: float in [1.0, -1.0]:
		var at := Vector3(lead * (size.x * 0.5 - PULL_FROM_EDGE), 0.0, face * (face_z + 0.0012))
		var rim := MeshInstance3D.new()
		rim.name = "PullRim" if face > 0.0 else "PullRimBack"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.024
		ring.outer_radius = 0.034
		ring.rings = 24
		ring.ring_segments = 8
		rim.mesh = ring
		rim.position = at
		rim.rotation.x = PI / 2
		rim.scale = Vector3(1.0, 0.5, 1.0)
		rim.material_override = bronze
		rim.add_to_group(&"visual_only")
		add_child(rim)
		var dish := MeshInstance3D.new()
		dish.name = "PullDish" if face > 0.0 else "PullDishBack"
		var disc := CylinderMesh.new()
		disc.top_radius = 0.0255
		disc.bottom_radius = 0.0255
		disc.height = 0.0016
		disc.radial_segments = 24
		dish.mesh = disc
		dish.position = Vector3(at.x, at.y, face * (face_z + 0.002))
		dish.rotation.x = PI / 2
		dish.material_override = dish_mat
		dish.add_to_group(&"visual_only")
		add_child(dish)


func _build_glass_door() -> void:
	var wood := DOOR_WOOD.duplicate() as BaseMaterial3D
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3(1.4, 1.4, 1.4)
	var inner := size.x - 2.0 * STILE + 0.004            # rails run 2 mm into the stiles
	var foot := -size.y * 0.5
	_bar("StileLead", Vector3(STILE, size.y, size.z), Vector3(lead * (size.x - STILE) * 0.5, 0.0, 0.0), wood)
	_bar("StileTrail", Vector3(STILE, size.y, size.z), Vector3(-lead * (size.x - STILE) * 0.5, 0.0, 0.0), wood)
	_bar("RailTop", Vector3(inner, STILE, size.z - 0.002), Vector3(0.0, (size.y - STILE) * 0.5, 0.0), wood)
	_bar("RailBottom", Vector3(inner, BOTTOM_RAIL, size.z - 0.002), Vector3(0.0, foot + BOTTOM_RAIL * 0.5, 0.0), wood)
	_bar("RailMid", Vector3(inner, MID_RAIL, size.z - 0.002), Vector3(0.0, foot + KICK_TOP + MID_RAIL * 0.5, 0.0), wood)
	# The kick panel, set 6 mm back on both faces, running 2 mm into the rails.
	var kick := KICK_TOP - BOTTOM_RAIL + 0.004
	_bar("KickPanel", Vector3(inner, kick, size.z - 0.012), Vector3(0.0, foot + BOTTOM_RAIL + kick * 0.5 - 0.002, 0.0), wood)
	# The glass, one sheet in the middle of the frame, its edges in the rails and stiles.
	var glass_bottom := foot + KICK_TOP + MID_RAIL
	var glass_top := size.y * 0.5 - STILE
	var glass_h := glass_top - glass_bottom
	var sheet := MeshInstance3D.new()
	sheet.name = "Infill"
	var quad := QuadMesh.new()
	quad.size = Vector2(inner + 0.006, glass_h + 0.01)
	sheet.mesh = quad
	sheet.position = Vector3(0.0, (glass_top + glass_bottom) * 0.5, 0.0)
	var glass := ShaderMaterial.new()
	glass.shader = FROSTED_SHADER
	glass.set_shader_parameter(&"pattern", GLASS_PATTERN)
	glass.set_shader_parameter(&"tiles", Vector2(quad.size.x, quad.size.y) / 0.16)
	sheet.material_override = glass
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	# A bar across the glass, a third of the way down it.
	_bar("Muntin", Vector3(inner, MUNTIN, size.z * 0.6), Vector3(0.0, glass_top - glass_h / 3.0, 0.0), wood)
	# A finger plate on the leading stile, both faces, 1.5 mm proud.
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color(0.55, 0.5, 0.4)
	plate.metallic = 0.8
	plate.roughness = 0.38
	for face: float in [1.0, -1.0]:
		var finger := _bar("PullPlate" if face > 0.0 else "PullPlateBack", Vector3(0.024, 0.13, 0.003),
			Vector3(lead * (size.x * 0.5 - STILE * 0.5), 0.0, face * (size.z * 0.5)), plate)
		finger.add_to_group(&"visual_only")


func _bar(bar_name: String, bar_size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = bar_name
	var box := BoxMesh.new()
	box.size = bar_size
	mesh.mesh = box
	mesh.position = at
	mesh.material_override = material
	add_child(mesh)
	return mesh
