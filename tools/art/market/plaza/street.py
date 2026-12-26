"""Wheat Town's small props, drawn at logical resolution."""
from math import cos, pi, sin
from random import Random

from fittings import beam, blossom, foliage, shadow
from ground import Canvas, GOLD, INK, OAK, ROSE, TEAL, oval
from grove import CREAM, tuft

BLUE = ["#192236", "#213552", "#295679", "#3f84b0", "#69bada", "#bce7ee"]


def mailbox():
    d = Canvas(60, 70)
    shadow(d, 28, 59, 18, 5)
    beam(d, 24, 34, 10, 27)
    beam(d, 21, 54, 16, 8, BLUE)
    beam(d, 23, 52, 12, 5, GOLD)
    d.line((15, 39, 25, 49), INK, 5)
    d.line((15, 39, 25, 49), OAK[3], 3)
    beam(d, 10, 37, 37, 6)
    d.rounded_rectangle((11, 10, 47, 38), 5, BLUE[1], INK)
    d.rectangle((30, 19, 46, 36), BLUE[2])
    d.rectangle((32, 30, 46, 36), BLUE[1])
    d.polygon([(12, 19), (16, 12), (22, 8), (38, 8), (44, 11), (48, 18), (48, 22),
               (12, 22)], BLUE[3], INK)
    d.line([(18, 13), (22, 10), (39, 10), (43, 13)], BLUE[5], 2)
    d.line((25, 15, 45, 15), BLUE[4], 2)
    for x in (33, 43):
        d.line([(x-4, 9), (x, 14), (x+1, 21), (x+1, 37)], BLUE[1], 2)
        d.line((x+1, 20, x+1, 35), BLUE[3])
    d.rounded_rectangle((9, 9, 34, 39), 9, BLUE[2], INK)
    d.rectangle((9, 21, 34, 38), BLUE[2], INK)
    d.rounded_rectangle((11, 11, 32, 37), 7, BLUE[3], GOLD[3])
    d.rectangle((12, 23, 31, 35), BLUE[3])
    d.rectangle((12, 30, 31, 35), BLUE[2])
    d.line((12, 24, 12, 32), BLUE[4])
    d.line((29, 16, 29, 14, 26, 12), BLUE[4])
    d.line((15, 14, 26, 14), BLUE[5])
    d.rectangle((13, 17, 30, 22), INK, BLUE[1])
    d.line((13, 17, 30, 17), GOLD[4])
    d.line((15, 22, 28, 22), BLUE[4])
    d.rectangle((15, 25, 28, 33), GOLD[4], BLUE[1])
    d.rectangle((16, 26, 27, 31), "#fff1c3")
    d.line([(16, 26), (21, 30), (27, 26)], OAK[2])
    oval(d, 21, 30, 1, 1, ROSE[1])
    d.line((15, 19, 27, 19), "#0f1729", 2)
    d.line((16, 23, 27, 23), BLUE[2])
    d.line((18, 37, 25, 37), GOLD[4])
    d.line((30, 46, 30, 50), OAK[2])
    for x in (12, 31, 44):
        d.point((x, 35), GOLD[5])
    d.line((41, 27, 41, 4), INK, 4)
    d.line((41, 27, 41, 4), "#ea5643", 2)
    d.polygon([(40, 4), (54, 4), (51, 8), (54, 12), (40, 12)], "#c33436", INK)
    d.line((42, 5, 52, 5), "#ffac69")
    d.line((42, 6, 49, 6), "#ff5844", 2)
    oval(d, 41, 26, 3, 3, GOLD[3], INK)
    oval(d, 40, 25, 1, 1, GOLD[5])
    foliage(d, Random(85), 17, 58, 8, 4)
    tuft(d, Random(81), 38, 60, True)
    blossom(d, 39, 55, CREAM)
    return d.surface


