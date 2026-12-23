"""Bactrian, panniers, halter and cyclic pacing for the Silk Road."""
from math import cos, sin, pi, tau
from pathlib import Path
from random import Random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from atelier import Vector, ORIGIN, RIGHT, UP, BACK, rx, ry, rz, scale_tint, begin, export, unit_circle
from materials import COAT, CLOTH, CEDAR, STEEL, MADDER, RUG, HIDE, LAKE, FELT, WOOL
from steppe import BRASS, ROPE
from rig import Skin, Rig, Leg, bend, offset, mix, stride, contour, strand, retain

PALOMINO = "f1dbb6"
FRINGE = "dcaf7c"
STOCKING = "c29569"
MUZZLE = "ce975f"
CROWN = "9a744e"
SMOKE = "372735"
LAKE_BLUE = (.029,.302,.374,.213)
UMBER = "6d4131"
HALTER = "963c21"
GOLD = "ffce74"
NECK = Vector((.553,1.186,0.))
NAPE = Vector((.933,1.554,0.))
CHIN = Vector((1.026,1.983,0.))
TAIL = Vector((-.796,1.304,0.))
LOAD = Vector((0.,1.418,0.))
STRIDE = 1.48
FRONT = [(.612,1.166,.178),(.381,.86,.178),(.563,.481,.178),(.548,.113,.178),(.714,.029,.178)]
REAR = [(-.512,1.175,.181),(-.291,.828,.181),(-.656,.536,.181),(-.607,.111,.181),(-.446,.026,.181)]
LEGS = [Leg(name+side,s,front,points) for name,front,points in [("Front",1,FRONT),("Hind",-1,REAR)]
        for side,s in [("Right",1),("Left",-1)]]


def skeleton():
    r = Rig()
    r.add("Trunk", (0,1.119,0), (.532,1.201,0))
    r.add("Throat", NECK, NAPE, "Trunk")
    r.add("Neck", NAPE, CHIN, "Throat")
    r.add("Head", CHIN, (1.412,1.95,0.), "Neck")
    r.add("Bales", LOAD, (0,1.724,0), "Trunk")
    r.add("Tail", TAIL, (-1.,.633,0), "Trunk")
    for leg in LEGS: leg.setup(r)
    r.build("Caravan")
    return r


def motion(t, moving=True):
    a = t*tau
    if moving:
        body = offset((0., .013*cos(2.*a-.68)-.016, .013*sin(a)))
        body @= bend((0,1.13,0),rx(.047*sin(a)) @ rz(.021*cos(2.*a)))
        head = rz(.035*sin(2.*a+.12)) @ ry(.046*sin(a+.53))
        nod = .046*sin(2.*a+.37)
        wag = .21*sin(a-.4)
        load = rx(.043*sin(a+.733)) @ rz(.02*sin(2.*a+.152))
    else:
        body = offset((0.,.009*sin(a),0.))
        gaze = .33*cos(a)+.109*sin(a*2.)
        head = ry(gaze) @ rz(.118*sin(a)+.05*cos(3.*a))
        nod = .024*sin(a-.13)
        wag = .49*sin(5.*a-.26)*(.5+.5*cos(a))**4
        load = rx(.002*sin(a))
    throat = body @ bend(NECK,rz(nod*.571))
    neck = throat @ bend(NAPE,rz(nod*.618))
    out = {"Trunk":body,"Throat":throat,"Neck":neck,"Head":neck @ bend(CHIN,head),
           "Tail":body @ bend(TAIL,rx(wag) @ rz(-abs(wag)*.31)),
           "Bales":body @ bend(LOAD,load)}
    for leg in LEGS:
        phase = (t+.5*(leg.side<0)+.121*(leg.front<0))%1.
        dx,lift,u = stride(phase,STRIDE,.56,.153) if moving else (0.,0.,0.)
        pitch = -.38*sin(u*pi)*cos(u*pi)
        goal = leg.d+Vector((dx,lift,leg.side*.041*sin(u*pi)))
        leg.animate(out,body,goal,pitch,.26*sin(u*pi))
    return out


def animations(rig):
    for i in range(301): motion(i/300.)
    rig.clip("Rest", 108, lambda t:motion(t,False))
    rig.clip("Pace", 30, motion)


