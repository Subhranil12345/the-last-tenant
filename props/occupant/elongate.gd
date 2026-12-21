class_name Elongate
extends SkeletonModifier3D
## Draws a figure out longer than a person is made (owner, 18 Dec 2026: "the
## black ghost should look menacing"): the Occupant's arms, fingers and neck,
## over whatever the animation does. Each named bone's children sit further out
## along it (a MetaHuman bone runs along its own +X), and the twist bones
## spread along a limb move with them, so the skin draws out evenly along the
## limb instead of tearing at a joint. Its hands are a little larger too.
##
## The skeleton puts the animation's pose back after drawing, so this is
## applied afresh every frame, never on top of itself.

## Bone -> how much longer it is drawn (its children's distance from it).
@export var stretch := {
	&"upperarm_l": 1.14, &"upperarm_r": 1.14,
	&"lowerarm_l": 1.24, &"lowerarm_r": 1.24,
	&"neck_01": 1.3, &"neck_02": 1.3,
}
## Finger bones' stretch (their names begin with these, both hands).
@export var finger_stretch: float = 1.32
@export var finger_bones: PackedStringArray = ["thumb_", "index_", "middle_", "ring_", "pinky_"]
## Each hand drawn this much larger.
@export var hand_scale: float = 1.12
## How far drawn out it is (0: a person's proportions, 1: all of the above): a
## mannequin waking into it draws out (props/mannequin/mannequin.gd).
@export_range(0.0, 1.0) var amount: float = 1.0

## How much longer its arm reaches than the animation's, left (tests).
var reach_ratio: float = 1.0

var _children: Dictionary = {}          # bone index -> PackedInt32Array of its children (the chain ones)
var _factor: Dictionary = {}            # bone index -> stretch
var _hands: PackedInt32Array = []


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		var k: float = stretch.get(StringName(bone), 0.0)
		if k == 0.0 and _is_finger(bone) and not _is_helper(bone):
			k = finger_stretch
		if k != 0.0:
			_factor[i] = k
			_children[i] = skeleton.get_bone_children(i)
		if bone == "hand_l" or bone == "hand_r":
			_hands.append(i)


func _is_finger(bone: String) -> bool:
	for prefix in finger_bones:
		if bone.begins_with(prefix):
			return true
	return false


## MetaHuman's corrective helpers (bulges, sides, palm pads) ride on a finger
## bone without being one: they move with it, not out along it.
static func _is_helper(bone: String) -> bool:
	for part in ["bulge", "half", "side", "palm", "mcp", "pip", "dip", "_in_", "slide"]:
		if bone.contains(part):
			return true
	return false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var hand := skeleton.find_bone(&"hand_l")
	var shoulder := skeleton.find_bone(&"upperarm_l")
	var before := 0.0
	if hand >= 0 and shoulder >= 0:
		before = skeleton.get_bone_global_pose(hand).origin.distance_to(skeleton.get_bone_global_pose(shoulder).origin)
	if amount <= 0.0:
		reach_ratio = 1.0
		return
	for i: int in _factor:
		var k: float = lerpf(1.0, _factor[i], amount)
		for child: int in _children[i]:
			if _is_helper(skeleton.get_bone_name(child)):
				continue
			skeleton.set_bone_pose_position(child, skeleton.get_bone_pose_position(child) * k)
	for i in _hands:
		skeleton.set_bone_pose_scale(i, skeleton.get_bone_pose_scale(i) * lerpf(1.0, hand_scale, amount))
	if before > 0.0:
		reach_ratio = skeleton.get_bone_global_pose(hand).origin.distance_to(skeleton.get_bone_global_pose(shoulder).origin) / before
