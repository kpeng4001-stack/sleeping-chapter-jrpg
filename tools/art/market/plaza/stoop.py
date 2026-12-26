"""A shallow sandstone threshold for the ten cottages."""
from pathlib import Path
from random import Random

from ground import Canvas, GOLD, INK, STONE, OAK, tile
from fittings import beam, shadow


def entrance():
    d = Canvas(150, 48)
    rnd = Random(739)
    shadow(d, 75, 17, 73, 11)
    for row in range(2):
        for col in range(5):
            tile(d, rnd, 35 + col * 16, 10 + row * 12, 16, 12, STONE)
    for i in range(3):
        beam(d, 44 + i * 2, 17 + i * 6, 62 - i * 4, 7)
    d.rectangle((56, 17, 94, 37), OAK[2], INK)
    for x in (58, 61, 89, 92):
        d.line((x, 18, x, 36), GOLD[3])
    for y in (20, 33):
        d.line((63, y, 87, y), GOLD[3])
    d.polygon([(70, 27), (75, 23), (80, 27), (75, 31)], GOLD[3])
    for x in range(57, 95, 3):
        d.line((x, 38, x, 41), GOLD[3])
    return d.surface


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[4] / "assets/sprites/market/commons"
    target.mkdir(parents=True, exist_ok=True)
    entrance().save(target / "stoop.png")
