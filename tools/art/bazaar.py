"""Civilians for the markets, houses and irrigation path. The potter works at a fixed wheel."""
from math import cos, sin, tau, pi, sqrt
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Vector, ORIGIN, UP, RIGHT, BACK, rx, ry, rz, scale_tint, begin, export
from materials import CLOTH, HIDE, STEEL, GLAZE, CEDAR, FELT, RUG, WOOL, COAT, MADDER
from rig import Skin, Rig, bend, offset, rotate_to, mid_joint, mix, by_height, retain
from warrior import boot, visage, SKIN, SLEEVE, BRASS, BEARD
from horse import TEAM, TRIM, LINEN
from infantry import BASE, joints, motion as gait, LEGS
from rural import amphora, clay_radius

RIM = "d8aa67"
WRAP = "e2ceb1"
POT = Vector((.39, .977, .0))
# Stool is .458 high and .52 behind the wheel centre. A 0.748-scale
# occupant sits with the hip joint .11 above it, boots planted at zero.
SIZE=.748
SIT=.568/SIZE-BASE.y
WHEEL=.52/SIZE


def arm(side):
    return (Vector((.007,1.34,.194*side)),Vector((.119,1.039,.322*side)),
            Vector((.393,1.097,.191*side)))


def skeleton():
    r=Rig()
    r.add("Trunk",BASE,BASE+UP*.123)
    r.add("Seat",BASE,BASE+UP*.161,"Trunk")
    r.add("Chest",BASE+UP*.131,BASE+UP*.562,"Seat")
    r.add("Rider",BASE+UP*.619,BASE+UP*.941,"Chest")
    r.add("Parcel",POT,POT+UP*.331,"Trunk")
    for name,side in LEGS:
        a,b,c=joints(side)
        r.add(name+"Thigh",a,b,"Trunk")
        r.add(name+"Shin",b,c,name+"Thigh")
        r.add(name+"Foot",c,c+Vector((.165,-.062,0.)),name+"Shin")
        a,b,c=arm(side)
        r.add(name+"Upper",a,b,"Chest")
        r.add(name+"Forearm",b,c,name+"Upper")
        r.add(name+"Hand",c,c+RIGHT*.103,name+"Forearm")
    r.build("People")
    return r


def head(m,k,scarf):
    visage(m,k,whiskers=not scarf)
    n=(16,10)[k]
    with m.bind("Rider"):
        for sign in [-1.,1.]:
            m.egg((-.012,.693,.093*sign),(.017,.031,.012),CLOTH,SKIN,(7,5)[k],4)
        if scarf:
            shawl=[(.461,.081,.147,-.092),(.499,.129,.184,-.087),(.549,.132,.157,-.078),
                   (.639,.116,.117,-.051),(.733,.124,.127,-.041),(.81,.117,.114,-.029),
                   (.879,.092,.091,-.01),(.91,.047,.053,-.011)]
            m.lathe(ORIGIN,shawl,CLOTH,WRAP,n)
            with m.local((-.016,.77,0.),rotation=rz(.113)):
                m.lathe(ORIGIN,[(-.004,.149,.137),(.043,.135,.132),(.069,.127,.127)],
                        RUG,"fbead2",n)
                m.torus((0,.046,.0),.136,.008,STEEL,RIM,n,4)
            for side in [-1.,1.]:
                m.pipe([(-.021,.861,side*.092),(.043,.771,side*.101),
                        (.062,.678,side*.088),(.048,.618,side*.09),(.082,.569,side*.097)],
                       [.03,.021,.019,.023,.019],CLOTH,"ffebc8",6)
            if not k:
                for height,radius in [(.506,.172),(.539,.157)]:
                    m.torus((-.066,height,.0),radius,.008,CLOTH,RIM,14,4)
        else:
            m.lathe(ORIGIN,[(.704,.124,.123,-.023),(.749,.153,.143,-.015),
                           (.801,.132,.133,-.008),(.893,.11,.112,-.002),
                           (.966,.043,.046,.027)],FELT,.652,n)
            m.lathe(ORIGIN,[(.701,.136,.123,-.02),(.73,.158,.144,-.017),(.79,.154,.149,-.01),
                            (.81,.137,.14,-.006)],WOOL,.271,n)
            m.lathe(ORIGIN,[(.789,.157,.149,-.009),(.815,.143,.145,-.003)],CLOTH,TRIM,n)
            if not k:
                m.torus((-.01,.733,.0),.157,.009,CLOTH,RIM,n,4)
                m.egg((.028,.974,0.),(.024,.022,.024),STEEL,BRASS,7,4)


