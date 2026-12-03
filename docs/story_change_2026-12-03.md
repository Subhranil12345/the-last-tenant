# Story change, 3 Dec 2026: from leaving 307 to waking in 103

**Status:** directed by the owner and built, in `levels/part1/scene4_sequence.gd`.
Lines marked DRAFT are not in the script and wait for the dialogue review.
Sounds and Maya's figure are placeholders.

## The owner's direction

> "when I get out of 307 after picking the necklace and all that the door
> should slam shut behind me and then the player should automatically turn to
> look at the door gasping with fear and then suddenly the blood trails appear
> which makes him visibly scared for his gf and then while walking down the
> stair suddenly the ghost of Maya should pounce on him at the stairs at the
> junction between the first and second floor after he checks in the third
> floor that he cannot operate the elevator without the power supply which
> makes the player faint and then everything blacks out he wakes up in a
> cutscene nextin room 103 or any of them room where he founds the clue that
> the generator is in the basement"

## As built

| # | Beat | How | Text |
|---|---|---|---|
| 1 | He steps out of 307 with the necklace | trigger `Leaving307` sets `left_307` | none |
| 2 | 307's door slams shut behind him | `Door.slam_shut(false)`: closed, not locked; slam sound, shake | none |
| 3 | He turns to the door by himself, gasping | input locked; `Player.look_toward` over 0.7 s; gasp | none |
| 4 | The blood trail appears | `blood_trail_revealed`: the trail shows mid torch-stutter, as before; frightened breathing | DRAFT "Blood..." / "Puja? PUJA!" / "No. No, no, no... please be okay." |
| 5 | The 3rd-floor lift: no power | trying the gate sets `lift_dead_seen` | "Still no power..." (script) / "Generator... where the hell is the generator?" (script, Scene 4) |
| 6 | Down the stairs: Maya's ghost on the half-landing between the 2nd and 1st floors | trigger `StairsGhost` (lane-A half of that landing) sets `ghost_pounced`; whether or not he has tried the lift (owner, later the same day). He is turned to the flight going down; she rushes up it screaming; at his face the screen goes black | none |
| 7 | Black, then he comes to on the floor of 103's front room and gets up | 0.6 s of silence, then ringing ears; 3.5 s of black; fade in; lying, then getting up (`Player.lie_down` / `get_up`); `woke_in_103` | "Ugh... fuck..." / "How the hell..." (script, Scene 9) / DRAFT "How did I get in here?" (the script has "How did I get down here?") / "Puja..." (script, Scene 9) |
| 8 | A residents' circular on the bench by 103's door: the generator is in the basement | looking at it sets `generator_clue_read` | DRAFT circular text (see below) / "Of course. Basement." (script, Scene 4) |

Objectives:
- after the necklace: "Find a way to restore the power" (unchanged);
- after waking: "Find clues in room 103" (owner, later the same day; he comes
  round dizzy, the view blurred and swaying, and it clears as he gets up);
- after the circular: "Go down to the basement".

DRAFT circular (`story/items/notice_generator_flat_103.tres`):
> A circular from the residents' association, sent round the flats for
> signatures and never collected. Two signatures, then nothing.
> "During power cuts the building's generator, in the basement, supplies the
> stairs and corridors. Please do not use the lift."

## Where this meets the script (owner to decide)

1. **Scene 4** has him follow the trail to the lift and say "Of course.
   Basement." there. The basement line now comes after the circular in 103.
2. **Scene 5, the second-floor sound** (creak, footstep, a man's laugh, an
   optional glimpse of the smiling man near 307): not built. The ghost now
   comes on the next flight down. Keep Scene 5 before it, drop it, or move it?
