"""Walls of the Shu valley and individual landmarks for five neighbouring seats.

Modular miniatures for an alternate history, not surveyed reconstructions.
"""
from math import pi, tau, sin, cos, ceil, hypot, atan2
from pathlib import Path
from random import Random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))
from atelier import Sculpt, Vector, ORIGIN, UP, BACK, ry, rx, rz, scale_tint, begin, export
from materials import ADOBE, BRICK, GLAZE, MOSAIC, STONE, CLOTH, GATE, CEDAR, HIDE, STEEL, RUG
from steppe import vessel, BRASS, cloth_shell

CREAM = "ffe1aa"
TEAL = "218c96"
LAPIS = "243c63"
EARTH = "956846"
UMBRA = (.31,.27,.24,0.)
VOID = (.29,.27,.24,0.)
COURTS = ("Akkala","Taraz","Sygnak","Sauran","Otyrar","Koksu")
GRADES = ("Near","Village","Far")
FRONT = 5.59
SIDE = 7.95
GATES = (-4.,0.)


def section(w, d, y, columns):
    return [(x*w,y,z*d) for x,z in
            [(-.5+i/columns,.5) for i in range(columns)]
            +[(.5,.5-i/columns) for i in range(columns)]
            +[(.5-i/columns,-.5) for i in range(columns)]
            +[(-.5,-.5+i/columns) for i in range(columns)]]


def building(m, pos, w,h,d, color=1., texture=ADOBE, factor=.945, repeats=1):
    with m.local(pos):
        loops=[section(w,d,-.09,repeats),section(w*.99,d*.99,h*.074,repeats),
               section(w*factor,d*factor,h,repeats)]
        m.skin(loops, texture, color, repeat=4*repeats, smooth=False,
               tones=[scale_tint(color,.6),color], heights=[0.,.161,1.])


def silhouette(r, h, n):
    """A lancet with vertical sides and two tangent shoulders meeting in a point."""
    k = h-r*1.14
    assert k>0.
    left=[(-r,0.)]
    for i in range(n+1):
        angle = i*pi/(2*n)
        left.append((-r*cos(angle), k+(h-k)*(.78*sin(angle)+.22*(1.-cos(angle)))))
    return left+[(-x,y) for x,y in reversed(left[:-1])]


def casing(m,inner,outer,front,back,material,color=1.,individual=False):
    contours = [[(a,b,front),(x,y,front),(x,y,back),(a,b,back)]
                for (x,y),(a,b) in zip(inner,outer,strict=True)]
    n = len(contours)-1
    m.skin(contours, material, color, repeat=4, smooth=False,
           layers=([material]*n if individual else None))


