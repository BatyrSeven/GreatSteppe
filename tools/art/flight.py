"""Original small birds for the high passes and the two migrating seasons."""
from math import cos, sin, pi, tau
from pathlib import Path
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Vector, ORIGIN, UP, RIGHT, BACK, rx, ry, rz, frame, scale_tint, begin, export
from materials import CLOTH, COAT, HIDE
from rig import Skin, Rig, bend, offset, mix, saturate


ROOT=Vector((.071,.036,.054))
ELBOW=Vector((.034,.063,.265))
WRIST=Vector((.138,.041,.481))
FAN=Vector((-.154,.002,.0))
NECK=Vector((.115,.017,.0))
HEAD=Vector((.521,.068,.0))
SIDES=[("Left",-1),("Right",1)]


def bilateral(v,s):
    return Vector((v.x,v.y,v.z*s))


def skeleton():
    r=Rig()
    r.add("Trunk",ORIGIN,NECK)
    r.add("Fan",FAN,(-.436,.0,.0),"Trunk")
    r.add("Neck",NECK,HEAD,"Trunk")
    r.add("Head",HEAD,HEAD+RIGHT*.138,"Neck")
    for name,s in SIDES:
        a,b,c,d=(bilateral(v,s) for v in [ROOT,ELBOW,WRIST,Vector((.068,.0,.861))])
        r.add(name+"Upper",a,b,"Trunk")
        r.add(name+"Fore",b,c,name+"Upper")
        r.add(name+"Hand",c,d,name+"Fore")
    r.build("Pinions")
    return r


def plumage(m,a,b,width,tint,lod,rise=.0,tip=None):
    # A thin lenticular vane. Overlap its neighbours at the quill. The tip
    # is displaced toward the upper surface to catch the sun during a bank.
    a,b=Vector(a),Vector(b)
    span=b-a
    assert span.length>.03
    mat=frame(span,span.cross(UP).normalized())
    profile=[(.0,.32),(.53,1.),(.941,.573),(1.,.082)] if not lod else [(.0,.362),(.716,1.),(1.,.16)]
    dyes=None
    if tip is not None:
        dyes=[tint]+[tip]*(len(profile)-1)
    with m.local(a,rotation=mat):
        m.lathe(ORIGIN,[(t*span.length,width*k,.0053*k+.00062,.0,rise*t*t) for t,k in profile],
                COAT,tint,4 if lod else 5,grade=dyes is not None,tones=dyes)


def wing(m,s,name,lod,eagle):
    upper,fore,hand=(name+w for w in ("Upper","Fore","Hand"))
    def weights(p):
        z=abs(p.z)
        if z<.119: return mix("Trunk",upper,saturate((z-.018)/.101))
        if z<.361: return mix(upper,fore,saturate((z-.188)/.147))
        return mix(fore,hand,saturate((z-.413)/.138))
    # Closed airfoil with a convex leading edge and a narrow trailing edge.
    cover="a37955" if eagle else "d9e8f7"
    bars="795a43" if eagle else "9eafc9"
    dark="524237" if eagle else "414a59"
    umber="443530" if eagle else "313843"
    span=1. if eagle else .914
    y0=.042
    with m.bind(weights):
        section=[(.03,-.115,.142,.026,.06),(.126,-.142,.157,.047,.047),
                 (.263,-.14,.118,.063,.037),(.476,-.099,.161,.041,.029),
                 (.631,-.047,.151,.013,.018),(.759,-.078,.073,.023,.008)]
        if lod: section=[section[i] for i in (0,2,3,5)]
        rings=[]
        for z,x0,x1,y,r in section:
            mid=.5*(x0+x1)
            n=5 if lod else 8
            ring=[]
            for j in range(n):
                angle=tau*j/n
                x=sin(angle)
                top=-cos(angle)*s
                ring.append(Vector((mid+.5*(x1-x0)*x,y+r*top+.022*x*(1.-x*x),s*z*span)))
            rings.append(ring)
        m.skin(rings,CLOTH,cover,tones=[cover]+[bars]*(len(rings)-2)+[dark],grade=True)
        # Secondaries. Change both the lengths and the overlap along the elbow.
        count=11 if not lod else 5
        for i in range(count):
            f=(i+.37)/count
            reach=.069+f*.496
            top=.033+.013*cos((f-.33)*pi)
            a=(.044,top,reach*s*span)
            b=(-.192-.051*sin(f*pi),.015-.017*f,s*span*(reach+.141*f-.04))
            w=(.047 if not lod else .095)*(.93+.14*f)
            plumage(m,a,b,w,scale_tint(bars,.91+.23*(i%2)),lod,.008,scale_tint(dark,1.14+.172*sin(i*4.1)))
        # Primary feathers leave individual fingers in the outline.
        count=9 if not lod else 5
        for i in range(count):
            f=i/(count-1)
            t=.295+.705*f
            base=Vector((.053+.035*f,y0-.009*t,s*(.432+.097*f)*span))
            end=Vector((-.225+.383*f,.021+.057*f,
                        s*span*(.677+.367*sin(f*2.138)+.013*sin(i*2.1))))
            if not eagle:
                end.z*=.942
                end.x-=.027
            w=(.052 if not lod else .086)*(1.-(.635 if eagle else .561)*f)
            hue=scale_tint(umber,.945+.091*(i%4))
            plumage(m,base,end,w,bars,lod,-.027+.029*f,hue)
        if not lod:
            # Two tiers of coverts pinned into the airfoil at their leading
            # edge. Use the section itself so the tips follow the bent wrist.
            def arch(z):
                for p,q in zip(section,section[1:]):
                    if z<q[0]:
                        t=saturate((z-p[0])/(q[0]-p[0]))
                        return (p[3]+p[4])*(1.-t)+(q[3]+q[4])*t
                return .033
            for row,count in enumerate((16,13)):
                for i in range(count):
                    u=(i+.3)/count
                    x=.091-.025*sin(4.*u)
                    z=.062+.57*u
                    h=arch(z)
                    length=.247-.069*u+.011*cos(i*3.71)-.093*row
                    reach=z+.028+.134*u*u+.018*sin(i*3.71)-row*.027
                    a=(x,h-.013+.007*row,s*z*span)
                    b=(x-length,arch(reach)+.068-.047*row,s*span*reach)
                    tint=scale_tint(cover,.853+.191*sin(3.94*i)+row*.13)
                    rim=scale_tint(bars,1.024+.161*cos(1.396*i)+row*.475)
                    # The middle of each feather arches out above its neighbours.
                    plumage(m,a,b,.037+.006*row,tint,lod,-.109+.076*row,rim)


