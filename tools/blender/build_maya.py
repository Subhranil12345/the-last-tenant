"""Maya's ghost (owner, 3 Dec 2026: "go with MakeHuman for Maya's ghost"; her
look as proposed and approved the same day: "long loose black hair, a plain
off-white salwar kameez and pale skin").

    set BLENDER_USER_RESOURCES=<repo>\\art_source\\thirdparty\\blender_user
    blender --background --factory-startup --python tools/blender/build_maya.py [-- --preview]

A MakeHuman woman of about 25 (MPFB, CC0 assets: see mpfb_kit.py) with the
game-engine rig (53 bones), MakeHuman's teeth and tongue (they follow her
mouth's shape keys), her hair grown as cards (hair_cards.py: long, straight,
parted in the middle, to the middle of her back) and the clothes made here
from MakeHuman's own fitting helpers, so they sit on her body and bend with
it (detail pass, owner 11 Dec 2026: "high quality and detailed"):
  kameez   the tights helper from the hip up (sleeves to below the elbow,
           a little loose, a round neck), let out to hang straight from the
           bust to the hip, and its skirt grown on down from there, one
           surface, to just under the knee, a little A-line, slit up both
           sides to the hip
  salwar   the tights helper's legs, loose round the calves and gathered at
           the ankles
  Every edge of both has a rolled hem (mpfb_kit.pipe_edges).
Her skin has baked detail maps (skin_detail.py: normal, roughness; its
colour darkened in the creases) and Godot tiles pores over it.
Her face has one blend shape, "Scream" (MakeHuman's expression units: the
mouth wide open, the neck tight), and the mouth has a dark inside.

Animations (Godot loops those ending in "-loop" and drops the suffix):
  Idle-loop  standing, head to one side, arms hanging; she sways, and now and
             then her head jerks
  Pounce     from standing into a lunge at you in 0.27 s, arms reaching, hands
             clawed, screaming (props/ghost/maya_ghost.gd plays it)
  Run-loop   the chase (owner, 3 Dec 2026: "the ghost should start chasing the
             player"): bent forward, arms reaching for you, mouth half open;
             a stride every 10 frames, 1.93 m a cycle at 30 fps (2.9 m/s)
  Walk-loop  hunched, head hanging, arms limp: searching, and going away
  Talk-loop  alive, in her own last recording (owner, 6 Dec 2026): upright,
             facing her camera, hands together in front of her, shoulders
             up; she nods as she talks and once glances aside at the door.
             No face track: Godot opens her mouth ("Speak", the mouth alone)
             on her lines
             (levels/part1/investigation/generator_and_double.gd)

Writes assets/models/people/maya/Maya_Ghost.glb, her textures (assets/textures/people/maya_*:
MakeHuman's, copied, and the hair atlas and skin maps made here; also
skin_pores_normal.png) and art_source/blender/people/maya.blend;
with --preview, renders to art_source/blender/people/previews/. Materials are
named for the Godot library (assets/materials/kit/maya_*.tres). Skin, hair and
eye colour are graded in Godot (pale, the hair black).
"""
import math
import pathlib
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import mpfb_kit as mh  # noqa: E402
import hair_cards as hc  # noqa: E402
import skin_detail as sd  # noqa: E402

ROOT = mh.ROOT
GLB = ROOT / "assets" / "models" / "people" / "maya" / "Maya_Ghost.glb"   # one folder per character
BLEND = ROOT / "art_source" / "blender" / "people" / "maya.blend"
PREVIEWS = ROOT / "art_source" / "blender" / "people" / "previews"

PHENOTYPE = {"gender": 0.0, "age": 0.5, "muscle": 0.35, "weight": 0.4, "height": 0.5, "proportions": 0.6,
             "cupsize": 0.4, "firmness": 0.5, "race": {"caucasian": 0.5, "african": 0.25, "asian": 0.25}}
TEXTURES = {   # assets/textures/people/<name> <- MakeHuman's library (CC0)
    "maya_skin_albedo.png": ("skins/young_caucasian_female/young_lightskinned_female_diffuse.png", 2048),
    "maya_brows_albedo.png": ("eyebrows/eyebrow001/eyebrow001.png", 512),
    "maya_lashes_albedo.png": ("eyelashes/eyelashes01/eyelashes01.png", 512),
    "maya_eyes_albedo.png": ("eyes/materials/grey_eye.png", 512),
    "maya_teeth_albedo.png": ("teeth/teeth_base/teeth.png", 512),
    "maya_tongue_albedo.png": ("tongue/tongue01/tongue01_diffuse.png", 512),
    # Alive, in her own recording (owner, 6 Dec 2026): her skin as it was (no
    # painted sockets or grey lips: paint_face only touches maya_skin) and
    # brown eyes. props/people/maya_recorded.gd puts them on.
    "maya_alive_skin_albedo.png": ("skins/young_caucasian_female/young_lightskinned_female_diffuse.png", 2048),
    "maya_alive_eyes_albedo.png": ("eyes/materials/brown_eye.png", 512),
}
# Her hair (hair_cards.py, 11 Dec 2026: MakeHuman's long01 read as a helmet):
# long, straight and loose, parted in the middle, to the middle of her back,
# some locks forward over her shoulders. Grown with her arms hanging.
HAIR_COLOUR = (0.05, 0.04, 0.035)      # the scalp under it is painted this (Godot's maya_hair darkens the cards)
HAIR_SLOTS = 8
HAIR_LAYERS = [   # see hair_cards.groom
    dict(count=260, spacing=0.0085, length=(0.4, 0.58), height=0.003, width=0.03, step=0.02, slots=[0, 1, 2],
         lift=0.1, fall_after=0.1),
    dict(count=330, spacing=0.0075, length=(0.46, 0.62), height=0.006, width=0.022, step=0.02, slots=[2, 3, 4, 5],
         lift=0.15, fall_after=0.1),
    dict(count=230, spacing=0.0095, length=(0.46, 0.62), height=0.009, width=0.016, step=0.02, slots=[4, 5, 6, 7],
         lift=0.2, fall_after=0.1, wave=(0.01, 0.09)),
    dict(count=50, spacing=0.02, length=(0.3, 0.6), height=0.013, width=0.006, step=0.02, slots=[7], lift=0.35,
         fall_after=0.1, wave=(0.02, 0.07), hug=0.08),
]
TEETH_FOLLOW = 0.8    # the teeth move this much of their refitted way: in full, the lower ones came out under her chin
FORWARD_LOCKS = 45   # percent of the roots in front of her ears whose hair goes forward over the shoulder

