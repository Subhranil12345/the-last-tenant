"""Skin detail for The Last Tenant's people (owner, 11 Dec 2026: "high quality
and detailed all of them"). MakeHuman's skins (CC0) are colour only, so a
face lit from the side reads as plastic. This bakes, on the body's own UVs
(MakeHuman's layout, shared by every body made from its base mesh):

  normal     tangent space (OpenGL, Y up: what Godot expects): pores (a
             Voronoi of shallow pits, about 1.2 mm apart, deeper and wider on
             the nose, cheeks and forehead, faint on the lips and eyelids),
             a fine crosshatch of skin texture, vertical lines on the lips,
             a few faint lines on the forehead, rings round the neck, and
             creases over the knuckles
  roughness  greyscale: an oilier, shinier forehead, nose and chin, glossier
             lips, matte elsewhere
  cavity     greyscale ambient occlusion from the mesh (ears, nostrils, the
             eyes' corners, between the fingers), to darken the colour a little

Everything is evaluated in the body's object space at bake time, so it
does not stretch where the UV layout does, and it is continuous across UV
seams (each side samples the same point in space). Regions come from the
base mesh's vertex groups (lips, nose and the joints') turned into colour
attributes the bake material reads.

    import skin_detail
    skin_detail.bake(body, out_dir, "maya", size=2048, kind="young")

Cycles, CPU, a few samples: about a minute at 2048.
"""
import math
import pathlib

import bpy
import numpy as np
from mathutils import Vector

KINDS = {
    # The baked map holds what a 2048 map of the whole body can: the skin's
    # unevenness (cells of `pore_scale` per metre, `pores` deep), a fine
    # grain, lines (lips, forehead, knuckles) and the neck's rings, in
    # metres; `rough` the roughness away from the oily T zone. Pores proper
    # (about 1 mm) are below its texel: Godot tiles pore_tile() over it.
    "young": dict(pores=0.00022, pore_scale=300.0, fine=0.00010, lines=0.00018, rings=0.00020, rough=0.58),
    "gaunt": dict(pores=0.00018, pore_scale=240.0, fine=0.00016, lines=0.00045, rings=0.00045, rough=0.75),
}


def _group_weights(body: bpy.types.Object, names: tuple[str, ...]) -> np.ndarray:
    idx = {body.vertex_groups[n].index for n in names if n in body.vertex_groups}
    w = np.zeros(len(body.data.vertices), dtype=np.float32)
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in idx:
                w[v.index] = max(w[v.index], g.weight)
    return w


def _joint_centres(body: bpy.types.Object, prefix: str) -> list[Vector]:
    out = []
    for g in body.vertex_groups:
        if g.name.startswith(prefix):
            ids = [v.index for v in body.data.vertices if any(x.group == g.index and x.weight > 0.5 for x in v.groups)]
            if ids:
                out.append(sum((body.data.vertices[i].co for i in ids), Vector()) / len(ids))
    return out


def _smooth(body: bpy.types.Object, values: np.ndarray, passes: int) -> np.ndarray:
    """Averages a per-vertex value over its neighbours `passes` times."""
    edges = np.empty(len(body.data.edges) * 2, dtype=np.int64)
    body.data.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    v = values.astype(np.float64)
    for _ in range(passes):
        acc = v.copy()
        cnt = np.ones_like(v)
        np.add.at(acc, edges[:, 0], v[edges[:, 1]])
        np.add.at(acc, edges[:, 1], v[edges[:, 0]])
        np.add.at(cnt, edges[:, 0], 1)
        np.add.at(cnt, edges[:, 1], 1)
        v = acc / cnt
    return v.astype(np.float32)


