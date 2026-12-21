class_name WetFootprints
extends Node3D
## A trail of wet bare footprints laid along a path of points (S6: from 303's
## door along the corridor to 305's). Taken from The Investigation's 203
## prints (owner's playtest list, point 5): a bare sole mirrored for the right
## foot, darker and glossier where it is wet, fresher toward the end, each
## print a little different, and never two in one plane (ZFightAudit).
##
## Seen by everyone (layer 1): nothing here is for a camera only.
##
## Limping (owner, 21 Dec 2026: the footprints had "no link to the story"):
## the Occupant's own tracks. It drags its stiff right leg (Occupant.WALK_SPEED,
## tools/blender/mh_gait.py), so a clean bare left print every stride
## (LIMP_STRIDE) and, between them, the long smear of the right foot's toes
## hauled along the floor, swung out a little round the good leg.

const STEP := 0.36           # metres between prints
const WIDTH := 0.09          # each foot this far off the line
## The limp's stride (mh_gait.LIMP_STRIDE) and its drag mark's length.
const LIMP_STRIDE := 0.7
const DRAG_LENGTH := 0.44

## The prints laid, in order.
var prints: Array[MeshInstance3D] = []


## Lays prints along `points` (on their floor), the last ones freshest.
## `limping`: the Occupant's tracks (a left print a stride, a drag between).
func lay(points: Array[Vector3], seed_value: int = 303, limping: bool = false) -> void:
	if limping:
		_lay_limp(points, seed_value)
		return
	var textures: Array[ImageTexture] = [footprint_texture(false), footprint_texture(true)]
	var total := 0.0
	for i in range(1, points.size()):
		total += Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var step_index := 0
	for i in range(1, points.size()):
		var from := points[i - 1]
		var to := points[i]
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		var steps_n := int(flat.length() / STEP)
		var side := flat.normalized().cross(Vector3.UP)
		for s in steps_n:
			var left := step_index % 2 == 0
			var at := from + flat * (float(s) / maxf(steps_n, 1)) + side * (WIDTH if left else -WIDTH)
			var fresh := clampf(float(step_index) * STEP / maxf(total, 0.01), 0.0, 1.0)
			var mesh := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(0.115, 0.27) * rng.randf_range(0.96, 1.04)
			mesh.mesh = plane
			mesh.material_override = _material(textures[0 if left else 1], fresh)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)
			# Every print 1.5 mm above the last of four (3 to 7.5 mm up): never
			# two overlapping prints in one plane.
			mesh.global_position = Vector3(at.x, from.y + 0.003 + 0.0015 * (step_index % 4), at.z)
			mesh.rotation.y = atan2(-flat.x, -flat.z) + deg_to_rad((6.0 if left else -6.0) + rng.randf_range(-3.0, 3.0))
			prints.append(mesh)
			step_index += 1


## Drags (tests): the smears of the bad foot in a limping trail.
var drags: Array[MeshInstance3D] = []


func _lay_limp(points: Array[Vector3], seed_value: int) -> void:
	var foot := footprint_texture(false)
	var smear := drag_texture()
	var total := 0.0
	for i in range(1, points.size()):
		total += Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var walked := 0.0
	var n := 0
	for i in range(1, points.size()):
		var from := points[i - 1]
		var to := points[i]
		var flat := Vector3(to.x - from.x, 0, to.z - from.z)
		var length := flat.length()
		var along := flat / maxf(length, 0.001)
		var side := along.cross(Vector3.UP)
		var yaw := atan2(-flat.x, -flat.z)
		var d := 0.0
		while d + LIMP_STRIDE * 0.5 <= length:
			var fresh := clampf((walked + d) / maxf(total, 0.01), 0.0, 1.0)
			# The good foot, planted.
			var at := from + along * d + side * WIDTH
			var mesh := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(0.115, 0.27) * rng.randf_range(0.96, 1.04)
			mesh.mesh = plane
			mesh.material_override = _material(foot, fresh)
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mesh)
			mesh.global_position = Vector3(at.x, from.y + 0.003 + 0.0015 * (n % 4), at.z)
			mesh.rotation.y = yaw + deg_to_rad(8.0 + rng.randf_range(-3.0, 3.0))
			prints.append(mesh)
			n += 1
			# The bad foot's drag, behind it on the other side, swung out.
			var mid := from + along * (d + LIMP_STRIDE * 0.5) - side * (WIDTH + 0.03)
			if d + LIMP_STRIDE * 0.5 + DRAG_LENGTH * 0.5 <= length:
				var drag := MeshInstance3D.new()
				var strip := PlaneMesh.new()
				strip.size = Vector2(0.09, DRAG_LENGTH * rng.randf_range(0.9, 1.08))
				drag.mesh = strip
				drag.material_override = _material(smear, fresh)
				drag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(drag)
				drag.global_position = Vector3(mid.x, from.y + 0.003 + 0.0015 * (n % 4), mid.z)
				drag.rotation.y = yaw + deg_to_rad(-10.0 + rng.randf_range(-4.0, 4.0))     # toe turned in
				prints.append(drag)
				drags.append(drag)
				n += 1
			d += LIMP_STRIDE
		walked += length


