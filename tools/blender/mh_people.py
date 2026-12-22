"""One MetaHuman character assembled for the game (tools/blender/mh_kit.py
has the steps; build_protagonist.py, build_maya.py ... call assemble()).

assemble(key, name, spec) returns a Person: the armature (the body's
skeleton plus two eye bones), the body mesh(es), the head's parts (skin,
teeth, eyes, lashes, eye shell), hair and brow cards fitted and bound to the
head bone, every material named for the Godot library (`<prefix>_<part>`,
assets/materials/kit/), and the head's expressions baked as shape keys
(spec["expressions"]: name -> pose function on the face rig).
"""
import math
import pathlib
from dataclasses import dataclass, field

import bmesh
import bpy
from mathutils import Vector

import mh_kit as mk

TEXTURES = mk.PEOPLE_TEXTURES


@dataclass
class Person:
    name: str
    rig: bpy.types.Object
    body: bpy.types.Object
    body_hi: bpy.types.Object | None
    head: dict[str, bpy.types.Object]
    hair: list[bpy.types.Object] = field(default_factory=list)
    materials: dict[str, str] = field(default_factory=dict)      # object name -> material name

    def meshes(self) -> list[bpy.types.Object]:
        return [o for o in [self.body, *self.head.values(), *self.hair] if o is not None]


def _join(objs: list[bpy.types.Object], name: str) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = out.data.name = name
    return out


def drop_degenerate(obj: bpy.types.Object) -> int:
    """Deletes faces with no area (and what only they used)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bad = [f for f in bm.faces if f.calc_area() < 1e-8]
    if bad:
        bmesh.ops.delete(bm, geom=bad, context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(obj.data)
        obj.data.update()
    bm.free()
    return len(bad)


def assemble(key: str, name: str, prefix: str, spec: dict) -> Person:
    """spec: body_lod, head_lod, hair (groom, lod), brows (groom, lod),
    expressions {shape name: function(head_rig)}, keep_body_hi (LOD0 too)."""
    src = mk.EXPORTS / key
    body_lods = (spec.get("body_lod", 1),) + ((0,) if spec.get("keep_body_hi") else ())
    body_rig, body = mk.load_skeletal(src / f"fbx/{key.title()}_Body.fbx", tuple(sorted(set(body_lods))))
    head_lod = spec.get("head_lod", 1)
    head_rig, head = mk.load_skeletal(src / f"fbx/{key.title()}_Head.fbx", tuple(sorted({0, head_lod})))

    cards = []
    for kind in ("hair", "brows"):
        if spec.get(kind):
            groom, lod = spec[kind]
            # Every card group of the groom (long hair has two: the layer
            # under, the long strands over).
            groups = [mk.load_static(f) for f in sorted((src / "grooms" / groom).glob(f"{groom}_CardsMesh_Group*_LOD{lod}.fbx"))]
            if not groups:
                raise RuntimeError(f"{groom}: no card meshes for LOD{lod}")
            # Blender joins UV layers by name. Unreal calls the first (atlas)
            # layer LightMapUV on some groups and UVmap_0 on others.
            for group in groups[1:]:
                group.data.uv_layers[0].name = groups[0].data.uv_layers[0].name
            obj = groups[0] if len(groups) == 1 else _join(groups, f"{name}_{kind.title()}")
            obj.name = obj.data.name = f"{name}_{kind.title()}"
            # MetaHuman's card meshes carry a few duplicate vertices and a few
            # faces wound against their neighbours (validate_assets.py, 12 Dec
            # 2026): welded, and each card's faces wound one way.
            mk.weld(obj, 1e-5)
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            if len(groups) > 1:
                # The straight groom also exports an empty ribbon: all
                # its corners point at the transparent origin of the atlas.
                atlas = bm.loops.layers.uv[0]
                empty = [f for f in bm.faces if all(loop[atlas].uv.length_squared == 0 for loop in f.loops)]
                if empty:
                    bmesh.ops.delete(bm, geom=empty, context="FACES")
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
            bm.to_mesh(obj.data)
            bm.free()
            cards.append(obj)
    if cards:
        archetype = mk.load_static(src / "grooms/MH_Groom_Head.fbx")
        mk.fit_to_head(cards, archetype, head[0])
        bpy.data.objects.remove(archetype)

    game_head = head[head_lod]
    for obj in (game_head, *body.values()):
        print(f"  {obj.name}: {mk.weld(obj)} seam vertices welded")
        # The recast heads (13 Dec 2026) came with a zero-area face each
        # (head, teeth): dropped before the shapes are baked.
        dropped = drop_degenerate(obj)
        if dropped:
            print(f"  {obj.name}: {dropped} zero-area face(s) dropped")
    for shape, pose in spec.get("expressions", {}).items():
        mk.clear_pose(head_rig)
        pose(head_rig)
        mk.bake_shape(game_head, shape)
    mk.clear_pose(head_rig)

    mk.add_eye_bones(body_rig, head_rig)
    parts = mk.split_slots(game_head, mk.HEAD_SLOTS)
    # Left out: the saliva, the tear line, the eye's edge and the eye shell
    # (MetaHuman's occlusion layer over the eyes): thin translucent layers a
    # hair off the eyes and lids that need Unreal's own shaders, and would
    # share their planes (ZFightAudit).
    for gone in ("saliva", "tearline", "eyeedge", "eyeshell"):
        if gone in parts:
            bpy.data.objects.remove(parts.pop(gone))
    for part in parts.values():
        mk.onto_body(part, head_rig, body_rig)
        mk.drop_unused_groups(part)
    eyes = _join([parts.pop("eye_l"), parts.pop("eye_r")], f"{name}_Eyes")
    head_parts = {"skin": parts["skin"], "eyes": eyes, "teeth": parts["teeth"], "lashes": parts["lashes"]}
    for part, obj in head_parts.items():
        obj.name = obj.data.name = f"{name}_{'Head' if part == 'skin' else part.title()}"

    for lod, obj in head.items():
        if lod != head_lod:            # the game LOD was split into parts (and removed)
            bpy.data.objects.remove(obj)
    bpy.data.objects.remove(head_rig)

    game_body = body[spec.get("body_lod", 1)]
    game_body.name = game_body.data.name = f"{name}_Body"
    body_hi = body.get(0) if spec.get("keep_body_hi") and spec.get("body_lod", 1) != 0 else None
    if body_hi is not None:
        body_hi.name = body_hi.data.name = f"{name}_BodyHi"
    body_rig.name = body_rig.data.name = f"{name}_Rig"
    for obj in cards:
        mk.bind_rigid(obj, body_rig, "head")

    person = Person(name, body_rig, game_body, body_hi, head_parts, cards)
    names = {game_body.name: f"{prefix}_body", head_parts["skin"].name: f"{prefix}_skin",
             head_parts["eyes"].name: f"{prefix}_eyes", head_parts["teeth"].name: f"{prefix}_teeth",
             head_parts["lashes"].name: f"{prefix}_lashes"}
    for obj in cards:
        names[obj.name] = f"{prefix}_{obj.name.rsplit('_', 1)[1].lower()}"
    if body_hi is not None:
        names[body_hi.name] = f"{prefix}_body"
    for obj_name, mat in names.items():
        mk.name_material(bpy.data.objects[obj_name], mat)
    person.materials = names
    return person


# --- Preview materials (Blender only; the game's are assets/materials/kit/*.tres) ---

def _image(path: pathlib.Path, colour: bool = True) -> bpy.types.Image:
    image = bpy.data.images.load(str(path), check_existing=True)
    if not colour:
        image.colorspace_settings.name = "Non-Color"
    return image


def preview_material(mat: bpy.types.Material, albedo: str | None = None, normal: str | None = None,
                     rough: str | None = None, colour=(0.5, 0.5, 0.5), roughness: float = 0.5,
                     alpha: bool = False, sss: float = 0.0, sss_radius=(0.010, 0.004, 0.0025),
                     specular: float = 0.5, sheen: float = 0.0) -> None:
    """Principled BSDF from the game's textures (assets/textures/people/)."""
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    p = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(p.outputs[0], out.inputs[0])
    p.inputs["Base Color"].default_value = (*colour, 1.0)
    p.inputs["Roughness"].default_value = roughness
    p.inputs["Specular IOR Level"].default_value = specular
    if sheen:
        p.inputs["Sheen Weight"].default_value = sheen
    if albedo:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _image(TEXTURES / albedo)
        nt.links.new(t.outputs["Color"], p.inputs["Base Color"])
        if alpha:
            nt.links.new(t.outputs["Alpha"], p.inputs["Alpha"])
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _image(TEXTURES / normal, colour=False)
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    if rough:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _image(TEXTURES / rough, colour=False)
        nt.links.new(t.outputs["Color"], p.inputs["Roughness"])
    if sss:
        p.inputs["Subsurface Weight"].default_value = sss
        p.inputs["Subsurface Radius"].default_value = sss_radius
        p.inputs["Subsurface Scale"].default_value = 1.0


