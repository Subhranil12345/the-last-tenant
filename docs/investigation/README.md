# The Investigation: review pack for the story bible v1.0

The owner's story bible v1.0 (5 Dec 2026) proposes a new Part I. A YouTube
investigator with a camcorder; the Occupant; Maya Sen's ghost. It replaces the
Puja story. The bible's own production approach asks for steps 1–8 before any
implementation. This folder is those steps.

**APPROVED, 5 Dec 2026.** The owner, on this pack: "lets go with your
suggestions". So:
- The bible is adopted.
- Every PROPOSED item in 01–06 is now approved.
- Every recommendation in D1–D22 below is approved.
- Where I gave no single answer:
  - D15: Maya Sen stays; she vanished three years ago; the night starts at
    23:07.
  - D19: the [DRAFT] lines and texts are approved as drafts and may still
    change in voice production.
  - D21: a figure, barely visible, on the cot in the last frame.
  - D22: the 33 screenshots are `docs/snapshots/2026-12-03/`.
- The generator room's layout (D6): approved 6 Dec 2026 and built (the long
  flooded hall: see D6 below).
- Implementation goes phase by phase (section 9). The build plays the Puja
  story until each scene's replacement lands.

| Step | File |
|---|---|
| The bible, as given | [00_story_bible_v1.md](00_story_bible_v1.md) |
| 1–2. Review; contradictions | [01_review_and_contradictions.md](01_review_and_contradictions.md) |
| 3. Revised Part I screenplay | [02_part1_screenplay.md](02_part1_screenplay.md) |
| 4. Clue and environment map | [03_clue_and_environment_map.md](03_clue_and_environment_map.md) |
| 5. Camera mechanics | [04_camera_spec.md](04_camera_spec.md) |
| 6. Reuse, redesign, retire | [05_reuse_redesign_retire.md](05_reuse_redesign_retire.md) |
| 7. Art direction and assets | [06_art_direction_and_asset_plan.md](06_art_direction_and_asset_plan.md) |
| 8. Owner approval | this page, below |
| Screenplay Draft 1.0 (pasted 5 Dec, after approval) | [07_screenplay_draft_1_0.md](07_screenplay_draft_1_0.md) |
| Its review; the owner chose the merge (02 is now version 2) | [08_draft_1_0_review.md](08_draft_1_0_review.md) |

Labels:
- **BIBLE**: the bible's own content.
- **APPROVED**: earlier owner decisions that still hold.
- **PROPOSED**: mine.
- **UNRESOLVED**: open.
- [DRAFT]: a line or text needing dialogue review.

## In short

- The bible holds together, and much of its world is already built:
  - the building and its floor colours;
  - the four optional flats and their finds;
  - 307's TV with its feed camera;
  - the basement hiding places;
  - rain, lightning, the lamps.
- The big new work:
  - the camcorder, with footage and playback;
  - two figures: the Occupant, and a body for the protagonist that only
    cameras see;
  - the lobby's records;
  - Maya's archive;
  - the generator room;
  - the exterior noir pass;
  - an interior decay pass.
- It retires:
  - Puja, the necklace, the blood trail and the dead guard;
  - the gate slam;
  - Maya's chase and laughter;
  - the TV's broadcast;
  - most of the 26 voiced lines.
  - The files stay; the old build is tagged in Git first.
- Five contradictions need a decision before the screenplay is final (01 §5).
  The most important is a rule that keeps the two presences apart:
  **pale is Maya, dark is the Occupant.**

## 8. Decisions for the owner

Each has my recommendation. The first group blocks implementation; the second
can be settled scene by scene.

**Needed before anything is built**

| # | Decision | Recommendation | Where |
|---|---|---|---|
| D1 | Adopt the bible as Part I. Tag the current build `part1-puja-story`, then work on `feature/investigation` | Yes, after the open 5 Dec test run passes | 05 §1 |
| D2 | The rule: pale is Maya, dark is the Occupant | Yes | 01 B1 |
| D3 | The 5 Dec stairs figure (the owner asked for Maya): Maya, or the Occupant imitating the last tenant | The Occupant. It lures him up, and Maya always stands in his way. No code change | 01 B10 |
| D4 | Camera controls: right mouse to raise, left mouse to record, wheel to zoom, N for night, V for playback | Yes, remappable | 04 §2 |
| D5 | Footage as real low-resolution frames on disk, checked on the owner's PC before anything depends on it | Yes | 04 §6 |
| D6 | The generator room: build it behind the existing door, bigger inside than the building allows (Rule 5) | Yes. Layout approved 6 Dec 2026: a long flooded hall, 24 x 12 m, 3.8 m high, five steps down from a landing into water 30 cm deep, running on 18 m past the building's east wall under the ground; two rows of columns, low fog thicker at the far end, the generator on a dry plinth there; steps splash in the water round him, out of sight, with a ring where each lands (built: `gen_building.py`, `props/water/`) | 01 gap 7 |

**Can be settled per scene**

