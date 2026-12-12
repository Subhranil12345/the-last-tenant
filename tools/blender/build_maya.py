"""Maya Sen (story bible v1.0 section 3: the last tenant; her ghost: long,
loose black hair, a plain off-white salwar kameez, pale skin; "physically
present, with believable weight and movement"), rebuilt from scratch as a
MetaHuman (owner, 12 Dec 2026: "build the characters from scratch I dont like
them make them as realistic as possible").

    python tools/unreal/ue.py tools/unreal/build_characters.py -- --only=Maya
    python tools/textures/make_people_maps.py maya
    blender --background --factory-startup --python tools/blender/build_maya.py [-- --preview]

Her face, skin, eyes, teeth, hair and brows are MetaHuman Creator's (the
preset Sunita, a little of Etta blended in; long straight loose hair). The
same model is her ghost (Maya_Ghost: pale, milky eyes; Godot's materials,
assets/materials/kit/maya_*) and herself alive in her own last recording
(props/people/maya_recorded.gd swaps in maya_alive_*). Her clothes are made
here on her body (tools/blender/mh_clothes.py, cut after a reference photo of
an everyday salwar kameez): the kameez straight-cut to below the knee, slit at
the sides from the hip, three-quarter sleeves, a round neck; the salwar loose
through the hip and thigh, gathered into cuffs at the ankles. Bare feet.

Shape keys on her face: "Speak" (the jaw a little open: Godot opens it on
her lines) and "Scream" (wide open).

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop  MetaHuman's idle (motion capture), her head hung a little to
             one side
  Walk-loop  MetaHuman's walk, her head down
  Run-loop   MetaHuman's run, leaning in, her mouth half open
  Talk-loop  alive, in her own recording: the idle, upright and facing her
             camera, its first frame held by maya_recorded.gd; no face track
  Pounce     1 s: into a lunge at you in 0.27 s, arms reaching, screaming

Writes assets/models/people/maya/Maya_Ghost.glb and
art_source/blender/people/maya.blend. Blender axes: she faces -Y, feet on
z = 0.
"""
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import camcorder_grip as cg  # noqa: E402  (bone helpers: aim, joint_dir, curl_axes)
import mh_anim as ma  # noqa: E402
import mh_clothes as mc  # noqa: E402
import mh_hair as mhair  # noqa: E402
import mh_kit as mk  # noqa: E402
import mh_people as mp  # noqa: E402
import mpfb_kit as mh  # noqa: E402

ROOT = mk.ROOT
KEY, NAME, PREFIX = "maya", "Maya", "maya"
GLB = ROOT / "assets" / "models" / "people" / "maya" / "Maya_Ghost.glb"
BLEND = ROOT / "art_source" / "blender" / "people" / "maya.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def speak(rig: bpy.types.Object) -> None:
    mk.rotate_world(rig, "FACIAL_C_Jaw", X, 9.0)


def scream(rig: bpy.types.Object) -> None:
    mk.rotate_world(rig, "FACIAL_C_Jaw", X, 24.0)


SPEC = {
    "body_lod": 0,
    "head_lod": 1,
    "hair": ("Hair_L_Straight", 1),
    "brows": ("Eyebrows_M_Fine", 0),
    "expressions": {"Speak": speak, "Scream": scream},
}
HAND = {"hand*", "thumb*", "index_*", "middle_*", "ring_*", "pinky*"}
TOES = {"bigtoe*", "indextoe*", "middletoe*", "ringtoe*", "littletoe*"}
COLOURS = {"kameez": (0.62, 0.6, 0.55), "salwar": (0.6, 0.58, 0.53)}


# --- Clothes -------------------------------------------------------------------------

