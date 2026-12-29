"""Download the project's CC0 PBR texture sets from Poly Haven.

Usage (from the project root):
    python tools/textures/fetch_polyhaven.py

Each entry maps our material name -> Poly Haven asset id. Files land in
assets/textures/<name>/ as:
    <name>_albedo.jpg   base colour
    <name>_normal.jpg   normal map, OpenGL convention (what Godot expects)
    <name>_orm.jpg      packed R=ambient occlusion, G=roughness, B=metallic
                        (Poly Haven's "arm" map == Godot's ORM layout)

All Poly Haven assets are CC0 (public domain): free for commercial use, no
attribution required. We still record the source in assets/textures/CREDITS.md.
Existing files are skipped, so re-running only fetches what's missing.
"""
import json
import pathlib
import sys
import urllib.request

RESOLUTION = "2k"

# material name -> (Poly Haven id, albedo tint RGB, world-triplanar?[, reuse folder])
#  - world-triplanar: architecture surfaces; the texture is projected in world
#    space so it flows across modular pieces with no seams.
#  - otherwise: the mesh's own UVs (Blender kit UVs are in metres).
# Texture repeat = the texture's real-world size from Poly Haven (≈2 m each).
#  - reuse folder: a tinted variant of a set we already have (no download),
#    e.g. the kerb paint stripes reuse the concrete texture.
TEXTURES = {
    "plaster_painted": ("painted_plaster_wall", (0.93, 0.89, 0.80), True),   # faded cream distemper
    "plaster_dado_teal": ("blue_plaster_weathered", (1.0, 1.0, 1.0), True),
    "floor_tiles_beige": ("interior_tiles", (1.0, 1.0, 1.0), True),
    "ceiling_plaster": ("white_stucco", (0.92, 0.91, 0.88), True),
    "concrete_rough": ("chipped_concrete", (1.0, 1.0, 1.0), True),
    "wood_dark_varnished": ("dark_wood", (0.85, 0.80, 0.75), False),
    # Flat doors on the run-down floors: dark paint flaking off old wood.
    "wood_paint_peeling": ("wood_peeling_paint_weathered", (1.0, 1.0, 1.0), False),
    "iron_painted_rusty": ("rusty_metal_04", (1.0, 1.0, 1.0), False),
    # Street kit (Scene 0)
    "road_asphalt": ("asphalt_02", (0.92, 0.9, 0.88), True),                # worn, cracked
    "pavement_pavers": ("concrete_pavers", (0.95, 0.92, 0.88), True),        # I-shaped interlocking "paver blocks"
    "kerb_paint_yellow": ("chipped_concrete", (1.0, 0.82, 0.35), True, "concrete_rough"),
    "kerb_paint_black": ("chipped_concrete", (0.25, 0.25, 0.25), True, "concrete_rough"),
    # Facade kit: exterior cement plaster in the pastel colours of Indian
    # residential streets (tinted reuse of the painted plaster set).
    "plaster_ext_cream": ("painted_plaster_wall", (0.95, 0.86, 0.66), True, "plaster_painted"),
    "plaster_ext_pink": ("painted_plaster_wall", (0.93, 0.72, 0.66), True, "plaster_painted"),
    "plaster_ext_blue": ("painted_plaster_wall", (0.68, 0.80, 0.88), True, "plaster_painted"),
    "plaster_ext_mint": ("painted_plaster_wall", (0.74, 0.87, 0.74), True, "plaster_painted"),
    # Base finishes for the neighbours (so each building's wall reads
    # differently, not just in colour) and the zones of Maya's building.
    "plaster_smooth": ("plaster_grey_04", (1.0, 1.0, 1.0), True),          # smooth trowelled plaster
    "plaster_stucco": ("white_stucco_02", (1.0, 1.0, 1.0), True),          # sand-faced stucco
    "plaster_rough": ("white_plaster_rough_01", (1.0, 1.0, 1.0), True),    # rough-cast plaster
    "plaster_yellow": ("yellow_plaster", (1.0, 1.0, 1.0), True),           # yellow lime plaster
    "cement_scuffed": ("scuffed_cement", (1.0, 1.0, 1.0), True),           # raw, never-painted cement
    "brick_red": ("red_brick", (1.0, 1.0, 1.0), True),                     # exposed brick, never plastered
    "plaster_cement_raw": ("grey_plaster_02", (1.0, 1.0, 1.0), True),      # basement: bare cement plaster
    # Cast concrete, rain-stained (no panel joints or tie holes in a grid, so
    # it reads on a 1.6 m ledge): the sunshades and sills (concrete_chajja).
    "concrete_stained": ("concrete_wall_006", (1.0, 1.0, 1.0), True),
    "stone_kota": ("granite_tile", (0.82, 0.9, 0.86), True),               # Kota-like stone slabs: stairs, plinths
    "floor_mosaic": ("marble_mosaic_tiles", (1.0, 1.0, 1.0), True),        # lobby: chip mosaic
    "floor_tiles_grey": ("granite_tile_03", (1.0, 1.0, 1.0), True),        # corridors: speckled grey tiles
    "floor_red_oxide": ("smooth_concrete_floor", (1.0, 1.0, 1.0), True),   # flat 307: red-oxide floor
    "concrete_floor_worn": ("concrete_floor_worn_001", (1.0, 1.0, 1.0), True),   # basement floor
    # Weathering layers for the weathered_plaster shader (see WEATHERED below):
    # brick and cement where the plaster has come away, and moss/algae.
    "plaster_damaged": ("damaged_plaster", (1.0, 1.0, 1.0), True),
    "moss_concrete": ("concrete_moss", (1.0, 1.0, 1.0), True),
    # Vehicle surface detail (mesh UVs, in metres): worn painted steel and
    # rexine (leatherette) seat / canopy covers.
    "metal_paint_worn": ("green_metal_rust", (1.0, 1.0, 1.0), False),
    "fabric_rexine": ("fabric_leather_02", (1.0, 1.0, 1.0), False),
    # Curtains drawn across Shanti Niwas's street windows at night
    # (tools/blender/build_window_kit.py): the cloths of ordinary homes, faded.
    "curtain_maroon": ("quatrefoil_jacquard_fabric", (0.8, 0.72, 0.7), False),
    "curtain_floral": ("floral_jacquard", (0.95, 0.92, 0.88), False),
    "curtain_blue": ("rough_linen", (0.85, 0.88, 0.9), False, "cloth_linen"),
    "curtain_cream": ("terlenka", (0.9, 0.86, 0.78), False),
    # The people's clothes (owner, 12 Dec 2026, the MetaHuman rebuild: "as
    # realistic as possible"): fabrics on the garments' metre UVs, tinted by
    # the people's materials (tools/godot/write_people_materials.py).
    "cloth_nylon": ("bi_stretch", (1.0, 1.0, 1.0), False),          # his rain jacket
    "cloth_denim": ("denim_fabric_06", (1.0, 1.0, 1.0), False),     # his jeans
    "cloth_leather": ("leather_white", (1.0, 1.0, 1.0), False),     # his trainers
    "cloth_linen": ("rough_linen", (1.0, 1.0, 1.0), False),         # Maya's kameez and salwar, his bag
}

