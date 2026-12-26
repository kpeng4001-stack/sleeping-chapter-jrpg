"""Draw the old windway in logical pixels, sharing the town's stone and bronze work."""
from math import cos, sin, tau
from pathlib import Path
from random import Random

from ground import Canvas, GOLD, INK, SLATE, TEAL, oval, tile

OUT = Path(__file__).resolve().parents[4] / "assets/sprites/market/ridge"
CHALK = ["#e0c9a0", "#dec39c", "#d3b998", "#ceb391", "#d5b994", "#dfc19a"]
PATINA = ["#527f74", "#52766c", "#598477", "#5a7f75"]
BUTTRESS = ["#806252", "#8a6a56", "#806256", "#72544d"]


def compass(d, rnd, x, y, radius, ratio, star=False):
    def arc(a, f):
        return x+round(cos(a)*radius*f), y+round(sin(a)*radius*f*ratio)

    def ring(r, c, shift=0):
        oval(d, x, y+shift, round(radius*r), round(radius*r*ratio), c)

    ring(1, "#634942", 6)
    ring(1, "#977357", 4)
    ring(1, "#5b423c", 2)
    ring(1, "#ac8766")
    for outer, inner, num, palette in [(1, .87, 48, CHALK), (.855, .74, 40, PATINA), (.72, .57, 32, CHALK)]:
        count = num if radius > 70 else num//2 if radius > 38 else num//4
        for i in range(count):
            a, b = tau*i/count, tau*(i+1)/count
            edge = [arc(a, inner), arc(a, outer), arc(b, outer), arc(b, inner)]
            d.polygon(edge, rnd.choice(palette), "#7b604f")
            d.line(edge[1:3], "#ffe1a9")
            if palette == PATINA:
                m = (a+b)*.5
                d.polygon([arc(a*.25+m*.75,.80), arc(m,.837), arc(b*.25+m*.75,.80), arc(m,.767)], "#ffc769")
            if star and palette == CHALK:
                for _ in range(4):
                    u = rnd.uniform(a, b)
                    k = rnd.uniform(inner+.02,outer-.02)
                    d.line([arc(u,k),arc(u+.014,k)],rnd.choice(["#b39673","#f6dbaa"]))
    ring(.57, "#7f563e")
    ring(.55, "#d9964d")
    ring(.53, "#ffe091")
    ring(.51, "#364e51")
    ring(.48, "#54867e")
    if not star:
        return
    for i in range(16):
        a = tau*i/16
        d.line([arc(a,.18),arc(a,.48)], "#486967", 2)
        if i%2:
            d.line([arc(a,.35),arc(a,.45)], "#90a780", 2)
    for i in [1,3,5,7,0,2,4,6]:
        a = tau*i/8
        tip = arc(a,.39 if i%2 else .56)
        base = arc(a,.07)
        d.polygon([tip,arc(a-.45,.19),base,arc(a+.45,.19)],"#fee39c","#765440")
        d.polygon([tip,arc(a+.45,.19),base],"#bb7741","#84543c")
    for r, c in [(.15,"#754438"),(.135,"#ffe5a0"),(.115,"#b7753e"),(.1,"#28515c"),(.072,"#53b7ac")]:
        ring(r,c)
    d.line([arc(4,.045),arc(4.9,.045)],"#bef5cb",2)