def shoulders(m,k):
    n=(20,14,8)[k]
    # The hips and withers form one continuous barrel.
    cross=[(-.844,1.18,.092,.067,0.),(-.793,1.18,.221,.164,0.),
           (-.699,1.172,.282,.244,0.),(-.571,1.166,.336,.29,0.),
           (-.417,1.142,.344,.285,0.),(-.325,1.146,.337,.298,0.),
           (-.142,1.121,.353,.324,0.),(.096,1.108,.379,.346,0.),
           (.276,1.096,.367,.342,0.),(.401,1.119,.335,.33,0.),
           (.533,1.137,.325,.313,0.),(.656,1.159,.303,.274,0.),
           (.724,1.186,.231,.242,0.),(.808,1.19,.096,.153,0.)]
    contour(m,retain(cross,k),COAT,PALOMINO,n)
    for side in [-1.,1.]:
        with m.local((.359*side,1.26,0)):
            hump=[(-.017,.303,.239),(.105,.339,.277),(.188,.319,.26,.017*side),
                  (.272,.275,.226,.031*side),(.386,.201,.163,.046*side),
                  (.498,.133,.115,.064*side),(.561,.079,.077,.085*side),(.604,.026,.032,.072*side)]
            m.lathe(ORIGIN,retain(hump,k),COAT,PALOMINO,n)
            if not k:
                rng=Random(141+int(side))
                for j in range(23):
                    x,z=rng.uniform(-.107,.105),rng.uniform(-.063,.063)
                    h=.597-6.59*(x*x+z*z)
                    root=x+.074*side
                    strand(m,(root+.005,h-.117,z),(root-.024,h-.018,z),
                           (root-.084,h+rng.uniform(.011,.059),z+rng.uniform(-.011,.017)),
                           .036,COAT,scale_tint(FRINGE,rng.uniform(.84,1.17)),6)
    with m.bind("Tail"):
        path=[(-.76,1.331,.0),(-.859,1.292,.0),(-.922,1.146,.0),
              (-.932,.943,.011),(-.951,.806,.0),(-1.004,.626,.0)]
        m.pipe(path,[.066,.064,.045,.041,.034,.017],COAT,FRINGE,(9,7,5)[k])
        for j in range(-2+k,3-k):
            strand(m,(-.963,.801,0.),(-1.012+j*.017,.621,.015*j),
                (-1.078+j*.024,.435+.017*j,-.017*j),.037 if k<2 else .059,COAT,CROWN)


def throat(m,k):
    def weights(p):
        if p.y<1.45: return mix("Trunk","Throat",(p.x-.582)/.277)
        if p.y<1.76: return mix("Throat","Neck",(p.y-1.45)/.241)
        return mix("Neck","Head",(p.y-1.863)/.231)
    with m.bind(weights):
        rows=[(.514,1.194,.237,.234,0.),(.643,1.168,.263,.256,-.201),
            (.727,1.172,.236,.235,.139),(.813,1.206,.202,.204,.62),
            (.853,1.265,.181,.186,.979),(.878,1.343,.178,.17,1.221),
            (.909,1.447,.164,.146,1.347),(.94,1.571,.144,.129,1.414),
            (.951,1.706,.131,.116,1.429),(.968,1.838,.123,.111,1.381),
            (.998,1.945,.128,.112,1.266),(1.068,2.006,.119,.099,.937)]
        contour(m,retain(rows,k),COAT,PALOMINO,(16,10,7)[k])
        # Collar, mane and long wool at the throat.
        with m.local((.909,1.445,0.),rotation=rz(-.217)):
            m.lathe(ORIGIN,[(-.041,.172,.155),(.035,.166,.153)],CLOTH,HALTER,(14,9,7)[k],hard=True)
            if k!=2:
                for h in [-.031,.022]:
                    m.lathe(ORIGIN,[(h,.175,.159),(h+.009,.174,.159)],CLOTH,GOLD,12)
                with m.local((.173,-.061,.0),rotation=rz(.12)):
                    m.lathe(ORIGIN,[(-.099,.042),(-.069,.035),(-.027,.023),(-.011,.012)],
                            STEEL,BRASS,8)
        rng=Random(1465)
        for j in range(0,38,(1,4,9)[k]):
            y=1.513+j*.0138
            x=.791+j*.00296
            z=rng.uniform(-.066,.063)
            strand(m,(x+.058,y,z),(x-.033,y-.039,z*1.09),
                   (x-rng.uniform(.054,.123),y-rng.uniform(.138,.247),z*1.532),
                   .042+.008*k,COAT,scale_tint(FRINGE,rng.uniform(.676,1.)),(6,5,4)[k])
        for j in range(0,13,(1,2,4)[k]):
            a=(j-6)*.207
            x,z=.894+.142*cos(a),.137*sin(a)
            strand(m,(x-.063,1.269,z),(x,1.105,z*1.196),
                   (x-.009,.849+abs(z)*1.07+.04*sin(j*1.49),z*.943),
                   .054+.01*k,COAT,FRINGE,(6,5,4)[k])


