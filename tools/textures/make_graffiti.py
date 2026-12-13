"""Draws the graffiti of Matsubara Heights (the Japanese conversion, approved
13 Dec 2026; its brief, sections 3 and 4): the text table's graffiti.* words
(story/text/text_table.json) written on the building's walls in two hands that
never mix.

  The Occupant  big, repetitive, physically wrong: each character a little
                off its line, the wrong size, leaning; scrawled again and
                again. Dried blood only for the first mark (帰れ, the
                stairwell); soot and grime after; drips where it was wet.
  Maya          small, hesitant, human: thin pencil, a shaky line, one go.
  Unknown, old  faded under a coat of paint: what shows through.

    python tools/textures/make_graffiti.py

Writes assets/textures/graffiti/<key>_albedo.png (colour; alpha = ink cover),
for Godot Decals placed by tools/greybox/gen_building.py (GRAFFITI there).
Seeded: every run gives the same files. A texture is its decal's size at
PX_PER_M (the Occupant's) or PX_PER_M_SMALL.
"""
import json
import math
import pathlib
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "graffiti"
TABLE = json.loads((ROOT / "story" / "text" / "text_table.json").read_text(encoding="utf-8"))["strings"]
HAND = ROOT / "assets" / "fonts" / "yomogi" / "Yomogi-Regular.ttf"
PRINT = ROOT / "assets" / "fonts" / "noto_sans_jp" / "NotoSansJP-Variable.ttf"
PX_PER_M = 640                 # the Occupant's big writing
PX_PER_M_SMALL = 1600          # small writing (pencil, old)

BLOOD_DRIED = (64, 14, 10)
SOOT = (20, 18, 16)
PENCIL = (10, 10, 10)          # darker graphite, so Maya's small basement warning survives torch falloff
OLD_INK = (46, 24, 18)

# key -> (author, size of the decal in metres (w, h), ink, repeats, seed)
GRAFFITI = {
    "graffiti.go_home": ("occupant", (1.3, 0.65), BLOOD_DRIED, 1, 11),
    "graffiti.watching": ("occupant", (1.8, 1.0), SOOT, 5, 23),
    "graffiti.im_here": ("occupant", (0.7, 0.3), SOOT, 1, 37),
    "graffiti.still_here": ("occupant", (1.6, 0.8), SOOT, 3, 41),
    "graffiti.dont_open": ("maya", (0.36, 0.1), PENCIL, 1, 53),
    "graffiti.run": ("maya", (0.3, 0.1), PENCIL, 1, 59),
    "graffiti.help": ("old", (0.55, 0.22), OLD_INK, 1, 67),
}


def _glyph(ch: str, font: ImageFont.FreeTypeFont, angle: float, value: int, heavy: bool) -> Image.Image:
    """One character on a square canvas, centred, turned by angle."""
    box = font.getbbox(ch)
    side = int(max(box[2] - box[0], box[3] - box[1]) * 1.6) + 8
    canvas = Image.new("L", (side, side), 0)
    d = ImageDraw.Draw(canvas)
    ox, oy = (side - (box[2] - box[0])) / 2 - box[0], (side - (box[3] - box[1])) / 2 - box[1]
    for dx, dy in ((0, 0), (2, 1), (-1, 2), (1, -1)) if heavy else ((0, 0),):
        d.text((ox + dx, oy + dy), ch, font=font, fill=value)
    return canvas.rotate(angle, resample=Image.BICUBIC)


def _stamp(layer: Image.Image, glyph: Image.Image, cx: float, cy: float) -> None:
    """Lay a glyph with its middle at (cx, cy); ink adds up, never erases."""
    x, y = int(cx - glyph.size[0] / 2), int(cy - glyph.size[1] / 2)
    under = layer.crop((x, y, x + glyph.size[0], y + glyph.size[1]))
    layer.paste(Image.composite(glyph, under, glyph.point(lambda v: 255 if v else 0)).point(lambda v: v),
                (x, y), glyph)


def _line(layer: Image.Image, text: str, cx: float, cy: float, span: float, height: float, rng: random.Random,
          wobble: float, size_jitter: float, turn: float, slant: float, value: int, heavy: bool) -> None:
    """Write text centred on (cx, cy) across about span pixels, no taller than height."""
    n = len(text)
    em = min(height, span / (n * 0.95))
    step = em * 0.95
    x = cx - step * (n - 1) / 2
    for i, ch in enumerate(text):
        size = max(8, int(em * rng.uniform(1.0 - size_jitter, 1.0 + size_jitter)))
        font = ImageFont.truetype(str(HAND), size)
        lift = (x - cx) * math.tan(math.radians(slant))
        _stamp(layer, _glyph(ch, font, rng.uniform(-turn, turn) - slant, value, heavy),
               x + rng.uniform(-0.06, 0.06) * em, cy - lift + rng.uniform(-wobble, wobble) * em)
        x += step * rng.uniform(0.92, 1.1)


