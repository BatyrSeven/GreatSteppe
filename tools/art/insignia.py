"""Twenty-four small reliefs for the campaign map. Render one six by four die.

Every city recalls a roofline in towns.py. Clear negative space matters more
than tiny patterns here. Wide gutters isolate the tiles in lower mip levels.
"""
from pathlib import Path
import sys
import argparse
from math import sin, cos, tau
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from mint import (paths, shape, bead, disk, pigment, render, GOLD, PALE,
                  EDGE, JADE, RED, PITCH, LAKE, BASE, light)

BONE=pigment('Carved ivory',(.944,.796,.541),.19,.459,.105)
TILE=pigment('Tile',(.009,.346,.523),.39,.37,.155)
WALL=pigment('Fired clay',(.86,.363,.117),.226,.476,.162)
WOOL=pigment('Undyed wool',(1,.915,.794),.058,.554,.155)
VERMILION=pigment('Madder',(.689,.062,.021),.222,.411,.167)
INDIGO=pigment('Indigo',(.012,.069,.19),.175,.314,.163)
STEEL=pigment('Hammered steel',(.52,.63,.699),.71,.392,.316)
BRIGHT=pigment('Spring grass',(.237,.471,.072),.104,.427,.12)
JET=pigment('Carved jet',(.002,.007,.01),.013,.534,.139)


