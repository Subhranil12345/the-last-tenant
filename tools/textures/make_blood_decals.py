"""Draws the blood decals of the 3rd-floor trail (Scene 4 of the script: "his
flashlight catches a dark red smear on the floor. He follows the blood trail
toward the elevator"). Owner, 3 Dec 2026: restrained, not splatter-film: a drag
smear with drips beside it, drying darker at its edges, one smudged hand mark.

    python tools/textures/make_blood_decals.py

Writes assets/textures/blood/<name>_albedo.png (colour, alpha = cover),
<name>_orm.png (R occlusion 1, G roughness: wet and thick = glossy, thin and
dry = matt, B metallic 0) and <name>_normal.png (OpenGL convention, from the
film's thickness), for Godot Decals placed by tools/greybox/gen_building.py.

Drawn, not photographed: a small physical model so the marks do not read as
noise. A smear is what a wet, uneven source leaves when it is dragged: its
supply runs out and is renewed, it lifts off and touches down, the cloth or
hair it is soaked into lays down parallel streaks, and the film dries from its
edges in (darker rims). Drops are round with a crenellated edge and a few
satellites, as from a short fall. Seeded, so every run gives the same files.

Sizes (texture x along the decal's X):
  blood_smear_1..4   1024 x 256   1.6 x 0.4 m   dragged toward +x
  blood_drops_1..3    256 x 256   0.3 x 0.3 m
  blood_hand_1        512 x 512   0.3 x 0.3 m   fingers toward -x, slid toward +x
  blood_patch_1       512 x 512   0.6 x 0.6 m   where the trail ends
"""
import math
import pathlib
import random

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "blood"

# Linear-light film colours (converted to sRGB on writing).
# Blood keeps green and blue near zero: lifted even a little by the display
# curve they turn it pink-brown.
THICK = np.array([0.045, 0.0018, 0.0014])     # fresh and deep: almost black-red
THIN = np.array([0.15, 0.006, 0.004])        # a thin stain: brown-red, the floor shows through
RIM = np.array([0.03, 0.0018, 0.0014])        # dried edge


# --- Tools ---------------------------------------------------------------------------

def smooth_noise(shape, cells, rng):
    """Value noise: a random grid of `cells` (rows, cols) upscaled bicubically to `shape`."""
    grid = rng.random((max(2, cells[0]), max(2, cells[1]))).astype(np.float32)
    img = Image.fromarray(grid, mode="F").resize((shape[1], shape[0]), Image.BICUBIC)
    a = np.asarray(img, dtype=np.float32)
    return (a - a.min()) / max(1e-6, a.max() - a.min())


def fbm(shape, cells, rng, octaves=4, gain=0.5):
    total, amp, norm = np.zeros(shape, np.float32), 1.0, 0.0
    for o in range(octaves):
        total += amp * smooth_noise(shape, (cells[0] * 2 ** o, cells[1] * 2 ** o), rng)
        norm += amp
        amp *= gain
    return total / norm


def noise1d(n, cells, rng):
    return smooth_noise((1, n), (2, cells), rng)[0]


def blur(a, radius):
    """Separable box blur, three passes (close to a gaussian)."""
    r = max(1, int(radius))
    out = a.astype(np.float32)
    for axis in (0, 1):
        for _ in range(3):
            pad = [(0, 0), (0, 0)]
            pad[axis] = (r + 1, r)
            c = np.cumsum(np.pad(out, pad, mode="edge"), axis=axis)
            if axis == 0:
                out = (c[2 * r + 1:, :] - c[:-2 * r - 1, :]) / (2 * r + 1)
            else:
                out = (c[:, 2 * r + 1:] - c[:, :-2 * r - 1]) / (2 * r + 1)
    return out


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def disc_field(shape, cx, cy, radius, rng, crenels=0.0):
    """1 inside a disc whose edge wobbles by `crenels` (share of the radius), soft by 1 px."""
    h, w = shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.arctan2(y - cy, x - cx)
    k = rng.integers(9, 15)
    phase = rng.random() * math.tau
    edge = radius * (1 + crenels * (0.6 * np.sin(k * ang + phase) + 0.4 * np.sin((k + 5) * ang + 2 * phase)))
    d = np.hypot(x - cx, y - cy)
    return np.clip(edge - d + 0.5, 0.0, 1.0)


