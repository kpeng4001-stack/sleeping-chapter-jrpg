"""Generate rich 32x32 traditional pixel 2.5D tileset, multi-tile buildings, trees, and props for Greenfield."""

from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TILE_DIR = ROOT / "assets" / "tilesets"
W25_DIR = ROOT / "assets" / "sprites" / "world25d"

OUTLINE = (42, 31, 45, 255)
SHADOW = (29, 27, 46, 88)
SHADOW_SOFT = (29, 27, 46, 56)


def rgba(rgb: tuple[int, int, int], a: int = 255) -> tuple[int, int, int, int]:
    return (rgb[0], rgb[1], rgb[2], a)


def shade(rgb: tuple[int, int, int], f: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(rgb[0] * f))),
        max(0, min(255, int(rgb[1] * f))),
        max(0, min(255, int(rgb[2] * f))),
        255,
    )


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


def make_tileset() -> None:
    TILE_DIR.mkdir(parents=True, exist_ok=True)
    T = 32
    sheet = Image.new("RGBA", (T * 8, T * 4), (0, 0, 0, 0))
    rng = random.Random(77)

    def tile_at(cx: int, cy: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
        im = Image.new("RGBA", (T, T), (0, 0, 0, 0))
        return im, ImageDraw.Draw(im)

    def put_tile(cx: int, cy: int, im: Image.Image) -> None:
        sheet.paste(im, (cx * T, cy * T))

    # --- ROW 0: Walkable Outdoor Ground ---
    def paint_grass_base(seed: int, flowers: int = 0, dark_tint: float = 1.0) -> Image.Image:
        r = random.Random(seed)
        im = Image.new("RGBA", (T, T))
        px = im.load()
        base = (116, 174, 86)
        mid = (104, 160, 76)
        hi = (138, 194, 98)
        sh = (82, 134, 62)
        for y in range(T):
            for x in range(T):
                v = ((x * 7 + y * 13) ^ (x * 3)) % 17
                col = base
                if v < 3:
                    col = mid
                elif v == 16:
                    col = hi
                px[x, y] = shade(col, dark_tint)
        # Organic grass tufts
        for _ in range(11):
            gx = r.randint(2, T - 4)
            gy = r.randint(3, T - 3)
            px[gx, gy] = shade(sh, dark_tint)
            px[gx + 1, gy] = shade(sh, dark_tint)
            px[gx, gy - 1] = shade(hi, dark_tint)
            px[gx + 2, gy - 1] = shade(hi, dark_tint)
        if flowers == 1:
            for fx, fy, fc in [(7, 9, (255, 242, 196)), (22, 18, (250, 164, 146)), (14, 25, (255, 232, 118))]:
                px[fx, fy] = rgba(fc); px[fx + 1, fy] = rgba(fc); px[fx, fy + 1] = rgba(sh)
        elif flowers == 2:
            for fx, fy in [(6, 12), (24, 8), (16, 22), (26, 25)]:
                px[fx, fy] = (255, 224, 96, 255); px[fx + 1, fy] = (255, 244, 168, 255); px[fx, fy + 1] = rgba(sh)
        return im

    put_tile(0, 0, paint_grass_base(10, 0, 1.0))
    put_tile(1, 0, paint_grass_base(20, 1, 1.0))
    put_tile(2, 0, paint_grass_base(30, 2, 1.0))

    # 3:0 Dirt Road
    im, d = tile_at(3, 0)
    px = im.load()
    for y in range(T):
        for x in range(T):
            n = (x * 11 + y * 19 + (x ^ y) * 5) % 23
            c = (206, 174, 122) if n > 4 else (190, 156, 106)
            if n == 22:
                c = (224, 194, 142)
            px[x, y] = rgba(c)
    for px0, py0 in [(5, 7), (19, 14), (11, 24), (26, 22)]:
        d.rectangle([px0, py0, px0 + 2, py0 + 1], fill=(164, 130, 86, 255))
        d.point((px0, py0), fill=(228, 204, 158, 255))
    put_tile(3, 0, im)

    # 4:0 Warm Organic Flagstone Path (low-contrast rural stepping stones)
    im = paint_grass_base(44, 0, 0.99)
    d = ImageDraw.Draw(im)
    for sx, sy, sw, sh0 in [(2, 3, 14, 12), (17, 2, 13, 13), (3, 17, 13, 12), (18, 17, 12, 12)]:
        d.rounded_rectangle([sx, sy, sx + sw, sy + sh0], radius=4, fill=(186, 174, 146, 255), outline=(126, 124, 96, 255))
        d.line([(sx + 3, sy + 1), (sx + sw - 3, sy + 1)], fill=(208, 198, 170, 255))
    put_tile(4, 0, im)

    # 5:0 Star-Plaza Limestone Tile
    im, d = tile_at(5, 0)
    d.rectangle([0, 0, T - 1, T - 1], fill=(222, 212, 186, 255))
    for bx, by in [(0, 0), (16, 0), (0, 16), (16, 16)]:
        d.rectangle([bx, by, bx + 15, by + 15], fill=(226, 216, 190, 255), outline=(172, 158, 132, 255))
        d.line([(bx + 1, by + 1), (bx + 14, by + 1)], fill=(244, 236, 214, 255))
        d.line([(bx + 1, by + 1), (bx + 1, by + 14)], fill=(238, 230, 208, 255))
    put_tile(5, 0, im)

    # 6:0 Plaza Gold-Inlaid Accent Tile
    im, d = tile_at(6, 0)
    d.rectangle([0, 0, T - 1, T - 1], fill=(214, 198, 162, 255), outline=(156, 136, 102, 255))
    d.rectangle([3, 3, T - 4, T - 4], fill=(228, 212, 172, 255), outline=(196, 158, 88, 255))
    d.polygon([(16, 6), (26, 16), (16, 26), (6, 16)], fill=(218, 182, 104, 255), outline=(156, 120, 62, 255))
    put_tile(6, 0, im)

    # 7:0 Sunlit Ridge Grass (slightly brighter elevated hill turf)
    put_tile(7, 0, paint_grass_base(77, 1, 1.07))

    # --- ROW 1: Walkable Transitions & Indoor Floors ---
    # 0:1 Wooden Plank Bridge (vertical planks with rail shadows)
    im, d = tile_at(0, 1)
    d.rectangle([0, 0, T - 1, T - 1], fill=(168, 118, 72, 255))
    for x in range(0, T, 8):
        d.rectangle([x, 0, x + 7, T - 1], fill=(176 - (x % 16) // 2, 124, 76, 255), outline=(104, 68, 40, 255))
        d.line([(x + 1, 1), (x + 1, T - 2)], fill=(204, 152, 98, 255))
        d.point((x + 3, 4), fill=(78, 52, 34, 255))
        d.point((x + 3, T - 5), fill=(78, 52, 34, 255))
    # Top & bottom bridge edge beams
    d.rectangle([0, 0, T - 1, 3], fill=(128, 84, 48, 255))
    d.rectangle([0, T - 4, T - 1, T - 1], fill=(112, 72, 40, 255))
    put_tile(0, 1, im)

    # 1:1 Stone Terrace Stairs (2.5D steps climbing up!)
    im, d = tile_at(1, 1)
    for step in range(4):
        sy = step * 8
        d.rectangle([0, sy, T - 1, sy + 4], fill=(224, 214, 192, 255))
        d.line([(0, sy), (T - 1, sy)], fill=(244, 238, 222, 255))
        d.rectangle([0, sy + 5, T - 1, sy + 7], fill=(156, 144, 126, 255))
    d.rectangle([0, 0, 2, T - 1], fill=(122, 112, 98, 255))
    d.rectangle([T - 3, 0, T - 1, T - 1], fill=(122, 112, 98, 255))
    put_tile(1, 1, im)

    # 2:1 & 3:1 Attic Warm Pine Floorboards
    for ci, knot in ((2, False), (3, True)):
        im, d = tile_at(ci, 1)
        d.rectangle([0, 0, T - 1, T - 1], fill=(176, 122, 74, 255))
        for row_y in range(0, T, 8):
            c = (182, 128, 78) if (row_y // 8) % 2 == 0 else (168, 116, 68)
            d.rectangle([0, row_y, T - 1, row_y + 7], fill=rgba(c))
            d.line([(0, row_y), (T - 1, row_y)], fill=(198, 146, 92, 255))
            d.line([(0, row_y + 7), (T - 1, row_y + 7)], fill=(118, 76, 44, 255))
            seam = (row_y * 3 + 12) % T
            d.line([(seam, row_y), (seam, row_y + 7)], fill=(122, 78, 46, 255))
        if knot:
            d.ellipse([10, 10, 15, 13], fill=(132, 84, 48, 255))
            d.ellipse([22, 25, 26, 28], fill=(132, 84, 48, 255))
        put_tile(ci, 1, im)

    # 4:1 Attic Sunlit Floorboard (warm amber sunbeam highlight)
    im = sheet.crop((2 * T, T, 3 * T, 2 * T)).copy()
    glow = Image.new("RGBA", (T, T), (255, 232, 156, 68))
    im = Image.alpha_composite(im, glow)
    put_tile(4, 1, im)

    # 5:1 Attic Emerald Rug Tile
    im, d = tile_at(5, 1)
    d.rectangle([0, 0, T - 1, T - 1], fill=(56, 122, 92, 255))
    d.rectangle([2, 2, T - 3, T - 3], outline=(218, 184, 102, 255))
    put_tile(5, 1, im)

    # 6:1 Dirt Road Border (grass top-to-dirt soft blend)
    im = sheet.crop((3 * T, 0, 4 * T, T)).copy()
    d = ImageDraw.Draw(im)
    for x in range(T):
        if (x * 5) % 7 < 3:
            d.point((x, 2), fill=(116, 174, 86, 255))
            d.point((x, T - 3), fill=(116, 174, 86, 255))
    put_tile(6, 1, im)

    # 7:1 Garden Soil / Mulch
    im, d = tile_at(7, 1)
    d.rectangle([0, 0, T - 1, T - 1], fill=(118, 86, 58, 255))
    for gx, gy in [(6, 8), (18, 12), (10, 24), (24, 22)]:
        d.rectangle([gx, gy, gx + 3, gy + 2], fill=(92, 66, 44, 255))
    put_tile(7, 1, im)

    # --- ROW 2: Solid 2.5D Terrain, Water, Cliffs, Fences ---
    # 0:2 Sparkling Brook Water
    im, d = tile_at(0, 2)
    d.rectangle([0, 0, T - 1, T - 1], fill=(58, 152, 182, 255))
    for wy, wx, wl in [(5, 3, 9), (12, 16, 10), (20, 6, 11), (27, 18, 8)]:
        d.line([(wx, wy), (wx + wl, wy)], fill=(138, 218, 232, 255), width=2)
        d.line([(wx + 2, wy + 2), (wx + wl - 2, wy + 2)], fill=(42, 122, 152, 255))
    put_tile(0, 2, im)

    # 1:2 Brook Top Bank (2.5D overhanging grass lip + dirt bank + water reflection)
    im, d = tile_at(1, 2)
    d.rectangle([0, 0, T - 1, T - 1], fill=(58, 152, 182, 255))
    d.rectangle([0, 0, T - 1, 7], fill=(116, 174, 86, 255))
    d.rectangle([0, 7, T - 1, 13], fill=(142, 102, 66, 255))
    d.rectangle([0, 13, T - 1, 16], fill=(42, 116, 146, 255))
    for x in range(0, T, 4):
        d.rectangle([x, 6, x + 2, 8], fill=(82, 134, 62, 255))
    put_tile(1, 2, im)

    # 2:2 2.5D Earthen Cliff Wall (overhanging turf cap + layered sunlit terracotta rock!)
    im, d = tile_at(2, 2)
    d.rectangle([0, 0, T - 1, T - 1], fill=(138, 102, 74, 255))
    # Grass overhang lip at top
    d.rectangle([0, 0, T - 1, 7], fill=(116, 174, 86, 255))
    d.rectangle([0, 7, T - 1, 9], fill=(74, 124, 58, 255))
    for x in range(0, T, 5):
        d.rectangle([x, 8, x + 2, 10], fill=(74, 124, 58, 255))
    # Stratified rock blocks
    for rx, ry, rw, rh in [(1, 11, 14, 9), (16, 11, 15, 9), (0, 21, 10, 10), (11, 21, 13, 10), (25, 21, 7, 10)]:
        d.rectangle([rx, ry, rx + rw - 1, ry + rh - 1], fill=(148, 112, 82, 255), outline=(92, 66, 48, 255))
        d.line([(rx + 1, ry + 1), (rx + rw - 2, ry + 1)], fill=(176, 138, 102, 255))
    put_tile(2, 2, im)

    # 3:2 2.5D Cliff Lower Base (shadowed stone + grass base shadow)
    im, d = tile_at(3, 2)
    d.rectangle([0, 0, T - 1, T - 1], fill=(118, 88, 66, 255))
    for rx, ry, rw, rh in [(0, 0, 15, 11), (16, 0, 16, 11), (3, 12, 14, 11), (18, 12, 14, 11)]:
        d.rectangle([rx, ry, rx + rw - 1, ry + rh - 1], fill=(124, 94, 70, 255), outline=(82, 58, 44, 255))
    # Ground contact shadow strip onto grass
    d.rectangle([0, 24, T - 1, T - 1], fill=(82, 134, 62, 255))
    d.rectangle([0, 24, T - 1, 27], fill=(60, 98, 52, 255))
    put_tile(3, 2, im)

    # 4:2 Wooden Fence Horizontal (on grass + cast shadow)
    im = paint_grass_base(88, 0, 1.0)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 22, T - 1, 28], fill=SHADOW_SOFT)
    # Rails
    d.rectangle([0, 12, T - 1, 15], fill=(156, 106, 62, 255), outline=OUTLINE)
    d.rectangle([0, 18, T - 1, 21], fill=(142, 94, 54, 255), outline=OUTLINE)
    # Posts
    for px0 in (3, 19):
        d.rectangle([px0, 7, px0 + 6, 25], fill=(168, 116, 68, 255), outline=OUTLINE)
        d.rectangle([px0 + 1, 8, px0 + 5, 10], fill=(204, 152, 98, 255))
    put_tile(4, 2, im)

    # 5:2 Seamless Lush Woodland Canopy / Deep Forest Border (zero repetitive ball seams!)
    im = Image.new("RGBA", (T, T), (44, 88, 48, 255))
    d = ImageDraw.Draw(im)
    r_f = random.Random(91)
    # Seamless interlocking foliage tufts across edges
    for cx0, cy0, rad, col in [
        (0, 8, 12, (58, 112, 56)), (32, 8, 12, (58, 112, 56)),
        (16, 0, 13, (68, 128, 60)), (16, 32, 13, (68, 128, 60)),
        (10, 14, 11, (78, 142, 66)), (24, 18, 11, (64, 122, 58)),
        (14, 24, 10, (54, 106, 54)), (6, 26, 9, (74, 136, 64)),
        (24, 6, 9, (94, 160, 74)), (12, 10, 7, (108, 174, 80)),
    ]:
        d.ellipse([cx0 - rad, cy0 - rad, cx0 + rad, cy0 + rad], fill=rgba(col))
    for _ in range(10):
        lx, ly = r_f.randint(2, 29), r_f.randint(2, 29)
        d.rectangle([lx, ly, lx + 2, ly + 1], fill=(132, 196, 92, 255))
    put_tile(5, 2, im)

    # 6:2 Seamless Swaying Golden Wheatfield (rich layered stalks, zero tile grid seams!)
    im = Image.new("RGBA", (T, T), (186, 136, 46, 255))
    d = ImageDraw.Draw(im)
    r_w = random.Random(95)
    for wy in range(-2, T + 4, 4):
        for wx in range(-2, T + 4, 4):
            ox = ((wy // 4) % 2) * 2
            shade_f = 0.92 + (r_w.random() * 0.16)
            d.line([(wx + ox, wy + 5), (wx + ox + 1, wy - 2)], fill=shade((168, 118, 38), shade_f), width=2)
            d.ellipse([wx + ox - 1, wy - 3, wx + ox + 3, wy + 1], fill=shade((236, 192, 74), shade_f))
            d.point((wx + ox + 1, wy - 2), fill=(255, 234, 136, 255))
    put_tile(6, 2, im)

    # 7:2 Wooden Fence Vertical
    im = paint_grass_base(98, 0, 1.0)
    d = ImageDraw.Draw(im)
    d.rectangle([14, 0, 22, T - 1], fill=SHADOW_SOFT)
    d.rectangle([11, 0, 16, T - 1], fill=(154, 104, 60, 255), outline=OUTLINE)
    for py0 in (3, 18):
        d.rectangle([9, py0, 18, py0 + 8], fill=(174, 122, 72, 255), outline=OUTLINE)
        d.rectangle([10, py0 + 1, 17, py0 + 3], fill=(208, 156, 102, 255))
    put_tile(7, 2, im)

    # --- ROW 3: Solid Indoor Attic Walls & Framing ---
    # 0:3 Attic Roof Slanted Timber Beam Wall (Top)
    im, d = tile_at(0, 3)
    d.rectangle([0, 0, T - 1, T - 1], fill=(98, 62, 42, 255))
    for rx in range(0, T, 8):
        d.rectangle([rx, 0, rx + 7, T - 1], fill=(112, 72, 48, 255), outline=(66, 40, 28, 255))
        d.line([(rx + 1, 0), (rx + 1, T - 1)], fill=(138, 92, 60, 255))
    d.rectangle([0, T - 5, T - 1, T - 1], fill=(74, 46, 32, 255))
    put_tile(0, 3, im)

    # 1:3 Attic Warm Plaster + Timber Wainscot Back Wall
    im, d = tile_at(1, 3)
    d.rectangle([0, 0, T - 1, 18], fill=(230, 218, 194, 255))
    d.rectangle([0, 19, T - 1, T - 1], fill=(138, 92, 56, 255))
    d.line([(0, 19), (T - 1, 19)], fill=(174, 124, 78, 255))
    for wx in range(0, T, 8):
        d.line([(wx, 20), (wx, T - 1)], fill=(98, 62, 38, 255))
    d.rectangle([0, T - 3, T - 1, T - 1], fill=(82, 52, 34, 255))
    put_tile(1, 3, im)

    # 2:3 Attic Outer Dark Void (seamless dark slate matching WorldMap backdrop)
    im, d = tile_at(2, 3)
    d.rectangle([0, 0, T - 1, T - 1], fill=(24, 29, 43, 255))
    put_tile(2, 3, im)

    # 3:3 Attic Timber Railing
    im = sheet.crop((2 * T, T, 3 * T, 2 * T)).copy()
    d = ImageDraw.Draw(im)
    d.rectangle([0, 6, T - 1, 11], fill=(154, 102, 58, 255), outline=OUTLINE)
    for bx in (4, 14, 24):
        d.rectangle([bx, 11, bx + 4, 26], fill=(132, 86, 48, 255), outline=OUTLINE)
    d.rectangle([0, 24, T - 1, 28], fill=(116, 74, 42, 255), outline=OUTLINE)
    put_tile(3, 3, im)

    # 4:3, 5:3, 6:3, 7:3 Stone Retaining Wall & Flower Planter
    im, d = tile_at(6, 3)
    d.rectangle([0, 0, T - 1, T - 1], fill=(168, 160, 146, 255))
    for ry in (0, 12, 24):
        d.rectangle([0, ry, T - 1, ry + 10], fill=(186, 178, 164, 255), outline=(108, 102, 92, 255))
    put_tile(6, 3, im)

    im = paint_grass_base(111, 0, 1.0)
    d = ImageDraw.Draw(im)
    d.rectangle([2, 6, 29, 28], fill=(164, 152, 134, 255), outline=OUTLINE)
    d.rectangle([5, 9, 26, 24], fill=(82, 134, 62, 255))
    for fx, fy, fc in [(9, 13, (242, 104, 112)), (16, 16, (255, 222, 96)), (22, 13, (148, 212, 246)), (13, 21, (250, 158, 186))]:
        d.ellipse([fx - 2, fy - 2, fx + 2, fy + 2], fill=rgba(fc))
    put_tile(7, 3, im)

    out_png = TILE_DIR / "greenfield_25d_tiles.png"
    sheet.save(out_png, "PNG", optimize=True)

    # Write Godot 4.8 TileSet (.tres) for 32x32 tiles (rows 0..1 walkable, rows 2..3 solid)
    lines = [
        '[gd_resource type="TileSet" load_steps=3 format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://assets/tilesets/greenfield_25d_tiles.png" id="1_tiles"]',
        '',
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_main"]',
        'texture = ExtResource("1_tiles")',
        'texture_region_size = Vector2i(32, 32)',
    ]
    for cy in range(4):
        for cx in range(8):
            lines.append(f'{cx}:{cy}/0 = 0')
            if cy >= 2:
                lines.append(f'{cx}:{cy}/0/physics_layer_0/polygon_0/points = PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)')
    lines.extend([
        '',
        '[resource]',
        'tile_size = Vector2i(32, 32)',
        'physics_layer_0/collision_layer = 1',
        'physics_layer_0/collision_mask = 0',
        'sources/0 = SubResource("TileSetAtlasSource_main")',
        '',
    ])
    (TILE_DIR / "greenfield_25d_tileset.tres").write_text("\n".join(lines), encoding="utf-8")
    print("Generated 32x32 tileset:", out_png.relative_to(ROOT))


def make_buildings_and_props() -> None:
    W25_DIR.mkdir(parents=True, exist_ok=True)

    def save_sp(name: str, im: Image.Image) -> None:
        out = W25_DIR / f"{name}.png"
        im.save(out, "PNG", optimize=True)
        print(f"  sprite {out.relative_to(ROOT)} ({im.size[0]}x{im.size[1]})")

    # 1. Raine's Two-Story Cottage (192x192)
    im = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # SE cast shadow
    d.polygon([(26, 164), (174, 164), (188, 184), (36, 184)], fill=SHADOW)
    # Stone foundation + cream plaster walls
    body = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([20, 88, 170, 168], fill=(238, 226, 200, 255))
    bd.rectangle([20, 152, 170, 168], fill=(154, 146, 134, 255))
    for sx in range(22, 168, 16):
        bd.rectangle([sx, 154, sx + 13, 166], fill=(176, 168, 154, 255), outline=(112, 106, 98, 255))
    # Timber beams
    for tx in (20, 68, 120, 164):
        bd.rectangle([tx, 88, tx + 6, 154], fill=(116, 74, 46, 255))
    bd.rectangle([20, 88, 170, 96], fill=(104, 66, 40, 255))
    bd.rectangle([20, 122, 170, 126], fill=(116, 74, 46, 255))
    # Arched wooden front door (centered around x=96)
    bd.rounded_rectangle([80, 126, 112, 168], radius=14, fill=(138, 86, 48, 255), outline=(74, 46, 28, 255), width=2)
    for dx in (88, 96, 104):
        bd.line([(dx, 130), (dx, 166)], fill=(96, 58, 34, 255))
    bd.ellipse([103, 148, 107, 152], fill=(232, 194, 92, 255))
    # Stone doorstep
    bd.rectangle([76, 166, 116, 174], fill=(214, 204, 184, 255), outline=(124, 116, 102, 255))
    # Left & Right sunny windows with flowerboxes
    for wx in (34, 130):
        bd.rectangle([wx, 106, wx + 28, 132], fill=(122, 76, 44, 255))
        bd.rectangle([wx + 3, 109, wx + 25, 129], fill=(252, 228, 148, 255))
        bd.line([(wx + 14, 109), (wx + 14, 129)], fill=(122, 76, 44, 255), width=2)
        bd.line([(wx + 3, 119), (wx + 25, 119)], fill=(122, 76, 44, 255), width=2)
        # Flowerbox
        bd.rectangle([wx - 2, 131, wx + 30, 139], fill=(136, 86, 48, 255))
        for fx in range(wx + 2, wx + 28, 6):
            bd.ellipse([fx, 127, fx + 5, 133], fill=(84, 148, 66, 255))
            bd.rectangle([fx + 1, 128, fx + 3, 130], fill=(244, 104, 108, 255))
    # Brick chimney on left slope
    bd.rectangle([40, 14, 62, 58], fill=(164, 148, 134, 255), outline=(92, 82, 74, 255), width=2)
    bd.rectangle([36, 12, 66, 20], fill=(184, 168, 152, 255), outline=(92, 82, 74, 255), width=2)
    # Terracotta tiled pitched roof (2.5D overhang!)
    bd.polygon([(8, 96), (34, 30), (158, 30), (184, 96)], fill=(198, 92, 58, 255))
    # Roof shingle courses
    for ry in range(38, 94, 10):
        c_sh = (218, 108, 68, 255) if (ry // 10) % 2 == 0 else (182, 82, 52, 255)
        t = (ry - 30) / 66.0
        lx = int(34 - 26 * t) + 2
        rx = int(158 + 26 * t) - 2
        bd.line([(lx, ry), (rx, ry)], fill=(134, 54, 38, 255), width=2)
        for sx in range(lx + 4, rx - 4, 12):
            bd.rectangle([sx, ry - 7, sx + 9, ry - 2], fill=c_sh)
    # Roof ridge beam + dormer attic gable
    bd.rectangle([32, 26, 160, 34], fill=(224, 124, 78, 255))
    bd.polygon([(74, 86), (96, 48), (118, 86)], fill=(236, 224, 198, 255), outline=(112, 70, 44, 255), width=3)
    bd.rounded_rectangle([88, 62, 104, 82], radius=6, fill=(252, 234, 164, 255), outline=(112, 70, 44, 255), width=2)
    im.alpha_composite(outline_sprite(body))
    save_sp("bldg_raine_cottage", im)

    # 2. Uncle Ba's Timber Shed with Glowing Cyan Meteorite Roof Hole (160x160)
    im = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(18, 134), (144, 134), (156, 152), (28, 152)], fill=SHADOW)
    body = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([18, 72, 142, 140], fill=(154, 104, 64, 255))
    for wx in range(20, 142, 10):
        bd.line([(wx, 72), (wx, 140)], fill=(104, 68, 40, 255))
    # Double barn doors
    bd.rectangle([38, 92, 86, 140], fill=(132, 84, 48, 255), outline=(82, 52, 30, 255), width=2)
    bd.line([(62, 92), (62, 140)], fill=(74, 44, 26, 255), width=2)
    bd.line([(40, 94), (60, 138)], fill=(108, 68, 38, 255), width=2)
    bd.line([(84, 94), (64, 138)], fill=(108, 68, 38, 255), width=2)
    # Wooden barrel beside shed
    bd.ellipse([100, 114, 122, 140], fill=(138, 90, 52, 255), outline=(74, 46, 28, 255), width=2)
    bd.line([(101, 122), (121, 122)], fill=(76, 76, 86, 255), width=2)
    bd.line([(101, 132), (121, 132)], fill=(76, 76, 86, 255), width=2)
    # Pitched wooden-shingle roof
    bd.polygon([(8, 78), (34, 24), (126, 24), (152, 78)], fill=(176, 84, 54, 255))
    for ry in range(34, 76, 10):
        bd.line([(20, ry), (140, ry)], fill=(122, 52, 36, 255), width=2)
    # Jagged glowing cyan meteorite impact crater in roof!
    bd.ellipse([78, 30, 126, 68], fill=(78, 224, 214, 140))
    bd.polygon([(86, 40), (102, 33), (118, 42), (122, 56), (106, 63), (88, 58), (82, 48)], fill=(28, 34, 48, 255), outline=(104, 244, 232, 255), width=2)
    im.alpha_composite(outline_sprite(body))
    save_sp("bldg_uncle_ba_shed", im)

    # 3. Windbell Inn & Bakery (224x192)
    im = Image.new("RGBA", (224, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(22, 164), (204, 164), (218, 184), (34, 184)], fill=SHADOW)
    body = Image.new("RGBA", (224, 192), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([18, 86, 206, 168], fill=(242, 232, 208, 255))
    bd.rectangle([18, 152, 206, 168], fill=(150, 144, 136, 255))
    for tx in (18, 74, 148, 200):
        bd.rectangle([tx, 86, tx + 6, 154], fill=(96, 66, 46, 255))
    # Slate-blue cozy gabled inn roof
    bd.polygon([(6, 92), (32, 24), (192, 24), (218, 92)], fill=(76, 108, 142, 255))
    for ry in range(34, 90, 10):
        bd.line([(16, ry), (208, ry)], fill=(52, 76, 104, 255), width=2)
    bd.rectangle([30, 20, 194, 28], fill=(102, 138, 174, 255))
    # Striped bakery awning on left
    for i in range(6):
        ac = (212, 76, 64, 255) if i % 2 == 0 else (248, 238, 214, 255)
        bd.rectangle([28 + i * 12, 114, 39 + i * 12, 128], fill=ac)
    # Warm glowing bakery & tavern windows
    for wx in (34, 156):
        bd.rectangle([wx, 128, wx + 36, 150], fill=(255, 220, 126, 255), outline=(96, 64, 42, 255), width=2)
        bd.line([(wx + 18, 128), (wx + 18, 150)], fill=(96, 64, 42, 255), width=2)
    # Inn double wooden doors + hanging windbell sign
    bd.rounded_rectangle([94, 122, 132, 168], radius=12, fill=(134, 82, 48, 255), outline=(74, 44, 28, 255), width=2)
    bd.line([(113, 124), (113, 168)], fill=(74, 44, 28, 255), width=2)
    bd.rectangle([136, 102, 156, 118], fill=(224, 184, 92, 255), outline=(96, 62, 34, 255), width=2)
    bd.ellipse([142, 106, 150, 114], fill=(78, 214, 204, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("bldg_windbell_inn", im)

    # 4. Windmill Tower (128x208) + Separate Rotating Sails (160x160)
    im = Image.new("RGBA", (128, 208), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([18, 174, 118, 202], fill=SHADOW)
    body = Image.new("RGBA", (128, 208), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    # Tapered plaster tower + stone base
    bd.polygon([(40, 56), (88, 56), (104, 186), (24, 186)], fill=(236, 226, 204, 255))
    bd.polygon([(28, 140), (100, 140), (104, 186), (24, 186)], fill=(168, 162, 150, 255))
    for sy in range(146, 184, 10):
        bd.line([(28, sy), (100, sy)], fill=(116, 110, 102, 255))
    # Conical red roof
    bd.polygon([(32, 62), (64, 14), (96, 62)], fill=(198, 90, 56, 255))
    bd.line([(36, 54), (92, 54)], fill=(142, 58, 38, 255), width=2)
    # Arched tower door & small upper window
    bd.rounded_rectangle([50, 154, 78, 186], radius=12, fill=(134, 84, 48, 255), outline=(74, 46, 28, 255), width=2)
    bd.rounded_rectangle([56, 88, 72, 108], radius=6, fill=(76, 86, 108, 255), outline=(104, 70, 44, 255), width=2)
    # Hub mount
    bd.ellipse([54, 52, 74, 72], fill=(136, 88, 52, 255), outline=(74, 46, 28, 255), width=2)
    im.alpha_composite(outline_sprite(body))
    save_sp("bldg_windmill_tower", im)

    # Rotating Windmill Sails (centered at 80,80 for smooth Godot rotation!)
    sails = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sails)
    cx, cy = 80, 80
    for angle in (0, 90, 180, 270):
        blade = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
        bld = ImageDraw.Draw(blade)
        bld.rectangle([cx - 3, cy - 74, cx + 3, cy], fill=(136, 88, 50, 255))
        bld.rectangle([cx + 3, cy - 70, cx + 22, cy - 16], fill=(244, 232, 198, 255), outline=(146, 98, 56, 255), width=2)
        for gy in range(cy - 62, cy - 18, 10):
            bld.line([(cx + 3, gy), (cx + 22, gy)], fill=(164, 114, 68, 255))
        blade = blade.rotate(angle, center=(cx, cy), resample=Image.Resampling.NEAREST)
        sails.alpha_composite(blade)
    sd.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(168, 116, 68, 255), outline=(74, 46, 28, 255), width=2)
    save_sp("prop_windmill_sails", outline_sprite(sails))

    # 5. Lush 2.5D Oak Tree (96x112) & Pine Tree (80x112)
    im = Image.new("RGBA", (96, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([14, 86, 86, 108], fill=SHADOW)
    body = Image.new("RGBA", (96, 112), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    # Trunk & roots
    bd.rectangle([40, 62, 56, 98], fill=(128, 82, 48, 255))
    bd.rectangle([42, 62, 47, 96], fill=(154, 104, 64, 255))
    bd.polygon([(34, 98), (42, 86), (54, 86), (62, 98)], fill=(116, 74, 44, 255))
    # Layered leafy canopy (shadow underbelly -> mid -> sunlit top clusters)
    for cx0, cy0, rx, ry, col in [
        (48, 54, 34, 24, (54, 108, 56)),
        (28, 50, 18, 16, (62, 118, 58)),
        (68, 50, 18, 16, (50, 98, 52)),
        (48, 40, 32, 24, (78, 144, 66)),
        (32, 34, 18, 15, (104, 168, 76)),
        (56, 30, 20, 16, (94, 158, 72)),
        (42, 22, 18, 12, (132, 194, 88)),
    ]:
        bd.ellipse([cx0 - rx, cy0 - ry, cx0 + rx, cy0 + ry], fill=rgba(col))
    im.alpha_composite(outline_sprite(body))
    save_sp("tree_oak_25d", im)

    im = Image.new("RGBA", (80, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([16, 88, 66, 106], fill=SHADOW)
    body = Image.new("RGBA", (80, 112), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([34, 78, 46, 98], fill=(114, 74, 46, 255))
    for ty0, tw0, col in [(62, 30, (44, 92, 58)), (44, 26, (58, 116, 68)), (26, 20, (74, 142, 78)), (10, 12, (98, 168, 88))]:
        bd.polygon([(40, ty0), (40 - tw0, ty0 + 26), (40 + tw0, ty0 + 26)], fill=rgba(col))
    im.alpha_composite(outline_sprite(body))
    save_sp("tree_pine_25d", im)

    # 6. Plaza Central Star-Compass Mosaic (192x192)
    im = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = 96, 96
    d.ellipse([4, 4, 188, 188], fill=(224, 214, 188, 255), outline=(156, 142, 116, 255), width=4)
    d.ellipse([18, 18, 174, 174], outline=(188, 152, 88, 255), width=3)
    d.ellipse([36, 36, 156, 156], fill=(214, 202, 174, 255), outline=(168, 146, 108, 255), width=2)
    # 8-point golden compass star
    for k in range(8):
        ang = math.radians(k * 45)
        r_tip = 72 if k % 2 == 0 else 48
        ang_l = ang - math.radians(16)
        ang_r = ang + math.radians(16)
        p_tip = (cx + math.cos(ang) * r_tip, cy + math.sin(ang) * r_tip)
        p_l = (cx + math.cos(ang_l) * 18, cy + math.sin(ang_l) * 18)
        p_r = (cx + math.cos(ang_r) * 18, cy + math.sin(ang_r) * 18)
        d.polygon([(cx, cy), p_l, p_tip], fill=(228, 188, 102, 255), outline=(146, 112, 56, 255))
        d.polygon([(cx, cy), p_r, p_tip], fill=(192, 148, 72, 255), outline=(146, 112, 56, 255))
    d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(244, 222, 152, 255), outline=(146, 112, 56, 255), width=2)
    save_sp("prop_plaza_compass_25d", im)

    # 7. Town Interactable Props (Well, Pickle Jar, Notice Board, Haystack, Mailbox, Lamp, Bench, Signpost, Bunting)
    # Stone Well (64x80)
    im = Image.new("RGBA", (64, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([8, 56, 58, 76], fill=SHADOW)
    body = Image.new("RGBA", (64, 80), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([14, 42, 50, 68], fill=(166, 160, 150, 255))
    bd.ellipse([12, 38, 52, 52], fill=(194, 188, 176, 255), outline=(112, 106, 98, 255), width=2)
    bd.ellipse([18, 42, 46, 50], fill=(48, 118, 146, 255))
    bd.rectangle([14, 20, 19, 46], fill=(132, 86, 48, 255))
    bd.rectangle([45, 20, 50, 46], fill=(132, 86, 48, 255))
    bd.polygon([(6, 28), (32, 8), (58, 28)], fill=(196, 90, 56, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_well_25d", im)

    # Glowing Pickle Jar (48x56)
    im = Image.new("RGBA", (48, 56), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([8, 40, 42, 52], fill=SHADOW)
    body = Image.new("RGBA", (48, 56), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.ellipse([10, 18, 38, 48], fill=(148, 86, 54, 255))
    bd.ellipse([14, 22, 26, 38], fill=(184, 114, 72, 255))
    bd.rectangle([14, 14, 34, 22], fill=(124, 70, 44, 255))
    # Red paper slip
    bd.rectangle([20, 28, 28, 38], fill=(214, 62, 54, 255))
    # Glowing cyan Wind Seal disc on lid!
    bd.ellipse([13, 8, 35, 20], fill=(78, 224, 214, 255))
    bd.ellipse([17, 10, 31, 17], fill=(184, 255, 248, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_pickle_jar_25d", im)

    # Notice Board (80x64)
    im = Image.new("RGBA", (80, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([10, 50, 72, 62], fill=SHADOW)
    body = Image.new("RGBA", (80, 64), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([14, 20, 20, 56], fill=(116, 74, 44, 255))
    bd.rectangle([60, 20, 66, 56], fill=(116, 74, 44, 255))
    bd.rectangle([12, 16, 68, 44], fill=(168, 120, 74, 255), outline=(104, 66, 38, 255), width=2)
    for fx, fy, fw, fh in [(18, 22, 12, 14), (34, 20, 14, 12), (50, 24, 12, 14), (36, 34, 10, 8)]:
        bd.rectangle([fx, fy, fx + fw, fy + fh], fill=(246, 236, 206, 255))
    bd.polygon([(6, 18), (16, 6), (64, 6), (74, 18)], fill=(142, 86, 48, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_notice_board_25d", im)

    # Knight-Dented Haystack (80x72)
    im = Image.new("RGBA", (80, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([8, 52, 74, 68], fill=SHADOW)
    body = Image.new("RGBA", (80, 72), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.ellipse([10, 14, 70, 62], fill=(224, 182, 78, 255))
    bd.ellipse([16, 16, 62, 46], fill=(244, 208, 102, 255))
    # Comic knight-shaped dent silhouette!
    dent = (164, 124, 48, 255)
    bd.ellipse([35, 24, 45, 34], fill=dent)
    bd.rectangle([36, 34, 44, 46], fill=dent)
    bd.line([(26, 32), (54, 32)], fill=dent, width=5)
    bd.line([(38, 44), (30, 56)], fill=dent, width=5)
    bd.line([(42, 44), (50, 56)], fill=dent, width=5)
    # Fluttering white silk kerchief!
    bd.polygon([(46, 36), (56, 38), (54, 48), (46, 45)], fill=(252, 250, 246, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_haystack_25d", im)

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

    # Wrought-Iron Lamp Post (32x72)
    im = Image.new("RGBA", (32, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 60, 28, 70], fill=SHADOW)
    d.ellipse([4, 4, 28, 28], fill=(255, 224, 128, 72))
    body = Image.new("RGBA", (32, 72), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([14, 24, 18, 64], fill=(64, 68, 78, 255))
    bd.rectangle([11, 60, 21, 66], fill=(54, 58, 68, 255))
    bd.rectangle([10, 12, 22, 24], fill=(255, 232, 138, 255), outline=(54, 58, 68, 255), width=2)
    bd.polygon([(8, 12), (16, 5), (24, 12)], fill=(54, 58, 68, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_lamp_post_25d", im)

    # Park Bench (64x40)
    im = Image.new("RGBA", (64, 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 28, 58, 38], fill=SHADOW)
    body = Image.new("RGBA", (64, 40), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([10, 24, 15, 34], fill=(74, 56, 44, 255))
    bd.rectangle([49, 24, 54, 34], fill=(74, 56, 44, 255))
    bd.rectangle([6, 18, 58, 26], fill=(176, 122, 72, 255))
    bd.rectangle([6, 8, 58, 16], fill=(156, 106, 62, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_bench_25d", im)

    # Crossroads Signpost (40x52)
    im = Image.new("RGBA", (40, 52), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([10, 42, 32, 50], fill=SHADOW)
    body = Image.new("RGBA", (40, 52), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([17, 10, 23, 46], fill=(124, 82, 48, 255))
    bd.polygon([(6, 14), (30, 14), (36, 19), (30, 24), (6, 24)], fill=(182, 132, 82, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("prop_signpost_25d", im)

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

    # --- 8. Cozy 2.5D Attic Furniture (for room_raine_house) ---
    # Bed + Travel Trunk (64x92)
    im = Image.new("RGBA", (64, 92), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([8, 18, 60, 88], fill=SHADOW)
    body = Image.new("RGBA", (64, 92), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([8, 8, 56, 24], fill=(138, 88, 50, 255))
    bd.rectangle([8, 20, 56, 72], fill=(238, 232, 214, 255))
    bd.rounded_rectangle([14, 18, 50, 32], radius=5, fill=(252, 248, 238, 255), outline=(188, 178, 158, 255))
    # Green patchwork quilt
    for qy in range(34, 68, 11):
        for qx in range(10, 54, 11):
            qc = (78, 146, 94) if ((qx + qy) // 11) % 2 == 0 else (112, 174, 112)
            bd.rectangle([qx, qy, min(54, qx + 10), min(68, qy + 10)], fill=rgba(qc))
    bd.rectangle([8, 68, 56, 76], fill=(124, 78, 44, 255))
    # Leather trunk at foot
    bd.rectangle([12, 74, 52, 88], fill=(128, 76, 46, 255), outline=(74, 44, 28, 255), width=2)
    bd.rectangle([28, 78, 36, 83], fill=(224, 184, 88, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_bed_25d", im)

    # Compass Nightstand (44x48)
    im = Image.new("RGBA", (44, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 34, 38, 45], fill=SHADOW)
    body = Image.new("RGBA", (44, 48), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([10, 24, 15, 42], fill=(116, 74, 44, 255))
    bd.rectangle([29, 24, 34, 42], fill=(116, 74, 44, 255))
    bd.ellipse([6, 14, 38, 30], fill=(168, 116, 68, 255))
    bd.ellipse([14, 12, 30, 24], fill=(232, 192, 92, 255))
    bd.ellipse([17, 14, 27, 22], fill=(92, 232, 222, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_compass_table_25d", im)

    # Wall Map Poster (56x52)
    im = Image.new("RGBA", (56, 52), (0, 0, 0, 0))
    body = Image.new("RGBA", (56, 52), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([6, 6, 50, 46], fill=(238, 220, 174, 255))
    bd.ellipse([16, 14, 40, 38], fill=(124, 174, 108, 255), outline=(146, 112, 72, 255), width=2)
    bd.ellipse([23, 21, 33, 31], fill=(104, 178, 206, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_map_poster_25d", im)

    # Arched Sunlit Attic Window (88x88)
    im = Image.new("RGBA", (88, 88), (0, 0, 0, 0))
    body = Image.new("RGBA", (88, 88), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.polygon([(10, 76), (10, 34), (44, 6), (78, 34), (78, 76)], fill=(138, 90, 52, 255))
    bd.polygon([(16, 70), (16, 36), (44, 14), (72, 36), (72, 70)], fill=(182, 228, 248, 255))
    bd.rectangle([16, 54, 72, 70], fill=(144, 198, 104, 255))
    bd.line([(44, 14), (44, 70)], fill=(138, 90, 52, 255), width=4)
    bd.line([(16, 44), (72, 44)], fill=(138, 90, 52, 255), width=4)
    bd.rectangle([6, 72, 82, 82], fill=(162, 110, 64, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_attic_window_25d", im)

    # Tall Pine Bookshelf (64x88)
    im = Image.new("RGBA", (64, 88), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([8, 74, 60, 86], fill=SHADOW)
    body = Image.new("RGBA", (64, 88), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([6, 8, 58, 80], fill=(148, 98, 56, 255))
    book_cols = [(196, 74, 66), (68, 126, 178), (78, 148, 94), (222, 178, 78), (154, 86, 152)]
    for sy in (16, 34, 52):
        bd.rectangle([11, sy, 53, sy + 13], fill=(76, 48, 32, 255))
        for i in range(6):
            bd.rectangle([13 + i * 6, sy + 2, 17 + i * 6, sy + 12], fill=rgba(book_cols[(i + sy) % 5]))
    bd.rectangle([11, 68, 53, 76], fill=(118, 76, 44, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_bookshelf_25d", im)

    # Oak Wardrobe with Green Cape (56x88)
    im = Image.new("RGBA", (56, 88), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([8, 74, 52, 86], fill=SHADOW)
    body = Image.new("RGBA", (56, 88), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rectangle([6, 10, 50, 80], fill=(154, 104, 60, 255))
    bd.rectangle([10, 16, 28, 66], fill=(174, 122, 74, 255), outline=(104, 66, 38, 255), width=2)
    bd.rectangle([30, 16, 46, 66], fill=(54, 38, 30, 255))
    bd.rectangle([34, 22, 43, 56], fill=(48, 126, 88, 255))
    bd.rectangle([10, 68, 46, 76], fill=(138, 90, 50, 255), outline=(92, 58, 34, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_wardrobe_25d", im)

    # Drafting Desk + Skewers + Stool (76x84)
    im = Image.new("RGBA", (76, 84), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([18, 22, 74, 80], fill=SHADOW)
    body = Image.new("RGBA", (76, 84), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    # Wooden stool left
    bd.ellipse([4, 44, 24, 58], fill=(168, 118, 70, 255))
    bd.rectangle([9, 56, 19, 68], fill=(122, 80, 46, 255))
    # Desk top & legs
    bd.rectangle([26, 12, 70, 74], fill=(176, 124, 74, 255))
    bd.rectangle([26, 68, 34, 80], fill=(122, 80, 46, 255))
    bd.rectangle([62, 68, 70, 80], fill=(122, 80, 46, 255))
    # Unfurled parchment map + plate of skewers
    bd.rectangle([32, 18, 60, 42], fill=(244, 228, 186, 255), outline=(168, 134, 86, 255))
    bd.ellipse([34, 46, 56, 62], fill=(246, 242, 232, 255))
    bd.line([(38, 52), (52, 56)], fill=(154, 62, 42, 255), width=4)
    im.alpha_composite(outline_sprite(body))
    save_sp("int_desk_25d", im)

    # Ornate Star-Compass Attic Rug (192x128)
    im = Image.new("RGBA", (192, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([4, 4, 188, 124], fill=(56, 124, 94, 255), outline=(224, 188, 102, 255), width=4)
    d.rectangle([12, 12, 180, 116], outline=(196, 162, 88, 255), width=2)
    cx, cy = 96, 64
    for k in range(8):
        ang = math.radians(k * 45)
        rt = 44 if k % 2 == 0 else 28
        p1 = (cx + math.cos(ang - 0.28) * 12, cy + math.sin(ang - 0.28) * 12)
        p2 = (cx + math.cos(ang + 0.28) * 12, cy + math.sin(ang + 0.28) * 12)
        pt = (cx + math.cos(ang) * rt, cy + math.sin(ang) * rt)
        d.polygon([(cx, cy), p1, pt, p2], fill=(228, 192, 106, 255), outline=(144, 112, 54, 255))
    save_sp("int_rug_25d", im)

    # Attic Descending Stairs (96x64)
    im = Image.new("RGBA", (96, 64), (0, 0, 0, 0))
    body = Image.new("RGBA", (96, 64), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    # Woven doormat on left
    bd.rectangle([6, 18, 40, 48], fill=(186, 144, 88, 255), outline=(124, 88, 48, 255), width=2)
    # Descending steps on right
    bd.rectangle([44, 8, 90, 56], fill=(54, 38, 30, 255))
    for i in range(5):
        sx = 46 + i * 8
        c = max(60, 164 - i * 18)
        bd.rectangle([sx, 12, sx + 7, 52], fill=(c, int(c * 0.68), int(c * 0.42), 255), outline=(74, 46, 28, 255))
    im.alpha_composite(outline_sprite(body))
    save_sp("int_stairs_down_25d", im)


def main() -> None:
    make_tileset()
    make_buildings_and_props()


if __name__ == "__main__":
    main()
