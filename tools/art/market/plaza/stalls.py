"""Low rear shelves, display goods, woven stall mats and cast shadows."""
from random import Random

from fittings import GOLD, INK, LEAF, OAK, ROSE, TEAL, beam, blossom, Canvas, export, foliage, oval

INDIGO = ["#302437", "#423650", "#50516c", "#6386a0", "#9dc6bc", "#f4e4ae"]
BERRY = ["#412239", "#66253b", "#923657", "#ca5261", "#ffa16e", "#ffdb85"]


def stock(d, rnd, x, y, kind):
    if kind == "sea":
        for dy in (-3, 3):
            for dx in (-7, 6):
                a, b = x+dx, y+dy
                oval(d, a, b, 5, 3, INDIGO[3], INDIGO[0])
                d.line((a-3, b+1, a+3, b+1), INDIGO[5])
                d.point((a-3, b-1), INK)
                d.polygon([(a+4, b), (a+7, b-2), (a+7, b+2)], TEAL[4])
    elif kind == "flower":
        foliage(d, rnd, x, y+1, 11, 6)
        for dx in (-7, -2, 3, 7):
            blossom(d, x+dx, y-rnd.randint(5, 8), rnd.choice([ROSE, GOLD[1:]]))
    elif kind == "fruit":
        for dy in (-3, 2):
            for dx in (-9, -3, 3, 9):
                a, b = x+dx, y+dy
                palette = rnd.choice([ROSE, LEAF, GOLD[1:]])
                oval(d, a, b, 3, 3, palette[1], palette[0])
                d.line((a-2, b-1, a, b-2), palette[3])
                d.line((a+1, b-2, a+2, b-4), LEAF[2])
    else:
        for dx, palette in [(-8, GOLD), (-1, TEAL), (7, BERRY)]:
            a = x+dx
            d.rectangle((a-2, y-8, a+2, y), palette[2], INK)
            oval(d, a, y, 4, 5, palette[2], INK)
            d.rectangle((a-2, y-1, a+2, y+2), GOLD[4])
            d.line((a-2, y-8, a+2, y-8), GOLD[3])
            d.line((a-2, y-3, a-2, y), palette[5])


def stall(kind, color, seed):
    d = Canvas(176, 154)
    rnd = Random(seed)
    d.polygon([(19, 55), (151, 51), (173, 80), (173, 141), (41, 141), (19, 131)], (29, 27, 46, 58))
    d.polygon([(24, 61), (145, 60), (161, 80), (161, 136), (29, 136), (16, 128)], (29, 27, 46, 81))
    for j in range(8):
        y = 41+10*j
        d.rectangle((26, y, 149, y+9), rnd.choice(["#7a453a", "#8b5440", "#804838"]), OAK[0])
        for i in range(8):
            x = rnd.randint(28, 125)
            d.line((x, y+3, x+10, y+3), OAK[2])
        for x in (32, 142):
            d.point((x, y+2), GOLD[3])
    for x in (29, 139):
        beam(d, x, 45, 9, 67)
    d.rectangle((35, 26, 139, 64), color[1])
    for x in range(35, 138, 9):
        d.rectangle((x, 27, x+6, 53), color[2])
        d.line((x+1, 28, x+1, 54), color[3])
    for x in range(38, 138, 11):
        y = 40+round(8*(1-((x-88)/49)**2))
        d.line((x-6, y-1, x+5, y+1), OAK[0], 2)
        d.line((x, y, x, y+4), GOLD[2])
        oval(d, x, y+7, 3, 4, GOLD[3], OAK[0])
        oval(d, x-1, y+6, 1, 2, GOLD[5])
    beam(d, 35, 80, 104, 7)
    for x in [54, 120]:
        for y in (72, 95):
            beam(d, x-14, y-4, 29, 15)
            stock(d, rnd, x, y-2, kind)
            beam(d, x-14, y+3, 29, 6, color)
    for x in (73, 101):
        d.line((x, 55, x, 79), OAK[1], 2)
    for j in range(4):
        d.line((70, 65+j*4, 103, 65+j*4), OAK[1])
    d.rectangle((35, 114, 140, 144), color[0])
    d.rectangle((36, 114, 139, 143), color[2])
    for i in [38, 41, 132, 136]:
        d.line((i, 116, i, 142), color[4])
    for x in range(37, 139, 3):
        d.line((x, 144, x, 146+rnd.randint(0, 2)), "#cf9f61")
    for x in range(46, 132, 8):
        d.polygon([(x, 135), (x+3, 138), (x, 141), (x-3, 138)], color[4])
        d.point((x, 138), color[1])
    d.line((39, 142, 136, 142), GOLD[4])
    for dx in (-64, 40):
        for _ in range(7):
            x, y = 88+dx+rnd.randrange(21), rnd.randrange(133, 152)
            highlight = rnd.choice([GOLD[4], color[3], color[4]])
            d.line((x, y, x+2, y-1), highlight)
    foliage(d, rnd, 24 if kind in ("flower", "fruit") else 152, 128, 10, 5)
    for x in (20, 148):
        for j in range(4):
            a, b = x+rnd.randint(-6, 6), 132+rnd.randint(2, 7)
            d.line((a, b, a-1, b-3, a+2, b-1), LEAF[3])
    export(d, kind+"_deck")
