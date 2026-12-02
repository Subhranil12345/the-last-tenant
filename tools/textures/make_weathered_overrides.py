"""Aged versions of Poly Haven model textures that are too clean for a building
left to the damp, written where the model fetch script looks for an albedo of
our own:

  art_source/texture_overrides/<material>_albedo.png

Usage (from the project root), then re-run the fetch so the library copy is
replaced, and import:

    python tools/textures/make_weathered_overrides.py
    python tools/models/fetch_polyhaven_models.py household

The source is the model's own albedo in art_source/polyhaven/, so the grain,
the knots and the screws are the photograph's: only its colour is aged. Every
texture is seeded, so the files are reproducible.

  steel_frame_shelves_01   the steel rack's boards are fresh orange pine; here
                           they are grey-brown, dull and water-stained, as
                           boards are after years in a damp room. The steel is
                           left as it is.
"""
import pathlib

import numpy as np
from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / "art_source" / "polyhaven"
OVERRIDES = ROOT / "art_source" / "texture_overrides"


def smoothstep(lo: float, hi: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def noise(rng: np.random.Generator, size: tuple[int, int], cell: int) -> np.ndarray:
    """Smooth noise, 0..1: random values every `cell` pixels, interpolated."""
    w, h = size
    small = rng.random((h // cell + 2, w // cell + 2)).astype(np.float32)
    big = Image.fromarray((small * 255).astype(np.uint8), "L").resize(
        ((w // cell + 2) * cell, (h // cell + 2) * cell), Image.BICUBIC)
    return np.asarray(big, dtype=np.float32)[:h, :w] / 255.0


def clouds(rng: np.random.Generator, size: tuple[int, int], cell: int) -> np.ndarray:
    """Three octaves of `noise`, 0..1, mean about 0.5."""
    total = np.zeros((size[1], size[0]), dtype=np.float32)
    weight = 0.0
    for octave in range(3):
        amp = 0.5 ** octave
        total += amp * noise(rng, size, max(2, cell >> octave))
        weight += amp
    return total / weight


def shelves_boards(source: Image.Image) -> Image.Image:
    rng = np.random.default_rng(203)
    rgb = np.asarray(source.convert("RGB"), dtype=np.float32) / 255.0
    hsv = np.asarray(source.convert("HSV"), dtype=np.float32) / 255.0
    wood = smoothstep(0.28, 0.45, hsv[..., 1])[..., None]      # the pine is the only saturated thing in the atlas
    size = source.size

    grey = (rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32))[..., None]
    # Weathered: most of the orange gone, darker, the grain kept (it is in the
    # brightness), a little browner than plain grey.
    aged = (grey * 0.62 + rgb * 0.38) * np.array([0.62, 0.57, 0.5], dtype=np.float32)
    # Uneven: lighter and darker stretches of board, a foot or so across.
    aged *= (0.8 + 0.3 * clouds(rng, size, 96))[..., None]
    # Water stains: a few darker, browner blots with a soft edge, where pots
    # stood and drips fell, and a slightly darker rim where each one dried.
    blot = clouds(rng, size, 140)
    stain = smoothstep(0.58, 0.66, blot)
    rim = smoothstep(0.565, 0.59, blot) * (1.0 - smoothstep(0.59, 0.63, blot))
    aged *= 1.0 - (0.2 * stain + 0.12 * rim)[..., None] * np.array([0.9, 1.0, 1.15], dtype=np.float32)
    # Foxing: pin-point dark specks, only inside the stains.
    specks = Image.fromarray(((rng.random((size[1], size[0])) > 0.985) * 255).astype(np.uint8), "L")
    specks = np.asarray(specks.filter(ImageFilter.GaussianBlur(0.7)), dtype=np.float32) / 255.0
    aged *= 1.0 - np.clip(specks * 2.2, 0.0, 0.5)[..., None] * stain[..., None]

    out = rgb * (1.0 - wood) + aged * wood
    return Image.fromarray((np.clip(out, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB")


TEXTURES = {
    # material: (the model's albedo under art_source/polyhaven/, how it is aged)
    "steel_frame_shelves_01": ("steel_frame_shelves_01/textures/steel_frame_shelves_01_diff_1k.jpg", shelves_boards),
}


def main() -> int:
    OVERRIDES.mkdir(parents=True, exist_ok=True)
    for material, (source, age) in TEXTURES.items():
        path = SOURCES / source
        if not path.exists():
            raise SystemExit(f"{path.relative_to(ROOT)} is missing: run tools/models/fetch_polyhaven_models.py first")
        out = OVERRIDES / f"{material}_albedo.png"
        age(Image.open(path)).save(out)
        print(f"wrote {out.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
