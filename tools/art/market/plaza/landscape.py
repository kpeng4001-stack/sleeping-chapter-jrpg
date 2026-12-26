"""Build the town's native TileSet and freestanding landscape sprites."""
from pathlib import Path
from random import Random

import grove
import river
import street
from fittings import beam, blossom
from ground import Canvas, GOLD, LEAF, OAK, RUST, SLATE, STONE, TEAL, oval, pavement, ribbon, scatter, tile

ASSETS = Path(__file__).resolve().parents[4] / "assets"
PROPS = ASSETS / "sprites/market/landscape"
TILES = ASSETS / "tilesets"


def road(seed, sides=""):
    rnd = Random(293+seed)
    d = Canvas(32,32)
    for y in (0,16):
        split = 16 if y else rnd.choice([8,24])
        tile(d,rnd,0,y,split,16,STONE)
        tile(d,rnd,split,y,32-split,16,STONE)
    for side in sides:
        vertical = side in "we"
        start = 24 if side in "es" else 0
        for i in range(0,32,8):
            x, y = (start,i) if vertical else (i,start)
            tile(d,rnd,x,y,8,8,SLATE if i!=8 else RUST)
            if i==8:
                d.line((x+3,y+2,x+3,y+4), "#ffe49e")
                d.line((x+2,y+3,x+4,y+3), "#ffe49e")
            if rnd.randrange(3)==0:
                a = x+6 if side=="e" else x+1 if side=="w" else x+3
                b = y+6 if side=="s" else y+1 if side=="n" else y+3
                d.line((a-1,b+1,a+2,b), LEAF[2])
                d.line((a,b,a+1,b-2), LEAF[4])
    if seed%3:
        scatter(d,rnd,32,32)
    return d.surface


def terrace(index):
    d = Canvas(32,32)
    rnd = Random(625+index)
    stone = ["#937362", "#8c7167", "#a5826a", "#9b7f6d"]
    for y in range(0, 32, 8):
        for x in range(-8 if y%16 else 0,32,16):
            tile(d,rnd,x,y,16,8,stone)
    if index in (0,1,2,6):
        tile(d,rnd,0,0,32,10,STONE)
        d.rectangle((0,10,31,13), "#5d4343")
        for i in range(1):
            x = rnd.randint(4, 27)
            for y in range(9,rnd.randint(12,27),3):
                x+=rnd.randint(-1,1)
                oval(d,x,y,2,2,LEAF[1])
                d.line((x-2,y-1,x+1,y),LEAF[4])
    else:
        tile(d,rnd,0,24,32,8,SLATE)
        grove.tuft(d,rnd,rnd.randrange(6,24),31,True)
    if index in (0,2,3,5):
        x=0 if index in (0,3) else 24
        for y in [0,16]:
            tile(d,rnd,x,y,8,16,STONE)
    if index == 7:
        beam(d,6,1,20,19)
        d.rectangle((9,4,21,16), "#392639")
        for x in (11,15,19):
            d.line((x,4,x,16), OAK[3])
        d.line((9,9,21,9), GOLD[2])
    return d.surface


def stairs(index):
    rnd = Random(660+index)
    d = Canvas(32,32)
    for y in range(0,32,8):
        tile(d,rnd,0,y,32,8,STONE)
        d.line((0,y+6,31,y+6), "#896350")
    x = 0 if index%2==0 else 24
    for y in (0,16):
        tile(d,rnd,x,y,8,16,SLATE)
    return d.surface


def fence():
    d = Canvas(32,32)
    for y in (11,22):
        beam(d,-2,y,36,6)
    beam(d,11,4,10,28)
    beam(d,10,3,12,5,TEAL)
    d.line((12,4,19,4),GOLD[4])
    grove.tuft(d,Random(772),14,31,True)
    blossom(d,9,27,grove.CREAM)
    return d.surface


def atlas():
    sheet = Canvas(512,288).surface
    records = ['[gd_resource type="TileSet" load_steps=3 format=3]', '',
               '[ext_resource type="Texture2D" path="res://assets/tilesets/wheat_town.png" id="1_tiles"]', '',
               '[sub_resource type="TileSetAtlasSource" id="Town"]',
               'texture = ExtResource("1_tiles")', 'texture_region_size = Vector2i(32, 32)']

    def put(x, y, image, animated=False):
        sheet.paste(image,(x*32,y*32))
        key=f"{x}:{y}"
        if animated:
            records.extend([key+"/animation_columns = 1",key+"/animation_speed = 2.6"])
            for frame in range(4):
                records.append(f"{key}/animation_frame_{frame}/duration = 1.0")
                sheet.paste(river.water(x,frame),(x*32,(y+frame)*32))
        records.append(key+"/0 = 0")
        if y in (4,5):
            records.append(key+"/0/physics_layer_0/polygon_0/points = PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)")

    for x in range(8):
        put(x,0,grove.grass(x))
        put(x,4,terrace(x))
    for x in range(8,12):
        put(x,0,road(x))
    for x in range(10):
        put(x,1,road(27+x))
        put(x,5,river.water(x,0),True)
    for x in range(4):
        put(10+x,1,stairs(x))
    put(14,1,river.water(0,0))
    for x,sides in enumerate(("n","e","s","w","ne","es","sw","wn")):
        put(x,2,road(40+x,sides))
    put(10,5,grove.field())
    put(11,5,fence())
    put(12,5,grove.grass(0))
    records.extend(['','[resource]', 'tile_size = Vector2i(32, 32)', 'physics_layer_0/collision_layer = 1',
                    'physics_layer_0/collision_mask = 0', 'sources/0 = SubResource("Town")',''])
    sheet.save(TILES / "wheat_town.png")
    (TILES / "wheat_town.tres").write_text('\n'.join(records),encoding="utf-8")


def south_walk():
    d=Canvas(352,160)
    rnd=Random(64)
    pavement(d,rnd,0,0,352,160)
    for y in (0,144):
        for x in range(0,352,16):
            if y or not 128<=x<256:
                tile(d,rnd,x,y,16,16,SLATE)
    for y in (40,120):
        ribbon(d,rnd,0,y,352)
    for x in (128,248):
        ribbon(d,rnd,x,0,40,True)
    for x in (114,192,270):
        y=84
        for w,h,color in [(26,19,"#905c3f"),(24,17,"#eecc92"),(21,14,TEAL[1]),(18,12,TEAL[2])]:
            d.polygon([(x-w,y),(x,y-h),(x+w,y),(x,y+h)],color)
        d.polygon([(x-12,y),(x-3,y-3),(x,y-9),(x+3,y-3),(x+12,y),(x+3,y+3),(x,y+9),(x-3,y+3)],GOLD[4])
    scatter(d,rnd,352,160)
    return d.surface


def main():
    PROPS.mkdir(parents=True,exist_ok=True)
    TILES.mkdir(parents=True,exist_ok=True)
    atlas()
    street.build(PROPS)
    for name, w, h in [("harvest",352,160), ("plot",224,128), ("wheat_edge",96,32), ("patch",96,160)]:
        grove.grain(w,h).save(PROPS / (name+".png"))
    for kind in grove.CROWNS:
        grove.tree(kind).save(PROPS / (kind+".png"))
    for i, name in enumerate(["rose","jasmine","aster"]):
        grove.shrub(i).save(PROPS / (name+".png"))
    grove.stones().save(PROPS / "stones.png")
    river.bridge().save(PROPS / "footbridge.png")
    river.reeds(0).save(PROPS / "rushes.png")
    river.reeds(1).save(PROPS / "iris.png")
    south_walk().save(PROPS / "south_walk.png")


if __name__ == "__main__":
    main()
