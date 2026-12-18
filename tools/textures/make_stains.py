"""Water damage for the upper floors of Matsubara Heights (owner, 18 Dec 2026:
"more detailing on the textures and lighting can be added to make it
scarier"). The story is water coming from above (103's drip -> 203's riser ->
303), so the stains are its traces: drawn procedurally, own work, no rights.

    python tools/textures/make_stains.py

Writes assets/textures/stains/<name>_albedo.png (colour; alpha = how much of
the wall the stain covers), for Godot Decals placed by
tools/greybox/gen_building.py (STAINS there):

  ceiling_stain_a / _b  a ceiling leak: a yellow-brown wash with tide marks,
                        one ring for every time it dried back, the outermost
                        darkest and sharpest, and a bloom of mould spots
  wall_streak_a / _b    water run down a wall from the ceiling: a wet band
                        along the top (the texture's top edge meets the
                        ceiling: never faded), rusty drips running down from
                        it, tide lines where they dried
  mould_corner_l / _r   black-green mould speckle blooming out of a corner
                        (top-left / top-right: those edges meet the ceiling
                        and the other wall, never faded)
  damp_patch            a damp patch: darker, mottled, a tide line, white
                        salts crusted along its edge

Seeded (numpy's default_rng): every run writes the same files. A texture is
its decal's size at PX_PER_M (STAINS in gen_building.py gives each decal a
size of that aspect: building_test checks it).
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "stains"
PX_PER_M = 512

# Colours (sRGB): what a ceiling leak leaves on cream or grey distemper. A
# decal replaces the colour under it, so every one of them is darker than the
# darkest paint it lies on (the corridors' grey ceilings): a stain darkens.
WASH = (92, 74, 48)              # the tea-coloured water mark
TIDE = (52, 36, 22)              # its dried edge
RUST = (84, 50, 28)              # iron from the pipes, in the run of the drips
MOULD = (26, 31, 23)             # black-green
MOULD_OLIVE = (52, 58, 38)
DAMP = (74, 70, 58)              # wet plaster, grey-brown
SALT = (170, 166, 152)           # efflorescence, greyed with dust

# name -> (kind, size in metres (w, h), seed)
STAINS = {
    "ceiling_stain_a": ("ceiling", (1.4, 1.2), 101),
    "ceiling_stain_b": ("ceiling", (1.0, 0.9), 202),
    "wall_streak_a": ("streak", (0.8, 1.6), 303),
    "wall_streak_b": ("streak", (0.6, 1.2), 404),
    "mould_corner_l": ("mould", (0.9, 0.9), 505),
    "mould_corner_r": ("mould_mirror", (0.9, 0.9), 505),
    "damp_patch": ("damp", (1.0, 0.8), 606),
}


def _size(size_m: tuple[float, float]) -> tuple[int, int]:
    return round(size_m[0] * PX_PER_M), round(size_m[1] * PX_PER_M)


def fbm(h: int, w: int, rng: np.random.Generator, cells: float, octaves: int = 4, keep: float = 0.5) -> np.ndarray:
    """Smooth value noise, octaves summed: 0..1, mean about 0.5. `cells` = how
    many bumps across the longer side at the first octave."""
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        n = cells * 2 ** o
        gh, gw = max(3, int(n * h / max(h, w)) + 3), max(3, int(n * w / max(h, w)) + 3)
        grid = rng.random((gh, gw), dtype=np.float32)
        total += amp * np.asarray(Image.fromarray(grid, "F").resize((w, h), Image.BICUBIC))
        norm += amp
        amp *= keep
    out = total / norm
    lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo), 0.0, 1.0)


def smooth(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def tide(f: np.ndarray, level: float, outside: float, inside: float) -> np.ndarray:
    """A dried edge where the field f crosses `level` (f < level is wet): sharp
    on its outer side, fading in toward the wet."""
    d = f - level
    return np.where(d > 0, np.exp(-(d / outside) ** 2), np.exp(-(d / inside) ** 2))


def edge_window(h: int, w: int, margin: float, keep: str = "") -> np.ndarray:
    """1 inside, 0 at the texture's edges (over `margin` of the shorter side),
    except the edges named in keep ("t", "b", "l", "r"), which meet a
    ceiling or a wall and must run to the edge."""
    m = margin * min(h, w)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    win = np.ones((h, w), np.float32)
    for side, dist in (("l", xx), ("r", w - 1 - xx), ("t", yy), ("b", h - 1 - yy)):
        if side not in keep:
            win *= smooth(0.0, m, dist)
    return win


class Layers:
    """Straight-alpha colour layers laid one over the other."""

    def __init__(self, h: int, w: int):
        self.rgb = np.zeros((h, w, 3), np.float32)
        self.a = np.zeros((h, w), np.float32)

    def over(self, colour, alpha: np.ndarray) -> None:
        alpha = np.clip(alpha, 0.0, 1.0)
        c = np.asarray(colour, np.float32) / 255.0
        out_a = alpha + self.a * (1.0 - alpha)
        safe = np.maximum(out_a, 1e-6)[..., None]
        self.rgb = (c * alpha[..., None] + self.rgb * (self.a * (1.0 - alpha))[..., None]) / safe
        self.a = out_a

    def image(self, window: np.ndarray, tint: np.ndarray | None = None) -> Image.Image:
        rgb = self.rgb if tint is None else self.rgb * tint[..., None]
        rgba = np.dstack([np.clip(rgb, 0, 1), np.clip(self.a * window, 0, 1)])
        return Image.fromarray((rgba * 255.0 + 0.5).astype(np.uint8), "RGBA")


def spots(h: int, w: int, rng: np.random.Generator, centre, spread, count: int, sizes, where: np.ndarray | None = None,
          soft: float = 0.6) -> np.ndarray:
    """Mould colonies: `count` dots scattered round `centre` (pixels; spread =
    sd in pixels, x and y), radius drawn from `sizes` (px); a dot lands only
    where `where` (0..1) lets it (by chance). Returns their cover 0..1."""
    layer = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(layer)
    xs = rng.normal(centre[0], spread[0], count)
    ys = rng.normal(centre[1], spread[1], count)
    rs = rng.choice(np.asarray(sizes, np.float32), count) * rng.uniform(0.7, 1.3, count)
    tones = rng.integers(150, 256, count)
    luck = rng.random(count)
    for x, y, r, tone, chance in zip(xs, ys, rs, tones, luck):
        if not (0 <= x < w and 0 <= y < h):
            continue
        if where is not None and chance > where[int(y), int(x)]:
            continue
        draw.ellipse([x - r, y - r, x + r, y + r], fill=int(tone))
    if soft:
        layer = layer.filter(ImageFilter.GaussianBlur(soft))
    return np.asarray(layer, np.float32) / 255.0


def ceiling_stain(size_m, seed: int) -> Image.Image:
    w, h = _size(size_m)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (xx - w * 0.5) / (w * 0.44), (yy - h * 0.5) / (h * 0.44)
    r, theta = np.sqrt(dx * dx + dy * dy), np.arctan2(dy, dx)
    wobble = sum(rng.uniform(0.03, 0.09) * np.cos(k * theta + rng.uniform(0, 6.3)) for k in (2, 3, 4, 6, 9))
    lumpy = fbm(h, w, rng, 2.2, 5)
    f = r / (0.8 + wobble) + (lumpy - 0.5) * 0.5 + (fbm(h, w, rng, 7.0, 3) - 0.5) * 0.08   # under 1: the water got this far
    grain = fbm(h, w, rng, 40.0, 3)
    mottle = fbm(h, w, rng, 9.0, 4)
    layers = Layers(h, w)
    # The wash: stronger the longer it stayed wet (in the middle), mottled.
    layers.over(WASH, smooth(1.22, 1.0, f) * 0.07 * mottle)       # an older, fainter spread round it
    wet = smooth(1.01, 0.8, f)
    layers.over(WASH, wet * (0.1 + 0.3 * smooth(0.95, 0.2, f)) * (0.5 + 0.8 * mottle))
    # Tide marks: the last (outermost) edge darkest and sharpest, older ones fainter inside.
    broken = 0.45 + 0.55 * smooth(0.2, 0.7, fbm(h, w, rng, 6.0, 3))
    for k, level in enumerate((1.0, 0.9, 0.8, 0.69, 0.58, 0.47, 0.36, 0.26)):
        strength = 0.72 if k == 0 else 0.42 * 0.85 ** k
        jitter = (fbm(h, w, rng, 5.0, 3) - 0.5) * 0.05
        edge = tide(f, level + jitter, 0.016 if k == 0 else 0.011, 0.07 if k == 0 else 0.045)
        layers.over(TIDE, edge * strength * (0.55 + 0.45 * broken if k == 0 else broken))
    # Mould: a bloom on one side of the wet, colonies that ran together.
    side = rng.uniform(0, 2 * np.pi)
    centre = (w * (0.5 + 0.2 * np.cos(side)), h * (0.5 + 0.2 * np.sin(side)))
    inside = smooth(1.02, 0.8, f)
    colonies = spots(h, w, rng, centre, (w * 0.1, h * 0.1), 1500, (0.6, 0.9, 1.2, 1.8, 2.6), inside, 0.6)
    haze = np.asarray(Image.fromarray((colonies * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10)),
                      np.float32) / 255.0
    layers.over(MOULD_OLIVE, np.clip(haze * 1.4, 0, 0.35) * inside)
    layers.over(MOULD, colonies * 0.75)
    tint = 0.88 + 0.24 * grain                                 # the paint's tooth
    return layers.image(edge_window(h, w, 0.06), tint)


def _sigmoid(x: np.ndarray) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-np.clip(x, -60.0, 60.0)))


def wall_streak(size_m, seed: int) -> Image.Image:
    """Its top edge meets the ceiling: a wet band under it, runs down from it."""
    w, h = _size(size_m)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    along = fbm(1, w, rng, 5.0, 3)[0]                         # 0..1 across the wall
    band = h * (0.1 + 0.16 * along)                            # how far the wet came down under the ceiling
    field = _sigmoid((band[None, :] - yy) / (h * 0.012))
    fade = np.zeros((h, w), np.float32)                        # how strong the run still is (fades as it goes down)
    rust = np.zeros((h, w), np.float32)
    count = int(rng.integers(4, 7))
    lane = (np.arange(count) + rng.uniform(0.25, 0.75, count)) / count
    for k in range(count):
        x0 = w * (0.1 + 0.8 * lane[k])
        length = h * rng.uniform(0.4, 0.95)
        width = w * rng.uniform(0.04, 0.11)
        wander = fbm(h, 1, rng, 4.0, 3)[:, 0] - 0.5
        xc = (x0 + wander * w * 0.08)[:, None]
        t = np.clip(yy / length, 0.0, 1.0)
        half = width * (1.0 - 0.7 * t[:, :1] ** 0.8) * (0.8 + 0.4 * fbm(h, 1, rng, 8.0, 2))
        reach = _sigmoid((length - yy) / (h * 0.02))
        run = _sigmoid((half - np.abs(xx - xc)) / 2.0) * reach
        field = np.maximum(field, run)
        fade = np.maximum(fade, run * (1.0 - t) ** 0.9)
        rust = np.maximum(rust, np.exp(-((xx - xc) / (half * 0.3 + 0.8)) ** 2) * reach * (1.0 - t) ** 1.5)
    fade = np.maximum(fade, _sigmoid((band[None, :] - yy) / (h * 0.012)))
    lumpy = fbm(h, w, rng, 7.0, 4)
    f = 1.0 - field + (lumpy - 0.5) * 0.16                    # under 0.5: wet
    grain = fbm(h, w, rng, 40.0, 3)
    layers = Layers(h, w)
    wet = smooth(0.6, 0.35, f)
    layers.over(WASH, wet * (0.14 + 0.36 * fade) * (0.55 + 0.6 * lumpy))
    layers.over(RUST, rust * (0.22 + 0.3 * lumpy) * wet)
    # The band's dried lower edge; the runs keep only a faint one, fading with them.
    layers.over(TIDE, tide(f, 0.5, 0.022, 0.07) * (0.2 + 0.5 * fade) * (0.55 + 0.45 * lumpy))
    layers.over(TIDE, tide(f, 0.3, 0.02, 0.06) * 0.3 * fade)
    # A little mould where it stays wet longest, in the band under the ceiling.
    top = smooth(h * 0.3, 0.0, yy) * smooth(0.6, 0.3, f)
    colonies = spots(h, w, rng, (w * rng.uniform(0.3, 0.7), h * 0.05), (w * 0.25, h * 0.05), 700,
                     (0.6, 0.9, 1.3, 2.0), top, 0.6)
    layers.over(MOULD, colonies * 0.8)
    return layers.image(edge_window(h, w, 0.05, keep="t"), 0.88 + 0.24 * grain)


def mould_corner(size_m, seed: int, mirror: bool) -> Image.Image:
    """Blooming out of the top-left corner (top-right if mirrored)."""
    w, h = _size(size_m)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    lumpy = fbm(h, w, rng, 4.0, 5)
    d = np.sqrt((xx / w) ** 2 + (yy / h) ** 2) / (0.62 + 0.25 * lumpy)
    density = np.exp(-(d / 0.55) ** 1.6) * smooth(0.15, 0.75, lumpy + 0.25 * (1.0 - d))
    layers = Layers(h, w)
    # Under the speckle the plaster has gone grey-green where it is thick.
    layers.over(MOULD_OLIVE, np.clip(density * 0.7, 0, 0.6) * (0.6 + 0.4 * fbm(h, w, rng, 20.0, 3)))
    layers.over(DAMP, smooth(0.95, 0.4, d) * 0.25)
    fine = spots(h, w, rng, (0, 0), (w * 0.4, h * 0.4), 26000, (0.6, 0.9, 1.3), np.clip(density * 1.6, 0, 1), 0.5)
    coarse = spots(h, w, rng, (0, 0), (w * 0.3, h * 0.3), 2200, (1.6, 2.4, 3.4, 5.0), np.clip(density * 1.3, 0, 1), 0.9)
    layers.over(MOULD, np.clip(fine + coarse, 0, 1) * 0.92)
    img = layers.image(edge_window(h, w, 0.08, keep="tl"), 0.9 + 0.2 * fbm(h, w, rng, 40.0, 3))
    return img.transpose(Image.FLIP_LEFT_RIGHT) if mirror else img


def damp_patch(size_m, seed: int) -> Image.Image:
    w, h = _size(size_m)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (xx - w * 0.5) / (w * 0.43), (yy - h * 0.52) / (h * 0.42)
    r = np.sqrt(dx * dx + dy * dy)
    lumpy = fbm(h, w, rng, 4.0, 5)
    f = r * (0.9 + 0.25 * (1.0 - yy / h)) + (lumpy - 0.5) * 0.5   # scalloped, its top edge highest
    mottle = fbm(h, w, rng, 14.0, 4)
    layers = Layers(h, w)
    layers.over(DAMP, smooth(1.0, 0.75, f) * (0.28 + 0.3 * mottle))
    layers.over(TIDE, tide(f, 0.98, 0.015, 0.06) * 0.6 * (0.5 + 0.5 * mottle))
    # Salts dried out along the edge and a little outside it.
    edge = np.exp(-((f - 1.02) / 0.09) ** 2) * (0.3 + 0.7 * mottle)
    salt = spots(h, w, rng, (w * 0.5, h * 0.5), (w * 0.4, h * 0.4), 6000, (0.45, 0.6, 0.8), np.clip(edge, 0, 1), 0.7)
    layers.over(SALT, salt * 0.45)
    return layers.image(edge_window(h, w, 0.06), 0.9 + 0.2 * fbm(h, w, rng, 40.0, 3))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (kind, size, seed) in STAINS.items():
        if kind == "ceiling":
            img = ceiling_stain(size, seed)
        elif kind == "streak":
            img = wall_streak(size, seed)
        elif kind in ("mould", "mould_mirror"):
            img = mould_corner(size, seed, kind == "mould_mirror")
        else:
            img = damp_patch(size, seed)
        path = OUT / f"{name}_albedo.png"
        img.save(path, optimize=True)
        print(f"  {path.name}: {img.size[0]}x{img.size[1]} ({size[0]:g} x {size[1]:g} m)")


if __name__ == "__main__":
    main()
