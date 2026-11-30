# Art direction (environment)

Agreed 2026-11-30 (with ChatGPT design input). Visual reference sheet:
`art_source/reference/blender_asset_guide_v1.png`. The reference images are
AI-generated mood targets, not exact layouts or model specs.

## Identity

- Realistic, old **Indian urban residential** apartment building: lived-in and
  neglected, not an abandoned mansion.
- Aged plaster, faded paint, damp patches, rusty metal, old wood.
- Practical lighting only: fluorescent tubes, weak warm bulbs, phone flashlight.
- Dark and cinematic, but the geometry stays readable.
- Realistic proportions and believable construction.

## Dimensions: the greybox is the source of truth

Art never changes these to fit a model; models are built to them.

| Element | Value | Status |
|---|---|---|
| Floor-to-floor height | 3.0 m | Locked |
| Wall thickness | 0.2 m | Locked |
| Door opening | 1.0 × 2.1 m | Locked |
| Stair rise | 0.2 m (15 steps per floor) | Locked |
| Stair tread (run) | 0.333 m | Locked (kept the greybox value) |
| Stair width | **1.4 m** | Locked 2026-11-30 (was 2.0 m in the Phase 0 sandbox) |
| Corridor width | **1.6 m** | Locked 2026-11-30 (was 2.0 m in the Phase 0 sandbox) |
| Window (typical) | 1.2 × 1.2 m | From guide |
| Bed | 1.4–1.6 × 2.0 m | From guide |
| Small table | 1.0 × 0.6 × 0.75 m | From guide |
| Security desk | 1.4 × 0.7 × 0.75 m | From guide |
| Generator (main unit) | ~2.5 × 1.2 × 1.6 m | From guide |

## Asset rules

- Modular kit on a 1 m grid. Pivot: bottom corner for modular architecture,
  bottom-centre for static props, **on the hinge axis for anything that rotates
  (doors, gates, lids)**.
- Triangle budgets: major props 5k–15k, medium 2k–5k, small 500–2k (hero
  close-up items such as the necklace may go higher; they're inspected up close).
- Textures: 2K PBR. Godot packs AO/roughness/metallic into one ORM texture on import.
- LODs: Godot generates mesh LODs automatically on import, so don't hand-author
  LOD0–2 unless an asset needs it.
- Reusable materials (concrete, painted plaster, rusted metal, old wood) plus
  decals for stains/damp, so wear doesn't need unique textures per asset.
- Collision follows `CLAUDE.md` → "Collision must match the visuals".
- Delivered in packs: Corridor, Stairwell, Lobby, Apartment 307, Basement/Generator, Key props.

## Open story/canon flags raised by the reference sheet

- Necklace image shows a heart pendant engraved "P & S 14.02.22". The engraving
  is still TBD in the GDD, and "S" would name the protagonist's initial. **Not canon until decided.**
- Bedroom caption says "necklace on bed"; GDD/script say *beside the bed,
  partly underneath it*. Script wins unless changed.
- "Indian urban residential" answers part of the GDD's open question on
  location/cultural setting; the city and building name are still open.