def regions(body: bpy.types.Object) -> dict[str, np.ndarray]:
    """Per-vertex masks (0..1): face (the T zone and cheeks: big pores),
    lips, eyelids, tzone (oily), forehead, neck, knuckles."""
    co = np.array([v.co for v in body.data.vertices], dtype=np.float32)
    lips = _smooth(body, _group_weights(body, ("lips",)), 2)
    head = _group_weights(body, ("head",))
    nose = None
    # The nose, chin and forehead from the head's own shape: the face is the
    # front of the head (people face -Y).
    hv = co[head > 0.5]
    lo, hi = hv.min(axis=0), hv.max(axis=0)
    depth = np.clip((hi[1] - co[:, 1]) / (hi[1] - lo[1]), 0, 1)          # 0 back of the head, 1 the nose's tip
    height = np.clip((co[:, 2] - lo[2]) / (hi[2] - lo[2]), 0, 1)
    cx = (lo[0] + hi[0]) / 2
    half = (hi[0] - lo[0]) / 2
    across = np.clip(np.abs(co[:, 0] - cx) / half, 0, 1)
    front = np.clip((depth - 0.62) / 0.25, 0, 1) * (head > 0.5)
    face = front * np.clip(1.0 - (height < 0.12) * 1.0, 0, 1)
    tzone = face * np.clip(1.0 - across / 0.35, 0, 1) * np.clip((height - 0.3) / 0.2, 0, 1)
    nose = face * np.clip(1.0 - across / 0.22, 0, 1) * np.exp(-((height - 0.5) / 0.12) ** 2)
    forehead = face * np.clip((height - 0.66) / 0.08, 0, 1) * np.clip(1.0 - (height - 0.85) / 0.08, 0, 1)
    eyes = [c for c in _joint_centres(body, "joint-l-eye") + _joint_centres(body, "joint-r-eye") if True]
    lids = np.zeros(len(co), dtype=np.float32)
    for c in eyes[:2] if len(eyes) >= 2 else eyes:
        d = np.linalg.norm(co - np.array(c), axis=1)
        lids = np.maximum(lids, np.clip(1.0 - (d - 0.012) / 0.008, 0, 1))
    neck = _group_weights(body, ("neck_01",)) if "neck_01" in body.vertex_groups else np.zeros(len(co), np.float32)
    knuckles = np.zeros(len(co), dtype=np.float32)
    for c in _joint_centres(body, "joint-l-finger-") + _joint_centres(body, "joint-r-finger-"):
        d = np.linalg.norm(co - np.array(c), axis=1)
        knuckles = np.maximum(knuckles, np.clip(1.0 - d / 0.011, 0, 1))
    return {"face": _smooth(body, face, 3), "lips": lips, "lids": _smooth(body, lids, 2),
            "tzone": _smooth(body, np.maximum(tzone, nose), 3), "forehead": _smooth(body, forehead, 3),
            "neck": _smooth(body, neck, 2), "knuckles": _smooth(body, knuckles, 1)}


def _attribute(body: bpy.types.Object, name: str, values: np.ndarray) -> None:
    attr = body.data.color_attributes.get(name) or body.data.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    rgba = np.repeat(values[:, None], 4, axis=1).astype(np.float32)
    rgba[:, 3] = 1.0
    attr.data.foreach_set("color", rgba.ravel())


def _node(nt, kind: str, **inputs):
    n = nt.nodes.new(kind)
    for k, v in inputs.items():
        if k in n.inputs:
            n.inputs[k].default_value = v
        else:
            setattr(n, k, v)
    return n