def opening(m,w,h,depth,r,rise,level,glazed=True):
    """The spandrels and trim surround a void visible from either side."""
    n = (12,6,4)[level]
    hole = silhouette(r,rise,n)
    half = [(-w*.5,0.)]
    for i in range(n+1):
        f = i/n
        half.append((-w*.5, rise-r*1.14+f*2.*(h-rise+r*1.14)) if i<=n//2
                    else (-(1.-f)*w,h))
    outline=half+[(-x,y) for x,y in reversed(half[:-1])]
    z = .5*depth
    casing(m,hole,outline,z,-z,ADOBE,.99)
    if level==2:
        casing(m,hole,silhouette(1.18*r, rise+.2*r, n), z+.033, z-.04, GLAZE if glazed else BRICK)
        return
    # Reveals and tilework are real relief even viewed almost edge on.
    casing(m,hole,silhouette(1.1*r,rise+.12*r,n),z+.048,z-.031,
           CLOTH if glazed else ADOBE,CREAM if glazed else .84)
    casing(m,silhouette(1.076*r,rise+.11*r,n),silhouette(1.202*r,rise+.246*r,n),
           z+.047,z-.01, GLAZE if glazed else BRICK, 1., True)
    if level==0:
        casing(m,silhouette(1.205*r,rise+.248*r,n),silhouette(1.24*r,rise+.29*r,n),
               z+.055,z-.006, CLOTH, "f4bb6b" if glazed else EARTH)
        for i in range(n-1):
            angle=(i+1)*pi/n
            arch = silhouette(1.055*r,rise+.074*r,n)
            x,y = arch[1+i*2]
            m.block((x,y,z+.056),(.052,.052,.031),STEEL,BRASS if glazed else .66,rotation=rz(angle))
    if not glazed: return
    band = .101*w
    for face in [-1,1]:
        for s in [-1,1]:
            x = s*w*.419
            m.block((x,h*.487,(z+.014)*face),(band,h*.949,.034),GLAZE,.93)
            if level==0:
                for i in range(9):
                    m.block((x,h*(.081+.094*i),face*(z+.036)),(band*.888,h*.094,.022),MOSAIC,1.)
                for reach in [.352,.479]:
                    m.block((s*reach*w,.487*h,face*(z+.026)),(.043,.962*h,.062),CLOTH,CREAM)
        m.block((0,h*.924,face*(z+.045)),(w*.91,h*.095,.053),GLAZE,.95)
        m.block((0,h*.853,face*(z+.052)),(w*.878,h*.025,.048),CLOTH,CREAM)
        if level==0:
            for i in range(8):
                m.block((w*(i-3.5)*.111,h*.924,face*(z+.077)),(w*.111,h*.076,.021),MOSAIC,.95)
            for x in (-1.,1.):
                m.block((x*w*.262,h*.757,face*(z+.027)),(w*.098,w*.098,.137),
                        MOSAIC,1.,rotation=rz(pi*.25))


def gateway(m, level):
    opening(m,3.54,3.967,1.21,.844,2.93,level)
    m.block((0,3.97,0),(3.677,.147,1.38),ADOBE,1.,.037 if level==0 else 0.)
    if level==0:
        m.block((0,4.056,0),(3.55,.072,1.26),BRICK,.76)
        for i in range(9):
            m.block(((i-4)*.411,4.172,0),(.248,.246,.31),ADOBE,.9,.017,taper=.83)
        for i in [-1,1]:
            m.block((1.436*i,.184,0),(.59,.42,1.463),STONE,.79,.042,taper=.954)


def leaf(m,side,level):
    # Origin is the hinge. Rounded top clears the spring of the arch.
    with m.local((-.413*side,0,0)):
        m.block((0,1.01,0),(.83,2.02,.106),GATE,.72)
        m.block((-.101*side,2.16,0),(.621,.287,.105),GATE,.79)
        m.block((-.241*side,2.41,0),(.344,.221,.105),GATE,.86)
        if level!=2:
            for edge in [-1,1]:
                m.block((.384*edge,1.,0),(.057,2.,.147),CEDAR,.49)
            for y in [.16,1.02,1.83]:
                m.block((0,y,0),(.819,.092,.164),STEEL,.37)
                if level==0:
                    for x in [-.324,0,.324]:
                        m.egg((x,y,.088),(.026,.026,.018),STEEL,BRASS,6,3)
            with m.local((-.159*side,.876,.103),rotation=rx(pi*.5)):
                m.torus(ORIGIN,.086,.019,STEEL,BRASS,12,5)


