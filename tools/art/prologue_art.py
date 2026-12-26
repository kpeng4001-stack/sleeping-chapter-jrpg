#!/usr/bin/env python3
"""High-craft 16-bit logical-pixel (3x scaled) portraits (180x180) and Prologue Boss (96x96).

Respects data/asset_manifest.json protected=true flags so finalized/AI-processed art is never overwritten.
"""

import json
import math
import pathlib
from PIL import Image, ImageDraw

try:
    from tools.art.palette import MASTER, hex_rgba
except ImportError:
    from palette import MASTER, hex_rgba

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
MANIFEST_PATH = ROOT / "data" / "asset_manifest.json"
OUTLINE = hex_rgba(MASTER["outline"], 255)


def _protected_paths() -> set[str]:
    if not MANIFEST_PATH.exists():
        return set()
    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    return {
        str(v.get("path", "")).replace("\\", "/")
        for v in data.get("assets", {}).values()
        if v.get("protected", False)
    }


def _save_guarded(img: Image.Image, rel_path: str) -> None:
    if rel_path in _protected_paths() and (ROOT / rel_path).exists():
        print(f"[Protected] Skipping {rel_path}")
        return
    dst = ROOT / rel_path
    dst.parent.mkdir(parents=True, exist_ok=True)
    img.save(dst, format="PNG", optimize=True)
    print(f"Generated {rel_path} ({img.size[0]}x{img.size[1]})")


def _new_portrait_canvas(top_hex: str, bot_hex: str, glow_hex: str) -> Image.Image:
    im = Image.new("RGBA", (60, 60), (0, 0, 0, 0))
    px = im.load()
    tr, tg, tb, _ = hex_rgba(top_hex)
    br, bg, bb, _ = hex_rgba(bot_hex)
    gr, gg, gb, _ = hex_rgba(glow_hex)
    for y in range(60):
        u = y / 59.0
        for x in range(60):
            r = int(tr + (br - tr) * u)
            g = int(tg + (bg - tg) * u)
            b = int(tb + (bb - tb) * u)
            dist = math.hypot((x - 18) / 30.0, (y - 16) / 30.0)
            if dist < 0.85:
                k = (0.85 - dist) * 0.28
                r = min(255, int(r + (gr - r) * k))
                g = min(255, int(g + (gg - g) * k))
                b = min(255, int(b + (gb - b) * k))
            # Subtle 16-bit ordered dither band
            if (x + y) % 2 == 0 and y > 38:
                r = max(0, r - 6)
                g = max(0, g - 6)
                b = max(0, b - 6)
            px[x, y] = (r, g, b, 255)
    return im


def _finish_portrait(im: Image.Image) -> Image.Image:
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, 59, 59], outline=OUTLINE)
    draw.rectangle([1, 1, 58, 58], outline=hex_rgba(MASTER["brass_dark"], 180))
    return im.resize((180, 180), Image.Resampling.NEAREST)


