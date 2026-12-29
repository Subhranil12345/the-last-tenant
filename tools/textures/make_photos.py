"""The prints in the framed photographs (clutter kit Frame_Photo,
props/decor/framed_photo.tscn; household kit Frame_Standing,
props/decor/standing_photo.tscn). Owner, 18 Dec 2026: "add photos to the
photo frames ... appropriately": real photographs in place of the generated
faceless placeholders (make_placeholder_photos.py, retired; in Git).

Only Rijksmuseum photographs with an explicit CC0 record are used.
The source manifest also lists historical candidates that are not shipped.
The source checksum and license are checked before writing any texture.

    python tools/textures/make_photos.py [name ...]

Each print (PRINTS) is cropped to the print's shape, toned like an old
silver print (sepia or cold, by age), faded, foxed and damp-stained a
little, never over a face: whose faces these are no one in the building
can tell any more, but they are faces. Mounted on its card and laid out as
the frames' print surfaces map it (the middle 67% of a square texture: the
picture is drawn 686 x 1024 and pasted in the middle of 1024 x 1024).

Writes
  assets/textures/photos/photo_<name>_albedo.jpg       one per PRINTS entry
  art_source/texture_overrides/<frame model>_artwork_albedo.png
        the default print of each frame model (fetch_polyhaven_models.py copies
        overrides over a model's own texture), and that texture itself
        (assets/textures/<frame model>_artwork/..._albedo.jpg, as the fetch
        script writes it), so the frames show it without fetching again
  assets/textures/photos/CREDITS.md
"""
import hashlib
import json
import pathlib
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art_source" / "photos" / "source"
OUT = ROOT / "assets" / "textures" / "photos"
OVERRIDES = ROOT / "art_source" / "texture_overrides"
TEXTURES = ROOT / "assets" / "textures"
SIZE = 1024
W, H = 686, 1024   # the visible print (51 x 76 cm in the hanging frame)

# name -> (source file, crop (left, top, right, bottom) as fractions of the
# source or None for the largest 2:3 crop round its middle, tone, seed).
# tone: "sepia" (a warm old print), "cold" (a later gelatin print, grey-black).
PRINTS: dict[str, tuple[str, tuple[float, float, float, float] | None, str, int]] = {
    # The corridors (gen_building.py `frames`).
    "elder": ("sitter_b.jpg", (0.21, 0.135, 0.8, 0.69), "sepia", 11),       # a woman in a crested kimono, seated
    "family": ("family_b.jpg", (0.18, 0.14, 0.79, 0.79), "sepia", 37),      # grandmother with the baby, a young couple
    "couple": ("couple_a.jpg", (0.2, 0.14, 0.8, 0.74), "sepia", 23),        # a wedding portrait
    "household": ("family_studio.jpg", (0.18, 0.212, 0.804, 0.771), "sepia", 41),
    "portrait": ("lone_b.jpg", (0.23, 0.16, 0.74, 0.65), "sepia", 43),       # a young woman, her hair dressed high
    # 103: over the sofa, and the photograph on the nightstand (the find).
    "group": ("temple_group.jpg", (0.133, 0.151, 0.862, 0.806), "sepia", 67),
    "sitter": ("sitter_a.jpg", (0.21, 0.145, 0.785, 0.68), "sepia", 79),     # a young woman in an armchair
    "terrace": ("pair_b.jpg", (0.115, 0.157, 0.87, 0.824), "cold", 89),
    # 203.
    "duo": ("pair_a.jpg", (0.135, 0.15, 0.875, 0.867), "cold", 97),
    # 303, where they hang upside down; the pair jumps at the knock (S6).
    "row": ("studio_trio.jpg", (0.145, 0.132, 0.85, 0.858), "cold", 113),
    "lone": ("lone_a.jpg", (0.225, 0.155, 0.775, 0.675), "sepia", 131),     # a young woman, half length
    "pair": ("couple_b.jpg", (0.24, 0.165, 0.77, 0.68), "sepia", 149),      # another wedding portrait
}
# Frame model -> the print it shows when no picture is set on it (the
# standing frame is 103's find, "Old photograph").
DEFAULTS = {"hanging_picture_frame_01": "elder", "standing_picture_frame_01": "terrace"}


