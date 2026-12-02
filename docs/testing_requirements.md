# Testing requirements

Adopted 2026-11-30 (written by the project owner with ChatGPT). Section 9 of
the production rules. How each part is implemented is listed at the end.

## 9. AUTOMATED TESTING REQUIREMENTS

Testing is mandatory. No asset or gameplay feature should be considered complete until its automated checks pass.

### A. Blender Asset Validation
Create a Python validation script using Blender's bpy API. For every asset, validate: object names follow project conventions; dimensions match the asset specification; scale is correct and transforms are applied; mesh geometry is valid; no unintended loose geometry or duplicate vertices; materials are assigned; UV maps exist where required; collision meshes exist and are correctly named; collision geometry matches visible geometry within 1 cm; no unexpected objects or hidden geometry.
Generate a report containing: asset name, validation status, failed checks, actual dimensions, triangle count, missing materials, collision status.
Do not silently fix failed assets. Report the problem first.

### B. Godot Import Validation
After GLB export, run automated tests in Godot. Validate: every exported GLB can be loaded; no missing external resources; expected nodes exist; materials are correctly imported; collision geometry is present; imported dimensions match Blender within tolerance; no unexpected scaling or orientation changes.

### C. Gameplay Unit Tests
Player: walking and sprinting; sprint locked before the scream event; sprint unlocked after the scream event; flashlight toggle and flicker.
Interaction: works within the allowed range; fails when looking away; objects cannot be picked up twice; invalid interactions do not change story state.
Story: flags are set correctly; objectives update in the correct order; optional encounters do not block progression.
Props: the TV switches off and turns back on (the haunted object in 307; it replaced the GDD radio); necklace can be inspected and collected; generator key unlocks the correct door; door-breaking requires sufficient rapid input.

### D. Collision and Navigation Tests
Automated collision checks for all environment assets: visible floors must have matching collision; staircase collision must use the approved smooth ramp; no unintended gaps between modular wall sections; no collision geometry floating above or below the visible surface; doorways must remain traversable; player must not become trapped in walls or props. Maintain the existing 1 cm collision tolerance. Automated checks must be supplemented by an actual in-game walk test.

### E. End-to-End Regression Tests
Preserve the existing automated Scene 2–3 playthrough. Extend it to cover all 12 Part I story beats. Test: correct dialogue sequence; correct story flags; correct objective transitions; correct interaction availability; correct scene transitions; no progression softlocks; correct Part I ending.

### F. Test Reporting
Create a consolidated test report (BLENDER ASSET AUDIT / GLB IMPORT TESTS / COLLISION TESTS / GAMEPLAY UNIT TESTS / STORY REGRESSION: PASS|FAIL). If any test fails: identify the failing asset or system; explain the failure; provide the expected and actual values; suggest a fix; rerun the affected tests. Never report a successful test without actually executing it.

### G. Development Rule
Every new Blender asset, gameplay feature or story interaction must include appropriate tests. Do not mark a task complete merely because the model looks correct or the feature appears to work manually.

## Implementation

| Part | Where |
|---|---|
| A | `tools/blender/validate_assets.py` + spec `tests/specs/*.json` (expected values written from the greybox rules, not generated from the assets). Read-only; report in `test_reports/blender_asset_audit.md`. The runner also feeds it a wrong spec and requires a FAIL. |
| B | `tests/glb_import_test.gd` (same spec, Blender→Godot axis conversion). |
| C | `tests/unit_test.gd` (fresh fixture per section). Features not built yet are `SKIP`, never passed. |
| D | `tests/collision_audit.gd` (reads collider positions from the **physics engine**, 1 cm), `tests/zfight_audit.gd` (no overlapping coplanar visible surfaces), `tests/kit_architecture_test.gd` (700-ray gap scan, walk-into-wall checks), `tests/building_test.gd` (dimensions, every flight walked, spawn clear, doors after opening), `tests/building_playthrough_test.gd` (real-input walk of the critical path). |
| E | `tests/phase0_smoke_test.gd` (Scenes 2–3) and `tests/building_playthrough_test.gd` (Scenes 1–3: dialogue order, objectives, flags). Scenes 4–12 are SKIP until built. |
| F | `python tools/run_tests.py` → console summary + `test_reports/latest.md`. Crashes, hangs and script errors count as FAIL. |
| G | `CLAUDE.md` → "Definition of done". |
