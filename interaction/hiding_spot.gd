class_name HidingSpot
extends Node3D
## Somewhere the player can shut himself in while he is chased
## (levels/part1/chase.gd): the steel almirahs (props/almirah) and the
## basement's garbage drum (props/drum). Interact in front of it to hide,
## again to come out. The ghost searches them with search_open(). A subclass
## does the moving parts and the sounds.

signal hidden(player: Player)
signal came_out(player: Player)

## Who is inside, or null.
var occupant: Player
## Opened (by him getting in or out, or by her). Shut with him inside, he is hidden.
var is_open: bool = false


## The ghost opens it. Returns who was inside (or null): she has found him.
func search_open() -> Player:
	return occupant


## Shut and empty, as it stands at the start (a checkpoint restart).
func reset() -> void:
	pass
