"""Dry-soil farms, the pottery yard and a timber bridge, in Godot map units."""
from math import tau, sin, cos, pi, atan
from pathlib import Path
import sys
from random import Random
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Sculpt, ORIGIN, UP, Vector, rx, ry, rz, scale_tint, begin, export, uv
from materials import ADOBE, BRICK, CEDAR, CLOTH, COAT, GLAZE, HIDE, MOSAIC, RUG, STEEL, STONE
from steppe import BRASS, ROPE, chest, vessel, cloth_shell
from towns import GRADES, awning, house, opening

ROWS = (-4.16,.032,4.224)
LANES = (.647,3.011)
STRIPS = ("e6b756","abb547","d9a547","c9b954","90a144","ecc568")


def kiln(m,x,z,level,yaw,scale):
    n=(32,18,10)[level]
    with m.local((x,0,z),scale,ry(yaw)):
        shape=[(-.079,1.034),(.26,1.039),(.703,.95),(1.19,.916),
               (1.28,.908),(1.44,.882),(1.614,.799),(1.898,.568),
               (2.003,.405),(2.133,.359),(2.526,.289),(2.561,.348),
               (2.71,.333),(2.713,.214),(2.362,.202)]
        if level==1: shape=[shape[j] for j in [0,1,3,5,7,8,10,12,13,14]]
        if level==2: shape=[shape[j] for j in [0,4,7,9,12,13,14]]
        layers=[BRICK if y<1.28 or y>2.14 else ADOBE for y,_ in shape[1:]]
        colors=[.874 if 1.3<y<2.124 else .628 for y,_ in shape[1:]]
        colors[-1]=.24
        m.lathe(ORIGIN,shape,BRICK,.137,n,layers=layers,tones=colors,repeat=2,hard=True)
        if level!=2:
            for h,r in ((.32,1.047),(1.257,.937),(1.374,.903),(2.122,.381)):
                m.torus((0,h,0),r,.029,BRICK,.63,n,5)
            m.lathe(ORIGIN,[(2.354,.204),(2.39,.211)],HIDE,.09,12,hard=True)
            for i in range(11):
                with m.local(rotation=ry(i*tau/11)):
                    m.block((0,1.51,.856),(.134,.073,.091),CEDAR,(.19,.18,.174,0.))
        with m.local((0,0,1.016)):
            opening(m,1.037,1.085,.471,.329,.879,level,False)
            # Recessed hot wall behind ashen wood and uneven coals.
            m.block((0,.382,.073),(.646,.882,.097),CEDAR,(.214,.123,.087,.04))
            if level<2:
                rng=Random(3814)
                for i in range(18 if not level else 9):
                    x=rng.uniform(-.241,.241)
                    z=rng.uniform(.149,.25)
                    hot=rng.uniform(.47,1.)
                    m.egg((x,.121-.165*abs(x)+rng.uniform(-.038,.018),z),
                          (.062,.041,.039),HIDE,(hot,.22*hot**3,.046,.04),5,3)
                for a,b,r in [((-.249,.093,.266),(.281,.079,.238),.049),
                              ((-.258,.097,.207),(-.083,.186,.114),.051),
                              ((.077,.097,.221),(.181,.232,.114),.044)]:
                    m.pole(a,b,r,CEDAR,(.178,.121,.093,0.),7)
                    if not level:
                        bias=Vector((0.,r*.692,r*.667))
                        m.pole(Vector(a).lerp(Vector(b),.23)+bias,Vector(a).lerp(Vector(b),.87)+bias,
                               r*.104,CEDAR,(.591,.109,.064,.04),4)
                for i in [-1,1]:
                    m.pole((i*.362,.02,.263),(i*.31,.213,.323),.061,HIDE,.84,6)