def salwar_of(body: bpy.types.Object) -> bpy.types.Object:
    """Loose through the hip and thigh, narrowing to a gathered cuff at the
    ankle."""
    legs = mc.weight_of(body, {"pelvis", "thigh*", "calf*"})
    feet = mc.weight_of(body, {"foot*", "ball*"} | TOES)
    salwar = mc.shell(body, f"{NAME}_Salwar", lambda i, co: legs[i] > 0.5 and feet[i] < 0.25 and co.z < 0.97,
                      lambda i, co: 0.010 + 0.045 * min(1.0, max(0.0, (co.z - 0.12) / 0.45)))
    mc.relax(salwar, iterations=25, factor=0.6)
    for c, l in [(mc.loop_centre(salwar, l), l) for l in mc.boundary_loops(salwar)]:
        if c.z < 0.4:                          # the cuffs: gathered round the ankle
            mc.extend_loop(salwar, l, Vector((0, 0, -0.012)), 2, taper=lambda k: 0.94)
    mc.clear_of(salwar, body, gap=0.006)
    co = np.array([salwar.matrix_world @ v.co for v in salwar.data.vertices])
    pin = np.clip((co[:, 2] - 0.82) / 0.1, 0.0, 1.0) + np.clip((0.14 - co[:, 2]) / 0.04, 0.0, 1.0)
    mc.drape(salwar, np.clip(pin, 0.0, 1.0), frames=35, stiffness=12.0, mass=0.12)
    mc.clean(salwar)
    return salwar


