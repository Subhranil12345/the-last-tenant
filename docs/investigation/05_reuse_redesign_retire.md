# Existing scenes and assets: reuse, redesign, retire (for approval)

Step 6. Every part of today's build, measured against the bible.
- **Keep**: works as it is.
- **Redesign**: the system stays, but its use or content changes.
- **Retire**: no longer used by Part I. The files stay in the repo and in Git
  history (BIBLE 14); nothing is deleted.
- **New**: does not exist yet.

## 1. Preserve the working build first (PROPOSED; needs the owner's go-ahead)

1. Finish the open 5 Dec work. The six requests are implemented, but the full
   `run_tests.py` has not passed (PROGRESS.md). Run it with the Godot editor
   closed and fix what fails.
2. Commit the branch and tag that commit **`part1-puja-story`**. The Puja
   story can then be played and recovered at any time (BIBLE: "retained in
   Git history").
3. Do the new story on a branch of its own (`feature/investigation`), in the
   phases in README.md.
   - Old sequences are removed only when their replacement is playable and
     tested.
   - The build is never left without a playable Part I.

## 2. World and level

| Item | Verdict | Notes |
|---|---|---|
| Street (gen_street): roads, shops, signs, cables, poles, trees, dogs, vehicles, colony gate and roadworks edges | Keep | The noir look is a material and lighting pass over it (06), not a rebuild |
| Rain, drizzle, lightning and thunder, overcast sky, moon, night ambience | Keep | BIBLE: "use the current rain and lightning system as the basis" |
| Building geometry, stairs, corridors, flats, lift shaft, 4th-floor grille, basement hall | Keep | BIBLE: preserve dimensions, widths, collision |
| Steel compound gate | Keep | Open on arrival. The slam-and-lock sequence is retired. In Scene 12 it leads back in |
| Doors: locked, padlocked, `unlock_flag`, rattles | Keep | 303 and 305 re-keyed to `footage_reviewed_307`. 105, 201 and 405 lose their "lit, locked from inside" status and get padlocks |
| Corridor finishes per floor | Keep | They already match the bible's floor colours. Decay is deepened in 06 |
| Lamps: PoweredLight states, hanging tubes, buzz, `burst()` (5 Dec) | Keep | Arrival lighting as built. After the generator, the same states |
| Emergency lamps (battery) | Keep | Scene 9's lamps die from the far end |
| The red event (lamps turn red) | Retire | The Occupant is dark (01 B1). The code may stay unused |
| Generator-room door, sticky note on it | Keep the door; retire the note | The note's "key with security" beat is gone |
| Generator room | New | Layout needs approval (01, gap 7) |
| Clutter, drums, trash bags | Keep | |

## 3. Story sequences and scripts

| File or node | Today | Verdict |
|---|---|---|
| `levels/part1/prologue.gd` (Scene 0) | Stroll, 10 s quiet, Puja's message | Redesign: recording intro, the submission on the phone, the 2 BIBLE lines. The 10 s delay (owner, 5 Dec) has no use in the new opening |
| `player/phone/*`, `story/messages/puja_message.tres` | Messages, map, torch | Keep the phone. Redesign the message as the submission (photo, knock clip, text). Retire Puja's message (file kept) |
| LobbyHello and the lobby | "Hello?" | Keep. Add the register, the drawer and the noticeboard (new) |
| `levels/part1/stairs_sighting.gd` (5 Dec) | Lure, then a silhouette on the stairs | Keep. Who she is is the owner's decision (01 B10). Add the knocks after it |
| Power cut on the stairs | `power_out` | Keep. Add the knocks and the playback hint |
| Puja's scream, "PUJA! OPEN THE DOOR!", the necklace in 307 | Scenes 2–3 | Retire |
| `props/tv/haunted_tv.gd` | Static, the room from its feed camera, the broadcast slot | Redesign: Scene 3 (the woman behind him) and Scene 12 (the seated double). Keep the static and feed. Retire the scream-and-laughter broadcast. New: the inverter |
| `levels/part1/scene4_sequence.gd` | Door slam, blood trail, lift dead, the stairs attack, waking in 103, the circular | Retire as a sequence. Reuse: the stairs trigger spot and Maya's rush animation for Scene 6's retreat; "Still no power..." only if a new place needs it |
| `levels/part1/scene5_sequence.gd` | The creak and step above | Redesign into Scene 6's "sound below him" (one bare step) |
| `levels/part1/scene6_sequence.gd` | Locked generator door, note, the guard dead, the gate slams, the keys, the red light, the chase, the checkpoint | Retire the guard, note, gate and keys beats. Reuse its checkpoint and restart logic for Scene 9 |
| `levels/part1/chase.gd` | Maya chases from the ground-floor corridor, then searches the almirahs and the drum | Redesign for Scene 9. The searcher is the Occupant, and the hunt starts in the basement. Keep: the search, HidingSpot, `forced_search`, the escape. Add the 4 Dec noise and suspicion rules |
| Almirahs, the garbage drum, `HidingSpot` | Hiding places | Keep. Add: the camera through the louvres and the crack; one almirah holds Maya's box |
| `props/people/dead_guard.*`, guard model | Scene 6's body | Retire (the model stays) |
| `props/keys/*` | The guard's ring | Reuse the model as the building's BASEMENT ring |
| `props/necklace`, `Necklace_Heart.glb`, `necklace.tres` | 307's find | Retire, kept as an unused asset (BIBLE) |
| Blood trail (decals, FlagReveal) | Scene 4 | Retire, kept as unused assets (BIBLE) |
| 103's circular (`notice_generator_flat_103.tres`), `circular_test` | Generator clue | Retire the beat and its test. The paper model may stay as a notice |
| `props/ghost/maya_ghost.*`, Maya model | Ghost: chases, screams, the stairs rush | Keep the model and look (BIBLE 3.1). Redesign the behaviours: appear, raise a hand, retreat fast, stand in his way. No attack |
| Flat finds: photo (103), job sheet (203), cassette player (303), notebook (305) | Placeholder text | Keep the props. New: the terrace print, the texts (03), the 303 recording, the 305 recent signs |
| `part1.gd` chapter director | Puja story flags | Redesign as scenes are replaced |

## 4. Player and interface

| Item | Verdict |
|---|---|
| Movement (slow on purpose), breathing, the dizzy blur | Keep |
| Phone torch | Keep (BIBLE Scene 2) |
| HUD: objectives, captions, input hints, pause menu | Keep. Add the camcorder viewfinder and playback (new) |
| Interactable, ExamineItem, StoryTrigger, GameState, Voice, Events | Keep |
| Checkpoint restart | Keep (Scene 9) |
| Camcorder (model, states, layers, footage, playback) | New (04) |
| A body for the protagonist, seen only by the TV, the tape and the false clips | New (06) |
| The Occupant figure | New (06) |

## 5. Audio

| Item | Verdict |
|---|---|
| ElevenLabs pipeline: `gen_sfx.py`, voice tools, manifests, credits | Keep |
| Sound effects: doors, rattles, padlocks, gate, almirahs, drum lids, tube buzz, steps, breathing, rain, thunder, crickets | Keep |
| 27 recorded voice files for the old story | Retire most. If the new protagonist's voice is the same ElevenLabs voice, "Hello?", "Third floor. Great.", "Of course. Basement.", "Is it... gone?" and the two edge remarks can stay. Otherwise all of them are re-recorded. Move retired files to `art_source/audio_raw/voice_unused/`, as on 5 Dec |
| New protagonist voice | New: an audition first (BIBLE 12: natural, conversational, Indian, a little performative at the start) |
| Maya's recording voice | New: an audition (BIBLE 12: quiet, tired, frightened) |
| The three knocks (submission, lobby, stairs, 303 tape) | New: one recorded knock set, reused, so the player hears that it is the same knocking |
| Camcorder sounds (record beep, zoom motor, playback hiss) | New |
| Generator start and run | New |
| Maya's laughter, the TV broadcast, Puja's scream | Retire |

## 6. Tests

| Test | Verdict |
|---|---|
| `building_test`, `street_test`, `kit_architecture_test`, `glb_import_test`, `phase0_smoke_test`, `unit_test` | Keep; extend as things are added |
| `prologue_test` | Redesign with the new Scene 0 |
| `building_playthrough_test` | Redesign scene by scene. It must walk the new critical path (02) by the end |
| `chase_test` | Redesign for Scene 9 |
| `circular_test` | Retire with the circular |
| Capture scenes (scene4, scene6, chase, maya…) | Keep the ones whose content stays; add ones for the camera and noir |

## 7. Documents

- After approval: rewrite the GDD and the Part I script (docx) from this pack.
  Rewrite CLAUDE.md's story guardrails.
- Mark `part1_revised_design_2026-12-04.md`, `changes_overview_2026-12-04.md`
  and `story_change_2026-12-03.md` as superseded, but keep them.
- `dialogue_cut_2026-12-05.md` keeps its rule: speak only when it tells the
  player something.
