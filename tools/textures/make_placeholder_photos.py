"""Placeholder prints for the framed photographs (clutter kit Frame_Photo,
props/decor/framed_photo.tscn; household kit Frame_Standing,
props/decor/standing_photo.tscn): old studio portraits, faded and damp-damaged,
with the faces already lost. Drawn procedurally, so they carry no rights.
[Placeholder art: the owner decides whose photographs hang in Shanti Niwas.]

    python tools/textures/make_placeholder_photos.py [name ...]

Without names every print is written again. The sitters and the damage are
seeded per print, the film grain is not (PIL's effect_noise takes no seed):
a print written again shows the same picture, but its file differs. To add
a print, name it, and the others stay as they are.

Writes
  assets/textures/photos/photo_<name>_albedo.jpg       one per PHOTOS entry
  art_source/texture_overrides/<frame model>_artwork_albedo.png
        the default print of each frame model (fetch_polyhaven_models.py copies
        overrides over a model's own texture; Poly Haven ships a blank card in
        the hanging frame and a photograph of a canal in the standing one)

Layout: both frames' print surfaces map the middle 67% of a square texture
(u 0.165..0.835, full height), so each picture is drawn 686 x 1024 and pasted
in the middle of a 1024 x 1024 image.
"""
import pathlib
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "photos"
OVERRIDES = ROOT / "art_source" / "texture_overrides"
SIZE = 1024
W, H = 686, 1024   # the visible print (51 x 76 cm)

# name -> (seed, figures). A figure: (centre x, head centre y, head height) as
# fractions of the print, and the tone of the clothes (0 dark .. 1 white).
PHOTOS = {
    "elder": (11, [(0.5, 0.36, 0.26, 0.82)]),
    "couple": (23, [(0.33, 0.37, 0.17, 0.25), (0.68, 0.40, 0.155, 0.78)]),
    "family": (37, [(0.30, 0.27, 0.115, 0.3), (0.68, 0.29, 0.105, 0.75),
                    (0.44, 0.52, 0.09, 0.85), (0.78, 0.56, 0.08, 0.55)]),
    # Inside the flats (the corridor's prints are not repeated behind a door).
    "trio": (53, [(0.25, 0.34, 0.135, 0.3), (0.52, 0.30, 0.15, 0.8), (0.78, 0.35, 0.13, 0.55)]),
    "group": (67, [(0.2, 0.24, 0.095, 0.7), (0.5, 0.22, 0.1, 0.25), (0.8, 0.245, 0.095, 0.8),
                   (0.33, 0.47, 0.09, 0.4), (0.66, 0.48, 0.09, 0.85)]),
    "sitter": (79, [(0.46, 0.42, 0.21, 0.6)]),
    "duo": (97, [(0.34, 0.31, 0.16, 0.75), (0.67, 0.36, 0.145, 0.35)]),
    # Flat 303, where they hang upside down.
    "row": (113, [(0.17, 0.3, 0.1, 0.8), (0.39, 0.27, 0.105, 0.3), (0.61, 0.28, 0.1, 0.7), (0.83, 0.31, 0.095, 0.4)]),
    "lone": (131, [(0.5, 0.33, 0.2, 0.3)]),
    "pair": (149, [(0.36, 0.42, 0.17, 0.5), (0.66, 0.29, 0.15, 0.85)]),
}
# Frame model -> the print it shows when no picture is set on it.
DEFAULTS = {"hanging_picture_frame_01": "elder", "standing_picture_frame_01": "trio"}


def backdrop() -> Image.Image:
    """Painted studio backdrop: lit behind the sitters, darker to the floor."""
    glow = ImageOps.invert(Image.radial_gradient("L")).resize((int(W * 1.7), int(H * 1.3)))
    glow = glow.crop((int(W * 0.35), int(H * 0.05), int(W * 0.35) + W, int(H * 0.05) + H))
    fall = ImageOps.invert(Image.linear_gradient("L")).resize((W, H))
    base = Image.blend(glow, fall, 0.35)
    return base.point(lambda v: int(70 + v * 0.42))


def figure(tone: Image.Image, x: float, y: float, head_h: float, clothes: float, rng: random.Random) -> None:
    """A sitter: hair, a featureless face, neck, shoulders and body running
    off the bottom of the print. Drawn soft: the print has long lost its detail."""
    cx, cy, hh = x * W, y * H, head_h * H
    hw = hh * 0.74
    layer = Image.new("L", (W, H), 0)
    mask = Image.new("L", (W, H), 0)
    draw, cut = ImageDraw.Draw(layer), ImageDraw.Draw(mask)
    cloth = int(40 + clothes * 170)
    shoulder = hw * rng.uniform(1.55, 1.8)
    top = cy + hh * 0.62
    body = [(cx - shoulder, top + hh * 0.35), (cx - hw * 0.5, top), (cx + hw * 0.5, top),
            (cx + shoulder, top + hh * 0.35), (cx + shoulder * 1.12, H + 10), (cx - shoulder * 1.12, H + 10)]
    for d, fill in ((cut, 255), (draw, cloth)):
        d.polygon(body, fill=fill)
        d.ellipse((cx - shoulder, top, cx + shoulder, top + hh * 0.8), fill=fill)
    # Neck and face: one flat pale tone, no features.
    skin = 150
    for d, fill in ((cut, 255), (draw, skin)):
        d.rectangle((cx - hw * 0.24, cy + hh * 0.3, cx + hw * 0.24, top + hh * 0.2), fill=fill)
    for d, fill in ((cut, 255), (draw, 38)):   # hair
        d.ellipse((cx - hw * 0.56, cy - hh * 0.58, cx + hw * 0.56, cy + hh * 0.5), fill=fill)
    draw.ellipse((cx - hw * 0.42, cy - hh * 0.36, cx + hw * 0.42, cy + hh * 0.52), fill=skin)
    soft = max(2.0, hh * 0.035)
    layer = layer.filter(ImageFilter.GaussianBlur(soft))
    mask = mask.filter(ImageFilter.GaussianBlur(soft))
    tone.paste(layer, (0, 0), mask)


