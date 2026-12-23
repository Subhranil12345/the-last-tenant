extends Node3D
## His free left arm on a dog's head (owner, 23 Dec 2026: "while petting the hand needs
## to look better still looks weird"). It is his own arm, sleeve and all, on his own
## skeleton: the shoulder is where his is as he kneels, the elbow and wrist follow from
## where the palm lies, and half of each finger's bend goes into the skin over the
## knuckle, as MetaHuman's joints are made to.
##
## The palm goes over the dog's skull from brow to nape, lifts, and comes back for
## another. What it lies on is the dog's own mesh, measured once (`_skull`), and each
## finger joint bends until its pad is down on it, so they close round the head and
## open again by themselves.
##
## The light is his phone's, from the other hand: from his right, low and raking, with
## a shadow under the hand. From straight ahead a hand is a glove.
const BODY := preload("res://assets/models/people/protagonist/Protagonist.glb")
const SKIN := preload("res://assets/materials/kit/protagonist_body.tres")
const SLEEVE := preload("res://assets/materials/kit/protagonist_jacket.tres")

## Out to the dog, STROKES over its head, and back.
const REACH := 0.45
const STROKES := 2
const STROKE := 1.15
const DOWN := 0.74                       # of a stroke; the rest is the lift and the way back
const SECONDS := REACH * 2.0 + STROKE * STROKES
## Along the dog's skull (its head bone's Y: the muzzle is +), and a little to the side
## the arm comes from.
const BROW := 0.063
const NAPE := 0.007
const SIDE := 0.014
const LIFT := 0.03
## His shoulder, from his eyes, level: left, down, back.
const SHOULDER := Vector3(-0.19, -0.27, 0.05)
const ELBOW := Vector3(-0.52, -0.86, 0.25)
## The flesh between the bones and what the palm and a finger's pad lie on.
const PALM_DEEP := 0.026
const PADS: Array[float] = [0.0115, 0.0095, 0.008]
## The wrist held up off the muzzle, and the hand slanted across from his left.
const WRIST_UP := 0.19
const SLANT := -0.92
## How far apart the fingers lie, how far each joint bends, and at rest in the air.
const SPREAD := {"index": -0.075, "middle": -0.01, "ring": 0.05, "pinky": 0.13}
const BENDS := [Vector2(-0.54, 0.42), Vector2(-0.14, 0.45), Vector2(-0.1, 0.32)]
const LOOSE: Array[float] = [0.12, 0.30, 0.18]
const CELL := 0.006
const CELLS := 48                        # the skull's map, a side: 29 cm

static var _meshes: Dictionary[StringName, ArrayMesh] = {}
static var _skull: PackedFloat32Array = []

var _rig: Skeleton3D
var _camera: Camera3D
var _dog: Skeleton3D
var _head: int
var _light := SpotLight3D.new()
var _time := 0.0
var _rest: Dictionary[StringName, Transform3D] = {}
## The hand at rest: its own basis (X to the thumb's side, Y out of its back, -Z along
## the fingers), and the middle knuckle from the wrist in it.
var _hand_rest: Basis
var _knuckle: Vector3
var _fingers: Array[Finger] = []


class Finger:
	var name: String
	var joints: Array[int] = []
	var halves: Array[int] = []
	var rests: Array[Transform3D] = []   # each joint in its parent's
	var root: Transform3D                # the knuckle's parent, in the hand's
	var axes: Array[Vector3] = []        # what each joint bends about, in its own rest
	var up: Vector3                      # what the knuckle spreads about
	var tip: Vector3                     # the last pad, in the last joint's
	var bend: Array[float] = [0.12, 0.3, 0.18]


func reach(model: Node3D, camera: Camera3D) -> void:
	name = "PettingArm"
	_camera = camera
	_dog = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head = _dog.find_bone("Head")
	if _skull.is_empty():
		_skull = _measure(model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D)
	_make_arm()
	_light.light_color = Color(0.93, 0.95, 1.0)
	_light.spot_range = 1.6
	_light.spot_angle = 34.0
	_light.spot_angle_attenuation = 0.7
	_light.light_size = 0.01
	_light.light_specular = 0.45
	_light.light_volumetric_fog_energy = 0.0
	_light.shadow_enabled = true
	_light.shadow_bias = 0.012
	_light.shadow_normal_bias = 0.4
	add_child(_light)
	_process(0.0)