def crop_to_print(img: Image.Image, box) -> Image.Image:
    """The source cut to the print's 2:3 shape: `box` first if given, then
    the largest 2:3 rectangle round the middle of what is left."""
    if box:
        l, t, r, b = box
        img = img.crop((int(l * img.width), int(t * img.height), int(r * img.width), int(b * img.height)))
    # Keep both ends of a wide group intact inside the upright frame.
    if img.width > img.height:
        return ImageOps.pad(img, (W, H), method=Image.LANCZOS, color=(189, 176, 155), centering=(0.5, 0.46))
    aim = W / H
    if img.width / img.height > aim:
        w = int(img.height * aim)
        x = (img.width - w) // 2
        img = img.crop((x, 0, x + w, img.height))
    else:
        h = int(img.width / aim)
        y = (img.height - h) // 2
        img = img.crop((0, y, img.width, y + h))
    return img.resize((W, H), Image.LANCZOS)


def tone(img: Image.Image, kind: str) -> Image.Image:
    grey = ImageOps.autocontrast(img.convert("L"), cutoff=0.5)
    if kind == "cold":
        return ImageOps.colorize(grey, black=(22, 22, 24), white=(226, 222, 210), mid=(120, 118, 112))
    return ImageOps.colorize(grey, black=(36, 24, 14), white=(234, 218, 182), mid=(138, 106, 70))


def age(photo: Image.Image, rng: random.Random) -> Image.Image:
    """Faded, grained, foxed; a damp stain creeping in from one corner (never
    reaching the middle, where the faces are); silvering at the edges."""
    photo = Image.blend(photo, Image.new("RGB", (W, H), (208, 192, 156)), 0.14)
    photo = ImageEnhance.Contrast(photo).enhance(0.9)
    grain = Image.effect_noise((W, H), 22).convert("RGB")
    photo = Image.blend(photo, ImageChops.multiply(photo, grain), 0.22)
    corner = rng.choice(((0, 0), (W, 0), (0, H), (W, H)))
    stain = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(stain)
    for _ in range(7):
        r = rng.uniform(0.08, 0.17) * W
        bx = corner[0] + rng.uniform(-0.12, 0.12) * W
        by = corner[1] + rng.uniform(-0.1, 0.1) * H
        sd.ellipse((bx - r, by - r * 1.2, bx + r, by + r * 1.2), fill=255)
    stain = stain.filter(ImageFilter.GaussianBlur(12)).point(lambda v: 255 if v > 110 else 0)
    inner = stain.filter(ImageFilter.GaussianBlur(5))
    rim = ImageChops.subtract(inner, stain.filter(ImageFilter.GaussianBlur(14)))
    photo = Image.composite(Image.blend(photo, Image.new("RGB", (W, H), (128, 98, 62)), 0.28), photo, inner)
    photo = Image.composite(Image.blend(photo, Image.new("RGB", (W, H), (78, 56, 34)), 0.5), photo,
                            rim.point(lambda v: min(255, v * 3)))
    draw = ImageDraw.Draw(photo, "RGBA")
    for _ in range(90):   # foxing, thicker toward the edges
        fx, fy = rng.uniform(0, W), rng.uniform(0, H)
        if abs(fx - W / 2) < W * 0.3 and abs(fy - H * 0.42) < H * 0.3 and rng.random() < 0.8:
            continue
        fr = rng.uniform(0.8, 3.0)
        draw.ellipse((fx - fr, fy - fr, fx + fr, fy + fr), fill=(96, 66, 36, rng.randint(40, 110)))
    for _ in range(4):    # scratches in the emulsion
        sx, sy = rng.uniform(0, W), rng.uniform(0, H)
        length, lean = rng.uniform(40, 220), rng.uniform(-0.25, 0.25)
        draw.line((sx, sy, sx + length * lean, sy + length), fill=(236, 226, 200, rng.randint(40, 90)), width=1)
    # Silvering: a cold sheen creeping in from the edges.
    edge = ImageOps.invert(Image.radial_gradient("L")).resize((int(W * 1.3), int(H * 1.3)))
    edge = edge.crop((int(W * 0.15), int(H * 0.15), int(W * 0.15) + W, int(H * 0.15) + H))
    sheen = edge.point(lambda v: max(0, 70 - v))
    photo = Image.composite(Image.new("RGB", (W, H), (150, 156, 164)), photo, sheen)
    vignette = ImageOps.invert(Image.radial_gradient("L")).resize((int(W * 1.5), int(H * 1.5)))
    vignette = vignette.crop((int(W * 0.25), int(H * 0.25), int(W * 0.25) + W, int(H * 0.25) + H))
    vignette = vignette.point(lambda v: int(170 + min(v * 1.6, 255) * 0.33)).convert("RGB")
    return ImageChops.multiply(photo, vignette).filter(ImageFilter.GaussianBlur(0.5))


