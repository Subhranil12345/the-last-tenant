"""The inside of the building's air ducts: galvanised sheet, one metre to the
tile, with a folded seam and its rivets on every metre, the zinc's spangle, dust
and old damp (owner, 23 Dec 2026: "introduce some vents"). Made, not photographed:
no licence. python tools/textures/make_duct_metal.py, then import.
-> assets/textures/duct_metal/duct_metal_{albedo,normal,orm}.png (assets/materials/kit/duct_galvanised.tres)
"""
import pathlib
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/textures/duct_metal"
N = 1024
rng = np.random.default_rng(23)


def blur(a, r):
    """Tiling Gaussian blur, r in pixels."""
    f = np.fft.fftfreq(N)
    g = np.exp(-2.0 * (np.pi * r) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def cloud(r):
    c = blur(rng.standard_normal((N, N)), r)
    return (c - c.mean()) / c.std()


def spangle(count):
    """Zinc crystals: nearest-point cells, each its own grey; tiles."""
    p = rng.random((count, 2)) * N
    tone = rng.random(count)
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    best = np.full((N, N), 1e9, np.float32)
    out = np.zeros((N, N), np.float32)
    for (px, py), t in zip(p, tone):
        dx = np.abs(x - px); dx = np.minimum(dx, N - dx)
        dy = np.abs(y - py); dy = np.minimum(dy, N - dy)
        d = dx * dx + dy * dy * 1.7
        near = d < best
        best[near] = d[near]; out[near] = t
    return out


y, x = np.mgrid[0:N, 0:N] / N
height = np.zeros((N, N))
seam = np.zeros((N, N))
for a in (x, y):                                              # a fold on each metre line, 22 mm wide
    d = np.minimum(a, 1.0 - a)
    fold = np.clip((0.011 - d) / 0.002, 0, 1)
    height += fold * 1.0
    seam = np.maximum(seam, np.clip((0.02 - d) / 0.012, 0, 1))
rivets = np.zeros((N, N))
for k in np.arange(0.0625, 1.0, 0.125):                       # rivets 34 mm off the folds
    for cx, cy in ((0.034, k), (k, 0.034)):
        r = np.hypot(x - cx, y - cy)
        rivets = np.maximum(rivets, np.sqrt(np.clip(1.0 - (r / 0.0062) ** 2, 0, 1)))
height += rivets * 0.9
height += cloud(90) * 0.55                                     # thin sheet: it is never flat
height += cloud(1.2) * 0.012

grain = spangle(900) - 0.5
damp = np.clip(cloud(60) - 0.55, 0, 1.4)                        # white rust, and red where it has gone through
rust = np.clip(cloud(22) * 0.7 + seam * 1.5 + rivets * 0.7 - 1.75, 0, 1)
dust = np.clip(0.5 + 0.28 * cloud(40) + 0.12 * cloud(4), 0, 1)
base = np.array([0.150, 0.158, 0.164])[None, None] * (1.0 + 0.30 * grain + 0.05 * cloud(2.0))[..., None]
base = base * (1 - 0.35 * np.clip(damp, 0, 1)[..., None]) + np.array([0.20, 0.20, 0.19]) * 0.35 * np.clip(damp, 0, 1)[..., None]
base = base * (1 - 0.5 * dust[..., None]) + np.array([0.13, 0.118, 0.10]) * 0.5 * dust[..., None]
base = base * (1 - rust[..., None]) + np.array([0.175, 0.075, 0.035]) * rust[..., None]
crease = np.zeros((N, N))
for a in (x, y):
    d = np.minimum(a, 1.0 - a)
    crease = np.maximum(crease, np.exp(-((d - 0.0125) / 0.0022) ** 2))
base *= (1 - 0.72 * crease)[..., None]
# Drag marks of whoever has been through here.
for _ in range(26):
    cx, cy, ang, length = rng.random(), rng.random(), rng.normal(0, 0.25) + (np.pi / 2 if rng.random() < 0.5 else 0), rng.uniform(0.05, 0.28)
    dx = (x - cx + 0.5) % 1 - 0.5; dy = (y - cy + 0.5) % 1 - 0.5
    u = dx * np.cos(ang) + dy * np.sin(ang); v = -dx * np.sin(ang) + dy * np.cos(ang)
    line = np.exp(-(v / 0.0011) ** 2) * (np.abs(u) < length / 2)
    base += (line * rng.uniform(0.02, 0.09))[..., None]

rough = np.clip(0.46 + 0.10 * grain + 0.26 * dust + 0.4 * rust + 0.15 * np.clip(damp, 0, 1), 0.25, 0.98)
metal = np.clip(0.75 - 0.45 * dust - 0.9 * rust - 0.3 * np.clip(damp, 0, 1), 0, 1)
ao = np.clip(1.0 - 0.55 * crease, 0, 1)
scale = 9.0
nx = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * scale / 4
ny = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * scale / 4                 # OpenGL: green up
nz = np.ones_like(nx)
length = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
normal = np.stack([nx / length, ny / length, nz / length], -1) * 0.5 + 0.5

OUT.mkdir(parents=True, exist_ok=True)


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / f"duct_metal_{name}.png")
    print("wrote", (OUT / f"duct_metal_{name}.png").relative_to(ROOT).as_posix())


save("albedo", np.clip(base, 0, 1) ** (1 / 2.2))
save("normal", normal)
save("orm", np.stack([ao, rough, metal], -1))
