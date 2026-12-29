class_name PhoneMap
extends Control
## The phone's maps view: the streets around, a blue dot where he stands
## (pointing where he faces), the walking route in blue, and the shared
## place's pin. Drawn from a PhoneMapData, north up, fitted to the route.

const BG := Color(0.13, 0.14, 0.15)
const BLOCK := Color(0.2, 0.21, 0.22)
const PAVEMENT := Color(0.27, 0.28, 0.29)
const ROAD := Color(0.36, 0.37, 0.38)
const PLACE := Color(0.42, 0.33, 0.2)
const GROUNDS := Color(0.26, 0.24, 0.2)
const ROUTE := Color(0.27, 0.56, 1.0)
const PIN := Color(0.86, 0.22, 0.2)
const CLOSED := Color(0.9, 0.25, 0.22)
## Metres of street shown around the route on every side.
const MARGIN_M := 14.0

@export var data: PhoneMapData

## Where he stands (world x, z) and which way he faces (radians, world yaw).
var you := Vector2.ZERO
var heading := 0.0
var route := PackedVector2Array()


## Puts him on the map and works out the route.
func show_position(position_xz: Vector2, yaw: float) -> void:
	you = position_xz
	heading = yaw
	route = data.route_from(you) if data else PackedVector2Array()
	queue_redraw()


func route_length() -> float:
	return PhoneMapData.path_length(route)


## The world rectangle on screen: the route, him and the place, with a margin,
## stretched to the control's shape.
func view_rect() -> Rect2:
	if data == null:
		return Rect2(you, Vector2.ONE)
	var box := Rect2(you, Vector2.ZERO).merge(data.destination_block)
	for p in route:
		box = box.expand(p)
	box = box.grow(MARGIN_M)
	var aspect := maxf(size.x, 1.0) / maxf(size.y, 1.0)
	if box.size.x / box.size.y < aspect:
		var w := box.size.y * aspect
		box = Rect2(box.position.x - (w - box.size.x) / 2.0, box.position.y, w, box.size.y)
	else:
		var h := box.size.x / aspect
		box = Rect2(box.position.x, box.position.y - (h - box.size.y) / 2.0, box.size.x, h)
	return box


func to_screen(world: Vector2) -> Vector2:
	var view := view_rect()
	return (world - view.position) / view.size * size


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if data == null:
		return
	var view := view_rect()
	var px_per_m := size.x / view.size.x
	var rect_of := func(r: Rect2) -> Rect2:
		return Rect2(to_screen(r.position), r.size * px_per_m)
	for r in data.pavements:
		draw_rect(rect_of.call(r), PAVEMENT)
	for r in data.roads:
		draw_rect(rect_of.call(r), ROAD)
	for r in data.blocks:
		draw_rect((rect_of.call(r) as Rect2).grow(-1.0), BLOCK)
	draw_rect(rect_of.call(data.destination_grounds), GROUNDS)
	draw_rect(rect_of.call(data.destination_block), PLACE)
	for r in data.closures:
		draw_rect(rect_of.call(r), CLOSED)
	if route.size() >= 2:
		var pts := PackedVector2Array()
		for p in route:
			pts.append(to_screen(p))
		draw_polyline(pts, Color(0.1, 0.25, 0.55), 14.0, true)
		draw_polyline(pts, ROUTE, 9.0, true)
	# The pin over the way in, its name beside it.
	var font := ThemeDB.fallback_font
	var end := to_screen(route[route.size() - 1]) if not route.is_empty() else to_screen(data.destination_block.get_center())
	var head := end + Vector2(0, -34)
	draw_colored_polygon(PackedVector2Array([end, head + Vector2(-13, 6), head + Vector2(13, 6)]), PIN)
	draw_circle(head, 17.0, PIN)
	draw_circle(head, 7.0, Color.WHITE)
	var name_at := head + Vector2(-font.get_string_size(data.destination_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 2.0, -28)
	name_at.x = clampf(name_at.x, 8.0, size.x - 8.0 - font.get_string_size(data.destination_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	draw_string_outline(font, name_at, data.destination_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, BG)
	draw_string(font, name_at, data.destination_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.93, 0.88))
	# Him: a blue dot with a white ring and a wedge where he faces.
	var dot := to_screen(you)
	var facing := Vector2(-sin(heading), -cos(heading))      # world forward (-Z turned by yaw), as (x, z)
	var side := Vector2(-facing.y, facing.x)
	draw_colored_polygon(PackedVector2Array([dot + facing * 34.0, dot + side * 14.0, dot - side * 14.0]),
		Color(ROUTE, 0.55))
	draw_circle(dot, 15.0, Color.WHITE)
	draw_circle(dot, 11.0, ROUTE)
