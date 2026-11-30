# Blender → Godot pipeline

## Where files go

| What | Where | Imported by Godot? |
|---|---|---|
| Working `.blend` files | `art_source/blender/<category>/name.blend` | No (`.gdignore`) |
| Exported game models | `assets/models/<category>/name.glb` | Yes |
| Textures used by models | `assets/textures/<category>/` | Yes |

**Export `.glb`; don't import `.blend` directly.** Godot *can* read `.blend`
files, but that requires Blender on every machine that opens the project and
re-imports on every save. A `.glb` export is explicit, portable and fast.

Categories to start with: `building/` (modular walls, floors, stairs, doors,
frames), `props/` (radio, bed, desk, chair, generator, pipes), `characters/`.

## Blender setup (once)

- Units: Metric, Unit Scale 1.0. **1 Blender unit = 1 metre = 1 Godot unit.**
- Godot is Y-up, Blender is Z-up. The glTF exporter converts it for you
  (keep "+Y Up" ticked). Model the front of an asset facing Blender's **-Y**
  (the Front view, numpad 1). It arrives facing **+Z** in Godot, which is
  Godot's "model front" convention for imported assets.
- Apply transforms before export (Ctrl+A → All Transforms) so scale is 1.

## Modular building kit (Phase 3)

The Phase 0/1 greybox uses a **1 m grid** (the grid shader shows it). Build the
kit to the same grid so art can replace greybox piece by piece:

- Wall height 3 m (floor to floor), wall thickness 0.2 m.
- Wall pieces 1 m, 2 m and 4 m wide; door frame 1 × 2.1 m opening.
- Stair flight: 3 m rise over 5 m run (15 steps × 0.2 m). Keep the invisible
  ramp collider; the visible steps are decoration.
- Put the pivot (origin) at a bottom corner so pieces snap on the grid.

## Collision via name suffixes

Godot reads these suffixes on object names at import:

| Suffix | Result |
|---|---|
| `-col` | Mesh + trimesh collision (good for static walls/floors) |
| `-colonly` | Collision only, mesh not rendered (e.g. `stairs_ramp-colonly`) |
| `-convcolonly` | Convex collision only (cheaper; for props) |
| `-noimp` | Not imported (helper geometry) |

Example: a stair asset contains `stairs_visual` and `stairs_ramp-colonly`.

## Materials and textures

- Use the Principled BSDF with image textures only; procedural Blender nodes
  don't export. Bake them if needed.
- Texel density: aim for ~512 px per metre for walls/floors, more for
  hero props (the necklace, the radio).
- Trim sheets plus tiling textures keep the modular kit cheap and consistent.
- Name materials clearly (`concrete_wet`, `paint_peeling_green`). You can swap
  them for Godot-side materials in the import dialog.

## Export settings (File → Export → glTF 2.0)

- Format: **glTF Binary (.glb)**
- Include: Selected Objects (export one asset per file)
- Transform: +Y Up ✔
- Mesh: Apply Modifiers ✔, UVs ✔, Normals ✔
- Animation: only for animated assets

## In Godot

- Double-click the `.glb` → Advanced Import Settings to set materials,
  collision and LODs.
- For props that need scripts (doors, radio), make an **inherited scene** or a
  wrapper scene in `props/<name>/` that instances the `.glb` model and adds the
  script/Interactable, like the greybox versions already do. The greybox mesh
  can then be swapped without touching gameplay.
