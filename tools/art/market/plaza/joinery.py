"""Original pixel joinery, inlaid floors and textiles for the two homes."""
from math import pi, sin, cos
from pathlib import Path
import sys
from random import Random

from PIL import Image, ImageDraw

from fittings import beam, foliage, wheat
from ground import Canvas, GOLD, INK, OAK, TEAL, oval, tile, tint

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools"))
from validation import tables

OUT = ROOT / "assets/sprites/market/houses"
WINE = ["#342038", "#602738", "#862838", "#b14039", "#df7353", "#ffb75a"]
MOSS = ["#18283c", "#173f49", "#215b58", "#317b69", "#58a98a", "#89c9a1"]
BLUE = ["#211d34", "#282445", "#343864", "#4c5485", "#7784ac", "#b4c6d1"]


def load_rooms():
    return tables.load_table(ROOT, "rooms")["rooms"]


def diamond(d, x, y, w, h, color):
    d.polygon([(x-w,y), (x,y-h), (x+w,y), (x,y+h)], color)


def star(d, x, y, w, h):
    for i in range(8):
        angle = i*pi/4
        length = 1 if i%2 == 0 else .67
        tip = (x+round(w*length*cos(angle)), y+round(h*length*sin(angle)))
        for sign, c in [(-1, "#d39c59"), (1, "#edc476")]:
            a = angle+sign*pi/8
            other = (x+round(.26*w*cos(a)), y+round(.26*h*sin(a)))
            d.polygon([(x,y), tip, other], c)
    oval(d, x, y, 4, 3, GOLD[1])
    oval(d, x, y, 2, 2, GOLD[4])


def rug(d, x, y, w, h, colors, motif=False):
    rnd = Random(x+y)
    for side in (-1, 1):
        for i in range(-h+2, h, 3):
            a = x+side*w
            d.line((a, y+i+1, a+side*5, y+i+1), "#75442f")
            d.line((a, y+i, a+side*rnd.randint(3, 6), y+i), "#ebc385")
    for n, col in [(0,INK), (1,colors[4]), (3,colors[1]), (4,GOLD[3]), (5,colors[2]),
                   (12,colors[1]), (13,"#ebc98e"), (14,colors[3]), (16,colors[2])]:
        d.rectangle((x-w+n,y-h+n,x+w-n,y+h-n),col)
    for j in range(y-h+18,y+h-16,3):
        d.line((x-w+17,j,x+w-17,j),tint(colors[2],5))
    for a in (-1,1):
        for i in range(-w+20,w-16,10):
            diamond(d, x+i,y+a*(h-8),3,2,colors[4])
            d.point((x+i,y+a*(h-8)),GOLD[4])
        for i in range(-h+18,h-15,10):
            diamond(d, x+a*(w-8),y+i,2,3,colors[4])
    for a in (-1,1):
        for b in (-1,1):
            u,v=x+a*(w-9),y+b*(h-9)
            diamond(d,u,v,7,7,colors[1])
            diamond(d,u,v,5,5,GOLD[3])
            diamond(d,u,v,3,3,colors[2])
            for i in range(4):
                diamond(d,u-a*(10+5*i),v-b*(10+5*(3-i)),3,2,colors[4])
    if motif:
        w, h = min(w-18,58), min(h-16,45)
        for k,col in [(0, colors[4]), (3,colors[2]), (6,"#ba884d"), (7,colors[1])]:
            oval(d,x,y,w-k,h-k,col)
        star(d,x,y,w-4,h-4)


