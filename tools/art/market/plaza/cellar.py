"""Bake the granary's copper conduits and vaults from the playable wall grid."""
import json
from pathlib import Path
from random import Random

from ground import Canvas, GOLD, oval, tile, tint
from ridge import OUT, PATINA, compass, conduit, stairs

ROOT = Path(__file__).resolve().parents[4]
FLOOR = ["#ae957b", "#b39b80", "#b29c88", "#b09883", "#bda284", "#af987d"]
WALL = ["#494450", "#454458", "#514854", "#5c5054", "#5b515a"]
LIP = ["#717980", "#65737b", "#687179", "#646d76", "#67787d"]


def vault(d, rnd, x, y, face):
    if not face:
        tile(d, rnd, x, y, 32, 16, WALL)
        tile(d, rnd, x, y + 16, 32, 16, WALL)
        return
    d.rectangle((x, y + 29, x + 31, y + 36), "#635558")
    for i in range(2):
        tile(d, rnd, x, y + 2 + i * 14, 32, 14, WALL)
    tile(d, rnd, x, y - 6, 32, 10, LIP)
    d.line((x, y + 5, x + 31, y + 5), "#da9750", 2)
    d.line((x, y + 29, x + 31, y + 29), "#25273a", 3)
    if x % 96 == 0:
        d.rectangle((x + 10, y + 5, x + 22, y + 30), "#372e41")
        d.rectangle((x + 12, y + 6, x + 20, y + 30), "#a56d49")
        oval(d, x + 16, y + 15, 4, 5, GOLD[3], GOLD[0])
        oval(d, x + 16, y + 15, 2, 3, "#9efad9")


def bake():
    room = json.loads((ROOT / "data/regions/greenfield/rooms.json").read_text())["rooms"]["room_wind_cellar"]
    grid = room["wall_grid"]
    d, rnd = Canvas(32 * room["width_tiles"], 32 * room["height_tiles"]), Random(906)
    for row, cells in enumerate(grid):
        for col, cell in enumerate(cells):
            if cell == ".":
                shade = -25 if grid[row - 1][col] == "H" else -12 if cells[col - 1] == "H" else 0
                floor = ["#%02x%02x%02x" % tint(color, shade) for color in FLOOR]
                tile(d, rnd, col * 32, row * 32, 32, 32, floor)
    for x, sign in [(144, 1), (944, -1)]:
        bend = x + 176 * sign
        conduit(d, [(544, 156), (bend, 156), (bend, 346), (x, 346), (x, 402)])
        conduit(d, [(544, 702), (bend, 702), (bend, 534), (x, 534), (x, 482)])
        conduit(d, [(bend, 534), (544, 534), (544, 402)])
        for y in (156, 534):
            compass(d, rnd, bend, y, 28, .78, True)
    for y, radius in [(156, 83), (402, 116), (695, 50)]:
        compass(d, rnd, 544, y, radius, .65, True)
    for row, cells in enumerate(grid):
        for col, cell in enumerate(cells):
            if cell != "H":
                continue
            x, y = col * 32, row * 32
            vault(d, rnd, x, y, row + 1 < len(grid) and grid[row + 1][col] == ".")
            for side, offset in [(-1, 0), (1, 24)]:
                if 0 <= col + side < len(cells) and cells[col + side] == ".":
                    tile(d, rnd, x + offset, y, 8, 32, PATINA)
                    d.line((x + offset + 3, y + 4, x + offset + 3, y + 26), GOLD[3])
    for x in (144, 944):
        for y in (60, 443, 805):
            d.rounded_rectangle((x - 53, y - 17, x + 53, y + 15), 7, "#242036", "#a4754b", 3)
            for bar in range(x - 44, x + 45, 8):
                d.line((bar, y - 14, bar, y + 12), "#776254", 3)
                d.line((bar + 1, y - 14, bar + 1, y + 12), "#aa8762")
    for x in (320, 768):
        for y in (270, 630):
            for offset in (-1, 1):
                d.polygon([(x, y + offset * 20), (x + 6, y), (x, y + offset * 8), (x - 6, y)],
                          "#ffdc78", "#794132")
    stairs(d, rnd, 496, 733, 96, 13)
    d.surface.save(OUT / "cellar.png")


if __name__ == "__main__":
    bake()
