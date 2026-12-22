"""Writes the people's asset specs (tests/specs/people_*.json) from their
.blend files (MetaHuman rebuild, 12 Dec 2026): objects, materials, rest-pose
bounds and triangle budgets measured as tools/blender/validate_assets.py
checks them. Run after a people build:

    blender --background --factory-startup --python tools/blender/write_people_specs.py -- protagonist maya occupant tall_figure

The comments say what each character is; the budgets are the measured
triangles plus a margin of 10%.
"""
import json
import pathlib
import sys

import bpy
from mathutils import Vector

ROOT = pathlib.Path(__file__).resolve().parents[2]
SPECS = ROOT / "tests" / "specs"

PEOPLE = {
    "protagonist": {
        "blend": "art_source/blender/people/protagonist.blend",
        "glb_dir": "res://assets/models/people/protagonist",
        "pieces": {"Protagonist": "Protagonist_", "Protagonist_Arm": "Protagonist_Arm"},
        "max_edge_m": {"Protagonist_Body": 0.03, "Protagonist_Jacket": 0.06, "Protagonist_Trousers": 0.05,
                       "Protagonist_Shirt": 0.05, "Protagonist_Shoes": 0.06, "Protagonist_Arm": 0.03},
        "comment": "The investigator, recast for the Japanese conversion (approved 13 Dec 2026; brief 6.1): a Japanese paranormal YouTuber in his mid-to-late twenties, a MetaHuman (tools/unreal/build_characters.py: the preset Kelvin with a fifth of Bo; tools/blender/build_protagonist.py dresses, animates and exports him). MetaHuman's 4K skin, dark eyes, teeth, lashes, hair and brows as groom cards fitted to his head. His clothes made on his body (tools/blender/mh_clothes.py): a dark rain jacket (zip, pocket flaps, a stand-up collar, elastic cuffs), the hem of a slate shirt under it, charcoal cotton trousers with cargo pockets, grey trainers (he stands 1.6 cm up on their soles), a compact camera sling. Skinned on Protagonist_Rig with Idle and Walk (MetaHuman's motion capture), Bowed, Film, FilmWalk, Sit, SitBowed; CamcorderSocket on hand_r (the grip solved, tools/blender/camcorder_grip.py). Protagonist_Arm: his right forearm and hand alone, gripping the camcorder, in its own frame; Protagonist_Arm_Strap the hand strap. Bounds in MetaHuman's rest pose (an A-pose). Seen on the TV's feed and as his own hand: no collision. Organic, so 1 cm tolerance.",
    },
    "maya": {
        "blend": "art_source/blender/people/maya.blend",
        "glb_dir": "res://assets/models/people/maya",
        "pieces": {"Maya_Ghost": "Maya_"},
        # Her skirt's rings are 5.2 cm apart by design, its flare at the hip 6.1 cm.
        "max_edge_m": {"Maya_Body": 0.03, "Maya_Dress": 0.07, "Maya_Cardigan": 0.06, "Maya_Hair": 0.125},
        "comment": "Kuroda Maya, recast for the Japanese conversion (approved 13 Dec 2026; brief 6.2, decision D7): a Japanese former tenant, a MetaHuman (tools/unreal/build_characters.py: the preset Aera with a fifth of Tuya; tools/blender/build_maya.py). Long, loose, straight black hair drawn out to mid-back (tools/blender/mh_hair.py). Her ghost's pallor and solid black, pupil-free eyes are the game's maya_* materials. Her clothes made on her body: Maya_Dress, a faded blouse and a long charcoal skirt in one garment (two materials split at her waist), and Maya_Cardigan over it, open down the front; bare feet. Shape keys Speak, Scream and Grin on her face and teeth; Tangled on the hair for the stair peek. Animations Idle, Walk, Run, Talk, Pounce (kept for old scenes), Warn (her right hand raised, palm out) and HeadRaise. Bounds in MetaHuman's rest pose. A ghost: no collision. Organic, so 1 cm tolerance.",
    },
    "occupant": {
        "blend": "art_source/blender/people/occupant.blend",
        "glb_dir": "res://assets/models/people/occupant",
        "pieces": {"Occupant": "Occupant_"},
        # A shell of a low-detail body (LOD1): the cardigan's hem crosses the crotch in 7.3 cm faces.
        "max_edge_m": {"Occupant_Body": 0.06, "Occupant_Cardigan": 0.08, "Occupant_Shirt": 0.06,
                       "Occupant_Slacks": 0.06},
        "comment": "The Occupant, on a MetaHuman (tools/blender/build_occupant.py): a starved, too-tall body (the preset Walter at the body constraints' extremes), no hair, no face (smoothed flat), dressed in a resident's clothes it copies (a cardigan open over a pale shirt, slacks), a little wrong (the sleeves and legs too short; the Japanese conversion's brief 6.3; owner, 13 Dec 2026: the bare figure read as a mannequin). Its skin is assets/shaders/occupant.gdshader (near black, its edge crawling); its clothes real cloth soaked near black (occupant_cardigan, occupant_slacks). Skinned on Occupant_Rig with Idle (lurking on its good leg) and Walk (its limp: the stiff right leg dragged), keyed from paths by tools/blender/mh_gait.py, Run (MetaHuman's motion capture, held stiff), Pounce and Mannequin (a shop mannequin's stance, held: props/mannequin). Bounds in MetaHuman's rest pose. A ghost: no collision. Organic, so 1 cm tolerance.",
    },
    "tall_figure": {
        "blend": "art_source/blender/people/tall_figure.blend",
        "glb_dir": "res://assets/models/people/tall_figure",
        "pieces": {"Tall_Figure": "Tall_Figure_"},
        "max_edge_m": {"Tall_Figure_Body": 0.07, "Tall_Figure_Head": 0.05},
        "comment": "Scene 12's tall figure, rebuilt from scratch on a MetaHuman (owner, 12 Dec 2026; tools/blender/build_tall_figure.py): the Occupant's starved body thinned further and drawn to 2.34 m, an egg where the head should be (Tall_Figure_Head, on the head bone), no face. Our own figure, nothing borrowed (no suit, no tie). Drawn near black by props/occupant/occupant.gd. Skinned on Tall_Figure_Rig with Idle and Walk (MetaHuman's motion capture, stooped, the head tipped). Bounds in MetaHuman's rest pose. A ghost: no collision. Organic, so 1 cm tolerance.",
    },
}


