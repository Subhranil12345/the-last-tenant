# Shanti Niwas: environment review and narrative proposals

> Sections 2, 3 and 5 are superseded by `docs/environment_plan_rev2_2026-12-03.md`
> (owner feedback of 3 Dec 2026). Kept unchanged below as the record.

Response to the "Complete Environment Review, Visual Improvement & Narrative
Expansion Brief" (3 Dec 2026). Review and planning only: nothing in this
document has been implemented, and nothing in the story has changed.

Sources:
- the 33 in-game captures in `docs/snapshots/2026-12-03/` (the file numbers
  below are those files);
- the GDD and the Part I story script (`docs/design/`);
- the built scenes and generators (`tools/greybox/gen_building.py`,
  `gen_street.py`);
- the interior expansion plan (`docs/interior_expansion_plan.md`);
- the owner decisions recorded in PROGRESS.md.

**Labels.** Every statement is one of these:

| Label | Meaning |
|---|---|
| CANON | In the GDD or the story script, or decided by the owner |
| BUILT | In the game now (may itself be a placeholder) |
| PROPOSED | A suggestion in this document; needs approval |
| OPEN | Deliberately unresolved; nothing here should answer it |

---

## 0. Audit findings to read first

### 0.1 The radio and the TV (the brief's continuity check)

- **The TV replaced the radio (CANON, owner decision, 2 Dec 2026).** The
  owner's words: "no point in having a radio and a tv". The radio was removed
  from the project: model, scene, tests and docs. The haunted object in 307 is
  now `props/tv/haunted_tv.tscn`. It plays static, a rolling picture, glimpses
  of the room, and switches itself back on.
- **The design documents were never updated (gap).** The GDD (section 4, "The
  radio"; scene 04 "Apartment 307 and the radio"; production list) and the
  story script (Scene 3) still say radio.
  - Recommendation: update both documents to the TV after this review is
    approved. The brief allows this only after approval.
- **The script already has a TV in it (CANON).** Scene 1: "A television can be
  heard faintly somewhere upstairs." With the TV in 307, that line now has a
  source.
  - It is **not built**: nothing is heard from the lobby.
  - PROPOSED: faint TV sound from 307 that carries down the stairwell before
    the power cut.
- **The scream and laughter recording is missing (gap).** The TV has an export
  for it (`broadcast`), but it is empty. The scream and laughter at 307's door
  exist only as a subtitle. This belongs to the audio pass (Phase 2), not to
  this review.

### 0.2 The canon list in the brief, checked

Every item in the brief's Part 6 matches the GDD and script, and the blood
trail item matches the owner's decision of 3 Dec 2026.

One nuance: the GDD and script describe **three** presences. Keep all three
separate, as the brief asks:
- the smiling man (Scene 5, near 307);
- the screaming entity that rushes him in 307 (Scene 8);
- the woman's or girl's laughter in the basement (Scene 12; the GDD calls it
  "the laughing entity").

### 0.3 What the brief describes and what is built

The brief describes 103, 203, 303 and 305 from the screenshots. They already
have built identities, from the expansion plan the owner approved on 2 Dec:

| Flat | Built identity | The "thing to look at" (BUILT, text `[TBD]`) |
|---|---|---|
| 103 | Packed up and left: sofa under two portraits, cartons nobody came back for, pots still on the cooking platform, a day bed, a suitcase | A framed photograph on the bedroom nightstand |
| 203 | Wet through, a repair left half done: the riser pipe opened in the kitchen, a toolbox, a ladder, cement; belongings lifted off the wet floor; pots under drips | The plumber's job sheet on a clipboard, its ink run |
| 303 | One open room, every seat in a ring of eight with one empty place toward the door; family portraits hung upside down; the cupboard turned to the wall; water on the floor | A pocket cassette player on a stool in the middle of the ring |
| 305 | Lived in until lately, the one cared-for flat on 307's floor: a desk with a lantern and flask, its chair on its back; packing half done; both street windows blocked from inside (a cupboard, a sofa on end) | A notebook on the desk |

The brief's directions fit these closely. The proposals in section 2 build on
the rooms as they are. They mainly write the missing `[TBD]` content and add a
few objects; they do not rebuild.

### 0.4 Parts of Part I that the environment must carry (CANON, not built)

- **Scene 4:** "a building map or information board indicating that the
  generator is in the basement". This is the one written clue on the critical
  path in the GDD. The lobby noticeboard the brief proposes can be this
  board. Alternatively, a copy of it on the 3rd-floor landing, where Scene 4
  happens.
- **Scene 6:** a maintenance area in the basement holding a note that says the
  generator-room key is with the night security guard.
- **Scene 7:** the main gate locked from inside (a heavy lock), and the lit
  307 window. The window is built.
- **The GDD's prop list names a register** (with the doors, chair, desk and
  so on). There is no register on the watchman's desk yet.

