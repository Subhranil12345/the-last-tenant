"""The hash behind the weathered plaster's noise, as a texture.

assets/shaders/weathered_plaster.gdshader draws its stains, puddles and flakes
from value noise: some fifty lookups a pixel, each of which hashed four lattice
points in integer arithmetic. That was 8 of the 14 ms a frame took in the
flats at 1080p (tests/frame_cost.tscn, 23 Dec 2026). The same hash is written
out here once, and the shader gathers the four points in one fetch.

The texture holds hash(x, y) for x, y from -LOW to SIZE - LOW - 1, wrapped, so
within that range every stain stays where it was. Past it (only the finest
noise reaches so far) the pattern repeats every SIZE cells.

  python tools/textures/make_hash_lattice.py
Writes assets/textures/noise/hash_lattice.png. Its import settings are lossless
with no mipmaps and detect_3d off (the values are read, never seen); unit_test
"Weathered plaster" checks them.
"""
import pathlib

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "noise" / "hash_lattice.png"
SIZE = 1024         # weathered_plaster.gdshader LATTICE: change both
LOW = 256


def lattice_hash(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """hash() of the shader, 0..1 (uint32 arithmetic, wrapping)."""
    with np.errstate(over="ignore"):
        qx = (x + (1 << 20)).astype(np.uint32)
        qy = (y + (1 << 20)).astype(np.uint32)
        h = (qx * np.uint32(1597334677)) ^ (qy * np.uint32(3812015801))
        h = h * np.uint32(747796405) + np.uint32(2891336453)
        h = ((h >> ((h >> np.uint32(28)) + np.uint32(4))) ^ h) * np.uint32(277803737)
        h = (h >> np.uint32(22)) ^ h
    return h.astype(np.float64) / 4294967295.0


def main() -> None:
    cell = np.arange(SIZE)
    cell = np.where(cell < SIZE - LOW, cell, cell - SIZE)      # texel -> lattice coordinate
    y, x = np.meshgrid(cell, cell, indexing="ij")
    values = np.round(lattice_hash(x, y) * 255.0).astype(np.uint8)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(values, "L").save(OUT, optimize=True)
    print(f"{OUT.relative_to(ROOT)}: {SIZE} x {SIZE}, mean {values.mean() / 255.0:.4f}")


if __name__ == "__main__":
    main()