def skin_previews(person: Person, prefix: str) -> None:
    m = bpy.data.materials
    preview_material(m[f"{prefix}_skin"], f"{prefix}_face_albedo.jpg", f"{prefix}_face_normal.png",
                     f"{prefix}_face_rough.png", sss=0.25)
    preview_material(m[f"{prefix}_body"], f"{prefix}_body_albedo.jpg", f"{prefix}_body_normal.png",
                     f"{prefix}_body_rough.png", sss=0.2)
    preview_material(m[f"{prefix}_eyes"], f"{prefix}_eyes.jpg", roughness=0.05)
    preview_material(m[f"{prefix}_teeth"], f"{prefix}_teeth.jpg", roughness=0.3)
    preview_material(m[f"{prefix}_lashes"], f"{prefix}_lashes.png", alpha=True, roughness=0.6)
    if f"{prefix}_eyeshell" in m:
        preview_material(m[f"{prefix}_eyeshell"], colour=(0.0, 0.0, 0.0), roughness=1.0)
        nt = m[f"{prefix}_eyeshell"].node_tree
        next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Alpha"].default_value = 0.0
    for kind in ("hair", "brows"):
        if f"{prefix}_{kind}" in m:
            preview_material(m[f"{prefix}_{kind}"], f"{prefix}_{kind}.png", alpha=True, roughness=0.45)


# --- Renders ----------------------------------------------------------------------

def studio(gpu: bool = True) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    if gpu:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = dev.type == "OPTIX"
        scene.cycles.device = "GPU"
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.045, 0.045, 0.05, 1.0)
    for lname, loc, energy, size in (("Key", (-1.0, -1.6, 2.3), 260, 0.8), ("Fill", (1.4, -1.2, 1.6), 70, 1.0),
                                     ("Rim", (0.4, 1.6, 2.2), 160, 0.6)):
        light = bpy.data.lights.new(lname, "AREA")
        light.energy = energy
        light.size = size
        obj = bpy.data.objects.new(f"Preview{lname}", light)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0.0, 0.0, 1.2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(cam)
    scene.camera = cam


def shoot(path: pathlib.Path, target: Vector, angle: float, distance: float, lens: float,
          size=(900, 1100), lift: float = 0.0) -> None:
    scene = bpy.context.scene
    cam = scene.camera
    cam.data.lens = lens
    a = math.radians(angle)
    cam.location = target + Vector((math.sin(a) * distance, -math.cos(a) * distance, lift))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.filepath = str(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)
