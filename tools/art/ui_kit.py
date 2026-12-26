#!/usr/bin/env python3
"""Generate ultra-fine 4x-supersampled 128x128 modern prestige JRPG UI 9-patch frames, buttons, and icons.

Design aesthetic: Octopath / Granblue / Celestial Fantasy — sleek translucent midnight-indigo panels,
razor-thin champagne-gold filigree borders, delicate diamond star clasps, silky antique cream parchment,
zero chunky pixel blocks on the 1080x960 HD UI layer.
"""

import math
import pathlib
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
UI_DIR = ROOT / "assets" / "sprites" / "ui"


def _hex(code: str, a: int = 255) -> tuple[int, int, int, int]:
    c = code.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


def _lerp(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
    )


def _draw_filigree_corners(
    d: ImageDraw.ImageDraw,
    S: int,
    gold_hi: tuple[int, int, int, int],
    gold_mid: tuple[int, int, int, int],
    gem: tuple[int, int, int, int],
    gem_hi: tuple[int, int, int, int],
) -> None:
    """Draw delicate celestial diamond filigree ornaments in all 4 corners (inside 28px*4 = 112px margin)."""
    # Relative to top-left corner at 4x scale (512x512 canvas -> 128x128 final)
    def mirror_pts(pts: list[tuple[float, float]]) -> list[list[tuple[float, float]]]:
        return [
            [(x, y) for x, y in pts],
            [(S - 1 - x, y) for x, y in pts],
            [(x, S - 1 - y) for x, y in pts],
            [(S - 1 - x, S - 1 - y) for x, y in pts],
        ]

    # Corner outer L-bracket filigree
    bracket = [(26, 26), (78, 26), (70, 34), (34, 34), (34, 70), (26, 78)]
    for poly in mirror_pts(bracket):
        d.polygon(poly, fill=gold_hi)

    # Inner delicate hair-scroll diamond
    diamond_outer = [(44, 24), (58, 44), (44, 64), (24, 44)]
    diamond_inner = [(44, 32), (52, 44), (44, 56), (32, 44)]
    diamond_gleam = [(42, 36), (47, 42), (42, 47), (37, 42)]
    for poly in mirror_pts(diamond_outer):
        d.polygon(poly, fill=gold_mid, outline=_hex("#121520"))
    for poly in mirror_pts(diamond_inner):
        d.polygon(poly, fill=gem)
    for poly in mirror_pts(diamond_gleam):
        d.polygon(poly, fill=gem_hi)

    # Delicate inner corner accent ticks
    for seg in [((68, 44), (96, 44)), ((44, 68), (44, 96))]:
        (x1, y1), (x2, y2) = seg
        for p1, p2 in [
            ((x1, y1), (x2, y2)),
            ((S - 1 - x1, y1), (S - 1 - x2, y2)),
            ((x1, S - 1 - y1), (x2, S - 1 - y2)),
            ((S - 1 - x1, S - 1 - y1), (S - 1 - x2, S - 1 - y2)),
        ]:
            d.line([p1, p2], fill=gold_mid, width=4)


def _chamfer_poly(x0: int, y0: int, x1: int, y1: int, ch: int) -> list[tuple[int, int]]:
    return [
        (x0 + ch, y0), (x1 - ch, y0),
        (x1, y0 + ch), (x1, y1 - ch),
        (x1 - ch, y1), (x0 + ch, y1),
        (x0, y1 - ch), (x0, y0 + ch),
    ]