def amphora(m, p, height, level, glaze=False):
    tile = GLAZE if glaze else HIDE
    with m.local(p,height):
        n=(14,8,6)[level]
        shape=[(-.01,.254),(.133,.278),(.385,.344),(.56,.359),(.704,.313),
               (.81,.154),(.947,.155),(.967,.208),(1.,.207),(1.,.122),(.711,.127)]
        if level: shape=[shape[i] for i in (0,3,5,7,9,10)]
        m.lathe(ORIGIN,shape,tile,1.,n,hard=True)
        if level==2: return
        m.torus((0,.602,0),.345,.027,CLOTH,"e6b67a",n,5)
        m.lathe(ORIGIN,[(.741,.123),(.81,.135)],HIDE,.137,n)
        for s in [-1.,1.]:
            m.pipe([(.141*s,.938,0),(.32*s,.979,0),(.421*s,.879,0),
                    (.413*s,.752,0),(.344*s,.589,0)],.039,tile,.992,6)


CLAY=[(-.01,.254),(.133,.278),(.385,.344),(.56,.359),(.704,.313),
      (.81,.154),(.947,.155),(.967,.187),(1.,.187),(1.,.13),(.711,.127)]


def clay_radius(h):
    for (a,x),(b,z) in zip(CLAY,CLAY[1:]):
        if a<=h<=b:
            return .536*(x+(z-x)*(h-a)/(b-a))
    raise ValueError(h)


def turntable(m,level):
    n=(18,12,7)[level]
    m.lathe(ORIGIN,[(-.044,.348),(.079,.343),(.14,.075),(.576,.071),(.594,.392),(.654,.378)],
            CEDAR,.761,n,hard=True)
    with m.local((0,.641,0),.536):
        m.lathe(ORIGIN,CLAY,HIDE,"eba774",n)
        m.lathe(ORIGIN,[(.704,.125),(.719,.137)],HIDE,.116,n)
        if not level:
            for h in [.448,.491,.55,.608]:
                m.torus((0,h,0),clay_radius(h)/.536,.009,HIDE,"edac86",n,4)
    if level<2:
        for angle in (.132,2.448,3.278,4.83):
            m.egg((.305*cos(angle),.655,.305*sin(angle)),(.024,.008,.017),HIDE,.623,6,3)


def pottery(m, level):
    house(m,-2.862,-2.557,2.772,1.801,1.872,level,5,False,True,yaw=-.102)
    house(m,.129,-2.806,2.267,1.424,1.729,level,3,False,True,yaw=.119)
    house(m,2.847,-2.096,2.379,2.072,2.358,level,4,True)
    house(m,3.039,1.384,2.199,1.754,2.104,level,7,True,True,yaw=-.31)
    kiln(m,-3.226,.009,level,-.27,1.)
    kiln(m,-.466,1.289,level,.361,1.129)
    # A canvas shade covers a rack of newly fired pots.
    if level<2:
        with m.local((-3.44,1.399,2.474)):
            awning(m,ORIGIN,2.138,1.248,level,1)
            for side in [-1.,1.]:
                m.pole((side*.971,-1.456,0),(side*.971,.097,0),.047,CEDAR,.849,7)
            m.pole((-1.13,0,0),(1.13,0,0),.041,CEDAR,.77,7)
            m.block((0,-1.171,.729),(1.911,.481,.578),CEDAR,.873,.023)
        for j in range(5):
            amphora(m,(-4.189+.362*j,.49,3.209),.307+.06*((j+2)%4),level,j%2==1)
        with m.local((-1.769,0.,3.4)):
            m.block((-.003,.196,0.),(.383,.352,.39),CEDAR,.78,.027)
            m.block((0.,.408,0.),(.444,.1,.451),CEDAR,.92)
    for i in range(7):
        x,z = [(-2.046,.827),(-1.781,.25),(-1.578,-.387),(-1.034,-.504),
               (.681,-1.574),(.596,-1.),(1.232,2.227)][i]
        amphora(m,(x,0,z),.879-.089*(i%4),level,i in (1,4))
    if level<2:
        for i in range(3):
            for j in range(4-i):
                m.pole((1.41+.184*j+.092*i,.081+i*.15,2.611),
                       (1.312+.184*j+.092*i,.082+i*.15,3.791),.082,CEDAR,.79,7)
    for x in [-4.719,4.919]:
        for z in [-3.596,-2.37,-1.11]:
            m.pole((x,-.08,z),(x+.06,.65,z),.051,CEDAR,.788,6)
        for h in [.21,.457]:
            m.pole((x,h,-3.596),(x+.041,h-.036,-1.11),.048,CEDAR,1.,6)