def kameez_of(body: bpy.types.Object, rig: bpy.types.Object) -> bpy.types.Object:
    """Straight-cut to below the knee, slit at the sides from the hip,
    three-quarter sleeves, a round neck. The bodice is a shell of her torso
    and arms; the skirt hangs from it: each ring at the widest her hips and
    legs get above it at that angle, with ease, a slight A-line and soft
    folds deepening to the hem. Shaped, not simulated: a first try draped it
    with cloth against her legs and it came out in shreds, with a leg through
    it (12 Dec 2026)."""
    w = lambda bones: mc.weight_of(body, bones)
    torso = w({"spine*", "clavicle*", "upperarm*", "lowerarm*"})
    arms = w({"upperarm*", "lowerarm*"})
    hand = w(HAND)
    neck = w({"neck_01", "neck_02", "head"})
    arms_only = w({"upperarm*", "lowerarm*"} | HAND)
    wrists = [rig.matrix_world @ rig.pose.bones[f"hand_{s}"].head for s in ("l", "r")]

    def include(i, co):
        if torso[i] <= 0.5 or hand[i] >= 0.2 or neck[i] >= 0.35 or co.z <= 0.96:
            return False
        return min((co - wr).length for wr in wrists) > 0.075        # three-quarter sleeves

    kameez = mc.shell(body, f"{NAME}_Kameez", include,
                      lambda i, co: 0.018 if arms[i] > 0.5 else 0.024 + 0.014 * min(1.0, max(0.0, (1.2 - co.z) / 0.25)))
    mc.relax(kameez, iterations=30, factor=0.6)
    # Below the bust the cloth falls straight to the hips, not in at her
    # waist: the skirt hung out from a pinched waist, a ridge round her
    # middle (12 Dec 2026).
    origin = kameez.data.attributes["origin"].data
    km = kameez.matrix_world
    trunk = {v.index for v in kameez.data.vertices
             if arms[origin[v.index].value - 1] < 0.5 and 0.9 < (km @ v.co).z < 1.18}
    mc.hang_clear(kameez, body, trunk, gap=0.022, above=0.3, exclude=arms_only)
    mc.relax(kameez, iterations=6, factor=0.4)
    info = [(mc.loop_centre(kameez, l), l) for l in mc.boundary_loops(kameez)]
    middle = [t for t in info if abs(t[0].x) < 0.15]
    hem = min(middle, key=lambda t: t[0].z)[1]
    neckline = max(middle, key=lambda t: t[0].z)[1]
    # A narrow band finishes the neck; the sleeves gather a little at their ends.
    mc.extend_loop(kameez, neckline, Vector((0, 0, 0.006)), 1, taper=lambda k: 0.97)
    for c, l in [t for t in info if abs(t[0].x) >= 0.15]:
        d = (c - Vector((math.copysign(0.2, c.x), c.y, 1.3))).normalized()
        mc.extend_loop(kameez, l, d * 0.006, 1, taper=lambda k: 0.88)
    before = len(kameez.data.vertices)
    rings, drop = 10, 0.052
    mc.extend_loop(kameez, hem, Vector((0, 0, -drop)), rings)
    skirt = set(range(before, len(kameez.data.vertices)))
    # Hang it: clear of the hips and legs above (not the arms), then shape.
    mc.hang_clear(kameez, body, skirt, gap=0.035, above=0.35, exclude=arms_only)
    m = kameez.matrix_world
    inv = m.inverted()
    pts = np.array([m @ v.co for v in kameez.data.vertices])
    top = max(pts[list(skirt)][:, 2])
    cx = 0.0
    cy = float(pts[list(skirt)][:, 1].mean())
    for i in skirt:
        v = kameez.data.vertices[i]
        w_ = m @ v.co
        depth = (top - w_.z) / (rings * drop)                    # 0 at the waist, 1 at the hem
        d = Vector((w_.x - cx, w_.y - cy, 0.0))
        if d.length < 1e-6:
            continue
        a = math.atan2(d.y, d.x)
        r = d.length + 0.035 * depth + 0.009 * depth * math.sin(9.0 * a + 0.7) + 0.004 * depth * math.sin(23.0 * a)
        v.co = inv @ Vector((cx + math.cos(a) * r, cy + math.sin(a) * r, w_.z))
    # Side slits from the hip down: the faces on the side seams cut out.
    bm = bmesh.new()
    bm.from_mesh(kameez.data)
    cut = []
    for f in bm.faces:
        if not all(v.index in skirt for v in f.verts):
            continue
        c = sum((m @ v.co for v in f.verts), Vector()) / len(f.verts)
        a = math.atan2(c.y - cy, c.x - cx)
        if c.z < 0.84 and abs(math.cos(a)) > 0.985:
            cut.append(f)
    bmesh.ops.delete(bm, geom=cut, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(kameez.data)
    bm.free()
    mc.relax(kameez, iterations=4, factor=0.35)
    mc.clear_of(kameez, body, gap=0.008)
    kameez["skirt_from"] = before            # vertex indices from here on are the skirt
    return kameez


def dress(p: mp.Person) -> dict[str, bpy.types.Object]:
    body = p.body
    mc.collider(body)
    floor = mc.floor_collider(0.0)
    salwar = salwar_of(body)
    kameez = kameez_of(body, p.rig)
    # The bodice settles as cloth: the shoulders held, the shaped skirt held,
    # the rest (the waist, the sleeves) free.
    mc.collider(salwar, thickness=0.003)
    co = np.array([kameez.matrix_world @ v.co for v in kameez.data.vertices])
    skirt_from = kameez["skirt_from"]
    pin = np.clip((co[:, 2] - 1.28) / 0.1, 0.0, 1.0)
    pin[skirt_from:] = 1.0
    mc.drape(kameez, pin, frames=25, stiffness=14.0, mass=0.12)
    mc.clean(kameez)
    for o in (floor,):
        bpy.data.objects.remove(o)
    for o in (body, salwar):
        if "Collision" in o.modifiers:
            o.modifiers.remove(o.modifiers["Collision"])
    for obj, mat in ((kameez, "kameez"), (salwar, "salwar")):
        mk.name_material(obj, f"{PREFIX}_{mat}")
        mc.metre_uvs(obj)
    outfit = {"kameez": kameez, "salwar": salwar}
    for obj in outfit.values():
        mc.skin_from_origin(obj, body, p.rig)
    # The skirt's lower panels follow her thighs, more toward the hem.
    arms = mc.weight_of(body, {"upperarm*", "lowerarm*"} | HAND)
    m = kameez.matrix_world
    # Only the skirt (the trunk, |x| under 0.25): the sleeves' ends hang at
    # hip height in the rest pose and took the hips' weights (threads from
    # her wrists to her hips, 12 Dec 2026).
    amount = {v.index: min(0.75, max(0.0, (0.92 - (m @ v.co).z) / 0.45)) * 0.75
              for v in kameez.data.vertices if abs((m @ v.co).x) < 0.25}
    mc.follow_nearest(kameez, body, amount, exclude=arms)
    # Loose clothes stand further off her than the default reach: the skin
    # under the salwar and the skirt stayed and showed through in the walk.
    gone = mh.hide_covered(body, [kameez, salwar], reach=0.08)
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    return outfit


def long_hair(p: mp.Person, kameez: bpy.types.Object) -> None:
    """Her hair drawn out to the middle of her back (the bible's "long loose
    black hair"; MetaHuman's longest straight groom stops at her shoulders):
    tools/blender/mh_hair.py. It falls clear of her body, head and kameez,
    not of her arms; her face is not scalp."""
    hair = next(o for o in p.hair if o.name.endswith("_Hair"))
    head = p.head["skin"]
    eyes_z = float(mk.evaluated_coords(p.head["eyes"])[:, 2].mean())
    face = np.array([(head.matrix_world @ v.co).z < eyes_z + 0.03 for v in head.data.vertices])
    reach = {"upperarm*", "lowerarm*", "clavicle*"} | HAND
    got = mhair.lengthen(hair, (head, face), [(p.body, mc.weight_of(p.body, reach) > 0.5), (head, None),
                                              (kameez, mc.weight_of(kameez, reach) > 0.5)])
    print(f"  hair: {got['cards']} of {got['of']} cards drawn out, lowest tip "
          f"{got['lowest_before']:.3f} -> {got['lowest_after']:.3f} m")
    mhair.weight_to_back(hair, p.rig)


# --- Poses ---------------------------------------------------------------------------

def ghost_head(rig: bpy.types.Object, down: float = 10.0, tilt: float = 9.0) -> None:
    """Her head hung a little, to one side (the ghost's carriage)."""
    mh.turn(rig, "neck_01", X, down * 0.4)
    mh.turn(rig, "head", X, down * 0.6)
    mh.turn(rig, "head", Y, tilt)


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    """Thrown forward at you: leaning in, arms reaching, the right foot
    forward."""
    mk.clear_pose(rig)
    for bone, deg in (("spine_01", 8), ("spine_03", 10), ("spine_05", 6)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -10 + 3 * jitter)
    mh.turn(rig, "head", X, -8)
    for side, sign in (("l", 1), ("r", -1)):
        cg.aim(rig, f"upperarm_{side}", (0.25 * sign, -0.95, 0.15 + 0.03 * jitter))
        cg.aim(rig, f"lowerarm_{side}", (0.12 * sign, -0.99, 0.05))
        cg.aim(rig, f"hand_{side}", (0.05 * sign, -0.98, -0.2))
        cg.relax_hand(rig, side, 2.0)
    mh.turn(rig, "thigh_r", X, -28)
    mh.turn(rig, "calf_r", X, 22)
    mh.turn(rig, "thigh_l", X, 12)
    mh.turn(rig, "calf_l", X, 18)


def animate(p: mp.Person) -> None:
    rig = p.rig
    mouths = [o for o in p.head.values() if o.data.shape_keys and "Scream" in o.data.shape_keys.key_blocks]
    clips = mk.EXPORTS / KEY / "anim"
    made, faces = [], []
    idle, i0, i1 = ma.load_clip(clips / "AS_MH_Neutral_Stand_Idle_Loop.fbx")
    walk, w0, w1 = ma.load_clip(clips / "AS_MH_Neutral_Walk_Loop_F.fbx")
    run, r0, r1 = ma.load_clip(clips / "AS_MH_Neutral_Run_Loop_F.fbx")
    made.append(ma.bake_clip(rig, idle, i0, i1, "Idle-loop", step=2, post=lambda r, t: ghost_head(r)))
    made.append(ma.bake_clip(rig, walk, w0, w1, "Walk-loop", post=lambda r, t: ghost_head(r, down=18, tilt=4)))
    made.append(ma.bake_clip(rig, run, r0, r1, "Run-loop", post=lambda r, t: mh.turn(r, "spine_03", X, 8)))
    made.append(ma.bake_clip(rig, idle, i0, i1, "Talk-loop", step=2))
    pounce = ma.key_static(rig, "Pounce", [(0, lambda r: mk.clear_pose(r))] +
                           [(f, lambda r, j=j: lunge(r, j)) for f, j in ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5))])
    made.append(pounce)
    bpy.data.objects.remove(idle)
    bpy.data.objects.remove(walk)
    bpy.data.objects.remove(run)
    rig.animation_data.action = None
    # The scream on her face and teeth (both carry the shape): shut in the
    # idle and the walk, half open in the run, wide in the lunge. Talk has no
    # face track: Godot moves her mouth ("Speak") on her lines.
    curves = (("Idle-loop", ((0, 0.0), (int(made[0].frame_range[1]), 0.0))),
              ("Walk-loop", ((0, 0.0), (int(made[1].frame_range[1]), 0.0))),
              ("Run-loop", ((0, 0.55), (int(made[2].frame_range[1]), 0.55))),
              ("Pounce", ((0, 0.0), (5, 1.0), (30, 1.0))))
    for mesh in mouths:
        keys = mesh.data.shape_keys
        keys.animation_data_create()
        scream_key = keys.key_blocks["Scream"]
        for name, pts in curves:
            act = bpy.data.actions.new(f"{name}_{mesh.name}")
            keys.animation_data.action = act
            for frame, value in pts:
                scream_key.value = value
                scream_key.keyframe_insert("value", frame=frame)
            faces.append((keys, act, name))
            keys.animation_data.action = None
        scream_key.value = 0.0
    for act in made:
        ma.push_track(rig, act, act.name)
    for keys, act, name in faces:
        track = keys.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(act.frame_range[0]), act)
        strip.name = name
    mk.clear_pose(rig)


