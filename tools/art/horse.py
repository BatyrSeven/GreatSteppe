"""Steppe riding horse. One art scale and one articulation for the map and the challenge."""
from math import cos, sin, pi, tau
from pathlib import Path
import sys
from random import Random
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))

from atelier import Vector, ORIGIN, RIGHT, UP, BACK, rx, ry, rz, scale_tint, begin, export
from materials import COAT, CLOTH, CEDAR, STEEL, MADDER, RUG, HIDE, LAKE, FELT, WOOL
from steppe import BRASS, ROPE
from rig import Skin, Rig, Leg, bend, offset, mix, stride, contour, strand, retain

TROT = 2.08
GALLOP = 3.52
FRONT = [(.608,1.183,.175),(.363,.877,.175),(.603,.514,.175),(.531,.142,.175),(.707,.028,.175)]
HIND = [(-.554,1.278,.183),(-.312,.938,.183),(-.678,.542,.183),(-.661,.144,.183),(-.483,.028,.183)]
LEGS = [Leg(name+side,s,front,points) for name,front,points in [("Front",1,FRONT),("Hind",-1,HIND)]
        for side,s in [("Right",1),("Left",-1)]]
BAY = (1.,1.,1.,.617)
SOOT = "38271f"
DARK = "33232a"
RAW = "a27156"
COPPER = "d7a05f"
LINEN = "e2cd9e"
PEWTER = "b0bfcb"
TEAM = (1.,1.,1.,.452)
TRIM = (1.,1.,1.,.531)
WITHERS = Vector((.424,1.289,0.))
POLL = Vector((.964,1.862,0.))
TAIL = Vector((-.848,1.309,0.))
FLY = Vector((-1.091,.901,0.))
FAN = Vector((-1.163,.607,0.))
LOCKS = ("FanL","FanC","FanR")
SEAT = Vector((-.094,1.501,0.))
CORE = SEAT+Vector((0.,.138,0.))
GAZE = SEAT+Vector((.017,.619,0.))
LOOSE = SEAT+Vector((-.196,.323,0.))
GRIP = SEAT+Vector((.352,.29,.408))
SHOULDER = SEAT+Vector((0.,.45,.209))
ELBOW = SEAT+Vector((-.061,.591,.433))
HIGH_HAND = SEAT+Vector((.141,.887,.395))
REINS = SEAT+Vector((.344,.264,-.175))
FEATHER = GAZE+Vector((-.048,.385,0.))


def skeleton(duel=False):
    rig=Rig()
    rig.add("Trunk",(0,1.114,0),(.527,1.17,0))
    rig.add("Neck",WITHERS,POLL,"Trunk")
    rig.add("Head",POLL,(1.4,1.57,0),"Neck")
    rig.add("Tail",TAIL,FLY,"Trunk")
    rig.add("Switch",FLY,(-1.18,.35,0.),"Tail")
    if duel:
        for i,key in enumerate(LOCKS):
            rig.add(key,FAN,(-1.28,.277,(i-1)*.074),"Switch")
    for leg in LEGS: leg.setup(rig)
    rig.add("Seat",SEAT,CORE,"Trunk")
    rig.add("Chest",CORE,GAZE,"Seat")
    rig.add("Rider",GAZE,FEATHER,"Chest")
    rig.add("Plume",FEATHER,FEATHER+Vector((-.38,.073,0.)),"Rider")
    rig.add("Cloak",LOOSE,LOOSE+Vector((-.296,-.143,0.)),"Chest")
    grip = HIGH_HAND if duel else GRIP
    if duel:
        rig.add("UpperArm",SHOULDER,ELBOW,"Chest")
        rig.add("Forearm",ELBOW,HIGH_HAND,"UpperArm")
    rig.add("Grip",grip,grip+Vector((.019,.189,0.)),"Forearm" if duel else "Chest")
    rig.add("Rein",REINS,REINS+Vector((.117,.015,0.)),"Chest")
    rig.build("Horseman")
    return rig


