# Art and audio for the Steam build

## Environment art

- Prefer CC0 models and texture sets from the original publisher. Check the individual asset's license before import. Record the author, source page, license, edits and required notices alongside the asset. Keep proof of the license. Avoid unclear, noncommercial and editorial-only sources.
- Reuse the [texture library](../assets/textures/CREDITS.md) where it fits. For custom props, add real surface detail at consistent scale. Use UVs or world-space projection, check normal and packed ORM maps, bevel visible edges and smooth curved surfaces. Check the silhouette and highlights from player height with the flashlight and in ambient light.
- The Matsubara fittings use [Dark Wood](https://polyhaven.com/a/dark_wood), [Green Metal Rust](https://polyhaven.com/a/green_metal_rust) and [Rough Linen](https://polyhaven.com/a/rough_linen) from [Poly Haven under CC0](https://polyhaven.com/license). The curtains layer the linen scan under a custom dyed motif.

- The [gas stove](../tools/blender/build_props_kit.py) and [slippers, lamp guards and crows](../tools/blender/build_matsubara_details.py) are original Blender meshes. They reuse the project's texture library, including worn painted metal for the stove and a darkened denim weave for the crow plumage. The window shadow uses the existing Maya rig and a curtain shader.
- The [diesel set and plinth](../tools/blender/build_diesel.py) are original Blender meshes with existing worn paint, rusted iron, galvanised metal and concrete maps. The control legends use the bundled Noto Sans JP font.
- The [delivery van and bicycle fittings](../tools/blender/build_kei.py) are original models. The vehicle shaders use the existing worn metal scan. Shop and plate lettering use the bundled Japanese font.
- The indoor wear uses the existing mossy concrete, plaster and linen scans. Window creepers, loose paint chips and dried leaves are original geometry generated in [window_decay.gd](../levels/part1/matsubara/window_decay.gd).

## Music

The three instrumentals in `assets/audio/music` were generated for this project with OpenAI Sound. Keep generated content separate from the CC0 inventory when preparing release documentation.

| File | Use | Edit |
| --- | --- | --- |
| menu.ogg | Title screen with rain | 42 s loop with a 2 s crossfade |
| pursuit.ogg | Flight from 407 and basement pursuit | 35.5 s loop with a 0.5 s crossfade |
| fright.ogg | Sighting | 7.5 s one-shot with a tail fade |

Each cue is normalized and encoded as 48 kHz stereo Vorbis. All three use the player's Music setting.
