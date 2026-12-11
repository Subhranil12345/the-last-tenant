class_name Playback
extends CanvasLayer
## The camcorder's playback (docs/investigation/04_camera_spec.md, section 6;
## the bible's "he pauses, rewinds, zooms"). [playback] opens the newest clip
## full screen. While it is open:
##
##   up / down        the previous or the next clip
##   space / enter    play or pause
##   left / right     a frame back or on; held, it scrubs
##   wheel            zoom 1x, 2x, 4x into the picture (it pixelates)
##   E (interact)     star the clip
##   [playback]       close
##
## It films the world again along the clip's recorded path (CamcorderClip)
## in a small SubViewport with the `tape` layer on, so what stood there only
## for the tape is there; grainy, with the clip's own timecode burnt in.
## Where his infrared lamp was lit (CamcorderClip.lamp_at), a lamp like it
## stands where it was and lights the world again; the tape's night floor is
## lower than the viewfinder's, so the tape shows a little more of the dark
## than he saw (playback.gdshader).
## What the microphone heard plays from the same direction relative to the
## camera. The world keeps going while he watches, and he cannot move.

signal opened(clip: CamcorderClip)
signal closed(clip: CamcorderClip)
## Each frame it shows: the clip and its clock time.
signal shown(clip: CamcorderClip, t: float)

const LOCK := &"camcorder_playback"
const SIZE := Vector2i(480, 270)
const SCRUB_SPEED := 4.0
const WHITE := Color(0.94, 0.95, 0.93)

var clip: CamcorderClip
## The clock time shown.
var t: float = 0.0
var playing: bool = false
var zoom: int = 1

var _camcorder: Camcorder
var _player: Player
var _clips: Array[CamcorderClip] = []
var _viewport: SubViewport
var _camera: Camera3D
var _root: Control
var _picture: TextureRect
var _material: ShaderMaterial
var _title: Label
var _state: Label
var _time: Label
var _hint: Label
var _bar: ColorRect
var _bar_fill: ColorRect
var _speakers: Array[AudioStreamPlayer3D] = []
var _heard_until: float = 0.0
## His infrared lamp, where it was while the clip was shot (lit only there).
var _lamp: SpotLight3D


