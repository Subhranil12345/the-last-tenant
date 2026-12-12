class_name TextTable
extends RefCounted
## The game's words, in Japanese with their English layer: every sign, paper,
## mark on a wall and spoken line (the owner's Japanese brief, approved
## 13 Dec 2026). One table, res://story/text/text_table.json, keyed by id
## ("sign.vacant", "line.he.who"); nothing in a scene or a texture spells a
## string of its own. Every Japanese string is a draft until a native
## speaker has proofread it (its "status").
##
## Kinds pick the face: "sign", "line" and "ui" are drawn in Noto Sans JP,
## "document" and "graffiti" (written by a hand) in Yomogi.

const PATH := "res://story/text/text_table.json"
const KINDS: Array[String] = ["sign", "document", "graffiti", "line", "ui"]
## Every entry carries these.
const REQUIRED: Array[String] = ["kind", "ja", "en", "where", "status"]
const SIGN_FONT := "res://assets/fonts/noto_sans_jp/NotoSansJP-Variable.ttf"
const HAND_FONT := "res://assets/fonts/yomogi/Yomogi-Regular.ttf"
const HAND_KINDS: Array[String] = ["document", "graffiti"]

static var _strings: Dictionary = {}
static var _loaded: bool = false


## Every entry, key -> {kind, ja, en, ...}. Read once.
static func strings() -> Dictionary:
	if not _loaded:
		_loaded = true
		_strings = _read(PATH)
	return _strings


## Reads a table file; empty (with an error) if it is missing or malformed.
static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("TextTable: cannot open %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not (parsed as Dictionary).get("strings") is Dictionary:
		push_error("TextTable: %s has no \"strings\" table" % path)
		return {}
	return (parsed as Dictionary)["strings"]


static func has(key: String) -> bool:
	return strings().has(key)


static func keys() -> Array[String]:
	var out: Array[String] = []
	for key: Variant in strings():
		out.append(str(key))
	out.sort()
	return out


## The entry for a key, or an empty dictionary (with an error) if there is none.
static func entry(key: String) -> Dictionary:
	var found: Variant = strings().get(key)
	if not found is Dictionary:
		push_error("TextTable: no string \"%s\"" % key)
		return {}
	return found


## The Japanese text (what the world shows or says).
static func ja(key: String) -> String:
	return str(entry(key).get("ja", "[missing: %s]" % key))


## The English layer (subtitle, examine caption).
static func en(key: String) -> String:
	return str(entry(key).get("en", "[missing: %s]" % key))


static func kind(key: String) -> String:
	return str(entry(key).get("kind", ""))


## The face a string is drawn in: hand-written kinds in the hand face,
## everything else in the sign face.
static func font_path(key: String) -> String:
	return HAND_FONT if HAND_KINDS.has(kind(key)) else SIGN_FONT


static func font(key: String) -> Font:
	return load(font_path(key)) as Font


## The characters of `text` that `face` cannot draw (spaces and line breaks
## are not counted), each once, in order of first use.
static func missing_chars(face: Font, text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == " " or c == "\n" or out.contains(c):
			continue
		if not face.has_char(text.unicode_at(i)):
			out += c
	return out


## What is wrong with the table, one line per fault (empty when it is sound):
## a missing field, an unknown kind, a status that is not "draft" or
## "proofread", a key whose prefix does not match its kind.
static func problems(table: Dictionary = strings()) -> Array[String]:
	var out: Array[String] = []
	if table.is_empty():
		out.append("the table is empty")
	var prefix := {"sign": "sign.", "document": "doc.", "graffiti": "graffiti.", "line": "line.", "ui": "ui."}
	for key: Variant in table:
		var e: Variant = table[key]
		if not e is Dictionary:
			out.append("%s is not an entry" % key)
			continue
		var d := e as Dictionary
		for field in REQUIRED:
			if str(d.get(field, "")).strip_edges().is_empty():
				out.append("%s has no %s" % [key, field])
		var k := str(d.get("kind", ""))
		if not KINDS.has(k):
			out.append("%s has an unknown kind \"%s\"" % [key, k])
		elif not str(key).begins_with(str(prefix[k])):
			out.append("%s is a %s but is not keyed %s..." % [key, k, prefix[k]])
		if not ["draft", "proofread"].has(str(d.get("status", ""))):
			out.append("%s has status \"%s\" (draft or proofread)" % [key, d.get("status", "")])
		if k == "line" and str(d.get("speaker", "")).is_empty():
			out.append("%s is a line with no speaker" % key)
	return out
