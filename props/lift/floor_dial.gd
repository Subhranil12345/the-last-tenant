@tool
class_name FloorDial
extends Node3D
## Floor indicator over a landing doorway (props/lift/floor_dial.tscn): a
## mechanical dial, driven by the car, so it keeps pointing where the car stopped
## when the power went. Its numbers are shaded Label3Ds (read by torchlight, not
## glowing); the needle is the kit's Lift_Floor_Dial_Needle, turned about the
## dial's axis. @tool, so the editor shows the needle where the game has it.

## The dial's marks, left to right, by the building's own floor names (the
## marks' painted text reads one floor up, B 1 2 3 4 5: the Japanese count, D3).
const FLOORS: Array[String] = ["B", "G", "1", "2", "3", "4"]
## Where each mark sits, in degrees from the dial's right (+X) toward its top.
const MARK_ANGLES: Array[float] = [160.0, 132.0, 104.0, 76.0, 48.0, 20.0]

## The floor the needle points at: one of FLOORS.
@export var showing: String = "3":
	set(value):
		showing = value
		if is_node_ready():
			_point()


func _ready() -> void:
	_point()


## The needle's turn about the dial's axis for a floor (radians; 0 = straight up).
static func needle_angle(floor_name: String) -> float:
	return deg_to_rad(MARK_ANGLES[FLOORS.find(floor_name)] - 90.0)


## Points at the car `storey` floors over the ground floor's (-1 the
## basement), between the marks while it moves: the car drives the dial
## (props/lift/lift_shaft.gd). `showing` becomes the nearest floor's.
func point_at_storey(storey: float) -> void:
	var at := clampf(storey + 1.0, 0.0, float(FLOORS.size() - 1))
	var nearest := FLOORS[roundi(at)]
	if showing != nearest:
		showing = nearest
	var lo := floori(at)
	var hi := mini(lo + 1, FLOORS.size() - 1)
	var degrees := lerpf(MARK_ANGLES[lo], MARK_ANGLES[hi], at - lo)
	($Needle as Node3D).rotation = Vector3(0.0, 0.0, deg_to_rad(degrees - 90.0))


func _point() -> void:
	if not FLOORS.has(showing):
		push_warning("FloorDial: no mark '%s' on the dial" % showing)
		return
	($Needle as Node3D).rotation = Vector3(0.0, 0.0, needle_angle(showing))
