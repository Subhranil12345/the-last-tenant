"""Draws the building's number plates and the floor numbers on its walls
(owner, 23 Dec 2026: "the text written on the elevator and the doors to each
room for ex 1F and all that need to improved it does not go well").

  plates   vitreous enamel, as an estate of the 1960s had them: a pressed
           plate with a raised rim, off-white gone yellow, the number in navy,
           two screws; chipped down to rust at the edge, streaked under the
           screws. One cell of an atlas each, worn by storey (the fifth, shut
           for years, worst). props/signs/number_plate.gd draws them.
  paint    the storey's number brushed on the landing's wall through a
           stencil, worn: a wall Decal (gen_building.py FLOOR_PAINT).
  paper    a sheet from a ruled pad, aged: props/decor/paper_note.gd writes
           on it.
  notice   a sheet of office paper hung out in the damp: the notices on the
           stair gates (gen_building.py STAIR_GATES; the words are Label3Ds).
  register the tenant register lying open in 407 at the end: the years' names
           gone faint, Kuroda Maya's row, and under it a line still wet
           (props/decor/open_register.gd). [His name is not legible: TBD.]

    python tools/textures/make_signs.py

Writes assets/textures/signs/. Seeded: every run gives the same files.
"""
import json
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "signs"
HAND = ROOT / "assets" / "fonts" / "yomogi" / "Yomogi-Regular.ttf"
FACE = ROOT / "assets" / "fonts" / "mplus_rounded" / "MPLUSRounded1c-ExtraBold.ttf"

# number_plate.gd knows these: change both.
DOORS = [f"{storey}{flat:02d}" for storey in range(1, 6) for flat in range(1, 9)]    # 8 to a row
DOOR_CELL = (384, 192)                                                             # 0.30 x 0.15 m
FLOORS = ["B1", "1F", "2F", "3F", "4F", "5F"]                                      # one row
FLOOR_CELL = (256, 256)                                                            # 0.16 x 0.16 m

ENAMEL = np.array([206, 199, 172], np.float32)
NAVY = np.array([20, 30, 52], np.float32)
RUST = np.array([92, 44, 20], np.float32)
IRON = np.array([38, 30, 26], np.float32)
GRIME = np.array([70, 62, 44], np.float32)