# Her mouth alone, for speaking in her recording (Godot drives it, a little
# open on each syllable): Scream also tightens the neck and flares the nose,
# and pulsed it made her whole face twitch (owner, 6 Dec 2026).
SPEAK = {"mouth-open": 1.0}
# The corners' retraction ("mouth-depression-retraction" 0.5) pulled her cheek in
# and the inside of her mouth showed through it (11 Dec 2026): left out, and
# the neck's pull (platysma, which drags the corners down too) halved to 0.4.
SCREAM = {"mouth-open": 1.0, "neck-platysma": 0.4,
          "nose-left-dilatation": 0.5, "nose-right-dilatation": 0.5}

TOP_OUT = 0.006            # the kameez's body stands off the tights helper (m)
# A kameez hangs from the bust and the shoulder blades, it does not follow
# the waist (owner, 11 Dec 2026: "high quality and detailed"): between the
# bust line and the hip the cloth is let out to the straight line between
# the two, this much of the way (1 = dead straight).
DRAPE = 0.92
SLEEVE_EASE = (0.004, 0.012)  # the sleeves stand off the arm this much more, at the shoulder and at the cuff (m)
PIPING = 0.0024              # the rolled hem's radius on every edge of her clothes (m)
SKIRT_STEP = 0.03         # the skirt's rings, this far apart (m)
SKIRT_CLEAR = 0.015       # and never nearer the body than this at the hem (TOP_OUT at the hip)
FLARE = 0.16               # the kameez widens this much (fraction) from hip to hem
SLEEVE = 0.55              # sleeves end this far down the forearm (0 elbow, 1 wrist)
HEM_BELOW_KNEE = 0.07      # the kameez's hem, under the knee joint (m)
SLIT_BELOW_HIP = 0.04      # its side slits start this far under the hip joint


# How far the salwar stands off the leg (m), along the calf (0 ankle .. 1 knee)
# and the thigh (0 knee .. 1 hip): gathered at the ankle, baggy round the calf.
CALF_LOOSE = ((0.0, 0.004), (0.1, 0.012), (0.35, 0.022), (0.7, 0.024), (1.0, 0.018))
THIGH_LOOSE = ((0.0, 0.018), (1.0, 0.01))
FOLDS = 6                  # soft vertical folds round each leg of the salwar, and
SKIRT_FOLDS = 9            # round the kameez's skirt


def _profile(points: tuple[tuple[float, float], ...], t: float) -> float:
    t = max(points[0][0], min(points[-1][0], t))
    for (t0, a), (t1, b) in zip(points, points[1:]):
        if t <= t1:
            return a + (b - a) * (t - t0) / (t1 - t0)
    return points[-1][1]


def leg_side(x: float) -> str:
    return "l" if x > 0 else "r"


def closest_on(segment: tuple[Vector, Vector], p: Vector) -> Vector:
    a, b = segment
    t = max(0.0, min(1.0, mh.along(p, segment)))
    return a.lerp(b, t)


def make_clothes(body: bpy.types.Object, rig: bpy.types.Object) -> tuple[bpy.types.Object, bpy.types.Object]:
    bones = {b.name for b in rig.data.bones}
    seg = {name: mh.rest_segment(rig, name) for name in ("thigh_l", "thigh_r", "calf_l", "calf_r",
                                                          "foot_l", "foot_r", "lowerarm_l", "lowerarm_r")}
    knee = seg["calf_l"][0].z
    ankle = seg["foot_l"][0].z
    hip = seg["thigh_l"][0].z
    skirt_ids = mh.in_group(body, "helper-skirt")
    waist = max(body.data.vertices[i].co.z for i in skirt_ids)     # the skirt helper's top
    hem = knee - HEM_BELOW_KNEE
    print(f"  joints: hip {hip:.3f}, knee {knee:.3f}, ankle {ankle:.3f}; skirt top {waist:.3f}, hem {hem:.3f}")

    # Kameez: the tights from the hip up, without neck, hands or the lower
    # forearm, let out to hang from the bust; its skirt grown down from its
    # own lower edge to the hem (one surface: no seam, nothing poking
    # through), flared, folded and slit up the sides.
    top = mh.copy_part(body, "helper-tights", "Maya_Kameez")
    weights = mh.bone_weights(top, bones)
    keep = set()
    for v, w in zip(top.data.vertices, weights):
        bone = mh.dominant(w)
        torso = bone.startswith(("spine", "pelvis"))
        if torso and v.co.z < hip or bone in ("neck_01", "head") or bone.startswith(("hand", "thumb", "index",
                                                                                    "middle", "ring", "pinky")):
            continue
        if bone.startswith("lowerarm") and mh.along(v.co, seg[bone]) > SLEEVE:
            continue
        if bone.startswith(("thigh", "calf", "foot", "ball")):
            continue
        keep.add(v.index)
    mh.keep_only(top, keep)
    _push_out(top, TOP_OUT)
    _ease_sleeves(top, rig, seg)
    bust = _drape(top, rig, hip)
    print(f"  drape: bust line {bust:.3f}, hip {hip:.3f}")
    centre_y = _skirt_down(top, body, hip, hem)
    _slit_sides(top, centre_y, hip - SLIT_BELOW_HIP)
    kameez = top

    # Salwar: the tights' legs from the hips to the ankles, loose at the
    # calves and gathered at the ankles.
    salwar = mh.copy_part(body, "helper-tights", "Maya_Salwar")
    weights = mh.bone_weights(salwar, bones)
    keep = set()
    for v, w in zip(salwar.data.vertices, weights):
        bone = mh.dominant(w)
        if v.co.z < ankle - 0.005 or v.co.z > waist + 0.02:
            continue
        if bone.startswith(("thigh", "calf", "pelvis")) or (bone.startswith("foot") and v.co.z >= ankle - 0.005):
            keep.add(v.index)
    mh.keep_only(salwar, keep)
    for v in salwar.data.vertices:
        p = v.co
        side = leg_side(p.x)
        if p.z > knee:
            out = _profile(THIGH_LOOSE, (p.z - knee) / (hip - knee))
        else:
            calf = max(0.0, (p.z - ankle) / (knee - ankle))             # 0 ankle .. 1 knee
            out = _profile(CALF_LOOSE, calf)
            if calf < 0.18:                                             # gathered: little folds
                out += 0.003 * math.sin(p.z * 2 * math.pi / 0.022) * (1.0 - calf / 0.18)
        bone_seg = seg[f"thigh_{side}"] if p.z > knee else seg[f"calf_{side}"]
        axis = closest_on(bone_seg, p)
        radial = Vector((p.x - axis.x, p.y - axis.y, 0.0))
        if radial.length > 1e-6:
            around = math.atan2(radial.x, radial.y)
            v.co += radial.normalized() * out * (1.0 + 0.3 * math.sin(FOLDS * around))
    mh.tidy_edges(kameez)
    mh.tidy_edges(salwar, level_below=ankle + 0.04, level_at=ankle + 0.004)
    for obj in (kameez, salwar):
        print(f"  {obj.name}: {mh.pipe_edges(obj, PIPING)} edges piped")
        _garment_uvs(obj, rig, centre_y)
    mh.name_material(kameez, "maya_kameez", (0.86, 0.83, 0.76))
    mh.name_material(salwar, "maya_salwar", (0.84, 0.81, 0.74))
    return kameez, salwar