def _draw_bust_base(
    draw: ImageDraw.ImageDraw,
    skin: str,
    skin_sh: str,
    skin_hi: str,
    cloak: str,
    cloak_sh: str,
    cloak_hi: str,
    shirt: str,
    eye_col: str,
    smile: str = "grin",
    blush: bool = True,
) -> None:
    c_skin = hex_rgba(skin)
    c_skin_sh = hex_rgba(skin_sh)
    c_skin_hi = hex_rgba(skin_hi)
    c_cloak = hex_rgba(cloak)
    c_cloak_sh = hex_rgba(cloak_sh)
    c_cloak_hi = hex_rgba(cloak_hi)
    c_shirt = hex_rgba(shirt)
    c_eye = hex_rgba(eye_col)

    # Shoulders & cloak
    draw.polygon([(8, 59), (14, 42), (46, 42), (52, 59)], fill=c_cloak, outline=OUTLINE)
    draw.polygon([(14, 43), (24, 43), (21, 58), (10, 58)], fill=c_cloak_hi)
    draw.polygon([(38, 43), (46, 43), (50, 58), (39, 58)], fill=c_cloak_sh)
    # Collar / inner shirt V
    draw.polygon([(22, 42), (38, 42), (33, 56), (27, 56)], fill=c_shirt, outline=OUTLINE)

    # Neck + chin shadow
    draw.rectangle([25, 36, 34, 44], fill=c_skin, outline=OUTLINE)
    draw.rectangle([26, 37, 33, 39], fill=c_skin_sh)

    # Ears
    draw.ellipse([15, 24, 20, 31], fill=c_skin_sh, outline=OUTLINE)
    draw.ellipse([40, 24, 45, 31], fill=c_skin, outline=OUTLINE)

    # Head shape
    draw.rounded_rectangle([17, 13, 43, 38], radius=9, fill=c_skin, outline=OUTLINE)
    # Soft top-left highlight & bottom-right shadow
    draw.arc([18, 14, 42, 37], start=190, end=270, fill=c_skin_hi, width=2)
    draw.arc([18, 14, 42, 37], start=15, end=105, fill=c_skin_sh, width=2)

    # Eyes (expressive 16-bit JRPG eyes)
    for ex in (23, 33):
        draw.rectangle([ex, 24, ex + 4, 29], fill=hex_rgba("#FAF6EA"))
        draw.rectangle([ex + 1, 25, ex + 3, 29], fill=c_eye)
        draw.point((ex + 1, 25), fill=hex_rgba("#FFFFFF"))
        draw.line([(ex - 1, 24), (ex + 5, 24)], fill=OUTLINE, width=1)

    if blush:
        c_blush = hex_rgba("#E88A78", 130)
        draw.rectangle([20, 30, 23, 31], fill=c_blush)
        draw.rectangle([37, 30, 40, 31], fill=c_blush)

    # Nose
    draw.point((30, 29), fill=c_skin_sh)
    draw.point((30, 30), fill=c_skin_sh)

    # Mouth
    if smile == "grin":
        draw.line([(27, 33), (30, 34), (34, 33)], fill=OUTLINE, width=1)
        draw.line([(28, 34), (33, 34)], fill=hex_rgba("#FAF6EA"), width=1)
    elif smile == "smirk":
        draw.line([(27, 33), (31, 33), (34, 32)], fill=OUTLINE, width=1)
    elif smile == "laugh":
        draw.chord([26, 31, 34, 36], start=0, end=180, fill=hex_rgba("#9C4A33"), outline=OUTLINE)
        draw.line([(27, 33), (33, 33)], fill=hex_rgba("#FAF6EA"), width=1)
    else:
        draw.line([(27, 33), (33, 33)], fill=OUTLINE, width=1)


def make_raine_portrait() -> Image.Image:
    im = _new_portrait_canvas("#4A6E65", "#263D3B", "#E8C56B")
    d = ImageDraw.Draw(im)
    # Hair back
    d.rounded_rectangle([14, 10, 46, 33], radius=8, fill=hex_rgba("#5C3C28"), outline=OUTLINE)
    _draw_bust_base(d, "#F7D3B5", "#DCA484", "#FCE7D4", "#366B53", "#23473A", "#508F6E", "#F4EBD0", "#2C5949", "smirk")
    # Leather map strap across chest
    d.line([(16, 44), (36, 58)], fill=hex_rgba("#785231"), width=3)
    d.line([(16, 44), (36, 58)], fill=hex_rgba("#E5B756"), width=1)
    # Messy front bangs
    hair_d = hex_rgba("#6E4930")
    hair_l = hex_rgba("#9E6D49")
    d.polygon([(16, 18), (22, 9), (38, 9), (44, 18), (40, 22), (35, 16), (30, 21), (24, 17), (19, 22)], fill=hair_d, outline=OUTLINE)
    d.polygon([(20, 12), (28, 10), (35, 12), (32, 16), (23, 15)], fill=hair_l)
    # Brass goggles on forehead
    d.rectangle([16, 13, 44, 16], fill=hex_rgba("#553B2E"), outline=OUTLINE)
    for gx in (20, 32):
        d.ellipse([gx, 10, gx + 8, 17], fill=hex_rgba("#E5B756"), outline=OUTLINE)
        d.ellipse([gx + 2, 12, gx + 6, 15], fill=hex_rgba("#4ECDC4"))
        d.point((gx + 3, 13), fill=hex_rgba("#FFFFFF"))
    # Brows
    d.line([(22, 22), (27, 22)], fill=OUTLINE)
    d.line([(33, 21), (38, 22)], fill=OUTLINE)
    return _finish_portrait(im)


