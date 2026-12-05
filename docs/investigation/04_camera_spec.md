# The camcorder: mechanics specification (for approval)

Step 5. BIBLE section 6 sets out what the camera must do. This document sets
out how it would work in Godot 4.7, in this project. Labels: BIBLE / PROPOSED
/ UNRESOLVED. Nothing here is built.

## 1. The device

- BIBLE: a consumer handheld camcorder that a small creator could afford. Not
  professional.
- PROPOSED details:
  - a budget model of today, about 12 × 6 × 6 cm;
  - a flip-out LCD on its left side and a small red REC lamp on its front;
  - an infrared night mode with an IR lamp under the lens;
  - SD card recording;
  - no brand and no readable model name.
  - It is built in Blender by script (06).
- He holds it in his right hand. The phone and its torch stay in his left hand,
  as built. Both can be out at once.

## 2. States and controls

The proposed keys avoid the ones in use (interact on E and left mouse, torch
on F, phone on Tab, pause on Esc). They need the owner's OK.

| State | Proposed key | What the player sees |
|---|---|---|
| **Lowered** (default after Scene 0) | — | The normal first-person view. The camcorder is in his hand, its flip LCD showing a small live picture. |
| **Raised** | Hold right mouse (a toggle in settings) | The view becomes the viewfinder: REC or STBY, timecode, battery, card time left, zoom bar, NIGHT badge. A slight frame and grain; no VHS look (BIBLE 7.4). |
| **Recording** | Left mouse while raised (E still interacts) | The REC dot blinks and the timecode runs. Recording continues when lowered, as a real camera would. |
| **Zoom** | Mouse wheel while raised | Optical zoom up to 10× (field of view 70° down to 7°), with a slow motor whine. |
| **Night mode** | F or N (owner, 5 Dec 2026). Lowered, it brings the camera up in night mode and keeps it up; F again puts it down. No phone torch | Green-grey mono, raised gain, heavier grain. The IR lamp lights about 6 m ahead, seen only through the camera (§5). |
| **Playback** | V | The clip list (§6). The world keeps running: watching footage means not watching the room. |

- The camera is never required to be held (BIBLE).
- Walking speed does not change. Sprinting lowers the camera, except night
  vision brought up by F (owner, 5 Dec 2026: no phone torch, so in the dark
  it is his only light; the hunt is run by it).

## 3. What it shows (BIBLE: REC, timecode, battery, basic interface)

- **REC** or **STBY**, and a blinking red dot. The physical REC lamp on the
  model lights at the same time. That lamp is the bible's red accent and the
  ending's last image.
- **Timecode:** the clock time, hh:mm:ss. The night starts at 23:07
  (PROPOSED). Each clip also has its own counter. A Type C clip shows its own
  wrong times.
- **Battery:** 4 bars plus minutes left.
- **Card:** recording time left (UNRESOLVED: whether a full card matters;
  PROPOSED: 2 hours, never reached in Part I).
- **Night, zoom, low-light warning.**

## 4. Battery (PROPOSED)

- It drains while the camera is on: faster when recording, faster again in
  night mode.
- A full charge lasts about the length of Part I if he records half the
  time.
- **It can never die in a required beat.** It stops at 8% until Scene 10.
  From Scene 10 the basement sockets work, and he can charge beside Maya's
  charger.
- The low-battery blink is for tension only. Part I has no battery pickups, so
  this is not resource management.
- UNRESOLVED: whether the owner wants the battery to matter at all. The
  alternative is a cosmetic indicator.

## 5. What only the camera sees: render layers

Godot cameras choose what they draw by visual layer (`cull_mask`). Three
reserved layers give the bible's types A, B and C. (Layer 20 is taken: 307's
TV screen hides from its own feed camera on it.)

| Layer | Name | Eye (lowered) | Viewfinder and flip LCD (live) | Recorded footage |
|---|---|---|---|---|
| 17 | `eye_only` | yes | no | no |
| 18 | `lens` | no | yes | yes |
| 19 | `tape` | no | no | yes |

- **Type A** (camera only): a figure on `lens` (seen live through the camera,
  and recorded) or on `tape` (recorded only; seen only in playback). Examples:
  - the figure by 307's bedroom door is on `tape`;
  - the Occupant at the hall's far end in Scene 9 is on `lens`.
- **Type B** (seen, but the footage shows more): the eye sees one thing on a
  normal layer, and the footage adds a `tape` copy. In Scene 6 Maya stands on
  the landing, and on tape she stands two steps closer.
- **Type C** (out of time): authored clips whose frames carry other times
  (§6).
- **"Differences between the recorded environment and the actual
  environment"** (BIBLE Rule 3): an object on `eye_only` with a moved twin on
  `tape`. For example, a chair standing in the room, but on tape turned to
  face the camera.
- **The 307 window** (01 B5): its curtain glow is on `lens`. Dark to the eye,
  lit in the viewfinder and in the footage.

Technical points, to be checked in a prototype before building on them:
- Shadows. A figure on a hidden layer may still cast a shadow the eye can
  see. Hidden figures get `cast_shadow` off by default. "A shadow with no
  body" can be used on purpose, only where it is authored.
