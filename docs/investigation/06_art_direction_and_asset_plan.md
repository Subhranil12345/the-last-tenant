# Visual art direction and asset plan (for approval)

Step 7. How the bible's look (sections 7 and 13) would be reached from
today's build, and what has to be made. Labels: BIBLE / PROPOSED /
UNRESOLVED.

## 1. Baseline

- BIBLE: "use the existing 33 screenshots as the visual baseline". I take that
  to be `docs/snapshots/2026-12-03/`, the snapshot tour (33 images); owner to
  confirm.
- Every art step below is shot again from the same 33 views
  (`tests/snapshot_tour.tscn`), before and after, by torch and lit, as the
  project already requires.

## 2. Exterior: selective-colour noir

**What the bible asks.**
- Nearly black and white at first glance, but not a greyscale filter.
- Colour stays on chosen things only:
  - sodium streetlights;
  - muted green and yellow vehicles;
  - faded teal and blue signs;
  - a warm window;
  - a little faded red;
  - the REC lamp.

**PROPOSED method: colour by object, in the materials, not a screen filter.**
- The bible chooses colour by object. A screen filter keyed on hue would also
  keep every orange brick, rust stain and green tree, and the outdoor
  "filter" would need switching off at the door.
- Done in the materials:
  - The street's textures get desaturated albedo overrides, made by a script
    the same way `make_weathered_overrides.py` ages them today. The
    building's outside paint parameter goes from faded ochre to a dirty
    concrete white with a trace of ochre.
  - The lights keep their colour. Sodium lamps (built at 1, 0.6, 0.28) then
    throw orange pools onto grey, wet ground. That is the image the bible
    describes, and no filter gives it.
  - The chosen accents keep a muted colour:

    | Accent | Objects |
    |---|---|
    | Vehicles | the toto, a scooter and a motorcycle in muted green and yellow |
    | Signs | two or three shop signs in faded teal or blue, one in faded red |
    | Warm windows | neighbours' lit curtains (other buildings; Shanti Niwas stays dark, 01 B4) |
    | REC | the camcorder's lamp |

  - The interiors keep their colours, so nothing switches at the threshold:
    the change of world is physical.
- Kept as built: rain, wet roads and puddles, the overcast sky, lightning,
  the cables, barred windows and shopfronts. They are the bible's list.
- The night grade is not touched. If the street reads crushed, the fix is the
  lamps, not more contrast. BIBLE: "not crushed into unreadable black".
- Checks: the exterior views of the 33 are shot before and after. A measured
  check: the mean saturation of each exterior capture outside the accents
  stays under a set level, and the accents stay above another.
- UNRESOLVED: whether the facade of Shanti Niwas itself goes fully grey, or
  keeps a trace of its ochre as the one warm-toned building.

## 3. Interior: neglect that differs floor by floor

The floor colours already match the bible (01 §1). What is missing is decay
that differs by floor and by material. The wall shader's inside parameters
(`interior_*`, `dado_*`, `upper_damp`, `mould`, `puddles`, `seepage`) cover
part of it. PROPOSED new inside-only parameters:
- **cracks**;
- **peeling and blistering**;
- **salt deposits** (white bloom at the foot of damp walls);
- **corner and frame grime** (darker where walls meet and round doorframes);
- **ceiling stains**.

The outsides stay identical, as the rule requires.

| Floor | Today | Delta (PROPOSED) |
|---|---|---|
| Ground floor and lobby | Building wall finish; flickering lobby tube | Dust and stains. The cleanest common area, but long untended. The noticeboard and the registers |
| 1st | Mustard over brown dado (`corridor_wall_1`) | Light dust, few hairline cracks. The least decay (BIBLE: comparatively maintained) |
| 2nd | Cream over teal dado (`corridor_wall_2`) | Water streaks and salt near the risers and pipes. Stains under the ceiling. One abandoned repair: a wall opened round a pipe, outside 203 |
| 3rd | Dark grey-olive (`corridor_wall_3`); dead and hanging tubes | Heaviest: peeling and cracked plaster, mould at the corners, a damaged ceiling patch, conduit hanging loose from its saddles. Torch only after the cut (built) |
| 4th | Faded blue, very damp (`corridor_wall_4`) | Seen only through the grille: thick dust, faded paint, old fittings. Nothing new behind it |
| Basement | Concrete, almirahs, drums, emergency lamps | Rust on every metal fitting, stained floor, exposed plumbing along the ceiling, puddles under it |

Rooms (BIBLE 7.3). What exists, and what is added:
- **103:** orderly and half cleared (exists). Add the terrace photograph.
- **203:** water damage and an open pipe (exists). Add salt deposits and a
  wider stain round the dry joint.
