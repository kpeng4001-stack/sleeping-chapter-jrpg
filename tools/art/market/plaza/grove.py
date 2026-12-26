"""Sunlit meadow, orchard crowns, hedges and wheat for the town only."""
from math import cos, sin, tau
from random import Random

from fittings import blossom, foliage, shadow
from ground import Canvas, GOLD, LEAF, OAK, ROSE, oval

CROWNS = {
    "elm": ["#172b39", "#203f43", "#285447", "#35714a", "#549442", "#86b640", "#b4cf52", "#e6dc7c"],
    "lime": ["#202d38", "#29413b", "#396141", "#547f3e", "#799f3b", "#a6bd49", "#d8d85d", "#ffec92"],
    "pear": ["#1f293b", "#1c4145", "#205748", "#2f7454", "#439357", "#64b654", "#a2ce63", "#e1ea9b"],
    "amber": ["#362836", "#593632", "#7b4c2a", "#ac632c", "#ce8331", "#eda941", "#ffd45f", "#fff19a"],
}
CREAM = ["", "#efd1ad", "#fffbe2"]
BLUE = ["", "#8275bb", "#e4dcff"]


def tuft(d, rnd, x, y, tall=False):
    shade = rnd.choice(["#689344", "#628b42", "#78993e"])
    for i in range(rnd.randrange(3, 7)):
        a, b = x+rnd.randrange(-5, 6), y+rnd.randrange(-2, 3)
        h = rnd.randint(3, 8) if tall else rnd.randint(1, 3)
        d.line((a-2, b+1, a+1, b+1), shade)
        d.line((a, b, a+rnd.randrange(-2, 3), b-h), rnd.choice(["#8ab647", "#abca56", "#c3d364"]))


def grass(index):
    rnd = Random(587+index)
    d = Canvas(32, 32)
    d.rectangle((0, 0, 31, 31), "#86ae4b")
    for i in range(19):
        x, y = rnd.randrange(32), rnd.randrange(32)
        color = rnd.choice(["#7ea846","#83ab47","#8db34b","#91b64e"])
        for j in range(3):
            oval(d, x+rnd.randint(-3, 3), y+rnd.randrange(-2, 3), rnd.randint(2, 6), 1, color)
    for i in range(13):
        a, b = rnd.randrange(32), rnd.randrange(32)
        d.line((a, b, a+1, b), rnd.choice(["#78a244", "#9bb949"]))
    for i in range(1+index%3):
        tuft(d, rnd, rnd.randint(5, 26), rnd.randint(6, 29))
    if index>=4:
        x, y = rnd.randint(9, 23), rnd.randint(11, 24)
        for j in range(2 if index<6 else 4):
            a, b = x+rnd.randint(-7, 7), y+rnd.randint(-4, 4)
            tuft(d, rnd, a, b)
            d.line((a, b, a, b-4), "#518141")
            if j%2 == 0:
                blossom(d, a, b-5, [CREAM, GOLD[1:], BLUE, ROSE][index-4])
            else:
                d.line((a-1, b-3, a, b-3), "#fff7bb")
    return d.surface


