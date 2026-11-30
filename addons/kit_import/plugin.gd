@tool
extends EditorPlugin

var _importer: EditorScenePostImportPlugin


func _enter_tree() -> void:
	_importer = preload("res://addons/kit_import/kit_post_import.gd").new()
	add_scene_post_import_plugin(_importer)


func _exit_tree() -> void:
	remove_scene_post_import_plugin(_importer)
	_importer = null