def board():
    d = Canvas(96, 86)
    shadow(d, 46, 76, 34, 5)
    for x in (18, 69):
        beam(d, x, 23, 8, 54)
        beam(d, x-2, 68, 12, 9, TEAL)
        beam(d, x-1, 66, 10, 5, GOLD)
    beam(d, 13, 22, 70, 41)
    for x in range(16, 78, 8):
        beam(d, x, 27, 9, 30)
    for x,y,w,h,c in [(21,32,17,20,"#ffedb4"), (40,30,12,14,"#ffce89"),
                       (55,31,17,22,"#fff0cb"), (38,43,19,14,"#fbdda5")]:
        d.rectangle((x, y, x+w, y+h), c, OAK[1])
        for j in range(5, h-1, 3):
            d.line((x+3, y+j, x+w-3-j%4, y+j), "#c88759")
        oval(d, x+w//2, y+1, 1, 1, ROSE[1])
    oval(d, 66, 48, 3, 3, ROSE[1], OAK[2])
    d.polygon([(6,25),(18,10),(76,10),(89,25)], OAK[2], INK)
    for j in (12,18):
        for i in range(8):
            x = 15+8*i if j==12 else 11+9*i
            d.rounded_rectangle((x,j,x+8,j+7),2,"#bc4c2f",OAK[1])
            d.line((x+1,j+1,x+6,j+1),"#ffae54")
    beam(d, 14, 8, 66, 6, TEAL)
    beam(d, 6, 23, 84, 6)
    oval(d, 47, 16, 11, 11, GOLD[3], INK)
    oval(d, 47, 16, 9, 9, TEAL[2], OAK[1])
    star(d, 47, 16, 7)
    foliage(d, Random(8), 74, 72, 12, 5)
    foliage(d, Random(5), 17, 74, 9, 4)
    return d.surface


def star(d, x, y, r):
    d.polygon([(x-r,y),(x-2,y-2),(x,y-r),(x+2,y-2),(x+r,y),(x+2,y+2),(x,y+r),(x-2,y+2)], GOLD[4])
    d.point((x,y),GOLD[5])


def post(east):
    d = Canvas(64, 68)
    shadow(d, 30, 59, 16, 5)
    beam(d, 26, 10, 9, 50)
    beam(d, 24, 49, 13, 11, TEAL)
    oval(d, 30, 9, 5, 5, GOLD[3], INK)
    d.point((28,7),GOLD[5])
    for y, right in ([(17,True)] if east else [(13,True),(30,False)]):
        def plank(points,color):
            d.polygon([(x if right else 62-x, b+y) for x,b in points], color, INK)
        plank([(10,0),(45,0),(54,8),(45,16),(10,16)],OAK[3])
        plank([(13,2),(44,2),(50,8),(44,13),(13,13)], TEAL[2] if right else "#ab452c")
        d.line((15,y+1,44,y+1),GOLD[4])
        star(d,30,y+8,5)
        for x in (18,42):
            d.point((x,y+8),GOLD[4])
    foliage(d,Random(53),22,57,8,4)
    return d.surface


def hay():
    d = Canvas(88,76)
    rnd = Random(732)
    shadow(d, 42, 64, 34, 7)
    for x,y,w,h in [(42,47,35,20),(40,32,28,22),(46,22,19,14)]:
        oval(d,x,y,w,h,"#b07330",OAK[1])
    for y in range(12,65,2):
        for _ in range(19):
            w = min(31, y//2+9)
            x = rnd.randint(42-w,42+w)
            dx = (x-42)//6+rnd.randint(-3,3)
            d.line((x,y,x+dx,y+6),rnd.choice(["#ab632c","#e1952a","#f5b741","#ffda70"]),2)
            d.line((x,y,x+dx//2,y+2),rnd.choice(["#fad159","#ffeb95"]))
    for i in (3,0):
        color = "#efad3e" if i else "#925526"
        oval(d,39,24,6+i,6+i,color)
        d.line((39,29,39,43),color,14+i)
        for s in (-1,1):
            d.line((39+s*4,31,39+s*17,24),color,5+i)
            d.line((39+s*2,42,39+s*12,55),color,6+i)
    d.polygon([(52,35),(65,37),(61,49),(51,45)],"#fff1d2",OAK[1])
    d.line((54,38,61,39,59,45),GOLD[3])
    star(d,63,34,5)
    return d.surface


def flags():
    d=Canvas(160,40)
    for i in range(10):
        x=16*i
        y=4+round(10*sin(pi*i/10))
        p=(TEAL,GOLD,ROSE,BLUE)[i%4]
        d.line((x,y,x+16,4+round(10*sin(pi*(i+1)/10))),INK,2)
        d.polygon([(x+1,y+1),(x+14,y+1),(x+7,y+16)],p[1],INK)
        d.polygon([(x+2,y+2),(x+12,y+2),(x+7,y+13)],p[2])
        d.line((x+2,y+2,x+10,y+2),p[3])
        d.line((x+7,y+5,x+7,y+8),GOLD[5])
    return d.surface


def pickle(sealed):
    d = Canvas(64, 68)
    shadow(d,28,58,21,6)
    oval(d,28,54,13,6,OAK[1], INK)
    for x,y,w,h,c in [(28,40,18,18,INK),(28,40,17,17,OAK[1]),(26,39,15,16,"#a65334"),
                       (25,38,14,14,"#d7793e"),(22,36,9,10,"#e29b53")]:
        oval(d,x,y,w,h,c)
    for x in (14,16):
        d.line((x,39,x+2,33), "#ffe2a5")
    for y in (25,29):
        oval(d,28,y,17,5,OAK[2],INK)
        d.arc((12,y-4,44,y+3),0,175,GOLD[4],2)
    d.polygon([(20,31),(34,33),(32,50),(19,48)],ROSE[1],OAK[1])
    star(d,26,40,5)
    if sealed:
        for y in (23,20,17):
            oval(d,28,y,19,7,TEAL[2],INK)
            d.arc((10,y-7,46,y+6),0,170,"#68e1e3",2)
        oval(d,28,16,16,6,"#107788",GOLD[4])
        d.polygon([(14,16),(25,14),(28,11),(31,14),(42,16),(31,18),(28,21),(25,18)], "#c6ffff")
        oval(d,28,15,4,3,"#61f9f6",TEAL[1])
        d.point((27,14),"white")
    else:
        d.line((37,21,57,10),INK,7)
        d.line((39,21,56,10),OAK[3],4)
        d.line((49,14,56,10),GOLD[4])
        for y in [23,20,17]:
            oval(d,28,y,20,7,"#535469",INK)
        oval(d,28,17,18,6,"#34324b","#a5b2bc")
        d.arc((9,11,46,23),90,168,"#ffecb9",2)
    return d.surface


def sails():
    d = Canvas(180,180)
    for axis in range(4):
        def p(u,v):
            a = axis*pi/2
            return 90+round(u*cos(a)-v*sin(a)),90+round(v*cos(a)+u*sin(a))
        def strip(u,v,w,h,col):
            d.polygon([p(u,v),p(u+w,v),p(u+w,v+h),p(u,v+h)],col,INK)
        strip(17,-21,64,20,"#ffe8ad")
        strip(18,-20,62,5,TEAL[2])
        strip(0,-3,85,7,OAK[2])
        d.line((p(5,-2),p(84,-2)),OAK[4])
        d.line((p(19,-16),p(80,-16)),GOLD[4])
        for i in range(18,82,9):
            d.line((p(i,-21),p(i,-3)),OAK[2],2)
            d.line((p(i+1,-14),p(i+1,-4)),OAK[4])
            d.line((p(i+2,-14),p(i+7,-14)),"#fff6df")
            d.line((p(i+2,-5),p(i+7,-5)),"#e3b364")
        strip(77,-4,6,9,GOLD[3])
    for radius,col in [(14,OAK[3]),(11,GOLD[4]),(9,TEAL[2])]:
        oval(d,90,90,radius,radius,col,INK)
    star(d,90,90,7)
    return d.surface


def tower():
    d = Canvas(148,208)
    rnd = Random(406)
    shadow(d,71,192,54,9)
    for y in range(59,192,8):
        w=22+(y-59)//5
        d.rectangle((74-w,y,74+w,y+8), "#915941", INK)
        x = 75-w
        while x < 74+w:
            right = min(73+w, x+rnd.randint(8, 16))
            color = rnd.choice(["#eec394","#ecd09e","#e7bb87"]) if x<88 else "#b88c6f"
            d.rectangle((x,y+1,right,y+7),color)
            d.line((x,y+1,right,y+1),"#f5d8ab" if x<88 else "#d4a382")
            if right-x>4:
                d.line((x+1,y+6,right-1,y+6), "#cca174" if x<88 else "#a87c64")
                d.point((x+3,y+3), "#fbe1b8")
            x=right+2
    for x in (49, 99):
        d.line((x,79,x+(11 if x>74 else -11),133), OAK[1], 5)
        d.line((x-1,79,x+(10 if x>74 else -12),133), OAK[3], 2)
    for y in (76,130,186):
        w=26+(y-59)//5
        beam(d,74-w,y,2*w,8)
    for row in range(10):
        w=4+row*4
        y=9+row*6
        for x in range(74-w,74+w,8):
            d.rounded_rectangle((x,y,x+8,y+8),2,rnd.choice(["#c44729","#d8552d","#b83823"]),INK)
            d.line((x+2,y+1,x+6,y+1),"#f79a46")
    beam(d,29,66,90,8,TEAL)
    beam(d,30,70,88,5,GOLD)
    oval(d,74,8,5,6,GOLD[3],INK)
    for y in (108,154):
        x=74 if y==154 else 70
        r=16 if y==154 else 9
        oval(d,x,y,r,r,OAK[2],INK)
        if y==108:
            oval(d,x,y,r-2,r-2,"#ffd87c",OAK[1])
            d.line((x-7,y,x+7,y),OAK[2],2)
            d.line((x,y-7,x,y+7),OAK[2],2)
        else:
            d.rectangle((x-r,y,x+r,y+32),OAK[2],INK)
            for i in range(-12,14,5):
                d.line((x+i,y-8,x+i,y+31),OAK[1])
                d.line((x+i+1,y-8,x+i+1,y+31),OAK[3])
            for j in (155,178):
                beam(d,58,j,33,5)
            oval(d,83,168,3,3,GOLD[3],INK)
    for x in (39,107):
        for y in (139,145,151,159):
            foliage(d,rnd,x+rnd.randrange(-3,4),y,5,4, y==145)
    for x in (36,49,101,116):
        foliage(d,rnd,x,185,13,7)
    return d.surface


def build(folder):
    for name, prop in [("mailbox",mailbox()), ("board",board()), ("east_sign",post(True)),
                       ("signpost",post(False)), ("hay",hay()), ("flags",flags()),
                       ("seal_jar",pickle(True)), ("pan_jar",pickle(False)),
                       ("finial",finial()), ("windmill",tower()), ("sails",sails())]:
        prop.save(folder / (name+".png"))


def finial():
    d=Canvas(44,96)
    shadow(d,20,85,13,4)
    beam(d,18,9,7,77)
    beam(d,15,72,13,15,TEAL)
    beam(d,16,14,11,5,GOLD)
    oval(d,21,9,5,6,GOLD[3],INK)
    oval(d,20,7,2,2,GOLD[5])
    foliage(d,Random(91),15,84,10,4)
    return d.surface