def irrigation(m, level):
    for x in (-2.064,2.128):
        m.block((x,.087,1.817),(.261,.083,4.472),GLAZE,(.81,.753,.624,.144))
        for side in [-1,1]:
            m.block((x+side*.146,.103,1.793),(.058,.197,4.51),ADOBE,.735)
        # Check boards across the ends of the two races. The standing water
        # used to end in midair beyond the earthen banks.
        for sign in (-1,1):
            end=1.817+sign*2.233
            m.block((x,.064,end),(.359,.293,.084),CEDAR,.728,.012 if level<2 else 0.)
            if level<2:
                for side in (-1,1):
                    p=x+.138*side
                    m.pole((p,-.069,end+sign*.053),(p,.32,end+sign*.053),.039,
                           CEDAR,.815,6,end=.031)
                if not level:
                    m.block((x,.212,end),(.384,.031,.116),CEDAR,1.032,.009)
        if level<2:
            for i in range(4):
                m.block((x,.201,1.641+i*.126),(.724,.06,.118),CEDAR,.862,.02)
            for i in [-1,1]:
                m.pole((x+i*.206,.058,1.577),(x+i*.219,.337,1.576),.035,CEDAR,.932,6)
    for i,x in enumerate(ROWS):
        # A raised walking strip meets the wooden crossings at the same level.
        m.block((x,.087,1.827),(3.826,.283,.54),ADOBE,.861,.031)
        for j,z in enumerate(LANES):
            m.block((x,.014,z),(3.799,.219,1.79),ADOBE,.478+.072*((i+j)%2),.058)
            if level==2: continue
            for row in range(13):
                d=x+(row-6)*.284
                m.block((d,.124,z),(.221,.087,1.771),ADOBE,.628,.037,taper=.836)


def sheaf(m, p, scale, level):
    with m.local(p,scale):
        k=(16,10,7)[level]
        m.lathe(ORIGIN,[(-.07,.56),(.161,.633),(.614,.384),(.691,.411),
                        (.792,.471),(1.209,.337),(1.415,.056)],COAT,"ffdca6",k,hard=True)
        if not level:
            m.torus((0,.64,0),.414,.042,CEDAR,.73,k,5)
            for i in range(14):
                with m.local(rotation=ry(tau*i/14)):
                    m.pole((0,.038,.576),(0,.566,.399),.038,COAT,"f7ce93",5,end=.017)


def well(m, x,z, level):
    with m.local((x,0,z)):
        n=(18,12,8)[level]
        m.lathe(ORIGIN,[(-.054,.655),(.529,.611),(.581,.698),(.725,.675),(.725,.423),(.016,.433)],
                BRICK,.858,n,repeat=2,closed=True,smooth=False)
        m.lathe(ORIGIN,[(.12,.446),(.234,.438)],GLAZE,.562,n)
        if level==2: return
        for s in [-1.,1.]:
            m.pole((s*.576,.48,0),(s*.574,1.831,0),.062,CEDAR,.859,7)
        m.pole((-.717,1.494,0),(.822,1.494,0),.076,CEDAR,.724,9)
        m.pole((-.136,1.494,0),(.157,1.494,0),.116,CLOTH,ROPE,11)
        m.pole((.077,1.494,.109),(.048,.403,.12),.017,CLOTH,ROPE,6)
        vessel(m,.645,.523,.173,.528,level)


