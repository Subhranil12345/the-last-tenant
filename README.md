# The Last Tenant

First-person psychological / supernatural horror. **Part I — The Invitation.**
Godot 4.7 · GDScript · PC (Steam target).

Design docs: [`docs/design/`](docs/design/) (GDD + Part I story script).
Mood references: [`art_source/reference/`](art_source/reference/).

## Running

Open the folder in Godot 4.7 and press **F5**: the main menu. New game starts
Part I (`levels/part1/part1.tscn`; open it and press F6 to skip the menu) on the
street outside Matsubara Heights. The game saves itself at checkpoints along the
way ("Saved", low on the right) and Continue goes on from the last one; there is
one save, `user://saved_game.json`. The Phase 0 test room is still at
`levels/sandbox/phase0_sandbox.tscn` (open it and press F6).

| Action | Key |
|---|---|
| Move | WASD / arrows |
| Look | Mouse |
| Interact / open doors and drawers / use the breaker / pet a calm dog | E or left mouse |
| Approach a stray quietly / wade or walk silently / crawl into a duct | Hold Ctrl |
| Phone messages | Tab |
| Phone light | F |
| Sprint | Shift |
| Pause / settings | Esc |

The objective says what he needs, not where it is. Notes on the walls,
things out of place and, if he is lost for a while, a sound from the right
direction say the rest. The answers, for testing: on 1F, knock on the door whose number belongs upstairs. On 2F, turn the
family photograph upright. On 3F, watch the three lights in the repair bay
and press them in order once they go dark. The pattern repeats if you wait
or make a mistake. On 4F, hold Ctrl from 405's doorway until you pass the
mannequin. If it hears you, back away to 405 and try again. The stair
breaker's fuse is in the locked store on 3F: take the grating off the wall of
the repair bay and crawl through the duct. In 407, watch the television; then
run, and when one way is blocked take the other. On the way down to the
basement it comes after you: run through to the hall and get well ahead before
you hide, because if it is close enough to see you get in, it opens that one
first. With the generator running, leave by the entrance and go out of the
gate. No puzzle teleports you or needs the camcorder. Approach a stray slowly
and look down to pet it. Dialogue is in Japanese with English subtitles.

The floor plans change around the same lift and stairs. On 1F a service
passage loops behind the meters; on 2F both sides of the laundry island
lead to the family photograph. The stairs up from 2F and from 3F are shut by
a padlocked folding gate: 2F's opens once the water comes through 203's
ceiling, 3F's once the knocks have climbed the pipe out of 303. On 3F the repair bay interrupts the hall,
and a second bedroom entrance opens inside 303. On 4F take the dogleg
or explore behind the timber screen. The fire door opens for the escape.

The lighting uses Forward+: the phone projects a soft-edged beam, the street
lamp shines through the window grilles, and dust catches light in occupied
spaces. Run `tests/look_captures.tscn` for player-camera views and
`tests/frame_time_check.tscn -- --stage=local --size=1920x1080 --torch`
to measure the route with the phone light.

**Tests:** one command runs everything (Blender asset audit, GLB import,
collision, gameplay unit tests, story regression) and prints the report:

```sh
python tools/run_tests.py          # full report also in test_reports/latest.md
```

See [`docs/testing_requirements.md`](docs/testing_requirements.md) for what is
tested and why. Individual suites live in `tests/` and run headless with
`Godot_console.exe --headless --path . res://tests/<suite>.tscn`.

**Art pipeline:** see [`docs/blender_pipeline.md`](docs/blender_pipeline.md),
[`docs/art_direction.md`](docs/art_direction.md) and
[`docs/blender_production_brief.md`](docs/blender_production_brief.md).
`levels/kit_test/architecture_kit_test.tscn` shows the kit assembled.

### Not in git

Some files are regenerated or re-downloaded rather than committed (see
`.gitignore`): the Poly Haven source models (`python
tools/models/fetch_polyhaven_models.py`, needed only to rebuild the kits),
Blender preview renders, the review screenshots in `docs/snapshots/` (run the
`tests/*_captures.tscn` scenes) and third-party tools under
`art_source/thirdparty/`. Binary files go through Git LFS: run
`git lfs install` once before cloning.

### Voices (ElevenLabs)

