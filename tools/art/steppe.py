"""Author the portable homeland. Run as a Blender 5.3 background script."""
from math import pi, sin, cos, tau
from pathlib import Path
from random import Random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from atelier import Sculpt, Vector, ORIGIN, RIGHT, BACK, UP, ry, rx, rz, begin, export, scale_tint
from materials import FELT, MADDER, LAKE, RUG, CEDAR, HIDE, CLOTH, GATE, STEEL, WOOL, COAT, STONE

BRASS = "ffbf60"
DARK = "392116"
ROPE = "a98660"
WALNUT = "cf9969"
FLAG = (-2.15, 0., -1.35)


def threshold(m, blue, level, open_door, fine, mobile=False):
    # Cased opening, jambs outside the belt, shadow box and a carved wing.
    m.block((0,.376,1.087), (.496,.74,.042), CEDAR, (.234,.209,.167,0.) if open_door else .26)
    cut = .009 if fine else 0.
    if level<2:
        for side in [-1,1]:
            m.block((side*.261,.356,1.098), (.062,.724,.171), CEDAR, .86, cut)
            if fine:
                m.pole((side*.227,.037,1.148),(side*.227,.692,1.148),.012,CEDAR,1.,6)
                for y in (.09,.619):
                    m.block((side*.262,y,1.188), (.049,.039,.011), STEEL, BRASS)
        m.block((0,.031,1.112),(.596,.074,.217),CEDAR,.67,cut)
        m.block((0,.727,1.107),(.633,.084,.213),CEDAR,.78,cut)
        if fine:
            m.block((0,.72,1.217),(.548,.049,.014), LAKE if blue else MADDER, 1.)
            for x in (-.318,.318):
                m.pole((x,.741,1.115),(x,.57,1.183),.013,CLOTH,"b14a30",6)
                m.egg((x,.567,1.185),(.025,.052,.025),CLOTH,"ac4532",7,4)
        if open_door:
            with m.local((.228,.354,1.151),rotation=ry(1.28)):
                m.block((-.11,0,0),(.223,.622,.036),GATE,.95)
                m.egg((-.195,-.059,.023),(.014,.021,.016),STEEL,BRASS,6,4)
        else:
            m.block((0,.37,1.123),(.451,.655,.04),GATE,.81)
    if mobile: return
    # At the doorstep geometric medallions and a short woven fringe.
    m.block((0,.012,1.548), (.693,.045,.91), MADDER, (.93,.93,.93,.23), top=RUG)
    if fine:
        for i in range(23):
            x = (i-11)*.029
            m.pole((x,.031,1.987),(x+.008*sin(i*.65),.012,2.05+.012*cos(i)),
                   .007,CLOTH,"d3b897",4,end=.011)


