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
        "max_edge_m": {"Protagonist_Body": 0.03, "Protagonist_Jacket": 0.06, "Protagonist_Jeans": 0.05,
                       "Protagonist_Shoes": 0.06, "Protagonist_Arm": 0.03},
        "comment": "The investigator, rebuilt from scratch as a MetaHuman (owner, 12 Dec 2026: 'build the characters from scratch ... as realistic as possible'; tools/unreal/build_characters.py makes him in MetaHuman Creator, tools/blender/build_protagonist.py dresses, animates and exports him). An Indian man in his late twenties (the preset Mateo, a quarter of Dominic): MetaHuman's 4K skin with baked stubble, brows and scalp shadow, dark brown eyes, teeth, lashes, hair and brows as groom cards fitted to his head. His clothes made on his body (tools/blender/mh_clothes.py): a dark navy rain jacket (zip, pocket flaps, a stand-up collar, elastic cuffs), dark jeans, grey trainers (he stands 1.6 cm up on their soles), an olive crossbody bag. Skinned on Protagonist_Rig (MetaHuman's 341-bone body and the two eyes) with Idle and Walk (MetaHuman's motion capture), Bowed, Film, FilmWalk, Sit, SitBowed; CamcorderSocket on hand_r, where he holds the camcorder (the grip solved, tools/blender/camcorder_grip.py). Protagonist_Arm: his right forearm and hand alone, gripping the camcorder, in its own frame (player/camcorder/camcorder.tscn); Protagonist_Arm_Strap the hand strap over the back of his hand. Bounds in MetaHuman's rest pose (an A-pose). Seen only on tapes, the TV's feed and as his own hand: no collision. Organic, so 1 cm tolerance.",
    },
    "maya": {
        "blend": "art_source/blender/people/maya.blend",
        "glb_dir": "res://assets/models/people/maya",
        "pieces": {"Maya_Ghost": "Maya_"},
        "max_edge_m": {"Maya_Body": 0.03},
        "comment": "Maya Sen, rebuilt from scratch as a MetaHuman (owner, 12 Dec 2026; tools/unreal/build_characters.py, tools/blender/build_maya.py): the preset Sunita with a little of Etta; long, loose, straight black hair (groom cards); her ghost (pale skin, milky eyes: the game's maya_* materials) and herself alive in her last recording (maya_alive_*, props/people/maya_recorded.gd) are the one model. A plain off-white salwar kameez made on her body (tools/blender/mh_clothes.py): the kameez straight-cut to below the knee, slit at the sides, three-quarter sleeves; the salwar loose, gathered at the ankles; bare feet. Shape keys Speak and Scream on her face and teeth. Animations Idle, Walk, Run (MetaHuman's motion capture, her head hung), Talk (upright, for her tape) and Pounce. Bounds in MetaHuman's rest pose. A ghost: no collision. Organic, so 1 cm tolerance.",
    },
    "occupant": {
        "blend": "art_source/blender/people/occupant.blend",
        "glb_dir": "res://assets/models/people/occupant",
        "pieces": {"Occupant": "Occupant_"},
        "max_edge_m": {"Occupant_Body": 0.06},
        "comment": "The Occupant, rebuilt from scratch on a MetaHuman (owner, 12 Dec 2026; tools/blender/build_occupant.py): a starved, too-tall body (the preset Walter at the body constraints' extremes), no clothes, no hair, no face (the mouth's inside cut away, the face smoothed flat). Drawn in the game by assets/shaders/occupant.gdshader (near black, its edge crawling), not by a texture (flat black: owner, 11 Dec 2026). Skinned on Occupant_Rig with Idle, Walk, Run (MetaHuman's motion capture, held stiff) and Pounce. Bounds in MetaHuman's rest pose. A ghost: no collision. Organic, so 1 cm tolerance.",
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