def make(name: str) -> Image.Image:
    file, box, kind, seed = PRINTS[name]
    rng = random.Random(seed)
    photo = age(tone(crop_to_print(Image.open(SOURCE / file).convert("RGB"), box), kind), rng)
    # Mounted on card, yellowed, a little wider at the foot (as studio mounts were).
    card = Image.new("RGB", (W, H), (212, 198, 164))
    m, foot = 30, 64
    card.paste(photo.resize((W - 2 * m, H - m - foot), Image.LANCZOS), (m, m))
    ImageDraw.Draw(card).rectangle((m - 3, m - 3, W - m + 2, H - foot + 2), outline=(176, 160, 124), width=2)
    sheet = Image.new("RGB", (SIZE, SIZE), (212, 198, 164))
    sheet.paste(card, ((SIZE - W) // 2, 0))
    return sheet


def checked_sources() -> dict:
    manifest = {e["file"]: e for e in json.loads((SOURCE / "manifest.json").read_text(encoding="utf-8"))}
    for file, *_ in PRINTS.values():
        entry = manifest[file]
        if entry["licence_short_name"] != "CC0" or entry["extmetadata"]["License"] != "cc0":
            sys.exit(f"Required CC0 record missing for {file}")
        if entry["sha256"] != hashlib.sha256((SOURCE / file).read_bytes()).hexdigest():
            sys.exit(f"Source content changed for {file}. Verify rights before updating its checksum.")
    return manifest


def credits(manifest: dict) -> None:
    lines = ["# Photographs in the frames", "",
             "Rijksmuseum collection via Wikimedia Commons. All 12 sources carry a",
             "[CC0 1.0 dedication](https://creativecommons.org/publicdomain/zero/1.0/). Cropped, toned and aged by tools/textures/make_photos.py.", ""]
    for name, (file, *_rest) in PRINTS.items():
        e = manifest[file]
        lines += [f"- photo_{name}_albedo.jpg: \"{e['title']}\", {e.get('artist') or 'unknown photographer'},"
                  f" {e.get('date') or 'date unknown'}. {e['commons_page']} . {e['licence_short_name']}:"
                  f" {e['why_public_domain']}"]
    (OUT / "CREDITS.md").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    manifest = checked_sources()
    names = sys.argv[1:] or list(PRINTS)
    unknown = [name for name in names if name not in PRINTS]
    if unknown:
        sys.exit(f"no such print: {', '.join(unknown)} (there are: {', '.join(PRINTS)})")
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
                texture = TEXTURES / f"{model}_artwork" / f"{model}_artwork_albedo.jpg"
                image.save(texture, quality=92)          # as fetch_polyhaven_models.py writes it
                print(f"  {texture.relative_to(ROOT)}")
    credits(manifest)


if __name__ == "__main__":
    main()
