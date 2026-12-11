class_name OtherFlats
extends InvestigationBeat
## Scene 5, the other flats, all optional (docs/investigation/02 v2).
##
##   303  the cassette player, once looked at, plays its tape: a corridor, a
##        tube buzzing, footsteps, a stop at a door, three slow knocks,
##        silence (no voice: approved 3 Dec 2026). "That's the same three
##        knocks." Then three knocks at 303's own door. Nobody is outside.
##   203  wet footprints cross the room and stop at the bedroom doorway;
##        inside the floor is dry. Through the camera they go on, to a dark
##        figure by the far wall. Lowered, nothing; raised again, nothing.
##   103  an old woman humming in the bedroom: only his recording hears it
##        (the Occupant imitating the couple who lived there).
##   305  its notebook (story/items/notebook_flat_305.tres) and its
##        too-recent signs (dressing).

@export var cassette: ExamineItem
@export var apparition: Occupant
@export var knocks: AudioStream
@export var tube_buzz: AudioStream
@export var steps: Array[AudioStream] = []
@export var humming: AudioStream
@export var lines_after_tape: Array[DialogueLine] = []
@export_group("The finds and his line on each (BIBLE)")
@export var notebook_305: ExamineItem
@export var lines_305: Array[DialogueLine] = []
@export var job_sheet_203: ExamineItem
@export var lines_203: Array[DialogueLine] = []
@export var photo_103: ExamineItem
@export var lines_103: Array[DialogueLine] = []

var _figure_shown: bool = false
var _hum_recorded: bool = false
var _in_103: float = 0.0
var _prints_lens: Array[MeshInstance3D] = []


func _ready() -> void:
	# The tape plays the first time it is looked at; the item declares that.
	cassette.flag_on_first_look = &"tape_303_played"
	cassette.examined.connect(_on_cassette, CONNECT_ONE_SHOT)
	for pair: Array in [[notebook_305, lines_305], [job_sheet_203, lines_203], [photo_103, lines_103]]:
		if pair[0]:
			(pair[0] as ExamineItem).examined.connect(_after_look.bind(pair[1]), CONNECT_ONE_SHOT)
	_lay_prints()
	camcorder().raised_changed.connect(_on_raised)


func _process(delta: float) -> void:
	# 103's humming, for the tape: two seconds recording inside the flat.
	if _hum_recorded or not camcorder().is_recording:
		return
	var at := player.global_position
	if at.x > 9.2 and at.x < 15.2 and at.z > 0.2 and at.z < 8.2 and at.y > 2.5 and at.y < 5.5:
		_in_103 += delta
		if _in_103 > 2.0:
			_hum_recorded = true
			sound(humming, mark(&"Hum103").global_position, -6.0, true)
			flag(&"hum_103_recorded")


func _after_look(_item: ItemData, lines: Array[DialogueLine]) -> void:
	await say(lines)


func _on_cassette(_item: ItemData) -> void:
	var at := player.camera.global_position + player.camera.global_basis * Vector3(0.1, -0.2, -0.4)
	caption("[The tape: a quiet corridor. A tube light, buzzing.]", 3.2)
	sound(tube_buzz, at, -10.0, false, 2.0)
	await wait(3.4)
	caption("[Footsteps. They stop at a door.]", 3.0)
	for i in 4:
		if not steps.is_empty():
			sound(steps[i % steps.size()], at, -6.0, false, 2.0)
		await wait(0.7)
	await wait(0.6)
	sound(knocks, at, -4.0, false, 2.0)
	caption("[Three slow knocks. Then silence.]", 3.4)
	await wait(4.2)
	await say(lines_after_tape)
	await wait(1.0)
	sound(knocks, mark(&"Knock303").global_position, 0.0, false, 6.0)


## 203's footprints: to the bedroom doorway for everyone, then on, for the
## lens only, to where the figure stands.
func _lay_prints() -> void:
	# Owner's playtest list, point 5 ("footsteps at 203 need polish"): a bare
	# sole (heel, the outer edge, the ball, five toes) mirrored for the right
	# foot, darker and glossier where it is wet, fresher (darker) toward the
	# bedroom, each print a little different, and never two in one plane.
	var wet: Array[ImageTexture] = [_footprint_texture(false), _footprint_texture(true)]
	var a := mark(&"PrintsFrom").global_position
	var b := mark(&"PrintsDoor").global_position
	var c := mark(&"PrintsEnd").global_position
	var total := Vector2(b.x - a.x, b.z - a.z).length() + Vector2(c.x - b.x, c.z - b.z).length()
	var next_step := _walk_prints(a, b, wet, 1, null, 0, total)
	_walk_prints(b, c, wet, CameraLayers.bit(CameraLayers.LENS), _prints_lens, next_step, total)