def occupant(text: str, size: tuple[float, float], ink, repeats: int, rng: random.Random) -> Image.Image:
    """Scrawled, again and again: lines of the word at odd heights, sizes and
    slants, each character off its line and the wrong size."""
    w, h = int(size[0] * PX_PER_M), int(size[1] * PX_PER_M)
    layer = Image.new("L", (w, h), 0)
    band = h / repeats
    for k in range(repeats):
        span = w * (0.86 if repeats == 1 else rng.uniform(0.45, 0.8))
        em_cap = band * (0.8 if repeats == 1 else rng.uniform(0.85, 1.25))
        cx = rng.uniform(span / 2 + w * 0.05, w - span / 2 - w * 0.05)
        cy = (k + 0.5) * band + rng.uniform(-0.12, 0.12) * band
        _line(layer, text, cx, cy, span, em_cap, rng, wobble=0.14, size_jitter=0.2, turn=12,
              slant=rng.uniform(-6, 6), value=255, heavy=True)
    return _ink(layer, ink, rng, drips=ink == BLOOD_DRIED, rough=0.35)


def maya(text: str, size: tuple[float, float], ink, rng: random.Random) -> Image.Image:
    """Small, hesitant, one go: a thin pencil line that wavers."""
    w, h = int(size[0] * PX_PER_M_SMALL), int(size[1] * PX_PER_M_SMALL)
    layer = Image.new("L", (w, h), 0)
    _line(layer, text, w / 2, h / 2, w * 0.86, h * 0.62, rng, wobble=0.05, size_jitter=0.06, turn=3,
          slant=rng.uniform(-2, 2), value=255, heavy=False)
    return _ink(layer, ink, rng, drips=False, rough=0.3)


def old(text: str, size: tuple[float, float], ink, rng: random.Random) -> Image.Image:
    """Painted over long ago: the writing shows through in patches."""
    w, h = int(size[0] * PX_PER_M_SMALL), int(size[1] * PX_PER_M_SMALL)
    layer = Image.new("L", (w, h), 0)
    _line(layer, text, w / 2, h / 2, w * 0.86, h * 0.7, rng, wobble=0.08, size_jitter=0.1, turn=6,
          slant=rng.uniform(-3, 3), value=255, heavy=True)
    img = _ink(layer, ink, rng, drips=False, rough=0.2)
    paint = Image.effect_noise((w, h), 60).filter(ImageFilter.GaussianBlur(6))
    mask = paint.point(lambda v: int(max(0, min(255, (v - 70) * 2.5))))
    alpha = Image.composite(img.getchannel("A").point(lambda v: int(v * 0.85)), Image.new("L", (w, h), 0), mask)
    img.putalpha(alpha)
    return img


def _ink(cover: Image.Image, ink, rng: random.Random, drips: bool, rough: float) -> Image.Image:
    """Colour the cover; break its edge with grain (the wall's tooth); let a
    wet ink run down in drips."""
    w, h = cover.size
    if drips:
        d = ImageDraw.Draw(cover)
        px = cover.load()
        for _ in range(int(w / 40)):
            x = rng.randrange(0, w)
            ys = [y for y in range(h) if px[x, y] > 128]
            if not ys:
                continue
            y0 = max(ys)
            length = rng.uniform(0.08, 0.35) * h
            d.line([(x, y0), (x + rng.uniform(-2, 2), min(h - 1, y0 + length))], fill=220, width=rng.choice((2, 3, 4)))
            d.ellipse([x - 3, y0 + length - 3, x + 3, y0 + length + 3], fill=220)
    grain = Image.effect_noise((w, h), 90).filter(ImageFilter.GaussianBlur(0.6))
    cover = cover.filter(ImageFilter.GaussianBlur(1.0))
    a = Image.composite(cover, Image.new("L", (w, h), 0),
                        grain.point(lambda v: 255 if v > 128 * rough else int(v * 1.5)))
    img = Image.new("RGBA", (w, h), ink + (0,))
    img.putalpha(a)
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for key, (author, size, ink, repeats, seed) in GRAFFITI.items():
        assert TABLE[key]["kind"] == "graffiti", key
        text = TABLE[key]["ja"]
        rng = random.Random(seed)
        if author == "occupant":
            img = occupant(text, size, ink, repeats, rng)
        elif author == "maya":
            img = maya(text, size, ink, rng)
        else:
            img = old(text, size, ink, rng)
        path = OUT / f"{key.split('.', 1)[1]}_albedo.png"
        img.save(path)
        print(f"  {path.name}: {img.size[0]}x{img.size[1]} ({size[0]:g} x {size[1]:g} m, {author})")


if __name__ == "__main__":
    main()