def _draw_fine_frame(
    bg_top: str,
    bg_bot: str,
    gold_dark: str,
    gold_mid: str,
    gold_hi: str,
    gem_hex: str,
    gem_hi_hex: str,
    alpha: int = 238,
    ornate: bool = True,
) -> Image.Image:
    S = 512  # 4x supersampling -> 128x128 final
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # Vertical gradient fill inside crisp chamfered antique JRPG octagon (no web rounded pill!)
    grad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gpx = grad.load()
    t_rgb = _hex(bg_top)[:3]
    b_rgb = _hex(bg_bot)[:3]
    for y in range(S):
        u = y / (S - 1)
        r, g, b = _lerp(t_rgb, b_rgb, u)
        if y < 120:
            sheen = (1.0 - y / 120.0) ** 2 * 14
            r, g, b = min(255, int(r + sheen)), min(255, int(g + sheen)), min(255, int(b + sheen * 1.1))
        for x in range(S):
            gpx[x, y] = (r, g, b, alpha)

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(_chamfer_poly(10, 10, S - 11, S - 11, 20), fill=255)
    im.paste(grad, (0, 0), mask)

    d = ImageDraw.Draw(im)
    c_out = _hex("#0B0E17", 255)
    c_gd = _hex(gold_dark, 255)
    c_gm = _hex(gold_mid, 255)
    c_gh = _hex(gold_hi, 255)
    c_inner_line = _hex(gold_mid, 145)

    def draw_poly_outline(poly: list[tuple[int, int]], col, w: int) -> None:
        d.line(poly + [poly[0]], fill=col, width=w, joint="curve")

    draw_poly_outline(_chamfer_poly(8, 8, S - 9, S - 9, 22), c_out, 8)
    draw_poly_outline(_chamfer_poly(14, 14, S - 15, S - 15, 18), c_gd, 8)
    draw_poly_outline(_chamfer_poly(16, 16, S - 17, S - 17, 17), c_gh, 3)
    draw_poly_outline(_chamfer_poly(30, 30, S - 31, S - 31, 10), c_inner_line, 3)

    if ornate:
        _draw_filigree_corners(d, S, c_gh, c_gm, _hex(gem_hex), _hex(gem_hi_hex))
    else:
        for cx, cy in ((32, 32), (S - 33, 32), (32, S - 33), (S - 33, S - 33)):
            d.polygon([(cx, cy - 5), (cx + 5, cy), (cx, cy + 5), (cx - 5, cy)], fill=c_gh)

    return im.resize((128, 128), Image.Resampling.LANCZOS)


def _draw_hud_ribbon_left() -> Image.Image:
    # 4x supersampled (1280x288 -> 320x72) open faded cartographer title ribbon (NO closed right box!)
    W, H = 1280, 288
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    bg_l = _hex("#161A28")[:3]
    bg_r = _hex("#1D2234")[:3]
    for y in range(20, H - 20):
        vy = 1.0 - abs((y - H / 2) / (H / 2 - 18)) ** 4 * 0.25
        for x in range(16, W):
            u = x / (W - 1)
            fade = 1.0 if u < 0.62 else max(0.0, 1.0 - ((u - 0.62) / 0.38) ** 1.4)
            a = int(218 * fade * vy)
            if a > 1:
                r, g, b = _lerp(bg_l, bg_r, u)
                px[x, y] = (r, g, b, a)

    d = ImageDraw.Draw(im)
    # Tapered champagne-gold hairline divider & top/bottom accent lines that fade out cleanly to the right
    for x in range(180, W - 20):
        u = (x - 180) / max(W - 200, 1)
        a_line = int(210 * max(0.0, 1.0 - u ** 1.25))
        if a_line > 2:
            for dy in range(4):
                px[x, 22 + dy] = (232, 206, 132, a_line)
                px[x, H - 26 + dy] = (176, 146, 86, int(a_line * 0.65))
            # Subtle mid divider under title
            for dy in range(3):
                px[x, 168 + dy] = (232, 206, 132, int(a_line * 0.72))

    # Handcrafted antique brass & turquoise Wind-Compass Medallion pin on the left
    cx, cy = 104, H // 2
    d.ellipse([cx - 64, cy - 64, cx + 64, cy + 64], fill=_hex("#111420", 248), outline=_hex("#8F6F36"), width=8)
    d.ellipse([cx - 56, cy - 56, cx + 56, cy + 56], outline=_hex("#F2D88B"), width=3)
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang)
        rl, rr = math.radians(ang - 18), math.radians(ang + 18)
        tip = (cx + math.cos(rad) * 46, cy + math.sin(rad) * 46)
        p1 = (cx + math.cos(rl) * 14, cy + math.sin(rl) * 14)
        p2 = (cx + math.cos(rr) * 14, cy + math.sin(rr) * 14)
        d.polygon([(cx, cy), p1, tip], fill=_hex("#FFF1BA"))
        d.polygon([(cx, cy), tip, p2], fill=_hex("#C99E4E"))
    d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=_hex("#4ECDC4"), outline=_hex("#141824"), width=4)
    d.ellipse([cx - 7, cy - 7, cx + 1, cy + 1], fill=_hex("#D6FFF9"))
    return im.resize((320, 72), Image.Resampling.LANCZOS)


