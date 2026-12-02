# Shanti Niwas: interior expansion — audit and proposal

Written 2 Dec 2026 in answer to the "Interior Expansion and Environmental
Storytelling Plan". The owner answered section 7 the same day ("go with your
recommendations and start with the per floor repaint"): the answers are
recorded there. **Built:** the corridor dressing and the per-floor repaint
(section 2), the basement fix (section 1), the flat module and the four
optional flats 103, 203, 303 and 305, each furnished and with its thing to
look at, the bolt and padlock on the doors that never open, and the
per-floor lights (section 6 says what was built). **Not built:** anything
that needs sound (Phase 2) or Scenes 4–12, and the words of the four things
to look at, which are marked `[TBD]`.

Every number below comes from the building generator
(`tools/greybox/gen_building.py`) or from rays cast against the built level's
collision (40 flat volumes probed), not from assumptions.

## 1. Audit: the building as built

*This section is the audit as it stood on 2 Dec 2026, before any flat was
added. What has been built since is in section 6.*

Axes: +X east, +Y up, +Z south (the street). Storey *n* has its floor at
y = 3*n* (basement −1 … 4th floor 4). Slabs 0.2 m, clear height 2.8 m.

| Part | Where | Size |
|---|---|---|
| Lift shaft | x −2…0 | car parked on the 3rd floor |
| Stair core | x 0…3, landing z −1.6…0 | two 1.4 m flights per storey |
| Corridor (ground–4th) | x 3…27, z −1.6…0 | 24 × 1.6 m, window in the east end wall |
| Street-side flats (odd numbers) | z 0.2…8.2 | x01: 9 × 8 m (x 0…9); x03, x05, x07: 6 × 8 m (x 9…15, 15…21, 21…27) |
| North-side flats (even numbers) | would be z −1.8…−9.8 | **not built** (see below) |
| Flat doors | x 7–8, 13–14, 19–20, 25–26 in both corridor walls | 1.0 × 2.1 m, each 2 m from its flat's east wall |
| Lobby | ground floor, x 0…9, z 0…8.2 | replaces G-1; entrance x 3…5 |
| Basement hall | x 3…21, z −6…2 | generator-room door in the east wall |

Numbering: ground floor G-2…G-8 (no G-1), upper floors n01…n08. 39 flat
doors, the generator-room door and the compound gate: 41 doors, 40 locked,
one of them (307) forceable.

### What is behind the doors