3. **Scene 6** (the basement door locked; the note "Generator-room key with
   the night security guard."): unchanged. He now reaches the basement from
   103.
4. **Scenes 8 and 9**: 307's door slams behind him and the screaming entity
   rushes at him in 307; he wakes on the basement floor.
   - The new beats share the slam, the rush and the waking. Do Scenes 8 and 9
     stay as written (a second slam and attack later), change, or go?
   - Is Maya's ghost the "screaming entity" of Scene 8 and the scream on the
     stairs in Scene 3? The laughing entity of Scene 12 stays separate unless
     you say otherwise.
5. **Puja tells him Maya is dead only in Scene 11.** Maya's ghost now attacks
   before that.
   - It is staged so that he doesn't see her clearly: she comes out of the
     dark, rushes at him and everything goes black.
   - The DRAFT lines don't name her.
6. **Her look:** decided by the owner (3 Dec 2026, later): long loose black
   hair, a plain off-white salwar kameez, pale skin. Built with MakeHuman
   (`tools/blender/build_maya.py`). How ghostly she reads beyond that (a faint
   cold rim and glow, milky eyes, a black open mouth when she screams) is
   PROPOSED.

The design documents (GDD, Part I script) are not edited yet: they change
once these points are settled.

# Story change, 3 Dec 2026 (later): from the basement door to the guard's keys

**Status:** directed by the owner and built, in `levels/part1/scene6_sequence.gd`.
Lines marked DRAFT are not in the script. Sounds are placeholders
(`tools/audio/gen_scene6_sfx.py`). The guard's look is PROPOSED.

## The owner's direction

> "then the player goes to the basement and finds the door locked there on
> the door leave a note like a sticky note saying that the keys should be with
> the security and then when the player goes back to the security table and
> chair he finds the dead body of the security guard on the chair he gets even
> more worried and collects the key from his guard when suddenly the lights
> turn red in the building and he can hear manic laughter of a woman and
> footsteps approaching from somewhere make the screen blurry and panting
> sound of the player"

## As built

| # | Beat | How | Text |
|---|---|---|---|
| 1 | The generator-room door in the basement is locked | the door's first try; `generator_door_tried` | "You're kidding me..." / "Where the hell is the key?" (script, Scene 6) |
| 2 | A sticky note on that door: the key is with security | a note stuck on the leaf, 1.5 m up; reading it sets `key_note_read`; from then on the guard's body is in the desk chair (`GuardBody` FlagReveal) | DRAFT "Security? There was nobody at that desk..."; DRAFT note text (below) |
| 3 | Back at the desk by the entrance: the guard, dead in his chair | trigger `GuardFound` (2.2 m round the chair) sets `guard_found`: a gasp, he turns to the guard's face, frightened breathing | DRAFT "Uncle...?" / "Oh god. Oh god, no..." / "He's dead..." / "What the hell is happening in this building?" |
| 3b | Outside, the compound gate slams shut (owner, later the same day: "the outside gate should slam shut that is the main gate when the player finds the guard dead") | a second after he looks at the guard: the gate bangs shut and locks (`gate_locked`); he spins toward the bang. He is not told it is locked: tried later, the gate says the script's Scene 7 lines | "What?" / "I came through here. It was open." / "Who the hell locked this?" (script, Scene 7, when he tries it) |
| 4 | He takes the key ring off the guard's belt | `has_generator_key` (the keys are looked at, then kept) | DRAFT key tag (below) |
| 5 | The lights turn red | `lights_red`: every working lamp in the building comes on red and flickers, power or no power; a relay clunk and hum | none |
| 6 | A woman's manic laughter, and Maya's ghost chasing him (owner, later the same day: "the ghost should start chasing the player should come from the corridor of the ground floor") | she comes running from the far end of the ground floor's corridor, laughing, bare feet slapping (`chase_started`); his sight swims and he pants; he is turned toward her, then has control: "Run! Hide somewhere!" She runs a little slower than his sprint (2.9 against 3.3 m/s), straight at him when she can see him on her floor, else along the building's ways (every landing, flight and corridor, the flats' doors, the lobby, the yard, the basement) | none |
| 7 | Five steel almirahs in the basement, outside the generator room (owner: "keep a wardrobe or a few wardrobes down outside the generator room so that the player can hide there") | he steps into one, the doors close, he looks out through the louvres (interact again to step out) | none |
| 8 | She searches: "the ghost will open lets say 2 out 5 of them" | she walks down and opens two of the five, at random. Not his: she walks back out through the basement door and pulls it shut behind her (`chase_survived`) | DRAFT "Is it... gone?" |
| 9 | Caught, or found: "he dies and the game restarts from the guard again which is the checkpoint" | she reaches him (or opens his almirah): she rushes his face, black. He is back where he stood when the gate slammed: the keys on the guard's belt, the lamps out, the almirahs shut, the basement door open; "Take the guard's keys" | none |

Objectives: "Find the generator-room key" (door tried) -> "Find the security
guard" (note) -> "Take the guard's keys" (body found) -> "Run! Hide somewhere!"
(the chase) -> "Get to the generator room" (she has gone). The generator-room door then still does not open:
its prompt says "[the generator room: Scene 10, not built yet]".

DRAFT note (`story/items/sticky_note_generator_key.tres`):
> "GEN. ROOM KEY IS WITH SECURITY. Ask the night guard at the gate."

DRAFT key tag (`story/items/generator_key.tres`): a red plastic tag, "GEN. ROOM".

The guard (PROPOSED look, `tools/blender/build_guard.py`, MakeHuman CC0): a man
in his fifties in a khaki shirt and navy trousers, black shoes, his navy beret
on the floor; slumped in the chair, head fallen back, eyes and mouth open; a
little blood on his face and drops on the floor (restrained, like the trail).

## Where this meets the script and the GDD (owner to decide)

1. **GDD continuity note** (section 11): "the key is hanging from the keyhole
   [in Scene 9] ... Do not add another guard-fetch quest." This beat is
   exactly a guard fetch, by the owner's direction. Scene 9's key in the
   keyhole is now redundant: drop it?
2. **Scene 6** puts the note "in a maintenance area"; it is now on the door.
   Its wording ("the generator-room key is with the night security guard") is
   the script's; the DRAFT note says the same in a note's words.
3. **Scene 7**: "The security chair is still empty. He calls for the guard and
   checks behind the desk, but finds nobody." He now finds the guard dead in
   the chair, and the main gate slams and locks then (the script has him find
   it locked when he walks to it, "a heavy lock" on the inside: the gate is
   locked but shows no lock yet). The rest of Scene 7 (307's lit window, the
   silhouette, going back to 307) is not built: does it still happen, and
   when?
4. **The red light:** the power is cut. Is it the building's battery
   emergency lighting, or the haunting? (The owner's power rule allows
   battery devices.) For now the lamps simply come on red.
5. **The woman's manic laughter** is the script's Scene 12 sound (the
   laughing entity in the generator room). It now comes here too. Is it
   Maya? Is it the entity of Scene 12? The GDD keeps the man's laugh (Scene 5,
   the smiling man) separate.
6. **"Shuts the outside door behind":** read as a door between the basement
   stair landing and the hall, added for this (the landing was open to the
   hall). If another door was meant, say which.
7. **The chase's ghost is Maya** (the stairs ghost's figure). The script's
   Scene 12 chase (the laughing entity in the generator room) is still to come
   after Scene 10: is that her again?
8. **How the guard died** is not shown or said.

The design documents are not edited yet.