def body(m,lod,eagle):
    coat="69422c" if eagle else "c2cde0"
    hood="c89961" if eagle else "21283a"
    tip="4c3b2c" if eagle else "292f39"
    neck="a37954" if eagle else "262c3c"
    n=9 if not lod else 6
    lat=6 if not lod else 4
    m.egg((-.016,.0,.0),(.226,.098,.102),COAT,coat,n,lat)
    m.egg((-.005,-.022,.0),(.151,.081,.087),CLOTH,"8c6648" if eagle else "ebf0f8",n,lat)
    with m.bind("Fan"):
        count=9 if not lod else 4
        for i in range(count):
            f=i/(count-1)*2.-1.
            rear=-.51 if eagle else -.351
            plumage(m,(-.109,.017,f*.041),(rear+.039*f*f,.0,.114*f),.034 if not lod else .057,
                     "998169" if eagle else coat,lod,.014,tip)
    centre=Vector((.247,.033,.0)) if eagle else HEAD+RIGHT*.023
    with m.bind("Neck"):
        if eagle:
            m.egg((.163,.03,.0),(.117,.065,.084),COAT,neck,n,lat,rz(.107))
            if not lod:
                for i in range(-3,4):
                    u=i/3.
                    a=(.232,.086-.021*u*u,.05*u)
                    b=(.064+.035*u*u,.101-.026*u*u,.078*u)
                    plumage(m,a,b,.022,hood,lod,-.006,scale_tint(neck,1.19+.22*cos(4.*i)))
        else:
            m.pipe([(.057,.03,.0),(.172,.018,.0),(.299,.034,.0),(.473,.06,.0),HEAD],
                   [.083,.046,.027,.023,.029],COAT,neck,n)
            if not lod:
                for side in (-1,1):
                    plumage(m,(.173,.018,.027*side),(-.014,-.116,.024*side),
                             .025,neck,0,.003)
    with m.bind("Neck" if eagle else "Head"):
        r=.065 if eagle else .042
        m.egg(centre,(r*1.32,r,r*.961),COAT,hood,n,lat)
        if eagle:
            m.pipe([centre+RIGHT*.035,centre+RIGHT*.087,centre+RIGHT*.118-UP*.017,
                    centre+RIGHT*.113-UP*.047],[.036,.024,.016,.003],HIDE,"f7b842",n,
                    tones=["f7b842","e4a652","523a2e","34281f"],grade=True)
        else:
            m.egg(centre+UP*.027,(r*1.03,.023,r*.719),CLOTH,"cad8de",n,lat)
            m.pole(centre+RIGHT*.03,centre+RIGHT*.171-UP*.008,.015,CLOTH,"e5b875",n,.002)
        for s in (-1,1):
            if not eagle and not lod:
                plume=centre+BACK*.039*s+UP*.009
                m.pipe([plume,plume-RIGHT*.068+UP*.014,plume-RIGHT*.169-UP*.011],
                       [.009,.012,.003],CLOTH,"ffffff",5)
            if not lod:
                eye=centre+RIGHT*r*.516+UP*.008+BACK*s*r*.891
                m.egg(eye,(.009,.009,.006),CLOTH,"ea762e",6,4)
                m.egg(eye+BACK*s*.004,(.0065,.006,.004),CLOTH,"110c09",6,3)
    for s in (-1,1):
        if eagle:
            if not lod:
                m.egg((-.09,-.062,.054*s),(.094,.039,.034),COAT,coat,7,4)
                m.pole((-.09,-.052,.059*s),(-.208,-.071,.058*s),.017,HIDE,"edaa32",5)
        else:
            m.pipe([(-.07,-.042,.045*s),(-.234,-.038,.058*s),(-.64,-.025,s*.029)],
                   [.026,.014,.008],CLOTH,"24242c",6 if not lod else 4)
            if not lod:
                for j in (-1,1):
                    m.pole((-.64,-.025,.029*s),(-.723,-.004+j*.009,.029*s+j*.014),
                           .008,CLOTH,tip,4,.002)


