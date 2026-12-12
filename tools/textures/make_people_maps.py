"""The game's skin, eye and hair maps for the MetaHuman people, from what
tools/unreal/build_characters.py exported (art_source/metahuman/<key>/).

    python tools/textures/make_people_maps.py [him maya occupant]

Writes assets/textures/people/<prefix>_*.png:
  face_albedo   the 4K face colour; under the baked groom coverage (stubble,
                brows, the scalp under the hair) darkened toward the hair's
                colour, as MetaHuman's skin material does with its baked
                grooms; cavities darkened a little
  face_normal   4K, green flipped (Unreal writes DirectX normals; Godot and
                Blender read OpenGL)
  face_rough    roughness: the G of the DCC package's SRMF map
  body_albedo   the DCC package's body colour (2K: it carries the skin tone,
                which the 4K body map leaves to MetaHuman's material) with
                the 4K map's detail laid over it
  body_normal   4K, green flipped
  body_rough    as the face's
  eyes          the DCC eye map, its iris recoloured to the character's
  teeth         the DCC teeth map
  lashes        the DCC lash map (its alpha is the lashes)
  hair, brows   card colour and alpha from the groom's card atlas: R is the
                strands' coverage, G runs root to tip, B is depth (measured
                12 Dec 2026)

Runs in the system Python (Pillow, numpy), not Blender.
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "art_source" / "metahuman"
OUT = ROOT / "assets" / "textures" / "people"

CHARACTERS = {
    "him": {
        "prefix": "protagonist",
        "hair": "Hair_S_Messy", "brows": "Eyebrows_M_Natural",
        "stubble": ["Beard_S_Stubble", "Mustache_S_Stubble"],
        # Black hair, a little warm (linear-ish sRGB values).
        "hair_colour": (0.035, 0.027, 0.022),
        "stubble_strength": 0.55, "scalp_strength": 0.55, "brow_strength": 0.35,
        "iris": (0.032, 0.017, 0.008),       # dark brown (0.2/0.11/0.05 read amber, 0.065/0.034/0.016 mid brown; 12 Dec 2026)
    },
    "maya": {
        "prefix": "maya",
        "hair": "Hair_L_Straight", "brows": "Eyebrows_M_Fine",
        "stubble": [],
        "hair_colour": (0.03, 0.024, 0.02),
        "stubble_strength": 0.0, "scalp_strength": 0.6, "brow_strength": 0.3,
        "iris": (0.038, 0.02, 0.009),
    },
    "occupant": {"prefix": "occupant", "hair": None, "brows": None, "stubble": [],
                 "hair_colour": (0.02, 0.02, 0.02), "stubble_strength": 0.0, "scalp_strength": 0.0,
                 "brow_strength": 0.0, "iris": (0.1, 0.1, 0.1)},
}


def load(path: pathlib.Path, size: int | None = None) -> np.ndarray:
    image = Image.open(path).convert("RGBA")
    if size and image.size != (size, size):
        image = image.resize((size, size), Image.LANCZOS)
    return np.asarray(image).astype(np.float32) / 255.0


def save(rgb: np.ndarray, name: str, alpha: np.ndarray | None = None, size: int | None = None) -> None:
    """Colour maps (.jpg) at JPEG quality 95, the rest PNG: the 4K skins as
    PNG came to 213 MB (12 Dec 2026), a lot for Git LFS; normals stay PNG
    (JPEG's blocks show in the light). `size` scales the map down."""
    OUT.mkdir(parents=True, exist_ok=True)
    data = np.clip(rgb, 0.0, 1.0)
    if alpha is not None:
        data = np.dstack([data, np.clip(alpha, 0.0, 1.0)])
    mode = "RGBA" if data.shape[-1] == 4 else "RGB"
    image = Image.fromarray((data * 255.0 + 0.5).astype(np.uint8), mode)
    if size and image.size[0] > size:
        image = image.resize((size, size), Image.LANCZOS)
    if name.endswith(".jpg"):
        image.convert("RGB").save(OUT / name, quality=95, subsampling=0)
    else:
        image.save(OUT / name, optimize=True)
    print(f"  {name}: {image.size[0]}x{image.size[1]}")


def to_linear(c: np.ndarray) -> np.ndarray:
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def coverage(path: pathlib.Path, size: int) -> np.ndarray:
    """A baked groom's coverage (its B channel), at size."""
    return load(path, size)[..., 2]


def flip_green(normal: np.ndarray) -> np.ndarray:
    out = normal[..., :3].copy()
    out[..., 1] = 1.0 - out[..., 1]
    return out


def face(key: str, spec: dict) -> None:
    src = SRC / key
    albedo = load(src / "textures" / "T_Face_Basecolor.png")
    size = albedo.shape[0]
    lin = to_linear(albedo[..., :3])
    hair = np.array(spec["hair_colour"], dtype=np.float32)
    layers = []
    if spec["hair"]:
        layers.append((src / "grooms" / spec["hair"] / f"{spec['hair']}_baked.tga", spec["scalp_strength"]))
    if spec["brows"]:
        layers.append((src / "grooms" / spec["brows"] / f"{spec['brows']}_baked.tga", spec["brow_strength"]))
    for name in spec["stubble"]:
        layers.append((src / "grooms" / name / f"{name}_baked.tga", spec["stubble_strength"]))
    for path, strength in layers:
        if strength <= 0.0 or not path.exists():
            continue
        c = coverage(path, size)[..., None] * strength
        lin = lin * (1.0 - c) + hair * c
    cavity = load(src / "textures" / "T_Face_Cavity.png", size)[..., 0:1]
    lin *= 0.8 + 0.2 * np.clip(cavity * 2.0, 0.0, 1.0)
    save(to_srgb(lin), f"{spec['prefix']}_face_albedo.jpg")
    save(flip_green(load(src / "textures" / "T_Face_Normal.png")), f"{spec['prefix']}_face_normal.png")
    srmf = load(next((src / "dcc").glob("*/Maps/Head_SRMF.png")))
    save(np.repeat(srmf[..., 1:2], 3, axis=2), f"{spec['prefix']}_face_rough.png")


def body(key: str, spec: dict) -> None:
    src = SRC / key
    detail = load(src / "textures" / "T_Body_Body_Basecolor.png")
    size = detail.shape[0]
    tone = load(next((src / "dcc").glob("*/Maps/Body_Basecolor.png")), size)
    # Detail = the 4K map over its own blur (so its low frequencies, the
    # neutral grey MetaHuman tints, drop out); tone = the DCC colour.
    d_lin = to_linear(detail[..., :3])
    blurred = np.asarray(Image.fromarray((detail[..., :3] * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(radius=size / 256))).astype(np.float32) / 255.0
    ratio = d_lin / np.maximum(to_linear(blurred), 1e-3)
    lin = to_linear(tone[..., :3]) * np.clip(ratio, 0.5, 1.6)
    save(to_srgb(lin), f"{spec['prefix']}_body_albedo.jpg")
    save(flip_green(load(src / "textures" / "T_Body_Body_Normal.png")), f"{spec['prefix']}_body_normal.png", size=2048)
    srmf = load(next((src / "dcc").glob("*/Maps/Body_SRMF.png")))
    save(np.repeat(srmf[..., 1:2], 3, axis=2), f"{spec['prefix']}_body_rough.png")


def eyes(key: str, spec: dict) -> None:
    src = next((SRC / key / "dcc").glob("*/Maps"))
    eye = load(src / "Eyes_Color.png")
    h, w = eye.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot((x + 0.5) / w - 0.5, (y + 0.5) / h - 0.5)
    lum = eye[..., :3].mean(axis=2)
    # The iris: the dark disc round the middle; its edge where it brightens.
    radial = np.array([lum[(r >= a) & (r < a + 0.005)].mean() for a in np.arange(0.0, 0.5, 0.005)])
    edge = 0.005 * int(np.argmax(radial > 0.5 * (radial.max() + radial[:10].mean())))
    mask = np.clip((edge - r) / 0.012, 0.0, 1.0)[..., None]
    lin = to_linear(eye[..., :3])
    # The iris's own light and dark (fibres, the pupil black) kept, its hue
    # the character's: tint scaled by brightness relative to the iris ring.
    lum_lin = lin.mean(axis=2, keepdims=True)
    ring = (r > edge * 0.55) & (r < edge * 0.95)
    iris = np.array(spec["iris"], dtype=np.float32) * lum_lin / max(float(lum_lin[ring].mean()), 1e-4)
    lin = lin * (1.0 - mask) + iris * mask
    save(to_srgb(lin), f"{spec['prefix']}_eyes.jpg")
    print(f"    iris edge at r = {edge:.3f} of the map")
    teeth = load(src / "Teeth_Color.png")
    save(teeth[..., :3], f"{spec['prefix']}_teeth.jpg")
    lashes = load(src / "Eyelashes_Color.png")
    save(lashes[..., :3], f"{spec['prefix']}_lashes.png", alpha=lashes[..., 3])


def cards(key: str, spec: dict, groom: str | None, name: str) -> None:
    if not groom:
        return
    atlas = load(SRC / key / "grooms" / groom / f"{groom}_CardsAtlas_Attribute.tga")
    cover, along, depth = atlas[..., 0], atlas[..., 1], atlas[..., 2]
    base = np.array(spec["hair_colour"], dtype=np.float32)
    # A little lighter toward the tips, darker deep in the clump.
    shade = (0.75 + 0.45 * along) * (0.7 + 0.3 * depth)
    lin = base * shade[..., None]
    save(to_srgb(lin), f"{spec['prefix']}_{name}.png", alpha=cover)


def main() -> int:
    keys = sys.argv[1:] or list(CHARACTERS)
    for key in keys:
        spec = CHARACTERS[key]
        if not (SRC / key).exists():
            print(f"{key}: not exported yet ({SRC / key})")
            continue
        print(f"{key}:")
        face(key, spec)
        body(key, spec)
        eyes(key, spec)
        cards(key, spec, spec["hair"], "hair")
        cards(key, spec, spec["brows"], "brows")
    return 0


if __name__ == "__main__":
    sys.exit(main())
