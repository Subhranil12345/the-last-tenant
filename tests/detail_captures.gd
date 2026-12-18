extends "res://tests/room_captures.gd"
## The details of 18 Dec 2026 (owner: "add photos to the photo frames ... add
## proper detailing for the scares ... the drawers in the cupboard and all
## that should be openable") as he sees them, by his torch upstairs: the
## scare props as now built, the furniture opened, what is kept in it, the
## prints in the frames. For checking by eye what the audits cannot see. It
## renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/detail_captures.tscn [-- --stage=details]
##
## Writes docs/snapshots/details/<stage>/ (1600 x 900).

var _detail_stage := "details"


func _default_out() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_detail_stage = arg.trim_prefix("--stage=")
	return "res://docs/snapshots/details/%s/" % _detail_stage


func _index_heading() -> String:
	return ("# Matsubara Heights: the details of 18 Dec 2026: %s (%s)\n\n" % [_detail_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/detail_captures.tscn through the player's own camera. Placeholder sounds are marked in PROGRESS.md.")


func _open_all(path: String, seconds: float = 0.2) -> void:
	var piece := _level.get_node(path) as OpenableParts
	for key: StringName in piece.parts:
		piece.open_part(String(key).get_slice("_", String(key).get_slice_count("_") - 1), seconds)
	await _seconds(seconds + 0.3)


func _tour() -> void:
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true

	# The gate's intercom.
	var intercom := _level.get_node("Building/Investigation/Intercom") as Intercom
	(_level.get_node("WayIn") as WayIn).intercom_blinked = true
	await _stand(Vector3(2.75, 0.0, 14.75), intercom.global_position)
	await _take("intercom", "The gate's intercom: stainless plate under a rain hood, camera, speaker, the call button in its ring, 呼出")
	intercom.blink(1, 2.0)
	await _seconds(0.4)
	await _take("intercom_lit", "Its call ring lit (S1: once, by itself)")
	await _seconds(2.0)

	# The prints in the corridors' frames (lit: the power is on on arrival).
	for frame: String in ["G_LobbyPortrait", "F1_Family", "F1_Couple", "F3_Family", "F3_Elder"]:
		var photo := _level.get_node("Building/Frames/" + frame) as Node3D
		await _stand(photo.global_position + photo.global_basis.z * 1.1 - Vector3.UP * 1.6, photo.global_position)
		await _take("frame_" + frame.to_lower(), "The print in %s's frame" % frame)

	# The lobby: the letterboxes and the shoe cabinet, opened.
	var mail := _level.get_node("Building/Clutter/G_Mailboxes") as Node3D
	await _stand(mail.global_position + mail.global_basis.z * 1.3 + Vector3(0.3, 0.0, 0.0), mail.global_position + Vector3.UP * 1.15)
	await _take("letterboxes", "The letterboxes, shut (vacant flats' slots taped over)")
	await _open_all("Building/Clutter/G_Mailboxes")
	await _take("letterboxes_open", "Every door opens: 407's box full of old post, a flyer here and there")
	var shoes := _level.get_node("Building/Clutter/G_ShoeCabinet") as Node3D
	await _open_all("Building/Clutter/G_ShoeCabinet")
	await _stand(shoes.global_position + shoes.global_basis.z * 1.4, shoes.global_position + Vector3.UP * 0.5)
	await _take("shoe_cabinet_open", "The shoe cabinet opened: shoes left behind, a child's red pair alone")

	# Upstairs the flats are dark: his torch is his light.
	_player.flashlight.set_on(true, false)

	# 103: the fusuma, the closet and what is kept in it, the nightstand's drawer.
	var fusuma := _level.get_node("Building/Flats/Flat103/BedroomDoor") as SlidingDoor
	fusuma.slide(false, 0.1)
	await _stand(Vector3(13.0, 3.0, 5.9), fusuma.global_position + Vector3.UP * 1.0)
	await _seconds(0.6)
	await _take("fusuma", "103's bedroom fusuma, shut: printed paper (seigaiha), lacquered frame, its pull")
	fusuma.slide(true, 0.1)
	await _seconds(0.5)
	var closet := _level.get_node("Building/Flats/Flat103/Closet") as Closet
	await _stand(Vector3(11.0, 3.0, 4.7), closet.global_position + Vector3(0.0, 1.0, 0.0))
	await _take("closet_shut", "The closet shut: its fusuma printed with rings (shippo)")
	await _stand(Vector3(11.3, 3.0, 4.9), closet.global_position + Vector3(0.0, 1.45, 0.2))
	closet.rattle(1)
	await _seconds(0.9)
	await _take("closet_dust", "Something inside bangs it: dust shaken out of the top track")
	await _seconds(1.5)
	closet.slide(true, 0.3)
	await _seconds(0.6)
	await _stand(Vector3(10.95, 3.0, 5.4), closet.global_position + Vector3(-0.3, 0.9, 0.3))
	await _take("closet_open", "Open: plywood inside, futon and quilt folded on the shelf, pillows, the clothes case under them")
	await _open_all("Building/Flats/Flat103/Furniture/ClosetCase")
	await _stand(Vector3(10.95, 3.0, 5.25), closet.global_position + Vector3(-0.2, 0.25, 0.45))
	await _take("closet_case_open", "The clothes case's drawers pulled out: clothes folded in each")
	var stand := _level.get_node("Building/Flats/Flat103/Furniture/Nightstand") as Node3D
	await _open_all("Building/Flats/Flat103/Furniture/Nightstand")
	await _stand(stand.global_position + stand.global_basis.z * 0.9 + Vector3(0.25, 0.0, 0.0), stand.global_position + Vector3.UP * 0.45)
	await _take("nightstand_open", "The nightstand's drawer: a bundle of letters, a glasses case")
	var group := _level.get_node("Building/Flats/Flat103/Walls/PortraitGroup") as Node3D
	await _stand(Vector3(13.6, 3.0, 3.6), group.global_position + Vector3(0.0, 0.0, 0.55))
	await _take("portraits_103", "103's portraits over the sofa")

	# 203: the frosted door; the cupboard opened.
	var frosted := _level.get_node("Building/Flats/Flat203/BedroomDoor") as SlidingDoor
	await _stand(Vector3(13.2, 6.0, 5.9), frosted.global_position + Vector3.UP * 1.1)
	await _take("frosted_door", "203's bedroom door: a Showa glass door, figured glass over a wooden kick panel")
	frosted.slide(true, 0.2)
	await _seconds(0.5)
	var cupboard := _level.get_node("Building/Flats/Flat203/Furniture/Cupboard") as Node3D
	await _open_all("Building/Flats/Flat203/Furniture/Cupboard")
	await _stand(cupboard.global_position + cupboard.global_basis.z * 1.0 + cupboard.global_basis.x * 0.45,
		cupboard.global_position + cupboard.global_basis.z * 0.35 + Vector3.UP * 0.85)
	await _take("cupboard_open", "203's cupboard: drawer and door open (candles and matches, letters)")

	# 303: the portraits, upside down.
	var pair := _level.get_node("Building/Flats/Flat303/Walls/PortraitPair") as Node3D
	await _stand(Vector3(12.4, 9.0, 5.6), pair.global_position)
	await _take("portraits_303", "303's portraits, hung upside down")

	# 305: the steel desk, opened.
	var desk := _level.get_node("Building/Flats/Flat305/Furniture/Desk") as Node3D
	await _open_all("Building/Flats/Flat305/Furniture/Desk")
	await _stand(desk.global_position + desk.global_basis.z * 1.25 + desk.global_basis.x * 0.7,
		desk.global_position + desk.global_basis.z * 0.55 + desk.global_basis.x * 0.7 + Vector3.UP * 0.5)
	await _take("desk_open", "305's steel desk, every drawer and slide out")