### 0.5 Dates

- **The only fixed time in canon:** the message arrives at 11:47 PM.
- **The only relative times:**
  - about a month since the argument;
  - "a few days ago" for Maya's death, which is Puja's claim and is
    unverified;
  - "almost every day" for how often Puja wore the necklace.
- **Not canon:** the engraving "P & S 14.02.22" on the art-direction
  reference image is a placeholder.

The timeline in section 4 therefore uses relative times only.

---

## 1. Deliverable 1: visual improvement report

**Priority:** P1 means high impact, low risk, do it first. P2 means clear
gain. P3 means polish.

**Type:** C cosmetic, F functional (navigation, readability, story path),
N narrative.

### A. Street and neighbourhood (01-06)

**Working:**
- The sodium-orange night and the barred windows.
- The overhead wiring and shuttered shops.
- The street ends where real streets end (gates, roadworks).
- The vehicles are local: bike, scooter, toto.
- In 03 the jacaranda reads as a large, real tree behind the compound wall.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| A1 | Lighting is one hue: everything is orange-brown, and shadows go muddy (01, 02) | P2 | C | Add a faint cool fill from the moon (it is already in the sky): a low-energy blue directional light plus a slightly cooler ambient. Keep the sodium key light. Shadows then separate from lit walls |
| A2 | The Shanti Niwas name board is floating 3D text on a dark wall (02, 13). Readable, but it looks like a game label | P1 | C, N | Model a real painted board: steel sheet in a frame, painted lettering as a texture, a bracket lamp over it that dies with the building's power. The building must stay recognisable all through Part I |
| A3 | Shop signs are floating text too, in one style (01, 09) | P2 | C | Texture the boards: painted letters, phone numbers, faded colours, a few Hindi or regional-script boards, one rusted-out board. Exact script depends on the setting (GDD open question: location) |
| A4 | Vehicles are clean against a dirty street (04-06) | P2 | C | Dust and grime decals, a little rust on chrome, mud on the lower panels; a sun-faded seat on the toto. Tyres touch the road at a point; a slight contact flattening would ground them (model change, small) |
| A5 | Asphalt and pavers are one repeating texture | P3 | C | Decals for patches, tar repairs, oil stains and drain grates; a darker strip along the kerb |
| A6 | Trees at night read as a dark mass (03) | P2 | C | Check from normal walking distance with the game's own exposure. If it stays a blob: fewer, slightly larger cards, a thinner crown, a few cards lit by the sodium lamps |
| A7 | Little sign of life: the street could be anywhere | P2 | N | Recommended 4 of the brief's 8 (below) |

**Street details to add.** Recommended:
1. **A municipal dustbin** with spill, at the corner by the compound gate. A
   landmark on the way in.
2. **AC outdoor units** on a few facades, each with a drip stain under it.
   Cheap (one model); reads instantly as Indian urban.
3. **A laundry line** on two balconies. Cloth cards, no physics.
4. **Painted wall advertisements:** tuition classes, a mobile repair shop, a
   "To-Let" sign. Decals only.

Not recommended now:
- **A stray dog.** A model at rest would look dead, and an animated one is
  Phase 3 work. As sound instead: distant barking, already on the backlog, is
  cheaper and creepier.
- **More cartons and more junction boxes.** The street already has both.
- **Drain covers.** The drain slabs and manholes already exist.

### B. Phone and opening message (07-12)

**Working:**
- Notification, then typing, then the thread, then the location, then the map.
  This gives a natural reason to go.
- The thread reads at 1600 x 900 (09). The map, route and distance are clear
  (12).