def farm(m,level):
    irrigation(m,level)
    house(m,-2.923,-2.579,2.584,1.765,1.977,level,3,True,False,yaw=-.061)
    house(m,-.158,-2.726,2.224,1.384,1.72,level,4,False,True,yaw=.094)
    house(m,2.446,-2.341,2.159,2.028,2.211,level,5,False,True,yaw=.113)
    well(m,4.288,-1.507,level)
    for x,z,k in [(-5.345,-1.385,.98),(-4.49,-.966,.698),(-5.736,-2.68,.817)]:
        sheaf(m,(x,0,z),k,level)
    if level<2:
        chest(m,-.183,-1.049,.124,level)
        vessel(m,.85,-.753,.243,.564,level)
        for i in range(10):
            x=-5.759+i*.94
            m.pole((x,-.054,-3.985),(x+.033,.628,-3.98),.048,CEDAR,.913,6)
            if i:
                for h in [.196,.391]:
                    m.pole((x-.94,h,-3.985),(x,h+.053,-3.98),.032,CEDAR,.821,6)


def cereal_strip(m, axis, points, widths, tint, mark):
    # Vertex alpha separates the stem, leaves and head in a single material.
    # For the head, encode offsets from the neck so that all grains grow out
    # of the right stem. The alpha interval also retains its plot colour.
    def pigment(v):
        if mark>.48:
            return (*tint[:3],mark)
        offset=tuple(.5+q*1.718 for q in (v-points[0]))
        assert all(0.<=q<=1. for q in offset)
        return (*offset,.064+.372*tint[0])
    prev=None
    for i,(p,w) in enumerate(zip(points,widths)):
        s=axis.cross(UP).normalized()*w
        height=i/(len(points)-1)
        edge=[(m.point(v),uv(CLOTH,j,height),pigment(v)) for j,v in enumerate((p-s,p+s))]
        if prev:
            ids,coords,colors=zip(prev[0],prev[1],edge[1],edge[0])
            m.face(ids,coords,1.,True)
            m.palette[-4:]=colors
        prev=edge


def wheat(m,level):
    # Six irrigated beds. Each tussock sends up two different tillers at the
    # nearest scale. Merge them into wider, crossed culms as the camera rises.
    rng=Random(14691)
    rnd=rng.uniform
    count=(14,9,4)[level]
    each=1 if level else 2
    width=(1.,2.78,5.154)[level]
    for i,px in enumerate(ROWS):
        for j,pz in enumerate(LANES):
            gold=STRIPS[2*i+j]
            for row in range(13):
                for n in range(count):
                    x=px+(row-6)*.284+rnd(-.039,.039)
                    z=pz+((n+.5)/count-.5)*1.714+rnd(-.031,.031)
                    turn=rnd(0.,tau)
                    for t in range(each):
                        theta=turn+t*2.37
                        arm=Vector((cos(theta),0.,sin(theta)))
                        side=arm.cross(UP)
                        foot=Vector((x,.103,z))+arm*.023
                        h=(.957 if (2*i+j)%3 else 1.084)*rnd(.371,.582)*(1.-.11*t)
                        h*=1.+.051*sin(.831*row+1.383*n)
                        top=foot+UP*h+arm*rnd(.027,.11)
                        tint=scale_tint(gold,rnd(.728,1.049))
                        culm=.0119*width
                        for axis in (arm,side):
                            cereal_strip(m,axis,[foot,top],[1.53*culm,culm*.65],tint,1.)
                        for s in (-1,1):
                            spread=arm*s+side*rnd(-.769,.769)
                            start=foot.lerp(top,.274+.087*s)
                            knee=start+UP*h*rnd(.236,.366)+spread*rnd(.031,.087)
                            tip=knee+UP*h*rnd(-.139,.181)+spread*rnd(.047,.116)
                            w=.032*width
                            cereal_strip(m,spread,[start,knee,tip],[w*.51,w,.002],
                                         scale_tint(tint,.84),.68)
                        # Paired ridges and a pale tapered awn keep each ear
                        # distinct from the longer, supple flag leaves.
                        lean=arm*rnd(.024,.071)+UP*h*rnd(.226,.32)
                        for axis in ((arm,side) if level<2 else (arm,)):
                            cereal_strip(m,axis,[top,top+lean*.524,top+lean],
                                         [.008*width,.023*width,.002],tint,.29)


