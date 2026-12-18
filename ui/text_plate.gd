class_name TextPlate
extends Control
## A soft dark plate behind a piece of HUD text (a cold playtest, 18 Dec 2026:
## subtitles and prompts vanished over bright walls and in dark rooms, and an
## inspected paper floated over the room unread). It is a sibling drawn just
## before `target`, takes the target's fade, and fits what the target shows
## (a RichTextLabel's lines; a container's visible children) with `padding`
## round it, its edge feathered.

## The text it sits behind.
@export var target: Control
@export var padding: Vector2 = Vector2(26.0, 9.0)
@export var colour: Color = Color(0.015, 0.015, 0.02, 0.5)
## How soft its edge is (pixels).
@export var feather: int = 14

var _box := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.bg_color = colour
	_box.set_corner_radius_all(feather)
	_box.shadow_color = Color(colour, colour.a * 0.7)
	_box.shadow_size = feather
	_box.anti_aliasing = true


func _process(_delta: float) -> void:
	if target == null:
		return
	modulate.a = target.modulate.a
	visible = target.visible and target.modulate.a > 0.01
	if visible:
		queue_redraw()


## Where the target's text is, in the target's own frame (an empty rect when
## it shows nothing).
func content_rect() -> Rect2:
	var rich := target as RichTextLabel
	if rich:
		if rich.get_parsed_text().strip_edges().is_empty():
			return Rect2()
		var size := Vector2(rich.get_content_width(), rich.get_content_height())
		var y := 0.0
		match rich.vertical_alignment:
			VERTICAL_ALIGNMENT_CENTER:
				y = (rich.size.y - size.y) * 0.5
			VERTICAL_ALIGNMENT_BOTTOM:
				y = rich.size.y - size.y
		return Rect2(Vector2((rich.size.x - size.x) * 0.5, y), size)        # its lines are [center]ed
	var out := Rect2()
	for child in target.get_children():
		var shown := child as Control
		if shown == null or not shown.visible:
			continue
		var label := shown as Label
		if label and label.text.strip_edges().is_empty():
			continue
		var r := Rect2(shown.position, shown.size)
		out = r if out.size == Vector2.ZERO else out.merge(r)
	return out


## The plate, in this node's frame.
func plate_rect() -> Rect2:
	var r := content_rect()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return Rect2()
	var to_me := get_global_transform().affine_inverse() * target.get_global_transform()
	return (to_me * r).grow_individual(padding.x, padding.y, padding.x, padding.y)


func _draw() -> void:
	var r := plate_rect()
	if r.size != Vector2.ZERO:
		draw_style_box(_box, r)


## Puts a plate behind `text`: a sibling just before it.
static func behind(text: Control) -> TextPlate:
	var plate := TextPlate.new()
	plate.name = "%sPlate" % text.name
	plate.target = text
	var parent := text.get_parent()
	parent.add_child(plate)
	parent.move_child(plate, text.get_index())
	return plate