# Painted vehicle panels: a flat paint colour over the worn-steel set's ORM
# (scratches, rust spots) and normal map, so one CC0 set serves every colour.
# Seats and canopies: the rexine set, darkened. name -> (folder, colour,
# use the folder's albedo texture?).
TINTED = {
    "vehicle_paint_red": ("metal_paint_worn", (0.45, 0.05, 0.04), False),
    "vehicle_paint_yellow": ("metal_paint_worn", (0.85, 0.64, 0.07), False),
    "vehicle_paint_green": ("metal_paint_worn", (0.12, 0.33, 0.14), False),
    "vehicle_paint_blue": ("metal_paint_worn", (0.13, 0.22, 0.42), False),
    "vehicle_seat_black": ("fabric_rexine", (0.16, 0.15, 0.15), True),
    "vehicle_paint_white": ("metal_paint_worn", (0.7, 0.7, 0.66), False),    # the toto's canopy roof
    # The lift (tools/blender/build_lift_kit.py): landing gates in worn
    # bottle-green paint, the car's gate in old aluminium paint, a car painted cream above its wood panelling, greasy
    # steel in the shaft (rails, ropes, the car's sling), a worn vinyl floor.
    "lift_gate_paint": ("metal_paint_worn", (0.07, 0.11, 0.09), False),
    "lift_gate_silver": ("metal_paint_worn", (0.42, 0.42, 0.4), False),
    "lift_paint_cream": ("metal_paint_worn", (0.52, 0.48, 0.39), False),
    "lift_steel_greasy": ("metal_paint_worn", (0.085, 0.085, 0.08), False),
    "lift_floor_vinyl": ("concrete_floor_worn", (0.62, 0.64, 0.58), True),
}

