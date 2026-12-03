# The Last Tenant: progress report, 3 Dec 2026

First-person horror, Godot 4.7.2 (GDScript), Blender 5.3 for assets. Indian
urban setting. Repo: github.com/Subhranil12345/the-last-tenant (private).
Latest work is on branch `feature/lift-blood-trail-vehicles`, not merged into
`master` yet.

## Where the project stands

| Phase | Status |
|---|---|
| 0. Core feel (movement, torch, interaction, inspector, dialogue, HUD) | Done |
| 1. Greybox of Part I's 12 beats | Scene 0 (street prologue) and Scenes 1-3 (arrival to finding the necklace in 307) are fully playable. Scenes 4-12 wait on story decisions |
| 2. Audio pass | Placeholder synthesised sounds only |
| 3. Blender art pass | In progress: street, facades, building finishes, flats, lift, vehicles, props |
| 4. Polish / Steam | Not started |

Codebase size: about 7,300 lines of GDScript (game and tests) and 8,900
lines of Python tools (level generators, Blender kit builders, asset
validator, texture fetchers, test runner).

## What is playable now

- **Scene 0, the street:** a night walk through an Indian colony. The player
  talks to himself, then gets Puja's message on a 3D phone in hand. The
  street has real dead ends (colony night gates, a dug-up road), sodium
  streetlights, concrete poles with overhead wiring, parked vehicles, a
  full-moon sky and insect ambience.
- **Scenes 1-3, Shanti Niwas Apartments:** compound gate and yard, the lobby
  and its watchman's desk, the lift call button and power cut, the stairs,
  Puja's scream (the player freezes, then sprint unlocks), forcing open the
  door of 307, the haunted CRT TV, and finding Puja's necklace.
- **The building:** ground floor plus 4 floors and a basement, dog-leg
  stairs, a 1.6 m corridor on each floor, 8 flats per floor. Each floor has
  its own look: warm yellow on the 1st, a teal dado and damp on the 2nd,
  dark and grimy on the 3rd, an abandoned blue 4th behind a locked grill
  gate. Optional explorable flats are 103 and 203 (open on the way up) and
  303 and 305 (open after 307). Doors that never open carry a padlock.
  Corridors have CC0 clutter, tube lights and exposed pipes.

## Done this session (3 Dec 2026)

1. **Lift remodel.** An old collapsible-gate lift: a scissor gate and a
   floor dial on every landing, a cream steel car panelled in wood, and the
   cables and counterweight visible in the shaft. The car is stopped at the
   3rd floor. The gates rattle but never open.
2. **Blood trail (Scene 4).** A restrained drag smear with drips runs from
   307 to the closed 3rd-floor lift gate, under it, across the car floor,
   with one hand mark on the car's gate. Owner's change: the trail is **not**
   there on the way in. It appears as the player steps out of 307 holding the
   necklace, and the phone torch flickers as it appears (the script's line:
   "leaving 307, his flashlight catches a dark red smear").
3. **Lobby watchman's desk.** The grey placeholder boxes are replaced with
   CC0 Poly Haven models (wooden table, painted wooden chair). The chair is
   pushed back and half turned, as if the watchman got up and left.
4. **Vehicles remodelled.** A search of CC0 sources (Sketchfab with its CC0
   filter, BlendSwap, Grab3D, Meshy) found no usable CC0 Indian scooter,
   motorcycle or heart necklace; the good ones are CC-BY. The owner chose to
   stay strictly CC0 and remodel. The commuter motorcycle and the
   step-through scooter are now built part by part by a Blender Python
   script: lofted body panels, tyres with tread, laced and cast wheels, coil
   springs, lamps, mirrors and levers. Paint and seats use CC0 Poly Haven
   textures.
5. **Puja's necklace remodelled.** A gold cable chain of 156 interlocking
   links, lying slack on the floor, with a puffed heart pendant. The
   engraving on the back is still to be decided.

All automated tests pass (`python tools/run_tests.py`): Blender asset audit
161 checks, GLB import 1,369, collision 313, gameplay unit tests 140, story
regression 71. The 4 skipped checks are scenes not built yet.

