"""Bake the six shop interiors and street thresholds using the town joinery."""
import json
from random import Random

from fittings import beam
from ground import Canvas, GOLD, INK, OAK, STONE, tile
from joinery import BLUE, MOSS, WINE, ROOT, depth, diamond, planks, rug, threshold, trim, walls

OUT = ROOT / "assets/sprites/market/guild"
HEATHER = ["#291f33", "#432744", "#603858", "#8d5588", "#c278a1", "#ffd3bb"]
COPPER = ["#2a2122", "#50292b", "#814335", "#9d5a38", "#e69350", "#ffd0a2"]
SLATE = ["#756f76", "#777482", "#766e76", "#6d686f", "#777279"]
TERRACOTTA = ["#ad6449", "#ae6a50", "#a96643", "#b87753", "#ba7951"]


def stone(d, rnd, rect, colors):
    x, y, width, height = rect
    for j in range(y, y+height, 16):
        for i in range(x, x+width, 16):
            tile(d, rnd, i, j, 16, 16, colors)
    d.rectangle((x, y, x+width-1, y+height-1), outline=OAK[1])
    d.rectangle((x+2, y+2, x+width-3, y+height-3), outline=GOLD[2])


def workroom(room, shop, colors):
    rnd = Random(shop)
    d = Canvas(room["width_tiles"] * 32, room["height_tiles"] * 32)
    bottom = d.surface.height - 64
    dark = shop in ("forge", "charts", "bakery")
    planks(d, rnd, bottom, dark)
    if shop == "forge":
        stone(d, rnd, (40, 96, 256, 304), SLATE)
        rug(d, 426, 194, 95, 62, WINE)
        rug(d, 426, 313, 96, 44, colors)
    elif shop == "supply":
        rug(d, 212, 270, 78, 56, colors)
        stone(d, rnd, (360, 96, 176, 304), TERRACOTTA)
    elif shop == "herbs":
        stone(d, rnd, (40, 96, 304, 176), STONE)
        rug(d, 175, 298, 68, 39, colors)
        rug(d, 438, 333, 83, 58, MOSS)
    elif shop == "bakery":
        stone(d, rnd, (168, 96, 368, 128), TERRACOTTA)
        rug(d, 125, 294, 75, 55, colors)
        rug(d, 318, 254, 72, 49, COPPER)
    elif shop == "tailor":
        rug(d, 125, 174, 64, 62, HEATHER)
        rug(d, 309, 300, 68, 72, colors)
    elif shop == "charts":
        rug(d, 265, 288, 97, 79, colors, True)
        rug(d, 460, 175, 66, 55, MOSS)
    walls(d, rnd, bottom, dark)
    threshold(d, bottom, 224, 352)
    trim(d, rnd, bottom)
    for x in range(42, 532, 32):
        d.rectangle((x, 72, x+30, 90), colors[2], INK)
        d.rectangle((x+2, 74, x+28, 88), outline=colors[3])
        diamond(d, x+15, 81, 5, 4, colors[4])
        diamond(d, x+15, 81, 2, 2, GOLD[4])
    depth(d, bottom, room)
    d.surface.save(OUT / (shop + "_floor.png"))


def step(shop, colors):
    d = Canvas(232, 58)
    rnd = Random(shop)
    for i in range(2):
        for j in range(12):
            tile(d, rnd, 2+j*19, 2+i*14, 19, 14, STONE)
    for y, x in ((26, 58), (31, 64), (36, 69)):
        beam(d, x, y, 232-2*x, 7)
    for x in (63, 156):
        beam(d, x, 12, 13, 23, colors)
        beam(d, x-2, 13, 17, 6, GOLD)
        diamond(d, x+6, 26, 4, 5, GOLD[3])
    d.rectangle((80, 20, 152, 48), colors[1], INK)
    for y in range(21, 48, 8):
        d.rectangle((81, y, 151, min(47, y+6)), colors[2])
        d.line((81, y, 151, y), colors[3])
    for x in (84, 88, 144, 148):
        d.line((x, 21, x, 47), GOLD[3])
    for x in range(82, 152, 3):
        d.line((x, 49, x, rnd.randrange(51, 55)), GOLD[4])
    d.surface.save(OUT / (shop + "_step.png"))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    rooms = json.loads((ROOT / "data/rooms.json").read_text(encoding="utf8"))["rooms"]
    for key, shop, colors in [
        ("red_anvil", "forge", COPPER), ("field_goods", "supply", MOSS),
        ("mint_leaf", "herbs", MOSS), ("golden_loaf", "bakery", WINE),
        ("blue_stitch", "tailor", BLUE), ("north_star", "charts", BLUE)
    ]:
        workroom(rooms["room_" + key], shop, colors)
        step(shop, colors)
