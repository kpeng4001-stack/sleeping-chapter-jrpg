"""Bake the two Greenfield courts in logical pixels. Only the artwork is generated."""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[4] / "assets/sprites/market/plaza"
STONE = ["#ddbb8c", "#d9b98d", "#e2c599", "#dabe96", "#c9ad8b", "#d6b58d", "#cfae83"]
SLATE = ["#8a8680", "#899592", "#9f9a8d", "#8a8f8a", "#918778"]
RUST = ["#c58c66", "#c68b5d", "#b37d55", "#d59664"]
OAK = ["#412336", "#6a372e", "#965031", "#bd6d3d", "#e89c55", "#ffd68a"]
TEAL = ["#26364a", "#2a5055", "#2d7372", "#3c9282", "#71c1a1", "#bfe7bd"]
GOLD = ["#553138", "#995032", "#ce8239", "#e8b142", "#ffe285", "#fff8bd"]
LEAF = ["#263642", "#2d5045", "#3d7049", "#679440", "#96b940", "#cbda54"]
ROSE = ["#712745", "#bd3f55", "#ff7061", "#ffc786"]
INK = "#392638"


def tint(color, amount):
    return tuple(max(0, min(255, int(color[k:k+2], 16) + amount)) for k in (1, 3, 5))


class Canvas(ImageDraw.ImageDraw):
    def __init__(self, width, height):
        self.surface = Image.new("RGBA", (width, height))
        super().__init__(self.surface)


def export(d, name):
    OUT.mkdir(parents=True, exist_ok=True)
    d.surface.save(OUT / (name + ".png"))


def oval(d, x, y, w, h, fill, edge=None):
    d.ellipse((x-w, y-h, x+w, y+h), fill, edge)