class Stamp:
    def __init__(self,n):
        self.x=(n%6-2.5)*120
        self.y=(n//6+.5)*120
        self.label='No.%02d'%n

    def local(self,shape):
        return [(self.x+x,self.y+y) for x,y in shape]

    def stamp(self,outline,tint,z,edge=.52):
        if isinstance(outline,str):
            outline=list(paths(outline))
        shape(self.label,[self.local(p) for p in outline],tint,z,.35,edge)

    def cord(self,line,tint,z,w=1.2):
        shape(self.label,[self.local(p) for p in paths(line)],tint,z,edge=w,stroke=True)

    def knob(self,x,y,z,r,tint):
        bead(self.x+x,self.y+y,z,r,tint)

    def round(self,x,y,r,tint,z):
        self.stamp([disk(x,y,r,56)],tint,z,.461)

    def block(self,x,y,w,h,tint,z):
        self.stamp([[(x,y),(x+w,y),(x+w,y+h),(x,y+h)]],tint,z,.38)


def dome(t,x,y,r,col,z):
    peak=y-1.44*r
    t.block(x-r*.85,y,r*1.70,23,BONE,z)
    t.stamp(f'''M {x-r} {y}
      C {x-r*1.34} {y-r*.66} {x-r*.42} {y-r*.88} {x} {peak}
      C {x+r*.42} {y-r*.88} {x+r*1.34} {y-r*.66} {x+r} {y}''',col,z+1.4,.67)
    t.cord(f'M {x} {peak+2} Q {x-r*.79} {peak+r*.91} {x-r*.56} {y-2}',PALE,z+2.36,.86)
    t.block(x-r-1,y-2,2*r+2,4,GOLD,z+2.3)
    t.knob(x,peak-1.13,z+1.17,2.05,PALE)


def spire(t,x,bottom,top,z):
    t.stamp([[(x-6,bottom),(x-4,top),(x+4,top),(x+6,bottom)]],WALL,z)
    t.block(x-3,top,3,bottom-top-1,BONE,z+1.2)
    t.block(x-6,top+7,12,3,TILE,z+1.4)
    t.block(x-7,top,14,5,GOLD,z+1.6)
    t.stamp([[(x-6,top),(x-6,top-3),(x,top-9),(x+6,top-3),(x+6,top)]],JADE,z+1.45)
    t.knob(x,top-9,z+1.8,1.57,PALE)


def palace(t,x,top,wide,dye,z):
    t.block(x-wide,top,wide*2,16-top,GOLD,z)
    t.block(x-wide+2,top+2,wide*2-4,13-top,dye,z+1.16)
    t.block(x-wide+4,top+5,wide*2-8,9-top,BONE,z+2.3)
    t.stamp(f'M {x-6} 15 {x-6} {top+14} Q {x-6} {top+10} {x} {top+7} Q {x+6} {top+10} {x+6} {top+14} {x+6} 15',PITCH,z+3.6)


def fort(t,n):
    # The small models keep the skyline of their individual urban courts.
    if n==0:
        spire(t,-31,12,-21,0)
        spire(t,31,12,-21,0)
        dome(t,0,-5,19.8,TILE,1)
    elif n==1:
        dome(t,-15,-7,16,TILE,0)
        dome(t,16,-4,12.8,JADE,1)
        t.cord('M -39 1 -29 -7 -1 0 21 -2 39 2'.replace('L ',''),VERMILION,3.,1.8)
    elif n==2:
        palace(t,-10,-27,20,INDIGO,0)
        dome(t,22,-4,12,LAKE,.5)
        t.block(-32,-30,44,3.2,TILE,3.)
        t.knob(-9,-34,2.5,3.3,GOLD)
    elif n==3:
        spire(t,-31,15,-29,1)
        spire(t,31,15,-29,1)
        palace(t,0,-13,17,TILE,0)
    elif n==4:
        dome(t,-21,-2,13,TILE,.5)
        dome(t,24,-2,11.3,VERMILION,.5)
        spire(t,3,12,-31,1.57)
    else:
        spire(t,33,13,-14,.5)
        palace(t,9,-19,12,RED,0)
        dome(t,-19,-10,13.67,JADE,1.)
    # Buttressed enclosure, gilt roof of the walls and a full-height portal.
    t.stamp("M -44 2 -16 7 16 7 44 2 44 25 12 36 -12 36 -44 25",WALL,5.)
    t.stamp("M -42 7 -13 11 -13 31 -42 23",BONE,6.2)
    t.cord("M 14 14 43 8 M -43 7 -14 13",GOLD,6.7,2.18)
    for a in (-1,1):
        for i in range(4):
            x=(19+i*7)*a
            t.block(x-2,3.7-i*1.26,4.1,6,PALE,7.)
        x=40*a
        t.block(x-4,1,8,25,GOLD,7.4)
        t.block(x-6,-2,12,7,BONE,8.5)
    t.block(-15,-3,30,40,GOLD,7.)
    t.block(-12,0,24,36,TILE if n!=4 else LAKE,8.3)
    t.stamp('M -9 38 -9 19 Q -9 13 0 8 Q 9 13 9 19 9 38',JET,9.45)
    t.cord('M -10 37 -10 18 Q -10 11 0 6 Q 10 11 10 18 10 37',BONE,11.,1.31)


def yurt(t,n):
    if not n:
        t.cord("M 14 7 14 -39",GOLD,-.4,1.93)
        t.stamp("M 14 -38 C 24 -45 29 -31 45 -38 Q 43 -24 45 -18 C 32 -12 24 -23 14 -19",JADE,.88)
        t.knob(27,-29,2,3.7,PALE)
    t.stamp("M -41 1 C -29 -21 -13 -13 -11 -26 -10 -31 10 -31 11 -26 C 13 -13 29 -21 41 1",WOOL,1.2)
    t.stamp("M -44 -1 Q 0 -12 44 -1 40 28 Q 0 42 -40 28",BONE,2.45)
    t.cord("M -10 -25 Q -18 -13 -24 -5 M 10 -25 Q 18 -13 24 -5 M 0 -25 0 -6",GOLD,2.15,1.23)
    for path in ["M -43 1 Q 0 -8 43 1","M -39 25 Q 0 37 39 25"]:
        t.cord(path,LAKE if not n else RED,3.72,3.3)
    t.stamp("M -11 36 -11 4 11 4 11 36",BASE,4.5)
    t.stamp("M -7 36 -7 10 7 10 7 36",JET,5.9)
    t.cord("M -11 34 -11 5 11 5 11 34",GOLD,6.8,2)
    for side in (-1,1):
        x=25*side
        t.stamp([[(x-7,13),(x,6),(x+7,13),(x,20)]],VERMILION if not n else WALL,4.15)
        t.knob(x,13,5.5,2.5,PALE)


def sheaf(t):
    t.cord("M -13 39 Q 3 -14 23 -32 M -11 35 Q -10 10 -33 -20",GOLD,0.,2.6)
    for i in range(4):
        for s in (-1,1):
            x=-1+i*7.7
            y=16-i*14.
            petal=[]
            for j in range(34):
                a=tau*j/34
                u=sin(a)*5.07
                v=-cos(a)*12.8-12.8
                dx,dy=(.941,.339) if s>0 else (-.382,.924)
                petal.append((x+dy*u-dx*v,y+dy*v+dx*u))
            t.stamp([petal],GOLD if s>0 else PALE,i+1+(.93 if s==1 else 0),.64)
    t.stamp("M -13 31 Q -1 2 35 13 Q 6 19 -9 36 M -19 29 Q -41 18 -39 -15 Q -14 8 -19 29",BRIGHT,4.)
    t.cord("M -22 24 1 32 M -23 29 -1 37",VERMILION,6,2.73)


def craft(t):
    t.cord("M -23 15 C -55 -31 -23 -32 0 -8 M 23 15 C 55 -31 23 -32 0 -8",GOLD,1.,3.61)
    t.stamp("""M -19 -36 19 -36 19 -30 11 -25 13 -18 C 45 -7 32 14 16 31
        19 37 -19 37 -16 31 C -32 14 -45 -7 -13 -18 -11 -25 -19 -30""",TILE,3.2,1.25)
    t.block(-20,-39,40,8,GOLD,4.5)
    t.block(-16,31,32,6,GOLD,4.45)
    t.cord("M -26 -8 Q 0 -1 26 -8 M -26 12 Q 0 19 26 12",PALE,5,2.47)
    t.cord("M -28 8 -16 -2 0 13 16 -2 28 8",GOLD,5.33,1.9)
    t.knob(0,4,5.2,3.37,JADE)


def camel(t):
    t.stamp("""M -46 -23 Q -42 -37 -27 -33 -23 -41 -18 -36
        C -22 -17 -19 1 -10 -9 C -4 -21 -1 -32 9 -25
        Q 19 -15 21 -21 C 33 -41 40 -14 40 -3
        Q 38 22 45 33 31 33 24 11 14 14 -1 14 -7 34 -20 34
        -14 14 Q -29 12 -32 -17 -44 -16""",GOLD,1)
    t.cord('M 38 -8 Q 47 -3 45 9',GOLD,2,1.59)
    t.stamp("M -7 -19 27 -19 27 6 11 16 -7 6",VERMILION,2.3)
    t.block(-10,-23,41,7,PALE,3.5)
    t.cord("M -5 5 11 13 26 5 M -41 -24 -26 -20 Q -24 -9 -3 -9",BONE,4,1.87)
    t.knob(11,-4,4,5,PALE)
    t.knob(-32,-27,3,2.39,JET)


def bridge(t):
    t.stamp("""M -45 24 -45 1 Q 0 -27 45 1 45 24 25 24
        C 24 -6 -24 -6 -25 24""",BONE,2.)
    t.cord("M -45 1 Q 0 -27 45 1 M -44 -14 Q 0 -41 44 -14",GOLD,4.,2.7)
    for x,y in [(-40,0),(-23,-8),(0,-11),(23,-8),(40,0)]:
        t.block(x-2.5,y-22,5,24,GOLD,5.)
    waves(t,21,2)


def waves(t,y,count):
    for i in range(count):
        t.cord(f"M -40 {y} Q -30 {y-9} -20 {y} Q -10 {y+9} 0 {y} Q 10 {y-9} 20 {y} Q 30 {y+9} 40 {y}",JADE if i%2 else TILE,8.,3.)
        y+=12


def stallion(t):
    t.stamp("""M -40 32 Q -30 20 -20 11 Q -32 12 -39 9
     C -25 4 -36 -29 1 -31 Q 20 -31 26 -11 25 30 -6 41""",RED,0.)
    t.stamp("""M -32 35 Q 5 11 -7 -16 -14 -41 Q -4 -39 2 -32
     13 -42 13 -27 25 -22 28 -13 45 5 Q 45 12 37 20
     10 10 Q 9 29 23 34 Q -3 45 -32 35""",PALE,1.45,.84)
    t.cord("M -4 -25 Q -21 -17 -22 -7 Q -22 3 -31 3",WALL,2.,2.43)
    t.cord("M 30 17 Q 26 3 39 -1 M 1 -28 Q 5 4 12 12 M 7 7 30 14",BASE,3.5,2.54)
    t.knob(20,-11,3.7,3.05,JET)
    t.knob(9,6,4.3,4.25,RED)
    t.knob(36,7,4.3,1.84,JET)
    t.cord("M -15 27 Q 0 30 15 25",GOLD,3.14,1.7)


def helmet(t):
    t.stamp("""M -26 4 Q -26 -14 -7 -28 0 -41 7 -28
        Q 26 -14 26 4 34 25 11 37 6 24 0 33 -6 24 -11 37 -34 25""",STEEL,1,.82)
    t.stamp("M -20 4 20 4 12 19 0 25 -12 19",JET,2.45)
    t.cord("M -30 3 Q 0 -5 30 3 M 0 -29 0 20 M -27 23 -15 30 M 27 23 15 30",GOLD,4.2,3.74)
    t.knob(0,-1,6,4.56,RED)
    t.cord("M -16 -7 Q -13 -17 -6 -19 M 16 -7 Q 13 -17 6 -19",PALE,2.66,2.38)
    t.stamp("M -5 -31 C -4 -48 -25 -36 -33 -20 Q -20 -29 -5 -26",VERMILION,.75)


def shield(t):
    t.cord("M -38 38 28 -28 M -29 -24 34 36",GOLD,1.,3.25)
    t.stamp("M -42 -42 -21 -31 -32 -21 M 40 -42 24 -32 18 -19 33 -25",WOOL,1.8)
    t.round(0,1,30,GOLD,3.1)
    t.round(0,1,25,VERMILION,4.29)
    t.round(0,1,13,LAKE,5.45)
    for j in range(8):
        a=(j+.5)*tau/8
        t.knob(19*cos(a),1+19*sin(a),5.16,2.4,PALE)
    t.knob(0,1,6.1,9.61,PALE)


def wagon(t):
    t.stamp("M -31 7 Q -38 -32 -7 -32 15 -32 Q 38 -32 36 7",WOOL,1,.88)
    t.stamp("M 3 5 Q 1 -23 17 -23 Q 31 -23 30 5",BASE,2.3)
    t.cord("M -14 -32 Q -23 -23 -21 1 M 4 -32 Q -10 -20 -5 1",RED,3.4,2.5)
    t.block(-44,3,87,10,GOLD,4.)
    t.block(-30,11,61,9,WALL,4.)
    for x in [-22,24]:
        t.round(x,22,15,BASE,5.3)
        t.round(x,22,13,GOLD,6.6)
        t.round(x,22,9,PITCH,7.78)
        t.knob(x,22,8.63,5.46,PALE)


def banner(t):
    t.cord("M -19 -32 -19 40",GOLD,1.,3.5)
    t.knob(-19,-38,1.,5.4,PALE)
    t.stamp("M -14 -27 C 1 -37 23 -13 44 -28 Q 32 -13 39 10 Q 19 16 -14 8",JADE,2.5,.87)
    t.stamp("M -26 -24 Q -29 -7 -46 4 Q -36 14 -26 2",VERMILION,1.)
    t.cord("M -15 -27 C 1 -37 23 -13 44 -28 M -14 7 Q 15 15 39 10",GOLD,4,1.83)
    t.stamp("M -6 -10 7 -21 21 -10 7 2",PALE,4.7)
    t.knob(7,-10,6,4.38,RED)


def pass_crest(t):
    t.stamp("M -45 21 -17 -35 8 21 M -3 21 19 -26 45 21",BONE,1.)
    t.stamp("M -17 -33 -2 8 8 21 -20 21 M 19 -23 17 21 42 21",WALL,2.4)
    t.stamp("M -33 -2 -17 -35 -1 0 -14 -7 -17 -2 -20 -7 M 6 3 19 -26 33 0 22 -5 19 1 15 -4",WOOL,3.8)
    t.cord("M -37 32 Q 0 12 36 30",BRIGHT,4.,2.89)


def coins(t):
    for i in range(4):
        y=20-12*i
        t.stamp([[(-21+22*cos(j*tau/44),y+9*sin(j*tau/44)) for j in range(44)]],EDGE,2*i)
        t.stamp([[(-21+22*cos(j*tau/44),y-3+8*sin(j*tau/44)) for j in range(44)]],GOLD,2*i+1)
    t.round(13,8,30,EDGE,8)
    t.round(16,7,29,PALE,9.35)
    t.round(16,7,23,GOLD,10.56)
    t.stamp("M 2 7 16 -7 30 7 16 21",EDGE,11.8)
    t.knob(16,7,12.93,6.31,PALE)


def families(t):
    for i,x in enumerate([-24,24,0]):
        y=-21 if i==2 else -13
        z=4*i
        r=15 if i==2 else 12
        t.round(x,y,r,WALL if i<2 else BONE,z+1.4)
        t.stamp(f"""M {x-20} 29 Q {x-21} {y+16} {x} {y+16} Q {x+21} {y+16} {x+20} 29
            Q {x} 38 {x-20} 29""",GOLD if i==2 else LAKE if i==0 else VERMILION,z+2.41)
        t.cord(f"M {x-7} {y+21} {x} {y+29} {x+7} {y+21}",PALE,z+3.48,1.85)


def ox(t):
    t.stamp("""M -19 -5 Q -47 -5 -45 -39 Q -36 -21 -11 -24
        11 -24 Q 36 -21 45 -39 Q 47 -5 19 -5""",BONE,1.)
    t.stamp("""M -22 -21 Q 0 -30 22 -21 20 -8 39 -9 Q 30 4 18 6
        13 28 Q 0 43 -13 28 -18 6 Q -30 4 -39 -9 -20 -8""",GOLD,2.52)
    t.stamp("M -8 -24 8 -24 3 7 -3 7",PALE,3.85)
    for side in (-1,1):
        t.knob(side*12,1,4.25,3.26,JET)
    t.stamp("M -14 17 Q 0 10 14 17 Q 25 39 0 39 Q -25 39 -14 17",WALL,4.36)
    for side in (-1,1): t.knob(side*8,24,5.52,3.17,BASE)


def weapons(t):
    for flip in [-1,1]:
        t.stamp([[(flip*x,y) for x,y in [(14,20),(-20,-11),(-39,-40),(-18,-32),(24,12)]]],STEEL,3+flip*2)
        t.cord(f'M {-26*flip} -28 {37*flip} 34',PALE,3.9+flip*2,1.8)
        t.cord(f'M {5*flip} 30 {32*flip} 4 M {19*flip} 17 {38*flip} 36',GOLD,5.+flip*2,3.74)
        t.knob(19*flip,17,7.+flip*2,4.,RED)


def crown(t):
    t.stamp("M -39 -23 -17 -4 0 -34 17 -4 39 -23 27 29 -27 29",GOLD,1,.87)
    t.stamp("M -30 10 30 10 29 25 -29 25",RED,2.4)
    t.cord("M -28 28 28 28 M -32 9 32 9",PALE,3.61,2.27)
    for x in [-38,0,38]: t.knob(x,-34 if x==0 else -23,2.,4.45,PALE)
    t.knob(0,6,4,10,PALE)
    t.knob(0,6,8,7,JADE)


def ford(t):
    waves(t,5,3)
    for i,(x,y) in enumerate([(-28,-7),(6,-18),(28,-7)]):
        t.stamp([[(x+13*cos(j*tau/32),y+9*sin(j*tau/32)) for j in range(32)]],GOLD if not i else BONE,2.+i)


def lighting(aim):
    # Broad and distant boxes give every row the same key-to-fill ratio.
    light('Softbox',-14,25,46,28000,35,20,(1,.935,.869),aim)
    light('Window',29,-13,31,13700,25,14,(.821,.939,1),aim)
    light('Frontal',5,3,40,11500,21,22,(1,.946,.875),aim)
    light('Against edge',-12,-26,9,7750,9,21,(1,.711,.618),aim)


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument('--samples',type=int,default=48)
    parser.add_argument('--scale',type=int,default=2)
    parser.add_argument('--gpu',action='store_true')
    parser.add_argument('--preview',action='store_true')
    parser.add_argument('--out',type=Path)
    parser.add_argument('--blend',type=Path)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    for i in range(6): fort(Stamp(i),i)
    for i in [0,1]: yurt(Stamp(i+6),i)
    for i,engrave in enumerate([sheaf,craft,camel,bridge,stallion,helmet,shield,
                               wagon,banner,pass_crest,coins,families,ox,weapons,crown,ford]):
        engrave(Stamp(i+8))
    render(args,720,480,240,'insignia',lighting)
