extends Node
## Takes the main menu's pictures (ui/main_menu.tscn): Matsubara Heights from
## the road at night, 407's window lit with someone behind its curtain, lit
## with nobody there, and dark. One camera, nothing moving in them, so the menu
## can go from one to another. Run again when the street or the front changes.
## It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/menu_pictures.tscn [-- --out=<dir>] [--views]
##
## Writes assets/textures/ui/menu_{figure,lit,dark}.webp (--views: other
## viewpoints to choose from, into --out).

const LEVEL := preload("res://levels/part1/part1.tscn")
const SIZE := Vector2i(2560, 1440)
## Drawn this much larger, then brought down (clean edges).
const OVER := 1.5
## Where he waits meanwhile: outdoors, too far off to put 407's light out.
const OUTSIDE := Vector3(11.0, 0.0, 45.0)
## Where the camera stands and looks, and its field of view.
const VIEW: Array = [Vector3(20.5, 1.6, 23.7), Vector3(21.6, 8.2, 8.0), 44.0]
const VIEWS: Array[Array] = [
	[Vector3(20.5, 1.6, 23.7), Vector3(21.6, 8.2, 8.0), 44.0],
	[Vector3(19.0, 1.6, 23.6), Vector3(20.8, 7.9, 8.0), 50.0],
]

var _out := "res://assets/textures/ui/"
var _viewport: SubViewport
var _camera: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	(get_node("/root/UI") as CanvasLayer).hide()
	var level := LEVEL.instantiate()
	(level.get_node("Arrival") as Arrival).autostart = false
	add_child(level)
	var player := level.get_node("Player") as Player
	player.set_physics_process(false)
	player.collision_layer = 0
	player.flashlight.set_on(false, false)
	player.hide()
	player.global_position = OUTSIDE
	(level.get_node("Street/Dogs") as Node3D).hide()
	for rain in level.find_children("*", "GPUParticles3D", true, false):
		(rain as GPUParticles3D).hide()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(Vector2(SIZE) * OVER)
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.world_3d = get_viewport().world_3d
	_viewport.positional_shadow_atlas_size = 8192
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_camera = Camera3D.new()
	_viewport.add_child(_camera)
	_camera.current = true
	var glow := (level.get_node("WayIn") as WayIn).window_glow
	if args.has("--views"):
		for i in VIEWS.size():
			_look(VIEWS[i])
			await _take("view_%d" % i)
	else:
		_look(VIEW)
		await _take("menu_figure")
		(glow.get_node("Silhouette") as Node3D).hide()
		await _take("menu_lit")
		glow.hide()
		await _take("menu_dark")
	get_tree().quit()


func _look(view: Array) -> void:
	_camera.global_position = view[0]
	_camera.look_at(view[1])
	_camera.fov = view[2]


func _take(file: String) -> void:
	await get_tree().create_timer(3.0).timeout                  # the fog's history settles
	await RenderingServer.frame_post_draw
	var picture := _viewport.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	picture.save_webp(_out + file + ".webp", true, 0.93)
	print("  wrote ", file)