# Monsoon-weathered plaster: ShaderMaterials using
# assets/shaders/weathered_plaster.gdshader (world-projected, procedural rain
# streaks, rising damp, moss, peeling; see the shader's header). Texture
# layers: plaster_painted (paint), plaster_damaged (exposed brick/cement),
# moss_concrete (moss), plus an optional "top" set for up-facing surfaces.
# name -> shader parameters ("top" names a texture folder).
BUILDING_ENVELOPE = ((-2.0, -3.4, -5.533), (27.2, 15.0, 8.4))   # Maya's building, world space
MAYA = {"paint_color": (0.78, 0.66, 0.45), "envelope": BUILDING_ENVELOPE}   # same outside on every zone
FLOOR = {**MAYA, "dado_enabled": False}
FLOOD_CONCRETE = {
    "plaster": "concrete_stained", "storey_height": 4.0, "normal_strength": 1.3,
    "interior_color": (1.36, 1.44, 1.51), "dado_enabled": False, "interior_damp": 1.0,
    "interior_peel": 0.2, "under_mix": 0.58, "under_relief": 0.72, "interior_grime": 0.46,
    "interior_streaks": 1.0, "streak_length": 3.2, "mould": 0.58, "seepage": 0.92, "flood_depth": 0.30,
}
WEATHERED = {
    # Maya's building (tools/greybox/gen_building.py): faded ochre outside;
    # inside, each zone has its own finish. A box's material covers all its
    # faces, so walls between two zones are split into two layers.
    # Corridors: pale green distemper with a teal oil-paint dado, grey tiles.
    "building_wall": {**MAYA},
    # ...on the ground floor. The corridors above are painted floor by floor,
    # each after the owner's reference picture for that floor (2 Dec 2026).
    # Same textures, different paint and wear; only inside parameters, so the
    # outside of these walls is the same faded ochre as everywhere else.
    #   1st  warm yellow distemper in good repair, a brown skirting
    #   2nd  dirty cream over a tall teal dado: damp, seepage, water runs
    #   3rd  a dull grey-green gone dark with grime, a brown-black dado
    #   4th  (behind the grill gate) blue paint coming off in sheets
    # Matsubara Heights (the Japanese conversion, M5): nicotine cream and
    # green-grey, the paints of a Showa-era block; the saffron, teal, blue and
    # maroon of the old setting are gone. Only the colours changed.
    "corridor_wall_1": {**MAYA, "interior_color": (0.68, 0.78, 0.85), "dado_color": (0.24, 0.28, 0.25),
                        "dado_height": 0.12, "interior_damp": 0.2, "seepage": 0.25, "interior_peel": 0.0,
                        "interior_grime": 0.2},
    "corridor_wall_2": {**MAYA, "interior_color": (0.74, 0.79, 0.72), "dado_color": (0.32, 0.4, 0.36),
                        "dado_height": 1.3, "interior_damp": 1.0, "upper_damp": 1.0, "seepage": 1.0,
                        "interior_streaks": 1.0, "mould": 0.9, "interior_peel": 0.14, "interior_grime": 0.55},
    "corridor_wall_3": {**MAYA, "interior_color": (0.5, 0.53, 0.47), "dado_color": (0.16, 0.17, 0.15),
                        "interior_damp": 0.7, "upper_damp": 0.7, "seepage": 0.8, "mould": 0.35,
                        "interior_peel": 0.16, "interior_grime": 0.85},
    "corridor_wall_4": {**MAYA, "interior_color": (0.63, 0.69, 0.65), "dado_enabled": False, "interior_damp": 0.9,
                        "upper_damp": 0.8, "seepage": 1.0, "interior_streaks": 0.5, "interior_peel": 0.7,
                        "interior_grime": 0.7},
    "corridor_floor": {**FLOOR, "top": "floor_tiles_grey"},
    # A corridor slab's top is its own floor, its underside the ceiling of the
    # floor below. 2nd floor (leaking plumbing): water standing on the tiles;
    # and the slab over it carries the worst of the seepage stains.
    "corridor_floor_2": {**FLOOR, "top": "floor_tiles_grey", "puddles": 0.8},
    "corridor_floor_3": {**FLOOR, "top": "floor_tiles_grey", "seepage": 1.0},
    "building_floor": {**FLOOR, "top": "floor_tiles_beige"},   # the other flats
    "building_ceiling": {**MAYA, "top": "concrete_rough", "top_color": (0.8, 0.8, 0.78)},
    # Stairwell: limewashed walls (no dado: it would cut across the flights),
    # grimier, and Kota-stone treads, risers and landings.
    "stair_wall": {**MAYA, "interior_color": (0.88, 0.87, 0.8), "dado_enabled": False, "grime_strength": 0.5,
                   "interior_damp": 0.45, "seepage": 0.8},
    "stair_stone": {**FLOOR, "top": "stone_kota", "top_color": (0.95, 1.0, 0.96), "top_on_vertical": True,
                    "interior_color": (0.88, 0.87, 0.8)},
    # Lobby: cream walls with a red-oxide dado, chip-mosaic floor.
    "lobby_wall": {**MAYA, "interior_color": (0.88, 0.84, 0.7), "dado_color": (0.22, 0.27, 0.24), "dado_height": 1.2},
    # Flat 307: pale blue distemper, damp coming through, red-oxide floor.
    "flat_wall": {**MAYA, "interior_color": (0.8, 0.87, 0.9), "dado_enabled": False, "interior_damp": 0.75,
                  "seepage": 0.85},
    "flat_floor": {**FLOOR, "top": "floor_red_oxide", "seepage": 0.85},
    # Optional flats (gen_building.OPTIONAL_FLATS). Inside settings only, so
    # the facade behind each room keeps the building's outside.
    # 103: rose distemper gone patchy with damp, beige floor tiles.
    "flat103_wall": {**MAYA, "interior_color": (0.92, 0.74, 0.68), "dado_enabled": False, "interior_damp": 0.6,
                     "upper_damp": 0.6, "seepage": 0.7, "interior_peel": 0.12, "interior_grime": 0.45},
    "flat103_floor": {**FLOOR, "top": "floor_tiles_beige", "seepage": 0.7},
    # 203, over it: pista-green distemper, wet through. Water comes through
    # the ceiling and runs down the walls, mould at the skirting and along
    # the ceiling line, water standing on the same beige tiles. Little peel:
    # the damp is the subject, not holes in the plaster. Its slab is 103's
    # ceiling too, so 103 is stained from above.
    "flat203_wall": {**MAYA, "interior_color": (0.76, 0.86, 0.7), "dado_enabled": False, "interior_damp": 1.0,
                     "upper_damp": 1.0, "seepage": 1.0, "interior_streaks": 0.9, "mould": 0.8,
                     "interior_peel": 0.12, "interior_grime": 0.55},
    "flat203_floor": {**FLOOR, "top": "floor_tiles_beige", "puddles": 0.9, "seepage": 1.0},
    # 303, over that: lilac distemper, damp from the top down (the roof is
    # two slabs away), the same beige tiles with water lying on them. That
    # water is what comes through 203's ceiling: this slab is 203's ceiling,
    # and it keeps the seepage 203's own finish gave it.
    "flat303_wall": {**MAYA, "interior_color": (0.78, 0.74, 0.88), "dado_enabled": False, "interior_damp": 0.7,
                     "upper_damp": 0.7, "seepage": 0.9, "interior_streaks": 0.35, "mould": 0.3,
                     "interior_peel": 0.1, "interior_grime": 0.6},
    "flat303_floor": {**FLOOR, "top": "floor_tiles_beige", "puddles": 0.5, "seepage": 1.0},
    # 305, beside 307: the one flat somebody still looked after. Fresh
    # whitewash, hardly a mark on it, and a swept chip-mosaic floor.
    "flat305_wall": {**MAYA, "interior_color": (0.93, 0.92, 0.86), "dado_enabled": False, "interior_damp": 0.15,
                     "upper_damp": 0.2, "seepage": 0.2, "interior_peel": 0.0, "interior_grime": 0.12},
    "flat305_floor": {**FLOOR, "top": "floor_mosaic", "seepage": 0.2},
    # Basement: bare grey cement, soaked; worn concrete floor.
    "basement_wall": {**MAYA, "plaster": "plaster_cement_raw", "interior_color": (0.74, 0.74, 0.72),
                      "dado_enabled": False, "interior_damp": 1.0, "seepage": 0.9, "interior_peel": 0.0},
    # The flood floor is at -4, not the hall's -3: no false storey seam above the water.
    # Lift the dark brown scan to the cool, pale cement of the stair approach.
    "flood_concrete": FLOOD_CONCRETE,
    "flood_column": {**FLOOD_CONCRETE, "warning_band": True},
    "basement_floor": {**FLOOR, "top": "concrete_floor_worn", "top_color": (0.85, 0.85, 0.83)},
    "yard_concrete": {"all_exterior": True, "top": "concrete_rough", "top_color": (0.85, 0.83, 0.8)},
    # Compound walls (building yard, neighbours' walls, gate pillars): 2 m
    # high, so one streak line along the coping.
    "compound_wall": {"paint_color": (0.84, 0.8, 0.7), "all_exterior": True, "storey_height": 2.0,
                      "damp_height": 0.8, "top": "concrete_rough",
                      "top_color": (0.75, 0.74, 0.7)},
    # Neighbours' finishes (facade kit + street blocks): each is a different
    # wall texture, not just a colour. Pastel paint on four kinds of plaster,
    # yellow lime plaster, raw cement and exposed brick (nothing to peel on
    # the last two). Some have a stone plinth.
    "plaster_ext_cream": {"paint_color": (0.93, 0.91, 0.83), "all_exterior": True},
    "plaster_ext_pink": {"plaster": "plaster_smooth", "paint_color": (0.79, 0.74, 0.68), "all_exterior": True},
    "plaster_ext_blue": {"plaster": "plaster_stucco", "paint_color": (0.5, 0.59, 0.64), "all_exterior": True},
    "plaster_ext_mint": {"plaster": "plaster_rough", "paint_color": (0.68, 0.72, 0.67), "all_exterior": True,
                         "plinth": "stone_kota", "plinth_height": 0.9, "plinth_color": (0.5, 0.52, 0.5)},
    "plaster_ext_ochre": {"plaster": "plaster_yellow", "paint_color": (0.74, 0.78, 0.8), "all_exterior": True,
                          "plinth": "stone_kota", "plinth_height": 0.6, "plinth_color": (0.62, 0.6, 0.56)},
    "plaster_ext_cement": {"plaster": "cement_scuffed", "paint_color": (0.8, 0.8, 0.78), "all_exterior": True,
                           "peel_amount": 0.0, "streak_strength": 1.0, "grime_strength": 0.45},
    "plaster_ext_brick": {"plaster": "brick_red", "paint_color": (0.92, 0.86, 0.82), "all_exterior": True,
                          "peel_amount": 0.0, "streak_strength": 0.75, "moss_strength": 0.95,
                          "top": "concrete_rough", "top_color": (0.78, 0.76, 0.72)},   # concrete ledges
    # Sunshades (chajjas) and window sills, on every building (owner, 5 Dec
    # 2026: "the sunshades cannot have the same texture right over the
    # windows"): bare cast concrete, not the wall's plaster and paint. Rain-
    # stained and dark with the monsoon's grime, algae and moss on the tops.
    # [PROPOSED]
    "concrete_chajja": {"plaster": "concrete_stained", "paint_color": (1.0, 0.98, 0.94), "all_exterior": True,
                        "peel_amount": 0.0, "streak_strength": 1.0, "grime_strength": 0.55, "moss_strength": 0.9,
                        "top": "concrete_stained", "top_color": (0.85, 0.85, 0.82)},
}
SHADER = "res://assets/shaders/weathered_plaster.gdshader"
# Sets with a grid (brick courses, floor tiles, stone slabs) can't be hex-tiled
# (it breaks the grid); the shader hex-tiles everything else so it never repeats.
GRID_PATTERN = {"brick_red", "stone_kota", "floor_mosaic", "floor_tiles_grey", "floor_tiles_beige"}
MATERIALS_OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "materials" / "kit"