def _garment_uvs(obj: bpy.types.Object, rig: bpy.types.Object, cy: float) -> None:
    """UVs in metres wrapped round her like the cloth is: round the body
    (front and back panels, the seams at her sides), round each sleeve (the
    seam underneath) and round each leg of the salwar (the seam inside). V
    is the height above her feet everywhere (assets/shaders/ghost_cloth's
    grime rises from the hem by it). Box projection left a patchwork of
    squares in the cloth's mottling (11 Dec 2026)."""
    bones = {b.name for b in rig.data.bones}
    weights = mh.bone_weights(obj, bones)
    dom = [mh.dominant(w) for w in weights]
    axes = {}
    for side in ("l", "r"):
        for limb, (a, b) in (("arm", ("upperarm", "lowerarm")), ("leg", ("thigh", "calf"))):
            head = mh.rest_segment(rig, f"{a}_{side}")[0]
            tail = mh.rest_segment(rig, f"{b}_{side}")[1]
            axis = (tail - head).normalized()
            ref = Vector((0, 0, 1)) if limb == "arm" else Vector((1.0 if side == "l" else -1.0, 0, 0))
            ref = (ref - axis * ref.dot(axis)).normalized()
            axes[(limb, side)] = (head, axis, ref, axis.cross(ref), 5.0 + (2.0 if limb == "leg" else 0.0) + (1.0 if side == "r" else 0.0))
    me = obj.data
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        names = [dom[i] for i in poly.vertices]
        part = max(set(names), key=names.count)
        c = poly.center
        if part.startswith(("upperarm", "lowerarm")):
            key = ("arm", part[-1])
        elif part.startswith(("thigh", "calf", "foot")) and obj.name.endswith("Salwar"):
            key = ("leg", part[-1])
        else:
            key = None
        for li in poly.loop_indices:
            p = me.vertices[me.loops[li].vertex_index].co
            if key is None:                           # the body: front or back panel by the face's middle
                front = c.y <= cy
                ang = math.atan2(p.x, -(p.y - cy)) if front else math.atan2(p.x, p.y - cy)
                uv.data[li].uv = (ang * 0.18 + (0.0 if front else 2.5), p.z)
            else:
                head, axis, ref, other, offset = axes[key]
                d = p - head
                r = d - axis * d.dot(axis)
                ang = math.atan2(r.dot(other), r.dot(ref))
                uv.data[li].uv = (ang * 0.055 + offset, p.z)


def _ease_sleeves(top: bpy.types.Object, rig: bpy.types.Object, seg: dict) -> None:
    """The sleeves a little loose, more toward the cuff."""
    bones = {b.name for b in rig.data.bones}
    weights = mh.bone_weights(top, bones)
    top.data.update()
    bm = bmesh.new()
    bm.from_mesh(top.data)
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    for v, w in zip(bm.verts, weights):
        bone = mh.dominant(w)
        if bone.startswith("upperarm"):
            t = max(0.0, min(1.0, mh.along(v.co, mh.rest_segment(rig, bone)))) * 0.5
        elif bone.startswith("lowerarm"):
            t = 0.5 + 0.5 * max(0.0, min(1.0, mh.along(v.co, seg[bone]) / SLEEVE))
        else:
            continue
        v.co += v.normal * (SLEEVE_EASE[0] + (SLEEVE_EASE[1] - SLEEVE_EASE[0]) * t)
    bm.to_mesh(top.data)
    bm.free()


def _drape(top: bpy.types.Object, rig: bpy.types.Object, hip: float, bins: int = 48) -> float:
    """Lets the kameez out between the bust line and the hip: round the
    torso, each vertex there goes out to the straight line between the
    cloth's outline at the bust (the most forward height of the front) and
    at the hip, at its angle round the body (`DRAPE` of the way). Returns the
    bust line's height."""
    bones = {b.name for b in rig.data.bones}
    weights = mh.bone_weights(top, bones)
    torso = [v for v, w in zip(top.data.vertices, weights) if mh.dominant(w).startswith(("spine", "pelvis"))]
    front = [v.co for v in torso if hip + 0.1 < v.co.z < hip + 0.5 and abs(v.co.x) < 0.12]
    bust = min(front, key=lambda c: c.y).z
    band = [v.co for v in torso if hip - 0.01 < v.co.z < bust + 0.01]
    cy = sum(c.y for c in band) / len(band)

    def polar(c):
        return math.atan2(c.x, c.y - cy), math.hypot(c.x, c.y - cy)

    def outline(z0: float) -> list[float]:
        r = [0.0] * bins
        for v in torso:
            if abs(v.co.z - z0) < 0.025:
                a, rad = polar(v.co)
                k = int((a + math.pi) / (2 * math.pi) * bins) % bins
                r[k] = max(r[k], rad)
        for _ in range(bins):                   # fill gaps from neighbours
            for k in range(bins):
                if r[k] == 0.0:
                    r[k] = max(r[(k - 1) % bins], r[(k + 1) % bins]) * 0.999
        return r
    top_r, hip_r = outline(bust), outline(hip + 0.01)
    for v, w in zip(top.data.vertices, weights):
        c = v.co
        if not (hip <= c.z <= bust) or not mh.dominant(w).startswith(("spine", "pelvis")):
            continue
        t = (bust - c.z) / (bust - hip)
        a, rad = polar(c)
        f = (a + math.pi) / (2 * math.pi) * bins
        k0 = int(f) % bins
        k1 = (k0 + 1) % bins
        u = f - int(f)
        line = (top_r[k0] * (1 - u) + top_r[k1] * u) * (1 - t) + (hip_r[k0] * (1 - u) + hip_r[k1] * u) * t
        want = rad + (line - rad) * DRAPE
        if want > rad > 1e-6:
            c.x *= want / rad
            c.y = cy + (c.y - cy) * want / rad
    return bust


