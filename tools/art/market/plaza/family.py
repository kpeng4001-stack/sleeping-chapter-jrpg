"""Bake the four receiving rooms with the town's existing oak joinery."""
import json
from random import Random

from joinery import BLUE, MOSS, ROOT, WINE, depth, planks, rug, threshold, trim, walls
from ground import Canvas, TEAL

LAYOUTS = {
    "post": [(425, 273, 86, 60, WINE), (193, 169, 114, 44, BLUE)],
    "fisher": [(143, 269, 79, 57, BLUE), (428, 333, 77, 48, TEAL)],
    "farm": [(408, 269, 92, 63, MOSS), (146, 343, 93, 45, WINE)],
    "bird": [(147, 269, 83, 62, WINE), (432, 329, 88, 57, BLUE)],
}


def bake(name, room):
    bottom = room["height_tiles"] * 32 - 64
    rnd = Random(name)
    canvas = Canvas(576, bottom + 64)
    dark = name in ("fisher", "farm")
    planks(canvas, rnd, bottom, dark)
    walls(canvas, rnd, bottom, dark)
    threshold(canvas, bottom, 224, 352)
    for layout in LAYOUTS[name]:
        rug(canvas, *layout)
    trim(canvas, rnd, bottom)
    depth(canvas, bottom, room)
    target = ROOT / "assets/sprites/market/family"
    target.mkdir(parents=True, exist_ok=True)
    canvas.surface.save(target / (name + "_floor.png"))


if __name__ == "__main__":
    rooms = json.loads((ROOT / "data/rooms.json").read_text(encoding="utf8"))["rooms"]
    for name in LAYOUTS:
        bake(name, rooms["room_home_" + name])
