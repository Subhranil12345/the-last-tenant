class_name NotePaper
extends Node3D
## A sheet from a ruled pad with something written on it by hand: the paper of
## a PaperNote on its wall and in his hands (ItemInspector calls write()).
## Origin = the middle of its back; it faces +Z.

const SIZE := Vector2(0.148, 0.208)
const HAND: Font = preload("res://assets/fonts/yomogi/Yomogi-Regular.ttf")
const PAPER: Material = preload("res://props/decor/note_paper.tres")
const LETTER := 0.0122
const FONT_SIZE := 64
const TO_A_LINE := 9
## These never begin a line.
const NEVER_FIRST := "。、」）ー？！っゃゅょ"
## The pad's rules (tools/textures/make_signs.py paper()): the first one's
## distance from the top edge, and the gap between two. He writes on every other.
const FIRST_RULE := 0.0293
const RULE := 0.00983
const MARGIN := 0.013
const INK := Color(0.05, 0.055, 0.09)


## Writes the item's first text on it, in Japanese (its English is the HUD's:
## SignReader).
func write(item: ItemData) -> void:
	for child in get_children():
		child.queue_free()
	var sheet := MeshInstance3D.new()
	sheet.name = "Paper"
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.material = PAPER
	sheet.mesh = quad
	sheet.position.z = 0.0012
	sheet.add_to_group(&"visual_only")
	add_child(sheet)
	if item == null or item.text_keys.is_empty():
		return
	var words := Label3D.new()
	words.name = "Words"
	words.font = HAND
	words.font_size = FONT_SIZE
	words.pixel_size = LETTER / FONT_SIZE
	words.text = lines_of(TextTable.ja(String(item.text_keys[0])))
	words.line_spacing = 2.0 * RULE / words.pixel_size - HAND.get_height(FONT_SIZE)
	words.modulate = INK
	words.shaded = true
	words.double_sided = false
	words.outline_size = 0
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# Left-aligned, a Label3D's words begin at its origin: the sheet's margin.
	words.position = Vector3(MARGIN - SIZE.x / 2.0,
		SIZE.y / 2.0 - FIRST_RULE - RULE + (HAND.get_ascent(FONT_SIZE) + 6.0) * words.pixel_size, 0.0022)
	words.rotation.z = 0.007
	add_child(words)


## The text broken into lines that fit the pad.
static func lines_of(text: String) -> String:
	var lines: PackedStringArray = []
	for part in text.split("\n"):
		var line := ""
		for i in part.length():
			if line.length() >= TO_A_LINE and not NEVER_FIRST.contains(part[i]):
				lines.append(line)
				line = ""
			line += part[i]
			if part[i] == "。":                                # a new sentence on a new line
				lines.append(line)
				line = ""
		if not line.is_empty():
			lines.append(line)
	return "\n".join(lines)
