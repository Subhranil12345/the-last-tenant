class_name StoryFlags
extends RefCounted
## Every story flag name in one place, so a typo in code is a parse error
## instead of a silently broken trigger.
##
## Inspector fields (StoryTrigger.required_flags etc.) take the plain string
## values, so keep this list in sync when you add a flag there.

# Part I - prologue (Scene 0, the street)
const MESSAGE_RECEIVED := &"message_received"
const MESSAGE_READ := &"message_read"

# Part I - building state
const POWER_OUT := &"power_out"
## The player has stepped into the ground-floor stair junction; its blackout
## waits until the first knock response has played out.
const STAIRS_POWER_CUT_PENDING := &"stairs_power_cut_pending"

# Part I - player abilities
const SPRINT_UNLOCKED := &"sprint_unlocked"

# Part I - story beats
## Scene 2: he has called "Hello?" in the empty lobby (LobbyHello).
const LOBBY_CALLED_OUT := &"lobby_called_out"
## The answer: bare footsteps and a door shutting at the far end of the ground
## floor's corridor, which draws him down it (owner, 5 Dec 2026; StairsSighting).
const CORRIDOR_SOUND_HEARD := &"corridor_sound_heard"
## He has been to the far end of the ground floor's corridor (before the power cut).
const CORRIDOR_END_REACHED := &"corridor_end_reached"
## The upstairs knocks and his response have both finished on the ground floor.
const GROUND_KNOCK_RESPONSE_FINISHED := &"ground_knock_response_finished"
## He has come up onto the 3rd floor's landing, where the knocks came from
## (ThirdFloorLanding; before he has reviewed 307's footage). Owner's playtest
## list, point 3: the knocking objective is done here, not at the stairs.
const THIRD_FLOOR_REACHED := &"third_floor_reached"
## Looking back from there, he has seen a woman's silhouette go up the stairs
## (owner, 5 Dec 2026; StairsSighting). Nobody names her.
const FIGURE_ON_STAIRS := &"figure_on_stairs"
const HEARD_PUJA_SCREAM := &"heard_puja_scream"
const DOOR_307_BREACHED := &"door_307_breached"
const TV_SWITCHED_OFF := &"tv_switched_off"
const HAS_NECKLACE := &"has_necklace"
## Stepping out of 307 with the necklace: the door slams behind him, he turns
## to it, gasping, and then the blood trail appears (owner, 3 Dec 2026).
const LEFT_307 := &"left_307"
## Leaving 307 with the necklace: the blood trail appears (Scene 4).
const BLOOD_TRAIL_REVEALED := &"blood_trail_revealed"
## He has tried the 3rd-floor lift gate after the blood: no power.
const LIFT_DEAD_SEEN := &"lift_dead_seen"
## Maya's ghost on the stairs between the 2nd and 1st floors; he faints.
const GHOST_POUNCED := &"ghost_pounced"
## He comes to on the floor of flat 103.
const WOKE_IN_103 := &"woke_in_103"
## He has read the circular in 103: the generator is in the basement. 103
## stands open from the start, so this can come on the way up, before 307; it
## sends him to the basement only once he has come to in 103 (owner, 4 Dec
## 2026; Scene4Sequence).
const GENERATOR_CLUE_READ := &"generator_clue_read"
## Scene 5: on the 1st floor's landing after 103, a creak and a heavy footstep
## from the floor above (owner, 4 Dec 2026; Scene5Sequence).
const SOUND_ABOVE_HEARD := &"sound_above_heard"
## He has tried the generator-room door in the basement: locked (Scene 6).
const GENERATOR_DOOR_TRIED := &"generator_door_tried"
## He has read the sticky note on that door: the key is with the security
## guard (owner, 3 Dec 2026). The guard's body is at the desk from then on.
const KEY_NOTE_READ := &"key_note_read"
## He has found the guard dead in his chair at the desk by the entrance.
const GUARD_FOUND := &"guard_found"
## The compound gate has slammed shut and is locked (owner, 3 Dec 2026: when
## he finds the guard dead; the script's Scene 7 has it locked from inside).
const GATE_LOCKED := &"gate_locked"
## He has taken the guard's key ring with the generator-room key.
const HAS_GENERATOR_KEY := &"has_generator_key"
## The building's lamps have come on red (owner, 3 Dec 2026: "suddenly the
## lights turn red in the building"). [With the mains cut: emergency lighting
## or something else, the owner's to say.]
const LIGHTS_RED := &"lights_red"
## The ghost has started chasing him (after the red light; owner, 3 Dec 2026).
const CHASE_STARTED := &"chase_started"
## She searched the almirahs, did not find him and went: he lived through it.
const CHASE_SURVIVED := &"chase_survived"

# --- The Investigation (story bible v1.0, approved 5 Dec 2026; docs/investigation/) ---
## He has started the basement's diesel generator: the building's mains lights
## and powered systems have power again.
const GENERATOR_RUNNING := &"generator_running"
## Maya on the stairs, going down after the 307 footage (Scene 6): the watchman's
## drawer downstairs stands open from now on.
const MAYA_APPARITION_SEEN := &"maya_apparition_seen"
## He has watched his 307 clip (Scene 4): 303 and 305 open.
const FOOTAGE_REVIEWED_307 := &"footage_reviewed_307"
## He took the building's keys from the drawer (Scene 7): the basement and
## generator-room doors open.
const BASEMENT_KEYS_TAKEN := &"basement_keys_taken"
## The Occupant searched the hiding places and went (Scene 9).
const OCCUPANT_HUNT_SURVIVED := &"occupant_hunt_survived"
## He has seen Maya's last recording (Scene 10).
const MAYA_FINAL_RECORDING_HEARD := &"maya_final_recording_heard"
## GET OUT (Scene 11).
const ESCAPE_STARTED := &"escape_started"
## The end of Part I (Scene 12).
const TRAPPED_IN_307 := &"trapped_in_307"