def dress(m,k,scarf,sitting):
    n=(16,10)[k]
    with m.bind("Seat"):
        hem=-.056 if sitting else (-.283 if scarf else -.198)
        rows=[(hem,.269,.289,-.021),(hem+.086,.233,.274,-.023),
              (-.027,.201,.227,-.018),(.079,.148,.199),(.182,.135,.176)]
        if sitting: rows=[(hem,.223,.26,-.026),(.047,.167,.223),(.172,.134,.186)]
        m.lathe(ORIGIN,rows,CLOTH,TRIM if sitting else TEAM,n)
        m.lathe(ORIGIN,[(hem,.272,.292,-.021),(hem+.041,.258,.286,-.021)],RUG,1.,n)
        m.lathe(ORIGIN,[(.077,.164,.207),(.115,.154,.204),(.163,.142,.189)],MADDER,.83,n)
        if not k:
            for i in range(4):
                a=.11+i*.713
                m.egg((.157*cos(a),.121,.202*sin(a)),(.013,.016,.012),STEEL,RIM,6,4)
    with m.bind("Chest"):
        robe=[(.131,.144,.181),(.23,.146,.18),(.289,.159,.193),
              (.418,.163,.218),(.487,.157,.22),(.535,.134,.19),(.554,.102,.139)]
        m.lathe(ORIGIN,robe,CLOTH,TRIM if sitting else TEAM,n)
        m.lathe(ORIGIN,[(.505,.098,.143),(.574,.089,.119),(.591,.082,.109)],CLOTH,LINEN,n)
        for side in [-1.,1.]:
            m.pipe([(.056,.539,.137*side),(.14,.492,.085*side),(.165,.404,.0),
                    (.156,.297,-.067*side),(.126,.168,-.098*side)],.018,CLOTH,
                   TEAM if sitting else TRIM,6)
        if not k:
            for i in range(3):
                m.egg((.166,.244+i*.077,.0),(.013,.02,.018),STEEL,BRASS,6,3)
            if scarf:
                m.pipe([(.013,.548,-.162),(.158,.482,-.096),(.176,.444,0.),
                        (.158,.482,.096),(.013,.548,.162)],.011,STEEL,RIM,6)
                m.egg((.179,.418,.0),(.018,.043,.029),GLAZE,.964,7,5)


def legs(m,k):
    for name,s in LEGS:
        a,b,c=joints(s)
        thigh,shin,foot=name+"Thigh",name+"Shin",name+"Foot"
        with m.bind(by_height([(.383,shin),(.601,thigh),(.817,thigh),(.981,"Seat")])):
            rows=[(.319,.069,.062,.082,c.z),(.421,.088,.072,.114,c.z),
                  (.482,.109,.089,.134,c.z),(.546,.102,.086,.119,c.z),
                  (.663,.112,.093,.076,c.z),(.787,.118,.103,.035,c.z),
                  (.901,.123,.112,.021,c.z),(.946,.097,.08,.0,c.z)]
            m.lathe(ORIGIN,retain(rows,k),CLOTH,"59473d",(10,7)[k])
        with m.bind(by_height([(.094,foot),(.16,shin)])):
            boot(m,k,c,s,False)


def arms(m,k):
    for name,s in LEGS:
        a,b,c=arm(s)
        upper,fore,palm=name+"Upper",name+"Forearm",name+"Hand"
        n=(10,7)[k]
        with m.bind(upper):
            m.egg(a,(.092,.099,.083),CLOTH,TEAM,n,5)
            m.pole(a,b,.103,CLOTH,SLEEVE,n,end=.084)
            m.egg(b,(.079,.084,.081),CLOTH,SLEEVE,n,5)
            m.pole(a.lerp(b,.22),a.lerp(b,.39),.104,CLOTH,TRIM,n,end=.099)
        with m.bind(fore):
            m.pole(b,c,.078,CLOTH,TEAM,n,end=.061)
            m.pole(b.lerp(c,.651),b.lerp(c,.876),.076,CLOTH,TRIM,n,end=.071)
            if not k:
                m.pole(b.lerp(c,.727),b.lerp(c,.763),.077,CLOTH,RIM,n)
        with m.bind(palm):
            m.egg(c,(.053,.05,.038),CLOTH,SKIN,8,5)
            m.egg(c+Vector((.019,.036,-s*.026)),(.029,.027,.027),CLOTH,SKIN,6,4)
            if not k:
                for j in range(4):
                    m.egg(c+Vector((.038,(j-1.5)*.017,-s*.009)),
                          (.037,.012,.024),CLOTH,SKIN,6,3)