def add_drop(film, cx, cy, radius, rng, satellites=True):
    """A drop from a short fall: round, crenellated, with a few satellites."""
    shape = film.shape
    film[:] = np.maximum(film, 0.85 * disc_field(shape, cx, cy, radius, rng, 0.08))
    if satellites:
        for _ in range(rng.integers(1, 5)):
            a = rng.random() * math.tau
            r = radius * (1.25 + rng.random() * 1.3)
            film[:] = np.maximum(film, 0.6 * disc_field(shape, cx + r * math.cos(a), cy + r * math.sin(a),
                                                        max(0.8, radius * (0.08 + 0.18 * rng.random())), rng))


def finish(name, film, rng, wet=1.0, opacity=1.0):
    """Film thickness 0..~1 -> albedo (alpha = cover), ORM and normal maps.
    `opacity` > 1 for a film pressed on rather than smeared thin (the hand)."""
    # Overlapping strands add up; a film can only get so thick.
    film = 1.0 - np.exp(-1.3 * np.clip(film, 0.0, None))
    soft = blur(film, 1)
    # Drying: the film dries from its edges in; the rim of a dried film is darker.
    inner = blur(film, 6)
    rim = np.clip(soft - inner, 0.0, 1.0) * 2.2
    rim = np.clip(rim, 0.0, 1.0) * (soft > 0.05)
    t = np.power(np.clip(soft / 0.9, 0.0, 1.0), 1.5)[..., None]
    colour = THIN * (1 - t) + THICK * t
    colour = colour * (1 - 0.6 * rim[..., None]) + RIM * 0.6 * rim[..., None]
    # Variation in the stain itself: blotches where it soaked in more.
    blotch = fbm(film.shape, (3, 6), rng, 3)[..., None]
    colour = colour * (0.85 + 0.3 * blotch)
    alpha = np.clip((smoothstep(0.03, 0.45, soft) * (0.5 + 0.47 * t[..., 0]) + 0.25 * rim) * opacity, 0.0, 0.97)
    srgb = np.where(colour <= 0.0031308, colour * 12.92, 1.055 * np.power(np.clip(colour, 0, 1), 1 / 2.4) - 0.055)
    rgba = np.dstack([np.clip(srgb, 0, 1), alpha])
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / f"{name}_albedo.png")
    # Roughness: a thick wet film is glossy, a thin or dried one matt.
    rough = 0.9 - 0.72 * wet * smoothstep(0.35, 0.9, soft) + 0.2 * rim
    orm = np.dstack([np.ones_like(rough), np.clip(rough, 0.08, 1.0), np.zeros_like(rough)])
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8), "RGB").save(OUT / f"{name}_orm.png")
    # Normal from the film's height (a fraction of a millimetre, so gentle).
    height = blur(film, 2) * 3.0
    gy, gx = np.gradient(height)
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB").save(OUT / f"{name}_normal.png")


# --- Marks -----------------------------------------------------------------------------