def cycle(t,eagle):
    # Golden eagle rides a thermal, interleaving short runs of beats.
    # A crane spends more of its passage in powered flight.
    u=t*tau
    a=u*(21 if eagle else 11)
    if eagle:
        beat=max(0.,(cos(u)-.42)/.58)**1.8
        stroke=.448
    else:
        beat=.763+.237*cos(u)
        stroke=.572
    lift=cos(a)
    trunk=offset(UP*(-.029*lift*beat+.017*sin(u*2.)))@bend(ORIGIN,rz(.016*sin(a)*beat))
    neck=trunk@bend(NECK,rz(.025*lift*beat+.024*sin(2.*u))@ry(.041*sin(u*3.)))
    out={"Trunk":trunk,"Neck":neck,"Head":neck@bend(HEAD,rz(-.019*sin(u))),
         "Fan":trunk@bend(FAN,rz(.039*sin(a+.57)*beat+.029*sin(2.*u))@ry(.057*cos(u)))}
    for name,s in SIDES:
        shoulder=bilateral(ROOT,s)
        elbow=bilateral(ELBOW,s)
        wrist=bilateral(WRIST,s)
        lag=sin(a)
        raised=.089+.036*sin(u*2.)+stroke*beat*lift
        sweep=(.022+.094*lag)*beat
        # Fold on the return stroke. The wrist lags the forearm, then twists
        # back to a broad, nearly flat profile for the downstroke.
        folded=max(0.,-lag)**2*beat
        upper=trunk@bend(shoulder,rx(-s*raised)@ry(-s*sweep))
        fore=upper@bend(elbow,rx(s*(.073-.092*lag*beat))@ry(s*(.336*folded+.041*lag*beat)))
        hand=fore@bend(wrist,rx(s*(.447*folded-.244*lag*beat-.051))
                      @ry(-s*(.497*folded+.044*lift*beat))@rz(.104*lag*beat))
        for joint,p in zip(("Upper","Fore","Hand"),(upper,fore,hand)):
            out[name+joint]=p
    return out


def check(eagle):
    span=[]
    heights=[]
    for j in range(901):
        pose=cycle(j/900.,eagle)
        tips=[]
        for name,s in SIDES:
            for rest,a,b in ((ROOT,"Trunk",name+"Upper"),(ELBOW,name+"Upper",name+"Fore"),
                             (WRIST,name+"Fore",name+"Hand")):
                p=bilateral(rest,s)
                assert (pose[a]@p-pose[b]@p).length<.0001
            tips.append(pose[name+"Hand"]@Vector((.016,.06,s*(1.045 if eagle else .9))))
        span.append((tips[1]-tips[0]).length)
        heights.append(tips[0].y)
    print("Flight","eagle" if eagle else "crane","span",min(span),max(span),
          "heights",min(heights),max(heights))
    assert min(span)>1.16 and max(span)<2.16 and min(heights)<-.23 and max(heights)>.447


def author():
    mat=begin()
    r=skeleton()
    for name,eagle in (("Eagle",True),("Crane",False)):
        check(eagle)
        for k,grade in enumerate(("Near","Village")):
            m=Skin()
            body(m,k,eagle)
            for side,s in SIDES: wing(m,s,side,k,eagle)
            m.attach(r,name+grade,(5800,1920)[k],mat)
    r.clip("Passage",147,lambda t:cycle(t,False))
    r.clip("Soar",270,lambda t:cycle(t,True))
    export("flight",True,export_animation_mode="ACTIONS",export_frame_range=False)


if __name__=="__main__": author()