| | Street side (odd) | North side (even) |
|---|---|---|
| Ground | G-3/5/7 share one undivided space with a floor, no ceiling, no party walls | doors only; open air behind them (the basement's roof slab is the only thing there) |
| 1st, 2nd | facade and windows only: no floor, no ceiling, no party walls. Behind a door is a drop inside the shell | doors only; nothing behind |
| 3rd | **307 is the only room in the building**: 6 × 8 m, front room 6 × 4, bedroom 6 × 3.8. 301–305 are hollow | doors only; nothing behind |
| 4th | 407 has a floor (307's ceiling) and the roof, no west wall. The rest is hollow | doors only; nothing behind |

### Where the player can go today

Street, yard, lobby, basement hall, every landing and corridor from the
basement to the 3rd floor, and 307 once its door is forced. The 4th floor is
closed by the locked grill gate on the 3rd-floor landing (decided 30 Nov
2026). The power is cut on the ground floor (second lift press), so every
upper floor is seen by phone torch.

### Structural blockers for the proposal

| Proposed flat | Finding |
|---|---|
| 103 (1st, street side) | Possible. Facade, windows and door exist. Needs a floor, a ceiling, two party walls and a partition. |
| 204 (2nd, north side) | **Blocked.** There is no building north of the corridor wall on any floor. |
| 305 (3rd, street side) | Possible. Shares 307's west wall. Needs a floor, a ceiling, one party wall and a partition. |
| 307 | Exists. Untouched by this plan. Note: the plan says "preserve the established radio". The radio was replaced by the haunted TV on 2 Dec 2026 (owner's decision). |
| 308 (3rd, north side) | **Blocked**, same reason as 204. |
| 402 (4th, north side) | **Blocked twice**: no building there, and the 4th floor is behind the grill gate. |

Other things that limit the plan:

- **When rooms can be visited.** Scenes 4–12 are not built and depend on open
  story decisions. Before 307 the player is climbing in the dark and is told
  to hurry from the 3rd floor on. Whether he comes back down through the
  floors decides when optional rooms are reachable at all.
- **All flat doors look the same** (one door scene, 39 copies). The plan asks
  that doors you cannot open do not look like doors you can. That needs a
  second door state (padlock and hasp, or similar) on up to 34 doors.
  **Done 2 Dec 2026** (`Door.padlocked`, section 6).
- **Basement leak (existing defect, found during this audit). Fixed
  2 Dec 2026**, approved by the owner. The basement hall was open to the
  outside at its north-west corner: a 0.47 m slot at x 3.0, z −6.0…−5.53,
  full height. Too narrow to walk through, but the sky showed through it.
  One wall block closes it: `HallNorthWestWall`, x 2.8…3.0, z −6.2…−5.533,
  y −3.2…0 (0.2 m deeper than first proposed, so it overlaps the edge of the
  floor slab and leaves no hairline). `_test_basement_is_closed` casts 4320
  rays from inside the hall; none gets out.
- **Basement north wall shaded as an outside wall (existing defect, found
  while checking that fix). Fixed 2 Dec 2026.** The hall runs under the back
  yard, 0.67 m past the north side of the envelope the wall shader uses to
  tell inside faces from outside ones. Its north wall and the strip of floor
  and ceiling along it were drawn as outside surfaces (plinth stone, algae,
  moss) while the other three walls were raw cement. The shader now treats
  everything more than 0.1 m below ground as inside. Nothing above ground
  changes: the only surfaces below ground that use the shader with an envelope
  are this building's basement and the undersides of its ground slabs.
- **307's own room light has no fitting.** The four window lights
  (`MayaWindowLights` in `part1.tscn`) sit inside flats 103, 201, 307 and 405
  to light their curtains for the street. Only 307 can be entered, and in the
  built sequence the power is out before the player gets there, so it is not
  seen lit from inside. If a later scene brings the power back it needs a
  fitting. **Not changed**: it is inside 307. (103's window light was moved
  to 105 when 103 became a room: section 6.)

## 2. Done in this pass (corridor dressing only)

- 53 clutter pieces on the ground, 1st, 2nd and 3rd floors and in the
  basement (15 CC0 Poly Haven models), 5 framed photographs, exposed plumbing
  along every corridor. Rules and checks: see the comment block in
  `gen_building.py` and `_test_clutter` in `tests/building_test.gd`.
- Floor identities so far, **by props only**: ground lit and looked-after
  (an empty wheelchair at the far end of the corridor), 1st lived-in (shoe
  racks, pots, family photographs), 2nd abandoned repairs (cement, a step
  ladder under the end window, rubbish bags), 3rd sparse (crutches on the
  landing, a crooked family photograph; nothing outside 307). The 4th floor
  is bare because it cannot be reached.
- Per-floor lights were built later (section 6, step 5). Not done:
  per-floor sound (Phase 2).

### Per-floor repaint (built 2 Dec 2026)

Each corridor above the ground floor has its own wall finish, after the
owner's reference pictures. A finish covers the corridor's north, south and
end walls and the landing's south wall; the stair core keeps its own finish
on every floor. The ground floor keeps the building's standard finish (it had
no reference picture).

| Floor | Finish | Walls | Dado | Condition |
|---|---|---|---|---|
| Ground | `building_wall` | pale green-white | dark teal, 1.05 m | standard damp and seepage |
| 1st | `corridor_wall_1` | warm yellow | none: a 12 cm brown skirting line | looked after: little damp, no peel, little grime |
| 2nd | `corridor_wall_2` | yellowed cream | turquoise, 1.3 m | the wet floor: full damp, leak runs from the ceiling line, black mould and a pale salt crust at the skirting, seepage rings; water standing on the tiles (`corridor_floor_2`) and a stained ceiling (`corridor_floor_3`, the slab above) |
| 3rd | `corridor_wall_3` | dull grey-green, dark | dark brown, 1.05 m | dirty: heavy grime, damp, some mould |
| 4th | `corridor_wall_4` | blue | none | abandoned: paint flaking off, damp, leak runs (not reachable: behind the grill gate) |

How it works: the weathered-plaster shader took five new inside-only settings
(`upper_damp`, `interior_streaks`, `mould`, `puddles`, `interior_grime`), all
defaulting to the old look. The finishes are defined in
`tools/textures/fetch_polyhaven.py` (`WEATHERED`) and assigned per storey in
`tools/greybox/gen_building.py` (`CORRIDOR_WALL`, `CORRIDOR_SLAB`). A finish
may only change the inside of its walls: `_test_floor_finishes` in
`tests/building_test.gd` checks that every corridor wall carries its floor's
finish, that everything driving the outside is identical on all of them, and
that the five wall colours differ.

The player sees the ground floor lit and floors 1–3 only by phone torch (the
power is cut on the way up), so each finish was checked both ways.

### Against the owner's four reference pictures

The fourth one was inside the saved ChatGPT page (`fourth floor.html`), not a
picture file; it is the "abandoned hallway" image there.

| Floor | The picture | In the building now | Still to do (proposal) |
|---|---|---|---|
| 1st | A warm, looked-after corridor: yellow walls, dome ceiling lamps, patterned tiles, a fire extinguisher on the wall, switch plates, louvred vents over the doors | Warm yellow walls in good repair; shoe racks, pots, a stool, a chair, two family photographs; dome ceiling lamps, all of them working (step 5) | A fire extinguisher and switch plates (to model); patterned tiles |
| 2nd | A damp service corridor: cream over a teal dado, pipes on brackets under the ceiling, boxed tube fittings, wet tiles, stains at the skirting | Cream over a turquoise dado, leak runs, mould and salts at the skirting, water standing on the tiles; pipes under the ceiling (on every floor), tube lights (one flickers outside 203, one is dead, one batten has no tube), cement bags, cans, rubbish bags, a step ladder | Dripping water (sound and particles, Phase 2) |
| 3rd | A dark corridor: wall lamps and pendants, framed pictures, a chair by the end door, a rug | Dark, dirty walls over a brown dado; two framed photographs (one hanging crooked), a chair turned sideways, crutches on the landing; nothing near 307; tube lights, all dead but the one outside 307, which flickers | Wall lamps and pendants: not built (the power is out before the player gets here) |
| 4th | Abandoned: blue walls shedding their paint, doors standing open, rubble on the floor, one bare bulb | Blue walls shedding their paint; tube lights, all dead. Nothing else: the floor stays behind the grill gate (decision 2) | Nothing planned |

## 3. Options for the room allocation

**A. Street side only (recommended).** Use the shell that exists. Swap the
three blocked numbers for odd ones. No change to the outline of the building,
no renumbering of doors, no new exterior.

**B. Sealed north rooms.** Build 204 and 308 as closed boxes behind their
existing doors, the way 307 is a box inside the shell, with windows shuttered
from inside so no exterior is needed (nothing can see the north face). Keeps
the proposed numbers. Adds volume outside the present envelope.

**C. A real north wing** on all five floors with its own facade. Most work;
only worth it if the north face is ever seen.

402 needs the gate decision under every option.

## 4. Proposed allocation (option A)

Themes are the proposal's own. All story content stays `[TBD]`: no link
between any tenant and Maya, Puja or the entities is implied.

| Floor | Flat | Size | Theme (from the proposal) | Note |
|---|---|---|---|---|
| 1st | 103 | 6 × 8 m | Former tenant's belongings, family history | Prototype room: first optional door on the climb |
| 2nd | 203 (was 204) | 6 × 8 m | Water damage, maintenance mystery | Same module as 103 |
| 3rd | 305 | 6 × 8 m | Recent occupancy | Next door to 307: decide whether sounds from 307 carry |
| 3rd | 303 (was 308) | 6 × 8 m | Optional unexplained activity | Two doors from 307; 301 (9 × 8 m) is the alternative |
| 3rd | 307 | 6 × 8 m | Main story | Untouched |
| 4th | none (was 402) | — | Abandoned tenant, records | Needs the gate opened, or move the theme to 105 |

Corridors keep their geometry. Per-floor differences would come from wall
condition (the weathered-plaster material already takes per-zone settings),
light behaviour (steady, flickering, dead tubes; only seen before the power
cut unless the power comes back), props (started in this pass) and sound
(Phase 2).

## 5. Modular asset plan

**One shell module in the generator.** `flat(storey, bay, layout, finish)`
builds floor, ceiling, party walls and partition for a 6 × 8 m bay, as CSG
like 307 (collision is the visible geometry, so the 1 cm rule holds by
construction). Layouts: 307's crosswise partition (front room + bedroom), a
lengthwise split, one large room with a kitchen recess. Window state per
flat: curtained, shuttered, bare.

**Reused as is:** interior kit (10 pieces), clutter kit (15), framed
photographs, tube lights, powered lights, doors, `Interactable` and the item
inspector for each room's discovery.

**New CC0 pieces** (all checked to exist in Poly Haven's catalogue; same
fetch, build and spec scripts as the clutter kit):

| Use | Poly Haven ids |
|---|---|
| Living | `painted_wooden_sofa`, `vintage_day_bed`, `throw_pillows_01`, `painted_wooden_cabinet_02`, `drawer_cabinet`, `vintage_wooden_drawer_01`, `wooden_bookshelf_worn`, `steel_frame_shelves_01`, `ornate_mirror_01`, `standing_picture_frame_01`, `alarm_clock_01`, `vintage_suitcase`, `wicker_basket_01`, `Rockingchair_01` |
| Kitchen | `electric_stove`, `vintage_electric_kettle`, `brass_pot_01`, `brass_pot_02`, `brass_pan_01`, `pot_enamel_01`, `wooden_cutting_board`, `plastic_bottle_gallon` |
| Keepsakes | `brass_diya_lantern`, `brass_vase_01`, `vintage_oil_lamp` |
| Maintenance (2nd floor) | `metal_toolbox`, `pipe_wrench`, `modular_pipes`, `bleach_bottle`, `dustpan`, `rubber_boots`, `wooden_bucket_01` |
| Records | `metal_office_desk`, `binder_notebook`, `clipboard`, `book_encyclopedia_set_01`, `medical_box` |

About 37 models. At 1k textures that is roughly 100–150 MB more in the
repository (Git LFS).

**To be modelled in Blender** (no CC0 match found): padlock and hasp, steel
almirah, plastic bucket and mug, rolled bedding, wall calendar, switchboard
and switch plates, cloth curtain panels, newspaper stacks, a wall-hung fire
extinguisher (Poly Haven's has Korean lettering on it, so it was dropped from
the clutter kit), a dome ceiling lamp. About 10 pieces through
`build_props_kit.py`, each with a validator spec.

**Fetched and built (2 Dec 2026):**

- The household kit, `assets/models/household/`, 31 CC0 pieces (sources in
  its `CREDITS.md`): `Daybed_Cane`, `Sofa_Painted`, `Chair_Rocking`,
  `Bookshelf_Worn` (an empty shelf), `Suitcase_Plain`, `Frame_Standing`,
  `Clock_Alarm`, `Kettle_Old`, `Pot_Brass_Lidded`, `Pot_Brass_Open`,
  `Pan_Brass`, `Bottle_Gallon`, `Basket_Wicker`, `Board_Cutting`,
  `Toolbox_Metal`, `Wrench_Pipe`, `Bottle_Bleach`, `Dustpan`, `Boots_Rubber`,
  `Shelves_Steel`, `Clipboard`, `Desk_Metal`, `Notebook_Closed`,
  `Lantern_Kerosene`, `Thermos_Plastic`, `Chair_Painted_Tall`,
  `Chair_School`, `Stool_Workshop`, `Stool_Wooden`, `Player_Cassette`, and
  `Sofa_Painted_Upended` (the same sofa stood on its end: a variant made by
  the build script's `ROLLS` table, not a second download).
- The clutter kit gained `Chair_Wooden_Fallen` (the wooden chair on its
  back, by `TILTS`): 16 pieces.
- Modelled by hand in the props kit (`build_props_kit.py`), each with its
  entry in `tests/specs/props_kit.json`: `Stove_Gas_2Burner` (in place of the
  electric stove on the list), the door bolt with its padlock
  (`Door_Bolt_Right`, `Door_Bolt_Left`), `Bucket_Plastic_Red` and
  `Bucket_Plastic_Blue`, and `Lamp_Dome`, the dome ceiling lamp.

Not fetched or modelled, because no room needed them: the rest of both
lists (among them the steel almirah, rolled bedding, a wall calendar, switch
plates, curtain panels, newspaper stacks, the fire extinguisher).

**Per room:** its own furniture mix, one inspectable discovery (`ItemData`,
text `[TBD]`), a light and an ambience slot. No jumpscare by default, no key
required, never on the main path.

**Tests per room** (same pattern as 307): pieces inside the room and on
their supports, no overlaps, a capsule sweep of the walk through the room,
collision and z-fight audits, and the full playthrough unchanged.

## 6. Order of work, and what has been built

1. ~~Per-floor wall condition~~ (done first, at the owner's request: section 2).
2. ~~Shell module and flat 103 as the prototype (empty room, tests).~~ Built
   2 Dec 2026: "The flat module" below.
3. ~~Dress 103, its discovery, sealed-door look on the other doors.~~ Built
   2 Dec 2026: "Flat 103" and "Padlocked doors" below.
4. ~~203, then 305 and 303.~~ Built 2 Dec 2026: "Flat 203", "Flats 303 and
   305" and "Doors that open later" below.
5. ~~Per-floor lights.~~ Built 2 Dec 2026: "Per-floor lights" below.
6. ~~Collision and navigation tests, playthrough regression, docs.~~ Done for
   each step as it was built, and the whole suite once more at the end:
   `python tools/run_tests.py` ALL PASS, 2 Dec 2026 10:30 (asset audits 149,
   GLB import 1269, collision 292, gameplay 122 and story 65 checks; 4
   skipped, all of them scenes that are not built).
   The run before that one was marked FAIL although every check had passed:
   the street test's process crashed on its way out. Not the expansion: an
   engine bug in the sound generator of the TV, as old as Phase 0, which could
   also crash or hang the game when it quits. Fixed in
   `props/tv/haunted_tv.gd` (godotengine/godot#92349; the tools that found it
   are in `tools/debug/`).

### The flat module (step 2)

One table in `tools/greybox/gen_building.py` describes every flat the player
can enter besides 307: `OPTIONAL_FLATS`, number → storey, bay, wall and floor
finish, partitions with their doorways, and how the door is found. From it
the generator builds the floor and ceiling slabs, the party walls, the
partitions, and the room's side of the corridor wall and of the street
facade. It is all CSG in the building's own body, like 307: the collision is
the visible geometry.

Flat 103 (1st floor, x 9.2…15.0, z 0.2…8.2, 2.8 m clear):

| Room | Where | Size | Opens to |
|---|---|---|---|
| Front room | x 11.8…15.0, z 0.2…8.2 | 3.2 × 8.0 m | the corridor (door x 13…14), a street window |
| Kitchen | x 9.2…11.6, z 0.2…4.0 | 2.4 × 3.8 m | the front room (doorway z 2.2…3.2); no window |
| Bedroom | x 9.2…11.6, z 4.2…8.2 | 2.4 × 4.0 m | the front room (doorway z 5.4…6.4), a street window |

Its door is unlocked and stands a hand's width open (12 degrees), so it
cannot be taken for a sealed one; it swings fully open when it is pushed or
walked into. Walls `flat103_wall` (rose distemper gone patchy with damp),
floor `flat103_floor` (beige tiles).

Two things moved because of it:

- **The lit window.** One of the four stand-in window lights that show the
  street somebody is home was inside 103. A flat that is lit from the street
  and dark when you walk into it would be a contradiction, so that light and
  its curtain moved to 105 (`MayaWindowLights/Flat105` in `part1.tscn`). The
  rule is tested: no stand-in light or glowing curtain inside a flat the
  player can walk into.
- **Street lamps reach in.** The street lamps cast no shadows, so their
  light passes through the facade into the rooms behind it (103, and 307
  too). **Not changed**: giving the two nearest lamps shadows would fix it
  and costs render time; it is the owner's call.

### Flat 103 (step 3): "Former tenant's belongings, family history"

Packed up and left. What stands in a flat is described in the generator too
(`dress_103()`, written with the `Dressing` helper, which refuses a piece
that sticks out of the flat or into another piece) and lands under
`Building/Flats/Flat103` in the level:

- **Front room:** a sofa under two portraits, an emptied bookshelf, a bench
  with a wall clock over it, a shoe rack by the door, a rocking chair turned
  to the street window, three cartons nobody came back for.
- **Kitchen:** a stone cooking platform on plastered piers along the west
  wall (built in, 0.85 m high) with a two-burner gas stove, a brass pot on
  it, a kettle, a cutting board, a pan and a water bottle; the gas cylinder,
  a water can, a crate and a clay pot under it; a stool with a second clay
  pot, a rack, a broom, a carton.
- **Bedroom:** a day bed, a nightstand under the window with an alarm clock
  and a framed photograph, a cupboard, a suitcase, a carton with a basket.
- **Ceiling:** a fan in the front room and in the bedroom, a tube light in
  every room. The tubes are dead fittings (`props/lights/tube_light_dead.tscn`):
  nobody lives here, so they stay dark with or without power.

31 pieces of furniture and household things (25 different models), 3 things
on the walls, 5 on the ceiling.

**The thing to look at** is the framed photograph on the nightstand. It is
picked up, turned over in the item inspector and put back
(`ExamineItem`, `props/decor/standing_photo.tscn`): it is not taken, it can
be looked at again, and looking at it changes nothing in the story. Its item
is `story/items/photo_flat_103.tres`; the print is a faceless placeholder and
its text reads `[Who they are, and what is written on the back: TBD]`. No
flag, no line and no scare is attached. The two portraits over the sofa are
placeholder prints as well (decision 6).

**Sound:** a marker, `Flat103/Ambience`, where the flat's sound will sit.
Nothing plays yet (Phase 2).

**Tests** (`tests/building_test.gd`): the rooms measure as designed and are
closed all round; every piece is the model it should be, stands inside one
room, on the floor, the platform or the piece under it, and is not pushed
into a wall or another piece; what hangs is flat on a wall, the fans touch
the ceiling, the tubes are dark; the player walks from the corridor through
the kitchen, the bedroom and to the street window and back out, and his
capsule is swept along the same route; from where that walk stops at the
nightstand he aims at the photograph, looks at it twice, and the story state
is compared before and after. `ExamineItem` has its own unit tests.

### Padlocked doors (step 3)

A door can be `padlocked` (`props/door/door.gd`): it is locked, cannot be
forced, carries a bolt with a brass padlock on the face it does not swing
toward (its corridor side), and says "Padlocked" as soon as it is looked at,
before it has been tried. The bolt is part of the panel, so it rattles with
the door; it has no collision. It is fitted when the game runs: the editor
viewport shows the bare door.

The generator sets it on every flat door that never opens: **31 doors**
(34 before flats 203, 303 and 305 were built). The eight flat doors without
one:

| Door | Why |
|---|---|
| 103, 203 | open (they stand ajar) |
| 303, 305 | open later in the story ("Doors that open later" below) |
| 307 | is forced open in the story |
| 105, 201, 405 | their window is lit from the street: somebody is in, so the door is locked from inside and only says "Locked". A padlock outside a lit flat would say more than has been decided. **Owner's call:** say if these should be padlocked too (405 cannot be reached anyway) |

Worth knowing: the 1st floor reads as lived-in by its props (shoe racks,
pots, family photographs), and six of its eight doors now carry a padlock
(101, 102, 104, 106, 107, 108). That follows decision 4 to the letter; if
the lived-in floor should have fewer sealed doors, that is a second rule to
decide.

### Flat 203 (step 4): "Water damage, maintenance mystery"

Over 103 and on the same plan (`dress_203()`): wet through, and a repair
left half done. Walls `flat203_wall` (pale green distemper, full damp),
floor `flat203_floor` (beige tiles with water standing on them). Its door
stands ajar like 103's.

- **Kitchen:** the water pipe that comes up the corridor wall is opened: a
  branch ends in an open stub with a blue bucket under it. On the cooking
  platform a toolbox, a pipe wrench, a bottle of bleach and the job sheet;
  a ladder, two cement bags, a broom and a dustpan on the floor.
- **Front room:** what was kept here lifted off the wet floor onto a steel
  rack; a red bucket and two pots under the drips; rubber boots by the
  door; one portrait, hanging crooked.
- **Bedroom:** the bed pulled out from the wall, pots where the water comes
  down, a chair turned to face them.

35 pieces standing, 1 on the walls, 5 on the ceiling (two fans, three dead
tubes). **The thing to look at** is the job sheet on its clipboard
(`story/items/job_sheet_flat_203.tres`, `props/decor/job_sheet.tscn`): the
ink has run, and what it said is `[TBD]`. The same riser pipe runs through
103 below and 303 above, and the damp patch on 103's ceiling sits under
203's wet floor.

### Flats 303 and 305 (step 4)

Both are on 307's floor and open only once the story is done with 307.

**303, "Optional unexplained activity"** (`dress_303()`). Over 203, with the
long partition gone: one room from the door to the street windows, and a
kitchen recess. Lilac walls (`flat303_wall`), beige tiles with water on them
(`flat303_floor`): it is what comes through from 203.

- Every seat in the flat stands in a ring in the middle of the room: seven
  different chairs and stools on a circle of 1.4 m, 45 degrees apart, each
  turned to the middle. The eighth place, the one towards the way in, is
  empty.
- In the middle a stool with a pocket cassette player on it: **the thing to
  look at** (`story/items/cassette_player_flat_303.tres`, text `[TBD]`).
- The three family portraits hang upside down. The cupboard has been turned
  to face the wall.
- Nothing else is out of place: the kitchen as it was left, the day bed
  against the wall, shoes by the door.

19 pieces standing, 3 on the walls, 4 on the ceiling. Nothing moves, nothing
sounds and nothing jumps: the room only shows that something went on. What
it was is not decided anywhere.

**305, "Recent occupancy"** (`dress_305()`). Beside 307, on 307's plan
(front room and bedroom). Cream walls in good repair (`flat305_wall`), a
mosaic floor (`flat305_floor`): the one flat on the floor that was looked
after.

- **Front room:** the cooking platform in use (stove, kettle, pot, cutting
  board, water cans, the gas cylinder); a steel desk with a kerosene
  lantern, a flask and a notebook on it, and its chair on its back on the
  floor; a suitcase and cartons inside the door, the packing not finished;
  the bookshelf emptied into the cartons.
- **Bedroom:** a made bed, a stool with an alarm clock, water put by in
  cans, and both street windows shut off from inside: the cupboard dragged
  in front of one, a sofa stood on its end against the other.

27 pieces standing, nothing on the walls, 4 on the ceiling. **The thing to
look at** is the notebook (`story/items/notebook_flat_305.tres`, text
`[TBD]`). Who stayed here, why the windows are shut off and why the packing
stopped is not decided, and nothing in the room points at 307.

Things that changed around them:

- **The first design failed its own test.** 305's second window was to be
  shut off by the bookshelf. The new rule (rays through each window: at
  least three quarters must end on the piece) measured 0%: that bookshelf
  is an open frame with no back, and the window shows straight through it.
  The render said the same. Hence the upended sofa, and the bookshelf moved
  to the front room.
- **Two stand-in window lights got shadows.** `MayaWindowLights/Flat307` and
  `Flat405` (in `part1.tscn`) used to shine through the walls into 305 and
  303. They now cast shadows, like `Flat201`, which got them when 203 was
  built. Nothing in 307 was moved; from the street the building looks the
  same (compared by render before and after).
- **Street lamps still reach in** through the facade, here as in 103 and
  307 (section 6, "The flat module"). Still the owner's call.

**Tests** added for them: a door that waits for its flag; pictures that are
meant to hang upside down, and none that do by mistake; the ring (on the
circle, turned to the middle, evenly spaced, one empty place, and that
place towards the way in); the shut-off windows; the riser pipe in 103, 203
and 303. Each rule was made to fail on purpose before it was trusted: 16
faults put into the level, 20 failing checks, every one as predicted.

### Doors that open later (step 4)

A door can carry an `unlock_flag` (`props/door/door.gd`). Until that story
flag is set it is locked and cannot be forced: tried, it rattles and says
"Locked". When the flag is set it unlocks and swings a hand's width open
over 1.6 s, and from then on it is pushed open like 103's. A padlock
overrules the flag.

303 and 305 wait for `has_necklace` (`OPENS_AFTER_307` in the generator).
**That flag is a stand-in**: finding the necklace is the last beat of 307
that is built. The beat that should free these doors belongs to Scenes
4–12 and is the owner's to choose; it is one constant.

Two things to confirm:

- Before they open, these two doors look like any locked door, with no
  padlock, because a padlock would have to vanish later. The pasted plan
  says a door that cannot be opened should not look like one that can.
  Here it can, later; say if they should look different until then.
- 305 is next door to 307. Whether the sounds from 307 carry into it is
  open (Phase 2).

### Per-floor lights (step 5)

Every lamp is a fitting on the ceiling. One that works has a light just
under it, and the light dims the fitting's glow with the building's power.
One table in the generator (`FLOOR_LIGHTS`) says, per floor, which fitting
it has, the colour of its light, and what each lamp does while the building
has power:

| Floor | Fitting | Corridor, from the stairs to the dead end | Landing |
|---|---|---|---|
| Basement | tube | (the hall's tube flickers) | steady |
| Ground | tube | steady, steady, steady, steady (the lobby's tube flickers) | steady |
| 1st | dome lamp, warm | steady, steady, steady, steady | steady |
| 2nd | tube | steady, flickering (outside 203), dead, no tube (by the step ladder) | steady |
| 3rd | tube | dead, dead, dead, flickering (outside 307) | steady |
| 4th | tube | dead, dead, dead, dead | dead |

28 lamps, 18 of them working. The basement, the ground floor and the tube
outside 307 are as they were.

- **Dome lamp** (`props/lights/dome_light.tscn`, model
  `assets/models/props/Lamp_Dome.glb`): a brass ring 26 cm across with a
  shallow opal glass dome, after the owner's picture of the 1st floor. Its
  light is warm (a bulb), the tubes' is the greenish white they had.
- **Dead tube** (`tube_light_dead.tscn`, as in the flats): a grey tube with
  blackened ends. **Empty batten** (`tube_light_empty.tscn`): the tube
  taken out. Neither has a light or anything that glows.

**What the player sees of it.** In the story as written the power goes
before the player leaves the ground floor, and nothing in Part I as written
brings it back (GDD, Scenes 3 to 12). So above the ground floor the lamps are never seen
lit: what shows, by torch, is the fitting (domes on the 1st floor, the
bare batten on the 2nd, grey tubes on the 3rd). What the lamps *do* shows
only if a later scene puts the power on; the story's one mention of lights
on the 3rd floor (the optional scare where "the lights flicker") has the
tube outside 307 to use.

**Tests** (`_test_building_lights`, against its own copy of the table):
every lamp is a fitting of its floor's kind, flush under its own ceiling; a
working lamp has its light wired to its own glass, clear under the fitting,
flickering only where the table says; a dead tube or empty batten has no
light near it and nothing that can glow; a fitting goes dark without power
and glows again with it; dome light is warm, tube light is not. Made to
fail on purpose: 20 faults, 22 findings predicted, 22 found, none
unpredicted.

**Seen while rendering, not changed:** the flat numbers on the doors are
unshaded labels, so they stay readable in a blacked-out corridor, as if lit
from inside. Making them take light like a painted number is one property
in the generator; it would mean the player has to shine the torch on a door
to read it, 307's included, so it is the owner's call.

## 7. Decisions

Answered by the owner on 2 Dec 2026: "go with your recommendations and start
with the per floor repaint".

1. **Layout:** option A, street side only: 103, 203, 305 and 303. 307 is
   untouched.
2. **4th floor:** the grill gate stays. 402's theme is dropped for now (105
   is free if it is wanted later).
3. **When optional flats are open:** 103 and 203 on the way up; 305 and 303
   after 307. Built with a stand-in: 303 and 305 unlock when the necklace is
   found, the last beat of 307 that exists. The real beat belongs to Scenes
   4–12 and is one constant to change (section 6, "Doors that open later").
4. **Sealed doors:** padlock and hasp on every door that never opens.
   Built: 31 doors. The three flats with a lit window (105, 201, 405) are
   locked without a padlock, for the reason given in section 6: to confirm
   or overrule.
5. **Basement leak:** fixed (section 1).
6. **Photographs: still open.** The prints are generated placeholders with no
   faces. Whose pictures hang in the building is the owner's to decide.
7. **Per-floor look:** done (section 2), and the per-floor lights (section
   6, step 5).
