# The Last Tenant: working notes

Godot 4.7.2, GDScript, first-person horror. Design source of truth:
`docs/design/The_Last_Tenant_GDD.docx` and `..._Part_1_Story.docx`.
See README.md for layout and the phase roadmap.

## Commands

Godot console binary: `C:\Users\subhr\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`

- Import / re-register classes: `<godot> --headless --path . --editor --quit`
- Smoke test (must pass before handing work back):
  `<godot> --headless --path . res://tests/phase0_smoke_test.tscn` (exit code = failures)
- Visual check: `<godot> --path . --resolution 1280x720 --write-movie <dir>/f.png --fixed-fps 30 --quit-after 60 [scene]`

## Code conventions

- GDScript style guide: tabs, snake_case, static typing everywhere
  (`untyped_declaration` warning is on). `##` doc comments on classes and exports.
- Feature-based folders: a scene and its script sit together.
- Reusable components get `class_name`; autoload scripts do not.
- Systems talk through `Events` (UI/feedback) and `GameState` (story flags),
  not by reaching into each other's nodes. The HUD never references gameplay nodes.
- Story flag names: add to `story/story_flags.gd`, use the constants in code.
- Physics layers: 1 world, 2 player, 3 interactable, 4 trigger. Interactable and
  StoryTrigger set their own layers in code.
- Timers that should respect the pause menu: `create_timer(t, false)`.
- Player control is taken via `player.lock_input(reason)` / `unlock_input(reason)`
  with a unique reason per system.
- Placeholder content is fine, but mark it (e.g. `[Engraving text: TBD]`).
- `art_source/` and `docs/` have `.gdignore`; Blender exports go to `assets/models/` as `.glb`.

## Story canon guardrails

Don't resolve the GDD's "open questions" (sender of the message, the smiling
man's identity, why the necklace is in 307, etc.) in code or text without the
user deciding. Follow the continuity notes in the GDD (e.g. the generator key
is found in the keyhole; no second guard-fetch quest).
