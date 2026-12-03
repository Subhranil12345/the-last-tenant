# Phase 1 (visual improvements): implementation checklist and asset audit

**Status: PROPOSED for owner approval.** The owner approved the general
direction of Phase 1 on 3 Dec 2026 and asked for this checklist and audit
before any production. Nothing in sections 3 and 4 is built.

**Done for this document (no game content changed):**
- the flat-door count, checked against the building generator (section 1);
- an asset audit of every Phase 1 area (section 2);
- a set of "before" captures from fixed cameras:
  - the captures: `docs/snapshots/phase1/before/` (29 shots);
  - the script that takes them: `tests/phase1_captures.tscn`;
- a run of the full test suite as the baseline (section 3, step 0).

Labels are as in `docs/environment_plan_rev2_2026-12-03.md` (CANON,
APPROVED, PROPOSED, DEFERRED, OPEN, BUILT).

**Rules for every step (owner):**
- **Unchanged:**
  - the building's dimensions;
  - door openings (1.0 × 2.1 m);
  - hinge positions;
  - corridor widths (1.6 m);
  - stair lanes (1.4 m);
  - collision accuracy (within 1 cm).
- **No story content.**
  - No clue text, interaction or dialogue goes in. Phase 3 waits for the
    owner's review of texts.
  - Every paper stays a letterless placeholder until its text is approved.
  - The only lettering in Phase 1 is text that is already decided:
    - "SHANTI NIWAS APARTMENTS" (owner, 1 Dec 2026);
    - "ELECTRICAL / GENERATOR ROOM" (script, Scene 6);
    - flat numbers.

## 1. Verified counts (from `tools/greybox/gen_building.py`, 3 Dec 2026)

The generator places **41 doors**. **39 are flat doors.** The other two are
the generator-room door and the compound gate. How this was checked:
- by reading the generator's loops;
- by counting the `parent="Doors"` nodes in
  `levels/building/building_greybox.tscn`, which gives 41.

| Floor | Flat doors | Which | Finish |
|---|---|---|---|
| Ground | 7 | G-2 to G-8 (G-1 is the lobby) | varnished |
| 1st | 8 | 101 to 108 | varnished |
| 2nd | 8 | 201 to 208 | peeling paint |
| 3rd | 8 | 301 to 308 | peeling paint |
| 4th | 8 | 401 to 408 (behind the grill gate, never reached) | peeling paint |
| **Total** | **39** | | 15 varnished, 24 peeling |

The 39 flat doors by state:

| State | Count | Doors |
|---|---|---|
| Forced in Scene 3 | 1 | 307 |
| Ajar from the start | 2 | 103, 203 |
| Open after 307 | 2 | 303, 305 |
| Locked, lit window, no padlock | 3 | 105, 201, 405 |
| Padlocked | 31 | every other flat door |

**Other counts Phase 1 depends on:**

| Item | Count | Where it comes from |
|---|---|---|
| Ceiling fittings that conduit must reach | 28 | 1 lobby, 20 corridor (4 on each of 5 floors), 6 stair landings, 1 basement hall |
| Stair flights | 10 | 2 a storey from basement to 3rd. 8 can be walked (B to 3rd); 2 are seen through the grill gate |
| Flight size | 1.4 m lane | 8 risers to the mid landing, then 7 |
| Stair landings | 6 | B, G, 1 to 4 |
| Doorways inside flats (no leaf) | 6 | 103 ×2, 203 ×2, 305 ×1, 307 ×1. Not framed in Phase 1 |

**From step 0 on, the counts are checked by a test,** not by hand (section 3,
step 0).

## 2. Asset audit

### 2.1 What is there now (baseline captures)

Capture numbers refer to `docs/snapshots/phase1/before/`.