## A wet bare footprint (the left foot; `right` mirrors it), toes up the image.
func _footprint_texture(right: bool) -> ImageTexture:
	const TEX_WIDTH := 96
	const TEX_HEIGHT := 192
	var image := Image.create(TEX_WIDTH, TEX_HEIGHT, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	# Left foot, seen from above: the big toe on the inside (+u), the arch
	# lifting off the floor on the inside, the outer edge touching.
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
			coverage = maxf(coverage, _ellipse_coverage(u, v, 0.02, 0.33, 0.52, 0.12))    # the ball
			coverage = maxf(coverage, _ellipse_coverage(u, v, -0.24, 0.55, 0.22, 0.21))   # the outer edge
			coverage = maxf(coverage, _ellipse_coverage(u, v, -0.05, 0.80, 0.34, 0.14))   # the heel
			for i in toe_xs.size():
				coverage = maxf(coverage, _ellipse_coverage(u, v, toe_xs[i], toe_ys[i], toe_rx[i], toe_ry[i]))
			if coverage <= 0.01:
				continue
			# Water pools at the rim of a print and thins in its middle; grit
			# breaks the edge up.
			var grain := 0.82 + 0.18 * sin(x * 2.7 + y * 1.3) * sin(x * 0.9 - y * 2.1)
			var rim := 0.75 + 0.25 * (1.0 - coverage)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(coverage * rim * grain, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _ellipse_coverage(u: float, v: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var distance := Vector2((u - cx) / rx, (v - cy) / ry).length()
	return 1.0 - smoothstep(0.80, 1.05, distance)


func _print_material(texture: ImageTexture, fresh: float) -> StandardMaterial3D:
	var wet := StandardMaterial3D.new()
	wet.albedo_texture = texture
	# Damp concrete goes darker, and a fresh print still has a film of water.
	wet.albedo_color = Color(0.05, 0.06, 0.06, lerpf(0.38, 0.78, fresh))
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = lerpf(0.45, 0.08, fresh)
	wet.metallic_specular = lerpf(0.5, 0.85, fresh)
	wet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return wet


func _walk_prints(from: Vector3, to: Vector3, textures: Array[ImageTexture], layers: int, keep, first_step: int,
		total: float) -> int:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var steps_n := int(flat.length() / 0.36)
	var side := flat.normalized().cross(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 203
	for i in steps_n:
		var step_index := first_step + i
		var left := step_index % 2 == 0
		var at := from + flat * (float(i) / maxf(steps_n, 1)) + side * (0.09 if left else -0.09)
		var fresh := clampf(float(step_index) * 0.36 / maxf(total, 0.01), 0.0, 1.0)
		var mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.115, 0.27) * rng.randf_range(0.96, 1.04)
		mesh.mesh = plane
		mesh.material_override = _print_material(textures[0 if left else 1], fresh)
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		# Every print 1.5 mm above the last (ZFightAudit: never two in one
		# plane where they overlap; prints four apart are 1.4 m apart): 3 to 7.5 mm up.
		mesh.global_position = Vector3(at.x, from.y + 0.003 + 0.0015 * (step_index % 4), at.z)
		mesh.rotation.y = atan2(-flat.x, -flat.z) + deg_to_rad((6.0 if left else -6.0) + rng.randf_range(-3.0, 3.0))
		if keep != null:
			(keep as Array).append(mesh)
	return first_step + steps_n


## The figure in 203's bedroom: the first time he raises the camera in there.
func _on_raised(raised: bool) -> void:
	var at := player.global_position
	var in_bedroom := at.x > 9.2 and at.x < 12.0 and at.z > 4.2 and at.z < 8.2 and at.y > 5.5 and at.y < 8.5
	# (Not while the figure is standing in 307's bedroom for his unreviewed tape.)
	var free := has(&"footage_reviewed_307") or not has(&"entered_307")
	if raised and in_bedroom and not _figure_shown and free:
		_figure_shown = true
		var spot := mark(&"PrintsFigure").global_position
		apparition.seen_by(Occupant.Seen.LENS)
		apparition.appear(spot, at)
		flag(&"footprint_figure_seen")
	elif not raised and _figure_shown and apparition.visible and apparition.seen == Occupant.Seen.LENS:
		apparition.vanish()
		apparition.seen_by(Occupant.Seen.EVERYONE)