## The smear of toes dragged along the floor (toward -v: the toes' end up the
## image, where the drag stops): four thin streaks, heaviest at the toes,
## thinning out behind, wavering a little.
static func drag_texture() -> ImageTexture:
	const TEX_WIDTH := 64
	const TEX_HEIGHT := 256
	var image := Image.create(TEX_WIDTH, TEX_HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var lanes: Array[float] = [-0.42, -0.12, 0.15, 0.4]
	var widths: Array[float] = [0.17, 0.12, 0.11, 0.09]
	for y in TEX_HEIGHT:
		var v := float(y) / float(TEX_HEIGHT - 1)
		var weight := (1.0 - smoothstep(0.05, 1.0, v)) * smoothstep(0.0, 0.06, v)
		for x in TEX_WIDTH:
			var u := float(x) / float(TEX_WIDTH - 1) * 2.0 - 1.0
			var coverage := 0.0
			for i in lanes.size():
				var centre := lanes[i] + 0.06 * sin(v * 9.0 + float(i) * 1.7)
				var w := widths[i] * lerpf(1.0, 0.45, v)
				coverage = maxf(coverage, 1.0 - smoothstep(0.6, 1.0, absf(u - centre) / w))
			coverage *= weight
			if coverage <= 0.01:
				continue
			var grain := 0.75 + 0.25 * sin(x * 3.1 + y * 0.7) * sin(y * 1.9 - x)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(coverage * grain, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A wet bare footprint (the left foot; `right` mirrors it), toes up the image.
static func footprint_texture(right: bool) -> ImageTexture:
	const TEX_WIDTH := 96
	const TEX_HEIGHT := 192
	var image := Image.create(TEX_WIDTH, TEX_HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var toe_xs: Array[float] = [0.30, 0.10, -0.06, -0.20, -0.33]
	var toe_ys: Array[float] = [0.12, 0.10, 0.12, 0.15, 0.20]
	var toe_rx: Array[float] = [0.17, 0.10, 0.09, 0.085, 0.075]
	var toe_ry: Array[float] = [0.075, 0.055, 0.05, 0.045, 0.04]
	for y in TEX_HEIGHT:
		var v := float(y) / float(TEX_HEIGHT - 1)
		for x in TEX_WIDTH:
			var u := float(x) / float(TEX_WIDTH - 1) * 2.0 - 1.0
			if right:
				u = -u
			var coverage := 0.0
			coverage = maxf(coverage, _ellipse(u, v, 0.02, 0.33, 0.52, 0.12))     # the ball
			coverage = maxf(coverage, _ellipse(u, v, -0.24, 0.55, 0.22, 0.21))    # the outer edge
			coverage = maxf(coverage, _ellipse(u, v, -0.05, 0.80, 0.34, 0.14))    # the heel
			for i in toe_xs.size():
				coverage = maxf(coverage, _ellipse(u, v, toe_xs[i], toe_ys[i], toe_rx[i], toe_ry[i]))
			if coverage <= 0.01:
				continue
			var grain := 0.82 + 0.18 * sin(x * 2.7 + y * 1.3) * sin(x * 0.9 - y * 2.1)
			var rim := 0.75 + 0.25 * (1.0 - coverage)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(coverage * rim * grain, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _ellipse(u: float, v: float, cx: float, cy: float, rx: float, ry: float) -> float:
	return 1.0 - smoothstep(0.80, 1.05, Vector2((u - cx) / rx, (v - cy) / ry).length())


static func _material(texture: ImageTexture, fresh: float) -> StandardMaterial3D:
	var wet := StandardMaterial3D.new()
	wet.albedo_texture = texture
	# A route clue (S6: they lead him to 305), so they read at a glance on the
	# corridor's dark speckled granite: near black where wet, glossy.
	wet.albedo_color = Color(0.012, 0.015, 0.017, lerpf(0.72, 0.95, fresh))
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = lerpf(0.22, 0.04, fresh)
	wet.metallic_specular = lerpf(0.8, 0.95, fresh)
	wet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return wet