| Area | Now | Problem | Captures |
|---|---|---|---|
| Flat doors | Panelled leaf (props kit `Door_Panelled`), lever and peephole (`Door_Fittings`), padlock bolt on 31 doors | No frame: the leaf sits in a bare plaster opening | 02, 04, 05, 06 |
| Door paint (2nd to 4th) | `wood_paint_peeling` over the whole leaf | Reads as an even camouflage pattern, and all 24 doors look the same | 03, 04, 05, 24 |
| Generator-room door | The wooden flat door with peeling paint, and a floating label "GENERATOR ROOM" | **Two mismatches with the script.** Scene 6 says "A metal door is marked ELECTRICAL / GENERATOR ROOM" | 07 |
| Electrics | 28 ceiling fittings (tubes and domes) | No wiring, switches or doorbells anywhere, so the lamps look unconnected | 08, 09, 10 |
| Stairs | 10 flights between solid walls | No handrail | 11, 12, 13, 26 |
| Lobby | Watchman's table and chair (CC0), cartons, crate, pots, a hanging frame | Nothing says "residential society": no noticeboard, register or key board | 14, 15, 16, 28 |
| Basement | A bare hall: two pillars, one tube, a white chair, the label | Nothing says what the basement is for | 17, 18, 19, 27 |
| Compound gate | The flat's wooden door leaf in the wall opening | A wooden house door as a compound gate. The leaf is 2.08 m tall in a 2.0 m wall, so it stands 8 cm above the wall top | 20, 21, 29 |
| Name board | A grey box with a floating "SHANTI NIWAS APARTMENTS" label | Greybox | 20, 22, 23 |

**Fixed since the audit, at the owner's request (3 Dec 2026, outside Phase 1):**
- **Signs no longer glow.** Every painted sign was an unshaded Label3D with an
  outline, so it drew at full brightness in the dark and read as on-screen
  text: the flat numbers, the floor numbers by the lift, "GENERATOR ROOM",
  the name board, the shop boards and the street notices. All 79 are now
  shaded paint (one-sided, no outline), only as bright as the lamp or torch
  on them. The name board and the generator-room label are still the
  floating stand-ins that steps 8 and 6 replace.
- **Yard trees reworked, with wind.** Leaf cards are larger and fuller, and the
  crown shades as one volume. Trunk, branches and leaves sway together in a
  night breeze (`assets/shaders/tree_wind.gdshaderinc`); nothing below
  2.4 m moves. Captures: `docs/snapshots/trees_signs/before/` and `after/`.
- **Street windows and the empty flats behind them.** The street facade's 40
  windows were bare holes with near-clear greybox glass. Behind every bay
  except the lobby and the five real flats (103, 203, 303, 305, 307) was an
  empty shell; above the ground floor it had no floors, so a window looked
  into a hollow up to the roof. Now:
  - each window is a unit from `tools/blender/build_window_kit.py` (wooden
    frame with two glazed shutters, iron grill, sill, sunshade, dark night glass);
  - the 11 flats nobody enters, not counting the three with a lit window,
    have curtains drawn in one of four CC0 fabrics, now and then left a hand's
    width apart;
  - those bays are closed as dark rooms (7 floor slabs, 7 party walls).

  Unchanged: building dimensions, openings, the real flats and 307 (its
  glowing stand-in stays until Scene 7), and the three lit flats' stand-ins.
  Captures: `docs/snapshots/facade_windows/before/` and `after/`.
- The Phase 1 baseline in `docs/snapshots/phase1/before/` predates these fixes
  (any capture with a flat number, floor number, sign or yard tree in view).
  It is re-taken before step 1 starts, so each step's comparison shows only
  that step.

**Found during the audit, outside Phase 1's list:**
- **The grill gate above the 3rd floor** (`UpperGate`) is still a grey box,
  on the landing where Scene 4's plan will hang. The lift kit's collapsible
  gate (`Lift_Landing_Gate`) could replace it. It stays locked, and nothing
  about the 4th floor is said. See D9.
- **The doors already clip the wall when fully open.** At the 100° full
  swing, the leaf's hinge edge sinks up to about 4 cm into the plaster
  corner. It shows only when looking at an open door from inside the flat.
  Phase 1 keeps the hinges where they are, so this is reported rather than
  fixed. It also limits the door frames (D2).

### 2.2 Existing assets reused (all in the repository)

