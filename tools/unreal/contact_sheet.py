"""Lays preview renders out on one labelled sheet.

    python tools/unreal/contact_sheet.py <folder> <out.png> [--cols=6] [--match=_front]

Every PNG in <folder> whose name contains --match (all, if omitted) becomes a
cell, labelled with its name, sorted by name.
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont


def main() -> int:
    argv = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if len(argv) != 2:
        print(__doc__)
        return 2
    folder, out = pathlib.Path(argv[0]), pathlib.Path(argv[1])
    cols = int(opts.get("cols", 6))
    cell = int(opts.get("cell", 300))
    match = opts.get("match", "")
    files = sorted(p for p in folder.glob("*.png") if match in p.name)
    if not files:
        print(f"no PNGs matching {match!r} in {folder}")
        return 1
    rows = (len(files) + cols - 1) // cols
    label_h = 22
    first = Image.open(files[0])
    cell_h = int(cell * first.height / first.width)
    sheet = Image.new("RGB", (cols * cell, rows * (cell_h + label_h)), (20, 20, 22))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("arial.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    for i, path in enumerate(files):
        x, y = (i % cols) * cell, (i // cols) * (cell_h + label_h)
        image = Image.open(path).convert("RGB").resize((cell, cell_h), Image.LANCZOS)
        sheet.paste(image, (x, y))
        draw.text((x + 6, y + cell_h + 3), path.stem.replace(match, ""), fill=(230, 230, 230), font=font)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"{len(files)} cells -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
