# Story bible v1.0: review and contradictions

Steps 1 and 2 of the bible's production approach. Review only: nothing is
implemented, and the build still plays the Puja story.

Labels used in this folder:
- **BIBLE**: in the story bible v1.0 (00_story_bible_v1.md). It is the owner's
  direction, but the bible calls itself proposed, so it becomes approved only
  when the owner signs off this pack.
- **APPROVED**: decided by the owner earlier and still compatible with the bible.
- **PROPOSED**: my suggestion, for the owner to accept or change.
- **UNRESOLVED**: undecided, or a deliberate mystery kept for later parts.

## 1. What the build already gives the bible

Checked in the current build (5 Dec 2026). Much of the bible's world exists:

- **Building:** Shanti Niwas, ground floor plus four floors and a basement. 307
  is on the third floor. The fourth floor is behind a locked grille gate. The
  lift is dead. The compound gate is steel.
- **Floor colours:** they already match the bible's floor identities:
  - `corridor_wall_1`: warm yellow over a brown dado (bible: faded mustard and
    dirty cream);
  - `corridor_wall_2`: cream over a teal dado (bible: teal lower wall);
  - `corridor_wall_3`: dark grey-olive (bible: darker walls);
  - `corridor_wall_4`: faded blue, heavy damp (bible: faded blue).
- **Optional flats:** the bible's finds are already placed, with placeholder
  text:
  - 103 has a framed photograph;
  - 203 has a job sheet, a half-done pipe repair and standing water;
  - 303 has seven seats in a ring with one gap toward the door, turned to a
    stool with a cassette player on it;
  - 305 has a notebook, blocked windows and half-packed boxes.
- **307:** sparse, with the iron cot and the CRT television. The TV already
  shows the room from where nobody stands, through a hidden feed camera
  (`props/tv/haunted_tv.gd`). That is the bible's Scene 3 and Scene 12 image.
- **Basement:** the hall, five almirahs to hide in, the garbage drum (5 Dec),
  battery emergency lamps and the generator-room door. The room behind the door
  is not built.
- **Lighting:** dead, flickering, dying and hanging tubes (5 Dec). They suit
  "broken tube-light fittings" and "isolated pools of emergency lighting".
- **Exterior:** rain, drizzle, lightning and thunder, an overcast sky, wet
  puddles, overhead cables, barred windows and shopfronts.
- **Systems:** the phone torch; locked and padlocked doors; HidingSpot with its
  search and checkpoint; ExamineItem; StoryTrigger, GameState and Voice; the
  ElevenLabs pipeline.
- **Visual baseline:** the bible's "existing 33 screenshots" are probably
  `docs/snapshots/2026-12-03/`, the only set of exactly 33. (UNRESOLVED:
  owner to confirm.)

## 2. Contradictions inside the bible

Each entry gives the problem, why it matters, and a resolution, labelled.

**B1. Who is the woman in 307, and who is the figure in the footage?**
- Scene 3 shows "a woman" behind him on the TV. Scene 4's footage shows "a
  figure" by the bedroom door.
- The bible gives both kinds of appearance to both beings. The Occupant makes
  "a human silhouette" and "familiar locations appearing occupied in
  recordings". Maya also appears on camera (Scene 6).
- The player needs a way to tell them apart, or the two presences blur into
  one, which is the old canon's problem in a new form.
- PROPOSED: one visual rule, whatever the medium:
  - **Pale is Maya:** off-white, black hair, a body with weight.
  - **Dark is the Occupant:** a faceless human shape, no colour, never
    clearly lit.
  - So the woman on the TV in Scene 3 is Maya, and the figure by the bedroom
    door in Scene 4 is the Occupant.
  - The player cannot be sure until Scene 10. A careful player can learn the
    rule earlier.

**B2. "May have died trying to escape" is never shown.**
- The premise (section 1) promises that the investigator discovers this.
- No scene delivers it:
  - Scene 7 says only that she never moved out;
  - Scene 10's recording says nothing about leaving.