- **303:** the ring of seats and the cassette (exists). Add the folding
  chair's marks in the dust. Check the upside-down portraits and the damp
  floor against the bible (the test table supports both).
- **305:** packed, windows blocked (exists). Add the three too-recent signs
  (01 B11).
- **307:** sparse, the cot and the TV (exists). Add the inverter, the off-white
  kameez on a hanger, a dupatta and slippers. Nothing else: BIBLE says no
  excess debris.

## 4. New assets

Method: B = Blender script in `tools/blender/` with a spec in `tests/specs/`;
M = MPFB (the human pipeline Maya was made with); G = Godot scene or shader;
T = texture script. Size: S small, M medium, L large.

| Asset | Method | Size | For |
|---|---|---|---|
| Camcorder: body, flip LCD, REC lamp, IR lamp, hand pose | B | M | Everything (04) |
| Viewfinder, playback UI, grain, night mode, compression and tracking shaders | G | M | Everything (04) |
| Protagonist's body (late 20s, rain jacket, jeans, shoulder bag), seen only by the TV, the tape and the false clips | M | M | Scenes 3, 11, 12 |
| The Occupant: the same human base, faceless, near-black, light-absorbing, an unstable soft edge | M + G | M | Scenes 4, 9, 11 |
| Maya: hand-raise and fast-retreat animations (model unchanged) | M | S | Scenes 6, 12 |
| Visitors' register, residents' register, guard's log, maintenance file (reuse the notebook and job-sheet models, new papers) | B/T | S | Scenes 1, 7 |
| Security desk drawer that opens (or a drawer fitted to the CC0 desk) | B | S–M | Scenes 1, 7 |
| Residents' noticeboard with faded notices | B/T | S | Scene 1 |
| Home inverter and battery | B | S | Scene 3 |
| Maya's things in 307 (kameez on a hanger, dupatta, slippers) | B | S–M | Scene 3 |
| Maya's archive box, SD cards, hand-drawn plan | B/T | S | Scene 8 |
| Maya's camcorder on its charger, wall socket (the camcorder model, another colour) | B | S | Scenes 8, 10 |
| Terrace group photograph (placeholder print; no face may be Maya's) | T | S | Scene 5 |
| Dust marks, chair feet (decal) | T | S | Scene 5 |
| Generator room: diesel set in its canopy, control panel, fuel valve, exhaust, work lamps | B | L | Scene 10 (layout approval first) |
| Conduit runs, junction boxes, rusted switchboards (kit pieces) | B | M | Decay pass |
| Cracks, peeling, salt and ceiling-stain textures, a few variants per floor (never one decal repeated) | T + G | M | Decay pass |
| Noir albedo overrides for the street's textures; accent repaints | T | M | Exterior |
| Knock set, camcorder sounds, generator start and run | ElevenLabs | S | Audio |
| Protagonist and Maya voices (auditions first) | ElevenLabs | M | Audio |

Reused as they are: the street, the building, every door, the lamps, the
almirahs and drums, the CRT, the cassette player, the key ring, the
emergency lamps, Maya's model.

## 5. Found footage stays inside the camera

- BIBLE 7.4. The normal view stays clean and readable.
- In the viewfinder: light grain, rising with low light and night mode.
- In playback: the real compression of its JPEG frames, and the burnt-in
  timecode.
- Tracking tears and dropped frames only at authored moments, more of them
  later in the night (04 §7).
- No permanent VHS look anywhere.

## 6. Constraints held (BIBLE 13)

- No layout change except the generator room, which needs approval first.
  Corridor and stair widths are untouched.
- New props follow the existing clutter rules: 2 cm off walls, never in front
  of a door, centre lane clear (`_test_clutter`). Collision within 1 cm, or
  named `visual_only`.
- No material is replaced wholesale. The noir overrides apply to exterior
  textures only. The decay parameters are added per floor, not one grime over
  everything.
- No clutter without a purpose. Every new object above is a clue, a hiding
  place or a floor's identity.

## 7. Order (after approval)

1. Camcorder model and viewfinder. The gameplay depends on them.
2. The protagonist's body and the Occupant. Scenes 3 and 4 need them.
3. Lobby papers, drawer and noticeboard; 307's things and the inverter.
4. Maya's archive and her camcorder.
5. The generator room, after its layout is approved.
6. The exterior noir pass.
7. The interior decay pass, floor by floor, 3rd floor first (most decay).

Each step finishes the way the project requires:
- Blender audit and spec entry;
- import and kit test;
- captures against the 33;
- `run_tests.py` all PASS;
- PROGRESS.md.
