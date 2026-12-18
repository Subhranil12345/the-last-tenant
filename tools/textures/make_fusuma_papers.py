"""The papers and the glass of the sliding doors (props/door/sliding_panel.gd;
the Japanese conversion's M2 scares, detailed 18 Dec 2026 at the owner's
"add proper detailing for the scares"). Drawn procedurally, so they carry no
rights.

    python tools/textures/make_fusuma_papers.py

Writes assets/textures/fusuma/
  karakami_seigaiha_albedo.jpg   a fusuma's printed paper (唐紙): waves (青海波)
                                 in pale ink on cream torinoko, yellowed, a
                                 tide mark low down, hand grime by both edges
                                 at pull height, one small tear patched over.
                                 103's bedroom door.
  karakami_shippo_albedo.jpg     the same aged paper printed with interlocking
                                 rings (七宝). The closets' panels.
  glass_pattern_height.png       the pattern of a Showa figured glass (型板ガラス):
                                 a seamless tile of soft pillowed cells (hammered), read by
                                 frosted_glass.gdshader as a height map.

A paper maps the whole panel face (u across, v down), so the stains stay
where they are drawn; the panel is about 1 x 2.1 m (0.9 x 1.8 m in a closet),
the texture 1024 x 2048.
"""
import math
import pathlib
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "fusuma"
W, H = 1024, 2048
PAPER = (224, 212, 184)          # torinoko cream
INK = (188, 178, 152)            # the printed pattern, pale
MICA = (232, 224, 204)           # the pattern's lighter fill (mica, 雲母)