- PROPOSED: two light touches, neither of which confirms her death (section 10
  keeps "how did Maya die" open):
  - The guard's night log in the desk drawer (Scene 7). Its last lines, on the
    same date:
    - "Heavy rain. Power failure 11:52.";
    - "Gen. not starting.";
    - "307 madam going out."
    - Nothing after them.
  - Maya's final recording ends with one added line, cut off mid-word:
    "I'm leaving tonight. Before it…"
  - Together they say: a storm, a power cut, she tried to leave, nothing more.
    It is the night the player is living through again.

**B3. The register appears twice, and the name only the second time.**
- In Scene 1 he reads the visitors' register and sees "307". In Scene 7 he
  "returns to the register" and finds "Maya Sen — 307".
- Why didn't he see the name the first time?
- PROPOSED: use two books.
  - Scene 1: the visitors' register on top of the desk.
    - Visitors write the flat they visit.
    - The entries thin out over the years.
    - The last line that is a resident's own is 307's, with the name smudged
      by water.
  - Scene 7: the residents' register in the desk drawer.
    - The drawer is locked in Scene 1. When he comes back it is standing
      open. The history lists "doors found open after being locked", so this
      is the Occupant's own habit.
    - The drawer also holds the guard's log (B2) and the building's spare
      keys (B5).
    - No fetch quest, no guard.

**B4. "Empty for years", yet there is mains power and lit windows.**
- On arrival the stairwell lamps work (Scene 2 needs a power failure, so there
  was power). But the building has been empty for years.
- Today's build also lights three flats as occupied (105, 201, 405).
  "Abandoned for years" rules that out.
- PROPOSED:
  - The common areas are still on one landlord meter. The building is tied up
    in a dispute, not demolished. The flats' own meters were cut years ago.
  - So corridor tubes can burn, half of them dead or flickering, but no flat
    can have a lit window.
  - The three lit flats go dark and get padlocks like the other locked flats.
  - Neighbouring buildings keep their warm windows, which are the exterior's
    colour accent.
  - (UNRESOLVED: the owner may prefer the building fully dark on arrival. Then
    the "power failure" in Scene 2 has to become something else.)

**B5. Scene 0 says the building looks "completely dark", but the photo shows
307 lit.**
- The current build lights 307's curtains from the gate slam onward.
- PROPOSED:
  - To his eyes 307's window is dark.
  - It is lit in the submission photo, and lit in his own footage of the facade
    if he records it in Scene 0.
  - This is the first Type A moment, and it can be explained away: a
    reflection, a streetlight in the glass.
  - The curtain glow is shown only to the camcorder (see the camera spec's
    layers).
  - Scene 4 stays "the first undeniable inconsistency".

**B6. The TV is on after the power failure.**
- Scene 3 comes after the power failure, and the TV shows static. The bible
  wants him to think "interference or a reflection", but a TV with no power is
  not interference.
- PROPOSED: an old home inverter (battery backup) under the TV table, its
  green light on.
  - Inverters are common in Indian flats. They give the sceptic his
    explanation: "This is the flat from the photo." He makes no remark about
    the power.
  - A player who thinks about it knows a battery left for years would be dead.
    That is the Occupant's rule ("a television switching on"), hidden behind
    an ordinary object.

**B7. Rule 4 (recording creates an anchor) against "the player chooses when to
record".**
- If recording helps the Occupant, should recording more cost the player
  something?
- PROPOSED:
  - In Part I, recording has no penalty.
  - Rule 4 is made literal instead. The fake footage of him in Scene 11 is
    built from the camera paths he actually recorded, so his own clips become
    the Occupant's material.
  - The more he filmed, the more of his own route the fakes reuse.
  - The player can notice this, and no rule punishes them for it.

**B8. Scene 11's "location he has not visited yet".**
- He has been to 307. Where has he not been?
- UNRESOLVED. Two candidates:
  1. **(recommended)** Him sitting on 307's iron cot, head down.
     - He has been in the room but never sat there.
     - Scene 12 then shows the same image live.
     - It keeps the fourth floor untouched.
  2. Him standing at a door behind the fourth-floor gate.
     - A bigger Part II hook, but it spends the fourth-floor mystery's first
       image.

**B9. Scene 12 mixes the TV and the camcorder.**
- "The television turns on. It displays a live view... The camera recording
  shows the protagonist sitting on the iron cot."