def _skirt_down(top: bpy.types.Object, body: bpy.types.Object, hip: float, hem: float) -> float:
    """Grows the kameez's skirt from the top's lower edge (round the hips)
    down to `hem`: rings every SKIRT_STEP, flaring (FLARE) with soft folds
    (SKIRT_FOLDS), never nearer the body than SKIRT_CLEAR. Weighted from the
    hips (the edge's own weights) into the thighs, left and right by side,
    so it swings with her legs without tearing. Returns the skirt's middle
    (y) for the slits."""
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(top.data)
    deform = bm.verts.layers.deform.verify()
    loops = [(c, closed) for c, closed in mh.boundary_loops(bm) if closed]
    edge = min(loops, key=lambda lc: sum(v.co.z for v in lc[0]) / len(lc[0]) + 10 * abs(sum(v.co.x for v in lc[0]) / len(lc[0])))[0]
    z0 = min(v.co.z for v in edge)
    for v in edge:                                    # level the edge it grows from
        v.co.z = z0
    cy = sum(v.co.y for v in edge) / len(edge)
    names = {g.name: g.index for g in top.vertex_groups}
    for n in ("pelvis", "thigh_l", "thigh_r"):
        if n not in names:
            names[n] = top.vertex_groups.new(name=n).index
    # The body without its arms (in the rest pose they hang out beside the
    # hips, and the skirt would go round her hands).
    arm = ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")
    bone_w = mh.bone_weights(body, {g.name for g in body.vertex_groups})
    armed = {i for i, w in enumerate(bone_w) if mh.dominant(w).startswith(arm)}
    polys = [list(f.vertices) for f in body.data.polygons if not any(i in armed for i in f.vertices)]
    bvh = BVHTree.FromPolygons([v.co.copy() for v in body.data.vertices], polys)
    rings = int(math.ceil((z0 - hem) / SKIRT_STEP))
    polar = [(math.atan2(v.co.x, v.co.y - cy), math.hypot(v.co.x, v.co.y - cy)) for v in edge]
    # Each column's radius ring by ring: the flare, but never inside the body
    # (its outline at that angle and height, from a ray cast inward, plus
    # SKIRT_CLEAR), and never narrower than higher up (cloth hangs from the
    # widest place above it); then smoothed round the body.
    radius = []
    for a, r0 in polar:
        d = Vector((math.sin(a), math.cos(a), 0.0))
        col, need = [], r0
        for k in range(1, rings + 1):
            drop = k / rings
            z = z0 - (z0 - hem) * drop
            centre = Vector((0.0, cy, z))
            hit = bvh.ray_cast(centre + d * 0.8, -d, 0.8)[0]
            if hit is not None:
                need = max(need, (hit - centre).length + TOP_OUT + (SKIRT_CLEAR - TOP_OUT) * drop)
            col.append(max(need, r0 * (1.0 + FLARE * drop ** 1.3)))
        radius.append(col)
    n = len(edge)
    for _ in range(4):
        radius = [[(radius[(i - 1) % n][k] + 2 * radius[i][k] + radius[(i + 1) % n][k]) / 4 for k in range(rings)]
                  for i in range(n)]
    prev = list(edge)
    made = []
    for k in range(1, rings + 1):
        drop = k / rings
        z = z0 - (z0 - hem) * drop
        ring = []
        for i, (v, (a, r0)) in enumerate(zip(edge, polar)):
            r = radius[i][k - 1] * (1.0 + 0.025 * drop * math.sin(SKIRT_FOLDS * a))
            p = Vector((math.sin(a) * r, cy + math.cos(a) * r, z))
            q = bm.verts.new(p)
            hips = dict(v[deform].items())
            side = max(0.0, min(1.0, (p.x + 0.08) / 0.16))
            side = side * side * (3 - 2 * side)
            pelvis = (1.0 - drop) ** 1.5
            legs = {names["pelvis"]: pelvis, names["thigh_l"]: (1 - pelvis) * side,
                    names["thigh_r"]: (1 - pelvis) * (1 - side)}
            blend = min(1.0, drop / 0.3)
            for g in set(hips) | set(legs):
                w = hips.get(g, 0.0) * (1 - blend) + legs.get(g, 0.0) * blend
                if w > 1e-4:
                    q[deform][g] = w
            ring.append(q)
        n = len(ring)
        for i in range(n):
            f = bm.faces.new((prev[i], prev[(i + 1) % n], ring[(i + 1) % n], ring[i]))
            f.smooth = True
            made.append(f)
        prev = ring
    # Face the new faces the way the top's faces next to them face.
    bm.normal_update()
    probe = made[0]
    outward = probe.calc_center_median() - Vector((0.0, cy, probe.calc_center_median().z))
    if probe.normal.dot(outward) < 0:
        for f in made:
            f.normal_flip()
    bm.to_mesh(top.data)
    bm.free()
    top.data.update()
    print(f"  skirt: {rings} rings of {len(edge)} from z {z0:.3f} to the hem {hem:.3f}")
    return cy


def _ease_keys(obj: bpy.types.Object, factor: float) -> None:
    """Each shape key of `obj` moves only `factor` of its way from the basis."""
    blocks = obj.data.shape_keys.key_blocks
    basis = blocks[0].data
    for k in blocks[1:]:
        for d, b in zip(k.data, basis):
            d.co = b.co + (d.co - b.co) * factor


def _push_out(obj: bpy.types.Object, distance: float) -> None:
    obj.data.update()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * distance
    bm.to_mesh(obj.data)
    bm.free()


