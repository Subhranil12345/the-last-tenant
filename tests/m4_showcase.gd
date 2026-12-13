extends "res://tests/snapshot_tour.gd"
## The Japanese conversion's characters (milestone M4), as the game draws
## them, for the owner's review: the protagonist (a Japanese YouTuber), Maya
## (Kuroda Maya, her ghost) and the Occupant (in a resident's clothes), each
## under the ground-floor corridor's lamps and by torch. It renders, so it
## needs a window:
##
##   Godot_console.exe --path . res://tests/m4_showcase.tscn
##
## Writes docs/snapshots/m4/.

const SPOT := Vector3(6.0, 0.0, -0.8)        # the ground-floor corridor, lamps on
const LOOK_FROM := Vector3(-4.0, 0.0, 0.0)   # they face west, down the corridor


func _default_out() -> String:
	return "res://docs/snapshots/m4/"


func _index_heading() -> String:
	return ("# Matsubara Heights, M4: the characters (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/m4_showcase.tscn in the game, with its materials and lamps (1600 x 900).")


func _tour() -> void:
	var everyone := (1 << 20) - 1
	_cam.cull_mask = everyone & ~CameraLayers.bit(CameraLayers.EYE_ONLY)
	_player.global_position = Vector3(-30.0, ROAD_Y + 0.05, 61.2)
	# --- Him: his own body (StandInMan, the model the TV feed sees) -------------
	var body := _level.get_node("Player/Body") as StandInMan
	body.seen_by(1, true)
	body.follow = null
	body.global_position = SPOT
	body.rotation.y = atan2(-LOOK_FROM.x, -LOOK_FROM.z)
	body.holds_camcorder = false
	body.walking = false
	await _seconds(0.8)
	await _shot("him_front", "Him: a Japanese paranormal YouTuber, under the corridor's lamps",
		SPOT + Vector3(-2.6, 1.3, 0.2), SPOT + Vector3.UP * 0.95, false)
	await _shot("him_face", "His face, close", SPOT + Vector3(-0.65, 1.62, 0.12), SPOT + Vector3.UP * 1.6, false)
	await _shot("him_three_q", "Three-quarter: rain jacket, the shirt's hem, cargo trousers, the camera sling",
		SPOT + Vector3(-1.9, 1.3, 1.6), SPOT + Vector3.UP * 0.95, false)
	await _shot("him_back", "From behind", SPOT + Vector3(2.4, 1.4, 0.3), SPOT + Vector3.UP * 0.95, false)
	await _shot("him_torch", "By torch", SPOT + Vector3(-1.7, 1.55, 0.25), SPOT + Vector3.UP * 1.2, true)
	body.global_position = Vector3(-30.0, ROAD_Y, 70.0)
	# --- Maya --------------------------------------------------------------------
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	ghost.appear(SPOT, SPOT + LOOK_FROM)
	await _seconds(0.6)
	await _shot("maya_front", "Maya, her ghost: faded blouse, thin cardigan, long skirt, bare feet",
		SPOT + Vector3(-2.6, 1.3, 0.25), SPOT + Vector3.UP * 0.9, false)
	await _shot("maya_face", "Her face, close (the hair over it)", SPOT + Vector3(-0.7, 1.5, 0.1), SPOT + Vector3.UP * 1.45, true)
	await _shot("maya_back", "From behind: her hair to the middle of her back", SPOT + Vector3(2.3, 1.5, -0.3),
		SPOT + Vector3.UP * 1.1, false)
	ghost.play(&"Warn")
	await _seconds(1.0)
	await _shot("maya_warn", "Her warning: her hand raised, palm out (stop)", SPOT + Vector3(-2.2, 1.45, 0.35),
		SPOT + Vector3.UP * 1.2, true)
	ghost.play(&"HeadRaise")
	await _seconds(0.15)
	await _shot("maya_head_down", "Head hung, the moment before it comes up", SPOT + Vector3(-1.5, 1.5, 0.2),
		SPOT + Vector3.UP * 1.35, true)
	ghost.vanish()
	# --- The Occupant --------------------------------------------------------------
	var occupant := _level.get_node("Occupant") as Occupant
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(SPOT, SPOT + LOOK_FROM)
	await _seconds(0.6)
	await _shot("occupant_front", "The Occupant: a resident's cardigan and slacks, too short on it, soaked near black",
		SPOT + Vector3(-3.0, 1.5, 0.2), SPOT + Vector3.UP * 1.0, false)
	await _shot("occupant_torch", "By torch, close: no face", SPOT + Vector3(-1.5, 1.65, 0.25), SPOT + Vector3.UP * 1.3, true)
	occupant.play(&"Walk")
	await _seconds(0.4)
	await _shot("occupant_walk", "Walking", SPOT + Vector3(-0.4, 1.4, 2.6), SPOT + Vector3.UP * 1.0, true)
	occupant.vanish()