MAPS = {  # our suffix -> Poly Haven map key
    "albedo": "Diffuse",
    "normal": "nor_gl",
    "orm": "arm",
}

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures"
HEADERS = {"User-Agent": "asset-fetch"}


def fetch_json(url: str) -> dict:
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        return json.load(r)


def download(url: str, dest: pathlib.Path) -> None:
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS)) as r:
        dest.write_bytes(r.read())


# Outdoor ground after the evening's rain (owner, 4 Dec 2026: "enhance the
# graphics for the outside environment and make the vibe more spooky"):
# ShaderMaterials using assets/shaders/wet_ground.gdshader, which is the same
# world-projected set as the plain material, darkened and glossy with wet,
# with water standing in the low places (see the shader's header). They
# replace these sets' ORMMaterial3D. name -> shader parameters. rain_ripples:
# the drizzle rings the pools (owner, 5 Dec 2026: "rainy or rather drizzles").
WET_SHADER = "res://assets/shaders/wet_ground.gdshader"
WET = {
    # The roads: soaked, pools along their length that catch the lamps.
    "road_asphalt": {"dampness": 0.75, "puddles": 0.35, "puddle_frequency": 0.45, "puddle_seed": (0.0, 0.0), "rain_ripples": 0.85},
    # The paver blocks drain better: damp, a few small pools in the dips.
    "pavement_pavers": {"dampness": 0.55, "puddles": 0.25, "puddle_frequency": 0.5, "puddle_seed": (13.7, 5.1), "rain_ripples": 0.85},
}


