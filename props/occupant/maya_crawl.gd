extends SkeletonModifier3D
## Only the pursuing double wears this pose. The Maya at the hatch, in the
## television and on the stairs keeps her own skeleton and expressions.
const MODEL := preload("res://assets/models/people/maya/Maya_Ghost.glb")
const HIP_RATIO := 0.87
var figure: Node3D
var anim: AnimationPlayer
var rig: Skeleton3D
var _neck: Array[int] = []


func build(host: Node3D, source: Animation) -> void:
	figure = MODEL.instantiate() as Node3D
	figure.name = "CrawlingMaya"
	figure.rotation.y = PI
	host.add_child(figure)
	rig = figure.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	anim = figure.find_child("AnimationPlayer", true, false) as AnimationPlayer
	# Same bone axes, different proportions. Keep Maya's bind translations.
	var clip := source.duplicate() as Animation
	var path := anim.get_node(anim.root_node).get_path_to(rig)
	for track in range(clip.get_track_count() - 1, -1, -1):
		var bone := clip.track_get_path(track).get_concatenated_subnames()
		var hip := bone == &"pelvis" and clip.track_get_type(track) == Animation.TYPE_POSITION_3D
		if rig.find_bone(bone) < 0 or not hip and clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			clip.remove_track(track)
			continue
		clip.track_set_path(track, NodePath("%s:%s" % [path, bone]))
		if hip:
			for key in clip.track_get_key_count(track):
				var at: Vector3 = clip.track_get_key_value(track, key)
				clip.track_set_key_value(track, key, at * HIP_RATIO)
	var library := AnimationLibrary.new()
	library.add_animation(&"Crawl", clip)
	# Private to this instance, never edit an imported library in place.
	for id in anim.get_animation_library_list():
		anim.remove_animation_library(id)
	anim.add_animation_library(&"", library)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		for shape in [&"Tangled", &"Grin"]:
			var index := mesh.find_blend_shape_by_name(shape)
			if index >= 0:
				mesh.set_blend_shape_value(index, 0.85)
	var reach := Elongate.new()
	reach.finger_stretch = 1.06
	reach.hand_scale = 1.0
	rig.add_child(reach)
	for bone in [&"neck_01", &"neck_02", &"head"]:
		_neck.append(rig.find_bone(bone))
	rig.add_child(self)


func _process_modification_with_delta(_delta: float) -> void:
	if not figure.visible or not anim.is_playing():
		return
	# Roll in model space so her face stays on the player. Spread the half
	# turn over both neck joints and skull, with a small lag at each plant.
	var phase := TAU * anim.current_animation_position / anim.current_animation_length
	var roll := PI - 0.16 + 0.12 * sin(phase - 0.4)
	for i in _neck.size():
		var bone := _neck[i]
		var pose := rig.get_bone_global_pose(bone)
		pose.basis = Basis(Vector3.BACK, roll * [0.18, 0.34, 0.48][i]) * pose.basis
		rig.set_bone_global_pose(bone, pose)
