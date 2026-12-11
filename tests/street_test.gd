extends TestSuite
## Scene 0 street (greybox): spawn, boundaries, collision alignment,
## z-fighting, kerbs, the loop round the block and the walk into the existing
## building entrance. The prologue (stroll, message) has its own test.
##
##   Godot_console.exe --headless --path . res://tests/street_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const ROAD_Y := -0.15
## Intended recesses in a boundary (shop shutters sit 0.25 m back) may take a
## probe this far past the boundary line; a real gap lets it fly 10+ m.
const ALCOVE := 0.3
## Boundary probe: a capsule a little slimmer than the player (0.3 m radius),
## standing 6 cm above the pavement, so a gap the player could squeeze
## through (or a barrier low enough to step over) is one the probe finds; the
## 12 cm gaps between gate bars are not. It must START clear of everything:
## a cast that starts inside a solid ignores that whole solid.
const PROBE_RADIUS := 0.25
const PROBE_HEIGHT := 1.6
const PROBE_Y := 0.06 + PROBE_HEIGHT / 2.0
const GATE_X := -42.06       # west side of the colony gates' bars
const BARRICADE_X := 62.05   # east side of the barricade plates

var _level: Node3D
var _player: Player
var _space: PhysicsDirectSpaceState3D
var _probe := CapsuleShape3D.new()


func _ready() -> void:
	Engine.time_scale = 3.0
	_probe.radius = PROBE_RADIUS
	_probe.height = PROBE_HEIGHT
	_level = LEVEL.instantiate()
	(_level.get_node("Arrival") as Arrival).autostart = false  # tested in prologue_test
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(6)
	_space = _level.get_world_3d().direct_space_state

	section("Spawn")
	_test_spawn()
	section("Collision and surfaces")
	_test_audits()
	section("Boundaries")
	_test_boundary_scan()
	await _test_boundary_walks()
	section("Kerbs")
	await _test_kerbs()
	section("Night sky and sounds")
	await _test_sky_and_ambience()
	await _test_night_sounds()
	section("Drizzle and lightning")
	await _test_storm()
	section("Props and lighting")
	await _test_props()
	section("Round the block and into the building")
	await _test_route()
	section("Maya's windows")
	_test_maya_windows()
	section("Signs and trees")
	_test_signs_are_paint()
	_test_tree_wind()
	section("Street dogs")
	await _test_street_dogs()
	section("The spooky night (wet ground, mist, failing lamps)")
	await _test_spooky_night()
	section("Street doors and shutters, building edges")
	_test_thresholds_and_edges()
	finish()


## Owner, 4 Dec 2026: "below the doors of the building and the shutters there
## are gaps that show the void" and "the building edges are too sharp ... they
## look slightly blocky". Every street door and shop shutter has a floor across
## its recess (a kota stone threshold or step, 4 cm; tools/blender/
## build_facade_kit.py): rays straight down near each corner of the recess land
## on it, never past it. The blocks' open corners are rounded and their floor
## levels banded (tools/greybox/gen_street.py soften_blocks; PROPOSED).
func _test_thresholds_and_edges() -> void:
	var checked := 0
	var open := []
	for bay: Node in _level.find_children("*", "Node3D", true, false):
		var path := bay.scene_file_path
		if not path.begins_with("res://assets/models/facade/") or not (path.ends_with("_Door.glb") or path.ends_with("_Shop.glb")):
			continue
		var xform := (bay as Node3D).global_transform
		# Opening across the bay (Blender X), recess depth (Blender Y = Godot -Z).
		var across: Array[float] = [1.0, 2.0]
		if path.ends_with("_Shop.glb"):
			across = [0.3, 2.7]
		for x: float in across:
			for depth: float in [0.02, 0.18]:
				var from := xform * Vector3(x, 1.0, -depth)
				var hit := _ray_hit(from, from + Vector3.DOWN * 3.0)
				var y: float = hit.position.y if hit else -INF
				if absf(y - xform.origin.y - 0.04) > 0.005:
					open.append("%s (%.2f, %.2f): %.3f" % [bay.name, x, depth, y - xform.origin.y])
				checked += 1
	check(checked >= 200 and open.is_empty(),
		"every street door and shutter recess has a floor 4 cm up (%d rays, none into the void)" % checked,
		"; ".join(open.slice(0, 4)))
	var rounds := _level.find_children("CornerRound*", "CSGCylinder3D", true, false)
	var bands := _level.find_children("Band*", "CSGBox3D", true, false)
	var copings := _level.find_children("Coping*", "CSGBox3D", true, false)
	check(rounds.size() >= 30 and rounds.all(func(c: Node) -> bool: return (c as CSGCylinder3D).smooth_faces),
		"open block corners are rounded (%d), smooth-shaded" % rounds.size())
	check(bands.size() >= 100 and copings.size() >= 30,
		"street faces have floor bands (%d) and every roof a coping (%d)" % [bands.size(), copings.size()])


