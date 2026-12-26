#!/usr/bin/env python3
"""Generate 21 handcrafted Sea-of-Stars-grade multi-tile decorative sprites for Greenfield rooms."""

import json
import math
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
MANIFEST_PATH = ROOT / "data" / "asset_manifest.json"


def _hex(code: str, a: int = 255) -> tuple[int, int, int, int]:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


OUT = _hex("#2A1F2D")
SHD = _hex("#1D1B2E", 95)


def _protected_paths() -> set[str]:
    if not MANIFEST_PATH.exists():
        return set()
    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    return {
        str(v.get("path", "")).replace("\\", "/")
        for v in data.get("assets", {}).values()
        if v.get("protected", False)
    }


def _outline(im: Image.Image, col: tuple[int, int, int, int] = OUT) -> Image.Image:
    w, h = im.size
    out = im.copy()
    src = im.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        dst[x, y] = col
                        break
    return out


def _save(im: Image.Image, rel: str) -> None:
    if rel in _protected_paths() and (ROOT / rel).exists():
        print(f"[Protected] Skipping {rel}")
        return
    dst = ROOT / rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    im.save(dst, format="PNG", optimize=True)


def build_all_decor() -> dict[str, Image.Image]:
    items: dict[str, Image.Image] = {}

    # 1. decor_attic_rug.png (96x56) — ONE seamless hand-woven emerald & champagne-gold compass tapestry rug!
    im = Image.new("RGBA", (96, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Tasseled fringe on left & right edges
    for fy in range(4, 52, 3):
        d.line([(0, fy), (4, fy)], fill=_hex("#E8D6A7"))
        d.line([(91, fy), (95, fy)], fill=_hex("#E8D6A7"))
    d.rectangle([4, 2, 91, 53], fill=_hex("#234D45"), outline=OUT)
    d.rectangle([6, 4, 89, 51], fill=_hex("#2F695B"), outline=_hex("#E5B756"))
    d.rectangle([9, 7, 86, 48], fill=_hex("#26574C"), outline=_hex("#C95B48"))
    # Central woven diamond compass star
    cx, cy = 48, 28
    d.polygon([(cx, 12), (cx + 22, cy), (cx, 44), (cx - 22, cy)], fill=_hex("#3B7D6A"), outline=_hex("#E5B756"))
    d.polygon([(cx, 17), (cx + 12, cy), (cx, 39), (cx - 12, cy)], fill=_hex("#C95B48"), outline=_hex("#FCE08B"))
    d.polygon([(cx, 21), (cx + 6, cy), (cx, 35), (cx - 6, cy)], fill=_hex("#FCE08B"))
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=_hex("#4ECDC4"))
    for kx, ky in ((13, 11), (82, 11), (13, 44), (82, 44)):
        d.rectangle([kx - 1, ky - 1, kx + 1, ky + 1], fill=_hex("#FCE08B"))
    items["assets/sprites/decor/decor_attic_rug.png"] = im

    # 2. decor_door_rug.png (36x16) — clean woven stairs runner mat
    im = Image.new("RGBA", (36, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for fy in range(3, 13, 3):
        d.line([(0, fy), (2, fy)], fill=_hex("#E8D6A7"))
        d.line([(33, fy), (35, fy)], fill=_hex("#E8D6A7"))
    d.rectangle([3, 2, 32, 13], fill=_hex("#8F5E38"), outline=OUT)
    d.rectangle([5, 4, 30, 11], fill=_hex("#C9965E"), outline=_hex("#FCE08B"))
    d.line([(9, 7), (26, 7)], fill=_hex("#9E6B40"))
    items["assets/sprites/decor/decor_door_rug.png"] = im

    # 3. decor_sunbeam.png (80x96) — warm diagonal morning sunlight shaft from attic window
    im = Image.new("RGBA", (80, 96), (0, 0, 0, 0))
    px = im.load()
    for y in range(96):
        left_x = 18 - y * 0.18
        right_x = 58 + y * 0.22
        fade_y = max(0.0, 1.0 - (y / 96.0) ** 1.3)
        for x in range(80):
            if left_x <= x <= right_x:
                edge = min(x - left_x, right_x - x)
                fade_x = min(1.0, edge / 9.0)
                a = int(68 * fade_y * fade_x)
                if a > 2:
                    px[x, y] = (255, 240, 185, a)
    items["assets/sprites/decor/decor_sunbeam.png"] = im

    # 4. decor_attic_beams.png (256x14) — cozy overhead timber attic rafters
    im = Image.new("RGBA", (256, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 255, 5], fill=_hex("#4A2E20"))
    d.line([(0, 5), (255, 5)], fill=_hex("#261613"))
    d.line([(0, 1), (255, 1)], fill=_hex("#6E4732"))
    for bx in (24, 96, 160, 232):
        d.rectangle([bx - 4, 0, bx + 4, 12], fill=_hex("#593827"), outline=_hex("#261613"))
        d.line([(bx - 2, 1), (bx - 2, 11)], fill=_hex("#7A5138"))
    items["assets/sprites/decor/decor_attic_beams.png"] = im

    # 5. decor_desk_stool.png (14x14)
    im = Image.new("RGBA", (14, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 10, 11, 13], fill=SHD)
    d.rectangle([4, 7, 5, 11], fill=_hex("#6E4429"))
    d.rectangle([8, 7, 9, 11], fill=_hex("#6E4429"))
    d.ellipse([2, 2, 11, 8], fill=_hex("#B57C4F"))
    d.ellipse([3, 3, 9, 6], fill=_hex("#D49E6A"))
    items["assets/sprites/decor/decor_desk_stool.png"] = _outline(im)

    # 6. decor_map_basket.png (18x20) — wicker basket brimming with rolled map scrolls!
    im = Image.new("RGBA", (18, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 15, 15, 19], fill=SHD)
    # Rolled parchment scrolls sticking out
    for sx, sy, sh in ((4, 2, 9), (8, 1, 10), (11, 3, 8)):
        d.rectangle([sx, sy, sx + 2, sy + sh], fill=_hex("#F5ECD4"))
        d.point((sx + 1, sy), fill=_hex("#C99E4E"))
        d.line([(sx, sy + 4), (sx + 2, sy + 4)], fill=_hex("#C9473B"))
    # Woven wicker basket
    d.rounded_rectangle([3, 9, 14, 17], radius=2, fill=_hex("#9E6B3E"))
    for wy in (11, 13, 15):
        d.line([(4, wy), (13, wy)], fill=_hex("#6E4526"))
    d.rectangle([3, 9, 14, 10], fill=_hex("#C99159"))
    items["assets/sprites/decor/decor_map_basket.png"] = _outline(im)

    # 7. decor_book_stack.png (16x14) — cozy floor pile of books + tiny brass candle
    im = Image.new("RGBA", (16, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([1, 10, 14, 13], fill=SHD)
    d.rectangle([2, 8, 12, 11], fill=_hex("#3B6E9C"))
    d.line([(3, 9), (11, 9)], fill=_hex("#F5ECD4"))
    d.rectangle([3, 5, 13, 8], fill=_hex("#B8473B"))
    d.line([(4, 6), (12, 6)], fill=_hex("#F5ECD4"))
    d.rectangle([5, 3, 11, 5], fill=_hex("#4A8556"))
    d.rectangle([7, 1, 8, 3], fill=_hex("#FCE08B"))
    items["assets/sprites/decor/decor_book_stack.png"] = _outline(im)

    # 8. decor_potted_herb.png (16x22)
    im = Image.new("RGBA", (16, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([3, 17, 12, 21], fill=SHD)
    d.polygon([(4, 12), (11, 12), (10, 19), (5, 19)], fill=_hex("#C46841"))
    d.rectangle([3, 11, 12, 13], fill=_hex("#DE8254"))
    # Lush fern leaves
    d.ellipse([2, 4, 13, 12], fill=_hex("#3B7850"))
    d.ellipse([3, 2, 11, 9], fill=_hex("#63AD5E"))
    d.ellipse([5, 3, 9, 6], fill=_hex("#99D472"))
    items["assets/sprites/decor/decor_potted_herb.png"] = _outline(im)

    # 9. decor_wall_lantern.png (12x18) — warm glowing brass sconce
    im = Image.new("RGBA", (12, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([0, 3, 11, 15], fill=_hex("#FCE08B", 55))
    d.rectangle([4, 2, 7, 5], fill=_hex("#8F6A2E"))
    d.rectangle([3, 5, 8, 12], fill=_hex("#E5B756"))
    d.rectangle([4, 6, 7, 11], fill=_hex("#FFF5B8"))
    d.rectangle([4, 12, 7, 14], fill=_hex("#8F6A2E"))
    items["assets/sprites/decor/decor_wall_lantern.png"] = im

    # 10. decor_travel_trunk.png (26x20) — brass-bound leather explorer chest
    im = Image.new("RGBA", (26, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 15, 23, 19], fill=SHD)
    d.rounded_rectangle([2, 4, 23, 17], radius=2, fill=_hex("#7A462B"))
    d.rectangle([3, 5, 22, 9], fill=_hex("#9E5E3B"))
    d.line([(2, 9), (23, 9)], fill=_hex("#4A291B"))
    for bx in (6, 19):
        d.rectangle([bx, 4, bx + 1, 17], fill=_hex("#E5B756"))
    d.rectangle([11, 8, 14, 11], fill=_hex("#FCE08B"))
    items["assets/sprites/decor/decor_travel_trunk.png"] = _outline(im)

    # 11. decor_oak_tree.png (48x56) — lush multi-layered storybook village oak tree!
    im = Image.new("RGBA", (48, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Soft dappled ground shadow
    d.ellipse([4, 42, 43, 54], fill=SHD)
    # Gnarled warm timber trunk + roots
    d.polygon([(19, 49), (21, 30), (27, 30), (29, 49)], fill=_hex("#7A4D30"))
    d.polygon([(20, 49), (21, 30), (24, 30), (23, 49)], fill=_hex("#9E6A44"))
    d.polygon([(16, 49), (21, 45), (27, 45), (32, 49)], fill=_hex("#633C26"))
    # Layered rounded canopy puffs (deep teal-green -> emerald -> sunlit leaf -> golden crown)
    puffs_dark = [(4, 16, 26, 38), (22, 16, 44, 38), (10, 6, 38, 34)]
    for box in puffs_dark:
        d.ellipse(box, fill=_hex("#234A3E"))
    puffs_mid = [(6, 14, 26, 34), (21, 15, 42, 34), (11, 5, 37, 29)]
    for box in puffs_mid:
        d.ellipse(box, fill=_hex("#3C7D52"))
    puffs_hi = [(8, 12, 24, 27), (20, 12, 37, 26), (13, 4, 34, 21)]
    for box in puffs_hi:
        d.ellipse(box, fill=_hex("#65B35F"))
    puffs_sun = [(14, 5, 28, 15), (10, 12, 19, 19), (24, 11, 33, 17)]
    for box in puffs_sun:
        d.ellipse(box, fill=_hex("#9ED973"))
    # Little sunlit fruit/blossom dots
    for bx, by in ((16, 18), (31, 20), (22, 10)):
        d.point((bx, by), fill=_hex("#FFF5B8"))
    items["assets/sprites/decor/decor_oak_tree.png"] = _outline(im)

    # 12. decor_plaza_compass.png (96x64) — inlaid stone & turquoise Star-Compass plaza centerpiece!
    im = Image.new("RGBA", (96, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = 48, 32
    d.ellipse([6, 4, 90, 60], fill=_hex("#B5AB98", 160), outline=_hex("#8C8272", 210), width=2)
    d.ellipse([12, 8, 84, 56], fill=_hex("#CFC6B4", 175), outline=_hex("#E5B756", 200), width=1)
    # 4-point inlaid stone compass rose
    d.polygon([(cx, 9), (cx + 8, cy), (cx, 55), (cx - 8, cy)], fill=_hex("#E8DFC8", 210), outline=_hex("#948A78", 210))
    d.polygon([(14, cy), (cx, cy - 7), (82, cy), (cx, cy + 7)], fill=_hex("#E8DFC8", 210), outline=_hex("#948A78", 210))
    d.ellipse([cx - 8, cy - 6, cx + 8, cy + 6], fill=_hex("#4ECDC4", 140), outline=_hex("#8F6A2E", 200))
    d.ellipse([cx - 4, cy - 3, cx + 4, cy + 3], fill=_hex("#9BF2EA", 180))
    items["assets/sprites/decor/decor_plaza_compass.png"] = im

    # 13. decor_cottage_window.png (20x20) — shuttered cottage window + blooming flowerbox!
    im = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([1, 2, 4, 14], fill=_hex("#3C7D52"))
    d.rectangle([15, 2, 18, 14], fill=_hex("#3C7D52"))
    d.rectangle([4, 2, 15, 14], fill=_hex("#6E4429"))
    d.rectangle([5, 3, 14, 13], fill=_hex("#5B8FC4"))
    d.rectangle([5, 3, 9, 8], fill=_hex("#8ECBF0"))
    d.line([(9, 3), (9, 13)], fill=_hex("#6E4429"))
    d.line([(5, 8), (14, 8)], fill=_hex("#6E4429"))
    # Terracotta flowerbox
    d.rectangle([3, 14, 16, 18], fill=_hex("#B85B3B"))
    for fx, fc in ((5, "#65B35F"), (7, "#F57A8E"), (9, "#65B35F"), (11, "#FFF5B8"), (13, "#65B35F"), (14, "#F57A8E")):
        d.rectangle([fx, 12, fx + 1, 14], fill=_hex(fc))
    items["assets/sprites/decor/decor_cottage_window.png"] = _outline(im)

    # 14. decor_chimney.png (16x22) — stone chimney with wispy smoke curl
    im = Image.new("RGBA", (16, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([7, 1, 12, 5], fill=_hex("#FAF6EA", 150))
    d.ellipse([5, 4, 9, 8], fill=_hex("#FAF6EA", 180))
    d.rectangle([3, 9, 12, 20], fill=_hex("#8C97A8"))
    d.rectangle([2, 8, 13, 10], fill=_hex("#C2CBD6"))
    d.rectangle([4, 10, 11, 12], fill=_hex("#5E6778"))
    items["assets/sprites/decor/decor_chimney.png"] = _outline(im)

    # 15. decor_uncle_ba_shed.png (88x60) — Uncle Ba's cottage shed WITH meteorite roof hole!
    im = Image.new("RGBA", (88, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([4, 52, 84, 59], fill=SHD)
    # Stone & warm timber shed walls
    d.rectangle([8, 30, 80, 55], fill=_hex("#E8DEC6"))
    d.rectangle([8, 49, 80, 55], fill=_hex("#7D8796"))
    for bx in (8, 32, 56, 78):
        d.rectangle([bx, 30, bx + 2, 55], fill=_hex("#6E4429"))
    # Shed wooden double door & tiny window
    d.rounded_rectangle([38, 36, 52, 55], radius=2, fill=_hex("#8A5836"))
    d.line([(45, 36), (45, 55)], fill=_hex("#4A2D1D"))
    d.rectangle([16, 36, 26, 44], fill=_hex("#5B8FC4"), outline=_hex("#6E4429"))
    # Sloped terracotta shingled roof
    d.polygon([(2, 32), (10, 8), (78, 8), (86, 32)], fill=_hex("#C9513B"))
    for ry in range(12, 31, 4):
        d.line([(6, ry), (82, ry)], fill=_hex("#94382F"))
    d.line([(10, 9), (78, 9)], fill=_hex("#E67553"), width=2)
    # Iconic comical METEORITE HOLE punched through right side of roof with turquoise scorch glow!
    d.ellipse([54, 13, 72, 27], fill=_hex("#2A1F2D"))
    d.ellipse([56, 15, 70, 25], fill=_hex("#14121C"))
    d.arc([53, 12, 73, 28], start=0, end=360, fill=_hex("#4ECDC4"), width=1)
    # Splintered roof planks around the hole
    d.line([(53, 19), (56, 17)], fill=_hex("#E6B37C"))
    d.line([(70, 23), (74, 24)], fill=_hex("#E6B37C"))
    items["assets/sprites/decor/decor_uncle_ba_shed.png"] = _outline(im)

    # 16. decor_lantern_post.png (14x34) — wrought-iron village lamp post with warm glow
    im = Image.new("RGBA", (14, 34), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([3, 29, 10, 33], fill=SHD)
    d.ellipse([0, 1, 13, 14], fill=_hex("#FCE08B", 65))
    d.rectangle([6, 10, 7, 30], fill=_hex("#3B4254"))
    d.rectangle([4, 29, 9, 31], fill=_hex("#525B70"))
    d.rectangle([4, 4, 9, 11], fill=_hex("#E5B756"))
    d.rectangle([5, 5, 8, 10], fill=_hex("#FFF8CC"))
    d.polygon([(3, 4), (6, 1), (10, 4)], fill=_hex("#3B4254"))
    items["assets/sprites/decor/decor_lantern_post.png"] = im

    # 17. decor_bench.png (30x16)
    im = Image.new("RGBA", (30, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 11, 27, 15], fill=SHD)
    d.rectangle([5, 8, 7, 13], fill=_hex("#3B4254"))
    d.rectangle([22, 8, 24, 13], fill=_hex("#3B4254"))
    d.rectangle([3, 3, 26, 6], fill=_hex("#B57C4F"))
    d.rectangle([3, 7, 26, 10], fill=_hex("#CFA06B"))
    d.line([(3, 6), (26, 6)], fill=_hex("#6E4429"))
    items["assets/sprites/decor/decor_bench.png"] = _outline(im)

    # 18. decor_barrels.png (24x20) — two distinct iron-hooped pickle barrels + small veggie crate
    im = Image.new("RGBA", (24, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([1, 15, 22, 19], fill=SHD)
    # Left barrel
    d.rounded_rectangle([2, 4, 11, 17], radius=3, fill=_hex("#9E683E"))
    d.ellipse([2, 3, 11, 7], fill=_hex("#C99159"))
    d.line([(2, 9), (11, 9)], fill=_hex("#525B70"), width=1)
    d.line([(2, 14), (11, 14)], fill=_hex("#525B70"), width=1)
    # Right wooden crate
    d.rectangle([12, 8, 21, 17], fill=_hex("#B5804C"), outline=_hex("#6E4429"))
    d.rectangle([14, 10, 19, 15], fill=_hex("#9E683E"))
    d.line([(13, 12), (20, 12)], fill=_hex("#6E4429"))
    # Fresh green cabbages / radishes peeking in crate
    d.ellipse([13, 6, 17, 10], fill=_hex("#63AD5E"))
    d.ellipse([16, 6, 20, 10], fill=_hex("#82C96B"))
    items["assets/sprites/decor/decor_barrels.png"] = _outline(im)

    # 19. decor_flowerbed.png (32x16) — stone-rimmed village flowerbed
    im = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([1, 5, 30, 14], radius=4, fill=_hex("#949CA8"))
    d.rounded_rectangle([3, 4, 28, 11], radius=3, fill=_hex("#5C3F2C"))
    d.ellipse([4, 2, 27, 10], fill=_hex("#3E8552"))
    for fx, fy, fc in (
        (6, 5, "#FFF5B8"), (10, 4, "#F57A8E"), (14, 6, "#A6D9F7"),
        (18, 4, "#FFF5B8"), (22, 6, "#F57A8E"), (25, 5, "#FCE08B"),
    ):
        d.rectangle([fx, fy, fx + 1, fy + 1], fill=_hex(fc))
    items["assets/sprites/decor/decor_flowerbed.png"] = _outline(im)

    # 20. decor_wind_bunting.png (88x20) — festive hanging wind-pennants across the plaza!
    im = Image.new("RGBA", (88, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(x, int(2 + math.sin(x / 87.0 * math.pi) * 8)) for x in range(88)]
    d.line(pts, fill=_hex("#5C3A26"), width=1)
    colors = ["#E5B756", "#4ECDC4", "#E66A53", "#FAF4E3"]
    for i, x in enumerate(range(6, 82, 9)):
        y = int(2 + math.sin(x / 87.0 * math.pi) * 8)
        d.polygon([(x, y), (x + 6, y + 1), (x + 3, y + 8)], fill=_hex(colors[i % len(colors)]), outline=OUT)
    items["assets/sprites/decor/decor_wind_bunting.png"] = im

    # 21. decor_signpost_east.png (20x24)
    im = Image.new("RGBA", (20, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 19, 13, 22], fill=SHD)
    d.rectangle([9, 4, 10, 20], fill=_hex("#6E4429"))
    d.polygon([(4, 6), (15, 6), (18, 9), (15, 12), (4, 12)], fill=_hex("#C9965E"))
    d.line([(6, 9), (14, 9)], fill=_hex("#6E4429"))
    items["assets/sprites/decor/decor_signpost_east.png"] = _outline(im)

    return items


def main() -> None:
    built = build_all_decor()
    for rel, im in built.items():
        _save(im, rel)
    print(f"Generated {len(built)} handcrafted decor sprites in assets/sprites/decor/!")


if __name__ == "__main__":
    main()
