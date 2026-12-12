class_name MayaRecorded
extends MayaGhost
## Maya alive, in her own last recording (Scene 10; owner, 6 Dec 2026: "instead
## we should have a similar looking human record that she must have done it
## before she died"). The same figure as her ghost (tools/blender/build_maya.py),
## so the player can match her to the woman on the stairs, but alive: her own
## skin and brown eyes (her MetaHuman textures as they are, without the
## ghost's pallor and grey lips), a clean kameez and salwar, none of the ghost's
## pallor or rim light. Its "Talk" animation is her speaking to her camera;
## the beat staging the clip (generator_and_double.gd) holds her to the tape's
## time, moves her mouth with her lines and turns her to the door.

@export var skin: Material
## Her body's skin (hands, feet): MetaHuman's body is its own mesh and texture.
@export var body: Material
@export var eyes: Material
@export var kameez: Material
@export var salwar: Material

var _mouths: Array[Array] = []      # [mesh, blend shape index]


func _ready() -> void:
	super._ready()
	var alive := {&"maya_skin": skin, &"maya_body": body, &"maya_eyes": eyes, &"maya_kameez": kameez, &"maya_salwar": salwar}
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var own := mesh.get_active_material(i)
			var key := StringName(own.resource_path.get_file().get_basename()) if own else &""
			if alive.get(key) != null:
				mesh.set_surface_override_material(i, alive[key] as Material)
		var shape := mesh.find_blend_shape_by_name(&"Speak")
		if shape >= 0:
			_mouths.append([mesh, shape])


## Her mouth, 0 shut to 1 wide open ("Speak": the mouth alone; "Scream" also
## pulls the neck and nose, and pulsed it made her face twitch).
func set_mouth(open: float) -> void:
	for pair in _mouths:
		(pair[0] as MeshInstance3D).set_blend_shape_value(pair[1] as int, open)


## Holds the filmed pose deterministically. The Talk clip keeps its upright
## first frame; the script animates her mouth and turn separately so repeated
## playback cannot accumulate a bow or full-body wobble.
func hold(animation: StringName, t: float) -> void:
	for player: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		if not player.has_animation(animation):
			continue
		if player.assigned_animation != animation:
			player.play(animation)
		player.pause()
		var pose_time := 0.0 if animation == &"Talk" else fmod(t, player.get_animation(animation).length)
		player.seek(pose_time, true)
