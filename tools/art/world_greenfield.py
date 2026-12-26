#!/usr/bin/env python3
"""High-craft Sea-of-Stars-inspired 16-bit pixel art generator for Greenfield World Assets.

Upgrades:
- assets/tilesets/greenfield_tiles.png (128x48, exact 8x3 tile layout preserved)
- assets/sprites/characters/{raine,hilda,uncle_ba,roland}.png (48x96, exact 3x4 16x24 walk frames preserved)
- assets/sprites/props/*.png (all 17 prologue props, exact manifest dimensions preserved)

Respects data/asset_manifest.json protected=true flags.
"""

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
SHD = _hex("#1D1B2E", 105)


def _protected_paths() -> set[str]:
    if not MANIFEST_PATH.exists():
        return set()
    data = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    return {
        str(v.get("path", "")).replace("\\", "/")
        for v in data.get("assets", {}).values()
        if v.get("protected", False)
    }


def _save_guarded(im: Image.Image, rel_path: str) -> None:
    if rel_path in _protected_paths() and (ROOT / rel_path).exists():
        print(f"[Protected] Skipping {rel_path}")
        return
    dst = ROOT / rel_path
    dst.parent.mkdir(parents=True, exist_ok=True)
    im.save(dst, format="PNG", optimize=True)


