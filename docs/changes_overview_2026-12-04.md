# The Last Tenant: design changes overview (up to 4 December 2026)

Context: The Last Tenant is a first-person psychological / supernatural horror
game (Godot 4, PC / Steam). Part I, "The Invitation": a man goes to an old
apartment building late at night looking for his girlfriend Puja, after a
message from her number says she is staying at her friend Maya's place. The
GDD and the Part I script have been updated with the changes below, as tracked
changes.

Labels used:
- **[DRAFT]**: a line or text written for the build that still needs a
  dialogue review.
- **PROPOSED**: a suggestion, not yet approved.
- **[OPEN]**: a question the owner has not decided yet.

## 1. Decisions already made

- **The television replaces the radio** (2 Dec). An old CRT TV in 307 plays the
  scream and the laughter through static and switches itself back on. There is
  no radio.
- **Maya's ghost** (3 Dec): long loose black hair, a plain off-white salwar
  kameez, pale skin. Extra ghostly touches are PROPOSED: a faint cold glow,
  milky eyes, a black open mouth when she screams.
- **Street dogs** (3 Dec): two or three street dogs play and bark in the street
  outside. On 4 Dec the model was replaced with a realistic tan dog with a black
  saddle, a downloaded model; its licence is still being checked.
- **Scenes 4 to 7 are rewritten** as follows (3 Dec).

## 2. The new flow (script Scenes 4 to 7; GDD 05, 07, 08)

### Scene 4: Blood, the stairs and room 103

1. He steps out of 307 with the necklace. The door slams shut behind him, and
   he turns back to it by himself, gasping.
2. The torch stutters. When it steadies, a blood trail that wasn't there before
   leads to the lift. [DRAFT] "Blood..." / "Puja? PUJA!" / "No. No, no, no...
   please be okay."
3. The lift is waiting on the third floor but has no power: "Still no power..."
   / "Generator... where the hell is the generator?" Trying the lift is
   optional.
4. Going down the stairs, on the half-landing between the second and first
   floors, Maya's ghost comes up out of the dark below him, screaming, and
   rushes at his face. He never sees her clearly, and the screen goes black.
5. Silence, then ringing ears. He comes round on the floor of flat 103 (first
   floor), dizzy: blurred, swaying vision that clears as he gets up. Objective:
   **Find clues in room 103**. Lines: "Ugh... fuck..." / "How the hell..." /
   [DRAFT] "How did I get in here?" / "Puja..."
6. A residents' circular lies on a bench by the door, sent round for
   signatures and never collected. [DRAFT text] "During power cuts the
   building's generator, in the basement, supplies the stairs and corridors.
   Please do not use the lift." He says "Of course. Basement." Objective: **Go
   down to the basement**.

### Scene 6: The basement key

7. The generator-room door is locked: "You're kidding me..." / "Where the hell
   is the key?" A yellow sticky note on the door says [DRAFT] "GEN. ROOM KEY IS
   WITH SECURITY. Ask the night guard at the gate." He says [DRAFT] "Security?
   There was nobody at that desk..." Objective: **Find the security guard**.

### Scene 7: The guard, the gate and the chase

8. The security chair by the entrance, empty when he arrived, now holds the
   night guard: slumped, head back, eyes and mouth open, a little blood on his
   face, dead. [DRAFT] "Uncle...?" / "Oh god. Oh god, no..." / "He's dead..." /
   "What the hell is happening in this building?" (PROPOSED look: a man in his
   fifties, khaki shirt, navy trousers, navy beret on the floor.)
9. Outside, the main gate bangs shut and locks, and he spins toward it. **The
   game saves a checkpoint here.** If he tries the gate: "What?" / "I came
   through here. It was open." / "Who the hell locked this?"
10. He takes the guard's key ring: a long brass key, a steel key and a padlock
    key, with a red tag painted "GEN. ROOM".
11. Every lamp in the building comes on red and flickering. A woman's manic
    laughter and bare footsteps come from the far end of the ground-floor
    corridor, his vision swims and he pants. Maya's ghost comes running.
    Objective: **Run! Hide somewhere!**
12. **The chase**: she runs a little slower than his sprint, straight at him
    while she can see him, otherwise along the stairs and corridors.
13. **Hiding**: five steel almirahs (wardrobes) stand outside the generator room
    in the basement. He shuts himself in one and watches through the louvres.
    She comes down and opens two of the five at random.
14. **Survive**: if neither is his, she walks back up through the basement door
    and pulls it shut behind her. [DRAFT] "Is it... gone?" Objective: **Get to
    the generator room**.
15. **Die**: if she reaches him, or opens his almirah, she rushes his face, the
    screen goes black, and he restarts at the checkpoint by the guard's body,
    with the keys back on the guard's belt and the lamps out.

Scenes 1 to 3 (street, entrance, power cut, 307 and the TV) are unchanged.
Scenes 10 to 12 (the generator room, Puja's call, the final chase) are
unchanged except for the open points below.

## 3. Open questions (owner to decide; not canon yet)

1. **Scene 5**, the second-floor sound and the optional glimpse of the smiling
   man, is not built. The ghost now appears on the flight below it. Does it stay
   before her, move, or go?
2. **Scenes 8 and 9** (going back to 307, the door slamming, a screaming entity
   rushing at him, waking in the basement) now repeat Scene 4's slam, rush and
   waking. Do they stay, change, or go?
3. **Is Maya's ghost** the scream on the stairs (Scene 2), the screaming entity
   (Scene 8), and the laughing woman of Scene 7 and of the final chase
   (Scene 12)?
4. **Puja only reveals that Maya is dead in the call (Scene 11)**, but Maya's
   ghost appears before that. For now no line names her before the call. Is
   that enough?
5. **The generator-room key hanging in the keyhole (Scene 9)** is redundant now
   that he takes the guard's keys. Drop it? (The old continuity rule "no
   guard-fetch quest" was overridden by the owner's direction.)
6. **The lit window of 307 and the silhouette** (end of Scene 7) are not built.
   Do they still happen, and when?
7. **Why do the lamps turn red** while the power is cut: emergency lighting, or
   the haunting?
8. **How did the night guard die?**
9. **After her search, the ghost "shuts the outside door behind her".** It was
   built as a door between the basement stairs and the hall. Is that the door
   meant?

These are on top of the long-standing open questions:
- who sent the message;
- Maya's death (cause, date, confirmation);
- the smiling man;
- why the necklace is in 307;
- the building's history;
- Part II;
- the building's location and name.

## 4. What needs writing or review

- Every [DRAFT] line above, plus the circular, the sticky note and the key tag.
- The guard's look (PROPOSED) and how ghostly Maya looks (PROPOSED).
- Voices and sounds are placeholders for now: the protagonist's lines, Puja's
  scream and call, the woman's manic laughter, Maya's scream, bare footsteps
  and panting.