def motion(t,gait):
    a = t*tau
    if gait=="trot":
        body = offset((0.,.032*cos(2.*a+.739)-.024, .011*sin(a)))
        body @= bend((0.,1.106,0.),rx(.029*sin(a+.082)) @ rz(.011*cos(2.*a)))
        crane = .027*cos(2.*a+.854)
        turn = .028*sin(a)
        rider = .026*(1.+cos(2.*a-.272))
        sway = .049*sin(2.*a+.412)
        wag = .216*sin(a+.431)
        flick = -.269+.151*cos(2.*a)
        lean = -.143
    elif gait=="gallop":
        body = offset((0.,-.036+.038*cos(a+.526), .006*sin(a)))
        body @= bend((0.,1.18,0.),rx(.013*sin(a)) @ rz(.079*sin(a-.408)))
        crane = -.133+.067*sin(a+2.912)
        turn = .0
        rider = .049+.036*cos(a-.674)
        sway = .062*sin(a+.064)
        wag = .093*sin(a-.531)
        flick = -.933+.094*cos(a-.441)
        lean = -.291
    else:
        body = offset((0.,.008*sin(a),.0))
        crane = -.041+.047*sin(a-.174)
        turn = .123*cos(a-.411)+.055*cos(a*2.)
        rider = .004*(1.+cos(a))
        sway = .014*sin(a)
        wag = .503*sin(5.*a)*(.5+.5*sin(a))**6
        flick = -.065-.3*abs(wag)
        lean = -.063
    out = {"Trunk":body}
    for leg in LEGS:
        if gait=="gallop":
            # Hind pair, leading forehand, suspension. Contacts are staggered.
            contact = (.311 if leg.front==1 else .0)+(.137 if leg.side<0 else .0)
            phase = (t-contact)%1.
            dx,lift,u = stride(phase,GALLOP,.244,.349 if leg.front==1 else .221)
            # Extend the far ends of the swing. Gather the feet under
            # the belly on different arcs without crossing the cannons.
            arc = sin(tau*u)
            if leg.front==1:
                dx -= (.108-.194*arc)*arc*sin(pi*u)
                lift *= 1.+.164*arc
            else:
                dx -= (.159+.194*arc)*arc*sin(pi*u)
                lift *= 1.-.218*arc
        elif gait=="trot":
            phase=(t+.5*(leg.front*leg.side<0))%1.
            dx,lift,u = stride(phase,TROT,.397,.219)
            dx += leg.front*.046*sin(pi*u)**1.43
        else:
            dx,lift,u=0.,0.,0.
        roll = sin(u*pi)
        pitch = -.581*roll*cos(u*pi)-.301*roll
        # Keep both ends of the horseshoe above the soil during toe-off.
        pitch = min(lift/.039,max(-lift/.166,pitch))
        aim = leg.d+Vector((dx,lift,leg.side*.026*roll))
        leg.animate(out,body,aim,pitch,.286*roll)
    out["Neck"] = body @ bend(WITHERS,rz(crane) @ ry(turn*.696))
    out["Head"] = out["Neck"] @ bend(POLL,rz(-crane*.653) @ ry(turn*.453))
    out["Tail"] = body @ bend(TAIL,rx(wag) @ rz(flick))
    if gait=="gallop":
        # Three delayed waves keep the free ends from moving as one slab.
        out["Switch"] = out["Tail"] @ bend(FLY,rz(-.112*sin(a-.831)) @ rx(.48*wag))
        for i,key in enumerate(LOCKS):
            cross = .072*sin(2.*a-1.817+.739*i)
            lift = .141*sin(a-2.471-.83*i)+.061*(i-1)
            out[key] = out["Switch"] @ bend(FAN,rz(lift) @ rx(cross))
    else:
        out["Switch"] = out["Tail"] @ bend(FLY,rz(-.217*sin(a-.329)) @ rx(.44*wag))
    out["Seat"] = body @ offset((0.,rider,0.))
    out["Chest"] = out["Seat"] @ bend(CORE,rz(lean+sway))
    look = .213*cos(a-.112) if gait=="rest" else -.011*cos(a)
    out["Rider"] = out["Chest"] @ bend(GAZE,rz(-.711*lean-sway*.409) @ ry(look))
    out["Plume"] = out["Rider"] @ bend(FEATHER,rz(.13*sin(a+.354)) @ ry(.169*cos(2.*a)))
    out["Cloak"] = out["Chest"] @ bend(LOOSE,rz(sway-.135*(gait!="rest")) @ ry(.093*cos(a-.451)))
    out["Grip"] = out["Chest"] @ bend(HIGH_HAND if gait=="gallop" else GRIP,rz(-lean-.612*sway))
    out["Rein"] = out["Chest"] @ bend(REINS,rz(-lean-.511*sway))
    return out


