"""Scree and river cobbles. Cross-sections follow chipped bedding planes."""
from pathlib import Path
from random import Random
from math import sin, cos, tau
import sys

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
from atelier import Sculpt, Vector, begin, export, scale_tint, ry
from materials import STONE


def rock(m,level,p,k,seed,yaw,pebble):
    rnd=Random(seed).uniform
    width=rnd(.684,.897)
    depth=rnd(.436,.743)
    height=rnd(.422,.613) if pebble else rnd(.673,1.064)
    hue=rnd(.749,1.)
    tone=scale_tint((.87,.896,.978) if pebble else (.986,.915,.879),hue)
    # An oblique fissure and an offset shoulder give the unweathered outcrop
    # a flatter broken face than the rounded stones in the shallows.
    n=(11,7,5)[level] if pebble else (14,8,5)[level]
    dx,dz=rnd(-.251,.196),rnd(-.141,.224)
    sx,sz=rnd(-.164,.222),rnd(-.134,.124)
    angles=[(i+rnd(-.217,.22))*tau/n for i in range(n)]
    rings=[]
    tones=[]
    profile=[(-.72,.58),(-.211,.94),(.14,1.),(.49,.926),(.81,.662),(.952,.37),(1.,.18)]
    if not pebble:
        profile=[(-.643,.747),(-.06,.917),(.149,1.),(.28,.898),(.64,.942),
                 (.724,.867),(.912,.762),(.994,.567),(1.,.281)]
    if level==1:
        profile=[profile[0],profile[2],profile[-3],profile[-1]]
    if level==2:
        profile=[profile[0],profile[2],profile[-2]]
    with m.local(p,k,ry(yaw)):
        for i,(y,r) in enumerate(profile):
            ring=[]
            for a in angles:
                bump=1.+.092*cos(3.*a+seed)-.123*sin(2.*a-seed)+.052*sin(5.*a)+rnd(-.062,.062)
                x,z=bump*r*sin(a),bump*r*cos(a)
                if not pebble:
                    x=min(.777,x)
                    z=max(-.802,z)
                rise=sx*x+sz*z
                ring.append(Vector(((x+dx*y)*width,(y+rise+rnd(-.039,.039))*height,(z+dz*y)*depth)))
            rings.append(ring)
            tones.append(scale_tint(tone,min(1.,.73+max(-.351,y)*.31)))
        m.skin(rings,STONE,tones=tones,grade=True,smooth=pebble or level==0,
               hard=not pebble,heights=[(h-profile[0][0])/(profile[-1][0]-profile[0][0]) for h,r in profile])


def author():
    mat=begin()
    for level,grade in enumerate(("Near","Village","Far")):
        for smooth,name in enumerate(["Crag","Pebble"]):
            m=Sculpt()
            pieces=[((0.,0.,0.),1.,19,.2),((.64,-.041,.263),.581,58,1.31),
                    ((.418,-.012,-.397),.424,7,-.312),((-.636,.03,-.166),.364,16,-1.306)]
            if smooth:
                pieces=[((.08,0.,0.),.896,316,-.236),((-.508,.027,.269),.493,16,1.231)]
            for j,(p,k,seed,yaw) in enumerate(pieces):
                if level==2 and j>0: break
                rock(m,level,p,k,seed,yaw,bool(smooth))
            m.finish(name+grade,(1080,272,36)[level],mat)
    export("outcrops")


if __name__=="__main__": author()