def make_hilda_portrait() -> Image.Image:
    im = _new_portrait_canvas("#6E382D", "#361D1C", "#F29F4B")
    d = ImageDraw.Draw(im)
    # Silver griddle shield peeking behind shoulder
    d.ellipse([36, 26, 58, 56], fill=hex_rgba("#B5C2D4"), outline=OUTLINE)
    d.ellipse([39, 30, 55, 52], fill=hex_rgba("#D8E4F0"), outline=hex_rgba("#78869C"))
    # High ponytail behind head
    d.polygon([(36, 8), (51, 14), (54, 30), (44, 34), (38, 22)], fill=hex_rgba("#8C3427"), outline=OUTLINE)
    d.polygon([(40, 12), (49, 17), (49, 26), (43, 24)], fill=hex_rgba("#C4523B"))
    # Hair back
    d.rounded_rectangle([15, 11, 45, 32], radius=8, fill=hex_rgba("#8C3427"), outline=OUTLINE)
    _draw_bust_base(d, "#F7D3B5", "#DCA484", "#FCE7D4", "#B85C32", "#7D3720", "#D97C4A", "#FAF6EA", "#5C2A1E", "laugh")
    # Chili apron bib & icon
    d.rectangle([22, 46, 38, 59], fill=hex_rgba("#FAF6EA"), outline=OUTLINE)
    d.line([(24, 43), (24, 47)], fill=hex_rgba("#D95B43"), width=2)
    d.line([(36, 43), (36, 47)], fill=hex_rgba("#D95B43"), width=2)
    d.ellipse([28, 50, 32, 55], fill=hex_rgba("#D95B43"))
    d.point((30, 49), fill=hex_rgba("#6FA85B"))
    # Front bangs + gold hairband
    d.polygon([(16, 20), (20, 10), (40, 10), (44, 20), (39, 17), (32, 19), (26, 16), (20, 21)], fill=hex_rgba("#A83E2D"), outline=OUTLINE)
    d.line([(20, 12), (40, 12)], fill=hex_rgba("#E5B756"), width=2)
    d.line([(22, 22), (27, 21)], fill=OUTLINE)
    d.line([(33, 21), (38, 22)], fill=OUTLINE)
    return _finish_portrait(im)


def make_uncle_ba_portrait() -> Image.Image:
    im = _new_portrait_canvas("#7A603B", "#3B2820", "#E8C56B")
    d = ImageDraw.Draw(im)
    _draw_bust_base(d, "#E8BA96", "#C4916E", "#F5D4B8", "#78573B", "#4D3726", "#9E7754", "#E8DEC8", "#3B2820", "grin", blush=False)
    # Rustic cloth bandana / farmer cap
    d.chord([14, 7, 46, 25], start=180, end=360, fill=hex_rgba("#4E6E58"), outline=OUTLINE)
    d.rectangle([15, 16, 45, 20], fill=hex_rgba("#D95B43"), outline=OUTLINE)
    # Bushy white-grey eyebrows & big cheerful mustache
    d.line([(21, 22), (27, 22)], fill=hex_rgba("#D8DCE6"), width=2)
    d.line([(33, 22), (39, 22)], fill=hex_rgba("#D8DCE6"), width=2)
    d.ellipse([22, 30, 31, 35], fill=hex_rgba("#C8CCD6"), outline=OUTLINE)
    d.ellipse([29, 30, 38, 35], fill=hex_rgba("#C8CCD6"), outline=OUTLINE)
    # Apron straps
    d.rectangle([23, 47, 37, 59], fill=hex_rgba("#C49A52"), outline=OUTLINE)
    return _finish_portrait(im)