def timber_bridge(m,level):
    # Identical longitudinal curve to the one under a marching army.
    rng=Random(341)
    def road(x): return 1.256-.031*x*x
    count=(39,29,15)[level]
    step=9.438/count
    for i in range(count):
        x=step*(i-(count-1)*.5)
        m.block((x,road(x)-.074,0),(step-.009,.147,rng.uniform(2.37,2.488)),CEDAR,
                rng.uniform(.7,.991),.017 if not level else 0.,rotation=rz(atan(-.062*x)))
        if level==0:
            for s in [-1,1]:
                m.egg((x,road(x)-.001,s*.819),(.022,.014,.022),STEEL,.47,6,3)
                if i%3==0:
                    with m.local((x,road(x)-.077,s*1.166),rotation=rz(atan(-.062*x))):
                        m.block((0,0,0),(.221,.141,.128),HIDE,.894,.017)
    for side in [-1.,1.]:
        z=1.055*side
        n=(11,8,5)[level]
        for i in range(-4,5):
            y=road(i)
            m.pole((i,-1.226,z),(i,y+.786,z),.107,CEDAR,.647,n,end=.082)
            if level!=2:
                m.pole((i,y+.722,z),(i,y+.846,z),.096,HIDE,.959,n)
                m.pole((i,y+.839,z),(i,y+.903,z),.117,CEDAR,1.,n,end=.053)
                for t in [.526,-.202]:
                    m.pole((i,y+t-.061,z),(i,y+t+.041,z),.117,CLOTH,ROPE,n)
                if level==0:
                    for j in range(3):
                        m.torus((i,y+.446+j*.045,z),.12,.021,CLOTH,ROPE,9,4)
            if i<4:
                a,b=road(i),road(i+1)
                m.rod((i,a-.214,z),(i+1,b-.214,z),.148,.197,CEDAR,.613)
                m.pole((i,a+.589,z),(i+1,b+.589,z),.052,CEDAR,.843,7)
                if level<2:
                    m.pipe([(i,a+.359,z),(i+.5,(a+b)*.5+.269,z),(i+1,b+.359,z)],
                           .026,CLOTH,"cbab74",5)
                    if abs(i+.5)<3.5:
                        m.rod((i,a-.862,z+.044*side),(i+1,b-.219,z+.044*side),
                              .145,.125,CEDAR,.72)
                        m.rod((i,a-.219,z-.023*side),(i+1,b-.85,z-.023*side),
                              .145,.12,CEDAR,.751)
            if not level and side>0. and i%2==0:
                m.pole((i,y-.39,-1.337),(i,y-.39,1.337),.143,CEDAR,.882,8)
        for s in [-1.,1.]:
            base=(4.61*side,.46,s*1.35)
            with m.local(base):
                m.block((0.,-.15,0.),(.63,1.393,.633),STONE,.893,.05,taper=.89)
                m.block((0.,.571,0.),(.729,.207,.717),BRICK,.97,.038)
                m.block((0.,.705,0.),(.636,.137,.634),ADOBE,1.,.031)
                if s<0:
                    m.pole((0,.63,0),(0,3.515,0),.052,CEDAR,.831,n,end=.041)
                    m.lathe(ORIGIN,[(3.4,.091),(3.481,.084),(3.573,.117),(3.746,.01)],STEEL,BRASS,n)
                    if level<2:
                        for h in (1.,2.32,3.399):
                            m.torus((0,h,0),.061,.021,HIDE,1.,9,4)


def author():
    mat=begin()
    for level,grade in enumerate(GRADES):
        for name,fn,limits in [
                ("Pottery",pottery,(41800,15000,6400)),("Farm",farm,(34000,12500,5200)),
                ("Wheel",turntable,(1950,890,540)),("Wheat",wheat,(49000,17000,6100)),("Bridge",timber_bridge,(24000,10000,3800))]:
            m=Sculpt()
            fn(m,level)
            m.finish(name+grade,limits[level],mat,sheets_from=0 if name=="Wheat" else None)
    export("villages")


if __name__=="__main__":
    author()
