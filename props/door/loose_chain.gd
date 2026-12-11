class_name LooseChain
extends Node3D
## The loose end of a chain hanging from the compound gate's middle rail
## (props kit Gate_Chain_Loose: a noose round one bar and a 45 cm tail, both
## pivoted on the rail's yard-side top edge). Nothing locks the gate with it
## (owner's playtest list, 7 Dec 2026, point 10: the gate bangs shut behind
## him and stays unlocked; "the chain swings"). The tail swings about the rail
## like a pendulum when the gate is slammed or moved (door.gd), and settles.
## Visual only: its meshes are in group visual_only.

## The tail's length, pivot to its end (it sets the pendulum's period, 1.35 s).
const LENGTH := 0.45
## How fast a swing dies away (per second).
const DAMPING := 1.1

## Radians about the rail (its local Z); 0 hanging straight down.
var angle: float = 0.0
## Radians per second.
var speed: float = 0.0
## How many times it has been set swinging, and the hardest kick (tests: a
## slam kicks it about 3.5 rad/s, pushing the gate open about 1).
var swings: int = 0
var strongest: float = 0.0

var _tail: Node3D


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.add_to_group(&"visual_only")
		if not String(mesh.name).contains("Noose"):
			_tail = mesh
	set_physics_process(false)


## Sets it swinging: `kick` in radians per second, signed (+ toward the
## leaf's +X face).
func swing(kick: float) -> void:
	speed += kick
	swings += 1
	strongest = maxf(strongest, absf(kick))
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	speed += (-9.81 / LENGTH * sin(angle) - DAMPING * speed) * delta
	angle += speed * delta
	if absf(angle) < 0.002 and absf(speed) < 0.01:
		angle = 0.0
		speed = 0.0
		set_physics_process(false)
	if _tail:
		_tail.rotation.z = angle