def make_roland_portrait() -> Image.Image:
    im = _new_portrait_canvas("#354C6B", "#1D243D", "#FCE08B")
    d = ImageDraw.Draw(im)
    # Billowing snow-white cape collar
    d.polygon([(6, 59), (10, 36), (50, 36), (54, 59)], fill=hex_rgba("#E6EEF8"), outline=OUTLINE)
    # Golden hair back
    d.rounded_rectangle([14, 10, 46, 34], radius=9, fill=hex_rgba("#CFA038"), outline=OUTLINE)
    _draw_bust_base(d, "#F7D9BE", "#DCAB89", "#FFF0E0", "#B8C6DB", "#7D8DA8", "#F0F5FC", "#35589A", "#3568B0", "smirk")
    # Gold shoulder trim & chest crest
    d.rectangle([13, 42, 22, 46], fill=hex_rgba("#E5B756"), outline=OUTLINE)
    d.rectangle([38, 42, 47, 46], fill=hex_rgba("#E5B756"), outline=OUTLINE)
    d.ellipse([27, 46, 33, 52], fill=hex_rgba("#E5B756"), outline=OUTLINE)
    # Dramatic flowing blonde bangs
    d.polygon([(15, 22), (20, 8), (41, 8), (46, 22), (39, 17), (33, 21), (27, 15), (20, 23)], fill=hex_rgba("#F2C95A"), outline=OUTLINE)
    d.polygon([(22, 10), (34, 10), (30, 15), (24, 14)], fill=hex_rgba("#FFF0A6"))
    # Comical tiny wheat stalk stuck in his hair!
    d.line([(36, 9), (43, 3)], fill=hex_rgba("#D99B38"), width=1)
    for wx, wy in ((39, 6), (41, 4), (43, 3)):
        d.ellipse([wx - 1, wy - 1, wx + 1, wy + 1], fill=hex_rgba("#FCE08B"), outline=OUTLINE)
    d.line([(22, 22), (27, 23)], fill=hex_rgba("#8F6A2E"))
    d.line([(33, 23), (38, 22)], fill=hex_rgba("#8F6A2E"))
    return _finish_portrait(im)