def _px_blend(im: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if not (0 <= x < im.width and 0 <= y < im.height):
        return
    if c[3] == 255:
        im.putpixel((x, y), c)
    elif c[3] > 0:
        r0, g0, b0, a0 = im.getpixel((x, y))
        a = c[3] / 255.0
        inv = 1.0 - a
        im.putpixel((x, y), (
            int(c[0] * a + r0 * inv),
            int(c[1] * a + g0 * inv),
            int(c[2] * a + b0 * inv),
            min(255, int(c[3] + a0 * inv)),
        ))


def _outline_sprite(im: Image.Image, col: tuple[int, int, int, int] = OUT) -> Image.Image:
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


# ==============================================================================
# 1. GREENFIELD TILESET (128x48 = 8 cols x 3 rows of 16x16)
# ==============================================================================
def build_greenfield_tileset() -> Image.Image:
    im = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
    px = im.load()

    def set_t(tx: int, ty: int, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < 16 and 0 <= y < 16:
            px[tx * 16 + x, ty * 16 + y] = col

    def fill_t(tx: int, ty: int, col: tuple[int, int, int, int]) -> None:
        for y in range(16):
            for x in range(16):
                px[tx * 16 + x, ty * 16 + y] = col

    # (0,0) wood_floor_a, (1,0) wood_floor_b, (5,2) sunlit_wood, (7,0) shadow_floor (soft warm seamless planks)
    def draw_wood(tx: int, ty: int, base_hex: str, mid_hex: str, hi_hex: str, seam_hex: str, top_shadow: bool = False) -> None:
        c0, c1, c2, cs = _hex(base_hex), _hex(mid_hex), _hex(hi_hex), _hex(seam_hex)
        for y in range(16):
            for x in range(16):
                if y in (7, 15):
                    col = cs
                elif y in (0, 8):
                    col = c2
                elif (y < 7 and x == 11) or (y > 7 and x == 3):
                    col = cs
                else:
                    grain = ((x * 3 + y * 7) % 13)
                    col = c1 if grain < 4 else c0
                if top_shadow and y < 5:
                    fade = (5 - y) * 6
                    col = (max(0, col[0] - fade), max(0, col[1] - fade), max(0, col[2] - int(fade * 0.85)), 255)
                set_t(tx, ty, x, y, col)

    draw_wood(0, 0, "#A97B52", "#9E7149", "#B88B61", "#855C3B")
    draw_wood(1, 0, "#A4764E", "#996C45", "#B3855C", "#855C3B")
    draw_wood(5, 2, "#C99F6D", "#BE9462", "#D9B380", "#9E764B")
    draw_wood(7, 0, "#A4764E", "#996C45", "#B3855C", "#855C3B", top_shadow=True)

    # (2,0) grass_a, (3,0) grass_flowers (soft organic Sea-of-Stars sunlit meadow, zero noisy grid dots)
    def draw_grass(tx: int, ty: int, with_flowers: bool = False) -> None:
        g_base = _hex("#62A656")
        g_soft = _hex("#5B9E52")
        g_hi = _hex("#78BD62")
        g_lit = _hex("#98D472")
        g_sh = _hex("#49854B")
        for y in range(16):
            for x in range(16):
                n = (x * 5 + y * 11 + (x ^ y) * 3) % 19
                col = g_soft if n < 6 else (g_hi if n == 7 else g_base)
                set_t(tx, ty, x, y, col)
        for x, y in ((3, 4), (10, 11), (13, 3)):
            set_t(tx, ty, x, y, g_lit)
            set_t(tx, ty, x, y + 1, g_sh)
        if with_flowers:
            flowers = [
                (4, 5, "#FFF7C2", "#E8B74B"),
                (11, 10, "#FAF6EA", "#78BD62"),
                (7, 12, "#F58CA0", "#FFF7C2"),
            ]
            for fx, fy, pet, core in flowers:
                set_t(tx, ty, fx, fy + 1, g_sh)
                set_t(tx, ty, fx - 1, fy, _hex(pet))
                set_t(tx, ty, fx + 1, fy, _hex(pet))
                set_t(tx, ty, fx, fy - 1, _hex(pet))
                set_t(tx, ty, fx, fy, _hex(core))

    draw_grass(2, 0, False)
    draw_grass(3, 0, True)

    # (4,0) dirt_path (warm sunlit ochre village lane)
    d0, d1, d2, dsh = _hex("#D6B585"), _hex("#C9A675"), _hex("#E6CA9C"), _hex("#AD895C")
    for y in range(16):
        for x in range(16):
            h = (x * 7 + y * 13) % 19
            set_t(4, 0, x, y, d1 if h < 5 else (d2 if h == 6 else d0))
    for px0, py0 in ((4, 5), (11, 10)):
        set_t(4, 0, px0, py0, d2)
        set_t(4, 0, px0 + 1, py0, dsh)

    # (5,0) cobble (warm cream-limestone Mediterranean plaza pavers — cohesive & welcoming!)
    fill_t(5, 0, _hex("#9C9486"))
    stones = [(0, 0, 8, 7), (9, 0, 7, 7), (0, 8, 5, 7), (6, 8, 10, 7)]
    for sx, sy, sw, sh in stones:
        for y in range(sy, sy + sh):
            for x in range(sx, sx + sw):
                if y == sy or x == sx:
                    col = _hex("#E8E1D1")
                elif y == sy + sh - 1 or x == sx + sw - 1:
                    col = _hex("#BDB4A2")
                else:
                    col = _hex("#D9D1BF") if (sx + sy) % 2 == 0 else _hex("#D1C8B4")
                set_t(5, 0, x, y, col)

    # (6,0) carpet_tile (seamless emerald tapestry field, no awkward inner box border!)
    for y in range(16):
        for x in range(16):
            if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                set_t(6, 0, x, y, _hex("#3B7866"))
            elif (x % 8 == 4) and (y % 8 == 4):
                set_t(6, 0, x, y, _hex("#C99E4E"))
            else:
                set_t(6, 0, x, y, _hex("#2D6153"))

    # Row 1 Walls: (0,1) attic_wall_top, (1,1) attic_wall_base, (2,1) wood_border
    for y in range(16):
        for x in range(16):
            if y < 3:
                set_t(0, 1, x, y, _hex("#4A3124") if y < 2 else _hex("#2E1D17"))
            else:
                col = _hex("#EDE2C8") if (x % 8 != 0) else _hex("#D9CBA9")
                if y == 3:
                    col = _hex("#C9B896")
                set_t(0, 1, x, y, col)
            if y < 10:
                col = _hex("#E8DCC0") if (x % 8 != 0) else _hex("#D4C5A3")
                set_t(1, 1, x, y, col)
            elif y == 10:
                set_t(1, 1, x, y, _hex("#8F6543"))
            elif y < 15:
                set_t(1, 1, x, y, _hex("#694630") if x % 4 != 0 else _hex("#573826"))
            else:
                set_t(1, 1, x, y, _hex("#38231B"))
            # (2,1) dark timber border
            bcol = _hex("#33221C") if (1 <= x <= 14 and 1 <= y <= 14) else _hex("#1D161A")
            if x == 2 or y == 2:
                bcol = _hex("#4A332A")
            set_t(2, 1, x, y, bcol)

    # (3,1) stone_wall
    fill_t(3, 1, _hex("#404859"))
    for sx, sy, sw, sh in ((1, 1, 7, 6), (9, 1, 6, 6), (1, 8, 5, 7), (7, 8, 8, 7)):
        for y in range(sy, sy + sh):
            for x in range(sx, sx + sw):
                col = _hex("#9EA9BA") if (y == sy or x == sx) else (_hex("#646F82") if y == sy + sh - 1 else _hex("#808C9E"))
                set_t(3, 1, x, y, col)

    # (4,1) plaster_wall (cozy half-timbered RPG cottage wall)
    for y in range(16):
        for x in range(16):
            if x < 2 or x > 13:
                col = _hex("#6E482E") if x in (1, 14) else _hex("#4D301F")
            elif y > 12:
                col = _hex("#788394") if y == 13 else _hex("#5D6778")
            elif y == 0:
                col = _hex("#C9BC9F")
            else:
                col = _hex("#F5ECD6") if (x + y) % 5 != 0 else _hex("#EAE0C5")
            set_t(4, 1, x, y, col)

    # (5,1) wood_fence (over lush grass)
    draw_grass(5, 1, False)
    for y in range(16):
        for x in range(16):
            if x in (2, 3, 4, 11, 12, 13) and 2 <= y <= 14:
                col = _hex("#C98E59") if x in (2, 11) else (_hex("#784A29") if x in (4, 13) else _hex("#A66F41"))
                if y == 2:
                    col = _hex("#E6B37C")
                set_t(5, 1, x, y, col)
            elif y in (5, 6, 10, 11):
                col = _hex("#D69E68") if y in (5, 10) else _hex("#8A5833")
                set_t(5, 1, x, y, col)

    # (6,1) hedge_bush (SEAMLESS continuous lush woodland foliage border — no repeated isolated balls!)
    for y in range(16):
        for x in range(16):
            wave = ((x * 5 + y * 9) % 16)
            if y < 3:
                col = _hex("#63AD5E") if wave < 7 else _hex("#498C52")
            elif y > 12:
                col = _hex("#203F38") if wave < 9 else _hex("#2A5244")
            else:
                col = _hex("#3C7850") if wave < 6 else (_hex("#2D5E47") if wave < 12 else _hex("#59A35B"))
            set_t(6, 1, x, y, col)
    # Organic leaf clusters spanning tile edges seamlessly
    for cx, cy in ((3, 4), (11, 6), (7, 11), (14, 2)):
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            set_t(6, 1, (cx + dx) % 16, (cy + dy) % 16, _hex("#82C96B"))
        set_t(6, 1, cx, (cy + 2) % 16, _hex("#23473E"))

    # (6,2) tree_canopy (transparent-edge leafy canopy tile)
    fill_t(6, 2, (0, 0, 0, 0))
    d_can = ImageDraw.Draw(im)
    ox, oy = 6 * 16, 2 * 16
    d_can.ellipse([ox + 1, oy + 1, ox + 14, oy + 14], fill=_hex("#254A3E"), outline=OUT)
    d_can.ellipse([ox + 2, oy + 2, ox + 13, oy + 12], fill=_hex("#3C7850"))
    d_can.ellipse([ox + 3, oy + 2, ox + 10, oy + 8], fill=_hex("#63AD5E"))
    d_can.ellipse([ox + 4, oy + 3, ox + 8, oy + 6], fill=_hex("#99D472"))

    # (7,1) water_pond (sparkling turquoise-azure water)
    fill_t(7, 1, _hex("#348BB0"))
    for y in range(16):
        for x in range(16):
            if (x + y * 2) % 9 == 0:
                set_t(7, 1, x, y, _hex("#4ECDC4"))
    for rx, ry in ((3, 4), (4, 4), (5, 4), (9, 10), (10, 10), (11, 10), (2, 12)):
        set_t(7, 1, rx, ry, _hex("#B5F5F0"))

    # Row 2: (0,2) red_roof_a, (1,2) red_roof_b, (2,2) roof_edge
    def draw_roof(tx: int, ty: int, shift: int) -> None:
        for y in range(16):
            row_idx = y // 4
            for x in range(16):
                local_y = y % 4
                sx = (x + row_idx * 2 + shift) % 4
                if local_y == 3:
                    col = _hex("#782C26")
                elif sx == 0:
                    col = _hex("#94382F")
                elif local_y == 0:
                    col = _hex("#E67553")
                else:
                    col = _hex("#C9513B")
                set_t(tx, ty, x, y, col)

    draw_roof(0, 2, 0)
    draw_roof(1, 2, 2)
    for y in range(16):
        for x in range(16):
            if y < 10:
                col = _hex("#B54534") if y < 8 else _hex("#7D2E27")
            elif y < 13:
                col = _hex("#593725")
            else:
                col = _hex("#3B241C")
            set_t(2, 2, x, y, col)

    # (3,2) wheat_crop (dense seamless waving golden wheatfield!)
    fill_t(3, 2, _hex("#8C6C2F"))
    for y in range(16):
        for x in range(16):
            wave = (x + (y // 3)) % 4
            if wave == 0:
                col = _hex("#FCE390")
            elif wave == 1:
                col = _hex("#E8B951")
            elif wave == 2:
                col = _hex("#CFA03E")
            else:
                col = _hex("#94702C")
            if y % 5 == 0 and wave in (0, 1):
                col = _hex("#FFF2B8")
            set_t(3, 2, x, y, col)

    # (4,2) door_mat
    draw_wood(4, 2, "#9E6E47", "#8F603D", "#B8865A", "#5C3A26")
    for y in range(4, 13):
        for x in range(2, 14):
            if y in (4, 12) or x in (2, 13):
                col = _hex("#5C3A26")
            elif y in (5, 11) or x in (3, 12):
                col = _hex("#E5B756")
            else:
                col = _hex("#C9965E") if (x + y) % 2 == 0 else _hex("#B5804C")
            set_t(4, 2, x, y, col)

    # (7,2) blank_dark
    fill_t(7, 2, _hex("#161A26"))
    return im


# ==============================================================================
# 2. CHARACTER 16x24 WALK SHEETS (48x96 = 3 cols x 4 rows: down, up, left, right)
# ==============================================================================
def build_character_walk_sheet(spec: dict) -> Image.Image:
    sheet = Image.new("RGBA", (48, 96), (0, 0, 0, 0))
    skin = _hex(spec["skin"])
    skin_sh = _hex(spec["skin_sh"])
    hair = _hex(spec["hair"])
    hair_hi = _hex(spec["hair_hi"])
    hair_sh = _hex(spec["hair_sh"])
    cloak = _hex(spec["cloak"])
    cloak_hi = _hex(spec["cloak_hi"])
    cloak_sh = _hex(spec["cloak_sh"])
    shirt = _hex(spec["shirt"])
    pants = _hex(spec["pants"])
    boots = _hex(spec["boots"])
    acc = _hex(spec["accent"])
    acc2 = _hex(spec.get("accent2", spec["accent"]))
    eye = _hex(spec.get("eye", "#2A1F2D"))
    kind = spec["kind"]

    for row, direction in enumerate(("down", "up", "left", "right")):
        for col, step in enumerate((0, -1, 1)):
            fr = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
            d = ImageDraw.Draw(fr)
            bob = -1 if step != 0 else 0

            # Soft elliptical shadow under feet
            d.ellipse([4, 20, 11, 22], fill=SHD)

            # Legs & boots (natural alternating stride)
            if direction in ("down", "up"):
                ly = 18 + (1 if step == -1 else 0)
                ry = 18 + (1 if step == 1 else 0)
                d.rectangle([5, 16 + bob, 7, ly], fill=pants)
                d.rectangle([8, 16 + bob, 10, ry], fill=pants)
                d.rectangle([5, ly, 7, ly + 2], fill=boots)
                d.rectangle([8, ry, 10, ry + 2], fill=boots)
            else:
                fx = 6 + step * 2
                bx = 8 - step * 2
                d.rectangle([bx, 16 + bob, bx + 2, 19], fill=pants)
                d.rectangle([bx, 19, bx + 2, 21], fill=boots)
                d.rectangle([fx, 16 + bob, fx + 2, 19], fill=pants)
                d.rectangle([fx, 19, fx + 2, 21], fill=boots)

            # Torso / Cloak / Armor
            d.rounded_rectangle([4, 11 + bob, 11, 17 + bob], radius=2, fill=cloak)
            d.rectangle([4, 11 + bob, 6, 15 + bob], fill=cloak_hi)
            d.rectangle([10, 13 + bob, 11, 17 + bob], fill=cloak_sh)

            # Front shirt / apron / armor trim
            if direction == "down":
                d.rectangle([6, 12 + bob, 9, 16 + bob], fill=shirt)
                d.rectangle([6, 11 + bob, 9, 12 + bob], fill=acc)
                if kind == "hilda":
                    d.point((7, 14 + bob), fill=_hex("#D9382E"))
                    d.point((8, 14 + bob), fill=_hex("#D9382E"))
                elif kind == "raine":
                    d.point((8, 13 + bob), fill=_hex("#4ECDC4"))
                elif kind == "roland":
                    d.line([(6, 13 + bob), (9, 13 + bob)], fill=acc)
            elif direction == "up":
                if kind == "hilda":
                    # Iconic silver griddle shield on back!
                    d.ellipse([4, 11 + bob, 11, 17 + bob], fill=_hex("#CBD6E6"), outline=_hex("#6D7A8F"))
                    d.ellipse([5, 12 + bob, 9, 15 + bob], fill=_hex("#EDF2FA"))
                elif kind == "roland":
                    d.rectangle([4, 11 + bob, 11, 18 + bob], fill=_hex("#EDF2FA"))
                    d.rectangle([9, 12 + bob, 11, 18 + bob], fill=_hex("#BDC8DB"))
                elif kind == "raine":
                    d.line([(5, 12 + bob), (10, 16 + bob)], fill=acc)

            # Arms
            if direction in ("down", "up"):
                la = 12 + bob + (1 if step == 1 else 0)
                ra = 12 + bob + (1 if step == -1 else 0)
                d.rectangle([3, la, 4, la + 3], fill=cloak_hi)
                d.point((3, la + 3), fill=skin)
                d.rectangle([11, ra, 12, ra + 3], fill=cloak_sh)
                d.point((12, ra + 3), fill=skin_sh)
            else:
                ax = 7 + (-step if direction == "left" else step)
                d.rectangle([ax, 12 + bob, ax + 1, 15 + bob], fill=cloak_hi)
                d.point((ax, 16 + bob), fill=skin)

            # Head & Hair (chibi 16-bit proportion)
            d.rounded_rectangle([4, 4 + bob, 11, 11 + bob], radius=3, fill=skin)
            d.line([(5, 11 + bob), (10, 11 + bob)], fill=skin_sh)

            # Hair cap & bangs
            d.rounded_rectangle([3, 2 + bob, 12, 8 + bob], radius=3, fill=hair)
            d.rectangle([5, 3 + bob, 9, 4 + bob], fill=hair_hi)
            d.rectangle([10, 5 + bob, 12, 8 + bob], fill=hair_sh)

            if direction == "down":
                d.rectangle([5, 6 + bob, 10, 10 + bob], fill=skin)
                d.rectangle([5, 6 + bob, 7, 7 + bob], fill=hair)
                d.point((6, 8 + bob), fill=eye)
                d.point((9, 8 + bob), fill=eye)
                if kind == "uncle_ba":
                    d.rectangle([5, 9 + bob, 10, 11 + bob], fill=_hex("#C8CCD4"))
            elif direction == "up":
                d.rectangle([4, 5 + bob, 11, 10 + bob], fill=hair)
                d.rectangle([5, 4 + bob, 9, 6 + bob], fill=hair_hi)
                if kind == "hilda":
                    d.rectangle([6, 6 + bob, 9, 10 + bob], fill=hair_hi)
            elif direction == "left":
                d.rectangle([4, 6 + bob, 7, 10 + bob], fill=skin)
                d.point((5, 8 + bob), fill=eye)
                if kind == "hilda":
                    d.rectangle([11, 4 + bob, 13, 8 + bob], fill=hair)
                if kind == "uncle_ba":
                    d.rectangle([4, 9 + bob, 6, 10 + bob], fill=_hex("#C8CCD4"))
            else:
                d.rectangle([8, 6 + bob, 11, 10 + bob], fill=skin)
                d.point((10, 8 + bob), fill=eye)
                if kind == "hilda":
                    d.rectangle([2, 4 + bob, 4, 8 + bob], fill=hair)
                if kind == "uncle_ba":
                    d.rectangle([9, 9 + bob, 11, 10 + bob], fill=_hex("#C8CCD4"))

            # Signature headgear / silhouette details!
            if kind == "raine":
                # Cyan-lensed brass goggles on forehead
                if direction != "up":
                    d.rectangle([4, 4 + bob, 11, 5 + bob], fill=acc)
                    d.point((5, 4 + bob), fill=acc2)
                    d.point((9, 4 + bob), fill=acc2)
            elif kind == "hilda":
                # Golden ponytail band
                d.line([(6, 2 + bob), (9, 2 + bob)], fill=acc)
            elif kind == "uncle_ba":
                # Forest-green farmer cap with red band
                d.rounded_rectangle([3, 2 + bob, 12, 5 + bob], radius=2, fill=_hex("#4A7D56"))
                d.line([(4, 5 + bob), (11, 5 + bob)], fill=_hex("#C9473B"))
            elif kind == "roland":
                # Tiny comical golden wheat stalk on head!
                d.point((10, 1 + bob), fill=_hex("#FCE08B"))
                d.point((11, 0 + bob), fill=_hex("#E5B756"))

            # Outline only opaque body pixels (preserve soft shadow alpha)
            body_only = fr.copy()
            bpx = body_only.load()
            for y in range(24):
                for x in range(16):
                    if bpx[x, y][3] < 200:
                        bpx[x, y] = (0, 0, 0, 0)
            outlined = _outline_sprite(body_only, OUT)
            # Re-paste ground shadow underneath
            final_fr = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
            ImageDraw.Draw(final_fr).ellipse([4, 20, 11, 22], fill=SHD)
            final_fr.paste(outlined, (0, 0), outlined)
            sheet.paste(final_fr, (col * 16, row * 24), final_fr)

    return sheet


# ==============================================================================
# 3. ALL 17 PROLOGUE PROPS (EXACT MANIFEST SIZES PRESERVED)
# ==============================================================================
def build_all_props() -> dict[str, Image.Image]:
    props: dict[str, Image.Image] = {}

    # pickle_jar.png (20x22) — rounded terracotta jar + red paper + glowing turquoise Wind Seal on top!
    im = Image.new("RGBA", (20, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 17, 17, 21], fill=SHD)
    d.rounded_rectangle([3, 7, 16, 19], radius=4, fill=_hex("#9C5835"))
    d.rectangle([5, 8, 8, 17], fill=_hex("#C4794B"))
    d.rectangle([13, 9, 15, 18], fill=_hex("#6E3A23"))
    d.rectangle([4, 6, 15, 8], fill=_hex("#7A4026"))
    # Red paper seal label
    d.rectangle([7, 10, 12, 16], fill=_hex("#D94738"))
    d.line([(9, 11), (9, 15)], fill=_hex("#2A1F2D"))
    # Glowing Wind Seal disc on lid
    d.ellipse([4, 0, 15, 7], fill=_hex("#4ECDC4", 110))
    d.ellipse([5, 1, 14, 6], fill=_hex("#299C98"))
    d.ellipse([6, 2, 13, 5], fill=_hex("#6FF2E8"))
    d.rectangle([8, 3, 11, 4], fill=_hex("#FFFFFF"))
    props["assets/sprites/props/pickle_jar.png"] = _outline_sprite(im)

    # cat_dough.png (20x16) — chubby sunlit orange tabby cat loafing with stripes & curled tail!
    im = Image.new("RGBA", (20, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 11, 17, 15], fill=SHD)
    d.ellipse([3, 5, 16, 13], fill=_hex("#E69245"))
    d.ellipse([4, 5, 12, 10], fill=_hex("#F7B868"))
    d.polygon([(4, 6), (5, 2), (7, 5)], fill=_hex("#E69245"))
    d.polygon([(9, 5), (10, 2), (11, 6)], fill=_hex("#E69245"))
    d.point((5, 4), fill=_hex("#F7C6B5"))
    d.point((10, 4), fill=_hex("#F7C6B5"))
    # Cozy closed happy eyes & stripes
    d.line([(5, 8), (6, 8)], fill=OUT)
    d.line([(9, 8), (10, 8)], fill=OUT)
    d.point((7, 9), fill=_hex("#D96B59"))
    for sx in (11, 13):
        d.line([(sx, 6), (sx, 9)], fill=_hex("#B56028"))
    # Curled tail
    d.arc([13, 6, 18, 12], start=270, end=120, fill=_hex("#C97432"), width=2)
    props["assets/sprites/props/cat_dough.png"] = _outline_sprite(im)

    # windmill.png (40x48) — tapered stone tower, terracotta dome roof, angled lattice canvas sails!
    im = Image.new("RGBA", (40, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([7, 42, 32, 47], fill=SHD)
    # Tapered stone tower
    d.polygon([(11, 44), (14, 18), (25, 18), (28, 44)], fill=_hex("#E8DFC8"))
    d.polygon([(12, 44), (15, 18), (19, 18), (18, 44)], fill=_hex("#FAF4E3"))
    d.polygon([(23, 18), (25, 18), (28, 44), (24, 44)], fill=_hex("#B5AB96"))
    # Stone base & wooden arched door
    d.rectangle([11, 41, 28, 44], fill=_hex("#7A8494"))
    d.rounded_rectangle([17, 35, 22, 44], radius=2, fill=_hex("#6E4429"))
    d.point((21, 40), fill=_hex("#E5B756"))
    # Conical red tile roof
    d.polygon([(11, 19), (19, 8), (28, 19)], fill=_hex("#C9513B"))
    d.polygon([(12, 19), (19, 9), (20, 19)], fill=_hex("#E67553"))
    # Dynamic X-angled wooden windmill sails with cream canvas
    sail_arms = [
        [(19, 18), (4, 4), (9, 2), (21, 16)],
        [(20, 18), (35, 4), (30, 2), (18, 16)],
        [(19, 19), (4, 33), (9, 35), (21, 21)],
        [(20, 19), (35, 33), (30, 35), (18, 21)],
    ]
    for poly in sail_arms:
        d.polygon(poly, fill=_hex("#F7EED4"), outline=_hex("#784E2D"))
    d.line([(5, 4), (34, 33)], fill=_hex("#8F5D36"), width=2)
    d.line([(34, 4), (5, 33)], fill=_hex("#8F5D36"), width=2)
    d.ellipse([16, 15, 23, 22], fill=_hex("#A66F41"), outline=OUT)
    d.ellipse([18, 17, 21, 20], fill=_hex("#E5B756"))
    props["assets/sprites/props/windmill.png"] = _outline_sprite(im)

    # bed.png (24x32) — cozy wooden frame, fluffy pillow, emerald-and-cream patched quilt
    im = Image.new("RGBA", (24, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([2, 2, 21, 29], radius=2, fill=_hex("#7D4E30"))
    d.rectangle([4, 3, 19, 7], fill=_hex("#A66E46"))
    d.rounded_rectangle([5, 7, 18, 13], radius=2, fill=_hex("#FAF6EA"))
    d.rectangle([6, 12, 17, 13], fill=_hex("#D8D0BE"))
    d.rectangle([4, 13, 19, 26], fill=_hex("#3E7A5D"))
    d.rectangle([4, 13, 19, 16], fill=_hex("#5EA37A"))
    d.rectangle([4, 24, 19, 26], fill=_hex("#295443"))
    d.line([(4, 17), (19, 17)], fill=_hex("#E5B756"))
    props["assets/sprites/props/bed.png"] = _outline_sprite(im)

    # bookshelf.png (28x28) — warm pine shelf packed with colorful book spines
    im = Image.new("RGBA", (28, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 25, 25], fill=_hex("#8A5836"))
    d.rectangle([3, 3, 24, 5], fill=_hex("#B57C4F"))
    book_cols = ["#C9473B", "#3B7CA6", "#4F8F5B", "#D9A443", "#7D5499", "#C46E41"]
    for shelf_y in (6, 13, 20):
        d.rectangle([4, shelf_y, 23, shelf_y + 4], fill=_hex("#3B241B"))
        bx = 4
        for i in range(6):
            bc = _hex(book_cols[(i + shelf_y) % len(book_cols)])
            bh = 4 if i % 2 == 0 else 3
            d.rectangle([bx, shelf_y + (4 - bh), bx + 2, shelf_y + 4], fill=bc)
            bx += 3
        d.rectangle([3, shelf_y + 5, 24, shelf_y + 5], fill=_hex("#A66E46"))
    props["assets/sprites/props/bookshelf.png"] = _outline_sprite(im)

    # compass_table.png (16x16) — side table with glowing antique star-compass
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([2, 4, 13, 13], radius=2, fill=_hex("#8A5836"))
    d.rectangle([3, 4, 12, 9], fill=_hex("#B57C4F"))
    d.ellipse([4, 3, 11, 10], fill=_hex("#E5B756"))
    d.ellipse([5, 4, 10, 9], fill=_hex("#23324A"))
    d.ellipse([6, 5, 9, 8], fill=_hex("#4ECDC4"))
    d.point((7, 6), fill=_hex("#FFFFFF"))
    props["assets/sprites/props/compass_table.png"] = _outline_sprite(im)

    # drafting_desk.png (32x20) — cartographer's desk with parchment map, inkpot & skewers!
    im = Image.new("RGBA", (32, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 3, 29, 16], fill=_hex("#8A5836"))
    d.rectangle([3, 3, 28, 11], fill=_hex("#B57C4F"))
    d.rectangle([4, 14, 6, 18], fill=_hex("#5C3A26"))
    d.rectangle([25, 14, 27, 18], fill=_hex("#5C3A26"))
    # Unrolled map parchment
    d.rectangle([6, 4, 21, 10], fill=_hex("#F7EED4"))
    d.line([(8, 6), (13, 8), (18, 5)], fill=_hex("#4A7D56"))
    d.point((14, 7), fill=_hex("#D94738"))
    # Ink vial + quill + roast skewer plate
    d.rectangle([23, 5, 25, 8], fill=_hex("#2D4263"))
    d.point((24, 4), fill=_hex("#FAF6EA"))
    d.ellipse([24, 8, 28, 11], fill=_hex("#E6D8BE"))
    d.point((26, 9), fill=_hex("#C9513B"))
    props["assets/sprites/props/drafting_desk.png"] = _outline_sprite(im)

    # notice_board.png (28x24) — timber roofed notice board covered in colorful notes
    im = Image.new("RGBA", (28, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([5, 16, 7, 22], fill=_hex("#6E4429"))
    d.rectangle([20, 16, 22, 22], fill=_hex("#6E4429"))
    d.rectangle([3, 4, 24, 17], fill=_hex("#7A4D2F"))
    d.rectangle([4, 5, 23, 16], fill=_hex("#B58454"))
    d.polygon([(1, 5), (4, 1), (23, 1), (26, 5)], fill=_hex("#C9513B"))
    # Pinned papers
    for px0, py0, pc in ((5, 6, "#FAF4E3"), (11, 7, "#FCE8B2"), (17, 6, "#E6F2F8"), (8, 11, "#FAF4E3"), (16, 11, "#F7D9D2")):
        d.rectangle([px0, py0, px0 + 4, py0 + 4], fill=_hex(pc))
        d.point((px0 + 2, py0), fill=_hex("#D94738"))
    props["assets/sprites/props/notice_board.png"] = _outline_sprite(im)

    # haystack.png (24x18) — fluffy sunlit golden haystack with Roland's dent & white kerchief glint!
    im = Image.new("RGBA", (24, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 12, 21, 16], fill=SHD)
    d.ellipse([2, 4, 21, 15], fill=_hex("#CFA03E"))
    d.ellipse([4, 3, 18, 12], fill=_hex("#EDBE52"))
    d.ellipse([6, 4, 14, 9], fill=_hex("#FCE08B"))
    # Comical knight dent + peeking white silk kerchief
    d.ellipse([9, 7, 15, 11], fill=_hex("#9E7429"))
    d.rectangle([13, 8, 15, 10], fill=_hex("#FAF6EA"))
    props["assets/sprites/props/haystack.png"] = _outline_sprite(im)

    # well.png (24x24) — cobblestone town well with shimmering water & wooden canopy
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([3, 18, 20, 22], fill=SHD)
    d.rectangle([5, 6, 6, 15], fill=_hex("#7A4D2F"))
    d.rectangle([17, 6, 18, 15], fill=_hex("#7A4D2F"))
    d.polygon([(2, 7), (11, 1), (21, 7)], fill=_hex("#C9513B"))
    d.polygon([(4, 7), (11, 2), (12, 7)], fill=_hex("#E67553"))
    d.rounded_rectangle([4, 12, 19, 21], radius=3, fill=_hex("#8C97A8"))
    d.ellipse([5, 11, 18, 15], fill=_hex("#C8D0DA"))
    d.ellipse([7, 12, 16, 14], fill=_hex("#4ECDC4"))
    props["assets/sprites/props/well.png"] = _outline_sprite(im)

    # mailbox.png (14x20) — Postman Joe's iconic cobalt-blue mailbox with red flag
    im = Image.new("RGBA", (14, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([6, 11, 7, 18], fill=_hex("#6E4429"))
    d.rounded_rectangle([3, 3, 10, 12], radius=3, fill=_hex("#346B9C"))
    d.rectangle([4, 4, 7, 10], fill=_hex("#5493C9"))
    d.rectangle([4, 6, 9, 7], fill=_hex("#E5B756"))
    d.rectangle([10, 4, 12, 7], fill=_hex("#E04B3E"))
    props["assets/sprites/props/mailbox.png"] = _outline_sprite(im)

    # wardrobe.png (24x30)
    im = Image.new("RGBA", (24, 30), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([3, 2, 20, 27], radius=2, fill=_hex("#7D4E30"))
    d.rectangle([4, 3, 19, 6], fill=_hex("#A66E46"))
    d.rectangle([5, 7, 11, 25], fill=_hex("#94603C"))
    d.rectangle([12, 7, 18, 25], fill=_hex("#855434"))
    d.line([(11, 7), (11, 25)], fill=_hex("#4A2D1D"))
    d.point((10, 16), fill=_hex("#E5B756"))
    d.point((13, 16), fill=_hex("#E5B756"))
    props["assets/sprites/props/wardrobe.png"] = _outline_sprite(im)

    # window_attic.png (32x24) — sunlit cottage window looking out onto sky & meadow
    im = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 29, 21], fill=_hex("#7A4D2F"))
    d.rectangle([4, 4, 27, 18], fill=_hex("#6BB8E6"))
    d.rectangle([4, 13, 27, 18], fill=_hex("#7CC265"))
    d.ellipse([8, 6, 13, 9], fill=_hex("#FFF9E6"))
    d.line([(15, 4), (15, 18)], fill=_hex("#7A4D2F"), width=2)
    d.line([(4, 11), (27, 11)], fill=_hex("#7A4D2F"), width=2)
    d.rectangle([1, 19, 30, 22], fill=_hex("#A66E46"))
    props["assets/sprites/props/window_attic.png"] = _outline_sprite(im)

    # map_poster.png (20x18) — pinned parchment map of Caelring ring continent
    im = Image.new("RGBA", (20, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 17, 15], fill=_hex("#F2E5C4"))
    d.ellipse([5, 4, 14, 13], outline=_hex("#5B8F55"), width=2)
    d.ellipse([8, 7, 11, 10], fill=_hex("#4ECDC4"))
    d.point((9, 8), fill=_hex("#D94738"))
    for px0, py0 in ((3, 3), (16, 3), (3, 14), (16, 14)):
        d.point((px0, py0), fill=_hex("#C9473B"))
    props["assets/sprites/props/map_poster.png"] = _outline_sprite(im)

    # door_house.png (20x22)
    im = Image.new("RGBA", (20, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([3, 2, 16, 20], radius=3, fill=_hex("#6E4429"))
    d.rounded_rectangle([5, 4, 14, 19], radius=2, fill=_hex("#94603C"))
    d.line([(9, 4), (9, 19)], fill=_hex("#6E4429"))
    d.ellipse([12, 11, 14, 13], fill=_hex("#E5B756"))
    props["assets/sprites/props/door_house.png"] = _outline_sprite(im)

    # stairs_down.png (24x16)
    im = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 2, 21, 13], fill=_hex("#3B241B"))
    for step_i in range(4):
        sy = 3 + step_i * 2
        c = _hex("#C9965E") if step_i == 0 else (_hex("#A67546") if step_i == 1 else (_hex("#7D5432") if step_i == 2 else _hex("#573822")))
        d.rectangle([4, sy, 19, sy + 1], fill=c)
    props["assets/sprites/props/stairs_down.png"] = _outline_sprite(im)

    # indicator_new.png & indicator_done.png (12x10)
    for fname, bg, mark in (
        ("assets/sprites/props/indicator_new.png", "#FCE08B", "#2A1F2D"),
        ("assets/sprites/props/indicator_done.png", "#4ECDC4", "#FAF6EA"),
    ):
        im = Image.new("RGBA", (12, 10), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([1, 0, 10, 7], radius=2, fill=_hex(bg), outline=OUT)
        d.polygon([(4, 7), (7, 7), (5, 9)], fill=_hex(bg), outline=OUT)
        if "new" in fname:
            d.rectangle([5, 2, 6, 4], fill=_hex(mark))
            d.point((5, 6), fill=_hex(mark))
            d.point((6, 6), fill=_hex(mark))
        else:
            d.line([(3, 4), (5, 6), (8, 2)], fill=_hex(mark), width=1)
        props[fname] = im

    return props


def main() -> None:
    _save_guarded(build_greenfield_tileset(), "assets/tilesets/greenfield_tiles.png")

    chars = {
        "assets/sprites/characters/raine.png": {
            "kind": "raine",
            "skin": "#F7D3B5", "skin_sh": "#D69E7E",
            "hair": "#7D4E32", "hair_hi": "#B37A4D", "hair_sh": "#523120",
            "cloak": "#2E7358", "cloak_hi": "#48A37C", "cloak_sh": "#1D4A3D",
            "shirt": "#F4EBD0", "pants": "#344259", "boots": "#5C3A26",
            "accent": "#E5B756", "accent2": "#4ECDC4",
        },
        "assets/sprites/characters/hilda.png": {
            "kind": "hilda",
            "skin": "#F7D3B5", "skin_sh": "#D69E7E",
            "hair": "#A63E2C", "hair_hi": "#DB6848", "hair_sh": "#6E241C",
            "cloak": "#BD6533", "cloak_hi": "#E69155", "cloak_sh": "#7D3C20",
            "shirt": "#FAF4E6", "pants": "#4A3A35", "boots": "#523225",
            "accent": "#E5B756",
        },
        "assets/sprites/characters/uncle_ba.png": {
            "kind": "uncle_ba",
            "skin": "#EBC09C", "skin_sh": "#C4916E",
            "hair": "#9498A3", "hair_hi": "#C8CCD4", "hair_sh": "#5E626E",
            "cloak": "#7D593C", "cloak_hi": "#A67B56", "cloak_sh": "#523725",
            "shirt": "#EDE2C8", "pants": "#4F463D", "boots": "#4A3224",
            "accent": "#C99A52",
        },
        "assets/sprites/characters/roland.png": {
            "kind": "roland",
            "skin": "#F7D9BE", "skin_sh": "#D6A384",
            "hair": "#E6B84C", "hair_hi": "#FFF0A6", "hair_sh": "#AD8028",
            "cloak": "#C9D4E6", "cloak_hi": "#F5F8FC", "cloak_sh": "#7D8DA8",
            "shirt": "#355DA6", "pants": "#304469", "boots": "#7D8DA8",
            "accent": "#E5B756",
        },
    }
    for rel, spec in chars.items():
        _save_guarded(build_character_walk_sheet(spec), rel)

    for rel, im in build_all_props().items():
        _save_guarded(im, rel)

    print("Upgraded Greenfield tileset, 4 character walk sheets, and 17 prologue props!")


if __name__ == "__main__":
    main()