def smear(seed, lifts, pauses, supply_start=1.0, supply_end=0.55, width_cm=26.0):
    """A drag smear along +x on a 1.6 x 0.4 m tile. Built from strands: what is
    dragged (cloth, hair, a limb) lays down many parallel streaks, each with
    its own supply, so each starts, thins and stops on its own, and the edges
    and the ends of a lift-off fray instead of being cut. `lifts`: (x share,
    length share) where the source lifted off; `pauses`: x shares where it
    stopped for a moment and pooled."""
    rng = np.random.default_rng(seed)
    r = random.Random(seed)
    h, w = 256, 1024
    px = w / 160.0                                          # px per cm
    x = np.arange(w, dtype=np.float32)
    supply = supply_start + (supply_end - supply_start) * x / w
    supply *= 0.7 + 0.6 * noise1d(w, 5, rng)
    for at, length in lifts:
        mid, half_len = (at + length / 2) * w, length * w / 2
        supply *= smoothstep(half_len, half_len + 0.05 * w, np.abs(x - mid))
    # The tile's ends fade only a little: the next tile overlaps it (gaps are lifts).
    supply *= smoothstep(0.0, 0.04 * w, x) * smoothstep(0.0, 0.04 * w, w - x)
    centre = h / 2 + (noise1d(w, 3, rng) - 0.5) * 5 * px
    half = 0.5 * width_cm * px * (0.8 + 0.4 * noise1d(w, 4, rng))
    yy = np.arange(h, dtype=np.float32)[:, None]
    film = np.zeros((h, w), np.float32)
    for i in range(46):
        off = r.uniform(-1.0, 1.0)
        edge = abs(off)
        strength = (1.0 - edge ** 2.2) ** 0.5 * r.uniform(0.45, 1.0)
        sw = r.uniform(0.35, 2.0) * px * (1.0 - 0.4 * edge)
        own = noise1d(w, r.randint(6, 26), rng)
        present = smoothstep(0.25 + 0.3 * edge, 0.3 + 0.3 * edge, own * 0.6 + supply * 0.55)
        drift = (noise1d(w, r.randint(3, 9), rng) - 0.5) * 1.2 * px
        v = centre + off * half + drift
        profile = np.exp(-((yy - v[None, :]) / sw) ** 4)          # flat-topped, crisp-edged
        film += 0.75 * strength * (present * supply * (0.5 + 0.5 * own))[None, :] * profile
    # Fine scratches within the film: fibres, grit.
    film *= 0.7 + 0.3 * np.power(fbm((h, w), (200, 10), rng, 2), 0.8)
    # A thin wipe between the strands, where the surface was smeared but not soaked.
    across = np.abs(yy - centre[None, :]) / half[None, :]
    wipe = smoothstep(1.05, 0.6, across + (fbm((h, w), (20, 80), rng, 3) - 0.5) * 0.5)
    film += 0.07 * wipe * supply[None, :]
    # Where it stopped: a blot pooled round the track.
    for at in pauses:
        cx, cy = at * w, centre[int(at * w)]
        yv, xv = np.mgrid[0:h, 0:w].astype(np.float32)
        d = np.hypot((xv - cx) / (7 * px), (yv - cy) / (6 * px))
        blot = smoothstep(1.0, 0.6, d + (fbm((h, w), (10, 40), rng, 3) - 0.5) * 0.8)
        film = np.maximum(film, blot * (0.7 + 0.5 * fbm((h, w), (30, 120), rng, 2)))
    # Drops shed beside the track while it moved: tails point the way it went.
    for _ in range(9):
        xi = r.random() * w * 0.95
        if supply[int(xi)] < 0.3:
            continue
        side = r.choice((-1, 1))
        yi = centre[int(xi)] + side * (half[int(xi)] + px * (0.5 + r.random() * 5))
        if 6 < yi < h - 6:
            radius = px * (0.2 + r.random() * 0.45)
            add_drop(film, xi, yi, radius, rng, satellites=r.random() < 0.4)
            for k in range(1, 6):                         # its tail, thinning
                add_drop(film, xi + k * radius * 0.55, yi, radius * (1 - k * 0.17), rng, satellites=False)
    return film


def drops(seed, count):
    rng = np.random.default_rng(seed)
    r = random.Random(seed)
    film = np.zeros((256, 256), np.float32)
    px_per_cm = 256 / 30.0
    cx, cy = 128 + r.uniform(-20, 20), 128 + r.uniform(-20, 20)
    for i in range(count):
        a, d = r.random() * math.tau, r.random() * 70
        add_drop(film, cx + d * math.cos(a), cy + d * math.sin(a), px_per_cm * (0.4 + r.random() * 0.9), rng)
    return film


