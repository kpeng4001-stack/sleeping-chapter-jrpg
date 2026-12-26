"""Build the mailbox and bunting for Bell Meadow."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
W25_DIR = ROOT / "assets" / "sprites" / "world25d"

OUTLINE = (42, 31, 45, 255)
SHADOW = (29, 27, 46, 88)


def rgba(rgb: tuple[int, int, int], a: int = 255) -> tuple[int, int, int, int]:
    return (rgb[0], rgb[1], rgb[2], a)


def outline_sprite(im: Image.Image) -> Image.Image:
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                    dst[x, y] = OUTLINE
                    break
    return out


def main() -> None:
    W25_DIR.mkdir(parents=True, exist_ok=True)

    def save_sp(name: str, im: Image.Image) -> None:
        out = W25_DIR / f"{name}.png"
        im.save(out, "PNG", optimize=True)
        print(f"  sprite {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]})")

    # Blue Mailbox (32x48)
    im = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 38, 26, 46], fill=SHADOW)
    body = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([13, 24, 19, 42], fill=(124, 82, 48, 255))
    bd.rounded_rectangle([7, 10, 25, 26], radius=6, fill=(68, 118, 178, 255))
    bd.rectangle([9, 13, 23, 17], fill=(104, 156, 214, 255))
    bd.rectangle([23, 8, 26, 18], fill=(214, 64, 58, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_mailbox_25d", im)

    # Colorful Bunting (160x40)
    im = Image.new("RGBA", (160, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(4, 6), (40, 16), (80, 20), (120, 16), (156, 6)]
    d.line(pts, fill=OUTLINE, width=2)
    cols = [(226, 84, 72), (242, 198, 78), (78, 188, 178), (94, 148, 212)]
    for i in range(10):
        x0 = 12 + i * 14
        sag = int(math.sin((i + 0.5) / 10.0 * math.pi) * 14) + 6
        d.polygon([(x0, sag), (x0 + 11, sag), (x0 + 5, sag + 13)], fill=rgba(cols[i % 4]), outline=OUTLINE)
    save_sp("prop_bunting_25d", im)


if __name__ == "__main__":
    main()