def _slit_sides(obj: bpy.types.Object, centre_y: float, below: float, gap: float = 0.003) -> None:
    """Cuts the side seams open below `below`: on each side, the run of
    vertical edges nearest the side line (where the body's width is) is
    split, and the two edges eased `gap` apart, so the skirt opens there as
    a slit, not a missing strip."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    cut = []
    for side in (1.0, -1.0):
        # the vertical edges below `below`, each side's nearest to 90 degrees
        cand = [e for e in bm.edges if len(e.link_faces) == 2 and min(v.co.z for v in e.verts) < below - 1e-4
                and abs(e.verts[0].co.z - e.verts[1].co.z) > 0.6 * e.calc_length()
                and all(v.co.x * side > 0 for v in e.verts)]
        if not cand:
            continue

        def off_side(e):
            m = (e.verts[0].co + e.verts[1].co) / 2
            return abs(math.degrees(math.atan2(abs(m.x), m.y - centre_y)) - 90.0)
        best = min(off_side(e) for e in cand)
        cut += [e for e in cand if off_side(e) < best + 2.5 and max(v.co.z for v in e.verts) <= below + 1e-4]
    if cut:
        on_cut = {tuple(round(c, 6) for c in v.co) for e in cut for v in e.verts if v.co.z < below - 1e-4}
        bmesh.ops.split_edges(bm, edges=cut)
        lips = {}                                           # each split vertex and a face on its side
        for v in bm.verts:
            if tuple(round(c, 6) for c in v.co) in on_cut and v.link_faces:
                lips[v] = v.link_faces[0]
        for v, f in lips.items():
            to_face = f.calc_center_median() - v.co
            to_face.z = 0.0
            if to_face.length > 1e-6:
                v.co += to_face.normalized() * gap / 2
    bm.to_mesh(obj.data)
    bm.free()
    print(f"  slits: {len(cut)} edges cut open")


def _join(objs: list[bpy.types.Object]) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    return objs[0]


# --- Her face and hair ------------------------------------------------------------
def paint_face(body: bpy.types.Object, eyes: bpy.types.Object, texture: pathlib.Path) -> None:
    """Into her skin texture: dark, sunken eye sockets and grey lips (owner,
    3 Dec 2026: she "looks very funny": white and clean, a doll's face). Faces
    near each eyeball and the basemesh's "lips" group, rasterised in UV space,
    softened, then laid over the skin."""
    import numpy as np
    img = bpy.data.images.load(str(texture))
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    pts = np.array([v.co for v in eyes.data.vertices])
    centres = [Vector(pts[pts[:, 0] > 0].mean(axis=0)), Vector(pts[pts[:, 0] < 0].mean(axis=0))]
    lips = mh.in_group(body, "lips") if "lips" in body.vertex_groups else set()
    uv = body.data.uv_layers.active.data
    sockets = np.zeros((h, w), dtype=np.float32)
    mouth = np.zeros((h, w), dtype=np.float32)
    for poly in body.data.polygons:
        c = poly.center
        weight = 0.0
        for e in centres:
            dz = (c.z - e.z) / (0.024 if c.z > e.z else 0.034)          # deeper under the eye
            d = ((c.x - e.x) / 0.03) ** 2 + dz ** 2 + ((c.y - e.y) / 0.05) ** 2
            weight = max(weight, max(0.0, 1.0 - d) ** 1.2)
        on_lips = all(v in lips for v in poly.vertices)
        if weight <= 0.0 and not on_lips:
            continue
        tri = [(uv[i].uv.x * w, uv[i].uv.y * h) for i in poly.loop_indices]
        for k in range(1, len(tri) - 1):
            if weight > 0.0:
                _fill(sockets, tri[0], tri[k], tri[k + 1], weight)
            if on_lips:
                _fill(mouth, tri[0], tri[k], tri[k + 1], 1.0)
    for mask in (sockets, mouth):
        for _ in range(3):                                        # soft edges
            mask[:] = _blur(mask, 6)
    rgb = px[:, :, :3]
    rgb *= (1.0 - 0.6 * sockets)[:, :, None]
    rgb[:] = rgb * (1.0 - 0.6 * mouth[:, :, None]) + np.array([0.38, 0.36, 0.42]) * 0.6 * mouth[:, :, None]
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = str(texture)
    img.file_format = "PNG"
    img.save()
    print(f"  face painted: {int((sockets > 0.05).sum())} px of eye socket, {int((mouth > 0.05).sum())} px of lip")


def _fill(img, a, b, c, value: float) -> None:
    import numpy as np
    xs, ys = (a[0], b[0], c[0]), (a[1], b[1], c[1])
    x0, x1 = max(int(min(xs)), 0), min(int(max(xs)) + 1, img.shape[1] - 1)
    y0, y1 = max(int(min(ys)), 0), min(int(max(ys)) + 1, img.shape[0] - 1)
    if x1 < x0 or y1 < y0:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-12:
        return
    l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (l1 + l2 <= 1.02)
    region = img[y0:y1 + 1, x0:x1 + 1]
    region[inside] = np.maximum(region[inside], value)


def _blur(img, r: int):
    import numpy as np
    out = img
    for axis in (0, 1):
        c = np.cumsum(np.pad(out, [(r + 1, r) if a == axis else (0, 0) for a in (0, 1)], mode="edge"), axis=axis)
        out = (np.take(c, range(2 * r + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, c.shape[axis] - 2 * r - 1), axis=axis)) / (2 * r + 1)
    return out


def make_hair(body: bpy.types.Object, rig: bpy.types.Object, clothes: list[bpy.types.Object]) -> bpy.types.Object:
    """Her hair: cards grown over her scalp, onto her shoulders and down her
    back (hair_cards.py), with her arms hanging so it falls clear of them."""
    import build_protagonist as bp
    hc.paint_atlas(mh.PEOPLE_TEXTURES / "maya_hair_albedo.png", slots=HAIR_SLOTS, seed=4)
    faces = hc.scalp_faces(body)
    pts = [c for f in faces for c in f[0]]
    centre = sum(pts, Vector()) / len(pts)
    low = min(c.z for c in pts)

    def smooth(a: float, b: float, x: float) -> float:
        t = max(0.0, min(1.0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)

    def comb(p: Vector, n: Vector) -> Vector:
        """Away from the middle parting at the front, down and back behind it."""
        front = smooth(centre.y + 0.03, centre.y - 0.05, p.y)
        s = 1.0 if p.x >= centre.x else -1.0
        return Vector((s, 0.35, -0.25)) * front + Vector((s * 0.15, 0.35, -1.0)) * (1 - front)

    def forward(p: Vector):
        ahead = p.y < centre.y - 0.01 and abs(p.x - centre.x) > 0.03
        return Vector((0, -1, 0)) if ahead and (hash((round(p.x, 4), round(p.z, 4))) % 100) < FORWARD_LOCKS else None
    mh.clear_pose(rig)
    bp.hang(rig, "l")
    bp.hang(rig, "r")
    colliders = hc.Colliders([body] + clothes)
    mh.clear_pose(rig)
    shape = dict(hug=0.2, hug_below=-0.25, hug_above=low + 0.015, shoulders=low - 0.02, bias=forward)
    layers = [dict(shape, **layer) for layer in HAIR_LAYERS]
    return hc.groom("Maya_Hair", body, rig, colliders, layers=layers, comb=comb, slots=HAIR_SLOTS, seed=7,
                    material="maya_hair")


# --- Poses -----------------------------------------------------------------------
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def stand(rig: bpy.types.Object, sway: float = 0.0, twitch: float = 0.0) -> None:
    """Hunched, head hanging forward and to one side so the hair falls round
    the face, one shoulder low, arms hanging a little in front of her, the
    fingers half curled; `sway` -1..1 leans her a little, `twitch` 0..1 jerks
    the head over and up."""
    mh.clear_pose(rig)
    mh.turn(rig, "upperarm_l", Y, 40)
    mh.turn(rig, "upperarm_r", Y, -35)
    mh.turn(rig, "upperarm_l", X, -7)
    mh.turn(rig, "upperarm_r", X, -12)
    mh.turn(rig, "lowerarm_l", X, 40)
    mh.turn(rig, "lowerarm_r", X, 26)
    claw(rig, "l", 0.45)
    claw(rig, "r", 0.6)
    mh.turn(rig, "spine_01", Y, 2.0 * sway)
    mh.turn(rig, "spine_02", X, 6)
    mh.turn(rig, "spine_03", X, 9)
    mh.turn(rig, "spine_03", Y, -5)                    # her right shoulder lower
    mh.turn(rig, "clavicle_r", Y, 6)
    mh.turn(rig, "neck_01", X, 14 - 6 * twitch)
    mh.turn(rig, "head", X, 16 - 10 * twitch)
    mh.turn(rig, "head", Y, 20 + 14 * twitch)


def claw(rig: bpy.types.Object, side: str, amount: float) -> None:
    """Fingers bent at every joint, like claws."""
    for finger in ("index", "middle", "ring", "pinky"):
        for joint in ("01", "02", "03"):
            pb = rig.pose.bones[f"{finger}_{joint}_{side}"]
            pb.rotation_mode = "QUATERNION"
            from mathutils import Quaternion
            pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion((1, 0, 0), math.radians(28 * amount))
    bpy.context.view_layer.update()


def lunge(rig: bpy.types.Object, jitter: float = 0.0) -> None:
    """Coming at you: bent forward, head up to your face, both arms reaching
    for you, fingers clawed, one leg trailing."""
    mh.clear_pose(rig)
    for bone, deg in (("spine_01", 9), ("spine_02", 10), ("spine_03", 9)):
        mh.turn(rig, bone, X, deg)
    mh.turn(rig, "neck_01", X, -12)
    mh.turn(rig, "head", X, -14 + 3 * jitter)
    mh.turn(rig, "head", Y, 9 - 5 * jitter)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"upperarm_{side}", X, -78 - 4 * jitter * sign)
        mh.turn(rig, f"upperarm_{side}", Z, -24 * sign)
        mh.turn(rig, f"lowerarm_{side}", X, 14)
        mh.turn(rig, f"hand_{side}", X, -25)
        claw(rig, side, 1.0)
    mh.turn(rig, "thigh_l", X, 28)
    mh.turn(rig, "calf_l", X, 38)
    mh.turn(rig, "thigh_r", X, -14)
    mh.turn(rig, "calf_r", X, 22)
    mh.turn(rig, "foot_l", X, -25)
    mh.turn(rig, "foot_r", X, -20)


def talk(rig: bpy.types.Object, nod: float = 0.0, glance: float = 0.0, breath: float = 0.0) -> None:
    """Alive, speaking to her camera: upright, a little forward, shoulders
    up, hands together in front of her waist; `nod` -1..1 tips her head,
    `glance` 0..1 turns it toward the door at her right, `breath` lifts her
    chest."""
    mh.clear_pose(rig)
    for side, sign in (("l", 1), ("r", -1)):
        mh.turn(rig, f"upperarm_{side}", Y, 34 * sign)
        mh.turn(rig, f"upperarm_{side}", X, TALK_ARM)
        mh.turn(rig, f"lowerarm_{side}", X, TALK_FOREARM)
        mh.turn(rig, f"lowerarm_{side}", Y, 30 * sign)
        claw(rig, side, 0.25)
    mh.turn(rig, "spine_02", X, 3 - 1.0 * breath)
    mh.turn(rig, "spine_03", X, 2 - 1.0 * breath)
    mh.turn(rig, "neck_01", X, 2)
    mh.turn(rig, "head", X, -3 + 4 * nod)
    mh.turn(rig, "head", Y, -3)
    mh.turn(rig, "neck_01", Z, -10 * glance)
    mh.turn(rig, "head", Z, -24 * glance)


TALK_ARM, TALK_FOREARM = -6, -10     # arms a little forward; forearms up toward the waist
# Slow and few (owner, 6 Dec 2026: she "kinda tweaks" at every instant).
TALK_KEYS = ((0, 0.0, 0.0, 0.0), (45, 0.5, 0.0, 0.6), (85, 0.0, 0.0, 0.1), (105, 0.2, 0.0, 0.5), (122, 0.1, 0.8, 0.4),
             (142, 0.1, 0.8, 0.5), (160, 0.3, 0.0, 0.3), (180, 0.0, 0.0, 0.0))


# Run and walk cycles: (frame, left thigh, left knee, right thigh, right knee,
# twist), degrees; a thigh's minus swings it forward, a knee's plus bends it.
RUN_KEYS = ((0, -36, 12, 30, 55, 1.0), (5, -4, 20, -38, 85, 0.0), (10, 30, 55, -36, 12, -1.0),
            (15, -38, 85, -4, 20, 0.0), (20, -36, 12, 30, 55, 1.0))
WALK_KEYS = ((0, -20, 6, 16, 22, 1.0), (9, -2, 10, -16, 40, 0.0), (18, 16, 22, -20, 6, -1.0),
             (27, -16, 40, -2, 10, 0.0), (36, -20, 6, 16, 22, 1.0))


def stride(rig: bpy.types.Object, legs: tuple, run: bool) -> None:
    """One pose of a cycle: the legs as given; running, bent forward with
    both arms reaching; walking, the hunched stand with the arms swinging a
    little."""
    l_thigh, l_knee, r_thigh, r_knee, twist = legs
    if run:
        mh.clear_pose(rig)
        for bone, deg in (("spine_01", 10), ("spine_02", 9), ("spine_03", 6)):
            mh.turn(rig, bone, X, deg)
        mh.turn(rig, "spine_02", Z, 5 * twist)
        mh.turn(rig, "neck_01", X, -10)
        mh.turn(rig, "head", X, -12)
        mh.turn(rig, "head", Y, 10)
        for side, sign in (("l", 1), ("r", -1)):
            mh.turn(rig, f"upperarm_{side}", X, -68 + 10 * twist * sign)
            mh.turn(rig, f"upperarm_{side}", Z, -20 * sign)
            mh.turn(rig, f"lowerarm_{side}", X, 18)
            claw(rig, side, 0.85)
    else:
        stand(rig)
        mh.turn(rig, "upperarm_l", X, 8 * twist)
        mh.turn(rig, "upperarm_r", X, -8 * twist)
    for side, thigh, knee in (("l", l_thigh, l_knee), ("r", r_thigh, r_knee)):
        mh.turn(rig, f"thigh_{side}", X, thigh)
        mh.turn(rig, f"calf_{side}", X, knee)
        mh.turn(rig, f"foot_{side}", X, -0.35 * knee)


def animate(rig: bpy.types.Object, body: bpy.types.Object) -> None:
    rig.animation_data_create()
    keys = body.data.shape_keys
    keys.animation_data_create()
    scream = keys.key_blocks["Scream"]
    # Every action is keyed before any NLA track exists: with tracks below
    # it, Blender adjusts a key at the scene's current frame so that the
    # blend of the stack comes out at the pose, and the first frame of every
    # action after Idle came out wrong (Talk's: bowed, the arms up; caught
    # in the tape captures, 11 Dec 2026).
    tracks = []

    # Idle-loop, 4 s.
    idle = bpy.data.actions.new("Idle-loop")
    rig.animation_data.action = idle
    for frame, sway, twitch in ((0, 0.0, 0.0), (30, 1.0, 0.0), (60, 0.0, 0.0), (74, -0.4, 0.0), (76, -0.5, 1.0),
                                (84, -0.6, 0.9), (95, -0.8, 0.0), (120, 0.0, 0.0)):
        stand(rig, sway, twitch)
        mh.key_pose(rig, frame)
    tracks.append((rig.animation_data, idle))
    rig.animation_data.action = None
    shut = bpy.data.actions.new("Idle-loop_face")
    keys.animation_data.action = shut
    scream.value = 0.0
    scream.keyframe_insert("value", frame=0)
    scream.keyframe_insert("value", frame=120)
    tracks.append((keys.animation_data, shut, "Idle-loop"))
    keys.animation_data.action = None

    # Pounce, 1 s: into the lunge in 8 frames, then holding it, shaking.
    pounce = bpy.data.actions.new("Pounce")
    rig.animation_data.action = pounce
    stand(rig)
    mh.key_pose(rig, 0)
    for frame, jitter in ((8, 0.0), (12, 1.0), (16, -0.6), (20, 0.8), (25, -1.0), (30, 0.5)):
        lunge(rig, jitter)
        mh.key_pose(rig, frame)
    tracks.append((rig.animation_data, pounce))
    rig.animation_data.action = None
    face = bpy.data.actions.new("Pounce_face")
    keys.animation_data.action = face
    for frame, value in ((0, 0.0), (5, 1.0), (30, 1.0)):
        scream.value = value
        scream.keyframe_insert("value", frame=frame)
    tracks.append((keys.animation_data, face, "Pounce"))
    keys.animation_data.action = None

    # Run-loop and Walk-loop.
    for name, cycle, run, mouth in (("Run-loop", RUN_KEYS, True, 0.55), ("Walk-loop", WALK_KEYS, False, 0.0)):
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame, *legs in cycle:
            stride(rig, tuple(legs), run)
            mh.key_pose(rig, frame)
        tracks.append((rig.animation_data, action))
        rig.animation_data.action = None
        face_action = bpy.data.actions.new(name + "_face")
        keys.animation_data.action = face_action
        scream.value = mouth
        scream.keyframe_insert("value", frame=0)
        scream.keyframe_insert("value", frame=cycle[-1][0])
        tracks.append((keys.animation_data, face_action, name))
        keys.animation_data.action = None
    # Talk-loop, 6 s: her last recording. The rig only (the mouth is Godot's).
    action = bpy.data.actions.new("Talk-loop")
    rig.animation_data.action = action
    for frame, nod, glance, breath in TALK_KEYS:
        talk(rig, nod, glance, breath)
        mh.key_pose(rig, frame)
    tracks.append((rig.animation_data, action))
    rig.animation_data.action = None
    for anim, *rest in tracks:
        _track(anim, *rest)
    mh.clear_pose(rig)
    scream.value = 0.0


def _track(anim: bpy.types.AnimData, action: bpy.types.Action, name: str | None = None) -> None:
    track = anim.nla_tracks.new()
    track.name = name or action.name
    strip = track.strips.new(track.name, int(action.frame_range[0]), action)
    strip.name = track.name


def _centre(obj: bpy.types.Object) -> Vector:
    dg = bpy.context.evaluated_depsgraph_get()
    me = obj.evaluated_get(dg).to_mesh()
    c = sum((obj.matrix_world @ v.co for v in me.vertices), Vector()) / len(me.vertices)
    obj.evaluated_get(dg).to_mesh_clear()
    return c


def preview(objects: list[bpy.types.Object], rig: bpy.types.Object, body: bpy.types.Object) -> None:
    import preview_people
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    for anim in (rig.animation_data, body.data.shape_keys.animation_data):
        anim.use_nla = False                       # show the poses set here, not the animations
    mh.clear_pose(rig)
    preview_people.render(PREVIEWS / "maya_rest", target=(0, 0, 0.8), dist=2.6,
                          views=((0, "front"), (35, "three_q"), (90, "side"), (180, "back")))
    stand(rig)
    preview_people.render(PREVIEWS / "maya_idle", target=(0, 0, 0.8), dist=2.6, views=((20, "three_q"),))
    lunge(rig)
    body.data.shape_keys.key_blocks["Scream"].value = 1.0
    preview_people.render(PREVIEWS / "maya_pounce", target=(0, -0.1, 0.9), dist=2.6,
                          views=((0, "front"), (70, "side")))
    stride(rig, RUN_KEYS[1][1:], True)
    preview_people.render(PREVIEWS / "maya_run", target=(0, -0.1, 0.9), dist=2.6, views=((70, "side"), (20, "front")))
    body.data.shape_keys.key_blocks["Scream"].value = 0.0
    talk(rig)
    preview_people.render(PREVIEWS / "maya_talk", target=(0, 0, 0.8), dist=2.6,
                          views=((0, "front"), (35, "three_q"), (90, "side")))
    talk(rig, glance=1.0)
    preview_people.render(PREVIEWS / "maya_talk_glance", target=(0, 0, 1.2), dist=1.6, views=((0, "front"),))
    body.data.shape_keys.key_blocks["Scream"].value = 1.0
    head = rig.matrix_world @ rig.pose.bones["head"].head
    preview_people.render(PREVIEWS / "maya_scream", target=tuple(head + Vector((0, -0.02, 0.06))), dist=0.6,
                          views=((10, "face"),), res=(640, 640))
    mh.clear_pose(rig)
    body.data.shape_keys.key_blocks["Scream"].value = 0.0


def main() -> None:
    mh.start()
    body, rig = mh.human(PHENOTYPE, rig="game_engine", skin="young_caucasian_female/young_caucasian_female.mhmat",
                         eyes="high-poly/high-poly.mhclo", eyebrows="eyebrow001/eyebrow001.mhclo",
                         eyelashes="eyelashes01/eyelashes01.mhclo", teeth="teeth_base/teeth_base.mhclo",
                         tongue="tongue01/tongue01.mhclo")
    mh.bake(body)
    mh.expression(body, "Scream", SCREAM)              # by vertex index: before anything is deleted
    mh.expression(body, "Speak", SPEAK)
    body.name = "Maya_Body"
    rig.name = "Maya_Rig"
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        for key, name in (("teeth_base", "Maya_Teeth"), ("tongue01", "Maya_Tongue")):
            if key in obj.name:
                obj.name = obj.data.name = name
                mh.follow_keys(obj, body, ("Scream", "Speak"))
                if name == "Maya_Teeth":
                    _ease_keys(obj, TEETH_FOLLOW)
    kameez, salwar = make_clothes(body, rig)
    mh.mouth_dark(body, rig, "Maya_Mouth", "maya_mouth")
    mh.strip_helpers(body)
    hair = make_hair(body, rig, [kameez, salwar])
    hc.preview_material(hair, mh.PEOPLE_TEXTURES / "maya_hair_albedo.png", HAIR_COLOUR)
    maps = sd.bake(body, mh.PEOPLE_TEXTURES, "maya", size=2048, kind="young")
    sd.pore_tile(mh.PEOPLE_TEXTURES / "skin_pores_normal.png")
    gone = mh.hide_covered(body, [kameez, salwar])
    print(f"  body: {gone} vertices under the clothes removed, {len(body.data.vertices)} left")
    parts = {"Maya_Body": "maya_skin"}
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj in (body, kameez, salwar, hair):
            continue
        for key, mat, name in (("high-poly", "maya_eyes", "Maya_Eyes"), ("eyebrow", "maya_brows", "Maya_Brows"),
                               ("eyelashes", "maya_lashes", "Maya_Lashes")):
            if key in obj.name:
                obj.name = obj.data.name = name
                parts[name] = mat
    for name, mat in parts.items():
        mh.name_material(bpy.data.objects[name], mat)
        mh.tidy(bpy.data.objects[name])
    for name, mat, colour in (("Maya_Teeth", "maya_teeth", (0.85, 0.82, 0.74)),
                              ("Maya_Tongue", "maya_tongue", (0.55, 0.25, 0.25))):
        obj = bpy.data.objects[name]
        obj.data.materials.clear()
        mh.name_material(obj, mat, colour)
    animate(rig, body)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        o.data.calc_loop_triangles()
        print(f"  {o.name}: {len(o.data.vertices)} verts, {len(o.data.loop_triangles)} tris, "
              f"{[s.material.name for s in o.material_slots]}")
    print(f"  total tris: {sum(len(o.data.loop_triangles) for o in meshes)}")
    mh.export([rig] + meshes, GLB, animated=True)
    mh.save_textures(TEXTURES)
    paint_face(body, bpy.data.objects["Maya_Eyes"], mh.PEOPLE_TEXTURES / "maya_skin_albedo.png")
    for skin in ("maya_skin_albedo.png", "maya_alive_skin_albedo.png"):
        hc.paint_scalp(body, mh.PEOPLE_TEXTURES / skin, HAIR_COLOUR, roots=hc.ROOTS[hair.name])
        sd.darken_with_cavity(mh.PEOPLE_TEXTURES / skin, maps["cavity"])
    maps["cavity"].unlink()                           # only for darkening the colour; not shipped
    for name, pose in (("standing", stand), ("lunging", lunge)):
        for anim in (rig.animation_data, body.data.shape_keys.animation_data):
            anim.use_nla = False
        pose(rig)
        eyes = _centre(bpy.data.objects["Maya_Eyes"])
        # Godot, in maya_ghost.tscn's frame (the model turned to face -Z): (-x, z, y).
        print(f"  eyes {name}: Godot ({-eyes.x:.3f}, {eyes.z:.3f}, {eyes.y:.3f})")
    mh.clear_pose(rig)
    for anim in (rig.animation_data, body.data.shape_keys.animation_data):
        anim.use_nla = True
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    if "--preview" in sys.argv:
        preview(meshes, rig, body)
    print("MAYA DONE")


if __name__ == "__main__":
    main()
