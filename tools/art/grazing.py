"""A common flock on a single rig. Coordinates are relative to the lodge, Y up."""
from math import pi, sin, cos, tau
from pathlib import Path
from random import Random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from atelier import Vector, ORIGIN, UP, ry, rx, rz, begin, export
from materials import WOOL, COAT, HIDE, CLOTH
from rig import Skin, Rig, offset, bend, saturate

SPOTS = [(5.88,1.85,-.25,1.01), (6.92,2.31,1.02,.91), (7.827,1.96,.06,.75),
         (5.68,2.68,-1.24,.73), (7.86,2.86,2.58,1.09), (6.53,3.07,-1.89,.98),
         (5.88,3.89,-.65,1.06), (7.16,3.92,-1.74,1.), (7.91,4.23,-2.24,.69),
         (6.45,4.59,.81,.67)]
PRIORITY = [4,1,7,8,0,3,5,2,6,9]
REST = .674
BASE = Vector((.211,.451,0.))
NECK = Vector((.175,.144,0.))
FACE = Vector((.021,.202,0.))
TAIL = Vector((-.305,.435,0.))
BROW = BASE+rz(-REST)@NECK
TIP = BROW+rz(-REST-.93)@FACE


def sheep(m, p, scale, yaw, fleece, level, phase, ram=False):
    """A broad rump, high withers, separated legs and an articulated grazing pose."""
    n = (12,8,5)[level]
    tag = str(phase)
    head = REST
    m.group = "Body"+tag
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
        m.group = "Tail"+tag
        if level<2:
            m.egg((-.318,.38,0),(.071,.107,.076),WOOL,fleece*.93,n-1,4,rz(-.24))
        m.group = "Neck"+tag
        with m.local((.211,.451,0.),rotation=rz(-head)):
            m.lathe(ORIGIN,[(.006,.128),(.122,.136,.115,.074),(.19,.091,.084,.164)],
                    WOOL,fleece,n,hard=True)
            m.group = "Head"+tag
            with m.local((.175,.144,0.),rotation=rz(-.93)):
                m.lathe(ORIGIN,[(-.052,.059),(.019,.108,.097),(.112,.089,.073),(.213,.055,.055)],
                        COAT,hair,n,hard=True)
                if level<2:
                    m.egg((.021,.202,0),(.056,.037,.057),HIDE,.38 if hair>.8 else .225,7,4)
                    m.egg((-.048,.002,0.),(.084,.079,.081),WOOL,fleece,n,5)
                    for side in [-1,1]:
                        m.group = ("Port" if side<0 else "Starboard")+tag
                        m.egg((.052,-.006,side*.113),(.043,.031,.089),COAT,hair,7,4,rx(side*-.35))
                        m.group = "Head"+tag
                        if level==0:
                            m.egg((-.021,.081,.083*side),(.017,.023,.009),HIDE,.025,6,4)
                            if ram:
                                m.pipe([(-.061,.013,.068*side),(-.092,-.061,.119*side),
                                        (.024,-.082,.153*side),(.079,-.006,.157*side),
                                        (.059,.064,.163*side),(.015,.061,.153*side)],
                                       [.041,.044,.04,.036,.023,.009],CLOTH,"c2a17c",6)
        m.group = "Root"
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
    rng = Random(1567)
    for i,(x,z,yaw,size) in enumerate(SPOTS):
        if level==2 and size<.8:
            continue
        start = len(m.palette)
        sheep(m,(x,0,z),size,yaw,rng.uniform(.82,1.) if i!=4 else .58,level,i,ram=i==4)
        # A whole animal shares its count threshold, even across mesh changes.
        weight = (PRIORITY[i]+.5)/10.
        m.palette[start:] = [(r,g,b,weight) for r,g,b,_ in m.palette[start:]]


def smooth(t):
    t = saturate(t)
    return t*t*(3.-2.*t)


def pose(part):
    x,z,yaw,size = SPOTS[part]
    q = offset((x,0.,z))@ry(yaw).to_4x4()
    for i in range(3):
        for j in range(3):
            q[i][j]*=size
    return q


EARS = [(tag,BROW+rz(-REST-.93)@Vector((.052,-.006,side*.071)),side)
        for tag,side in (("Port",-1),("Starboard",1))]
BIND = [pose(i) for i in range(10)]