- The control hints are consistent: [E] tap, [Tab] put away.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| B1 | The time 11:47 PM shows twice, as the top clock and under the thread (09) | P3 | C | The top should be the status-bar clock, running in real time (e.g. 11:52 by the time he reads); the message keeps 11:47 |
| B2 | The banner sits at the top of the HUD as a flat panel (07) | P2 | C | Show the notification on the 3D phone's lock screen as he lifts it, or slide it down from the screen edge with the phone's own style. More first-person |
| B3 | Text size is fine at 900p; small at 720p | P2 | F | Check at 1280 x 720. If needed, bubble font 28 to 30 px and a slightly larger reading pose |
| B4 | Map: the start point and the building could be confused | P3 | C | Label "You" by the dot. Show the building's outline in the map card's thumbnail too |
| B5 | Pacing: about 13 s of typing in total | — | F | No change recommended. If playtests find it slow, `typing_max` is one number |

**Puja's message: no change (CANON).**

### C. Compound gate and exterior (13)

**Working:** the building reads as an ordinary apartment block, not a set
piece.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| C1 | The compound gate is a wooden flat door (temporary) | P1 | C, F | A steel compound gate: two leaves (one ajar, the way in) and a hasp and chain ring ready for Scene 7's lock |
| C2 | The yard is barely lit, and nothing marks the way in from the road | P2 | C, F | A bulb over the gate pillar; a lit stair window. Both go dark at the power cut |
| C3 | Street to compound: the same ambience | P3 | C | Ambience already muffles inside the building; add a yard zone, quieter, with crickets close by |

### D. Lobby and lift (14-15)

**Working:** the empty watchman's chair, pushed back and half turned. The
collapsible-gate lift reads as an old residential installation: car stopped at
3, dial on every floor.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| D1 | The desk is bare | P1 | N | On the desk: the visitors' register (GDD prop) open with a pen; a folded newspaper; a steel tiffin or flask; a torch. On the wall: a key board with hooks |
| D2 | No noticeboard | P1 | N, F | A residents' noticeboard by the lift (section 2.5). It can carry Scene 4's building plan |
| D3 | The lift's machinery reads only through the gate | P2 | C | A small brass "LIFT" plate; a call button with a lit ring; an "Inspection due" sticker; grease on the gate track |
| D4 | Floor dial and number: readable (15) | — | — | No change |

The established lift story is not touched.

### E. Corridors and doors (16-20)

**Working:**
- Each floor has its own identity: 1st warm and kept, 2nd teal and damp
  with repairs, 3rd dark with dead tubes.
- The panelled doors and brass hardware are believable at a normal distance.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| E1 | **Peeling doors look like camouflage (20):** large, high-contrast, identical on every door | **P1** | C | Paint first, with peeling only where hands, rain and feet reach: the lock rail, the bottom rail and the edges. A mask in the shader over the varnished wood; a different paint colour and peel amount per door (green, brown, blue enamel); offset UVs per door so no two match |
| E2 | **No door frames:** every leaf sits in a bare opening | **P1** | C | A wooden frame (chaukhat) and architrave round every flat door. One kit piece, built to the opening, so door and hinge positions do not move |
| E3 | Accessible and locked doors are told apart only by padlock and ajar | P2 | F | Keep that rule; add life to the open flats' doorsteps (a doormat, footwear); give padlocked flats dust, newspapers piled at the door and a sealed electricity meter |
| E4 | Readability leans on colour | P2 | C | Add one non-colour marker per floor: 1st, shoe racks and doormats (lived-in); 2nd, repair kit and the open pipe; 3rd, newspapers piled at doors and cobwebs at the dead tubes |
| E5 | No switches, conduits or meter boards | P1 | C, N | A switchboard by each lamp; surface conduit along the ceiling to the tubes; an electricity meter board per floor by the stairs (sealed meters on the vacated flats: building evidence) |
| E6 | Corridor floor tiles repeat on a visible grid | P3 | C | Break with grime decals at doors and a darker traffic lane |
| E7 | Navigation: clutter keeps a 1 m lane (tested), but some pieces sit near doors | P2 | F | A real walk-through on every floor before and after new props; nothing new in the 1.6 m corridor unless it stands against a wall, away from doors |

### F. 307 and the story floor (21-26, 33)

