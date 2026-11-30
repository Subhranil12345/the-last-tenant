# The Last Tenant: working notes

Godot 4.7.2, GDScript, first-person horror. Design source of truth:
`docs/design/The_Last_Tenant_GDD.docx` and `..._Part_1_Story.docx`.
See README.md for layout and the phase roadmap.

## Commands

Godot console binary: `C:\Users\subhr\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`

- Import / re-register classes: `<godot> --headless --path . --editor --quit`
- Smoke test (must pass before handing work back):
  `<godot> --headless --path . res://tests/phase0_smoke_test.tscn` (exit code = failures)
- Building test (run after any layout change; regenerate first with
  `python tools/greybox/gen_building.py`): `<godot> --headless --path . res://tests/building_test.tscn`
- Kit test (run after any Blender asset change):
  `<godot> --headless --path . res://tests/kit_architecture_test.tscn`
- Build architecture kit: `"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/build_architecture_kit.py`, then `<godot> --headless --path . --editor --quit` to import
- New textures: `python tools/textures/fetch_polyhaven.py`, import once, `python tools/godot/set_texture_imports.py`, import again
- Visual check: `<godot> --path . --resolution 1280x720 --write-movie <dir>/f.png --fixed-fps 30 --quit-after 60 [scene]`

## Definition of done (non-negotiable)

Follow `docs/testing_requirements.md`. A task is done only when
`python tools/run_tests.py` reports every category PASS, and the new work has
its own tests (asset → spec entry; feature → unit test; story beat → added to
the playthrough's expected lines/flags/objectives). Never report a pass you did
not run. Failures: name the asset/system, expected vs actual, proposed fix,
rerun. Collision first: every space must be **walkable** as drawn, not just
audited: if the player is meant to pass through it, the playthrough walks it.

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

## Collision must match the visuals (non-negotiable)

Every space we build (room, stairwell, street, Blender asset) ships with
collision aligned to what the player sees, verified before moving on:

- Generate collision from the same geometry where possible: CSG `use_collision`,
  Blender `-col` on the real mesh. Hand-made colliders match their mesh within 1 cm.
- Deliberate differences are opt-outs that must be named: group `collision_proxy`
  (bodies, e.g. stair ramps), `visual_only` (small meshes like handles),
  `no_collision` (decorative CSG). Detached visuals use `collision_visual` metadata.
- Stairs: visible steps keep their own collision; a `collision_proxy` ramp runs along
  the nosing line (touching every step's front-top corner) and ends flush with both floors.
- Every level's test runs `CollisionAudit.run(level)` and walks its stairs/slopes
  (see `_test_stairs_follow_steps`). New level = new walk test.
- Visual spot check: in the editor, Debug > Visible Collision Shapes, then run.
- No z-fighting: never let two visible surfaces share a plane. Greybox levels use
  ONE root CSGCombiner3D (storeys as nested combiners) so everything is unioned;
  separate root solids that touch will flicker. `ZFightAudit.run(level)` runs in
  every level test.

## Art pipeline

Follow `docs/blender_production_brief.md` (incl. its implementation notes),
`docs/art_direction.md` and `docs/blender_pipeline.md`. Greybox dimensions are
the source of truth. Assets are built by scripts in `tools/blender/` (not by hand
in the open Blender) so they are reproducible; the Blender MCP is for inspection
and interactive tweaks. Every batch ends with: export → Godot import → kit test
(collision audit) → GPU render check.

## Story canon guardrails

Don't resolve the GDD's "open questions" (sender of the message, the smiling
man's identity, why the necklace is in 307, etc.) in code or text without the
user deciding. Follow the continuity notes in the GDD (e.g. the generator key
is found in the keyhole; no second guard-fetch quest).
