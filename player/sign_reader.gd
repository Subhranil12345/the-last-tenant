class_name SignReader
extends Node
## What the Japanese he looks at says (owner, 18 Dec 2026: "give subtitles for
## the japanese texts so that the user can know what is written on it"). Every
## printed sign in the world is a Label3D in the text table's words (M5:
## building_test fails one that is not), and every graffiti is a Decal with
## its `text_key`; when he looks at one near enough to read, facing him, with
## nothing between, its words go to the HUD in Japanese and English
## (Events.sign_read), and go again shortly after he looks away. Papers he
## picks up show theirs in the inspector already (ItemData.text_keys); a note
## pinned to a wall (PaperNote) is read where it hangs, too.
##
## A child of the Player; it reads through his camera.

## How often it looks (seconds).
const EVERY := 0.1
## How far a sign can be read, in heights of its letters (one line).
const READ_HEIGHTS := 40.0
const READ_MIN := 2.5
const READ_MAX := 10.0
## Looked at: within the sign's own half-size of the middle of his view, plus this.
const AIM_SLACK_DEGREES := 3.5
## Faced: how square on to its face he must be (1 dead on, 0 edge on).
const FACING := 0.3
## Seconds the words stay after he looks away.
const LINGER := 0.8

## The signs it knows: {node, key, normal (local axis of its face), height (m, one line), half (m)}.
var signs: Array[Dictionary] = []
## The key of the sign he reads now ("" none).
var reading: String = ""

var _player: Player
var _index: Dictionary = {}
var _wait: float = 0.0
var _away: float = 0.0


func _ready() -> void:
	_player = get_parent() as Player
	for key in TextTable.keys():
		if TextTable.kind(key) in ["sign", "graffiti", "document"]:
			_index[_plain(TextTable.ja(key))] = key
	get_tree().node_added.connect(_on_node_added)
	_gather.call_deferred()


## Every sign in the tree now (and those added later, by node_added).
func _gather() -> void:
	signs.clear()
	for node in get_tree().root.find_children("*", "Label3D", true, false):
		_consider(node)
	for node in get_tree().root.find_children("*", "Decal", true, false):
		_consider(node)


func _on_node_added(node: Node) -> void:
	if node is Label3D or node is Decal:
		_consider.call_deferred(node)


func _consider(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	for known in signs:
		if known["node"] == node:
			return
	var label := node as Label3D
	if label:
		if label.get_meta(&"unread", false):
			return                                       # a switch's 入 / 切: its meaning is in the thing itself
		var key: String = _index.get(_plain(label.text), "")
		if key.is_empty():
			return
		# Its letters' size from the font (a Japanese letter is as wide as it
		# is tall); its face is its +Z.
		var lines := label.text.strip_edges().split("\n")
		var longest := 0
		for line in lines:
			longest = maxi(longest, line.strip_edges().length())
		var size := label.global_basis.get_scale().y * label.font_size * label.pixel_size
		signs.append({"node": label, "key": key, "normal": Vector3.BACK, "height": size,
			"half": maxf(longest, lines.size()) * size * 0.5})
		return
	var decal := node as Decal
	if decal and decal.has_meta(&"text_key") and TextTable.has(String(decal.get_meta(&"text_key"))):
		var normal: Vector3 = decal.get_meta(&"wall_normal", Vector3.ZERO)
		signs.append({"node": decal, "key": String(decal.get_meta(&"text_key")), "normal": normal, "world_normal": true,
			"height": decal.size.z * 0.6, "half": maxf(decal.size.x, decal.size.z) * 0.5})


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _player == null or _player.camera == null:
		return
	_wait = EVERY
	var key := _looked_at()
	if not key.is_empty():
		_away = 0.0
		if key != reading:
			reading = key
			Events.sign_read.emit(TextTable.ja(key), TextTable.en(key))
		return
	if reading.is_empty():
		return
	_away += EVERY
	if _away >= LINGER:
		reading = ""
		Events.sign_read.emit("", "")


## The key of the sign he is reading now ("" none).
func _looked_at() -> String:
	var eye := _player.camera.global_transform
	var ahead := -eye.basis.z
	var best := ""
	var best_score := INF
	var best_at := Vector3.ZERO
	for s in signs:
		if not is_instance_valid(s["node"]):
			continue                                     # it has left the world since
		var node := s["node"] as Node3D
		if not node.is_visible_in_tree():
			continue
		var at := node.global_position
		var to := at - eye.origin
		var distance := to.length()
		var reach := clampf(float(s["height"]) * READ_HEIGHTS, READ_MIN, READ_MAX)
		if distance > reach or distance < 0.2:
			continue
		var face: Vector3 = s["normal"] if s.get("world_normal", false) else (node.global_basis * Vector3(s["normal"])).normalized()
		if face.dot(-to / distance) < FACING:
			continue
		var off := rad_to_deg(ahead.angle_to(to))
		var allowed := rad_to_deg(atan2(float(s["half"]), distance)) + AIM_SLACK_DEGREES
		if off > allowed:
			continue
		var score := off / allowed
		if score < best_score:
			best_score = score
			best = s["key"]
			best_at = at
	if best.is_empty() or not _clear(eye.origin, best_at):
		return ""
	return best


## Nothing solid between his eyes and the sign but the wall it is on.
func _clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [_player.get_rid()]
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < 0.15


static func _plain(text: String) -> String:
	return text.replace("\n", "").replace(" ", "").replace("　", "").strip_edges()