def make_narrator_portrait() -> Image.Image:
    # 4x supersampled (1440x1440 -> 360x360) modern luminous celestial astrolabe emblem
    S = 1440
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    cx, cy = S // 2, S // 2
    for y in range(0, S, 2):
        for x in range(0, S, 2):
            dist = math.hypot(x - cx, y - cy) / 760.0
            k = max(0.0, 1.0 - dist)
            r = int(14 + 22 * k)
            g = int(19 + 38 * k)
            b = int(38 + 56 * k)
            if dist < 0.65:
                glow = ((0.65 - dist) / 0.65) ** 2 * 0.45
                r = min(255, int(r + 65 * glow))
                g = min(255, int(g + 195 * glow))
                b = min(255, int(b + 190 * glow))
            col = (r, g, b, 255)
            px[x, y] = col
            px[x + 1, y] = col
            px[x, y + 1] = col
            px[x + 1, y + 1] = col

    d = ImageDraw.Draw(im)
    c_out = (12, 15, 24, 255)
    c_gd = (138, 111, 58, 255)
    c_gm = (212, 179, 102, 255)
    c_gh = (249, 232, 176, 255)
    c_shine = (255, 250, 224, 255)
    c_teal_d = (26, 128, 128, 255)
    c_teal = (78, 205, 196, 255)
    c_teal_h = (196, 255, 248, 255)

    # Delicate luminous outer celestial rings
    d.ellipse([160, 160, S - 160, S - 160], outline=(78, 205, 196, 95), width=6)
    d.ellipse([210, 210, S - 210, S - 210], outline=(249, 232, 176, 80), width=4)
    d.ellipse([250, 250, S - 250, S - 250], fill=(18, 24, 44, 225), outline=c_out, width=14)
    d.ellipse([264, 264, S - 264, S - 264], outline=c_gd, width=22)
    d.ellipse([272, 272, S - 272, S - 272], outline=c_gh, width=8)
    d.ellipse([306, 306, S - 306, S - 306], outline=c_gd, width=6)

    # Fine engraved astrolabe degree ticks (every 5 degrees)
    for deg in range(0, 360, 5):
        rad = math.radians(deg)
        if deg % 45 == 0:
            r_in, r_out, w_line, col = 370, 445, 8, c_gh
        elif deg % 15 == 0:
            r_in, r_out, w_line, col = 395, 445, 5, c_gm
        else:
            r_in, r_out, w_line, col = 420, 445, 3, c_gd
        d.line(
            [(cx + math.cos(rad) * r_in, cy + math.sin(rad) * r_in),
             (cx + math.cos(rad) * r_out, cy + math.sin(rad) * r_out)],
            fill=col,
            width=w_line,
        )

    # Minor diagonal faceted compass blades
    for ang in (45, 135, 225, 315):
        rad = math.radians(ang)
        rl, rr = math.radians(ang - 14), math.radians(ang + 14)
        tip = (cx + math.cos(rad) * 355, cy + math.sin(rad) * 355)
        left = (cx + math.cos(rl) * 120, cy + math.sin(rl) * 120)
        right = (cx + math.cos(rr) * 120, cy + math.sin(rr) * 120)
        d.polygon([(cx, cy), left, tip], fill=c_gm, outline=c_out)
        d.polygon([(cx, cy), tip, right], fill=c_gd, outline=c_out)

    # Major cardinal faceted champagne-gold star needles
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang)
        rl, rr = math.radians(ang - 15), math.radians(ang + 15)
        tip = (cx + math.cos(rad) * 515, cy + math.sin(rad) * 515)
        left = (cx + math.cos(rl) * 135, cy + math.sin(rl) * 135)
        right = (cx + math.cos(rr) * 135, cy + math.sin(rr) * 135)
        d.polygon([(cx, cy), left, tip], fill=c_shine, outline=c_out)
        d.polygon([(cx, cy), tip, right], fill=c_gm, outline=c_out)

    # Luminous emerald-wind core crystal with faceted gold bezel
    d.ellipse([595, 595, 845, 845], fill=c_gd, outline=c_out, width=10)
    d.ellipse([616, 616, 824, 824], fill=c_gh, outline=c_out, width=6)
    d.ellipse([644, 644, 796, 796], fill=c_teal_d, outline=c_out, width=8)
    d.ellipse([658, 658, 782, 782], fill=c_teal)
    d.ellipse([672, 668, 738, 728], fill=c_teal_h)
    d.ellipse([686, 678, 712, 702], fill=(255, 255, 255, 255))

    # Crisp 4-point starlight sparkles
    for sx, sy, rs in ((210, 235, 34), (1230, 250, 26), (1195, 1210, 32), (245, 1185, 24)):
        d.polygon([(sx, sy - rs), (sx + rs * 0.22, sy - rs * 0.22), (sx + rs, sy),
                   (sx + rs * 0.22, sy + rs * 0.22), (sx, sy + rs),
                   (sx - rs * 0.22, sy + rs * 0.22), (sx - rs, sy),
                   (sx - rs * 0.22, sy - rs * 0.22)], fill=c_teal_h)

    res = im.resize((360, 360), Image.Resampling.LANCZOS)
    dr = ImageDraw.Draw(res)
    dr.rectangle([0, 0, 359, 359], outline=(18, 21, 32, 255), width=2)
    dr.rectangle([2, 2, 357, 357], outline=(230, 201, 122, 165), width=1)
    return res


