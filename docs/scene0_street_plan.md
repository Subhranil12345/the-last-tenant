# Scene 0: opening street (plan approved 30 Nov 2026)

Brief: compact, explorable Indian residential street at night where the
protagonist reads Puja's message and walks to Maya's building. 80 × 50 m.
Not abandoned, not obviously haunted. Built in stages; nothing is modelled
until this layout is approved.

## Top-down layout (greybox) — revised 1 Dec 2026 after the owner's playtest

First version (30 Nov) was an L: a side lane off one 80 m road, dead ends at
every end. Owner: "no city would be planned and built in this manner". Now a
piece of a neighbourhood: two parallel roads joined by two lanes, both roads
continuing out of sight in both directions.

Godot axes: +X east, +Z south. Existing building and compound are unchanged
(building x -2..27, yard z 8.4..14.2, compound wall z 14.0..14.2, gate x 3..4).
Playable: x -42..62, z 14.2..64.2.

```
 z   x: -112 ... -42          -24 -18          8 14             62 ... 132
  8   T     ..... | neighbours  | MAYA'S BUILDING (existing)    | neighbours ..... T
 14   J  wall ....|=============|=====[gate]====================|========== .... J
 16   U  road  >>>║ MAIN ROAD  (7 m, pavements 2 m both sides)  ║<<< road   U
 23   N  carries  ║ COLONY GATE      │lane│        │lane│ BARRICADES + TRENCH N
 25   C  on       ║ (shut 11-5)  blk │ W  │ inner  │ E  │  block   (pipeline)  C
      T           ║                  │    │ block  │    │                      T
 58   I  road  >>>║ BACK ROAD (4 m, pavements 1 m)   ★ start              ║<<< I
 64   O  carries  ║ GATE             facades along the whole south side   ║    O
      N  on                                                                     N
```

- The playable stretch ends where real streets end at night: the colony's
  night gates (both roads, west; bars, so the road is seen carrying on) and
  a pipeline trench dug across both roads behind continuous barricades (east).
- Beyond them the roads, pavements, compounds, houses and streetlights carry
  on to T-junctions, drawn only (`Distant`, no collision: unreachable).
- Every block is closed on all sides with facades; lanes 6 m (4 m road +
  1 m pavements), back road 6 m, main road 11 m.

## The prologue beat (owner direction 1 Dec 2026)

"He should be strolling around for a while talking to himself about how he is
sad, when his phone rings and he receives the message."

1. Spawn mid back road, facing west down it. Free to walk anywhere.
2. Stroll self-talk (DRAFT, not in the story script, awaiting approval):
   "Another night walking around because I can't sleep." / "A month. Not one
   word from her." / "Every night I open her chat... type something...
   delete it." / "Should've just said sorry. Why is that so hard?"
3. Phone buzzes ~3 s after the last line (or immediately if the player heads
   up a lane toward the main road first): banner "Puja", caption
   "[Phone buzzes]", "...Puja?" (DRAFT), then he takes the phone out.
4. Reading: the thread fills the screen, player paused. Tab (or E) puts it
   away; Tab takes it out again any time to re-read.
5. Put away: flag `message_read`, objective "Go to Maya's building", the
   script's five lines play as he walks (exact wording).
6. In front of Maya's building (either lane): "Right... this is it. Come on,
   Maya. Please be home." Objective "Find apartment 307". Gate -> Scene 1.

Owner decision 1 Dec 2026: Maya's building is **Shanti Niwas Apartments**.
Puja's message carries a shared-location card with that name; the objective
after reading is "Go to Shanti Niwas Apartments"; a name board hangs on the
compound wall beside the gate.

Flags: `message_received`, `message_read`.

## Stages (each ends with tests + render + PROGRESS.md update)

1. **Greybox shell**: roads, pavements, kerbs, junctions, facade shells,
   boundaries, connection to the existing gate. Scene restructure (below).
   Built 30 Nov, re-laid 1 Dec (above).
