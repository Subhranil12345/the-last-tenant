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
frames), `props/` (TV, bed, desk, chair, generator, pipes), `characters/`.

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
- Stair flight: 3 m rise over 5 m run (15 steps × 0.2 m). Model the steps
  (`stairs-col`) **and** a separate ramp (`stairs_ramp-colonly`) whose top face
  touches the front-top corner of every step and ends flush with both floors.
  The player rides the ramp, so they never snag or sink into a step.
- Put the pivot (origin) at a bottom corner so pieces snap on the grid.

## Collision rule: it must match what the player sees

Collision is part of the asset, not an afterthought. Before an asset is
"done", its collision matches its visible mesh within **1 cm**:

- Prefer collision generated from the real mesh (`-col`) for walls, floors and
  static architecture. For props, a simple box or convex hull that hugs the mesh.
- Anything deliberately different (ramps, walk-through decoration, tiny details)
  must be named so it is an explicit decision (see the opt-out groups in
  `tests/collision_audit.gd`).
- Godot verifies it: `CollisionAudit` runs in every level's test and fails on any
  mismatch over 1 cm. In the editor, Debug > Visible Collision Shapes shows it.

## Collision naming (verified on Blender 5.3 → Godot 4.7)

| Blender object name | What Godot builds | Use for |
|---|---|---|
| `Name_COL` | visible mesh **and** collision generated from that same mesh | walls, floors, simple architecture (exact by construction) |
| `Name_Collision_COLONLY` | invisible collider, linked to the visible object `Name` | simplified collision for detailed visuals (window grill + glass → one box) |
| `Name_Proxy_COLONLY` | invisible collider tagged `collision_proxy` | deliberate stand-ins, e.g. the stair ramp |
| `-noimp` suffix | not imported | helper geometry |

Note: a bare `Name_COLONLY` next to a mesh called `Name` loses its name on
import, so always use `_Collision_` or `_Proxy_` in the middle.
The `addons/kit_import` plugin does the linking/tagging on import, and
`CollisionAudit` checks every pair within 1 cm.

## Materials and textures

- The generator room uses `flood_concrete` and `flood_column` from `tools/textures/fetch_polyhaven.py`.
  Its 4 m storey and 0.30 m flood depth match `tools/greybox/gen_building.py`.
  Its cast columns use one rounded CSG profile for both rendering and collision.
- Maya's `Grin` and `Tangled` morphs are built by `tools/blender/build_maya.py`.
  They are used only for the first stair encounter and cleared when she vanishes.
  The grin lifts the corners while opening both the jaw and the separate
  lower-lip joint that carries the lower teeth.
  The hair drapes around the temple and jaw for the 77-degree lean. Match
  the first UV layer names before joining Unreal's groom groups; otherwise
  Blender puts the second group's strand coordinates on the lightmap channel.
  Both eyes share `maya_eyes`: solid black with no pupils or highlights for
  the ghost. `MayaRecorded` swaps in the textured brown `maya_alive_eyes`.
  Regenerate these materials with `python tools/godot/write_people_materials.py`.
  Keep the eye, lash and tooth weights when pruning the facial rig. After
  rebuilding, use the printed lunge eye offset in `props/ghost/maya_ghost.gd`
  so her eyes stop at the intended distance from the camera.
- `tools/blender/build_mannequin.py` builds the shop display's rigid cast
  and pleated apron. The face pivot is the Occupant's head joint; the front
  UVs encode millimetres for the inset eyes and paint. The apron fits only
  the held display pose. Both disappear as the Occupant steps off the stand.
  Check `tests/specs/mannequin_kit.json` and render
  `tests/chase_captures.tscn -- --stage=shop --displays` in Godot.
- Build the street dog with `tools/blender/build_dog.py -- --source art_source/incoming/dogs/shiba-inu-dog.glb`
  in Blender. The paw targets carry the feet's world orientation. Keep the
  stance speeds in `props/dog/street_dog.gd` aligned with the clips; the unit
  suite checks all four contacts at walk, trot and run and the `Pet` reaction.

- Blender materials only need the right **name**. Export with images set to
  *None*; on import, `addons/kit_import` swaps each surface to the shared
  Godot material `assets/materials/kit/<name>.tres`.
- Texture sets are CC0 from Poly Haven, fetched by
  `tools/textures/fetch_polyhaven.py` (which also writes the Godot materials).
  Then run `tools/godot/set_texture_imports.py` once so they import as
  VRAM-compressed with mipmaps and proper normal maps.