| Asset | Path | Phase 1 use | Step |
|---|---|---|---|
| Door leaf, fittings, padlock bolts | `assets/models/props/Door_Panelled.glb`, `Door_Fittings.glb`, `Door_Bolt_*.glb` | Unchanged. Frames fit around them | 1 |
| Door scene and script | `props/door/door.tscn`, `door.gd` | The frame becomes part of the door scene. The steel gate and the steel door share the script | 1, 6, 7 |
| Wood materials | `wood_dark_varnished`, `wood_paint_peeling` | Frames (varnished); the base wood under the new paint | 1, 2 |
| Metal materials | `iron_painted_rusty`, `metal_paint_worn`, `steel_stainless`, `lift_gate_paint` | Rails, gate, steel door, panel | 4, 6, 7 |
| Sign paint | `signboard_paint` | Name board | 8 |
| CC0 cable set (already downloaded) | `art_source/polyhaven/modular_electric_cables/` | 49 parts, of which only 2 are built (`Switch_Box`, `Junction_Box`). Unused so far: straights, bends, mounts, single and double light switches, covered sockets. They become the conduit runs and the switches | 3 |
| Lamp fittings and their light script | `props/lights/*.tscn`, `powered_light.gd` | Conduit targets. The emergency light uses the same script with its logic reversed | 3, 6 |
| Household kit | `Thermos_Plastic`, `Notebook_Closed`, `Clipboard`, `Toolbox_Metal`, `Wrench_Pipe`, `Shelves_Steel` | Desk flask; the basement log book and maintenance corner | 5, 6 |
| Clutter kit | `Carton`, `Crate_Plastic`, `Chair_Wooden`, `Stool_Painted`, `Ladder_Wooden` | Contents of the basement storage cage | 6 |
| Lift kit | `Lift_Landing_Gate` | The grill gate above the 3rd floor, if D9 says yes | (D9) |
| Paper generator | `tools/textures/make_placeholder_papers.py` | Letterless notices, register pages and log pages | 5, 6 |

### 2.3 CC0 candidates (Poly Haven, checked 3 Dec 2026)

All are CC0, checked through Poly Haven's public API and thumbnails. Each is
fetched with `tools/models/fetch_polyhaven_models.py` and built into a kit,
like the clutter.

| Asset id | Size (m) | Source tris | Verdict | Use | Step |
|---|---|---|---|---|---|
| `stationery_supplies` | 0.30 × 0.08 × 0.16 set | 4,412 | **Use** | Pens and a pen cup on the desk | 5 |
| `tool_cart` | 1.27 × 0.75 × 0.96 | 29,394 | **Use**, cut to 8k or fewer | The maintenance bench (a worn green steel cart) | 6 |
| `bench_vice_01` | 0.20 × 0.40 × 0.27 | 2,864 | **Use** | On the cart | 6 |
| `modular_chainlink_fence` | 8.1 m set | 89,232 (set) | **Use**, 2 to 3 panels | The storage cage | 6 |
| `modular_industrial_pipes_01` | 1.4 m set | 12,340 | **Use** | Pump header: pipes, flanges, valves | 6 |
| `modular_pipes` | 4.2 m set | 47,428 (set) | **Use**, a few parts | Galvanised risers in the basement | 6 |
| `gate_latch_01` | 0.21 × 0.07 × 0.09 | 5,480 | **Use** | Barrel bolt on the inside of the gate. Scene 7's lock goes on it later | 7 |
| `metal_tool_chest` | 0.69 × 0.41 × 0.65 | 14,576 | Optional | Maintenance corner | 6 |
| `vintage_flashlight` | 0.10 × 0.31 × 0.14 | 10,562 | Optional | The guard's torch. A long steel torch built in Blender may read better | 5 |
| `WoodenTable_03` | 1.33 × 0.56 × 0.83 | 2,298 | **Reject** | Turned out to be a drawer cabinet, not a bench (rev 2 listed it) | — |
| `Barrel_01` | 0.56 × 0.88 | 2,682 | **Reject** as it is | It carries an explosives placard | — |
| `korean_fire_extinguisher_01` | — | 9,913 | **Reject** | Korean lettering | — |
| `large_iron_gate` | 2.95 × 2.93 double gate | 38,140 | **Reject** | Does not fit the 1 m opening; style reference only | — |

`binder_notebook` (listed in rev 2) is already in the household kit as
`Notebook_Closed`.