**Working:**
- 307's emptiness: a bare cot, one chair, the TV on its table.
- The blood trail reads in torchlight without being gory (25, 26).
- The hand mark on the car gate is legible.

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| F1 | The TV's screen is a little bright and flat at a distance (22) | P2 | C | Lower emission; more curvature and reflection on the glass; the room's own glow reaching the table (already lit by the screen) |
| F2 | 307 doesn't say anyone lived there | P2 | N | **Two** traces only: a calendar on the wall with nothing written on it, and a curtain on the street window. That window is the one lit in Scene 7, so the curtain also carries "a warm light glows behind its curtains". Nothing personal: the emptiness stays |
| F3 | The necklace on the floor is small and dark (24) | P2 | F | A faint glint on the pendant in torchlight (the material's highlight, no glow effect), so an attentive player sees it from the bedroom door |
| F4 | Engraving placeholder (33) | P1, owner | N | Waiting on the text. Placement: the back of the heart, two lines, engraved into the model, readable when the pendant is turned in the inspector |
| F5 | Inspector: the chain is thin at 1.8x | P3 | C | Allow zoom (wheel) in the inspector for small items |

**Nothing more in 307.** The TV and the necklace remain the story objects.

### G. Stairs and landings (31)

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| G1 | No handrail | P1 | C | A steel pipe rail on the outer wall, painted, worn bright where hands go. On the wall, so the stair width and collision do not change |
| G2 | The landings are blank | P2 | C, N | The floor number painted on the landing wall (exists by the lift), a switchboard, a meter board, a fire bucket on a hook (empty), an old notice |
| G3 | The stairwell has no sound identity | P2 | N | Footsteps that echo slightly; sounds from other floors carry (Scene 5 uses this) |

### H. Basement (32)

| # | Finding | Pri | Type | Suggested change |
|---|---|---|---|---|
| H1 | No landmarks: one hall, uniform walls (32) | P1 | C, F | Wall-mounted water pumps and a pipe header; the main electrical panel with meters; a storage cage of junk; the society's old cycle stand. Each landmark is one way to the generator room |
| H2 | The generator-room sign is floating text, half hidden by a pillar | P1 | F | A stencilled sign on the door itself, plus a painted arrow on the wall at the bottom of the stairs ("GENERATOR"). No more signage than that |
| H3 | Scene 6 has nowhere to put the key note | P1 | F | A maintenance corner: a workbench, a log book, the note pinned above it |
| H4 | Lighting: one tube in the hall | P2 | C | Keep it dim; a second tube that flickers near the stairs. The torch is the main light, as the GDD says |
| H5 | Sound | P2 | C | A distant pump hum, drips, a ticking meter. Silence near the generator door |

---

## 2. Deliverable 2: apartment narrative proposals (all PROPOSED)

A rule kept throughout: **nothing in an optional flat confirms Maya's death
before Puja's call (Scene 11)**, and nothing identifies an entity, the
sender, or why the necklace is in 307. Names are working names: the setting
(city, region) is still a GDD open question, and surnames would fix it.

### 2.1 Flat 103: "The Mehtas" (the building was a community)

- **Occupants:**
  - (A, recommended) Mr and Mrs Mehta, a retired couple who lived here for
    decades. He died last year. She has gone to live with their son in
    another city, and the family cleared the flat.
  - (B) A widower living alone, the building's longest tenant, who went into
    a relative's care.
- **State (BUILT):** packed up and left. Cartons nobody came back for, pots
  still on the cooking platform, a suitcase, a day bed.
- **Add:**
  - A calendar on the kitchen wall, left on its month. The month is unspecified:
    the dates are deliberately not filled in.
  - A note taped inside the cupboard door: "Movers coming. Cartons 1-6 to
    Pune. Keys with watchman." Pune is a placeholder city.
  - Marks on the wall where pictures hung; two are still there.
- **Thing to look at:** the standing photograph. Front: a group on the
  building's terrace (faceless placeholder print). The back, handwritten:
  "Shanti Niwas, all of us on the terrace. 1st floor families." Proposed
  wording, no date.
- **What it suggests:** the building was once full and sociable.
  - The terrace was open then. The stairs above the 3rd floor are behind the
    locked grill gate, so it is shut now. The terrace itself is not built.
  - "Keys with watchman" quietly sets up the key thread that Scene 6 pays off.
- **Self-talk (DRAFT):** "Packed up their whole life... and left the pots."
  On the photo: "Everyone used to know each other here."
- **Sound:** the room's quiet. The fan creaks once if the player stands under
  it. No scare.
- **What the player understands:** ordinary people lived ordinary lives here,
  and they left for ordinary reasons. That gives the contrast for everything
  above.
- **Unexplained:** why nobody came for the cartons. This is a small,
  realistic loose end.

### 2.2 Flat 203: "The leak that has no source" (the building's maintenance history)

- **Occupants:**
  - (A, recommended) A young working couple renting the flat. Water came
    through their ceiling and they complained to the society again and again.
    The plumber came and opened the riser pipe, then did not come back. They
    moved out to stay with family until it was fixed.
  - (B) The tenant tried to repair it himself (the toolbox is his) after the
    society ignored him.
- **State (BUILT):** wet through, the riser pipe opened in the kitchen,
  belongings lifted off the floor, pots under the drips.
- **Thing to look at:** the plumber's job sheet. Its ink has run, but these
  lines can be read:
  - "Riser leak 203. Opened at the kitchen. Pipe DRY at the joint."
  - "Checked 303 above: wet floor, no leak in 303."
  - "4th floor: locked, no key with watchman."
  - "Water only at night (tenant says)."
  - "Come back with the society's key."

  The last line breaks off, never signed off.
- **Add:**
  - A plastic folder on the rack: carbon copies of complaint letters to the
    society secretary, numbered 1 to 4, each shorter than the one before.
  - A "Water supply will be off" notice on the lobby noticeboard: building
    evidence that the society knew.
- **What it suggests:**
  - The water comes from above 303, i.e. from the sealed 4th floor or the
    terrace.
  - The pipe is dry where it should leak.
  - Nobody has a key to the 4th floor. This is plausible plumbing, and still
    wrong.
- **Self-talk (DRAFT):** "Someone gave up halfway." On the sheet: "Dry pipe...
  then where's all this water coming from?"
- **Sound:** irregular drips, and a knock in the pipes (water hammer) now and
  then. Once only: when the player turns his back on the bedroom, the drips
  stop for a few seconds, then go on.
- **What the player understands:** the building has been falling apart and
  nobody fixed it, and the 4th floor is a question.
- **Unexplained:** where the water comes from.

### 2.3 Flat 303: "Someone was listening" (another resident noticed)

**Why the ring of chairs: four explanations.**

| Option | Reading | Fit |
|---|---|---|
| A | He arranged it: a listening session. He played his recordings to the neighbours; they sat in the ring round the stool; the empty place is where the last one left from, toward the door | Grounded, and creepy without lore. **Recommended** |
| B | A religious gathering in the flat (a prayer meeting) | Plausible, but brings ritual and religion into the mystery: a sensitive and overt direction |
| C | A planchette / séance among young people | Plausible in Indian cities, but pushes supernatural lore early |
| D | Nobody arranged it: his notes say he came home and found the chairs like this | The strongest uncertainty; works on top of A |

- **Recommendation: A, with a hint of D.** His notebook says he set up the
  chairs so the neighbours could hear the tape. Its last entry says he came
  back, the neighbours had gone, and one chair (the eighth) was turned toward
  the door. Now it isn't there at all.
- **Occupant:** an elderly man, a retired electronics repairman, who lived
  alone. The working name is "Mr Kutty". He recorded sounds at night on a
  pocket cassette recorder.
- **State (BUILT):**
  - the ring with the empty place;
  - the cassette player in the middle;
  - portraits upside down and the cupboard turned to the wall;
  - water on the floor.
- **The portraits and the cupboard: two readings, keep both open.**
  - A household custom of covering mirrors and pictures after a death in the
    family: grief.
  - He did not want to be "watched": fear.
- **Thing to look at:** the cassette player.
  - Turned over, a strip of tape on it reads "Corridor, 3rd. Nights."
  - **Interaction (PROPOSED):** play the tape. About 30 seconds of a
    corridor at night: a door somewhere, a tube light buzzing, footsteps that
    come close and stop outside, then three slow knocks, then the tape ends.
  - No voice and no laughter, and nothing that can be identified.
- **Add:** his notebook, on the windowsill by the shared wall, with entries by
  time and no date:
  - "1:10 footsteps upstairs. Nobody lives on the 4th."
  - "2:30 water running somewhere. Not in this flat."
  - "Played the tape to the neighbours. They heard it too."
  - Last entry: "Came back at night. They had gone. The eighth chair was
    facing the door."
- **Self-talk (DRAFT):** "He was recording the corridor... why?" On the
  tape: "...that's right outside the door."
- **Sound:** the tape, and otherwise silence. Water drips from 203's leak
  continue here, which ties the floors together.
- **What the player understands:** someone else in this building heard things
  at night and tried to prove it.
- **Unexplained:**
  - whose footsteps;
  - where he went;
  - who moved the chair.

### 2.4 Flat 305: "Left in a hurry" (a departure that may not have been chosen)

- **Occupant:**
  - (A, recommended) A young woman living alone, working late shifts
    (a nurse or call-centre worker). She was packing to move out and stopped
    partway.
  - (B) A student sharing with a friend: two people's belongings, and only
    one person's things packed.
- **State (BUILT):**
  - a lived-in, cared-for flat;
  - the desk with a kerosene lantern and flask, the chair on its back;
  - packing half done;
  - both street windows blocked from inside.
- **Thing to look at:** the notebook. A to-do list:
  - "Tell landlord. Give notice."
  - "Pay electricity dues."
  - "Keys to watchman."
  - "Book a tempo for Sunday."
  - "Call Maa."

  The list stops partway through a word. On the next page, in the same hand:
  "Lights went again. The light across is on again." No more.
- **Add, one personal item left behind:** her spectacles on the desk,
  folded, beside the lantern. Nobody leaves without their glasses, but she
  could have a spare. Plausible, and wrong.
- **Windows:** blocked from inside. Two readings, keep both open:
  - against the light from outside (the street lamp, or "the light across");
  - against being seen.
- **What it suggests:**
  - She was afraid at night.
  - The power cut out often (the lantern; "lights went again").
  - She meant to leave properly (keys to the watchman), and did not finish.
- **"The light across":** it is ambiguous on purpose.
  - It could be a lit window across the street.
  - 305 is beside 307, so it could suggest 307's window, which is lit in
    Scene 7.
  - **Owner's call:** keep the line, or drop it if it points at 307 too
    hard. Earlier work kept 305 from pointing at 307.
- **Self-talk (DRAFT):** "She was leaving... and just stopped?" On the
  glasses: "Who leaves without their glasses?"
- **Sound:** the fridge she left running hums, then stops when the power cut
  takes it. This is the only flat on the floor with an appliance.
- **What the player understands:** someone left very recently, maybe not by
  choice.
- **Unexplained:** whether she left, and where she is.

### 2.5 Common areas (PROPOSED)

**Lobby noticeboard** (by the lift):
- "Shanti Niwas Residents' Welfare Association" heading.
- "Water supply will be off for riser repair" (ties to 203).
- "Generator diesel contribution due" (power cuts are common; ties to the
  generator).
- "Terrace and 4th floor closed by order of the Society" (ties to the 4th
  floor and 203).
- A tuition advert, a lost-cat poster, a "To-Let" slip.
- **A building plan** pinned in the corner, with BASEMENT / GENERATOR marked:
  Scene 4's clue (CANON need).
- **Not there:** any notice about Maya. No condolence notice, because it
  would spoil Puja's call.

**Watchman's desk:**
- **The visitors' register, open on tonight's page.** Most entries are
  ordinary.
- **The key board:** hooks labelled by flat. Most are empty, with the
  reasons above ("keys with watchman"). The hook labelled GEN. ROOM is empty
  (canon: the key is "with the night guard"). The hook labelled TERRACE is
  empty too.
- **OPEN / owner's call:** a last register line, "307, 11:40 PM", with the
  signature smeared, seven minutes before the message. This is strong and
  creepy, but it implies someone went to 307 just before the message. It is
  proposed only as an option; it is not recommended without approval.

**Corridors:**
- Nameplates on doors: brass for the long-time tenants (103 MEHTA), a paper
  label for the renters.
- Newspapers piled outside the padlocked flats, each bundle older the
  higher the floor.
- Footwear outside 1st-floor doors.
- One detail changes between the way up and the way down: a pair of
  slippers outside a 3rd-floor door that wasn't there before. This is a
  harmless, deniable unease, and it needs approval.

**Stairs:**
- Handprints on the wall at the turn of each flight.
- A notice "Lift under repair" with the date torn off.
- On the 2nd-to-3rd landing (where the scream happens): nothing. It stays
  clean so the scream has the space.

**Basement:**
- The pump and the electrical panel.
- The maintenance corner with the log book:
  - power cut entries, more frequent near the end;
  - "Generator: night guard has key."
  - The last entry is unfinished.
- The Scene 6 note (CANON) pinned above it.

---

## 3. Deliverable 3: clue map (PROPOSED unless marked)

**Essential** means on the critical path (CANON). Everything else is
optional, and no optional clue is needed to finish Part I.

| ID | Where | The player finds | Suggests | Essential | Related | Connection |
|---|---|---|---|---|---|---|
| S4 | Lobby noticeboard (or 3rd-floor landing) | Building plan, generator marked | Go to the basement | **Yes (CANON, Scene 4)** | B2 | Confirmed |
| S6 | Basement maintenance corner | Note: generator key is with the night guard | Go back to the desk | **Yes (CANON, Scene 6)** | L2, B3 | Confirmed |
| L1 | Watchman's desk | Register open on tonight's page | People came and went here every day | No | (L1b option) | — |
| L1b | Register, last line | "307, 11:40 PM", smeared | Someone went to 307 before the message | No | 307, phone 11:47 | **Speculative, owner's call** |
| L2 | Key board | Empty hooks: 103, 305, GEN. ROOM, TERRACE | Keys were left with the watchman; he isn't here | No | F103-2, F305-1, S6 | Proposed |
| L3 | Noticeboard | Water off for riser repair | The society knew about the leak | No | F203-1 | Proposed |
| L4 | Noticeboard | Terrace and 4th floor closed | Part of the building is shut | No | F203-1, F303-2 | Proposed |
| L5 | Noticeboard | Diesel contribution due | Power fails often | No | F305-1, B3 | Proposed |
| F103-1 | 103 photo | Residents together on the terrace | The building was a community; the terrace was open then | No | L4 | Proposed |
| F103-2 | 103 cupboard note | "Movers... keys with watchman" | Ordinary departure; keys go to the desk | No | L2 | Proposed |
| F203-1 | 203 job sheet | Pipe dry; 303 not the source; 4th locked; water only at night | The water comes from above, from somewhere sealed | No | L3, L4, F303-2 | Proposed |
| F203-2 | 203 folder | Four complaints, shorter each time | Nobody listened | No | L3 | Proposed |
| F303-1 | 303 tape | Footsteps stop outside, three knocks | Something walks the corridor at night | No | F303-2 | Proposed |
| F303-2 | 303 notebook | Footsteps on the 4th; water running; the eighth chair | Another resident noticed, and tried to prove it | No | F203-1, L4 | Proposed |
| F303-3 | 303 portraits and cupboard | Turned away | Grief or fear (both open) | No | — | Open |
| F305-1 | 305 notebook | A departure list stopped partway; "lights went again" | She meant to leave properly, and didn't | No | L2, L5 | Proposed |
| F305-2 | 305 desk | Her glasses | Not a voluntary departure? | No | — | Proposed |
| F305-3 | 305 windows | Blocked from inside | Afraid of a light, or of being seen | No | F305-1 ("the light across"), Scene 7 | **Speculative** |
| B3 | Basement log | Power cuts more frequent; last entry unfinished | The building's electrics are failing; the guard has the key | No | S6, L5 | Proposed |
| M1 | 3rd-floor corridor | Slippers that weren't there before | The space changed while he was away | No | — | Proposed, owner's call |

**Misleading but plausible:**
- **F203-1** points at the 4th floor. Nothing in Part I goes there, and it
  could be the terrace tank.
- **L1b** suggests a visitor. It could be the night guard's own round.
- **F305-3** suggests 307's light. It could be a window across the street.

Each has an ordinary reading.

---

## 4. Deliverable 4: timeline

**Established (CANON):**

| When | Event |
|---|---|
| About a month before | The protagonist and Puja argue and stop speaking |
| "A few days" before (Puja's claim, unverified) | Maya Sen dies |
| The night of Part I, 11:47 PM | A message from Puja's number: she is at Maya's place; don't come looking |
| That night | The Part I events, scenes 0 to 12, in order |

**Proposed (no dates; order only):**

| Order | Event | Source |
|---|---|---|
| Years before | The building is full; residents on the terrace together | F103-1 |
| Some time before | Terrace and 4th floor closed by the society | L4 |
| Recent months | Night-time leak in 203; repeated complaints; the plumber opens the pipe and doesn't return | F203-1, F203-2 |
| Recent months | Power cuts grow more frequent | L5, B3, F305-1 |
| Recent weeks | The 303 tenant records the corridor at night, plays the tape to neighbours, finds the chairs changed; leaves or is gone | F303-1, F303-2 |
| Unknown | The Mehtas' flat is cleared | F103-2 |
| Very recent (days?) | The 305 tenant blocks her windows, starts packing, stops | F305-1, F305-2 |
| That night | The watchman is not at his desk | Scene 1 (CANON) |

**Unknown dates:**
- when the lift stopped at 3;
- when 307 was last lived in;
- when the necklace got there.

**Unresolved (OPEN), not answered by anything here:**
- who sent the message;
- whether Maya is dead, and how;
- why the necklace is in 307;
- the smiling man;
- the screaming entity;
- the basement laughter;
- what the lift hides;
- whose blood it is;
- where the watchman went;
- where the 303 and 305 tenants went;
- what is on the 4th floor.

---

## 5. Deliverable 5: asset and production plan

**Reuse (exists):**
- the household kit: pots, kettle, stools, shelves, suitcase, lantern,
  thermos, notebook, clipboard, cassette player, frames;
- the clutter kit: cartons, crates, cement, ladder, broom, LPG, chairs, the
  wooden table;
- the interior kit: TV, cot, fans, clock;
- the props kit: door, fittings, padlock bolt, buckets, stove, lamps;
- the blood decals;
- the framed and standing photo scenes;
- `ExamineItem`, the scene that lets an item be picked up, turned over and
  put back without being taken (the photo, job sheet, notebook and cassette
  player use it);
- the phone.

**New, by area** (Blender via the existing kit scripts unless stated):

| Area | Asset | How | Priority |
|---|---|---|---|
| Doors | Door frame / architrave (kit piece); peeling-paint mask shader with per-door colour | props kit; shader | P1 |
| Corridors, stairs | Switchboard (Indian modular plate), surface conduit, meter board, pipe handrail, fire bucket | new "fittings" kit | P1 |
| Lobby | Register (open, with a page texture), key board with hooks and tags, noticeboard (cork, pinned papers), newspaper, tiffin | props kit + generated paper textures | P1 |
| Basement | Water pump and pipe header, electrical main panel, workbench, storage cage, log book | props kit; Poly Haven where CC0 fits (tool cart, toolbox, metal stool exist) | P1 |
| Compound | Steel gate (two leaves, hasp, chain and lock for Scene 7) | props kit | P1 |
| Street | Painted name board, municipal bin, AC outdoor unit, laundry line, wall-ad decals | props kit + decals | P2 |
| Flats | Calendar, cupboard note, complaint folder, spectacles, 303's notebook, 307 curtain, a small fridge for 305 (Poly Haven if a CC0 one fits) | props kit + paper textures | P2 (after approval) |
| Documents | All written clues | `tools/textures/`, a generator for paper: printed and handwritten text with an OFL font, stains, run ink | P2 |
| Sound | Drips and pipe knock, 303 tape, 307 TV heard from the lobby, basement pump hum, fridge | Phase 2 audio; placeholders generated like the existing ones | P2 |

**Phases after approval:**
1. **Visual quick wins:** door frames and peeling rework, fittings, lobby
   desk, handrails, basement landmarks, compound gate. Cosmetic, with no story
   change.
2. **Critical-path environment:** Scene 4 board, Scene 6 maintenance corner
   and note, Scene 7 gate lock.
3. **Approved flat stories:** texts for the four things to look at, the added
   objects, sounds.
4. **Street life.**

Every phase runs the full suite and a real walk-through.

---

## 6. Questions for the owner

1. **TV over the radio:** confirm, and approve updating the GDD and script.
2. **Scene 4 board:** in the lobby (on the noticeboard), on the 3rd-floor
   landing, or both?
3. **Flat stories:** for each of 103, 203, 303 and 305, choose A or B (or
   amend).
4. **303:** approve the playable tape (footsteps and knocks, no voice)?
5. **305's "the light across":** keep it, or drop it as too close to 307?
6. **The register's 11:40 PM line (L1b):** yes or no?
7. **Changed slippers (M1):** yes or no?
8. **Names and setting:** may we fix a city and region? Surnames, scripts on
   the signs and the movers' city depend on it (GDD open question).
9. **The necklace engraving text.**
10. **Order of work:** phase 1 (visual quick wins) first, as proposed?
