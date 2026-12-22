extends "res://tests/snapshot_tour.gd"
## The Japanese conversion's M5 dressing as it stands, for checking by eye and
## for the owner: signs (the text table's words in Noto Sans JP), and later the
## graffiti, props and materials. It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/m5_captures.tscn
##
## Writes docs/snapshots/m5/.


func _default_out() -> String:
	return "res://docs/snapshots/m5/"


func _index_heading() -> String:
	return ("# Matsubara Heights, M5: the dressing (%s)\n\n" % Time.get_date_string_from_system()
		+ "Taken by tests/m5_captures.tscn (free camera, 1600 x 900).")


func _tour() -> void:
	await _shot("street_name_board", "The building's name board beside the gate: 松原ハイツ / MATSUBARA HEIGHTS",
		Vector3(5.2, 1.6, 17.4), Vector3(6.0, 1.4, 14.2), false)
	await _shot("street_shops", "Shop signs along the main road", Vector3(14.0, 1.7, 21.0), Vector3(22.0, 2.6, 25.0), true)
	await _shot("lobby_caretaker", "管理人室 over the caretaker's desk", Vector3(5.0, 1.6, 4.4), Vector3(6.6, 2.2, 8.2), false)
	await _shot("stair_exit_ground", "非常口 hung over the way to the flights", Vector3(2.8, 1.6, 0.8), Vector3(0.8, 2.6, -1.45), false)
	await _shot("go_home_stairs", "帰れ in dried blood on the stairwell wall (the Occupant)", Vector3(1.15, 1.75, -1.0),
		Vector3(0.0, 2.3, -3.2), true)
	await _shot("corridor_vacant", "空室 beside a padlocked door (2F, 205)", Vector3(19.6, 4.6, -1.3), Vector3(20.25, 4.55, 0.0), true)
	await _shot("leak_203", "水漏れ注意 beside the riser (303)", Vector3(10.9, 7.6, 1.7), Vector3(10.62, 7.55, 0.2), true)
	await _shot("help_303", "助けて under the paint (303; unknown, old)", Vector3(13.2, 7.6, 4.4), Vector3(11.8, 7.3, 4.0), true)
	await _shot("top_no_entry", "立入禁止 on a rope across the flight to the top floor", Vector3(2.6, 10.6, -0.4),
		Vector3(0.7, 10.25, -1.66), true)
	await _shot("watching_4f", "見ている, again and again, on the 4F corridor (the Occupant)", Vector3(15.2, 10.6, -0.25),
		Vector3(17.5, 10.4, -1.4), true)
	await _shot("im_here_407", "ここにいる low on 407's wall (the Occupant)", Vector3(23.0, 10.0, 3.6), Vector3(21.0, 9.42, 3.2), true)
	await _shot("dont_open_407", "開けないで beside the cabinet in 407 (Maya)", Vector3(22.4, 10.5, 5.2), Vector3(21.0, 10.05, 5.55), true)
	await _shot("run_407", "逃げて by 407's door, seen leaving (Maya)", Vector3(24.0, 10.55, 1.6), Vector3(24.45, 10.35, 0.2), true)
	await _shot("basement_generator", "発電機室 on the generator-room door", Vector3(16.5, -1.4, -0.9), Vector3(20.98, -0.7, -2.0), true)
	await _shot("still_here_basement", "まだいる in the basement hall (the Occupant)", Vector3(11.0, -1.4, -3.0),
		Vector3(10.5, -1.5, -6.0), true)
	await _shot("run_basement", "逃げて on the basement route (Maya)", Vector3(7.2, -1.55, 1.2), Vector3(7.0, -1.9, 2.0), true)
	await _shot("lobby_west", "The lobby's west wall: umbrella stand, 下駄箱, 集合ポスト, 掲示板; cream over a green-grey dado",
		Vector3(6.0, 1.6, 3.0), Vector3(0.0, 1.0, 5.2), false)
	await _shot("lobby_mailboxes", "集合ポスト: 40 letterboxes, the vacant ones taped", Vector3(1.9, 1.45, 4.9), Vector3(0.0, 1.1, 4.9), false)
	await _shot("lobby_noticeboard", "掲示板: お知らせ, ゴミ出しのルール and a notice too faded to read", Vector3(1.4, 1.6, 2.6),
		Vector3(0.0, 1.55, 2.6), false)
	var desk := _level.get_node("Building/Flats/Flat305/Furniture/Desk") as OpenableParts
	var key := desk.find_child("SpareKey307", true, false) as PickupItem
	desk.open_part("DrawerL1" if desk.part_named("DrawerL1").pickup == key else "DrawerL2")
	await _seconds(0.6)
	await _shot("key_305", "The spare key in 305's desk", Vector3(18.95, 10.55, 2.12), key.global_position, true)
	await _shot("street_tenants_wanted", "入居者募集 on the compound wall past the name board", Vector3(7.4, 1.6, 15.8),
		Vector3(8.05, 1.35, 14.2), true)
	await _shot("yard_bicycle_parking", "自転車置場 on the yard side of the compound wall", Vector3(11.0, 1.6, 11.6),
		Vector3(12.0, 1.6, 14.0), true)
	await _shot("corridor_2f", "2F corridor: nicotine cream, a green-grey skirting", Vector3(4.6, 4.6, -0.8), Vector3(14.0, 4.3, -0.8), true)
	await _shot("corridor_3f", "3F corridor: pale green-grey over a grey-green dado", Vector3(4.6, 7.6, -0.8), Vector3(14.0, 7.3, -0.8), true)
	await _shot("corridor_4f", "4F corridor (the story floor): dark green-grey", Vector3(4.6, 10.6, -0.8), Vector3(14.0, 10.3, -0.8), true)
	GameState.set_flag(StoryFlags.LIFT_FIGURE_SEEN)
	await _frames(4)
	await _shot("lift_inspection", "エレベーター点検中 tied to the lift gate after the lobby sighting", Vector3(2.4, 1.6, -0.4),
		Vector3(-0.07, 1.45, -0.8), false)