### 2.4 New pieces (Blender, same validator and spec workflow)

Every piece gets:
- a spec in `tests/specs/`;
- a tri budget;
- a bounds check in `validate_assets.py`.

Visual-only pieces use the `_Detail` suffix (`visual_only` group). Colliding
pieces get a `_COL` hull that matches the mesh within 1 cm.

| Piece | Size (m) | Tri budget | Collision | Material | Step |
|---|---|---|---|---|---|
| `Door_Frame` (architrave, both faces, and the head) | 1.14 × 2.17, section 0.07 × 0.025 | 300 | none (visual only) | The leaf's finish | 1 |
| `Door_Steel` and `Door_Steel_Frame` (generator room) | Leaf 0.98 × 2.08 × 0.05, the same as `Door_Panelled` | 600 | the door's existing box | `metal_paint_worn` with a stencil decal | 6 |
| `Switchboard_Modular` (4 switches and a socket) | 0.20 × 0.12 × 0.03 | 300 | none | New: yellowed switch plastic | 3 |
| `Doorbell_Push` | 0.06 × 0.08 × 0.03 | 100 | none | Same | 3 |
| `Handrail_Flight` (40 mm pipe, a bracket every metre, end returns) | one per flight, 2.4 to 2.8 m along the slope | 400 | box along the rail | `iron_painted_rusty`, worn bright where hands go | 4 |
| `Noticeboard` (frame, soft board, pins, paper cards) | 0.90 × 0.60 × 0.03 | 400 | none | Wood, cork, placeholder papers | 5 |
| `KeyBoard` (plank, hooks, tags, keys) | 0.50 × 0.35 × 0.04 | 1,500 | none | Wood, brass | 5 |
| `Register_Open` (ledger, open) | 0.42 × 0.30 × 0.03 | 300 | none | Cloth cover, letterless placeholder page | 5 |
| `Newspaper_Folded` | 0.30 × 0.20 × 0.01 | 100 | none | Placeholder newsprint (no legible text) | 5 |
| `Pump_Monoblock` (×2 on a plinth) | 0.6 × 0.3 × 0.35 each | 1,500 | box | Painted cast iron | 6 |
| `Panel_Main_Meters` (main switch and a bank of 39 meters) | 1.6 × 0.25 × 1.8 | 3,000 | box | Grey steel; meter glass | 6 |
| `Light_Emergency_Twin` (battery box, two lamps) | 0.35 × 0.10 × 0.12 | 300 | none | Plastic; lamp glass | 6 |
| Stencils (decals) | — | — | — | "ELECTRICAL / GENERATOR ROOM" (canon); a "GENERATOR" arrow at the foot of the stairs (PROPOSED) | 6 |
| `Gate_Steel` (sheet steel below, bars above, posts) | Leaf 0.98 × 1.95; fits the 2.0 m wall | 1,500 | box matching the leaf | New: gate paint (palette D6) | 7 |
| `NameBoard_Steel` (painted board, bracket lamp) | 3.0 × 0.7, the existing footprint | 500 | the existing box | `signboard_paint` with lettering and rust | 8 |

**Fonts.** None are in the project yet. Each would be an OFL font, recorded
in `CREDITS.md`:
- a stencil face (Stardos Stencil);
- a painted-sign sans for the name board;
- a handwriting face for later, `[font TBD]`.

All lettering is in English. A second script would hint at a region, and no
region is decided.

## 3. Implementation checklist

### Step 0: preparation (part done)

- [x] Flat doors counted: 39 (section 1).
- [x] Fixed "before" captures, 29 shots: `docs/snapshots/phase1/before/`.
  - Re-run with `--stage=<name>`. The same file name is the same camera.
  - Saved as JPEG (quality 90), so a set is a few MB, not 40. One set per
    step goes into Git LFS.
- [x] Baseline test run: all suites pass (the table at the end of this step).
- [ ] **Inspection walk-through,** added to `building_playthrough_test`. It
  uses real movement input, as the critical-path walk already does, and
  fails at the exact spot if the player is stuck for 2 s. The route:
  - every walkable flight from the basement to the 3rd floor, up and down;
  - the G, 1st, 2nd and 3rd corridors to the dead end and back;
  - into 103 and 203, and into 303 and 305 after the necklace;
  - the basement hall to the generator-room door;
  - lobby to gate to pavement.