def animate(rig,duel=False):
    for i in range(401):
        motion(i/400.,"trot")
        motion(i/400.,"gallop")
    if not duel:
        rig.clip("Rest",126,lambda t:motion(t,"rest"))
        rig.clip("Pace",30,lambda t:motion(t,"trot"))
    else:
        rig.clip("Gallop",42,lambda t:motion(t,"gallop"))


def barrel(m,k):
    # Long thorax and tucked flank, sloping croup and raised withers.
    profile=[(-.927,1.197,.06,.089,.0),(-.887,1.182,.172,.187,.0),
             (-.821,1.172,.248,.251,.0),(-.706,1.158,.309,.312,.0),
             (-.539,1.149,.325,.324,.0),(-.417,1.145,.307,.292,.0),
             (-.306,1.118,.309,.284,.0),(-.214,1.096,.333,.316,.0),
             (-.063,1.072,.359,.338,.0),(.094,1.068,.384,.343,.0),
             (.22,1.078,.393,.337,.0),(.34,1.101,.394,.32,.0),
             (.441,1.12,.38,.29,.0),(.538,1.119,.354,.274,.0),
             (.644,1.125,.303,.249,.0),(.721,1.136,.227,.21,.0),
             (.786,1.166,.143,.139,.0),(.797,1.171,.047,.061,.0)]
    contour(m,retain(profile,k),COAT,BAY,(20,12,8,32)[k])


def limb(m,k,leg):
    a,b,c,d=leg.a,leg.b,leg.c,leg.d
    n=(11,8,5,18)[k]
    def row(p,dx,w,h):
        return (p.y,w,h,p.x+dx,p.z)
    fore=leg.front==1
    limb_weights=leg.weights()
    def weights(p):
        if fore or p.y<=1.013: return limb_weights(p)
        # The top of the haunch follows the pelvis. Otherwise its trailing
        # edge rotates up through the coat beside the dock on extension.
        return mix(leg.bones[0],"Trunk",(p.y-1.013)/.25+max(.0,-p.x-.591)*.668)
    with m.bind(weights):
        # Short pasterns and cannon bones that narrow at mid-shaft.
        profile=[row(d.lerp(c,-.182),.047,.043,.041),
                 row(d.lerp(c,-.067),.016,.043,.039),
                 row(d,-.005,.052,.047),
                 row(d.lerp(c,.108),-.005,.044,.037),
                 row(d.lerp(c,.211),.003,.035,.031),
                 row(d.lerp(c,.546),.001,.032,.026),
                 row(d.lerp(c,.782),.003,.038,.034),
                 row(d.lerp(c,.897),0.,.05,.043),
                 row(c,-.009 if fore else -.021,.065,.052),
                 row(c.lerp(b,.119),.0,.064,.048),
                 row(c.lerp(b,.34),.004,.082,.057),
                 row(c.lerp(b,.64),.008,.114,.081),
                 row(c.lerp(b,.816),.011,.126,.092),
                 row(b,.018,.136,.104),
                 row(b.lerp(a,.218),.019,.159,.117),
                 row(b.lerp(a,.464),.012,.182,.146),
                 row(b.lerp(a,.696),.004,.201,.159),
                 row(a,-.033,.193,.156),
                 row(a.lerp(b,-.269),-.072,.153,.121),
                 row(a.lerp(b,-.442),-.092,.102,.089),
                 row(a.lerp(b,-.511),-.105,.029,.043)]
        if not fore:
            # The gaskin broadens into the haunch, carrying the stifle
            # forwards under the flank. No separate fixed rump over the leg.
            profile[10:]=[
                row(c.lerp(b,.313),-.011,.093,.065),
                row(c.lerp(b,.571),-.03,.128,.084),
                row(c.lerp(b,.787),-.056,.166,.103),
                row(b,-.085,.211,.123),
                row(b.lerp(a,.213),-.103,.253,.133),
                row(b.lerp(a,.427),-.116,.281,.145),
                row(b.lerp(a,.695),-.093,.294,.151),
                row(a,-.076,.276,.142),
                row(a.lerp(b,-.157),-.053,.197,.113),
                row(a.lerp(b,-.237),-.042,.143,.077),
                row(a.lerp(b,-.286),-.04,.056,.043)]
        indices=((0,1,2,4,5,7,8,9,11,13,15,16,17,19,20),(0,2,5,8,11,13,15,17,19),
                 (0,3,8,13,16,18),tuple(range(len(profile))))[k]
        profile=[profile[i] for i in indices]
        shades=[scale_tint(BAY,min(1.,max(.229,(p[0]-.26)*1.801))) for p in profile]
        m.lathe(ORIGIN,profile,COAT,BAY,n,tones=shades,grade=k<0)
        if k<=0:
            # Fetlock and a rounded knee covering the moving transition.
            m.egg(c+Vector((-.006 if fore else -.024,0.,.0)),(.068,.062,.055),
                  COAT,scale_tint(BAY,.51),10,5)
    with m.bind(leg.bones[-1]):
        with m.local(d):
            shoe=[(-d.y,.081,.061,.059),(.014-d.y,.085,.066,.057),(.076-d.y,.069,.059,.036),
                  (.083-d.y,.058,.049,.033)]
            m.lathe(ORIGIN,shoe,HIDE,.36,n,layers=[STEEL,HIDE,COAT],
                    tones=[.612,.479,scale_tint(BAY,.336)],hard=True)
            if k<0:
                for side in [-1.,1.]:
                    for j in range(3):
                        with m.local((.057,-d.y,0.),rotation=ry(side*(j*.44+.17))):
                            m.pole((0.,.017,.053),(0.,.017,.068),.005,STEEL,.771,5)


