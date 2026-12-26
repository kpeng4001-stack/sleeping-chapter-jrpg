"""Shaded grass, spring borders and street furniture for the two plazas."""
from math import cos, sin, tau
from random import Random

from fittings import GOLD, INK, LEAF, OAK, TEAL, beam, blossom, Canvas, export, foliage, oval, shadow, wheat


def shade(d, rnd, x, y, w, h):
    for _ in range(85):
        angle, r = rnd.random()*tau, rnd.random()**.5
        a, b = round(x+w*r*cos(angle)), round(y+h*r*sin(angle))
        if rnd.random() < .75:
            oval(d, a, b, rnd.randint(3, 8), rnd.randint(2, 5), (31, 36, 53, rnd.randint(35, 58)))
        else:
            d.polygon([(a-2, b-3), (a+5, b), (a+3, b+2), (a-3, b+1)], (54, 59, 59, 47))


def grass(d, rnd, x, y, w, h):
    for _ in range(w*h//3):
        angle, r = rnd.random()*tau, rnd.random()**.5
        a, b = round(x+w*r*cos(angle)), round(y+h*r*sin(angle))
        level = rnd.choice([1, 2, 3, 3, 4])
        d.line((a-2, b, a+1, b), LEAF[level])
        d.line((a-1, b, a-1+rnd.randint(-2, 2), b-rnd.randint(1, 4)), LEAF[level+1])
        if rnd.randrange(42) == 0:
            blossom(d, a, b-2, rnd.choice([GOLD[1:], ["", "#f4cfd3", "#fff8ea"]]))


def verges():
    for number in range(2):
        d = Canvas(146, 84)
        rnd = Random(550+number)
        shade(d, rnd, 79, 60, 57, 16)
        for x in range(27, 127, 24):
            grass(d, rnd, x, 50+rnd.randrange(8), 20, 11)
        for x in range(22, 130, 7):
            if (x+number*65)%122 < 55:
                wheat(d, x, 47+rnd.randrange(8), rnd.randint(-3, 6))
        for x in range(22, 131, 15):
            foliage(d, rnd, x, rnd.randint(43, 52), rnd.randrange(8, 14), rnd.randrange(5, 10), x%2 == 1)
        for x in range(29, 118, 12):
            if rnd.random()<.65:
                y = 56+rnd.randint(-4, 6)
                blossom(d, x, y, GOLD[1:])
        export(d, ["verge", "sunblooms"][number])


def apron():
    d = Canvas(268, 108)
    rnd = Random(431)
    for x in (54, 212):
        shade(d, rnd, x, 81, 41, 18)
    for x in [15, 25, 235, 253]:
        grass(d, rnd, x, 78, 11, 12)
    for x in [17, 239]:
        beam(d, x, 10, 8, 76)
        beam(d, x-3, 72, 14, 12, TEAL)
        beam(d, x-2, 18, 12, 5, GOLD)
        oval(d, x+3, 11, 6, 7, GOLD[3], INK)
        oval(d, x+1, 9, 2, 3, GOLD[5])
        for a, b in [(0, 27), (2, 31), (5, 35), (-3, 24)]:
            foliage(d, rnd, x+3+a, b, 4, 4, False)
        foliage(d, rnd, x+10, 78, 11, 5)
    export(d, "festival_posts")


def seat():
    d = Canvas(86, 58)
    shadow(d, 41, 48, 35, 6)
    for x in (16, 61):
        beam(d, x, 11, 7, 38, TEAL)
        oval(d, x+3, 9, 4, 5, GOLD[3], INK)
    for y in (11, 19):
        beam(d, 13, y, 58, 8)
    for i in range(3):
        beam(d, 13-i, 27+i*5, 58+2*i, 6)
    for x in (14, 64):
        beam(d, x, 29, 6, 18, TEAL)
        beam(d, x-2, 24, 10, 7, GOLD)
    beam(d, 44, 22, 12, 12, TEAL)
    d.line((46, 24, 53, 24), GOLD[4])
    d.line((49, 25, 49, 28), GOLD[3])
    foliage(d, Random(56), 12, 44, 9, 5)
    export(d, "reading_seat")


def edge():
    d = Canvas(140, 178)
    rnd = Random(28)
    for j in (43, 69, 98, 115):
        shade(d, rnd, 63, j, 52, 35)
    for j in range(20, 150, 18):
        grass(d, rnd, 46, j, 19, 13)
    for x, y in ((42, 35), (32, 44), (46, 52), (41, 127), (47, 141)):
        foliage(d, rnd, x, y, 18, 10)
    export(d, "garden_corner")


def lilac():
    d = Canvas(114, 124)
    rnd = Random(681)
    shadow(d, 55, 105, 35, 10)
    d.polygon([(38, 106), (49, 92), (42, 66), (24, 48), (52, 66), (71, 47), (88, 45),
               (60, 74), (58, 93), (71, 104), (56, 101), (51, 109)], OAK[1], INK)
    d.line([(45, 100), (52, 90), (48, 68), (36, 56)], OAK[3], 3)
    d.line([(59, 78), (60, 68), (74, 53)], OAK[2], 2)
    foliage(d, rnd, 40, 98, 17, 6)
    for x, y, w in [(53, 53, 42), (31, 61, 23), (80, 55, 22), (54, 32, 31), (24, 38, 16),
                  (79, 33, 22), (64, 20, 16), (41, 18, 16), (25, 47, 19), (63, 50, 20),
                  (35, 27, 19), (72, 37, 15)]:
        foliage(d, rnd, x, y, w, int(w*.72), False)
        for _ in range(w//2):
            a, b=x+rnd.randint(-w//2, w//2), y+rnd.randint(-w//3, w//3)
            blossom(d, a, b, rnd.choice([["", "#ffc1a8", "#fff6ea"], ["", "#eb7681", "#ffbbc3"]]))
    export(d, "crabapple")