def materials(p: mp.Person) -> None:
    mp.skin_previews(p, PREFIX)
    for name, colour in COLOURS.items():
        mp.preview_material(bpy.data.materials[f"{PREFIX}_{name}"], colour=colour, roughness=0.85, specular=0.1)


def main() -> None:
    mk.start()
    p = mp.assemble(KEY, NAME, PREFIX, SPEC)
    outfit = dress(p)
    long_hair(p, outfit["kameez"])
    materials(p)
    cg.curl_axes(p.rig, "r")
    cg.curl_axes(p.rig, "l")
    animate(p)
    meshes = p.meshes() + list(outfit.values())
    # Her eyes in the lunge, for props/ghost/maya_ghost.gd (eye_offset).
    p.rig.animation_data.use_nla = False
    p.rig.animation_data.action = bpy.data.actions["Pounce"]
    bpy.context.scene.frame_set(8)
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    print(f"  eyes in the lunge (Blender): {tuple(round(c, 3) for c in eyes)}; Godot eye_offset "
          f"(0, {eyes.z:.3f}, {eyes.y:.3f}) before the scene turns her round")
    p.rig.animation_data.action = None
    p.rig.animation_data.use_nla = True
    bpy.context.scene.frame_set(0)
    for o in meshes:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris (Maya): {sum(len(o.data.loop_triangles) for o in meshes)}")
    mh.export([p.rig] + meshes, GLB, animated=True)
    if "--preview" in sys.argv:
        preview(p)
    for o in [o for o in bpy.data.objects if o.name.startswith("Preview")]:
        bpy.data.objects.remove(o)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    print("MAYA DONE")


