class_name HeadTilt
extends SkeletonModifier3D
## Cocks a figure's head over, further than a neck should go, and jerks it
## now and then: the Occupant's (owner, 18 Dec 2026: "make its character
## better there is much room to work on it"). It runs after the figure's
## AnimationPlayer, so whatever the animation does, this lean goes on top.
##
## The lean is in `frame`'s space (the figure's root: it faces -Z, up +Y; the
## skeleton's own axes are whatever the import made them): x nods it forward
## (down), y turns it, z rolls it toward a shoulder. The neck takes part of
## it and the head the rest, so it bends, not snaps.

@export var head_bone: StringName = &"head"
@export var neck_bone: StringName = &"neck_02"
## How much of the lean the neck takes (the head the rest).
@export_range(0.0, 1.0) var neck_share: float = 0.35
## How quickly it eases toward `target` (per second).
@export var ease_rate: float = 1.4
## The size of a jerk, in degrees (0: none).
@export var twitch_degrees: float = 10.0

## The node whose axes the lean is in (its root; null: the skeleton's).
var frame: Node3D
## The lean it is easing toward (radians: nod, turn, roll).
var target: Vector3 = Vector3.ZERO
## The lean it has now.
var current: Vector3 = Vector3.ZERO
## Jerks now and then while this is on.
var twitching: bool = false
## How far the head stood turned from where the animation put it, the last
## time it was drawn (degrees; the skeleton puts the animation's pose back
## after drawing, so this is the way to see it from outside).
var bent_degrees: float = 0.0

var _jerk: Vector3 = Vector3.ZERO
var _jerk_left: float = 0.0
var _until_jerk: float = 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(get_path())


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	current = current.lerp(target, 1.0 - exp(-ease_rate * delta))
	_twitch(delta)
	var lean := current + _jerk
	if lean.length_squared() < 1e-8:
		bent_degrees = 0.0
		return
	var head := skeleton.find_bone(head_bone)
	var was := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion() if head >= 0 else Quaternion.IDENTITY
	_lean(skeleton, neck_bone, lean * neck_share)
	_lean(skeleton, head_bone, lean * (1.0 - neck_share))
	if head >= 0:
		bent_degrees = rad_to_deg(was.angle_to(skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()))


## Leans the pose as it is now by `current` for good, and stops: for a figure
## that stands still (a mannequin). Left running, a modifier poses the skeleton
## again every frame, and every lamp in reach draws its shadow map again for a
## thing that has not moved. Whoever moves it next poses it afresh
## (AnimationPlayer.seek) and sets `active` again.
func settle() -> void:
	var skeleton := get_skeleton()
	active = false
	if skeleton == null:
		return
	var head := skeleton.find_bone(head_bone)
	var was := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion() if head >= 0 else Quaternion.IDENTITY
	_lean(skeleton, neck_bone, current * neck_share)
	_lean(skeleton, head_bone, current * (1.0 - neck_share))
	if head >= 0:
		bent_degrees = rad_to_deg(was.angle_to(skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()))


## A jerk: sudden, a few degrees, held a moment, let go; then a wait.
func _twitch(delta: float) -> void:
	if _jerk_left > 0.0:
		_jerk_left -= delta
		if _jerk_left <= 0.0:
			_jerk = Vector3.ZERO
		return
	if not twitching or twitch_degrees <= 0.0:
		return
	_until_jerk -= delta
	if _until_jerk > 0.0:
		return
	var size := deg_to_rad(twitch_degrees)
	_jerk = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-1.0, 1.0)) * size
	_jerk_left = _rng.randf_range(0.05, 0.12)
	_until_jerk = _rng.randf_range(0.7, 2.6)


## Turns `bone` by `lean` about its own joint, the axes the skeleton's.
func _lean(skeleton: Skeleton3D, bone: StringName, lean: Vector3) -> void:
	var i := skeleton.find_bone(bone)
	if i < 0:
		return
	var parent := skeleton.get_bone_parent(i)
	var above := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	# Nodding forward is down: a turn about +X tips a -Z face up.
	var turn := Quaternion.from_euler(Vector3(-lean.x, lean.y, lean.z))
	if frame:
		var to_skeleton := (skeleton.global_basis.orthonormalized().inverse() * frame.global_basis.orthonormalized()).get_rotation_quaternion()
		turn = to_skeleton * turn * to_skeleton.inverse()
	var local := skeleton.get_bone_pose_rotation(i)
	skeleton.set_bone_pose_rotation(i, (above.inverse() * turn * above * local).normalized())
