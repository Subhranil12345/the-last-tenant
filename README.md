# The Last Tenant

First-person psychological / supernatural horror. **Part I — The Invitation.**
Godot 4.7 · GDScript · PC (Steam target).

Design docs: [`docs/design/`](docs/design/) (GDD + Part I story script).
Mood references: [`art_source/reference/`](art_source/reference/).

## Running

Open the folder in Godot 4.7 and press **F5**. The main scene is the Phase 0
sandbox (`levels/sandbox/phase0_sandbox.tscn`).

| Action | Key |
|---|---|
| Move | WASD / arrows |
| Sprint (unlocked by the scream) | Shift |
| Interact / tap to force a door | E or left mouse |
| Phone flashlight | F |
| Pause / settings | Esc |

**Smoke test** (plays through the sandbox beats automatically; exit code = failures):

```sh
Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/phase0_smoke_test.tscn
```

## Project layout

Feature-based: each scene lives next to its script.

```
autoload/        Global services (see below)
player/          Player controller, phone flashlight, item inspector
interaction/     Interactable, Interactor (camera ray), PickupItem
story/           DialogueLine, ItemData, StoryFlags, StoryTrigger; items/*.tres
props/           Reusable world objects: door/, radio/, necklace/, lights/
levels/          One folder per level; sandbox/ is the Phase 0 test level
ui/              HUD, pause menu, input hints (game_ui.tscn is an autoload)
assets/          Imported, game-ready assets: models/ (.glb), textures/,
                 audio/{sfx,ambience,voice}/, fonts/, shaders/, materials/
art_source/      NOT imported by Godot (.gdignore): .blend files, raw audio,
                 reference images
docs/            NOT imported by Godot: design docs, pipeline notes
tests/           Headless smoke tests
```

### Autoloads

| Name | Job |
|---|---|
| `Events` | Signal bus for cross-system UI/feedback events (prompts, subtitles, camera shake) |
| `GameState` | Story flags, current objective, inventory. The single source of "what happened" |
| `Settings` | Sensitivity, volume, subtitles; saved to `user://settings.cfg` |
| `Voice` | Queues non-positional dialogue and drives subtitles |
| `UI` | HUD + pause menu scene, so every level (and F6 on any scene) has them |

### How a story beat is built

1. Add a flag to `story/story_flags.gd`.
2. Drop a `StoryTrigger` (Area3D) in the level: conditions (`required_flags`,
   `blocking_flags`) → effects (`set_flags`, `lines`, `objective`,
   `tutorial_prompt`, `hold_player_during_lines`).
3. Props react to flags (e.g. `PoweredLight` watches `power_out`), and the
   level script handles anything bespoke via `GameState.flag_changed`.

## Roadmap

- [x] **Phase 0 — Core feel.** Controller, flashlight, interaction, inspection,
  subtitles/self-talk, door breach, haunted radio, powered lights, story
  triggers, pause/settings. Sandbox rehearses Part I scenes 2–3.
- [ ] **Phase 1 — Full greybox flow.** All 12 Part I beats in a blocked-out
  building; time a full playthrough.
- [ ] **Phase 2 — Audio pass.** Footstep direction, radio broadcast, laughter
  approach, deliberate silence.
- [ ] **Phase 3 — Art pass.** Blender modular kit (see
  [`docs/blender_pipeline.md`](docs/blender_pipeline.md)), lighting.
- [ ] **Phase 4 — Polish + Steam page.**