def yurt(m, pos, k, level, blue=False, yaw=0., tint=1., royal=False, seed=1, mobile=False):
    fine = level==0 and royal
    ropes = level==0 or (royal and level==1)
    segments = (72,36,18)[level] if royal else (36,18,12)[level]
    count = 9 if segments%9==0 else 6
    band = LAKE if blue else MADDER
    with m.local(pos, k, ry(yaw)):
        # The lower course is gathered between ties. The belt is one continuous weave.
        wall = [(-.07,1.061),(.023,1.087),(.117,1.081),(.166,1.073),
                (.506,1.069),(.577,1.07),(.645,1.081),(.728,1.056)]
        mats = [HIDE, FELT, CEDAR, band, FELT, FELT, HIDE]
        light = [.31, .54, .72, .99, .91, .88, .8]
        if level!=0:
            wall = [(-.073,1.068),(.135,1.082),(.52,1.073),(.687,1.061)]
            mats = [HIDE,band,FELT]
            light = [.69, .96, .82]
        loops = []
        for j,(height, radius) in enumerate(wall):
            loop = []
            for i in range(segments):
                a = tau*i/segments
                r = radius + .005*cos(9*a) + .008*sin(3*a+seed)
                if j<2:
                    r+=.009*sin(17*a+seed)
                y = height+.008*sin(6*a+seed)
                loop.append((r*sin(a), y, r*cos(a)))
            loops.append(loop)
        m.skin(loops,FELT,repeat=count,layers=mats,tones=[p*tint for p in light],hard=True)
        # Slight concave shoulder of the felt covering, curved around a real roof opening.
        roof = [(.61,1.064),(.648,1.101),(.7,1.094),(.765,1.046),(.849,.946),
                (.936,.794),(1.112,.515),(1.212,.374),(1.293,.289),(1.321,.26)]
        if level==1:
            roof = [roof[i] for i in [0,1,3,5,7,9]]
        if level==2:
            roof = [roof[i] for i in [0,1,5,9]]
        rings = []
        for j,(height,radius) in enumerate(roof):
            ring = []
            for i in range(segments):
                a = tau*i/segments
                tension = (.011*cos(count*a)+.005*cos(2*count*a))*(radius-.26)
                y = height + tension + .007*sin(3*a+seed)*radius
                r = radius + (.011*sin(3*a+seed)+.006*cos(2*count*a))*(radius-.26)
                ring.append((r*sin(a), y, r*cos(a)))
            rings.append(ring)
        # Return down the inside to form a single closed annular shell.
        rings.extend([[(.235*sin(tau*i/segments), .991, .235*cos(tau*i/segments))
                       for i in range(segments)]])
        heights = [0.]+[.85*(h-.61)/.711 for h,r in roof[1:]]+[.94,1.]
        m.skin(rings, FELT, tint, closed=True, repeat=count, heights=heights,
               tones=[tint*.66]+[tint]*(len(roof)-2)+[.28,.43],
               smooth=[True]*(len(roof)-1)+[False,False])
        m.lathe(ORIGIN,[(1.049,.24),(1.253,.242)], CEDAR,(.182,.157,.132,0.),segments//2,hard=True)
        if level<2:
            m.torus((0,1.312,0),.261,.032,CEDAR,.87,segments,6 if fine else 4)
            for sign in [-1,1]:
                for axis in [0,1]:
                    off = .086*sign
                    a = (.235,1.31,off)
                    b = (-.235,1.31,off)
                    if axis: a,b = (off,1.31,-.235),(off,1.31,.235)
                    m.pipe([a,(0.,1.39,off) if not axis else (off,1.39,0.),b],[.016,.013,.016],CEDAR,.92,6)
        if ropes:
            for i in range(count):
                angle = tau*(i+.5)/count
                radial = Vector((sin(angle),0.,cos(angle)))
                seams = [radial*(radius+.006+.011*sin(3*angle+seed)*(radius-.26))+UP*(height+.002+.007*sin(3*angle+seed)*radius) for height,radius in roof[1:]]
                if i%3==1:
                    seams.insert(0,radial*1.094+UP*.038)
                if not fine:
                    seams = seams[::2]+([seams[-1]] if len(seams)%2==0 else [])
                m.pipe(seams,.010 if fine else .012, CLOTH, "bf9a70" if i%3==1 else "c4a982", 6 if fine else 4)
            for h,r in ((.103,1.09),(.624,1.083),(.688,1.105)):
                m.torus((0,h,0),r,.013,CLOTH,ROPE,segments,4)
        if fine:
            for i in range(count):
                with m.local(rotation=ry((i+.5)*tau/count)):
                    m.block((0,.643,1.113),(.049,.08,.026),HIDE,.79,.003)
                    m.egg((0,.65,1.132),(.011,.012,.008),STEEL,BRASS,6,3)
                    if i%2:
                        m.pole((0,.632,1.12),(.023,.49,1.146),.008,CLOTH,"d2b383",6)
        threshold(m,blue,level,(royal or seed%3==0) and not mobile,fine,mobile)


def standard(m, level):
    m.pole(FLAG, (FLAG[0],5.88,FLAG[2]),.077,CEDAR,.68,10,end=.057)
    with m.local(FLAG):
        m.lathe(ORIGIN,[(5.795,.083),(5.911,.091),(6.01,.126),(6.26,.012)],
                STEEL,BRASS,12 if level==0 else 6,hard=True)
        if level<2:
            for h in [1.16,3.93,4.13,5.78]:
                m.torus((0,h,0),.078,.019,STEEL,BRASS,10,4)
            m.pole((0,-.04,0),(0,.49,0),.119,HIDE,.78,10,end=.084)


def sheep(m, p, scale, yaw, fleece, level, phase, ram=False):
    """A broad rump, high withers, separated legs and an articulated grazing pose."""
    n = (12,8,5)[level]
    head = (.58,.18,1.01,.81,-.13)[phase%5]
    hair = .72 if phase%3==0 else .37
    if phase%4==3: hair=1.
    with m.local(p,scale,ry(yaw)):
        with m.local((0,.411,0),rotation=rz(-pi*.5)):
            if level==0:
                profile=[(-.353,.056,.062),(-.311,.157,.134),(-.216,.199,.171),
                         (-.08,.194,.169),(.078,.184,.164),(.173,.207,.155,-.017),
                         (.246,.189,.136,-.025),(.304,.129,.113,-.021),(.34,.059)]
            else:
                profile=[(-.328,.113),(-.215,.209,.172),(.176,.193,.154),(.316,.128)]
            m.lathe(ORIGIN,profile,WOOL,fleece,n)
        if level<2:
            m.egg((-.318,.38,0),(.071,.107,.076),WOOL,fleece*.93,n-1,4,rz(-.24))
        with m.local((.211,.451,0.),rotation=rz(-head)):
            m.lathe(ORIGIN,[(.006,.128),(.122,.136,.115,.074),(.19,.091,.084,.164)],
                    WOOL,fleece,n,hard=True)
            with m.local((.175,.144,0.),rotation=rz(-.93)):
                m.lathe(ORIGIN,[(-.052,.059),(.019,.108,.097),(.112,.089,.073),(.213,.055,.055)],
                        COAT,hair,n,hard=True)
                if level<2:
                    m.egg((.021,.202,0),(.056,.037,.057),HIDE,.38 if hair>.8 else .225,7,4)
                    m.egg((-.048,.002,0.),(.084,.079,.081),WOOL,fleece,n,5)
                    for side in [-1,1]:
                        m.egg((.052,-.006,side*.113),(.043,.031,.089),COAT,hair,7,4,rx(side*-.35))
                        if level==0:
                            m.egg((-.021,.081,.083*side),(.017,.023,.009),HIDE,.025,6,4)
                            if ram:
                                m.pipe([(-.061,.013,.068*side),(-.092,-.061,.119*side),
                                        (.024,-.082,.153*side),(.079,-.006,.157*side),
                                        (.059,.064,.163*side),(.015,.061,.153*side)],
                                       [.041,.044,.04,.036,.023,.009],CLOTH,"c2a17c",6)
        for end in [-1,1]:
            for side in [-1,1]:
                hip = end*.209
                ankle = hip+.055*sin(1.6*phase+side*.68+end)
                knee = ankle - .045*end
                depth = side*.091
                if level==0:
                    m.pipe([(ankle,.032,depth),(knee,.139,depth),(hip,.296,depth),(hip,.371,depth)],
                           [.026,.031,.064,.062],COAT,hair*.86,6)
                    m.egg((ankle+.012,.027,depth),(.043,.037,.032),HIDE,.33,6,3)
                    m.egg((hip,.301,depth),(.082,.105,.07),WOOL,fleece*.78,7,4)
                else:
                    m.pole((ankle,-.008,depth),(hip,.367,depth),.028,COAT,hair*.79,5,end=.052)


def flock(m, level):
    spots = [(5.88,1.85,-.25,1.01), (6.92,2.31,1.02,.91), (7.96,1.98,.02,.75),
             (5.68,2.68,-1.24,.73), (7.86,2.86,2.58,1.09), (6.53,3.07,-1.89,.98),
             (5.88,3.89,-.65,1.06), (7.16,3.92,-1.74,1.), (7.91,4.23,-2.24,.69),
             (6.45,4.59,.81,.67)]
    rng = Random(1567)
    for i,(x,z,yaw,size) in enumerate(spots):
        if level==2 and size<.8:
            continue
        start = len(m.palette)
        sheep(m,(x,0,z),size,yaw,rng.uniform(.82,1.) if i!=4 else .58,level,i,ram=i==4)
        # Keep the same frost mask for sheep in the clan mesh as the separate royal flock.
        m.palette[start:] = [(r,g,b,0.) for r,g,b,_ in m.palette[start:]]


def fence(m, level):
    # The keeper can enter through the gap on the west side.
    rows = [[(x,z) for x in [5.13,6.81,8.48]] for z in [1.34,5.19]]
    rows += [[(8.48,z) for z in [1.34,2.57,3.95,5.19]],
             [(5.13,1.34),(5.13,2.72)],[(5.13,3.79),(5.13,5.19)]]
    rng = Random(177)
    for x,z in sorted(set(q for row in rows for q in row)):
        y = rng.uniform(.68,.82)
        m.pole((x,-.071,z),(x+.025,y,z),.054,CEDAR,rng.uniform(.56,1.),7,end=.043)
        if level==0:
            for h in [.24,.52]:
                m.torus((x+.013,h,z), .054, .017, HIDE, 1., 8, 4)
    for row in rows:
        for (x,z),(a,b) in zip(row,row[1:]):
            for y in ([.211,.509] if level!=2 else [.438]):
                m.pole((x,y,z),(a,y+.026,b),.031,CEDAR,.91,6)


def chest(m, x, z, yaw, level):
    with m.local((x,0,z),rotation=ry(yaw)):
        m.block((0,.219,0),(.84,.42,.51),CEDAR,.86,.031 if level==0 else 0.)
        if level==2: return
        m.block((0,.46,0),(.857,.103,.521),HIDE,1.,.017)
        for i in (-1,1):
            m.block((i*.337,.265,0),(.051,.496,.532),STEEL,"ae803d")
        m.block((0,.349,.275),(.109,.167,.035),STEEL,BRASS)
        if level==0:
            m.torus((0,.367,.305),.032,.011,STEEL,.47,8,4)
            for i in (-1,1):
                m.pole((-.34,.41,i*.266),(.34,.41,i*.266),.01,STEEL,BRASS,6)


def vessel(m, x, z, width, height, level, tile=HIDE, color=1.):
    with m.local((x,0,z),height):
        k = width/height
        profile = [(-.05,.55*k),(.09,.61*k),(.41,k),(.63,.97*k),(.82,.55*k),
                   (.91,.47*k),(.953,.631*k),(1.,.61*k),(1.,.37*k),(.66,.38*k)]
        n = (12,8,6)[level]
        if level==2: profile = [profile[j] for j in (0,2,4,7,9)]
        m.lathe(ORIGIN,profile,tile,color,n,hard=True)
        m.lathe(ORIGIN,[(.71,.4*k),(.76,.41*k)],tile,.16,n,hard=True)


def stall(m, level):
    x1,x2,z1,z2 = -3.29,-1.04,2.89,4.56
    for x in [x1,x2]:
        for z,y in [(z1,1.67),(z2,1.55)]:
            m.pole((x,0,z),(x,y+.067,z),.042,CEDAR,1.,7,end=.034)
            if level==0:
                m.torus((x,y-.08,z),.048,.016,HIDE,.72,7,5)
    for z,y in [(z1,1.65),(z2,1.53),((z1+z2)*.5,1.83)]:
        m.pole((x1-.09,y,z),(x2+.09,y,z),.033,CEDAR,.9,7)
    stripes = 8
    for i in range(stripes):
        # Tent linen pulled over a raised ridge, hanging loose at the front.
        x = x1-.12+i*2.49/stripes
        w = 2.49/stripes
        rows = []
        for a in range(4):
            t = a/3.
            p = x+w*t
            sag = .053*sin(pi*(i+t)/stripes)
            points = [(p,1.564-sag,z1-.19), (p,1.7-sag,z1),(p,1.85-sag,3.73),
                      (p,1.55-sag,z2),(p,1.3-sag-.078*sin(t*pi),z2+.066)]
            rows.append(points)
        # Cross-sections normal to X. Top follows the ridge, underside returns under it.
        loops = []
        for section in rows:
            underside = [(x,y-.027,z-.023) for x,y,z in reversed(section)]
            loops.append(underside+section)
        # For a bent fabric profile the end is capped strip by strip.
        cloth_shell(m,loops,LAKE if i in (0,7) else CLOTH,"348598" if i%2 else "ead298")
    m.block((-2.13,.273,4.202),(1.8,.55,.47),CEDAR,.93,.041)
    m.block((-2.31,.569,4.209),(1.26,.061,.54),RUG,1.)
    if level<2:
        chest(m,-2.66,3.36,.123,level)
        for i in range(5):
            with m.local((-2.74+i*.24,.603,4.2)):
                vessel(m,0,0,.104,.23+.19*(i%3),level,HIDE,.78+.06*i)
        for i in range(4):
            m.pole((-1.77,.15+.16*i,3.58),(-1.26,.15+.16*i,3.58),.094, MADDER if i%2 else LAKE,1.,10)


def cloth_shell(m, loops, tile, color):
    m.pieces.append(len(m.faces))
    ids = [[m.point(p) for p in loop] for loop in loops]
    count = len(ids)-1
    n = len(ids[0])
    from atelier import uv, rectangle
    for i in range(count):
        for j in range(n):
            a,b = ids[i],ids[i+1]
            h = (j+1)%n
            u0,u1 = i/count,(i+1)/count
            coords=[uv(tile,u0,j/n),uv(tile,u1,j/n),uv(tile,u1,(j+1)/n),uv(tile,u0,(j+1)/n)]
            m.face((a[h],b[h],b[j],a[j]),coords[::-1],color)
    for side,row in enumerate((ids[0],ids[-1])):
        for j in range(n//2-1):
            f=(row[j],row[j+1],row[n-2-j],row[n-1-j])
            m.face(f if side else f[::-1],rectangle(tile),color)


def camp(m, level, player):
    yurt(m,(0.,0.,-.36),1.93,level,player,.01,.99,True)
    standard(m,level)
    outer = [(-5.83,.02,1.08,-.46),(-4.34,-2.78,.968,.21),(-.54,-3.731,.936,-1.3),
             (3.03,-2.74,1.04,.05),(5.89,-.273,1.073,-1.31),
             (3.42,2.34,.958,-.418),(-5.43,2.89,.94,.7)]
    # Keep each entrance outside other felt walls, the fence and the stall in every LOD.
    huts = outer+[(0.,-.36,1.93,.01)]
    for i,(x,z,k,yaw) in enumerate(huts):
        for width in [-.35,0.,.35]:
            for d in (1.09,1.55,2.05):
                a = x+k*(sin(yaw)*d+cos(yaw)*width)
                b = z+k*(cos(yaw)*d-sin(yaw)*width)
                assert not (a>=5.05 and b>=1.29), (i,"pen",a,b)
                assert not (-3.48<=a<=-.85 and 2.62<=b<=4.76), (i,"market",a,b)
                for j,(cx,cz,r,_) in enumerate(huts):
                    if i==j:
                        continue
                    assert (a-cx)**2+(b-cz)**2 > (r*1.11)**2, (i,j,a,b)
    for i,(x,z,k,yaw) in enumerate(outer):
        if not player and i in [0,2]: continue
        yurt(m,(x,0,z),k,level,False,yaw,1.-.057*((i+1)%4),False,i+4)
    chest(m,-2.235,1.72,-.16,level)
    if level<2:
        vessel(m,-2.96,1.52,.214,.646,level,HIDE,.94)
        vessel(m,-2.794,1.9,.157,.417,level,HIDE,1.)
        for i,h in enumerate([.16,.16,.38]):
            z = (1.25,1.58,1.43)[i]
            m.pole((-3.491,h,z),(-4.71,h,z-.11),.166,[RUG,MADDER,LAKE][i],.95,12)
    if not player:
        flock(m,level)


def author():
    material = begin()
    for level,grade in enumerate(("Near","Village","Far")):
        for name,fn in [("Royal",lambda g,l: camp(g,l,True)), ("Clan",lambda g,l: camp(g,l,False)),
                        ("Stall",stall), ("Fold",fence), ("Flock",flock)]:
            m = Sculpt()
            fn(m,level)
            m.finish(name+grade, (100000,30000,9000)[level], material)
    export("ordas")


if __name__=="__main__":
    author()
