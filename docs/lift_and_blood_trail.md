# The lift and the blood trail

Owner's brief, 3 Dec 2026: "we need to work on the blood stains, the elevator
needs to be remodelled heavily". Decisions the owner made at the time:

| Question | Decision |
|---|---|
| Lift style | Old collapsible-gate lift: a folding scissor gate on every landing and one on the car, a painted steel car panelled in wood, a floor dial over each doorway, cables and counterweight visible in the shaft |
| When the trail is there | Changed later on 3 Dec 2026: **not** on the way in. It appears once the player leaves 307 with the necklace (first decision was "always, from the start") |
| Where it ends | At the closed 3rd-floor gate: under it, across the car's floor to a smudged patch, and one hand mark on the car's own gate. The gate won't open. Nothing explains it |
| How much gore | Restrained: a drag smear with drips beside it, darker where it dried at its edges, one smudged hand mark |

**Still open (owner's call):** whose blood it is, and what the lift is for later
(the payoff). Nothing in the scene or the text hints at either.

## The lift

- **Kit:** `tools/blender/build_lift_kit.py` builds 9 pieces into
  `assets/models/lift/*.glb` (source `art_source/blender/lift/lift_kit.blend`).
  Its spec is `tests/specs/lift_kit.json`, with expected sizes written from
  the design rather than measured from the models.
  - Landing frame: architrave, reveal lining and sill. Visual only, 8 mm proud of the wall.
  - Landing gate: 9 uprights, 8 bays of scissor straps, track and brass
    latch, dark green. Its collider is its own bounding box.
  - Floor dial (B G 1 2 3 4) and its needle.
  - Car: 1.3 × 1.27 m, 2.2 m inside. Cream steel, dark wood panels, kick
    plates, brass handrail and control panel, ceiling light, fan grille,
    sling and crosshead. Its own gate is in aluminium paint so the hand
    mark reads on it.
  - Guide rail (19 m), counterweight, ropes (1 m, scaled in the level),
    spring buffer.
- **Props:**
  - `props/lift/lift_gate.tscn` (`LiftGate`): it never opens in Part I.
    When tried, it rattles 6 mm along its track, its prompt goes from "Open
    the gate" to "Won't open", and the first try says its `tried_lines`.
    The 3rd-floor gate has the script's Scene 4 line ("Still no power...").
    There's no rattle recording yet (Phase 2).
  - `props/lift/floor_dial.tscn` (`FloorDial`, `@tool`): `showing` turns the
    needle. Every dial shows 3, where the car stopped when the power went.
- **Level:** `tools/greybox/gen_building.py`, section "The lift":
  - a gate and a dial at every landing, basement to 4th floor;
  - the shaft is lined in bare concrete, with a pit 1.2 m below the
    basement and the roof's underside on top;
  - the car stands level with the 3rd floor, 10 cm behind the gate;
  - rails, counterweight, ropes and buffers are visual only;
  - the floor number moved to the wall beside each doorway.
- The lobby's call button (Scene 2's power cut) is unchanged. Other floors
  have no button.

## The blood trail

- **When:** hidden until `blood_trail_revealed`. The trigger `Leaving307`
  (`gen_building.py`, story triggers) lies in the corridor just outside 307's
  door, so it fires as the player steps through the doorway; it needs `has_necklace`, so it does nothing on the way in.
  The `Blood` node is a `FlagReveal` (`story/flag_reveal.gd`): when the flag
  is set it asks the phone torch to stutter for 0.9 s
  (`Events.flashlight_flicker_requested`) and shows the marks 0.35 s in, so
  they appear under an unsteady light instead of popping in. This matches the
  script's Scene 4: "leaving 307, his flashlight catches a dark red smear".

- **Textures:** `tools/textures/make_blood_decals.py` (numpy + Pillow, seeded)
  writes `assets/textures/blood/blood_<name>_{albedo,normal,orm}.png`. There
  are four smears, three drop clusters, a hand print and the patch at the
  end.
  - Smears are built from many strands (cloth or a limb dragged), so they
    fray, start and stop rather than being even bands.
  - Colour is dark red, with green and blue near zero in linear light; any
    higher and it reads pink by torchlight.
  - Thick parts are glossy (wet), thin wipes and edges matt.
  - The hand print is matt and opaque so it reads on the car gate's straps.
- **Level:** `gen_building.py`, section "The blood trail": 20 decals along
  `BLOOD_ROUTE`, plus the hand mark.
  - The trail leaves 307's doorway and keeps to the corridor's free middle
    (the clutter stays within 0.47 m of the walls).
  - Smears overlap by 25 cm, with drops between them.
  - It crosses the landing, runs under the gate, over the sill and onto the
    car's floor, and ends in a patch at the back of the car.
  - The hand mark is on the car gate, 1.05 m up.
- Regenerate: `python -X utf8 tools/textures/make_blood_decals.py`, then
  `python -X utf8 tools/greybox/gen_building.py`.

## Tests

- **Asset audit:** `tests/specs/lift_kit.json`, all 9 pieces.
- **`tests/building_test.gd`, `_test_lift`:**
  - a gate and a dial (pointing at 3) on every landing;
  - 72 rays from the landings all end on the gates' faces, within 1 cm;
  - the 3rd-floor gate's line;
  - the shaft is closed at 13 heights, on every side, at the pit and at the roof;
  - the shaft's contents are inside it and have no collision;
  - the car's position and clearances.
- **`tests/building_test.gd`, `_test_blood_trail`:**
  - each mark has its textures; on the way in the whole trail is hidden behind `blood_trail_revealed`;
  - the `Leaving307` trigger lies just outside 307's door, needs `has_necklace`, sets the flag, fires once;
  - `_test_blood_trail_appears`: necklace in hand inside 307, no trail; walked out with real input, the flag is set in the doorway, the torch is asked to stutter, the trail appears mid-flicker, the torch settles;
  - every mark lies flat on the 3rd floor's floor or the car's floor;
  - the trail is continuous from 307's doorway to the back of the car (no gap over 1 m) and never inside a flat;
  - it runs under the gate;
  - the hand mark is on the car gate.
- **`tests/building_test.gd`, `_test_lift_gate_blocks`:** on the landing,
  the gate is the interaction target, and when walked into it holds.
- **`tests/unit_test.gd`, `_lift_tests`:**
  - trying the gate: prompt, rattle, the line is said once, the `tried` signal, no story state, it holds;
  - a gate with no lines says nothing;
  - the dial's needle points at each mark.
- **Red proofs:**
  - The pre-lift building failed the new checks.
  - A scene broken in 13 ways failed all 13 new building checks, each naming the fault.
  - A gate that spoke on every try and a dial turned the wrong way failed 5 unit checks.