def cluster(d, rnd, x, y, w, h, colors, level):
    oval(d, x, y+2, w, h, colors[0])
    leaves = []
    for i in range(w*h//5):
        angle = rnd.random()*tau
        radius = rnd.random()**.5
        dx, dy = cos(angle)*radius, sin(angle)*radius
        a, b = x+round(w*dx), y+round(h*dy)
        k = max(1, min(6, level-round((dx+dy)*1.6)+rnd.randrange(-1, 1)))
        leaves.append((a,b,k))
        oval(d, a, b+1, 3, 2, colors[max(0, k-2)])
    for a,b,k in leaves:
        d.polygon([(a-3,b-1), (a,b-2), (a+3,b), (a+1,b+2), (a-2,b+1)], colors[k])
        if rnd.randrange(3):
            d.line((a-2,b-1,a,b-2), colors[k+1])
        if rnd.randrange(5)==0:
            d.line((a+1,b+2,a+3,b+1), colors[k-1])


def tree(kind):
    rnd = Random(809+list(CROWNS).index(kind))
    colors = CROWNS[kind]
    d = Canvas(144, 164)
    shadow(d, 71, 141, 41, 11)
    for i in range(28):
        a = rnd.randint(27, 121)
        oval(d, a, rnd.randint(134, 148), 4, 2, "#1b304036")
    for line in [[(57,144),(65,123),(62,94),(40,67)], [(88,144),(75,129),(73,98),(98,67)],
                 [(68,145),(68,120),(77,98),(72,60)], [(64,132),(70,113),(45,88),(26,84)]]:
        for width, color, offset in [(12, "#382332",0),(9,OAK[1],0),(5,OAK[2],-2),(2,OAK[3],-4)]:
            d.line([(x+offset,y) for x,y in line], color, width)
    for i in (45, 52, 93, 100):
        tuft(d, rnd, i, 143, True)
        if i in (45, 93):
            foliage(d, rnd, i, 138, 13, 6, kind=='pear')
    for a,b,w,k in [(67,75,37,2),(36,84,20,2),(102,86,19,2),(72,91,19,2),
                     (112,62,22,3),(87,50,32,3),(42,53,27,3),(25,67,17,3),
                     (94,73,22,3),(64,65,27,4),(58,37,29,4),(93,36,19,4),
                     (34,51,17,4),(78,22,17,4),(57,26,15,5),(83,54,14,4),(39,75,15,4)]:
        x, y = a+rnd.randint(-4,4), b+rnd.randint(-3,4)
        if kind=="lime":
            x=round(72+(x-72)*.82)
            y+=8
        if kind=="pear":
            y+=9
        cluster(d, rnd, x, y, w, int(w*.73), colors, k)
        if kind in ("elm", "pear") and rnd.randrange(3):
            for j in range(rnd.randint(2, 5)):
                u, v = x+rnd.randint(-w//2, w//2), y+rnd.randint(-3, w//2)
                if kind=="pear":
                    blossom(d, u, v, rnd.choice([CREAM, ["", "#f78f87", "#ffdcb6"]]))
                else:
                    oval(d, u, v, 2, 2, "#922939")
                    d.line((u-1, v-1, u+1, v), "#f56439", 2)
                    d.point((u-1, v-1), "#ffec81")
    return d.surface


def shrub(index):
    d = Canvas(64, 48)
    rnd = Random(419+index)
    shadow(d, 29, 39, 21, 5)
    for x,y,w in [(30,30,17),(17,31,11),(42,32,11),(35,18,14),(21,20,10)]:
        cluster(d, rnd, x,y,w,w*2//3, CROWNS[["elm","pear","lime"][index]], 3)
        if index != 2 or y>20:
            for n in range(3):
                blossom(d, x+rnd.randint(-6,6), y+rnd.randint(-4,4), (ROSE, CREAM, BLUE)[index])
    return d.surface


def stones():
    d = Canvas(80, 64)
    rnd = Random(103)
    shadow(d, 38, 51, 28, 7)
    for x,y,w in [(35,31,24),(56,41,13),(15,48,7),(42,51,5)]:
        def face(coords, color):
            d.polygon([(x+round(a*w/10),y+round(b*w/10)) for a,b in coords], color)
        face([(-10,2),(-7,-5),(-3,-7),(5,-7),(10,0),(8,6),(4,8),(-6,8)], "#414450")
        face([(-9,2),(-6,-5),(4,-5),(9,0),(4,6),(-5,6)], "#828585")
        face([(-9,1),(-6,-5),(-2,-7),(4,-6),(6,-3),(1,1)], "#c3b59b")
        face([(-9,1),(1,1),(6,-3),(4,1),(1,3),(-6,3)], "#a59d8f")
        d.line((x-w//2,y-w//2,x,y-w*2//3), "#e7d4b0")
        if w>8:
            tuft(d,rnd,x-3,y-w//2)
    for x in (11,23,62):
        tuft(d, rnd, x, 53, True)
        blossom(d, x, 45, CREAM)
    return d.surface


def field():
    d = Canvas(32, 32)
    rnd = Random(72)
    d.rectangle((0,0,31,31), "#a9662d")
    for row in range(-1, 5):
        for col in range(-1, 9):
            x, y = col*4+row%2*2, row*8+rnd.randrange(-1, 2)
            d.line((x-1,y+6,x+2,y-5), "#f5bd4a", 2)
            for j in range(4):
                a,b=x+j//2,y-j*2
                d.line((a-1,b-2,a,b,a+2,b-2), "#c0792c")
                d.line((a-1,b-3,a,b-1,a+2,b-3), rnd.choice(["#fff099","#ffdc68","#f9c658"]))
    return d.surface


def grain(width, height):
    rnd = Random(902+width)
    d = Canvas(width+16,height+32)
    for y in range(23,height+25,12):
        for x in range(8,width+8,6):
            a,b=x+rnd.randint(-2,2),y+rnd.randint(-3,3)
            lean=rnd.randint(-3,5)
            tone=rnd.choice(["#f3b43d","#ffd76b","#f9c349","#ffdf79"])
            d.line((a,b,a+lean,b-17),"#d6872d",3)
            d.line((a,b,a+lean,b-17),tone)
            d.line((a-3,b-8,a,b-3,a+4,b-10),"#ffda68")
            for j in range(4):
                u,v=a+round(lean*(.55+.14*j)),b-10-j*2
                d.line((u-2,v-2,u,v,u+2,v-2),"#cb852d",2)
                d.line((u-2,v-3,u,v-1,u+2,v-3),tone)
                d.point((u-2,v-3),"#ffe08b")
            d.line((a+lean,b-19,a+lean+1,b-21),"#ffdf85")
    for x in range(9,width+8,11):
        tuft(d,rnd,x,height+23,True)
        if rnd.randrange(4)==0:
            blossom(d,x,height+17,CREAM)
    return d.surface
