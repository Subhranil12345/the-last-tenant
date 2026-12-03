"""Placeholder papers for the things the player can pick up and look at: forms
and notes that got wet, so that the ink has run and nothing on them can be
read. Drawn procedurally so they are reproducible and carry no rights; no
letter of any alphabet is drawn, only rules, blocks where print would be and
loops where handwriting would be. [Placeholder art: what each paper says is
the owner's decision.]

    python tools/textures/make_placeholder_papers.py

Writes
  assets/textures/papers/paper_<name>_albedo.jpg       one per PAPERS entry

Each paper is drawn 724 x 1024 (an upright sheet, 1 : 1.414; the sticky note
keeps the top 724 x 724); the top of the image is the top of the sheet.
"""
import pathlib
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "papers"
W, H = 724, 1024

SCALE = 3                     # handwriting is drawn this much larger, then reduced: a smooth line
PAPER = (232, 226, 206)
PRINT = (66, 68, 86)          # offset print: it stays where it is
PEN = (36, 50, 118)           # blue ink: it runs
SERIAL = (150, 46, 40)        # the numbering machine's red
STAMP = (96, 56, 128)         # rubber-stamp violet
TIDE = (128, 98, 58)          # the brown line a puddle leaves when it dries


def px(x: float, y: float) -> tuple[int, int]:
    return round(x * W), round(y * H)


def noise(rng: np.random.Generator, cell: int, blur: float) -> Image.Image:
    """Soft noise, 0..255: random values on a coarse grid, enlarged and blurred."""
    small = rng.integers(0, 256, (H // cell + 2, W // cell + 2), dtype=np.uint8)
    return Image.fromarray(small, "L").resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(blur))


def greek(draw: ImageDraw.ImageDraw, x0: float, x1: float, y: float, height: float, rng: random.Random) -> None:
    """Print nobody can read: a line of blocks the length of words."""
    x = x0
    while x < x1 - 0.012:
        word = min(rng.uniform(0.018, 0.07), x1 - x)
        draw.rectangle([px(x, y), px(x + word, y + height)], fill=255)
        x += word + rng.uniform(0.008, 0.014)


def curve(points: list[tuple[float, float]], steps: int = 6) -> list[tuple[float, float]]:
    """The pen's path through `points`, rounded (a Catmull-Rom spline)."""
    padded = [points[0]] + points + [points[-1]]
    path = []
    for p0, p1, p2, p3 in zip(padded, padded[1:], padded[2:], padded[3:]):
        for i in range(steps):
            t = i / steps
            path.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t
                                     + (3 * b - a - 3 * c + e) * t ** 3) for a, b, c, e in zip(p0, p1, p2, p3)))
    return path + [points[-1]]


def scribble(draw: ImageDraw.ImageDraw, x0: float, x1: float, y: float, size: float, rng: random.Random,
             width: int = 2) -> None:
    """Handwriting nobody can read: joined-up words along a line, leaning to
    the right. `size` is the height of a small letter in pixels; `y` the line
    it is written on. Drawn on a canvas `SCALE` times the sheet."""
    x, end, base = x0 * W, x1 * W, y * H
    while x < end - size:
        points = [(x, base - size * 0.3)]
        for _ in range(rng.randint(2, 7)):
            kind = rng.random()
            top = base - size * (rng.uniform(1.8, 2.2) if kind < 0.2 else rng.uniform(0.75, 1.05))   # a tall letter now and then
            bottom = base + (size * rng.uniform(0.7, 1.0) if kind > 0.86 else 0.0)                   # or a tail under the line
            step = size * rng.uniform(0.55, 1.0)
            if kind > 0.55:        # a loop: up, over and back down
                points += [(x + step * 0.25, top), (x + step * 0.7, top + size * 0.25), (x + step * 0.45, bottom + rng.uniform(-1, 1)),
                           (x + step, base - size * rng.uniform(0.15, 0.45))]
            else:                  # a stroke: up and down
                points += [(x + step * 0.35, top + rng.uniform(-1, 1)), (x + step * 0.6, bottom + rng.uniform(-1, 1)),
                           (x + step, base - size * rng.uniform(0.15, 0.45))]
            x += step
            if x > end:
                break
        leaning = [((px_ + (base - py_) * 0.32) * SCALE, py_ * SCALE) for px_, py_ in curve(points)]
        draw.line(leaning, fill=255, width=width * SCALE, joint="curve")
        x += size * rng.uniform(0.9, 1.6)
        base += rng.uniform(-0.7, 0.7)                                # it wanders off the line