def _draw_hud_ribbon_right() -> Image.Image:
    # 4x supersampled (1040x208 -> 260x52) sleek open right-anchored bookmark strip (NO rounded web box!)
    W, H = 1040, 208
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    bg = _hex("#161A28")[:3]
    for y in range(20, H - 20):
        for x in range(0, W - 20):
            u = x / (W - 20)
            fade = 1.0 if u > 0.25 else max(0.0, (u / 0.25) ** 1.35)
            a = int(208 * fade)
            if a > 1:
                px[x, y] = (bg[0], bg[1], bg[2], a)

    d = ImageDraw.Draw(im)
    for x in range(24, W - 24):
        u = (x - 24) / max(W - 48, 1)
        a_line = int(205 * min(1.0, u / 0.35))
        for dy in range(3):
            px[x, 22 + dy] = (232, 206, 132, a_line)
            px[x, H - 25 + dy] = (176, 146, 86, int(a_line * 0.65))

    # Crisp antique gold right bookmark finial
    rx = W - 24
    d.rectangle([rx - 6, 20, rx, H - 20], fill=_hex("#C9A55C"))
    d.polygon([(rx - 14, H // 2), (rx - 3, H // 2 - 12), (rx + 8, H // 2), (rx - 3, H // 2 + 12)],
              fill=_hex("#F7E3A8"), outline=_hex("#141824"), width=3)
    return im.resize((260, 52), Image.Resampling.LANCZOS)


def _draw_hud_bottom_strip() -> Image.Image:
    W, H = 1024, 160
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    bg = _hex("#121624")[:3]
    for y in range(8, H - 8):
        for x in range(W):
            u = abs((x - W / 2) / (W / 2))
            fade = max(0.0, 1.0 - max(0.0, u - 0.72) / 0.28)
            px[x, y] = (bg[0], bg[1], bg[2], int(196 * fade))
    for x in range(32, W - 32):
        u = abs((x - W / 2) / (W / 2))
        a = int(175 * max(0.0, 1.0 - max(0.0, u - 0.65) / 0.35))
        for dy in range(3):
            px[x, 10 + dy] = (224, 194, 122, a)
    return im.resize((256, 40), Image.Resampling.LANCZOS)


def _draw_fine_parchment() -> Image.Image:
    S = 512
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    c_center = _hex("#FBF6E8")[:3]
    c_edge = _hex("#EBDCB8")[:3]
    for y in range(S):
        for x in range(S):
            dist = min(x, y, S - 1 - x, S - 1 - y)
            edge_t = max(0.0, 1.0 - dist / 85.0) ** 1.6
            r, g, b = _lerp(c_center, c_edge, edge_t * 0.78)
            grain = int(math.sin(x * 0.35 + y * 0.22) * 1.8 + math.cos(y * 0.55) * 1.4)
            px[x, y] = (
                max(0, min(255, r + grain)),
                max(0, min(255, g + grain)),
                max(0, min(255, b + grain)),
                255,
            )

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([6, 6, S - 7, S - 7], radius=16, fill=255)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)

    d = ImageDraw.Draw(out)
    c_rim = _hex("#6E5438", 255)
    c_gold = _hex("#B5935A", 230)
    c_ink = _hex("#9C7D4C", 180)
    d.rounded_rectangle([6, 6, S - 7, S - 7], radius=16, outline=c_rim, width=6)
    d.rounded_rectangle([14, 14, S - 15, S - 15], radius=12, outline=c_gold, width=3)
    d.rounded_rectangle([26, 26, S - 27, S - 27], radius=8, outline=c_ink, width=2)

    # Fine classical book corner flourishes
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        ox = 36 if sx > 0 else S - 37
        oy = 36 if sy > 0 else S - 37
        d.ellipse([ox - 6, oy - 6, ox + 6, oy + 6], fill=c_gold, outline=c_rim, width=2)
        d.line([(ox, oy), (ox + sx * 36, oy)], fill=c_ink, width=3)
        d.line([(ox, oy), (ox, oy + sy * 36)], fill=c_ink, width=3)
        d.ellipse([ox + sx * 36 - 3, oy - 3, ox + sx * 36 + 3, oy + 3], fill=c_gold)
        d.ellipse([ox - 3, oy + sy * 36 - 3, ox + 3, oy + sy * 36 + 3], fill=c_gold)

    return out.resize((128, 128), Image.Resampling.LANCZOS)


def _draw_fine_button(
    top_hex: str,
    bot_hex: str,
    border_dark: str,
    border_hi: str,
    alpha: int = 242,
    glow_gold: bool = False,
) -> Image.Image:
    S = 512
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    grad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gpx = grad.load()
    t_rgb = _hex(top_hex)[:3]
    b_rgb = _hex(bot_hex)[:3]
    for y in range(S):
        u = y / (S - 1)
        r, g, b = _lerp(t_rgb, b_rgb, u)
        if y < 180:
            sheen = (1.0 - y / 180.0) ** 1.8 * 24
            r, g, b = min(255, int(r + sheen)), min(255, int(g + sheen)), min(255, int(b + sheen * 1.1))
        for x in range(S):
            gpx[x, y] = (r, g, b, alpha)

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([12, 12, S - 13, S - 13], radius=24, fill=255)
    im.paste(grad, (0, 0), mask)

    d = ImageDraw.Draw(im)
    d.rounded_rectangle([10, 10, S - 11, S - 11], radius=26, outline=_hex("#0B0E17"), width=6)
    d.rounded_rectangle([15, 15, S - 16, S - 16], radius=22, outline=_hex(border_dark), width=6)
    d.rounded_rectangle([17, 17, S - 18, S - 18], radius=20, outline=_hex(border_hi), width=3)

    if glow_gold:
        # Subtle inner luminous hairline + corner diamond pips
        d.rounded_rectangle([28, 28, S - 29, S - 29], radius=14, outline=_hex(border_hi, 130), width=3)
        for cx, cy in ((32, 32), (S - 33, 32), (32, S - 33), (S - 33, S - 33)):
            d.polygon([(cx, cy - 7), (cx + 7, cy), (cx, cy + 7), (cx - 7, cy)], fill=_hex(border_hi))

    return im.resize((128, 128), Image.Resampling.LANCZOS)


def build_all_ui_assets() -> dict[str, tuple[int, int]]:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    outputs: dict[str, tuple[int, int]] = {}

    specs = {
        "ui_frame_wood.png": _draw_fine_frame(
            "#1B2133", "#111524",
            "#8A6F3A", "#CFAF68", "#F7E3A8",
            "#4ECDC4", "#C2FFF9",
            alpha=240, ornate=True,
        ),
        "ui_frame_subpanel.png": _draw_fine_frame(
            "#181D2E", "#111523",
            "#545F7A", "#8C98B5", "#C7D0E6",
            "#E6C97A", "#FFF4CC",
            alpha=226, ornate=False,
        ),
        "ui_frame_parchment.png": _draw_fine_parchment(),
        "ui_frame_notice.png": _draw_fine_frame(
            "#162733", "#0F1A24",
            "#247878", "#4ECDC4", "#B8FFF8",
            "#F7E3A8", "#FFFFFF",
            alpha=242, ornate=True,
        ),
        "ui_btn_normal.png": _draw_fine_button(
            "#242C44", "#181E30",
            "#545F7A", "#9BA9C9",
            alpha=236, glow_gold=False,
        ),
        "ui_btn_hover.png": _draw_fine_button(
            "#313C5C", "#212942",
            "#9E8040", "#F7E3A8",
            alpha=248, glow_gold=True,
        ),
        "ui_btn_selected.png": _draw_fine_button(
            "#3B4563", "#252D47",
            "#B59042", "#FFF1BA",
            alpha=255, glow_gold=True,
        ),
        "ui_btn_disabled.png": _draw_fine_button(
            "#181C29", "#121520",
            "#363C4D", "#4F576E",
            alpha=185, glow_gold=False,
        ),
        "ui_hud_ribbon_left.png": _draw_hud_ribbon_left(),
        "ui_hud_ribbon_right.png": _draw_hud_ribbon_right(),
        "ui_hud_bottom_strip.png": _draw_hud_bottom_strip(),
    }

    for filename, img in specs.items():
        path = UI_DIR / filename
        img.save(path, format="PNG", optimize=True)
        outputs[f"assets/sprites/ui/{filename}"] = img.size

    return outputs


if __name__ == "__main__":
    built = build_all_ui_assets()
    for p, sz in sorted(built.items()):
        print(f"Generated {p} ({sz[0]}x{sz[1]})")