- PROPOSED reading:
  - The TV's feed camera (built) shows the room live, and in that picture a
    second him sits on the cot.
  - His camcorder, pointed at the cot, shows the same.
  - With his eyes, the cot is empty.
  - The copy raises its head into the camera. Static. The door shuts.
  - The final shot is from his camcorder, left recording where it fell.

**B10. Maya's motive against her actions.**
- She is "trying to prevent somebody else" from suffering what she did, and
  she "blocks his route".
- But in today's build (the owner's 5 Dec beat) a woman walks up the stairs
  ahead of him and draws him in. Leading him up is the opposite of warning him
  off.
- PROPOSED: re-cast the 5 Dec silhouette as the Occupant.
  - It is already drawn as a dark, faceless shape with a woman's outline. That
    is "a human silhouette", the Occupant imitating the last tenant.
  - The lure that brings him down the corridor (bare footsteps, a padlocked
    door pulled shut) is pure Rule 1 and Rule 2.
  - Maya then always stands in his way: her raised hand in Scene 6, and the
    corridor before 307 in Scene 12.
  - **Owner decision.** On 5 Dec the owner asked for Maya on the stairs. To
    keep it Maya, the landing tube's burst could catch pale cloth for a moment
    (one change in `stairs_sighting.gd`).

**B11. 305 shows "signs of recent occupation" in a building empty for years.**
- PROPOSED: two kinds of sign.
  - 305's resident left before Maya vanished: dust on everything, the boxes
    half-packed. That is the interrupted departure.
  - A few signs are too recent: a chair pulled out, the bed pressed as if sat
    on, the dust on the desk wiped in one place. Nobody alive did that. It is
    the Occupant keeping the flat "occupied" (Rule 1).
  - It is subtle, and no line points at it.

**B12. "I've had a few people send this place in" against one anonymous
submission.**
- Minor. PROPOSED: keep the line, which sounds natural.
  - Several viewers mentioned the place. One anonymous message had the photo
    and the knocks.
  - The phone shows that one message.

**B13. What Maya's recordings are, and why the generator matters to them.**
- Scene 8's recording is "incomplete". In Scene 10, after the power returns,
  "he hears something coming from the recording equipment".
- PROPOSED:
  - Maya filmed on a camcorder like his, with SD cards. She labelled the cards
    by flat number and kept them, with her notes, in a box in one of the
    basement almirahs (no layout change).
  - In Scene 8 he plays card "307" in his own camera. It is corrupted and
    stops early, and something moves behind her.
  - Her own camcorder hangs on its charger at a wall socket in the hall, dead.
    She left it charging the night the power failed.
  - In Scene 10 the generator brings the socket back to life. Her camera
    chirps, boots and plays her last clip from its internal memory by itself.
    That is "something coming from the recording equipment".
  - So the generator is how he hears her.

**B14. Scene 9: "It disappears when he lowers the camera."**
- So in Scene 9 the Occupant is seen only through the lens. Yet it must
  search the hiding places, which is physical.
- PROPOSED:
  - It is seen only through the lens, but its acts are real: doors open,
    almirahs creak, steps sound.
  - Inside an almirah he can raise the camera and watch it through the
    louvres. With his eyes he sees only the doors move.
  - The rest of the search follows today's rules: noise, suspicion, holding
    his breath (see the camera spec).

## 3. Contradictions with the current canon and build

The bible replaces most of the story. These are the rules in CLAUDE.md and the
design docs that it overturns. None of them changes until the owner approves.