def sweeping_tail(m):
    # Three moving layers. The dock barely moves within the coarse hair,
    # while the ends sweep aft at different phases in the relative wind.
    rng=Random(821)
    for j in range(31):
        turn=j*2.39996
        spread=.046+.059*(j%7)/6.
        u=spread*cos(turn)
        v=spread*sin(turn)
        key=LOCKS[j%3]
        def weights(p):
            if p.y>.79: return mix("Switch","Tail",(p.y-.79)/.235)
            return mix(key,"Switch",(p.y-.501)/.229)
        with m.bind(weights):
            w=rng.uniform(.018,.041) if j>0 else .069
            short=rng.uniform(-.072,.154)
            phase=rng.uniform(-pi,pi)
            path=[(-.815+u*.115,1.342,v*.321),(-.941+u*.55,1.307,v*.817),
                  (-1.035+u*.836,1.164,v),(-1.083+u,.964,v*1.093)]
            for i in range(1,7):
                t=i/6.
                x=-1.083-.201*t-.007*sin(5.1*t)
                x+=u*(1.+.686*t)+.033*t*cos(t*6.77+phase)
                y=.964-(.732-short)*t
                z=v*(1.+.624*t)+.044*t*sin(6.3*t+phase)
                path.append((x,y,z))
            color=scale_tint("694639",rng.uniform(.417,1.36))
            m.pipe(path,[w*r for r in [.42,1.,1.186,1.11,1.,.93,.822,.611,.366,.039]],COAT,color,5)


def tail(m,k):
    if k<0:
        sweeping_tail(m)
        return
    n=(10,8,5)[k]
    def weights(p): return mix("Switch","Tail",(p.y-.793)/.207)
    with m.bind(weights):
        path=[(-.774,1.338,0.),(-.913,1.322,0.),(-1.009,1.182,0.),
              (-1.093,.941,0.),(-1.109,.737,.012),(-1.107,.514,.021),(-1.184,.337,.024)]
        m.pipe(path,[.074,.093,.1,.092,.083,.051,.012],COAT,SOOT,n)
        rng=Random(821)
        for j in range((13,5,1)[k]):
            ang=j*2.387
            w=rng.uniform(.017,.048) if k==0 else .052
            x=rng.uniform(.016,.109)*cos(ang)
            z=.083*sin(ang)
            delta=rng.uniform(-.118,.15)
            locks=[(-.819+x*.278,1.351,z*.681),(-.941+x*.569,1.292,z),
                   (-1.038+x,1.146,z),(-1.102+x,.944,z),
                   (-1.153+x,.691,z*1.47),(-1.155+x+delta*.209,.431+delta,z*1.61),
                   (-1.264+x+delta,.272+delta,z*1.557+.022)]
            m.pipe(locks,[w*.576,w,w,w,w*1.074,w*.69,w*.091],COAT,
                   scale_tint("563425",rng.uniform(.435,1.198)),5)