- Lights must keep lighting these layers (`light_cull_mask` includes 17–19).
- The flip LCD is a small SubViewport (about 320 × 200, updated at 15 Hz).
  The viewfinder is the main camera with its mask switched, so raising the
  camera costs nothing extra.

## 6. Footage

**Recording (PROPOSED: real frames, not a replay).**
- While recording, a low-resolution "sensor" SubViewport follows the camera.
  It draws its own layer set (everything but `eye_only`, plus `lens` and
  `tape`).
  - Size: about 384 × 216, which is close to a cheap camera's look.
  - Rate: 12 frames a second.
- Each frame is compressed to JPEG on a worker thread and written to
  `user://footage/<clip>/`. About 4 MB per minute; nothing is held in memory
  but the frame being written.
  - The owner's machine ran short of memory during tests on 5 Dec.
  - The prototype must measure CPU, GPU and disk cost on it.
- Each clip also writes a small track at 12 Hz:
  - the camera's transform, zoom and night mode;
  - the clock time;
  - every sound cue that played, with its position;
  - which authored manifestations were active.
- Why real frames: playback is the real thing, with grain, motion and
  mistakes. It stays true even when the world has changed since. A replay
  would show today's room.
- Audio: the sound track replays the recorded cues through a playback mixer,
  with no audio capture.
  - An authored clip can move a cue. In Scene 2 the knocks come from below.
  - It can also add a `tape`-only sound that was never heard live.

**Playback (BIBLE: pause, rewind, zoom, save).**
- The clip list shows a thumbnail, number, start time, length and a star
  (BIBLE "saves").
- In a clip:
  - play, pause, scrub, step frame by frame (for Scene 4's six frames);
  - zoom 2× and 4× by cropping the low-resolution frame, so it pixelates
    honestly.
- The burnt-in timecode is part of each frame, so a Type C jump shows in the
  picture itself.

**Authored clips (Type C and Scene 11).**
- A clip can carry spliced frames rendered at the moment of an authored event.
  In Scene 4 they are rendered as he reaches 307's door: the figure in the
  doorway, stamped about three minutes earlier.
- Scene 11's two false clips are rendered when the scene starts. A double of
  the protagonist (06: the body only cameras see) walks:
  - (A) the path his own Scene 0 track recorded, filmed from the lobby;
  - (B) to 307's cot (UNRESOLVED, 01 B8).
  - This makes Rule 4 literal: the Occupant builds him from what he filmed.
- Maya's card (Scene 8) and her final recording (Scene 10) are clips made in
  advance, shipped as files and played by the same player.

**Saves.** Footage belongs to the save. A checkpoint restart (Scene 9) keeps
the clips recorded before it.

## 7. Teaching, and keeping it from becoming a chore

- The camera is taught by the story, not by tutorials:
  - Scene 0 opens raised and recording;
  - Scene 1 brings the first playback (the knocks);
  - Scene 2 the night mode (the power failure);
  - Scene 4 zoom and frame steps (the figure).
- Each hint appears once.
- **Authored camera moments in Part I (PROPOSED):**
  1. the facade;
  2. the knocks in the lobby;
  3. the knocks on the stairs;
  4. the 307 bedroom door and the early frames;
  5. Maya on the landing;
  6. 305's cupboard (an echo of the notebook);
  7. the hall's far end;
  8. the louvres;
  9. the false clips;
  10. the live view in 307.

  That is ten, four of them optional. The bible warns against overuse, and
  none of them needs the player to film everything.
- No random malfunctions. Glitches are authored, and they grow:
  - Scenes 0–4: none;
  - Scenes 6–9: a dropped frame at a manifestation;
  - Scenes 11–12: tracking tear and timecode jumps.
  - This is BIBLE: "less reliable as the investigation progresses".
- Nothing important is seen *only* in footage that the game does not point
  the player to. Every required Type A moment has a hint or a second chance.

## 8. Accessibility (PROPOSED)

- Captions for every sound heard in playback, including `tape`-only ones.
- A setting to reduce grain, flicker and tearing.
- A hold/toggle option for raising the camera.
- All keys remappable through the input map.

## 9. Tests (definition of done)

- **Unit tests (headless):**
  - the cull masks for every state;
  - REC start and stop, and the clip's metadata;
  - the battery floor before Scene 10;
  - that the playback index lists clips in order;
  - that authored manifestations land on the right layers;
  - Type C frames carry their own timecode.
- **GPU render check** (headless Godot does not render):
  - a clip is written and read back;
  - a `tape` figure is in the frames and not in the live view;
  - performance on the owner's machine with recording on.
- **Playthrough:** each scene's camera beat is added to the expected flags and
  objectives as it is built.

## 10. Build order (after approval)

1. **Camera core in the sandbox:** raise and lower, the viewfinder, REC,
   timecode, battery, zoom, night mode, layers. Tests.
2. **Footage:** sensor capture, the clip store, the playback UI, the sound
   track. A GPU check on the owner's machine before anything depends on it.
3. **Authored clips:** spliced frames, prerecorded clips, the double for the
   false clips.
4. **Story use, scene by scene**, with the screenplay (02).