| Current rule or build | Under the bible | Proposed |
|---|---|---|
| Protagonist looks for Puja; her message; the anniversary necklace | Gone: a YouTuber with a tip | Retire (keep files, see 05) |
| Three separate presences: the smiling man, the screaming thing in 307, the basement laughter | One Occupant and Maya's ghost | Retire the old rule; write the B1 rule in its place |
| Maya is never named before Puja's call (Scene 11) | Named by the register in Scene 7 | The new rule: the ghost is never called Maya by any line; the player links them |
| Nothing in the flats or common areas may refer to Maya, Puja or the entities | 305's notebook describes the phenomenon; Maya's archive is in the basement | Rewrite: optional rooms may describe incidents, never explain them |
| Names, surnames and the city are undecided; English only, nothing that hints at a region | "Maya Sen" (Sen is a Bengali surname) | UNRESOLVED: owner to confirm the surname and accept the hint |
| The blood trail after the necklace; the dead guard; gate slam and lock; guard's keys; red light during the chase; Maya's chase | None of these | Retire the beats; reuse the chase, search and checkpoint for Scene 9 |
| The haunted TV plays a scream and a man's laughter | The TV shows images; the Occupant does not speak | Retire the broadcast; keep the static and the feed picture |
| Power rule: no mains after the cut; battery devices allowed | Generator restores the common lights (Scene 10) | Compatible: the generator is not mains. Define what it powers (screenplay, Scene 10) |
| 103 is where he wakes; its circular is the generator clue | 103 is optional: the terrace photograph | Retire the circular beat and the waking |
| 303 and 305 open after the necklace (`has_necklace` stand-in) | Optional after 307 | Re-key to the Scene 4 playback flag |
| Photographs stay faceless placeholders; the 103 group photo must not identify Maya | 103: "the old residents gathered together" | Allowed now, but no face in it may be Maya's |
| Papers stay letterless until their text is approved | The bible gives 305's text and 203's gist | 305's text is BIBLE; the rest stays [TBD] until the owner approves the drafts in 03 |
| The 5 Dec stairs sighting is Maya | See B10 | Owner decision |
| 26 voiced lines for the old protagonist | A new man with a new voice | Re-cast after an audition. Neutral lines may be reused if the voice fits (05) |
| GDD and Part I script (docx) are the design source of truth | Superseded | Rewrite both after approval, from the approved pack |

## 4. Gaps the bible leaves open (need a decision or a default)

1. **Maya's timeline** (UNRESOLVED). PROPOSED defaults:
   - the building emptied over about ten years;
   - Maya lived alone in it for about a year;
   - she vanished in a monsoon storm three years ago;
   - the tip arrives this monsoon.
2. **The protagonist's name, channel name and voice** (BIBLE: TBD). The voice
   needs an audition before any line is recorded.
3. **The camcorder's era and media.** PROPOSED: a budget consumer camcorder of
   today, recording to SD cards, with a flip LCD and an infrared night mode.
   No brand.
4. **The Occupant's look** (BIBLE: indistinct). PROPOSED: a faceless near-black
   human shape built from the same human base as Maya. It absorbs light and
   has a soft, slightly unstable edge. No eyes, no mouth, no clothing detail.
5. **What the generator powers.** PROPOSED:
   - the stairwell and corridor tubes;
   - the basement hall;
   - the sockets in the basement;
   - not the lift, not the flats.
6. **Death and checkpoints.** Scene 9 is the only place he can die. PROPOSED:
   being found restarts at the basement door, as today's chase does. Nothing
   else kills.
7. **Where the generator room is, and how big.**
   - The door exists; the room does not.
   - The old canon's "far larger than it should be" fits Rule 5. PROPOSED:
     keep it as the first spatial wrongness.
   - Its layout needs owner approval: the bible says no structural changes
     without it.
8. **Time of night and the camera clock** (UNRESOLVED). The timecode needs a
   start time. PROPOSED: 23:07, so the guard's log of Maya's night (11:52 PM)
   falls inside his own visit.
   - The 11:40 PM register entry was deferred earlier. This replaces it.
9. **Where Scene 11 happens.** "Generator room / connected investigation area".
   PROPOSED: at the almirah with Maya's archive, in the basement hall, with
   the generator running behind the open door.
10. **Playtime.** The bible targets 35–45 minutes (provisional). The new Part I
    has more stops than the old one. It must be timed in the greybox; no
    estimate is given here.

## 5. Verdict

The bible holds together.

**What makes it work:**
- The camera gives the player something to do besides walk.
- The Occupant and Maya can be told apart.
- Most of the world it needs is already built.

**What it needs before the screenplay can be final:**
- the B1 rule (pale against dark);
- B2 (her attempt to leave);
- B3 (two registers);
- B4 and B5 (lights and windows);
- B10 (who is on the stairs on the way in).

The screenplay (02) uses my proposals and marks each one. The decision list
for the owner is in README.md.
