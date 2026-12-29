class_name CameraLayers
## The render layers that decide who sees what: his eyes, the camcorder live,
## or only its recordings (docs/investigation/04_camera_spec.md, section 5;
## owner approved 5 Dec 2026). Numbers are 1-based, as in the inspector.
## Layer 20 is taken: 307's TV screen hides from its own feed camera on it
## (props/tv/haunted_tv.gd).
##
##   eye_only  seen by his eyes, never through the camcorder
##   lens      seen through the camcorder (viewfinder, flip screen) and recorded
##   tape      only in recordings, never live
##   body      his own body: seen only by a feed camera (307's TV), never by
##             his eyes, the lens or the tape (the camera is in his head)
##
## A figure meant for one of them goes on that layer alone. Its shadow is not
## covered by the masks (shadow maps ignore the camera), so such a figure is
## `cast_shadow` off unless a shadow with no body is the point.

const EYE_ONLY := 17
const LENS := 18
const TAPE := 19
const BODY := 16
const FURNISHINGS := 14  # Indoor detail, excluded from distant moon shadows.
const WATER := 15  # Excluded from the flooded room's planar reflection.


static func bit(layer: int) -> int:
	return 1 << (layer - 1)


## What his eyes see (camcorder lowered).
static func eye_mask(base: int) -> int:
	return (base | bit(EYE_ONLY)) & ~(bit(LENS) | bit(TAPE) | bit(BODY))


## What the viewfinder and the flip screen show live.
static func lens_mask(base: int) -> int:
	return (base | bit(LENS)) & ~(bit(EYE_ONLY) | bit(TAPE) | bit(BODY))


## What a recording holds.
static func tape_mask(base: int) -> int:
	return (base | bit(LENS) | bit(TAPE)) & ~(bit(EYE_ONLY) | bit(BODY))
