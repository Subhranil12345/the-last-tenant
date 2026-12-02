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

# Part I - player abilities
const SPRINT_UNLOCKED := &"sprint_unlocked"

# Part I - story beats
const HEARD_PUJA_SCREAM := &"heard_puja_scream"
const DOOR_307_BREACHED := &"door_307_breached"
const TV_SWITCHED_OFF := &"tv_switched_off"
const HAS_NECKLACE := &"has_necklace"
## Leaving 307 with the necklace: the blood trail appears (Scene 4).
const BLOOD_TRAIL_REVEALED := &"blood_trail_revealed"