def stairs(d, rnd, x, y, width, rows):
    for j in range(rows):
        top = y+j*8
        for i in range(width//32):
            left = x+i*32
            tile(d,rnd,left,top,32,8,CHALK)
            d.line((left,top+6,left+31,top+6),"#987057")
            d.line((left,top+7,left+31,top+7),"#614a42")
        for dx in (x-12,x+width):
            tile(d,rnd,dx,top,12,8,SLATE)


def causeway(d,rnd,x,y,width,rows):
    for j in range(rows):
        top = y+j*16
        for i in range(width//24):
            left = x+i*24
            tile(d,rnd,left,top,24,16,CHALK)
        for dx in (x-8,x+width):
            tile(d,rnd,dx,top,8,16,PATINA)
            d.line((dx+3,top+5,dx+3,top+9), "#efc477",2)


def deck():
    d = Canvas(144,112)
    rnd = Random(409)
    d.rectangle((7,5,137,110),INK)
    causeway(d,rnd,24,0,96,7)
    for x in (8,128):
        for y in range(0,112,16):
            tile(d,rnd,x,y,8,16,BUTTRESS)
            d.line((x+2,y+2,x+2,y+13),"#f7c368",2)
        for y in (16,56,96):
            for rx,ry,c in [(7,9,INK),(6,7,GOLD[2]),(5,6,GOLD[4]),(4,5,TEAL[1]),(3,4,"#51ded0"),(1,2,"#edffce")]:
                oval(d,x+4,y,rx,ry,c)
    compass(d,rnd,72,53,34,.81,True)
    d.surface.save(OUT/"bridge.png")


def yard(d, rnd, start_y, rows):
    for j, (left, right) in enumerate(rows):
        x, y = left*16, start_y+j*16
        end = right*16
        following = rows[j+1] if j+1<len(rows) else (0,0)
        while x < end:
            width = min(end-x,rnd.choice([16,32,32,32,48]))
            if not following[0]*16<=x<following[1]*16:
                tile(d,rnd,x,y+9,width,10,BUTTRESS)
                d.line((x,y+18,x+width-1,y+18),"#46373b")
                d.rectangle((x,y+19,x+width-1,y+22),"#35223460")
            tile(d,rnd,x,y,width,16,CHALK)
            x += width
        for x in [left*16-8,end]:
            tile(d,rnd,x,y,8,16,SLATE)


def conduit(d, points):
    for w, tone in [(10,"#87674c"),(8,"#edc077"),(6,"#33474c"),(3,"#549487"),(1,"#9fc4a0")]:
        d.line(points, tone, w, joint="curve")
    for x,y in points[1:-1]:
        oval(d,x,y,7,6,GOLD[2],GOLD[0])
        oval(d,x,y,5,4,"#eec273","#ffdfa5")
        oval(d,x,y,3,3,"#509a8b","#345057")


def courts():
    d, rnd = Canvas(832,704), Random(287)
    for x,y,dx,dy,count in [(42,213,18,-3,12),(603,169,19,4,9),(66,601,16,-7,9),(596,555,19,3,9)]:
        for i in range(count):
            for j in range(3):
                if rnd.randrange(5):
                    a, b = x+i*dx+rnd.randrange(4), y+i*dy+j*13+rnd.randrange(4)
                    tile(d,rnd,a,b,15,11,CHALK if rnd.randrange(3) else SLATE)
    yard(d,rnd,64,[(21,31),(18,34),(16,36),(14,38),(12,40),(11,41),(11,41),
                   (11,41),(12,40),(13,39),(15,37),(17,35),(20,32),(22,30)])
    causeway(d,rnd,368,210,96,5)
    compass(d,rnd,416,169,182,.55,True)
    stairs(d,rnd,368,261,96,3)
    yard(d,rnd,384,[(22,30),(20,32),(19,33),(17,35),(11,40),(10,42),(9,43),
                    (9,43),(9,43),(10,42),(13,40),(16,38),(18,35),(20,32),(22,30)])
    causeway(d,rnd,368,382,96,4)
    stairs(d,rnd,368,395,96,3)
    causeway(d,rnd,368,608,96,6)
    stairs(d,rnd,368,619,96,4)
    for sign in (-1,1):
        def point(a,b):
            return 416+sign*a,b
        conduit(d,[point(128,484),point(128,455),point(77,411),point(77,385)])
        conduit(d,[point(128,501),point(78,501),point(50,478),point(0,478)])
        conduit(d,[point(128,508),point(128,549),point(78,586),point(59,586),point(59,617)])
        compass(d,rnd,416+sign*127,491,59,.68)
    compass(d,rnd,416,509,62,.69)
    for x in (202,649):
        compass(d,rnd,x,498,44,.64)
    details(d,rnd)
    d.surface.save(OUT/"court.png")



def sails():
    d = Canvas(186,186)
    for i in range(4):
        def rot(u,v):
            for _ in range(i):
                u,v = -v,u
            return 92+u,92+v

        def shape(points,color,stroke=None):
            d.polygon([rot(*p) for p in points],color,stroke)

        def line(x,y,a,b,c,width=1):
            d.line([rot(x,y),rot(a,b)],c,width)

        shape([(12,-2),(89,-2),(87,15),(81,21),(51,18),(25,13)],"#7a4032",INK)
        shape([(23,0),(85,0),(84,14),(80,18),(53,16),(25,11)],"#ffc475","#b56439")
        shape([(24,1),(83,1),(79,16),(56,13),(27,9)],"#fff0b5")
        shape([(64,0),(85,0),(84,14),(80,19),(62,17)], TEAL[2], TEAL[0])
        shape([(63,4),(84,3),(78,10),(69,12)],TEAL[3])
        shape([(51,0),(61,1),(59,16),(49,14)],TEAL[3],TEAL[1])
        line(56,3,53,14,GOLD[4],2)
        line(24,7,80,14,"#cf803b")
        for j in range(26,88,10):
            line(j,1,j-2,10+j//10,"#a85a2f")
            line(j+1,2,j-1,9+j//10,"#ffdf90")
        shape([(4,-4),(87,-4),(90,0),(6,2)],"#965533",INK)
        line(7,-3,86,-3,"#ffd87d")
        for j in (19,22,63,81):
            line(j,-4,j,1,INK,3)
            line(j,-4,j,0,GOLD[3])
    for radius,c in [(17,INK),(16,"#854533"),(15,"#ffcd76"),(13,"#ad6531"),(12,TEAL[0]),(10,TEAL[2])]:
        oval(d,92,92,radius,radius,c)
    d.polygon([(92,80),(95,89),(104,92),(95,95),(92,104),(89,95),(80,92),(89,89)],"#ffdf7d","#ac6433")
    oval(d,92,92,4,4,"#52e8d8",TEAL[0])
    oval(d,91,91,2,2,"#deffca")
    d.surface.save(OUT/"sails.png")


def sealed_gate(d):
    for x in range(381,451,7):
        d.rectangle((x,48,x+6,130),"#2b4548","#382f34")
        d.line((x+1,58,x+1,127),"#58756a")
    for y in (62,80,113,125):
        d.rectangle((380,y,452,y+4),"#93613d",INK)
        d.line((381,y+1,450,y+1),"#ecbb69")
        for x in range(391,445,8):
            d.point((x,y+2),"#ffe7af")
    for r, color in [(19,INK),(17,GOLD[3]),(15,GOLD[1]),(13,TEAL[1])]:
        oval(d,416,95,r,r,color)
    for dx,dy,c in [(9,12,"#af713a"),(7,10,"#f5cd70"),(5,8,TEAL[3]),(3,5,"#b7ecd4")]:
        d.polygon([(416,95-dy),(416+dx,95),(416,95+dy),(416-dx,95)],c)
    d.rectangle((377,130,456,133),"#765647")
    d.line((378,130,455,130),"#ffe0a4")


def details(d, rnd):
    sealed_gate(d)
    shade = Canvas(*d.surface.size)
    for x,y,w,h in [(416,137,85,16),(104,221,79,21),(733,225,80,21),(289,498,43,13),
                    (543,498,43,13),(416,519,31,11),(649,505,33,10),(204,488,33,8),
                    (211,641,32,9),(310,110,26,12),(519,110,26,12),(623,438,26,10),
                    (566,631,60,11),(184,431,28,10),(201,228,26,12),(678,625,25,8)]:
        for dr,alpha in [(0,42),(4,68),(8,96)]:
            if h > dr//2:
                oval(shade,x+5,y+4,w-dr,h-dr//2,(49,26,41,alpha))
    for x,y in [(331,405),(501,405),(293,280),(539,280),(331,632),(501,632)]:
        oval(shade,x+4,y,22,7,"#3c202d60")
    d.surface.alpha_composite(shade.surface)
    for x,y in [(173,493),(231,523),(203,561),(153,518),(251,453),(247,158),(556,120),
                (615,230),(568,552),(663,469),(633,539),(304,580),(477,615),(353,633),
                (317,446),(317,258),(544,267),(171,213),(382,105),(594,501)]:
        for _ in range(14):
            a,b = x+rnd.randint(-22,22), y+rnd.randint(-7,7)
            color = rnd.choice(["#b08249","#877448","#d9a35c","#e3b355","#9d9548","#799246"])
            d.line((a,b,a+rnd.randrange(1,4),b-1),color)
            d.point((a+1,b-1),"#ffdf88")
    for x,y,flank in [(351,278,-1),(481,278,1),(351,387,-1),(481,387,1)]:
        for dx in range(0,55,11):
            a = x+flank*dx
            tile(d,rnd,a-5,y,11,10,SLATE)
            d.line((a-2,y+4,a+2,y+4),"#edc681")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    courts()
    deck()
    sails()
