class_name Interactor
extends RayCast3D
## Finds the Interactable the camera is pointing at and keeps the HUD prompt
## in sync. Walls (layer "world") block the ray, so you can't interact through
## them. Set `enabled = false` to suspend it (the Player does this when locked).

const LAYER_WORLD := 1 << 0

var current: Interactable = null
var _shown_prompt: String = ""


func _ready() -> void:
	collide_with_areas = true
	collide_with_bodies = true
	collision_mask = LAYER_WORLD | Interactable.LAYER_INTERACTABLE


func _physics_process(_delta: float) -> void:
	var target: Interactable = null
	if enabled and is_colliding():
		target = get_collider() as Interactable
		if target and not target.enabled:
			target = null
	current = target
	_set_prompt(target.prompt if target else "")


## Interacts with whatever is in focus. Returns true if something was there.
func try_interact(by: Node3D) -> bool:
	if current == null or not current.enabled:
		return false
	current.interact(by)
	return true


func _set_prompt(text: String) -> void:
	if text == _shown_prompt:
		return
	_shown_prompt = text
	Events.interaction_prompt_changed.emit(text)