- [ ] **A rendered recording of the same walk** (`--write-movie`), for review
  frame by frame.
  - I cannot play the game by hand. My "real walk-through" is this:
    - the real player controller, with real input;
    - the real level;
    - physics as in play;
    - recorded on video.
  - **I recommend the owner also walks it after steps 1, 4 and 7** (doors,
    stairs, gate).
- [ ] **New automated checks in `building_test`:**
  - door count: 39 flat doors, plus the generator room and the gate;
  - every frame is centred on its opening and never inside the 1.0 × 2.1 m
    section;
  - every leaf, swept from closed to fully open in 5° steps, never touches its
    frame;
  - no clutter piece overlaps a frame, rail, switchboard or conduit
    footprint;
  - every conduit run ends within 5 cm of a fitting;
  - the clear width of every flight is measured and reported.

**Baseline test result.** `python tools/run_tests.py`, run on 3 Dec 2026 on
commit `b492017` plus the capture script (no game content changed):

| Suite | Result |
|---|---|
| Blender asset audit | PASS (164 checks) |
| Godot import | PASS (0 checks, as in earlier runs) |
| GLB import | PASS (1,388 checks) |
| Collision | PASS (314 checks) |
| Gameplay unit tests | PASS (159 checks, 2 skipped) |
| Story regression | PASS (71 checks, 2 skipped) |

All pass. The skipped checks were skipped before this work too.

### Step 1: door frames (39 flat doors)

**Where the frame lives.** The frame is part of `props/door/door.tscn`, as a
fixed child outside the hinge:
- Every door gets its frame centred on its opening automatically, so the
  count always follows the generator.
- `Door.finish` paints the frame and the leaf alike.
- A new export, `has_frame` (default on), is switched off by the generator
  for the gate and the generator-room door; steps 6 and 7 give those their
  own.

**Geometry** (door-local: the hinge at the opening edge, on the wall's
centreline):
- **Opening:** 1.0 × 2.1 m in a 0.2 m wall.
- **Leaf:** 0.98 × 2.08 × 0.05 m, centred in the wall (unchanged).
- **Corridor face:** architrave 70 mm wide, standing 25 mm proud of the wall.
  - Two legs and a head, mitred.
  - Its inner edge is flush with the opening edge, so the opening is not
    narrowed.
- **Flat-side face** (the side the door swings to):
  - the head and the latch-side leg as on the corridor face;
  - **the hinge-side leg must clear the leaf at full swing.** By geometry, at
    100° the leaf passes 43 to 47 mm beyond the opening edge, so that leg
    starts 50 mm out. See D2.
- **No lining inside the reveal** (it would narrow the opening).
- **No back face against the wall** (no coplanar faces), and 1 mm off the
  plaster.
- **Visual only.** Wall and door collision are unchanged.

**Fit with what is already on the doors:**
- **Padlock bolts (31 doors):** the keeper reaches past the leaf edge.
  Re-seat it on the architrave face if they meet; the test above catches
  this.
- **Flat-number labels:** kept at least 2 cm above the head; raise them if
  needed.
- **Levers and peephole:** not affected.

**307:** see D3.

**Tests:** the step 0 frame checks; `run_tests.py` (asset audit for the new
spec, GLB import, collision audit, z-fight audit, gameplay, story).

**Walk:** corridors G to 3rd; into 103, 203, 303, 305 and 307.

**Captures:** 01 to 07, 24.

### Step 2: peeling-paint rework (24 doors, and their frames)

- **Shader:** `door_paint.gdshader` paints a layer over the existing wood
  texture.
  - **Peeling** gathers at the lock rail, the bottom rail and the edges (where
    hands, feet and damp reach), not evenly.
  - **Varied per door** through instance uniforms (one material, no
    per-door copies):
    - paint colour, from a palette (D6);
    - how much has peeled, more on higher floors;
    - texture offset.
- **Varnished doors** (G and 1st) are unchanged.
- **Tests:**
  - no two peeling doors share colour, offset and amount;
  - materials load;
  - frame time unchanged within noise (a 3rd-floor capture with the frame
    time printed).