def neck(m,k):
    def weights(p):
        slope=p.y-1.091+.44*(p.x-.631)
        if slope<.451: return mix("Trunk","Neck",(slope-.075)/.287)
        return mix("Neck","Head",(slope-.815)/.259)
    with m.bind(weights):
        profile=[(.413,1.148,.254,.216,.912),(.504,1.258,.315,.253,.911),
                 (.582,1.328,.331,.241,.912),(.638,1.386,.321,.22,.976),
                 (.675,1.472,.286,.202,.963),(.719,1.565,.237,.177,.963),
                 (.781,1.687,.211,.143,.937),(.848,1.784,.186,.124,.791),
                 (.891,1.847,.15,.119,.748),(.97,1.893,.105,.106,.618),
                 (1.021,1.911,.071,.08,.456)]
        contour(m,retain(profile,k),COAT,BAY,(16,11,7,26)[k])
        ridge=[(.267,1.458,.0),(.418,1.575,.0),(.551,1.716,.0),
               (.694,1.858,.0),(.801,1.941,.0),(.943,1.99,.0)]
        m.pipe(ridge,[.027,.046,.061,.063,.058,.026],COAT,SOOT,(8,6,5,13)[k])
        rng=Random(163)
        count=(24,11,6,46)[k]
        for j in range(count):
            t=(j+.591)/count
            at=t*(len(ridge)-1)
            p=Vector(ridge[int(at)]).lerp(Vector(ridge[int(at)+1]),at-int(at))
            side=1 if j%5 else -1
            z=rng.uniform(.097,.18)*side
            length=rng.uniform(.166,.293)
            w=rng.uniform(.029,.048) if k<=0 else .059
            if k<0:
                # Locks turn along the crest before separating in the wind.
                dx=rng.uniform(.193,.281)
                lift=.097+.052*cos(j*.67)
                controls=[p+Vector((.018,-.027,0.)),p+Vector((-.033,.031,z*.258)),
                          p+Vector((-.077,.023,z*.671)),p+Vector((-.109,-.013,z*.911)),
                          p+Vector((-dx*.717,-length*.512+lift*.36,z*1.083)),
                          p+Vector((-dx,-length+lift,z*.972))]
                color=scale_tint("604336",rng.uniform(.42,1.371))
                m.pipe(controls,[w*.771,w*.827,w*.862,w*.616,w*.493,w*.029],COAT,color,5)
                continue
            ends=p+Vector((-.177,-length,z))
            controls=[p+Vector((.021,-.01,0.)),p+Vector((-.023,.027,z*.269)),
                      p+Vector((-.081,.009,z*.68)),p+Vector((-.128,-length*.544,z*1.043)),ends]
            m.pipe(controls,[w*.819,w,w,w*.694,w*.069],COAT,scale_tint("523528",rng.uniform(.466,1.)),5)


