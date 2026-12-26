"""Wheat Town water tiles, bank plants and the north/south footbridge."""
from math import sin
from random import Random

from fittings import beam, blossom, foliage
from ground import Canvas, GOLD, INK, LEAF, OAK, TEAL, oval, tint


def lily(d, x, y, size, flower):
    oval(d, x+1, y+2, size, size//2, "#19605d")
    oval(d, x, y, size, size//2, "#317866", "#144e4a")
    oval(d, x, y-1, size-1, size//2-1, "#8eb947")
    d.line((x-size+2, y-2, x-1, y-3), "#d7e67e")
    d.polygon([(x, y), (x+size, y-1), (x+size, y+1)], "#1c615b")
    if flower:
        for dx, dy in [(-4, -4), (0, -7), (4, -4)]:
            d.polygon([(x, y), (x+dx-1, y+dy), (x+dx+2, y+dy), (x+2, y)], "#f791ab")
            d.line((x+dx, y+dy, x, y-2), "#fff9df", 2)
        d.line((x-1, y-2, x+1, y-2), "#ffba55")


def water(index, frame):
    rnd = Random(251+index)
    d = Canvas(32, 32)
    d.rectangle((0, 0, 31, 31), "#238b94")
    for i in range(15):
        x, y = rnd.randrange(32), rnd.randrange(32)
        oval(d, x, y, rnd.randrange(3, 10), rnd.randrange(1, 4),
             rnd.choice(["#258e95", "#278e97", "#208590", "#218896"]))
    for i in range(7):
        x = rnd.randrange(3, 26) + [0, 1, 2, 1][(frame+i)%4]
        y = rnd.randint(2, 29)
        tone = ["#279295", "#48b6b0", "#68cabb", "#37a6a5"][(frame+i)%4]
        d.line((x, y, x+rnd.randint(1, 5), y), tone)
        if i%3 == 0:
            d.line((x+4, y-1, x+6, y-1), tone)
    if index == 9:
        lily(d, 21, 20, 6, False)
        lily(d, 11, 15, 8, True)
    # North, south, west and east margins. Corners share the same depth ramp.
    sides = {1:"n", 2:"s", 3:"w", 4:"e", 5:"nw", 6:"ne", 7:"sw", 8:"se"}.get(index, "")
    for y in range(32):
        for x in range(32):
            depth = min((dict(n=y, s=31-y, e=31-x, w=x)[s] for s in sides), default=32)
            if len(sides)==2 and depth<15:
                dx = 31-x if "e" in sides else x
                dy = 31-y if "s" in sides else y
                if max(dx,dy)<20:
                    depth = 20-round(((dx-20)**2+(dy-20)**2)**.5)
            if depth>17:
                continue
            wave = sin((x if "n" in sides or "s" in sides else y)*.4)
            edge = depth-round(wave*1.2)
            if edge<5:
                d.point((x,y), rnd.choice(["#719542","#86a94d","#729445"]))
            elif edge<8:
                d.point((x,y), ["#465932","#654736","#493736"][edge-5])
            elif edge<11:
                d.point((x,y), ["#174e54","#15696e","#1d7b7e"][edge-8])
            elif edge<15:
                d.point((x,y), "#309fa1" if edge!=11 else "#52bdac")
    for x in range(32):
        if 'n' in sides or 's' in sides:
            y = 4+round(sin(x*.4)*1.2)
            if 's' in sides:
                y=31-y
            d.line((x, y, x-1, y-rnd.randint(1, 4)), rnd.choice(LEAF[2:5]))
    return d.surface


def reeds(seed):
    rnd = Random(543+seed)
    d = Canvas(94, 56)
    for x in (16, 40, 62, 79):
        y = 36+rnd.randrange(4)
        oval(d, x+1, y+3, 10, 2, "#205a5666")
        d.line((x-8, y+4, x+4, y+4), "#88dec3")
        for i in range(6):
            a, b = x+rnd.randint(-6, 4), y+rnd.randrange(3)
            size = rnd.randint(2, 6)
            oval(d, a, b, size, size//2+1, "#53635f", "#374e4d")
            oval(d, a-1, b-1, size-1, size//2, "#9f9c83")
            d.line((a-2, b-2, a, b-2), "#d7c799")
    for x in ((21, 30, 62) if seed else (17, 58, 67)):
        for i in range(15):
            a = x+rnd.randint(-5, 5)
            b = rnd.randint(32, 38)
            top = b-rnd.randint(6, 20)
            lean = rnd.randrange(-8, 8)
            d.polygon([(a, b), (a+lean, top), (a+3, b)], rnd.choice(LEAF[1:4]))
            d.line((a+1, b-3, a+lean, top), rnd.choice(LEAF[3:6]))
        if seed:
            blossom(d, x-2, 25, ["", "#b99de5", "#fff6ef"])
        else:
            d.line((x, 33, x+2, 10), "#8a922d")
            d.line((x+2, 15, x+3, 9), "#713729", 3)
            d.line((x+1, 14, x+2, 8), "#e2a154")
    return d.surface


def bridge():
    rnd = Random(304)
    d = Canvas(112, 160)
    for x in (13, 92):
        d.rectangle((x, 37, x+8, 132), "#17323962")
    for y in (22, 116):
        beam(d, 11, y, 90, 12)
    d.rectangle((20, 17, 91, 128), INK)
    for i in range(14):
        y = 17+8*i
        col = rnd.choice(["#c9804a", "#b86f3c", "#c57e46", "#d28d50"])
        d.rectangle((21, y, 90, y+6), col)
        d.line((22, y, 89, y), tint(col, 40))
        d.line((22, y+6, 89, y+6), tint(col, -39))
        for j in range(5):
            x, a = rnd.randint(24, 76), rnd.randint(y+1, y+5)
            d.line((x, a, x+rnd.randint(2, 10), a), tint(col, rnd.choice([-22, 18])))
        for x in (25, 85):
            d.line((x, y+3, x+1, y+3), "#6e3d28")
            d.point((x, y+2), "#ffe1a1")
    for x in [19, 92]:
        for y in range(27, 128, 14):
            beam(d, x-2, y-14, 5, 15)
        for y in (4, 11):
            beam(d, x-3, y, 7, 105)
        for y in (28, 72, 126):
            beam(d, x-5, y-24, 11, 28)
            beam(d, x-6, y-23, 13, 8, TEAL)
            beam(d, x-7, y-24, 15, 5, GOLD)
            d.line((x-3, y-5, x+3, y-5), GOLD[3], 2)
            if y == 72:
                a = x-5 if x < 56 else x+5
                beam(d, a-8, y-11, 17, 10, TEAL)
                foliage(d, rnd, a, y-13, 10, 6)
            else:
                oval(d, x, y-25, 4, 3, GOLD[3], OAK[1])
                d.line((x-2, y-26, x, y-27), GOLD[5])
    return d.surface