- **Captures:** 03, 04, 05, 07, 24, 25.

### Step 3: electrical fittings and surface conduit

- **Conduit:** surface conduit from the CC0 cable set.
  - From a switchboard on each landing, up the wall and along the corridor
    ceiling line (5 cm down, no coplanar faces), to each of the 28 fittings.
  - Junction boxes at the branches.
- **Switchboards:**
  - one on each landing (6);
  - one in the lobby by the entrance;
  - a doorbell push on the latch side of every flat door (39), at 1.35 m,
    outside the architrave.
- **Meter bank:** in the basement with the main panel (step 6), not in the
  lobby. The lobby's west wall stays free for the noticeboard (D8).
- **Rules:** visual only, at most 4 cm proud. Nothing over a frame, label or
  clutter piece, or inside a door's swing.
- **Tests:**
  - every fitting has a conduit end;
  - nothing in an opening or a swing;
  - z-fight audit.
- **Captures:** 08, 09, 10, 02 (the doorbell beside 101), 04.

### Step 4: staircase handrails (10 flights)

- **Placement:** one rail on the middle wall of each flight. It turns round
  the end of the middle wall at the mid landing, as on a real dog-leg stair
  built round a wall.
- **Rail:** 40 mm pipe at 0.9 m above the line of the steps, 65 mm off the
  wall, with returns at the ends.
- **Collision:** a box along the rail, matching it within 1 cm.
  - Walls are unchanged.
  - **The walkable width of the lane drops from 1.40 to about 1.32 m on the
    rail side** (D4).
- **Tests:**
  - the inspection walk up and down every flight;
  - the rails continue from flight to flight (ends within 2 cm);
  - clear width reported;
  - no snag (stuck detection).
- **Captures:** 11, 12, 13, 26.

### Step 5: lobby noticeboard and desk props

- **Noticeboard:** on the lobby's west wall by the lift, centre about 1.5 m
  up.
  - Every paper on it is a letterless placeholder until L2 to L6 are
    approved.
  - It must not overlap the existing hanging frame or the conduit.
- **Desk:**
  - the register, open, its entries letterless (and no 11:40 entry when text
    comes);
  - pens (`stationery_supplies`);
  - a folded newspaper (nothing legible);
  - the flask (`Thermos_Plastic`);
  - a torch.
- **Key board:** built in this step. Which keys hang on it is clue K1, so it
  waits for D5.
- **The small building-plan copy (L6):** waits for Phase 2 (S4).
- **Tests:**
  - every item rests on a surface (a support check, nothing floating);
  - the walk from the gate to the stairs is unchanged;
  - collision audit.
- **Captures:** 14, 15, 16, 28.

### Step 6: basement landmarks, and the generator-room door

- **Landmarks:**
  - the main panel and meter bank;
  - two pumps with the pipe header (still, no power);
  - galvanised risers;
  - a chain-link storage cage of old furniture (clutter kit);
  - an empty cycle stand.
- **Maintenance corner:** the tool cart with the vice, a toolbox, the log book
  (`Notebook_Closed`, its pages letterless).
- **The Scene 6 note:**
  - Wording approved: "Generator-room key with the night security guard."
  - It goes in with its interaction in Phase 2, not here.
- **Battery emergency lights (3 or 4):**
  - Off while the building has power; they come on when it fails (the
    `PoweredLight` logic reversed).
  - One flickers, dying. They and the torch are the only light.
- **Generator-room door (D7):**
  - becomes a steel door in a steel frame, as the script says;
  - same opening, hinge and swing;
  - with a keyhole for Scene 9's key (Phase 2);
  - stencilled "ELECTRICAL / GENERATOR ROOM", the script's text;
  - the floating label goes.
- **Collision:** landmarks stand against the walls with matching colliders.
  The route from the stairs to the generator door keeps at least 1.2 m clear.
- **Tests:**
  - the inspection walk;
  - emergency lights off before the cut and on after it;
  - collision and z-fight audits;
  - the door tests run against the steel door.
- **Captures:** 07, 17, 18, 19, 27.

### Step 7: steel compound gate

