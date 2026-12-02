# Blender production brief

Source: design brief agreed with ChatGPT and the project owner, 2026-11-30.
The brief text is kept verbatim under "Brief" below; "Implementation notes"
records where the implementation deliberately interprets it, and why.

## Implementation notes (how the brief is applied)

| Brief says | Implementation | Why |
|---|---|---|
| Collision objects suffixed `_COL` | `Name_COL` = collision from the visible mesh; `Name_Collision_COLONLY` = separate simplified collider; `Name_Proxy_COLONLY` = deliberate stand-in | Godot treats `_col` as "render AND collide", so a separate collider named `_COL` would be drawn. Verified on Blender 5.3 → Godot 4.7. |
| Every visible asset must have collision | Every asset is audited; tiny or overhead details may be marked `visual_only`, decorative pieces `no_collision` | Collision on a floor-level necklace or ceiling cables would create the "invisible obstacles" the brief also forbids. Each exception is explicit and audited. |
| Ambient occlusion maps | AO, roughness and metallic are packed into one ORM texture | Godot's native layout; one texture instead of three. |
| Create LODs where useful | Godot generates LODs on import; hand-made LODs only if profiling shows a need | Avoids duplicate work. |
| Pivot at bottom-centre for doors | Doors, gates and lids pivot on the hinge axis | Required for the Door system to swing them correctly. |
| Floor height 3 m | 3.0 m floor-to-floor = 2.8 m clear + 0.2 m slab | Stacked storeys need the slab inside the 3 m; matches the stairs (15 × 0.2 m). |
| PBR textures | CC0 Poly Haven sets (approved), shared library materials in Godot | Consistent look, commercially safe, one place to tune. |

## Brief

You are responsible for creating production-ready 3D assets for The Last Tenant, a first-person psychological horror game built in Godot 4.7.

Blender version: 5.3 · Engine: Godot 4.7 · Export: GLB (glTF 2.0) · Scale: 1 Blender unit = 1 metre.

### 1. Non-negotiable project constraints
- Follow the existing greybox dimensions exactly: floor height 3 m, wall thickness 0.2 m, door opening 1 × 2.1 m, staircase 15 steps × 0.2 m.
- Use modular, reusable architecture. Apply transforms before exporting. Use meaningful object names.
- Preserve existing project files and scenes.
- Never modify existing player controllers, interaction scripts or story systems without explicit approval.

### 2. Visual direction
Realistic, slightly neglected Indian residential architecture: aged painted plaster, damp concrete, rusted iron, old varnished wood, dusty glass, worn floor tiles, water stains and peeling paint. Avoid excessive destruction: an old residential building, not a ruin.

### 3. Modeling workflow (collections)
- Architecture/: Walls, Floors, Ceilings, Doors, Windows, Pillars, Staircases, Railings
- Environment/: Lobby, Corridor, Apartment_307, Basement, Generator_Room
- Props/: Security_Desk, Security_Chair, TV (CRT, haunted), Necklace, Generator_Key, Bed, Wardrobe, Electrical_Panel, Generator

### 4. Collision requirements
Every visible asset must have collision geometry, matching the visible geometry within 1 cm. Simplified collision meshes where appropriate, provided the silhouette remains accurate. Name collision objects with the suffix _COL. No gaps, floating surfaces or invisible obstacles. The staircase keeps the approved smooth-ramp collision approach.

### 5. Materials and optimization
Principled BSDF and PBR textures (base colour, roughness, metallic, normal, AO where appropriate). Avoid unnecessary polygons: detailed hero props, simplified background assets. LODs where they materially improve performance.

### 6. Export requirements
GLB per asset or logical pack, preserving scale, origin/pivot, material assignments, object names, collision meshes and Godot orientation. No temporary cameras, lights or helpers unless required.

### 7. Execution order
1. Modular architecture kit · 2. Staircase and landings · 3. Lobby and security desk · 4. Third-floor corridor · 5. Apartment 307 · 6. Basement environment · 7. Generator room · 8. Hero props · 9. Collision audit · 10. Godot integration test.

### 8. How to work
Before modeling an asset: inspect the existing project and greybox; confirm dimensions; explain the proposed structure; create it; verify scale, pivot, materials and collision; export; confirm it imports correctly into Godot. Do not build the entire building as one giant mesh. The greybox is the source of truth: art adapts to the greybox, never the other way around.