def noise(rng, w, h, cell):
    """Smooth value noise 0..1, `cell` pixels to a lattice step."""
    g = rng.random((h // cell + 3, w // cell + 3)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize(((g.shape[1]) * cell, (g.shape[0]) * cell), Image.BICUBIC)
    return np.asarray(im, np.float32)[:h, :w] / 255.0


def fbm(rng, w, h, cell):
    total, weight, out = 0.0, 1.0, np.zeros((h, w), np.float32)
    while cell >= 3:
        out += weight * noise(rng, w, h, cell)
        total, weight, cell = total + weight, weight * 0.55, cell // 2
    return out / total


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def rounded(w, h, inset, radius):
    """Signed distance (pixels, inside positive) to a rounded rectangle's edge."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    qx = np.abs(x + 0.5 - w / 2) - (w / 2 - inset - radius)
    qy = np.abs(y + 0.5 - h / 2) - (h / 2 - inset - radius)
    return radius - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0)


def lettering(w, h, text, height, spacing):
    """The text's cover (0..1), its capitals `height` pixels tall, centred."""
    k = 4
    font = ImageFont.truetype(str(FACE), int(height * k * 1.37))
    im = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(im)
    boxes = []
    for c in text:                                   # the ink's own box: the font's keeps its side bearings
        one = Image.new("L", (w * k, h * k), 0)
        ImageDraw.Draw(one).text((0, 0), c, font=font, fill=255)
        boxes.append(one.getbbox())
    widths = [b[2] - b[0] for b in boxes]
    x = (w * k - sum(widths) - spacing * k * (len(text) - 1)) / 2
    top, low = min(b[1] for b in boxes), max(b[3] for b in boxes)
    for c, b, cw in zip(text, boxes, widths):
        d.text((x - b[0], (h * k - (low - top)) / 2 - top), c, font=font, fill=255)
        x += cw + spacing * k
    return np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255.0


def plate(text, size, seed, wear, letters):
    """Colour, height (0..1) and ORM of one plate."""
    w, h = size
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = rounded(w, h, 0, 20)
    ink = lettering(w, h, text, letters, w * 0.034)
    line = smooth(0, 1.2, edge - 13) * (1 - smooth(0, 1.2, edge - 17))
    navy = np.maximum(ink, line * 0.95)
    colour = ENAMEL * (0.93 + 0.1 * fbm(rng, w, h, 48))[..., None]
    colour = colour * (1 - navy[..., None]) + NAVY * navy[..., None]
    # The enamel is poured thick at the rim and round the letters.
    height = 0.55 + 0.25 * smooth(16, 3, edge) + 0.05 * ink
    rough = np.full((h, w), 0.34, np.float32)
    # Screws, and what has run down from them.
    metal = np.zeros((h, w), np.float32)
    rust = np.zeros((h, w), np.float32)
    points = ((w * 0.062, h / 2), (w * 0.938, h / 2)) if w > h else ((w / 2, h * 0.075), (w / 2, h * 0.925))
    for sx, sy in points:
        r = np.hypot(x - sx, y - sy)
        head = smooth(8.5, 7.0, r)
        slot = head * (np.abs((x - sx) * np.cos(seed) + (y - sy) * np.sin(seed)) < 1.2)
        colour = colour * (1 - head[..., None]) + np.array([92, 82, 70]) * head[..., None] * (1 - 0.7 * slot[..., None])
        height = np.maximum(height, 0.95 * head) - 0.3 * slot
        metal = np.maximum(metal, head * 0.8)
        rust = np.maximum(rust, smooth(17, 7, r + 6 * fbm(rng, w, h, 12) - 3) * 0.8 * (1 - head))
        run = smooth(0, 10, y - sy) * np.exp(-np.maximum(y - sy, 0) / (h * 0.35)) * np.exp(-((x - sx + 3 * np.sin(y / 17)) / 4.5) ** 2)
        rust = np.maximum(rust, run * (0.35 + 0.4 * wear))
    # Chips: at the rim mostly, a few in the field; bare iron, rust round it.
    field = fbm(rng, w, h, 28) + 0.30 * smooth(30, 0, edge) - 0.05
    for _ in range(2 + int(5 * wear)):
        side = rng.random()
        cx, cy = rng.random() * w, (rng.random() < 0.5) * h if side < 0.7 else rng.random() * h
        field += (0.30 + 0.12 * wear) * np.exp(-(((x - cx) / rng.uniform(9, 24)) ** 2 + ((y - cy) / rng.uniform(7, 17)) ** 2))
    cut = 0.86 - 0.10 * wear
    chip = smooth(cut, cut + 0.012, field)
    halo = smooth(cut - 0.10, cut, field) * (1 - chip)
    rust = np.maximum(rust, halo * 0.75)
    iron = IRON + (RUST - IRON) * fbm(rng, w, h, 10)[..., None] * 1.1
    colour = colour * (1 - chip[..., None]) + iron * chip[..., None]
    height = height * (1 - chip) + 0.22 * chip
    colour = colour * (1 - 0.8 * rust[..., None]) + RUST * 0.8 * rust[..., None]
    # Grime: in the rim's angle, down from the top, and hands' height smears.
    dirt = (0.35 + 0.45 * wear) * fbm(rng, w, h, 40) * (0.5 + 0.9 * smooth(26, 6, edge)) + 0.18 * wear * (1 - y / h)
    dirt = np.clip(dirt, 0, 0.8)
    colour = colour * (1 - dirt[..., None]) + GRIME * dirt[..., None] * (0.75 + 0.25 * colour / 255)
    rough = rough + 0.35 * dirt + 0.45 * np.maximum(rust, chip)
    ao = 0.7 + 0.3 * smooth(0, 6, np.abs(edge - 9))
    scratches = noise(rng, w, h, 3)
    rough = np.clip(rough + 0.08 * (scratches - 0.5), 0.2, 1.0)
    return colour, height, np.stack([ao, rough, np.clip(metal + 0.25 * chip, 0, 1)], -1)


def normal(height, strength):
    gx = np.gradient(height, axis=1) * strength
    gy = np.gradient(height, axis=0) * strength
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)          # OpenGL (green up)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def save(array, name, **how):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(array, 0, 255).astype(np.uint8)).save(OUT / name, **how)
    print("wrote", (OUT / name).relative_to(ROOT))


def atlas(name, words, cell, cols, letters, wears, seed):
    w, h = cell
    rows = -(-len(words) // cols)
    colour = np.zeros((rows * h, cols * w, 3), np.float32)
    bumps, orm = np.zeros((rows * h, cols * w, 3), np.float32), np.zeros((rows * h, cols * w, 3), np.float32)
    for i, word in enumerate(words):
        at = np.s_[(i // cols) * h:(i // cols + 1) * h, (i % cols) * w:(i % cols + 1) * w]
        c, up, o = plate(word, cell, seed + i, wears[i], letters)
        colour[at], bumps[at], orm[at] = c, normal(up, 9.0) * 255, o * 255
    save(colour, f"{name}_albedo.png")
    save(bumps, f"{name}_normal.png")
    save(orm, f"{name}_orm.png")


def paint(text, seed):
    """The storey's number, stencilled on the plaster and worn away."""
    n = 768
    rng = np.random.default_rng(seed)
    cover = lettering(n, n, text, n * 0.52, n * 0.05)
    # A stencil's bridges: the plate that was held to the wall.
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    cover *= smooth(3.5, 5.5, np.abs(y - n * 0.5))
    broken = fbm(rng, n, n, 96) * 0.6 + fbm(rng, n, n, 14) * 0.4
    cover = cover * smooth(0.36, 0.46, broken + 0.05)
    grain = noise(rng, n, n, 3)
    cover *= 0.72 + 0.28 * smooth(0.12, 0.5, grain)
    low = smooth(n * 0.45, n * 0.8, y) * fbm(rng, n, n, 60)
    cover *= 1.0 - 0.45 * low
    shade = np.array([26, 42, 45], np.float32) * (0.85 + 0.35 * fbm(rng, n, n, 50))[..., None]
    save(np.dstack([shade, cover * 238]), f"floor_{text.lower()}.png")


def paper():
    w, h = 512, 720
    rng = np.random.default_rng(407)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    colour = np.array([205, 194, 164], np.float32) * (0.9 + 0.14 * fbm(rng, w, h, 90))[..., None]
    for k in range(3, 21):                                     # the pad's rules
        line = np.exp(-((y - k * 34.0) / 0.9) ** 2) * (0.6 + 0.4 * noise(rng, w, h, 20))
        colour = colour * (1 - 0.32 * line[..., None]) + np.array([96, 120, 130]) * 0.32 * line[..., None]
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    stain = smooth(60, 0, edge + 45 * fbm(rng, w, h, 40)) * 0.55
    ring = np.exp(-((np.hypot(x - 390, y - 590) - 72) / 5.0) ** 2) * (0.3 + 0.7 * fbm(rng, w, h, 40)) * 0.5
    stain = np.maximum(stain, ring)
    colour = colour * (1 - stain[..., None]) + np.array([116, 88, 52]) * stain[..., None]
    crease = np.exp(-((y - h * 0.5 - 2 * np.sin(x / 60)) / 1.6) ** 2) + np.exp(-((x - w * 0.5 - 2 * np.sin(y / 70)) / 1.6) ** 2)
    colour *= 1 - 0.18 * np.clip(crease, 0, 1)[..., None]
    save(colour, "note_paper.jpg", quality=92)


def notice():
    w, h = 768, 512
    rng = np.random.default_rng(203)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    colour = np.array([196, 187, 160], np.float32) * (0.86 + 0.2 * fbm(rng, w, h, 120))[..., None]
    # Water has stood in it twice, from below: each time a brown edge where it dried.
    lift = fbm(rng, w, h, 130) * 190
    for level, strength in ((h * 0.50, 0.5), (h * 0.74, 0.75)):
        depth = y + lift - level
        wet = smooth(0, 30, depth)
        line = np.exp(-((depth - 4) / 5.0) ** 2) * (0.55 + 0.45 * noise(rng, w, h, 30))
        colour *= 1 - 0.13 * strength * wet[..., None]
        colour = colour * (1 - 0.6 * strength * line[..., None]) + np.array([108, 78, 42]) * 0.6 * strength * line[..., None]
    # Cockled by it, folded once in four.
    cockle = fbm(rng, w, h, 60)
    colour *= 1 + 0.55 * (np.gradient(cockle, axis=1) * 14 + np.gradient(cockle, axis=0) * 9)[..., None].clip(-0.35, 0.35)
    crease = np.exp(-((y - h * 0.5 - 2 * np.sin(x / 80)) / 1.5) ** 2) + np.exp(-((x - w * 0.5 - 2 * np.sin(y / 60)) / 1.5) ** 2)
    colour *= 1 - 0.2 * np.clip(crease, 0, 1)[..., None]
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    dirt = smooth(34, 0, edge + 26 * fbm(rng, w, h, 30)) * 0.6
    # Rust from the wires at its upper corners (stair_gate.gd TIE_IN), run down.
    for cx in (w * 0.07, w * 0.93):
        spot = np.exp(-(np.hypot(x - cx, y - h * 0.10) / 15) ** 2)
        run = np.exp(-((x - cx - 3 * np.sin(y / 23)) / 5.0) ** 2) * smooth(h * 0.06, h * 0.12, y) * smooth(h * 0.42, h * 0.14, y)
        rust = np.clip(spot + 0.5 * run * (0.5 + 0.5 * noise(rng, w, h, 14)), 0, 1)[..., None] * 0.8
        colour = colour * (1 - rust) + RUST * rust
    colour = colour * (1 - dirt[..., None]) + GRIME * dirt[..., None]
    save(colour, "notice_paper.jpg", quality=92)


def register():
    w, h = 1184, 800                                           # 0.46 x 0.31 m, the spine down the middle
    rng = np.random.default_rng(4070)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    words = json.loads((ROOT / "story" / "text" / "text_table.json").read_text(encoding="utf-8"))["strings"]
    hand = lambda size: ImageFont.truetype(str(HAND), size)
    faint, ink, wet = (Image.new("L", (w, h), 0) for _ in range(3))
    old, now, last = (ImageDraw.Draw(layer) for layer in (faint, ink, wet))
    rules = Image.new("L", (w, h), 0)
    ruled = ImageDraw.Draw(rules)
    now.text((56, 34), words["doc.register_title"]["ja"], font=hand(40), fill=150)
    rows, top, step = 9, 104, 70
    for page, (x0, x1) in enumerate(((44, w // 2 - 40), (w // 2 + 40, w - 44))):
        for r in range(rows + 1):
            ruled.line([(x0, top + r * step), (x1, top + r * step)], fill=190, width=2)
        for c in (0.0, 0.24, 0.66, 1.0):
            ruled.line([(x0 + c * (x1 - x0), top), (x0 + c * (x1 - x0), top + rows * step)], fill=170, width=2)
        for r in range(rows if page == 0 else 6):
            number = f"{401 + r}" if page else ("201" if r == 8 else f"{101 + r}")
            base = top + r * step + 14
            if page and r == 5:
                continue
            old.text((x0 + 16, base), number, font=hand(36), fill=170)
            at = x0 + 0.24 * (x1 - x0) + 18                    # a name nobody can read any more
            for _ in range(rng.integers(3, 5)):
                for _ in range(rng.integers(4, 7)):
                    a = np.array([at + rng.uniform(0, 26), base + 6 + rng.uniform(0, 30)])
                    b = a + rng.uniform(-16, 16, 2)
                    old.line([tuple(a), tuple(b)], fill=int(rng.integers(90, 160)), width=3)
                at += 38
            old.line([(x0 + 0.68 * (x1 - x0), base + 22), (x0 + 0.94 * (x1 - x0), base + 20 + rng.uniform(-4, 4))], fill=130, width=3)
    x0, x1 = w // 2 + 40, w - 44
    hers, his = top + 5 * step + 12, top + 6 * step + 12
    now.text((x0 + 16, hers), "407", font=hand(38), fill=235)
    now.text((x0 + 0.24 * (x1 - x0) + 14, hers - 2), words["doc.maya_name"]["ja"], font=hand(42), fill=235)
    last.text((x0 + 13, his - 3), "407", font=hand(44), fill=255)
    at = x0 + 0.24 * (x1 - x0) + 16                            # his: written fast, the ink still running
    for _ in range(4):
        pen = np.array([at + rng.uniform(0, 12), his + rng.uniform(2, 12)])
        stroke = [tuple(pen)]
        for _ in range(9):                                     # the pen hardly leaves the paper
            pen = np.array([at + rng.uniform(-3, 38), his + rng.uniform(0, 42)]) * 0.75 + pen * 0.25
            stroke.append(tuple(pen))
        last.line(stroke, fill=255, width=5, joint="curve")
        at += 45
    # A hand has gone through it before it dried.
    run = np.asarray(wet, np.float32)
    drag = np.zeros_like(run)
    for k in range(1, 70):
        drag = np.maximum(drag, np.roll(run, (k // 9, k), (0, 1)) * (0.42 * (1 - k / 70)))
    drag *= 0.4 + 0.6 * noise(rng, w, h, 9)
    wet = Image.fromarray(np.maximum(run, drag).clip(0, 255).astype(np.uint8))
    last = ImageDraw.Draw(wet)
    for _ in range(3):
        a = x0 + rng.uniform(0.3, 0.6) * (x1 - x0)
        last.line([(a, his + 36), (a + rng.uniform(-3, 3), his + rng.uniform(56, 120))], fill=230, width=3)
    colour = np.array([214, 203, 172], np.float32) * (0.88 + 0.16 * fbm(rng, w, h, 110))[..., None]
    blot = 0.55 + 0.45 * fbm(rng, w, h, 40)
    for layer, tone, strength, soft in ((rules, (150, 96, 80), 0.5, 0.6), (faint, (92, 84, 84), 0.62, 1.1),
                                        (ink, (34, 34, 52), 0.92, 0.7), (wet, (14, 8, 10), 1.0, 0.8)):
        cover = np.asarray(layer.filter(ImageFilter.GaussianBlur(soft)), np.float32)[..., None] / 255.0 * strength
        if layer is not wet:
            cover = cover * blot[..., None]
        colour = colour * (1 - cover) + np.array(tone, np.float32) * cover
    # The gutter's shade, thumbed corners, damp at the edges.
    colour *= 1 - 0.55 * np.exp(-np.abs(x - w / 2) / 26.0)[..., None]
    edge = np.minimum(np.minimum(x, w - x), np.minimum(y, h - y))
    dirt = smooth(46, 0, edge + 34 * fbm(rng, w, h, 40)) * 0.6
    colour = colour * (1 - dirt[..., None]) + np.array([112, 86, 52]) * dirt[..., None]
    save(colour, "register_pages.jpg", quality=92)


atlas("door_numbers", DOORS, DOOR_CELL, 8, 104, [0.30 + 0.16 * (i // 8) for i in range(len(DOORS))], 100)
atlas("floor_numbers", FLOORS, FLOOR_CELL, len(FLOORS), 112, [0.8, 0.35, 0.45, 0.6, 0.75, 0.9], 900)
for index, storey in enumerate(FLOORS):
    paint(storey, 60 + index)
paper()
notice()
register()