def fibres(img: Image.Image, rng: random.Random) -> Image.Image:
    """Long soft fibres and a little mottling in the paper."""
    layer = Image.new("L", img.size, 128)
    draw = ImageDraw.Draw(layer)
    for _ in range(5200):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        a, n = rng.uniform(0, math.pi), rng.uniform(8, 40)
        tone = rng.choice((112, 118, 138, 144))
        draw.line([(x, y), (x + math.cos(a) * n, y + math.sin(a) * n)], fill=tone, width=1)
    mottle = Image.effect_noise((W // 16, H // 16), 22).resize((W, H), Image.BICUBIC)
    layer = Image.blend(layer.filter(ImageFilter.GaussianBlur(0.8)), mottle, 0.35)
    return ImageChops.overlay(img, Image.merge("RGB", (layer, layer, layer)))


def seigaiha(img: Image.Image) -> None:
    """Rows of overlapping fans of concentric arcs, the lower row over the upper."""
    draw = ImageDraw.Draw(img)
    r = 88
    rows = int(H / (r * 0.5)) + 3
    for row in range(-2, rows):
        y = row * r * 0.5
        shift = r if row % 2 else 0
        for col in range(-1, int(W / (2 * r)) + 2):
            x = col * 2 * r + shift
            for k, rr in enumerate((r, r * 0.78, r * 0.56, r * 0.34)):
                fill = MICA if k % 2 == 0 else PAPER
                draw.ellipse([x - rr, y - rr, x + rr, y + rr], fill=fill, outline=INK, width=3)


def shippo(img: Image.Image) -> None:
    """Interlocking rings on a square grid, a small flower where four meet."""
    draw = ImageDraw.Draw(img)
    r = 76
    for row in range(-1, int(H / r) + 2):
        for col in range(-1, int(W / r) + 2):
            x, y = col * r, row * r
            if (row + col) % 2 == 0:
                draw.ellipse([x - r, y - r, x + r, y + r], outline=INK, width=3)
    for row in range(-1, int(H / r) + 2):
        for col in range(-1, int(W / r) + 2):
            if (row + col) % 2:
                x, y = col * r, row * r
                draw.ellipse([x - 7, y - 7, x + 7, y + 7], fill=MICA, outline=INK, width=2)


def age(img: Image.Image, rng: random.Random) -> Image.Image:
    """Yellowed toward the floor, a tide mark low down, grime where hands go,
    a small tear with a patch over it."""
    w, h = img.size
    # Yellowing: more toward the bottom (damp rises), a little everywhere.
    ramp = Image.linear_gradient("L").resize((w, h)).point(lambda v: int(40 + v * 0.55))
    yellow = Image.new("RGB", (w, h), (176, 150, 96))
    img = Image.composite(yellow, img, ramp.point(lambda v: int(v * 0.42)))
    # A tide mark: an uneven blot low on one side, darker at its edge.
    blot = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(blot)
    cx, cy = rng.uniform(0.15, 0.35) * w, h * rng.uniform(0.82, 0.9)
    pts = []
    for i in range(36):
        a = i / 36 * 2 * math.pi
        rad = rng.uniform(0.75, 1.15) * 210
        pts.append((cx + math.cos(a) * rad * 1.2, cy + math.sin(a) * rad))
    d.polygon(pts, fill=255)
    blot = blot.filter(ImageFilter.GaussianBlur(18))
    edge = ImageChops.subtract(blot, blot.filter(ImageFilter.MinFilter(25)).filter(ImageFilter.GaussianBlur(4)))
    img = Image.composite(Image.new("RGB", (w, h), (150, 118, 70)), img, blot.point(lambda v: int(v * 0.26)))
    img = Image.composite(Image.new("RGB", (w, h), (112, 82, 44)), img, edge.point(lambda v: min(255, int(v * 1.6))))
    # Grime by both edges at pull height (the pull is at the panel's middle).
    grime = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(grime)
    for u in (0.085, 0.915):
        for _ in range(26):
            x = u * w + rng.gauss(0, 40)
            y = h * 0.5 + rng.gauss(0, 140)
            s = rng.uniform(10, 34)
            d.ellipse([x - s, y - s, x + s, y + s], fill=rng.randint(18, 46))
    grime = grime.filter(ImageFilter.GaussianBlur(30))
    img = Image.composite(Image.new("RGB", (w, h), (96, 82, 62)), img, grime)
    # A small tear low on the other side, a square of plain paper pasted over half of it.
    tx, ty = rng.uniform(0.62, 0.78) * w, h * rng.uniform(0.7, 0.78)
    patch = Image.new("RGBA", (96, 84), (214, 204, 178, 235))
    ImageDraw.Draw(patch).rectangle([0, 0, 95, 83], outline=(186, 174, 146, 255), width=2)
    patch = patch.rotate(rng.uniform(-7, 7), expand=True, resample=Image.BICUBIC)
    img.paste(patch, (int(tx + 22), int(ty - 52)), patch)
    d = ImageDraw.Draw(img)
    jag, x, y = [], tx, ty
    for _ in range(16):          # a split in the paper, running down and across
        jag.append((x, y))
        x += rng.uniform(3, 8)
        y += rng.uniform(-2, 7)
    d.line(jag, fill=(70, 56, 40), width=3)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def paper(name: str, pattern, seed: int) -> None:
    rng = random.Random(seed)
    img = Image.new("RGB", (W, H), PAPER)
    pattern(img)
    img = img.filter(ImageFilter.GaussianBlur(1.2))      # block-printed ink is soft
    img = fibres(img, rng)
    img = age(img, rng)
    out = OUT / f"karakami_{name}_albedo.jpg"
    img.save(out, quality=90)
    print(f"wrote {out.relative_to(ROOT)}")


def glass_pattern(seed: int = 5) -> None:
    """Pillowed cells on a seamless 256 tile (wrap-around distances to random points)."""
    rng = random.Random(seed)
    n = 256
    points = [(rng.uniform(0, n), rng.uniform(0, n)) for _ in range(110)]
    img = Image.new("L", (n, n))
    px = img.load()
    for y in range(n):
        for x in range(n):
            near = sorted(min(abs(x - qx), n - abs(x - qx)) ** 2 + min(abs(y - qy), n - abs(y - qy)) ** 2
                          for qx, qy in points)[:2]
            # F2 - F1: nothing at a cell's border, rising to its middle: a pillow per cell.
            px[x, y] = int(255 * min((math.sqrt(near[1]) - math.sqrt(near[0])) / 24.0, 1.0) ** 0.8)
    img = img.filter(ImageFilter.GaussianBlur(2.2))
    out = OUT / "glass_pattern_height.png"
    img.save(out)
    print(f"wrote {out.relative_to(ROOT)}")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    paper("seigaiha", seigaiha, 31)
    paper("shippo", shippo, 47)
    glass_pattern()


if __name__ == "__main__":
    main()