- Architecture materials use world-space triplanar projection in Godot, so
  textures flow across modular pieces with no seams. Props/trim use their UVs.
- Kit UVs are box-projected in metres (1 UV = 1 m); textures are ~2 m.
- Wear (stains, damp, peeling) comes from reusable materials and decals, not
  unique textures per asset.
- Plastered walls (Maya's building inside and out, the compound walls, the
  neighbours' pastel facades) use `assets/shaders/weathered_plaster.gdshader`:
  heavy-monsoon weathering computed in world space, so it runs across kit
  pieces with no seams. It is built to avoid the "procedural" look:
  textures are hex-tiled (stochastic sampling, so they never visibly repeat;
  off for grid patterns such as brick, floor tiles and stone slabs:
  `GRID_PATTERN` in `fetch_polyhaven.py`), a ~20 m "dirt" field makes some
  stretches much cleaner than others, paint fades in patches and bleaches
  higher up, and all organic shapes are domain-warped noise with soft edges.
  Rain runoff falls from the storey lines and the roof edge only where water
  spills (uneven groups with clean wall between): faint washes that fade in
  over tens of centimetres, plus meandering, broken runs that start and stop
  at different heights. Rising damp has a ragged top with an algae film and
  moss at the very foot, and ledges get moss. Paint flakes in clusters to the
  `plaster_damaged` texture. Inside you get a painted dado, ragged damp tide
  marks and warped seepage stains with faint concentric rings. Outside vs inside is decided per face by an axis-aligned
  envelope (`envelope_min/max`) or `all_exterior`. The materials
  (`building_wall`, `building_floor`, `building_ceiling`, `yard_concrete`,
  `compound_wall`, `plaster_ext_*`) are written by `fetch_polyhaven.py`
  (`WEATHERED`); tune them there, not in the `.tres` files.
  - Paint wear is small flakes. Each flake shows a slightly darker, duller
    version of the paint, with the damaged texture in only part of it
    (`under_mix`) and little relief (`under_relief`). Keep these subtle: big
    patches of exposed brick pull the eye.
  - Each material can pick its own base plaster (`"plaster"`), a floor set
    (`"top"`; with `top_on_vertical` the sides use it too, e.g. stone stair
    risers) and a stone plinth (`"plinth"`, `plinth_height`).
  - Maya's building has one exterior everywhere, but its zones differ inside:
    - corridors: green distemper with a teal dado, grey tiles;
    - stairwell: limewash with Kota-stone treads, risers and landings;
    - lobby: cream walls with a red-oxide dado, chip-mosaic floor;
    - flat 307: pale blue distemper, red-oxide floor;
    - basement: bare cement walls, worn concrete floor.

    A CSG box has one material, so `gen_building.py` builds a wall between two
    zones as two layers.
  - The neighbours' finishes are facade-kit variants `Facade_<Finish>_*`:
    - Cream, Pink, Blue and Mint: pastel paint, each on a different plaster;
    - Ochre: yellow lime plaster;
    - Cement: raw cement;
    - Brick: exposed brick.

    `gen_street.py` hands them out in rotation so next-door buildings differ.
    Its heights run from ground + 1 to ground + 5, with varied parapets and
    some roof stair-rooms.

## Building and exporting

Kit assets are generated by scripts so they are reproducible:

```sh
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/build_architecture_kit.py
```

`tools/blender/kit_lib.py` holds the shared helpers (box-built meshes,
internal-face removal, metre UVs, preview materials, GLB export). Each piece
exports to `assets/models/<category>/<Piece>.glb` with its pivot at the origin;
the editable `.blend` is saved to `art_source/blender/<category>/`.
Export settings: GLB, selected objects, +Y up, apply modifiers, images *None*,
no cameras/lights.

### Interior kit (CC0 Poly Haven models)

Flat 307's furniture is not modelled here: it is CC0 furniture from
[Poly Haven](https://polyhaven.com/models), turned into kit pieces:

```sh
python tools/models/fetch_polyhaven_models.py      # glTF sources -> art_source/polyhaven/, textures + library materials
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/build_interior_kit.py
```

The fetch script (`MODELS` = piece -> Poly Haven id) downloads each model's
glTF (md5-checked), copies its textures to `assets/textures/<material>/` and
writes `assets/materials/kit/<material>.tres`, so the textures live in the
library like every other kit (alpha cut-outs are packed into a PNG albedo).
The build script joins each model into one object, welds the vertices the
glTF split at UV seams (hard edges kept), re-pivots it (furniture: footprint
centre on the floor; fan: top centre; wall clock: back centre on the wall),
adds collision (convex hull per loose part; the cot: frame box to the rails
plus head/foot frames) and exports `assets/models/interior/<Piece>.glb`.
Spec: `tests/specs/interior_kit.json`, bounds from Poly Haven's published
real-world sizes. Credits: `assets/models/interior/CREDITS.md`.

The same scripts build the **urban kit** (`URBAN_MODELS`; `build_interior_kit.py -- urban`
-> `assets/models/urban/`): Poly Haven's covered car, two roadside utility
cabinets, and the junction and switch boxes cut out of `modular_electric_cables`
(the rest of that set is indoor conduit and isn't used). Cars and cabinets get
a box collider. The boxes on the poles have no collider: they sit flush on the
pole. Spec: `tests/specs/urban_kit.json`. Credits:
`assets/models/urban/CREDITS.md`.

And the **clutter kit** (`CLUTTER_MODELS`; `build_interior_kit.py -- clutter`
-> `assets/models/clutter/`): 15 things for corridors, landings, the lobby and
the basement (wheelchair, crutches, gas cylinder, cartons, crate, rubbish bag,
broom, step ladder, shelf rack, pot, stool, jerrycan, cement bag, chair,
photo frame). Floor pieces collide through hulls of their parts; cartons,
crate and cement bags through their bounding box so they stack. Its spec is
generated, not typed: `python tools/models/write_kit_spec.py clutter` measures
the **source** glTF files (vertex positions, triangle counts) and writes
`tests/specs/clutter_kit.json`, so the validator still checks the build
against numbers the build did not produce. One kit at a time can be fetched
with `fetch_polyhaven_models.py clutter`.

Three things the fetch script puts right, because Poly Haven's JPG glTF
export loses them:

- **Alpha.** The separate opacity/alpha map is packed into the albedo (PNG).
  Which map it is comes from the glTF image name (Blender's exporter calls a
  merged image `<colour>-<alpha>`). Stencils listed in `CUTOUT_MATERIALS`
  (the crate's holes, the broom's bristles) are written as alpha scissor;
  films (picture glass, the clock's glass) stay alpha blended.
- **Roughness-only maps.** A map that is not Poly Haven's packed `arm` file
  is rebuilt as ORM, or its grey would be read as metal.
- **Our own picture in a model.** `art_source/texture_overrides/<material>_albedo.png`
  replaces the model's albedo. The photo frame ships a blank card; its print
  comes from `tools/textures/make_photos.py` (public-domain photographs,
  Wikimedia Commons, cropped, toned and aged; credits in
  `assets/textures/photos/CREDITS.md`). `props/decor/framed_photo.tscn` shows a
  different print per frame.

Where clutter goes is decided in `tools/greybox/gen_building.py` (the
`against()` / `south()` / `north()` / `stack()` helpers place a piece 2 cm off
a wall from its spec size). The rules are in the comment block there and are
checked by `_test_clutter` in `tests/building_test.gd`.

The street's own props are script-modelled in `tools/blender/build_props_kit.py`:
- the motorcycle, the scooter and the auto-rickshaw;
- the 9 m tapered concrete pole (`Electric_Pole_Light`: crossarm, insulators,
  a bent galvanised lamp arm, coiled spare cable);
- the wall-mounted `Streetlight_Bracket` for the narrow roads;
- the sodium lamp head.

The overhead wiring isn't modelled at all: `levels/street/overhead_cables.gd`
builds it at load time from the span lists that `gen_street.py` writes (power
lines, loose bundles, service drops, lane crossings; nothing hangs below 4 m).

### Kit axes and pivots

- Pieces extend **+X** (width), **up**, and **behind** from the pivot. In Godot:
  +X, +Y, −Z, with the front face at z = 0 facing +Z.
- Walls: pivot = bottom-left corner of the front face. Walls are the full
  3.0 m storey; the top 0.2 m hides inside the slab above.
- Slabs: pivot = corner of the top (floor) surface; slab is 0.2 m thick, so
  the clear height under a slab is **2.8 m**.
- Rotating parts (doors, gates, lids): pivot on the hinge axis.
- Outer corners use `Pillar_Corner` (0.2 × 0.2).

## In Godot

- Double-click the `.glb` → Advanced Import Settings to set materials,
  collision and LODs.
- For props that need scripts (doors, the haunted TV), make an **inherited scene** or a
  wrapper scene in `props/<name>/` that instances the `.glb` model and adds the
  script/Interactable, like the greybox versions already do. The greybox mesh
  can then be swapped without touching gameplay.