## Where on the dog's head his palm lies now, and how far off it, in metres.
func contact() -> Vector2:
	var t := clampf((_time - REACH) / STROKE, 0.0, STROKES - 0.0001)
	var within := fposmod(t, 1.0)
	if _time >= REACH + STROKE * STROKES:
		return Vector2(NAPE, LIFT)
	if within < DOWN:
		return Vector2(lerpf(BROW, NAPE, smoothstep(0.0, 1.0, within / DOWN)), 0.0)
	var back := (within - DOWN) / (1.0 - DOWN)
	if t > STROKES - 1.0:                                       # the last: it only lifts away
		return Vector2(NAPE, LIFT * smoothstep(0.0, 1.0, back))
	return Vector2(lerpf(NAPE, BROW, smoothstep(0.0, 1.0, back)), LIFT * sin(PI * back))


func _process(delta: float) -> void:
	if not _camera:
		return
	_time += delta
	var skull := (_dog.global_transform * _dog.get_bone_global_pose(_head)).orthonormalized()
	var there := smoothstep(0.0, REACH, _time) * (1.0 - smoothstep(SECONDS - REACH, SECONDS, _time))
	var at := contact()
	# The palm on the skull: along it to the nape, slanted, the wrist held up.
	var on := Vector3(SIDE, at.x, height(SIDE, at.x))
	var out := normal(SIDE, at.x, 0.028).lerp(Vector3.BACK, 0.86).normalized()
	var along := (Vector3.DOWN - out * out.dot(Vector3.DOWN)).normalized().rotated(out, SLANT)
	var hand := Basis(along.cross(out), out, -along).rotated(along.cross(out).normalized(), -WRIST_UP)
	var world_hand := (skull.basis * hand).orthonormalized()
	var wrist := skull * (on + out * (PALM_DEEP + at.y)) - world_hand * _knuckle
	# From beside his knee, and back there.
	var level := Basis(Vector3.UP, _camera.global_rotation.y)
	var eyes := _camera.global_position
	var shoulder := eyes + level * SHOULDER
	var low := eyes + level * Vector3(-0.26, -0.55, -0.16)
	var low_hand := level * Basis.from_euler(Vector3(0.35, -0.25, 0.5))
	wrist = low.lerp(wrist, there) + Vector3.UP * 0.05 * sin(PI * there)
	world_hand = Basis(low_hand.get_rotation_quaternion().slerp(world_hand.get_rotation_quaternion(), smoothstep(0.15, 0.95, there)))
	_solve_arm(shoulder, wrist, world_hand, level * ELBOW)
	var close := there > 0.96
	for finger in _fingers:
		_lay(finger, skull, close, at.y, delta)
	_light.global_position = eyes + level * Vector3(0.36, 0.02, -0.12)
	_light.look_at(skull * Vector3(0.0, 0.01, 0.05), Vector3.UP)
	_light.light_energy = 0.41 * smoothstep(0.0, 0.3, _time) * (1.0 - smoothstep(SECONDS - 0.3, SECONDS, _time))


# --- The arm -------------------------------------------------------------------------

func _solve_arm(shoulder: Vector3, wrist: Vector3, hand: Basis, pole: Vector3) -> void:
	# His body as he kneels: facing the way he looks (the model faces +Z).
	var turn := Basis(Vector3.UP, _camera.global_rotation.y + PI)
	_rig.global_transform = Transform3D(turn, shoulder - turn * _rest[&"upperarm_l"].origin)
	var inside := turn.inverse()
	var s := _rest[&"upperarm_l"].origin
	var w := inside * (wrist - _rig.global_position)
	var upper := _rest[&"lowerarm_l"].origin - s
	var fore := _rest[&"hand_l"].origin - _rest[&"lowerarm_l"].origin
	var a := upper.length()
	var b := fore.length()
	var line := w - s
	var far := clampf(line.length(), absf(a - b) + 0.01, a + b - 0.002)
	line = line.normalized()
	var side := inside * pole
	side = (side - line * side.dot(line)).normalized()
	var on := (a * a - b * b + far * far) / (2.0 * far)
	var elbow := s + line * on + side * sqrt(maxf(a * a - on * on, 0.0))
	w = s + line * far
	# Each bone turned from where it rests, about the elbow's own hinge.
	var hinge := upper.cross(fore).normalized()
	var bent := (elbow - s).cross(w - elbow).normalized()
	var turn_upper := _frame(elbow - s, bent) * _frame(upper, hinge).inverse()
	var turn_fore := _frame(w - elbow, bent) * _frame(fore, hinge).inverse()
	var turn_hand := (inside * hand) * _hand_rest.inverse()
	_put(&"upperarm_l", turn_upper * _rest[&"upperarm_l"].basis)
	_put(&"lowerarm_l", turn_fore * _rest[&"lowerarm_l"].basis)
	_put(&"hand_l", turn_hand * _rest[&"hand_l"].basis)
	# The hand's turn about the forearm is shared along it, or the wrist wrings.
	var over := Quaternion((turn_fore.inverse() * turn_hand).orthonormalized())
	var axis := fore.normalized()
	var twist := wrapf(2.0 * atan2(Vector3(over.x, over.y, over.z).dot(axis), over.w), -PI, PI)
	for share: Array in [[&"lowerarm_twist_02_l", 0.33], [&"lowerarm_twist_01_l", 0.72]]:
		_put(share[0], turn_fore * Basis(axis, twist * (share[1] as float)) * _rest[share[0]].basis)


