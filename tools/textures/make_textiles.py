"""Cloth prints for what is kept in the closets (tools/blender/build_props_kit.py
CLOSET_PROPS; the M2 scares detailed, 18 Dec 2026). Drawn procedurally, so
they carry no rights; each tiles.

    python tools/textures/make_textiles.py

Writes assets/textures/textiles/
  futon_indigo_albedo.jpg    a futon cover in faded indigo kasuri (絣): broken
                             white crosses and dashes, slightly misregistered
  futon_floral_albedo.jpg    a quilt cover: cream cotton printed with faded
                             camellias and leaves
  pillow_ticking_albedo.jpg  a buckwheat pillow's cover: off-white with narrow
                             blue stripes
"""
import math
import pathlib
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "textiles"
N = 512


def weave(img: Image.Image, rng: random.Random, amount: float = 0.18) -> Image.Image:
    """A fine cross-weave and a little wear over the print."""
    w, h = img.size
    lines = Image.new("L", (w, h), 128)
    d = ImageDraw.Draw(lines)
    for i in range(0, w, 2):
        d.line([(i, 0), (i, h)], fill=128 + rng.randint(-14, 14))
    for j in range(0, h, 2):
        d.line([(0, j), (w, j)], fill=128 + rng.randint(-14, 14))
    noise = Image.effect_noise((w, h), 30).filter(ImageFilter.GaussianBlur(0.6))
    lines = Image.blend(lines, noise, 0.4)
    over = ImageChops.overlay(img, Image.merge("RGB", (lines, lines, lines)))
    return Image.blend(img, over, amount / 0.18 * 0.6)


def wrap_ellipse(d: ImageDraw.ImageDraw, x, y, rx, ry, fill) -> None:
    """An ellipse drawn on all four sides of the tile's edges, so the tile repeats."""
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            d.ellipse([x + ox - rx, y + oy - ry, x + ox + rx, y + oy + ry], fill=fill)


def indigo(rng: random.Random) -> Image.Image:
    img = Image.new("RGB", (N, N), (38, 52, 82))
    d = ImageDraw.Draw(img)
    step = 64
    for row in range(N // step):
        for col in range(N // step):
            x, y = col * step + (step // 2 if row % 2 else 0), row * step + step // 2
            jx, jy = rng.uniform(-2, 2), rng.uniform(-2, 2)
            pale = (196 + rng.randint(-12, 8), 202 + rng.randint(-12, 8), 206 + rng.randint(-10, 6))
            for k in range(-2, 3):          # a cross of short broken dashes (the threads' misregister)
                if k:
                    d.rectangle([x + k * 7 + jx - 2, y + jy - 1.5, x + k * 7 + jx + 2, y + jy + 1.5], fill=pale)
                    d.rectangle([x + jx - 1.5, y + k * 7 + jy - 2, x + jx + 1.5, y + k * 7 + jy + 2], fill=pale)
    for _ in range(40):                     # the white threads' dashes between the crosses
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        d.rectangle([x, y, x + rng.uniform(4, 9), y + 2], fill=(150, 162, 180))
    img = img.filter(ImageFilter.GaussianBlur(0.7))
    fade = Image.effect_noise((N // 8, N // 8), 40).resize((N, N), Image.BICUBIC)
    img = Image.composite(Image.new("RGB", (N, N), (78, 92, 118)), img, fade.point(lambda v: max(0, v - 110)))
    return weave(img, rng)


def floral(rng: random.Random) -> Image.Image:
    img = Image.new("RGB", (N, N), (222, 210, 186))
    d = ImageDraw.Draw(img)
    for _ in range(16):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        for k in range(3):                  # leaves first, under the flower
            a = rng.uniform(0, 2 * math.pi)
            lx, ly = x + math.cos(a) * 34, y + math.sin(a) * 34
            wrap_ellipse(d, lx, ly, 18, 9, (112, 128, 96))
        for k in range(5):                  # a camellia's petals round a yellow heart
            a = k * 2 * math.pi / 5 + rng.uniform(-0.2, 0.2)
            wrap_ellipse(d, x + math.cos(a) * 15, y + math.sin(a) * 15, 16, 16, (176, 72, 70))
        wrap_ellipse(d, x, y, 9, 9, (214, 182, 92))
    img = img.filter(ImageFilter.GaussianBlur(1.0))
    wash = Image.new("RGB", (N, N), (222, 210, 186))
    img = Image.blend(img, wash, 0.35)       # washed many times
    return weave(img, rng)


def ticking(rng: random.Random) -> Image.Image:
    img = Image.new("RGB", (N, N), (226, 222, 208))
    d = ImageDraw.Draw(img)
    for x in range(0, N, 32):
        d.rectangle([x + 4, 0, x + 8, N], fill=(78, 98, 140))
        d.rectangle([x + 12, 0, x + 13, N], fill=(120, 138, 170))
    return weave(img.filter(ImageFilter.GaussianBlur(0.5)), rng)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make, seed in (("futon_indigo", indigo, 3), ("futon_floral", floral, 7), ("pillow_ticking", ticking, 11)):
        out = OUT / f"{name}_albedo.jpg"
        make(random.Random(seed)).save(out, quality=90)
        print(f"wrote {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