def make_boss_windmill_golem() -> Image.Image:
    # 96x96 crisp pixel Boss sprite (48x48 logical scaled 2x -> 96x96 for crisp boss detail)
    im = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    stone = hex_rgba("#9BA6B2")
    stone_hi = hex_rgba("#CED7E0")
    stone_sh = hex_rgba("#647080")
    copper = hex_rgba("#B86639")
    copper_hi = hex_rgba("#E09458")
    copper_sh = hex_rgba("#703922")
    wood = hex_rgba("#A6784B")
    sail = hex_rgba("#F4EBD0")
    teal = hex_rgba("#4ECDC4")
    teal_hi = hex_rgba("#9BF2EA")

    # Giant wooden windmill blades behind back (X-shaped)
    blades = [
        [(24, 18), (6, 4), (11, 2), (26, 15)],
        [(24, 18), (42, 4), (37, 2), (22, 15)],
        [(24, 20), (6, 34), (11, 36), (26, 22)],
        [(24, 20), (42, 34), (37, 36), (22, 22)],
    ]
    for poly in blades:
        d.polygon(poly, fill=sail, outline=OUTLINE)
    d.line([(8, 4), (40, 34)], fill=wood, width=2)
    d.line([(40, 4), (8, 34)], fill=wood, width=2)

    # Heavy stone legs
    d.rectangle([15, 34, 22, 45], fill=stone_sh, outline=OUTLINE)
    d.rectangle([26, 34, 33, 45], fill=stone, outline=OUTLINE)
    d.rectangle([13, 42, 22, 46], fill=copper_sh, outline=OUTLINE)
    d.rectangle([26, 42, 35, 46], fill=copper, outline=OUTLINE)

    # Chunky stone & rusted-copper torso
    d.rounded_rectangle([13, 15, 35, 36], radius=4, fill=stone, outline=OUTLINE)
    d.rectangle([14, 16, 23, 28], fill=stone_hi)
    d.rectangle([28, 22, 34, 35], fill=stone_sh)
    # Rusted copper waist & gear shoulders
    d.rectangle([14, 30, 34, 35], fill=copper, outline=OUTLINE)
    d.ellipse([7, 15, 16, 24], fill=copper_hi, outline=OUTLINE)
    d.ellipse([32, 15, 41, 24], fill=copper, outline=OUTLINE)

    # Heavy mechanical arms
    d.rounded_rectangle([6, 22, 13, 36], radius=2, fill=stone, outline=OUTLINE)
    d.rounded_rectangle([35, 22, 42, 36], radius=2, fill=stone_sh, outline=OUTLINE)
    d.rectangle([5, 33, 13, 39], fill=copper_hi, outline=OUTLINE)
    d.rectangle([35, 33, 43, 39], fill=copper, outline=OUTLINE)

    # Ancient dome head with glowing visor
    d.rounded_rectangle([18, 7, 30, 16], radius=3, fill=copper_hi, outline=OUTLINE)
    d.rectangle([20, 11, 28, 14], fill=hex_rgba("#1D1B2E"), outline=OUTLINE)
    d.rectangle([21, 12, 23, 13], fill=teal_hi)
    d.rectangle([25, 12, 27, 13], fill=teal_hi)

    # Glowing turquoise Wind Seal resonance core in chest
    d.ellipse([19, 19, 29, 29], fill=copper_sh, outline=OUTLINE)
    d.ellipse([21, 21, 27, 27], fill=teal, outline=OUTLINE)
    d.rectangle([23, 22, 25, 24], fill=teal_hi)

    return im.resize((96, 96), Image.Resampling.NEAREST)


def main() -> None:
    _save_guarded(make_raine_portrait(), "assets/sprites/portraits/raine.png")
    _save_guarded(make_hilda_portrait(), "assets/sprites/portraits/hilda.png")
    _save_guarded(make_uncle_ba_portrait(), "assets/sprites/portraits/uncle_ba.png")
    _save_guarded(make_roland_portrait(), "assets/sprites/portraits/roland.png")
    _save_guarded(make_narrator_portrait(), "assets/sprites/portraits/narrator.png")
    _save_guarded(make_boss_windmill_golem(), "assets/sprites/enemies/boss_windmill_golem.png")


if __name__ == "__main__":
    main()