def tower(m, x,z,r,h,level,seed):
    n=(32,16,10)[level]
    local=Random(seed)
    with m.local((x,0,z)):
        profile=[(-.22,r*1.24),(.12,r*1.236),(.418,r*1.14),(h*.44,r*1.032),
                 (h-.49,r*.918),(h-.34,r*.904),(h-.27,r*.974),
                 (h-.236,r*1.021),(h-.13,r*1.033),(h-.072,r*1.017),(h,r*1.012)]
        if level:
            profile=[profile[i] for i in ([0,2,4,6,8,10] if level==1 else [0,4,8,10])]
        rings=[]
        tiles=[]
        for j,(y,radius) in enumerate(profile):
            row=[]
            for i in range(n):
                a=tau*i/n
                delta=.008*cos(3*a+seed)+.009*sin(5*a+.4*j)
                row.append(((radius+delta)*sin(a),y+.014*cos(5*a),(radius+delta)*cos(a)))
            rings.append(row)
            if j:
                tiles.append(BRICK if j==1 and not level else BRICK if y>h-.33 else ADOBE)
        m.skin(rings,ADOBE,.61,repeat=4 if not level else 2,layers=tiles,
               tones=[(.847 if j==0 else .93 if j<3 else .985) for j in range(len(tiles))],hard=True)
        if level<2:
            profile=[(h-.041,r*1.016),(h+.162,r*1.005),(h+.162,r*.736),(h-.041,r*.734)]
            m.lathe(ORIGIN,profile,ADOBE,1.,n,repeat=4,closed=True,smooth=[True,False,True,False])
        teeth=9 if r>.76 else 8
        if level!=2:
            for i in range(teeth):
                a=(i+.036*sin(i))*tau/teeth
                with m.local(rotation=ry(a)):
                    m.block((0,h+.253,r*.855),(.34*r,.279+local.random()*.076,r*.27),
                            ADOBE,local.uniform(.886,1.),.021 if not level else 0.,taper=.834)
                    if not level:
                        m.block((0,h-.384,r*.927),(.099,.153,.166),CEDAR,.82,.011)
                        if i%2:
                            m.block((0,h-.882,r*.987),(.078,.292,.087),CEDAR,UMBRA)
                            m.block((0,h-.742,r*.98),(.123,.046,.091),BRICK,.656)


def wall(m, a,b, level):
    dx,dz=b[0]-a[0],b[1]-a[1]
    length=hypot(dx,dz)
    h=2.24
    with m.local(((a[0]+b[0])*.5,0,(a[1]+b[1])*.5),rotation=ry(atan2(-dz,dx))):
        building(m,ORIGIN,length,h,.89,.951,ADOBE,.987,max(1,round(length/3.)))
        m.block((0,.051,0),(length,.36,1.013),BRICK,.889,taper=.929)
        m.block((0,h,0),(length,.223,.914),BRICK,.93)
        m.block((0,h+.16,.266),(length,.323,.291),ADOBE,.97)
        if level<2:
            cells=ceil(length/.621)
            for i in range(cells):
                x=((i+.5)/cells-.5)*length
                if abs(x)>length*.5-.538: continue
                m.block((x,h+.397,.265),(.352,.298+.042*sin(i),.297),
                        ADOBE,.967+.03*cos(i),.027 if not level else 0.,taper=.849)
                if level==0:
                    m.block((x,h-.16,.433),(.082,.082,.156),CEDAR,.683)


def finial(m, p, scale, level):
    with m.local(p,scale):
        m.lathe(ORIGIN,[(-.095,.158),(.067,.136),(.121,.065),(.362,.043),(.561,.009)],
                STEEL,BRASS,10 if not level else 6)
        if level<2:
            for y,r in ((.148,.096),(.302,.063)):
                m.egg((0,y,0),(r,r*1.073,r),STEEL,"ffdc7b",10,5)