static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	var x := along.normalized()
	var z := (hinge - x * hinge.dot(x)).normalized()
	return Basis(x, z.cross(x), z)


## Turns a bone to `basis`, in the skeleton's space; its parent has been put already.
func _put(bone: StringName, basis_wanted: Basis) -> void:
	var i := _rig.find_bone(bone)
	var above := _rig.get_bone_global_pose(_rig.get_bone_parent(i)).basis
	_rig.set_bone_pose_rotation(i, (above.inverse() * basis_wanted).get_rotation_quaternion())


# --- The fingers ---------------------------------------------------------------------

## Bends each joint until its pad is on the dog, or it has bent as far as it goes.
func _lay(finger: Finger, skull: Transform3D, close: bool, lift: float, delta: float) -> void:
	var hand := _rig.global_transform * _rig.get_bone_global_pose(_rig.find_bone(&"hand_l"))
	var to_skull := skull.affine_inverse() * hand
	var above := to_skull * finger.root
	var spread: float = SPREAD.get(finger.name, 0.0)
	for i in finger.joints.size():
		var goal := LOOSE[i]
		if close:
			# The pad's height over the skull, and what turning the joint does to it.
			var end := finger.rests[i + 1].origin if i + 1 < finger.rests.size() else finger.tip
			var pad := above * (finger.rests[i] * (_turn(finger, i, finger.bend[i], spread) * end))
			var joint := above * finger.rests[i].origin
			var gap := (pad.z - height(pad.x, pad.y)) * normal(pad.x, pad.y, 0.01).z - PADS[i]
			goal = finger.bend[i] + clampf((gap - lift * 0.35) / maxf(joint.distance_to(pad), 0.01), -0.6, 0.6)
			goal = clampf(goal, (BENDS[i] as Vector2).x, (BENDS[i] as Vector2).y)
		finger.bend[i] = lerpf(finger.bend[i], goal, 1.0 - exp(-(20.0 if close else 7.0) * delta))
		var local := finger.rests[i]
		local.basis = local.basis * _turn(finger, i, finger.bend[i], spread)
		_rig.set_bone_pose_rotation(finger.joints[i], local.basis.get_rotation_quaternion())
		if finger.halves[i] >= 0:
			_rig.set_bone_pose_rotation(finger.halves[i], Quaternion(finger.axes[i], -finger.bend[i] * 0.5)
					* _rig.get_bone_rest(finger.halves[i]).basis.get_rotation_quaternion())
		above = above * local


static func _turn(finger: Finger, i: int, bend: float, spread: float) -> Basis:
	var turned := Basis(finger.axes[i], bend)
	return Basis(finger.up, spread) * turned if i == 0 else turned


# --- What it lies on -----------------------------------------------------------------

## The dog's head from above, in its head bone's space: how high its skin is at (x, y).
static func height(x: float, y: float) -> float:
	var u := clampf(x / CELL + CELLS * 0.5, 0.0, CELLS - 1.001)
	var v := clampf(y / CELL + CELLS * 0.5, 0.0, CELLS - 1.001)
	var i := int(u)
	var j := int(v)
	return lerpf(lerpf(_skull[j * CELLS + i], _skull[j * CELLS + i + 1], u - i),
			lerpf(_skull[(j + 1) * CELLS + i], _skull[(j + 1) * CELLS + i + 1], u - i), v - j)


static func normal(x: float, y: float, about: float) -> Vector3:
	return Vector3(height(x - about, y) - height(x + about, y), height(x, y - about) - height(x, y + about), 2.0 * about).normalized()


