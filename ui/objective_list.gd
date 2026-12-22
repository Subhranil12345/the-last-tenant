class_name ObjectiveList
extends VBoxContainer
## The objectives as a small checklist in the top right corner (owner, 5 Dec
## 2026: "for every objective keep like a small checkbox for the same in the
## top left or top right of the screen so that the player is not confused with
## their current activity"). The current objective stays, its box empty; when
## the objective changes, the old one is ticked and dimmed and fades after a
## while; an empty objective ticks the current one. At most `max_rows` rows.
##
## It sits below the camcorder viewfinder's top read-outs (REC, battery), so
## both can be read at once.

@export var max_rows: int = 3
@export var done_fade_after: float = 8.0
@export var font_size: int = 22

const WHITE := Color(0.95, 0.95, 0.93)
const DIM := Color(0.75, 0.75, 0.72, 0.6)

var current: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 6)


## The objective is now `text` ("" ticks the current one, nothing new).
func set_objective(text: String) -> void:
	if text == current:
		return
	if not current.is_empty():
		_tick(get_child(get_child_count() - 1) as ObjectiveRow)
	current = text
	if not text.is_empty():
		var row := ObjectiveRow.new()
		row.setup(text, font_size)
		add_child(row)
		row.modulate.a = 0.0
		create_tween().tween_property(row, "modulate:a", 1.0, 0.4)
	while get_child_count() > max_rows:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()


## Marks the current row failed, without ticking it complete.
func fail_objective(text: String) -> void:
	if current != text or get_child_count() == 0:
		return
	var row := get_child(get_child_count() - 1) as ObjectiveRow
	row.set_failed()
	current = ""
	_fade_later(row)


## No rows, nothing current (a level left behind).
func clear() -> void:
	current = ""
	for row in get_children():
		remove_child(row)
		row.queue_free()


## The rows as shown: [text, done].
func rows() -> Array:
	var out: Array = []
	for row: ObjectiveRow in get_children():
		if not row.is_queued_for_deletion():
			out.append([row.text, row.done])
	return out


func _tick(row: ObjectiveRow) -> void:
	if row == null or row.done or row.failed:
		return
	row.set_done()
	_fade_later(row)


func _fade_later(row: ObjectiveRow) -> void:
	await get_tree().create_timer(done_fade_after, false).timeout
	if is_instance_valid(row) and row.done:
		var tween := row.create_tween()
		tween.tween_property(row, "modulate:a", 0.0, 1.0)
		await tween.finished
		if is_instance_valid(row):
			row.queue_free()
	elif is_instance_valid(row) and row.failed:
		var tween := row.create_tween()
		tween.tween_property(row, "modulate:a", 0.0, 1.0)
		await tween.finished
		if is_instance_valid(row):
			row.queue_free()


class ObjectiveRow:
	extends HBoxContainer
	## One objective: a small box, ticked when it is done, and its text.

	var text: String = ""
	var done: bool = false
	var failed: bool = false
	var _box: Control
	var _label: Label

	func setup(objective: String, size: int) -> void:
		text = objective
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGNMENT_END
		add_theme_constant_override(&"separation", 10)
		_label = Label.new()
		_label.text = objective
		_label.add_theme_font_size_override(&"font_size", size)
		_label.add_theme_color_override(&"font_color", WHITE)
		_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
		_label.add_theme_constant_override(&"shadow_offset_x", 0)
		_label.add_theme_constant_override(&"shadow_offset_y", 2)
		_label.add_theme_constant_override(&"shadow_outline_size", 6)
		# A soft plate under it, so it reads over a lit wall (a cold playtest,
		# 18 Dec 2026: objectives vanished over bright areas).
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.015, 0.015, 0.02, 0.42)
		plate.set_corner_radius_all(8)
		plate.shadow_color = Color(0.015, 0.015, 0.02, 0.28)
		plate.shadow_size = 8
		plate.content_margin_left = 12.0
		plate.content_margin_right = 12.0
		plate.content_margin_top = 1.0
		plate.content_margin_bottom = 3.0
		_label.add_theme_stylebox_override(&"normal", plate)
		add_child(_label)
		_box = Control.new()
		_box.custom_minimum_size = Vector2(size, size)
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.draw.connect(_draw_box)
		add_child(_box)

	func set_done() -> void:
		done = true
		_label.add_theme_color_override(&"font_color", DIM)
		_box.queue_redraw()

	func set_failed() -> void:
		failed = true
		_label.text = "%s — FAILED" % text
		_label.add_theme_color_override(&"font_color", Color(0.95, 0.48, 0.42, 0.82))
		_box.queue_redraw()

	func _draw_box() -> void:
		var s := _box.size
		var r := Rect2(Vector2(2, 2), s - Vector2(4, 4))
		var colour := Color(0.95, 0.48, 0.42, 0.82) if failed else (DIM if done else WHITE)
		_box.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color(0, 0, 0, 0.6), false, 3.0)
		_box.draw_rect(r, colour, false, 2.0)
		if failed:
			_box.draw_line(r.position + r.size * Vector2(0.22, 0.22), r.position + r.size * Vector2(0.78, 0.78), colour, 3.0)
			_box.draw_line(r.position + r.size * Vector2(0.78, 0.22), r.position + r.size * Vector2(0.22, 0.78), colour, 3.0)
		elif done:
			_box.draw_polyline(PackedVector2Array([r.position + r.size * Vector2(0.18, 0.52),
					r.position + r.size * Vector2(0.42, 0.78), r.position + r.size * Vector2(0.84, 0.2)]),
					Color(0.55, 0.95, 0.6), 3.0)