- **Scene:** a new `props/door/gate.tscn` sharing `door.gd`. The leaf size
  comes from the scene, not the `PANEL_SIZE` constant (`door.gd` and its
  tests change to match).
- **Leaf:** 0.98 × 1.95 m (fixes the 8 cm overshoot), on steel posts.
- **Latch:** the barrel bolt (`gate_latch_01`) on the inside. Scene 7's lock
  is Phase 2.
- **Unchanged:**
  - the hinge (3.0, 0, 14.1);
  - the 100° swing;
  - standing 35° ajar;
  - pushing open on contact (Scene 1: "He pushes it inward").
- **Tests:**
  - prologue test (the arrival);
  - street test;
  - collision audit;
  - inspection walk lobby to gate to pavement.
- **Captures:** 20, 21, 29.

### Step 8: Shanti Niwas name board

- **Board:** painted steel on the compound wall's street face, on today's
  footprint (x 4.5 to 7.5, y 1.05 to 1.75).
  - Lettering: "SHANTI NIWAS APARTMENTS".
  - Rust streaks.
- **Lamp:** a bracket lamp above, on the building's power, so it goes dark
  after the cut.
- **The floating label goes.** The phone map's destination name is
  unchanged.
- **Tests:**
  - street test;
  - the lamp follows `POWER_OUT`;
  - readable from the main road (capture).
- **Captures:** 20, 22, 23.

### After every step (the owner's routine)

1. **Before:** the previous step's "after" set, or `--stage=before` if
   nothing has changed since.
2. **Build it** on a feature branch (`feature/phase1-visual`, branched from
   the current unmerged branch). Nothing is merged without approval.
3. **Tests:** `python tools/run_tests.py`.
   - Report the count for every suite.
   - Quote any failure word for word.
   - Nothing is called passing unless it ran.
4. **Walk:** the inspection walk-through and its recording. Say what was
   looked at, and what it cannot show.
5. **Captures:** `--stage=stepN_after`, and a side-by-side sheet of before and
   after.
6. **Records:**
   - `PROGRESS.md`;
   - this document's status line for the step;
   - CLAUDE.md, if a rule changed.
7. **Report to the owner;** the next step waits for the go.

## 4. Decisions needed

**For Phase 1** (my recommendation first):

| # | Question | Options |
|---|---|---|
| D1 | Start production? | (a) Step 0 then step 1, reporting before step 2 **(recommended)**; (b) all eight steps with a report after each |
| D2 | Door swing against the inner frame | (a) The hinge-side leg on the flat side starts 50 mm out. No change to the doors; it shows only inside the five flats you can enter **(recommended)**; (b) cap the swing at 90°, so the leg starts 30 mm out; (c) no hinge-side leg on the flat side |
| D3 | 307's frame | (a) The same frame as every flat door, breach unchanged **(recommended:** a missing frame would single it out); (b) leave 307 unframed. A frame that splits when forced (the script: "the door frame progressively gives way") would be a later, separate approval |
| D4 | Handrails | (a) Rails that collide; the lane's walkable width becomes about 1.32 m on the rail side, walls unchanged **(recommended)**; (b) visual only (breaks the 1 cm collision rule; not recommended) |
| D5 | Key board keys (clue K1) | (a) Approve K1 now (103 present; 305 and GEN. ROOM empty) so step 5 places it; (b) build it in step 5 and hang it when K1 is approved **(recommended** while texts are under review) |
| D6 | Paint colours: doors, frames, gate | Proposed: faded brown, bottle green, blue-grey and cream for the doors; dark green for the gate |
| D7 | Generator-room door | Replace it with a steel door stencilled "ELECTRICAL / GENERATOR ROOM", as the script says (step 6) **(recommended)** |
| D8 | Meter bank | In the basement with the main panel **(recommended)**, or in the lobby |
| D9 | The grill gate above the 3rd floor (grey box) | (a) Replace it with the lift kit's collapsible gate as a ninth step. Still locked, nothing said about the 4th floor; (b) leave it for later |

**Story decisions** (not blocking Phase 1):
- **305's kerosene lantern:** see rev 2.1, question 2.
- **The television and the power rule:** see rev 2.1, question 3.
