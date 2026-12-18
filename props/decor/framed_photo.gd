class_name FramedPhoto
extends Node3D
## A framed photograph on a wall (clutter kit Frame_Photo).
##
## The origin is the centre of the frame's back, on the wall plane; the frame
## stands out along +Z. Hang it crooked with the node's Z rotation.
##
## The prints in assets/textures/photos/ are public-domain photographs of
## ordinary Japanese people, about 1890-1945 (Wikimedia Commons), cropped,
## toned and aged by tools/textures/make_photos.py; their sources are in
## assets/textures/photos/CREDITS.md (owner, 18 Dec 2026: "add photos to
## the photo frames ... appropriately").

## Library material of the print behind the glass (kit_import names surfaces
## after their Blender materials).
const PRINT_MATERIAL := &"hanging_picture_frame_01_artwork"

## The print behind the glass. Laid out like the model's own print: the
## picture fills the middle 67% of a square texture. Empty keeps the default.
@export var picture: Texture2D

## One material per picture, shared by every frame showing it.
static var _print_materials: Dictionary[Texture2D, Material] = {}

@onready var _model: Node3D = $Model


func _ready() -> void:
	if picture:
		_show_picture()


func _show_picture() -> void:
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if material and material.resource_name == PRINT_MATERIAL:
				mesh_instance.set_surface_override_material(surface, _print_material(material))


func _print_material(base: BaseMaterial3D) -> Material:
	if not _print_materials.has(picture):
		var material := base.duplicate() as BaseMaterial3D
		material.albedo_texture = picture
		_print_materials[picture] = material
	return _print_materials[picture]