def dome(m, x, y, z, radius, level, color=1., main=True):
    ribs=(28 if main else 16) if level<2 else 12
    sides=(6,3,1)[level]
    n=ribs*sides
    rows=(17,9,5)[level]
    with m.local((x,y,z),radius):
        # Two drums carry the dome, separated by a carved band of glazed tiles.
        base=[(-.025,.904),(.064,.929),(.086,.863),(.402,.861),
              (.413,.903),(.466,.924),(.481,.914)]
        if level==2:
            m.lathe(ORIGIN,[base[0],base[-1]],GLAZE,color,n,hard=True)
        else:
            m.lathe(ORIGIN,base,GLAZE,color,n,hard=True,repeat=ribs//2,
                    layers=[MOSAIC,CLOTH,GLAZE,CLOTH,MOSAIC,GLAZE],
                    tones=[.96,CREAM,color,CREAM,.94,.91])
            for i in range(ribs//2):
                with m.local(rotation=ry(i*2.*tau/ribs)):
                    m.block((0,.264,.854),(.073,.339,.071),CLOTH,"c69d6b")
                    if level==0:
                        for h in (.134,.385):
                            m.block((0,h,.876),(.091,.032,.055),BRICK)
                        with m.local(rotation=ry(tau/ribs)):
                            m.block((0,.246,.866),(.174,.139,.056),MOSAIC,1.)
                            m.block((0,.268,.896),(.092,.078,.039),MOSAIC,.97,rotation=rz(.785))
        loops = []
        for j in range(rows+1):
            t=j/rows
            a=t*1.532
            rad=(.924+.223*sin(a))*cos(a)**.968
            h=.454+1.174*(.763*sin(a)+.237*(1.-cos(a)))
            row=[]
            for i in range(n):
                angle=i*tau/n
                curl=(.5-.5*cos(ribs*angle))**.728
                r=rad*(1.+.072*curl)
                row.append((r*sin(angle), h+.014*curl*rad, r*cos(angle)))
            loops.append(row)
        m.skin(loops,GLAZE,color,hard=True,repeat=ribs//2,
               tones=[scale_tint(color,.82+.18*min(1.,j/4.)) for j in range(rows)])
        if not level:
            for i in range(ribs):
                a=tau*i/ribs
                m.egg((.939*sin(a),.469,.939*cos(a)),(.024,.038,.024),STEEL,BRASS,6,4)
        finial(m, (0.,1.597,0.),.661,level)


def minaret(m, pos, h, level, color=1.):
    n=(28,16,10)[level]
    with m.local(pos):
        bottom=.551
        top=.296
        m.lathe(ORIGIN,[(-.157,bottom*1.28),(.291,bottom*1.12),(.421,bottom),(h,top)],
                BRICK,.951,n,hard=True,repeat=2)
        if level<2:
            for index,f in enumerate([.16,.43,.76,.961]):
                r=bottom+(top-bottom)*(f*h-.421)/(h-.421)+.017
                band=h*f
                m.lathe(ORIGIN,[(band-.145,r),(band-.104,r+.041),(band+.091,r+.027),(band+.12,r)],
                        GLAZE,color,n,layers=[ADOBE,MOSAIC,ADOBE],tones=[1.,.97,.993],repeat=n//2)
                if level==0:
                    for delta in (.166,-.181):
                        m.torus((0,band+delta,0),r,.021,GLAZE,color,n,5)
        m.lathe(ORIGIN,[(h-.142,.31),(h,.406),(h+.081,.53),(h+.179,.556),(h+.26,.539)],
                ADOBE,.99,n,hard=True,repeat=2)
        m.lathe(ORIGIN,[(h+.173,.553),(h+.39,.542)],MOSAIC,1.,n,hard=True,repeat=n//2)
        m.lathe(ORIGIN,[(h+.362,.241),(h+1.042,.24)],CEDAR,.28,n,hard=True)
        if level<2:
            for i in range(8):
                with m.local(rotation=ry(i*tau/8)):
                    m.pole((0,h+.385,.403),(0,h+.995,.403),.065,ADOBE,1.,8)
                    if level==0:
                        m.block((0,h+.926,.408),(.19,.142,.164),BRICK,.935,.015)
                        m.block((0,h+.148,.453),(.132,.212,.178),ADOBE,.85,.017)
        m.lathe(ORIGIN,[(h+.943,.519),(h+1.063,.551),(h+1.171,.48)],BRICK,1.,n,hard=True)
        m.lathe(ORIGIN,[(h+1.135,.487),(h+1.28,.441),(h+1.714,.058)],GLAZE,color,n,hard=True,repeat=2)
        finial(m,(0,h+1.683,0),.61,level)


def awning(m, pos, width, depth, level, pattern=0):
    # Loose strips tied to a timber lintel and two stakes.
    colors=("bb4d31","398786","dda651","e8bb82")
    with m.local(pos):
        for x in [-width*.46,width*.46]:
            m.pole((x,-1.13,depth*.82),(x,-.094,depth*.82),.031,CEDAR,.72,6)
        m.pole((-width*.5,-.153,depth*.82),(width*.5,-.153,depth*.82),.031,CEDAR,.69,6)
        for i in range(6):
            loops=[]
            for j in [0,1,2]:
                f=(i+j*.5)/6.
                x=(f-.5)*width
                y=-.088-.062*sin(pi*f)
                cover=[(x,0.,-.03),(x,y,depth*.63),(x,-.121,depth*.87),
                       (x,-.207-.045*(j%2),depth)]
                lining=[(x,h-.033,z-.01) for x,h,z in reversed(cover)]
                loops.append(lining+cover)
            cloth_shell(m,loops,CLOTH,colors[pattern%4] if i%2 else "f2dbac")


def window(m, pos, width, height, level):
    with m.local(pos):
        m.block(ORIGIN,(width,height,.061),CEDAR,VOID)
        if level==0:
            m.block((0,height*.51,.036),(width+.089,.062,.111),CEDAR,.89)
            m.block((0,-height*.51,.033),(width+.091,.05,.13),BRICK,.931)
            m.block((0,0,.048),(.024,height,.02),CEDAR,.562)


def house(m, x,z,w,h,d,level,seed,porch=False,extra=True,y=0.,yaw=0.):
    rng=Random(seed)
    with m.local((x,y,z),rotation=ry(yaw)):
        building(m,ORIGIN,w,h,d, rng.uniform(.7,1.),ADOBE if seed%3 else BRICK,.96)
        m.block((0,h,0),(w*.976,.103,d*.976),ADOBE,.956,.024 if not level else 0.)
        if level==2: return
        # A low mud parapet frames the flat roof. Water drains through a wooden spout.
        for side in (-1,1):
            m.block((0,h+.109,side*d*.454),(w*.951,.166,.084),ADOBE,.966)
            m.block((side*w*.449,h+.109,0),(.083,.166,d*.87),ADOBE,.968)
        with m.local((0,.018,d*.48)):
            m.block((-.021,.473,.01),(.472,.92,.067),CEDAR,UMBRA)
            m.block((-.025,.462,.051),(.389,.843,.03),GATE,.629)
            if level==0:
                m.block((-.03,.949,.042),(.61,.087,.135),CEDAR,.696)
                m.block((0,.064,.115),(.536,.111,.233),STONE,.829)
                for j in [-1,1]:
                    m.block((w*.291*j,h-.083,.069),(.081,.072,.204),CEDAR,.69)
            for i in [-1,1]:
                window(m,(i*w*.332,.841,.021),w*.122,.267,level)
            if porch: awning(m,(0,1.193,0),w*.87,min(1.06,d*.495),level,seed)
        for i in [-1,1]:
            with m.local((i*w*.483,0,0),rotation=ry(i*pi*.5)):
                window(m,(0,h*.623,.023),.203,.341,level)
                if h>2.1: window(m,(.26,h*.697,.028),.17,.286,level)
        if h>2.05:
            window(m,(-.148,h-.471,-d*.482),.242,.363,level)
        if extra and seed%4==1:
            b=w*.58
            m.block((-.132,h+.446,-.218),(b,.8,d*.514),BRICK,.91,.038,taper=.938)
            m.block((-.132,h+.858,-.218),(b+.07,.118,d*.555),ADOBE,.943)
            window(m,(-.122,h+.463,-.195+d*.257),.156,.241,level)
        if level==0 and extra:
            with m.local((.314*w,h+.062,.021)):
                vessel(m,0,0,.122,.29,level, HIDE if seed%2 else ADOBE,.928)
            if seed%3==2:
                for i in [-1.,1.]:
                    m.pole((-.149*i,.032,-d*.5-.307),(-.149*i,h+.289,-d*.5-.006),.027,CEDAR,.851,6)
                for i in range(ceil(h/.212)):
                    a=(i+.5)*.212/h
                    m.pole((-.15,a*h,-d*.5-.307+.301*a*h/(h+.257)),(.15,a*h,-d*.5-.307+.301*a*h/(h+.257)),
                           .022,CEDAR,.67,5)


def bath(m,x,z,w,d,h,level,paint=1.,ribbed=True):
    with m.local((x,.023,z)):
        r=min(w,d)*.438
        building(m,ORIGIN,w,h,d,.97,ADOBE,.975,2)
        m.block((0,h,0),(w*1.009,.234,d*1.009),BRICK,.95,.037 if not level else 0.)
        m.block((0,h+.158,0),(w*.966,.089,d*.966),MOSAIC,1.)
        m.block((0,h+.204,0),(w*.924,.071,d*.924),ADOBE,.93)
        if ribbed:
            dome(m,0,h+.228,0,r,level,paint,w>=3.6)
        else:
            m.lathe((0,h+.217,0),[(0,r*.858),(.24*r,r*.812),(.53*r,r*.65),
                                     (.76*r,.386*r),(.87*r,.116*r)],BRICK,1.,(28,14,8)[level],repeat=2)
        if level==2: return
        with m.local((0,0,d*.51)):
            with m.local(k=min(h*.729,w*.45)):
                opening(m,1.64,1.671,.481,.409,1.086,level)
                m.block((0,1.7,0),(1.71,.109,.53),ADOBE,1.)
                m.block((0,.463,-.143),(.856,1.274,.183),CEDAR,.254)
                m.block((0,.416,-.038),(.537,.817,.13),GATE,.69)
        for sign in [-1,1]:
            with m.local((w*.491*sign,0,0),rotation=ry(sign*pi*.5)):
                for j in [-1,0,1]:
                    x=j*d*.303
                    m.block((x,h*.435,0),(d*.223,h*.736,.058),BRICK,.83)
                    m.block((x,h*.47,.039),(d*.161,h*.576,.051),MOSAIC,.926)
                    window(m,(x,h*.49,.093),d*.095,h*.22,level)
            if not level:
                m.block((sign*w*.458,h*.479,d*.478),(.19,h,.193),BRICK,.937,.018)
        if not level:
            for j in range(7):
                m.block((w*(j-3)*.125,h*.864,-d*.497),(.105,.203,.081),CEDAR,VOID)


def hall(m,x,z,w,h,d,level,roof=0):
    with m.local((x,0,z)):
        building(m,ORIGIN,w,h,d,.937,BRICK,.978,3)
        m.block((0,h+.056,0),(w+.07,.178,d+.07),ADOBE,1.)
        for k in (-1,1):
            m.block((0,h+.234,k*d*.462),(w*.977,.207,.129),ADOBE,.97)
            m.block((k*w*.47,h+.234,0),(.128,.207,d*.89),ADOBE,.97)
        if roof:
            with m.local((0,h+.19,0)):
                minaret(m,(w*.31,0,-d*.201),1.94,level)
                m.block((-.658,.381,-.031),(w*.453,.731,d*.572),BRICK,.93,.03)
                m.block((-.658,.761,-.031),(w*.49,.133,d*.621),ADOBE,.96)
        if level==2: return
        for i in [-1,0,1]:
            with m.local((i*w*.287,0,d*.492), k=min(w*.192,h*.506)):
                opening(m,1.42,1.66,.434,.393,1.226,level,False)
                m.block((0,.611,.016),(.831,1.158,.058),CEDAR,.216)
                m.block((0,.418,.077),(.508,.821,.081),GATE,.764)
        if level==0:
            for k in (-1,1):
                for i in [-1,0,1]:
                    with m.local((k*w*.484,0,i*d*.261),rotation=ry(k*pi*.5)):
                        window(m,(0,h*.588,.036),.329,.579,level)


def court(m, level, name):
    if name=="Akkala":
        bath(m,1.418,-2.328,4.67,4.02,2.919,level)
        minaret(m,(-4.66,0,-3.436),4.689,level)
        minaret(m,(4.682,0,-3.52),3.861,level,.87)
        house(m,-2.747,-3.607,1.814,2.086,1.886,level,4)
        house(m,-3.22,-1.39,2.54,1.647,1.74,level,5,True)
        house(m,4.633,-1.205,1.321,1.931,1.864,level,3)
        house(m,-1.664,-.231,1.17,1.412,1.624,level,3)
    elif name=="Taraz":
        # Two roofs of differing heights above a timber trading court.
        bath(m,-2.61,-2.563,3.627,3.41,2.721,level,"b9e4ff")
        bath(m,1.526,-2.351,3.324,3.403,2.321,level,"d2fceb")
        house(m,4.321,-2.464,1.772,2.015,3.71,level,7,True)
        if level<2:
            for i in range(3):
                awning(m,(-2.1+i*2.1,1.353,.716),1.967,1.041,level,i+1)
    elif name=="Sygnak":
        hall(m,-1.773,-2.607,6.273,2.58,3.996,level,1)
        bath(m,3.472,-2.474,3.232,3.311,2.71,level,"dee3ff")
        for i in range(3):
            house(m,1.94*i-2.19,.891,1.591,1.359,1.376,level,3+i,False,False)
    elif name=="Sauran":
        hall(m,0,-3.139,5.986,2.404,3.03,level)
        minaret(m,(-3.932,0,-1.318),5.543,level)
        minaret(m,(3.932,0,-1.318),5.543,level)
        with m.local((0,0,-.823)):
            opening(m,3.14,3.97,.917,.814,2.92,level)
            m.block((0,4.014,0),(3.25,.18,.995),ADOBE,.916)
        for sign in [-1,1]:
            house(m,sign*4.212,-3.497,1.99,1.75,1.853,level,1)
    elif name=="Otyrar":
        bath(m,-1.883,-2.303,4.582,4.222,2.644,level,"a3e8ff")
        bath(m,3.013,-3.162,3.409,3.047,2.276,level,1.,False)
        for i in range(2):
            house(m,2.14+i*1.873,-.468,1.655,1.934,1.638,level,i+7,True)
        minaret(m,(.644,0,-1.218),3.972,level)
    elif name=="Koksu":
        hall(m,1.896,-2.774,5.636,2.39,3.877,level)
        bath(m,-2.943,-2.361,3.442,3.538,2.559,level,"aaffca")
        for i in range(4):
            house(m,1.53*i-1.561,.913,1.409,1.631,1.326,level,i,False,False)
        minaret(m,(3.814,0,-.016),4.46,level)
    else:
        raise ValueError(name)


def neighbourhood(m,level,local):
    gate = GATES[0 if local else 1]
    # A shoulder of laid stone ties the whole complex to the terrain.
    m.block((0,-.172,0),(16.476,.437,11.593), ADOBE,.861,.112,taper=.982,top=ADOBE)
    m.block((gate,.012,4.487),(1.755,.096,3.767),ADOBE,.972)
    sides = [(-SIDE,FRONT),(-SIDE,-FRONT),(SIDE,-FRONT),(SIDE,FRONT)]
    for i,p in enumerate(sides):
        tower(m,*p,.817,3.16+.083*sin(i*2.),level,i*17)
    for q,a,b in [((-SIDE,0.),sides[0],sides[1]),
                  ((-.637,-FRONT),sides[1],sides[2]),
                  ((SIDE,.653),sides[2],sides[3])]:
        wall(m,a,q,level)
        wall(m,q,b,level)
        tower(m,*q,.719,2.881,level,11+int(q[0]))
    extra = 3.994 if local else 5.153
    wall(m,sides[0],(gate-1.57,FRONT),level)
    wall(m,(gate+1.57,FRONT),(extra,FRONT),level)
    wall(m,(extra,FRONT),sides[3],level)
    tower(m,extra,FRONT,.704,2.857,level,39)
    for side in [-1,1]:
        tower(m,gate+side*2.215,FRONT,.689,3.086,level,18+side*7)
    with m.local((gate,0,FRONT)):
        gateway(m,level)
    rng=Random(904)
    for side in [-1,1]:
        for i,z in enumerate([-3.938,-1.903,.51,2.349]):
            house(m,side*6.412,z,1.564,rng.uniform(1.391,2.62),1.631,level,
                  i+(13 if side<0 else 3),False,i!=3,yaw=-pi*.5*side)
    streets=([-6.529,-1.013,.934,2.981,5.108,6.713] if local
             else [-6.337,-4.26,-2.318,2.348,4.238,6.373])
    for i,x in enumerate(streets):
        house(m,x,4.037,1.716 if not local or i!=5 else 1.123,
              2.133+.324*cos(i*13),1.41,level,i+8,i%2==0,True,yaw=pi)
    # A clear passage remains from the portal to the bazaar.
    if local:
        house(m,-1.321,1.922,1.846,1.371,1.421,level,6,False)
        house(m,3.662,1.932,1.914,1.872,1.397,level,8,False)
        if level<2:
            for i in range(3):
                awning(m,(-2.82,1.193,.827+i*1.143),.816,.896,level,i+2)


def growth(m, tier):
    # Each tier occupies a reserved roof or the gap beside the bazaar.
    if tier==5:
        for i in range(2):
            with m.local((.114+i*1.48,1.29,1.787)):
                awning(m,ORIGIN,1.399,1.285,0,i)
                m.block((0,-.987,.614),(.936,.549,.47),CEDAR,.8,.034)
                m.block((0,-.698,.617),(1.088,.058,.51),RUG,.955)
                for j in [-1,0,1]:
                    with m.local((j*.249,-.676,.624)):
                        vessel(m,0,0,.106,.271+.052*j,0)
    elif tier==6:
        house(m,-1.013,4.037,1.327,1.084,1.03,0,3,False,False,
              y=2.192+.324*cos(0),yaw=pi)
    elif tier==7:
        with m.local((3.662,1.978,1.932)):
            m.block((0,.102,0),(1.617,.263,1.213),BRICK,.971)
            for i in (-1,1):
                for j in (-1,1):
                    m.pole((i*.702,.24,j*.504),(i*.702,1.079,j*.504),.059,CEDAR,1.,8)
            m.block((0,1.09,0),(1.752,.143,1.274),MOSAIC,.972)
            dome(m,0,1.163,0,.591,1,"c7e4ff",False)
    elif tier==8:
        with m.local((4.633,2.01,-1.205)):
            building(m,ORIGIN,1.03,.745,1.318,.979,BRICK)
            window(m,(0,.384,.668),.31,.281,0)
            m.block((0,.769,0),(1.191,.108,1.458),ADOBE,.932)
            m.block((0,.852,0),(1.089,.112,1.407),MOSAIC,.981)
    elif tier==9:
        with m.local((2.981,2.188+.324*cos(26),4.037)):
            hall(m,0,0,1.463,1.082,1.128,1)
            for i in (-1.,1.):
                finial(m,(i*.58,1.377,.338),.54,0)
    elif tier==10:
        with m.local((-2.747,2.146,-3.607)):
            m.block((0,.267,0),(1.446,.543,1.504),BRICK,.966)
            m.block((0,.601,0),(1.581,.169,1.561),MOSAIC,.97)
            dome(m,0,.682,0,.757,1,"c4ebe2",False)
            for i in (-1.,0.,1.):
                window(m,(i*.354,.293,.774),.156,.244,0)


def author():
    mat=begin()
    for level,grade in enumerate(GRADES):
        for local,name in ((True,"ShuWall"),(False,"TradeWall")):
            m=Sculpt()
            neighbourhood(m,level,local)
            m.finish(name+grade, (102000,37000,11500)[level], mat)
        for side,name in ((-1,"GateLeft"),(1,"GateRight")):
            m=Sculpt()
            leaf(m,side,level)
            m.finish(name+grade, (1200,470,210)[level], mat)
        for name in COURTS:
            m=Sculpt()
            court(m,level,name)
            m.finish(name+grade, (57500,22900,6500)[level], mat)
    for tier in range(5,11):
        m=Sculpt()
        growth(m,tier)
        m.finish("Annex"+str(tier),5900,mat)
    export("towns")


if __name__=="__main__":
    author()