2. **Phone message system + prologue beat** (built 1 Dec 2026).
3. **Blender street kit**: road/pavement/kerb/manhole/drain modules (batch 1
   built 1 Dec 2026: 12 pieces, laid as the street's ground; see PROGRESS.md).
4. **Facade + shopfront kit**: residential bays, balconies, rolling shutters
   (built 1 Dec 2026: 24 bays, 435 placed; plus the 3D phone in hand).
5. **Props + lighting** (built 1 Dec 2026, plus night sky + ambience; see PROGRESS.md): streetlights, electric poles + cables, parked
   motorcycles/cars/auto-rickshaw, trees, drains, signage, clutter; lit
   windows; night lighting pass.

## Proposed asset list (Blender, modular, 1 m grid)

| Group | Assets | Collision |
|---|---|---|
| Ground | Road_7x4m, Road_Junction_T, Lane_6x4m, Pavement_2x2m (with kerb), Pavement_Corner, Kerb_Ramp (crossing), Manhole_Cover, Drain_Cover_Slab | exact (`_COL`) + kerb proxies |
| Facades | Facade_Bay_3m (plain), Facade_Bay_Window (grill + chajja sunshade), Facade_Bay_Balcony (railing), Facade_Parapet, Facade_Corner, Compound_Wall_2m, Compound_Gate (closed) | exact / box |
| Shops | Shopfront_Shutter_3m (rolling shutter, closed), Shop_Signboard (generic, no real brands) | box |
| Lighting | Streetlight_Lamp (sodium head on the pole arms and wall brackets), Window_Lit (emissive insert) | none (overhead) |
| Utilities | Electric_Pole_Light (tapered concrete, crossarm, sodium lamp arm), Streetlight_Bracket (wall-mounted, back road/lanes), junction/switch boxes + utility cabinets (Poly Haven), overhead cables (generated: power lines, loose bundles, service drops) | pole `_COL`; cabinets box; cables `visual_only` (overhead, all above 4 m) |
| Vehicles | Car_Covered (Poly Haven, under a dust cover), Motorcycle_Commuter, Scooter_Commuter, Auto_Rickshaw (all generic, unbranded) | simplified convex boxes |
| Vegetation | Tree_Neem (trunk + canopy), Tree_Guard (iron), Potted_Plants | trunk/guard; canopy `visual_only` |
| Clutter | Dustbin, No_Parking_Sign, Street_Name_Board, Water_Tank (roof), AC_Unit, Dish_Antenna, Laundry_Line | box / `visual_only` if overhead |

Textures: CC0 Poly Haven (asphalt, pavers, concrete, plaster, rusty metal,
shutter metal, bark/leaves) at the same ~2 m texel scale as the building kit.
LODs: Godot auto-generates mesh LODs; distant facades also get visibility
ranges. Budgets: facade bay ≤ 500 tris, vehicles ≤ 5k, trees ≤ 3k.

## Technical decisions (approved 30 Nov: kerb ramps, pause while reading, message text below; layout revised 1 Dec)

- **Scene structure:** a new composition root `levels/part1/part1.tscn`
  (environment, player, chapter director) instancing `street` and `building`
  as sub-scenes, so street → gate → lobby is one seamless space. Building
  geometry is untouched; only its temporary street stub (slab, far wall, end
  walls, lamp post) is removed, and the player/environment move up to the root.
- **Kerbs:** exact visible kerb + invisible chamfer ramp (`collision_proxy`,
  same approved pattern as the stairs) so the player rolls on/off pavements;
  no change to the player controller.
- **Phone:** new `player/phone/` system: notification banner, phone screen
  with the message thread, open/close action; movement pauses while reading.

## Tests to add

Spawn position and clearance; every boundary blocks the player (walk tests
in all directions); collision + z-fight audits on the street; kerb on/off
walk; message trigger fires once; message opens/closes and restores control;
story flags (message_received, message_read) and prologue line order; real-input
route start → gate → existing Scenes 1–3 playthrough (no regression).

## Approved message text (canon)

Puja · 11:47 PM

> Hey. I've been staying at Maya's place for a while.
>
> Things haven't been easy and I didn't know who else to reach out to. I know
> we're both still angry, but I thought I could at least talk to you.
>
> I'm okay. Or trying to be.
>
> Please don't come looking for me.

Kerb detail: road surface at y = -0.15, pavements at y = 0 (level with the
existing yard and gate, so the gate threshold needs no step).