The spoken lines are ElevenLabs recordings in `assets/audio/voice/`, made by
`python tools/audio/gen_voices.py` from `tools/audio/voice_script.json` (the
cast and each line's delivery). Making or remaking them needs `pip install
elevenlabs` and the project's ElevenLabs key in `.env` (git-ignored; never
commit it; `npx -y @elevenlabs/cli@latest onboard init` creates it). Playing
the game and running the tests need neither.

## Project layout

Feature-based: each scene lives next to its script.

```
autoload/        Global services (see below)
player/          Player controller, phone flashlight, item inspector
interaction/     Interactable, Interactor (camera ray), PickupItem (taken),
                 ExamineItem (looked at and put back)
story/           DialogueLine, ItemData, StoryFlags, StoryTrigger; items/*.tres
props/           Reusable world objects: door/, tv/, necklace/, lights/, decor/,
                 lift/ (landing gate, floor dial)
levels/          One folder per level; sandbox/ is the Phase 0 test level
ui/              Main menu, HUD, pause menu, settings, input hints (game_ui.tscn
                 is an autoload)
assets/          Imported, game-ready assets: models/ (.glb), textures/,
                 audio/{sfx,ambience,voice}/, fonts/, shaders/, materials/
art_source/      NOT imported by Godot (.gdignore): .blend files, raw audio,
                 reference images
docs/            NOT imported by Godot: design docs, pipeline notes
tests/           Headless tests (smoke test, kit test, CollisionAudit)
addons/          kit_import: post-import rules for Blender assets
tools/           NOT imported by Godot: blender/ (kit build scripts),
                 textures/ (CC0 fetch + material generation, blood decals), models/
                 (CC0 Poly Haven furniture fetch), godot/,
                 levels/ and greybox/ (level generators), debug/ (runs
                 Godot under a small debugger when it crashes or hangs
                 without a word)
```

### Autoloads

| Name | Job |
|---|---|
| `Events` | Signal bus for cross-system UI/feedback events (prompts, subtitles, camera shake) |
| `GameState` | Story flags, current objective, inventory. The single source of "what happened" |
| `Settings` | Sensitivity, volume, subtitles; saved to `user://settings.cfg` |
| `SaveGame` | The one saved game: written at each checkpoint, handed to the level by Continue |
| `Voice` | Queues non-positional dialogue and drives subtitles |
| `UI` | HUD + pause menu scene, so every level (and F6 on any scene) has them |

### Saved progress

`levels/part1/matsubara/checkpoints.gd` lists the checkpoints: the flag that
saves, where he stands, his objective. A save is `GameState`'s flags and items.
On Continue the level puts them back before its nodes are ready, so doors, lamps
and triggers find them set, and each beat's `resume()` rebuilds what its scenes
had changed. `tests/save_test.tscn` loads every checkpoint;
`building_playthrough_test.tscn -- --from-save=<flag>` walks on from one.

### How a story beat is built

1. Add a flag to `story/story_flags.gd`.
2. Drop a `StoryTrigger` (Area3D) in the level: conditions (`required_flags`,
   `blocking_flags`) → effects (`set_flags`, `lines`, `objective`,
   `tutorial_prompt`, `hold_player_during_lines`).
3. Props react to flags (e.g. `PoweredLight` watches `power_out`), and the
   level script handles anything bespoke via `GameState.flag_changed`.

## Roadmap

- [x] **Phase 0 — Core feel.** Controller, flashlight, interaction, inspection,
  subtitles/self-talk, door breach, haunted TV, powered lights, story
  triggers, pause/settings. Sandbox rehearses Part I scenes 2–3.
- [ ] **Phase 1 — Full greybox flow.** *In progress.* The building is blocked
  out (`tools/greybox/gen_building.py`): ground + 4 floors + basement, dog-leg
  stairs (1.4 m), 1.6 m corridors with 8 flats per floor (307 last on the street
  side), lift, lobby, yard, compound gate, street. Scenes 1–3 are playable in it.
  Four more flats can be walked into (103, 203, 303, 305) and every floor has its
  own walls and lamps: [`docs/interior_expansion_plan.md`](docs/interior_expansion_plan.md).
  The lift is an old collapsible-gate lift standing at the 3rd floor, and Scene 4's
  blood trail runs from 307 to its gate: [`docs/lift_and_blood_trail.md`](docs/lift_and_blood_trail.md).
  Remaining: Scenes 4–12 (needs the open story decisions), then time a playthrough.
- [ ] **Phase 2 — Audio pass.** Footstep direction, TV broadcast, laughter
  approach, deliberate silence.
- [ ] **Phase 3 — Art pass.** Blender modular kit (see
  [`docs/blender_pipeline.md`](docs/blender_pipeline.md)), lighting.
- [ ] **Phase 4 — Polish + Steam page.**