def face(m,k):
    with m.bind("Head"):
        n=(13,10,7,27)[k]
        profile=[(.868,1.846,.08,.091,-.157),(.906,1.849,.128,.097,-.244),
                 (.962,1.829,.164,.138,-.288),(1.024,1.817,.171,.149,-.348),
                 (1.095,1.794,.154,.141,-.544),(1.17,1.734,.113,.114,-.688),
                 (1.236,1.684,.091,.094,-.737),(1.303,1.604,.087,.098,-.749),
                 (1.354,1.561,.103,.112,-.693),(1.391,1.531,.091,.106,-.512),
                 (1.427,1.501,.061,.068,-.416)]
        profile=retain(profile,k)
        contour(m,profile,COAT,BAY,n,tones=[BAY if p[0]<1.33 else scale_tint(BAY,.567)
                                            for p in profile[1:]])
        m.egg((1.027,1.739,0.),(.172,.153,.156),COAT,scale_tint(BAY,.907),n,(7,5,4,12)[k],
              rotation=rz(-.529))
        m.egg((1.314,1.499,.0),(.127,.049,.08),COAT,"68483b",n,(6,5,3,9)[k],rz(-.566))
        nose=[(1.319,1.604,.089,.095,-.679),(1.363,1.559,.097,.113,-.7),
              (1.415,1.529,.084,.092,-.48),(1.452,1.51,.039,.05,-.42)]
        contour(m,nose,COAT,"7a5041",n)
        if k<=0:
            m.pipe([(1.219,1.553,.0),(1.252,1.517,.0),(1.313,1.482,.0),
                    (1.362,1.455,.0),(1.386,1.45,.0)],.012,HIDE,.228,6)
            # A light, narrow blaze, following the centre of the nasal bone.
            m.pipe([(1.138,1.912,0.),(1.196,1.864,.002),(1.24,1.811,-.003),
                    (1.266,1.764,-.006),(1.294,1.729,.001),(1.343,1.679,.0),
                    (1.394,1.626,.0)],[.02,.032,.021,.013,.011,.012,.009],COAT,"efdec5",7)
        for i in [-1.,1.]:
            # Upright ears and dark, recessed pinnae.
            with m.local((.941,1.946,i*.073),rotation=rx(.43*i) @ rz(.206-.16*i)):
                ear=[(-.036,.044,.026),(.011,.041,.038),(.074,.049,.032,.006),
                     (.137,.032,.022,.01),(.179,.007,.003,.023)]
                m.lathe(ORIGIN,retain(ear,k),COAT,BAY,(9,7,5,13)[k])
                if k<2:
                    m.lathe((.039,.0,0.),[(.013,.007,.009),(.056,.016,.025),(.129,.007,.013)],
                            COAT,"634236",7)
            at=(1.137,1.835,.131*i)
            m.egg(at,(.031,.024,.016),CLOTH,"1a1214",(10,7,6,16)[k],(6,5,3,8)[k],rz(.192))
            m.egg((1.406,1.559,.094*i),(.036,.019,.021),CLOTH,DARK,(8,6,5,12)[k],(5,4,3,7)[k],rz(.451))
            if k==2: continue
            m.pipe([(1.36,1.559,.104*i),(1.385,1.583,.109*i),(1.423,1.59,.083*i),
                    (1.438,1.563,.078*i)],[.009,.012,.009,.004],COAT,"876252",6)
            m.pipe([(1.277,1.53,.081*i),(1.317,1.486,.089*i),(1.346,1.467,.081*i),
                    (1.388,1.456,.019*i)],.007,HIDE,.267,5)
            m.egg((1.145,1.844,.146*i),(.007,.006,.005),CLOTH,1.,7,4)
            m.pipe([(1.082,1.848,.144*i),(1.122,1.867,.134*i),
                    (1.146,1.864,.127*i),(1.168,1.849,.118*i)],
                   [.019,.013,.011,.006],COAT,scale_tint(BAY,.721),6)
            if k<0:
                m.pipe([(1.102,1.826,.147*i),(1.133,1.815,.139*i),
                        (1.152,1.818,.132*i),(1.164,1.831,.128*i)],
                       [.006,.005,.006,.003],COAT,scale_tint(BAY,.631),7)
        if k<=0:
            for j in range(7 if k==0 else 19):
                s=sin(j*1.486)
                strand(m,(.955,1.978,.037*s),(1.039,2.+.015*sin(j),.052*s),
                       (1.132+.02*cos(j),1.921+.042*sin(j*1.648),.092*s),
                       .023,COAT,SOOT,6)


def bridle(m,k):
    n=(12,9,6,18)[k]
    with m.bind("Head"):
        contour(m,[(1.253,1.655,.121,.105,-.752),(1.281,1.618,.127,.113,-.757)],
                HIDE,.734,n,hard=True)
        for side in [-1.,1.]:
            m.pipe([(.951,1.976,.029*side),(1.022,1.904,.128*side),
                   (1.025,1.802,.157*side),(1.104,1.682,.143*side),(1.239,1.553,.096*side)],
                   .015,HIDE,.617,6)
            if k==2: continue
            m.pipe([(1.15,1.917,.0),(1.141,1.904,.09*side),(1.041,1.892,.141*side),
                    (.923,1.862,.127*side)],.015,HIDE,.697,6)
            m.pipe([(1.036,1.835,.143*side),(1.063,1.677,.148*side),
                    (1.057,1.584,.04*side),(1.052,1.581,0.)],.012,HIDE,.717,6)
            with m.local((1.231,1.554,.103*side),rotation=rx(.5*pi)):
                m.torus(ORIGIN,.038,.008,STEEL,BRASS,10,4)
            if k<=0:
                for x,y,z in [(1.051,1.896,.142),(1.03,1.812,.164),(1.108,1.683,.15),(1.229,1.65,.112)]:
                    m.egg((x,y,z*side),(.023,.019,.01),STEEL,BRASS,7,4)
                m.egg((1.154,1.91,.026*side),(.015,.029,.027),STEEL,BRASS,8,5,rz(.794))
    def tied(p): return mix("Rein","Head",(p.x-.341)/.819)
    with m.bind(tied):
        for side in [-1.,1.]:
            # Reins drape to each side of the neck and meet in the left hand.
            m.pipe([REINS,(.475,1.681,side*.181),(.717,1.581,side*.214),
                   (.872,1.537,side*.2),(1.116,1.527,side*.159),(1.232,1.554,side*.118)],
                   .012,HIDE,.566,6)
            if k<0:
                m.pipe([(1.114,1.526,side*.163),(1.179,1.538,side*.13),
                       (1.232,1.554,.119*side)],.014,STEEL,BRASS,7)