def _material(body: bpy.types.Object, kind: dict) -> bpy.types.Material:
    """The bake material: a height built from noise in object space and the
    region attributes, into a Bump on a Principled BSDF; its Emission is the
    roughness (baked as EMIT)."""
    mat = bpy.data.materials.new("SkinDetailBake")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    coord = nt.nodes.new("ShaderNodeTexCoord")

    def attr(name):
        a = nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = name
        return a.outputs["Fac"]

    def math_(op, *args, clamp=False):
        m = nt.nodes.new("ShaderNodeMath")
        m.operation = op
        m.use_clamp = clamp
        for i, x in enumerate(args):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                m.inputs[i].default_value = x
            else:
                nt.links.new(x, m.inputs[i])
        return m.outputs[0]

    obj = coord.outputs["Object"]
    face, lips, lids, tzone, forehead, neck, knuckles = (attr(n) for n in ("face", "lips", "lids", "tzone", "forehead",
                                                                            "neck", "knuckles"))
    # Pores: Voronoi F1 distance, a pit where it is small.
    vor = _node(nt, "ShaderNodeTexVoronoi", feature="F1", distance="EUCLIDEAN")
    vor.voronoi_dimensions = "3D"
    vor.inputs["Scale"].default_value = kind["pore_scale"]
    vor.inputs["Randomness"].default_value = 0.9
    nt.links.new(obj, vor.inputs["Vector"])
    pit = math_("SUBTRACT", 1.0, math_("MULTIPLY", vor.outputs["Distance"], 3.2), clamp=True)
    pit = math_("POWER", pit, 2.0)
    pore_amount = math_("MULTIPLY_ADD", face, 1.4, 0.55)                  # bigger on the face
    pore_amount = math_("MULTIPLY", pore_amount, math_("SUBTRACT", 1.0, math_("MULTIPLY", math_("ADD", lips, lids), 0.85), clamp=True))
    pores = math_("MULTIPLY", math_("MULTIPLY", pit, pore_amount), -1.0)
    # Fine crosshatch: two stretched noises.
    fine = _node(nt, "ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 1400.0
    fine.inputs["Detail"].default_value = 3.0
    nt.links.new(obj, fine.inputs["Vector"])
    fine_h = math_("SUBTRACT", fine.outputs["Fac"], 0.5)
    # Lips: vertical lines (a wave along x).
    wave = _node(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
    wave.inputs["Scale"].default_value = 260.0
    wave.inputs["Distortion"].default_value = 6.0
    wave.inputs["Detail"].default_value = 2.0
    nt.links.new(obj, wave.inputs["Vector"])
    lip_lines = math_("MULTIPLY", math_("SUBTRACT", wave.outputs["Fac"], 0.5), lips)
    # Forehead: a few faint horizontal lines (bands along z).
    fwave = _node(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="Z")
    fwave.inputs["Scale"].default_value = 70.0
    fwave.inputs["Distortion"].default_value = 3.0
    nt.links.new(obj, fwave.inputs["Vector"])
    brow_lines = math_("MULTIPLY", math_("POWER", fwave.outputs["Fac"], 6.0), forehead)
    # Neck rings and knuckle creases: bands along z / a fine noise.
    nwave = _node(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="Z")
    nwave.inputs["Scale"].default_value = 45.0
    nwave.inputs["Distortion"].default_value = 2.0
    nt.links.new(obj, nwave.inputs["Vector"])
    rings = math_("MULTIPLY", math_("POWER", nwave.outputs["Fac"], 8.0), neck)
    kn = _node(nt, "ShaderNodeTexNoise")
    kn.inputs["Scale"].default_value = 700.0
    kn.inputs["Detail"].default_value = 4.0
    kn.inputs["Distortion"].default_value = 1.5
    nt.links.new(obj, kn.inputs["Vector"])
    creases = math_("MULTIPLY", math_("POWER", kn.outputs["Fac"], 3.0), knuckles)

    height = math_("MULTIPLY", pores, kind["pores"])
    height = math_("MULTIPLY_ADD", fine_h, kind["fine"], height)
    height = math_("MULTIPLY_ADD", lip_lines, kind["lines"], height)
    height = math_("MULTIPLY_ADD", brow_lines, -kind["lines"], height)
    height = math_("MULTIPLY_ADD", rings, -kind["rings"], height)
    height = math_("MULTIPLY_ADD", creases, -kind["lines"] * 1.5, height)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 1.0
    bump.inputs["Distance"].default_value = 1.0
    try:
        bump.invert = False
    except AttributeError:
        pass
    nt.links.new(height, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    # Roughness: base, less on the T zone and the lips.
    rough = math_("SUBTRACT", kind["rough"], math_("MULTIPLY", tzone, 0.16))
    rough = math_("SUBTRACT", rough, math_("MULTIPLY", lips, 0.22))
    rough = math_("ADD", rough, math_("MULTIPLY", pit, 0.04))
    emit = nt.nodes.new("ShaderNodeEmission")
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    for i in range(3):
        nt.links.new(rough, comb.inputs[i])
    nt.links.new(comb.outputs[0], emit.inputs["Color"])
    mat["roughness_emit"] = emit.name
    mat["bsdf"] = bsdf.name
    mat["out"] = out.name
    return mat


def _image(name: str, size: int) -> bpy.types.Image:
    img = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    return img


def bake(body: bpy.types.Object, out_dir: pathlib.Path, prefix: str, *, size: int = 2048, kind: str = "young",
         samples: int = 8) -> dict[str, pathlib.Path]:
    """Bakes <prefix>_skin_normal.png, _roughness.png and _cavity.png for
    `body` into `out_dir`. The body is left as it was (a copy is baked)."""
    k = KINDS[kind]
    scene = bpy.context.scene
    prev_engine = scene.render.engine
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.render.bake.margin = 12
    scene.render.bake.use_selected_to_active = False
    tmp = body.copy()
    tmp.data = body.data.copy()
    tmp.name = "SkinDetailBake"
    scene.collection.objects.link(tmp)
    tmp.modifiers.clear()
    if tmp.data.shape_keys:
        tmp.shape_key_clear()
    for name, values in regions(tmp).items():
        _attribute(tmp, name, values)
    mat = _material(tmp, k)
    tmp.data.materials.clear()
    tmp.data.materials.append(mat)
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    nt.nodes.active = tex
    for o in scene.objects:
        o.select_set(False)
    tmp.select_set(True)
    bpy.context.view_layer.objects.active = tmp
    hidden = [o for o in scene.objects if o is not tmp and not o.hide_render]
    for o in hidden:                                  # hair, eyes, clothes: no shadow on the skin's own maps
        o.hide_render = True
    world = scene.world or bpy.data.worlds.new("Bake")
    scene.world = world
    world.light_settings.distance = 0.025             # the cavity: creases, not the shade of nearby limbs
    tmp.data.uv_layers.active = tmp.data.uv_layers[0]
    out_dir.mkdir(parents=True, exist_ok=True)
    paths = {}

    def save(img, key):
        p = out_dir / f"{prefix}_skin_{key}.png"
        img.filepath_raw = str(p)
        img.file_format = "PNG"
        img.save()
        paths[key] = p
        print(f"  baked {p.name}")

    # Normal (tangent space, OpenGL: +Y green up).
    img = _image(f"{prefix}_skin_normal", size)
    tex.image = img
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", normal_r="POS_X", normal_g="POS_Y", normal_b="POS_Z",
                        margin=12, use_clear=True)
    save(img, "normal")
    # Roughness (the emission).
    emit = nt.nodes[mat["roughness_emit"]]
    nt.links.new(emit.outputs[0], nt.nodes[mat["out"]].inputs["Surface"])
    img = _image(f"{prefix}_skin_roughness", size)
    tex.image = img
    bpy.ops.object.bake(type="EMIT", margin=12, use_clear=True)
    save(img, "roughness")
    # Cavity (ambient occlusion from the mesh itself).
    scene.cycles.samples = max(samples, 32)
    img = _image(f"{prefix}_skin_cavity", size)
    tex.image = img
    bpy.ops.object.bake(type="AO", margin=12, use_clear=True)
    save(img, "cavity")
    bpy.data.objects.remove(tmp)
    bpy.data.materials.remove(mat)
    for o in hidden:
        o.hide_render = False
    scene.render.engine = prev_engine
    return paths


def darken_with_cavity(texture: pathlib.Path, cavity: pathlib.Path, amount: float = 0.35) -> None:
    """Multiplies a colour texture by its cavity (1 - amount * (1 - ao)), so
    ears, nostrils and creases are a little darker."""
    img = bpy.data.images.load(str(texture), check_existing=False)
    ao = bpy.data.images.load(str(cavity), check_existing=False)
    w, h = img.size
    if tuple(ao.size) != (w, h):
        ao.scale(w, h)
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    a = np.empty(w * h * 4, dtype=np.float32)
    ao.pixels.foreach_get(a)
    px = px.reshape(-1, 4)
    k = 1.0 - amount * (1.0 - a.reshape(-1, 4)[:, :1])
    px[:, :3] *= k
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = str(texture)
    img.file_format = "PNG"
    img.save()
    print(f"  {texture.name} darkened by its cavity")


def pore_tile(path: pathlib.Path, size: int = 512, cells: int = 26, seed: int = 5, depth: float = 1.0) -> None:
    """A tiling normal map of pores (OpenGL, Y up) for Godot to repeat over
    the skin: `cells` x `cells` jittered pits of varied size and depth on a
    fine grain, wrapping at its edges."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    height = np.zeros((size, size), dtype=np.float32)
    n = cells
    pts = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2) + rng.uniform(0.15, 0.85, (n * n, 2))) / n
    radius = rng.uniform(0.18, 0.42, n * n) / n
    deep = rng.uniform(0.4, 1.0, n * n)
    for (px, py), r, d in zip(pts, radius, deep):
        dx = (xx - px + 0.5) % 1.0 - 0.5
        dy = (yy - py + 0.5) % 1.0 - 0.5
        q = np.sqrt(dx * dx + dy * dy) / r
        height -= d * np.clip(1.0 - q * q, 0, None) ** 2
    freq = np.fft.fftfreq(size)
    fx, fy = np.meshgrid(freq, freq)
    f = np.sqrt(fx * fx + fy * fy)
    grain = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) * np.exp(-(f * size / 60.0) ** 2)))
    height += 0.25 * grain / (np.abs(grain).max() + 1e-6)
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    k = 2.2 * depth
    nx, ny, nz = -gx * k, gy * k, np.ones_like(gx)       # image rows run down: +V is up, so dy flips
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    rgb = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
    img = bpy.data.images.new(path.stem, size, size, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((size, size, 4), dtype=np.float32)
    px[..., :3] = rgb[::-1]                              # Blender's rows start at the bottom
    img.pixels.foreach_set(px.ravel())
    path.parent.mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    print(f"  pore tile {path.name}: {size} px, {n * n} pores")