def skeleton():
    rig = Rig()
    rig.add("Root",ORIGIN,UP)
    for i,q in enumerate(BIND):
        k = str(i)
        rig.add("Body"+k, q@Vector((-.25,.443,0)), q@BASE, "Root")
        rig.add("Tail"+k, q@TAIL, q@Vector((-.342,.308,0.)), "Body"+k)
        rig.add("Neck"+k, q@BASE, q@BROW, "Body"+k)
        rig.add("Head"+k, q@BROW, q@TIP, "Neck"+k)
        for tag,at,side in EARS:
            rig.add(tag+k,q@at,q@(at+Vector((.0,.0,side*.11))),"Head"+k)
    rig.build("Flock")
    return rig


def animate(t):
    out={}
    for i,q in enumerate(BIND):
        # Short paired bites punctuated by an alert look, at different phases.
        u = t*tau
        k = str(i)
        f = u*(2+i%2)+i*2.392
        long = cos(f)+sin(u+i)*.14
        up = smooth((long-.245)*1.84)
        alert = smooth((long-.821)*3.41)
        nibble = sin((22+i%5)*u+i*.847)
        sweep = sin(u*4+i*.934)+sin(u*8+i*.718)*.25
        theta = 1.627 + .071*nibble - up*(1.039+.22*sin(i+u*2)) - .244*alert
        chin = .233+.022*nibble+up*(.342-.873*theta)
        turn = sweep*(.251*up+.112)
        tilt = sin(8*u+i)*.041
        breath = sin((7+i%3)*u+i)*.006
        chest = offset((.0,breath,.0))@bend((-.21,.338,.0),rz(.014*up))
        neck = chest@bend(BASE,ry(turn)@rz(REST-theta))
        head = neck@bend(BROW,rz(-chin)@rx(tilt))
        wag = .592*sin(32*u+i)*smooth(3.*(cos(6*u+4.*i)-.466))
        tail = chest@bend(TAIL,rx(wag)@rz(-abs(wag)*.43))
        back = q.inverted()
        for name,mat in (("Head",head),("Neck",neck),("Body",chest),("Tail",tail)):
            out[name+k] = q@mat@back
        for side_name,p,side in EARS:
            phase = i*2.236+(.41 if side>0 else 0.)
            perk = (.43*sin(31*u+phase)+.14)*smooth(6.*(cos((4+i%2)*u+phase)-.791))
            out[side_name+k] = q@head@bend(p,rx(side*(perk-.28*up)))@back
    return out


def clearance(m):
    import numpy as np
    # Check actual vertices for grounding and clearance, not only the muzzle centres.
    raw = np.asarray(m.points)
    xyz = np.column_stack((raw[:,0],raw[:,2],-raw[:,1],np.ones(len(raw))))
    moving = {key:xyz[ids] for key,ids in m.pins.items() if key!="Root"}
    ground = float("inf")
    rail = float("inf")
    lows = [1.]*10
    highs = [0.]*10
    between = 10.
    edge = 10.
    culprit = None
    for frame in range(240):
        out=animate(frame/240.)
        for key,vertices in moving.items():
            v = vertices@np.asarray(out[key])[:3,:].T
            low = float(v[:,1].min())
            gap = min(v[:,0].min()-5.13,8.48-v[:,0].max(),v[:,2].min()-1.34,5.19-v[:,2].max())
            if low<ground:
                ground=low
                nearest_ground=(key,frame)
            if gap<rail:
                rail=gap
                nearest_rail=(key,frame)
        points = [out["Head"+str(i)]@q@TIP for i,q in enumerate(BIND)]
        for i,p in enumerate(points):
            lows[i] = min(lows[i],p.y)
            highs[i] = max(highs[i],p.y)
            margin=min(p.x-5.13,8.48-p.x,p.z-1.34,5.19-p.z)
            if margin<edge:
                edge=margin
                culprit=(i,list(p))
            for j in range(i):
                between=min(between,(p-points[j]).length)
    print("Muzzle height", min(lows),max(lows),"raised",min(highs),max(highs),
          "spacing",between,"fence",edge,culprit)
    print("Lowest moving vertex",ground,nearest_ground,"fence centre line to vertex",float(rail),nearest_rail)
    assert ground>-.002 and rail>.057
    assert min(lows)>.032 and max(lows)<.084 and min(highs)>.387
    assert between>.19 and edge>.087


def author():
    mat = begin()
    r = skeleton()
    for level,suffix in enumerate(["Near","Village","Far"]):
        m = Skin()
        flock(m,level)
        if not level: clearance(m)
        m.attach(r,"Flock"+suffix,(17000,6500,1400)[level],mat)
    r.clip("Graze",450,animate)
    export("grazing",True,export_animation_mode="ACTIONS",export_frame_range=False)


if __name__=="__main__":
    author()