# --- Matsubara Heights (the Japanese conversion, approved 13 Dec 2026) ---
# One physical chain, every scare in front of him (its screenplay S0-S11).
# Node names keep the building's own numbers: 307 is the room that reads 407.
## S0: from the street, a figure behind 307's lit curtain; the light goes out.
const WINDOW_FIGURE_SEEN := &"window_figure_seen"
## S1: inside the compound gate (trigger GateYard): a bicycle crashes over,
## and lying still, its bell rings once, by itself. YARD_RUNNER_SEEN keeps its
## old name (a runner crossed the yard until the owner took it out, 21 Dec
## 2026: "You do not need any shadow"): the yard's beat is over.
const GATE_ENTERED := &"gate_entered"
const YARD_RUNNER_SEEN := &"yard_runner_seen"
## He has crossed the entrance into the lobby.
const LOBBY_ENTERED := &"lobby_entered"
## He turned back after the bell and saw the compound gate shut behind him.
const YARD_GATE_SLAMMED := &"yard_gate_slammed"
## S2: the caretaker's log on the desk (the first clue: Kuroda, 407).
const CARETAKER_LOG_READ := &"caretaker_log_read"
## S2: after the log, three knocks at the ground floor corridor's far end
## (owner, 21 Dec 2026: "lead the user somehow to the corridor on the ground
## floor"): he finds the door (padlocked; silence).
const KNOCKS_GROUND_FOUND := &"knocks_ground_found"
## False number, portrait, relay sequence and silent crossing, respectively.
const CORRIDOR_1_CLEAR := &"corridor_1_clear"
const CORRIDOR_2_CLEAR := &"corridor_2_clear"
const CORRIDOR_3_CLEAR := &"corridor_3_clear"
const CORRIDOR_4_CLEAR := &"corridor_4_clear"
## S2: walking back from it, the lift comes (lift_called, set by WayIn): its
## motor, the dial coming down, the lamps dipping, the chime; a figure in it,
## the lobby lamps drop out, it is gone, the dial climbs.
const LIFT_FIGURE_SEEN := &"lift_figure_seen"
## S3: in 103 (trigger Enter103): the closet slams, it is empty, the fusuma
## slides shut behind him; then water drips from the ceiling (203 opens).
const ENTERED_103 := &"entered_103"
const SCREENS_OPENED := &"screens_opened"
const CLOSET_103_SLAMMED := &"closet_103_slammed"
const WATER_FROM_ABOVE := &"water_from_above"
## S4: 203's riser (trigger Riser203): the water climbs it; the shape in the
## bedroom charges and the door shuts on it; knocks climb the riser (303 opens).
const AT_RISER_203 := &"at_riser_203"
const CHARGE_203_ESCAPED := &"charge_203_escaped"
const RISER_KNOCKS_HEARD := &"riser_knocks_heard"
## S5: laughing on the half-landing, then Maya peeks round the corner above.
const MAYA_LANDING := &"maya_landing"
const MAYA_LANDING_SEEN := &"maya_landing_seen"
## S5: the stairs put him back on 3F until the stairwell circuit is restored.
const STAIRS_WONT_GO_UP := &"stairs_wont_go_up"
const MAYA_LUNGED := &"maya_lunged"
const HAS_STAIR_FUSE := &"has_stair_fuse"
const STAIR_FUSE_FITTED := &"stair_fuse_fitted"
const STAIRS_FREED := &"stairs_freed"
const TAPE_STOPPED := &"tape_stopped"
## S6: he takes the empty place in 303's ring (and it is at his face).
const SAT_IN_THE_RING := &"sat_in_the_ring"
## S7: at 305's door, the door behind him (306) is battered from inside.
const DOOR_306_BATTERED := &"door_306_battered"
const ENTERED_303 := &"entered_303"
const PORTRAITS_MATCHED := &"portraits_matched"
const FOOTPRINTS_FOLLOWED := &"footprints_followed"
## S7: in 305 (trigger Enter305): 307's spare key on the desk (307 opens);
## the Occupant comes along the corridor, he hides in the bedroom's almirah,
## it comes to its doors and goes back down the stairs (re-planned 18 Dec 2026).
const ENTERED_305 := &"entered_305"
const HAS_KEY_307 := &"has_key_307"
const CHASE_305_SURVIVED := &"chase_305_survived"
## S8: the TV comes on by itself; a figure at the window; Maya, laughing, then
## "You can't stay here." and "Get out!"; the Occupant in the genkan lunges,
## shrieking, and misses; on the stairs the power dies.
const TV_307_SEEN := &"tv_307_seen"
const MAYA_WARNING_HEARD := &"maya_warning_heard"
const ESCAPED_307 := &"escaped_307"
## S9: the stairs run on further down than the building allows.
const STAIRS_LOOPED := &"stairs_looped"
## S11: out through the entrance: the 3rd floor's corridor again.
const LOOPED_TO_THIRD := &"looped_to_third"
const HIS_NAME_IN_REGISTER := &"his_name_in_register"