def tile(d, rnd, x, y, w, h, colors):
    color = rnd.choice(colors)
    chip = rnd.choice([1, 1, 1, 2, 3])
    r, b = x+w-1, y+h-1
    d.rectangle((x, y, r, b), tint(color, -54))
    d.polygon([(x+chip, y), (r-2, y), (r, y+2), (r, b-2), (r-1, b-1),
               (x+2, b-1), (x, b-3), (x, y+chip)], color)
    d.line((x+chip, y, r-2, y), tint(color, 28))
    d.line((x, y+chip, x, b-3), tint(color, 14))
    d.line((x+1, b-2, r-1, b-2), tint(color, -13))
    d.line((r, y+2, r, b-2), tint(color, -28))
    for _ in range(w*h//50):
        a, c = rnd.randint(x+1, r-3), rnd.randint(y+1, b-3)
        d.line((a, c, a+rnd.randint(0, 2), c), tint(color, rnd.choice([-18, -11, 11, 17])))
    if w >= 16 and rnd.randrange(8) == 0:
        a = rnd.randint(x+4, r-5)
        d.line([(a, y), (a-2, y+2), (a, y+3), (a-2, y+6)], tint(color, -41))
        d.point((a-1, y+2), tint(color, 19))


def pavement(d, rnd, x, y, w, h):
    for row in range(0, h, 16):
        col = 0
        while col < w:
            length = min(w-col, rnd.choice([16, 24, 32, 32, 40]))
            tile(d, rnd, x+col, y+row, length, 16, STONE)
            col += length


def ribbon(d, rnd, x, y, length, vertical=False):
    for pos in range(0, length, 8):
        a, b = (x, y+pos) if vertical else (x+pos, y)
        tile(d, rnd, a, b, 8, 8, RUST if pos % 40 else SLATE)
        if pos % 40 == 0:
            d.polygon([(a+3, b+1), (a+5, b+3), (a+3, b+5), (a+1, b+3)], "#ffda89")


def rose(d, rnd, x, y, radius):
    def polar(angle, size):
        return round(x+size*radius*cos(angle)), round(y+size*radius*0.78*sin(angle))

    def ring(size, color):
        oval(d, x, y, round(radius*size), round(radius*size*0.78), color)

    ring(1.03, "#755444")
    for outer, inner, count, palette in [(1.0, .87, 40, STONE), (.85, .7, 32, SLATE)]:
        for i in range(count):
            a, b = tau*i/count, tau*(i+1)/count
            corners = [polar(a, inner), polar(a, outer), polar(b, outer), polar(b, inner)]
            d.polygon(corners, rnd.choice(palette), "#8c6a50")
            d.line((corners[1], corners[2]), "#fce1a2")
    ring(.69, "#d5a558")
    ring(.65, "#625145")
    ring(.63, "#527975")
    ring(.54, "#47706b")
    if radius == 90:
        for i in range(4):
            angle = i*pi/2 - pi/3
            def blade(u, v):
                a = u*cos(angle)-v*sin(angle)
                b = u*sin(angle)+v*cos(angle)
                return x+round(a), y+round(.78*b)
            d.line((polar(angle, .15), polar(angle+pi/2, .15)), "#ffd17f")
            d.line((blade(0, 0), blade(52, 0)), "#cc9653", 5)
            d.line((blade(0, -1), blade(52, -1)), "#ffe39b", 2)
            d.polygon([blade(17, 1), blade(52, 1), blade(51, 15), blade(18, 10)], "#fada8c", "#9e613a")
            for j in range(22, 52, 6):
                d.line((blade(j, 1), blade(j, 8+j//7)), "#a56539", 2)
            d.line((blade(17, 5), blade(50, 8)), "#c68847")
            for j in range(6):
                a = angle+.42+.14*j
                d.line((polar(a, .53), polar(a+.14, .53)), "#c6944d", 2)
                d.polygon([polar(a, .53), polar(a+.045, .46), polar(a+.12, .445), polar(a+.08, .515)], "#f7d581")
                d.polygon([polar(a, .53), polar(a+.035, .595), polar(a+.11, .61), polar(a+.08, .55)], "#ebad54")
        ring(.15, "#81503b")
        ring(.12, "#efb956")
        ring(.095, "#fff3ad")
        ring(.065, "#a97345")
        return
    for i in range(8):
        a = i*pi/4
        tip = polar(a, .96 if i % 2 == 0 else .62)
        for side, color in [(-1, "#f7d586"), (1, "#ca8951")]:
            d.polygon([(x, y), polar(a+side*pi/8, .24), tip], color, "#886045")
        oval(d, *polar(a+pi/8, .77), 2, 2, "#f9d481")
    ring(.19, "#895538")
    ring(.16, "#fbdb87")
    ring(.115, "#578885")
    ring(.05, "#aad8bb")


def scatter(d, rnd, w, h):
    for _ in range(w*h//1200):
        x, y = rnd.randrange(w), rnd.randrange(h)
        color = rnd.choice(["#a48b4a", "#929449", "#e29d40", "#f6cf6e", "#c69854"])
        for _ in range(rnd.randrange(1, 4)):
            a, b = x+rnd.randrange(-4, 5), y+rnd.randrange(-3, 4)
            d.line((a-1, b+1, a+2, b), tint(color, -36))
            d.line((a-1, b, a+2, b-1), color)
            d.point((a, b-1), tint(color, 36))


def court(market):
    rnd = Random(492 if market else 543)
    w, h = (512, 448) if market else (448, 320)
    x, y = w//2, 196 if market else h//2
    d = Canvas(w, h)
    pavement(d, rnd, 0, 0, w, h)
    for i in range(0, h, 16):
        for j in [0, w-16]:
            tile(d, rnd, j, i, 16, 16, SLATE)
    for i in range(0, w, 16):
        if abs(i+8-x) > 64:
            for j in [0, h-16]:
                tile(d, rnd, i, j, 16, 16, SLATE)
    for dx in [-64, 56]:
        ribbon(d, rnd, x+dx, 0, h, True)
    for dy in [-48, 40]:
        ribbon(d, rnd, 0, y+dy, w)
    for a in [16, x+64]:
        for b, end in [(16, y-48), (y+48, h-16)]:
            right = a+x-80
            for i in [a, right-8]:
                ribbon(d, rnd, i, b, end-b, True)
            for i in [b, end-8]:
                ribbon(d, rnd, a, i, right-a)
    rose(d, rnd, x, y, 72 if market else 90)
    if market:
        for step in range(6):
            y = h - 96 + step*16
            left = x - 64 + (step+1)*8
            pavement(d, rnd, x-64, y, 176, 16)
            for edge in [left, left+120]:
                ribbon(d, rnd, edge, y, 16, True)
    scatter(d, rnd, w, h)
    export(d, "fair_paving" if market else "well_paving")


def lane():
    rnd = Random(116)
    d = Canvas(176, 288)
    for y in range(0, 288, 16):
        x = max(0, min(48, (256-y)//16*8))
        if y >= 176:
            for i in range(128+x, 176, 8):
                tile(d, rnd, i, y, 8, 16, SLATE)
        pavement(d, rnd, x, y, 128, 16)
        for edge in [x, x+120]:
            ribbon(d, rnd, edge, y, 16, True)
    export(d, "bell_lane")
    d = Canvas(128, 112)
    pavement(d, rnd, 0, 0, 128, 112)
    for x in range(0, 128, 16):
        for y in (0, 96):
            tile(d, rnd, x, y, 16, 16, SLATE)
    for y in (16, 88):
        ribbon(d, rnd, 0, y, 128)
    scatter(d, rnd, 128, 112)
    export(d, "junction")
    d = Canvas(128, 160)
    pavement(d, rnd, 0, 0, 128, 160)
    for x in (0, 120):
        ribbon(d, rnd, x, 0, 160, True)
    for x in range(0, 128, 16):
        tile(d, rnd, x, 0, 16, 16, SLATE)
    scatter(d, rnd, 128, 160)
    export(d, "approach")