def planks(d, rnd, bottom, inn):
    colors = ["#a55b38", "#a35b3e", "#a86440", "#a66443", "#a26342"] if inn else [
        "#b4774b", "#bb784e", "#b9744a", "#b57248", "#bf7e51"]
    for y in range(96,bottom,16):
        x = 32
        while x<544:
            width = min(rnd.choice([48,64,80,88]), 544-x)
            col = rnd.choice(colors)
            d.rectangle((x,y,x+width-1,y+15),tint(col,-35))
            d.rectangle((x+1,y,x+width-1,y+13),col)
            d.line((x+1,y,x+width-1,y),tint(col,22))
            d.line((x+1,y+14,x+width-1,y+14),tint(col,-10))
            for i in range(width//5):
                a,b = rnd.randint(x+2,x+width-2),rnd.randint(y+2,y+12)
                end = min(a+rnd.randint(2,16),x+width-2)
                d.line((a,b,end,b),tint(col,rnd.choice([-10,12,7,-15])))
            if width>30 and rnd.randrange(4)==0:
                a = x+rnd.randint(10,width-10)
                oval(d,a,y+8,5,1,tint(col,-15))
                d.line((a-2,y+8,a+1,y+8),tint(col,-26))
            for a in (x+2,x+width-3):
                for b in (y+3,y+11):
                    d.point((a,b),tint(col,-34))
            x+=width
    for i in range(2):
        x = 42+i*490
        d.line((x,100,x,bottom),OAK[2],2)
        d.line((x+2,100,x+2,bottom),GOLD[3])


def walls(d, rnd, bottom, inn):
    paint = ["#ae6647","#ac6243","#b16a46","#985139"] if inn else [
        "#d5aa77","#e8bf86","#deb77f","#d8ae78"]
    for y in range(25,95,10):
        for x in range(22 if y%20==5 else 34,533,24):
            tile(d,rnd,x,y,24,10,paint)
    for x in range(32,536,64):
        beam(d,x,20,9,74)
        for i in (0,1):
            base = x+10+i*26
            beam(d,base,72,27,23)
            d.rectangle((base+3,75,base+22,91),OAK[2],OAK[1])
            diamond(d,base+13,83,5,5,OAK[3])
    for y,h in [(20,14),(66,7),(89,8)]:
        beam(d,25,y,526,h)
    for x in (21, 536):
        beam(d,x,20,19,bottom-10)
        for y in range(32,bottom,88):
            beam(d,x-2,y,23,10,TEAL if not inn else WINE)
            d.line((x,y+2,x+18,y+2),GOLD[3])
            oval(d,x+9,y+5,2,2,GOLD[4],INK)
    for x in (36, 539):
        for y in (99, bottom-9):
            sign = 1 if x==36 else -1
            v = 1 if y==99 else -1
            d.polygon([(x,y),(x+30*sign,y),(x,y+30*v)],OAK[1],INK)
            d.line((x+26*sign,y,x,y+26*v),OAK[3],3)
            diamond(d,x+9*sign,y+8*v,4,4,GOLD[3])


def lantern(d,x,y):
    beam(d,x-4,y-14,9,24)
    oval(d,x,y-10,3,4,GOLD[2],INK)
    d.polygon([(x-7,y-5),(x,y-10),(x+7,y-5),(x+5,y+7),(x,y+11),(x-5,y+7)], GOLD[2], INK)
    d.rectangle((x-4,y-4,x+4,y+5),GOLD[4])
    d.rectangle((x-2,y-3,x+2,y+4),"#fff5bf")
    d.line((x-7,y-5,x+7,y-5),OAK[1],2)
    d.line((x-5,y+6,x+5,y+6),OAK[1],2)


def contact_points(room):
    for item in room["interactables"]:
        if item.get("solid"):
            yield (*item["pos"], item["collider_size"][0] // 2)
    for decor in room["decorations"]:
        if "solid_rect" in decor and "/oak_" not in decor["sprite_path"]:
            yield (*decor["pos"], decor["solid_rect"][2] // 2)
    for door in room["portals"]:
        if door["sprite_path"].endswith("/upstairs.png"):
            yield door["pos"][0], door["pos"][1] + 41, 42


def depth(d, bottom, room):
    shadows = Image.new("RGBA", d.surface.size)
    draw = ImageDraw.Draw(shadows)
    for i in range(22):
        color = (36, 15, 35, 82-i*3)
        draw.line((40+i, 97, 40+i, bottom-6), color)
        draw.line((535-i, 97, 535-i, bottom-6), color)
        draw.line((40, 97+i, 535, 97+i), color)
        draw.line((40, bottom-8-i, 535, bottom-8-i), color)
    for i in range(8):
        draw.line((39, 34+i, 536, 34+i), (42, 15, 26, 105-12*i))
    for x, y, r in contact_points(room):
        for pad,alpha in [(9,31),(6,52),(3,72),(0,111)]:
            draw.ellipse((x-r-pad+2,y-10-pad,x+r+pad+2,y+3+pad),(27,12,23,alpha))
    d.surface.alpha_composite(shadows)


def threshold(d, bottom, left, right):
    for x,end in [(22,left),(right,555)]:
        beam(d,x,bottom-7,end-x,19)
        for a in range(x+18,end-7,32):
            diamond(d,a,bottom+2,4,4,OAK[1])
            diamond(d,a,bottom+2,2,2,GOLD[3])
        for a in (x,end-12):
            beam(d,a-2,bottom-11,16,26,TEAL)
            beam(d,a-3,bottom-12,18,6,GOLD)
    for y in range(bottom,bottom+32,8):
        beam(d,left,y,right-left,8)


def trim(d, rnd, bottom):
    for x in (39,519):
        foliage(d,rnd,x+8,41,14,8)
        for k in range(6):
            foliage(d,rnd,x+8+rnd.randrange(-3,4),48+7*k,6,5,k%3==0)
    for x in (30,545):
        for y in range(45,bottom-10,19):
            d.line((x-4,y,x-4,y+10),OAK[2])
            d.line((x+3,y-5,x+3,y+6),OAK[4])
    for x in (30,545):
        for y in (165,bottom-113):
            lantern(d,x,y)


def casing(name, room):
    bottom = room["height_tiles"] * 32 - 64
    inn = name in ("lobby", "guestroom")
    rnd = Random(bottom+inn)
    d = Canvas(576,bottom+64)
    planks(d,rnd,bottom,inn)
    walls(d,rnd,bottom,inn)
    threshold(d, bottom, *((160, 416) if name == "attic" else (224, 352)))
    if name=="attic":
        rug(d,288,247,96,70,MOSS,True)
        rug(d,100,157,39,55,BLUE)
        for x in range(320,416,32):
            beam(d,x,343,32,25)
            beam(d,x,335,32,9,TEAL)
            beam(d,x-3,332,8,39,GOLD)
    elif name=="living":
        rug(d,427,332,95,53,MOSS)
        rug(d,144,249,78,57,WINE)
    elif name=="lobby":
        rug(d,288,316,60,78,WINE)
        for x in [245,331]:
            for y in range(280,387,31):
                wheat(d,x,y,1)
        for y in range(96,224,16):
            for x in range(40,216,16):
                tile(d,rnd,x,y,16,16,["#80655b","#92675b","#946a59"])
    else:
        rug(d,160,184,43,75,BLUE)
        rug(d,416,184,43,75,WINE)
        rug(d,288,363,160,29,WINE)
    trim(d, rnd, bottom)
    depth(d, bottom, room)
    d.surface.save(OUT / (name+"_floor.png"))


def fittings():
    for name,w,h in [("oak_post",20,56),("oak_panel",32,52),("oak_rail",16,32)]:
        d = Canvas(w,h)
        if name=="oak_panel":
            for i in range(0,w,8):
                beam(d,i,10,8,39)
            d.rectangle((0,16,31,34),TEAL[1],INK)
            d.rectangle((2,18,29,32),TEAL[2],GOLD[3])
            diamond(d,16,25,7,5,GOLD[3])
            diamond(d,16,25,4,3,TEAL[1])
            for j in (5,35,44):
                beam(d,-2,j,36,8)
        elif name=="oak_rail":
            beam(d,1,-2,14,36)
            beam(d,3,0,9,32,TEAL)
            d.line((6,0,6,31),GOLD[3])
            diamond(d,7,16,5,8,INK)
            diamond(d,7,16,4,6,GOLD[3])
            diamond(d,7,16,2,4,TEAL[2])
        else:
            beam(d,4,6,12,50)
            for y in (6,43):
                beam(d,1,y,18,12,TEAL)
                beam(d,0,y,20,5,GOLD)
            for y in range(19,41,7):
                d.line((7,y,7,y+4),OAK[4])
            beam(d,3,21,14,6,GOLD)
            d.line((7,33,11,33),GOLD[3])
            oval(d,10,6,5,5,GOLD[3],INK)
            oval(d,8,4,2,2,GOLD[5])
        d.surface.save(OUT / (name+".png"))
    d = Canvas(86,24)
    beam(d,1,1,84,22)
    d.rectangle((3,3,82,20), "#1b3135", GOLD[3])
    for x in (6,79):
        diamond(d,x,12,2,3,GOLD[4])
    d.surface.save(OUT / "stair_sign.png")
    d = Canvas(96,64)
    d.rectangle((4,4,91,63),INK)
    for n in range(7):
        y = 5+n*8
        beam(d,6,y,84,8)
        d.rectangle((22,y,73,y+6),TEAL[3-n//3])
        for x in (24,28,67,71):
            d.line((x,y,x,y+6),GOLD[3])
    for x in (6,81):
        beam(d,x,1,10,62)
        beam(d,x-2,1,14,12,TEAL)
        oval(d,x+5,6,4,4,GOLD[3],INK)
    for y in (18,28):
        d.line([(39,y),(48,y+6),(57,y)],GOLD[5],3)
    d.surface.save(OUT / "downstairs.png")


if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    rooms = load_rooms()
    for key, room_id in (("attic", "room_raine_house"), ("living", "room_raine_living"),
                         ("lobby", "room_windbell_inn"), ("guestroom", "room_inn_upstairs")):
        casing(key, rooms[room_id])
    fittings()
