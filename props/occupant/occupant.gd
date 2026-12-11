class_name Occupant
extends MayaGhost
## The Occupant (story bible v1.0 section 2.2; docs/investigation/02 v2): a
## dark, faceless human shape that imitates whoever lived here. It never
## speaks. Pale is Maya, dark is the Occupant.
##
## Its figure is its own (tools/blender/build_occupant.py, 10 Dec 2026; it was
## Maya's model drawn near black until then): a thin, faceless human shape,
## drawn in assets/shaders/occupant.gdshader (near black, light-absorbing, its
## edge crawling). Scene 12's tall figure is this script on its own model
## (props/occupant/tall_figure.tscn), whose plain material `darken` turns to
## the silhouette colour.
##
## Who can see it is a layer choice (CameraLayers): everyone, the lens only
## (seen through the camcorder, recorded), or the tape only (in playback).

## The dark it is drawn in.
const SILHOUETTE := Color(0.012, 0.012, 0.015)

enum Seen { EVERYONE, LENS, TAPE }

## Draw every surface in SILHOUETTE (a model with ordinary materials). Off
## for a model already in the Occupant's own material.
@export var darken: bool = true

var seen: Seen = Seen.EVERYONE


func _ready() -> void:
	super._ready()
	if not darken:
		return
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var own := mesh.get_active_material(i)
			var dark: BaseMaterial3D = (own as BaseMaterial3D).duplicate() if own is BaseMaterial3D else StandardMaterial3D.new()
			dark.albedo_color = SILHOUETTE
			dark.metallic = 0.0
			dark.metallic_specular = 0.0
			dark.roughness = 1.0
			dark.emission_enabled = false
			dark.rim_enabled = false
			dark.normal_enabled = false
			mesh.set_surface_override_material(i, dark)


## Who sees it from now on. Seen only through a camera, it casts no shadow
## (a shadow map is drawn for every camera).
func seen_by(who: Seen) -> void:
	seen = who
	var layers := 1
	match who:
		Seen.LENS:
			layers = CameraLayers.bit(CameraLayers.LENS)
		Seen.TAPE:
			layers = CameraLayers.bit(CameraLayers.TAPE)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if who == Seen.EVERYONE \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