def face(m,k):
    with m.bind("Head"):
        # Long muzzle, arched nose, soft lower lip, broad brow, upright rounded ears.
        rows=[(.932,2.037,.059,.061,.04),(.972,2.063,.118,.098,.022),
               (1.063,2.065,.139,.121,0.),(1.138,2.065,.138,.132,-.071),
               (1.188,2.067,.124,.116,-.126),(1.243,2.041,.106,.093,-.203),
               (1.329,2.018,.089,.087,-.192),(1.39,1.993,.086,.101,-.279),
               (1.437,1.983,.071,.09,-.118),(1.478,1.968,.031,.053,-.193)]
        contour(m,retain(rows,k),COAT,PALOMINO,(16,12,7)[k])
        m.egg((1.303,1.918,0.),(.162,.047,.079),COAT,MUZZLE,(11,9,6)[k],(6,5,4)[k],rz(-.22))
        m.egg((1.433,1.976,0.),(.059,.042,.101),COAT,MUZZLE,9,5,rz(-.19))
        if k<2:
            for i in [-1.,1.]:
                m.pipe([(1.303,1.944,.058*i),(1.371,1.923,.078*i),(1.436,1.914,.062*i),
                        (1.473,1.928,.021*i)],.008,HIDE,.251,5)
                m.egg((1.444,2.,i*.087),(.024,.011,.01),CLOTH,SMOKE,7,4,rz(-.359))
        with m.local((1.271,2.033,0.),rotation=rz(-.248)):
            contour(m,[(-.021,-.019,.128,.098,0.),(.016,-.018,.128,.103,0.)],
                    CLOTH,HALTER,(14,10,7)[k],hard=True)
        for i in [-1.,1.]:
            p=(1.173,2.095,.117*i)
            m.egg(p,(.033,.024,.02),CLOTH,"231819",(10,8,5)[k],(6,5,3)[k],rz(.088))
            with m.local((1.009,2.157,.072*i),rotation=rx(.694*i) @ rz(.437)):
                m.lathe(ORIGIN,[(0.,.037,.021),(.068,.042,.029),(.119,.031,.019),
                                (.129,.01,.009)],COAT,PALOMINO,(10,7,5)[k])
                if k<2:
                    m.egg((.034,.068,.0),(.012,.047,.017),COAT,UMBER,6,4)
            if k==2: continue
            m.egg((1.181,2.103,.135*i),(.007,.007,.006),CLOTH,1.,6,4)
            m.pipe([(1.11,2.114,.119*i),(1.172,2.123,.12*i),(1.194,2.114,.104*i)],
                   [.009,.013,.007],COAT,CROWN,5)
            m.pipe([(1.05,2.166,.064*i),(1.071,2.042,.127*i),(1.265,1.99,.102*i),
                    (1.292,1.965,.084*i)],.013,CLOTH,HALTER,6)
            with m.local((1.253,1.981,.106*i),rotation=rx(pi*.5)):
                m.torus(ORIGIN,.024,.007,STEEL,BRASS,9,4)
        if not k:
            for i in range(5):
                x=1.061+i*.027
                strand(m,(x,2.169,0.),(x+.01,2.212,.017*cos(i)),
                       (x+.03,2.251-i*.006,.019*sin(i)),.024,COAT,FRINGE)


def limbs(m,k):
    for leg in LEGS:
        a,b,c,d,end = leg.a,leg.b,leg.c,leg.d,leg.toe
        with m.bind(leg.weights()):
            def row(v, w, width, depth, t=0.):
                p = v.lerp(w,t)
                return (p.y,width,depth,p.x,p.z)
            rows = [row(d,c,.049,.038,-.144),row(d,c,.057,.041,.018),
                    row(d,c,.039,.033,.12),row(d,c,.034,.03,.43),
                    row(d,c,.043,.04,.8),row(c,b,.067,.059),
                    row(c,b,.057,.049,.138),row(c,b,.086,.061,.611),
                    row(c,b,.12,.08,.84),row(b,a,.144,.096),
                    row(b,a,.184,.113,.394),row(b,a,.186,.115,.719),
                    row(a,b,.162,.126),row(a,b,.104,.094,-.427),
                    row(a,b,.034,.029,-.667)]
            compact = rows if not k else [rows[j] for j in (
                (0,1,3,5,6,8,9,11,12,14) if k==1 else (0,2,5,9,11,14))]
            if not k:
                compact = rows[:5]+[row(d,c,.063,.054,.937)]+rows[5:]
            m.lathe(ORIGIN,compact,COAT,FRINGE,(12,8,5)[k],
                    tones=[scale_tint(PALOMINO,min(1.,.512+.442*r[0])) for r in compact])
            if not k:
                for j in range(5):
                    ang=(j-2)*.486
                    at=b+Vector((.125*sin(ang),.187,.087*cos(ang)*leg.side))
                    strand(m,at,at+Vector((.018,.0,.015*leg.side)),
                           at+Vector((.042,-.208+.039*sin(j),.03*leg.side)),.039,COAT,FRINGE)
        if k<2:
            with m.bind(mix(leg.bones[1],leg.bones[2],.5)):
                m.egg(c,(.067,.071,.057),COAT,scale_tint(PALOMINO,.706),9,5)
        with m.bind(leg.bones[-1]):
            with m.local(d):
                m.lathe(ORIGIN,[(-d.y,.102,.064,.052),(-.081,.121,.07,.053),
                            (-.039,.09,.064,.027),(.012,.052,.046)],COAT,STOCKING,(11,8,6)[k])
                if k<2:
                    for i in [-1.,1.]:
                        m.egg((.127,-.078,i*.037),(.055,.035,.038),HIDE,.619,7,5,rz(-.161))