def goods(m,k,scarf):
    with m.bind("Parcel"):
        with m.local(POT):
            if not scarf:
                amphora(m,ORIGIN,.455,k,True)
                if not k: m.lathe(ORIGIN,[(.42,.066),(.431,.067)],HIDE,.25,11)
            else:
                loops=[(.023,.148),(.04,.152),(.127,.181),(.16,.185),(.157,.163),(.11,.147)]
                m.lathe(ORIGIN,loops,CEDAR,1.,(17,11)[k])
                for j in range(3 if k else 7):
                    y=.046+j*(.05 if k else .017)
                    m.torus((0,y,0),.156+.311*(y-.046),.009,CLOTH,"be8542",15,4)
                for j in range(3):
                    y=.141+.039*j
                    m.egg((.0,y,.0),(.146,.034,.146),CLOTH,"f2b966",13,5,rz(.041*j))
                    if not k: m.torus((0,y+.023,0),.082,.013,CLOTH,"e7a553",13,4)


def reach(out,name,s,target,rotation):
    a,b,c=arm(s)
    shoulder=out["Chest"]@a
    vector=target-shoulder
    d=vector.length
    axis=vector/d
    ab,bc=(a-b).length,(b-c).length
    assert abs(ab-bc)<d<ab+bc-.002, (name,"reach",d,ab+bc)
    mid=(ab*ab-bc*bc+d*d)/2./d
    guide=Vector((-.47,-1.,s*.51))
    side=(guide-axis*guide.dot(axis)).normalized()
    elbow=shoulder+mid*axis+side*sqrt(ab*ab-mid*mid)
    out[name+"Upper"]=rotate_to(a,b,shoulder,elbow)
    out[name+"Forearm"]=rotate_to(b,c,elbow,target)
    out[name+"Hand"]=offset(target-c)@bend(c,rotation)
    assert ((out[name+"Hand"]@c)-target).length<.0001


def carry(t,walking):
    out=gait(t,walking)
    r=t*tau
    # Counter-rotate a load held in two hands against the stride.
    body=out["Chest"]
    p=body@(POT-UP*.11)
    x=.393+(.016 if walking else .05)*sin(r*2)
    height=1.006+.66*(p.y-.867)+.009*cos(r*3.) if walking else 1.0+.031*cos(r*2.)
    swing=ry((.063 if walking else .149)*sin(r))
    turn=rz(.027*cos(r*2))
    shift=Vector((x,height,.045*sin(r+.214)))
    out["Parcel"]=offset(shift-POT)@bend(POT,swing@turn)
    if not walking:
        out["Rider"]=out["Rider"]@bend(BASE+UP*.62,ry(.251*sin(r*2.))@rz(-.176+.14*cos(r)))
    for name,s in LEGS:
        target=out["Parcel"]@arm(s)[2]
        reach(out,name,s,target,swing@turn@ry(.307*s))
    return out


def pivot(t):
    # The figure turns in place by pi in the game. Reproject each planted
    # boot into the rotating chest frame until the other boot has landed.
    out=carry(t,False)
    for index,(name,s) in enumerate(LEGS):
        floor_turn=.0
        lift=.0
        for slot in range(index,6,2):
            target=min(1.,(slot+1.5)/6.) if slot<4 else 1.
            v=min(1.,max(.0,t*6.-slot))
            floor_turn+=(target-floor_turn)*v*v*(3.-2.*v)
            lift+=.066*sin(pi*v)**2
        rot=ry(pi*(floor_turn-t))
        hip,knee,ankle=joints(s)
        origin=out["Trunk"]@hip
        at=rot@(ankle+.092*RIGHT*s)+UP*lift
        elbow=mid_joint(origin,at,(hip-knee).length,(ankle-knee).length,1.)
        out[name+"Thigh"]=rotate_to(hip,knee,origin,elbow)
        out[name+"Shin"]=rotate_to(knee,ankle,elbow,at)
        out[name+"Foot"]=offset(at-ankle)@bend(ankle,rot)
    return out