def damage(photo: Image.Image, rng: random.Random) -> Image.Image:
    """Fading, grain, foxing, scratches and a damp stain creeping in from a corner."""
    photo = Image.blend(photo, Image.new("RGB", (W, H), (205, 188, 150)), 0.2)   # faded
    grain = Image.effect_noise((W, H), 26).convert("RGB")
    photo = Image.blend(photo, ImageChops.multiply(photo, grain), 0.35)
    # Damp: an irregular stain from one corner, darker toward its rim.
    corner = rng.choice(((0, 0), (W, 0), (0, H), (W, H)))
    stain = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(stain)
    for _ in range(9):
        r = rng.uniform(0.12, 0.3) * W
        bx = corner[0] + rng.uniform(-0.25, 0.25) * W
        by = corner[1] + rng.uniform(-0.2, 0.2) * H
        sd.ellipse((bx - r, by - r * 1.2, bx + r, by + r * 1.2), fill=255)
    stain = stain.filter(ImageFilter.GaussianBlur(14)).point(lambda v: 255 if v > 110 else 0)
    inner = stain.filter(ImageFilter.GaussianBlur(5))
    rim = ImageChops.subtract(inner, stain.filter(ImageFilter.GaussianBlur(16)))
    brown = Image.new("RGB", (W, H), (120, 92, 58))
    photo = Image.composite(Image.blend(photo, brown, 0.3), photo, inner)
    photo = Image.composite(Image.blend(photo, Image.new("RGB", (W, H), (70, 50, 30)), 0.55), photo,
                            rim.point(lambda v: min(255, v * 3)))
    draw = ImageDraw.Draw(photo, "RGBA")
    for _ in range(140):   # foxing
        fx, fy, fr = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0.8, 3.5)
        draw.ellipse((fx - fr, fy - fr, fx + fr, fy + fr), fill=(96, 66, 36, rng.randint(40, 120)))
    for _ in range(7):     # scratches in the emulsion
        sx, sy = rng.uniform(0, W), rng.uniform(0, H)
        length, lean = rng.uniform(40, 260), rng.uniform(-0.25, 0.25)
        draw.line((sx, sy, sx + length * lean, sy + length), fill=(236, 226, 200, rng.randint(50, 110)), width=1)
    vignette = ImageOps.invert(Image.radial_gradient("L")).resize((int(W * 1.5), int(H * 1.5)))
    vignette = vignette.crop((int(W * 0.25), int(H * 0.25), int(W * 0.25) + W, int(H * 0.25) + H))
    vignette = vignette.point(lambda v: int(150 + min(v * 1.6, 255) * 0.41)).convert("RGB")
    return ImageChops.multiply(photo, vignette)


def make(name: str) -> Image.Image:
    seed, figures = PHOTOS[name]
    rng = random.Random(seed)
    tone = backdrop()
    for x, y, head_h, clothes in sorted(figures, key=lambda f: f[1]):   # back row first
        figure(tone, x, y, head_h, clothes, rng)
    tone = tone.filter(ImageFilter.GaussianBlur(1.2))
    photo = ImageOps.colorize(tone, black=(34, 22, 12), white=(236, 220, 184), mid=(140, 108, 72))
    photo = damage(photo, rng)
    # The white paper margin of the print, yellowed.
    bordered = Image.new("RGB", (W, H), (214, 200, 166))
    m = 26
    bordered.paste(photo.resize((W - 2 * m, H - 2 * m)), (m, m))
    sheet = Image.new("RGB", (SIZE, SIZE), (214, 200, 166))
    sheet.paste(bordered, ((SIZE - W) // 2, 0))
    return sheet


def main() -> None:
    names = sys.argv[1:] or list(PHOTOS)
    unknown = [name for name in names if name not in PHOTOS]
    if unknown:
        sys.exit(f"no such print: {', '.join(unknown)} (there are: {', '.join(PHOTOS)})")
    OUT.mkdir(parents=True, exist_ok=True)
    OVERRIDES.mkdir(parents=True, exist_ok=True)
    for name in names:
        image = make(name)
        dest = OUT / f"photo_{name}_albedo.jpg"
        image.save(dest, quality=90)
        print(f"  {dest.relative_to(ROOT)}")
        for model, default in DEFAULTS.items():
            if name == default:
                override = OVERRIDES / f"{model}_artwork_albedo.png"
                image.save(override)
                print(f"  {override.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