def saddle(m,k):
    # Saddle cloth hugs the curved back. A continuous rim turns the cloth inward.
    for s in [-1.,1.]:
        with m.local((-.118,1.201,.305*s),rotation=rx(-.139*s)):
            m.block((0.,-.011,0.),(.784,.516,.073),CLOTH,TEAM,.031,taper=1.086)
            m.block((0.,-.237,.039*s),(.794,.027,.019),CLOTH,LINEN)
            if k<2:
                m.block((0.,.023,.039*s),(.747,.389,.021),LAKE,.961,.013)
                for i in [-1.,1.]:
                    m.block((i*.373,.011,.049*s),(.022,.437,.018),STEEL,BRASS)
                if k<=0:
                    for j in [-2,-1,0,1,2]:
                        m.egg((j*.142,-.201,.063*s),(.019,.023,.009),STEEL,BRASS,6,4)
            if k<0:
                # Anchor the fringe to the turned edge in blanket coordinates.
                for i in range(7):
                    x=-.313+i*.104
                    m.pole((x,-.241,.04*s),(x-.028,-.318+.013*cos(i),.051*s),
                           .008,CLOTH,TEAM,6,end=.016)
        if k<2:
            m.pipe([(.084,1.401,.191*s),(.337,1.307,.329*s),(.531,1.211,.346*s),
                   (.644,1.16,.319*s),(.728,1.116,.281*s),(.789,1.087,.187*s),
                   (.822,1.073,0.)],.024,HIDE,.733,7)
            m.pipe([(-.347,1.339,.243*s),(-.547,1.261,.318*s),
                    (-.693,1.207,.337*s),(-.806,1.181,.313*s),
                    (-.919,1.153,.192*s),(-.952,1.142,.0)],.021,HIDE,.825,6)
        if k<=0:
            for x,y,z in [(.526,1.211,.353),(.718,1.118,.289),(-.571,1.25,.336)]:
                m.egg((x,y,z*s),(.05,.052,.021),STEEL,BRASS,8,5)
            with m.local((-.292,1.221,.38*s),rotation=rz(.201)):
                m.block((0,0,0),(.274,.223,.121),HIDE,.769,.042)
                m.block((0,.056,.056*s),(.266,.112,.048),HIDE,.953,.023)
                m.pole((0.,.003,.06*s),(.0,.003,.094*s),.029,STEEL,BRASS,7)
    m.egg((-.089,1.427,0.),(.433,.124,.307),HIDE,.787,(14,10,7,24)[k],(6,5,3,10)[k])
    for x in [-.363,.211]:
        with m.local((x,1.46,0.),rotation=rz(.246 if x<0 else -.258)):
            m.egg((.0,.039,.0),(.059,.134,.223),HIDE,.843,(11,9,6,18)[k],(5,4,3,9)[k])
    if k<=0:
        for x in [-.07,.239]:
            with m.local((x,1.079,0.),rotation=rz(-pi*.5)):
                m.lathe(ORIGIN,[(-.022,.39,.35),(.022,.39,.35)],HIDE,.79,18,hard=True)


def equine(m,k):
    for fn in [barrel,neck,tail,face,bridle,saddle]:
        fn(m,k)
    for leg in LEGS: limb(m,k,leg)