def measure(objs) -> tuple[list, list, int, list]:
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    tris = 0
    mats = []
    for o in objs:
        if o.type != "MESH":
            continue
        for v in o.data.vertices:
            lo = Vector(map(min, lo, v.co))
            hi = Vector(map(max, hi, v.co))
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        for s in o.material_slots:
            if s.material and s.material.name not in mats:
                mats.append(s.material.name)
    return [round(c, 4) for c in lo], [round(c, 4) for c in hi], tris, mats


def write(key: str) -> None:
    spec = PEOPLE[key]
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / spec["blend"]))
    pieces = {}
    names = [o.name for o in bpy.data.objects]
    claimed = set()
    for piece, prefix in sorted(spec["pieces"].items(), key=lambda kv: -len(kv[1])):
        objs = [o for o in bpy.data.objects if o.name.startswith(prefix) and o.name not in claimed]
        if piece == "Protagonist":
            objs = [o for o in objs if not o.name.startswith("Protagonist_Arm")]
            objs += [o for o in bpy.data.objects if o.name == "CamcorderSocket"]
        claimed |= {o.name for o in objs}
        lo, hi, tris, mats = measure(objs)
        pieces[piece] = {
            "objects": [o.name for o in sorted(objs, key=lambda o: (o.type != "ARMATURE", o.name))],
            "bounds": [lo, hi], "collision": "NONE", "materials": mats,
            "max_tris": int(tris * 1.1 / 1000 + 1) * 1000, "tolerance_m": 0.01,
        }
        # The longest edge a mesh may have (validate_assets.py): a design
        # limit, not measured; a stretched face (his cuff's fin, 13 Dec
        # 2026) is far over it.
        limits = {o.name: spec["max_edge_m"][o.name] for o in objs if o.name in spec.get("max_edge_m", {})}
        if limits:
            pieces[piece]["max_edge_m"] = limits
        print(f"  {piece}: {len(objs)} objects, {tris} tris, bounds {lo}..{hi}")
    left = [n for n in names if n not in claimed]
    if left:
        print(f"  NOT IN ANY PIECE: {left}")
    out = {"_comment": spec["comment"], "blend": spec["blend"], "glb_dir": spec["glb_dir"],
           "material_library": "assets/materials/kit", "tolerance_m": 0.0005, "collision_tolerance_m": 0.01,
           "pieces": dict(sorted(pieces.items()))}
    path = SPECS / f"people_{key}.json"
    path.write_text(json.dumps(out, indent="\t") + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {path}")


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(PEOPLE)
    for key in args:
        write(key)


main()
