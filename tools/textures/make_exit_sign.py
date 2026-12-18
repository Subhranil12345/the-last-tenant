"""The face of the green 非常口 (emergency exit) sign of Matsubara Heights
(props/lights/exit_sign.gd; owner, 18 Dec 2026: "more detailing on the
textures and lighting ... to make it scarier"). Drawn procedurally, own work.

    python tools/textures/make_exit_sign.py

Writes assets/textures/signs/exit_sign_face_albedo.png: one face of a Showa
block's hanging exit light (避難口誘導灯), FACE metres at PX_PER_M. On the left a
green square with the running man in white making for a white doorway (the
pictogram, drawn here, never copied); on the right a pale panel where the sign
prints 非常口 in dark green. The lettering is not in the texture: it is a
Label3D in the sign face (assets/fonts/noto_sans_jp/sign_bold.tres) with the
text table's words (sign.emergency_exit), like every lettering in the level.
The face glows (the texture is its emission too), so the dark letters read
against it in the dark.

Old and grimy: the pale panel has yellowed, the corners are darker where dust
sat on the diffuser, and a few dead insects show through it as specks.
"""
import pathlib
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "textures" / "signs"
FACE = (0.36, 0.13)                 # metres: props/lights/exit_sign.gd FACE (change both)
PX_PER_M = 2000
SS = 4                              # drawn this much larger, then scaled down (smooth edges)
GREEN = (22, 150, 78)
WHITE = (236, 244, 236)
PANEL = (226, 228, 204)             # the pale panel, yellowed
SEED = 81


def running_man(draw: ImageDraw.ImageDraw, x0: float, y0: float, s: float, fill, grow: float) -> None:
    """The figure running left, in a square of side s at (x0, y0); `grow`
    thickens every stroke (to draw its green outline first)."""
    def p(u, v):
        return (x0 + u * s, y0 + v * s)

    def limb(points, width):
        w = (width + grow) * s
        pts = [p(*q) for q in points]
        draw.line(pts, fill=fill, width=int(w), joint="curve")
        for q in pts:
            draw.ellipse([q[0] - w / 2, q[1] - w / 2, q[0] + w / 2, q[1] + w / 2], fill=fill)

    r = 0.095 + grow / 2
    cx, cy = p(0.5, 0.17)
    draw.ellipse([cx - r * s, cy - r * s, cx + r * s, cy + r * s], fill=fill)          # head
    limb([(0.55, 0.33), (0.67, 0.57)], 0.17)                                          # torso, leaning in
    limb([(0.55, 0.37), (0.44, 0.5), (0.34, 0.45)], 0.09)                             # the arm ahead
    limb([(0.6, 0.38), (0.73, 0.49), (0.84, 0.45)], 0.09)                             # the arm behind
    limb([(0.66, 0.6), (0.5, 0.7), (0.42, 0.9)], 0.11)                                # the leg ahead
    limb([(0.69, 0.6), (0.8, 0.77), (0.95, 0.79)], 0.11)                              # the leg behind


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rng = random.Random(SEED)
    w, h = round(FACE[0] * PX_PER_M) * SS, round(FACE[1] * PX_PER_M) * SS
    img = Image.new("RGB", (w, h), GREEN)
    draw = ImageDraw.Draw(img)
    # The pictogram's square, with a margin; the doorway on its left.
    side = h * 0.84
    px, py = h * 0.08, h * 0.08
    draw.rectangle([px + side * 0.06, py + side * 0.08, px + side * 0.36, py + side * 0.94], fill=WHITE)   # the doorway
    running_man(draw, px + side * 0.06, py + side * 0.02, side * 0.94, GREEN, 0.05)    # its outline, cut from the door
    running_man(draw, px + side * 0.06, py + side * 0.02, side * 0.94, WHITE, 0.0)
    # The pale panel for the words.
    panel = (h * 1.0, h * 0.1, w - h * 0.1, h * 0.9)
    draw.rounded_rectangle(panel, radius=h * 0.04, fill=PANEL)
    img = img.resize((w // SS, h // SS), Image.LANCZOS)
    w, h = img.size
    # Grime: darker toward the corners and the bottom edge (dust on the
    # diffuser), a few dead insects inside it.
    shade = Image.new("L", (w, h), 255)
    sd = ImageDraw.Draw(shade)
    for k in range(18):
        inset = k * 1.2
        sd.rectangle([inset, inset, w - 1 - inset, h - 1 - inset], outline=int(150 + k * 6))
    shade = shade.filter(ImageFilter.GaussianBlur(5))
    dust = Image.new("L", (w, h), 0)
    dd = ImageDraw.Draw(dust)
    for _ in range(9):
        x, y = rng.uniform(0.25, 0.97) * w, rng.uniform(0.2, 0.92) * h
        r = rng.uniform(1.0, 2.6)
        dd.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=rng.randint(120, 200))
    dust = dust.filter(ImageFilter.GaussianBlur(0.8))
    dark = Image.new("RGB", (w, h), (40, 46, 30))
    img = Image.composite(img, Image.new("RGB", (w, h), (0, 0, 0)), shade)
    img = Image.composite(dark, img, dust)
    path = OUT / "exit_sign_face_albedo.png"
    img.save(path, optimize=True)
    print(f"  {path.name}: {w}x{h} ({FACE[0]:g} x {FACE[1]:g} m)")


if __name__ == "__main__":
    main()