def hand(seed):
    """A hand pressed flat and slid down: palm and fingers printed where it
    first touched (toward -x here; the game turns it so that is up), the
    fingertips and the heel of the palm trailing streaks in the slide (+x).
    Pressure is uneven, the finger joints leave gaps, the fingers splay."""
    rng = np.random.default_rng(seed)
    r = random.Random(seed)
    h, w = 512, 512
    px = w / 30.0                                     # px per cm
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    px0, py0 = 0.58 * w, 0.52 * h

    def capsule(x0, y0, x1, y1, radius):
        t = np.clip(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
        d = np.hypot(x - (x0 + t * (x1 - x0)), y - (y0 + t * (y1 - y0))) / radius
        return smoothstep(1.0, 0.75, d)

    # Palm: a rounded, slightly skewed quadrilateral 8.5 x 9 cm.
    u = (x - px0) / (4.4 * px)
    v = (y - py0 - 0.25 * (x - px0)) / (4.6 * px)
    shape = (np.abs(u) ** 2.6 + np.abs(v) ** 2.6) ** (1 / 2.6) + (fbm((h, w), (12, 12), rng, 3) - 0.5) * 0.3
    print_ = smoothstep(1.0, 0.8, shape) * (0.35 + 0.65 * smoothstep(-0.6, 0.9, u))   # the heel pressed hardest
    # Fingers: three segments each, gaps at the joints, splayed a little.
    for dy, length, width, splay in ((-3.3, 6.6, 1.55, -0.16), (-1.15, 7.8, 1.7, -0.05),
                                     (1.05, 7.4, 1.7, 0.04), (3.05, 5.8, 1.5, 0.14)):
        bx, by = px0 - 4.1 * px, py0 + dy * px
        ca, sa = math.cos(math.pi + splay), math.sin(math.pi + splay)
        start = 0.0
        for share in (0.42, 0.3, 0.28):
            seg = length * share
            a0, a1 = start + 0.25, start + seg - 0.25
            print_ = np.maximum(print_, capsule(bx + ca * a0 * px, by + sa * a0 * px, bx + ca * a1 * px,
                                                by + sa * a1 * px, width / 2 * px) * r.uniform(0.55, 1.0))
            start += seg
    # Thumb, off to the side and lower, two segments.
    print_ = np.maximum(print_, 0.7 * capsule(px0 - 0.5 * px, py0 + 4.3 * px, px0 - 3.4 * px, py0 + 6.4 * px, 1.0 * px))
    print_ = np.maximum(print_, 0.7 * capsule(px0 - 3.6 * px, py0 + 6.6 * px, px0 - 5.8 * px, py0 + 7.9 * px, 0.95 * px))
    # Skin and pressure: patchy, ridges lost where it slid.
    print_ *= smoothstep(0.25, 0.6, fbm((h, w), (30, 30), rng, 4) + 0.15)
    # The slide toward +x: streaks from wherever there was blood, thinning.
    acc = print_.copy()
    film = print_.copy()
    keep = 0.955 + 0.04 * fbm((h, w), (90, 3), rng, 2)
    for _ in range(90):
        acc = np.roll(acc, 2, axis=1) * keep
        acc[:, :2] = 0
        film = np.maximum(film, acc)
    film *= smoothstep(w, w * 0.78, x)
    return film * 1.35


def patch(seed):
    """Where the trail ends: wiped and pooled, about 40 cm, ragged, the smear's
    strands running into it from the -x side."""
    rng = np.random.default_rng(seed)
    h, w = 512, 512
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.hypot((x - 0.55 * w) / (0.34 * w), (y - h / 2) / (0.27 * h))
    blob = smoothstep(1.0, 0.7, d + (fbm((h, w), (6, 6), rng, 4) - 0.5) * 0.9)
    streaks = np.power(fbm((h, w), (60, 6), rng, 3), 1.4)
    film = blob * (0.35 + 0.8 * streaks)
    pool = smoothstep(0.55, 0.3, d + (fbm((h, w), (5, 5), rng, 4) - 0.5) * 0.9)
    film = np.maximum(film, pool * (0.95 + 0.2 * fbm((h, w), (20, 20), rng, 2)))
    # Strands coming in from the trail.
    lead = smoothstep(0.0, 0.35 * w, x) * smoothstep(0.3, 0.0, np.abs(y - h / 2) / h)
    film = np.maximum(film, lead * streaks * 0.8)
    return film


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    finish("blood_smear_1", smear(11, lifts=[(0.62, 0.05)], pauses=[0.2], supply_start=1.15, supply_end=0.75), np.random.default_rng(1))
    finish("blood_smear_2", smear(23, lifts=[(0.3, 0.07), (0.78, 0.04)], pauses=[0.55]), np.random.default_rng(2))
    finish("blood_smear_3", smear(37, lifts=[(0.45, 0.12)], pauses=[], supply_start=0.8, supply_end=0.45, width_cm=22.0), np.random.default_rng(3), wet=0.6)
    finish("blood_smear_4", smear(51, lifts=[(0.15, 0.05), (0.52, 0.09)], pauses=[0.85], supply_start=0.7, supply_end=0.9, width_cm=28.0), np.random.default_rng(4))
    for i, (seed, count) in enumerate(((101, 4), (131, 6), (151, 3)), start=1):
        finish(f"blood_drops_{i}", drops(seed, count), np.random.default_rng(seed), wet=0.5)
    # The hand mark has gone tacky: matt, so it reads as blood, not as a highlight.
    finish("blood_hand_1", hand(211), np.random.default_rng(211), wet=0.2, opacity=1.8)
    finish("blood_patch_1", patch(307), np.random.default_rng(307), wet=1.0)
    print("wrote", len(list(OUT.glob("*.png"))), "files to", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