## The outdoor look (owner, 4 Dec 2026: "enhance the graphics for the outside
## environment and make the vibe more spooky"; all PROPOSED): roads and
## pavements wet after rain, with standing water only on the ground; low mist
## over the roads and the yard, never inside Maya's building; the sky fogged
## like the distance (no dark slab above a fogged roofline); screen-space
## reflections for the puddles; one lamp failing and one dead, the rest steady.
func _test_spooky_night() -> void:
	var wet: PackedStringArray = []
	for name: String in ["road_asphalt", "pavement_pavers"]:
		var m := load("res://assets/materials/kit/%s.tres" % name) as ShaderMaterial
		var is_wet := m != null and m.shader.resource_path.ends_with("wet_ground.gdshader")
		is_wet = is_wet and float(m.get_shader_parameter(&"dampness")) > 0.0 and float(m.get_shader_parameter(&"puddles")) > 0.0
		is_wet = is_wet and m.get_shader_parameter(&"albedo_texture") != null and m.get_shader_parameter(&"normal_texture") != null
		if is_wet:
			wet.append(name)
	check(wet.size() == 2, "the road and the pavements are wet after rain, with puddles (wet_ground: %s)" % ", ".join(wet))
	var env := (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(env.ssr_enabled, "screen-space reflections are on, so the puddles mirror the lamps and the windows")
	# Owner, 5 Dec 2026: "its raining but i do not see any clouds in the sky".
	# The fog covered the sky (sky affect 0.55 / 0.7 hid the clouds); now the
	# Environment fogs it lightly and the sky's own haze, the fog's colour,
	# fills the low sky, so a far roofline still melts into the night.
	var night := env.sky.sky_material as ShaderMaterial
	var haze := float(night.get_shader_parameter(&"haze_strength"))
	var haze_height := float(night.get_shader_parameter(&"haze_height"))
	check(env.volumetric_fog_sky_affect <= 0.35 and env.fog_sky_affect <= 0.35 and haze >= 0.6 and haze_height >= 0.15,
		"the clouds overhead show through the fog (sky fogged %.2f / %.2f); low down the sky's haze (%.2f) keeps far rooflines in the mist"
		% [env.volumetric_fog_sky_affect, env.fog_sky_affect, haze])

	var mist := _level.get_node("Street/Mist").get_children()
	var weather := _level.get_node("NightWeather") as NightWeather
	var bad_mist: PackedStringArray = []
	for v: FogVolume in mist:
		var box := AABB(v.global_position - v.size / 2.0, v.size)
		var shader := (v.material as ShaderMaterial).shader if v.material is ShaderMaterial else null
		var inside := false                                 # any of nine points across it in the building
		for x: float in [box.position.x + 0.5, box.get_center().x, box.end.x - 0.5]:
			for z: float in [box.position.z + 0.5, box.get_center().z, box.end.z - 0.5]:
				inside = inside or weather.is_indoors(Vector3(x, 1.0, z))
		if shader == null or not shader.resource_path.ends_with("ground_mist.gdshader") or box.end.y > 3.0 or inside:
			bad_mist.append(String(v.name))
	check(mist.size() >= 5 and bad_mist.is_empty(),
		"%d banks of low mist (no higher than 3 m) over the roads, the lanes and the yard, none inside the building" % mist.size(),
		", ".join(bad_mist))

	var lamps := _level.get_node("Street/Lights").get_children().filter(func(l: Node) -> bool: return l is StreetLamp)
	var failing := lamps.filter(func(l: StreetLamp) -> bool: return l.fault == StreetLamp.Fault.FAILING)
	var dead := lamps.filter(func(l: StreetLamp) -> bool: return l.fault == StreetLamp.Fault.DEAD)
	check(failing.size() == 1 and dead.size() == 1 and (failing[0] as StreetLamp).lamp_head != null and (dead[0] as StreetLamp).lamp_head != null,
		"one street lamp is failing and one is dead, each with its lamp head (%d, %d)" % [failing.size(), dead.size()])
	if dead.size() == 1:
		var d := dead[0] as StreetLamp
		var lens := _lens_material(d.lamp_head)
		check(not d.is_lit() and lens != null and lens.resource_name == &"lamp_off_glass",
			"the dead lamp gives no light and its lens is dark glass")
	if failing.size() == 1:
		var f := failing[0] as StreetLamp
		var states := {}
		var lens_followed := true
		for i in 600:                                         # 10 s at 60 frames per second
			await get_tree().physics_frame
			states[f.is_lit()] = true
			var lens := _lens_material(f.lamp_head) as StandardMaterial3D
			lens_followed = lens_followed and lens != null and (lens.emission_energy_multiplier > 0.0) == f.is_lit()
		check(states.size() == 2 and lens_followed,
			"the failing lamp goes out and comes back within 10 s, its lens going dark with it")
	var steady := _level.get_node("Street/Lights").get_children().filter(
		func(l: Node) -> bool: return l is OmniLight3D and not l is StreetLamp and (l as Light3D).visible)
	check(steady.size() >= 25, "the other %d lamps burn steady" % steady.size())


## The material the lamp head's lens is drawn with (its override, if any).
func _lens_material(head: Node3D) -> Material:
	for mesh: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var own := mesh.mesh.surface_get_material(i)
			if own and own.resource_name == StreetLamp.LENS_MATERIAL:
				return mesh.get_surface_override_material(i) if mesh.get_surface_override_material(i) else own
	return null


## Street dogs (owner, 3 Dec 2026: "2-3 streetdogs playing around somewhere in
## the streets and barking"; props/dog/street_dog.gd). With the player out of
## the way they get on with their night: they move about, stay in their patch
## of road and on the ground, and bark. Walk up to one and it barks at you or
## backs off. They never collide, so they can't block a route.
func _test_street_dogs() -> void:
	var dogs: Array[StreetDog] = []
	for node in get_tree().get_nodes_in_group(StreetDog.GROUP):
		dogs.append(node as StreetDog)
	check(dogs.size() == 3, "three street dogs: a pair on the main road, one on the back road (%d)" % dogs.size())
	if dogs.size() != 3:
		return
	var anim := dogs[0].find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var cycles: Array[StringName] = [&"Idle", &"Walk", &"Trot", &"Run", &"Sit", &"Play"]
	check(cycles.all(func(n: StringName) -> bool: return anim.has_animation(n) and anim.get_animation(n).loop_mode == Animation.LOOP_LINEAR)
		and anim.has_animation(&"Bark") and anim.get_animation(&"Bark").loop_mode == Animation.LOOP_NONE,
		"a dog stands, walks, trots, runs, sits, play-bows (looping) and barks")
	check(dogs.all(func(d: StreetDog) -> bool: return d.find_children("*", "CollisionObject3D", true, false).is_empty()),
		"the dogs never collide, so they can't block the way")
	teleport(_player, Vector3(4.0, 0.02, 5.0), 0.0)                 # in Maya's lobby, out of their way
	var barks_before := 0
	for d in dogs:
		barks_before += d.barks_done
	var start: Array[Vector3] = []
	var travelled: Array[float] = []
	for d in dogs:
		start.append(d.global_position)
		travelled.append(0.0)
	var strays: PackedStringArray = []
	# They keep out of each other's bodies (owner, 3 Dec 2026: "the dogs were
	# going through each other"): measured every physics frame, so a pass
	# through between two samples can't hide.
	var closest := [INF, ""]
	var watch := func() -> void:
		for k in dogs.size():
			for m in range(k + 1, dogs.size()):
				var gap := dogs[k].body_gap(dogs[m])
				if gap < closest[0]:
					closest[0] = gap
					closest[1] = "%s / %s" % [dogs[k].name, dogs[m].name]
	get_tree().physics_frame.connect(watch)
	for i in 40:
		await seconds(1.0)
		for k in dogs.size():
			var d := dogs[k]
			var p := d.global_position
			travelled[k] = maxf(travelled[k], Vector2(p.x - start[k].x, p.z - start[k].z).length())
			var a := d.roam_area
			if p.x < a.position.x - 0.05 or p.x > a.end.x + 0.05 or p.z < a.position.z - 0.05 or p.z > a.end.z + 0.05:
				strays.append("%s at (%.1f, %.1f)" % [d.name, p.x, p.z])
	var barks := -barks_before
	for d in dogs:
		barks += d.barks_done
	check(travelled.all(func(t: float) -> bool: return t > 1.0),
		"in 40 s each dog gets about (furthest from its start: %s m)" % [", ".join(travelled.map(func(t: float) -> String: return "%.1f" % t))])
	get_tree().physics_frame.disconnect(watch)
	check(strays.is_empty(), "each keeps to its patch of road", ", ".join(strays.slice(0, 4)))
	check(closest[0] > -0.01, "no dog walks through another (closest: %.2f m between %s)" % [closest[0], closest[1]])
	var off_ground: PackedStringArray = []
	for d in dogs:
		var ground := _ray(d.global_position + Vector3.UP * 0.8, d.global_position + Vector3.DOWN * 1.2).y
		if absf(d.global_position.y - ground) > 0.06:
			off_ground.append("%s %.2f m off" % [d.name, d.global_position.y - ground])
	check(off_ground.is_empty(), "their feet are on the road", ", ".join(off_ground))
	# Owner, 11 Dec 2026: barks "played in selective situations" ("only when it
	# matters"): with nobody near they keep quiet; no barking at nothing.
	check(barks == 0, "with nobody near, the dogs keep quiet: no barking at nothing (%d barks in 40 s)" % barks)
	# Howling (owner, 4 Dec 2026: "dog howling sounds too with the dogs but not too frequent").
	var howl := anim.get_animation(&"Howl") if anim.has_animation(&"Howl") else null
	check(howl != null and howl.loop_mode == Animation.LOOP_NONE and absf(howl.length - 4.0) < 0.1,
		"a dog can sit and howl, muzzle to the sky (a 4 s animation, played once)")
	var howler: StreetDog = null
	for i in 60:                           # one settles (not barking, playing or chasing) within 30 s
		for d in dogs:
			if d.can_howl():
				howler = d
		if howler:
			break
		await seconds(0.5)
	check(howler != null, "with the player far away, a settled dog may howl")
	if howler:
		var dog_anim := howler.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var voice := howler.get_node("Voice") as AudioStreamPlayer3D
		howler.howl()
		await frames(2)
		check(howler.state == StreetDog.State.HOWL and dog_anim.current_animation == &"Howl" and voice.playing
			and howler.howls.has(voice.stream), "%s howls: the Howl animation and a howl" % howler.name)
		await seconds(4.6)
		check(howler.state != StreetDog.State.HOWL, "then it goes back to its night (%s)" % StreetDog.State.keys()[howler.state])
	# Come within 6 m of the back-road dog: it stops, watches and growls.
	var lone := dogs.filter(func(d: StreetDog) -> bool: return d.buddy == null)[0] as StreetDog
	var watch_from := Vector3.INF
	for k in 16:
		var dir := Vector3(cos(k * TAU / 16.0), 0.0, sin(k * TAU / 16.0))
		var spot := lone.global_position + dir * 5.0
		var eye := lone.global_position + Vector3.UP * 0.8
		if _ray_hit(eye, spot + Vector3.UP * 0.8).is_empty() and not _ray_hit(spot + Vector3.UP * 1.0, spot + Vector3.DOWN * 1.0).is_empty():
			watch_from = _ray(spot + Vector3.UP * 1.0, spot + Vector3.DOWN * 1.0) + Vector3.UP * 0.05
			break
	var growls_before := lone.growls_done
	if watch_from.is_finite():
		lone.call(&"_rest", 30.0)
		teleport(_player, watch_from, 0.0)
		var growl_voice := lone.get_node("Voice") as AudioStreamPlayer3D
		var heard := false
		for i in 30:
			await frames(2)
			if lone.growls_done > growls_before:
				heard = growl_voice.playing and lone.growls.has(growl_voice.stream)
				break
		check(lone.growls_done > growls_before and heard and lone.state == StreetDog.State.WATCH,
			"come within 6 m of a dog and it stops, watches you and growls, low (%d growls, %s)"
			% [lone.growls_done - growls_before, StreetDog.State.keys()[lone.state]])
	else:
		check(false, "a clear spot 5 m from the back-road dog to walk up from")
	# Walk up to it: it barks at you or backs off.
	var lone_barks := lone.barks_done
	var near := lone.global_position + Vector3(1.4, 0.2, 0.0)
	teleport(_player, near, 0.0)
	await seconds(5.0)
	var gap := Vector2(lone.global_position.x - _player.global_position.x, lone.global_position.z - _player.global_position.z).length()
	check(lone.barks_done > lone_barks or gap > 2.5,
		"walk up to a dog and it barks at you or backs off (%d barks, %.1f m away)" % [lone.barks_done - lone_barks, gap])
	# Turning on the spot swings the whole body round: a dog turning to bark at
	# something past the dog beside it must not swing into it (the roaming
	# check above caught one doing so, -0.22 m, on 4 Dec 2026).
	var a := dogs.filter(func(d: StreetDog) -> bool: return d.buddy != null)[0] as StreetDog
	var b := a.buddy
	var mid := a.roam_area.get_center()
	a.global_position = Vector3(mid.x, a.global_position.y, mid.z)
	a.rotation.y = 0.0
	b.global_position = a.global_position + Vector3(0.36, 0.0, 0.0)  # side by side, 6 cm apart
	b.rotation.y = 0.0
	a.call(&"_rest", 60.0)
	b.call(&"_rest", 60.0)
	a.bark_at(a.global_position + Vector3(4.0, 0.0, 0.0), 2)        # past b, to the east
	var tightest := INF
	for i in 60:
		await frames(1)
		tightest = minf(tightest, a.body_gap(b))
	check(tightest > -0.01, "a dog turning on the spot to bark past another doesn't swing into it (closest %.2f m)" % tightest)


## Every sign in the street is painted lettering, as bright as the lamp or torch
## on it (owner, 3 Dec 2026: the signs glowed; "it does not look natural"). An
## unshaded Label3D draws at full brightness in the dark, and its default
## outline makes it read as on-screen text.
func _test_signs_are_paint() -> void:
	var labels := _level.get_node("Street").find_children("*", "Label3D", true, false)
	var glowing: PackedStringArray = []
	for label: Label3D in labels:
		if not label.shaded or label.double_sided or label.outline_size > 0:
			glowing.append(String(label.name))
	check(labels.size() >= 30 and glowing.is_empty(),
		"every street sign is paint, lit only by the lamps and torch on it (%d signs: shaded, one-sided, no outline)"
		% labels.size(), ", ".join(glowing.slice(0, 6)))


## The yard trees move in a breeze (owner, 3 Dec 2026). The bending happens on
## the GPU (assets/shaders/tree_wind.gdshaderinc), so this checks how it is set
## up; tests/trees_signs_captures.tscn measures the motion in renders.
func _test_tree_wind() -> void:
	var foliage := load("res://assets/shaders/tree_foliage.gdshader") as Shader
	var bark := load("res://assets/shaders/tree_bark.gdshader") as Shader
	var trees := _level.get_node("Street/Props").get_children().filter(
		func(n: Node) -> bool: return n.scene_file_path.ends_with("Tree_Jacaranda.glb"))
	var wrong: PackedStringArray = []
	var winds: Array = []
	var lowest := INF
	var wind_data := true
	for tree: Node3D in trees:
		for mesh: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
			var canopy := String(mesh.name).ends_with("_Canopy_Detail")
			var material := mesh.get_active_material(0) as ShaderMaterial
			if material == null or material.shader != (foliage if canopy else bark):
				wrong.append("%s/%s" % [tree.name, mesh.name])
				continue
			winds.append([material.get_shader_parameter(&"wind_strength"), material.get_shader_parameter(&"wind_direction"),
				material.get_shader_parameter(&"bend_start"), material.get_shader_parameter(&"bend_height"),
				material.get_shader_parameter(&"sway_amplitude"), material.get_shader_parameter(&"branch_amplitude")])
			if canopy:
				lowest = minf(lowest, (mesh.global_transform * mesh.get_aabb()).position.y - tree.global_position.y)
				wind_data = wind_data and (mesh.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
	check(trees.size() == 2 and wrong.is_empty() and winds.size() == 6,
		"both yard trees' leaves, branches and trunk are drawn with the wind shaders", ", ".join(wrong))
	var shared := not winds.is_empty() and winds.all(func(w: Array) -> bool: return w == winds[0])
	check(shared and winds[0][0] != null and float(winds[0][0]) > 0.0,
		"leaves, branches and trunk share one wind, so the leaves stay on their twigs (%s)" % (str(winds[0]) if winds else "none"))
	var start := float(winds[0][2]) if shared and winds[0][2] != null else 0.0
	check(start >= 2.2, "the wind bends nothing below %.1f m: the trunk the player can touch keeps matching its collision" % start)
	check(lowest >= 2.2, "no leaf card hangs below %.2f m (over the 2 m compound wall and the player's head)" % lowest)
	check(wind_data, "the leaf cards carry their flutter data (vertex colour) for the shader")


func _test_spawn() -> void:
	var start := _level.get_node("Street/PlayerStart") as Marker3D
	check(_player.global_position.distance_to(start.global_position) < 0.05,
		"player spawns at the stroll start on the back road (%s)" % _player.global_position)
	check(_player.is_on_floor() and absf(_player.global_position.y - ROAD_Y) < 0.02,
		"player stands on the back road surface (y %.3f)" % _player.global_position.y)
	var capsule := _player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.transform = capsule.global_transform
	query.exclude = [_player.get_rid()]
	check(_space.intersect_shape(query, 4).is_empty(), "spawn is clear of all geometry")
	check(is_equal_approx(_player.rotation.y, start.rotation.y) and absf(_player.rotation.y - PI / 2.0) < 0.01,
		"player faces west along the back road")


func _test_audits() -> void:
	var problems := CollisionAudit.run(_level.get_node("Street"))
	check(problems.is_empty(), "collision audit: street collision matches visuals", "; ".join(problems.slice(0, 4)))
	var fights := ZFightAudit.run(_level)
	check(fights.is_empty(), "no z-fighting in the street, beyond the gates/barricades, or where it meets the building",
		"; ".join(fights.slice(0, 4)))
	# Surfaces where they're drawn: roads -0.15, pavements level with the yard (0).
	var samples := {
		"main road": [Vector3(-10, 2, 19.7), ROAD_Y], "west lane road": [Vector3(-21, 2, 45), ROAD_Y],
		"east lane road": [Vector3(11, 2, 45), ROAD_Y], "back road": [Vector3(-5, 2, 61.2), ROAD_Y],
		"north pavement": [Vector3(20.25, 2, 15.0), 0.0], "south pavement": [Vector3(-10, 2, 24.2), 0.0],
		"west lane pavement": [Vector3(-23.5, 2, 45), 0.0], "east lane pavement": [Vector3(8.5, 2, 45), 0.0],
		"back road pavements": [Vector3(-5, 2, 58.7), 0.0], "back road south pavement": [Vector3(-5, 2, 63.7), 0.0],
		"pavement at the gate": [Vector3(3.25, 2, 14.6), 0.0], "yard behind the gate": [Vector3(3.5, 2, 13.5), 0.0],
		"road at the colony gate": [Vector3(-41.5, 2, 18.0), ROAD_Y],
		"road at the barricades": [Vector3(61.5, 2, 18.0), ROAD_Y],
		"back road at the colony gate": [Vector3(-41.5, 2, 61.2), ROAD_Y],
		"back road at the barricades": [Vector3(61.5, 2, 61.2), ROAD_Y],
	}
	var bad := []
	var not_kit := []
	var ground := _level.get_node("Street/Ground")
	for name: String in samples:
		var hit := _ray_hit(samples[name][0], samples[name][0] + Vector3.DOWN * 5)
		var y: float = hit.position.y if hit else -INF
		if absf(y - float(samples[name][1])) > 0.005:
			bad.append("%s at %.3f" % [name, y])
		if not name.contains("yard") and (not hit or not ground.is_ancestor_of(hit.collider as Node)):
			not_kit.append(name)
	check(bad.is_empty(), "roads, pavements and the gate threshold are at their drawn heights", str(bad))
	check(not_kit.is_empty(), "every road and pavement you stand on is a Blender street kit piece", str(not_kit))
	var pieces := ground.get_child_count()
	check(pieces > 300, "the street is laid with the kit (%d pieces)" % pieces)
	var covers := _level.find_children("*Manhole_Detail", "MeshInstance3D", true, false)
	check(covers.size() == 3 and covers.all(func(c: Node) -> bool: return c.is_in_group(&"visual_only")),
		"manhole covers (%d) are tagged visual-only (5 mm details on the road's collision)" % covers.size())
	var distant := _level.get_node("Street/Geometry/Distant") as CSGShape3D
	check(not distant.use_collision and distant.is_in_group(&"no_collision"),
		"scenery beyond the gates and barricades is drawn only (no collision to bake)")


## Sweeps a player-sized probe outward from inside the playable area every
## 0.5 m along every boundary (0.25 m across the gates and barricades): each
## must stop at a visible boundary. Openings that are meant to be used (Maya's
## gate, the lane mouths on both roads) are skipped.
func _test_boundary_scan() -> void:
	var leaks := []
	var sweeps := 0
	var y := PROBE_Y
	var x := -41.5
	while x <= 61.5:
		var lane_mouth := (x > -24.3 and x < -17.7) or (x > 7.7 and x < 14.3)
		var checks := [
			["main road, north side", x < 2.5 or x > 4.5, Vector3(x, y, 19.7), Vector3(x, y, 0), 2, 14.0 - ALCOVE, -1],
			["main road, south side", not lane_mouth, Vector3(x, y, 19.7), Vector3(x, y, 40), 2, 25.2 + ALCOVE, 1],
			["back road, north side", not lane_mouth, Vector3(x, y, 61.2), Vector3(x, y, 40), 2, 58.2 - ALCOVE, -1],
			["back road, south side", true, Vector3(x, y, 61.2), Vector3(x, y, 80), 2, 64.2 + ALCOVE, 1],
		]
		for c: Array in checks:
			if c[1]:
				sweeps += 1
				if _leaks(c):
					leaks.append("%s at x %.2f" % [c[0], x])
		x += 0.5
	for road: Array in [["main road", 14.5, 24.9], ["back road", 58.5, 63.9]]:
		var z: float = road[1]
		while z <= road[2]:
			sweeps += 2
			if _sweep(Vector3(-38, y, z), Vector3(-50, y, z)).x < GATE_X - ALCOVE:
				leaks.append("colony gate, %s, at z %.2f" % [road[0], z])
			if _sweep(Vector3(58, y, z), Vector3(70, y, z)).x > BARRICADE_X + ALCOVE:
				leaks.append("barricades, %s, at z %.2f" % [road[0], z])
			z += 0.25
	# Maya's yard: the strips beside her building must be closed too.
	for side: Array in [["west", -5.65, -0.55], ["east", 27.55, 32.65]]:
		var yx: float = side[1]
		while yx <= float(side[2]) + 0.001:
			sweeps += 1
			if _sweep(Vector3(yx, y, 11.0), Vector3(yx, y, -10.0)).z < 8.4 - ALCOVE:
				leaks.append("Maya's yard, %s side at x %.2f" % [side[0], yx])
			yx += 0.5
	var z := 25.6
	while z <= 57.9:
		for c: Array in [["west lane, west side", Vector3(-21, y, z), Vector3(-32, y, z), 0, -24.0 - ALCOVE, -1],
				["west lane, east side", Vector3(-21, y, z), Vector3(-10, y, z), 0, -18.0 + ALCOVE, 1],
				["east lane, west side", Vector3(11, y, z), Vector3(0, y, z), 0, 8.0 - ALCOVE, -1],
				["east lane, east side", Vector3(11, y, z), Vector3(22, y, z), 0, 14.0 + ALCOVE, 1]]:
			sweeps += 1
			if _leaks([c[0], true, c[1], c[2], c[3], c[4], c[5]]):
				leaks.append("%s at z %.2f" % [c[0], z])
		z += 0.5
	check(leaks.is_empty(), "boundary is closed: %d player-sized sweeps, none get more than %.1f m past it" % [sweeps, ALCOVE],
		"leaks: %s" % [leaks.slice(0, 8)])


## [label, enabled, from, to, axis, limit, sign]: did the probe get past the limit?
func _leaks(c: Array) -> bool:
	var stop := _sweep(c[2], c[3])
	var axis: int = c[4]
	var limit: float = c[5]
	return stop[axis] * float(c[6]) > limit * float(c[6])


func _test_boundary_walks() -> void:
	var cases := [
		["colony gate (road)", Vector3(-38, ROAD_Y + 0.02, 18.0), PI / 2.0, 0, -42.0 + 0.3, -1],
		["colony gate (north pavement)", Vector3(-38, 0.02, 15.2), PI / 2.0, 0, -42.0 + 0.3, -1],
		["roadworks barricades (road)", Vector3(58, ROAD_Y + 0.02, 18.0), -PI / 2.0, 0, 62.0 - 0.3, 1],
		["roadworks barricades (south pavement)", Vector3(58, 0.02, 24.2), -PI / 2.0, 0, 62.0 - 0.3, 1],
		["colony gate (back road)", Vector3(-38, ROAD_Y + 0.02, 61.2), PI / 2.0, 0, -42.0 + 0.3, -1],
		["barricades (back road)", Vector3(58, ROAD_Y + 0.02, 61.6), -PI / 2.0, 0, 62.0 - 0.3, 1],
		["back road, south facade", Vector3(-18, ROAD_Y + 0.02, 61.2), PI, 2, 64.2 - 0.3, 1],
		["neighbour's compound wall", Vector3(-15, 0.02, 15.5), 0.0, 2, 14.2 + 0.3, -1],
	]
	for c: Array in cases:
		teleport(_player, c[1], c[2])
		await frames(3)
		Input.action_press(&"move_forward")
		await seconds(2.5)
		Input.action_release(&"move_forward")
		await frames(3)
		var axis: int = c[3]
		var value := _player.global_position[axis]
		var limit: float = c[4]
		var sign: int = c[5]
		check(value * sign <= limit * sign + 0.02, "%s stops the player (%.2f, limit %.2f)" % [c[0], value, limit])


func _test_kerbs() -> void:
	teleport(_player, Vector3(20, ROAD_Y + 0.02, 19.0), 0.0)
	await frames(3)
	await walk_to(_player, Vector3(20, 0, 15.0), "main road -> north pavement (up the kerb)")
	check(absf(_player.global_position.y) < 0.02, "on the pavement at pavement height (y %.3f)" % _player.global_position.y)
	await walk_to(_player, Vector3(20, ROAD_Y, 19.0), "north pavement -> main road (down the kerb)")
	for lane: Array in [["east lane", 11.0, 8.5, 13.5], ["west lane", -21.0, -23.5, -18.5]]:
		teleport(_player, Vector3(lane[1], ROAD_Y + 0.02, 45), 0.0)
		await frames(3)
		await walk_to(_player, Vector3(lane[2], 0, 45), "%s road -> west pavement" % lane[0])
		await walk_to(_player, Vector3(lane[1], ROAD_Y, 45), "%s west pavement -> road" % lane[0])
		await walk_to(_player, Vector3(lane[3], 0, 45), "%s road -> east pavement (1 m wide)" % lane[0])
	teleport(_player, Vector3(-3, ROAD_Y + 0.02, 61.2), 0.0)
	await frames(3)
	await walk_to(_player, Vector3(-3, 0, 58.7), "back road -> north pavement")
	await walk_to(_player, Vector3(-3, ROAD_Y, 61.2), "north pavement -> back road")
	await walk_to(_player, Vector3(-3, 0, 63.7), "back road -> south pavement")
	# Outer corners at the lane mouths: straight over the corner, diagonally.
	teleport(_player, Vector3(-20.5, ROAD_Y + 0.02, 21.5), 0.0)
	await frames(3)
	await walk_to(_player, Vector3(-24.5, 0, 24.7), "main road -> corner kerb at the west lane mouth (diagonal)")
	await walk_to(_player, Vector3(-20.5, ROAD_Y, 21.5), "corner kerb -> main road (diagonal)")
	teleport(_player, Vector3(-21, ROAD_Y + 0.02, 61.2), 0.0)
	await frames(3)
	await walk_to(_player, Vector3(-17.5, 0, 58.6), "back road -> corner kerb at the west lane (diagonal)")
	section("Street kit details")
	teleport(_player, Vector3(8, ROAD_Y + 0.02, 19.7), -PI / 2.0)
	await frames(3)
	var low := INF
	var high := -INF
	Input.action_press(&"move_forward")
	while _player.global_position.x < 16.0:
		await get_tree().physics_frame
		_player.rotation.y = -PI / 2.0
		low = minf(low, _player.global_position.y)
		high = maxf(high, _player.global_position.y)
	Input.action_release(&"move_forward")
	check(absf(low - ROAD_Y) < 0.01 and absf(high - ROAD_Y) < 0.01,
		"walking over the manhole cover stays on the road surface (y %.3f..%.3f)" % [low, high])
	teleport(_player, Vector3(-4, 0.02, 15.2), -PI / 2.0)
	await frames(3)
	await walk_to(_player, Vector3(30, 0, 15.2), "along the drain-cover slabs by Maya's compound (joints don't snag)")
	check(absf(_player.global_position.y) < 0.01, "still at pavement height after the drain slabs (y %.3f)" % _player.global_position.y)
	var board := _level.get_node("Street/Signs/MayaNameBoard") as Label3D
	check(board.text.replace("\n", " ") == "SHANTI NIWAS APARTMENTS"
		and board.global_position.distance_to(Vector3(3.5, 1.4, 14.2)) < 4.0,
		"Maya's building is named on a board beside its gate, matching Puja's location pin")
	section("Facade kit")
	var facades := _level.get_node("Street/Facades")
	var kinds := {}
	for bay in facades.get_children():
		var scene_file := bay.scene_file_path.get_file().get_basename()        # Facade_<Colour>_<Kind>
		var kind := scene_file.split("_", true, 2)[2] if scene_file.begins_with("Facade_") else "?"
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	check(facades.get_child_count() > 400 and kinds.has_all(["Window", "Window_Lit", "Balcony", "Door", "Shop", "Plain"]),
		"street frontages are faced with the Blender facade kit (%d bays: %s)" % [facades.get_child_count(), kinds])
	# A ground-floor window: the grill at the front of the recess stops you, not the glass behind it.
	var window := facades.get_node("WestBlock1_n0_0") as Node3D
	var centre := window.global_transform * Vector3(1.5, 0, 0)
	teleport(_player, Vector3(centre.x, 0.02, 24.0), PI)
	await frames(3)
	Input.action_press(&"move_forward")
	await seconds(2.0)
	Input.action_release(&"move_forward")
	check(_player.global_position.z < 25.2 - 0.25 and _player.global_position.z > 24.8,
		"walking into a ground-floor window stops at its grill (z %.3f; facade 25.2, glass 25.34)" % _player.global_position.z)


## The whole loop with real input: back road -> west lane -> main road past
## Maya's building -> east lane -> back road, then through the gate into the
## lobby. Arrival must wait for the message to be read.
func _test_route() -> void:
	var arrival := _level.get_node("Street/Triggers/Arrival") as StoryTrigger
	var fired_at: Array[Vector3] = []
	arrival.fired.connect(func() -> void: fired_at.append(_player.global_position))
	teleport(_player, Vector3(11, ROAD_Y + 0.02, 19.7), 0.0)
	await frames(6)
	check(not arrival.has_fired, "arrival does not fire before Puja's message is read")
	var start := (_level.get_node("Street/PlayerStart") as Marker3D)
	teleport(_player, start.global_position + Vector3(0, 0.02, 0), start.rotation.y)
	await frames(3)
	GameState.set_flag(StoryFlags.MESSAGE_READ)
	await walk_to(_player, Vector3(-21, ROAD_Y, 61.2), "west along the back road")
	await walk_to(_player, Vector3(-21, ROAD_Y, 27.0), "north up the west lane")
	await walk_to(_player, Vector3(-21, ROAD_Y, 19.7), "out onto the main road")
	await walk_to(_player, Vector3(11, ROAD_Y, 19.7), "east along the main road, past Maya's building")
	check(fired_at.size() == 1 and fired_at[0].x > -6.5 and fired_at[0].x < 33.5,
		"arrival lines fire once, in front of Maya's building (%s)" % [fired_at])
	check(GameState.objective == "Find apartment 307", "arrival sets the objective: find apartment 307")
	await walk_to(_player, Vector3(11, ROAD_Y, 61.2), "south down the east lane to the back road")
	await walk_to(_player, Vector3(-5, ROAD_Y, 61.2), "back to the start: the block is a loop")
	await walk_to(_player, Vector3(11, ROAD_Y, 61.2), "back along the back road")
	await walk_to(_player, Vector3(11, ROAD_Y, 20.5), "up the east lane")
	await walk_to(_player, Vector3(4.5, 0, 15.0), "cross the road to the north pavement")
	await walk_to(_player, Vector3(3.5, 0, 12.5), "through the compound gate into the existing yard")
	await walk_to(_player, Vector3(4.0, 0, 7.0), "into the lobby (existing building)")


func _test_sky_and_ambience() -> void:
	var env := (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky_shader := ((env.sky.sky_material as ShaderMaterial).shader if env.sky and env.sky.sky_material is ShaderMaterial else null)
	check(env.background_mode == Environment.BG_SKY and sky_shader and sky_shader.resource_path.ends_with("night_sky.gdshader"),
		"the sky is the night sky (the moon, clouds, the city's glow)")
	var moon := (_level.get_node("Moonlight") as DirectionalLight3D).global_basis.z    # direction to the moon
	var elevation := rad_to_deg(asin(moon.y))
	check(moon.z < -0.8 and elevation > 25.0 and elevation < 35.0,
		"the moon is in the north, %.0f degrees up (where its light comes from)" % elevation)
	var from := Vector3(11, 1.6, 44)
	check(_ray_hit(from, from + moon * 300.0).is_empty(), "looking up the east lane, the moon is in view above Maya's building")

	var ambience := _level.get_node("NightAmbience") as NightAmbience
	var bed := ambience.get_node("Bed") as AudioStreamPlayer
	check(bed.playing and (bed.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD and bed.bus == &"Ambience",
		"the night bed (the city's hum) plays as a seamless loop")
	var crickets := _level.get_node("Street/Crickets").get_children().filter(
		func(c: Node) -> bool: return c is AudioStreamPlayer3D and (c as AudioStreamPlayer3D).playing)
	check(crickets.size() >= 8, "%d crickets you can locate are chirping around the street" % crickets.size())
	check(not ambience.has_node("Horn") and not ambience.has_method(&"play_horn"),
		"no car horns in the night (owner, 11 Dec 2026: they made no sense)")
	var lowpass := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Ambience"), 0) as AudioEffectLowPassFilter
	var weather := _level.get_node("NightWeather") as NightWeather
	teleport(_player, Vector3(4.0, 0.02, 5.0), 0.0)                  # Maya's lobby
	await seconds(2.0)
	check(ambience.is_indoors and lowpass.cutoff_hz < 1000.0 and bed.volume_db < ambience.outdoor_volume_db - 8.0,
		"inside Maya's building the night outside is quieter and muffled (%.0f Hz, %.1f dB)" % [lowpass.cutoff_hz, bed.volume_db])
	var rain := ambience.get_node("Rain") as AudioStreamPlayer
	var rain_heavy := ambience.get_node("RainHeavy") as AudioStreamPlayer
	check(rain.volume_db < ambience.rain_volume_db - 8.0 and rain_heavy.volume_db < ambience.rain_heavy_volume_db - 8.0,
		"inside, the rain is a muffled patter on the windows (light rain %.1f dB, outside %.1f dB; heavy rain %.1f, outside %.1f)"
		% [rain.volume_db, ambience.rain_volume_db, rain_heavy.volume_db, ambience.rain_heavy_volume_db])
	check(is_equal_approx(env.fog_density, weather.indoor_fog_density) and is_zero_approx(env.fog_height_density - weather.indoor_height_density),
		"inside the building the fog thins out: corridors are not misty (distance fog %.3f)" % env.fog_density)
	# Room redesign (owner approved 12 Dec 2026): indoors the volumetric fog's
	# froxels are spread over the rooms' depth, not the street's.
	check(is_equal_approx(env.volumetric_fog_length, weather.indoor_fog_length)
		and weather.indoor_fog_length >= 24.0 and weather.indoor_fog_length <= 32.0,
		"inside, the volumetric fog is worked out over %.0f m, not the street's %.0f: finer haze near the lens, same cost"
		% [env.volumetric_fog_length, weather.outdoor_fog_length])
	teleport(_player, Vector3(4.0, 0.02, 12.0), 0.0)                 # back out in the yard
	await seconds(2.0)
	check(not ambience.is_indoors and lowpass.cutoff_hz > 19000.0, "back outside it opens up again")
	check(is_equal_approx(env.fog_density, weather.outdoor_fog_density), "back outside the fog closes in again (%.3f)" % env.fog_density)
	check(is_equal_approx(env.volumetric_fog_length, weather.outdoor_fog_length) and weather.outdoor_fog_length >= 90.0,
		"and its volumetric fog reaches %.0f m down the street again" % env.volumetric_fog_length)
	_test_night_weather(env)


## Owner, 4 Dec 2026: "the cricket sounds are very frequent and too
## overwhelming we can add that like in intervals", "whooshing sounds of the
## wind", "dog howling sounds ... not too frequent". Ten minutes of the night
## ambience are stepped at once (NightAmbience.advance) and measured.
func _test_night_sounds() -> void:
	var ambience := _level.get_node("NightAmbience") as NightAmbience
	var chorus := ambience.get_node("Chorus") as AudioStreamPlayer
	var wind := ambience.get_node("Wind") as AudioStreamPlayer
	check(chorus.playing and (chorus.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and wind.playing and (wind.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and wind.stream.resource_path.ends_with("wind_howl_loop.wav"),
		"the cricket chorus and the wind (a CC0 recording) play as seamless loops")
	teleport(_player, Vector3(-5.0, 0.02, 61.2), 1.5708)              # the back road, outside
	await frames(3)
	ambience.set_process(false)
	var step := 0.25
	var quiet_run := 0.0
	var song_run := 0.0
	var longest_quiet := 0.0
	var longest_song := 0.0
	var singing_time := 0.0
	var wind_low := INF
	var wind_high := -INF
	var gusts_before := ambience.gusts_played
	var howls_before := ambience.howl_events
	var total := 600.0
	for i in int(total / step):
		ambience.advance(step)
		var level := ambience.chorus_level
		quiet_run = quiet_run + step if level <= NightAmbience.SILENT else 0.0
		song_run = song_run + step if level > 0.5 else 0.0
		longest_quiet = maxf(longest_quiet, quiet_run)
		longest_song = maxf(longest_song, song_run)
		singing_time += step if level > 0.5 else 0.0
		wind_low = minf(wind_low, ambience.wind_volume_db())
		wind_high = maxf(wind_high, ambience.wind_volume_db())
	var share := singing_time / total
	check(longest_quiet >= 10.0 and longest_song <= ambience.chorus_on_seconds.y + ambience.chorus_fade_in + 1.0
		and share > 0.2 and share < 0.65,
		"the crickets sing in bouts: %d%% of the time, never more than %.0f s at once, quiet spells up to %.0f s"
		% [roundi(share * 100.0), longest_song, longest_quiet])
	check(wind_high - wind_low > 8.0, "the wind swells with the trees' gusts (%.0f to %.0f dB)" % [wind_low, wind_high])
	var gusts := ambience.gusts_played - gusts_before
	check(gusts >= 8 and gusts <= 30, "a gust whooshes down the street now and then (%d in 10 min)" % gusts)
	var howls := ambience.howl_events - howls_before
	check(howls >= 3 and howls <= 8, "a dog howls every few minutes, not more (%d in 10 min)" % howls)
	ambience.play_distant_howl()
	var far_howl := ambience.get_node("Howl") as AudioStreamPlayer3D
	var away := far_howl.global_position.distance_to(_player.global_position)
	check(far_howl.playing and away > 44.0 and away < 75.0, "a far dog howls %.0f m away, beyond the houses" % away)
	# A cricket the player walks up to falls silent; it sings again after he's gone.
	var cricket := _level.get_node("Street/Crickets/Cricket6") as AudioStreamPlayer3D
	teleport(_player, cricket.global_position + Vector3(1.5, -0.13, 0.0), 0.0)
	await frames(3)
	for i in 12:
		ambience.advance(step)
	var hushed := ambience.cricket_level(cricket)
	teleport(_player, cricket.global_position + Vector3(25.0, -0.13, 0.0), 0.0)
	await frames(3)
	var sang_again := false
	for i in int(120.0 / step):
		ambience.advance(step)
		sang_again = sang_again or ambience.cricket_level(cricket) > 0.5
	check(is_zero_approx(hushed) and sang_again,
		"a cricket goes quiet when he comes close (%.2f) and sings again after he leaves" % hushed)
	ambience.set_process(true)


## Owner, 5 Dec 2026: "make the outdoors cloudy and rainy or rather drizzles
## that would be better with lightnings and thunder here and there in the
## sky" [PROPOSED]. Ten minutes of the storm are stepped at once
## (LightningStorm.advance) and measured.
func _test_storm() -> void:
	var env := (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky := env.sky.sky_material as ShaderMaterial
	# Owner, 5 Dec 2026: "the sky should be completely cloudy its raining".
	var cover := float(sky.get_shader_parameter(&"cloud_cover"))
	var opacity := float(sky.get_shader_parameter(&"cloud_opacity"))
	check(cover >= 0.9 and opacity >= 0.99 and float(sky.get_shader_parameter(&"cloud_core_dark")) < 0.8
		and float(sky.get_shader_parameter(&"cloud_moon_lining")) > 0.0,
		"the sky is overcast (cover %.2f, opacity %.2f): no gaps, no stars, the moon only a glow; the cloud's underside patchy, not flat" % [cover, opacity])

	var ambience := _level.get_node("NightAmbience") as NightAmbience
	var rain := ambience.get_node("Rain") as AudioStreamPlayer
	var rain_wav := rain.stream as AudioStreamWAV
	check(rain.playing and rain_wav and rain_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and rain.bus == &"Ambience"
		and rain_wav.resource_path.ends_with("drizzle_loop.wav"),
		"the light rain's patter (a CC0 recording) plays as a seamless loop on the ambience")
	# Owner, 5 Dec 2026: yes to "a heavier rain recording". Layered, not swapped:
	# the heavy rain is bright and the indoor low-pass all but removes it, so the
	# light rain's patter is what still reaches him inside.
	var heavy := ambience.get_node_or_null("RainHeavy") as AudioStreamPlayer
	var heavy_wav := heavy.stream as AudioStreamWAV if heavy else null
	check(heavy != null and heavy.playing and heavy_wav and heavy_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and heavy.bus == &"Ambience" and heavy_wav.resource_path.ends_with("rain_heavy_loop.wav"),
		"a heavier rain (rain_heavy_loop) plays over it as a seamless loop on the ambience")
	check(ambience.chorus_volume_db < ambience.rain_volume_db and ambience.cricket_volume_db < ambience.rain_volume_db - 4.0,
		"the crickets sit under the rain (chorus %.0f dB, single crickets %.0f dB, rain %.0f dB)"
		% [ambience.chorus_volume_db, ambience.cricket_volume_db, ambience.rain_volume_db])
	var wet := 0
	for path: String in ["res://assets/materials/kit/road_asphalt.tres", "res://assets/materials/kit/pavement_pavers.tres"]:
		var ground := load(path) as ShaderMaterial
		wet += 1 if ground and float(ground.get_shader_parameter(&"rain_ripples")) > 0.3 else 0
	check(wet == 2, "drops ring the puddles on the road and the pavements")

	var drizzle := _level.get_node("Drizzle") as Drizzle
	var fall := drizzle.process_material as ParticleProcessMaterial
	var roofs := drizzle.get_node_or_null("Roofs") as GPUParticlesCollisionHeightField3D
	# Owner, 5 Dec 2026: "make the rain a little heavier" (was 12000 drops at 3.4-4.6 m/s).
	check(drizzle.emitting and drizzle.amount >= 15000 and not drizzle.local_coords and fall
		and fall.initial_velocity_min >= 4.5
		and fall.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_BOX
		and fall.collision_mode == ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT,
		"a steady rain falls (%d drops, %.1f-%.1f m/s), each drop gone where it lands"
		% [drizzle.amount, fall.initial_velocity_min if fall else 0.0, fall.initial_velocity_max if fall else 0.0])
	var drop := (drizzle.draw_pass_1 as QuadMesh).material as StandardMaterial3D if drizzle.draw_pass_1 is QuadMesh else null
	check(drop != null and drop.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not drop.emission_enabled
		and drop.albedo_color.a <= 0.3,
		"the drops are faint and lit by the lights round them (seen against a lamp, white in a flash), never glowing")
	teleport(_player, Vector3(-5.0, 0.02, 61.2), 1.5708)              # the back road
	await frames(4)
	var camera := get_viewport().get_camera_3d()
	var box := drizzle.emission_box()
	check(camera != null and box.has_point(camera.global_position) and box.size.x >= 30.0 and box.end.y >= camera.global_position.y + 8.0,
		"the drizzle falls all round him and follows him (%.0f x %.0f m, up to %.0f m over his head)"
		% [box.size.x, box.size.z, box.end.y - camera.global_position.y])
	var drop_from := box.end.y - (_player.global_position.y)
	check(fall != null and drizzle.lifetime * fall.initial_velocity_min >= drop_from,
		"a drop from the top of the rain lives long enough to reach the ground (%.1f m in %.1f s at %.1f m/s)"
		% [drop_from, drizzle.lifetime, fall.initial_velocity_min if fall else 0.0])
	var cover_box := AABB(roofs.global_position - roofs.size / 2.0, roofs.size) if roofs else AABB()
	check(roofs != null and cover_box.encloses(box) and cover_box.end.y > 25.0 and cover_box.position.y < -3.0,
		"roofs, balconies and sunshades keep the rain off what is under them, inside the building too (a height map of %.0f x %.0f m round him)"
		% [cover_box.size.x, cover_box.size.z])

	var storm := _level.get_node("Storm") as LightningStorm
	var flash := storm.flash
	var thunder := storm.thunder_player
	check(flash != null and not flash.visible and flash.shadow_enabled and flash.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY,
		"between strikes the lightning's light is off; a strike casts shadows, and is never a second moon in the sky")
	var sounds := storm.thunder_near + storm.thunder_far
	check(storm.thunder_near.size() >= 2 and storm.thunder_far.size() >= 2 and thunder != null and thunder.bus == &"Ambience"
		and sounds.all(func(s: AudioStream) -> bool: return s.resource_path.get_file().begins_with("thunder_")),
		"thunder: %d near (a crack, then the roll) and %d far (only the rumble), muffled indoors with the night"
		% [storm.thunder_near.size(), storm.thunder_far.size()])
	storm.set_process(false)
	var step := 0.02
	var total := 600.0
	var strikes_before := storm.strikes
	var lit := 0.0
	var brightest_sky := 0.0
	var waits: Array[float] = []
	var since := -1.0                       # seconds since the last strike, while its thunder is due
	thunder.stop()
	for i in int(total / step):
		var before := storm.strikes
		var heard := storm.thunders
		storm.advance(step)
		if storm.strikes != before:
			since = 0.0
		elif since >= 0.0:
			since += step
		if since >= 0.0 and storm.thunders != heard:     # counted by the storm: `playing` lags under load
			waits.append(since)
			since = -1.0
			thunder.stop()
		lit += step if flash.visible else 0.0
		brightest_sky = maxf(brightest_sky, float(sky.get_shader_parameter(&"lightning_flash")))
	var strikes := storm.strikes - strikes_before
	check(strikes >= 7 and strikes <= 24, "lightning strikes here and there: %d times in 10 minutes" % strikes)
	check(lit > 0.0 and lit / total < 0.02 and brightest_sky > 0.4,
		"each strike is a brief flicker in the clouds and on the street (lit %.1f s of 600)" % lit)
	check(waits.size() >= strikes - 1 and waits.all(func(w: float) -> bool: return w >= 0.6 and w <= 8.0),
		"the thunder follows each flash, later the farther off it struck (%s s)"
		% ", ".join(PackedStringArray(waits.map(func(w: float) -> String: return "%.1f" % w))))
	storm.enabled = false
	storm.advance(10.0)
	check(not flash.visible and is_zero_approx(float(sky.get_shader_parameter(&"lightning_flash"))),
		"after a strike the street and the sky go dark again")
	thunder.stop()
	storm.enabled = true
	storm.set_process(true)


## The night outside is foggy and moonlit, cool and a little blue (owner,
## 3 Dec 2026: "the weather outside should be foggy and the lighting should be
## cool slightly bluish under the moonlight ... to make the ambience scary").
## The sodium lamps stay warm, as pools in it, dimmed so they don't colour the
## whole street. The fog is kept out of Maya's building.
func _test_night_weather(env: Environment) -> void:
	var fog := env.fog_light_color
	var mist := env.volumetric_fog_albedo
	check(env.fog_enabled and env.volumetric_fog_enabled and (_level.get_node("NightWeather") as NightWeather).outdoor_fog_density >= 0.015
		and env.volumetric_fog_density >= 0.03 and env.fog_height_density > 0.0,
		"it is foggy outside: distance fog lying thicker near the ground, and mist the lights shine through")
	check(fog.b > fog.r * 1.4 and mist.b > mist.r and env.ambient_light_color.b > env.ambient_light_color.r * 1.5,
		"the fog and the night's ambient light are cool, a little blue")
	var moon := _level.get_node("Moonlight") as DirectionalLight3D
	var in_fog := moon.light_energy * moon.light_volumetric_fog_energy
	check(moon.light_color.b > moon.light_color.r * 1.4 and in_fog >= 0.7,
		"the moon gives cool blue light, strong enough to light the fog (%.2f x %.2f in the fog)" % [moon.light_energy, moon.light_volumetric_fog_energy])
	# Owner, 5 Dec 2026, of the moon's sharp shadows under the overcast sky:
	# "they should be dimmed definitely". Dimmed by weakening the moon's direct
	# light, never by thinning its shadows (shadow_opacity < 1 lets moonlight
	# through every wall and roof, into the building too). A lightning flash
	# keeps its hard shadows.
	var flash := (_level.get_node("Storm") as LightningStorm).flash
	check(moon.shadow_enabled and is_equal_approx(moon.shadow_opacity, 1.0) and moon.light_energy <= 0.25
		and moon.light_angular_distance >= 2.0 and moon.shadow_blur >= 1.5
		and flash != null and is_zero_approx(flash.light_angular_distance),
		"behind the cloud the moon is dim (%.2f) and its shadows soft (%.0f deg source, blur %.1f), yet solid: no moonlight through walls; a lightning flash still throws hard ones"
		% [moon.light_energy, moon.light_angular_distance, moon.shadow_blur])
	var lamps := _level.get_node("Street/Lights").get_children().filter(
		func(l: Node) -> bool: return String(l.name).begins_with("Streetlight"))
	check(not lamps.is_empty() and lamps.all(func(l: OmniLight3D) -> bool:
			return l.light_color.r > l.light_color.b and l.light_energy <= 2.0 and l.light_volumetric_fog_energy < 1.0),
		"the %d sodium street lamps stay warm, but as pools and halos in the fog, not the colour of the whole street" % lamps.size())
	# Two fog-clearing volumes: the building from the ground floor up, and the
	# basement (stairs, lift pit, hall) as far as the hall's east wall. Behind
	# it the flooded generator room keeps its own fog (props/water/flood_room.gd):
	# a clearing volume over it would cancel that.
	var clears: Array[AABB] = []
	var clearing := true
	for name: String in ["BuildingFogClear", "BasementFogClear"]:
		var clear := _level.get_node(name) as FogVolume
		clearing = clearing and clear.material is FogMaterial and (clear.material as FogMaterial).density < 0.0
		clears.append(AABB(clear.global_position - clear.size / 2.0, clear.size))
	# fetch_polyhaven BUILDING_ENVELOPE from the ground slab up; the basement's rooms.
	var above := AABB(Vector3(-2.0, -0.2, -5.533), Vector3(29.2, 15.2, 13.933))
	var basement := AABB(Vector3(-2.0, -3.4, -6.2), Vector3(23.2, 3.2, 8.4))
	var flooded := AABB(Vector3(21.2, -4.0, -8.0), Vector3(24.0, 3.8, 12.0))      # gen_building GEN_X0 .. GEN_Z1
	check(clearing and clears[0].grow(0.001).encloses(above) and clears[1].grow(0.001).encloses(basement)
		and not clears.any(func(c: AABB) -> bool: return c.intersects(flooded.grow(-0.01))),
		"no night fog inside Maya's building: fog-clearing volumes cover it, basement to roof, all but the flooded generator room (its own fog)")
	# Owner, 11 Dec 2026: "more smoky or foggy air within the rooms ... keep the
	# dark and eery atmosphere". The clearing volumes cancel the night fog
	# exactly (density, colour and glow), and a thin, dark haze with no glow
	# of its own goes back over the same boxes: it shows only where a lamp
	# throws light. (The night fog left in at a lower density greyed the dark:
	# it glows with the ambient light.)
	var exact := true
	var hazy := true
	for pair: Array in [["BuildingFogClear", "BuildingHaze"], ["BasementFogClear", "BasementHaze"]]:
		var clear := _level.get_node(String(pair[0])) as FogVolume
		var haze := _level.get_node_or_null(String(pair[1])) as FogVolume
		var cm := clear.material as FogMaterial
		exact = exact and is_equal_approx(cm.density, -env.volumetric_fog_density)
		exact = exact and cm.albedo.is_equal_approx(env.volumetric_fog_albedo) and cm.emission.is_equal_approx(env.volumetric_fog_emission)
		var hm := haze.material as FogMaterial if haze else null
		hazy = hazy and hm != null and hm.density > 0.0 and hm.density <= 0.02 and hm.albedo.get_luminance() < 0.4
		hazy = hazy and hm.emission.get_luminance() < 0.001 and haze.global_position.is_equal_approx(clear.global_position)
		hazy = hazy and haze.size.is_equal_approx(clear.size)
	check(exact, "the clearing volumes cancel the night fog exactly: its density, colour and glow")
	check(hazy, "a thin, dark haze fills the building and the basement, no glow of its own: lit only where a lamp throws")
	# Room redesign (owner approved 12 Dec 2026): each space its own air, added
	# to that haze (gen_building.py ROOM_HAZE).
	var base := (_level.get_node("BuildingHaze") as FogVolume).material as FogMaterial
	var room_hazes := _level.get_node("Building/Haze").get_children()
	var inside := true
	var plain := true
	var spaces: Array[String] = []
	for node: Node in room_hazes:
		var vol := node as FogVolume
		var m := vol.material as FogMaterial if vol else null
		if m == null:
			plain = false
			continue
		var box := AABB(vol.global_position - vol.size / 2.0, vol.size)
		inside = inside and clears.any(func(c: AABB) -> bool: return c.grow(0.001).encloses(box)) \
			and not box.intersects(flooded.grow(-0.01))
		plain = plain and m.emission.get_luminance() < 0.001 and m.albedo.get_luminance() < 0.4 and absf(m.density) <= 0.02
		spaces.append(String(vol.name))
	check(room_hazes.size() >= 10 and inside and plain,
		"each space has its own haze (%s): inside the fog-cleared building, never over the flooded room, thin and dark with no glow" % ", ".join(spaces))
	var haze := func(space: String) -> FogMaterial:
		var vol := _level.get_node_or_null("Building/Haze/" + space) as FogVolume
		return vol.material as FogMaterial if vol else FogMaterial.new()
	var stairs: Array[float] = []
	for space: String in ["Stairs1", "Stairs2", "Stairs3"]:
		stairs.append((haze.call(space) as FogMaterial).density)
	check(0.0 < stairs[0] and stairs[0] < stairs[1] and stairs[1] < stairs[2],
		"the stairwell's air thickens floor by floor as he climbs (%s)" % [stairs])
	var cut: FogMaterial = haze.call("Flat307")
	var left := base.density + cut.density
	check(cut.density < 0.0 and left > 0.0 and left <= base.density * 0.5 and cut.albedo.is_equal_approx(base.albedo),
		"307 has the clearest air in the building (%.3f of %.3f left): the same haze, thinner, which feels wrong" % [left, base.density])
	var low := true
	for space: String in ["Flat203", "BasementHall"]:
		var vol := _level.get_node("Building/Haze/" + space) as FogVolume
		low = low and (vol.material as FogMaterial).height_falloff > 0.0 and vol.size.y <= 1.2
	check(low, "203's damp mist and the basement's cold mist lie low: under a metre deep, thinning upward")
	# The same day: "the lighting placements should be optimised such that the
	# shadows are utilized to full extent". Indoors the ambient light is a
	# third of the street's, so what no lamp reaches goes dark.
	var shaded := true
	for pair: Array in [["BuildingShade", "BuildingFogClear"], ["BasementShade", "BasementFogClear"]]:
		var probe := _level.get_node_or_null(String(pair[0])) as ReflectionProbe
		var clear := _level.get_node(String(pair[1])) as FogVolume
		shaded = shaded and probe != null and probe.ambient_mode == ReflectionProbe.AMBIENT_COLOR and probe.interior
		shaded = shaded and probe.ambient_color_energy <= env.ambient_light_energy * 0.4 and is_zero_approx(probe.intensity)
		shaded = shaded and probe.global_position.is_equal_approx(clear.global_position) and probe.size.is_equal_approx(clear.size)
	var flood_shade := _level.get_node_or_null("FloodRoomShade") as ReflectionProbe
	shaded = shaded and flood_shade != null and AABB(flood_shade.global_position - flood_shade.size / 2.0, flood_shade.size).grow(0.01).encloses(flooded)
	check(shaded, "indoors (building, basement, flooded room) the ambient light is dimmed to a third of the street's, no sky reflected in the floors")


func _test_props() -> void:
	var kinds := {}
	for prop in _level.get_node("Street/Props").get_children():
		var kind := prop.scene_file_path.get_file().get_basename()
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	var street_lights := _level.get_node("Street/Lights").get_children().filter(
		func(l: Node) -> bool: return String(l.name).begins_with("Streetlight"))
	check(kinds.get("Streetlight_Lamp", 0) == street_lights.size(),
		"every streetlight has a sodium lamp head (%d)" % street_lights.size())
	var vehicles: int = 0
	for kind: String in ["Car_Covered", "Toto_ERickshaw", "Motorcycle_Commuter", "Scooter_Commuter"]:
		vehicles += int(kinds.get(kind, 0))
	check(vehicles >= 8 and kinds.get("Car_Covered", 0) >= 2 and kinds.get("Toto_ERickshaw", 0) >= 1
		and kinds.get("Scooter_Commuter", 0) >= 1, "covered cars, a toto (e-rickshaw), motorcycles and scooters line the kerbs (%s)" % [kinds])
	var urban := _level.get_node("Street/Props").get_children().filter(
		func(p: Node) -> bool: return p.scene_file_path.begins_with("res://assets/models/urban/"))
	check(urban.size() == kinds.get("Car_Covered", 0) + kinds.get("Utility_Box_Single", 0) + kinds.get("Utility_Box_Double", 0)
		+ kinds.get("Junction_Box", 0) + kinds.get("Switch_Box", 0), "Poly Haven street pieces come from the urban kit (%d)" % urban.size())
	check(kinds.get("Electric_Pole_Light", 0) >= 7 and kinds.get("Streetlight_Bracket", 0) >= 8
		and kinds.get("Water_Tank", 0) >= 10 and kinds.get("Tree_Jacaranda", 0) == 2,
		"concrete poles with lamp arms, wall brackets on the narrow roads, rooftop water tanks and the yard's neem trees are placed")
	check(kinds.get("Junction_Box", 0) >= 7 and kinds.get("Utility_Box_Single", 0) + kinds.get("Utility_Box_Double", 0) >= 3
		and kinds.get("Switch_Box", 0) >= 3, "junction boxes on the poles, switch boxes and utility cabinets at their feet")
	var canopies := _level.find_children("*_Canopy_Detail", "MeshInstance3D", true, false)
	check(canopies.size() == 2 and canopies.all(func(c: Node) -> bool: return c.is_in_group(&"visual_only")),
		"tree canopies are overhead details (no collision); trunks collide")
	var cables := _level.get_node("Street/OverheadCables") as OverheadCables
	check(cables.mesh != null and cables.span_count() == 42 and cables.is_in_group(&"visual_only"),
		"power lines strung between the poles (%d spans, visual only)" % cables.span_count())
	check(cables.loose_span_count() >= 40 and cables.lowest_point() >= 4.0,
		"a tangle of loose cables, service drops and lane crossings, all above a truck's height (%d, lowest %.2f m)"
		% [cables.loose_span_count(), cables.lowest_point()])
	var shops := _level.get_node("Street/Facades").get_children().filter(
		func(b: Node) -> bool: return b.scene_file_path.ends_with("_Shop.glb")).size()
	var shop_signs := _level.get_node("Street/Signs").get_children().filter(
		func(l: Node) -> bool: return String(l.name).ends_with("_Sign"))
	var signs := shop_signs.size()
	check(signs == shops, "every shop's signboard has a name (%d shops)" % shops)
	# Never two shops of the same name (owner, 3 Dec 2026).
	var seen := {}
	var repeated: PackedStringArray = []
	for sign: Label3D in shop_signs:
		if seen.has(sign.text):
			repeated.append(sign.text)
		seen[sign.text] = true
	check(repeated.is_empty(), "no two shops share a name (%d names)" % seen.size(), ", ".join(repeated))
	# A parked car blocks you at its side, exactly where it's drawn (z 21.21..22.99).
	teleport(_player, Vector3(-30.0, ROAD_Y + 0.02, 19.5), PI)
	await frames(3)
	Input.action_press(&"move_forward")
	await seconds(2.0)
	Input.action_release(&"move_forward")
	var z := _player.global_position.z
	check(z < 21.206 - 0.28 and z > 20.82, "walking into a parked car stops you at its side (z %.3f, car side 21.206)" % z)


func _test_maya_windows() -> void:
	# The Investigation (docs/investigation/01 B4, B5; owner, 5 Dec 2026): nobody
	# has lived in Shanti Niwas for years, so no flat's window is lit to his
	# eyes; 307's window glows only through the camcorder (render layer 18, lens).
	check(_level.get_node_or_null("MayaWindowLights") == null, "no flat of Shanti Niwas is lit for the eye (the lit stand-ins are gone)")
	var glow := _level.get_node("Flat307LensGlow").get_children()
	var lens := CameraLayers.bit(CameraLayers.LENS)
	var on_lens := glow.size() == 2
	for node: Node in glow:
		on_lens = on_lens and node is MeshInstance3D and (node as MeshInstance3D).layers == lens
	check(on_lens, "307's two bedroom windows glow on the lens layer only")
	check(_player.camera.cull_mask & lens == 0, "his own eyes (the camera, lowered) do not see that glow")
	GameState.set_flag(StoryFlags.POWER_OUT)
	check(glow.all(func(n: Node) -> bool: return (n as Node3D).visible), "the power cut does not put it out: it is not the mains")
	GameState.set_flag(StoryFlags.POWER_OUT, false)


func _ray(from: Vector3, to: Vector3) -> Vector3:
	var hit := _ray_hit(from, to)
	return hit.position if hit else to


func _ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	return _space.intersect_ray(query)


## Where the probe's centre stops moving from `from` toward `to`.
func _sweep(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.exclude = [_player.get_rid()]
	var fractions := _space.cast_motion(query)
	return from + (to - from) * fractions[0]
