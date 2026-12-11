class_name Viewfinder
extends CanvasLayer
## The camcorder's viewfinder, shown while it is raised
## (docs/investigation/04_camera_spec.md, section 3): what the lens sees, as a
## cheap sensor shows it (viewfinder.gdshader: light grain, more in the dark;
## night mode green-grey mono), and its read-outs:
##
##   top left      a blinking red dot and REC, or STBY; the clip number
##   top middle    NIGHT
##   top right     battery bars and minutes left
##   bottom left   the timecode (the night's clock)
##   bottom right  card time left
##   right edge    the zoom bar, W at the bottom, T at the top
##
## It sits under the game's UI (layer 10), so captions and prompts stay on
## top. No VHS look: the bible keeps found footage to the camera's own screen.

const RED := Color(0.95, 0.12, 0.1)
const WHITE := Color(0.94, 0.95, 0.93)
const MARGIN := 48.0
const FADE := 0.12
## How long the view takes to open from dark when it comes to his eye.
const EYEPIECE := 0.24

var _root: Control
var _screen: ColorRect
var _frame: Control
var _rec: Label
var _clip: Label
var _night: Label
var _battery: Label
var _time: Label
var _card: Label
var _zoom: float = 0.0
var _blink: float = 0.0
var _recording: bool = false
var _bars: int = 4
var _low: bool = false
var _tween: Tween
var _static_tween: Tween
var _static_token: int = 0


func _ready() -> void:
	layer = 5
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_screen = ColorRect.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://player/camcorder/viewfinder.gdshader")
	_screen.material = material
	_root.add_child(_screen)
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	_root.add_child(_frame)
	_rec = _label(Control.PRESET_TOP_LEFT, HORIZONTAL_ALIGNMENT_LEFT, Vector2(MARGIN + 40, MARGIN + 6))
	_clip = _label(Control.PRESET_TOP_LEFT, HORIZONTAL_ALIGNMENT_LEFT, Vector2(MARGIN + 10, MARGIN + 38))
	_night = _label(Control.PRESET_CENTER_TOP, HORIZONTAL_ALIGNMENT_CENTER, Vector2(0, MARGIN + 6))
	_night.text = "NIGHT"
	_battery = _label(Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT, Vector2(-MARGIN - 78, MARGIN + 6))
	_time = _label(Control.PRESET_BOTTOM_LEFT, HORIZONTAL_ALIGNMENT_LEFT, Vector2(MARGIN + 10, -MARGIN - 34))
	_card = _label(Control.PRESET_BOTTOM_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT, Vector2(-MARGIN - 10, -MARGIN - 34))


## Shows or hides it, with a short fade (the eye coming to the eyepiece).
func set_active(on: bool, camcorder: Camcorder) -> void:
	if _tween:
		_tween.kill()
	if on:
		show_state(camcorder)
		visible = true
		_root.modulate.a = 0.0
		# The eye comes to the eyepiece: the view dips dark and opens again.
		var material := _screen.material as ShaderMaterial
		material.set_shader_parameter(&"eyepiece", 0.0)
		_tween = create_tween()
		_tween.tween_property(_root, "modulate:a", 1.0, FADE * 0.5)
		_tween.parallel().tween_method(func(f: float) -> void: material.set_shader_parameter(&"eyepiece", f),
				0.0, 1.0, EYEPIECE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		visible = false


func is_active() -> bool:
	return visible


## Brief full-frame sensor static for a story cut or corrupted recording.
func burst_static(seconds: float, keep_visible: bool = false) -> void:
	var was_visible := visible
	visible = true
	_static_token += 1
	var token := _static_token
	if _static_tween:
		_static_tween.kill()
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"static_burst", 1.0)
	_static_tween = create_tween()
	_static_tween.tween_method(Callable(self, "_set_static_burst").bind(token, material),
			1.0, 0.0, maxf(seconds, 0.05))
	_static_tween.tween_callback(Callable(self, "_finish_static_burst").bind(token, keep_visible, was_visible, material))


func _set_static_burst(value: float, token: int, material: ShaderMaterial) -> void:
	if token == _static_token:
		material.set_shader_parameter(&"static_burst", value)