def preview(p: mp.Person) -> None:
    mp.studio()
    rig = p.rig
    rig.animation_data.use_nla = False
    eyes = Vector(mk.evaluated_coords(p.head["eyes"]).mean(axis=0))
    for name, action, frame, target, angle, dist, lens in (
            ("maya_face", None, 0, eyes - Vector((0, 0, 0.03)), 15, 0.8, 85),
            ("maya_idle_front", "Idle-loop", 0, Vector((0, 0, 0.85)), 0, 4.0, 50),
            ("maya_idle_three_q", "Idle-loop", 0, Vector((0, 0, 0.85)), 35, 4.0, 50),
            ("maya_idle_side", "Idle-loop", 0, Vector((0, 0, 0.85)), 90, 4.0, 50),
            ("maya_idle_back", "Idle-loop", 0, Vector((0, 0, 0.85)), 180, 4.0, 50),
            ("maya_walk_side", "Walk-loop", 20, Vector((0, 0, 0.85)), 90, 4.0, 50),
            ("maya_talk_front", "Talk-loop", 0, eyes - Vector((0, 0, 0.25)), 10, 1.6, 50),
            ("maya_pounce_side", "Pounce", 12, Vector((0, 0, 0.9)), 70, 4.0, 50)):
        rig.animation_data.action = bpy.data.actions.get(action) if action else None
        if action is None:
            mk.clear_pose(rig)
        bpy.context.scene.frame_set(frame)
        mp.shoot(PREVIEWS / f"{name}.png", target, angle, dist, lens, size=(800, 1000))
    rig.animation_data.action = None
    rig.animation_data.use_nla = True


if __name__ == "__main__":
    main()