6. **Flat doors remodelled.** Every door in the building is now an old
   Indian six-panel wooden door: stiles and rails with raised-and-fielded
   panels on both faces, the grain running along the door, brass lock plates
   with lever handles, a peephole and butt hinges. CC0 Poly Haven textures:
   varnished dark wood on the looked-after ground and 1st floors, dark paint
   flaking off the wood on the run-down 2nd to 4th floors, in the basement
   and on the compound gate. Same size and hinge as before, so collision and
   gameplay are unchanged.
7. **Toto (battery e-rickshaw).** The CNG auto-rickshaw on the street is
   replaced by a toto, modelled the same way as the bike and scooter: a
   single front wheel under a curved green steel cowl with the headlamp,
   handlebar steering, the driver's seat, two passenger benches back to back
   over the battery box, open sides with chrome grab rails, a flat white
   canopy roof on thin poles, a hub motor on the rear axle, tail lamps and a
   number plate (2.74 x 1.0 x 1.78 m).

All automated tests pass after these too: Blender asset audit 163 checks,
GLB import 1,387, collision 314, gameplay unit tests 140, story regression
71 (4 skipped: scenes not built yet).

8. **Puja's message arrives as she writes it.** The notification shows her
   first line. When he takes the phone out, the rest arrives one bubble at
   a time, each after a "Puja is typing..." bubble whose length depends on
   the text, then her shared location. If he puts the phone away early,
   the rest keeps arriving with a buzz and the banner, and the message only
   counts as read once all of it has arrived.
9. **The shared location opens a map.** The location card says "Tap to open
   in Maps". Interact or a left click opens a map drawn from the real street
   layout: blocks, roads, lanes, the shut colony gates, the dug-up road,
   Shanti Niwas Apartments with its yard. It shows where he stands and
   which way he faces, the walking route by the roads through the compound
   gate, and the distance. Interact goes back to the chat; the phone key
   puts it away.
10. **Trees remodelled.** No CC0 neem exists, so the street trees are now
    Poly Haven's CC0 jacaranda (also common on Indian streets), made
    game-ready. The source is about 3.9 million triangles. Its trunk and
    branches are decimated, and its leaves are replaced by leaf cards that
    carry renders of the real leaves. The result is a 7 m tree of about 42k
    triangles.
11. **Snapshots.** `docs/snapshots/2026-12-03/` holds 33 in-game captures
    of everything above, with a captioned index (README.md). The camera tour
    that takes them (`tests/snapshot_tour.tscn`) can be rerun for every
    report.

All automated tests pass after these as well: Blender asset audit 164
checks, GLB import 1,388, collision 314, gameplay unit tests 159, story
regression 71.

## Next up (suggested)

- A steel compound gate and a steel generator-room door (they still use the
  wooden flat door).
- Owner playtest of the street and building with the new assets.
- Then the open decisions below, which block Scenes 4-12.

## Open decisions (waiting on the owner)

- **Story:**
  - Playtime: the script plays about 15-25 minutes against the GDD's
    target of 40-60. Expand Part I, or ship it as a short prologue?
  - Scene 5 floor continuity.
  - What the blood trail pays off: whose blood it is, and what the lift is
    for later.
  - Whether the final chase can be failed.
  - The necklace engraving text.
  - The GDD's deliberately open mysteries (who sent the message, the
    smiling man, why the necklace is in 307).
- **Content:**
  - The text of the four "things to look at" in the optional flats.
  - The real story beat that unlocks 303 and 305 (finding the necklace
    stands in for it now).
  - Whose photographs hang in the building.
  - What the haunted TV shows.
  - Approval of the draft self-talk lines in the street prologue.
- **Build backlog:**
  - Scenes 4-12 and the Part I ending.
  - Stairs and landings art (batch 2).
  - Grime and damp decals, horror lighting.
  - Real audio to replace the synthesised placeholders.
  - More street life (dustbins, dogs, laundry lines, AC units).