| # | Decision | Recommendation | Where |
|---|---|---|---|
| D7 | Maya's attempt to leave: the guard's log, and a cut-off fifth line in her recording | Yes | 01 B2 |
| D8 | Two registers; the drawer locked in Scene 1 and found open in Scene 7 | Yes | 01 B3 |
| D9 | Common lights on one landlord meter. 105, 201 and 405 go dark and get padlocks | Yes | 01 B4 |
| D10 | 307's window: dark to the eye, lit to the camera | Yes | 01 B5 |
| D11 | An inverter under 307's TV | Yes | 01 B6 |
| D12 | Recording has no penalty. Rule 4 is shown by the false clips reusing his own path | Yes | 01 B7 |
| D13 | Scene 11's clip B: him on 307's cot, or behind the fourth-floor gate | The cot | 01 B8 |
| D14 | Maya's SD cards in an almirah; her camcorder on its charger plays once the generator runs | Yes | 01 B13 |
| D15 | "Sen" hints at a region (the old rule avoided that); timeline: she vanished three years ago; the night starts 23:07 | Owner to confirm | 01 §3, §4 |
| D16 | Battery: drains, but stops at 8% until Scene 10. Or purely cosmetic | The 8% stop | 04 §4 |
| D17 | Exterior noir by materials and object accents, not a screen filter. Shanti Niwas's facade fully grey, or a trace of ochre | Materials; a trace of ochre | 06 §2 |
| D18 | New protagonist voice by audition. Reuse 6 old voiced lines only if the voice stays | Yes | 05 §5 |
| D19 | The three [DRAFT] lines and the paper texts | Owner's dialogue review | 02, 03 §2 |
| D20 | Scene 6's place: the second-floor landing, or the half-landing below it | Second-floor landing | 02 Scene 6 |
| D21 | The last frame: someone sitting on the cot, or empty | Owner's call; I lean to a figure, barely visible | 02 Scene 12 |
| D22 | "The 33 screenshots" means `docs/snapshots/2026-12-03/` | Confirm | 06 §1 |

## 9. Implementation phases

Status:
- **Phase 0 done** (5 Dec 2026). Full suite PASS. Committed `60a52f5`, tagged
  `part1-puja-story`. Branch `feature/investigation`.
- **Part I replaced** (5 Dec 2026, owner: "replace with our new script
  entirely so that i can test our new story"): the game plays screenplay v2
  from the street to the title, with placeholders where art is missing (the
  Occupant and his double, the generator room's layout, new voices). Footage
  is the camera's recorded path, re-filmed in playback (frame capture comes
  later).
- **Phase 1 built** (5 Dec 2026):
  - the camcorder in the sandbox: raise, record, zoom, night mode, battery,
    clock;
  - the viewfinder;
  - the flip screen and REC lamp;
  - render layers;
  - the Blender model;
  - unit tests;
  - captures in `docs/snapshots/camcorder/after/`.
- **Owner's notes of 5 Dec 2026 (night), applied 6 Dec 2026:**
  - F (or N) is the camcorder's night vision; there is no phone torch, and
    the phone is for messages, on Tab. Night vision brought up by F stays up
    while he runs (his only light in the hunt);
  - the walk up the stairs left the opening for Scene 12: a tall, thin,
    faceless figure crosses the landing and goes slowly up once the gate has
    put him back inside. Its own CC0 model (owner, 6 Dec 2026): MakeHuman
    via `tools/blender/build_tall_figure.py`, 2.34 m, an egg for a head;
    Scene 1 keeps the lure; its knocks come at the corridor's end;
  - the camcorder model rebuilt (bevelled body, grip, stepped lens with
    rings and a ribbed focus ring, microphone grille, rocker, record button,
    flip screen in a bezel, padded strap; its own materials). Captures in
    `docs/snapshots/camcorder/rebuild/` (12-15: the model on its own).

Every phase ends the same way:
- `run_tests.py` all PASS;
- the phase's own tests;
- captures before and after;
- PROGRESS.md.

The build stays playable throughout.

0. **Preserve.**
   - Run the full suite on today's branch (the 5 Dec work has not passed it
     yet), with the Godot editor closed.
   - Commit, tag `part1-puja-story`, branch.
1. **Camera core** in the sandbox: states, viewfinder, REC, timecode,
   battery, zoom, night mode, render layers.
2. **Footage:** capture, the clip store, playback, the sound track. A GPU
   check on the owner's PC.
3. **Figures:** the protagonist's body, the Occupant, Maya's new animations.
4. **Scenes 0–4:**
   - the submission, the lobby and visitors' register, the knocks;
   - the stairs, 307's TV, the playback.
   - The Puja beats are retired as these land. The playthrough walks to
     Scene 4.
5. **Scenes 5–7:**
   - the flat texts (once approved);
   - the apparition;
   - the residents' register, the drawer, the keys.
6. **Scenes 8–11:**
   - the archive;
   - the hunt (from `chase.gd`);
   - the generator room (layout approved and built, 6 Dec 2026);
   - Maya's recording;
   - the false clips.
7. **Scene 12:** the loop and the ending.
8. **Art**, alongside 4–7: the exterior noir pass, the interior decay pass
   (3rd floor first).
9. **Documents:** the GDD and the Part I script rewritten from the approved
   pack; CLAUDE.md's story rules rewritten.