def write_wet_material(name: str, tint: tuple, size_m: float, params: dict) -> None:
    """ShaderMaterial with the wet_ground shader (see WET)."""
    tex = f"res://assets/textures/{name}/{name}"
    lines = ['[gd_resource type="ShaderMaterial" format=3]', "",
             f'[ext_resource type="Shader" path="{WET_SHADER}" id="1_shader"]',
             f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="2_albedo"]',
             f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="3_orm"]',
             f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="4_normal"]', "", "[resource]",
             f'resource_name = "{name}"', 'shader = ExtResource("1_shader")',
             'shader_parameter/albedo_texture = ExtResource("2_albedo")',
             'shader_parameter/orm_texture = ExtResource("3_orm")',
             'shader_parameter/normal_texture = ExtResource("4_normal")',
             "shader_parameter/albedo_tint = Color(%g, %g, %g, 1)" % tint,
             f"shader_parameter/texture_scale = {round(1.0 / size_m, 4):g}"]
    for key, value in params.items():
        if isinstance(value, tuple):
            lines.append(f"shader_parameter/{key} = Vector2({value[0]:g}, {value[1]:g})")
        else:
            lines.append(f"shader_parameter/{key} = {value:g}")
    (MATERIALS_OUT / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def write_godot_material(name: str, tint: tuple, triplanar: bool, size_m: float, folder: str) -> None:
    """Writes assets/materials/kit/<name>.tres. The kit import plugin assigns
    it to any imported surface whose Blender material has the same name."""
    tex = f"res://assets/textures/{folder}/{folder}"
    scale = round(1.0 / size_m, 4)
    lines = [
        '[gd_resource type="ORMMaterial3D" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="1_albedo"]',
        f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="2_orm"]',
        f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="3_normal"]',
        "",
        "[resource]",
        f'resource_name = "{name}"',
        "albedo_color = Color(%g, %g, %g, 1)" % tint,
        'albedo_texture = ExtResource("1_albedo")',
        'orm_texture = ExtResource("2_orm")',
        "normal_enabled = true",
        'normal_texture = ExtResource("3_normal")',
        f"uv1_scale = Vector3({scale}, {scale}, {scale})",
    ]
    if triplanar:
        lines += ["uv1_triplanar = true", "uv1_world_triplanar = true"]
    MATERIALS_OUT.mkdir(parents=True, exist_ok=True)
    (MATERIALS_OUT / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def write_tinted_material(name: str, folder: str, colour: tuple, use_albedo: bool, size_m: float) -> None:
    """ORMMaterial3D: flat `colour` (or the folder's albedo x colour) over the
    folder's ORM and normal maps, on the mesh's own UVs (metres)."""
    tex = f"res://assets/textures/{folder}/{folder}"
    scale = round(1.0 / size_m, 4)
    lines = ['[gd_resource type="ORMMaterial3D" format=3]', ""]
    if use_albedo:
        lines.append(f'[ext_resource type="Texture2D" path="{tex}_albedo.jpg" id="1_albedo"]')
    lines += [f'[ext_resource type="Texture2D" path="{tex}_orm.jpg" id="2_orm"]',
              f'[ext_resource type="Texture2D" path="{tex}_normal.jpg" id="3_normal"]', "", "[resource]",
              f'resource_name = "{name}"', "albedo_color = Color(%g, %g, %g, 1)" % colour]
    if use_albedo:
        lines.append('albedo_texture = ExtResource("1_albedo")')
    lines += ['orm_texture = ExtResource("2_orm")', "normal_enabled = true", 'normal_texture = ExtResource("3_normal")',
              f"uv1_scale = Vector3({scale}, {scale}, {scale})"]
    (MATERIALS_OUT / f"{name}.tres").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


# Interior finishes age at different rates, leaving the upper landing most damaged.
NEGLECT = {
    "building_wall": 0.72,
    "building_ceiling": 0.56,
    "lobby_wall": 0.69,
    "stair_wall": 0.82,
    "basement_wall": 0.97,
    "flat_wall": 0.83,
    "flat103_wall": 0.77,
    "flat203_wall": 0.92,
    "flat303_wall": 0.86,
    "flat305_wall": 0.57,
    "corridor_wall_1": 0.56,
    "corridor_wall_2": 0.85,
    "corridor_wall_3": 0.92,
    "corridor_wall_4": 0.99,
    "flat_floor": 0.43,
    "building_floor": 0.38,
    "corridor_floor": 0.42,
    "corridor_floor_2": 0.51,
    "corridor_floor_3": 0.56,
    "basement_floor": 0.64,
    "flat103_floor": 0.45,
    "flat203_floor": 0.45,
    "flat303_floor": 0.45,
    "flat305_floor": 0.45
}


def write_weathered_material(name: str, params: dict, sizes: dict) -> None:
    """ShaderMaterial with the weathered_plaster shader (see WEATHERED)."""
    layers = {"plaster": params.get("plaster", "plaster_painted"), "under": "plaster_damaged",
              "moss": "moss_concrete"}
    for layer in ("top", "plinth"):
        if layer in params:
            layers[layer] = params[layer]
    maps = {"plaster": ("albedo", "orm", "normal"), "under": ("albedo", "normal"), "moss": ("albedo", "normal"),
            "top": ("albedo", "orm", "normal"), "plinth": ("albedo", "orm", "normal")}
    ext = [f'[ext_resource type="Shader" path="{SHADER}" id="1_shader"]']
    values = [f'resource_name = "{name}"', 'shader = ExtResource("1_shader")']
    for layer, folder in layers.items():
        for kind in maps[layer]:
            rid = f"{len(ext) + 1}_{layer}_{kind}"
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/textures/{folder}/{folder}_{kind}.jpg" '
                       f'id="{rid}"]')
            values.append(f'shader_parameter/{layer}_{kind} = ExtResource("{rid}")')
        values.append(f"shader_parameter/{layer}_size_m = {sizes[folder]:g}")
    if "top" in params:
        values.append("shader_parameter/use_top_texture = true")
        if params["top"] not in GRID_PATTERN:
            values.append("shader_parameter/top_stochastic = true")
    if layers["plaster"] in GRID_PATTERN:
        values.append("shader_parameter/plaster_stochastic = false")
    if name in NEGLECT:
        params = {**params, "neglect": NEGLECT[name]}
    for key, value in params.items():
        if key in layers:
            continue
        if key == "envelope":
            (x0, y0, z0), (x1, y1, z1) = value
            values.append(f"shader_parameter/envelope_min = Vector3({x0:g}, {y0:g}, {z0:g})")
            values.append(f"shader_parameter/envelope_max = Vector3({x1:g}, {y1:g}, {z1:g})")
        elif isinstance(value, bool):
            values.append(f"shader_parameter/{key} = {'true' if value else 'false'}")
        elif isinstance(value, tuple):
            values.append(f"shader_parameter/{key} = Color(%g, %g, %g, 1)" % value)
        else:
            values.append(f"shader_parameter/{key} = {value:g}")
    text = ('[gd_resource type="ShaderMaterial" format=3]\n\n' + "\n".join(ext) + "\n\n[resource]\n"
            + "\n".join(values))
    (MATERIALS_OUT / f"{name}.tres").write_text(text + "\n", encoding="utf-8", newline="\n")