func _finish_static_burst(token: int, keep_visible: bool, was_visible: bool, material: ShaderMaterial) -> void:
	if token != _static_token:
		return
	material.set_shader_parameter(&"static_burst", 0.0)
	if not keep_visible and not was_visible:
		visible = false


## Brings every read-out up to date.
func show_state(camcorder: Camcorder) -> void:
	_blink = fposmod(camcorder.clock, 1.0)
	_recording = camcorder.is_recording
	_rec.text = "REC" if _recording else "STBY"
	_rec.add_theme_color_override(&"font_color", RED if _recording else WHITE)
	_clip.text = "CLIP %03d" % (camcorder.clips.size() + (1 if camcorder.is_recording else 0))
	_clip.visible = camcorder.is_recording or not camcorder.clips.is_empty()
	_night.visible = camcorder.is_night
	_bars = clampi(ceili(camcorder.battery / 25.0), 0, 4)
	_low = camcorder.battery < 15.0
	_battery.text = "%d min" % int(camcorder.minutes_left())
	_time.text = Camcorder.timecode(camcorder.clock)
	var left := maxf(camcorder.card_minutes * 60.0 - camcorder.card_used, 0.0)
	_card.text = "REMAIN %d:%02d" % [floori(left / 3600.0), floori(left / 60.0) % 60]
	_zoom = camcorder.zoom
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"night", 1.0 if camcorder.is_night else 0.0)
	material.set_shader_parameter(&"seed", fposmod(camcorder.clock * 13.0, 97.0))
	_frame.queue_redraw()


func _label(preset: Control.LayoutPreset, align: HorizontalAlignment, offset: Vector2) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", WHITE)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override(&"outline_size", 5)
	_root.add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if align == HORIZONTAL_ALIGNMENT_RIGHT \
			else (Control.GROW_DIRECTION_BOTH if align == HORIZONTAL_ALIGNMENT_CENTER else Control.GROW_DIRECTION_END)
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN if offset.y < 0.0 else Control.GROW_DIRECTION_END
	label.position += offset
	return label


## Corner brackets, a small centre mark, the zoom bar, the REC dot and the
## battery.
func _draw_frame() -> void:
	var area := _frame.size
	var arm := 46.0
	var line := 3.0
	var tint := Color(WHITE, 0.85)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := Vector2(lerpf(MARGIN, area.x - MARGIN, c.x), lerpf(MARGIN, area.y - MARGIN, c.y))
		var sx := 1.0 if c.x == 0.0 else -1.0
		var sy := 1.0 if c.y == 0.0 else -1.0
		_frame.draw_line(at, at + Vector2(arm * sx, 0), tint, line)
		_frame.draw_line(at, at + Vector2(0, arm * sy), tint, line)
	var mid := area / 2.0
	_frame.draw_line(mid - Vector2(14, 0), mid + Vector2(14, 0), Color(WHITE, 0.6), 2.0)
	_frame.draw_line(mid - Vector2(0, 14), mid + Vector2(0, 14), Color(WHITE, 0.6), 2.0)
	# Zoom: a bar on the right, W at the bottom, T at the top.
	var x := area.x - MARGIN - 18.0
	var top := mid.y - 110.0
	var bottom := mid.y + 110.0
	_frame.draw_line(Vector2(x, top), Vector2(x, bottom), Color(WHITE, 0.6), 2.0)
	var knob := lerpf(bottom, top, _zoom)
	_frame.draw_rect(Rect2(x - 7, knob - 3, 14, 6), WHITE)
	var font := ThemeDB.fallback_font
	_frame.draw_string(font, Vector2(x - 6, top - 8), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)
	_frame.draw_string(font, Vector2(x - 7, bottom + 22), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)
	# The red REC dot, blinking.
	if _recording and _blink < 0.6:
		_frame.draw_circle(Vector2(MARGIN + 24, MARGIN + 22), 9.0, RED)
	# The battery: an outline with four bars, blinking when low.
	if not _low or _blink < 0.5:
		var box := Rect2(area.x - MARGIN - 66, MARGIN + 11, 50, 22)
		_frame.draw_rect(box, tint, false, 2.0)
		_frame.draw_rect(Rect2(box.end.x, box.position.y + 6, 4, 10), tint)
		for i in _bars:
			_frame.draw_rect(Rect2(box.position.x + 4 + i * 11.5, box.position.y + 4, 9, 14), RED if _low else tint)