def baggage(m,k):
    # Only the supporting saddle is rigidly attached to the barrel.
    with m.local((0,1.069,0),rotation=rz(pi*.5)):
        for x in [-.198,.21]:
            m.lathe(ORIGIN,[(x-.025,.349,.347),(x+.025,.349,.347)],HIDE,.743,(18,12,8)[k])
    m.block((0.,1.421,0),(.239,.117,.828),CEDAR,.798,.031)
    with m.bind("Bales"):
        for i in [-1.,1.]:
            with m.local((0.,1.298,.443*i),rotation=rx(.109*i)):
                # Flat woven saddlebags with rounded corners and folded flaps.
                m.block((0.,-.136,0.),(.689,.579,.245),RUG,1.,.074,taper=1.065)
                m.block((0.,.071,.102*i),(.714,.241,.109),MADDER,1.,.039)
                m.block((0.,-.04,.156*i),(.712,.036,.024),CLOTH,GOLD)
                if k!=2:
                    for x in [-.238,.238]:
                        m.block((x,-.198,.125*i),(.05,.395,.036),HIDE,.98,.011)
                        m.block((x,-.107,.149*i),(.076,.067,.024),STEEL,BRASS,.013)
                    for j in range(7):
                        x=(j-3)*.086
                        m.pole((x,-.397,.089*i),(x+.014*sin(j),-.478,.108*i),.015,CLOTH,GOLD,5,end=.026)
                with m.local((0.,.243,0.),rotation=rz(-pi*.5)):
                    m.lathe(ORIGIN,[(-.439,.078),(-.413,.117),(-.057,.127),(.393,.117),(.465,.065)],
                            CLOTH,LAKE_BLUE,(13,9,6)[k],hard=True)
                    if k<2:
                        for x in [-.27,.29]:
                            m.lathe(ORIGIN,[(x-.015,.127),(x+.016,.127)],CLOTH,ROPE,11)
                        if not k:
                            for r in [.063,.039,.016]:
                                m.torus((0,.465,0),r,.008,CLOTH,"eed076",12,4)
                if k<2:
                    for x in [-.27,.29]:
                        m.pole((x,.346,0.),(x*.221,.129,-.413*i),.013,CLOTH,ROPE,6)
        # A linen bedroll, strapped between the two humps.
        with m.local((0.,1.539,0.),rotation=rx(pi*.5)):
            m.lathe(ORIGIN,[(-.421,.061),(-.341,.122),(-.006,.131),
                        (.289,.124),(.393,.095)],CLOTH,"ecd2a2",(13,9,6)[k])
            if k<2:
                for z in [-.215,.194]:
                    m.lathe(ORIGIN,[(z-.02,.134),(z+.02,.134)],HIDE,.851,12)
        if k==0:
            with m.local((-.381,1.209,.459),rotation=rz(-.125)):
                m.pipe([(.143,.236,.025),(.019,.264,.0),(.0,.106,.01)],.017,CLOTH,ROPE,6)
                m.lathe(ORIGIN,[(-.153,.068),(-.061,.104),(.024,.093),(.087,.034),
                    (.118,.034)],HIDE,.947,11)
                m.pole((0.,.106,.0),(0.,.139,.0),.036,CEDAR,1.,7)
                m.torus((0.,.001,.0),.098,.014,CLOTH,ROPE,9,5)


def author():
    mat = begin()
    r = skeleton()
    for k, level in enumerate(["Near","Village","Far"]):
        m = Skin()
        for fn in [shoulders,throat,face,limbs,baggage]: fn(m,k)
        m.attach(r,"Camel"+level,(18500,8200,3300)[k],mat)
    animations(r)
    export("caravan", True, export_animation_mode='ACTIONS', export_frame_range=False)


if __name__=="__main__":
    author()