def shape(t):
    phase=t*tau
    out={}
    trunk=offset((.0,SIT,.0))
    out["Trunk"]=out["Seat"]=trunk
    for name,s in LEGS:
        hip,knee,foot=joints(s)
        pos=hip+UP*SIT
        ankle=foot+Vector((.328+s*.047,0.,.127*s))
        elbow=mid_joint(pos,ankle,(hip-knee).length,(foot-knee).length,1.)
        out[name+"Thigh"]=rotate_to(hip,knee,pos,elbow)
        out[name+"Shin"]=rotate_to(knee,foot,elbow,ankle)
        out[name+"Foot"]=offset(ankle-foot)@bend(foot,ry(-.213*s))
    lift=cos(phase*3.)*.5+.5
    lean=.443+.112*lift+.036*sin(phase)
    out["Chest"]=trunk@bend(BASE,rz(-lean)@ry(.072*sin(phase)))
    out["Rider"]=out["Chest"]@bend(BASE+UP*.629,rz(-.106+.129*cos(phase))@ry(.104*sin(2*phase)))
    # The pot has a wide belly and a narrow neck. Hands travel together at
    # slightly unequal heights along its two sides, above the spinning wheel.
    for name,s in LEGS:
        h=.574+.193*lift+.034*s
        radius=(clay_radius(h)+.028)/SIZE
        angle=.487+s*.058*sin(phase*4.)
        x=WHEEL-radius*sin(angle)
        y=(.641+h*.536)/SIZE
        reach(out,name,s,Vector((x,y,radius*cos(angle)*s)),ry(-angle*s)@rz(.38-.31*lift))
    return out


def quality():
    error=.0
    for i in range(301):
        t=i/300.
        a=carry(t,True)
        for name,s in LEGS:
            c=arm(s)[2]
            error=max(error,(a["Parcel"]@c-a[name+"Hand"]@c).length)
        carry(t,False)
        turn=pivot(t)
        if i>0:
            before=pivot((i-1)/300.)
            name,s=LEGS[1-min(5,(i-1)//50)%2]
            foot=joints(s)[2]
            step=ry(pi*t).to_4x4()@turn[name+"Foot"]@foot
            prev=ry(pi*(t-1/300.)).to_4x4()@before[name+"Foot"]@foot
            assert (step-prev).length<.00002
        work=shape(t)
        for name,s in LEGS:
            toe=joints(s)[2]-UP*.082
            floor=work[name+"Foot"]@toe
            assert abs(floor.y)<.00001 and abs(floor.z)>.17
            palm=work[name+"Hand"]@arm(s)[2]
            assert .84<palm.y*SIZE<1.12
            h=(palm.y*SIZE-.641)/.536
            contact=sqrt((palm.x-WHEEL)**2+palm.z**2)*SIZE
            assert abs(contact-clay_radius(h)-.028)<.00001
    print("Potter boots on ground, hands at wheel for 301 samples")
    print("Grip error over 301 frames",error)
    assert error<.0002


def author():
    mat=begin()
    quality()
    r=skeleton()
    for k,suffix in enumerate(("Near","Village")):
        for role in ("Baker","Trader","Potter"):
            scarf=role=="Baker"
            seated=role=="Potter"
            m=Skin()
            with m.local(BASE):
                dress(m,k,scarf,seated)
                head(m,k,scarf)
            arms(m,k)
            legs(m,k)
            if not seated: goods(m,k,scarf)
            m.attach(r,role+suffix,(8200,4100)[k],mat)
    r.clip("Carry",36,lambda t:carry(t,True))
    r.clip("Wait",207,lambda t:carry(t,False))
    r.clip("Shape",258,shape)
    r.clip("Pivot",66,pivot)
    export("bazaar",True,export_animation_mode="ACTIONS",export_frame_range=False)


if __name__=="__main__":
    author()