## Everything of it but the ears (they fold away under his hand).
static func _measure(dog: MeshInstance3D) -> PackedFloat32Array:
	var skin := dog.skin
	var binds := {}
	var ears: Array[int] = []
	for k in skin.get_bind_count():
		var bone := String(skin.get_bind_name(k))
		if bone.is_empty():
			bone = (dog.get_node(dog.skeleton) as Skeleton3D).get_bone_name(skin.get_bind_bone(k))
		binds[bone] = k
		if bone.begins_with("Ear"):
			ears.append(k)
	var to_head := skin.get_bind_pose(binds["Head"])
	var map := PackedFloat32Array()
	map.resize(CELLS * CELLS)
	map.fill(-INF)
	for surface in dog.mesh.get_surface_count():
		var arrays := dog.mesh.surface_get_arrays(surface)
		var points := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
		var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
		var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		var each := bones.size() / points.size()
		var middle := Vector3.ONE * CELLS * 0.5
		for t in range(0, indices.size(), 3):
			var a := to_head * points[indices[t]] / CELL + middle
			var b := to_head * points[indices[t + 1]] / CELL + middle
			var c := to_head * points[indices[t + 2]] / CELL + middle
			var area := (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
			if area > -0.0001:                                   # its back is up (the winding is clockwise)
				continue
			var from := Vector2i(ceili(minf(a.x, minf(b.x, c.x))), ceili(minf(a.y, minf(b.y, c.y))))
			var to := Vector2i(floori(maxf(a.x, maxf(b.x, c.x))), floori(maxf(a.y, maxf(b.y, c.y))))
			if to.x < 0 or to.y < 0 or from.x >= CELLS or from.y >= CELLS:
				continue
			var ear := 0.0
			for k in each:
				if ears.has(bones[indices[t] * each + k]):
					ear += weights[indices[t] * each + k]
			if ear > 0.35:
				continue
			for j in range(maxi(from.y, 0), mini(to.y, CELLS - 1) + 1):
				for i in range(maxi(from.x, 0), mini(to.x, CELLS - 1) + 1):
					var u := ((b.x - i) * (c.y - j) - (c.x - i) * (b.y - j)) / area
					var v := ((c.x - i) * (a.y - j) - (a.x - i) * (c.y - j)) / area
					if u < -0.001 or v < -0.001 or u + v > 1.001:
						continue
					var z := (a.z * u + b.z * v + c.z * (1.0 - u - v) - CELLS * 0.5) * CELL
					if z > -0.13:                                # its back and belly are not its head
						map[j * CELLS + i] = maxf(map[j * CELLS + i], z)
	# Cells beside it (the ears' roots) take the mean of those beside them; then smoothed once.
	for turn in 20:
		var was := map.duplicate()
		for j in CELLS:
			for i in CELLS:
				var here := was[j * CELLS + i]
				if turn < 18 and is_finite(here):
					continue
				var sum := 0.0
				var count := 0
				for near: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var n := Vector2i(i, j) + near
					if n.x >= 0 and n.y >= 0 and n.x < CELLS and n.y < CELLS and is_finite(was[n.y * CELLS + n.x]):
						sum += was[n.y * CELLS + n.x]
						count += 1
				if count > 0:
					map[j * CELLS + i] = sum / count if not is_finite(here) else lerpf(here, sum / count, 0.5)
	for i in map.size():
		if not is_finite(map[i]):
			map[i] = -0.13
	return map


# --- Making it -----------------------------------------------------------------------

func _make_arm() -> void:
	var model := BODY.instantiate()
	_rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for part: Array in [["Protagonist_Body", SKIN], ["Protagonist_Jacket", SLEEVE]]:
		var worn := model.find_child(part[0] as String, true, false) as MeshInstance3D
		if not _meshes.has(part[0]):
			_meshes[part[0]] = _cut(worn, _rig, part[1] as ShaderMaterial)
		worn.mesh = _meshes[part[0]]
		worn.material_override = null
		worn.set_surface_override_material(0, null)
		worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		worn.extra_cull_margin = 2.0
	_rig.get_parent().remove_child(_rig)
	for child in _rig.get_children():
		if child is MeshInstance3D and not _meshes.has(child.name):
			child.free()
	model.free()
	add_child(_rig)
	_rig.reset_bone_poses()
	for bone: StringName in [&"upperarm_l", &"lowerarm_l", &"hand_l", &"lowerarm_twist_01_l", &"lowerarm_twist_02_l",
			&"middle_01_l", &"index_01_l", &"pinky_01_l"]:
		_rest[bone] = _rig.get_bone_global_rest(_rig.find_bone(bone))
	var wrist := _rest[&"hand_l"].origin
	var ahead := (_rest[&"middle_01_l"].origin - wrist).normalized()
	var across := _rest[&"index_01_l"].origin - _rest[&"pinky_01_l"].origin
	across = (across - ahead * across.dot(ahead)).normalized()
	_hand_rest = Basis(across, across.cross(ahead), -ahead)
	_knuckle = _hand_rest.inverse() * (_rest[&"middle_01_l"].origin - wrist)
	for digit: String in SPREAD:
		_fingers.append(_finger(digit))
	# The thumb lies along the side of the skull, out of the way.
	for bone: Array in [["thumb_01_l", 0.10], ["thumb_02_l", 0.16], ["thumb_03_l", 0.22]]:
		var i := _rig.find_bone(bone[0] as String)
		var axis := (_rig.get_bone_global_rest(i).basis.inverse() * _hand_rest * Vector3(-0.5, 0.0, 1.0)).normalized()
		_rig.set_bone_pose_rotation(i, _rig.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(axis, -(bone[1] as float)))


func _finger(digit: String) -> Finger:
	var made := Finger.new()
	made.name = digit
	var first := _rig.find_bone("%s_01_l" % digit)
	var hand := _rest[&"hand_l"]
	made.root = hand.affine_inverse() * _rig.get_bone_global_rest(_rig.get_bone_parent(first))
	for n in [1, 2, 3]:
		var joint := _rig.find_bone("%s_0%d_l" % [digit, n])
		var here := _rig.get_bone_global_rest(joint)
		made.joints.append(joint)
		made.halves.append(_rig.find_bone("%s_0%d_half_l" % [digit, n]))
		made.rests.append(_rig.get_bone_rest(joint))
		# Across the finger, so that a positive turn takes its tip toward the palm.
		var next := _rig.get_bone_global_rest(_rig.find_bone("%s_0%d_l" % [digit, mini(n + 1, 3)])).origin
		var ahead := (next - here.origin).normalized() if n < 3 else (here.origin - _rig.get_bone_global_rest(made.joints[1]).origin).normalized()
		var axis := -(_hand_rest.x - ahead * _hand_rest.x.dot(ahead)).normalized()
		made.axes.append((here.basis.inverse() * axis).normalized())
		if n == 1:
			made.up = (here.basis.inverse() * _hand_rest.y).normalized()
		if n == 3:
			made.tip = here.basis.inverse() * (ahead * 0.017)
	return made


## Only what moves with the left arm, on its own weights.
static func _cut(source: MeshInstance3D, rig: Skeleton3D, material: ShaderMaterial) -> ArrayMesh:
	var skin := source.skin
	var arm: Array[bool] = []
	for k in skin.get_bind_count():
		var bone := rig.find_bone(skin.get_bind_name(k)) if not String(skin.get_bind_name(k)).is_empty() else skin.get_bind_bone(k)
		while bone >= 0 and rig.get_bone_name(bone) != "upperarm_l":
			bone = rig.get_bone_parent(bone)
		arm.append(bone >= 0)
	var result := ArrayMesh.new()
	for surface in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(surface)
		var bones := arrays[Mesh.ARRAY_BONES] as PackedInt32Array
		var weights := arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var each := bones.size() / count
		var mine: Array[bool] = []
		for p in count:
			var held := 0.0
			for k in each:
				if arm[bones[p * each + k]]:
					held += weights[p * each + k]
			mine.append(held > 0.6)
		var kept := PackedInt32Array()
		var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		for i in range(0, indices.size(), 3):
			if mine[indices[i]] and mine[indices[i + 1]] and mine[indices[i + 2]]:
				kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		var eight := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if each == 8 else 0
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, eight)
		var finish := (material if surface == 0 else source.mesh.surface_get_material(surface)).duplicate() as Material
		if material == SKIN:
			# This near, the light under the skin blurs every line out of it.
			(finish as ShaderMaterial).set_shader_parameter(&"sss_strength", 0.05)
			(finish as ShaderMaterial).set_shader_parameter(&"normal_strength", 1.6)
			# The shared skin shader defaults to the ghost's pallor and rim light.
			(finish as ShaderMaterial).set_shader_parameter(&"desaturate", 0.0)
			(finish as ShaderMaterial).set_shader_parameter(&"rim_strength", 0.0)
			(finish as ShaderMaterial).set_shader_parameter(&"roughness", 0.83)
		elif finish is ShaderMaterial:
			finish.set_shader_parameter(&"wet", 0.08)
			finish.set_shader_parameter(&"specular_amount", 0.25)
			finish.set_shader_parameter(&"roughness_scale", 1.1)
		result.surface_set_material(result.get_surface_count() - 1, finish)
	return result