func _ready() -> void:
	layer = 8
	visible = false
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.near = 0.05
	_camera.far = 300.0
	_viewport.add_child(_camera)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(black)
	_picture = TextureRect.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture = _viewport.get_texture()
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = preload("res://player/camcorder/playback.gdshader")
	_picture.material = _material
	_root.add_child(_picture)
	_title = _label(Control.PRESET_TOP_LEFT, Vector2(60, 50), HORIZONTAL_ALIGNMENT_LEFT)
	_state = _label(Control.PRESET_TOP_RIGHT, Vector2(-60, 50), HORIZONTAL_ALIGNMENT_RIGHT)
	_time = _label(Control.PRESET_BOTTOM_LEFT, Vector2(60, -90), HORIZONTAL_ALIGNMENT_LEFT)
	_hint = _label(Control.PRESET_BOTTOM_RIGHT, Vector2(-60, -90), HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.add_theme_font_size_override(&"font_size", 18)
	_hint.text = "UP/DOWN clip   SPACE play   LEFT/RIGHT frame   WHEEL zoom   E star   V close"
	_bar = ColorRect.new()
	_bar.color = Color(WHITE, 0.25)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 60
	_bar.offset_right = -60
	_bar.offset_top = -56
	_bar.offset_bottom = -50
	_root.add_child(_bar)
	_bar_fill = ColorRect.new()
	_bar_fill.color = WHITE
	_bar_fill.position = Vector2.ZERO
	_bar.add_child(_bar_fill)
	for i in 4:
		var speaker := AudioStreamPlayer3D.new()
		speaker.bus = &"SFX"
		speaker.unit_size = 6.0
		add_child(speaker)
		_speakers.append(speaker)


func is_open() -> bool:
	return visible


## Opens `which` (default: the newest clip) and starts playing it from its
## start. False if there is nothing on the card.
func open(camcorder: Camcorder, player: Player, base_mask: int, which: CamcorderClip = null) -> bool:
	_camcorder = camcorder
	_player = player
	_clips = camcorder.clips
	if _clips.is_empty():
		return false
	if _lamp == null:
		_lamp = camcorder.make_ir_lamp()
		_lamp.name = "TapeLamp"
		_lamp.visible = false
		_lamp.top_level = true
		add_child(_lamp)
	_camera.cull_mask = CameraLayers.tape_mask(base_mask)
	visible = true
	_player.lock_input(LOCK)
	Events.camcorder_playback.emit(true)
	_select(which if which else _clips[_clips.size() - 1])
	return true


func close() -> void:
	if not visible:
		return
	_end_clip()
	visible = false
	playing = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _lamp:
		_lamp.visible = false
	for speaker in _speakers:
		speaker.stop()
	_player.unlock_input(LOCK)
	Events.camcorder_playback.emit(false)
	var was := clip
	clip = null
	closed.emit(was)


func toggle_play() -> void:
	if clip and t >= clip.last_time() - 0.001:
		_seek(clip.first_time())
	playing = not playing


func step(frames: int) -> void:
	playing = false
	_seek(t + frames / 12.0)


func set_zoom(value: int) -> void:
	zoom = clampi(value, 1, 4)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	if event.is_action_pressed(&"playback"):
		close()
	elif event.is_action_pressed(&"ui_up"):
		_select(_clips[maxi(_clips.find(clip) - 1, 0)])
	elif event.is_action_pressed(&"ui_down"):
		_select(_clips[mini(_clips.find(clip) + 1, _clips.size() - 1)])
	elif event.is_action_pressed(&"ui_accept"):
		toggle_play()
	elif event.is_action_pressed(&"ui_left"):
		step(-1)
	elif event.is_action_pressed(&"ui_right"):
		step(1)
	elif event.is_action_pressed(&"zoom_in"):
		set_zoom(zoom * 2)
	elif event.is_action_pressed(&"zoom_out"):
		set_zoom(zoom >> 1)
	elif event.is_action_pressed(&"interact"):
		clip.starred = not clip.starred
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or clip == null:
		return
	if Input.is_action_pressed(&"ui_left") and not Input.is_action_just_pressed(&"ui_left"):
		_seek(t - delta * SCRUB_SPEED)
	elif Input.is_action_pressed(&"ui_right") and not Input.is_action_just_pressed(&"ui_right"):
		_seek(t + delta * SCRUB_SPEED)
	elif playing:
		var before := t
		_seek(t + delta)
		_hear(before, t)
		if t >= clip.last_time():
			playing = false
	_show()


func _select(which: CamcorderClip) -> void:
	if which == clip:
		return
	_end_clip()
	clip = which
	zoom = 1
	if clip.on_play.is_valid():
		clip.on_play.call()
	_seek(clip.first_time())
	_heard_until = t
	playing = true
	opened.emit(clip)
	_show()


func _end_clip() -> void:
	if clip and clip.on_stop.is_valid():
		clip.on_stop.call()


func _seek(to: float) -> void:
	t = clampf(to, clip.first_time(), clip.last_time())
	_heard_until = minf(_heard_until, t)


## Plays what the microphone heard between `from` and `to`, from where it was
## relative to the camera, round the one now watching.
func _hear(from: float, to: float) -> void:
	var listener := _player.camera.global_transform
	for cue in clip.cues:
		var at := float(cue["t"])
		if at <= _heard_until or at > to or at < from:
			continue
		var speaker := _speakers[0]
		for s in _speakers:
			if not s.playing:
				speaker = s
				break
		var recorded := clip.pose_at(at)
		speaker.global_position = listener * (recorded.affine_inverse() * (cue["position"] as Vector3))
		speaker.stream = cue["stream"] as AudioStream
		speaker.volume_db = float(cue.get("volume_db", 0.0))
		speaker.play()
	_heard_until = maxf(_heard_until, to)


func _show() -> void:
	_camera.global_transform = clip.pose_at(t)
	_camera.fov = clip.fov_at(t)
	_lamp.visible = clip.lamp_at(t)
	if _lamp.visible:
		_lamp.global_transform = _camera.global_transform * _camcorder.ir_lamp_mount()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_material.set_shader_parameter(&"zoom", float(zoom))
	_material.set_shader_parameter(&"night", 1.0 if clip.night_at(t) else 0.0)
	_material.set_shader_parameter(&"seed", fposmod(t * 12.0, 97.0))
	var index := _clips.find(clip)
	_title.text = "%s   %d / %d%s" % [clip.title(), index + 1, _clips.size(), "   * SAVED" if clip.starred else ""]
	_state.text = ("PLAY" if playing else "PAUSE") + ("   ZOOM x%d" % zoom if zoom > 1 else "")
	_time.text = Camcorder.timecode(clip.timecode_at(t))
	var span := maxf(clip.last_time() - clip.first_time(), 0.001)
	_bar_fill.size = Vector2(_bar.size.x * (t - clip.first_time()) / span, _bar.size.y)
	shown.emit(clip, t)


func _label(preset: Control.LayoutPreset, offset: Vector2, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", WHITE)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override(&"outline_size", 5)
	_root.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if align == HORIZONTAL_ALIGNMENT_RIGHT else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN if offset.y < 0.0 else Control.GROW_DIRECTION_END
	label.position += offset
	return label
