"""Pixel fittings shared by the market, bell lane and well."""
from math import cos, pi, sin
from random import Random

from ground import GOLD, INK, LEAF, OAK, ROSE, TEAL, Canvas, export, oval


def shadow(d, x, y, w, h):
    oval(d, x+4, y+1, w+4, h+1, (29, 27, 46, 55))
    oval(d, x, y, w, h, (29, 27, 46, 92))


def beam(d, x, y, w, h, palette=OAK):
    d.rectangle((x, y, x+w-1, y+h-1), palette[1], INK)
    d.rectangle((x+1, y+1, x+w-3, y+h-3), palette[3])
    d.line((x+1, y+h-3, x+1, y+1, x+w-3, y+1), palette[4])
    if w > h:
        d.line((x+3, y+3, x+w//2, y+3), palette[2])
    elif h > 14:
        d.line((x+3, y+5, x+3, y+h-6), palette[2])


def blossom(d, x, y, palette):
    for dx, dy in [(-1, 1), (1, 1), (0, -1)]:
        oval(d, x+dx, y+dy, 1, 1, palette[1])
        d.point((x+dx, y+dy-1), palette[2])
    d.point((x, y), "#ffe878")


def foliage(d, rnd, x, y, w, h, blooms=True):
    oval(d, x, y+2, w, h, LEAF[0])
    for _ in range(w*h//4):
        angle = rnd.random()*6.283
        rad = rnd.random()**.5
        dx, dy = round(cos(angle)*w*rad), round(sin(angle)*h*rad)
        a, b = x+dx, y+dy
        level = max(1, min(4, 2 + rnd.randrange(2) - round((dy/h+dx/w)*1.5)))
        d.polygon([(a-3, b-2), (a+1, b-1), (a+2, b+2), (a-1, b+1)], LEAF[level])
        d.line((a-2, b-2, a, b-1), LEAF[level+1])
    if blooms:
        for _ in range(w//2):
            blossom(d, x+rnd.randint(-w+2, w-2), y+rnd.randint(-h+1, h-1), rnd.choice([ROSE, GOLD[1:], ["", "#ffe5c2", "#fff6ec"]]))


def wheat(d, x, y, lean):
    d.line((x, y, x+lean, y-18), "#a4752b")
    for i in range(5):
        a, b = x+round(lean*(.58+i*.1)), y-11-2*i
        d.line((a-2, b-2, a, b, a+2, b-2), GOLD[1])
        d.line((a-2, b-3, a, b-1, a+2, b-3), GOLD[3])
        d.point((a-1, b-3), GOLD[5])


def bed():
    for name in ["wheat", "peony"]:
        rnd = Random(317)
        d = Canvas(68, 56)
        shadow(d, 32, 49, 27, 4)
        beam(d, 7, 34, 51, 16)
        for x in range(8, 57, 7):
            d.line((x, 36, x, 48), OAK[1])
        beam(d, 5, 33, 55, 6)
        for x in (9, 50):
            beam(d, x, 35, 6, 15, TEAL)
            d.point((x+2, 39), GOLD[4])
        foliage(d, rnd, 32, 29, 27, 9, name == "peony")
        if name == "wheat":
            for x in range(12, 55, 4):
                wheat(d, x, rnd.randint(25, 34), rnd.randint(-4, 6))
        else:
            for x in (14, 23, 33, 44, 52):
                y = rnd.randint(10, 22)
                d.line((x, 30, x-1, y), LEAF[1], 2)
                oval(d, x, y, 4, 4, ROSE[0])
                for dx, dy in ((-2, 1), (2, 0), (0, -2)):
                    blossom(d, x+dx, y+dy, ROSE)
        for x in (10, 23, 45):
            foliage(d, rnd, x, 35, 5, 5)
        export(d, name + "_box")


def lantern():
    d = Canvas(48, 76)
    shadow(d, 22, 70, 13, 4)
    beam(d, 18, 18, 9, 51)
    beam(d, 14, 59, 17, 10, TEAL)
    beam(d, 11, 65, 23, 6, TEAL)
    beam(d, 16, 34, 13, 5, GOLD)
    for side in (-1, 1):
        x = 22 + side*11
        d.line((22, 47, x, 37, x, 32), INK, 3)
        d.line((22, 46, x, 36, x, 32), GOLD[3])
    for r, y in [(10, 31), (13, 27)]:
        beam(d, 22-r, y, r*2+1, 6, TEAL)
    beam(d, 13, 12, 19, 17, GOLD)
    d.rectangle((15, 14, 29, 25), "#fff1a6")
    d.rectangle((17, 15, 25, 23), "#fffbd1")
    for x in (18, 26):
        d.line((x, 12, x, 26), GOLD[2])
    d.polygon([(6, 13), (17, 6), (22, 2), (28, 6), (38, 13), (37, 15), (7, 15)], TEAL[1], INK)
    d.polygon([(9, 12), (22, 4), (16, 12)], TEAL[4])
    d.line((8, 13, 36, 13), GOLD[3])
    oval(d, 22, 4, 3, 3, GOLD[3], INK)
    d.point((21, 3), GOLD[5])
    foliage(d, Random(2), 17, 60, 9, 5)
    export(d, "honey_lamp")


def banner():
    d = Canvas(56, 108)
    shadow(d, 24, 99, 18, 6)
    beam(d, 20, 9, 9, 86)
    beam(d, 14, 82, 21, 13, TEAL)
    beam(d, 11, 92, 27, 8, TEAL)
    beam(d, 5, 13, 41, 6, GOLD)
    for x in (5, 45):
        oval(d, x, 16, 3, 3, GOLD[3], INK)
    oval(d, 24, 8, 5, 6, GOLD[3], INK)
    oval(d, 23, 6, 2, 2, GOLD[5])
    for x in (12, 32):
        d.rectangle((x, 12, x+4, 21), TEAL[3], TEAL[0])
    d.polygon([(10, 19), (38, 19), (38, 59), (24, 72), (10, 59)], TEAL[2], INK)
    d.polygon([(12, 20), (19, 20), (19, 65), (12, 59)], TEAL[3])
    d.line([(12, 21), (36, 21), (36, 58), (24, 69), (12, 58), (12, 21)], GOLD[4])
    for x in (16, 32):
        d.line((x, 22, x, 58), TEAL[1])
    wheat(d, 24, 51, 0)
    d.line([(17, 47), (24, 52), (31, 47)], GOLD[4], 2)
    d.polygon([(24, 53), (27, 57), (24, 61), (21, 57)], GOLD[4])
    foliage(d, Random(49), 34, 90, 9, 6)
    export(d, "grain_banner")


def garland():
    d = Canvas(244, 46)
    for i in range(12):
        x, y = 16+18*i, 4+round(19*sin(pi*i/11))
        col = (TEAL, GOLD, ROSE)[i%3]
        d.line((x-6, y, x+14, 4+round(19*sin(pi*min(11, i+1)/11))), INK, 2)
        d.polygon([(x, y), (x+14, y), (x+7, y+17)], col[1], INK)
        d.polygon([(x+1, y+1), (x+13, y+1), (x+7, y+14)], col[2])
        d.line((x+1, y+1, x+12, y+1), col[3])
        d.polygon([(x+7, y+3), (x+9, y+6), (x+7, y+9), (x+5, y+6)], "#ffdf94")
        if i%3 == 1:
            d.line((x-2, y, x-2, y+9), INK)
            oval(d, x-2, y+11, 2, 3, GOLD[4], GOLD[1])
    export(d, "bell_festoons")


def well():
    d = Canvas(104, 116)
    rnd = Random(73)
    shadow(d, 50, 105, 39, 6)
    oval(d, 50, 93, 32, 15, "#795344", INK)
    for k in range(3):
        for j in range(9):
            a = (j + (k%2)*.5)*.37
            x, y = round(50+31*cos(a)), round(80+14*sin(a)+6*k)
            b = a+.35
            x2, y2 = round(50+31*cos(b)), round(80+14*sin(b)+6*k)
            shade = rnd.choice(["#ad8e7c", "#bfa589", "#937c76", "#a69083"])
            d.polygon([(x, y), (x2, y2), (x2, y2+6), (x, y+6)], shade, "#70554f")
            d.line((x2+1, y2+1, x-1, y+1), "#dac09b")
    oval(d, 50, 79, 33, 14, "#a88875", INK)
    oval(d, 50, 76, 34, 14, "#e8d3ab", "#604039")
    oval(d, 50, 76, 25, 9, TEAL[0], "#654038")
    oval(d, 50, 78, 23, 7, TEAL[2])
    for i in range(9):
        x, y = rnd.randint(33, 62), rnd.randint(75, 82)
        d.line((x, y, x+4, y), rnd.choice(TEAL[3:]))
    for i in range(14):
        a = i*6.283/14
        d.line((50+round(25*cos(a)), 76+round(9*sin(a)), 50+round(34*cos(a)), 76+round(14*sin(a))), "#957260")
    for x in (20, 72):
        beam(d, x, 31, 9, 48)
        beam(d, x-1, 57, 11, 5, TEAL)
        beam(d, x-1, 43, 11, 5, GOLD)
    beam(d, 15, 49, 70, 7)
    for x in range(43, 58, 2):
        d.line((x, 47, x, 56), GOLD[1], 2)
        d.line((x, 48, x, 54), GOLD[4])
    d.line((52, 55, 52, 78), OAK[1], 2)
    d.line((52, 55, 52, 78), GOLD[4])
    beam(d, 10, 36, 83, 8)
    for k in reversed(range(5)):
        y = 10+6*k
        for x in range(19-3*k, 82+3*k, 10):
            d.polygon([(x+2, y), (x+9, y), (x+10, y+6), (x+4, y+9), (x-1, y+7)], "#7c3534", INK)
            d.polygon([(x+2, y), (x+8, y), (x+9, y+5), (x+4, y+7), (x, y+6)], rnd.choice(["#c85132", "#bb412e", "#e47236"]))
            d.line((x+2, y, x, y+5, x+4, y+6), "#ffb15a")
    beam(d, 17, 6, 68, 7, TEAL)
    for x in (18, 82):
        oval(d, x, 7, 4, 5, GOLD[3], INK)
        d.line((x-2, 6, x, 4), GOLD[5])
    oval(d, 51, 30, 12, 12, TEAL[1], INK)
    oval(d, 51, 30, 10, 10, TEAL[3], GOLD[4])
    d.polygon([(51, 20), (53, 28), (61, 30), (53, 32), (51, 40), (49, 32), (41, 30), (49, 28)], GOLD[4], GOLD[1])
    oval(d, 51, 30, 2, 2, GOLD[5])
    for x, y in [(14, 35), (19, 39), (12, 43), (10, 51), (8, 56), (85, 40), (87, 45), (83, 90), (18, 98), (24, 102)]:
        foliage(d, rnd, x, y, 7, 5)
    export(d, "wishing_well")


def notice():
    d = Canvas(102, 34)
    for x in (14, 87):
        d.line((x, 0, x, 10), INK, 3)
        d.line((x, 0, x, 10), GOLD[3])
    beam(d, 0, 6, 102, 28)
    d.rectangle((3, 9, 98, 30), TEAL[0], GOLD[3])
    d.rectangle((4, 10, 97, 29), "#1a3542", TEAL[1])
    for x in [6, 95]:
        for y in [12, 27]:
            d.point((x, y), GOLD[4])
    export(d, "hours_board")