# These maps are sampled by shaders, tinted finishes or the dressing kit.
# No imported mesh uses the plain material that would wrap each set.
LAYER_ONLY = {
    "brick_red", "cement_scuffed", "fabric_rexine", "floor_mosaic", "floor_red_oxide",
    "floor_tiles_grey", "moss_concrete", "plaster_cement_raw", "plaster_damaged",
    "plaster_rough", "plaster_smooth", "plaster_stucco", "plaster_yellow",
}


def main() -> int:
    credits = ["# Texture credits", "", "All textures are CC0 from [Poly Haven](https://polyhaven.com).", "",
               "| Material | Poly Haven asset |", "|---|---|"]
    failures = 0
    sizes = {}   # texture folder -> real-world size (m)
    for name, (asset_id, tint, triplanar, *reuse) in TEXTURES.items():
        info = fetch_json(f"https://api.polyhaven.com/info/{asset_id}")
        size_m = (info.get("dimensions") or [2000])[0] / 1000.0
        sizes.setdefault(reuse[0] if reuse else name, size_m)
        if name not in WEATHERED and name not in WET and name not in LAYER_ONLY:
            write_godot_material(name, tint, triplanar, size_m, reuse[0] if reuse else name)
        if reuse:
            credits.append(f"| `{name}` | [{asset_id}](https://polyhaven.com/a/{asset_id}) (tinted `{reuse[0]}`) |")
            continue
        folder = OUT / name
        folder.mkdir(parents=True, exist_ok=True)
        files = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
        for suffix, key in MAPS.items():
            if suffix == "orm" and name in {"moss_concrete", "plaster_damaged"}:
                continue  # Undercoat and moss only use albedo and normal maps.
            dest = folder / f"{name}_{suffix}.jpg"
            if dest.exists():
                continue
            try:
                url = files[key][RESOLUTION]["jpg"]["url"]
            except KeyError:
                print(f"  MISSING {asset_id}: {key} {RESOLUTION} jpg")
                failures += 1
                continue
            download(url, dest)
            print(f"  {dest.relative_to(ROOT)}  ({dest.stat().st_size // 1024} KB)")
        credits.append(f"| `{name}` | [{asset_id}](https://polyhaven.com/a/{asset_id}) |")
    for name, (folder, colour, use_albedo) in TINTED.items():
        write_tinted_material(name, folder, colour, use_albedo, sizes[folder])
    for name, params in WEATHERED.items():
        write_weathered_material(name, params, sizes)
    for name, params in WET.items():
        write_wet_material(name, TEXTURES[name][1], sizes[name], params)
    credits += ["", "Tinted over a set above: " + ", ".join(f"`{n}` ({f})" for n, (f, _, _) in TINTED.items()) + ".",
                "", "Weathered plaster (shader `assets/shaders/weathered_plaster.gdshader`; base plaster per material, "
                "default `plaster_painted`, plus `plaster_damaged`, `moss_concrete` and optional floor and plinth "
                "sets): " + ", ".join(f"`{n}`" for n in WEATHERED) + "."]
    # Hand-written sections after the generated part ("## People", "## Animals":
    # assets this script does not fetch) are kept as they are.
    credits_path = OUT / "CREDITS.md"
    kept = ""
    if credits_path.exists():
        existing = credits_path.read_text(encoding="utf-8")
        cut = existing.find("\n## ")
        kept = existing[cut:] if cut >= 0 else ""
    credits_path.write_text("\n".join(credits) + "\n" + kept, encoding="utf-8", newline="\n")
    return failures


if __name__ == "__main__":
    sys.exit(main())