def run(ink: Image.Image, wet: Image.Image, length: int) -> Image.Image:
    """Ink where water got to it: it feathers out and trails down the sheet."""
    sharp = np.asarray(ink, dtype=np.float32)
    soft = np.asarray(ink.filter(ImageFilter.GaussianBlur(2.4)), dtype=np.float32)
    trail = soft.copy()
    for dy in range(1, length):
        shifted = np.zeros_like(soft)
        shifted[dy:] = soft[:-dy]
        trail = np.maximum(trail, shifted * (1.0 - dy / length) ** 1.6 * 0.8)
    amount = np.asarray(wet, dtype=np.float32) / 255.0
    out = sharp * (1.0 - 0.8 * amount) + trail * amount * 1.25
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "L")


def lay(sheet: Image.Image, colour: tuple[int, int, int], mask: Image.Image, strength: float = 1.0) -> Image.Image:
    """`colour` laid on the sheet through `mask`."""
    if strength < 1.0:
        mask = mask.point(lambda v: int(v * strength))
    return Image.composite(Image.new("RGB", sheet.size, colour), sheet, mask)


def job_sheet(seed: int) -> Image.Image:
    """A repair job sheet from a printed pad: a heading, a numbered box, who
    and where, a table of work and parts, remarks, three tick boxes, two
    signatures and a rubber stamp. Filled in by hand, then soaked."""
    rng, grain = random.Random(seed), np.random.default_rng(seed)

    # --- what the press printed --------------------------------------------
    printed = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(printed)
    d.rectangle([px(0.06, 0.05), px(0.94, 0.965)], outline=255, width=2)
    d.rectangle([px(0.10, 0.072), px(0.60, 0.104)], fill=255)                 # the firm's name, in heavy type
    greek(d, 0.10, 0.56, 0.116, 0.009, rng)
    greek(d, 0.10, 0.46, 0.133, 0.009, rng)
    d.rectangle([px(0.68, 0.072), px(0.90, 0.126)], outline=255, width=2)     # the sheet's number
    greek(d, 0.70, 0.78, 0.079, 0.007, rng)
    for x0, x1, label in ((0.10, 0.47, 0.065), (0.53, 0.90, 0.07)):           # date, flat
        greek(d, x0, x0 + label, 0.178, 0.009, rng)
        d.line([px(x0 + label + 0.012, 0.188), px(x1, 0.188)], fill=255, width=1)
    for x0, x1, label in ((0.10, 0.90, 0.11),):                               # name
        greek(d, x0, x0 + label, 0.212, 0.009, rng)
        d.line([px(x0 + label + 0.012, 0.222), px(x1, 0.222)], fill=255, width=1)
    top, row, rows = 0.25, 0.046, 9
    columns = (0.10, 0.18, 0.72, 0.90)
    d.rectangle([px(columns[0], top), px(columns[-1], top + row * 0.72)], fill=90)   # the heading band, a tint
    for x0, x1 in zip(columns, columns[1:]):
        greek(d, x0 + 0.012, min(x0 + 0.012 + 0.16, x1 - 0.012), top + row * 0.24, 0.009, rng)
    bottom = top + row * 0.72 + row * rows
    for x in columns:
        d.line([px(x, top), px(x, bottom)], fill=255, width=2)
    for i in range(rows + 1):
        y = top + row * 0.72 + row * i
        d.line([px(columns[0], y), px(columns[-1], y)], fill=255, width=1 if 0 < i < rows else 2)
    d.line([px(columns[0], top), px(columns[-1], top)], fill=255, width=2)
    greek(d, 0.10, 0.24, bottom + 0.022, 0.009, rng)                          # remarks
    for i in range(2):
        d.line([px(0.10, bottom + 0.062 + 0.036 * i), px(0.90, bottom + 0.062 + 0.036 * i)], fill=255, width=1)
    boxes_y = bottom + 0.122
    for i in range(3):
        x = 0.10 + 0.27 * i
        d.rectangle([px(x, boxes_y), (px(x, boxes_y)[0] + 18, px(x, boxes_y)[1] + 18)], outline=255, width=2)
        greek(d, x + 0.04, x + 0.21, boxes_y + 0.005, 0.009, rng)
    for x0, x1 in ((0.10, 0.40), (0.60, 0.90)):                               # signatures
        d.line([px(x0, 0.925), px(x1, 0.925)], fill=255, width=1)
        greek(d, x0 + 0.05, x1 - 0.05, 0.934, 0.007, rng)

    # --- what was written and stamped on it --------------------------------
    pen = Image.new("L", (W * SCALE, H * SCALE), 0)
    d = ImageDraw.Draw(pen)
    scribble(d, 0.185, 0.36, 0.186, 11, rng)
    scribble(d, 0.62, 0.74, 0.186, 12, rng)
    scribble(d, 0.23, 0.62, 0.220, 11, rng)
    for i in range(5):                                                        # five lines of work, four rows left empty
        y = top + row * 0.72 + row * (i + 0.72)
        scribble(d, 0.118, 0.158, y, 10, rng)
        scribble(d, 0.20, rng.uniform(0.42, 0.69), y, 11, rng)
        if i != 3:
            scribble(d, 0.76, 0.86, y, 10, rng)
    scribble(d, 0.10, 0.78, bottom + 0.060, 11, rng)
    scribble(d, 0.10, 0.33, bottom + 0.096, 11, rng)
    scribble(d, 0.13, 0.36, 0.918, 17, rng, width=3)                          # one signature; the other line is empty
    pen = pen.resize((W, H), Image.LANCZOS)
    d = ImageDraw.Draw(pen)
    d.line([px(0.20, top + row * 6.3), px(0.70, top + row * 9.5)], fill=255, width=2)   # the empty rows struck through
    tick = px(0.10 + 0.27, boxes_y)
    d.line([(tick[0] + 2, tick[1] + 9), (tick[0] + 8, tick[1] + 16), (tick[0] + 24, tick[1] - 6)], fill=255, width=3)

    serial = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(serial)
    for i in range(5):
        x = 0.722 + 0.031 * i
        d.rounded_rectangle([px(x, 0.094), px(x + 0.02, 0.118)], radius=4, fill=255)

    stamp = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(stamp)
    cx, cy, r = px(0.70, 0.86)[0], px(0.70, 0.86)[1], 74
    d.ellipse([cx - r, cy - r * 0.62, cx + r, cy + r * 0.62], outline=255, width=5)
    d.ellipse([cx - r + 12, cy - r * 0.62 + 10, cx + r - 12, cy + r * 0.62 - 10], outline=255, width=2)
    d.rectangle([cx - 44, cy - 7, cx + 44, cy + 7], fill=255)
    stamp = stamp.rotate(13, center=(cx, cy), resample=Image.BICUBIC)
    stamp = ImageChops.multiply(stamp, noise(grain, 10, 3).point(lambda v: min(255, int(v * 1.5))))   # a tired pad

    # --- the water ------------------------------------------------------------
    # Wet from the lower left, where the sheet lay in it; only the corner by
    # the sheet's number stayed dry. One tide line where the puddle stopped:
    # darkest at the edge, fading inward, and not equally strong all along.
    fall = np.linspace(0.0, 1.0, H, dtype=np.float32)[:, None] * 1.1 + np.linspace(0.5, 0.0, W, dtype=np.float32)[None, :]
    blotch = np.asarray(noise(grain, 150, 60), dtype=np.float32) / 255.0
    wet_field = np.clip((fall - 0.27 + (blotch - 0.5) * 0.9) * 3.0, 0.0, 1.0)
    wet = Image.fromarray((wet_field * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(8))
    hard = wet.point(lambda v: 255 if v > 118 else 0)
    line = ImageChops.subtract(hard, hard.filter(ImageFilter.MinFilter(5)))
    patchy = noise(grain, 46, 14).point(lambda v: max(0, min(255, int((v - 70) * 2.4))))
    tide = ImageChops.add(ImageChops.multiply(line.filter(ImageFilter.GaussianBlur(1.4)), patchy),
                          ImageChops.multiply(line.filter(ImageFilter.GaussianBlur(9)), hard).point(lambda v: int(v * 0.9)))

    # --- the sheet --------------------------------------------------------------
    mottle = np.asarray(noise(grain, 70, 26), dtype=np.float32) - 128.0
    fibre = grain.normal(0.0, 3.2, (H, W)).astype(np.float32)
    damp = np.asarray(wet, dtype=np.float32) / 255.0
    shade = 1.0 + mottle * 0.0011 + fibre / 255.0 - damp * 0.13
    channels = [np.clip(c * shade - damp * yellowing, 0, 255) for c, yellowing in zip(PAPER, (2.0, 7.0, 22.0))]
    sheet = Image.fromarray(np.stack(channels, axis=-1).astype(np.uint8), "RGB")
    for crease_at, across in ((0.5, True), (0.5, False)):                       # folded in four, once
        line = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(line)
        d.line([px(0.0, crease_at), px(1.0, crease_at)] if across else [px(crease_at, 0.0), px(crease_at, 1.0)], fill=255, width=2)
        sheet = lay(sheet, (182, 172, 148), line.filter(ImageFilter.GaussianBlur(1.3)), 0.55)
    sheet = lay(sheet, TIDE, tide, 0.5)
    sheet = lay(sheet, PRINT, printed.filter(ImageFilter.GaussianBlur(0.6)), 0.86)
    sheet = lay(sheet, SERIAL, run(serial, wet, 30).filter(ImageFilter.GaussianBlur(1.4)), 0.8)
    sheet = lay(sheet, STAMP, run(stamp, wet, 46).filter(ImageFilter.GaussianBlur(1.1)), 0.5)
    sheet = lay(sheet, PEN, run(pen, wet, 70).filter(ImageFilter.GaussianBlur(0.7)), 0.9)
    rust = Image.new("L", (W, H), 0)                                            # where the clip's spring sat
    ImageDraw.Draw(rust).rounded_rectangle([px(0.24, -0.02), px(0.76, 0.03)], radius=12, fill=255)
    sheet = lay(sheet, (132, 78, 40), ImageChops.multiply(rust.filter(ImageFilter.GaussianBlur(9)), noise(grain, 14, 4)), 0.75)
    edge = Image.new("L", (W, H), 255)                                          # thumbed and dirty round the edge
    ImageDraw.Draw(edge).rectangle([14, 14, W - 15, H - 15], fill=0)
    return lay(sheet, (120, 108, 88), edge.filter(ImageFilter.GaussianBlur(11)), 0.42)


# name -> (what draws it, seed)
def sticky_note(seed: int) -> Image.Image:
    """A yellow sticky note written in black felt pen, stuck on the
    generator-room door (owner, 3 Dec 2026: "a note like a sticky note saying
    that the keys should be with the security"): four hasty lines, the last
    one short and underlined twice. Square: the top W x W of the canvas."""
    rng, grain = random.Random(seed), np.random.default_rng(seed)
    sheet = Image.new("RGB", (W, H), (234, 212, 96))
    sheet = lay(sheet, (196, 168, 66), noise(grain, 40, 18), 0.25)         # uneven dye
    glue = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glue).rectangle([0, 0, W, int(W * 0.16)], fill=255)
    sheet = lay(sheet, (214, 190, 80), glue.filter(ImageFilter.GaussianBlur(6)), 0.35)   # the glue strip
    ink = Image.new("L", (W * SCALE, H * SCALE), 0)
    draw = ImageDraw.Draw(ink)
    for i, y in enumerate((0.25, 0.36, 0.47, 0.58)):
        scribble(draw, 0.1, 0.9 if i < 3 else 0.55, y, 30, rng, width=5)
    for k in range(2):
        yk = 0.615 + 0.018 * k
        draw.line([(0.1 * W * SCALE, yk * H * SCALE), (0.58 * W * SCALE, (yk - 0.006) * H * SCALE)],
                  fill=255, width=4 * SCALE)
    ink = ink.resize((W, H), Image.LANCZOS)
    sheet = lay(sheet, (24, 24, 30), ink)
    return sheet.crop((0, 0, W, W))


PAPERS = {
    "job_sheet": (job_sheet, 203),
    "sticky_note": (sticky_note, 6),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (draw, seed) in PAPERS.items():
        path = OUT / f"paper_{name}_albedo.jpg"
        draw(seed).save(path, quality=92)
        print("wrote", path.relative_to(ROOT))


if __name__ == "__main__":
    main()
